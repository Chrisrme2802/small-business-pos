import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/configuracion_precios.dart';
import '../models/inventario.dart';
import '../models/pedido.dart';

/// Servicio de persistencia respaldado por **Supabase** (PostgreSQL) con
/// **caché local y cola offline** usando `SharedPreferences`.
class SupabaseService {
  final SupabaseClient _client;

  static const String _kPrecios = 'cache_precios';
  static const String _kInventario = 'cache_inventario';
  static const String _kPedidos = 'cache_pedidos';
  static const String _kColaPedidos = 'cola_sync_pedidos';
  static const String _kPendientePrecios = 'cola_sync_precios';
  static const String _kPendienteInventario = 'cola_sync_inventario';

  SupabaseService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  ///
  ///
  /// Lectura con respaldo local si no hay internet

  Future<
    ({
      ConfiguracionPrecios precios,
      Inventario inventario,
      List<Pedido> pedidos,
      bool desdeCache,
      int pendientesSync,
    })
  >
  cargarTodo() async {
    final prefs = await SharedPreferences.getInstance();

    // Si hay datos pendientes por subir, primero intentamos sincronizarlos
    // antes de sobrescribir con lo que está en la nube.
    try {
      await sincronizarPendientes();
    } catch (_) {
      // Sin internet aún; seguimos abajo con la caché local.
    }

    try {
      final resultados = await Future.wait<dynamic>(<Future<dynamic>>[
        _client
            .from('configuracion_precios')
            .select('datos')
            .eq('id', 1)
            .maybeSingle(),
        _client
            .from('inventario_actual')
            .select('datos')
            .eq('id', 1)
            .maybeSingle(),
        _client.from('pedidos').select('datos'),
      ]);

      final preciosRow = resultados[0] as Map<String, dynamic>?;
      final invRow = resultados[1] as Map<String, dynamic>?;
      final pedidosRows = resultados[2] as List<dynamic>;

      final precios = preciosRow != null && preciosRow['datos'] != null
          ? ConfiguracionPrecios.fromMap(
              Map<String, dynamic>.from(preciosRow['datos']),
            )
          : const ConfiguracionPrecios();

      final inventario = invRow != null && invRow['datos'] != null
          ? Inventario.fromMap(Map<String, dynamic>.from(invRow['datos']))
          : const Inventario();

      final pedidos = pedidosRows
          .map(
            (row) => Pedido.fromMap(
              Map<String, dynamic>.from((row as Map<String, dynamic>)['datos']),
            ),
          )
          .toList();

      // Actualiza la caché local con la versión más fresca de Supabase.
      await _guardarCachePrecios(prefs, precios);
      await _guardarCacheInventario(prefs, inventario);
      await _guardarCachePedidos(prefs, pedidos);

      final pendientes = await contarPendientes();
      return (
        precios: precios,
        inventario: inventario,
        pedidos: pedidos,
        desdeCache: false,
        pendientesSync: pendientes,
      );
    } catch (_) {
      // Sin conexión: carga la última copia guardada en el dispositivo.
      final precios = _leerCachePrecios(prefs);
      final inventario = _leerCacheInventario(prefs);
      final pedidos = _leerCachePedidos(prefs);
      final pendientes = await contarPendientes();

      return (
        precios: precios,
        inventario: inventario,
        pedidos: pedidos,
        desdeCache: true,
        pendientesSync: pendientes,
      );
    }
  }

  ///
  ///
  /// Escritura guarda primero en local, luego intenta subir a Supabase

  Future<void> guardarPrecios(ConfiguracionPrecios precios) async {
    final prefs = await SharedPreferences.getInstance();
    await _guardarCachePrecios(prefs, precios);

    try {
      await _client.from('configuracion_precios').upsert({
        'id': 1,
        'datos': precios.toMap(),
      });
      await prefs.setBool(_kPendientePrecios, false);
    } catch (_) {
      await prefs.setBool(_kPendientePrecios, true);
      rethrow;
    }
  }

  Future<void> guardarInventario(Inventario inventario) async {
    final prefs = await SharedPreferences.getInstance();
    await _guardarCacheInventario(prefs, inventario);

    try {
      await _client.from('inventario_actual').upsert({
        'id': 1,
        'datos': inventario.toMap(),
      });
      await prefs.setBool(_kPendienteInventario, false);
    } catch (_) {
      await prefs.setBool(_kPendienteInventario, true);
      rethrow;
    }
  }

  Future<void> guardarPedido(Pedido pedido) async {
    final prefs = await SharedPreferences.getInstance();
    await _upsertEnCachePedidos(prefs, [pedido]);

    try {
      await _client.from('pedidos').upsert({
        'id': pedido.id,
        'datos': pedido.toMap(),
        'actualizado_at': DateTime.now().toIso8601String(),
      });
      await _quitarDeCola(prefs, [pedido.id]);
    } catch (_) {
      await _agregarACola(prefs, [pedido.id]);
      rethrow;
    }
  }

  Future<void> guardarVariosPedidos(List<Pedido> pedidos) async {
    if (pedidos.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await _upsertEnCachePedidos(prefs, pedidos);

    final ahora = DateTime.now().toIso8601String();
    final filas = pedidos
        .map((p) => {'id': p.id, 'datos': p.toMap(), 'actualizado_at': ahora})
        .toList();

    try {
      await _client.from('pedidos').upsert(filas);
      await _quitarDeCola(prefs, pedidos.map((p) => p.id));
    } catch (_) {
      await _agregarACola(prefs, pedidos.map((p) => p.id));
      rethrow;
    }
  }

  ///
  ///
  ///Cola de sincronización

  /// Cantidad de operaciones locales pendientes de subir a Supabase.
  Future<int> contarPendientes() async {
    final prefs = await SharedPreferences.getInstance();
    final cola = prefs.getStringList(_kColaPedidos) ?? const [];
    final pPrecios = (prefs.getBool(_kPendientePrecios) ?? false) ? 1 : 0;
    final pInv = (prefs.getBool(_kPendienteInventario) ?? false) ? 1 : 0;
    return cola.length + pPrecios + pInv;
  }

  /// Sube a Supabase todo lo que quedó guardado localmente sin internet.
  /// Devuelve la cantidad de elementos que **aún** quedaron pendientes (0 = todo al día).
  Future<int> sincronizarPendientes() async {
    final prefs = await SharedPreferences.getInstance();

    if (prefs.getBool(_kPendientePrecios) ?? false) {
      final precios = _leerCachePrecios(prefs);
      await _client.from('configuracion_precios').upsert({
        'id': 1,
        'datos': precios.toMap(),
      });
      await prefs.setBool(_kPendientePrecios, false);
    }

    if (prefs.getBool(_kPendienteInventario) ?? false) {
      final inv = _leerCacheInventario(prefs);
      await _client.from('inventario_actual').upsert({
        'id': 1,
        'datos': inv.toMap(),
      });
      await prefs.setBool(_kPendienteInventario, false);
    }

    final cola = prefs.getStringList(_kColaPedidos) ?? const [];
    if (cola.isNotEmpty) {
      final pedidosCache = _leerCachePedidos(prefs);
      final mapa = {for (final p in pedidosCache) p.id: p};
      final porSubir = <Pedido>[
        for (final id in cola)
          if (mapa.containsKey(id)) mapa[id]!,
      ];

      if (porSubir.isNotEmpty) {
        final ahora = DateTime.now().toIso8601String();
        final filas = porSubir
            .map(
              (p) => {'id': p.id, 'datos': p.toMap(), 'actualizado_at': ahora},
            )
            .toList();
        await _client.from('pedidos').upsert(filas);
      }
      await prefs.setStringList(_kColaPedidos, []);
    }

    return contarPendientes();
  }

  ///
  ///
  /// Helpers privados de caché

  Future<void> _guardarCachePrecios(
    SharedPreferences prefs,
    ConfiguracionPrecios p,
  ) => prefs.setString(_kPrecios, jsonEncode(p.toMap()));

  ConfiguracionPrecios _leerCachePrecios(SharedPreferences prefs) {
    final raw = prefs.getString(_kPrecios);
    if (raw == null) return const ConfiguracionPrecios();
    return ConfiguracionPrecios.fromMap(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  Future<void> _guardarCacheInventario(
    SharedPreferences prefs,
    Inventario inv,
  ) => prefs.setString(_kInventario, jsonEncode(inv.toMap()));

  Inventario _leerCacheInventario(SharedPreferences prefs) {
    final raw = prefs.getString(_kInventario);
    if (raw == null) return const Inventario();
    return Inventario.fromMap(
      Map<String, dynamic>.from(jsonDecode(raw) as Map),
    );
  }

  Future<void> _guardarCachePedidos(
    SharedPreferences prefs,
    List<Pedido> pedidos,
  ) {
    final lista = pedidos.map((p) => p.toMap()).toList();
    return prefs.setString(_kPedidos, jsonEncode(lista));
  }

  List<Pedido> _leerCachePedidos(SharedPreferences prefs) {
    final raw = prefs.getString(_kPedidos);
    if (raw == null) return const [];
    final lista = jsonDecode(raw) as List<dynamic>;
    return lista
        .map((e) => Pedido.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _upsertEnCachePedidos(
    SharedPreferences prefs,
    List<Pedido> nuevos,
  ) async {
    final actuales = _leerCachePedidos(prefs);
    final mapa = {for (final p in actuales) p.id: p};
    for (final n in nuevos) {
      mapa[n.id] = n;
    }
    await _guardarCachePedidos(prefs, mapa.values.toList());
  }

  Future<void> _agregarACola(
    SharedPreferences prefs,
    Iterable<String> ids,
  ) async {
    final cola = (prefs.getStringList(_kColaPedidos) ?? const []).toSet()
      ..addAll(ids);
    await prefs.setStringList(_kColaPedidos, cola.toList());
  }

  Future<void> _quitarDeCola(
    SharedPreferences prefs,
    Iterable<String> ids,
  ) async {
    final cola = (prefs.getStringList(_kColaPedidos) ?? const []).toSet()
      ..removeAll(ids);
    await prefs.setStringList(_kColaPedidos, cola.toList());
  }
}

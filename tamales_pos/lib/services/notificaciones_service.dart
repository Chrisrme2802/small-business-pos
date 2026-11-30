import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/olla_coccion.dart';
import '../models/pedido.dart';

/// Notificaciones locales programadas de **Tamales POS** (solo Android).
///
/// Avisa cuando:
/// * una **olla** termina de cocerse, y
/// * falta [anticipacionPedido] (1 hora) para la hora de entrega de un
///   **pedido programado**. Si ya falta menos, avisa [anticipacionMinima]
///   antes (10 min) siempre que todavía alcance.
///
/// El estado de la app es la fuente de verdad: [sincronizar] borra los avisos
/// pendientes y vuelve a programar los que correspondan según las ollas y los
/// pedidos actuales. Así nunca quedan avisos viejos de ollas ya sacadas, de
/// pedidos entregados, cancelados o con la hora cambiada.
///
/// En web, escritorio y iOS todos los métodos no hacen nada.
class NotificacionesService {
  NotificacionesService._();

  /// Instancia única del servicio.
  static final NotificacionesService instance = NotificacionesService._();

  /// Cuánto antes de la hora de entrega se avisa de un pedido programado.
  static const Duration anticipacionPedido = Duration(hours: 1);

  /// Aviso mínimo cuando ya falta menos de [anticipacionPedido].
  static const Duration anticipacionMinima = Duration(minutes: 10);

  static const AndroidNotificationDetails _canalOllas =
      AndroidNotificationDetails(
        'ollas',
        'Ollas',
        channelDescription: 'Aviso cuando una olla termina de cocerse',
        importance: Importance.max,
        priority: Priority.high,
      );

  static const AndroidNotificationDetails _canalPedidos =
      AndroidNotificationDetails(
        'pedidos',
        'Pedidos programados',
        channelDescription:
            'Aviso antes de la hora de entrega de un pedido programado',
        importance: Importance.max,
        priority: Priority.high,
      );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _inicializado = false;

  /// Cola que evita que dos sincronizaciones se pisen entre sí.
  Future<void> _cola = Future<void>.value();

  bool get _soportado =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Prepara el plugin. Es seguro llamarlo varias veces.
  Future<void> inicializar() async {
    if (!_soportado || _inicializado) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _inicializado = true;
  }

  /// Pide al usuario permiso para mostrar notificaciones (Android 13 o más).
  ///
  /// Devuelve `true` si ya está concedido o si la plataforma no lo necesita.
  Future<bool> pedirPermisos() async {
    if (!_soportado) return true;
    try {
      await inicializar();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (e) {
      debugPrint('Notificaciones: no se pudo pedir permiso: $e');
      return false;
    }
  }

  /// Programa una notificación de prueba que aparece en 10 segundos.
  Future<void> programarPrueba() async {
    if (!_soportado) return;
    try {
      await inicializar();
      await _programar(
        id: 999,
        titulo: 'Notificación de prueba',
        cuerpo: 'Si ves esto, los avisos funcionan.',
        cuando: DateTime.now().add(const Duration(seconds: 10)),
        canal: _canalOllas,
      );
    } catch (e) {
      debugPrint('Notificaciones: fallo la prueba: $e');
    }
  }

  /// Reprograma todos los avisos según el estado actual.
  ///
  /// [ollas] son las ollas al fuego y [pedidosProgramados] los pedidos
  /// pendientes con hora de entrega. Se ignora lo que ya pasó de hora.
  Future<void> sincronizar({
    required List<OllaCoccion> ollas,
    required List<Pedido> pedidosProgramados,
  }) {
    if (!_soportado) return Future<void>.value();
    _cola = _cola.then((_) => _sincronizar(ollas, pedidosProgramados));
    return _cola;
  }

  Future<void> _sincronizar(
    List<OllaCoccion> ollas,
    List<Pedido> pedidos,
  ) async {
    try {
      await inicializar();
      // Solo los pendientes: los avisos ya mostrados se quedan en la bandeja.
      await _plugin.cancelAllPendingNotifications();

      final ahora = DateTime.now();

      for (final o in ollas) {
        if (!o.horaFin.isAfter(ahora)) continue;
        await _intentar(
          () => _programar(
            id: _idOlla(o.id),
            titulo: 'Olla lista',
            cuerpo:
                '${o.nombre}: ${_piezas(o.cantidadPuerco, o.cantidadElote)}. '
                'Ya puedes sacarla.',
            cuando: o.horaFin,
            canal: _canalOllas,
          ),
        );
      }

      for (final p in pedidos) {
        final entrega = p.horaEntrega;
        if (entrega == null) continue;
        final aviso = _momentoAviso(entrega, ahora);
        if (aviso == null) continue;

        final falta = entrega.difference(aviso);
        final etiqueta = falta.inMinutes >= 60
            ? (falta.inMinutes == 60 ? '1 hora' : '${falta.inHours} h')
            : '${falta.inMinutes} min';

        await _intentar(
          () => _programar(
            id: _idPedido(p.id),
            titulo: 'Pedido de ${p.cliente} en $etiqueta',
            cuerpo:
                '${DateFormat.Hm().format(entrega)} · '
                '${_piezas(p.cantidadPuerco, p.cantidadElote)}',
            cuando: aviso,
            canal: _canalPedidos,
          ),
        );
      }
    } catch (e) {
      debugPrint('Notificaciones: no se pudo sincronizar: $e');
    }
  }

  /// Quita el aviso de la olla [ollaId], tanto si está pendiente como si ya
  /// se mostró (por ejemplo, al sacar la olla).
  Future<void> descartarOlla(String ollaId) => _descartar(_idOlla(ollaId));

  /// Quita el aviso del pedido [pedidoId], pendiente o ya mostrado (por
  /// ejemplo, al entregarlo o cancelarlo).
  Future<void> descartarPedido(String pedidoId) =>
      _descartar(_idPedido(pedidoId));

  Future<void> _descartar(int id) async {
    if (!_soportado) return;
    try {
      await inicializar();
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('Notificaciones: no se pudo descartar: $e');
    }
  }

  /// Momento en que se debe avisar de un pedido que se entrega en [entrega]:
  /// una hora antes; si ya no alcanza, diez minutos antes; si tampoco, `null`.
  DateTime? _momentoAviso(DateTime entrega, DateTime ahora) {
    final ideal = entrega.subtract(anticipacionPedido);
    if (ideal.isAfter(ahora)) return ideal;
    final minimo = entrega.subtract(anticipacionMinima);
    if (minimo.isAfter(ahora)) return minimo;
    return null;
  }

  Future<void> _programar({
    required int id,
    required String titulo,
    required String cuerpo,
    required DateTime cuando,
    required AndroidNotificationDetails canal,
  }) {
    return _plugin.zonedSchedule(
      id: id,
      title: titulo,
      body: cuerpo,
      // Se expresa en UTC: para un aviso único solo importa el instante, así
      // que no hace falta conocer la zona horaria del teléfono.
      scheduledDate: tz.TZDateTime.from(cuando, tz.UTC),
      notificationDetails: NotificationDetails(android: canal),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  /// Ejecuta [accion] sin dejar que un fallo individual detenga a los demás.
  Future<void> _intentar(Future<void> Function() accion) async {
    try {
      await accion();
    } catch (e) {
      debugPrint('Notificaciones: aviso omitido: $e');
    }
  }

  /// Identificador estable de una olla (rango bajo de 30 bits).
  int _idOlla(String id) => _base(id) & 0x3fffffff;

  /// Identificador estable de un pedido (rango alto, distinto al de ollas).
  int _idPedido(String id) => (_base(id) & 0x3fffffff) | 0x40000000;

  int _base(String id) => int.tryParse(id) ?? id.hashCode;

  String _piezas(int puerco, int elote) {
    final partes = <String>[
      if (puerco > 0) '$puerco Puerco',
      if (elote > 0) '$elote Elote',
    ];
    return partes.isEmpty ? 'sin piezas' : partes.join(' · ');
  }
}

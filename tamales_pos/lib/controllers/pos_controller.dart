import 'package:flutter/foundation.dart';

import '../models/configuracion_precios.dart';
import '../models/inventario.dart';
import '../models/olla_coccion.dart';
import '../models/pedido.dart';
import '../services/supabase_service.dart';

/// Controlador principal del estado y la lógica de negocio del punto de venta.
///
/// Coordina la interfaz reactiva con [SupabaseService] para persistir en la
/// nube el inventario diario, el carrusel de ollas activas, los pedidos,
/// las devoluciones de tiendas, cancelaciones y cortes semanales.
///
/// Los pedidos de semanas cerradas ([Pedido.semanaCerrada]) son de solo
/// lectura: **este controlador** rechaza cualquier modificación, sin depender
/// de que la interfaz oculte los botones.
class PosController extends ChangeNotifier {
  final SupabaseService _db = SupabaseService();

  ConfiguracionPrecios _precios = const ConfiguracionPrecios();
  Inventario _inventario = const Inventario();
  final List<Pedido> _pedidos = [];

  bool _estaCargando = true;
  String? _errorConexion;

  /// Mensaje devuelto al intentar modificar un pedido de una semana cerrada.
  static const String _msgSoloLectura =
      'Este pedido es de una semana cerrada: solo se puede consultar.';

  /// Crea una instancia de [PosController] e inicia la sincronización inicial.
  PosController() {
    inicializar();
  }

  /// Indica si la aplicación aún está descargando el estado inicial de la nube.
  bool get estaCargando => _estaCargando;

  /// Mensaje descriptivo si ocurrió un fallo de red al cargar datos iniciales.
  String? get errorConexion => _errorConexion;

  /// Tarifas unitarias vigentes para público y tiendas.
  ConfiguracionPrecios get precios => _precios;

  /// Estado actual del inventario diario y ollas en cocción.
  Inventario get inventario => _inventario;

  /// Lista completa de movimientos registrados (pedidos, devoluciones y cancelados).
  List<Pedido> get todosLosPedidos => List.unmodifiable(_pedidos);

  /// Precios unitarios vigentes según la tarifa.
  ({double puerco, double elote}) _preciosVigentes(TipoTarifa tarifa) =>
      tarifa == TipoTarifa.tienda
      ? (puerco: _precios.puercoTienda, elote: _precios.eloteTienda)
      : (puerco: _precios.puercoPublico, elote: _precios.elotePublico);

  /// Descarga las tarifas, el inventario y todos los movimientos desde Supabase.
  Future<void> inicializar() async {
    _estaCargando = true;
    _errorConexion = null;
    notifyListeners();

    try {
      final datos = await _db.cargarTodo();
      _precios = datos.precios;
      _inventario = datos.inventario;
      _pedidos
        ..clear()
        ..addAll(datos.pedidos);
    } catch (e) {
      _errorConexion = 'No se pudo conectar con Supabase: $e';
    } finally {
      _estaCargando = false;
      notifyListeners();
    }
  }

  /// Ejecuta una escritura en la nube sin bloquear la UI, reportando fallos.
  Future<void> _persistir(Future<void> Function() operacion) async {
    try {
      await operacion();
    } catch (e) {
      debugPrint('Error guardando en Supabase: $e');
      _errorConexion = 'No se pudo guardar en la nube: $e';
      notifyListeners();
    }
  }

  /// Pedidos regulares (incluidos los cancelados de la semana actual)
  /// pertenecientes a la semana abierta o con adeudo activo.
  List<Pedido> get pedidosVisiblesEnOperacion {
    final activos = _pedidos
        .where(
          (p) =>
              !p.esDevolucion &&
              (p.semanaId == 'actual' || (!p.pagado && !p.cancelado)),
        )
        .toList();

    activos.sort((a, b) {
      if (a.cancelado != b.cancelado) {
        return a.cancelado ? 1 : -1;
      }
      if (a.entregado != b.entregado) {
        return a.entregado ? 1 : -1;
      }
      final horaA = a.horaEntrega ?? a.horaRegistro;
      final horaB = b.horaEntrega ?? b.horaRegistro;
      return horaA.compareTo(horaB);
    });

    return activos;
  }

  /// Lista única de nombres de clientes y tiendas para autocompletado.
  List<String> get clientesFrecuentes {
    return _pedidos
        .map((p) => p.cliente.trim())
        .where((nombre) => nombre.isNotEmpty && nombre != 'Mostrador')
        .toSet()
        .toList()
      ..sort();
  }

  /// Identificadores de semanas cerradas ordenadas de más reciente a más antigua.
  List<String> get semanasCerradas {
    final ids = _pedidos
        .map((p) => p.semanaId)
        .where((id) => id != 'actual')
        .toSet()
        .toList();
    ids.sort((a, b) => b.compareTo(a));
    return ids;
  }

  /// Indica si [a] y [b] caen el mismo día calendario.
  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Pedidos **programados para hoy** que aún no se entregan, en orden de hora
  /// de entrega. Son los que reservan tamales de Listos.
  List<Pedido> get programadosPendientesHoy {
    final hoy = DateTime.now();
    return _pedidos
        .where(
          (p) =>
              !p.cancelado &&
              !p.entregado &&
              !p.esDevolucion &&
              !p.semanaCerrada &&
              p.horaEntrega != null &&
              _mismoDia(p.horaEntrega!, hoy),
        )
        .toList()
      ..sort((a, b) => a.horaEntrega!.compareTo(b.horaEntrega!));
  }

  /// Piezas de cada sabor reservadas en Listos por los pedidos programados de
  /// hoy que aún no se entregan.
  ({int puerco, int elote}) get reservadoParaHoy {
    var puerco = 0;
    var elote = 0;
    for (final p in programadosPendientesHoy) {
      puerco += p.cantidadPuerco;
      elote += p.cantidadElote;
    }
    return (puerco: puerco, elote: elote);
  }

  // --- Gestión de precios e inventario ---

  /// Actualiza las tarifas vigentes del negocio y las guarda en Supabase.
  void actualizarPrecios(ConfiguracionPrecios nuevosPrecios) {
    _precios = nuevosPrecios;
    notifyListeners();
    _persistir(() => _db.guardarPrecios(_precios));
  }

  /// Reinicia desde cero el inventario del día (limpia ollas activas y
  /// vendidos de la jornada anterior) cargando las nuevas existencias iniciales.
  void inicializarInventarioDia({
    required int puercoCocidos,
    required int eloteCocidos,
    required int puercoCongelados,
    required int eloteCongelados,
  }) {
    _inventario = Inventario(
      puercoCocidos: puercoCocidos.clamp(0, 99999),
      eloteCocidos: eloteCocidos.clamp(0, 99999),
      puercoCongelados: puercoCongelados.clamp(0, 99999),
      eloteCongelados: eloteCongelados.clamp(0, 99999),
      puercoVendidosHoy: 0,
      eloteVendidosHoy: 0,
      ollasActivas: const [],
    );
    notifyListeners();
    _persistir(() => _db.guardarInventario(_inventario));
  }

  /// Ajusta manualmente las existencias físicas actuales de listos y congelados
  /// conservando las ollas en cocción y el acumulado vendido del día.
  void editarInventarioExistencias({
    required int puercoCocidos,
    required int eloteCocidos,
    required int puercoCongelados,
    required int eloteCongelados,
  }) {
    _inventario = _inventario.copyWith(
      puercoCocidos: puercoCocidos.clamp(0, 99999),
      eloteCocidos: eloteCocidos.clamp(0, 99999),
      puercoCongelados: puercoCongelados.clamp(0, 99999),
      eloteCongelados: eloteCongelados.clamp(0, 99999),
    );
    notifyListeners();
    _persistir(() => _db.guardarInventario(_inventario));
  }

  // --- Gestión de ollas en cocción ---

  /// Agrega una nueva olla al carrusel validando estrictamente que no exceda
  /// los tamales congelados disponibles en inventario.
  void ponerOlla({
    required int puerco,
    required int elote,
    required int minutosCoccion,
    String? nombrePersonalizado,
  }) {
    final puercoValido = puerco.clamp(0, _inventario.puercoCongelados);
    final eloteValido = elote.clamp(0, _inventario.eloteCongelados);
    if (puercoValido <= 0 && eloteValido <= 0) return;

    final nuevosCongeladosPuerco = _inventario.puercoCongelados - puercoValido;
    final nuevosCongeladosElote = _inventario.eloteCongelados - eloteValido;

    final numeroOlla = _inventario.ollasActivas.length + 1;
    final nuevaOlla = OllaCoccion(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      nombre: nombrePersonalizado?.trim().isNotEmpty == true
          ? nombrePersonalizado!.trim()
          : 'Olla $numeroOlla',
      cantidadPuerco: puercoValido,
      cantidadElote: eloteValido,
      horaFin: DateTime.now().add(Duration(minutes: minutosCoccion)),
    );

    final ollasActualizadas = List<OllaCoccion>.from(_inventario.ollasActivas)
      ..add(nuevaOlla);

    _inventario = _inventario.copyWith(
      puercoCongelados: nuevosCongeladosPuerco,
      eloteCongelados: nuevosCongeladosElote,
      ollasActivas: ollasActualizadas,
    );
    notifyListeners();
    _persistir(() => _db.guardarInventario(_inventario));
  }

  /// Retira una olla específica del carrusel y suma todo su contenido al
  /// inventario de tamales cocidos listos para entrega.
  void sacarOlla(String ollaId) {
    final index = _inventario.ollasActivas.indexWhere((o) => o.id == ollaId);
    if (index == -1) return;

    final olla = _inventario.ollasActivas[index];
    final ollasRestantes = List<OllaCoccion>.from(_inventario.ollasActivas)
      ..removeAt(index);

    _inventario = _inventario.copyWith(
      puercoCocidos: _inventario.puercoCocidos + olla.cantidadPuerco,
      eloteCocidos: _inventario.eloteCocidos + olla.cantidadElote,
      ollasActivas: ollasRestantes,
    );
    notifyListeners();
    _persistir(() => _db.guardarInventario(_inventario));
  }

  // --- Gestión de pedidos, entregas, cancelaciones y devoluciones ---

  /// Registra un nuevo pedido congelando las tarifas vigentes del momento,
  /// lo persiste en Supabase y devuelve el [Pedido] creado.
  ///
  /// Si [gratis] es `true` el pedido es un regalo: precios en cero, marcado
  /// como pagado (nunca queda por cobrar) y con su [motivoRegalo].
  ///
  /// Con [horaRegistro] el pedido se registra con esa fecha y hora (por
  /// ejemplo, uno de ayer). Si además es [historico] y [entregado], se marca
  /// entregado en esa fecha **sin** descontar de los Listos de hoy.
  Pedido agregarPedido({
    required String cliente,
    required TipoTarifa tarifa,
    required int cantidadPuerco,
    required int cantidadElote,
    DateTime? horaEntrega,
    bool entregado = false,
    bool pagado = false,
    bool gratis = false,
    String? motivoRegalo,
    DateTime? horaRegistro,
    bool historico = false,
  }) {
    final vigentes = _preciosVigentes(tarifa);
    final precioPuerco = gratis ? 0.0 : vigentes.puerco;
    final precioElote = gratis ? 0.0 : vigentes.elote;

    final ahora = DateTime.now();
    // Un pedido histórico ya entregado no toca el inventario de hoy.
    final sinInventario = historico && entregado;
    final nuevo = Pedido(
      id: ahora.microsecondsSinceEpoch.toString(),
      cliente: cliente.trim().isEmpty ? 'Mostrador' : cliente.trim(),
      tarifa: tarifa,
      cantidadPuerco: cantidadPuerco,
      cantidadElote: cantidadElote,
      precioPuercoAplicado: precioPuerco,
      precioEloteAplicado: precioElote,
      horaRegistro: horaRegistro ?? ahora,
      horaEntrega: horaEntrega,
      horaEntregadoReal: entregado
          ? (historico ? (horaEntrega ?? horaRegistro ?? ahora) : ahora)
          : null,
      entregado: entregado,
      pagado: gratis ? true : pagado,
      sinMovimientoInventario: sinInventario,
      motivoRegalo: !gratis
          ? null
          : ((motivoRegalo?.trim().isNotEmpty ?? false)
                ? motivoRegalo!.trim()
                : 'Regalo'),
    );

    _pedidos.add(nuevo);
    _persistir(() => _db.guardarPedido(nuevo));

    if (entregado) {
      _ajustarInventarioPorEntrega(nuevo, entregando: true);
    }

    notifyListeners();
    return nuevo;
  }

  /// Alterna el estado de entrega validando que existan suficientes tamales
  /// **Listos** antes de marcar como entregado, y registra o limpia la hora
  /// exacta en que ocurrió la entrega (`horaEntregadoReal`).
  ///
  /// Devuelve `null` si la operación fue exitosa, o un mensaje descriptivo si
  /// falta inventario listo por sacar de la olla o el pedido es de una semana
  /// cerrada.
  String? alternarEntregado(String pedidoId) {
    final index = _pedidos.indexWhere((p) => p.id == pedidoId);
    if (index == -1) return null;

    final actual = _pedidos[index];
    if (actual.cancelado) return 'El pedido está cancelado.';
    if (actual.semanaCerrada) return _msgSoloLectura;

    final nuevoEstado = !actual.entregado;
    final hoy = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );

    if (nuevoEstado &&
        actual.horaEntrega != null &&
        DateTime(
          actual.horaEntrega!.year,
          actual.horaEntrega!.month,
          actual.horaEntrega!.day,
        ).isAfter(hoy)) {
      return 'Este pedido es para otro día: no se puede entregar todavía.';
    }

    if (nuevoEstado && !actual.sinMovimientoInventario) {
      final faltanPuerco = actual.cantidadPuerco - _inventario.puercoCocidos;
      final faltanElote = actual.cantidadElote - _inventario.eloteCocidos;

      if (faltanPuerco > 0 || faltanElote > 0) {
        final partes = <String>[
          if (faltanPuerco > 0) '$faltanPuerco de puerco',
          if (faltanElote > 0) '$faltanElote de elote',
        ];
        return 'Faltan ${partes.join(' y ')} en Listos (saca una olla o ajusta inventario).';
      }
    }

    final actualizado = actual.copyWith(
      entregado: nuevoEstado,
      horaEntregadoReal: nuevoEstado ? DateTime.now() : null,
      limpiarHoraEntregadoReal: !nuevoEstado,
    );
    _pedidos[index] = actualizado;
    _ajustarInventarioPorEntrega(actual, entregando: nuevoEstado);
    notifyListeners();

    _persistir(() => _db.guardarPedido(actualizado));
    return null;
  }

  /// Alterna el estado de pago de un pedido individual.
  ///
  /// No hace nada con pedidos cancelados, regalos (nunca se cobran) ni
  /// pedidos de semanas cerradas.
  void alternarPagado(String pedidoId) {
    final index = _pedidos.indexWhere((p) => p.id == pedidoId);
    if (index == -1) return;

    final actual = _pedidos[index];
    if (actual.cancelado || actual.esGratis || actual.semanaCerrada) return;

    final actualizado = actual.copyWith(pagado: !actual.pagado);
    _pedidos[index] = actualizado;
    notifyListeners();

    _persistir(() => _db.guardarPedido(actualizado));
  }

  /// Cancela un pedido conservándolo en el historial como `cancelado = true`
  /// y reingresando sus piezas a **Listos** si ya había sido marcado como entregado.
  ///
  /// No hace nada con pedidos ya cancelados o de semanas cerradas.
  void cancelarPedido(String pedidoId) {
    final index = _pedidos.indexWhere((p) => p.id == pedidoId);
    if (index == -1) return;

    final actual = _pedidos[index];
    if (actual.cancelado || actual.semanaCerrada) return;

    if (actual.entregado) {
      _ajustarInventarioPorEntrega(actual, entregando: false);
    }

    final cancelado = actual.copyWith(
      cancelado: true,
      entregado: false,
      pagado: false,
      limpiarHoraEntregadoReal: true,
    );
    _pedidos[index] = cancelado;
    notifyListeners();

    _persistir(() => _db.guardarPedido(cancelado));
  }

  /// Edita un pedido que aún no ha sido entregado ni cobrado y que pertenece a
  /// la semana actual.
  ///
  /// Conserva los precios con que se creó el pedido; solo si cambia la tarifa se
  /// recalculan con las tarifas vigentes (los regalos conservan precio cero).
  /// Si cambian las piezas o la tarifa se quita el precio especial. Registra la
  /// hora de edición en [Pedido.horaUltimaEdicion] sin tocar la de creación.
  /// Como el pedido todavía no se entrega, el inventario no se modifica.
  ///
  /// Devuelve `null` si todo salió bien o un mensaje descriptivo si no se pudo.
  String? editarPedido(
    String pedidoId, {
    required String cliente,
    required TipoTarifa tarifa,
    required int cantidadPuerco,
    required int cantidadElote,
    DateTime? horaEntrega,
  }) {
    final index = _pedidos.indexWhere((p) => p.id == pedidoId);
    if (index == -1) return 'No se encontró el pedido.';

    final actual = _pedidos[index];
    if (actual.semanaCerrada) return _msgSoloLectura;
    if (actual.cancelado || actual.esDevolucion) {
      return 'Este pedido no se puede editar.';
    }
    if (actual.entregado) return 'Ya fue entregado: no se puede editar.';
    if (actual.pagado) return 'Ya fue cobrado: no se puede editar.';
    if (cantidadPuerco + cantidadElote <= 0) {
      return 'El pedido debe tener al menos una pieza.';
    }

    final cambioTarifa = tarifa != actual.tarifa;
    final cambioPiezas =
        cantidadPuerco != actual.cantidadPuerco ||
        cantidadElote != actual.cantidadElote;

    // Solo se repreciaría con tarifas nuevas si cambió la tarifa y no es regalo.
    final repreciar = cambioTarifa && !actual.esGratis;
    final vigentes = _preciosVigentes(tarifa);

    final editado = actual.copyWith(
      cliente: cliente.trim().isEmpty ? 'Mostrador' : cliente.trim(),
      tarifa: tarifa,
      cantidadPuerco: cantidadPuerco,
      cantidadElote: cantidadElote,
      precioPuercoAplicado: repreciar ? vigentes.puerco : null,
      precioEloteAplicado: repreciar ? vigentes.elote : null,
      horaEntrega: horaEntrega,
      limpiarHoraEntrega: horaEntrega == null,
      limpiarPrecioEspecial: cambioPiezas || cambioTarifa,
      horaUltimaEdicion: DateTime.now(),
    );

    _pedidos[index] = editado;
    notifyListeners();
    _persistir(() => _db.guardarPedido(editado));
    return null;
  }

  /// Fija, cambia o quita el precio especial (total acordado) de un pedido.
  ///
  /// Se permite mientras el pedido sea de la semana actual y no esté cobrado
  /// ni cancelado. Pasar [nuevoTotal] en `null` quita el precio especial.
  ///
  /// Devuelve `null` si todo salió bien o un mensaje descriptivo si no se pudo.
  String? fijarPrecioEspecial(String pedidoId, double? nuevoTotal) {
    final index = _pedidos.indexWhere((p) => p.id == pedidoId);
    if (index == -1) return 'No se encontró el pedido.';

    final actual = _pedidos[index];
    if (actual.semanaCerrada) return _msgSoloLectura;
    if (actual.cancelado || actual.esDevolucion) {
      return 'Este pedido no admite precio especial.';
    }
    if (actual.esGratis) return 'Un regalo no admite precio especial.';
    if (actual.pagado) return 'Ya fue cobrado: no se puede cambiar el precio.';
    if (nuevoTotal != null && nuevoTotal <= 0) {
      return 'El precio debe ser mayor que cero (para regalos usa Gratis).';
    }

    // Si coincide con el total calculado, equivale a no tener precio especial.
    final fijo =
        (nuevoTotal == null ||
            (nuevoTotal - actual.totalCalculado).abs() < 0.005)
        ? null
        : nuevoTotal;

    final actualizado = actual.copyWith(
      precioEspecial: fijo,
      limpiarPrecioEspecial: fijo == null,
      horaUltimaEdicion: DateTime.now(),
    );
    _pedidos[index] = actualizado;
    notifyListeners();
    _persistir(() => _db.guardarPedido(actualizado));
    return null;
  }

  /// Registra una devolución de mercancía a nombre de [cliente] sin alterar
  /// sus pedidos originales, descontando su importe de su cuenta por cobrar
  /// y reingresando las piezas a congelado o listo (caliente).
  void registrarDevolucionCliente({
    required String cliente,
    required int devueltosPuerco,
    required int devueltosElote,
    bool regresarACongelado = true,
  }) {
    if (devueltosPuerco <= 0 && devueltosElote <= 0) return;

    final pedidosCliente = _pedidos
        .where((p) => p.cliente == cliente && !p.esDevolucion && !p.cancelado)
        .toList();
    final ultimoPedido = pedidosCliente.isNotEmpty ? pedidosCliente.last : null;

    final tarifaAplicada = ultimoPedido?.tarifa ?? TipoTarifa.tienda;
    final vigentes = _preciosVigentes(tarifaAplicada);
    final precioPuerco = ultimoPedido?.precioPuercoAplicado ?? vigentes.puerco;
    final precioElote = ultimoPedido?.precioEloteAplicado ?? vigentes.elote;

    final ahora = DateTime.now();
    final devolucion = Pedido(
      id: ahora.microsecondsSinceEpoch.toString(),
      cliente: cliente,
      tarifa: tarifaAplicada,
      cantidadPuerco: devueltosPuerco,
      cantidadElote: devueltosElote,
      precioPuercoAplicado: precioPuerco,
      precioEloteAplicado: precioElote,
      horaRegistro: ahora,
      horaEntregadoReal: ahora,
      entregado: true,
      pagado: false,
      esDevolucion: true,
    );

    _pedidos.add(devolucion);

    if (regresarACongelado) {
      _inventario = _inventario.copyWith(
        puercoCongelados: _inventario.puercoCongelados + devueltosPuerco,
        eloteCongelados: _inventario.eloteCongelados + devueltosElote,
      );
    } else {
      _inventario = _inventario.copyWith(
        puercoCocidos: _inventario.puercoCocidos + devueltosPuerco,
        eloteCocidos: _inventario.eloteCocidos + devueltosElote,
      );
    }

    notifyListeners();
    _persistir(() => _db.guardarPedido(devolucion));
    _persistir(() => _db.guardarInventario(_inventario));
  }

  /// Descuenta o reintegra tamales cocidos listos al cambiar el estado de entrega.
  void _ajustarInventarioPorEntrega(Pedido pedido, {required bool entregando}) {
    // Pedidos históricos ya entregados no mueven el inventario de hoy.
    if (pedido.sinMovimientoInventario) return;
    if (entregando) {
      _inventario = _inventario.copyWith(
        puercoCocidos: (_inventario.puercoCocidos - pedido.cantidadPuerco)
            .clamp(0, 99999),
        eloteCocidos: (_inventario.eloteCocidos - pedido.cantidadElote).clamp(
          0,
          99999,
        ),
        puercoVendidosHoy:
            _inventario.puercoVendidosHoy + pedido.cantidadPuerco,
        eloteVendidosHoy: _inventario.eloteVendidosHoy + pedido.cantidadElote,
      );
    } else {
      _inventario = _inventario.copyWith(
        puercoCocidos: _inventario.puercoCocidos + pedido.cantidadPuerco,
        eloteCocidos: _inventario.eloteCocidos + pedido.cantidadElote,
        puercoVendidosHoy:
            (_inventario.puercoVendidosHoy - pedido.cantidadPuerco).clamp(
              0,
              99999,
            ),
        eloteVendidosHoy: (_inventario.eloteVendidosHoy - pedido.cantidadElote)
            .clamp(0, 99999),
      );
    }
    _persistir(() => _db.guardarInventario(_inventario));
  }

  // --- Resumen y cuentas por cobrar ---

  /// Filtra los movimientos pertenecientes a una semana específica.
  List<Pedido> pedidosPorSemana(String semanaId) {
    return _pedidos.where((p) => p.semanaId == semanaId).toList();
  }

  /// Agrupa todos los movimientos abiertos (`!pagado && !cancelado`) por cliente.
  Map<String, List<Pedido>> get deudasPorCliente {
    final pendientes = _pedidos.where((p) => !p.pagado && !p.cancelado);
    final Map<String, List<Pedido>> agrupados = {};

    for (final movimiento in pendientes) {
      agrupados.putIfAbsent(movimiento.cliente, () => []).add(movimiento);
    }
    return agrupados;
  }

  /// Liquida todos los pedidos y devoluciones pendientes de [cliente],
  /// marcando además como `entregado: true` (con su hora de entrega) aquellos
  /// pedidos que aún no lo estaban.
  void liquidarDeudaCliente(String cliente) {
    final modificados = <Pedido>[];
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);

    for (int i = 0; i < _pedidos.length; i++) {
      final actual = _pedidos[i];

      final esFuturo =
          actual.horaEntrega != null &&
          DateTime(
            actual.horaEntrega!.year,
            actual.horaEntrega!.month,
            actual.horaEntrega!.day,
          ).isAfter(hoy);

      if (!actual.entregado && !actual.esDevolucion && !esFuturo) {
        _ajustarInventarioPorEntrega(actual, entregando: true);
      }

      if (actual.cliente == cliente &&
          !actual.pagado &&
          !actual.cancelado &&
          !actual.semanaCerrada) {
        if (!actual.entregado && !actual.esDevolucion) {
          _ajustarInventarioPorEntrega(actual, entregando: true);
        }
        final liquidado = actual.copyWith(
          pagado: true,
          entregado: true,
          horaEntregadoReal: actual.horaEntregadoReal ?? ahora,
        );
        _pedidos[i] = liquidado;
        modificados.add(liquidado);
      }
    }
    notifyListeners();
    _persistir(() => _db.guardarVariosPedidos(modificados));
  }

  /// Archiva bajo [etiquetaSemana] los movimientos de la semana actual que ya
  /// están **cerrados por completo**: los cancelados y los que están cobrados
  /// **y** entregados. Los pedidos con algo pendiente (por cobrar o por
  /// entregar) siguen abiertos, porque una vez archivados son de solo lectura.
  void cerrarSemana(String etiquetaSemana) {
    final modificados = <Pedido>[];
    for (int i = 0; i < _pedidos.length; i++) {
      final p = _pedidos[i];
      if (p.semanaId == 'actual' &&
          (p.cancelado || (p.pagado && p.entregado))) {
        final archivado = p.copyWith(semanaId: etiquetaSemana);
        _pedidos[i] = archivado;
        modificados.add(archivado);
      }
    }
    notifyListeners();
    _persistir(() => _db.guardarVariosPedidos(modificados));
  }
}

/// Modalidad de precio aplicable a un pedido.
enum TipoTarifa {
  /// Venta directa al público general.
  publico,

  /// Venta a tiendas o revendedores con precio preferencial.
  tienda,
}

/// Representa un pedido individual, una devolución de mercancía o una orden cancelada.
///
/// Congela los precios unitarios vigentes al momento de registrarse para que
/// cambios futuros en [ConfiguracionPrecios] no alteren el historial ni los
/// cortes semanales.
class Pedido {
  /// Identificador único del movimiento.
  final String id;

  /// Nombre del cliente o tienda (`'Mostrador'` por defecto).
  final String cliente;

  /// Modalidad de precio aplicada al movimiento.
  final TipoTarifa tarifa;

  /// Cantidad de tamales de puerco involucrados en el movimiento.
  final int cantidadPuerco;

  /// Cantidad de tamales de elote involucrados en el movimiento.
  final int cantidadElote;

  /// Precio unitario aplicado por cada pieza de puerco.
  final double precioPuercoAplicado;

  /// Precio unitario aplicado por cada pieza de elote.
  final double precioEloteAplicado;

  /// Fecha y hora exacta en que se registró (creó) el movimiento. Nunca cambia.
  final DateTime horaRegistro;

  /// Hora programada de entrega (`null` si es entrega inmediata).
  final DateTime? horaEntrega;

  /// Fecha y hora exacta en que el pedido fue marcado como entregado (`null` si aún no se entrega).
  final DateTime? horaEntregadoReal;

  /// Indica si la mercancía ya fue entregada físicamente.
  final bool entregado;

  /// Indica si el pedido ya fue cobrado o la devolución ya fue aplicada a un corte.
  final bool pagado;

  /// Identificador de la semana contable (`'actual'` mientras siga abierta).
  final String semanaId;

  /// Indica si este registro corresponde a una devolución de mercancía (`true`)
  /// que resta saldo al cliente sin borrar sus pedidos originales.
  final bool esDevolucion;

  /// Indica si el pedido fue cancelado (`true`), conservándose en el historial
  /// con impacto monetario cero (`0.0`).
  final bool cancelado;

  /// Total acordado que sustituye al calculado por piezas (precio especial,
  /// por ejemplo para familiares). `null` si el pedido usa los precios normales.
  final double? precioEspecial;

  /// Motivo del regalo (Tienda, Cliente, Familia o texto propio). `null` si el
  /// pedido no es un regalo o es un regalo antiguo sin motivo registrado.
  final String? motivoRegalo;

  /// Última vez que se editó el pedido (datos o precio especial). `null` si
  /// nunca se editó. La creación se conserva aparte en [horaRegistro].
  final DateTime? horaUltimaEdicion;

  /// `true` cuando el pedido se registró **ya entregado y con fecha pasada**
  /// (por ejemplo, uno de ayer capturado hoy). Su entrega no mueve el
  /// inventario actual, porque los tamales salieron de otra jornada.
  final bool sinMovimientoInventario;

  /// Crea una instancia inmutable de [Pedido].
  const Pedido({
    required this.id,
    required this.cliente,
    required this.tarifa,
    required this.cantidadPuerco,
    required this.cantidadElote,
    required this.precioPuercoAplicado,
    required this.precioEloteAplicado,
    required this.horaRegistro,
    this.horaEntrega,
    this.horaEntregadoReal,
    this.entregado = false,
    this.pagado = false,
    this.semanaId = 'actual',
    this.esDevolucion = false,
    this.cancelado = false,
    this.precioEspecial,
    this.motivoRegalo,
    this.horaUltimaEdicion,
    this.sinMovimientoInventario = false,
  });

  /// Suma total de piezas incluidas en el movimiento.
  int get totalPiezas => cantidadPuerco + cantidadElote;

  /// Suma de piezas por sus precios aplicados, **ignorando** cualquier
  /// [precioEspecial]. Sirve para mostrar el total original.
  double get totalCalculado =>
      (cantidadPuerco * precioPuercoAplicado) +
      (cantidadElote * precioEloteAplicado);

  /// Indica si el pedido tiene un precio especial acordado.
  bool get tienePrecioEspecial => precioEspecial != null;

  /// Importe monetario bruto del movimiento (`>= 0`): el [precioEspecial] si
  /// existe; de lo contrario, el [totalCalculado] por piezas.
  double get importeBruto => precioEspecial ?? totalCalculado;

  /// Impacto monetario neto (`0.0` si está [cancelado], negativo si [esDevolucion]).
  double get totalPesos {
    if (cancelado) return 0.0;
    return esDevolucion ? -importeBruto : importeBruto;
  }

  /// Indica si el pedido es una cortesía (precios aplicados en cero).
  bool get esGratis => precioPuercoAplicado == 0 && precioEloteAplicado == 0;

  /// Indica si el pedido pertenece a una semana ya cerrada. Esos pedidos son
  /// **de solo lectura**: no se editan, cobran, entregan ni cancelan.
  bool get semanaCerrada => semanaId != 'actual';

  /// Devuelve una copia modificando únicamente los campos especificados.
  ///
  /// Los parámetros `limpiar...` permiten volver a `null` un campo opcional,
  /// algo que no se puede expresar pasando `null` directamente.
  Pedido copyWith({
    String? id,
    String? cliente,
    TipoTarifa? tarifa,
    int? cantidadPuerco,
    int? cantidadElote,
    double? precioPuercoAplicado,
    double? precioEloteAplicado,
    DateTime? horaRegistro,
    DateTime? horaEntrega,
    bool limpiarHoraEntrega = false,
    DateTime? horaEntregadoReal,
    bool limpiarHoraEntregadoReal = false,
    bool? entregado,
    bool? pagado,
    String? semanaId,
    bool? esDevolucion,
    bool? cancelado,
    double? precioEspecial,
    bool limpiarPrecioEspecial = false,
    String? motivoRegalo,
    DateTime? horaUltimaEdicion,
    bool? sinMovimientoInventario,
  }) {
    return Pedido(
      id: id ?? this.id,
      cliente: cliente ?? this.cliente,
      tarifa: tarifa ?? this.tarifa,
      cantidadPuerco: cantidadPuerco ?? this.cantidadPuerco,
      cantidadElote: cantidadElote ?? this.cantidadElote,
      precioPuercoAplicado: precioPuercoAplicado ?? this.precioPuercoAplicado,
      precioEloteAplicado: precioEloteAplicado ?? this.precioEloteAplicado,
      horaRegistro: horaRegistro ?? this.horaRegistro,
      horaEntrega: limpiarHoraEntrega
          ? null
          : (horaEntrega ?? this.horaEntrega),
      horaEntregadoReal: limpiarHoraEntregadoReal
          ? null
          : (horaEntregadoReal ?? this.horaEntregadoReal),
      entregado: entregado ?? this.entregado,
      pagado: pagado ?? this.pagado,
      semanaId: semanaId ?? this.semanaId,
      esDevolucion: esDevolucion ?? this.esDevolucion,
      cancelado: cancelado ?? this.cancelado,
      precioEspecial: limpiarPrecioEspecial
          ? null
          : (precioEspecial ?? this.precioEspecial),
      motivoRegalo: motivoRegalo ?? this.motivoRegalo,
      horaUltimaEdicion: horaUltimaEdicion ?? this.horaUltimaEdicion,
      sinMovimientoInventario:
          sinMovimientoInventario ?? this.sinMovimientoInventario,
    );
  }

  /// Serializa el movimiento a un mapa clave-valor para Supabase.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'cliente': cliente,
      'tarifa': tarifa.name,
      'cantidadPuerco': cantidadPuerco,
      'cantidadElote': cantidadElote,
      'precioPuercoAplicado': precioPuercoAplicado,
      'precioEloteAplicado': precioEloteAplicado,
      'horaRegistro': horaRegistro.toIso8601String(),
      'horaEntrega': horaEntrega?.toIso8601String(),
      'horaEntregadoReal': horaEntregadoReal?.toIso8601String(),
      'entregado': entregado,
      'pagado': pagado,
      'semanaId': semanaId,
      'esDevolucion': esDevolucion,
      'cancelado': cancelado,
      'precioEspecial': precioEspecial,
      'motivoRegalo': motivoRegalo,
      'horaUltimaEdicion': horaUltimaEdicion?.toIso8601String(),
      'sinMovimientoInventario': sinMovimientoInventario,
    };
  }

  /// Reconstruye un [Pedido] a partir de un mapa proveniente de Supabase.
  ///
  /// Los pedidos guardados antes de existir los campos opcionales
  /// (`precioEspecial`, `motivoRegalo`, `horaUltimaEdicion`) no traen esas
  /// claves y se cargan con valor `null`.
  factory Pedido.fromMap(Map<String, dynamic> map) {
    return Pedido(
      id: map['id'] ?? '',
      cliente: map['cliente'] ?? 'Mostrador',
      tarifa: TipoTarifa.values.firstWhere(
        (t) => t.name == map['tarifa'],
        orElse: () => TipoTarifa.publico,
      ),
      cantidadPuerco: map['cantidadPuerco'] ?? 0,
      cantidadElote: map['cantidadElote'] ?? 0,
      precioPuercoAplicado: (map['precioPuercoAplicado'] ?? 0).toDouble(),
      precioEloteAplicado: (map['precioEloteAplicado'] ?? 0).toDouble(),
      horaRegistro: DateTime.parse(map['horaRegistro']),
      horaEntrega: map['horaEntrega'] != null
          ? DateTime.parse(map['horaEntrega'])
          : null,
      horaEntregadoReal: map['horaEntregadoReal'] != null
          ? DateTime.parse(map['horaEntregadoReal'])
          : null,
      entregado: map['entregado'] ?? false,
      pagado: map['pagado'] ?? false,
      semanaId: map['semanaId'] ?? 'actual',
      esDevolucion: map['esDevolucion'] ?? false,
      cancelado: map['cancelado'] ?? false,
      precioEspecial: (map['precioEspecial'] as num?)?.toDouble(),
      motivoRegalo: map['motivoRegalo'] as String?,
      horaUltimaEdicion: map['horaUltimaEdicion'] != null
          ? DateTime.parse(map['horaUltimaEdicion'])
          : null,
      sinMovimientoInventario: map['sinMovimientoInventario'] ?? false,
    );
  }
}

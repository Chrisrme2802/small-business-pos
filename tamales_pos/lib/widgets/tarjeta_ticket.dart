import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/pedido.dart';
import '../services/compartir_service.dart';
import 'titulo_marcador.dart';

/// Abre un diálogo modal centrando el recibo digital [TarjetaTicket] de [pedido]
/// junto con sus opciones para compartir el ticket formal o cerrar.
Future<void> mostrarTicket(BuildContext context, Pedido pedido) {
  return showDialog(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TarjetaTicket(pedido: pedido),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cerrar'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Comprobante visual de un pedido dentro de la interfaz de la aplicación.
///
/// Conserva la estética cálida de la app para consulta rápida y genera aparte
/// un **ticket formal tipo nota de venta térmica** en PNG de alta resolución
/// al pulsar **Compartir ticket**.
///
/// Además del desglose normal, el ticket indica cuando el pedido es un
/// **regalo** (con su motivo), cuando tiene un **precio especial** (subtotal,
/// diferencia y total) y cuando fue **editado** después de su creación.
class TarjetaTicket extends StatefulWidget {
  /// Pedido cuyos detalles se renderizan en el comprobante.
  final Pedido pedido;

  /// Crea una instancia de [TarjetaTicket].
  const TarjetaTicket({super.key, required this.pedido});

  @override
  State<TarjetaTicket> createState() => _TarjetaTicketState();
}

class _TarjetaTicketState extends State<TarjetaTicket> {
  /// Llave del botón compartir para anclar la hoja de compartir (iPad).
  final GlobalKey _botonCompartirKey = GlobalKey();

  /// Evita pulsaciones múltiples mientras se renderiza y comparte el ticket PNG.
  bool _compartiendo = false;

  /// Ancho en píxeles del ticket formal exportado.
  static const double _anchoTicket = 580;

  /// Formateador de moneda en pesos mexicanos (`$0.00`).
  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
  );

  /// Formato de fecha y hora usado en el ticket formal.
  static final DateFormat _fechaHora = DateFormat('dd/MM/yyyy  HH:mm');

  /// Devuelve un folio corto y legible a partir de [Pedido.id].
  String get _folioLegible {
    final limpio = widget.pedido.id.trim();
    if (limpio.length <= 8) return '#$limpio';
    return '#${limpio.substring(limpio.length - 8)}';
  }

  /// `true` si el pedido es un regalo vigente.
  bool get _esRegalo =>
      widget.pedido.esGratis &&
      !widget.pedido.cancelado &&
      !widget.pedido.esDevolucion;

  /// `true` si el pedido tiene un precio especial vigente.
  bool get _conPrecioEspecial =>
      widget.pedido.tienePrecioEspecial && !widget.pedido.cancelado;

  /// Diferencia entre el precio especial y el total calculado, con signo
  /// (por ejemplo `-$30.00`).
  String get _diferenciaPrecioEspecial {
    final d = widget.pedido.precioEspecial! - widget.pedido.totalCalculado;
    return '${d < 0 ? '-' : '+'}${_moneda.format(d.abs())}';
  }

  /// Etiqueta de la diferencia: descuento si baja el total, ajuste si lo sube.
  String get _etiquetaPrecioEspecial =>
      widget.pedido.precioEspecial! < widget.pedido.totalCalculado
      ? 'Descuento (precio especial)'
      : 'Ajuste (precio especial)';

  /// Revisa si es gratis y, si no, devuelve el valor formateado en pesos.
  String _importe(double valor) =>
      widget.pedido.esGratis ? 'GRATIS' : _moneda.format(valor);

  /// Texto del estatus del pedido para el ticket y el portapapeles.
  String get _textoEstatus {
    final p = widget.pedido;
    if (p.cancelado) return 'CANCELADO';
    if (p.esGratis) return 'CORTESÍA';
    return p.pagado ? 'PAGADO' : 'PENDIENTE DE PAGO';
  }

  /// Dibuja el ticket formal sobre [canvas] y devuelve la coordenada `y` final.
  ///
  /// Si [altoFondo] es mayor que cero, pinta primero el fondo blanco y el
  /// borde con esa altura. Se llama dos veces: una con `0` para medir el alto
  /// real del contenido y otra para dibujar con fondo y borde exactos.
  double _renderizarTicketFormal(Canvas canvas, double altoFondo) {
    final p = widget.pedido;
    const double ancho = _anchoTicket;
    const double margenX = 36;
    const double anchoUtil = ancho - (margenX * 2);

    if (altoFondo > 0) {
      final rectTotal = Rect.fromLTWH(0, 0, ancho, altoFondo);
      canvas.drawRect(rectTotal, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawRect(
        rectTotal.deflate(6),
        Paint()
          ..color = const Color(0xFFD4D4D8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }

    TextPainter crearTexto(
      String texto, {
      double size = 20,
      FontWeight weight = FontWeight.w500,
      Color color = const Color(0xFF111827),
      TextAlign align = TextAlign.left,
    }) {
      final tp = TextPainter(
        text: TextSpan(
          text: texto,
          style: TextStyle(
            fontFamily: 'Consolas',
            fontFamilyFallback: const ['Courier New', 'monospace'],
            fontSize: size,
            fontWeight: weight,
            color: color,
            letterSpacing: 0.4,
          ),
        ),
        textAlign: align,
        textDirection: ui.TextDirection.ltr,
      );
      tp.layout(maxWidth: anchoUtil);
      return tp;
    }

    double y = 36;

    void dibujarCentrado(
      String texto, {
      double size = 20,
      FontWeight weight = FontWeight.w500,
      Color color = const Color(0xFF111827),
      double espacioDespues = 6,
    }) {
      final tp = crearTexto(
        texto,
        size: size,
        weight: weight,
        color: color,
        align: TextAlign.center,
      );
      tp.paint(canvas, Offset((ancho - tp.width) / 2, y));
      y += tp.height + espacioDespues;
    }

    void dibujarFila(
      String izquierda,
      String derecha, {
      double size = 19,
      FontWeight weight = FontWeight.w500,
      Color color = const Color(0xFF111827),
      double espacioDespues = 8,
    }) {
      final tpIzq = crearTexto(
        izquierda,
        size: size,
        weight: weight,
        color: color,
      );
      final tpDer = crearTexto(
        derecha,
        size: size,
        weight: weight,
        color: color,
      );
      tpIzq.paint(canvas, Offset(margenX, y));
      tpDer.paint(canvas, Offset(ancho - margenX - tpDer.width, y));
      y +=
          (tpIzq.height > tpDer.height ? tpIzq.height : tpDer.height) +
          espacioDespues;
    }

    void dibujarSeparador({String caracter = '-'}) {
      final linea = List.filled(42, caracter).join();
      final tp = crearTexto(
        linea,
        size: 18,
        color: const Color(0xFF6B7280),
        align: TextAlign.center,
      );
      tp.paint(canvas, Offset((ancho - tp.width) / 2, y));
      y += tp.height + 10;
    }

    final subtotalPuerco = p.cantidadPuerco * p.precioPuercoAplicado;
    final subtotalElote = p.cantidadElote * p.precioEloteAplicado;
    final tarifaTexto = p.tarifa == TipoTarifa.tienda ? 'TIENDA' : 'PÚBLICO';

    final colorEstatus = p.cancelado
        ? const Color(0xFFB91C1C)
        : (p.esGratis
              ? const Color(0xFF5E35B1)
              : (p.pagado ? const Color(0xFF15803D) : const Color(0xFFB45309)));

    // 1. Encabezado comercial
    dibujarCentrado(
      'TAMALES',
      size: 32,
      weight: FontWeight.w800,
      espacioDespues: 4,
    );
    dibujarCentrado(
      'NOTA DE VENTA',
      size: 18,
      weight: FontWeight.w700,
      color: const Color(0xFF4B5563),
      espacioDespues: 14,
    );

    dibujarSeparador(caracter: '=');

    // 2. Datos del comprobante
    dibujarFila('FOLIO:', _folioLegible, weight: FontWeight.w700);
    dibujarFila('FECHA:', _fechaHora.format(p.horaRegistro));
    if (p.horaUltimaEdicion != null) {
      dibujarFila('EDITADO:', _fechaHora.format(p.horaUltimaEdicion!));
    }
    dibujarFila('CLIENTE:', p.cliente.toUpperCase(), weight: FontWeight.w700);
    dibujarFila('TARIFA:', tarifaTexto);
    if (_esRegalo && p.motivoRegalo != null) {
      dibujarFila('MOTIVO:', p.motivoRegalo!.toUpperCase());
    }
    dibujarFila(
      'ESTATUS:',
      _textoEstatus,
      weight: FontWeight.w700,
      color: colorEstatus,
      espacioDespues: 12,
    );

    dibujarSeparador();

    // 3. Encabezado de tabla de conceptos
    dibujarFila(
      'CANT  CONCEPTO',
      'IMPORTE',
      size: 17,
      weight: FontWeight.w700,
      color: const Color(0xFF4B5563),
      espacioDespues: 10,
    );

    // 4. Renglones de productos
    if (p.cantidadPuerco > 0) {
      dibujarFila(
        '${p.cantidadPuerco.toString().padLeft(2)} × Tamal de puerco',
        _importe(subtotalPuerco),
        size: 20,
        weight: FontWeight.w700,
        espacioDespues: 2,
      );
      dibujarFila(
        '     Precio unitario: ${_importe(p.precioPuercoAplicado)}',
        '',
        size: 16,
        color: const Color(0xFF4B5563),
        espacioDespues: 12,
      );
    }

    if (p.cantidadElote > 0) {
      dibujarFila(
        '${p.cantidadElote.toString().padLeft(2)} × Tamal de elote',
        _importe(subtotalElote),
        size: 20,
        weight: FontWeight.w700,
        espacioDespues: 2,
      );
      dibujarFila(
        '     Precio unitario: ${_importe(p.precioEloteAplicado)}',
        '',
        size: 16,
        color: const Color(0xFF4B5563),
        espacioDespues: 12,
      );
    }

    dibujarSeparador(caracter: '=');

    // 5. Totales
    dibujarFila(
      'PIEZAS TOTALES:',
      '${p.totalPiezas} pzas',
      size: 19,
      weight: FontWeight.w600,
      espacioDespues: 8,
    );
    if (_conPrecioEspecial) {
      dibujarFila(
        'SUBTOTAL:',
        _moneda.format(p.totalCalculado),
        size: 19,
        espacioDespues: 6,
      );
      dibujarFila(
        'PRECIO ESPECIAL:',
        _diferenciaPrecioEspecial,
        size: 19,
        weight: FontWeight.w700,
        color: const Color(0xFFB45309),
        espacioDespues: 6,
      );
      dibujarCentrado(
        'Total acordado con el cliente',
        size: 14,
        color: const Color(0xFF6B7280),
        espacioDespues: 10,
      );
    }
    dibujarFila(
      'TOTAL A PAGAR:',
      _importe(p.totalPesos),
      size: 26,
      weight: FontWeight.w800,
      espacioDespues: 16,
    );

    dibujarSeparador();

    // 6. Pie del ticket
    dibujarCentrado(
      '¡GRACIAS POR SU PREFERENCIA!',
      size: 18,
      weight: FontWeight.w700,
      espacioDespues: 4,
    );
    dibujarCentrado(
      'Conserve este comprobante para cualquier aclaración',
      size: 14,
      color: const Color(0xFF6B7280),
      espacioDespues: 0,
    );

    return y;
  }

  /// Genera en memoria el ticket formal como bytes PNG.
  ///
  /// Dibuja en dos pasadas: la primera mide el alto real del contenido y la
  /// segunda lo pinta con fondo y borde de esa altura exacta.
  Future<Uint8List> _generarImagenTicketFormal() async {
    final medidor = ui.PictureRecorder();
    final alto = _renderizarTicketFormal(Canvas(medidor), 0) + 28;
    medidor.endRecording().dispose();

    final recorder = ui.PictureRecorder();
    _renderizarTicketFormal(Canvas(recorder), alto);
    final picture = recorder.endRecording();
    final image = await picture.toImage(_anchoTicket.toInt(), alto.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  /// Genera el ticket formal en PNG y lo comparte según la plataforma: hoja
  /// nativa en móvil, descarga o compartir del navegador en web y guardado en
  /// Descargas en escritorio (ver `compartirPng`).
  Future<void> _compartirTicketFormal() async {
    if (_compartiendo) return;
    setState(() => _compartiendo = true);

    try {
      final png = await _generarImagenTicketFormal();
      final nombre = 'Ticket_Tamales_${_folioLegible.replaceAll('#', '')}.png';

      // Ancla de la hoja de compartir (necesaria en iPad).
      final caja =
          _botonCompartirKey.currentContext?.findRenderObject() as RenderBox?;
      final origen = caja == null
          ? null
          : caja.localToGlobal(Offset.zero) & caja.size;

      final mensaje = await compartirPng(
        bytes: png,
        nombreArchivo: nombre,
        titulo: 'Ticket Tamales',
        origen: origen,
      );
      if (mensaje != null && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mensaje)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar el ticket: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _compartiendo = false);
    }
  }

  /// Copia un resumen estructurado en texto plano al portapapeles.
  Future<void> _copiarTexto() async {
    final p = widget.pedido;
    final lineas = <String>[
      'TAMALES · Nota de Venta $_folioLegible',
      'Cliente: ${p.cliente}',
      'Tarifa: ${p.tarifa == TipoTarifa.tienda ? 'Tienda' : 'Público'}',
      'Fecha: ${DateFormat('dd/MM/yyyy HH:mm').format(p.horaRegistro)}',
      if (p.horaUltimaEdicion != null)
        'Editado: ${DateFormat('dd/MM/yyyy HH:mm').format(p.horaUltimaEdicion!)}',
      if (_esRegalo && p.motivoRegalo != null)
        'Motivo del regalo: ${p.motivoRegalo}',
      'Estatus: ${p.cancelado ? 'CANCELADO' : (p.esGratis ? 'Regalo' : (p.pagado ? 'Pagado' : 'Por cobrar'))}',
      '---',
      if (p.cantidadPuerco > 0)
        '${p.cantidadPuerco} × Tamal de puerco (${_importe(p.precioPuercoAplicado)} c/u) = ${_importe(p.cantidadPuerco * p.precioPuercoAplicado)}',
      if (p.cantidadElote > 0)
        '${p.cantidadElote} × Tamal de elote (${_importe(p.precioEloteAplicado)} c/u) = ${_importe(p.cantidadElote * p.precioEloteAplicado)}',
      '---',
      if (_conPrecioEspecial) ...[
        'Subtotal: ${_moneda.format(p.totalCalculado)}',
        'Precio especial: $_diferenciaPrecioEspecial (total acordado)',
      ],
      'TOTAL (${p.totalPiezas} pzas): ${_importe(p.totalPesos)}',
    ];

    await Clipboard.setData(ClipboardData(text: lineas.join('\n')));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket copiado al portapapeles')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pedido = widget.pedido;
    final subtotalPuerco = pedido.cantidadPuerco * pedido.precioPuercoAplicado;
    final subtotalElote = pedido.cantidadElote * pedido.precioEloteAplicado;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Vista cálida dentro de la app
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEF),
            border: Border.all(color: Colors.black54),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(child: TituloMarcador('Tamales')),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _folioLegible,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      pedido.cliente,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (pedido.cancelado)
                    _construirEtiquetaEstado(
                      texto: 'CANCELADO',
                      fondo: Colors.red.shade100,
                      colorTexto: Colors.red.shade900,
                    )
                  else if (_esRegalo)
                    _construirEtiquetaEstado(
                      texto: 'REGALO',
                      fondo: const Color(0xFFD1C4E9),
                      colorTexto: const Color(0xFF5E35B1),
                    )
                  else
                    _construirEtiquetaEstado(
                      texto: pedido.pagado ? 'PAGADO' : 'POR COBRAR',
                      fondo: pedido.pagado
                          ? const Color(0xFFD9F99D)
                          : Colors.amber.shade100,
                      colorTexto: Colors.black87,
                    ),
                ],
              ),
              const SizedBox(height: 10),

              _construirFilaMetadato(
                etiqueta: 'Tarifa',
                valor: pedido.tarifa == TipoTarifa.tienda
                    ? 'Tienda'
                    : 'Público',
              ),
              _construirFilaMetadato(
                etiqueta: 'Registrado',
                valor: DateFormat('dd/MM/yyyy HH:mm')
                    .format(pedido.horaRegistro),
              ),
              if (pedido.horaUltimaEdicion != null)
                _construirFilaMetadato(
                  etiqueta: 'Editado',
                  valor: DateFormat('dd/MM/yyyy HH:mm')
                      .format(pedido.horaUltimaEdicion!),
                ),
              if (_esRegalo && pedido.motivoRegalo != null)
                _construirFilaMetadato(
                  etiqueta: 'Motivo del regalo',
                  valor: pedido.motivoRegalo!,
                ),

              const Divider(height: 22),

              if (pedido.cantidadPuerco > 0)
                _construirRenglonProducto(
                  nombre: 'Tamal de puerco',
                  cantidad: pedido.cantidadPuerco,
                  precioUnitario: pedido.precioPuercoAplicado,
                  subtotal: subtotalPuerco,
                ),
              if (pedido.cantidadElote > 0) ...[
                if (pedido.cantidadPuerco > 0) const SizedBox(height: 10),
                _construirRenglonProducto(
                  nombre: 'Tamal de elote',
                  cantidad: pedido.cantidadElote,
                  precioUnitario: pedido.precioEloteAplicado,
                  subtotal: subtotalElote,
                ),
              ],

              const Divider(height: 22),

              if (_conPrecioEspecial) ...[
                _construirFilaMetadato(
                  etiqueta: 'Subtotal',
                  valor: _moneda.format(pedido.totalCalculado),
                ),
                _construirFilaMetadato(
                  etiqueta: _etiquetaPrecioEspecial,
                  valor: _diferenciaPrecioEspecial,
                ),
                const SizedBox(height: 2),
                Text(
                  'Total acordado con el cliente',
                  style: TextStyle(fontSize: 11, color: Colors.orange.shade800),
                ),
                const Divider(height: 22),
              ],

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TOTAL',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        '${pedido.totalPiezas} pieza(s) en total',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _importe(pedido.totalPesos),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      decoration: pedido.cancelado
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                '¡Gracias por su preferencia!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Acciones de exportación
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                key: _botonCompartirKey,
                onPressed: _compartiendo ? null : _compartirTicketFormal,
                icon: _compartiendo
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.receipt_long, size: 18),
                label: const Text('Compartir ticket'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _copiarTexto,
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copiar'),
            ),
          ],
        ),
      ],
    );
  }

  /// Construye una insignia compacta para el estatus financiero o de cancelación.
  Widget _construirEtiquetaEstado({
    required String texto,
    required Color fondo,
    required Color colorTexto,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 11,
          color: colorTexto,
        ),
      ),
    );
  }

  /// Construye un renglón clave-valor alineado para los metadatos del pedido.
  Widget _construirFilaMetadato({
    required String etiqueta,
    required String valor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(fontSize: 13, color: Colors.black54),
          ),
          Text(
            valor,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// Construye la línea de desglose con cantidad, precio unitario y subtotal.
  Widget _construirRenglonProducto({
    required String nombre,
    required int cantidad,
    required double precioUnitario,
    required double subtotal,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$cantidad × $nombre',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                '${_importe(precioUnitario)} c/u',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
        Text(
          _importe(subtotal),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/pedido.dart';
import '../services/compartir_service.dart';
import '../theme/fogon_colores.dart';
import 'titulo_marcador.dart';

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

class TarjetaTicket extends StatefulWidget {
  final Pedido pedido;

  const TarjetaTicket({super.key, required this.pedido});

  @override
  State<TarjetaTicket> createState() => _TarjetaTicketState();
}

class _TarjetaTicketState extends State<TarjetaTicket> {
  final GlobalKey _botonCompartirKey = GlobalKey();
  bool _compartiendo = false;

  static const double _anchoTicket = 580;

  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
  );

  static final DateFormat _fechaHora = DateFormat('dd/MM/yyyy  HH:mm');

  String get _folioLegible {
    final limpio = widget.pedido.id.trim();
    if (limpio.length <= 8) return '#$limpio';
    return '#${limpio.substring(limpio.length - 8)}';
  }

  bool get _esRegalo =>
      widget.pedido.esGratis &&
      !widget.pedido.cancelado &&
      !widget.pedido.esDevolucion;

  bool get _conPrecioEspecial =>
      widget.pedido.tienePrecioEspecial && !widget.pedido.cancelado;

  String get _diferenciaPrecioEspecial {
    final d = widget.pedido.precioEspecial! - widget.pedido.totalCalculado;
    return '${d < 0 ? '-' : '+'}${_moneda.format(d.abs())}';
  }

  String get _etiquetaPrecioEspecial =>
      widget.pedido.precioEspecial! < widget.pedido.totalCalculado
      ? 'Descuento (precio especial)'
      : 'Ajuste (precio especial)';

  String _importe(double valor) =>
      widget.pedido.esGratis ? 'GRATIS' : _moneda.format(valor);

  String get _textoEstatus {
    final p = widget.pedido;
    if (p.cancelado) return 'CANCELADO';
    if (p.esGratis) return 'CORTESÍA';
    return p.pagado ? 'PAGADO' : 'PENDIENTE DE PAGO';
  }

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
        ? FogonPaleta.alerta
        : (p.esGratis
              ? FogonPaleta.tintaClara
              : (p.pagado ? FogonPaleta.completado : FogonPaleta.alerta));

    dibujarCentrado(
      'FOGÓN',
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

    dibujarFila(
      'CANT  CONCEPTO',
      'IMPORTE',
      size: 17,
      weight: FontWeight.w700,
      color: const Color(0xFF4B5563),
      espacioDespues: 10,
    );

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
        color: FogonPaleta.acento,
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

  Future<void> _compartirTicketFormal() async {
    if (_compartiendo) return;
    setState(() => _compartiendo = true);

    try {
      final png = await _generarImagenTicketFormal();
      final nombre = 'Ticket_Fogon_${_folioLegible.replaceAll('#', '')}.png';

      final caja =
          _botonCompartirKey.currentContext?.findRenderObject() as RenderBox?;
      final origen = caja == null
          ? null
          : caja.localToGlobal(Offset.zero) & caja.size;

      final mensaje = await compartirPng(
        bytes: png,
        nombreArchivo: nombre,
        titulo: 'Ticket Fogón',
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

  Future<void> _copiarTexto() async {
    final p = widget.pedido;
    final lineas = <String>[
      'FOGÓN · Nota de Venta $_folioLegible',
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
    final c = context.colores;
    final pedido = widget.pedido;
    final subtotalPuerco = pedido.cantidadPuerco * pedido.precioPuercoAplicado;
    final subtotalElote = pedido.cantidadElote * pedido.precioEloteAplicado;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.tarjeta,
            border: Border.all(color: c.bordeFuerte),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(child: TituloMarcador('Nota de venta')),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.tinta.withValues(alpha: 0.08),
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
                      fondo: c.alertaSuave,
                      colorTexto: c.alerta,
                    )
                  else if (_esRegalo)
                    _construirEtiquetaEstado(
                      texto: 'REGALO',
                      fondo: c.tinta.withValues(alpha: 0.1),
                      colorTexto: c.tinta,
                    )
                  else
                    _construirEtiquetaEstado(
                      texto: pedido.pagado ? 'PAGADO' : 'POR COBRAR',
                      fondo: pedido.pagado ? c.completadoSuave : c.alertaSuave,
                      colorTexto: pedido.pagado ? c.completado : c.alerta,
                    ),
                ],
              ),
              const SizedBox(height: 10),

              _construirFilaMetadato(
                c: c,
                etiqueta: 'Tarifa',
                valor: pedido.tarifa == TipoTarifa.tienda
                    ? 'Tienda'
                    : 'Público',
              ),
              _construirFilaMetadato(
                c: c,
                etiqueta: 'Registrado',
                valor: DateFormat('dd/MM/yyyy HH:mm')
                    .format(pedido.horaRegistro),
              ),
              if (pedido.horaUltimaEdicion != null)
                _construirFilaMetadato(
                  c: c,
                  etiqueta: 'Editado',
                  valor: DateFormat('dd/MM/yyyy HH:mm')
                      .format(pedido.horaUltimaEdicion!),
                ),
              if (_esRegalo && pedido.motivoRegalo != null)
                _construirFilaMetadato(
                  c: c,
                  etiqueta: 'Motivo del regalo',
                  valor: pedido.motivoRegalo!,
                ),

              const Divider(height: 22),

              if (pedido.cantidadPuerco > 0)
                _construirRenglonProducto(
                  c: c,
                  nombre: 'Tamal de puerco',
                  cantidad: pedido.cantidadPuerco,
                  precioUnitario: pedido.precioPuercoAplicado,
                  subtotal: subtotalPuerco,
                ),
              if (pedido.cantidadElote > 0) ...[
                if (pedido.cantidadPuerco > 0) const SizedBox(height: 10),
                _construirRenglonProducto(
                  c: c,
                  nombre: 'Tamal de elote',
                  cantidad: pedido.cantidadElote,
                  precioUnitario: pedido.precioEloteAplicado,
                  subtotal: subtotalElote,
                ),
              ],

              const Divider(height: 22),

              if (_conPrecioEspecial) ...[
                _construirFilaMetadato(
                  c: c,
                  etiqueta: 'Subtotal',
                  valor: _moneda.format(pedido.totalCalculado),
                ),
                _construirFilaMetadato(
                  c: c,
                  etiqueta: _etiquetaPrecioEspecial,
                  valor: _diferenciaPrecioEspecial,
                ),
                const SizedBox(height: 2),
                Text(
                  'Total acordado con el cliente',
                  style: TextStyle(fontSize: 11, color: c.acento),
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
                        style: TextStyle(fontSize: 12, color: c.tintaSuave),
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
              Text(
                '¡Gracias por su preferencia!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: c.tintaSuave,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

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

  Widget _construirFilaMetadato({
    required FogonColores c,
    required String etiqueta,
    required String valor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(etiqueta, style: TextStyle(fontSize: 13, color: c.tintaSuave)),
          Text(
            valor,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _construirRenglonProducto({
    required FogonColores c,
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
                style: TextStyle(fontSize: 12, color: c.tintaSuave),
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

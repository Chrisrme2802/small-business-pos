import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import 'dialogos/confirmar_con_espera.dart';
import 'dialogos/dialogo_editar_pedido.dart';
import 'dialogos/dialogo_precio_especial.dart';
import 'tarjeta_ticket.dart';

/// Tarjeta resumen de un pedido individual dentro de las listas de operación,
/// cuentas por cobrar y desglose histórico.
///
/// Muestra el nombre del cliente, el importe total (con el precio original
/// tachado si hay precio especial), el desglose de piezas de puerco y elote,
/// la hora de entrega o registro (y la de la última edición, si la hay),
/// interruptores rápidos (`FilterChip`) para entrega y cobro, y un menú con
/// las opciones de editar, precio especial y cancelar.
///
/// Los **regalos** se distinguen con color lila, muestran su motivo y solo
/// ofrecen el interruptor de entrega, porque nunca se cobran.
///
/// Los pedidos de **semanas cerradas** son de solo lectura: los interruptores
/// quedan deshabilitados y el menú se reemplaza por un candado. Tocar la
/// tarjeta sigue abriendo el ticket.
class TarjetaPedido extends StatelessWidget {
  /// Datos del pedido que se renderizará en la tarjeta.
  final Pedido pedido;

  /// Si es `true` la tarjeta se ilumina en naranja (por ejemplo, para señalar
  /// los pedidos que reservan tamales de Listos).
  final bool resaltado;

  /// Crea una instancia de [TarjetaPedido].
  const TarjetaPedido({
    super.key,
    required this.pedido,
    this.resaltado = false,
  });

  /// Color resaltador usado cuando los estados de entrega o pago están activos.
  static const Color _colorActivo = Color(0xFFD9F99D);

  /// Colores distintivos de los pedidos de regalo.
  static const Color _regaloFondo = Color(0xFFF5F0FF);
  static const Color _regaloBorde = Color(0xFFB39DDB);
  static const Color _regaloActivo = Color(0xFFD1C4E9);
  static const Color _regaloTexto = Color(0xFF5E35B1);

  /// Formateador de moneda en pesos mexicanos (`$0.00`).
  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
  );

  /// Abre un diálogo de seguridad con temporizador de 3 segundos antes de
  /// habilitar el botón definitivo para cancelar el pedido.
  Future<void> _confirmarCancelacion(BuildContext context) async {
    final confirmar = await confirmarConEspera(
      context,
      titulo: 'Cancelar pedido',
      mensaje:
          'El pedido de ${pedido.cliente} quedará marcado como CANCELADO '
          'en el historial${pedido.entregado ? ' y sus tamales volverán a Listos' : ''}.',
      textoConfirmar: 'Confirmar cancelación',
      colorConfirmar: Colors.red.shade700,
    );

    if (confirmar && context.mounted) {
      context.read<PosController>().cancelarPedido(pedido.id);
    }
  }

  /// Hora simple (`14:20`) si [d] es de hoy; con día y mes (`22/11 14:20`) si
  /// pertenece a otro día, para no confundir pedidos asignados a otra fecha.
  String _hora(DateTime d) {
    final hoy = DateTime.now();
    final esHoy =
        d.year == hoy.year && d.month == hoy.month && d.day == hoy.day;
    return esHoy
        ? DateFormat.Hm().format(d)
        : DateFormat('dd/MM HH:mm').format(d);
  }

  /// Etiqueta compacta del estado de entrega de un pedido pendiente:
  /// **Inmediato** (con su hora de registro), **Programado** (con su hora de
  /// entrega) o **Atrasado** si la hora programada ya pasó.
  Widget _etiquetaEntrega() {
    final IconData icono;
    final Color fondo;
    final Color texto;
    final String etiqueta;

    if (pedido.horaEntrega == null) {
      icono = Icons.bolt;
      fondo = Colors.amber.shade50;
      texto = Colors.amber.shade900;
      etiqueta = 'Inmediato · ${_hora(pedido.horaRegistro)}';
    } else if (pedido.horaEntrega!.isBefore(DateTime.now())) {
      icono = Icons.warning_amber_rounded;
      fondo = Colors.red.shade50;
      texto = Colors.red.shade800;
      etiqueta = 'Atrasado · ${_hora(pedido.horaEntrega!)}';
    } else {
      icono = Icons.schedule;
      fondo = Colors.indigo.shade50;
      texto = Colors.indigo.shade700;
      etiqueta = 'Programado · ${_hora(pedido.horaEntrega!)}';
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 14, color: texto),
            const SizedBox(width: 4),
            Text(
              etiqueta,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: texto,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.read<PosController>();

    final partes = <String>[
      if (pedido.cantidadPuerco > 0) '${pedido.cantidadPuerco} Puerco',
      if (pedido.cantidadElote > 0) '${pedido.cantidadElote} Elote',
    ];

    final esRegalo =
        pedido.esGratis && !pedido.cancelado && !pedido.esDevolucion;
    final conPrecioEspecial = pedido.tienePrecioEspecial && !pedido.cancelado;
    final cerrado = pedido.semanaCerrada;

    // Reglas del menú: las devoluciones y los regalos no llevan precio especial.
    final puedeEditar =
        !pedido.entregado && !pedido.pagado && !pedido.esDevolucion;
    final admitePrecioEspecial =
        !pedido.pagado && !pedido.esDevolucion && !pedido.esGratis;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      color: pedido.cancelado
          ? Colors.grey.shade100
          : (resaltado
                ? Colors.orange.shade50
                : (esRegalo ? _regaloFondo : null)),
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: pedido.cancelado
              ? Colors.red.shade200
              : (resaltado
                    ? Colors.orange.shade600
                    : (esRegalo ? _regaloBorde : Colors.black26)),
          width: resaltado ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => mostrarTicket(context, pedido),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (esRegalo) ...[
                    const Padding(
                      padding: EdgeInsets.only(top: 2, right: 6),
                      child: Icon(
                        Icons.card_giftcard,
                        size: 18,
                        color: _regaloTexto,
                      ),
                    ),
                  ],
                  Expanded(
                    child: Text(
                      pedido.cliente,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        decoration: pedido.cancelado
                            ? TextDecoration.lineThrough
                            : null,
                        color: pedido.cancelado ? Colors.black54 : null,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (conPrecioEspecial)
                        Text(
                          _moneda.format(pedido.totalCalculado),
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.black45,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      Text(
                        pedido.cancelado
                            ? 'Cancelado'
                            : (esRegalo
                                  ? 'Regalo'
                                  : _moneda.format(pedido.totalPesos)),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: pedido.cancelado
                              ? Colors.red.shade700
                              : (esRegalo ? _regaloTexto : null),
                        ),
                      ),
                      if (esRegalo && pedido.motivoRegalo != null)
                        Text(
                          pedido.motivoRegalo!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: _regaloTexto,
                          ),
                        ),
                      if (conPrecioEspecial)
                        Text(
                          'Precio especial',
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.orange.shade800,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                partes.join(' · '),
                style: TextStyle(
                  color: pedido.cancelado ? Colors.black54 : null,
                ),
              ),
              // Pendiente de entrega: etiqueta de color (inmediato, programado o
              // atrasado). Ya entregado: texto simple.
              if (!pedido.entregado && !pedido.cancelado)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: _etiquetaEntrega(),
                )
              else
                Text(
                  pedido.horaEntrega == null
                      ? 'Inmediato · ${_hora(pedido.horaRegistro)}'
                      : 'Entrega ${_hora(pedido.horaEntrega!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (pedido.horaUltimaEdicion != null)
                Text(
                  'Editado ${_hora(pedido.horaUltimaEdicion!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (!pedido.cancelado) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilterChip(
                            label: Text(
                              pedido.entregado ? 'Entregado' : 'Por entregar',
                            ),
                            selected: pedido.entregado,
                            selectedColor: esRegalo
                                ? _regaloActivo
                                : _colorActivo,
                            // Semana cerrada: solo lectura.
                            onSelected: cerrado
                                ? null
                                : (_) {
                                    final error = p.alternarEntregado(
                                      pedido.id,
                                    );
                                    if (error != null && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(content: Text(error)),
                                          );
                                    }
                                  },
                          ),
                          // Los regalos nunca se cobran: sin chip de pago.
                          if (!esRegalo)
                            FilterChip(
                              label: Text(
                                pedido.pagado ? 'Pagado' : 'Por cobrar',
                              ),
                              selected: pedido.pagado,
                              selectedColor: _colorActivo,
                              onSelected: cerrado
                                  ? null
                                  : (_) => p.alternarPagado(pedido.id),
                            ),
                        ],
                      ),
                    ),
                    if (cerrado)
                      const Tooltip(
                        message: 'Semana cerrada: solo lectura',
                        child: Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: Colors.black45,
                          ),
                        ),
                      )
                    else
                      PopupMenuButton<String>(
                        tooltip: 'Más opciones',
                        icon: const Icon(Icons.more_vert, size: 20),
                        onSelected: (v) {
                          switch (v) {
                            case 'editar':
                              mostrarEditarPedido(context, pedido);
                            case 'precio':
                              mostrarPrecioEspecial(context, pedido);
                            case 'cancelar':
                              _confirmarCancelacion(context);
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'editar',
                            enabled: puedeEditar,
                            child: const Text('Editar pedido'),
                          ),
                          PopupMenuItem(
                            value: 'precio',
                            enabled: admitePrecioEspecial,
                            child: Text(
                              pedido.tienePrecioEspecial
                                  ? 'Cambiar precio especial'
                                  : 'Precio especial',
                            ),
                          ),
                          PopupMenuItem(
                            value: 'cancelar',
                            child: Text(
                              'Cancelar pedido',
                              style: TextStyle(color: Colors.red.shade700),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

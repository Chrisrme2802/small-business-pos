import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import '../theme/fogon_colores.dart';
import 'dialogos/confirmar_con_espera.dart';
import 'dialogos/dialogo_editar_pedido.dart';
import 'dialogos/dialogo_precio_especial.dart';
import 'icono_regalo.dart';
import 'tarjeta_ticket.dart';
import '../services/feedback_service.dart';

/// Tarjeta resumen de un pedido individual dentro de las listas de operación,
/// cuentas por cobrar y desglose histórico.
class TarjetaPedido extends StatelessWidget {
  final Pedido pedido;
  final bool resaltado;

  const TarjetaPedido({
    super.key,
    required this.pedido,
    this.resaltado = false,
  });

  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
  );

  static DateTime _soloDia(DateTime d) => DateTime(d.year, d.month, d.day);

  bool get _esFuturo {
    if (pedido.cancelado || pedido.entregado || pedido.horaEntrega == null) {
      return false;
    }
    final hoy = _soloDia(DateTime.now());
    return _soloDia(pedido.horaEntrega!).isAfter(hoy);
  }

  Future<void> _confirmarCancelacion(BuildContext context) async {
    final c = context.colores;
    final confirmar = await confirmarConEspera(
      context,
      titulo: 'Cancelar pedido',
      mensaje:
          'El pedido de ${pedido.cliente} quedará marcado como CANCELADO '
          'en el historial${pedido.entregado ? ' y sus tamales volverán a Listos' : ''}.',
      textoConfirmar: 'Confirmar cancelación',
      colorConfirmar: c.alerta,
    );

    if (confirmar && context.mounted) {
      context.read<PosController>().cancelarPedido(pedido.id);
      FeedbackService.error();
    }
  }

  String _hora(DateTime d) {
    final hoy = DateTime.now();
    final esHoy =
        d.year == hoy.year && d.month == hoy.month && d.day == hoy.day;
    return esHoy
        ? DateFormat.Hm().format(d)
        : DateFormat('dd/MM HH:mm').format(d);
  }

  Widget _etiquetaEntrega(FogonColores c) {
    final IconData icono;
    final Color fondo;
    final Color texto;
    final String etiqueta;

    if (pedido.horaEntrega == null) {
      icono = Icons.bolt;
      fondo = c.acentoSuave;
      texto = c.tinta;
      etiqueta = 'Inmediato · ${_hora(pedido.horaRegistro)}';
    } else if (_esFuturo) {
      final hoy = _soloDia(DateTime.now());
      final manana = hoy.add(const Duration(days: 1));
      final diaEntrega = _soloDia(pedido.horaEntrega!);
      final horaStr = DateFormat.Hm().format(pedido.horaEntrega!);
      icono = Icons.event_available;
      fondo = c.completadoSuave;
      texto = c.completado;
      etiqueta = diaEntrega == manana
          ? 'Mañana · $horaStr'
          : '${DateFormat('dd/MM').format(pedido.horaEntrega!)} · $horaStr';
    } else if (pedido.horaEntrega!.isBefore(DateTime.now())) {
      icono = Icons.warning_amber_rounded;
      fondo = c.alertaSuave;
      texto = c.alerta;
      etiqueta = 'Atrasado · ${_hora(pedido.horaEntrega!)}';
    } else {
      icono = Icons.schedule;
      fondo = c.tinta.withValues(alpha: 0.08);
      texto = c.tinta;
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
    final c = context.colores;
    final p = context.read<PosController>();
    final futuro = _esFuturo;
    final esTienda = pedido.tarifa == TipoTarifa.tienda;

    final partes = <String>[
      if (pedido.cantidadPuerco > 0) '${pedido.cantidadPuerco} Puerco',
      if (pedido.cantidadElote > 0) '${pedido.cantidadElote} Elote',
    ];

    final esRegalo =
        pedido.esGratis && !pedido.cancelado && !pedido.esDevolucion;
    final conPrecioEspecial = pedido.tienePrecioEspecial && !pedido.cancelado;
    final cerrado = pedido.semanaCerrada;

    final puedeEditar =
        !pedido.entregado && !pedido.pagado && !pedido.esDevolucion;
    final admitePrecioEspecial =
        !pedido.pagado && !pedido.esDevolucion && !pedido.esGratis;

    // Color de fondo y borde según tarifa (tienda = ámbar, público = verde)
    final Color colorFondoTarifa =
        (esTienda ? c.acentoSuave : c.completadoSuave).withValues(alpha: 0.45);
    final Color colorBordeTarifa = (esTienda ? c.acento : c.completado)
        .withValues(alpha: 0.55);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      color: pedido.cancelado
          ? c.fondo
          : (resaltado ? c.acentoSuave : colorFondoTarifa),
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: pedido.cancelado
              ? c.alerta.withValues(alpha: 0.45)
              : (resaltado ? c.acento : colorBordeTarifa),
          width: (resaltado || futuro) ? 1.8 : 1.2,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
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
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 6),
                      child: IconoRegalo(size: 18, color: c.tinta),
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
                        color: pedido.cancelado ? c.tintaSuave : null,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (conPrecioEspecial)
                        Text(
                          _moneda.format(pedido.totalCalculado),
                          style: TextStyle(
                            fontSize: 11,
                            color: c.tintaSuave,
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
                          color: pedido.cancelado ? c.alerta : null,
                        ),
                      ),
                      if (esRegalo && pedido.motivoRegalo != null)
                        Text(
                          pedido.motivoRegalo!,
                          style: TextStyle(fontSize: 11, color: c.tintaSuave),
                        ),
                      if (conPrecioEspecial)
                        Text(
                          'Precio especial',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: c.acento,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                partes.join(' · '),
                style: TextStyle(color: pedido.cancelado ? c.tintaSuave : null),
              ),
              if (!pedido.entregado && !pedido.cancelado)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _etiquetaEntrega(c),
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
                              pedido.entregado
                                  ? 'Entregado'
                                  : (futuro ? 'Para otro día' : 'Por entregar'),
                            ),
                            selected: pedido.entregado,
                            selectedColor: c.completadoSuave,
                            onSelected: (cerrado || futuro)
                                ? null
                                : (_) {
                                    final error = p.alternarEntregado(
                                      pedido.id,
                                    );
                                    if (error != null) {
                                      FeedbackService.error();
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              SnackBar(content: Text(error)),
                                            );
                                      }
                                    } else {
                                      FeedbackService.exito();
                                    }
                                  },
                          ),
                          if (!esRegalo)
                            FilterChip(
                              label: Text(
                                pedido.pagado ? 'Pagado' : 'Por cobrar',
                              ),
                              selected: pedido.pagado,
                              selectedColor: c.completadoSuave,
                              onSelected: cerrado
                                  ? null
                                  : (_) {
                                      FeedbackService.exito();
                                      p.alternarPagado(pedido.id);
                                    },
                            ),
                        ],
                      ),
                    ),
                    if (cerrado)
                      Tooltip(
                        message: 'Semana cerrada: solo lectura',
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: c.tintaSuave,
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
                              style: TextStyle(color: c.alerta),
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

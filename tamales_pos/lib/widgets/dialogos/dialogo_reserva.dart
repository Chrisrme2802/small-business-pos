import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../controllers/pos_controller.dart';
import '../../models/pedido.dart';

/// Abre el desglose de los tamales **reservados** en Listos por los pedidos
/// programados de hoy que aún no se entregan.
///
/// Muestra, por sabor, cuántos hay Listos, cuántos están reservados y cuántos
/// quedan libres (o cuántos faltan), y debajo la lista de pedidos en orden de
/// hora de entrega.
Future<void> mostrarReservasListos(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _DialogoReservas(),
  );
}

class _DialogoReservas extends StatelessWidget {
  const _DialogoReservas();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PosController>();
    final inv = p.inventario;
    final reservado = p.reservadoParaHoy;
    final pedidos = p.programadosPendientesHoy;
    final ahora = DateTime.now();

    return AlertDialog(
      title: const Text('Reservado en Listos'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pedidos programados de hoy que aún no se entregan.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            _ResumenSabor(
              nombre: 'Puerco',
              listos: inv.puercoCocidos,
              reservado: reservado.puerco,
            ),
            const SizedBox(height: 8),
            _ResumenSabor(
              nombre: 'Elote',
              listos: inv.eloteCocidos,
              reservado: reservado.elote,
            ),
            const Divider(height: 24),
            if (pedidos.isEmpty)
              const Text('No hay pedidos programados pendientes para hoy.')
            else
              for (final x in pedidos)
                _RenglonPedido(
                  pedido: x,
                  atrasado: x.horaEntrega!.isBefore(ahora),
                ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

/// Línea de resumen de un sabor: Listos, reservado y libres (o faltantes).
class _ResumenSabor extends StatelessWidget {
  final String nombre;
  final int listos;
  final int reservado;

  const _ResumenSabor({
    required this.nombre,
    required this.listos,
    required this.reservado,
  });

  @override
  Widget build(BuildContext context) {
    final libres = listos - reservado;
    final faltan = libres < 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Wrap(
          spacing: 14,
          children: [
            Text('Listos $listos'),
            Text(
              'Reservados -$reservado',
              style: TextStyle(
                color: Colors.orange.shade900,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              faltan ? 'Faltan ${-libres}' : 'Libres $libres',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: faltan ? Colors.red.shade700 : Colors.green.shade700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Renglón de un pedido programado: hora, cliente y piezas reservadas.
class _RenglonPedido extends StatelessWidget {
  final Pedido pedido;
  final bool atrasado;

  const _RenglonPedido({required this.pedido, required this.atrasado});

  @override
  Widget build(BuildContext context) {
    final piezas = <String>[
      if (pedido.cantidadPuerco > 0) '-${pedido.cantidadPuerco} Puerco',
      if (pedido.cantidadElote > 0) '-${pedido.cantidadElote} Elote',
    ].join(' · ');

    final colorHora = atrasado ? Colors.red.shade700 : Colors.indigo.shade700;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: atrasado ? Colors.red.shade50 : Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              DateFormat.Hm().format(pedido.horaEntrega!),
              style: TextStyle(fontWeight: FontWeight.w800, color: colorHora),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pedido.cliente,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(piezas),
                if (atrasado)
                  Text(
                    'Atrasado',
                    style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

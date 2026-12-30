import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import '../theme/fogon_colores.dart';
import '../widgets/desglose_ventas.dart';
import '../widgets/dialogos/confirmar_con_espera.dart';
import '../widgets/graficas_resumen.dart';
import '../widgets/stepper_cantidad.dart';
import '../widgets/tarjeta_estado_cuenta.dart';
import '../widgets/tarjeta_pedido.dart';
import '../widgets/titulo_marcador.dart';
import '../widgets/modal_perfil_cliente.dart';
import '../widgets/campo_busqueda.dart';
import '../widgets/dialogos/dialogo_devolucion.dart';
import '../services/feedback_service.dart';

/// Pantalla de corte semanal, cobranza, devoluciones y analítica (Pestaña 3).
class ResumenScreen extends StatefulWidget {
  const ResumenScreen({super.key});

  @override
  State<ResumenScreen> createState() => _ResumenScreenState();
}

class _ResumenScreenState extends State<ResumenScreen> {
  int _sel = 2;
  String? _semanaAnteriorSeleccionada;
  String _busquedaCuentas = '';

  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
  );

  final TextEditingController _busquedaCtrl = TextEditingController();

  Future<void> _cerrarSemana() async {
    final c = context.colores;
    final ok = await confirmarConEspera(
      context,
      titulo: 'Cerrar semana',
      mensaje:
          'Los pedidos saldados (y cancelados) de esta semana pasarán a "Pasada" '
          'y se iniciará una nueva semana en blanco (las cuentas por cobrar siguen activas).',
      textoConfirmar: 'Cerrar y abrir nueva',
      colorConfirmar: c.acento,
    );
    if (ok && mounted) {
      FeedbackService.logro();
      final etiqueta = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
      context.read<PosController>().cerrarSemana(etiqueta);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Semana cerrada. Ya puedes registrar pedidos de la nueva semana.',
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = context.watch<PosController>();

    final cerradas = p.semanasCerradas;
    final anterioresIds = cerradas.length > 1
        ? cerradas.sublist(1)
        : <String>[];

    final filtroAnteriorActivo =
        anterioresIds.contains(_semanaAnteriorSeleccionada)
        ? _semanaAnteriorSeleccionada
        : null;

    List<Pedido> movimientos = [];
    String subtituloSemana = 'Semana abierta en curso';

    if (_sel == 2) {
      movimientos = p.pedidosPorSemana('actual');
      subtituloSemana = 'Semana abierta · Los nuevos pedidos se suman aquí';
    } else if (_sel == 1) {
      if (cerradas.isNotEmpty) {
        movimientos = p.pedidosPorSemana(cerradas.first);
        subtituloSemana = 'Corte cerrado el ${cerradas.first}';
      } else {
        subtituloSemana = 'Aún no hay una semana pasada cerrada';
      }
    } else if (_sel == 0) {
      if (anterioresIds.isNotEmpty) {
        if (filtroAnteriorActivo == null) {
          for (final id in anterioresIds) {
            movimientos.addAll(p.pedidosPorSemana(id));
          }
          subtituloSemana =
              'Acumulado de ${anterioresIds.length} semana(s) archivadas';
        } else {
          movimientos = p.pedidosPorSemana(filtroAnteriorActivo);
          subtituloSemana = 'Semana archivada el $filtroAnteriorActivo';
        }
      } else {
        subtituloSemana = 'Sin historial de semanas anteriores';
      }
    }

    final movimientosVigentes = movimientos.where((x) => !x.cancelado).toList();
    final soloPedidosVigentes = movimientosVigentes
        .where((x) => !x.esDevolucion)
        .toList();

    final total = movimientosVigentes.fold<double>(
      0,
      (a, x) => a + x.totalPesos,
    );
    final encaja = movimientosVigentes
        .where((x) => x.pagado)
        .fold<double>(0, (a, x) => a + x.totalPesos);
    final porCobrar = (total - encaja).clamp(0.0, double.infinity);

    // Agrupa por fecha real (sin hora), incluyendo pedidos y devoluciones
    final porDia = <DateTime, List<Pedido>>{};
    for (final x in movimientos) {
      final fechaSoloDia = DateTime(
        x.horaRegistro.year,
        x.horaRegistro.month,
        x.horaRegistro.day,
      );
      porDia.putIfAbsent(fechaSoloDia, () => []).add(x);
    }

    final esSemanaActual = _sel == 2;
    final Map<String, List<Pedido>> mapaCuentas;
    if (esSemanaActual) {
      mapaCuentas = p.deudasPorCliente;
    } else {
      mapaCuentas = <String, List<Pedido>>{};
      for (final mov in movimientos) {
        mapaCuentas.putIfAbsent(mov.cliente, () => []).add(mov);
      }
    }

    final cuentasFiltradas = mapaCuentas.entries
        .where(
          (e) => e.key.toLowerCase().contains(_busquedaCuentas.toLowerCase()),
        )
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const TituloMarcador('Semanas'),
        const SizedBox(height: 12),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Anteriores')),
            ButtonSegment(value: 1, label: Text('Pasada')),
            ButtonSegment(value: 2, label: Text('Actual')),
          ],
          selected: {_sel},
          onSelectionChanged: (s) {
            if (s.first != _sel) FeedbackService.toque();
            setState(() => _sel = s.first);
          },
        ),

        if (_sel == 0 && anterioresIds.isNotEmpty) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('Todas (${anterioresIds.length})'),
                  selected: filtroAnteriorActivo == null,
                  selectedColor: c.completadoSuave,
                  onSelected: (_) {
                    if (filtroAnteriorActivo != null) FeedbackService.toque();
                    setState(() => _semanaAnteriorSeleccionada = null);
                  },
                ),
                const SizedBox(width: 8),
                for (final id in anterioresIds) ...[
                  ChoiceChip(
                    label: Text(id),
                    selected: filtroAnteriorActivo == id,
                    selectedColor: c.completadoSuave,
                    onSelected: (_) {
                      if (filtroAnteriorActivo != id) FeedbackService.toque();
                      setState(() => _semanaAnteriorSeleccionada = id);
                    },
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],

        if (esSemanaActual) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: movimientos.any((x) => x.pagado || x.cancelado)
                  ? _cerrarSemana
                  : null,
              icon: const Icon(Icons.lock_clock, size: 18),
              label: const Text('Cerrar semana'),
            ),
          ),
        ],

        const SizedBox(height: 12),
        Text(subtituloSemana, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 12),

        if (porDia.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
            child: Center(
              child: Text(
                esSemanaActual
                    ? 'Semana actual limpia. Toma un pedido en la pestaña central para comenzar.'
                    : 'Sin pedidos registrados en este periodo.',
                textAlign: TextAlign.center,
              ),
            ),
          )
        else
          for (final dia in (porDia.keys.toList()..sort()))
            _DiaTile(dia: dia, movimientos: porDia[dia]!, moneda: _moneda),

        const SizedBox(height: 8),
        Row(
          children: [
            _Kpi('Vendido neto', total, _moneda),
            const SizedBox(width: 6),
            _Kpi('En caja', encaja, _moneda),
            const SizedBox(width: 6),
            _Kpi('Por cobrar', porCobrar, _moneda),
          ],
        ),
        const SizedBox(height: 12),
        DesgloseVentasPorTarifa(movimientos: movimientosVigentes),
        const SizedBox(height: 20),

        TituloMarcador(
          esSemanaActual ? 'Módulo de cuentas' : 'Pedidos por cliente',
        ),
        const SizedBox(height: 8),
        CampoBusqueda(
          controller: _busquedaCtrl,
          hint: 'Buscar tienda o cliente',
          onChanged: (v) => setState(() => _busquedaCuentas = v),
        ),
        const SizedBox(height: 8),
        if (cuentasFiltradas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              esSemanaActual
                  ? 'No hay cuentas por cobrar.'
                  : 'No hay pedidos de clientes en este periodo.',
            ),
          ),
        for (final d in cuentasFiltradas)
          _CuentaClienteTile(
            cliente: d.key,
            movimientos: d.value,
            moneda: _moneda,
            esHistorico: !esSemanaActual,
            onEstadoCuenta: () => mostrarEstadoCuenta(
              context,
              cliente: d.key,
              movimientos: d.value,
              esHistorico: !esSemanaActual,
            ),
            onDevolucion: () =>
                mostrarDialogoDevolucionCliente(context, cliente: d.key),
            onLiquidarTodo: () {
              FeedbackService.exito();
              context.read<PosController>().liquidarDeudaCliente(d.key);
            },
          ),
        const SizedBox(height: 20),

        const TituloMarcador('Gráficas'),
        const SizedBox(height: 12),
        SeccionGraficas(pedidos: soloPedidosVigentes),
      ],
    );
  }
}

class _CuentaClienteTile extends StatelessWidget {
  final String cliente;
  final List<Pedido> movimientos;
  final NumberFormat moneda;
  final bool esHistorico;
  final VoidCallback onEstadoCuenta;
  final VoidCallback onDevolucion;
  final VoidCallback onLiquidarTodo;

  const _CuentaClienteTile({
    required this.cliente,
    required this.movimientos,
    required this.moneda,
    required this.esHistorico,
    required this.onEstadoCuenta,
    required this.onDevolucion,
    required this.onLiquidarTodo,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final devoluciones = movimientos
        .where((m) => m.esDevolucion && !m.cancelado)
        .toList();
    final pedidos = movimientos.where((m) => !m.esDevolucion).toList();
    final pedidosVigentes = pedidos.where((p) => !p.cancelado).toList();

    final saldoNeto = movimientos
        .where((m) => !m.cancelado)
        .fold<double>(0, (suma, mov) => suma + mov.totalPesos);
    final totalPuerco = pedidosVigentes.fold<int>(
      0,
      (s, p) => s + p.cantidadPuerco,
    );
    final totalElote = pedidosVigentes.fold<int>(
      0,
      (s, p) => s + p.cantidadElote,
    );

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      elevation: 0,
      color: c.tarjeta,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: c.borde),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ExpansionTile(
        shape: const Border(),
        title: InkWell(
          onTap: () => mostrarPerfilCliente(
            context,
            cliente: cliente,
            onDevolucion: esHistorico ? null : onDevolucion,
          ),
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    cliente,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.open_in_new, size: 16, color: c.tintaSuave),
              ],
            ),
          ),
        ),
        subtitle: Text(
          '${moneda.format(saldoNeto)} · ${pedidosVigentes.length} pedido(s) ($totalPuerco P / $totalElote E)'
          '${devoluciones.isNotEmpty ? ' · ${devoluciones.length} dev.' : ''}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          if (devoluciones.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(
                  'Devoluciones aplicadas',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: c.alerta,
                  ),
                ),
              ),
            ),
            for (final dev in devoluciones)
              _TarjetaDevolucion(devolucion: dev, moneda: moneda),
            const Divider(height: 16),
          ],

          for (final pedido in pedidos) TarjetaPedido(pedido: pedido),

          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: onEstadoCuenta,
                icon: const Icon(Icons.receipt_long, size: 18),
                label: const Text('Estado de cuenta'),
              ),
              if (!esHistorico) ...[
                OutlinedButton.icon(
                  onPressed: onDevolucion,
                  icon: const Icon(Icons.assignment_return_outlined, size: 18),
                  label: const Text('Devolución'),
                ),
                FilledButton.tonalIcon(
                  onPressed: onLiquidarTodo,
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text('Liquidar todo (${moneda.format(saldoNeto)})'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _TarjetaDevolucion extends StatelessWidget {
  final Pedido devolucion;
  final NumberFormat moneda;

  const _TarjetaDevolucion({required this.devolucion, required this.moneda});

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final partes = <String>[
      if (devolucion.cantidadPuerco > 0) '-${devolucion.cantidadPuerco} Puerco',
      if (devolucion.cantidadElote > 0) '-${devolucion.cantidadElote} Elote',
    ];

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.alertaSuave,
        border: Border.all(color: c.alerta.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.assignment_return, size: 18, color: c.alerta),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Devolución · ${partes.join(' · ')}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: c.alerta,
                  ),
                ),
                Text(
                  DateFormat('dd/MM HH:mm').format(devolucion.horaRegistro),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            moneda.format(devolucion.totalPesos),
            style: TextStyle(fontWeight: FontWeight.w800, color: c.alerta),
          ),
        ],
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  final String titulo;
  final double valor;
  final NumberFormat moneda;

  const _Kpi(this.titulo, this.valor, this.moneda);

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: c.tarjeta,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: c.borde),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              FittedBox(
                child: Text(
                  moneda.format(valor),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiaTile extends StatelessWidget {
  final DateTime dia;
  final List<Pedido> movimientos;
  final NumberFormat moneda;

  const _DiaTile({
    required this.dia,
    required this.movimientos,
    required this.moneda,
  });

  @override
  Widget build(BuildContext context) {
    final nombreDia = toBeginningOfSentenceCase(
      DateFormat('EEEE dd/MM', 'es_MX').format(dia),
    );
    final porHora = <int, List<Pedido>>{};
    for (final x in movimientos) {
      porHora.putIfAbsent(x.horaRegistro.hour, () => []).add(x);
    }
    // totalPesos ya es negativo cuando esDevolucion == true
    final total = movimientos
        .where((x) => !x.cancelado)
        .fold<double>(0, (a, x) => a + x.totalPesos);

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(
        nombreDia,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      trailing: Text(moneda.format(total)),
      children: [
        for (final h in (porHora.keys.toList()..sort()))
          ExpansionTile(
            title: Text(
              '${DateFormat('hh:00 a').format(DateTime(dia.year, dia.month, dia.day, h))}  ·  ${porHora[h]!.length} mov.',
            ),
            children: [
              for (final x in porHora[h]!)
                x.esDevolucion
                    ? _TarjetaDevolucion(devolucion: x, moneda: moneda)
                    : TarjetaPedido(pedido: x),
            ],
          ),
      ],
    );
  }
}

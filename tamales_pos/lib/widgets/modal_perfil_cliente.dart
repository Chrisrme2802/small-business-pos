import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import '../services/feedback_service.dart';
import '../theme/fogon_colores.dart';
import 'dialogos/dialogo_devolucion.dart';
import 'tarjeta_estado_cuenta.dart';
import 'graficas_resumen.dart';

Future<void> mostrarPerfilCliente(
  BuildContext context, {
  required String cliente,
  VoidCallback? onTomarPedido,
  VoidCallback? onDevolucion,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.colores.fondo,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.92,
      child: ScaffoldMessenger(
        child: _PerfilCliente(
          cliente: cliente,
          onTomarPedido: onTomarPedido,
          onDevolucion: onDevolucion,
        ),
      ),
    ),
  );
}

final _moneda = NumberFormat.currency(locale: 'es_MX', symbol: '\$');

class _SemanaData {
  const _SemanaData(this.cierre, this.movimientos);

  final String cierre;
  final List<Pedido> movimientos;

  int get piezas => movimientos
      .where((m) => !m.cancelado)
      .fold(0, (s, m) => s + (m.esDevolucion ? -m.totalPiezas : m.totalPiezas));

  double get total => movimientos
      .where((m) => !m.cancelado)
      .fold(0.0, (s, m) => s + m.totalPesos);
}

// ───────────────────────── Modal ─────────────────────────

class _PerfilCliente extends StatefulWidget {
  const _PerfilCliente({
    required this.cliente,
    this.onTomarPedido,
    this.onDevolucion,
  });

  final String cliente;
  final VoidCallback? onTomarPedido;
  final VoidCallback? onDevolucion;

  @override
  State<_PerfilCliente> createState() => _PerfilClienteState();
}

class _PerfilClienteState extends State<_PerfilCliente> {
  late String _clienteActual;

  @override
  void initState() {
    super.initState();
    _clienteActual = widget.cliente;
  }

  Future<void> _renombrarCliente() async {
    final ctrl = TextEditingController(text: _clienteActual);
    final nuevo = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renombrar cliente'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nuevo nombre',
            hintText: 'Si ya existe, se unificará su historial',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (nuevo != null &&
        nuevo.isNotEmpty &&
        nuevo != _clienteActual &&
        mounted) {
      FeedbackService.exito();
      context.read<PosController>().renombrarCliente(_clienteActual, nuevo);
      setState(() => _clienteActual = nuevo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = context.watch<PosController>();

    final todos =
        p.todosLosPedidos.where((m) => m.cliente == _clienteActual).toList()
          ..sort((a, b) => b.horaRegistro.compareTo(a.horaRegistro));

    final vigentes = todos.where((m) => !m.cancelado).toList();
    final actual = todos.where((m) => m.semanaId == 'actual').toList();

    // Agrupar histórico por semanaId (de más reciente a más antigua)
    final mapaHistorico = <String, List<Pedido>>{};
    for (final m in todos.where((x) => x.semanaId != 'actual')) {
      mapaHistorico.putIfAbsent(m.semanaId, () => []).add(m);
    }
    final idsHistorico = mapaHistorico.keys.toList()
      ..sort((a, b) => b.compareTo(a));
    final historico = [
      for (final id in idsHistorico) _SemanaData(id, mapaHistorico[id]!),
    ];

    // Tarifa habitual (por mayoría de pedidos vigentes)
    final pedidosReales = vigentes.where((m) => !m.esDevolucion);
    final countTienda = pedidosReales
        .where((m) => m.tarifa == TipoTarifa.tienda)
        .length;
    final countPublico = pedidosReales.length - countTienda;

    final tarifaHabitual = countTienda >= countPublico && countTienda > 0
        ? TipoTarifa.tienda
        : TipoTarifa.publico;

    // Métricas netas (restando devoluciones, ignorando cancelados)
    final totalNeto = vigentes.fold(0.0, (s, m) => s + m.totalPesos);
    final saldo = vigentes
        .where((m) => !m.pagado)
        .fold(0.0, (s, m) => s + m.totalPesos)
        .clamp(0.0, double.infinity);

    final puerco = vigentes.fold(
      0,
      (s, m) => s + (m.esDevolucion ? -m.cantidadPuerco : m.cantidadPuerco),
    );
    final elote = vigentes.fold(
      0,
      (s, m) => s + (m.esDevolucion ? -m.cantidadElote : m.cantidadElote),
    );
    final totalPiezas = puerco + elote;
    final devoluciones = vigentes.where((m) => m.esDevolucion).length;
    final numPedidos = vigentes.length - devoluciones;

    return Scaffold(
      backgroundColor: c.fondo,
      body: Column(
        children: [
          _Encabezado(
            cliente: _clienteActual,
            tarifaHabitual: tarifaHabitual,
            onRenombrar: _renombrarCliente,
          ),
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                Row(
                  children: [
                    _Kpi(
                      'Total comprado',
                      _moneda.format(totalNeto),
                      'Neto histórico',
                    ),
                    const SizedBox(width: 8),
                    _Kpi(
                      'Saldo pendiente',
                      saldo > 0 ? _moneda.format(saldo) : 'Al corriente',
                      saldo > 0 ? 'Por cobrar' : 'Sin adeudos',
                      color: saldo > 0 ? c.alerta : c.completado,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _Kpi(
                      'Total de piezas',
                      '$totalPiezas pzas',
                      '$puerco P / $elote E',
                    ),
                    const SizedBox(width: 8),
                    _Kpi(
                      'Pedidos / Devoluciones',
                      '$numPedidos ped · $devoluciones dev',
                      'Todo el historial',
                    ),
                  ],
                ),
                const _Titulo('Semana actual'),
                if (actual.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Sin movimientos en la semana actual.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  for (final m in actual) _TarjetaMov(m),
                const SizedBox(height: 12),
                _EstadoCuenta(
                  cliente: _clienteActual,
                  movimientosActuales: actual,
                  saldo: saldo,
                  onTomarPedido: () {
                    if (widget.onTomarPedido != null) {
                      Navigator.pop(context);
                      widget.onTomarPedido!();
                      return;
                    }
                    FeedbackService.toque();
                    Navigator.pop(context);
                    p.prepararPedidoParaCliente(_clienteActual, tarifaHabitual);
                  },
                  onDevolucion:
                      widget.onDevolucion ??
                      () => mostrarDialogoDevolucionCliente(
                        context,
                        cliente: _clienteActual,
                      ),
                ),
                const _Titulo('Histórico'),
                if (historico.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Sin semanas anteriores registradas.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  )
                else
                  for (final s in historico) _TarjetaSemana(s),
                const _Titulo('Gráficas'),
                SeccionGraficas(
                  pedidos: vigentes.where((m) => !m.esDevolucion).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({
    required this.cliente,
    required this.tarifaHabitual,
    required this.onRenombrar,
  });

  final String cliente;
  final TipoTarifa tarifaHabitual;
  final VoidCallback onRenombrar;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final tema = Theme.of(context);
    final esTienda = tarifaHabitual == TipoTarifa.tienda;
    final color = esTienda ? c.acento : c.completado;
    final suave = esTienda ? c.acentoSuave : c.completadoSuave;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: tema.colorScheme.outlineVariant,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: suave,
                  child: Icon(
                    esTienda ? Icons.storefront : Icons.person,
                    size: 36,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cliente,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: tema.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          _Chip(esTienda ? 'Tienda' : 'Público', color, suave),
                          IconButton(
                            tooltip: 'Renombrar o unificar cliente',
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: onRenombrar,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cerrar',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Visuales

BoxDecoration _caja(BuildContext context, {Color? fondo, Color? borde}) {
  final esquema = Theme.of(context).colorScheme;
  return BoxDecoration(
    color: fondo ?? esquema.surfaceContainerLow,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: borde ?? esquema.outlineVariant),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.texto, this.color, this.fondo);

  final String texto;
  final Color color;
  final Color fondo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: fondo,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color),
    ),
    child: Text(
      texto,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 12),
    child: Row(
      children: [
        Container(width: 4, height: 20, color: context.colores.acento),
        const SizedBox(width: 8),
        Text(
          texto,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.titulo, this.valor, this.detalle, {this.color});

  final String titulo;
  final String valor;
  final String detalle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: _caja(context, borde: color),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelMedium,
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 28,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  valor,
                  style: t.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ),
            Text(detalle, style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _TarjetaMov extends StatelessWidget {
  const _TarjetaMov(this.mov);

  final Pedido mov;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    final esTienda = mov.tarifa == TipoTarifa.tienda;
    final dev = mov.esDevolucion;
    final cancelado = mov.cancelado;
    final color = (dev || cancelado)
        ? c.alerta
        : (esTienda ? c.acento : c.completado);
    final suave = cancelado
        ? c.fondo
        : (dev
              ? c.alertaSuave
              : (esTienda ? c.acentoSuave : c.completadoSuave));

    final fecha = DateFormat('EEE dd MMM', 'es_MX').format(mov.horaRegistro);
    final pzas = dev ? -mov.totalPiezas : mov.totalPiezas;
    final p = dev ? -mov.cantidadPuerco : mov.cantidadPuerco;
    final e = dev ? -mov.cantidadElote : mov.cantidadElote;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: _caja(context, fondo: suave, borde: color),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            dev ? Icons.assignment_return : Icons.shopping_bag_outlined,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dev ? 'Devolución · ${mov.cliente}' : mov.cliente,
                  style: t.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    decoration: cancelado ? TextDecoration.lineThrough : null,
                  ),
                ),
                Text(
                  '$fecha · $pzas pzas ($p P / $e E)',
                  style: t.bodySmall?.copyWith(
                    decoration: cancelado ? TextDecoration.lineThrough : null,
                  ),
                ),
                if (!dev && !cancelado) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (mov.entregado)
                        _Chip('Entregado', c.completado, c.completadoSuave),
                      if (!mov.pagado && !mov.esGratis)
                        _Chip('Por cobrar', c.alerta, c.alertaSuave),
                      if (mov.esGratis) _Chip('Regalo', c.tinta, c.tarjeta),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            cancelado ? 'Cancelado' : _moneda.format(mov.totalPesos),
            style: t.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: (dev || cancelado) ? c.alerta : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _EstadoCuenta extends StatelessWidget {
  const _EstadoCuenta({
    required this.cliente,
    required this.movimientosActuales,
    required this.saldo,
    this.onTomarPedido,
    this.onDevolucion,
  });

  final String cliente;
  final List<Pedido> movimientosActuales;
  final double saldo;
  final VoidCallback? onTomarPedido;
  final VoidCallback? onDevolucion;

  Widget _texto(String s) => FittedBox(fit: BoxFit.scaleDown, child: Text(s));

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: esquema.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: esquema.outlineVariant),
      ),
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        leading: const Icon(Icons.account_balance_wallet_outlined),
        title: const Text(
          'Estado de cuenta',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          saldo > 0 ? 'Debe ${_moneda.format(saldo)}' : 'Al corriente',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.payments_outlined),
              label: _texto('Liquidar todo'),
              onPressed: saldo > 0
                  ? () {
                      FeedbackService.exito();
                      context.read<PosController>().liquidarDeudaCliente(
                        cliente,
                      );
                    }
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.add_shopping_cart),
                  label: _texto('Tomar pedido'),
                  onPressed: onTomarPedido,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.assignment_return_outlined),
                  label: _texto('Devolución'),
                  onPressed: onDevolucion,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.receipt_long),
              label: _texto('Estado de cuenta'),
              onPressed: () => mostrarEstadoCuenta(
                context,
                cliente: cliente,
                movimientos: movimientosActuales,
                esHistorico: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaSemana extends StatelessWidget {
  const _TarjetaSemana(this.semana);

  final _SemanaData semana;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final n = semana.movimientos.length;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: esquema.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: esquema.outlineVariant),
      ),
      child: ExpansionTile(
        shape: const Border(),
        title: Row(
          children: [
            Expanded(
              child: Text(
                semana.cierre,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              _moneda.format(semana.total),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        subtitle: Text(
          '$n ${n == 1 ? 'movimiento' : 'movimientos'} · ${semana.piezas} pzas',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
        children: [for (final m in semana.movimientos) _TarjetaMov(m)],
      ),
    );
  }
}

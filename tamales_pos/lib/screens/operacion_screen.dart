import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import '../theme/fogon_colores.dart';
import '../widgets/boton_cancelados.dart';
import '../widgets/carrusel_ollas.dart';
import '../widgets/dialogos/confirmar_con_espera.dart';
import '../widgets/stepper_cantidad.dart';
import '../widgets/tarjeta_pedido.dart';
import '../widgets/titulo_marcador.dart';
import '../services/feedback_service.dart';

/// Pantalla principal de operación diaria del punto de venta (Pestaña 1).
class OperacionScreen extends StatefulWidget {
  const OperacionScreen({super.key});

  @override
  State<OperacionScreen> createState() => _OperacionScreenState();
}

class _OperacionScreenState extends State<OperacionScreen> {
  String _busqueda = '';
  String _filtro = 'Todos';
  final TextEditingController _busquedaCtrl = TextEditingController();

  Set<String> _resaltados = {};
  bool _verLibresPuerco = false;
  bool _verLibresElote = false;

  final GlobalKey _keyPedidos = GlobalKey();
  final GlobalKey _keyProgramados = GlobalKey();
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _busquedaCtrl.dispose();
    super.dispose();
  }

  void _cambiarFiltro(String filtro) {
    setState(() {
      _filtro = filtro;
      _resaltados = {};
      _verLibresPuerco = false;
      _verLibresElote = false;
    });
    FeedbackService.toque();
  }

  void _irAReservas({required bool puerco}) {
    final ids = context
        .read<PosController>()
        .programadosPendientesHoy
        .where((x) => puerco ? x.cantidadPuerco > 0 : x.cantidadElote > 0)
        .map((x) => x.id)
        .toSet();

    _busquedaCtrl.clear();
    setState(() {
      _filtro = 'Por entregar';
      _busqueda = '';
      _resaltados = ids;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final destino =
          _keyProgramados.currentContext ?? _keyPedidos.currentContext;
      if (destino == null) return;
      Scrollable.ensureVisible(
        destino,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
        alignment: 0.05,
      );
    });
  }

  // Abre el modal único **Ajustar inventario**, que permite elegir entre
  /// editar existencias actuales o inicializar el día desde cero.
  Future<void> _abrirDialogoAjustarInventario() async {
    final c = context.colores;
    final controller = context.read<PosController>();
    final inv = controller.inventario;

    bool esInicializar = false;
    int pListo = inv.puercoCocidos;
    int eListo = inv.eloteCocidos;
    int pCong = inv.puercoCongelados;
    int eCong = inv.eloteCongelados;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Ajustar inventario'),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Editar')),
                      ButtonSegment(value: true, label: Text('Inicializar')),
                    ],
                    selected: {esInicializar},
                    onSelectionChanged: (s) {
                      FeedbackService.toque();
                      setS(() {
                        esInicializar = s.first;
                        if (esInicializar) {
                          pListo = 0;
                          eListo = 0;
                          pCong = 0;
                          eCong = 0;
                        } else {
                          pListo = inv.puercoCocidos;
                          eListo = inv.eloteCocidos;
                          pCong = inv.puercoCongelados;
                          eCong = inv.eloteCongelados;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 38,
                    child: Text(
                      esInicializar
                          ? 'Reinicia el conteo del día desde cero y carga los tamales iniciales.'
                          : 'Corrige manualmente las existencias actuales sin reiniciar el día.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Listos (cocidos)',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  StepperCantidad(
                    etiqueta: 'Puerco',
                    valor: pListo,
                    onChanged: (v) => setS(() => pListo = v),
                  ),
                  const SizedBox(height: 8),
                  StepperCantidad(
                    etiqueta: 'Elote',
                    valor: eListo,
                    onChanged: (v) => setS(() => eListo = v),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Congelados',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  StepperCantidad(
                    etiqueta: 'Puerco',
                    valor: pCong,
                    onChanged: (v) => setS(() => pCong = v),
                  ),
                  const SizedBox(height: 8),
                  StepperCantidad(
                    etiqueta: 'Elote',
                    valor: eCong,
                    onChanged: (v) => setS(() => eCong = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: esInicializar
                  ? FilledButton.styleFrom(
                      backgroundColor: c.alerta,
                      foregroundColor: c.sobreFuerte,
                    )
                  : null,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Guardar cambios'),
            ),
          ],
        ),
      ),
    );

    if (confirmar != true || !mounted) return;

    if (esInicializar) {
      final seguro = await confirmarConEspera(
        context,
        titulo: 'Inicializar día desde cero',
        mensaje:
            'Se borrarán las ollas activas y los contadores vendidos de hoy '
            'para iniciar con $pListo Puerco / $eListo Elote listos y '
            '$pCong Puerco / $eCong Elote congelados.',
        textoConfirmar: 'Sí, inicializar',
        colorConfirmar: c.alerta,
      );
      if (!seguro || !mounted) return;

      FeedbackService.logro();
      controller.inicializarInventarioDia(
        puercoCocidos: pListo,
        eloteCocidos: eListo,
        puercoCongelados: pCong,
        eloteCongelados: eCong,
      );
    } else {
      FeedbackService.exito();
      controller.editarInventarioExistencias(
        puercoCocidos: pListo,
        eloteCocidos: eListo,
        puercoCongelados: pCong,
        eloteCongelados: eCong,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final p = context.watch<PosController>();
    final inv = p.inventario;
    final reservado = p.reservadoParaHoy;
    final hayReservas = reservado.puerco > 0 || reservado.elote > 0;

    final todos = p.pedidosVisiblesEnOperacion;
    final cancelados = todos.where((x) => x.cancelado).toList();

    final pedidos = todos.where((x) {
      if (x.cancelado) return false;
      if (_filtro == 'Por entregar' && x.entregado) return false;
      if (_filtro == 'Por cobrar' && x.pagado) return false;
      return x.cliente.toLowerCase().contains(_busqueda.toLowerCase());
    }).toList();

    final List<Widget> tarjetas;
    if (pedidos.isEmpty) {
      tarjetas = const [
        Padding(
          padding: EdgeInsets.all(24),
          child: Center(child: Text('Sin pedidos con este filtro.')),
        ),
      ];
    } else if (_filtro == 'Por entregar') {
      tarjetas = _agruparPorEntregar(c, pedidos);
    } else {
      tarjetas = [
        for (final x in pedidos)
          TarjetaPedido(pedido: x, resaltado: _resaltados.contains(x.id)),
      ];
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CarruselOllas(),
          const SizedBox(height: 18),
          TituloMarcador(
            'Inventario',
            trailing: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _abrirDialogoAjustarInventario,
              icon: const Icon(Icons.tune, size: 16),
              label: const Text('Ajustar'),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.tarjeta,
              border: Border.all(color: c.borde),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Table(
              columnWidths: const {0: FlexColumnWidth(1.4)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: c.borde)),
                  ),
                  children: const [
                    SizedBox(),
                    Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Puerco',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Elote',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                _filaListos(c, inv.puercoCocidos, inv.eloteCocidos, reservado),
                _construirFilaInventario(
                  c: c,
                  etiqueta: 'Cociéndose',
                  valorPuerco: inv.puercoCociendose,
                  valorElote: inv.eloteCociendose,
                ),
                _construirFilaInventario(
                  c: c,
                  etiqueta: 'Congelados',
                  valorPuerco: inv.puercoCongelados,
                  valorElote: inv.eloteCongelados,
                ),
                _construirFilaInventario(
                  c: c,
                  etiqueta: 'Total',
                  valorPuerco: inv.totalPuercoDisponible,
                  valorElote: inv.totalEloteDisponible,
                  esTotal: true,
                ),
              ],
            ),
          ),
          if (hayReservas)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Toca la cifra de Listos para ver los pedidos reservados; '
                'mantenla presionada para ver los tamales libres.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 18),
          TituloMarcador('Pedidos', key: _keyPedidos),
          const SizedBox(height: 8),
          TextField(
            controller: _busquedaCtrl,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar cliente',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _busqueda = v),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final f in ['Todos', 'Por entregar', 'Por cobrar'])
                ChoiceChip(
                  label: Text(f),
                  selected: _filtro == f,
                  selectedColor: c.completadoSuave,
                  onSelected: (_) => _cambiarFiltro(f),
                ),
              BotonCancelados(cancelados: cancelados),
            ],
          ),
          const SizedBox(height: 8),
          ...tarjetas,
        ],
      ),
    );
  }

  List<Widget> _agruparPorEntregar(FogonColores c, List<Pedido> pedidos) {
    final inmediatos = pedidos.where((x) => x.horaEntrega == null).toList()
      ..sort((a, b) => a.horaRegistro.compareTo(b.horaRegistro));
    final programados = pedidos.where((x) => x.horaEntrega != null).toList()
      ..sort((a, b) => a.horaEntrega!.compareTo(b.horaEntrega!));

    return [
      if (inmediatos.isNotEmpty) ...[
        _encabezadoGrupo(
          icono: Icons.bolt,
          titulo: 'Inmediatos',
          cantidad: inmediatos.length,
          color: c.acento,
        ),
        for (final x in inmediatos)
          TarjetaPedido(pedido: x, resaltado: _resaltados.contains(x.id)),
      ],
      if (programados.isNotEmpty) ...[
        _encabezadoGrupo(
          clave: _keyProgramados,
          icono: Icons.schedule,
          titulo: 'Programados',
          cantidad: programados.length,
          color: c.tinta,
        ),
        for (final x in programados)
          TarjetaPedido(pedido: x, resaltado: _resaltados.contains(x.id)),
      ],
    ];
  }

  Widget _encabezadoGrupo({
    Key? clave,
    required IconData icono,
    required String titulo,
    required int cantidad,
    required Color color,
  }) {
    return Padding(
      key: clave,
      padding: const EdgeInsets.only(top: 10, bottom: 2),
      child: Row(
        children: [
          Icon(icono, size: 18, color: color),
          const SizedBox(width: 6),
          Text(
            '$titulo ($cantidad)',
            style: TextStyle(fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(child: Divider(color: color.withAlpha(80), height: 1)),
        ],
      ),
    );
  }

  TableRow _filaListos(
    FogonColores c,
    int puerco,
    int elote,
    ({int puerco, int elote}) reservado,
  ) {
    return TableRow(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.borde)),
      ),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Text('Listos'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: _celdaListos(
            c: c,
            listos: puerco,
            reserva: reservado.puerco,
            verLibres: _verLibresPuerco,
            onAlternar: () =>
                setState(() => _verLibresPuerco = !_verLibresPuerco),
            onIr: () => _irAReservas(puerco: true),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: _celdaListos(
            c: c,
            listos: elote,
            reserva: reservado.elote,
            verLibres: _verLibresElote,
            onAlternar: () =>
                setState(() => _verLibresElote = !_verLibresElote),
            onIr: () => _irAReservas(puerco: false),
          ),
        ),
      ],
    );
  }

  Widget _celdaListos({
    required FogonColores c,
    required int listos,
    required int reserva,
    required bool verLibres,
    required VoidCallback onAlternar,
    required VoidCallback onIr,
  }) {
    if (reserva <= 0) {
      return Text('$listos', textAlign: TextAlign.center);
    }
    final libres = listos - reserva;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        FeedbackService.toque();
        onIr();
      },
      onLongPress: () {
        FeedbackService.toque();
        onAlternar();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: verLibres
            ? Text(
                '$libres',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: libres < 0 ? c.alerta : c.completado,
                ),
              )
            : Row(
                children: [
                  const Spacer(),
                  Text('$listos'),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(left: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: c.acentoSuave,
                          border: Border.all(
                            color: c.acento.withValues(alpha: 0.45),
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '-$reserva',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.acento,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  TableRow _construirFilaInventario({
    required FogonColores c,
    required String etiqueta,
    required int valorPuerco,
    required int valorElote,
    bool esTotal = false,
  }) {
    final estiloNumero = TextStyle(
      fontWeight: esTotal ? FontWeight.w800 : FontWeight.w400,
    );

    return TableRow(
      decoration: esTotal
          ? BoxDecoration(
              border: Border(top: BorderSide(color: c.bordeFuerte)),
            )
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: c.borde)),
            ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            etiqueta,
            style: TextStyle(
              fontWeight: esTotal ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        Text('$valorPuerco', textAlign: TextAlign.center, style: estiloNumero),
        Text('$valorElote', textAlign: TextAlign.center, style: estiloNumero),
      ],
    );
  }
}

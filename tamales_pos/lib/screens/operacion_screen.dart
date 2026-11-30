import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import '../widgets/boton_cancelados.dart';
import '../widgets/carrusel_ollas.dart';
import '../widgets/stepper_cantidad.dart';
import '../widgets/tarjeta_pedido.dart';
import '../widgets/titulo_marcador.dart';

/// Pantalla principal de operación diaria del punto de venta (Pestaña 1).
///
/// Muestra el carrusel de ollas, el inventario y la lista de pedidos.
///
/// **Reservas en Listos:** si hay pedidos programados para hoy, la fila Listos
/// muestra `13 [-5]`. Tocar la celda lleva al filtro *Por entregar*, baja hasta
/// los pedidos programados e ilumina los que reservan ese sabor. Mantenerla
/// presionada alterna entre `13 [-5]` y los tamales realmente libres. Al
/// cambiar de filtro todo vuelve a su estado por defecto.
class OperacionScreen extends StatefulWidget {
  /// Crea una instancia de [OperacionScreen].
  const OperacionScreen({super.key});

  @override
  State<OperacionScreen> createState() => _OperacionScreenState();
}

class _OperacionScreenState extends State<OperacionScreen> {
  String _busqueda = '';
  String _filtro = 'Todos';
  final TextEditingController _busquedaCtrl = TextEditingController();

  /// Identificadores de los pedidos iluminados por tocar una reserva.
  Set<String> _resaltados = {};

  /// Si es `true` la celda Listos muestra los tamales libres en vez de `N [-R]`.
  bool _verLibresPuerco = false;
  bool _verLibresElote = false;

  /// Anclas para desplazar la pantalla hasta la lista de pedidos.
  final GlobalKey _keyPedidos = GlobalKey();
  final GlobalKey _keyProgramados = GlobalKey();

  /// Refresca la pantalla cada minuto para actualizar los pedidos atrasados y
  /// las reservas conforme avanza la hora.
  Timer? _reloj;

  static const Color _colorActivo = Color(0xFFD9F99D);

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

  /// Cambia el filtro y devuelve iluminado y alternancia de Listos a su
  /// estado por defecto.
  void _cambiarFiltro(String filtro) {
    setState(() {
      _filtro = filtro;
      _resaltados = {};
      _verLibresPuerco = false;
      _verLibresElote = false;
    });
  }

  /// Lleva a *Por entregar*, ilumina los pedidos programados de hoy que reservan
  /// el sabor indicado y desplaza la pantalla hasta ellos.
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

  /// Abre el modal para **Inicializar** el inventario del día (borrando ollas
  /// y vendidos previos) o **Editar** manualmente las existencias actuales.
  Future<void> _abrirDialogoInventario({required bool esInicializar}) async {
    final controller = context.read<PosController>();
    final inv = controller.inventario;

    int pListo = esInicializar ? 0 : inv.puercoCocidos;
    int eListo = esInicializar ? 0 : inv.eloteCocidos;
    int pCong = esInicializar ? 0 : inv.puercoCongelados;
    int eCong = esInicializar ? 0 : inv.eloteCongelados;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(
            esInicializar ? 'Inicializar inventario' : 'Editar inventario',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (esInicializar)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Reinicia el conteo del día desde cero y carga los tamales iniciales.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ),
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
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(esInicializar ? 'Inicializar' : 'Guardar cambios'),
            ),
          ],
        ),
      ),
    );

    if (confirmar == true && mounted) {
      if (esInicializar) {
        controller.inicializarInventarioDia(
          puercoCocidos: pListo,
          eloteCocidos: eListo,
          puercoCongelados: pCong,
          eloteCongelados: eCong,
        );
      } else {
        controller.editarInventarioExistencias(
          puercoCocidos: pListo,
          eloteCocidos: eListo,
          puercoCongelados: pCong,
          eloteCongelados: eCong,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<PosController>();
    final inv = p.inventario;
    final reservado = p.reservadoParaHoy;
    final hayReservas = reservado.puerco > 0 || reservado.elote > 0;

    // Los cancelados salen de todas las categorías y viven en su propia ficha.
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
      tarjetas = _agruparPorEntregar(pedidos);
    } else {
      tarjetas = [
        for (final x in pedidos)
          TarjetaPedido(pedido: x, resaltado: _resaltados.contains(x.id)),
      ];
    }

    // Columna dentro de un scroll (en vez de ListView) para que todas las
    // secciones existan y se pueda desplazar hasta la lista de pedidos.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TituloMarcador(
            'Tamales',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: _colorActivo,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                DateFormat('dd/MM/yy').format(DateTime.now()),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const CarruselOllas(),
          const SizedBox(height: 16),
          TituloMarcador(
            'Inventario',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      _abrirDialogoInventario(esInicializar: false),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Editar'),
                ),
                const SizedBox(width: 4),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _abrirDialogoInventario(esInicializar: true),
                  icon: const Icon(Icons.restart_alt, size: 16),
                  label: const Text('Inicializar'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Table(
            columnWidths: const {0: FlexColumnWidth(1.4)},
            children: [
              const TableRow(
                children: [
                  SizedBox(),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Puerco',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Elote',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              _filaListos(inv.puercoCocidos, inv.eloteCocidos, reservado),
              _construirFilaInventario(
                etiqueta: 'Cociéndose',
                valorPuerco: inv.puercoCociendose,
                valorElote: inv.eloteCociendose,
              ),
              _construirFilaInventario(
                etiqueta: 'Congelados',
                valorPuerco: inv.puercoCongelados,
                valorElote: inv.eloteCongelados,
              ),
              _construirFilaInventario(
                etiqueta: 'Total',
                valorPuerco: inv.totalPuercoDisponible,
                valorElote: inv.totalEloteDisponible,
                esTotal: true,
              ),
            ],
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
          const SizedBox(height: 16),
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
                  selectedColor: _colorActivo,
                  onSelected: (_) => _cambiarFiltro(f),
                ),
              // Ficha compacta: solo aparece si hay pedidos cancelados.
              BotonCancelados(cancelados: cancelados),
            ],
          ),
          const SizedBox(height: 8),
          ...tarjetas,
        ],
      ),
    );
  }

  /// Separa los pedidos pendientes en dos grupos con encabezado:
  ///
  /// 1. **Inmediatos** (sin hora programada), del más antiguo al más reciente,
  ///    porque el cliente está esperando.
  /// 2. **Programados**, en orden de hora de entrega. Los que ya pasaron de
  ///    hora se marcan "Atrasado" en su tarjeta.
  List<Widget> _agruparPorEntregar(List<Pedido> pedidos) {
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
          color: Colors.amber.shade900,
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
          color: Colors.indigo.shade700,
        ),
        for (final x in programados)
          TarjetaPedido(pedido: x, resaltado: _resaltados.contains(x.id)),
      ],
    ];
  }

  /// Encabezado de grupo con ícono, título, conteo y una línea que se extiende.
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
          Expanded(child: Divider(color: color.withAlpha(90), height: 1)),
        ],
      ),
    );
  }

  /// Fila Listos: cada celda muestra `N [-R]` si hay reservas.
  TableRow _filaListos(
    int puerco,
    int elote,
    ({int puerco, int elote}) reservado,
  ) {
    return TableRow(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text('Listos'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: _celdaListos(
            listos: puerco,
            reserva: reservado.puerco,
            verLibres: _verLibresPuerco,
            onAlternar: () =>
                setState(() => _verLibresPuerco = !_verLibresPuerco),
            onIr: () => _irAReservas(puerco: true),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: _celdaListos(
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

  /// Celda de Listos de un sabor.
  ///
  /// Sin reservas es un número normal. Con reservas muestra `N [-R]`: tocarla
  /// ejecuta [onIr] y mantenerla presionada ejecuta [onAlternar], que cambia a
  /// los tamales realmente libres (`N - R`, en rojo si faltan).
  Widget _celdaListos({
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
      onTap: onIr,
      onLongPress: onAlternar,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: verLibres
            ? Text(
                '$libres',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: libres < 0
                      ? Colors.red.shade700
                      : Colors.green.shade700,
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
                          color: Colors.orange.shade50,
                          border: Border.all(color: Colors.orange.shade300),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '-$reserva',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.orange.shade900,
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
          ? const BoxDecoration(
              border: Border(top: BorderSide(color: Colors.black45)),
            )
          : null,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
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

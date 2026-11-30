import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import '../widgets/dialogos/dialogo_regalo.dart';
import '../widgets/stepper_cantidad.dart';
import '../widgets/tarjeta_ticket.dart';
import '../widgets/titulo_marcador.dart';

/// Pantalla de captura rápida de pedidos y generación de ticket (Pestaña 2).
///
/// Además de la tarifa y los productos, permite **asignar hora** de entrega y
/// **asignar día** para capturar un pedido de otro día (por ejemplo, uno que
/// hicieron ayer cuando no estabas). Los regalos no se capturan aquí: se
/// registran desde el ícono de regalo del encabezado.
class TomarPedidoScreen extends StatefulWidget {
  /// Crea una instancia de [TomarPedidoScreen].
  const TomarPedidoScreen({super.key});

  @override
  State<TomarPedidoScreen> createState() => _TomarPedidoScreenState();
}

class _TomarPedidoScreenState extends State<TomarPedidoScreen> {
  String _nombre = '';
  TipoTarifa _tarifa = TipoTarifa.publico;

  /// `true` = entrega inmediata; `false` = se asignó una hora de entrega.
  bool _inmediato = true;
  TimeOfDay? _hora;

  /// `true` si se eligió "Asignar día"; [_fecha] guarda el día elegido.
  bool _otroDia = false;
  DateTime? _fecha;

  /// Solo al asignar un día pasado: el pedido ya se entregó / ya se cobró ese día.
  bool _yaEntregado = false;
  bool _yaCobrado = false;

  int _cantPuerco = 0;
  int _cantElote = 0;
  Pedido? _creado;
  int _formKey = 0;

  static const Color _colorMarcador = Color(0xFFD9F99D);

  /// Cuántos días hacia atrás se puede asignar un pedido.
  static const int _diasAtras = 90;

  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
  );

  int get _piezas => _cantPuerco + _cantElote;

  /// `true` si se asignó un día distinto de hoy (siempre pasado).
  bool get _esDiaPasado =>
      _otroDia && _fecha != null && !_mismoDia(_fecha!, DateTime.now());

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _elegirHora() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _hora ?? TimeOfDay.now(),
    );
    if (t != null) setState(() => _hora = t);
  }

  /// Abre el selector de fecha (de hoy hasta [_diasAtras] días atrás).
  Future<void> _elegirDia() async {
    final hoy = DateTime.now();
    final hoySinHora = DateTime(hoy.year, hoy.month, hoy.day);
    final d = await showDatePicker(
      context: context,
      helpText: 'Día del pedido',
      initialDate: _fecha ?? hoySinHora.subtract(const Duration(days: 1)),
      firstDate: hoySinHora.subtract(const Duration(days: _diasAtras)),
      lastDate: hoySinHora,
    );
    if (d != null) setState(() => _fecha = d);
  }

  /// Texto del día elegido: `Ayer · sáb 22 nov` o `sáb 22 nov`.
  String _textoDia(DateTime d) {
    final hoy = DateTime.now();
    final ayer = hoy.subtract(const Duration(days: 1));
    final fecha = DateFormat("EEE d 'de' MMM", 'es_MX').format(d);
    if (_mismoDia(d, hoy)) return 'Hoy · $fecha';
    if (_mismoDia(d, ayer)) return 'Ayer · $fecha';
    return fecha;
  }

  /// Registra el pedido.
  ///
  /// * Sin día asignado (o con hoy): se registra en este momento; si se asignó
  ///   hora, esa es la hora de entrega de hoy.
  /// * Con otro día: el pedido pertenece a ese día. Su hora de registro es la
  ///   hora asignada o, si no hay, la hora actual del reloj; la hora de
  ///   entrega (si se asignó) cae en ese mismo día. Si se marcó "ya entregado",
  ///   el pedido se guarda como entregado en esa fecha sin tocar los Listos de
  ///   hoy; si se marcó "ya cobrado", se guarda como pagado.
  void _confirmar() {
    final p = context.read<PosController>();
    final ahora = DateTime.now();
    final usaHora = !_inmediato && _hora != null;
    final dia = (_otroDia && _fecha != null) ? _fecha! : ahora;
    final esOtroDia = _otroDia && _fecha != null && !_mismoDia(_fecha!, ahora);

    DateTime enDia(TimeOfDay t) =>
        DateTime(dia.year, dia.month, dia.day, t.hour, t.minute);

    final entrega = usaHora ? enDia(_hora!) : null;
    final registro = esOtroDia
        ? enDia(usaHora ? _hora! : TimeOfDay.fromDateTime(ahora))
        : null;

    final pedido = p.agregarPedido(
      cliente: _nombre.trim(),
      tarifa: _tarifa,
      cantidadPuerco: _cantPuerco,
      cantidadElote: _cantElote,
      horaEntrega: entrega,
      horaRegistro: registro,
      entregado: esOtroDia && _yaEntregado,
      pagado: esOtroDia && _yaCobrado,
      historico: esOtroDia,
    );
    setState(() => _creado = pedido);
  }

  void _nuevo() => setState(() {
    _creado = null;
    _nombre = '';
    _cantPuerco = 0;
    _cantElote = 0;
    _tarifa = TipoTarifa.publico;
    _inmediato = true;
    _hora = null;
    _otroDia = false;
    _fecha = null;
    _yaEntregado = false;
    _yaCobrado = false;
    _formKey++;
  });

  @override
  Widget build(BuildContext context) {
    if (_creado != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TarjetaTicket(pedido: _creado!),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _nuevo,
            icon: const Icon(Icons.add),
            label: const Text('Nuevo pedido'),
          ),
        ],
      );
    }

    final p = context.watch<PosController>();
    final precios = p.precios;
    final precioPuerco = _tarifa == TipoTarifa.tienda
        ? precios.puercoTienda
        : precios.puercoPublico;
    final precioElote = _tarifa == TipoTarifa.tienda
        ? precios.eloteTienda
        : precios.elotePublico;
    final totalEstimado =
        (_cantPuerco * precioPuerco) + (_cantElote * precioElote);

    final puedeConfirmar =
        _piezas > 0 &&
        (_inmediato || _hora != null) &&
        (!_otroDia || _fecha != null);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TituloMarcador(
          'Pedido',
          // Acceso discreto al registro de regalos: solo un ícono.
          trailing: IconButton.outlined(
            tooltip: 'Registrar regalo',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.card_giftcard, size: 20),
            onPressed: () => mostrarDialogoRegalo(context),
          ),
        ),
        const SizedBox(height: 16),

        Autocomplete<String>(
          key: ValueKey(_formKey),
          optionsBuilder: (v) => p.clientesFrecuentes.where(
            (c) => c.toLowerCase().contains(v.text.toLowerCase()),
          ),
          onSelected: (v) => setState(() => _nombre = v),
          fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
            controller: ctrl,
            focusNode: focus,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nombre (opcional, vacío = Mostrador)',
              border: OutlineInputBorder(),
            ),
            onChanged: (v) => setState(() => _nombre = v),
          ),
        ),
        const SizedBox(height: 16),

        const Text('Tarifa', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        SegmentedButton<TipoTarifa>(
          segments: const [
            ButtonSegment(value: TipoTarifa.publico, label: Text('Público')),
            ButtonSegment(value: TipoTarifa.tienda, label: Text('Tienda')),
          ],
          selected: {_tarifa},
          onSelectionChanged: (s) => setState(() => _tarifa = s.first),
        ),
        const SizedBox(height: 16),

        const Text('Hora', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Inmediato')),
            ButtonSegment(value: false, label: Text('Asignar hora')),
          ],
          selected: {_inmediato},
          onSelectionChanged: (s) => setState(() => _inmediato = s.first),
        ),
        if (!_inmediato)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: _elegirHora,
              icon: const Icon(Icons.schedule),
              label: Text(
                _hora == null ? 'Elegir hora' : _hora!.format(context),
              ),
            ),
          ),
        const SizedBox(height: 16),

        const Text('Día', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Hoy')),
            ButtonSegment(value: true, label: Text('Asignar día')),
          ],
          selected: {_otroDia},
          onSelectionChanged: (s) => setState(() {
            _otroDia = s.first;
            if (!_otroDia) {
              _fecha = null;
              _yaEntregado = false;
              _yaCobrado = false;
            }
          }),
        ),
        if (_otroDia)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: _elegirDia,
              icon: const Icon(Icons.calendar_month),
              label: Text(_fecha == null ? 'Elegir día' : _textoDia(_fecha!)),
            ),
          ),
        if (_esDiaPasado) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                avatar: const Icon(Icons.local_shipping_outlined, size: 18),
                label: const Text('Ya entregado'),
                selected: _yaEntregado,
                showCheckmark: false,
                selectedColor: _colorMarcador,
                onSelected: (v) => setState(() => _yaEntregado = v),
              ),
              FilterChip(
                avatar: const Icon(Icons.payments_outlined, size: 18),
                label: const Text('Ya cobrado'),
                selected: _yaCobrado,
                showCheckmark: false,
                selectedColor: _colorMarcador,
                onSelected: (v) => setState(() => _yaCobrado = v),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Márcalos si ese día ya se entregó o cobró. Un pedido ya entregado '
            'no se descuenta de los Listos de hoy.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 16),

        const Text('Productos', style: TextStyle(fontWeight: FontWeight.w700)),
        _construirFilaProducto(
          nombre: 'Puerco',
          precioUnitario: precioPuerco,
          cantidad: _cantPuerco,
          onChanged: (v) => setState(() => _cantPuerco = v),
        ),
        _construirFilaProducto(
          nombre: 'Elote',
          precioUnitario: precioElote,
          cantidad: _cantElote,
          onChanged: (v) => setState(() => _cantElote = v),
        ),
        const SizedBox(height: 16),

        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            backgroundColor: _colorMarcador,
            foregroundColor: const Color.fromARGB(255, 1, 32, 4),
          ),
          onPressed: puedeConfirmar ? _confirmar : null,
          child: Text(
            'Confirmar pedido (${_moneda.format(totalEstimado)})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
        ),
      ],
    );
  }

  /// Renglón de un sabor: nombre y precio a la izquierda, contador con botones
  /// de +1 y +5 a la derecha.
  Widget _construirFilaProducto({
    required String nombre,
    required double precioUnitario,
    required int cantidad,
    required ValueChanged<int> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: const TextStyle(fontSize: 18)),
                Text(
                  '${_moneda.format(precioUnitario)} c/u',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          StepperCantidad(valor: cantidad, onChanged: onChanged),
        ],
      ),
    );
  }
}

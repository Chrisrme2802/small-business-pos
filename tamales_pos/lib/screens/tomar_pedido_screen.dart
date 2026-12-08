import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/pos_controller.dart';
import '../models/pedido.dart';
import '../theme/fogon_colores.dart';
import '../widgets/dialogos/dialogo_regalo.dart';
import '../widgets/stepper_cantidad.dart';
import '../widgets/tarjeta_ticket.dart';
import '../widgets/titulo_marcador.dart';
import '../widgets/icono_regalo.dart';
import '../services/feedback_service.dart';

/// Pantalla de captura rápida de pedidos y generación de ticket (Pestaña 2).
class TomarPedidoScreen extends StatefulWidget {
  const TomarPedidoScreen({super.key});

  @override
  State<TomarPedidoScreen> createState() => _TomarPedidoScreenState();
}

class _TomarPedidoScreenState extends State<TomarPedidoScreen> {
  String _nombre = '';
  TipoTarifa _tarifa = TipoTarifa.publico;

  /// `null` = entrega inmediata; con valor = hora programada.
  TimeOfDay? _hora;

  /// `null` = hoy; con valor = fecha pasada asignada.
  DateTime? _fecha;

  bool _yaEntregado = false;
  bool _yaCobrado = false;

  int _cantPuerco = 0;
  int _cantElote = 0;
  Pedido? _creado;
  int _formKey = 0;

  static const int _diasAtras = 90;
  static const int _diasAdelante = 60;

  static final NumberFormat _moneda = NumberFormat.currency(
    locale: 'es_MX',
    symbol: '\$',
  );

  int get _piezas => _cantPuerco + _cantElote;

  static DateTime _soloDia(DateTime d) => DateTime(d.year, d.month, d.day);

  bool get _esDiaPasado =>
      _fecha != null && _soloDia(_fecha!).isBefore(_soloDia(DateTime.now()));

  bool get _esDiaFuturo =>
      _fecha != null && _soloDia(_fecha!).isAfter(_soloDia(DateTime.now()));

  bool get _esMomentoPasado {
    if (_esDiaPasado) return true;
    if ((_fecha == null || _mismoDia(_fecha!, DateTime.now())) &&
        _hora != null) {
      final ahora = DateTime.now();
      final elegido = DateTime(
        ahora.year,
        ahora.month,
        ahora.day,
        _hora!.hour,
        _hora!.minute,
      );
      return elegido.isBefore(ahora);
    }
    return false;
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Abre el selector de hora directamente al tocar "Hora: Inmediato".
  Future<void> _elegirHora() async {
    final t = await showTimePicker(
      context: context,
      initialTime: _hora ?? TimeOfDay.now(),
    );
    FeedbackService.toque();
    if (t != null) {
      setState(() {
        _hora = t;
        if (!_esMomentoPasado) {
          _yaEntregado = false;
          _yaCobrado = false;
        }
      });
    }
  }

  /// Abre el selector de día directamente al tocar "Día: Hoy".
  Future<void> _elegirDia() async {
    final hoySinHora = _soloDia(DateTime.now());
    final d = await showDatePicker(
      context: context,
      helpText: 'Día del pedido',
      initialDate: _fecha ?? hoySinHora,
      firstDate: hoySinHora.subtract(const Duration(days: _diasAtras)),
      lastDate: hoySinHora.add(const Duration(days: _diasAdelante)),
    );
    FeedbackService.toque();
    if (d != null) {
      setState(() {
        _fecha = _mismoDia(d, hoySinHora) ? null : d;
        if (!_esMomentoPasado) {
          _yaEntregado = false;
          _yaCobrado = false;
        }
      });
    }
  }

  /// Texto corto del día para el botón compacto (`Hoy`, `Ayer` o `22 nov`).
  String _etiquetaDia() {
    if (_fecha == null) return 'Día: Hoy';
    final hoy = DateTime.now();
    if (_mismoDia(_fecha!, hoy)) return 'Día: Hoy';
    if (_mismoDia(_fecha!, hoy.add(const Duration(days: 1)))) {
      return 'Día: Mañana';
    }
    if (_mismoDia(_fecha!, hoy.subtract(const Duration(days: 1)))) {
      return 'Día: Ayer';
    }
    return 'Día: ${DateFormat('d MMM', 'es_MX').format(_fecha!)}';
  }

  void _confirmar() {
    final p = context.read<PosController>();
    final ahora = DateTime.now();
    final dia = _fecha ?? ahora;
    final esOtroDiaPasado = _esDiaPasado;
    final momentoPasado = _esMomentoPasado;

    DateTime enDia(TimeOfDay t) =>
        DateTime(dia.year, dia.month, dia.day, t.hour, t.minute);

    // Si es día futuro y no eligieron hora, conserva la hora actual en esa fecha futura.
    final entrega = _hora != null
        ? enDia(_hora!)
        : (_esDiaFuturo ? enDia(TimeOfDay.fromDateTime(ahora)) : null);

    final registro = esOtroDiaPasado
        ? enDia(_hora ?? TimeOfDay.fromDateTime(ahora))
        : null;

    final pedido = p.agregarPedido(
      cliente: _nombre.trim(),
      tarifa: _tarifa,
      cantidadPuerco: _cantPuerco,
      cantidadElote: _cantElote,
      horaEntrega: entrega,
      horaRegistro: registro,
      entregado: momentoPasado && _yaEntregado,
      pagado: momentoPasado && _yaCobrado,
      historico: esOtroDiaPasado,
    );
    FeedbackService.exito();
    setState(() => _creado = pedido);
  }

  void _nuevo() => setState(() {
    _creado = null;
    _nombre = '';
    _cantPuerco = 0;
    _cantElote = 0;
    _tarifa = TipoTarifa.publico;
    _hora = null;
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

    final c = context.colores;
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

    final puedeConfirmar = _piezas > 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Campo Nombre hasta arriba (según boceto)
        Autocomplete<String>(
          key: ValueKey(_formKey),
          optionsBuilder: (v) => p.clientesFrecuentes.where(
            (cliente) => cliente.toLowerCase().contains(v.text.toLowerCase()),
          ),
          onSelected: (v) => setState(() => _nombre = v),
          fieldViewBuilder: (ctx, ctrl, focus, _) => TextField(
            controller: ctrl,
            focusNode: focus,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Nombre (opcional, vacío = Mostrador)',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _nombre = v),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Título "Pedido" + tarjeta compacta de Tarifa / Regalo / Día / Hora
        const TituloMarcador('Pedido'),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: c.tarjeta,
            border: Border.all(color: c.borde),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              // Fila superior: Tarifa + [Público | Tienda] + Regalo
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                child: Row(
                  children: [
                    const Text(
                      'Tarifa',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SegmentedButton<TipoTarifa>(
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        segments: const [
                          ButtonSegment(
                            value: TipoTarifa.publico,
                            label: Text('Público'),
                          ),
                          ButtonSegment(
                            value: TipoTarifa.tienda,
                            label: Text('Tienda'),
                          ),
                        ],
                        selected: {_tarifa},
                        onSelectionChanged: (s) {
                          FeedbackService.toque();
                          setState(() => _tarifa = s.first);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: 'Registrar regalo',
                      style: IconButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const IconoRegalo(size: 20),
                      onPressed: () => mostrarDialogoRegalo(context),
                    ),
                  ],
                ),
              ),

              Divider(height: 1, color: c.borde),

              // Fila inferior: Día (izq) | Hora (der)
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _BotonParametro(
                        c: c,
                        icono: Icons.calendar_today_outlined,
                        texto: _etiquetaDia(),
                        activo: _fecha != null,
                        onTap: _elegirDia,
                        onLimpiar: _fecha != null
                            ? () => setState(() {
                                _fecha = null;
                                _yaEntregado = false;
                                _yaCobrado = false;
                              })
                            : null,
                      ),
                    ),
                    VerticalDivider(width: 1, color: c.borde),
                    Expanded(
                      child: _BotonParametro(
                        c: c,
                        icono: Icons.access_time,
                        texto: _hora == null
                            ? 'Hora: Inmediato'
                            : 'Hora: ${_hora!.format(context)}',
                        activo: _hora != null,
                        onTap: _elegirHora,
                        onLimpiar: _hora != null
                            ? () => setState(() => _hora = null)
                            : null,
                      ),
                    ),
                  ],
                ),
              ),

              // Opciones extra solo cuando se elige un día pasado
              if (_esMomentoPasado) ...[
                Divider(height: 1, color: c.borde),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          FilterChip(
                            avatar: const Icon(
                              Icons.local_shipping_outlined,
                              size: 16,
                            ),
                            label: const Text('Ya entregado'),
                            selected: _yaEntregado,
                            showCheckmark: false,
                            selectedColor: c.completadoSuave,
                            visualDensity: VisualDensity.compact,
                            onSelected: (v) {
                              FeedbackService.toque();
                              setState(() => _yaEntregado = v);
                            },
                          ),
                          FilterChip(
                            avatar: const Icon(
                              Icons.payments_outlined,
                              size: 16,
                            ),
                            label: const Text('Ya cobrado'),
                            selected: _yaCobrado,
                            showCheckmark: false,
                            selectedColor: c.completadoSuave,
                            visualDensity: VisualDensity.compact,
                            onSelected: (v) {
                              FeedbackService.toque();
                              setState(() => _yaCobrado = v);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _esDiaPasado
                            ? 'Un pedido ya entregado de otro día no se descuenta de los Listos de hoy.'
                            : 'Si marcas "Ya entregado", se descontará ahora de tus Listos.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
              if (_esDiaFuturo) ...[
                Divider(height: 1, color: c.borde),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  child: Text(
                    'Pedido programado para otro día: no resta ni aparta tamales de tus Listos de hoy.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. Productos
        const TituloMarcador('Productos'),
        const SizedBox(height: 8),
        _construirFilaProducto(
          c: c,
          nombre: 'Puerco',
          precioUnitario: precioPuerco,
          cantidad: _cantPuerco,
          onChanged: (v) => setState(() => _cantPuerco = v),
        ),
        const SizedBox(height: 8),
        _construirFilaProducto(
          c: c,
          nombre: 'Elote',
          precioUnitario: precioElote,
          cantidad: _cantElote,
          onChanged: (v) => setState(() => _cantElote = v),
        ),
        const SizedBox(height: 18),

        // 4. Botón principal de confirmación
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          onPressed: puedeConfirmar ? _confirmar : null,
          child: Text(
            'Confirmar pedido (${_moneda.format(totalEstimado)})',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
        ),
      ],
    );
  }

  Widget _construirFilaProducto({
    required FogonColores c,
    required String nombre,
    required double precioUnitario,
    required int cantidad,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.tarjeta,
        border: Border.all(color: c.borde),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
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

/// Celda interactiva para Día y Hora dentro de la tarjeta de configuración.
class _BotonParametro extends StatelessWidget {
  final FogonColores c;
  final IconData icono;
  final String texto;
  final bool activo;
  final VoidCallback onTap;
  final VoidCallback? onLimpiar;

  const _BotonParametro({
    required this.c,
    required this.icono,
    required this.texto,
    required this.activo,
    required this.onTap,
    this.onLimpiar,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icono, size: 16, color: activo ? c.completado : c.tinta),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                texto,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: activo ? FontWeight.w800 : FontWeight.w600,
                  color: activo ? c.acento : c.tinta,
                ),
              ),
            ),
            if (onLimpiar != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onLimpiar,
                child: Icon(Icons.close, size: 15, color: c.tintaSuave),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

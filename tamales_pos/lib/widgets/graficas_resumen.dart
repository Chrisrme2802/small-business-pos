import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pedido.dart';
import 'titulo_marcador.dart';

/// Magnitud que se grafica en el eje vertical.
enum _Metrica {
  pedidos('Pedidos'),
  ventas('Ventas'),
  piezas('Piezas');

  const _Metrica(this.etiqueta);

  /// Texto mostrado en el selector.
  final String etiqueta;
}

const Color _colorBase = colorMarcador;
const Color _colorPico = Color(0xFF8B1E3F);

// ---------------------------------------------------------------------------
// Helpers de datos y formato
// ---------------------------------------------------------------------------

/// Aporte de un pedido a la métrica elegida.
double _valor(Pedido p, _Metrica m) => switch (m) {
  _Metrica.pedidos => 1,
  _Metrica.ventas => p.totalPesos,
  _Metrica.piezas => p.totalPiezas.toDouble(),
};

/// Texto completo de un valor, por ejemplo `12 pedidos` o `$450.00`.
String _formato(double v, _Metrica m) {
  final n = v.round();
  return switch (m) {
    _Metrica.pedidos => '$n ${n == 1 ? 'pedido' : 'pedidos'}',
    _Metrica.ventas => moneda.format(v),
    _Metrica.piezas => '$n ${n == 1 ? 'pieza' : 'piezas'}',
  };
}

/// Texto corto para el eje vertical (`$1.2k`, `12`).
String _formatoCorto(double v, _Metrica m) {
  if (m != _Metrica.ventas) return v.round().toString();
  if (v >= 1000) {
    return '\$${(v / 1000).toStringAsFixed(v % 1000 == 0 ? 0 : 1)}k';
  }
  return '\$${v.round()}';
}

String _hora12(int h) => '${h % 12 == 0 ? 12 : h % 12}';
String _horaCorta(int h) => '${_hora12(h)}${h < 12 ? 'a' : 'p'}';
String _horaLarga(int h) => '${_hora12(h)}:00 ${h < 12 ? 'a. m.' : 'p. m.'}';

/// Nombre del día de la semana (`1` lunes … `7` domingo).
String _nombreDia(int dia) => toBeginningOfSentenceCase(
  DateFormat('EEEE', 'es_MX').format(DateTime(2024, 1, dia)),
)!; // 1 ene 2024 fue lunes

Map<int, double> _porHora(List<Pedido> pedidos, _Metrica m) {
  final r = <int, double>{};
  for (final p in pedidos) {
    r.update(
      p.horaRegistro.hour,
      (v) => v + _valor(p, m),
      ifAbsent: () => _valor(p, m),
    );
  }
  return r;
}

Map<int, double> _porDia(List<Pedido> pedidos, _Metrica m) {
  final r = <int, double>{};
  for (final p in pedidos) {
    r.update(
      p.horaRegistro.weekday,
      (v) => v + _valor(p, m),
      ifAbsent: () => _valor(p, m),
    );
  }
  return r;
}

double _maximo(Iterable<double> valores) =>
    valores.fold<double>(0, (a, b) => math.max(a, b));

/// Separación "bonita" entre líneas de la cuadrícula (1, 2, 5 × 10ⁿ).
double _paso(double maximo, _Metrica m) {
  if (m != _Metrica.ventas) return math.max(1, (maximo / 4).ceilToDouble());
  final raw = maximo / 4;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final n = raw / mag;
  final f = n <= 1
      ? 1
      : n <= 2
      ? 2
      : n <= 5
      ? 5
      : 10;
  return f * mag;
}

/// Altura máxima del eje, con un escalón de margen sobre la barra más alta.
double _techo(double maximo, double paso) {
  final t = (maximo / paso).ceil() * paso;
  return t <= maximo ? t + paso : t;
}

FlGridData _cuadricula(double paso) => FlGridData(
  show: true,
  drawVerticalLine: false,
  horizontalInterval: paso,
  getDrawingHorizontalLine: (_) =>
      FlLine(color: Colors.black12, strokeWidth: 1),
);

FlTitlesData _titulos({
  required double paso,
  required _Metrica metrica,
  required String Function(int) abajo,
}) {
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 42,
        interval: paso,
        getTitlesWidget: (v, _) => Text(
          _formatoCorto(v, metrica),
          textAlign: TextAlign.right,
          style: const TextStyle(fontSize: 10, color: Colors.black54),
        ),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 24,
        getTitlesWidget: (v, _) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            abajo(v.toInt()),
            style: const TextStyle(fontSize: 11, color: Colors.black87),
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Sección completa
// ---------------------------------------------------------------------------

/// Bloque de gráficas de la pestaña Resumen.
///
/// Muestra tres cosas, todas con el mismo selector de métrica
/// (pedidos, ventas o piezas):
///
/// 1. **Por día:** una barra por día de la semana. Al tocar una barra se abre
///    debajo la gráfica **por hora de ese día únicamente**.
/// 2. **Detalle del día:** visible solo con un día seleccionado.
/// 3. **Horas pico:** la gráfica por hora de **todos los días** juntos, con
///    la hora más fuerte resaltada en tinto.
///
/// Se ignoran los pedidos cancelados y las devoluciones. Las horas se toman
/// de [Pedido.horaRegistro].
class SeccionGraficas extends StatefulWidget {
  /// Pedidos de la semana (o grupo de semanas) que se quiere graficar.
  final List<Pedido> pedidos;

  /// Crea una instancia de [SeccionGraficas].
  const SeccionGraficas({super.key, required this.pedidos});

  @override
  State<SeccionGraficas> createState() => _SeccionGraficasState();
}

class _SeccionGraficasState extends State<SeccionGraficas> {
  _Metrica _metrica = _Metrica.pedidos;

  /// Día de la semana seleccionado (`1` lunes … `7` domingo) o `null`.
  int? _dia;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final validos = widget.pedidos
        .where((p) => !p.cancelado && !p.esDevolucion)
        .toList();
    final porDia = _porDia(validos, _metrica);
    final delDia = _dia == null
        ? const <Pedido>[]
        : validos.where((p) => p.horaRegistro.weekday == _dia).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SegmentedButton<_Metrica>(
          showSelectedIcon: false,
          segments: [
            for (final m in _Metrica.values)
              ButtonSegment(value: m, label: Text(m.etiqueta)),
          ],
          selected: {_metrica},
          onSelectionChanged: (s) => setState(() => _metrica = s.first),
        ),
        const SizedBox(height: 16),

        Text('Por día', style: t.titleSmall),
        Text(
          _dia == null
              ? 'Toca una barra para ver ese día por hora.'
              : '${_nombreDia(_dia!)}: ${_formato(porDia[_dia] ?? 0, _metrica)}',
          style: t.bodySmall,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 190,
          child: _GraficaDias(
            porDia: porDia,
            metrica: _metrica,
            seleccionado: _dia,
            onDia: (d) => setState(() => _dia = _dia == d ? null : d),
          ),
        ),

        if (_dia != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 12),
            decoration: BoxDecoration(
              border: Border.all(color: _colorBase, width: 1.5),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_nombreDia(_dia!)} · por hora',
                        style: t.titleSmall,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar detalle del día',
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => setState(() => _dia = null),
                    ),
                  ],
                ),
                _GraficaHoras(
                  key: ValueKey('dia-$_dia'),
                  pedidos: delDia,
                  metrica: _metrica,
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),
        Text('Horas pico · todos los días', style: t.titleSmall),
        const SizedBox(height: 4),
        _GraficaHoras(
          key: const ValueKey('general'),
          pedidos: validos,
          metrica: _metrica,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Gráfica por día de la semana
// ---------------------------------------------------------------------------

class _GraficaDias extends StatelessWidget {
  final Map<int, double> porDia;
  final _Metrica metrica;
  final int? seleccionado;
  final ValueChanged<int> onDia;

  const _GraficaDias({
    required this.porDia,
    required this.metrica,
    required this.seleccionado,
    required this.onDia,
  });

  @override
  Widget build(BuildContext context) {
    final maximo = _maximo(porDia.values);
    if (maximo <= 0)
      return const Center(child: Text('Sin datos para graficar.'));

    const letras = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    final paso = _paso(maximo, metrica);
    final maxY = _techo(maximo, paso);

    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: _cuadricula(paso),
        titlesData: _titulos(
          paso: paso,
          metrica: metrica,
          abajo: (d) => letras[(d - 1).clamp(0, 6)],
        ),
        barTouchData: BarTouchData(
          enabled: true,
          handleBuiltInTouches: false,
          touchCallback: (event, response) {
            if (event is! FlTapUpEvent) return;
            final spot = response?.spot;
            if (spot == null) return;
            final dia = spot.touchedBarGroup.x.toInt();
            if ((porDia[dia] ?? 0) > 0) onDia(dia);
          },
        ),
        barGroups: [
          for (var d = 1; d <= 7; d++)
            BarChartGroupData(
              x: d,
              barRods: [
                BarChartRodData(
                  toY: porDia[d] ?? 0,
                  width: 24,
                  color: seleccionado == null || seleccionado == d
                      ? _colorBase
                      : _colorBase.withAlpha(90),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                  borderSide: seleccionado == d
                      ? const BorderSide(color: Colors.black87, width: 2)
                      : BorderSide.none,
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: maxY,
                    color: Colors.black.withAlpha(10),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Gráfica por hora
// ---------------------------------------------------------------------------

class _GraficaHoras extends StatefulWidget {
  final List<Pedido> pedidos;
  final _Metrica metrica;

  const _GraficaHoras({
    super.key,
    required this.pedidos,
    required this.metrica,
  });

  @override
  State<_GraficaHoras> createState() => _GraficaHorasState();
}

class _GraficaHorasState extends State<_GraficaHoras> {
  /// Hora tocada por la persona, para mostrar su valor exacto.
  int? _hora;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final m = widget.metrica;
    final porHora = _porHora(widget.pedidos, m);
    final maximo = _maximo(porHora.values);

    if (maximo <= 0) {
      return const SizedBox(
        height: 80,
        child: Center(child: Text('Sin datos para graficar.')),
      );
    }

    // Rango visible: desde una hora antes de la primera venta hasta una
    // después de la última, con un mínimo de 6 barras.
    final horas = porHora.keys;
    var ini = math.max(0, horas.reduce(math.min) - 1);
    var fin = math.min(23, horas.reduce(math.max) + 1);
    while (fin - ini < 5 && (ini > 0 || fin < 23)) {
      if (ini > 0) ini--;
      if (fin - ini < 5 && fin < 23) fin++;
    }
    final cantidad = fin - ini + 1;

    final paso = _paso(maximo, m);
    final maxY = _techo(maximo, paso);
    final pico = porHora.entries.firstWhere((e) => e.value == maximo).key;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hora pico: ${_horaLarga(pico)} a ${_horaLarga((pico + 1) % 24)} · ${_formato(maximo, m)}',
          style: t.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: _colorPico,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 200,
          child: LayoutBuilder(
            builder: (context, c) {
              final ancho = ((c.maxWidth - 46) / cantidad * 0.6)
                  .clamp(6.0, 22.0)
                  .toDouble();
              return BarChart(
                BarChartData(
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  gridData: _cuadricula(paso),
                  titlesData: _titulos(
                    paso: paso,
                    metrica: m,
                    abajo: (h) =>
                        (cantidad <= 12 || h.isEven) ? _horaCorta(h) : '',
                  ),
                  barTouchData: BarTouchData(
                    enabled: true,
                    handleBuiltInTouches: false,
                    touchCallback: (event, response) {
                      if (event is! FlTapUpEvent) return;
                      final spot = response?.spot;
                      setState(() => _hora = spot?.touchedBarGroup.x.toInt());
                    },
                  ),
                  barGroups: [
                    for (var h = ini; h <= fin; h++)
                      BarChartGroupData(
                        x: h,
                        barRods: [
                          BarChartRodData(
                            toY: porHora[h] ?? 0,
                            width: ancho,
                            color: (porHora[h] ?? 0) == maximo
                                ? _colorPico
                                : _colorBase,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                            borderSide: _hora == h
                                ? const BorderSide(
                                    color: Colors.black87,
                                    width: 2,
                                  )
                                : BorderSide.none,
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: maxY,
                              color: Colors.black.withAlpha(10),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _hora == null
              ? 'Toca una barra para ver su detalle.'
              : '${_horaLarga(_hora!)}: ${_formato(porHora[_hora!] ?? 0, m)}',
          style: t.bodySmall,
        ),
      ],
    );
  }
}

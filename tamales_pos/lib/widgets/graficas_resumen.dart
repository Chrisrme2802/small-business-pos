import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/pedido.dart';
import '../theme/fogon_colores.dart';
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

/// Filtro opcional por sabor para las gráficas.
enum _SaborFiltro {
  todos('Todos'),
  puerco('Puerco'),
  elote('Elote');

  const _SaborFiltro(this.etiqueta);

  final String etiqueta;
}

/// Modo de agrupación de la primera gráfica.
enum _Agrupacion {
  dia('Por día'),
  semana('Por semana');

  const _Agrupacion(this.etiqueta);

  final String etiqueta;
}

// ---------------------------------------------------------------------------
// Helpers de datos y formato
// ---------------------------------------------------------------------------

/// Aporte de un pedido a la métrica elegida respetando el filtro de sabor.
double _valor(Pedido p, _Metrica m, _SaborFiltro s) => switch (s) {
  _SaborFiltro.todos => switch (m) {
    _Metrica.pedidos => 1,
    _Metrica.ventas => p.totalPesos,
    _Metrica.piezas => p.totalPiezas.toDouble(),
  },
  _SaborFiltro.puerco => switch (m) {
    _Metrica.pedidos => p.cantidadPuerco > 0 ? 1 : 0,
    _Metrica.ventas => p.cantidadPuerco * p.precioPuercoAplicado,
    _Metrica.piezas => p.cantidadPuerco.toDouble(),
  },
  _SaborFiltro.elote => switch (m) {
    _Metrica.pedidos => p.cantidadElote > 0 ? 1 : 0,
    _Metrica.ventas => p.cantidadElote * p.precioEloteAplicado,
    _Metrica.piezas => p.cantidadElote.toDouble(),
  },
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
String _horaCorta(int h) => '${_hora12(h)} ${h < 12 ? 'am' : 'pm'}';
String _horaLarga(int h) => '${_hora12(h)}:00 ${h < 12 ? 'a. m.' : 'p. m.'}';

/// Nombre del día de la semana (`1` lunes … `7` domingo).
String _nombreDia(int dia) => toBeginningOfSentenceCase(
  DateFormat('EEEE', 'es_MX').format(DateTime(2024, 1, dia)),
)!; // 1 ene 2024 fue lunes

String _etiquetaSemana(String semanaId) {
  if (semanaId == 'actual') return 'Actual';
  return semanaId.length >= 10 ? semanaId.substring(5, 10) : semanaId;
}

Map<int, double> _porHora(List<Pedido> pedidos, _Metrica m, _SaborFiltro s) {
  final r = <int, double>{};
  for (final p in pedidos) {
    final val = _valor(p, m, s);
    if (val <= 0) continue;
    r.update(p.horaRegistro.hour, (v) => v + val, ifAbsent: () => val);
  }
  return r;
}

Map<int, double> _porDia(List<Pedido> pedidos, _Metrica m, _SaborFiltro s) {
  final r = <int, double>{};
  for (final p in pedidos) {
    final val = _valor(p, m, s);
    if (val <= 0) continue;
    r.update(p.horaRegistro.weekday, (v) => v + val, ifAbsent: () => val);
  }
  return r;
}

List<({String id, double total})> _porSemana(
  List<Pedido> pedidos,
  _Metrica m,
  _SaborFiltro s,
) {
  final mapa = <String, double>{};
  for (final p in pedidos) {
    final val = _valor(p, m, s);
    mapa.update(p.semanaId, (v) => v + val, ifAbsent: () => val);
  }

  final cerradas = mapa.keys.where((k) => k != 'actual').toList()..sort();

  return [
    for (final id in cerradas) (id: id, total: mapa[id] ?? 0),
    if (mapa.containsKey('actual') || cerradas.isNotEmpty)
      (id: 'actual', total: mapa['actual'] ?? 0),
  ];
}

double _maximo(Iterable<double> valores) =>
    valores.fold<double>(0, (a, b) => math.max(a, b));

({double paso, double techo}) _escala(double maximo) {
  const base = [1.0, 2.0, 5.0];
  var magnitud = 1.0;
  while (true) {
    for (final b in base) {
      final paso = b * magnitud;
      final tramos = (maximo / paso - 1e-9).ceil();
      if (tramos <= 5) {
        return (paso: paso, techo: math.max(1, tramos) * paso);
      }
    }
    magnitud *= 10;
  }
}

FlGridData _cuadricula(double paso, Color colorLinea) => FlGridData(
  show: true,
  drawVerticalLine: false,
  horizontalInterval: paso,
  getDrawingHorizontalLine: (_) => FlLine(color: colorLinea, strokeWidth: 1),
);

FlTitlesData _titulos({
  required double paso,
  required _Metrica metrica,
  required FogonColores colores,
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
          style: TextStyle(fontSize: 10, color: colores.tintaSuave),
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
            style: TextStyle(fontSize: 11, color: colores.tinta),
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Sección completa
// ---------------------------------------------------------------------------

class SeccionGraficas extends StatefulWidget {
  final List<Pedido> pedidos;

  const SeccionGraficas({super.key, required this.pedidos});

  @override
  State<SeccionGraficas> createState() => _SeccionGraficasState();
}

class _SeccionGraficasState extends State<SeccionGraficas> {
  _Metrica _metrica = _Metrica.pedidos;
  _SaborFiltro _sabor = _SaborFiltro.todos;
  _Agrupacion _agrupacion = _Agrupacion.dia;

  /// Día de la semana seleccionado (`1` lunes … `7` domingo) o `null`.
  int? _dia;

  /// `semanaId` seleccionada en modo semana o `null`.
  String? _semanaId;

  Color _colorActivo(FogonColores c) => switch (_sabor) {
    _SaborFiltro.todos => c.acento,
    _SaborFiltro.puerco => c.acento,
    _SaborFiltro.elote => c.completado,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    final validos = widget.pedidos
        .where((p) => !p.cancelado && !p.esDevolucion)
        .toList();

    final colorBarra = _colorActivo(c);
    final porDia = _porDia(validos, _metrica, _sabor);
    final porSemana = _porSemana(validos, _metrica, _sabor);

    final hayFiltroTiempo =
        (_agrupacion == _Agrupacion.dia && _dia != null) ||
        (_agrupacion == _Agrupacion.semana && _semanaId != null);

    final filtradosParaHoras = switch (_agrupacion) {
      _Agrupacion.dia =>
        _dia == null
            ? validos
            : validos.where((p) => p.horaRegistro.weekday == _dia).toList(),
      _Agrupacion.semana =>
        _semanaId == null
            ? validos
            : validos.where((p) => p.semanaId == _semanaId).toList(),
    };

    final totalPuerco = validos.fold<double>(
      0,
      (s, p) => s + _valor(p, _metrica, _SaborFiltro.puerco),
    );
    final totalElote = validos.fold<double>(
      0,
      (s, p) => s + _valor(p, _metrica, _SaborFiltro.elote),
    );
    final sumaSabores = totalPuerco + totalElote;
    final pctPuerco = sumaSabores == 0
        ? 0
        : (totalPuerco * 100 / sumaSabores).round();
    final pctElote = sumaSabores == 0 ? 0 : 100 - pctPuerco;

    final tieneMultiplesSemanas = porSemana.length > 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<_Metrica>(
            showSelectedIcon: false,
            segments: [
              for (final m in _Metrica.values)
                ButtonSegment(value: m, label: Text(m.etiqueta)),
            ],
            selected: {_metrica},
            onSelectionChanged: (s) => setState(() => _metrica = s.first),
          ),
        ),
        const SizedBox(height: 10),

        // Filtro por sabor + toggle día/semana
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final s in _SaborFiltro.values)
              ChoiceChip(
                label: Text(s.etiqueta),
                selected: _sabor == s,
                selectedColor: s == _SaborFiltro.elote
                    ? c.completadoSuave
                    : c.acentoSuave,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _sabor = s),
              ),
            if (tieneMultiplesSemanas) ...[
              const SizedBox(width: 4),
              ChoiceChip(
                label: const Text('Por día'),
                selected: _agrupacion == _Agrupacion.dia,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() {
                  _agrupacion = _Agrupacion.dia;
                  _semanaId = null;
                }),
              ),
              ChoiceChip(
                label: const Text('Por semana'),
                selected: _agrupacion == _Agrupacion.semana,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() {
                  _agrupacion = _Agrupacion.semana;
                  _dia = null;
                }),
              ),
            ],
          ],
        ),

        // Comparativa compacta Puerco vs. Elote en la misma métrica
        if (sumaSabores > 0) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (totalPuerco > 0)
                    Expanded(
                      flex: (totalPuerco * 100).round().clamp(1, 1 << 30),
                      child: ColoredBox(color: c.acento),
                    ),
                  if (totalElote > 0)
                    Expanded(
                      flex: (totalElote * 100).round().clamp(1, 1 << 30),
                      child: ColoredBox(color: c.completado),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Puerco: ${_formato(totalPuerco, _metrica)} ($pctPuerco%)',
                  style: t.labelSmall?.copyWith(color: c.acento),
                ),
              ),
              Text(
                'Elote: ${_formato(totalElote, _metrica)} ($pctElote%)',
                style: t.labelSmall?.copyWith(color: c.completado),
              ),
            ],
          ),
        ],

        const SizedBox(height: 16),

        // ─── Gráfica 1: Por día o Por semana ───
        Text(
          _agrupacion == _Agrupacion.dia ? 'Por día' : 'Por semana',
          style: t.titleSmall,
        ),
        Text(
          _agrupacion == _Agrupacion.dia
              ? (_dia == null
                    ? 'Toca una barra para ver ese día por hora.'
                    : '${_nombreDia(_dia!)}: ${_formato(porDia[_dia] ?? 0, _metrica)}')
              : (_semanaId == null
                    ? 'Toca una semana para ver sus horas pico.'
                    : '${_etiquetaSemana(_semanaId!)}: ${_formato(porSemana.firstWhere((e) => e.id == _semanaId, orElse: () => (id: '', total: 0)).total, _metrica)}'),
          style: t.bodySmall,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 190,
          child: _agrupacion == _Agrupacion.dia
              ? _GraficaDias(
                  porDia: porDia,
                  metrica: _metrica,
                  colorBarra: colorBarra,
                  seleccionado: _dia,
                  onDia: (d) => setState(() => _dia = _dia == d ? null : d),
                )
              : _GraficaSemanas(
                  semanas: porSemana,
                  metrica: _metrica,
                  colorBarra: colorBarra,
                  seleccionada: _semanaId,
                  onSemana: (id) =>
                      setState(() => _semanaId = _semanaId == id ? null : id),
                ),
        ),

        // ─── Gráfica 2: Horas pico ───
        const SizedBox(height: 24),
        SizedBox(
          height: 36,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  !hayFiltroTiempo
                      ? 'Horas pico · todos los días'
                      : _agrupacion == _Agrupacion.dia
                      ? '${_nombreDia(_dia!)} · por hora'
                      : '${_etiquetaSemana(_semanaId!)} · por hora',
                  style: t.titleSmall,
                ),
              ),
              if (hayFiltroTiempo)
                IconButton(
                  tooltip: 'Quitar filtro',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => setState(() {
                    _dia = null;
                    _semanaId = null;
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _GraficaHoras(
            key: ValueKey(
              '${_agrupacion.name}_${_dia ?? ''}_${_semanaId ?? ''}_${_sabor.name}',
            ),
            pedidos: filtradosParaHoras,
            metrica: _metrica,
            sabor: _sabor,
            colorBarra: colorBarra,
          ),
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
  final Color colorBarra;
  final int? seleccionado;
  final ValueChanged<int> onDia;

  const _GraficaDias({
    required this.porDia,
    required this.metrica,
    required this.colorBarra,
    required this.seleccionado,
    required this.onDia,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final maximo = _maximo(porDia.values);
    if (maximo <= 0) {
      return const Center(child: Text('Sin datos para graficar.'));
    }

    const letras = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    final escala = _escala(maximo);
    final paso = escala.paso;
    final maxY = escala.techo;

    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: _cuadricula(paso, c.borde),
        titlesData: _titulos(
          paso: paso,
          metrica: metrica,
          colores: c,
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
                      ? colorBarra
                      : colorBarra.withValues(alpha: 0.35),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                  borderSide: seleccionado == d
                      ? BorderSide(color: c.tinta, width: 2)
                      : BorderSide.none,
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: maxY,
                    color: c.tinta.withValues(alpha: 0.04),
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
// Gráfica por semana
// ---------------------------------------------------------------------------

class _GraficaSemanas extends StatelessWidget {
  final List<({String id, double total})> semanas;
  final _Metrica metrica;
  final Color colorBarra;
  final String? seleccionada;
  final ValueChanged<String> onSemana;

  const _GraficaSemanas({
    required this.semanas,
    required this.metrica,
    required this.colorBarra,
    required this.seleccionada,
    required this.onSemana,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final maximo = _maximo(semanas.map((s) => s.total));
    if (maximo <= 0) {
      return const Center(child: Text('Sin datos para graficar.'));
    }

    final escala = _escala(maximo);
    final paso = escala.paso;
    final maxY = escala.techo;

    return LayoutBuilder(
      builder: (context, constraints) {
        final anchoCalculado = semanas.length * 64.0;
        final necesitaScroll = anchoCalculado > constraints.maxWidth;

        final grafica = BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: _cuadricula(paso, c.borde),
            titlesData: _titulos(
              paso: paso,
              metrica: metrica,
              colores: c,
              abajo: (i) => (i >= 0 && i < semanas.length)
                  ? _etiquetaSemana(semanas[i].id)
                  : '',
            ),
            barTouchData: BarTouchData(
              enabled: true,
              handleBuiltInTouches: false,
              touchCallback: (event, response) {
                if (event is! FlTapUpEvent) return;
                final spot = response?.spot;
                if (spot == null) return;
                final idx = spot.touchedBarGroup.x.toInt();
                if (idx >= 0 &&
                    idx < semanas.length &&
                    semanas[idx].total > 0) {
                  onSemana(semanas[idx].id);
                }
              },
            ),
            barGroups: [
              for (var i = 0; i < semanas.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: semanas[i].total,
                      width: 28,
                      color:
                          seleccionada == null || seleccionada == semanas[i].id
                          ? colorBarra
                          : colorBarra.withValues(alpha: 0.35),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                      borderSide: seleccionada == semanas[i].id
                          ? BorderSide(color: c.tinta, width: 2)
                          : BorderSide.none,
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: c.tinta.withValues(alpha: 0.04),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        );

        if (!necesitaScroll) return grafica;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: SizedBox(width: anchoCalculado, child: grafica),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Gráfica por hora
// ---------------------------------------------------------------------------

class _GraficaHoras extends StatefulWidget {
  final List<Pedido> pedidos;
  final _Metrica metrica;
  final _SaborFiltro sabor;
  final Color colorBarra;

  const _GraficaHoras({
    super.key,
    required this.pedidos,
    required this.metrica,
    required this.sabor,
    required this.colorBarra,
  });

  @override
  State<_GraficaHoras> createState() => _GraficaHorasState();
}

class _GraficaHorasState extends State<_GraficaHoras> {
  /// Hora tocada por la persona, para mostrar su valor exacto.
  int? _hora;

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final t = Theme.of(context).textTheme;
    final m = widget.metrica;
    final porHora = _porHora(widget.pedidos, m, widget.sabor);
    final maximo = _maximo(porHora.values);

    if (maximo <= 0) {
      return const SizedBox(
        height: 80,
        child: Center(child: Text('Sin datos para graficar.')),
      );
    }

    final horas = porHora.keys;
    var ini = math.max(0, horas.reduce(math.min) - 1);
    var fin = math.min(23, horas.reduce(math.max) + 1);
    while (fin - ini < 5 && (ini > 0 || fin < 23)) {
      if (ini > 0) ini--;
      if (fin - ini < 5 && fin < 23) fin++;
    }
    final cantidad = fin - ini + 1;
    final cadaN = cantidad <= 8 ? 1 : (cantidad <= 16 ? 2 : 3);

    final escala = _escala(maximo);
    final paso = escala.paso;
    final maxY = escala.techo;
    final pico = porHora.entries.firstWhere((e) => e.value == maximo).key;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hora pico: ${_horaLarga(pico)} a ${_horaLarga((pico + 1) % 24)} · ${_formato(maximo, m)}',
          style: t.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: c.alerta,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 200,
          child: LayoutBuilder(
            builder: (context, box) {
              final ancho = ((box.maxWidth - 46) / cantidad * 0.6)
                  .clamp(6.0, 22.0)
                  .toDouble();
              return BarChart(
                BarChartData(
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  borderData: FlBorderData(show: false),
                  gridData: _cuadricula(paso, c.borde),
                  titlesData: _titulos(
                    paso: paso,
                    metrica: m,
                    colores: c,
                    abajo: (h) => (h - ini) % cadaN == 0 ? _horaCorta(h) : '',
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
                                ? c.alerta
                                : widget.colorBarra,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                            borderSide: _hora == h
                                ? BorderSide(color: c.tinta, width: 2)
                                : BorderSide.none,
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: maxY,
                              color: c.tinta.withValues(alpha: 0.04),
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

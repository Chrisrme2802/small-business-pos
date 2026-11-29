import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/pedido.dart';
import 'titulo_marcador.dart';

/// Desglose de las ventas de un periodo en **Casa** (precio público) y
/// **Tiendas** (precio tienda), con su proporción, importes, pedidos, piezas
/// y saldo por cobrar.
///
/// Recibe los movimientos **vigentes** (sin cancelados) del periodo que se esté
/// consultando en Resumen. Las devoluciones restan del grupo de su tarifa y los
/// regalos no suman a ninguno de los dos grupos: se resumen en una línea aparte.
class DesgloseVentasPorTarifa extends StatelessWidget {
  /// Movimientos vigentes (no cancelados) del periodo consultado.
  final List<Pedido> movimientos;

  /// Crea una instancia de [DesgloseVentasPorTarifa].
  const DesgloseVentasPorTarifa({super.key, required this.movimientos});

  static const Color _colorCasa = colorMarcador;
  static const Color _colorTiendas = Color(0xFF2B2B2B);
  static const Color _colorRegalo = Color(0xFF5E35B1);

  /// `true` si el movimiento es un regalo (precios en cero y no devolución).
  static bool _esRegalo(Pedido x) => x.esGratis && !x.esDevolucion;

  @override
  Widget build(BuildContext context) {
    final casa = _Totales.de(
      movimientos.where((x) => x.tarifa == TipoTarifa.publico && !_esRegalo(x)),
    );
    final tiendas = _Totales.de(
      movimientos.where((x) => x.tarifa == TipoTarifa.tienda && !_esRegalo(x)),
    );
    final regalos = movimientos.where(_esRegalo).toList();
    final piezasRegalo = regalos.fold<int>(0, (s, x) => s + x.totalPiezas);

    final base = math.max(0.0, casa.total) + math.max(0.0, tiendas.total);
    final pctCasa = base > 0 ? math.max(0.0, casa.total) / base : 0.0;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colors.black26),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Casa y tiendas',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            _BarraProporcion(porcentajeCasa: pctCasa, hayDatos: base > 0),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _Columna(
                    titulo: 'Casa',
                    subtitulo: 'Precio público',
                    color: _colorCasa,
                    porcentaje: base > 0 ? pctCasa : null,
                    datos: casa,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Columna(
                    titulo: 'Tiendas',
                    subtitulo: 'Precio tienda',
                    color: _colorTiendas,
                    porcentaje: base > 0 ? 1 - pctCasa : null,
                    datos: tiendas,
                  ),
                ),
              ],
            ),
            if (regalos.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.card_giftcard,
                    size: 15,
                    color: _colorRegalo,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Regalos: ${regalos.length} pedido(s) · $piezasRegalo pzas',
                    style: const TextStyle(fontSize: 12, color: _colorRegalo),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Acumulados de un grupo de movimientos.
class _Totales {
  /// Importe neto (las devoluciones restan).
  final double total;

  /// Parte del importe que aún no está cobrada.
  final double porCobrar;

  /// Número de pedidos (sin contar devoluciones).
  final int pedidos;

  /// Piezas netas (las devueltas restan).
  final int piezas;

  const _Totales({
    required this.total,
    required this.porCobrar,
    required this.pedidos,
    required this.piezas,
  });

  /// Calcula los acumulados de [movimientos] con la misma lógica que las
  /// tarjetas de Resumen: `porCobrar = total - lo ya cobrado`, sin bajar de 0.
  factory _Totales.de(Iterable<Pedido> movimientos) {
    var total = 0.0;
    var cobrado = 0.0;
    var pedidos = 0;
    var piezas = 0;
    for (final m in movimientos) {
      total += m.totalPesos;
      if (m.pagado) cobrado += m.totalPesos;
      if (m.esDevolucion) {
        piezas -= m.totalPiezas;
      } else {
        pedidos++;
        piezas += m.totalPiezas;
      }
    }
    return _Totales(
      total: total,
      porCobrar: math.max(0.0, total - cobrado),
      pedidos: pedidos,
      piezas: piezas,
    );
  }
}

/// Barra horizontal que muestra qué parte de la venta es de Casa y cuál de Tiendas.
class _BarraProporcion extends StatelessWidget {
  final double porcentajeCasa;
  final bool hayDatos;

  const _BarraProporcion({
    required this.porcentajeCasa,
    required this.hayDatos,
  });

  @override
  Widget build(BuildContext context) {
    final flexCasa = (porcentajeCasa * 1000).round();
    final flexTiendas = 1000 - flexCasa;

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 10,
        child: !hayDatos
            ? const ColoredBox(color: Colors.black12)
            : Row(
                children: [
                  if (flexCasa > 0)
                    Expanded(
                      flex: flexCasa,
                      child: const ColoredBox(
                        color: DesgloseVentasPorTarifa._colorCasa,
                      ),
                    ),
                  if (flexTiendas > 0)
                    Expanded(
                      flex: flexTiendas,
                      child: const ColoredBox(
                        color: DesgloseVentasPorTarifa._colorTiendas,
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Columna con los números de un grupo (Casa o Tiendas).
class _Columna extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final Color color;
  final double? porcentaje;
  final _Totales datos;

  const _Columna({
    required this.titulo,
    required this.subtitulo,
    required this.color,
    required this.porcentaje,
    required this.datos,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (porcentaje != null) ...[
              const SizedBox(width: 6),
              Text('${(porcentaje! * 100).round()}%', style: t.bodySmall),
            ],
          ],
        ),
        Text(subtitulo, style: t.bodySmall),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            moneda.format(datos.total),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
        ),
        Text(
          '${datos.pedidos} pedido(s) · ${datos.piezas} pzas',
          style: t.bodySmall,
        ),
        if (datos.porCobrar > 0)
          Text(
            'Por cobrar ${moneda.format(datos.porCobrar)}',
            style: TextStyle(fontSize: 12, color: Colors.orange.shade800),
          ),
      ],
    );
  }
}

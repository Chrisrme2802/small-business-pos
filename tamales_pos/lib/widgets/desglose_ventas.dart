import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/pedido.dart';
import 'titulo_marcador.dart';

/// Desglose interactivo de las ventas de un periodo por **tarifa**.
///
/// Muestra una fila de tres cajas: **Público** y **Tienda** con ancho
/// proporcional a su porcentaje de la venta, y una caja pequeña de **regalos**.
/// Al tocar una caja se abre debajo su desglose (importe, pedidos, piezas y
/// saldo por cobrar; en regalos, el detalle por motivo). Tocarla de nuevo la
/// cierra.
///
/// Recibe los movimientos **vigentes** (sin cancelados) del periodo consultado
/// en Resumen. Las devoluciones restan del grupo de su tarifa y los regalos no
/// suman a ninguno de los dos grupos de dinero.
class DesgloseVentasPorTarifa extends StatefulWidget {
  /// Movimientos vigentes (no cancelados) del periodo consultado.
  final List<Pedido> movimientos;

  /// Crea una instancia de [DesgloseVentasPorTarifa].
  const DesgloseVentasPorTarifa({super.key, required this.movimientos});

  @override
  State<DesgloseVentasPorTarifa> createState() =>
      _DesgloseVentasPorTarifaState();
}

/// Cajas seleccionables del desglose.
enum _Grupo { publico, tienda, regalos }

class _DesgloseVentasPorTarifaState extends State<DesgloseVentasPorTarifa> {
  static const Color _colorPublico = colorMarcador;
  static const Color _colorTienda = Color(0xFF2B2B2B);
  static const Color _colorRegalo = Color(0xFF5E35B1);

  /// Caja abierta actualmente (`null` = ninguna).
  _Grupo? _seleccion;

  /// `true` si el movimiento es un regalo (precios en cero y no devolución).
  static bool _esRegalo(Pedido x) => x.esGratis && !x.esDevolucion;

  void _alternar(_Grupo g) =>
      setState(() => _seleccion = _seleccion == g ? null : g);

  @override
  Widget build(BuildContext context) {
    final publico = _Totales.de(
      widget.movimientos.where(
        (x) => x.tarifa == TipoTarifa.publico && !_esRegalo(x),
      ),
    );
    final tienda = _Totales.de(
      widget.movimientos.where(
        (x) => x.tarifa == TipoTarifa.tienda && !_esRegalo(x),
      ),
    );
    final regalos = widget.movimientos.where(_esRegalo).toList();

    final base = math.max(0.0, publico.total) + math.max(0.0, tienda.total);
    final pctPublico = base > 0 ? math.max(0.0, publico.total) / base : null;
    final pctTienda = base > 0 ? math.max(0.0, tienda.total) / base : null;

    // Ancho proporcional; un mínimo evita que una caja chica quede intocable.
    int flex(double? pct) =>
        pct == null ? 50 : math.max(14, (pct * 100).round());

    final t = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Por tarifa', style: t.titleSmall),
        Text('Toca una caja para ver su desglose.', style: t.bodySmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: flex(pctPublico),
              child: _Caja(
                titulo: 'Público',
                porcentaje: pctPublico,
                color: _colorPublico,
                oscuro: false,
                seleccionada: _seleccion == _Grupo.publico,
                onTap: () => _alternar(_Grupo.publico),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: flex(pctTienda),
              child: _Caja(
                titulo: 'Tienda',
                porcentaje: pctTienda,
                color: _colorTienda,
                oscuro: true,
                seleccionada: _seleccion == _Grupo.tienda,
                onTap: () => _alternar(_Grupo.tienda),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 56,
              child: _CajaRegalos(
                cantidad: regalos.length,
                color: _colorRegalo,
                seleccionada: _seleccion == _Grupo.regalos,
                onTap: () => _alternar(_Grupo.regalos),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: switch (_seleccion) {
            null => const SizedBox(width: double.infinity),
            _Grupo.publico => _DetalleTarifa(
              titulo: 'Público · precio público',
              datos: publico,
              color: _colorPublico,
            ),
            _Grupo.tienda => _DetalleTarifa(
              titulo: 'Tienda · precio tienda',
              datos: tienda,
              color: _colorTienda,
            ),
            _Grupo.regalos => _DetalleRegalos(
              regalos: regalos,
              color: _colorRegalo,
            ),
          },
        ),
      ],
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

/// Caja de Público o Tienda con su porcentaje.
class _Caja extends StatelessWidget {
  final String titulo;
  final double? porcentaje;
  final Color color;
  final bool oscuro;
  final bool seleccionada;
  final VoidCallback onTap;

  const _Caja({
    required this.titulo,
    required this.porcentaje,
    required this.color,
    required this.oscuro,
    required this.seleccionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final relleno = seleccionada ? color : color.withAlpha(oscuro ? 28 : 70);
    final texto = seleccionada && oscuro ? Colors.white : Colors.black87;
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: color, width: seleccionada ? 2 : 1),
    );

    return Material(
      color: relleno,
      shape: forma,
      child: InkWell(
        customBorder: forma,
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: texto,
                      ),
                    ),
                    Text(
                      porcentaje == null
                          ? '—'
                          : '${(porcentaje! * 100).round()}%',
                      style: TextStyle(fontSize: 12, color: texto),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Caja pequeña de regalos: solo ícono y conteo.
class _CajaRegalos extends StatelessWidget {
  final int cantidad;
  final Color color;
  final bool seleccionada;
  final VoidCallback onTap;

  const _CajaRegalos({
    required this.cantidad,
    required this.color,
    required this.seleccionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: color, width: seleccionada ? 2 : 1),
    );
    final fg = seleccionada ? Colors.white : color;

    return Material(
      color: seleccionada ? color : color.withAlpha(22),
      shape: forma,
      child: InkWell(
        customBorder: forma,
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.card_giftcard, size: 20, color: fg),
              Text('$cantidad', style: TextStyle(fontSize: 12, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Desglose de Público o Tienda: importe, pedidos, piezas y por cobrar.
class _DetalleTarifa extends StatelessWidget {
  final String titulo;
  final _Totales datos;
  final Color color;

  const _DetalleTarifa({
    required this.titulo,
    required this.datos,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: t.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              moneda.format(datos.total),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
            ),
          ),
          const SizedBox(height: 4),
          Text('${datos.pedidos} pedido(s) · ${datos.piezas} pzas'),
          if (datos.porCobrar > 0)
            Text(
              'Por cobrar ${moneda.format(datos.porCobrar)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.orange.shade800,
              ),
            )
          else if (datos.total > 0)
            Text(
              'Todo cobrado',
              style: TextStyle(color: Colors.green.shade700),
            ),
        ],
      ),
    );
  }
}

/// Desglose de regalos: total y detalle por motivo.
class _DetalleRegalos extends StatelessWidget {
  final List<Pedido> regalos;
  final Color color;

  const _DetalleRegalos({required this.regalos, required this.color});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final piezas = regalos.fold<int>(0, (s, x) => s + x.totalPiezas);

    // motivo -> [pedidos, piezas]
    final porMotivo = <String, List<int>>{};
    for (final x in regalos) {
      final motivo = x.motivoRegalo ?? 'Sin motivo';
      final acum = porMotivo.putIfAbsent(motivo, () => [0, 0]);
      acum[0] += 1;
      acum[1] += x.totalPiezas;
    }
    final motivos = porMotivo.entries.toList()
      ..sort((a, b) => b.value[0].compareTo(a.value[0]));

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Regalos', style: t.bodySmall),
          const SizedBox(height: 2),
          Text(
            '${regalos.length} regalo(s) · $piezas pzas',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          if (motivos.isEmpty)
            const Text('Sin regalos en este periodo.')
          else
            for (final m in motivos)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                  children: [
                    Expanded(child: Text(m.key)),
                    Text('${m.value[0]} · ${m.value[1]} pzas'),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

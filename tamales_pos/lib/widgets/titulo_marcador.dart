import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/fogon_colores.dart';

/// Constantes de compatibilidad temporal mientras se terminan de migrar
/// las pantallas.
const colorMarcador = FogonPaleta.acento;
const colorActivo = FogonPaleta.completadoSuave;

final moneda = NumberFormat.currency(locale: 'es_MX', symbol: '\$');

/// Título de sección en negrita (sin resaltador, según el rediseño).
class TituloMarcador extends StatelessWidget {
  final String texto;
  final Widget? trailing;
  const TituloMarcador(this.texto, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          texto,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        if (trailing != null) ...[const Spacer(), trailing!],
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/fogon_colores.dart';

/// Ícono vectorial personalizado de regalo que adapta su color al tema actual.
class IconoRegalo extends StatelessWidget {
  final double size;
  final Color? color;

  const IconoRegalo({super.key, this.size = 20, this.color});

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    return SvgPicture.asset(
      'assets/icons/gift.svg', // ajusta el nombre si tu SVG se llama distinto
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color ?? c.tinta, BlendMode.srcIn),
    );
  }
}

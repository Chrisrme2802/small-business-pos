import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import 'fogon_colores.dart';

/// Centraliza la adaptación de colores de las animaciones Lottie de la marca
/// según el tema claro u oscuro.
abstract final class FogonLottieTema {
  static LottieDelegates fogata(BuildContext context) {
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    if (!esOscuro) return LottieDelegates();

    final c = context.colores;

    return LottieDelegates(
      values: [
        ValueDelegate.color(const [
          'troncos',
          '**',
        ], value: c.tinta.withValues(alpha: 0.55)),
        ValueDelegate.color(const [
          'flama_exterior',
          '**',
        ], value: const Color(0xFFF3E5D0)),
        ValueDelegate.color(const [
          'flama_media',
          '**',
        ], value: const Color(0xFFFAF2E6)),
        ValueDelegate.color(const [
          'flama_nucleo',
          '**',
        ], value: const Color(0xFFFFFFFF)),
      ],
    );
  }
}

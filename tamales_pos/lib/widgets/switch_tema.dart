import 'package:flutter/material.dart';

import '../theme/fogon_colores.dart';

/// Switch deslizable de Sol / Luna para alternar entre modo claro y oscuro.
class SwitchTema extends StatelessWidget {
  final bool esOscuro;
  final ValueChanged<bool> onChanged;

  const SwitchTema({
    super.key,
    required this.esOscuro,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colores;

    return GestureDetector(
      onTap: () => onChanged(!esOscuro),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        width: 76,
        height: 38,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: esOscuro ? c.fondo : c.tinta.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.bordeFuerte),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Iconos de fondo (Sol a la izquierda, Luna a la derecha)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(Icons.wb_sunny_rounded, size: 16, color: c.tintaSuave),
                  Icon(Icons.nightlight_round, size: 15, color: c.tintaSuave),
                ],
              ),
            ),
            // Círculo deslizable activo
            AnimatedAlign(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              alignment: esOscuro
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: esOscuro ? c.completado : c.acento,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Icon(
                  esOscuro ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                  size: 16,
                  color: esOscuro ? c.sobreFuerte : c.sobreAcento,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lottie/lottie.dart';

import '../theme/fogon_colores.dart';
import '../theme/fogon_lottie_tema.dart';
import '../services/feedback_service.dart';

/// Pantalla de carga inicial con anillo circular de progreso y animación
/// Lottie de la fogata (loop `idle` mientras carga y `complete` al terminar).
class PantallaCarga extends StatefulWidget {
  final bool datosListos;
  final bool modoDev;
  final VoidCallback onTerminado;

  const PantallaCarga({
    super.key,
    required this.datosListos,
    required this.modoDev,
    required this.onTerminado,
  });

  @override
  State<PantallaCarga> createState() => _PantallaCargaState();
}

class _PantallaCargaState extends State<PantallaCarga>
    with TickerProviderStateMixin {
  /// Fracción exacta donde termina el loop `idle` (frame 84 de 114).
  static const double _limiteIdle = 84.0 / 114.0;

  late final AnimationController _progresoCtrl;
  late final AnimationController _lottieCtrl;
  late final AnimationController _haloCtrl;

  bool _popDisparado = false;

  @override
  void initState() {
    super.initState();

    _progresoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..addListener(_revisarAvance);

    // Duración total de fogon_fogata.json: 114 frames @ 60fps = 1900 ms.
    _lottieCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );

    _haloCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _iniciarCarga();
  }

  void _iniciarCarga() {
    _popDisparado = false;
    _haloCtrl.reset();

    // Arranca el bucle continuo de la llama (frames 0 -> 84).
    _lottieCtrl.repeat(min: 0.0, max: _limiteIdle);
    FeedbackService.iniciarCrepitarFogata();

    if (widget.datosListos) {
      _progresoCtrl.forward(from: 0.0);
    } else {
      _progresoCtrl.animateTo(
        0.82,
        duration: const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didUpdateWidget(covariant PantallaCarga oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.datosListos && widget.datosListos && !_popDisparado) {
      _progresoCtrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _revisarAvance() async {
    if (_progresoCtrl.value >= 1.0 && widget.datosListos && !_popDisparado) {
      _popDisparado = true;

      // Dispara el halo y el segmento `complete` (frames 84 -> 114).
      _haloCtrl.forward(from: 0.0);
      FeedbackService.popCarga();
      await _lottieCtrl.animateTo(
        1.0,
        duration: const Duration(milliseconds: 900),
        curve: Curves.linear,
      );

      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (mounted && !widget.modoDev) {
        widget.onTerminado();
      }
    }
  }

  @override
  void dispose() {
    FeedbackService.detenerCrepitarFogata();
    _progresoCtrl.dispose();
    _lottieCtrl.dispose();
    _haloCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colores;
    final esOscuro = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: c.fondo,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 172,
              height: 172,
              child: AnimatedBuilder(
                animation: Listenable.merge([_progresoCtrl, _haloCtrl]),
                builder: (context, child) {
                  final opacidadHalo =
                      (1.0 - _haloCtrl.value).clamp(0.0, 1.0) * 0.28;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      if (_haloCtrl.value > 0)
                        Transform.scale(
                          scale: 0.95 + (_haloCtrl.value * 0.28),
                          child: Container(
                            width: 152,
                            height: 152,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: c.acento.withValues(alpha: opacidadHalo),
                            ),
                          ),
                        ),
                      CustomPaint(
                        size: const Size(162, 162),
                        painter: _AnilloCargaPainter(
                          progreso: _progresoCtrl.value,
                          colorFondo: c.tinta.withValues(alpha: 0.10),
                          colorProgreso: c.acento,
                        ),
                      ),
                      child!,
                    ],
                  );
                },
                child: Lottie.asset(
                  'assets/animations/fogon_fogata.json',
                  controller: _lottieCtrl,
                  width: 124,
                  height: 124,
                  fit: BoxFit.contain,
                  delegates: FogonLottieTema.fogata(context),
                ),
              ),
            ),
            const SizedBox(height: 18),
            SvgPicture.asset(
              esOscuro
                  ? 'assets/brand/fogon_wordmark_crema.svg'
                  : 'assets/brand/fogon_wordmark.svg',
              height: 44,
            ),
            const SizedBox(height: 12),
            AnimatedBuilder(
              animation: _progresoCtrl,
              builder: (context, _) {
                final listo = _progresoCtrl.value >= 1.0 && widget.datosListos;
                return Text(
                  listo ? '¡Listo!' : 'Preparando el fogón...',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: listo ? c.acento : c.tintaSuave,
                    fontWeight: listo ? FontWeight.w800 : FontWeight.w600,
                  ),
                );
              },
            ),
            if (widget.modoDev) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: _iniciarCarga,
                icon: const Icon(Icons.replay, size: 18),
                label: const Text('Repetir animación'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnilloCargaPainter extends CustomPainter {
  final double progreso;
  final Color colorFondo;
  final Color colorProgreso;

  const _AnilloCargaPainter({
    required this.progreso,
    required this.colorFondo,
    required this.colorProgreso,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const grosor = 6.5;
    final centro = Offset(size.width / 2, size.height / 2);
    final radio = (size.width - grosor) / 2;

    final paintBase = Paint()
      ..color = colorFondo
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor;

    final paintProgreso = Paint()
      ..color = colorProgreso
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(centro, radio, paintBase);

    if (progreso > 0) {
      const inicio = -1.5707963267948966; // -pi / 2
      final barrido = 6.283185307179586 * progreso.clamp(0.0, 1.0); // 2 * pi
      canvas.drawArc(
        Rect.fromCircle(center: centro, radius: radio),
        inicio,
        barrido,
        false,
        paintProgreso,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AnilloCargaPainter oldDelegate) =>
      oldDelegate.progreso != progreso ||
      oldDelegate.colorFondo != colorFondo ||
      oldDelegate.colorProgreso != colorProgreso;
}

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'preferencias_app.dart';

/// Centraliza los efectos de sonido personalizados (con volumen ajustable)
/// y la respuesta háptica del dispositivo.
abstract final class FeedbackService {
  static final AudioPlayer _loopPlayer = AudioPlayer();
  static final AudioPlayer _sfxPlayer = AudioPlayer();

  /// Volumen maestro de efectos (`0.0` = silenciado, `1.0` = máximo).
  static final ValueNotifier<double> volumen = ValueNotifier(0.85);

  /// Carga el volumen guardado al arrancar la app.
  static Future<void> inicializar() async {
    volumen.value = await PreferenciasApp.cargarVolumen();
  }

  /// Actualiza el volumen maestro, ajusta el loop activo y lo guarda localmente.
  static Future<void> cambiarVolumen(double nuevo) async {
    final v = nuevo.clamp(0.0, 1.0);
    volumen.value = v;
    if (v <= 0.0) {
      await _loopPlayer.setVolume(0.0);
    } else {
      await _loopPlayer.setVolume(v * 0.55);
    }
    await PreferenciasApp.guardarVolumen(v);
  }

  /// Toque ligero para steppers (+ / -), filtros y pestañas.
  static Future<void> toque() async {
    await HapticFeedback.lightImpact();
  }

  /// Inicia el crepitar continuo de la fogata en PantallaCarga.
  static Future<void> iniciarCrepitarFogata() async {
    await _loopPlayer.stop();
    if (volumen.value <= 0.0) return;
    await _loopPlayer.setReleaseMode(ReleaseMode.loop);
    await _loopPlayer.setVolume(volumen.value * 0.55);
    await _loopPlayer.play(AssetSource('sounds/fogon_idle_loop.wav'));
  }

  /// Detiene el crepitar de la fogata.
  static Future<void> detenerCrepitarFogata() async {
    await _loopPlayer.stop();
  }

  /// Remate sonoro cuando la carga llega al 100% y hace "pop".
  static Future<void> popCarga() async {
    await _loopPlayer.stop();
    await HapticFeedback.mediumImpact();
    await _reproducirSfx('sounds/fogon_complete_pop.wav');
  }

  /// Confirmación de pedido registrado, pedido pagado/entregado o deuda liquidada.
  static Future<void> exito() async {
    await HapticFeedback.mediumImpact();
    await _reproducirSfx('sounds/pedido_ok.wav');
  }

  /// Aviso destacado para cierre de semana u olla lista.
  static Future<void> logro() async {
    await HapticFeedback.mediumImpact();
    await _reproducirSfx('sounds/olla_lista.wav');
  }

  /// Alerta de validación, stock insuficiente o cancelación.
  static Future<void> error() async {
    await HapticFeedback.heavyImpact();
    await _reproducirSfx('sounds/error.wav');
  }

  static Future<void> _reproducirSfx(String asset) async {
    if (volumen.value <= 0.0) return;
    await _sfxPlayer.stop();
    await _sfxPlayer.setReleaseMode(ReleaseMode.release);
    await _sfxPlayer.setVolume(volumen.value);
    await _sfxPlayer.play(AssetSource(asset));
  }
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class PreferenciasApp {
  static const _claveTema = 'fogon_theme_mode';
  static const _claveVolumen = 'fogon_sfx_volume';

  static Future<ThemeMode> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final valor = prefs.getString(_claveTema);
    return switch (valor) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.light,
    };
  }

  static Future<void> guardar(ThemeMode modo) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveTema, modo.name);
  }

  static Future<double> cargarVolumen() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getDouble(_claveVolumen) ?? 0.85).clamp(0.0, 1.0);
  }

  static Future<void> guardarVolumen(double volumen) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_claveVolumen, volumen.clamp(0.0, 1.0));
  }
}

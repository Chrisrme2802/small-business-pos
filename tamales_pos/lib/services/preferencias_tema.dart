import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class PreferenciasTema {
  static const _clave = 'fogon_theme_mode';

  static Future<ThemeMode> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final valor = prefs.getString(_clave);
    return switch (valor) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };
  }

  static Future<void> guardar(ThemeMode modo) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, modo.name); // 'light', 'dark' o 'system'
  }
}

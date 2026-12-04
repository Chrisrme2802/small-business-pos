import 'package:flutter/material.dart';

import 'fogon_colores.dart';

/// Temas de **Fogón**: define cómo se ven por defecto botones, chips,
/// tarjetas, diálogos y la barra de navegación.
///
/// Con esto cada pantalla deja de decidir sus colores y solo usa los widgets
/// de Material; el aspecto cambia desde aquí.
class FogonTema {
  FogonTema._();

  /// Tema del modo claro.
  static ThemeData claro() => _construir(Brightness.light, FogonColores.claro);

  /// Tema del modo oscuro.
  static ThemeData oscuro() => _construir(Brightness.dark, FogonColores.oscuro);

  static ThemeData _construir(Brightness brillo, FogonColores c) {
    final esquema = ColorScheme(
      brightness: brillo,
      primary: c.acento,
      onPrimary: c.sobreAcento,
      secondary: c.completado,
      onSecondary: c.sobreFuerte,
      tertiary: c.alerta,
      onTertiary: c.sobreFuerte,
      error: c.alerta,
      onError: c.sobreFuerte,
      surface: c.tarjeta,
      onSurface: c.tinta,
      outline: c.bordeFuerte,
      outlineVariant: c.borde,
    );

    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    // Estilo de un estado seleccionado: fondo de tinta con texto del fondo.
    Color? seleccionado(Set<WidgetState> s, Color si, Color no) =>
        s.contains(WidgetState.selected) ? si : no;

    return ThemeData(
      useMaterial3: true,
      brightness: brillo,
      colorScheme: esquema,
      scaffoldBackgroundColor: c.fondo,
      canvasColor: c.fondo,
      extensions: <ThemeExtension<dynamic>>[c],

      appBarTheme: AppBarTheme(
        backgroundColor: c.fondo,
        foregroundColor: c.tinta,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),

      cardTheme: CardThemeData(
        color: c.tarjeta,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.borde),
        ),
      ),

      dividerTheme: DividerThemeData(color: c.borde, thickness: 1),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.acento,
          foregroundColor: c.sobreAcento,
          minimumSize: const Size(0, 48),
          shape: forma,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.tinta,
          side: BorderSide(color: c.bordeFuerte),
          shape: forma,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.tinta,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => seleccionado(s, c.tinta, Colors.transparent),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => seleccionado(s, c.fondo, c.tinta),
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (s) => seleccionado(s, c.fondo, c.tinta),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: c.bordeFuerte)),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: c.tinta,
        checkmarkColor: c.fondo,
        side: BorderSide(color: c.bordeFuerte),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: WidgetStateTextStyle.resolveWith(
          (s) => TextStyle(
            fontWeight: FontWeight.w700,
            color: s.contains(WidgetState.selected) ? c.fondo : c.tinta,
          ),
        ),
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.fondo,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.completado,
        elevation: 0,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? c.sobreFuerte : c.tinta,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            color: c.tinta,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w600,
          ),
        ),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: c.tarjeta,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.borde),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.tarjeta,
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.tarjeta,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.tinta,
        contentTextStyle: TextStyle(color: c.fondo),
        behavior: SnackBarBehavior.floating,
        shape: forma,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.acento),
      expansionTileTheme: ExpansionTileThemeData(
        iconColor: c.tinta,
        collapsedIconColor: c.tinta,
        textColor: c.tinta,
        collapsedTextColor: c.tinta,
      ),
    );
  }
}

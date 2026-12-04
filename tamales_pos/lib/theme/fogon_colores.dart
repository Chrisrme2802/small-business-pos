import 'package:flutter/material.dart';

/// Valores base de la identidad visual de **Fogón**.
///
/// Es el único lugar donde viven los códigos de color. El resto de la app no
/// debe escribir `Color(0x...)` ni `Colors.algo`: debe pedirlos al tema con
/// `context.colores` (ver [FogonColores]).
///
/// Los valores se tomaron muestreando la paleta del boceto y el logo.
class FogonPaleta {
  FogonPaleta._();

  // --- Modo claro ---------------------------------------------------------

  /// Fondo general de las pantallas (modo claro).
  static const Color fondoClaro = Color(0xFFE9E6E1);

  /// Fondo de tarjetas, diálogos y hojas (modo claro).
  static const Color tarjetaClara = Color(0xFFDED8CE);

  /// Texto y bordes (modo claro).
  static const Color tintaClara = Color(0xFF322F2E);

  // --- Modo oscuro --------------------------------------------------------

  /// Fondo general de las pantallas (modo oscuro).
  static const Color fondoOscuro = Color(0xFF262423);

  /// Fondo de tarjetas, diálogos y hojas (modo oscuro).
  static const Color tarjetaOscura = Color(0xFF33302E);

  /// Texto y bordes (modo oscuro).
  static const Color tintaOscura = Color(0xFFE5E1DC);

  // --- Colores con significado (cada uno con su variante oscura) ----------

  /// Alerta: atrasado, por cobrar, cancelado, errores (terracota).
  static const Color alerta = Color(0xFFB24F36);
  static const Color alertaOscura = Color(0xFFBE644C);

  /// Acento: lo principal y lo seleccionado (ámbar).
  static const Color acento = Color(0xFFDB9233);
  static const Color acentoOscuro = Color(0xFFC88A3B);

  /// Completado: entregado, pagado, en caja, olla lista (verde).
  static const Color completado = Color(0xFF446F53);
  static const Color completadoOscuro = Color(0xFF4B7359);

  /// Verde muy suave para fondos. Solo se usa mientras se migran las
  /// pantallas viejas; el tema lo calcula solo ([FogonColores.completadoSuave]).
  static const Color completadoSuave = Color(0xFFB8C2B6);
}

/// Colores de Fogón organizados por **significado**, no por tono.
///
/// Se obtiene con `context.colores`. Cambia sola entre modo claro y oscuro.
@immutable
class FogonColores extends ThemeExtension<FogonColores> {
  /// Crea una paleta completa.
  const FogonColores({
    required this.fondo,
    required this.tarjeta,
    required this.tinta,
    required this.alerta,
    required this.acento,
    required this.completado,
  });

  /// Fondo general de la pantalla.
  final Color fondo;

  /// Fondo de tarjetas, diálogos y hojas.
  final Color tarjeta;

  /// Color de texto, íconos y bordes.
  final Color tinta;

  /// Terracota: atrasado, por cobrar, cancelado, errores.
  final Color alerta;

  /// Ámbar: acción principal y elemento resaltado.
  final Color acento;

  /// Verde: entregado, pagado, en caja, olla lista.
  final Color completado;

  /// Texto que va **encima** de un fondo de [acento] (siempre oscuro).
  Color get sobreAcento => FogonPaleta.tintaClara;

  /// Texto que va encima de [alerta] o [completado] (crema cálido en ambos modos).
  Color get sobreFuerte => FogonPaleta.tintaOscura;

  /// Texto secundario (subtítulos, ayudas).
  Color get tintaSuave => tinta.withValues(alpha: 0.64);

  /// Borde discreto de tarjetas y separadores.
  Color get borde => tinta.withValues(alpha: 0.25);

  /// Borde de campos, botones y chips.
  Color get bordeFuerte => tinta.withValues(alpha: 0.62);

  /// Fondos suaves de cada significado, para etiquetas y resaltados.
  Color get alertaSuave => _suave(alerta);
  Color get acentoSuave => _suave(acento);
  Color get completadoSuave => _suave(completado);

  Color _suave(Color c) => Color.alphaBlend(c.withValues(alpha: 0.2), tarjeta);

  /// Paleta del modo claro.
  static const FogonColores claro = FogonColores(
    fondo: FogonPaleta.fondoClaro,
    tarjeta: FogonPaleta.tarjetaClara,
    tinta: FogonPaleta.tintaClara,
    alerta: FogonPaleta.alerta,
    acento: FogonPaleta.acento,
    completado: FogonPaleta.completado,
  );

  /// Paleta del modo oscuro (tonos desaturados y cálidos para descansar la vista).
  static const FogonColores oscuro = FogonColores(
    fondo: FogonPaleta.fondoOscuro,
    tarjeta: FogonPaleta.tarjetaOscura,
    tinta: FogonPaleta.tintaOscura,
    alerta: FogonPaleta.alertaOscura,
    acento: FogonPaleta.acentoOscuro,
    completado: FogonPaleta.completadoOscuro,
  );

  @override
  FogonColores copyWith({
    Color? fondo,
    Color? tarjeta,
    Color? tinta,
    Color? alerta,
    Color? acento,
    Color? completado,
  }) {
    return FogonColores(
      fondo: fondo ?? this.fondo,
      tarjeta: tarjeta ?? this.tarjeta,
      tinta: tinta ?? this.tinta,
      alerta: alerta ?? this.alerta,
      acento: acento ?? this.acento,
      completado: completado ?? this.completado,
    );
  }

  @override
  FogonColores lerp(ThemeExtension<FogonColores>? other, double t) {
    if (other is! FogonColores) return this;
    return FogonColores(
      fondo: Color.lerp(fondo, other.fondo, t)!,
      tarjeta: Color.lerp(tarjeta, other.tarjeta, t)!,
      tinta: Color.lerp(tinta, other.tinta, t)!,
      alerta: Color.lerp(alerta, other.alerta, t)!,
      acento: Color.lerp(acento, other.acento, t)!,
      completado: Color.lerp(completado, other.completado, t)!,
    );
  }
}

/// Acceso corto a la paleta: `context.colores.alerta`.
extension FogonContexto on BuildContext {
  /// Colores de Fogón del tema actual (claro si no hay tema de Fogón).
  FogonColores get colores =>
      Theme.of(this).extension<FogonColores>() ?? FogonColores.claro;
}

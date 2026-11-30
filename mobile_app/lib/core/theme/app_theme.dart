import 'package:flutter/material.dart';

/// Tema visual accesible: alto contraste, textos grandes, botones amplios
/// (mínimo 48 dp, recomendación de Material Design para objetivos táctiles).
class AppTheme {
  static const Color brand = Color(0xFF0B6E99); // azul confianza
  static const Color emergency = Color(0xFFC62828); // rojo SOS
  static const Color ok = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFEF6C00);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: brand);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      visualDensity: VisualDensity.standard,
      cardTheme: const CardThemeData(
        margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
    );
  }
}

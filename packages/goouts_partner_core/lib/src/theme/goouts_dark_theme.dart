import 'package:flutter/material.dart';

/// The one definition of the GoOuts dark theme, shared by Terminal and
/// Partner. Named for what it IS rather than who uses it, so it does not
/// need renaming again if a third app adopts it.
///
/// Extracted from merchant_terminal main.dart on 1 August 2026 so that the
/// Terminal and Business apps cannot drift apart visually.
///
/// Dark is deliberate. The Terminal sits on a counter in a hot kitchen and has
/// to be readable from across the room. Business shares it for consistency.
class GoOutsDarkColors {
  GoOutsDarkColors._();

  static const brand     = Color(0xFF0392CA);
  static const navy      = Color(0xFF0D1B3E);   // scaffold
  static const surface   = Color(0xFF1E293B);   // cards, inputs
  static const railDark  = Color(0xFF081425);   // navigation rail
  static const success   = Color(0xFF10B981);
  static const warning   = Color(0xFFF59E0B);
  static const purple    = Color(0xFF7C3AED);   // social boost
  static const green     = Color(0xFF16A34A);
  static const danger    = Color(0xFFEF4444);
}

ThemeData gooutsDarkTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    primaryColor: GoOutsDarkColors.brand,
    scaffoldBackgroundColor: GoOutsDarkColors.navy,
    colorScheme: const ColorScheme.dark(
      primary: GoOutsDarkColors.brand,
      secondary: GoOutsDarkColors.success,
      surface: GoOutsDarkColors.surface,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: GoOutsDarkColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: GoOutsDarkColors.brand, width: 2),
      ),
    ),
  );
}

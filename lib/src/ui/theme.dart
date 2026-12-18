import 'package:material_ui/material_ui.dart';

/// Design system theme definitions for NetInspector.
class InspectorTheme {
  /// Dark Material 3 theme.
  static ThemeData get darkTheme {
    return ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: const Color(0xFF121212),
      cardColor: const Color(0xFF1E1E1E),
      colorScheme: const ColorScheme.dark(
        primary: Colors.blueAccent,
        secondary: Colors.tealAccent,
        surface: Color(0xFF1E1E1E),
      ),
    );
  }

  /// Light Material 3 theme.
  static ThemeData get lightTheme {
    return ThemeData.light(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: const Color(0xFFF8F9FA),
      cardColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Colors.blue,
        secondary: Colors.teal,
        surface: Colors.white,
      ),
    );
  }
}

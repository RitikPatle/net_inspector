// The legacy `flutter/material.dart` Theme is a different class, so its colours
// are read dynamically (inside try/catch).
// ignore_for_file: avoid_dynamic_calls

import 'package:material_ui/material_ui.dart';

/// Finds the theme the host app is using, so the inspector can match it.
///
/// It looks for the first `Theme` widget under the app's root (the one a
/// `MaterialApp` creates, already resolved to light or dark). It understands
/// both `package:material_ui` and the older `package:flutter/material.dart`,
/// whose `Theme` classes are different types. It never throws: if nothing
/// usable is found it returns null and the inspector uses its own theme.
class AppThemeResolver {
  const AppThemeResolver._();

  /// The app's theme, or null if the app has none or it can't be read.
  static ThemeData? resolve(Element? appRoot) {
    if (appRoot == null) return null;
    try {
      ThemeData? found;
      void visit(Element element) {
        if (found != null) return;
        final widget = element.widget;
        if (widget is Theme) {
          found = widget.data;
          return;
        }
        if (widget.runtimeType.toString() == 'Theme') {
          found = _fromLegacyTheme(widget);
          if (found != null) return;
        }
        element.visitChildren(visit);
      }

      appRoot.visitChildren(visit);
      return found;
    } catch (_) {
      return null;
    }
  }

  /// Builds a theme from a `Theme` of the older `flutter/material.dart`
  /// library, reading only the colours and font (all plain `dart:ui` types).
  static ThemeData? _fromLegacyTheme(Widget legacyTheme) {
    try {
      final dynamic data = (legacyTheme as dynamic).data;
      final dynamic scheme = data.colorScheme;
      final colors = ColorScheme(
        brightness: scheme.brightness as Brightness,
        primary: scheme.primary as Color,
        onPrimary: scheme.onPrimary as Color,
        secondary: scheme.secondary as Color,
        onSecondary: scheme.onSecondary as Color,
        error: scheme.error as Color,
        onError: scheme.onError as Color,
        surface: scheme.surface as Color,
        onSurface: scheme.onSurface as Color,
      );
      String? fontFamily;
      try {
        fontFamily = data.textTheme.bodyMedium.fontFamily as String?;
      } catch (_) {}
      return ThemeData(
        colorScheme: colors,
        useMaterial3: true,
        fontFamily: fontFamily,
        scaffoldBackgroundColor: data.scaffoldBackgroundColor as Color,
      );
    } catch (_) {
      return null;
    }
  }
}

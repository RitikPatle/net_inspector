// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart' as legacy;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:net_inspector/net_inspector.dart';

Color _inspectorPrimary(WidgetTester tester) =>
    Theme.of(tester.element(find.text('Network Calls'))).colorScheme.primary;

void main() {
  const appRed = Color(0xFFD32F2F);

  testWidgets('inspector uses the app\'s colours', (tester) async {
    final inspector = NetInspector();
    await tester.pumpWidget(
      inspector.wrap(
        MaterialApp(
          theme: ThemeData(
            colorScheme: const ColorScheme.light(primary: appRed),
          ),
          home: const Scaffold(body: Text('app')),
        ),
      ),
    );
    inspector.open();
    await tester.pumpAndSettle();
    expect(_inspectorPrimary(tester), appRed);
  });

  testWidgets('inspector follows the app\'s dark mode, not the phone\'s', (
    tester,
  ) async {
    final inspector = NetInspector();
    await tester.pumpWidget(
      inspector.wrap(
        MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: ThemeData(
            colorScheme: const ColorScheme.dark(primary: appRed),
          ),
          home: const Scaffold(body: Text('app')),
        ),
      ),
    );
    inspector.open();
    await tester.pumpAndSettle();
    final theme = Theme.of(tester.element(find.text('Network Calls')));
    expect(theme.brightness, Brightness.dark);
    expect(theme.colorScheme.primary, appRed);
  });

  testWidgets('followAppTheme: false keeps the inspector\'s own theme', (
    tester,
  ) async {
    final inspector = NetInspector(
      config: const InspectorConfig(followAppTheme: false),
    );
    await tester.pumpWidget(
      inspector.wrap(
        MaterialApp(
          theme: ThemeData(
            colorScheme: const ColorScheme.light(primary: appRed),
          ),
          home: const Scaffold(body: Text('app')),
        ),
      ),
    );
    inspector.open();
    await tester.pumpAndSettle();
    expect(
      _inspectorPrimary(tester),
      InspectorTheme.lightTheme.colorScheme.primary,
    );
  });

  testWidgets('an app without a theme gets the inspector\'s own theme', (
    tester,
  ) async {
    final inspector = NetInspector();
    await tester.pumpWidget(
      inspector.wrap(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Text('plain app'),
        ),
      ),
    );
    inspector.open();
    await tester.pumpAndSettle();
    expect(find.text('Network Calls'), findsOneWidget);
    expect(
      _inspectorPrimary(tester),
      InspectorTheme.lightTheme.colorScheme.primary,
    );
  });

  testWidgets('works with an app that uses the older flutter/material.dart', (
    tester,
  ) async {
    final inspector = NetInspector();
    await tester.pumpWidget(
      inspector.wrap(
        legacy.MaterialApp(
          theme: legacy.ThemeData(
            colorScheme: const legacy.ColorScheme.light(primary: appRed),
          ),
          home: const legacy.Scaffold(body: Text('app')),
        ),
      ),
    );
    inspector.open();
    await tester.pumpAndSettle();
    expect(_inspectorPrimary(tester), appRed);
  });
}

import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  tearDown(() => HttpOverrides.global = null);

  testWidgets('runApp installs capture and shows the app', (tester) async {
    final inspector = await NetInspector.runApp(
      const Directionality(textDirection: TextDirection.ltr, child: Text('hi')),
      config: const InspectorConfig(persistSettings: false),
    );
    await tester.pump();
    expect(find.text('hi'), findsOneWidget);
    expect(HttpOverrides.current, isNotNull);
    expect(inspector.isActive, isTrue);
  });
}

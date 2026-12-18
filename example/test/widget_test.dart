import 'package:flutter_test/flutter_test.dart';
import 'package:net_inspector_example/app.dart';

void main() {
  testWidgets('shows the home screen', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    expect(find.text('net_inspector example'), findsOneWidget);
  });
}

// Dev entrypoint: `flutter run -t dev/main_dev.dart`.
//
// This file is outside lib/, so it may import dev dependencies, and release
// builds (which use lib/main.dart) never include net_inspector.
import 'package:net_inspector/net_inspector.dart';
import 'package:net_inspector_example/bootstrap.dart';

void main() async {
  final inspector = NetInspector(config: const InspectorConfig());
  inspector.captureAllHttp();
  await inspector.initSettings();
  bootstrap(wrap: inspector.wrap);
}

import 'package:material_ui/material_ui.dart';

import 'app.dart';

/// Shared startup code used by both entrypoints.
///
/// [wrap] lets the dev entrypoint (`dev/main_dev.dart`) add debug tooling
/// such as the network inspector, without `lib/` ever importing it.
void bootstrap({Widget Function(Widget app)? wrap}) {
  WidgetsFlutterBinding.ensureInitialized();
  const Widget app = ExampleApp();
  runApp(wrap?.call(app) ?? app);
}

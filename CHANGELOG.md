## 0.1.1

* **Apps with flavors**: New "Option C" setup in the README for apps with `lib/main_development.dart`, `lib/main_staging.dart` and `lib/main_production.dart`: one dev-tools file under `lib/`, used only by the development and staging entry points.
* **Verify**: `dart run net_inspector:verify --allow <file>` skips the listed files (repeatable, also `--allow=<file>`), so apps with flavors can check the rest of `lib/` in CI.
* **Docs**: README now covers replaying a call, mock responses and delays (`MockResponseRule`, `addMockRule`/`removeMockRule`), and lists `followAppTheme` and `mockRules` in the configuration table.

## 0.1.0

* **Core Engine**: Immutable network models (`NetCall`, `NetRequest`, `NetResponse`, `NetError`), ring buffer `CallStore`, recursive JSON key redactor, `BodyCodec` with gzip decompression & body size truncation, and JSON settings persistence (`SettingsStore`).
* **Capture Layer**: Dedicated Dio interceptor (`NetInspectorDioInterceptor`), `package:http` client wrapper (`NetInspectorHttpClient`), and global `dart:io` `HttpClient` interception (`CapturingHttpOverrides`) with deduplication marker header support.
* **UI Inspector**: Material 3 UI (`CallsScreen`, `CallDetailScreen`, `SettingsScreen`) with real-time stream updates, deep search (URL, headers, body text, status, stack trace), status filter categories, collapsible `JsonTreeView`, and `HeadersView`.
* **Triggers**: Shake-to-open gesture detector (small built-in native code for Android and iOS: no permissions, and it switches itself off quietly on devices without a motion sensor), draggable floating bubble widget (`InspectorBubble`) with call count & error badges, and programmatic `open()` / `close()` API.
* **Exporters**: cURL exporter, HAR 1.2 exporter, plain-text summary exporter, and system share sheet integration (uses Flutter's own share, and copies to the clipboard if sharing isn't available or the export is too large; long bodies are shortened first). Export all visible calls from the list screen.
* **Pill**: The floating bubble is now a rounded pill: bug icon, then passed (green, 2xx), unusual (yellow, 1xx/3xx) and failed (red, 4xx/5xx/no response) counts, plus pending calls when there are any.
* **Filters**: Tappable filter chips with counts (All, 2xx, 3xx, 4xx, 5xx, Errors) and method chips replace the two dropdowns; modern rounded search box and call cards.
* **Detail page**: Request and Response each open as one scrolling page: all headers first (with a count and a copy-all button), then the body, with no scrolling inside scrolling.
* **Staging release builds**: `NetInspector(allowInRelease: true)` keeps the inspector working in a release build (default false: release builds stay no-op). For a staging flavor's entry point only; production must not import the package.
* **Theme**: The inspector screens use your app's colours, fonts and light/dark mode (`InspectorConfig(followAppTheme: false)` keeps the inspector's own theme).
* **Never breaks your app**: every piece of inspector code that runs inside your requests is guarded. If it fails, your request and response are unchanged; the error goes to the optional `onInternalError` callback and, in debug builds, the console (never to `FlutterError.onError`).
* **Quick start**: `void main() => NetInspector.runApp(const MyApp());`
* **Dependencies**: Only `material_ui`, `dio` and `http`; no third-party native plugins.
* **Release Safety**: CLI verifier tool (`dart run net_inspector:verify`) for CI pipelines and `kReleaseMode` no-op facade guards.

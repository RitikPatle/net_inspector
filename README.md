# net_inspector

An in-app HTTP network inspector for Flutter apps on **Android** and **iOS**. Captures Dio, `package:http`, and `dart:io` traffic, redacts sensitive secrets, supports shake-to-open and floating bubble triggers, and stays out of release builds by design.

---

## Key Features

- **Easy to start, safe to ship**: Add it to `lib/main.dart` in three lines (quick setup), or use a separate dev entrypoint so release builds contain zero inspector code or plugins (recommended setup). Either way, it switches itself off in release builds.
- **Matches your app**: The inspector screens use your app's colours, fonts and light/dark mode automatically. Turn it off with `InspectorConfig(followAppTheme: false)`.
- **Universal compatibility**: First-class adapters for **Dio** and **`package:http`**, plus a global `HttpOverrides` hook that captures all `dart:io` traffic with zero code changes.
- **Deduplication built-in**: Marker headers ensure traffic passing through adapters and global hooks is captured exactly once.
- **Deep Search & Filters**: Search across URLs, methods, status codes, request/response headers, JSON bodies, and error stack traces. Filter by HTTP method and status class (2xx, 3xx, 4xx, 5xx, errors).
- **Header & Secret Redaction**: Configurable header visibility (`show`, `mask`, `hide`) and recursive JSON body key masking in both UI and exports.
- **Multiple Triggers**: Shake device to open, draggable floating pill showing passed (green), unusual (yellow) and failed (red) counts, or programmatic `open()` / `close()` from code. All toggles persist across restarts.
- **Exporters**: One-tap exports to **cURL commands**, **HAR 1.2 format** (Chrome DevTools / Charles compatible), and **Plain Text summaries** via system share sheet or clipboard.
- **Replay & mock**: Resend any captured call in one tap from its detail screen, and return fake responses or add delays to matching URLs to test error and slow-network states.
- **Release Safety CLI**: Build check (`dart run net_inspector:verify`) for CI pipelines that fails if `lib/` imports `package:net_inspector` (apps with flavors can allow their one dev-tools file with `--allow`).

---

## Compatibility

| Library | How it is captured | Setup |
|---|---|---|
| **Dio** | `inspector.dioInterceptor()` or global hook | `dio.interceptors.add(inspector.dioInterceptor())` |
| **`package:http`** | `inspector.httpClient()` or global hook | `final client = inspector.httpClient();` |
| **`dart:io` `HttpClient`** | `inspector.captureAllHttp()` global hook | `inspector.captureAllHttp();` |
| **Retrofit** | Through Dio adapter | Setup Dio with `inspector.dioInterceptor()` |
| **Chopper** | Through `package:http` wrapper | Pass `inspector.httpClient()` as client |
| **GraphQL / Ferry** | Through `package:http` or Dio adapter | Pass wrapped client/link to GraphQL |
| **`Image.network` & SDKs** | Automatic via `captureAllHttp()` | `inspector.captureAllHttp();` |

---

## Setup: pick a way

| | **Option A: Quick setup** | **Option B: Recommended setup** | **Option C: Apps with flavors** |
|---|---|---|---|
| Best for | Getting started, small apps, learning | Teams, CI, apps you publish often | Apps with `lib/main_development.dart`, `lib/main_staging.dart`, `lib/main_production.dart` |
| Files to change | Only `lib/main.dart` | Add `lib/bootstrap.dart` and `dev/main_dev.dart` | Add one dev-tools file; your startup code and flavor entry points |
| Dependency type | `dependencies` | `dev_dependencies` | `dev_dependencies` |
| In release builds | Turns itself off, but its code and a little native shake-detection code are still bundled in your app | Nothing from the inspector is in your app | Production: nothing. Staging `--release`: works if you opt in (no shake) |
| Before publishing | **Comment out the marked lines** (see the cautions below) | Nothing to do | Nothing to do |
| `dart run net_inspector:verify` | Not used (it would report your `main.dart`) | Use it in CI | Use it in CI with `--allow <dev-tools file>` |

All three give you the same inspector. You can start with A and switch to B later (see "Moving from A to B").

### Option A: Quick setup (only `main.dart`)

Shortest form: after `flutter pub add net_inspector`, change `main` to

```dart
void main() => NetInspector.runApp(const MyApp());
```

It captures all `dart:io` traffic (Dio, `package:http` and others), loads saved settings, adds the overlay, and is plain `runApp` in release builds. The longer steps below show the same thing done by hand.

**1. Add the package**

```bash
flutter pub add net_inspector
```

**2. Change `lib/main.dart`**

```dart
import 'package:flutter/material.dart';

// ⚠️ NET_INSPECTOR: debug tool. Before you publish your app, comment out
// every line marked "NET_INSPECTOR" and use the plain runApp line instead.
import 'package:net_inspector/net_inspector.dart'; // NET_INSPECTOR

void main() {
  final inspector = NetInspector(); // NET_INSPECTOR
  inspector.captureAllHttp(); // NET_INSPECTOR: records every HTTP call
  runApp(inspector.wrap(const MyApp())); // NET_INSPECTOR

  // When publishing, use this line instead of the one above:
  // runApp(const MyApp());
}
```

That's it. Run your app as usual (`flutter run`). Tap the floating bubble or shake the device to open the inspector.

> ### ⚠️ Cautions for the quick setup
>
> 1. **Before publishing to the Play Store / App Store, comment out the lines marked `NET_INSPECTOR`** and switch back to `runApp(const MyApp());`. Then remove `net_inspector` from `pubspec.yaml` (`flutter pub remove net_inspector`). Search your project for `NET_INSPECTOR` to find every line.
> 2. **If you forget, your app is still safe.** In release builds (`flutter build apk`, `flutter build ipa`) every inspector method does nothing, and `wrap()` returns your app unchanged: no bubble, no shake, nothing recorded. But the package code and its small native shake code are still bundled, which makes your app slightly bigger. That's why step 1 is recommended.
> 3. **Profile builds show the inspector.** Only release builds turn it off. `flutter run --profile` still has the bubble.
> 4. **Captured data stays on the device, in memory only.** Passwords, tokens and `Authorization` headers are masked by default. Still, don't hand a debug build to people outside your team.
> 5. **Don't run `dart run net_inspector:verify`** with this setup. It is made for Option B and will report your `main.dart`.

### Option B: Recommended setup (dev entrypoint)

With this layout the inspector never enters your release app at all, and there is nothing to remember before publishing:

```
my_app/
  lib/
    main.dart        ← production entrypoint (never imports net_inspector)
    bootstrap.dart   ← shared startup code used by both entrypoints
  dev/
    main_dev.dart    ← dev entrypoint (outside lib/, imports net_inspector)
```

**1. Add `net_inspector` to `dev_dependencies`**

```bash
flutter pub add dev:net_inspector
```

**2. Create `lib/bootstrap.dart`** (your startup code, shared by both entrypoints)

```dart
// lib/bootstrap.dart
import 'package:flutter/material.dart';

import 'app.dart'; // where MyApp lives

void bootstrap({Widget Function(Widget app)? wrap}) {
  const Widget app = MyApp();
  runApp(wrap == null ? app : wrap(app));
}
```

**3. Make `lib/main.dart` call it** (this is what release builds use)

```dart
// lib/main.dart
import 'bootstrap.dart';

void main() => bootstrap();
```

**4. Create `dev/main_dev.dart`** (outside `lib/`, so release builds never see it)

```dart
// dev/main_dev.dart
import 'package:my_app/bootstrap.dart';
import 'package:net_inspector/net_inspector.dart';

void main() {
  final inspector = NetInspector(
    config: const InspectorConfig(headerVisibility: HeaderVisibility.mask),
  );
  inspector.captureAllHttp(); // record every dart:io HTTP call
  bootstrap(wrap: inspector.wrap);
}
```

**5. Run**

```bash
flutter run -t dev/main_dev.dart   # with the inspector
flutter run                        # without it, exactly like release
```

Release builds (`flutter build apk`, `flutter build ipa`) use `lib/main.dart`, so they contain no inspector code and no inspector plugins. Add `dart run net_inspector:verify` to CI to keep it that way.

### Staging builds made with `--release` (optional)

By default the inspector switches itself off in **every** release build. If your testers use a `--release` staging build, opt in from the staging entry point only:

```dart
// main_staging.dart (never from code that production builds can reach)
final inspector = NetInspector(allowInRelease: true);
```

Keep the production entry point free of any `net_inspector` import. If the package is a `dev_dependency`, Flutter strips its native code from release builds, so the pill, screens and capture work but shake-to-open is not available there (the switch shows as unavailable).

### Option C: Apps with flavors

If your app has one entry point per flavor under `lib/`, keep **all** inspector code in one file and let only the development and staging entry points use it. Production never imports it, so production builds contain none of it.

1. Add the package as a dev dependency

```bash
flutter pub add dev:net_inspector
```

2. Create the one dev-tools file (the only file that imports the package)

```dart
// lib/dev_tools/http_inspector.dart
// Only main_development.dart and main_staging.dart import this file.
// ignore_for_file: depend_on_referenced_packages
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:net_inspector/net_inspector.dart';

Future<Widget Function(Widget app)> startHttpInspector(Dio dio) async {
  final inspector = NetInspector(
    // Testers' staging builds are --release. Safe only because production
    // never imports this file.
    allowInRelease: true,
  );
  dio.interceptors.add(inspector.dioInterceptor());
  await inspector.initSettings();
  return inspector.wrap;
}
```

The `ignore_for_file` line is needed because a file under `lib/` imports a dev dependency on purpose. Don't copy it anywhere else.

3. Give your shared startup code an optional hook

```dart
// lib/bootstrap.dart
import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app.dart'; // where MyApp lives

Future<void> bootstrap({FutureOr<Widget Function(Widget app)> Function()? devTools}) async {
  WidgetsFlutterBinding.ensureInitialized();
  // ...your own setup (Firebase, dependency injection)...
  final wrap = await devTools?.call();
  const Widget app = MyApp();
  runApp(wrap == null ? app : wrap(app));
}
```

4. Pass the hook from the development and staging entry points only

```dart
// lib/main_staging.dart (main_development.dart is the same)
void main() => bootstrap(devTools: () => startHttpInspector(apiDio)); // your app's API Dio

// lib/main_production.dart: no inspector
void main() => bootstrap();
```

5. Check it in CI

```bash
dart run net_inspector:verify --allow lib/dev_tools/http_inspector.dart
```

This fails if any other file under `lib/` imports the package. It can't tell which files production reaches, so also make sure nothing that `main_production.dart` imports (directly or through other files) imports the dev-tools file. A small test that follows those imports does this well.

| Build | Inspector | Shake to open |
|---|---|---|
| Development or staging, debug or profile | Yes | Yes |
| Staging `--release` (with `allowInRelease: true`) | Yes: pill, screens and capture | No (native code is stripped from release builds) |
| Production, any mode | Not in the app | Not in the app |

### Moving from A to B

1. Move `MyApp` startup into `lib/bootstrap.dart` (step B2) and make `lib/main.dart` call `bootstrap()` (step B3).
2. Delete the `NET_INSPECTOR` lines from `lib/main.dart`.
3. Create `dev/main_dev.dart` (step B4).
4. Run `flutter pub remove net_inspector`, then `flutter pub add dev:net_inspector`.
5. Check with `dart run net_inspector:verify`.

---

## Usage Examples

### Dio Interceptor

```dart
final dio = Dio();
dio.interceptors.add(inspector.dioInterceptor());
```

### `package:http` Client Wrapper

```dart
final client = inspector.httpClient();
final response = await client.get(Uri.parse('https://api.example.com/users'));
```

### Programmatic Controls

```dart
// Open or close the inspector screen from anywhere
inspector.open();
inspector.close();

// Clear captured call log
inspector.clear();
```

### Replay a call

Open a call and tap **Replay** to send the same request again (same method, URL, headers and body). The new call appears at the top of the list. Replay sends it with `package:http`, so your Dio interceptors (for example a token refresh) don't run for it.

### Mock responses and slow networks

Return a fake response, add a delay, or both, for every call whose URL contains a text or matches a `RegExp`:

```dart
import 'dart:convert';

final inspector = NetInspector(
  config: InspectorConfig(
    mockRules: [
      // Answer without calling the server.
      MockResponseRule(
        urlPattern: '/v1/profile',
        response: NetResponse(
          statusCode: 500,
          headers: {'content-type': 'application/json'},
          body: utf8.encode('{"error":"Something went wrong"}'),
        ),
      ),
      // Call the server, but 3 seconds later.
      MockResponseRule(urlPattern: RegExp(r'/v1/feed'), delay: Duration(seconds: 3)),
    ],
  ),
);

// Or change them while the app runs:
final slowSearch = MockResponseRule(urlPattern: '/search', delay: Duration(seconds: 2));
inspector.addMockRule(slowSearch);
inspector.removeMockRule(slowSearch);
```

Mock rules apply to calls made through `inspector.dioInterceptor()` and `inspector.httpClient()`, not to traffic seen only through `captureAllHttp()`. Rules are checked in order: the delay of every matching rule is applied, and the first matching rule that has a `response` answers the call. Mocked calls appear in the list like any other call. Like everything else, they do nothing in release builds unless you set `allowInRelease`.

---

## Configuration (`InspectorConfig`)

| Option | Type | Default | Description |
|---|---|---|---|
| `enabled` | `bool` | `true` | Master switch for capture and UI. |
| `shakeToOpen` | `bool` | `true` | Whether shaking device opens inspector. |
| `showFloatingBubble` | `bool` | `true` | Whether draggable floating bubble is displayed. |
| `headerVisibility` | `HeaderVisibility` | `mask` | Header display mode (`show`, `mask`, `hide`). |
| `sensitiveHeaders` | `Set<String>` | `authorization, cookie, ...` | Case-insensitive headers to mask. |
| `redactBodyKeys` | `Set<String>` | `password, token, secret, ...` | Case-insensitive JSON body keys to mask. |
| `maxCalls` | `int` | `500` | In-memory ring buffer call limit. |
| `maxBodyBytes` | `int` | `1024 * 1024` | Maximum byte size stored per request/response body. |
| `persistSettings` | `bool` | `true` | Whether runtime setting toggles persist to disk. |
| `followAppTheme` | `bool` | `true` | Whether the inspector screens use your app's colours, fonts and light/dark mode (`false` keeps the inspector's own theme). |
| `mockRules` | `List<MockResponseRule>` | `[]` | Fake responses and delays for matching URLs (see "Mock responses and slow networks"). |

---

## Exporters

### Export cURL Command

```dart
final curlText = CurlExporter.export(call, config: inspector.effectiveConfig);
```

### Export HAR 1.2 Document

```dart
final harJson = HarExporter.export(inspector.currentCalls, config: inspector.effectiveConfig);
```

### Share Exports via System Share Sheet

```dart
await InspectorShare.shareCallAsCurl(call, config: inspector.effectiveConfig);
await InspectorShare.shareCallsAsHar(inspector.currentCalls, config: inspector.effectiveConfig);
```

---

## Release Safety Check (`verify`)

For **Option B** and **Option C**. Add this step to your CI pipeline to guarantee no dev entrypoints or debug imports leak into `lib/` (with the quick setup it would report your `main.dart`, which is expected):

```bash
# Option B
dart run net_inspector:verify

# Option C: allow your one dev-tools file (repeat --allow for more files)
dart run net_inspector:verify --allow lib/dev_tools/http_inspector.dart
```

Exits non-zero if any `.dart` file under `lib/` (other than the allowed files) imports `package:net_inspector`. Pass a folder as the first argument to check somewhere other than `lib/`.

---

## Author & License

Created and maintained by **Ritik Patle**, the sole owner of this package. Distributed under the [MIT License](LICENSE).

## Support & Contact

- Bugs and feature requests: [GitHub issues](https://github.com/RitikPatle/net_inspector/issues)
- Anything else: [ritik.patle.000@gmail.com](mailto:ritik.patle.000@gmail.com)

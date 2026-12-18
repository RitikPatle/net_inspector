---
name: net-inspector
description: Adding the net_inspector in-app HTTP inspector to a Flutter app (Android/iOS) so it runs in debug, profile and chosen QA builds but never ships in production — picking the quick, dev-entrypoint or flavored setup, keeping it a dev_dependency, wiring Dio/package:http/dart:io capture, masking secrets, opting a staging --release build in with allowInRelease, and proving production can't reach it (verify CLI or an import-walk test). Use when adding, configuring, upgrading or removing net_inspector in an app, or checking it can't reach a production build.
---

# Adding net_inspector to an app

Goal: testers and developers can inspect every API call; **production contains none of it** —
not switched off, absent.

## Look first

1. Entry points: `lib/main.dart`, any `lib/main_<flavor>.dart`, and the shared start-up they call
   (`bootstrap`, the app root widget).
2. The HTTP clients: one configured Dio/`http` client for the app's API, any plain clients for
   third parties, image loaders.
3. An inspector already in use (alice, chucker_flutter, requests_inspector…) — replace it; keep one.

## Pick a setup

| App shape | Setup | Where the import lives |
|---|---|---|
| Learning, a tiny app | **A. Quick** — `NetInspector.runApp(const MyApp())` | `lib/main.dart` (remove before publishing) |
| One production entry point | **B. Dev entry point** (README "Option B") | `dev/main_dev.dart`, outside `lib/` |
| Flavors with `lib/main_<flavor>.dart` (dev/staging/production) | **C. Flavored** (README "Option C") — below | one dev-tools file in `lib/`, imported only by non-production entry points |

Always add it as a dev dependency: `flutter pub add dev:net_inspector`. Flutter then strips its
native code (the shake sensor) from every release build.

## C. Flavored apps

1. **One file holds all inspector code**, e.g. `lib/core/network/dev_tools/http_inspector.dart`,
   and it is the only file that imports the package (file-level
   `// ignore_for_file: depend_on_referenced_packages`, with the reason — `lib/` importing a dev
   dependency is deliberate here):

   ```dart
   Future<Widget Function(Widget app)> startHttpInspector(Dio dio) async {
     final inspector = NetInspector(
       allowInRelease: true, // staging QA builds are --release; production never imports this file
       config: const InspectorConfig(
         sensitiveHeaders: {...InspectorConfig.defaultSensitiveHeaders, 'x-device-id'},
         redactBodyKeys: {...InspectorConfig.defaultRedactBodyKeys, 'otp'},
       ),
     );
     dio.interceptors.add(inspector.dioInterceptor());
     await inspector.initSettings();
     return inspector.wrap;
   }
   ```

2. **The shared start-up takes one optional hook** that runs after dependency injection, inside
   the app's zone, and returns a root-widget wrapper:

   ```dart
   Future<void> bootstrap(Flavor flavor, {FutureOr<Widget Function(Widget app)> Function()? devTools}) async {
     // ...binding, Firebase, DI...
     final wrapApp = await devTools?.call();
     const Widget app = MyApp();
     runApp(wrapApp == null ? app : wrapApp(app));
   }
   ```

3. **Only the development and staging entry points pass it**; production passes nothing, and
   `lib/main.dart` falls back to production so a build without `-t` can't ship dev wiring:

   ```dart
   // lib/main_staging.dart
   void main() => bootstrap(Flavor.staging, devTools: () => startHttpInspector(getIt<ApiClient>().dio));
   // lib/main_production.dart
   void main() => bootstrap(Flavor.production);
   ```

4. **Check it in CI** with `dart run net_inspector:verify --allow lib/core/network/dev_tools/http_inspector.dart`
   (0.1.1+): it fails if any other `lib/` file imports the package. It can't see which files
   production reaches, so pair it with an import-walk test (below).

What each build gets with C:

| Build | Inspector | Shake to open |
|---|---|---|
| dev/staging debug or profile | yes | yes |
| staging `--release` (with `allowInRelease`) | yes — bubble, screens, capture | no (native code stripped) |
| production, any mode | absent | absent |

## Capture

- **Dio:** `dio.interceptors.add(inspector.dioInterceptor())`, added last so it sees final headers.
- **package:http:** use `inspector.httpClient()` as the client.
- **Everything on `dart:io`** (other SDKs, `Image.network`): `inspector.captureAllHttp()`. Calls
  through an adapter are recorded once (marker headers dedupe them), but image downloads will fill
  the list — prefer adapters on the app's API client.
- Leave third-party clients out unless someone needs them; they add noise.

## Secrets

- Defaults mask `authorization`, `proxy-authorization`, `cookie`, `set-cookie`, `x-api-key`,
  `x-auth-token` and body keys `password`, `token`, `access_token`, `refresh_token`, `secret`,
  `client_secret` — in the UI and every export.
- Add the app's own: device/user id headers, OTPs, push tokens. Extend the defaults
  (`{...InspectorConfig.defaultSensitiveHeaders, 'x-…'}`); don't replace them.
- QA builds reach testers: treat what the inspector shows as shareable; use test accounts.

## Never

- `allowInRelease: true` in code production can reach, or in production's entry point.
- A runtime switch (remote config, a flavor field) deciding whether to start it — the code stays
  in the build.
- `net_inspector` in `dependencies` "to make staging work" — staging release works as a dev
  dependency with `allowInRelease`; only shake is lost.

## Prove production can't reach it

- **Setup B:** `dart run net_inspector:verify` in CI.
- **Setup C:** `dart run net_inspector:verify --allow <dev-tools file>` in CI, plus
  a test that walks imports from `lib/main.dart` and `lib/main_production.dart`
  (relative and `package:<app>/` imports), and fails if any reached file is the dev-tools file or
  contains `package:net_inspector/`. Also assert the staging entry point **does** reach the
  dev-tools file, so the walk can't pass vacuously.
- Before a store release: `flutter build apk --release --flavor production -t lib/main_production.dart
  --analyze-size` lists no `net_inspector`; the production app shows no bubble on a device.

## Checklist

- [ ] `net_inspector` in `dev_dependencies`.
- [ ] One file imports it (setup C) or the import is outside `lib/` (setup B).
- [ ] Production entry point passes no hook and can't reach the file — `verify` (with `--allow` for C) and an import-walk test in CI.
- [ ] `allowInRelease` only in that file, only if QA uses `--release` builds.
- [ ] App-specific secret headers and body keys added to the masks.
- [ ] Replaced any previous inspector; one on-device inspector only.

---

Author: Ritik Patle · Copyright © 2026 Ritik Patle · Free to use under the MIT License (see `LICENSE`).

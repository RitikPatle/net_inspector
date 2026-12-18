#!/usr/bin/env bash
# Fails if Flutter no longer uses the internal 'Share.invoke' platform method,
# which InspectorShare relies on (see lib/src/export/system_share.dart).
# Run it on every Flutter upgrade and in CI.
set -euo pipefail

if [ -z "${FLUTTER_ROOT:-}" ]; then
  FLUTTER_ROOT="$(flutter --version --machine | sed -n 's/.*"flutterRoot": *"\([^"]*\)".*/\1/p')"
fi
if [ -z "$FLUTTER_ROOT" ] || [ ! -d "$FLUTTER_ROOT" ]; then
  echo "ERROR: could not find the Flutter SDK (set FLUTTER_ROOT)." >&2
  exit 1
fi

FILE="$FLUTTER_ROOT/packages/flutter/lib/src/widgets/editable_text.dart"
if [ ! -f "$FILE" ]; then
  echo "ERROR: $FILE not found." >&2
  exit 1
fi
if ! grep -q "'Share.invoke'" "$FILE"; then
  echo "ERROR: 'Share.invoke' no longer appears in $FILE." >&2
  echo "Flutter changed its share method. Update lib/src/export/system_share.dart." >&2
  exit 1
fi
echo "OK: 'Share.invoke' is still used by Flutter ($FLUTTER_ROOT)."

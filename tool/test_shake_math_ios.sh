#!/usr/bin/env bash
# Checks ios ShakeMath.swift with the real compiler (macOS only).
# CoreMotion reports g, so 2 g must shake and 1 g (just gravity) must not.
set -euo pipefail
cd "$(dirname "$0")/.."
DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT
cat > "$DIR/main.swift" <<'SWIFT'
import Foundation
func check(_ name: String, _ ok: Bool) {
  print(ok ? "ok   \(name)" : "FAIL \(name)")
  if !ok { exit(1) }
}
check("2 g shakes",        ShakeMath.isShake(x: 2.0, y: 0, z: 0, thresholdG: 1.8))
check("1.5 g does not",    !ShakeMath.isShake(x: 1.5, y: 0, z: 0, thresholdG: 1.8))
check("0 g does not",      !ShakeMath.isShake(x: 0, y: 0, z: 0, thresholdG: 1.8))
check("vector 1.4,1.4,0",  ShakeMath.isShake(x: 1.4, y: 1.4, z: 0, thresholdG: 1.8))
check("exactly threshold", ShakeMath.isShake(x: 1.8, y: 0, z: 0, thresholdG: 1.8))
SWIFT
swiftc ios/net_inspector/Sources/net_inspector/ShakeMath.swift "$DIR/main.swift" -o "$DIR/run"
"$DIR/run"

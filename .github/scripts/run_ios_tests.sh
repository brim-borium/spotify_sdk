#!/usr/bin/env bash
# Runs all native iOS Swift XCTests (spotify_sdk_iosTests) against an
# available iOS Simulator using an isolated temporary SwiftPM test harness
# linked against the active Flutter SDK's Flutter.xcframework and
# SpotifyiOS.xcframework.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
IOS_PKG_DIR="$REPO_ROOT/packages/spotify_sdk_ios/ios"

if [ "$(uname -s)" != "Darwin" ]; then
  echo "Skipping iOS XCTests: requires macOS with Xcode."
  exit 0
fi

# 1. Ensure SpotifyiOS.xcframework is present.
(cd "$IOS_PKG_DIR" && ./prepare-iOS-SDK.sh)
SPOTIFY_XCFRAMEWORK="$IOS_PKG_DIR/spotify_sdk_ios/ios-sdk/SpotifyiOS.xcframework"
if [ ! -d "$SPOTIFY_XCFRAMEWORK" ]; then
  echo "Error: SpotifyiOS.xcframework missing at $SPOTIFY_XCFRAMEWORK" >&2
  exit 1
fi

# 2. Locate Flutter.xcframework from the active Flutter SDK.
FLUTTER_BIN="$(command -v flutter)"
FLUTTER_SDK_ROOT="$(cd "$(dirname "$FLUTTER_BIN")/.." && pwd)"
FLUTTER_XCFRAMEWORK="$FLUTTER_SDK_ROOT/bin/cache/artifacts/engine/ios/Flutter.xcframework"
if [ ! -d "$FLUTTER_XCFRAMEWORK" ]; then
  echo "Flutter.xcframework not cached yet; running flutter precache --ios..."
  flutter precache --ios
fi
if [ ! -d "$FLUTTER_XCFRAMEWORK" ]; then
  echo "Error: Flutter.xcframework not found at $FLUTTER_XCFRAMEWORK" >&2
  exit 1
fi

# 3. Select an available iPhone iOS Simulator UDID dynamically.
SIM_UDID="$(python3 - <<'PY'
import json, subprocess, sys

data = json.loads(
    subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "available", "-j"], text=True
    )
)
# Prefer booted iPhones first, then newest iOS runtime iPhone.
booted = []
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime:
        continue
    for d in devices:
        if not d.get("isAvailable", False):
            continue
        name = d.get("name", "")
        if "iPhone" not in name:
            continue
        if d.get("state") == "Booted":
            booted.append((runtime, name, d["udid"]))
        else:
            candidates.append((runtime, name, d["udid"]))

picked = (sorted(booted, reverse=True) or sorted(candidates, reverse=True))
if not picked:
    sys.exit(1)
print(picked[0][2])
PY
)" || {
  echo "Error: No available iPhone iOS Simulator found." >&2
  exit 1
}

# 4. Build an isolated temporary SwiftPM harness and execute xcodebuild test.
WORK_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

ln -s "$IOS_PKG_DIR/spotify_sdk_ios/Classes" "$WORK_DIR/Classes"
ln -s "$IOS_PKG_DIR/spotify_sdk_ios/Tests" "$WORK_DIR/Tests"
ln -s "$SPOTIFY_XCFRAMEWORK" "$WORK_DIR/SpotifyiOS.xcframework"
ln -s "$FLUTTER_XCFRAMEWORK" "$WORK_DIR/Flutter.xcframework"

cat > "$WORK_DIR/Package.swift" <<'EOF'
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "spotify_sdk_ios",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "spotify-sdk-ios", targets: ["spotify_sdk_ios"])
    ],
    targets: [
        .binaryTarget(name: "Flutter", path: "Flutter.xcframework"),
        .binaryTarget(name: "SpotifyiOS", path: "SpotifyiOS.xcframework"),
        .target(
            name: "spotify_sdk_ios",
            dependencies: [
                "Flutter",
                "SpotifyiOS"
            ],
            path: "Classes"
        ),
        .testTarget(
            name: "spotify_sdk_iosTests",
            dependencies: [
                "spotify_sdk_ios",
                "Flutter",
                "SpotifyiOS"
            ],
            path: "Tests"
        )
    ]
)
EOF

echo "Running spotify_sdk_iosTests on iOS Simulator ($SIM_UDID)..."
(
  cd "$WORK_DIR"
  xcodebuild test \
    -scheme spotify_sdk_ios \
    -destination "platform=iOS Simulator,id=$SIM_UDID" \
    -derivedDataPath "$WORK_DIR/DerivedData" \
    CODE_SIGNING_ALLOWED=NO
)

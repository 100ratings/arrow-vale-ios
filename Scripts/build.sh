#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if ! command -v xcrun >/dev/null; then echo 'Requires macOS with Xcode and iOS SDK' >&2; exit 1; fi
mkdir -p build/Payload/ArrowVale.app
APP="$PWD/build/Payload/ArrowVale.app"
python3 Scripts/prepare_bundle.py "$APP"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
# Check the same pure simulation code that ships in the game.
xcrun --sdk macosx swiftc -swift-version 5 Sources/Ballistics.swift Tests/main.swift -o build/ballistic-tests
build/ballistic-tests
xcrun --sdk iphoneos swiftc -sdk "$SDK" -target arm64-apple-ios16.0 -swift-version 5 -O -parse-as-library -module-name ArrowVale -emit-executable Sources/Ballistics.swift Sources/ArrowVale.swift -framework SwiftUI -framework UIKit -framework SceneKit -o "$APP/ArrowVale"
# Ad-hoc package; re-sign with the user's provisioning profile for installation.
codesign --force --sign - --timestamp=none "$APP"
plutil -lint "$APP/Info.plist"
file "$APP/ArrowVale"
ARCH="$(xcrun lipo -archs "$APP/ArrowVale")"
[[ "$ARCH" == 'arm64' ]] || { echo "Unexpected architecture: $ARCH" >&2; exit 1; }
cd build
zip -qr ArrowVale.ipa Payload
unzip -t ArrowVale.ipa
printf '\nARM64 PACKAGE VERIFIED: %s/ArrowVale.ipa\n' "$PWD"

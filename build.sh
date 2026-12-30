#!/bin/bash
# Builds and signs "OpenKey Fork.app" into ./build. Override IDENTITY to sign with another certificate.
set -euo pipefail
cd "$(dirname "$0")"
IDENTITY="${IDENTITY:-Developer ID Application}"
TEAM="${TEAM:-NT29QJ429L}"
derived="$(mktemp -d)"; trap 'rm -rf "$derived"' EXIT
xcodebuild -quiet -project Sources/OpenKey/macOS/OpenKey.xcodeproj -scheme OpenKey -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath "$derived" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$IDENTITY" DEVELOPMENT_TEAM="$TEAM" \
  ENABLE_HARDENED_RUNTIME=YES CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO OTHER_CODE_SIGN_FLAGS=--timestamp build
mkdir -p build
rm -rf "build/OpenKey Fork.app"
ditto "$derived/Build/Products/Release/OpenKey Fork.app" "build/OpenKey Fork.app"
codesign --verify --deep --strict --verbose=2 "build/OpenKey Fork.app"

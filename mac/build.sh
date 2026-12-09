#!/bin/bash
# Build "Âm lịch.app" chỉ cần Command Line Tools (xcode-select --install), không cần mở Xcode.
set -euo pipefail
cd "$(dirname "$0")"
APP="build/Âm lịch.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
[ -f AppIcon.icns ] && cp AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
swiftc -O -parse-as-library -target "$(uname -m)-apple-macos13.0" \
  -framework SwiftUI -framework EventKit -framework AppKit \
  Sources/*.swift -o "$APP/Contents/MacOS/AmLich"
codesign --force --deep --sign - "$APP"
echo "Đã build: $(pwd)/$APP"

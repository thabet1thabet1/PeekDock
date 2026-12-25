#!/bin/bash
set -e
cd "$(dirname "$0")"
APP="${APP:-$HOME/Applications/PeekDock.app}"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
SET="$(mktemp -d)/AppIcon.iconset"
mkdir "$SET"
for n in 16 32 128 256 512; do
  sips -z $n $n icon.png --out "$SET/icon_${n}x${n}.png" >/dev/null
  sips -z $((n*2)) $((n*2)) icon.png --out "$SET/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o "$APP/Contents/Resources/AppIcon.icns"
swiftc -O main.swift settings.swift -o "$APP/Contents/MacOS/PeekDock"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>PeekDock</string>
<key>CFBundleIdentifier</key><string>local.peekdock</string>
<key>CFBundleName</key><string>PeekDock</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
codesign --force -s - "$APP"
# Homebrew only needs the app built
[ -n "$PACKAGE" ] && exit 0
pkill -x PeekDock || true
sleep 1
tccutil reset Accessibility local.peekdock || true
tccutil reset ScreenCapture local.peekdock || true
touch "$APP"
open "$APP"
echo "Done. PeekDock is running."

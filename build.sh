#!/bin/sh
# Builds EdgePad.app next to this script.
set -e
cd "$(dirname "$0")"
mkdir -p EdgePad.app/Contents/MacOS
swiftc -O -swift-version 5 main.swift ui.swift buttons.swift monitor.swift menuicon.swift toast.swift haptics.swift login.swift screenshot.swift nowplaying.swift shortcuts.swift recognizer.swift gestures.swift actions.swift gesturespage.swift indicators.swift bottom.swift -o EdgePad.app/Contents/MacOS/EdgePad
mkdir -p EdgePad.app/Contents/Resources
swift icon.swift
iconutil -c icns AppIcon.iconset -o EdgePad.app/Contents/Resources/AppIcon.icns
cat > EdgePad.app/Contents/Info.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.edgepad</string>
  <key>CFBundleName</key><string>EdgePad</string>
  <key>CFBundleExecutable</key><string>EdgePad</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - EdgePad.app
echo "Built $(pwd)/EdgePad.app"

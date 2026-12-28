#!/bin/bash
# Compiles Sonorama and assembles dist/Sonorama.app
set -e; cd "$(dirname "$0")"
swift build -c release
A=dist/Sonorama.app; mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources"
cp .build/release/Sonorama "$A/Contents/MacOS/Sonorama"
[ -f Sources/Sonorama/Resources/AppIcon.icns ] || { T=$(mktemp -d); swift tools/icon.swift "$T/AppIcon.iconset"; iconutil -c icns "$T/AppIcon.iconset" -o Sources/Sonorama/Resources/AppIcon.icns; }
rm -rf "$A/Contents/Resources"/*.lproj; cp -R Sources/Sonorama/Resources/* "$A/Contents/Resources/"
cat > "$A/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Sonorama</string><key>CFBundleDisplayName</key><string>Sonorama</string>
<key>CFBundleIdentifier</key><string>app.panorama.sonorama</string><key>CFBundleExecutable</key><string>Sonorama</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0.3</string><key>CFBundleVersion</key><string>1</string>
<key>CFBundleIconFile</key><string>AppIcon</string><key>CFBundleDevelopmentRegion</key><string>en</string><key>CFBundleLocalizations</key><array><string>en</string><string>ca</string><string>es</string><string>fr</string><string>de</string><string>ja</string></array><key>LSMinimumSystemVersion</key><string>14.4</string>
<key>NSHighResolutionCapable</key><true/><key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>NSAudioCaptureUsageDescription</key><string>To change the volume of an app, Sonorama has to hear it. It does not record or send anything.</string>
</dict></plist>
P
codesign --force --sign - "$A" 2>/dev/null; echo "$A"

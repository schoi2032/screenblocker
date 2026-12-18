#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
contents="$stage/disk/Screenblocker.app/Contents"
mkdir -p "$contents/MacOS" docs
for arch in arm64 x86_64; do
  xcrun swiftc -O -target "$arch-apple-macosx12.0" main.swift -o "$stage/$arch"
done
xcrun lipo -create "$stage/arm64" "$stage/x86_64" -output "$contents/MacOS/Screenblocker"
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Screenblocker</string>
<key>CFBundleIdentifier</key><string>io.github.schoi2032.screenblocker</string>
<key>CFBundleName</key><string>Screenblocker</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$stage/disk/Screenblocker.app"
codesign --verify --strict "$stage/disk/Screenblocker.app"
ln -s /Applications "$stage/disk/Applications"
hdiutil create -ov -format UDZO -fs HFS+ -volname Screenblocker -srcfolder "$stage/disk" docs/Screenblocker.dmg
hdiutil verify docs/Screenblocker.dmg

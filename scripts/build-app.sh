#!/bin/sh
# Builds a release Bezel.app into build/.
#   scripts/build-app.sh            ad-hoc signed, for this Mac
#   SIGN_ID="Developer ID Application: …" scripts/build-app.sh
#   REPLAY=1 scripts/build-app.sh   build/Bezel-replay.app, which plays touches from standard
#                                   input (see Sources/Bezel/Debug/Replay.swift); never for release
set -eu
cd "$(dirname "$0")/.."

VERSION="${VERSION:-0.1.0}"
BUILD="${BUILD:-1}"
APP=build/Bezel.app
set -- -c release --arch arm64
if [ -n "${REPLAY:-}" ]; then
    APP=build/Bezel-replay.app
    # A folder of its own, so a normal build never picks up objects made with the flag.
    set -- "$@" -Xswiftc -DREPLAY --scratch-path .build/replay
fi

swift build "$@"
BIN="$(swift build "$@" --show-bin-path)/Bezel"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Bezel"
[ -n "${REPLAY:-}" ] || strip -x "$APP/Contents/MacOS/Bezel"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.apurvamukherjee.bezel</string>
    <key>CFBundleName</key><string>Bezel</string>
    <key>CFBundleDisplayName</key><string>Bezel</string>
    <key>CFBundleExecutable</key><string>Bezel</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>NSHumanReadableCopyright</key><string>Copyright © 2026 Apurva Mukherjee</string>
</dict>
</plist>
PLIST

codesign --force --options runtime --timestamp=none --sign "${SIGN_ID:--}" "$APP"
echo "built $APP ($(du -sh "$APP" | cut -f1))"

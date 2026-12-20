#!/bin/sh
# Builds Bezel.app and packs it into build/Bezel-<version>.dmg, with a
# shortcut to /Applications to drag it onto.
#   VERSION=0.1.0 scripts/make-dmg.sh
set -eu
cd "$(dirname "$0")/.."

VERSION="${VERSION:-0.1.0}"
VERSION="$VERSION" scripts/build-app.sh

STAGE=build/dmg
DMG="build/Bezel-$VERSION.dmg"
rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
ditto build/Bezel.app "$STAGE/Bezel.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "Bezel $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -imagekey zlib-level=9 "$DMG"
rm -rf "$STAGE"
hdiutil verify -quiet "$DMG"
shasum -a 256 "$DMG"

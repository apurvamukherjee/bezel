#!/bin/sh
# Builds Bezel.app and packs it into build/Bezel-<version>.dmg: a dark window
# with the brand, an arrow, and a shortcut to /Applications to drag it onto.
#   VERSION=0.3.0 BUILD=6 scripts/make-dmg.sh
# Finder lays the window out, so the first run asks to let the terminal control Finder.
set -eu
cd "$(dirname "$0")/.."

VERSION="${VERSION:-0.1.0}"
VERSION="$VERSION" scripts/build-app.sh

STAGE=build/dmg
DMG="build/Bezel-$VERSION.dmg"
RW=build/dmg-rw.dmg
rm -rf "$STAGE" "$DMG" "$RW"
mkdir -p "$STAGE"
ditto build/Bezel.app "$STAGE/Bezel.app"
ln -s /Applications "$STAGE/Applications"

# The art lives inside the app, not at the volume root, so the window has
# exactly two entries even for someone who shows hidden files. One Retina tiff
# from the 1x and 2x renders; tiffutil ships with macOS.
swift scripts/dmg-background.swift build/dmg-art >/dev/null
tiffutil -cathidpicheck build/dmg-art/background.png build/dmg-art/background@2x.png \
    -out "$STAGE/Bezel.app/Contents/Resources/dmg-background.tiff" >/dev/null
# A file added after signing breaks the bundle's seal, so sign it again as build-app.sh does.
codesign --force --options runtime --timestamp=none --sign "${SIGN_ID:--}" "$STAGE/Bezel.app"
codesign --verify --deep --strict "$STAGE/Bezel.app"

# Finder only records a layout on a writable, mounted volume, so: read-write
# image, decorate, detach, then convert to the compressed image that ships.
# A unique name, because Finder addresses disks by name and an older Bezel
# image may still be mounted.
STAGEVOL="bezel-build-$$"
hdiutil create -quiet -volname "$STAGEVOL" -srcfolder "$STAGE" -fs HFS+ -format UDRW "$RW"
ATTACH="$(hdiutil attach "$RW" -noautoopen)"
DEV="$(echo "$ATTACH" | awk '/Apple_HFS/ {print $1; exit}')"
MOUNTPT="$(echo "$ATTACH" | awk '/Apple_HFS/ {sub(/^[^\t]*\t[^\t]*\t/, ""); print; exit}')"
[ -n "$DEV" ] && [ -d "$MOUNTPT" ] || { echo "could not attach $RW" >&2; exit 1; }
trap 'hdiutil detach "$DEV" -force >/dev/null 2>&1 || true' EXIT

# Bounds are {left, top, right, bottom} and include the 28 pt title bar, so the
# content is 600 x 400, the size of the art.
# Icon positions are centres, and must match the slots in dmg-background.swift.
# Some versions of Finder settle an icon 35 pt below the position they're given
# and others exactly on it, so this asks, looks where it landed, and asks again.
osascript >/dev/null <<APPLESCRIPT
tell application "Finder"
    set vol to disk "$STAGEVOL"
    -- By POSIX path: Finder won't walk into a .app as a folder.
    set bg to (POSIX file "$MOUNTPT/Bezel.app/Contents/Resources/dmg-background.tiff") as alias
    open vol
    set win to container window of vol
    set current view of win to icon view
    set toolbar visible of win to false
    set statusbar visible of win to false
    set the bounds of win to {200, 140, 800, 568}
    set opts to the icon view options of win
    set arrangement of opts to not arranged
    set icon size of opts to 112
    set text size of opts to 13
    set label position of opts to bottom
    set background picture of opts to bg
    set wanted to 240
    set asked to wanted
    repeat with attempt from 1 to 5
        set position of item "Bezel.app" of vol to {150, asked}
        set position of item "Applications" of vol to {450, asked}
        close win
        -- Reopening resets the chrome; Finder records the window it last closed.
        open vol
        set win to container window of vol
        set toolbar visible of win to false
        set statusbar visible of win to false
        set the bounds of win to {200, 140, 800, 568}
        update vol without registering applications
        delay 2
        set toolbar visible of win to false
        set statusbar visible of win to false
        set the bounds of win to {200, 140, 800, 568}
        delay 1
        set landed to item 2 of (get position of item "Bezel.app" of vol)
        if landed > wanted - 2 and landed < wanted + 2 then exit repeat
        if attempt is 5 then error "Finder put the icons at " & landed & ", not " & wanted
        set asked to asked + wanted - landed
    end repeat
    close win
end tell
APPLESCRIPT

# Finder writes .DS_Store after the window closes. A layout with the background
# and both positions runs well past the 6148 bytes of a bare record; a success
# from osascript alone has shipped plain grey windows before.
sleep 2
sync
DS_BYTES=$(stat -f %z "$MOUNTPT/.DS_Store" 2>/dev/null || echo 0)
[ "$DS_BYTES" -gt 8192 ] || { echo "Finder didn't record the layout (.DS_Store ${DS_BYTES} B); run again" >&2; exit 1; }
chflags hidden "$MOUNTPT/.DS_Store" 2>/dev/null || true
diskutil rename "$DEV" "Bezel $VERSION" >/dev/null
# Renaming moves the mount; ask the device where it went, since another
# "Bezel $VERSION" may already be mounted and take the plain name.
MOUNTPT="$(diskutil info "$DEV" | awk -F': *' '/Mount Point/ {print $2}')"
# macOS keeps .fseventsd while the volume is mounted; no_log stops it, and it goes last.
rm -rf "$MOUNTPT/.fseventsd" "$MOUNTPT/.Trashes" 2>/dev/null || true
mkdir -p "$MOUNTPT/.fseventsd" && touch "$MOUNTPT/.fseventsd/no_log"
sync
rm -rf "$MOUNTPT/.fseventsd" 2>/dev/null || true
sync
hdiutil detach -quiet "$DEV"
trap - EXIT

# macOS recreates .fseventsd during the detach itself, so sweep it once more
# from a short, quiet mount of the unmounted image before converting.
SWEEP="$(hdiutil attach "$RW" -nobrowse -noautoopen | grep -o '/Volumes/.*' | tail -1)"
if [ -n "$SWEEP" ]; then
    rm -rf "$SWEEP/.fseventsd" 2>/dev/null || true
    sync
    hdiutil detach -quiet "$SWEEP" || true
fi

hdiutil convert -quiet "$RW" -format UDZO -imagekey zlib-level=9 -o "$DMG"
rm -f "$RW"
rm -rf "$STAGE"
hdiutil verify -quiet "$DMG"

# Checked on the image that ships: exactly the app, the shortcut and the layout.
CHECK="$(hdiutil attach "$DMG" -nobrowse -readonly | grep -o '/Volumes/.*' | tail -1)"
SHIPPED="$(ls -A "$CHECK" | sort | tr '\n' ' ')"
hdiutil detach -quiet "$CHECK" || true
[ "$SHIPPED" = ".DS_Store Applications Bezel.app " ] || { echo "unexpected DMG contents: $SHIPPED" >&2; rm -f "$DMG"; exit 1; }

shasum -a 256 "$DMG"

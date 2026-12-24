#!/bin/bash
# The installer, from exactly the commit named in lab/release-now, in a folder of its own.
OUT=$1; . lab/lib.sh; ROOT=$PWD
WANT=$(cat lab/release-now); SRC=/tmp/release
say "release from $WANT"
git worktree remove --force $SRC 2>/dev/null; rm -rf $SRC; git worktree prune
git fetch -q --depth 1 origin "$WANT" && git worktree add -q --detach $SRC "$WANT" || { echo "could not fetch it"; exit 1; }
cd $SRC; [ "$(git rev-parse HEAD)" = "$WANT" ] && echo "at $(git log -1 --format='%H %s')"
for v in /Volumes/Bezel*; do hdiutil detach -force "$v" >/dev/null 2>&1; done
command -v swiftlint >/dev/null || brew install -q swiftlint >/dev/null 2>&1
swiftlint lint --strict --quiet; echo "lint exit $?"
swift test -c release > /tmp/rtest.txt 2>&1; echo "tests exit $?"; grep -E "✘|recorded an issue|Test run" /tmp/rtest.txt | head
( cd $ROOT; publish tested )
( sleep 150; pkill osascript ) & W=$!
VERSION=0.4.0 BUILD=7 scripts/make-dmg.sh > /tmp/dmg.txt 2>&1; echo "dmg exit $?"; tail -3 /tmp/dmg.txt; kill $W 2>/dev/null
git status --short | head -5
cp build/Bezel-0.4.0.dmg $OUT/ || exit 1
( cd $ROOT; publish built )
say "what is inside"
M=$(hdiutil attach build/Bezel-0.4.0.dmg -nobrowse -readonly | grep -o '/Volumes/.*' | tail -1); echo "$M"; ls -A "$M"
A="$M/Bezel.app"
for k in CFBundleShortVersionString CFBundleVersion CFBundleIdentifier LSMinimumSystemVersion NSHumanReadableCopyright; do echo "$k $(defaults read "$A/Contents/Info" $k)"; done
codesign --verify --deep --strict --verbose=1 "$A"; codesign -dv "$A" 2>&1 | grep -E "Signature|flags|Identifier"
lipo -archs "$A/Contents/MacOS/Bezel"; strings - "$A/Contents/MacOS/Bezel" | grep -ciE "replay|claude"
say "installed and opened"
pkill -x Bezel; rm -rf /tmp/inst; mkdir /tmp/inst; ditto "$A" /tmp/inst/Bezel.app; hdiutil detach -quiet "$M"
open /tmp/inst/Bezel.app; sleep 6; pgrep -lf inst/Bezel.app; ps -o rss=,%cpu= -p "$(pgrep -f inst/Bezel.app | head -1)"
screencapture -x $OUT/first-open.png; pkill -f inst/Bezel.app
shasum -a 256 build/Bezel-0.4.0.dmg; stat -f %z build/Bezel-0.4.0.dmg
osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1; open build/Bezel-0.4.0.dmg; sleep 5; screencapture -x $OUT/dmg-open.png
osascript -e 'tell application "Finder" to get {name, position} of every item of disk "Bezel 0.4.0"' # dmg-window

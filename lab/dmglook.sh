#!/bin/bash
# Opens a few installers as a visitor would and pictures the window each one gives.
OUT=$1; . lab/lib.sh
say look
for v in "/Volumes/Bezel"*; do hdiutil detach -force "$v" >/dev/null 2>&1; done
curl -sSL -o /tmp/old.dmg https://github.com/apurvamukherjee/bezel/releases/download/v0.3.0/Bezel-0.3.0.dmg
shot() { # shot <dmg> <name>
  osascript -e 'tell application "Finder" to close every window' >/dev/null 2>&1; sleep 1
  open "$1"; sleep 5; screencapture -x $OUT/$2.png
  V=$(ls -d /Volumes/Bezel* | tail -1); echo "$2 $V"
  osascript -e "tell application \"Finder\" to get {name, position, bounds of container window of disk of it} of every item of disk \"$(basename "$V")\"" 2>&1
  python3 - "$V/.DS_Store" <<'P'
import sys,re,struct
d=open(sys.argv[1],'rb').read()
for m in re.finditer(b'Ilocblob',d):
    n=struct.unpack('>I',d[m.end():m.end()+4])[0]; x,y=struct.unpack('>II',d[m.end()+4:m.end()+12]); print('Iloc',x,y,d[max(0,m.start()-26):m.start()].decode('utf-16-be','ignore'))
P
  hdiutil detach -force "$V" >/dev/null
}
( sleep 120; pkill osascript ) & W=$!
VERSION=0.4.0 BUILD=7 scripts/make-dmg.sh > /tmp/dmg.txt 2>&1; echo "dmg exit $?"; tail -3 /tmp/dmg.txt; kill $W
/tmp/tool dark 0; pkill -f "tool backdrop"
shot build/Bezel-0.4.0.dmg new
open build/Bezel-0.4.0.dmg; sleep 5
for id in $(swift - 2>/dev/null <<'Q'
import CoreGraphics
import Foundation
let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
for w in l where (w[kCGWindowOwnerName as String] as? String) == "Finder" && (w[kCGWindowLayer as String] as? Int) == 0 {
    let b = w[kCGWindowBounds as String] as! [String: Double]; if b["Width"]! < 900 { print(w[kCGWindowNumber as String]!) }
}
Q
); do screencapture -x -l$id $OUT/dmg-window.png; done

#!/bin/bash
# The pictures the README is made from: the real app over plain grounds.
OUT=$1; . lab/lib.sh; . lab/desk.sh
defaults write com.apple.universalaccess reduceMotion -bool false
ground() { # ground <png>
  pkill -f "tool backdrop"; sleep 0.3; nohup /tmp/tool backdrop "$PWD/$1" >/dev/null 2>&1 & sleep 1.2
}
say posters
defaults delete $ID 2>/dev/null
key onboarded -bool true; key welcomeDone -bool true; key newsRead -int 4; key windowGestures -bool true
rules; key holdBottomRight keepAwake; key cornerBottomLeft switchOutput; key levelDisplay -int 1
ground lab/wall-level.png; dark 0; osascript -e 'set volume output volume 30'; start
do_ press right 20 40 0.5; sleep 0.6; screencapture -x $OUT/level.png; do_ lift; sleep 1.5
do_ press left 60 40 0.4; sleep 0.6; screencapture -x $OUT/level-left.png; do_ lift; sleep 1.5
do_ slide bottom 40 70 0.4; sleep 0.3; screencapture -x $OUT/level-bottom.png; sleep 2
ground lab/wall-menu.png; for m in 1 0; do dark $m; start; do_ menu; sleep 1.2; screencapture -x $OUT/menu-$([ $m = 1 ] && echo dark || echo light).png; stop; done
publish shot
( sleep 90; pkill osascript ) & W=$!; VERSION=0.4.0 BUILD=7 scripts/make-dmg.sh 2>&1 | tail -2; kill $W 2>/dev/null
dark 0; open build/Bezel-0.4.0.dmg; sleep 5
swift - <<'S' > /tmp/dmgwin 2>/dev/null
import CoreGraphics
import Foundation
let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
for w in l where (w[kCGWindowOwnerName as String] as? String) == "Finder" && (w[kCGWindowLayer as String] as? Int) == 0 {
    let b = w[kCGWindowBounds as String] as! [String: Double]; if b["Width"]! < 900 { print(w[kCGWindowNumber as String]!) }
}
S
cat /tmp/dmgwin; n=0; for id in $(cat /tmp/dmgwin); do n=$((n+1)); screencapture -x -l$id $OUT/dmg-window-$n.png; done
cp build/*.dmg $OUT/; pkill -f "tool backdrop"
publish done

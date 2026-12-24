#!/bin/bash
OUT=$1; . lab/lib.sh; . lab/desk.sh
say settings window; for id in $(ps ax -o pid=,comm= | grep -i replay | cut -d" " -f1); do kill $id; done 2>/dev/null
defaults delete $ID 2>/dev/null
key onboarded -bool true; key welcomeDone -bool true; key newsRead -int 4; key windowGestures -bool true
rules; key holdBottomRight keepAwake; key cornerBottomLeft switchOutput
for mode in 1 0; do
  dark $mode; n=$([ $mode = 1 ] && echo dark || echo light)
  start
  do_ settings trackpad; sleep 1; window $n-trackpad
  [ $mode = 1 ] && { do_ press right 20 52 0.4; window $n-trackpad-live; do_ lift; }
  for p in apps windows feel general about; do do_ settings $p; sleep 0.7; window $n-$p; done
done
grep -v ^done /tmp/replay.log | head
publish shot
say on screen
key levelDisplay -int 1; start
vol() { osascript -e 'get volume settings'; }
osascript -e 'set volume output volume 30'; vol
do_ press right 20 40 0.5; sleep 0.3; screencapture -x $OUT/hud-right.png; vol; do_ lift
key jobLeft microphone; sleep 0.3
sleep 1.6; do_ press left 60 40 0.4; sleep 0.3; screencapture -x $OUT/hud-left.png; vol; do_ lift
sleep 1.6; do_ slide bottom 40 70 0.3; sleep 0.3; screencapture -x $OUT/hud-bottom.png
sleep 1.6; do_ hold bottomRight 0.7; sleep 0.4; screencapture -x $OUT/hud-top.png
pmset -g assertions | grep -i "Kept awake"
key levelDisplay -int 0; sleep 1.5; do_ hold bottomRight 0.7; sleep 0.5; screencapture -x $OUT/pill.png
sleep 1; do_ menu; sleep 1; screencapture -x $OUT/menu.png
stop

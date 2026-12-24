#!/bin/bash
OUT=$1; . lab/lib.sh
grant
say settings window
defaults delete $ID 2>/dev/null
key onboarded -bool true; key welcomeDone -bool true; key newsRead -int 4
rules; key holdBottomRight keepAwake; key cornerBottomLeft switchOutput
osascript -e 'tell application "System Events" to get dark mode of appearance preferences'
for mode in true false; do
  dark $mode; n=$([ $mode = true ] && echo dark || echo light)
  start
  do_ settings trackpad; sleep 1; window $n-trackpad
  [ $mode = true ] && { do_ press right 20 52 0.4; window $n-trackpad-live; do_ lift; }
  for p in apps windows feel general about; do do_ settings $p; sleep 0.7; window $n-$p; done
done
cat /tmp/replay.log | grep -v ^done | head
say on screen
key levelDisplay -int 1; start
SIZE=$(osascript -e 'tell application "Finder" to get bounds of window of desktop' | tr -d ' '); echo "desktop $SIZE"
osascript -e 'output volume of (get volume settings)'
do_ press right 20 50 0.5; screencapture -x $OUT/hud-right.png; do_ lift
osascript -e 'output volume of (get volume settings)'
sleep 1.6; do_ press left 60 40 0.4; screencapture -x $OUT/hud-left.png; do_ lift
sleep 1.6; do_ slide bottom 40 70 0.3; screencapture -x $OUT/hud-bottom.png
sleep 1.6; do_ hold bottomRight 0.7; sleep 0.25; screencapture -x $OUT/hud-top.png
pmset -g assertions | grep -i bezel
sleep 1; do_ menu; sleep 1; screencapture -x $OUT/menu.png
/tmp/windows Bezel
stop

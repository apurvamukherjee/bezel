#!/bin/bash
OUT=$1; . lab/lib.sh; . lab/desk.sh
defaults read com.apple.universalaccess reduceMotion; defaults write com.apple.universalaccess reduceMotion -bool false; [ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ] && { pkill -f "tool backdrop"; nohup /tmp/tool backdrop /tmp/wall.png >/dev/null 2>&1 & sleep 1; }
say settings window; for id in $(ps ax -o pid=,comm= | grep -i replay | cut -d" " -f1); do kill $id; done 2>/dev/null
defaults delete $ID 2>/dev/null
key onboarded -bool true; key welcomeDone -bool true; key newsRead -int 4; key windowGestures -bool true
rules; key holdBottomRight keepAwake; key cornerBottomLeft switchOutput
for mode in 1 0; do
  dark $mode; n=$([ $mode = 1 ] && echo dark || echo light)
  start
  do_ settings trackpad; sleep 1; window $n-trackpad
  [ $mode = 1 ] && { do_ press right 20 52 0.4; window $n-trackpad-live; do_ lift; }
  click 322 103; window $n-corner
  for p in apps windows feel general about; do do_ settings $p; sleep 0.7; window $n-$p; [ $p = apps ] && { click 237 142; window $n-apps-open; }; done
done
dark 1; key newsRead -int 0; start; do_ settings trackpad; sleep 1; window dark-news
key welcomeDone -bool false; start; do_ settings trackpad; sleep 1; window dark-welcome
key welcomeDone -bool true; key newsRead -int 4; do_ menu; sleep 1; screencapture -x $OUT/menu-dark.png; dark 0
grep -v ^done /tmp/replay.log | head
say on screen
key levelDisplay -int 1; start
vol() { osascript -e 'get volume settings'; }
osascript -e 'set volume output volume 30'; vol
do_ press right 20 40 0.5; sleep 0.2; screencapture -x $OUT/hud-right.png; vol; do_ lift
sleep 1.6; do_ press left 60 40 0.4; sleep 1.6; screencapture -x $OUT/held.png; sleep 0.2; screencapture -x $OUT/hud-left.png; do_ lift
sleep 1.6; do_ press bottom 40 70 0.4; screencapture -x $OUT/hud-bottom.png; do_ lift
sleep 2.2; do_ hold bottomRight 0.6; sleep 0.2; screencapture -x $OUT/hud-top.png
pmset -g assertions | grep -i "Kept awake"
if [ -f lab/film-now ]; then
  sleep 2; rm -f /tmp/film.mov; osascript -e 'set volume output volume 20'; screencapture -x -V 11 /tmp/film.mov & sleep 1.6
  do_ press right 14 44 1.0; do_ press right 44 26 0.8; do_ lift; sleep 1.4
  do_ press left 60 36 0.8; do_ lift; sleep 1.2; do_ slide bottom 40 70 0.4; wait $!
  ls -l /tmp/film.mov && avconvert -p Preset1920x1080 -s /tmp/film.mov -o $OUT/film.mp4 --replace 2>&1 | tail -1; ls -l $OUT/film.mp4
fi
key levelDisplay -int 0; start; do_ hold bottomRight 0.6; sleep 0.2; screencapture -x $OUT/pill.png
sleep 1; do_ menu; sleep 1; screencapture -x $OUT/menu.png
stop
publish shot
if [ -f lab/film-now ]; then VERSION=0.4.0 BUILD=7 scripts/make-dmg.sh 2>&1 | tail -2; cp build/*.dmg $OUT/ && publish shot; fi
bash lab/checks.sh $OUT

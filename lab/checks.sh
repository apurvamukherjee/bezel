#!/bin/bash
# Plays touches through the real app and looks at what changed on the Mac.
OUT=$1; . lab/lib.sh
ok() { if [ "$2" = yes ]; then echo "PASS  $1  ($3)"; else echo "FAIL  $1  ($3)"; fi; }
out() { osascript -e 'output volume of (get volume settings)'; }
in_() { osascript -e 'input volume of (get volume settings)'; }
between() { [ "$1" -ge "$2" ] && [ "$1" -le "$3" ] && echo yes || echo no; }
fresh() { defaults delete $ID 2>/dev/null; key onboarded -bool true; key welcomeDone -bool true; key newsRead -int 4; }
frame() { /tmp/windows TextEdit | awk '$2==0 && $5=="on" {print $3, $4; exit}'; }

say checks
fresh; key levelDisplay -int 1; osascript -e 'set volume output volume 30'
start; do_ slide right 20 40 0.4; sleep 0.4; v=$(out); ok "right edge raises the volume" $(between $v 60 72) "30 to $v"
do_ slide right 40 20 0.4; sleep 0.4; v=$(out); ok "and lowers it" $(between $v 24 36) "back to $v"
do_ slide right 10 80 0.5; sleep 0.4; v=$(out); ok "it reaches 100" $(between $v 100 100) "$v"
do_ slide right 80 5 0.5; do_ slide right 80 5 0.5; sleep 0.4; v=$(out); ok "it reaches 0" $(between $v 0 0) "$v"

fresh; key levelDisplay -int 1; key jobLeft microphone; key reversedEdges -int 1; osascript -e 'set volume input volume 50'
start; do_ slide left 40 20 0.4; sleep 0.4; v=$(in_); ok "microphone job, reversed: sliding down raises it" $(between $v 78 95) "50 to $v"
fresh; key cornerTopRight muteMic; key levelDisplay -int 1; osascript -e 'set volume input volume 60'
start; do_ tap topRight 2; sleep 0.5; v=$(in_); muted=$(/tmp/tool muted); screencapture -x $OUT/hud-mic.png
do_ tap topRight 2; sleep 0.5; w=$(in_); ok "mute microphone, and back" $([ "$v" = 60 ] && [ "$w" = 60 ] && [ "$muted" = 1 ] && [ "$(/tmp/tool muted)" = 0 ] && echo yes || echo no) "muted $muted, then $(/tmp/tool muted); level $w"

fresh; key levelDisplay -int 1; defaults write $ID appRules -dict com.apple.Safari '{right=nothing;left=volume;}' com.apple.Terminal '{rests=yes;}'
osascript -e 'set volume output volume 50'; start
do_ front com.apple.Terminal; do_ slide right 20 40 0.3; sleep 0.3; v=$(out); ok "an app that rests" $(between $v 49 51) "$v"
do_ front com.apple.Safari; do_ slide right 20 40 0.3; sleep 0.3; v=$(out); ok "an edge switched off in one app" $(between $v 49 51) "$v"
do_ slide left 20 40 0.3; sleep 0.3; v=$(out); ok "another job in one app" $(between $v 80 92) "$v"
do_ front com.apple.Notes; do_ slide right 40 20 0.3; sleep 0.3; w=$(out); ok "everywhere else as usual" $(between $w 44 56) "$v to $w"

fresh; key levelDisplay -int 1; key pausedUntil -int $(( $(date +%s) - 978307200 + 7 )); osascript -e 'set volume output volume 50'
start; do_ slide right 20 40 0.3; sleep 0.3; v=$(out); ok "a pause outlives a restart" $(between $v 49 51) "$v"
sleep 6; do_ slide right 20 40 0.3; sleep 0.3; v=$(out); defaults read $ID pausedUntil 2>&1 | tail -1; ok "and ends by itself" $(between $v 80 92) "$v"

fresh; key settingsVersion -int 0; key swapSides -bool true; key edgeTop -bool false; key bottomApps -bool true; key reverseSwipe -bool true; key excludedApps -array com.example.a
start; r="$(defaults read $ID jobRight) $(defaults read $ID jobLeft) $(defaults read $ID jobTop) $(defaults read $ID jobBottom) $(defaults read $ID reversedEdges) $(defaults read $ID appRules | tr -d ' \n')"
ok "0.3 preferences carried over" $([ "$r" = 'brightness volume nothing apps 8 {"com.example.a"={rests=yes;};}' ] && echo yes || echo no) "$r"

fresh; key holdTopLeft darkMode; /tmp/tool dark 0; start; do_ hold topLeft 0.7; sleep 1; v=$(defaults read -g AppleInterfaceStyle 2>/dev/null)
ok "holding a corner switches to Dark" $([ "$v" = Dark ] && echo yes || echo no) "${v:-Light}"; /tmp/tool dark 0
fresh; key holdTopLeft darkMode; start; do_ hold topLeft 0.3; sleep 0.6; v=$(defaults read -g AppleInterfaceStyle 2>/dev/null)
ok "a short touch there does nothing" $([ -z "$v" ] && echo yes || echo no) "${v:-Light}"

fresh; start; do_ settings general; sleep 1; a=$(/tmp/windows Bezel | awk '$2==0 && $5=="on"' | wc -l | xargs); osascript -e 'tell application "System Events" to keystroke "w" using command down'; sleep 1
b=$(/tmp/windows Bezel | awk '$2==0 && $5=="on"' | wc -l | xargs); ok "cmd-W closes the settings window" $([ "$a" = 1 ] && [ "$b" = 0 ] && echo yes || echo no) "$a window, then $b"

open -a TextEdit; sleep 3; osascript -e 'tell application "System Events" to keystroke "n" using command down' ; sleep 1
fresh; key jobRight "keys:cmd+13,cmd+45"; key cornerBottomLeft leftHalf; key cornerBottomRight fillWindow; key windowGestures -bool true
count() { /tmp/windows TextEdit | awk '$2==0 && $5=="on"' | wc -l | xargs; }
start; open -a TextEdit; sleep 1; a=$(count); do_ slide right 30 38 0.4; sleep 1.2; b=$(count); ok "own keys: cmd-N opens windows in TextEdit" $([ "$b" -gt "$a" ] && echo yes || echo no) "$a then $b windows"
do_ slide right 38 30 0.4; sleep 1.2; c=$(count); ok "own keys the other way: cmd-W closes them" $([ "$c" -lt "$b" ] && echo yes || echo no) "$b then $c"
do_ tap bottomRight 2; sleep 0.8; f=$(frame); do_ tap bottomLeft 2; sleep 0.8; h=$(frame); echo "      fill $f   half $h"
ok "corners fill and halve the window in front" $(python3 -c "
f='$f'.split(); h='$h'.split()
fw=int(f[0].split('x')[0]); hw=int(h[0].split('x')[0]); print('yes' if abs(hw*2-fw)<=4 and h[1].startswith('0,') else 'no')" 2>/dev/null || echo no) "$f / $h"
set -- $(frame); w=${1%x*}; x=${2%,*}; y=${2#*,}
do_ pointer $((x + w - 60)) $((y + 12)); sleep 0.3; do_ drag 20 0; sleep 0.3; screencapture -x $OUT/snap.png; do_ lift; sleep 0.8; r=$(frame)
ok "a title-bar swipe moves it to the right half" $([ "${r##* }" != "0,${y}" ] && [ "$r" != "$h" ] && echo yes || echo no) "$h to $r"
osascript -e 'quit app "TextEdit" saving no' 2>/dev/null; pkill -x TextEdit
stop

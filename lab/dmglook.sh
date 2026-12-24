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
shot /tmp/old.dmg old
shot /tmp/release/build/Bezel-0.4.0.dmg new

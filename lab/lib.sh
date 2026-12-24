# Shared by the check scripts.
ROOT=$PWD; ID=com.apurvamukherjee.bezel
APP=$ROOT/build/Bezel.app; RAPP=$ROOT/build/Bezel-replay.app
say() { echo; echo "=== $* ($SECONDS s)"; }
grant() { # lets the build being checked press keys, on this throwaway machine only
  local db="/Library/Application Support/com.apple.TCC/TCC.db"
  sudo sqlite3 "$db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier_type,indirect_object_identifier,flags) VALUES('kTCCServiceAccessibility','$ID',0,2,4,1,0,'UNUSED',0);" && echo "granted"
}
start() { # start [args]: runs the replay build with a pipe to it
  stop; rm -f /tmp/in /tmp/replay.log; mkfifo /tmp/in; exec 3<>/tmp/in; : > /tmp/replay.log
  "$RAPP/Contents/MacOS/Bezel" --replay </tmp/in >/tmp/replay.log 2>&1 &
  PID=$!; sent=0; sleep 2
}
stop() { [ -n "${PID:-}" ] && kill $PID 2>/dev/null; pkill -x Bezel 2>/dev/null; sleep 0.6; PID=; }
do_() { # one replay command, waited for
  echo "$*" >&3; sent=$((sent+1))
  for _ in $(seq 200); do [ "$(grep -c '^done' /tmp/replay.log)" -ge $sent ] && return; sleep 0.03; done
  echo "timed out: $*"
}
key() { defaults write $ID "$@"; }
window() { # window <file>: the settings window, with its shadow
  local id=$(/tmp/windows Bezel | awk '$2==0 && $5=="on" {print $1; exit}')
  [ -n "$id" ] && screencapture -x -l"$id" "$OUT/$1.png" || { echo "no window for $1"; /tmp/windows Bezel; }
}
area() { screencapture -x -R"$2" "$OUT/$1.png"; }
dark() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1" || echo "no appearance switch"; sleep 1; }
rules() { defaults write $ID appRules -dict com.apple.Safari '{left=undo;bottom=apps;}' com.apple.dt.Xcode '{top=tabs;bottom="keys:cmd+33,cmd+30";}' com.apple.Terminal '{rests=yes;}'; }
publish() { # publish <stage>: pushes what there is so far
  echo "$1" > $OUT/stage; git rev-parse HEAD > $OUT/commit
  cp /tmp/build.txt /tmp/test.txt $OUT/ 2>/dev/null
  rm -rf /tmp/lab-part; mkdir /tmp/lab-part
  ( cd /tmp/lab-part && git init -q && cp -R $OUT/. . && git add -A && git -c user.name="Apurva Mukherjee" -c user.email="apurvan.337@gmail.com" commit -qm "check output" \
    && git push -qf "https://x-access-token:${GH_TOKEN:-}@github.com/$GITHUB_REPOSITORY" "HEAD:refs/heads/$OUT_BRANCH" )
}

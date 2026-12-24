#!/bin/bash
# $1: output folder. Steps after a failed build are skipped.
OUT=$1; ROOT=$PWD
. lab/lib.sh
# Nothing here should take long; whatever is stuck after this is ended, and what there is gets sent.
mine=$(git rev-parse HEAD)
( for _ in $(seq 40); do sleep 8
    new=$(git ls-remote origin refs/heads/check/app | cut -f1)
    [ -n "$new" ] && [ "$new" != "$mine" ] && { echo "=== a newer push is waiting"; break; }
  done
  echo "=== stopped"; pkill -P $$; pkill -x osascript; pkill -x Bezel ) & DOG=$!
trap 'kill $DOG 2>/dev/null' EXIT

if [ ! -f /tmp/probed ]; then
  touch /tmp/probed
  { sw_vers; xcodebuild -version; swift --version; sysctl -n machdep.cpu.brand_string hw.model hw.ncpu; csrutil status; id
    swiftc -O lab/windows.swift -o /tmp/windows; swiftc lab/probe.swift -o /tmp/probe && /tmp/probe
    system_profiler SPDisplaysDataType SPAudioDataType | head -60
    sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" ".schema access" "select service,client,client_type,auth_value from access" | head -70
  } > /tmp/probe.txt 2>&1
fi
cp /tmp/probe.txt $OUT/
cmp -s lab/tool.swift /tmp/tool.swift || { cp lab/tool.swift /tmp/tool.swift; swiftc -O /tmp/tool.swift -o /tmp/tool; }

if [ -f lab/dmglook-now ]; then bash lab/dmglook.sh $OUT; exit; fi
if [ -f lab/release-now ]; then bash lab/release.sh $OUT; exit; fi

say build
mkdir -p .build; [ -d /tmp/replay-build ] && mv /tmp/replay-build .build/replay
VERSION=0.4.0 BUILD=7 REPLAY=1 scripts/build-app.sh > /tmp/build.txt 2>&1
code=$?
if [ $code != 0 ]; then grep -E "error|warning:" /tmp/build.txt | sed "s#$ROOT/##" | sort -u | head -80; echo; grep -A6 "error:" /tmp/build.txt | sed "s#$ROOT/##" | head -260; exit 1; fi
grep -E "warning:" /tmp/build.txt | sort -u | head -20
tail -1 /tmp/build.txt
echo; publish built

say lint and tests
( command -v swiftlint >/dev/null || brew install -q swiftlint >/dev/null 2>&1; swiftlint lint --strict --quiet 2>&1 | sed "s#$ROOT/##" | head -60 ) > /tmp/lint.txt & LINT=$!
swift test -c release > /tmp/test.txt 2>&1; echo "tests exit $?"
grep -E "✘|error|recorded an issue|Test run" /tmp/test.txt | head -40
wait $LINT; cat /tmp/lint.txt

publish tested
if [ -f lab/posters-now ]; then bash lab/posters.sh $OUT; elif [ -f lab/measure-now ]; then say measure; bash lab/measure.sh $OUT; else bash lab/after.sh $OUT; fi

#!/bin/bash
# Idle cost and per-frame cost of what is on main and of this branch, both as release builds.
OUT=$1; . lab/lib.sh
bench_build() { # bench_build <folder>
  ( cd "$1" && cp $ROOT/lab/bench.swift Sources/Bezel/Bench.swift && cp Sources/Bezel/main.swift /tmp/main.keep \
    && { echo 'import AppKit'; echo 'if CommandLine.arguments.contains("--bench") { Bench.run(); exit(0) }'; grep -v '^import AppKit' /tmp/main.keep; } > Sources/Bezel/main.swift
    swift build -c release --scratch-path .build/bench 2>&1 | grep -E "error|Compiling|Build" | tail -3
    cp /tmp/main.keep Sources/Bezel/main.swift; rm Sources/Bezel/Bench.swift )
}
idle() { # idle <name> <app>
  pkill -x Bezel; sleep 1; "$2/Contents/MacOS/Bezel" >/dev/null 2>&1 & sleep 8
  local pid=$(pgrep -x Bezel | head -1)
  top -l 2 -s 30 -pid "$pid" -stats pid,cpu,idlew,power,mem | tail -1 | awk -v n="$1" '{print "idle " n ": cpu " $2 " %, wake-ups in 30 s " $3 ", power " $4 ", memory " $5}'
  echo "footprint $1: $(footprint "$pid" 2>/dev/null | grep -E 'phys_footprint:' | head -1 | xargs)"
  ps -o time= -p "$pid" | xargs echo "cpu time since launch $1:"
  kill "$pid"; sleep 1
}
defaults delete $ID 2>/dev/null; key onboarded -bool true; key welcomeDone -bool true; key newsRead -int 4
if [ ! -d /tmp/base ]; then
  git fetch -q --depth 1 origin main && git worktree add -f /tmp/base FETCH_HEAD >/dev/null 2>&1
  ( cd /tmp/base && scripts/build-app.sh 2>&1 | tail -1 ); bench_build /tmp/base
  idle main /tmp/base/build/Bezel.app > /tmp/base.txt; /tmp/base/.build/bench/release/Bezel --bench | sed 's/^/main: /' >> /tmp/base.txt
fi
( sleep 80; echo "dmg took too long"; pkill osascript ) & W=$!; VERSION=0.4.0 BUILD=7 scripts/make-dmg.sh 2>&1 | tail -3; kill $W 2>/dev/null
ls -l build/*.dmg && cp build/*.dmg $OUT/ && publish dmg
VERSION=0.4.0 BUILD=7 scripts/build-app.sh 2>&1 | tail -1; bench_build $ROOT
cat /tmp/base.txt
idle branch $APP; .build/bench/release/Bezel --bench | sed 's/^/branch: /'
ls -l /tmp/base/build/Bezel.app/Contents/MacOS/Bezel $APP/Contents/MacOS/Bezel | awk '{print $5, $9}'

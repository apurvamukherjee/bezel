#!/bin/bash
# $1: output folder. Steps after a failed build are skipped.
OUT=$1; ROOT=$PWD
say() { echo; echo "=== $* ($SECONDS s)"; }

if [ ! -f /tmp/probed ]; then
  touch /tmp/probed
  { sw_vers; xcodebuild -version; swift --version; sysctl -n machdep.cpu.brand_string hw.model hw.ncpu; csrutil status; id
    swiftc -O lab/windows.swift -o /tmp/windows; swiftc lab/probe.swift -o /tmp/probe && /tmp/probe
    system_profiler SPDisplaysDataType SPAudioDataType | head -60
    sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "select service,client,client_type,auth_value from access" | head -60
  } > /tmp/probe.txt 2>&1
fi
cp /tmp/probe.txt $OUT/

say build
swift build -c release --arch arm64 -Xswiftc -DREPLAY --scratch-path /tmp/build-replay > /tmp/build.txt 2>&1
if [ $? != 0 ]; then grep -E "error|warning:" /tmp/build.txt | sort -u | head -80; echo; grep -A6 "error:" /tmp/build.txt | head -260; exit 1; fi
grep -E "warning:" /tmp/build.txt | sort -u | head -20

say lint and tests
( command -v swiftlint >/dev/null || brew install -q swiftlint >/dev/null 2>&1; swiftlint lint --strict --quiet 2>&1 | sed "s#$ROOT/##" | head -60 ) > /tmp/lint.txt &
swift test -c release > /tmp/test.txt 2>&1; echo "tests exit $?"
grep -E "✘|error|recorded an issue|Test run" /tmp/test.txt | head -40
wait; cat /tmp/lint.txt

[ -f lab/after.sh ] && bash lab/after.sh $OUT

#!/bin/sh
# Measures a running Bezel against the idle budget in PLAN.md §4: CPU, wake-ups and memory.
#   scripts/measure-idle.sh [seconds]    default 600; leave the trackpad alone meanwhile
set -eu
WATCH="${1:-600}"
PID="$(pgrep -x Bezel || true)"
[ -n "$PID" ] || { echo "Bezel is not running"; exit 1; }

echo "watching Bezel ($PID) for $WATCH s"
top -l 2 -s "$WATCH" -pid "$PID" -stats pid,cpu,idlew,mem | tail -1 | {
    read -r _ CPU IDLEW MEM
    echo "cpu $CPU %   wake-ups $IDLEW   memory $MEM"
}
footprint "$PID" 2>/dev/null | grep -E "phys_footprint:" | head -1 || true

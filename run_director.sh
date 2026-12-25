#!/bin/bash
# usage: ./run_director.sh [extra user args...]   e.g. --until=05_hall_perfect_lie ; aborts on the first script error
cd "$(dirname "$0")"
./check.sh | grep -q "SCRIPT ERROR\|Parse Error" && { ./check.sh; exit 1; }
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
LOG=/tmp/director_$$.log
timeout ${DTIME:-900} xvfb-run -a -s "-screen 0 1440x900x24" godot --path . --resolution 1440x900 --rendering-driver vulkan -- --director --high "$@" > $LOG 2>&1 &
PID=$!
while kill -0 $PID 2>/dev/null; do
  if grep -q "SCRIPT ERROR" $LOG; then sleep 1; pkill -f "godot --path . --resolution 1440x900" ; break; fi
  sleep 2
done
grep -v "^$" $LOG | grep -iv "leaked\|^   at:\|^\s*\[[0-9]\]\|GDScript backtrace\|Pages in use\|resources still in use\|RID allocations"

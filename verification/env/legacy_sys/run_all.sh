#!/bin/sh
# Full system regression: every configuration of list.txt (with Verilator line/toggle coverage), then the mutation runs.
D="$(cd "$(dirname "$0")/../../.." && pwd)"/verification/sys
sh $D/run_sys.sh $D/list.txt coverage
sh $D/mut/run_mut.sh
echo ALLDONE > $D/logs/all_done.flag

#!/bin/sh
# Full system regression: every configuration of list.txt (with Verilator line/toggle coverage), then the mutation runs.
D=/c/HQuan/002_LEGACY/003_LEGACY_IPDesign/015_I2C/verification/sys
sh $D/run_sys.sh $D/list.txt coverage
sh $D/mut/run_mut.sh
echo ALLDONE > $D/logs/all_done.flag

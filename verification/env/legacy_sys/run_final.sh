#!/bin/sh
# Final regression: gate-level subset, system suite with coverage, mutation runs, formal checks (miter, FSM default branches),
# metastability-model run, feature/inventory check, then the full core suite on Verilator (baseline and modified).
D=/c/HQuan/002_LEGACY/003_LEGACY_IPDesign/015_I2C/verification
PY=/c/Users/PC/AppData/Local/Programs/Python/Python312/python.exe
rm -rf $D/sys/logs/cov $D/sys/logs/annot_line $D/sys/mut/logs
sh $D/gate/run_gate.sh
sh $D/sys/run_sys.sh $D/sys/list.txt coverage
sh $D/sys/mut/run_mut.sh
sh $D/sys/formal/run_formal.sh
$PY $D/sys/formal/gen_default_proof.py
sh $D/meta/run_meta.sh
$PY $D/sys/feature_matrix.py
sh $D/run_verilator.sh
echo done > $D/sys/logs/final_done.flag

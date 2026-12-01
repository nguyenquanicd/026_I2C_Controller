#!/bin/sh
# usage: run_verilator.sh
# Builds and runs every test of logs/verilator/list.txt (name kind DEFINE per line, derived from tests.json)
# with Verilator on the REAL RTL: baseline = work/lint_baseline (task-start snapshot),
# modified = work/lint_modified (copy of logical/*.sv).
# Link recipe from VLSIT_OPEN_IP_CORE/016_CAN_Controller/verification/sys/build_sys.sh (the ABI flag is required).
ROOT=/c/HQuan/002_LEGACY/003_LEGACY_IPDesign/015_I2C
export PATH="/c/Users/PC/Tools/msys64/ucrt64/bin:/c/Users/PC/Tools/msys64/usr/bin:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
export VERILATOR_ROOT=C:/Tools/oss-cad-suite/share/verilator
OUT=$ROOT/verification/logs/verilator
for f in $ROOT/logical/*.sv; do
  b=$(basename $f)
  cmp -s $f $ROOT/work/lint_modified/$b || echo "WARNING: lint_modified/$b differs from logical/$b"
done
[ -z "$1" ] && : > $OUT/summary.txt
while read name kind def; do
  line="$name $kind"
  for tree in baseline modified; do
    dir=$ROOT/work/lint_$tree
    mdir=$OUT/obj_${tree}_$name
    rm -rf $mdir
    verilator_bin.exe --binary --timing -Wno-fatal -Wno-lint -Wno-style -j 0 --top-module tb_i2c --Mdir $mdir -D$def \
      -MAKEFLAGS PYTHON3=C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 \
      -I$dir $dir/*.sv $ROOT/verification/tests/tb_i2c.sv > $OUT/${tree}_$name.build.log 2>&1
    if [ -f $mdir/Vtb_i2c.exe ]; then
      $mdir/Vtb_i2c.exe > $OUT/${tree}_$name.run.log 2>&1
      rc=$?
      p=$(grep -c "TB_RESULT: PASS" $OUT/${tree}_$name.run.log)
      f=$(grep -c "TB_RESULT: FAIL" $OUT/${tree}_$name.run.log)
      line="$line | $tree pass=$p fail=$f rc=$rc"
    else
      line="$line | $tree BUILD-FAILED"
    fi
    rm -rf $mdir
  done
  echo "$line" >> $OUT/summary.txt
done < ${1:-$OUT/list.txt}
[ -z "$1" ] && echo ALLDONE >> $OUT/summary.txt

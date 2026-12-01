#!/bin/sh
# usage: run_sys.sh [list-file] [coverage]
# System-level run: m_legacy_i2c_wrap (apb_i2c + DMA CDC + misc) from the REAL RTL in logical/ (modified only), Verilator.
# list-file lines: <test name> <comma separated defines>; default list.txt of this folder.
# With the word "coverage" as 2nd argument, each build uses --coverage and the .dat files are merged in logs/cov.
ROOT=/c/HQuan/002_LEGACY/003_LEGACY_IPDesign/015_I2C
D=$ROOT/verification/sys
export PATH="/c/Users/PC/Tools/msys64/ucrt64/bin:/c/Users/PC/Tools/msys64/usr/bin:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
export VERILATOR_ROOT=C:/Tools/oss-cad-suite/share/verilator
LIST=${1:-$D/list.txt}
COV=$2
OUT=$D/logs
mkdir -p $OUT $OUT/cov
SUM=$OUT/summary.txt
[ "$LIST" = "$D/list.txt" ] && : > $SUM
while read name defs; do
  [ -z "$name" ] && continue
  dflags=""
  for d in $(echo $defs | tr ',' ' '); do dflags="$dflags -D$d"; done
  mdir=$OUT/obj_$name
  rm -rf $mdir
  covflags=""
  [ "$COV" = "coverage" ] && covflags="--coverage-line --coverage-toggle"
  verilator_bin.exe --binary --timing -Wno-fatal -Wno-lint -Wno-style -j 0 --top-module tb_sys --Mdir $mdir $dflags $covflags \
    -MAKEFLAGS PYTHON3=C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 \
    -I$ROOT/logical $ROOT/logical/*.sv $D/tb_sys.sv > $OUT/$name.build.log 2>&1
  if [ -f $mdir/Vtb_sys.exe ]; then
    ( cd $mdir && ./Vtb_sys.exe > $OUT/$name.run.log 2>&1 ); rc=$?
    p=$(grep -c "TB_RESULT: PASS" $OUT/$name.run.log)
    f=$(grep -c "TB_RESULT: FAIL" $OUT/$name.run.log)
    [ "$COV" = "coverage" ] && [ -f $mdir/coverage.dat ] && cp $mdir/coverage.dat $OUT/cov/$name.dat
    echo "$name | pass=$p fail=$f rc=$rc" >> $SUM
  else
    echo "$name | BUILD-FAILED" >> $SUM
  fi
  rm -rf $mdir
done < $LIST
echo ALLDONE >> $SUM

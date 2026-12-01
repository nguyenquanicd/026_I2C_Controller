#!/bin/sh
# Metastability-model simulation: the system tests that use the DMA handshake run with the simulation-only copy of
# m_legacy_i2c_dma_cdc.sv (random resolution of the first synchronizer flops) and the real RTL of every other module.
# list line: <name> <defines>; the seed and the aperture are macros META_SEED and META_APERTURE_PS.
D=/c/HQuan/002_LEGACY/003_LEGACY_IPDesign/015_I2C/verification
export PATH="/c/Users/PC/Tools/msys64/ucrt64/bin:/c/Users/PC/Tools/msys64/usr/bin:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
export VERILATOR_ROOT=C:/Tools/oss-cad-suite/share/verilator
L=$D/../logical
cd $D/meta
/c/Users/PC/AppData/Local/Programs/Python/Python312/python.exe make_meta_cdc.py > /dev/null
mkdir -p logs
[ -z "$1" ] && : > summary.txt
FILES=""
for f in $L/*.sv; do b=$(basename $f); [ "$b" = "m_legacy_i2c_dma_cdc.sv" ] && continue; FILES="$FILES $f"; done
while read name defs; do
  [ -z "$name" ] && continue
  dflags=""
  for d in $(echo $defs | tr ',' ' '); do dflags="$dflags -D$d"; done
  mdir=$D/meta/obj_$name
  rm -rf $mdir
  verilator_bin.exe --binary --timing -Wno-fatal -Wno-lint -Wno-style -j 0 --top-module tb_sys --Mdir $mdir $dflags -I$L \
    -MAKEFLAGS PYTHON3=C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 \
    $FILES $D/meta/m_legacy_i2c_dma_cdc_meta.sv $D/sys/tb_sys.sv > logs/$name.build.log 2>&1
  if [ -f $mdir/Vtb_sys.exe ]; then
    ( cd $mdir && ./Vtb_sys.exe > $D/meta/logs/$name.run.log 2>&1 ); rc=$?
    p=$(grep -c "TB_RESULT: PASS" logs/$name.run.log); f=$(grep -c "TB_RESULT: FAIL" logs/$name.run.log)
    h=$(grep "META_HITS" logs/$name.run.log | awk '{for(i=2;i<=NF;i++){split($i,a,"="); s+=a[2]}} END{print s+0}')
    echo "$name | pass=$p fail=$f rc=$rc | metastable resolutions to the old value: $h" >> summary.txt
  else
    echo "$name | BUILD-FAILED" >> summary.txt
  fi
  rm -rf $mdir
done < ${1:-$D/meta/list.txt}
[ -z "$1" ] && echo ALLDONE >> summary.txt

#!/bin/sh
# Zero-delay gate-level simulation: the wrapper is synthesized and flattened by yosys (generic gates and flip-flops, no
# timing), then the system testbench runs on the netlist (hierarchical monitors off, macro GATE).
D=/c/HQuan/002_LEGACY/003_LEGACY_IPDesign/015_I2C/verification
export PATH="/c/Users/PC/Tools/msys64/ucrt64/bin:/c/Users/PC/Tools/msys64/usr/bin:/c/Tools/oss-cad-suite/bin:/c/Tools/oss-cad-suite/lib:$PATH"
export VERILATOR_ROOT=C:/Tools/oss-cad-suite/share/verilator
L=$D/../logical
cd $D/gate
yosys -q -l synth.log -p "read_verilog -sv -I $L $L/apb_i2c.sv $L/i2c_input_filter.sv $L/i2c_master_bit_ctrl.sv $L/i2c_master_byte_ctrl.sv $L/i2c_slave_ctrl.sv $L/i2c_ufm_ctrl.sv $L/m_legacy_i2c_dma_cdc.sv $L/m_legacy_i2c_misc.sv $L/m_legacy_i2c_wrap.sv; hierarchy -top m_legacy_i2c_wrap; synth -top m_legacy_i2c_wrap -flatten; opt_clean -purge; write_verilog -noattr gl_wrap.v" > /dev/null 2>&1
[ -z "$1" ] && : > summary.txt
mkdir -p logs
while read name defs; do
  [ -z "$name" ] && continue
  dflags="-DGATE"
  for d in $(echo $defs | tr ',' ' '); do dflags="$dflags -D$d"; done
  mdir=$D/gate/obj_$name
  rm -rf $mdir
  verilator_bin.exe --binary --timing -Wno-fatal -Wno-lint -Wno-style -j 0 --top-module tb_sys --Mdir $mdir $dflags \
    -MAKEFLAGS PYTHON3=C:/Users/PC/AppData/Local/Programs/Python/Python312/python.exe -CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0 \
    $D/gate/gl_wrap.v $D/sys/tb_sys.sv > logs/$name.build.log 2>&1
  if [ -f $mdir/Vtb_sys.exe ]; then
    ( cd $mdir && ./Vtb_sys.exe > $D/gate/logs/$name.run.log 2>&1 ); rc=$?
    p=$(grep -c "TB_RESULT: PASS" logs/$name.run.log); f=$(grep -c "TB_RESULT: FAIL" logs/$name.run.log)
    echo "$name | pass=$p fail=$f rc=$rc" >> summary.txt
  else
    echo "$name | BUILD-FAILED" >> summary.txt
  fi
  rm -rf $mdir
done < ${1:-$D/gate/list.txt}
[ -z "$1" ] && echo ALLDONE >> summary.txt

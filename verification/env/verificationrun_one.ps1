param($Rtl,$Def)
$p="C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C\verification"
$env:PATH="C:\Tools\oss-cad-suite\bin;C:\Tools\oss-cad-suite\lib;"+$env:PATH
$files=Get-ChildItem "$p\sim_$Rtl\*.sv" | ForEach-Object { $_.FullName }
iverilog -g2012 -s tb_i2c "-D$Def" -o "$p\tmp\$Rtl.$Def.vvp" @files "$p\tests\tb_i2c.sv" 2>&1 | Select-String -NotMatch "sorry"
vvp "$p\tmp\$Rtl.$Def.vvp" 2>&1 | Select-String "TB_RESULT|TB_DONE"

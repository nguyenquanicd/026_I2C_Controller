  // Bit times in core cycles, in the field order of the workbook
  task automatic set_tm(input int lo, hi, ssu, shd, psu, bf, dsu, dhd);
    wr(TMSCL, (hi << 16) | lo); wr(TMSTA, (ssu << 16) | shd); wr(TMSTO, (bf << 16) | psu); wr(TMSDA, (dsu << 16) | dhd);
  endtask
  task automatic set_hs(input int hi, lo, dsu, dhd, cond);
    wr(TMHSC, (hi << 16) | lo); wr(TMHSD, (dsu << 24) | (dhd << 16) | cond);
  endtask

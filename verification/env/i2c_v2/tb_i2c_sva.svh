  // Protocol assertions with hit counters. A(n, group, name, antecedent, consequent) is checked at the sampling edge of the caller.
  localparam int N_A = 49;
  int a_hit[N_A], a_err[N_A]; string a_nm[N_A]; int a_total = 0;
  function automatic void A(input int n, input string nm, input bit ante, input bit cons);
    a_nm[n] = nm;
    if (ante) begin
      a_hit[n]++;
      a_chk: assert (cons) else begin a_err[n]++; n_err++; if (a_err[n] < 4) $display("FAIL assertion %0d %s @%0t in %s", n, nm, $time, tname); end
    end
  endfunction
  // ---- APB, sampled at PCLK (values before the edge)
  logic p_sel = 0, p_en = 0, p_wr = 0, p_rdy = 0; logic [15:0] p_a = 0; logic [31:0] p_wd = 0; logic [3:0] p_st = 0; logic [2:0] p_pr = 0; int p_wait = 0;
  always @(posedge pclk) if (prst_n) begin
    A(0, "APB PSEL and PENABLE are known", 1, !$isunknown({psel, pen}));
    A(1, "APB PENABLE only with PSEL", pen, psel);
    A(2, "APB SETUP lasts one cycle", p_sel && !p_en, psel && pen);
    A(3, "APB PADDR is stable in the transfer", p_sel && !(p_en && p_rdy), pa === p_a);
    A(4, "APB PWRITE is stable in the transfer", p_sel && !(p_en && p_rdy), pwr === p_wr);
    A(5, "APB PWDATA is stable in a write", p_sel && p_wr && !(p_en && p_rdy), pwd === p_wd);
    A(6, "APB PSTRB is stable in the transfer", p_sel && !(p_en && p_rdy), pst === p_st);
    A(7, "APB PPROT is stable in the transfer", p_sel && !(p_en && p_rdy), ppr === p_pr);
    A(8, "APB ACCESS stays until PREADY", p_sel && p_en && !p_rdy, psel && pen);
    A(9, "APB PENABLE falls after the transfer", p_sel && p_en && p_rdy, !pen);
    A(10, "APB PREADY is known in ACCESS", psel && pen, !$isunknown(prdy));
    A(11, "APB PSLVERR is known at the end", psel && pen && prdy, !$isunknown(perr));
    A(12, "APB PRDATA is known at the end of a read", psel && pen && prdy && !pwr, !$isunknown(prd));
    A(13, "APB PSTRB is 0 in a read", psel && !pwr, pst === 0);
    A(14, "APB address is known with PSEL", psel, !$isunknown({pa, pwr, ppr}));
    A(15, "APB write data are known", psel && pwr, !$isunknown({pwd, pst}));
    A(16, "APB PSLVERR is set for an address that is not aligned", psel && pen && prdy && pa[1:0] != 0, perr === 1);
    A(17, "APB transfer ends (wait limit)", psel && pen, p_wait < 4000);
    A(18, "APB PREADYCHK is odd parity", P_APBP != 0, q_r === ~prdy);
    A(19, "APB PSLVERRCHK is odd parity", P_APBP != 0 && psel && pen && prdy, q_e === ~perr);
    A(20, "APB PRDATACHK is odd parity", P_APBP != 0 && psel && pen && prdy && !pwr, q_d === {~^prd[31:24], ~^prd[23:16], ~^prd[15:8], ~^prd[7:0]});
    p_wait = (psel && pen && !prdy) ? p_wait + 1 : 0;
    p_sel = psel; p_en = pen; p_wr = pwr; p_rdy = prdy; p_a = pa; p_wd = pwd; p_st = pst; p_pr = ppr;
  end else begin p_sel = 0; p_en = 0; p_wait = 0; end
  // ---- I2C at the pads, sampled at the core clock
  wire ds = daoe & ~dao, cs = soe & ~so;      // this IP pulls the line low
  logic l_ds = 0, l_cs = 0, l_scl = 1, l_sda = 1, l_scl2 = 1, l_ufm = 0, l_v = 0; int n_ck = 0; bit in_fr = 0; int stb = 0;
  always @(posedge clk) if (rst_n) begin
    A(21, "I2C outputs are known", 1, !$isunknown({so, soe, scs, dao, daoe, aoe, drv, fsel}));
    A(22, "I2C SDA is open-drain", !ufm && daoe, dao === 0);
    A(23, "I2C SCL is open-drain outside the current source", !ufm && soe && !scs, so === 0);
    A(24, "I2C current source only with High-speed", scs, P_HS != 0 && !ufm);
    A(25, "I2C own SDA changes at SCL high only as START or STOP of the controller", l_v && !ufm && (ds != l_ds) && l_scl && l_scl2 && scl && !cs && stb > 1 && tname != "pad monitor" && tname != "lockstep", P_CTRL != 0 && dut.w_ctrl_active);
    A(26, "I2C START of this controller on a free bus or repeated", l_v && !ufm && ds && !l_ds && scl && l_scl && P_CTRL != 0 && !dut.w_tgt_active && stb > 1, sda === 1 || l_sda === 1 || in_fr);
    A(27, "I2C controller pulls SCL low only in a frame or for the recovery", l_v && !ufm && cs && !l_cs && P_TGT == 0, in_fr || !sda || tname == "timeout");
    A(28, "I2C alert output only with the target role", aoe, P_TGT != 0);
    A(29, "I2C interrupt outputs are known", 1, !$isunknown({i_ctl, i_tgt, i_saf}));
    A(30, "I2C DMA requests are known", 1, !$isunknown({d_tx, d_rx, d_ttx, d_trx}));
    A(31, "I2C no controller interrupt without the role", P_CTRL == 0, !i_ctl);
    A(32, "I2C no target interrupt without the role", P_TGT == 0, !i_tgt);
    A(33, "I2C command queue level is not above its depth", 1, dut.w_que_lvl[0] <= P_CD && dut.w_que_lvl[1] <= P_CD);
    A(34, "I2C data queue level is not above its depth", 1, dut.w_que_lvl[2] <= P_DD && dut.w_que_lvl[3] <= P_DD);
    A(35, "I2C clock may stop only when the controller is idle", cidle, !(P_CTRL != 0 && dut.w_ctrl_active) && !cs || wreq || P_WAKE != 0);
    A(36, "I2C wake request only with the option", wreq, P_WAKE != 0);
    l_v = 1; stb = (scl === l_scl) ? stb + 1 : 0; l_scl2 = l_scl; l_scl = scl; l_sda = sda; l_ds = ds; l_cs = cs;
  end else begin
    l_v = 0; stb = 0; in_fr = 0; n_ck = 0;
    A(37, "I2C lines are released in reset", $time > 0, !ds && !cs && !aoe);
  end
  // ---- I2C frame rules at the bus events of this controller
  always @(negedge sda) if (rst_n && scl === 1 && !ufm) begin A(38, "I2C START only after whole bytes", in_fr && ds && P_TGT == 0 && x_sda && bt_sda, n_ck % 9 == 0 || n_ck % 9 == 1); in_fr = 1; n_ck = 0; end
  always @(posedge sda) if (rst_n && scl === 1 && !ufm) begin A(39, "I2C STOP only after whole bytes", in_fr && P_TGT == 0 && x_sda && tname != "timeout" && tname != "arb" && tname != "reset+ratio", n_ck % 9 == 1); in_fr = 0; n_ck = 0; end
  always @(posedge scl) if (rst_n && in_fr) begin n_ck++;
    A(40, "I2C SDA is known at the rising edge of SCL", 1, !$isunknown(sda));
    A(41, "I2C own SDA is stable at the rising edge of SCL", !ufm && l_v, ds === l_ds);
  end
  // ---- relations between the converted interfaces (APB to I2C)
  int n_cmd = 0, n_rsp = 0;
  always @(posedge clk) if (!rst_n) begin n_cmd = 0; n_rsp = 0; end else if (P_CTRL != 0) begin
    if (dut.u_host.reg_push_dly[0]) n_cmd++;
    if (dut.u_host.reg_push_dly[1]) begin n_rsp++; A(42, "APB-I2C no response without a command", 1, n_rsp <= n_cmd); end
    A(43, "APB-I2C START only for a command", l_v && ds && scl && !in_fr && P_TGT == 0 && tname != "timeout", n_cmd > 0);
  end
  // ---- safety build (SVA-013 to SVA-017), sampled at the core clock
`ifdef TB_ASIL
  logic [11:0] l_raw = 0; logic [17:0] l_inj = 0; logic l_open = 0, l_fb = 0, l_mv = 0; logic [2:0] l_sf = 0; logic [1:0] l_rw = 0;
  wire [60:0] w_held = {dut.gen_sfty.u_sfty_bus.reg_acc.code, dut.gen_sfty.u_sfty_bus.reg_acc.addr, dut.gen_sfty.u_sfty_bus.reg_acc.write, dut.gen_sfty.u_sfty_bus.reg_acc.strb, dut.gen_sfty.u_sfty_bus.reg_acc.wdata};
  always @(posedge clk) if (rst_n && dut.w_rst_n_core) begin
    A(44, "SVA-013 no enable in the safe state", &l_sf, !dut.w_scl_oe && !dut.w_sda_oe);
    A(45, "SVA-014 alarm outputs are opposite", l_mv && !rail_flt, ap === ~an);
    A(46, "SVA-015 register block is selected only for a right code", dut.w_csr_psel, w_held[60:53] === crc8(w_held[36] ? w_held[52:0] : {w_held[52:36], 36'd0}, 53));
    A(47, "SVA-016 alarm bits are cleared only by software", l_mv && |(l_raw & ~dut.w_sfty_raw), |l_rw);
    A(48, "SVA-017 no injection without the key or in a frame", l_mv && |(dut.w_inj_use & ~l_inj), l_open && !l_fb);
    alm_seen |= dut.w_sfty_raw;
    l_mv = 1; l_raw = dut.w_sfty_raw; l_inj = dut.w_inj_use; l_open = dut.w_sfty_sts[0]; l_fb = dut.w_frame_busy; l_sf = {l_sf[1:0], dut.w_safe_state};
    l_rw = {l_rw[0], dut.w_csr_psel && dut.w_csr_penable && dut.w_csr_pwrite && dut.w_csr_paddr == 16'h0130};
  end else begin l_mv = 0; l_raw = 0; l_inj = 0; l_sf = 0; l_rw = 0; end
`endif
  function automatic void a_report();
    int n0; n0 = 0;
    for (int i = 0; i < N_A; i++) if (a_hit[i] > 0) begin n0++; a_total += a_hit[i]; end
    $display("ASSERT %0d of %0d fired, %0d hits", n0, N_A, a_total);
    for (int i = 0; i < N_A; i++) $display("AHIT %0d %0d %0d %s", i, a_hit[i], a_err[i], a_nm[i]);
  endfunction

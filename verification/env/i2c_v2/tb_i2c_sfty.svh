  // Safety tests of the builds with P_ASIL 1 and 2 (TEST-028 to TEST-036, TEST-038 to TEST-045). Faults are made with changed flops and with
  // forced nets. The expected results come from sections 6.4, 9 and 11.2.17 of the specification.
  localparam logic [31:0] KEY = 32'h5AFEC0DE;
  localparam int A_CRC='h001, A_EDC='h002, A_ENG='h004, A_PAD='h008, A_WDT='h010, A_SHD='h020, A_HOST='h040, A_WAKE='h080, A_APB='h100, A_REG='h200, A_QPAR='h400, A_FSM='h800;
  bit rail_flt = 0;       // a test holds one alarm output
  logic [31:0] st, fv; logic [11:0] fm;     // status, and the values of forced nets
`define BUS dut.gen_sfty.u_sfty_bus
`define DCL dut.gen_sfty.u_sfty_dcls
`define MON dut.gen_sfty.u_sfty_mon
`define UPSET(P, M) begin @(negedge clk); P = P ^ (M); end
  task automatic cyc(input int n); repeat (n) @(posedge clk); #0.1; endtask
  // Alarm bits, both alarm outputs, and the clear by software
  task automatic alm(input int want, input string s);
    logic [31:0] q; cyc(12); eq(ap, want != 0, {s, " alarm output p"}); eq(an, want == 0, {s, " alarm output n"});
    rd(SFRAW, q); eq(q, want, {s, " alarm bits"}); rd(SFSTS, st); eq(st[5:4], (want != 0) ? 1 : 2, {s, " rails in the status"});
    eq(st[3], (want & (A_ENG | A_PAD | A_WDT | A_HOST)) != 0, {s, " safe state"});
  endtask
  task automatic alm_clr(); wr(SFRAW, '1); cyc(12); exp_rd(SFRAW, 0, "alarm bits cleared"); eq({ap, an}, 1, "alarm outputs back"); wr(SRAW, '1); endtask
  task automatic act_clr(); wr(ACT, 'h3F2); poll(ACT, 'h3FF, 0, 1e5, "clear and resume"); wr(RAW, '1); wr(TRAW, '1); #6000; endtask
  // Loopback of both roles, own address 0x33
  task automatic lb_on(); fast(); wr(TOLOW, (3 << 16) | 1000); wr(TADDR, 32'h8000_0033); wr(CFG, 32'h140); on(32'h143); endtask
  task automatic rsp(output logic [31:0] q); realtime t0; t0 = $realtime; do rd(RESP, q); while (!q[7] && ($realtime - t0 < 6_000_000)); eq(q[7], 1, "response valid"); seq++; endtask
  task automatic lb_drain(); logic [31:0] q; repeat (8) begin rd(RX, q); rd(TRX, q); end endtask
  // One write and one read of four bytes through all six queues; e0 and e1 are the errors of the two responses
  task automatic lb_xfer(input int e0, input int e1, input string s);
    logic [31:0] q; wr(TX, 32'h44332211); for (int i = 0; i < 4; i++) wr(TTX, 'h50 + i);
    cmd('h33, 0, 4, C_STOP); rsp(q); if (e0 >= 0) eq(q[3:0], e0, {s, " write"}); if (q[3:0] != 0) begin act_clr(); return; end
    cmd('h33, 1, 4, C_STOP); rsp(q); if (e1 >= 0) eq(q[3:0], e1, {s, " read"}); #3000;
    if (e1 == 0) begin rd(RX, q); eq(q, 32'h53525150, {s, " read data"}); end
    lb_drain(); if (e1 != 0) act_clr();
  endtask

  // T20 TEST-028 REQ-SAFE-005: words of the six queues. A wrong word of the queue memory reaches both copies of the host, so
  // the second copy gets the same change two cycles later
`ifdef TB_ASIL_D
`define WORD(P, M) begin @(negedge clk); dut.u_host.P = dut.u_host.P ^ (M); repeat (2) @(negedge clk); `DCL.gen_host.u_copy_host.P = `DCL.gen_host.u_copy_host.P ^ (M); end
`else
`define WORD(P, M) `UPSET(dut.u_host.P, M)
`endif
  task automatic t_sque();
    logic [31:0] q; int w[6]; tname = "queue code"; w = '{32, 28, 32, 32, 9, 15};
    // software side: response, receive and target receive; the word is wrong when software reads it
    for (int k = 1; k < 6; k += 2) for (int b = 0; b < w[k] + 2; b++) begin
      if (k == 1 && b >= 4 && b < 8) continue;
      if (b % 16 == 0) begin reset_ip(); lb_on(); end
      wr(TX, 32'h44332211); wr(TTX, 'h5A); cmd('h33, 0, 1, C_STOP); cmd('h33, 1, 1, C_STOP); poll(LVL, 'hFF00, 'h0200, 2e6, "two responses"); #2000;
      if (b < w[k]) begin `WORD(reg_out_data[k], (b == w[k] - 1) ? (32'd3 << (b - 1)) : (32'd1 << b)) end   // the last one has right parity
      else if (b == w[k]) begin `WORD(reg_out_code[k], 8'h10) end
      else begin `WORD(gen_crc.reg_word_cnt[k], 8'h01) end                                               // lost or repeated word
      rd((k == 1) ? RESP : (k == 3) ? RX : TRX, q); cyc(10); rd(SFRAW, q); eq(q[0], 1, $sformatf("queue %0d bit %0d alm_que_crc", k + 1, b)); rd(SFSTS, st); eq(st[14:12], k + 1, "que_id");
      if (b == w[k] + 1) begin `WORD(gen_crc.reg_word_cnt[k], 8'h01) end
      wr(SFRAW, '1); act_clr(); seq = 0; lb_drain(); wr(SRAW, '1); cyc(10); wr(SFRAW, '1);
    end
    // engine side: command, transmit and target transmit; the wrong command or transmit word never gets to the bus. A target word is sent and
    // the message then ends with 0xFF (ERR-012)
    for (int k = 0; k < 6; k += 2) for (int b = 0; b < w[k] + 2; b++) begin
      reset_ip(); fast(); wr(TADDR, 32'h8000_0033); bt_rx = {}; mon = {};
      if (k == 4) begin wr(TTX, 'h5A); bt_on = 0; end else begin wr(TX, 32'h44332211); if (k == 0) cmd('h50, 0, 4, C_STOP); bt_on = 1; end
      cyc(10);
      if (b < w[k]) begin `WORD(reg_out_data[k], (b == w[k] - 1) ? (32'd3 << (b - 1)) : (32'd1 << b)) end
      else if (b == w[k]) begin `WORD(reg_out_code[k], 8'h10) end
      else begin `WORD(gen_crc.reg_word_cnt[k], 8'h01) if (k == 4) wr(TTX, 'h5B); else begin wr(TX, 32'h55); if (k == 0) cmd('h50, 0, 4, C_STOP); end cyc(10); end
      on((k == 4) ? 2 : 1); if (k == 2) cmd('h50, 0, 8, C_STOP);
      if (k == 4) begin logic [7:0] g; bc_start(); bc_w(8'h67, 1, "address"); bc_rx(8'hFF, g, 1); eq(g, (b < 8) ? (8'h5A ^ (8'd1 << b)) : (b == 8) ? 8'hDA : 8'h5A, "first byte"); if (b > w[k]) begin bc_rx(8'hFF, g, 1); eq(g, 8'h5B, "second byte"); end bc_rx(8'hFF, g, 0); eq(g, 8'hFF, "no byte of the queue after a wrong word"); bc_stop(); end
      else begin if (k == 0 && b > w[k]) begin rsp(q); eq(q[3:0], 0, "first command"); end rsp(q); eq(q[3:0], 11, $sformatf("queue %0d bit %0d error 0xB", k + 1, b)); #3000; if (b <= w[k]) eq(bt_rx.size(), 0, "no byte at the target"); if (k == 0 && b <= w[k]) eq(mon.size(), 0, "no frame"); end
      cyc(10); rd(SFRAW, q); eq(q[0], 1, $sformatf("queue %0d bit %0d alm_que_crc", k + 1, b)); rd(SFSTS, st); eq(st[14:12], k + 1, "que_id"); eq(q & ~(A_CRC | A_QPAR), 0, "no other alarm");
    end
    bt_on = 1;
  endtask

  // T21 TEST-029 REQ-SAFE-006, REQ-CLK-001: codes of the APB accesses
  task automatic t_sbus();
    logic [31:0] m[8], q; int ad[8]; logic [31:0] mk[8]; real r6[6]; tname = "bus code"; r6 = '{0.0834, 0.3, 0.97, 1.7, 5.3, 12.0};
    ad = '{TMSCL, TMSTA, TMSTO, TMHSC, UDID, UDID + 4, UDID + 8, UDID + 12}; mk = '{32'h3FFF3FFF, 32'h3FFF3FFF, 32'h3FFF3FFF, 32'h0FFF0FFF, '1, '1, '1, '1};
    foreach (r6[i]) begin
      t_core = 10.0; t_apb = 10.0 * r6[i]; reset_ip(); foreach (m[k]) begin m[k] = $urandom & mk[k]; wr(ad[k], m[k]); end
      repeat (60) begin int k; k = $urandom_range(0, 7); if ($urandom & 1) begin m[k] = $urandom & mk[k]; wr(ad[k], m[k]); eq(apb_err_seen, 0, "write"); end else exp_rd(ad[k], m[k], "random read"); end
      for (int b = 0; b < 61; b++) begin
        cx = 61'd1 << b; wr(TMSCL, ~m[0] & mk[0]); cx = 0; eq(apb_err_seen, 1, $sformatf("wrong bit %0d of a write is refused", b)); cyc(8); rd(SFRAW, q); eq(q, A_EDC, "alm_bus_edc"); exp_rd(TMSCL, m[0], "register unchanged"); wr(SFRAW, '1);
        if (b >= 36) begin cx = 61'd1 << b; rd(TMSCL, q); cx = 0; eq({apb_err_seen, q}, {1'b1, 32'd0}, $sformatf("wrong bit %0d of a read is refused", b)); cyc(8); rd(SFRAW, q); eq(q, A_EDC, "alm_bus_edc of a read"); wr(SFRAW, '1); end
      end
    end
    t_apb = 8; reset_ip(); foreach (m[k]) begin m[k] = $urandom & mk[k]; wr(ad[k], m[k]); end
    for (int a = 0; a <= 'h144; a += 4) rd(a, q);          // every register: the code is checked in the driver
    // wrong read multiplexer output, bit by bit
    for (int b = 0; b < 32; b++) begin fv = m[0] ^ (32'd1 << b); force dut.w_csr_prdata = fv; rc_exp = 1; rd(TMSCL, q); rc_exp = 0; release dut.w_csr_prdata; eq(rc_err, 1, $sformatf("wrong read bit %0d has a wrong code", b)); end
    // wrong decode of a write
    force dut.w_reg_wr_addr[2] = 1'b1; wr(TMSCL, m[0]); release dut.w_reg_wr_addr[2]; alm(A_EDC, "wrong write decode"); alm_clr();
    exp_rd(TMSCL, m[0], "right again"); alm(0, "end");
  endtask

`ifdef TB_ASIL_D
  // T22 TEST-030 REQ-SAFE-007: registers and their copy
  task automatic t_sshd();
    logic [30:0][31:0] mk; logic [31:0] q; tname = "register copy"; fast(); cyc(20); alm(0, "clean"); mk = `BUS.LPARA_PROT_MASK;
`undef FLIP
`define FLIP(P) begin @(negedge clk); dut.u_csr.P = dut.u_csr.P ^ 1; repeat (6) @(posedge clk); #1; dut.u_csr.P = dut.u_csr.P ^ 1; repeat (6) @(posedge clk); rd(SFRAW, v); eq(v & (A_SHD | A_REG), A_SHD | A_REG, `"flip P`"); wr(SFRAW, '1); end
`include "tb_i2c_flips.svh"
    wr(SRAW, '1); cyc(12); wr(SFRAW, '1);
    for (int r = 0; r < 31; r++) for (int b = 0; b < 32; b++) if (mk[r][b]) begin
      `UPSET(`BUS.gen_copy.reg_copy_n[r], 32'd1 << b) cyc(4); `UPSET(`BUS.gen_copy.reg_copy_n[r], 32'd1 << b) cyc(6); rd(SFRAW, q); eq(q, A_SHD, $sformatf("copy %0d bit %0d", r, b)); wr(SFRAW, '1);
    end
    // a wrong register is never read with a right code
    `UPSET(dut.u_csr.reg_i2c_tm_tick_tick, 10'h010) rc_exp = 1; rd(TICK, q); rc_exp = 0; eq(rc_err, 1, "wrong register, wrong code"); reset_ip();
    // loads by hardware next to writes of software: no alarm
    bt_on = 0; fast(); alm_seen = 0;
    repeat (200) begin wr(CFG, $urandom & 3); #($urandom_range(0, 60)); if ($urandom & 1) begin bc_scl = 0; #20; bc_scl = 1; end end
    wr(CFG, 0); poll(CFG, 3, 0, 1e5, "off"); cyc(20); eq(alm_seen, 0, "no alarm from hardware loads"); bt_on = 1;
  endtask
`endif

  // T23 TEST-031 REQ-SAFE-008, 009: lockstep. One changed output flop, in the main copy and in the second copy
  int lk_n;
  task automatic lk_begin(); reset_ip(); lb_on(); cyc(20); eq(dut.w_sfty_raw, 0, "no alarm before the fault"); endtask
  task automatic lk_end(input int bitm, input int grp, input string s);
    lk_n = 0; while (!(dut.w_sfty_raw & bitm[11:0]) && lk_n < 40) begin @(posedge clk); #0.1; lk_n++; end
    chk(lk_n <= 5, $sformatf("%s: alarm bit after %0d cycles", s, lk_n)); cyc(8); eq(dut.w_safe_state, 1, {s, " safe state"}); rd(SFSTS, st); eq(st[18:16], grp, {s, " dcls_grp"}); eq({ap, an}, 2, {s, " alarm outputs"});
  endtask
`define LK(P, M, B, G) begin lk_begin(); `UPSET(P, M) lk_end(B, G, `"P`"); end
  task automatic t_slock();
    logic [31:0] q; tname = "lockstep";
    `LK(dut.gen_ctrl.u_ctrl_cmd.reg_ev_ext_to, 1'b1, A_ENG, 1)
    `LK(dut.gen_ctrl.u_ctrl_cmd.reg_done_abort, 1'b1, A_ENG, 1)
    `LK(`DCL.gen_ctrl.u_copy_cmd.reg_ev_ext_to, 1'b1, A_ENG, 1)
    `LK(`DCL.gen_ctrl.u_copy_cmd.reg_ev_arb_lost, 1'b1, A_ENG, 1)
    `LK(dut.gen_ctrl.u_ctrl_bit.reg_scl, 1'b1, A_ENG, 2)
    `LK(dut.gen_ctrl.u_ctrl_bit.reg_sda, 1'b1, A_ENG, 2)
    `LK(`DCL.gen_ctrl.u_copy_bit.reg_sda, 1'b1, A_ENG, 2)
    `LK(`DCL.gen_ctrl.u_copy_bit.reg_bit_done, 1'b1, A_ENG, 2)
    `LK(dut.gen_tgt.u_tgt.reg_sda, 1'b1, A_ENG, 3)
    `LK(dut.gen_tgt.u_tgt.reg_event, 1'b1, A_ENG, 3)
    `LK(`DCL.gen_tgt.u_copy_tgt.reg_sda, 1'b1, A_ENG, 3)
    `LK(`DCL.gen_tgt.u_copy_tgt.reg_hold, 1'b1, A_ENG, 3)
`ifdef TB_ASIL_D
    `LK(dut.u_host.reg_int_ctrl, 1'b1, A_HOST, 4)
    `LK(dut.u_host.reg_out_data[0], 32'h100, A_HOST, 4)
    `LK(`DCL.gen_host.u_copy_host.reg_int_tgt, 1'b1, A_HOST, 4)
    `LK(`DCL.gen_host.u_copy_host.reg_out_data[2], 32'h1, A_HOST, 4)
    `LK(dut.u_pad.reg_pad_flt_sel, 2'd1, A_HOST, 5)
    `LK(dut.u_pad.reg_tick, 1'b1, A_HOST, 5)
    `LK(`DCL.gen_host.u_copy_pad.reg_scl_flt, 1'b1, A_HOST, 5)
    `LK(`DCL.gen_host.u_copy_pad.reg_pad_scl_oe, 1'b1, A_HOST, 5)
`endif
    // changed state in a transfer, and output nets of the main copy that are stuck
    for (int f = 0; f < 8; f++) begin
      reset_ip(); lb_on(); wr(TX, 32'h44332211); cmd('h33, 0, 4, C_STOP); #4000;
      case (f)
        // three bits before the changed bit is sent; a bit that was already sent changes no output
        0: begin wait (dut.gen_ctrl.u_ctrl_cmd.reg_bit_idx == 4'd1); `UPSET(dut.gen_ctrl.u_ctrl_cmd.reg_shift, 8'h10) end 1: begin `UPSET(dut.gen_ctrl.u_ctrl_cmd.reg_bit_idx, 1) end
        2: begin `UPSET(dut.gen_ctrl.u_ctrl_bit.reg_tmr_cnt, 2) end 3: begin `UPSET(dut.gen_tgt.u_tgt.reg_cnt, 1) end
        4: begin `UPSET(`DCL.gen_ctrl.u_copy_cmd.reg_crc, 8'h01) end 5: force dut.w_ctrl_sda = 1'b1; 6: force dut.w_tgt_sda = 1'b1; default: force dut.w_ctrl_scl = 1'b0;
      endcase
      #60000; rd(SFRAW, q); if (f == 4) eq(q & ~A_ENG, 0, "checksum without use"); else eq(q[2], 1, $sformatf("fault %0d in a transfer", f)); if (f != 4) begin eq(dut.w_safe_state, 1, "safe state"); eq(soe | daoe, 0, "enables off"); end
      release dut.w_ctrl_sda; release dut.w_tgt_sda; release dut.w_ctrl_scl;
    end
    reset_ip(); lb_on(); repeat (3) lb_xfer(0, 0, "after the faults"); alm(0, "no alarm without a fault");
  endtask

  // T24 TEST-032 REQ-SAFE-010: pads
  task automatic t_spad();
    tname = "pad monitor";
    for (int f = 0; f < 6; f++) begin
      reset_ip(); fast(); on(1); cyc(20); eq(dut.w_sfty_raw, 0, "clean"); wr(TX, 32'h44332211); cmd('h50, 0, 4, C_STOP); #3000;
      case (f)
        0: force dut.o_pad_scl_oe = 1'b0; 1: force dut.o_pad_scl_oe = 1'b1; 2: force dut.o_pad_sda_oe = 1'b0; 3: force dut.o_pad_sda_oe = 1'b1; 4: brk_scl = 1; default: brk_sda = 1;
      endcase
      #15000; rd(SFRAW, v); eq(v & ~(A_PAD), 0, $sformatf("pad fault %0d no other alarm", f)); eq(v[3], 1, $sformatf("pad fault %0d alm_pad", f)); eq(dut.w_safe_state, 1, "safe state"); eq(dut.w_scl_oe | dut.w_sda_oe, 0, "the pad stage releases both lines");
      release dut.o_pad_scl_oe; release dut.o_pad_sda_oe; brk_scl = 0; brk_sda = 0; bt_st = 0; bt_sn = 1; bt_scl = 1; #5000;
    end
    reset_ip(); fast(); on(1); bt_st = 0; bt_rx = {}; wr(TX, 32'h44332211); cmd('h50, 0, 4, C_STOP); resp(4, 0, "good transfer"); alm(0, "end");
  endtask

`ifdef TB_ASIL_D
  // T25 TEST-033 REQ-SAFE-011: one dead or wrong detector
  task automatic t_swake();
    tname = "two detectors"; bt_on = 0;
    for (int f = 0; f < 6; f++) begin
      reset_ip(); fast(); wr(TADDR, 32'h8000_0033); on(2); wr(TWAKE, 1); poll(TWAKE, 'h30, 'h10, 1e5, "armed"); #100; eq(cidle, 1, "clock may stop"); clk_on = 0; pclk_on = 0; #1000;
      case (f)
        1: begin force dut.w_wake_hold = 1'b0; force dut.w_wake_scl_low = 1'b0; force dut.w_wake_req = 1'b0; end
        2: begin force dut.gen_wake_c.w_wake_hold_scl_c = 1'b0; force dut.gen_wake_c.w_wake_scl_low_c = 1'b0; force dut.gen_wake_c.w_wake_req_c = 1'b0; end
        3: force dut.w_wake_byte[0] = 1'b1; 4: force dut.w_wake_byte_c[7] = 1'b1; default: ;
      endcase
      if (f == 3) begin       // the wrong byte is a read address: the target would wait for data, so the test ends at the alarm
        fork begin bc_start(); bc_w(8'h66, 1, "wake address"); end join_none
        fork wait (wreq); #60000; join_any eq(wreq, 1, "fault 3: clock request"); #3000; clk_on = 1; pclk_on = 1; #2000; rd(SFRAW, v); eq(v, A_WAKE, "fault 3 alm_wake"); disable fork;
        release dut.w_wake_byte[0]; bc_scl = 1; bc_sda = 1; continue;
      end
      fork begin bc_start(); bc_w(8'h66, 1, "wake address"); bc_w(8'h4B, 1, "data"); bc_stop(); end begin fork wait (wreq); #60000; join_any eq(wreq, 1, $sformatf("fault %0d: clock request", f)); #3000; eq(scl, 0, "SCL held without a clock"); clk_on = 1; pclk_on = 1; end join
      #2000; rd(SFRAW, v); eq(v, (f == 0 || f == 5) ? 0 : A_WAKE, $sformatf("fault %0d alm_wake", f));
      trx(0, 1, 'h66, "w"); trx(0, 0, 'h4B, "w"); trx(0, 5, 0, "w");
      release dut.w_wake_hold; release dut.w_wake_scl_low; release dut.w_wake_req; release dut.gen_wake_c.w_wake_hold_scl_c; release dut.gen_wake_c.w_wake_scl_low_c; release dut.gen_wake_c.w_wake_req_c; release dut.w_wake_byte[0]; release dut.w_wake_byte_c[7];
    end
    bt_on = 1;
  endtask
`endif

  // T26 TEST-034 REQ-SAFE-012: watchdogs. One us of the IP is 10 clocks here, so 1 ms is 100 us of the simulation
  // The queue waits inside a command, so with equal limits both end at the same tick and the command counts.
  task automatic wd_run(input int src, input int lim_ms, input string s);
    realtime t0, t1; logic [31:0] q; int e;
    e = (lim_ms == 0 || lim_ms > 39) ? 39 : lim_ms; reset_ip(); fast(); wr(TICK, 10); wr(TOLOW, 0); wr(TOEXT, 0); wr(TADDR, 32'h8000_0033);
    wr(SFWDT, (src == 1) ? {10'd0, 6'd40, 2'd0, 6'd40, 2'd0, lim_ms[5:0]} : (src == 2) ? {10'd0, 6'd40, 2'd0, lim_ms[5:0], 2'd0, 6'd40} : {10'd0, lim_ms[5:0], 2'd0, 6'd40, 2'd0, 6'd40});
    case (src)
      1: begin bt_kill_at = 1; on(1); wr(TX, 32'h030201); cmd('h50, 0, 3, C_STOP); wait (bt_scl == 0); end
      2: begin bt_on = 0; wr(TCTL, 1); on(2); bc_start(); fork bc_w(8'h66, 0, "address of a stopped target"); join_none wait (dut.w_scl_held[1]); end
      default: begin on(1); cmd('h50, 0, 4, C_STOP); wait (dut.w_que_wait[0]); end
    endcase
    t0 = $realtime; fork wait (ap); #6_000_000; join_any t1 = $realtime - t0; eq(ap, 1, {s, " alarm"});
    chk(t1 >= ((src == 1) ? 0.9 : 1.0) * e * 100_000 && t1 <= (e + 1) * 100_000 + 200, $sformatf("%s: %0.0f ns for %0d ms", s, t1, e));
    alm(A_WDT, s); eq(st[10:8], (src == 3 && e == 39) ? 1 : src, {s, " wdt_src"}); eq(soe | daoe, 0, {s, " lines released"}); if (src != 2) begin rsp(q); eq(q[3:0], 12, {s, " error 0xC"}); end
    bt_kill_at = -1; bt_scl = 1; bt_st = 0; bt_sn = 1; #10000; if (src == 2) bc_stop(); bt_on = 1; x_scl = 1; #60000; alm_clr(); act_clr(); eq(dut.w_safe_state, 0, "safe state ends");
  endtask
  task automatic t_swdt();
    tname = "watchdogs"; for (int s = 1; s <= 3; s++) begin wd_run(s, 1, $sformatf("watchdog %0d, 1 ms", s)); wd_run(s, 3, $sformatf("watchdog %0d, 3 ms", s)); end
    wd_run(1, 40, "watchdog 1, 40 ms"); wd_run(2, 0, "watchdog 2, 0 acts as 40 ms"); wd_run(3, 63, "watchdog 3, 63 acts as 40 ms");
  endtask

  // T27 TEST-035 REQ-SAFE-013, 016: alarm bits and outputs. The sources are the event nets of the monitor
  task automatic t_salm();
    logic [31:0] q; tname = "alarms"; fast(); alm(0, "clean");
    for (int i = 0; i < 12; i++) for (int j = i; j < 12; j++) begin
      logic [11:0] m; m = (12'd1 << i) | (12'd1 << j); fm = m; @(negedge clk); force dut.w_sfty_raw_set = fm; @(negedge clk); release dut.w_sfty_raw_set; alm(int'(m), $sformatf("alarm %0d with %0d", i, j)); alm_clr();
    end
    // a new alarm next to the clear is never lost: the event comes at each cycle around the write
    for (int d = 0; d < 24; d++) begin
      @(negedge clk); force dut.w_sfty_raw_set = 12'h002; @(negedge clk); release dut.w_sfty_raw_set; cyc(8);
      fork wr(SFRAW, 2); begin repeat (d) @(negedge clk); force dut.w_sfty_raw_set = 12'h002; st = 0; @(posedge clk); #0.1; st[0] = dut.w_sfty_raw[1]; @(negedge clk); release dut.w_sfty_raw_set; end join
      eq(st[0], 1, $sformatf("set before clear at cycle %0d", d)); cyc(12); wr(SFRAW, '1); cyc(10);
    end
    // stuck outputs: the pair is not opposite any more, so the SoC sees each of the four faults, idle or active
    rail_flt = 1; force dut.o_safety_alarm_p = 1'b1; cyc(4); eq(ap === ~an, 0, "p stuck at 1"); release dut.o_safety_alarm_p; force dut.o_safety_alarm_n = 1'b0; cyc(4); eq(ap === ~an, 0, "n stuck at 0"); release dut.o_safety_alarm_n;
    @(negedge clk); force dut.w_sfty_raw_set = 12'h001; @(negedge clk); release dut.w_sfty_raw_set; force dut.o_safety_alarm_p = 1'b0; cyc(8); eq(ap === ~an, 0, "p stuck at 0"); release dut.o_safety_alarm_p; force dut.o_safety_alarm_n = 1'b1; cyc(8); eq(ap === ~an, 0, "n stuck at 1"); release dut.o_safety_alarm_n; cyc(4); rail_flt = 0; alm_clr();
    // reset outputs
    eq({r_core, r_apb}, 3, "reset outputs"); rst_n = 0; #1; eq({r_core, r_apb}, 1, "core reset seen"); eq({ap, an}, 1, "alarm outputs in reset"); #50; prst_n = 0; #1; eq({r_core, r_apb}, 0, "both resets seen"); reset_ip(); eq({r_core, r_apb}, 3, "both released");
  endtask

  // T28 TEST-036 REQ-SAFE-014, 004: start-up test of section 11.2.17
  task automatic inj(input int b, input int sel); wr(SFINJ, sel | (1 << b)); cyc(3); endtask
  task automatic t_sinj();
    logic [31:0] q; bit x; tname = "injection"; lb_on(); alm(0, "SS01");
    // without the key: refused
    for (int b = 0; b < 13; b++) begin inj(b, (1 << 20) | (1 << 16)); rd(SFSTS, st); eq(st[2:0], 4, $sformatf("injection %0d without the key", b)); rd(SFINJ, q); eq(q[12:0], 0, "request cleared"); end
    for (int b = 0; b < 6; b++) begin wr(FINJ, 1 << b); cyc(4); rd(SFSTS, st); eq(st[2:0], 4, $sformatf("i2c_inj %0d without the key", b)); exp_rd(FINJ, 0, "request cleared"); end
    lb_xfer(0, 0, "after refused requests"); alm(0, "refused");
    wr(SFKEY, KEY ^ 1); rd(SFSTS, st); eq(st[0], 0, "wrong key"); wr(SFKEY, KEY); exp_rd(SFKEY, 0, "the key reads 0"); rd(SFSTS, st); eq(st[0], 1, "key_open");
    // in a frame: refused
    wr(TX, 32'h44332211); cmd('h33, 0, 4, C_STOP); #5000; inj(3, 0); rd(SFSTS, st); eq(st[2:0], 5, "refused in a frame"); rsp(q); eq(q[3:0], 0, "frame is good"); #3000; lb_drain(); alm(0, "refused in a frame");
    // queues 1 to 6
    for (int k = 1; k <= 6; k++) begin inj(0, k << 16); rd(SFSTS, st); eq(st[2:0], 3, "armed"); lb_xfer((k == 1 || k == 3) ? 11 : -1, -1, $sformatf("inj_que_crc %0d", k)); alm(A_CRC, $sformatf("inj_que_crc %0d", k)); eq(st[14:12], k, "que_id"); eq(st[1], 0, "used once"); alm_clr(); act_clr(); lb_drain(); lb_xfer(0, 0, "after the fault"); end
    // bus stage
    inj(1, 0); wr(TICK, 'h55); eq(apb_err_seen, 1, "inj_bus_wr PSLVERR"); alm(A_EDC, "inj_bus_wr"); alm_clr(); exp_rd(TICK, 100, "write refused");
    inj(2, 0); rd(TICK, q); rc_exp = 1; rd(0, q); rc_exp = 0; eq(rc_err, 1, "inj_bus_rd"); rd(0, q); alm(0, "inj_bus_rd");
    inj(12, 0); lb_xfer(0, 0, "inj_word, the word itself is right"); alm(A_EDC, "inj_word"); alm_clr();
    // lockstep, pads, copy
    inj(3, 0); alm(A_ENG, "inj_dcls_eng"); chk(st[18:16] >= 1 && st[18:16] <= 3, "group"); alm_clr(); act_clr();
    inj(7, 0); alm((P_ASIL > 1) ? A_HOST : 0, "inj_dcls_host"); alm_clr(); act_clr();
    inj(4, 0); alm(A_PAD, "inj_pad"); alm_clr(); act_clr();
    inj(6, 0); alm((P_ASIL > 1) ? A_SHD : 0, "inj_csr_shadow"); alm_clr();
    lb_xfer(0, 0, "after the lockstep injections"); alm(0, "clean");
    // watchdogs
    inj(5, 1 << 20); wr(TX, 32'h44332211); cmd('h33, 0, 4, C_STOP); rsp(q); eq(q[3:0], 12, "inj_wdt 1"); alm(A_WDT, "inj_wdt 1"); eq(st[10:8], 1, "wdt_src"); alm_clr(); act_clr(); lb_drain();
    wr(TCTL, 1); inj(5, 2 << 20); wr(TX, 32'h44332211); cmd('h33, 0, 4, C_STOP); rsp(q); eq(q[3:0], 12, "inj_wdt 2"); alm(A_WDT, "inj_wdt 2"); eq(st[10:8], 2, "wdt_src"); alm_clr(); wr(TCTL, 0); act_clr(); lb_drain();
    inj(5, 3 << 20); cmd('h33, 0, 4, C_STOP); rsp(q); eq(q[3:0], 12, "inj_wdt 3"); alm(A_WDT, "inj_wdt 3"); eq(st[10:8], 3, "wdt_src"); alm_clr(); act_clr(); lb_drain();
    // APB parity, state machine, extension
    inj(9, 0); cyc(20); rd(TICK, q); eq(apb_err_seen, 1, "inj_apb_par PSLVERR"); rd(SRAW, q); eq(q[3:0], 1, "s_apb_par"); alm(A_APB, "inj_apb_par"); alm_clr();
    // the request arrives in any phase of the accesses that follow: exactly one of them is refused (BUG-011)
    for (int d = 0; d < 40; d++) begin
      int n; n = 0; wr(SFINJ, 1 << 9); #(d * 1.0); repeat (4) begin rd(TICK, q); n += int'(apb_err_seen); end
      eq(n, 1, $sformatf("inj_apb_par at phase %0d", d)); cyc(20); alm(A_APB, "inj_apb_par"); alm_clr();
    end
    inj(10, 0); rd(SRAW, q); eq(q[3:0], 8, "s_fsm"); alm(A_FSM, "inj_fsm"); alm_clr(); act_clr();
    wr(TCTL, 1); inj(11, 0); wr(TX, 32'h44332211); cmd('h33, 0, 4, C_STOP); rsp(q); if (q[3:0] != 6) begin x = 0; repeat (8) begin rd(TRX, q); if (q[15] && q[11:8] == 7) x = 1; end eq(x, 1, "inj_ext: error 0x6 or STOP entry 0x7"); end alm(0, "inj_ext"); wr(TCTL, 0); act_clr(); lb_drain();
    // i2c_inj with the key
    wr(FINJ, 4); cyc(3); lb_xfer(11, 0, "inj_que"); rd(SFRAW, q); eq(q[10], 1, "alm_que_par"); eq(q & ~(A_QPAR | A_CRC), 0, "inj_que, no other alarm"); alm_clr(); act_clr(); lb_drain();
    wr(FINJ, 2); cyc(20); rd(SFRAW, q); eq(q, A_REG, "alm_reg_par"); fast(); alm_clr();
    // the closed lock drops an armed injection
    inj(0, 2 << 16); inj(1, 0); wr(SFKEY, 0); eq(apb_err_seen, 1, "inj_bus_wr hits the key write"); wr(SFKEY, 0); rd(SFSTS, st); eq(st[1:0], 0, "closed and dropped"); alm(A_EDC, "end"); alm_clr(); act_clr(); lb_drain(); lb_xfer(0, 0, "SS10"); alm(0, "SS10");
  endtask

  // T29 TEST-038 REQ-SAFE-018: words that software writes to the queues. Both roles are off, so the words stay in the queues
  // A fault acts in the cycle in which the register block takes the write: kind 1 changes the captured write data, kind 2 the register one
  // cycle later, kind 3 the address that the host decodes
  localparam int QA[3] = '{CMD, TX, TTX};
  task automatic que_clr(); wr(ACT, 'h3F0); poll(ACT, 'h3F0, 0, 1e5, "queues cleared"); wr(RAW, '1); wr(TRAW, '1); endtask
  task automatic wr_flt(input int ad, input logic [31:0] d, input int kind, input logic [31:0] m);
    fork wr(ad, d); begin
      wait (dut.w_wr_take); @(negedge clk);
      case (kind)
        1: dut.u_csr.reg_wdata = dut.u_csr.reg_wdata ^ m;
        2: begin @(negedge clk); case (ad)
          CMD: begin dut.u_csr.reg_i2c_cmd_len = dut.u_csr.reg_i2c_cmd_len ^ m[31:16]; dut.u_csr.reg_i2c_cmd_addr = dut.u_csr.reg_i2c_cmd_addr ^ m[10:1]; dut.u_csr.reg_i2c_cmd_rnw = dut.u_csr.reg_i2c_cmd_rnw ^ m[0];
            dut.u_csr.reg_i2c_cmd_blk = dut.u_csr.reg_i2c_cmd_blk ^ m[15]; dut.u_csr.reg_i2c_cmd_hs = dut.u_csr.reg_i2c_cmd_hs ^ m[14]; dut.u_csr.reg_i2c_cmd_pec = dut.u_csr.reg_i2c_cmd_pec ^ m[13];
            dut.u_csr.reg_i2c_cmd_stop = dut.u_csr.reg_i2c_cmd_stop ^ m[12]; dut.u_csr.reg_i2c_cmd_addr10 = dut.u_csr.reg_i2c_cmd_addr10 ^ m[11]; end
          TX: dut.u_csr.reg_i2c_tx_wdata = dut.u_csr.reg_i2c_tx_wdata ^ m;
          default: begin dut.u_csr.reg_i2c_t_tx_t_wdata = dut.u_csr.reg_i2c_t_tx_t_wdata ^ m[7:0]; dut.u_csr.reg_i2c_t_tx_t_last = dut.u_csr.reg_i2c_t_tx_t_last ^ m[8]; end endcase end
        3: begin fv = m; force dut.w_wr_addr = fv[15:0]; @(negedge clk); release dut.w_wr_addr; end
        default: ;
      endcase
    end join
    eq(apb_err_seen, 0, "the write itself has no error");
  endtask
  task automatic edc(input int want, input string s); logic [31:0] q; cyc(10); rd(SFRAW, q); eq(q, want, s); if (q != 0) begin wr(SFRAW, '1); cyc(10); end endtask
  task automatic t_sword();
    logic [31:0] q, d; int w[3]; real r6[6]; tname = "queue word"; w = '{32, 32, 9}; r6 = '{0.0834, 0.3, 0.97, 1.7, 5.3, 12.0};
    // one wrong bit of the captured data or of the register
    for (int k = 0; k < 3; k++) for (int b = 0; b < w[k]; b++) for (int e = 1; e < 3; e++) begin
      d = $urandom; wr_flt(QA[k], d, e, 32'd1 << b); edc(A_EDC, $sformatf("queue %0d bit %0d wrong in stage %0d", k, b, e));
      wr(QA[k], d); edc(0, "right word"); if (b % 4 == 3) que_clr();
    end
    // a reserved bit is not stored and is not compared
    for (int b = 9; b < 32; b++) begin wr(TTX, 32'd1 << b); edc(0, "reserved bit of i2c_t_tx"); end que_clr();
    // lost word, word in another queue, word without a write, and word next to a write of another register
    for (int k = 0; k < 3; k++) begin
      wr_flt(QA[k], 32'h5A, 3, 0); edc(A_EDC, $sformatf("lost word of queue %0d", k)); rd(RAW, q); eq(q[5], 0, "a lost word is no overflow");
      for (int j = 0; j < 3; j++) if (j != k) begin wr_flt(QA[k], 32'h5A, 3, QA[j]); edc(A_EDC, $sformatf("word of queue %0d in queue %0d", k, j)); end
      @(negedge clk); fv = QA[k]; force dut.w_wr_addr = fv[15:0]; @(negedge clk); release dut.w_wr_addr; edc(A_EDC, $sformatf("queue %0d without a write", k));
      wr_flt(RAW, 0, 3, QA[k]); edc(A_EDC, $sformatf("queue %0d with a write of another register", k)); que_clr();
    end
    // full queue and clearing queue: the overflow event and no alarm
    for (int k = 0; k < 3; k++) begin
      repeat ((k < 2) ? 20 : 68) wr(QA[k], $urandom);
      edc(0, $sformatf("full queue %0d", k)); rd(RAW, q); eq(q[5], 1, "que_ovf"); que_clr();
      repeat (8) begin wr(ACT, 'h3F0); wr(QA[k], $urandom); end
      edc(0, $sformatf("clearing queue %0d", k)); que_clr();
    end
    // software sets que_ovf by injection before a lost word: the injection does not hide it
    wr(INJ, 32'h20); wr_flt(TX, 32'h77, 3, 0); edc(A_EDC, "lost word after que_ovf by injection"); wr(INJ, 0); que_clr();
    // random writes at all clock ratios, then one fault at each ratio
    foreach (r6[i]) begin
      t_core = 10.0; t_apb = 10.0 * r6[i]; reset_ip(); alm_seen = 0;
      for (int n = 0; n < 60; n++) begin wr(QA[$urandom_range(0, 2)], $urandom); if ($urandom & 1) wr(TICK, 100); if (n % 12 == 11) que_clr(); end
      edc(0, "random writes"); eq(alm_seen, 0, "no alarm pulse"); que_clr();
      wr_flt(TX, 32'h12345678, 1, 32'h80); edc(A_EDC, $sformatf("wrong word at ratio %0d", i)); que_clr();
    end
    // injection for each queue: it needs a free bus, so the roles are on for a moment
    t_apb = 8; reset_ip(); lb_on(); #5000; wr(CFG, 32'h140); wr(SFKEY, KEY);
    for (int k = 0; k < 3; k++) begin
      inj(12, 0); rd(SFSTS, st); eq(st[2:0], 3, "inj_word armed"); wr(TICK, 100); edc(0, "another register does not use it"); rd(SFSTS, st); eq(st[1], 1, "still armed");
      wr(QA[k], 32'h1A5); eq(apb_err_seen, 0, "no PSLVERR"); alm(A_EDC, "inj_word"); rd(SFINJ, q); eq(q[12:0], 0, "used once"); alm_clr(); wr(QA[k], 32'h1A5); edc(0, "after inj_word"); que_clr();
    end
    wr(SFKEY, 0); alm(0, "end");
  endtask

  // T30 TEST-039 REQ-SAFE-019, 006: action bits, bit 0 to 9 of i2c_ctrl_act, go and ack_val of i2c_t_ack, arm, alert_req, and lost write events
  // kind 0 changes the bit once, 1 and 2 hold it at 0 and 1, 3 ends this
  task automatic act_bit(input int b, input int kind);
    case (b)
      0: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_abort = ~dut.u_csr.reg_i2c_ctrl_act_abort; 1: force dut.u_csr.reg_i2c_ctrl_act_abort = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_abort = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_abort; endcase
      1: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_resume = ~dut.u_csr.reg_i2c_ctrl_act_resume; 1: force dut.u_csr.reg_i2c_ctrl_act_resume = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_resume = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_resume; endcase
      2: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_recover = ~dut.u_csr.reg_i2c_ctrl_act_recover; 1: force dut.u_csr.reg_i2c_ctrl_act_recover = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_recover = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_recover; endcase
      3: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_rec_low = ~dut.u_csr.reg_i2c_ctrl_act_rec_low; 1: force dut.u_csr.reg_i2c_ctrl_act_rec_low = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_rec_low = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_rec_low; endcase
      4: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_cmd_clr = ~dut.u_csr.reg_i2c_ctrl_act_cmd_clr; 1: force dut.u_csr.reg_i2c_ctrl_act_cmd_clr = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_cmd_clr = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_cmd_clr; endcase
      5: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_resp_clr = ~dut.u_csr.reg_i2c_ctrl_act_resp_clr; 1: force dut.u_csr.reg_i2c_ctrl_act_resp_clr = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_resp_clr = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_resp_clr; endcase
      6: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_tx_clr = ~dut.u_csr.reg_i2c_ctrl_act_tx_clr; 1: force dut.u_csr.reg_i2c_ctrl_act_tx_clr = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_tx_clr = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_tx_clr; endcase
      7: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_rx_clr = ~dut.u_csr.reg_i2c_ctrl_act_rx_clr; 1: force dut.u_csr.reg_i2c_ctrl_act_rx_clr = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_rx_clr = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_rx_clr; endcase
      8: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_t_tx_clr = ~dut.u_csr.reg_i2c_ctrl_act_t_tx_clr; 1: force dut.u_csr.reg_i2c_ctrl_act_t_tx_clr = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_t_tx_clr = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_t_tx_clr; endcase
      9: case (kind) 0: dut.u_csr.reg_i2c_ctrl_act_t_rx_clr = ~dut.u_csr.reg_i2c_ctrl_act_t_rx_clr; 1: force dut.u_csr.reg_i2c_ctrl_act_t_rx_clr = 1'b0; 2: force dut.u_csr.reg_i2c_ctrl_act_t_rx_clr = 1'b1; default: release dut.u_csr.reg_i2c_ctrl_act_t_rx_clr; endcase
      10: case (kind) 0: dut.u_csr.reg_i2c_t_ack_go = ~dut.u_csr.reg_i2c_t_ack_go; 1: force dut.u_csr.reg_i2c_t_ack_go = 1'b0; 2: force dut.u_csr.reg_i2c_t_ack_go = 1'b1; default: release dut.u_csr.reg_i2c_t_ack_go; endcase
      11: case (kind) 0: dut.u_csr.reg_i2c_t_ack_ack_val = ~dut.u_csr.reg_i2c_t_ack_ack_val; 1: force dut.u_csr.reg_i2c_t_ack_ack_val = 1'b0; 2: force dut.u_csr.reg_i2c_t_ack_ack_val = 1'b1; default: release dut.u_csr.reg_i2c_t_ack_ack_val; endcase
      12: case (kind) 0: dut.u_csr.reg_i2c_t_wake_arm = ~dut.u_csr.reg_i2c_t_wake_arm; 1: force dut.u_csr.reg_i2c_t_wake_arm = 1'b0; 2: force dut.u_csr.reg_i2c_t_wake_arm = 1'b1; default: release dut.u_csr.reg_i2c_t_wake_arm; endcase
      13: case (kind) 0: dut.u_csr.reg_i2c_t_alert_req = ~dut.u_csr.reg_i2c_t_alert_req; 1: force dut.u_csr.reg_i2c_t_alert_req = 1'b0; 2: force dut.u_csr.reg_i2c_t_alert_req = 1'b1; default: release dut.u_csr.reg_i2c_t_alert_req; endcase
      default: ;
    endcase
  endtask
  function automatic int act_ad(input int b); return (b < 10) ? ACT : (b < 12) ? TACK : (b == 12) ? TWAKE : TALERT; endfunction
  function automatic logic [31:0] act_m(input int b); return 32'd1 << ((b < 10) ? b : (b < 12) ? b - 10 : 0); endfunction
  task automatic act_idle(); reset_ip(); wr(TICK, 100); endtask
  // like edc, but the bits of ign can also be set: ack_val has register parity and in ASIL D a copy, and forced outputs of a block
  // are seen by its lockstep. The copy of ASIL D takes a write by itself, so it also sees a lost one. Writing again makes the parity right
  localparam int I_ACK = 'h220, I_COPY = 'h020, I_LOCK = 'h044, I_HOST = 'h004;
  task automatic edci(input int want, input int ign, input string s); logic [31:0] q; cyc(10); rd(SFRAW, q); eq(q & ~ign, want, s); if (q != 0) begin wr(SFRAW, '1); cyc(10); end endtask
  task automatic act_zero(input string s); wr(TACK, 0); cyc(4); wr(SFRAW, '1); cyc(10); edc(0, s); endtask
  // write with the write event of the register block missing
  task automatic wr_lost(input int ad, input logic [31:0] d);
    fork wr(ad, d); begin wait (dut.w_wr_take); force dut.w_reg_wr_en = 1'b0; @(posedge clk); @(negedge clk); release dut.w_reg_wr_en; end join
  endtask
  task automatic t_sact();
    logic [31:0] q; bit ro; real r6[6]; int ia[4]; tname = "action registers"; ia = '{ACT, TACK, TWAKE, TALERT}; r6 = '{0.0834, 0.3, 0.97, 1.7, 5.3, 12.0}; act_idle();
    // right writes, one bit and random
    for (int b = 0; b < 14; b++) begin wr(act_ad(b), act_m(b)); edc(0, $sformatf("right write of bit %0d", b)); wr(act_ad(b), 0); edc(0, "right write of 0"); end
    act_idle();
    // wrong write data: an action that nobody asked for, and a lost one
    for (int b = 0; b < 14; b++) for (int v = 0; v < 2; v++) begin
      wr_flt(act_ad(b), v ? act_m(b) : 0, 1, act_m(b)); edci(A_EDC, (b == 11) ? I_ACK : 0, $sformatf("bit %0d wrong in a write of %0d", b, v)); act_zero("after the fault");
    end
    act_idle();
    // a bit changes without a write, from 0 and, where a bit stays, from 1
    for (int b = 0; b < 14; b++) begin @(negedge clk); act_bit(b, 0); edci(A_EDC, (b == 11) ? I_ACK : 0, $sformatf("bit %0d changes", b)); act_zero("after the change"); end
    wr(TACK, 2); edc(0, "ack_val is 1"); @(negedge clk); act_bit(11, 0); edci(A_EDC, I_ACK, "ack_val falls"); act_idle();
    // stuck bits: no action after a write, and a bit that nothing can clear
    for (int b = 0; b < 14; b++) begin
      wr(TACK, 0); act_bit(b, 1); cyc(4); edc(0, "stuck at 0 is not seen before a write"); wr(act_ad(b), act_m(b)); edci(A_EDC, (b == 11) ? I_ACK : 0, $sformatf("bit %0d stuck at 0", b)); act_bit(b, 3); act_idle();
      wr(act_ad(b), act_m(b)); act_bit(b, 2); wr(act_ad(b), 0); cyc(10); rd(SFRAW, q); eq(q & ~((b == 11) ? I_ACK : 0), A_EDC, $sformatf("bit %0d stuck at 1", b)); act_bit(b, 3); act_idle(); edc(0, "after the stuck bit");
    end
    // a clear of hardware in the cycle of the write wins on both sides
    for (int k = 0; k < 5; k++) begin
      fork wr((k == 4) ? TALERT : (k == 3) ? TWAKE : (k == 2) ? TACK : ACT, (k >= 2) ? 1 : 'h3FF); begin wait (dut.w_wr_take); case (k) 0: force dut.w_done_que_clr = 6'h3F; 1: force dut.w_done_abort = 1'b1; 2: force dut.w_done_go = 1'b1; 3: force dut.w_done_arm = 1'b1; default: force dut.w_done_alert = 1'b1; endcase
        @(posedge clk); @(negedge clk); case (k) 0: release dut.w_done_que_clr; 1: release dut.w_done_abort; 2: release dut.w_done_go; 3: release dut.w_done_arm; default: release dut.w_done_alert; endcase end join
      edci(0, I_LOCK, $sformatf("clear in the cycle of the write %0d", k));
    end
    act_idle();
    // every address: no alarm for a right write, also for read-only and empty addresses; a lost event is seen where software can write and read
    for (int a = 0; a < 'h200; a += 4) if (a != SFINJ) begin wr(a, 0); edc(0, $sformatf("write of address %0h", a)); end
    act_idle();
    for (int a = 0; a < 'h144; a += 4) begin
      ro = a inside {0, 4, 8, 'h0C, STS, LVL, TLVL, 'h38, 'h3C, IST, 'h5C, 'h6C, ['h70:'h7C], ['hA4:'hAC], CMD, RESP, TX, RX, TTX, TRX, TSTS, ['hF0:'hFC], ['h104:'h10C], ['h124:'h12C], SFSTS, SFKEY};
      wr_lost(a, 0); edci(ro ? 0 : A_EDC, I_COPY, $sformatf("no write event for address %0h", a));
    end
    act_idle();
    // random writes at all clock ratios, then one fault at each ratio
    foreach (r6[i]) begin
      t_core = 10.0; t_apb = 10.0 * r6[i]; act_idle(); alm_seen = 0;
      for (int n = 0; n < 60; n++) begin case ($urandom_range(0, 5)) 0: wr(TACK, $urandom); 1: wr(TICK, 100); 2: wr(TWAKE, $urandom); 3: wr(TALERT, $urandom); default: wr(ACT, $urandom); endcase end
      edc(0, "random writes"); eq(alm_seen, 0, "no alarm pulse"); wr_flt(ACT, 0, 1, 32'h10); edc(A_EDC, $sformatf("wrong action at ratio %0d", i));
    end
    // injection with each register
    t_apb = 8; reset_ip(); lb_on(); #5000; wr(CFG, 32'h140); wr(SFKEY, KEY);
    foreach (ia[k]) begin
      inj(12, 0); rd(SFSTS, st); eq(st[2:0], 3, "inj_word armed"); wr(TICK, 100); edc(0, "another register does not use it"); rd(SFSTS, st); eq(st[1], 1, "still armed");
      wr(ia[k], 0); eq(apb_err_seen, 0, "no PSLVERR"); alm(A_EDC, "inj_word"); rd(SFINJ, q); eq(q[12:0], 0, "used once"); alm_clr(); wr(ia[k], 0); edc(0, "after inj_word");
    end
    wr(SFKEY, 0); alm(0, "end");
  endtask

  // T31 TEST-040 REQ-SAFE-019: raw interrupt bits, 0 to 13 of i2c_irq_raw, 14 to 29 of i2c_t_irq_raw, 30 to 33 of i2c_s_irq_raw
  task automatic irq_bit(input int b, input int kind);
    case (b)
      0: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_resp_rdy = ~dut.u_csr.reg_i2c_irq_raw_resp_rdy; 1: force dut.u_csr.reg_i2c_irq_raw_resp_rdy = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_resp_rdy = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_resp_rdy; endcase
      1: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_resp_err = ~dut.u_csr.reg_i2c_irq_raw_resp_err; 1: force dut.u_csr.reg_i2c_irq_raw_resp_err = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_resp_err = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_resp_err; endcase
      2: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_cmd_empty = ~dut.u_csr.reg_i2c_irq_raw_cmd_empty; 1: force dut.u_csr.reg_i2c_irq_raw_cmd_empty = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_cmd_empty = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_cmd_empty; endcase
      3: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_tx_req = ~dut.u_csr.reg_i2c_irq_raw_tx_req; 1: force dut.u_csr.reg_i2c_irq_raw_tx_req = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_tx_req = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_tx_req; endcase
      4: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_rx_req = ~dut.u_csr.reg_i2c_irq_raw_rx_req; 1: force dut.u_csr.reg_i2c_irq_raw_rx_req = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_rx_req = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_rx_req; endcase
      5: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_que_ovf = ~dut.u_csr.reg_i2c_irq_raw_que_ovf; 1: force dut.u_csr.reg_i2c_irq_raw_que_ovf = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_que_ovf = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_que_ovf; endcase
      6: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_que_unf = ~dut.u_csr.reg_i2c_irq_raw_que_unf; 1: force dut.u_csr.reg_i2c_irq_raw_que_unf = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_que_unf = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_que_unf; endcase
      7: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_arb_lost = ~dut.u_csr.reg_i2c_irq_raw_arb_lost; 1: force dut.u_csr.reg_i2c_irq_raw_arb_lost = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_arb_lost = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_arb_lost; endcase
      8: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_low_to = ~dut.u_csr.reg_i2c_irq_raw_low_to; 1: force dut.u_csr.reg_i2c_irq_raw_low_to = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_low_to = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_low_to; endcase
      9: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_ext_to = ~dut.u_csr.reg_i2c_irq_raw_ext_to; 1: force dut.u_csr.reg_i2c_irq_raw_ext_to = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_ext_to = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_ext_to; endcase
      10: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_rec_done = ~dut.u_csr.reg_i2c_irq_raw_rec_done; 1: force dut.u_csr.reg_i2c_irq_raw_rec_done = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_rec_done = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_rec_done; endcase
      11: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_rec_fail = ~dut.u_csr.reg_i2c_irq_raw_rec_fail; 1: force dut.u_csr.reg_i2c_irq_raw_rec_fail = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_rec_fail = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_rec_fail; endcase
      12: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_alert = ~dut.u_csr.reg_i2c_irq_raw_alert; 1: force dut.u_csr.reg_i2c_irq_raw_alert = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_alert = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_alert; endcase
      13: case (kind) 0: dut.u_csr.reg_i2c_irq_raw_abort_done = ~dut.u_csr.reg_i2c_irq_raw_abort_done; 1: force dut.u_csr.reg_i2c_irq_raw_abort_done = 1'b0; 2: force dut.u_csr.reg_i2c_irq_raw_abort_done = 1'b1; default: release dut.u_csr.reg_i2c_irq_raw_abort_done; endcase
      14: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_match = ~dut.u_csr.reg_i2c_t_irq_raw_t_match; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_match = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_match = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_match; endcase
      15: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_stop = ~dut.u_csr.reg_i2c_t_irq_raw_t_stop; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_stop = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_stop = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_stop; endcase
      16: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_rx_req = ~dut.u_csr.reg_i2c_t_irq_raw_t_rx_req; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_rx_req = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_rx_req = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_rx_req; endcase
      17: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_tx_req = ~dut.u_csr.reg_i2c_t_irq_raw_t_tx_req; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_tx_req = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_tx_req = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_tx_req; endcase
      18: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_ack_req = ~dut.u_csr.reg_i2c_t_irq_raw_t_ack_req; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_ack_req = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_ack_req = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_ack_req; endcase
      19: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_tx_wait = ~dut.u_csr.reg_i2c_t_irq_raw_t_tx_wait; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_tx_wait = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_tx_wait = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_tx_wait; endcase
      20: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_ovf = ~dut.u_csr.reg_i2c_t_irq_raw_t_ovf; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_ovf = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_ovf = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_ovf; endcase
      21: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_pec_err = ~dut.u_csr.reg_i2c_t_irq_raw_t_pec_err; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_pec_err = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_pec_err = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_pec_err; endcase
      22: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_arb = ~dut.u_csr.reg_i2c_t_irq_raw_t_arb; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_arb = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_arb = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_arb; endcase
      23: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_low_to = ~dut.u_csr.reg_i2c_t_irq_raw_t_low_to; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_low_to = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_low_to = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_low_to; endcase
      24: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_ext_to = ~dut.u_csr.reg_i2c_t_irq_raw_t_ext_to; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_ext_to = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_ext_to = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_ext_to; endcase
      25: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_wake = ~dut.u_csr.reg_i2c_t_irq_raw_t_wake; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_wake = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_wake = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_wake; endcase
      26: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_alert_ok = ~dut.u_csr.reg_i2c_t_irq_raw_t_alert_ok; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_alert_ok = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_alert_ok = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_alert_ok; endcase
      27: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_host_ntf = ~dut.u_csr.reg_i2c_t_irq_raw_t_host_ntf; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_host_ntf = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_host_ntf = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_host_ntf; endcase
      28: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_arp_addr = ~dut.u_csr.reg_i2c_t_irq_raw_t_arp_addr; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_arp_addr = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_arp_addr = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_arp_addr; endcase
      29: case (kind) 0: dut.u_csr.reg_i2c_t_irq_raw_t_arp_rst = ~dut.u_csr.reg_i2c_t_irq_raw_t_arp_rst; 1: force dut.u_csr.reg_i2c_t_irq_raw_t_arp_rst = 1'b0; 2: force dut.u_csr.reg_i2c_t_irq_raw_t_arp_rst = 1'b1; default: release dut.u_csr.reg_i2c_t_irq_raw_t_arp_rst; endcase
      30: case (kind) 0: dut.u_csr.reg_i2c_s_irq_raw_s_apb_par = ~dut.u_csr.reg_i2c_s_irq_raw_s_apb_par; 1: force dut.u_csr.reg_i2c_s_irq_raw_s_apb_par = 1'b0; 2: force dut.u_csr.reg_i2c_s_irq_raw_s_apb_par = 1'b1; default: release dut.u_csr.reg_i2c_s_irq_raw_s_apb_par; endcase
      31: case (kind) 0: dut.u_csr.reg_i2c_s_irq_raw_s_reg_par = ~dut.u_csr.reg_i2c_s_irq_raw_s_reg_par; 1: force dut.u_csr.reg_i2c_s_irq_raw_s_reg_par = 1'b0; 2: force dut.u_csr.reg_i2c_s_irq_raw_s_reg_par = 1'b1; default: release dut.u_csr.reg_i2c_s_irq_raw_s_reg_par; endcase
      32: case (kind) 0: dut.u_csr.reg_i2c_s_irq_raw_s_que_par = ~dut.u_csr.reg_i2c_s_irq_raw_s_que_par; 1: force dut.u_csr.reg_i2c_s_irq_raw_s_que_par = 1'b0; 2: force dut.u_csr.reg_i2c_s_irq_raw_s_que_par = 1'b1; default: release dut.u_csr.reg_i2c_s_irq_raw_s_que_par; endcase
      33: case (kind) 0: dut.u_csr.reg_i2c_s_irq_raw_s_fsm = ~dut.u_csr.reg_i2c_s_irq_raw_s_fsm; 1: force dut.u_csr.reg_i2c_s_irq_raw_s_fsm = 1'b0; 2: force dut.u_csr.reg_i2c_s_irq_raw_s_fsm = 1'b1; default: release dut.u_csr.reg_i2c_s_irq_raw_s_fsm; endcase
      default: ;
    endcase
  endtask
  function automatic int irq_ad(input int b); return (b < 14) ? RAW : (b < 30) ? TRAW : SRAW; endfunction
  function automatic logic [31:0] irq_m(input int b); return 32'd1 << ((b < 14) ? b : (b < 30) ? b - 14 : b - 30); endfunction
  // set of one bit by its test register, which is 8 above the raw register, and clear of all bits
  task automatic irq_set(input int b); wr(irq_ad(b) + 8, irq_m(b)); wr(irq_ad(b) + 8, 0); endtask
  task automatic irq_clr(); wr(RAW, '1); wr(TRAW, '1); wr(SRAW, '1); endtask
  task automatic t_sirq();
    logic [31:0] q; real r6[6]; tname = "raw interrupts"; r6 = '{0.0834, 0.3, 0.97, 1.7, 5.3, 12.0}; act_idle();
    // hardware sets tx_req and t_tx_req again while the level is below the threshold (reset value 8), so the thresholds are 0 here
    wr(THR, 0); wr(TTHR, 0); cyc(10);
    for (int b = 0; b < 34; b++) begin
      // set by hardware and cleared by software: no alarm
      irq_clr(); irq_set(b); rd(irq_ad(b), q); eq((q & irq_m(b)) != 0, 1, $sformatf("bit %0d is set", b)); edc(0, "set of hardware");
      wr(irq_ad(b), ~irq_m(b)); rd(irq_ad(b), q); eq((q & irq_m(b)) != 0, 1, "other bits cleared"); edc(0, "clear of other bits");
      wr(irq_ad(b), irq_m(b)); rd(irq_ad(b), q); eq(q & irq_m(b), 0, "cleared"); edc(0, "clear of software");
      // an event that nobody made, and a lost one
      @(negedge clk); irq_bit(b, 0); edc(A_EDC, $sformatf("bit %0d rises", b)); irq_clr();
      irq_set(b); edc(0, "set again"); @(negedge clk); irq_bit(b, 0); edc(A_EDC, $sformatf("bit %0d falls", b)); irq_clr();
      // stuck bits
      irq_bit(b, 1); cyc(4); edc(0, "stuck at 0 is not seen before an event"); irq_set(b); edc(A_EDC, $sformatf("bit %0d stuck at 0", b)); irq_bit(b, 3); irq_clr(); edc(0, "after stuck at 0");
      irq_set(b); irq_bit(b, 2); wr(irq_ad(b), irq_m(b)); edc(A_EDC, $sformatf("bit %0d stuck at 1", b)); irq_bit(b, 3); irq_clr(); edc(0, "after stuck at 1");
      // wrong write data: a clear that nobody asked for, and a lost one
      irq_set(b); wr_flt(irq_ad(b), 0, 1, irq_m(b)); edc(A_EDC, $sformatf("bit %0d cleared by a write of 0", b)); irq_clr();
      irq_set(b); wr_flt(irq_ad(b), irq_m(b), 1, irq_m(b)); edc(A_EDC, $sformatf("bit %0d kept in a write of 1", b)); irq_clr(); edc(0, "after the fault");
    end
    // an event in the cycle of the clear wins on both sides: the test registers set the bits at each distance to the write
    for (int d = 0; d < 40; d++) begin
      act_idle(); irq_clr();
      fork wr(RAW, '1); begin repeat (d) @(posedge clk); #0.1; force dut.w_irq_inj = 14'h3FFF; repeat (3) @(posedge clk); #0.1; release dut.w_irq_inj; end join
      edci(0, I_LOCK | I_HOST, $sformatf("event %0d cycles after the start of the clear", d));
    end
    // random events and clears at all clock ratios, then one fault at each ratio
    foreach (r6[i]) begin
      t_core = 10.0; t_apb = 10.0 * r6[i]; act_idle(); alm_seen = 0;
      for (int n = 0; n < 40; n++) begin case ($urandom_range(0, 5)) 0: wr(RAW, $urandom); 1: wr(TRAW, $urandom); 2: wr(SRAW, $urandom); 3: wr(INJ, $urandom); 4: wr(TINJ, $urandom); default: wr(SINJ, $urandom); endcase end
      edc(0, "random events"); eq(alm_seen, 0, "no alarm pulse"); wr(TINJ, 0); irq_clr(); @(negedge clk); irq_bit(14 + i, 0); edc(A_EDC, $sformatf("wrong event at ratio %0d", i));
    end
  endtask

  // T34 TEST-043 REQ-SAFE-010, INV-009: no output enable in the safe state, also with a hold of a detector
  task automatic t_ssafe();
    bit fin; tname = "safe state and detector";
    for (int f = 0; f < ((P_ASIL > 1) ? 3 : 2); f++) begin
      reset_ip(); fast(); bt_on = 0; wr(TADDR, 32'h8000_0033); on(2); fin = 0;
      if (f == 1) begin     // hold of a real wake-up, with a stuck detector, and an alarm of another checker as the clock comes back
        wr(TWAKE, 1); poll(TWAKE, 'h30, 'h10, 1e5, "armed"); #100; clk_on = 0; pclk_on = 0; #1000; fork begin bc_start(); bc_w(8'h66, 0, "wake address in the safe state"); fin = 1; end join_none
        wait (wreq); #2000; eq(scl, 0, "SCL held without a clock"); eq(fin, 0, "the frame waits"); force dut.w_wake_scl_low = 1'b1; clk_on = 1; pclk_on = 1; @(negedge clk); force dut.w_sfty_raw_set = 12'h004; @(negedge clk); release dut.w_sfty_raw_set; cyc(8);
      end else begin        // a detector that is not armed holds SCL: the pad monitor finds it by itself
        @(negedge clk);
        if (f == 0) force dut.w_wake_scl_low = 1'b1;
`ifdef TB_ASIL_D
        else force dut.gen_wake_c.w_wake_scl_low_c = 1'b1;
`endif
        #0.1; eq(soe, 1, "the detector holds SCL"); cyc(20); rd(SFRAW, v); eq(v & A_PAD, A_PAD, "alarm of the pad monitor");
      end
      eq(dut.w_safe_state, 1, "safe state"); eq(dut.w_wake_scl_any, 1, "the hold is still there");
      for (int k = 0; k < 20; k++) begin eq(soe | daoe, 0, $sformatf("hold %0d: no output enable in the safe state", f)); #300; end
      if (f == 1) eq(fin, 1, "the frame goes on"); else eq(scl, 1, "SCL is released");
      release dut.w_wake_scl_low;
`ifdef TB_ASIL_D
      release dut.gen_wake_c.w_wake_scl_low_c;
`endif
      disable fork; bc_scl = 1; bc_sda = 1; #2000;
    end
    reset_ip(); fast(); bt_on = 0; wr(TADDR, 32'h8000_0033); on(2); bc_start(); bc_w(8'h66, 1, "normal address"); bc_stop();
  endtask

  // T35 TEST-044 REQ-SAFE-012: the time of a watchdog at each phase of its millisecond. One ms is 100 us here
  realtime wd_off = 0, wd_tick = 0;
  task automatic wd_ph(input int lim, input realtime at, output realtime t1);
    realtime t0; reset_ip(); fast(); wr(TICK, 10); wr(TOLOW, 0); wr(TOEXT, 0); wr(TADDR, 32'h8000_0033); wr(SFWDT, {10'd0, 6'd40, 2'd0, lim[5:0], 2'd0, 6'd40}); bt_on = 0; wr(TCTL, 1); on(2);
    @(posedge `MON.reg_tick_ms); #(at); fork begin bc_start(); bc_w(8'h66, 0, "address of a stopped target"); end join_none
    wait (dut.w_scl_held[1]); t0 = $realtime; wd_off = t0 - wd_tick; fork begin fork wait (soe == 0 && dut.w_safe_state); #6_000_000; join_any disable fork; end join t1 = $realtime - t0; #30000; disable fork; bc_scl = 1; bc_sda = 1; #2000;
  endtask
  always @(posedge `MON.reg_tick_ms) wd_tick = $realtime;
  task automatic t_swdp();
    realtime t, mx, w; int lims[4]; tname = "watchdog phase"; lims = '{40, 0, 63, 39};
    wd_ph(1, 0, t); w = 100_000.0 - wd_off;         // start time that puts the hold just after a tick
    mx = 0; for (int p = 0; p < 20; p++) begin wd_ph(1, p * 5000, t); mx = (t > mx) ? t : mx; chk(t >= 0.99 * 100_000 && t <= 2 * 100_000 + 200, $sformatf("1 ms, phase %0d: %0.0f ns", p, t)); end
    foreach (lims[i]) for (int p = 0; p < ((i == 0) ? 3 : 1); p++) begin
      wd_ph(lims[i], w + 50 + p * 40_000, t);
      chk(t >= 39 * 100_000 - 100 && t <= 40 * 100_000 + 200, $sformatf("limit %0d, phase %0d: %0.0f ns for at most 40 ms", lims[i], p, t));
    end
  endtask

  // T36 TEST-045 REQ-SAFE-014: every injection with every select value. A row passes when exactly the chosen compare sees a difference
  // and the alarm of its checker comes. The select is chk_sel, bits 26:22 of i2c_sfty_inj; the queue of inj_que is que_sel
  bit cv_on = 0, hnd_q = 0; logic [30:0] cv_reg, cv_shd; logic [5:0] cv_que, cv_fsm; logic [4:0] cv_grp; logic [3:0] cv_pad; logic [9:0] cv_apb;
  always @(posedge clk) if (cv_on) begin
    #0.05; cv_reg |= dut.u_host.gen_reg_par.reg_par_err; cv_que |= dut.u_host.w_out_vld & dut.u_host.reg_out_perr;
    cv_fsm |= {dut.gen_sfty.w_sbus_fsm_err, dut.gen_tgt.u_tgt.w_arp_err, dut.gen_tgt.u_tgt.w_hnd_err, dut.w_tgt_fsm_err & ~hnd_q, dut.w_bit_fsm_err, dut.w_cmd_fsm_err}; hnd_q = dut.gen_tgt.u_tgt.w_hnd_err | dut.gen_tgt.u_tgt.w_arp_err;
    cv_grp |= `DCL.w_grp_bad; cv_pad |= {`MON.w_line_bad, `MON.w_oe_bad};
`ifdef TB_ASIL_D
    cv_shd |= `BUS.gen_copy.reg_copy_bad;
`endif
  end
  // Parity groups of the APB port that are wrong at the check of a refused setup phase. The received parity is right in this test
  always @(posedge pclk) if (cv_on && dut.u_glue.gen_apb_par.w_setup_err) cv_apb |= dut.u_glue.gen_apb_par.w_flip;
  int mx_ok, mx_n;
  task automatic cv_begin(); cv_reg = 0; cv_shd = 0; cv_que = 0; cv_fsm = 0; cv_grp = 0; cv_pad = 0; cv_apb = 0; cv_on = 1; endtask
  task automatic row(input string s, input logic [31:0] got, input logic [31:0] want, input int al);
    logic [31:0] q; cv_on = 0; rd(SFRAW, q); mx_n++; if (got == want && (q & al) == al) mx_ok++;
    eq(got, want, {s, ": compare that sees the error"}); eq(q & al, al, {s, ": alarm bit"}); rd(SFSTS, st); eq(st[1], 0, {s, ": used once"});
  endtask
  task automatic sub(input string s); $display("MATRIX %s: %0d of %0d compares reached", s, mx_ok, mx_n); mx_ok = 0; mx_n = 0; endtask
  task automatic lk_open(); reset_ip(); lb_on(); wr(SFKEY, KEY); cyc(20); eq(dut.w_sfty_raw, 0, "no alarm before the injection"); endtask
  logic [15:0] nc[] = '{{8'd10, 8'd4}, {8'd10, 8'd6}, {8'd10, 8'd31}, {8'd4, 8'd4}, {8'd4, 8'd31}, {8'd9, 8'd10}, {8'd9, 8'd31}, {8'd3, 8'd3}, {8'd3, 8'd31}, {8'd7, 8'd2}, {8'd6, 8'd31}};
  task automatic t_smat();
    logic [31:0] q; tname = "injection matrix"; mx_ok = 0; mx_n = 0;
    for (int k = 1; k <= 6; k++) begin lk_open(); wr(SFINJ, k << 16); wr(FINJ, 4); cyc(3); cv_begin(); lb_xfer(-1, -1, "inj_que"); row($sformatf("inj_que %0d", k), cv_que, 1 << (k - 1), A_QPAR); end sub("SM-02 queue parity");
    for (int k = 1; k <= 31; k++) begin lk_open(); wr(SFINJ, k << 22); cv_begin(); wr(FINJ, 2); cyc(20); row($sformatf("inj_reg %0d", k), cv_reg, 1 << (k - 1), A_REG); end sub("SM-03 register parity");
    for (int k = 0; k <= 5; k++) if (k != 4 || P_ARP) begin lk_open(); cv_begin(); inj(10, k << 22); cyc(20); row($sformatf("inj_fsm %0d", k), cv_fsm, 1 << k, A_FSM); end sub("SM-04 state check");
    for (int k = 0; k <= 2; k++) begin lk_open(); cv_begin(); inj(3, k << 22); cyc(20); row($sformatf("inj_dcls_eng %0d", k), cv_grp, 1 << k, A_ENG); eq(st[18:16], k + 1, "dcls_grp"); end sub("SM-09A engine lockstep");
`ifdef TB_ASIL_D
    for (int k = 0; k <= 1; k++) begin lk_open(); cv_begin(); inj(7, k << 22); cyc(20); row($sformatf("inj_dcls_host %0d", k), cv_grp, 8 << k, A_HOST); eq(st[18:16], k + 4, "dcls_grp"); end sub("SM-09B host lockstep");
    for (int k = 0; k <= 30; k++) begin lk_open(); cv_begin(); inj(6, k << 22); cyc(20); row($sformatf("inj_csr_shadow %0d", k), cv_shd, 1 << k, A_SHD); end sub("SM-08 register copy");
`endif
    for (int k = 0; k <= 3; k++) begin lk_open(); cv_begin(); inj(4, k << 22); #3000; row($sformatf("inj_pad %0d", k), cv_pad, 1 << k, A_PAD); end sub("SM-10 pad monitor");
    // APB parity: groups 5 to 9 belong to a write, so the read before it is not refused
    for (int k = 0; k <= 9; k++) begin
      lk_open(); inj(9, k << 22); cyc(20); cv_begin(); rd(TICK, q); eq(apb_err_seen, k < 5, "read refused"); wr(TICK, 'h55); eq(apb_err_seen, k >= 5, "write refused"); cyc(20);
      row($sformatf("inj_apb_par %0d", k), cv_apb, 1 << k, A_APB); exp_rd(TICK, (k >= 5) ? 100 : 'h55, "refused write changes nothing");
    end sub("SM-01 APB parity");
    // selections without a compare: dropped at once, no alarm
    lk_open();
    foreach (nc[i]) if (!(nc[i] == {8'd10, 8'd4} && P_ARP)) begin inj(int'(nc[i][15:8]), int'(nc[i][7:0]) << 22); cyc(20); rd(SFINJ, q); eq(q[12:0], 0, $sformatf("injection %0d selection %0d is dropped", nc[i][15:8], nc[i][7:0])); eq(q[26:22], nc[i][7:0], "chk_sel reads back"); rd(SFSTS, st); eq(st[2:0], 1, "not armed, not refused"); end
    wr(SFINJ, 7 << 16); wr(FINJ, 4); cyc(20); exp_rd(FINJ, 0, "inj_que selection 7 is dropped"); alm(0, "dropped injections"); lb_xfer(0, 0, "after dropped injections"); alm(0, "transfer after dropped injections");
    // locked, and in a frame: every selection is refused
    wr(SFKEY, 0); cyc(20); for (int b = 3; b <= 10; b++) if (b != 5 && b != 8) begin inj(b, 1 << 22); rd(SFSTS, st); eq(st[2:0], 4, $sformatf("injection %0d selection 1 without the key", b)); end
    wr(SFINJ, 1 << 22); wr(FINJ, 2); cyc(20); exp_rd(FINJ, 0, "inj_reg refused"); wr(SFKEY, KEY); cyc(20);
    wr(TX, 32'h44332211); cmd('h33, 0, 4, C_STOP); #5000; inj(4, 3 << 22); rd(SFSTS, st); eq(st[2:0], 5, "line injection refused in a frame"); rsp(q); eq(q[3:0], 0, "frame is good"); #3000; lb_drain(); alm(0, "refused injections");
  endtask

  task automatic run_sfty(input int t);
    case (t)
      20: t_sque(); 21: t_sbus(); 23: t_slock(); 24: t_spad(); 26: t_swdt(); 27: t_salm(); 28: t_sinj(); 29: t_sword(); 30: t_sact(); 31: t_sirq(); 34: t_ssafe(); 35: t_swdp(); 36: t_smat();
`ifdef TB_ASIL_D
      22: t_sshd(); 25: t_swake();
`endif
      default: chk(0, "no such test");
    endcase
  endtask

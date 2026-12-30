  localparam int S = 'h1000, E = 'h2000, N = 'h100;
  int ln[9] = '{0, 1, 2, 3, 4, 5, 7, 64, 255};
  real rt[7] = '{0.083, 0.3, 0.77, 1.0, 1.7, 5.3, 12.0};
  byte unsigned d[$], q[$]; int e[$]; logic [31:0] v; bit b;
  function automatic byte unsigned rb(); return byte'($urandom); endfunction
  task automatic on(input logic [31:0] c); wr(CFG, c); #2000; endtask

  // T1 REQ-FUNC-001/002: commands of all kinds against the target model
  task automatic t_xfer();
    byte unsigned w[$]; int n; tname = "xfer"; fast(); on(1);
    // register read of section 11.2.4
    bt_tx = {8'h11, 8'h22, 8'h33, 8'h44}; wr(TX, 32'h10); cmd('h50, 0, 1, 0); cmd('h50, 1, 4, C_STOP);
    resp(1, 0, "offset"); resp(4, 0, "read"); exp_rd(RX, 32'h44332211, "read data");
    #2000; mon_exp({S, 'hA0, 'h10, S, 'hA1, 'h11, 'h22, 'h33, 'h144, E}, "register read"); eq(bt_rx.size(), 1, "one byte at the target");
    // lengths, with and without STOP
    foreach (ln[i]) begin
      n = ln[i]; w = {}; repeat (n) w.push_back(rb()); bt_rx = {};
      fork tx_bytes(w); cmd('h50, 0, n, (i % 2) ? 0 : C_STOP); join
      resp(n, 0, $sformatf("write %0d", n)); eq(bt_rx == w, 1, "written bytes");
      bt_tx = w; cmd('h50, 1, n, C_STOP); if (n > 0) begin rx_bytes(n, q); eq(q == w, 1, $sformatf("read bytes %0d", n)); end resp(n, 0, $sformatf("read %0d", n));
    end
    #2000; mon = {};
    // block read: the first byte is the length
    bt_tx = {8'd3, 8'hA1, 8'hA2, 8'hA3, 8'hEE}; cmd('h50, 1, 32, C_BLK | C_STOP); resp(4, 0, "block"); exp_rd(RX, 32'hA3A2A103, "block data");
    bt_tx = {8'd33, 8'hA1}; cmd('h50, 1, 32, C_BLK | C_STOP); resp(-1, 7, "block too long"); poll(STS, 2, 2, 1e5, "halted"); wr(ACT, 'h82); poll(ACT, 'h3FF, 0, 1e5, "resume");
    bt_tx = {8'd0, 8'hA1}; cmd('h50, 1, 32, C_BLK | C_STOP); resp(-1, 7, "block of 0"); wr(ACT, 'h82); poll(ACT, 'h3FF, 0, 1e5, "resume");
    // PERF-002: command to START on a free bus with an empty queue
    lat_max = 0; repeat (4) begin #3000; cmd('h50, 0, 0, C_STOP); resp(0, 0, "latency"); end chk(lat_max > 0, "latency measured"); $display("INFO command to START: %0d core cycles", lat_max); chk(lat_max <= 12, $sformatf("PERF-002: %0d cycles", lat_max));
    // 10-bit address
    #2000; mon = {}; bt_10 = 1; bt_rx = {}; bt_tx = {8'h5A, 8'hC3}; wr(TX, 32'h77); cmd('h2A5, 0, 1, C_10); cmd('h2A5, 1, 2, C_10 | C_STOP);
    resp(1, 0, "10-bit write"); resp(2, 0, "10-bit read"); exp_rd(RX, 32'hC35A, "10-bit data"); #2000;
    mon_exp({S, 'hF4, 'hA5, 'h77, S, 'hF4, 'hA5, S, 'hF5, 'h5A, 'h1C3, E}, "10-bit frame"); bt_10 = 0;
    // stretching target: no bit is lost
    bt_stretch = 3000; bt_rx = {}; wr(TX, 32'h04030201); bt_tx = {8'h99, 8'h66}; cmd('h50, 0, 4, 0); cmd('h50, 1, 2, C_STOP); resp(4, 0, "stretched write"); resp(2, 0, "stretched read");
    exp_rd(RX, 32'h6699, "stretched data"); q = {8'h01, 8'h02, 8'h03, 8'h04}; eq(bt_rx == q, 1, "stretched bytes"); bt_stretch = 0;
    exp_rd(LVL, 0, "queues empty");
  endtask

  // T2 REQ-FUNC-011: SMBus checksum as controller
  task automatic t_pec();
    byte unsigned w[$]; tname = "pec"; fast(); on(1);
    for (int i = 0; i < 6; i++) begin
      bit bad; bad = i[0]; bt_rx = {}; w = {8'hA0, 8'h07, 8'hA1, 8'd4, rb(), rb(), rb(), rb()};
      bt_tx = {}; for (int k = 3; k < 8; k++) bt_tx.push_back(w[k]); bt_tx.push_back(crc(w) ^ (bad ? 8'h10 : 8'h00));
      wr(TX, 7); cmd('h50, 0, 1, 0); cmd('h50, 1, 32, C_BLK | C_PEC | C_STOP); resp(1, 0, "code"); resp(5, bad ? 4 : 0, "block read");
      rx_bytes(5, q); for (int k = 0; k < 5; k++) eq(q[k], w[k + 3], "block byte");
      if (bad) begin wr(ACT, 2); poll(ACT, 2, 0, 1e5, "resume"); end
    end
    // write with checksum, accepted and refused
    w = {8'hA0, 8'h12, 8'h34, 8'h56}; bt_rx = {}; wr(TX, 32'h563412); cmd('h50, 0, 3, C_PEC | C_STOP); resp(3, 0, "write"); eq(bt_rx.size(), 4, "bytes"); eq(bt_rx[3], crc(w), "checksum on the bus");
    bt_nack_at = 3; wr(TX, 32'h563412); cmd('h50, 0, 3, C_PEC | C_STOP); resp(3, 2, "refused checksum"); bt_nack_at = -1;
  endtask

  // T3 REQ-FUNC-005, section 12: refused address, repeats, scan, halt, abort, illegal commands
  task automatic t_nack();
    tname = "nack"; fast(); on(1);
    // the first frame after a reset waits for the programmed bus free time, not for the reset value of the timer
    begin realtime t0; cmd('h50, 0, 0, C_STOP); t0 = $realtime; fork begin fork @(negedge sda); #(200_000); join_any disable fork; end join chk($realtime - t0 < 20_000, "first START after a reset is not late"); resp(0, 0, "first frame"); end
    cmd('h51, 0, 0, C_STOP); resp(0, 1, "no device"); poll(STS, 2, 2, 1e5, "halted"); eq(i_ctl, 0, "no interrupt without enable");
    cmd('h50, 0, 0, C_STOP); #20000; exp_rd(LVL, 1, "queue waits in halt"); wr(ACT, 2); resp(0, 0, "after resume");
    for (int k = 0; k < 5; k++) begin
      mon = {}; wr(CCFG, 3 << 8); bt_nack_addr = k; cmd('h50, 0, 0, C_STOP); resp(0, k > 3 ? 1 : 0, "repeats"); #3000; e = {};
      for (int i = 0; i < (k > 3 ? 4 : k); i++) begin e.push_back(S); e.push_back('h1A0); e.push_back(E); end if (k <= 3) begin e.push_back(S); e.push_back('hA0); e.push_back(E); end
      mon_exp(e, "repeat frames"); bt_nack_addr = 0; if (k > 3) wr(ACT, 2);
    end
    wr(CCFG, 'h10); for (int a = 'h4E; a < 'h53; a++) cmd(a[9:0], 0, 0, C_STOP);
    for (int a = 'h4E; a < 'h53; a++) resp(0, a == 'h50 ? 0 : 1, "scan");
    #3000; rd(STS, v); eq(v[1], 0, "scan does not halt");
    // nack_go has no effect on a command with write data: the engine halts, so the data stay with their command
    wr(TX, 32'h77); cmd('h51, 0, 1, C_STOP); resp(0, 1, "write with data"); poll(STS, 2, 2, 1e5, "halted with nack_go"); rd(LVL, v); eq(v[23:16], 1, "data are still queued"); wr(ACT, 'h42); poll(ACT, 'h3FF, 0, 1e5, "clear"); cmd('h51, 1, 1, C_STOP); resp(0, 1, "read"); #1000; rd(STS, v); eq(v[1], 0, "a read is passed over");
    wr(CCFG, 0);
    bt_nack_at = 1; wr(TX, 32'h030201); cmd('h50, 0, 3, C_STOP); resp(1, 2, "data refused"); bt_nack_at = -1; wr(ACT, 'h42); poll(ACT, 'h3FF, 0, 1e5, "clear");
    // abort of a long read: STOP at the next byte border, partial data are delivered
    bt_tx = {}; repeat (40) bt_tx.push_back(8'h3C); mon = {}; cmd('h50, 1, 40, C_STOP); #40000; wr(ACT, 1); poll(ACT, 1, 0, 1e5, "abort done"); resp(-1, 9, "abort"); #3000;
    eq(mon[mon.size() - 1], E, "STOP after abort"); eq(mon[mon.size() - 2][8], 1, "last byte refused"); rd(RAW, v); eq(v[13], 1, "abort_done"); wr(ACT, 'h82); poll(ACT, 'h3FF, 0, 1e5, "clear"); bt_tx = {};
    // illegal: checksum of a block write in 10-bit, block write, High-speed not chosen: only the queue answers
    mon = {}; cmd('h50, 0, 4, C_BLK | C_STOP); resp(0, 8, "block write is illegal"); eq(mon.size(), 0, "nothing sent"); wr(ACT, 2);
    // full queue and empty queue
    wr(RAW, '1); exp_rd(RX, 0, "empty read"); rd(RAW, v); eq(v[6:5], 2, "underflow");
    for (int i = 0; i < P_DD; i++) wr(TX, i); rd(LVL, v); eq(v[23:16], P_DD, "transmit queue full"); wr(TX, 'h999); rd(RAW, v); eq(v[5], 1, "overflow"); rd(LVL, v); eq(v[23:16], P_DD, "level stays");
    bt_rx = {}; cmd('h50, 0, 4 * P_DD, C_STOP); resp(4 * P_DD, 0, "whole queue"); for (int i = 0; i < P_DD; i++) eq(bt_rx[4 * i], i, "order");
  endtask

  // T4 REQ-FUNC-004/005: a second controller on the bus
  task automatic t_arb();
    logic [7:0] a2; bit r; tname = "arb"; fast(); on(1); h = 500;
    // The other controller addresses 0x20 and 0x4x: it wins in a known bit; the lost frame is repeated
    for (int k = 0; k < 4; k++) begin
      a2 = (k == 0) ? 8'h40 : (k == 1) ? 8'h80 : (k == 2) ? 8'h9E : 8'h50; wr(RAW, '1); wr(CCFG, (k == 3) ? 0 : 2); mon = {}; bt_rx = {}; wr(TX, 'h5C); cmd('h50, 0, 1, C_STOP);
      @(negedge sda); bc_sda = 0; #(h); bc_scl = 0; #(h/4); for (int i = 7; i >= 0; i--) bc_bit(a2[i], r); bc_bit(1, r); eq(r, 1, "no device"); bc_stop();
      eq(bc_lost, 0, "the winner keeps its frame"); resp((k == 3) ? 0 : 1, (k == 3) ? 3 : 0, "after the loss"); rd(RAW, v); eq(v[7], 1, "arb_lost"); #5000;
      if (k == 3) begin mon_exp({S, N | a2, E}, "only the winner"); wr(ACT, 'h42); poll(ACT, 'h42, 0, 1e5, "clear"); end else mon_exp({S, N | a2, E, S, 'hA0, 'h5C, E}, "winner, then the repeat");
    end
    // a command during a foreign frame waits for its end
    bc_start(); bc_w(8'h42, 0, "foreign"); wr(TX, 1); cmd('h50, 0, 1, C_STOP); #20000; rd(STS, v); eq(v[2], 0, "not owner"); eq(v[3], 1, "bus busy"); mon = {}; bc_stop(); resp(1, 0, "after the foreign frame");
    #3000; mon_exp({E, S, 'hA0, 'h01, E}, "waits for the STOP");
    // loss in the first data byte ends with error 0x3, count 0
    wr(CCFG, 7); wr(TX, 'hFF00); cmd('h50, 0, 2, C_STOP); @(negedge sda); repeat (18) @(posedge scl); @(negedge scl); #100; x_sda = 0; resp(1, 3, "loss in the second data byte"); #100; x_scl = 0; #500; x_scl = 1; #500; x_sda = 1; #5000;
    wr(ACT, 2);
  endtask

  // T5 REQ-FUNC-006: High-speed as controller and as target
  task automatic t_hs();
    logic [7:0] w; tname = "hs"; fast(); wr(CCFG, 5 << 16); bt_hd = 20; on(1); t_rise = 20;
    bt_rx = {}; bt_tx = {8'hDE, 8'hAD}; wr(TX, 'h0B0A); mon = {}; cmd('h50, 0, 2, C_HS); cmd('h50, 1, 2, C_HS | C_STOP); fork begin repeat (12) @(posedge scl); eq(scs, 1, "current source on"); eq(fsel, 1, "10 ns filter"); end join
    resp(2, 0, "hs write"); resp(2, 0, "hs read"); exp_rd(RX, 32'hADDE, "hs data"); #3000; eq(scs, 0, "current source off"); eq(fsel, 0, "50 ns filter");
    mon_exp({S, 'h10D, S, 'hA0, 'h0A, 'h0B, S, 'hA1, 'hDE, 'h1AD, E}, "hs frame"); q = {8'h0A, 8'h0B}; eq(bt_rx == q, 1, "hs bytes");
    bt_hd = 100; wr(CFG, 0); poll(CFG, 3, 0, 1e5, "off"); if (P_TGT == 0) return;
    // target in High-speed mode
    wr(TADDR, 32'h8000_0033); wr(TCTL, 1 << 5); on(2); mon = {}; h = 500; bc_start(); bc_w(8'h0D, 0, "code"); h = 250; bc_start(); bc_w(8'h66, 1, "hs address"); bc_w(8'h81, 1, "d0"); bc_w(8'h42, 1, "d1"); wr(TTX, 'h7E); wr(TTX, 'h13C);
    bc_start(); bc_w(8'h67, 1, "hs read"); bc_r(8'h7E, 1, "r0"); bc_r(8'h3C, 0, "r1"); bc_stop(); trx(0, 1, 8'h66, "start"); trx(0, 0, 8'h81, "d0"); trx(0, 0, 8'h42, "d1"); trx(0, 4, 8'h67, "rs"); trx(0, 5, 0, "stop");
    // without the option the whole High-speed frame is ignored
    wr(TCTL, 0); h = 500; bc_start(); bc_w(8'h0D, 0, "code"); bc_start(); bc_w(8'h66, 0, "ignored"); bc_stop(); bc_start(); bc_w(8'h66, 1, "back"); bc_stop();
  endtask

  // T6 REQ-FUNC-007: Ultra Fast-mode
  task automatic t_ufm();
    byte unsigned w[$]; tname = "ufm"; fast(); set_tm(10, 10, 6, 6, 6, 10, 1, 2); ufm = 1; bt_on = 0; wr(CFG, 32'h20); on(32'h21); w = {}; repeat (12) w.push_back(rb()); mon = {}; tm_clear();
    fork tx_bytes(w); cmd('h3A, 0, 12, C_STOP); join resp(12, 0, "ufm write"); #1000; e = {S, 'h174}; foreach (w[i]) e.push_back(N | w[i]); e.push_back(E); mon_exp(e, "ufm frame"); eq($rtoi(mn_per + 0.5), 200, "period = low + high");
    cmd('h3A, 1, 1, C_STOP); resp(0, 8, "read is illegal"); wr(ACT, 2); cmd('h3A, 0, 0, C_STOP | C_HS); resp(0, 8, "hs is illegal"); wr(ACT, 2); #1000; eq(mon.size(), 0, "nothing sent"); wr(CFG, 32'h20); poll(CFG, 1, 0, 1e5, "off");
  endtask

  // T7 REQ-FUNC-008: target addresses, sources, reads, repeated START
  task automatic t_tgt();
    tname = "target"; fast(); bt_on = 0;
    wr(TADDR, 32'h8000_0033); wr(TADDR + 4, 32'h8007_0040); wr(TADDR + 8, 32'hC000_01C5); wr(TADDR + 12, 32'h0000_0055); wr(TCTL, 'h40); on(2);
    bc_start(); bc_w(8'h66, 1, "entry 0"); bc_w(8'h01, 1, "d"); bc_w(8'h80, 1, "d"); bc_stop(); trx(0, 1, 'h66, "start"); trx(0, 0, 'h01, "d"); trx(0, 0, 'h80, "d"); trx(0, 5, 0, "stop"); rd(TRAW, v); eq(v[1:0], 3, "match and stop"); wr(TRAW, '1);
    for (int a = 'h3E; a < 'h4A; a++) begin bc_start(); bc_w({a[6:0], 1'b0}, a >= 'h40 && a <= 'h47, $sformatf("mask %0h", a)); bc_stop(); if (a >= 'h40 && a <= 'h47) begin trx(1, 1, a * 2, "mask"); trx(1, 5, 0, "stop"); end end
    bc_start(); bc_w(8'hAA, 0, "entry 3 is off"); bc_stop(); bc_start(); bc_w(8'h10, 0, "host is off"); bc_stop();
    bc_start(); bc_w(8'h00, 1, "general call"); bc_w(8'h06, 1, "d"); bc_stop(); trx(4, 1, 0, "gc"); trx(4, 0, 6, "gc"); trx(4, 5, 0, "gc");
    bc_start(); bc_w(8'h01, 0, "START byte is not acknowledged"); bc_start(); bc_w(8'h66, 1, "after START byte"); bc_stop(); trx(0, 1, 'h66, "sb"); trx(0, 5, 0, "sb");
    // 10-bit write, then repeated START with read
    bc_start(); bc_w(8'hF2, 1, "ten 1"); bc_w(8'hC5, 1, "ten 2"); bc_w(8'h4D, 1, "ten d"); wr(TTX, 'h5A); wr(TTX, 'h1A5); bc_start(); bc_w(8'hF3, 1, "ten rd"); bc_r(8'h5A, 1, "t0"); bc_r(8'hA5, 0, "t1"); bc_stop();
    trx(2, 1, 'hC5, "ten"); trx(2, 0, 'h4D, "ten"); trx(2, 4, 'hF3, "ten"); trx(2, 5, 0, "ten");
    bc_start(); bc_w(8'hF2, 1, "ten 1"); bc_w(8'hC4, 0, "other device"); bc_stop(); bc_start(); bc_w(8'hF3, 0, "read without address"); bc_stop();
    // read with an empty queue: SCL is held, then software fills it
    wr(TRAW, '1); bc_start(); bc_w(8'h67, 1, "read"); fork bc_r(8'h9C, 0, "late"); begin #10000; eq(scl, 0, "SCL held"); rd(TRAW, v); eq(v[5], 1, "t_tx_wait"); wr(TTX, 'h9C); end join bc_stop(); trx(0, 2, 'h67, "rd"); trx(0, 5, 0, "rd");
    wr(TCTL, 'h48); bc_start(); bc_w(8'h67, 1, "read"); bc_r(8'hFF, 1, "empty"); wr(TTX, 'h21); bc_r(8'hFF, 1, "loaded before"); bc_r(8'h21, 0, "then data"); bc_stop(); trx(0, 2, 'h67, "rd"); trx(0, 5, 0, "rd");
    // full receive queue: hold, then refuse
    wr(TCTL, 'h44 & ~4); bc_start(); bc_w(8'h66, 1, "a"); for (int i = 0; i < 63; i++) bc_w(i[7:0], 1, "fill"); fork bc_w(8'hEE, 1, "waits"); begin #15000; eq(scl, 0, "SCL held when full"); trx(0, 1, 'h66, "first"); end join
    wr(TCTL, 'h44); bc_w(8'hEF, 0, "refused"); bc_stop(); rd(TRAW, v); eq(v[6], 1, "t_ovf"); for (int i = 0; i < 63; i++) trx(0, 0, i, "drain"); trx(0, 0, 'hEE, "drain"); trx(0, 7, 0, "stop with error");
    // disable during a frame: the frame ends first
    bc_start(); bc_w(8'h66, 1, "a"); wr(CFG, 0); rd(CFG, v); eq(v[1], 1, "still on"); bc_w(8'h12, 1, "still served"); bc_stop(); poll(CFG, 2, 0, 1e5, "off after the frame"); bc_start(); bc_w(8'h66, 0, "off"); bc_stop();
    trx(0, 1, 'h66, "z"); trx(0, 0, 'h12, "z"); trx(0, 5, 0, "z"); exp_rd(TRX, 0, "queue empty");
  endtask

  // T8 REQ-FUNC-009/011: acknowledge decision and checksum as target
  task automatic t_ack();
    byte unsigned w[$]; tname = "tgt ack+pec"; fast(); bt_on = 0; wr(TADDR, 32'h8000_0033); wr(TCTL, 3); on(2);
    fork begin bc_start(); bc_w(8'h66, 1, "a"); bc_w(8'h5A, 1, "b"); bc_w(8'h5B, 0, "c"); bc_stop(); end
      begin for (int i = 0; i < 3; i++) begin poll(TRAW, 'h10, 'h10, 1e5, "t_ack_req"); #(i * 4000); eq(scl, 0, "SCL held"); rd(TSTS, v); eq(v[6], 1, "ack hold"); if (i > 0) eq(v[16:8], i, "t_cnt"); wr(TRAW, 'h10); wr(TACK, i == 2 ? 1 : 3); end end join
    trx(0, 1, 'h66, "k"); trx(0, 0, 'h5A, "k"); trx(0, 0, 'h5B, "k"); trx(0, 5, 0, "k");
    // 10-bit address with a decision of software, which comes late: accepted, refused, and the option is cleared during the wait
    wr(TADDR + 8, 32'hC000_01C5); wr(TCTL, 1);
    for (int i = 0; i < 3; i++) begin
      fork begin bc_start(); bc_w(8'hF2, 1, "ten 1"); bc_w(8'hC5, i != 1, "ten 2"); if (i != 1) bc_w(8'h3C, 1, "ten data"); bc_stop(); end
        begin poll(TRAW, 'h10, 'h10, 1e5, "ten request"); #5000; eq(scl, 0, "SCL held"); wr(TRAW, 'h10); if (i == 2) wr(TCTL, 0); else wr(TACK, i == 1 ? 1 : 3); end join
      trx(2, 1, 'hC5, "ten"); if (i != 1) trx(2, 0, 'h3C, "ten"); trx(2, 5, 0, "ten"); exp_rd(TRX, 0, "nothing more"); wr(TCTL, 1);
    end
    wr(TADDR + 8, 0);
    // received checksum, right and wrong
    wr(TCTL, 1 << 9);
    for (int i = 0; i < 4; i++) begin
      w = {8'h66, rb(), rb()}; bc_start(); bc_w(8'h66, 1, "a"); bc_w(w[1], 1, "b"); bc_w(w[2], 1, "c"); bc_w(crc(w) ^ (i[0] ? 8'h01 : 8'h00), 1, "p"); rd(TSTS, v); eq(v[4], !i[0], "t_crc_ok"); bc_stop(); trx(0, 1, 'h66, "p"); trx(0, 0, w[1], "p"); trx(0, 0, w[2], "p"); trx(0, 0, crc(w) ^ i[0], "p"); trx(0, i[0] ? 6 : 5, 0, "p");
    end
    rd(TRAW, v); eq(v[7], 1, "t_pec_err"); wr(TPEC, 2); w = {8'h66, 8'h77}; bc_start(); bc_w(8'h66, 1, "a"); bc_w(8'h77, 1, "b"); bc_w(~crc(w), 0, "wrong checksum refused at its position"); bc_stop(); repeat (4) rd(TRX, v); wr(TPEC, 0);
    // read with checksum over both parts of the message
    w = {8'h66, 8'h07, 8'h67, 8'hC1, 8'hC2}; wr(TTX, 'hC1); wr(TTX, 'h1C2); bc_start(); bc_w(8'h66, 1, "a"); bc_w(8'h07, 1, "code"); bc_start(); bc_w(8'h67, 1, "r"); bc_r(8'hC1, 1, "d"); bc_r(8'hC2, 1, "d"); bc_r(crc(w), 1, "checksum"); bc_r(8'hFF, 0, "after it"); bc_stop();
  endtask

  // T9 REQ-FUNC-010: wake-up with stopped clocks
  task automatic t_wake();
    tname = "wake"; fast(); bt_on = 0; wr(TADDR, 32'h8000_0033); on(2);
    for (int i = 0; i < 6; i++) begin
      wr(TWAKE, 1); poll(TWAKE, 'h30, 'h10, 1e5, "armed"); #100; eq(cidle, 1, "clock may stop"); clk_on = 0; pclk_on = 0; #1000;
      bc_start(); bc_w(8'h88, 0, "foreign"); bc_w(8'h66, 0, "own address as data"); bc_stop(); eq(wreq, 0, "no wake-up"); bc_start(); if (i == 1) begin bc_w(8'h44, 0, "x"); bc_start(); end
      fork begin bc_w(8'h66, 1, "wake address"); bc_w(8'h4B, 1, "data"); bc_stop(); end begin wait (wreq); #(i * 9000); eq(scl, 0, "SCL held without a clock"); clk_on = 1; pclk_on = 1; end join
      trx(0, 1, 'h66, "w"); trx(0, 0, 'h4B, "w"); trx(0, 5, 0, "w"); eq(wreq, 0, "request ends"); rd(TRAW, v); eq(v[11], 1, "t_wake"); wr(TRAW, '1); rd(TWAKE, v); eq(v[5:0], 0, "arm cleared"); exp_rd(TRX, 0, "nothing more");
      bc_start(); bc_w(8'h66, 1, "core search again"); bc_stop(); trx(0, 1, 'h66, "c"); trx(0, 5, 0, "c");
    end
    wr(TWAKE, 1); poll(TWAKE, 'h30, 'h10, 1e5, "armed"); wr(TWAKE, 0); poll(TWAKE, 'h30, 0, 1e5, "disarmed"); bc_start(); bc_w(8'h66, 1, "after disarm"); bc_stop(); repeat (2) rd(TRX, v);
    // START close to the arming: the frame is never lost
    for (int i = 0; i < 24; i++) begin fork begin bc_start(); bc_w(8'h66, 1, "race"); bc_stop(); end begin #(600 + i * 25); wr(TWAKE, 1); end join #1000; trx(0, 1, 'h66, "race"); trx(0, 5, 0, "race"); wr(TWAKE, 0); poll(TWAKE, 'h31, 0, 1e5, "idle"); end
  endtask

  // T10 REQ-FUNC-012: alert response and host notify
  task automatic t_alert();
    logic [7:0] g; tname = "alert"; fast(); bt_on = 0; wr(TADDR, 32'h8000_0033); wr(TCTL, 1 << 7); wr(TALERT, 'h67); on(2); #100; eq(alert_n, 0, "alert line");
    bc_start(); bc_w(8'h19, 1, "alert response"); bc_rx(8'h20, g, 0); bc_stop(); eq(g, 8'h20, "lower address wins"); eq(alert_n, 0, "loser keeps the line"); rd(TRAW, v); eq(v[8], 1, "t_arb"); trx(7, 2, 'h19, "a"); trx(7, 7, 0, "a");
    bc_start(); bc_w(8'h19, 1, "alert response"); bc_rx(8'hFF, g, 0); bc_stop(); eq(g, 8'h66, "own address"); #100; eq(alert_n, 1, "line released"); rd(TRAW, v); eq(v[12], 1, "t_alert_ok"); rd(TALERT, v); eq(v[0], 0, "req cleared"); trx(7, 2, 'h19, "a"); trx(7, 5, 0, "a");
    bc_start(); bc_w(8'h19, 0, "no request, no answer"); bc_stop();
    wr(TRAW, '1); bc_start(); bc_w(8'h10, 1, "host"); bc_w(8'h66, 1, "d"); bc_w(8'h12, 1, "d"); bc_w(8'h34, 1, "d"); bc_stop(); rd(TRAW, v); eq(v[13], 1, "t_host_ntf"); trx(5, 1, 'h10, "h"); trx(5, 0, 'h66, "h"); trx(5, 0, 'h12, "h"); trx(5, 0, 'h34, "h"); trx(5, 5, 0, "h");
    wr(RAW, '1); #100; x_alert = 0; #1000; rd(RAW, v); eq(v[12], 1, "alert event"); rd(STS, v); eq(v[6], 1, "alert level"); x_alert = 1;
  endtask

  // T11 REQ-ERR-001/002: time-outs and bus recovery
  task automatic t_to();
    tname = "timeout"; fast(); wr(TOLOW, (5 << 16) | 100); on(1);
    x_scl = 1; bt_kill_at = 1; bt_rx = {}; wr(TX, 32'h030201); cmd('h50, 0, 3, C_STOP); resp(1, 5, "SCL stuck low"); eq(soe | daoe, 0, "lines released"); rd(RAW, v); eq(v[8], 1, "low_to"); bt_kill_at = -1; bt_scl = 1; bt_st = 0; bt_sn = 1; #20000; wr(ACT, 'h42); wr(RAW, '1);
    // empty transmit queue: error 0x6 only above ext_ctrl
    wr(TOLOW, 0); wr(TOEXT, 50 << 16); cmd('h50, 0, 4, C_STOP); #30000; wr(TX, 32'h55); resp(4, 0, "short wait"); cmd('h50, 0, 4, C_STOP); resp(0, 6, "long wait"); rd(RAW, v); eq(v[9], 1, "ext_to"); #20000; wr(ACT, 2); wr(TOEXT, 0); bt_st = 0; bt_sn = 1;
    // SDA stuck for k pulses
    wr(TOLOW, (5 << 16) | 60);
    for (int k = 0; k < 11; k++) begin
      wr(RAW, '1); #10000; x_sda = 0; #1000; wr(ACT, 4);
      fork begin repeat (k == 10 ? 12 : k) @(negedge scl); #300; x_sda = 1; end begin #200; poll(ACT, 4, 0, 400000, "recover"); end join_any
      if (k < 10) begin #100; poll(ACT, 4, 0, 400000, "recover"); end rd(RAW, v); eq(v[11:10], k <= 9 ? 1 : 2, $sformatf("recovery after %0d pulses", k)); disable fork; x_sda = 1; #20000;
    end
    wr(ACT, 2); wr(RAW, '1); x_sda = 0; #1000; cmd('h50, 0, 0, C_STOP); resp(0, 10, "SDA stuck at the START"); x_sda = 1; #80000; wr(ACT, 2);
    fork wr(ACT, 8); begin @(negedge scl); @(posedge scl); #1; end join eq($rtoi((tm_scl_r - tm_scl_f) / 1000.0 + 0.5) >= 60, 1, "long low lasts low_max"); poll(ACT, 8, 0, 1e5, "rec_low"); rd(RAW, v); eq(v[10], 1, "rec_done"); #20000;
    wr(ACT, 2); cmd('h50, 0, 0, C_STOP); resp(0, 0, "works again");
    // time-outs as target
    if (P_TGT == 0) return;
    wr(CFG, 0); poll(CFG, 3, 0, 1e5, "off"); bt_on = 0; wr(TADDR, 32'h8000_0033); wr(TOLOW, 0); wr(TOEXT, 30); on(2); bc_start(); bc_w(8'h67, 1, "a"); bc_scl = 1; #50000; eq(scl, 1, "SCL released after ext_tgt"); rd(TRAW, v); eq(v[10], 1, "t_ext_to"); bc_scl = 0; #500; bc_stop(); trx(0, 2, 'h67, "e"); trx(0, 7, 0, "e");
    wr(TOEXT, 0); wr(TOLOW, 40); bc_start(); bc_w(8'h66, 1, "a"); #60000; rd(TRAW, v); eq(v[9], 1, "t_low_to"); trx(0, 1, 'h66, "l"); trx(0, 7, 0, "l"); bc_stop();
  endtask

  // T12 REQ-IF-003/004: interrupts, thresholds, DMA
  task automatic t_irq();
    int k; byte unsigned w[$]; tname = "irq+dma"; fast(); wr(THR, (2 << 24) | (4 << 16) | 0);
    for (int g = 0; g < 3; g++) begin int base, n; base = (g == 0) ? RAW : (g == 1) ? TRAW : SRAW; n = (g == 0) ? 14 : (g == 1) ? 16 : 4;
      if (g == 0) wr(THR, 0); if (g == 1) wr(TTHR, 0); wr(base, '1);
      for (int i = 0; i < n; i++) begin wr(base + 4, 1 << i); wr(base + 8, 1 << i); #100; exp_rd(base, 1 << i, "raw"); exp_rd(base + 12, 1 << i, "status"); eq({i_saf, i_tgt, i_ctl}, 1 << g, "interrupt pin"); wr(base, 1 << i); #100; exp_rd(base, 0, "cleared"); eq({i_saf, i_tgt, i_ctl}, 0, "pin low"); wr(base + 8, 0); end wr(base + 4, 0); end
    // DMA: one 32-bit word for each request
    wr(THR, (0 << 24) | (2 << 16)); on(1); bt_rx = {}; w = {}; repeat (40) w.push_back(rb()); wr(DMA, 1); cmd('h50, 0, 40, C_STOP);
    for (int i = 0; i < 10; i++) begin wait (d_tx); #($urandom % 5000); wr(TX, {w[4*i+3], w[4*i+2], w[4*i+1], w[4*i]}); @(posedge clk); #1; a_tx = 1; @(posedge clk); #1; a_tx = 0; eq(d_tx, 0, "request falls after the acknowledge"); end wr(DMA, 0);
    resp(40, 0, "dma write"); eq(bt_rx == w, 1, "dma bytes"); bt_tx = w; wr(DMA, 2); cmd('h50, 1, 40, C_STOP);
    for (int i = 0; i < 10; i++) begin wait (d_rx); #($urandom % 5000); exp_rd(RX, {w[4*i+3], w[4*i+2], w[4*i+1], w[4*i]}, "dma read"); @(posedge clk); #1; a_rx = 1; @(posedge clk); #1; a_rx = 0; eq(d_rx, 0, "request falls"); end wr(DMA, 0); resp(40, 0, "dma read");
    wr(RAW, '1); wr(IEN, 1); wr(THR, 1); cmd('h50, 0, 0, C_STOP); cmd('h50, 0, 0, C_STOP); #1000; eq(i_ctl, 0, "threshold not reached"); wait (i_ctl); resp(0, 0, "first"); resp(0, 0, "second"); wr(RAW, '1); #100; eq(i_ctl, 0, "served"); rd(RAW, v); eq(v[2], 0, "command queue event cleared");
    // target queues by DMA
    bt_on = 0; wr(CFG, 0); poll(CFG, 3, 0, 1e5, "off"); wr(TADDR, 32'h8000_0033); wr(TTHR, (0 << 16) | 1); wr(DMA, 12); on(2); wait (d_ttx); wr(TTX, 'h77); @(posedge clk); #1; a_ttx = 1; @(posedge clk); #1; a_ttx = 0; #100; bc_start(); bc_w(8'h67, 1, "a"); bc_r(8'h77, 0, "dma byte"); bc_stop(); eq(d_trx, 1, "receive request"); wr(DMA, 0); #100; eq(d_trx, 0, "request off");
  endtask

  // T13 REQ-SAFE-002/003/004: loopback self-test and fault injection of section 11.2.16
  task automatic selftest(input int err, input int kind);
    wr(TX, 32'h44332211); cmd('h33, 0, 4, C_PEC | C_STOP); resp(-1, err, "self-test"); #3000; if (kind >= 0) begin logic [31:0] z; for (int i = 0; i < 8; i++) begin rd(TRX, z); if (z[11:8] >= 5) break; end eq(z[11:8], kind, "STOP entry"); end
    if (err != 0) wr(ACT, 'h2 | 'h3F0); poll(ACT, 'h3FF, 0, 1e5, "ready"); wr(RAW, '1); wr(TRAW, '1);
  endtask
  task automatic t_self();
    tname = "self-test"; fast(); if (P_ASIL != 0) wr(SFKEY, 32'h5AFEC0DE); wr(TADDR, 32'h8000_0033); wr(TCTL, 1 << 9); wr(TOLOW, (3 << 16) | 1000); wr(CFG, 32'h140); on(32'h143);
    fork begin bc_start(); repeat (40) bc_w(8'h66, 0, "foreign traffic"); bc_stop(); end begin #3000; mon = {}; selftest(0, 5);
      wr(FINJ, 32); selftest(3, -1); exp_rd(FINJ, 0, "inj_arb used"); wr(ACT, 'h200); #100; wr(FINJ, 16); selftest(1, -1); exp_rd(FINJ, 0, "inj_nack used"); wr(ACT, 'h200); #100; wr(FINJ, 8); selftest(0, 6); wr(ACT, 'h200); #100;
      wr(SRAW, '1); wr(FINJ, 4); selftest(11, -1); rd(SRAW, v); eq(v[3:0], 4, "s_que_par"); wr(SRAW, '1); wr(FINJ, 2); #200; rd(SRAW, v); eq(v[3:0], 2, "s_reg_par"); fast(); wr(SRAW, '1); #100; exp_rd(SRAW, 0, "no fault after new writes"); wr(ACT, 'h200); #100;
      wr(FINJ, 1); wr(TOLOW, (3 << 16) | 5); selftest(5, -1); wr(TOLOW, 3 << 16); wr(ACT, 'h3F0); poll(ACT, 'h3FF, 0, 1e5, "ready"); selftest(0, 5); eq(soe | daoe | aoe, 0, "pads released"); end join
    // role change with parity protected registers: no false error
    wr(CFG, 32'h100); poll(CFG, 3, 0, 1e5, "off"); #200; exp_rd(SRAW, 0, "no register fault");
  endtask

  // T14 REQ-SAFE-002: one flipped bit in every protected register and in stored words
  task automatic t_flip();
    tname = "bit flips"; fast(); #200; wr(SRAW, '1); #100; exp_rd(SRAW, 0, "clean");
`define FLIP(P) begin @(negedge clk); dut.u_csr.P = dut.u_csr.P ^ 1; repeat (6) @(posedge clk); #1; dut.u_csr.P = dut.u_csr.P ^ 1; repeat (6) @(posedge clk); rd(SRAW, v); eq(v[3:0], 2, `"flip P`"); wr(SRAW, '1); end
`include "tb_i2c_flips.svh"
    if (P_ASIL > 1) return;     // a changed flop of one copy of the host stops the bus there; T20 changes both copies
    on(1); wr(TX, 32'hF0F1F2F3); repeat (8) @(posedge clk); @(negedge clk); dut.u_host.reg_out_data[2] = dut.u_host.reg_out_data[2] ^ 32'h0010_0000; cmd('h50, 0, 4, C_STOP); resp(0, 11, "bad transmit word"); rd(SRAW, v); eq(v[3:0], 4, "s_que_par"); wr(SRAW, '1); wr(ACT, 'h42); poll(ACT, 'h3FF, 0, 1e5, "clear");
  endtask

  // T15 REQ-SAFE-001: APB parity (built with P_APBP = 1)
  task automatic t_apbp();
    tname = "apb parity"; if (P_APBP == 0) begin rd(0, v); eq({q_r, q_d, q_e}, 0, "check outputs 0"); return; end
    wr(TICK, 'h155); eq(apb_err_seen, 0, "good access");
    for (int i = 0; i < 10; i++) begin pchk_x = 14'(1 << i); wr(TICK, 'h2AA); pchk_x = 0; eq(apb_err_seen, 1, "refused"); #200; rd(SRAW, v); eq(v[0], 1, "s_apb_par"); wr(SRAW, 1); exp_rd(TICK, 'h155, "no change"); exp_rd(SRAW, 0, "clear"); end
    fork rd(TICK, v); begin repeat (40) begin @(negedge pclk); eq(q_r, !prdy, "ready parity"); if (prdy) begin eq(q_d, {~^prd[31:24], ~^prd[23:16], ~^prd[15:8], ~^prd[7:0]}, "data parity"); eq(q_e, !perr, "error parity"); end end end join eq(v, 'h155, "read");
  endtask

  // T16 REQ-FUNC-003: bit times at 600 MHz with the values of section 11.2.1 against REF-001 table 11
  task automatic tcheck(input string s, input realtime lo, hi, hds, sus, sud, sup, bf);
    chk(mn_low >= lo, {s, $sformatf(" tLOW %0.1f", mn_low)}); chk(mn_high >= hi, {s, $sformatf(" tHIGH %0.1f", mn_high)}); chk(mn_hdsta >= hds, {s, $sformatf(" tHD;STA %0.1f", mn_hdsta)}); chk(mn_susta >= sus, {s, $sformatf(" tSU;STA %0.1f", mn_susta)});
    chk(mn_sudat >= sud, {s, $sformatf(" tSU;DAT %0.1f", mn_sudat)}); chk(mn_susto >= sup, {s, $sformatf(" tSU;STO %0.1f", mn_susto)}); chk(mn_buf >= bf, {s, $sformatf(" tBUF %0.1f", mn_buf)}); $display("%s: period %0.0f low %0.0f high %0.0f", s, mn_per, mn_low, mn_high);
  endtask
  task automatic t_time();
    tname = "timing"; t_core = 1.667; t_apb = 5; reset_ip(); bt_hd = 100;
    for (int m = 0; m < 6; m++) begin int s; s = m / 2; t_rise = m[0] ? ((s == 0) ? 1000 : (s == 1) ? 300 : 120) : 20;
      wr(CFG, 0); poll(CFG, 3, 0, 1e5, "off"); seq = 0; case (s) 0: set_tm(3120, 2840, 2880, 2460, 2460, 2880, 180, 180); 1: set_tm(900, 600, 420, 420, 420, 900, 120, 180); default: set_tm(330, 230, 168, 168, 168, 330, 36, 60); endcase
      wr(CFG, s == 2 ? 'h10 : 0); wr(CFG, s == 2 ? 'h11 : 1); #50000; tm_clear(); bt_tx = {8'h55, 8'hA3}; wr(TX, 32'h5A); cmd('h50, 0, 1, 0); cmd('h50, 1, 2, C_STOP); cmd('h50, 0, 0, C_STOP); resp(1, 0, "w"); resp(2, 0, "r"); resp(0, 0, "q"); exp_rd(RX, 'hA355, "d"); #20000;
      case (s) 0: tcheck("Sm", 4700, 4000, 4000, 4700, 250, 4000, 4700); 1: tcheck("Fm", 1300, 600, 600, 600, 100, 600, 1300); default: tcheck("Fm+", 500, 260, 260, 260, 50, 260, 500); endcase
      begin realtime nom; nom = (s == 0) ? 10000 : (s == 1) ? 2500 : 1000; chk(mn_per >= nom, "not above the rate of the mode"); chk(mn_per <= ((s == 0) ? 5960 : (s == 1) ? 1500 : 560) * t_core + t_rise + 40 * t_core, "period of section 11.2.1"); end
    end
  endtask

  // T17 REQ-CLK-003 (ASM-002): the lowest core clocks of section 7.1
  task automatic t_slow();
    realtime f, vd; int n; tname = "lowest clock";
    // target: address, data, read; SDA must be valid inside the data valid time minus the rise time
    for (int m = 0; m < 6; m++) begin int s; bit an; s = m / 2; an = m[0]; f = (s == 0) ? 5 : (s == 1) ? (an ? 17 : 22) : (an ? 31 : 43); vd = (s == 0) ? 3450 : (s == 1) ? 900 : 450; h = (s == 0) ? 4700 : (s == 1) ? 1250 : 500;
      t_rise = (s == 0) ? 1000 : (s == 1) ? 300 : 120; bt_on = 0; t_core = 1000.0 / f; t_apb = 7.0 + m; reset_ip(); n = an ? 0 : $rtoi(0.05 * f + 0.999) + 1; wr(PADR, n); wr(TMSDA, (1 << 16) | 1); wr(TICK, 10); wr(TMSTO, 5 << 16 | 5); wr(TADDR, 32'h8000_0033); wr(CFG, (an ? 'h200 : 0) | (s == 2 ? 'h10 : 0)); wr(CFG, (an ? 'h200 : 0) | (s == 2 ? 'h10 : 0) | 2); #(60 * t_core);
      for (int k = 0; k < 12; k++) begin #($urandom % 997); wr(TTX, 'h55); wr(TTX, 'h35); mx_vd = 0; bc_start(); bc_w(8'h66, 1, "a"); bc_w(8'hC5, 1, "d"); bc_start(); bc_w(8'h67, 1, "r"); bc_r(8'h55, 1, "x"); bc_r(8'h35, 0, "y"); bc_stop(); #(30 * t_core); trx(0, 1, 'h66, "s"); trx(0, 0, 'hC5, "s"); trx(0, 4, 'h67, "s"); trx(0, 5, 0, "s"); chk(mx_vd <= vd, $sformatf("tVD %0.0f of %0.0f at %0.0f MHz", mx_vd, vd, f)); end
    end
    // controller: the full rate is still reached
    for (int m = 0; m < 6; m++) begin int s, per, lo, hi, sy; realtime need; bit an; s = m / 2; an = m[0]; f = (s == 0) ? 2 : (s == 1) ? (an ? 7 : 10) : (an ? 15 : 25); need = (s == 0) ? 10000 : (s == 1) ? 2500 : 1000; t_rise = (s == 0) ? 1000 : (s == 1) ? 300 : 120; bt_on = 1; bt_hd = 50; t_core = 1000.0 / f; t_apb = 9; reset_ip();
      n = an ? 0 : $rtoi(0.05 * f + 0.999) + 1; lo = $rtoi((s == 0 ? 4700.0 : s == 1 ? 1300.0 : 500.0) / t_core + 0.999); hi = 1; wr(PADR, n); set_tm(lo, hi, 2, 2, 2, lo, 1, 1); wr(TICK, 10); wr(CFG, (an ? 'h200 : 0) | (s == 2 ? 'h10 : 0)); wr(CFG, (an ? 'h200 : 0) | (s == 2 ? 'h10 : 0) | 1); #(60 * t_core); tm_clear();
      wr(TX, 'hA5); cmd('h50, 0, 1, C_STOP); resp(1, 0, "slow core"); chk(mn_per <= need, $sformatf("period %0.0f of %0.0f at %0.0f MHz", mn_per, need, f)); chk(mn_low >= (s == 0 ? 4700 : s == 1 ? 1300 : 500), "tLOW at the lowest clock"); $display("controller %0.0f MHz: period %0.0f, needed %0.0f", f, mn_per, need); #20000;
    end
  endtask

  // T18 REQ-RESET-001 and REQ-CLK-001: reset in traffic with stopped clocks, clock ratios
  task automatic t_reset();
    tname = "reset+ratio";
    for (int i = 0; i < 12; i++) begin fast(); on(1); wr(TX, 0); cmd('h50, 0, 4, C_STOP); #(3000 + i * 1777); if (i[0]) begin clk_on = 0; pclk_on = 0; #100; end rst_n = 0; prst_n = 0; #1; eq({soe, daoe, scs, aoe}, 0, "enables 0 without a clock"); clk_on = 1; pclk_on = 1; #200; bt_st = 0; bt_sn = 1; bc_scl = 1; #500; reset_ip(); exp_rd(CFG, 0, "reset value"); exp_rd(TMSCL, 32'h02580384, "reset value"); exp_rd(0, 32'h0002_0000, "version"); end
    foreach (rt[i]) begin t_core = 10.0; t_apb = 10.0 * rt[i]; reset_ip(); for (int k = 0; k < 40; k++) begin int a; a = (k % 2) ? TMSTA : TMSCL; v = $urandom & 32'h3FFF3FFF; wr(a, v); exp_rd(a, v, "register"); end if (P_CTRL != 0) begin for (int k = 0; k < 4; k++) wr(TX, k); rd(LVL, v); eq(v[23:16], 4, "each write once"); end else begin for (int k = 0; k < 8; k++) wr(TTX, k); rd(TLVL, v); eq(v[7:0], 8, "each write once"); end end
    // a word that arrives just after the read of an empty queue is never lost, at any phase of the two clocks
    if (P_CTRL != 0) begin fast(); t_apb = 3.7; reset_ip(); fast(); on(1); for (int k = 0; k < 150; k++) begin cmd('h50, 0, 0, C_STOP); #($urandom_range(0, 40)); resp(0, bt_on ? 0 : 1, "response at a random phase"); if (!bt_on) wr(ACT, 2); end end
    t_apb = 8; reset_ip(); rd(4, v); eq(v[0] == P_CTRL[0] && v[1] == P_TGT[0], 1, "cap"); apb(1, TICK + 1, 5, v); eq(apb_err_seen, 1, "not aligned"); wst = 4'h3; wr(TICK, 5); eq(apb_err_seen, 1, "strobes"); wst = 4'hF; exp_rd(TICK, 'h258, "no change"); exp_rd('h1F0, 0, "no register"); eq(apb_err_seen, 0, "okay");
  endtask

  // T19, T20 REQ-FUNC-013/014: SMBus address resolution by software or by hardware
  byte unsigned id[16];
  task automatic sw_ack(input bit a); wr(TRAW, 'h10); wr(TACK, a ? 3 : 1); endtask
  bit arp_stop = 0;
  // Software of section 11.2.13
  task automatic arp_sw();
    logic [31:0] z, s, ad; int n; logic [7:0] code, na; bit av, ar, okk; av = 0; ar = 0; n = 0; code = 0; na = 0;
    while (!arp_stop) begin
      rd(TRX, z); if (!z[15]) continue;
      if (z[14:12] != 6) begin if (z[11:8] == 0 || z[11:8] < 5 && z[11:8] > 0) ; continue; end
      if (z[11:8] >= 5) continue;
      if (z[11:8] != 0) begin n = 0; if (z[11:8] == 1 || z[11:8] == 3) code = 0; sw_ack(1); continue; end
      n++; rd(TSTS, s); rd(TADDR, ad);
      if (n == 1) begin code = z[7:0]; okk = (code == 1 || code == 2 || code == 4) || (code == 3 && !ar) || (av && code[7:1] == ad[6:0]);
        if (okk && (code == 3 || (code > 4 && code[0]))) begin wr(TTX, 'h11); for (int i = 0; i < 16; i++) wr(TTX, id[i]); wr(TTX, 'h100 | (av ? {ad[6:0], 1'b1} : 8'hFF)); end sw_ack(okk); end
      else if (code == 4) begin
        if (n == 2) sw_ack(z[7:0] == 'h11); else if (n < 19) sw_ack(z[7:0] == id[n - 3]); else if (n == 19) begin na = z[7:0]; sw_ack(1); end
        else begin if (s[4]) begin wr(TADDR, 0); wr(TADDR, 32'h8000_0000 | na[7:1]); av = 1; ar = 1; wr(ARP, (2 << 4) | 3); end sw_ack(s[4]); end end
      else begin if (s[4]) begin ar = 0; if (code != 1) begin av = 0; wr(TADDR, 0); end wr(ARP, (2 << 4) | {30'd0, av, ar}); end sw_ack(s[4]); end
    end
  endtask
  byte unsigned m[$];
  task automatic arp_wr(input bit bad, input bit ack_last, input string s);   // m holds the bytes after the address
    byte unsigned w[$]; bc_start(); bc_w(8'hC2, 1, {s, " address"}); w = {8'hC2}; foreach (m[i]) begin bc_w(m[i], 1, {s, " byte"}); w.push_back(m[i]); end bc_w(crc(w) ^ (bad ? 8'h80 : 8'h00), ack_last, {s, " checksum"}); bc_stop(); #2000;
  endtask
  task automatic arp_get(input logic [7:0] code, input bit there, input logic [7:0] adr, input string s);
    byte unsigned w[$]; bc_start(); bc_w(8'hC2, 1, {s, " a"}); bc_w(code, there, {s, " code"}); if (!there) begin bc_stop(); return; end bc_start(); bc_w(8'hC3, 1, {s, " r"}); w = {8'hC2, code, 8'hC3, 8'h11}; bc_r(8'h11, 1, {s, " count"}); foreach (id[i]) begin bc_r(id[i], 1, {s, " id"}); w.push_back(id[i]); end bc_r(adr, 1, {s, " address"}); w.push_back(adr); bc_r(crc(w), 0, {s, " pec"}); bc_stop(); #2000;
  endtask
  task automatic t_arp();
    logic [7:0] g; tname = P_ARP ? "arp hardware" : "arp software"; fast(); bt_on = 0; h = 500; foreach (id[i]) id[i] = 8'(8'h91 + i * 23); id[0] = 8'hC1;
    for (int k = 0; k < 4; k++) wr(UDID + 4 * k, {id[15 - 4*k - 3], id[15 - 4*k - 2], id[15 - 4*k - 1], id[15 - 4*k]}); wr(ARP, 2 << 4); wr(TCTL, (1 << 8) | (1 << 9) | (P_ARP ? 0 : 1 << 10)); on(2);
    fork if (P_ARP == 0) arp_sw(); begin
      m = {8'h01}; arp_wr(0, 1, "prepare"); m = {8'h01}; arp_wr(1, 0, "prepare with wrong checksum"); arp_get(3, 1, 8'hFF, "get"); 
      // another device with a lower identifier wins the arbitration
      wr(TRAW, '1); bc_start(); bc_w(8'hC2, 1, "g"); bc_w(3, 1, "g"); bc_start(); bc_w(8'hC3, 1, "g"); bc_rx(8'h11, g, 1); eq(g, 'h11, "count"); bc_rx(8'h41, g, 1); eq(g, 'h41, "the other device wins"); bc_rx(8'h7E, g, 0); eq(g, 'h7E, "loser is silent"); bc_stop(); #2000; rd(TRAW, v); eq(v[8], 1, "t_arb"); exp_rd(TLVL, 0, "queue emptied");
      m = {8'h04, 8'h11}; foreach (id[i]) m.push_back(id[i]); m[9] ^= 1; bc_start(); bc_w(8'hC2, 1, "as"); for (int i = 0; i < 10; i++) bc_w(m[i], i != 9, "assign for another device"); bc_stop(); #2000; m[9] ^= 1; m.push_back(8'h47); arp_wr(1, 0, "assign with wrong checksum"); bc_start(); bc_w(8'h46, 0, "no address yet"); bc_stop();
      arp_wr(0, 1, "assign"); bc_start(); bc_w(8'h46, 1, "new address"); bc_stop(); rd(ARP, v); eq(v[1:0], 3, "flags"); rd(TADDR, v); eq({v[31], v[9:0]}, {1'b1, 10'h23}, "entry 0"); if (P_ARP) begin rd(TRAW, v); eq(v[14], 1, "t_arp_addr"); end
      arp_get(3, 0, 0, "resolved device is silent"); arp_get(8'h47, 1, 8'h47, "directed get"); m = {8'h01}; arp_wr(0, 1, "prepare"); rd(ARP, v); eq(v[1:0], 2, "ar cleared"); arp_get(3, 1, 8'h47, "get again"); bc_start(); bc_w(8'h46, 1, "address still valid"); bc_stop();
      m = {8'h46}; arp_wr(0, 1, "directed reset"); rd(ARP, v); eq(v[1:0], 0, "flags after reset"); bc_start(); bc_w(8'h46, 0, "address gone"); bc_stop(); if (P_ARP) begin rd(TRAW, v); eq(v[15], 1, "t_arp_rst"); end
      if (P_ARP) begin rd(TRX, v); rd(TRX, v); rd(TRX, v); wr(ARP, (1 << 15) | ('h2C << 8)); m = {8'h02}; arp_wr(0, 1, "reset with default address"); rd(TADDR, v); eq({v[31], v[9:0]}, {1'b1, 10'h2C}, "default address"); bc_start(); bc_w(8'h58, 1, "default address"); bc_stop(); rd(TRX, v); rd(TRX, v);
        wr(ARP, (1 << 4) | 3); m = {8'h58}; arp_wr(0, 1, "directed reset, stored address"); rd(ARP, v); eq(v[1:0], 2, "a stored address stays valid"); bc_start(); bc_w(8'h58, 1, "stored address"); bc_stop();
        wr(ARP, 3); m = {8'h04, 8'h11}; foreach (id[i]) m.push_back(id[i]); bc_start(); bc_w(8'hC2, 1, "fixed"); foreach (m[i]) bc_w(m[i], 1, "fixed"); bc_w(8'h60, 0, "a fixed address refuses another one"); bc_stop(); rd(TADDR, v); eq(v[9:0], 'h2C, "fixed address stays"); end
      arp_stop = 1; end join
  endtask

  // T32 TEST-041 REQ-FUNC-001/002: a clear of a queue at each cycle around the use of its word
  int n_early = 0, n_take = 0; bit clr_on = 0; realtime rdy_t[3][$]; realtime scl_t = 0;
  always @(posedge clk) if (clr_on && rst_n) begin
    if ((dut.w_cmd_ready && !dut.w_cmd_valid) || (dut.w_tx_ready && !dut.w_tx_valid) || (dut.w_t_tx_ready && !dut.w_t_tx_valid)) n_early++;
    if (dut.w_cmd_ready && dut.w_cmd_valid) n_take++;
    if (dut.w_cmd_ready) rdy_t[0].push_back($realtime); if (dut.w_tx_ready) rdy_t[1].push_back($realtime); if (dut.w_t_tx_ready) rdy_t[2].push_back($realtime);
  end
  always @(negedge scl) if (scl_t == 0) scl_t = $realtime;
  task automatic clr_start();
    clr_on = 0; reset_ip(); fast(); rdy_t[0] = {}; rdy_t[1] = {}; rdy_t[2] = {}; n_early = 0; n_take = 0; bt_on = 1; scl_t = 0;
  endtask
  // Start of a case: two commands, a write of one byte, or a read of the target. The time counts from the first fall of SCL.
  task automatic clr_case(input int k);
    clr_start(); clr_on = 1;
    case (k)
      0: begin on(1); cmd('h50, 0, 0, C_STOP); cmd('h50, 0, 0, C_STOP); end
      1: begin wr(TX, 32'h44332211); on(1); cmd('h50, 0, 1, C_STOP); end
      default: begin bt_on = 0; wr(TADDR, 32'h8000_0033); wr(TTX, 'h5A); on(2); fork begin bc_start(); bc_w(8'h67, 1, "read"); end join_none end
    endcase
  endtask
  task automatic t_clr();
    int frames, nr; realtime dt; logic [31:0] q; tname = "clear of a queue";
    for (int k = 0; k < 3; k++) begin
      if (k == 2 && P_TGT == 0) continue;
      clr_case(k); #30000; chk(rdy_t[k].size() == ((k == 0) ? 2 : 1), $sformatf("case %0d: the words are taken", k));
      if (rdy_t[k].size() == 0) continue;
      dt = rdy_t[k][$] - scl_t; disable fork; bc_scl = 1; bc_sda = 1; #2000;
      for (int d = -8; d <= 4; d++) begin
        clr_case(k); wait (scl_t != 0); #(dt + d * t_core - ($realtime - scl_t) - 0.4 * t_core);
        case (k) 0: force dut.w_ctrl_act_cmd_clr = 1'b1; 1: force dut.w_ctrl_act_tx_clr = 1'b1; default: force dut.w_ctrl_act_t_tx_clr = 1'b1; endcase
        #(12 * t_core); case (k) 0: release dut.w_ctrl_act_cmd_clr; 1: release dut.w_ctrl_act_tx_clr; default: release dut.w_ctrl_act_t_tx_clr; endcase
        #12000; eq(n_early, 0, $sformatf("case %0d, clear at %0d: only a valid word is taken", k, d));
        if (k == 0) begin
          frames = 0; foreach (mon[i]) if (mon[i] == 'h0A0) frames++; eq(frames, n_take, $sformatf("clear at %0d: frames on the bus and commands taken", d));
          nr = 0; do begin rd(RESP, q); if (q[7]) nr++; end while (q[7]); eq(nr, n_take, $sformatf("clear at %0d: one response for each command", d));
          cmd('h50, 0, 0, C_STOP); #12000; rd(RESP, q); eq(q[7], 1, "next command has a response"); eq(q[3:0], 0, "next command is right");
        end
        disable fork; @(negedge clk); rst_n = 0; #200; bc_scl = 1; bc_sda = 1; bt_st = 0; bt_sn = 1; bt_scl = 1; #500;
      end
    end
    clr_on = 0; reset_ip(); fast();
  endtask
  // T33 TEST-042 REQ-FUNC-008/009: a 10-bit read needs an accepted 10-bit write address
  task automatic ten_dec(input bit want, input bit a, input string s);
    fork begin fork poll(TRAW, 'h10, 'h10, 1e5, "request"); #12000; join_any disable fork; end join
    rd(TRAW, v); eq(v[4], want, s); if (v[4]) sw_ack(a);
  endtask
  task automatic t_ten();
    logic [31:0] q; tname = "10-bit decision"; fast(); bt_on = 0; wr(TADDR, 32'h8000_0033); wr(TADDR + 8, 32'hC000_01C5); wr(TCTL, 1); on(2);
    for (int i = 0; i < 6; i++) begin
      wr(TRAW, '1); fork begin bc_start(); bc_w(8'hF2, 1, "ten 1"); bc_w(8'hC5, i != 0 && i != 1, "ten 2"); end begin poll(TRAW, 'h10, 'h10, 1e5, "ten request"); sw_ack(i != 0 && i != 1); end join
      case (i)
        0: begin fork begin bc_start(); bc_w(8'hF3, 0, "read after a refused address"); end #100; join_none #16000; rd(TRAW, q); eq(q[4], 0, "no decision after a refused address"); if (q[4]) sw_ack(0); wait fork; bc_stop(); end
        1: begin bc_stop(); bc_start(); bc_w(8'hF3, 0, "read after a refused address and STOP"); bc_stop(); end
        2: begin wr(TTX, 'h15A); fork begin bc_start(); bc_w(8'hF3, 1, "read after an accepted address"); bc_r(8'h5A, 0, "data"); bc_stop(); end begin poll(TRAW, 'h10, 'h10, 1e5, "read request"); sw_ack(1); end join end
        3: begin wr(TTX, 'h15A); fork begin bc_start(); bc_w(8'hF3, 0, "read refused"); end begin poll(TRAW, 'h10, 'h10, 1e5, "read request"); sw_ack(0); end join
             fork begin bc_start(); bc_w(8'hF3, 1, "read again"); bc_r(8'h5A, 0, "data"); bc_stop(); end begin poll(TRAW, 'h10, 'h10, 1e5, "read request"); sw_ack(1); end join end
        4: begin bc_start(); bc_w(8'h88, 0, "other device"); bc_start(); bc_w(8'hF3, 0, "read after another address"); bc_stop(); end
        default: begin fork begin bc_start(); bc_w(8'h66, 0, "own 7-bit address refused"); end begin poll(TRAW, 'h10, 'h10, 1e5, "request"); sw_ack(0); end join bc_start(); bc_w(8'hF3, 0, "read after a 7-bit address"); bc_stop(); end
      endcase
      #1000; do rd(TRX, q); while (q[15]);
    end
  endtask

  task automatic run_test(input int t);
    case (t)
      1: t_xfer(); 2: t_pec(); 3: t_nack(); 4: t_arb(); 5: t_hs(); 6: t_ufm(); 7: t_tgt(); 8: t_ack(); 9: t_wake(); 10: t_alert(); 11: t_to(); 12: t_irq(); 13: t_self(); 14: t_flip(); 15: t_apbp(); 16: t_time(); 17: t_slow(); 18: t_reset(); 19: t_arp(); 32: t_clr(); 33: t_ten();
      default: chk(0, "no such test");
    endcase
  endtask

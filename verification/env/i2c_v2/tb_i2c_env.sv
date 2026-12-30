// Environment of the I2C 2.0 testbench: clocks, APB driver, bus with pull-up and rise time,
// target model, controller model and bus monitor. Written from the specification and REF-001; it
// shares no code with the design. Verification source, not for synthesis.
`timescale 1ns/1ps
module tb_i2c_top;
  parameter int P_CTRL = 1, P_TGT = 1, P_HS = 1, P_UFM = 1, P_WAKE = 1, P_ARP = 0, P_APBP = 0, P_DPAR = 1, P_ADDR = 4, P_CD = 16, P_DD = 16, P_ASIL = 0;
  // ---- clocks and resets
  realtime t_core = 10.0, t_apb = 8.0;
  logic clk = 0, pclk = 0, clk_on = 1, pclk_on = 1, rst_n = 0, prst_n = 0;
  always begin #(t_core/2); if (clk_on || clk) clk = ~clk; end
  always begin #(t_apb/2); if (pclk_on || pclk) pclk = ~pclk; end
  // ---- APB
  logic psel = 0, pen = 0, pwr = 0; logic [15:0] pa = 0; logic [31:0] pwd = 0; logic [3:0] pst = 0, wst = '1; logic [2:0] ppr = 0;
  logic prdy; logic [31:0] prd; logic perr;
  logic [13:0] pchk_x = 0;          // inverted check bits: strb, wdata, enable, sel, ctrl, addr
  logic [1:0] c_a; logic c_c, c_s, c_e, c_st; logic [3:0] c_d; logic q_r, q_e; logic [3:0] q_d;
  assign c_a = {~^pa[15:8], ~^pa[7:0]} ^ pchk_x[1:0];
  assign c_c = ~^{ppr, pwr} ^ pchk_x[2];
  assign c_s = ~psel ^ pchk_x[3];
  assign c_e = ~pen ^ pchk_x[4];
  assign c_d = {~^pwd[31:24], ~^pwd[23:16], ~^pwd[15:8], ~^pwd[7:0]} ^ pchk_x[8:5];
  assign c_st = ~^pst ^ pchk_x[9];
  // Codes of the safety build (REQ-SAFE-006): CRC-8, polynomial x^8+x^2+x+1, start value 0xFF, most significant bit first
  logic [7:0] pcode = 0, prcode; logic ap, an, r_core, r_apb;
  logic [60:0] cx = 0;              // bits of {code, addr, write, strb, data} that are wrong at the pins
  bit rc_exp = 0, rc_err = 0;       // a wrong code of the answer is expected; a wrong code was seen
  function automatic logic [7:0] crc8(input logic [52:0] v, input int n);
    logic [7:0] r; r = 8'hFF;
    for (int i = n - 1; i >= 0; i--) begin r = r ^ {v[i], 7'd0}; r = r[7] ? ((r << 1) ^ 8'h07) : (r << 1); end
    return r;
  endfunction
  // ---- pins
  logic i_ctl, i_tgt, i_saf, d_tx, d_rx, d_ttx, d_trx; logic a_tx = 0, a_rx = 0, a_ttx = 0, a_trx = 0;
  logic wreq, cidle, so, soe, scs, dao, daoe, aoe; logic [1:0] drv, fsel;
  logic scl = 1, sda = 1; logic bc_scl = 1, bc_sda = 1, bt_scl = 1, bt_sda = 1, x_scl = 1, x_sda = 1, x_alert = 1;
  realtime t_rise = 50.0, t_fall = 5.0;
  logic ufm = 0;
  logic brk_scl = 0, brk_sda = 0;    // the line between pad and bus is broken
  wire scl_w = ufm ? (soe ? so : 1'b1) : (~(soe & ~so & ~brk_scl) & bc_scl & bt_scl & x_scl);
  wire sda_w = ufm ? (daoe ? dao : 1'b1) : (~(daoe & ~dao & ~brk_sda) & bc_sda & bt_sda & x_sda);
  wire alert_n = ~aoe & x_alert;
  always begin wait (scl !== scl_w); if (scl_w) #(scs ? t_rise/4 : t_rise); else #(t_fall); scl = scl_w; end
  always begin wait (sda !== sda_w); if (sda_w) #(t_rise); else #(t_fall); sda = sda_w; end
  m_i2c_top #(.PARA_EN_CTRL(P_CTRL), .PARA_EN_TGT(P_TGT), .PARA_EN_HS(P_HS), .PARA_EN_UFM(P_UFM), .PARA_EN_WAKE(P_WAKE), .PARA_ARP_HW(P_ARP),
    .PARA_APB_PAR_EN(P_APBP), .PARA_DATA_PAR_EN(P_DPAR), .PARA_TGT_ADDR_NUM(P_ADDR), .PARA_CMD_DEPTH(P_CD), .PARA_DATA_DEPTH(P_DD), .PARA_ASIL_TARGET(P_ASIL)) dut (
    .i_clk_core(clk), .i_rst_n_core(rst_n), .i_clk_apb(pclk), .i_rst_n_apb(prst_n), .i_apb_psel(psel), .i_apb_penable(pen), .i_apb_pwrite(pwr),
    .i_apb_paddr(pa), .i_apb_pwdata(pwd), .i_apb_pstrb(pst), .i_apb_pprot(ppr), .o_apb_pready(prdy), .o_apb_prdata(prd), .o_apb_pslverr(perr),
    .i_apb_paddrchk(c_a), .i_apb_pctrlchk(c_c), .i_apb_pselchk(c_s), .i_apb_penablechk(c_e), .i_apb_pwdatachk(c_d), .i_apb_pstrbchk(c_st),
    .i_apb_pcode(pcode), .o_apb_prcode(prcode), .o_safety_alarm_p(ap), .o_safety_alarm_n(an), .o_rst_n_core_mon(r_core), .o_rst_n_apb_mon(r_apb),
    .o_apb_preadychk(q_r), .o_apb_prdatachk(q_d), .o_apb_pslverrchk(q_e), .o_int_ctrl(i_ctl), .o_int_tgt(i_tgt), .o_int_safe(i_saf),
    .o_dma_tx_req(d_tx), .i_dma_tx_ack(a_tx), .o_dma_rx_req(d_rx), .i_dma_rx_ack(a_rx), .o_dma_tgt_tx_req(d_ttx), .i_dma_tgt_tx_ack(a_ttx),
    .o_dma_tgt_rx_req(d_trx), .i_dma_tgt_rx_ack(a_trx), .o_wake_req(wreq), .o_clk_core_idle(cidle), .i_pad_scl(scl), .o_pad_scl(so), .o_pad_scl_oe(soe),
    .o_pad_scl_cs_en(scs), .i_pad_sda(sda), .o_pad_sda(dao), .o_pad_sda_oe(daoe), .o_pad_drv_sel(drv), .o_pad_flt_sel(fsel), .i_pad_alert_n(alert_n),
    .o_pad_alert_oe(aoe), .i_dft_scan_mode(1'b0), .i_dft_scan_en(1'b0), .i_clk_dft_scan(1'b0), .i_rst_n_dft_scan(1'b1));
  // ---- PERF-002: core cycles from the write of a command (register event) to the falling edge of SDA at the pad output
  wire busy_any = ~(scl & sda) | dut.u_pad.o_bus_busy | (P_CTRL != 0 && dut.w_que_lvl[0] != 0);
  int lat_cnt = -1, lat_max = 0;
  always @(posedge clk) begin
    if (lat_cnt >= 0 && daoe && !dao) begin lat_max = (lat_cnt > lat_max) ? lat_cnt : lat_max; lat_cnt = -1; end
    else if (lat_cnt >= 0) lat_cnt++;
    if (dut.w_reg_wr_en && dut.w_reg_wr_addr == 16'h00B0 && !busy_any) lat_cnt = 0;
  end
  // ---- check counters
  int n_chk = 0, n_err = 0; string tname = "";
  task automatic chk(input bit ok, input string s);
    n_chk++; if (!ok) begin n_err++; $display("FAIL %s @%0t: %s", tname, $time, s); end
  endtask
  string last_s = "";
  task automatic eq(input logic [63:0] got, input logic [63:0] want, input string s);
    n_chk++; last_s = s; if (got !== want) begin n_err++; $display("FAIL %s @%0t: %s got %0h want %0h", tname, $time, s, got, want); end
  endtask
  // ---- registers
  localparam int CFG='h10, CCFG='h14, ACT='h18, STS='h1C, LVL='h20, TLVL='h24, THR='h28, TTHR='h2C, DMA='h30, PADR='h34, RAW='h40, IEN='h44, INJ='h48, IST='h4C,
    TRAW='h50, TIEN='h54, TINJ='h58, TIST='h5C, SRAW='h60, SIEN='h64, SINJ='h68, SIST='h6C, TMSCL='h80, TMSTA='h84, TMSTO='h88, TMSDA='h8C, TMHSC='h90, TMHSD='h94,
    TICK='h98, TOLOW='h9C, TOEXT='hA0, CMD='hB0, RESP='hB4, TX='hB8, RX='hBC, TTX='hC0, TRX='hC4, TCTL='hC8, TACK='hCC, TPEC='hD0, TWAKE='hD4, TALERT='hD8, TSTS='hDC,
    TADDR='hE0, ARP='h100, UDID='h110, FINJ='h120,
    SFRAW='h130, SFSTS='h134, SFKEY='h138, SFINJ='h13C, SFWDT='h140;
  localparam logic [31:0] C_HS=1<<14, C_PEC=1<<13, C_STOP=1<<12, C_10=1<<11, C_BLK=1<<15;
  bit apb_err_seen; semaphore apb_key = new(1);
  task automatic apb(input bit w, input int a, input logic [31:0] d, output logic [31:0] q);
    apb_key.get(1); @(posedge pclk); #0.5; psel = 1; pen = 0; pwr = w; pa = a[15:0]; pwd = d; pst = w ? wst : 4'h0;
    begin logic [52:0] rq; rq = {pa, pwr, pst, pwd} ^ cx[52:0]; if (!rq[36]) rq[35:0] = 0; pcode = (P_ASIL != 0) ? (crc8(rq, 53) ^ cx[60:53]) : 8'h00; end
    @(posedge pclk); #0.5; pen = 1;
    do @(negedge pclk); while (!prdy);
    q = prd; apb_err_seen = perr; rc_err = prcode !== ((P_ASIL != 0) ? crc8({5'd0, pa, prd}, 48) : 8'h00);
    if (!rc_exp) chk(!rc_err, $sformatf("code of the answer, address %0h", a));
    @(posedge pclk); #0.5; psel = 0; pen = 0; apb_key.put(1);
  endtask
  task automatic wr(input int a, input logic [31:0] d); logic [31:0] q; apb(1, a, d, q); endtask
  task automatic rd(input int a, output logic [31:0] q); apb(0, a, 0, q); endtask
  task automatic exp_rd(input int a, input logic [31:0] w, input string s); logic [31:0] q; rd(a, q); eq(q, w, s); endtask
  task automatic poll(input int a, input logic [31:0] m, input logic [31:0] v, input realtime lim, input string s);
    logic [31:0] q; realtime t0; t0 = $realtime;
    do rd(a, q); while (((q & m) !== v) && ($realtime - t0 < lim));
    n_chk++; if ((q & m) !== v) begin n_err++; $display("FAIL %s @%0t: poll %s got %0h want %0h", tname, $time, s, q & m, v); end
  endtask
  task automatic cmd(input logic [9:0] a, input bit rnw, input int len, input logic [31:0] f);
    wr(CMD, {len[15:0], 16'd0} | f | {21'd0, a, rnw});
  endtask
  int seq = 0;
  task automatic resp(input int cnt, input int err, input string s);
    logic [31:0] q; realtime t0; t0 = $realtime;
    do rd(RESP, q); while (!q[7] && ($realtime - t0 < 3_000_000));
    eq(q[7], 1, {s, " resp valid"}); eq(q[3:0], err, {s, " err"}); if (cnt >= 0) eq(q[31:16], cnt, {s, " count"}); eq(q[15:8], seq[7:0], {s, " seq"}); seq++;
  endtask
  // Queue 1 to 128 bytes of transmit data
  task automatic tx_bytes(input byte unsigned d[$]);
    logic [31:0] w; logic [31:0] q;
    for (int i = 0; i < d.size(); i += 4) begin
      w = 0; for (int k = 0; k < 4 && i + k < d.size(); k++) w[8*k +: 8] = d[i+k];
      do rd(LVL, q); while (q[23:16] >= P_DD);
      wr(TX, w);
    end
  endtask
  task automatic rx_bytes(input int n, output byte unsigned d[$]);
    logic [31:0] w; logic [31:0] q; realtime t0; d = {}; t0 = $realtime;
    for (int i = 0; i < n; i += 4) begin
      do rd(LVL, q); while (q[31:24] == 0 && $realtime - t0 < 50_000_000);
      rd(RX, w); for (int k = 0; k < 4 && i + k < n; k++) d.push_back(w[8*k +: 8]);
    end
  endtask
  function automatic logic [7:0] crc(input byte unsigned d[$]);   // polynomial division, bit by bit
    logic [15:0] r; r = 0;
    foreach (d[i]) begin r = r ^ {d[i], 8'h00}; for (int k = 0; k < 8; k++) r = r[15] ? ((r << 1) ^ 16'h0700) : (r << 1); end
    return r[15:8];
  endfunction
  // ---- bus monitor: START = 0x1000, STOP = 0x2000, byte = {nack, data}
  int mon[$]; logic m_ps = 1, m_pd = 1; int m_cnt = -1; logic [8:0] m_sh; int n_hv = 0; bit mon_busy = 0;
  realtime tm_scl_r = 0, tm_scl_f = 0, tm_sda = 0, tm_sta = 0, tm_sto = -1e9;
  realtime mn_low = 1e12, mn_high = 1e12, mn_hdsta = 1e12, mn_susta = 1e12, mn_sudat = 1e12, mn_susto = 1e12, mn_buf = 1e12, mn_per = 1e12; realtime mx_vd = 0;
  task automatic tm_clear(); mn_low=1e12; mn_high=1e12; mn_hdsta=1e12; mn_susta=1e12; mn_sudat=1e12; mn_susto=1e12; mn_buf=1e12; mn_per=1e12; mx_vd=0; endtask
  function automatic realtime rmin(input realtime a, input realtime b); return a < b ? a : b; endfunction
  bit m_first = 0; realtime m_rlast = 0;
  always @(scl, sda) begin
    if (scl && m_ps && m_pd && !sda) begin
      if (mon_busy) mn_susta = rmin(mn_susta, $realtime - tm_scl_r); else mn_buf = rmin(mn_buf, $realtime - tm_sto);
      mon.push_back('h1000); m_cnt = 0; tm_sta = $realtime; mon_busy = 1; m_first = 1; m_rlast = 0;
    end else if (scl && m_ps && !m_pd && sda) begin
      mon.push_back('h2000); m_cnt = -1; mn_susto = rmin(mn_susto, $realtime - tm_scl_r); tm_sto = $realtime; mon_busy = 0;
    end else if (scl && !m_ps) begin
      tm_scl_r = $realtime; if (tm_scl_f > 0 && mon_busy) mn_low = rmin(mn_low, tm_scl_r - tm_scl_f);
      if (mon_busy) mn_sudat = rmin(mn_sudat, tm_scl_r - tm_sda);
      if (m_rlast > 0) mn_per = rmin(mn_per, tm_scl_r - m_rlast); m_rlast = tm_scl_r;
      if (m_cnt >= 0) begin m_sh = {m_sh[7:0], sda}; m_cnt++; if (m_cnt == 9) begin mon.push_back({23'd0, m_sh[0], m_sh[8:1]}); m_cnt = 0; end end
    end else if (!scl && m_ps) begin
      if (m_first) begin mn_hdsta = rmin(mn_hdsta, $realtime - tm_sta); m_first = 0; end else if (mon_busy) mn_high = rmin(mn_high, $realtime - tm_scl_r);
      tm_scl_f = $realtime;
    end
    if (sda != m_pd) begin tm_sda = $realtime; if (!scl && !m_ps && $realtime - tm_scl_f > mx_vd) mx_vd = $realtime - tm_scl_f; end
    m_ps = scl; m_pd = sda;
  end
  // REQ-IF-001, INV-001: no high value is driven outside Ultra Fast-mode
  always @(posedge clk) if (rst_n && !ufm && (so || dao)) n_hv++;
  int exp_q[$];
  task automatic mon_exp(input int e[$], input string s);
    n_chk++;
    if (mon != e) begin n_err++; $display("FAIL %s @%0t: bus %s", tname, $time, s); $write("  got "); foreach (mon[i]) $write("%0h ", mon[i]); $write("\n  want "); foreach (e[i]) $write("%0h ", e[i]); $write("\n"); end
    mon = {};
  endtask
  // ---- target model
  logic [6:0] bt_addr = 7'h50; logic [9:0] bt_a10 = 10'h2A5; bit bt_10 = 0; int bt_nack_addr = 0, bt_nack_at = -1; realtime bt_hd = 100, bt_stretch = 0; bit bt_on = 1;
  byte unsigned bt_rx[$], bt_tx[$]; int bt_st = 0, bt_cnt = 0, bt_idx = 0; logic [7:0] bt_sh, bt_d; bit bt_ack, bt_rnw, bt_own10 = 0; logic bt_sn = 1; logic b_ps = 1, b_pd = 1;
  int bt_kill_at = -1;    // the model holds SCL low for ever from this data byte on
  always @(bt_sn) begin #(bt_hd); bt_sda = bt_sn; end
  always @(scl, sda) begin
    if (scl && b_ps && b_pd && !sda) begin bt_st = bt_on ? 1 : 0; bt_cnt = 0; bt_sn = 1; bt_idx = 0; end
    else if (scl && b_ps && !b_pd && sda) begin bt_st = 0; bt_sn = 1; bt_own10 = 0; end
    else if (scl && !b_ps && bt_st != 0) begin
      if (bt_cnt < 8) bt_sh = {bt_sh[6:0], sda}; else if (bt_st == 3) bt_ack = ~sda; bt_cnt++;
    end else if (!scl && b_ps && bt_st != 0) begin
      if (bt_cnt == 8) begin
        case (bt_st)
          1: begin
            bt_rnw = bt_sh[0]; bt_ack = 0;
            if (!bt_10 && bt_sh[7:1] == bt_addr) bt_ack = 1;
            if (bt_10 && bt_sh[7:1] == {5'b11110, bt_a10[9:8]}) bt_ack = bt_sh[0] ? bt_own10 : 1;
            if (bt_ack && bt_nack_addr > 0) begin bt_ack = 0; bt_nack_addr--; end
          end
          4: begin bt_ack = (bt_sh == bt_a10[7:0]); bt_own10 = bt_ack; end
          2: begin bt_ack = (bt_nack_at < 0) || (bt_idx != bt_nack_at); bt_rx.push_back(bt_sh); bt_idx++; end
          default: ;
        endcase
        bt_sn = (bt_st == 3) ? 1'b1 : ~bt_ack;
      end else if (bt_cnt == 9) begin
        bt_cnt = 0;
        if (!bt_ack) begin bt_st = 0; bt_sn = 1; end
        else begin
          if (bt_st == 1) bt_st = bt_rnw ? 3 : (bt_10 ? 4 : 2); else if (bt_st == 4) bt_st = 2;
          if (bt_st == 3) begin bt_d = bt_tx.size() ? bt_tx.pop_front() : 8'hFF; bt_sn = bt_d[7]; end else bt_sn = 1;
          if (bt_stretch > 0) begin bt_scl = 0; fork begin #(bt_stretch); bt_scl = 1; end join_none end
          if (bt_kill_at >= 0 && bt_idx == bt_kill_at) bt_scl = 0;
        end
      end else if (bt_st == 3 && bt_cnt < 8) bt_sn = bt_d[7 - bt_cnt];
    end
    b_ps = scl; b_pd = sda;
  end
  // ---- controller model
  realtime h = 500; bit bc_lost = 0;
  task automatic bc_high();
    bc_scl = 1; wait_scl();
    fork begin fork #(h); @(negedge scl); join_any disable fork; end join
  endtask
  task automatic bc_start(); bc_sda = 1; #(h/2); bc_scl = 1; wait_scl(); #(h); bc_sda = 0; #(h); bc_scl = 0; #(h/4); endtask
  task automatic bc_stop(); bc_sda = 0; #(h/2); bc_scl = 1; wait_scl(); #(h); bc_sda = 1; #(2*h); endtask
  task automatic bc_bit(input bit w, output bit r);
    bc_sda = w; #(h/2); bc_scl = 1; wait_scl(); r = sda; if (w && !r) bc_lost = 1;
    fork begin fork #(h); @(negedge scl); join_any disable fork; end join
    bc_scl = 0; #(h/4);
  endtask
  task automatic bc_w(input logic [7:0] d, input bit ack, input string s);
    bit r; for (int i = 7; i >= 0; i--) bc_bit(d[i], r); bc_bit(1, r); eq(!r, ack, {s, " ack"});
  endtask
  task automatic bc_r(input logic [7:0] d, input bit ack, input string s);
    logic [7:0] q; bit r; for (int i = 7; i >= 0; i--) begin bc_bit(1, r); q[i] = r; end bc_bit(~ack, r); eq(q, d, {s, " data"});
  endtask
  // read a byte while another target pulls the zeros of o low
  task automatic bc_rx(input logic [7:0] o, output logic [7:0] q, input bit ack);
    bit r; for (int i = 7; i >= 0; i--) begin x_sda = o[i]; bc_bit(1, r); q[i] = r; end x_sda = 1; bc_bit(~ack, r);
  endtask
  // expected entries of the target receive queue
  task automatic trx(input int src, input int kind, input int d, input string s);
    logic [31:0] q; realtime t0; t0 = $realtime;
    do rd(TRX, q); while (!q[15] && $realtime - t0 < 2_000_000);
    eq(q[15:0], {1'b1, src[2:0], kind[3:0], d[7:0]}, {s, " entry"});
  endtask
  // ---- set-up
  task automatic reset_ip(); rst_n = 0; prst_n = 0; #(5*t_core + 100); rst_n = 1; prst_n = 1; #(6*t_core + 6*t_apb); seq = 0; mon = {}; endtask
  task automatic fast();       // short bit times for the functional tests, 100 MHz core clock
    set_tm(40, 30, 20, 20, 20, 40, 8, 6); wr(TICK, 100); wr(PADR, {18'd0, 6'd2, 2'd0, 6'd3});
    set_hs(12, 16, 3, 3, 16);
  endtask
  // ---- alarms of the safety build that were seen; a test without a fault has none
  logic [11:0] alm_seen = 0;
`include "tb_i2c_regs.svh"
  task automatic setbits(input int a, input logic [31:0] m, input logic [31:0] v); logic [31:0] q; rd(a, q); wr(a, (q & ~m) | v); endtask
`include "tb_i2c_tests.svh"
`ifdef TB_ASIL
`include "tb_i2c_sfty.svh"
`endif
`ifdef TB_DBG
`include "tb_dbg.svh"
`endif
`include "tb_i2c_sva.svh"
  int tid;
  // ---- a wait for SCL that never ends stops the run with an error
  task automatic wait_scl(); fork begin fork wait (scl); #(5_000_000); join_any disable fork; end join
    if (!scl) begin $display("FAIL %s @%0t: SCL is held low for ever after %s", tname, $time, last_s); $display("FAILED test %0d %s: %0d checks, %0d errors", tid, tname, n_chk, n_err + 1); $finish; end endtask
  // ---- end of test
  initial begin
    if (!$value$plusargs("TEST=%d", tid)) tid = 1;
`ifdef TB_VCD
    $dumpfile($sformatf("t%0d.vcd", tid)); $dumpvars(0, tb_i2c_top);
`endif
    reset_ip();
`ifdef TB_ASIL
    if (tid >= 20 && tid != 32 && tid != 33) run_sfty(tid); else
`endif
    run_test(tid);
    eq(n_hv, 0, "no high value driven outside Ultra Fast-mode");
`ifdef TB_ASIL
    case (tid)      // causes that a test makes itself
      13: alm_seen &= ~12'h601; 14: alm_seen &= (P_ASIL > 1) ? ~12'h663 : ~12'h603; 15: alm_seen &= ~12'h100; default: if (tid >= 20 && tid != 33) alm_seen = 0;
    endcase
    eq(alm_seen, 0, "no safety alarm without a fault");
`endif
    a_report();
    $display("%s test %0d %s: %0d checks, %0d errors", n_err ? "FAILED" : "PASSED", tid, tname, n_chk, n_err); $finish;
  end
  // Progress line with the main states, for a test that hangs
`ifdef TB_BEAT
  always begin #(500_000); if ($test$plusargs("BEAT")) begin $display("beat %0t [%0s] scl %b sda %b oe %b%b cmd %0d bit %0d tgt %0d bt %0d.%0d lvl %h resp seq %0d", $time, last_s, scl, sda, soe, daoe, dut.w_cmd_state, dut.gen_ctrl.u_ctrl_bit.reg_fsm_bit_current_state, dut.w_tgt_state, bt_st, bt_cnt, dut.w_que_lvl, seq); $fflush; end end
`endif
  initial begin #(80_000_000); $display("FAILED test %0d %s: watchdog, %0d errors", tid, tname, n_err); $finish; end
endmodule

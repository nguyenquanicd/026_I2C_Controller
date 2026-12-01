`timescale 1ns/1ps
// System-level self-checking testbench for m_legacy_i2c_wrap (apb_i2c + m_legacy_i2c_dma_cdc + m_legacy_i2c_misc), modified RTL only.
// One macro T_SYS_<NAME> selects the test; CLK_SLOW / CLK_FAST select the DMA clock (default 3.65 ns half period).
// Every check prints "TB_RESULT: PASS|FAIL <test> <check>". Expected values come from the register description, the I2C
// protocol and the DMA handshake described in the DMA CDC header (CLR acknowledges one APB beat, FIFO data moves by APB),
// never from the RTL output.
`ifdef CLK_SLOW
 `define DMA_HALF 16.5
 `define TSUF "_slow"
`elsif CLK_FAST
 `define DMA_HALF 1.3
 `define TSUF "_fast"
`else
 `define DMA_HALF 3.65
 `define TSUF ""
`endif

`ifndef SEED
 `define SEED 1
`endif

module tb_sys;
`ifdef GATE
  localparam GATE_SKIP = 1;   // the flattened netlist has no wire for the clear pulses towards the core: those checks are skipped
`else
  localparam GATE_SKIP = 0;
`endif
  reg HCLK = 1'b0;
  reg dma_clk = 1'b0;
  reg rst_n = 1'b0;
  reg dma_rst_n = 1'b0;
  always #5 HCLK = ~HCLK;
  always #(`DMA_HALF) dma_clk = ~dma_clk;

  reg  [15:0] PADDR = 16'h0;
  reg  [31:0] PWDATA = 32'h0;
  reg         PWRITE = 1'b0;
  reg         PSEL = 1'b0;
  reg         PENABLE = 1'b0;
  wire [31:0] PRDATA;
  wire        PREADY, PSLVERR, o_int;
  wire        o_tx_req, o_rx_req;
  wire        o_scl, o_sda, scl_oe, sda_oe;
  reg         tx_clr = 1'b0;
  reg         rx_clr = 1'b0;

  // wired-AND bus: DUT pads, testbench master (slave tests) and behavioral slave
  reg  tbm_scl_low = 1'b0;
  reg  tbm_sda_low = 1'b0;
  reg  sl_low = 1'b0;
  wire m_scl = scl_oe ? o_scl : 1'b1;
  wire m_sda = sda_oe ? o_sda : 1'b1;
  wire scl_line = m_scl & ~tbm_scl_low;
  wire sda_line = m_sda & ~tbm_sda_low & ~sl_low;

`ifdef GATE
  m_legacy_i2c_wrap dut (
`else
  m_legacy_i2c_wrap #(.PARA_APB_ADDR_WIDTH(16)) dut (
`endif
    .o_i2c_pad_scl_oe(scl_oe), .o_i2c_pad_sda_oe(sda_oe),
    .o_i2c_dma_tx_req(o_tx_req), .o_i2c_dma_rx_req(o_rx_req),
    .i_i2c_dma_aclk(dma_clk), .i_i2c_dma_areset_n(dma_rst_n),
    .i_i2c_dma_tx_clr(tx_clr), .i_i2c_dma_rx_clr(rx_clr),
    .i_i2c_apb_paddr(PADDR), .i_i2c_apb_penable(PENABLE), .i_i2c_apb_psel(PSEL),
    .i_i2c_apb_pwdata(PWDATA), .i_i2c_apb_pwrite(PWRITE),
    .i_i2c_clk(HCLK), .i_i2c_pad_scl(scl_line), .i_i2c_pad_sda(sda_line), .i_i2c_rst_n(rst_n),
    .o_i2c_apb_prdata(PRDATA), .o_i2c_apb_pready(PREADY), .o_i2c_apb_pslverr(PSLVERR),
    .o_i2c_int(o_int), .o_i2c_pad_scl(o_scl), .o_i2c_pad_sda(o_sda));

  // ------------------------------------------------------------------ check helper
  reg [31:0] rd;
  integer rxn = 0;
  integer mackn = 0;
  integer start_cnt = 0;
  integer stop_cnt = 0;
  integer irq_cnt = 0;
  string tname;
  integer fails = 0;
  integer passes = 0;
  task chk(input cond, input string what);
    begin
      if (cond) begin
        passes = passes + 1;
        $display("TB_RESULT: PASS %s %s", tname, what);
      end else begin
        fails = fails + 1;
        $display("TB_RESULT: FAIL %s %s  [t=%0t rd=%h rxn=%0d stop=%0d start=%0d mackn=%0d irq=%0d]", tname, what, $time, rd, rxn, stop_cnt, start_cnt, mackn, irq_cnt);
      end
    end
  endtask

  // ------------------------------------------------------------------ APB tasks (automatic and serialized: the DMA engine models share the bus)
  reg apb_busy = 1'b0;
  task automatic apb_write(input [15:0] a, input [31:0] d);
    begin
      wait (!apb_busy); apb_busy = 1'b1;
      @(posedge HCLK); PADDR <= a; PWDATA <= d; PWRITE <= 1'b1; PSEL <= 1'b1; PENABLE <= 1'b0;
      @(posedge HCLK); PENABLE <= 1'b1;
      @(posedge HCLK); PSEL <= 1'b0; PENABLE <= 1'b0; PWRITE <= 1'b0;
      apb_busy = 1'b0; #0.1;   // short yield so that a waiting thread (DMA engine) wins the lock before a polling loop
    end
  endtask

  task automatic apb_read(input [15:0] a, output [31:0] d);
    begin
      wait (!apb_busy); apb_busy = 1'b1;
      @(posedge HCLK); PADDR <= a; PWRITE <= 1'b0; PSEL <= 1'b1; PENABLE <= 1'b0;
      @(posedge HCLK); PENABLE <= 1'b1;
      @(posedge HCLK); d = PRDATA; PSEL <= 1'b0; PENABLE <= 1'b0;
      apb_busy = 1'b0; #0.1;
    end
  endtask

  localparam [15:0] R_PRE = 16'h00, R_CTRL = 16'h04, R_RX = 16'h08, R_STATUS = 16'h0C, R_TX = 16'h10, R_CMD = 16'h14,
                    R_TLOW = 16'h18, R_THIGH = 16'h1C, R_THDSTA = 16'h20, R_TSUSTA = 16'h24, R_THDDAT = 16'h28,
                    R_TSUSTO = 16'h2C, R_TBUF = 16'h30, R_TSP = 16'h34, R_SADDR = 16'h38, R_SCTRL = 16'h3C,
                    R_SSTAT = 16'h40, R_TXFC = 16'h44, R_RXFC = 16'h48, R_FSTAT = 16'h4C, R_CLKS = 16'h50, R_BURST = 16'h54;

  // ------------------------------------------------------------------ behavioral slave (same model as tb_i2c.sv)
  reg          sl_en = 1'b1;
  reg  [6:0]   sl_addr = 7'h2A;
  integer      sl_nack_idx = -1;
  integer      sl_nack_txn = -1;
  reg  [7:0]   rxlog [0:1023];
  reg          macklog [0:1023];
  integer      txn_no = -1;
  integer      sent_cnt = 0;
  reg          sda_p = 1'b1;
  reg          scl_p = 1'b1;
  reg          sl_act = 1'b0;
  reg          sl_rw = 1'b0;
  reg          sl_ackd = 1'b0;
  reg          sl_mack = 1'b0;
  reg  [7:0]   sl_sh = 8'h0;
  reg  [7:0]   sl_out = 8'h0;
  integer      sl_bit = 0;
  integer      sl_idx = 0;
  integer      sl_sbit = 0;
  integer      sl_state = 0;
  reg          ack_tmp;

  always @(scl_line or sda_line) begin
    if (sl_en) begin
      if (scl_line === 1'b1 && scl_p === 1'b1 && sda_p === 1'b1 && sda_line === 1'b0) begin
        sl_act = 1'b1; sl_state = 1; sl_bit = 0; sl_sh = 8'h0; sl_idx = 0; sl_low = 1'b0;
        start_cnt = start_cnt + 1; txn_no = txn_no + 1; sent_cnt = 0;
      end else if (scl_line === 1'b1 && scl_p === 1'b1 && sda_p === 1'b0 && sda_line === 1'b1) begin
        sl_act = 1'b0; sl_state = 0; sl_low = 1'b0; stop_cnt = stop_cnt + 1;
      end else if (scl_p === 1'b0 && scl_line === 1'b1 && sl_act) begin
        if (sl_state == 1 || sl_state == 2) begin
          if (sl_bit < 8) begin sl_sh = {sl_sh[6:0], sda_line}; sl_bit = sl_bit + 1; end
        end else if (sl_state == 3) begin
          if (sl_sbit == 9) begin
            sl_mack = (sda_line === 1'b0);
            macklog[mackn] = sl_mack; mackn = mackn + 1;
          end
        end
      end else if (scl_p === 1'b1 && scl_line === 1'b0 && sl_act) begin
        if (sl_state == 1 || sl_state == 2) begin
          if (sl_bit == 8) begin
            rxlog[rxn] = sl_sh; rxn = rxn + 1;
            if (sl_state == 1) begin ack_tmp = (sl_sh[7:1] == sl_addr); sl_rw = sl_sh[0]; end
            else ack_tmp = 1'b1;
            if (sl_nack_idx >= 0 && sl_idx == sl_nack_idx && (sl_nack_txn < 0 || txn_no == sl_nack_txn)) ack_tmp = 1'b0;
            sl_idx = sl_idx + 1; sl_ackd = ack_tmp; sl_low = ack_tmp; sl_bit = 9;
          end else if (sl_bit == 9) begin
            sl_low = 1'b0; sl_bit = 0; sl_sh = 8'h0;
            if (!sl_ackd) sl_state = 0;
            else if (sl_state == 1) begin
              if (sl_rw) begin
                sl_state = 3; sl_out = 8'hA0 + sent_cnt; sent_cnt = sent_cnt + 1; sl_low = ~sl_out[7]; sl_sbit = 1;
              end else sl_state = 2;
            end
          end
        end else if (sl_state == 3) begin
          if (sl_sbit >= 1 && sl_sbit < 8) begin sl_low = ~sl_out[7 - sl_sbit]; sl_sbit = sl_sbit + 1; end
          else if (sl_sbit == 8) begin sl_low = 1'b0; sl_sbit = 9; end
          else if (sl_sbit == 9) begin
            if (sl_mack) begin sl_out = 8'hA0 + sent_cnt; sent_cnt = sent_cnt + 1; sl_low = ~sl_out[7]; sl_sbit = 1; end
            else begin sl_low = 1'b0; sl_state = 0; end
          end
        end
      end
    end
    sda_p = sda_line; scl_p = scl_line;
  end

  always @(posedge o_int) irq_cnt = irq_cnt + 1;

  // ------------------------------------------------------------------ DMA engine models (DMA clock domain)
  // Standard DMA behaviour: on a request, move one byte over the APB TX/RX address, then pulse CLR for dma_clr_w DMA
  // clocks and wait for the request to fall. dma_gap_max adds a random wait (0..max DMA clocks) before each beat.
  reg dma_tx_on = 1'b0;
  reg dma_rx_on = 1'b0;
  integer dma_tx_n = 0, dma_tx_i = 0, tx_beats = 0;
  integer dma_rx_n = 0, dma_rx_i = 0, rx_beats = 0;
  integer dma_gap_max = 0;
  integer dma_clr_w = 1;
  integer eng_err = 0;
  reg [7:0] dma_txd [0:63];
  reg [7:0] dma_rxd [0:63];

  always @(posedge dma_clk) begin : tx_eng
    integer n, g;
    if (dma_tx_on && o_tx_req === 1'b1 && dma_tx_i < dma_tx_n) begin
      g = (dma_gap_max > 0) ? ($urandom % (dma_gap_max + 1)) : 0;
      repeat (g) @(posedge dma_clk);
      apb_write(R_TX, {24'h0, dma_txd[dma_tx_i]}); dma_tx_i = dma_tx_i + 1; tx_beats = tx_beats + 1;
      @(posedge dma_clk); tx_clr <= 1'b1;
      repeat (dma_clr_w) @(posedge dma_clk);
      tx_clr <= 1'b0;
      n = 0;
      while (o_tx_req === 1'b1 && n < 400) begin @(posedge dma_clk); n = n + 1; end
      if (n >= 400) begin eng_err = eng_err + 1; $display("TB_RESULT: FAIL %s TX request did not fall after CLR", tname); end
    end
  end

  always @(posedge dma_clk) begin : rx_eng
    integer n, g;
    reg [31:0] v;
    if (dma_rx_on && o_rx_req === 1'b1 && dma_rx_i < dma_rx_n) begin
      g = (dma_gap_max > 0) ? ($urandom % (dma_gap_max + 1)) : 0;
      repeat (g) @(posedge dma_clk);
      apb_read(R_RX, v); dma_rxd[dma_rx_i] = v[7:0]; dma_rx_i = dma_rx_i + 1; rx_beats = rx_beats + 1;
      @(posedge dma_clk); rx_clr <= 1'b1;
      repeat (dma_clr_w) @(posedge dma_clk);
      rx_clr <= 1'b0;
      n = 0;
      while (o_rx_req === 1'b1 && n < 400) begin @(posedge dma_clk); n = n + 1; end
      if (n >= 400) begin eng_err = eng_err + 1; $display("TB_RESULT: FAIL %s RX request did not fall after CLR", tname); end
    end
  end

  // ------------------------------------------------------------------ always-on monitors
  reg    dma_never = 1'b1;     // 1 while the test never enables DMA: any request is a violation
  reg    od_check = 1'b1;      // open-drain check (not valid in UFm push-pull mode)
  integer pready_bad = 0, pslverr_bad = 0, oe_bad = 0, od_bad = 0, req_bad = 0, x_bad = 0;
  integer core_tx_clr_cnt = 0, core_rx_clr_cnt = 0, scl_oe_cnt = 0, sda_oe_cnt = 0;

  always @(posedge HCLK) if (rst_n) begin
    if (PREADY !== 1'b1) pready_bad = pready_bad + 1;
    if (PSLVERR !== 1'b0) pslverr_bad = pslverr_bad + 1;
`ifndef GATE
    if (scl_oe !== ~dut.w_i2c_pad_scl_oen_n || sda_oe !== ~dut.w_i2c_pad_sda_oen_n) oe_bad = oe_bad + 1;
`endif
    if (od_check && ((scl_oe && o_scl) || (sda_oe && o_sda))) od_bad = od_bad + 1;
    if (^{o_int, o_tx_req, o_rx_req, scl_oe, sda_oe} === 1'bx) x_bad = x_bad + 1;
  end
  always @(posedge dma_clk) if (dma_rst_n && dma_never && (o_tx_req || o_rx_req)) req_bad = req_bad + 1;
`ifndef GATE
  always @(posedge dut.w_core_dma_tx_clr) core_tx_clr_cnt = core_tx_clr_cnt + 1;
  always @(posedge dut.w_core_dma_rx_clr) core_rx_clr_cnt = core_rx_clr_cnt + 1;
`endif
  always @(posedge scl_oe) scl_oe_cnt = scl_oe_cnt + 1;
  always @(posedge sda_oe) sda_oe_cnt = sda_oe_cnt + 1;

  // SCL phase widths in HCLK cycles (measured on the pad line while meas_en = 1)
  reg    meas_en = 1'b0;
  reg    scl_q = 1'b1;
  integer scl_cyc = 0, nlo = 0, nhi = 0;
  integer lo_w [0:63];
  integer hi_w [0:63];
  integer t_lo1, t_hi1, t_lo2, t_hi2, t_lo3, t_hi3;
  always @(posedge HCLK) begin
    scl_cyc = scl_cyc + 1;
    if (scl_line !== scl_q) begin
      if (meas_en) begin
        if (scl_q === 1'b1) begin if (nhi < 64) hi_w[nhi] = scl_cyc; nhi = nhi + 1; end
        else begin if (nlo < 64) lo_w[nlo] = scl_cyc; nlo = nlo + 1; end
      end
      scl_q = scl_line; scl_cyc = 0;
    end
  end

  // ------------------------------------------------------------------ helpers
  integer k, i, c0;
  reg     okc;

  task wait_irq(input integer maxclk);
    integer n;
    begin
      repeat (4) @(posedge HCLK);
      n = 0;
      while (!o_int && n < maxclk) begin @(posedge HCLK); n = n + 1; end
      if (n >= maxclk) chk(1'b0, "interrupt timeout");
    end
  endtask

  task wait_done(input integer maxclk);
    integer n; reg [31:0] sd;
    begin
      repeat (10) @(posedge HCLK);
      n = 0; sd = 32'h2;
      while (sd[1] && n < maxclk) begin apb_read(R_STATUS, sd); n = n + 3; end
      if (n >= maxclk) chk(1'b0, "done timeout");
    end
  endtask

  task wait_clks(input integer n);
    begin repeat (n) @(posedge HCLK); end
  endtask

  task do_reset;
    begin
      rst_n = 1'b0; dma_rst_n = 1'b0; dma_tx_on = 1'b0; dma_rx_on = 1'b0; tx_clr = 1'b0; rx_clr = 1'b0;
      wait_clks(5); rst_n = 1'b1; dma_rst_n = 1'b1; wait_clks(10);
      core_tx_clr_cnt = 0; core_rx_clr_cnt = 0; tx_beats = 0; rx_beats = 0; dma_tx_i = 0; dma_rx_i = 0;
    end
  endtask

  task init_core(input txf, input rxf);
    begin
      do_reset;
      apb_write(R_PRE, 32'd15);
      apb_write(R_CTRL, 32'hC0);
      if (txf) apb_write(R_TXFC, 32'h1);
      if (rxf) apb_write(R_RXFC, 32'h81);
      apb_write(R_CMD, 32'h01); wait_clks(10);
    end
  endtask

  // DMA test init: both resets, prescaler, core enable, FIFO controls given by the caller (0 = leave at reset value)
  task init_dma(input [7:0] txfc, input [7:0] rxfc);
    begin
      do_reset;
      dma_never = 1'b0;
      apb_write(R_PRE, 32'd15);
      apb_write(R_CTRL, 32'hC0);
      if (txfc != 8'h0) apb_write(R_TXFC, {24'h0, txfc});
      if (rxfc != 8'h0) apb_write(R_RXFC, {24'h0, rxfc});
      apb_write(R_CMD, 32'h01); wait_clks(10);
    end
  endtask

  task dma_tx_setup(input integer n, input [7:0] b0, input [7:0] base);
    integer j;
    begin
      dma_tx_n = n; dma_tx_i = 0; dma_txd[0] = b0;
      for (j = 1; j < n; j = j + 1) dma_txd[j] = base + j;
    end
  endtask

  task dma_pulse_tx(input integer w);
    begin @(posedge dma_clk); tx_clr <= 1'b1; repeat (w) @(posedge dma_clk); tx_clr <= 1'b0; end
  endtask
  task dma_pulse_rx(input integer w);
    begin @(posedge dma_clk); rx_clr <= 1'b1; repeat (w) @(posedge dma_clk); rx_clr <= 1'b0; end
  endtask

  task read_status(output [31:0] s); begin apb_read(R_STATUS, s); end endtask
  task read_fstat(output [31:0] s); begin apb_read(R_FSTAT, s); end endtask
  task read_burst(output [31:0] s); begin apb_read(R_BURST, s); end endtask

  task tb_start; begin tbm_sda_low = 1'b0; tbm_scl_low = 1'b0; #800; tbm_sda_low = 1'b1; #800; tbm_scl_low = 1'b1; #400; end endtask
  task tb_wbit(input b); begin tbm_sda_low = ~b; #400; tbm_scl_low = 1'b0; #800; tbm_scl_low = 1'b1; #400; end endtask
  task tb_rbit(output b); begin tbm_sda_low = 1'b0; #400; tbm_scl_low = 1'b0; #400; b = sda_line; #400; tbm_scl_low = 1'b1; #400; end endtask
  task tb_stop; begin tbm_sda_low = 1'b1; #400; tbm_scl_low = 1'b0; #800; tbm_sda_low = 1'b0; #800; end endtask
  task tb_wbyte(input [7:0] d, output a);
    integer ii;
    begin for (ii = 7; ii >= 0; ii = ii - 1) tb_wbit(d[ii]); tb_rbit(a); end
  endtask
  task tb_rbyte(input nack, output [7:0] d);
    integer ii; reg bb;
    begin d = 8'h0; for (ii = 7; ii >= 0; ii = ii - 1) begin tb_rbit(bb); d = {d[6:0], bb}; end tb_wbit(nack); end
  endtask

  // stretch-aware variants: after releasing SCL wait until the line is really high
  task tb_rbit_s(output b); begin tbm_sda_low = 1'b0; #400; tbm_scl_low = 1'b0; wait (scl_line === 1'b1); #400; b = sda_line; #400; tbm_scl_low = 1'b1; #400; end endtask
  task tb_wbyte_s(input [7:0] d, output a);
    integer ii;
    begin for (ii = 7; ii >= 0; ii = ii - 1) tb_wbit(d[ii]); tb_rbit_s(a); end
  endtask
  task tb_rbyte_s(input nack, output [7:0] d);
    integer ii; reg bb;
    begin d = 8'h0; for (ii = 7; ii >= 0; ii = ii - 1) begin tb_rbit_s(bb); d = {d[6:0], bb}; end tb_wbit(nack); end
  endtask

  // ------------------------------------------------------------------ tests
  reg        ab;
  reg  [7:0] bd;
  reg  [7:0] bb6 [0:7];
  integer    irq0;
  integer    n2, bi, s0, n_f, nfall = 0;
  reg  [7:0] oth;
  always @(negedge scl_line) nfall = nfall + 1;
  // Bus-edge recorder for the timing parameters of the I2C standard (UM10204 table of section 6.1): HCLK cycle of every edge
  // kind 1 = SCL fall, 2 = SCL rise, 3 = SDA fall while SCL is high (START), 4 = SDA rise while SCL is high (STOP),
  // 5 = SDA change while SCL is low (data change)
  integer cyc = 0, nev = 0;
  integer ev_t [0:255];
  integer ev_k [0:255];
  reg     ev_en = 1'b0, ev_scl = 1'b1, ev_sda = 1'b1;
  always @(posedge HCLK) begin
    cyc = cyc + 1;
    if (ev_en) begin
      if (scl_line !== ev_scl) begin
        if (nev < 256) begin ev_t[nev] = cyc; ev_k[nev] = (scl_line === 1'b0) ? 1 : 2; end
        nev = nev + 1;
      end else if (sda_line !== ev_sda) begin
        if (nev < 256) begin ev_t[nev] = cyc; ev_k[nev] = (scl_line === 1'b1) ? ((sda_line === 1'b0) ? 3 : 4) : 5; end
        nev = nev + 1;
      end
    end
    ev_scl = scl_line; ev_sda = sda_line;
  end
  function integer ev_next(input integer kind, input integer from);
    integer ii;
    begin
      ev_next = -1;
      for (ii = from; ii < nev && ii < 256 && ev_next < 0; ii = ii + 1) if (ev_k[ii] == kind) ev_next = ii;
    end
  endfunction
  function integer ev_prev(input integer kind, input integer from);
    integer ii;
    begin
      ev_prev = -1;
      for (ii = from; ii >= 0 && ev_prev < 0; ii = ii - 1) if (ev_k[ii] == kind) ev_prev = ii;
    end
  endfunction
  integer m_hdsta, m_susta, m_susto, m_tbuf, m_hddat;
  integer a_hdsta, a_susta, a_susto, a_tbuf, a_hddat;

  // one sequence: START+byte, repeated START+byte, STOP, START+byte, STOP; then the five parameters are extracted
  task timing_seq;
    integer i1, i2, i3, i4, i5, ii, d;
    begin
      nev = 0; ev_en = 1'b1;
      apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_done(100000);
      apb_write(R_TX, 32'h11); apb_write(R_CMD, 32'h90); wait_done(100000);
      apb_write(R_CMD, 32'h41); wait_irq(100000);          // a STOP-only command never sets TIP: wait for its completion interrupt
      apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_done(100000);
      apb_write(R_CMD, 32'h41); wait_irq(100000);
      wait_clks(200); ev_en = 1'b0;
      i1 = ev_next(3, 0);                       // START
      i2 = ev_next(1, i1 + 1);                  // first SCL fall after it
      m_hdsta = ev_t[i2] - ev_t[i1];
      i3 = ev_next(3, i2 + 1);                  // repeated START
      m_susta = ev_t[i3] - ev_t[ev_prev(2, i3 - 1)];
      i4 = ev_next(4, i3 + 1);                  // STOP
      m_susto = ev_t[i4] - ev_t[ev_prev(2, i4 - 1)];
      i5 = ev_next(3, i4 + 1);                  // next START after the STOP
      m_tbuf = ev_t[i5] - ev_t[i4];
      m_hddat = 100000;                         // shortest SCL fall to SDA change inside the first byte
      for (ii = i2; ii < i3; ii = ii + 1)
        if (ev_k[ii] == 5) begin d = ev_t[ii] - ev_t[ev_prev(1, ii - 1)]; if (d < m_hddat) m_hddat = d; end
    end
  endtask

  // ------------------------------------------------------------------ helpers of the combined tests
  // Software ISR model: acknowledges the interrupt (IACK-only CMD write) every time o_i2c_int rises while isr_en = 1.
  reg     isr_en = 1'b0;
  integer isr_cnt = 0;
  always @(posedge o_int) if (isr_en) begin apb_write(R_CMD, 32'h01); isr_cnt = isr_cnt + 1; end

  // UFm byte: send one byte with the single-byte command and capture the nine pad clock pulses
  reg [8:0] sh9;
  integer   nb9;
  task ufm_send(input [7:0] data, input [7:0] cmd, output [8:0] shout, output integer nbout);
    reg [8:0] shl; integer nbl; reg prev;
    begin
      shl = 9'h0; nbl = 0; prev = 1'b1;
      fork
        begin apb_write(R_TX, {24'h0, data}); apb_write(R_CMD, {24'h0, cmd}); wait_irq(100000); end
        begin
          forever begin
            @(posedge HCLK);
            if (scl_oe === 1'b1) begin
              if (o_scl === 1'b1 && prev === 1'b0 && nbl < 9) begin shl = {shl[7:0], o_sda}; nbl = nbl + 1; end
              prev = o_scl;
            end
          end
        end
      join_any
      disable fork;
      shout = shl; nbout = nbl;
    end
  endtask

  // Scoreboard operations of the randomized test
  integer rn, rsel, rlen, rnd_fail = 0;
  reg [7:0] rex [0:63];
  reg [7:0] rgot [0:63];

  task rnd_report(input integer ok, input string what);
    begin
      if (!ok) rnd_fail = rnd_fail + 1;
      chk(ok != 0, what);
    end
  endtask

  // wait until the TX FIFO holds at least one byte (a write command on an empty FIFO is rejected by design)
  task wait_tx_nonempty;
    integer w; reg [31:0] f;
    begin
      f = 32'h10; w = 0;
      while (f[4] && w < 300000) begin apb_read(R_FSTAT, f); w = w + 3; wait_clks(5); end
    end
  endtask

  task op_dma_write(input integer n);
    integer j, kk, ok;
    begin
      dma_txd[0] = 8'h54; for (j = 1; j <= n; j = j + 1) dma_txd[j] = $urandom;
      dma_tx_n = n + 1; dma_tx_i = 0;
      dma_gap_max = (($urandom % 3) == 0) ? 3000 : 0;   // sometimes a slow DMA: the burst must stall on the empty FIFO
      apb_write(R_TXFC, 32'h45); dma_tx_on = 1'b1; wait_tx_nonempty; wait_clks(100);
      kk = rxn; apb_write(R_BURST, n + 1); apb_write(R_CMD, 32'hD1);
      wait_done(6000000); wait_clks(500);
      dma_gap_max = 0;
      ok = (rxn - kk == n + 1);
      for (j = 0; j <= n; j = j + 1) if (rxlog[kk + j] !== dma_txd[j]) ok = 0;
      rnd_report(ok, "random op: master DMA write burst matches the scoreboard");
      dma_tx_on = 1'b0;
    end
  endtask

  task op_dma_read(input integer n);
    integer j, ok;
    begin
      dma_txd[0] = 8'h55; dma_tx_n = 1; dma_tx_i = 0;
      apb_write(R_TXFC, 32'h45); apb_write(R_RXFC, 32'h15); dma_tx_on = 1'b1; wait_tx_nonempty; wait_clks(100);
      apb_write(R_BURST, 0); apb_write(R_CMD, 32'h90); wait_done(300000);
      dma_tx_on = 1'b0;
      dma_rx_n = n; dma_rx_i = 0; dma_rx_on = 1'b1;
      dma_gap_max = (($urandom % 3) == 0) ? 3000 : 0;   // sometimes a slow DMA: the master pauses on the full RX FIFO
      apb_write(R_BURST, n); apb_write(R_CMD, 32'h61); wait_done(6000000);
      begin : rxw integer w; w = 0; while (dma_rx_i < n && w < 600000) begin wait_clks(10); w = w + 10; end end
      wait_clks(500);
      dma_gap_max = 0;
      ok = (dma_rx_i == n);
      for (j = 0; j < n; j = j + 1) if (dma_rxd[j] !== 8'hA0 + j) ok = 0;
      rnd_report(ok, "random op: master DMA read burst matches the scoreboard");
      dma_rx_on = 1'b0;
    end
  endtask

  task op_legacy;
    integer kk, ok; reg [7:0] d;
    begin
      d = $urandom;
      apb_write(R_TXFC, 32'h00);
      kk = rxn;
      apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_done(300000);
      apb_write(R_CMD, 32'h01);
      apb_write(R_TX, {24'h0, d}); apb_write(R_CMD, 32'h51); wait_done(300000); wait_clks(500);
      ok = (rxn - kk == 2 && rxlog[kk] === 8'h54 && rxlog[kk + 1] === d);
      rnd_report(ok, "random op: legacy two-byte write matches the scoreboard");
    end
  endtask

  task op_ext_write(input integer m);
    integer j, ok;
    begin
      for (j = 0; j < m; j = j + 1) rex[j] = $urandom;
      apb_write(R_RXFC, 32'h15);
      dma_rx_n = m; dma_rx_i = 0; dma_rx_on = 1'b1;
      tb_start; tb_wbyte_s(8'h66, ab);
      for (j = 0; j < m; j = j + 1) tb_wbyte_s(rex[j], ab);
      tb_stop; wait_clks(2500);
      ok = (dma_rx_i == m);
      for (j = 0; j < m; j = j + 1) if (dma_rxd[j] !== rex[j]) ok = 0;
      rnd_report(ok, "random op: external write to the slave drained by DMA RX matches the scoreboard");
      dma_rx_on = 1'b0;
    end
  endtask

  task op_ext_read(input integer m);
    integer j, ok;
    begin
      for (j = 0; j < m; j = j + 1) dma_txd[j] = $urandom;
      dma_tx_n = m; dma_tx_i = 0;
      apb_write(R_TXFC, 32'h45); dma_tx_on = 1'b1; wait_clks(400);
      tb_start; tb_wbyte_s(8'h67, ab);
      for (j = 0; j < m; j = j + 1) begin tb_rbyte_s((j == m - 1), bd); rgot[j] = bd; end
      tb_stop; wait_clks(300);
      ok = 1;
      for (j = 0; j < m; j = j + 1) if (rgot[j] !== dma_txd[j]) ok = 0;
      rnd_report(ok, "random op: external read of the slave fed by DMA TX matches the scoreboard");
      dma_tx_on = 1'b0;
    end
  endtask

  initial begin
    tname = "unnamed";
`ifdef T_SYS_RESET_PADS
    tname = "tb_sys_reset_pads";
    sl_en = 1'b0;
    do_reset; wait_clks(20);
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "pad output enables inactive after reset (bus released)");
    chk(scl_line === 1'b1 && sda_line === 1'b1, "SCL and SDA idle high");
    chk(o_int === 1'b0 && o_tx_req === 1'b0 && o_rx_req === 1'b0, "interrupt and DMA requests low after reset");
    apb_read(R_CTRL, rd); chk(rd === 32'h0, "i2c_ctrl reads 0 through the wrapper");
    apb_read(R_FSTAT, rd); chk(rd === 32'h00001010, "fifo status reset value through the wrapper");
    apb_write(R_BURST, 32'h5A); apb_read(R_BURST, rd); chk(rd === 32'h0000005A, "register at offset 0x54 reachable (16-bit APB address)");
    apb_write(R_SADDR, 32'h2B3); apb_read(R_SADDR, rd); chk(rd === 32'h000002B3, "10-bit slave address register through the wrapper");
    apb_write(R_PRE, 32'hFFFF); apb_read(R_PRE, rd); chk(rd === 32'h0000FFFF, "full 32-bit write and read data path");
    rst_n = 1'b0; wait_clks(3); rst_n = 1'b1; wait_clks(3);
    apb_read(R_PRE, rd); chk(rd === 32'h0, "register reset by i_i2c_rst_n");
    // OpenCores revision 1.8: a reset pulse shorter than 3 clock cycles must not raise an erroneous arbitration-lost flag or interrupt
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0); wait_clks(20);
    @(posedge HCLK); rst_n <= 1'b0; @(posedge HCLK); rst_n <= 1'b1; wait_clks(20);
    read_status(rd); chk(rd[5] === 1'b0 && o_int === 1'b0, "one-clock reset pulse: no arbitration-lost flag and no interrupt afterwards");
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0); wait_clks(200);
    read_status(rd); chk(rd[5] === 1'b0 && o_int === 1'b0, "core enabled after the short reset: still no arbitration-lost flag");
`endif
`ifdef T_SYS_LEGACY_WRITE
    tname = "tb_sys_legacy_write";
    init_core(0, 0);
    irq0 = irq_cnt;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_irq(100000);
    read_status(rd); chk(rd[7] === 1'b0, "address acknowledged (rxack = 0)");
    apb_write(R_TX, 32'h11); apb_write(R_CMD, 32'h11); wait_irq(100000);
    apb_write(R_TX, 32'h22); apb_write(R_CMD, 32'h51); wait_irq(100000);
    wait_clks(200);
    chk(start_cnt === 1 && stop_cnt === 1, "one START and one STOP seen on the pads");
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11 && rxlog[2] === 8'h22, "bytes on the bus 54 11 22");
    chk(irq_cnt - irq0 === 3, "one o_i2c_int rise per byte");
    chk(scl_oe_cnt > 20 && sda_oe_cnt > 3, "SCL and SDA output enables toggled (active high, through m_legacy_i2c_misc)");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    chk(o_int === 1'b0, "o_i2c_int cleared by the interrupt acknowledge");
`endif
`ifdef T_SYS_LEGACY_READ
    tname = "tb_sys_legacy_read";
    init_core(0, 0);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_irq(100000);
    apb_write(R_CMD, 32'h21); wait_irq(100000);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0, "first byte A0");
    apb_write(R_CMD, 32'h69); wait_irq(100000);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA1, "second byte A1");
    wait_clks(200);
    chk(mackn === 2 && macklog[0] === 1'b1 && macklog[1] === 1'b0, "first byte acknowledged, last byte not");
    chk(stop_cnt === 1, "STOP after the last byte");
    apb_write(R_CMD, 32'h01);
`endif
`ifdef T_SYS_BURST_WRITE
    tname = "tb_sys_burst_write";
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    irq0 = irq_cnt;
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(300);
    chk(irq_cnt - irq0 === 1, "one interrupt for the whole burst");
    chk(rxn === 4 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11 && rxlog[2] === 8'h22 && rxlog[3] === 8'h33, "bytes 54 11 22 33 on the bus");
    chk(start_cnt === 1 && stop_cnt === 1, "one START and one STOP");
    read_burst(rd); chk(rd[15:8] === 8'd0 && rd[7:0] === 8'd4, "burst length kept, bytes left 0");
`endif
`ifdef T_SYS_BURST_READ
    tname = "tb_sys_burst_read";
    init_core(1, 1);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_BURST, 32'd4);
    irq0 = irq_cnt;
    apb_write(R_CMD, 32'h61);
    wait_done(400000); wait_clks(300);
    chk(irq_cnt - irq0 === 1, "one interrupt for the read burst");
    chk(mackn === 4 && macklog[0] === 1'b1 && macklog[1] === 1'b1 && macklog[2] === 1'b1 && macklog[3] === 1'b0, "ack, ack, ack, nack");
    chk(stop_cnt === 1, "STOP after the burst");
    read_fstat(rd); chk(rd[11:8] === 4'd4, "four bytes in the RX FIFO");
    for (i = 0; i < 4; i = i + 1) begin apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0 + i, "RX FIFO byte in order"); end
`endif
`ifdef T_SYS_BURST_NACK
    tname = "tb_sys_burst_nack";
    sl_nack_idx = 1;
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    irq0 = irq_cnt;
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn === 2 && stop_cnt === 1, "burst aborted after the refused byte, STOP sent");
    chk(irq_cnt - irq0 === 1, "one interrupt");
    read_status(rd); chk(rd[4] === 1'b1 && rd[3] === 1'b0, "data NACK flag set");
    read_fstat(rd); chk(rd[4] === 1'b1, "TX FIFO flushed");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    chk(o_int === 1'b0, "interrupt pin released by the acknowledge");
`endif
`ifdef T_SYS_INT_MASK
    tname = "tb_sys_int_mask";
    do_reset;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'h80);
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_done(100000); wait_clks(50);
    read_status(rd); chk(rd[0] === 1'b1, "interrupt flag set in the status register");
    chk(o_int === 1'b0 && irq_cnt === 0, "o_i2c_int stays low while IEN = 0");
    apb_write(R_CTRL, 32'hC0); wait_clks(5);
    chk(o_int === 1'b1, "o_i2c_int rises when IEN is set with the flag pending");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    chk(o_int === 1'b0, "o_i2c_int low after the interrupt acknowledge");
    apb_write(R_CMD, 32'h41); wait_irq(100000); wait_clks(300);
    chk(stop_cnt === 1, "STOP sent");
    chk(o_int === 1'b1, "the STOP command completion raises the interrupt again");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    chk(o_int === 1'b0, "o_i2c_int low after the second acknowledge");
`endif
`ifdef T_SYS_SLAVE_RX_TX
    tname = "tb_sys_slave_rx_tx";
    sl_en = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'h80);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h01);
    wait_clks(50);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "slave acknowledges its write address");
    tb_wbyte(8'h5A, ab); chk(ab === 1'b0, "slave acknowledges the data byte"); tb_stop;
    wait_clks(50);
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b1 && rd[7] === 1'b1, "address match and rx_valid flags");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "received byte 5A");
    apb_write(R_SSTAT, 32'h3FF);
    apb_write(R_TX, 32'hC3); wait_clks(20);
    tb_start; tb_wbyte(8'h67, ab); chk(ab === 1'b0, "slave acknowledges its read address");
    tb_rbyte(1'b1, bd); tb_stop;
    chk(bd === 8'hC3, "slave transmitted C3");
    chk(scl_oe === 1'b0, "the slave does not hold SCL after the transfer");
`endif
`ifdef T_SYS_UFM
    tname = "tb_sys_ufm";
    sl_en = 1'b0; od_check = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15);
    apb_write(R_TLOW, 32'd5); apb_write(R_THIGH, 32'd5); apb_write(R_THDSTA, 32'd5); apb_write(R_TSUSTA, 32'd5);
    apb_write(R_THDDAT, 32'd3); apb_write(R_TSUSTO, 32'd5); apb_write(R_TBUF, 32'd5);
    apb_write(R_CTRL, 32'h50); apb_write(R_CTRL, 32'hD0);
    begin : ufm
      reg [8:0] sh; integer nb; reg prev; integer oe_low;
      sh = 9'h0; nb = 0; prev = 1'b1; oe_low = 0;
      fork
        begin
          apb_write(R_TX, 32'hA5); apb_write(R_CMD, 32'hD1); wait_irq(100000);
        end
        begin
          forever begin
            @(posedge HCLK);
            if (scl_oe === 1'b1) begin
              if (o_scl === 1'b1 && prev === 1'b0 && nb < 9) begin sh = {sh[7:0], o_sda}; nb = nb + 1; end
              prev = o_scl;
            end else oe_low = oe_low + 1;
          end
        end
      join_any
      disable fork;
      chk(nb >= 9, "nine clock pulses sampled on the wrapper pads");
      chk(sh[8:1] === 8'hA5, "UFm byte A5 MSB first");
      chk(sh[0] === 1'b1, "ninth bit driven high");
      chk(oe_low == 0, "UFm: SCL pad enable stays active during the transfer (push-pull)");
    end
    read_status(rd); chk(rd[7] === 1'b1, "rxack reads 1 in UFm");
`endif
`ifdef T_SYS_RESET_MID_BURST
    tname = "tb_sys_reset_mid_burst";
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait (rxn == 2);
    @(negedge scl_line);
    rst_n = 1'b0; wait_clks(5);
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "pads released while the I2C reset is active");
    chk(o_int === 1'b0, "interrupt low during reset");
    rst_n = 1'b1; wait_clks(20);
    chk(scl_line === 1'b1 && sda_line === 1'b1, "bus idle after the reset in the middle of a burst");
    apb_read(R_BURST, rd); chk(rd === 32'h0, "burst register reset");
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0); apb_write(R_TXFC, 32'h1);
    k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h77);
    apb_write(R_BURST, 32'd2); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn - k === 2 && rxlog[k] === 8'h54 && rxlog[k+1] === 8'h77, "a new burst runs normally after the reset");
    chk(stop_cnt >= 1, "STOP sent at the end of the new burst");
`endif
`ifdef T_SYS_DUAL_ARB_LOSS
    tname = "tb_sys_dual_arb_loss";
    init_core(1, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'hFF); apb_write(R_TX, 32'hFF); apb_write(R_TX, 32'hFF);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait (rxn == 1);
    @(negedge scl_line);
    tbm_sda_low = 1'b1;
    k = 0; rd = 32'h0;
    while (!rd[5] && k < 2000) begin apb_read(R_STATUS, rd); k = k + 1; end
    chk(rd[5] === 1'b1, "arbitration lost flag set");
    tbm_scl_low = 1'b1;
    wait_clks(20);
    chk(o_int === 1'b1, "o_i2c_int raised by the arbitration loss");
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "pads released after the arbitration loss");
    tb_stop;
    wait_clks(100);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_TXFC, 32'h3); wait_clks(10);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "own slave acknowledges its address after the loss");
    tb_wbyte(8'h5A, ab); chk(ab === 1'b0, "own slave acknowledges the data byte"); tb_stop;
    wait_clks(100);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "slave received byte 5A");
`endif
`ifdef T_SYS_DMA_TX
    tname = {"tb_sys_dma_tx", `TSUF};
    init_dma(8'h0, 8'h0);
    dma_tx_setup(12, 8'h54, 8'h10);
    apb_write(R_TXFC, 32'h45); dma_tx_on = 1'b1;
    wait_clks(1500);
    read_fstat(rd); chk(rd[3:0] === 4'd5, "DMA filled the TX FIFO to watermark + 1 and stopped");
    chk(tx_beats === 5 && (GATE_SKIP || core_tx_clr_cnt === 5), "five DMA beats, five clear pulses at the core");
    chk(o_tx_req === 1'b0, "request low while the FIFO is above the watermark");
    apb_write(R_BURST, 32'd12); apb_write(R_CMD, 32'hD1);
    wait_done(600000); wait_clks(1500);
    chk(rxn === 12, "twelve bytes reached the external slave");
    okc = 1'b1; for (i = 0; i < 12; i = i + 1) if (rxlog[i] !== dma_txd[i]) okc = 1'b0;
    chk(okc, "all twelve bytes in the DMA order (FIFO refilled by DMA during the burst)");
    chk(tx_beats === 12 && (GATE_SKIP || core_tx_clr_cnt === 12), "one core clear pulse per DMA beat");
    chk(start_cnt === 1 && stop_cnt === 1, "one START and one STOP");
    read_fstat(rd); chk(rd[4] === 1'b1, "TX FIFO empty at the end");
    chk(eng_err === 0, "DMA request always fell after CLR");
`endif
`ifdef T_SYS_DMA_BOTH
    tname = {"tb_sys_dma_both", `TSUF};
    init_dma(8'h45, 8'h15);
    dma_tx_setup(3, 8'h54, 8'h00); dma_txd[1] = 8'h00; dma_txd[2] = 8'h01;
    dma_tx_on = 1'b1;
    wait_clks(600);
    apb_write(R_BURST, 32'd3); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h00 && rxlog[2] === 8'h01, "write burst 54 00 01 fed by DMA TX");
    chk(stop_cnt === 1, "STOP after the write burst");
    apb_write(R_BURST, 32'd0);
    dma_txd[0] = 8'h55; dma_tx_i = 0; dma_tx_n = 1;
    wait_clks(600);
    apb_write(R_CMD, 32'h90); wait_done(100000);
    dma_rx_n = 6; dma_rx_i = 0; dma_rx_on = 1'b1;
    apb_write(R_BURST, 32'd6); apb_write(R_CMD, 32'h61);
    wait_done(600000); wait_clks(1500);
    chk(rxn === 4 && rxlog[3] === 8'h55, "read address 55 sent from the DMA-fed TX FIFO");
    okc = 1'b1; for (i = 0; i < 6; i = i + 1) if (dma_rxd[i] !== 8'hA0 + i) okc = 1'b0;
    chk(okc && rx_beats === 6, "six bytes A0..A5 moved by DMA RX in order");
    chk(start_cnt === 2 && stop_cnt === 2, "two transactions on the bus");
    read_fstat(rd); chk(rd[4] === 1'b1 && rd[12] === 1'b1, "both FIFOs empty at the end");
    chk((GATE_SKIP || core_rx_clr_cnt === 6), "one RX core clear pulse per DMA beat");
    chk(eng_err === 0, "DMA requests always fell after CLR");
`endif
`ifdef T_SYS_DMA_RX_STALL
    tname = "tb_sys_dma_rx_stall";
    init_dma(8'h01, 8'h15);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_BURST, 32'd12); apb_write(R_CMD, 32'h61);
    wait_clks(120000);
    read_fstat(rd); chk(rd[11:8] === 4'd8 && rd[15] === 1'b0, "RX FIFO full, no byte lost, DMA engine idle");
    chk(o_rx_req === 1'b1, "RX request asserted while data waits for the DMA");
    chk(stop_cnt === 0 && (mackn === 8 || mackn === 9), "master paused with the FIFO full");
    dma_rx_n = 12; dma_rx_i = 0; dma_rx_on = 1'b1;
    wait_done(800000); wait_clks(2000);
    chk(rx_beats === 12, "twelve DMA beats");
    okc = 1'b1; for (i = 0; i < 12; i = i + 1) if (dma_rxd[i] !== 8'hA0 + i) okc = 1'b0;
    chk(okc, "twelve bytes A0..AB in order, none lost");
    chk(stop_cnt === 1, "STOP after the twelfth byte");
    chk(o_rx_req === 1'b0, "request low with the RX FIFO empty");
`endif
`ifdef T_SYS_DMA_RX_SLAVE
    tname = "tb_sys_dma_rx_slave";
    sl_en = 1'b0;
    do_reset; dma_never = 1'b0;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'h80);
    apb_write(R_RXFC, 32'h15);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h01);
    wait_clks(50);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "slave acknowledges its address");
    tb_wbyte(8'h5A, ab); tb_wbyte(8'h5B, ab); tb_wbyte(8'h5C, ab); tb_stop;
    wait_clks(300);
    read_fstat(rd); chk(rd[11:8] === 4'd3, "three bytes in the RX FIFO");
    chk(o_rx_req === 1'b1, "RX request while slave data waits");
    dma_rx_n = 3; dma_rx_i = 0; dma_rx_on = 1'b1;
    wait_clks(1500);
    chk(dma_rxd[0] === 8'h5A && dma_rxd[1] === 8'h5B && dma_rxd[2] === 8'h5C, "DMA moved 5A 5B 5C in order");
    read_fstat(rd); chk(rd[12] === 1'b1, "RX FIFO empty");
    chk(o_rx_req === 1'b0 && rx_beats === 3 && (GATE_SKIP || core_rx_clr_cnt === 3), "request low, three beats, three core clears");
`endif
`ifdef T_SYS_DMA_TX_SLAVE
    tname = "tb_sys_dma_tx_slave";
    sl_en = 1'b0;
    do_reset; dma_never = 1'b0;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'h80);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h01);
    dma_tx_setup(6, 8'hC0, 8'hC0);
    apb_write(R_TXFC, 32'h45); dma_tx_on = 1'b1;
    wait_clks(1500);
    read_fstat(rd); chk(rd[3:0] === 4'd5, "DMA preloaded five bytes");
    tb_start; tb_wbyte(8'h67, ab); chk(ab === 1'b0, "slave acknowledges its read address");
    for (i = 0; i < 6; i = i + 1) begin tb_rbyte((i == 5), bd); bb6[i] = bd; end
    tb_stop;
    okc = 1'b1; for (i = 0; i < 6; i = i + 1) if (bb6[i] !== 8'hC0 + i) okc = 1'b0;
    chk(okc, "slave transmitted C0..C5 supplied by the DMA, FIFO refilled during the read");
    wait_clks(300);
    read_fstat(rd); chk(rd[4] === 1'b1, "TX FIFO empty after the read");
    chk(tx_beats === 6 && (GATE_SKIP || core_tx_clr_cnt === 6), "six DMA beats");
`endif
`ifdef T_SYS_DMA_DISABLE
    tname = "tb_sys_dma_disable";
    sl_en = 1'b0;
    init_dma(8'h0, 8'h0);
    apb_write(R_TXFC, 32'h45); wait_clks(200);
    chk(o_tx_req === 1'b1, "TX request while the FIFO is at or below the watermark");
    apb_write(R_TXFC, 32'h41); wait_clks(100);
    chk(o_tx_req === 1'b0, "TX request drops when the DMA bit is cleared");
    apb_write(R_TXFC, 32'h45); wait_clks(200);
    chk(o_tx_req === 1'b1, "TX request returns when the DMA bit is set again");
    apb_write(R_CTRL, 32'h40); wait_clks(100);
    chk(o_tx_req === 1'b0, "TX request drops when the core is disabled");
    apb_write(R_CTRL, 32'hC0); wait_clks(200);
    chk(o_tx_req === 1'b1, "TX request returns when the core is enabled again");
    apb_write(R_TXFC, 32'h47); wait_clks(200);
    chk(o_tx_req === 1'b1, "TX request present after a flush of the empty FIFO");
    apb_write(R_RXFC, 32'h15); wait_clks(100);
    chk(o_rx_req === 1'b0, "RX request low while the RX FIFO is empty");
    apb_write(R_RXFC, 32'h05); wait_clks(100);
    chk(o_rx_req === 1'b0, "RX request low while the RX FIFO is empty, watermark 0");
    apb_write(R_TXFC, 32'h00); wait_clks(100);
    chk(o_tx_req === 1'b0, "TX request low with the FIFO disabled");
`endif
`ifdef T_SYS_DMA_SPURIOUS_CLR
    tname = "tb_sys_dma_spurious_clr";
    sl_en = 1'b0;
    init_dma(8'h0, 8'h0);
    dma_pulse_tx(1); dma_pulse_rx(1); wait_clks(100);
    chk((GATE_SKIP || core_tx_clr_cnt === 0) && (GATE_SKIP || core_rx_clr_cnt === 0), "no clear reaches the core while no request is pending");
    apb_write(R_TXFC, 32'h45); wait_clks(200);
    chk(o_tx_req === 1'b1, "TX request pending");
    @(posedge dma_clk); tx_clr <= 1'b1; repeat (30) @(posedge dma_clk); tx_clr <= 1'b0;
    wait_clks(300);
    chk((GATE_SKIP || core_tx_clr_cnt === 1), "a 30-clock clear pulse gives exactly one core clear");
    read_fstat(rd); chk(rd[3:0] === 4'd0, "CLR never pushes a byte into the FIFO");
    chk(o_tx_req === 1'b1, "request returns because the FIFO is still below the watermark");
    dma_pulse_tx(1); wait_clks(300);
    chk((GATE_SKIP || core_tx_clr_cnt === 2), "second separate clear pulse gives a second core clear");
    dma_pulse_tx(1); wait_clks(300);
    chk((GATE_SKIP || core_tx_clr_cnt === 3), "third separate clear pulse gives a third core clear");
    apb_write(R_TXFC, 32'h41); wait_clks(100);
    dma_pulse_tx(1); wait_clks(200);
    chk((GATE_SKIP || core_tx_clr_cnt === 3), "clear pulse with DMA disabled does not reach the core");
    chk(o_rx_req === 1'b0 && (GATE_SKIP || core_rx_clr_cnt === 0), "RX channel untouched");
    chk(eng_err === 0, "no engine error");
`endif
`ifdef T_SYS_DMA_RESET_I2C
    tname = "tb_sys_dma_reset_i2c";
    init_dma(8'h0, 8'h0);
    apb_write(R_TXFC, 32'h45); wait_clks(200);
    chk(o_tx_req === 1'b1, "TX request pending before the reset");
    rst_n = 1'b0; wait_clks(3);
    chk(o_tx_req === 1'b0, "TX request cancelled by the I2C reset");
    rst_n = 1'b1; wait_clks(30);
    chk(o_tx_req === 1'b0, "no request after the reset (DMA bit cleared by the reset)");
    apb_read(R_TXFC, rd); chk(rd === 32'h0, "TX FIFO control reset");
    for (k = 0; k < 6; k = k + 1) begin
      apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0); apb_write(R_TXFC, 32'h45); wait_clks(200);
      if (o_tx_req !== 1'b1) chk(1'b0, "TX request pending before the in-flight reset");
      @(posedge dma_clk); tx_clr <= 1'b1; @(posedge dma_clk); tx_clr <= 1'b0;
      wait_clks(k);
      rst_n = 1'b0; wait_clks(3); rst_n = 1'b1; wait_clks(30);
      okc = (o_tx_req === 1'b0);
      apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0); apb_write(R_TXFC, 32'h45); wait_clks(300);
      chk(okc && o_tx_req === 1'b1, "reset during the handshake: no request after reset, a new request after reprogramming");
      apb_write(R_TXFC, 32'h00); wait_clks(30);
    end
    // liveness: a full DMA transfer after the resets
    dma_tx_setup(4, 8'h54, 8'h30);
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0); apb_write(R_TXFC, 32'h45); dma_tx_on = 1'b1;
    wait_clks(600);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn === 4 && rxlog[0] === 8'h54 && rxlog[1] === 8'h31 && rxlog[2] === 8'h32 && rxlog[3] === 8'h33, "DMA-fed burst 54 31 32 33 works after the resets");
    chk(eng_err === 0, "no engine error");
`endif
`ifdef T_SYS_DMA_RESET_DMA
    tname = "tb_sys_dma_reset_dma";
    init_dma(8'h0, 8'h0);
    apb_write(R_TXFC, 32'h45); wait_clks(200);
    chk(o_tx_req === 1'b1, "TX request pending before the DMA reset");
    dma_rst_n = 1'b0; #20;
    chk(o_tx_req === 1'b0, "TX request cancelled while the DMA reset is active");
    #50; dma_rst_n = 1'b1; wait_clks(30);
    chk(o_tx_req === 1'b1, "request returns after the DMA reset release (the core still asks)");
    for (k = 0; k < 6; k = k + 1) begin
      @(posedge dma_clk); tx_clr <= 1'b1; @(posedge dma_clk); tx_clr <= 1'b0;
      repeat (k) @(posedge dma_clk);
      dma_rst_n = 1'b0; #20; dma_rst_n = 1'b1; wait_clks(100);
      chk(o_tx_req === 1'b1, "DMA reset during the handshake: request present again (FIFO still below the watermark)");
    end
    dma_tx_setup(3, 8'h54, 8'h40);
    dma_tx_on = 1'b1;
    wait_clks(600);
    apb_write(R_BURST, 32'd3); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h41 && rxlog[2] === 8'h42, "DMA-fed burst 54 41 42 works after the DMA resets");
    chk(eng_err === 0, "no engine error");
`endif
`ifdef T_SYS_DMA_RANDOM
    tname = "tb_sys_dma_random";
    init_dma(8'h45, 8'h15);
    dma_gap_max = 25; dma_clr_w = 2;
    dma_tx_setup(16, 8'h54, 8'h20); dma_tx_on = 1'b1;
    wait_clks(800);
    apb_write(R_BURST, 32'd16); apb_write(R_CMD, 32'hD1);
    wait_done(800000); wait_clks(2000);
    chk(rxn === 16, "sixteen bytes sent");
    okc = 1'b1; for (i = 0; i < 16; i = i + 1) if (rxlog[i] !== dma_txd[i]) okc = 1'b0;
    chk(okc, "all sixteen bytes in order with random DMA gaps and 2-clock clear pulses");
    chk(tx_beats === 16 && (GATE_SKIP || core_tx_clr_cnt === 16), "one clear pulse per beat");
    apb_write(R_BURST, 32'd0);
    dma_tx_setup(1, 8'h55, 8'h00); wait_clks(800);
    apb_write(R_CMD, 32'h90); wait_done(100000);
    dma_rx_n = 12; dma_rx_i = 0; dma_rx_on = 1'b1;
    apb_write(R_BURST, 32'd12); apb_write(R_CMD, 32'h61);
    wait_done(800000); wait_clks(3000);
    okc = 1'b1; for (i = 0; i < 12; i = i + 1) if (dma_rxd[i] !== 8'hA0 + i) okc = 1'b0;
    chk(okc && rx_beats === 12, "twelve read bytes in order with random DMA gaps");
    chk(eng_err === 0, "no engine error");
`endif
`ifdef T_SYS_DUAL_DMA_MIX
    tname = "tb_sys_dual_dma_mix";
    init_dma(8'h45, 8'h15);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    dma_tx_setup(4, 8'h54, 8'hA0); dma_tx_on = 1'b1;
    wait_clks(600);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn === 4 && rxlog[0] === 8'h54 && rxlog[1] === 8'hA1 && rxlog[2] === 8'hA2 && rxlog[3] === 8'hA3, "dual-role master burst fed by DMA TX");
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b0, "own slave stayed silent during the master burst");
    dma_rx_n = 3; dma_rx_i = 0; dma_rx_on = 1'b1;
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "own slave acknowledges its address after the burst");
    tb_wbyte(8'h5A, ab); tb_wbyte(8'h5B, ab); tb_wbyte(8'h5C, ab); tb_stop;
    wait_clks(1500);
    chk(dma_rxd[0] === 8'h5A && dma_rxd[1] === 8'h5B && dma_rxd[2] === 8'h5C, "slave RX bytes 5A 5B 5C drained by DMA RX");
    chk(rx_beats === 3 && o_rx_req === 1'b0, "three RX beats, request low");
    chk(eng_err === 0, "no engine error");
`endif
`ifdef T_SYS_REG_RW
    // Every software-visible register through the wrapper: write/read-back, field widths, read-only behaviour, unmapped addresses.
    tname = "tb_sys_reg_rw";
    sl_en = 1'b0;
    do_reset;
    apb_read(R_STATUS, rd); chk(rd === 32'h0, "i2c_status reads 0 with the core idle");
    apb_read(R_SSTAT, rd); chk(rd === 32'h0, "i2c_slave_status reads 0");
    apb_write(R_PRE, 32'hFFFFA5C3); apb_read(R_PRE, rd); chk(rd === 32'h0000A5C3, "i2c_pre: 16 bits");
    apb_write(R_CTRL, 32'h2F); apb_read(R_CTRL, rd); chk(rd === 32'h2F, "i2c_ctrl read-back");
    apb_write(R_TLOW, 32'h5A5A); apb_read(R_TLOW, rd); chk(rd === 32'h5A5A, "i2c_tlow");
    apb_write(R_THIGH, 32'hA5A5); apb_read(R_THIGH, rd); chk(rd === 32'hA5A5, "i2c_thigh");
    apb_write(R_THDSTA, 32'h1234); apb_read(R_THDSTA, rd); chk(rd === 32'h1234, "i2c_thd_sta");
    apb_write(R_TSUSTA, 32'h2345); apb_read(R_TSUSTA, rd); chk(rd === 32'h2345, "i2c_tsu_sta");
    apb_write(R_THDDAT, 32'h3456); apb_read(R_THDDAT, rd); chk(rd === 32'h3456, "i2c_thd_dat");
    apb_write(R_TSUSTO, 32'h4567); apb_read(R_TSUSTO, rd); chk(rd === 32'h4567, "i2c_tsu_sto");
    apb_write(R_TBUF, 32'h5678); apb_read(R_TBUF, rd); chk(rd === 32'h5678, "i2c_tbuf");
    apb_write(R_TSP, 32'hFFFF); apb_read(R_TSP, rd); chk(rd === 32'h0000FFFF, "i2c_tsp: 16 bits");
    apb_write(R_SADDR, 32'hFFFF); apb_read(R_SADDR, rd); chk(rd === 32'h000003FF, "i2c_slave_addr: 10 bits");
    apb_write(R_SCTRL, 32'hFF); apb_read(R_SCTRL, rd); chk(rd === 32'h0000001F, "i2c_slave_ctrl: 5 bits");
    apb_write(R_TXFC, 32'hFF); apb_read(R_TXFC, rd); chk(rd === 32'h85, "i2c_tx_fifo_ctrl: watermark clamped to 8, flush reads 0");
    apb_write(R_RXFC, 32'hFF); apb_read(R_RXFC, rd); chk(rd === 32'h85, "i2c_rx_fifo_ctrl: watermark clamped to 8, flush reads 0");
    apb_write(R_BURST, 32'hFFFF); apb_read(R_BURST, rd); chk(rd === 32'h000000FF, "i2c_burst: 8-bit length, left and status read 0");
    apb_read(R_CLKS, rd); wait_clks(10); begin : clkr reg [31:0] r2; apb_read(R_CLKS, r2); chk(r2 > rd, "i2c_clks counts up"); end
    apb_read(16'h0058, rd); chk(rd === 32'h0, "unmapped address 0x58 reads 0");
    apb_read(16'h00FC, rd); chk(rd === 32'h0, "unmapped address 0xFC reads 0");
    apb_read(16'hFF00, rd); chk(rd === 32'h0000A5C3, "characterization: only PADDR[6:2] is decoded, so 0xFF00 aliases i2c_pre (the IP sits in its own APB window)");
    apb_write(16'h0058, 32'hFFFFFFFF); apb_read(R_PRE, rd); chk(rd === 32'h0000A5C3, "write to an unmapped address changes nothing");
    apb_write(R_PRE, 32'h0); apb_write(R_CTRL, 32'h0); apb_write(R_TXFC, 32'h0); apb_write(R_RXFC, 32'h0);
`endif
`ifdef T_SYS_TIMING
    // Programmable timing mode: SCL low and high periods follow i2c_tlow and i2c_thigh (register cycles minus one).
    tname = "tb_sys_timing";
    do_reset;
    apb_write(R_PRE, 32'd15);
    apb_write(R_TLOW, 32'd19); apb_write(R_THIGH, 32'd14); apb_write(R_THDSTA, 32'd9); apb_write(R_TSUSTA, 32'd9);
    apb_write(R_THDDAT, 32'd4); apb_write(R_TSUSTO, 32'd9); apb_write(R_TBUF, 32'd9); apb_write(R_TSP, 32'd1);
    apb_write(R_CTRL, 32'hE0);
    nlo = 0; nhi = 0; meas_en = 1'b1;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'hD1); wait_irq(100000); wait_clks(300); meas_en = 1'b0;
    chk(rxn === 1 && rxlog[0] === 8'h54 && stop_cnt === 1, "byte 54 sent and STOP seen in programmable timing mode");
    chk(nlo >= 8, "enough SCL clock pulses measured");
    t_lo1 = 0; t_hi1 = 0;
    for (i = 2; i < 8; i = i + 1) begin t_lo1 = t_lo1 + lo_w[i]; t_hi1 = t_hi1 + hi_w[i]; end
    t_lo1 = t_lo1 / 6; t_hi1 = t_hi1 / 6;
    $display("INFO tlow=19 thigh=14: measured low=%0d high=%0d clock cycles (average of six pulses)", t_lo1, t_hi1);
    chk(t_lo1 >= 18 && t_lo1 <= 23, "SCL low period is tlow + 1 = 20 cycles (+-3)");
    chk(t_hi1 >= 15 && t_hi1 <= 21, "SCL high period is thigh + 1 = 15 cycles plus the input synchronizer and filter latency (at most 2 + tsp + 1 + 1 cycles)");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_TLOW, 32'd39); apb_write(R_THIGH, 32'd29);
    nlo = 0; nhi = 0; meas_en = 1'b1;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'hD1); wait_irq(100000); wait_clks(300); meas_en = 1'b0;
    t_lo2 = 0; t_hi2 = 0;
    for (i = 2; i < 8; i = i + 1) begin t_lo2 = t_lo2 + lo_w[i]; t_hi2 = t_hi2 + hi_w[i]; end
    t_lo2 = t_lo2 / 6; t_hi2 = t_hi2 / 6;
    $display("INFO tlow=39 thigh=29: measured low=%0d high=%0d clock cycles", t_lo2, t_hi2);
    chk(t_lo2 - t_lo1 >= 18 && t_lo2 - t_lo1 <= 22, "raising tlow by 20 lengthens SCL low by 20 cycles (+-2)");
    chk(t_hi2 - t_hi1 >= 13 && t_hi2 - t_hi1 <= 17, "raising thigh by 15 lengthens SCL high by 15 cycles (+-2)");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_TLOW, 32'd19); apb_write(R_THIGH, 32'd14); apb_write(R_TSP, 32'd9);
    nlo = 0; nhi = 0; meas_en = 1'b1;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'hD1); wait_irq(100000); wait_clks(300); meas_en = 1'b0;
    t_lo3 = 0; t_hi3 = 0;
    for (i = 2; i < 8; i = i + 1) begin t_lo3 = t_lo3 + lo_w[i]; t_hi3 = t_hi3 + hi_w[i]; end
    t_lo3 = t_lo3 / 6; t_hi3 = t_hi3 / 6;
    $display("INFO tlow=19 thigh=14 tsp=9: measured low=%0d high=%0d clock cycles", t_lo3, t_hi3);
    chk(t_hi3 - t_hi1 >= 6 && t_hi3 - t_hi1 <= 10, "raising tsp by 8 lengthens the SCL high period by 8 cycles (the filter delay is inside the loop; characterization)");
    chk(t_lo3 - t_lo1 >= -2 && t_lo3 - t_lo1 <= 2, "tsp does not change the SCL low period");
`endif
`ifdef T_SYS_SPIKE_FILTER
    // Input spike filter: a pulse shorter than tsp + 1 cycles is ignored (programmable mode); a long pulse is a START.
    tname = "tb_sys_spike_filter";
    sl_en = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15); apb_write(R_TSP, 32'd19); apb_write(R_CTRL, 32'hA0);
    wait_clks(50);
    tbm_sda_low = 1'b1; #100; tbm_sda_low = 1'b0; wait_clks(30);
    read_status(rd); chk(rd[6] === 1'b0, "timing mode: 100 ns glitch on SDA (tsp+1 = 200 ns) ignored, bus not busy");
    tbm_sda_low = 1'b1; #600; wait_clks(5);
    read_status(rd); chk(rd[6] === 1'b1, "timing mode: 600 ns low on SDA with SCL high is a START (busy)");
    tbm_sda_low = 1'b0; wait_clks(40);
    read_status(rd); chk(rd[6] === 1'b0, "SDA rising with SCL high is a STOP (not busy)");
    chk(rd[5] === 1'b0, "another master's START and STOP while the DUT is idle do not set the arbitration-lost flag (OpenCores revision 1.11)");
    tbm_sda_low = 1'b1; #600; wait_clks(5);
    read_status(rd); chk(rd[6] === 1'b1, "timing mode: START again");
    tbm_sda_low = 1'b0; #150; tbm_scl_low = 1'b1; #100; tbm_scl_low = 1'b0; wait_clks(60);
    read_status(rd); chk(rd[6] === 1'b0, "timing mode: 100 ns glitch on SCL (overlapping the filtered SDA rise) ignored, so the SDA rise is a STOP");
    apb_write(R_CTRL, 32'h80); wait_clks(30);
    tbm_sda_low = 1'b1; #20; tbm_sda_low = 1'b0; wait_clks(30);
    read_status(rd); chk(rd[6] === 1'b0, "legacy mode: 20 ns glitch on SDA ignored by the majority filter");
    tbm_sda_low = 1'b1; #1500; wait_clks(5);
    read_status(rd); chk(rd[6] === 1'b1, "legacy mode: 1.5 us low on SDA is a START (busy)");
    tbm_sda_low = 1'b0; wait_clks(60);
    read_status(rd); chk(rd[6] === 1'b0, "legacy mode: STOP releases the busy flag");
`endif
`ifdef T_SYS_SCL_STRETCH_MASTER
    // A slave stretches SCL while the DUT master transmits: the master waits and the byte arrives intact.
    tname = "tb_sys_scl_stretch_master";
    init_core(0, 0);
    nlo = 0; nhi = 0; meas_en = 1'b1;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90);
    wait (start_cnt == 1);
    @(negedge scl_line); @(negedge scl_line); @(negedge scl_line); @(negedge scl_line);
    tbm_scl_low = 1'b1; #5000;
    chk(scl_line === 1'b0 && rxn === 0, "SCL held low by the slave, the byte is not complete");
    #15000; n2 = nhi; tbm_scl_low = 1'b0;
    wait_done(100000); wait_clks(100); meas_en = 1'b0;
    $display("INFO nominal SCL high %0d cycles, first high pulse after the stretch %0d cycles", hi_w[1], hi_w[n2]);
    chk(hi_w[n2] >= hi_w[1] - 3, "the first SCL high pulse after the clock stretch is not shorter than the nominal one (OpenCores revision 1.12)");
    chk(rxn === 1 && rxlog[0] === 8'h54, "byte 54 received intact after the stretch");
    read_status(rd); chk(rd[7] === 1'b0, "byte acknowledged");
    apb_write(R_CMD, 32'h41); wait_clks(2000);
    chk(stop_cnt === 1, "STOP sent after the stretched transfer");
`endif
`ifdef T_SYS_REPEATED_START
    tname = "tb_sys_repeated_start";
    init_core(0, 0);
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_TX, 32'h00); apb_write(R_CMD, 32'h10); wait_done(100000);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    chk(start_cnt === 2 && stop_cnt === 0, "second START without a STOP in between is a repeated START");
    apb_write(R_CMD, 32'h69); wait_done(100000); wait_clks(300);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0, "read byte A0 after the repeated START");
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h00 && rxlog[2] === 8'h55, "bytes 54 00 55 on the bus");
    chk(macklog[0] === 1'b0, "last read byte not acknowledged");
    chk(stop_cnt === 1, "one STOP at the end");
`endif
`ifdef T_SYS_ADDR_NACK
    tname = "tb_sys_addr_nack";
    sl_addr = 7'h11;
    init_core(0, 0);
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_irq(100000);
    read_status(rd); chk(rd[7] === 1'b1 && rd[3] === 1'b1 && rd[4] === 1'b0, "address not acknowledged: rxack = 1, address NACK flag set");
    apb_write(R_CMD, 32'h41); wait_clks(3000);
    chk(stop_cnt === 1, "STOP sent");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    read_status(rd); chk(rd[4:3] === 2'b00, "NACK flags cleared by the interrupt acknowledge");
    sl_addr = 7'h2A; sl_nack_idx = 1; sl_nack_txn = -1;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_irq(100000);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_TX, 32'h11); apb_write(R_CMD, 32'h51); wait_irq(100000);
    read_status(rd); chk(rd[7] === 1'b1 && rd[4] === 1'b1 && rd[3] === 1'b0, "data byte not acknowledged: data NACK flag set, address NACK flag clear");
`endif
`ifdef T_SYS_SLAVE_STRETCH
    // The slave stretches SCL (i2c_slave_ctrl bit 1) while it has no TX byte: first during the address acknowledge,
    // then between two bytes. The testbench master is stretch-aware (it waits until SCL is really high).
    tname = "tb_sys_slave_stretch";
    sl_en = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'h80);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h03);
    wait_clks(50);
    tb_start;
    fork
      tb_wbyte_s(8'h67, ab);
      begin
        wait (scl_oe === 1'b1); wait_clks(300);
        apb_read(R_SSTAT, rd); chk(rd[0] === 1'b1 && rd[2] === 1'b1 && rd[3] === 1'b1, "stretch active, direction = read and slave active while no TX byte is available");
        chk(scl_oe === 1'b1 && o_scl === 1'b0 && scl_line === 1'b0, "slave holds SCL low through the pad although the master released it");
        apb_write(R_TX, 32'hC3);
      end
    join
    chk(ab === 1'b0, "read address acknowledged once the stretch ended");
    apb_read(R_SSTAT, rd); chk(rd[0] === 1'b0, "stretch released after the TX byte was written");
    tb_rbyte_s(1'b0, bd); chk(bd === 8'hC3, "first byte C3");
    fork
      tb_rbyte_s(1'b1, bd);
      begin
        wait (scl_oe === 1'b1); wait_clks(300);
        apb_read(R_SSTAT, rd); chk(rd[0] === 1'b1, "stretch active between two bytes while the TX byte is missing");
        apb_write(R_TX, 32'hC4);
      end
    join
    chk(bd === 8'hC4, "second byte C4 after the stretch");
    tb_stop;
    wait_clks(100);
    apb_read(R_SSTAT, rd); chk(rd[6] === 1'b1 && rd[4] === 1'b1 && rd[5] === 1'b1 && rd[3] === 1'b0, "tx_done, master_nack and stop_det events set, slave no longer active");
`endif
`ifdef T_SYS_GENERAL_CALL
    tname = "tb_sys_general_call";
    sl_en = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'h80);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h01);
    wait_clks(50);
    tb_start; tb_wbyte(8'h00, ab); chk(ab === 1'b1, "general call address not acknowledged while GC is disabled"); tb_stop;
    wait_clks(100);
    apb_write(R_SCTRL, 32'h05); wait_clks(20);
    tb_start; tb_wbyte(8'h00, ab); chk(ab === 1'b0, "general call address acknowledged when GC is enabled");
    tb_wbyte(8'h06, ab); chk(ab === 1'b0, "general call data byte acknowledged"); tb_stop;
    wait_clks(100);
    apb_read(R_SSTAT, rd); chk(rd[8] === 1'b1, "general-call match event set");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h06, "general call byte 06 received");
`endif
`ifdef T_SYS_SLAVE_10BIT
    // 10-bit address 0x2B3: header 11110 A9 A8 R/W = F4 (write) / F5 (read), then A7..A0 = B3.
    tname = "tb_sys_slave_10bit";
    sl_en = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'h80);
    apb_write(R_SADDR, 32'h2B3); apb_write(R_SCTRL, 32'h09);
    wait_clks(50);
    tb_start; tb_wbyte(8'hF4, ab); chk(ab === 1'b0, "10-bit header (write) acknowledged");
    tb_wbyte(8'hB3, ab); chk(ab === 1'b0, "10-bit address low byte acknowledged");
    tb_wbyte(8'h77, ab); chk(ab === 1'b0, "data byte acknowledged"); tb_stop;
    wait_clks(100);
    apb_read(R_SSTAT, rd); chk(rd[9] === 1'b1, "10-bit address match event set");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h77, "byte 77 received through the 10-bit address");
    apb_write(R_SSTAT, 32'h3FF);
    tb_start; tb_wbyte(8'hF4, ab); tb_wbyte(8'hB4, ab); chk(ab === 1'b1, "wrong 10-bit low byte not acknowledged"); tb_stop;
    wait_clks(100);
    tb_start; tb_wbyte(8'hF5, ab); chk(ab === 1'b1, "10-bit read header without a preceding write header is not acknowledged"); tb_stop;
    wait_clks(100);
    apb_write(R_SSTAT, 32'h3FF);
    apb_write(R_TX, 32'hD2);
    tb_start; tb_wbyte(8'hF4, ab); tb_wbyte(8'hB3, ab);
    tb_start; tb_wbyte(8'hF5, ab); chk(ab === 1'b0, "10-bit read header after the repeated START acknowledged");
    tb_rbyte(1'b1, bd); tb_stop;
    chk(bd === 8'hD2, "slave transmitted D2 after the 10-bit read header");
`endif
`ifdef T_SYS_FIFO_FLAGS
    tname = "tb_sys_fifo_flags";
    init_core(1, 1);
    for (k = 0; k < 8; k = k + 1) apb_write(R_TX, 32'h10 + k);
    read_fstat(rd); chk(rd[3:0] === 4'd8 && rd[5] === 1'b1 && rd[4] === 1'b0 && rd[6] === 1'b0 && rd[7] === 1'b0, "TX FIFO full: count 8, full flag, no empty, no watermark, no overflow");
    apb_write(R_TX, 32'h99);
    read_fstat(rd); chk(rd[7] === 1'b1 && rd[3:0] === 4'd8, "ninth write dropped and flagged as overflow");
    apb_write(R_TXFC, 32'h3); wait_clks(5);
    read_fstat(rd); chk(rd[3:0] === 4'd0 && rd[4] === 1'b1 && rd[6] === 1'b1 && rd[7] === 1'b0, "flush: empty, watermark flag, overflow cleared");
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_CMD, 32'h21); wait_done(100000);
    apb_write(R_CMD, 32'h69); wait_done(100000); wait_clks(100);
    read_fstat(rd); chk(rd[11:8] === 4'd2 && rd[12] === 1'b0, "two bytes in the RX FIFO");
    apb_write(R_RXFC, 32'h83); wait_clks(5);
    read_fstat(rd); chk(rd[11:8] === 4'd0 && rd[12] === 1'b1, "RX flush empties the RX FIFO");
    apb_write(R_RXFC, 32'h81);
    apb_write(R_CMD, 32'h01);
`endif
`ifdef T_SYS_DUAL_ARB_LOSS_ADDR
    // Arbitration loss in the ADDRESS byte (dual-role, own slave address 0x33). The DUT sends 0x54 = 0101 0100.
    // Case 1: another master holds SDA low from the first bit: the DUT agrees on bit 7 (0) and loses on bit 6 (it sends 1).
    // Case 2: another master sends 0x50 = 0101 0000 in step with the DUT clock: the DUT loses on bit 2 (sends 1, bus 0).
    // Expected: arbitration-lost flag and interrupt, SCL and SDA released, no further clock pulse, the address byte never
    // completes, the own slave works after the other master's STOP, and the next START command clears the flag.
    tname = "tb_sys_dual_arb_loss_addr";
    init_core(0, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    // ---- case 1
    k = rxn; irq0 = irq_cnt; n2 = 0; rd = 32'h0; nfall = 0; s0 = start_cnt;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90);
    wait (start_cnt == s0 + 1);
    @(negedge scl_line);
    tbm_sda_low = 1'b1;
    while (!rd[5] && n2 < 2000) begin apb_read(R_STATUS, rd); n2 = n2 + 1; end
    n_f = nfall;
    chk(rd[5] === 1'b1, "case 1: arbitration lost flag set (SDA held low while the DUT sent a 1 in the address)");
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "case 1: SCL and SDA released after the loss");
    chk(n_f === 2, "case 1: the DUT stopped clocking after the second address bit (two SCL falling edges)");
    tbm_scl_low = 1'b1; wait_clks(30);
    chk(irq_cnt - irq0 >= 1, "case 1: interrupt raised by the arbitration loss");
    chk(rxn === k, "case 1: the address byte never completed");
    tb_stop; wait_clks(100);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "case 1: own slave acknowledges its address after the other master's STOP");
    tb_wbyte(8'h5A, ab); tb_stop; wait_clks(100);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "case 1: slave received byte 5A");
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_irq(100000);
    read_status(rd); chk(rd[5] === 1'b0 && rd[7] === 1'b0, "case 1: the new START command clears the arbitration flag, address acknowledged");
    chk(rxn - k === 1 && rxlog[k] === 8'h54, "case 1: address 54 completed on the bus");
    apb_write(R_CMD, 32'h41); wait_clks(3000);
    // ---- case 2
    apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn; irq0 = irq_cnt; n2 = 0; rd = 32'h0; nfall = 0; s0 = start_cnt; oth = 8'h50;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90);
    wait (start_cnt == s0 + 1);
    fork
      begin for (bi = 7; bi >= 0; bi = bi - 1) begin @(negedge scl_line); tbm_sda_low = ~oth[bi]; end end
      begin while (!rd[5] && n2 < 2000) begin apb_read(R_STATUS, rd); n2 = n2 + 1; end end
    join_any
    disable fork;
    n_f = nfall;
    chk(rd[5] === 1'b1, "case 2: arbitration lost flag set (other master sends 50, the DUT sends 54)");
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "case 2: SCL and SDA released after the loss");
    chk(n_f === 6, "case 2: the DUT stopped clocking after the sixth address bit (six SCL falling edges)");
    tbm_scl_low = 1'b1; wait_clks(30);
    chk(irq_cnt - irq0 >= 1, "case 2: interrupt raised by the arbitration loss");
    chk(rxn === k, "case 2: the address byte never completed");
    tb_stop; wait_clks(100);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_irq(100000);
    read_status(rd); chk(rd[5] === 1'b0 && rd[7] === 1'b0, "case 2: the next START command clears the flag and the address is acknowledged");
    chk(rxn - k === 1 && rxlog[k] === 8'h54, "case 2: address 54 completed on the bus");
    apb_write(R_CMD, 32'h41); wait_clks(3000);
    chk(stop_cnt >= 3, "STOP sent at the end");
`endif
`ifdef T_SYS_COMBO_LIFE
    // One long sequence that combines most features: programmable timing + spike filter + interrupts with a software ISR
    // + DMA TX/RX + master burst + external slave stretching + dual-role slave (7-bit, general call, 10-bit, stretch,
    // slave TX from the DMA-fed FIFO) + arbitration loss in a DMA-fed burst + NACK abort + repeated START read burst.
    tname = "tb_sys_combo_life";
    do_reset; dma_never = 1'b0;
    apb_write(R_PRE, 32'd15);
    apb_write(R_TLOW, 32'd19); apb_write(R_THIGH, 32'd14); apb_write(R_THDSTA, 32'd9); apb_write(R_TSUSTA, 32'd9);
    apb_write(R_THDDAT, 32'd4); apb_write(R_TSUSTO, 32'd9); apb_write(R_TBUF, 32'd9); apb_write(R_TSP, 32'd3);
    apb_write(R_CTRL, 32'hE0);
    apb_write(R_TXFC, 32'h45); apb_write(R_RXFC, 32'h15);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11);
    wait_clks(50);
    // ---- A: DMA-fed 10-byte burst in programmable timing mode, ISR acknowledging interrupts (IACK-only CMD writes), slave stretches
    dma_tx_setup(10, 8'h54, 8'h10); dma_tx_on = 1'b1; isr_en = 1'b1; isr_cnt = 0;
    wait_clks(600);
    k = rxn; s0 = start_cnt; c0 = stop_cnt;
    fork
      begin apb_write(R_BURST, 32'd10); apb_write(R_CMD, 32'hD1); wait_done(1500000); end
      begin wait (rxn == k + 3); @(negedge scl_line); @(negedge scl_line); @(negedge scl_line); tbm_scl_low = 1'b1; #5000; tbm_scl_low = 1'b0; end
      begin
        // the DMA stops feeding the TX FIFO after two bytes were sent: the FIFO holds only part of the ten bytes, so the burst must wait
        wait (rxn == k + 2); dma_tx_on = 1'b0; wait_clks(40000);
        chk(rxn - k < 10 && stop_cnt === c0 && scl_line === 1'b0, "A: burst stalls with SCL low and no STOP while the DMA is stopped and the TX FIFO is empty");
        read_burst(rd); chk(rd[16] === 1'b1 && rd[15:8] === 10 - (rxn - k), "A: burst status: running, bytes left = burst length - bytes sent");
        read_fstat(rd); chk(rd[4] === 1'b1, "A: TX FIFO empty while the burst waits");
        dma_tx_on = 1'b1;
      end
    join
    wait_clks(1500); isr_en = 1'b0;
    okc = (rxn - k === 10); for (i = 0; i < 10; i = i + 1) if (rxlog[k + i] !== dma_txd[i]) okc = 1'b0;
    chk(okc, "A: ten DMA-fed bytes in order despite a 5 us slave stretch and ISR acknowledges during the burst");
    chk(start_cnt - s0 === 1 && stop_cnt - c0 === 1, "A: one START and one STOP");
    chk(tx_beats === 10 && (GATE_SKIP || core_tx_clr_cnt === 10), "A: ten DMA beats, ten core clears");
    chk(isr_cnt >= 1, "A: the ISR acknowledged at least one interrupt while the burst ran");
    read_burst(rd); chk(rd[17:16] === 2'b00 && rd[15:8] === 8'd0, "A: burst finished, no abort");
    read_status(rd); chk(rd[0] === 1'b0 && rd[5] === 1'b0, "A: no interrupt left pending, no arbitration flag");
    // ---- B: slave receive through DMA RX, then general call
    apb_write(R_SSTAT, 32'h3FF);
    dma_rx_n = 5; dma_rx_i = 0; rx_beats = 0; dma_rx_on = 1'b1;
    tb_start; tb_wbyte_s(8'h66, ab); chk(ab === 1'b0, "B: own slave acknowledges its write address");
    tb_wbyte_s(8'h11, ab); tb_wbyte_s(8'h22, ab); tb_wbyte_s(8'h33, ab); tb_wbyte_s(8'h44, ab); tb_stop;
    wait_clks(1500);
    chk(dma_rxd[0] === 8'h11 && dma_rxd[1] === 8'h22 && dma_rxd[2] === 8'h33 && dma_rxd[3] === 8'h44 && rx_beats === 4, "B: four slave bytes moved by DMA RX in order");
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b1 && rd[5] === 1'b1, "B: address match and STOP events");
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01);
    apb_write(R_SCTRL, 32'h15); wait_clks(20);
    tb_start; tb_wbyte_s(8'h00, ab); chk(ab === 1'b0, "B: general call acknowledged");
    tb_wbyte_s(8'h06, ab); tb_stop; wait_clks(1500);
    chk(dma_rxd[4] === 8'h06 && rx_beats === 5, "B: general call byte drained by DMA RX");
    apb_read(R_SSTAT, rd); chk(rd[8] === 1'b1, "B: general-call match event");
    // ---- C: slave transmit from the DMA-fed TX FIFO with stretching enabled
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01);
    apb_write(R_SCTRL, 32'h17);
    dma_tx_setup(4, 8'hC0, 8'hC0); tx_beats = 0; core_tx_clr_cnt = 0;
    wait_clks(600);
    tb_start; tb_wbyte_s(8'h67, ab); chk(ab === 1'b0, "C: own slave acknowledges its read address");
    tb_rbyte_s(1'b0, bd); bb6[0] = bd; tb_rbyte_s(1'b0, bd); bb6[1] = bd; tb_rbyte_s(1'b0, bd); bb6[2] = bd; tb_rbyte_s(1'b1, bd); bb6[3] = bd;
    tb_stop; wait_clks(500);
    chk(bb6[0] === 8'hC0 && bb6[1] === 8'hC1 && bb6[2] === 8'hC2 && bb6[3] === 8'hC3, "C: slave sent C0 C1 C2 C3 from the DMA-fed FIFO");
    read_fstat(rd); chk(rd[4] === 1'b1 && tx_beats === 4 && (GATE_SKIP || core_tx_clr_cnt === 4), "C: TX FIFO consumed, four beats");
    apb_read(R_SSTAT, rd); chk(rd[6] === 1'b1 && rd[4] === 1'b1, "C: tx_done and master_nack events");
    // ---- D: 10-bit slave address: write to DMA RX, read from DMA TX
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01);
    apb_write(R_SADDR, 32'h2B3); apb_write(R_SCTRL, 32'h19); wait_clks(20);
    dma_rx_n = 7;
    tb_start; tb_wbyte_s(8'hF4, ab); chk(ab === 1'b0, "D: 10-bit header acknowledged");
    tb_wbyte_s(8'hB3, ab); chk(ab === 1'b0, "D: 10-bit low address byte acknowledged");
    tb_wbyte_s(8'h77, ab); tb_wbyte_s(8'h78, ab); tb_stop; wait_clks(1500);
    chk(dma_rxd[5] === 8'h77 && dma_rxd[6] === 8'h78 && rx_beats === 7, "D: bytes 77 78 received through the 10-bit address and drained by DMA");
    apb_read(R_SSTAT, rd); chk(rd[9] === 1'b1, "D: 10-bit match event");
    dma_tx_setup(2, 8'hD0, 8'hD0); wait_clks(600);
    tb_start; tb_wbyte_s(8'hF4, ab); tb_wbyte_s(8'hB3, ab);
    tb_start; tb_wbyte_s(8'hF5, ab); chk(ab === 1'b0, "D: 10-bit read header acknowledged after the repeated START");
    tb_rbyte_s(1'b0, bd); bb6[0] = bd; tb_rbyte_s(1'b1, bd); bb6[1] = bd; tb_stop; wait_clks(300);
    chk(bb6[0] === 8'hD0 && bb6[1] === 8'hD1, "D: slave sent D0 D1 from the DMA-fed FIFO");
    // ---- E: arbitration loss in a DMA-fed burst, software recovery
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(20);
    dma_tx_setup(6, 8'h54, 8'hF0); for (i = 1; i < 6; i = i + 1) dma_txd[i] = 8'hFF;
    wait_clks(600);
    k = rxn;
    apb_write(R_BURST, 32'd6); apb_write(R_CMD, 32'hD1);
    wait (rxn == k + 1);
    @(negedge scl_line);
    tbm_sda_low = 1'b1;
    n2 = 0; rd = 32'h0;
    while (!rd[5] && n2 < 2000) begin apb_read(R_STATUS, rd); n2 = n2 + 1; end
    chk(rd[5] === 1'b1, "E: arbitration lost in the DMA-fed burst");
    dma_tx_on = 1'b0;
    tbm_scl_low = 1'b1; tb_stop; wait_clks(100);
    read_burst(rd); chk(rd[16] === 1'b0, "E: burst run bit cleared");
    apb_write(R_CMD, 32'h01); apb_write(R_TXFC, 32'h47); wait_clks(50);
    read_fstat(rd); chk(rd[4] === 1'b1, "E: TX FIFO flushed by software (DMA stopped first)");
    apb_write(R_TXFC, 32'h45);
    dma_rx_n = 8;
    tb_start; tb_wbyte_s(8'h66, ab); chk(ab === 1'b0, "E: own slave acknowledges its address after the loss");
    tb_wbyte_s(8'h5A, ab); tb_stop; wait_clks(1500);
    chk(dma_rxd[7] === 8'h5A, "E: slave byte 5A drained by DMA RX after the loss");
    // ---- F: NACK abort of a DMA-fed burst, software recovery
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01);
    sl_nack_idx = 2; sl_nack_txn = -1;
    dma_tx_setup(6, 8'h54, 8'h20); dma_tx_on = 1'b1; wait_clks(600);
    k = rxn; c0 = stop_cnt;
    apb_write(R_BURST, 32'd6); apb_write(R_CMD, 32'hD1); wait_done(1500000); wait_clks(1000);
    dma_tx_on = 1'b0;
    chk(rxn - k === 3 && rxlog[k] === 8'h54 && rxlog[k+1] === 8'h21 && rxlog[k+2] === 8'h22, "F: address and two data bytes sent, the third data byte refused");
    chk(stop_cnt - c0 === 1, "F: requested STOP sent after the abort");
    read_status(rd); chk(rd[4] === 1'b1 && rd[3] === 1'b0, "F: data NACK flag set");
    read_burst(rd); chk(rd[17] === 1'b1 && rd[16] === 1'b0, "F: burst abort bit set, run bit clear");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    read_status(rd); chk(rd[4:3] === 2'b00, "F: NACK flags cleared by the interrupt acknowledge");
    read_burst(rd); chk(rd[17] === 1'b0, "F: abort bit cleared by the acknowledge");
    apb_write(R_TXFC, 32'h47); wait_clks(20);
    read_fstat(rd); chk(rd[4] === 1'b1, "F: FIFO bytes pushed by the DMA after the abort removed by the software flush");
    apb_write(R_TXFC, 32'h45);
    sl_nack_idx = -1;
    // ---- G: repeated START, then a DMA RX read burst
    apb_write(R_BURST, 32'd0);
    dma_txd[0] = 8'h54; dma_txd[1] = 8'h00; dma_txd[2] = 8'h55; dma_tx_n = 3; dma_tx_i = 0; dma_tx_on = 1'b1; wait_clks(600);
    k = rxn; s0 = start_cnt; c0 = stop_cnt;
    apb_write(R_CMD, 32'h90); wait_done(300000);
    apb_write(R_CMD, 32'h10); wait_done(300000);
    apb_write(R_CMD, 32'h90); wait_done(300000);
    dma_tx_on = 1'b0;
    n2 = dma_rx_i; dma_rx_n = n2 + 6; dma_rx_on = 1'b1;
    apb_write(R_BURST, 32'd6); apb_write(R_CMD, 32'h61); wait_done(1500000); wait_clks(1500);
    chk(rxn - k === 3 && rxlog[k] === 8'h54 && rxlog[k+1] === 8'h00 && rxlog[k+2] === 8'h55, "G: write phase 54 00 then the read address 55 after a repeated START");
    chk(start_cnt - s0 === 2 && stop_cnt - c0 === 1, "G: a repeated START and a single STOP");
    okc = 1'b1; for (i = 0; i < 6; i = i + 1) if (dma_rxd[n2 + i] !== 8'hA0 + i) okc = 1'b0;
    chk(okc, "G: six read bytes A0..A5 moved by DMA RX in order");
    apb_write(R_CMD, 32'h01); wait_clks(20);
    read_status(rd); chk(rd[6] === 1'b0, "G: bus idle at the end");
    chk(eng_err === 0, "no DMA engine error in the whole sequence");
`endif
`ifdef T_SYS_COMBO_IRQ
    // Every interrupt source of the IP, with the status bits that go with it, the mask and the acknowledge.
    tname = "tb_sys_combo_irq";
    do_reset;
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0);
    // 1: TX watermark rises when the TX FIFO is enabled (count 0 <= watermark 0)
    apb_write(R_TXFC, 32'h01); wait_clks(10);
    chk(o_int === 1'b1, "1: TX watermark raises o_i2c_int when the empty TX FIFO is enabled");
    read_status(rd); chk(rd[0] === 1'b1, "1: interrupt flag in i2c_status");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    chk(o_int === 1'b0, "1: acknowledge releases o_i2c_int");
    // 2: rejected command on an empty TX FIFO
    apb_write(R_CMD, 32'h90); wait_clks(20);
    read_status(rd); chk(rd[2] === 1'b1 && o_int === 1'b1 && start_cnt === 0, "2: command with an empty TX FIFO rejected: cmd_err, interrupt, no START");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    read_status(rd); chk(rd[2] === 1'b0 && o_int === 1'b0, "2: cmd_err and the interrupt cleared by the acknowledge");
    // 3: TX FIFO overflow flag
    for (k = 0; k < 9; k = k + 1) apb_write(R_TX, 32'h10 + k);
    read_fstat(rd); chk(rd[7] === 1'b1 && rd[3:0] === 4'd8 && rd[5] === 1'b1, "3: ninth write dropped, tx_ovf and full flag set");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    read_fstat(rd); chk(rd[7] === 1'b0, "3: tx_ovf cleared by the acknowledge");
    apb_write(R_TXFC, 32'h03); apb_write(R_TXFC, 32'h01); wait_clks(5);
    apb_write(R_CMD, 32'h01); wait_clks(5);
    // 4: command completion
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h91); wait_done(100000); wait_clks(5);
    chk(o_int === 1'b1, "4: command completion raises the interrupt");
    read_status(rd); chk(rd[7] === 1'b0, "4: address acknowledged");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    // 5: RX watermark (count >= 1)
    apb_write(R_RXFC, 32'h11); wait_clks(5);
    chk(o_int === 1'b0, "5: RX FIFO enabled and empty: no interrupt");
    apb_write(R_CMD, 32'h21); wait_done(100000); wait_clks(5);
    chk(o_int === 1'b1, "5: received byte raises the interrupt");
    read_fstat(rd); chk(rd[11:8] === 4'd1 && rd[14] === 1'b1, "5: RX count 1 and RX watermark flag");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0, "5: byte A0");
    read_fstat(rd); chk(rd[14] === 1'b0, "5: RX watermark flag falls after the read");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    // 6: RX overflow
    apb_write(R_RXFC, 32'h81); wait_clks(5);
    for (k = 0; k < 8; k = k + 1) begin apb_write(R_CMD, 32'h21); wait_done(100000); end
    read_fstat(rd); chk(rd[11:8] === 4'd8 && rd[13] === 1'b1 && rd[12] === 1'b0 && rd[15] === 1'b0, "6: RX FIFO full with 8 bytes (full flag), no overflow yet");
    apb_write(R_CMD, 32'h29); wait_done(100000); wait_clks(5);
    read_fstat(rd); chk(rd[15] === 1'b1 && rd[11:8] === 4'd8, "6: ninth byte dropped, rx_ovf set");
    chk(o_int === 1'b1, "6: interrupt raised");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    read_fstat(rd); chk(rd[15] === 1'b0, "6: rx_ovf cleared by the acknowledge");
    apb_write(R_RXFC, 32'h83); apb_write(R_RXFC, 32'h81);
    apb_write(R_CMD, 32'h41); wait_done(100000); wait_clks(2000);
    apb_write(R_CMD, 32'h01); wait_clks(5);
    // 7: interrupt enable masks the pin, the flag stays
    apb_write(R_CTRL, 32'h80);
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'hD1); wait_done(100000); wait_clks(2000);
    read_status(rd); chk(rd[0] === 1'b1 && o_int === 1'b0, "7: IEN = 0: flag set, pin low");
    apb_write(R_CTRL, 32'hC0); wait_clks(5);
    chk(o_int === 1'b1, "7: pin rises when IEN is set");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    chk(o_int === 1'b0, "7: acknowledge");
    // 8: slave events with the RX FIFO disabled: the slave stretches at the ACK of every byte until the byte is read and rx_valid cleared
    apb_write(R_TXFC, 32'h00); apb_write(R_RXFC, 32'h00);
    apb_write(R_SSTAT, 32'h3FF);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h13); wait_clks(20);
    tb_start; tb_wbyte_s(8'h66, ab); chk(ab === 1'b0, "8: own slave acknowledges its address");
    fork
      tb_wbyte_s(8'h5A, ab);
      begin
        wait (scl_oe === 1'b1); wait_clks(50);
        apb_read(R_SSTAT, rd); chk(rd[0] === 1'b1 && rd[7] === 1'b1, "8: slave stretches SCL while the received byte is unread");
        chk(o_int === 1'b1, "8: slave receive event raised the interrupt");
        apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "8: byte 5A read");
        apb_write(R_SSTAT, 32'h80);
      end
    join
    fork
      tb_wbyte_s(8'h5B, ab);
      begin
        wait (scl_oe === 1'b1); wait_clks(50);
        apb_read(R_RX, rd); chk(rd[7:0] === 8'h5B, "8: second byte 5B read");
        apb_write(R_SSTAT, 32'h80);
      end
    join
    tb_stop; wait_clks(100);
    apb_read(R_SSTAT, rd); chk(rd[5] === 1'b1, "8: STOP detected event");
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01); wait_clks(5);
    // 9: slave transmit done and master NACK events
    apb_write(R_TX, 32'hC3); wait_clks(20);
    tb_start; tb_wbyte_s(8'h67, ab); tb_rbyte_s(1'b1, bd); tb_stop; wait_clks(100);
    chk(bd === 8'hC3, "9: slave sent C3");
    apb_read(R_SSTAT, rd); chk(rd[6] === 1'b1 && rd[4] === 1'b1, "9: tx_done and master_nack events");
    chk(o_int === 1'b1, "9: slave transmit event raised the interrupt");
    apb_write(R_CMD, 32'h01); wait_clks(5);
    chk(o_int === 1'b0, "9: final acknowledge");
`endif
`ifdef T_SYS_COMBO_UFM_SWITCH
    // UFm push-pull transfer with programmable timing, then open-drain I2C with FIFO, burst and DMA, then UFm again.
    tname = "tb_sys_combo_ufm_switch";
    sl_en = 1'b0; od_check = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15);
    apb_write(R_TLOW, 32'd5); apb_write(R_THIGH, 32'd5); apb_write(R_THDSTA, 32'd5); apb_write(R_TSUSTA, 32'd5);
    apb_write(R_THDDAT, 32'd3); apb_write(R_TSUSTO, 32'd5); apb_write(R_TBUF, 32'd5);
    apb_write(R_CTRL, 32'h50); apb_write(R_CTRL, 32'hD0);
    ufm_send(8'hA5, 8'hD1, sh9, nb9);
    chk(nb9 >= 9 && sh9[8:1] === 8'hA5 && sh9[0] === 1'b1, "UFm byte A5 and a released ninth bit");
    read_status(rd); chk(rd[7] === 1'b1, "rxack reads 1 in UFm");
    apb_write(R_CMD, 32'h01); wait_clks(20);
    apb_write(R_CTRL, 32'h00); wait_clks(30);
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "pads released when the core is disabled");
    od_check = 1'b1; sl_en = 1'b1; dma_never = 1'b0;
    apb_write(R_CTRL, 32'hC0); apb_write(R_TXFC, 32'h45);
    dma_tx_setup(6, 8'h54, 8'h30); dma_tx_on = 1'b1; wait_clks(600);
    k = rxn;
    apb_write(R_BURST, 32'd6); apb_write(R_CMD, 32'hD1); wait_done(1500000); wait_clks(1500);
    okc = (rxn - k === 6); for (i = 0; i < 6; i = i + 1) if (rxlog[k + i] !== dma_txd[i]) okc = 1'b0;
    chk(okc, "open-drain DMA-fed burst after UFm: six bytes in order");
    chk(start_cnt === 1 && stop_cnt === 1, "one START and one STOP");
    dma_tx_on = 1'b0;
    apb_write(R_CMD, 32'h01); wait_clks(10);
    od_check = 1'b0; sl_en = 1'b0;
    apb_write(R_TXFC, 32'h00);
    apb_write(R_CTRL, 32'h00); wait_clks(10);
    apb_write(R_CTRL, 32'h50); apb_write(R_CTRL, 32'hD0);
    ufm_send(8'h3C, 8'hD1, sh9, nb9);
    chk(nb9 >= 9 && sh9[8:1] === 8'h3C && sh9[0] === 1'b1, "UFm byte 3C after the I2C phase");
    // UFm transaction of two bytes without STOP in between (state UF_FINISH), then a separate STOP command
    ufm_send(8'h5A, 8'h91, sh9, nb9);
    chk(nb9 >= 9 && sh9[8:1] === 8'h5A, "UFm: first byte 5A of a START command without STOP");
    ufm_send(8'hC3, 8'h11, sh9, nb9);
    chk(nb9 >= 9 && sh9[8:1] === 8'hC3, "UFm: second byte C3 of the same transaction");
    apb_write(R_CMD, 32'h41); wait_irq(100000); wait_clks(500);
    read_status(rd); chk(rd[1] === 1'b0, "UFm: the separate STOP command completed");
`endif
`ifdef T_SYS_COMBO_RESET
    // Reset in the middle of a DMA-fed burst in programmable timing mode with the slave and both FIFOs configured.
    tname = "tb_sys_combo_reset";
    do_reset; dma_never = 1'b0;
    apb_write(R_PRE, 32'd15);
    apb_write(R_TLOW, 32'd19); apb_write(R_THIGH, 32'd14); apb_write(R_THDSTA, 32'd9); apb_write(R_TSUSTA, 32'd9);
    apb_write(R_THDDAT, 32'd4); apb_write(R_TSUSTO, 32'd9); apb_write(R_TBUF, 32'd9); apb_write(R_TSP, 32'd3);
    apb_write(R_CTRL, 32'hE0); apb_write(R_TXFC, 32'h45); apb_write(R_RXFC, 32'h15);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11);
    dma_tx_setup(12, 8'h54, 8'h10); dma_tx_on = 1'b1; wait_clks(600);
    k = rxn;
    apb_write(R_BURST, 32'd12); apb_write(R_CMD, 32'hD1);
    wait (rxn == k + 5);
    @(negedge scl_line);
    dma_tx_on = 1'b0;
    rst_n = 1'b0; wait_clks(5);
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "pads released while the I2C reset is active");
    chk(o_int === 1'b0 && o_tx_req === 1'b0 && o_rx_req === 1'b0, "interrupt and DMA requests low in reset");
    rst_n = 1'b1; wait_clks(30);
    chk(scl_line === 1'b1 && sda_line === 1'b1, "bus idle after the reset");
    okc = 1'b1;
    apb_read(R_PRE, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_CTRL, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_TLOW, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_THIGH, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_TSP, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_SADDR, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_SCTRL, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_TXFC, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_RXFC, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_BURST, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_STATUS, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_SSTAT, rd); if (rd !== 32'h0) okc = 1'b0;
    apb_read(R_FSTAT, rd); if (rd !== 32'h00001010) okc = 1'b0;
    chk(okc, "all configuration, status and FIFO state back to the reset values");
    // recovery in legacy prescaler mode with a fresh DMA-fed burst; no stale byte may appear
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0); apb_write(R_TXFC, 32'h45);
    dma_tx_setup(5, 8'h54, 8'h60); dma_tx_on = 1'b1; wait_clks(600);
    k = rxn;
    apb_write(R_BURST, 32'd5); apb_write(R_CMD, 32'hD1); wait_done(1500000); wait_clks(1500);
    okc = (rxn - k === 5); for (i = 0; i < 5; i = i + 1) if (rxlog[k + i] !== dma_txd[i]) okc = 1'b0;
    chk(okc, "fresh DMA-fed burst after the reset: five bytes in order, no stale byte");
    chk(eng_err === 0, "no DMA engine error");
`endif
`ifdef T_SYS_COMBO_RANDOM
    // Randomized mix of master DMA bursts, legacy bytes, external writes to the slave (DMA RX) and external reads of the
    // slave (DMA TX) with a scoreboard on every operation. The first five operations cover each kind once.
    tname = {"tb_sys_combo_random", `TSUF};
    do_reset; dma_never = 1'b0;
    i = $urandom(`SEED);
    apb_write(R_PRE, 32'd15); apb_write(R_CTRL, 32'hC0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    for (rn = 0; rn < 15; rn = rn + 1) begin
      rsel = (rn < 5) ? rn : ($urandom % 5);
      rlen = 1 + ($urandom % 12);
      case (rsel)
        0: op_dma_write(rlen);
        1: op_dma_read(rlen);
        2: op_legacy;
        3: op_ext_write(rlen);
        default: op_ext_read(rlen);
      endcase
      apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01); wait_clks(20);
    end
    chk(rnd_fail === 0, "all fifteen randomized operations matched the scoreboard");
    chk(eng_err === 0, "no DMA engine error");
`endif
`ifdef T_SYS_DUAL_ARB_LOSS_RS
    // Arbitration in the later parts of a transaction (dual-role, own slave address 0x33):
    // 1. the address byte after a REPEATED START (0x55): another master holds SDA low, the DUT loses on bit 6;
    // 2. the ACK bit of a master read: the DUT sends ACK (0) while the other master holds SDA low: no loss, byte intact;
    // 3. the NACK bit of the last read byte: the DUT releases SDA (1) while the other master holds it low: loss.
    // Expected after a loss: arbitration flag, interrupt, SCL and SDA released, the own slave works after the other master's
    // STOP and the next START command clears the flag.
    tname = "tb_sys_dual_arb_loss_rs";
    init_core(0, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    // ---- 1: repeated START address loss
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn; irq0 = irq_cnt; n2 = 0; rd = 32'h0; nfall = 0; s0 = start_cnt;
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90);
    wait (start_cnt == s0 + 1);
    @(negedge scl_line);
    tbm_sda_low = 1'b1;
    while (!rd[5] && n2 < 2000) begin apb_read(R_STATUS, rd); n2 = n2 + 1; end
    n_f = nfall;
    chk(rd[5] === 1'b1, "1: arbitration lost in the address byte after a repeated START");
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "1: SCL and SDA released after the loss");
    chk(n_f === 2, "1: the DUT stopped clocking after the second address bit");
    chk(rxn === k, "1: the address byte never completed");
    tbm_scl_low = 1'b1; wait_clks(30);
    chk(irq_cnt - irq0 >= 1, "1: interrupt raised by the arbitration loss");
    tb_stop; wait_clks(100);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "1: own slave acknowledges its address after the loss");
    tb_wbyte(8'h5A, ab); tb_stop; wait_clks(100);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "1: slave received byte 5A");
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01); wait_clks(10);
    // ---- 2: ACK bit of a read while the other master also holds SDA low: no loss
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    nfall = 0;
    apb_write(R_CMD, 32'h21);
    wait (nfall == 8);
    tbm_sda_low = 1'b1;
    @(negedge scl_line); tbm_sda_low = 1'b0;
    wait_done(100000);
    read_status(rd); chk(rd[5] === 1'b0, "2: no arbitration loss while the DUT sends ACK and another master also drives low");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0, "2: read byte A0 intact");
    // ---- 3: NACK bit of the last read byte
    apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn; irq0 = irq_cnt; n2 = 0; rd = 32'h0; nfall = 0; c0 = stop_cnt;
    apb_write(R_CMD, 32'h29);
    wait (nfall == 8);
    tbm_sda_low = 1'b1;
    while (!rd[5] && n2 < 2000) begin apb_read(R_STATUS, rd); n2 = n2 + 1; end
    chk(rd[5] === 1'b1, "3: arbitration lost while the DUT sends NACK and another master drives low");
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "3: SCL and SDA released after the loss");
    chk(stop_cnt === c0, "3: the DUT sent no STOP");
    tbm_scl_low = 1'b1; wait_clks(30);
    chk(irq_cnt - irq0 >= 1, "3: interrupt raised by the arbitration loss");
    tb_stop; wait_clks(100);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_irq(100000);
    read_status(rd); chk(rd[5] === 1'b0 && rd[7] === 1'b0, "3: the next START command clears the flag, address acknowledged");
    chk(rxn - k === 1 && rxlog[k] === 8'h54, "3: address 54 completed on the bus");
    apb_write(R_CMD, 32'h41); wait_clks(3000);
`endif
`ifdef T_SYS_STOP_START
    // OpenCores byte controller revision 1.7: a STOP command must complete with a single acknowledge so that the next START
    // command, written right after the completion interrupt, is not cancelled. Three single-byte transactions back to back.
    tname = "tb_sys_stop_start";
    init_core(0, 0);
    for (i = 0; i < 3; i = i + 1) begin
      apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'hD1); wait_irq(100000);
    end
    wait_clks(300);
    chk(start_cnt === 3 && stop_cnt === 3 && rxn === 3, "three START+STOP transactions written back to back, none cancelled");
    chk(rxlog[0] === 8'h54 && rxlog[1] === 8'h54 && rxlog[2] === 8'h54, "address 54 acknowledged and logged three times");
    read_status(rd); chk(rd[5] === 1'b0 && rd[3] === 1'b0, "no arbitration-lost and no address NACK flag");
`endif
`ifdef T_SYS_ARB_DELAYED_SDA
    // OpenCores revision 1.10: arbitration loss must be detected when the external SDA line changes late. The other master pulls
    // SDA low 200 ns after the falling SCL edge at which the DUT releases SDA for a 1 (address bit 6 of 0x54).
    tname = "tb_sys_arb_delayed_sda";
    init_core(0, 0);
    k = rxn; s0 = start_cnt; n2 = 0; rd = 32'h0;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90);
    wait (start_cnt == s0 + 1);
    @(negedge scl_line); @(negedge scl_line);
    #200; tbm_sda_low = 1'b1;
    while (!rd[5] && n2 < 2000) begin apb_read(R_STATUS, rd); n2 = n2 + 1; end
    chk(rd[5] === 1'b1, "arbitration lost detected although the external SDA fell 200 ns late");
    chk(scl_oe === 1'b0 && sda_oe === 1'b0, "SCL and SDA released after the loss");
    chk(rxn === k, "the address byte never completed");
    tbm_scl_low = 1'b1; tb_stop; wait_clks(100);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_irq(100000);
    read_status(rd); chk(rd[5] === 1'b0 && rd[7] === 1'b0, "the next START command clears the flag and the address is acknowledged");
`endif
`ifdef T_SYS_TIMING2
    // The timing parameters of the I2C standard (UM10204 section 6.1) that the IP programs: START hold (i2c_thd_sta), repeated START
    // setup (i2c_tsu_sta), data hold (i2c_thd_dat), STOP setup (i2c_tsu_sto) and bus free time (i2c_tbuf). Each register is
    // raised and the measured bus time must grow by the same number of cycles (the other delays of the IP cancel in the difference).
    tname = "tb_sys_timing2";
    do_reset;
    apb_write(R_PRE, 32'd15);
    apb_write(R_TLOW, 32'd19); apb_write(R_THIGH, 32'd14); apb_write(R_TSP, 32'd1);
    apb_write(R_THDSTA, 32'd9); apb_write(R_TSUSTA, 32'd9); apb_write(R_THDDAT, 32'd4); apb_write(R_TSUSTO, 32'd9); apb_write(R_TBUF, 32'd59);
    apb_write(R_CTRL, 32'hE0);
    timing_seq;
    a_hdsta = m_hdsta; a_susta = m_susta; a_susto = m_susto; a_tbuf = m_tbuf; a_hddat = m_hddat;
    $display("INFO timing A: hd_sta=%0d su_sta=%0d su_sto=%0d tbuf=%0d hd_dat=%0d cycles", a_hdsta, a_susta, a_susto, a_tbuf, a_hddat);
    chk(start_cnt === 3 && stop_cnt === 2 && rxn === 3, "sequence A: two START, one repeated START, two STOP, three bytes acknowledged");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_THDSTA, 32'd29); apb_write(R_TSUSTA, 32'd29); apb_write(R_THDDAT, 32'd14); apb_write(R_TSUSTO, 32'd29); apb_write(R_TBUF, 32'd119);
    timing_seq;
    $display("INFO timing B: hd_sta=%0d su_sta=%0d su_sto=%0d tbuf=%0d hd_dat=%0d cycles", m_hdsta, m_susta, m_susto, m_tbuf, m_hddat);
    chk(m_hdsta - a_hdsta >= 18 && m_hdsta - a_hdsta <= 22, "raising i2c_thd_sta by 20 lengthens the START hold time by 20 cycles (+-2)");
    chk(m_susta - a_susta >= 18 && m_susta - a_susta <= 22, "raising i2c_tsu_sta by 20 lengthens the repeated START setup time by 20 cycles (+-2)");
    chk(m_susto - a_susto >= 18 && m_susto - a_susto <= 22, "raising i2c_tsu_sto by 20 lengthens the STOP setup time by 20 cycles (+-2)");
    chk(m_tbuf - a_tbuf >= 54 && m_tbuf - a_tbuf <= 66, "raising i2c_tbuf by 60 (above the software latency) lengthens the bus free time by 60 cycles (+-6)");
    chk(m_hddat - a_hddat >= 8 && m_hddat - a_hddat <= 12, "raising i2c_thd_dat by 10 lengthens the data hold time by 10 cycles (+-2)");
`endif
    // ---------------------------------------------------------------- final monitor checks (every test)
    wait_clks(20);
    chk(pready_bad === 0, "monitor: PREADY always 1");
    chk(pslverr_bad === 0, "monitor: PSLVERR always 0");
    chk(oe_bad === 0, "monitor: pad enable outputs are the inverted active-low core enables (m_legacy_i2c_misc)");
    chk(od_bad === 0, "monitor: open-drain pads drive only low (enable active implies data 0)");
    chk(req_bad === 0, "monitor: no DMA request while DMA was never enabled");
    chk(x_bad === 0, "monitor: no X on interrupt, DMA request and pad enable outputs after reset");
    if (fails == 0 && passes > 0) $display("TB_DONE %s passes=%0d", tname, passes);
    else $display("TB_DONE %s FAILED passes=%0d fails=%0d", tname, passes, fails);
    $finish;
  end

  initial begin
    #200_000_000;
    $display("TB_RESULT: FAIL %s global timeout", tname);
    $finish;
  end
endmodule

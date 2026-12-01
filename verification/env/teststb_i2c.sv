`timescale 1ns/1ns
// Self-checking testbench for apb_i2c (baseline and burst change). One macro T_<NAME> selects the test.
// Every check prints "TB_RESULT: PASS <test> <check>" or "TB_RESULT: FAIL <test> <check>".
// Expected values come from the register description (baseline_regs.json, regs.json) and from the I2C protocol,
// never from the RTL output.
module tb_i2c;
  reg HCLK = 1'b0;
  reg HRESETn = 1'b0;
  always #5 HCLK = ~HCLK;

  reg  [15:0] PADDR = 16'h0;
  reg  [31:0] PWDATA = 32'h0;
  reg         PWRITE = 1'b0;
  reg         PSEL = 1'b0;
  reg         PENABLE = 1'b0;
  wire [31:0] PRDATA;
  wire        PREADY, PSLVERR, interrupt_o;
  wire        dma_tx_req_o, dma_rx_req_o;
  wire        scl_pad_o, scl_padoen_o, sda_pad_o, sda_padoen_o;

  // wired-AND bus: DUT, testbench master (slave tests) and behavioral slave
  reg  tbm_scl_low = 1'b0;
  reg  tbm_sda_low = 1'b0;
  reg  sl_low = 1'b0;
  wire m_scl = scl_padoen_o ? 1'b1 : scl_pad_o;
  wire m_sda = sda_padoen_o ? 1'b1 : sda_pad_o;
  wire scl_line = m_scl & ~tbm_scl_low;
  wire sda_line = m_sda & ~tbm_sda_low & ~sl_low;

  apb_i2c dut (
    .HCLK(HCLK), .HRESETn(HRESETn), .PADDR(PADDR), .PWDATA(PWDATA), .PWRITE(PWRITE), .PSEL(PSEL),
    .PENABLE(PENABLE), .PRDATA(PRDATA), .PREADY(PREADY), .PSLVERR(PSLVERR), .interrupt_o(interrupt_o),
    .dma_tx_clr_i(1'b0), .dma_rx_clr_i(1'b0), .dma_tx_req_o(dma_tx_req_o), .dma_rx_req_o(dma_rx_req_o),
    .scl_pad_i(scl_line), .scl_pad_o(scl_pad_o), .scl_padoen_o(scl_padoen_o),
    .sda_pad_i(sda_line), .sda_pad_o(sda_pad_o), .sda_padoen_o(sda_padoen_o));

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

  // ------------------------------------------------------------------ APB tasks
  task apb_write(input [15:0] a, input [31:0] d);
    begin
      @(posedge HCLK); PADDR <= a; PWDATA <= d; PWRITE <= 1'b1; PSEL <= 1'b1; PENABLE <= 1'b0;
      @(posedge HCLK); PENABLE <= 1'b1;
      @(posedge HCLK); PSEL <= 1'b0; PENABLE <= 1'b0; PWRITE <= 1'b0;
    end
  endtask

  task apb_read(input [15:0] a, output [31:0] d);
    begin
      @(posedge HCLK); PADDR <= a; PWRITE <= 1'b0; PSEL <= 1'b1; PENABLE <= 1'b0;
      @(posedge HCLK); PENABLE <= 1'b1;
      @(posedge HCLK); d = PRDATA; PSEL <= 1'b0; PENABLE <= 1'b0;
    end
  endtask

  // register offsets
  localparam [15:0] R_PRE = 16'h00, R_CTRL = 16'h04, R_RX = 16'h08, R_STATUS = 16'h0C, R_TX = 16'h10, R_CMD = 16'h14,
                    R_TLOW = 16'h18, R_THIGH = 16'h1C, R_THDSTA = 16'h20, R_TSUSTA = 16'h24, R_THDDAT = 16'h28,
                    R_TSUSTO = 16'h2C, R_TBUF = 16'h30, R_TSP = 16'h34, R_SADDR = 16'h38, R_SCTRL = 16'h3C,
                    R_SSTAT = 16'h40, R_TXFC = 16'h44, R_RXFC = 16'h48, R_FSTAT = 16'h4C, R_CLKS = 16'h50, R_BURST = 16'h54;

  // ------------------------------------------------------------------ behavioral slave
  reg          sl_en = 1'b1;
  reg  [6:0]   sl_addr = 7'h2A;
  integer      sl_nack_idx = -1;   // byte index (address = 0) that is not acknowledged
  integer      sl_nack_txn = -1;   // transaction number to which sl_nack_idx applies, -1 = every transaction
  reg  [7:0]   rxlog [0:63];
  reg          macklog [0:63];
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
  integer      sl_state = 0;   // 0 idle, 1 address, 2 write data, 3 read data
  reg          ack_tmp;

  always @(scl_line or sda_line) begin
    if (sl_en) begin
      if (scl_line === 1'b1 && scl_p === 1'b1 && sda_p === 1'b1 && sda_line === 1'b0) begin
        sl_act = 1'b1; sl_state = 1; sl_bit = 0; sl_sh = 8'h0; sl_idx = 0; sl_low = 1'b0;
        start_cnt = start_cnt + 1; txn_no = txn_no + 1; sent_cnt = 0;
      end else if (scl_line === 1'b1 && scl_p === 1'b1 && sda_p === 1'b0 && sda_line === 1'b1) begin
        sl_act = 1'b0; sl_state = 0; sl_low = 1'b0; stop_cnt = stop_cnt + 1;
      end else if (scl_p === 1'b0 && scl_line === 1'b1 && sl_act) begin
        // rising edge of SCL
        if (sl_state == 1 || sl_state == 2) begin
          if (sl_bit < 8) begin sl_sh = {sl_sh[6:0], sda_line}; sl_bit = sl_bit + 1; end
        end else if (sl_state == 3) begin
          if (sl_sbit == 9) begin
            sl_mack = (sda_line === 1'b0);
            macklog[mackn] = sl_mack; mackn = mackn + 1;
          end
        end
      end else if (scl_p === 1'b1 && scl_line === 1'b0 && sl_act) begin
        // falling edge of SCL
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

  // ------------------------------------------------------------------ interrupt counter
  always @(posedge interrupt_o) irq_cnt = irq_cnt + 1;

  // ------------------------------------------------------------------ helpers
  integer k;

  task wait_irq(input integer maxclk);
    integer n;
    begin
      repeat (4) @(posedge HCLK);
      n = 0;
      while (!interrupt_o && n < maxclk) begin @(posedge HCLK); n = n + 1; end
      if (n >= maxclk) chk(1'b0, "interrupt timeout");
    end
  endtask

  // completion by polling TIP of i2c_status (the FIFO watermark interrupts make the interrupt pin unusable as a done flag)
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
      HRESETn = 1'b0; wait_clks(5); HRESETn = 1'b1; wait_clks(5);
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

  task read_status(output [31:0] s); begin apb_read(R_STATUS, s); end endtask
  task read_fstat(output [31:0] s); begin apb_read(R_FSTAT, s); end endtask
  task read_burst(output [31:0] s); begin apb_read(R_BURST, s); end endtask

  // testbench master for the slave-controller tests (half bit time 400 ns)
  task tb_start; begin tbm_sda_low = 1'b0; tbm_scl_low = 1'b0; #800; tbm_sda_low = 1'b1; #800; tbm_scl_low = 1'b1; #400; end endtask
  task tb_wbit(input b); begin tbm_sda_low = ~b; #400; tbm_scl_low = 1'b0; #800; tbm_scl_low = 1'b1; #400; end endtask
  task tb_rbit(output b); begin tbm_sda_low = 1'b0; #400; tbm_scl_low = 1'b0; #400; b = sda_line; #400; tbm_scl_low = 1'b1; #400; end endtask
  task tb_stop; begin tbm_sda_low = 1'b1; #400; tbm_scl_low = 1'b0; #800; tbm_sda_low = 1'b0; #800; end endtask
  task tb_wbyte(input [7:0] d, output a);
    integer i;
    begin for (i = 7; i >= 0; i = i - 1) tb_wbit(d[i]); tb_rbit(a); end
  endtask
  task tb_rbyte(input nack, output [7:0] d);
    integer i; reg bb;
    begin d = 8'h0; for (i = 7; i >= 0; i = i - 1) begin tb_rbit(bb); d = {d[6:0], bb}; end tb_wbit(nack); end
  endtask

  // ------------------------------------------------------------------ tests
  reg        ab;
  reg  [7:0] bd;
  integer    irq0;
  integer    n2, bi, s0, n_f, nfall = 0, c0;
  reg  [7:0] oth;
  always @(negedge scl_line) nfall = nfall + 1;
  initial begin
    tname = "unnamed";
`ifdef T_RESET_REGS
    tname = "tb_reset_regs";
    do_reset;
    apb_read(R_PRE, rd); chk(rd === 32'h0, "i2c_pre reset");
    apb_read(R_CTRL, rd); chk(rd === 32'h0, "i2c_ctrl reset");
    apb_read(R_RX, rd); chk(rd === 32'h0, "i2c_rx reset");
    apb_read(R_STATUS, rd); chk(rd === 32'h0, "i2c_status reset");
    apb_read(R_TX, rd); chk(rd === 32'h0, "i2c_tx reset");
    apb_read(R_CMD, rd); chk(rd === 32'h0, "i2c_cmd reset");
    apb_read(R_TLOW, rd); chk(rd === 32'h0, "i2c_tlow reset");
    apb_read(R_THIGH, rd); chk(rd === 32'h0, "i2c_thigh reset");
    apb_read(R_THDSTA, rd); chk(rd === 32'h0, "i2c_thd_sta reset");
    apb_read(R_TSUSTA, rd); chk(rd === 32'h0, "i2c_tsu_sta reset");
    apb_read(R_THDDAT, rd); chk(rd === 32'h0, "i2c_thd_dat reset");
    apb_read(R_TSUSTO, rd); chk(rd === 32'h0, "i2c_tsu_sto reset");
    apb_read(R_TBUF, rd); chk(rd === 32'h0, "i2c_tbuf reset");
    apb_read(R_TSP, rd); chk(rd === 32'h0, "i2c_tsp reset");
    apb_read(R_SADDR, rd); chk(rd === 32'h0, "i2c_slave_addr reset");
    apb_read(R_SCTRL, rd); chk(rd === 32'h0, "i2c_slave_ctrl reset");
    apb_read(R_SSTAT, rd); chk(rd === 32'h0, "i2c_slave_status reset");
    apb_read(R_TXFC, rd); chk(rd === 32'h0, "i2c_tx_fifo_ctrl reset");
    apb_read(R_RXFC, rd); chk(rd === 32'h0, "i2c_rx_fifo_ctrl reset");
    apb_read(R_FSTAT, rd); chk(rd === 32'h00001010, "i2c_fifo_status reset (tx_empty, rx_empty)");
    apb_read(R_CLKS, rd); wait_clks(10); begin : clk2 reg [31:0] r2; apb_read(R_CLKS, r2); chk(r2 !== rd, "i2c_clks counts"); end
    apb_write(R_PRE, 32'hFFFF); apb_read(R_PRE, rd); chk(rd === 32'h0000FFFF, "i2c_pre read-back 16 bits");
    apb_write(R_CTRL, 32'h2F); apb_read(R_CTRL, rd); chk(rd === 32'h2F, "i2c_ctrl read-back");
    apb_write(R_TXFC, 32'hFF); apb_read(R_TXFC, rd); chk(rd === 32'h85, "i2c_tx_fifo_ctrl clamps watermark to 8, keeps dma and en, flush reads 0");
`endif
`ifdef T_LEGACY_WRITE
    tname = "tb_legacy_write";
    init_core(0, 0);
    irq0 = irq_cnt;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_irq(100000);
    read_status(rd); chk(rd[7] === 1'b0, "address acknowledged (rxack = 0)"); chk(rd[1] === 1'b0 || rd[0] === 1'b1, "irq flag set");
    apb_write(R_TX, 32'h11); apb_write(R_CMD, 32'h11); wait_irq(100000);
    apb_write(R_TX, 32'h22); apb_write(R_CMD, 32'h51); wait_irq(100000);
    wait_clks(200);
    chk(start_cnt === 1, "one START"); chk(stop_cnt === 1, "one STOP");
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11 && rxlog[2] === 8'h22, "bytes on the bus 54 11 22");
    chk(irq_cnt - irq0 === 3, "one interrupt per byte");
    apb_write(R_CMD, 32'h01);
`endif
`ifdef T_LEGACY_READ
    tname = "tb_legacy_read";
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
`ifdef T_LEGACY_FIFO
    tname = "tb_legacy_fifo";
    init_core(1, 1);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22);
    read_fstat(rd); chk(rd[3:0] === 4'd3 && rd[4] === 1'b0, "tx_count = 3 after three pushes");
    apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_CMD, 32'h11); wait_done(100000);
    apb_write(R_CMD, 32'h51); wait_done(100000);
    wait_clks(200);
    read_fstat(rd); chk(rd[3:0] === 4'd0 && rd[4] === 1'b1, "tx FIFO empty after three byte commands");
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11 && rxlog[2] === 8'h22, "bytes in FIFO order");
    apb_write(R_CMD, 32'h01);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_CMD, 32'h21); wait_done(100000);
    apb_write(R_CMD, 32'h69); wait_done(100000);
    wait_clks(100);
    read_fstat(rd); chk(rd[11:8] === 4'd2, "rx_count = 2");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0, "first RX FIFO byte A0");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA1, "second RX FIFO byte A1");
    read_fstat(rd); chk(rd[12] === 1'b1, "rx FIFO empty after two reads");
    apb_write(R_CMD, 32'h01);
`endif
`ifdef T_SLAVE_SINGLE
    tname = "tb_slave_single";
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
`endif
`ifdef T_UFM_WRITE
    tname = "tb_ufm_write";
    sl_en = 1'b0;
    do_reset;
    apb_write(R_PRE, 32'd15);
    apb_write(R_TLOW, 32'd5); apb_write(R_THIGH, 32'd5); apb_write(R_THDSTA, 32'd5); apb_write(R_TSUSTA, 32'd5);
    apb_write(R_THDDAT, 32'd3); apb_write(R_TSUSTO, 32'd5); apb_write(R_TBUF, 32'd5);
    apb_write(R_CTRL, 32'h50); apb_write(R_CTRL, 32'hD0);
    begin : ufm
      reg [8:0] sh; integer nb; reg prev;
      sh = 9'h0; nb = 0; prev = 1'b1;
      fork
        begin
          apb_write(R_TX, 32'hA5); apb_write(R_CMD, 32'hD1); wait_irq(100000);
        end
        begin
          forever begin
            @(posedge HCLK);
            if (scl_padoen_o === 1'b0) begin
              if (scl_pad_o === 1'b1 && prev === 1'b0 && nb < 9) begin sh = {sh[7:0], sda_pad_o}; nb = nb + 1; end
              prev = scl_pad_o;
            end
          end
        end
      join_any
      disable fork;
      chk(nb >= 9, "nine clock pulses sampled");
      chk(sh[8:1] === 8'hA5, "UFm byte A5 MSB first");
      chk(sh[0] === 1'b1, "ninth bit driven high");
    end
    read_status(rd); chk(rd[7] === 1'b1, "rxack reads 1 in UFm");
`endif
`ifdef T_BURST_WRITE
    tname = "tb_burst_write";
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    irq0 = irq_cnt;
    apb_write(R_BURST, 32'd4);
    apb_write(R_CMD, 32'hD1);
    wait_done(400000);
    wait_clks(300);
    chk(irq_cnt - irq0 === 1, "one interrupt for the whole burst");
    chk(rxn === 4 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11 && rxlog[2] === 8'h22 && rxlog[3] === 8'h33, "bytes 54 11 22 33 on the bus");
    chk(start_cnt === 1 && stop_cnt === 1, "one START and one STOP");
    read_status(rd); chk(rd[4:3] === 2'b00 && rd[1] === 1'b0, "no NACK flag, transfer finished");
    read_burst(rd); chk(rd[15:8] === 8'd0 && rd[7:0] === 8'd4, "burst length kept, bytes left 0");
    read_fstat(rd); chk(rd[4] === 1'b1, "tx FIFO empty");
`endif
`ifdef T_BURST_READ
    tname = "tb_burst_read";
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
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0, "byte 0 A0");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA1, "byte 1 A1");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA2, "byte 2 A2");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA3, "byte 3 A3");
`endif
`ifdef T_BURST_STALL_TX
    tname = "tb_burst_stall_tx";
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11);
    apb_write(R_BURST, 32'd4);
    apb_write(R_CMD, 32'hD1);
    wait_clks(30000);
    chk(rxn === 2, "two bytes sent, then the burst waits");
    chk(stop_cnt === 0, "no STOP while the TX FIFO is empty");
    read_fstat(rd); chk(rd[6] === 1'b1, "TX watermark flag active while the burst waits for data");
    chk(scl_line === 1'b0, "SCL held low while waiting");
    apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    wait_done(400000); wait_clks(300);
    chk(rxn === 4 && rxlog[2] === 8'h22 && rxlog[3] === 8'h33, "remaining bytes sent in order");
    chk(stop_cnt === 1, "STOP after the last byte");
`endif
`ifdef T_BURST_STALL_RX
    tname = "tb_burst_stall_rx";
    init_core(1, 1);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_BURST, 32'd10);
    apb_write(R_CMD, 32'h61);
    wait_clks(120000);
    read_fstat(rd); chk(rd[11:8] === 4'd8 && rd[15] === 1'b0, "FIFO full, no byte lost");
    chk(mackn === 8 || mackn === 9, "master paused after the FIFO filled");
    chk(stop_cnt === 0, "no STOP while paused");
    for (k = 0; k < 8; k = k + 1) begin apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0 + k, "drained byte in order"); end
    wait_done(600000); wait_clks(300);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA8, "ninth byte A8");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA9, "tenth byte A9");
    chk(stop_cnt === 1, "STOP after the tenth byte");
`endif
`ifdef T_BURST_NACK_ABORT
    tname = "tb_burst_nack_abort";
    sl_nack_idx = 1;
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    irq0 = irq_cnt;
    apb_write(R_BURST, 32'd4);
    apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn === 2 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11, "only the address and the refused byte were sent");
    chk(stop_cnt === 1, "requested STOP sent after the abort");
    chk(irq_cnt - irq0 === 1, "one interrupt");
    read_status(rd); chk(rd[4] === 1'b1 && rd[3] === 1'b0, "data NACK flag set, address NACK flag clear");
    read_burst(rd); chk(rd[15:8] === 8'd2, "two bytes left");
    read_fstat(rd); chk(rd[4] === 1'b1, "tx FIFO flushed");
    read_burst(rd); chk(rd[17] === 1'b1 && rd[16] === 1'b0, "abort status bit set, run bit clear");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    read_burst(rd); chk(rd[17] === 1'b0 && rd[15:8] === 8'd0, "abort bit and bytes left cleared by the interrupt acknowledge");
`endif
`ifdef T_BURST_ADDR_NACK
    tname = "tb_burst_addr_nack";
    sl_addr = 7'h11;
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22);
    apb_write(R_BURST, 32'd3);
    apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    read_status(rd); chk(rd[3] === 1'b1 && rd[4] === 1'b0, "address NACK flag set, data NACK flag clear");
    chk(stop_cnt === 1, "STOP sent");
    read_burst(rd); chk(rd[15:8] === 8'd2, "two bytes left");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    read_status(rd); chk(rd[4:3] === 2'b00, "flags cleared by the interrupt acknowledge");
`endif
`ifdef T_BURST_ACK_RULE
    tname = "tb_burst_ack_rule";
    init_core(1, 1);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_BURST, 32'd2); apb_write(R_CMD, 32'h21); wait_done(300000); wait_clks(100);
    apb_write(R_BURST, 32'd2); apb_write(R_CMD, 32'h61); wait_done(300000); wait_clks(300);
    chk(mackn === 4 && macklog[0] && macklog[1] && macklog[2] && !macklog[3], "chained bursts: acknowledged, acknowledged, acknowledged, not acknowledged");
    chk(stop_cnt === 1, "one STOP at the end of the second burst");
    read_fstat(rd); chk(rd[11:8] === 4'd4, "four bytes read");
    apb_write(R_CMD, 32'h01);
    // ack bit set without STO: last byte not acknowledged, bus kept
    apb_write(R_RXFC, 32'h3); wait_clks(10); apb_write(R_RXFC, 32'h1);
    mackn = 0;
    apb_write(R_BURST, 32'd0);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    apb_write(R_BURST, 32'd2); apb_write(R_CMD, 32'h29); wait_done(300000); wait_clks(300);
    chk(macklog[mackn - 1] === 1'b0, "ack bit set: last byte not acknowledged");
    chk(stop_cnt === 1, "no STOP without STO");
`endif
`ifdef T_ABORT_FLUSH
    tname = "tb_abort_flush";
    sl_nack_idx = 1; sl_nack_txn = 0;
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h77);
    apb_write(R_BURST, 32'd2); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn === 4 && rxlog[2] === 8'h54 && rxlog[3] === 8'h77, "second transfer sends only its own bytes");
`endif
`ifdef T_BURST_MISC
    tname = "tb_burst_misc";
    init_core(0, 0);
    apb_write(R_BURST, 32'h5A); apb_read(R_BURST, rd); chk(rd === 32'h0000005A, "burst length read-back");
    apb_write(R_BURST, 32'hFFFF); apb_read(R_BURST, rd); chk(rd === 32'h000000FF, "left field is read-only and 0 when idle");
    apb_write(R_BURST, 32'd4);
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_irq(100000);
    wait_clks(2000);
    chk(rxn === 1, "burst ignored with the TX FIFO disabled: one byte per command");
    apb_write(R_CMD, 32'h41);
`endif
`ifdef T_FIX_RX_OVF
    tname = "tb_fix_rx_ovf";
    init_core(0, 1);
    apb_write(R_TX, 32'h55); apb_write(R_CMD, 32'h90); wait_done(100000);
    for (k = 0; k < 9; k = k + 1) begin apb_write(R_CMD, 32'h21); wait_done(100000); end
    read_fstat(rd); chk(rd[11:8] === 4'd8, "RX FIFO keeps 8 bytes");
    chk(rd[15] === 1'b1, "rx_ovf set after the dropped byte");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    read_fstat(rd); chk(rd[15] === 1'b0, "rx_ovf cleared by the interrupt acknowledge");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'hA0, "oldest byte kept: A0");
`endif
`ifdef T_FIX_TX_OVF
    tname = "tb_fix_tx_ovf";
    init_core(1, 0);
    for (k = 0; k < 9; k = k + 1) apb_write(R_TX, 32'h10 + k);
    read_fstat(rd); chk(rd[3:0] === 4'd8 && rd[5] === 1'b1, "TX FIFO holds 8 bytes");
    chk(rd[7] === 1'b1, "tx_ovf set after the dropped write");
    apb_write(R_TXFC, 32'h3); wait_clks(5);
    read_fstat(rd); chk(rd[7] === 1'b0 && rd[3:0] === 4'd0, "tx_ovf and the FIFO cleared by the flush");
    for (k = 0; k < 9; k = k + 1) apb_write(R_TX, 32'h10 + k);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    read_fstat(rd); chk(rd[7] === 1'b0, "tx_ovf cleared by the interrupt acknowledge");
`endif
`ifdef T_FIX_CMD_ERR
    tname = "tb_fix_cmd_err";
    init_core(1, 0);
    irq0 = irq_cnt;
    apb_write(R_CMD, 32'h90); wait_clks(20);
    read_status(rd); chk(rd[2] === 1'b1, "cmd_err set for a write command on an empty TX FIFO");
    chk(irq_cnt - irq0 === 1, "interrupt raised");
    chk(start_cnt === 0, "the command was ignored: no START");
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h91); wait_irq(100000);
    read_status(rd); chk(rd[2] === 1'b0, "cmd_err cleared by an accepted write command");
    chk(start_cnt === 1, "accepted command started the transfer");
`endif
`ifdef T_BURST_IACK_KEEP
    tname = "tb_burst_iack_keep";
    init_core(1, 0);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait_clks(30000);
    read_burst(rd); chk(rd[16] === 1'b1 && rd[15:8] === 8'd2, "burst status: running, two bytes left while it waits for data");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    read_burst(rd); chk(rd[16] === 1'b1 && rd[15:8] === 8'd2, "burst keeps running after an IACK-only CMD write");
    apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    wait_done(400000); wait_clks(300);
    chk(rxn === 4 && rxlog[2] === 8'h22 && rxlog[3] === 8'h33, "all four bytes sent");
    chk(stop_cnt === 1, "STOP sent at the end of the burst");
    read_burst(rd); chk(rd[17:16] === 2'b00 && rd[15:8] === 8'd0, "burst status idle at the end, no abort");
`endif
    // ---------------------------------------------------------------- dual-role tests
    // Own slave address 0x33 (bus byte 66 write, 67 read), enable = 1 and dual = 1 in i2c_slave_ctrl (0x11).
    // Expected behavior: the master owns the bus from its first command until STOP, abort, idle or arbitration loss;
    // while it owns the bus the slave must not acknowledge the master's own address; afterwards the slave works again.
`ifdef T_DUAL_MASTER_LEGACY
    tname = "tb_dual_master_legacy";
    init_core(0, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_irq(100000);
    read_status(rd); chk(rd[7] === 1'b0, "master address acknowledged by the external slave");
    apb_write(R_TX, 32'h11); apb_write(R_CMD, 32'h11); wait_irq(100000);
    apb_write(R_TX, 32'h22); apb_write(R_CMD, 32'h51); wait_irq(100000);
    wait_clks(300);
    chk(start_cnt === 1 && stop_cnt === 1, "one START and one STOP in dual-role mode");
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11 && rxlog[2] === 8'h22, "bytes 54 11 22 on the bus");
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b0 && rd[7] === 1'b0, "own slave did not see an address match or a received byte");
    apb_write(R_CMD, 32'h01);
`endif
`ifdef T_DUAL_SELF_ADDR
    tname = "tb_dual_self_addr";
    sl_en = 1'b0;
    init_core(0, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    apb_write(R_TX, 32'h66); apb_write(R_CMD, 32'h90); wait_irq(100000);
    read_status(rd); chk(rd[7] === 1'b1, "master write to the own slave address is not acknowledged (slave held disabled)");
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b0, "no address-match flag while the master owns the bus");
    apb_write(R_CMD, 32'h41); wait_clks(3000);
    read_status(rd); chk(rd[6] === 1'b0, "bus idle after the STOP");
    apb_write(R_SSTAT, 32'h3FF);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "slave acknowledges its address again after the master STOP");
    tb_wbyte(8'h5A, ab); chk(ab === 1'b0, "slave acknowledges the data byte"); tb_stop;
    wait_clks(100);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "slave received byte 5A");
`endif
`ifdef T_DUAL_SLAVE_THEN_MASTER
    tname = "tb_dual_slave_then_master";
    init_core(0, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "slave acknowledges its write address in dual-role mode");
    tb_wbyte(8'h5A, ab); chk(ab === 1'b0, "slave acknowledges the data byte"); tb_stop;
    wait_clks(100);
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b1 && rd[7] === 1'b1, "address match and rx_valid flags");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "RX returns the slave byte 5A");
    apb_write(R_SSTAT, 32'h3FF);
    apb_write(R_TX, 32'hC3); wait_clks(20);
    tb_start; tb_wbyte(8'h67, ab); chk(ab === 1'b0, "slave acknowledges its read address");
    tb_rbyte(1'b1, bd); tb_stop; chk(bd === 8'hC3, "slave transmitted C3");
    wait_clks(100);
    apb_write(R_SSTAT, 32'h3FF);
    // slave events also raise the shared interrupt flag, which only a CMD IACK clears; clear it so wait_irq sees the master's own interrupt
    apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_CMD, 32'h90); wait_irq(100000);
    read_status(rd); chk(rd[7] === 1'b0, "master write to the external slave works after slave traffic");
    apb_write(R_TX, 32'h11); apb_write(R_CMD, 32'h51); wait_irq(100000);
    wait_clks(300);
    chk(rxn - k === 2 && rxlog[k] === 8'h54 && rxlog[k+1] === 8'h11, "master bytes 54 11 reached the external slave");
    apb_write(R_CMD, 32'h01);
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b0, "no address match caused by the master's own transfer");
`endif
`ifdef T_DUAL_BURST_RELEASE
    tname = "tb_dual_burst_release";
    init_core(1, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22);
    irq0 = irq_cnt;
    apb_write(R_BURST, 32'd3); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(300);
    chk(rxn === 3 && rxlog[0] === 8'h54 && rxlog[1] === 8'h11 && rxlog[2] === 8'h22, "burst bytes 54 11 22 reached the external slave");
    chk(start_cnt === 1 && stop_cnt === 1, "one START and one STOP");
    chk(irq_cnt - irq0 === 1, "one interrupt for the whole burst");
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b0 && rd[7] === 1'b0, "own slave stayed silent during the burst");
    read_burst(rd); chk(rd[17:16] === 2'b00, "burst status idle after the burst");
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "slave acknowledges its address after the burst STOP (bus released)");
    tb_wbyte(8'h5A, ab); chk(ab === 1'b0, "slave acknowledges the data byte"); tb_stop;
    wait_clks(100);
    apb_read(R_SSTAT, rd); chk(rd[1] === 1'b1 && rd[7] === 1'b1, "address match and rx_valid flags");
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "slave received byte 5A");
`endif
`ifdef T_DUAL_BURST_ABORT_RELEASE
    tname = "tb_dual_burst_abort_release";
    sl_nack_idx = 1;
    init_core(1, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22); apb_write(R_TX, 32'h33);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    read_status(rd); chk(rd[4] === 1'b1 && rd[3] === 1'b0, "data NACK flag set after the refused byte");
    chk(stop_cnt === 1, "requested STOP sent after the abort");
    read_burst(rd); chk(rd[17] === 1'b1 && rd[16] === 1'b0, "abort status bit set, run bit clear");
    apb_write(R_CMD, 32'h01); wait_clks(10);
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "slave acknowledges its address after an aborted burst with STOP (bus released)");
    tb_wbyte(8'h5A, ab); chk(ab === 1'b0, "slave acknowledges the data byte"); tb_stop;
    wait_clks(100);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "slave received byte 5A");
    apb_write(R_SSTAT, 32'h3FF);
    sl_nack_idx = -1; k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22);
    apb_write(R_BURST, 32'd3); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn - k === 3 && rxlog[k] === 8'h54 && rxlog[k+1] === 8'h11 && rxlog[k+2] === 8'h22, "a new burst runs normally after the abort and the slave traffic");
    read_burst(rd); chk(rd[17:16] === 2'b00 && rd[15:8] === 8'd0, "burst status idle, no abort");
`endif
`ifdef T_DUAL_BURST_ARB_LOSS
    // Another master pulls SDA low while the DUT sends a 1 in the first data byte of a burst: the DUT must lose the
    // arbitration, stop clocking, end the burst, release the bus ownership and serve its own slave address again.
    tname = "tb_dual_burst_arb_loss";
    init_core(1, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'hFF); apb_write(R_TX, 32'hFF); apb_write(R_TX, 32'hFF);
    apb_write(R_BURST, 32'd4); apb_write(R_CMD, 32'hD1);
    wait (rxn == 1);
    @(negedge scl_line);                 // end of the acknowledge bit of the address byte
    tbm_sda_low = 1'b1;                  // the other master drives 0 while the DUT drives 1
    k = 0; rd = 32'h0;
    while (!rd[5] && k < 2000) begin apb_read(R_STATUS, rd); k = k + 1; end
    chk(rd[5] === 1'b1, "arbitration lost flag set");
    tbm_scl_low = 1'b1;                  // hold SCL low, then complete the other master's transfer with a STOP
    wait_clks(20);
    chk(interrupt_o === 1'b1, "interrupt raised by the arbitration loss");
    read_burst(rd); chk(rd[16] === 1'b0, "burst run bit cleared by the arbitration loss");
    chk(rxn === 1, "no data byte completed after the loss");
    tb_stop;
    wait_clks(100);
    apb_write(R_CMD, 32'h01); wait_clks(10);
    apb_write(R_TXFC, 32'h3); wait_clks(10);       // flush the bytes left in the TX FIFO
    read_fstat(rd); chk(rd[4] === 1'b1, "tx FIFO flushed");
    tb_start; tb_wbyte(8'h66, ab); chk(ab === 1'b0, "slave acknowledges its address after the arbitration loss (bus released)");
    tb_wbyte(8'h5A, ab); chk(ab === 1'b0, "slave acknowledges the data byte"); tb_stop;
    wait_clks(100);
    apb_read(R_RX, rd); chk(rd[7:0] === 8'h5A, "slave received byte 5A");
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01); wait_clks(10);
    k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11); apb_write(R_TX, 32'h22);
    apb_write(R_BURST, 32'd3); apb_write(R_CMD, 32'hD1);
    wait_done(400000); wait_clks(600);
    chk(rxn - k === 3 && rxlog[k] === 8'h54 && rxlog[k+1] === 8'h11 && rxlog[k+2] === 8'h22, "a new burst runs normally after the arbitration loss");
`endif
`ifdef T_DUAL_SLAVE_READ_FIFO
    // The TX FIFO is shared by both roles: the slave transmitter takes one byte per transmitted byte, the master write
    // takes one byte per written byte, and both keep the order of the writes.
    tname = "tb_dual_slave_read_fifo";
    sl_en = 1'b0;
    init_core(1, 0);
    apb_write(R_SADDR, 32'h33); apb_write(R_SCTRL, 32'h11); wait_clks(50);
    apb_write(R_TX, 32'hC3); apb_write(R_TX, 32'hC4); apb_write(R_TX, 32'hC5);
    read_fstat(rd); chk(rd[3:0] === 4'd3, "three bytes queued in the TX FIFO");
    tb_start; tb_wbyte(8'h67, ab); chk(ab === 1'b0, "slave acknowledges its read address");
    tb_rbyte(1'b0, bd); chk(bd === 8'hC3, "first slave byte C3 from the TX FIFO");
    tb_rbyte(1'b1, bd); chk(bd === 8'hC4, "second slave byte C4 from the TX FIFO");
    tb_stop;
    wait_clks(100);
    read_fstat(rd); chk(rd[3:0] === 4'd1, "one byte left in the TX FIFO: each transmitted byte was consumed once");
    apb_write(R_TXFC, 32'h3); wait_clks(10);
    read_fstat(rd); chk(rd[4] === 1'b1, "tx FIFO flushed");
    apb_write(R_SSTAT, 32'h3FF); apb_write(R_CMD, 32'h01); wait_clks(10);
    sl_en = 1'b1; k = rxn;
    apb_write(R_TX, 32'h54); apb_write(R_TX, 32'h11);
    apb_write(R_CMD, 32'h90); wait_irq(100000);
    apb_write(R_CMD, 32'h51); wait_irq(100000);
    wait_clks(300);
    chk(rxn - k === 2 && rxlog[k] === 8'h54 && rxlog[k+1] === 8'h11, "master write after the slave read sends its own FIFO bytes 54 11");
    read_fstat(rd); chk(rd[4] === 1'b1, "tx FIFO empty at the end");
`endif
`ifdef T_DUAL_ARB_LOSS_ADDR
    // Arbitration loss in the ADDRESS byte (dual-role, own slave address 0x33). The DUT sends 0x54 = 0101 0100.
    // Case 1: another master holds SDA low from the first bit: the DUT agrees on bit 7 (0) and loses on bit 6 (it sends 1).
    // Case 2: another master sends 0x50 = 0101 0000 in step with the DUT clock: the DUT loses on bit 2 (sends 1, bus 0).
    // Expected: arbitration-lost flag and interrupt, SCL and SDA released, no further clock pulse, the address byte never
    // completes, the own slave works after the other master's STOP, and the next START command clears the flag.
    tname = "tb_dual_arb_loss_addr";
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
    chk(scl_padoen_o === 1'b1 && sda_padoen_o === 1'b1, "case 1: SCL and SDA released after the loss");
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
    chk(scl_padoen_o === 1'b1 && sda_padoen_o === 1'b1, "case 2: SCL and SDA released after the loss");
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
`ifdef T_DUAL_ARB_LOSS_RS
    // Arbitration in the later parts of a transaction (dual-role, own slave address 0x33):
    // 1. the address byte after a REPEATED START (0x55): another master holds SDA low, the DUT loses on bit 6;
    // 2. the ACK bit of a master read: the DUT sends ACK (0) while the other master holds SDA low: no loss, byte intact;
    // 3. the NACK bit of the last read byte: the DUT releases SDA (1) while the other master holds it low: loss.
    // Expected after a loss: arbitration flag, interrupt, SCL and SDA released, the own slave works after the other master's
    // STOP and the next START command clears the flag.
    tname = "tb_dual_arb_loss_rs";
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
    chk(scl_padoen_o === 1'b1 && sda_padoen_o === 1'b1, "1: SCL and SDA released after the loss");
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
    chk(scl_padoen_o === 1'b1 && sda_padoen_o === 1'b1, "3: SCL and SDA released after the loss");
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
    wait_clks(20);
    if (fails == 0 && passes > 0) $display("TB_DONE %s passes=%0d", tname, passes);
    else $display("TB_DONE %s FAILED passes=%0d fails=%0d", tname, passes, fails);
    $finish;
  end

  initial begin
    #40_000_000;
    $display("TB_RESULT: FAIL %s global timeout", tname);
    $finish;
  end
endmodule

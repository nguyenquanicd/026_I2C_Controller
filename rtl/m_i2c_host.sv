/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-24
 * Description  : I2C 2.0 pad stage (spec M06): input synchronizers, digital spike filter, START and
 * Description  : I2C 2.0 host logic (spec M01): six queues with an output stage and parity, the
 *                register parity, the interrupt causes and outputs, the thresholds, the four DMA
 *                requests, and the switch-off of the two roles at the end of a frame.
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, sections 10.4, 10.5, 11.3 and 12;
 *                decisions DP-004 and DP-006.
 */
`timescale 1ns/1ps

module m_i2c_host #(
  // Parameter Description: controller role present, with its four queues.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_CTRL = 1,
  // Parameter Description: target role present, with its two queues.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_TGT = 1,
  // Parameter Description: parity of the queue words and of the protected registers.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_DATA_PAR_EN = 1,
  // Parameter Description: depth of the command queue and of the response queue.
  // Parameter values: 2 to 32, power of two; default is 16.
  // Parameter unit: entry
  parameter logic [31:0] PARA_CMD_DEPTH = 16,
  // Parameter Description: depth of the controller transmit queue and receive queue.
  // Parameter values: 4 to 128, power of two; default is 16.
  // Parameter unit: 32-bit word
  parameter logic [31:0] PARA_DATA_DEPTH = 16,
  // Parameter Description: depth of the target transmit queue.
  // Parameter values: 8 to 128, power of two; default is 64.
  // Parameter unit: byte
  parameter logic [31:0] PARA_T_TX_DEPTH = 64,
  // Parameter Description: depth of the target receive queue.
  // Parameter values: 8 to 128, power of two; default is 64.
  // Parameter unit: entry
  parameter logic [31:0] PARA_T_RX_DEPTH = 64,
  localparam logic [31:0] LPARA_PAR_ON = (PARA_DATA_PAR_EN != 0) ? 1 : 0,
  localparam logic [31:0] LPARA_WORD_W = 32 + (4 * LPARA_PAR_ON),
  localparam logic [31:0] LPARA_T_TX_W = 9 + LPARA_PAR_ON,
  localparam logic [31:0] LPARA_T_RX_W = 15 + (2 * LPARA_PAR_ON),
  localparam logic [31:0] LPARA_PROT_NUM = 31,
  localparam logic [31:0] LPARA_TM_FIRST = 9,
  localparam logic [31:0] LPARA_TM_LAST = 15,
  localparam logic [31:0] LPARA_ADR_CMD = 32'h00B0,
  localparam logic [31:0] LPARA_ADR_RESP = 32'h00B4,
  localparam logic [31:0] LPARA_ADR_TX = 32'h00B8,
  localparam logic [31:0] LPARA_ADR_RX = 32'h00BC,
  localparam logic [31:0] LPARA_ADR_T_TX = 32'h00C0,
  localparam logic [31:0] LPARA_ADR_T_RX = 32'h00C4,
  localparam logic [31:0] LPARA_ADR_CONFIG = 32'h0010,
  localparam logic [31:0] LPARA_ADR_T_ADDR = 32'h00E0,
  localparam logic [31:0] LPARA_ADR_ARP = 32'h0100
) (
  // Core clock and reset
  input  wire                             i_clk_core,
  input  wire                             i_rst_n_core,

  // Register events
  input  wire                             i_reg_wr_en,
  input  wire  [15:0]                     i_reg_wr_addr,
  input  wire                             i_reg_rd_en,
  input  wire  [15:0]                     i_reg_rd_addr,

  // Queue ports of software
  input  wire  [31:0]                     i_cmd_wdata,
  input  wire  [31:0]                     i_tx_wdata,
  input  wire  [8:0]                      i_t_tx_wdata,
  output logic [28:0]                     o_resp_rdata,
  output logic [31:0]                     o_rx_rdata,
  output logic [15:0]                     o_t_rx_rdata,

  // Queue clears in the order command, response, transmit, receive, target transmit, receive
  input  wire  [5:0]                      i_que_clr,
  output logic [5:0]                      o_done_que_clr,
  output logic [5:0][7:0]                 o_que_lvl,

  // Command engine side of the queues
  output logic                            o_cmd_valid,
  output logic [31:0]                     o_cmd_data,
  output logic                            o_cmd_perr,
  input  wire                             i_cmd_ready,
  output logic                            o_tx_valid,
  output logic [31:0]                     o_tx_data,
  output logic                            o_tx_perr,
  input  wire                             i_tx_ready,
  input  wire                             i_rx_valid,
  input  wire  [31:0]                     i_rx_data,
  output logic                            o_rx_ready,
  input  wire                             i_resp_valid,
  input  wire  [27:0]                     i_resp_data,
  output logic                            o_resp_ready,

  // Target engine side of the queues
  output logic                            o_t_tx_valid,
  output logic [8:0]                      o_t_tx_data,
  output logic                            o_t_tx_perr,
  input  wire                             i_t_tx_ready,
  input  wire                             i_t_tx_flush,
  input  wire                             i_t_rx_valid,
  input  wire  [14:0]                     i_t_rx_data,
  output logic                            o_t_rx_ready,

  // Role enables: the register bits, their hardware loads and the enables of engines and pads
  input  wire                             i_cfg_ctrl_en,
  input  wire                             i_ctrl_active,
  output logic                            o_ctrl_en_we,
  output logic                            o_ctrl_en_wdata,
  output logic                            o_ctrl_run,
  output logic                            o_ctrl_on,
  input  wire                             i_cfg_tgt_en,
  input  wire                             i_tgt_active,
  output logic                            o_tgt_en_we,
  output logic                            o_tgt_en_wdata,
  output logic                            o_tgt_run,
  output logic                            o_tgt_on,

  // Load of the address resolution result
  input  wire                             i_arp_load,
  output logic                            o_arp_we,

  // Protected registers, one word for each register in the order of f_prot_addr
  input  wire  [LPARA_PROT_NUM-1:0][31:0] i_prot_data,

  // Fault injection that acts in this module
  input  wire                             i_inj_que,
  input  wire                             i_inj_reg,
  output logic                            o_done_inj_que,
  output logic                            o_done_inj_reg,

  // Thresholds and DMA
  input  wire  [4:0]                      i_cfg_resp_thr,
  input  wire  [6:0]                      i_cfg_tx_thr,
  input  wire  [6:0]                      i_cfg_rx_thr,
  input  wire  [6:0]                      i_cfg_t_tx_thr,
  input  wire  [6:0]                      i_cfg_t_rx_thr,
  input  wire  [3:0]                      i_cfg_dma_en,
  input  wire  [3:0]                      i_dma_ack,
  output logic [3:0]                      o_dma_req,

  // Events of the engines, of the pad stage and of the APB parity check
  input  wire                             i_ev_resp_err,
  input  wire                             i_ev_arb_lost,
  input  wire                             i_ev_low_to,
  input  wire                             i_ev_ext_to,
  input  wire                             i_ev_rec_done,
  input  wire                             i_ev_rec_fail,
  input  wire                             i_ev_abort_done,
  input  wire                             i_alert_n,
  input  wire  [15:0]                     i_tgt_event,
  input  wire                             i_ev_apb_par,
  input  wire                             i_fsm_err,

  // Interrupt causes: raw bits, enables and injections of the register block, and the set pulses
  input  wire  [13:0]                     i_irq_raw,
  input  wire  [13:0]                     i_irq_en,
  input  wire  [13:0]                     i_irq_inj,
  output logic [13:0]                     o_irq_set,
  output logic [13:0]                     o_irq_sts,
  input  wire  [15:0]                     i_t_irq_raw,
  input  wire  [15:0]                     i_t_irq_en,
  input  wire  [15:0]                     i_t_irq_inj,
  output logic [15:0]                     o_t_irq_set,
  output logic [15:0]                     o_t_irq_sts,
  input  wire  [3:0]                      i_s_irq_raw,
  input  wire  [3:0]                      i_s_irq_en,
  input  wire  [3:0]                      i_s_irq_inj,
  output logic [3:0]                      o_s_irq_set,
  output logic [3:0]                      o_s_irq_sts,

  // Interrupt outputs
  output logic                            o_int_ctrl,
  output logic                            o_int_tgt,
  output logic                            o_int_safe
);

  // Internal signal declarations. The queue order is that of i_que_clr.
  logic [2:0] reg_port_wr;
  logic [2:0] reg_port_rd;
  logic [2:0] reg_port_vld;
  logic w_unused_addr;
  logic reg_cfg_wr;
  logic [5:0][7:0] w_depth;
  logic [5:0][3:0] w_par_mask;
  logic [5:0] w_push_req;
  logic [5:0] w_pop_req;
  logic [5:0] w_push;
  logic [5:0] w_pop;
  logic [5:0] reg_push_dly;
  logic [5:0] reg_pop_dly;
  logic [5:0] w_que_req;
  logic [5:0] reg_que_rd;
  logic [5:0] reg_out_chk;
  logic [5:0] reg_out_perr;
  logic [5:0][31:0] w_push_data;
  logic [5:0][3:0] w_push_par;
  logic [5:0][31:0] reg_push_data;
  logic [5:0][3:0] reg_push_par;
  logic [5:0][31:0] w_que_data;
  logic [5:0][3:0] w_que_par;
  logic [5:0] w_que_empty;
  logic [5:0] w_que_busy;
  logic [5:0] w_clr_req;
  logic [5:0] w_blk;
  logic [5:0] w_que_rst_n;
  logic [5:0] reg_clr_run;
  logic [5:0] reg_clr_pls;
  logic [5:0] w_clr_done;
  logic [5:0] reg_out_vld;
  logic [5:0][31:0] reg_out_data;
  logic [5:0][3:0] reg_out_par;
  logic [5:0] w_out_vld;
  logic [5:0] w_out_perr;
  logic [5:0][7:0] reg_lvl;
  logic [5:0][7:0] w_lvl_nxt;
  logic [5:0][7:0] reg_lvl_add;
  logic [5:0] w_full_nxt;
  logic [5:0] reg_full;
  logic reg_ev_que_par;
  logic [5:0] reg_perr_dly;
  logic reg_ev_ovf;
  logic reg_ev_unf;
  logic reg_ev_cmd_empty;

  logic reg_ctrl_pend;
  logic reg_tgt_pend;
  logic reg_ctrl_val;
  logic reg_tgt_val;
  logic reg_ctrl_load;
  logic reg_tgt_load;
  logic w_reg_par_err;

  logic [4:0] reg_thr_flag;
  logic [3:0] w_dma_flag;
  logic [3:0] reg_dma_req;

  logic reg_alert_n;
  logic [13:0] reg_irq_inj;
  logic [15:0] reg_t_irq_inj;
  logic [3:0] reg_s_irq_inj;
  logic [13:0] w_ev_ctrl;
  logic [15:0] w_ev_tgt;
  logic [3:0] w_ev_safe;
  logic reg_int_ctrl;
  logic reg_int_tgt;
  logic reg_int_safe;

  // Odd parity of a queue word, one bit for each byte in the mask. A mask of one bit gives one
  // parity bit for the whole word.
  function automatic logic [3:0] f_word_par(
    input logic [31:0] i_word,
    input logic [3:0]  i_mask
  );
    f_word_par = {~^i_word[31:24], ~^i_word[23:16], ~^i_word[15:8],
                  (i_mask[1] ? ~^i_word[7:0] : ~^i_word)} & i_mask;
  endfunction

  // Address of each protected register: settings, interrupt enables, timing registers (the
  // indexes LPARA_TM_FIRST to LPARA_TM_LAST), time-outs, target settings and identifier.
  function automatic logic [15:0] f_prot_addr(
    input logic [4:0] i_idx
  );
    case (i_idx)
      5'd0:    f_prot_addr = LPARA_ADR_CONFIG[15:0];
      5'd1:    f_prot_addr = 16'h0014;
      5'd2:    f_prot_addr = 16'h0028;
      5'd3:    f_prot_addr = 16'h002C;
      5'd4:    f_prot_addr = 16'h0030;
      5'd5:    f_prot_addr = 16'h0034;
      5'd6:    f_prot_addr = 16'h0044;
      5'd7:    f_prot_addr = 16'h0054;
      5'd8:    f_prot_addr = 16'h0064;
      5'd9:    f_prot_addr = 16'h0080;
      5'd10:   f_prot_addr = 16'h0084;
      5'd11:   f_prot_addr = 16'h0088;
      5'd12:   f_prot_addr = 16'h008C;
      5'd13:   f_prot_addr = 16'h0090;
      5'd14:   f_prot_addr = 16'h0094;
      5'd15:   f_prot_addr = 16'h0098;
      5'd16:   f_prot_addr = 16'h009C;
      5'd17:   f_prot_addr = 16'h00A0;
      5'd18:   f_prot_addr = 16'h00C8;
      5'd19:   f_prot_addr = 16'h00CC;
      5'd20:   f_prot_addr = 16'h00D0;
      5'd21:   f_prot_addr = 16'h00D8;
      5'd22:   f_prot_addr = LPARA_ADR_T_ADDR[15:0];
      5'd23:   f_prot_addr = 16'h00E4;
      5'd24:   f_prot_addr = 16'h00E8;
      5'd25:   f_prot_addr = 16'h00EC;
      5'd26:   f_prot_addr = LPARA_ADR_ARP[15:0];
      5'd27:   f_prot_addr = 16'h0110;
      5'd28:   f_prot_addr = 16'h0114;
      5'd29:   f_prot_addr = 16'h0118;
      default: f_prot_addr = 16'h011C;
    endcase
  endfunction

  // Depth of each queue and the bytes that carry parity. A queue that is not built has depth 0
  // and is always full.
  assign w_depth[1:0] = (PARA_EN_CTRL != '0) ? {2{PARA_CMD_DEPTH[7:0]}} : '0;
  assign w_depth[3:2] = (PARA_EN_CTRL != '0) ? {2{PARA_DATA_DEPTH[7:0]}} : '0;
  assign w_depth[4]   = (PARA_EN_TGT != '0) ? PARA_T_TX_DEPTH[7:0] : '0;
  assign w_depth[5]   = (PARA_EN_TGT != '0) ? PARA_T_RX_DEPTH[7:0] : '0;
  assign w_par_mask   = {4'b0011, 4'b0001, {4{4'b1111}}};

  // Push and pop requests: software writes commands and transmit data and reads responses and
  // received data; the engines do the opposite.
  assign w_push_req = {i_t_rx_valid, reg_port_wr[2], i_rx_valid, reg_port_wr[1], i_resp_valid,
                       reg_port_wr[0]};

  // Pop requests in the same order.
  assign w_pop_req  = {(reg_port_rd[2] & reg_port_vld[2]), i_t_tx_ready,
                       (reg_port_rd[1] & reg_port_vld[1]), i_tx_ready,
                       (reg_port_rd[0] & reg_port_vld[0]), i_cmd_ready};

  // Words to store, extended with zeros.
  assign w_push_data[0] = i_cmd_wdata;
  assign w_push_data[1] = {4'd0, i_resp_data};
  assign w_push_data[2] = i_tx_wdata;
  assign w_push_data[3] = i_rx_data;
  assign w_push_data[4] = {23'd0, i_t_tx_wdata};
  assign w_push_data[5] = {17'd0, i_t_rx_data};

  // Clear requests: the register bits, and the target transmit queue after a collision at the
  // device default address. A queue takes and gives nothing until its clear is complete.
  assign w_clr_req   = i_que_clr | {1'b0, i_t_tx_flush, 4'd0};
  assign w_blk       = w_clr_req | reg_clr_run;
  assign w_clr_done  = reg_clr_run & ~reg_clr_pls & ~w_que_busy;
  assign w_que_rst_n = ~reg_clr_pls;

  // Accepted transfers. The output stage takes the next word when it is empty or is read.
  assign w_push    = w_push_req & ~reg_full & ~w_blk;
  // Words that may leave the output stage: their parity was checked in the cycle before.
  assign w_out_vld = reg_out_vld & reg_out_chk & ~w_blk;
  assign w_pop     = w_pop_req & w_out_vld;
  // Read of the library queue into the empty output stage. The request is registered, so the read
  // address of the queue starts from a flop.
  assign w_que_req = ~w_que_empty & ~w_blk & ~reg_out_vld & ~reg_que_rd;

  // Common logic of the six queues.
  for (genvar gq = 0; gq < 6; gq++) begin : gen_que
    // Parity: made at the push, checked at the output stage, so the storage and the output stage
    // are both covered. The injection inverts one parity bit of a transmit word.
    if (PARA_DATA_PAR_EN != '0) begin : gen_par
      // Parity of the word that is pushed.
      assign w_push_par[gq] = f_word_par(w_push_data[gq], w_par_mask[gq]) ^
                              {3'd0, (i_inj_que & (gq == 2))};
      // Compare at the output stage.
      assign w_out_perr[gq] = (f_word_par(reg_out_data[gq], w_par_mask[gq]) != reg_out_par[gq]);
    end else begin : gen_no_par
      // Without parity no word is ever wrong.
      assign w_push_par[gq] = '0;
      assign w_out_perr[gq] = 1'b0;
    end

    // Next level, one cycle after the transfer. The word in the output stage counts, so the level
    // never passes the depth. Two pushes into one queue are at least two cycles apart, so the full
    // flag is in time.
    assign w_lvl_nxt[gq]  = w_blk[gq] ? '0 : (reg_lvl[gq] + reg_lvl_add[gq]);

    // Next full flag: it is set by the push into the last free place. A queue of depth 0 is
    // always full.
    always_comb begin : p_com_full
      w_full_nxt[gq] = reg_full[gq];
      casez ({(w_blk[gq] | (w_depth[gq] == '0)), reg_push_dly[gq], reg_pop_dly[gq]})
        3'b1??:  w_full_nxt[gq] = (w_depth[gq] == '0);
        3'b010:  w_full_nxt[gq] = (reg_lvl[gq] == (w_depth[gq] - 1'b1));
        3'b001:  w_full_nxt[gq] = 1'b0;
        default: w_full_nxt[gq] = reg_full[gq];
      endcase
    end

    // Write stage, level, full flag and output stage. A clear empties them.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_out
      if (!i_rst_n_core) begin
        reg_lvl[gq]      <= '0;
        reg_full[gq]     <= 1'b0;
        reg_out_vld[gq]  <= 1'b0;
        reg_out_data[gq] <= '0;
        reg_out_par[gq]  <= '0;
        reg_out_chk[gq]  <= 1'b0;
        reg_out_perr[gq] <= 1'b0;
        reg_que_rd[gq]   <= 1'b0;
        reg_push_dly[gq] <= 1'b0;
        reg_lvl_add[gq] <= '0;
        reg_push_data[gq] <= '0;
        reg_push_par[gq] <= '0;
        reg_pop_dly[gq]  <= 1'b0;
      end else begin
        reg_lvl[gq]      <= w_lvl_nxt[gq];
        reg_full[gq]     <= w_full_nxt[gq];
        reg_out_vld[gq]  <= ~w_blk[gq] & (reg_que_rd[gq] | (reg_out_vld[gq] & ~w_pop[gq]));
        reg_out_chk[gq]  <= reg_out_vld[gq] & ~w_pop[gq];
        reg_out_perr[gq] <= w_out_perr[gq];
        reg_que_rd[gq]   <= w_que_req[gq];
        reg_push_dly[gq] <= w_push[gq];
        reg_lvl_add[gq] <= {{7{w_pop[gq] & ~w_push[gq]}}, (w_push[gq] ^ w_pop[gq])};
        reg_push_data[gq] <= w_push_data[gq];
        reg_push_par[gq] <= w_push_par[gq];
        reg_pop_dly[gq]  <= w_pop[gq];
        if (reg_que_rd[gq]) begin
          reg_out_data[gq] <= w_que_data[gq];
          reg_out_par[gq]  <= w_que_par[gq];
        end
      end
    end

    // Clear: one reset pulse for the queue, then wait until the queue is ready again.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_clr
      if (!i_rst_n_core) begin
        reg_clr_run[gq] <= 1'b0;
        reg_clr_pls[gq] <= 1'b0;
      end else begin
        reg_clr_run[gq] <= w_blk[gq] & ~w_clr_done[gq];
        reg_clr_pls[gq] <= w_clr_req[gq] & ~reg_clr_run[gq];
      end
    end
  end

  // Queues of the controller role.
  if (PARA_EN_CTRL != '0) begin : gen_ctrl_que
    for (genvar gw = 0; gw < 4; gw++) begin : gen_word
      logic [LPARA_WORD_W-1:0] w_word;
      logic [5:0] w_unused_flag;

      // Command and response queue, transmit and receive queue. The level counter makes the full
      // flag, so the flags of the library queue are not used.
      m_vlsit_sfifo_top #(
        .PARA_SFIFO_DEPTH  ((gw < 2) ? PARA_CMD_DEPTH : PARA_DATA_DEPTH),
        .PARA_SFIFO_DATA_W (LPARA_WORD_W)
      ) u_fifo (
        .i_clk_wr      (i_clk_core),
        .i_rst_n_wr    (i_rst_n_core),
        .i_wr_en       (reg_push_dly[gw]),
        .i_wr_data     (LPARA_WORD_W'({reg_push_par[gw], reg_push_data[gw]})),
        .i_full_thr    ('0),
        .o_full        (w_unused_flag[0]),
        .o_full_thr    (w_unused_flag[1]),
        .o_overflow    (w_unused_flag[2]),
        .i_rst_n_sw    (w_que_rst_n[gw]),
        .o_sw_rst_busy (w_que_busy[gw]),
        .i_clk_rd      (i_clk_core),
        .i_rst_n_rd    (i_rst_n_core),
        .i_rd_en       (reg_que_rd[gw]),
        .i_empty_thr   ('0),
        .o_rd_data     (w_word),
        .o_empty       (w_que_empty[gw]),
        .o_empty_thr   (w_unused_flag[3]),
        .o_underflow   (w_unused_flag[4]),
        .o_rd_blk      (w_unused_flag[5])
      );

      // Stored word and its parity.
      assign {w_que_par[gw], w_que_data[gw]} = 36'(w_word);
    end
  end else begin : gen_no_ctrl_que
    // Without the controller role its queues are always empty.
    assign w_que_par[3:0]   = '0;
    assign w_que_data[3:0]  = '0;
    assign w_que_empty[3:0] = '1;
    assign w_que_busy[3:0]  = '0;
  end

  // Queues of the target role.
  if (PARA_EN_TGT != '0) begin : gen_tgt_que
    logic [LPARA_T_TX_W-1:0] w_t_tx_word;
    logic [LPARA_T_RX_W-1:0] w_t_rx_word;
    logic [5:0] w_unused_t_tx;
    logic [5:0] w_unused_t_rx;

    // Target transmit queue: parity bit, last mark and byte.
    m_vlsit_sfifo_top #(
      .PARA_SFIFO_DEPTH  (PARA_T_TX_DEPTH),
      .PARA_SFIFO_DATA_W (LPARA_T_TX_W)
    ) u_fifo_t_tx (
      .i_clk_wr      (i_clk_core),
      .i_rst_n_wr    (i_rst_n_core),
      .i_wr_en       (reg_push_dly[4]),
      .i_wr_data     (LPARA_T_TX_W'({reg_push_par[4][0], reg_push_data[4][8:0]})),
      .i_full_thr    ('0),
      .o_full        (w_unused_t_tx[0]),
      .o_full_thr    (w_unused_t_tx[1]),
      .o_overflow    (w_unused_t_tx[2]),
      .i_rst_n_sw    (w_que_rst_n[4]),
      .o_sw_rst_busy (w_que_busy[4]),
      .i_clk_rd      (i_clk_core),
      .i_rst_n_rd    (i_rst_n_core),
      .i_rd_en       (reg_que_rd[4]),
      .i_empty_thr   ('0),
      .o_rd_data     (w_t_tx_word),
      .o_empty       (w_que_empty[4]),
      .o_empty_thr   (w_unused_t_tx[3]),
      .o_underflow   (w_unused_t_tx[4]),
      .o_rd_blk      (w_unused_t_tx[5])
    );

    // Target receive queue: two parity bits, source, kind and byte.
    m_vlsit_sfifo_top #(
      .PARA_SFIFO_DEPTH  (PARA_T_RX_DEPTH),
      .PARA_SFIFO_DATA_W (LPARA_T_RX_W)
    ) u_fifo_t_rx (
      .i_clk_wr      (i_clk_core),
      .i_rst_n_wr    (i_rst_n_core),
      .i_wr_en       (reg_push_dly[5]),
      .i_wr_data     (LPARA_T_RX_W'({reg_push_par[5][1:0], reg_push_data[5][14:0]})),
      .i_full_thr    ('0),
      .o_full        (w_unused_t_rx[0]),
      .o_full_thr    (w_unused_t_rx[1]),
      .o_overflow    (w_unused_t_rx[2]),
      .i_rst_n_sw    (w_que_rst_n[5]),
      .o_sw_rst_busy (w_que_busy[5]),
      .i_clk_rd      (i_clk_core),
      .i_rst_n_rd    (i_rst_n_core),
      .i_rd_en       (reg_que_rd[5]),
      .i_empty_thr   ('0),
      .o_rd_data     (w_t_rx_word),
      .o_empty       (w_que_empty[5]),
      .o_empty_thr   (w_unused_t_rx[3]),
      .o_underflow   (w_unused_t_rx[4]),
      .o_rd_blk      (w_unused_t_rx[5])
    );

    // Stored words and their parity, extended to the common format.
    assign {w_que_par[4][0], w_que_data[4][8:0]}    = 10'(w_t_tx_word);
    assign {w_que_par[5][1:0], w_que_data[5][14:0]} = 17'(w_t_rx_word);
    assign w_que_par[4][3:1]   = '0;
    assign w_que_par[5][3:2]   = '0;
    assign w_que_data[4][31:9] = '0;
    assign w_que_data[5][31:15] = '0;
  end else begin : gen_no_tgt_que
    // Without the target role its queues are always empty.
    assign w_que_par[5:4]   = '0;
    assign w_que_data[5:4]  = '0;
    assign w_que_empty[5:4] = '1;
    assign w_que_busy[5:4]  = '0;
  end

  // The other address bits have no use here.
  assign w_unused_addr = ^{i_reg_wr_addr[15:9], i_reg_wr_addr[1:0]};

  // Port decoder. The events are used one cycle later, when the written field is visible and the
  // read word has been taken. The valid flags of the read cycle go with them: a word that arrives
  // just after software read an empty queue must stay in the queue. A write is reported only for
  // an existing register and its address is 0 otherwise, so the word address is enough.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_port
    if (!i_rst_n_core) begin
      reg_port_wr <= '0;
      reg_port_rd <= '0;
      reg_port_vld <= '0;
      reg_cfg_wr  <= 1'b0;
    end else begin
      reg_port_wr[0] <= (i_reg_wr_addr[8:2] == LPARA_ADR_CMD[8:2]);
      reg_port_wr[1] <= (i_reg_wr_addr[8:2] == LPARA_ADR_TX[8:2]);
      reg_port_wr[2] <= (i_reg_wr_addr[8:2] == LPARA_ADR_T_TX[8:2]);
      reg_port_rd[0] <= i_reg_rd_en & (i_reg_rd_addr == LPARA_ADR_RESP[15:0]);
      reg_port_rd[1] <= i_reg_rd_en & (i_reg_rd_addr == LPARA_ADR_RX[15:0]);
      reg_port_rd[2] <= i_reg_rd_en & (i_reg_rd_addr == LPARA_ADR_T_RX[15:0]);
      reg_port_vld   <= {w_out_vld[5], w_out_vld[3], w_out_vld[1]};
      reg_cfg_wr     <= (i_reg_wr_addr[8:2] == LPARA_ADR_CONFIG[8:2]);
    end
  end

  // Queue events: a word at the output stage is wrong (once for each word, also when the engine
  // refuses it), software writes a full queue or reads an empty one, and the last command is taken.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_que_ev
    if (!i_rst_n_core) begin
      reg_ev_que_par   <= 1'b0;
      reg_perr_dly     <= '0;
      reg_ev_ovf       <= 1'b0;
      reg_ev_unf       <= 1'b0;
      reg_ev_cmd_empty <= 1'b0;
    end else begin
      reg_ev_que_par   <= |(w_out_vld & reg_out_perr & ~reg_perr_dly);
      reg_perr_dly     <= w_out_vld & reg_out_perr;
      reg_ev_ovf       <= |(reg_port_wr & ~{w_push[4], w_push[2], w_push[0]});
      reg_ev_unf       <= |(reg_port_rd & ~{w_pop[5], w_pop[3], w_pop[1]});
      reg_ev_cmd_empty <= reg_pop_dly[0] & ~reg_push_dly[0] & (reg_lvl[0] == 8'd1);
    end
  end

  // Switch-off of a role: when software writes 0 during a frame, the enable is loaded with 1
  // until the frame has ended, then with 0. A load waits for a cycle without a register write, and
  // the request stays until the load is done.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_pend
    if (!i_rst_n_core) begin
      reg_ctrl_pend <= 1'b0;
      reg_tgt_pend  <= 1'b0;
      reg_ctrl_val  <= 1'b0;
      reg_tgt_val   <= 1'b0;
      reg_ctrl_load <= 1'b0;
      reg_tgt_load  <= 1'b0;
    end else begin
      reg_ctrl_pend <= reg_cfg_wr ? (~i_cfg_ctrl_en & i_ctrl_active) :
                                    (reg_ctrl_pend & (i_ctrl_active | i_cfg_ctrl_en));
      reg_tgt_pend  <= reg_cfg_wr ? (~i_cfg_tgt_en & i_tgt_active) :
                                    (reg_tgt_pend & (i_tgt_active | i_cfg_tgt_en));
      reg_ctrl_val  <= i_ctrl_active;
      reg_tgt_val   <= i_tgt_active;
      reg_ctrl_load <= reg_ctrl_pend & ~reg_cfg_wr & (i_cfg_ctrl_en != i_ctrl_active);
      reg_tgt_load  <= reg_tgt_pend & ~reg_cfg_wr & (i_cfg_tgt_en != i_tgt_active);
    end
  end

  // Hardware loads of the two enables and of the address resolution result.
  assign o_ctrl_en_we    = reg_ctrl_load & ~i_reg_wr_en & ~reg_cfg_wr;
  assign o_tgt_en_we     = reg_tgt_load & ~i_reg_wr_en & ~reg_cfg_wr;
  // Values of the loads, and the enables. An engine finishes its frame with the enable at 0; the
  // pads stay on until then.
  assign o_ctrl_en_wdata = reg_ctrl_val;
  assign o_tgt_en_wdata  = reg_tgt_val;
  assign o_ctrl_run      = i_cfg_ctrl_en & ~reg_ctrl_pend;
  assign o_tgt_run       = i_cfg_tgt_en & ~reg_tgt_pend;
  assign o_ctrl_on       = i_cfg_ctrl_en | i_ctrl_active;
  assign o_tgt_on        = i_cfg_tgt_en | i_tgt_active;
  assign o_arp_we        = i_arp_load & ~i_reg_wr_en;

  // Parity of the protected registers (DP-006).
  if (PARA_DATA_PAR_EN != '0) begin : gen_reg_par
    logic [LPARA_PROT_NUM-1:0] w_upd;
    logic [LPARA_PROT_NUM-1:0] w_flip;
    logic [LPARA_PROT_NUM-1:0] reg_upd;
    logic [LPARA_PROT_NUM-1:0] reg_par;
    logic [LPARA_PROT_NUM-1:0] reg_par_err;
    logic reg_par_any;

    for (genvar gr = 0; gr < LPARA_PROT_NUM; gr++) begin : gen_reg
      // The parity follows a write of software or a load of hardware one cycle later. After the
      // reset one update stores the parity of the reset values.
      assign w_upd[gr]  = ((i_reg_wr_addr[8:2] == 7'(f_prot_addr(gr[4:0]) >> 2))) |
                          ((gr == 0) & (reg_ctrl_load | reg_tgt_load)) |
                          (((gr == 22) | (gr == 26)) & i_arp_load);
      // The injection inverts the parity of the timing registers.
      assign w_flip[gr] = i_inj_reg & (gr >= LPARA_TM_FIRST) & (gr <= LPARA_TM_LAST);

      // Stored parity and the compare flop of this register.
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_reg_par
        if (!i_rst_n_core) begin
          reg_upd[gr]     <= 1'b1;
          reg_par[gr]     <= 1'b0;
          reg_par_err[gr] <= 1'b0;
        end else begin
          reg_upd[gr]     <= w_upd[gr];
          reg_par[gr]     <= reg_upd[gr] ? ~^i_prot_data[gr] : (reg_par[gr] ^ w_flip[gr]);
          reg_par_err[gr] <= ~reg_upd[gr] & (reg_par[gr] == ^i_prot_data[gr]);
        end
      end
    end

    // Second step of the compare: one flag for all registers.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_par_any
      if (!i_rst_n_core)
        reg_par_any <= 1'b0;
      else
        reg_par_any <= |reg_par_err;
    end

    // Result for the interrupt logic.
    assign w_reg_par_err = reg_par_any;
  end else begin : gen_no_reg_par
    // Without parity there is no register error.
    assign w_reg_par_err = 1'b0;
  end

  // Threshold flags: response, transmit, receive, target transmit, target receive. A role that is
  // not built raises no flag.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_thr
    if (!i_rst_n_core)
      reg_thr_flag <= '0;
    else begin
      reg_thr_flag[0] <= (PARA_EN_CTRL != '0) & (reg_lvl[1] > {3'd0, i_cfg_resp_thr});
      reg_thr_flag[1] <= (PARA_EN_CTRL != '0) & (reg_lvl[2] < {1'b0, i_cfg_tx_thr});
      reg_thr_flag[2] <= (PARA_EN_CTRL != '0) & (reg_lvl[3] > {1'b0, i_cfg_rx_thr});
      reg_thr_flag[3] <= (PARA_EN_TGT != '0) & (reg_lvl[4] < {1'b0, i_cfg_t_tx_thr});
      reg_thr_flag[4] <= (PARA_EN_TGT != '0) & (reg_lvl[5] > {1'b0, i_cfg_t_rx_thr});
    end
  end

  // DMA requests in the order of i2c_dma. A request stays until its acknowledge and is 0 for at
  // least one cycle after it.
  assign w_dma_flag = reg_thr_flag[4:1] & i_cfg_dma_en;
  // Request flops of the four channels.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_dma
    if (!i_rst_n_core)
      reg_dma_req <= '0;
    else
      reg_dma_req <= i_cfg_dma_en & ~(reg_dma_req & i_dma_ack) & (reg_dma_req | w_dma_flag);
  end

  // Interrupt causes in the order of the raw registers.
  assign w_ev_ctrl = {i_ev_abort_done, (reg_alert_n & ~i_alert_n), i_ev_rec_fail, i_ev_rec_done,
                      i_ev_ext_to, i_ev_low_to, i_ev_arb_lost, reg_ev_unf, reg_ev_ovf,
                      reg_thr_flag[2:1], reg_ev_cmd_empty, i_ev_resp_err, reg_thr_flag[0]};

  // Causes of the target and of the fault detection.
  assign w_ev_tgt  = i_tgt_event | {12'd0, reg_thr_flag[3], reg_thr_flag[4], 2'd0};
  assign w_ev_safe = {i_fsm_err, reg_ev_que_par, w_reg_par_err, i_ev_apb_par};

  // Set pulses of the raw bits: an event, or the change of an injection bit from 0 to 1.
  assign o_irq_set   = w_ev_ctrl | (i_irq_inj & ~reg_irq_inj);
  assign o_t_irq_set = w_ev_tgt | (i_t_irq_inj & ~reg_t_irq_inj);
  assign o_s_irq_set = w_ev_safe | (i_s_irq_inj & ~reg_s_irq_inj);
  assign o_irq_sts   = i_irq_raw & i_irq_en;
  assign o_t_irq_sts = i_t_irq_raw & i_t_irq_en;
  assign o_s_irq_sts = i_s_irq_raw & i_s_irq_en;

  // Interrupt outputs from flops, and the last values for the edge detection.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_irq
    if (!i_rst_n_core) begin
      reg_alert_n   <= 1'b1;
      reg_irq_inj   <= '0;
      reg_t_irq_inj <= '0;
      reg_s_irq_inj <= '0;
      reg_int_ctrl  <= 1'b0;
      reg_int_tgt   <= 1'b0;
      reg_int_safe  <= 1'b0;
    end else begin
      reg_alert_n   <= i_alert_n;
      reg_irq_inj   <= i_irq_inj;
      reg_t_irq_inj <= i_t_irq_inj;
      reg_s_irq_inj <= i_s_irq_inj;
      reg_int_ctrl  <= |o_irq_sts;
      reg_int_tgt   <= |o_t_irq_sts;
      reg_int_safe  <= |o_s_irq_sts;
    end
  end

  // Software side: an empty queue reads 0.
  assign o_resp_rdata   = {reg_out_data[1][27:4], 1'b1, reg_out_data[1][3:0]} &
                          {29{w_out_vld[1]}};
  // Received words, levels and clears.
  assign o_rx_rdata     = reg_out_data[3] & {32{w_out_vld[3]}};
  assign o_t_rx_rdata   = {1'b1, reg_out_data[5][14:0]} & {16{w_out_vld[5]}};
  assign o_done_que_clr = w_clr_done;
  assign o_que_lvl      = reg_lvl;

  // Engine side.
  assign o_cmd_valid  = w_out_vld[0];
  assign o_cmd_data   = reg_out_data[0];
  assign o_cmd_perr   = reg_out_perr[0];
  assign o_resp_ready = ~reg_full[1] & ~w_blk[1];
  assign o_tx_valid   = w_out_vld[2];
  assign o_tx_data    = reg_out_data[2];
  assign o_tx_perr    = reg_out_perr[2];
  assign o_rx_ready   = ~reg_full[3] & ~w_blk[3];
  assign o_t_tx_valid = w_out_vld[4];
  assign o_t_tx_data  = reg_out_data[4][8:0];
  assign o_t_tx_perr  = reg_out_perr[4];
  assign o_t_rx_ready = ~reg_full[5] & ~w_blk[5];

  // Injection results, DMA requests and interrupts.
  assign o_done_inj_que = i_inj_que & (w_push[2] | (PARA_DATA_PAR_EN == '0));
  assign o_done_inj_reg = i_inj_reg;
  assign o_dma_req      = reg_dma_req;
  assign o_int_ctrl     = reg_int_ctrl;
  assign o_int_tgt      = reg_int_tgt;
  assign o_int_safe     = reg_int_safe;

endmodule

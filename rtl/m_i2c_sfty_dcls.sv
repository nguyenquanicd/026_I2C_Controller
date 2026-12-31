/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : I2C 2.0 delayed lockstep (spec M09), built when PARA_ASIL_TARGET is not 0. The
 *                second copies of the engines, and for ASIL D of the host and pad logic, run two
 *                cycles behind the main copies. The outputs of the main copies are delayed by two
 *                cycles and compared in every cycle.
 *                All ports and all logic are in the core clock; there is no synchronizer and no
 *                clock cell in this module. The reset of the copies comes from the top, two cycles
 *                after the reset of the main copies. The queue memory is not copied.
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, module file M09 and section 10.1.
 */
`timescale 1ns/1ps

module m_i2c_sfty_dcls #(
  // Parameter Description: controller role present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_CTRL = 1,
  // Parameter Description: target role present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_TGT = 1,
  // Parameter Description: High-speed mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_HS = 1,
  // Parameter Description: Ultra Fast-mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_UFM = 1,
  // Parameter Description: wake-up detector present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_WAKE = 1,
  // Parameter Description: who runs the SMBus address resolution.
  // Parameter values: 0 software, 1 hardware; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ARP_HW = 0,
  // Parameter Description: parity of the queue words and of the protected registers.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_DATA_PAR_EN = 1,
  // Parameter Description: number of own address entries.
  // Parameter values: 1 to 4; default is 4.
  // Parameter unit: entry
  parameter logic [31:0] PARA_TGT_ADDR_NUM = 4,
  // Parameter Description: depth of the command queue and of the response queue.
  // Parameter values: 2 to 32, power of two; default is 16.
  // Parameter unit: entry
  parameter logic [31:0] PARA_CMD_DEPTH = 16,
  // Parameter Description: depth of the controller transmit queue and receive queue.
  // Parameter values: 4 to 128, power of two; default is 16.
  // Parameter unit: 32-bit word
  parameter logic [31:0] PARA_DATA_DEPTH = 16,
  // Parameter Description: depth of the target transmit queue.
  // Parameter values: 4 to 128, power of two; default is 64.
  // Parameter unit: byte
  parameter logic [31:0] PARA_T_TX_DEPTH = 64,
  // Parameter Description: depth of the target receive queue.
  // Parameter values: 4 to 128, power of two; default is 64.
  // Parameter unit: byte
  parameter logic [31:0] PARA_T_RX_DEPTH = 64,
  // Parameter Description: safety level; 2 adds the copies of the host and pad logic.
  // Parameter values: 1 (ASIL B) or 2 (ASIL D); default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 1,
  // Bits of all queue words together, as in m_i2c_host.
  localparam logic [31:0] LPARA_PAR_ON = (PARA_DATA_PAR_EN != 0) ? 1 : 0,
  localparam logic [31:0] LPARA_QMEM_W = (4 * (40 + (4 * LPARA_PAR_ON))) + (17 + LPARA_PAR_ON) +
                                         (23 + (2 * LPARA_PAR_ON)),
  // Width of each bus: the ports of the block except clock and reset.
  localparam logic [31:0] LPARA_IN_CMD_W = 128,
  localparam logic [31:0] LPARA_OUT_CMD_W = 114,
  localparam logic [31:0] LPARA_IN_BIT_W = 204,
  localparam logic [31:0] LPARA_OUT_BIT_W = 14,
  localparam logic [31:0] LPARA_IN_TGT_W = 271 + (22 * PARA_TGT_ADDR_NUM),
  localparam logic [31:0] LPARA_OUT_TGT_W = 87,
  localparam logic [31:0] LPARA_IN_HOST_W = 1409 + LPARA_QMEM_W,
  localparam logic [31:0] LPARA_OUT_HOST_W = 354 + LPARA_QMEM_W,
  localparam logic [31:0] LPARA_IN_PAD_W = 82,
  localparam logic [31:0] LPARA_OUT_PAD_W = 23,
  localparam logic [31:0] LPARA_CMP_WAIT = 32'd5
) (
  // Core clock and its reset. The delayed reset is released two cycles later. It comes back as
  // the reset of the copies through the scan multiplexer of the top.
  input  wire                         i_clk_core,
  input  wire                         i_rst_n_core,
  output logic                        o_rst_n_dly,
  input  wire                         i_rst_n_copy,

  // Inputs and outputs of the main engines, in the order of their port lists
  input  wire  [LPARA_IN_CMD_W-1:0]   i_in_cmd,
  input  wire  [LPARA_OUT_CMD_W-1:0]  i_out_cmd,
  input  wire  [LPARA_IN_BIT_W-1:0]   i_in_bit,
  input  wire  [LPARA_OUT_BIT_W-1:0]  i_out_bit,
  input  wire  [LPARA_IN_TGT_W-1:0]   i_in_tgt,
  input  wire  [LPARA_OUT_TGT_W-1:0]  i_out_tgt,

  // Inputs and outputs of the main host logic and of the main pad logic
  input  wire  [LPARA_IN_HOST_W-1:0]  i_in_host,
  input  wire  [LPARA_OUT_HOST_W-1:0] i_out_host,
  input  wire  [LPARA_IN_PAD_W-1:0]   i_in_pad,
  input  wire  [LPARA_OUT_PAD_W-1:0]  i_out_pad,

  // Accepted injections with the selected group, and their done pulses in the order engines, host
  input  wire                         i_inj_dcls_eng,
  input  wire                         i_inj_dcls_host,
  input  wire  [4:0]                  i_inj_chk_sel,
  output logic [1:0]                  o_inj_done,

  // Events, and the group of the first difference in the coding of i2c_sfty_sts.dcls_grp
  output logic                        o_ev_dcls_eng,
  output logic                        o_ev_dcls_host,
  output logic [2:0]                  o_dcls_grp
);

  // Inputs and outputs of the command engine.
  typedef struct packed {
    logic        cmd_valid;
    logic [31:0] cmd_data;
    logic        cmd_perr;
    logic        tx_valid;
    logic [31:0] tx_data;
    logic        tx_perr;
    logic        rx_ready;
    logic        resp_ready;
    logic [7:0]  cmd_code;
    logic [7:0]  tx_code;
    logic [3:0]  que_clr;
    logic        sfty_stop;
    logic        inj_fsm;
    logic        act_abort;
    logic        act_resume;
    logic        act_recover;
    logic        act_rec_low;
    logic        inj_arb;
    logic        inj_nack;
    logic        inj_pec;
    logic        bit_ready;
    logic        bit_done;
    logic        bit_rdata;
    logic [3:0]  bit_err;
    logic        scl_flt;
    logic        sda_flt;
    logic        tick;
    logic        cfg_run;
    logic [1:0]  cfg_speed;
    logic        cfg_start_byte;
    logic [2:0]  cfg_hs_code;
    logic [7:0]  cfg_retry_nack;
    logic [2:0]  cfg_retry_arb;
    logic        cfg_nack_go;
  } cmd_in_type_def;

  typedef struct packed {
    logic        cmd_ready;
    logic        tx_ready;
    logic        rx_valid;
    logic [31:0] rx_data;
    logic        resp_valid;
    logic [27:0] resp_data;
    logic [7:0]  rx_code;
    logic [7:0]  resp_code;
    logic        ev_que_crc;
    logic [2:0]  ev_que_id;
    logic        cmd_active;
    logic        que_wait;
    logic        done_abort;
    logic        done_resume;
    logic        done_recover;
    logic        done_rec_low;
    logic        done_inj_arb;
    logic        done_inj_nack;
    logic        done_inj_pec;
    logic        ev_resp_err;
    logic        ev_arb_lost;
    logic        ev_low_to;
    logic        ev_ext_to;
    logic        ev_rec_done;
    logic        ev_rec_fail;
    logic        fsm_err;
    logic [3:0]  sts_state;
    logic        sts_own;
    logic        ctrl_active;
    logic        bit_valid;
    logic [2:0]  bit_op;
    logic        bit_data;
    logic        bit_hs;
    logic        bit_cancel;
    logic        bit_inj_arb;
  } cmd_out_type_def;

  // Inputs and outputs of the bit engine.
  typedef struct packed {
    logic        bit_valid;
    logic [2:0]  bit_op;
    logic        bit_data;
    logic        bit_hs;
    logic        bit_cancel;
    logic        bit_inj_arb;
    logic        sfty_stop;
    logic        inj_ext;
    logic        inj_fsm;
    logic        scl_flt;
    logic        sda_flt;
    logic        bus_busy;
    logic        low_to;
    logic        tick;
    logic [1:0]  cfg_speed;
    logic [13:0] cfg_high;
    logic [13:0] cfg_low;
    logic [13:0] cfg_sta_su;
    logic [13:0] cfg_sta_hd;
    logic [13:0] cfg_buf;
    logic [13:0] cfg_sto_su;
    logic [11:0] cfg_dat_su;
    logic [11:0] cfg_dat_hd;
    logic [11:0] cfg_hs_high;
    logic [11:0] cfg_hs_low;
    logic [5:0]  cfg_hs_dat_su;
    logic [5:0]  cfg_hs_dat_hd;
    logic [9:0]  cfg_hs_cond;
    logic [15:0] cfg_ext_ctrl;
    logic [15:0] cfg_low_max;
  } bit_in_type_def;

  typedef struct packed {
    logic       bit_ready;
    logic       bit_done;
    logic       bit_rdata;
    logic [3:0] bit_err;
    logic       fsm_err;
    logic       ctrl_scl;
    logic       ctrl_sda;
    logic       ctrl_cs_en;
    logic       ctrl_hs;
    logic       ctrl_rls;
    logic       scl_held;
  } bit_out_type_def;

  // Inputs and outputs of the target engine.
  typedef struct packed {
    logic                              t_tx_valid;
    logic [8:0]                        t_tx_data;
    logic                              t_tx_perr;
    logic                              t_rx_ready;
    logic [7:0]                        t_tx_code;
    logic [1:0]                        que_clr;
    logic                              sfty_stop;
    logic                              inj_ext;
    logic [2:0]                        inj_fsm;
    logic                              act_go;
    logic                              act_ack_val;
    logic                              act_arm;
    logic                              act_alert;
    logic                              inj_pec;
    logic                              arp_load_ack;
    logic                              scl_flt;
    logic                              sda_flt;
    logic                              ev_start;
    logic                              ev_stop;
    logic                              ev_rise;
    logic                              ev_fall;
    logic                              bus_busy;
    logic                              low_to;
    logic                              tick;
    logic                              wake_hold;
    logic [7:0]                        wake_byte;
    logic                              ctrl_active;
    logic                              cfg_run;
    logic                              cfg_ack_addr;
    logic                              cfg_ack_byte;
    logic                              cfg_arp_ack;
    logic                              cfg_rx_full_nack;
    logic                              cfg_tx_empty_ff;
    logic                              cfg_hs_tgt;
    logic                              cfg_gc_en;
    logic                              cfg_host_en;
    logic                              cfg_arp_en;
    logic                              cfg_t_pec;
    logic [8:0]                        cfg_pec_pos;
    logic [6:0]                        cfg_alert_addr;
    logic [11:0]                       cfg_dat_su;
    logic [11:0]                       cfg_dat_hd;
    logic [5:0]                        cfg_hs_dat_su;
    logic [5:0]                        cfg_hs_dat_hd;
    logic [15:0]                       cfg_ext_tgt;
    logic [PARA_TGT_ADDR_NUM-1:0]      cfg_a_en;
    logic [PARA_TGT_ADDR_NUM-1:0]      cfg_a_ten;
    logic [PARA_TGT_ADDR_NUM-1:0][9:0] cfg_a_mask;
    logic [PARA_TGT_ADDR_NUM-1:0][9:0] cfg_a_addr;
    logic                              cfg_dta_en;
    logic [6:0]                        cfg_dta_addr;
    logic [1:0]                        cfg_addr_type;
    logic                              cfg_av;
    logic                              cfg_ar;
    logic [127:0]                      cfg_udid;
  } tgt_in_type_def;

  typedef struct packed {
    logic        t_tx_ready;
    logic        t_tx_flush;
    logic        t_rx_valid;
    logic [14:0] t_rx_data;
    logic [7:0]  t_rx_code;
    logic        ev_que_crc;
    logic        scl_held;
    logic        que_wait;
    logic        done_go;
    logic        done_arm;
    logic        done_alert;
    logic        done_inj_pec;
    logic [15:0] tgt_event;
    logic        fsm_err;
    logic [3:0]  sts_state;
    logic        sts_crc_ok;
    logic        sts_busy;
    logic        sts_ack_hold;
    logic        sts_tx_hold;
    logic [8:0]  sts_cnt;
    logic [1:0]  sts_wake;
    logic        tgt_active;
    logic        arp_load;
    logic        arp_en;
    logic [6:0]  arp_addr;
    logic        arp_av;
    logic        arp_ar;
    logic        tgt_scl;
    logic        tgt_sda;
    logic        tgt_hs;
    logic        alert_req;
    logic        wake_arm;
    logic        clk_core_idle;
  } tgt_out_type_def;

  // Inputs and outputs of the host logic.
  typedef struct packed {
    logic                     reg_wr_en;
    logic [15:0]              reg_wr_addr;
    logic                     reg_rd_en;
    logic [15:0]              reg_rd_addr;
    logic [31:0]              cmd_wdata;
    logic [31:0]              tx_wdata;
    logic [8:0]               t_tx_wdata;
    logic [5:0]               que_clr;
    logic                     cmd_ready;
    logic                     tx_ready;
    logic                     rx_valid;
    logic [31:0]              rx_data;
    logic                     resp_valid;
    logic [27:0]              resp_data;
    logic                     t_tx_ready;
    logic                     t_tx_flush;
    logic                     t_rx_valid;
    logic [14:0]              t_rx_data;
    logic [7:0]               resp_code;
    logic [7:0]               rx_code;
    logic [7:0]               t_rx_code;
    logic                     inj_que_crc;
    logic [2:0]               inj_que_sel;
    logic [4:0]               inj_chk_sel;
    logic                     inj_open;
    logic [LPARA_QMEM_W+11:0] qmem_rd;
    logic                     cfg_ctrl_en;
    logic                     ctrl_active;
    logic                     cfg_tgt_en;
    logic                     tgt_active;
    logic                     arp_load;
    logic [30:0][31:0]        prot_data;
    logic                     inj_que;
    logic                     inj_reg;
    logic [4:0]               cfg_resp_thr;
    logic [6:0]               cfg_tx_thr;
    logic [6:0]               cfg_rx_thr;
    logic [6:0]               cfg_t_tx_thr;
    logic [6:0]               cfg_t_rx_thr;
    logic [3:0]               cfg_dma_en;
    logic [3:0]               dma_ack;
    logic                     ev_resp_err;
    logic                     ev_arb_lost;
    logic                     ev_low_to;
    logic                     ev_ext_to;
    logic                     ev_rec_done;
    logic                     ev_rec_fail;
    logic                     ev_abort_done;
    logic                     alert_n;
    logic [15:0]              tgt_event;
    logic                     ev_apb_par;
    logic                     fsm_err;
    logic [13:0]              irq_raw;
    logic [13:0]              irq_en;
    logic [13:0]              irq_inj;
    logic [15:0]              t_irq_raw;
    logic [15:0]              t_irq_en;
    logic [15:0]              t_irq_inj;
    logic [3:0]               s_irq_raw;
    logic [3:0]               s_irq_en;
    logic [3:0]               s_irq_inj;
  } host_in_type_def;

  typedef struct packed {
    logic [28:0]              resp_rdata;
    logic [31:0]              rx_rdata;
    logic [15:0]              t_rx_rdata;
    logic [5:0]               done_que_clr;
    logic [5:0][7:0]          que_lvl;
    logic                     cmd_valid;
    logic [31:0]              cmd_data;
    logic                     cmd_perr;
    logic                     tx_valid;
    logic [31:0]              tx_data;
    logic                     tx_perr;
    logic                     rx_ready;
    logic                     resp_ready;
    logic                     t_tx_valid;
    logic [8:0]               t_tx_data;
    logic                     t_tx_perr;
    logic                     t_rx_ready;
    logic [7:0]               cmd_code;
    logic [7:0]               tx_code;
    logic [7:0]               t_tx_code;
    logic [5:0]               que_clr;
    logic                     ev_que_crc;
    logic [2:0]               ev_que_id;
    logic [1:0]               ev_par;
    logic                     inj_que_done;
    logic [LPARA_QMEM_W+17:0] qmem_wr;
    logic                     ctrl_en_we;
    logic                     ctrl_en_wdata;
    logic                     ctrl_run;
    logic                     ctrl_on;
    logic                     tgt_en_we;
    logic                     tgt_en_wdata;
    logic                     tgt_run;
    logic                     tgt_on;
    logic                     arp_we;
    logic                     done_inj_que;
    logic                     done_inj_reg;
    logic [3:0]               dma_req;
    logic [13:0]              irq_set;
    logic [13:0]              irq_sts;
    logic [15:0]              t_irq_set;
    logic [15:0]              t_irq_sts;
    logic [3:0]               s_irq_set;
    logic [3:0]               s_irq_sts;
    logic                     int_ctrl;
    logic                     int_tgt;
    logic                     int_safe;
  } host_out_type_def;

  // Inputs and outputs of the pad logic.
  typedef struct packed {
    logic        ctrl_scl;
    logic        ctrl_sda;
    logic        ctrl_cs_en;
    logic        ctrl_hs;
    logic        ctrl_rls;
    logic        tgt_scl;
    logic        tgt_sda;
    logic        tgt_hs;
    logic        alert_req;
    logic        cfg_ctrl_en;
    logic        cfg_tgt_en;
    logic [1:0]  cfg_speed;
    logic        cfg_loop_en;
    logic        cfg_smb_free;
    logic        cfg_filt_an;
    logic [5:0]  cfg_fs_flt;
    logic [5:0]  cfg_hs_flt;
    logic [13:0] cfg_buf;
    logic [9:0]  cfg_tick;
    logic [15:0] cfg_low_max;
    logic [7:0]  cfg_idle;
    logic        inj_scl;
    logic        safe_state;
    logic        inj_open;
    logic        scl_sync;
    logic        sda_sync;
    logic        alert_n_sync;
  } pad_in_type_def;

  typedef struct packed {
    logic       scl_flt;
    logic       sda_flt;
    logic       ev_start;
    logic       ev_stop;
    logic       ev_rise;
    logic       ev_fall;
    logic       bus_busy;
    logic       low_to;
    logic       tick;
    logic [3:0] sts_pad;
    logic       pad_scl;
    logic       scl_oe;
    logic       pad_scl_cs_en;
    logic       pad_sda;
    logic       sda_oe;
    logic [1:0] pad_drv_sel;
    logic [1:0] pad_flt_sel;
    logic       pad_alert_oe;
  } pad_out_type_def;

  // Internal signal declarations. Group order: command, bit, target, host, pad
  logic [2:0] reg_wait_cnt;
  logic reg_cmp_on;
  logic [1:0] reg_rst_n_dly;
  logic reg_inj_eng_dly;
  logic w_inj_eng_pls;
  logic [2:0] w_inj_grp;
  logic w_inj_host_pls;
  logic [4:0] w_grp_bad;
  logic [4:0] reg_grp_err;

  // Reset of the copies: late by exactly the two cycles by which their inputs are delayed. The
  // reset of this module is already released with this clock, so plain flops are enough.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_rst_dly
    if (!i_rst_n_core)
      reg_rst_n_dly <= '0;
    else
      reg_rst_n_dly <= {reg_rst_n_dly[0], 1'b1};
  end
  assign o_rst_n_dly = reg_rst_n_dly[1];

  // The compare starts when the copies have left the reset and the flops of the delays and of the
  // differences hold valid data.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_wait
    if (!i_rst_n_core) begin
      reg_wait_cnt <= '0;
      reg_cmp_on   <= 1'b0;
    end else begin
      reg_wait_cnt <= reg_cmp_on ? reg_wait_cnt : (reg_wait_cnt + 1'b1);
      reg_cmp_on   <= reg_cmp_on | (reg_wait_cnt == (LPARA_CMP_WAIT[2:0] - 1'b1));
    end
  end

  // Copies of the two controller engines.
  if (PARA_EN_CTRL != '0) begin : gen_ctrl
    cmd_in_type_def reg_in_cmd_d1;
    cmd_in_type_def reg_in_cmd_d2;
    cmd_out_type_def reg_out_cmd_d1;
    cmd_out_type_def reg_out_cmd_d2;
    cmd_out_type_def w_cp_cmd;
    cmd_out_type_def w_df_cmd;
    localparam logic [31:0] LPARA_DF_CMD_W = (LPARA_OUT_CMD_W + 3) / 4;
    logic [(4*LPARA_DF_CMD_W)-1:0] w_ex_cmd;
    logic [LPARA_DF_CMD_W-1:0] reg_df_cmd;
    bit_in_type_def reg_in_bit_d1;
    bit_in_type_def reg_in_bit_d2;
    bit_out_type_def reg_out_bit_d1;
    bit_out_type_def reg_out_bit_d2;
    bit_out_type_def w_cp_bit;
    bit_out_type_def w_df_bit;
    localparam logic [31:0] LPARA_DF_BIT_W = (LPARA_OUT_BIT_W + 3) / 4;
    logic [(4*LPARA_DF_BIT_W)-1:0] w_ex_bit;
    logic [LPARA_DF_BIT_W-1:0] reg_df_bit;

    // Two cycles of delay for the inputs and the outputs of the main copy of the command engine.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_cmd
      if (!i_rst_n_core) begin
        reg_in_cmd_d1  <= '0;
        reg_in_cmd_d2  <= '0;
        reg_out_cmd_d1 <= '0;
        reg_out_cmd_d2 <= '0;
      end else begin
        reg_in_cmd_d1  <= i_in_cmd;
        reg_in_cmd_d2  <= reg_in_cmd_d1;
        reg_out_cmd_d1 <= i_out_cmd;
        reg_out_cmd_d2 <= reg_out_cmd_d1;
      end
    end

    // Second copy of the command engine.
    m_i2c_ctrl_cmd #(
      .PARA_EN_HS       (PARA_EN_HS),
      .PARA_EN_UFM      (PARA_EN_UFM),
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
    ) u_copy_cmd (
      .i_clk_core       (i_clk_core),
      .i_rst_n_core     (i_rst_n_copy),
      .i_cmd_valid      (reg_in_cmd_d2.cmd_valid),
      .i_cmd_data       (reg_in_cmd_d2.cmd_data),
      .i_cmd_perr       (reg_in_cmd_d2.cmd_perr),
      .o_cmd_ready      (w_cp_cmd.cmd_ready),
      .i_tx_valid       (reg_in_cmd_d2.tx_valid),
      .i_tx_data        (reg_in_cmd_d2.tx_data),
      .i_tx_perr        (reg_in_cmd_d2.tx_perr),
      .o_tx_ready       (w_cp_cmd.tx_ready),
      .o_rx_valid       (w_cp_cmd.rx_valid),
      .o_rx_data        (w_cp_cmd.rx_data),
      .i_rx_ready       (reg_in_cmd_d2.rx_ready),
      .o_resp_valid     (w_cp_cmd.resp_valid),
      .o_resp_data      (w_cp_cmd.resp_data),
      .i_resp_ready     (reg_in_cmd_d2.resp_ready),
      .i_cmd_code       (reg_in_cmd_d2.cmd_code),
      .i_tx_code        (reg_in_cmd_d2.tx_code),
      .o_rx_code        (w_cp_cmd.rx_code),
      .o_resp_code      (w_cp_cmd.resp_code),
      .i_que_clr        (reg_in_cmd_d2.que_clr),
      .o_ev_que_crc     (w_cp_cmd.ev_que_crc),
      .o_ev_que_id      (w_cp_cmd.ev_que_id),
      .i_sfty_stop      (reg_in_cmd_d2.sfty_stop),
      .i_inj_fsm        (reg_in_cmd_d2.inj_fsm),
      .o_cmd_active     (w_cp_cmd.cmd_active),
      .o_que_wait       (w_cp_cmd.que_wait),
      .i_act_abort      (reg_in_cmd_d2.act_abort),
      .i_act_resume     (reg_in_cmd_d2.act_resume),
      .i_act_recover    (reg_in_cmd_d2.act_recover),
      .i_act_rec_low    (reg_in_cmd_d2.act_rec_low),
      .o_done_abort     (w_cp_cmd.done_abort),
      .o_done_resume    (w_cp_cmd.done_resume),
      .o_done_recover   (w_cp_cmd.done_recover),
      .o_done_rec_low   (w_cp_cmd.done_rec_low),
      .i_inj_arb        (reg_in_cmd_d2.inj_arb),
      .i_inj_nack       (reg_in_cmd_d2.inj_nack),
      .i_inj_pec        (reg_in_cmd_d2.inj_pec),
      .o_done_inj_arb   (w_cp_cmd.done_inj_arb),
      .o_done_inj_nack  (w_cp_cmd.done_inj_nack),
      .o_done_inj_pec   (w_cp_cmd.done_inj_pec),
      .o_ev_resp_err    (w_cp_cmd.ev_resp_err),
      .o_ev_arb_lost    (w_cp_cmd.ev_arb_lost),
      .o_ev_low_to      (w_cp_cmd.ev_low_to),
      .o_ev_ext_to      (w_cp_cmd.ev_ext_to),
      .o_ev_rec_done    (w_cp_cmd.ev_rec_done),
      .o_ev_rec_fail    (w_cp_cmd.ev_rec_fail),
      .o_fsm_err        (w_cp_cmd.fsm_err),
      .o_sts_state      (w_cp_cmd.sts_state),
      .o_sts_own        (w_cp_cmd.sts_own),
      .o_ctrl_active    (w_cp_cmd.ctrl_active),
      .o_bit_valid      (w_cp_cmd.bit_valid),
      .o_bit_op         (w_cp_cmd.bit_op),
      .o_bit_data       (w_cp_cmd.bit_data),
      .o_bit_hs         (w_cp_cmd.bit_hs),
      .o_bit_cancel     (w_cp_cmd.bit_cancel),
      .o_bit_inj_arb    (w_cp_cmd.bit_inj_arb),
      .i_bit_ready      (reg_in_cmd_d2.bit_ready),
      .i_bit_done       (reg_in_cmd_d2.bit_done),
      .i_bit_rdata      (reg_in_cmd_d2.bit_rdata),
      .i_bit_err        (reg_in_cmd_d2.bit_err),
      .i_scl_flt        (reg_in_cmd_d2.scl_flt),
      .i_sda_flt        (reg_in_cmd_d2.sda_flt),
      .i_tick           (reg_in_cmd_d2.tick),
      .i_cfg_run        (reg_in_cmd_d2.cfg_run),
      .i_cfg_speed      (reg_in_cmd_d2.cfg_speed),
      .i_cfg_start_byte (reg_in_cmd_d2.cfg_start_byte),
      .i_cfg_hs_code    (reg_in_cmd_d2.cfg_hs_code),
      .i_cfg_retry_nack (reg_in_cmd_d2.cfg_retry_nack),
      .i_cfg_retry_arb  (reg_in_cmd_d2.cfg_retry_arb),
      .i_cfg_nack_go    (reg_in_cmd_d2.cfg_nack_go)
    );

    // Two cycles of delay for the inputs and the outputs of the main copy of the bit engine.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_bit
      if (!i_rst_n_core) begin
        reg_in_bit_d1  <= '0;
        reg_in_bit_d2  <= '0;
        reg_out_bit_d1 <= '0;
        reg_out_bit_d2 <= '0;
      end else begin
        reg_in_bit_d1  <= i_in_bit;
        reg_in_bit_d2  <= reg_in_bit_d1;
        reg_out_bit_d1 <= i_out_bit;
        reg_out_bit_d2 <= reg_out_bit_d1;
      end
    end

    // Second copy of the bit engine.
    m_i2c_ctrl_bit #(
      .PARA_EN_HS       (PARA_EN_HS),
      .PARA_EN_UFM      (PARA_EN_UFM),
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
    ) u_copy_bit (
      .i_clk_core      (i_clk_core),
      .i_rst_n_core    (i_rst_n_copy),
      .i_bit_valid     (reg_in_bit_d2.bit_valid),
      .i_bit_op        (reg_in_bit_d2.bit_op),
      .i_bit_data      (reg_in_bit_d2.bit_data),
      .i_bit_hs        (reg_in_bit_d2.bit_hs),
      .i_bit_cancel    (reg_in_bit_d2.bit_cancel),
      .i_bit_inj_arb   (reg_in_bit_d2.bit_inj_arb),
      .o_bit_ready     (w_cp_bit.bit_ready),
      .o_bit_done      (w_cp_bit.bit_done),
      .o_bit_rdata     (w_cp_bit.bit_rdata),
      .o_bit_err       (w_cp_bit.bit_err),
      .o_fsm_err       (w_cp_bit.fsm_err),
      .o_ctrl_scl      (w_cp_bit.ctrl_scl),
      .o_ctrl_sda      (w_cp_bit.ctrl_sda),
      .o_ctrl_cs_en    (w_cp_bit.ctrl_cs_en),
      .o_ctrl_hs       (w_cp_bit.ctrl_hs),
      .o_ctrl_rls      (w_cp_bit.ctrl_rls),
      .i_sfty_stop     (reg_in_bit_d2.sfty_stop),
      .o_scl_held      (w_cp_bit.scl_held),
      .i_inj_ext       (reg_in_bit_d2.inj_ext),
      .i_inj_fsm       (reg_in_bit_d2.inj_fsm),
      .i_scl_flt       (reg_in_bit_d2.scl_flt),
      .i_sda_flt       (reg_in_bit_d2.sda_flt),
      .i_bus_busy      (reg_in_bit_d2.bus_busy),
      .i_low_to        (reg_in_bit_d2.low_to),
      .i_tick          (reg_in_bit_d2.tick),
      .i_cfg_speed     (reg_in_bit_d2.cfg_speed),
      .i_cfg_high      (reg_in_bit_d2.cfg_high),
      .i_cfg_low       (reg_in_bit_d2.cfg_low),
      .i_cfg_sta_su    (reg_in_bit_d2.cfg_sta_su),
      .i_cfg_sta_hd    (reg_in_bit_d2.cfg_sta_hd),
      .i_cfg_buf       (reg_in_bit_d2.cfg_buf),
      .i_cfg_sto_su    (reg_in_bit_d2.cfg_sto_su),
      .i_cfg_dat_su    (reg_in_bit_d2.cfg_dat_su),
      .i_cfg_dat_hd    (reg_in_bit_d2.cfg_dat_hd),
      .i_cfg_hs_high   (reg_in_bit_d2.cfg_hs_high),
      .i_cfg_hs_low    (reg_in_bit_d2.cfg_hs_low),
      .i_cfg_hs_dat_su (reg_in_bit_d2.cfg_hs_dat_su),
      .i_cfg_hs_dat_hd (reg_in_bit_d2.cfg_hs_dat_hd),
      .i_cfg_hs_cond   (reg_in_bit_d2.cfg_hs_cond),
      .i_cfg_ext_ctrl  (reg_in_bit_d2.cfg_ext_ctrl),
      .i_cfg_low_max   (reg_in_bit_d2.cfg_low_max)
    );

    // Difference of the two copies.
    assign w_df_cmd = reg_out_cmd_d2 ^ w_cp_cmd;
    // Difference of the two copies.
    assign w_df_bit = reg_out_bit_d2 ^ w_cp_bit;
    // Compared bits, filled up with 0 to a multiple of four.
    assign w_ex_cmd = (4*LPARA_DF_CMD_W)'(w_df_cmd ^
                                   {{(LPARA_OUT_CMD_W-1){1'b0}}, w_inj_grp[0]});

    // One flop for four compared bits, so that the logic behind the copy stays short.
    for (genvar gd = 0; gd < LPARA_DF_CMD_W; gd++) begin : gen_df_cmd
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_df
        if (!i_rst_n_core)
          reg_df_cmd[gd] <= 1'b0;
        else
          reg_df_cmd[gd] <= |w_ex_cmd[(4*gd)+:4];
      end
    end
    // Compared bits, filled up with 0 to a multiple of four.
    assign w_ex_bit = (4*LPARA_DF_BIT_W)'(w_df_bit ^
                                   {{(LPARA_OUT_BIT_W-1){1'b0}}, w_inj_grp[1]});

    // One flop for four compared bits, so that the logic behind the copy stays short.
    for (genvar gd = 0; gd < LPARA_DF_BIT_W; gd++) begin : gen_df_bit
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_df
        if (!i_rst_n_core)
          reg_df_bit[gd] <= 1'b0;
        else
          reg_df_bit[gd] <= |w_ex_bit[(4*gd)+:4];
      end
    end
    // Any difference of the two engines. The injection inverts one compared bit of the command
    // engine.
    assign w_grp_bad[0] = |reg_df_cmd;
    assign w_grp_bad[1] = |reg_df_bit;
  end else begin : gen_no_ctrl
    logic w_unused_ctrl;

    // No engine and no compare.
    assign w_unused_ctrl  = ^{i_in_cmd, i_out_cmd, i_in_bit, i_out_bit, w_inj_grp[1:0]};
    assign w_grp_bad[1:0] = '0;
  end

  // Copy of the target engine.
  if (PARA_EN_TGT != '0) begin : gen_tgt
    tgt_in_type_def reg_in_tgt_d1;
    tgt_in_type_def reg_in_tgt_d2;
    tgt_out_type_def reg_out_tgt_d1;
    tgt_out_type_def reg_out_tgt_d2;
    tgt_out_type_def w_cp_tgt;
    tgt_out_type_def w_df_tgt;
    localparam logic [31:0] LPARA_DF_TGT_W = (LPARA_OUT_TGT_W + 3) / 4;
    logic [(4*LPARA_DF_TGT_W)-1:0] w_ex_tgt;
    logic [LPARA_DF_TGT_W-1:0] reg_df_tgt;

    // Two cycles of delay for the inputs and the outputs of the main copy of the target engine.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_tgt
      if (!i_rst_n_core) begin
        reg_in_tgt_d1  <= '0;
        reg_in_tgt_d2  <= '0;
        reg_out_tgt_d1 <= '0;
        reg_out_tgt_d2 <= '0;
      end else begin
        reg_in_tgt_d1  <= i_in_tgt;
        reg_in_tgt_d2  <= reg_in_tgt_d1;
        reg_out_tgt_d1 <= i_out_tgt;
        reg_out_tgt_d2 <= reg_out_tgt_d1;
      end
    end

    // Second copy of the target engine.
    m_i2c_tgt #(
      .PARA_EN_HS        (PARA_EN_HS),
      .PARA_EN_WAKE      (PARA_EN_WAKE),
      .PARA_ARP_HW       (PARA_ARP_HW),
      .PARA_TGT_ADDR_NUM (PARA_TGT_ADDR_NUM),
      .PARA_ASIL_TARGET  (PARA_ASIL_TARGET)
    ) u_copy_tgt (
      .i_clk_core         (i_clk_core),
      .i_rst_n_core       (i_rst_n_copy),
      .i_t_tx_valid       (reg_in_tgt_d2.t_tx_valid),
      .i_t_tx_data        (reg_in_tgt_d2.t_tx_data),
      .i_t_tx_perr        (reg_in_tgt_d2.t_tx_perr),
      .o_t_tx_ready       (w_cp_tgt.t_tx_ready),
      .o_t_tx_flush       (w_cp_tgt.t_tx_flush),
      .o_t_rx_valid       (w_cp_tgt.t_rx_valid),
      .o_t_rx_data        (w_cp_tgt.t_rx_data),
      .i_t_rx_ready       (reg_in_tgt_d2.t_rx_ready),
      .i_t_tx_code        (reg_in_tgt_d2.t_tx_code),
      .o_t_rx_code        (w_cp_tgt.t_rx_code),
      .i_que_clr          (reg_in_tgt_d2.que_clr),
      .o_ev_que_crc       (w_cp_tgt.ev_que_crc),
      .i_sfty_stop        (reg_in_tgt_d2.sfty_stop),
      .o_scl_held         (w_cp_tgt.scl_held),
      .i_inj_ext          (reg_in_tgt_d2.inj_ext),
      .i_inj_fsm          (reg_in_tgt_d2.inj_fsm),
      .o_que_wait         (w_cp_tgt.que_wait),
      .i_act_go           (reg_in_tgt_d2.act_go),
      .i_act_ack_val      (reg_in_tgt_d2.act_ack_val),
      .i_act_arm          (reg_in_tgt_d2.act_arm),
      .i_act_alert        (reg_in_tgt_d2.act_alert),
      .i_inj_pec          (reg_in_tgt_d2.inj_pec),
      .o_done_go          (w_cp_tgt.done_go),
      .o_done_arm         (w_cp_tgt.done_arm),
      .o_done_alert       (w_cp_tgt.done_alert),
      .o_done_inj_pec     (w_cp_tgt.done_inj_pec),
      .o_tgt_event        (w_cp_tgt.tgt_event),
      .o_fsm_err          (w_cp_tgt.fsm_err),
      .o_sts_state        (w_cp_tgt.sts_state),
      .o_sts_crc_ok       (w_cp_tgt.sts_crc_ok),
      .o_sts_busy         (w_cp_tgt.sts_busy),
      .o_sts_ack_hold     (w_cp_tgt.sts_ack_hold),
      .o_sts_tx_hold      (w_cp_tgt.sts_tx_hold),
      .o_sts_cnt          (w_cp_tgt.sts_cnt),
      .o_sts_wake         (w_cp_tgt.sts_wake),
      .o_tgt_active       (w_cp_tgt.tgt_active),
      .o_arp_load         (w_cp_tgt.arp_load),
      .o_arp_en           (w_cp_tgt.arp_en),
      .o_arp_addr         (w_cp_tgt.arp_addr),
      .o_arp_av           (w_cp_tgt.arp_av),
      .o_arp_ar           (w_cp_tgt.arp_ar),
      .i_arp_load_ack     (reg_in_tgt_d2.arp_load_ack),
      .o_tgt_scl          (w_cp_tgt.tgt_scl),
      .o_tgt_sda          (w_cp_tgt.tgt_sda),
      .o_tgt_hs           (w_cp_tgt.tgt_hs),
      .o_alert_req        (w_cp_tgt.alert_req),
      .i_scl_flt          (reg_in_tgt_d2.scl_flt),
      .i_sda_flt          (reg_in_tgt_d2.sda_flt),
      .i_ev_start         (reg_in_tgt_d2.ev_start),
      .i_ev_stop          (reg_in_tgt_d2.ev_stop),
      .i_ev_rise          (reg_in_tgt_d2.ev_rise),
      .i_ev_fall          (reg_in_tgt_d2.ev_fall),
      .i_bus_busy         (reg_in_tgt_d2.bus_busy),
      .i_low_to           (reg_in_tgt_d2.low_to),
      .i_tick             (reg_in_tgt_d2.tick),
      .o_wake_arm         (w_cp_tgt.wake_arm),
      .i_wake_hold        (reg_in_tgt_d2.wake_hold),
      .i_wake_byte        (reg_in_tgt_d2.wake_byte),
      .i_ctrl_active      (reg_in_tgt_d2.ctrl_active),
      .o_clk_core_idle    (w_cp_tgt.clk_core_idle),
      .i_cfg_run          (reg_in_tgt_d2.cfg_run),
      .i_cfg_ack_addr     (reg_in_tgt_d2.cfg_ack_addr),
      .i_cfg_ack_byte     (reg_in_tgt_d2.cfg_ack_byte),
      .i_cfg_arp_ack      (reg_in_tgt_d2.cfg_arp_ack),
      .i_cfg_rx_full_nack (reg_in_tgt_d2.cfg_rx_full_nack),
      .i_cfg_tx_empty_ff  (reg_in_tgt_d2.cfg_tx_empty_ff),
      .i_cfg_hs_tgt       (reg_in_tgt_d2.cfg_hs_tgt),
      .i_cfg_gc_en        (reg_in_tgt_d2.cfg_gc_en),
      .i_cfg_host_en      (reg_in_tgt_d2.cfg_host_en),
      .i_cfg_arp_en       (reg_in_tgt_d2.cfg_arp_en),
      .i_cfg_t_pec        (reg_in_tgt_d2.cfg_t_pec),
      .i_cfg_pec_pos      (reg_in_tgt_d2.cfg_pec_pos),
      .i_cfg_alert_addr   (reg_in_tgt_d2.cfg_alert_addr),
      .i_cfg_dat_su       (reg_in_tgt_d2.cfg_dat_su),
      .i_cfg_dat_hd       (reg_in_tgt_d2.cfg_dat_hd),
      .i_cfg_hs_dat_su    (reg_in_tgt_d2.cfg_hs_dat_su),
      .i_cfg_hs_dat_hd    (reg_in_tgt_d2.cfg_hs_dat_hd),
      .i_cfg_ext_tgt      (reg_in_tgt_d2.cfg_ext_tgt),
      .i_cfg_a_en         (reg_in_tgt_d2.cfg_a_en),
      .i_cfg_a_ten        (reg_in_tgt_d2.cfg_a_ten),
      .i_cfg_a_mask       (reg_in_tgt_d2.cfg_a_mask),
      .i_cfg_a_addr       (reg_in_tgt_d2.cfg_a_addr),
      .i_cfg_dta_en       (reg_in_tgt_d2.cfg_dta_en),
      .i_cfg_dta_addr     (reg_in_tgt_d2.cfg_dta_addr),
      .i_cfg_addr_type    (reg_in_tgt_d2.cfg_addr_type),
      .i_cfg_av           (reg_in_tgt_d2.cfg_av),
      .i_cfg_ar           (reg_in_tgt_d2.cfg_ar),
      .i_cfg_udid         (reg_in_tgt_d2.cfg_udid)
    );

    // Difference of the two copies.
    assign w_df_tgt = reg_out_tgt_d2 ^ w_cp_tgt;
    // Compared bits, filled up with 0 to a multiple of four.
    assign w_ex_tgt = (4*LPARA_DF_TGT_W)'(w_df_tgt ^
                                   {{(LPARA_OUT_TGT_W-1){1'b0}}, w_inj_grp[2]});

    // One flop for four compared bits, so that the logic behind the copy stays short.
    for (genvar gd = 0; gd < LPARA_DF_TGT_W; gd++) begin : gen_df_tgt
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_df
        if (!i_rst_n_core)
          reg_df_tgt[gd] <= 1'b0;
        else
          reg_df_tgt[gd] <= |w_ex_tgt[(4*gd)+:4];
      end
    end
    // Any difference.
    assign w_grp_bad[2] = |reg_df_tgt;
  end else begin : gen_no_tgt
    logic w_unused_tgt;

    // No engine and no compare.
    assign w_unused_tgt = ^{i_in_tgt, i_out_tgt, w_inj_grp[2]};
    assign w_grp_bad[2] = 1'b0;
  end

  // Copies of the host logic and of the pad logic (ASIL D).
  if (PARA_ASIL_TARGET > 1) begin : gen_host
    host_in_type_def reg_in_host_d1;
    host_in_type_def reg_in_host_d2;
    host_out_type_def reg_out_host_d1;
    host_out_type_def reg_out_host_d2;
    host_out_type_def w_cp_host;
    host_out_type_def w_df_host;
    localparam logic [31:0] LPARA_DF_HOST_W = (LPARA_OUT_HOST_W + 3) / 4;
    logic [(4*LPARA_DF_HOST_W)-1:0] w_ex_host;
    logic [LPARA_DF_HOST_W-1:0] reg_df_host;
    pad_in_type_def reg_in_pad_d1;
    pad_in_type_def reg_in_pad_d2;
    pad_out_type_def reg_out_pad_d1;
    pad_out_type_def reg_out_pad_d2;
    pad_out_type_def w_cp_pad;
    pad_out_type_def w_df_pad;
    localparam logic [31:0] LPARA_DF_PAD_W = (LPARA_OUT_PAD_W + 3) / 4;
    logic [(4*LPARA_DF_PAD_W)-1:0] w_ex_pad;
    logic [LPARA_DF_PAD_W-1:0] reg_df_pad;
    logic [LPARA_QMEM_W+11:0] w_unused_qmem;
    logic w_unused_scan;
    logic reg_inj_host_dly;

    // Two cycles of delay for the inputs and the outputs of the main copy of the host logic.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_host
      if (!i_rst_n_core) begin
        reg_in_host_d1  <= '0;
        reg_in_host_d2  <= '0;
        reg_out_host_d1 <= '0;
        reg_out_host_d2 <= '0;
      end else begin
        reg_in_host_d1  <= i_in_host;
        reg_in_host_d2  <= reg_in_host_d1;
        reg_out_host_d1 <= i_out_host;
        reg_out_host_d2 <= reg_out_host_d1;
      end
    end

    // Second copy of the host logic.
    m_i2c_host #(
      .PARA_EN_CTRL     (PARA_EN_CTRL),
      .PARA_EN_TGT      (PARA_EN_TGT),
      .PARA_DATA_PAR_EN (PARA_DATA_PAR_EN),
      .PARA_CMD_DEPTH   (PARA_CMD_DEPTH),
      .PARA_DATA_DEPTH  (PARA_DATA_DEPTH),
      .PARA_T_TX_DEPTH  (PARA_T_TX_DEPTH),
      .PARA_T_RX_DEPTH  (PARA_T_RX_DEPTH),
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET),
      .PARA_COPY        (1)
    ) u_copy_host (
      .i_clk_core      (i_clk_core),
      .i_rst_n_core    (i_rst_n_copy),
      .i_reg_wr_en     (reg_in_host_d2.reg_wr_en),
      .i_reg_wr_addr   (reg_in_host_d2.reg_wr_addr),
      .i_reg_rd_en     (reg_in_host_d2.reg_rd_en),
      .i_reg_rd_addr   (reg_in_host_d2.reg_rd_addr),
      .i_cmd_wdata     (reg_in_host_d2.cmd_wdata),
      .i_tx_wdata      (reg_in_host_d2.tx_wdata),
      .i_t_tx_wdata    (reg_in_host_d2.t_tx_wdata),
      .o_resp_rdata    (w_cp_host.resp_rdata),
      .o_rx_rdata      (w_cp_host.rx_rdata),
      .o_t_rx_rdata    (w_cp_host.t_rx_rdata),
      .i_que_clr       (reg_in_host_d2.que_clr),
      .o_done_que_clr  (w_cp_host.done_que_clr),
      .o_que_lvl       (w_cp_host.que_lvl),
      .o_cmd_valid     (w_cp_host.cmd_valid),
      .o_cmd_data      (w_cp_host.cmd_data),
      .o_cmd_perr      (w_cp_host.cmd_perr),
      .i_cmd_ready     (reg_in_host_d2.cmd_ready),
      .o_tx_valid      (w_cp_host.tx_valid),
      .o_tx_data       (w_cp_host.tx_data),
      .o_tx_perr       (w_cp_host.tx_perr),
      .i_tx_ready      (reg_in_host_d2.tx_ready),
      .i_rx_valid      (reg_in_host_d2.rx_valid),
      .i_rx_data       (reg_in_host_d2.rx_data),
      .o_rx_ready      (w_cp_host.rx_ready),
      .i_resp_valid    (reg_in_host_d2.resp_valid),
      .i_resp_data     (reg_in_host_d2.resp_data),
      .o_resp_ready    (w_cp_host.resp_ready),
      .o_t_tx_valid    (w_cp_host.t_tx_valid),
      .o_t_tx_data     (w_cp_host.t_tx_data),
      .o_t_tx_perr     (w_cp_host.t_tx_perr),
      .i_t_tx_ready    (reg_in_host_d2.t_tx_ready),
      .i_t_tx_flush    (reg_in_host_d2.t_tx_flush),
      .i_t_rx_valid    (reg_in_host_d2.t_rx_valid),
      .i_t_rx_data     (reg_in_host_d2.t_rx_data),
      .o_t_rx_ready    (w_cp_host.t_rx_ready),
      .o_cmd_code      (w_cp_host.cmd_code),
      .o_tx_code       (w_cp_host.tx_code),
      .o_t_tx_code     (w_cp_host.t_tx_code),
      .i_resp_code     (reg_in_host_d2.resp_code),
      .i_rx_code       (reg_in_host_d2.rx_code),
      .i_t_rx_code     (reg_in_host_d2.t_rx_code),
      .o_que_clr       (w_cp_host.que_clr),
      .o_ev_que_crc    (w_cp_host.ev_que_crc),
      .o_ev_que_id     (w_cp_host.ev_que_id),
      .o_ev_par        (w_cp_host.ev_par),
      .i_inj_que_crc   (reg_in_host_d2.inj_que_crc),
      .i_inj_que_sel   (reg_in_host_d2.inj_que_sel),
      .i_inj_chk_sel   (reg_in_host_d2.inj_chk_sel),
      .o_inj_que_done  (w_cp_host.inj_que_done),
      .i_inj_open      (reg_in_host_d2.inj_open),
      .i_qmem_rd       (reg_in_host_d2.qmem_rd),
      .o_qmem_wr       (w_cp_host.qmem_wr),
      .i_cfg_ctrl_en   (reg_in_host_d2.cfg_ctrl_en),
      .i_ctrl_active   (reg_in_host_d2.ctrl_active),
      .o_ctrl_en_we    (w_cp_host.ctrl_en_we),
      .o_ctrl_en_wdata (w_cp_host.ctrl_en_wdata),
      .o_ctrl_run      (w_cp_host.ctrl_run),
      .o_ctrl_on       (w_cp_host.ctrl_on),
      .i_cfg_tgt_en    (reg_in_host_d2.cfg_tgt_en),
      .i_tgt_active    (reg_in_host_d2.tgt_active),
      .o_tgt_en_we     (w_cp_host.tgt_en_we),
      .o_tgt_en_wdata  (w_cp_host.tgt_en_wdata),
      .o_tgt_run       (w_cp_host.tgt_run),
      .o_tgt_on        (w_cp_host.tgt_on),
      .i_arp_load      (reg_in_host_d2.arp_load),
      .o_arp_we        (w_cp_host.arp_we),
      .i_prot_data     (reg_in_host_d2.prot_data),
      .i_inj_que       (reg_in_host_d2.inj_que),
      .i_inj_reg       (reg_in_host_d2.inj_reg),
      .o_done_inj_que  (w_cp_host.done_inj_que),
      .o_done_inj_reg  (w_cp_host.done_inj_reg),
      .i_cfg_resp_thr  (reg_in_host_d2.cfg_resp_thr),
      .i_cfg_tx_thr    (reg_in_host_d2.cfg_tx_thr),
      .i_cfg_rx_thr    (reg_in_host_d2.cfg_rx_thr),
      .i_cfg_t_tx_thr  (reg_in_host_d2.cfg_t_tx_thr),
      .i_cfg_t_rx_thr  (reg_in_host_d2.cfg_t_rx_thr),
      .i_cfg_dma_en    (reg_in_host_d2.cfg_dma_en),
      .i_dma_ack       (reg_in_host_d2.dma_ack),
      .o_dma_req       (w_cp_host.dma_req),
      .i_ev_resp_err   (reg_in_host_d2.ev_resp_err),
      .i_ev_arb_lost   (reg_in_host_d2.ev_arb_lost),
      .i_ev_low_to     (reg_in_host_d2.ev_low_to),
      .i_ev_ext_to     (reg_in_host_d2.ev_ext_to),
      .i_ev_rec_done   (reg_in_host_d2.ev_rec_done),
      .i_ev_rec_fail   (reg_in_host_d2.ev_rec_fail),
      .i_ev_abort_done (reg_in_host_d2.ev_abort_done),
      .i_alert_n       (reg_in_host_d2.alert_n),
      .i_tgt_event     (reg_in_host_d2.tgt_event),
      .i_ev_apb_par    (reg_in_host_d2.ev_apb_par),
      .i_fsm_err       (reg_in_host_d2.fsm_err),
      .i_irq_raw       (reg_in_host_d2.irq_raw),
      .i_irq_en        (reg_in_host_d2.irq_en),
      .i_irq_inj       (reg_in_host_d2.irq_inj),
      .o_irq_set       (w_cp_host.irq_set),
      .o_irq_sts       (w_cp_host.irq_sts),
      .i_t_irq_raw     (reg_in_host_d2.t_irq_raw),
      .i_t_irq_en      (reg_in_host_d2.t_irq_en),
      .i_t_irq_inj     (reg_in_host_d2.t_irq_inj),
      .o_t_irq_set     (w_cp_host.t_irq_set),
      .o_t_irq_sts     (w_cp_host.t_irq_sts),
      .i_s_irq_raw     (reg_in_host_d2.s_irq_raw),
      .i_s_irq_en      (reg_in_host_d2.s_irq_en),
      .i_s_irq_inj     (reg_in_host_d2.s_irq_inj),
      .o_s_irq_set     (w_cp_host.s_irq_set),
      .o_s_irq_sts     (w_cp_host.s_irq_sts),
      .o_int_ctrl      (w_cp_host.int_ctrl),
      .o_int_tgt       (w_cp_host.int_tgt),
      .o_int_safe      (w_cp_host.int_safe),
      .o_qmem_rd       (w_unused_qmem)
    );

    // Two cycles of delay for the inputs and the outputs of the main copy of the pad logic.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_pad
      if (!i_rst_n_core) begin
        reg_in_pad_d1  <= '0;
        reg_in_pad_d2  <= '0;
        reg_out_pad_d1 <= '0;
        reg_out_pad_d2 <= '0;
      end else begin
        reg_in_pad_d1  <= i_in_pad;
        reg_in_pad_d2  <= reg_in_pad_d1;
        reg_out_pad_d1 <= i_out_pad;
        reg_out_pad_d2 <= reg_out_pad_d1;
      end
    end

    // Second copy of the pad logic.
    m_i2c_pad #(
      .PARA_EN_HS       (PARA_EN_HS),
      .PARA_EN_UFM      (PARA_EN_UFM),
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
    ) u_copy_pad (
      .i_clk_core      (i_clk_core),
      .i_rst_n_core    (i_rst_n_copy),
      .i_ctrl_scl      (reg_in_pad_d2.ctrl_scl),
      .i_ctrl_sda      (reg_in_pad_d2.ctrl_sda),
      .i_ctrl_cs_en    (reg_in_pad_d2.ctrl_cs_en),
      .i_ctrl_hs       (reg_in_pad_d2.ctrl_hs),
      .i_ctrl_rls      (reg_in_pad_d2.ctrl_rls),
      .i_tgt_scl       (reg_in_pad_d2.tgt_scl),
      .i_tgt_sda       (reg_in_pad_d2.tgt_sda),
      .i_tgt_hs        (reg_in_pad_d2.tgt_hs),
      .i_alert_req     (reg_in_pad_d2.alert_req),
      .o_scl_flt       (w_cp_pad.scl_flt),
      .o_sda_flt       (w_cp_pad.sda_flt),
      .o_ev_start      (w_cp_pad.ev_start),
      .o_ev_stop       (w_cp_pad.ev_stop),
      .o_ev_rise       (w_cp_pad.ev_rise),
      .o_ev_fall       (w_cp_pad.ev_fall),
      .o_bus_busy      (w_cp_pad.bus_busy),
      .o_low_to        (w_cp_pad.low_to),
      .o_tick          (w_cp_pad.tick),
      .o_sts_pad       (w_cp_pad.sts_pad),
      .i_cfg_ctrl_en   (reg_in_pad_d2.cfg_ctrl_en),
      .i_cfg_tgt_en    (reg_in_pad_d2.cfg_tgt_en),
      .i_cfg_speed     (reg_in_pad_d2.cfg_speed),
      .i_cfg_loop_en   (reg_in_pad_d2.cfg_loop_en),
      .i_cfg_smb_free  (reg_in_pad_d2.cfg_smb_free),
      .i_cfg_filt_an   (reg_in_pad_d2.cfg_filt_an),
      .i_cfg_fs_flt    (reg_in_pad_d2.cfg_fs_flt),
      .i_cfg_hs_flt    (reg_in_pad_d2.cfg_hs_flt),
      .i_cfg_buf       (reg_in_pad_d2.cfg_buf),
      .i_cfg_tick      (reg_in_pad_d2.cfg_tick),
      .i_cfg_low_max   (reg_in_pad_d2.cfg_low_max),
      .i_cfg_idle      (reg_in_pad_d2.cfg_idle),
      .i_inj_scl       (reg_in_pad_d2.inj_scl),
      .i_safe_state    (reg_in_pad_d2.safe_state),
      .i_inj_open      (reg_in_pad_d2.inj_open),
      .i_scl_sync      (reg_in_pad_d2.scl_sync),
      .i_sda_sync      (reg_in_pad_d2.sda_sync),
      .i_alert_n_sync  (reg_in_pad_d2.alert_n_sync),
      .o_pad_scl       (w_cp_pad.pad_scl),
      .o_scl_oe        (w_cp_pad.scl_oe),
      .o_pad_scl_cs_en (w_cp_pad.pad_scl_cs_en),
      .o_pad_sda       (w_cp_pad.pad_sda),
      .o_sda_oe        (w_cp_pad.sda_oe),
      .o_pad_drv_sel   (w_cp_pad.pad_drv_sel),
      .o_pad_flt_sel   (w_cp_pad.pad_flt_sel),
      .o_pad_alert_oe  (w_cp_pad.pad_alert_oe),
      .i_dft_scan_mode (1'b0),
      .o_scan_off      (w_unused_scan)
    );

    // Difference of the two copies.
    assign w_df_host = reg_out_host_d2 ^ w_cp_host;
    // Difference of the two copies.
    assign w_df_pad = reg_out_pad_d2 ^ w_cp_pad;
    // The injection inverts one compared bit of the host (selection 0) or of the pad logic
    // (selection 1) for one cycle.
    assign w_inj_host_pls = i_inj_dcls_host & ~reg_inj_host_dly;
    // Compared bits, filled up with 0 to a multiple of four.
    assign w_ex_host = (4*LPARA_DF_HOST_W)'(w_df_host ^
                                   {{(LPARA_OUT_HOST_W-1){1'b0}},
                                    (w_inj_host_pls & (i_inj_chk_sel == 5'd0))});

    // One flop for four compared bits, so that the logic behind the copy stays short.
    for (genvar gd = 0; gd < LPARA_DF_HOST_W; gd++) begin : gen_df_host
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_df
        if (!i_rst_n_core)
          reg_df_host[gd] <= 1'b0;
        else
          reg_df_host[gd] <= |w_ex_host[(4*gd)+:4];
      end
    end
    // Compared bits, filled up with 0 to a multiple of four.
    assign w_ex_pad = (4*LPARA_DF_PAD_W)'(w_df_pad ^
                                   {{(LPARA_OUT_PAD_W-1){1'b0}},
                                    (w_inj_host_pls & (i_inj_chk_sel == 5'd1))});

    // One flop for four compared bits, so that the logic behind the copy stays short.
    for (genvar gd = 0; gd < LPARA_DF_PAD_W; gd++) begin : gen_df_pad
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_df
        if (!i_rst_n_core)
          reg_df_pad[gd] <= 1'b0;
        else
          reg_df_pad[gd] <= |w_ex_pad[(4*gd)+:4];
      end
    end
    // Any difference of the host logic and of the pad logic.
    assign w_grp_bad[3] = |reg_df_host;
    assign w_grp_bad[4] = |reg_df_pad;

    // Last value of the injection.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_inj_host
      if (!i_rst_n_core)
        reg_inj_host_dly <= 1'b0;
      else
        reg_inj_host_dly <= i_inj_dcls_host;
    end
  end else begin : gen_no_host
    logic w_unused_host;

    // No copy and no compare; the injection is dropped.
    assign w_unused_host  = ^{i_in_host, i_out_host, i_in_pad, i_out_pad};
    assign w_inj_host_pls = i_inj_dcls_host;
    assign w_grp_bad[4:3] = '0;
  end

  // One error flop for each group, and the last value of the injection.
  assign w_inj_eng_pls = i_inj_dcls_eng & ~reg_inj_eng_dly;
  // Group that gets the injected difference: command engine, bit engine or target engine. Without
  // the controller role selection 0 uses the target engine. Other values change nothing.
  assign w_inj_grp     = {3{w_inj_eng_pls}} &
                         {((i_inj_chk_sel == 5'd2) |
                           ((PARA_EN_CTRL == '0) & (i_inj_chk_sel == 5'd0))),
                          (i_inj_chk_sel == 5'd1), (i_inj_chk_sel == 5'd0)};
  // Registered result of the compare.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_err
    if (!i_rst_n_core) begin
      reg_grp_err     <= '0;
      reg_inj_eng_dly <= 1'b0;
    end else begin
      reg_grp_err     <= w_grp_bad & {5{reg_cmp_on}};
      reg_inj_eng_dly <= i_inj_dcls_eng;
    end
  end

  // Number of the group. The lowest group counts when several differ in one cycle.
  always_comb begin : p_com_grp
    o_dcls_grp = 3'd0;
    casez (reg_grp_err)
      5'b????1: o_dcls_grp = 3'd1;
      5'b???10: o_dcls_grp = 3'd2;
      5'b??100: o_dcls_grp = 3'd3;
      5'b?1000: o_dcls_grp = 3'd4;
      5'b10000: o_dcls_grp = 3'd5;
      default:  o_dcls_grp = 3'd0;
    endcase
  end

  // Events and done pulses.
  assign o_ev_dcls_eng  = |reg_grp_err[2:0];
  assign o_ev_dcls_host = |reg_grp_err[4:3];
  assign o_inj_done     = {w_inj_host_pls, w_inj_eng_pls};

endmodule

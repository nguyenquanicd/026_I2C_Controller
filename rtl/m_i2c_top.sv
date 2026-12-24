/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-24
 * Description  : I2C 2.0 pad stage (spec M06): input synchronizers, digital spike filter, START and
 * Description  : I2C 2.0 top level (spec section 14.2): resets, version constant, register block,
 *                host logic, controller engines, target engine, wake-up detector and pad stage. It
 *                also holds the APB parity check (REQ-SAFE-001) and the parameter checks
 *                (REQ-PARAM-001).
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, sections 6.2, 7, 8 and 11.3.
 */
`timescale 1ns/1ps

module m_i2c_top #(
  // Parameter Description: controller role present.
  // Parameter values: 0 or 1; default is 1. At least one role is needed.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_CTRL = 1,
  // Parameter Description: target role present.
  // Parameter values: 0 or 1; default is 1. At least one role is needed.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_TGT = 1,
  // Parameter Description: High-speed mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_HS = 1,
  // Parameter Description: Ultra Fast-mode present.
  // Parameter values: 0 or 1; default is 1. It needs the controller role.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_UFM = 1,
  // Parameter Description: wake-up detector present.
  // Parameter values: 0 or 1; default is 1. It needs the target role.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_WAKE = 1,
  // Parameter Description: who runs the SMBus address resolution.
  // Parameter values: 0 software, 1 hardware; default is 0. 1 needs the target role.
  // Parameter unit: none
  parameter logic [31:0] PARA_ARP_HW = 0,
  // Parameter Description: APB parity check present.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_APB_PAR_EN = 0,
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
  // Parameter values: 8 to 128, power of two; default is 64.
  // Parameter unit: byte
  parameter logic [31:0] PARA_T_TX_DEPTH = 64,
  // Parameter Description: depth of the target receive queue.
  // Parameter values: 8 to 128, power of two; default is 64.
  // Parameter unit: entry
  parameter logic [31:0] PARA_T_RX_DEPTH = 64,
  localparam logic [31:0] LPARA_VERSION = 32'h0002_0000,
  localparam logic [31:0] LPARA_ST_HALT = 32'd10
) (
  // Core clock and reset
  input  wire         i_clk_core,
  input  wire         i_rst_n_core,

  // APB clock and reset
  input  wire         i_clk_apb,
  input  wire         i_rst_n_apb,

  // APB subordinate interface
  input  wire         i_apb_psel,
  input  wire         i_apb_penable,
  input  wire         i_apb_pwrite,
  input  wire  [15:0] i_apb_paddr,
  input  wire  [31:0] i_apb_pwdata,
  input  wire  [3:0]  i_apb_pstrb,
  input  wire  [2:0]  i_apb_pprot,
  output logic        o_apb_pready,
  output logic [31:0] o_apb_prdata,
  output logic        o_apb_pslverr,

  // APB parity, odd over each group
  input  wire  [1:0]  i_apb_paddrchk,
  input  wire         i_apb_pctrlchk,
  input  wire         i_apb_pselchk,
  input  wire         i_apb_penablechk,
  input  wire  [3:0]  i_apb_pwdatachk,
  input  wire         i_apb_pstrbchk,
  output logic        o_apb_preadychk,
  output logic [3:0]  o_apb_prdatachk,
  output logic        o_apb_pslverrchk,

  // Interrupts
  output logic        o_int_ctrl,
  output logic        o_int_tgt,
  output logic        o_int_safe,

  // DMA handshakes
  output logic        o_dma_tx_req,
  input  wire         i_dma_tx_ack,
  output logic        o_dma_rx_req,
  input  wire         i_dma_rx_ack,
  output logic        o_dma_tgt_tx_req,
  input  wire         i_dma_tgt_tx_ack,
  output logic        o_dma_tgt_rx_req,
  input  wire         i_dma_tgt_rx_ack,

  // Clock request
  output logic        o_wake_req,
  output logic        o_clk_core_idle,

  // Pads
  input  wire         i_pad_scl,
  output logic        o_pad_scl,
  output logic        o_pad_scl_oe,
  output logic        o_pad_scl_cs_en,
  input  wire         i_pad_sda,
  output logic        o_pad_sda,
  output logic        o_pad_sda_oe,
  output logic [1:0]  o_pad_drv_sel,
  output logic [1:0]  o_pad_flt_sel,
  input  wire         i_pad_alert_n,
  output logic        o_pad_alert_oe,

  // Scan
  input  wire         i_dft_scan_mode,
  input  wire         i_dft_scan_en,
  input  wire         i_clk_dft_scan,
  input  wire         i_rst_n_dft_scan
);

  // APB side and register events.
  logic w_rst_n_core;
  logic w_rst_n_apb;
  logic w_apb_psel;
  logic w_apb_pready;
  logic w_apb_pslverr;
  logic [31:0] w_apb_prdata;
  logic w_apb_err_pls;
  logic w_ev_apb_par;
  logic w_reg_wr_en;
  logic [15:0] w_reg_wr_addr;
  logic w_reg_rd_en;
  logic [15:0] w_reg_rd_addr;

  // Fields of the register block.
  logic w_config_filt_an;
  logic w_config_loop_en;
  logic w_config_start_byte;
  logic w_config_smb_free;
  logic [1:0] w_config_speed;
  logic w_config_tgt_en;
  logic w_config_ctrl_en;
  logic [2:0] w_ctrl_cfg_hs_code;
  logic [7:0] w_ctrl_cfg_retry_nack;
  logic w_ctrl_cfg_nack_go;
  logic [2:0] w_ctrl_cfg_retry_arb;
  logic w_ctrl_act_t_rx_clr;
  logic w_ctrl_act_t_tx_clr;
  logic w_ctrl_act_rx_clr;
  logic w_ctrl_act_tx_clr;
  logic w_ctrl_act_resp_clr;
  logic w_ctrl_act_cmd_clr;
  logic w_ctrl_act_rec_low;
  logic w_ctrl_act_recover;
  logic w_ctrl_act_resume;
  logic w_ctrl_act_abort;
  logic [6:0] w_thr_rx_thr;
  logic [6:0] w_thr_tx_thr;
  logic [4:0] w_thr_resp_thr;
  logic [6:0] w_t_thr_t_rx_thr;
  logic [6:0] w_t_thr_t_tx_thr;
  logic w_dma_t_rx_dma;
  logic w_dma_t_tx_dma;
  logic w_dma_rx_dma;
  logic w_dma_tx_dma;
  logic [5:0] w_pad_hs_flt;
  logic [5:0] w_pad_fs_flt;
  logic [13:0] w_tm_scl_high;
  logic [13:0] w_tm_scl_low;
  logic [13:0] w_tm_sta_sta_su;
  logic [13:0] w_tm_sta_sta_hd;
  logic [13:0] w_tm_sto_buf;
  logic [13:0] w_tm_sto_sto_su;
  logic [11:0] w_tm_sda_dat_su;
  logic [11:0] w_tm_sda_dat_hd;
  logic [11:0] w_tm_hs_scl_hs_high;
  logic [11:0] w_tm_hs_scl_hs_low;
  logic [5:0] w_tm_hs_sda_hs_dat_su;
  logic [5:0] w_tm_hs_sda_hs_dat_hd;
  logic [9:0] w_tm_hs_sda_hs_cond;
  logic [9:0] w_tm_tick_tick;
  logic [7:0] w_to_low_idle;
  logic [15:0] w_to_low_low_max;
  logic [15:0] w_to_ext_ext_ctrl;
  logic [15:0] w_to_ext_ext_tgt;
  logic [15:0] w_cmd_len;
  logic w_cmd_blk;
  logic w_cmd_hs;
  logic w_cmd_pec;
  logic w_cmd_stop;
  logic w_cmd_addr10;
  logic [9:0] w_cmd_addr;
  logic w_cmd_rnw;
  logic [31:0] w_tx_wdata;
  logic w_t_tx_t_last;
  logic [7:0] w_t_tx_t_wdata;
  logic w_t_ctrl_arp_ack;
  logic w_t_ctrl_t_pec;
  logic w_t_ctrl_arp_en;
  logic w_t_ctrl_host_en;
  logic w_t_ctrl_gc_en;
  logic w_t_ctrl_hs_tgt;
  logic w_t_ctrl_tx_empty_ff;
  logic w_t_ctrl_rx_full_nack;
  logic w_t_ctrl_ack_byte;
  logic w_t_ctrl_ack_addr;
  logic w_t_ack_ack_val;
  logic w_t_ack_go;
  logic [8:0] w_t_pec_pec_pos;
  logic w_t_wake_arm;
  logic [6:0] w_t_alert_alert_addr;
  logic w_t_alert_req;
  logic [PARA_TGT_ADDR_NUM-1:0] w_t_addr_a_en;
  logic [PARA_TGT_ADDR_NUM-1:0] w_t_addr_a_ten;
  logic [PARA_TGT_ADDR_NUM-1:0][9:0] w_t_addr_a_mask;
  logic [PARA_TGT_ADDR_NUM-1:0][9:0] w_t_addr_a_addr;
  logic w_arp_dta_en;
  logic [6:0] w_arp_dta_addr;
  logic [1:0] w_arp_addr_type;
  logic w_arp_av_bit;
  logic w_arp_ar_bit;
  logic w_inj_arb;
  logic w_inj_nack;
  logic w_inj_pec;
  logic w_inj_que;
  logic w_inj_reg;
  logic w_inj_scl;
  logic [13:0] w_irq_raw;
  logic [13:0] w_irq_en;
  logic [13:0] w_irq_inj;
  logic [13:0] w_irq_sts;
  logic [13:0] w_irq_set;
  logic [15:0] w_t_irq_raw;
  logic [15:0] w_t_irq_en;
  logic [15:0] w_t_irq_inj;
  logic [15:0] w_t_irq_sts;
  logic [15:0] w_t_irq_set;
  logic [3:0] w_s_irq_raw;
  logic [3:0] w_s_irq_en;
  logic [3:0] w_s_irq_inj;
  logic [3:0] w_s_irq_sts;
  logic [3:0] w_s_irq_set;
  logic [127:0] w_udid;
  logic [31:0] w_version;

  // Host logic.
  logic [28:0] w_resp_rdata;
  logic [31:0] w_rx_rdata;
  logic [15:0] w_t_rx_rdata;
  logic [5:0] w_done_que_clr;
  logic [5:0][7:0] w_que_lvl;
  logic w_cmd_valid;
  logic [31:0] w_cmd_data;
  logic w_cmd_perr;
  logic w_tx_valid;
  logic [31:0] w_tx_data;
  logic w_tx_perr;
  logic w_rx_ready;
  logic w_resp_ready;
  logic w_t_tx_valid;
  logic [8:0] w_t_tx_data;
  logic w_t_tx_perr;
  logic w_t_rx_ready;
  logic w_ctrl_en_we;
  logic w_ctrl_en_wdata;
  logic w_ctrl_run;
  logic w_ctrl_on;
  logic w_tgt_en_we;
  logic w_tgt_en_wdata;
  logic w_tgt_run;
  logic w_tgt_on;
  logic w_arp_we;
  logic w_done_inj_que;
  logic w_done_inj_reg;

  // Command engine.
  logic w_cmd_ready;
  logic w_tx_ready;
  logic w_rx_valid;
  logic [31:0] w_rx_data;
  logic w_resp_valid;
  logic [27:0] w_resp_data;
  logic w_done_abort;
  logic w_done_resume;
  logic w_done_recover;
  logic w_done_rec_low;
  logic w_done_inj_arb;
  logic w_done_inj_nack;
  logic w_done_inj_pec;
  logic w_ev_resp_err;
  logic w_ev_arb_lost;
  logic w_ev_low_to;
  logic w_ev_ext_to;
  logic w_ev_rec_done;
  logic w_ev_rec_fail;
  logic w_cmd_fsm_err;
  logic [3:0] w_cmd_state;
  logic w_sts_own;
  logic w_ctrl_active;
  logic w_bit_valid;
  logic [2:0] w_bit_op;
  logic w_bit_data;
  logic w_bit_hs;
  logic w_bit_cancel;
  logic w_bit_inj_arb;
  logic w_halted;

  // Bit engine.
  logic w_bit_ready;
  logic w_bit_done;
  logic w_bit_rdata;
  logic [3:0] w_bit_err;
  logic w_bit_fsm_err;
  logic w_ctrl_scl;
  logic w_ctrl_sda;
  logic w_ctrl_cs_en;
  logic w_ctrl_hs;
  logic w_ctrl_rls;

  // Target engine.
  logic w_t_tx_ready;
  logic w_t_tx_flush;
  logic w_t_rx_valid;
  logic [14:0] w_t_rx_data;
  logic w_done_go;
  logic w_done_arm;
  logic w_done_alert;
  logic w_t_done_inj_pec;
  logic [15:0] w_tgt_event;
  logic w_tgt_fsm_err;
  logic [3:0] w_tgt_state;
  logic w_sts_crc_ok;
  logic w_sts_busy;
  logic w_sts_ack_hold;
  logic w_sts_tx_hold;
  logic [8:0] w_sts_cnt;
  logic [1:0] w_sts_wake;
  logic w_tgt_active;
  logic w_arp_load;
  logic w_arp_en;
  logic [6:0] w_arp_addr;
  logic w_arp_av;
  logic w_arp_ar;
  logic w_tgt_scl;
  logic w_tgt_sda;
  logic w_tgt_hs;
  logic w_alert_req;
  logic w_wake_arm;

  // Wake-up detector.
  logic w_wake_hold;
  logic [7:0] w_wake_byte;
  logic w_wake_scl_low;

  // Pad stage.
  logic w_scl_flt;
  logic w_sda_flt;
  logic w_ev_start;
  logic w_ev_stop;
  logic w_ev_rise;
  logic w_ev_fall;
  logic w_bus_busy;
  logic w_low_to;
  logic w_tick;
  logic [3:0] w_sts_pad;
  logic w_clk_scl;
  logic w_clk_sda_n;

  // Protected registers.
  logic [30:0][31:0] w_prot_data;
  // Scan insertion uses this port; the RTL does not.
  logic w_unused_scan_en;

  // A value outside the legal range stops the elaboration (REQ-PARAM-001): each check selects an
  // instance of a module that does not exist on purpose, and its name tells the reason. A legal
  // configuration never contains these instances.
  if ((PARA_EN_CTRL > 1) || (PARA_EN_TGT > 1) || (PARA_EN_HS > 1) || (PARA_EN_UFM > 1) ||
      (PARA_EN_WAKE > 1) || (PARA_ARP_HW > 1) || (PARA_APB_PAR_EN > 1) ||
      (PARA_DATA_PAR_EN > 1)) begin : gen_err_flag
    m_i2c_illegal_enable_value u_stop ();
  end
  if ((PARA_EN_CTRL == 0) && (PARA_EN_TGT == 0)) begin : gen_err_role
    m_i2c_illegal_no_role u_stop ();
  end
  if (((PARA_EN_CTRL == 0) && (PARA_EN_UFM != 0)) ||
      ((PARA_EN_TGT == 0) && ((PARA_EN_WAKE != 0) || (PARA_ARP_HW != 0)))) begin : gen_err_need
    m_i2c_illegal_option_without_role u_stop ();
  end
  if ((PARA_TGT_ADDR_NUM < 1) || (PARA_TGT_ADDR_NUM > 4)) begin : gen_err_addr
    m_i2c_illegal_tgt_addr_num u_stop ();
  end
  if ((PARA_CMD_DEPTH < 2) || (PARA_CMD_DEPTH > 32) || (PARA_DATA_DEPTH < 4) ||
      (PARA_DATA_DEPTH > 128) || (PARA_T_TX_DEPTH < 8) || (PARA_T_TX_DEPTH > 128) ||
      (PARA_T_RX_DEPTH < 8) || (PARA_T_RX_DEPTH > 128)) begin : gen_err_depth
    m_i2c_illegal_queue_depth u_stop ();
  end
  if (((PARA_CMD_DEPTH & (PARA_CMD_DEPTH - 1)) != 0) ||
      ((PARA_DATA_DEPTH & (PARA_DATA_DEPTH - 1)) != 0) ||
      ((PARA_T_TX_DEPTH & (PARA_T_TX_DEPTH - 1)) != 0) ||
      ((PARA_T_RX_DEPTH & (PARA_T_RX_DEPTH - 1)) != 0)) begin : gen_err_pow
    m_i2c_illegal_queue_depth_power u_stop ();
  end

  // Scan enable, and the halt state of the command engine for the status register.
  assign w_unused_scan_en = i_dft_scan_en;
  assign w_halted         = (w_cmd_state == LPARA_ST_HALT[3:0]);

  // Images of the protected registers in the order of m_i2c_host.f_prot_addr. Bits that software
  // and hardware use as requests are not included.
  // Settings.
  assign w_prot_data[0] = {22'd0, w_config_filt_an, w_config_loop_en, w_config_start_byte,
                           w_config_smb_free, w_config_speed, 2'd0, w_config_tgt_en,
                           w_config_ctrl_en};
  // Repeat settings.
  assign w_prot_data[1] = {13'd0, w_ctrl_cfg_hs_code, w_ctrl_cfg_retry_nack, 3'd0,
                           w_ctrl_cfg_nack_go, 1'd0, w_ctrl_cfg_retry_arb};
  // Thresholds.
  assign w_prot_data[2] = {1'd0, w_thr_rx_thr, 1'd0, w_thr_tx_thr, 3'd0, w_thr_resp_thr, 8'd0};
  // Target thresholds.
  assign w_prot_data[3] = {9'd0, w_t_thr_t_rx_thr, 9'd0, w_t_thr_t_tx_thr};
  // DMA enables.
  assign w_prot_data[4] = {28'd0, w_dma_t_rx_dma, w_dma_t_tx_dma, w_dma_rx_dma, w_dma_tx_dma};
  // Filter lengths.
  assign w_prot_data[5] = {18'd0, w_pad_hs_flt, 2'd0, w_pad_fs_flt};
  // Interrupt enables.
  assign w_prot_data[6] = {18'd0, w_irq_en};
  assign w_prot_data[7] = {16'd0, w_t_irq_en};
  assign w_prot_data[8] = {28'd0, w_s_irq_en};
  // SCL timing.
  assign w_prot_data[9] = {2'd0, w_tm_scl_high, 2'd0, w_tm_scl_low};
  // START timing.
  assign w_prot_data[10] = {2'd0, w_tm_sta_sta_su, 2'd0, w_tm_sta_sta_hd};
  // STOP timing.
  assign w_prot_data[11] = {2'd0, w_tm_sto_buf, 2'd0, w_tm_sto_sto_su};
  // SDA timing.
  assign w_prot_data[12] = {4'd0, w_tm_sda_dat_su, 4'd0, w_tm_sda_dat_hd};
  // High-speed SCL timing.
  assign w_prot_data[13] = {4'd0, w_tm_hs_scl_hs_high, 4'd0, w_tm_hs_scl_hs_low};
  // High-speed SDA timing.
  assign w_prot_data[14] = {2'd0, w_tm_hs_sda_hs_dat_su, 2'd0, w_tm_hs_sda_hs_dat_hd, 6'd0,
                            w_tm_hs_sda_hs_cond};
  // Tick.
  assign w_prot_data[15] = {22'd0, w_tm_tick_tick};
  // Low limits.
  assign w_prot_data[16] = {8'd0, w_to_low_idle, w_to_low_low_max};
  // Extend limits.
  assign w_prot_data[17] = {w_to_ext_ext_ctrl, w_to_ext_ext_tgt};
  // Target settings.
  assign w_prot_data[18] = {21'd0, w_t_ctrl_arp_ack, w_t_ctrl_t_pec, w_t_ctrl_arp_en,
                            w_t_ctrl_host_en, w_t_ctrl_gc_en, w_t_ctrl_hs_tgt, 1'd0,
                            w_t_ctrl_tx_empty_ff, w_t_ctrl_rx_full_nack, w_t_ctrl_ack_byte,
                            w_t_ctrl_ack_addr};
  // Acknowledge value.
  assign w_prot_data[19] = {30'd0, w_t_ack_ack_val, 1'd0};
  // Checksum position.
  assign w_prot_data[20] = {23'd0, w_t_pec_pec_pos};
  // Alert address.
  assign w_prot_data[21] = {24'd0, w_t_alert_alert_addr, 1'd0};
  // Address resolution flags.
  assign w_prot_data[26] = {16'd0, w_arp_dta_en, w_arp_dta_addr, 2'd0, w_arp_addr_type, 2'd0,
                            w_arp_av_bit, w_arp_ar_bit};
  // Identifier.
  assign w_prot_data[30:27] = w_udid;
  // Address entries; an entry that is not built reads 0.
  for (genvar gi = 0; gi < 4; gi++) begin : gen_prot_addr
    if (gi < PARA_TGT_ADDR_NUM) begin : gen_entry
      // Bit order of the register.
      assign w_prot_data[22 + gi] = {w_t_addr_a_en[gi], w_t_addr_a_ten[gi], 4'd0,
                                     w_t_addr_a_mask[gi], 6'd0, w_t_addr_a_addr[gi]};
    end else begin : gen_no_entry
      // No storage.
      assign w_prot_data[22 + gi] = '0;
    end
  end

  // APB parity check (REQ-SAFE-001). An error in the setup phase hides the access from the
  // register block and gives an error response; an error in the access phase is only reported.
  if (PARA_APB_PAR_EN != '0) begin : gen_apb_par
    logic w_bad_sel;
    logic w_bad_addr;
    logic w_bad_wdata;
    logic w_bad;
    logic w_setup_err;
    logic reg_apb_err;
    logic reg_err_pls;

    // Checks of the select, of address and control, and of the write data. A group is checked
    // while it is valid.
    assign w_bad_sel   = (i_apb_pselchk == i_apb_psel);
    assign w_bad_addr  = (i_apb_paddrchk != {~^i_apb_paddr[15:8], ~^i_apb_paddr[7:0]}) |
                         (i_apb_pctrlchk == ^{i_apb_pprot, i_apb_pwrite}) |
                         (i_apb_penablechk == i_apb_penable);
    // Write data and strobes.
    assign w_bad_wdata = (i_apb_pwdatachk != {~^i_apb_pwdata[31:24], ~^i_apb_pwdata[23:16],
                                              ~^i_apb_pwdata[15:8], ~^i_apb_pwdata[7:0]}) |
                         (i_apb_pstrbchk == ^i_apb_pstrb);
    // Result of the cycle and of the setup phase.
    assign w_bad       = w_bad_sel | (i_apb_psel & (w_bad_addr | (i_apb_pwrite & w_bad_wdata)));
    assign w_setup_err = i_apb_psel & ~i_apb_penable & w_bad;

    // Refused access: set in the setup phase and cleared at the end of the access. The event flop
    // keeps the parity logic away from the synchronizer.
    always_ff @(posedge i_clk_apb, negedge w_rst_n_apb) begin : p_ff_apb_err
      if (!w_rst_n_apb) begin
        reg_apb_err <= 1'b0;
        reg_err_pls <= 1'b0;
      end else begin
        reg_apb_err <= w_setup_err;
        reg_err_pls <= w_bad;
      end
    end

    // Access to the register block, and the response with its parity.
    assign w_apb_psel       = i_apb_psel & ~w_setup_err & ~reg_apb_err;
    assign w_apb_err_pls    = reg_err_pls;
    assign o_apb_pready     = reg_apb_err | w_apb_pready;
    assign o_apb_pslverr    = reg_apb_err | w_apb_pslverr;
    assign o_apb_prdata     = w_apb_prdata & {32{~reg_apb_err}};
    assign o_apb_preadychk  = ~o_apb_pready;
    assign o_apb_pslverrchk = ~o_apb_pslverr;
    assign o_apb_prdatachk  = {~^o_apb_prdata[31:24], ~^o_apb_prdata[23:16],
                               ~^o_apb_prdata[15:8], ~^o_apb_prdata[7:0]};
  end else begin : gen_no_apb_par
    logic w_unused_chk;

    // Without the check its inputs are ignored and its outputs are 0.
    assign w_unused_chk     = ^{i_apb_paddrchk, i_apb_pctrlchk, i_apb_pselchk, i_apb_penablechk,
                                i_apb_pwdatachk, i_apb_pstrbchk};
    // Direct connection of the register block.
    assign w_apb_psel       = i_apb_psel;
    assign w_apb_err_pls    = 1'b0;
    assign o_apb_pready     = w_apb_pready;
    assign o_apb_pslverr    = w_apb_pslverr;
    assign o_apb_prdata     = w_apb_prdata;
    assign o_apb_preadychk  = 1'b0;
    assign o_apb_pslverrchk = 1'b0;
    assign o_apb_prdatachk  = 4'd0;
  end

  // Reset release of the two clock domains.
  m_vlsit_rst_sync_scan u_rst_core (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_src (i_rst_n_core),
    .i_scan_mode (i_dft_scan_mode),
    .o_rst_n_dst (w_rst_n_core)
  );

  m_vlsit_rst_sync_scan u_rst_apb (
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_src (i_rst_n_apb),
    .i_scan_mode (i_dft_scan_mode),
    .o_rst_n_dst (w_rst_n_apb)
  );

  // Version constant from library tie cells.
  m_vlsit_tie #(
    .PARA_TIE_WIDTH (32),
    .PARA_TIE_VALUE (LPARA_VERSION)
  ) u_tie (
    .o_tie (w_version)
  );

  // APB parity event in the core clock (CDC-003).
  m_vlsit_event_sync u_apb_event (
    .i_clk_src   (i_clk_apb),
    .i_rst_n_src (w_rst_n_apb),
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (w_rst_n_core),
    .i_event_src (w_apb_err_pls),
    .o_event_dst (w_ev_apb_par)
  );

  // Register block, generated from the workbook. The registers are in the core clock domain.
  m_vlsit_csr_i2c #(
    .PARA_ASYNCHRONOUS     (1),
    .PARA_I2C_T_ADDR_COUNT (PARA_TGT_ADDR_NUM)
  ) u_csr (
    .i_clk_apb                           (i_clk_apb),
    .i_rst_n_apb                         (w_rst_n_apb),
    .i_clk_reg                           (i_clk_core),
    .i_rst_n_reg                         (w_rst_n_core),
    .i_apb_psel                          (w_apb_psel),
    .i_apb_penable                       (i_apb_penable),
    .i_apb_pwrite                        (i_apb_pwrite),
    .i_apb_paddr                         (i_apb_paddr),
    .i_apb_pwdata                        (i_apb_pwdata),
    .i_apb_pstrb                         (i_apb_pstrb),
    .i_apb_pprot                         (i_apb_pprot),
    .o_apb_pready                        (w_apb_pready),
    .o_apb_pslverr                       (w_apb_pslverr),
    .o_apb_prdata                        (w_apb_prdata),
    .i_protect_en                        (1'b0),
    .i_slverr_en                         (1'b1),
    .o_reg_rd_en                         (w_reg_rd_en),
    .o_reg_rd_addr                       (w_reg_rd_addr),
    .o_reg_wr_en                         (w_reg_wr_en),
    .o_reg_wr_addr                       (w_reg_wr_addr),
    .i_i2c_version_ver_major             (w_version[31:16]),
    .i_i2c_version_ver_minor             (w_version[15:0]),
    .i_i2c_cap_tgt_addr_num              ((PARA_EN_TGT != '0) ? PARA_TGT_ADDR_NUM[2:0] : 3'd0),
    .i_i2c_cap_data_par                  ((PARA_DATA_PAR_EN != '0)),
    .i_i2c_cap_apb_par                   ((PARA_APB_PAR_EN != '0)),
    .i_i2c_cap_wake                      ((PARA_EN_WAKE != '0)),
    .i_i2c_cap_arp_hw                    ((PARA_ARP_HW != '0)),
    .i_i2c_cap_ufm                       ((PARA_EN_UFM != '0)),
    .i_i2c_cap_hs                        ((PARA_EN_HS != '0)),
    .i_i2c_cap_tgt                       ((PARA_EN_TGT != '0)),
    .i_i2c_cap_ctrl                      ((PARA_EN_CTRL != '0)),
    .i_i2c_cap_dep_t_rx_dep              ((PARA_EN_TGT != '0) ? PARA_T_RX_DEPTH[7:0] : 8'd0),
    .i_i2c_cap_dep_t_tx_dep              ((PARA_EN_TGT != '0) ? PARA_T_TX_DEPTH[7:0] : 8'd0),
    .i_i2c_cap_dep_data_dep              ((PARA_EN_CTRL != '0) ? PARA_DATA_DEPTH[7:0] : 8'd0),
    .i_i2c_cap_dep_cmd_dep               ((PARA_EN_CTRL != '0) ? PARA_CMD_DEPTH[7:0] : 8'd0),
    .o_i2c_config_filt_an                (w_config_filt_an),
    .o_i2c_config_loop_en                (w_config_loop_en),
    .o_i2c_config_start_byte             (w_config_start_byte),
    .o_i2c_config_smb_free               (w_config_smb_free),
    .o_i2c_config_speed                  (w_config_speed),
    .o_i2c_config_tgt_en                 (w_config_tgt_en),
    .i_hw_wdata_i2c_config_tgt_en        (w_tgt_en_wdata),
    .i_hw_we_i2c_config_tgt_en           (w_tgt_en_we),
    .o_i2c_config_ctrl_en                (w_config_ctrl_en),
    .i_hw_wdata_i2c_config_ctrl_en       (w_ctrl_en_wdata),
    .i_hw_we_i2c_config_ctrl_en          (w_ctrl_en_we),
    .o_i2c_ctrl_cfg_hs_code              (w_ctrl_cfg_hs_code),
    .o_i2c_ctrl_cfg_retry_nack           (w_ctrl_cfg_retry_nack),
    .o_i2c_ctrl_cfg_nack_go              (w_ctrl_cfg_nack_go),
    .o_i2c_ctrl_cfg_retry_arb            (w_ctrl_cfg_retry_arb),
    .o_i2c_ctrl_act_t_rx_clr             (w_ctrl_act_t_rx_clr),
    .i_hw_wdata_i2c_ctrl_act_t_rx_clr    (1'b0),
    .i_hw_we_i2c_ctrl_act_t_rx_clr       (w_done_que_clr[5]),
    .o_i2c_ctrl_act_t_tx_clr             (w_ctrl_act_t_tx_clr),
    .i_hw_wdata_i2c_ctrl_act_t_tx_clr    (1'b0),
    .i_hw_we_i2c_ctrl_act_t_tx_clr       (w_done_que_clr[4]),
    .o_i2c_ctrl_act_rx_clr               (w_ctrl_act_rx_clr),
    .i_hw_wdata_i2c_ctrl_act_rx_clr      (1'b0),
    .i_hw_we_i2c_ctrl_act_rx_clr         (w_done_que_clr[3]),
    .o_i2c_ctrl_act_tx_clr               (w_ctrl_act_tx_clr),
    .i_hw_wdata_i2c_ctrl_act_tx_clr      (1'b0),
    .i_hw_we_i2c_ctrl_act_tx_clr         (w_done_que_clr[2]),
    .o_i2c_ctrl_act_resp_clr             (w_ctrl_act_resp_clr),
    .i_hw_wdata_i2c_ctrl_act_resp_clr    (1'b0),
    .i_hw_we_i2c_ctrl_act_resp_clr       (w_done_que_clr[1]),
    .o_i2c_ctrl_act_cmd_clr              (w_ctrl_act_cmd_clr),
    .i_hw_wdata_i2c_ctrl_act_cmd_clr     (1'b0),
    .i_hw_we_i2c_ctrl_act_cmd_clr        (w_done_que_clr[0]),
    .o_i2c_ctrl_act_rec_low              (w_ctrl_act_rec_low),
    .i_hw_wdata_i2c_ctrl_act_rec_low     (1'b0),
    .i_hw_we_i2c_ctrl_act_rec_low        (w_done_rec_low),
    .o_i2c_ctrl_act_recover              (w_ctrl_act_recover),
    .i_hw_wdata_i2c_ctrl_act_recover     (1'b0),
    .i_hw_we_i2c_ctrl_act_recover        (w_done_recover),
    .o_i2c_ctrl_act_resume               (w_ctrl_act_resume),
    .i_hw_wdata_i2c_ctrl_act_resume      (1'b0),
    .i_hw_we_i2c_ctrl_act_resume         (w_done_resume),
    .o_i2c_ctrl_act_abort                (w_ctrl_act_abort),
    .i_hw_wdata_i2c_ctrl_act_abort       (1'b0),
    .i_hw_we_i2c_ctrl_act_abort          (w_done_abort),
    .i_i2c_ctrl_sts_cmd_state            (w_cmd_state),
    .i_i2c_ctrl_sts_alert                (~w_sts_pad[1]),
    .i_i2c_ctrl_sts_sda_in               (w_sts_pad[2]),
    .i_i2c_ctrl_sts_scl_in               (w_sts_pad[3]),
    .i_i2c_ctrl_sts_bus_busy             (w_sts_pad[0]),
    .i_i2c_ctrl_sts_own                  (w_sts_own),
    .i_i2c_ctrl_sts_halted               (w_halted),
    .i_i2c_ctrl_sts_busy                 (w_ctrl_active & ~w_halted),
    .i_i2c_lvl_rx_lvl                    (w_que_lvl[3]),
    .i_i2c_lvl_tx_lvl                    (w_que_lvl[2]),
    .i_i2c_lvl_resp_lvl                  (w_que_lvl[1][5:0]),
    .i_i2c_lvl_cmd_lvl                   (w_que_lvl[0][5:0]),
    .i_i2c_t_lvl_t_rx_lvl                (w_que_lvl[5]),
    .i_i2c_t_lvl_t_tx_lvl                (w_que_lvl[4]),
    .o_i2c_thr_rx_thr                    (w_thr_rx_thr),
    .o_i2c_thr_tx_thr                    (w_thr_tx_thr),
    .o_i2c_thr_resp_thr                  (w_thr_resp_thr),
    .o_i2c_t_thr_t_rx_thr                (w_t_thr_t_rx_thr),
    .o_i2c_t_thr_t_tx_thr                (w_t_thr_t_tx_thr),
    .o_i2c_dma_t_rx_dma                  (w_dma_t_rx_dma),
    .o_i2c_dma_t_tx_dma                  (w_dma_t_tx_dma),
    .o_i2c_dma_rx_dma                    (w_dma_rx_dma),
    .o_i2c_dma_tx_dma                    (w_dma_tx_dma),
    .o_i2c_pad_hs_flt                    (w_pad_hs_flt),
    .o_i2c_pad_fs_flt                    (w_pad_fs_flt),
    .o_i2c_irq_raw_abort_done            (w_irq_raw[13]),
    .i_hw_wdata_i2c_irq_raw_abort_done   (1'b1),
    .i_hw_we_i2c_irq_raw_abort_done      (w_irq_set[13]),
    .o_i2c_irq_raw_alert                 (w_irq_raw[12]),
    .i_hw_wdata_i2c_irq_raw_alert        (1'b1),
    .i_hw_we_i2c_irq_raw_alert           (w_irq_set[12]),
    .o_i2c_irq_raw_rec_fail              (w_irq_raw[11]),
    .i_hw_wdata_i2c_irq_raw_rec_fail     (1'b1),
    .i_hw_we_i2c_irq_raw_rec_fail        (w_irq_set[11]),
    .o_i2c_irq_raw_rec_done              (w_irq_raw[10]),
    .i_hw_wdata_i2c_irq_raw_rec_done     (1'b1),
    .i_hw_we_i2c_irq_raw_rec_done        (w_irq_set[10]),
    .o_i2c_irq_raw_ext_to                (w_irq_raw[9]),
    .i_hw_wdata_i2c_irq_raw_ext_to       (1'b1),
    .i_hw_we_i2c_irq_raw_ext_to          (w_irq_set[9]),
    .o_i2c_irq_raw_low_to                (w_irq_raw[8]),
    .i_hw_wdata_i2c_irq_raw_low_to       (1'b1),
    .i_hw_we_i2c_irq_raw_low_to          (w_irq_set[8]),
    .o_i2c_irq_raw_arb_lost              (w_irq_raw[7]),
    .i_hw_wdata_i2c_irq_raw_arb_lost     (1'b1),
    .i_hw_we_i2c_irq_raw_arb_lost        (w_irq_set[7]),
    .o_i2c_irq_raw_que_unf               (w_irq_raw[6]),
    .i_hw_wdata_i2c_irq_raw_que_unf      (1'b1),
    .i_hw_we_i2c_irq_raw_que_unf         (w_irq_set[6]),
    .o_i2c_irq_raw_que_ovf               (w_irq_raw[5]),
    .i_hw_wdata_i2c_irq_raw_que_ovf      (1'b1),
    .i_hw_we_i2c_irq_raw_que_ovf         (w_irq_set[5]),
    .o_i2c_irq_raw_rx_req                (w_irq_raw[4]),
    .i_hw_wdata_i2c_irq_raw_rx_req       (1'b1),
    .i_hw_we_i2c_irq_raw_rx_req          (w_irq_set[4]),
    .o_i2c_irq_raw_tx_req                (w_irq_raw[3]),
    .i_hw_wdata_i2c_irq_raw_tx_req       (1'b1),
    .i_hw_we_i2c_irq_raw_tx_req          (w_irq_set[3]),
    .o_i2c_irq_raw_cmd_empty             (w_irq_raw[2]),
    .i_hw_wdata_i2c_irq_raw_cmd_empty    (1'b1),
    .i_hw_we_i2c_irq_raw_cmd_empty       (w_irq_set[2]),
    .o_i2c_irq_raw_resp_err              (w_irq_raw[1]),
    .i_hw_wdata_i2c_irq_raw_resp_err     (1'b1),
    .i_hw_we_i2c_irq_raw_resp_err        (w_irq_set[1]),
    .o_i2c_irq_raw_resp_rdy              (w_irq_raw[0]),
    .i_hw_wdata_i2c_irq_raw_resp_rdy     (1'b1),
    .i_hw_we_i2c_irq_raw_resp_rdy        (w_irq_set[0]),
    .o_i2c_irq_en_abort_done             (w_irq_en[13]),
    .o_i2c_irq_en_alert                  (w_irq_en[12]),
    .o_i2c_irq_en_rec_fail               (w_irq_en[11]),
    .o_i2c_irq_en_rec_done               (w_irq_en[10]),
    .o_i2c_irq_en_ext_to                 (w_irq_en[9]),
    .o_i2c_irq_en_low_to                 (w_irq_en[8]),
    .o_i2c_irq_en_arb_lost               (w_irq_en[7]),
    .o_i2c_irq_en_que_unf                (w_irq_en[6]),
    .o_i2c_irq_en_que_ovf                (w_irq_en[5]),
    .o_i2c_irq_en_rx_req                 (w_irq_en[4]),
    .o_i2c_irq_en_tx_req                 (w_irq_en[3]),
    .o_i2c_irq_en_cmd_empty              (w_irq_en[2]),
    .o_i2c_irq_en_resp_err               (w_irq_en[1]),
    .o_i2c_irq_en_resp_rdy               (w_irq_en[0]),
    .o_i2c_irq_inj_abort_done            (w_irq_inj[13]),
    .o_i2c_irq_inj_alert                 (w_irq_inj[12]),
    .o_i2c_irq_inj_rec_fail              (w_irq_inj[11]),
    .o_i2c_irq_inj_rec_done              (w_irq_inj[10]),
    .o_i2c_irq_inj_ext_to                (w_irq_inj[9]),
    .o_i2c_irq_inj_low_to                (w_irq_inj[8]),
    .o_i2c_irq_inj_arb_lost              (w_irq_inj[7]),
    .o_i2c_irq_inj_que_unf               (w_irq_inj[6]),
    .o_i2c_irq_inj_que_ovf               (w_irq_inj[5]),
    .o_i2c_irq_inj_rx_req                (w_irq_inj[4]),
    .o_i2c_irq_inj_tx_req                (w_irq_inj[3]),
    .o_i2c_irq_inj_cmd_empty             (w_irq_inj[2]),
    .o_i2c_irq_inj_resp_err              (w_irq_inj[1]),
    .o_i2c_irq_inj_resp_rdy              (w_irq_inj[0]),
    .i_i2c_irq_sts_abort_done            (w_irq_sts[13]),
    .i_i2c_irq_sts_alert                 (w_irq_sts[12]),
    .i_i2c_irq_sts_rec_fail              (w_irq_sts[11]),
    .i_i2c_irq_sts_rec_done              (w_irq_sts[10]),
    .i_i2c_irq_sts_ext_to                (w_irq_sts[9]),
    .i_i2c_irq_sts_low_to                (w_irq_sts[8]),
    .i_i2c_irq_sts_arb_lost              (w_irq_sts[7]),
    .i_i2c_irq_sts_que_unf               (w_irq_sts[6]),
    .i_i2c_irq_sts_que_ovf               (w_irq_sts[5]),
    .i_i2c_irq_sts_rx_req                (w_irq_sts[4]),
    .i_i2c_irq_sts_tx_req                (w_irq_sts[3]),
    .i_i2c_irq_sts_cmd_empty             (w_irq_sts[2]),
    .i_i2c_irq_sts_resp_err              (w_irq_sts[1]),
    .i_i2c_irq_sts_resp_rdy              (w_irq_sts[0]),
    .o_i2c_t_irq_raw_t_arp_rst           (w_t_irq_raw[15]),
    .i_hw_wdata_i2c_t_irq_raw_t_arp_rst  (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_arp_rst     (w_t_irq_set[15]),
    .o_i2c_t_irq_raw_t_arp_addr          (w_t_irq_raw[14]),
    .i_hw_wdata_i2c_t_irq_raw_t_arp_addr (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_arp_addr    (w_t_irq_set[14]),
    .o_i2c_t_irq_raw_t_host_ntf          (w_t_irq_raw[13]),
    .i_hw_wdata_i2c_t_irq_raw_t_host_ntf (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_host_ntf    (w_t_irq_set[13]),
    .o_i2c_t_irq_raw_t_alert_ok          (w_t_irq_raw[12]),
    .i_hw_wdata_i2c_t_irq_raw_t_alert_ok (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_alert_ok    (w_t_irq_set[12]),
    .o_i2c_t_irq_raw_t_wake              (w_t_irq_raw[11]),
    .i_hw_wdata_i2c_t_irq_raw_t_wake     (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_wake        (w_t_irq_set[11]),
    .o_i2c_t_irq_raw_t_ext_to            (w_t_irq_raw[10]),
    .i_hw_wdata_i2c_t_irq_raw_t_ext_to   (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_ext_to      (w_t_irq_set[10]),
    .o_i2c_t_irq_raw_t_low_to            (w_t_irq_raw[9]),
    .i_hw_wdata_i2c_t_irq_raw_t_low_to   (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_low_to      (w_t_irq_set[9]),
    .o_i2c_t_irq_raw_t_arb               (w_t_irq_raw[8]),
    .i_hw_wdata_i2c_t_irq_raw_t_arb      (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_arb         (w_t_irq_set[8]),
    .o_i2c_t_irq_raw_t_pec_err           (w_t_irq_raw[7]),
    .i_hw_wdata_i2c_t_irq_raw_t_pec_err  (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_pec_err     (w_t_irq_set[7]),
    .o_i2c_t_irq_raw_t_ovf               (w_t_irq_raw[6]),
    .i_hw_wdata_i2c_t_irq_raw_t_ovf      (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_ovf         (w_t_irq_set[6]),
    .o_i2c_t_irq_raw_t_tx_wait           (w_t_irq_raw[5]),
    .i_hw_wdata_i2c_t_irq_raw_t_tx_wait  (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_tx_wait     (w_t_irq_set[5]),
    .o_i2c_t_irq_raw_t_ack_req           (w_t_irq_raw[4]),
    .i_hw_wdata_i2c_t_irq_raw_t_ack_req  (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_ack_req     (w_t_irq_set[4]),
    .o_i2c_t_irq_raw_t_tx_req            (w_t_irq_raw[3]),
    .i_hw_wdata_i2c_t_irq_raw_t_tx_req   (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_tx_req      (w_t_irq_set[3]),
    .o_i2c_t_irq_raw_t_rx_req            (w_t_irq_raw[2]),
    .i_hw_wdata_i2c_t_irq_raw_t_rx_req   (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_rx_req      (w_t_irq_set[2]),
    .o_i2c_t_irq_raw_t_stop              (w_t_irq_raw[1]),
    .i_hw_wdata_i2c_t_irq_raw_t_stop     (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_stop        (w_t_irq_set[1]),
    .o_i2c_t_irq_raw_t_match             (w_t_irq_raw[0]),
    .i_hw_wdata_i2c_t_irq_raw_t_match    (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_match       (w_t_irq_set[0]),
    .o_i2c_t_irq_en_t_arp_rst            (w_t_irq_en[15]),
    .o_i2c_t_irq_en_t_arp_addr           (w_t_irq_en[14]),
    .o_i2c_t_irq_en_t_host_ntf           (w_t_irq_en[13]),
    .o_i2c_t_irq_en_t_alert_ok           (w_t_irq_en[12]),
    .o_i2c_t_irq_en_t_wake               (w_t_irq_en[11]),
    .o_i2c_t_irq_en_t_ext_to             (w_t_irq_en[10]),
    .o_i2c_t_irq_en_t_low_to             (w_t_irq_en[9]),
    .o_i2c_t_irq_en_t_arb                (w_t_irq_en[8]),
    .o_i2c_t_irq_en_t_pec_err            (w_t_irq_en[7]),
    .o_i2c_t_irq_en_t_ovf                (w_t_irq_en[6]),
    .o_i2c_t_irq_en_t_tx_wait            (w_t_irq_en[5]),
    .o_i2c_t_irq_en_t_ack_req            (w_t_irq_en[4]),
    .o_i2c_t_irq_en_t_tx_req             (w_t_irq_en[3]),
    .o_i2c_t_irq_en_t_rx_req             (w_t_irq_en[2]),
    .o_i2c_t_irq_en_t_stop               (w_t_irq_en[1]),
    .o_i2c_t_irq_en_t_match              (w_t_irq_en[0]),
    .o_i2c_t_irq_inj_t_arp_rst           (w_t_irq_inj[15]),
    .o_i2c_t_irq_inj_t_arp_addr          (w_t_irq_inj[14]),
    .o_i2c_t_irq_inj_t_host_ntf          (w_t_irq_inj[13]),
    .o_i2c_t_irq_inj_t_alert_ok          (w_t_irq_inj[12]),
    .o_i2c_t_irq_inj_t_wake              (w_t_irq_inj[11]),
    .o_i2c_t_irq_inj_t_ext_to            (w_t_irq_inj[10]),
    .o_i2c_t_irq_inj_t_low_to            (w_t_irq_inj[9]),
    .o_i2c_t_irq_inj_t_arb               (w_t_irq_inj[8]),
    .o_i2c_t_irq_inj_t_pec_err           (w_t_irq_inj[7]),
    .o_i2c_t_irq_inj_t_ovf               (w_t_irq_inj[6]),
    .o_i2c_t_irq_inj_t_tx_wait           (w_t_irq_inj[5]),
    .o_i2c_t_irq_inj_t_ack_req           (w_t_irq_inj[4]),
    .o_i2c_t_irq_inj_t_tx_req            (w_t_irq_inj[3]),
    .o_i2c_t_irq_inj_t_rx_req            (w_t_irq_inj[2]),
    .o_i2c_t_irq_inj_t_stop              (w_t_irq_inj[1]),
    .o_i2c_t_irq_inj_t_match             (w_t_irq_inj[0]),
    .i_i2c_t_irq_sts_t_arp_rst           (w_t_irq_sts[15]),
    .i_i2c_t_irq_sts_t_arp_addr          (w_t_irq_sts[14]),
    .i_i2c_t_irq_sts_t_host_ntf          (w_t_irq_sts[13]),
    .i_i2c_t_irq_sts_t_alert_ok          (w_t_irq_sts[12]),
    .i_i2c_t_irq_sts_t_wake              (w_t_irq_sts[11]),
    .i_i2c_t_irq_sts_t_ext_to            (w_t_irq_sts[10]),
    .i_i2c_t_irq_sts_t_low_to            (w_t_irq_sts[9]),
    .i_i2c_t_irq_sts_t_arb               (w_t_irq_sts[8]),
    .i_i2c_t_irq_sts_t_pec_err           (w_t_irq_sts[7]),
    .i_i2c_t_irq_sts_t_ovf               (w_t_irq_sts[6]),
    .i_i2c_t_irq_sts_t_tx_wait           (w_t_irq_sts[5]),
    .i_i2c_t_irq_sts_t_ack_req           (w_t_irq_sts[4]),
    .i_i2c_t_irq_sts_t_tx_req            (w_t_irq_sts[3]),
    .i_i2c_t_irq_sts_t_rx_req            (w_t_irq_sts[2]),
    .i_i2c_t_irq_sts_t_stop              (w_t_irq_sts[1]),
    .i_i2c_t_irq_sts_t_match             (w_t_irq_sts[0]),
    .o_i2c_s_irq_raw_s_fsm               (w_s_irq_raw[3]),
    .i_hw_wdata_i2c_s_irq_raw_s_fsm      (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_fsm         (w_s_irq_set[3]),
    .o_i2c_s_irq_raw_s_que_par           (w_s_irq_raw[2]),
    .i_hw_wdata_i2c_s_irq_raw_s_que_par  (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_que_par     (w_s_irq_set[2]),
    .o_i2c_s_irq_raw_s_reg_par           (w_s_irq_raw[1]),
    .i_hw_wdata_i2c_s_irq_raw_s_reg_par  (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_reg_par     (w_s_irq_set[1]),
    .o_i2c_s_irq_raw_s_apb_par           (w_s_irq_raw[0]),
    .i_hw_wdata_i2c_s_irq_raw_s_apb_par  (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_apb_par     (w_s_irq_set[0]),
    .o_i2c_s_irq_en_s_fsm                (w_s_irq_en[3]),
    .o_i2c_s_irq_en_s_que_par            (w_s_irq_en[2]),
    .o_i2c_s_irq_en_s_reg_par            (w_s_irq_en[1]),
    .o_i2c_s_irq_en_s_apb_par            (w_s_irq_en[0]),
    .o_i2c_s_irq_inj_s_fsm               (w_s_irq_inj[3]),
    .o_i2c_s_irq_inj_s_que_par           (w_s_irq_inj[2]),
    .o_i2c_s_irq_inj_s_reg_par           (w_s_irq_inj[1]),
    .o_i2c_s_irq_inj_s_apb_par           (w_s_irq_inj[0]),
    .i_i2c_s_irq_sts_s_fsm               (w_s_irq_sts[3]),
    .i_i2c_s_irq_sts_s_que_par           (w_s_irq_sts[2]),
    .i_i2c_s_irq_sts_s_reg_par           (w_s_irq_sts[1]),
    .i_i2c_s_irq_sts_s_apb_par           (w_s_irq_sts[0]),
    .o_i2c_tm_scl_high                   (w_tm_scl_high),
    .o_i2c_tm_scl_low                    (w_tm_scl_low),
    .o_i2c_tm_sta_sta_su                 (w_tm_sta_sta_su),
    .o_i2c_tm_sta_sta_hd                 (w_tm_sta_sta_hd),
    .o_i2c_tm_sto_buf                    (w_tm_sto_buf),
    .o_i2c_tm_sto_sto_su                 (w_tm_sto_sto_su),
    .o_i2c_tm_sda_dat_su                 (w_tm_sda_dat_su),
    .o_i2c_tm_sda_dat_hd                 (w_tm_sda_dat_hd),
    .o_i2c_tm_hs_scl_hs_high             (w_tm_hs_scl_hs_high),
    .o_i2c_tm_hs_scl_hs_low              (w_tm_hs_scl_hs_low),
    .o_i2c_tm_hs_sda_hs_dat_su           (w_tm_hs_sda_hs_dat_su),
    .o_i2c_tm_hs_sda_hs_dat_hd           (w_tm_hs_sda_hs_dat_hd),
    .o_i2c_tm_hs_sda_hs_cond             (w_tm_hs_sda_hs_cond),
    .o_i2c_tm_tick_tick                  (w_tm_tick_tick),
    .o_i2c_to_low_idle                   (w_to_low_idle),
    .o_i2c_to_low_low_max                (w_to_low_low_max),
    .o_i2c_to_ext_ext_ctrl               (w_to_ext_ext_ctrl),
    .o_i2c_to_ext_ext_tgt                (w_to_ext_ext_tgt),
    .o_i2c_cmd_len                       (w_cmd_len),
    .i_hw_clr_i2c_cmd_len                (1'b0),
    .o_i2c_cmd_blk                       (w_cmd_blk),
    .i_hw_clr_i2c_cmd_blk                (1'b0),
    .o_i2c_cmd_hs                        (w_cmd_hs),
    .i_hw_clr_i2c_cmd_hs                 (1'b0),
    .o_i2c_cmd_pec                       (w_cmd_pec),
    .i_hw_clr_i2c_cmd_pec                (1'b0),
    .o_i2c_cmd_stop                      (w_cmd_stop),
    .i_hw_clr_i2c_cmd_stop               (1'b0),
    .o_i2c_cmd_addr10                    (w_cmd_addr10),
    .i_hw_clr_i2c_cmd_addr10             (1'b0),
    .o_i2c_cmd_addr                      (w_cmd_addr),
    .i_hw_clr_i2c_cmd_addr               (1'b0),
    .o_i2c_cmd_rnw                       (w_cmd_rnw),
    .i_hw_clr_i2c_cmd_rnw                (1'b0),
    .i_i2c_resp_count                    (w_resp_rdata[28:13]),
    .i_i2c_resp_seq                      (w_resp_rdata[12:5]),
    .i_i2c_resp_valid                    (w_resp_rdata[4]),
    .i_i2c_resp_err                      (w_resp_rdata[3:0]),
    .o_i2c_tx_wdata                      (w_tx_wdata),
    .i_hw_clr_i2c_tx_wdata               (1'b0),
    .i_i2c_rx_rdata                      (w_rx_rdata),
    .o_i2c_t_tx_t_last                   (w_t_tx_t_last),
    .i_hw_clr_i2c_t_tx_t_last            (1'b0),
    .o_i2c_t_tx_t_wdata                  (w_t_tx_t_wdata),
    .i_hw_clr_i2c_t_tx_t_wdata           (1'b0),
    .i_i2c_t_rx_t_valid                  (w_t_rx_rdata[15]),
    .i_i2c_t_rx_t_src                    (w_t_rx_rdata[14:12]),
    .i_i2c_t_rx_t_kind                   (w_t_rx_rdata[11:8]),
    .i_i2c_t_rx_t_rdata                  (w_t_rx_rdata[7:0]),
    .o_i2c_t_ctrl_arp_ack                (w_t_ctrl_arp_ack),
    .o_i2c_t_ctrl_t_pec                  (w_t_ctrl_t_pec),
    .o_i2c_t_ctrl_arp_en                 (w_t_ctrl_arp_en),
    .o_i2c_t_ctrl_host_en                (w_t_ctrl_host_en),
    .o_i2c_t_ctrl_gc_en                  (w_t_ctrl_gc_en),
    .o_i2c_t_ctrl_hs_tgt                 (w_t_ctrl_hs_tgt),
    .o_i2c_t_ctrl_tx_empty_ff            (w_t_ctrl_tx_empty_ff),
    .o_i2c_t_ctrl_rx_full_nack           (w_t_ctrl_rx_full_nack),
    .o_i2c_t_ctrl_ack_byte               (w_t_ctrl_ack_byte),
    .o_i2c_t_ctrl_ack_addr               (w_t_ctrl_ack_addr),
    .o_i2c_t_ack_ack_val                 (w_t_ack_ack_val),
    .o_i2c_t_ack_go                      (w_t_ack_go),
    .i_hw_wdata_i2c_t_ack_go             (1'b0),
    .i_hw_we_i2c_t_ack_go                (w_done_go),
    .o_i2c_t_pec_pec_pos                 (w_t_pec_pec_pos),
    .i_i2c_t_wake_wake_sts               (w_sts_wake),
    .o_i2c_t_wake_arm                    (w_t_wake_arm),
    .i_hw_wdata_i2c_t_wake_arm           (1'b0),
    .i_hw_we_i2c_t_wake_arm              (w_done_arm),
    .o_i2c_t_alert_alert_addr            (w_t_alert_alert_addr),
    .o_i2c_t_alert_req                   (w_t_alert_req),
    .i_hw_wdata_i2c_t_alert_req          (1'b0),
    .i_hw_we_i2c_t_alert_req             (w_done_alert),
    .i_i2c_t_sts_t_cnt                   (w_sts_cnt),
    .i_i2c_t_sts_t_tx_hold               (w_sts_tx_hold),
    .i_i2c_t_sts_t_ack_hold              (w_sts_ack_hold),
    .i_i2c_t_sts_t_busy                  (w_sts_busy),
    .i_i2c_t_sts_t_crc_ok                (w_sts_crc_ok),
    .i_i2c_t_sts_tgt_state               (w_tgt_state),
    .o_i2c_t_addr_a_en                   (w_t_addr_a_en),
    .i_hw_wdata_i2c_t_addr_a_en          (PARA_TGT_ADDR_NUM'(w_arp_en)),
    .i_hw_we_i2c_t_addr_a_en             (PARA_TGT_ADDR_NUM'(w_arp_we)),
    .o_i2c_t_addr_a_ten                  (w_t_addr_a_ten),
    .o_i2c_t_addr_a_mask                 (w_t_addr_a_mask),
    .o_i2c_t_addr_a_addr                 (w_t_addr_a_addr),
    .i_hw_wdata_i2c_t_addr_a_addr        ((PARA_TGT_ADDR_NUM * 10)'(w_arp_addr)),
    .i_hw_we_i2c_t_addr_a_addr           (PARA_TGT_ADDR_NUM'(w_arp_we)),
    .o_i2c_arp_dta_en                    (w_arp_dta_en),
    .o_i2c_arp_dta_addr                  (w_arp_dta_addr),
    .o_i2c_arp_addr_type                 (w_arp_addr_type),
    .o_i2c_arp_av                        (w_arp_av_bit),
    .i_hw_wdata_i2c_arp_av               (w_arp_av),
    .i_hw_we_i2c_arp_av                  (w_arp_we),
    .o_i2c_arp_ar                        (w_arp_ar_bit),
    .i_hw_wdata_i2c_arp_ar               (w_arp_ar),
    .i_hw_we_i2c_arp_ar                  (w_arp_we),
    .o_i2c_arp_udid_0_udid               (w_udid[31:0]),
    .o_i2c_arp_udid_1_udid               (w_udid[63:32]),
    .o_i2c_arp_udid_2_udid               (w_udid[95:64]),
    .o_i2c_arp_udid_3_udid               (w_udid[127:96]),
    .o_i2c_inj_inj_arb                   (w_inj_arb),
    .i_hw_wdata_i2c_inj_inj_arb          (1'b0),
    .i_hw_we_i2c_inj_inj_arb             (w_done_inj_arb),
    .o_i2c_inj_inj_nack                  (w_inj_nack),
    .i_hw_wdata_i2c_inj_inj_nack         (1'b0),
    .i_hw_we_i2c_inj_inj_nack            (w_done_inj_nack),
    .o_i2c_inj_inj_pec                   (w_inj_pec),
    .i_hw_wdata_i2c_inj_inj_pec          (1'b0),
    .i_hw_we_i2c_inj_inj_pec             (w_done_inj_pec | w_t_done_inj_pec),
    .o_i2c_inj_inj_que                   (w_inj_que),
    .i_hw_wdata_i2c_inj_inj_que          (1'b0),
    .i_hw_we_i2c_inj_inj_que             (w_done_inj_que),
    .o_i2c_inj_inj_reg                   (w_inj_reg),
    .i_hw_wdata_i2c_inj_inj_reg          (1'b0),
    .i_hw_we_i2c_inj_inj_reg             (w_done_inj_reg),
    .o_i2c_inj_inj_scl                   (w_inj_scl),
    .i_hw_wdata_i2c_inj_inj_scl          (1'b0),
    .i_hw_we_i2c_inj_inj_scl             (w_inj_scl & w_low_to)
  );

  // Host logic: queues, interrupts, DMA requests and register parity.
  m_i2c_host #(
    .PARA_EN_CTRL     (PARA_EN_CTRL),
    .PARA_EN_TGT      (PARA_EN_TGT),
    .PARA_DATA_PAR_EN (PARA_DATA_PAR_EN),
    .PARA_CMD_DEPTH   (PARA_CMD_DEPTH),
    .PARA_DATA_DEPTH  (PARA_DATA_DEPTH),
    .PARA_T_TX_DEPTH  (PARA_T_TX_DEPTH),
    .PARA_T_RX_DEPTH  (PARA_T_RX_DEPTH)
  ) u_host (
    .i_clk_core      (i_clk_core),
    .i_rst_n_core    (w_rst_n_core),
    .i_reg_wr_en     (w_reg_wr_en),
    .i_reg_wr_addr   (w_reg_wr_addr),
    .i_reg_rd_en     (w_reg_rd_en),
    .i_reg_rd_addr   (w_reg_rd_addr),
    .i_cmd_wdata     ({w_cmd_len, w_cmd_blk, w_cmd_hs, w_cmd_pec, w_cmd_stop, w_cmd_addr10, w_cmd_addr,
    w_cmd_rnw}),
    .i_tx_wdata      (w_tx_wdata),
    .i_t_tx_wdata    ({w_t_tx_t_last, w_t_tx_t_wdata}),
    .o_resp_rdata    (w_resp_rdata),
    .o_rx_rdata      (w_rx_rdata),
    .o_t_rx_rdata    (w_t_rx_rdata),
    .i_que_clr       ({w_ctrl_act_t_rx_clr, w_ctrl_act_t_tx_clr, w_ctrl_act_rx_clr, w_ctrl_act_tx_clr,
    w_ctrl_act_resp_clr, w_ctrl_act_cmd_clr}),
    .o_done_que_clr  (w_done_que_clr),
    .o_que_lvl       (w_que_lvl),
    .o_cmd_valid     (w_cmd_valid),
    .o_cmd_data      (w_cmd_data),
    .o_cmd_perr      (w_cmd_perr),
    .i_cmd_ready     (w_cmd_ready),
    .o_tx_valid      (w_tx_valid),
    .o_tx_data       (w_tx_data),
    .o_tx_perr       (w_tx_perr),
    .i_tx_ready      (w_tx_ready),
    .i_rx_valid      (w_rx_valid),
    .i_rx_data       (w_rx_data),
    .o_rx_ready      (w_rx_ready),
    .i_resp_valid    (w_resp_valid),
    .i_resp_data     (w_resp_data),
    .o_resp_ready    (w_resp_ready),
    .o_t_tx_valid    (w_t_tx_valid),
    .o_t_tx_data     (w_t_tx_data),
    .o_t_tx_perr     (w_t_tx_perr),
    .i_t_tx_ready    (w_t_tx_ready),
    .i_t_tx_flush    (w_t_tx_flush),
    .i_t_rx_valid    (w_t_rx_valid),
    .i_t_rx_data     (w_t_rx_data),
    .o_t_rx_ready    (w_t_rx_ready),
    .i_cfg_ctrl_en   (w_config_ctrl_en),
    .i_ctrl_active   (w_ctrl_active),
    .o_ctrl_en_we    (w_ctrl_en_we),
    .o_ctrl_en_wdata (w_ctrl_en_wdata),
    .o_ctrl_run      (w_ctrl_run),
    .o_ctrl_on       (w_ctrl_on),
    .i_cfg_tgt_en    (w_config_tgt_en),
    .i_tgt_active    (w_tgt_active),
    .o_tgt_en_we     (w_tgt_en_we),
    .o_tgt_en_wdata  (w_tgt_en_wdata),
    .o_tgt_run       (w_tgt_run),
    .o_tgt_on        (w_tgt_on),
    .i_arp_load      (w_arp_load),
    .o_arp_we        (w_arp_we),
    .i_prot_data     (w_prot_data),
    .i_inj_que       (w_inj_que),
    .i_inj_reg       (w_inj_reg),
    .o_done_inj_que  (w_done_inj_que),
    .o_done_inj_reg  (w_done_inj_reg),
    .i_cfg_resp_thr  (w_thr_resp_thr),
    .i_cfg_tx_thr    (w_thr_tx_thr),
    .i_cfg_rx_thr    (w_thr_rx_thr),
    .i_cfg_t_tx_thr  (w_t_thr_t_tx_thr),
    .i_cfg_t_rx_thr  (w_t_thr_t_rx_thr),
    .i_cfg_dma_en    ({w_dma_t_rx_dma, w_dma_t_tx_dma, w_dma_rx_dma, w_dma_tx_dma}),
    .i_dma_ack       ({i_dma_tgt_rx_ack, i_dma_tgt_tx_ack, i_dma_rx_ack, i_dma_tx_ack}),
    .o_dma_req       ({o_dma_tgt_rx_req, o_dma_tgt_tx_req, o_dma_rx_req, o_dma_tx_req}),
    .i_ev_resp_err   (w_ev_resp_err),
    .i_ev_arb_lost   (w_ev_arb_lost),
    .i_ev_low_to     (w_ev_low_to),
    .i_ev_ext_to     (w_ev_ext_to),
    .i_ev_rec_done   (w_ev_rec_done),
    .i_ev_rec_fail   (w_ev_rec_fail),
    .i_ev_abort_done (w_done_abort),
    .i_alert_n       (w_sts_pad[1]),
    .i_tgt_event     (w_tgt_event),
    .i_ev_apb_par    (w_ev_apb_par),
    .i_fsm_err       (w_cmd_fsm_err | w_bit_fsm_err | w_tgt_fsm_err),
    .i_irq_raw       (w_irq_raw),
    .i_irq_en        (w_irq_en),
    .i_irq_inj       (w_irq_inj),
    .o_irq_set       (w_irq_set),
    .o_irq_sts       (w_irq_sts),
    .i_t_irq_raw     (w_t_irq_raw),
    .i_t_irq_en      (w_t_irq_en),
    .i_t_irq_inj     (w_t_irq_inj),
    .o_t_irq_set     (w_t_irq_set),
    .o_t_irq_sts     (w_t_irq_sts),
    .i_s_irq_raw     (w_s_irq_raw),
    .i_s_irq_en      (w_s_irq_en),
    .i_s_irq_inj     (w_s_irq_inj),
    .o_s_irq_set     (w_s_irq_set),
    .o_s_irq_sts     (w_s_irq_sts),
    .o_int_ctrl      (o_int_ctrl),
    .o_int_tgt       (o_int_tgt),
    .o_int_safe      (o_int_safe)
  );

  // Controller role.
  if (PARA_EN_CTRL != '0) begin : gen_ctrl
    // Command engine: commands, bytes, checksum, repeats and responses.
    m_i2c_ctrl_cmd #(
      .PARA_EN_HS  (PARA_EN_HS),
      .PARA_EN_UFM (PARA_EN_UFM)
    ) u_ctrl_cmd (
      .i_clk_core       (i_clk_core),
      .i_rst_n_core     (w_rst_n_core),
      .i_cmd_valid      (w_cmd_valid),
      .i_cmd_data       (w_cmd_data),
      .i_cmd_perr       (w_cmd_perr),
      .o_cmd_ready      (w_cmd_ready),
      .i_tx_valid       (w_tx_valid),
      .i_tx_data        (w_tx_data),
      .i_tx_perr        (w_tx_perr),
      .o_tx_ready       (w_tx_ready),
      .o_rx_valid       (w_rx_valid),
      .o_rx_data        (w_rx_data),
      .i_rx_ready       (w_rx_ready),
      .o_resp_valid     (w_resp_valid),
      .o_resp_data      (w_resp_data),
      .i_resp_ready     (w_resp_ready),
      .i_act_abort      (w_ctrl_act_abort),
      .i_act_resume     (w_ctrl_act_resume),
      .i_act_recover    (w_ctrl_act_recover),
      .i_act_rec_low    (w_ctrl_act_rec_low),
      .o_done_abort     (w_done_abort),
      .o_done_resume    (w_done_resume),
      .o_done_recover   (w_done_recover),
      .o_done_rec_low   (w_done_rec_low),
      .i_inj_arb        (w_inj_arb),
      .i_inj_nack       (w_inj_nack),
      .i_inj_pec        (w_inj_pec),
      .o_done_inj_arb   (w_done_inj_arb),
      .o_done_inj_nack  (w_done_inj_nack),
      .o_done_inj_pec   (w_done_inj_pec),
      .o_ev_resp_err    (w_ev_resp_err),
      .o_ev_arb_lost    (w_ev_arb_lost),
      .o_ev_low_to      (w_ev_low_to),
      .o_ev_ext_to      (w_ev_ext_to),
      .o_ev_rec_done    (w_ev_rec_done),
      .o_ev_rec_fail    (w_ev_rec_fail),
      .o_fsm_err        (w_cmd_fsm_err),
      .o_sts_state      (w_cmd_state),
      .o_sts_own        (w_sts_own),
      .o_ctrl_active    (w_ctrl_active),
      .o_bit_valid      (w_bit_valid),
      .o_bit_op         (w_bit_op),
      .o_bit_data       (w_bit_data),
      .o_bit_hs         (w_bit_hs),
      .o_bit_cancel     (w_bit_cancel),
      .o_bit_inj_arb    (w_bit_inj_arb),
      .i_bit_ready      (w_bit_ready),
      .i_bit_done       (w_bit_done),
      .i_bit_rdata      (w_bit_rdata),
      .i_bit_err        (w_bit_err),
      .i_scl_flt        (w_scl_flt),
      .i_sda_flt        (w_sda_flt),
      .i_tick           (w_tick),
      .i_cfg_run        (w_ctrl_run),
      .i_cfg_speed      (w_config_speed),
      .i_cfg_start_byte (w_config_start_byte),
      .i_cfg_hs_code    (w_ctrl_cfg_hs_code),
      .i_cfg_retry_nack (w_ctrl_cfg_retry_nack),
      .i_cfg_retry_arb  (w_ctrl_cfg_retry_arb),
      .i_cfg_nack_go    (w_ctrl_cfg_nack_go)
    );

    // Bit engine: START, bits and STOP on the bus.
    m_i2c_ctrl_bit #(
      .PARA_EN_HS  (PARA_EN_HS),
      .PARA_EN_UFM (PARA_EN_UFM)
    ) u_ctrl_bit (
      .i_clk_core      (i_clk_core),
      .i_rst_n_core    (w_rst_n_core),
      .i_bit_valid     (w_bit_valid),
      .i_bit_op        (w_bit_op),
      .i_bit_data      (w_bit_data),
      .i_bit_hs        (w_bit_hs),
      .i_bit_cancel    (w_bit_cancel),
      .i_bit_inj_arb   (w_bit_inj_arb),
      .o_bit_ready     (w_bit_ready),
      .o_bit_done      (w_bit_done),
      .o_bit_rdata     (w_bit_rdata),
      .o_bit_err       (w_bit_err),
      .o_fsm_err       (w_bit_fsm_err),
      .o_ctrl_scl      (w_ctrl_scl),
      .o_ctrl_sda      (w_ctrl_sda),
      .o_ctrl_cs_en    (w_ctrl_cs_en),
      .o_ctrl_hs       (w_ctrl_hs),
      .o_ctrl_rls      (w_ctrl_rls),
      .i_scl_flt       (w_scl_flt),
      .i_sda_flt       (w_sda_flt),
      .i_bus_busy      (w_bus_busy),
      .i_low_to        (w_low_to),
      .i_tick          (w_tick),
      .i_cfg_speed     (w_config_speed),
      .i_cfg_high      (w_tm_scl_high),
      .i_cfg_low       (w_tm_scl_low),
      .i_cfg_sta_su    (w_tm_sta_sta_su),
      .i_cfg_sta_hd    (w_tm_sta_sta_hd),
      .i_cfg_buf       (w_tm_sto_buf),
      .i_cfg_sto_su    (w_tm_sto_sto_su),
      .i_cfg_dat_su    (w_tm_sda_dat_su),
      .i_cfg_dat_hd    (w_tm_sda_dat_hd),
      .i_cfg_hs_high   (w_tm_hs_scl_hs_high),
      .i_cfg_hs_low    (w_tm_hs_scl_hs_low),
      .i_cfg_hs_dat_su (w_tm_hs_sda_hs_dat_su),
      .i_cfg_hs_dat_hd (w_tm_hs_sda_hs_dat_hd),
      .i_cfg_hs_cond   (w_tm_hs_sda_hs_cond),
      .i_cfg_ext_ctrl  (w_to_ext_ext_ctrl),
      .i_cfg_low_max   (w_to_low_low_max)
    );
  end else begin : gen_no_ctrl
    // Without the controller role the lines are released and requests are dropped at once.
    assign w_cmd_ready     = 1'b0;
    assign w_tx_ready      = 1'b0;
    assign w_rx_valid      = 1'b0;
    assign w_rx_data       = '0;
    assign w_resp_valid    = 1'b0;
    assign w_resp_data     = '0;
    assign w_done_abort    = w_ctrl_act_abort;
    assign w_done_resume   = w_ctrl_act_resume;
    assign w_done_recover  = w_ctrl_act_recover;
    assign w_done_rec_low  = w_ctrl_act_rec_low;
    assign w_done_inj_arb  = w_inj_arb;
    assign w_done_inj_nack = w_inj_nack;
    assign w_done_inj_pec  = w_inj_pec & (PARA_EN_TGT == '0);
    assign w_ev_resp_err   = 1'b0;
    assign w_ev_arb_lost   = 1'b0;
    assign w_ev_low_to     = 1'b0;
    assign w_ev_ext_to     = 1'b0;
    assign w_ev_rec_done   = 1'b0;
    assign w_ev_rec_fail   = 1'b0;
    assign w_cmd_fsm_err   = 1'b0;
    assign w_cmd_state     = '0;
    assign w_sts_own       = 1'b0;
    assign w_ctrl_active   = 1'b0;
    assign w_bit_valid     = 1'b0;
    assign w_bit_op        = '0;
    assign w_bit_data      = 1'b0;
    assign w_bit_hs        = 1'b0;
    assign w_bit_cancel    = 1'b0;
    assign w_bit_inj_arb   = 1'b0;
    assign w_bit_ready     = 1'b0;
    assign w_bit_done      = 1'b0;
    assign w_bit_rdata     = 1'b0;
    assign w_bit_err       = '0;
    assign w_bit_fsm_err   = 1'b0;
    assign w_ctrl_scl      = 1'b1;
    assign w_ctrl_sda      = 1'b1;
    assign w_ctrl_cs_en    = 1'b0;
    assign w_ctrl_hs       = 1'b0;
    assign w_ctrl_rls      = 1'b0;
  end

  // Target role.
  if (PARA_EN_TGT != '0) begin : gen_tgt
    // Target engine.
    m_i2c_tgt #(
      .PARA_EN_HS        (PARA_EN_HS),
      .PARA_EN_WAKE      (PARA_EN_WAKE),
      .PARA_ARP_HW       (PARA_ARP_HW),
      .PARA_TGT_ADDR_NUM (PARA_TGT_ADDR_NUM)
    ) u_tgt (
      .i_clk_core         (i_clk_core),
      .i_rst_n_core       (w_rst_n_core),
      .i_t_tx_valid       (w_t_tx_valid),
      .i_t_tx_data        (w_t_tx_data),
      .i_t_tx_perr        (w_t_tx_perr),
      .o_t_tx_ready       (w_t_tx_ready),
      .o_t_tx_flush       (w_t_tx_flush),
      .o_t_rx_valid       (w_t_rx_valid),
      .o_t_rx_data        (w_t_rx_data),
      .i_t_rx_ready       (w_t_rx_ready),
      .i_act_go           (w_t_ack_go),
      .i_act_ack_val      (w_t_ack_ack_val),
      .i_act_arm          (w_t_wake_arm),
      .i_act_alert        (w_t_alert_req),
      .i_inj_pec          (w_inj_pec),
      .o_done_go          (w_done_go),
      .o_done_arm         (w_done_arm),
      .o_done_alert       (w_done_alert),
      .o_done_inj_pec     (w_t_done_inj_pec),
      .o_tgt_event        (w_tgt_event),
      .o_fsm_err          (w_tgt_fsm_err),
      .o_sts_state        (w_tgt_state),
      .o_sts_crc_ok       (w_sts_crc_ok),
      .o_sts_busy         (w_sts_busy),
      .o_sts_ack_hold     (w_sts_ack_hold),
      .o_sts_tx_hold      (w_sts_tx_hold),
      .o_sts_cnt          (w_sts_cnt),
      .o_sts_wake         (w_sts_wake),
      .o_tgt_active       (w_tgt_active),
      .o_arp_load         (w_arp_load),
      .o_arp_en           (w_arp_en),
      .o_arp_addr         (w_arp_addr),
      .o_arp_av           (w_arp_av),
      .o_arp_ar           (w_arp_ar),
      .i_arp_load_ack     (w_arp_we),
      .o_tgt_scl          (w_tgt_scl),
      .o_tgt_sda          (w_tgt_sda),
      .o_tgt_hs           (w_tgt_hs),
      .o_alert_req        (w_alert_req),
      .i_scl_flt          (w_scl_flt),
      .i_sda_flt          (w_sda_flt),
      .i_ev_start         (w_ev_start),
      .i_ev_stop          (w_ev_stop),
      .i_ev_rise          (w_ev_rise),
      .i_ev_fall          (w_ev_fall),
      .i_bus_busy         (w_bus_busy),
      .i_low_to           (w_low_to),
      .i_tick             (w_tick),
      .o_wake_arm         (w_wake_arm),
      .i_wake_hold        (w_wake_hold),
      .i_wake_byte        (w_wake_byte),
      .i_ctrl_active      (w_ctrl_active),
      .o_clk_core_idle    (o_clk_core_idle),
      .i_cfg_run          (w_tgt_run),
      .i_cfg_ack_addr     (w_t_ctrl_ack_addr),
      .i_cfg_ack_byte     (w_t_ctrl_ack_byte),
      .i_cfg_arp_ack      (w_t_ctrl_arp_ack),
      .i_cfg_rx_full_nack (w_t_ctrl_rx_full_nack),
      .i_cfg_tx_empty_ff  (w_t_ctrl_tx_empty_ff),
      .i_cfg_hs_tgt       (w_t_ctrl_hs_tgt),
      .i_cfg_gc_en        (w_t_ctrl_gc_en),
      .i_cfg_host_en      (w_t_ctrl_host_en),
      .i_cfg_arp_en       (w_t_ctrl_arp_en),
      .i_cfg_t_pec        (w_t_ctrl_t_pec),
      .i_cfg_pec_pos      (w_t_pec_pec_pos),
      .i_cfg_alert_addr   (w_t_alert_alert_addr),
      .i_cfg_dat_su       (w_tm_sda_dat_su),
      .i_cfg_dat_hd       (w_tm_sda_dat_hd),
      .i_cfg_hs_dat_su    (w_tm_hs_sda_hs_dat_su),
      .i_cfg_hs_dat_hd    (w_tm_hs_sda_hs_dat_hd),
      .i_cfg_ext_tgt      (w_to_ext_ext_tgt),
      .i_cfg_a_en         (w_t_addr_a_en),
      .i_cfg_a_ten        (w_t_addr_a_ten),
      .i_cfg_a_mask       (w_t_addr_a_mask),
      .i_cfg_a_addr       (w_t_addr_a_addr),
      .i_cfg_dta_en       (w_arp_dta_en),
      .i_cfg_dta_addr     (w_arp_dta_addr),
      .i_cfg_addr_type    (w_arp_addr_type),
      .i_cfg_av           (w_arp_av_bit),
      .i_cfg_ar           (w_arp_ar_bit),
      .i_cfg_udid         (w_udid)
    );
  end else begin : gen_no_tgt
    // Without the target role the lines are released and requests are dropped at once.
    assign w_t_tx_ready     = 1'b0;
    assign w_t_tx_flush     = 1'b0;
    assign w_t_rx_valid     = 1'b0;
    assign w_t_rx_data      = '0;
    assign w_done_go        = w_t_ack_go;
    assign w_done_arm       = w_t_wake_arm;
    assign w_done_alert     = w_t_alert_req;
    assign w_t_done_inj_pec = 1'b0;
    assign w_tgt_event      = '0;
    assign w_tgt_fsm_err    = 1'b0;
    assign w_tgt_state      = '0;
    assign w_sts_crc_ok     = 1'b0;
    assign w_sts_busy       = 1'b0;
    assign w_sts_ack_hold   = 1'b0;
    assign w_sts_tx_hold    = 1'b0;
    assign w_sts_cnt        = '0;
    assign w_sts_wake       = '0;
    assign w_tgt_active     = 1'b0;
    assign w_arp_load       = 1'b0;
    assign w_arp_en         = 1'b0;
    assign w_arp_addr       = '0;
    assign w_arp_av         = 1'b0;
    assign w_arp_ar         = 1'b0;
    assign w_tgt_scl        = 1'b1;
    assign w_tgt_sda        = 1'b1;
    assign w_tgt_hs         = 1'b0;
    assign w_alert_req      = 1'b0;
    assign w_wake_arm       = 1'b0;
    assign o_clk_core_idle = 1'b0;
  end

  // Wake-up detector, clocked by the bus.
  if (PARA_EN_WAKE != '0) begin : gen_wake
    // Address search without the core clock.
    m_i2c_tgt_wake #(
      .PARA_TGT_ADDR_NUM (PARA_TGT_ADDR_NUM)
    ) u_tgt_wake (
      .i_clk_scl        (w_clk_scl),
      .i_clk_sda_n      (w_clk_sda_n),
      .i_rst_n_core     (w_rst_n_core),
      .i_rst_n_dft_scan (i_rst_n_dft_scan),
      .i_dft_scan_mode  (i_dft_scan_mode),
      .i_scl_pin        (i_pad_scl),
      .i_sda_pin        (i_pad_sda),
      .i_wake_arm       (w_wake_arm),
      .o_wake_hold      (w_wake_hold),
      .o_wake_byte      (w_wake_byte),
      .o_wake_scl_low   (w_wake_scl_low),
      .o_wake_req       (o_wake_req),
      .i_cfg_a_en       (w_t_addr_a_en),
      .i_cfg_a_ten      (w_t_addr_a_ten),
      .i_cfg_a_mask     (w_t_addr_a_mask),
      .i_cfg_a_addr     (w_t_addr_a_addr),
      .i_cfg_gc_en      (w_t_ctrl_gc_en),
      .i_cfg_host_en    (w_t_ctrl_host_en),
      .i_cfg_arp_en     (w_t_ctrl_arp_en)
    );
  end else begin : gen_no_wake
    // Without the detector there is no hold and no request.
    assign w_wake_hold    = 1'b0;
    assign w_wake_byte    = '0;
    assign w_wake_scl_low = 1'b0;
    assign o_wake_req      = 1'b0;
  end

  // Pad stage: synchronizers, filters, bus state, timers and pad outputs.
  m_i2c_pad #(
    .PARA_EN_HS   (PARA_EN_HS),
    .PARA_EN_UFM  (PARA_EN_UFM),
    .PARA_EN_WAKE (PARA_EN_WAKE)
  ) u_pad (
    .i_clk_core      (i_clk_core),
    .i_rst_n_core    (w_rst_n_core),
    .i_ctrl_scl      (w_ctrl_scl),
    .i_ctrl_sda      (w_ctrl_sda),
    .i_ctrl_cs_en    (w_ctrl_cs_en),
    .i_ctrl_hs       (w_ctrl_hs),
    .i_ctrl_rls      (w_ctrl_rls),
    .i_tgt_scl       (w_tgt_scl),
    .i_tgt_sda       (w_tgt_sda),
    .i_tgt_hs        (w_tgt_hs),
    .i_alert_req     (w_alert_req),
    .i_wake_scl_low  (w_wake_scl_low),
    .o_scl_flt       (w_scl_flt),
    .o_sda_flt       (w_sda_flt),
    .o_ev_start      (w_ev_start),
    .o_ev_stop       (w_ev_stop),
    .o_ev_rise       (w_ev_rise),
    .o_ev_fall       (w_ev_fall),
    .o_bus_busy      (w_bus_busy),
    .o_low_to        (w_low_to),
    .o_tick          (w_tick),
    .o_sts_pad       (w_sts_pad),
    .i_cfg_ctrl_en   (w_ctrl_on),
    .i_cfg_tgt_en    (w_tgt_on),
    .i_cfg_speed     (w_config_speed),
    .i_cfg_loop_en   (w_config_loop_en),
    .i_cfg_smb_free  (w_config_smb_free),
    .i_cfg_filt_an   (w_config_filt_an),
    .i_cfg_fs_flt    (w_pad_fs_flt),
    .i_cfg_hs_flt    (w_pad_hs_flt),
    .i_cfg_buf       (w_tm_sto_buf),
    .i_cfg_tick      (w_tm_tick_tick),
    .i_cfg_low_max   (w_to_low_low_max),
    .i_cfg_idle      (w_to_low_idle),
    .i_inj_scl       (w_inj_scl),
    .i_pad_scl       (i_pad_scl),
    .i_pad_sda       (i_pad_sda),
    .i_pad_alert_n   (i_pad_alert_n),
    .o_pad_scl       (o_pad_scl),
    .o_pad_scl_oe    (o_pad_scl_oe),
    .o_pad_scl_cs_en (o_pad_scl_cs_en),
    .o_pad_sda       (o_pad_sda),
    .o_pad_sda_oe    (o_pad_sda_oe),
    .o_pad_drv_sel   (o_pad_drv_sel),
    .o_pad_flt_sel   (o_pad_flt_sel),
    .o_pad_alert_oe  (o_pad_alert_oe),
    .o_clk_scl       (w_clk_scl),
    .o_clk_sda_n     (w_clk_sda_n),
    .i_dft_scan_mode (i_dft_scan_mode),
    .i_clk_dft_scan  (i_clk_dft_scan)
  );

endmodule

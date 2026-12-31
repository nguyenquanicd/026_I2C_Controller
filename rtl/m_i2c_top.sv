/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : I2C 2.0 top level (spec section 14.2): resets, version constant, register block,
 *                host logic, controller engines, target engine, wake-up detector, pad stage and
 *                glue logic. PARA_ASIL_TARGET adds the safety stage of the bus, the lockstep, the
 *                monitor and the second detector (FEAT-013). The pin synchronizers and the cells of
 *                the pads and of the detector clocks are instances here (DEC-029). The top holds
 *                connections and the parameter checks (REQ-PARAM-001) only.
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
  // Parameter Description: safety level.
  // Parameter values: 0 (none), 1 (ASIL B) or 2 (ASIL D); default is 0. 1 and 2 need both parities.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 0,
  // Bits of all queue words together, as in m_i2c_host.
  localparam logic [31:0] LPARA_PAR_ON = (PARA_DATA_PAR_EN != 0) ? 1 : 0,
  localparam logic [31:0] LPARA_CRC_W = (PARA_ASIL_TARGET != 0) ? 8 : 0,
  localparam logic [31:0] LPARA_WORD_W = 32 + (4 * LPARA_PAR_ON) + LPARA_CRC_W,
  localparam logic [31:0] LPARA_QMEM_W = (4 * LPARA_WORD_W) +
                                         (24 + (3 * LPARA_PAR_ON) + (2 * LPARA_CRC_W)),
  localparam logic [31:0] LPARA_VERSION = 32'h0002_0000,
  // Words of i2c_cap and i2c_cap_dep for the second read path.
  localparam logic [31:0] LPARA_CAP_WORD = {19'd0, PARA_ASIL_TARGET[1:0],
                                            (PARA_EN_TGT != '0) ? PARA_TGT_ADDR_NUM[2:0] : 3'd0,
                                            (PARA_DATA_PAR_EN != '0), (PARA_APB_PAR_EN != '0),
                                            (PARA_EN_WAKE != '0), (PARA_ARP_HW != '0),
                                            (PARA_EN_UFM != '0), (PARA_EN_HS != '0),
                                            (PARA_EN_TGT != '0), (PARA_EN_CTRL != '0)},
  localparam logic [31:0] LPARA_CAP_DEP_WORD = {(PARA_EN_TGT != '0) ? PARA_T_RX_DEPTH[7:0] : 8'd0,
                                                (PARA_EN_TGT != '0) ? PARA_T_TX_DEPTH[7:0] : 8'd0,
                                                (PARA_EN_CTRL != '0) ? PARA_DATA_DEPTH[7:0] : 8'd0,
                                                (PARA_EN_CTRL != '0) ? PARA_CMD_DEPTH[7:0] : 8'd0},
  localparam logic [31:0] LPARA_ADDR_BITS = PARA_TGT_ADDR_NUM * 32'd10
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

  // APB codes of a safety build
  input  wire  [7:0]  i_apb_pcode,
  output logic [7:0]  o_apb_prcode,

  // Safety alarm on two outputs with opposite levels, and the resets for a monitor of the SoC
  output logic        o_safety_alarm_p,
  output logic        o_safety_alarm_n,
  output logic        o_rst_n_core_mon,
  output logic        o_rst_n_apb_mon,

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
  logic [5:0] w_inj_req;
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
  logic w_sts_alert;
  logic w_sts_ctrl_busy;
  logic w_fsm_err;
  logic w_done_inj_pec_any;
  logic w_done_inj_scl;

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

  // Protected registers.
  logic [30:0][31:0] w_prot_data;
  // Access to the register block and its clock
  logic w_clk_csr;
  logic w_rst_n_csr;
  logic w_csr_psel;
  logic w_csr_penable;
  logic w_csr_pwrite;
  logic [15:0] w_csr_paddr;
  logic [31:0] w_csr_pwdata;
  logic [3:0] w_csr_pstrb;
  logic [2:0] w_csr_pprot;
  logic w_csr_pready;
  logic w_csr_pslverr;
  logic [31:0] w_csr_prdata;
  // Lines behind their synchronizers and enables in front of the pad cells
  logic w_scl_sync;
  logic w_sda_sync;
  logic w_alert_n_sync;
  logic w_scl_oe;
  logic w_scl_oe_hold;
  logic w_sda_oe;
  logic w_scan_off;
  // Write event of the host logic and of the monitor
  logic w_wr_take;
  logic [15:0] w_wr_addr;
  // Wake-up detector
  logic w_wake_hold_sync;
  logic w_wake_hold_c;
  logic [7:0] w_wake_byte_c;
  logic w_wake_scl_any;
  logic w_wake_scl_on;
  logic w_wake_req;
  logic w_tgt_wake_hold;
  logic [7:0] w_tgt_wake_byte;
  // Queue words and queue events of a safety build. Codes in the order command, transmit, target
  // transmit, response, receive, target receive
  logic [7:0] w_cmd_code;
  logic [7:0] w_tx_code;
  logic [7:0] w_t_tx_code;
  logic [7:0] w_resp_code;
  logic [7:0] w_rx_code;
  logic [7:0] w_t_rx_code;
  logic [5:0] w_que_clr;
  logic [2:0] w_ev_que_crc;
  logic [1:0][2:0] w_ev_que_id;
  logic [1:0] w_ev_par;
  logic [LPARA_QMEM_W+11:0] w_qmem_rd;
  logic [LPARA_QMEM_W+17:0] w_qmem_wr;
  // Alarms, injections and watchdogs
  logic [11:0] w_sfty_raw;
  logic [11:0] w_sfty_raw_set;
  logic [14:0] w_sfty_sts;
  logic [31:0] w_sfty_key;
  logic w_sfty_key_clr;
  logic [12:0] w_sfty_inj;
  logic [2:0] w_inj_que_sel;
  logic [4:0] w_inj_chk_sel;
  logic [5:0] w_inj_fsm_sel;
  logic [1:0] w_inj_wdt_sel;
  logic [18:0] w_inj_use;
  logic [18:0] w_inj_clr;
  logic [18:0] w_inj_done;
  logic [5:0] w_inj_clr_any;
  logic w_done_inj_ext;
  logic w_inj_open;
  logic w_inj_apb_par;
  logic w_inj_que_done;
  logic [5:0] w_wd_cmd;
  logic [5:0] w_wd_hold;
  logic [5:0] w_wd_que;
  logic w_cmd_active;
  logic [1:0] w_scl_held;
  logic [1:0] w_que_wait;
  logic w_sfty_stop;
  logic w_safe_state;
  logic w_frame_busy;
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
  if (PARA_ASIL_TARGET > 2) begin : gen_err_asil
    m_i2c_illegal_asil_target u_stop ();
  end
  if ((PARA_ASIL_TARGET != 0) &&
      ((PARA_APB_PAR_EN == 0) || (PARA_DATA_PAR_EN == 0))) begin : gen_err_par
    m_i2c_illegal_asil_target_without_parity u_stop ();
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

  // Injections of i2c_inj as the blocks use them; in a safety build only the accepted ones.
  assign {w_inj_arb, w_inj_nack, w_inj_pec, w_inj_que, w_inj_reg, w_inj_scl} = w_inj_use[18:13];

  // Scan enable.
  assign w_unused_scan_en = i_dft_scan_en;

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

  // Glue logic: APB parity check, and the small functions between the blocks.
  m_i2c_glue #(
    .PARA_APB_PAR_EN  (PARA_APB_PAR_EN),
    .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
  ) u_glue (
    .i_clk_apb        (i_clk_apb),
    .i_rst_n_apb      (w_rst_n_apb),
    .i_apb_psel       (i_apb_psel),
    .i_apb_penable    (i_apb_penable),
    .i_apb_pwrite     (i_apb_pwrite),
    .i_apb_paddr      (i_apb_paddr),
    .i_apb_pwdata     (i_apb_pwdata),
    .i_apb_pstrb      (i_apb_pstrb),
    .i_apb_pprot      (i_apb_pprot),
    .i_apb_paddrchk   (i_apb_paddrchk),
    .i_apb_pctrlchk   (i_apb_pctrlchk),
    .i_apb_pselchk    (i_apb_pselchk),
    .i_apb_penablechk (i_apb_penablechk),
    .i_apb_pwdatachk  (i_apb_pwdatachk),
    .i_apb_pstrbchk   (i_apb_pstrbchk),
    .o_apb_pready     (o_apb_pready),
    .o_apb_pslverr    (o_apb_pslverr),
    .o_apb_prdata     (o_apb_prdata),
    .o_apb_preadychk  (o_apb_preadychk),
    .o_apb_pslverrchk (o_apb_pslverrchk),
    .o_apb_prdatachk  (o_apb_prdatachk),
    .o_csr_psel       (w_apb_psel),
    .i_csr_pready     (w_apb_pready),
    .i_csr_pslverr    (w_apb_pslverr),
    .i_csr_prdata     (w_apb_prdata),
    .o_apb_err_pls    (w_apb_err_pls),
    .i_inj_apb_par    (w_inj_apb_par),
    .i_inj_apb_sel    (w_inj_chk_sel),
    .i_cmd_state      (w_cmd_state),
    .i_ctrl_active    (w_ctrl_active),
    .i_alert_n        (w_sts_pad[1]),
    .o_sts_alert      (w_sts_alert),
    .o_sts_halted     (w_halted),
    .o_sts_busy       (w_sts_ctrl_busy),
    .i_bus_busy       (w_bus_busy),
    .o_frame_busy     (w_frame_busy),
    .i_cmd_fsm_err    (w_cmd_fsm_err),
    .i_bit_fsm_err    (w_bit_fsm_err),
    .i_tgt_fsm_err    (w_tgt_fsm_err),
    .o_fsm_err        (w_fsm_err),
    .i_ctrl_inj_pec   (w_done_inj_pec),
    .i_tgt_inj_pec    (w_t_done_inj_pec),
    .o_done_inj_pec   (w_done_inj_pec_any),
    .i_inj_scl        (w_inj_scl),
    .i_low_to         (w_low_to),
    .o_done_inj_scl   (w_done_inj_scl),
    .i_ctrl_ext_to    (w_ev_ext_to),
    .i_tgt_ext_to     (w_tgt_event[10]),
    .o_done_inj_ext   (w_done_inj_ext),
    .i_inj_done       ({w_done_inj_arb, w_done_inj_nack, w_done_inj_pec_any, w_done_inj_que,
                        w_done_inj_reg, w_done_inj_scl}),
    .i_inj_refused    (w_inj_clr[18:13]),
    .o_inj_clr        (w_inj_clr_any)
  );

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

  // Register block, generated from the workbook. The registers are in the core clock domain. In a
  // safety build its APB port is in this domain too.
  m_vlsit_csr_i2c #(
    .PARA_ASYNCHRONOUS     ((PARA_ASIL_TARGET == '0) ? 1 : 0),
    .PARA_I2C_T_ADDR_COUNT (PARA_TGT_ADDR_NUM)
  ) u_csr (
    .i_clk_apb                              (w_clk_csr),
    .i_rst_n_apb                            (w_rst_n_csr),
    .i_clk_reg                              (i_clk_core),
    .i_rst_n_reg                            (w_rst_n_core),
    .i_apb_psel                             (w_csr_psel),
    .i_apb_penable                          (w_csr_penable),
    .i_apb_pwrite                           (w_csr_pwrite),
    .i_apb_paddr                            (w_csr_paddr),
    .i_apb_pwdata                           (w_csr_pwdata),
    .i_apb_pstrb                            (w_csr_pstrb),
    .i_apb_pprot                            (w_csr_pprot),
    .o_apb_pready                           (w_csr_pready),
    .o_apb_pslverr                          (w_csr_pslverr),
    .o_apb_prdata                           (w_csr_prdata),
    .i_protect_en                           (1'b0),
    .i_slverr_en                            (1'b1),
    .o_reg_rd_en                            (w_reg_rd_en),
    .o_reg_rd_addr                          (w_reg_rd_addr),
    .o_reg_wr_en                            (w_reg_wr_en),
    .o_reg_wr_addr                          (w_reg_wr_addr),
    .i_i2c_version_ver_major                (w_version[31:16]),
    .i_i2c_version_ver_minor                (w_version[15:0]),
    .i_i2c_cap_asil                         (PARA_ASIL_TARGET[1:0]),
    .i_i2c_cap_tgt_addr_num                 ((PARA_EN_TGT != '0) ? PARA_TGT_ADDR_NUM[2:0] : 3'd0),
    .i_i2c_cap_data_par                     ((PARA_DATA_PAR_EN != '0)),
    .i_i2c_cap_apb_par                      ((PARA_APB_PAR_EN != '0)),
    .i_i2c_cap_wake                         ((PARA_EN_WAKE != '0)),
    .i_i2c_cap_arp_hw                       ((PARA_ARP_HW != '0)),
    .i_i2c_cap_ufm                          ((PARA_EN_UFM != '0)),
    .i_i2c_cap_hs                           ((PARA_EN_HS != '0)),
    .i_i2c_cap_tgt                          ((PARA_EN_TGT != '0)),
    .i_i2c_cap_ctrl                         ((PARA_EN_CTRL != '0)),
    .i_i2c_cap_dep_t_rx_dep                 ((PARA_EN_TGT != '0) ? PARA_T_RX_DEPTH[7:0] : 8'd0),
    .i_i2c_cap_dep_t_tx_dep                 ((PARA_EN_TGT != '0) ? PARA_T_TX_DEPTH[7:0] : 8'd0),
    .i_i2c_cap_dep_data_dep                 ((PARA_EN_CTRL != '0) ? PARA_DATA_DEPTH[7:0] : 8'd0),
    .i_i2c_cap_dep_cmd_dep                  ((PARA_EN_CTRL != '0) ? PARA_CMD_DEPTH[7:0] : 8'd0),
    .o_i2c_config_filt_an                   (w_config_filt_an),
    .o_i2c_config_loop_en                   (w_config_loop_en),
    .o_i2c_config_start_byte                (w_config_start_byte),
    .o_i2c_config_smb_free                  (w_config_smb_free),
    .o_i2c_config_speed                     (w_config_speed),
    .o_i2c_config_tgt_en                    (w_config_tgt_en),
    .i_hw_wdata_i2c_config_tgt_en           (w_tgt_en_wdata),
    .i_hw_we_i2c_config_tgt_en              (w_tgt_en_we),
    .o_i2c_config_ctrl_en                   (w_config_ctrl_en),
    .i_hw_wdata_i2c_config_ctrl_en          (w_ctrl_en_wdata),
    .i_hw_we_i2c_config_ctrl_en             (w_ctrl_en_we),
    .o_i2c_ctrl_cfg_hs_code                 (w_ctrl_cfg_hs_code),
    .o_i2c_ctrl_cfg_retry_nack              (w_ctrl_cfg_retry_nack),
    .o_i2c_ctrl_cfg_nack_go                 (w_ctrl_cfg_nack_go),
    .o_i2c_ctrl_cfg_retry_arb               (w_ctrl_cfg_retry_arb),
    .o_i2c_ctrl_act_t_rx_clr                (w_ctrl_act_t_rx_clr),
    .i_hw_wdata_i2c_ctrl_act_t_rx_clr       (1'b0),
    .i_hw_we_i2c_ctrl_act_t_rx_clr          (w_done_que_clr[5]),
    .o_i2c_ctrl_act_t_tx_clr                (w_ctrl_act_t_tx_clr),
    .i_hw_wdata_i2c_ctrl_act_t_tx_clr       (1'b0),
    .i_hw_we_i2c_ctrl_act_t_tx_clr          (w_done_que_clr[4]),
    .o_i2c_ctrl_act_rx_clr                  (w_ctrl_act_rx_clr),
    .i_hw_wdata_i2c_ctrl_act_rx_clr         (1'b0),
    .i_hw_we_i2c_ctrl_act_rx_clr            (w_done_que_clr[3]),
    .o_i2c_ctrl_act_tx_clr                  (w_ctrl_act_tx_clr),
    .i_hw_wdata_i2c_ctrl_act_tx_clr         (1'b0),
    .i_hw_we_i2c_ctrl_act_tx_clr            (w_done_que_clr[2]),
    .o_i2c_ctrl_act_resp_clr                (w_ctrl_act_resp_clr),
    .i_hw_wdata_i2c_ctrl_act_resp_clr       (1'b0),
    .i_hw_we_i2c_ctrl_act_resp_clr          (w_done_que_clr[1]),
    .o_i2c_ctrl_act_cmd_clr                 (w_ctrl_act_cmd_clr),
    .i_hw_wdata_i2c_ctrl_act_cmd_clr        (1'b0),
    .i_hw_we_i2c_ctrl_act_cmd_clr           (w_done_que_clr[0]),
    .o_i2c_ctrl_act_rec_low                 (w_ctrl_act_rec_low),
    .i_hw_wdata_i2c_ctrl_act_rec_low        (1'b0),
    .i_hw_we_i2c_ctrl_act_rec_low           (w_done_rec_low),
    .o_i2c_ctrl_act_recover                 (w_ctrl_act_recover),
    .i_hw_wdata_i2c_ctrl_act_recover        (1'b0),
    .i_hw_we_i2c_ctrl_act_recover           (w_done_recover),
    .o_i2c_ctrl_act_resume                  (w_ctrl_act_resume),
    .i_hw_wdata_i2c_ctrl_act_resume         (1'b0),
    .i_hw_we_i2c_ctrl_act_resume            (w_done_resume),
    .o_i2c_ctrl_act_abort                   (w_ctrl_act_abort),
    .i_hw_wdata_i2c_ctrl_act_abort          (1'b0),
    .i_hw_we_i2c_ctrl_act_abort             (w_done_abort),
    .i_i2c_ctrl_sts_cmd_state               (w_cmd_state),
    .i_i2c_ctrl_sts_alert                   (w_sts_alert),
    .i_i2c_ctrl_sts_sda_in                  (w_sts_pad[2]),
    .i_i2c_ctrl_sts_scl_in                  (w_sts_pad[3]),
    .i_i2c_ctrl_sts_bus_busy                (w_sts_pad[0]),
    .i_i2c_ctrl_sts_own                     (w_sts_own),
    .i_i2c_ctrl_sts_halted                  (w_halted),
    .i_i2c_ctrl_sts_busy                    (w_sts_ctrl_busy),
    .i_i2c_lvl_rx_lvl                       (w_que_lvl[3]),
    .i_i2c_lvl_tx_lvl                       (w_que_lvl[2]),
    .i_i2c_lvl_resp_lvl                     (w_que_lvl[1][5:0]),
    .i_i2c_lvl_cmd_lvl                      (w_que_lvl[0][5:0]),
    .i_i2c_t_lvl_t_rx_lvl                   (w_que_lvl[5]),
    .i_i2c_t_lvl_t_tx_lvl                   (w_que_lvl[4]),
    .o_i2c_thr_rx_thr                       (w_thr_rx_thr),
    .o_i2c_thr_tx_thr                       (w_thr_tx_thr),
    .o_i2c_thr_resp_thr                     (w_thr_resp_thr),
    .o_i2c_t_thr_t_rx_thr                   (w_t_thr_t_rx_thr),
    .o_i2c_t_thr_t_tx_thr                   (w_t_thr_t_tx_thr),
    .o_i2c_dma_t_rx_dma                     (w_dma_t_rx_dma),
    .o_i2c_dma_t_tx_dma                     (w_dma_t_tx_dma),
    .o_i2c_dma_rx_dma                       (w_dma_rx_dma),
    .o_i2c_dma_tx_dma                       (w_dma_tx_dma),
    .o_i2c_pad_hs_flt                       (w_pad_hs_flt),
    .o_i2c_pad_fs_flt                       (w_pad_fs_flt),
    .o_i2c_irq_raw_abort_done               (w_irq_raw[13]),
    .i_hw_wdata_i2c_irq_raw_abort_done      (1'b1),
    .i_hw_we_i2c_irq_raw_abort_done         (w_irq_set[13]),
    .o_i2c_irq_raw_alert                    (w_irq_raw[12]),
    .i_hw_wdata_i2c_irq_raw_alert           (1'b1),
    .i_hw_we_i2c_irq_raw_alert              (w_irq_set[12]),
    .o_i2c_irq_raw_rec_fail                 (w_irq_raw[11]),
    .i_hw_wdata_i2c_irq_raw_rec_fail        (1'b1),
    .i_hw_we_i2c_irq_raw_rec_fail           (w_irq_set[11]),
    .o_i2c_irq_raw_rec_done                 (w_irq_raw[10]),
    .i_hw_wdata_i2c_irq_raw_rec_done        (1'b1),
    .i_hw_we_i2c_irq_raw_rec_done           (w_irq_set[10]),
    .o_i2c_irq_raw_ext_to                   (w_irq_raw[9]),
    .i_hw_wdata_i2c_irq_raw_ext_to          (1'b1),
    .i_hw_we_i2c_irq_raw_ext_to             (w_irq_set[9]),
    .o_i2c_irq_raw_low_to                   (w_irq_raw[8]),
    .i_hw_wdata_i2c_irq_raw_low_to          (1'b1),
    .i_hw_we_i2c_irq_raw_low_to             (w_irq_set[8]),
    .o_i2c_irq_raw_arb_lost                 (w_irq_raw[7]),
    .i_hw_wdata_i2c_irq_raw_arb_lost        (1'b1),
    .i_hw_we_i2c_irq_raw_arb_lost           (w_irq_set[7]),
    .o_i2c_irq_raw_que_unf                  (w_irq_raw[6]),
    .i_hw_wdata_i2c_irq_raw_que_unf         (1'b1),
    .i_hw_we_i2c_irq_raw_que_unf            (w_irq_set[6]),
    .o_i2c_irq_raw_que_ovf                  (w_irq_raw[5]),
    .i_hw_wdata_i2c_irq_raw_que_ovf         (1'b1),
    .i_hw_we_i2c_irq_raw_que_ovf            (w_irq_set[5]),
    .o_i2c_irq_raw_rx_req                   (w_irq_raw[4]),
    .i_hw_wdata_i2c_irq_raw_rx_req          (1'b1),
    .i_hw_we_i2c_irq_raw_rx_req             (w_irq_set[4]),
    .o_i2c_irq_raw_tx_req                   (w_irq_raw[3]),
    .i_hw_wdata_i2c_irq_raw_tx_req          (1'b1),
    .i_hw_we_i2c_irq_raw_tx_req             (w_irq_set[3]),
    .o_i2c_irq_raw_cmd_empty                (w_irq_raw[2]),
    .i_hw_wdata_i2c_irq_raw_cmd_empty       (1'b1),
    .i_hw_we_i2c_irq_raw_cmd_empty          (w_irq_set[2]),
    .o_i2c_irq_raw_resp_err                 (w_irq_raw[1]),
    .i_hw_wdata_i2c_irq_raw_resp_err        (1'b1),
    .i_hw_we_i2c_irq_raw_resp_err           (w_irq_set[1]),
    .o_i2c_irq_raw_resp_rdy                 (w_irq_raw[0]),
    .i_hw_wdata_i2c_irq_raw_resp_rdy        (1'b1),
    .i_hw_we_i2c_irq_raw_resp_rdy           (w_irq_set[0]),
    .o_i2c_irq_en_abort_done                (w_irq_en[13]),
    .o_i2c_irq_en_alert                     (w_irq_en[12]),
    .o_i2c_irq_en_rec_fail                  (w_irq_en[11]),
    .o_i2c_irq_en_rec_done                  (w_irq_en[10]),
    .o_i2c_irq_en_ext_to                    (w_irq_en[9]),
    .o_i2c_irq_en_low_to                    (w_irq_en[8]),
    .o_i2c_irq_en_arb_lost                  (w_irq_en[7]),
    .o_i2c_irq_en_que_unf                   (w_irq_en[6]),
    .o_i2c_irq_en_que_ovf                   (w_irq_en[5]),
    .o_i2c_irq_en_rx_req                    (w_irq_en[4]),
    .o_i2c_irq_en_tx_req                    (w_irq_en[3]),
    .o_i2c_irq_en_cmd_empty                 (w_irq_en[2]),
    .o_i2c_irq_en_resp_err                  (w_irq_en[1]),
    .o_i2c_irq_en_resp_rdy                  (w_irq_en[0]),
    .o_i2c_irq_inj_abort_done               (w_irq_inj[13]),
    .o_i2c_irq_inj_alert                    (w_irq_inj[12]),
    .o_i2c_irq_inj_rec_fail                 (w_irq_inj[11]),
    .o_i2c_irq_inj_rec_done                 (w_irq_inj[10]),
    .o_i2c_irq_inj_ext_to                   (w_irq_inj[9]),
    .o_i2c_irq_inj_low_to                   (w_irq_inj[8]),
    .o_i2c_irq_inj_arb_lost                 (w_irq_inj[7]),
    .o_i2c_irq_inj_que_unf                  (w_irq_inj[6]),
    .o_i2c_irq_inj_que_ovf                  (w_irq_inj[5]),
    .o_i2c_irq_inj_rx_req                   (w_irq_inj[4]),
    .o_i2c_irq_inj_tx_req                   (w_irq_inj[3]),
    .o_i2c_irq_inj_cmd_empty                (w_irq_inj[2]),
    .o_i2c_irq_inj_resp_err                 (w_irq_inj[1]),
    .o_i2c_irq_inj_resp_rdy                 (w_irq_inj[0]),
    .i_i2c_irq_sts_abort_done               (w_irq_sts[13]),
    .i_i2c_irq_sts_alert                    (w_irq_sts[12]),
    .i_i2c_irq_sts_rec_fail                 (w_irq_sts[11]),
    .i_i2c_irq_sts_rec_done                 (w_irq_sts[10]),
    .i_i2c_irq_sts_ext_to                   (w_irq_sts[9]),
    .i_i2c_irq_sts_low_to                   (w_irq_sts[8]),
    .i_i2c_irq_sts_arb_lost                 (w_irq_sts[7]),
    .i_i2c_irq_sts_que_unf                  (w_irq_sts[6]),
    .i_i2c_irq_sts_que_ovf                  (w_irq_sts[5]),
    .i_i2c_irq_sts_rx_req                   (w_irq_sts[4]),
    .i_i2c_irq_sts_tx_req                   (w_irq_sts[3]),
    .i_i2c_irq_sts_cmd_empty                (w_irq_sts[2]),
    .i_i2c_irq_sts_resp_err                 (w_irq_sts[1]),
    .i_i2c_irq_sts_resp_rdy                 (w_irq_sts[0]),
    .o_i2c_t_irq_raw_t_arp_rst              (w_t_irq_raw[15]),
    .i_hw_wdata_i2c_t_irq_raw_t_arp_rst     (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_arp_rst        (w_t_irq_set[15]),
    .o_i2c_t_irq_raw_t_arp_addr             (w_t_irq_raw[14]),
    .i_hw_wdata_i2c_t_irq_raw_t_arp_addr    (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_arp_addr       (w_t_irq_set[14]),
    .o_i2c_t_irq_raw_t_host_ntf             (w_t_irq_raw[13]),
    .i_hw_wdata_i2c_t_irq_raw_t_host_ntf    (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_host_ntf       (w_t_irq_set[13]),
    .o_i2c_t_irq_raw_t_alert_ok             (w_t_irq_raw[12]),
    .i_hw_wdata_i2c_t_irq_raw_t_alert_ok    (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_alert_ok       (w_t_irq_set[12]),
    .o_i2c_t_irq_raw_t_wake                 (w_t_irq_raw[11]),
    .i_hw_wdata_i2c_t_irq_raw_t_wake        (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_wake           (w_t_irq_set[11]),
    .o_i2c_t_irq_raw_t_ext_to               (w_t_irq_raw[10]),
    .i_hw_wdata_i2c_t_irq_raw_t_ext_to      (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_ext_to         (w_t_irq_set[10]),
    .o_i2c_t_irq_raw_t_low_to               (w_t_irq_raw[9]),
    .i_hw_wdata_i2c_t_irq_raw_t_low_to      (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_low_to         (w_t_irq_set[9]),
    .o_i2c_t_irq_raw_t_arb                  (w_t_irq_raw[8]),
    .i_hw_wdata_i2c_t_irq_raw_t_arb         (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_arb            (w_t_irq_set[8]),
    .o_i2c_t_irq_raw_t_pec_err              (w_t_irq_raw[7]),
    .i_hw_wdata_i2c_t_irq_raw_t_pec_err     (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_pec_err        (w_t_irq_set[7]),
    .o_i2c_t_irq_raw_t_ovf                  (w_t_irq_raw[6]),
    .i_hw_wdata_i2c_t_irq_raw_t_ovf         (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_ovf            (w_t_irq_set[6]),
    .o_i2c_t_irq_raw_t_tx_wait              (w_t_irq_raw[5]),
    .i_hw_wdata_i2c_t_irq_raw_t_tx_wait     (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_tx_wait        (w_t_irq_set[5]),
    .o_i2c_t_irq_raw_t_ack_req              (w_t_irq_raw[4]),
    .i_hw_wdata_i2c_t_irq_raw_t_ack_req     (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_ack_req        (w_t_irq_set[4]),
    .o_i2c_t_irq_raw_t_tx_req               (w_t_irq_raw[3]),
    .i_hw_wdata_i2c_t_irq_raw_t_tx_req      (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_tx_req         (w_t_irq_set[3]),
    .o_i2c_t_irq_raw_t_rx_req               (w_t_irq_raw[2]),
    .i_hw_wdata_i2c_t_irq_raw_t_rx_req      (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_rx_req         (w_t_irq_set[2]),
    .o_i2c_t_irq_raw_t_stop                 (w_t_irq_raw[1]),
    .i_hw_wdata_i2c_t_irq_raw_t_stop        (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_stop           (w_t_irq_set[1]),
    .o_i2c_t_irq_raw_t_match                (w_t_irq_raw[0]),
    .i_hw_wdata_i2c_t_irq_raw_t_match       (1'b1),
    .i_hw_we_i2c_t_irq_raw_t_match          (w_t_irq_set[0]),
    .o_i2c_t_irq_en_t_arp_rst               (w_t_irq_en[15]),
    .o_i2c_t_irq_en_t_arp_addr              (w_t_irq_en[14]),
    .o_i2c_t_irq_en_t_host_ntf              (w_t_irq_en[13]),
    .o_i2c_t_irq_en_t_alert_ok              (w_t_irq_en[12]),
    .o_i2c_t_irq_en_t_wake                  (w_t_irq_en[11]),
    .o_i2c_t_irq_en_t_ext_to                (w_t_irq_en[10]),
    .o_i2c_t_irq_en_t_low_to                (w_t_irq_en[9]),
    .o_i2c_t_irq_en_t_arb                   (w_t_irq_en[8]),
    .o_i2c_t_irq_en_t_pec_err               (w_t_irq_en[7]),
    .o_i2c_t_irq_en_t_ovf                   (w_t_irq_en[6]),
    .o_i2c_t_irq_en_t_tx_wait               (w_t_irq_en[5]),
    .o_i2c_t_irq_en_t_ack_req               (w_t_irq_en[4]),
    .o_i2c_t_irq_en_t_tx_req                (w_t_irq_en[3]),
    .o_i2c_t_irq_en_t_rx_req                (w_t_irq_en[2]),
    .o_i2c_t_irq_en_t_stop                  (w_t_irq_en[1]),
    .o_i2c_t_irq_en_t_match                 (w_t_irq_en[0]),
    .o_i2c_t_irq_inj_t_arp_rst              (w_t_irq_inj[15]),
    .o_i2c_t_irq_inj_t_arp_addr             (w_t_irq_inj[14]),
    .o_i2c_t_irq_inj_t_host_ntf             (w_t_irq_inj[13]),
    .o_i2c_t_irq_inj_t_alert_ok             (w_t_irq_inj[12]),
    .o_i2c_t_irq_inj_t_wake                 (w_t_irq_inj[11]),
    .o_i2c_t_irq_inj_t_ext_to               (w_t_irq_inj[10]),
    .o_i2c_t_irq_inj_t_low_to               (w_t_irq_inj[9]),
    .o_i2c_t_irq_inj_t_arb                  (w_t_irq_inj[8]),
    .o_i2c_t_irq_inj_t_pec_err              (w_t_irq_inj[7]),
    .o_i2c_t_irq_inj_t_ovf                  (w_t_irq_inj[6]),
    .o_i2c_t_irq_inj_t_tx_wait              (w_t_irq_inj[5]),
    .o_i2c_t_irq_inj_t_ack_req              (w_t_irq_inj[4]),
    .o_i2c_t_irq_inj_t_tx_req               (w_t_irq_inj[3]),
    .o_i2c_t_irq_inj_t_rx_req               (w_t_irq_inj[2]),
    .o_i2c_t_irq_inj_t_stop                 (w_t_irq_inj[1]),
    .o_i2c_t_irq_inj_t_match                (w_t_irq_inj[0]),
    .i_i2c_t_irq_sts_t_arp_rst              (w_t_irq_sts[15]),
    .i_i2c_t_irq_sts_t_arp_addr             (w_t_irq_sts[14]),
    .i_i2c_t_irq_sts_t_host_ntf             (w_t_irq_sts[13]),
    .i_i2c_t_irq_sts_t_alert_ok             (w_t_irq_sts[12]),
    .i_i2c_t_irq_sts_t_wake                 (w_t_irq_sts[11]),
    .i_i2c_t_irq_sts_t_ext_to               (w_t_irq_sts[10]),
    .i_i2c_t_irq_sts_t_low_to               (w_t_irq_sts[9]),
    .i_i2c_t_irq_sts_t_arb                  (w_t_irq_sts[8]),
    .i_i2c_t_irq_sts_t_pec_err              (w_t_irq_sts[7]),
    .i_i2c_t_irq_sts_t_ovf                  (w_t_irq_sts[6]),
    .i_i2c_t_irq_sts_t_tx_wait              (w_t_irq_sts[5]),
    .i_i2c_t_irq_sts_t_ack_req              (w_t_irq_sts[4]),
    .i_i2c_t_irq_sts_t_tx_req               (w_t_irq_sts[3]),
    .i_i2c_t_irq_sts_t_rx_req               (w_t_irq_sts[2]),
    .i_i2c_t_irq_sts_t_stop                 (w_t_irq_sts[1]),
    .i_i2c_t_irq_sts_t_match                (w_t_irq_sts[0]),
    .o_i2c_s_irq_raw_s_fsm                  (w_s_irq_raw[3]),
    .i_hw_wdata_i2c_s_irq_raw_s_fsm         (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_fsm            (w_s_irq_set[3]),
    .o_i2c_s_irq_raw_s_que_par              (w_s_irq_raw[2]),
    .i_hw_wdata_i2c_s_irq_raw_s_que_par     (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_que_par        (w_s_irq_set[2]),
    .o_i2c_s_irq_raw_s_reg_par              (w_s_irq_raw[1]),
    .i_hw_wdata_i2c_s_irq_raw_s_reg_par     (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_reg_par        (w_s_irq_set[1]),
    .o_i2c_s_irq_raw_s_apb_par              (w_s_irq_raw[0]),
    .i_hw_wdata_i2c_s_irq_raw_s_apb_par     (1'b1),
    .i_hw_we_i2c_s_irq_raw_s_apb_par        (w_s_irq_set[0]),
    .o_i2c_s_irq_en_s_fsm                   (w_s_irq_en[3]),
    .o_i2c_s_irq_en_s_que_par               (w_s_irq_en[2]),
    .o_i2c_s_irq_en_s_reg_par               (w_s_irq_en[1]),
    .o_i2c_s_irq_en_s_apb_par               (w_s_irq_en[0]),
    .o_i2c_s_irq_inj_s_fsm                  (w_s_irq_inj[3]),
    .o_i2c_s_irq_inj_s_que_par              (w_s_irq_inj[2]),
    .o_i2c_s_irq_inj_s_reg_par              (w_s_irq_inj[1]),
    .o_i2c_s_irq_inj_s_apb_par              (w_s_irq_inj[0]),
    .i_i2c_s_irq_sts_s_fsm                  (w_s_irq_sts[3]),
    .i_i2c_s_irq_sts_s_que_par              (w_s_irq_sts[2]),
    .i_i2c_s_irq_sts_s_reg_par              (w_s_irq_sts[1]),
    .i_i2c_s_irq_sts_s_apb_par              (w_s_irq_sts[0]),
    .o_i2c_tm_scl_high                      (w_tm_scl_high),
    .o_i2c_tm_scl_low                       (w_tm_scl_low),
    .o_i2c_tm_sta_sta_su                    (w_tm_sta_sta_su),
    .o_i2c_tm_sta_sta_hd                    (w_tm_sta_sta_hd),
    .o_i2c_tm_sto_buf                       (w_tm_sto_buf),
    .o_i2c_tm_sto_sto_su                    (w_tm_sto_sto_su),
    .o_i2c_tm_sda_dat_su                    (w_tm_sda_dat_su),
    .o_i2c_tm_sda_dat_hd                    (w_tm_sda_dat_hd),
    .o_i2c_tm_hs_scl_hs_high                (w_tm_hs_scl_hs_high),
    .o_i2c_tm_hs_scl_hs_low                 (w_tm_hs_scl_hs_low),
    .o_i2c_tm_hs_sda_hs_dat_su              (w_tm_hs_sda_hs_dat_su),
    .o_i2c_tm_hs_sda_hs_dat_hd              (w_tm_hs_sda_hs_dat_hd),
    .o_i2c_tm_hs_sda_hs_cond                (w_tm_hs_sda_hs_cond),
    .o_i2c_tm_tick_tick                     (w_tm_tick_tick),
    .o_i2c_to_low_idle                      (w_to_low_idle),
    .o_i2c_to_low_low_max                   (w_to_low_low_max),
    .o_i2c_to_ext_ext_ctrl                  (w_to_ext_ext_ctrl),
    .o_i2c_to_ext_ext_tgt                   (w_to_ext_ext_tgt),
    .o_i2c_cmd_len                          (w_cmd_len),
    .i_hw_clr_i2c_cmd_len                   (1'b0),
    .o_i2c_cmd_blk                          (w_cmd_blk),
    .i_hw_clr_i2c_cmd_blk                   (1'b0),
    .o_i2c_cmd_hs                           (w_cmd_hs),
    .i_hw_clr_i2c_cmd_hs                    (1'b0),
    .o_i2c_cmd_pec                          (w_cmd_pec),
    .i_hw_clr_i2c_cmd_pec                   (1'b0),
    .o_i2c_cmd_stop                         (w_cmd_stop),
    .i_hw_clr_i2c_cmd_stop                  (1'b0),
    .o_i2c_cmd_addr10                       (w_cmd_addr10),
    .i_hw_clr_i2c_cmd_addr10                (1'b0),
    .o_i2c_cmd_addr                         (w_cmd_addr),
    .i_hw_clr_i2c_cmd_addr                  (1'b0),
    .o_i2c_cmd_rnw                          (w_cmd_rnw),
    .i_hw_clr_i2c_cmd_rnw                   (1'b0),
    .i_i2c_resp_count                       (w_resp_rdata[28:13]),
    .i_i2c_resp_seq                         (w_resp_rdata[12:5]),
    .i_i2c_resp_valid                       (w_resp_rdata[4]),
    .i_i2c_resp_err                         (w_resp_rdata[3:0]),
    .o_i2c_tx_wdata                         (w_tx_wdata),
    .i_hw_clr_i2c_tx_wdata                  (1'b0),
    .i_i2c_rx_rdata                         (w_rx_rdata),
    .o_i2c_t_tx_t_last                      (w_t_tx_t_last),
    .i_hw_clr_i2c_t_tx_t_last               (1'b0),
    .o_i2c_t_tx_t_wdata                     (w_t_tx_t_wdata),
    .i_hw_clr_i2c_t_tx_t_wdata              (1'b0),
    .i_i2c_t_rx_t_valid                     (w_t_rx_rdata[15]),
    .i_i2c_t_rx_t_src                       (w_t_rx_rdata[14:12]),
    .i_i2c_t_rx_t_kind                      (w_t_rx_rdata[11:8]),
    .i_i2c_t_rx_t_rdata                     (w_t_rx_rdata[7:0]),
    .o_i2c_t_ctrl_arp_ack                   (w_t_ctrl_arp_ack),
    .o_i2c_t_ctrl_t_pec                     (w_t_ctrl_t_pec),
    .o_i2c_t_ctrl_arp_en                    (w_t_ctrl_arp_en),
    .o_i2c_t_ctrl_host_en                   (w_t_ctrl_host_en),
    .o_i2c_t_ctrl_gc_en                     (w_t_ctrl_gc_en),
    .o_i2c_t_ctrl_hs_tgt                    (w_t_ctrl_hs_tgt),
    .o_i2c_t_ctrl_tx_empty_ff               (w_t_ctrl_tx_empty_ff),
    .o_i2c_t_ctrl_rx_full_nack              (w_t_ctrl_rx_full_nack),
    .o_i2c_t_ctrl_ack_byte                  (w_t_ctrl_ack_byte),
    .o_i2c_t_ctrl_ack_addr                  (w_t_ctrl_ack_addr),
    .o_i2c_t_ack_ack_val                    (w_t_ack_ack_val),
    .o_i2c_t_ack_go                         (w_t_ack_go),
    .i_hw_wdata_i2c_t_ack_go                (1'b0),
    .i_hw_we_i2c_t_ack_go                   (w_done_go),
    .o_i2c_t_pec_pec_pos                    (w_t_pec_pec_pos),
    .i_i2c_t_wake_wake_sts                  (w_sts_wake),
    .o_i2c_t_wake_arm                       (w_t_wake_arm),
    .i_hw_wdata_i2c_t_wake_arm              (1'b0),
    .i_hw_we_i2c_t_wake_arm                 (w_done_arm),
    .o_i2c_t_alert_alert_addr               (w_t_alert_alert_addr),
    .o_i2c_t_alert_req                      (w_t_alert_req),
    .i_hw_wdata_i2c_t_alert_req             (1'b0),
    .i_hw_we_i2c_t_alert_req                (w_done_alert),
    .i_i2c_t_sts_t_cnt                      (w_sts_cnt),
    .i_i2c_t_sts_t_tx_hold                  (w_sts_tx_hold),
    .i_i2c_t_sts_t_ack_hold                 (w_sts_ack_hold),
    .i_i2c_t_sts_t_busy                     (w_sts_busy),
    .i_i2c_t_sts_t_crc_ok                   (w_sts_crc_ok),
    .i_i2c_t_sts_tgt_state                  (w_tgt_state),
    .o_i2c_t_addr_a_en                      (w_t_addr_a_en),
    .i_hw_wdata_i2c_t_addr_a_en             (PARA_TGT_ADDR_NUM'(w_arp_en)),
    .i_hw_we_i2c_t_addr_a_en                (PARA_TGT_ADDR_NUM'(w_arp_we)),
    .o_i2c_t_addr_a_ten                     (w_t_addr_a_ten),
    .o_i2c_t_addr_a_mask                    (w_t_addr_a_mask),
    .o_i2c_t_addr_a_addr                    (w_t_addr_a_addr),
    .i_hw_wdata_i2c_t_addr_a_addr           (LPARA_ADDR_BITS'(w_arp_addr)),
    .i_hw_we_i2c_t_addr_a_addr              (PARA_TGT_ADDR_NUM'(w_arp_we)),
    .o_i2c_arp_dta_en                       (w_arp_dta_en),
    .o_i2c_arp_dta_addr                     (w_arp_dta_addr),
    .o_i2c_arp_addr_type                    (w_arp_addr_type),
    .o_i2c_arp_av                           (w_arp_av_bit),
    .i_hw_wdata_i2c_arp_av                  (w_arp_av),
    .i_hw_we_i2c_arp_av                     (w_arp_we),
    .o_i2c_arp_ar                           (w_arp_ar_bit),
    .i_hw_wdata_i2c_arp_ar                  (w_arp_ar),
    .i_hw_we_i2c_arp_ar                     (w_arp_we),
    .o_i2c_arp_udid_0_udid                  (w_udid[31:0]),
    .o_i2c_arp_udid_1_udid                  (w_udid[63:32]),
    .o_i2c_arp_udid_2_udid                  (w_udid[95:64]),
    .o_i2c_arp_udid_3_udid                  (w_udid[127:96]),
    .o_i2c_inj_inj_arb                      (w_inj_req[5]),
    .i_hw_wdata_i2c_inj_inj_arb             (1'b0),
    .i_hw_we_i2c_inj_inj_arb                (w_inj_clr_any[5]),
    .o_i2c_inj_inj_nack                     (w_inj_req[4]),
    .i_hw_wdata_i2c_inj_inj_nack            (1'b0),
    .i_hw_we_i2c_inj_inj_nack               (w_inj_clr_any[4]),
    .o_i2c_inj_inj_pec                      (w_inj_req[3]),
    .i_hw_wdata_i2c_inj_inj_pec             (1'b0),
    .i_hw_we_i2c_inj_inj_pec                (w_inj_clr_any[3]),
    .o_i2c_inj_inj_que                      (w_inj_req[2]),
    .i_hw_wdata_i2c_inj_inj_que             (1'b0),
    .i_hw_we_i2c_inj_inj_que                (w_inj_clr_any[2]),
    .o_i2c_inj_inj_reg                      (w_inj_req[1]),
    .i_hw_wdata_i2c_inj_inj_reg             (1'b0),
    .i_hw_we_i2c_inj_inj_reg                (w_inj_clr_any[1]),
    .o_i2c_inj_inj_scl                      (w_inj_req[0]),
    .i_hw_wdata_i2c_inj_inj_scl             (1'b0),
    .i_hw_we_i2c_inj_inj_scl                (w_inj_clr_any[0]),
    .o_i2c_sfty_raw_alm_fsm                 (w_sfty_raw[11]),
    .i_hw_wdata_i2c_sfty_raw_alm_fsm        (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_fsm           (w_sfty_raw_set[11]),
    .o_i2c_sfty_raw_alm_que_par             (w_sfty_raw[10]),
    .i_hw_wdata_i2c_sfty_raw_alm_que_par    (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_que_par       (w_sfty_raw_set[10]),
    .o_i2c_sfty_raw_alm_reg_par             (w_sfty_raw[9]),
    .i_hw_wdata_i2c_sfty_raw_alm_reg_par    (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_reg_par       (w_sfty_raw_set[9]),
    .o_i2c_sfty_raw_alm_apb_par             (w_sfty_raw[8]),
    .i_hw_wdata_i2c_sfty_raw_alm_apb_par    (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_apb_par       (w_sfty_raw_set[8]),
    .o_i2c_sfty_raw_alm_wake                (w_sfty_raw[7]),
    .i_hw_wdata_i2c_sfty_raw_alm_wake       (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_wake          (w_sfty_raw_set[7]),
    .o_i2c_sfty_raw_alm_dcls_host           (w_sfty_raw[6]),
    .i_hw_wdata_i2c_sfty_raw_alm_dcls_host  (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_dcls_host     (w_sfty_raw_set[6]),
    .o_i2c_sfty_raw_alm_csr_shadow          (w_sfty_raw[5]),
    .i_hw_wdata_i2c_sfty_raw_alm_csr_shadow (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_csr_shadow    (w_sfty_raw_set[5]),
    .o_i2c_sfty_raw_alm_wdt                 (w_sfty_raw[4]),
    .i_hw_wdata_i2c_sfty_raw_alm_wdt        (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_wdt           (w_sfty_raw_set[4]),
    .o_i2c_sfty_raw_alm_pad                 (w_sfty_raw[3]),
    .i_hw_wdata_i2c_sfty_raw_alm_pad        (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_pad           (w_sfty_raw_set[3]),
    .o_i2c_sfty_raw_alm_dcls_eng            (w_sfty_raw[2]),
    .i_hw_wdata_i2c_sfty_raw_alm_dcls_eng   (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_dcls_eng      (w_sfty_raw_set[2]),
    .o_i2c_sfty_raw_alm_bus_edc             (w_sfty_raw[1]),
    .i_hw_wdata_i2c_sfty_raw_alm_bus_edc    (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_bus_edc       (w_sfty_raw_set[1]),
    .o_i2c_sfty_raw_alm_que_crc             (w_sfty_raw[0]),
    .i_hw_wdata_i2c_sfty_raw_alm_que_crc    (1'b1),
    .i_hw_we_i2c_sfty_raw_alm_que_crc       (w_sfty_raw_set[0]),
    .i_i2c_sfty_sts_dcls_grp                (w_sfty_sts[14:12]),
    .i_i2c_sfty_sts_que_id                  (w_sfty_sts[11:9]),
    .i_i2c_sfty_sts_wdt_src                 (w_sfty_sts[8:6]),
    .i_i2c_sfty_sts_rail_n                  (w_sfty_sts[5]),
    .i_i2c_sfty_sts_rail_p                  (w_sfty_sts[4]),
    .i_i2c_sfty_sts_safe_state              (w_sfty_sts[3]),
    .i_i2c_sfty_sts_inj_ref                 (w_sfty_sts[2]),
    .i_i2c_sfty_sts_inj_armed               (w_sfty_sts[1]),
    .i_i2c_sfty_sts_key_open                (w_sfty_sts[0]),
    .o_i2c_sfty_key_key                     (w_sfty_key),
    .i_hw_clr_i2c_sfty_key_key              (w_sfty_key_clr),
    .o_i2c_sfty_inj_chk_sel                 (w_inj_chk_sel),
    .o_i2c_sfty_inj_wdt_sel                 (w_inj_wdt_sel),
    .o_i2c_sfty_inj_que_sel                 (w_inj_que_sel),
    .o_i2c_sfty_inj_inj_word                (w_sfty_inj[12]),
    .i_hw_wdata_i2c_sfty_inj_inj_word       (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_word          (w_inj_clr[12]),
    .o_i2c_sfty_inj_inj_ext                 (w_sfty_inj[11]),
    .i_hw_wdata_i2c_sfty_inj_inj_ext        (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_ext           (w_inj_clr[11]),
    .o_i2c_sfty_inj_inj_fsm                 (w_sfty_inj[10]),
    .i_hw_wdata_i2c_sfty_inj_inj_fsm        (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_fsm           (w_inj_clr[10]),
    .o_i2c_sfty_inj_inj_apb_par             (w_sfty_inj[9]),
    .i_hw_wdata_i2c_sfty_inj_inj_apb_par    (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_apb_par       (w_inj_clr[9]),
    .o_i2c_sfty_inj_inj_wake                (w_sfty_inj[8]),
    .i_hw_wdata_i2c_sfty_inj_inj_wake       (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_wake          (w_inj_clr[8]),
    .o_i2c_sfty_inj_inj_dcls_host           (w_sfty_inj[7]),
    .i_hw_wdata_i2c_sfty_inj_inj_dcls_host  (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_dcls_host     (w_inj_clr[7]),
    .o_i2c_sfty_inj_inj_csr_shadow          (w_sfty_inj[6]),
    .i_hw_wdata_i2c_sfty_inj_inj_csr_shadow (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_csr_shadow    (w_inj_clr[6]),
    .o_i2c_sfty_inj_inj_wdt                 (w_sfty_inj[5]),
    .i_hw_wdata_i2c_sfty_inj_inj_wdt        (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_wdt           (w_inj_clr[5]),
    .o_i2c_sfty_inj_inj_pad                 (w_sfty_inj[4]),
    .i_hw_wdata_i2c_sfty_inj_inj_pad        (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_pad           (w_inj_clr[4]),
    .o_i2c_sfty_inj_inj_dcls_eng            (w_sfty_inj[3]),
    .i_hw_wdata_i2c_sfty_inj_inj_dcls_eng   (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_dcls_eng      (w_inj_clr[3]),
    .o_i2c_sfty_inj_inj_bus_rd              (w_sfty_inj[2]),
    .i_hw_wdata_i2c_sfty_inj_inj_bus_rd     (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_bus_rd        (w_inj_clr[2]),
    .o_i2c_sfty_inj_inj_bus_wr              (w_sfty_inj[1]),
    .i_hw_wdata_i2c_sfty_inj_inj_bus_wr     (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_bus_wr        (w_inj_clr[1]),
    .o_i2c_sfty_inj_inj_que_crc             (w_sfty_inj[0]),
    .i_hw_wdata_i2c_sfty_inj_inj_que_crc    (1'b0),
    .i_hw_we_i2c_sfty_inj_inj_que_crc       (w_inj_clr[0]),
    .o_i2c_sfty_wdt_wd_que                  (w_wd_que),
    .o_i2c_sfty_wdt_wd_hold                 (w_wd_hold),
    .o_i2c_sfty_wdt_wd_cmd                  (w_wd_cmd)
  );

  // Host logic: queues, interrupts, DMA requests and register parity.
  m_i2c_host #(
    .PARA_EN_CTRL     (PARA_EN_CTRL),
    .PARA_EN_TGT      (PARA_EN_TGT),
    .PARA_DATA_PAR_EN (PARA_DATA_PAR_EN),
    .PARA_CMD_DEPTH   (PARA_CMD_DEPTH),
    .PARA_DATA_DEPTH  (PARA_DATA_DEPTH),
    .PARA_T_TX_DEPTH  (PARA_T_TX_DEPTH),
    .PARA_T_RX_DEPTH  (PARA_T_RX_DEPTH),
    .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
  ) u_host (
    .i_clk_core      (i_clk_core),
    .i_rst_n_core    (w_rst_n_core),
    .i_reg_wr_en     (w_wr_take),
    .i_reg_wr_addr   (w_wr_addr),
    .i_reg_rd_en     (w_reg_rd_en),
    .i_reg_rd_addr   (w_reg_rd_addr),
    .i_cmd_wdata     ({w_cmd_len, w_cmd_blk, w_cmd_hs, w_cmd_pec, w_cmd_stop, w_cmd_addr10,
                       w_cmd_addr, w_cmd_rnw}),
    .i_tx_wdata      (w_tx_wdata),
    .i_t_tx_wdata    ({w_t_tx_t_last, w_t_tx_t_wdata}),
    .o_resp_rdata    (w_resp_rdata),
    .o_rx_rdata      (w_rx_rdata),
    .o_t_rx_rdata    (w_t_rx_rdata),
    .i_que_clr       ({w_ctrl_act_t_rx_clr, w_ctrl_act_t_tx_clr, w_ctrl_act_rx_clr,
                       w_ctrl_act_tx_clr, w_ctrl_act_resp_clr, w_ctrl_act_cmd_clr}),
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
    .o_cmd_code      (w_cmd_code),
    .o_tx_code       (w_tx_code),
    .o_t_tx_code     (w_t_tx_code),
    .i_resp_code     (w_resp_code),
    .i_rx_code       (w_rx_code),
    .i_t_rx_code     (w_t_rx_code),
    .o_que_clr       (w_que_clr),
    .o_ev_que_crc    (w_ev_que_crc[0]),
    .o_ev_que_id     (w_ev_que_id[0]),
    .o_ev_par        (w_ev_par),
    .i_inj_que_crc   (w_inj_use[0]),
    .i_inj_que_sel   (w_inj_que_sel),
    .i_inj_chk_sel   (w_inj_chk_sel),
    .o_inj_que_done  (w_inj_que_done),
    .i_inj_open      (w_inj_open),
    .i_qmem_rd       ('0),
    .o_qmem_rd       (w_qmem_rd),
    .o_qmem_wr       (w_qmem_wr),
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
    .i_fsm_err       (w_fsm_err),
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
      .PARA_EN_HS       (PARA_EN_HS),
      .PARA_EN_UFM      (PARA_EN_UFM),
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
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
      .i_cmd_code       (w_cmd_code),
      .i_tx_code        (w_tx_code),
      .o_rx_code        (w_rx_code),
      .o_resp_code      (w_resp_code),
      .i_que_clr        (w_que_clr[3:0]),
      .o_ev_que_crc     (w_ev_que_crc[1]),
      .o_ev_que_id      (w_ev_que_id[1]),
      .i_sfty_stop      (w_sfty_stop),
      .i_inj_fsm        (w_inj_fsm_sel[0]),
      .o_cmd_active     (w_cmd_active),
      .o_que_wait       (w_que_wait[0]),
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
      .PARA_EN_HS       (PARA_EN_HS),
      .PARA_EN_UFM      (PARA_EN_UFM),
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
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
      .i_sfty_stop     (w_sfty_stop),
      .o_scl_held      (w_scl_held[0]),
      .i_inj_ext       (w_inj_use[11]),
      .i_inj_fsm       (w_inj_fsm_sel[1]),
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
    assign w_done_inj_pec  = 1'b0;     // the target role is present here and answers the request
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
    assign w_rx_code       = '0;
    assign w_resp_code     = '0;
    assign w_ev_que_crc[1] = 1'b0;
    assign w_ev_que_id[1]  = '0;
    assign w_cmd_active    = 1'b0;
    assign w_que_wait[0]   = 1'b0;
    assign w_scl_held[0]   = 1'b0;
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
      .PARA_TGT_ADDR_NUM (PARA_TGT_ADDR_NUM),
      .PARA_ASIL_TARGET  (PARA_ASIL_TARGET)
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
      .i_t_tx_code        (w_t_tx_code),
      .o_t_rx_code        (w_t_rx_code),
      .i_que_clr          (w_que_clr[5:4]),
      .o_ev_que_crc       (w_ev_que_crc[2]),
      .i_sfty_stop        (w_sfty_stop),
      .o_scl_held         (w_scl_held[1]),
      .i_inj_ext          (w_inj_use[11]),
      .i_inj_fsm          (w_inj_fsm_sel[4:2]),
      .o_que_wait         (w_que_wait[1]),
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
      .i_wake_hold        (w_tgt_wake_hold),
      .i_wake_byte        (w_tgt_wake_byte),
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
    assign w_t_rx_code      = '0;
    assign w_ev_que_crc[2]  = 1'b0;
    assign w_que_wait[1]    = 1'b0;
    assign w_scl_held[1]    = 1'b0;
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
    logic w_clk_sda_inv;
    logic w_clk_scl;
    logic w_clk_sda_n;

    // Clocks of the detector: the pins, or the scan clock in scan mode.
    m_vlsit_clk_inv u_clk_inv_sda (.i_clk_in (i_pad_sda), .o_clk_n (w_clk_sda_inv));
    VLSIT_CELL_CKMUX2 u_dont_touch_clk_scl (
      .I0 (i_pad_scl), .I1 (i_clk_dft_scan), .S (i_dft_scan_mode), .Z (w_clk_scl)
    );
    VLSIT_CELL_CKMUX2 u_dont_touch_clk_sda (
      .I0 (w_clk_sda_inv), .I1 (i_clk_dft_scan), .S (i_dft_scan_mode), .Z (w_clk_sda_n)
    );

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
      .o_wake_req       (w_wake_req),
      .i_cfg_a_en       (w_t_addr_a_en),
      .i_cfg_a_ten      (w_t_addr_a_ten),
      .i_cfg_a_mask     (w_t_addr_a_mask),
      .i_cfg_a_addr     (w_t_addr_a_addr),
      .i_cfg_gc_en      (w_t_ctrl_gc_en),
      .i_cfg_host_en    (w_t_ctrl_host_en),
      .i_cfg_arp_en     (w_t_ctrl_arp_en)
    );

    // Hold in the core clock (CDC-006).
    m_vlsit_afifo_cell_sync u_sync_hold (
      .i_clk_dst   (i_clk_core),
      .i_rst_n_dst (w_rst_n_core),
      .i_d         (w_wake_hold),
      .o_q         (w_wake_hold_sync)
    );
  end else begin : gen_no_wake
    // Without the detector there is no hold and no request.
    assign w_wake_hold      = 1'b0;
    assign w_wake_hold_sync = 1'b0;
    assign w_wake_byte      = '0;
    assign w_wake_scl_low   = 1'b0;
    assign w_wake_req       = 1'b0;
  end

  // Second detector on its own clock cells and synchronizer (ASIL D).
  if ((PARA_EN_WAKE != '0) && (PARA_ASIL_TARGET > 1)) begin : gen_wake_c
    logic w_clk_sda_inv_c;
    logic w_clk_scl_c;
    logic w_clk_sda_n_c;
    logic w_wake_hold_scl_c;
    logic w_wake_scl_low_c;
    logic w_wake_req_c;

    // Clocks of the second detector.
    m_vlsit_clk_inv u_clk_inv_sda_c (.i_clk_in (i_pad_sda), .o_clk_n (w_clk_sda_inv_c));
    VLSIT_CELL_CKMUX2 u_dont_touch_clk_scl_c (
      .I0 (i_pad_scl), .I1 (i_clk_dft_scan), .S (i_dft_scan_mode), .Z (w_clk_scl_c)
    );
    VLSIT_CELL_CKMUX2 u_dont_touch_clk_sda_c (
      .I0 (w_clk_sda_inv_c), .I1 (i_clk_dft_scan), .S (i_dft_scan_mode), .Z (w_clk_sda_n_c)
    );

    // Address search of the second detector.
    m_i2c_tgt_wake #(
      .PARA_TGT_ADDR_NUM (PARA_TGT_ADDR_NUM)
    ) u_tgt_wake_c (
      .i_clk_scl        (w_clk_scl_c),
      .i_clk_sda_n      (w_clk_sda_n_c),
      .i_rst_n_core     (w_rst_n_core),
      .i_rst_n_dft_scan (i_rst_n_dft_scan),
      .i_dft_scan_mode  (i_dft_scan_mode),
      .i_scl_pin        (i_pad_scl),
      .i_sda_pin        (i_pad_sda),
      .i_wake_arm       (w_wake_arm),
      .o_wake_hold      (w_wake_hold_scl_c),
      .o_wake_byte      (w_wake_byte_c),
      .o_wake_scl_low   (w_wake_scl_low_c),
      .o_wake_req       (w_wake_req_c),
      .i_cfg_a_en       (w_t_addr_a_en),
      .i_cfg_a_ten      (w_t_addr_a_ten),
      .i_cfg_a_mask     (w_t_addr_a_mask),
      .i_cfg_a_addr     (w_t_addr_a_addr),
      .i_cfg_gc_en      (w_t_ctrl_gc_en),
      .i_cfg_host_en    (w_t_ctrl_host_en),
      .i_cfg_arp_en     (w_t_ctrl_arp_en)
    );

    // Hold of the second detector in the core clock (CDC-011).
    m_vlsit_afifo_cell_sync u_sync_hold_c (
      .i_clk_dst   (i_clk_core),
      .i_rst_n_dst (w_rst_n_core),
      .i_d         (w_wake_hold_scl_c),
      .o_q         (w_wake_hold_c)
    );

    // Either detector holds SCL and asks for the core clock.
    VLSIT_CELL_OR2 u_dont_touch_wake_low (.A (w_wake_scl_low), .B (w_wake_scl_low_c),
                                          .Z (w_wake_scl_any));
    VLSIT_CELL_OR2 u_dont_touch_wake_req (.A (w_wake_req), .B (w_wake_req_c), .Z (o_wake_req));
  end else begin : gen_no_wake_c
    // One detector alone.
    assign w_wake_hold_c  = 1'b0;
    assign w_wake_byte_c  = '0;
    assign w_wake_scl_any = w_wake_scl_low;
    assign o_wake_req     = w_wake_req;
  end

  // Bus lines and the alert line in the core clock (CDC-004, CDC-005).
  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (1)
  ) u_sync_scl (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (w_rst_n_core),
    .i_d         (i_pad_scl),
    .o_q         (w_scl_sync)
  );

  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (1)
  ) u_sync_sda (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (w_rst_n_core),
    .i_d         (i_pad_sda),
    .o_q         (w_sda_sync)
  );

  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (1)
  ) u_sync_alert (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (w_rst_n_core),
    .i_d         (i_pad_alert_n),
    .o_q         (w_alert_n_sync)
  );

  // The safe state turns the hold of the detector off (INV-009). It comes from one flop, so
  // the hold without a clock stays free of glitches.
  if (PARA_ASIL_TARGET != 0) begin : gen_wake_safe
    logic w_safe_state_n;

    VLSIT_CELL_INV  u_dont_touch_safe_inv (.I (w_safe_state), .ZN (w_safe_state_n));
    VLSIT_CELL_AND2 u_dont_touch_wake_safe (.A (w_wake_scl_any), .B (w_safe_state_n),
                                            .Z (w_wake_scl_on));
  end else begin : gen_no_wake_safe
    // There is no safe state without the monitor.
    assign w_wake_scl_on = w_wake_scl_any;
  end

  // Output enables: the hold of the detector is added without a clock, and scan mode turns both
  // enables off.
  VLSIT_CELL_OR2  u_dont_touch_scl_hold (.A (w_scl_oe), .B (w_wake_scl_on), .Z (w_scl_oe_hold));
  VLSIT_CELL_AND2 u_dont_touch_scl_oe (.A (w_scl_oe_hold), .B (w_scan_off), .Z (o_pad_scl_oe));
  VLSIT_CELL_AND2 u_dont_touch_sda_oe (.A (w_sda_oe), .B (w_scan_off), .Z (o_pad_sda_oe));

  // Pad stage: filters, bus state, timers and pad outputs.
  m_i2c_pad #(
    .PARA_EN_HS       (PARA_EN_HS),
    .PARA_EN_UFM      (PARA_EN_UFM),
    .PARA_ASIL_TARGET (PARA_ASIL_TARGET)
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
    .i_safe_state    (w_safe_state),
    .i_inj_open      (w_inj_open),
    .i_scl_sync      (w_scl_sync),
    .i_sda_sync      (w_sda_sync),
    .i_alert_n_sync  (w_alert_n_sync),
    .o_pad_scl       (o_pad_scl),
    .o_scl_oe        (w_scl_oe),
    .o_pad_scl_cs_en (o_pad_scl_cs_en),
    .o_pad_sda       (o_pad_sda),
    .o_sda_oe        (w_sda_oe),
    .o_pad_drv_sel   (o_pad_drv_sel),
    .o_pad_flt_sel   (o_pad_flt_sel),
    .o_pad_alert_oe  (o_pad_alert_oe),
    .i_dft_scan_mode (i_dft_scan_mode),
    .o_scan_off      (w_scan_off)
  );

  // Safety stages (FEAT-013): bus stage, lockstep and monitor.
  if (PARA_ASIL_TARGET != '0) begin : gen_sfty
    logic w_rst_n_dly;
    logic w_rst_n_copy;
    logic w_ev_edc;
    logic w_ev_shadow;
    logic w_sbus_fsm_err;
    logic w_ev_dcls_eng;
    logic w_ev_dcls_host;
    logic [2:0] w_dcls_grp;
    logic [3:0] w_unused_inj;

    // The register block works in the core clock.
    assign w_clk_csr   = i_clk_core;
    assign w_rst_n_csr = w_rst_n_core;

    // APB access in the core clock with its codes. The readable registers are in address order, the
    // last one first, for the second read path.
    m_i2c_sfty_bus #(
      .PARA_ASIL_TARGET  (PARA_ASIL_TARGET),
      .PARA_TGT_ADDR_NUM (PARA_TGT_ADDR_NUM)
    ) u_sfty_bus (
      .i_clk_apb       (i_clk_apb),
      .i_rst_n_apb     (w_rst_n_apb),
      .i_clk_core      (i_clk_core),
      .i_rst_n_core    (w_rst_n_core),
      .i_apb_psel      (w_apb_psel),
      .i_apb_penable   (i_apb_penable),
      .i_apb_pwrite    (i_apb_pwrite),
      .i_apb_paddr     (i_apb_paddr),
      .i_apb_pwdata    (i_apb_pwdata),
      .i_apb_pstrb     (i_apb_pstrb),
      .i_apb_pprot     (i_apb_pprot),
      .i_apb_pcode     (i_apb_pcode),
      .o_apb_pready    (w_apb_pready),
      .o_apb_pslverr   (w_apb_pslverr),
      .o_apb_prdata    (w_apb_prdata),
      .o_apb_prcode    (o_apb_prcode),
      .o_csr_psel      (w_csr_psel),
      .o_csr_penable   (w_csr_penable),
      .o_csr_pwrite    (w_csr_pwrite),
      .o_csr_paddr     (w_csr_paddr),
      .o_csr_pwdata    (w_csr_pwdata),
      .o_csr_pstrb     (w_csr_pstrb),
      .o_csr_pprot     (w_csr_pprot),
      .i_csr_pready    (w_csr_pready),
      .i_csr_pslverr   (w_csr_pslverr),
      .i_csr_prdata    (w_csr_prdata),
      .i_reg_wr_en     (w_reg_wr_en),
      .i_reg_wr_addr   (w_reg_wr_addr),
      .o_wr_take       (w_wr_take),
      .o_wr_addr       (w_wr_addr),
      .i_que_wr        ({w_qmem_wr[LPARA_QMEM_W+4], w_qmem_wr[LPARA_QMEM_W+2],
                         w_qmem_wr[LPARA_QMEM_W]}),
      .i_que_wdata     ({{23'd0, w_qmem_wr[4*LPARA_WORD_W +: 9]}, w_qmem_wr[2*LPARA_WORD_W +: 32],
                         w_qmem_wr[31:0]}),
      .i_que_ovf       (w_irq_set[5]),
      .i_act_data      ({w_t_alert_req, w_t_wake_arm, w_t_ack_ack_val, w_t_ack_go,
                         w_ctrl_act_t_rx_clr, w_ctrl_act_t_tx_clr, w_ctrl_act_rx_clr,
                         w_ctrl_act_tx_clr, w_ctrl_act_resp_clr, w_ctrl_act_cmd_clr,
                         w_ctrl_act_rec_low, w_ctrl_act_recover, w_ctrl_act_resume,
                         w_ctrl_act_abort}),
      .i_act_clr       ({w_done_alert, w_done_arm, 1'b0, w_done_go, w_done_que_clr,
                         w_done_rec_low, w_done_recover, w_done_resume, w_done_abort}),
      .i_irq_data      ({w_s_irq_raw, w_t_irq_raw, w_irq_raw}),
      .i_irq_set       ({w_s_irq_set, w_t_irq_set, w_irq_set}),
      .i_rd2_data      ({{10'd0, w_wd_que, 2'd0, w_wd_hold, 2'd0, w_wd_cmd},
                          {5'd0, w_inj_chk_sel, w_inj_wdt_sel, 1'd0, w_inj_que_sel, 3'd0,
                           w_sfty_inj},
                          {13'd0, w_sfty_sts[14:12], 1'd0, w_sfty_sts[11:9], 1'd0,
                          w_sfty_sts[8:6], 2'd0, w_sfty_sts[5:0]}, {20'd0, w_sfty_raw},
                          {26'd0, w_inj_req}, w_prot_data[30], w_prot_data[29], w_prot_data[28],
                          w_prot_data[27], w_prot_data[26], w_prot_data[25], w_prot_data[24],
                          w_prot_data[23], w_prot_data[22],
                          {15'd0, w_sts_cnt, w_sts_tx_hold, w_sts_ack_hold, w_sts_busy,
                           w_sts_crc_ok, w_tgt_state},
                          {24'd0, w_t_alert_alert_addr, w_t_alert_req},
                          {26'd0, w_sts_wake, 3'd0, w_t_wake_arm}, w_prot_data[20],
                          {30'd0, w_t_ack_ack_val, w_t_ack_go}, w_prot_data[18],
                          {16'd0, w_t_rx_rdata[15:0]}, w_rx_rdata,
                          {w_resp_rdata[28:4], 3'd0, w_resp_rdata[3:0]}, w_prot_data[17],
                          w_prot_data[16], w_prot_data[15], w_prot_data[14], w_prot_data[13],
                          w_prot_data[12], w_prot_data[11], w_prot_data[10], w_prot_data[9],
                          {28'd0, w_s_irq_sts}, {28'd0, w_s_irq_inj}, w_prot_data[8],
                          {28'd0, w_s_irq_raw}, {16'd0, w_t_irq_sts}, {16'd0, w_t_irq_inj},
                          w_prot_data[7], {16'd0, w_t_irq_raw}, {18'd0, w_irq_sts},
                          {18'd0, w_irq_inj}, w_prot_data[6], {18'd0, w_irq_raw}, w_prot_data[5],
                          w_prot_data[4], w_prot_data[3], w_prot_data[2],
                          {8'd0, w_que_lvl[5], 8'd0, w_que_lvl[4]},
                          {w_que_lvl[3:2], 2'd0, w_que_lvl[1][5:0], 2'd0, w_que_lvl[0][5:0]},
                          {12'd0, w_cmd_state, 9'd0, w_sts_alert, w_sts_pad[2], w_sts_pad[3],
                           w_sts_pad[0], w_sts_own, w_halted, w_sts_ctrl_busy},
                          {22'd0, w_ctrl_act_t_rx_clr, w_ctrl_act_t_tx_clr, w_ctrl_act_rx_clr,
                           w_ctrl_act_tx_clr, w_ctrl_act_resp_clr, w_ctrl_act_cmd_clr,
                           w_ctrl_act_rec_low, w_ctrl_act_recover, w_ctrl_act_resume,
                          w_ctrl_act_abort}, w_prot_data[1], w_prot_data[0], LPARA_CAP_DEP_WORD,
                          LPARA_CAP_WORD, w_version[31:0]}),
      .i_prot_data     (w_prot_data),
      .i_ctrl_en_we    (w_ctrl_en_we),
      .i_ctrl_en_wdata (w_ctrl_en_wdata),
      .i_tgt_en_we     (w_tgt_en_we),
      .i_tgt_en_wdata  (w_tgt_en_wdata),
      .i_arp_we        (w_arp_we),
      .i_arp_en        (w_arp_en),
      .i_arp_addr      (w_arp_addr),
      .i_arp_av        (w_arp_av),
      .i_arp_ar        (w_arp_ar),
      .i_inj_bus_wr    (w_inj_use[1]),
      .i_inj_bus_rd    (w_inj_use[2]),
      .i_inj_shadow    (w_inj_use[6]),
      .i_inj_fsm       (w_inj_fsm_sel[5]),
      .i_inj_chk_sel   (w_inj_chk_sel),
      .i_inj_word      (w_inj_use[12]),
      .o_inj_done      ({w_inj_done[12], w_inj_done[6], w_inj_done[2], w_inj_done[1]}),
      .o_ev_edc        (w_ev_edc),
      .o_ev_shadow     (w_ev_shadow),
      .o_fsm_err       (w_sbus_fsm_err)
    );

    // APB parity injection in the APB clock (CDC-012).
    m_vlsit_afifo_cell_sync u_sync_inj (
      .i_clk_dst   (i_clk_apb),
      .i_rst_n_dst (w_rst_n_apb),
      .i_d         (w_inj_use[9]),
      .o_q         (w_inj_apb_par)
    );

    // Reset of the lockstep copies: two cycles after the reset of the main copies, or in scan
    // mode the reset of the main copies.
    VLSIT_CELL_MUX2 u_dont_touch_rst_copy (
      .I0 (w_rst_n_dly), .I1 (w_rst_n_core), .S (i_dft_scan_mode), .Z (w_rst_n_copy)
    );

    // Lockstep: every bus holds the ports of one block in the order of its port list.
    m_i2c_sfty_dcls #(
      .PARA_EN_CTRL      (PARA_EN_CTRL),
      .PARA_EN_TGT       (PARA_EN_TGT),
      .PARA_EN_HS        (PARA_EN_HS),
      .PARA_EN_UFM       (PARA_EN_UFM),
      .PARA_EN_WAKE      (PARA_EN_WAKE),
      .PARA_ARP_HW       (PARA_ARP_HW),
      .PARA_DATA_PAR_EN  (PARA_DATA_PAR_EN),
      .PARA_TGT_ADDR_NUM (PARA_TGT_ADDR_NUM),
      .PARA_CMD_DEPTH    (PARA_CMD_DEPTH),
      .PARA_DATA_DEPTH   (PARA_DATA_DEPTH),
      .PARA_T_TX_DEPTH   (PARA_T_TX_DEPTH),
      .PARA_T_RX_DEPTH   (PARA_T_RX_DEPTH),
      .PARA_ASIL_TARGET  (PARA_ASIL_TARGET)
    ) u_sfty_dcls (
      .i_clk_core      (i_clk_core),
      .i_rst_n_core    (w_rst_n_core),
      .o_rst_n_dly     (w_rst_n_dly),
      .i_rst_n_copy    (w_rst_n_copy),
      .i_in_cmd        ({w_cmd_valid, w_cmd_data, w_cmd_perr, w_tx_valid, w_tx_data, w_tx_perr,
                         w_rx_ready, w_resp_ready, w_cmd_code, w_tx_code, w_que_clr[3:0],
                         w_sfty_stop, w_inj_fsm_sel[0], w_ctrl_act_abort, w_ctrl_act_resume,
                         w_ctrl_act_recover, w_ctrl_act_rec_low, w_inj_arb, w_inj_nack, w_inj_pec,
                         w_bit_ready, w_bit_done, w_bit_rdata, w_bit_err, w_scl_flt, w_sda_flt,
                         w_tick, w_ctrl_run, w_config_speed, w_config_start_byte,
                         w_ctrl_cfg_hs_code, w_ctrl_cfg_retry_nack, w_ctrl_cfg_retry_arb,
                         w_ctrl_cfg_nack_go}),
      .i_out_cmd       ({w_cmd_ready, w_tx_ready, w_rx_valid, w_rx_data, w_resp_valid,
                         w_resp_data, w_rx_code, w_resp_code, w_ev_que_crc[1], w_ev_que_id[1],
                         w_cmd_active, w_que_wait[0], w_done_abort, w_done_resume, w_done_recover,
                         w_done_rec_low, w_done_inj_arb, w_done_inj_nack, w_done_inj_pec,
                         w_ev_resp_err, w_ev_arb_lost, w_ev_low_to, w_ev_ext_to, w_ev_rec_done,
                         w_ev_rec_fail, w_cmd_fsm_err, w_cmd_state, w_sts_own, w_ctrl_active,
                         w_bit_valid, w_bit_op, w_bit_data, w_bit_hs, w_bit_cancel, w_bit_inj_arb}),
      .i_in_bit        ({w_bit_valid, w_bit_op, w_bit_data, w_bit_hs, w_bit_cancel, w_bit_inj_arb,
                         w_sfty_stop, w_inj_use[11], w_inj_fsm_sel[1], w_scl_flt, w_sda_flt,
                         w_bus_busy, w_low_to,
                         w_tick, w_config_speed, w_tm_scl_high, w_tm_scl_low, w_tm_sta_sta_su,
                         w_tm_sta_sta_hd, w_tm_sto_buf, w_tm_sto_sto_su, w_tm_sda_dat_su,
                         w_tm_sda_dat_hd, w_tm_hs_scl_hs_high, w_tm_hs_scl_hs_low,
                         w_tm_hs_sda_hs_dat_su, w_tm_hs_sda_hs_dat_hd, w_tm_hs_sda_hs_cond,
                         w_to_ext_ext_ctrl, w_to_low_low_max}),
      .i_out_bit       ({w_bit_ready, w_bit_done, w_bit_rdata, w_bit_err, w_bit_fsm_err,
                         w_ctrl_scl, w_ctrl_sda, w_ctrl_cs_en, w_ctrl_hs, w_ctrl_rls,
                         w_scl_held[0]}),
      .i_in_tgt        ({w_t_tx_valid, w_t_tx_data, w_t_tx_perr, w_t_rx_ready, w_t_tx_code,
                         w_que_clr[5:4], w_sfty_stop, w_inj_use[11], w_inj_fsm_sel[4:2], w_t_ack_go,
                         w_t_ack_ack_val,
                         w_t_wake_arm, w_t_alert_req, w_inj_pec, w_arp_we, w_scl_flt, w_sda_flt,
                         w_ev_start, w_ev_stop, w_ev_rise, w_ev_fall, w_bus_busy, w_low_to,
                         w_tick, w_tgt_wake_hold, w_tgt_wake_byte, w_ctrl_active, w_tgt_run,
                         w_t_ctrl_ack_addr, w_t_ctrl_ack_byte, w_t_ctrl_arp_ack,
                         w_t_ctrl_rx_full_nack, w_t_ctrl_tx_empty_ff, w_t_ctrl_hs_tgt,
                         w_t_ctrl_gc_en, w_t_ctrl_host_en, w_t_ctrl_arp_en, w_t_ctrl_t_pec,
                         w_t_pec_pec_pos, w_t_alert_alert_addr, w_tm_sda_dat_su, w_tm_sda_dat_hd,
                         w_tm_hs_sda_hs_dat_su, w_tm_hs_sda_hs_dat_hd, w_to_ext_ext_tgt,
                         w_t_addr_a_en, w_t_addr_a_ten, w_t_addr_a_mask, w_t_addr_a_addr,
                         w_arp_dta_en, w_arp_dta_addr, w_arp_addr_type, w_arp_av_bit,
                         w_arp_ar_bit, w_udid}),
      .i_out_tgt       ({w_t_tx_ready, w_t_tx_flush, w_t_rx_valid, w_t_rx_data, w_t_rx_code,
                         w_ev_que_crc[2], w_scl_held[1], w_que_wait[1], w_done_go, w_done_arm,
                         w_done_alert, w_t_done_inj_pec, w_tgt_event, w_tgt_fsm_err, w_tgt_state,
                         w_sts_crc_ok, w_sts_busy, w_sts_ack_hold, w_sts_tx_hold, w_sts_cnt,
                         w_sts_wake, w_tgt_active, w_arp_load, w_arp_en, w_arp_addr, w_arp_av,
                         w_arp_ar, w_tgt_scl, w_tgt_sda, w_tgt_hs, w_alert_req, w_wake_arm,
                         o_clk_core_idle}),
      .i_in_host       ({w_wr_take, w_wr_addr, w_reg_rd_en, w_reg_rd_addr, w_cmd_len, w_cmd_blk,
                         w_cmd_hs, w_cmd_pec, w_cmd_stop, w_cmd_addr10, w_cmd_addr, w_cmd_rnw,
                         w_tx_wdata, w_t_tx_t_last, w_t_tx_t_wdata, w_ctrl_act_t_rx_clr,
                         w_ctrl_act_t_tx_clr, w_ctrl_act_rx_clr, w_ctrl_act_tx_clr,
                         w_ctrl_act_resp_clr, w_ctrl_act_cmd_clr, w_cmd_ready, w_tx_ready,
                         w_rx_valid, w_rx_data, w_resp_valid, w_resp_data, w_t_tx_ready,
                         w_t_tx_flush, w_t_rx_valid, w_t_rx_data, w_resp_code, w_rx_code,
                         w_t_rx_code, w_inj_use[0], w_inj_que_sel, w_inj_chk_sel, w_inj_open,
                         w_qmem_rd,
                         w_config_ctrl_en, w_ctrl_active, w_config_tgt_en, w_tgt_active,
                         w_arp_load, w_prot_data, w_inj_que, w_inj_reg, w_thr_resp_thr,
                         w_thr_tx_thr, w_thr_rx_thr, w_t_thr_t_tx_thr, w_t_thr_t_rx_thr,
                         w_dma_t_rx_dma, w_dma_t_tx_dma, w_dma_rx_dma, w_dma_tx_dma,
                         i_dma_tgt_rx_ack, i_dma_tgt_tx_ack, i_dma_rx_ack, i_dma_tx_ack,
                         w_ev_resp_err, w_ev_arb_lost, w_ev_low_to, w_ev_ext_to, w_ev_rec_done,
                         w_ev_rec_fail, w_done_abort, w_sts_pad[1], w_tgt_event, w_ev_apb_par,
                         w_fsm_err, w_irq_raw, w_irq_en, w_irq_inj, w_t_irq_raw, w_t_irq_en,
                         w_t_irq_inj, w_s_irq_raw, w_s_irq_en, w_s_irq_inj}),
      .i_out_host      ({w_resp_rdata, w_rx_rdata, w_t_rx_rdata, w_done_que_clr, w_que_lvl,
                         w_cmd_valid, w_cmd_data, w_cmd_perr, w_tx_valid, w_tx_data, w_tx_perr,
                         w_rx_ready, w_resp_ready, w_t_tx_valid, w_t_tx_data, w_t_tx_perr,
                         w_t_rx_ready, w_cmd_code, w_tx_code, w_t_tx_code, w_que_clr,
                         w_ev_que_crc[0], w_ev_que_id[0], w_ev_par, w_inj_que_done, w_qmem_wr,
                         w_ctrl_en_we, w_ctrl_en_wdata, w_ctrl_run, w_ctrl_on, w_tgt_en_we,
                         w_tgt_en_wdata, w_tgt_run, w_tgt_on, w_arp_we, w_done_inj_que,
                         w_done_inj_reg, o_dma_tgt_rx_req, o_dma_tgt_tx_req, o_dma_rx_req,
                         o_dma_tx_req, w_irq_set, w_irq_sts, w_t_irq_set, w_t_irq_sts,
                         w_s_irq_set, w_s_irq_sts, o_int_ctrl, o_int_tgt, o_int_safe}),
      .i_in_pad        ({w_ctrl_scl, w_ctrl_sda, w_ctrl_cs_en, w_ctrl_hs, w_ctrl_rls, w_tgt_scl,
                         w_tgt_sda, w_tgt_hs, w_alert_req, w_ctrl_on, w_tgt_on, w_config_speed,
                         w_config_loop_en, w_config_smb_free, w_config_filt_an, w_pad_fs_flt,
                         w_pad_hs_flt, w_tm_sto_buf, w_tm_tick_tick, w_to_low_low_max,
                         w_to_low_idle, w_inj_scl, w_safe_state, w_inj_open, w_scl_sync,
                         w_sda_sync, w_alert_n_sync}),
      .i_out_pad       ({w_scl_flt, w_sda_flt, w_ev_start, w_ev_stop, w_ev_rise, w_ev_fall,
                         w_bus_busy, w_low_to, w_tick, w_sts_pad, o_pad_scl, w_scl_oe,
                         o_pad_scl_cs_en, o_pad_sda, w_sda_oe, o_pad_drv_sel, o_pad_flt_sel,
                         o_pad_alert_oe}),
      .i_inj_dcls_eng  (w_inj_use[3]),
      .i_inj_dcls_host (w_inj_use[7]),
      .i_inj_chk_sel   (w_inj_chk_sel),
      .o_inj_done      ({w_inj_done[7], w_inj_done[3]}),
      .o_ev_dcls_eng   (w_ev_dcls_eng),
      .o_ev_dcls_host  (w_ev_dcls_host),
      .o_dcls_grp      (w_dcls_grp)
    );

    // Alarms, injections, watchdogs, pad monitor and detector handover.
    m_i2c_sfty_mon #(
      .PARA_ASIL_TARGET (PARA_ASIL_TARGET),
      .PARA_EN_CTRL     (PARA_EN_CTRL),
      .PARA_EN_TGT      (PARA_EN_TGT),
      .PARA_EN_UFM      (PARA_EN_UFM),
      .PARA_EN_WAKE     (PARA_EN_WAKE),
      .PARA_ARP_HW      (PARA_ARP_HW),
      .PARA_APB_PAR_EN  (PARA_APB_PAR_EN)
    ) u_sfty_mon (
      .i_clk_core       (i_clk_core),
      .i_rst_n_core     (w_rst_n_core),
      .i_ev_que_crc     (w_ev_que_crc),
      .i_ev_que_id      ({3'd4, w_ev_que_id}),
      .i_ev_bus_edc     (w_ev_edc),
      .i_ev_shadow      (w_ev_shadow),
      .i_ev_dcls_eng    (w_ev_dcls_eng),
      .i_ev_dcls_host   (w_ev_dcls_host),
      .i_dcls_grp       (w_dcls_grp),
      .i_ev_apb_par     (w_ev_apb_par),
      .i_ev_reg_par     (w_ev_par[0]),
      .i_ev_que_par     (w_ev_par[1]),
      .i_ev_fsm         ({w_sbus_fsm_err, w_tgt_fsm_err, w_bit_fsm_err, w_cmd_fsm_err}),
      .i_raw            (w_sfty_raw),
      .o_raw_set        (w_sfty_raw_set),
      .o_sts            (w_sfty_sts),
      .i_reg_wr_en      (w_wr_take),
      .i_reg_wr_addr    (w_wr_addr),
      .i_key            (w_sfty_key),
      .o_key_clr        (w_sfty_key_clr),
      .i_inj_req        ({w_inj_req, w_sfty_inj}),
      .i_inj_wdt_sel    (w_inj_wdt_sel),
      .i_inj_chk_sel    (w_inj_chk_sel),
      .i_frame_busy     (w_frame_busy),
      .i_inj_done       (w_inj_done),
      .o_inj            (w_inj_use),
      .o_inj_clr        (w_inj_clr),
      .o_inj_open       (w_inj_open),
      .o_inj_fsm        (w_inj_fsm_sel),
      .i_req_scl_n      ({w_tgt_scl, w_ctrl_scl}),
      .i_req_sda_n      ({w_tgt_sda, w_ctrl_sda}),
      .i_pad_scl_oe     (o_pad_scl_oe),
      .i_pad_sda_oe     (o_pad_sda_oe),
      .i_scl_flt        (w_scl_flt),
      .i_sda_flt        (w_sda_flt),
      .i_ctrl_on        (w_ctrl_on),
      .i_tgt_on         (w_tgt_on),
      .i_cfg_loop_en    (w_config_loop_en),
      .i_cfg_speed      (w_config_speed),
      .i_cfg_fs_flt     (w_pad_fs_flt),
      .i_cfg_tick       (w_tm_tick_tick),
      .i_cfg_wd_cmd     (w_wd_cmd),
      .i_cfg_wd_hold    (w_wd_hold),
      .i_cfg_wd_que     (w_wd_que),
      .i_cmd_active     (w_cmd_active),
      .i_scl_held       (w_scl_held),
      .i_que_wait       (w_que_wait),
      .o_sfty_stop      (w_sfty_stop),
      .i_wake_arm       (w_wake_arm),
      .i_wake_hold      (w_wake_hold_sync),
      .i_wake_hold_c    (w_wake_hold_c),
      .i_wake_byte      (w_wake_byte),
      .i_wake_byte_c    (w_wake_byte_c),
      .o_wake_hold      (w_tgt_wake_hold),
      .o_wake_byte      (w_tgt_wake_byte),
      .o_safety_alarm_p (o_safety_alarm_p),
      .o_safety_alarm_n (o_safety_alarm_n),
      .o_safe_state     (w_safe_state)
    );

    // The monitor uses these injections itself.
    assign w_unused_inj = {w_inj_use[10], w_inj_use[8], w_inj_use[5:4]};
    // Injections that are used outside the safety stages. The places 4, 5, 8 and 10 are used inside
    // the monitor.
    assign w_inj_done[0]     = w_inj_que_done;
    assign w_inj_done[5:4]   = '0;
    assign w_inj_done[8]     = 1'b0;
    assign w_inj_done[11:9]  = {w_done_inj_ext, 1'b0, w_ev_apb_par};
    assign w_inj_done[18:13] = {w_done_inj_arb, w_done_inj_nack, w_done_inj_pec_any, w_done_inj_que,
                                w_done_inj_reg, w_done_inj_scl};

    // Resets for a monitor of the SoC.
    assign o_rst_n_core_mon = w_rst_n_core;
    assign o_rst_n_apb_mon  = w_rst_n_apb;
  end else begin : gen_no_sfty
    logic [(2*LPARA_QMEM_W)+186:0] w_unused_sfty;

    // The register block has its APB port in the APB clock.
    assign w_clk_csr     = i_clk_apb;
    assign w_rst_n_csr   = w_rst_n_apb;
    assign w_csr_psel    = w_apb_psel;
    assign w_csr_penable = i_apb_penable;
    assign w_csr_pwrite  = i_apb_pwrite;
    assign w_csr_paddr   = i_apb_paddr;
    assign w_csr_pwdata  = i_apb_pwdata;
    assign w_csr_pstrb   = i_apb_pstrb;
    assign w_csr_pprot   = i_apb_pprot;
    assign w_wr_take     = w_reg_wr_en;
    assign w_wr_addr     = w_reg_wr_addr;
    assign w_apb_pready  = w_csr_pready;
    assign w_apb_pslverr = w_csr_pslverr;
    assign w_apb_prdata  = w_csr_prdata;

    // Registers of the safety part read 0; the injections of i2c_inj have no lock.
    assign w_sfty_raw_set  = '0;
    assign w_sfty_sts      = '0;
    assign w_sfty_key_clr  = 1'b1;
    assign w_inj_use       = {w_inj_req, 13'd0};
    assign w_inj_clr       = {6'd0, {13{1'b1}}};
    assign w_inj_done      = '0;
    assign w_inj_open      = 1'b0;
    assign w_inj_apb_par   = 1'b0;
    assign w_inj_fsm_sel   = '0;
    assign w_sfty_stop     = 1'b0;
    assign w_safe_state    = 1'b0;
    // The detector is connected to the target engine.
    assign w_tgt_wake_hold = w_wake_hold_sync;
    assign w_tgt_wake_byte = w_wake_byte;

    // Outputs of the safety part at their idle levels.
    assign o_apb_prcode     = '0;
    assign o_safety_alarm_p = 1'b0;
    assign o_safety_alarm_n = 1'b1;
    assign o_rst_n_core_mon = 1'b0;
    assign o_rst_n_apb_mon  = 1'b0;

    // Signals that only a safety build uses.
    assign w_unused_sfty = {i_apb_pcode, w_sfty_raw, w_sfty_key, w_sfty_inj, w_inj_wdt_sel,
                             w_inj_done, w_inj_que_done, w_done_inj_ext,
                             w_ev_que_crc, w_ev_que_id, w_ev_par, w_inj_use, w_wd_cmd, w_wd_hold,
                             w_wd_que, w_cmd_active, w_scl_held, w_que_wait, w_frame_busy,
                             w_qmem_rd, w_qmem_wr, w_wake_hold_c, w_wake_byte_c, w_inj_fsm_sel};
  end

endmodule

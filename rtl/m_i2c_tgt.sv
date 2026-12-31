/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : I2C 2.0 target engine (spec M04): finds own addresses, receives and sends bytes,
 *                holds SCL low while software or a queue is not ready, runs the checksum, the alert
 *                answer, the handover with the wake-up detector and, with PARA_ARP_HW = 1, the
 *                SMBus address resolution. A safety build checks the CRC of the bytes to send,
 *                makes the CRC of the received entries, and lets the watchdog end a frame (MF-07).
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, section 10.1, FSM Target engine, Address
 *                resolution engine and Wake-up handover.
 */
`timescale 1ns/1ps

module m_i2c_tgt #(
  // Parameter Description: High-speed mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_HS = 1,
  // Parameter Description: wake-up detector present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_WAKE = 1,
  // Parameter Description: who runs the SMBus address resolution.
  // Parameter values: 0 software, 1 hardware; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ARP_HW = 0,
  // Parameter Description: number of own address entries.
  // Parameter values: 1 to 4; default is 4.
  // Parameter unit: entry
  parameter logic [31:0] PARA_TGT_ADDR_NUM = 4,
  // Parameter Description: safety build; 1 and 2 add the queue CRC and the stop by the watchdog.
  // Parameter values: 0 (none), 1 (ASIL B) or 2 (ASIL D); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 0,
  // Queue CRC as XOR trees: x^8 + x^2 + x + 1, start 0xFF, over 43 bits, most significant first.
  localparam logic [7:0][42:0] LPARA_QCRC_MASK = {43'h4C66856A8E0, 43'h263342B5470,
                                                  43'h5319A15AA38, 43'h298CD0AD51C,
                                                  43'h14C66856A8E, 43'h4A63342B547,
                                                  43'h29571F7F243, 43'h18CD0AD51C1},
  localparam logic [7:0] LPARA_QCRC_INIT = 8'hCF,
  localparam logic [31:0] LPARA_CRC_POLY = 32'h07,
  localparam logic [31:0] LPARA_UDID_LEN = 32'h11,
  localparam logic [31:0] LPARA_HOST_NTF_LEN = 32'd3,
  localparam logic [31:0] LPARA_QUIET_LAST = 32'd7
) (
  // Core clock and reset
  input  wire                               i_clk_core,
  input  wire                               i_rst_n_core,

  // Target transmit queue: last mark and byte
  input  wire                               i_t_tx_valid,
  input  wire  [8:0]                        i_t_tx_data,
  input  wire                               i_t_tx_perr,
  output logic                              o_t_tx_ready,
  output logic                              o_t_tx_flush,

  // Target receive queue: source, kind and byte
  output logic                              o_t_rx_valid,
  output logic [14:0]                       o_t_rx_data,
  input  wire                               i_t_rx_ready,

  // Safety build: CRC of each queue entry, valid with the entry, and the clears of the entry
  // counts in the order transmit and receive queue
  input  wire  [7:0]                        i_t_tx_code,
  output logic [7:0]                        o_t_rx_code,
  input  wire  [1:0]                        i_que_clr,
  output logic                              o_ev_que_crc,

  // Safety build: stop by the watchdog, levels for the watchdog, and the state injections in the
  // order address resolution, handover, engine
  input  wire                               i_sfty_stop,
  output logic                              o_scl_held,
  input  wire                               i_inj_ext,
  input  wire  [2:0]                        i_inj_fsm,
  output logic                              o_que_wait,

  // Requests of software. Each level stays 1 until its done pulse
  input  wire                               i_act_go,
  input  wire                               i_act_ack_val,
  input  wire                               i_act_arm,
  input  wire                               i_act_alert,
  input  wire                               i_inj_pec,
  output logic                              o_done_go,
  output logic                              o_done_arm,
  output logic                              o_done_alert,
  output logic                              o_done_inj_pec,

  // Events: one bit for each cause of i2c_t_irq_raw, without the two threshold causes
  output logic [15:0]                       o_tgt_event,
  output logic                              o_fsm_err,

  // Status fields of i2c_t_sts and i2c_t_wake
  output logic [3:0]                        o_sts_state,
  output logic                              o_sts_crc_ok,
  output logic                              o_sts_busy,
  output logic                              o_sts_ack_hold,
  output logic                              o_sts_tx_hold,
  output logic [8:0]                        o_sts_cnt,
  output logic [1:0]                        o_sts_wake,
  output logic                              o_tgt_active,

  // Load of address entry 0 and of the address resolution flags
  output logic                              o_arp_load,
  output logic                              o_arp_en,
  output logic [6:0]                        o_arp_addr,
  output logic                              o_arp_av,
  output logic                              o_arp_ar,
  input  wire                               i_arp_load_ack,

  // Line requests: 0 pulls a line low
  output logic                              o_tgt_scl,
  output logic                              o_tgt_sda,
  output logic                              o_tgt_hs,
  output logic                              o_alert_req,

  // Filtered lines and bus events
  input  wire                               i_scl_flt,
  input  wire                               i_sda_flt,
  input  wire                               i_ev_start,
  input  wire                               i_ev_stop,
  input  wire                               i_ev_rise,
  input  wire                               i_ev_fall,
  input  wire                               i_bus_busy,
  input  wire                               i_low_to,
  input  wire                               i_tick,

  // Wake-up detector. The hold is synchronous to the core clock, and the byte is stable with it.
  output logic                              o_wake_arm,
  input  wire                               i_wake_hold,
  input  wire  [7:0]                        i_wake_byte,
  input  wire                               i_ctrl_active,
  output logic                              o_clk_core_idle,

  // Settings
  input  wire                               i_cfg_run,
  input  wire                               i_cfg_ack_addr,
  input  wire                               i_cfg_ack_byte,
  input  wire                               i_cfg_arp_ack,
  input  wire                               i_cfg_rx_full_nack,
  input  wire                               i_cfg_tx_empty_ff,
  input  wire                               i_cfg_hs_tgt,
  input  wire                               i_cfg_gc_en,
  input  wire                               i_cfg_host_en,
  input  wire                               i_cfg_arp_en,
  input  wire                               i_cfg_t_pec,
  input  wire  [8:0]                        i_cfg_pec_pos,
  input  wire  [6:0]                        i_cfg_alert_addr,
  input  wire  [11:0]                       i_cfg_dat_su,
  input  wire  [11:0]                       i_cfg_dat_hd,
  input  wire  [5:0]                        i_cfg_hs_dat_su,
  input  wire  [5:0]                        i_cfg_hs_dat_hd,
  input  wire  [15:0]                       i_cfg_ext_tgt,
  input  wire  [PARA_TGT_ADDR_NUM-1:0]      i_cfg_a_en,
  input  wire  [PARA_TGT_ADDR_NUM-1:0]      i_cfg_a_ten,
  input  wire  [PARA_TGT_ADDR_NUM-1:0][9:0] i_cfg_a_mask,
  input  wire  [PARA_TGT_ADDR_NUM-1:0][9:0] i_cfg_a_addr,
  input  wire                               i_cfg_dta_en,
  input  wire  [6:0]                        i_cfg_dta_addr,
  input  wire  [1:0]                        i_cfg_addr_type,
  input  wire                               i_cfg_av,
  input  wire                               i_cfg_ar,
  input  wire  [127:0]                      i_cfg_udid
);

  // FSM states, as numbered in i2c_t_sts.tgt_state. Encodings 11 to 15 are unused and recover to
  // ENUM_ST_TGT_IDLE.
  typedef enum logic [3:0] {
    ENUM_ST_TGT_IDLE = 4'd0,
    ENUM_ST_TGT_ADDR = 4'd1,
    ENUM_ST_TGT_ADEC = 4'd2,
    ENUM_ST_TGT_AACK = 4'd3,
    ENUM_ST_TGT_RX   = 4'd4,
    ENUM_ST_TGT_RDEC = 4'd5,
    ENUM_ST_TGT_RACK = 4'd6,
    ENUM_ST_TGT_LOAD = 4'd7,
    ENUM_ST_TGT_TX   = 4'd8,
    ENUM_ST_TGT_CACK = 4'd9,
    ENUM_ST_TGT_IGN  = 4'd10
  } tgt_state_type_def;

  // Handover states: the core clock searches (OFF), the detector is being armed (ARM), it searches
  // (ON), its byte is taken over (TAKE) and its hold is released (REL).
  typedef enum logic [2:0] {
    ENUM_ST_HND_OFF  = 3'd0,
    ENUM_ST_HND_ARM  = 3'd1,
    ENUM_ST_HND_ON   = 3'd2,
    ENUM_ST_HND_TAKE = 3'd3,
    ENUM_ST_HND_REL  = 3'd4
  } hnd_state_type_def;

  // Source codes of i2c_t_rx.t_src: the four address entries, then the special addresses.
  typedef enum logic [2:0] {
    ENUM_SRC_ENTRY0 = 3'd0,
    ENUM_SRC_ENTRY1 = 3'd1,
    ENUM_SRC_ENTRY2 = 3'd2,
    ENUM_SRC_ENTRY3 = 3'd3,
    ENUM_SRC_GC     = 3'd4,
    ENUM_SRC_HOST   = 3'd5,
    ENUM_SRC_ARP    = 3'd6,
    ENUM_SRC_ALERT  = 3'd7
  } src_type_def;

  // Entry kinds of i2c_t_rx.t_kind. A START code gets +1 for a read and +2 for a repeated START.
  typedef enum logic [3:0] {
    ENUM_KIND_DATA     = 4'h0,
    ENUM_KIND_START    = 4'h1,
    ENUM_KIND_STOP     = 4'h5,
    ENUM_KIND_STOP_PEC = 4'h6,
    ENUM_KIND_STOP_ERR = 4'h7
  } kind_type_def;

  // Internal signal declarations
  tgt_state_type_def reg_fsm_tgt_current_state;
  tgt_state_type_def w_fsm_tgt_nxt_state;
  logic w_st_adec;
  logic w_st_rdec;
  logic w_st_load;
  logic reg_rdec_dly;
  logic reg_load_dly;
  logic reg_dec_set;
  logic reg_dec_act;
  logic reg_tx_avail;
  logic reg_tx_que;
  logic reg_rx_rdy;
  tgt_state_type_def w_run_nxt_state;
  logic w_st_tx;

  logic w_start;
  logic w_stop;
  logic w_end;
  logic w_kill;
  logic w_ext_to;
  logic w_in_byte;
  logic w_in_ack;
  logic w_byte_end;
  logic w_ack_end;
  logic [3:0] reg_bit_cnt;
  logic [7:0] reg_shift;
  logic reg_ack_smp;
  logic [8:0] reg_cnt;

  logic [PARA_TGT_ADDR_NUM-1:0] w_hit;
  logic [PARA_TGT_ADDR_NUM-1:0] w_hit_ten;
  logic [PARA_TGT_ADDR_NUM-1:0] reg_hit;
  logic [PARA_TGT_ADDR_NUM-1:0] reg_hit_ten;
  logic [PARA_TGT_ADDR_NUM-1:0] reg_ten_cand;
  logic [PARA_TGT_ADDR_NUM-1:0] reg_ten_own;
  logic [3:0] w_hit_spc;
  logic [3:0] reg_hit_spc;
  logic reg_hit_code;
  logic reg_ten_more;
  logic w_adr_hit;
  logic w_hit_any;
  logic reg_adr_hit;
  logic reg_ten_hit;
  logic w_dec_adr;
  logic w_ten_hit;
  src_type_def w_src;
  src_type_def w_hit_src;
  src_type_def reg_hit_src;
  src_type_def reg_src;
  logic w_silent;
  logic reg_silent;

  logic reg_rnw;
  logic w_rnw;
  logic reg_busy;
  logic reg_frame;
  logic reg_bad;
  logic reg_stored;
  logic w_need_store;
  logic w_full;
  logic w_push;
  logic w_sw_ack;
  logic w_go;
  logic w_hw_ack;
  logic w_dec_act;
  logic w_dec_set;
  logic w_dec_val;
  logic w_dec_wait;
  logic reg_hw_adr;
  logic reg_hw_byte;
  logic reg_sil_adr;
  logic reg_sw_adr;
  logic reg_sw_byte;
  logic reg_ack;
  logic w_miss;

  logic reg_ent_vld;
  logic [14:0] reg_ent_data;
  logic [3:0] w_ent_kind;
  logic reg_stop_pend;
  kind_type_def reg_stop_kind;
  src_type_def reg_stop_src;
  kind_type_def reg_sr_kind;
  kind_type_def w_stop_kind;
  logic w_pec_bad;
  logic w_stop_set;

  logic [7:0] reg_crc;
  logic reg_crc_ok;
  logic w_crc_zero;
  logic w_crc_en;
  logic w_crc_in;

  logic reg_send_crc;
  logic reg_tx_end;
  logic w_t_tx_vld;
  logic w_t_tx_err;
  logic w_sfty_stop;
  logic w_inj_ext;
  logic [2:0] w_inj_fsm;
  logic [3:0] w_state_chk;
  logic w_tx_que;
  logic w_tx_avail;
  logic w_tx_load;
  logic [7:0] w_tx_byte;
  logic w_tx_wait;
  logic reg_tx_wait_dly;
  logic w_sda_lost;

  logic [11:0] reg_hd_cnt;
  logic reg_hd_zero;
  logic [11:0] w_hd_val;
  logic [11:0] w_su_val;
  logic [11:0] reg_su_cnt;
  logic reg_su_zero;
  logic w_hold_req;
  logic reg_hold_req;
  logic reg_flush;
  logic reg_done_inj;
  logic w_hnd_hold;
  logic w_hs_wait;
  logic reg_hold;
  logic reg_sda;
  logic w_sda_val;
  logic reg_hs_pend;
  logic reg_hs;
  logic reg_hs_skip;
  logic [15:0] reg_ext_sum;
  logic reg_ext_hit;
  logic reg_ext_cry;

  logic w_hnd_on;
  logic w_take_shift;
  logic w_take_bit;
  logic w_take_end;
  logic w_hnd_err;
  logic w_arp_err;
  logic w_arp_ack_adr;
  logic w_arp_ack_byte;
  logic [7:0] w_arp_byte;
  logic w_ev_arp_addr;
  logic w_ev_arp_rst;
  logic w_done_arm;

  logic reg_done_go;
  logic reg_done_alert;
  logic [15:0] reg_event;
  logic [15:0] w_event;
  logic reg_fsm_err;

  // Serial step of the checksum x^8 + x^2 + x + 1, most significant bit first.
  function automatic logic [7:0] f_crc_step(
    input logic [7:0] i_crc,
    input logic       i_bit
  );
    f_crc_step = {i_crc[6:0], 1'b0} ^ ({8{i_crc[7] ^ i_bit}} & LPARA_CRC_POLY[7:0]);
  endfunction

  // CRC of a queue entry: queue number, sequence count and the entry, extended with zeros.
  function automatic logic [7:0] f_que_crc(
    input logic [2:0]  i_id,
    input logic [7:0]  i_cnt,
    input logic [31:0] i_word
  );
    for (int unsigned i = 0; i < 8; i++)
      f_que_crc[i] = (^({i_id, i_cnt, i_word} & LPARA_QCRC_MASK[i])) ^ LPARA_QCRC_INIT[i];
  endfunction

  // State that the check of the engine sees. An injection shows a check an unused code; the state
  // machine itself is not disturbed.
  assign w_inj_fsm   = i_inj_fsm & {3{(PARA_ASIL_TARGET != '0)}};
  assign w_state_chk = reg_fsm_tgt_current_state | {4{w_inj_fsm[0]}};

  // Queue entries of a safety build. A byte to send is seen by the engine only after the registered
  // result of its CRC check; a wrong entry is handled like an entry with a parity error.
  if (PARA_ASIL_TARGET != '0) begin : gen_crc
    logic [7:0] reg_tx_cnt;
    logic [7:0] reg_rx_cnt;
    logic reg_ent_chk;
    logic reg_ent_bad;
    logic w_bad_ev;
    logic reg_bad_dly;
    logic reg_ev_crc;

    // Entry with a finished check, and one event for each wrong entry.
    assign w_t_tx_vld = i_t_tx_valid & reg_ent_chk;
    assign w_t_tx_err = i_t_tx_perr | reg_ent_bad;
    assign w_bad_ev   = w_t_tx_vld & reg_ent_bad;

    // Check of the entry at the queue output, the sequence counts of the engine side, and the
    // event. A clear of a queue sets its count to 0.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_code_chk
      if (!i_rst_n_core) begin
        reg_tx_cnt  <= '0;
        reg_rx_cnt  <= '0;
        reg_ent_chk <= 1'b0;
        reg_ent_bad <= 1'b0;
        reg_bad_dly <= 1'b0;
        reg_ev_crc  <= 1'b0;
      end else begin
        reg_tx_cnt  <= i_que_clr[0] ? '0 :
                                      ((i_t_tx_valid & o_t_tx_ready) ? (reg_tx_cnt + 1'b1) : reg_tx_cnt);
        reg_rx_cnt  <= i_que_clr[1] ? '0 :
                                      ((o_t_rx_valid & i_t_rx_ready) ? (reg_rx_cnt + 1'b1) : reg_rx_cnt);
        reg_ent_chk <= i_t_tx_valid;
        reg_ent_bad <= (i_t_tx_code != f_que_crc(3'd4, reg_tx_cnt, {23'd0, i_t_tx_data}));
        reg_bad_dly <= w_bad_ev;
        reg_ev_crc  <= w_bad_ev & ~reg_bad_dly;
      end
    end

    // Code of a received entry, event, stop, and the levels for the watchdog. The engine waits for
    // software only while it holds SCL.
    assign o_t_rx_code  = f_que_crc(3'd5, reg_rx_cnt, {17'd0, o_t_rx_data});
    assign o_ev_que_crc = reg_ev_crc;
    assign w_sfty_stop  = i_sfty_stop;
    assign w_inj_ext    = i_inj_ext;
    assign o_scl_held   = reg_hold;
    assign o_que_wait   = reg_hold & (w_tx_wait | w_full | w_hs_wait);
  end else begin : gen_no_crc
    logic w_unused_crc;

    // Without the safety build the entries are used as they come and the ports have no use.
    assign w_unused_crc = ^{i_t_tx_code, i_que_clr, i_sfty_stop, i_inj_ext};
    assign w_t_tx_vld   = i_t_tx_valid;
    assign w_t_tx_err   = i_t_tx_perr;
    assign o_t_rx_code  = '0;
    assign o_ev_que_crc = 1'b0;
    assign w_sfty_stop  = 1'b0;
    assign w_inj_ext    = 1'b0;
    assign o_scl_held   = 1'b0;
    assign o_que_wait   = 1'b0;
  end

  // State decodes that are used more than once. The decision about a data byte and the load of a
  // byte start in the second cycle of their state, when their terms are registered. A decision is
  // registered too, so ADEC and RDEC last one more cycle in which nothing else happens.
  assign w_st_adec = (reg_fsm_tgt_current_state == ENUM_ST_TGT_ADEC) & ~reg_dec_set;
  assign w_st_rdec = (reg_fsm_tgt_current_state == ENUM_ST_TGT_RDEC) & reg_rdec_dly & ~reg_dec_set;
  assign w_st_load = (reg_fsm_tgt_current_state == ENUM_ST_TGT_LOAD) & reg_load_dly;
  assign w_st_tx   = (reg_fsm_tgt_current_state == ENUM_ST_TGT_TX);

  // Bus events of the engine. They are ignored while the detector searches. When the target is
  // being turned off, a START ends the frame like a STOP.
  assign w_start = i_ev_start & ~w_hnd_on & i_cfg_run & ~reg_hs_skip;
  assign w_stop  = (i_ev_stop | (i_ev_start & ~i_cfg_run)) & ~w_hnd_on;
  assign w_kill  = i_low_to | w_ext_to | w_sfty_stop;
  assign w_end   = w_stop | w_kill;

  // Bit count decode: a byte ends with the falling edge after its eighth rising edge, the
  // acknowledge with the falling edge after its rising edge.
  assign w_in_byte  = (reg_fsm_tgt_current_state == ENUM_ST_TGT_ADDR) | w_st_tx |
                      (reg_fsm_tgt_current_state == ENUM_ST_TGT_RX);
  // States of an acknowledge bit.
  assign w_in_ack   = (reg_fsm_tgt_current_state == ENUM_ST_TGT_AACK) |
                      (reg_fsm_tgt_current_state == ENUM_ST_TGT_RACK) |
                      (reg_fsm_tgt_current_state == ENUM_ST_TGT_CACK);
  // Last falling edge of the byte and of the acknowledge.
  assign w_byte_end = i_ev_fall & w_in_byte & (reg_bit_cnt == 4'd8);
  assign w_ack_end  = i_ev_fall & w_in_ack & (reg_bit_cnt == 4'd1);

  // Address compare of one entry: a 7-bit address, or the first byte, the second byte and the read
  // byte of a 10-bit address. The result is registered (DP-003) while SCL is still high.
  for (genvar gi = 0; gi < PARA_TGT_ADDR_NUM; gi++) begin : gen_hit
    logic w_eq_low;
    logic w_eq_seven;
    logic w_eq_first;
    // Compare of the three forms with the mask of the entry.
    assign w_eq_low      = ~|((reg_shift ^ i_cfg_a_addr[gi][7:0]) & ~i_cfg_a_mask[gi][7:0]);
    assign w_eq_seven    = ~|((reg_shift[7:1] ^ i_cfg_a_addr[gi][6:0]) & ~i_cfg_a_mask[gi][6:0]);
    assign w_eq_first    = (reg_shift[7:3] == 5'b11110) &
                           ~|((reg_shift[2:1] ^ i_cfg_a_addr[gi][9:8]) & ~i_cfg_a_mask[gi][9:8]);
    // First byte of a write with a 10-bit address of this entry.
    assign w_hit_ten[gi] = i_cfg_a_en[gi] & i_cfg_a_ten[gi] & ~reg_ten_more & w_eq_first &
                           ~reg_shift[0];
    // Hit of the entry for the kind of byte that was received.
    always_comb begin : p_com_hit
      w_hit[gi] = 1'b0;
      casez ({i_cfg_a_ten[gi], reg_ten_more})
        2'b00:   w_hit[gi] = i_cfg_a_en[gi] & w_eq_seven;
        2'b10:   w_hit[gi] = i_cfg_a_en[gi] & reg_ten_own[gi] & w_eq_first & reg_shift[0];
        2'b11:   w_hit[gi] = i_cfg_a_en[gi] & reg_ten_cand[gi] & w_eq_low;
        default: w_hit[gi] = 1'b0;
      endcase
    end
  end

  // Special addresses: general call and SMBus host for a write, device default address, and the
  // alert response address while this device asks for attention.
  assign w_hit_spc[0] = i_cfg_gc_en & (reg_shift == 8'h00) & ~reg_ten_more;
  assign w_hit_spc[1] = i_cfg_host_en & (reg_shift == 8'h10) & ~reg_ten_more;
  assign w_hit_spc[2] = i_cfg_arp_en & (reg_shift[7:1] == 7'h61) & ~reg_ten_more;
  assign w_hit_spc[3] = o_alert_req & (reg_shift == 8'h19) & ~reg_ten_more;

  // Match result and source code, registered before their use. The lowest entry wins. At least
  // four cycles lie between the last rising edge of the byte and its falling edge.
  assign w_hit_any = (|reg_hit) | (|reg_hit_spc);
  assign w_adr_hit = reg_adr_hit;
  assign w_ten_hit = reg_ten_hit;
  assign w_src     = reg_hit_src;
  // Source code.
  always_comb begin : p_com_src
    w_hit_src = ENUM_SRC_ENTRY0;
    casez ({reg_hit_spc, 4'(reg_hit)})
      8'b???????1: w_hit_src = ENUM_SRC_ENTRY0;
      8'b??????10: w_hit_src = ENUM_SRC_ENTRY1;
      8'b?????100: w_hit_src = ENUM_SRC_ENTRY2;
      8'b????1000: w_hit_src = ENUM_SRC_ENTRY3;
      8'b???10000: w_hit_src = ENUM_SRC_GC;
      8'b??100000: w_hit_src = ENUM_SRC_HOST;
      8'b?1000000: w_hit_src = ENUM_SRC_ARP;
      8'b10000000: w_hit_src = ENUM_SRC_ALERT;
      default:     w_hit_src = ENUM_SRC_ENTRY0;
    endcase
  end

  // Decision about an address or a byte. The entry is stored first; then hardware answers, or
  // software answers with go. Commands of the hardware address resolution are not stored.
  assign w_silent     = w_st_adec ? reg_sil_adr : reg_silent;
  // An entry is stored once, when the queue has space. In High-speed mode it is kept back here.
  assign w_need_store = w_dec_act & ~w_silent & ~reg_stored;
  assign w_full       = w_need_store & ~reg_rx_rdy & ~reg_ent_vld & ~reg_stop_pend & ~reg_hs;
  assign w_push       = w_need_store & ~reg_ent_vld & ~reg_stop_pend & (reg_rx_rdy | reg_hs);
  assign w_sw_ack     = w_st_adec ? reg_sw_adr : reg_sw_byte;
  // Decision of software, cycles in which a decision is due, an answered address, and the answer
  // of hardware.
  assign w_go         = i_act_go & ~reg_done_go;
  assign w_dec_act    = (w_st_adec & w_adr_hit) | w_st_rdec;
  assign w_dec_adr    = (reg_fsm_tgt_current_state == ENUM_ST_TGT_ADEC) & reg_dec_set;
  assign w_hw_ack     = (reg_fsm_tgt_current_state == ENUM_ST_TGT_ADEC) ? reg_hw_adr : reg_hw_byte;

  // Outcome of the decision: whether it is made in this cycle, and its value. Hardware answers in
  // the cycle of the store or later, software answers after the store.
  always_comb begin : p_com_dec
    w_dec_set = 1'b0;
    w_dec_val = w_hw_ack;
    casez ({w_dec_act, w_silent, (w_full & i_cfg_rx_full_nack), reg_stored, w_push, w_sw_ack})
      6'b11????: w_dec_set = 1'b1;
      6'b101???: begin
        w_dec_set = 1'b1;
        w_dec_val = 1'b0;
      end
      6'b1001?0: w_dec_set = 1'b1;
      6'b100010: w_dec_set = 1'b1;
      6'b1001?1: begin
        w_dec_set = w_go;
        w_dec_val = i_act_ack_val;
      end
      default: w_dec_set = 1'b0;
    endcase
  end

  // Wait: the decision is not made in its first cycle. Miss: the address belongs to another device.
  assign w_dec_wait = w_dec_act & reg_dec_act;
  assign w_miss     = w_st_adec & ~w_adr_hit & ~w_ten_hit;

  // Transmit data: the checksum, the alert answer, a byte of the address resolution, 0xFF after
  // the end of the message, or the queue.
  assign w_tx_que = ~reg_silent & (reg_src != ENUM_SRC_ALERT) & ~reg_send_crc & ~reg_tx_end;
  // Byte and its availability.
  always_comb begin : p_com_tx
    w_tx_byte  = 8'hFF;
    w_tx_avail = 1'b1;
    casez ({reg_silent, reg_tx_end, reg_send_crc, (reg_src == ENUM_SRC_ALERT), w_t_tx_vld})
      5'b1????: w_tx_byte = w_arp_byte;
      5'b01???: w_tx_byte = 8'hFF;
      5'b001??: w_tx_byte = reg_crc ^ {7'd0, i_inj_pec};
      5'b0001?: w_tx_byte = {i_cfg_alert_addr, 1'b0};
      5'b00001: w_tx_byte = i_t_tx_data[7:0];
      default:  w_tx_avail = i_cfg_tx_empty_ff;
    endcase
  end

  // Load of a byte, wait for the queue, and collision with another target. A byte of the queue is
  // loaded only while it is still there, because a clear of the queue can take it away.
  assign w_tx_load  = w_st_load & reg_tx_avail & (~reg_tx_que | w_t_tx_vld);
  assign w_tx_wait  = w_st_load & ~w_tx_load;
  assign w_sda_lost = w_st_tx & i_ev_rise & reg_sda & ~i_sda_flt;

  // Checksum input: at the falling edge after each data bit, or a bit of the detector byte.
  assign w_crc_en   = (i_ev_fall & w_in_byte & (reg_bit_cnt != '0)) | w_take_shift;
  assign w_crc_zero = (reg_crc == '0);
  // Input bit of the checksum.
  always_comb begin : p_com_crc_in
    w_crc_in = reg_shift[0];
    casez ({w_take_shift, w_st_tx})
      2'b1?:   w_crc_in = w_take_bit;
      2'b01:   w_crc_in = reg_shift[7];
      default: w_crc_in = reg_shift[0];
    endcase
  end

  // STOP entry: an error, a wrong checksum of a received message, or no error. A host notify has
  // no checksum.
  assign w_pec_bad  = i_cfg_t_pec & ~reg_rnw & (reg_cnt != '0) & ~reg_crc_ok &
                      (reg_src != ENUM_SRC_HOST);
  // A STOP entry ends each message that has a START entry.
  assign w_stop_set = reg_busy & ~reg_silent &
                      (w_end | w_miss | (w_st_adec & w_adr_hit & w_silent));
  // Kind of the STOP entry.
  always_comb begin : p_com_stop_kind
    w_stop_kind = ENUM_KIND_STOP;
    casez ({(reg_bad | w_kill), w_pec_bad})
      2'b1?:   w_stop_kind = ENUM_KIND_STOP_ERR;
      2'b01:   w_stop_kind = ENUM_KIND_STOP_PEC;
      default: w_stop_kind = ENUM_KIND_STOP;
    endcase
  end

  // Direction of the message. The second byte of a 10-bit address has no direction bit; the
  // frame is a write.
  assign w_rnw      = reg_shift[0] & ~reg_ten_more;
  // Kind of the entry that is stored in ADEC or RDEC. A START kind counts the direction and the
  // repeated START.
  assign w_ent_kind = w_st_adec ? (ENUM_KIND_START + {2'd0, reg_busy, w_rnw}) : ENUM_KIND_DATA;

  // Next state inside a frame.
  always_comb begin : p_com_fsm_run
    w_run_nxt_state = reg_fsm_tgt_current_state;
    case (reg_fsm_tgt_current_state)
      ENUM_ST_TGT_IDLE: begin
        if (w_take_end)
          w_run_nxt_state = ENUM_ST_TGT_ADEC;
      end
      ENUM_ST_TGT_ADDR: begin
        if (w_byte_end)
          w_run_nxt_state = ENUM_ST_TGT_ADEC;
      end
      ENUM_ST_TGT_ADEC: begin
        casez ({((reg_dec_set & reg_ack) | (w_st_adec & w_ten_hit)), (reg_dec_set | w_miss)})
          2'b1?:   w_run_nxt_state = ENUM_ST_TGT_AACK;
          2'b01:   w_run_nxt_state = ENUM_ST_TGT_IGN;
          default: w_run_nxt_state = ENUM_ST_TGT_ADEC;
        endcase
      end
      ENUM_ST_TGT_AACK: begin
        casez ({w_ack_end, reg_ten_more, reg_rnw})
          3'b11?:  w_run_nxt_state = ENUM_ST_TGT_ADDR;
          3'b101:  w_run_nxt_state = ENUM_ST_TGT_LOAD;
          3'b100:  w_run_nxt_state = ENUM_ST_TGT_RX;
          default: w_run_nxt_state = ENUM_ST_TGT_AACK;
        endcase
      end
      ENUM_ST_TGT_RX: begin
        if (w_byte_end)
          w_run_nxt_state = ENUM_ST_TGT_RDEC;
      end
      ENUM_ST_TGT_RDEC: begin
        if (reg_dec_set)
          w_run_nxt_state = ENUM_ST_TGT_RACK;
      end
      ENUM_ST_TGT_RACK: begin
        if (w_ack_end)
          w_run_nxt_state = reg_ack ? ENUM_ST_TGT_RX : ENUM_ST_TGT_IGN;
      end
      ENUM_ST_TGT_LOAD: begin
        if (w_tx_load)
          w_run_nxt_state = ENUM_ST_TGT_TX;
      end
      ENUM_ST_TGT_TX: begin
        casez ({w_sda_lost, w_byte_end})
          2'b1?:   w_run_nxt_state = ENUM_ST_TGT_IGN;
          2'b01:   w_run_nxt_state = ENUM_ST_TGT_CACK;
          default: w_run_nxt_state = ENUM_ST_TGT_TX;
        endcase
      end
      ENUM_ST_TGT_CACK: begin
        if (w_ack_end)
          w_run_nxt_state = reg_ack_smp ? ENUM_ST_TGT_IGN : ENUM_ST_TGT_LOAD;
      end
      ENUM_ST_TGT_IGN: w_run_nxt_state = ENUM_ST_TGT_IGN;
      default:         w_run_nxt_state = ENUM_ST_TGT_IDLE;
    endcase
  end

  // Next state. The end of a frame and a START have priority in every state.
  always_comb begin : p_com_fsm_nxt
    w_fsm_tgt_nxt_state = w_run_nxt_state;
    casez ({w_end, w_start})
      2'b1?:   w_fsm_tgt_nxt_state = ENUM_ST_TGT_IDLE;
      2'b01:   w_fsm_tgt_nxt_state = ENUM_ST_TGT_ADDR;
      default: w_fsm_tgt_nxt_state = w_run_nxt_state;
    endcase
  end

  // SDA value of each state. It is placed when the hold time after the falling edge is over.
  always_comb begin : p_com_fsm_out
    w_sda_val = 1'b1;
    case (reg_fsm_tgt_current_state)
      ENUM_ST_TGT_AACK: w_sda_val = 1'b0;
      ENUM_ST_TGT_RACK: w_sda_val = ~reg_ack;
      ENUM_ST_TGT_TX:   w_sda_val = reg_shift[7];
      default:          w_sda_val = 1'b1;
    endcase
  end

  // Hold of SCL: while a decision or a byte is missing, during the handover, and in High-speed mode
  // after the acknowledge while the last entry is not stored.
  assign w_hs_wait  = reg_hs & (reg_fsm_tgt_current_state == ENUM_ST_TGT_RX) & (reg_bit_cnt == '0) &
                      reg_ent_vld;
  // All causes of the hold, and the timing of the mode in use.
  assign w_hold_req = w_dec_wait | w_tx_wait | w_hs_wait | w_hnd_hold;
  assign w_hd_val   = reg_hs ? {6'd0, i_cfg_hs_dat_hd} : i_cfg_dat_hd;
  assign w_su_val   = reg_hs ? {6'd0, i_cfg_hs_dat_su} : i_cfg_dat_su;
  assign w_ext_to   = i_tick & reg_hold & reg_ext_hit;

  // Events in the order of i2c_t_irq_raw. The bits 2 and 3 are the threshold causes of the host.
  assign w_event[0]  = w_dec_adr & reg_ack & ~reg_sil_adr & ~w_end;
  assign w_event[1]  = reg_busy & ~reg_silent & (w_end | w_start);
  assign w_event[2]  = 1'b0;
  assign w_event[3]  = 1'b0;
  assign w_event[4]  = w_push & w_sw_ack;
  assign w_event[5]  = w_tx_wait & ~reg_tx_wait_dly;
  assign w_event[6]  = w_full & i_cfg_rx_full_nack;
  assign w_event[7]  = w_stop_set & w_stop & (w_stop_kind == ENUM_KIND_STOP_PEC);
  assign w_event[8]  = w_sda_lost;
  assign w_event[9]  = i_low_to & reg_busy;
  assign w_event[10] = w_ext_to;
  assign w_event[11] = w_take_end;
  assign w_event[12] = (reg_fsm_tgt_current_state == ENUM_ST_TGT_CACK) & w_ack_end &
                       (reg_src == ENUM_SRC_ALERT) & ~reg_tx_end;
  // Host notify: complete after the third data byte.
  assign w_event[13] = w_stop & reg_busy & (reg_src == ENUM_SRC_HOST) & ~reg_bad &
                       (reg_cnt == LPARA_HOST_NTF_LEN[8:0]);
  // Address resolution.
  assign w_event[14] = w_ev_arp_addr;
  assign w_event[15] = w_ev_arp_rst;

  // Current state register, reset to IDLE.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_fsm_tgt
    if (!i_rst_n_core)
      reg_fsm_tgt_current_state <= ENUM_ST_TGT_IDLE;
    else
      reg_fsm_tgt_current_state <= w_fsm_tgt_nxt_state;
  end

  // Bit counter: rising edges since the start of the byte or of the acknowledge.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_bit_cnt
    if (!i_rst_n_core)
      reg_bit_cnt <= '0;
    else if (i_ev_start || w_byte_end || w_ack_end || w_take_end)
      reg_bit_cnt <= '0;
    else if (i_ev_rise && (reg_bit_cnt != 4'd8))
      reg_bit_cnt <= reg_bit_cnt + 1'b1;
  end

  // Shift register: receives at the rising edge, sends at the falling edge, and takes the byte of
  // the detector bit by bit.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_shift
    if (!i_rst_n_core) begin
      reg_shift   <= '0;
      reg_ack_smp <= 1'b1;
    end else begin
      reg_ack_smp <= i_ev_rise ? i_sda_flt : reg_ack_smp;
      casez ({w_take_shift, w_tx_load, (w_st_tx & i_ev_fall & (reg_bit_cnt != '0)),
              (w_in_byte & ~w_st_tx & i_ev_rise)})
        4'b1???: reg_shift <= {reg_shift[6:0], w_take_bit};
        4'b01??: reg_shift <= w_tx_byte;
        4'b001?: reg_shift <= {reg_shift[6:0], 1'b1};
        4'b0001: reg_shift <= {reg_shift[6:0], i_sda_flt};
        default: reg_shift <= reg_shift;
      endcase
    end
  end

  // Terms of the decision, registered while the byte is stable: hardware or software answers, the
  // answer of the address resolution, and a wrong checksum at its position. The queue flags are
  // registered too, because a transfer follows the last one only after a whole byte.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_terms
    if (!i_rst_n_core) begin
      reg_rdec_dly     <= 1'b0;
      reg_rx_rdy       <= 1'b0;
      reg_tx_avail     <= 1'b0;
      reg_tx_que       <= 1'b0;
      reg_load_dly     <= 1'b0;
      reg_dec_set      <= 1'b0;
      reg_dec_act      <= 1'b0;
      reg_sil_adr      <= 1'b0;
      reg_sw_adr       <= 1'b0;
      reg_sw_byte      <= 1'b0;
      reg_hw_adr       <= 1'b0;
      reg_hw_byte      <= 1'b0;
    end else begin
      reg_rx_rdy       <= i_t_rx_ready;
      reg_tx_avail     <= w_tx_avail;
      reg_tx_que       <= w_tx_que & w_t_tx_vld;
      reg_load_dly     <= (reg_fsm_tgt_current_state == ENUM_ST_TGT_LOAD);
      reg_dec_set      <= w_dec_set;
      reg_dec_act      <= w_dec_act;
      reg_rdec_dly     <= (reg_fsm_tgt_current_state == ENUM_ST_TGT_RDEC);
      reg_sil_adr      <= (PARA_ARP_HW != '0) & (w_hit_src == ENUM_SRC_ARP);
      reg_sw_adr       <= i_cfg_ack_addr | (i_cfg_arp_ack & (w_hit_src == ENUM_SRC_ARP));
      reg_sw_byte      <= i_cfg_ack_byte | (i_cfg_arp_ack & (reg_src == ENUM_SRC_ARP));
      reg_hw_adr       <= (PARA_ARP_HW == '0) | (w_hit_src != ENUM_SRC_ARP) | w_arp_ack_adr;
      reg_hw_byte      <= reg_silent ? w_arp_ack_byte :
                                       ~(i_cfg_t_pec & (reg_cnt == i_cfg_pec_pos) & ~w_crc_zero);
    end
  end

  // Match vector (DP-003), and the match result in the cycle after it.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_match
    if (!i_rst_n_core) begin
      reg_hit      <= '0;
      reg_hit_ten  <= '0;
      reg_hit_spc  <= '0;
      reg_hit_code <= 1'b0;
      reg_adr_hit  <= 1'b0;
      reg_ten_hit  <= 1'b0;
      reg_hit_src  <= ENUM_SRC_ENTRY0;
    end else begin
      reg_adr_hit  <= w_hit_any;
      reg_ten_hit  <= (|reg_hit_ten) & ~w_hit_any;
      reg_hit_src  <= w_hit_src;
      reg_hit      <= w_hit;
      reg_hit_ten  <= w_hit_ten;
      reg_hit_spc  <= w_hit_spc;
      reg_hit_code <= (reg_shift[7:3] == 5'b00001) & ~reg_ten_more;
    end
  end

  // 10-bit address: entries that match the first byte, entries that own the whole address, and
  // the flag for the second byte. The flag stays until the address is answered, because the
  // compare needs it while software decides. An address answered with NACK is not owned. A refused
  // read header keeps the owner of the complete address, so the controller can repeat it.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_ten
    if (!i_rst_n_core) begin
      reg_ten_more <= 1'b0;
      reg_ten_cand <= '0;
      reg_ten_own  <= '0;
    end else begin
      casez ({w_end, w_start, (w_st_adec & w_ten_hit), w_dec_adr, w_miss})
        5'b1????: begin
          reg_ten_more <= 1'b0;
          reg_ten_own  <= '0;
        end
        5'b01???: reg_ten_more <= 1'b0;
        5'b001??: begin
          reg_ten_more <= 1'b1;
          reg_ten_cand <= reg_hit_ten;
        end
        5'b0001?: begin
          reg_ten_more <= 1'b0;
          reg_ten_own  <= reg_hit & ({PARA_TGT_ADDR_NUM{reg_ack}} |
                                     (reg_ten_own & {PARA_TGT_ADDR_NUM{~reg_ten_more}}));
        end
        5'b00001: begin
          reg_ten_more <= 1'b0;
          reg_ten_own  <= '0;
        end
        default: reg_ten_more <= reg_ten_more;
      endcase
    end
  end

  // Frame flags: addressed, direction, source, and an error that spoils the message.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_frame
    if (!i_rst_n_core) begin
      reg_frame  <= 1'b0;
      reg_busy   <= 1'b0;
      reg_silent <= 1'b0;
      reg_rnw    <= 1'b0;
      reg_src    <= ENUM_SRC_ENTRY0;
    end else begin
      casez ({w_end, (w_start | w_take_end), (w_push & w_st_adec), (w_st_adec & w_adr_hit & w_silent),
              w_miss})
        5'b1????: begin
          reg_frame  <= 1'b0;
          reg_busy   <= 1'b0;
          reg_silent <= 1'b0;
        end
        5'b01???: reg_frame <= 1'b1;
        5'b001??: begin
          reg_busy   <= 1'b1;
          reg_silent <= 1'b0;
          reg_rnw    <= w_rnw;
          reg_src    <= w_src;
        end
        5'b0001?: begin
          reg_busy   <= 1'b1;
          reg_silent <= 1'b1;
          reg_rnw    <= w_rnw;
          reg_src    <= w_src;
        end
        5'b00001: begin
          reg_busy   <= 1'b0;
          reg_silent <= 1'b0;
        end
        default: reg_busy <= reg_busy;
      endcase
    end
  end

  // Message error flag: a lost byte or a collision. It is cleared with a START of a new message.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_bad
    if (!i_rst_n_core)
      reg_bad <= 1'b0;
    else if (w_end || (w_start && !reg_busy))
      reg_bad <= 1'b0;
    else if ((w_st_rdec && w_full && i_cfg_rx_full_nack) || w_sda_lost)
      reg_bad <= 1'b1;
  end

  // Decision flags: the entry is stored, and the answer for the acknowledge.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_dec
    if (!i_rst_n_core) begin
      reg_stored <= 1'b0;
      reg_ack    <= 1'b0;
    end else begin
      reg_stored <= (w_push | reg_stored) & w_dec_act;
      reg_ack    <= w_dec_set ? w_dec_val : reg_ack;
    end
  end

  // Data byte count since the last START; it stops at its largest value.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_cnt
    if (!i_rst_n_core)
      reg_cnt <= '0;
    else if (i_ev_start || w_take_end)
      reg_cnt <= '0;
    else if (w_byte_end && (reg_fsm_tgt_current_state != ENUM_ST_TGT_ADDR) && !(&reg_cnt))
      reg_cnt <= reg_cnt + 1'b1;
  end

  // Entry register in front of the receive queue. A STOP entry waits until the register is empty.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_entry
    if (!i_rst_n_core) begin
      reg_ent_vld  <= 1'b0;
      reg_ent_data <= '0;
    end else begin
      casez ({w_push, (reg_stop_pend & ~reg_ent_vld), (reg_ent_vld & i_t_rx_ready)})
        3'b1??: begin
          reg_ent_vld  <= 1'b1;
          reg_ent_data <= {(w_st_adec ? w_src : reg_src), w_ent_kind, reg_shift};
        end
        3'b01?: begin
          reg_ent_vld  <= 1'b1;
          reg_ent_data <= {reg_stop_src, reg_stop_kind, 8'h00};
        end
        3'b001:  reg_ent_vld <= 1'b0;
        default: reg_ent_vld <= reg_ent_vld;
      endcase
    end
  end

  // Pending STOP entry. After a repeated START to another device the kind is that of the time of
  // the START.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_stop
    if (!i_rst_n_core) begin
      reg_stop_pend <= 1'b0;
      reg_stop_kind <= ENUM_KIND_STOP;
      reg_stop_src  <= ENUM_SRC_ENTRY0;
      reg_sr_kind   <= ENUM_KIND_STOP;
    end else begin
      reg_sr_kind <= w_start ? w_stop_kind : reg_sr_kind;
      casez ({w_stop_set, (~reg_ent_vld & ~w_push)})
        2'b1?: begin
          reg_stop_pend <= 1'b1;
          reg_stop_kind <= w_end ? w_stop_kind : reg_sr_kind;
          reg_stop_src  <= reg_src;
        end
        2'b01:   reg_stop_pend <= 1'b0;
        default: reg_stop_pend <= reg_stop_pend;
      endcase
    end
  end

  // Checksum over the message: cleared with a START while the target is not addressed. The result
  // is taken at the end of each received byte.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_crc
    if (!i_rst_n_core) begin
      reg_crc    <= '0;
      reg_crc_ok <= 1'b0;
    end else begin
      casez ({((w_start & ~reg_busy) | w_hnd_on), w_crc_en})
        2'b1?:   reg_crc <= '0;
        2'b01:   reg_crc <= f_crc_step(reg_crc, w_crc_in);
        default: reg_crc <= reg_crc;
      endcase
      casez ({(i_ev_start | w_end), w_st_rdec})
        2'b1?:   reg_crc_ok <= 1'b0;
        2'b01:   reg_crc_ok <= w_crc_zero;
        default: reg_crc_ok <= reg_crc_ok;
      endcase
    end
  end

  // Transmit flags: the checksum is due after the byte with the last mark; after it, after the
  // alert answer and after a byte with a parity error only 0xFF is sent.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_tx
    if (!i_rst_n_core) begin
      reg_send_crc    <= 1'b0;
      reg_tx_end      <= 1'b0;
      reg_tx_wait_dly <= 1'b0;
    end else begin
      reg_tx_wait_dly <= w_tx_wait;
      casez ({(w_end | w_start), (w_tx_load & o_t_tx_ready), (w_tx_load & reg_send_crc),
              (w_event[12])})
        4'b1???: begin
          reg_send_crc <= 1'b0;
          reg_tx_end   <= 1'b0;
        end
        4'b01??: begin
          reg_send_crc <= i_cfg_t_pec & i_t_tx_data[8] & ~w_t_tx_err;
          reg_tx_end   <= w_t_tx_err;
        end
        4'b001?: begin
          reg_send_crc <= 1'b0;
          reg_tx_end   <= 1'b1;
        end
        4'b0001: reg_tx_end <= 1'b1;
        default: reg_tx_end <= reg_tx_end;
      endcase
    end
  end

  // Hold time after the falling edge of SCL. The zero flag is registered one cycle early, so a
  // value T gives T cycles.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_hd
    if (!i_rst_n_core) begin
      reg_hd_cnt  <= '0;
      reg_hd_zero <= 1'b1;
    end else begin
      casez ({i_ev_fall, reg_hd_zero})
        2'b1?: begin
          reg_hd_cnt  <= w_hd_val;
          reg_hd_zero <= (w_hd_val < 12'd2);
        end
        2'b00: begin
          reg_hd_cnt  <= reg_hd_cnt - 1'b1;
          reg_hd_zero <= (reg_hd_cnt < 12'd3);
        end
        default: reg_hd_zero <= 1'b1;
      endcase
    end
  end

  // Setup time before the release of SCL. It starts when the wait and the hold time are over. The
  // hold of SCL covers the cycle in which the registered request is still late.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_su
    if (!i_rst_n_core) begin
      reg_su_cnt  <= '0;
      reg_su_zero <= 1'b1;
    end else begin
      casez ({(reg_hold_req | ~reg_hd_zero), reg_su_zero})
        2'b1?: begin
          reg_su_cnt  <= w_su_val;
          reg_su_zero <= 1'b0;
        end
        2'b00: begin
          reg_su_cnt  <= reg_su_cnt - 1'b1;
          reg_su_zero <= (reg_su_cnt < 12'd2);
        end
        default: reg_su_zero <= 1'b1;
      endcase
    end
  end

  // Line requests, reset to released lines. The end of a frame and a time-out release both.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_lines
    if (!i_rst_n_core) begin
      reg_hold     <= 1'b0;
      reg_hold_req <= 1'b0;
      reg_sda      <= 1'b1;
    end else begin
      reg_hold_req <= w_hold_req & ~w_end;
      casez ({w_end, (w_hold_req | reg_hold_req), reg_su_zero})
        3'b1??:  reg_hold <= 1'b0;
        3'b01?:  reg_hold <= 1'b1;
        3'b001:  reg_hold <= 1'b0;
        default: reg_hold <= reg_hold;
      endcase
      casez ({(w_end | w_start), (~i_scl_flt & reg_hd_zero & ~i_ev_fall)})
        2'b1?:   reg_sda <= 1'b1;
        2'b01:   reg_sda <= w_sda_val;
        default: reg_sda <= reg_sda;
      endcase
    end
  end

  // High-speed flag: set at the end of the acknowledge bit of a controller code, cleared by the
  // STOP. A target without the option skips the rest of the frame.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_hs
    if (!i_rst_n_core) begin
      reg_hs_pend <= 1'b0;
      reg_hs      <= 1'b0;
      reg_hs_skip <= 1'b0;
    end else begin
      casez ({w_end, (w_miss & reg_hit_code), (reg_hs_pend & i_ev_fall)})
        3'b1??: begin
          reg_hs_pend <= 1'b0;
          reg_hs      <= 1'b0;
          reg_hs_skip <= 1'b0;
        end
        3'b01?: begin
          reg_hs_pend <= (PARA_EN_HS != '0) & i_cfg_hs_tgt;
          reg_hs_skip <= (PARA_EN_HS == '0) | ~i_cfg_hs_tgt;
        end
        3'b001: begin
          reg_hs_pend <= 1'b0;
          reg_hs      <= 1'b1;
        end
        default: reg_hs <= reg_hs;
      endcase
    end
  end

  // Extend sum of the message in ticks. The compare is registered, because the sum changes only at
  // a tick.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_ext
    if (!i_rst_n_core) begin
      reg_ext_sum <= '0;
      reg_ext_cry <= 1'b0;
      reg_ext_hit <= 1'b0;
    end else begin
      reg_ext_cry <= (&reg_ext_sum[7:0]) & ~w_end & reg_frame;
      reg_ext_hit <= ((reg_ext_sum == i_cfg_ext_tgt) & (i_cfg_ext_tgt != '0)) | w_inj_ext;
      casez ({(w_end | ~reg_frame), (i_tick & reg_hold & ~(&reg_ext_sum))})
        2'b1?:   reg_ext_sum <= '0;
        2'b01:   reg_ext_sum <= {(reg_ext_sum[15:8] + {7'd0, reg_ext_cry}), (reg_ext_sum[7:0] + 1'b1)};
        default: reg_ext_sum <= reg_ext_sum;
      endcase
    end
  end

  // Events and done pulses, one cycle each. A go that is not needed is dropped.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_event
    if (!i_rst_n_core) begin
      reg_event      <= '0;
      reg_done_go    <= 1'b0;
      reg_done_alert <= 1'b0;
      reg_flush      <= 1'b0;
      reg_done_inj   <= 1'b0;
      reg_fsm_err    <= 1'b0;
    end else begin
      reg_event      <= w_event;
      reg_done_go    <= w_go;
      reg_done_alert <= w_event[12];
      reg_flush      <= w_sda_lost & (reg_src == ENUM_SRC_ARP) & ~reg_silent;
      reg_done_inj   <= i_inj_pec & w_tx_load & reg_send_crc & ~reg_silent & ~reg_tx_end;
      reg_fsm_err    <= (w_state_chk > ENUM_ST_TGT_IGN) | w_hnd_err | w_arp_err;
    end
  end

  // Handover with the wake-up detector.
  if (PARA_EN_WAKE != '0) begin : gen_wake
    hnd_state_type_def reg_fsm_hnd_current_state;
    hnd_state_type_def w_fsm_hnd_nxt_state;
    logic w_arm_req;
    logic [3:0] reg_step_cnt;
    logic reg_wake_arm;
    logic reg_core_idle;
    logic reg_done_arm;

    // Arm request, masked in the cycle of its done pulse and while a message runs.
    assign w_arm_req = i_act_arm & ~reg_done_arm & i_cfg_run & ~reg_busy;

    // Next state of the handover. A START that comes first wins over the quiet time.
    always_comb begin : p_com_hnd_nxt
      w_fsm_hnd_nxt_state = reg_fsm_hnd_current_state;
      case (reg_fsm_hnd_current_state)
        ENUM_ST_HND_OFF: begin
          if (w_arm_req && !i_bus_busy && !i_wake_hold)
            w_fsm_hnd_nxt_state = ENUM_ST_HND_ARM;
        end
        ENUM_ST_HND_ARM: begin
          casez ({(i_bus_busy | i_ev_start | ~w_arm_req), (reg_step_cnt == LPARA_QUIET_LAST[3:0])})
            2'b1?:   w_fsm_hnd_nxt_state = ENUM_ST_HND_OFF;
            2'b01:   w_fsm_hnd_nxt_state = ENUM_ST_HND_ON;
            default: w_fsm_hnd_nxt_state = ENUM_ST_HND_ARM;
          endcase
        end
        ENUM_ST_HND_ON: begin
          casez ({i_wake_hold, w_arm_req})
            2'b1?:   w_fsm_hnd_nxt_state = ENUM_ST_HND_TAKE;
            2'b00:   w_fsm_hnd_nxt_state = ENUM_ST_HND_OFF;
            default: w_fsm_hnd_nxt_state = ENUM_ST_HND_ON;
          endcase
        end
        ENUM_ST_HND_TAKE: begin
          if (w_take_end)
            w_fsm_hnd_nxt_state = ENUM_ST_HND_REL;
        end
        ENUM_ST_HND_REL: begin
          if (!i_wake_hold)
            w_fsm_hnd_nxt_state = ENUM_ST_HND_OFF;
        end
        default: w_fsm_hnd_nxt_state = ENUM_ST_HND_OFF;
      endcase
    end

    // Current state register of the handover, reset to OFF.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_fsm_hnd
      if (!i_rst_n_core)
        reg_fsm_hnd_current_state <= ENUM_ST_HND_OFF;
      else
        reg_fsm_hnd_current_state <= w_fsm_hnd_nxt_state;
    end

    // Step counter: the quiet time in ARM, and the bits of the detector byte in TAKE.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_step
      if (!i_rst_n_core)
        reg_step_cnt <= '0;
      else if ((reg_fsm_hnd_current_state == ENUM_ST_HND_ARM) ||
               (reg_fsm_hnd_current_state == ENUM_ST_HND_TAKE))
        reg_step_cnt <= reg_step_cnt + 1'b1;
      else
        reg_step_cnt <= '0;
    end

    // Handover outputs from flops. The request bit is cleared when the frame is handed over, when
    // a START came first and when the target is off or runs a message.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_hnd_out
      if (!i_rst_n_core) begin
        reg_wake_arm  <= 1'b0;
        reg_core_idle <= 1'b0;
        reg_done_arm  <= 1'b0;
      end else begin
        reg_wake_arm  <= (w_fsm_hnd_nxt_state == ENUM_ST_HND_ARM) |
                         (w_fsm_hnd_nxt_state == ENUM_ST_HND_ON) |
                         (w_fsm_hnd_nxt_state == ENUM_ST_HND_TAKE);
        reg_core_idle <= (w_fsm_hnd_nxt_state == ENUM_ST_HND_ON) & ~i_ctrl_active;
        reg_done_arm  <= i_act_arm & ~reg_done_arm &
                         (((reg_fsm_hnd_current_state == ENUM_ST_HND_OFF) & (reg_busy | ~i_cfg_run)) |
                          ((reg_fsm_hnd_current_state == ENUM_ST_HND_ARM) &
                           (w_fsm_hnd_nxt_state == ENUM_ST_HND_OFF)) | w_take_end);
      end
    end

    // Byte transfer: eight bits, two cycles for the address compare, then the engine starts in
    // ADEC.
    assign w_hnd_on     = (reg_fsm_hnd_current_state == ENUM_ST_HND_ON);
    assign w_hnd_hold   = (reg_fsm_hnd_current_state == ENUM_ST_HND_TAKE) |
                          (reg_fsm_hnd_current_state == ENUM_ST_HND_REL);
    // Bits of the byte, end of the transfer and illegal states.
    assign w_take_shift = (reg_fsm_hnd_current_state == ENUM_ST_HND_TAKE) & ~reg_step_cnt[3];
    assign w_take_bit   = i_wake_byte[~reg_step_cnt[2:0]];
    assign w_take_end   = (reg_fsm_hnd_current_state == ENUM_ST_HND_TAKE) & (reg_step_cnt == 4'd10);
    assign w_hnd_err    = ((reg_fsm_hnd_current_state | {3{w_inj_fsm[1]}}) > ENUM_ST_HND_REL);
    assign w_done_arm   = reg_done_arm;

    // Outputs of the handover.
    assign o_wake_arm      = reg_wake_arm;
    assign o_clk_core_idle = reg_core_idle;
    assign o_sts_wake      = {w_hnd_hold, w_hnd_on};
  end else begin : gen_no_wake
    logic w_unused_hnd;

    // The state injection of the handover has no use.
    assign w_unused_hnd    = w_inj_fsm[1];
    // Without the detector the engine always searches with the core clock; a request is dropped.
    assign w_hnd_on        = 1'b0;
    assign w_hnd_hold      = 1'b0;
    assign w_take_shift    = 1'b0;
    assign w_take_bit      = 1'b0;
    assign w_take_end      = 1'b0;
    assign w_hnd_err       = 1'b0;
    assign w_done_arm      = i_act_arm;
    assign o_wake_arm      = 1'b0;
    assign o_clk_core_idle = 1'b0;
    assign o_sts_wake      = 2'd0;
  end

  // SMBus address resolution by hardware.
  if (PARA_ARP_HW != '0) begin : gen_arp
    // States: IDLE waits for a write to 0x61, CODE decodes the command, CHK receives the rest with
    // the checksum, CMP compares the identifier, WRD waits for the read, SEND sends the answer.
    // Encodings 6 and 7 are unused and recover to ENUM_ST_ARP_IDLE.
    typedef enum logic [2:0] {
      ENUM_ST_ARP_IDLE = 3'd0,
      ENUM_ST_ARP_CODE = 3'd1,
      ENUM_ST_ARP_CHK  = 3'd2,
      ENUM_ST_ARP_CMP  = 3'd3,
      ENUM_ST_ARP_WRD  = 3'd4,
      ENUM_ST_ARP_SEND = 3'd5
    } arp_state_type_def;

    // Commands with a checksum at the end.
    typedef enum logic [1:0] {
      ENUM_ARP_PREP   = 2'd0,
      ENUM_ARP_RESET  = 2'd1,
      ENUM_ARP_ASSIGN = 2'd2
    } arp_cmd_type_def;

    arp_state_type_def reg_fsm_arp_current_state;
    arp_state_type_def w_fsm_arp_nxt_state;
    arp_cmd_type_def reg_cmd;
    arp_cmd_type_def w_cmd;
    logic w_arp_on;
    logic w_hit_wr;
    logic w_hit_rd;
    logic w_byte;
    logic w_code_own;
    logic w_code_chk;
    logic w_code_asg;
    logic w_code_get;
    logic [4:0] reg_idx;
    logic w_idx_step;
    logic w_cmp_eq;
    logic w_addr_ok;
    logic w_chk_last;
    logic [3:0] w_udid_sel;
    logic [7:0] w_udid_byte;
    logic [7:0] reg_udid_byte;
    logic [6:0] reg_new_addr;
    logic w_apply;
    logic w_keep;
    logic reg_load;
    logic reg_load_en;
    logic [6:0] reg_load_addr;
    logic reg_load_av;
    logic reg_load_ar;

    // Address hits and byte strobe. They last one cycle, because the decision takes one cycle.
    assign w_arp_on = i_cfg_arp_en & (i_cfg_run | reg_busy);
    assign w_hit_wr = w_st_adec & w_adr_hit & w_silent & ~reg_shift[0];
    assign w_hit_rd = w_st_adec & w_adr_hit & w_silent & reg_shift[0];
    assign w_byte   = w_st_rdec & reg_silent;

    // Command decode. A directed command carries the own address and needs a valid address.
    assign w_code_own = i_cfg_av & (reg_shift[7:1] == i_cfg_a_addr[0][6:0]);
    assign w_code_chk = (reg_shift == 8'h01) | (reg_shift == 8'h02) | (w_code_own & ~reg_shift[0]);
    assign w_code_asg = (reg_shift == 8'h04);
    assign w_code_get = ((reg_shift == 8'h03) & ~i_cfg_ar) | (w_code_own & reg_shift[0]);

    // Command number for the end of the message.
    always_comb begin : p_com_cmd
      w_cmd = ENUM_ARP_RESET;
      casez ({w_code_asg, (reg_shift == 8'h01)})
        2'b1?:   w_cmd = ENUM_ARP_ASSIGN;
        2'b01:   w_cmd = ENUM_ARP_PREP;
        default: w_cmd = ENUM_ARP_RESET;
      endcase
    end

    // Identifier byte of the index, most significant byte first. Index 0 is the byte count, index
    // 17 the own address, or 0xFF while no address is valid.
    assign w_udid_sel = 4'd0 - reg_idx[3:0];
    // Byte of the index.
    always_comb begin : p_com_udid
      w_udid_byte = i_cfg_udid[{w_udid_sel, 3'd0} +: 8];
      casez ({(reg_idx == '0), (reg_idx == LPARA_UDID_LEN[4:0]), i_cfg_av})
        3'b1??:  w_udid_byte = LPARA_UDID_LEN[7:0];
        3'b011:  w_udid_byte = {i_cfg_a_addr[0][6:0], 1'b1};
        3'b010:  w_udid_byte = 8'hFF;
        default: w_udid_byte = i_cfg_udid[{w_udid_sel, 3'd0} +: 8];
      endcase
    end

    // Compare and end of the message. A device with a fixed address accepts only its own address.
    assign w_cmp_eq   = (reg_shift == reg_udid_byte);
    assign w_addr_ok  = (i_cfg_addr_type != '0) | ~i_cfg_av |
                        (reg_shift[7:1] == i_cfg_a_addr[0][6:0]);
    // Last byte of the message, and its use when the checksum is right.
    assign w_chk_last = (reg_cmd != ENUM_ARP_ASSIGN) | reg_idx[0];
    assign w_apply    = (reg_fsm_arp_current_state == ENUM_ST_ARP_CHK) & w_byte & w_chk_last &
                        w_crc_zero & ~w_end & ~w_start;
    // An address that is stored without power survives a reset. The index counts bytes.
    assign w_keep     = ~i_cfg_addr_type[1];
    assign w_idx_step = (w_byte & (reg_fsm_arp_current_state != ENUM_ST_ARP_CODE)) |
                        (w_tx_load & reg_silent);

    // Acknowledge of each byte.
    always_comb begin : p_com_arp_ack
      w_arp_ack_byte = 1'b0;
      case (reg_fsm_arp_current_state)
        ENUM_ST_ARP_CODE: w_arp_ack_byte = w_code_chk | w_code_asg | w_code_get;
        ENUM_ST_ARP_CMP:  w_arp_ack_byte = w_cmp_eq;
        ENUM_ST_ARP_CHK:  w_arp_ack_byte = w_chk_last ? w_crc_zero : w_addr_ok;
        default:          w_arp_ack_byte = 1'b0;
      endcase
    end

    // A write is accepted at any time, a read only after a command that asks for one.
    assign w_arp_ack_adr = ~reg_shift[0] | (reg_fsm_arp_current_state == ENUM_ST_ARP_WRD);

    // Next state. The end of the frame and a START outside WRD end the command without a change.
    always_comb begin : p_com_arp_nxt
      w_fsm_arp_nxt_state = reg_fsm_arp_current_state;
      if (w_end || !w_arp_on || (w_start && (reg_fsm_arp_current_state != ENUM_ST_ARP_WRD))) begin
        w_fsm_arp_nxt_state = ENUM_ST_ARP_IDLE;
      end else begin
        case (reg_fsm_arp_current_state)
          ENUM_ST_ARP_IDLE: begin
            if (w_hit_wr)
              w_fsm_arp_nxt_state = ENUM_ST_ARP_CODE;
          end
          ENUM_ST_ARP_CODE: begin
            casez ({w_byte, w_code_chk, w_code_asg, w_code_get})
              4'b11??: w_fsm_arp_nxt_state = ENUM_ST_ARP_CHK;
              4'b101?: w_fsm_arp_nxt_state = ENUM_ST_ARP_CMP;
              4'b1001: w_fsm_arp_nxt_state = ENUM_ST_ARP_WRD;
              4'b1000: w_fsm_arp_nxt_state = ENUM_ST_ARP_IDLE;
              default: w_fsm_arp_nxt_state = ENUM_ST_ARP_CODE;
            endcase
          end
          ENUM_ST_ARP_CHK: begin
            if (w_byte && (w_chk_last || !w_addr_ok))
              w_fsm_arp_nxt_state = ENUM_ST_ARP_IDLE;
          end
          ENUM_ST_ARP_CMP: begin
            casez ({w_byte, w_cmp_eq, reg_idx[4]})
              3'b10?:  w_fsm_arp_nxt_state = ENUM_ST_ARP_IDLE;
              3'b111:  w_fsm_arp_nxt_state = ENUM_ST_ARP_CHK;
              default: w_fsm_arp_nxt_state = ENUM_ST_ARP_CMP;
            endcase
          end
          ENUM_ST_ARP_WRD: begin
            casez ({w_hit_rd, w_hit_wr, w_miss})
              3'b1??:  w_fsm_arp_nxt_state = ENUM_ST_ARP_SEND;
              3'b01?:  w_fsm_arp_nxt_state = ENUM_ST_ARP_CODE;
              3'b001:  w_fsm_arp_nxt_state = ENUM_ST_ARP_IDLE;
              default: w_fsm_arp_nxt_state = ENUM_ST_ARP_WRD;
            endcase
          end
          ENUM_ST_ARP_SEND: begin
            if (w_sda_lost)
              w_fsm_arp_nxt_state = ENUM_ST_ARP_IDLE;
          end
          default: w_fsm_arp_nxt_state = ENUM_ST_ARP_IDLE;
        endcase
      end
    end

    // Current state register of the address resolution, reset to IDLE.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_fsm_arp
      if (!i_rst_n_core)
        reg_fsm_arp_current_state <= ENUM_ST_ARP_IDLE;
      else
        reg_fsm_arp_current_state <= w_fsm_arp_nxt_state;
    end

    // Byte index, command and new address. The index is cleared at each change of the state and
    // stops after the checksum byte of an answer. The identifier byte is registered.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_arp_data
      if (!i_rst_n_core) begin
        reg_idx       <= '0;
        reg_cmd       <= ENUM_ARP_PREP;
        reg_new_addr  <= '0;
        reg_udid_byte <= '0;
      end else begin
        reg_udid_byte <= w_udid_byte;
        casez ({(w_fsm_arp_nxt_state != reg_fsm_arp_current_state),
                (w_idx_step & (reg_idx != (LPARA_UDID_LEN[4:0] + 5'd2)))})
          2'b1?:   reg_idx <= '0;
          2'b01:   reg_idx <= reg_idx + 1'b1;
          default: reg_idx <= reg_idx;
        endcase
        if (w_byte && (reg_fsm_arp_current_state == ENUM_ST_ARP_CODE))
          reg_cmd <= w_cmd;
        if (w_byte && (reg_fsm_arp_current_state == ENUM_ST_ARP_CHK) && !w_chk_last)
          reg_new_addr <= reg_shift[7:1];
      end
    end

    // Load of the flags and of address entry 0. The request stays until the register block has
    // taken it. A reset keeps an address that is stored without power and loads a default address.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_arp_load
      if (!i_rst_n_core) begin
        reg_load      <= 1'b0;
        reg_load_en   <= 1'b0;
        reg_load_addr <= '0;
        reg_load_av   <= 1'b0;
        reg_load_ar   <= 1'b0;
      end else begin
        casez ({w_apply, reg_cmd, i_cfg_dta_en, i_arp_load_ack})
          5'b110??: begin
            reg_load      <= 1'b1;
            reg_load_en   <= 1'b1;
            reg_load_addr <= reg_new_addr;
            reg_load_av   <= 1'b1;
            reg_load_ar   <= 1'b1;
          end
          5'b1011?: begin
            reg_load      <= 1'b1;
            reg_load_en   <= 1'b1;
            reg_load_addr <= i_cfg_dta_addr;
            reg_load_av   <= 1'b1;
            reg_load_ar   <= 1'b0;
          end
          5'b1010?: begin
            reg_load      <= 1'b1;
            reg_load_en   <= i_cfg_a_en[0] & w_keep;
            reg_load_addr <= i_cfg_a_addr[0][6:0];
            reg_load_av   <= i_cfg_av & w_keep;
            reg_load_ar   <= 1'b0;
          end
          5'b100??: begin
            reg_load      <= 1'b1;
            reg_load_en   <= i_cfg_a_en[0];
            reg_load_addr <= i_cfg_a_addr[0][6:0];
            reg_load_av   <= i_cfg_av;
            reg_load_ar   <= 1'b0;
          end
          5'b0???1: reg_load <= 1'b0;
          default:  reg_load <= reg_load;
        endcase
      end
    end

    // Byte of the answer: count, identifier and address, then the checksum, then 0xFF.
    always_comb begin : p_com_arp_byte
      w_arp_byte = reg_udid_byte;
      casez ({(reg_idx == (LPARA_UDID_LEN[4:0] + 5'd1)), (reg_idx == (LPARA_UDID_LEN[4:0] + 5'd2))})
        2'b1?:   w_arp_byte = reg_crc;
        2'b01:   w_arp_byte = 8'hFF;
        default: w_arp_byte = reg_udid_byte;
      endcase
    end

    // Events, error flag and load outputs.
    assign w_ev_arp_addr = w_apply & (reg_cmd == ENUM_ARP_ASSIGN);
    assign w_ev_arp_rst  = w_apply & (reg_cmd != ENUM_ARP_ASSIGN);
    assign w_arp_err     = ((reg_fsm_arp_current_state | {3{w_inj_fsm[2]}}) > ENUM_ST_ARP_SEND);
    assign o_arp_load    = reg_load;
    assign o_arp_en      = reg_load_en;
    assign o_arp_addr    = reg_load_addr;
    assign o_arp_av      = reg_load_av;
    assign o_arp_ar      = reg_load_ar;
  end else begin : gen_no_arp
    logic w_unused_arp;

    // The settings of the address resolution are used only by its state machine.
    assign w_unused_arp = ^{i_arp_load_ack, i_cfg_dta_en, i_cfg_dta_addr, i_cfg_addr_type, i_cfg_av,
                            i_cfg_ar, i_cfg_udid, w_inj_fsm[2]};
    // Software runs the address resolution: no hardware answer and no load.
    assign w_arp_ack_adr  = 1'b0;
    assign w_arp_ack_byte = 1'b0;
    assign w_arp_byte    = 8'hFF;
    assign w_ev_arp_addr = 1'b0;
    assign w_ev_arp_rst  = 1'b0;
    assign w_arp_err     = 1'b0;
    assign o_arp_load    = 1'b0;
    assign o_arp_en      = 1'b0;
    assign o_arp_addr    = 7'd0;
    assign o_arp_av      = 1'b0;
    assign o_arp_ar      = 1'b0;
  end

  // Queue outputs. A collision at the device default address empties the transmit queue.
  assign o_t_tx_ready = w_tx_load & reg_tx_que;
  assign o_t_tx_flush = reg_flush;
  assign o_t_rx_valid = reg_ent_vld;
  assign o_t_rx_data  = reg_ent_data;

  // Events and done pulses.
  assign o_tgt_event    = reg_event;
  assign o_fsm_err      = reg_fsm_err;
  assign o_done_go      = reg_done_go;
  assign o_done_arm     = w_done_arm;
  assign o_done_alert   = reg_done_alert;
  assign o_done_inj_pec = reg_done_inj;

  // Status. The target is active until the frame has ended, so the pads stay on.
  assign o_sts_state    = reg_fsm_tgt_current_state;
  assign o_sts_crc_ok   = reg_crc_ok;
  assign o_sts_busy     = reg_busy;
  assign o_sts_ack_hold = reg_stored;
  assign o_sts_tx_hold  = reg_tx_wait_dly;
  assign o_sts_cnt      = reg_cnt;
  assign o_tgt_active   = reg_busy | w_hnd_hold | ((reg_fsm_tgt_current_state != ENUM_ST_TGT_IDLE) &
                                                   (reg_fsm_tgt_current_state != ENUM_ST_TGT_IGN));

  // Line requests.
  assign o_tgt_scl   = ~reg_hold;
  assign o_tgt_sda   = reg_sda;
  assign o_tgt_hs    = reg_hs;
  assign o_alert_req = i_act_alert & ~reg_done_alert;

endmodule

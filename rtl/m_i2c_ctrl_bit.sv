/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : I2C 2.0 bit engine of the controller (spec M03): makes SCL and the SDA edges of a
 *                START, a bit, a STOP, a recovery pulse and the long low. It finds the loss of the
 *                arbitration, the extend time-out and a START that is not possible. In a safety
 *                build the watchdog can end the operation (MF-06).
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, section 10.1, FSM Bit engine.
 */
`timescale 1ns/1ps

module m_i2c_ctrl_bit #(
  // Parameter Description: High-speed mode present (second timing set).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_HS = 1,
  // Parameter Description: Ultra Fast-mode present (the lines are not sampled).
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_UFM = 1,
  // Parameter Description: safety build; 1 and 2 add the stop by the watchdog.
  // Parameter values: 0 (none), 1 (ASIL B) or 2 (ASIL D); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 0
) (
  // Core clock and reset
  input  wire         i_clk_core,
  input  wire         i_rst_n_core,

  // Bit requests of the command engine
  input  wire         i_bit_valid,
  input  wire  [2:0]  i_bit_op,
  input  wire         i_bit_data,
  input  wire         i_bit_hs,
  input  wire         i_bit_cancel,
  input  wire         i_bit_inj_arb,
  output logic        o_bit_ready,

  // Results. o_bit_err: bit 0 arbitration lost, 1 low time-out, 2 extend time-out, 3 no START
  output logic        o_bit_done,
  output logic        o_bit_rdata,
  output logic [3:0]  o_bit_err,
  output logic        o_fsm_err,

  // Line requests: 0 pulls a line low
  output logic        o_ctrl_scl,
  output logic        o_ctrl_sda,
  output logic        o_ctrl_cs_en,
  output logic        o_ctrl_hs,
  output logic        o_ctrl_rls,

  // Safety build: stop by the watchdog, and the engine holds SCL low and waits for a request
  input  wire         i_sfty_stop,
  output logic        o_scl_held,
  input  wire         i_inj_ext,
  input  wire         i_inj_fsm,

  // Filtered lines and bus state
  input  wire         i_scl_flt,
  input  wire         i_sda_flt,
  input  wire         i_bus_busy,
  input  wire         i_low_to,
  input  wire         i_tick,

  // Quasi-static settings
  input  wire  [1:0]  i_cfg_speed,
  input  wire  [13:0] i_cfg_high,
  input  wire  [13:0] i_cfg_low,
  input  wire  [13:0] i_cfg_sta_su,
  input  wire  [13:0] i_cfg_sta_hd,
  input  wire  [13:0] i_cfg_buf,
  input  wire  [13:0] i_cfg_sto_su,
  input  wire  [11:0] i_cfg_dat_su,
  input  wire  [11:0] i_cfg_dat_hd,
  input  wire  [11:0] i_cfg_hs_high,
  input  wire  [11:0] i_cfg_hs_low,
  input  wire  [5:0]  i_cfg_hs_dat_su,
  input  wire  [5:0]  i_cfg_hs_dat_hd,
  input  wire  [9:0]  i_cfg_hs_cond,
  input  wire  [15:0] i_cfg_ext_ctrl,
  input  wire  [15:0] i_cfg_low_max
);

  // Bit operations of the command engine. BIT sends a value and is checked for a loss, RECV
  // releases SDA for a bit of another device, PULSE and LOW belong to the bus recovery.
  typedef enum logic [2:0] {
    ENUM_OP_START = 3'd0,
    ENUM_OP_BIT   = 3'd1,
    ENUM_OP_STOP  = 3'd2,
    ENUM_OP_PULSE = 3'd3,
    ENUM_OP_LOW   = 3'd4,
    ENUM_OP_RECV  = 3'd5
  } bit_op_type_def;

  // Bus modes of i2c_config.speed. The value 3 acts as SM.
  typedef enum logic [1:0] {
    ENUM_SPEED_SM  = 2'd0,
    ENUM_SPEED_FMP = 2'd1,
    ENUM_SPEED_UFM = 2'd2
  } speed_type_def;

  // FSM states: FREE waits for a START on a free bus, STAH is the START hold time, LOWA the SDA
  // hold time, LOWB the rest of the low time, RISE waits for SCL high, HIGH is the high time, RSTA
  // and STOP are the setup times of a repeated START and of a STOP, BUF is the bus free time.
  // Encodings 9 to 15 are unused and recover to ENUM_ST_BIT_FREE.
  typedef enum logic [3:0] {
    ENUM_ST_BIT_FREE = 4'd0,
    ENUM_ST_BIT_STAH = 4'd1,
    ENUM_ST_BIT_LOWA = 4'd2,
    ENUM_ST_BIT_LOWB = 4'd3,
    ENUM_ST_BIT_RISE = 4'd4,
    ENUM_ST_BIT_HIGH = 4'd5,
    ENUM_ST_BIT_RSTA = 4'd6,
    ENUM_ST_BIT_STOP = 4'd7,
    ENUM_ST_BIT_BUF  = 4'd8
  } bit_state_type_def;

  // Times that the bit timer can load.
  typedef enum logic [2:0] {
    ENUM_TM_BUF    = 3'd0,
    ENUM_TM_HD     = 3'd1,
    ENUM_TM_REST   = 3'd2,
    ENUM_TM_HIGH   = 3'd3,
    ENUM_TM_STA_HD = 3'd4,
    ENUM_TM_STA_SU = 3'd5,
    ENUM_TM_STO_SU = 3'd6
  } tm_sel_type_def;

  // Internal signal declarations
  bit_state_type_def reg_fsm_bit_current_state;
  bit_state_type_def w_fsm_bit_nxt_state;

  speed_type_def w_speed;
  logic w_ufm;
  logic w_scl_seen;
  logic w_scl_fell;
  logic w_state_bad;
  logic [3:0] w_state_chk;
  logic w_state_idle;
  logic w_st_lowb;

  logic reg_op_vld;
  bit_op_type_def reg_op;
  logic reg_op_data;
  logic reg_op_one;
  logic reg_is_start;
  logic reg_is_stop;
  logic reg_is_rec;
  logic reg_is_low;
  logic reg_op_place;
  logic w_op_start;
  logic w_op_stop;
  logic w_op_rec;
  logic w_op_end;
  logic w_place;
  logic w_place_val;

  logic reg_hs;
  logic [13:0] w_tm_hd;
  logic [13:0] reg_tm_hd;
  logic [14:0] w_rest_val;
  logic w_rest_bad;
  logic [7:0] reg_fs_lsb;
  logic [7:0] reg_hs_lsb;
  logic [14:0] reg_fs_rest;
  logic [14:0] reg_hs_rest;
  logic [13:0] reg_tm_high;
  logic [13:0] reg_tm_sta_hd;
  logic [13:0] reg_tm_sta_su;
  logic [13:0] reg_tm_sto_su;
  logic [11:0] w_tm_su;
  logic [13:0] reg_low_rest;
  logic [13:0] reg_tmr_cnt;
  logic reg_tmr_zero;
  logic [13:0] w_tmr_val;
  logic w_tmr_load;
  logic w_tmr_short;
  tm_sel_type_def w_tmr_sel;
  logic reg_hd_short;
  logic reg_high_short;
  logic reg_sta_hd_short;
  logic reg_sta_su_short;
  logic reg_sto_su_short;
  logic reg_rest_short;
  logic reg_buf_short;
  logic reg_kill;
  logic reg_low_off;
  logic w_run_op_end;
  logic w_start_go;
  logic w_to_stah;
  logic w_to_buf;
  bit_state_type_def w_run_nxt_state;
  logic [11:0] reg_su_cnt;
  logic reg_su_zero;

  logic w_high_end;
  logic reg_smp;
  logic reg_scl_dly;
  logic w_arb_lost;
  logic w_low_err;
  logic w_low_done;
  logic w_wait_req;
  logic w_stuck;
  logic w_ext_run;
  logic w_ext_hit;
  logic w_ext_to;
  logic w_start_bad;
  logic w_kill;
  logic w_sfty_stop;
  logic w_inj_ext;
  logic [15:0] w_ext_lim;
  logic [15:0] reg_ext_sum;
  logic reg_ext_hit;
  logic reg_ext_cry;
  logic reg_stuck_to;
  logic w_ext_clr;
  logic [3:0] reg_bit_cnt;
  logic w_ninth_end;

  logic reg_bit_done;
  logic reg_bit_rdata;
  logic [3:0] reg_bit_err;
  logic reg_fsm_err;
  logic reg_scl;
  logic reg_sda;
  logic reg_cs_en;
  logic reg_rls;

  // Line view: Ultra Fast-mode ignores the lines, so SCL counts as seen at once.
  assign w_speed    = speed_type_def'(i_cfg_speed);
  assign w_ufm      = (PARA_EN_UFM != '0) & (w_speed == ENUM_SPEED_UFM);
  assign w_scl_seen = i_scl_flt | w_ufm;
  assign w_scl_fell = ~i_scl_flt & ~w_ufm;

  // State decodes: an unused encoding, and the two states without a frame.
  assign w_state_bad  = (reg_fsm_bit_current_state > ENUM_ST_BIT_BUF);
  // State that the reported check sees. The injection shows it an unused code; the engine itself is
  // not disturbed.
  assign w_state_chk  = reg_fsm_bit_current_state | {4{(PARA_ASIL_TARGET != '0) & i_inj_fsm}};
  assign w_state_idle = (reg_fsm_bit_current_state == ENUM_ST_BIT_FREE) |
                        (reg_fsm_bit_current_state == ENUM_ST_BIT_BUF);

  // Request decode. The recovery operations need no START. SDA gets the bit value, 0 for a STOP
  // and 1 for all other operations.
  assign w_op_start  = reg_op_vld & reg_is_start;
  assign w_op_stop   = reg_op_vld & reg_is_stop;
  assign w_op_rec    = reg_op_vld & reg_is_rec;
  assign w_place_val = (reg_op == ENUM_OP_BIT) ? reg_op_data : (reg_op != ENUM_OP_STOP);

  // SDA is placed at the end of the hold time, or later when the request comes late.
  assign w_place = reg_op_vld & ~reg_op_place &
                   (((reg_fsm_bit_current_state == ENUM_ST_BIT_LOWA) & reg_tmr_zero) |
                    (reg_fsm_bit_current_state == ENUM_ST_BIT_LOWB));

  // Times of the selected speed, zero-extended to the width of the timer. The times of the
  // bit timer are registered below; the speed changes only while SCL is low.
  assign w_tm_hd     = reg_hs ? {8'd0, i_cfg_hs_dat_hd} : {2'd0, i_cfg_dat_hd};
  assign w_tm_su     = reg_hs ? {6'd0, i_cfg_hs_dat_su} : i_cfg_dat_su;

  // Low time after the hold time. A low time that is not longer than the hold time leaves one
  // cycle.
  assign w_rest_val = reg_hs ? reg_hs_rest : reg_fs_rest;
  assign w_rest_bad = w_rest_val[14] | (w_rest_val[13:0] == '0);

  // End of the high time: by the timer, or early when another controller pulls SCL low.
  assign w_high_end = (reg_fsm_bit_current_state == ENUM_ST_BIT_HIGH) & (reg_tmr_zero | w_scl_fell);

  // Loss of the arbitration: a sent 1 is read as 0, a repeated START or a STOP is disturbed by
  // another controller, or the injected fault hits a sent 1.
  always_comb begin : p_com_arb
    w_arb_lost = 1'b0;
    case (reg_fsm_bit_current_state)
      ENUM_ST_BIT_HIGH: w_arb_lost = (reg_tmr_zero | w_scl_fell) & reg_op_one &
                                     (~reg_smp | i_bit_inj_arb);
      ENUM_ST_BIT_RSTA: w_arb_lost = w_scl_fell | (reg_tmr_zero & ~i_sda_flt & ~w_ufm);
      ENUM_ST_BIT_STOP: w_arb_lost = w_scl_fell;
      default:          w_arb_lost = 1'b0;
    endcase
  end

  // Low time-out: it ends the long low as wanted, and is an error in every other operation. When
  // the limit is off the long low ends at once.
  assign w_low_done = (i_low_to | reg_low_off) & reg_op_vld &
                      reg_is_low & w_st_lowb;
  // Every other low time-out is an error.
  assign w_low_err  = i_low_to & ~w_low_done & ~w_ufm;

  // Extend timer. It counts the ticks in which SCL is held low without a request, and also the
  // ticks in which a START is due but a line stays low without a change of SCL. The limits are
  // ext_ctrl and low_max.
  assign w_st_lowb   = (reg_fsm_bit_current_state == ENUM_ST_BIT_LOWB);
  assign w_wait_req  = w_st_lowb & reg_tmr_zero & ~reg_op_vld;
  assign w_stuck     = w_state_idle & w_op_start & ~w_ufm & ~(i_scl_flt & i_sda_flt) &
                       (i_scl_flt == reg_scl_dly);
  // The extend timer runs in both cases, each with its own limit.
  assign w_ext_run   = w_wait_req | w_stuck;
  assign w_ext_lim   = w_state_idle ? i_cfg_low_max : i_cfg_ext_ctrl;
  assign w_ext_hit   = i_tick & w_ext_run & reg_ext_hit;
  assign w_ext_to    = w_ext_hit & w_wait_req;
  assign w_start_bad = w_state_bad | (w_state_idle & w_op_start & (reg_stuck_to | i_bit_cancel));

  // The extend sum starts again with each byte and with a START.
  assign w_ext_clr = w_ninth_end | (w_state_idle & ~w_stuck) |
                     (reg_fsm_bit_current_state == ENUM_ST_BIT_STAH);

  // START on a free bus. The recovery operations have priority because they exclude a START.
  assign w_start_go = w_op_start & ~w_start_bad & (~i_bus_busy | w_ufm);

  // Stop by the watchdog. The command engine gets the same pulse, so no error is reported to it.
  assign w_sfty_stop = (PARA_ASIL_TARGET != '0) & i_sfty_stop;
  // Injection: the next hold of SCL by software reaches its limit at the next tick.
  assign w_inj_ext   = (PARA_ASIL_TARGET != '0) & i_inj_ext & ~w_state_idle;
  // Global control: these errors release both lines in the same clock.
  assign w_kill      = w_arb_lost | w_low_err | w_ext_to | w_sfty_stop;

  // Operation handshake: one operation at a time.
  assign w_ninth_end = w_high_end & (reg_bit_cnt == 4'd8);

  // Next state and end of the operation without a global error. The error is added after it, so it
  // passes only one more level.
  always_comb begin : p_com_fsm_run
    w_run_nxt_state = reg_fsm_bit_current_state;
    w_run_op_end    = 1'b0;
    case (reg_fsm_bit_current_state)
      ENUM_ST_BIT_FREE: begin
        casez ({w_op_rec, w_start_go})
          2'b1?:   w_run_nxt_state = ENUM_ST_BIT_LOWA;
          2'b01:   w_run_nxt_state = ENUM_ST_BIT_STAH;
          default: w_run_nxt_state = ENUM_ST_BIT_FREE;
        endcase
      end
      ENUM_ST_BIT_STAH: begin
        if (reg_tmr_zero || w_scl_fell) begin
          w_run_nxt_state = ENUM_ST_BIT_LOWA;
          w_run_op_end    = 1'b1;
        end
      end
      ENUM_ST_BIT_LOWA: begin
        if (reg_tmr_zero)
          w_run_nxt_state = ENUM_ST_BIT_LOWB;
      end
      ENUM_ST_BIT_LOWB: begin
        w_run_op_end    = w_low_done;
        if (reg_tmr_zero && reg_op_place && reg_su_zero && ~reg_is_low)
          w_run_nxt_state = ENUM_ST_BIT_RISE;
      end
      ENUM_ST_BIT_RISE: begin
        casez ({w_scl_seen, w_op_start, w_op_stop})
          3'b11?:  w_run_nxt_state = ENUM_ST_BIT_RSTA;
          3'b101:  w_run_nxt_state = ENUM_ST_BIT_STOP;
          3'b100:  w_run_nxt_state = ENUM_ST_BIT_HIGH;
          default: w_run_nxt_state = ENUM_ST_BIT_RISE;
        endcase
      end
      ENUM_ST_BIT_HIGH: begin
        if (w_high_end) begin
          w_run_nxt_state = ENUM_ST_BIT_LOWA;
          w_run_op_end    = 1'b1;
        end
      end
      ENUM_ST_BIT_RSTA: begin
        if (reg_tmr_zero)
          w_run_nxt_state = ENUM_ST_BIT_STAH;
      end
      ENUM_ST_BIT_STOP: begin
        if (reg_tmr_zero) begin
          w_run_nxt_state = ENUM_ST_BIT_BUF;
          w_run_op_end    = 1'b1;
        end
      end
      ENUM_ST_BIT_BUF: begin
        if (reg_tmr_zero || w_op_rec)
          w_run_nxt_state = ENUM_ST_BIT_FREE;
      end
      default: w_run_nxt_state = ENUM_ST_BIT_FREE;
    endcase
  end

  // Entries of STAH and BUF, used for the SDA output.
  assign w_to_stah = ((reg_fsm_bit_current_state == ENUM_ST_BIT_FREE) & w_start_go) |
                     ((reg_fsm_bit_current_state == ENUM_ST_BIT_RSTA) & reg_tmr_zero);
  // Entry of BUF after a STOP.
  assign w_to_buf  = (reg_fsm_bit_current_state == ENUM_ST_BIT_STOP) & reg_tmr_zero;

  // Next state and end of the operation with the global errors.
  assign w_fsm_bit_nxt_state = w_kill ? ENUM_ST_BIT_BUF : w_run_nxt_state;
  assign w_op_end            = w_run_op_end & ~w_kill;

  // Timer load selection: the time of the state that follows the current one. The value for RISE is
  // the high time, because in Ultra Fast-mode the high time starts with the release of SCL.
  always_comb begin : p_com_tmr_sel
    w_tmr_sel = ENUM_TM_BUF;
    case (reg_fsm_bit_current_state)
      ENUM_ST_BIT_FREE: w_tmr_sel = reg_is_rec ? ENUM_TM_HD : ENUM_TM_STA_HD;
      ENUM_ST_BIT_STAH: w_tmr_sel = ENUM_TM_HD;
      ENUM_ST_BIT_LOWA: w_tmr_sel = ENUM_TM_REST;
      ENUM_ST_BIT_LOWB: w_tmr_sel = ENUM_TM_HIGH;
      ENUM_ST_BIT_RISE: begin
        casez ({reg_is_start, reg_is_stop})
          2'b1?:   w_tmr_sel = ENUM_TM_STA_SU;
          2'b01:   w_tmr_sel = ENUM_TM_STO_SU;
          default: w_tmr_sel = ENUM_TM_HIGH;
        endcase
      end
      ENUM_ST_BIT_HIGH: w_tmr_sel = ENUM_TM_HD;
      ENUM_ST_BIT_RSTA: w_tmr_sel = ENUM_TM_STA_HD;
      default:          w_tmr_sel = ENUM_TM_BUF;
    endcase
  end

  // Selected time, and its flag for a time of one cycle, which was made before.
  always_comb begin : p_com_tmr_val
    w_tmr_val   = i_cfg_buf;
    w_tmr_short = reg_buf_short;
    case (w_tmr_sel)
      ENUM_TM_HD: begin
        w_tmr_val   = reg_tm_hd;
        w_tmr_short = reg_hd_short;
      end
      ENUM_TM_REST: begin
        w_tmr_val   = reg_low_rest;
        w_tmr_short = reg_rest_short;
      end
      ENUM_TM_HIGH: begin
        w_tmr_val   = reg_tm_high;
        w_tmr_short = reg_high_short;
      end
      ENUM_TM_STA_HD: begin
        w_tmr_val   = reg_tm_sta_hd;
        w_tmr_short = reg_sta_hd_short;
      end
      ENUM_TM_STA_SU: begin
        w_tmr_val   = reg_tm_sta_su;
        w_tmr_short = reg_sta_su_short;
      end
      ENUM_TM_STO_SU: begin
        w_tmr_val   = reg_tm_sto_su;
        w_tmr_short = reg_sto_su_short;
      end
      default: begin
        w_tmr_val   = i_cfg_buf;
        w_tmr_short = reg_buf_short;
      end
    endcase
  end

  // Timer load: while a state without a running time waits, the timer is loaded in each cycle;
  // the other states load it when they end. From RISE to HIGH there is no load in Ultra Fast-mode.
  // The bus free time starts again while a line is low, and one cycle after a global error.
  always_comb begin : p_com_tmr_load
    w_tmr_load = 1'b0;
    case (reg_fsm_bit_current_state)
      ENUM_ST_BIT_FREE: w_tmr_load = 1'b1;
      ENUM_ST_BIT_STAH: w_tmr_load = reg_tmr_zero | w_scl_fell;
      ENUM_ST_BIT_LOWB: w_tmr_load = reg_tmr_zero & reg_op_place & reg_su_zero &
                                     ~reg_is_low;
      ENUM_ST_BIT_RISE: w_tmr_load = w_scl_seen & (~w_ufm | reg_is_start | reg_is_stop);
      ENUM_ST_BIT_HIGH: w_tmr_load = reg_tmr_zero | w_scl_fell;
      ENUM_ST_BIT_BUF:  w_tmr_load = reg_kill | (~w_ufm & ~(i_scl_flt & i_sda_flt));
      default:          w_tmr_load = reg_tmr_zero;
    endcase
  end

  // Current state register, reset to FREE.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_fsm_bit
    if (!i_rst_n_core)
      reg_fsm_bit_current_state <= ENUM_ST_BIT_FREE;
    else
      reg_fsm_bit_current_state <= w_fsm_bit_nxt_state;
  end

  // Operation register: it takes a request and is empty again when the operation has ended.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_op
    if (!i_rst_n_core) begin
      reg_op_vld   <= 1'b0;
      reg_op       <= ENUM_OP_START;
      reg_op_data  <= 1'b0;
      reg_op_one   <= 1'b0;
      reg_is_start <= 1'b0;
      reg_is_stop  <= 1'b0;
      reg_is_rec   <= 1'b0;
      reg_is_low   <= 1'b0;
      reg_op_place <= 1'b0;
    end else begin
      reg_op_vld <= (reg_op_vld | (i_bit_valid & o_bit_ready)) &
                    ~(w_kill | w_start_bad | w_run_op_end);
      if (i_bit_valid && o_bit_ready) begin
        reg_op      <= bit_op_type_def'(i_bit_op);
        reg_op_data <= i_bit_data;
        reg_is_start <= (bit_op_type_def'(i_bit_op) == ENUM_OP_START);
        reg_is_stop  <= (bit_op_type_def'(i_bit_op) == ENUM_OP_STOP);
        reg_is_rec   <= (bit_op_type_def'(i_bit_op) == ENUM_OP_PULSE) |
                        (bit_op_type_def'(i_bit_op) == ENUM_OP_LOW);
        reg_is_low   <= (bit_op_type_def'(i_bit_op) == ENUM_OP_LOW);
        reg_op_one  <= (bit_op_type_def'(i_bit_op) == ENUM_OP_BIT) & i_bit_data & ~w_ufm;
      end
      reg_op_place <= (w_place | reg_op_place) & ~(w_kill | w_start_bad | w_run_op_end);
    end
  end

  // High-speed flag: it changes with an operation that is taken while SCL is low, and is cleared
  // when the bus was released.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_hs
    if (!i_rst_n_core)
      reg_hs <= 1'b0;
    else if (w_state_idle)
      reg_hs <= 1'b0;
    else if (i_bit_valid && o_bit_ready)
      reg_hs <= (PARA_EN_HS != '0) & i_bit_hs;
  end

  // Times of the bit timer. The settings are quasi-static, so the selected values and the low time
  // after the SDA hold time are registered.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_times
    if (!i_rst_n_core) begin
      reg_tm_hd     <= '0;
      reg_tm_high   <= '0;
      reg_tm_sta_hd <= '0;
      reg_tm_sta_su <= '0;
      reg_tm_sto_su <= '0;
      reg_low_rest  <= 14'd1;
    end else begin
      reg_tm_hd     <= w_tm_hd;
      reg_tm_high   <= reg_hs ? {2'd0, i_cfg_hs_high} : i_cfg_high;
      reg_tm_sta_hd <= reg_hs ? {4'd0, i_cfg_hs_cond} : i_cfg_sta_hd;
      reg_tm_sta_su <= reg_hs ? {4'd0, i_cfg_hs_cond} : i_cfg_sta_su;
      reg_tm_sto_su <= reg_hs ? {4'd0, i_cfg_hs_cond} : i_cfg_sto_su;
      reg_low_rest  <= w_rest_bad ? 14'd1 : w_rest_val[13:0];
    end
  end

  // Low time minus hold time of both speed groups, in two steps of seven bits. The settings do not
  // change while the role is on. The most significant bit of a result is its sign.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_rest
    if (!i_rst_n_core) begin
      reg_fs_lsb  <= '0;
      reg_hs_lsb  <= '0;
      reg_fs_rest <= '0;
      reg_hs_rest <= '0;
    end else begin
      reg_fs_lsb  <= {1'b0, i_cfg_low[6:0]} - {1'b0, i_cfg_dat_hd[6:0]};
      reg_hs_lsb  <= {1'b0, i_cfg_hs_low[6:0]} - {2'd0, i_cfg_hs_dat_hd};
      reg_fs_rest <= {({1'b0, i_cfg_low[13:7]} - {3'd0, i_cfg_dat_hd[11:7]} -
                       {7'd0, reg_fs_lsb[7]}), reg_fs_lsb[6:0]};
      reg_hs_rest <= {({3'd0, i_cfg_hs_low[11:7]} - {7'd0, reg_hs_lsb[7]}), reg_hs_lsb[6:0]};
    end
  end

  // Flags of the times that last one cycle.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_short
    if (!i_rst_n_core) begin
      reg_hd_short <= 1'b1;
      reg_high_short <= 1'b1;
      reg_sta_hd_short <= 1'b1;
      reg_sta_su_short <= 1'b1;
      reg_sto_su_short <= 1'b1;
      reg_rest_short <= 1'b1;
      reg_buf_short <= 1'b1;
    end else begin
      reg_hd_short <= (reg_tm_hd < 14'd2);
      reg_high_short <= (reg_tm_high < 14'd2);
      reg_sta_hd_short <= (reg_tm_sta_hd < 14'd2);
      reg_sta_su_short <= (reg_tm_sta_su < 14'd2);
      reg_sto_su_short <= (reg_tm_sto_su < 14'd2);
      reg_rest_short <= (reg_low_rest < 14'd2);
      reg_buf_short <= (i_cfg_buf < 14'd2);
    end
  end

  // Bit timer: a down counter. The zero flag is registered one cycle early, so a value T gives a
  // state of T cycles; 0 acts as 1. The flag stays until the next load.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_tmr
    if (!i_rst_n_core) begin
      reg_tmr_cnt  <= '0;
      reg_tmr_zero <= 1'b1;
      reg_kill     <= 1'b0;
      reg_low_off  <= 1'b0;
    end else begin
      reg_kill <= w_kill;
      reg_low_off <= (i_cfg_low_max == '0);
      reg_tmr_cnt <= w_tmr_load ? w_tmr_val : (reg_tmr_cnt - 1'b1);
      casez ({w_kill, w_tmr_load, reg_tmr_zero})
        3'b1??:  reg_tmr_zero <= 1'b0;
        3'b01?:  reg_tmr_zero <= w_tmr_short;
        3'b000:  reg_tmr_zero <= (reg_tmr_cnt < 14'd3);
        default: reg_tmr_zero <= 1'b1;
      endcase
    end
  end

  // SDA setup timer: it starts when SDA is placed, so a late request keeps its full setup time.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_su
    if (!i_rst_n_core) begin
      reg_su_cnt  <= '0;
      reg_su_zero <= 1'b1;
    end else begin
      casez ({w_place, reg_su_zero})
        2'b1?: begin
          reg_su_cnt  <= w_tm_su;
          reg_su_zero <= (w_tm_su < 12'd2);
        end
        2'b00: begin
          reg_su_cnt  <= reg_su_cnt - 1'b1;
          reg_su_zero <= (reg_su_cnt < 12'd3);
        end
        default: reg_su_zero <= 1'b1;
      endcase
    end
  end

  // SDA sample: the last level that was seen while SCL was high. The earlier level of SCL shows a
  // bus that is still in use.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_smp
    if (!i_rst_n_core) begin
      reg_smp     <= 1'b1;
      reg_scl_dly <= 1'b1;
    end else begin
      reg_smp     <= i_scl_flt ? i_sda_flt : reg_smp;
      reg_scl_dly <= i_scl_flt;
    end
  end

  // Extend sum in ticks. It starts again after the ninth bit, at a START and outside a frame. The
  // compare is registered, because the sum changes only at a tick.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_ext
    if (!i_rst_n_core) begin
      reg_ext_sum <= '0;
      reg_ext_cry <= 1'b0;
      reg_stuck_to <= 1'b0;
      reg_ext_hit <= 1'b0;
    end else begin
      reg_stuck_to <= w_ext_hit & w_stuck;
      reg_ext_cry <= (&reg_ext_sum[7:0]) & ~w_ext_clr;
      reg_ext_hit <= ((reg_ext_sum == w_ext_lim) & (w_ext_lim != '0)) | w_inj_ext;
      casez ({w_ext_clr,
              (i_tick & w_ext_run & ~reg_ext_hit)})
        2'b1?:   reg_ext_sum <= '0;
        2'b01:   reg_ext_sum <= {(reg_ext_sum[15:8] + {7'd0, reg_ext_cry}), (reg_ext_sum[7:0] + 1'b1)};
        default: reg_ext_sum <= reg_ext_sum;
      endcase
    end
  end

  // Bit number in the byte, 0 to 8. It finds the acknowledge bit for the current source and for
  // the extend sum.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_bit_cnt
    if (!i_rst_n_core)
      reg_bit_cnt <= '0;
    else if ((reg_fsm_bit_current_state == ENUM_ST_BIT_STAH) || w_ninth_end)
      reg_bit_cnt <= '0;
    else if (w_high_end)
      reg_bit_cnt <= reg_bit_cnt + 1'b1;
  end

  // Results: one-cycle pulses and the sampled bit.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_result
    if (!i_rst_n_core) begin
      reg_bit_done  <= 1'b0;
      reg_bit_rdata <= 1'b0;
      reg_bit_err   <= '0;
      reg_fsm_err   <= 1'b0;
      reg_rls       <= 1'b0;
    end else begin
      reg_bit_done   <= w_op_end;
      reg_bit_rdata  <= reg_smp;
      reg_bit_err[0] <= w_arb_lost & ~w_sfty_stop;
      reg_bit_err[1] <= w_low_err & (reg_op_vld | ~w_state_idle) & ~w_sfty_stop;
      reg_bit_err[2] <= w_ext_to & ~w_sfty_stop;
      reg_bit_err[3] <= w_start_bad & ~w_sfty_stop;
      reg_fsm_err    <= (w_state_chk > ENUM_ST_BIT_BUF);
      reg_rls        <= w_ext_to;
    end
  end

  // Line request flops, reset to released lines. SCL is decoded from the next state, so it changes
  // together with the state.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_lines
    if (!i_rst_n_core) begin
      reg_scl <= 1'b1;
      reg_sda <= 1'b1;
    end else begin
      reg_scl <= w_kill | ((w_run_nxt_state != ENUM_ST_BIT_LOWA) &
                           (w_run_nxt_state != ENUM_ST_BIT_LOWB));
      casez ({(w_kill | w_state_bad), w_place, w_to_stah, w_to_buf})
        4'b1???: reg_sda <= 1'b1;
        4'b01??: reg_sda <= w_place_val;
        4'b001?: reg_sda <= 1'b0;
        4'b0001: reg_sda <= 1'b1;
        default: reg_sda <= reg_sda;
      endcase
    end
  end

  // Current source of High-speed mode: on from the first high level after a repeated START or an
  // acknowledge to the end of the next acknowledge bit.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_cs
    if (!i_rst_n_core)
      reg_cs_en <= 1'b0;
    else if (!reg_hs || w_kill || w_ninth_end || (reg_fsm_bit_current_state == ENUM_ST_BIT_STAH))
      reg_cs_en <= 1'b0;
    else if (i_scl_flt && (reg_fsm_bit_current_state == ENUM_ST_BIT_HIGH))
      reg_cs_en <= 1'b1;
  end

  // Output mapping.
  assign o_bit_ready  = ~reg_op_vld & (reg_bit_err == '0);
  assign o_bit_done   = reg_bit_done;
  assign o_bit_rdata  = reg_bit_rdata;
  assign o_bit_err    = reg_bit_err;
  assign o_fsm_err    = reg_fsm_err;
  assign o_ctrl_scl   = reg_scl;
  assign o_ctrl_sda   = reg_sda;
  assign o_ctrl_cs_en = reg_cs_en;
  assign o_ctrl_hs    = reg_hs;
  assign o_ctrl_rls   = reg_rls;
  assign o_scl_held   = (PARA_ASIL_TARGET != '0) & w_wait_req;

endmodule

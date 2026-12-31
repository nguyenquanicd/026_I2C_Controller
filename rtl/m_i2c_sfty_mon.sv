/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : I2C 2.0 safety monitor (spec M10), built when PARA_ASIL_TARGET is not 0. It joins
 *                the events of all checkers to the alarm outputs and the safe state, locks and
 *                keeps the error injections, watches the pads, runs three watchdogs, and takes the
 *                result of the wake-up detectors into the core clock.
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, module file M10, sections 6.4 and
 *                11.2.17.
 */
`timescale 1ns/1ps

module m_i2c_sfty_mon #(
  // Parameter Description: safety level; 2 adds the compare of the two wake-up detectors.
  // Parameter values: 1 (ASIL B) or 2 (ASIL D); default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 1,
  // Parameter Description: controller role present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_CTRL = 1,
  // Parameter Description: target role present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_TGT = 1,
  // Parameter Description: Ultra Fast-mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_UFM = 1,
  // Parameter Description: wake-up detector present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_WAKE = 1,
  // Parameter Description: address resolution in hardware.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ARP_HW = 0,
  // Parameter Description: APB parity check present.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_APB_PAR_EN = 0,
  localparam logic [31:0] LPARA_KEY = 32'h5AFEC0DE,
  localparam logic [31:0] LPARA_ADR_KEY = 32'h0138,
  localparam logic [31:0] LPARA_INJ_NUM = 19,
  localparam logic [31:0] LPARA_WD_MAX = 32'd39,
  localparam logic [31:0] LPARA_TICK_MIN = 32'd10,
  localparam logic [31:0] LPARA_MS_LAST = 32'd999,
  localparam logic [31:0] LPARA_LINE_ADD = 32'd8
) (
  // Core clock and reset
  input  wire                      i_clk_core,
  input  wire                      i_rst_n_core,

  // Queue CRC events of the host, the command engine and the target engine, each with the number of
  // its queue from 0; i2c_sfty_sts.que_id is one higher
  input  wire  [2:0]               i_ev_que_crc,
  input  wire  [2:0][2:0]          i_ev_que_id,

  // Events of the other checkers. State events in the order bus stage, target, bit and command
  // engine
  input  wire                      i_ev_bus_edc,
  input  wire                      i_ev_shadow,
  input  wire                      i_ev_dcls_eng,
  input  wire                      i_ev_dcls_host,
  input  wire  [2:0]               i_dcls_grp,
  input  wire                      i_ev_apb_par,
  input  wire                      i_ev_reg_par,
  input  wire                      i_ev_que_par,
  input  wire  [3:0]               i_ev_fsm,

  // Alarm bits of i2c_sfty_raw, their set, and the fields of i2c_sfty_sts from bit 0 upwards
  input  wire  [11:0]              i_raw,
  output logic [11:0]              o_raw_set,
  output logic [14:0]              o_sts,

  // Lock of the injections
  input  wire                      i_reg_wr_en,
  input  wire  [15:0]              i_reg_wr_addr,
  input  wire  [31:0]              i_key,
  output logic                     o_key_clr,

  // Injections: the 13 bits of i2c_sfty_inj, and above them the 6 bits of i2c_inj
  input  wire  [LPARA_INJ_NUM-1:0] i_inj_req,
  input  wire  [1:0]               i_inj_wdt_sel,
  input  wire  [4:0]               i_inj_chk_sel,
  input  wire                      i_frame_busy,
  input  wire  [LPARA_INJ_NUM-1:0] i_inj_done,
  output logic [LPARA_INJ_NUM-1:0] o_inj,
  output logic [LPARA_INJ_NUM-1:0] o_inj_clr,
  output logic                     o_inj_open,

  // State injections in the order bus stage, address resolution, handover, target engine,
  // bit engine, command engine
  output logic [5:0]               o_inj_fsm,

  // Pad monitor: line requests of target and controller (0 pulls low), enables behind the last
  // cell, filtered lines and the settings of the pad stage
  input  wire  [1:0]               i_req_scl_n,
  input  wire  [1:0]               i_req_sda_n,
  input  wire                      i_pad_scl_oe,
  input  wire                      i_pad_sda_oe,
  input  wire                      i_scl_flt,
  input  wire                      i_sda_flt,
  input  wire                      i_ctrl_on,
  input  wire                      i_tgt_on,
  input  wire                      i_cfg_loop_en,
  input  wire  [1:0]               i_cfg_speed,
  input  wire  [5:0]               i_cfg_fs_flt,

  // Watchdogs: limits in ms, and what each one counts
  input  wire  [9:0]               i_cfg_tick,
  input  wire  [5:0]               i_cfg_wd_cmd,
  input  wire  [5:0]               i_cfg_wd_hold,
  input  wire  [5:0]               i_cfg_wd_que,
  input  wire                      i_cmd_active,
  input  wire  [1:0]               i_scl_held,
  input  wire  [1:0]               i_que_wait,
  output logic                     o_sfty_stop,

  // Wake-up detectors: holds behind their synchronizers, bytes, and the result for the target
  input  wire                      i_wake_arm,
  input  wire                      i_wake_hold,
  input  wire                      i_wake_hold_c,
  input  wire  [7:0]               i_wake_byte,
  input  wire  [7:0]               i_wake_byte_c,
  output logic                     o_wake_hold,
  output logic [7:0]               o_wake_byte,

  // Alarm outputs and safe state
  output logic                     o_safety_alarm_p,
  output logic                     o_safety_alarm_n,
  output logic                     o_safe_state
);

  // Places of the injections that this module uses itself.
  typedef enum logic [4:0] {
    ENUM_INJ_PAD  = 5'd4,
    ENUM_INJ_WDT  = 5'd5,
    ENUM_INJ_WAKE = 5'd8,
    ENUM_INJ_APB  = 5'd9,
    ENUM_INJ_FSM  = 5'd10
  } inj_idx_type_def;

  // Sources of a watchdog alarm, as in i2c_sfty_sts.wdt_src.
  typedef enum logic [2:0] {
    ENUM_WD_NONE = 3'd0,
    ENUM_WD_CMD  = 3'd1,
    ENUM_WD_HOLD = 3'd2,
    ENUM_WD_QUE  = 3'd3
  } wd_src_type_def;

  // Bus mode of i2c_config.speed that needs an own rule here.
  localparam logic [1:0] LPARA_SPEED_UFM = 2'd2;
  // State machines that exist, in the order of o_inj_fsm.
  localparam logic [5:0] LPARA_FSM_BUILT = {1'b1, ((PARA_EN_TGT != '0) & (PARA_ARP_HW != '0)),
                                            ((PARA_EN_TGT != '0) & (PARA_EN_WAKE != '0)),
                                            (PARA_EN_TGT != '0), {2{(PARA_EN_CTRL != '0)}}};

  // Internal signal declarations: alarm and causes
  logic reg_any_p;
  logic reg_any_n;
  logic reg_alarm_p;
  logic reg_alarm_n;
  logic reg_safe_any;
  logic reg_safe_state;
  logic w_ev_que;
  logic w_ev_dcls;
  logic [2:0] w_que_id;
  logic [2:0] reg_que_id;
  logic [2:0] reg_dcls_grp;
  wd_src_type_def reg_wdt_src;

  // Internal signal declarations: lock and injection
  logic reg_key_wr;
  logic reg_open;
  logic [LPARA_INJ_NUM-1:0] reg_armed;
  logic [LPARA_INJ_NUM-1:0] reg_inj_clr;
  logic [LPARA_INJ_NUM-1:0] w_inj_new;
  logic [LPARA_INJ_NUM-1:0] w_inj_own;
  logic [LPARA_INJ_NUM-1:0] w_inj_used;
  logic w_inj_ok;
  logic reg_inj_ref;

  // Internal signal declarations: pad monitor; index 0 is SCL, index 1 is SDA
  logic w_drive_on;
  logic w_ufm_on;
  logic reg_ufm_on;
  logic w_scl_off;
  logic [1:0] w_line_off;
  logic [1:0] w_req_low;
  logic [1:0] w_line_flt;
  logic [1:0] w_pad_oe;
  logic [1:0] reg_oe_exp;
  logic [1:0] w_oe_bad;
  logic [1:0] reg_oe_bad;
  logic [6:0] reg_line_lim;
  logic [1:0][6:0] reg_line_cnt;
  logic [1:0] reg_drv_dly;
  logic [1:0] w_line_drv;
  logic [1:0] w_line_hit;
  logic [1:0] reg_line_long;
  logic [1:0] reg_line_seen;
  logic [1:0] w_line_bad;
  logic [3:0] w_inj_pad;
  logic w_inj_pad_done;
  logic w_inj_fsm_done;
  logic w_inj_apb_none;
  logic reg_oe_err;
  logic reg_line_err;

  // Internal signal declarations: watchdogs in the order command, hold, queue
  logic [9:0] reg_us_load;
  logic [9:0] reg_us_cnt;
  logic reg_tick_us;
  logic [9:0] reg_ms_cnt;
  logic reg_tick_ms;
  logic [2:0] reg_wd_act;
  logic [2:0][5:0] w_wd_cfg;
  logic [2:0][5:0] reg_wd_lim;
  logic [2:0][5:0] reg_wd_cnt;
  logic [2:0] w_wd_inj;
  logic [3:0] reg_wd_inj_cnt;
  logic w_wd_inj_hit;
  logic [2:0] w_wd_hit;
  logic reg_wd_stop;
  wd_src_type_def reg_wd_src;
  logic w_inj_wdt_done;

  // Internal signal declarations: detector stage
  logic w_wake_err;
  logic w_inj_wake_done;

  // Alarm bits: every event sets its bit, and a set comes before a clear by software. The bits are
  // in the register block.
  assign w_ev_que  = |i_ev_que_crc;
  assign w_ev_dcls = i_ev_dcls_eng | i_ev_dcls_host;
  assign o_raw_set = {(|i_ev_fsm), i_ev_que_par, i_ev_reg_par, i_ev_apb_par, w_wake_err,
                      i_ev_dcls_host, i_ev_shadow, reg_wd_stop, (reg_oe_err | reg_line_err), i_ev_dcls_eng,
                      i_ev_bus_edc, w_ev_que};

  // Queue of the event. When two queues report in one cycle the first in this order counts.
  always_comb begin : p_com_que_id
    w_que_id = i_ev_que_id[2];
    casez (i_ev_que_crc)
      3'b??1:  w_que_id = i_ev_que_id[0];
      3'b?10:  w_que_id = i_ev_que_id[1];
      default: w_que_id = i_ev_que_id[2];
    endcase
  end

  // Two alarm outputs from separate logic and separate flops, and the safe state.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_alarm
    if (!i_rst_n_core) begin
      reg_any_p      <= 1'b0;
      reg_any_n      <= 1'b1;
      reg_alarm_p    <= 1'b0;
      reg_alarm_n    <= 1'b1;
      reg_safe_any   <= 1'b0;
      reg_safe_state <= 1'b0;
    end else begin
      reg_any_p      <= |i_raw;
      reg_any_n      <= &(~i_raw);
      reg_alarm_p    <= reg_any_p;
      reg_alarm_n    <= reg_any_n;
      reg_safe_any   <= i_raw[2] | i_raw[3] | i_raw[4] | i_raw[6];
      reg_safe_state <= reg_safe_any;
    end
  end

  // First cause of each kind. It stays until software clears the alarm bits it belongs to.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_cause
    if (!i_rst_n_core) begin
      reg_que_id   <= '0;
      reg_dcls_grp <= '0;
      reg_wdt_src  <= ENUM_WD_NONE;
    end else begin
      casez ({i_raw[0], w_ev_que, (reg_que_id == '0)})
        3'b?11:  reg_que_id <= w_que_id + 1'b1;
        3'b00?:  reg_que_id <= '0;
        default: reg_que_id <= reg_que_id;
      endcase
      casez ({(i_raw[2] | i_raw[6]), w_ev_dcls, (reg_dcls_grp == '0)})
        3'b?11:  reg_dcls_grp <= i_dcls_grp;
        3'b00?:  reg_dcls_grp <= '0;
        default: reg_dcls_grp <= reg_dcls_grp;
      endcase
      casez ({i_raw[4], reg_wd_stop, (reg_wdt_src == ENUM_WD_NONE)})
        3'b?11:  reg_wdt_src <= reg_wd_src;
        3'b00?:  reg_wdt_src <= ENUM_WD_NONE;
        default: reg_wdt_src <= reg_wdt_src;
      endcase
    end
  end

  // Injections that are new in this cycle. They are accepted only with the open lock and while no
  // frame runs. An accepted injection stays until it is used or until the lock closes.
  assign w_inj_new  = i_inj_req & ~reg_armed & ~reg_inj_clr;
  assign w_inj_ok   = reg_open & ~i_frame_busy;
  assign w_inj_used = reg_armed & (i_inj_done | w_inj_own);

  // State injection of the selected state machine. It is used when the check of this state machine
  // reports it. A selection without a state machine is dropped, like a selection of the APB parity
  // injection without a parity group.
  for (genvar gf = 0; gf < 6; gf++) begin : gen_inj_fsm
    assign o_inj_fsm[gf] = reg_armed[ENUM_INJ_FSM] & (i_inj_chk_sel == 5'(gf));
  end
  assign w_inj_fsm_done = (|(o_inj_fsm & ({i_ev_fsm[3], {3{i_ev_fsm[2]}}, i_ev_fsm[1:0]} |
                                          ~LPARA_FSM_BUILT))) | (i_inj_chk_sel > 5'd5);
  assign w_inj_apb_none = (PARA_APB_PAR_EN == '0) | (i_inj_chk_sel > 5'd9);

  // Injections that are used in this module.
  always_comb begin : p_com_inj_own
    w_inj_own                = '0;
    w_inj_own[ENUM_INJ_PAD]  = w_inj_pad_done;
    w_inj_own[ENUM_INJ_WDT]  = w_inj_wdt_done;
    w_inj_own[ENUM_INJ_WAKE] = w_inj_wake_done;
    w_inj_own[ENUM_INJ_APB]  = w_inj_apb_none;
    w_inj_own[ENUM_INJ_FSM]  = w_inj_fsm_done;
  end

  // Lock and armed injections. The key is compared in the cycle after its write and cleared then.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_lock
    if (!i_rst_n_core) begin
      reg_key_wr  <= 1'b0;
      reg_open    <= 1'b0;
      reg_armed   <= '0;
      reg_inj_clr <= '0;
      reg_inj_ref <= 1'b0;
    end else begin
      reg_key_wr  <= i_reg_wr_en & (i_reg_wr_addr == LPARA_ADR_KEY[15:0]);
      reg_open    <= reg_key_wr ? (i_key == LPARA_KEY) : reg_open;
      reg_armed   <= ((reg_armed & ~w_inj_used) | (w_inj_new & {LPARA_INJ_NUM{w_inj_ok}})) &
                     {LPARA_INJ_NUM{reg_open}};
      reg_inj_clr <= w_inj_used | (w_inj_new & {LPARA_INJ_NUM{~w_inj_ok}}) |
                     (reg_armed & {LPARA_INJ_NUM{~reg_open}});
      reg_inj_ref <= (|w_inj_new) ? ~w_inj_ok : reg_inj_ref;
    end
  end

  // Drive of the pads that the requests ask for, one cycle later like the flops of the pad stage.
  // In Ultra Fast-mode the enables are always on.
  assign w_drive_on = (i_ctrl_on | i_tgt_on) & ~i_cfg_loop_en & ~reg_safe_state;
  assign w_ufm_on   = (PARA_EN_UFM != '0) & (i_cfg_speed == LPARA_SPEED_UFM) & i_ctrl_on;
  assign w_req_low  = {~(&i_req_sda_n), ~(&i_req_scl_n)};
  // Lines and enables in the order SDA, SCL. While a detector is armed or holds SCL, the enable of
  // SCL depends on the clock SCL and is not looked at (CDC-013).
  assign w_line_flt = {i_sda_flt, i_scl_flt};
  assign w_pad_oe   = {i_pad_sda_oe, i_pad_scl_oe};
  assign w_line_off = {1'b0, w_scl_off};
  // Selected pad injection: enable of SCL, enable of SDA, line SCL, line SDA. It is used when its
  // check has reported. Other selections, and a line check that Ultra Fast-mode has turned off, are
  // dropped.
  assign w_inj_pad      = {4{reg_armed[ENUM_INJ_PAD]}} &
                          {(i_inj_chk_sel == 5'd3), (i_inj_chk_sel == 5'd2),
                           (i_inj_chk_sel == 5'd1), (i_inj_chk_sel == 5'd0)};
  assign w_inj_pad_done = reg_oe_err | reg_line_err | (i_inj_chk_sel > 5'd3) |
                          (i_inj_chk_sel[1] & reg_ufm_on);
  // Enable that differs from the request. The injection inverts the selected enable.
  assign w_oe_bad   = (w_pad_oe ^ reg_oe_exp ^ w_inj_pad[1:0]) & ~w_line_off;

  // Compare of the enables. A difference counts when it lasts two cycles.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_pad_oe
    if (!i_rst_n_core) begin
      reg_oe_exp   <= '0;
      reg_ufm_on   <= 1'b0;
      reg_oe_bad   <= '0;
      reg_oe_err   <= 1'b0;
      reg_line_err <= 1'b0;
      reg_line_lim <= '0;
    end else begin
      reg_ufm_on   <= w_ufm_on;
      reg_oe_exp   <= {2{w_drive_on}} & (w_req_low | {2{w_ufm_on}});
      reg_oe_bad   <= w_oe_bad;
      reg_oe_err   <= |(w_oe_bad & reg_oe_bad);
      reg_line_err <= |w_line_bad;
      reg_line_lim <= {1'b0, i_cfg_fs_flt} + LPARA_LINE_ADD[6:0];
    end
  end

  // Check of each line: a line that this IP pulls low must be read low at least once. A drive
  // shorter than the filter is not judged. The result is taken when the drive has ended and the
  // synchronizer and the filter had time to show the last level.
  for (genvar gl = 0; gl < 2; gl++) begin : gen_line
    // Drive, end of the count, and a long drive that was never seen low. The injection claims a
    // drive that does not exist until it counts as long; the check then misses the low level.
    assign w_line_drv[gl] = (reg_oe_exp[gl] & ~reg_ufm_on) | (w_inj_pad[2+gl] & ~reg_line_long[gl]);
    assign w_line_hit[gl] = (reg_line_cnt[gl] == reg_line_lim) & (w_line_drv[gl] == reg_drv_dly[gl]);
    assign w_line_bad[gl] = ~w_line_drv[gl] & w_line_hit[gl] & reg_line_long[gl] &
                            ~reg_line_seen[gl] & w_line_flt[gl];

    // Length of the drive or of the pause, and the flags of the present drive.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_line
      if (!i_rst_n_core) begin
        reg_drv_dly[gl]   <= 1'b0;
        reg_line_cnt[gl]  <= '0;
        reg_line_long[gl] <= 1'b0;
        reg_line_seen[gl] <= 1'b0;
      end else begin
        reg_drv_dly[gl] <= w_line_drv[gl];
        casez ({((w_line_drv[gl] != reg_drv_dly[gl]) | w_line_off[gl]), w_line_hit[gl]})
          2'b1?:   reg_line_cnt[gl] <= '0;
          2'b00:   reg_line_cnt[gl] <= reg_line_cnt[gl] + 1'b1;
          default: reg_line_cnt[gl] <= reg_line_cnt[gl];
        endcase
        casez ({(w_line_off[gl] | reg_ufm_on), w_line_drv[gl], w_line_hit[gl]})
          3'b1??: begin
            reg_line_long[gl] <= 1'b0;
            reg_line_seen[gl] <= 1'b0;
          end
          3'b001: begin
            reg_line_long[gl] <= 1'b0;
            reg_line_seen[gl] <= 1'b0;
          end
          3'b01?: begin
            reg_line_long[gl] <= reg_line_long[gl] | w_line_hit[gl];
            reg_line_seen[gl] <= reg_line_seen[gl] | ~w_line_flt[gl];
          end
          default: reg_line_seen[gl] <= reg_line_seen[gl] | ~w_line_flt[gl];
        endcase
      end
    end
  end

  // Own time base of the watchdogs: 1 us and 1 ms. A setting below 10 cycles works as 10.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_tick
    if (!i_rst_n_core) begin
      reg_us_load <= LPARA_TICK_MIN[9:0] - 1'b1;
      reg_us_cnt  <= '0;
      reg_tick_us <= 1'b0;
      reg_ms_cnt  <= '0;
      reg_tick_ms <= 1'b0;
    end else begin
      reg_us_load <= ((i_cfg_tick < LPARA_TICK_MIN[9:0]) ? LPARA_TICK_MIN[9:0] : i_cfg_tick) - 1'b1;
      reg_us_cnt  <= (reg_us_cnt == '0) ? reg_us_load : (reg_us_cnt - 1'b1);
      reg_tick_us <= (reg_us_cnt == '0);
      reg_tick_ms <= reg_tick_us & (reg_ms_cnt == LPARA_MS_LAST[9:0]);
      casez ({reg_tick_us, (reg_ms_cnt == LPARA_MS_LAST[9:0])})
        2'b11:   reg_ms_cnt <= '0;
        2'b10:   reg_ms_cnt <= reg_ms_cnt + 1'b1;
        default: reg_ms_cnt <= reg_ms_cnt;
      endcase
    end
  end

  assign w_wd_cfg     = {i_cfg_wd_que, i_cfg_wd_hold, i_cfg_wd_cmd};
  // Injection: the selected watchdog ends after 16 clocks of activity.
  assign w_wd_inj     = {(i_inj_wdt_sel == 2'd3), (i_inj_wdt_sel == 2'd2), (i_inj_wdt_sel == 2'd1)} &
                        reg_wd_act & {3{reg_armed[ENUM_INJ_WDT]}};
  assign w_wd_inj_hit = (&reg_wd_inj_cnt) & (|w_wd_inj);

  for (genvar gw = 0; gw < 3; gw++) begin : gen_wd
    // The tick after the limit, so the time is at least the limit and less than 1 ms longer.
    assign w_wd_hit[gw] = reg_wd_act[gw] & ((reg_tick_ms & (reg_wd_cnt[gw] == reg_wd_lim[gw])) |
                                          (w_wd_inj[gw] & w_wd_inj_hit));

    // Limit in ms and the counter of one activity. 0 and values above 39 work as 39, so the
    // longest time is 40 ms (REQ-SAFE-012).
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_wd
      if (!i_rst_n_core) begin
        reg_wd_lim[gw] <= LPARA_WD_MAX[5:0];
        reg_wd_cnt[gw] <= '0;
      end else begin
        reg_wd_lim[gw] <= ((w_wd_cfg[gw] == '0) | (w_wd_cfg[gw] > LPARA_WD_MAX[5:0])) ?
                          LPARA_WD_MAX[5:0] : w_wd_cfg[gw];
        reg_wd_cnt[gw] <= (reg_wd_cnt[gw] + {5'd0, reg_tick_ms}) &
                          {6{(reg_wd_act[gw] & ~w_wd_hit[gw] & ~reg_wd_stop)}};
      end
    end
  end

  // Stop pulse, its source, and the short count of the injection.
  assign w_inj_wdt_done = reg_wd_stop;
  // What the watchdogs count: a command, a hold of SCL, and a wait for a queue. The source with the
  // lowest number counts when two limits are reached together.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_wd_stop
    if (!i_rst_n_core) begin
      reg_wd_act     <= '0;
      reg_wd_stop    <= 1'b0;
      reg_wd_src     <= ENUM_WD_NONE;
      reg_wd_inj_cnt <= '0;
    end else begin
      reg_wd_act     <= {(|i_que_wait), (|i_scl_held), i_cmd_active};
      reg_wd_stop    <= (|w_wd_hit) & ~reg_wd_stop;
      reg_wd_inj_cnt <= (|w_wd_inj) ? (reg_wd_inj_cnt + 1'b1) : '0;
      casez (w_wd_hit)
        3'b??1:  reg_wd_src <= ENUM_WD_CMD;
        3'b?10:  reg_wd_src <= ENUM_WD_HOLD;
        3'b100:  reg_wd_src <= ENUM_WD_QUE;
        default: reg_wd_src <= reg_wd_src;
      endcase
    end
  end

  // Detector stage: the hold and the byte in the core clock.
  if (PARA_EN_WAKE != '0) begin : gen_wake
    logic w_wake_hold;
    logic reg_wake_hold;
    logic [7:0] reg_wake_byte;
    logic [2:0] reg_arm_dly;

    // The byte is stable while its hold is 1, so it is taken with the synchronized hold. The
    // second detector gives the byte when only this one holds SCL.
    assign w_wake_hold = i_wake_hold | (i_wake_hold_c & (PARA_ASIL_TARGET > 1));
    // Hold, byte, and the time in which the SCL enable can still depend on the detector.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_wake
      if (!i_rst_n_core) begin
        reg_wake_hold <= 1'b0;
        reg_wake_byte <= '0;
        reg_arm_dly   <= '0;
      end else begin
        reg_wake_hold <= w_wake_hold;
        reg_arm_dly   <= {reg_arm_dly[1:0], i_wake_arm};
        if (w_wake_hold && !reg_wake_hold)
          reg_wake_byte <= i_wake_hold ? i_wake_byte : i_wake_byte_c;
      end
    end

    // Result for the target engine. The SCL checks are off from the arming until the hold has gone.
    assign o_wake_hold = reg_wake_hold;
    assign o_wake_byte = reg_wake_byte;
    assign w_scl_off   = i_wake_arm | (|reg_arm_dly) | w_wake_hold | reg_wake_hold;
  end else begin : gen_no_wake
    logic w_unused_wake;

    // Without the detector there is no hold.
    assign w_unused_wake = ^{i_wake_arm, i_wake_hold, i_wake_byte};
    assign o_wake_hold   = 1'b0;
    assign o_wake_byte   = '0;
    assign w_scl_off     = 1'b0;
  end

  // Compare of the two detectors (ASIL D), four cycles after the first hold was seen, so that both
  // synchronizers have settled.
  if ((PARA_EN_WAKE != '0) & (PARA_ASIL_TARGET > 1)) begin : gen_wake_cmp
    logic w_wake_hold;
    logic [2:0] reg_cmp_cnt;
    logic w_cmp_now;
    logic w_byte_bad;
    logic reg_wake_err;

    // Difference of the holds or, when both hold, of the bytes. The injection inverts one bit.
    assign w_wake_hold = i_wake_hold | i_wake_hold_c;
    assign w_cmp_now  = w_wake_hold & (reg_cmp_cnt == 3'd3);
    assign w_byte_bad = i_wake_hold & i_wake_hold_c &
                        (i_wake_byte != (i_wake_byte_c ^ {7'd0, reg_armed[ENUM_INJ_WAKE]}));

    // One compare for each hold.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_wake_cmp
      if (!i_rst_n_core) begin
        reg_cmp_cnt  <= '0;
        reg_wake_err <= 1'b0;
      end else begin
        reg_wake_err <= w_cmp_now & ((i_wake_hold != i_wake_hold_c) | w_byte_bad);
        casez ({w_wake_hold, reg_cmp_cnt[2]})
          2'b0?:   reg_cmp_cnt <= '0;
          2'b10:   reg_cmp_cnt <= reg_cmp_cnt + 1'b1;
          default: reg_cmp_cnt <= reg_cmp_cnt;
        endcase
      end
    end

    // Event and use of the injection.
    assign w_wake_err      = reg_wake_err;
    assign w_inj_wake_done = w_cmp_now;
  end else begin : gen_no_wake_cmp
    logic w_unused_cmp;

    // One detector alone has no compare; the injection is dropped.
    assign w_unused_cmp    = ^{i_wake_hold_c, i_wake_byte_c};
    assign w_wake_err      = 1'b0;
    assign w_inj_wake_done = reg_armed[ENUM_INJ_WAKE];
  end

  // Output mapping.
  assign o_safety_alarm_p = reg_alarm_p;
  assign o_safety_alarm_n = reg_alarm_n;
  assign o_safe_state     = reg_safe_state;
  assign o_sts            = {reg_dcls_grp, reg_que_id, reg_wdt_src, reg_alarm_n, reg_alarm_p,
                             reg_safe_state, reg_inj_ref, (|reg_armed), reg_open};
  // Lock, injections and stop.
  assign o_key_clr        = reg_key_wr;
  assign o_inj            = reg_armed;
  assign o_inj_clr        = reg_inj_clr;
  assign o_inj_open       = reg_open;
  assign o_sfty_stop      = reg_wd_stop;

endmodule

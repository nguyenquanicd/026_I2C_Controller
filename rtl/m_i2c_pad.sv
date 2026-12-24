/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-24
 * Description  : I2C 2.0 pad stage (spec M06): input synchronizers, digital spike filter, START and
 *                STOP detection, bus busy, 1 us tick, SCL low time-out, merge of the line requests
 *                of both roles and all pad control flops. Library cells are instantiated only
 *                behind the flops of the two output enables and in the detector clocks.
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, sections 6.5, 7.2 and 10.3.
 */
`timescale 1ns/1ps

module m_i2c_pad #(
  // Parameter Description: High-speed mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_HS = 1,
  // Parameter Description: Ultra Fast-mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_UFM = 1,
  // Parameter Description: wake-up detector present; 0 removes its clock cells.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_WAKE = 1,
  localparam logic [31:0] LPARA_TICK_LOAD = 32'd9
) (
  // Core clock and reset
  input  wire         i_clk_core,
  input  wire         i_rst_n_core,

  // Line requests of the controller: 0 pulls a line low
  input  wire         i_ctrl_scl,
  input  wire         i_ctrl_sda,
  input  wire         i_ctrl_cs_en,
  input  wire         i_ctrl_hs,
  input  wire         i_ctrl_rls,

  // Line requests of the target: 0 pulls a line low
  input  wire         i_tgt_scl,
  input  wire         i_tgt_sda,
  input  wire         i_tgt_hs,
  input  wire         i_alert_req,

  // Hold of the wake-up detector: 1 pulls SCL low
  input  wire         i_wake_scl_low,

  // Filtered lines, bus events and time events
  output logic        o_scl_flt,
  output logic        o_sda_flt,
  output logic        o_ev_start,
  output logic        o_ev_stop,
  output logic        o_ev_rise,
  output logic        o_ev_fall,
  output logic        o_bus_busy,
  output logic        o_low_to,
  output logic        o_tick,

  // Line status: SCL, SDA, alert line and bus busy
  output logic [3:0]  o_sts_pad,

  // Quasi-static settings and fault injection
  input  wire         i_cfg_ctrl_en,
  input  wire         i_cfg_tgt_en,
  input  wire  [1:0]  i_cfg_speed,
  input  wire         i_cfg_loop_en,
  input  wire         i_cfg_smb_free,
  input  wire         i_cfg_filt_an,
  input  wire  [5:0]  i_cfg_fs_flt,
  input  wire  [5:0]  i_cfg_hs_flt,
  input  wire  [13:0] i_cfg_buf,
  input  wire  [9:0]  i_cfg_tick,
  input  wire  [15:0] i_cfg_low_max,
  input  wire  [7:0]  i_cfg_idle,
  input  wire         i_inj_scl,

  // Pads
  input  wire         i_pad_scl,
  input  wire         i_pad_sda,
  input  wire         i_pad_alert_n,
  output logic        o_pad_scl,
  output logic        o_pad_scl_oe,
  output logic        o_pad_scl_cs_en,
  output logic        o_pad_sda,
  output logic        o_pad_sda_oe,
  output logic [1:0]  o_pad_drv_sel,
  output logic [1:0]  o_pad_flt_sel,
  output logic        o_pad_alert_oe,

  // Clocks of the wake-up detector
  output logic        o_clk_scl,
  output logic        o_clk_sda_n,

  // Scan
  input  wire         i_dft_scan_mode,
  input  wire         i_clk_dft_scan
);

  // Bus modes of i2c_config.speed. The value 3 acts as SM.
  typedef enum logic [1:0] {
    ENUM_SPEED_SM  = 2'd0,
    ENUM_SPEED_FMP = 2'd1,
    ENUM_SPEED_UFM = 2'd2
  } speed_type_def;

  // Internal signal declarations
  logic w_scl_sync;
  logic w_sda_sync;
  logic w_alert_n_sync;
  speed_type_def w_speed;
  logic w_role_on;
  logic reg_role_on;
  logic w_ufm_on;
  logic w_hs_on;
  logic w_drv_on;

  logic w_scl_in;
  logic w_sda_in;
  logic [5:0] w_flt_len;
  logic reg_flt_off;
  logic [5:0] reg_flt_load;
  logic [5:0] reg_scl_cnt;
  logic [5:0] reg_sda_cnt;
  logic reg_scl_flt;
  logic reg_sda_flt;
  logic w_scl_flt;
  logic w_sda_flt;

  logic reg_scl_dly;
  logic reg_sda_dly;
  logic reg_ev_start;
  logic reg_ev_stop;
  logic reg_ev_rise;
  logic reg_ev_fall;
  logic w_lines_high;
  logic w_bus_end;
  logic reg_ctrl_en_dly;
  logic reg_bus_busy;
  logic reg_free_wait;
  logic [13:0] reg_free_cnt;
  logic reg_free_zero;
  logic [7:0] reg_idle_cnt;
  logic w_idle_hit;

  logic [9:0] reg_tick_load;
  logic [9:0] reg_tick_cnt;
  logic reg_tick;
  logic w_scl_low;
  logic [15:0] reg_low_cnt;
  logic reg_low_cry;
  logic reg_low_hit;
  logic reg_low_done;
  logic reg_low_to;
  logic w_low_to_nxt;

  logic w_scl_req;
  logic w_sda_req;
  logic reg_loop_scl;
  logic reg_loop_sda;
  logic reg_pad_scl;
  logic reg_pad_scl_oe;
  logic reg_pad_sda;
  logic reg_pad_sda_oe;
  logic reg_pad_cs_en;
  logic [1:0] reg_pad_drv_sel;
  logic [1:0] reg_pad_flt_sel;
  logic [1:0] w_drv_sel;
  logic [1:0] w_flt_sel;
  logic reg_pad_alert_oe;
  logic w_scan_off;
  logic w_scl_oe_or;

  // Mode decode. The pads are driven only while a role is on and the loopback is off. In Ultra
  // Fast-mode only the controller drives the lines.
  assign w_speed   = speed_type_def'(i_cfg_speed);
  assign w_role_on = i_cfg_ctrl_en | i_cfg_tgt_en;
  assign w_drv_on  = w_role_on & ~i_cfg_loop_en;
  assign w_ufm_on  = (PARA_EN_UFM != '0) & (w_speed == ENUM_SPEED_UFM) & i_cfg_ctrl_en;
  assign w_hs_on   = (PARA_EN_HS != '0) & (i_ctrl_hs | i_tgt_hs);

  // Filter input: the synchronized pins, or the merged requests in loopback.
  assign w_scl_in  = i_cfg_loop_en ? reg_loop_scl : w_scl_sync;
  assign w_sda_in  = i_cfg_loop_en ? reg_loop_sda : w_sda_sync;
  assign w_flt_len = w_hs_on ? i_cfg_hs_flt : i_cfg_fs_flt;

  // A filter that is off passes the synchronized line without a flop, so it adds no cycle.
  assign w_scl_flt = reg_flt_off ? w_scl_in : reg_scl_flt;
  assign w_sda_flt = reg_flt_off ? w_sda_in : reg_sda_flt;

  // Bus monitor terms. The frame of the monitor ends with a STOP, with the low time-out, or when
  // this controller gives the bus up without a STOP.
  assign w_lines_high = w_scl_flt & w_sda_flt;
  assign w_bus_end    = reg_ev_stop | reg_low_to | i_ctrl_rls;
  assign w_idle_hit   = i_cfg_smb_free & reg_tick & (reg_idle_cnt == i_cfg_idle);

  // Low time-out: the tick after low_max complete ticks, so the error is always on the long side.
  // The injected fault makes the timer run as if SCL stayed low.
  assign w_scl_low    = (~w_scl_flt | i_inj_scl) & ~w_ufm_on;
  assign w_low_to_nxt = reg_tick & w_scl_low & reg_low_hit & ~reg_low_done;

  // Wired-AND of the requests of both roles.
  assign w_scl_req = i_ctrl_scl & i_tgt_scl;
  assign w_sda_req = i_ctrl_sda & i_tgt_sda;

  // Drive strength and filter selection of the pads: Ultra Fast-mode, High-speed, Fast-mode Plus
  // and all other modes, in this order.
  always_comb begin : p_com_pad_sel
    w_drv_sel = 2'd0;
    w_flt_sel = 2'd0;
    casez ({w_drv_on, w_ufm_on, w_hs_on, (w_speed == ENUM_SPEED_FMP)})
      4'b11??: begin
        w_drv_sel = 2'd3;
        w_flt_sel = 2'd2;
      end
      4'b101?: begin
        w_drv_sel = 2'd2;
        w_flt_sel = 2'd1;
      end
      4'b1001: begin
        w_drv_sel = 2'd1;
        w_flt_sel = 2'd0;
      end
      default: begin
        w_drv_sel = 2'd0;
        w_flt_sel = 2'd0;
      end
    endcase
  end

  // Filter setting: the selected length minus 1 as the load value and the off flag. The analog
  // filter of the pads or a length of 0 turns the digital filter off.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_flt_cfg
    if (!i_rst_n_core) begin
      reg_flt_off  <= 1'b0;
      reg_flt_load <= 6'd30;
    end else begin
      reg_flt_off  <= i_cfg_filt_an | (w_flt_len == '0);
      reg_flt_load <= w_flt_len - 1'b1;
    end
  end

  // Spike filter of SCL: the counter reloads while the input equals the filtered level. The new
  // level is taken when it was stable for the filter length.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_scl_flt
    if (!i_rst_n_core) begin
      reg_scl_cnt <= '1;
      reg_scl_flt <= 1'b1;
    end else begin
      casez ({reg_flt_off, (w_scl_in == reg_scl_flt), (reg_scl_cnt == '0)})
        3'b1??: begin
          reg_scl_cnt <= reg_flt_load;
          reg_scl_flt <= w_scl_in;
        end
        3'b001: begin
          reg_scl_cnt <= reg_flt_load;
          reg_scl_flt <= w_scl_in;
        end
        3'b000:  reg_scl_cnt <= reg_scl_cnt - 1'b1;
        default: reg_scl_cnt <= reg_flt_load;
      endcase
    end
  end

  // Spike filter of SDA, the same function as for SCL, so both lines have the same delay.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_sda_flt
    if (!i_rst_n_core) begin
      reg_sda_cnt <= '1;
      reg_sda_flt <= 1'b1;
    end else begin
      casez ({reg_flt_off, (w_sda_in == reg_sda_flt), (reg_sda_cnt == '0)})
        3'b1??: begin
          reg_sda_cnt <= reg_flt_load;
          reg_sda_flt <= w_sda_in;
        end
        3'b001: begin
          reg_sda_cnt <= reg_flt_load;
          reg_sda_flt <= w_sda_in;
        end
        3'b000:  reg_sda_cnt <= reg_sda_cnt - 1'b1;
        default: reg_sda_cnt <= reg_flt_load;
      endcase
    end
  end

  // Bus events: one registered pulse for each edge of SCL, and for an SDA edge while SCL is high.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_events
    if (!i_rst_n_core) begin
      reg_scl_dly  <= 1'b1;
      reg_sda_dly  <= 1'b1;
      reg_ev_start <= 1'b0;
      reg_ev_stop  <= 1'b0;
      reg_ev_rise  <= 1'b0;
      reg_ev_fall  <= 1'b0;
    end else begin
      reg_scl_dly  <= w_scl_flt;
      reg_sda_dly  <= w_sda_flt;
      reg_ev_start <= reg_scl_dly & w_scl_flt & reg_sda_dly & ~w_sda_flt;
      reg_ev_stop  <= reg_scl_dly & w_scl_flt & ~reg_sda_dly & w_sda_flt;
      reg_ev_rise  <= ~reg_scl_dly & w_scl_flt;
      reg_ev_fall  <= reg_scl_dly & ~w_scl_flt;
    end
  end

  // Bus free timer: it reloads while a line is low or both roles are off, and its zero flag shows
  // that both lines were high for the bus free time.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_free_tmr
    if (!i_rst_n_core) begin
      reg_free_cnt  <= '1;
      reg_free_zero <= 1'b0;
    end else begin
      casez ({(w_lines_high & ~w_bus_end & reg_role_on), reg_free_zero})
        2'b0?: begin
          reg_free_cnt  <= i_cfg_buf;
          reg_free_zero <= 1'b0;
        end
        2'b10: begin
          reg_free_cnt  <= reg_free_cnt - 1'b1;
          reg_free_zero <= (reg_free_cnt <= 14'd1);
        end
        default: reg_free_zero <= 1'b1;
      endcase
    end
  end

  // Bus idle time in ticks: it is reset while a line is low and stops at its limit.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_idle_cnt
    if (!i_rst_n_core)
      reg_idle_cnt <= '0;
    else if (!w_lines_high)
      reg_idle_cnt <= '0;
    else if (reg_tick && (reg_idle_cnt != i_cfg_idle))
      reg_idle_cnt <= reg_idle_cnt + 1'b1;
  end

  // Busy flag: set by a START and cleared at the end of the frame or after the idle time. A fall of
  // SCL also sets it, because the START may have come while the core clock was off.
  // Free wait flag: after reset, after the enable of the controller and after each frame the bus
  // stays closed for this controller until both lines were high for the bus free time.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_busy
    if (!i_rst_n_core) begin
      reg_ctrl_en_dly <= 1'b0;
      reg_role_on     <= 1'b0;
      reg_bus_busy    <= 1'b0;
      reg_free_wait   <= 1'b1;
    end else begin
      reg_ctrl_en_dly <= i_cfg_ctrl_en;
      reg_role_on     <= w_role_on;
      casez ({(reg_ev_start | reg_ev_fall), (w_bus_end | w_idle_hit)})
        2'b1?:   reg_bus_busy <= 1'b1;
        2'b01:   reg_bus_busy <= 1'b0;
        default: reg_bus_busy <= reg_bus_busy;
      endcase
      casez ({(w_bus_end | (i_cfg_ctrl_en & ~reg_ctrl_en_dly)), (reg_ev_start | reg_free_zero)})
        2'b1?:   reg_free_wait <= 1'b1;
        2'b01:   reg_free_wait <= 1'b0;
        default: reg_free_wait <= reg_free_wait;
      endcase
    end
  end

  // Microsecond tick: a prescaler that runs while a role is on. A setting below 10 acts as 10.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_tick
    if (!i_rst_n_core) begin
      reg_tick_load <= '1;
      reg_tick_cnt  <= '1;
      reg_tick      <= 1'b0;
    end else begin
      reg_tick_load <= (i_cfg_tick > LPARA_TICK_LOAD[9:0]) ? (i_cfg_tick - 1'b1) : LPARA_TICK_LOAD[9:0];
      reg_tick      <= reg_role_on & (reg_tick_cnt == '0);
      if (!reg_role_on || (reg_tick_cnt == '0))
        reg_tick_cnt <= reg_tick_load;
      else
        reg_tick_cnt <= reg_tick_cnt - 1'b1;
    end
  end

  // SCL low timer: it counts ticks while SCL is low. The compare with the limit is registered,
  // because the counter changes only at a tick. One low phase gives one time-out pulse.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_low_tmr
    if (!i_rst_n_core) begin
      reg_low_cnt  <= '0;
      reg_low_hit  <= 1'b0;
      reg_low_cry  <= 1'b0;
      reg_low_done <= 1'b0;
      reg_low_to   <= 1'b0;
    end else begin
      reg_low_cry <= (&reg_low_cnt[7:0]) & w_scl_low;
      reg_low_hit <= (reg_low_cnt == i_cfg_low_max) & (i_cfg_low_max != '0);
      reg_low_to  <= w_low_to_nxt;
      casez ({w_scl_low, w_low_to_nxt, (reg_tick & ~reg_low_hit)})
        3'b0??: begin
          reg_low_cnt  <= '0;
          reg_low_done <= 1'b0;
        end
        3'b11?:  reg_low_done <= 1'b1;
        3'b101:  reg_low_cnt  <= {(reg_low_cnt[15:8] + {7'd0, reg_low_cry}), (reg_low_cnt[7:0] + 1'b1)};
        default: reg_low_done <= reg_low_done;
      endcase
    end
  end

  // Merged requests for the loopback. They follow the requests in every mode.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_loop
    if (!i_rst_n_core) begin
      reg_loop_scl <= 1'b1;
      reg_loop_sda <= 1'b1;
    end else begin
      reg_loop_scl <= w_scl_req;
      reg_loop_sda <= w_sda_req;
    end
  end

  // Pad control flops, reset to released lines. Open drain: the value is 0 and the enable pulls
  // the line low. Push-pull: the enable is 1 and the value is the request.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_pad
    if (!i_rst_n_core) begin
      reg_pad_scl      <= 1'b0;
      reg_pad_scl_oe   <= 1'b0;
      reg_pad_sda      <= 1'b0;
      reg_pad_sda_oe   <= 1'b0;
      reg_pad_cs_en    <= 1'b0;
      reg_pad_drv_sel  <= 2'd0;
      reg_pad_flt_sel  <= 2'd0;
      reg_pad_alert_oe <= 1'b0;
    end else begin
      reg_pad_scl      <= w_drv_on & w_ufm_on & w_scl_req;
      reg_pad_scl_oe   <= w_drv_on & (w_ufm_on | ~w_scl_req);
      reg_pad_sda      <= w_drv_on & w_ufm_on & w_sda_req;
      reg_pad_sda_oe   <= w_drv_on & (w_ufm_on | ~w_sda_req);
      reg_pad_cs_en    <= w_drv_on & (PARA_EN_HS != '0) & i_ctrl_cs_en;
      reg_pad_drv_sel  <= w_drv_sel;
      reg_pad_flt_sel  <= w_flt_sel;
      reg_pad_alert_oe <= w_drv_on & i_alert_req;
    end
  end

  // Synchronizers of the asynchronous pins, reset to the idle level 1 (CDC-002).
  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (1)
  ) u_sync_scl (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (i_rst_n_core),
    .i_d         (i_pad_scl),
    .o_q         (w_scl_sync)
  );

  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (1)
  ) u_sync_sda (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (i_rst_n_core),
    .i_d         (i_pad_sda),
    .o_q         (w_sda_sync)
  );

  m_vlsit_afifo_cell_sync #(
    .PARA_AFIFO_CELL_RST_VAL (1)
  ) u_sync_alert (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (i_rst_n_core),
    .i_d         (i_pad_alert_n),
    .o_q         (w_alert_n_sync)
  );

  // Output enables: library cells keep the path from the flop, or from the hold of the wake-up
  // detector, free of glitches. Scan mode turns both enables off.
  assign w_scan_off = ~i_dft_scan_mode;

  VLSIT_CELL_OR2  u_dont_touch_scl_hold (.A (reg_pad_scl_oe), .B (i_wake_scl_low), .Z (w_scl_oe_or));
  VLSIT_CELL_AND2 u_dont_touch_scl_oe (.A (w_scl_oe_or), .B (w_scan_off), .Z (o_pad_scl_oe));
  VLSIT_CELL_AND2 u_dont_touch_sda_oe (.A (reg_pad_sda_oe), .B (w_scan_off), .Z (o_pad_sda_oe));

  // Clocks of the wake-up detector: the pins, or the scan clock in scan mode.
  if (PARA_EN_WAKE != '0) begin : gen_wake_clk
    logic w_clk_sda_inv;
    m_vlsit_clk_inv u_clk_inv_sda (.i_clk_in (i_pad_sda), .o_clk_n (w_clk_sda_inv));
    VLSIT_CELL_CKMUX2 u_dont_touch_clk_scl (
      .I0 (i_pad_scl), .I1 (i_clk_dft_scan), .S (i_dft_scan_mode), .Z (o_clk_scl)
    );
    VLSIT_CELL_CKMUX2 u_dont_touch_clk_sda (
      .I0 (w_clk_sda_inv), .I1 (i_clk_dft_scan), .S (i_dft_scan_mode), .Z (o_clk_sda_n)
    );
  end else begin : gen_no_wake_clk
    // Without the detector its clocks do not exist.
    assign o_clk_scl   = 1'b0;
    assign o_clk_sda_n = 1'b0;
  end

  // Output mapping.
  assign o_scl_flt       = w_scl_flt;
  assign o_sda_flt       = w_sda_flt;
  assign o_ev_start      = reg_ev_start;
  assign o_ev_stop       = reg_ev_stop;
  assign o_ev_rise       = reg_ev_rise;
  assign o_ev_fall       = reg_ev_fall;
  assign o_bus_busy      = reg_bus_busy | reg_free_wait;
  assign o_low_to        = reg_low_to;
  assign o_tick          = reg_tick;
  assign o_sts_pad       = {w_scl_flt, w_sda_flt, w_alert_n_sync, reg_bus_busy};
  assign o_pad_scl       = reg_pad_scl;
  assign o_pad_sda       = reg_pad_sda;
  assign o_pad_scl_cs_en = reg_pad_cs_en;
  assign o_pad_drv_sel   = reg_pad_drv_sel;
  assign o_pad_flt_sel   = reg_pad_flt_sel;
  assign o_pad_alert_oe  = reg_pad_alert_oe;

endmodule

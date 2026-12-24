/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-24
 * Description  : I2C 2.0 wake-up detector (spec M05): finds an own address with SCL and SDA as the
 *                only clocks, then holds SCL low and asks for the core clock. All flops are in
 *                reset while the detector is not armed. No latch is used (DEC-004).
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, section 10.1, FSM Wake-up detector.
 */
`timescale 1ns/1ps

module m_i2c_tgt_wake #(
  // Parameter Description: number of own address entries.
  // Parameter values: 1 to 4; default is 4.
  // Parameter unit: entry
  parameter logic [31:0] PARA_TGT_ADDR_NUM = 4,
  localparam logic [31:0] LPARA_LAST_BIT = 32'd7
) (
  // Pin clocks after the scan multiplexers
  input  wire                               i_clk_scl,
  input  wire                               i_clk_sda_n,

  // Resets and scan
  input  wire                               i_rst_n_core,
  input  wire                               i_rst_n_dft_scan,
  input  wire                               i_dft_scan_mode,

  // Pin levels
  input  wire                               i_scl_pin,
  input  wire                               i_sda_pin,

  // Handover with the target engine
  input  wire                               i_wake_arm,
  output logic                              o_wake_hold,
  output logic [7:0]                        o_wake_byte,

  // Hold of SCL and request for the core clock
  output logic                              o_wake_scl_low,
  output logic                              o_wake_req,

  // Own addresses, stable while the detector is armed (CDC-004)
  input  wire  [PARA_TGT_ADDR_NUM-1:0]      i_cfg_a_en,
  input  wire  [PARA_TGT_ADDR_NUM-1:0]      i_cfg_a_ten,
  input  wire  [PARA_TGT_ADDR_NUM-1:0][9:0] i_cfg_a_mask,
  input  wire  [PARA_TGT_ADDR_NUM-1:0][9:0] i_cfg_a_addr,
  input  wire                               i_cfg_gc_en,
  input  wire                               i_cfg_host_en,
  input  wire                               i_cfg_arp_en
);

  // FSM states: SRCH waits for a START, BITS counts the address bits, HOLD holds SCL low, MISS
  // ignores a frame for another device. All encodings are used.
  typedef enum logic [1:0] {
    ENUM_ST_WAKE_SRCH = 2'd0,
    ENUM_ST_WAKE_BITS = 2'd1,
    ENUM_ST_WAKE_HOLD = 2'd2,
    ENUM_ST_WAKE_MISS = 2'd3
  } wake_state_type_def;

  // Internal signal declarations
  wake_state_type_def reg_fsm_wake_current_state;
  wake_state_type_def w_fsm_wake_nxt_state;

  logic w_rst_n_wake;
  logic reg_start_tgl;
  logic reg_stop_tgl;
  logic reg_start_tgl_dly;
  logic reg_stop_tgl_dly;
  logic w_start_seen;
  logic w_stop_seen;

  logic [7:0] reg_shift;
  logic [2:0] reg_bit_cnt;
  logic w_bit8;

  logic [PARA_TGT_ADDR_NUM-1:0] w_hit;
  logic w_hit_spc;
  logic w_wake_match;
  logic w_hold_nxt;
  logic reg_hold;

  // Reset of the detector: on while it is not armed or in core reset; the scan reset in scan mode.
  assign w_rst_n_wake = i_dft_scan_mode ? i_rst_n_dft_scan : (i_rst_n_core & i_wake_arm);

  // Bus conditions since the last falling edge of SCL.
  assign w_start_seen = reg_start_tgl ^ reg_start_tgl_dly;
  assign w_stop_seen  = reg_stop_tgl ^ reg_stop_tgl_dly;
  assign w_bit8       = (reg_bit_cnt == LPARA_LAST_BIT[2:0]);

  // Address compare. A 10-bit entry matches with the first byte of a write; a read with this byte
  // is legal only after a write in the same frame.
  for (genvar gi = 0; gi < PARA_TGT_ADDR_NUM; gi++) begin : gen_hit
    logic w_hit7;
    logic w_hit10;
    // Compare of a 7-bit address and of the first byte of a 10-bit address.
    assign w_hit7    = ~|((reg_shift[7:1] ^ i_cfg_a_addr[gi][6:0]) & ~i_cfg_a_mask[gi][6:0]);
    assign w_hit10   = (reg_shift[7:3] == 5'b11110) & ~reg_shift[0] &
                       ~|((reg_shift[2:1] ^ i_cfg_a_addr[gi][9:8]) & ~i_cfg_a_mask[gi][9:8]);
    // Hit of the entry.
    assign w_hit[gi] = i_cfg_a_en[gi] & (i_cfg_a_ten[gi] ? w_hit10 : w_hit7);
  end

  // Special addresses: general call, SMBus host (both writes only) and device default address.
  assign w_hit_spc    = (i_cfg_gc_en & (reg_shift == 8'h00)) | (i_cfg_host_en & (reg_shift == 8'h10)) |
                        (i_cfg_arp_en & (reg_shift[7:1] == 7'h61));
  // Any own address.
  assign w_wake_match = (|w_hit) | w_hit_spc;

  // Next state. A START since the last falling edge has the highest priority.
  always_comb begin : p_com_fsm_nxt
    w_fsm_wake_nxt_state = reg_fsm_wake_current_state;
    case (reg_fsm_wake_current_state)
      ENUM_ST_WAKE_SRCH: begin
        if (w_start_seen)
          w_fsm_wake_nxt_state = ENUM_ST_WAKE_BITS;
      end
      ENUM_ST_WAKE_BITS: begin
        casez ({w_start_seen, w_stop_seen, w_bit8, w_wake_match})
          4'b1???: w_fsm_wake_nxt_state = ENUM_ST_WAKE_BITS;
          4'b01??: w_fsm_wake_nxt_state = ENUM_ST_WAKE_SRCH;
          4'b0011: w_fsm_wake_nxt_state = ENUM_ST_WAKE_HOLD;
          4'b0010: w_fsm_wake_nxt_state = ENUM_ST_WAKE_MISS;
          default: w_fsm_wake_nxt_state = ENUM_ST_WAKE_BITS;
        endcase
      end
      ENUM_ST_WAKE_HOLD: w_fsm_wake_nxt_state = ENUM_ST_WAKE_HOLD;
      ENUM_ST_WAKE_MISS: begin
        casez ({w_start_seen, w_stop_seen})
          2'b1?:   w_fsm_wake_nxt_state = ENUM_ST_WAKE_BITS;
          2'b01:   w_fsm_wake_nxt_state = ENUM_ST_WAKE_SRCH;
          default: w_fsm_wake_nxt_state = ENUM_ST_WAKE_MISS;
        endcase
      end
      default: w_fsm_wake_nxt_state = ENUM_ST_WAKE_SRCH;
    endcase
  end

  // Output decode: the hold has its own flop, so that SCL is driven without a glitch.
  always_comb begin : p_com_fsm_out
    w_hold_nxt = (w_fsm_wake_nxt_state == ENUM_ST_WAKE_HOLD);
  end

  // START: SDA falls while SCL is high. The flop toggles, so no pulse is needed.
  always_ff @(posedge i_clk_sda_n, negedge w_rst_n_wake) begin : p_ff_start
    if (!w_rst_n_wake)
      reg_start_tgl <= 1'b0;
    else if (i_scl_pin)
      reg_start_tgl <= ~reg_start_tgl;
  end

  // STOP: SDA rises while SCL is high.
  always_ff @(negedge i_clk_sda_n, negedge w_rst_n_wake) begin : p_ff_stop
    if (!w_rst_n_wake)
      reg_stop_tgl <= 1'b0;
    else if (i_scl_pin)
      reg_stop_tgl <= ~reg_stop_tgl;
  end

  // Shift register: one bit at each rising edge of SCL, most significant bit first.
  always_ff @(posedge i_clk_scl, negedge w_rst_n_wake) begin : p_ff_shift
    if (!w_rst_n_wake)
      reg_shift <= '0;
    else if (!reg_hold)
      reg_shift <= {reg_shift[6:0], i_sda_pin};
  end

  // Current state register on the falling edge of SCL, reset to SRCH.
  always_ff @(negedge i_clk_scl, negedge w_rst_n_wake) begin : p_ff_fsm_wake
    if (!w_rst_n_wake)
      reg_fsm_wake_current_state <= ENUM_ST_WAKE_SRCH;
    else
      reg_fsm_wake_current_state <= w_fsm_wake_nxt_state;
  end

  // Copies of the toggles, bit count and hold flop on the falling edge of SCL.
  always_ff @(negedge i_clk_scl, negedge w_rst_n_wake) begin : p_ff_scl_fall
    if (!w_rst_n_wake) begin
      reg_start_tgl_dly <= 1'b0;
      reg_stop_tgl_dly  <= 1'b0;
      reg_bit_cnt       <= '0;
      reg_hold          <= 1'b0;
    end else begin
      reg_start_tgl_dly <= reg_start_tgl;
      reg_stop_tgl_dly  <= reg_stop_tgl;
      reg_bit_cnt       <= w_start_seen ? 3'd0 : (reg_bit_cnt + 1'b1);
      reg_hold          <= w_hold_nxt;
    end
  end

  // Output mapping.
  assign o_wake_hold    = reg_hold;
  assign o_wake_byte    = reg_shift;
  assign o_wake_scl_low = reg_hold;
  assign o_wake_req     = reg_hold;

endmodule

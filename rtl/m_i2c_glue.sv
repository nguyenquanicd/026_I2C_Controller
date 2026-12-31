/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : I2C 2.0 glue logic (spec M07): APB parity check (REQ-SAFE-001) in the APB
 *                clock, and the status, state error and request functions between the blocks in
 *                the core clock.
 *                The two parts share no signal. The core part has no flop.
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, module file M07.
 */
`timescale 1ns/1ps

module m_i2c_glue #(
  // Parameter Description: APB parity check present.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_APB_PAR_EN = 0,
  // Parameter Description: safety build; 1 and 2 add the injection and the busy level.
  // Parameter values: 0 (none), 1 (ASIL B) or 2 (ASIL D); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 0,
  // Halt state of m_i2c_ctrl_cmd.
  localparam logic [31:0] LPARA_ST_HALT = 32'd10
) (
  // APB clock and its reset, released with the clock.
  input  wire         i_clk_apb,
  input  wire         i_rst_n_apb,

  // APB4 port of the IP.
  input  wire         i_apb_psel,
  input  wire         i_apb_penable,
  input  wire         i_apb_pwrite,
  input  wire  [15:0] i_apb_paddr,
  input  wire  [31:0] i_apb_pwdata,
  input  wire  [3:0]  i_apb_pstrb,
  input  wire  [2:0]  i_apb_pprot,

  // Odd parity of the APB inputs.
  input  wire  [1:0]  i_apb_paddrchk,
  input  wire         i_apb_pctrlchk,
  input  wire         i_apb_pselchk,
  input  wire         i_apb_penablechk,
  input  wire  [3:0]  i_apb_pwdatachk,
  input  wire         i_apb_pstrbchk,

  // APB response.
  output logic        o_apb_pready,
  output logic        o_apb_pslverr,
  output logic [31:0] o_apb_prdata,

  // Odd parity of the APB response.
  output logic        o_apb_preadychk,
  output logic        o_apb_pslverrchk,
  output logic [3:0]  o_apb_prdatachk,

  // APB port of the register block; the other signals go there directly.
  output logic        o_csr_psel,
  input  wire         i_csr_pready,
  input  wire         i_csr_pslverr,
  input  wire  [31:0] i_csr_prdata,

  // Parity error of the cycle before, from a flop.
  output logic        o_apb_err_pls,

  // Safety build: 1 inverts one compared parity bit of an access. The selection comes from the core
  // clock; it is stable while the injection is 1.
  input  wire         i_inj_apb_par,
  input  wire  [4:0]  i_inj_apb_sel,

  // Controller status for the registers (core clock).
  input  wire  [3:0]  i_cmd_state,
  input  wire         i_ctrl_active,
  input  wire         i_alert_n,
  output logic        o_sts_alert,
  output logic        o_sts_halted,
  output logic        o_sts_busy,

  // Safety build: a frame runs, so no injection is accepted (core clock).
  input  wire         i_bus_busy,
  output logic        o_frame_busy,

  // Illegal state of any engine (core clock).
  input  wire         i_cmd_fsm_err,
  input  wire         i_bit_fsm_err,
  input  wire         i_tgt_fsm_err,
  output logic        o_fsm_err,

  // Done pulses of the fault requests (core clock).
  input  wire         i_ctrl_inj_pec,
  input  wire         i_tgt_inj_pec,
  output logic        o_done_inj_pec,
  input  wire         i_inj_scl,
  input  wire         i_low_to,
  output logic        o_done_inj_scl,
  input  wire         i_ctrl_ext_to,
  input  wire         i_tgt_ext_to,
  output logic        o_done_inj_ext,

  // Clear of the fault requests in the registers: the request was used, or was refused by the lock
  // (core clock).
  input  wire  [5:0]  i_inj_done,
  input  wire  [5:0]  i_inj_refused,
  output logic [5:0]  o_inj_clr
);

  // Controller status: halted, busy while it works and is not halted, and alert line low.
  assign o_sts_halted   = (i_cmd_state == LPARA_ST_HALT[3:0]);
  assign o_sts_busy     = i_ctrl_active & ~o_sts_halted;
  assign o_sts_alert    = ~i_alert_n;
  // Safety build: the controller works or the bus is busy.
  assign o_frame_busy   = (PARA_ASIL_TARGET != '0) & (i_ctrl_active | i_bus_busy);
  // An engine has found an illegal state.
  assign o_fsm_err      = i_cmd_fsm_err | i_bit_fsm_err | i_tgt_fsm_err;
  // The checksum fault is used up by one of the engines, the SCL fault by the low time-out.
  assign o_done_inj_pec = i_ctrl_inj_pec | i_tgt_inj_pec;
  assign o_done_inj_scl = i_inj_scl & i_low_to;
  // The extension fault is used up by the time-out of either role.
  assign o_done_inj_ext = i_ctrl_ext_to | i_tgt_ext_to;
  assign o_inj_clr      = i_inj_done | i_inj_refused;

  // APB parity check (REQ-SAFE-001). An error in the setup phase hides the access from the
  // register block and gives an error response; an error in the access phase is only reported.
  if (PARA_APB_PAR_EN != '0) begin : gen_apb_par
    logic w_bad_sel;
    logic w_bad_addr;
    logic w_bad_wdata;
    logic w_inj_hit;
    logic [9:0] w_flip;
    logic [9:0] w_sel_dec;
    logic w_bad;
    logic w_setup_err;
    logic reg_apb_err;
    logic reg_err_pls;
    logic reg_inj_used;
    logic [9:0] reg_flip;

    // Injected fault: one received parity bit is inverted in the setup phase of one access. A fault
    // that arrives in an access phase waits for the next access, because only the setup phase can
    // refuse an access. Write data and strobes (selections 5 to 9) wait for a write.
    assign w_inj_hit   = (PARA_ASIL_TARGET != '0) & i_apb_psel & ~i_apb_penable &
                         ((|reg_flip[4:0]) | (i_apb_pwrite & (|reg_flip[9:5])));
    // Order: strobes, write data bytes 3 to 0, enable, select, control, address bytes 1 and 0. Only
    // the check of the select also runs without an access, so its flip needs the select.
    assign w_flip      = reg_flip & {10{(PARA_ASIL_TARGET != '0) & ~i_apb_penable}} &
                         {6'h3F, i_apb_psel, 3'h7};
    // Decode of the selection.
    for (genvar gf = 0; gf < 10; gf++) begin : gen_sel
      assign w_sel_dec[gf] = (i_inj_apb_sel == 5'(gf));
    end
    // Checks of the select, of address and control, and of the write data. A group is checked
    // while it is valid.
    assign w_bad_sel   = ((i_apb_pselchk ^ w_flip[3]) == i_apb_psel);
    assign w_bad_addr  = ((i_apb_paddrchk ^ w_flip[1:0]) !=
                          {~^i_apb_paddr[15:8], ~^i_apb_paddr[7:0]}) |
                         ((i_apb_pctrlchk ^ w_flip[2]) == ^{i_apb_pprot, i_apb_pwrite}) |
                         ((i_apb_penablechk ^ w_flip[4]) == i_apb_penable);
    // Write data and strobes.
    assign w_bad_wdata = ((i_apb_pwdatachk ^ w_flip[8:5]) !=
                          {~^i_apb_pwdata[31:24], ~^i_apb_pwdata[23:16],
                           ~^i_apb_pwdata[15:8], ~^i_apb_pwdata[7:0]}) |
                         ((i_apb_pstrbchk ^ w_flip[9]) == ^i_apb_pstrb);
    // Result of the cycle and of the setup phase.
    assign w_bad       = w_bad_sel | (i_apb_psel & (w_bad_addr | (i_apb_pwrite & w_bad_wdata)));
    assign w_setup_err = i_apb_psel & ~i_apb_penable & w_bad;

    // Refused access: set in the setup phase and cleared at the end of the access. The event flop
    // keeps the parity logic away from the synchronizer.
    always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_apb_err
      if (!i_rst_n_apb) begin
        reg_apb_err  <= 1'b0;
        reg_err_pls  <= 1'b0;
        reg_inj_used <= 1'b0;
        reg_flip     <= '0;
      end else begin
        reg_apb_err  <= w_setup_err;
        reg_err_pls  <= w_bad;
        reg_inj_used <= i_inj_apb_par & (reg_inj_used | w_inj_hit) & (PARA_ASIL_TARGET != '0);
        // The selection is decoded into flops, so it adds no logic in front of the parity check.
        reg_flip     <= w_sel_dec & {10{(PARA_ASIL_TARGET != '0) & i_inj_apb_par & ~reg_inj_used &
                                        ~w_inj_hit}};
      end
    end

    // Access to the register block, and the response with its parity.
    assign o_csr_psel       = i_apb_psel & ~w_setup_err & ~reg_apb_err;
    assign o_apb_err_pls    = reg_err_pls;
    assign o_apb_pready     = reg_apb_err | i_csr_pready;
    assign o_apb_pslverr    = reg_apb_err | i_csr_pslverr;
    assign o_apb_prdata     = i_csr_prdata & {32{~reg_apb_err}};
    assign o_apb_preadychk  = ~o_apb_pready;
    assign o_apb_pslverrchk = ~o_apb_pslverr;
    assign o_apb_prdatachk  = {~^o_apb_prdata[31:24], ~^o_apb_prdata[23:16],
                               ~^o_apb_prdata[15:8], ~^o_apb_prdata[7:0]};
  end else begin : gen_no_apb_par
    logic w_unused_chk;

    // Without the check the clock and the inputs are ignored and the parity outputs are 0.
    assign w_unused_chk     = ^{i_clk_apb, i_rst_n_apb, i_apb_penable, i_apb_pwrite, i_apb_paddr,
                                i_apb_pwdata, i_apb_pstrb, i_apb_pprot, i_apb_paddrchk,
                                i_apb_pctrlchk, i_apb_pselchk, i_apb_penablechk,
                                i_apb_pwdatachk, i_apb_pstrbchk, i_inj_apb_par, i_inj_apb_sel};
    // Direct connection of the register block.
    assign o_csr_psel       = i_apb_psel;
    assign o_apb_err_pls    = 1'b0;
    assign o_apb_pready     = i_csr_pready;
    assign o_apb_pslverr    = i_csr_pslverr;
    assign o_apb_prdata     = i_csr_prdata;
    assign o_apb_preadychk  = 1'b0;
    assign o_apb_pslverrchk = 1'b0;
    assign o_apb_prdatachk  = 4'd0;
  end

endmodule

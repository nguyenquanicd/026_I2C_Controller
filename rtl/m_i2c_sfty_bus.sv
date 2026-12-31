/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : I2C 2.0 safety bus stage (spec M08), built when PARA_ASIL_TARGET is not 0. It
 *                takes an APB access to the core clock, checks the CRC over address, control and
 *                data before the register block sees the access, and makes the CRC of the answer
 *                from a second read path. For ASIL D it also keeps an inverted copy of the
 *                protected registers and compares it in every cycle. The second word is stored at
 *                the same clock edge at which the register block stores its own, so a status bit
 *                that changes cannot give a wrong code. Each word that software writes to a queue
 *                is compared at the queue with the held access (DEC-032, DEC-033). The action
 *                bits and the raw interrupt bits are compared in every cycle with the value that
 *                follows from the held access and from the loads of hardware (DEC-034 to DEC-037).
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, module file M08 and section 10.1, FSM
 *                Safety bus access. The address, mask and reset tables come from the workbook.
 */
`timescale 1ns/1ps

module m_i2c_sfty_bus #(
  // Parameter Description: safety level; 2 adds the copy of the protected registers.
  // Parameter values: 1 (ASIL B) or 2 (ASIL D); default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_ASIL_TARGET = 1,
  // Parameter Description: number of own address entries.
  // Parameter values: 1 to 4; default is 4.
  // Parameter unit: entry
  parameter logic [31:0] PARA_TGT_ADDR_NUM = 4,
  localparam logic [31:0] LPARA_PROT_NUM = 31,
  localparam logic [31:0] LPARA_RD2_NUM = 57,
  localparam logic [31:0] LPARA_T_ADDR_IDX = 22,
  localparam logic [31:0] LPARA_ARP_IDX = 26,
  localparam logic [15:0] LPARA_ADR_VERSION = 16'h0000,
  // Queues that software writes: address and stored bits of i2c_t_tx, i2c_tx and i2c_cmd.
  localparam logic [31:0] LPARA_QUE_NUM = 3,
  localparam logic [LPARA_QUE_NUM-1:0][8:0] LPARA_QUE_ADDR = {9'h0C0, 9'h0B8, 9'h0B0},
  localparam logic [LPARA_QUE_NUM-1:0][31:0] LPARA_QUE_MASK = {
    32'h000001FF, 32'hFFFFFFFF, 32'hFFFFFFFF},
  // Action bits, last one first: alert_req of i2c_t_alert, arm of i2c_t_wake, ack_val and go of
  // i2c_t_ack, and the ten bits of i2c_ctrl_act. After reset only ack_val is 1.
  localparam logic [31:0] LPARA_ACT_NUM = 14,
  localparam logic [LPARA_ACT_NUM-1:0] LPARA_ACT_RST = 14'h0800,
  localparam logic [15:0] LPARA_ADR_CTRL_ACT = 16'h0018,
  localparam logic [15:0] LPARA_ADR_T_ACK = 16'h00CC,
  localparam logic [15:0] LPARA_ADR_T_WAKE = 16'h00D4,
  localparam logic [15:0] LPARA_ADR_T_ALERT = 16'h00D8,
  // Raw interrupt bits, last one first: 4 of i2c_s_irq_raw, 16 of i2c_t_irq_raw and 14 of
  // i2c_irq_raw. All of them are 0 after reset.
  localparam logic [31:0] LPARA_IRQ_NUM = 34,
  localparam logic [15:0] LPARA_ADR_IRQ_RAW = 16'h0040,
  localparam logic [15:0] LPARA_ADR_T_IRQ_RAW = 16'h0050,
  localparam logic [15:0] LPARA_ADR_S_IRQ_RAW = 16'h0060,
  // Address of each readable register, in address order, last one first.
  localparam logic [LPARA_RD2_NUM-1:0][8:0] LPARA_RD2_ADDR = {
    9'h140, 9'h13C, 9'h134, 9'h130, 9'h120, 9'h11C, 9'h118,
    9'h114, 9'h110, 9'h100, 9'h0EC, 9'h0E8, 9'h0E4, 9'h0E0,
    9'h0DC, 9'h0D8, 9'h0D4, 9'h0D0, 9'h0CC, 9'h0C8, 9'h0C4,
    9'h0BC, 9'h0B4, 9'h0A0, 9'h09C, 9'h098, 9'h094, 9'h090,
    9'h08C, 9'h088, 9'h084, 9'h080, 9'h06C, 9'h068, 9'h064,
    9'h060, 9'h05C, 9'h058, 9'h054, 9'h050, 9'h04C, 9'h048,
    9'h044, 9'h040, 9'h034, 9'h030, 9'h02C, 9'h028, 9'h024,
    9'h020, 9'h01C, 9'h018, 9'h014, 9'h010, 9'h008, 9'h004,
    9'h000},
  // Readable registers that software can also write, at the same places. Each of them gives a write
  // event. The address entries of the target are LPARA_RD2_T_ADDR and the three places above it.
  localparam logic [LPARA_RD2_NUM-1:0] LPARA_RD2_WR = 57'h1BFFBE3FEEEFE38,
  localparam logic [31:0] LPARA_RD2_T_ADDR = 43,
  // Number of the protected register at the same place; 31 for a register without a copy.
  localparam logic [LPARA_RD2_NUM-1:0][4:0] LPARA_RD2_PROT = {
    5'd31, 5'd31, 5'd31, 5'd31, 5'd31, 5'd30, 5'd29, 5'd28, 5'd27, 5'd26,
    5'd25, 5'd24, 5'd23, 5'd22, 5'd31, 5'd21, 5'd31, 5'd20, 5'd19, 5'd18,
    5'd31, 5'd31, 5'd31, 5'd17, 5'd16, 5'd15, 5'd14, 5'd13, 5'd12, 5'd11,
    5'd10, 5'd9, 5'd31, 5'd31, 5'd8, 5'd31, 5'd31, 5'd31, 5'd7, 5'd31,
    5'd31, 5'd31, 5'd6, 5'd31, 5'd5, 5'd4, 5'd3, 5'd2, 5'd31, 5'd31,
    5'd31, 5'd31, 5'd1, 5'd0, 5'd31, 5'd31, 5'd31},
  // Address, stored bits and reset value of each protected register, last one first.
  localparam logic [LPARA_PROT_NUM-1:0][8:0] LPARA_PROT_ADDR = {
    9'h11C, 9'h118, 9'h114, 9'h110, 9'h100, 9'h0EC, 9'h0E8,
    9'h0E4, 9'h0E0, 9'h0D8, 9'h0D0, 9'h0CC, 9'h0C8, 9'h0A0,
    9'h09C, 9'h098, 9'h094, 9'h090, 9'h08C, 9'h088, 9'h084,
    9'h080, 9'h064, 9'h054, 9'h044, 9'h034, 9'h030, 9'h02C,
    9'h028, 9'h014, 9'h010},
  localparam logic [LPARA_PROT_NUM-1:0][31:0] LPARA_PROT_MASK = {
    32'hFFFFFFFF, 32'hFFFFFFFF, 32'hFFFFFFFF, 32'hFFFFFFFF, 32'h0000FF33, 32'hC3FF03FF,
    32'hC3FF03FF, 32'hC3FF03FF, 32'hC3FF03FF, 32'h000000FE, 32'h000001FF, 32'h00000002,
    32'h000007EF, 32'hFFFFFFFF, 32'h00FFFFFF, 32'h000003FF, 32'h3F3F03FF, 32'h0FFF0FFF,
    32'h0FFF0FFF, 32'h3FFF3FFF, 32'h3FFF3FFF, 32'h3FFF3FFF, 32'h0000000F, 32'h0000FFFF,
    32'h00003FFF, 32'h00003F3F, 32'h0000000F, 32'h007F007F, 32'h7F7F1F00, 32'h0007FF17,
    32'h000003F3},
  localparam logic [LPARA_PROT_NUM-1:0][31:0] LPARA_PROT_RST = {
    32'h00000000, 32'h00000000, 32'h00000000, 32'h00000000, 32'h00000020, 32'h00000000,
    32'h00000000, 32'h00000000, 32'h00000000, 32'h00000000, 32'h00000000, 32'h00000002,
    32'h00000000, 32'h00000000, 32'h003C7530, 32'h00000258, 32'h0C12006C, 32'h00300072,
    32'h007800B4, 32'h038401A4, 32'h01A401A4, 32'h02580384, 32'h00000000, 32'h00000000,
    32'h00000000, 32'h0000071F, 32'h00000000, 32'h00000008, 32'h00080000, 32'h00010000,
    32'h00000000},
  // Codes as XOR trees: x^8 + x^2 + x + 1, start 0xFF, most significant bit first; 53 bits for the
  // request and 48 bits for the answer.
  localparam logic [7:0][52:0] LPARA_REQ_MASK = {
    53'h1B94C66856A8E0, 53'h1DCA63342B5470, 53'h0EE5319A15AA38, 53'h177298CD0AD51C,
    53'h0BB94C66856A8E, 53'h05DCA63342B547, 53'h197A9571F7F243, 53'h17298CD0AD51C1},
  localparam logic [7:0] LPARA_REQ_INIT = 8'h8B,
  localparam logic [7:0][47:0] LPARA_ANS_MASK = {
    48'h94C66856A8E0, 48'hCA63342B5470, 48'hE5319A15AA38, 48'h7298CD0AD51C,
    48'hB94C66856A8E, 48'hDCA63342B547, 48'h7A9571F7F243, 48'h298CD0AD51C1},
  localparam logic [7:0] LPARA_ANS_INIT = 8'hAF
) (
  // APB clock and reset
  input  wire                             i_clk_apb,
  input  wire                             i_rst_n_apb,

  // Core clock and reset
  input  wire                             i_clk_core,
  input  wire                             i_rst_n_core,

  // APB request behind the parity check, and its code
  input  wire                             i_apb_psel,
  input  wire                             i_apb_penable,
  input  wire                             i_apb_pwrite,
  input  wire  [15:0]                     i_apb_paddr,
  input  wire  [31:0]                     i_apb_pwdata,
  input  wire  [3:0]                      i_apb_pstrb,
  input  wire  [2:0]                      i_apb_pprot,
  input  wire  [7:0]                      i_apb_pcode,

  // APB answer and its code
  output logic                            o_apb_pready,
  output logic                            o_apb_pslverr,
  output logic [31:0]                     o_apb_prdata,
  output logic [7:0]                      o_apb_prcode,

  // Access to the register block in the core clock
  output logic                            o_csr_psel,
  output logic                            o_csr_penable,
  output logic                            o_csr_pwrite,
  output logic [15:0]                     o_csr_paddr,
  output logic [31:0]                     o_csr_pwdata,
  output logic [3:0]                      o_csr_pstrb,
  output logic [2:0]                      o_csr_pprot,
  input  wire                             i_csr_pready,
  input  wire                             i_csr_pslverr,
  input  wire  [31:0]                     i_csr_prdata,

  // Write event of the register block
  input  wire                             i_reg_wr_en,
  input  wire  [15:0]                     i_reg_wr_addr,

  // Write that the bus stage makes, in the cycle in which the register block takes it
  output logic                            o_wr_take,
  output logic [15:0]                     o_wr_addr,

  // Write stage of the queues that software writes, ordered as LPARA_QUE_ADDR: strobe and word,
  // and the event of a word that a queue has refused
  input  wire  [LPARA_QUE_NUM-1:0]        i_que_wr,
  input  wire  [LPARA_QUE_NUM-1:0][31:0]  i_que_wdata,
  input  wire                             i_que_ovf,

  // Action bits of the register block, and the clear of each bit by hardware
  input  wire  [LPARA_ACT_NUM-1:0]        i_act_data,
  input  wire  [LPARA_ACT_NUM-1:0]        i_act_clr,

  // Raw interrupt bits of the register block, and the set of each bit by hardware
  input  wire  [LPARA_IRQ_NUM-1:0]        i_irq_data,
  input  wire  [LPARA_IRQ_NUM-1:0]        i_irq_set,

  // Values of the readable registers in the order of LPARA_RD2_ADDR
  input  wire  [LPARA_RD2_NUM-1:0][31:0]  i_rd2_data,

  // Protected registers
  input  wire  [LPARA_PROT_NUM-1:0][31:0] i_prot_data,

  // Loads of protected registers by hardware: the role enables, and the address resolution
  input  wire                             i_ctrl_en_we,
  input  wire                             i_ctrl_en_wdata,
  input  wire                             i_tgt_en_we,
  input  wire                             i_tgt_en_wdata,
  input  wire                             i_arp_we,
  input  wire                             i_arp_en,
  input  wire  [6:0]                      i_arp_addr,
  input  wire                             i_arp_av,
  input  wire                             i_arp_ar,

  // Accepted injections with the selected register, and the done pulses in the order write code,
  // read code, register copy, queue word or action register
  input  wire                             i_inj_bus_wr,
  input  wire                             i_inj_bus_rd,
  input  wire                             i_inj_shadow,
  input  wire                             i_inj_fsm,
  input  wire  [4:0]                      i_inj_chk_sel,
  input  wire                             i_inj_word,
  output logic [3:0]                      o_inj_done,

  // Alarm events. The event of the register copy stays while the difference stays
  output logic                            o_ev_edc,
  output logic                            o_ev_shadow,
  output logic                            o_fsm_err
);

  // FSM states. Encodings 6 and 7 are unused and recover to ENUM_ST_SBUS_IDLE.
  typedef enum logic [2:0] {
    ENUM_ST_SBUS_IDLE   = 3'd0,
    ENUM_ST_SBUS_CHECK  = 3'd1,
    ENUM_ST_SBUS_SETUP  = 3'd2,
    ENUM_ST_SBUS_ACCESS = 3'd3,
    ENUM_ST_SBUS_CODE   = 3'd4,
    ENUM_ST_SBUS_RESP   = 3'd5
  } sbus_state_type_def;

  // Held access: one APB request with its code.
  typedef struct packed {
    logic        write;
    logic [2:0]  prot;
    logic [3:0]  strb;
    logic [7:0]  code;
    logic [15:0] addr;
    logic [31:0] wdata;
  } acc_type_def;

  // Internal signal declarations: APB clock
  acc_type_def reg_acc;
  logic reg_acc_run;
  logic reg_req_tgl;
  logic w_acc_start;
  logic w_ack_sync;
  logic reg_ack_seen;
  logic w_ack_new;
  logic reg_apb_ready;
  logic reg_apb_slverr;
  logic [31:0] reg_apb_rdata;
  logic [7:0] reg_apb_code;

  // Internal signal declarations: core clock
  sbus_state_type_def reg_fsm_sbus_current_state;
  sbus_state_type_def w_fsm_sbus_nxt_state;
  logic w_req_sync;
  logic reg_req_seen;
  logic w_req_new;
  logic [52:0] w_req_vec;
  logic [7:0] w_req_code;
  logic reg_code_ok;
  logic w_st_check;
  logic w_st_resp;
  logic w_acc_take;
  logic [LPARA_RD2_NUM-1:0] reg_rd2_sel;
  logic reg_csr_wr;
  logic [15:0] reg_csr_wr_addr;
  logic reg_take_dly;
  logic [LPARA_RD2_NUM-1:0] w_wr_exp;
  logic w_wr_lost;
  logic w_wr_bad;
  logic w_take_act;
  logic w_take_ack;
  logic w_take_wake;
  logic w_take_alert;
  logic [LPARA_ACT_NUM-1:0] w_act_we;
  logic [LPARA_ACT_NUM-1:0] w_act_wdata;
  logic [LPARA_ACT_NUM-1:0] reg_act_exp;
  logic reg_act_take;
  logic w_act_inj;
  logic w_take_irq;
  logic w_take_t_irq;
  logic w_take_s_irq;
  logic [LPARA_IRQ_NUM-1:0] w_irq_clr;
  logic [LPARA_IRQ_NUM-1:0] reg_irq_exp;
  logic reg_act_bad;
  logic [LPARA_QUE_NUM-1:0] reg_que_exp;
  logic [LPARA_QUE_NUM-1:0] reg_word_bad;
  logic [LPARA_QUE_NUM-1:0] reg_que_bad;
  logic [LPARA_RD2_NUM-1:0][31:0] w_rd2_word;
  logic [31:0] w_rd2_mux;
  logic [31:0] reg_rd2;
  logic w_rd_good;
  logic reg_ans_slverr;
  logic [31:0] reg_ans_data;
  logic [31:0] reg_ans_rd2;
  logic [7:0] w_ans_code;
  logic [7:0] reg_ans_code;
  logic reg_ack_tgl;
  logic w_inj_rd_hit;
  logic reg_ev_edc;
  logic reg_fsm_err;

  // Code of a request: address, write flag, strobes and write data.
  function automatic logic [7:0] f_req_code(
    input logic [52:0] i_vec
  );
    for (int unsigned i = 0; i < 8; i++)
      f_req_code[i] = (^(i_vec & LPARA_REQ_MASK[i])) ^ LPARA_REQ_INIT[i];
  endfunction

  // Code of an answer: address and read data.
  function automatic logic [7:0] f_ans_code(
    input logic [15:0] i_addr,
    input logic [31:0] i_data
  );
    for (int unsigned i = 0; i < 8; i++)
      f_ans_code[i] = (^({i_addr, i_data} & LPARA_ANS_MASK[i])) ^ LPARA_ANS_INIT[i];
  endfunction

  // Word of one address: AND-OR of all readable registers, 0 for any other address.
  function automatic logic [31:0] f_rd2_mux(
    input logic [LPARA_RD2_NUM-1:0] i_sel,
    input logic [LPARA_RD2_NUM-1:0][31:0] i_word
  );
    f_rd2_mux = '0;
    for (int unsigned i = 0; i < LPARA_RD2_NUM; i++)
      f_rd2_mux |= i_word[i] & {32{i_sel[i]}};
  endfunction

  // APB capture: a new access starts in its setup phase. The manager waits for PREADY, so the held
  // access is stable until its acknowledge has come back (CDC-010).
  assign w_acc_start = i_apb_psel & ~i_apb_penable & ~reg_acc_run;
  assign w_ack_new   = w_ack_sync ^ reg_ack_seen;

  // Held access, request toggle and answer.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_apb
    if (!i_rst_n_apb) begin
      reg_acc        <= '0;
      reg_acc_run    <= 1'b0;
      reg_req_tgl    <= 1'b0;
      reg_ack_seen   <= 1'b0;
      reg_apb_ready  <= 1'b0;
      reg_apb_slverr <= 1'b0;
      reg_apb_rdata  <= '0;
      reg_apb_code   <= '0;
    end else begin
      reg_acc_run   <= w_acc_start | (reg_acc_run & ~w_ack_new);
      reg_req_tgl   <= reg_req_tgl ^ w_acc_start;
      reg_ack_seen  <= w_ack_sync;
      reg_apb_ready <= w_ack_new & reg_acc_run;
      if (w_acc_start)
        reg_acc <= '{write: i_apb_pwrite, prot: i_apb_pprot, strb: i_apb_pstrb, code: i_apb_pcode,
                     addr: i_apb_paddr, wdata: i_apb_pwdata};
      // While no answer is given the code is that of the present address with data 0, so an access
      // that is refused in front of this module also has the right code.
      reg_apb_code  <= w_ack_new ? reg_ans_code : f_ans_code(i_apb_paddr, 32'd0);
      if (w_ack_new) begin
        reg_apb_slverr <= reg_ans_slverr;
        reg_apb_rdata  <= reg_ans_data;
      end
    end
  end

  // APB answer.
  assign o_apb_pready  = reg_apb_ready;
  assign o_apb_pslverr = reg_apb_slverr;
  assign o_apb_prdata  = reg_apb_rdata;
  assign o_apb_prcode  = reg_apb_code;

  // Request toggle in the core clock and acknowledge toggle in the APB clock (CDC-010).
  m_vlsit_afifo_cell_sync u_sync_req (
    .i_clk_dst   (i_clk_core),
    .i_rst_n_dst (i_rst_n_core),
    .i_d         (reg_req_tgl),
    .o_q         (w_req_sync)
  );

  m_vlsit_afifo_cell_sync u_sync_ack (
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_dst (i_rst_n_apb),
    .i_d         (reg_ack_tgl),
    .o_q         (w_ack_sync)
  );

  // Code check of the held access. A read has no strobes and no write data. The injection inverts
  // one bit of the held code of a write.
  assign w_req_new  = w_req_sync ^ reg_req_seen;
  assign w_req_vec  = {reg_acc.addr, reg_acc.write, (reg_acc.strb & {4{reg_acc.write}}),
                       (reg_acc.wdata & {32{reg_acc.write}})};
  // Code that the held access must have.
  assign w_req_code = f_req_code(w_req_vec) ^ {7'd0, (i_inj_bus_wr & reg_acc.write)};

  // State decodes. The register block takes the access in the first cycle of ACCESS, in which its
  // ready is still 0; a refused access has its ready in that cycle.
  assign w_st_check = (reg_fsm_sbus_current_state == ENUM_ST_SBUS_CHECK);
  assign w_st_resp  = (reg_fsm_sbus_current_state == ENUM_ST_SBUS_RESP);
  assign w_acc_take = (reg_fsm_sbus_current_state == ENUM_ST_SBUS_ACCESS) & ~i_csr_pready;

  // Next state of the access.
  always_comb begin : p_com_fsm_nxt
    w_fsm_sbus_nxt_state = reg_fsm_sbus_current_state;
    case (reg_fsm_sbus_current_state)
      ENUM_ST_SBUS_IDLE: begin
        if (w_req_new)
          w_fsm_sbus_nxt_state = ENUM_ST_SBUS_CHECK;
      end
      ENUM_ST_SBUS_CHECK:  w_fsm_sbus_nxt_state = reg_code_ok ? ENUM_ST_SBUS_SETUP
                                                              : ENUM_ST_SBUS_RESP;
      ENUM_ST_SBUS_SETUP:  w_fsm_sbus_nxt_state = ENUM_ST_SBUS_ACCESS;
      ENUM_ST_SBUS_ACCESS: begin
        if (i_csr_pready)
          w_fsm_sbus_nxt_state = ENUM_ST_SBUS_CODE;
      end
      ENUM_ST_SBUS_CODE:   w_fsm_sbus_nxt_state = ENUM_ST_SBUS_RESP;
      ENUM_ST_SBUS_RESP:   w_fsm_sbus_nxt_state = ENUM_ST_SBUS_IDLE;
      default:             w_fsm_sbus_nxt_state = ENUM_ST_SBUS_IDLE;
    endcase
  end

  // Outputs of the state: the two phases of the access to the register block.
  always_comb begin : p_com_fsm_out
    o_csr_psel    = 1'b0;
    o_csr_penable = 1'b0;
    case (reg_fsm_sbus_current_state)
      ENUM_ST_SBUS_SETUP: o_csr_psel = 1'b1;
      ENUM_ST_SBUS_ACCESS: begin
        o_csr_psel    = 1'b1;
        o_csr_penable = 1'b1;
      end
      default: o_csr_psel = 1'b0;
    endcase
  end

  // Current state register, reset to IDLE.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_fsm_sbus
    if (!i_rst_n_core)
      reg_fsm_sbus_current_state <= ENUM_ST_SBUS_IDLE;
    else
      reg_fsm_sbus_current_state <= w_fsm_sbus_nxt_state;
  end

  // Access to the register block: the held access itself.
  assign o_csr_pwrite = reg_acc.write;
  assign o_csr_paddr  = reg_acc.addr;
  assign o_csr_pwdata = reg_acc.wdata;
  assign o_csr_pstrb  = reg_acc.strb;
  assign o_csr_pprot  = reg_acc.prot;

  // Write event for the host logic and the monitor, from the held access. The address is 0 without
  // a write.
  assign o_wr_take = w_acc_take & reg_acc.write;
  assign o_wr_addr = reg_acc.addr & {16{o_wr_take}};

  // Write event of the register block, one cycle later: it is right only for the held address, for
  // a write and in the cycle in which the access is taken. A taken write must give the event when
  // software can write the register. The decoder of the second read path marks these registers; an
  // address entry that is not built gives no event.
  for (genvar gx = 0; gx < LPARA_RD2_NUM; gx++) begin : gen_wr_exp
    localparam logic LPARA_WR_ON = LPARA_RD2_WR[gx] &
                                   ((gx < (LPARA_RD2_T_ADDR + PARA_TGT_ADDR_NUM)) |
                                    (gx > (LPARA_RD2_T_ADDR + 3)));
    assign w_wr_exp[gx] = reg_rd2_sel[gx] & LPARA_WR_ON;
  end
  assign w_wr_lost = reg_take_dly & ~reg_csr_wr & (|w_wr_exp);
  assign w_wr_bad  = (reg_csr_wr & ((reg_csr_wr_addr != reg_acc.addr) | ~reg_take_dly)) | w_wr_lost;

  // Action register check: next value of the action bits, made a second time. A clear of hardware
  // comes first, as in the register block; a taken write loads the held data; else a bit keeps its
  // value. The injection inverts one compared bit after the next write of an action register.
  assign w_take_act   = o_wr_take & (reg_acc.addr == LPARA_ADR_CTRL_ACT);
  assign w_take_ack   = o_wr_take & (reg_acc.addr == LPARA_ADR_T_ACK);
  assign w_take_wake  = o_wr_take & (reg_acc.addr == LPARA_ADR_T_WAKE);
  assign w_take_alert = o_wr_take & (reg_acc.addr == LPARA_ADR_T_ALERT);
  assign w_act_we     = {w_take_alert, w_take_wake, {2{w_take_ack}}, {10{w_take_act}}};
  assign w_act_wdata  = {{2{reg_acc.wdata[0]}}, reg_acc.wdata[1:0], reg_acc.wdata[9:0]};
  assign w_act_inj    = i_inj_word & reg_act_take;

  // Raw interrupt check: a taken write of 1 clears a bit, and a set of hardware comes first, as in
  // the register block.
  assign w_take_irq   = o_wr_take & (reg_acc.addr == LPARA_ADR_IRQ_RAW);
  assign w_take_t_irq = o_wr_take & (reg_acc.addr == LPARA_ADR_T_IRQ_RAW);
  assign w_take_s_irq = o_wr_take & (reg_acc.addr == LPARA_ADR_S_IRQ_RAW);
  assign w_irq_clr    = {reg_acc.wdata[3:0] & {4{w_take_s_irq}},
                         reg_acc.wdata[15:0] & {16{w_take_t_irq}},
                         reg_acc.wdata[13:0] & {14{w_take_irq}}};

  // Expected action and interrupt bits, and the common flop of their compare in the next cycle.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_act_chk
    if (!i_rst_n_core) begin
      reg_act_exp  <= LPARA_ACT_RST;
      reg_irq_exp  <= '0;
      reg_act_take <= 1'b0;
      reg_act_bad  <= 1'b0;
    end else begin
      reg_act_exp  <= ((w_act_we & w_act_wdata) | (~w_act_we & i_act_data)) & ~i_act_clr;
      reg_irq_exp  <= i_irq_set | (i_irq_data & ~w_irq_clr);
      reg_act_take <= w_take_act | w_take_ack | w_take_wake | w_take_alert;
      reg_act_bad  <= ({i_irq_data, i_act_data} != {reg_irq_exp, reg_act_exp[LPARA_ACT_NUM-1:1],
                                                    reg_act_exp[0] ^ w_act_inj});
    end
  end

  // Queue word check: the queue of the held address must get the held word two cycles after the
  // register block has taken the write, and no other queue may get a word. A word that a full or
  // clearing queue refuses has its own event. The held access is still stable then, because its
  // acknowledge is sent later. The injection inverts one bit of the held word.
  for (genvar gk = 0; gk < LPARA_QUE_NUM; gk++) begin : gen_que_chk
    logic [31:0] w_word_exp;

    // Expected word: the stored bits of the held word.
    assign w_word_exp = (reg_acc.wdata & LPARA_QUE_MASK[gk]) ^ {31'd0, i_inj_word};

    // Expected queue, wrong word and wrong or missing push, each in its own flop.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_que_chk
      if (!i_rst_n_core) begin
        reg_que_exp[gk]  <= 1'b0;
        reg_word_bad[gk] <= 1'b0;
        reg_que_bad[gk]  <= 1'b0;
      end else begin
        reg_que_exp[gk]  <= reg_take_dly & (reg_acc.addr == {7'd0, LPARA_QUE_ADDR[gk]});
        reg_word_bad[gk] <= reg_que_exp[gk] & i_que_wr[gk] & (i_que_wdata[gk] != w_word_exp);
        reg_que_bad[gk]  <= reg_que_exp[gk] ? ~(i_que_wr[gk] | i_que_ovf) : i_que_wr[gk];
      end
    end
  end

  // Second read path: an own decoder of the held address, stored in the CHECK state, selects the
  // word.
  for (genvar gs = 0; gs < LPARA_RD2_NUM; gs++) begin : gen_rd2_sel
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_rd2_sel
      if (!i_rst_n_core)
        reg_rd2_sel[gs] <= 1'b0;
      else
        reg_rd2_sel[gs] <= w_st_check ? (reg_acc.addr == {7'd0, LPARA_RD2_ADDR[gs]}) :
                                        reg_rd2_sel[gs];
    end
  end
  assign w_rd2_mux = f_rd2_mux(reg_rd2_sel, w_rd2_word);

  // Only a read that the register block has made has data in its answer.
  assign w_rd_good = ~reg_acc.write & ~i_csr_pslverr;

  // Injection into the code of the next read of i2c_version, and the code of the answer.
  assign w_inj_rd_hit = i_inj_bus_rd & ~reg_acc.write & (reg_acc.addr == LPARA_ADR_VERSION);
  assign w_ans_code   = f_ans_code(reg_acc.addr, reg_ans_rd2) ^ {7'd0, w_inj_rd_hit};

  // Code result, second word, answer, acknowledge toggle and events.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_core
    if (!i_rst_n_core) begin
      reg_req_seen   <= 1'b0;
      reg_code_ok    <= 1'b0;
      reg_csr_wr     <= 1'b0;
      reg_csr_wr_addr <= '0;
      reg_take_dly   <= 1'b0;
      reg_rd2        <= '0;
      reg_ans_slverr <= 1'b0;
      reg_ans_data   <= '0;
      reg_ans_rd2    <= '0;
      reg_ans_code   <= '0;
      reg_ack_tgl    <= 1'b0;
      reg_ev_edc     <= 1'b0;
      reg_fsm_err    <= 1'b0;
    end else begin
      reg_csr_wr  <= i_reg_wr_en;
      reg_csr_wr_addr <= i_reg_wr_addr;
      reg_take_dly <= o_wr_take;
      reg_ack_tgl <= reg_ack_tgl ^ w_st_resp;
      reg_ev_edc  <= (w_st_check & ~reg_code_ok) | w_wr_bad | reg_act_bad |
                     (|{reg_word_bad, reg_que_bad});
      // The injection shows the check an unused code; the state machine is not disturbed.
      reg_fsm_err <= ((reg_fsm_sbus_current_state | {3{i_inj_fsm}}) > ENUM_ST_SBUS_RESP);
      case (reg_fsm_sbus_current_state)
        ENUM_ST_SBUS_IDLE: begin
          reg_req_seen <= w_req_sync;
          reg_code_ok  <= w_req_new & (w_req_code == reg_acc.code);
        end
        ENUM_ST_SBUS_CHECK: begin
          reg_ans_slverr <= 1'b1;
          reg_ans_data   <= '0;
          reg_ans_rd2    <= '0;
        end
        ENUM_ST_SBUS_ACCESS: begin
          reg_rd2        <= i_csr_pready ? reg_rd2 : w_rd2_mux;
          reg_ans_slverr <= i_csr_pslverr;
          reg_ans_data   <= i_csr_prdata & {32{w_rd_good}};
          reg_ans_rd2    <= reg_rd2 & {32{w_rd_good}};
        end
        ENUM_ST_SBUS_CODE, ENUM_ST_SBUS_RESP: reg_ans_code <= w_ans_code;
        default:           reg_code_ok <= 1'b0;
      endcase
    end
  end

  // Copy of the protected registers (ASIL D): inverted, with an own write decoder.
  if (PARA_ASIL_TARGET > 1) begin : gen_copy
    logic [LPARA_PROT_NUM-1:0][31:0] reg_copy_n;
    logic [LPARA_PROT_NUM-1:0] reg_copy_bad;
    logic w_inj_pls;
    logic reg_inj_dly;
    logic reg_ev_shadow;
    logic [LPARA_PROT_NUM-1:0] w_prot_load;
    logic [LPARA_PROT_NUM-1:0][31:0] w_prot_load_data;

    // Registers that hardware loads in this cycle, with the complete new word. The bits that are
    // not loaded keep their value.
    always_comb begin : p_com_load
      w_prot_load      = '0;
      w_prot_load_data = '0;
      // Role enables.
      w_prot_load[0]                     = i_ctrl_en_we | i_tgt_en_we;
      w_prot_load_data[0]                = {i_prot_data[0][31:2],
                                            (i_tgt_en_we ? i_tgt_en_wdata : i_prot_data[0][1]),
                                            (i_ctrl_en_we ? i_ctrl_en_wdata : i_prot_data[0][0])};
      // Address entry 0 and the flags of the address resolution.
      w_prot_load[LPARA_T_ADDR_IDX]      = i_arp_we;
      w_prot_load_data[LPARA_T_ADDR_IDX] = {i_arp_en, i_prot_data[LPARA_T_ADDR_IDX][30:7],
                                            i_arp_addr};
      w_prot_load[LPARA_ARP_IDX]         = i_arp_we;
      w_prot_load_data[LPARA_ARP_IDX]    = {i_prot_data[LPARA_ARP_IDX][31:2], i_arp_av, i_arp_ar};
    end

    // The injection inverts one compared bit of the selected register for one cycle. Selection 31
    // has no register and changes nothing.
    assign w_inj_pls = i_inj_shadow & ~reg_inj_dly;

    for (genvar gr = 0; gr < LPARA_PROT_NUM; gr++) begin : gen_reg
      // Bits of the register that exist. An address entry that is not built has none.
      localparam logic LPARA_BUILT = (gr < LPARA_T_ADDR_IDX) | (gr > (LPARA_T_ADDR_IDX + 3)) |
                                     (gr < (LPARA_T_ADDR_IDX + PARA_TGT_ADDR_NUM));
      localparam logic [31:0] LPARA_MASK = LPARA_PROT_MASK[gr] & {32{LPARA_BUILT}};
      logic w_copy_wr;
      logic [31:0] w_copy_data;

      // A software write reaches the copy in the same cycle as the register. A load of hardware
      // comes first, as in the register block.
      assign w_copy_wr   = w_acc_take & reg_acc.write &
                           (reg_acc.addr == {7'd0, LPARA_PROT_ADDR[gr]});
      assign w_copy_data = w_prot_load[gr] ? w_prot_load_data[gr] : reg_acc.wdata;

      // Inverted copy, and the flop of its compare.
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_copy
        if (!i_rst_n_core) begin
          reg_copy_n[gr]   <= ~(LPARA_PROT_RST[gr] & LPARA_MASK);
          reg_copy_bad[gr] <= 1'b0;
        end else begin
          reg_copy_n[gr]   <= (w_prot_load[gr] | w_copy_wr) ? ~(w_copy_data & LPARA_MASK)
                                                            : reg_copy_n[gr];
          reg_copy_bad[gr] <= ((i_prot_data[gr] & LPARA_MASK) !=
                               (~reg_copy_n[gr] ^ {31'd0, (w_inj_pls & (i_inj_chk_sel == 5'(gr)))}));
        end
      end
    end

    // Second step of the compare, and the last value of the injection.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_shadow
      if (!i_rst_n_core) begin
        reg_ev_shadow <= 1'b0;
        reg_inj_dly   <= 1'b0;
      end else begin
        reg_ev_shadow <= |reg_copy_bad;
        reg_inj_dly   <= i_inj_shadow;
      end
    end

    // The second read path uses the copy where one exists. Bits without a copy come from the
    // register block.
    for (genvar gw = 0; gw < LPARA_RD2_NUM; gw++) begin : gen_word
      if (LPARA_RD2_PROT[gw] < LPARA_PROT_NUM[4:0]) begin : gen_from_copy
        assign w_rd2_word[gw] = ~reg_copy_n[LPARA_RD2_PROT[gw]] |
                                (i_rd2_data[gw] & ~LPARA_PROT_MASK[LPARA_RD2_PROT[gw]]);
      end else begin : gen_from_reg
        assign w_rd2_word[gw] = i_rd2_data[gw];
      end
    end

    // Results of the copy.
    assign o_ev_shadow   = reg_ev_shadow;
    assign o_inj_done[2] = w_inj_pls;
  end else begin : gen_no_copy
    logic w_unused_copy;

    // Without the copy the second read path takes the register values, and its injection is
    // dropped.
    assign w_unused_copy = ^{i_inj_chk_sel, i_prot_data, i_ctrl_en_we, i_ctrl_en_wdata, i_tgt_en_we,
                             i_tgt_en_wdata, i_arp_we, i_arp_en, i_arp_addr, i_arp_av, i_arp_ar};
    assign w_rd2_word    = i_rd2_data;
    assign o_ev_shadow   = 1'b0;
    assign o_inj_done[2] = i_inj_shadow;
  end

  // Events and the injections that were used.
  assign o_ev_edc      = reg_ev_edc;
  assign o_fsm_err     = reg_fsm_err;
  assign o_inj_done[0] = w_st_check & i_inj_bus_wr & reg_acc.write;
  assign o_inj_done[1] = w_st_resp & w_inj_rd_hit;
  assign o_inj_done[3] = i_inj_word & (reg_act_take | (|(reg_que_exp & i_que_wr)));

endmodule

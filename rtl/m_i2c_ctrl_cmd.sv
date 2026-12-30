/*
 * Project      : VLSIT_OPEN_IP_CORE
 * Author       : VLSI Technology (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-29
 * Description  : I2C 2.0 command engine of the controller (spec M02): runs the commands of the
 *                queue as frames, moves the data bytes, repeats a refused or lost frame, runs the
 *                checksum, the block read, the High-speed code, the abort and the bus recovery, and
 *                writes one response for each command. A safety build checks the CRC of the
 *                command and transmit words, makes the CRC of the received words and of the
 *                responses, and ends a command on request of the watchdog (MF-06).
 *                Specification: VLSIT_I2C_CONTROLLER_HDS, section 10.1, FSM Command engine.
 */
`timescale 1ns/1ps

module m_i2c_ctrl_cmd #(
  // Parameter Description: High-speed mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_HS = 1,
  // Parameter Description: Ultra Fast-mode present.
  // Parameter values: 0 or 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_EN_UFM = 1,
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
  localparam logic [31:0] LPARA_ACK_BIT = 32'd8,
  localparam logic [31:0] LPARA_REC_PULSES = 32'd9,
  localparam logic [31:0] LPARA_START_BYTE = 32'h01,
  localparam logic [31:0] LPARA_CRC_POLY = 32'h07,
  localparam logic [31:0] LPARA_BAD_STATE = 32'd15
) (
  // Core clock and reset
  input  wire         i_clk_core,
  input  wire         i_rst_n_core,

  // Command queue
  input  wire         i_cmd_valid,
  input  wire  [31:0] i_cmd_data,
  input  wire         i_cmd_perr,
  output logic        o_cmd_ready,

  // Transmit queue
  input  wire         i_tx_valid,
  input  wire  [31:0] i_tx_data,
  input  wire         i_tx_perr,
  output logic        o_tx_ready,

  // Receive queue
  output logic        o_rx_valid,
  output logic [31:0] o_rx_data,
  input  wire         i_rx_ready,

  // Response queue: count, command number and error code
  output logic        o_resp_valid,
  output logic [27:0] o_resp_data,
  input  wire         i_resp_ready,

  // Safety build: CRC of each queue word, valid with the word, and the clears of the word counts
  // in the order command, response, transmit and receive queue
  input  wire  [7:0]  i_cmd_code,
  input  wire  [7:0]  i_tx_code,
  output logic [7:0]  o_rx_code,
  output logic [7:0]  o_resp_code,
  input  wire  [3:0]  i_que_clr,
  output logic        o_ev_que_crc,
  output logic [2:0]  o_ev_que_id,

  // Safety build: stop by the watchdog, injected state error, and levels for the watchdog
  input  wire         i_sfty_stop,
  input  wire         i_inj_fsm,
  output logic        o_cmd_active,
  output logic        o_que_wait,

  // Requests of software. Each level stays 1 until its done pulse
  input  wire         i_act_abort,
  input  wire         i_act_resume,
  input  wire         i_act_recover,
  input  wire         i_act_rec_low,
  output logic        o_done_abort,
  output logic        o_done_resume,
  output logic        o_done_recover,
  output logic        o_done_rec_low,

  // Fault injection, with a done pulse for each fault
  input  wire         i_inj_arb,
  input  wire         i_inj_nack,
  input  wire         i_inj_pec,
  output logic        o_done_inj_arb,
  output logic        o_done_inj_nack,
  output logic        o_done_inj_pec,

  // Events and status
  output logic        o_ev_resp_err,
  output logic        o_ev_arb_lost,
  output logic        o_ev_low_to,
  output logic        o_ev_ext_to,
  output logic        o_ev_rec_done,
  output logic        o_ev_rec_fail,
  output logic        o_fsm_err,
  output logic [3:0]  o_sts_state,
  output logic        o_sts_own,
  output logic        o_ctrl_active,

  // Bit requests
  output logic        o_bit_valid,
  output logic [2:0]  o_bit_op,
  output logic        o_bit_data,
  output logic        o_bit_hs,
  output logic        o_bit_cancel,
  output logic        o_bit_inj_arb,
  input  wire         i_bit_ready,
  input  wire         i_bit_done,
  input  wire         i_bit_rdata,
  input  wire  [3:0]  i_bit_err,

  // Lines and tick for the result of a recovery
  input  wire         i_scl_flt,
  input  wire         i_sda_flt,
  input  wire         i_tick,

  // Settings
  input  wire         i_cfg_run,
  input  wire  [1:0]  i_cfg_speed,
  input  wire         i_cfg_start_byte,
  input  wire  [2:0]  i_cfg_hs_code,
  input  wire  [7:0]  i_cfg_retry_nack,
  input  wire  [2:0]  i_cfg_retry_arb,
  input  wire         i_cfg_nack_go
);

  // FSM states, as numbered in i2c_ctrl_sts.cmd_state. Encodings 12 to 15 are unused and recover
  // to ENUM_ST_CMD_IDLE.
  typedef enum logic [3:0] {
    ENUM_ST_CMD_IDLE  = 4'd0,
    ENUM_ST_CMD_LOAD  = 4'd1,
    ENUM_ST_CMD_START = 4'd2,
    ENUM_ST_CMD_CODE  = 4'd3,
    ENUM_ST_CMD_ADDR  = 4'd4,
    ENUM_ST_CMD_WRITE = 4'd5,
    ENUM_ST_CMD_READ  = 4'd6,
    ENUM_ST_CMD_PEC   = 4'd7,
    ENUM_ST_CMD_STOP  = 4'd8,
    ENUM_ST_CMD_RESP  = 4'd9,
    ENUM_ST_CMD_HALT  = 4'd10,
    ENUM_ST_CMD_RECOV = 4'd11
  } cmd_state_type_def;

  // Bit operations of the bit engine.
  typedef enum logic [2:0] {
    ENUM_OP_START = 3'd0,
    ENUM_OP_BIT   = 3'd1,
    ENUM_OP_STOP  = 3'd2,
    ENUM_OP_PULSE = 3'd3,
    ENUM_OP_LOW   = 3'd4,
    ENUM_OP_RECV  = 3'd5
  } bit_op_type_def;

  // Error codes of i2c_resp.err.
  typedef enum logic [3:0] {
    ENUM_ERR_NONE  = 4'h0,
    ENUM_ERR_ADDR  = 4'h1,
    ENUM_ERR_DATA  = 4'h2,
    ENUM_ERR_ARB   = 4'h3,
    ENUM_ERR_PEC   = 4'h4,
    ENUM_ERR_LOW   = 4'h5,
    ENUM_ERR_EXT   = 4'h6,
    ENUM_ERR_BLK   = 4'h7,
    ENUM_ERR_CMD   = 4'h8,
    ENUM_ERR_ABORT = 4'h9,
    ENUM_ERR_STUCK = 4'hA,
    ENUM_ERR_PAR   = 4'hB,
    ENUM_ERR_SFTY  = 4'hC
  } err_type_def;

  // Steps of the address phase: first byte, second byte and the read byte of a 10-bit address.
  typedef enum logic [1:0] {
    ENUM_PH_FIRST  = 2'd0,
    ENUM_PH_SECOND = 2'd1,
    ENUM_PH_READ   = 2'd2
  } addr_ph_type_def;

  // Steps of a recovery: pulses or long low, STOP, and the look at the lines.
  typedef enum logic [1:0] {
    ENUM_REC_DRIVE = 2'd0,
    ENUM_REC_STOP  = 2'd1,
    ENUM_REC_CHECK = 2'd2
  } rec_step_type_def;

  // Bus modes of i2c_config.speed.
  typedef enum logic [1:0] {
    ENUM_SPEED_SM  = 2'd0,
    ENUM_SPEED_FMP = 2'd1,
    ENUM_SPEED_UFM = 2'd2
  } speed_type_def;

  // Internal signal declarations
  cmd_state_type_def reg_fsm_cmd_current_state;
  cmd_state_type_def w_fsm_cmd_nxt_state;
  speed_type_def w_speed;
  logic w_ufm;

  logic w_cmd_vld;
  logic w_cmd_err;
  logic w_tx_vld;
  logic w_tx_err;
  logic w_sfty_stop;
  logic w_resp_drop;
  logic w_inj_fsm;

  logic reg_cmd_act;
  logic reg_rnw;
  logic [9:0] reg_addr;
  logic reg_addr10;
  logic reg_stop;
  logic reg_pec;
  logic reg_cmd_hs;
  logic reg_blk;
  logic [15:0] reg_len;
  logic w_cmd_legal;
  logic reg_cmd_legal;
  logic w_cmd_good;
  logic w_load;
  logic w_st_load;

  logic reg_frame;
  logic reg_first;
  logic reg_hs_on;
  logic reg_need_stb;
  logic reg_need_hs;
  logic w_need_code;
  logic w_frame_new;
  logic [7:0] reg_rty_nack;
  logic [2:0] reg_rty_arb;
  logic w_retry_nack;
  logic w_retry_arb;
  logic reg_retry_ok;

  addr_ph_type_def reg_addr_ph;
  logic reg_sr_pend;
  logic w_addr_last;
  logic w_addr_step;

  logic reg_byte_act;
  logic [3:0] reg_bit_idx;
  logic [7:0] reg_shift;
  logic [7:0] w_byte_nxt;
  logic w_byte_avail;
  logic w_byte_load;
  logic [7:0] reg_byte_nxt;
  logic reg_byte_rdy;
  logic reg_len_big;
  logic reg_last;
  logic reg_len_zero;
  logic reg_tx_bad;
  logic reg_blk_first;
  logic reg_cnt_zero;
  logic reg_cnt_more;
  logic reg_cnt_same;
  logic reg_crc_same;
  logic reg_bit_last;
  logic reg_ack_step;
  logic reg_lines_high;
  logic w_byte_tx;
  logic reg_state_tx;
  logic w_byte_rx;
  logic reg_state_rx;
  logic w_ack_step;
  logic w_bit_step;
  logic w_byte_done;
  logic w_nack_inj;
  logic w_inj_state;
  logic reg_nack_inj;
  logic w_ack;
  logic w_last;
  logic w_pec_run;

  logic [15:0] reg_moved;
  logic [7:0] w_tx_byte;
  logic w_tx_bad;
  logic w_wr_quit;
  logic [31:0] reg_rx_word;
  logic reg_rx_pend;
  logic reg_rx_drop;
  logic reg_rx_end;
  logic w_rx_quit;
  logic w_rx_full_word;
  logic w_blk_first;
  logic w_blk_bad;
  logic reg_nack_rx;
  logic w_nack_rx;
  logic [7:0] w_rx_byte;

  logic [7:0] reg_crc;
  logic w_crc_en;
  logic w_crc_in;
  logic [7:0] w_crc_nxt;

  err_type_def reg_err;
  err_type_def w_err_nxt;
  logic reg_err_any;
  err_type_def w_own_nxt;
  logic w_err_set;
  logic w_own_set;
  logic w_err_any;
  logic w_bus_err;
  logic w_abort;
  logic w_nack_go;
  logic [7:0] reg_seq;

  logic w_close;
  logic w_stop_req;
  logic w_stop_done;
  logic w_recover_req;
  logic w_recover_end;
  logic w_recover_ok;
  rec_step_type_def reg_rec_step;
  logic [3:0] reg_rec_cnt;
  logic reg_rec_low;
  logic reg_rec_halt;
  logic w_resume;

  logic reg_bit_sent;
  logic w_bit_want;
  bit_op_type_def w_bit_op;
  logic w_bit_data;

  logic reg_done_abort;
  logic reg_done_resume;
  logic reg_done_recover;
  logic reg_done_rec_low;
  logic reg_ev_resp_err;
  logic reg_ev_arb_lost;
  logic reg_ev_low_to;
  logic reg_ev_ext_to;
  logic reg_ev_rec_done;
  logic reg_ev_rec_fail;
  logic reg_fsm_err;

  // Serial step of the checksum x^8 + x^2 + x + 1, most significant bit first.
  function automatic logic [7:0] f_crc_step(
    input logic [7:0] i_crc,
    input logic       i_bit
  );
    f_crc_step = {i_crc[6:0], 1'b0} ^ ({8{i_crc[7] ^ i_bit}} & LPARA_CRC_POLY[7:0]);
  endfunction

  // CRC of a queue word: queue number, sequence count and the word, extended with zeros.
  function automatic logic [7:0] f_que_crc(
    input logic [2:0]  i_id,
    input logic [7:0]  i_cnt,
    input logic [31:0] i_word
  );
    for (int unsigned i = 0; i < 8; i++)
      f_que_crc[i] = (^({i_id, i_cnt, i_word} & LPARA_QCRC_MASK[i])) ^ LPARA_QCRC_INIT[i];
  endfunction

  // Queue words of a safety build. A word is seen by the engine only after the registered result
  // of its CRC check; a wrong word is handled like a word with a parity error.
  if (PARA_ASIL_TARGET != '0) begin : gen_crc
    logic [3:0][7:0] reg_word_cnt;
    logic [3:0] w_step;
    logic reg_cmd_chk;
    logic reg_cmd_bad;
    logic reg_tx_chk;
    logic reg_word_bad;
    logic w_cmd_ev;
    logic w_tx_ev;
    logic reg_cmd_dly;
    logic reg_tx_dly;
    logic reg_ev_crc;
    logic reg_ev_tx;
    logic reg_inj_used;

    // Words with a finished check.
    assign w_cmd_vld = i_cmd_valid & reg_cmd_chk;
    assign w_cmd_err = i_cmd_perr | reg_cmd_bad;
    assign w_tx_vld  = i_tx_valid & reg_tx_chk;
    assign w_tx_err  = i_tx_perr | reg_word_bad;
    // One event for each wrong word.
    assign w_cmd_ev  = w_cmd_vld & reg_cmd_bad;
    assign w_tx_ev   = w_tx_vld & reg_word_bad;
    // Words that move: received, transmitted, response, command.
    assign w_step    = {(o_rx_valid & i_rx_ready), (w_tx_vld & o_tx_ready),
                        (o_resp_valid & i_resp_ready), o_cmd_ready};

    // Sequence count of the engine side of each queue. A clear of the queue sets it to 0.
    for (genvar gc = 0; gc < 4; gc++) begin : gen_cnt
      always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_word_cnt
        if (!i_rst_n_core)
          reg_word_cnt[gc] <= '0;
        else
          reg_word_cnt[gc] <= i_que_clr[gc] ? '0 :
                              (w_step[gc] ? (reg_word_cnt[gc] + 1'b1) : reg_word_cnt[gc]);
      end
    end

    // Check of the two words at the queue outputs, and the event with the number of the queue.
    always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_code_chk
      if (!i_rst_n_core) begin
        reg_cmd_chk  <= 1'b0;
        reg_cmd_bad  <= 1'b0;
        reg_tx_chk   <= 1'b0;
        reg_word_bad <= 1'b0;
        reg_cmd_dly  <= 1'b0;
        reg_tx_dly   <= 1'b0;
        reg_ev_crc   <= 1'b0;
        reg_ev_tx    <= 1'b0;
        reg_inj_used <= 1'b0;
      end else begin
        reg_cmd_chk  <= i_cmd_valid;
        reg_cmd_bad  <= (i_cmd_code != f_que_crc(3'd0, reg_word_cnt[0], i_cmd_data));
        reg_tx_chk   <= i_tx_valid;
        reg_word_bad <= (i_tx_code != f_que_crc(3'd2, reg_word_cnt[2], i_tx_data));
        reg_cmd_dly  <= w_cmd_ev;
        reg_tx_dly   <= w_tx_ev;
        reg_ev_crc   <= (w_cmd_ev & ~reg_cmd_dly) | (w_tx_ev & ~reg_tx_dly);
        reg_ev_tx    <= ~(w_cmd_ev & ~reg_cmd_dly);
        reg_inj_used <= i_inj_fsm & (reg_inj_used | w_inj_fsm);
      end
    end

    // Codes of the words that the engine writes.
    assign o_rx_code    = f_que_crc(3'd3, reg_word_cnt[3], o_rx_data);
    assign o_resp_code  = f_que_crc(3'd1, reg_word_cnt[1], {4'd0, o_resp_data});
    // Event and queue number: 0 for a command, 2 for a transmit word.
    assign o_ev_que_crc = reg_ev_crc;
    assign o_ev_que_id  = {1'b0, reg_ev_tx, 1'b0};

    // Stop by the watchdog. A response that waits for space in its queue is given up, because the
    // space may never come.
    assign w_sfty_stop  = i_sfty_stop & o_cmd_active;
    assign w_resp_drop  = w_sfty_stop & (reg_fsm_cmd_current_state == ENUM_ST_CMD_RESP);
    // Injected state error, once for each injection and only while no command runs.
    assign w_inj_fsm    = i_inj_fsm & ~reg_inj_used &
                          (reg_fsm_cmd_current_state == ENUM_ST_CMD_IDLE);
    // Levels for the watchdog: a command or a recovery runs; the engine waits for software.
    assign o_cmd_active = (reg_fsm_cmd_current_state != ENUM_ST_CMD_IDLE) &
                          (reg_fsm_cmd_current_state != ENUM_ST_CMD_HALT);
    // The engine waits for a transmit word, for receive space or for response space.
    assign o_que_wait   = ((reg_fsm_cmd_current_state == ENUM_ST_CMD_WRITE) & ~reg_byte_act &
                           ~w_tx_vld) | (reg_rx_pend & ~i_rx_ready) |
                          ((reg_fsm_cmd_current_state == ENUM_ST_CMD_RESP) & ~i_resp_ready);
  end else begin : gen_no_crc
    logic w_unused_crc;

    // Without the safety build the words are used as they come and the ports have no use.
    assign w_unused_crc = ^{i_cmd_code, i_tx_code, i_que_clr, i_sfty_stop, i_inj_fsm};
    assign w_cmd_vld    = i_cmd_valid;
    assign w_cmd_err    = i_cmd_perr;
    assign w_tx_vld     = i_tx_valid;
    assign w_tx_err     = i_tx_perr;
    assign o_rx_code    = '0;
    assign o_resp_code  = '0;
    assign o_ev_que_crc = 1'b0;
    assign o_ev_que_id  = '0;
    assign w_sfty_stop  = 1'b0;
    assign w_resp_drop  = 1'b0;
    assign w_inj_fsm    = 1'b0;
    assign o_cmd_active = 1'b0;
    assign o_que_wait   = 1'b0;
  end

  // Mode decode. Requests of software are masked in the cycle of their done pulse, because the
  // register bit falls one cycle later.
  assign w_speed       = speed_type_def'(i_cfg_speed);
  assign w_ufm         = (PARA_EN_UFM != '0) & (w_speed == ENUM_SPEED_UFM);
  assign w_abort       = i_act_abort & ~reg_done_abort;
  assign w_resume      = i_act_resume & ~reg_done_resume;
  assign w_recover_req = i_cfg_run & ((i_act_recover & ~reg_done_recover) |
                                      (i_act_rec_low & ~reg_done_rec_low));

  // Command check in the LOAD state: Ultra Fast-mode has no read and no High-speed, a block count
  // needs a read, and all commands of a frame have the same High-speed bit. The check is done in
  // the cycle before, when the command waits at the queue. A clear of the queue in the LOAD cycle
  // takes the command away; then nothing is loaded and the engine goes back to IDLE.
  assign w_st_load   = (reg_fsm_cmd_current_state == ENUM_ST_CMD_LOAD);
  assign w_load      = w_st_load & w_cmd_vld & ~w_bus_err;
  assign w_cmd_legal = ~(w_ufm & (i_cmd_data[0] | i_cmd_data[14])) &
                       ~(i_cmd_data[14] & (PARA_EN_HS == '0)) & ~(i_cmd_data[15] & ~i_cmd_data[0]) &
                       ~(reg_frame & (i_cmd_data[14] != reg_hs_on));
  // A command is taken only when it is also free of parity errors.
  assign w_cmd_good  = reg_cmd_legal & ~w_cmd_err;

  // Frame control: a new frame may need the START byte and the High-speed code first.
  assign w_frame_new = (reg_fsm_cmd_current_state == ENUM_ST_CMD_START) & ~reg_frame & ~reg_bit_sent;
  assign w_need_code = reg_need_stb | reg_need_hs;

  // Address steps: a 10-bit read sends the write address, then a repeated START and the read byte.
  always_comb begin : p_com_addr_last
    w_addr_last = 1'b1;
    casez ({reg_addr10, reg_rnw})
      2'b0?:   w_addr_last = 1'b1;
      2'b10:   w_addr_last = (reg_addr_ph == ENUM_PH_SECOND);
      default: w_addr_last = (reg_addr_ph == ENUM_PH_READ);
    endcase
  end

  // Byte decode: bytes that this controller sends, bytes that it receives, and the end of the
  // eight data bits and of the acknowledge bit. The direction is registered; a byte starts one
  // cycle after the state at the earliest.
  assign w_byte_tx   = (reg_fsm_cmd_current_state == ENUM_ST_CMD_CODE) |
                       (reg_fsm_cmd_current_state == ENUM_ST_CMD_ADDR) |
                       (reg_fsm_cmd_current_state == ENUM_ST_CMD_WRITE) |
                       ((reg_fsm_cmd_current_state == ENUM_ST_CMD_PEC) & ~reg_rnw);
  // States in which the controller receives a byte.
  assign w_byte_rx   = (reg_fsm_cmd_current_state == ENUM_ST_CMD_READ) |
                       ((reg_fsm_cmd_current_state == ENUM_ST_CMD_PEC) & reg_rnw);
  // Steps of a byte: eight data bits, then the acknowledge.
  assign w_ack_step  = (reg_bit_idx == LPARA_ACK_BIT[3:0]);
  assign w_bit_step  = i_bit_done & reg_byte_act & ~reg_ack_step;
  assign w_byte_done = i_bit_done & reg_byte_act & reg_ack_step;
  assign w_nack_inj  = reg_nack_inj;
  assign w_inj_state = i_inj_nack & (reg_fsm_cmd_current_state != ENUM_ST_CMD_CODE) & reg_state_tx;
  assign w_ack       = w_ufm | ~(i_bit_rdata | w_nack_inj);
  assign w_addr_step = (reg_fsm_cmd_current_state == ENUM_ST_CMD_ADDR) & w_byte_done & w_ack &
                       ~w_addr_last;

  // Transmit data: the byte of the word that is selected by the byte count. A word with a parity
  // error is not sent.
  always_comb begin : p_com_tx_byte
    w_tx_byte = i_tx_data[7:0];
    case (reg_moved[1:0])
      2'd1:    w_tx_byte = i_tx_data[15:8];
      2'd2:    w_tx_byte = i_tx_data[23:16];
      2'd3:    w_tx_byte = i_tx_data[31:24];
      default: w_tx_byte = i_tx_data[7:0];
    endcase
  end

  // Next byte and whether it can start. The write data wait for the transmit queue.
  always_comb begin : p_com_byte_nxt
    w_byte_nxt   = 8'h00;
    w_byte_avail = 1'b0;
    case (reg_fsm_cmd_current_state)
      ENUM_ST_CMD_CODE: begin
        w_byte_nxt   = reg_need_stb ? LPARA_START_BYTE[7:0] : {5'b00001, i_cfg_hs_code};
        w_byte_avail = 1'b1;
      end
      ENUM_ST_CMD_ADDR: begin
        w_byte_avail = ~reg_sr_pend;
        casez ({reg_addr10, (reg_addr_ph == ENUM_PH_SECOND)})
          2'b0?:   w_byte_nxt = {reg_addr[6:0], reg_rnw};
          2'b11:   w_byte_nxt = reg_addr[7:0];
          default: w_byte_nxt = {5'b11110, reg_addr[9:8], (reg_addr_ph == ENUM_PH_READ)};
        endcase
      end
      ENUM_ST_CMD_WRITE: begin
        w_byte_nxt   = w_tx_byte;
        w_byte_avail = w_tx_vld & ~w_tx_err & ~w_abort;
      end
      ENUM_ST_CMD_READ: w_byte_avail = 1'b1;
      ENUM_ST_CMD_PEC: begin
        w_byte_nxt   = reg_crc ^ {7'd0, i_inj_pec};
        w_byte_avail = w_pec_run;
      end
      default: w_byte_avail = 1'b0;
    endcase
  end

  // Byte start and the reasons that end a write or a read early. A byte of a transmit word starts
  // only while the word is still there, because a clear of the queue can take it away.
  assign w_byte_load = ~reg_byte_act & reg_byte_rdy & ~w_wr_quit & ~w_bus_err &
                       ((reg_fsm_cmd_current_state != ENUM_ST_CMD_WRITE) | w_tx_vld);
  assign w_last      = reg_last;
  // A transmit word with a wrong parity is not sent.
  assign w_tx_bad    = (reg_fsm_cmd_current_state == ENUM_ST_CMD_WRITE) & ~reg_byte_act &
                       w_tx_vld & w_tx_err;
  // A write ends early after an abort or a wrong word.
  assign w_wr_quit   = (reg_fsm_cmd_current_state == ENUM_ST_CMD_WRITE) & ~reg_byte_act &
                       (w_abort | reg_tx_bad);
  // The checksum byte follows only a transfer without an error.
  assign w_pec_run   = reg_pec & ~w_err_any;

  // Received byte. The block count is checked before its acknowledge; its upper seven bits are
  // compared before the last bit arrives.
  assign w_rx_byte      = {reg_shift[6:0], i_bit_rdata};
  assign w_blk_first    = reg_blk & (reg_moved == '0);
  assign w_blk_bad      = reg_blk_first & ((reg_cnt_zero & ~i_bit_rdata) |
                                           (~reg_len_big & (reg_cnt_more | (reg_cnt_same &
                                                                            i_bit_rdata & ~reg_len[0]))));
  // A word goes to the queue when it is full or when the byte is the last one.
  assign w_rx_full_word = (reg_moved[1:0] == 2'd3) | (w_last & ~w_blk_first) | w_err_any |
                          (w_abort & ~w_blk_bad);
  // An abort also ends the wait for space in the receive queue.
  assign w_rx_quit      = reg_rx_pend & w_abort & ~i_rx_ready;

  // Acknowledge of a received byte: refused for the last byte, a wrong block count and an abort.
  // With a checksum the last data byte is acknowledged, because the checksum byte follows.
  assign w_nack_rx = (reg_fsm_cmd_current_state == ENUM_ST_CMD_PEC) | w_err_any | reg_rx_end | reg_rx_drop |
                     (w_last & ~w_blk_first & ~reg_pec);

  // Checksum input: the sent bit, or the received bit.
  assign w_crc_in  = reg_state_tx ? reg_shift[7] : i_bit_rdata;
  // The checksum covers all bytes but the START byte and the controller code.
  assign w_crc_en  = w_bit_step & (reg_fsm_cmd_current_state != ENUM_ST_CMD_CODE) &
                     (reg_fsm_cmd_current_state != ENUM_ST_CMD_PEC);
  // Next checksum value.
  assign w_crc_nxt = f_crc_step(reg_crc, w_crc_in);

  // Repeats: only the first command of a frame, only without a moved data byte.
  assign w_err_any    = reg_err_any;
  assign w_bus_err    = (i_bit_err != '0) | w_sfty_stop;
  assign w_retry_nack = (reg_err == ENUM_ERR_ADDR) & reg_first & (reg_rty_nack != '0) & ~w_abort;
  assign w_retry_arb  = i_bit_err[0] & ~(|i_bit_err[3:1]) & reg_retry_ok & ~w_abort & ~w_sfty_stop;
  // A command without an acknowledge may be passed over when software allows it.
  assign w_nack_go    = (reg_err == ENUM_ERR_ADDR) & i_cfg_nack_go & (reg_rnw | (reg_len == '0));

  // STOP control: a frame ends with a STOP when the command asks for it, after an error, and when
  // software ends an open frame. Otherwise the STOP state lasts one cycle.
  assign w_close     = reg_frame & (w_abort | ~i_cfg_run | w_recover_req);
  assign w_stop_req  = reg_stop | w_err_any | ~reg_cmd_act;
  assign w_stop_done = i_bit_done | ~w_stop_req;

  // Recovery result: both lines are high, or they are not high about 3 us after the STOP.
  assign w_recover_ok  = (reg_rec_step == ENUM_REC_CHECK) & reg_lines_high;
  assign w_recover_end = w_recover_ok | ((reg_rec_step == ENUM_REC_CHECK) & i_tick &
                                         (reg_rec_cnt == 4'd3));

  // Error of the command itself. Errors in one cycle follow the order of section 10.4.
  always_comb begin : p_com_err_own
    w_own_nxt = ENUM_ERR_NONE;
    w_own_set = 1'b0;
    casez ({(w_st_load & w_cmd_vld & w_cmd_err),
            (w_st_load & w_cmd_vld & ~reg_cmd_legal), w_wr_quit,
            (w_byte_done & w_abort & (reg_fsm_cmd_current_state != ENUM_ST_CMD_CODE)),
            (w_byte_done & reg_state_tx), (w_byte_done & reg_state_rx),
            (w_bit_step & reg_bit_last & reg_state_rx)})
      7'b1??????: begin
        w_own_nxt = ENUM_ERR_PAR;
        w_own_set = 1'b1;
      end
      7'b01?????: begin
        w_own_nxt = ENUM_ERR_CMD;
        w_own_set = 1'b1;
      end
      7'b001????: begin
        w_own_nxt = w_abort ? ENUM_ERR_ABORT : ENUM_ERR_PAR;
        w_own_set = 1'b1;
      end
      7'b0001???: begin
        w_own_nxt = ENUM_ERR_ABORT;
        w_own_set = 1'b1;
      end
      7'b00001??: begin
        w_own_nxt = (reg_fsm_cmd_current_state == ENUM_ST_CMD_ADDR) ? ENUM_ERR_ADDR : ENUM_ERR_DATA;
        w_own_set = ~w_ack & (reg_fsm_cmd_current_state != ENUM_ST_CMD_CODE);
      end
      7'b000001?: w_own_set = 1'b0;
      7'b0000001: begin
        w_own_nxt = (reg_fsm_cmd_current_state == ENUM_ST_CMD_PEC) ? ENUM_ERR_PEC : ENUM_ERR_BLK;
        w_own_set = (reg_fsm_cmd_current_state == ENUM_ST_CMD_PEC) ? (~reg_crc_same | (i_bit_rdata != reg_crc[0]))
                                                                   : w_blk_bad;
      end
      default: w_own_set = 1'b0;
    endcase
  end

  // Error code of the response: an error of the bus comes before one of the command. The first
  // error of a command stays.
  always_comb begin : p_com_err
    w_err_nxt = w_own_nxt;
    w_err_set = w_own_set;
    casez ({w_sfty_stop, i_bit_err[1], i_bit_err[2], i_bit_err[0], i_bit_err[3]})
      5'b1????: begin
        w_err_nxt = ENUM_ERR_SFTY;
        w_err_set = 1'b1;
      end
      5'b01???: begin
        w_err_nxt = ENUM_ERR_LOW;
        w_err_set = 1'b1;
      end
      5'b001??: begin
        w_err_nxt = ENUM_ERR_EXT;
        w_err_set = 1'b1;
      end
      5'b0001?: begin
        w_err_nxt = ENUM_ERR_ARB;
        w_err_set = ~w_retry_arb;
      end
      5'b00001: begin
        w_err_nxt = w_abort ? ENUM_ERR_ABORT : ENUM_ERR_STUCK;
        w_err_set = 1'b1;
      end
      default: begin
        w_err_nxt = w_own_nxt;
        w_err_set = w_own_set;
      end
    endcase
  end

  // Next state. A bus error has priority: the bit engine has already released both lines.
  always_comb begin : p_com_fsm_nxt
    w_fsm_cmd_nxt_state = reg_fsm_cmd_current_state;
    if (w_bus_err) begin
      casez ({((reg_fsm_cmd_current_state == ENUM_ST_CMD_RECOV) | w_resp_drop), reg_cmd_act,
              w_retry_arb})
        3'b1??:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_HALT;
        3'b011:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_START;
        3'b010:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_RESP;
        default: w_fsm_cmd_nxt_state = ENUM_ST_CMD_HALT;
      endcase
    end else begin
      case (reg_fsm_cmd_current_state)
        ENUM_ST_CMD_IDLE: begin
          casez ({w_inj_fsm, w_close, w_recover_req, (w_cmd_vld & i_cfg_run & ~w_abort)})
            4'b1???: w_fsm_cmd_nxt_state = cmd_state_type_def'(LPARA_BAD_STATE[3:0]);
            4'b01??: w_fsm_cmd_nxt_state = ENUM_ST_CMD_STOP;
            4'b001?: w_fsm_cmd_nxt_state = ENUM_ST_CMD_RECOV;
            4'b0001: w_fsm_cmd_nxt_state = ENUM_ST_CMD_LOAD;
            default: w_fsm_cmd_nxt_state = ENUM_ST_CMD_IDLE;
          endcase
        end
        ENUM_ST_CMD_LOAD: begin
          casez ({w_cmd_vld, w_cmd_good, reg_frame})
            3'b0??:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_IDLE;
            3'b11?:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_START;
            3'b101:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_STOP;
            default: w_fsm_cmd_nxt_state = ENUM_ST_CMD_RESP;
          endcase
        end
        ENUM_ST_CMD_START: begin
          if (i_bit_done)
            w_fsm_cmd_nxt_state = w_need_code ? ENUM_ST_CMD_CODE : ENUM_ST_CMD_ADDR;
        end
        ENUM_ST_CMD_CODE: begin
          if (w_byte_done)
            w_fsm_cmd_nxt_state = ENUM_ST_CMD_START;
        end
        ENUM_ST_CMD_ADDR: begin
          casez ({w_byte_done, (~w_ack | w_abort), w_addr_last, reg_len_zero, reg_rnw})
            5'b11???: w_fsm_cmd_nxt_state = ENUM_ST_CMD_STOP;
            5'b1011?: w_fsm_cmd_nxt_state = ENUM_ST_CMD_STOP;
            5'b10100: w_fsm_cmd_nxt_state = ENUM_ST_CMD_WRITE;
            5'b10101: w_fsm_cmd_nxt_state = ENUM_ST_CMD_READ;
            default:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_ADDR;
          endcase
        end
        ENUM_ST_CMD_WRITE: begin
          if (w_wr_quit || (w_byte_done && (w_last || !w_ack || w_abort)))
            w_fsm_cmd_nxt_state = ENUM_ST_CMD_PEC;
        end
        ENUM_ST_CMD_READ: begin
          if (w_byte_done && (reg_nack_rx || (w_last && !w_blk_first)))
            w_fsm_cmd_nxt_state = ENUM_ST_CMD_PEC;
        end
        ENUM_ST_CMD_PEC: begin
          if (w_byte_done || (!w_pec_run && !reg_byte_act))
            w_fsm_cmd_nxt_state = ENUM_ST_CMD_STOP;
        end
        ENUM_ST_CMD_STOP: begin
          casez ({w_stop_done, reg_cmd_act, w_retry_nack})
            3'b111:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_START;
            3'b110:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_RESP;
            3'b10?:  w_fsm_cmd_nxt_state = ENUM_ST_CMD_IDLE;
            default: w_fsm_cmd_nxt_state = ENUM_ST_CMD_STOP;
          endcase
        end
        ENUM_ST_CMD_RESP: begin
          if (i_resp_ready)
            w_fsm_cmd_nxt_state = (w_err_any && !w_nack_go) ? ENUM_ST_CMD_HALT : ENUM_ST_CMD_IDLE;
        end
        ENUM_ST_CMD_HALT: begin
          casez ({w_recover_req, w_resume})
            2'b1?:   w_fsm_cmd_nxt_state = ENUM_ST_CMD_RECOV;
            2'b01:   w_fsm_cmd_nxt_state = ENUM_ST_CMD_IDLE;
            default: w_fsm_cmd_nxt_state = ENUM_ST_CMD_HALT;
          endcase
        end
        ENUM_ST_CMD_RECOV: begin
          if (w_recover_end)
            w_fsm_cmd_nxt_state = (reg_rec_halt || !w_recover_ok) ? ENUM_ST_CMD_HALT
                                                                  : ENUM_ST_CMD_IDLE;
        end
        default: w_fsm_cmd_nxt_state = ENUM_ST_CMD_IDLE;
      endcase
    end
  end

  // Bit request of the state. The acknowledge of a received byte waits until its word is stored.
  always_comb begin : p_com_fsm_out
    w_bit_want = 1'b0;
    w_bit_op   = ENUM_OP_BIT;
    w_bit_data = 1'b1;
    case (reg_fsm_cmd_current_state)
      ENUM_ST_CMD_START: begin
        w_bit_want = 1'b1;
        w_bit_op   = ENUM_OP_START;
      end
      ENUM_ST_CMD_CODE, ENUM_ST_CMD_ADDR, ENUM_ST_CMD_WRITE, ENUM_ST_CMD_READ, ENUM_ST_CMD_PEC: begin
        casez ({reg_byte_act, reg_state_tx, w_ack_step})
          3'b0??: begin
            w_bit_want = reg_sr_pend;
            w_bit_op   = ENUM_OP_START;
          end
          3'b110: begin
            w_bit_want = 1'b1;
            w_bit_op   = ENUM_OP_BIT;
            w_bit_data = reg_shift[7];
          end
          3'b101: begin
            w_bit_want = ~reg_rx_pend;
            w_bit_op   = ENUM_OP_BIT;
            w_bit_data = w_nack_rx;
          end
          default: begin
            w_bit_want = 1'b1;
            w_bit_op   = ENUM_OP_RECV;
          end
        endcase
      end
      ENUM_ST_CMD_STOP: begin
        w_bit_want = w_stop_req;
        w_bit_op   = ENUM_OP_STOP;
      end
      ENUM_ST_CMD_RECOV: begin
        w_bit_want = (reg_rec_step != ENUM_REC_CHECK);
        casez ({(reg_rec_step == ENUM_REC_STOP), reg_rec_low})
          2'b1?:   w_bit_op = ENUM_OP_STOP;
          2'b01:   w_bit_op = ENUM_OP_LOW;
          default: w_bit_op = ENUM_OP_PULSE;
        endcase
      end
      default: w_bit_want = 1'b0;
    endcase
  end

  // Current state register, reset to IDLE.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_fsm_cmd
    if (!i_rst_n_core)
      reg_fsm_cmd_current_state <= ENUM_ST_CMD_IDLE;
    else
      reg_fsm_cmd_current_state <= w_fsm_cmd_nxt_state;
  end

  // Command check, injected refusal, direction and value of the byte and state of the lines, one
  // cycle before their use. The state cannot change while a byte is ready and not loaded.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_check
    if (!i_rst_n_core) begin
      reg_cmd_legal <= 1'b0;
      reg_nack_inj  <= 1'b0;
      reg_state_tx  <= 1'b0;
      reg_state_rx  <= 1'b0;
      reg_byte_nxt  <= '0;
      reg_byte_rdy  <= 1'b0;
      reg_retry_ok  <= 1'b0;
      reg_lines_high <= 1'b0;
      reg_len_big <= 1'b0;
      reg_last <= 1'b0;
      reg_len_zero <= 1'b0;
      reg_tx_bad <= 1'b0;
      reg_blk_first <= 1'b0;
      reg_cnt_zero <= 1'b0;
      reg_cnt_more <= 1'b0;
      reg_cnt_same <= 1'b0;
      reg_crc_same <= 1'b0;
      reg_bit_last <= 1'b0;
      reg_ack_step <= 1'b0;
    end else begin
      reg_cmd_legal <= w_cmd_legal;
      reg_nack_inj  <= w_inj_state;
      reg_state_tx  <= w_byte_tx;
      reg_state_rx  <= w_byte_rx;
      reg_byte_nxt  <= w_byte_nxt;
      reg_retry_ok  <= reg_cmd_act & reg_first & (reg_moved == '0) & (reg_rty_arb != '0);
      reg_byte_rdy  <= w_byte_avail & ~reg_byte_act & ~w_bus_err;
      reg_lines_high <= i_scl_flt & i_sda_flt;
      reg_len_big <= (reg_len[15:8] != '0);
      reg_last <= (reg_len == 16'd1);
      reg_len_zero <= (reg_len == '0);
      reg_tx_bad <= w_tx_bad;
      reg_blk_first <= w_blk_first;
      reg_cnt_zero <= (reg_shift[6:0] == '0);
      reg_cnt_more <= (reg_shift[6:0] > reg_len[7:1]);
      reg_cnt_same <= (reg_shift[6:0] == reg_len[7:1]);
      reg_crc_same <= (reg_shift[6:0] == reg_crc[7:1]);
      reg_bit_last <= (reg_bit_idx == 4'd7);
      reg_ack_step <= (reg_bit_idx == LPARA_ACK_BIT[3:0]);
    end
  end

  // Command register, loaded in the LOAD state. The active flag stays until the response is stored.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_cmd
    if (!i_rst_n_core) begin
      reg_cmd_act <= 1'b0;
      reg_rnw     <= 1'b0;
      reg_addr    <= '0;
      reg_addr10  <= 1'b0;
      reg_stop    <= 1'b0;
      reg_pec     <= 1'b0;
      reg_cmd_hs  <= 1'b0;
      reg_blk     <= 1'b0;
    end else begin
      casez ({w_load, ((o_resp_valid & i_resp_ready) | w_resp_drop)})
        2'b1?: begin
          reg_cmd_act <= 1'b1;
          reg_rnw     <= i_cmd_data[0];
          reg_addr    <= i_cmd_data[10:1];
          reg_addr10  <= i_cmd_data[11];
          reg_stop    <= i_cmd_data[12];
          reg_pec     <= i_cmd_data[13];
          reg_cmd_hs  <= i_cmd_data[14];
          reg_blk     <= i_cmd_data[15];
        end
        2'b01:   reg_cmd_act <= 1'b0;
        default: reg_cmd_act <= reg_cmd_act;
      endcase
    end
  end

  // Remaining length. The block count replaces it after the first byte of a block read.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_len
    if (!i_rst_n_core) begin
      reg_len <= '0;
    end else begin
      casez ({w_load, (w_byte_done & (reg_fsm_cmd_current_state == ENUM_ST_CMD_READ) & w_blk_first),
              (w_byte_done & (reg_fsm_cmd_current_state == ENUM_ST_CMD_READ)),
              (w_byte_done & (reg_fsm_cmd_current_state == ENUM_ST_CMD_WRITE) & w_ack)})
        4'b1???: reg_len <= i_cmd_data[31:16];
        4'b01??: reg_len <= {8'd0, reg_shift};
        4'b001?: reg_len <= reg_len - 1'b1;
        4'b0001: reg_len <= reg_len - 1'b1;
        default: reg_len <= reg_len;
      endcase
    end
  end

  // Moved bytes of the command. The lowest two bits select the byte of the word. A word that could
  // not be stored because of an abort is not counted.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_moved
    if (!i_rst_n_core) begin
      reg_moved <= '0;
    end else begin
      casez ({w_load, (w_byte_done & (reg_fsm_cmd_current_state == ENUM_ST_CMD_READ)), reg_rx_drop,
              (reg_err == ENUM_ERR_BLK),
              (w_byte_done & (reg_fsm_cmd_current_state == ENUM_ST_CMD_WRITE) & w_ack)})
        5'b1????: reg_moved <= '0;
        5'b011??: reg_moved <= {reg_moved[15:2], 2'd0};
        5'b0100?: reg_moved <= reg_moved + 1'b1;
        5'b00??1: reg_moved <= reg_moved + 1'b1;
        default:  reg_moved <= reg_moved;
      endcase
    end
  end

  // Frame flags: open frame, first command of the frame, and High-speed timing after the code.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_frame
    if (!i_rst_n_core) begin
      reg_frame <= 1'b0;
      reg_first <= 1'b0;
      reg_hs_on <= 1'b0;
    end else begin
      casez ({(w_bus_err | ((reg_fsm_cmd_current_state == ENUM_ST_CMD_STOP) & i_bit_done)),
              ((reg_fsm_cmd_current_state == ENUM_ST_CMD_START) & i_bit_done),
              ((reg_fsm_cmd_current_state == ENUM_ST_CMD_CODE) & w_byte_done & ~reg_need_stb), w_load})
        4'b1???: begin
          reg_frame <= 1'b0;
          reg_hs_on <= 1'b0;
        end
        4'b01??: reg_frame <= 1'b1;
        4'b001?: reg_hs_on <= 1'b1;
        4'b0001: reg_first <= ~reg_frame;
        default: reg_frame <= reg_frame;
      endcase
    end
  end

  // Bytes before the address: the START byte, then the High-speed code. They are due once for
  // each frame.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_code
    if (!i_rst_n_core) begin
      reg_need_stb <= 1'b0;
      reg_need_hs  <= 1'b0;
    end else begin
      casez ({w_frame_new, ((reg_fsm_cmd_current_state == ENUM_ST_CMD_CODE) & w_byte_done),
              reg_need_stb})
        3'b1??: begin
          reg_need_stb <= i_cfg_start_byte;
          reg_need_hs  <= (PARA_EN_HS != '0) & reg_cmd_hs;
        end
        3'b011:  reg_need_stb <= 1'b0;
        3'b010:  reg_need_hs  <= 1'b0;
        default: reg_need_stb <= reg_need_stb;
      endcase
    end
  end

  // Repeat counters: loaded with the command, one step for each repeat.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_retry
    if (!i_rst_n_core) begin
      reg_rty_nack <= '0;
      reg_rty_arb  <= '0;
    end else begin
      casez ({w_load, w_retry_arb,
              ((reg_fsm_cmd_current_state == ENUM_ST_CMD_STOP) & i_bit_done & w_retry_nack)})
        3'b1??: begin
          reg_rty_nack <= i_cfg_retry_nack;
          reg_rty_arb  <= i_cfg_retry_arb;
        end
        3'b01?:  reg_rty_arb  <= reg_rty_arb - 1'b1;
        3'b001:  reg_rty_nack <= reg_rty_nack - 1'b1;
        default: reg_rty_arb  <= reg_rty_arb;
      endcase
    end
  end

  // Address step and the repeated START inside a 10-bit read.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_addr_ph
    if (!i_rst_n_core) begin
      reg_addr_ph <= ENUM_PH_FIRST;
      reg_sr_pend <= 1'b0;
    end else begin
      casez ({(w_bus_err | (reg_fsm_cmd_current_state == ENUM_ST_CMD_START)), w_addr_step,
              (reg_sr_pend & i_bit_done)})
        3'b1??: begin
          reg_addr_ph <= ENUM_PH_FIRST;
          reg_sr_pend <= 1'b0;
        end
        3'b01?: begin
          reg_addr_ph <= (reg_addr_ph == ENUM_PH_FIRST) ? ENUM_PH_SECOND : ENUM_PH_READ;
          reg_sr_pend <= (reg_addr_ph == ENUM_PH_SECOND);
        end
        3'b001:  reg_sr_pend <= 1'b0;
        default: reg_sr_pend <= reg_sr_pend;
      endcase
    end
  end

  // Byte engine: loads a byte, shifts one bit for each finished bit operation and counts to the
  // acknowledge bit.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_byte
    if (!i_rst_n_core) begin
      reg_byte_act <= 1'b0;
      reg_bit_idx  <= '0;
      reg_shift    <= '0;
    end else begin
      casez ({(w_bus_err | w_byte_done), w_byte_load, w_bit_step})
        3'b1??: begin
          reg_byte_act <= 1'b0;
          reg_bit_idx  <= '0;
        end
        3'b01?: begin
          reg_byte_act <= 1'b1;
          reg_shift    <= reg_byte_nxt;
        end
        3'b001: begin
          reg_bit_idx <= reg_bit_idx + 1'b1;
          reg_shift   <= w_rx_byte;
        end
        default: reg_byte_act <= reg_byte_act;
      endcase
    end
  end

  // Bit request flag: 1 while an operation runs in the bit engine.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_bit_sent
    if (!i_rst_n_core)
      reg_bit_sent <= 1'b0;
    else if (w_bus_err || i_bit_done)
      reg_bit_sent <= 1'b0;
    else if (o_bit_valid && i_bit_ready)
      reg_bit_sent <= 1'b1;
  end

  // Receive word: the bytes are collected and offered to the queue. The first byte of a word
  // clears the other bytes.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_rx_word
    if (!i_rst_n_core) begin
      reg_rx_word <= '0;
    end else if (w_bit_step && reg_bit_last &&
                 (reg_fsm_cmd_current_state == ENUM_ST_CMD_READ)) begin
      case (reg_moved[1:0])
        2'd1:    reg_rx_word <= {16'd0, w_rx_byte, reg_rx_word[7:0]};
        2'd2:    reg_rx_word <= {8'd0, w_rx_byte, reg_rx_word[15:0]};
        2'd3:    reg_rx_word <= {w_rx_byte, reg_rx_word[23:0]};
        default: reg_rx_word <= {24'd0, w_rx_byte};
      endcase
    end
  end

  // Receive word flags: pending store, a word dropped by an abort, and the sent acknowledge value.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_rx_flag
    if (!i_rst_n_core) begin
      reg_rx_pend <= 1'b0;
      reg_rx_drop <= 1'b0;
      reg_nack_rx <= 1'b0;
      reg_rx_end  <= 1'b0;
    end else begin
      reg_rx_end  <= (w_bit_step & reg_bit_last) ? w_abort : reg_rx_end;
      reg_nack_rx <= (o_bit_valid & i_bit_ready) ? w_bit_data : reg_nack_rx;
      casez ({(w_bus_err | w_load), w_rx_quit, (reg_rx_pend & i_rx_ready),
              (w_bit_step & reg_bit_last & w_rx_full_word &
               (reg_fsm_cmd_current_state == ENUM_ST_CMD_READ))})
        4'b1???: begin
          reg_rx_pend <= 1'b0;
          reg_rx_drop <= 1'b0;
        end
        4'b01??: begin
          reg_rx_pend <= 1'b0;
          reg_rx_drop <= 1'b1;
        end
        4'b001?: reg_rx_pend <= 1'b0;
        4'b0001: reg_rx_pend <= 1'b1;
        default: reg_rx_pend <= reg_rx_pend;
      endcase
    end
  end

  // Checksum over all bytes since the first START of the frame, without the START byte and the
  // High-speed code.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_crc
    if (!i_rst_n_core)
      reg_crc <= '0;
    else if (w_frame_new)
      reg_crc <= '0;
    else if (w_crc_en)
      reg_crc <= w_crc_nxt;
  end

  // Error code: cleared with a new command and before a repeat; the first error stays.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_err
    if (!i_rst_n_core) begin
      reg_err     <= ENUM_ERR_NONE;
      reg_err_any <= 1'b0;
    end else begin
      casez ({(w_err_set & (w_load | ~w_err_any)), (w_load | (w_frame_new & ~reg_bit_sent))})
        2'b1?: begin
          reg_err     <= w_err_nxt;
          reg_err_any <= 1'b1;
        end
        2'b01: begin
          reg_err     <= ENUM_ERR_NONE;
          reg_err_any <= 1'b0;
        end
        default: reg_err_any <= reg_err_any;
      endcase
    end
  end

  // Command number: counts the responses while the controller is on.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_seq
    if (!i_rst_n_core)
      reg_seq <= '0;
    else if (!i_cfg_run && !o_ctrl_active)
      reg_seq <= '0;
    else if (o_resp_valid && i_resp_ready)
      reg_seq <= reg_seq + 1'b1;
  end

  // Recovery steps. The counter holds the pulses, and then the ticks of the look at the lines.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_rec
    if (!i_rst_n_core) begin
      reg_rec_step <= ENUM_REC_DRIVE;
      reg_rec_cnt  <= '0;
      reg_rec_low  <= 1'b0;
      reg_rec_halt <= 1'b0;
    end else begin
      casez ({(reg_fsm_cmd_current_state != ENUM_ST_CMD_RECOV), reg_rec_step, i_bit_done,
              (reg_rec_low | i_bit_rdata | (reg_rec_cnt == (LPARA_REC_PULSES[3:0] - 1'b1))), i_tick})
        6'b1?????: begin
          reg_rec_step <= ENUM_REC_DRIVE;
          reg_rec_cnt  <= '0;
          reg_rec_low  <= ~(i_act_recover & ~reg_done_recover);
          reg_rec_halt <= (reg_fsm_cmd_current_state == ENUM_ST_CMD_HALT);
        end
        6'b00011?: reg_rec_step <= ENUM_REC_STOP;
        6'b00010?: reg_rec_cnt  <= reg_rec_cnt + 1'b1;
        6'b0011??: begin
          reg_rec_step <= ENUM_REC_CHECK;
          reg_rec_cnt  <= '0;
        end
        6'b010??1: reg_rec_cnt  <= reg_rec_cnt + 1'b1;
        default:   reg_rec_step <= reg_rec_step;
      endcase
    end
  end

  // Events and done pulses, one cycle each.
  always_ff @(posedge i_clk_core, negedge i_rst_n_core) begin : p_ff_event
    if (!i_rst_n_core) begin
      reg_done_abort   <= 1'b0;
      reg_done_resume  <= 1'b0;
      reg_done_recover <= 1'b0;
      reg_done_rec_low <= 1'b0;
      reg_ev_resp_err  <= 1'b0;
      reg_ev_arb_lost  <= 1'b0;
      reg_ev_low_to    <= 1'b0;
      reg_ev_ext_to    <= 1'b0;
      reg_ev_rec_done  <= 1'b0;
      reg_ev_rec_fail  <= 1'b0;
      reg_fsm_err      <= 1'b0;
    end else begin
      reg_done_abort   <= w_abort & ((reg_fsm_cmd_current_state == ENUM_ST_CMD_HALT) |
                          ((reg_fsm_cmd_current_state == ENUM_ST_CMD_IDLE) & ~reg_frame));
      reg_done_resume  <= w_resume & ~w_recover_req & (reg_fsm_cmd_current_state != ENUM_ST_CMD_RECOV);
      reg_done_recover <= (reg_fsm_cmd_current_state == ENUM_ST_CMD_RECOV) & ~reg_rec_low &
                          (w_recover_end | w_bus_err);
      reg_done_rec_low <= (reg_fsm_cmd_current_state == ENUM_ST_CMD_RECOV) & reg_rec_low &
                          (w_recover_end | w_bus_err);
      reg_ev_resp_err  <= o_resp_valid & i_resp_ready & w_err_any;
      reg_ev_arb_lost  <= i_bit_err[0];
      reg_ev_low_to    <= i_bit_err[1];
      reg_ev_ext_to    <= i_bit_err[2];
      reg_ev_rec_done  <= (reg_fsm_cmd_current_state == ENUM_ST_CMD_RECOV) & w_recover_ok & ~w_bus_err;
      reg_ev_rec_fail  <= (reg_fsm_cmd_current_state == ENUM_ST_CMD_RECOV) &
                          (w_bus_err | (w_recover_end & ~w_recover_ok));
      reg_fsm_err      <= (reg_fsm_cmd_current_state > ENUM_ST_CMD_RECOV);
    end
  end

  // Queue handshakes. A transmit word is taken with its last used byte.
  assign o_cmd_ready  = w_load;
  assign o_tx_ready   = (reg_fsm_cmd_current_state == ENUM_ST_CMD_WRITE) & w_byte_load &
                        ((reg_moved[1:0] == 2'd3) | w_last);
  // Receive word and response.
  assign o_rx_valid   = reg_rx_pend;
  assign o_rx_data    = reg_rx_word;
  assign o_resp_valid = (reg_fsm_cmd_current_state == ENUM_ST_CMD_RESP) & ~w_bus_err;
  assign o_resp_data  = {reg_moved, reg_seq, reg_err};

  // Bit request outputs.
  assign o_bit_valid   = w_bit_want & ~reg_bit_sent & ~w_bus_err;
  assign o_bit_op      = w_bit_op;
  assign o_bit_data    = w_bit_data;
  assign o_bit_hs      = reg_hs_on;
  assign o_bit_cancel  = w_abort & (reg_fsm_cmd_current_state == ENUM_ST_CMD_START);
  assign o_bit_inj_arb = i_inj_arb & (reg_fsm_cmd_current_state == ENUM_ST_CMD_ADDR) & ~w_ack_step;

  // Events, done pulses and status.
  assign o_done_abort    = reg_done_abort;
  assign o_done_resume   = reg_done_resume;
  assign o_done_recover  = reg_done_recover;
  assign o_done_rec_low  = reg_done_rec_low;
  assign o_done_inj_arb  = o_bit_inj_arb & i_bit_err[0];
  assign o_done_inj_nack = w_nack_inj & w_byte_done;
  assign o_done_inj_pec  = i_inj_pec & w_byte_load & ~reg_rnw &
                           (reg_fsm_cmd_current_state == ENUM_ST_CMD_PEC);
  // Events, one cycle each.
  assign o_ev_resp_err   = reg_ev_resp_err;
  assign o_ev_arb_lost   = reg_ev_arb_lost;
  assign o_ev_low_to     = reg_ev_low_to;
  assign o_ev_ext_to     = reg_ev_ext_to;
  assign o_ev_rec_done   = reg_ev_rec_done;
  assign o_ev_rec_fail   = reg_ev_rec_fail;
  assign o_fsm_err       = reg_fsm_err;
  assign o_sts_state     = reg_fsm_cmd_current_state;
  assign o_sts_own       = reg_frame;
  assign o_ctrl_active   = reg_frame | ((reg_fsm_cmd_current_state != ENUM_ST_CMD_IDLE) &
                                        (reg_fsm_cmd_current_state != ENUM_ST_CMD_HALT));

endmodule

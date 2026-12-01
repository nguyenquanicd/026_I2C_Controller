//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// Description:
//     - Generates Ultra Fast-mode, push-pull Master-write transactions.
//     - Drives SDA high on every ninth clock; no target ACK is sampled.
//     - Uses the existing programmable Master timing register values.
//     - Separates FSM next-state, state memory, and pad-output logic.
//
// Evolution History:
// -----------------------------------------------------------------------------
// Date         Version    Author           Description
// 2026-11-03   1.0        Phuong Le        Add UFm Master transmit controller.
// 2026-11-05   1.1        Phuong Le        Separate UFm FSM logic and register next values.
//------------------------------------------------------------------------------

module i2c_ufm_ctrl (
    input  logic        clk,
    input  logic        nreset,
    input  logic        ena,
    input  logic        cmd_start,
    input  logic        cmd_stop,
    input  logic        cmd_write,
    input  logic [7:0]  tx_data,
    input  logic [15:0] t_low_cnt,
    input  logic [15:0] t_high_cnt,
    input  logic [15:0] t_hd_sta_cnt,
    input  logic [15:0] t_su_sta_cnt,
    input  logic [15:0] t_hd_dat_cnt,
    input  logic [15:0] t_su_sto_cnt,
    input  logic [15:0] t_buf_cnt,
    output logic        cmd_done,
    output logic        busy,
    output logic        scl_o,
    output logic        sda_o
);

    typedef enum logic [3:0] {
        UF_IDLE,
        UF_START_SETUP,
        UF_START_HOLD,
        UF_LOW_HOLD,
        UF_LOW_SETUP,
        UF_HIGH,
        UF_FINISH,
        UF_STOP_HOLD,
        UF_STOP_LOW,
        UF_STOP_SETUP,
        UF_STOP_RELEASE,
        UF_WAIT_CMD
    } uf_state_t;

    uf_state_t state, next_state;
    logic [15:0] timer, next_timer, reload;
    logic [15:0] hold_reload, low_setup_reload;
    logic [7:0]  tx_byte, next_tx_byte;
    logic [2:0]  bit_index, next_bit_index;
    logic        ninth_bit, next_ninth_bit;
    logic        hold_bit, next_hold_bit;
    logic        stop_pending, next_stop_pending;
    logic        next_busy, next_cmd_done;
    logic        command_starting, start_hold_done, high_data_done;
    logic        current_bit;
    logic        timer_done;
    logic        command_present;

    assign current_bit = ninth_bit ? 1'b1 : tx_byte[bit_index];
    assign timer_done = (timer == 16'd0);
    assign command_present = cmd_start || cmd_stop || cmd_write;

    // Count values encode cycles minus one. Reserve at least two clocks for
    // data hold and data setup, even when software programs smaller values.
    always_comb begin
        hold_reload = (t_hd_dat_cnt < 16'd1) ? 16'd1 : t_hd_dat_cnt;
        low_setup_reload =
            ((t_low_cnt > hold_reload) &&
             ((t_low_cnt - hold_reload) > 16'd1)) ?
            (t_low_cnt - hold_reload - 16'd1) : 16'd1;

        case (next_state)
            UF_START_SETUP:   reload = (t_su_sta_cnt < 16'd1) ?
                                       16'd1 : t_su_sta_cnt;
            UF_START_HOLD:    reload = (t_hd_sta_cnt < 16'd1) ?
                                       16'd1 : t_hd_sta_cnt;
            UF_LOW_HOLD,
            UF_STOP_HOLD:     reload = hold_reload;
            UF_LOW_SETUP,
            UF_STOP_LOW:      reload = low_setup_reload;
            UF_HIGH:          reload = (t_high_cnt < 16'd1) ?
                                       16'd1 : t_high_cnt;
            UF_STOP_SETUP:    reload = (t_su_sto_cnt < 16'd1) ?
                                       16'd1 : t_su_sto_cnt;
            UF_STOP_RELEASE:  reload = (t_buf_cnt < 16'd1) ?
                                       16'd1 : t_buf_cnt;
            default:          reload = 16'd0;
        endcase
    end

    // FSM next-state and auxiliary-register next-value logic.
    always_comb begin
        next_state = state;

        case (state)
            UF_IDLE: begin
                if (ena && cmd_write)
                    next_state = uf_state_t'(cmd_start ? UF_START_SETUP : UF_LOW_HOLD);
                else if (ena && cmd_stop && !cmd_start)
                    next_state = UF_STOP_HOLD;
            end
            UF_START_SETUP: begin
                if (timer_done)
                    next_state = UF_START_HOLD;
            end
            UF_START_HOLD: begin
                if (timer_done)
                    next_state = UF_LOW_HOLD;
            end
            UF_LOW_HOLD: begin
                if (timer_done)
                    next_state = UF_LOW_SETUP;
            end
            UF_LOW_SETUP: begin
                if (timer_done)
                    next_state = UF_HIGH;
            end
            UF_HIGH: begin
                if (timer_done) begin
                    if (ninth_bit)
                        next_state = uf_state_t'(stop_pending ? UF_STOP_HOLD : UF_FINISH);
                    else
                        next_state = UF_LOW_HOLD;
                end
            end
            UF_FINISH: begin
                next_state = UF_WAIT_CMD;
            end
            UF_STOP_HOLD: begin
                if (timer_done)
                    next_state = UF_STOP_LOW;
            end
            UF_STOP_LOW: begin
                if (timer_done)
                    next_state = UF_STOP_SETUP;
            end
            UF_STOP_SETUP: begin
                if (timer_done)
                    next_state = UF_STOP_RELEASE;
            end
            UF_STOP_RELEASE: begin
                if (timer_done)
                    next_state = UF_WAIT_CMD;
            end
            UF_WAIT_CMD: begin
                if (!command_present)
                    next_state = UF_IDLE;
            end
            default: next_state = UF_IDLE;
        endcase

        command_starting = (state == UF_IDLE) && (next_state != UF_IDLE);
        start_hold_done = (state == UF_START_HOLD) &&
                          (next_state == UF_LOW_HOLD);
        high_data_done = (state == UF_HIGH) && timer_done && !ninth_bit;

        next_timer = (next_state != state) ? reload :
                     (!timer_done ? timer - 16'd1 : timer);
        next_tx_byte = command_starting ? tx_data : tx_byte;
        next_bit_index = command_starting ? 3'd7 :
                         ((high_data_done && (bit_index != 3'd0)) ?
                          bit_index - 3'd1 : bit_index);
        next_ninth_bit = command_starting ? 1'b0 :
                         ((high_data_done && (bit_index == 3'd0)) ?
                          1'b1 : ninth_bit);
        next_hold_bit = command_starting ? 1'b1 :
                        (start_hold_done ? 1'b0 :
                         (high_data_done ? current_bit : hold_bit));
        next_stop_pending = command_starting ? cmd_stop : stop_pending;
        next_busy = start_hold_done ? 1'b1 :
                    (((state == UF_STOP_SETUP) &&
                      (next_state == UF_STOP_RELEASE)) ? 1'b0 : busy);
        next_cmd_done = (state == UF_FINISH) ||
                        ((state == UF_STOP_RELEASE) && timer_done);
    end

    // FSM state memory. Each register is assigned once per active clock.
    always_ff @(posedge clk or negedge nreset) begin
        if (!nreset) begin
            state <= UF_IDLE;
            timer <= 16'd0;
            tx_byte <= 8'd0;
            bit_index <= 3'd7;
            ninth_bit <= 1'b0;
            hold_bit <= 1'b1;
            stop_pending <= 1'b0;
            busy <= 1'b0;
            cmd_done <= 1'b0;
        end else if (!ena) begin
            state <= UF_IDLE;
            timer <= 16'd0;
            tx_byte <= 8'd0;
            bit_index <= 3'd7;
            ninth_bit <= 1'b0;
            hold_bit <= 1'b1;
            stop_pending <= 1'b0;
            busy <= 1'b0;
            cmd_done <= 1'b0;
        end else begin
            state <= next_state;
            timer <= next_timer;
            tx_byte <= next_tx_byte;
            bit_index <= next_bit_index;
            ninth_bit <= next_ninth_bit;
            hold_bit <= next_hold_bit;
            stop_pending <= next_stop_pending;
            busy <= next_busy;
            cmd_done <= next_cmd_done;
        end
    end

    // FSM output logic: Moore outputs plus the registered bus-ownership flag.
    always_comb begin
        scl_o = busy ? 1'b0 : 1'b1;
        sda_o = 1'b1;

        case (state)
            UF_START_SETUP,
            UF_START_HOLD,
            UF_HIGH,
            UF_STOP_SETUP,
            UF_STOP_RELEASE: scl_o = 1'b1;
            UF_LOW_HOLD,
            UF_LOW_SETUP,
            UF_FINISH,
            UF_STOP_HOLD,
            UF_STOP_LOW: scl_o = 1'b0;
            default: ;
        endcase

        case (state)
            UF_START_HOLD,
            UF_STOP_LOW,
            UF_STOP_SETUP: sda_o = 1'b0;
            UF_LOW_HOLD: sda_o = hold_bit;
            UF_LOW_SETUP,
            UF_HIGH: sda_o = current_bit;
            default: ;
        endcase
    end

endmodule : i2c_ufm_ctrl

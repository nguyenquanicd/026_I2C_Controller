`timescale 1ns/1ns

//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// This RTL source code and the associated design are the proprietary
// and confidential information of [original rights holder].
// Any unauthorized use, reproduction, or disclosure is strictly prohibited.
//------------------------------------------------------------------------------
// Description:
//     - I2C slave controller with programmable 7-bit/10-bit addressing.
//     - Detects START/STOP on the shared filtered bus inputs.
//     - Supports address matching, single-register RX/TX, ACK generation,
//       and master ACK/NACK sampling.
//     - Supports optional slave-generated clock stretching while received
//       data is pending or transmit data is not ready.
//     - Supports optional write-only General Call address recognition.
//------------------------------------------------------------------------------
module i2c_slave_ctrl
(
    input  logic       clk,
    input  logic       nReset,
    input  logic       ena,
    input  logic       stretch_en,
    input  logic       general_call_en,
    input  logic       addr_10bit_en,
    input  logic [9:0] slave_addr,
    input  logic [7:0] tx_data,
    input  logic       tx_valid,
    input  logic       rx_pending,
    output logic [7:0] rx_data,

    input  logic       scl_i,
    input  logic       sda_i,
    output logic       scl_oen,
    output logic       sda_oen,

    output logic       addressed,
    output logic       direction,
    output logic       address_match_pulse,
    output logic       general_call_pulse,
    output logic       addr_10_match_pulse,
    output logic       rx_valid_pulse,
    output logic       tx_done_pulse,
    output logic       stop_pulse,
    output logic       master_nack_pulse,
    output logic       tx_load_pulse,
    output logic       stretch_pulse
);

    typedef enum logic [3:0]
    {
        ST_IDLE,
        ST_ADDRESS,
        ST_ADDRESS_ACK,
        ST_ADDRESS_10_LOW,
        ST_ADDRESS_10_ACK,
        ST_RX,
        ST_RX_ACK,
        ST_TX,
        ST_TX_ACK,
        ST_IGNORE
    } slave_state_t;

    slave_state_t state;
    slave_state_t state_next;

    logic       scl_d;
    logic       scl_d_next;
    logic       sda_d;
    logic       sda_d_next;
    logic [7:0] shift_reg;
    logic [7:0] shift_reg_next;
    logic [7:0] tx_shift;
    logic [7:0] tx_shift_next;
    logic [2:0] bit_count;
    logic [2:0] bit_count_next;
    logic       ack_started;
    logic       ack_started_next;
    logic       tx_ack_sampled;
    logic       tx_ack_sampled_next;
    logic       master_nack;
    logic       master_nack_next;
    logic       ten_bit_header;
    logic       ten_bit_header_next;
    logic       ten_bit_context;
    logic       ten_bit_context_next;

    logic [7:0] rx_data_next;
    logic       scl_oen_next;
    logic       sda_oen_next;
    logic       addressed_next;
    logic       direction_next;
    logic       address_match_pulse_next;
    logic       general_call_pulse_next;
    logic       addr_10_match_pulse_next;
    logic       rx_valid_pulse_next;
    logic       tx_done_pulse_next;
    logic       stop_pulse_next;
    logic       master_nack_pulse_next;
    logic       tx_load_pulse_next;
    logic       stretch_pulse_next;

    wire scl_rise =  scl_i & ~scl_d;
    wire scl_fall = ~scl_i &  scl_d;
    wire start_condition = scl_i &  sda_d & ~sda_i;
    wire stop_condition  = scl_i & ~sda_d &  sda_i;
    wire [7:0] sampled_byte = {shift_reg[6:0], sda_i};

    // Combinational next-state and next-output logic.
    always_comb
    begin
        state_next               = state;
        scl_d_next               = scl_i;
        sda_d_next               = sda_i;
        shift_reg_next           = shift_reg;
        tx_shift_next            = tx_shift;
        bit_count_next           = bit_count;
        ack_started_next         = ack_started;
        tx_ack_sampled_next      = tx_ack_sampled;
        master_nack_next         = master_nack;
        ten_bit_header_next      = ten_bit_header;
        ten_bit_context_next     = ten_bit_context;
        scl_oen_next             = scl_oen;
        sda_oen_next             = sda_oen;
        rx_data_next             = rx_data;
        addressed_next           = addressed;
        direction_next           = direction;
        address_match_pulse_next = 1'b0;
        general_call_pulse_next  = 1'b0;
        addr_10_match_pulse_next = 1'b0;
        rx_valid_pulse_next      = 1'b0;
        tx_done_pulse_next       = 1'b0;
        stop_pulse_next          = 1'b0;
        master_nack_pulse_next   = 1'b0;
        tx_load_pulse_next       = 1'b0;
        stretch_pulse_next       = 1'b0;

        if (!ena)
        begin
            state_next          = ST_IDLE;
            shift_reg_next      = 8'h00;
            tx_shift_next       = 8'h00;
            bit_count_next      = 3'd7;
            ack_started_next    = 1'b0;
            tx_ack_sampled_next = 1'b0;
            master_nack_next    = 1'b0;
            ten_bit_header_next = 1'b0;
            ten_bit_context_next = 1'b0;
            scl_oen_next        = 1'b1;
            sda_oen_next        = 1'b1;
            addressed_next      = 1'b0;
            direction_next      = 1'b0;
        end
        else if (start_condition)
        begin
            state_next          = ST_ADDRESS;
            shift_reg_next      = 8'h00;
            bit_count_next      = 3'd7;
            ack_started_next    = 1'b0;
            tx_ack_sampled_next = 1'b0;
            master_nack_next    = 1'b0;
            ten_bit_header_next = 1'b0;
            scl_oen_next        = 1'b1;
            sda_oen_next        = 1'b1;
            addressed_next      = 1'b0;
            direction_next      = 1'b0;
        end
        else if (stop_condition)
        begin
            if (addressed)
                stop_pulse_next = 1'b1;

            state_next          = ST_IDLE;
            bit_count_next      = 3'd7;
            ack_started_next    = 1'b0;
            tx_ack_sampled_next = 1'b0;
            master_nack_next    = 1'b0;
            ten_bit_header_next = 1'b0;
            ten_bit_context_next = 1'b0;
            scl_oen_next        = 1'b1;
            sda_oen_next        = 1'b1;
            addressed_next      = 1'b0;
        end
        else
        begin
            case (state)
                ST_IDLE:
                begin
                    scl_oen_next = 1'b1;
                    sda_oen_next = 1'b1;
                end

                ST_ADDRESS:
                begin
                    if (scl_rise)
                    begin
                        shift_reg_next = sampled_byte;
                        if (bit_count == 3'd0)
                        begin
                            if (general_call_en &&
                                (sampled_byte == 8'h00))
                            begin
                                direction_next           = 1'b0;
                                addressed_next           = 1'b1;
                                address_match_pulse_next = 1'b1;
                                general_call_pulse_next  = 1'b1;
                                ten_bit_context_next     = 1'b0;
                                ack_started_next         = 1'b0;
                                state_next               = ST_ADDRESS_ACK;
                            end
                            else if (addr_10bit_en &&
                                     (sampled_byte[7:3] == 5'b11110) &&
                                     (sampled_byte[2:1] == slave_addr[9:8]))
                            begin
                                direction_next   = sampled_byte[0];
                                ack_started_next = 1'b0;
                                if (!sampled_byte[0])
                                begin
                                    addressed_next      = 1'b0;
                                    ten_bit_header_next = 1'b1;
                                    ten_bit_context_next = 1'b0;
                                    state_next          = ST_ADDRESS_ACK;
                                end
                                else if (ten_bit_context)
                                begin
                                    addressed_next           = 1'b1;
                                    address_match_pulse_next = 1'b1;
                                    addr_10_match_pulse_next = 1'b1;
                                    ten_bit_header_next      = 1'b0;
                                    state_next               = ST_ADDRESS_ACK;
                                end
                                else
                                begin
                                    addressed_next = 1'b0;
                                    direction_next = 1'b0;
                                    state_next     = ST_IGNORE;
                                end
                            end
                            else if (!addr_10bit_en &&
                                     (sampled_byte[7:1] ==
                                      slave_addr[6:0]) &&
                                     (slave_addr[6:0] != 7'h00))
                            begin
                                direction_next           = sampled_byte[0];
                                addressed_next           = 1'b1;
                                address_match_pulse_next = 1'b1;
                                ten_bit_context_next     = 1'b0;
                                ack_started_next         = 1'b0;
                                state_next               = ST_ADDRESS_ACK;
                            end
                            else
                            begin
                                addressed_next = 1'b0;
                                direction_next = 1'b0;
                                ten_bit_context_next = 1'b0;
                                state_next     = ST_IGNORE;
                            end
                        end
                        else
                            bit_count_next = bit_count - 3'd1;
                    end
                end

                ST_ADDRESS_ACK:
                begin
                    if (ack_started && !scl_oen)
                    begin
                        if (!stretch_en || tx_valid)
                            scl_oen_next = 1'b1;
                    end
                    else if (scl_fall)
                    begin
                        if (!ack_started)
                        begin
                            sda_oen_next     = 1'b0;
                            ack_started_next = 1'b1;
                            if (direction && stretch_en && !tx_valid)
                            begin
                                scl_oen_next       = 1'b0;
                                stretch_pulse_next = 1'b1;
                            end
                        end
                        else
                        begin
                            ack_started_next = 1'b0;
                            bit_count_next   = 3'd7;
                            if (direction)
                            begin
                                tx_shift_next = tx_data;
                                sda_oen_next  = tx_data[7];
                                tx_load_pulse_next = 1'b1;
                                state_next    = ST_TX;
                            end
                            else
                            begin
                                sda_oen_next = 1'b1;
                                if (ten_bit_header)
                                begin
                                    ten_bit_header_next = 1'b0;
                                    state_next = ST_ADDRESS_10_LOW;
                                end
                                else
                                    state_next = ST_RX;
                            end
                        end
                    end
                end

                ST_ADDRESS_10_LOW:
                begin
                    if (scl_rise)
                    begin
                        shift_reg_next = sampled_byte;
                        if (bit_count == 3'd0)
                        begin
                            if (sampled_byte == slave_addr[7:0])
                            begin
                                addressed_next           = 1'b1;
                                direction_next           = 1'b0;
                                ten_bit_context_next     = 1'b1;
                                address_match_pulse_next = 1'b1;
                                addr_10_match_pulse_next = 1'b1;
                                ack_started_next         = 1'b0;
                                state_next               = ST_ADDRESS_10_ACK;
                            end
                            else
                            begin
                                addressed_next       = 1'b0;
                                direction_next       = 1'b0;
                                ten_bit_context_next = 1'b0;
                                state_next           = ST_IGNORE;
                            end
                        end
                        else
                            bit_count_next = bit_count - 3'd1;
                    end
                end

                ST_ADDRESS_10_ACK:
                begin
                    if (scl_fall)
                    begin
                        if (!ack_started)
                        begin
                            sda_oen_next     = 1'b0;
                            ack_started_next = 1'b1;
                        end
                        else
                        begin
                            sda_oen_next     = 1'b1;
                            ack_started_next = 1'b0;
                            bit_count_next   = 3'd7;
                            state_next       = ST_RX;
                        end
                    end
                end

                ST_RX:
                begin
                    if (scl_rise)
                    begin
                        shift_reg_next = sampled_byte;
                        if (bit_count == 3'd0)
                        begin
                            rx_data_next        = sampled_byte;
                            rx_valid_pulse_next = 1'b1;
                            ack_started_next    = 1'b0;
                            state_next          = ST_RX_ACK;
                        end
                        else
                            bit_count_next = bit_count - 3'd1;
                    end
                end

                ST_RX_ACK:
                begin
                    if (ack_started && !scl_oen)
                    begin
                        if (!stretch_en || !rx_pending)
                            scl_oen_next = 1'b1;
                    end
                    else if (scl_fall)
                    begin
                        if (!ack_started)
                        begin
                            sda_oen_next     = 1'b0;
                            ack_started_next = 1'b1;
                            if (stretch_en && rx_pending)
                            begin
                                scl_oen_next       = 1'b0;
                                stretch_pulse_next = 1'b1;
                            end
                        end
                        else
                        begin
                            sda_oen_next     = 1'b1;
                            ack_started_next = 1'b0;
                            bit_count_next   = 3'd7;
                            state_next       = ST_RX;
                        end
                    end
                end

                ST_TX:
                begin
                    if (scl_fall)
                    begin
                        if (bit_count == 3'd0)
                        begin
                            sda_oen_next        = 1'b1;
                            tx_ack_sampled_next = 1'b0;
                            state_next          = ST_TX_ACK;
                        end
                        else
                        begin
                            tx_shift_next  = {tx_shift[6:0], 1'b1};
                            sda_oen_next   = tx_shift[6];
                            bit_count_next = bit_count - 3'd1;
                        end
                    end
                end

                ST_TX_ACK:
                begin
                    if (tx_ack_sampled && !scl_oen)
                    begin
                        if (!stretch_en || tx_valid)
                        begin
                            tx_ack_sampled_next = 1'b0;
                            bit_count_next      = 3'd7;
                            tx_shift_next       = tx_data;
                            sda_oen_next        = tx_data[7];
                            scl_oen_next        = 1'b1;
                            tx_load_pulse_next  = 1'b1;
                            state_next          = ST_TX;
                        end
                    end
                    else if (scl_rise)
                    begin
                        master_nack_next       = sda_i;
                        tx_ack_sampled_next    = 1'b1;
                        tx_done_pulse_next     = 1'b1;
                        master_nack_pulse_next = sda_i;
                    end
                    else if (scl_fall && tx_ack_sampled)
                    begin
                        bit_count_next      = 3'd7;
                        if (master_nack)
                        begin
                            tx_ack_sampled_next = 1'b0;
                            sda_oen_next = 1'b1;
                            state_next   = ST_IGNORE;
                        end
                        else
                        begin
                            if (stretch_en && !tx_valid)
                            begin
                                scl_oen_next       = 1'b0;
                                stretch_pulse_next = 1'b1;
                            end
                            else
                            begin
                                tx_ack_sampled_next = 1'b0;
                                tx_shift_next       = tx_data;
                                sda_oen_next        = tx_data[7];
                                tx_load_pulse_next  = 1'b1;
                                state_next          = ST_TX;
                            end
                        end
                    end
                end

                ST_IGNORE:
                begin
                    scl_oen_next = 1'b1;
                    sda_oen_next = 1'b1;
                end

                default:
                begin
                    state_next     = ST_IDLE;
                    scl_oen_next   = 1'b1;
                    sda_oen_next   = 1'b1;
                    addressed_next = 1'b0;
                    direction_next = 1'b0;
                end
            endcase
        end
    end

    // Sequential state, datapath, and registered-output storage.
    always_ff @(posedge clk or negedge nReset)
    begin
        if (!nReset)
        begin
            state               <= ST_IDLE;
            scl_d               <= 1'b1;
            sda_d               <= 1'b1;
            shift_reg           <= 8'h00;
            tx_shift            <= 8'h00;
            bit_count           <= 3'd7;
            ack_started         <= 1'b0;
            tx_ack_sampled      <= 1'b0;
            master_nack         <= 1'b0;
            ten_bit_header      <= 1'b0;
            ten_bit_context     <= 1'b0;
            scl_oen             <= 1'b1;
            sda_oen             <= 1'b1;
            rx_data             <= 8'h00;
            addressed           <= 1'b0;
            direction           <= 1'b0;
            address_match_pulse <= 1'b0;
            general_call_pulse  <= 1'b0;
            addr_10_match_pulse <= 1'b0;
            rx_valid_pulse      <= 1'b0;
            tx_done_pulse       <= 1'b0;
            stop_pulse          <= 1'b0;
            master_nack_pulse   <= 1'b0;
            tx_load_pulse       <= 1'b0;
            stretch_pulse       <= 1'b0;
        end
        else
        begin
            state               <= state_next;
            scl_d               <= scl_d_next;
            sda_d               <= sda_d_next;
            shift_reg           <= shift_reg_next;
            tx_shift            <= tx_shift_next;
            bit_count           <= bit_count_next;
            ack_started         <= ack_started_next;
            tx_ack_sampled      <= tx_ack_sampled_next;
            master_nack         <= master_nack_next;
            ten_bit_header      <= ten_bit_header_next;
            ten_bit_context     <= ten_bit_context_next;
            scl_oen             <= scl_oen_next;
            sda_oen             <= sda_oen_next;
            rx_data             <= rx_data_next;
            addressed           <= addressed_next;
            direction           <= direction_next;
            address_match_pulse <= address_match_pulse_next;
            general_call_pulse  <= general_call_pulse_next;
            addr_10_match_pulse <= addr_10_match_pulse_next;
            rx_valid_pulse      <= rx_valid_pulse_next;
            tx_done_pulse       <= tx_done_pulse_next;
            stop_pulse          <= stop_pulse_next;
            master_nack_pulse   <= master_nack_pulse_next;
            tx_load_pulse       <= tx_load_pulse_next;
            stretch_pulse       <= stretch_pulse_next;
        end
    end

endmodule

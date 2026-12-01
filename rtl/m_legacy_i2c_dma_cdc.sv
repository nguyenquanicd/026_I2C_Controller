//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// This RTL source code and the associated design are the proprietary
// and confidential information of [original rights holder].
// Any unauthorized use, reproduction, or disclosure is strictly prohibited.
//------------------------------------------------------------------------------
// Author          : Phuong Le
// Description     :
//     - Presents FIFO DMA requests in the DMA clock domain.
//     - Transfers one-cycle DMA clear pulses to the I2C clock domain with a
//       toggle/acknowledge round trip. FIFO data still moves through APB.
//
// Evolution History:
// -----------------------------------------------------------------------------
// Date         Version    Author           Description
// 2026-11-06   1.0        Phuong Le        Initial dual-clock DMA handshake.
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module m_legacy_i2c_dma_cdc (
    input  logic i_i2c_clk,
    input  logic i_i2c_rst_n,
    input  logic i_dma_aclk,
    input  logic i_dma_areset_n,
    input  logic i_core_tx_req,
    input  logic i_core_rx_req,
    output logic o_core_tx_clr,
    output logic o_core_rx_clr,
    output logic o_dma_tx_req,
    output logic o_dma_rx_req,
    input  logic i_dma_tx_clr,
    input  logic i_dma_rx_clr
);

    m_legacy_i2c_dma_cdc_channel u_tx (
        .i_i2c_clk       (i_i2c_clk),
        .i_i2c_rst_n     (i_i2c_rst_n),
        .i_dma_aclk      (i_dma_aclk),
        .i_dma_areset_n  (i_dma_areset_n),
        .i_core_req      (i_core_tx_req),
        .o_core_clr      (o_core_tx_clr),
        .o_dma_req       (o_dma_tx_req),
        .i_dma_clr       (i_dma_tx_clr)
    );

    m_legacy_i2c_dma_cdc_channel u_rx (
        .i_i2c_clk       (i_i2c_clk),
        .i_i2c_rst_n     (i_i2c_rst_n),
        .i_dma_aclk      (i_dma_aclk),
        .i_dma_areset_n  (i_dma_areset_n),
        .i_core_req      (i_core_rx_req),
        .o_core_clr      (o_core_rx_clr),
        .o_dma_req       (o_dma_rx_req),
        .i_dma_clr       (i_dma_rx_clr)
    );

endmodule : m_legacy_i2c_dma_cdc

module m_legacy_i2c_dma_cdc_channel (
    input  logic i_i2c_clk,
    input  logic i_i2c_rst_n,
    input  logic i_dma_aclk,
    input  logic i_dma_areset_n,
    input  logic i_core_req,
    output logic o_core_clr,
    output logic o_dma_req,
    input  logic i_dma_clr
);

    typedef enum logic [1:0] {
        DMA_IDLE,
        DMA_REQ,
        DMA_WAIT_ACK,
        DMA_REARM
    } dma_state_t;

    // Either reset cancels an in-flight handshake. Each clock domain waits
    // two local edges before leaving reset after both resets are released.
    wire rst_both_n = i_i2c_rst_n & i_dma_areset_n;
    (* async_reg = "true" *) logic [1:0] i2c_release;
    (* async_reg = "true" *) logic [1:0] dma_release;

    always_ff @(posedge i_i2c_clk or negedge rst_both_n) begin
        if (!rst_both_n) i2c_release <= 2'b00;
        else             i2c_release <= {i2c_release[0], 1'b1};
    end

    always_ff @(posedge i_dma_aclk or negedge rst_both_n) begin
        if (!rst_both_n) dma_release <= 2'b00;
        else             dma_release <= {dma_release[0], 1'b1};
    end

    // I2C request is a held level. Only the synchronized level is used by
    // the DMA-clocked request FSM and output.
    (* async_reg = "true" *) logic [1:0] req_sync_dma;
    (* async_reg = "true" *) logic [1:0] ack_sync_dma;
    (* async_reg = "true" *) logic [1:0] clr_sync_i2c;
    logic clr_toggle_dma, ack_toggle_i2c, clr_seen_i2c;
    logic clr_pending_i2c, clr_d_dma;
    logic clr_rise_dma;
    dma_state_t dma_state, dma_next_state;

    assign clr_rise_dma = i_dma_clr & ~clr_d_dma;
    assign o_dma_req = dma_release[1] &&
                       (dma_state == DMA_REQ) && req_sync_dma[1];

    always_ff @(posedge i_dma_aclk or negedge rst_both_n) begin
        if (!rst_both_n) begin
            req_sync_dma <= 2'b00;
            ack_sync_dma <= 2'b00;
            clr_d_dma <= 1'b0;
        end else if (!dma_release[1]) begin
            req_sync_dma <= 2'b00;
            ack_sync_dma <= 2'b00;
            clr_d_dma <= 1'b0;
        end else begin
            req_sync_dma <= {req_sync_dma[0], i_core_req};
            ack_sync_dma <= {ack_sync_dma[0], ack_toggle_i2c};
            clr_d_dma <= i_dma_clr;
        end
    end

    // Three-block FSM: combinational next state, state memory, and output
    // decode above. The rearm cycle lets the synchronized FIFO condition
    // settle after the clear has completed its round trip.
    always_comb begin
        dma_next_state = dma_state;
        case (dma_state)
            DMA_IDLE: if (req_sync_dma[1])
                          dma_next_state = DMA_REQ;
            DMA_REQ: begin
                if (!req_sync_dma[1])
                    dma_next_state = DMA_IDLE;
                else if (clr_rise_dma)
                    dma_next_state = DMA_WAIT_ACK;
            end
            DMA_WAIT_ACK: if (ack_sync_dma[1] == clr_toggle_dma)
                              dma_next_state = DMA_REARM;
            DMA_REARM: dma_next_state = DMA_IDLE;
            default: dma_next_state = DMA_IDLE;
        endcase
    end

    always_ff @(posedge i_dma_aclk or negedge rst_both_n) begin
        if (!rst_both_n) begin
            dma_state <= DMA_IDLE;
            clr_toggle_dma <= 1'b0;
        end else if (!dma_release[1]) begin
            dma_state <= DMA_IDLE;
            clr_toggle_dma <= 1'b0;
        end else begin
            dma_state <= dma_next_state;
            if ((dma_state == DMA_REQ) && clr_rise_dma && req_sync_dma[1])
                clr_toggle_dma <= ~clr_toggle_dma;
        end
    end

    // Convert each synchronized clear toggle into one I2C-clock pulse.
    // Acknowledge it only after the core has lowered its request. This also
    // prevents a second DMA beat from being issued for the old FIFO level.
    always_ff @(posedge i_i2c_clk or negedge rst_both_n) begin
        if (!rst_both_n) begin
            clr_sync_i2c <= 2'b00;
            clr_seen_i2c <= 1'b0;
            clr_pending_i2c <= 1'b0;
            ack_toggle_i2c <= 1'b0;
            o_core_clr <= 1'b0;
        end else if (!i2c_release[1]) begin
            clr_sync_i2c <= 2'b00;
            clr_seen_i2c <= 1'b0;
            clr_pending_i2c <= 1'b0;
            ack_toggle_i2c <= 1'b0;
            o_core_clr <= 1'b0;
        end else begin
            clr_sync_i2c <= {clr_sync_i2c[0], clr_toggle_dma};
            o_core_clr <= 1'b0;
            if (clr_sync_i2c[1] != clr_seen_i2c) begin
                clr_seen_i2c <= clr_sync_i2c[1];
                clr_pending_i2c <= 1'b1;
                o_core_clr <= 1'b1;
            end else if (clr_pending_i2c && !i_core_req) begin
                ack_toggle_i2c <= clr_seen_i2c;
                clr_pending_i2c <= 1'b0;
            end
        end
    end

endmodule : m_legacy_i2c_dma_cdc_channel

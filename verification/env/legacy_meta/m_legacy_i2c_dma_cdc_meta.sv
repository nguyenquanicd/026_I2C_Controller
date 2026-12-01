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
`timescale 1ps/1ps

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


    // ---- simulation-only metastability model (first flop of each synchronizer)
`ifndef META_APERTURE_PS
 `define META_APERTURE_PS 3000
`endif
`ifndef META_SEED
 `define META_SEED 3
`endif
    integer meta_seed_i;
    initial meta_seed_i = $urandom(`META_SEED);
    longint meta_hits_req = 0, meta_hits_ack = 0, meta_hits_clr = 0;
    logic req_old, req_prev, ack_old, ack_prev, clr_old, clr_prev;
    longint t_req = -1000000, t_ack = -1000000, t_clr = -1000000;
    initial begin req_old = 1'b0; req_prev = 1'b0; ack_old = 1'b0; ack_prev = 1'b0; clr_old = 1'b0; clr_prev = 1'b0; end
    always @(i_core_req) begin req_old = req_prev; req_prev = i_core_req; t_req = $time; end
    always @(ack_toggle_i2c) begin ack_old = ack_prev; ack_prev = ack_toggle_i2c; t_ack = $time; end
    always @(clr_toggle_dma) begin clr_old = clr_prev; clr_prev = clr_toggle_dma; t_clr = $time; end
    function automatic logic meta_pick(input logic cur, input logic old, input longint tchg, input longint now_t);
        if ((now_t - tchg) < `META_APERTURE_PS) meta_pick = ($urandom % 2) ? cur : old;
        else meta_pick = cur;
    endfunction
    logic req_m, ack_m, clr_m;
    final $display("META_HITS req=%0d ack=%0d clr=%0d", meta_hits_req, meta_hits_ack, meta_hits_clr);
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
            req_m = meta_pick(i_core_req, req_old, t_req, $time); if (req_m !== i_core_req) meta_hits_req = meta_hits_req + 1; req_sync_dma <= {req_sync_dma[0], req_m};
            ack_m = meta_pick(ack_toggle_i2c, ack_old, t_ack, $time); if (ack_m !== ack_toggle_i2c) meta_hits_ack = meta_hits_ack + 1; ack_sync_dma <= {ack_sync_dma[0], ack_m};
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
            clr_m = meta_pick(clr_toggle_dma, clr_old, t_clr, $time); if (clr_m !== clr_toggle_dma) meta_hits_clr = meta_hits_clr + 1; clr_sync_i2c <= {clr_sync_i2c[0], clr_m};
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

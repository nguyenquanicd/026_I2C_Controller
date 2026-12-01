//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// This RTL source code and the associated design are the proprietary 
// and confidential information of [original rights holder].
// Any unauthorized use, reproduction, or disclosure is strictly prohibited.
//------------------------------------------------------------------------------
// Author          : Phuong Le
// Email           : [contact removed]
// Created Date    : 2026-03-17
// Description     : 
//     - Wrapper for the APB I2C master/slave IP.
//     - Provides APB bus interface for register access and control.
//     - Provides the I2C interrupt and SCL/SDA pad interfaces.
//     - Presents FIFO DMA handshakes in the separate DMA clock domain.
//
// Evolution History:
// -----------------------------------------------------------------------------
// Date         Version    Author           Description
// 2026-03-17   0.1        Phuong Le        Initial creation.
// 2026-10-28   0.2        Phuong Le        Convert core pad enables to active-high FU3 output enables via m_legacy_i2c_misc.
// 2026-10-30   0.3        Phuong Le        Expose TX/RX FIFO DMA handshakes.
// 2026-11-06   0.4        Phuong Le        Add dual-clock DMA handshake adapter.
//------------------------------------------------------------------------------
`timescale 1ns/1ns 

/* AUTO_LISP(setq verilog-auto-output-ignore-regexp
"^w_") */

module m_legacy_i2c_wrap #(
    parameter PARA_APB_ADDR_WIDTH = 16
) (
    output wire o_i2c_pad_scl_oe,
    output wire o_i2c_pad_sda_oe,
    output wire o_i2c_dma_tx_req,
    output wire o_i2c_dma_rx_req,
    input  wire i_i2c_dma_aclk,
    input  wire i_i2c_dma_areset_n,
    input  wire i_i2c_dma_tx_clr,
    input  wire i_i2c_dma_rx_clr,
    /*AUTOINPUT*/
    // Beginning of automatic inputs (from unused autoinst inputs)
    input logic [PARA_APB_ADDR_WIDTH-1:0] i_i2c_apb_paddr,// To u_apb_i2c of apb_i2c.v
    input logic		i_i2c_apb_penable,	// To u_apb_i2c of apb_i2c.v
    input logic		i_i2c_apb_psel,		// To u_apb_i2c of apb_i2c.v
    input logic [31:0]	i_i2c_apb_pwdata,	// To u_apb_i2c of apb_i2c.v
    input logic		i_i2c_apb_pwrite,	// To u_apb_i2c of apb_i2c.v
    input logic		i_i2c_clk,		// To u_apb_i2c of apb_i2c.v
    input logic		i_i2c_pad_scl,		// To u_apb_i2c of apb_i2c.v
    input logic		i_i2c_pad_sda,		// To u_apb_i2c of apb_i2c.v
    input logic		i_i2c_rst_n,		// To u_apb_i2c of apb_i2c.v
    // End of automatics
    /*AUTOOUTPUT*/
    // Beginning of automatic outputs (from unused autoinst outputs)
    output logic [31:0]	o_i2c_apb_prdata,	// From u_apb_i2c of apb_i2c.v
    output logic	o_i2c_apb_pready,	// From u_apb_i2c of apb_i2c.v
    output logic	o_i2c_apb_pslverr,	// From u_apb_i2c of apb_i2c.v
    output logic	o_i2c_int,		// From u_apb_i2c of apb_i2c.v
    output logic	o_i2c_pad_scl,		// From u_apb_i2c of apb_i2c.v
    output logic	o_i2c_pad_sda		// From u_apb_i2c of apb_i2c.v
    // End of automatics
);

/* apb_i2c AUTO_TEMPLATE (
    .HCLK       (i_i2c_clk),
    .HRESETn    (i_i2c_rst_n),

    .PADDR (i_i2c_apb_paddr[PARA_APB_ADDR_WIDTH-1:0]),
    .PWDATA     (i_i2c_apb_pwdata[]),
    .PWRITE     (i_i2c_apb_pwrite),
    .PSEL       (i_i2c_apb_psel),
    .PENABLE    (i_i2c_apb_penable),

    .PRDATA     (o_i2c_apb_prdata[]),
    .PREADY     (o_i2c_apb_pready),
    .PSLVERR    (o_i2c_apb_pslverr),

    .interrupt_o    (o_i2c_int),
    .dma_tx_clr_i   (w_core_dma_tx_clr),
    .dma_rx_clr_i   (w_core_dma_rx_clr),
    .dma_tx_req_o   (w_core_dma_tx_req),
    .dma_rx_req_o   (w_core_dma_rx_req),

    .scl_pad_i      (i_i2c_pad_scl),
    .scl_pad_o      (o_i2c_pad_scl),
    .scl_padoen_o   (w_i2c_pad_scl_oen_n),

    .sda_pad_i      (i_i2c_pad_sda),
    .sda_pad_o      (o_i2c_pad_sda),
    .sda_padoen_o   (w_i2c_pad_sda_oen_n),
); */

/*AUTOWIRE*/
// Beginning of automatic wires (for undeclared instantiated-module outputs)
logic			w_i2c_pad_scl_oen_n;	// From u_apb_i2c of apb_i2c.v
logic			w_i2c_pad_sda_oen_n;	// From u_apb_i2c of apb_i2c.v
// End of automatics

wire w_core_dma_tx_clr;
wire w_core_dma_rx_clr;
wire w_core_dma_tx_req;
wire w_core_dma_rx_req;

apb_i2c #(
    .APB_ADDR_WIDTH (PARA_APB_ADDR_WIDTH)
) u_apb_i2c (
    /*AUTOINST*/
	     // Outputs
	     .PRDATA			(o_i2c_apb_prdata[31:0]), // Templated
	     .PREADY			(o_i2c_apb_pready),	 // Templated
	     .PSLVERR			(o_i2c_apb_pslverr),	 // Templated
	     .interrupt_o		(o_i2c_int),		 // Templated
	     .dma_tx_req_o		(w_core_dma_tx_req),	 // Templated
	     .dma_rx_req_o		(w_core_dma_rx_req),	 // Templated
	     .scl_pad_o			(o_i2c_pad_scl),	 // Templated
	     .scl_padoen_o		(w_i2c_pad_scl_oen_n),	 // Templated
	     .sda_pad_o			(o_i2c_pad_sda),	 // Templated
	     .sda_padoen_o		(w_i2c_pad_sda_oen_n),	 // Templated
	     // Inputs
	     .HCLK			(i_i2c_clk),		 // Templated
	     .HRESETn			(i_i2c_rst_n),		 // Templated
	     .PADDR			(i_i2c_apb_paddr[PARA_APB_ADDR_WIDTH-1:0]), // Templated
	     .PWDATA			(i_i2c_apb_pwdata[31:0]), // Templated
	     .PWRITE			(i_i2c_apb_pwrite),	 // Templated
	     .PSEL			(i_i2c_apb_psel),	 // Templated
	     .PENABLE			(i_i2c_apb_penable),	 // Templated
	     .dma_tx_clr_i		(w_core_dma_tx_clr),	 // Templated
	     .dma_rx_clr_i		(w_core_dma_rx_clr),	 // Templated
	     .scl_pad_i			(i_i2c_pad_scl),	 // Templated
	     .sda_pad_i			(i_i2c_pad_sda));	 // Templated

m_legacy_i2c_dma_cdc u_legacy_i2c_dma_cdc (
    .i_i2c_clk       (i_i2c_clk),
    .i_i2c_rst_n     (i_i2c_rst_n),
    .i_dma_aclk      (i_i2c_dma_aclk),
    .i_dma_areset_n  (i_i2c_dma_areset_n),
    .i_core_tx_req   (w_core_dma_tx_req),
    .i_core_rx_req   (w_core_dma_rx_req),
    .o_core_tx_clr   (w_core_dma_tx_clr),
    .o_core_rx_clr   (w_core_dma_rx_clr),
    .o_dma_tx_req    (o_i2c_dma_tx_req),
    .o_dma_rx_req    (o_i2c_dma_rx_req),
    .i_dma_tx_clr    (i_i2c_dma_tx_clr),
    .i_dma_rx_clr    (i_i2c_dma_rx_clr)
);

m_legacy_i2c_misc u_legacy_i2c_misc (
    .i_i2c_pad_scl_oen_n (w_i2c_pad_scl_oen_n),
    .i_i2c_pad_sda_oen_n (w_i2c_pad_sda_oen_n),
    .o_i2c_pad_scl_oe     (o_i2c_pad_scl_oe),
    .o_i2c_pad_sda_oe     (o_i2c_pad_sda_oe)
);

endmodule // m_legacy_i2c_wrap

// Local Variables:
// verilog-library-directories: (".")
// verilog-library-extensions: (".v" ".sv" ".svh")
// verilog-auto-read-includes: t
// verilog-auto-star-expand: nil
// End:

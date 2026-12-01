//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// This RTL source code and the associated design are the proprietary
// and confidential information of [original rights holder].
// Any unauthorized use, reproduction, or disclosure is strictly prohibited.
//------------------------------------------------------------------------------
// Author          : Phuong Le
// Email           : [contact removed]
// Created Date    : 2026-10-28
// Description     :
//     - Provides I2C wrapper integration glue.
//     - Converts the active-low core SCL/SDA pad enables to the active-high
//       output enables required by the FU3 I/O pad interface.
//
// Evolution History:
// -----------------------------------------------------------------------------
// Date         Version    Author           Description
// 2026-10-28   1.0        Phuong Le        Initial creation.
//------------------------------------------------------------------------------

module m_legacy_i2c_misc (
    input  logic i_i2c_pad_scl_oen_n,
    input  logic i_i2c_pad_sda_oen_n,
    output logic o_i2c_pad_scl_oe,
    output logic o_i2c_pad_sda_oe
);

    assign o_i2c_pad_scl_oe = ~i_i2c_pad_scl_oen_n;
    assign o_i2c_pad_sda_oe = ~i_i2c_pad_sda_oen_n;

endmodule : m_legacy_i2c_misc

// Local Variables:
// verilog-library-directories: (".")
// verilog-library-extensions: (".v" ".sv" ".svh")
// verilog-auto-read-includes: t
// verilog-auto-star-expand: nil
// End:

`timescale 1ns/1ns

//------------------------------------------------------------------------------
// Copyright (c) 2026 [original rights holder]. All rights reserved.
//
// This RTL source code and the associated design are the proprietary
// and confidential information of [original rights holder].
// Any unauthorized use, reproduction, or disclosure is strictly prohibited.
//------------------------------------------------------------------------------
// Description:
//     - Synchronizes the external I2C SCL and SDA inputs.
//     - Preserves the legacy majority filter when TIMING_EN is clear.
//     - Provides programmable TSP stable-time filtering when TIMING_EN is set.
//------------------------------------------------------------------------------
module i2c_input_filter
(
    input  logic        clk,
    input  logic        nReset,
    input  logic        ena,
    input  logic        timing_en,
    input  logic [15:0] clk_cnt,
    input  logic [15:0] t_sp_cnt,
    input  logic        scl_i,
    input  logic        sda_i,
    output logic        scl_filtered,
    output logic        sda_filtered
);

    logic [ 1:0] cSCL, cSDA;
    logic [ 2:0] fSCL, fSDA;
    logic [13:0] legacy_filter_cnt;
    logic [15:0] tsp_scl_cnt;
    logic [15:0] tsp_sda_cnt;

    // Two-stage synchronization for the asynchronous pad inputs.
    always_ff @(posedge clk or negedge nReset)
      if (!nReset)
      begin
          cSCL <= 2'b00;
          cSDA <= 2'b00;
      end
      else
      begin
          cSCL <= {cSCL[0], scl_i};
          cSDA <= {cSDA[0], sda_i};
      end

    // Preserve the original prescaler-derived majority filter in legacy
    // mode so existing software behavior is unchanged when TIMING_EN is zero.
    always_ff @(posedge clk or negedge nReset)
      if (!nReset)
          legacy_filter_cnt <= 14'h0;
      else if (!ena)
          legacy_filter_cnt <= 14'h0;
      else if (~|legacy_filter_cnt)
          legacy_filter_cnt <= clk_cnt[15:2];
      else
          legacy_filter_cnt <= legacy_filter_cnt - 14'd1;

    always_ff @(posedge clk or negedge nReset)
      if (!nReset)
      begin
          fSCL <= 3'b111;
          fSDA <= 3'b111;
      end
      else if (~|legacy_filter_cnt)
      begin
          fSCL <= {fSCL[1:0], cSCL[1]};
          fSDA <= {fSDA[1:0], cSDA[1]};
      end

    // In advanced timing mode, each synchronized input is qualified
    // independently. TSP encodes stable input-clock cycles minus one, so a
    // new level is accepted only after it persists for TSP+1 clock cycles.
    always_ff @(posedge clk or negedge nReset)
      if (!nReset)
      begin
          scl_filtered <= 1'b1;
          sda_filtered <= 1'b1;
          tsp_scl_cnt <= 16'h0;
          tsp_sda_cnt <= 16'h0;
      end
      else if (timing_en)
      begin
          if (cSCL[1] == scl_filtered)
              tsp_scl_cnt <= 16'h0;
          else if (tsp_scl_cnt >= t_sp_cnt)
          begin
              scl_filtered <= cSCL[1];
              tsp_scl_cnt <= 16'h0;
          end
          else
              tsp_scl_cnt <= tsp_scl_cnt + 16'h1;

          if (cSDA[1] == sda_filtered)
              tsp_sda_cnt <= 16'h0;
          else if (tsp_sda_cnt >= t_sp_cnt)
          begin
              sda_filtered <= cSDA[1];
              tsp_sda_cnt <= 16'h0;
          end
          else
              tsp_sda_cnt <= tsp_sda_cnt + 16'h1;
      end
      else
      begin
          scl_filtered <= &fSCL[2:1] | &fSCL[1:0] |
                          (fSCL[2] & fSCL[0]);
          sda_filtered <= &fSDA[2:1] | &fSDA[1:0] |
                          (fSDA[2] & fSDA[0]);
          tsp_scl_cnt <= 16'h0;
          tsp_sda_cnt <= 16'h0;
      end

endmodule

#!/usr/bin/env python3
"""Make a simulation-only copy of m_legacy_i2c_dma_cdc.sv with a metastability model on the first flop of each synchronizer.

Model: when the asynchronous input changed less than APERTURE_PS before the sampling edge, the flop resolves randomly to the
old or the new value (the two outcomes of a metastable flop that settles within the cycle). Everything else is unchanged;
the file under logical\\ is not modified. The copy is used by run_meta.sh together with the real RTL of the other modules."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "logical", "m_legacy_i2c_dma_cdc.sv"))
DST = os.path.join(HERE, "m_legacy_i2c_dma_cdc_meta.sv")

s = open(SRC, encoding="utf-8", errors="ignore").read()
nl = chr(10)
s = s.replace(chr(13), "")


def rep(a, b):
    global s
    assert a in s, a[:70]
    s = s.replace(a, b, 1)


rep("`timescale 1ns/1ps", "`timescale 1ps/1ps")
# model declarations inside the channel module, right after the reset-release logic declarations
decl = """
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
"""
rep("    // I2C request is a held level.", decl + "    // I2C request is a held level.")
rep("req_sync_dma <= {req_sync_dma[0], i_core_req};", "req_m = meta_pick(i_core_req, req_old, t_req, $time); if (req_m !== i_core_req) meta_hits_req = meta_hits_req + 1; req_sync_dma <= {req_sync_dma[0], req_m};")
rep("ack_sync_dma <= {ack_sync_dma[0], ack_toggle_i2c};", "ack_m = meta_pick(ack_toggle_i2c, ack_old, t_ack, $time); if (ack_m !== ack_toggle_i2c) meta_hits_ack = meta_hits_ack + 1; ack_sync_dma <= {ack_sync_dma[0], ack_m};")
rep("clr_sync_i2c <= {clr_sync_i2c[0], clr_toggle_dma};", "clr_m = meta_pick(clr_toggle_dma, clr_old, t_clr, $time); if (clr_m !== clr_toggle_dma) meta_hits_clr = meta_hits_clr + 1; clr_sync_i2c <= {clr_sync_i2c[0], clr_m};")
open(DST, "w", encoding="utf-8", newline="\n").write(s)
print("written", DST)

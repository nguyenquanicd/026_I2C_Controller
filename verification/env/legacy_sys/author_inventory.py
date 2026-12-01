#!/usr/bin/env python3
"""Feature inventory written by the authors of the RTL (not by the verification work).

The statements are read from the file headers of logical\\*.sv: the "Description" bullets, the "Evolution History" rows of the
FU3 authors and the "Change History" log of the original OpenCores I2C master (bit and byte controller). The entries of the
change request of this work (author Claude) are left out. Every statement must be classified:
  - T: behavior with tests (the tests must exist),
  - N: not a behavior of this RTL (comment, naming, coding style, testbench model, documentation), with the reason.
An unclassified statement is an error, so a new header line cannot slip through unnoticed."""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LOGICAL = os.path.normpath(os.path.join(ROOT, "..", "logical"))
FILES = ["apb_i2c.sv", "i2c_input_filter.sv", "i2c_master_bit_ctrl.sv", "i2c_master_byte_ctrl.sv", "i2c_slave_ctrl.sv",
         "i2c_ufm_ctrl.sv", "m_legacy_i2c_dma_cdc.sv", "m_legacy_i2c_misc.sv", "m_legacy_i2c_wrap.sv"]

S = "s:tb_sys_"
MAP = [
    # (substring of the statement, tests or None, reason when None)
    ("Add FIFO DMA request/clear control", [S + "dma_tx", S + "dma_rx_slave", S + "dma_both", S + "dma_disable"], ""),
    ("Separate DMA FSM state and next-state logic", [S + "dma_disable", S + "dma_reset_i2c"], ""),
    ("Add push-pull UFm Master-write mode and pad mux", [S + "ufm", S + "combo_ufm_switch", "c:tb_ufm_write"], ""),
    ("Synchronizes the external I2C SCL and SDA inputs", [S + "spike_filter", S + "legacy_write"], ""),
    ("Preserves the legacy majority filter", [S + "spike_filter"], ""),
    ("programmable TSP stable-time filtering", [S + "spike_filter", S + "timing"], ""),
    ("programmable 7-bit/10-bit addressing", [S + "slave_rx_tx", S + "slave_10bit"], ""),
    ("Detects START/STOP on the shared filtered bus inputs", [S + "slave_rx_tx", S + "slave_stretch"], ""),
    ("address matching, single-register RX/TX, ACK generation", [S + "slave_rx_tx", S + "slave_stretch"], ""),
    ("optional slave-generated clock stretching", [S + "slave_stretch", S + "combo_irq"], ""),
    ("optional write-only General Call", [S + "general_call"], ""),
    ("Generates Ultra Fast-mode, push-pull Master-write", [S + "ufm"], ""),
    ("Drives SDA high on every ninth clock", [S + "ufm"], ""),
    ("Uses the existing programmable Master timing register values", [S + "ufm", S + "combo_ufm_switch"], ""),
    ("Separates FSM next-state, state memory, and pad-output logic", [S + "ufm"], ""),
    ("Add UFm Master transmit controller", [S + "ufm"], ""),
    ("Separate UFm FSM logic and register next values", [S + "ufm"], ""),
    ("Presents FIFO DMA requests in the DMA clock domain", [S + "dma_tx", S + "dma_tx_slow", S + "dma_tx_fast"], ""),
    ("Transfers one-cycle DMA clear pulses", [S + "dma_spurious_clr", S + "dma_tx"], ""),
    ("Initial dual-clock DMA handshake", [S + "dma_reset_dma", S + "dma_reset_i2c", S + "dma_both_fast"], ""),
    ("Provides I2C wrapper integration glue", [S + "reset_pads"], ""),
    ("Converts the active-low core SCL/SDA pad enables", [S + "reset_pads", S + "legacy_write", S + "ufm"], ""),
    ("Wrapper for the APB I2C master/slave IP", [S + "reset_pads", S + "combo_life"], ""),
    ("Provides APB bus interface for register access", [S + "reg_rw"], ""),
    ("Provides the I2C interrupt and SCL/SDA pad interfaces", [S + "int_mask", S + "legacy_write"], ""),
    ("Presents FIFO DMA handshakes in the separate DMA clock domain", [S + "dma_tx_slow", S + "dma_tx_fast", S + "dma_both"], ""),
    ("Convert core pad enables to active-high FU3 output enables", [S + "reset_pads"], ""),
    ("Expose TX/RX FIFO DMA handshakes", [S + "dma_tx", S + "dma_rx_slave"], ""),
    ("Add dual-clock DMA handshake adapter", [S + "dma_tx_fast", S + "dma_tx_slow", S + "dma_both"], ""),
    ("Initial creation", [S + "reset_pads"], ""),
    # original OpenCores change history
    ("Added clock synchronization logic", [S + "scl_stretch_master"], ""),
    ("Fixed slave_wait signal", [S + "scl_stretch_master"], ""),
    ("Fixed synopsys miss spell", None, "spelling of a tool name in a comment"),
    ("Fixed cr[0] register width", [S + "reg_rw", S + "legacy_write"], ""),
    ("Fixed ! usage instead of ~", None, "coding style of a logical versus a bitwise operator"),
    ("Fixed bit controller parameter width to 18bits", [S + "legacy_write", S + "repeated_start"], ""),
    ("fixed short scl high pulse after clock stretch", [S + "scl_stretch_master"], ""),
    ("fixed slave model not returning correct", None, "model of the testbench slave of the original project, not RTL"),
    ("arbitration lost (AL bit set), when another master controls the bus", [S + "spike_filter"], ""),
    ("Arbitration Lost generation caused by delay on the (external) sda line", [S + "arb_delayed_sda"], ""),
    ("host-acknowledge generation", [S + "legacy_read", "c:tb_burst_ack_rule"], ""),
    ("Fixed cmd_ack generation item", [S + "legacy_write"], ""),
    ("erroneous 'arbitration lost' interrupt after being reset", [S + "reset_pads"], ""),
    ("Small code simplifications", None, "code simplification without a change of behavior"),
    ("Core is now a Multimaster I2C controller", [S + "dual_arb_loss", S + "dual_arb_loss_addr", S + "dual_arb_loss_rs"], ""),
    ("Cleaned up code", None, "code clean-up without a change of behavior"),
    ("minor start/stop generation timing", [S + "legacy_write", S + "repeated_start", S + "timing"], ""),
    ("Fixed a small timing bug in the bit controller", [S + "timing", S + "legacy_write"], ""),
    ("Added verilog simulation environment", None, "simulation environment of the original project"),
    ("Fixed wb_ack_o generation bug", [S + "reset_pads"], ""),
    ("Fixed bug in the byte_controller statemachine", [S + "legacy_write", S + "legacy_read", S + "burst_read"], ""),
    ("Added headers", None, "file headers"),
    ("During a 'stop' 2 cmd_ack signals were generated", [S + "stop_start"], ""),
]


def parse(fname):
    """returns the list of (kind, statement) of one file header"""
    lines = open(os.path.join(LOGICAL, fname), encoding="utf-8", errors="ignore").read().split(chr(10))
    out = []
    mode = None
    cur = None
    for line in lines[:160]:
        s = line.strip()
        if re.match(r"\s*module\b", line):
            break
        if re.match(r"//\s*Description", s):
            mode = "D"
            cur = None
            continue
        if re.match(r"//\s*Evolution History", s):
            mode = "E"
            cur = None
            continue
        if re.match(r"//\s*Change History", s):
            mode = "C"
            cur = None
            continue
        if mode == "D":
            m = re.match(r"//\s+- (.*)", s)
            if m:
                cur = [m.group(1)]
                out.append(("D", cur))
            elif s.startswith("//") and cur is not None and re.search(r"[A-Za-z]", s) and not re.match(r"//\s*(Evolution|Date|Author)", s):
                cur[0] += " " + s[2:].strip()
        elif mode == "E":
            m = re.match(r"//\s*(20\d\d-\d\d-\d\d)\s+(\S+)\s+(.+?)\s{2,}(.*)", s)
            if m and "Claude" not in m.group(3):
                out.append(("E", [m.group(4).strip()]))
        elif mode == "C":
            if re.match(r"//\s+Revision ", s) or "$Log" in s:
                continue
            m = re.match(r"//\s{5,}(\S.*)", s)
            if m:
                for part in m.group(1).split(chr(92) + "n"):
                    part = part.strip()
                    if part and not part.startswith("$") and not part.startswith("Revision"):
                        out.append(("C", [part]))
    return [(k, v[0]) for k, v in out]


def run(core, syst):
    errors = 0
    rows = []
    seen = set()
    for f in FILES:
        for kind, text in parse(f):
            key = (f, text)
            if key in seen:
                continue
            seen.add(key)
            hit = None
            for sub, tests, why in MAP:
                if sub in text:
                    hit = (tests, why)
                    break
            if hit is None:
                print("ERROR: unclassified header statement in", f, ":", text[:90])
                errors += 1
                continue
            tests, why = hit
            if tests:
                for t in tests:
                    name = t.split(":", 1)[1]
                    ok = (name in core) if t.startswith("c:") else (name in syst)
                    if not ok:
                        print("ERROR: unknown test", t, "for", text[:60])
                        errors += 1
            rows.append((f, kind, text, tests, why))
    return rows, errors

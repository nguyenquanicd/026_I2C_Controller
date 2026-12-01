#!/usr/bin/env python3
"""Feature x test matrix of the I2C IP. Checks that every test named here exists (core tests.json, system list.txt),
that every feature has at least one test, and writes feature_matrix.md with the combined-test statistics.
usage: python feature_matrix.py"""
import json
import os
import sys

import author_inventory
import standard_inventory
import spec_inventory

NL = chr(10)
BS = chr(92)
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)

# core tests (verification/tests.json) are written c:<name>, system tests s:<name>
FEATURES = [
    # id, group, feature, tests
    ("F01", "Master", "single-byte write with the command register (legacy)", ["c:tb_legacy_write", "s:tb_sys_legacy_write", "s:tb_sys_repeated_start", "s:tb_sys_int_mask", "s:tb_sys_combo_random"]),
    ("F02", "Master", "single-byte read, ACK or NACK chosen per byte", ["c:tb_legacy_read", "s:tb_sys_legacy_read", "s:tb_sys_repeated_start", "s:tb_sys_combo_irq"]),
    ("F03", "Master", "repeated START", ["s:tb_sys_repeated_start", "s:tb_sys_combo_life", "s:tb_sys_dma_both"]),
    ("F04", "Master", "STOP and bus release", ["s:tb_sys_legacy_write", "s:tb_sys_burst_write", "s:tb_sys_combo_life"]),
    ("F05", "Master", "TX FIFO mode (one queued byte per write command)", ["c:tb_legacy_fifo", "s:tb_sys_fifo_flags", "s:tb_sys_combo_life"]),
    ("F06", "Master", "RX FIFO mode (received bytes queued)", ["c:tb_legacy_fifo", "s:tb_sys_fifo_flags", "s:tb_sys_combo_irq"]),
    ("F07", "Master burst", "burst write with one interrupt", ["c:tb_burst_write", "s:tb_sys_burst_write", "s:tb_sys_dma_tx", "s:tb_sys_combo_life", "s:tb_sys_combo_random", "s:tb_sys_combo_reset", "s:tb_sys_combo_ufm_switch"]),
    ("F08", "Master burst", "burst read with automatic ACK and last NACK", ["c:tb_burst_read", "s:tb_sys_burst_read", "s:tb_sys_dma_both", "s:tb_sys_combo_life", "s:tb_sys_combo_random"]),
    ("F09", "Master burst", "stall (SCL low) while the TX FIFO is empty or the RX FIFO is full", ["c:tb_burst_stall_tx", "c:tb_burst_stall_rx", "s:tb_sys_dma_rx_stall", "s:tb_sys_combo_random"]),
    ("F10", "Master burst", "data NACK abort: flush, requested STOP, abort status", ["c:tb_burst_nack_abort", "c:tb_abort_flush", "s:tb_sys_burst_nack", "s:tb_sys_combo_life"]),
    ("F11", "Master burst", "address NACK flag and burst abort", ["c:tb_burst_addr_nack", "s:tb_sys_addr_nack"]),
    ("F12", "Master burst", "interrupt acknowledge during a burst keeps it running", ["c:tb_burst_iack_keep", "s:tb_sys_combo_life"]),
    ("F13", "Master burst", "burst register: length, bytes left, run and abort bits, ACK rule, ignored without FIFO", ["c:tb_burst_misc", "c:tb_burst_ack_rule", "s:tb_sys_reg_rw", "s:tb_sys_combo_life"]),
    ("F14", "Timing", "clock prescaler", ["s:tb_sys_legacy_write", "s:tb_sys_reg_rw"]),
    ("F15", "Timing", "programmable timing mode (tlow, thigh, thd_sta, tsu_sta, thd_dat, tsu_sto, tbuf)", ["s:tb_sys_timing", "s:tb_sys_timing2", "s:tb_sys_combo_life", "s:tb_sys_combo_reset", "s:tb_sys_combo_ufm_switch"]),
    ("F16", "Timing", "input spike filter (legacy majority filter and programmable tsp)", ["s:tb_sys_spike_filter", "s:tb_sys_timing", "s:tb_sys_combo_life", "s:tb_sys_combo_reset"]),
    ("F17", "Master", "SCL stretching by an external slave", ["s:tb_sys_scl_stretch_master", "s:tb_sys_combo_life"]),
    ("F18", "Master", "arbitration loss in a data byte", ["c:tb_dual_burst_arb_loss", "s:tb_sys_dual_arb_loss", "s:tb_sys_combo_life"]),
    ("F19", "Master", "arbitration loss in the address byte", ["c:tb_dual_arb_loss_addr", "s:tb_sys_dual_arb_loss_addr", "c:tb_dual_arb_loss_rs", "s:tb_sys_dual_arb_loss_rs"]),
    ("F20", "Master", "rejected command on an empty TX FIFO (cmd_err)", ["c:tb_fix_cmd_err", "s:tb_sys_combo_irq"]),
    ("F21", "Master", "UFm push-pull mode", ["c:tb_ufm_write", "s:tb_sys_ufm", "s:tb_sys_combo_ufm_switch"]),
    ("F22", "Slave", "7-bit address receive", ["c:tb_slave_single", "s:tb_sys_slave_rx_tx", "s:tb_sys_combo_life", "s:tb_sys_combo_random"]),
    ("F23", "Slave", "transmit from the TX register", ["c:tb_slave_single", "s:tb_sys_slave_rx_tx", "s:tb_sys_combo_irq"]),
    ("F24", "Slave", "transmit from the TX FIFO", ["c:tb_dual_slave_read_fifo", "s:tb_sys_dma_tx_slave", "s:tb_sys_combo_life", "s:tb_sys_combo_random"]),
    ("F25", "Slave", "receive into the RX FIFO", ["s:tb_sys_dma_rx_slave", "s:tb_sys_combo_life", "s:tb_sys_combo_random"]),
    ("F26", "Slave", "stretch while the TX byte is missing", ["s:tb_sys_slave_stretch", "s:tb_sys_combo_life"]),
    ("F27", "Slave", "stretch while the received byte is unread (RX FIFO off)", ["s:tb_sys_combo_irq"]),
    ("F28", "Slave", "general call", ["s:tb_sys_general_call", "s:tb_sys_combo_life"]),
    ("F29", "Slave", "10-bit address, write", ["s:tb_sys_slave_10bit", "s:tb_sys_combo_life"]),
    ("F30", "Slave", "10-bit address, read after a repeated START", ["s:tb_sys_slave_10bit", "s:tb_sys_combo_life"]),
    ("F31", "Slave", "status events: address match, rx_valid, tx_done, stop, master_nack, general call, 10-bit match", ["s:tb_sys_slave_stretch", "s:tb_sys_general_call", "s:tb_sys_slave_10bit", "s:tb_sys_combo_irq", "s:tb_sys_combo_life"]),
    ("F32", "Dual role", "dual-role: slave paused while the master owns the bus, released after STOP, abort or loss", ["c:tb_dual_master_legacy", "c:tb_dual_self_addr", "c:tb_dual_slave_then_master", "c:tb_dual_burst_release", "c:tb_dual_burst_abort_release", "s:tb_sys_dual_dma_mix", "s:tb_sys_combo_life", "s:tb_sys_combo_random"]),
    ("F33", "FIFO", "TX FIFO flags: full, empty, watermark, overflow, flush", ["c:tb_fix_tx_ovf", "s:tb_sys_fifo_flags", "s:tb_sys_combo_irq"]),
    ("F34", "FIFO", "RX FIFO flags: full, empty, watermark, overflow, flush", ["c:tb_fix_rx_ovf", "s:tb_sys_fifo_flags", "s:tb_sys_combo_irq"]),
    ("F35", "Interrupt", "sources, IEN mask, acknowledge, pin level", ["s:tb_sys_int_mask", "s:tb_sys_combo_irq", "s:tb_sys_combo_life"]),
    ("F36", "Interrupt", "sticky NACK, arbitration and error flags cleared by IACK or START", ["c:tb_burst_nack_abort", "s:tb_sys_addr_nack", "s:tb_sys_combo_life"]),
    ("F37", "DMA", "TX DMA request and clear handshake", ["s:tb_sys_dma_tx", "s:tb_sys_dma_both", "s:tb_sys_dma_random", "s:tb_sys_combo_life", "s:tb_sys_combo_random", "s:tb_sys_combo_reset", "s:tb_sys_combo_ufm_switch"]),
    ("F38", "DMA", "RX DMA request and clear handshake", ["s:tb_sys_dma_both", "s:tb_sys_dma_rx_slave", "s:tb_sys_dma_rx_stall", "s:tb_sys_combo_life", "s:tb_sys_combo_random"]),
    ("F39", "DMA", "DMA clock ratios (slow, default, fast)", ["s:tb_sys_dma_tx_slow", "s:tb_sys_dma_tx_fast", "s:tb_sys_dma_both_slow", "s:tb_sys_dma_both_fast", "s:tb_sys_combo_random_slow", "s:tb_sys_combo_random_fast"]),
    ("F40", "DMA", "request follows the DMA bit, the core enable and the FIFO flush", ["s:tb_sys_dma_disable"]),
    ("F41", "DMA", "reset of either clock domain during a handshake", ["s:tb_sys_dma_reset_i2c", "s:tb_sys_dma_reset_dma"]),
    ("F42", "DMA", "spurious or long CLR pulses", ["s:tb_sys_dma_spurious_clr"]),
    ("F43", "Registers", "register map: read/write, widths, reset values, unmapped offsets, clock counter", ["c:tb_reset_regs", "s:tb_sys_reg_rw", "s:tb_sys_reset_pads", "s:tb_sys_combo_reset"]),
    ("F44", "Wrapper", "pad enables active high from the misc block, open-drain pads", ["s:tb_sys_reset_pads", "s:tb_sys_legacy_write", "s:tb_sys_ufm", "s:tb_sys_combo_ufm_switch"]),
    ("F45", "Wrapper", "reset in the middle of a transfer", ["s:tb_sys_reset_mid_burst", "s:tb_sys_combo_reset"]),
    ("F46", "Wrapper", "APB protocol: PREADY always 1, PSLVERR always 0", ["s:tb_sys_reset_pads"]),
    ("F47", "Master", "no false arbitration loss while the DUT itself drives 0 (ACK bit, other master also low)", ["c:tb_dual_arb_loss_rs", "s:tb_sys_dual_arb_loss_rs"]),
    ("F48", "Master", "arbitration loss on the NACK bit of a master read, and in the address after a repeated START", ["c:tb_dual_arb_loss_rs", "s:tb_sys_dual_arb_loss_rs"]),
    ("F49", "Master", "a STOP command completes with a single acknowledge: a START written right after it is not cancelled", ["s:tb_sys_stop_start"]),
    ("F50", "Master", "arbitration loss is detected when the external SDA line changes late", ["s:tb_sys_arb_delayed_sda"]),
    ("F51", "Master", "a reset pulse shorter than 3 clocks raises no false arbitration-lost flag or interrupt", ["s:tb_sys_reset_pads"]),
    ("F52", "Master", "another master's START and STOP while the DUT is idle do not set the arbitration-lost flag", ["s:tb_sys_spike_filter"]),
    ("F53", "Master", "no short SCL high pulse after a clock stretch by the slave", ["s:tb_sys_scl_stretch_master"]),
]

# tests that count as combined (cover at least five features by design)
def load_tests():
    core = {t["name"] for t in json.load(open(os.path.join(ROOT, "tests.json"), encoding="utf-8"))}
    syst = set()
    for line in open(os.path.join(HERE, "list.txt"), encoding="utf-8"):
        if line.strip():
            syst.add(line.split()[0])
    return core, syst


def main():
    core, syst = load_tests()
    errors = 0
    per_test = {}
    for fid, grp, text, tests in FEATURES:
        if not tests:
            print("ERROR: feature without a test:", fid); errors += 1
        for t in tests:
            kind, name = t.split(":", 1)
            ok = (name in core) if kind == "c" else (name in syst)
            if not ok:
                print("ERROR: unknown test", t, "in", fid); errors += 1
            per_test.setdefault(t, []).append(fid)
    combo = sorted(((len(v), k) for k, v in per_test.items() if len(v) >= 5), reverse=True)
    lines = []
    lines.append("# Feature x test matrix (I2C IP, modified RTL)\n")
    lines.append("Generated by `verification/sys/feature_matrix.py`; the script checks that every named test exists "
                 "(`verification/tests.json`, `verification/sys/list.txt`) and that every feature has at least one test.\n")
    lines.append("`c:` = core test (`verification/tests/tb_i2c.sv`), `s:` = system test (`verification/sys/tb_sys.sv`).\n")
    lines.append("## Features and the tests that cover them\n")
    lines.append("| ID | Group | Feature | Tests | Count |")
    lines.append("|---|---|---|---|---|")
    for fid, grp, text, tests in FEATURES:
        lines.append("| %s | %s | %s | %s | %d |" % (fid, grp, text, ", ".join("`%s`" % t for t in tests), len(tests)))
    lines.append("\n## Combined tests (more than one feature per test)\n")
    lines.append("Features touched per test, counted from the table above (tests with five or more features):\n")
    lines.append("| Test | Features | Count |")
    lines.append("|---|---|---|")
    for n, k in combo:
        lines.append("| `%s` | %s | %d |" % (k, ", ".join(per_test[k]), n))
    multi = sum(1 for v in per_test.values() if len(v) >= 2)
    lines.append("\n%d features, %d distinct tests named, %d of them cover two or more features, %d cover five or more.\n" % (
        len(FEATURES), len(per_test), multi, len(combo)))
    rows, prow, e2 = spec_inventory.run(core, syst)
    errors += e2
    miss = spec_inventory.reference_check(rows, json.load(open(os.path.join(ROOT, "tests.json"), encoding="utf-8")), os.path.join(HERE, "list.txt"))
    for key, t in miss:
        print("ERROR: test", t, "never touches the register of", key)
    errors += len(miss)
    lines.append("\n## Specification-anchored inventory\n")
    lines.append("Registers, fields and ports are read from the tables of `review/rtl_ip_report.md` by `spec_inventory.py` (not from the list above). "
                 "A field of an rw register is covered by the read-back in `tb_sys_reg_rw`; every other field and every port has a named test.\n")
    lines.append("%d register fields (%d with a behavior test) and %d wrapper ports, all covered.\n" % (
        len(rows), sum(1 for r in rows if r[2] != [spec_inventory.RW_TEST]), len(prow)))
    lines.append("| Field | Access | Tests |")
    lines.append("|---|---|---|")
    for key, acc, tests in rows:
        lines.append("| `%s` | %s | %s |" % (key, acc, ", ".join("`%s`" % t for t in tests)))
    lines.append("\n| Port | Tests |")
    lines.append("|---|---|")
    for port, tests in prow:
        lines.append("| `%s` | %s |" % (port, ", ".join("`%s`" % t for t in tests)))
    req_rows, inst_rows, e3 = spec_inventory.report_inventory(core)
    errors += e3
    lines.append("\n## Inventory taken from the analysis of the report\n")
    lines.append("Requirement items of the test plan (8.10 of `review/rtl_ip_report.md`) and the instances of the functional analysis (section 4), "
                 "checked by `spec_inventory.py`: every requirement item has tests that exist and met their expectation in the last matrix run; "
                 "every instance is executed to at least %.0f %% of its lines by the system testbench, counting the `default:` branches of FSMs that are "
                 "proven unreachable by induction (`formal/gen_default_proof.py`) as covered.\n" % spec_inventory.LINE_MIN)
    lines.append("| Item | Tests |")
    lines.append("|---|---|")
    for item, tests in req_rows:
        lines.append("| %s | %s |" % (item, ", ".join("`%s`" % x for x in tests)))
    lines.append("\n| Instance | Module | Line coverage | Without proven-unreachable defaults |")
    lines.append("|---|---|---|---|")
    for inst, mod, f2, pct, eff, nd in inst_rows:
        if pct is None:
            lines.append("| `%s` | `%s` | no coverage data | no coverage data (run the system suite with coverage) |" % (inst, mod))
        else:
            lines.append("| `%s` | `%s` | %.1f %% | %.1f %% (%d unreachable line points) |" % (inst, mod, pct, eff, nd))
    print("report inventory: requirement items=%d instances=%d errors=%d" % (len(req_rows), len(inst_rows), e3))
    arows, e4 = author_inventory.run(core, syst)
    errors += e4
    lines.append(NL + "## Inventory written by the RTL authors" + NL)
    lines.append("`author_inventory.py` reads the statements that the authors wrote in the file headers of `logical" + BS + "*.sv`: the Description bullets, the Evolution History rows of the FU3 authors "
                 "and the Change History log of the original OpenCores I2C master (the entry of this work is left out). Each statement is either mapped to tests "
                 "(which must exist) or classified as not a behavior of this RTL with the reason; an unclassified statement is an error." + NL)
    nt = sum(1 for r in arows if r[3])
    lines.append("%d statements: %d behaviors with tests, %d not behaviors (comments, style, testbench model, documentation)." % (len(arows), nt, len(arows) - nt) + NL)
    lines.append("| File | Source | Statement | Tests or reason |")
    lines.append("|---|---|---|---|")
    src = {"D": "Description", "E": "Evolution History", "C": "Change History"}
    for f2, kind, text, tests, why in arows:
        lines.append("| `%s` | %s | %s | %s |" % (f2, src[kind], text.replace("|", "/"), ", ".join("`%s`" % x for x in tests) if tests else "not a behavior: " + why))
    print("author inventory: statements=%d behaviors=%d errors=%d" % (len(arows), nt, e4))
    srows, e5 = standard_inventory.run(core, syst)
    errors += e5
    lines.append(NL + "## Inventory from the I2C-bus specification UM10204" + NL)
    lines.append("`standard_inventory.py` classifies every section of the table of contents of the I2C-bus specification (NXP UM10204, `um10204_toc.txt`), an external and independent source: "
                 "a protocol or timing feature that the IP implements is mapped to tests (which must exist); the others are classified as not applicable with the reason "
                 "(not implemented by the IP, system-level protocol, board-level electrical design, document structure). An unclassified section is an error." + NL)
    nt2 = sum(1 for r in srows if r[2] == "T")
    ng = sum(1 for r in srows if r[2] == "G")
    lines.append("%d sections: %d implemented features with tests, %d not applicable, %d grouping headings." % (len(srows), nt2, len(srows) - nt2 - ng, ng) + NL)
    lines.append("| Section | Title | Tests or reason |")
    lines.append("|---|---|---|")
    for num, title, kind, val in srows:
        if kind == "T":
            lines.append("| %s | %s | %s |" % (num, title, ", ".join("`%s`" % x for x in val)))
        elif kind == "G":
            lines.append("| %s | %s | grouping heading |" % (num, title))
        else:
            lines.append("| %s | %s | not applicable: %s |" % (num, title, val))
    print("standard inventory: sections=%d implemented=%d errors=%d" % (len(srows), nt2, e5))
    print("spec inventory: fields=%d ports=%d errors=%d" % (len(rows), len(prow), e2))
    open(os.path.join(HERE, "feature_matrix.md"), "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("features=%d tests=%d multi-feature=%d five-or-more=%d errors=%d" % (len(FEATURES), len(per_test), multi, len(combo), errors))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())

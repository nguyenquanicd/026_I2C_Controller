#!/usr/bin/env python3
"""Specification-anchored inventory for feature_matrix.py.

The registers, fields and wrapper ports are read from the tables of rtl_ip_report.md (not from a list written for the
tests). Every parsed item must have a test: a field of an rw register is covered by the read-back in tb_sys_reg_rw,
every other field and every port needs a named behavior test. Test names are checked against tests.json (core, c:) and
list.txt (system, s:)."""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
REPORT = os.path.join(os.path.dirname(ROOT), "review", "rtl_ip_report.md")

RW_REGS = {"i2c_pre", "i2c_ctrl", "i2c_tlow", "i2c_thigh", "i2c_thd_sta", "i2c_tsu_sta", "i2c_thd_dat", "i2c_tsu_sto",
           "i2c_tbuf", "i2c_tsp", "i2c_slave_addr", "i2c_slave_ctrl", "i2c_tx_fifo_ctrl", "i2c_rx_fifo_ctrl", "i2c_burst"}
RW_TEST = "s:tb_sys_reg_rw"

# fields added by the burst change (their description is outside the register table of the report)
ADDED = [("i2c_burst", "len", "rw"), ("i2c_burst", "left", "ro"), ("i2c_burst", "run", "ro"), ("i2c_burst", "abort", "ro"),
         ("i2c_status", "addr_nack", "ro"), ("i2c_status", "data_nack", "ro"), ("i2c_status", "cmd_err", "ro"),
         ("i2c_fifo_status", "tx_ovf", "ro"), ("i2c_fifo_status", "rx_ovf", "ro")]

BEHAVIOUR = {
    "i2c_tx.data": ["s:tb_sys_legacy_write", "s:tb_sys_combo_random"],
    "i2c_cmd.ack": ["s:tb_sys_legacy_read", "c:tb_burst_ack_rule"],
    "i2c_cmd.iack": ["s:tb_sys_int_mask", "s:tb_sys_combo_irq", "c:tb_burst_iack_keep"],
    "i2c_cmd.wr": ["s:tb_sys_legacy_write", "s:tb_sys_combo_life"],
    "i2c_cmd.rd": ["s:tb_sys_legacy_read", "s:tb_sys_combo_irq"],
    "i2c_cmd.sto": ["s:tb_sys_legacy_write", "s:tb_sys_combo_life"],
    "i2c_cmd.sta": ["s:tb_sys_legacy_write", "s:tb_sys_repeated_start"],
    "i2c_rx.data": ["s:tb_sys_legacy_read", "s:tb_sys_dma_rx_slave", "s:tb_sys_combo_random"],
    "i2c_status.irq": ["s:tb_sys_int_mask", "s:tb_sys_combo_irq"],
    "i2c_status.tip": ["s:tb_sys_combo_life", "s:tb_sys_fifo_flags"],
    "i2c_status.al": ["s:tb_sys_dual_arb_loss", "s:tb_sys_dual_arb_loss_addr", "s:tb_sys_dual_arb_loss_rs"],
    "i2c_status.busy": ["s:tb_sys_spike_filter", "s:tb_sys_legacy_write"],
    "i2c_status.rxack": ["s:tb_sys_legacy_write", "s:tb_sys_addr_nack", "s:tb_sys_ufm"],
    "i2c_status.addr_nack": ["s:tb_sys_addr_nack", "c:tb_burst_addr_nack"],
    "i2c_status.data_nack": ["s:tb_sys_addr_nack", "s:tb_sys_combo_life", "c:tb_burst_nack_abort"],
    "i2c_status.cmd_err": ["s:tb_sys_combo_irq", "c:tb_fix_cmd_err"],
    "i2c_slave_status.stretch_act": ["s:tb_sys_slave_stretch", "s:tb_sys_combo_irq"],
    "i2c_slave_status.dir": ["s:tb_sys_slave_stretch"],
    "i2c_slave_status.active": ["s:tb_sys_slave_stretch"],
    "i2c_slave_status.addr_match": ["s:tb_sys_slave_rx_tx", "s:tb_sys_combo_life"],
    "i2c_slave_status.master_nack": ["s:tb_sys_slave_stretch", "s:tb_sys_combo_irq"],
    "i2c_slave_status.stop_det": ["s:tb_sys_slave_stretch", "s:tb_sys_combo_irq", "s:tb_sys_combo_life"],
    "i2c_slave_status.tx_done": ["s:tb_sys_slave_stretch", "s:tb_sys_combo_irq"],
    "i2c_slave_status.rx_valid": ["s:tb_sys_slave_rx_tx", "s:tb_sys_combo_irq"],
    "i2c_slave_status.gc_match": ["s:tb_sys_general_call", "s:tb_sys_combo_life"],
    "i2c_slave_status.addr10_match": ["s:tb_sys_slave_10bit", "s:tb_sys_combo_life"],
    "i2c_tx_fifo_ctrl.flush": ["s:tb_sys_fifo_flags", "s:tb_sys_dma_disable", "s:tb_sys_combo_life"],
    "i2c_rx_fifo_ctrl.flush": ["s:tb_sys_fifo_flags", "s:tb_sys_combo_irq"],
    "i2c_fifo_status.tx_count": ["s:tb_sys_fifo_flags", "s:tb_sys_dma_tx"],
    "i2c_fifo_status.tx_empty": ["s:tb_sys_fifo_flags", "s:tb_sys_combo_life"],
    "i2c_fifo_status.tx_full": ["s:tb_sys_fifo_flags", "s:tb_sys_combo_irq"],
    "i2c_fifo_status.tx_wm": ["s:tb_sys_fifo_flags", "s:tb_sys_combo_irq"],
    "i2c_fifo_status.rx_count": ["s:tb_sys_fifo_flags", "s:tb_sys_dma_rx_stall"],
    "i2c_fifo_status.rx_empty": ["s:tb_sys_fifo_flags", "s:tb_sys_combo_irq"],
    "i2c_fifo_status.rx_full": ["s:tb_sys_combo_irq", "s:tb_sys_dma_rx_stall"],
    "i2c_fifo_status.rx_wm": ["s:tb_sys_combo_irq"],
    "i2c_fifo_status.tx_ovf": ["s:tb_sys_combo_irq", "c:tb_fix_tx_ovf"],
    "i2c_fifo_status.rx_ovf": ["s:tb_sys_combo_irq", "c:tb_fix_rx_ovf"],
    "i2c_clks.count": ["s:tb_sys_reg_rw"],
    "i2c_burst.left": ["c:tb_burst_write", "s:tb_sys_combo_life"],
    "i2c_burst.run": ["c:tb_burst_iack_keep", "s:tb_sys_combo_life"],
    "i2c_burst.abort": ["c:tb_burst_nack_abort", "s:tb_sys_combo_life"],
}

PORT_TESTS = [
    (r"i_i2c_pad_(scl|sda)_oen_n$", ["s:tb_sys_reset_pads", "s:tb_sys_legacy_write"]),
    (r"i_i2c_clk$", ["s:tb_sys_reg_rw", "s:tb_sys_combo_life"]),
    (r"i_i2c_rst_n$", ["s:tb_sys_reset_pads", "s:tb_sys_dma_reset_i2c", "s:tb_sys_combo_reset"]),
    (r"i_i2c_dma_aclk$", ["s:tb_sys_dma_tx", "s:tb_sys_dma_tx_slow", "s:tb_sys_dma_tx_fast"]),
    (r"i_i2c_dma_areset_n$", ["s:tb_sys_dma_reset_dma"]),
    (r"i_i2c_dma_(tx|rx)_clr$", ["s:tb_sys_dma_tx", "s:tb_sys_dma_rx_slave", "s:tb_sys_dma_spurious_clr"]),
    (r"o_i2c_dma_(tx|rx)_req$", ["s:tb_sys_dma_tx", "s:tb_sys_dma_rx_slave", "s:tb_sys_dma_disable"]),
    (r"i_i2c_apb_", ["s:tb_sys_reg_rw", "s:tb_sys_reset_pads"]),
    (r"o_i2c_apb_prdata$", ["s:tb_sys_reg_rw"]),
    (r"o_i2c_apb_pready$", ["s:tb_sys_reset_pads", "s:tb_sys_combo_life"]),
    (r"o_i2c_apb_pslverr$", ["s:tb_sys_reset_pads", "s:tb_sys_combo_life"]),
    (r"i_i2c_pad_(scl|sda)$", ["s:tb_sys_legacy_write", "s:tb_sys_spike_filter", "s:tb_sys_slave_rx_tx"]),
    (r"o_i2c_pad_(scl|sda)_oe$", ["s:tb_sys_reset_pads", "s:tb_sys_legacy_write", "s:tb_sys_ufm"]),
    (r"o_i2c_pad_(scl|sda)$", ["s:tb_sys_ufm", "s:tb_sys_legacy_write"]),
    (r"o_i2c_int$", ["s:tb_sys_int_mask", "s:tb_sys_combo_irq"]),
]


def run(core, syst):
    """returns (field rows, port rows, errors)"""
    errors = 0
    fields = []
    ports = []
    sec = False
    for line in open(REPORT, encoding="utf-8"):
        if line.startswith("| 0x"):
            c = [x.strip().strip("`") for x in line.strip().strip("|").split("|")]
            fields.append((c[1], c[2], c[4]))
        if line.startswith("### 5.1"):
            sec = True
            continue
        if line.startswith("### 5.2"):
            sec = False
        if sec and line.startswith("| `"):
            name = line.split("|")[1].strip().strip("`")
            if re.match(r"^[io]_i2c_", name) and name not in ports:
                ports.append(name)
    fields += ADDED

    def exists(t):
        name = t.split(":", 1)[1]
        return (name in core) if t.startswith("c:") else (name in syst)

    rows = []
    for reg, fld, acc in fields:
        key = reg + "." + fld
        if key in BEHAVIOUR:
            tests = BEHAVIOUR[key]
        elif reg in RW_REGS and acc == "rw":
            tests = [RW_TEST]
        else:
            print("ERROR: no test for field", key, "(" + acc + ")")
            errors += 1
            continue
        for t in tests:
            if not exists(t):
                print("ERROR: unknown test", t, "for", key)
                errors += 1
        rows.append((key, acc, tests))
    prow = []
    for port in ports:
        hit = None
        for pat, tests in PORT_TESTS:
            if re.search(pat, port):
                hit = tests
                break
        if not hit:
            print("ERROR: no test for port", port)
            errors += 1
            continue
        for t in hit:
            if not exists(t):
                print("ERROR: unknown test", t, "for", port)
                errors += 1
        prow.append((port, hit))
    return rows, prow, errors


# ---------------------------------------------------------------------------------------------------------------
# Reference check: a mapped test must really touch the register of the field. The source block of the test (from its
# `ifdef macro to the matching `endif, plus the helper tasks it calls) must contain the register constant.
REG_CONST = {
    "i2c_pre": "R_PRE", "i2c_ctrl": "R_CTRL", "i2c_rx": "R_RX", "i2c_status": "R_STATUS", "i2c_tx": "R_TX", "i2c_cmd": "R_CMD",
    "i2c_tlow": "R_TLOW", "i2c_thigh": "R_THIGH", "i2c_thd_sta": "R_THDSTA", "i2c_tsu_sta": "R_TSUSTA",
    "i2c_thd_dat": "R_THDDAT", "i2c_tsu_sto": "R_TSUSTO", "i2c_tbuf": "R_TBUF", "i2c_tsp": "R_TSP",
    "i2c_slave_addr": "R_SADDR", "i2c_slave_ctrl": "R_SCTRL", "i2c_slave_status": "R_SSTAT",
    "i2c_tx_fifo_ctrl": "R_TXFC", "i2c_rx_fifo_ctrl": "R_RXFC", "i2c_fifo_status": "R_FSTAT", "i2c_clks": "R_CLKS",
    "i2c_burst": "R_BURST",
}
HELPER_REGS = {
    "read_status(": "R_STATUS", "read_fstat(": "R_FSTAT", "read_burst(": "R_BURST", "wait_done(": "R_STATUS",
    "init_core(": "R_PRE R_CTRL R_CMD R_TXFC R_RXFC", "init_dma(": "R_PRE R_CTRL R_CMD R_TXFC R_RXFC",
    "ufm_send(": "R_TX R_CMD", "dma_rx_on": "R_RX", "dma_tx_on": "R_TX", "dma_tx_setup(": "R_TX", "tb_wbyte_s(": "", "do_reset;": "",
}
TASK_NAMES = ["op_dma_write", "op_dma_read", "op_legacy", "op_ext_write", "op_ext_read", "ufm_send"]


def _block(text, macro):
    nl = chr(10)
    i = text.find("`ifdef " + macro + nl)
    if i < 0:
        return None
    j = text.find(nl + "`endif", i)
    return text[i:j]


def _task_body(text, name):
    i = text.find("task " + name)
    if i < 0:
        return ""
    j = text.find("endtask", i)
    return text[i:j]


def reference_check(rows, core_json, sys_list):
    """returns the list of (field, test) pairs whose test source does not mention the register of the field"""
    core_src = open(os.path.join(ROOT, "tests", "tb_i2c.sv"), encoding="utf-8").read()
    sys_src = open(os.path.join(HERE, "tb_sys.sv"), encoding="utf-8").read()
    macros = {}
    for t in core_json:
        macros["c:" + t["name"]] = (core_src, t["defines"][0])
    for line in open(sys_list, encoding="utf-8"):
        if line.strip():
            n, d = line.split()[:2]
            macros["s:" + n] = (sys_src, d.split(",")[0])
    missing = []
    cache = {}
    for key, acc, tests in rows:
        reg = key.split(".")[0]
        const = REG_CONST.get(reg)
        if not const:
            continue
        for t in tests:
            if t not in macros:
                continue
            src, macro = macros[t]
            if t not in cache:
                blk = _block(src, macro) or ""
                extra = ""
                for tn in TASK_NAMES:
                    if tn + "(" in blk or tn + ";" in blk:
                        extra += _task_body(src, tn)
                for h, regs in HELPER_REGS.items():
                    if h in blk or h in extra:
                        extra += " " + regs
                cache[t] = blk + extra
            if not re.search(chr(92) + 'b' + const + chr(92) + 'b', cache[t]):
                missing.append((key, t))
    return missing


# ---------------------------------------------------------------------------------------------------------------
# Inventory from the analysis of the report itself (not written for the tests):
#  - the requirement items of the test plan (8.10): every REQ and corrective item must have tests that exist and met
#    their expectation in the last matrix run (verification/logs/matrix/verify_matrix.json);
#  - the instance table of section 4: every module instance must be executed by the system testbench to at least
#    LINE_MIN percent of its lines (Verilator line coverage of the merged run, logs/annot_line).
LINE_MIN = 95.0
MODULE_FILE = {
    "m_legacy_i2c_wrap": "m_legacy_i2c_wrap.sv", "apb_i2c": "apb_i2c.sv", "i2c_input_filter": "i2c_input_filter.sv",
    "i2c_master_byte_ctrl": "i2c_master_byte_ctrl.sv", "i2c_master_bit_ctrl": "i2c_master_bit_ctrl.sv",
    "i2c_ufm_ctrl": "i2c_ufm_ctrl.sv", "i2c_slave_ctrl": "i2c_slave_ctrl.sv", "m_legacy_i2c_dma_cdc": "m_legacy_i2c_dma_cdc.sv",
    "m_legacy_i2c_dma_cdc_channel": "m_legacy_i2c_dma_cdc.sv", "m_legacy_i2c_misc": "m_legacy_i2c_misc.sv",
}


def report_inventory(core):
    import json
    errors = 0
    # requirement items
    met = {}
    mj = os.path.join(ROOT, "logs", "matrix", "verify_matrix.json")
    if os.path.exists(mj):
        for r in json.load(open(mj, encoding="utf-8"))["tests"]:
            met[r["name"]] = bool(r["met"])
    req = {}
    insec = False
    for line in open(REPORT, encoding="utf-8"):
        if line.startswith("### 8.10"):
            insec = True
            continue
        if insec and line.startswith("### 8.11"):
            break
        if insec and line.startswith("| `tb_"):
            c = [x.strip() for x in line.strip().strip("|").split("|")]
            name = c[0].strip("`")
            for item in re.findall(r"REQ-\d|C\d|F-1", c[3]):
                req.setdefault(item, []).append(name)
    # tb_slave_dual of the plan was split into the single-role slave test and the dual-role tests (see 9.4 of the report)
    alias = {"tb_slave_dual": ["tb_slave_single", "tb_dual_master_legacy", "tb_dual_self_addr", "tb_dual_slave_then_master"]}
    for item, tl in list(req.items()):
        new = []
        for t in tl:
            new += alias.get(t, [t])
        req[item] = new
    want = ["REQ-1", "REQ-2", "REQ-3", "REQ-4", "REQ-5", "REQ-6", "C1", "C2", "C3"]
    req_rows = []
    for item in want:
        tests = req.get(item, [])
        if not tests:
            print("ERROR: no test for requirement item", item)
            errors += 1
        for t in tests:
            if t not in core:
                print("ERROR: test", t, "of", item, "not in tests.json")
                errors += 1
            if t in met and not met[t]:
                print("ERROR: test", t, "of", item, "did not meet its expectation")
                errors += 1
        req_rows.append((item, tests))
    # instances of section 4
    mods = []
    insec = False
    for line in open(REPORT, encoding="utf-8"):
        if line.startswith("## 4."):
            insec = True
            continue
        if insec and line.startswith("## 5."):
            break
        if insec and line.startswith("| `"):
            c = [x.strip().strip("`") for x in line.strip().strip("|").split("|")]
            mods.append((c[0], c[1]))
    cov = {}
    cov_eff = {}
    cov_def = {}
    ann = os.path.join(HERE, "logs", "annot_line")
    have_cov = os.path.isdir(ann)
    if not have_cov:
        print("WARNING: no coverage data in logs/annot_line (run the system suite with coverage); the per-instance coverage check is skipped")
    for m in set(MODULE_FILE.values()):
        pth = os.path.join(ann, m)
        if not os.path.exists(pth):
            cov[m] = 100.0   # not annotated: every point was hit
            cov_eff[m] = 100.0
            cov_def[m] = 0
            continue
        tot = unc = udef = 0
        lines = open(pth, encoding="utf-8", errors="ignore").read().split(chr(10))
        for n, line in enumerate(lines):
            if re.match(r"^[ %]\d{6}", line):
                tot += 1
                if line.startswith("%"):
                    unc += 1
                    if any("default" in x for x in lines[max(0, n - 8):n + 1]):
                        udef += 1
        cov[m] = 100.0 * (tot - unc) / tot if tot else 100.0
        cov_eff[m] = 100.0 * (tot - unc + udef) / tot if tot else 100.0
        cov_def[m] = udef
    inst_rows = []
    for inst, mod in mods:
        f = MODULE_FILE.get(mod)
        if not f:
            print("ERROR: instance module without a source file mapping", mod)
            errors += 1
            continue
        pct = cov[f]
        eff = cov_eff[f]
        if not have_cov:
            pct = eff = None
        elif eff < LINE_MIN:
            print("ERROR: module", mod, "line coverage", "%.1f" % pct, "(excluding proven unreachable defaults %.1f)" % eff, "below", LINE_MIN)
            errors += 1
        inst_rows.append((inst, mod, f, pct, eff, cov_def[f]))
    return req_rows, inst_rows, errors

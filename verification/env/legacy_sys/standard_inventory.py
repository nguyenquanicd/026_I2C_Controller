#!/usr/bin/env python3
"""Feature inventory taken from the I2C-bus specification UM10204 (NXP), an independent external source.

um10204_toc.txt holds the section numbers and titles of the standard (extracted from the bookmarks of the public PDF). Every
section is classified:
  T: a protocol or timing feature that this IP implements: the tests that show it,
  N: not applicable to this IP, with the reason (not implemented by the IP and stated as such in the report, system-level
     protocol built on I2C, board-level electrical design, document structure).
An unclassified section is an error. The classification of N entries is a statement about the scope of the IP; the IP does not
claim Hs-mode, device ID, bus clear, software reset or SMBus time-out."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
TOC = os.path.join(HERE, "um10204_toc.txt")
S = "s:tb_sys_"

T = {
    "3.1.1": [S + "reset_pads", S + "legacy_write", S + "ufm"],
    "3.1.3": [S + "legacy_write", S + "burst_write", S + "slave_rx_tx"],
    "3.1.4": [S + "legacy_write", S + "repeated_start", S + "spike_filter", S + "stop_start"],
    "3.1.5": [S + "legacy_write", S + "legacy_read"],
    "3.1.6": [S + "legacy_read", S + "addr_nack", S + "burst_nack", "c:tb_burst_ack_rule"],
    "3.1.7": [S + "scl_stretch_master"],
    "3.1.8": [S + "dual_arb_loss", S + "dual_arb_loss_addr", S + "dual_arb_loss_rs", S + "arb_delayed_sda"],
    "3.1.9": [S + "scl_stretch_master", S + "slave_stretch", S + "combo_irq"],
    "3.1.10": [S + "legacy_write", S + "legacy_read", S + "slave_rx_tx"],
    "3.1.11": [S + "slave_10bit", S + "combo_life"],
    "3.1.13": [S + "general_call", S + "combo_life"],
    "3.2.1": [S + "ufm"],
    "3.2.3": [S + "ufm"],
    "3.2.4": [S + "ufm", S + "combo_ufm_switch"],
    "3.2.5": [S + "ufm"],
    "3.2.6": [S + "ufm"],
    "3.2.7": [S + "ufm"],
    "5.1": [S + "timing", S + "timing2", S + "legacy_write"],
    "5.2": [S + "timing", S + "timing2"],
    "5.4": [S + "ufm", S + "combo_ufm_switch"],
    "6.1": [S + "timing", S + "timing2", S + "spike_filter"],
    "6.3": [S + "ufm"],
}
NA_UFM = "Ultra Fast-mode is a write-only push-pull mode: the UFm controller sends the bytes that software writes and has no target role, so the address, reserved-address, general-call, software-reset, START-byte, unresponsive-target-reset and device-ID rules of this section belong to the software and the targets"
N = {
    "3.1.2": "logic levels and thresholds are properties of the pad cells and the board, not of the RTL",
    "3.1.12": "reserved addresses are a system address plan; the slave claims only its programmed address, the general call and the 10-bit header (tested), and the IP has no further hardware for them",
    "3.1.14": "the software reset command is not implemented in hardware: the second byte 06 of a general call is delivered to software (the general-call test receives it)",
    "3.1.15": "the START byte is not implemented in hardware: the master can send the byte 01 by software and the slave does not answer it unless it is programmed as its address",
    "3.1.16": "bus clear (nine clock pulses) is not implemented in hardware",
    "3.1.17": "the device ID procedure is not implemented in hardware",
    "3.2.2": "logic levels are properties of the pad cells and the board",
    "3.2.8": NA_UFM, "3.2.9": NA_UFM, "3.2.10": NA_UFM, "3.2.11": NA_UFM, "3.2.12": NA_UFM, "3.2.13": NA_UFM, "3.2.14": NA_UFM,
    "5.3": "Hs-mode is not implemented by this IP (bus speeds are set by the prescaler or the timing registers)",
    "6.2": "electrical and timing specification of Hs-mode devices: Hs-mode is not implemented",
}
GROUP = {"3", "3.1", "3.2", "5", "6"}   # headings that only group subsections (each subsection is classified)
# whole chapters or groups of sections classified by prefix
N_PREFIX = [
    ("1", "document structure (introduction)"),
    ("2", "document structure (benefits of the bus, no protocol requirement)"),
    ("4", "uses of I2C by system-level protocols (CBUS, SMBus, PMBus, IPMI, ATCA, DDC): defined above the I2C layer; the SMBus time-out is not implemented in hardware"),
    ("5.3", "Hs-mode is not implemented by this IP"),
    ("7", "board-level electrical connection of the bus lines (pull-up sizing, bus capacitance, protection resistors, wiring)"),
    ("8", "abbreviations"),
    ("9", "overview of MIPI I3C, another protocol"),
    ("10", "legal information"),
    ("Tables", "document structure"),
    ("Figures", "document structure"),
    ("Contents", "document structure"),
]


def sections():
    out = []
    for line in open(TOC, encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        num, title, page = line.rstrip("\n").split("|")
        out.append((num, title))
    return out


def classify(num):
    if num in GROUP:
        return ("G", "grouping heading: its subsections are classified")
    if num in T:
        return ("T", T[num])
    if num in N:
        return ("N", N[num])
    for pre, why in N_PREFIX:
        if num == pre or num.startswith(pre + "."):
            return ("N", why)
    return None


def run(core, syst):
    errors = 0
    rows = []
    for num, title in sections():
        c = classify(num)
        if c is None:
            print("ERROR: section of UM10204 not classified:", num, title)
            errors += 1
            continue
        kind, val = c
        if kind == "T":
            for t in val:
                name = t.split(":", 1)[1]
                ok = (name in core) if t.startswith("c:") else (name in syst)
                if not ok:
                    print("ERROR: unknown test", t, "for section", num)
                    errors += 1
        rows.append((num, title, kind, val))
    return rows, errors

#!/usr/bin/env python3
"""Patch build_report.py and make_regs.py from plan version 1 to plan version 2.

Purpose: add the refinements from the commercial-controller study (REQ-5, REQ-6) and the corrective items C1..C4.
Usage:   python patch_v2.py   (run once in the work folder)
Exit:    0 ok; 1 when an anchor is missing.
"""
import os

W = os.path.dirname(os.path.abspath(__file__))


def patch(fname, pairs):
    p = os.path.join(W, fname)
    s = open(p, encoding='utf-8').read()
    for a, b in pairs:
        if a not in s:
            raise SystemExit('missing anchor in %s: %s' % (fname, a[:70]))
        s = s.replace(a, b, 1)
    open(p, 'w', encoding='utf-8').write(s)


# ------------------------------------------------------------------ make_regs.py
patch('make_regs.py', [
    ("""            r['fields'] = [x for x in r['fields'] if not (x['name'] == 'reserved' and x['bits'] == '[4:2]')]
            r['fields'].insert(2, {'name': 'reserved', 'bits': '[2]', 'type': 'ro', 'reset': '0x0', 'description': ''})
            r['fields'].insert(3, f('addr_nack'""",
     """            r['fields'] = [x for x in r['fields'] if not (x['name'] == 'reserved' and x['bits'] == '[4:2]')]
            r['fields'].insert(2, f('cmd_err', '[2]', 'ro', '0x0', 'Command rejected flag. Set when a command with wr set was ignored because the TX FIFO is enabled and empty; cleared by iack of i2c_cmd or by the next accepted write command.', 'Software reads it when a command seems to have no effect.',
                                    ['0x0 no rejected command (reset value);', '0x1 a write command was ignored'], 'none', 'None.'))
            r['fields'].insert(3, f('addr_nack'"""),
    ("""    reg('i2c_burst', '0x54'""",
     """        if r['name'] == 'i2c_fifo_status':
            for x in r['fields']:
                if x['name'] == 'reserved' and x['bits'] == '[7]':
                    x.update(f('tx_ovf', '[7]', 'ro', '0x0', 'TX overflow flag. Set when software wrote i2c_tx while the TX FIFO was full and the byte was dropped; cleared by iack of i2c_cmd or by a TX FIFO flush.', 'Software checks it after it queues data.',
                               ['0x0 no overflow (reset value);', '0x1 a TX byte was dropped'], 'none', 'None.'))
                if x['name'] == 'reserved' and x['bits'] == '[15]':
                    x.update(f('rx_ovf', '[15]', 'ro', '0x0', 'RX overrun flag. Set when a received master byte was dropped because the RX FIFO was full; cleared by iack of i2c_cmd or by an RX FIFO flush.', 'Software checks it after a receive transfer.',
                               ['0x0 no overrun (reset value);', '0x1 a received byte was dropped'], 'none', 'None.'))
    reg('i2c_burst', '0x54'"""),
])

# ------------------------------------------------------------------ build_report.py
patch('build_report.py', [
    ("— automatic multi-byte burst and NACK status — plan version 1", "— automatic multi-byte burst, NACK status and corrective items — plan version 2"),
    ("(2) propose further simple, useful features of commercial I2C controllers |')",
     "(2) propose further simple, useful features of commercial I2C controllers; follow-up of 2026-11-18: study how commercial MCU I2C controllers transfer, and list the bug fixes and design updates for review |')"),
    # 8.1 additions
    ("R.append('### 8.2 Mapping to the RTL\\n')",
     """R.append('**Refinements from the study of commercial MCU controllers (REQ-5, REQ-6; plan version 2).** STMicroelectronics (NBYTES, AUTOEND, RELOAD), Synopsys DesignWare (command FIFO, abort flush), NXP LPI2C (command FIFO) and Xilinx AXI IIC (START and STOP flags in the TX FIFO) all remove the per-byte command; sources and comparison are in the chat answer of 2026-11-18 (web summaries, databooks not read).\\n')
R.append('| Item | Proposal | Why |\\n|---|---|---|')
R.append('| REQ-5 (A4) | The last byte of a read burst is not acknowledged when STO is set in the command **or** the `ack` bit of CMD is 1; otherwise it is acknowledged. All other read bytes are acknowledged | Chaining two read bursts (the RELOAD case of ST, more than 255 bytes) needs an acknowledged last byte; a read followed by a repeated START needs a NACK |')
R.append('| REQ-6 (A5) | On a burst abort by NACK the TX FIFO is flushed (when enabled) | Unsent bytes would otherwise be sent by the next transfer; DesignWare flushes the TX FIFO on abort |\\n')
R.append('**Corrective items (RSC-123).** Each confirmed defect of 8.9 becomes its own item with its own approval and tests; none is applied unless you confirm it. The proposed fixes keep the data policy and only add reporting in reserved bits:\\n')
R.append('| Item | Defect | Proposed fix | Software impact |\\n|---|---|---|---|')
R.append('| C1 | BUG-001: a master byte dropped on a full RX FIFO | Sticky `rx_ovf` in FIFO_STATUS [15], set at the dropped push and cleared by IACK or the RX flush; one interrupt pulse; the byte is still dropped as before | Existing software sees the same data; reads of the reserved bit change only after an overrun |')
R.append('| C2 | BUG-002: a TX write to a full FIFO dropped silently | Sticky `tx_ovf` in FIFO_STATUS [7], cleared by IACK or the TX flush; no interrupt | Same |')
R.append('| C3 | BUG-003: a WR command on an empty TX FIFO ignored as a whole | Sticky `cmd_err` in STATUS [2], one interrupt pulse; the command is still ignored as before | Same |')
R.append('| C4 | BUG-004: FIXME comment | None proposed: reject, because only a comment in a second file would change | None |\\n')
R.append('### 8.2 Mapping to the RTL\\n')"""),
    # 8.2 extra rows
    ("R.append('| REQ-4 abort and auto-STOP | `apb_i2c` | the `r_cmd` and counter logic of REQ-1 | The abort decision uses `s_irxack` at `s_done`, available in the same place | `apb_i2c.sv:699,316-321` |\\n')",
     """R.append('| REQ-4 abort and auto-STOP | `apb_i2c` | the `r_cmd` and counter logic of REQ-1 | The abort decision uses `s_irxack` at `s_done`, available in the same place | `apb_i2c.sv:699,316-321` |')
R.append('| REQ-5 last-byte acknowledge | `apb_i2c` | `.ack_in` of the byte controller | `ack_in` is sampled at the end of a read byte | `apb_i2c.sv:696`, `i2c_master_byte_ctrl.sv:305` |')
R.append('| REQ-6 flush on abort | `apb_i2c` | `tx_fifo_flush` wire gets one more term | The flush wire already resets pointers, count and the DMA state | `apb_i2c.sv:399-400,528-533,442` |')
R.append('| C1 RX overrun flag | `apb_i2c` | flag next to `rx_fifo_push`; FIFO_STATUS [15]; interrupt term | The drop happens in this expression | `apb_i2c.sv:419-421,499,829-831` |')
R.append('| C2 TX overflow flag | `apb_i2c` | flag next to `tx_fifo_push`; FIFO_STATUS [7] | The drop happens in this expression | `apb_i2c.sv:415,494` |')
R.append('| C3 rejected command flag | `apb_i2c` | flag at the CMD write decode; STATUS [2]; interrupt term | `master_cmd_blocked` decides the rejection | `apb_i2c.sv:301-312,503,848` |\\n')"""),
    # strategy A size
    ("About 55 added and 6 changed code lines in `apb_i2c.sv` only", "About 75 added and 8 changed code lines in `apb_i2c.sv` only (burst, NACK flags, REQ-5, REQ-6)"),
    # 8.4 rows
    ("R.append('| `apb_i2c` | `apb_i2c.sv` | `master_owner` (lines 617-630)",
     "R.append('| `apb_i2c` | `apb_i2c.sv` | TX and RX FIFO control wires (lines 399-422, 494, 499) | REQ-6: one more term in `tx_fifo_flush`; C1 and C2: overflow flags set at the dropped push, FIFO_STATUS [7] and [15] | Flush on abort; overflow reporting |')\nR.append('| `apb_i2c` | `apb_i2c.sv` | `master_owner` (lines 617-630)"),
    # 8.6 additions
    ("R.append('5. A command write while a burst runs ends the burst",
     "R.append('4a. REQ-5 and REQ-6 are one expression and one wire term. The corrective items C1 to C3 add flags in reserved bits only; the dropping behavior that software may depend on is not changed, so no existing sequence can break (RSC-123: separate items, separate tests).')\nR.append('5. A command write while a burst runs ends the burst"),
    # 8.7 rows
    ("R.append('| `i2c_status` | bits [4:2] reserved, read 0 (`apb_i2c.sv:848`) | bit [3] `addr_nack` ro, bit [4] `data_nack` ro, bit [2] stays reserved | 0x0C |",
     "R.append('| `i2c_fifo_status` | bits [7] and [15] reserved, read 0 (`apb_i2c.sv:494,499`) | bit [7] `tx_ovf` ro, bit [15] `rx_ovf` ro (items C2 and C1) | 0x4C | existing fields keep their positions and types (RSC-132) | added-free (reserved bits) | requested at the gate, per item |')\nR.append('| `i2c_status` | bits [4:2] reserved, read 0 (`apb_i2c.sv:848`) | bit [2] `cmd_err` ro (item C3), bit [3] `addr_nack` ro, bit [4] `data_nack` ro | 0x0C |"),
    # 8.8
    ("\\nRead burst: enable the RX FIFO",
     "\\nWrite then read (register read), three commands, one interrupt each: (1) TX FIFO = [address write, register], `i2c_burst` = 2, `i2c_cmd` = STA + WR; (2) TX FIFO = [address read], `i2c_burst` = 1, `i2c_cmd` = STA + WR (repeated START); (3) RX FIFO enabled, `i2c_burst` = M, `i2c_cmd` = RD + STO. More than 255 bytes: consecutive bursts, the last one with STO; with REQ-5 a read burst without STO and with `ack` = 0 ends with an acknowledged byte so the next burst continues the same read. Flags are cleared with IACK; `left` shows the unsent bytes after an abort and the TX FIFO is already flushed (REQ-6).\\n\\nRead burst: enable the RX FIFO"),
    # 8.9 intro statuses
    ("R.append('\\nNone of these is fixed by this plan.", "R.append('\\nProposed decisions: BUG-001 to BUG-003 CONFIRMED as corrective items C1 to C3 (fixes in 8.1); BUG-004 REJECTED (a comment only). None of these is fixed by this plan unless you confirm it.\\nNone of these is fixed by this plan."),
    # tests
    ("]\nfor t in tests:",
     """    ('tb_burst_ack_rule', 'feature', 'Last byte of a read burst: NACK with STO, NACK with ack = 1 and no STO, ACK otherwise; two chained 4-byte read bursts read 8 bytes with one NACK at the end', 'REQ-5', 'fail', 'pass', 'approved requirement; I2C protocol rule'),
    ('tb_abort_flush', 'feature', 'After a NACK abort the TX FIFO is empty (flushed) and the next burst sends only its own bytes', 'REQ-6', 'fail', 'pass', 'approved requirement'),
    ('tb_fix_rx_ovf', 'feature', 'Legacy RX FIFO full: the byte is dropped as in the baseline, rx_ovf sets, one interrupt, clear by IACK and by flush', 'C1', 'fail', 'pass', 'approved corrective item'),
    ('tb_fix_tx_ovf', 'feature', 'TX write to a full FIFO: byte dropped as in the baseline, tx_ovf sets, clear by IACK and flush, no interrupt', 'C2', 'fail', 'pass', 'approved corrective item'),
    ('tb_fix_cmd_err', 'feature', 'WR command with an empty TX FIFO: ignored as in the baseline, cmd_err sets, one interrupt, clear by IACK and by the next accepted write command', 'C3', 'fail', 'pass', 'approved corrective item'),
]
for t in tests:"""),
    # budget
    ("about 61 added plus 6 deleted code lines are planned (see the figure below)", "about 111 changed code lines are planned (burst feature about 83, corrective items about 28; see the figure below)"),
    ("the planned edits are about 67 changed code lines in one file, which is %.1f %% of the %d baseline lines; the budget is set to 5 %% (%d lines) as the ceiling.",
     "the planned edits are about 111 changed code lines in one file, which is %.1f %% of the %d baseline lines; the budget is set to 6 %% (%d lines) as the ceiling."),
    ("(67 * 100.0 / BASE_LINES, BASE_LINES, int(BASE_LINES * 0.05))", "(111 * 100.0 / BASE_LINES, BASE_LINES, int(BASE_LINES * 0.06))"),
    ("5 % of the baseline RTL code lines as the ceiling", "6 % of the baseline RTL code lines as the ceiling"),
    # decisions
    ("R.append('- **D5.** Decision on BUG-001 to BUG-004: CONFIRMED (a separate corrective item with its own approval) or REJECTED (with your reason).')",
     """R.append('- **D5.** Defects: confirm or reject each of BUG-001, BUG-002, BUG-003 as the corrective items C1, C2, C3 of 8.1 (recommended: confirm all three) and BUG-004 (recommended: reject; give your reason).')
R.append('- **D6.** Include REQ-5 (last read byte NACK when STO or `ack` = 1, otherwise ACK)? Recommended: yes.')
R.append('- **D7.** Include REQ-6 (flush the TX FIFO on a burst abort)? Recommended: yes.')
R.append('- **D8.** Accept the budget of 6 % (about 145 code lines) for the whole change, or ask me to drop items to stay near the earlier 3 %?')"""),
    ("Do you approve plan version 1,", "Do you approve plan version 2,"),
])

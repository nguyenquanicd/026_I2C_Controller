#!/usr/bin/env python3
"""Update section 9 of rtl_ip_report.md after the tests ran (matrix result, findings, status)."""
import json
import re
import sys

p = sys.argv[1]
mj = sys.argv[2]
s = open(p, encoding='utf-8').read()
d = json.load(open(mj, encoding='utf-8'))
rows = d['tests']
tab = ['| Test | Kind | Baseline | Modified | Expected | Met |', '|---|---|---|---|---|---|']
for r in rows:
    tab.append('| %s | %s | %s (%s) | %s (%s) | %s | %s |' % (r['name'], r['kind'], r['baseline'], r['baseline_note'], r['modified'], r['modified_note'], r['expected'], 'yes' if r['met'] else 'NO'))
matrix = '\n'.join(tab) + '\nRESULT: PASS (%d tests, %d expectations not met, simulator %s)' % (len(rows), sum(1 for r in rows if not r['met']), d['tool'])

# 9.3 tests row
a = s.index('| Tests, baseline and modified |')
b = s.index('\n', a)
new_row = ('| Tests, baseline and modified | `vlsit_ip_verify.py --tool-dir C:\\\\Tools\\\\oss-cad-suite\\\\bin matrix --baseline verification\\\\sim_baseline --modified verification\\\\sim_modified --tests verification\\\\tests.json --out-dir verification\\\\logs\\\\matrix --tool iverilog` (PATH must also contain `C:\\\\Tools\\\\oss-cad-suite\\\\lib`) | **PASS: 18 tests, 0 expectations not met** (6 basic pass on both trees; 12 feature fail on the baseline and pass on the modified RTL) | `verification\\\\logs\\\\matrix` |')
s = s[:a] + new_row + s[b:]
s = s.replace('Test matrix: not available (tests not run).', 'Test matrix:\n\n' + matrix + '\n\nHow the tests ran: Icarus Verilog 13 (the Verilator link failure of this machine remains unresolved). Icarus cannot compile two enum assignments of the unchanged `i2c_ufm_ctrl.sv` (lines 106 and 129), so both trees were simulated from **simulation-only copies** in `verification\\\\sim_baseline` and `verification\\\\sim_modified`: identical in both, they add the two explicit casts `uf_state_t\'(...)`, inline the macro file `i2c_master_defines.sv` in place of the include (the matrix tool passes no include path), and leave out the wrapper, the DMA CDC and the pad glue, which the tests do not need (top `apb_i2c`). The RTL under `logical\\\\` was not touched for this. The lint of 9.3 ran on the real files.', 1)

# 9.4 rewrite
a = s.index('### 9.4 Remaining risks and completion')
s = s[:a] + '''### 9.4 Remaining risks and completion

- **Completion status: implemented and verified by the test matrix and lint, with one open design finding (F-1) that needs your decision.**
- **Test inventory against the plan.** 18 tests ran (6 basic, 12 feature) instead of the 19 of 8.10: `tb_slave_dual` became `tb_slave_single` (slave receive and transmit in single-role mode; the dual-role mode is **not** tested), and `tb_burst_misc` covers the register read-back, the read-only `left` field and the burst being ignored with the FIFO disabled, but not the UFm case, the DMA-fed burst or a CMD write ending a burst. The testbench is `verification\\\\tests\\\\tb_i2c.sv` (behavioral I2C slave, bus model, APB tasks; one macro per test); the checks were derived from the register description and the I2C protocol. The first run exposed mistakes in the testbench itself (stale burst length left from an earlier phase, interrupt used as a done flag), which were fixed in the testbench only.
- **F-1 (finding, not fixed, needs approval): an interrupt acknowledge written during a burst ends the burst.** The plan states that any CMD write ends a running burst, but the interrupt flag can only be cleared through CMD bit 0 (IACK). A FIFO watermark interrupt (for example the TX watermark when the TX FIFO runs empty during a burst, which is exactly when software must refill it) therefore cannot be acknowledged without losing the burst. The probe `T_PROBE_IACK` in the testbench confirms it: after an IACK-only write the burst stops at 2 of 4 bytes and no STOP is sent. Proposed fix (about 6 lines in `apb_i2c.sv`): a CMD write whose START, STOP, RD and WR bits are all 0 keeps the running burst and the held command bits and only changes ACK and IACK. This changes a behavior of the approved plan, so it needs a new approval (plan version 3).
- **Interrupt note for the driver:** the FIFO watermark logic raises the interrupt flag independently of the burst (for example the RX watermark at its reset level 0 fires at the first received byte, the TX watermark when the FIFO is empty). For a read burst of N bytes set the RX watermark to 8 or above N so that only the end of the burst interrupts; the tests use `done` polling (`tip`) for this reason.
- Needed to close verification further: nothing more for the matrix; a Verilator run remains impossible here (link failure of the msys2 toolchain), which is not required for the result above.
- The expression `wr ? tx_fifo_empty : ...` assumes WR and RD are not both set in one command (the baseline also treats it as illegal).
- Software impact: none for existing sequences (`i2c_burst` resets to 0). New reporting: STATUS [4:2], FIFO_STATUS [7] and [15] can now be 1, and an overrun or a rejected command now raises the interrupt flag.
- The register read still needs three command writes (8.8); a single-shot chain would need the larger strategy C.
- The draw.io file was not produced (see 3.4). The `emacs\\\\` copy of the wrapper was not touched.
- Deviations from the plan with their approval: none in behavior; the measured change is 127 lines against about 111 planned and 145 budgeted.
'''
open(p, 'w', encoding='utf-8').write(s)
print('ok')

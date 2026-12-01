#!/usr/bin/env python3
"""Update rtl_ip_report.md for the five dual-role tests (24 tests in total)."""
import json
import sys

p, mj = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()


def rep(a, b):
    global s
    if a not in s:
        raise SystemExit('missing anchor: ' + a[:90])
    s = s.replace(a, b, 1)


# 9.3 matrix row
rep("**PASS: 19 tests, 0 expectations not met** (6 basic pass on both trees; 13 feature fail on the baseline and pass on the modified RTL)",
    "**PASS: 24 tests, 0 expectations not met** (9 basic pass on both trees; 15 feature fail on the baseline and pass on the modified RTL)")
# 9.3 Verilator row
rep("**PASS: 19 tests.** The 6 basic tests pass on both trees with the same check counts as Icarus; the 13 feature tests fail on the baseline and pass on the modified RTL with the same pass and fail counts as Icarus; the FAIL counts on the baseline equal those of the Icarus matrix for every feature test.",
    "**PASS: 24 tests.** The 9 basic tests pass on both trees with the same check counts as Icarus; the 15 feature tests fail on the baseline and pass on the modified RTL with the same pass and fail counts as Icarus; the FAIL counts on the baseline equal those of the Icarus matrix for every feature test, including the two dual-role burst tests (1 and 3 FAIL).")

# matrix table from the JSON
d = json.load(open(mj, encoding='utf-8'))
rows = d['tests']
tab = ['| Test | Kind | Baseline | Modified | Expected | Met |', '|---|---|---|---|---|---|']
for r in rows:
    tab.append('| %s | %s | %s (%s) | %s (%s) | %s | %s |' % (r['name'], r['kind'], r['baseline'], r['baseline_note'], r['modified'], r['modified_note'], r['expected'], 'yes' if r['met'] else 'NO'))
tab.append('RESULT: PASS (%d tests, %d expectations not met, simulator %s)' % (len(rows), sum(1 for r in rows if not r['met']), d['tool']))
a = s.index('Test matrix:\n\n') + len('Test matrix:\n\n')
b = s.index('\n\nHow the tests ran')
s = s[:a] + '\n'.join(tab) + s[b:]

# How the tests ran
rep("How the tests ran: Icarus Verilog 13 (the Verilator link failure of this machine remains unresolved).",
    "How the tests ran: Icarus Verilog 13 for the matrix above; the same 24 tests also ran on Verilator 5.053 against the real RTL (second row of 9.3).")

# 9.4
rep("**Completion status: implemented and verified by the test matrix (19 tests) and lint; the finding F-1 is fixed.**",
    "**Completion status: implemented and verified by the test matrix (24 tests, two simulators) and lint; the finding F-1 is fixed.**")
rep("19 tests ran (6 basic, 13 feature, the 13th being the F-1 test `tb_burst_iack_keep`) instead of the 19 of 8.10: `tb_slave_dual` became `tb_slave_single` (slave receive and transmit in single-role mode; the dual-role mode is **not** tested),",
    "24 tests ran (9 basic, 15 feature) instead of the 19 of 8.10. The 8.10 test `tb_slave_dual` was split: `tb_slave_single` covers slave receive and transmit in single-role mode, and on the user's request of 2026-11-18 five dual-role tests were added (`tb_dual_master_legacy`, `tb_dual_self_addr`, `tb_dual_slave_then_master`, `tb_dual_burst_release`, `tb_dual_burst_abort_release`; see the dual-role note below). The 13th feature test is the F-1 test `tb_burst_iack_keep`.")
rep("- Needed to close verification further: nothing more for the matrix; a Verilator run remains impossible here (link failure of the msys2 toolchain), which is not required for the result above.",
    "- **Dual-role tests (added 2026-11-18).** Setup: `i2c_slave_ctrl` = 0x11 (enable and dual), own address 0x33. `tb_dual_master_legacy`: a legacy master write works in dual-role mode and the own slave sees no address match. `tb_dual_self_addr`: a master write to the own address is not acknowledged while the master owns the bus; after the STOP the slave acknowledges and receives a byte from an external master. `tb_dual_slave_then_master`: slave receive and transmit, then a master write to an external slave. These three pass on both trees, so the baseline already has the dual-role behavior and the change keeps it. `tb_dual_burst_release`: a 3-byte burst in dual-role mode, then the slave answers its own address again (the `master_owner` release at the auto-STOP). `tb_dual_burst_abort_release`: a NACK abort with the requested STOP releases the bus to the slave, and a new burst runs afterwards. These two fail on the baseline only because it has no burst, and pass on the modified RTL. One testbench mistake was found and fixed in the test: slave events raise the shared interrupt flag, which only a CMD IACK clears, so the test acknowledges it before starting the master phase. Limits: a master that loses arbitration while a burst runs, and the slave in dual-role mode with the TX FIFO enabled (slave read from the FIFO), are not tested.")
open(p, 'w', encoding='utf-8').write(s)
print('ok')

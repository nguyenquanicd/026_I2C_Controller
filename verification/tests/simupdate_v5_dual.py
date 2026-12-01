#!/usr/bin/env python3
"""Update rtl_ip_report.md for the two further dual-role tests (26 tests in total)."""
import json
import sys

p, mj = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()


def rep(a, b):
    global s
    if a not in s:
        raise SystemExit('missing anchor: ' + a[:90])
    s = s.replace(a, b, 1)


rep("**PASS: 24 tests, 0 expectations not met** (9 basic pass on both trees; 15 feature fail on the baseline and pass on the modified RTL)",
    "**PASS: 26 tests, 0 expectations not met** (10 basic pass on both trees; 16 feature fail on the baseline and pass on the modified RTL)")
rep("**PASS: 24 tests.** The 9 basic tests pass on both trees with the same check counts as Icarus; the 15 feature tests fail",
    "**PASS: 26 tests.** The 10 basic tests pass on both trees with the same check counts as Icarus; the 16 feature tests fail")
rep("including the two dual-role burst tests (1 and 3 FAIL).",
    "including the three dual-role burst tests (1, 3 and 2 FAIL).")

d = json.load(open(mj, encoding='utf-8'))
rows = d['tests']
tab = ['| Test | Kind | Baseline | Modified | Expected | Met |', '|---|---|---|---|---|---|']
for r in rows:
    tab.append('| %s | %s | %s (%s) | %s (%s) | %s | %s |' % (r['name'], r['kind'], r['baseline'], r['baseline_note'], r['modified'], r['modified_note'], r['expected'], 'yes' if r['met'] else 'NO'))
tab.append('RESULT: PASS (%d tests, %d expectations not met, simulator %s)' % (len(rows), sum(1 for r in rows if not r['met']), d['tool']))
a = s.index('Test matrix:\n\n') + len('Test matrix:\n\n')
b = s.index('\n\nHow the tests ran')
s = s[:a] + '\n'.join(tab) + s[b:]

rep("the same 24 tests also ran on Verilator", "the same 26 tests also ran on Verilator")
rep("(24 tests, two simulators)", "(26 tests, two simulators)")
rep("24 tests ran (9 basic, 15 feature) instead of the 19 of 8.10.", "26 tests ran (10 basic, 16 feature) instead of the 19 of 8.10.")
rep("five dual-role tests were added (`tb_dual_master_legacy`, `tb_dual_self_addr`, `tb_dual_slave_then_master`, `tb_dual_burst_release`, `tb_dual_burst_abort_release`; see the dual-role note below)",
    "seven dual-role tests were added (`tb_dual_master_legacy`, `tb_dual_self_addr`, `tb_dual_slave_then_master`, `tb_dual_burst_release`, `tb_dual_burst_abort_release`, `tb_dual_burst_arb_loss`, `tb_dual_slave_read_fifo`; see the dual-role note below)")
rep("Limits: a master that loses arbitration while a burst runs, and the slave in dual-role mode with the TX FIFO enabled (slave read from the FIFO), are not tested.",
    "`tb_dual_burst_arb_loss` (added 2026-11-19): while the DUT sends the first data byte 0xFF of a 4-byte burst, the testbench holds SDA low (another master); the test checks that the arbitration-lost flag and the interrupt are set, the burst run bit is cleared, no data byte completes, and after the other master's STOP the slave acknowledges its own address, receives a byte, and a new burst after a TX FIFO flush runs normally. It fails on the baseline only because the baseline has no burst. `tb_dual_slave_read_fifo` (added 2026-11-19, TX FIFO enabled, dual-role): three bytes C3 C4 C5 are queued, an external master reads two bytes and gets C3 and C4 in order, one byte is left in the FIFO (each transmitted byte consumed once), then after a flush a master write sends its own FIFO bytes 54 11; it passes on both trees, so the baseline already has this behavior. Both tests were also checked against two hand-made mutants of the modified RTL (arbitration loss no longer releasing the bus ownership, and the slave no longer popping the TX FIFO): each mutant fails its test. What is still not tested: a master that loses arbitration in the address byte, in a repeated START or in a read burst, and a slave read while the FIFO runs empty (clock stretching on an empty FIFO).")
open(p, 'w', encoding='utf-8').write(s)
print('ok')

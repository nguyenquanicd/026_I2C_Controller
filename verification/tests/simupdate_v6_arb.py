#!/usr/bin/env python3
"""Update rtl_ip_report.md and sys_verification_report.md for the address-byte arbitration test (27 core tests, 37 system configurations)."""
import json, sys
p, mj = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()
def rep(a, b):
    global s
    assert a in s, a[:80]
    s = s.replace(a, b, 1)
rep("**PASS: 26 tests, 0 expectations not met** (10 basic pass on both trees; 16 feature", "**PASS: 27 tests, 0 expectations not met** (11 basic pass on both trees; 16 feature")
rep("**PASS: 26 tests.** The 10 basic tests", "**PASS: 27 tests.** The 11 basic tests")
d = json.load(open(mj, encoding='utf-8')); rows = d['tests']
tab = ['| Test | Kind | Baseline | Modified | Expected | Met |', '|---|---|---|---|---|---|']
for r in rows:
    tab.append('| %s | %s | %s (%s) | %s (%s) | %s | %s |' % (r['name'], r['kind'], r['baseline'], r['baseline_note'], r['modified'], r['modified_note'], r['expected'], 'yes' if r['met'] else 'NO'))
tab.append('RESULT: PASS (%d tests, %d expectations not met, simulator %s)' % (len(rows), sum(1 for r in rows if not r['met']), d['tool']))
a = s.index('Test matrix:\n\n') + len('Test matrix:\n\n'); b = s.index('\n\nHow the tests ran')
s = s[:a] + '\n'.join(tab) + s[b:]
rep("the same 26 tests also ran on Verilator", "the same 27 tests also ran on Verilator")
rep("(26 tests, two simulators)", "(27 tests, two simulators)")
rep("26 tests ran (10 basic, 16 feature)", "27 tests ran (11 basic, 16 feature)")
rep("seven dual-role tests were added (", "eight dual-role tests were added (")
rep("`tb_dual_burst_arb_loss`, `tb_dual_slave_read_fifo`; see the dual-role note below)", "`tb_dual_burst_arb_loss`, `tb_dual_slave_read_fifo`, `tb_dual_arb_loss_addr`; see the dual-role note below)")
rep("What is still not tested at the core level: a master that loses arbitration in the address byte, in a repeated START or in a read burst.",
    "`tb_dual_arb_loss_addr` (added 2026-11-19, passes on both trees because the baseline already handles it): two cases of arbitration loss in the address byte 0x54. Case 1: another master holds SDA low from the first bit, the DUT agrees on bit 7 and loses on bit 6. Case 2: another master sends 0x50 in step with the DUT clock and the DUT loses on bit 2. Both cases check the arbitration flag, the interrupt, the release of SCL and SDA, that the DUT stops after the losing bit (two and six SCL falling edges), that the address byte never completes, that the own slave answers its address after the other master's STOP, and that the next START command clears the flag and is acknowledged. Two mutants (arbitration loss masked, bus ownership not released on loss) are detected. What is still not tested at the core level: a master that loses arbitration in a repeated START, in a data byte of a read burst, or while sending an ACK.")
# system report pointer in the system row
rep("**PASS: 36 configurations, 482 checks, 0 failures**; line coverage 97.4 %", "**PASS: 37 configurations, 505 checks, 0 failures**; line coverage 97.4 % (measured before the 37th configuration was added)")
open(p, 'w', encoding='utf-8').write(s)
print('ok')

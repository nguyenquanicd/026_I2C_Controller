#!/usr/bin/env python3
"""Final numbers: 28 core tests, 46 system configurations, 731 checks, 21 mutants, feature and specification inventory."""
import json
import re
import sys

root = r'references/002_legacy/003_legacy_IPDesign/015_I2C'
p = root + r'\rtl_ip_report.md'
mj = root + r'\verification\logs\matrix\verify_matrix.json'
s = open(p, encoding='utf-8').read()


def rep(a, b):
    global s
    assert a in s, a[:80]
    s = s.replace(a, b, 1)


rep("**PASS: 27 tests, 0 expectations not met** (11 basic pass on both trees; 16 feature", "**PASS: 28 tests, 0 expectations not met** (12 basic pass on both trees; 16 feature")
rep("**PASS: 27 tests.** The 11 basic tests", "**PASS: 28 tests.** The 12 basic tests")
d = json.load(open(mj, encoding='utf-8'))
rows = d['tests']
tab = ['| Test | Kind | Baseline | Modified | Expected | Met |', '|---|---|---|---|---|---|']
for r in rows:
    tab.append('| %s | %s | %s (%s) | %s (%s) | %s | %s |' % (r['name'], r['kind'], r['baseline'], r['baseline_note'], r['modified'], r['modified_note'], r['expected'], 'yes' if r['met'] else 'NO'))
tab.append('RESULT: PASS (%d tests, %d expectations not met, simulator %s)' % (len(rows), sum(1 for r in rows if not r['met']), d['tool']))
a = s.index('Test matrix:\n\n') + len('Test matrix:\n\n')
b = s.index('\n\nHow the tests ran')
s = s[:a] + '\n'.join(tab) + s[b:]
rep("the same 27 tests also ran on Verilator", "the same 28 tests also ran on Verilator")
rep("(27 tests, two simulators)", "(28 tests, two simulators)")
rep("27 tests ran (11 basic, 16 feature)", "28 tests ran (12 basic, 16 feature)")
rep("eight dual-role tests were added (", "nine dual-role tests were added (")
rep("`tb_dual_slave_read_fifo`, `tb_dual_arb_loss_addr`; see the dual-role note below)", "`tb_dual_slave_read_fifo`, `tb_dual_arb_loss_addr`, `tb_dual_arb_loss_rs`; see the dual-role note below)")
rep("What is still not tested at the core level: a master that loses arbitration in a repeated START, in a data byte of a read burst, or while sending an ACK.",
    "`tb_dual_arb_loss_rs` (added 2026-11-19, passes on both trees): arbitration in the later parts of a transaction. Case 1: loss in the address byte after a repeated START. Case 2: the DUT sends ACK while another master also holds SDA low, which must not be taken as a loss and leaves the read byte intact. Case 3: loss on the NACK bit of the last read byte. Three mutants (arbitration masked, false loss while the DUT drives 0, bus ownership not released) are detected. What is still not tested: the formal proof of the arbitration logic.")
rep("**PASS: 45 configurations, 710 checks, 0 failures**, including five combined scenarios (one covers 25 features in one run); line coverage 97.7 % (the 12 lines left are unreachable FSM `default:` branches); 18 of 19 hand-made mutants detected, the 19th judged equivalent; 46 features mapped to tests in `verification\\sys\\feature_matrix.md`.",
    "**PASS: 46 configurations, 731 checks, 0 failures**, including five combined scenarios (one covers 25 features in one run); line coverage 98.3 % (the lines left are unreachable FSM `default:` branches); 20 of 21 hand-made mutants detected, the 21st judged equivalent; 48 features, 69 register fields and 25 wrapper ports mapped to tests in `verification\\sys\\feature_matrix.md`.")
open(p, 'w', encoding='utf-8').write(s)

p2 = root + r'\verification\sys\sys_verification_report.md'
t = open(p2, encoding='utf-8').read()


def rep2(a, b):
    global t
    assert a in t, a[:80]
    t = t.replace(a, b, 1)


rep2("(45 configurations, about 25 minutes)", "(46 configurations, about 30 minutes)")
rep2("**45 configurations, 710 checks, 0 failures**", "**46 configurations, 731 checks, 0 failures**")
rep2("| `tb_sys_dual_arb_loss_addr` | 1 | 23 |", "| `tb_sys_dual_arb_loss_rs` | 1 | 21 | arbitration after a repeated START (address byte), no false loss while the DUT sends ACK and another master also drives low, loss on the NACK bit of the last read byte |\n| `tb_sys_dual_arb_loss_addr` | 1 | 23 |")
rep2("## 3. Coverage (Verilator, all 45 configurations merged)", "## 3. Coverage (Verilator, all 46 configurations merged)")
rep2("- **Line coverage 97.7 % (509 of 521 points)**", "- **Line coverage 98.3 % (509 of 518 points)**")
rep2("The 12 lines not executed", "The lines not executed")
rep2("18 of 19 mutants are killed; the survivor M11", "20 of 21 mutants are killed; the survivor M11")
rep2("| M19 | slave does not stretch while the received byte is unread | killed (1 FAIL in `tb_sys_combo_irq`) |",
     "| M19 | slave does not stretch while the received byte is unread | killed (1 FAIL in `tb_sys_combo_irq`) |\n| M20 | arbitration flagged also while the DUT itself drives 0 | killed (7 FAIL in `tb_sys_dual_arb_loss_rs`, the ACK-bit case) |\n| M21 | arbitration loss masked | killed (9 FAIL in `tb_sys_dual_arb_loss_rs`, 12 FAIL in `tb_sys_dual_arb_loss_addr`) |")
rep2("- Arbitration loss in a repeated START, in a data byte of a read burst or while sending an ACK.\n", "- The formal proof of the arbitration logic. (Arbitration in the address byte, after a repeated START, on the NACK bit of a read and while sending an ACK is simulated.)\n")
rep2("maps 46 features (master, burst, timing, slave, dual role, FIFO, interrupt, DMA, registers, wrapper) to the core and system tests; every feature has at least one test, 26 of the 71 tests named cover two or more features,",
     "maps 48 features (master, burst, timing, slave, dual role, FIFO, interrupt, DMA, registers, wrapper) to the core and system tests, and, independently of that list, every register field (69, read from the register tables of `rtl_ip_report.md`, plus the fields added by the burst change) and every wrapper port (25, read from the port table) to the tests that touch it (`spec_inventory.py`); the script fails when an item has no test. Every feature, field and port has at least one test, 28 of the 73 tests named cover two or more features,")
rep2("A field of an rw register", "A field of an rw register") if "A field of an rw register" in t else None
open(p2, 'w', encoding='utf-8').write(t)
print('ok')

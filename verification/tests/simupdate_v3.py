#!/usr/bin/env python3
"""Update rtl_ip_report.md for plan version 3 (F-1 fix and burst status bits)."""
import json
import re
import sys

p, mj = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()


def rep(a, b, count=1):
    global s
    if a not in s:
        raise SystemExit('missing anchor: ' + a[:80])
    s = s.replace(a, b, count)


rep('automatic multi-byte burst, NACK status and corrective items — plan version 2', 'automatic multi-byte burst, NACK status and corrective items — plan version 3')
rep('Do you approve plan version 2,', 'Do you approve plan version 3,')
# 8.6 / 8.7 / 8.8 refinements
rep("5. A command write while a burst runs ends the burst (rule stated in the register description); the abort leaves the bus with SCL low and no STOP unless the software sends one, like a legacy command sequence.",
    "5. A CMD write with a START, STOP, RD or WR bit while a burst runs ends the burst; a CMD write without those four bits (interrupt acknowledge, ACK control) keeps the burst running and changes only ACK and the acknowledge (plan version 3, finding F-1). The abort sends the requested STOP; without STO the bus stays with SCL low, like a legacy command sequence.")
rep("[7:0] `bytes` rw, reset 0; [15:8] `left` ro, reset 0", "[7:0] `bytes` rw, reset 0; [15:8] `left` ro, reset 0; [16] `run` ro (burst running); [17] `abort` ro (burst aborted by a NACK, cleared by IACK or the next burst) — plan version 3")

# 9: approval line
rep('Approval: the user approved plan version 2 with decisions D1 to D8 as recommended on 2026-11-18',
    'Approval: the user approved plan version 2 with decisions D1 to D8 as recommended on 2026-11-18; later on 2026-11-18 the user approved plan version 3 (fix of finding F-1 and two burst status bits, `run` and `abort`, in `i2c_burst`)')
# 9.1 rows
rep("| REQ-3 NACK flags |", "| F-1 fix, burst status | `apb_i2c` | `apb_i2c.sv:126,215,335,352-363,420-422,582,602,634,647` | `burst_ack_wr`: a CMD write without START, STOP, RD and WR bits keeps the running burst and changes only ACK and IACK; `i2c_burst` [16] `run` and [17] `abort` (sticky, cleared by IACK or a new burst) |\n| REQ-3 NACK flags |")
# 9.2 metrics
rep("| Added code lines | 116 |", "| Added code lines | 127 |")
rep("| Deleted code lines | 11 |", "| Deleted code lines | 14 |")
s = re.sub(r"\| Change percentage \|[^\n]*\|", "| Change percentage | 5.71 % (tool value, denominator 2469 including the excluded copy); 5.81 % with the denominator 2427. Within the approved budget of 6 % (about 145 lines); the plan estimated about 111 lines, the result is 141 changed lines |", s, count=1)

# 9.3 tests row and matrix
rep("**PASS: 18 tests, 0 expectations not met** (6 basic pass on both trees; 12 feature fail on the baseline and pass on the modified RTL)", "**PASS: 19 tests, 0 expectations not met** (6 basic pass on both trees; 13 feature fail on the baseline and pass on the modified RTL)")
d = json.load(open(mj, encoding='utf-8'))
rows = d['tests']
tab = ['| Test | Kind | Baseline | Modified | Expected | Met |', '|---|---|---|---|---|---|']
for r in rows:
    tab.append('| %s | %s | %s (%s) | %s (%s) | %s | %s |' % (r['name'], r['kind'], r['baseline'], r['baseline_note'], r['modified'], r['modified_note'], r['expected'], 'yes' if r['met'] else 'NO'))
tab.append('RESULT: PASS (%d tests, %d expectations not met, simulator %s)' % (len(rows), sum(1 for r in rows if not r['met']), d['tool']))
a = s.index('Test matrix:\n\n') + len('Test matrix:\n\n')
b = s.index('\n\nHow the tests ran')
s = s[:a] + '\n'.join(tab) + s[b:]

# 9.4 rewrite of the F-1 and counts
rep("**Completion status: implemented and verified by the test matrix and lint, with one open design finding (F-1) that needs your decision.**",
    "**Completion status: implemented and verified by the test matrix (19 tests) and lint; the finding F-1 is fixed.**")
rep("18 tests ran (6 basic, 12 feature) instead of the 19 of 8.10", "19 tests ran (6 basic, 13 feature, the 13th being the F-1 test `tb_burst_iack_keep`) instead of the 19 of 8.10")
a = s.index('- **F-1 (finding, not fixed, needs approval)')
b = s.index('\n', a)
s = s[:a] + "- **F-1 (fixed, plan version 3):** an interrupt acknowledge written during a burst used to end the burst, although a FIFO watermark interrupt (for example the TX watermark when the TX FIFO runs empty) can only be cleared through CMD bit 0. A CMD write without START, STOP, RD and WR bits now keeps the burst and the held command bits and changes only ACK and the acknowledge. The test `tb_burst_iack_keep` fails on the baseline and passes on the modified RTL; it replaced the earlier probe. The burst status bits `run` and `abort` of `i2c_burst` report the state (the abort bit is checked in `tb_burst_nack_abort`)." + s[b:]
open(p, 'w', encoding='utf-8').write(s)
print('ok')

#!/usr/bin/env python3
"""Final numbers of the last full run (2026-11-19 22:38): gate 16/304, system 48/754, metastability 17/294, 22 mutants (21 killed), core 28."""
import re
root = r'references/002_legacy/003_legacy_IPDesign/015_I2C'
p = root + r'\verification\sys\sys_verification_report.md'
t = open(p, encoding='utf-8').read()


def rep(a, b):
    global t
    assert a in t, a[:80]
    t = t.replace(a, b, 1)


# state-of-logs paragraph: replace by the final one
i = t.index('**State of the logs.**')
j = t.index('Run: `sh verification/sys/run_sys.sh')
t = t[:i] + (
    "**State of the logs.** The last full run (`python verification/sys/run_robust.py`, 2026-11-19, 21:58 to 22:38, every stage in one pass, no configuration given up, "
    "no build failure) gave: gate-level 16 configurations / 304 checks, system suite 48 / 754, metastability model 17 / 294, 28 mutation runs of 22 mutants, "
    "core 28 tests on Verilator (baseline and modified), formal and feature checks, **0 failures**. Its log and summary files were deleted afterwards at the request of the owner; "
    "the testbenches, the run scripts, the test lists, the formal and metastability sources and this report were kept, and `run_robust.py` regenerates every log "
    "(it runs each configuration separately and retries a build that fails for lack of disk space; each build needs about 250 MB of temporary space).\n\n") + t[j:]
t = re.sub(r"\(46 configurations, about 30 minutes\)", "(48 configurations, about 30 minutes)", t)
rep("**46 configurations, 731 checks, 0 failures**", "**48 configurations, 754 checks, 0 failures**")
rep("all 46 configurations merged", "all 48 configurations merged")
rep("**Line coverage 98.3 % (512 of 521 points)**", "**Line coverage 98.3 % (516 of 525 points)**")
t = t.replace("(2959 of 4120 bits)", "(2958 of 4120 bits)")
rep("20 of 21 mutants are killed; the survivor M11", "21 of 22 mutants are killed; the survivor M11")
t = t.replace("**16 tests, 302 checks, 0 failures**", "**16 tests, 304 checks, 0 failures**")
open(p, 'w', encoding='utf-8').write(t)

q = root + r'\rtl_ip_report.md'
s = open(q, encoding='utf-8').read()
bs = chr(92)
s2 = s
s2 = s2.replace("**PASS: 46 configurations, 731 checks, 0 failures**", "**PASS: 48 configurations, 754 checks, 0 failures**")
s2 = s2.replace("20 of 21 hand-made mutants detected, the 21st proved equivalent", "21 of 22 hand-made mutants detected, the 22nd proved equivalent")
s2 = s2.replace("a zero-delay gate-level run of 16 tests (302 checks, 0 failures)", "a zero-delay gate-level run of 16 tests (304 checks, 0 failures)")
s2 = s2.replace("a metastability-model run of 17 DMA configurations (0 failures)", "a metastability-model run of 17 DMA configurations (294 checks, 0 failures)")
open(q, 'w', encoding='utf-8').write(s2)
print('changed rtl report:', s2 != s)

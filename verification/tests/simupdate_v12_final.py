#!/usr/bin/env python3
"""Final numbers of the last full run (2026-11-19 22:43 to 23:21): gate 16/304, system 49/766, metastability 17/294, 22 mutants (21 killed), core 28;
UM10204 inventory, tb_sys_timing2, STOP-only command finding."""
import re
root = r'references/002_legacy/003_legacy_IPDesign/015_I2C'
p = root + r'\verification\sys\sys_verification_report.md'
t = open(p, encoding='utf-8').read()


def rep(a, b):
    global t
    assert a in t, a[:80]
    t = t.replace(a, b, 1)


i = t.index('**State of the logs.**')
j = t.index('Run: `sh verification/sys/run_sys.sh')
t = t[:i] + (
    "**State of the logs.** The last full run (`python verification/sys/run_robust.py`, 2026-11-19, 22:43 to 23:21, every stage in one pass, no configuration given up, "
    "no build failure) gave: gate-level 16 configurations / 304 checks, system suite 49 / 766, metastability model 17 / 294, 28 mutation runs of 22 mutants, "
    "core 28 tests on Verilator (baseline and modified), formal and feature checks, **0 failures**. Its log and summary files were deleted afterwards at the request of the owner; "
    "the testbenches, the run scripts, the test lists, the formal and metastability sources and this report were kept, and `run_robust.py` regenerates every log "
    "(it runs each configuration separately and retries a build that fails for lack of disk space; each build needs about 250 MB of temporary space).\n\n") + t[j:]
t = t.replace("(48 configurations, about 30 minutes)", "(49 configurations, about 30 minutes)")
rep("**48 configurations, 754 checks, 0 failures**", "**49 configurations, 766 checks, 0 failures**")
rep("all 48 configurations merged", "all 49 configurations merged")
rep("**Line coverage 98.3 % (516 of 525 points)**", "**Line coverage 98.3 % (530 of 539 points)**")
t = t.replace("21 of 22 mutants are killed", "21 of 22 mutants are killed")
row = "| `tb_sys_timing` |"
k = t.index(row)
k2 = t.index("\n", k)
t = t[:k2] + ("\n| `tb_sys_timing2` | 1 | 12 | the other timing parameters of the I2C standard (UM10204 section 6.1) that the IP programs: START hold (`i2c_thd_sta`), repeated START setup (`i2c_tsu_sta`), data hold (`i2c_thd_dat`), STOP setup (`i2c_tsu_sto`) and bus free time (`i2c_tbuf`); each register is raised and the measured bus time grows by the same number of cycles (START hold 10 to 30, repeated START setup 14 to 34, STOP setup 14 to 34, data hold 5 to 15, bus free 66 to 126) |") + t[k2:]
rep("## 4a. Feature coverage", "## 4a. Feature coverage")
rep("A third inventory comes from the analysis in the report itself",
    "A fourth, **external and independent inventory** comes from the I2C-bus specification itself: `standard_inventory.py` classifies every section of the table of contents of NXP UM10204 (`um10204_toc.txt`, 80 sections, taken from the bookmarks of the public PDF): 22 sections are protocol or timing features that the IP implements and each has tests that exist, 53 are classified as not applicable with the reason (Hs-mode, device ID, bus clear, software reset and START byte are not implemented by the IP; the SMBus-type protocols, the board-level electrical design and the document structure are outside the RTL), and 5 are grouping headings; an unclassified section is an error. A fifth inventory is parsed from the headers of the RTL files written by the authors (`author_inventory.py`: 61 statements, 52 behaviors with tests, 9 not behaviors). A third inventory comes from the analysis in the report itself")
# findings
rep("Testbench defects found and fixed during the work (not RTL):",
    "4. **A STOP-only command never sets TIP in `i2c_status`** (TIP follows only the read and write bits), so software must wait for the completion interrupt of a STOP command: a driver that polls TIP after a STOP-only command and writes the next command at once overwrites it while the STOP and the bus free time are still running (found while measuring the bus free time; the new timing test waits for the interrupt).\n\nTestbench defects found and fixed during the work (not RTL):")
open(p, 'w', encoding='utf-8').write(t)

q = root + r'\rtl_ip_report.md'
s = open(q, encoding='utf-8').read()
s2 = s.replace("**PASS: 48 configurations, 754 checks, 0 failures**", "**PASS: 49 configurations, 766 checks, 0 failures**")
a = "48 features, 69 register fields and 25 wrapper ports mapped to tests"
assert a in s2
s2 = s2.replace(a, "48 features, 69 register fields, 25 wrapper ports, the 80 sections of the I2C specification UM10204 (22 implemented features with tests, the others classified) and 61 statements of the RTL authors' headers mapped to tests", 1)
open(q, 'w', encoding='utf-8').write(s2)
print('ok', s2 != s)

#!/usr/bin/env python3
"""Final documentation update: M11 proof, unreachable defaults proof, metastability model, report-based inventory."""
import re
root = r'C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C'
p = root + r'\verification\sys\sys_verification_report.md'
t = open(p, encoding='utf-8').read()


def rep(a, b):
    global t
    assert a in t, a[:80]
    t = t.replace(a, b, 1)


rep("20 of 21 mutants are killed; the survivor M11 is judged equivalent by inspection (not proved).",
    "20 of 21 mutants are killed; the survivor M11 is **proved equivalent** (k-induction on the miter, see 4b).")
rep("| M11 | DMA FSM not held in idle during the reset release | **survives, judged equivalent by inspection**: the synchronizers",
    "| M11 | DMA FSM not held in idle during the reset release | **survives, proved equivalent** (4b): the synchronizers")
rep("- The lines not executed", "- The lines not executed") if "- The lines not executed" in t else None
t = re.sub(r"`logs.{0,3}nnot_line.{1,2}\*\.sv`", "`logs" + chr(92) + "annot_line" + chr(92) + "*.sv`", t)
rep("marked `%000000`) are all `default:` recovery branches of FSMs that cannot be reached from the inputs:",
    "marked `%000000`) are all `default:` recovery branches of FSMs that cannot be reached from the inputs, which is **proved** in 4b by induction:")
# 4b extensions
rep("The miter is not vacuous:", "The miter `m11i` (all handshake registers compared, plus the invariants that the release registers are shift registers and that every DMA-side register is at its reset value until the release completes) **closes by k-induction (k = 12): the outputs and all registers of the original channel and of mutant M11 are equal in every reachable state, so M11 is functionally equivalent (unbounded proof).** The miter is not vacuous:")
rep("k-induction was also tried for all three jobs (k = 12) and did **not** close (result UNKNOWN: the solver finds an unreachable starting state that the invariants of the harness do not exclude), so these are bounded results, not unbounded proofs. They strengthen the judgment that M11 is equivalent (no difference within 24 global clock steps) but do not prove it.",
    "k-induction without the strengthening invariants (`m11`) and for the port properties (`cdc`) did **not** close (UNKNOWN: the solver starts from unreachable states that the harness does not exclude); a second attempt with invariants for the clear-pulse property did not close either and was not pursued, so the two port properties remain bounded (depth 32), not proved.")
rep("## 4a. Feature coverage", """**Unreachable `default:` branches** (`formal/gen_default_proof.py`, yosys + sby, k-induction): for every FSM whose case statement has a `default:` branch, a copy of the module gets the assertion that the state register is always one of the listed states (the next-state logic only assigns listed states and the reset state is listed). All six assertions are inductive (PASS, unbounded): `apb_i2c` TX and RX DMA states (3 listed of 4 values), `i2c_master_bit_ctrl` (18 one-hot states), `i2c_master_byte_ctrl` (6), `i2c_slave_ctrl` (10 of 16 values), `i2c_ufm_ctrl` (12 of 16 values); in `m_legacy_i2c_dma_cdc_channel` all four values of the 2-bit state are listed, so its default is dead code by construction. A control with one state removed from the list fails, so the proofs are not vacuous. Therefore the 12 unexecuted line points of the coverage run are not testable behavior and every RTL module reaches 100 % of its reachable lines.

## 4c. Metastability model of the DMA handshake

`verification\\meta` (`make_meta_cdc.py`, `run_meta.sh`): a simulation-only copy of `m_legacy_i2c_dma_cdc.sv` in which the first flop of every synchronizer (core request, acknowledge toggle, clear toggle) resolves randomly to the old or the new value when its input changed less than 3000 ps before the sampling edge; the real RTL is used for every other module and `logical\\` is not touched. The 17 DMA-related system configurations (all clock ratios, the stall, slave, disable, spurious clear, random, dual-role and combined tests, two seeds of the model and of the test) run with **0 failures in 17 of 17**, with between 1 and 144 random resolutions to the old value per run (`verification\\meta\\summary.txt`). This shows that the handshake and the data order tolerate a one-cycle uncertainty at the synchronizers (the property the toggle/acknowledge design is meant to give); it is a model of the two outcomes of a metastable flop, not a transistor-level or timing proof of the mean time between failures.

## 4a. Feature coverage""")
rep("Every feature, field and port has at least one test,", "A third inventory comes from the analysis in the report itself (`spec_inventory.py` again): the requirement items of its test plan (REQ-1 to REQ-6 and the corrective items C1 to C3) must have tests that exist and met their expectation in the matrix run, and each of the ten instances of its functional analysis (section 4) must be executed to at least 95 % of its lines (counting the proved-unreachable defaults as covered; the result is 100 % for all ten). Every feature, field and port has at least one test,")
rep("- Timing simulation with delays, real metastability of the synchronizers (the simulation shows ordering only; the CDC under an unrelated clock ratio was exercised at three ratios); a gate-level simulation with delays or with a technology library.",
    "- Timing simulation with delays, the mean time between failures of the synchronizers (4c is a random-resolution model, not an analog or timing analysis), a gate-level simulation with delays or with a technology library.")
rep("- An unbounded formal proof of the DMA handshake and of the arbitration logic (only bounded checks of the handshake were done, see 4b; arbitration in the address byte, after a repeated START, on the NACK bit of a read and while sending an ACK is simulated only).\n",
    "- An unbounded formal proof of the two port properties of the DMA handshake (bounded to depth 32 only) and of the arbitration logic (simulated only: in the address byte, after a repeated START, on the NACK bit of a read and while sending an ACK).\n")
rep("- The 12 lines that cannot be reached (FSM `default:` branches) stay unexecuted by construction.\n", "")
open(p, 'w', encoding='utf-8').write(t)

p2 = root + r'\rtl_ip_report.md'
s = open(p2, encoding='utf-8').read()
a = "bounded formal checks of the DMA handshake (no counterexample to depth 32, M11 equivalent to depth 24, induction not closed) and a zero-delay gate-level run of 16 tests (302 checks, 0 failures) are described in 4b of the system report."
assert a in s
s = s.replace(a, "formal results (mutant M11 proved equivalent by k-induction, the six FSM `default:` branches proved unreachable, the two port properties of the DMA handshake checked to depth 32 only), a zero-delay gate-level run of 16 tests (302 checks, 0 failures) and a metastability-model run of 17 DMA configurations (0 failures) are described in 4b and 4c of the system report.", 1)
a2 = "20 of 21 hand-made mutants detected, the 21st judged equivalent;"
assert a2 in s
s = s.replace(a2, "20 of 21 hand-made mutants detected, the 21st proved equivalent;", 1)
open(p2, 'w', encoding='utf-8').write(s)

m = r'C:\Users\PC\.claude\projects\C--HQuan-102-MyGithub\memory\i2c-ip-burst-tests-and-diagram.md'
u = open(m, encoding='utf-8').read()
a3 = "`verification\\sys\\formal` = bounded sby checks of the DMA handshake (cdc depth 32 pass, M11 miter depth 24 no difference, k-induction NOT closed)."
if a3 in u:
    u = u.replace(a3, "`verification\\sys\\formal` = sby: M11 PROVED equivalent (miter m11i, k-induction with release-shift-register invariants), 6 FSM default branches PROVED unreachable (gen_default_proof.py), cdc port properties only bounded (depth 32); `verification\\meta` = metastability-model sim (random old/new resolution at the first sync flops, 17 DMA configs PASS); spec_inventory also checks REQ-1..6/C1..C3 and per-instance coverage from the report.", 1)
    u = u.replace("20/21 mutants killed (M11 equivalent;", "20/21 mutants killed (M11 proved equivalent;", 1)
open(m, 'w', encoding='utf-8').write(u)
print('ok')

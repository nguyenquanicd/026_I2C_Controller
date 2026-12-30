#!/usr/bin/env python3
"""Final documentation update: formal (bounded), gate-level, M16, reference check, coverage."""
root = r'references/002_legacy/003_legacy_IPDesign/015_I2C'
p = root + r'\verification\sys\sys_verification_report.md'
t = open(p, encoding='utf-8').read()


def rep(a, b):
    global t
    assert a in t, a[:80]
    t = t.replace(a, b, 1)


rep("- **Line coverage 98.3 % (509 of 518 points)**", "- **Line coverage 98.3 % (512 of 521 points)**")
rep("killed (7 FAIL in `tb_sys_combo_life`); it first survived because the DMA always refilled the FIFO in time, so the DMA stop that forces a stall was added to the sequence; `tb_sys_combo_random` with seed 7 does not detect it (0 FAIL), only `tb_sys_combo_life` does |",
    "killed (7 FAIL in `tb_sys_combo_life`, 4 FAIL in `tb_sys_combo_random` with seed 1 and with seed 7); it first survived because the DMA always refilled the FIFO in time, so a DMA stop was added to `tb_sys_combo_life` and random slow-DMA operations (gaps up to 3000 DMA clocks) to `tb_sys_combo_random` |")
rep("## 4a. Feature coverage", """## 4b. Formal and gate-level checks

**Bounded formal checks** of the DMA handshake channel (`verification\\sys\\formal`, yosys + sby + z3, multiclock model, both resets free, inputs unconstrained; `run_formal.sh` writes `results.txt`):

| Job | Property | Result |
|---|---|---|
| `cdc` | the clear pulse towards the core is never wider than one I2C clock; a DMA request cannot rise unless the core request was high within the last two DMA clock edges | **no counterexample to depth 32** (BMC) |
| `m11` | equivalence miter: the outputs of the original channel and of mutant M11 are equal | **no difference to depth 24** (BMC) |
| `m11i` | the same miter with all handshake registers compared and a strengthening invariant | no difference to depth 20 (BMC) |

The miter is not vacuous: with the extra change of mutant M3 (clear detected by level) the same miter fails at once (BMC FAIL in about one second). k-induction was also tried for all three jobs (k = 12) and did **not** close (result UNKNOWN: the solver finds an unreachable starting state that the invariants of the harness do not exclude), so these are bounded results, not unbounded proofs. They strengthen the judgment that M11 is equivalent (no difference within 24 global clock steps) but do not prove it.

**Zero-delay gate-level simulation** (`verification\\gate`, `run_gate.sh`): the wrapper with `apb_i2c`, the DMA handshake and the misc block is synthesized and flattened by yosys to generic gates and flip-flops (`gl_wrap.v`), then 16 of the system tests (reset and registers, legacy, burst, NACK, slave stretch, 10-bit, timing, UFm, arbitration, DMA read/write, interrupts, the long combined sequence, the random scoreboard, reset) run on the netlist: **16 tests, 302 checks, 0 failures**. The monitors that look at internal wires (pad-enable polarity, core clear counters) are off in this run because the flattened netlist has no such wires, and the checks that count core clear pulses are skipped (they count as passed). The netlist has no timing: it shows that the synthesized logic is functionally the same as the RTL for these tests, not that it meets timing.

## 4a. Feature coverage""")
rep("every register field (69, read from the register tables of `rtl_ip_report.md`, plus the fields added by the burst change) and every wrapper port (25, read from the port table) to the tests that touch it (`spec_inventory.py`); the script fails when an item has no test.",
    "every register field (69, read from the register tables of `rtl_ip_report.md`, plus the fields added by the burst change) and every wrapper port (25, read from the port table) to the tests that touch it (`spec_inventory.py`); the script fails when an item has no test, and it also checks in the source of each mapped test (plus the helper tasks and the DMA engine it uses) that the register constant of the field is really accessed (a register-level check: it does not prove that the test checks every bit of the field).")
rep("- Gate-level or timing simulation, real metastability of the synchronizers (the simulation shows ordering only; the CDC under a unrelated clock ratio was exercised at three ratios).",
    "- Timing simulation with delays, real metastability of the synchronizers (the simulation shows ordering only; the CDC under an unrelated clock ratio was exercised at three ratios); a gate-level simulation with delays or with a technology library.")
rep("- The formal proof of the arbitration logic. (Arbitration in the address byte, after a repeated START, on the NACK bit of a read and while sending an ACK is simulated.)\n", "- An unbounded formal proof of the DMA handshake and of the arbitration logic (only bounded checks of the handshake were done, see 4b; arbitration in the address byte, after a repeated START, on the NACK bit of a read and while sending an ACK is simulated only).\n")
rep("- Formal proof of the DMA handshake.", "- The 12 lines that cannot be reached (FSM `default:` branches) stay unexecuted by construction.")
open(p, 'w', encoding='utf-8').write(t)

p2 = root + r'\rtl_ip_report.md'
s = open(p2, encoding='utf-8').read()
a = "48 features, 69 register fields and 25 wrapper ports mapped to tests in `verification\\sys\\feature_matrix.md`."
assert a in s
s = s.replace(a, "48 features, 69 register fields and 25 wrapper ports mapped to tests in `verification\\sys\\feature_matrix.md` (the mapping is checked against the test sources); bounded formal checks of the DMA handshake (no counterexample to depth 32, M11 equivalent to depth 24, induction not closed) and a zero-delay gate-level run of 16 tests (302 checks, 0 failures) are described in 4b of the system report.", 1)
a2 = "**PASS: 46 configurations, 731 checks, 0 failures**, including five combined scenarios (one covers 25 features in one run); line coverage 98.3 %"
assert a2 in s
open(p2, 'w', encoding='utf-8').write(s)
print('ok')

#!/usr/bin/env python3
"""Final documentation update: port properties of the DMA handshake and the arbitration logic proved by k-induction."""
root = r'C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C'
p = root + r'\verification\sys\sys_verification_report.md'
t = open(p, encoding='utf-8').read()


def rep(a, b):
    global t
    assert a in t, a[:80]
    t = t.replace(a, b, 1)


rep("| `m11` | equivalence miter:", "| `cdc2` | the same port properties with strengthening invariants (toggle chain with at most one value change, handshake idle until the releases complete, request implies the core request two DMA edges earlier) | **proved by k-induction (unbounded)**: a DMA request implies that the core request was high two DMA clock edges earlier; right after a clear pulse the synchronized toggle equals the last seen toggle, so no second pulse can follow in the next I2C cycle (the pulse is one cycle wide) |\n| `m11` | equivalence miter:")
rep("k-induction without the strengthening invariants (`m11`) and for the port properties (`cdc`) did **not** close (UNKNOWN: the solver starts from unreachable states that the harness does not exclude); a second attempt with invariants for the clear-pulse property did not close either and was not pursued, so the two port properties remain bounded (depth 32), not proved.",
    "k-induction without the strengthening invariants (`m11`, `cdc`) does **not** close (UNKNOWN: the solver starts from unreachable states that the harness does not exclude); the strengthened harnesses `m11i` and `cdc2` close, which gives the two proofs above. The first state-form property of `cdc2` (no second clear pulse after a pulse) implies the one-cycle width of the pulse because the pulse register is set only when the synchronized toggle differs from the last seen toggle.")
rep("**Unreachable `default:` branches**", """**Arbitration logic** (`formal/gen_arb_proof.py`, k-induction, depth 4, unbounded, any input sequence): in `i2c_master_bit_ctrl` the arbitration-lost flag of the next cycle equals "SDA released while checked and the bus is low, or a STOP detected in a non-idle state without being requested" (the two cases of the comment in the source), and in the cycle after the flag the controller is idle with SCL and SDA released, no command acknowledge and no further SDA check; in `i2c_master_byte_ctrl` the byte FSM is idle with no command towards the bit controller in the cycle after the flag. A copy of the bit controller without the `sda_oen` term of the detection makes the first property fail, so the proof is sensitive to the fault of mutant M20. The simulated cases of 8.10 (address byte, after a repeated START, ACK bit, NACK bit, data byte of a burst) show these rules at system level.

**Unreachable `default:` branches**""")
rep("- An unbounded formal proof of the two port properties of the DMA handshake (bounded to depth 32 only) and of the arbitration logic (simulated only: in the address byte, after a repeated START, on the NACK bit of a read and while sending an ACK).\n",
    "- Whole-IP formal verification: the proofs of 4b cover the DMA handshake channel, the arbitration detection and reaction and the FSM default branches, not the full I2C protocol (the protocol behavior is simulated).\n")
open(p, 'w', encoding='utf-8').write(t)

p2 = root + r'\rtl_ip_report.md'
s = open(p2, encoding='utf-8').read()
a = "the six FSM `default:` branches proved unreachable, the two port properties of the DMA handshake checked to depth 32 only)"
assert a in s
s = s.replace(a, "the six FSM `default:` branches proved unreachable, the two port properties of the DMA handshake and the arbitration detection and reaction of the master controllers proved by k-induction)", 1)
open(p2, 'w', encoding='utf-8').write(s)

m = r'C:\Users\PC\.claude\projects\C--HQuan-102-MyGithub\memory\i2c-ip-burst-tests-and-diagram.md'
u = open(m, encoding='utf-8').read()
a3 = "cdc port properties only bounded (depth 32);"
if a3 in u:
    u = u.replace(a3, "cdc port properties PROVED too (harness cdc2 with toggle-chain invariants) and arbitration detect/react PROVED (gen_arb_proof.py);", 1)
open(m, 'w', encoding='utf-8').write(u)
print('ok')

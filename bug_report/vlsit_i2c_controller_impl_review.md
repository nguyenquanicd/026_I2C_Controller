# i2c_controller - Bug Report - impl_review

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_i2c_controller_impl_review.md` |
| IP | i2c_controller |
| Top module and RTL baseline | m_i2c_top at 6a358f8 |
| Version | 1 |
| Date | 2026-12-29 |
| Author | Codex |
| Evidence documents | vlsit_impl_2026-12-29.md and VLSIT_I2C_CONTROLLER_HDS |

**How to read this report.** It holds the bugs found by the step `impl_review`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-012 | A command can start as its queue is cleared | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-013 | Wake hold can keep SCL driven in the safe state | Critical | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-014 | Watchdog expiration can exceed 40 ms | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-015 | A NACKed 10-bit target address can authorize a repeated-START read | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-016 | 600 MHz and asynchronous clock timing closure is unverified | High | Tool or flow issue | Need more info | Pending | Open |
| BUG-017 | Formal, coverage and revision-level evidence is incomplete | High | Tool or flow issue | Need more info | Pending | Open |
| BUG-018 | Safety injection coverage falls short of the checker contract | High | RTL defect | Fix RTL | Fix RTL | Open |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 7 |
| Critical | 1 |
| High | 6 |
| Medium | 0 |
| Low | 0 |
| Pending confirmation | 2 |
| Engineer confirmed | 5 |
| Closed | 4 |

## 3. Bugs

### BUG-012 A command can start as its queue is cleared

| Field | Value |
|---|---|
| ID | BUG-012 |
| Title | A command can start as its queue is cleared |
| Source ID | vlsit_impl_2026-12-29.md#PB-01 |
| Found on | 2026-12-29 |
| Level | review |
| Found by | Implementation review PB-01 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | With the controller running and a valid queued command, assert cmd_clr on the edge that moves the controller from IDLE to LOAD. A legal queued address-only command is sufficient. |
| Symptom | The host immediately makes command valid low through w_blk. LOAD still asserts w_load, captures the retained output-stage bits and leaves for START based on the preceding legal-command sample. The host computes w_pop with current valid low and performs no pop. |
| Expected | Execute a command only when the command queue and engine accept the same word. Queue clear blocks that acceptance. |
| Root-cause analysis | HDS §5.1 and REQ-FUNC-001/002, rtl/m_i2c_host.sv:391, rtl/m_i2c_ctrl_cmd.sv:485,711,719,899. Command LOAD ignores current validity |
| Evidence | HDS §5.1 and REQ-FUNC-001/002, rtl/m_i2c_host.sv:391, rtl/m_i2c_ctrl_cmd.sv:485,711,719,899. Runs of test 32 (TEST-041): before: old_fast_T32 FAIL with 5 errors, each for a clear in one exact cycle; after: new_fast_T32 and new_asild_T32 PASS. Regression of 2026-12-30: 140 of 140 runs in eight configurations and 52 of 52 injected faults |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High. A command that software cleared can generate external bus traffic and a response without a matching queue pop. |
| Proposed action | Fix RTL: Qualify command capture with current command validity and make LOAD return to IDLE when validity disappears before acceptance. Qualify LOAD-local error detection with that same accept event. Align the cmd_clr CSR update with IDLE to LOAD. Check zero command pops, zero STARTs, zero responses and normal completion for the next queued command. |
| Conclusion | The command FSM, captured fields, error flags and host pop then agree on one transfer even when clear withdraws valid. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-29 |
| Resolution | A command is loaded only while it is valid; otherwise LOAD returns to IDLE without a START, an error or a response (rtl/m_i2c_ctrl_cmd.sv). The same defect was found and corrected in both transmit paths: the byte of the controller (rtl/m_i2c_ctrl_cmd.sv) and the byte of the target (rtl/m_i2c_tgt.sv). Commit: db60b2a. Fail before: old_fast_T32; pass after: new_fast_T32, new_asild_T32 |
| Status | Closed |

### BUG-013 Wake hold can keep SCL driven in the safe state

| Field | Value |
|---|---|
| ID | BUG-013 |
| Title | Wake hold can keep SCL driven in the safe state |
| Source ID | vlsit_impl_2026-12-29.md#PB-02 |
| Found on | 2026-12-29 |
| Level | review |
| Found by | Implementation review PB-02 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | In an ASIL B or D build with wake enabled, keep one detector hold asserted and raise an alarm that drives w_safe_state, such as an engine lockstep mismatch. |
| Symptom | The pad stage disables its own output enables. The top level ORs detector hold into SCL after that stage and the final gate only checks scan mode. The top output continues to assert SCL output enable whenever the detector holds. |
| Expected | HDS INV-009 requires all pad output enables to be zero in the safe state. HDS REC-17 already identifies the bypass. |
| Root-cause analysis | HDS §5.4 INV-009, §18.1 REC-17, rtl/m_i2c_top.sv:1787,1828,2190, rtl/m_i2c_pad.sv:181,419. Wake hold bypasses final safety disable |
| Evidence | HDS §5.4 INV-009, §18.1 REC-17, rtl/m_i2c_top.sv:1787,1828,2190, rtl/m_i2c_pad.sv:181,419. Runs of test 34 (TEST-043): before: old_asild_T34 FAIL with 63 errors; after: new_asild_T34 PASS. Regression of 2026-12-30: 140 of 140 runs in eight configurations and 52 of 52 injected faults |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Critical. The controller can continue holding the shared bus low after its safety mechanism requests release. |
| Proposed action | Fix RTL: Implement HDS REC-17 at the final SCL enable with a hazard-controlled safety override that suppresses both detector and core drive requests. Recheck the pad monitor and stopped-clock wake timing. Hold each detector independently while latching a pad or lockstep alarm. Observe o_pad_scl_oe at the top-level pin and check release within the specified reaction latency. |
| Conclusion | The override covers both inputs of the OR and keeps the wake path available during normal clock-off operation. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-29 |
| Resolution | The safe state blocks the hold of both wake-up detectors in front of the last cells of the SCL enable, with library cells (rtl/m_i2c_top.sv; DEC-039). Software turns the detector off before it clears the alarm. Commit: db60b2a. Fail before: old_asild_T34; pass after: new_asild_T34 |
| Status | Closed |

### BUG-014 Watchdog expiration can exceed 40 ms

| Field | Value |
|---|---|
| ID | BUG-014 |
| Title | Watchdog expiration can exceed 40 ms |
| Source ID | vlsit_impl_2026-12-29.md#PB-03 |
| Found on | 2026-12-29 |
| Level | review |
| Found by | Implementation review PB-03 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Enable a monitored command, hold or queue wait just after a millisecond tick, with a calibrated 1 µs period and a 40 ms limit or the zero setting that selects 40. |
| Symptom | The counter starts at zero and increments on each global millisecond tick. The 40th tick increments 39 to 40. The hit requires equality while a tick is high, so it arrives on the 41st tick, followed by registered stop and release paths. The accelerated watchdog test admits an extra tick of its scaled millisecond interval (verification/env/i2c_v2/tb_i2c_sfty.svh:210), so its reported pass permits this result. |
| Expected | REQ-SAFE-012 bounds the total time to 40 ms. HSR-13 applies the bound to command, SCL hold and queue wait. |
| Root-cause analysis | HDS §4 REQ-SAFE-012 and §12 ERR-025, rtl/m_i2c_sfty_mon.sv:375,401,414,424, rtl/m_i2c_top.sv:2173, verification/env/i2c_v2/tb_i2c_sfty.svh:210. Watchdog expires on tick after limit |
| Evidence | HDS §4 REQ-SAFE-012 and §12 ERR-025, rtl/m_i2c_sfty_mon.sv:375,401,414,424, rtl/m_i2c_top.sv:2173, verification/env/i2c_v2/tb_i2c_sfty.svh:210. Runs of test 35 (TEST-044): before: old_asild_T35 FAIL, limit 0 ended after 40.2 to 41.0 ms; after: new_asild_T35 PASS. Regression of 2026-12-30: 140 of 140 runs in eight configurations and 52 of 52 injected faults |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High. With a correctly calibrated tick, elapsed time can approach 41 ms before the stop pipeline. The claimed safety reaction bound is exceeded. |
| Proposed action | Fix RTL: Make the expiration condition cover the tick that reaches the programmed count and budget registration, phase and output latency in the hard 40 ms bound. Constrain or independently derive the tick time base for the supported clock ranges. Sweep activation phase around the 1 ms boundary at limits 1 and 40, including zero and 63 clamp cases. Measure elapsed time from activation to command termination and pad release. |
| Conclusion | The timer expires within its deadline for every tick phase and the bound reflects actual elapsed time at the output. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-29 |
| Resolution | Option B: the longest limit is 39, so 0 and 40 to 63 end after at most 40 ms plus a reaction of a few core cycles (rtl/m_i2c_sfty_mon.sv; DEC-038). The register text says so. Commit: db60b2a. Fail before: old_asild_T35; pass after: new_asild_T35 |
| Status | Closed |

### BUG-015 A NACKed 10-bit target address can authorize a repeated-START read

| Field | Value |
|---|---|
| ID | BUG-015 |
| Title | A NACKed 10-bit target address can authorize a repeated-START read |
| Source ID | vlsit_impl_2026-12-29.md#PB-04 |
| Found on | 2026-12-29 |
| Level | review |
| Found by | Implementation review PB-04 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Enable software address decisions for a 10-bit target. Match the high and low bytes, have software NACK the low byte, issue a repeated START and send the read header with the same high bits. ACK the new software prompt if one appears. |
| Symptom | ADEC enters IGN after the NACK, but every w_dec_adr copies reg_hit into reg_ten_own independently of reg_ack. The repeated START preserves that vector, and the read-header compare uses it to decide that the target is addressed. |
| Expected | The remembered 10-bit address comes from an acknowledged complete write-form address. A read header without that history must not match. |
| Root-cause analysis | HDS REQ-FUNC-008/009, rtl/m_i2c_tgt.sv:487,551,635,835,845. Target retains 10-bit match after NACK |
| Evidence | HDS REQ-FUNC-008/009, rtl/m_i2c_tgt.sv:487,551,635,835,845. Runs of test 33 (TEST-042): before: old_fast_T33 and old_asild_T33 FAIL; after: new_fast_T33 and new_asild_T33 PASS. Regression of 2026-12-30: 140 of 140 runs in eight configurations and 52 of 52 injected faults |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High. The target can offer an address decision and subsequently drive transmit data after software refused the preceding address. |
| Proposed action | Fix RTL: Set the remembered ownership vector only when the complete 10-bit address is acknowledged, and clear it on a rejected new full-address decision. Preserve the normal write-address ACK to repeated-START read sequence. Cross positive and negative software address decisions with STOP and repeated START. For NACK followed by repeated START and the read header, check no match entry, no decision event, and SDA released on the ninth bit. |
| Conclusion | The upper address prefix can only resolve a 10-bit read to an entry that successfully accepted its lower address byte. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-29 |
| Resolution | A 10-bit address belongs to an entry only after an ACK; a refused read header keeps the owner, so the controller can repeat it (rtl/m_i2c_tgt.sv; DEC-040). Commit: db60b2a. Fail before: old_fast_T33, old_asild_T33; pass after: new_fast_T33, new_asild_T33 |
| Status | Closed |

### BUG-016 600 MHz and asynchronous clock timing closure is unverified

| Field | Value |
|---|---|
| ID | BUG-016 |
| Title | 600 MHz and asynchronous clock timing closure is unverified |
| Source ID | vlsit_impl_2026-12-29.md#F-001 |
| Found on | 2026-12-29 |
| Level | review |
| Found by | Implementation review F-001 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Review 600 MHz operation with the ASIL and wake constraints applied to the current top and an implementation library. |
| Symptom | The SDC header says the file has never been run in a timing tool. The verification report lists no CDC or RDC tool run. No current timing reports or mapped timing views are present in the scoped folder. BUG-007 already records a generic logic-depth overrun. This finding covers the missing current timing and crossing closure evidence. |
| Expected | REQ-CLK-001/002 and the timing budget need evidence from the elaborated and constrained netlist, including resolved exception endpoints. |
| Root-cause analysis | HDS §7.1 and §17.1, sdc/vlsit_i2c.sdc:5,54,75, verification/docs/dv_spec.md:757, bug_report/vlsit_i2c_controller_rtl_generation.md:226. Current timing and crossing closure evidence absent |
| Evidence | HDS §7.1 and §17.1, sdc/vlsit_i2c.sdc:5,54,75, verification/docs/dv_spec.md:757, bug_report/vlsit_i2c_controller_rtl_generation.md:226 |
| Classification | Tool or flow issue |
| Confidence | FACT |
| Severity | High. Integration cannot verify setup, hold, reset recovery/removal, wake timing or the 15-gate objective at the stated frequencies. |
| Proposed action | Need more info: Attach current static timing, CDC and RDC results per clock/reset scenario, including unmatched constraint queries, unconstrained paths and relevant exception reports. Check nonempty endpoint collections and report setup, hold, recovery/removal and CDC/RDC closure for the base, ASIL and wake scenarios. |
| Conclusion | The results would connect the published clock and timing limits to the current elaborated design and library. |
| Engineer Confirmation | Pending |
| Engineer |  |
| Date |  |
| Resolution |  |
| Status | Open |

### BUG-017 Formal, coverage and revision-level evidence is incomplete

| Field | Value |
|---|---|
| ID | BUG-017 |
| Title | Formal, coverage and revision-level evidence is incomplete |
| Source ID | vlsit_impl_2026-12-29.md#F-002 |
| Found on | 2026-12-29 |
| Level | review |
| Found by | Implementation review F-002 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Compare the HDS proof and coverage claims with the current testbench, dated design verification summary and legacy review. |
| Symptom | HDS marks SVA-001 through SVA-017 Proven. The DV report describes simulation checks, no measured functional/code coverage and no formal proof of SVA-001 through SVA-012. It reports a 2026-12-28 simulation campaign and omits raw logs. The older review report exercises m_legacy_i2c_wrap. The DV report separately records a passing five-configuration safety-off equivalence run. The review credits the reported run and keeps its raw artifact status open. |
| Expected | A result used for sign-off identifies the exact RTL and test versions, commands, tools and matched coverage or proof records. |
| Root-cause analysis | HDS §15.3–15.4, verification/docs/dv_spec.md:650,661,685,754, review/rtl_ip_report.md:751. Verification assertions and reports do not establish closure |
| Evidence | HDS §15.3–15.4, verification/docs/dv_spec.md:650,661,685,754, review/rtl_ip_report.md:751 |
| Classification | Tool or flow issue |
| Confidence | FACT |
| Severity | High. A documented directed-test pass gives useful regression history. It cannot establish the HDS proof or show that these boundary cases were exercised. |
| Proposed action | Need more info: Correct proof status in HDS and archive revision-pinned regression, formal, coverage and equivalence evidence, including directed cases from the findings. Check that each claimed proof, coverage goal and 2.0 equivalence result links to a tool report and the matching RTL revision. |
| Conclusion | This connects test intent to auditable results and makes regressions distinguishable from open requirements. |
| Engineer Confirmation | Pending |
| Engineer |  |
| Date |  |
| Resolution |  |
| Status | Open |

### BUG-018 Safety injection coverage falls short of the checker contract

| Field | Value |
|---|---|
| ID | BUG-018 |
| Title | Safety injection coverage falls short of the checker contract |
| Source ID | vlsit_impl_2026-12-29.md#F-003 |
| Found on | 2026-12-29 |
| Level | review |
| Found by | Implementation review F-003 |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | Use the documented software injection interfaces and try to target parity in queues other than controller transmit, or the SDA enable comparator. |
| Symptom | Legacy queue parity injection flips a bit only for host queue index 2. The pad injection term flips only the SCL comparison. The HDS already records additional uncovered lockstep, state and register checks under OPN-004. |
| Expected | REQ-SAFE-014 asks for a keyed one-shot injection ahead of each checker or an approved, documented change to that contract. |
| Root-cause analysis | HDS REQ-SAFE-014 and §20 OPN-004, rtl/m_i2c_host.sv:406,415,827, rtl/m_i2c_sfty_mon.sv:310. Safety injection reaches a subset of required checkers |
| Evidence | HDS REQ-SAFE-014 and §20 OPN-004, rtl/m_i2c_host.sv:406,415,827, rtl/m_i2c_sfty_mon.sv:310 (lines of the RTL before the fix). The sweep found the same limit in SM-08 (1 of 31 registers) and SM-01 (1 of 10 parity bits). Runs of test 36 (TEST-045): before: old_asild_T36 FAIL with 79 errors; after: new_asild_T36 PASS. Regression of 2026-12-31: 145 of 145 runs in nine configurations, 92 of 92 runs with the metastability model and 60 of 60 injected faults |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High. Firmware cannot establish the specified startup diagnostic coverage through the available injection controls. |
| Proposed action | Fix RTL: Add independent fault selections for the uncovered checkers and verify one-shot behavior, or have the safety owner amend the requirement and record the diagnostic allocation to startup logic self-test. Build a checker-by-checker injection matrix and exercise each selector with the key open, closed and with a frame active. |
| Conclusion | The implemented diagnostic interface and the coverage assumed by the functional safety analysis can then be reconciled. |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-30 |
| Resolution | The new field `i2c_sfty_inj.chk_sel` selects the compare that gets the error, for SM-01, SM-03, SM-04, SM-08, SM-09A, SM-09B and SM-10; `que_sel` also selects the queue for SM-02 (DEC-041, coding in HDS 11.2.17). The value 0 keeps the compare of the older RTL. Changed: m_i2c_host, m_i2c_ctrl_bit, m_i2c_tgt, m_i2c_glue, m_i2c_sfty_bus, m_i2c_sfty_dcls, m_i2c_sfty_mon, m_i2c_top and the generated register block. With `PARA_ASIL_TARGET` = 0 the RTL is equivalent to the RTL before. The first form of the fix made two paths too deep; the APB selection is now decoded into 10 flops in m_i2c_glue, and the done pulse of the queue injection comes from a flop in m_i2c_host in the safety builds (HDS 13.2). Commit: not made yet. Fail before: old_asild_T36; pass after: new_asild_T36 |
| Status | Open |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.

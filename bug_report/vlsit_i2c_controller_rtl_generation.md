# i2c_controller - Bug Report - rtl_generation

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_i2c_controller_rtl_generation.md` |
| IP | i2c_controller |
| Top module and RTL baseline | `m_i2c_top`, RTL of version 2.0, commit a886caa; BUG-010 and BUG-011: RTL with the safety mechanisms of 2026-12-26 |
| Version | 1 |
| Date | 2026-12-26 |
| Author | Claude Opus 5.6 |
| Evidence documents | `verification/docs/dv_spec.md`, `spec/VLSIT_I2C_CONTROLLER_HDS/` |

**How to read this report.** It holds the bugs found by the step `rtl_generation`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-001 | Direction of a 10-bit address is taken from its second byte | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-002 | A word that arrives just after the read of an empty queue is lost | Critical | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-003 | The first START after a reset comes up to 16383 core cycles late | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-004 | No parity event when the engine refuses the wrong word | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-005 | A 10-bit address is not accepted when software decides late | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-006 | The target waits for ever when the software decision is switched off during the wait | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-007 | Some paths have more than 15 gates between two flops | Medium | RTL defect | Need more info | Need more info | Open |
| BUG-008 | Two texts of the specification disagree about the end of an extend time-out | Low | Specification defect | Update document | Update document | Closed |
| BUG-009 | The generated register block breaks naming and comment rules | Low | Tool or flow issue | Waive | Waive | Closed |
| BUG-010 | The lockstep copies leave the reset at a time that is not fixed | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-011 | An injected APB parity error is lost when it arrives in an access phase | Low | RTL defect | Fix RTL | Fix RTL | Closed |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 11 |
| Critical | 1 |
| High | 5 |
| Medium | 2 |
| Low | 3 |
| Pending confirmation | 0 |
| Engineer confirmed | 11 |
| Closed | 10 |

## 3. Bugs

### BUG-001 Direction of a 10-bit address is taken from its second byte

| Field | Value |
|---|---|
| ID | BUG-001 |
| Title | Direction of a 10-bit address is taken from its second byte |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | block |
| Found by | Test 7 |
| Testcase | Test 7, configuration fast |
| Seed | not applicable |
| Log | `out/fault_7/test_7.log:13`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 7` puts the defect back into a copy of the RTL and runs the test |
| Symptom | After the second byte of an own 10-bit address with bit 0 = 1 the target goes into the transmit direction and holds SCL low for ever |
| Expected | Specification section 10.1 (target engine) and REF-001 section 3.1.11: the second byte holds address bits 7 to 0; the direction is bit 0 of the first byte |
| Root-cause analysis | The direction was read from bit 0 of the shift register after every address byte. The fix masks it for the second byte: `rtl/m_i2c_tgt.sv:519` |
| Evidence | With the defect test 7 reports "SCL is held low for ever after ten 2 ack" |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: a 10-bit write to an odd address stops the bus |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found before the first delivery; test 7 fails with the defect and passes without it |
| Conclusion | The target must not read a direction from the second address byte. The fix is one gate |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-26 |
| Resolution | Fixed in commit a886caa. Before the fix: run `--faults 7` (test 7, defect put back) fails. After the fix: test 7 passes in the configurations fast, safe, tgt, syn, regression of 2026-12-25 on the RTL of commit ae78c37 |
| Status | Closed |

### BUG-002 A word that arrives just after the read of an empty queue is lost

| Field | Value |
|---|---|
| ID | BUG-002 |
| Title | A word that arrives just after the read of an empty queue is lost |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | block |
| Found by | Test 18 |
| Testcase | Test 18, configuration fast |
| Seed | not applicable |
| Log | `out/fault_18/test_18.log:13`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 18` puts the defect back into a copy of the RTL and runs the test |
| Symptom | A response never appears when software polls `i2c_resp` at the moment the response is stored |
| Expected | Specification section 11.3: a read removes a word only when the read returned a word |
| Root-cause analysis | The pop used the valid flag one cycle after the read data were taken. A word that arrived in this cycle was removed unseen. The valid flags of the read cycle are now stored: `rtl/m_i2c_host.sv:565` |
| Evidence | With the defect test 18 reports "response at a random phase resp valid got 0 want 1" |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Critical: software waits for ever for a response that was lost |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found before the first delivery; test 18 fails with the defect and passes without it |
| Conclusion | Read and pop must use the same valid flag. The fix is a 3-bit register |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-26 |
| Resolution | Fixed in commit a886caa. Before the fix: run `--faults 18` (test 18, defect put back) fails. After the fix: test 18 passes in the configurations fast, safe, min, ctrl, tgt, syn, regression of 2026-12-25 on the RTL of commit ae78c37 |
| Status | Closed |

### BUG-003 The first START after a reset comes up to 16383 core cycles late

| Field | Value |
|---|---|
| ID | BUG-003 |
| Title | The first START after a reset comes up to 16383 core cycles late |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | block |
| Found by | Test 3 |
| Testcase | Test 3, configuration fast |
| Seed | not applicable |
| Log | `out/fault_20/test_3.log:13`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 20` puts the defect back into a copy of the RTL and runs the test |
| Symptom | The first frame starts 164 us after the command at 100 MHz |
| Expected | Specification section 10.5: a START waits for the bus free time `i2c_tm_sto.buf` |
| Root-cause analysis | The bus free timer kept its reset value (all ones) because it reloads only while a line is low. It now reloads also while both roles are off: `rtl/m_i2c_pad.sv:313` |
| Evidence | With the defect test 3 reports "first START after a reset is not late" |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Medium: one late frame after each reset |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found before the first delivery; test 3 fails with the defect and passes without it |
| Conclusion | The timer must take the programmed value before the first frame |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-26 |
| Resolution | Fixed in commit a886caa. Before the fix: run `--faults 20` (test 3, defect put back) fails. After the fix: test 3 passes in the configurations fast, min, ctrl, syn, regression of 2026-12-25 on the RTL of commit ae78c37 |
| Status | Closed |

### BUG-004 No parity event when the engine refuses the wrong word

| Field | Value |
|---|---|
| ID | BUG-004 |
| Title | No parity event when the engine refuses the wrong word |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | block |
| Found by | Test 13 |
| Testcase | Test 13, configuration fast |
| Seed | not applicable |
| Log | `out/fault_21/test_13.log:13`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 21` puts the defect back into a copy of the RTL and runs the test |
| Symptom | Error 0xB is in the response, but `i2c_s_irq_raw.s_que_par` stays 0 |
| Expected | Specification section 12: every wrong queue word sets `s_que_par` |
| Root-cause analysis | The event was made at the pop, and a wrong word is not popped by the engine. It is now made by the check of the output stage, once for each word: `rtl/m_i2c_host.sv:574` |
| Evidence | With the defect test 13 reports "s_que_par got 0 want 4" |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: a safety event is lost |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found before the first delivery; test 13 fails with the defect and passes without it |
| Conclusion | The event belongs to the check, not to the pop |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-26 |
| Resolution | Fixed in commit a886caa. Before the fix: run `--faults 21` (test 13, defect put back) fails. After the fix: test 13 passes in the configurations fast, safe, syn, regression of 2026-12-25 on the RTL of commit ae78c37 |
| Status | Closed |

### BUG-005 A 10-bit address is not accepted when software decides late

| Field | Value |
|---|---|
| ID | BUG-005 |
| Title | A 10-bit address is not accepted when software decides late |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | block |
| Found by | Test 8 |
| Testcase | Test 8, configuration fast |
| Seed | not applicable |
| Log | `out/fault_8/test_8.log:13`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 8` puts the defect back into a copy of the RTL and runs the test |
| Symptom | The second address byte gets NACK although software wrote `ack_val` = 1 |
| Expected | Specification section 11.2.7: SCL stays low until software answers, then the answer is sent |
| Root-cause analysis | The two flags of the 10-bit match were cleared in the first cycle of the decision state, so the match was lost while the target waited. They change now only when the address has been answered: `rtl/m_i2c_tgt.sv:437` |
| Evidence | With the defect test 8 reports "ten 2 ack got 0 want 1" |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: 10-bit addresses do not work with the software decision |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found before the first delivery; test 8 fails with the defect and passes without it |
| Conclusion | The match must stay valid for the whole decision |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-26 |
| Resolution | Fixed in commit a886caa. Before the fix: run `--faults 8` (test 8, defect put back) fails. After the fix: test 8 passes in the configurations fast, safe, tgt, syn, regression of 2026-12-25 on the RTL of commit ae78c37 |
| Status | Closed |

### BUG-006 The target waits for ever when the software decision is switched off during the wait

| Field | Value |
|---|---|
| ID | BUG-006 |
| Title | The target waits for ever when the software decision is switched off during the wait |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | block |
| Found by | Test 8 |
| Testcase | Test 8, configuration fast |
| Seed | not applicable |
| Log | `out/fault_22/test_8.log:13`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 22` puts the defect back into a copy of the RTL and runs the test |
| Symptom | SCL stays low for ever after software clears the acknowledge option |
| Expected | Specification section 10.1: hardware answers when the option is off |
| Root-cause analysis | The entry was already stored, and the hardware answer was given only in the cycle of the store. A stored entry without the software option now gets the hardware answer: `rtl/m_i2c_tgt.sv:451` |
| Evidence | With the defect test 8 reports "SCL is held low for ever" |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: a register write at the wrong time stops the bus until the low time-out |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found before the first delivery; test 8 fails with the defect and passes without it |
| Conclusion | The decision needs a defined answer for each value of the option |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-26 |
| Resolution | Fixed in commit a886caa. Before the fix: run `--faults 22` (test 8, defect put back) fails. After the fix: test 8 passes in the configurations fast, safe, tgt, syn, regression of 2026-12-25 on the RTL of commit ae78c37 |
| Status | Closed |

### BUG-007 Some paths have more than 15 gates between two flops

| Field | Value |
|---|---|
| ID | BUG-007 |
| Title | Some paths have more than 15 gates between two flops |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | tool |
| Found by | Logic depth measurement with yosys, generic two-input gates; measured again with the cells of 000_Common |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | `vlsit_logic_depth.py measure rtl/filelist.f --top m_i2c_top --max-depth 15`. Second measurement: yosys, flattened default configuration, `abc` with a gate list made from the functions of the cells `VLSIT_CELL_*` of `000_Common/rtl_cells`, every cell with delay 1, then the longest chain of cells between two flops |
| Symptom | Generic two-input gates: deepest path 19 gates: register block address to the parity logic. Library queue: read pointer to read data 18, write pointer to full flag 17. Own logic: 6 end points with 16 gates; with a mapping for speed only one register is left with 16. Cells of 000_Common: deepest path 16 cells, one end point (`reg_ack` of `m_i2c_tgt`); register address to the parity logic 15, queue read data 12, queue full flag 11, bit engine state 13, `reg_err` 10 |
| Expected | Specification section 13.1 (FREQ-001): at most 15 gates at 600 MHz |
| Root-cause analysis | (1) The address of the register block is an APB flop that is stable two core periods before its use, so 19 gates are not a one-cycle path. (2) The queue read is registered, reads are at least 4 cycles apart, so the read pointer path may use two cycles. (3) The path from the write pointer to the full flag of m_vlsit_sfifo_wr is a real one-cycle path: pushes can be 2 cycles apart. The flag is loaded at `002_SyncFIFO/rtl/m_vlsit_sfifo_wr.sv:157`. (4) The own end points are `reg_err` and the state of the bit engine. (5) With the cells of 000_Common the paths of items 1 to 4 are at 15 cells or less, because one cell replaces several two-input gates. One path is left above the limit: from the state of the target engine through the decision to acknowledge to `reg_ack`, 16 cells, 4 of them inverters. The same path has 14 generic gates, where a gate with one inverted input counts as one |
| Evidence | Item 2: simulation with wrong read data in the unstable cycle, 20 runs without an error, and `rtl/m_i2c_host.sv:345`. Item 3: no exception is possible. Item 5: two mappings, with all cells and without `MUX4`, `XOR3` and `XNOR3`, give the same numbers for these paths. 000_Common holds functional models only: no Liberty file, and no delay data in the logic cells and flops |
| Classification | RTL defect |
| Confidence | FACT for the gate and cell counts; INFERENCE for the timing, because 000_Common has no delay data and no timing tool was available |
| Severity | Medium: 600 MHz is not proven; a count of gates or cells is an estimate, and a cell with 3 or 4 inputs is slower than a two-input gate |
| Proposed action | Need more info: a Liberty file (`.lib`) of the target technology is needed to measure the delay. Until then no change of the library queue, of the clock limit or of EXC-007. If the timing run fails: shorten the path to `reg_ack` in `m_i2c_tgt`; for item 3 change the library queue (002_SyncFIFO, not part of this IP) or lower the core clock; for item 2 accept EXC-007 in `sdc/vlsit_i2c.sdc` |
| Conclusion | With the cells of 000_Common one end point is one cell above the limit of 15, and the library queue is within it. With generic two-input gates the queue is above the limit. The counts do not prove 600 MHz; a timing run with the Liberty file decides |
| Engineer Confirmation | Need more info |
| Engineer | IP owner |
| Date | 2026-12-26 |
| Resolution | The IP owner named 000_Common as the cell library. The cell levels were measured with it on 2026-12-25; it holds no timing data. Open question to the IP owner: the Liberty file of the target technology. Decision of the IP owner on 2026-12-26: deferred, to be reviewed later. No change of the RTL or of the constraints now; 600 MHz stays not proven |
| Status | Open |

### BUG-008 Two texts of the specification disagree about the end of an extend time-out

| Field | Value |
|---|---|
| ID | BUG-008 |
| Title | Two texts of the specification disagree about the end of an extend time-out |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | review |
| Found by | Reading the specification while writing the RTL |
| Testcase | Test 11, configuration fast |
| Seed | not applicable |
| Log | not run |
| Reproduction | Compare section 12, row ERR-006, with section 10.2, row OP-008, and with the global transition G1 of the bit engine |
| Symptom | ERR-006 says that the controller releases the bus after a STOP. OP-008 and G1 say that both lines are released at once |
| Expected | One behavior in all sections |
| Root-cause analysis | The RTL follows OP-008 and G1: no STOP is sent after error 0x6. `rtl/m_i2c_ctrl_bit.sv:197` is the first use of the time-out |
| Evidence | Test 11 checks error 0x6 and the released lines |
| Classification | Specification defect |
| Confidence | FACT |
| Severity | Low: another device sees no STOP and uses the bus idle time to find the free bus |
| Proposed action | Update document: change row ERR-006 to "Both lines released; no STOP" |
| Conclusion | Two of three texts and the RTL agree. The author recommends to correct ERR-006 |
| Engineer Confirmation | Update document |
| Engineer | IP owner |
| Date | 2026-12-25 |
| Resolution | `spec/VLSIT_I2C_CONTROLLER_HDS/VLSIT_I2C_CONTROLLER_HDS.md`, draft 0.1 of 2026-12-25: row ERR-006 corrected, DEC-017 decided |
| Status | Closed |

### BUG-009 The generated register block breaks naming and comment rules

| Field | Value |
|---|---|
| ID | BUG-009 |
| Title | The generated register block breaks naming and comment rules |
| Source ID | none |
| Found on | 2026-12-25 |
| Level | tool |
| Found by | `vlsit_rtl_check.py check` |
| Testcase | not applicable |
| Seed | not applicable |
| Log | not run |
| Reproduction | `vlsit_rtl_check.py check rtl` |
| Symptom | 41 errors and 74 warnings, all in `rtl/csr/`: 40 names above 30 characters (NAM-07), one long comment line (CMT-05); warnings CMT-01, NAM-08, PAR-03, R-027 |
| Expected | VLSIT_RTL_Design_Rule.md without a finding |
| Root-cause analysis | APB-CSR-Generator joins register and field names to port names and writes its own comments. The files must not be edited by hand |
| Evidence | The own modules have no finding |
| Classification | Tool or flow issue |
| Confidence | FACT |
| Severity | Low: no effect on the function |
| Proposed action | Waive for the generated files, or change the generator (another repository) |
| Conclusion | The findings can be removed only in the generator. The author recommends a waiver for generated files |
| Engineer Confirmation | Waive |
| Engineer | IP owner |
| Date | 2026-12-25 |
| Resolution | Waiver WV-001 for the generated files in `rtl/csr/`. Reason: the names and comments come from APB-CSR-Generator and the files must not be edited by hand. Risk: none for the function; long names are harder to read in reports. Reopen when the generator can make shorter names, or when a finding of another rule appears in these files |
| Status | Closed |

### BUG-010 The lockstep copies leave the reset at a time that is not fixed

| Field | Value |
|---|---|
| ID | BUG-010 |
| Title | The lockstep copies leave the reset at a time that is not fixed |
| Source ID | none |
| Found on | 2026-12-26 |
| Level | block |
| Found by | Tests 20 to 25 in the configuration asild |
| Testcase | Test 24, configuration asilb |
| Seed | not applicable |
| Log | `out/fault_34/test_24.log:12`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 34` puts the defect back into a copy of the RTL and runs the test |
| Symptom | After some resets `alm_dcls_eng` and `alm_dcls_host` are set without a fault |
| Expected | Module specification M09 section 11: the copies leave the reset exactly 2 cycles after the main copies, and no event is given without a fault (TEST-031) |
| Root-cause analysis | The reset of the copies came from a reset synchronizer of the library. Its simulation model adds 0 to 2 cycles at random, so the copies started 2, 3 or 4 cycles late instead of always 2. With 3 cycles the difference ends before the compare starts. With 4 cycles it is still there when the compare starts, and the alarm is set. The fix uses two plain flops in the lockstep module, `rtl/m_i2c_sfty_dcls.sv:515`, and a scan multiplexer in the top, `rtl/m_i2c_top.sv:1996` |
| Evidence | With the defect: "FAIL pad monitor @3875000: clean got 4 want 0" (bit 2 is `alm_dcls_eng`). The first run in asild gave "clean got 44 want 0" at the same time (bits 2 and 6). With the fix test 24 passes in asilb and asild, and test 23 passes with four metastability seeds |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | High: a false alarm stops the IP in the safe state until the next reset |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found while the safety logic was written |
| Conclusion | The delay of the copies must be fixed, so a synchronizer cannot make it. The core reset is already released with this clock, so plain flops are enough |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-27 |
| Resolution | Fixed in commit e723c75. Before the fix: run `--faults 34` (test 24, defect put back) fails. After the fix: test 24 passes in the configurations asilb and asild, and test 23 passes in asild with four metastability seeds, regression of 2026-12-26 on the RTL of this commit |
| Status | Closed |

### BUG-011 An injected APB parity error is lost when it arrives in an access phase

| Field | Value |
|---|---|
| ID | BUG-011 |
| Title | An injected APB parity error is lost when it arrives in an access phase |
| Source ID | none |
| Found on | 2026-12-26 |
| Level | block |
| Found by | Test 28 in the configuration asild |
| Testcase | Test 28, configuration asilb |
| Seed | not applicable |
| Log | `out/fault_33/test_28.log:12`, made by the command of the row Reproduction |
| Reproduction | `python verification/env/i2c_v2/run_i2c.py --out out --faults 33` puts the defect back into a copy of the RTL and runs the test |
| Symptom | "inj_apb_par PSLVERR got 0 want 1": the alarm comes, but the access is not refused |
| Expected | Specification section 11.2.17: the next APB access is refused with PSLVERR |
| Root-cause analysis | The request crosses from the core clock to the APB clock and can arrive while an access is in its access phase. Only a setup phase can refuse an access, but the request was used up in the access phase. The fix inverts the parity bit in a setup phase only: `rtl/m_i2c_glue.sv:137` |
| Evidence | With the defect: "FAIL injection @1141917000: inj_apb_par PSLVERR got 0 want 1", and the injection is lost at several of the 40 tested phases. With the fix test 28 passes in asilb and asild, and in asild with four metastability seeds |
| Classification | RTL defect |
| Confidence | FACT |
| Severity | Low: only the self-test of software sees it; a real parity error in an access phase is reported as specified |
| Proposed action | Fix RTL: the change is already in the delivered RTL, because the defect was found while the safety logic was written |
| Conclusion | The injection must wait for a setup phase |
| Engineer Confirmation | Fix RTL |
| Engineer | IP owner |
| Date | 2026-12-27 |
| Resolution | Fixed in commit e723c75. Before the fix: run `--faults 33` (test 28, defect put back) fails. After the fix: test 28 passes in the configurations asilb and asild, and in asild with four metastability seeds, regression of 2026-12-26 on the RTL of this commit |
| Status | Closed |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.

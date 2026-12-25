# I2C Controller 2.0 - Design Verification Specification

| Item | Value |
|---|---|
| Document | `verification/docs/dv_spec.md` |
| IP | I2C Controller 2.0, top module `m_i2c_top`, folder `026_I2C_Controller` |
| Version | 1.0 |
| Issue | as-built |
| Date | 2026-12-25 |
| Status | Draft for engineering review. No part of this document is a sign-off. |
| Author | Claude Opus 5.6 |
| Companion documents | `bug_report/vlsit_i2c_controller_rtl_generation.md` |
| Diagram source | `figures/dv_env.drawio`, `figures/dv_tb_structure.drawio` |

**How to read this document.** Every number was read from the logs of the runs of 2026-12-25. The logs are made again with the commands of appendix A; they are not stored in the repository. Paths are relative to the IP root. Sections 2 to 8 describe the method, sections 9 to 11 the results, and section 12 what was not done.

---

## 1. Introduction

### 1.1 Purpose

This document describes how the RTL of version 2.0 was tested: the environment, the tests, the rule for a pass, the results and the gaps.

### 1.2 Scope

In scope:

- The RTL of `rtl/filelist.f` in six configurations (section 4.4).
- Functional simulation, both branches of the library cells, and the metastability model of the library synchronizer.

Out of scope:

- Formal verification: planned in specification section 15.4, not done (section 12.2).
- Gate-level simulation, power-aware simulation and X-propagation: no netlist and no library were available.
- CDC and RDC analysis with a tool: not done.

### 1.3 References

| Key | Document |
|---|---|
| HDS | `spec/VLSIT_I2C_CONTROLLER_HDS/VLSIT_I2C_CONTROLLER_HDS.md`, sections 3, 10, 11, 12 and 15 |
| REF-001 | I2C-bus specification and user manual, UM10204 |
| REF-002 | System Management Bus specification, as named in section 2 of the HDS |

### 1.4 Abbreviations

| Term | Meaning |
|---|---|
| DUT | Design under test |
| APB | Advanced Peripheral Bus |
| ARP | SMBus address resolution protocol |
| PEC | Packet error code, the SMBus checksum |

### 1.5 DUT boundary (R-298)

| Item | Value | Source |
|---|---|---|
| Top module and parameters | `m_i2c_top`, one instance; parameters of section 4.4 | `verification/env/i2c_v2/tb_i2c_env.sv:34` |
| Inside the DUT | All modules of the filelist, with the library cells | `rtl/filelist.f` |
| Modelled by the environment | Pads, pull-up and rise time, a target, a second controller, software, DMA | `verification/env/i2c_v2/tb_i2c_env.sv:2` |
| Clocks and resets at the boundary | `i_clk_core` 100 MHz in functional tests and 5 MHz to 600 MHz in tests 16 and 17; `i_clk_apb` 125 MHz and ratios 1:12 to 12:1 in test 18; both resets active low | `verification/env/i2c_v2/tb_i2c_env.sv:8` |

### 1.6 Superseded documents (R-297)

| Earlier document | What it held | Replaced by section |
|---|---|---|
| The other files in `verification/docs/` | Plans and reports of the older RTL | None: they describe a design that is no longer in `rtl/` |

---

## 2. Verification strategy

### 2.1 Goals

1. Every function requirement of HDS section 3 has a test that fails when the function is broken.
2. Bus times are inside the tables of REF-001 at 600 MHz and at the lowest core clocks.
3. The optional parts can be left out without a change of the rest.

### 2.2 Levels

| Level | Scope | Location | Simulator or tool | Oracle |
|---|---|---|---|---|
| IP simulation | `m_i2c_top` | `verification/env/i2c_v2/` | Verilator 5 | Models, monitor, check calls, assertions |
| Qualification | The tests themselves | `run_i2c.py --faults` | Verilator 5 | 22 injected faults |

### 2.3 Principles

- **Independent oracles.** The models, the monitor and the checksum were written from the HDS and REF-001. They use no code of the RTL.
- **The tools judge.** The runner applies the rule of section 8.4.
- **Fail before, pass after.** Each of the six RTL bugs is one of the injected faults.
- **Time budget.** A build takes about one minute, the longest test less than 100 s.

### 2.4 Method allocation

| Feature group (specification) | Unit level | Block / system level | Reference model | Monitor or assertion checks | Status of the method |
|---|---|---|---|---|---|
| Controller transfers, checksum, errors | - | Tests 1 to 6, 11 | Target model, checksum function | Monitor, 21 to 41 | Measured |
| Target, wake-up, SMBus | - | Tests 7 to 10, 19 | Controller model | Monitor, 21 to 41 | Measured |
| Registers, interrupts, DMA | - | Tests 12, 18 | Register table | 0 to 20, 42, 43 | Measured |
| Safety | - | Tests 13 to 15 | - | 18 to 20 | Measured |
| Times and lowest clock | - | Tests 16, 17 | Tables of REF-001 | Time measurement of the monitor | Measured |

### 2.5 Goals that drive the environment

| Goal | Value | Source |
|---|---|---|
| DUT interfaces and protocols | APB4 completer, I2C and SMBus in both roles, DMA requests | HDS section 6 |
| Reference model | SystemVerilog models in the testbench | HDS section 15.1 |
| Configurations to cover | Six | HDS section 8 |
| Tools available | Verilator, yosys, Python | - |

### 2.6 Traceability (R-305)

The table was written from the test headers. The runner prints the result of each test:

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run
```

| Requirement | Testcases | Checks | Coverage bins | Latest result |
|---|---|---|---|---|
| REQ-CLK-001 | 18 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-CLK-003 | 17 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-ERR-001 | 11 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-ERR-002 | 11 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-001 | 1 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-002 | 1 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-003 | 16 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-004 | 4 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-005 | 3, 4 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-006 | 5 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-007 | 6 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-008 | 7 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-009 | 8 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-010 | 9 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-011 | 2, 8 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-012 | 10 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-013 | 19 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-FUNC-014 | 19 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-25 |
| REQ-IF-003 | 12 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-IF-004 | 12 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-RESET-001 | 18 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-SAFE-001 | 15 | assertions 0 to 20, check calls | no covergroup | pass 2026-12-25 |
| REQ-SAFE-002 | 13, 14 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-SAFE-003 | 13 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-SAFE-004 | 13 | check calls, check calls | no covergroup | pass 2026-12-25 |
| REQ-IF-001 | all | `n_hv` counter, assertions 22 and 23 | no covergroup | pass 2026-12-25 |
| REQ-PARAM-001 | none: checked by elaboration | Illegal values stop the elaboration | - | pass, one set of illegal values |
| REQ-CLK-002, REQ-RTL-001 | none: checked by synthesis | Logic depth, latch report | - | open: BUG-007 |

Requirements without a test: REQ-IF-002 (no pulse at an enable) is met by structure only, because all enables come from flops.

---

## 3. Environment options and the user's choice (R-249)

### 3.1 Option summaries

#### Option A: SystemVerilog modules and tasks

- Methodology: one module with drivers, models and a monitor; tests are tasks.
- Reused: metastability model of `000_Common`.
- New testcase: one task and one line in `run_test`.

#### Option B: UVM

- Methodology: agents for APB and I2C, scoreboard and sequences.
- Reused: nothing available in this repository.
- New testcase: one sequence and one test class.

### 3.2 Comparison

| Criterion | Option A | Option B |
|---|---|---|
| Reuse across tests | Yes | Yes |
| Vertical reuse | Low | High |
| Horizontal reuse | Medium | High |
| Effort for one testcase | 5 to 30 lines | 50 lines or more |
| Effort for the environment | Small | Large |
| Simulation speed | High with Verilator | Lower |
| Random stimulus and coverage | By hand | Built in |
| Reference model integration | Direct | Through a scoreboard |
| Debug | Prints and VCD | Transaction log |
| Tools and licenses | Free | A UVM simulator |
| Main risk | No functional coverage | Time and license |
| Fit for this DUT | Good for a block of this size | Good for a product line |

### 3.3 Recommendation

Option A, because only free tools were available.

### 3.4 User's choice

| Decision | Value |
|---|---|
| Chosen option | A, chosen by the author |
| User's reason or own idea (verbatim) | The user was not asked |
| Date and person | 2026-12-25, author; the engineer may change it |

---

## 4. Environment architecture

### 4.1 Block diagrams (R-292, R-296)

![Figure 1 - Environment](figures/dv_env.svg)

*Figure 1 - Environment: the DUT, the APB driver, the bus with both models, the monitor and the assertions.*

![Figure 2 - Testbench structure](figures/dv_tb_structure.svg)

*Figure 2 - Testbench structure: files and the hierarchy from the runner to the DUT.*

Legend: a solid box is the DUT, a dashed box is a part of the testbench, and an arrow shows who drives the signals. The monitor and the assertions only observe. Labels of figure 1: CALL = task calls, BT = lines of the target model, BC = lines of the controller model, SV = sampled ports, EXP = list for the compare. Labels of figure 2: BLD = build and run, INST = instance, I1 to I4 = order of the included files.

### 4.2 Layers

| Layer | Contents | Changes when a new test is added? |
|---|---|---|
| Test | `tb_i2c_tests.svh` | Yes |
| Environment | `tb_i2c_env.sv`, `tb_i2c_sva.svh` | No |
| Runner | `run_i2c.py` | One number in the list of a configuration |

### 4.3 File map

| File | Lines | Role |
|---|---|---|
| `verification/env/i2c_v2/tb_i2c_env.sv` | 245 | Clocks, resets, APB driver, bus model, target model, controller model, monitor and end of test. |
| `verification/env/i2c_v2/tb_i2c_tests.svh` | 355 | One task for each test and the selection by number. |
| `verification/env/i2c_v2/tb_i2c_regs.svh` | 7 | Reset values and write masks, taken from the register workbook. |
| `verification/env/i2c_v2/tb_i2c_flips.svh` | 94 | Flips one bit in each protected register and expects one event. |
| `verification/env/i2c_v2/tb_i2c_sva.svh` | 82 | 44 checks of APB, I2C and their relation, with hit counters. |
| `verification/env/i2c_v2/tb_dbg.svh` | 8 | Prints states for the analysis of a failure. |
| `verification/env/i2c_v2/run_i2c.py` | 157 | Builds, runs, applies the pass rule and collects the hits. |

### 4.4 Configuration

| Name | Parameters that differ from the default | Purpose |
|---|---|---|
| fast | None | All functions, address resolution by software |
| safe | `PARA_APB_PAR_EN` = 1, `PARA_ARP_HW` = 1 | Safety options |
| min | No target, High-speed, Ultra Fast-mode, wake-up or parity; queues of 4 words | Smallest controller |
| ctrl | No target, no wake-up | Controller only |
| tgt | No controller, no Ultra Fast-mode, no parity | Target only |
| syn | `PARA_APB_PAR_EN` = 1, `VLSIT_SYNTHESIS` | Library cells instead of the simulation models |

### 4.5 Directory layout

```text
verification/env/i2c_v2/   testbench and runner
verification/docs/         this document and its figures
```

### 4.6 Interfaces and signals (R-298)

| Interface | Signals (name[width]) | Direction (from the DUT) | Clock | Reset | Protocol and revision | Driven by | Observed by |
|---|---|---|---|---|---|---|---|
| APB | i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr[15:0], i_apb_pwdata[31:0], i_apb_pstrb[3:0], i_apb_pprot[2:0]; o_apb_pready, o_apb_prdata[31:0], o_apb_pslverr; check bits | in; out | i_clk_apb | i_rst_n_apb | APB4 with parity | `apb` | Assertions 0 to 20 |
| I2C pads | i_pad_scl, i_pad_sda, i_pad_alert_n; o_pad_* | in; out | asynchronous, i_clk_core | i_rst_n_core | REF-001, REF-002 | Bus model | Monitor, assertions 21 to 41 |
| DMA | o_dma_*_req; i_dma_*_ack | out; in | i_clk_core | i_rst_n_core | HDS section 6.3 | Test 12 | Assertion 30 |
| Interrupts | o_int_ctrl, o_int_tgt, o_int_safe, o_wake_req | out | i_clk_core | i_rst_n_core | Level | DUT | Tests 9, 12 |

### 4.7 Build flow (R-299)

| Configuration | Filelist(s) | Simulator | Command (from a clean checkout) | Output folder |
|---|---|---|---|---|
| all | Library search in `rtl/`, `000_Common/` and `002_SyncFIFO/`, set in `run_i2c.py` | Verilator 5 | `python verification/env/i2c_v2/run_i2c.py --out OUT` | the folder given with `--out` |

Prerequisites: Verilator 5 with `--timing`, make and a C++20 compiler in PATH; the folders `000_Common` and `002_SyncFIFO` next to the IP folder. `I2C_CFLAGS` can add compiler options.

---

## 5. Component description

### 5.1 tb_i2c_env.sv: top of the testbench

`verification/env/i2c_v2/tb_i2c_env.sv`

**Purpose.** Clocks, resets, APB driver, bus model, target model, controller model, monitor and end of test.

**Parameters and defines.** `P_CTRL, P_TGT, P_HS, P_UFM, P_WAKE, P_ARP, P_APBP, P_DPAR, P_ADDR, P_CD, P_DD` set the parameters of the DUT.

**Internal diagram.** Figure 1.

**Limitations.** The bus model has one rise time for a line and no capacitive coupling. The metastability of the pins is modelled only in the library synchronizer.

### 5.2 tb_i2c_tests.svh: tests 1 to 19

`verification/env/i2c_v2/tb_i2c_tests.svh`

**Purpose.** One task for each test and the selection by number.

**Parameters and defines.** `+TEST=n` selects the test.

**Internal diagram.** Not needed: a list of tasks.

**Limitations.** Most tests are directed. Only 6 places use random values.

### 5.3 tb_i2c_regs.svh: register table

`verification/env/i2c_v2/tb_i2c_regs.svh`

**Purpose.** Reset values and write masks, taken from the register workbook.

**Parameters and defines.** None.

**Internal diagram.** Not needed: a table.

**Limitations.** It holds no access rules of single fields.

### 5.4 tb_i2c_flips.svh: bit flips

`verification/env/i2c_v2/tb_i2c_flips.svh`

**Purpose.** Flips one bit in each protected register and expects one event.

**Parameters and defines.** None.

**Internal diagram.** Not needed: a list.

**Limitations.** It writes into the DUT by hierarchical names. This is the only file that does, with test 14.

### 5.5 tb_i2c_sva.svh: assertions

`verification/env/i2c_v2/tb_i2c_sva.svh`

**Purpose.** 44 checks of APB, I2C and their relation, with hit counters.

**Parameters and defines.** None.

**Internal diagram.** Not needed: a list of checks.

**Limitations.** They are sampled at a clock, so a pulse between two edges is not seen.

### 5.6 tb_dbg.svh: debug trace

`verification/env/i2c_v2/tb_dbg.svh`

**Purpose.** Prints states for the analysis of a failure.

**Parameters and defines.** `+define+TB_DBG`, `+DBG`.

**Internal diagram.** Not needed: print statements.

**Limitations.** It checks nothing.

### 5.7 run_i2c.py: runner

`verification/env/i2c_v2/run_i2c.py`

**Purpose.** Builds, runs, applies the pass rule and collects the hits.

**Parameters and defines.** See the help text of the file.

**Internal diagram.** Figure 2.

**Limitations.** It needs Verilator 5 with timing support. Other simulators were not tried.

---

## 6. Methodology and reuse design

### 6.1 Methodology

- Stimulus: register writes as software does them, following the sequences of HDS section 11.2.
- Reset in the middle of traffic and stopped clocks: test 18.
- End of test: each wait has a time limit, and the runner stops a run after 400 s.
- Error injection: the models, the `i2c_inj` registers, and hierarchical writes in test 14 only.

### 6.2 Reuse design (R-287)

| Mechanism | How it is used here |
|---|---|
| Parameters | One source for six configurations |
| Models | The controller and target models know only the bus lines |

### 6.3 Coverage strategy (R-303)

| Metric | Kind | Target | Measured by | Merged over |
|---|---|---|---|---|
| Assertion reached | functional | 44 of 44 | Hit counters | All configurations |
| Injected faults found | functional | 22 of 22 | `--faults` | One configuration for each fault |
| Line, branch, toggle | code | To be agreed | Not measured | - |

- Merge: the runner adds the hits of all runs.
- Exclusions and waivers: none.
- Fast closure: run one test with `--cfg` and `--test`.

### 6.4 Regression and branches (R-304)

| Tier | Tests | Seeds per test | Time budget | When it runs |
|---|---|---|---|---|
| quick | `--cfg fast` | 1 | 3 minutes | Every change |
| full | All, `--msync`, `--faults` | 1 and 4 | 30 minutes | Before a release |

| Branch | Applies? | Command | Seeds | Defects it can expose |
|---|---|---|---|---|
| RTL | yes | default | 1 | Functional defects |
| Netlist (gate level) | no: no library | - | - | Synthesis differences |
| Library cells (`VLSIT_SYNTHESIS`) | yes | `--cfg syn` | 1 | Wrong connection of a cell |
| Metastability | yes | `--msync 1 2 3 4` | 4 | A crossing that fails when a synchronizer resolves late |

---

## 7. How to write a test

### 7.1 File template

```systemverilog
// T20 REQ-FUNC-xxx
// Purpose   : what is checked
// Checks    : C1 ..., C2 ...
// Oracle    : section of the HDS or table of REF-001
// Defect    : the fault that the test finds
// Replay    : python run_i2c.py --out OUT --cfg fast --test 20
task automatic t_new();
  tname = "new"; fast(); on(1);
  cmd('h50, 0, 0, C_STOP); resp(0, 0, "address only");
endtask
```

### 7.2 Build-time configuration

| Macro, define or plusarg | Where | Effect |
|---|---|---|
| `P_*` | Runner, `CFG` | Parameters of the DUT |
| `TB_VCD` | `--vcd` | Waveform `tN.vcd` |
| `+AFIFO_MSYNC_SEED` | `--msync` | Seed of the metastability model |

### 7.3 Environment API

| Call | Purpose |
|---|---|
| `wr`, `rd`, `exp_rd`, `poll` | Register access and check |
| `cmd`, `resp` | Queue a command, check its response |
| `mon_exp` | Compare the observed frames |
| `bc_start`, `bc_w`, `bc_r`, `bc_stop` | Frames of the second controller |
| `trx` | Check an entry of the target receive queue |

### 7.4 Rules for a test

1. Every expected value is checked with a check call.
2. Expected values come from the HDS or REF-001, never from the DUT.
3. Every wait has a time limit.
4. A new test comes with an injected fault that it finds.

### 7.5 Worked example

```systemverilog
bt_tx = {8'h11, 8'h22}; wr(TX, 32'h10); cmd('h50, 0, 1, 0); cmd('h50, 1, 2, C_STOP);
resp(1, 0, "offset"); resp(2, 0, "read"); exp_rd(RX, 32'h2211, "read data");
```

### 7.6 Running a test

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --cfg fast --test 4
```

### 7.7 Review checklist for a new or changed test

| # | Question |
|---|---|
| 1 | Does the header name the requirement? |
| 2 | Has every checkpoint a check call? |
| 3 | Do the expected values come from the specification? |
| 4 | Does an injected fault make it fail? |
| 5 | Has every wait a limit? |
| 6 | Is it in the list of each configuration that it fits? |

### 7.8 Testcase structure, randomization and self-checking (R-300)

- Structure: reset, set-up, traffic, checks, summary line.
- Seeds: random values come from the simulator with its default seed, so a run is repeatable. The metastability seed is printed in the log.
- Replay: the same command with the same `--msync` number.
- Self-checking: every value is compared during the run.

---

## 8. How correctness is ensured

### 8.1 Oracles

| Oracle | Source of the expected behaviour | What it reads | What it detects | What it cannot detect |
|---|---|---|---|---|
| Check calls | HDS | Registers | Wrong status or data | What the author did not check |
| Bus monitor | REF-001 | Bus lines | Wrong frames and times | Pulses shorter than the event resolution |
| Models | REF-001, REF-002 | Bus lines | A side that does not follow the protocol | Behavior of real devices outside the standard |
| Assertions | APB, REF-001 | Ports | Protocol errors in every test | Pulses between two clock edges |

### 8.2 Qualification of the oracles

Each fault is put into a copy of the RTL. The test must report an error. A run that reaches its time limit or crashes does not count. In the first run test 18 with fault 18 reached the limit of 400 s, because that build was not optimized; the result in the table is from a second run with an optimized build and `--limit 900`.

| Fault | Meaning | Test | First error |
|---|---|---|---|
| 1 | block count is not taken from the first byte | 1 | xfer @5429533000: block count got 20 want 4 |
| 2 | wrong received checksum is accepted | 2 | pec @139653000: block read err got 0 want 4 |
| 3 | nack_go also passes over a write with data | 3 | nack @342325000: poll halted with nack_go got 0 want 2 |
| 4 | lost arbitration is not seen | 4 | arb @13565000: the winner keeps its frame got 1 want 0 |
| 5 | wrong High-speed controller code | 5 | hs @34213000: bus hs frame |
| 6 | Ultra Fast-mode expects an acknowledge | 6 | ufm @10053000: ufm write err got 2 want 0 |
| 7 | direction from the second address byte (BUG-001) | 7 | target @5255448000: SCL is held low for ever after ten 2 ack |
| 8 | 10-bit flag cleared before the decision (BUG-005) | 8 | tgt ack+pec @63350000: ten 2 ack got 0 want 1 |
| 9 | handover from the detector ends too early | 9 | wake @34318000: wake address ack got 0 want 1 |
| 10 | lost alert response is not seen | 10 | alert @23618000: loser keeps the line got 1 want 0 |
| 11 | low time-out never ends | 11 | timeout @3003693000: SCL stuck low resp valid got 0 want 1 |
| 12 | interrupt causes 8 and above are lost | 12 | irq+dma @10133000: interrupt pin got 0 want 1 |
| 13 | queue fault injection has no effect | 13 | self-test @159453000: self-test err got 0 want b |
| 14 | queue parity is not checked | 14 | bit flips @75565000: bad transmit word err got 0 want b |
| 15 | address parity bit 0 is not checked | 15 | apb parity @493000: refused got 0 want 1 |
| 16 | wrong time after the high time | 16 | timing @901236000: period of section 11.2.1 |
| 17 | target decides only at a tick (too late at the lowest clock) | 17 | lowest clock @496785000: tVD 3822 of 3450 at 5 MHz |
| 18 | read of an empty queue removes a late word (BUG-002) | 18 | reset+ratio @3613377000: response at a random phase resp valid got 0 want 1 |
| 19 | a fixed address accepts a new one | 19 | arp hardware @1526296000: a fixed address refuses another one ack got 1 want 0 |
| 20 | bus free timer keeps its reset value until the first frame (BUG-003) | 3 | nack @164050000: first START after a reset is not late |
| 21 | parity event only for a word that is taken (BUG-004) | 13 | self-test @129213000: s_que_par got 0 want 4 |
| 22 | no answer when the software option is cleared during the wait (BUG-006) | 8 | tgt ack+pec @5121883000: SCL is held low for ever after SCL held |

### 8.3 Allowance rule

No allowance mechanism. The assertion for SCL allows the recovery pulses only in the time-out test.

### 8.4 Pass rule

A run passes when its log has a line `PASSED test N` with more than 0 checks and no line that starts with `FAIL`. The regression passes when all runs pass and every assertion was reached. The rule is in `verification/env/i2c_v2/run_i2c.py:89`.

### 8.5 Evidence and reproducibility

The runner writes one log for each run to the folder of `--out`. The logs of 2026-12-25 are not in the repository.

### 8.6 Fail-before / pass-after for bug fixes

Faults 7, 8, 18, 20, 21 and 22 are the six bugs of the bug report.

### 8.7 Residual risk of the method

- The tests and the RTL have one author, so a wrong reading of the specification can be in both.
- No line, toggle or functional coverage was measured.

### 8.8 Assertions and checkers (R-301)

| Checker (file) | Protocol or interface | Bind target | Parameters | Assertion IDs | Requirements | Reset and disable | Hit count method |
|---|---|---|---|---|---|---|---|
| `tb_i2c_sva.svh` | APB | Ports of the DUT, included in the top | - | 0 to 20 | REQ-IF-003, REQ-SAFE-001 | Off in reset | Counter for each assertion |
| `tb_i2c_sva.svh` | I2C, DMA, interrupts | Ports of the DUT | - | 21 to 41 | REQ-FUNC-001 to REQ-FUNC-013, REQ-IF-001 | Off in reset, except 37 | Counter for each assertion |
| `tb_i2c_sva.svh` | APB to I2C | Ports of the DUT | - | 42, 43 | REQ-FUNC-002 | Off in reset | Counter for each assertion |

Unexercised checkers: an assertion with no hit over the full regression fails the regression.

### 8.9 Scoreboard and reference model (R-302)

| Scoreboard or model | Transactions compared | Expected side (source) | Actual side (sample point) | Matching rule | End-of-test check | Error count read by the pass rule |
|---|---|---|---|---|---|---|
| `mon_exp` | START, STOP, bytes with acknowledge | List in the test | Bus monitor | In order, complete | Each compare empties the list | `n_err` |
| `resp` | Responses | Count, error and sequence number in the test | `i2c_resp` | In order | Sequence number | `n_err` |

---

## 9. Test inventory

| Test (build options) | Scenario IDs | Purpose | Checks listed in the header | Requirements | Environment parts | Disturbance or injection | Waveform | Result and date |
|---|---|---|---|---|---|---|---|---|
| 1 xfer (fast, min, ctrl, syn) | TEST rows of section 15.2 for REQ-FUNC-001, REQ-FUNC-002 | Commands of all kinds, block read, long transfers, back-to-back commands, command to START time | 154 checks at most | REQ-FUNC-001, REQ-FUNC-002 | bus model, models, monitor, assertions | none | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 2 pec (fast, min, ctrl, syn) | TEST rows of section 15.2 for REQ-FUNC-011 | SMBus checksum as controller, read, write, block, refused checksum | 92 checks at most | REQ-FUNC-011 | bus model, models, monitor, assertions | wrong checksum | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 3 nack (fast, min, ctrl, syn) | TEST rows of section 15.2 for REQ-FUNC-005 | Refused address, repeats, bus scan, halt and resume, abort, illegal commands, full and empty queue | 118 checks at most | REQ-FUNC-005 | bus model, models, monitor, assertions | refusals | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 4 arb (fast, safe, min, ctrl, syn) | TEST rows of section 15.2 for REQ-FUNC-004, REQ-FUNC-005 | Second controller wins in the address and in the data, command during a foreign frame | 46 checks at most | REQ-FUNC-004, REQ-FUNC-005 | bus model, models, monitor, assertions | second controller | not kept; `--vcd` makes one | 2026-12-25: pass in 5 configurations |
| 5 hs (fast, ctrl, syn) | TEST rows of section 15.2 for REQ-FUNC-006 | High-speed as controller and as target | 32 checks at most | REQ-FUNC-006 | bus model, models, monitor, assertions | none | not kept; `--vcd` makes one | 2026-12-25: pass in 3 configurations |
| 6 ufm (fast, ctrl, syn) | TEST rows of section 15.2 for REQ-FUNC-007 | Ultra Fast-mode writes and illegal commands | 17 checks at most | REQ-FUNC-007 | bus model, models, monitor, assertions | none | not kept; `--vcd` makes one | 2026-12-25: pass in 3 configurations |
| 7 target (fast, safe, tgt, syn) | TEST rows of section 15.2 for REQ-FUNC-008 | All address entries, masks, 10-bit, general call, reads, repeated START | 216 checks at most | REQ-FUNC-008 | bus model, models, monitor, assertions | addresses that are not own | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 8 tgt ack+pec (fast, safe, tgt, syn) | TEST rows of section 15.2 for REQ-FUNC-009, REQ-FUNC-011 | Acknowledge by software at once, late, and option cleared during the wait; checksum as target | 95 checks at most | REQ-FUNC-009, REQ-FUNC-011 | bus model, models, monitor, assertions | late software, wrong checksum | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 9 wake (fast, safe, tgt, syn) | TEST rows of section 15.2 for REQ-FUNC-010 | Wake-up with stopped clocks, foreign addresses, arming at a START | 209 checks at most | REQ-FUNC-010 | bus model, models, monitor, assertions | stopped clocks | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 10 alert (fast, safe, tgt, syn) | TEST rows of section 15.2 for REQ-FUNC-012 | Alert response with a winner, host notify | 28 checks at most | REQ-FUNC-012 | bus model, models, monitor, assertions | second target | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 11 timeout (fast, min, ctrl, syn) | TEST rows of section 15.2 for REQ-ERR-001, REQ-ERR-002 | Low time-out, extend time-out, recovery with 0 to 10 pulses, long low | 69 checks at most | REQ-ERR-001, REQ-ERR-002 | bus model, models, monitor, assertions | stuck lines | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 12 irq+dma (fast, safe, syn) | TEST rows of section 15.2 for REQ-IF-003, REQ-IF-004 | Every cause by injection, enables, thresholds, DMA with random delay | 226 checks at most | REQ-IF-003, REQ-IF-004 | bus model, models, monitor, assertions | register injection | not kept; `--vcd` makes one | 2026-12-25: pass in 3 configurations |
| 13 self-test (fast, safe, syn) | TEST rows of section 15.2 for REQ-SAFE-002, REQ-SAFE-003, REQ-SAFE-004 | Loopback with every fault injection of section 11.2.16 | 81 checks at most | REQ-SAFE-002, REQ-SAFE-003, REQ-SAFE-004 | bus model, models, monitor, assertions | `i2c_inj` register | not kept; `--vcd` makes one | 2026-12-25: pass in 3 configurations |
| 14 bit flips (fast, safe, syn) | TEST rows of section 15.2 for REQ-SAFE-002 | One wrong bit in each protected register and in queue words | 102 checks at most | REQ-SAFE-002 | bus model, models, monitor, assertions | DUT write | not kept; `--vcd` makes one | 2026-12-25: pass in 3 configurations |
| 15 apb parity (safe, syn) | TEST rows of section 15.2 for REQ-SAFE-001 | One wrong bit in each APB check group | 85 checks at most | REQ-SAFE-001 | bus model, models, monitor, assertions | wrong check bits | not kept; `--vcd` makes one | 2026-12-25: pass in 2 configurations |
| 16 timing (fast, min, ctrl, syn) | TEST rows of section 15.2 for REQ-FUNC-003 | Bus times at 600 MHz with the values of section 11.2.1 | 139 checks at most | REQ-FUNC-003 | bus model, models, monitor, assertions | rise time | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |
| 17 lowest clock (fast) | TEST rows of section 15.2 for REQ-CLK-003 | Lowest core clocks of section 7.1 for every mode and role | 757 checks at most | REQ-CLK-003 | bus model, models, monitor, assertions | rise and fall time, clock phase | not kept; `--vcd` makes one | 2026-12-25: pass in 1 configurations |
| 18 reset+ratio (fast, safe, min, ctrl, tgt, syn) | TEST rows of section 15.2 for REQ-RESET-001, REQ-CLK-001 | Reset in traffic with stopped clocks, clock ratios 1:12 to 12:1, response at a random phase | 942 checks at most | REQ-RESET-001, REQ-CLK-001 | bus model, models, monitor, assertions | stopped clocks | not kept; `--vcd` makes one | 2026-12-25: pass in 6 configurations |
| 19 arp (fast, safe, tgt, syn) | TEST rows of section 15.2 for REQ-FUNC-013, REQ-FUNC-014 | SMBus address resolution by software (fast) and by hardware (safe) | 183 checks at most | REQ-FUNC-013, REQ-FUNC-014 | bus model, models, monitor, assertions | wrong checksum, wrong identifier | not kept; `--vcd` makes one | 2026-12-25: pass in 4 configurations |

---

## 10. Results

### 10.1 Summary

| Campaign | Date | Tests or rows | Pass | Fail | Not evidenced |
|---|---|---|---|---|---|
| Six configurations | 2026-12-25 | 69 | 69 | 0 | 0 |
| Metastability model, tests 1, 3, 4, 7, 9, 12, 13, 18, 19 with 4 seeds | 2026-12-25 | 36 | 36 | 0 | 0 |
| Injected faults | 2026-12-25 | 22 | 22 found | 0 | 0 |

Source: `test_N.log` of each configuration, made by the runner.

**Move of the top logic (HDS DEC-025).** On 2026-12-25 the logic of `m_i2c_top` moved into the new module `m_i2c_glue`. No other module was changed. What was run again and what was not:

| Item | RTL with `m_i2c_glue` | Result |
|---|---|---|
| Six configurations | Run again, 69 runs | 69 pass; the hits of all 44 assertions are the same numbers as before |
| Injected fault 15 (APB parity) | Run again, the fault is now in `m_i2c_glue` | Found |
| Equivalence of the top before and after the move | yosys, miter and SAT; the unchanged child modules and the flops are cut points | Equivalent in 7 configurations: default, APB parity, controller only and target only each with and without APB parity, and one address entry without wake-up and High-speed. Three errors put in on purpose were detected |
| Metastability model and the other 21 faults | Not run again | The results are from the RTL before the move; the equivalence covers the change |

### 10.2 Failing tests

None.

---

## 11. Coverage and assertion status

| Kind | Status | Evidence |
|---|---|---|
| Code coverage | Not measured | No output exists |
| Functional coverage | Not implemented | COV-001 to COV-005 of the HDS are open |
| Assertions | 44 active, 44 reached | Table below |
| Requirement coverage | Section 2.6 | - |

| ID | Assertion | Hits in the 69 runs |
|---|---|---|
| 0 | APB PSEL and PENABLE are known | 11760873 |
| 1 | APB PENABLE only with PSEL | 6451921 |
| 2 | APB SETUP lasts one cycle | 511191 |
| 3 | APB PADDR is stable in the transfer | 6451921 |
| 4 | APB PWRITE is stable in the transfer | 6451921 |
| 5 | APB PWDATA is stable in a write | 136675 |
| 6 | APB PSTRB is stable in the transfer | 6451921 |
| 7 | APB PPROT is stable in the transfer | 6451921 |
| 8 | APB ACCESS stays until PREADY | 5940730 |
| 9 | APB PENABLE falls after the transfer | 511081 |
| 10 | APB PREADY is known in ACCESS | 6451921 |
| 11 | APB PSLVERR is known at the end | 511191 |
| 12 | APB PRDATA is known at the end of a read | 503279 |
| 13 | APB PSTRB is 0 in a read | 6818525 |
| 14 | APB address is known with PSEL | 6963112 |
| 15 | APB write data are known | 144587 |
| 16 | APB PSLVERR is set for an address that is not aligned | 6 |
| 17 | APB transfer ends (wait limit) | 6451921 |
| 18 | APB PREADYCHK is odd parity | 3351680 |
| 19 | APB PSLVERRCHK is odd parity | 150686 |
| 20 | APB PRDATACHK is odd parity | 147682 |
| 21 | I2C outputs are known | 10907108 |
| 22 | I2C SDA is open-drain | 3441184 |
| 23 | I2C SCL is open-drain outside the current source | 3848364 |
| 24 | I2C current source only with High-speed | 5094 |
| 25 | I2C own SDA changes at SCL high only as START or STOP of the controller | 2399 |
| 26 | I2C START of this controller on a free bus or repeated | 1265 |
| 27 | I2C controller pulls SCL low only in a frame or for the recovery | 20536 |
| 28 | I2C alert output only with the target role | 16132 |
| 29 | I2C interrupt outputs are known | 10907108 |
| 30 | I2C DMA requests are known | 10907108 |
| 31 | I2C no controller interrupt without the role | 363820 |
| 32 | I2C no target interrupt without the role | 4392550 |
| 33 | I2C command queue level is not above its depth | 10907108 |
| 34 | I2C data queue level is not above its depth | 10907108 |
| 35 | I2C clock may stop only when the controller is idle | 13280 |
| 36 | I2C wake request only with the option | 560 |
| 37 | I2C lines are released in reset | 8286 |
| 38 | I2C START only after whole bytes | 44 |
| 39 | I2C STOP only after whole bytes | 143 |
| 40 | I2C SDA is known at the rising edge of SCL | 64013 |
| 41 | I2C own SDA is stable at the rising edge of SCL | 64013 |
| 42 | APB-I2C no response without a command | 1185 |
| 43 | APB-I2C START only for a command | 351 |

---

## 12. Known gaps and inconsistencies

### 12.1 Inconsistencies between files

None found that is still open. The two texts about the STOP after an extend time-out (BUG-008) agree since 2026-12-25.

### 12.2 Gaps of the method

| # | Gap | Effect |
|---|---|---|
| G1 | No formal proof of SVA-001 to SVA-012 | Rare combinations can be missed |
| G2 | No code and no functional coverage | Code that no test reaches is not known |
| G3 | No block simulation of `m_i2c_pad`, `m_i2c_tgt_wake` and the address resolution engine alone | Only situations that the top can make are tested |
| G4 | No CDC and RDC tool run | Crossings are checked by structure and by the metastability model only |
| G5 | No timing run and no gate-level simulation; the cells of `000_Common` have no delay data | 600 MHz is not proven |
| G6 | Queue depths other than 4 and 16 and other numbers of target addresses were only elaborated | A depth problem can be missed |
| G8 | Only figure MWF-01 and the command to START path were compared with simulation cycle by cycle | The other waveforms of the specification show the order of events; single cycles can differ from the RTL |
| G7 | No engineer has reviewed the waveforms | Required by R-098 before a sign-off |

---

## 13. Risks, open questions and recommendations

| Item | Risk, question or recommendation | Options | Owner |
|---|---|---|---|
| Timing | BUG-007, deferred by the IP owner on 2026-12-26 | Timing run with the Liberty file of the target technology | IP owner |
| Coverage | G2 | Measure line and toggle coverage with Verilator, then agree a target | IP owner |
| Formal | G1 | Prove the pad, queue and parity rules first | IP owner |

---

## 14. Approval

| Issue | Version | Reviewer (name, role) | Date | Disposition | Comments |
|---|---|---|---|---|---|
| as-built | 1.0 | Pending | Pending | Pending | - |

---

## Appendix A - Reproduction

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run
```

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --cfg fast --test 1 3 4 7 9 12 13 18 19 --msync 1 2 3 4
```

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --faults
```

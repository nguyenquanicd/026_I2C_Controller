# I2C Controller 2.0 - Design Verification Specification

| Item | Value |
|---|---|
| Document | `verification/docs/dv_spec.md` |
| IP | I2C Controller 2.0, top module `m_i2c_top`, folder `026_I2C_Controller` |
| Version | 1.4 |
| Issue | as-built |
| Date | 2026-12-31 |
| Status | Draft for engineering review. No part of this document is a sign-off. |
| Author | Claude Opus 5.6 |
| Companion documents | `bug_report/vlsit_i2c_controller_rtl_generation.md`, `bug_report/vlsit_i2c_controller_impl_review.md` |
| Diagram source | `figures/dv_env.drawio`, `figures/dv_tb_structure.drawio` |

**How to read this document.** Every number was read from the logs of the runs of 2026-12-31, unless a row gives another date. The logs are made again with the commands of appendix A; they are not stored in the repository. Paths are relative to the IP root. Sections 2 to 8 describe the method, sections 9 to 11 the results, and section 12 what was not done.

---

## 1. Introduction

### 1.1 Purpose

This document describes how the RTL of version 2.0 was tested: the environment, the tests, the rule for a pass, the results and the gaps.

### 1.2 Scope

In scope:

- The RTL of `rtl/filelist.f` in nine configurations (section 4.4).
- The safety mechanisms of `PARA_ASIL_TARGET` = 1 and 2, with faults put into the RTL during the simulation.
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
| Qualification | The tests themselves | `run_i2c.py --faults` | Verilator 5 | 60 injected faults |

### 2.3 Principles

- **Independent oracles.** The models, the monitor and the checksum were written from the HDS and REF-001. They use no code of the RTL.
- **The tools judge.** The runner applies the rule of section 8.4.
- **Fail before, pass after.** Each of the eight fixed RTL bugs is one of the injected faults.
- **Time budget.** A build takes about one minute, a safety build 5 to 10 minutes. The longest test needs less than 100 s in a build without safety and up to 20 minutes in a safety build.

### 2.4 Method allocation

| Feature group (specification) | Unit level | Block / system level | Reference model | Monitor or assertion checks | Status of the method |
|---|---|---|---|---|---|
| Controller transfers, checksum, errors | - | Tests 1 to 6, 11 | Target model, checksum function | Monitor, 21 to 41 | Measured |
| Target, wake-up, SMBus | - | Tests 7 to 10, 19 | Controller model | Monitor, 21 to 41 | Measured |
| Registers, interrupts, DMA | - | Tests 12, 18 | Register table | 0 to 20, 42, 43 | Measured |
| Safety | - | Tests 13 to 15 | - | 18 to 20 | Measured |
| Safety mechanisms of ASIL B and D | - | Tests 20 to 28, and tests 1 to 19 as traffic without a fault | CRC function of the testbench, written from HDS section 9 | 44 to 48 | Measured |
| Times and lowest clock | - | Tests 16, 17 | Tables of REF-001 | Time measurement of the monitor | Measured |

### 2.5 Goals that drive the environment

| Goal | Value | Source |
|---|---|---|
| DUT interfaces and protocols | APB4 completer, I2C and SMBus in both roles, DMA requests | HDS section 6 |
| Reference model | SystemVerilog models in the testbench | HDS section 15.1 |
| Configurations to cover | Eight | HDS section 8 |
| Tools available | Verilator, yosys, Python | - |

### 2.6 Traceability (R-305)

The table was written from the test headers. The runner prints the result of each test:

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --limit 2400
```

| Requirement | Testcases | Checks | Coverage bins | Latest result |
|---|---|---|---|---|
| REQ-CLK-001 | 18 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-CLK-003 | 17 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-ERR-001 | 11 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-ERR-002 | 11 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-001 | 1, 32 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-002 | 1, 32 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-003 | 16 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-004 | 4 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-005 | 3, 4 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-006 | 5 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-007 | 6 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-008 | 7, 32, 33 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-009 | 8, 33 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-010 | 9 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-011 | 2, 8 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-012 | 10 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-013 | 19 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-FUNC-014 | 19 | assertions 21 to 41, check calls | no covergroup | pass 2026-12-31 |
| REQ-IF-003 | 12 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-IF-004 | 12 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-RESET-001 | 18 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-001 | 15 | assertions 0 to 20, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-002 | 13, 14 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-003 | 13 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-004 | 13 | check calls, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-005 | 20 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-006 | 21 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-007 | 22 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-008 | 23 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-009 | 23 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-010 | 24, 34 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-011 | 25 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-012 | 26, 35 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-013 | 27 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-014 | 28, 36 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-018 | 29 | check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-019 | 30, 31 | check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-016 | 27 | assertions 44 to 48, check calls | no covergroup | pass 2026-12-31 |
| REQ-SAFE-015 | none: equivalence check (TEST-037) | Miter and SAT against the RTL before the safety mechanisms, five configurations | - | pass 2026-12-28 |
| REQ-IF-001 | all | `n_hv` counter, assertions 22 and 23 | no covergroup | pass 2026-12-31 |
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
| `verification/env/i2c_v2/tb_i2c_env.sv` | 274 | Clocks, resets, APB driver, bus model, target model, controller model, monitor and end of test. |
| `verification/env/i2c_v2/tb_i2c_tests.svh` | 420 | One task for each test and the selection by number. |
| `verification/env/i2c_v2/tb_i2c_sfty.svh` | 606 | Tests 20 to 31 and 34 to 36 of the safety mechanisms. |
| `verification/env/i2c_v2/tb_i2c_regs.svh` | 7 | Reset values and write masks, taken from the register workbook. |
| `verification/env/i2c_v2/tb_i2c_flips.svh` | 94 | Flips one bit in each protected register and expects one event. |
| `verification/env/i2c_v2/tb_i2c_sva.svh` | 97 | 49 checks of APB, I2C, their relation and the safety outputs, with hit counters. |
| `verification/env/i2c_v2/tb_dbg.svh` | 8 | Prints states for the analysis of a failure. |
| `verification/env/i2c_v2/run_i2c.py` | 176 | Builds, runs, applies the pass rule and collects the hits. |

### 4.4 Configuration

| Name | Parameters that differ from the default | Purpose |
|---|---|---|
| fast | None | All functions, address resolution by software |
| safe | `PARA_APB_PAR_EN` = 1, `PARA_ARP_HW` = 1 | Safety options |
| min | No target, High-speed, Ultra Fast-mode, wake-up or parity; queues of 4 words | Smallest controller |
| ctrl | No target, no wake-up | Controller only |
| tgt | No controller, no Ultra Fast-mode, no parity | Target only |
| syn | `PARA_APB_PAR_EN` = 1, `VLSIT_SYNTHESIS` | Library cells instead of the simulation models |
| asilb | `PARA_ASIL_TARGET` = 1, `PARA_APB_PAR_EN` = 1 | Safety mechanisms of ASIL B |
| asild | `PARA_ASIL_TARGET` = 2, `PARA_APB_PAR_EN` = 1 | Safety mechanisms of ASIL D |
| asild_arp | `PARA_ASIL_TARGET` = 2, `PARA_APB_PAR_EN` = 1, `PARA_ARP_HW` = 1 | Safety mechanisms of ASIL D with address resolution by hardware; tests 19, 23 and 36 only |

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

### 5.2 tb_i2c_tests.svh: tests 1 to 19, 32 and 33

`verification/env/i2c_v2/tb_i2c_tests.svh`

**Purpose.** One task for each test and the selection by number.

**Parameters and defines.** `+TEST=n` selects the test.

**Internal diagram.** Not needed: a list of tasks.

**Limitations.** Most tests are directed. Only 6 places use random values.

### 5.2a tb_i2c_sfty.svh: tests 20 to 31 and 34 to 36

`verification/env/i2c_v2/tb_i2c_sfty.svh`

**Purpose.** Tests of the safety mechanisms, TEST-028 to TEST-036, TEST-038 to TEST-040, TEST-043 to TEST-045 of the HDS.

**Parameters and defines.** `TB_ASIL` builds the tests, `TB_ASIL_D` also the tests 22 and 25, which exist for ASIL D only.

**Internal diagram.** Not needed: a list of tasks.

**Limitations.** The faults are made with changed flops and forced nets of the RTL, by hierarchical names. Test 23 uses chosen outputs and flops of each block, not all of them, so it gives no diagnostic coverage in percent.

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

**Limitations.** It writes into the DUT by hierarchical names. Only this file, test 14 and `tb_i2c_sfty.svh` do.

### 5.5 tb_i2c_sva.svh: assertions

`verification/env/i2c_v2/tb_i2c_sva.svh`

**Purpose.** 49 checks of APB, I2C, their relation and the safety outputs, with hit counters.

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
- End of test: each wait has a time limit, and the runner stops a run after the time of `--limit`, 400 s by default.
- Error injection: the models, the `i2c_inj` registers, and hierarchical writes in test 14 and in tests 20 to 28 only.

### 6.2 Reuse design (R-287)

| Mechanism | How it is used here |
|---|---|
| Parameters | One source for nine configurations |
| Models | The controller and target models know only the bus lines |

### 6.3 Coverage strategy (R-303)

| Metric | Kind | Target | Measured by | Merged over |
|---|---|---|---|---|
| Assertion reached | functional | 49 of 49 | Hit counters | All configurations |
| Injected faults found | functional | 60 of 60 | `--faults` | One configuration for each fault |
| Line, branch, toggle | code | To be agreed | Not measured | - |

- Merge: the runner adds the hits of all runs.
- Exclusions and waivers: none.
- Fast closure: run one test with `--cfg` and `--test`.

### 6.4 Regression and branches (R-304)

| Tier | Tests | Seeds per test | Time budget | When it runs |
|---|---|---|---|---|
| quick | `--cfg fast` | 1 | 3 minutes | Every change |
| full | All with `--limit 2400`, `--msync`, `--faults` | 1 and 4 | Several hours with the safety builds | Before a release |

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

Each fault is put into a copy of the RTL. Faults 23 to 34 are in the safety mechanisms. The test must report an error. A run that reaches its time limit or crashes does not count.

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
| 23 | queue code is not checked on the software side | 20 | queue code @36181000: queue 2 bit 0 alm_que_crc got 0 want 1 |
| 24 | sequence count of the queues stands still | 20 | queue code @21517000: que_id got 1 want 2 |
| 25 | APB code is not checked | 21 | assertion 46 SVA-015 register block is selected only for a right code @6645000 in bus code |
| 26 | last register of the register copy is not compared | 22 | register copy @37453000: flip reg_i2c_arp_udid_3_udid got 200 want 220 |
| 27 | target engine is not compared | 23 | lockstep @38695000: dut.gen_tgt.u_tgt.reg_sda: alarm bit after 40 cycles |
| 28 | a line that never goes low is not seen | 24 | pad monitor @130253000: pad fault 4 alm_pad got 0 want 1 |
| 29 | a silent wake-up detector is not seen | 25 | two detectors @60221000: fault 1 alm_wake got 0 want 80 |
| 30 | watchdog limit 0 is not 40 ms | 26 | watchdogs @6594555000: watchdog 2, 0 acts as 40 ms: 93090 ns for 40 ms |
| 31 | second alarm output never moves | 27 | assertion 45 SVA-014 alarm outputs are opposite @1705000 in alarms |
| 32 | injection is accepted without the key | 28 | injection @4477000: injection 0 without the key got 0 want 4 |
| 33 | parity injection is lost in an access phase (BUG-011) | 28 | injection @1219277000: inj_apb_par PSLVERR got 0 want 1 |
| 34 | lockstep copies leave the reset two cycles late (BUG-010) | 24 | pad monitor @3875000: clean got 4 want 0 |
| 35 | word of a queue is not compared | 29 | queue word @597000: queue 0 bit 0 wrong in stage 1 got 0 want 2 |
| 36 | lost, extra and misplaced words are not seen | 29 | queue word @162421000: lost word of queue 0 got 0 want 2 |
| 37 | overflow of a queue gives an alarm | 29 | queue word @175117000: full queue 0 got 2 want 0 |
| 38 | action bits are not compared | 30 | action registers @9997000: bit 0 wrong in a write of 0 got 0 want 2 |
| 39 | clear of hardware is missing in the expected action bits | 30 | action registers @981000: right write of bit 0 got 2 want 0 |
| 40 | missing write event is not seen | 30 | action registers @131741000: no write event for address 10 got 0 want 2 |
| 41 | write of a read-only register gives an alarm | 30 | action registers @84221000: write of address 0 got 2 want 0 |
| 42 | arm bit is expected at a wrong address | 30 | action registers @9621000: right write of bit 12 got 2 want 0 |
| 43 | raw interrupt bits are not compared | 31 | raw interrupts @3173000: bit 0 rises got 0 want 2 |
| 44 | clear of software comes before a set in the expected interrupt bits | 31 | raw interrupts @335301000: event 0 cycles after the start of the clear got 2 want 0 |
| 45 | target interrupt bits are cleared by a wrong register | 31 | raw interrupts @1981000: set of hardware got 2 want 0 |
| 46 | a cleared command is still loaded | 32 | clear of a queue @355301000: case 0, clear at 0: only a valid word is taken got 1 want 0 |
| 47 | a cleared transmit word of the controller is still sent | 32 | clear of a queue @766991000: case 1, clear at 0: only a valid word is taken got 1 want 0 |
| 48 | a cleared byte of the target is still sent | 32 | clear of a queue @1132511000: case 2, clear at 0: only a valid word is taken got 1 want 0 |
| 49 | a refused 10-bit address is still owned | 33 | 10-bit decision @38045000: no decision after a refused address got 1 want 0 |
| 50 | a refused read header drops the 10-bit address | 33 | 10-bit decision @151920000: read again ack got 0 want 1 |
| 51 | the detector keeps SCL low in the safe state | 34 | safe state and detector @4133000: hold 0: no output enable in the safe state got 1 want 0 |
| 52 | the longest watchdog time is 41 ms | 35 | watchdog phase @11536905000: limit 40, phase 0: 4099990 ns for at most 40 ms |
| 53 | parity injection reaches the wrong queue | 36 | injection matrix @87117000: inj_que 1: compare that sees the error got 2 want 1 |
| 54 | parity of the response queue is not compared | 36 | injection matrix @99357000: inj_que 2: compare that sees the error got 0 want 2 |
| 55 | state check of the bit engine is missing | 36 | injection matrix @539677000: inj_fsm 1: compare that sees the error got 0 want 2 |
| 56 | state injection of the handover does not reach its check | 36 | injection matrix @549197000: inj_fsm 3: compare that sees the error got 0 want 8 |
| 57 | compare of the pad copies is missing | 36 | injection matrix @577757000: inj_dcls_host 1: compare that sees the error got 0 want 10 |
| 58 | register copy injection reaches two registers | 36 | injection matrix @582517000: inj_csr_shadow 0: compare that sees the error got 10001 want 1 |
| 59 | line check of SDA is not reported | 36 | injection matrix @755557000: inj_pad 3: alarm bit got 0 want 8 |
| 60 | parity of the strobes is not checked | 36 | injection matrix @807485000: write refused got 0 want 1 |

### 8.3 Allowance rule

No allowance mechanism. The assertion for SCL allows the recovery pulses only in the time-out test.

### 8.4 Pass rule

A run passes when its log has a line `PASSED test N` with more than 0 checks and no line that starts with `FAIL`. The regression passes when all runs pass and every assertion was reached. The rule is in `verification/env/i2c_v2/run_i2c.py:135`.

### 8.5 Evidence and reproducibility

The runner writes one log for each run to the folder of `--out`. The logs of 2026-12-31 are not in the repository.

### 8.6 Fail-before / pass-after for bug fixes

Faults 7, 8, 18, 20, 21, 22, 33 and 34 are the eight bugs of the RTL generation step. Faults 46 to 52 are BUG-012 to BUG-015 of the implementation review: 46 to 48 are BUG-012, 49 is BUG-015, 51 is BUG-013 and 52 is BUG-014. Fault 50 is a wrong form of the correction of BUG-015. Faults 53 to 60 are in the compares and selections of BUG-018, one or two in each changed module. The replacement text of faults 13 and 33 was adapted to the lines that this correction changed; their meaning is the same. Test 36 was also run on the RTL before the correction of BUG-018, where it failed with 79 errors. Tests 32 to 35 were also run on the RTL before the corrections, where each of them failed.

### 8.7 Residual risk of the method

- The tests and the RTL have one author, so a wrong reading of the specification can be in both.
- No line, toggle or functional coverage was measured.

### 8.8 Assertions and checkers (R-301)

| Checker (file) | Protocol or interface | Bind target | Parameters | Assertion IDs | Requirements | Reset and disable | Hit count method |
|---|---|---|---|---|---|---|---|
| `tb_i2c_sva.svh` | APB | Ports of the DUT, included in the top | - | 0 to 20 | REQ-IF-003, REQ-SAFE-001 | Off in reset | Counter for each assertion |
| `tb_i2c_sva.svh` | I2C, DMA, interrupts | Ports of the DUT | - | 21 to 41 | REQ-FUNC-001 to REQ-FUNC-013, REQ-IF-001 | Off in reset, except 37 | Counter for each assertion |
| `tb_i2c_sva.svh` | Safety outputs | Ports and some nets of the DUT | - | 44 to 48 | REQ-SAFE-010 to REQ-SAFE-014, SVA-013 to SVA-017 | Off in reset; built with a safety configuration | Counter for each assertion |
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
| 1 xfer (fast, min, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-001, REQ-FUNC-002 | Commands of all kinds, block read, long transfers, back-to-back commands, command to START time | 45375 checks at most | REQ-FUNC-001, REQ-FUNC-002 | bus model, models, monitor, assertions | none | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 2 pec (fast, min, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-011 | SMBus checksum as controller, read, write, block, refused checksum | 4158 checks at most | REQ-FUNC-011 | bus model, models, monitor, assertions | wrong checksum | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 3 nack (fast, min, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-005 | Refused address, repeats, bus scan, halt and resume, abort, illegal commands, full and empty queue | 6105 checks at most | REQ-FUNC-005 | bus model, models, monitor, assertions | refusals | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 4 arb (fast, safe, min, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-004, REQ-FUNC-005 | Second controller wins in the address and in the data, command during a foreign frame | 601 checks at most | REQ-FUNC-004, REQ-FUNC-005 | bus model, models, monitor, assertions | second controller | not kept; `--vcd` makes one | 2026-12-31: pass in 7 configurations |
| 5 hs (fast, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-006 | High-speed as controller and as target | 218 checks at most | REQ-FUNC-006 | bus model, models, monitor, assertions | none | not kept; `--vcd` makes one | 2026-12-31: pass in 5 configurations |
| 6 ufm (fast, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-007 | Ultra Fast-mode writes and illegal commands | 242 checks at most | REQ-FUNC-007 | bus model, models, monitor, assertions | none | not kept; `--vcd` makes one | 2026-12-31: pass in 5 configurations |
| 7 target (fast, safe, tgt, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-008 | All address entries, masks, 10-bit, general call, reads, repeated START | 349 checks at most | REQ-FUNC-008 | bus model, models, monitor, assertions | addresses that are not own | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 8 tgt ack+pec (fast, safe, tgt, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-009, REQ-FUNC-011 | Acknowledge by software at once, late, and option cleared during the wait; checksum as target | 817 checks at most | REQ-FUNC-009, REQ-FUNC-011 | bus model, models, monitor, assertions | late software, wrong checksum | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 9 wake (fast, safe, tgt, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-010 | Wake-up with stopped clocks, foreign addresses, arming at a START | 412 checks at most | REQ-FUNC-010 | bus model, models, monitor, assertions | stopped clocks | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 10 alert (fast, safe, tgt, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-012 | Alert response with a winner, host notify | 58 checks at most | REQ-FUNC-012 | bus model, models, monitor, assertions | second target | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 11 timeout (fast, min, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-ERR-001, REQ-ERR-002 | Low time-out, extend time-out, recovery with 0 to 10 pulses, long low | 2963 checks at most | REQ-ERR-001, REQ-ERR-002 | bus model, models, monitor, assertions | stuck lines | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 12 irq+dma (fast, safe, syn, asilb, asild) | TEST rows of section 15.2 for REQ-IF-003, REQ-IF-004 | Every cause by injection, enables, thresholds, DMA with random delay | 1139 checks at most | REQ-IF-003, REQ-IF-004 | bus model, models, monitor, assertions | register injection | not kept; `--vcd` makes one | 2026-12-31: pass in 5 configurations |
| 13 self-test (fast, safe, syn, asilb, asild) | TEST rows of section 15.2 for REQ-SAFE-002, REQ-SAFE-003, REQ-SAFE-004 | Loopback with every fault injection of section 11.2.16 | 1418 checks at most | REQ-SAFE-002, REQ-SAFE-003, REQ-SAFE-004 | bus model, models, monitor, assertions | `i2c_inj` register | not kept; `--vcd` makes one | 2026-12-31: pass in 5 configurations |
| 14 bit flips (fast, safe, syn, asilb, asild) | TEST rows of section 15.2 for REQ-SAFE-002 | One wrong bit in each protected register and in queue words | 377 checks at most | REQ-SAFE-002 | bus model, models, monitor, assertions | DUT write | not kept; `--vcd` makes one | 2026-12-31: pass in 5 configurations |
| 15 apb parity (safe, syn, asilb, asild) | TEST rows of section 15.2 for REQ-SAFE-001 | One wrong bit in each APB check group | 138 checks at most | REQ-SAFE-001 | bus model, models, monitor, assertions | wrong check bits | not kept; `--vcd` makes one | 2026-12-31: pass in 4 configurations |
| 16 timing (fast, min, ctrl, syn, asilb, asild) | TEST rows of section 15.2 for REQ-FUNC-003 | Bus times at 600 MHz with the values of section 11.2.1 | 40948 checks at most | REQ-FUNC-003 | bus model, models, monitor, assertions | rise time | not kept; `--vcd` makes one | 2026-12-31: pass in 6 configurations |
| 17 lowest clock (fast, asilb, asild) | TEST rows of section 15.2 for REQ-CLK-003 | Lowest core clocks of section 7.1 for every mode and role | 1653 checks at most | REQ-CLK-003 | bus model, models, monitor, assertions | rise and fall time, clock phase | not kept; `--vcd` makes one | 2026-12-31: pass in 3 configurations |
| 18 reset+ratio (fast, safe, min, ctrl, tgt, syn, asilb, asild) | TEST rows of section 15.2 for REQ-RESET-001, REQ-CLK-001 | Reset in traffic with stopped clocks, clock ratios 1:12 to 12:1, response at a random phase | 19395 checks at most | REQ-RESET-001, REQ-CLK-001 | bus model, models, monitor, assertions | stopped clocks | not kept; `--vcd` makes one | 2026-12-31: pass in 8 configurations |
| 19 arp (fast, safe, tgt, syn, asilb, asild, asild_arp) | TEST rows of section 15.2 for REQ-FUNC-013, REQ-FUNC-014 | SMBus address resolution by software (fast) and by hardware (safe) | 11081 checks at most | REQ-FUNC-013, REQ-FUNC-014 | bus model, models, monitor, assertions | wrong checksum, wrong identifier | not kept; `--vcd` makes one | 2026-12-31: pass in 7 configurations |
| 20 queue code (asilb, asild) | TEST-028 | Each bit of a word, its code and its count wrong in all six queues | 24380 checks at most | REQ-SAFE-005 | bus model, models, assertions | changed flops | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 21 bus code (asilb, asild) | TEST-029 | Random accesses at six clock ratios, each request bit wrong, wrong read and write decode | 4226 checks at most | REQ-SAFE-006, REQ-CLK-001 | bus model, models, assertions | wrong code, forced nets | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 22 register copy (asild) | TEST-030 | Each bit of the registers and of the copy, loads next to writes | 2257 checks at most | REQ-SAFE-007 | bus model, models, assertions | changed flops | not kept; `--vcd` makes one | 2026-12-31: pass in 1 configurations |
| 23 lockstep (asilb, asild, asild_arp) | TEST-031 | Flips and stuck nets in both copies of each block | 2221 checks at most | REQ-SAFE-008, REQ-SAFE-009 | bus model, models, assertions | changed flops, forced nets | not kept; `--vcd` makes one | 2026-12-31: pass in 3 configurations |
| 24 pad monitor (asilb, asild) | TEST-032 | Stuck enables and lines that do not follow | 415 checks at most | REQ-SAFE-010 | bus model, models, assertions | forced nets, broken line | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 25 two detectors (asild) | TEST-033 | A fault in one wake-up detector with stopped clocks | 150 checks at most | REQ-SAFE-011 | bus model, models, assertions | forced nets | not kept; `--vcd` makes one | 2026-12-31: pass in 1 configurations |
| 26 watchdogs (asilb, asild) | TEST-034 | Stopped command, held SCL and empty queue with limits 1, 3, 40, 0 and 63 | 359 checks at most | REQ-SAFE-012 | bus model, models, assertions | stopped bus | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 27 alarms (asilb, asild) | TEST-035 | Each alarm and each pair, set next to a clear, stuck alarm outputs, reset outputs | 1039 checks at most | REQ-SAFE-013, REQ-SAFE-016 | bus model, models, assertions | forced nets | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 28 injection (asilb, asild) | TEST-036 | Start-up test of HDS section 11.2.17, without the key and in a frame | 10004 checks at most | REQ-SAFE-014, REQ-SAFE-004 | bus model, models, assertions | `i2c_sfty_inj`, `i2c_inj` | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 29 queue word (asilb, asild) | TEST-038 | Each bit of the captured data and of the three registers wrong; lost, added and misplaced words; full and clearing queues; random writes at six clock ratios; `inj_word` | 2683 checks at most | REQ-SAFE-018 | bus model, models | changed flops, forced nets, `i2c_sfty_inj` | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 30 action registers (asilb, asild) | TEST-039 | Each of the 14 action bits: wrong data, change without a write, stuck at 0 and 1; lost write event for every register; clears in the cycle of a write; random writes at six clock ratios; `inj_word` | 1890 checks at most | REQ-SAFE-019 | bus model, models | changed flops, forced nets, `i2c_sfty_inj` | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 31 raw interrupts (asilb, asild) | TEST-040 | Each of the 34 raw interrupt bits: set by hardware and clear by software, change in both directions, stuck at 0 and 1, wrong write data; an event at each cycle distance to a clear; random events and clears | 3311 checks at most | REQ-SAFE-019 | bus model, models | changed flops, forced nets | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 32 clear of a queue (fast, asilb, asild) | TEST-041 | Clear of the command, transmit and target transmit queue at each cycle around the use of a word | 636 checks at most | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-008 | bus model, models, assertions | queue clear | not kept; `--vcd` makes one | 2026-12-31: pass in 3 configurations |
| 33 10-bit decision (fast, tgt, asilb, asild) | TEST-042 | 10-bit address refused by software, then a repeated START or STOP and the read header; refused read header, then repeated | 1253 checks at most | REQ-FUNC-008, REQ-FUNC-009 | bus model, models, assertions | refusals | not kept; `--vcd` makes one | 2026-12-31: pass in 4 configurations |
| 34 safe state and detector (asilb, asild) | TEST-043 | Safe state while a wake-up detector holds SCL: stuck hold of each detector and hold of a real wake-up | 124 checks at most | REQ-SAFE-010 | bus model, models, assertions | forced nets | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 35 watchdog phase (asilb, asild) | TEST-044 | Hold of SCL that starts at different times inside a millisecond, limits 1, 39, 40, 63 and 0 | 460 checks at most | REQ-SAFE-012 | bus model, models, assertions | stopped bus | not kept; `--vcd` makes one | 2026-12-31: pass in 2 configurations |
| 36 injection matrix (asilb, asild, asild_arp) | TEST-045 | Each injection with each value of `chk_sel` or `que_sel`; values without a compare; without the key and in a frame | 5257 checks at most | REQ-SAFE-014 | bus model, models, assertions | `i2c_sfty_inj`, `i2c_inj` | not kept; `--vcd` makes one | 2026-12-31: pass in 3 configurations |

---

## 10. Results

### 10.1 Summary

| Campaign | Date | Tests or rows | Pass | Fail | Not evidenced |
|---|---|---|---|---|---|
| Nine configurations | 2026-12-31 | 145 | 145 | 0 | 0 |
| Metastability model, 4 seeds: fast tests 1, 3, 4, 7, 9, 12, 13, 18, 19, 32, 33; asild tests 13, 18, 21, 23, 25, 28, 29, 30, 31, 34, 35, 36 | 2026-12-31 | 92 | 92 | 0 | 0 |
| Injected faults | 2026-12-31 | 60 | 60 found | 0 | 0 |
| Equivalence of `PARA_ASIL_TARGET` = 0 with the RTL before the safety mechanisms (TEST-037) | 2026-12-28 | 5 | 5 | 0 | 0 |
| Equivalence of `PARA_ASIL_TARGET` = 0 with the RTL before the corrections of BUG-012 to BUG-015 | 2026-12-29 | 5 | 5 | 0 | 0 |
| Equivalence of `PARA_ASIL_TARGET` = 0 with the RTL before the correction of BUG-018 | 2026-12-31 | 5 | 5 | 0 | 0 |

Source: `test_N.log` of each configuration, made by the runner. The equivalence check cuts both designs at the flops, the register block and the library cells, and proves the logic between them with a miter and SAT. Configurations: full, safe, controller only, target only and smallest build. The second equivalence row passes when every compare point outside `m_i2c_ctrl_cmd` and `m_i2c_tgt` is equal. Inside these two modules some registers differ, because the corrections of BUG-012 and BUG-015 change them on purpose; there the evidence is simulation, not equivalence. In the third row every compare point of all modules is equal; the only difference is the new register field `chk_sel` itself. The first equivalence row was not run again after the corrections.

### 10.2 Failing tests

None in the last run.

Test 23 failed once before, in asild with metastability seed 1: "fault 0 in a transfer got 0 want 1". The test changed a bit of the shift register after a fixed time. With this seed the bit was already sent, so no output of the block changed and the lockstep had nothing to compare. The test now changes the bit before it is sent. Test 23 was run again in asilb, in asild and with the four seeds.

Test 13 failed once on 2026-12-28 in assertion 48 (SVA-017): the assertion kept 18 bits of the injection vector, which had grown to 19 bits with SM-18. The width in the assertion is corrected; the RTL was right.

Tests 28, 29 and 30 failed on 2026-12-28 in the first run of SM-19: `alm_bus_edc` was set after each reset. The RTL was wrong: the expected value of the action bits started at 0, but `ack_val` of `i2c_t_ack` is 1 after the reset. The expected value now has the reset values of the registers. This was found before the change was released, so it has no entry in the bug report.

Test 31 failed on 2026-12-28 in its first run, in asilb and in asild with the same 12 errors. The test was wrong: `tx_req` and `t_tx_req` are set again by hardware while the level of their queue is below the threshold (reset value 8), so a clear by software does not last. A first correction, one word in each queue, was not enough. The test now sets the thresholds to 0; the RTL was not changed.

Test 34 failed on 2026-12-29 in its first run in asild, on the corrected RTL. The test was wrong: it expected no alarm before the injection, but with two detectors a stuck hold is found by the pad monitor, which enters the safe state by itself. Test 32 first changed the reset on the active clock edge, which is a race with assertion 37. Both tests are corrected; the RTL was right.

---

## 11. Coverage and assertion status

| Kind | Status | Evidence |
|---|---|---|
| Code coverage | Not measured | No output exists |
| Functional coverage | Not implemented | COV-001 to COV-005 of the HDS are open |
| Assertions | 49 active, 49 reached | Table below |
| Requirement coverage | Section 2.6 | - |

| ID | Assertion | Hits in the 145 runs |
|---|---|---|
| 0 | APB PSEL and PENABLE are known | 35898208 |
| 1 | APB PENABLE only with PSEL | 11534093 |
| 2 | APB SETUP lasts one cycle | 870444 |
| 3 | APB PADDR is stable in the transfer | 11534093 |
| 4 | APB PWRITE is stable in the transfer | 11534093 |
| 5 | APB PWDATA is stable in a write | 677387 |
| 6 | APB PSTRB is stable in the transfer | 11534093 |
| 7 | APB PPROT is stable in the transfer | 11534093 |
| 8 | APB ACCESS stays until PREADY | 10663649 |
| 9 | APB PENABLE falls after the transfer | 869609 |
| 10 | APB PREADY is known in ACCESS | 11534093 |
| 11 | APB PSLVERR is known at the end | 870444 |
| 12 | APB PRDATA is known at the end of a read | 833441 |
| 13 | APB PSTRB is 0 in a read | 11690147 |
| 14 | APB address is known with PSEL | 12404537 |
| 15 | APB write data are known | 714390 |
| 16 | APB PSLVERR is set for an address that is not aligned | 8 |
| 17 | APB transfer ends (wait limit) | 11534093 |
| 18 | APB PREADYCHK is odd parity | 27273527 |
| 19 | APB PSLVERRCHK is odd parity | 506968 |
| 20 | APB PRDATACHK is odd parity | 475436 |
| 21 | I2C outputs are known | 28788460 |
| 22 | I2C SDA is open-drain | 6323949 |
| 23 | I2C SCL is open-drain outside the current source | 13188234 |
| 24 | I2C current source only with High-speed | 8490 |
| 25 | I2C own SDA changes at SCL high only as START or STOP of the controller | 3860 |
| 26 | I2C START of this controller on a free bus or repeated | 2058 |
| 27 | I2C controller pulls SCL low only in a frame or for the recovery | 20536 |
| 28 | I2C alert output only with the target role | 24200 |
| 29 | I2C interrupt outputs are known | 28788460 |
| 30 | I2C DMA requests are known | 28788460 |
| 31 | I2C no controller interrupt without the role | 388374 |
| 32 | I2C no target interrupt without the role | 4392700 |
| 33 | I2C command queue level is not above its depth | 28788460 |
| 34 | I2C data queue level is not above its depth | 28788460 |
| 35 | I2C clock may stop only when the controller is idle | 18530 |
| 36 | I2C wake request only with the option | 954 |
| 37 | I2C lines are released in reset | 34243 |
| 38 | I2C START only after whole bytes | 44 |
| 39 | I2C STOP only after whole bytes | 143 |
| 40 | I2C SDA is known at the rising edge of SCL | 108030 |
| 41 | I2C own SDA is stable at the rising edge of SCL | 108030 |
| 42 | APB-I2C no response without a command | 2449 |
| 43 | APB-I2C START only for a command | 351 |
| 44 | SVA-013 no enable in the safe state | 460454 |
| 45 | SVA-014 alarm outputs are opposite | 17707328 |
| 46 | SVA-015 register block is selected only for a right code | 1065338 |
| 47 | SVA-016 alarm bits are cleared only by software | 3232 |
| 48 | SVA-017 no injection without the key or in a frame | 431 |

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
| G9 | The faults of tests 20 to 36 are chosen by hand. No fault campaign over all gates was run | The diagnostic coverage of the safety analysis stays an estimate |
| G10 | The equivalence check does not cover the register block, whose new registers are the wanted change | Its old registers are checked by test 12 and test 18 only |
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
| as-built | 1.1 | Pending | Pending | Pending | - |

---

## Appendix A - Reproduction

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --limit 2400
```

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --cfg fast --test 1 3 4 7 9 12 13 18 19 32 33 --msync 1 2 3 4
```

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --cfg asild --test 13 18 21 23 25 28 29 30 31 34 35 36 --msync 1 2 3 4 --limit 2400
```

```powershell
python verification/env/i2c_v2/run_i2c.py --out ../i2c_run --faults --limit 2400
```

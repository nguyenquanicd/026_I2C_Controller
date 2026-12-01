# System-level verification of `m_legacy_i2c_wrap` (modified RTL)

Date: 2026-11-19. Scope: the wrapper `m_legacy_i2c_wrap` with `apb_i2c`, the DMA handshake adapter `m_legacy_i2c_dma_cdc` (two `m_legacy_i2c_dma_cdc_channel`) and `m_legacy_i2c_misc`, simulated together, on the **modified RTL only**.

## 1. What was simulated

| Item | Value |
|---|---|
| RTL | the real files `logical\*.sv` (10 files, `emacs\` not used), compiled directly, no simulation-only copies; `work\lint_modified\` is byte-identical to them |
| Top | `tb_sys` in `verification\sys\tb_sys.sv`, DUT `m_legacy_i2c_wrap` (parameter `PARA_APB_ADDR_WIDTH` = 16) |
| Simulator | Verilator 5.053 (`--binary --timing`, flags of `verification\run_verilator.sh`); Icarus cannot compile the unchanged `i2c_ufm_ctrl.sv`, so it is not used here |
| Clocks | `i_i2c_clk` 100 MHz; `i_i2c_dma_aclk` unrelated, half period 3.65 ns (default, 137 MHz), 16.5 ns (slow, 15 MHz, `CLK_SLOW`) and 1.3 ns (fast, 385 MHz, `CLK_FAST`); separate resets `i_i2c_rst_n` and `i_i2c_dma_areset_n` |
| Bus | wired-AND pad model driven by the pad outputs and enables of the wrapper, a behavioral I2C slave (address 0x2A, NACK injection, read data A0, A1, ...) and a testbench master/slave-side driver (SDA/SCL pulls, clock stretching, glitches) |
| DMA | two engine models in the DMA clock domain: on a request they move one byte over the APB TX or RX address, pulse CLR for 1 to 3 DMA clocks and wait for the request to fall; optional random gaps; the APB bus is shared with the main sequence through a fair lock |
| Expected values | from the register description in `review/rtl_ip_report.md`, the I2C protocol and the handshake described in the header of `m_legacy_i2c_dma_cdc.sv`, never from the RTL output; the two checks that only describe the existing behavior are marked "characterization" in the testbench |

**State of the logs.** The last full run (`python verification/sys/run_robust.py`, 2026-11-19, 22:43 to 23:21, every stage in one pass, no configuration given up, no build failure) gave: gate-level 16 configurations / 304 checks, system suite 49 / 766, metastability model 17 / 294, 28 mutation runs of 22 mutants, core 28 tests on Verilator (baseline and modified), formal and feature checks, **0 failures**. Its log and summary files were deleted afterwards at the request of the owner; the testbenches, the run scripts, the test lists, the formal and metastability sources and this report were kept, and `run_robust.py` regenerates every log (it runs each configuration separately and retries a build that fails for lack of disk space; each build needs about 250 MB of temporary space).

Run: `sh verification/sys/run_sys.sh verification/sys/list.txt coverage` (49 configurations, about 30 minutes), mutation runs `sh verification/sys/mut/run_mut.sh` (23 builds), feature matrix `python verification/sys/feature_matrix.py` (writes `feature_matrix.md`, `sh verification/sys/run_all.sh` runs the two long steps in one go). Results: `verification\sys\logs\summary.txt`, one run log per configuration `logs\<name>.run.log`, mutation results `mut\logs\summary.txt`.

## 2. Result

**49 configurations, 766 checks, 0 failures** (every run log ends with `TB_DONE ... passes=N`; the summary shows `fail=0` for all). One configuration, `tb_sys_dma_spurious_clr`, failed to link once in the long run (a transient Verilator build error, no simulation took place) and was rebuilt and run again; the same happened to `tb_sys_reset_pads` in an earlier run.

Always-on monitors, evaluated at the end of every test: PREADY always 1; PSLVERR always 0; `o_i2c_pad_scl_oe` and `o_i2c_pad_sda_oe` equal the inverted active-low core enables (checks `m_legacy_i2c_misc`); open-drain pads drive only low (disabled in the UFm test); no DMA request in a test that never enabled DMA; no X on the interrupt, the DMA requests and the pad enables.

| Test | Configurations | Checks | What it covers |
|---|---|---|---|
| `tb_sys_reset_pads` | 1 | 15 | reset values, pads released, 16-bit APB address and 32-bit data path through the wrapper, reset by `i_i2c_rst_n` |
| `tb_sys_reg_rw` | 1 | 28 | write/read-back of every register, field widths and clamps (slave address 10 bits, slave control 5 bits, FIFO watermark clamp, burst 8 bits), free-running clock counter, unmapped offsets read 0, address aliasing (characterization) |
| `tb_sys_legacy_write`, `tb_sys_legacy_read` | 2 | 12, 10 | single-byte master write and read through the pads, one interrupt per byte, enables toggling |
| `tb_sys_repeated_start` | 1 | 11 | write, repeated START, read with NACK and STOP |
| `tb_sys_burst_write`, `_read`, `_nack` | 3 | 10, 14, 11 | burst write, burst read (ACK rule, one interrupt), NACK abort with flush and STOP |
| `tb_sys_addr_nack` | 1 | 10 | address NACK and data NACK flags, clear by acknowledge |
| `tb_sys_int_mask` | 1 | 13 | `o_i2c_int` masked by IEN, rise on IEN, clear by IACK, interrupt of the STOP command |
| `tb_sys_slave_rx_tx` | 1 | 13 | slave receive and transmit, address match, status flags |
| `tb_sys_slave_stretch` | 1 | 14 | slave clock stretching during the address acknowledge and between two bytes, with a stretch-aware master, status and pad checks |
| `tb_sys_general_call` | 1 | 11 | general call refused when disabled, acknowledged and flagged when enabled |
| `tb_sys_slave_10bit` | 1 | 15 | 10-bit write (header F4, B3), wrong low byte refused, 10-bit read after a repeated START (F5) |
| `tb_sys_scl_stretch_master` | 1 | 10 | external slave holds SCL for 20 us during a master write; byte intact, acknowledged |
| `tb_sys_timing` | 1 | 14 | programmable timing mode: SCL low = tlow + 1 cycles, high = thigh + 1 cycles plus input latency; differences follow the registers; tsp lengthens only the high period |
| `tb_sys_timing2` | 1 | 12 | the other timing parameters of the I2C standard (UM10204 section 6.1) that the IP programs: START hold (`i2c_thd_sta`), repeated START setup (`i2c_tsu_sta`), data hold (`i2c_thd_dat`), STOP setup (`i2c_tsu_sto`) and bus free time (`i2c_tbuf`); each register is raised and the measured bus time grows by the same number of cycles (START hold 10 to 30, repeated START setup 14 to 34, STOP setup 14 to 34, data hold 5 to 15, bus free 66 to 126) |
| `tb_sys_spike_filter` | 1 | 14 | programmable and legacy input filters: short SDA and SCL glitches ignored, long pulses are START and STOP |
| `tb_sys_ufm` | 1 | 11 | UFm push-pull byte A5 on the wrapper pads, enable stays active |
| `tb_sys_fifo_flags` | 1 | 11 | TX full, overflow, flush, watermark flag, RX flush |
| `tb_sys_reset_mid_burst` | 1 | 12 | I2C reset in the middle of a burst: pads released, bus idle, new burst works |
| `tb_sys_dual_arb_loss` | 1 | 12 | arbitration loss during a burst in dual-role mode, pads released, slave works again |
| `tb_sys_dual_arb_loss_rs` | 1 | 21 | arbitration after a repeated START (address byte), no false loss while the DUT sends ACK and another master also drives low, loss on the NACK bit of the last read byte |
| `tb_sys_dual_arb_loss_addr` | 1 | 23 | arbitration loss in the address byte through the wrapper pads: another master holds SDA low (loss on bit 6) or sends 0x50 against 0x54 (loss on bit 2); flag, interrupt, pads released, clocking stops, own slave answers, next START clears the flag |
| `tb_sys_dma_tx` | 3 (default, slow, fast) | 15 each | TX FIFO filled by DMA up to watermark + 1 (5 bytes), 12-byte burst refilled by DMA during the burst, one core CLR pulse per beat |
| `tb_sys_dma_both` | 3 | 14 each | DMA TX write burst, DMA-fed read address, DMA RX read burst (EEPROM-like sequence) |
| `tb_sys_dma_rx_stall` | 1 | 13 | RX FIFO full, request held, master pauses, DMA drains later, no byte lost |
| `tb_sys_dma_rx_slave` | 1 | 12 | slave-received bytes drained by DMA RX |
| `tb_sys_dma_tx_slave` | 1 | 11 | slave transmitter fed by DMA TX during an external read |
| `tb_sys_dual_dma_mix` | 1 | 12 | dual-role master burst fed by DMA TX, then slave reception drained by DMA RX |
| `tb_sys_dma_disable` | 1 | 15 | request follows the DMA bit, the core enable, the FIFO flush, RX watermark 0 with empty FIFO |
| `tb_sys_dma_spurious_clr` | 1 | 16 | CLR without request ignored, a 30-clock CLR gives exactly one core CLR, separate pulses one each, CLR with DMA off ignored |
| `tb_sys_dma_reset_i2c` | 1 | 18 | I2C reset with a request pending and six reset instants inside the handshake, then a full DMA transfer |
| `tb_sys_dma_reset_dma` | 1 | 17 | DMA reset with a request pending and six reset instants inside the handshake, then a full DMA transfer |
| `tb_sys_dma_random` | 1 | 11 | random DMA gaps and 2-clock CLR: 16-byte write burst and 12-byte read burst in order |
| `tb_sys_combo_life` | 1 | 48 | **combined day-in-the-life sequence (25 features)**: programmable timing + spike filter + interrupt service routine (IACK-only writes during the burst) + DMA-fed 10-byte burst with a 5 us slave stretch and a DMA stop that forces a burst stall; slave reception by DMA RX and general call; slave transmit from the DMA-fed FIFO with stretching; 10-bit write and read; arbitration loss in a DMA-fed burst with software recovery; NACK abort of a DMA-fed burst with flush and recovery; repeated START followed by a DMA RX read burst |
| `tb_sys_combo_irq` | 1 | 37 | **every interrupt source (9 features)**: TX watermark, rejected command, TX overflow flag, command completion, RX watermark, RX overflow, IEN mask, slave receive with stretching until the byte is read (RX FIFO off), slave transmit events; each with its status bits and the acknowledge |
| `tb_sys_combo_ufm_switch` | 1 | 15 | UFm push-pull transfer with programmable timing, switch to open-drain I2C with a DMA-fed burst, back to UFm; UFm transaction of two bytes without a STOP in between and a separate STOP |
| `tb_sys_combo_reset` | 1 | 12 | I2C reset in the middle of a DMA-fed burst in programmable timing mode with slave, FIFOs and DMA configured; all registers back to reset values; fresh DMA-fed burst without stale bytes |
| `tb_sys_combo_random` | 4 (default, slow, fast, seed 7) | 23 each | randomized scoreboard: 15 operations (master DMA write burst, master DMA read burst, legacy two-byte write, external write to the slave drained by DMA RX, external read of the slave fed by DMA TX; the first five cover each kind once) at three DMA clock ratios and a second seed |

## 3. Coverage (Verilator, all 49 configurations merged)

- **Line coverage 98.3 % (530 of 539 points)**, `tb_sys.sv` included. Toggle coverage 71.8 % (2958 of 4120 bits): the wide registers, the 16-bit timing counters and the 32-bit read data do not toggle on every bit with the values used.
- The lines not executed (`logs\annot_line\*.sv`, marked `%000000`) are all `default:` recovery branches of FSMs that cannot be reached from the inputs, which is **proved** in 4b by induction: `apb_i2c.sv` 502 and 519, `i2c_master_bit_ctrl.sv` 323 and 598 to 604, `i2c_master_byte_ctrl.sv` 338 to 341, `i2c_slave_ctrl.sv` 481 to 487, `i2c_ufm_ctrl.sv` 158, `m_legacy_i2c_dma_cdc.sv` 142. Every other line of the six RTL files that the system testbench reaches, the slave receive stretch, the 10-bit paths and the UFm state `UF_FINISH` included, is executed.

## 4. Mutation check (does the suite detect real faults?)

Each mutant is a copy of `logical\` with one change, built with the test named, `work\sys_mut\<mutant>\`.

| Mutant | Change | Result |
|---|---|---|
| M1 | `o_i2c_pad_scl_oe` not inverted in `m_legacy_i2c_misc` | killed (3 FAIL) |
| M2 | CDC acknowledges the clear before the core request fell | **killed only with the fast DMA clock** (3 FAIL); survives at the default and the slow clock, where the two synchronizers settle in the right order anyway |
| M3 | CLR detected by level, not by edge | killed (4 FAIL) |
| M4 | DMA reset no longer resets the handshake | killed (1 FAIL) |
| M5 | TX and RX CLR inputs swapped in the wrapper | killed (21 FAIL) |
| M6 | TX request output wired to the RX pin | killed (6 FAIL) |
| M7 | TX request uses `<` instead of `<=` for the watermark | killed (2 FAIL) |
| M8 | RX request ignores the empty flag | killed (1 FAIL, watermark 0 case added for it) |
| M9 | SDA enable wired to the SCL enable | killed (4 FAIL) |
| M10 | PREADY low in the setup phase | killed (1 FAIL) |
| M11 | DMA FSM not held in idle during the reset release | **survives, proved equivalent** (4b): the synchronizers that feed the FSM are held at 0 by the same release signal, so the FSM cannot leave idle before the release |
| M12 | timing mode uses `thigh` as the low period | killed (2 FAIL) |
| M13 | SCL spike filter accepts a change after one cycle | killed (2 FAIL); it first survived because the test glitched SDA only, an SCL case was added |
| M14 | RX flush disabled | killed (1 FAIL) |
| M15 | slave stretch never released in the address acknowledge | killed (4 FAIL) |
| M16 | burst stall on an empty TX FIFO removed | killed (7 FAIL in `tb_sys_combo_life`, 4 FAIL in `tb_sys_combo_random` with seed 1 and with seed 7); it first survived because the DMA always refilled the FIFO in time, so a DMA stop was added to `tb_sys_combo_life` and random slow-DMA operations (gaps up to 3000 DMA clocks) to `tb_sys_combo_random` |
| M17 | slave transmit no longer pops the TX FIFO | killed (4 FAIL in `tb_sys_combo_life`, 10 FAIL in `tb_sys_combo_random`) |
| M18 | an IACK-only command write ends a running burst | killed (`tb_sys_combo_life` stops at the first check: the burst never finishes) |
| M19 | slave does not stretch while the received byte is unread | killed (1 FAIL in `tb_sys_combo_irq`) |
| M20 | arbitration flagged also while the DUT itself drives 0 | killed (7 FAIL in `tb_sys_dual_arb_loss_rs`, the ACK-bit case) |
| M21 | arbitration loss masked | killed (9 FAIL in `tb_sys_dual_arb_loss_rs`, 12 FAIL in `tb_sys_dual_arb_loss_addr`) |

21 of 22 mutants are killed; the survivor M11 is **proved equivalent** (k-induction on the miter, see 4b).

## 4b. Formal and gate-level checks

**Bounded formal checks** of the DMA handshake channel (`verification\sys\formal`, yosys + sby + z3, multiclock model, both resets free, inputs unconstrained; `run_formal.sh` writes `results.txt`):

| Job | Property | Result |
|---|---|---|
| `cdc` | the clear pulse towards the core is never wider than one I2C clock; a DMA request cannot rise unless the core request was high within the last two DMA clock edges | **no counterexample to depth 32** (BMC) |
| `cdc2` | the same port properties with strengthening invariants (toggle chain with at most one value change, handshake idle until the releases complete, request implies the core request two DMA edges earlier) | **proved by k-induction (unbounded)**: a DMA request implies that the core request was high two DMA clock edges earlier; right after a clear pulse the synchronized toggle equals the last seen toggle, so no second pulse can follow in the next I2C cycle (the pulse is one cycle wide) |
| `m11` | equivalence miter: the outputs of the original channel and of mutant M11 are equal | **no difference to depth 24** (BMC) |
| `m11i` | the same miter with all handshake registers compared and a strengthening invariant | no difference to depth 20 (BMC) |

The miter `m11i` (all handshake registers compared, plus the invariants that the release registers are shift registers and that every DMA-side register is at its reset value until the release completes) **closes by k-induction (k = 12): the outputs and all registers of the original channel and of mutant M11 are equal in every reachable state, so M11 is functionally equivalent (unbounded proof).** The miter is not vacuous: with the extra change of mutant M3 (clear detected by level) the same miter fails at once (BMC FAIL in about one second). k-induction without the strengthening invariants (`m11`, `cdc`) does **not** close (UNKNOWN: the solver starts from unreachable states that the harness does not exclude); the strengthened harnesses `m11i` and `cdc2` close, which gives the two proofs above. The first state-form property of `cdc2` (no second clear pulse after a pulse) implies the one-cycle width of the pulse because the pulse register is set only when the synchronized toggle differs from the last seen toggle.

**Zero-delay gate-level simulation** (`verification\gate`, `run_gate.sh`): the wrapper with `apb_i2c`, the DMA handshake and the misc block is synthesized and flattened by yosys to generic gates and flip-flops (`gl_wrap.v`), then 16 of the system tests (reset and registers, legacy, burst, NACK, slave stretch, 10-bit, timing, UFm, arbitration, DMA read/write, interrupts, the long combined sequence, the random scoreboard, reset) run on the netlist: **16 tests, 304 checks, 0 failures**. The monitors that look at internal wires (pad-enable polarity, core clear counters) are off in this run because the flattened netlist has no such wires, and the checks that count core clear pulses are skipped (they count as passed). The netlist has no timing: it shows that the synthesized logic is functionally the same as the RTL for these tests, not that it meets timing.

**Arbitration logic** (`formal/gen_arb_proof.py`, k-induction, depth 4, unbounded, any input sequence): in `i2c_master_bit_ctrl` the arbitration-lost flag of the next cycle equals "SDA released while checked and the bus is low, or a STOP detected in a non-idle state without being requested" (the two cases of the comment in the source), and in the cycle after the flag the controller is idle with SCL and SDA released, no command acknowledge and no further SDA check; in `i2c_master_byte_ctrl` the byte FSM is idle with no command towards the bit controller in the cycle after the flag. A copy of the bit controller without the `sda_oen` term of the detection makes the first property fail, so the proof is sensitive to the fault of mutant M20. The simulated cases of 8.10 (address byte, after a repeated START, ACK bit, NACK bit, data byte of a burst) show these rules at system level.

**Unreachable `default:` branches** (`formal/gen_default_proof.py`, yosys + sby, k-induction): for every FSM whose case statement has a `default:` branch, a copy of the module gets the assertion that the state register is always one of the listed states (the next-state logic only assigns listed states and the reset state is listed). All six assertions are inductive (PASS, unbounded): `apb_i2c` TX and RX DMA states (3 listed of 4 values), `i2c_master_bit_ctrl` (18 one-hot states), `i2c_master_byte_ctrl` (6), `i2c_slave_ctrl` (10 of 16 values), `i2c_ufm_ctrl` (12 of 16 values); in `m_legacy_i2c_dma_cdc_channel` all four values of the 2-bit state are listed, so its default is dead code by construction. A control with one state removed from the list fails, so the proofs are not vacuous. Therefore the 12 unexecuted line points of the coverage run are not testable behavior and every RTL module reaches 100 % of its reachable lines.

## 4c. Metastability model of the DMA handshake

`verification\meta` (`make_meta_cdc.py`, `run_meta.sh`): a simulation-only copy of `m_legacy_i2c_dma_cdc.sv` in which the first flop of every synchronizer (core request, acknowledge toggle, clear toggle) resolves randomly to the old or the new value when its input changed less than 3000 ps before the sampling edge; the real RTL is used for every other module and `logical\` is not touched. The 17 DMA-related system configurations (all clock ratios, the stall, slave, disable, spurious clear, random, dual-role and combined tests, two seeds of the model and of the test) run with **0 failures in 17 of 17**, with between 1 and 144 random resolutions to the old value per run (`verification\meta\summary.txt`). This shows that the handshake and the data order tolerate a one-cycle uncertainty at the synchronizers (the property the toggle/acknowledge design is meant to give); it is a model of the two outcomes of a metastable flop, not a transistor-level or timing proof of the mean time between failures.

## 4a. Feature coverage

`feature_matrix.md` (made by `feature_matrix.py`, which checks that every named test exists) maps 48 features (master, burst, timing, slave, dual role, FIFO, interrupt, DMA, registers, wrapper) to the core and system tests, and, independently of that list, every register field (69, read from the register tables of `review/rtl_ip_report.md`, plus the fields added by the burst change) and every wrapper port (25, read from the port table) to the tests that touch it (`spec_inventory.py`); the script fails when an item has no test, and it also checks in the source of each mapped test (plus the helper tasks and the DMA engine it uses) that the register constant of the field is really accessed (a register-level check: it does not prove that the test checks every bit of the field). A fourth, **external and independent inventory** comes from the I2C-bus specification itself: `standard_inventory.py` classifies every section of the table of contents of NXP UM10204 (`um10204_toc.txt`, 80 sections, taken from the bookmarks of the public PDF): 22 sections are protocol or timing features that the IP implements and each has tests that exist, 53 are classified as not applicable with the reason (Hs-mode, device ID, bus clear, software reset and START byte are not implemented by the IP; the SMBus-type protocols, the board-level electrical design and the document structure are outside the RTL), and 5 are grouping headings; an unclassified section is an error. A fifth inventory is parsed from the headers of the RTL files written by the authors (`author_inventory.py`: 61 statements, 52 behaviors with tests, 9 not behaviors). A third inventory comes from the analysis in the report itself (`spec_inventory.py` again): the requirement items of its test plan (REQ-1 to REQ-6 and the corrective items C1 to C3) must have tests that exist and met their expectation in the matrix run, and each of the ten instances of its functional analysis (section 4) must be executed to at least 95 % of its lines (counting the proved-unreachable defaults as covered; the result is 100 % for all ten). Every feature, field and port has at least one test, 28 of the 73 tests named cover two or more features, and five combined tests cover five or more (`tb_sys_combo_life` 25, `tb_sys_combo_random` 10, `tb_sys_combo_irq` 9, `tb_sys_combo_reset` 6, `tb_sys_combo_ufm_switch` 5).

## 5. Findings

No defect of the RTL was found. Three observations that matter to the driver and the verification plan:

1. **SCL high period is longer than `thigh + 1`.** With `tlow` = 19 and `thigh` = 14 the pads show 20 low cycles and 19 high cycles; with `thigh` = 29 the high period is 34; with `tsp` = 9 it is 27. The extra cycles are the input synchronizer plus the spike filter (`tsp + 1`), which sit inside the loop that waits for SCL to rise. The low period does not change. A driver that needs a given high time must subtract this latency. (The register description says "cycles minus one", it does not mention the latency.)
2. **Writing a FIFO control register with a watermark raises the interrupt flag.** Writing `i2c_tx_fifo_ctrl` with a watermark of 8 on an empty FIFO sets the TX watermark flag, which raises the interrupt flag at once (found when `i2c_status` did not read 0 in the register test). This is the documented watermark behavior, but a driver must acknowledge it before it waits for a transfer interrupt.
3. **Only `PADDR[6:2]` is decoded**, so 0xFF00 reads the same as 0x00; the IP must sit alone in its APB window (characterization, not a requirement).

4. **A STOP-only command never sets TIP in `i2c_status`** (TIP follows only the read and write bits), so software must wait for the completion interrupt of a STOP command: a driver that polls TIP after a STOP-only command and writes the next command at once overwrites it while the STOP and the bus free time are still running (found while measuring the bus free time; the new timing test waits for the interrupt).

Testbench defects found and fixed during the work (not RTL): the stretch-aware master model lacked the hold time after the acknowledge bit, so a repeated START right after it produced a too-short SCL pulse (found in `tb_sys_combo_life`); the status-polling loop starved the DMA engine of the APB bus (fixed with a fair lock), a test expected the interrupt to stay low after a STOP command (a STOP command completes and interrupts), and the first master model was not stretch-aware.

## 6. Not covered

- Timing simulation with delays, the mean time between failures of the synchronizers (4c is a random-resolution model, not an analog or timing analysis), a gate-level simulation with delays or with a technology library.
- Whole-IP formal verification: the proofs of 4b cover the DMA handshake channel, the arbitration detection and reaction and the FSM default branches, not the full I2C protocol (the protocol behavior is simulated).

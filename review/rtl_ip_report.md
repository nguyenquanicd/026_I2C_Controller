# RTL IP Report — I2C controller (`m_legacy_i2c_wrap`) — automatic multi-byte burst, NACK status and corrective items — plan version 3

Status: Implemented


## 1. Inputs and scope

| Item | Value |
|---|---|
| RTL directories | `C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C\logical`; 10 RTL files analyzed (`apb_i2c.sv`, `i2c_input_filter.sv`, `i2c_master_bit_ctrl.sv`, `i2c_master_byte_ctrl.sv`, `i2c_slave_ctrl.sv`, `i2c_ufm_ctrl.sv`, `m_legacy_i2c_dma_cdc.sv`, `m_legacy_i2c_misc.sv`, `m_legacy_i2c_wrap.sv`, `i2c_master_defines.sv`), 10 modules. The sub-folder `emacs\` is out of scope at the user's instruction (2026-11-18). |
| Top module | `m_legacy_i2c_wrap` (confirmed by the user, 2026-11-18; candidates found: `m_legacy_i2c_wrap`) |
| Specification | Not supplied: behavior derived from the RTL; comparison with a written old specification was unavailable |
| CSR workbook | Not supplied: register map derived from the RTL (`apb_i2c.sv`) |
| Requirement source | User prompt of 2026-11-18: (1) analyze whether the design needs a command-enable write after every byte and remove that need so the IP behaves like a commercial I2C controller; (2) propose further simple, useful features of commercial I2C controllers; follow-up of 2026-11-18: study how commercial MCU I2C controllers transfer, and list the bug fixes and design updates for review |
| Task-start snapshot | `C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C\work\snapshot_baseline` (11 files copied by `vlsit_rtl_change_metrics.py snapshot`, which includes `emacs\m_legacy_i2c_wrap.sv`) |
| Tools available | Python 3.12 (`C:\Users\PC\AppData\Local\Programs\Python\Python312\python.exe`). Lint and simulation tools are detected at step 9 after approval (RSC-022 forbids running executable checks now) |
| Analysis limits | Text-level scan; compiler directives and generate blocks are not elaborated (no generate block exists); no simulation was run; the scan was repeated on a copy of the ten main-directory files because the `emacs\` copy of the wrapper would otherwise replace the real one |
| Pre-existing working-tree changes | The folder is not under git. The evolution-history comments of `apb_i2c.sv` (versions 0.1 to 0.3, dated 2026-10-28 to 2026-11-03) show earlier edits; they are part of the baseline |
| Baseline RTL code lines | 2427 (nonblank, non-comment, ten `.sv` files; `apb_i2c.sv 740, i2c_input_filter.sv 89, i2c_master_bit_ctrl.sv 384, i2c_master_byte_ctrl.sv 249, i2c_master_defines.sv 5, i2c_slave_ctrl.sv 512, i2c_ufm_ctrl.sv 215, m_legacy_i2c_dma_cdc.sv 145, m_legacy_i2c_misc.sv 9, m_legacy_i2c_wrap.sv 79`) |

## 2. Hierarchy (top-down)

Output of `vlsit_rtl_ip_scan.py tables` (confirmed in the source; no parameter sets an instance count and the design has no generate block).

| Level | Instance path | Module | Count at this level | Count basis | Source |
| --- | --- | --- | --- | --- | --- |
| 0 | m_legacy_i2c_wrap | m_legacy_i2c_wrap | 1 | top module | m_legacy_i2c_wrap.sv:30 |
| 1 | u_apb_i2c | apb_i2c | 1 |  | m_legacy_i2c_wrap.sv:104 |
| 2 | u_apb_i2c.input_filter | i2c_input_filter | 1 |  | apb_i2c.sv:663 |
| 2 | u_apb_i2c.byte_controller | i2c_master_byte_ctrl | 1 |  | apb_i2c.sv:678 |
| 3 | u_apb_i2c.byte_controller.bit_controller | i2c_master_bit_ctrl | 1 |  | i2c_master_byte_ctrl.sv:153 |
| 2 | u_apb_i2c.ufm_controller | i2c_ufm_ctrl | 1 |  | apb_i2c.sv:713 |
| 2 | u_apb_i2c.slave_controller | i2c_slave_ctrl | 1 |  | apb_i2c.sv:737 |
| 1 | u_legacy_i2c_dma_cdc | m_legacy_i2c_dma_cdc | 1 |  | m_legacy_i2c_wrap.sv:132 |
| 2 | u_legacy_i2c_dma_cdc.u_tx | m_legacy_i2c_dma_cdc_channel | 1 |  | m_legacy_i2c_dma_cdc.sv:36 |
| 2 | u_legacy_i2c_dma_cdc.u_rx | m_legacy_i2c_dma_cdc_channel | 1 |  | m_legacy_i2c_dma_cdc.sv:47 |
| 1 | u_legacy_i2c_misc | m_legacy_i2c_misc | 1 |  | m_legacy_i2c_wrap.sv:147 |

| Module | Total instances under the top | Parent modules | Source |
| --- | --- | --- | --- |
| apb_i2c | 1 | m_legacy_i2c_wrap | apb_i2c.sv:44 |
| i2c_input_filter | 1 | apb_i2c | i2c_input_filter.sv:15 |
| i2c_master_bit_ctrl | 1 | i2c_master_byte_ctrl | i2c_master_bit_ctrl.sv:141 |
| i2c_master_byte_ctrl | 1 | apb_i2c | i2c_master_byte_ctrl.sv:73 |
| i2c_slave_ctrl | 1 | apb_i2c | i2c_slave_ctrl.sv:19 |
| i2c_ufm_ctrl | 1 | apb_i2c | i2c_ufm_ctrl.sv:17 |
| m_legacy_i2c_dma_cdc | 1 | m_legacy_i2c_wrap | m_legacy_i2c_dma_cdc.sv:21 |
| m_legacy_i2c_dma_cdc_channel | 2 | m_legacy_i2c_dma_cdc | m_legacy_i2c_dma_cdc.sv:60 |
| m_legacy_i2c_misc | 1 | m_legacy_i2c_wrap | m_legacy_i2c_misc.sv:22 |

Unresolved or unreachable modules: none (0 unresolved instances; `m_legacy_i2c_dma_cdc_channel` is defined in `m_legacy_i2c_dma_cdc.sv` and instantiated twice).

## 3. Block diagrams

Each diagram shows the children of one module. Mermaid is in this report; the draw.io file is linked in 3.4.

### 3.1 TOP block diagram: `m_legacy_i2c_wrap`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["m_legacy_i2c_wrap (m_legacy_i2c_wrap.sv)"]
    direction LR
    u_apb_i2c["u_apb_i2c<br/>apb_i2c"]
    u_legacy_i2c_dma_cdc["u_legacy_i2c_dma_cdc<br/>m_legacy_i2c_dma_cdc"]
    u_legacy_i2c_misc["u_legacy_i2c_misc<br/>m_legacy_i2c_misc"]
  end
  PIN(["inputs of m_legacy_i2c_wrap"])
  POUT(["outputs of m_legacy_i2c_wrap"])
  u_apb_i2c -->|"w_core_dma_rx_req, w_core_dma_tx_req"| u_legacy_i2c_dma_cdc
  u_apb_i2c -->|"w_i2c_pad_scl_oen_n, w_i2c_pad_sda_oen_n"| u_legacy_i2c_misc
  u_legacy_i2c_dma_cdc -->|"w_core_dma_rx_clr, w_core_dma_tx_clr"| u_apb_i2c
  PIN -->|"i_i2c_apb_paddr, i_i2c_apb_penable, i_i2c_apb_psel +6"| u_apb_i2c
  PIN -->|"i_i2c_clk, i_i2c_dma_aclk, i_i2c_dma_areset_n +3"| u_legacy_i2c_dma_cdc
  u_apb_i2c -->|"o_i2c_apb_prdata, o_i2c_apb_pready, o_i2c_apb_pslverr +3"| POUT
  u_legacy_i2c_dma_cdc -->|"o_i2c_dma_rx_req, o_i2c_dma_tx_req"| POUT
  u_legacy_i2c_misc -->|"o_i2c_pad_scl_oe, o_i2c_pad_sda_oe"| POUT
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class u_apb_i2c,u_legacy_i2c_dma_cdc,u_legacy_i2c_misc inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

### 3.2 Level 1 block diagrams

#### Level 1 block diagram: `apb_i2c`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["apb_i2c (apb_i2c.sv)"]
    direction LR
    input_filter["input_filter<br/>i2c_input_filter"]
    byte_controller["byte_controller<br/>i2c_master_byte_ctrl"]
    ufm_controller["ufm_controller<br/>i2c_ufm_ctrl"]
    slave_controller["slave_controller<br/>i2c_slave_ctrl"]
  end
  PIN(["inputs of apb_i2c"])
  POUT(["outputs of apb_i2c"])
  input_filter -->|"scl_filtered, sda_filtered"| byte_controller
  input_filter -->|"scl_filtered, sda_filtered"| slave_controller
  PIN -->|"HCLK, HRESETn"| byte_controller
  PIN -->|"HCLK, HRESETn, scl_pad_i +1"| input_filter
  PIN -->|"HCLK, HRESETn"| slave_controller
  PIN -->|"HCLK, HRESETn"| ufm_controller
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class input_filter,byte_controller,ufm_controller,slave_controller inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

#### Level 1 block diagram: `m_legacy_i2c_dma_cdc`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["m_legacy_i2c_dma_cdc (m_legacy_i2c_dma_cdc.sv)"]
    direction LR
    u_tx["u_tx<br/>m_legacy_i2c_dma_cdc_channel"]
    u_rx["u_rx<br/>m_legacy_i2c_dma_cdc_channel"]
  end
  PIN(["inputs of m_legacy_i2c_dma_cdc"])
  POUT(["outputs of m_legacy_i2c_dma_cdc"])
  PIN -->|"i_core_rx_req, i_dma_aclk, i_dma_areset_n +3"| u_rx
  PIN -->|"i_core_tx_req, i_dma_aclk, i_dma_areset_n +3"| u_tx
  u_rx -->|"o_core_rx_clr, o_dma_rx_req"| POUT
  u_tx -->|"o_core_tx_clr, o_dma_tx_req"| POUT
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class u_tx,u_rx inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

### 3.3 Level 2 block diagrams

#### Level 2 block diagram: `i2c_master_byte_ctrl`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["i2c_master_byte_ctrl (i2c_master_byte_ctrl.sv)"]
    direction LR
    bit_controller["bit_controller<br/>i2c_master_bit_ctrl"]
  end
  PIN(["inputs of i2c_master_byte_ctrl"])
  POUT(["outputs of i2c_master_byte_ctrl"])
  PIN -->|"clk, clk_cnt, ena +11"| bit_controller
  bit_controller -->|"i2c_al, i2c_busy, scl_o +3"| POUT
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class bit_controller inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

Leaf modules (no child instance, no block diagram): m_legacy_i2c_misc, i2c_input_filter, i2c_slave_ctrl, i2c_ufm_ctrl, m_legacy_i2c_dma_cdc_channel

### 3.4 draw.io diagram
`diagram\vlsit_rtl_hierarchy.drawio` (two tabs, `BLOCK_DIAGRAM` and `BLOCK_INFORMATION`), produced on 2026-11-18 with the skill `vlsit-rtl-hierarchy-diagram` at level N = 2, from the modified RTL. Its analysis document is `diagram\vlsit_rtl_analysis.md`; the skill requires that second document, which the single-report rule RSC-200 of this task would otherwise forbid, so the user's request for the draw.io file is treated as the instruction that permits it. The diagram shows TOP, the core frame `u_apb_i2c` with two functional groups of its own logic and four children, the DMA frame with two channels, and the pad glue. The Mermaid diagrams of 3.1 to 3.3 remain the diagrams of this report and are generated by `vlsit_rtl_ip_scan.py mermaid`. The diagram does not draw the `i2c_burst` feature as a block (the feature is inside the functional group FA, and the changed region of the register file is described in 8 and 9). Checks: library validator PASS, geometry check 0 findings; rule items not fully met (RHD-097 crossing limit among internal connectors: maximum 5 against 2 after the rule was amended for trees and stubs, RHD-053 gaps, RHD-081 merge) are listed in section 9 of `vlsit_rtl_analysis.md`.


## 4. Functional analysis by instance

| Instance (path) | Module | Role in the IP | Receives from | Sends to | Behavior across the interface | Evidence |
|---|---|---|---|---|---|---|
| `m_legacy_i2c_wrap` | `m_legacy_i2c_wrap` | Integration wrapper that maps the APB, pad and DMA pins of the SoC onto the core | SoC: APB bus, pad inputs, DMA acknowledges, two clocks and resets | SoC: APB read data, interrupt, active-high pad enables, DMA requests | Single APB beat per access; DMA handshakes cross from the core clock to `i_i2c_dma_aclk` only in `u_legacy_i2c_dma_cdc` | `m_legacy_i2c_wrap.sv:104-152` |
| `u_apb_i2c` | `apb_i2c` | Register file, command and status control, TX and RX FIFOs, DMA request state machines, pad multiplexer and interrupt; owns all four protocol engines | `i_i2c_apb_*` (register access), `i_i2c_pad_scl/sda` (bus levels), `w_core_dma_*_clr` from `u_legacy_i2c_dma_cdc` | `o_i2c_apb_prdata`, `o_i2c_int`, `o_i2c_pad_scl/sda`, `w_i2c_pad_*_oen_n` to `u_legacy_i2c_misc`, `w_core_dma_*_req` to `u_legacy_i2c_dma_cdc` | One clock domain (`HCLK`). The APB write that sets `r_cmd` starts the master; completion (`cmd_ack`) clears the command bits and sets the interrupt flag | `apb_i2c.sv:44-870` |
| `u_apb_i2c.input_filter` | `i2c_input_filter` | Synchronizes and filters SCL and SDA for every protocol engine | `scl_pad_i`, `sda_pad_i` (asynchronous), `r_pre`, `r_tsp`, `s_timing_en`, `s_core_en` | `scl_filtered`, `sda_filtered` to `byte_controller` and `slave_controller` | Two-flop synchronizer, then a majority filter (legacy) or a TSP stable-time filter. Adds latency of two clocks plus the filter period to every bus observation; the UFm controller does not use it | `apb_i2c.sv:663-675`, `i2c_input_filter.sv:36-113` |
| `u_apb_i2c.byte_controller` | `i2c_master_byte_ctrl` | Byte-level master FSM: START, 8 data bits, acknowledge slot, STOP | `sta`, `sto`, `rd`, `wr`, `ack` (bits of `r_cmd`), `tx_data_path`, timing registers | `master_done` (`cmd_ack`) to the done logic of `apb_i2c`; `s_master_rx` (shift register), `s_irxack`, `master_busy`, `master_al` | Command-level handshake: the commands are held levels; `go = (read | write | stop) & ~cmd_ack` starts one command, `cmd_ack` pulses once at the end, and the FSM waits in `ST_IDLE` for the next command | `apb_i2c.sv:678-709`, `i2c_master_byte_ctrl.sv:181,219-343` |
| `u_apb_i2c.byte_controller.bit_controller` | `i2c_master_bit_ctrl` | Bit-level master FSM that drives SCL and SDA, detects START and STOP, clock stretching and arbitration | Bit commands (`cmd`) and `din` from the byte controller, filtered bus levels, timing counts | `cmd_ack` (bit command done), `dout`, `busy`, `al`, `scl_oen`, `sda_oen` | Each bit command takes four states; after a write, read or START the FSM returns to idle with **SCL driven low** until the next command arrives (`wr_d`, `rd_d`, `start_e` set `scl_oen = 0`) | `i2c_master_bit_ctrl.sv:441-595` |
| `u_apb_i2c.ufm_controller` | `i2c_ufm_ctrl` | Separate push-pull write-only controller for Ultra Fast-mode | `sta`, `sto`, `wr`, `tx_data_path`, timing registers; enabled by `s_ufm_mode` | `ufm_done`, `ufm_busy`, `ufm_scl_o`, `ufm_sda_o` | Same command-level handshake as the byte controller (command held until `cmd_done`); drives SCL and SDA directly with no input filter and no acknowledge sampling | `apb_i2c.sv:713-732`, `i2c_ufm_ctrl.sv:99-183` |
| `u_apb_i2c.slave_controller` | `i2c_slave_ctrl` | Slave FSM: address match (7-bit, 10-bit, general call), receive, transmit, optional clock stretching | `scl_filtered`, `sda_filtered`, slave configuration bits, `tx_data_path`, `slave_tx_data_valid`, `slave_rx_pending` | `s_slave_rx` and event pulses (`rx_valid`, `tx_done`, `stop`, `master_nack`, `tx_load`, `stretch`), `slave_scl_oen`, `slave_sda_oen` | Event pulses set sticky `r_slave_status` bits and the interrupt flag; the slave is disabled while a local master owns the bus (`master_owner`) | `apb_i2c.sv:737-765`, `i2c_slave_ctrl.sv:111-330` |
| `u_legacy_i2c_dma_cdc` | `m_legacy_i2c_dma_cdc` | Moves the two FIFO DMA requests to the DMA clock domain and the clear pulses back | `w_core_dma_tx_req`, `w_core_dma_rx_req`, `i_i2c_dma_tx_clr`, `i_i2c_dma_rx_clr` | `o_i2c_dma_tx_req`, `o_i2c_dma_rx_req`, `w_core_dma_tx_clr`, `w_core_dma_rx_clr` | Held request level, two-flop synchronizer into the DMA clock; clear travels as a toggle with an acknowledge round trip and is released only after the core lowered its request | `m_legacy_i2c_wrap.sv:132-145`, `m_legacy_i2c_dma_cdc.sv:60-187` |
| `u_legacy_i2c_dma_cdc.u_tx`, `u_legacy_i2c_dma_cdc.u_rx` | `m_legacy_i2c_dma_cdc_channel` | One DMA request channel each (TX and RX) | Core request, DMA clear | Core clear pulse, DMA request | Four-state FSM `DMA_IDLE`, `DMA_REQ`, `DMA_WAIT_ACK`, `DMA_REARM` | `m_legacy_i2c_dma_cdc.sv:36-56,60-187` |
| `u_legacy_i2c_misc` | `m_legacy_i2c_misc` | Converts the active-low core pad enables to the active-high enables of the pad cell | `w_i2c_pad_scl_oen_n`, `w_i2c_pad_sda_oen_n` | `o_i2c_pad_scl_oe`, `o_i2c_pad_sda_oe` | Combinational inversion only | `m_legacy_i2c_misc.sv:29-30` |

Design facts that the source proves and that matter for the requested change:

1. **The master takes exactly one command per APB write.** `r_cmd[7:4]` (STA, STO, RD, WR) are loaded by the CMD write (`apb_i2c.sv:301-312`) and cleared in the cycle after `s_done` or `i2c_al` (`apb_i2c.sv:316-321`).
2. **The byte controller needs a held command level to start.** `go = (read | write | stop) & ~cmd_ack` (`i2c_master_byte_ctrl.sv:181`); after a write or read byte the FSM goes to `ST_IDLE` with `cmd_ack` for one cycle (`i2c_master_byte_ctrl.sv:308-325`) and does nothing until `r_cmd` is written again.
3. **SCL is held low between bytes.** After the acknowledge slot the bit controller sets `scl_oen = 0` (`i2c_master_bit_ctrl.sv:554-561,588-595`) and idles with `cmd = NOP`; the bus stalls, legally (master clock stretching), for the whole software latency.
4. **The FIFOs and the DMA do not remove the per-byte command.** The TX FIFO pops at `s_done && wr` (`apb_i2c.sv:416-418`) and the RX FIFO pushes at `s_done && rd` (`apb_i2c.sv:419-421`), but nothing issues the next WR or RD. The DMA moves bytes through the TX and RX APB addresses only (`apb_i2c.sv:429-430`), so a DMA cannot drive a master transfer without a CPU write of CMD for every byte.
5. **One interrupt per byte.** `irq_flag` is set at every `s_done` (`apb_i2c.sv:829-831`), and `rxack` holds only the last byte (`apb_i2c.sv:827`).
6. **The acknowledge control is a sticky software bit.** `r_cmd[3]` is preserved across commands (`apb_i2c.sv:316-319`); software must set it to 1 for the last read byte (`i2c_master_byte_ctrl.sv:305`).

Cost estimate (illustrative arithmetic, not a measurement): a byte with its acknowledge occupies 9 SCL periods, 22.5 us at 400 kHz. If software needs `g` between the completion of a byte and the CMD write of the next one (interrupt latency, handler, one or two APB writes), the bus efficiency is 22.5 / (22.5 + g): 69 % for g = 10 us and 43 % for g = 30 us.

## 5. Module interfaces and signals

Domains: the core domain is `HCLK` of `apb_i2c` (`i_i2c_clk` of the wrapper, `clk` in the sub-modules); every sub-module of `apb_i2c` is synchronous to it; reset is asynchronous, active low, with no release synchronizer. Where a function is not proven by the source it is marked as inference.

### 5.1 `m_legacy_i2c_wrap`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `o_i2c_pad_scl_oe` | output | 1 | i2c_clk | level | pad interface | SCL pad output enable, active high; 1 pulls SCL low. Inverted copy of the core active-low enable (m_legacy_i2c_misc) | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_pad_sda_oe` | output | 1 | i2c_clk | level | pad interface | SDA pad output enable, active high; 1 pulls SDA low | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_dma_tx_req` | output | 1 | i_i2c_dma_aclk | level | custom request / clear | TX DMA request, held while the TX FIFO needs data; synchronized to the DMA clock | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_dma_rx_req` | output | 1 | i_i2c_dma_aclk | level | custom request / clear | RX DMA request, held while the RX FIFO holds data at or above the watermark | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_dma_aclk` | input | 1 | clock | clock | n/a | DMA-side clock of m_legacy_i2c_dma_cdc; asynchronous to i_i2c_clk | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_dma_areset_n` | input | 1 | i_i2c_dma_aclk | level | n/a | DMA-side reset, active low; combined with i_i2c_rst_n inside the DMA CDC | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_dma_tx_clr` | input | 1 | i_i2c_dma_aclk | pulse (rising edge used) | custom request / clear | DMA acknowledge of one TX APB beat; its rising edge ends the request | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_dma_rx_clr` | input | 1 | i_i2c_dma_aclk | pulse (rising edge used) | custom request / clear | DMA acknowledge of one RX APB beat | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_apb_paddr` | input | [PARA_APB_ADDR_WIDTH-1:0] | i_i2c_clk | bus | APB | APB address; bits [6:2] select the register (apb_i2c.sv:212) | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_apb_penable` | input | 1 | i_i2c_clk | level | APB | APB enable (access phase) | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_apb_psel` | input | 1 | i_i2c_clk | level | APB | APB select | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_apb_pwdata` | input | [31:0] | i_i2c_clk | bus | APB | APB write data | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_apb_pwrite` | input | 1 | i_i2c_clk | level | APB | APB write enable | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_clk` | input | 1 | clock | clock | n/a | Core and APB clock (HCLK of apb_i2c) | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_pad_scl` | input | 1 | asynchronous | level | asynchronous pad input | SCL pad input; synchronized and filtered in i2c_input_filter | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_pad_sda` | input | 1 | asynchronous | level | asynchronous pad input | SDA pad input | `m_legacy_i2c_wrap.sv:32` |
| `i_i2c_rst_n` | input | 1 | i_i2c_clk | level | n/a | Core reset, active low, asynchronous assertion; no synchronizer for the release in this module | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_apb_prdata` | output | [31:0] | i_i2c_clk | bus | APB | APB read data | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_apb_pready` | output | 1 | i_i2c_clk | level | APB | Always 1: every access completes in one beat | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_apb_pslverr` | output | 1 | i_i2c_clk | level | APB | Always 0: no error response | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_int` | output | 1 | i_i2c_clk | level | level interrupt | Interrupt request: irq flag AND ien, registered once (apb_i2c.sv:836-842) | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_pad_scl` | output | 1 | i_i2c_clk | level | pad interface | SCL pad output data; 0 in open-drain modes, the driven level in UFm | `m_legacy_i2c_wrap.sv:32` |
| `o_i2c_pad_sda` | output | 1 | i_i2c_clk | level | pad interface | SDA pad output data; 0 in open-drain modes, the driven level in UFm | `m_legacy_i2c_wrap.sv:32` |

Parameters: `PARA_APB_ADDR_WIDTH` = `16` (parameter). The FSM state encodings and DMA states are localparams and set no instance count.

### 5.2 `apb_i2c`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `HCLK` | input | 1 | clock | clock | n/a | Core and APB clock | `apb_i2c.sv:48` |
| `HRESETn` | input | 1 | HCLK / HRESETn | level | n/a | Asynchronous active-low reset of all registers (FIFO memories are not reset, apb_i2c.sv:549-552) | `apb_i2c.sv:48` |
| `PADDR` | input | [APB_ADDR_WIDTH-1:0] | HCLK / HRESETn | bus | APB | Address; [6:2] decoded into 5-bit register index (apb_i2c.sv:212) | `apb_i2c.sv:48` |
| `PWDATA` | input | [31:0] | HCLK / HRESETn | bus | APB | Write data | `apb_i2c.sv:48` |
| `PWRITE` | input | 1 | HCLK / HRESETn | level | APB | Write enable | `apb_i2c.sv:48` |
| `PSEL` | input | 1 | HCLK / HRESETn | level | APB | Select; setup phase is PSEL without PENABLE | `apb_i2c.sv:48` |
| `PENABLE` | input | 1 | HCLK / HRESETn | level | APB | Access phase; writes and FIFO pops take effect here | `apb_i2c.sv:48` |
| `PRDATA` | output | [31:0] | HCLK / HRESETn | bus | APB | Read data, combinational on PADDR (apb_i2c.sv:324-380) | `apb_i2c.sv:48` |
| `PREADY` | output | 1 | HCLK / HRESETn | level | APB | Tied to 1 | `apb_i2c.sv:48` |
| `PSLVERR` | output | 1 | HCLK / HRESETn | level | APB | Tied to 0 | `apb_i2c.sv:48` |
| `interrupt_o` | output | 1 | HCLK / HRESETn | level | level interrupt | irq_flag AND ien, registered | `apb_i2c.sv:48` |
| `dma_tx_clr_i` | input | 1 | HCLK / HRESETn | pulse (one core clock) | custom request / clear | TX DMA clear pulse from m_legacy_i2c_dma_cdc; ends the TX request | `apb_i2c.sv:48` |
| `dma_rx_clr_i` | input | 1 | HCLK / HRESETn | pulse (one core clock) | custom request / clear | RX DMA clear pulse | `apb_i2c.sv:48` |
| `dma_tx_req_o` | output | 1 | HCLK / HRESETn | level | custom request / clear | TX FIFO DMA request (state DMA_REQ AND dma_tx_enable) | `apb_i2c.sv:48` |
| `dma_rx_req_o` | output | 1 | HCLK / HRESETn | level | custom request / clear | RX FIFO DMA request | `apb_i2c.sv:48` |
| `scl_pad_i` | input | 1 | asynchronous | level | asynchronous pad input | SCL pad input | `apb_i2c.sv:48` |
| `scl_pad_o` | output | 1 | HCLK / HRESETn | level | pad interface | SCL pad data: 0 unless UFm (apb_i2c.sv:856-857) | `apb_i2c.sv:48` |
| `scl_padoen_o` | output | 1 | HCLK / HRESETn | level | pad interface | SCL output enable, active low; AND of master and slave enables (apb_i2c.sv:860-862) | `apb_i2c.sv:48` |
| `sda_pad_i` | input | 1 | asynchronous | level | asynchronous pad input | SDA pad input | `apb_i2c.sv:48` |
| `sda_pad_o` | output | 1 | HCLK / HRESETn | level | pad interface | SDA pad data | `apb_i2c.sv:48` |
| `sda_padoen_o` | output | 1 | HCLK / HRESETn | level | pad interface | SDA output enable, active low | `apb_i2c.sv:48` |

Parameters: `APB_ADDR_WIDTH` = `16` (parameter); `DMA_IDLE` = `2'd0` (localparam); `DMA_REQ` = `2'd1` (localparam); `DMA_WAIT` = `2'd2` (localparam). The FSM state encodings and DMA states are localparams and set no instance count.

### 5.3 `i2c_input_filter`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `clk` | input | 1 | clock | clock | n/a | Core clock | `i2c_input_filter.sv:16` |
| `nReset` | input | 1 | clk | level | n/a | Asynchronous active-low reset | `i2c_input_filter.sv:16` |
| `ena` | input | 1 | clk | level | custom | Core enable (en of i2c_ctrl); clears the legacy filter counter when 0 | `i2c_input_filter.sv:16` |
| `timing_en` | input | 1 | clk | level | custom | Selects the TSP stable-time filter (1) or the legacy majority filter (0) | `i2c_input_filter.sv:16` |
| `clk_cnt` | input | [15:0] | clk | bus, static | custom | Prescale value; legacy filter period is clk_cnt[15:2] | `i2c_input_filter.sv:16` |
| `t_sp_cnt` | input | [15:0] | clk | bus, static | custom | TSP stable time in clock cycles minus one | `i2c_input_filter.sv:16` |
| `scl_i` | input | 1 | asynchronous | level | asynchronous pad input | Raw SCL; passes a two-flop synchronizer (cSCL) | `i2c_input_filter.sv:16` |
| `sda_i` | input | 1 | asynchronous | level | asynchronous pad input | Raw SDA; two-flop synchronizer (cSDA) | `i2c_input_filter.sv:16` |
| `scl_filtered` | output | 1 | clk | level | custom | Filtered SCL used by the master, the slave; reset value 1 | `i2c_input_filter.sv:16` |
| `sda_filtered` | output | 1 | clk | level | custom | Filtered SDA; reset value 1 | `i2c_input_filter.sv:16` |

Parameters: none.

### 5.4 `i2c_master_byte_ctrl`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `clk` | input | 1 | clock | clock | n/a | Core clock | `i2c_master_byte_ctrl.sv:82` |
| `nReset` | input | 1 | clk | level | n/a | Asynchronous active-low reset | `i2c_master_byte_ctrl.sv:83` |
| `ena` | input | 1 | clk | level | custom | Master enable (s_master_en) | `i2c_master_byte_ctrl.sv:84` |
| `clk_cnt` | input | [15:0] | clk | bus, static | custom | Prescale, forwarded to the bit controller | `i2c_master_byte_ctrl.sv:86` |
| `timing_en` | input | 1 | clk | level | custom | Timing mode select, forwarded | `i2c_master_byte_ctrl.sv:87` |
| `t_low_cnt` | input | [15:0] | clk | bus, static | custom | SCL low period in register clock cycles minus one (i2c_tlow); used only when timing_en = 1 | `i2c_master_byte_ctrl.sv:88` |
| `t_high_cnt` | input | [15:0] | clk | bus, static | custom | SCL high period (i2c_thigh); used only when timing_en = 1 | `i2c_master_byte_ctrl.sv:89` |
| `t_hd_sta_cnt` | input | [15:0] | clk | bus, static | custom | START hold period (i2c_thd_sta) | `i2c_master_byte_ctrl.sv:90` |
| `t_su_sta_cnt` | input | [15:0] | clk | bus, static | custom | repeated-START setup period (i2c_tsu_sta) | `i2c_master_byte_ctrl.sv:91` |
| `t_hd_dat_cnt` | input | [15:0] | clk | bus, static | custom | data hold period after SCL falls (i2c_thd_dat) | `i2c_master_byte_ctrl.sv:92` |
| `t_su_sto_cnt` | input | [15:0] | clk | bus, static | custom | STOP setup period (i2c_tsu_sto) | `i2c_master_byte_ctrl.sv:93` |
| `t_buf_cnt` | input | [15:0] | clk | bus, static | custom | bus-free period after STOP (i2c_tbuf) | `i2c_master_byte_ctrl.sv:94` |
| `start` | input | 1 | clk | level | custom command / ack | STA bit of the command register; held until the command completes | `i2c_master_byte_ctrl.sv:97` |
| `stop` | input | 1 | clk | level | custom command / ack | STO bit; sampled in state ST_ACK and in ST_IDLE (i2c_master_byte_ctrl.sv:181, 311) | `i2c_master_byte_ctrl.sv:98` |
| `read` | input | 1 | clk | level | custom command / ack | RD bit | `i2c_master_byte_ctrl.sv:99` |
| `write` | input | 1 | clk | level | custom command / ack | WR bit | `i2c_master_byte_ctrl.sv:100` |
| `ack_in` | input | 1 | clk | level | custom command / ack | Acknowledge value sent after a read byte (1 = no acknowledge) | `i2c_master_byte_ctrl.sv:101` |
| `din` | input | [7:0] | clk | bus | custom | Byte to send; loaded into the shift register one cycle after go | `i2c_master_byte_ctrl.sv:102` |
| `cmd_ack` | output | 1 | clk | pulse (one core clock) | custom command / ack | The whole command (byte plus acknowledge, or STOP) completed | `i2c_master_byte_ctrl.sv:105` |
| `ack_out` | output | 1 | clk | level | custom command / ack | Acknowledge bit read from the slave after a write byte (1 = NACK) | `i2c_master_byte_ctrl.sv:107` |
| `dout` | output | [7:0] | clk | bus | custom | Shift register: the received byte after a read | `i2c_master_byte_ctrl.sv:111` |
| `i2c_busy` | output | 1 | clk | level | custom | Bus busy from the bit controller | `i2c_master_byte_ctrl.sv:109` |
| `i2c_al` | output | 1 | clk | level | custom | Arbitration lost; resets the FSM to idle (i2c_master_byte_ctrl.sv:357-366) | `i2c_master_byte_ctrl.sv:110` |
| `scl_i` | input | 1 | clk | level | custom | Filtered SCL | `i2c_master_byte_ctrl.sv:114` |
| `scl_o` | output | 1 | clk | level | custom | Tied 0 | `i2c_master_byte_ctrl.sv:115` |
| `scl_oen` | output | 1 | clk | level | custom | SCL enable, active low | `i2c_master_byte_ctrl.sv:116` |
| `sda_i` | input | 1 | clk | level | custom | Filtered SDA | `i2c_master_byte_ctrl.sv:117` |
| `sda_o` | output | 1 | clk | level | custom | Tied 0 | `i2c_master_byte_ctrl.sv:118` |
| `sda_oen` | output | 1 | clk | level | custom | SDA enable, active low | `i2c_master_byte_ctrl.sv:119` |

Parameters: `ST_IDLE` = `5'b0_0000` (parameter); `ST_START` = `5'b0_0001` (parameter); `ST_READ` = `5'b0_0010` (parameter); `ST_WRITE` = `5'b0_0100` (parameter); `ST_ACK` = `5'b0_1000` (parameter); `ST_STOP` = `5'b1_0000` (parameter). The FSM state encodings and DMA states are localparams and set no instance count.

### 5.5 `i2c_master_bit_ctrl`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `clk` | input | 1 | clock | clock | n/a | Core clock | `i2c_master_bit_ctrl.sv:142` |
| `nReset` | input | 1 | clk | level | n/a | Asynchronous active-low reset | `i2c_master_bit_ctrl.sv:142` |
| `ena` | input | 1 | clk | level | custom | Master enable; when 0 the clock divider reloads each cycle | `i2c_master_bit_ctrl.sv:142` |
| `clk_cnt` | input | [15:0] | clk | bus, static | custom | Legacy prescale value (four phases per SCL period) | `i2c_master_bit_ctrl.sv:142` |
| `timing_en` | input | 1 | clk | level | custom | Selects programmable timing counters | `i2c_master_bit_ctrl.sv:142` |
| `t_low_cnt` | input | [15:0] | clk | bus, static | custom | SCL low period in register clock cycles minus one (i2c_tlow); used only when timing_en = 1 | `i2c_master_bit_ctrl.sv:142` |
| `t_high_cnt` | input | [15:0] | clk | bus, static | custom | SCL high period (i2c_thigh); used only when timing_en = 1 | `i2c_master_bit_ctrl.sv:142` |
| `t_hd_sta_cnt` | input | [15:0] | clk | bus, static | custom | START hold period (i2c_thd_sta) | `i2c_master_bit_ctrl.sv:142` |
| `t_su_sta_cnt` | input | [15:0] | clk | bus, static | custom | repeated-START setup period (i2c_tsu_sta) | `i2c_master_bit_ctrl.sv:142` |
| `t_hd_dat_cnt` | input | [15:0] | clk | bus, static | custom | data hold period after SCL falls (i2c_thd_dat) | `i2c_master_bit_ctrl.sv:142` |
| `t_su_sto_cnt` | input | [15:0] | clk | bus, static | custom | STOP setup period (i2c_tsu_sto) | `i2c_master_bit_ctrl.sv:142` |
| `t_buf_cnt` | input | [15:0] | clk | bus, static | custom | bus-free period after STOP (i2c_tbuf) | `i2c_master_bit_ctrl.sv:142` |
| `cmd` | input | [ 3:0] | clk | bus (one-hot) | custom command / ack | Bit command from the byte controller: START, STOP, WRITE, READ (i2c_master_defines.sv:55-59) | `i2c_master_bit_ctrl.sv:142` |
| `cmd_ack` | output | 1 | clk | pulse (one core clock) | custom command / ack | The bit command completed | `i2c_master_bit_ctrl.sv:142` |
| `busy` | output | 1 | clk | level | custom | Bus busy: set at START, cleared at STOP condition on the filtered bus | `i2c_master_bit_ctrl.sv:142` |
| `al` | output | 1 | clk | level | custom | Arbitration lost: SDA high driven but bus low, or an unrequested STOP | `i2c_master_bit_ctrl.sv:142` |
| `din` | input | 1 | clk | level | custom | Bit to send (write) or acknowledge level | `i2c_master_bit_ctrl.sv:142` |
| `dout` | output | 1 | clk | level | custom | Bit sampled on the SCL rising edge | `i2c_master_bit_ctrl.sv:142` |
| `scl_i` | input | 1 | clk | level | custom | Filtered SCL | `i2c_master_bit_ctrl.sv:142` |
| `scl_o` | output | 1 | clk | level | custom | Tied to 0 (open drain); FIXME comment at i2c_master_bit_ctrl.sv:636 | `i2c_master_bit_ctrl.sv:142` |
| `scl_oen` | output | 1 | clk | level | custom | SCL output enable, active low | `i2c_master_bit_ctrl.sv:142` |
| `sda_i` | input | 1 | clk | level | custom | Filtered SDA | `i2c_master_bit_ctrl.sv:142` |
| `sda_o` | output | 1 | clk | level | custom | Tied to 0 | `i2c_master_bit_ctrl.sv:142` |
| `sda_oen` | output | 1 | clk | level | custom | SDA output enable, active low | `i2c_master_bit_ctrl.sv:142` |

Parameters: `idle` = `18'b0_0000_0000_0000_0000` (parameter); `start_a` = `18'b0_0000_0000_0000_0001` (parameter); `start_b` = `18'b0_0000_0000_0000_0010` (parameter); `start_c` = `18'b0_0000_0000_0000_0100` (parameter); `start_d` = `18'b0_0000_0000_0000_1000` (parameter); `start_e` = `18'b0_0000_0000_0001_0000` (parameter); `stop_a` = `18'b0_0000_0000_0010_0000` (parameter); `stop_b` = `18'b0_0000_0000_0100_0000` (parameter); `stop_c` = `18'b0_0000_0000_1000_0000` (parameter); `stop_d` = `18'b0_0000_0001_0000_0000` (parameter); `rd_a` = `18'b0_0000_0010_0000_0000` (parameter); `rd_b` = `18'b0_0000_0100_0000_0000` (parameter); `rd_c` = `18'b0_0000_1000_0000_0000` (parameter); `rd_d` = `18'b0_0001_0000_0000_0000` (parameter); `wr_a` = `18'b0_0010_0000_0000_0000` (parameter); `wr_b` = `18'b0_0100_0000_0000_0000` (parameter); `wr_c` = `18'b0_1000_0000_0000_0000` (parameter); `wr_d` = `18'b1_0000_0000_0000_0000` (parameter). The FSM state encodings and DMA states are localparams and set no instance count.

### 5.6 `i2c_slave_ctrl`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `clk` | input | 1 | clock | clock | n/a | Core clock | `i2c_slave_ctrl.sv:20` |
| `nReset` | input | 1 | clk | level | n/a | Asynchronous active-low reset | `i2c_slave_ctrl.sv:20` |
| `ena` | input | 1 | clk | level | custom | Slave enable (s_slave_en: slave mode, no UFm, not owned by a local master) | `i2c_slave_ctrl.sv:20` |
| `stretch_en` | input | 1 | clk | level | custom | Clock stretching enable | `i2c_slave_ctrl.sv:20` |
| `general_call_en` | input | 1 | clk | level | custom | Acknowledge address 0x00 for writes | `i2c_slave_ctrl.sv:20` |
| `addr_10bit_en` | input | 1 | clk | level | custom | 10-bit address matching | `i2c_slave_ctrl.sv:20` |
| `slave_addr` | input | [9:0] | clk | bus, static | custom | Own address; [6:0] for 7-bit, [9:0] for 10-bit | `i2c_slave_ctrl.sv:20` |
| `tx_data` | input | [7:0] | clk | bus | custom | Byte to send on a master read (TX register or FIFO head) | `i2c_slave_ctrl.sv:20` |
| `tx_valid` | input | 1 | clk | level | custom | tx_data holds an unconsumed byte | `i2c_slave_ctrl.sv:20` |
| `rx_pending` | input | 1 | clk | level | custom | Received data not yet consumed (stretch condition) | `i2c_slave_ctrl.sv:20` |
| `rx_data` | output | [7:0] | clk | bus | custom | Last received byte, valid with rx_valid_pulse | `i2c_slave_ctrl.sv:20` |
| `scl_i` | input | 1 | clk | level | custom | Filtered SCL | `i2c_slave_ctrl.sv:20` |
| `sda_i` | input | 1 | clk | level | custom | Filtered SDA | `i2c_slave_ctrl.sv:20` |
| `scl_oen` | output | 1 | clk | level | custom | SCL enable, active low; 0 only while stretching | `i2c_slave_ctrl.sv:20` |
| `sda_oen` | output | 1 | clk | level | custom | SDA enable, active low; pulls low for ACK and transmitted 0 bits | `i2c_slave_ctrl.sv:20` |
| `addressed` | output | 1 | clk | level | custom | This slave is addressed | `i2c_slave_ctrl.sv:20` |
| `direction` | output | 1 | clk | level | custom | Last R/W bit (1 = master read) | `i2c_slave_ctrl.sv:20` |
| `address_match_pulse` | output | 1 | clk | pulse | custom | Address matched | `i2c_slave_ctrl.sv:20` |
| `general_call_pulse` | output | 1 | clk | pulse | custom | General call matched | `i2c_slave_ctrl.sv:20` |
| `addr_10_match_pulse` | output | 1 | clk | pulse | custom | 10-bit address matched | `i2c_slave_ctrl.sv:20` |
| `rx_valid_pulse` | output | 1 | clk | pulse | custom | A byte was received | `i2c_slave_ctrl.sv:20` |
| `tx_done_pulse` | output | 1 | clk | pulse | custom | A byte was sent | `i2c_slave_ctrl.sv:20` |
| `stop_pulse` | output | 1 | clk | pulse | custom | STOP seen while addressed | `i2c_slave_ctrl.sv:20` |
| `master_nack_pulse` | output | 1 | clk | pulse | custom | Master did not acknowledge a sent byte | `i2c_slave_ctrl.sv:20` |
| `tx_load_pulse` | output | 1 | clk | pulse | custom | tx_data was loaded into the shifter (consumed) | `i2c_slave_ctrl.sv:20` |
| `stretch_pulse` | output | 1 | clk | pulse | custom | Stretching started | `i2c_slave_ctrl.sv:20` |

Parameters: none.

### 5.7 `i2c_ufm_ctrl`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `clk` | input | 1 | clock | clock | n/a | Core clock | `i2c_ufm_ctrl.sv:17` |
| `nreset` | input | 1 | clk | level | n/a | Asynchronous active-low reset | `i2c_ufm_ctrl.sv:17` |
| `ena` | input | 1 | clk | level | custom | UFm mode enable; resets the FSM when 0 | `i2c_ufm_ctrl.sv:17` |
| `cmd_start` | input | 1 | clk | level | custom command / ack | STA bit | `i2c_ufm_ctrl.sv:17` |
| `cmd_stop` | input | 1 | clk | level | custom command / ack | STO bit | `i2c_ufm_ctrl.sv:17` |
| `cmd_write` | input | 1 | clk | level | custom command / ack | WR bit | `i2c_ufm_ctrl.sv:17` |
| `tx_data` | input | [7:0] | clk | bus | custom | Byte to send; latched when the command starts | `i2c_ufm_ctrl.sv:17` |
| `t_low_cnt` | input | [15:0] | clk | bus, static | custom | SCL low period in register clock cycles minus one (i2c_tlow); used only when timing_en = 1 | `i2c_ufm_ctrl.sv:17` |
| `t_high_cnt` | input | [15:0] | clk | bus, static | custom | SCL high period (i2c_thigh); used only when timing_en = 1 | `i2c_ufm_ctrl.sv:17` |
| `t_hd_sta_cnt` | input | [15:0] | clk | bus, static | custom | START hold period (i2c_thd_sta) | `i2c_ufm_ctrl.sv:17` |
| `t_su_sta_cnt` | input | [15:0] | clk | bus, static | custom | repeated-START setup period (i2c_tsu_sta) | `i2c_ufm_ctrl.sv:17` |
| `t_hd_dat_cnt` | input | [15:0] | clk | bus, static | custom | data hold period after SCL falls (i2c_thd_dat) | `i2c_ufm_ctrl.sv:17` |
| `t_su_sto_cnt` | input | [15:0] | clk | bus, static | custom | STOP setup period (i2c_tsu_sto) | `i2c_ufm_ctrl.sv:17` |
| `t_buf_cnt` | input | [15:0] | clk | bus, static | custom | bus-free period after STOP (i2c_tbuf) | `i2c_ufm_ctrl.sv:17` |
| `cmd_done` | output | 1 | clk | pulse | custom command / ack | The command completed | `i2c_ufm_ctrl.sv:17` |
| `busy` | output | 1 | clk | level | custom | UFm bus owned by this controller | `i2c_ufm_ctrl.sv:17` |
| `scl_o` | output | 1 | clk | level | push-pull | Driven SCL level | `i2c_ufm_ctrl.sv:17` |
| `sda_o` | output | 1 | clk | level | push-pull | Driven SDA level; high in the ninth clock | `i2c_ufm_ctrl.sv:17` |

Parameters: none.

### 5.8 `m_legacy_i2c_dma_cdc`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_i2c_clk` | input | 1 | clock | clock | n/a | Core clock | `m_legacy_i2c_dma_cdc.sv:21` |
| `i_i2c_rst_n` | input | 1 | i_i2c_clk | level | n/a | Core reset | `m_legacy_i2c_dma_cdc.sv:21` |
| `i_dma_aclk` | input | 1 | clock | clock | n/a | DMA clock | `m_legacy_i2c_dma_cdc.sv:21` |
| `i_dma_areset_n` | input | 1 | i_dma_aclk | level | n/a | DMA reset | `m_legacy_i2c_dma_cdc.sv:21` |
| `i_core_tx_req` | input | 1 | i_i2c_clk | level | custom request / clear | Held TX request from apb_i2c | `m_legacy_i2c_dma_cdc.sv:21` |
| `i_core_rx_req` | input | 1 | i_i2c_clk | level | custom request / clear | Held RX request from apb_i2c | `m_legacy_i2c_dma_cdc.sv:21` |
| `o_core_tx_clr` | output | 1 | i_i2c_clk | pulse (one core clock) | custom request / clear | TX clear pulse to apb_i2c | `m_legacy_i2c_dma_cdc.sv:21` |
| `o_core_rx_clr` | output | 1 | i_i2c_clk | pulse (one core clock) | custom request / clear | RX clear pulse to apb_i2c | `m_legacy_i2c_dma_cdc.sv:21` |
| `o_dma_tx_req` | output | 1 | i_dma_aclk | level | custom request / clear | TX request in the DMA domain | `m_legacy_i2c_dma_cdc.sv:21` |
| `o_dma_rx_req` | output | 1 | i_dma_aclk | level | custom request / clear | RX request in the DMA domain | `m_legacy_i2c_dma_cdc.sv:21` |
| `i_dma_tx_clr` | input | 1 | i_dma_aclk | pulse (rising edge used) | custom request / clear | DMA acknowledge for TX | `m_legacy_i2c_dma_cdc.sv:21` |
| `i_dma_rx_clr` | input | 1 | i_dma_aclk | pulse (rising edge used) | custom request / clear | DMA acknowledge for RX | `m_legacy_i2c_dma_cdc.sv:21` |

Parameters: none.

### 5.9 `m_legacy_i2c_dma_cdc_channel`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_i2c_clk` | input | 1 | clock | clock | n/a | Core clock | `m_legacy_i2c_dma_cdc.sv:60` |
| `i_i2c_rst_n` | input | 1 | i_i2c_clk | level | n/a | Core reset | `m_legacy_i2c_dma_cdc.sv:60` |
| `i_dma_aclk` | input | 1 | clock | clock | n/a | DMA clock | `m_legacy_i2c_dma_cdc.sv:60` |
| `i_dma_areset_n` | input | 1 | i_dma_aclk | level | n/a | DMA reset | `m_legacy_i2c_dma_cdc.sv:60` |
| `i_core_req` | input | 1 | i_i2c_clk | level | custom request / clear | Held request level from the core, synchronized by two flops into the DMA domain | `m_legacy_i2c_dma_cdc.sv:60` |
| `o_core_clr` | output | 1 | i_i2c_clk | pulse (one core clock) | custom request / clear | One-cycle clear from a toggle round trip | `m_legacy_i2c_dma_cdc.sv:60` |
| `o_dma_req` | output | 1 | i_dma_aclk | level | custom request / clear | Request while state is DMA_REQ and the synchronized request is high (m_legacy_i2c_dma_cdc.sv:105-106) | `m_legacy_i2c_dma_cdc.sv:60` |
| `i_dma_clr` | input | 1 | i_dma_aclk | pulse (rising edge used) | custom request / clear | Acknowledge; its rising edge toggles clr_toggle_dma | `m_legacy_i2c_dma_cdc.sv:60` |

Parameters: none.

### 5.10 `m_legacy_i2c_misc`

| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |
|---|---|---|---|---|---|---|---|
| `i_i2c_pad_scl_oen_n` | input | 1 | i2c_clk | level | pad interface | Active-low SCL enable from the core | `m_legacy_i2c_misc.sv:22` |
| `i_i2c_pad_sda_oen_n` | input | 1 | i2c_clk | level | pad interface | Active-low SDA enable from the core | `m_legacy_i2c_misc.sv:22` |
| `o_i2c_pad_scl_oe` | output | 1 | i2c_clk | level | pad interface | Active-high SCL enable (inversion) | `m_legacy_i2c_misc.sv:22` |
| `o_i2c_pad_sda_oe` | output | 1 | i2c_clk | level | pad interface | Active-high SDA enable (inversion) | `m_legacy_i2c_misc.sv:22` |

Parameters: none.


## 6. CSR map

Source: derived from the RTL, `apb_i2c.sv:22-42` (offsets, `s_apb_addr = PADDR[6:2]` at line 212) and the write and read decoders (lines 226-380). The baseline register description is `work\baseline_regs.json`; its CSR workbook is **not yet written**: `vlsit_csr_tool.py validate` rejects the map because rule R-067 of the specification skill requires a read-only version register at offset 0x0, while offset 0x0 of this IP is `i2c_pre` (a software contract, RSC-130). The decision is requested in 8.11. No other validation error remains (the five reported errors are all R-067).

| Offset | Register | Field | Bits | Access | Reset | Function | Evidence |
|---|---|---|---|---|---|---|---|
| 0x00 | `i2c_pre` | `prescale` | [15:0] | rw | 0x0 | Clock prescale value. Divides the register clock to form four SCL phases per bit in the legacy timing mode and sets the legacy input filter period. | `apb_i2c.sv:249-250,327-328` |
| 0x04 | `i2c_ctrl` | `spare` | [3:0] | rw | 0x0 | Unused control bits. The bits are stored and read back but no logic uses them. | `apb_i2c.sv:251-255,329-330,506-509` |
| 0x04 | `i2c_ctrl` | `ufm` | [4] | rw | 0x0 | Ultra Fast-mode select. Selects the push-pull unidirectional master of i2c_ufm_ctrl instead of the open-drain master. | `apb_i2c.sv:251-255,329-330,506-509` |
| 0x04 | `i2c_ctrl` | `timing_en` | [5] | rw | 0x0 | Programmable timing enable. Selects the timing registers i2c_tlow to i2c_tsp instead of the prescale register for the bit timing and the input filter. | `apb_i2c.sv:251-255,329-330,506-509` |
| 0x04 | `i2c_ctrl` | `ien` | [6] | rw | 0x0 | Interrupt enable. Lets the pending flag irq of i2c_status drive the interrupt output. | `apb_i2c.sv:251-255,329-330,506-509` |
| 0x04 | `i2c_ctrl` | `en` | [7] | rw | 0x0 | Core enable. Enables the input filter, the master or UFm controller and, with slave_en, the slave controller. Commands written while it is 0 are ignored. | `apb_i2c.sv:251-255,329-330,506-509` |
| 0x08 | `i2c_rx` | `data` | [7:0] | ro | 0x0 | Received data. Without the RX FIFO it returns the slave byte when the slave is enabled in single-role mode or when the last RX came from the slave, otherwise the master byte; with the RX FIFO a read returns the oldest byte and pops it. | `apb_i2c.sv:331-340,394-395,422` |
| 0x0C | `i2c_status` | `irq` | [0] | ro | 0x0 | Interrupt pending flag. Set when a master command completes, arbitration is lost, a slave event occurs or a FIFO watermark is reached; cleared by iack of i2c_cmd. | `apb_i2c.sv:341-342,845-850` |
| 0x0C | `i2c_status` | `tip` | [1] | ro | 0x0 | Transfer in progress. Follows the read or write command bit of i2c_cmd, so it is 1 from the command write until the byte completes. | `apb_i2c.sv:341-342,845-850` |
| 0x0C | `i2c_status` | `al` | [5] | ro | 0x0 | Arbitration lost. Set when the master loses arbitration or sees a STOP it did not request; cleared when software writes a command with sta set. | `apb_i2c.sv:341-342,845-850` |
| 0x0C | `i2c_status` | `busy` | [6] | ro | 0x0 | Bus busy. Set at a START condition on the filtered bus and cleared at a STOP condition; in UFm mode it comes from the UFm controller. | `apb_i2c.sv:341-342,845-850` |
| 0x0C | `i2c_status` | `rxack` | [7] | ro | 0x0 | Received acknowledge. The acknowledge bit that the addressed device returned for the last written byte; 1 means no acknowledge. Always 1 in UFm mode. | `apb_i2c.sv:341-342,845-850` |
| 0x10 | `i2c_tx` | `data` | [7:0] | rw | 0x0 | Transmit data. In the master it is the byte or the address with the R/W bit that the next write command sends; in the slave it is the byte for the next read from a master; with the TX FIFO a write pushes the byte. | `apb_i2c.sv:256-257,343-344,415` |
| 0x14 | `i2c_cmd` | `iack` | [0] | rwi | 0x0 | Interrupt acknowledge. Writing 1 clears irq of i2c_status; the bit clears itself. | `apb_i2c.sv:297-322,383-388` |
| 0x14 | `i2c_cmd` | `ack` | [3] | rw | 0x0 | Acknowledge control. The value that the master sends in the acknowledge slot of a read byte; 1 sends no acknowledge. The value is kept between commands. | `apb_i2c.sv:297-322,383-388` |
| 0x14 | `i2c_cmd` | `wr` | [4] | rwi | 0x0 | Write command. Sends the byte of i2c_tx (or the TX FIFO head) and reads the acknowledge; cleared by hardware when the byte completes. | `apb_i2c.sv:297-322,383-388` |
| 0x14 | `i2c_cmd` | `rd` | [5] | rwi | 0x0 | Read command. Receives one byte and sends the acknowledge of ack; cleared by hardware when the byte completes. | `apb_i2c.sv:297-322,383-388` |
| 0x14 | `i2c_cmd` | `sto` | [6] | rwi | 0x0 | STOP command. Sends a STOP condition after the acknowledge slot of the current byte, or alone when no read or write bit is set; cleared by hardware. | `apb_i2c.sv:297-322,383-388` |
| 0x14 | `i2c_cmd` | `sta` | [7] | rwi | 0x0 | START command. Sends a START or repeated START condition before the byte; cleared by hardware. | `apb_i2c.sv:297-322,383-388` |
| 0x18 | `i2c_tlow` | `cnt` | [15:0] | rw | 0x0 | Programmed SCL low period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:258-259` |
| 0x1C | `i2c_thigh` | `cnt` | [15:0] | rw | 0x0 | Programmed SCL high period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:260-261` |
| 0x20 | `i2c_thd_sta` | `cnt` | [15:0] | rw | 0x0 | Programmed START hold period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:262-263` |
| 0x24 | `i2c_tsu_sta` | `cnt` | [15:0] | rw | 0x0 | Programmed repeated START setup period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:264-265` |
| 0x28 | `i2c_thd_dat` | `cnt` | [15:0] | rw | 0x0 | Programmed data hold period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:266-267` |
| 0x2C | `i2c_tsu_sto` | `cnt` | [15:0] | rw | 0x0 | Programmed STOP setup period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:268-269` |
| 0x30 | `i2c_tbuf` | `cnt` | [15:0] | rw | 0x0 | Programmed bus free period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:270-271` |
| 0x34 | `i2c_tsp` | `cnt` | [15:0] | rw | 0x0 | Programmed input spike filter period. Register clock cycles minus one, used only in programmable timing mode. | `apb_i2c.sv:272-273` |
| 0x38 | `i2c_slave_addr` | `addr` | [9:0] | rw | 0x0 | Slave address. In 7-bit mode bits 6:0 are compared with the received address; in 10-bit mode bits 9:0 are used. | `apb_i2c.sv:274-275` |
| 0x3C | `i2c_slave_ctrl` | `en` | [0] | rw | 0x0 | Slave enable. Enables the slave controller; with dual of this register 0 the master is disabled. | `apb_i2c.sv:276-277,510-514` |
| 0x3C | `i2c_slave_ctrl` | `stretch` | [1] | rw | 0x0 | Clock stretching enable. The slave holds SCL low while it waits for TX data or while received data is pending. | `apb_i2c.sv:276-277,510-514` |
| 0x3C | `i2c_slave_ctrl` | `gc` | [2] | rw | 0x0 | General call enable. Lets the slave acknowledge the general call address 0x00 for writes. | `apb_i2c.sv:276-277,510-514` |
| 0x3C | `i2c_slave_ctrl` | `addr10` | [3] | rw | 0x0 | 10-bit address enable. Selects 10-bit address matching instead of 7-bit. | `apb_i2c.sv:276-277,510-514` |
| 0x3C | `i2c_slave_ctrl` | `dual` | [4] | rw | 0x0 | Dual-role enable. Lets the master and the slave work in the same core; the slave pauses while a local master transaction owns the bus. | `apb_i2c.sv:276-277,510-514` |
| 0x40 | `i2c_slave_status` | `stretch_act` | [0] | ro | 0x0 | Stretch active. The slave holds SCL low now. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `addr_match` | [1] | w1c | 0x0 | Address match event. Set when the slave address matched; write 1 to clear. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `dir` | [2] | ro | 0x0 | Last direction. The R/W bit of the last matched address; 1 is a read by the master. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `active` | [3] | ro | 0x0 | Slave active. The slave is addressed now. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `master_nack` | [4] | w1c | 0x0 | Master no-acknowledge event. The master did not acknowledge a byte the slave sent; write 1 to clear. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `stop_det` | [5] | w1c | 0x0 | STOP detected event. A STOP followed a transfer to this slave; write 1 to clear. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `tx_done` | [6] | w1c | 0x0 | Transmit done event. The slave sent a byte; write 1 to clear. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `rx_valid` | [7] | w1c | 0x0 | Receive valid event. The slave received a byte; write 1 to clear. With the RX FIFO disabled the slave stretches or drops data while this bit is 1. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `gc_match` | [8] | w1c | 0x0 | General call event. The slave matched the general call address; write 1 to clear. | `apb_i2c.sv:775-811` |
| 0x40 | `i2c_slave_status` | `addr10_match` | [9] | w1c | 0x0 | 10-bit match event. The slave matched a 10-bit address; write 1 to clear. | `apb_i2c.sv:775-811` |
| 0x44 | `i2c_tx_fifo_ctrl` | `en` | [0] | rw | 0x0 | TX FIFO enable. Selects the 8-byte TX FIFO instead of the single-byte register path. | `apb_i2c.sv:278-282,399-400` |
| 0x44 | `i2c_tx_fifo_ctrl` | `flush` | [1] | rwi | 0x0 | TX FIFO flush. Writing 1 empties the FIFO and resets its pointers; the bit reads 0. | `apb_i2c.sv:278-282,399-400` |
| 0x44 | `i2c_tx_fifo_ctrl` | `dma` | [2] | rw | 0x0 | TX DMA enable. Lets the FIFO drive the DMA request when en and the core enable are 1. | `apb_i2c.sv:278-282,399-400` |
| 0x44 | `i2c_tx_fifo_ctrl` | `wm` | [7:4] | rw | 0x0 | TX watermark. TX: the level at or below which the watermark flag and the DMA request are active. RX: the level at or above which they are active. | `apb_i2c.sv:278-282,399-400` |
| 0x48 | `i2c_rx_fifo_ctrl` | `en` | [0] | rw | 0x0 | RX FIFO enable. Selects the 8-byte RX FIFO instead of the single-byte register path. | `apb_i2c.sv:283-287,401-402` |
| 0x48 | `i2c_rx_fifo_ctrl` | `flush` | [1] | rwi | 0x0 | RX FIFO flush. Writing 1 empties the FIFO and resets its pointers; the bit reads 0. | `apb_i2c.sv:283-287,401-402` |
| 0x48 | `i2c_rx_fifo_ctrl` | `dma` | [2] | rw | 0x0 | RX DMA enable. Lets the FIFO drive the DMA request when en and the core enable are 1. | `apb_i2c.sv:283-287,401-402` |
| 0x48 | `i2c_rx_fifo_ctrl` | `wm` | [7:4] | rw | 0x0 | RX watermark. TX: the level at or below which the watermark flag and the DMA request are active. RX: the level at or above which they are active. | `apb_i2c.sv:283-287,401-402` |
| 0x4C | `i2c_fifo_status` | `tx_count` | [3:0] | ro | 0x0 | TX FIFO count. Number of bytes in the TX FIFO. | `apb_i2c.sv:487-499` |
| 0x4C | `i2c_fifo_status` | `tx_empty` | [4] | ro | 0x1 | TX FIFO empty. The TX FIFO holds no byte. | `apb_i2c.sv:487-499` |
| 0x4C | `i2c_fifo_status` | `tx_full` | [5] | ro | 0x0 | TX FIFO full. The TX FIFO holds 8 bytes. | `apb_i2c.sv:487-499` |
| 0x4C | `i2c_fifo_status` | `tx_wm` | [6] | ro | 0x0 | TX watermark. The TX count is at or below the watermark and the FIFO is enabled. | `apb_i2c.sv:487-499` |
| 0x4C | `i2c_fifo_status` | `rx_count` | [11:8] | ro | 0x0 | RX FIFO count. Number of bytes in the RX FIFO. | `apb_i2c.sv:487-499` |
| 0x4C | `i2c_fifo_status` | `rx_empty` | [12] | ro | 0x1 | RX FIFO empty. The RX FIFO holds no byte. | `apb_i2c.sv:487-499` |
| 0x4C | `i2c_fifo_status` | `rx_full` | [13] | ro | 0x0 | RX FIFO full. The RX FIFO holds 8 bytes; further master bytes are dropped. | `apb_i2c.sv:487-499` |
| 0x4C | `i2c_fifo_status` | `rx_wm` | [14] | ro | 0x0 | RX watermark. The RX count is at or above the watermark and the FIFO is enabled. | `apb_i2c.sv:487-499` |
| 0x50 | `i2c_clks` | `count` | [31:0] | ro | 0x0 | Free-running counter. Increments every register clock cycle, runs without the core enable and wraps. | `apb_i2c.sv:218-224,375-376` |

Reserved bits: STATUS [4:2] read 0 (`apb_i2c.sv:848`); the CTRL bits [3:0] are stored and read back but used nowhere (`apb_i2c.sv:253-255`, no reader). PSLVERR is tied to 0 and PREADY to 1 (`apb_i2c.sv:867-868`): an access to an unmapped offset reads 0 and a write has no effect. The map has no version register.

## 7. Software sequence (basic configuration)

Derived from the RTL; every value is an inference of the decode in the cited lines.

| Step | Action | Register / offset | Value | Wait or condition | Purpose | Evidence |
|---|---|---|---|---|---|---|
| 1 | write | `i2c_pre` (0x00) | prescale, SCL = clock / (4 x (value + 1)) (inference) | none | Legacy bit timing; skip when `timing_en` is used | `apb_i2c.sv:249` |
| 2 | write | `i2c_tlow` .. `i2c_tsp` (0x18-0x34) | timing counts, cycles minus one | none | Only for programmable timing mode | `apb_i2c.sv:258-273` |
| 3 | write | `i2c_ctrl` (0x04) | 0xC0 (EN, IEN), plus 0x20 for `timing_en` | none | Enable the core and the interrupt; `ufm` (bit 4) may be set only while EN = 0 | `apb_i2c.sv:251-255` |
| 4 | write (optional) | `i2c_tx_fifo_ctrl` (0x44), `i2c_rx_fifo_ctrl` (0x48) | EN = 1, watermark, DMA | none | Select the 8-byte FIFOs | `apb_i2c.sv:278-287` |
| 5 | write (slave only) | `i2c_slave_addr` (0x38), `i2c_slave_ctrl` (0x3C) | own address, EN | none | Enable the slave controller | `apb_i2c.sv:274-277` |
| 6 | write | `i2c_tx` (0x10) | address byte (address << 1, bit 0 = R/W) | none | First byte of a master transfer | `apb_i2c.sv:256` |
| 7 | write | `i2c_cmd` (0x14) | 0x90 (STA, WR) | wait irq or `tip` = 0 in `i2c_status` (0x0C) | START and address byte | `apb_i2c.sv:301-312` |
| 8 | read | `i2c_status` (0x0C) | bit 7 `rxack` must be 0 | none | Check the address acknowledge | `apb_i2c.sv:845` |
| 9 | per data byte: write `i2c_tx`, write `i2c_cmd` | 0x10, 0x14 | byte; 0x11 (WR + IACK), 0x51 for the last byte (WR, STO, IACK) | wait irq or `tip` = 0 after **every** byte | One command per byte; the command bits clear at completion | `apb_i2c.sv:316-321` |
| 10 | read transfer: write `i2c_cmd`; read `i2c_rx` (0x08) | 0x14, 0x08 | 0x21 (RD + IACK), 0x69 for the last byte (RD, STO, ACK = NACK, IACK) | wait irq per byte | One command per received byte; `ack` = 1 means NACK | `apb_i2c.sv:383-388` |

## 8. Requirement and modification analysis

### 8.1 Requirement

**Question of the user, answered from the source.** The design does require a write of the command bit for every byte. Evidence: facts 1 to 5 of section 4. With the TX and RX FIFOs and the DMA enabled the situation is the same, and SCL stays low between the bytes while software prepares the next command. A commercial controller removes the per-byte command (general knowledge, **not verified in this run**: a command or data FIFO whose entries carry the read/write, START and STOP flags in the style of the Synopsys DesignWare APB I2C; a byte count with automatic end in the style of the STMicroelectronics I2C NBYTES and AUTOEND fields; a TX FIFO with START and STOP flag bits in the style of the Xilinx AXI IIC).

**Requested behavior (REQ-1).** After one command write the master shall transfer a programmed number of bytes without further command writes, take bytes from the TX FIFO or deliver them into the RX FIFO, acknowledge every read byte except the last, end with a STOP when requested, raise one interrupt at the end, and stall on an empty TX FIFO or a full RX FIFO instead of losing data.

**Preserved behavior (REQ-2).** Every existing register, field, offset, access type and reset value stays; with the new register at its reset value the master, the slave, the UFm controller, the FIFOs and the DMA behave bit-exactly as in the baseline, and the legacy software sequence of section 7 is unchanged.

**Additional simple features proposed by the analyst (REQ-3, REQ-4; each is optional at the gate).**

| Item | Proposal | Why a commercial controller has it | Cost |
|---|---|---|---|
| REQ-3 (A2) | Two sticky status flags, ADDR_NACK and DATA_NACK, in the reserved bits STATUS [4:3], cleared by IACK or by a START command | The cause of a failed transfer (device absent or data refused) is a standard status of commercial controllers (general knowledge: the abort-source register of the DesignWare I2C); today only the last-byte `rxack` is visible and it is overwritten by the next byte | About 14 lines, no new register |
| REQ-4 (A3) | On a NACK during a burst, abort the burst, and send a STOP when STO was requested | A burst must not leave the bus owned with SCL low after a failed byte; commercial controllers generate the STOP on abort (general knowledge) | About 8 lines |
| Considered and not proposed now | SCL-low timeout (SMBus), bus-clear by nine SCL pulses, a split interrupt status register with masks, a software reset bit | Useful, but each needs a change in the bit controller, a new register block, or both: more than the minimal-change goal allows | none |

**Refinements from the study of commercial MCU controllers (REQ-5, REQ-6; plan version 2).** STMicroelectronics (NBYTES, AUTOEND, RELOAD), Synopsys DesignWare (command FIFO, abort flush), NXP LPI2C (command FIFO) and Xilinx AXI IIC (START and STOP flags in the TX FIFO) all remove the per-byte command; sources and comparison are in the chat answer of 2026-11-18 (web summaries, databooks not read).

| Item | Proposal | Why |
|---|---|---|
| REQ-5 (A4) | The last byte of a read burst is not acknowledged when STO is set in the command **or** the `ack` bit of CMD is 1; otherwise it is acknowledged. All other read bytes are acknowledged | Chaining two read bursts (the RELOAD case of ST, more than 255 bytes) needs an acknowledged last byte; a read followed by a repeated START needs a NACK |
| REQ-6 (A5) | On a burst abort by NACK the TX FIFO is flushed (when enabled) | Unsent bytes would otherwise be sent by the next transfer; DesignWare flushes the TX FIFO on abort |

**Corrective items (RSC-123).** Each confirmed defect of 8.9 becomes its own item with its own approval and tests; none is applied unless you confirm it. The proposed fixes keep the data policy and only add reporting in reserved bits:

| Item | Defect | Proposed fix | Software impact |
|---|---|---|---|
| C1 | BUG-001: a master byte dropped on a full RX FIFO | Sticky `rx_ovf` in FIFO_STATUS [15], set at the dropped push and cleared by IACK or the RX flush; one interrupt pulse; the byte is still dropped as before | Existing software sees the same data; reads of the reserved bit change only after an overrun |
| C2 | BUG-002: a TX write to a full FIFO dropped silently | Sticky `tx_ovf` in FIFO_STATUS [7], cleared by IACK or the TX flush; no interrupt | Same |
| C3 | BUG-003: a WR command on an empty TX FIFO ignored as a whole | Sticky `cmd_err` in STATUS [2], one interrupt pulse; the command is still ignored as before | Same |
| C4 | BUG-004: FIXME comment | None proposed: reject, because only a comment in a second file would change | None |

### 8.2 Mapping to the RTL

| Requirement item | Module | Code region | Why this location | Evidence |
|---|---|---|---|---|
| REQ-1 burst length and start | `apb_i2c` | new register `REG_BURST` (0x54) in the register define list, the write decoder and the read decoder; one counter `r_burst_left` loaded when a WR or RD command is accepted | The command acceptance and the register file are already here; the byte controller needs no change | `apb_i2c.sv:22-42,248-290,301-312,324-380` |
| REQ-1 keep the command active | `apb_i2c` | `r_cmd` update: at `s_done`, keep RD and WR and clear STA while more bytes remain and no NACK occurred | `r_cmd` is the held command that the byte controller already re-evaluates (`go`) | `apb_i2c.sv:313-321`, `i2c_master_byte_ctrl.sv:181` |
| REQ-1 read acknowledge and STOP | `apb_i2c` (instance inputs) | `byte_controller` inputs `.ack_in`, `.stop`, `.read`, `.write` | The byte controller samples `ack_in` and `stop` at the end of the byte and `go` at idle, so gating them at the instance is enough | `apb_i2c.sv:692-696`, `i2c_master_byte_ctrl.sv:181,305,311` |
| REQ-1 stall on empty TX FIFO or full RX FIFO | `apb_i2c` | the same instance gating; flags `tx_fifo_empty` and `rx_fifo_full` already exist | Data are protected without new FIFO logic | `apb_i2c.sv:403-406` |
| REQ-1 one interrupt at the end | `apb_i2c` | `irq_flag` set term `s_done` replaced by a qualified term; `master_owner` clear term likewise | A per-byte interrupt would defeat the burst; the slave must stay paused until the end | `apb_i2c.sv:617-630,829-831` |
| F-1 fix, burst status | `apb_i2c` | `apb_i2c.sv:126,215,335,352-363,420-422,582,602,634,647` | `burst_ack_wr`: a CMD write without START, STOP, RD and WR bits keeps the running burst and changes only ACK and IACK; `i2c_burst` [16] `run` and [17] `abort` (sticky, cleared by IACK or a new burst) |
| REQ-3 NACK flags | `apb_i2c` | two flags next to `al`; STATUS bits [3] and [4] | `al` and `rxack` are handled in the same block and STATUS [4:2] are reserved | `apb_i2c.sv:814-833,845-850` |
| REQ-4 abort and auto-STOP | `apb_i2c` | the `r_cmd` and counter logic of REQ-1 | The abort decision uses `s_irxack` at `s_done`, available in the same place | `apb_i2c.sv:699,316-321` |
| REQ-5 last-byte acknowledge | `apb_i2c` | `.ack_in` of the byte controller | `ack_in` is sampled at the end of a read byte | `apb_i2c.sv:696`, `i2c_master_byte_ctrl.sv:305` |
| REQ-6 flush on abort | `apb_i2c` | `tx_fifo_flush` wire gets one more term | The flush wire already resets pointers, count and the DMA state | `apb_i2c.sv:399-400,528-533,442` |
| C1 RX overrun flag | `apb_i2c` | flag next to `rx_fifo_push`; FIFO_STATUS [15]; interrupt term | The drop happens in this expression | `apb_i2c.sv:419-421,499,829-831` |
| C2 TX overflow flag | `apb_i2c` | flag next to `tx_fifo_push`; FIFO_STATUS [7] | The drop happens in this expression | `apb_i2c.sv:415,494` |
| C3 rejected command flag | `apb_i2c` | flag at the CMD write decode; STATUS [2]; interrupt term | `master_cmd_blocked` decides the rejection | `apb_i2c.sv:301-312,503,848` |

### 8.3 Strategies (at most three, ranked, one recommended)

| Strategy | Functional coverage | RTL change size | Software-flow impact | New module | Interface and compatibility | Risk |
|---|---|---|---|---|---|---|
| A (recommended): burst register with automatic continuation | Write and read bursts of 1 to 255 bytes, automatic acknowledge and NACK, automatic STOP, one interrupt, stall instead of loss; works with the existing FIFOs and the existing DMA | About 75 added and 8 changed code lines in `apb_i2c.sv` only (burst, NACK flags, REQ-5, REQ-6) | **Legacy sequence unchanged** (the new register resets to 0 = one byte per command); a new optional burst sequence is added | none | No port change; one new register at a free offset; STATUS reserved bits used | Medium: command-hold timing, stall conditions and the abort path need directed tests (8.10) |
| B: continue writes while the TX FIFO is not empty (one CTRL bit, no count) | Write bursts only; the end is the empty FIFO, so no automatic STOP and no read burst; an underrun silently ends the burst | About 25 lines | New CTRL bit (CTRL [3:0] are free) | none | Compatible | Low size but low value: reads still need a command per byte, and STOP still needs a software write at the right moment |
| C: per-entry command flags in the FIFOs (DesignWare / Xilinx style) | Closest to commercial controllers; read and write, START, STOP per entry | 120 lines or more; TX FIFO width 8 to 10 bits, new command sequencer, RX flow redefined | New software model for the FIFO registers | Likely none, but the FIFO block is rewritten in part | The TX and RX register semantics change | High; conflicts with RSC-002 and RSC-040 (a redesign of the FIFO path) |

### 8.4 Affected files

| Module | File | Code region | Proposed change | Reason |
|---|---|---|---|---|
| `apb_i2c` | `apb_i2c.sv` | header comment (lines 13-18) | One evolution-history row (version 0.4, 2026-11-18) | The file keeps a change history |
| `apb_i2c` | `apb_i2c.sv` | define list (line 42) | `` `define REG_BURST 5'h15 //BASEADDR+0x54 `` | New register address |
| `apb_i2c` | `apb_i2c.sv` | declarations (lines 78-116) | `r_burst`, `r_burst_left`, `r_addr_nack`, `r_data_nack`, `r_addr_phase` and a few wires | Burst state and flags |
| `apb_i2c` | `apb_i2c.sv` | register write block (lines 226-292) | `r_burst` reset and write case `REG_BURST` | New register |
| `apb_i2c` | `apb_i2c.sv` | `r_cmd` block (lines 297-322) | In the `s_done` clear term keep RD, WR and STO while a burst continues; on a NACK abort with STO set, load a STOP-only command | Hold the command for the next byte and generate the auto-STOP |
| `apb_i2c` | `apb_i2c.sv` | read mux (lines 324-380) | New case `REG_BURST` returning `{16'h0, r_burst_left, r_burst}` | Read-back and bytes left |
| `apb_i2c` | `apb_i2c.sv` | TX and RX FIFO control wires (lines 399-422, 494, 499) | REQ-6: one more term in `tx_fifo_flush`; C1 and C2: overflow flags set at the dropped push, FIFO_STATUS [7] and [15] | Flush on abort; overflow reporting |
| `apb_i2c` | `apb_i2c.sv` | `master_owner` (lines 617-630), `byte_controller` instance (lines 692-696), `irq_flag` (lines 829-831), status assign (lines 845-848) | Qualify the end terms; gate `.stop`, `.read`, `.write`, `.ack_in`; qualify the interrupt; drive STATUS [3] and [4] | Burst semantics |
| all other modules | none | none | none | Byte, bit, slave, UFm, filter, DMA CDC, misc and wrapper need no change |

### 8.5 Style profile

| Convention | Current RTL evidence | Rule applied to the change |
|---|---|---|
| Module and file naming | one module per file, snake case file names equal to the module (`apb_i2c.sv:44`); wrapper uses the `m_legacy_i2c_` prefix | keep; no new file |
| Signal naming | registers `r_<name>`, wires `s_<name>` or plain, localparams upper case (`apb_i2c.sv:76-102,204-206`); register addresses are `` `define REG_<NAME> `` with the offset in a comment (`apb_i2c.sv:22-42`) | new registers `r_burst`, `r_burst_left`; new wires `s_burst_*`; `` `define REG_BURST `` |
| Reset and clock enable | `always_ff @(posedge HCLK, negedge HRESETn)` with `if (!HRESETn)` first, non-blocking assignments, no delays (`apb_i2c.sv:226-228`, `297-300`) | keep |
| FSM encoding and comments | the DMA FSM uses three localparams and a separate next-state block (`apb_i2c.sv:204-206,440-472`); comments are `//` lines above the block describing the behavior | no new FSM; one `//` comment block per new item in precise English |
| Header and indentation | ETH licence header and an "Evolution History" table (`apb_i2c.sv:3-18`); four-space indentation; `begin` on its own line after `always_ff` | add one history row; keep indentation and `begin` placement |

Format change requested by the user: none.

### 8.6 Minimal-change rationale

1. The per-byte command exists because `r_cmd` clears at `s_done`. Keeping the command through the burst reuses the byte controller exactly as it is: its `go` re-arms one cycle after `cmd_ack` (`i2c_master_byte_ctrl.sv:181`) with `ld` and `din` valid because the TX FIFO pointer moves in the `cmd_ack` cycle (`apb_i2c.sv:416-418,538-539`). No byte-controller or bit-controller edit is needed.
2. The acknowledge value and the STOP request are sampled at the end of a byte, so gating `.ack_in` and `.stop` at the instance gives the automatic NACK on the last read byte and a STOP only on the last byte. `.stop` is also masked while a byte is stalled, otherwise the idle state of the byte controller would send a STOP instead of waiting (`i2c_master_byte_ctrl.sv:231-253`).
3. Stalling instead of failing uses the flags that exist (`tx_fifo_empty`, `rx_fifo_full`), so the FIFO block is untouched. A stalled burst holds SCL low, which is legal.
4. **Unchanged on purpose:** the FIFO logic (`apb_i2c.sv:397-422,520-611`), the DMA state machines (`apb_i2c.sv:429-486`) and the DMA CDC, the slave and UFm paths, the timing and filter logic, the pad multiplexer, and every existing register. The burst applies only to the open-drain master (`s_master_en`) and only when the matching FIFO is enabled; UFm and the slave are excluded.
4a. REQ-5 and REQ-6 are one expression and one wire term. The corrective items C1 to C3 add flags in reserved bits only; the dropping behavior that software may depend on is not changed, so no existing sequence can break (RSC-123: separate items, separate tests).
5. A CMD write with a START, STOP, RD or WR bit while a burst runs ends the burst; a CMD write without those four bits (interrupt acknowledge, ACK control) keeps the burst running and changes only ACK and the acknowledge (plan version 3, finding F-1). The abort sends the requested STOP; without STO the bus stays with SCL low, like a legacy command sequence.

### 8.7 CSR delta

| Register | Baseline state | New state | Offset | Free-range evidence | Policy | Approval |
|---|---|---|---|---|---|---|
| `i2c_burst` | absent | [7:0] `bytes` rw, reset 0; [15:8] `left` ro, reset 0; [16] `run` ro (burst running); [17] `abort` ro (burst aborted by a NACK, cleared by IACK or the next burst) — plan version 3 | 0x54 | highest used index `REG_CLKS` = 5'h14 (0x50), `apb_i2c.sv:42`; index 5'h15 is decoded nowhere (`apb_i2c.sv:248-290,326-379`); 4-byte aligned | added-free | requested at the gate |
| `i2c_fifo_status` | bits [7] and [15] reserved, read 0 (`apb_i2c.sv:494,499`) | bit [7] `tx_ovf` ro, bit [15] `rx_ovf` ro (items C2 and C1) | 0x4C | existing fields keep their positions and types (RSC-132) | added-free (reserved bits) | requested at the gate, per item |
| `i2c_status` | bits [4:2] reserved, read 0 (`apb_i2c.sv:848`) | bit [2] `cmd_err` ro (item C3), bit [3] `addr_nack` ro, bit [4] `data_nack` ro | 0x0C | existing fields keep their bit positions and access types (RSC-132) | added-free (reserved bits) | requested at the gate (REQ-3 optional) |
| all other registers | unchanged | unchanged | n/a | n/a | unchanged | n/a |

Version register: the map has none (offset 0x0 is `i2c_pre`), so RSC-134 cannot be applied; the decision is in 8.11 (item D3). The modified description is `work\regs.json`; its workbook is written after the decision.

### 8.8 Software-sequence delta

Section 7 is **unchanged**: with `i2c_burst` = 0 the master, the status bits and the interrupt follow the baseline. New optional sequence for a write burst of N bytes (N includes the address byte):

| Step | Action | Register | Value | Wait | Purpose |
|---|---|---|---|---|---|
| 1 | write | `i2c_tx_fifo_ctrl` (0x44) | EN = 1 (optionally DMA = 1) | none | The write burst takes its bytes from the TX FIFO |
| 2 | write | `i2c_tx` (0x10) | address byte, then data bytes (at most 8 queued; further bytes are written when `tx_wm` or the DMA asks) | none | Fill the FIFO |
| 3 | write | `i2c_burst` (0x54) | N | none | Burst length |
| 4 | write | `i2c_cmd` (0x14) | 0xD1 = STA, STO, WR, IACK (STO is the automatic end) | one interrupt at the end | Starts the burst; no further command write |
| 5 | read | `i2c_status` (0x0C), `i2c_burst` (0x54) | `addr_nack`, `data_nack`, `left` | after the interrupt | Success when both flags are 0 and `left` is 0 |

Write then read (register read), three commands, one interrupt each: (1) TX FIFO = [address write, register], `i2c_burst` = 2, `i2c_cmd` = STA + WR; (2) TX FIFO = [address read], `i2c_burst` = 1, `i2c_cmd` = STA + WR (repeated START); (3) RX FIFO enabled, `i2c_burst` = M, `i2c_cmd` = RD + STO. More than 255 bytes: consecutive bursts, the last one with STO; with REQ-5 a read burst without STO and with `ack` = 0 ends with an acknowledged byte so the next burst continues the same read. Flags are cleared with IACK; `left` shows the unsent bytes after an abort and the TX FIFO is already flushed (REQ-6).

Read burst: enable the RX FIFO, write `i2c_burst` = N, write `i2c_cmd` = 0x61 (STO, RD, IACK) after the address phase (`STA | WR` with the read address in the legacy way, or a burst of 1); the hardware acknowledges every byte but the last, sends the STOP and raises one interrupt; software drains `i2c_rx` (or the DMA does).

### 8.9 Pre-existing defects

| ID | RTL evidence | Observed behavior | Required behavior | Evidence | Status | Decision date |
|---|---|---|---|---|---|---|
| BUG-001 | `apb_i2c.sv:419-421` | In master mode with the RX FIFO full, a completed read byte is not pushed and is lost silently: no flag, no interrupt, no stall | A byte must not be lost silently; report an overrun or stall the master | Source reading: `rx_fifo_push` requires `!rx_fifo_full` and nothing else observes the drop | CONFIRMED | 2026-11-18 |
| BUG-002 | `apb_i2c.sv:415` | A TX write to a full TX FIFO is dropped silently while `r_tx` still updates; `PSLVERR` is tied to 0 | The write must be flagged or rejected | Source reading | CONFIRMED | 2026-11-18 |
| BUG-003 | `apb_i2c.sv:301-312,503` | With the TX FIFO enabled and empty, a CMD write with WR set is ignored **as a whole**: its STA, STO and RD bits are dropped as well and nothing reports it | A write command on an empty FIFO should be reported; the other bits should survive or the command should be flagged | Source reading: the blocked branch keeps only ACK and IACK | CONFIRMED | 2026-11-18 |
| BUG-004 | `i2c_master_bit_ctrl.sv:636-639` | A comment "FIXME ANTONIO CHECK" marks `scl_o` and `sda_o` tied to 0 | Remove the open question or document it | Source reading; no functional effect found | REJECTED | 2026-11-18 |

Decisions of 2026-11-18: BUG-001 to BUG-003 CONFIRMED as corrective items C1 to C3 (implemented, see 9.1); BUG-004 REJECTED (a comment only; the user accepted the recommendation).
None of these is fixed by this plan. A confirmed defect becomes its own corrective item with its own approval and tests (RSC-123). The burst feature does not depend on them: it stalls on a full RX FIFO and an empty TX FIFO, so BUG-001 cannot occur inside a burst.

### 8.10 Test plan

Tests live in `C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C\verification\` (outside the RTL tree). Bench: APB master model, I2C slave model with programmable ACK/NACK and stretching, pad wired-AND model. Each bench prints `TB_RESULT: PASS <name>` or `TB_RESULT: FAIL <name>`. Expected values come from the register description of section 6, the approved requirement, or the observed baseline behavior, never from the modified RTL.

| Test | Kind | What it checks | Requirement item | Expected on baseline | Expected on modified | Source of the expected value |
|---|---|---|---|---|---|---|
| `tb_reset_regs` | basic | Reset values and read-back of all 21 baseline registers | REQ-2 | pass | pass | section 6 and `baseline_regs.json` |
| `tb_legacy_write` | basic | Per-byte write: STA+WR address, WR data bytes, one interrupt per byte, RXACK, STOP; BURST left at 0 | REQ-2 | pass | pass | section 7, baseline behavior |
| `tb_legacy_read` | basic | Per-byte read with ACK and with NACK + STO on the last byte | REQ-2 | pass | pass | section 7, baseline behavior |
| `tb_legacy_fifo` | basic | TX and RX FIFOs with one command per byte, watermark interrupt, flush | REQ-2 | pass | pass | baseline behavior |
| `tb_slave_dual` | basic | Slave receive and transmit in single-role and dual-role modes, no self-address recognition | REQ-2 | pass | pass | baseline behavior |
| `tb_ufm_write` | basic | UFm write byte and STOP | REQ-2 | pass | pass | baseline behavior |
| `tb_burst_write` | feature | N = 4 write burst from the TX FIFO: address plus 3 data bytes after one CMD write; bytes on the bus in order; one interrupt; STOP after the last byte; `left` counts 4 to 0 | REQ-1 | fail | pass | approved requirement |
| `tb_burst_read` | feature | N = 4 read burst into the RX FIFO: ACK on bytes 1 to 3, NACK on byte 4, STOP, 4 bytes in the FIFO in order, one interrupt | REQ-1 | fail | pass | approved requirement; I2C protocol rule for the last read byte |
| `tb_burst_stall_tx` | feature | Write burst of 3 bytes with one byte queued: SCL stays low and no STOP is sent until the next bytes are pushed, then the burst completes with no loss or duplicate | REQ-1 | fail | pass | approved requirement |
| `tb_burst_stall_rx` | feature | Read burst of 10 bytes with an 8-byte FIFO and delayed draining: the master pauses, no byte is lost | REQ-1 | fail | pass | approved requirement |
| `tb_burst_nack_abort` | feature | Slave NACKs data byte 2 of 4: burst aborts, STOP is sent when STO was set, `data_nack` = 1, `addr_nack` = 0, `left` = 2, one interrupt | REQ-3, REQ-4 | fail | pass | approved requirement |
| `tb_burst_addr_nack` | feature | No slave answers the address: `addr_nack` = 1, STOP, `left` = N - 1; flags clear on IACK and on a START command | REQ-3, REQ-4 | fail | pass | approved requirement |
| `tb_burst_misc` | feature | Burst ignored with the matching FIFO disabled and in UFm; `i2c_burst` read-back and read-only `left`; a CMD write during a burst ends it; DMA-fed write burst | REQ-1 | fail | pass | approved requirement |
| `tb_burst_ack_rule` | feature | Last byte of a read burst: NACK with STO, NACK with ack = 1 and no STO, ACK otherwise; two chained 4-byte read bursts read 8 bytes with one NACK at the end | REQ-5 | fail | pass | approved requirement; I2C protocol rule |
| `tb_abort_flush` | feature | After a NACK abort the TX FIFO is empty (flushed) and the next burst sends only its own bytes | REQ-6 | fail | pass | approved requirement |
| `tb_fix_rx_ovf` | feature | Legacy RX FIFO full: the byte is dropped as in the baseline, rx_ovf sets, one interrupt, clear by IACK and by flush | C1 | fail | pass | approved corrective item |
| `tb_fix_tx_ovf` | feature | TX write to a full FIFO: byte dropped as in the baseline, tx_ovf sets, clear by IACK and flush, no interrupt | C2 | fail | pass | approved corrective item |
| `tb_fix_cmd_err` | feature | WR command with an empty TX FIFO: ignored as in the baseline, cmd_err sets, one interrupt, clear by IACK and by the next accepted write command | C3 | fail | pass | approved corrective item |

Validation commands (run at step 9 after approval, with the Python path of this run): `vlsit_ip_verify.py tools`; `vlsit_ip_verify.py lint-diff --baseline work\snapshot_baseline --modified logical --top m_legacy_i2c_wrap --out-dir verification\logs`; `vlsit_ip_verify.py matrix --baseline work\snapshot_baseline --modified logical --tests verification\tests.json --out-dir verification\logs`; `vlsit_rtl_change_metrics.py compare work\snapshot_baseline logical`. The folder `logical\emacs\` is a pre-existing copy and is excluded from the lint top and from the percentage by the user's instruction. If no lint or simulation tool is installed, the checks are reported NOT RUN and nothing is installed without your agreement.

### 8.11 Budget and approval

| Item | Value |
|---|---|
| Change budget | 6 % of the baseline RTL code lines as the ceiling; about 111 changed code lines are planned (burst feature about 83, corrective items about 28; see the figure below) |
| Baseline RTL code lines | 2427 |
| Maximum files changed | 1 (`apb_i2c.sv`) |
| New modules | none (no existing module needs a replacement; `apb_i2c` hosts the change, RSC-222) |
| Register policy | existing registers unchanged; `i2c_burst` at the free offset 0x54; STATUS reserved bits [4:3] used |

Budget figure: the planned edits are about 111 changed code lines in one file, which is 4.6 % of the 2427 baseline lines; the budget is set to 6 % (145 lines) as the ceiling. A larger change returns to this gate (RSC-048).

**Decisions requested at this gate (besides the plan itself):**

- **D1.** Include REQ-3 (sticky ADDR_NACK / DATA_NACK flags in STATUS [4:3])? Recommended: yes.
- **D2.** Include REQ-4 (burst abort on NACK with automatic STOP when STO was requested)? Recommended: yes.
- **D3.** CSR workbook: `vlsit_csr_tool.py` rejects every map without a version register at 0x0 (rule R-067), and 0x0 is `i2c_pre` here. Options: (a) write the workbook with a local copy of the tool in `work\` that skips only the R-067 check and record the deviation in the report (recommended, the installed skill is not edited); (b) skip the workbook and keep the JSON description only; (c) another decision of yours. RSC-134 (version increment) cannot apply, because the map has no version register.
- **D4.** Author name for the new evolution-history row of `apb_i2c.sv` (the existing rows name "Phuong Le").
- **D5.** Defects: confirm or reject each of BUG-001, BUG-002, BUG-003 as the corrective items C1, C2, C3 of 8.1 (recommended: confirm all three) and BUG-004 (recommended: reject; give your reason).
- **D6.** Include REQ-5 (last read byte NACK when STO or `ack` = 1, otherwise ACK)? Recommended: yes.
- **D7.** Include REQ-6 (flush the TX FIFO on a burst abort)? Recommended: yes.
- **D8.** Accept the budget of 6 % (about 145 code lines) for the whole change, or ask me to drop items to stay near the earlier 3 %?

Do you approve plan version 3, including the listed RTL files, the defect decisions, the proposed behavior, the tests and the validation commands? Reply APPROVE, REVISE, or STOP.

## 9. Implementation results

Approval: the user approved plan version 2 with decisions D1 to D8 as recommended on 2026-11-18; later on 2026-11-18 the user approved plan version 3 (fix of finding F-1 and two burst status bits, `run` and `abort`, in `i2c_burst`) (D1 yes, D2 yes, D3 option a, D4 not specified: the history row names "Claude", D5 confirm C1 to C3 and reject C4, D6 yes, D7 yes, D8 budget 6 %).

### 9.1 Traceability and changed files

All edits are in `logical\apb_i2c.sv` (line numbers of the modified file); no other file and no module changed.

| Requirement item | Module | `file:line` | Summary of the change |
|---|---|---|---|
| History row | `apb_i2c` | `apb_i2c.sv:19` | Version 0.4 row (author "Claude") |
| REQ-1 register | `apb_i2c` | `apb_i2c.sv:44,273,317-318,415-416` | `` `define REG_BURST `` (0x54), reset and write of `r_burst`, read of `{r_burst_left, r_burst}` |
| REQ-1 state | `apb_i2c` | `apb_i2c.sv:120-132,205-217,563-615` | Burst and flag registers, wires, burst start, abort, continue and stall expressions, counter block |
| REQ-1 command hold | `apb_i2c` | `apb_i2c.sv:346-352` | `r_cmd` keeps RD, WR, STO and ACK while a burst continues; on an abort with STO only the STOP is issued |
| REQ-1, REQ-5 byte controller inputs | `apb_i2c` | `apb_i2c.sv:821-825` | `.stop`, `.read`, `.write` gated; `.ack_in` acknowledges every read byte except the last, which is not acknowledged when STO or ACK is set |
| REQ-1 one interrupt, owner | `apb_i2c` | `apb_i2c.sv:756,958-960` | `s_done_irq` replaces `s_done` in the interrupt flag and in the `master_owner` clear |
| REQ-3 NACK flags | `apb_i2c` | `apb_i2c.sv:616-647,977-979` | Sticky `addr_nack` and `data_nack` in STATUS [3] and [4] |
| REQ-4 abort and STOP | `apb_i2c` | `apb_i2c.sv:346-349,563-585` | Abort when a write byte is not acknowledged and bytes remain; requested STOP is sent |
| REQ-6 flush on abort | `apb_i2c` | `apb_i2c.sv:439-443,578` | `tx_fifo_flush` = APB flush or burst abort |
| C1 RX overrun | `apb_i2c` | `apb_i2c.sv:542,611-614,958-960` | `rx_ovf` in FIFO_STATUS [15], interrupt pulse |
| C2 TX overflow | `apb_i2c` | `apb_i2c.sv:537,611-613` | `tx_ovf` in FIFO_STATUS [7] |
| C3 rejected command | `apb_i2c` | `apb_i2c.sv:608-610,977-979` | `cmd_err` in STATUS [2], interrupt pulse |

### 9.2 Change metrics

| Metric | Value |
|---|---|
| Baseline RTL code lines | 2469 (snapshot of the whole logical tree, including the 42 code lines of the excluded copy `emacs\m_legacy_i2c_wrap.sv`); 2427 without that copy |
| Added code lines | 127 |
| Deleted code lines | 14 |
| Change percentage | 5.71 % (tool value, denominator 2469 including the excluded copy); 5.81 % with the denominator 2427. Within the approved budget of 6 % (about 145 lines); the plan estimated about 111 lines, the result is 141 changed lines |
| Changed files | `apb_i2c.sv` |
| New modules | none |

### 9.3 Checks

| Check | Command | Result | Log |
|---|---|---|---|
| Lint, diagnostics added by the change | `vlsit_ip_verify.py --tool-dir C:\Tools\oss-cad-suite\bin lint-diff --baseline work\lint_baseline --modified work\lint_modified --top m_legacy_i2c_wrap --tool verilator --out-dir verification\logs` (the two folders are copies of the ten main-directory files; `emacs\` excluded) | PASS: baseline 43 diagnostics, modified 43, new 0, removed 0 | `verification\logs` |
| Tests, baseline and modified | `vlsit_ip_verify.py --tool-dir C:\\Tools\\oss-cad-suite\\bin matrix --baseline verification\\sim_baseline --modified verification\\sim_modified --tests verification\\tests.json --out-dir verification\\logs\\matrix --tool iverilog` (PATH must also contain `C:\\Tools\\oss-cad-suite\\lib`) | **PASS: 28 tests, 0 expectations not met** (12 basic pass on both trees; 16 feature fail on the baseline and pass on the modified RTL) | `verification\\logs\\matrix` |
| Tests on a second simulator (Verilator, real RTL) | `verification\run_verilator.sh` (Verilator 5.053 `--binary --timing`, link flags `-CFLAGS -D_GLIBCXX_USE_CXX11_ABI=0` taken from `016_CAN_Controller\verification\sys\build_sys.sh`); baseline = `work\lint_baseline`, modified = `work\lint_modified`, the real RTL without the Icarus-only casts | **PASS: 28 tests.** The 12 basic tests pass on both trees with the same check counts as Icarus; the 16 feature tests fail on the baseline and pass on the modified RTL with the same pass and fail counts as Icarus; the FAIL counts on the baseline equal those of the Icarus matrix for every feature test, including the three dual-role burst tests (1, 3 and 2 FAIL). The tool `vlsit_ip_verify.py matrix` was not used for this run because it does not pass the ABI flag | `verification\logs\verilator\summary.txt` |
| System-level simulation of the wrapper, the DMA CDC and the misc block (Verilator, real RTL in `logical\`, modified only) | `sh verification/sys/run_sys.sh verification/sys/list.txt coverage` and `sh verification/sys/mut/run_mut.sh` (testbench `verification\sys\tb_sys.sv`; DMA clock 15, 137 and 385 MHz against the 100 MHz I2C clock) | **PASS: 49 configurations, 766 checks, 0 failures** (end-to-end run of 2026-11-19; the logs were deleted afterwards at the owner's request, `run_robust.py` in `verification/sys` regenerates them), including five combined scenarios (one covers 25 features in one run); line coverage 98.3 % (the lines left are unreachable FSM `default:` branches); 21 of 22 hand-made mutants detected, the 22nd proved equivalent; 48 features, 69 register fields, 25 wrapper ports, the 80 sections of the I2C specification UM10204 (22 implemented features with tests, the others classified) and 61 statements of the RTL authors' headers mapped to tests in `verification\sys\feature_matrix.md` (the mapping is checked against the test sources); formal results (mutant M11 proved equivalent by k-induction, the six FSM `default:` branches proved unreachable, the two port properties of the DMA handshake and the arbitration detection and reaction of the master controllers proved by k-induction), a zero-delay gate-level run of 16 tests (304 checks, 0 failures) and a metastability-model run of 17 DMA configurations (294 checks, 0 failures) are described in 4b and 4c of the system report. Full description in `verification\sys\sys_verification_report.md` | `verification\sys\logs\summary.txt` |
| CSR map diff | `vlsit_csr_info.py diff baseline_regs.json regs.json` | 19 registers UNCHANGED, 1 ADDED (`i2c_burst` at 0x54), 2 findings on `i2c_status` and `i2c_fifo_status`: the tool treats the new fields in reserved bits as a change; this is the extension through reserved fields that RSC-132 and the approved plan allow, with every existing field at its old position and access type | n/a |
| CSR workbooks | local copy `work\csr_tool_no_r067.py` of `vlsit_csr_tool.py` with only the R-067 check disabled (decision D3 a; the installed skill was not edited) | `I2C_CSR_baseline.xlsx` (21 registers) and `I2C_CSR.xlsx` (22 registers) written; validation: 0 errors; 62 warnings about generated port names longer than 30 characters, relevant only if the APB-CSR-Generator were used for this IP (it is not) | `15_I2C\` |

Test matrix:

| Test | Kind | Baseline | Modified | Expected | Met |
|---|---|---|---|---|---|
| tb_reset_regs | basic | pass (24 PASS line(s)) | pass (24 PASS line(s)) | baseline pass, modified pass | yes |
| tb_legacy_write | basic | pass (6 PASS line(s)) | pass (6 PASS line(s)) | baseline pass, modified pass | yes |
| tb_legacy_read | basic | pass (4 PASS line(s)) | pass (4 PASS line(s)) | baseline pass, modified pass | yes |
| tb_legacy_fifo | basic | pass (7 PASS line(s)) | pass (7 PASS line(s)) | baseline pass, modified pass | yes |
| tb_slave_single | basic | pass (6 PASS line(s)) | pass (6 PASS line(s)) | baseline pass, modified pass | yes |
| tb_ufm_write | basic | pass (4 PASS line(s)) | pass (4 PASS line(s)) | baseline pass, modified pass | yes |
| tb_burst_write | feature | fail (3 FAIL line(s)) | pass (6 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_read | feature | fail (5 FAIL line(s)) | pass (8 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_stall_tx | feature | fail (5 FAIL line(s)) | pass (6 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_stall_rx | feature | fail (12 FAIL line(s)) | pass (14 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_nack_abort | feature | fail (5 FAIL line(s)) | pass (8 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_addr_nack | feature | fail (2 FAIL line(s)) | pass (4 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_ack_rule | feature | fail (2 FAIL line(s)) | pass (5 PASS line(s)) | baseline fail, modified pass | yes |
| tb_abort_flush | feature | fail (1 FAIL line(s)) | pass (1 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_misc | feature | fail (2 FAIL line(s)) | pass (3 PASS line(s)) | baseline fail, modified pass | yes |
| tb_fix_rx_ovf | feature | fail (1 FAIL line(s)) | pass (4 PASS line(s)) | baseline fail, modified pass | yes |
| tb_fix_tx_ovf | feature | fail (1 FAIL line(s)) | pass (4 PASS line(s)) | baseline fail, modified pass | yes |
| tb_fix_cmd_err | feature | fail (2 FAIL line(s)) | pass (5 PASS line(s)) | baseline fail, modified pass | yes |
| tb_burst_iack_keep | feature | fail (3 FAIL line(s)) | pass (5 PASS line(s)) | baseline fail, modified pass | yes |
| tb_dual_master_legacy | basic | pass (4 PASS line(s)) | pass (4 PASS line(s)) | baseline pass, modified pass | yes |
| tb_dual_self_addr | basic | pass (6 PASS line(s)) | pass (6 PASS line(s)) | baseline pass, modified pass | yes |
| tb_dual_slave_then_master | basic | pass (9 PASS line(s)) | pass (9 PASS line(s)) | baseline pass, modified pass | yes |
| tb_dual_burst_release | feature | fail (1 FAIL line(s)) | pass (9 PASS line(s)) | baseline fail, modified pass | yes |
| tb_dual_burst_abort_release | feature | fail (3 FAIL line(s)) | pass (8 PASS line(s)) | baseline fail, modified pass | yes |
| tb_dual_burst_arb_loss | feature | fail (2 FAIL line(s)) | pass (9 PASS line(s)) | baseline fail, modified pass | yes |
| tb_dual_slave_read_fifo | basic | pass (8 PASS line(s)) | pass (8 PASS line(s)) | baseline pass, modified pass | yes |
| tb_dual_arb_loss_addr | basic | pass (17 PASS line(s)) | pass (17 PASS line(s)) | baseline pass, modified pass | yes |
| tb_dual_arb_loss_rs | basic | pass (15 PASS line(s)) | pass (15 PASS line(s)) | baseline pass, modified pass | yes |
RESULT: PASS (28 tests, 0 expectations not met, simulator iverilog)

How the tests ran: Icarus Verilog 13 for the matrix above; the same 28 tests also ran on Verilator 5.053 against the real RTL (second row of 9.3). Icarus cannot compile two enum assignments of the unchanged `i2c_ufm_ctrl.sv` (lines 106 and 129), so both trees were simulated from **simulation-only copies** in `verification\\sim_baseline` and `verification\\sim_modified`: identical in both, they add the two explicit casts `uf_state_t'(...)`, inline the macro file `i2c_master_defines.sv` in place of the include (the matrix tool passes no include path), and leave out the wrapper, the DMA CDC and the pad glue, which the tests do not need (top `apb_i2c`). The RTL under `logical\\` was not touched for this. The lint of 9.3 ran on the real files.

### 9.4 Remaining risks and completion

- **Completion status: implemented and verified by the test matrix (28 tests, two simulators) and lint; the finding F-1 is fixed.**
- **Test inventory against the plan.** 28 tests ran (12 basic, 16 feature) instead of the 19 of 8.10. The 8.10 test `tb_slave_dual` was split: `tb_slave_single` covers slave receive and transmit in single-role mode, and on the user's request of 2026-11-18 nine dual-role tests were added (`tb_dual_master_legacy`, `tb_dual_self_addr`, `tb_dual_slave_then_master`, `tb_dual_burst_release`, `tb_dual_burst_abort_release`, `tb_dual_burst_arb_loss`, `tb_dual_slave_read_fifo`, `tb_dual_arb_loss_addr`, `tb_dual_arb_loss_rs`; see the dual-role note below). The 13th feature test is the F-1 test `tb_burst_iack_keep`. and `tb_burst_misc` covers the register read-back, the read-only `left` field and the burst being ignored with the FIFO disabled, but not the UFm case, the DMA-fed burst or a CMD write ending a burst. The testbench is `verification\\tests\\tb_i2c.sv` (behavioral I2C slave, bus model, APB tasks; one macro per test); the checks were derived from the register description and the I2C protocol. The first run exposed mistakes in the testbench itself (stale burst length left from an earlier phase, interrupt used as a done flag), which were fixed in the testbench only.
- **F-1 (fixed, plan version 3):** an interrupt acknowledge written during a burst used to end the burst, although a FIFO watermark interrupt (for example the TX watermark when the TX FIFO runs empty) can only be cleared through CMD bit 0. A CMD write without START, STOP, RD and WR bits now keeps the burst and the held command bits and changes only ACK and the acknowledge. The test `tb_burst_iack_keep` fails on the baseline and passes on the modified RTL; it replaced the earlier probe. The burst status bits `run` and `abort` of `i2c_burst` report the state (the abort bit is checked in `tb_burst_nack_abort`).
- **Interrupt note for the driver:** the FIFO watermark logic raises the interrupt flag independently of the burst (for example the RX watermark at its reset level 0 fires at the first received byte, the TX watermark when the FIFO is empty). For a read burst of N bytes set the RX watermark to 8 or above N so that only the end of the burst interrupts; the tests use `done` polling (`tip`) for this reason.
- **Dual-role tests (added 2026-11-18).** Setup: `i2c_slave_ctrl` = 0x11 (enable and dual), own address 0x33. `tb_dual_master_legacy`: a legacy master write works in dual-role mode and the own slave sees no address match. `tb_dual_self_addr`: a master write to the own address is not acknowledged while the master owns the bus; after the STOP the slave acknowledges and receives a byte from an external master. `tb_dual_slave_then_master`: slave receive and transmit, then a master write to an external slave. These three pass on both trees, so the baseline already has the dual-role behavior and the change keeps it. `tb_dual_burst_release`: a 3-byte burst in dual-role mode, then the slave answers its own address again (the `master_owner` release at the auto-STOP). `tb_dual_burst_abort_release`: a NACK abort with the requested STOP releases the bus to the slave, and a new burst runs afterwards. These two fail on the baseline only because it has no burst, and pass on the modified RTL. One testbench mistake was found and fixed in the test: slave events raise the shared interrupt flag, which only a CMD IACK clears, so the test acknowledges it before starting the master phase. `tb_dual_burst_arb_loss` (added 2026-11-19): while the DUT sends the first data byte 0xFF of a 4-byte burst, the testbench holds SDA low (another master); the test checks that the arbitration-lost flag and the interrupt are set, the burst run bit is cleared, no data byte completes, and after the other master's STOP the slave acknowledges its own address, receives a byte, and a new burst after a TX FIFO flush runs normally. It fails on the baseline only because the baseline has no burst. `tb_dual_slave_read_fifo` (added 2026-11-19, TX FIFO enabled, dual-role): three bytes C3 C4 C5 are queued, an external master reads two bytes and gets C3 and C4 in order, one byte is left in the FIFO (each transmitted byte consumed once), then after a flush a master write sends its own FIFO bytes 54 11; it passes on both trees, so the baseline already has this behavior. Both tests were also checked against two hand-made mutants of the modified RTL (arbitration loss no longer releasing the bus ownership, and the slave no longer popping the TX FIFO): each mutant fails its test. `tb_dual_arb_loss_addr` (added 2026-11-19, passes on both trees because the baseline already handles it): two cases of arbitration loss in the address byte 0x54. Case 1: another master holds SDA low from the first bit, the DUT agrees on bit 7 and loses on bit 6. Case 2: another master sends 0x50 in step with the DUT clock and the DUT loses on bit 2. Both cases check the arbitration flag, the interrupt, the release of SCL and SDA, that the DUT stops after the losing bit (two and six SCL falling edges), that the address byte never completes, that the own slave answers its address after the other master's STOP, and that the next START command clears the flag and is acknowledged. Two mutants (arbitration loss masked, bus ownership not released on loss) are detected. `tb_dual_arb_loss_rs` (added 2026-11-19, passes on both trees): arbitration in the later parts of a transaction. Case 1: loss in the address byte after a repeated START. Case 2: the DUT sends ACK while another master also holds SDA low, which must not be taken as a loss and leaves the read byte intact. Case 3: loss on the NACK bit of the last read byte. Three mutants (arbitration masked, false loss while the DUT drives 0, bus ownership not released) are detected. What is still not tested: the formal proof of the arbitration logic. The wrapper, the DMA handshake in the DMA clock domain and the misc block are simulated together in `verification\sys` (see 9.3); that run also covers the slave read with an empty FIFO (clock stretching, `tb_sys_slave_stretch`). Observations from it: the SCL high period is longer than `thigh + 1` by the input synchronizer and filter latency (19 cycles for `thigh` = 14 with `tsp` = 1), and a watermark written into a FIFO control register raises the interrupt flag at once.
- The expression `wr ? tx_fifo_empty : ...` assumes WR and RD are not both set in one command (the baseline also treats it as illegal).
- Software impact: none for existing sequences (`i2c_burst` resets to 0). New reporting: STATUS [4:2], FIFO_STATUS [7] and [15] can now be 1, and an overrun or a rejected command now raises the interrupt flag.
- The register read still needs three command writes (8.8); a single-shot chain would need the larger strategy C.
- The draw.io file is in `diagram\` (see 3.4). Its crossing limit is not met: among internal connectors the maximum is 5 crossings on one connector against the limit of 2 of RHD-097 (amended 2026-11-18 so that trees and boundary stubs are not counted); the user accepted the maximum of 5 on 2026-11-19 and kept the diagram as it is. The `emacs\\` copy of the wrapper was not touched.
- Deviations from the plan with their approval: none in behavior; the measured change is 127 lines against about 111 planned and 145 budgeted.

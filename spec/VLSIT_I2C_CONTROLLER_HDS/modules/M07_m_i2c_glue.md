---
module: "m_i2c_glue"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M07. m_i2c_glue module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL is `rtl/m_i2c_glue.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_glue` |
| Parent and instance names | m_i2c_top / u_glue |
| Purpose | Holds the logic between the blocks: the APB parity check, the controller status and the joined events. |
| TOP requirements implemented | REQ-SAFE-001, REQ-RTL-001 |
| Clock and reset domains | CLK-APB with `i_rst_n_apb` for the parity check; CLK-CORE for the status part, which has no flop |

The two parts share no signal. They are in one module because both are small and belong to no other block (DEC-025).

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Parity check of the APB inputs and parity of the answer | `PARA_APB_PAR_EN` = 1 | REQ-SAFE-001 |
| MF-02 | APB passes through without delay | `PARA_APB_PAR_EN` = 0 | REQ-SAFE-001 |
| MF-03 | Status and joined events for registers and host | Always | REQ-RTL-001 |
| MF-04 | Injection of a parity error | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-014 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Refuse an access | Wrong parity in the setup phase | `o_csr_psel` stays 0; `o_apb_pready` and `o_apb_pslverr` are 1 in the first access cycle; read data 0 | 1 | REQ-SAFE-001 |
| MFN-02 | Report an error | Wrong parity in any checked cycle | `o_apb_err_pls` | 1 | REQ-SAFE-001 |
| MFN-03 | Parity of the answer | Any answer | `o_apb_preadychk`, `o_apb_pslverrchk`, `o_apb_prdatachk` | 0 | REQ-SAFE-001 |
| MFN-04 | Status and joined events | Any input change | Port group STS | 0 | REQ-RTL-001 |
| MFN-05 | Injection | `i_inj_apb_par` = 1 and a setup phase | The access is refused as with a real parity error | 1 | REQ-SAFE-014 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| APB input check | function | Compares the odd parity of select, address, control, write data and strobes. A group is checked only while it is valid. | None | port group APB | `w_setup_err`, `w_bad` (Error flops); `w_setup_err` (Access gate and answer) |
| Error flops | function | One flop marks a refused access for its access phase, one gives the error event. | Error flops (2) | `w_setup_err`, `w_bad` (APB input check) | `reg_apb_err` (Access gate and answer); port group EVT |
| Access gate and answer | function | Hides a refused access from the register block, gives the error answer and makes the parity of the answer. | None | `reg_apb_err` (Error flops); `w_setup_err` (APB input check); port group CSR | port groups CSR, RSP |
| Halt compare | function | Compares the state of the command engine with its halt state. | None | port group STA | `o_sts_halted` (Status and event join) |
| Status and event join | function | Makes the busy and alert status, and joins the state errors and the done pulses of the fault requests. | None | `o_sts_halted` (Halt compare); port group REQ | port group STS |

The port groups are listed in section 5.2. The module has no child instance.

### 4.2 Block diagram

![Block diagram of m_i2c_glue](figures/m_i2c_glue_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_glue_block_diagram.drawio",
  "table_suffix": "M_I2C_GLUE",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_glue",
      "(m_i2c_glue)"
    ],
    "block_label": [
      "u_glue",
      "(m_i2c_glue)"
    ],
    "block_row": [
      "m_i2c_glue",
      "Holds the logic between the blocks: the APB parity check, the controller status and the joined events.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_glue frame",
    "Holds the logic between the blocks: the APB parity check, the controller status and the joined events.",
    "Section 1"
  ],
  "frame_interfaces": [
    "APB",
    "EVT",
    "CSR",
    "RSP",
    "STA",
    "REQ",
    "STS",
    "SFTY"
  ],
  "blocks": [
    {
      "key": "chk",
      "label": [
        "APB input check",
        "(function)"
      ],
      "width": 200,
      "row": 0,
      "col": 0,
      "row_name": "APB input check (function)",
      "function": "Compares the odd parity of select, address, control, write data and strobes. A group is checked only while it is valid.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "err",
      "label": [
        "Error flops",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Error flops (function)",
      "function": "One flop marks a refused access for its access phase, one gives the error event.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "ans",
      "label": [
        "Access gate and answer",
        "(function)"
      ],
      "width": 240,
      "row": 0,
      "col": 2,
      "row_name": "Access gate and answer (function)",
      "function": "Hides a refused access from the register block, gives the error answer and makes the parity of the answer.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "hlt",
      "label": [
        "Halt compare",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 0,
      "row_name": "Halt compare (function)",
      "function": "Compares the state of the command engine with its halt state.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "joi",
      "label": [
        "Status and event join",
        "(function)"
      ],
      "width": 220,
      "row": 1,
      "col": 1,
      "row_name": "Status and event join (function)",
      "function": "Makes the busy and alert status, and joins the state errors and the done pulses of the fault requests.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "BAD",
      "src": "chk",
      "src_side": "R",
      "dst": "err",
      "dst_side": "L"
    },
    {
      "id": "REF",
      "src": "err",
      "src_side": "R",
      "dst": "ans",
      "dst_side": "L"
    },
    {
      "id": "HALT",
      "src": "hlt",
      "src_side": "R",
      "dst": "joi",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "APB",
      "block": "chk",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "APB",
        "APB, APB parity"
      ]
    },
    {
      "id": "EVT",
      "block": "err",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "EVT",
        "Error event"
      ]
    },
    {
      "id": "CSR",
      "block": "ans",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "CSR",
        "Register block port"
      ]
    },
    {
      "id": "RSP",
      "block": "ans",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "RSP",
        "APB answer"
      ]
    },
    {
      "id": "STA",
      "block": "hlt",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "STA",
        "Engine state"
      ]
    },
    {
      "id": "REQ",
      "block": "joi",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "REQ",
        "Engine events"
      ]
    },
    {
      "id": "STS",
      "block": "joi",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "STS",
        "Status, events"
      ]
    },
    {
      "id": "SFTY",
      "block": "chk",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "SFTY",
        "Safety signals"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "BAD",
      "name": "Parity result",
      "category": "Internal",
      "active": "APB input check starts",
      "signals": "APB input check -> Error flops: w_setup_err, w_bad"
    },
    {
      "id": "REF",
      "name": "Refused access",
      "category": "Internal",
      "active": "Error flops starts",
      "signals": "Error flops -> Access gate and answer: reg_apb_err"
    },
    {
      "id": "HALT",
      "name": "Halt",
      "category": "Internal",
      "active": "Halt compare starts",
      "signals": "Halt compare -> Status and event join: o_sts_halted"
    },
    {
      "id": "APB",
      "name": "APB, APB parity",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot, i_apb_paddrchk, i_apb_pctrlchk, i_apb_pselchk, i_apb_penablechk, i_apb_pwdatachk, i_apb_pstrbchk"
    },
    {
      "id": "EVT",
      "name": "Error event",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_apb_err_pls"
    },
    {
      "id": "CSR",
      "name": "Register block port",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_csr_psel; in: i_csr_pready, i_csr_pslverr, i_csr_prdata"
    },
    {
      "id": "RSP",
      "name": "APB answer",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_apb_pready, o_apb_pslverr, o_apb_prdata, o_apb_preadychk, o_apb_pslverrchk, o_apb_prdatachk"
    },
    {
      "id": "STA",
      "name": "Engine state",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cmd_state"
    },
    {
      "id": "REQ",
      "name": "Engine events",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_ctrl_active, i_alert_n, i_cmd_fsm_err, i_bit_fsm_err, i_tgt_fsm_err, i_ctrl_inj_pec, i_tgt_inj_pec, i_inj_scl, i_low_to"
    },
    {
      "id": "STS",
      "name": "Status, events",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_sts_halted, o_sts_busy, o_sts_alert, o_fsm_err, o_done_inj_pec, o_done_inj_scl"
    },
    {
      "id": "SFTY",
      "name": "Safety signals",
      "category": "Port",
      "active": "Both",
      "signals": "in: i_inj_apb_par, i_inj_apb_sel, i_bus_busy; out: o_frame_busy"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_glue. Source: `figures/m_i2c_glue_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | 1 | clock | CLK-APB | - | APB clock | Parent port |
| `i_rst_n_apb` | input | 1 | reset | CLK-APB | 0 in reset | Reset of the APB domain, released with the clock | u_rst_apb |
| `i_apb_psel` | input | 1 | level | CLK-APB | 0 | APB4 request of the bus | Parent port |
| `i_apb_penable` | input | 1 | level | CLK-APB | 0 | APB4 request of the bus | Parent port |
| `i_apb_pwrite` | input | 1 | level | CLK-APB | 0 | APB4 request of the bus | Parent port |
| `i_apb_paddr` | input | 16 | data, valid with psel | CLK-APB | 0 | APB4 request of the bus | Parent port |
| `i_apb_pwdata` | input | 32 | data, valid with psel | CLK-APB | 0 | APB4 request of the bus | Parent port |
| `i_apb_pstrb` | input | 4 | data, valid with psel | CLK-APB | 0 | APB4 request of the bus | Parent port |
| `i_apb_pprot` | input | 3 | data, valid with psel | CLK-APB | 0 | APB4 request of the bus | Parent port |
| `i_apb_paddrchk` | input | 2 | level | CLK-APB | 0 | Odd parity of the APB inputs | Parent port |
| `i_apb_pctrlchk` | input | 1 | level | CLK-APB | 0 | Odd parity of the APB inputs | Parent port |
| `i_apb_pselchk` | input | 1 | level | CLK-APB | 0 | Odd parity of the APB inputs | Parent port |
| `i_apb_penablechk` | input | 1 | level | CLK-APB | 0 | Odd parity of the APB inputs | Parent port |
| `i_apb_pwdatachk` | input | 4 | level | CLK-APB | 0 | Odd parity of the APB inputs | Parent port |
| `i_apb_pstrbchk` | input | 1 | level | CLK-APB | 0 | Odd parity of the APB inputs | Parent port |
| `o_apb_pready` | output | 1 | level | CLK-APB | 0 | APB answer | Parent port |
| `o_apb_pslverr` | output | 1 | level | CLK-APB | 0 | APB answer | Parent port |
| `o_apb_prdata` | output | 32 | data, valid with pready | CLK-APB | 0 | APB answer | Parent port |
| `o_apb_preadychk` | output | 1 | level | CLK-APB | 0 | Odd parity of the answer; 0 without the check | Parent port |
| `o_apb_pslverrchk` | output | 1 | level | CLK-APB | 0 | Odd parity of the answer; 0 without the check | Parent port |
| `o_apb_prdatachk` | output | 4 | level | CLK-APB | 0 | Odd parity of the answer; 0 without the check | Parent port |
| `o_csr_psel` | output | 1 | level | CLK-APB | 0 | Select for the register block; stays 0 for a refused access | u_csr `i_apb_psel` |
| `i_csr_pready` | input | 1 | level | CLK-APB | 0 | Answer of the register block | u_csr `o_apb_pready` |
| `i_csr_pslverr` | input | 1 | level | CLK-APB | 0 | Answer of the register block | u_csr `o_apb_pslverr` |
| `i_csr_prdata` | input | 32 | data, valid with pready | CLK-APB | 0 | Answer of the register block | u_csr `o_apb_prdata` |
| `o_apb_err_pls` | output | 1 | pulse, 1 or more cycles | CLK-APB | 0 | A parity error was seen in the cycle before | u_apb_event `i_event_src` |
| `i_cmd_state` | input | 4 | level | CLK-CORE | 0 | State of the command engine | u_ctrl_cmd `o_sts_state` |
| `i_ctrl_active` | input | 1 | level | CLK-CORE | 0 | The controller works on a command | u_ctrl_cmd `o_ctrl_active` |
| `i_alert_n` | input | 1 | level | CLK-CORE | 1 | Alert line | u_pad `o_sts_pad[1]` |
| `o_sts_alert` | output | 1 | level | CLK-CORE | 0 | 1 = the alert line is low | u_csr `i_i2c_ctrl_sts_alert` |
| `o_sts_halted` | output | 1 | level | CLK-CORE | 0 | The command engine is halted | u_csr `i_i2c_ctrl_sts_halted` |
| `o_sts_busy` | output | 1 | level | CLK-CORE | 0 | The controller works and is not halted | u_csr `i_i2c_ctrl_sts_busy` |
| `i_cmd_fsm_err` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | A state register held an illegal value | u_ctrl_cmd `o_fsm_err` |
| `i_bit_fsm_err` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | A state register held an illegal value | u_ctrl_bit `o_fsm_err` |
| `i_tgt_fsm_err` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | A state register held an illegal value | u_tgt `o_fsm_err` |
| `o_fsm_err` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | One of the three inputs is 1 | u_host `i_fsm_err` |
| `i_ctrl_inj_pec` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | The checksum fault was used by the controller | u_ctrl_cmd `o_done_inj_pec` |
| `i_tgt_inj_pec` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | The checksum fault was used by the target | u_tgt `o_done_inj_pec` |
| `o_done_inj_pec` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Clears the request bit of the checksum fault | u_csr `i_hw_we_i2c_inj_inj_pec` |
| `i_inj_scl` | input | 1 | level | CLK-CORE | 0 | Request to hold SCL low | u_csr `o_i2c_inj_inj_scl` |
| `i_low_to` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Low time-out | u_pad `o_low_to` |
| `o_done_inj_scl` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Clears the request bit of the SCL fault | u_csr `i_hw_we_i2c_inj_inj_scl` |
| `i_ctrl_ext_to` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Extension time-out of the controller | u_ctrl_cmd `o_ev_ext_to` |
| `i_tgt_ext_to` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Extension time-out of the target | u_tgt `o_event` |
| `o_done_inj_ext` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | The extension fault was used | u_sfty_mon `i_inj_done` |
| `i_inj_done` | input | 6 | pulse, 1 cycle each | CLK-CORE | 0 | Faults of `i2c_inj` that were used | u_host, u_ctrl_cmd, u_glue |
| `i_inj_refused` | input | 6 | pulse, 1 cycle each | CLK-CORE | 0 | Faults of `i2c_inj` that the lock refused | u_sfty_mon `o_inj_clr` |
| `o_inj_clr` | output | 6 | pulse, 1 cycle each | CLK-CORE | 0 | Clears the request bits | u_csr `i_hw_we_i2c_inj_*` |
| `i_inj_apb_par` | input | 1 | level | CLK-APB | 0 | Inverts one compared parity bit in the setup phase of the next access | u_sync_inj |
| `i_inj_apb_sel` | input | 5 | static while the injection is 1 | CLK-CORE | 0 | Parity group that gets the error, coding of `chk_sel` in TOP section 11.2.17 | u_csr `o_i2c_sfty_inj_chk_sel` |
| `o_frame_busy` | output | 1 | level | CLK-CORE | 0 | An engine is active or the bus is busy; no injection is accepted | u_sfty_mon `i_frame_busy` |
| `i_bus_busy` | input | 1 | level | CLK-CORE | 1 | Bus busy | u_pad `o_bus_busy` |

The names, the directions and the number of the ports agree with the RTL file of 2026-12-26.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| APB, APB, APB parity | `i_apb_psel`, `i_apb_penable`, `i_apb_pwrite`, `i_apb_paddr`, `i_apb_pwdata`, `i_apb_pstrb`, `i_apb_pprot`, `i_apb_paddrchk`, `i_apb_pctrlchk`, `i_apb_pselchk`, `i_apb_penablechk`, `i_apb_pwdatachk`, `i_apb_pstrbchk` | Peer | APB4 with odd parity (REF-003). Setup phase, then access phase |
| EVT, Error event | `o_apb_err_pls` | This module | Level of a flop; m_vlsit_event_sync moves it to the core clock (CDC-003) |
| CSR, Register block port | `o_csr_psel`, `i_csr_pready`, `i_csr_pslverr`, `i_csr_prdata` | This module | APB4; only the select passes through this module |
| RSP, APB answer | `o_apb_pready`, `o_apb_pslverr`, `o_apb_prdata`, `o_apb_preadychk`, `o_apb_pslverrchk`, `o_apb_prdatachk` | This module | APB4 answer with odd parity |
| STA, Engine state | `i_cmd_state` | Peer | Level |
| REQ, Engine events | `i_ctrl_active`, `i_alert_n`, `i_cmd_fsm_err`, `i_bit_fsm_err`, `i_tgt_fsm_err`, `i_ctrl_inj_pec`, `i_tgt_inj_pec`, `i_inj_scl`, `i_low_to`, `i_ctrl_ext_to`, `i_tgt_ext_to`, `i_inj_done`, `i_inj_refused` | Peer | Levels and one-cycle pulses |
| STS, Status, events | `o_sts_halted`, `o_sts_busy`, `o_sts_alert`, `o_fsm_err`, `o_done_inj_pec`, `o_done_inj_scl`, `o_done_inj_ext`, `o_inj_clr` | This module | Combinational, same cycle as the inputs |
| SFTY, Safety signals | `i_inj_apb_par`, `i_inj_apb_sel`, `o_frame_busy`, `i_bus_busy` | Both | Levels |

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_ASIL_TARGET` | 0 | 0, 1, 2 | 1 and 2 use the injection; with 0 it is ignored |
| `PARA_APB_PAR_EN` | 0 | 0, 1 | 1 builds the check and its two flops. 0 connects the APB directly; the parity inputs are ignored and the parity outputs are 0 |

The port list does not change with a parameter.

## 7. FSMs

None: the module has no state machine. `reg_apb_err` marks only the cycle after a refused setup phase.

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01, MFN-02 | error, then success: a write with an address parity error is refused, the next write passes | i_apb_psel, i_apb_penable, i_apb_paddrchk, o_apb_pready, o_apb_pslverr, w_setup_err, reg_apb_err, o_apb_err_pls, o_csr_psel | [MWF-01](figures/i2c_glue_wf_refuse.svg) |
| WF-023 | MFN-01, MFN-02 | TOP section 10.3: APB write, then a write with an address parity error | APB signals, w_apb_psel, s_apb_par event | [WF-023](../figures/i2c_wf_apb_parity.svg) |

![MWF-01: a write with an address parity error is refused, the next write passes](figures/i2c_glue_wf_refuse.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_apb",
    "wave": "p......"
   }
  ],
  [
   "APB",
   {
    "name": "i_apb_psel",
    "wave": "01.01.0"
   },
   {
    "name": "i_apb_penable",
    "wave": "0.10.10"
   },
   {
    "name": "i_apb_paddrchk",
    "wave": "x=.x=.x",
    "data": [
     "bad",
     "good"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0.10.10"
   },
   {
    "name": "o_apb_pslverr",
    "wave": "0.10..."
   }
  ],
  [
   "Inside",
   {
    "name": "w_setup_err",
    "wave": "010...."
   },
   {
    "name": "reg_apb_err",
    "wave": "0.10..."
   },
   {
    "name": "o_apb_err_pls",
    "wave": "0.1.0.."
   },
   {
    "name": "o_csr_psel",
    "wave": "0...1.0"
   }
  ]
 ],
 "head": {
  "text": "MWF-01: write with an address parity error, then a good write"
 },
 "foot": {
  "text": "One cell is one APB clock cycle. The register block answers the good write at once here; it can need more cycles."
 },
 "config": {
  "hscale": 2
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_ctrl_sts.halted`, `i2c_ctrl_sts.busy`, `i2c_ctrl_sts.alert` | as in the workbook | Made here |
| `i2c_inj.inj_pec`, `i2c_inj.inj_scl` | as in the workbook | Cleared by the done pulses |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 600 MHz | 15 gates | Pins to select, DP-010: 7 levels, counted from the structure | Within target inside the input budget |
| CLK-CORE | 600 MHz | 15 gates | State to `o_sts_busy`: 3 levels, counted from the structure | Within target |

Area: 2 flops with the check, none without it.

## 11. Reset, errors and corner cases

- Reset clears both flops: no access is refused and no error is reported.
- A parity error in the access phase of an accepted access is reported only; the access is completed (TOP section 11.4).
- An error that stays for the setup and the access phase gives an event signal of two cycles. m_vlsit_event_sync can join them into one event; the raw bit `s_apb_par` is the same.
- The parity of the select is checked in every cycle, also without an access. The other groups are checked only while the select is 1, and the write data only for a write.
- Without the controller role its inputs are 0, and `i_ctrl_inj_pec` is 0, because the target role is then present and answers the request.

**Safety build:**

- The CSR port of this module is connected to m_i2c_sfty_bus, which gives PREADY after the access has crossed to the core clock and back.
- `i_inj_apb_par` stays 1 until the error event has reached the core clock (TOP CDC-012). Only the first access with a setup phase in this time is refused. A request that arrives in an access phase waits for the next access, because only a setup phase can refuse one. The request needs up to 4 APB cycles to cross and to reach the flops of the selection, so an access that starts earlier is not hit. `i_inj_apb_sel` has no synchronizer; it is decoded into 10 flops only while `i_inj_apb_par` is 1 (TOP CDC-014), so the decode adds no logic in front of the parity check. The groups of the write data and the strobes wait for a write, because a read does not check them.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01, MFN-02, MFN-03 | Simulation: TEST-024 | One wrong bit in each APB signal and each check bit |
| MFN-04 | Simulation: tests of the status bits and of the fault requests | Register values |
| Move of the logic out of the top | Equivalence proof, 2026-12-25 | See DEC-025 |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth is an estimate; confirm it by synthesis with a Liberty file | IP owner | Open |

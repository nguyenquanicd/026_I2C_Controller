---
module: "m_i2c_tgt_wake"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M05. m_i2c_tgt_wake module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL is `rtl/m_i2c_tgt_wake.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_tgt_wake` |
| Parent and instance names | m_i2c_top / u_tgt_wake; for ASIL D also u_tgt_wake_c |
| Purpose | Finds an own address with SCL and SDA as the only clocks and holds SCL low until the core clock runs. |
| TOP requirements implemented | REQ-FUNC-010, REQ-RESET-001, REQ-RTL-001 |
| Clock and reset domains | CLK-SCL, CLK-SDA; internal reset from `i_wake_arm` and `i_rst_n_core` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Search without the core clock | Armed | REQ-FUNC-010 |
| MF-02 | Same address entries as the target engine | First address byte only | REQ-FUNC-010 |
| MF-03 | No latch | Always | REQ-RTL-001 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Detect START and STOP | SDA edge while SCL is high | Toggle flop | 1 edge of SDA | REQ-FUNC-010 |
| MFN-02 | Find an address | Eighth bit of the first byte | SCL held low and request | Falling edge of SCL after bit 8 | REQ-FUNC-010 |
| MFN-03 | Ignore another address | No match | Silent until the next START | Falling edge of SCL after bit 8 | REQ-FUNC-010 |
| MFN-04 | Release | `i_wake_arm` = 0 | All flops in reset | 0 | REQ-RESET-001 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| START and STOP toggles | function | One flop toggles at a falling edge of SDA with SCL high, one at a rising edge. | Toggle flops (2) | port group PIN | `reg_start_tgl`, `reg_stop_tgl` (Wake-up detector) |
| Wake-up detector | function | State machine on the falling edge of SCL (section 7). It compares the toggles with their last values. | State (2), last toggles (2), bit count (4) | `reg_start_tgl`, `reg_stop_tgl` (START and STOP toggles); `w_wake_match` (Shift and compare) | `w_shift_en` (Shift and compare); `w_hold_set` (Hold and request) |
| Shift and compare | function | Shifts SDA in at the rising edge of SCL and compares the byte with all entries (DP-011). | Shift register (8) | `w_shift_en` (Wake-up detector); port group CFG | `w_wake_match` (Wake-up detector); port group BYTE |
| Reset control | function | Holds all flops in reset while the detector is not armed; the scan reset takes over in scan mode. | None | port group ARM; port group SCAN | `w_rst_n_wake` (Hold and request) |
| Hold and request | function | Keeps the hold and the request until the reset. | Hold flop | `w_hold_set` (Wake-up detector); `w_rst_n_wake` (Reset control) | port group HOLD |

The port groups are listed in section 5.2.

### 4.2 Block diagram

![Block diagram of m_i2c_tgt_wake](figures/m_i2c_tgt_wake_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_tgt_wake_block_diagram.drawio",
  "table_suffix": "M_I2C_TGT_WAKE",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_tgt_wake",
      "(m_i2c_tgt_wake)"
    ],
    "block_label": [
      "u_tgt_wake",
      "(m_i2c_tgt_wake)"
    ],
    "block_row": [
      "m_i2c_tgt_wake",
      "Finds an own address with SCL and SDA as the only clocks and holds SCL low until the core clock runs.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_tgt_wake frame",
    "Finds an own address with SCL and SDA as the only clocks and holds SCL low until the core clock runs.",
    "Section 1"
  ],
  "frame_interfaces": [
    "PIN",
    "CFG",
    "BYTE",
    "ARM",
    "SCAN",
    "HOLD"
  ],
  "blocks": [
    {
      "key": "edg",
      "label": [
        "START and STOP toggles",
        "(function)"
      ],
      "width": 260,
      "row": 0,
      "col": 0,
      "row_name": "START and STOP toggles (function)",
      "function": "One flop toggles at a falling edge of SDA with SCL high, one at a rising edge.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "det",
      "label": [
        "Wake-up detector",
        "(function)"
      ],
      "width": 240,
      "row": 0,
      "col": 1,
      "row_name": "Wake-up detector (function)",
      "function": "State machine on the falling edge of SCL (section 7). It compares the toggles with their last values.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "cmp",
      "label": [
        "Shift and compare",
        "(function)"
      ],
      "width": 240,
      "row": 0,
      "col": 2,
      "row_name": "Shift and compare (function)",
      "function": "Shifts SDA in at the rising edge of SCL and compares the byte with all entries (DP-011).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "rst",
      "label": [
        "Reset control",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 0,
      "row_name": "Reset control (function)",
      "function": "Holds all flops in reset while the detector is not armed; the scan reset takes over in scan mode.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "hld",
      "label": [
        "Hold and request",
        "(function)"
      ],
      "width": 240,
      "row": 1,
      "col": 1,
      "row_name": "Hold and request (function)",
      "function": "Keeps the hold and the request until the reset.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "EDG",
      "src": "edg",
      "src_side": "R",
      "dst": "det",
      "dst_side": "L"
    },
    {
      "id": "SHF",
      "src": "det",
      "src_side": "R",
      "dst": "cmp",
      "dst_side": "L"
    },
    {
      "id": "HLD",
      "src": "det",
      "src_side": "B",
      "dst": "hld",
      "dst_side": "T"
    },
    {
      "id": "WRST",
      "src": "rst",
      "src_side": "R",
      "dst": "hld",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "PIN",
      "block": "edg",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "PIN",
        "Pin clocks, levels"
      ]
    },
    {
      "id": "CFG",
      "block": "cmp",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "CFG",
        "Own addresses"
      ]
    },
    {
      "id": "BYTE",
      "block": "cmp",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "BYTE",
        "Address byte"
      ]
    },
    {
      "id": "ARM",
      "block": "rst",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "ARM",
        "Arm"
      ]
    },
    {
      "id": "SCAN",
      "block": "rst",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "SCAN",
        "Scan reset"
      ]
    },
    {
      "id": "HOLD",
      "block": "hld",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "HOLD",
        "Hold, request"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "EDG",
      "name": "Bus conditions",
      "category": "Internal",
      "active": "START and STOP toggles starts",
      "signals": "START and STOP toggles -> Wake-up detector: reg_start_tgl, reg_stop_tgl"
    },
    {
      "id": "SHF",
      "name": "Compare",
      "category": "Internal",
      "active": "Wake-up detector starts",
      "signals": "Wake-up detector -> Shift and compare: w_shift_en; Shift and compare -> Wake-up detector: w_wake_match"
    },
    {
      "id": "HLD",
      "name": "Address found",
      "category": "Internal",
      "active": "Wake-up detector starts",
      "signals": "Wake-up detector -> Hold and request: w_hold_set"
    },
    {
      "id": "WRST",
      "name": "Reset",
      "category": "Internal",
      "active": "Reset control starts",
      "signals": "Reset control -> Hold and request: w_rst_n_wake"
    },
    {
      "id": "PIN",
      "name": "Pin clocks, levels",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_clk_scl, i_clk_sda_n, i_scl_pin, i_sda_pin"
    },
    {
      "id": "CFG",
      "name": "Own addresses",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cfg_a_en, i_cfg_a_ten, i_cfg_a_mask, i_cfg_a_addr, i_cfg_gc_en, i_cfg_host_en, i_cfg_arp_en"
    },
    {
      "id": "BYTE",
      "name": "Address byte",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_wake_byte"
    },
    {
      "id": "ARM",
      "name": "Arm",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_wake_arm"
    },
    {
      "id": "SCAN",
      "name": "Scan reset",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_dft_scan_mode, i_rst_n_dft_scan"
    },
    {
      "id": "HOLD",
      "name": "Hold, request",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_wake_hold, o_wake_scl_low, o_wake_req"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_tgt_wake. Source: `figures/m_i2c_tgt_wake_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_scl` | input | 1 | clock | CLK-SCL | Pin level | SCL pin after the scan multiplexer | Scan clock multiplexer of the top |
| `i_clk_sda_n` | input | 1 | clock | CLK-SDA | Pin level | Inverted SDA pin after the scan multiplexer | Clock inverter and scan clock multiplexer of the top |
| `i_rst_n_core` | input | 1 | reset | Asynchronous | 0 in reset | Core reset, active low | u_rst_core |
| `i_rst_n_dft_scan` | input | 1 | reset | Asynchronous | 1 | Scan reset, active low | Parent port |
| `i_dft_scan_mode` | input | 1 | static | Asynchronous | 0 | Scan mode | Parent port |
| `i_scl_pin` | input | 1 | level | Asynchronous | Pin level | SCL level for the START and STOP check | Parent `i_pad_scl` |
| `i_sda_pin` | input | 1 | level | Asynchronous | Pin level | SDA level for the shift register | Parent `i_pad_sda` |
| `i_wake_arm` | input | 1 | level | CLK-CORE | 0 | 1 = the detector searches | u_tgt `o_wake_arm` |
| `o_wake_hold` | output | 1 | level | CLK-SCL | 0 | An own address was found | u_tgt `i_wake_hold` |
| `o_wake_byte` | output | 8 | data, stable while wake_hold = 1 | CLK-SCL | Not reset | Received address byte | u_tgt `i_wake_byte` |
| `o_wake_scl_low` | output | 1 | level | CLK-SCL | 0 | 1 = hold SCL low | OR cell of the SCL enable in the top |
| `o_wake_req` | output | 1 | level | CLK-SCL | 0 | Request for the core clock | Parent port |
| `i_cfg_a_en` | input | PARA_TGT_ADDR_NUM | static | CLK-CORE | Workbook | Own addresses, stable while the detector is armed (CDC-004) | u_csr `o_i2c_t_addr_a_en`, u_tgt `i_cfg_a_en` |
| `i_cfg_a_ten` | input | PARA_TGT_ADDR_NUM | static | CLK-CORE | Workbook | Own addresses, stable while the detector is armed (CDC-004) | u_csr `o_i2c_t_addr_a_ten`, u_tgt `i_cfg_a_ten` |
| `i_cfg_a_mask` | input | PARA_TGT_ADDR_NUM x 10 | static | CLK-CORE | Workbook | Own addresses, stable while the detector is armed (CDC-004) | u_csr `o_i2c_t_addr_a_mask`, u_tgt `i_cfg_a_mask` |
| `i_cfg_a_addr` | input | PARA_TGT_ADDR_NUM x 10 | static | CLK-CORE | Workbook | Own addresses, stable while the detector is armed (CDC-004) | u_csr `o_i2c_t_addr_a_addr`, u_tgt `i_cfg_a_addr` |
| `i_cfg_gc_en` | input | 1 | static | CLK-CORE | Workbook | Own addresses, stable while the detector is armed (CDC-004) | u_csr `o_i2c_t_ctrl_gc_en`, u_tgt `i_cfg_gc_en` |
| `i_cfg_host_en` | input | 1 | static | CLK-CORE | Workbook | Own addresses, stable while the detector is armed (CDC-004) | u_csr `o_i2c_t_ctrl_host_en`, u_tgt `i_cfg_host_en` |
| `i_cfg_arp_en` | input | 1 | static | CLK-CORE | Workbook | Own addresses, stable while the detector is armed (CDC-004) | u_csr `o_i2c_t_ctrl_arp_en`, u_tgt `i_cfg_arp_en` |

The table was made from the ports of the RTL file; the pin clocks and the hold are connected as in TOP DEC-029. Ports of one group have the function text of the group.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| PIN, Pin clocks, levels | `i_clk_scl`, `i_clk_sda_n`, `i_scl_pin`, `i_sda_pin` | Peer | Clocks after the scan multiplexers of the top; pin levels as data |
| CFG, Own addresses | `i_cfg_*` | Peer | Stable while armed, CDC-004 |
| BYTE, Address byte | `o_wake_byte` | This module | Stable while `o_wake_hold` = 1 |
| ARM, Arm | `i_wake_arm` | Peer | Level, CDC-005 |
| SCAN, Scan reset | `i_dft_scan_mode`, `i_rst_n_dft_scan` | Peer | Static in functional mode |
| HOLD, Hold, request | `o_wake_hold`, `o_wake_scl_low`, `o_wake_req` | This module | Level, cleared by `i_wake_arm` = 0 |

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_EN_WAKE` | 1 | 0, 1 | m_i2c_tgt_wake |
| `PARA_TGT_ADDR_NUM` | 4 | 1 to 4 | Comparators and `i2c_t_addr` entries |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

### 7.1 Wake-up detector

Finds an own address with SCL as the only clock. Clock CLK-SCL. The transition priorities are in TOP section 10.1.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_WAKE_SRCH | Waits for a START | None | BITS: `w_start_seen` |
| ENUM_ST_WAKE_BITS | Shifts in one bit at each rising edge of SCL | Shift register, bit counter | HOLD: `w_bit8 && w_wake_match && !w_start_seen`<br>MISS: `w_bit8 && !w_wake_match && !w_start_seen`<br>SRCH: `w_stop_seen && !w_start_seen` |
| ENUM_ST_WAKE_HOLD | Holds SCL low and asks for the core clock | `o_wake_scl_low` = 1, `o_wake_req` = 1 | None |
| ENUM_ST_WAKE_MISS | Ignores the frame | None | BITS: `w_start_seen`<br>SRCH: `w_stop_seen && !w_start_seen` |

![FSM state diagram: Wake-up detector](figures/i2c_fsm_wake.svg)

```json
{
  "page_name": "FSM_WAKE",
  "out_name": "i2c_fsm_wake.drawio",
  "function": "Wake-up detector",
  "initial": "ENUM_ST_WAKE_SRCH",
  "reset": {
    "signal": "w_rst_n_wake",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_WAKE_SRCH",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_WAKE_BITS",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_WAKE_HOLD",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_WAKE_MISS",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_WAKE_SRCH",
      "dst": "ENUM_ST_WAKE_SRCH",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_BITS",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_HOLD",
      "dst": "ENUM_ST_WAKE_HOLD",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_MISS",
      "dst": "ENUM_ST_WAKE_MISS",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_SRCH",
      "dst": "ENUM_ST_WAKE_BITS",
      "label": "START",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_HOLD",
      "label": "own address",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_MISS",
      "label": "other address",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_SRCH",
      "label": "STOP",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_MISS",
      "dst": "ENUM_ST_WAKE_BITS",
      "label": "repeated START",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_MISS",
      "dst": "ENUM_ST_WAKE_SRCH",
      "label": "STOP",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "START",
      "expression": "w_start_seen"
    },
    {
      "label": "own address",
      "expression": "w_bit8 && w_wake_match && !w_start_seen"
    },
    {
      "label": "other address",
      "expression": "w_bit8 && !w_wake_match && !w_start_seen"
    },
    {
      "label": "STOP",
      "expression": "w_stop_seen && !w_start_seen"
    },
    {
      "label": "repeated START",
      "expression": "w_start_seen"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_WAKE_SRCH": [
        900,
        300
      ],
      "ENUM_ST_WAKE_BITS": [
        1728,
        300
      ],
      "ENUM_ST_WAKE_HOLD": [
        2556,
        300
      ],
      "ENUM_ST_WAKE_MISS": [
        1728,
        762
      ]
    }
  }
}
```

*Figure 7-1. FSM state diagram: Wake-up detector. Source: `figures/i2c_fsm_wake.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01 | success: START and STOP make toggles that the next falling edge of SCL reads | SCL, SDA, START toggle, STOP toggle, last START toggle, state | [MWF-01](figures/i2c_tgt_wake_wf_toggle.svg) |
| MWF-02 | MFN-03 | corner: address of another device: the detector stays silent and catches the repeated START | SCL, SDA, bits, state, o_wake_scl_low, o_wake_req | [MWF-02](figures/i2c_tgt_wake_wf_miss.svg) |
| WF-022 | MFN-02, MFN-04 | TOP section 10.3: wake-up on an own address without the core clock | phase, SCL, SDA, detector, o_wake_scl_low, o_wake_req, core clock, handover, w_tgt_scl | [WF-022](../figures/i2c_wf_wake.svg) |
| WF-029 | MFN-03 | TOP section 10.3: corner: a STOP instead of the last address bit | phase, SCL, SDA, detector, bits, o_wake_scl_low, o_wake_req, core clock | [WF-029](../figures/i2c_wf_wake_stop.svg) |

![MWF-01: START and STOP make toggles that the next falling edge of SCL reads](figures/i2c_tgt_wake_wf_toggle.svg)

```wavedrom
{
 "signal": [
  [
   "Pins",
   {
    "name": "SCL",
    "wave": "1.0101|01..01"
   },
   {
    "name": "SDA",
    "wave": "101.0.|..10.."
   }
  ],
  [
   "SDA clock",
   {
    "name": "START toggle",
    "wave": "01....|...0.."
   },
   {
    "name": "STOP toggle",
    "wave": "0.....|..1..."
   }
  ],
  [
   "SCL clock",
   {
    "name": "last START toggle",
    "wave": "0.1...|....0."
   },
   {
    "name": "state",
    "wave": "=.=...|=...=.",
    "data": [
     "SRCH",
     "BITS",
     "MISS",
     "BITS"
    ]
   }
  ]
 ],
 "head": {
  "text": "MWF-01: START and STOP make toggles that the next falling edge of SCL reads"
 },
 "foot": {
  "text": "One cell is half an SCL period."
 },
 "config": {
  "hscale": 1
 }
}
```

![MWF-02: the detector stays silent and catches the repeated START](figures/i2c_tgt_wake_wf_miss.svg)

```wavedrom
{
 "signal": [
  [
   "Pins",
   {
    "name": "SCL",
    "wave": "010101|01.01"
   },
   {
    "name": "SDA",
    "wave": "1.0.1.|..0.."
   }
  ],
  [
   "Detector",
   {
    "name": "bits",
    "wave": "==.=x.|...==",
    "data": [
     "6",
     "7",
     "8",
     "0",
     "1"
    ]
   },
   {
    "name": "state",
    "wave": "=...=.|...=.",
    "data": [
     "BITS",
     "MISS",
     "BITS"
    ]
   },
   {
    "name": "o_wake_scl_low",
    "wave": "0.....|....."
   },
   {
    "name": "o_wake_req",
    "wave": "0.....|....."
   }
  ]
 ],
 "head": {
  "text": "MWF-02: the detector stays silent and catches the repeated START"
 },
 "foot": {
  "text": "One cell is half an SCL period."
 },
 "config": {
  "hscale": 1
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_t_addr`, `i2c_t_ctrl.host_en`, `i2c_t_ctrl.gc_en`, `i2c_t_ctrl.arp_en` | as in the workbook | Addresses to search |
| `i2c_config.filt_an` | rw | Software confirms the analog filter that the detector needs (PADREQ-03) |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-SCL | 1 MHz, shortest high time 260 ns | 15 gates | Shift register to state, DP-011: about 13 levels, counted from the structure | Within target: half an SCL period is at least 260 ns |

Area and power estimate: about 20 flops, at the default parameters. Flops hold their value when their block is idle. The measured gate depth is in TOP section 13.2.

## 11. Reset, errors and corner cases

- A START that is seen before the next falling edge clears the bit count, also after a STOP in the same high phase.
- The STOP edge of SCL counts as a bit; without a following START the count is cleared at the next frame.
- The toggles have no defined value after the arming. The detector takes them as its last values in reset, because all flops are reset together.
- A High-speed controller code is an address without a match, so High-speed frames are ignored.
- The hold is released only by the core, so the frame is never given free without a clock.
- Core reset releases SCL at once.

**Behavior fixed while the RTL was written (TOP DEC-022):**

- **First byte of a 10-bit read** does not wake the core, because the full address was in an earlier frame.
- **Alert response address** does not wake the core.
- **Address byte** is 0 after reset.

**Safety build:** with `PARA_ASIL_TARGET` = 2 the module exists twice, each with its own clock inverter, scan clock multiplexers and hold synchronizer. Both get the same settings and the same `i_wake_arm`. Either one can hold SCL and request the clock. m_i2c_sfty_mon compares the results (M10). The module itself does not change.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation: TEST-010 | SDA edge while SCL is high: toggle flop |
| MFN-02 | Simulation: TEST-010 | Eighth bit of the first byte: SCL held low and request |
| MFN-03 | Simulation: TEST-010 | No match: silent until the next START |
| MFN-04 | Simulation: TEST-022 | `i_wake_arm` = 0: all flops in reset |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis when a library is chosen | IP owner | Open |

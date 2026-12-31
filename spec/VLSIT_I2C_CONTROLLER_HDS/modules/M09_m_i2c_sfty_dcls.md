---
module: "m_i2c_sfty_dcls"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M09. m_i2c_sfty_dcls module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL file is `rtl/m_i2c_sfty_dcls.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_sfty_dcls` |
| Parent and instance names | m_i2c_top / u_sfty_dcls |
| Purpose | Runs second copies of the engines, and for ASIL D of the host and pad logic, and compares them with the main copies. |
| TOP requirements implemented | REQ-SAFE-008, REQ-SAFE-009, REQ-SAFE-014 |
| Clock and reset domains | CLK-CORE with `i_rst_n_core`; no other clock and no asynchronous input |

The module border is the border of the lockstep: every port belongs to CLK-CORE, and the module contains no synchronizer, no library clock cell and no signal of another domain.

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Copies of m_i2c_ctrl_cmd, m_i2c_ctrl_bit and m_i2c_tgt | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-008 |
| MF-02 | Copies of m_i2c_host without queues and of m_i2c_pad | `PARA_ASIL_TARGET` = 2 | REQ-SAFE-009 |
| MF-03 | Two cycles between the copies | Always | REQ-SAFE-008 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Compare the engines | Every cycle | `o_ev_dcls_eng` with the group | 2 for the delay, 2 for the compare | REQ-SAFE-008 |
| MFN-02 | Compare host and pad logic | Every cycle | `o_ev_dcls_host` with the group | 2 for the delay, 2 for the compare | REQ-SAFE-009 |
| MFN-03 | Start after reset | Release of `i_rst_n_core` | Copies start 2 cycles later, compare 4 cycles later | 4 | REQ-SAFE-008 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Input delay and reset | function | Delays all inputs of the main copies by 2 cycles, releases the reset of the copies 2 cycles later and masks the compare for 4 cycles. | Two stages for all inputs, reset flops (2), mask counter (3) | port group MIN | reg_in_eng_d2, w_rst_n_copy (u_copy_cmd, u_copy_bit, u_copy_tgt); reg_in_hp_d2, w_rst_n_copy (u_copy_host, u_copy_pad) |
| u_copy_cmd, u_copy_bit, u_copy_tgt | instance (`m_i2c_ctrl_cmd, m_i2c_ctrl_bit, m_i2c_tgt`) | Second copies of the three engines with the parameters of the main copies. | See M02, M03, M04 | reg_in_eng_d2, w_rst_n_copy (Input delay and reset) | w_out_eng_copy (Compare engines) |
| Compare engines | function | Delays the outputs of the main engines by 2 cycles and compares each group with its copy (DP-015). | Two stages for all outputs, one flop for four compared bits, error flops (3) | w_out_eng_copy (u_copy_cmd, u_copy_bit, u_copy_tgt); port group MOE | reg_err_eng (Group and injection) |
| u_copy_host, u_copy_pad | instance (`m_i2c_host, m_i2c_pad`) | Second copies of the host logic with `PARA_COPY` = 1 and of the pad logic. Built for ASIL D only. | See M01, M06 | reg_in_hp_d2, w_rst_n_copy (Input delay and reset) | w_out_hp_copy (Compare host and pad) |
| Compare host and pad | function | As the compare of the engines, for the two copies of ASIL D. | Two stages for all outputs, one flop for four compared bits, error flops (2) | w_out_hp_copy (u_copy_host, u_copy_pad); port group MOH | reg_err_hp (Group and injection) |
| Group and injection | function | Joins the error flops, gives the number of the first group and inverts one compared bit for an injection. | Group (3) | reg_err_eng (Compare engines); reg_err_hp (Compare host and pad); port group INJ | port group EVT |

The port groups are listed in section 5.2. 

### 4.2 Block diagram

![Block diagram of m_i2c_sfty_dcls](figures/m_i2c_sfty_dcls_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_sfty_dcls_block_diagram.drawio",
  "table_suffix": "M_I2C_SFTY_DCLS",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_sfty_dcls",
      "(m_i2c_sfty_dcls)"
    ],
    "block_label": [
      "u_sfty_dcls",
      "(m_i2c_sfty_dcls)"
    ],
    "block_row": [
      "m_i2c_sfty_dcls",
      "Runs second copies of the engines, and for ASIL D of the host and pad logic, and compares them with the main copies.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_sfty_dcls frame",
    "Runs second copies of the engines, and for ASIL D of the host and pad logic, and compares them with the main copies.",
    "Section 1"
  ],
  "frame_interfaces": [
    "MIN",
    "MOE",
    "MOH",
    "INJ",
    "EVT"
  ],
  "blocks": [
    {
      "key": "dly",
      "label": [
        "Input delay and reset",
        "(function)"
      ],
      "width": 220,
      "row": 0,
      "col": 0,
      "row_name": "Input delay and reset (function)",
      "function": "Delays all inputs of the main copies by 2 cycles, releases the reset of the copies 2 cycles later and masks the compare for 4 cycles.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "eng",
      "label": [
        "u_copy_cmd, u_copy_bit, u_copy_tgt",
        "(m_i2c_ctrl_cmd, m_i2c_ctrl_bit, m_i2c_tgt)"
      ],
      "width": 420,
      "row": 0,
      "col": 1,
      "row_name": "u_copy_cmd, u_copy_bit, u_copy_tgt (m_i2c_ctrl_cmd, m_i2c_ctrl_bit, m_i2c_tgt)",
      "function": "Second copies of the three engines with the parameters of the main copies.",
      "source": "Section 4.1"
    },
    {
      "key": "cpe",
      "label": [
        "Compare engines",
        "(function)"
      ],
      "width": 200,
      "row": 0,
      "col": 2,
      "row_name": "Compare engines (function)",
      "function": "Delays the outputs of the main engines by 2 cycles and compares each group with its copy (DP-015).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "hp",
      "label": [
        "u_copy_host, u_copy_pad",
        "(m_i2c_host, m_i2c_pad)"
      ],
      "width": 220,
      "row": 1,
      "col": 0,
      "row_name": "u_copy_host, u_copy_pad (m_i2c_host, m_i2c_pad)",
      "function": "Second copies of the host logic with `PARA_COPY` = 1 and of the pad logic. Built for ASIL D only.",
      "source": "Section 4.1"
    },
    {
      "key": "cph",
      "label": [
        "Compare host and pad",
        "(function)"
      ],
      "width": 220,
      "row": 1,
      "col": 1,
      "row_name": "Compare host and pad (function)",
      "function": "As the compare of the engines, for the two copies of ASIL D.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "grp",
      "label": [
        "Group and injection",
        "(function)"
      ],
      "width": 200,
      "row": 1,
      "col": 2,
      "row_name": "Group and injection (function)",
      "function": "Joins the error flops, gives the number of the first group and inverts one compared bit for an injection.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "DIN",
      "src": "dly",
      "src_side": "R",
      "dst": "eng",
      "dst_side": "L"
    },
    {
      "id": "DIH",
      "src": "dly",
      "src_side": "B",
      "dst": "hp",
      "dst_side": "T"
    },
    {
      "id": "OE",
      "src": "eng",
      "src_side": "R",
      "dst": "cpe",
      "dst_side": "L"
    },
    {
      "id": "OH",
      "src": "hp",
      "src_side": "R",
      "dst": "cph",
      "dst_side": "L"
    },
    {
      "id": "ERE",
      "src": "cpe",
      "src_side": "B",
      "dst": "grp",
      "dst_side": "T"
    },
    {
      "id": "ERH",
      "src": "cph",
      "src_side": "R",
      "dst": "grp",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "MIN",
      "block": "dly",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "MIN",
        "Inputs of the main copies"
      ]
    },
    {
      "id": "MOE",
      "block": "cpe",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "MOE",
        "Engine outputs"
      ]
    },
    {
      "id": "MOH",
      "block": "cph",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "MOH",
        "Outputs of host and pad"
      ]
    },
    {
      "id": "INJ",
      "block": "grp",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "INJ",
        "Injection"
      ]
    },
    {
      "id": "EVT",
      "block": "grp",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "EVT",
        "Events"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "DIN",
      "name": "Delayed inputs of the engines",
      "category": "Internal",
      "active": "Input delay and reset starts",
      "signals": "Input delay and reset -> u_copy_cmd, u_copy_bit, u_copy_tgt: reg_in_eng_d2, w_rst_n_copy"
    },
    {
      "id": "DIH",
      "name": "Delayed inputs of host and pad",
      "category": "Internal",
      "active": "Input delay and reset starts",
      "signals": "Input delay and reset -> u_copy_host, u_copy_pad: reg_in_hp_d2, w_rst_n_copy"
    },
    {
      "id": "OE",
      "name": "Outputs of the engine copies",
      "category": "Internal",
      "active": "u_copy_cmd, u_copy_bit, u_copy_tgt starts",
      "signals": "u_copy_cmd, u_copy_bit, u_copy_tgt -> Compare engines: w_out_eng_copy"
    },
    {
      "id": "OH",
      "name": "Outputs of host and pad copies",
      "category": "Internal",
      "active": "u_copy_host, u_copy_pad starts",
      "signals": "u_copy_host, u_copy_pad -> Compare host and pad: w_out_hp_copy"
    },
    {
      "id": "ERE",
      "name": "Error flops of the engines",
      "category": "Internal",
      "active": "Compare engines starts",
      "signals": "Compare engines -> Group and injection: reg_err_eng"
    },
    {
      "id": "ERH",
      "name": "Error flops of host and pad",
      "category": "Internal",
      "active": "Compare host and pad starts",
      "signals": "Compare host and pad -> Group and injection: reg_err_hp"
    },
    {
      "id": "MIN",
      "name": "Inputs of the main copies",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_in_cmd, i_in_bit, i_in_tgt, i_in_host, i_in_pad"
    },
    {
      "id": "MOE",
      "name": "Engine outputs",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_out_cmd, i_out_bit, i_out_tgt"
    },
    {
      "id": "MOH",
      "name": "Outputs of host and pad",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_out_host, i_out_pad"
    },
    {
      "id": "INJ",
      "name": "Injection",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_inj_dcls_eng, i_inj_dcls_host, i_inj_chk_sel"
    },
    {
      "id": "EVT",
      "name": "Events",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_ev_dcls_eng, o_ev_dcls_host, o_dcls_grp, o_inj_done"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_sfty_dcls. Source: `figures/m_i2c_sfty_dcls_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_core` | input | 1 | clock | CLK-CORE | None | Core clock | Parent port |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Reset of the core domain | u_rst_core |
| `o_rst_n_dly` | output | 1 | reset | CLK-CORE | 0 in reset | Core reset, released 2 cycles later | Scan multiplexer `u_dont_touch_rst_copy` of the parent |
| `i_rst_n_copy` | input | 1 | reset | CLK-CORE | 0 in reset | Reset of the copies: `o_rst_n_dly`, or the core reset in scan mode | `u_dont_touch_rst_copy` |
| `i_in_cmd` | input | Inputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_ctrl_cmd | All ports of u_ctrl_cmd except clock and reset |
| `i_out_cmd` | input | Outputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_ctrl_cmd | All ports of u_ctrl_cmd except clock and reset |
| `i_in_bit` | input | Inputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_ctrl_bit | All ports of u_ctrl_bit except clock and reset |
| `i_out_bit` | input | Outputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_ctrl_bit | All ports of u_ctrl_bit except clock and reset |
| `i_in_tgt` | input | Inputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_tgt | All ports of u_tgt except clock and reset |
| `i_out_tgt` | input | Outputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_tgt | All ports of u_tgt except clock and reset |
| `i_in_host` | input | Inputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_host | All ports of u_host except clock and reset |
| `i_out_host` | input | Outputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_host | All ports of u_host except clock and reset |
| `i_in_pad` | input | Inputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_pad | All ports of u_pad except clock and reset |
| `i_out_pad` | input | Outputs of the block | level | CLK-CORE | As the main copy | Inputs and outputs of u_pad | All ports of u_pad except clock and reset |
| `i_inj_dcls_eng` | input | 1 | level | CLK-CORE | 0 | Accepted injections | u_sfty_mon `o_inj` |
| `i_inj_dcls_host` | input | 1 | level | CLK-CORE | 0 | Accepted injections | u_sfty_mon `o_inj` |
| `i_inj_chk_sel` | input | 5 | static | CLK-CORE | 0 | Group that gets the difference: command, bit, target engine (0 to 2), or host, pad (0, 1) | u_csr `o_i2c_sfty_inj_chk_sel` |
| `o_inj_done` | output | 2 | pulse, 1 cycle each | CLK-CORE | 0 | The injection was used | u_sfty_mon `i_inj_done` |
| `o_ev_dcls_eng` | output | 1 | level | CLK-CORE | 0 | A copy differs | u_sfty_mon |
| `o_ev_dcls_host` | output | 1 | level | CLK-CORE | 0 | A copy differs | u_sfty_mon |
| `o_dcls_grp` | output | 3 | data, valid with an event | CLK-CORE | 0 | Group of the first difference, coding of `i2c_sfty_sts.dcls_grp` | u_sfty_mon |

The width of the ten buses is the sum of the ports of the block; the RTL uses one packed structure for each bus. The table agrees with the RTL.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| MIN, Inputs of the main copies | `i_in_cmd`, `i_in_bit`, `i_in_tgt`, `i_in_host`, `i_in_pad` | Peer | Levels, taken in every cycle |
| MOE, Engine outputs | `i_out_cmd`, `i_out_bit`, `i_out_tgt` | Peer | Levels, taken in every cycle |
| MOH, Outputs of host and pad | `i_out_host`, `i_out_pad` | Peer | Levels, taken in every cycle |
| INJ, Injection | `i_inj_dcls_eng`, `i_inj_dcls_host`, `i_inj_chk_sel` | Peer | Level until `o_inj_done` |
| EVT, Events | `o_ev_dcls_eng`, `o_ev_dcls_host`, `o_dcls_grp`, `o_inj_done` | This module | The events stay 1 while the copies differ |

- **Each copy gets the inputs of its own main block**, not the outputs of another copy. A fault in one block is therefore reported for this block first.
- **Queues:** `i_in_host` holds the read data, full and empty of the library queues, and `i_out_host` the queue writes and pops. The queue memory itself is not copied.
- **Scan mode:** `i_dft_scan_mode` of the pad copy is tied to 0 and `o_scan_off` is not compared, because scan mode is not a signal of CLK-CORE.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_ASIL_TARGET` | 0 | 0, 1, 2 as in TOP section 8 | 1 builds the engine copies; 2 also the host and pad copies |
| All other parameters of TOP section 8 | As TOP | As TOP | Passed to the copies unchanged |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

None: the module has no state machine of its own. The state machines of the copies are described in M02, M03 and M04.

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-03 | corner: the compare starts after the reset of the second copy | i_clk_core, i_rst_n_core, w_rst_n_copy, main, 2 late, output, w_cmp_on, o_dcls_err | [MWF-01](figures/m_i2c_sfty_dcls_wf_reset.svg) |
| WF-036 | MFN-01 | TOP section 10.3: a fault in the main copy | main output, second copy, difference, alarm | [WF-036](../figures/i2c_wf_sfty_dcls.svg) |

![MWF-01: the compare starts after the reset of the second copy](figures/m_i2c_sfty_dcls_wf_reset.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p......."
   }
  ],
  [
   "Main copy",
   {
    "name": "i_rst_n_core",
    "wave": "01......"
   }
  ],
  [
   "Second copy",
   {
    "name": "w_rst_n_copy",
    "wave": "0..1...."
   }
  ],
  [
   "Main copy delay",
   {
    "name": "main, 2 late",
    "wave": "=.....==",
    "data": [
     "reset",
     "S1",
     "S2"
    ]
   }
  ],
  [
   "Second copy out",
   {
    "name": "output",
    "wave": "=.....==",
    "data": [
     "reset",
     "S1",
     "S2"
    ]
   }
  ],
  [
   "Compare",
   {
    "name": "w_cmp_on",
    "wave": "0....1.."
   },
   {
    "name": "o_dcls_err",
    "wave": "0......."
   }
  ]
 ],
 "head": {
  "text": "MWF-01: the compare starts after the reset of the second copy"
 },
 "foot": {
  "text": "The reset of the second copy is released 2 cycles later. The compare is masked for 4 cycles."
 },
 "config": {
  "hscale": 2
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_sfty_inj.inj_dcls_eng`, `inj_dcls_host` | rwi | Injection |
| `i2c_sfty_raw.alm_dcls_eng`, `alm_dcls_host` | w1c | Set by the events |
| `i2c_sfty_sts.dcls_grp` | ro | First group |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Compare of one block, DP-015: 9 levels, counted from the structure | Within target |

Area estimate: about the size of the copied blocks plus two flops for each input and output. It is the largest part of a safety build.

## 11. Reset, errors and corner cases

- While `i_rst_n_core` = 0 all delay flops are 0 and no event is given.
- The reset of the copies must be late by exactly the 2 cycles of the input delay. It comes from two plain flops. A reset synchronizer of the library is not used, because its latency is not fixed in its simulation model and because the core reset is already released with this clock. Only the multiplexer for scan mode is outside, in the top (RST-04 of the design rule).
- The compare starts 4 cycles after the release, when both copies have left reset and the delay flops hold valid data. The result of the first compared cycle reaches the error flops one cycle later.
- The compare has two steps, because the outputs of the copies are already behind up to 13 levels of logic.
- A signal that is unknown after reset in the RTL must not reach a compare; every flop of the copied blocks therefore has a reset, or its output is compared only while it is valid.
- A difference in an internal state is found when it reaches an output of the block.
- After a real difference the event stays or comes again. Only the core reset makes the copies equal.
- For an injection one compared bit of the selected group is inverted for one cycle. Without the controller role selection 0 is the target engine. A group that is not built drops the injection.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Fault injection: TEST-031 | Stuck-at and flips in both copies of each engine |
| MFN-02 | Fault injection: TEST-031 | The same for host and pad, ASIL D |
| MFN-03 | Simulation: TEST-022, TEST-031 | No event in or after reset without a fault |
| Clock domain | CDC analysis | No crossing starts or ends in this module |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis | IP owner | Open |
| MOI-03 | Flops without a reset in the copied blocks | IP owner | Closed 2026-12-26: every flop of the copied blocks has a reset. The read data of the queue memory have none and are compared only behind their valid flag |

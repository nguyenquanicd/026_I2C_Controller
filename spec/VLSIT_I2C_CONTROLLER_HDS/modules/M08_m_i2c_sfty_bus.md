---
module: "m_i2c_sfty_bus"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M08. m_i2c_sfty_bus module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL file is `rtl/m_i2c_sfty_bus.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_sfty_bus` |
| Parent and instance names | m_i2c_top / u_sfty_bus |
| Purpose | Moves each APB access to the core clock, checks its code there, and makes the code of the answer from a second read path. It also checks the words that software writes to the queues, the action registers and the raw interrupt bits. |
| TOP requirements implemented | REQ-SAFE-006, REQ-SAFE-007, REQ-SAFE-014, REQ-SAFE-018, REQ-SAFE-019, REQ-CLK-001 |
| Clock and reset domains | CLK-APB with `i_rst_n_apb`; CLK-CORE with `i_rst_n_core` |

The module stands between u_glue and u_csr. The register block then gets `i_clk_core` on both clock ports and `PARA_ASYNCHRONOUS` = 0 (TOP DEC-027). Without a safety build the module is not built and u_glue is connected to u_csr directly.

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Own crossing of the APB access | `PARA_ASIL_TARGET` = 1 or 2 | REQ-CLK-001 |
| MF-02 | Check of address, control and data before the register block | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-006 |
| MF-03 | Read code from a second read multiplexer | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-006 |
| MF-04 | Inverted copy of the protected registers with its own write decoder | `PARA_ASIL_TARGET` = 2 | REQ-SAFE-007 |
| MF-05 | Check of each word that software writes to a queue | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-018 |
| MF-06 | Check of the action registers `i2c_ctrl_act`, `i2c_t_ack`, `i2c_t_wake` and `i2c_t_alert`, and of the raw interrupt bits | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-019 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Make a checked access | Right code | One access at the register block, answer with its code | 8 core and 5 APB cycles (estimate) | REQ-SAFE-006 |
| MFN-02 | Refuse an access | Wrong code | No select, PSLVERR, `o_ev_edc` | 6 core and 5 APB cycles (estimate) | REQ-SAFE-006 |
| MFN-03 | Check the write event | Taken write, register event of the register block | `o_ev_edc` when the address is not the held one, when the event comes without a taken write, or when a register that can be written and read gives no event | 2 | REQ-SAFE-006, REQ-SAFE-019 |
| MFN-04 | Make the read code | Read access | CRC over address and second word | 2 | REQ-SAFE-006 |
| MFN-05 | Compare the register copy | Every cycle | `o_ev_shadow` | 2 | REQ-SAFE-007 |
| MFN-06 | Check a queue word | Taken write of `i2c_cmd`, `i2c_tx` or `i2c_t_tx`, or a word written to one of their queues | `o_ev_edc` when the word is wrong, lost, extra or in the wrong queue | 4 after the taken write | REQ-SAFE-018 |
| MFN-07 | Check the action and raw interrupt bits | Every cycle | `o_ev_edc` when a bit differs from the value that follows from the held access and the sets and clears of hardware | 2 | REQ-SAFE-019 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| APB capture | function | Holds one access with its code from the setup phase to the answer, gives PREADY, and holds the answer. | Access (63), answer (41), request toggle | port group APB | reg_req_tgl (u_sync_req, u_sync_ack); reg_acc (Code check); port group RSP |
| u_sync_req, u_sync_ack | instance (`m_vlsit_afifo_cell_sync`) | Two synchronizers: request toggle to CLK-CORE, acknowledge toggle to CLK-APB. | See 000_Common | reg_req_tgl (APB capture) | w_req_new (Access control) |
| Register copy | function | Keeps the inverted value of each protected register. Software writes use the held checked access and an own decoder; hardware loads use the load ports. | 31 registers of up to 32 bits, compare flops (32) | port group LOAD | reg_copy_n (Second read path) |
| Code check | function | Makes the CRC over the held address, control and data and compares it with the held code (DP-013). | Result flop | reg_acc (APB capture); port group INJ | w_code_ok (Access control) |
| Access control | function | State machine that makes the access at the register block (section 7) and checks the reported write event. | State (3), acknowledge toggle | w_req_new (u_sync_req, u_sync_ack); w_code_ok (Code check) | w_acc_addr, w_code_en (Second read path); port group CSR; port group EVT |
| Second read path | function | Selects the word of the held address a second time and makes the read code (DP-014). For ASIL D it reads the inverted copy where one exists. | Second word (32), code (8) | w_acc_addr, w_code_en (Access control); reg_copy_n (Register copy); port group VAL | None |
| Software write check | function | Compares each word that software writes to a queue, at the write stage of the queue, with the held access, and checks that the right queue gets exactly one word (DP-017). It also makes the next value of the action bits and of the raw interrupt bits a second time and compares it in every cycle (DP-018). | Expected queue (3), results (6), expected action bits (14), expected interrupt bits (34), result, delay flops (2) | o_wr_take, o_csr_paddr, o_csr_pwdata (Access control); port groups QUE and ACT | Results (Access control, not drawn) |

The port groups are listed in section 5.2. The answer from the second read path to the APB capture and the events of the register copy and of the software write check to the access control, and the register select from the second read path to the access control, are not drawn.

### 4.2 Block diagram

![Block diagram of the module.](figures/m_i2c_sfty_bus_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_sfty_bus_block_diagram.drawio",
  "table_suffix": "M_I2C_SFTY_BUS",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_sfty_bus",
      "(m_i2c_sfty_bus)"
    ],
    "block_label": [
      "u_sfty_bus",
      "(m_i2c_sfty_bus)"
    ],
    "block_row": [
      "m_i2c_sfty_bus",
      "Moves each APB access to the core clock, checks its code there, and makes the code of the answer from a second read path.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_sfty_bus frame",
    "Moves each APB access to the core clock, checks its code there, and makes the code of the answer from a second read path.",
    "Section 1"
  ],
  "frame_interfaces": [
    "APB",
    "RSP",
    "CSR",
    "EVT",
    "INJ",
    "VAL",
    "LOAD",
    "QUE",
    "ACT"
  ],
  "blocks": [
    {
      "key": "cap",
      "label": [
        "APB capture",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 0,
      "row_name": "APB capture (function)",
      "function": "Holds one access with its code from the setup phase to the answer, gives PREADY, and holds the answer.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "syn",
      "label": [
        "u_sync_req, u_sync_ack",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 260,
      "row": 0,
      "col": 1,
      "row_name": "u_sync_req, u_sync_ack (m_vlsit_afifo_cell_sync)",
      "function": "Two synchronizers: request toggle to CLK-CORE, acknowledge toggle to CLK-APB.",
      "source": "Section 4.1"
    },
    {
      "key": "cpy",
      "label": [
        "Register copy",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 2,
      "row_name": "Register copy (function)",
      "function": "Keeps the inverted value of each protected register. Software writes use the held checked access and an own decoder; hardware loads use the load ports.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "chk",
      "label": [
        "Code check",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 0,
      "row_name": "Code check (function)",
      "function": "Makes the CRC over the held address, control and data and compares it with the held code (DP-013).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "fsm",
      "label": [
        "Access control",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 1,
      "row_name": "Access control (function)",
      "function": "State machine that makes the access at the register block (section 7) and checks the reported write event.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "rd2",
      "label": [
        "Second read path",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 2,
      "row_name": "Second read path (function)",
      "function": "Selects the word of the held address a second time and makes the read code (DP-014). For ASIL D it reads the inverted copy where one exists.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "wck",
      "label": [
        "Software write check",
        "(function)"
      ],
      "width": 180,
      "row": 2,
      "col": 2,
      "row_name": "Software write check (function)",
      "function": "Compares each word that software writes to a queue, at the write stage of the queue, with the held access, and checks that the right queue gets exactly one word (DP-017). It also makes the next value of the action bits and of the raw interrupt bits a second time and compares it in every cycle (DP-018).",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "TGL",
      "src": "cap",
      "src_side": "R",
      "dst": "syn",
      "dst_side": "L"
    },
    {
      "id": "HELD",
      "src": "cap",
      "src_side": "B",
      "dst": "chk",
      "dst_side": "T"
    },
    {
      "id": "NEW",
      "src": "syn",
      "src_side": "B",
      "dst": "fsm",
      "dst_side": "T"
    },
    {
      "id": "OK",
      "src": "chk",
      "src_side": "R",
      "dst": "fsm",
      "dst_side": "L"
    },
    {
      "id": "SEL",
      "src": "fsm",
      "src_side": "R",
      "dst": "rd2",
      "dst_side": "L"
    },
    {
      "id": "CPY",
      "src": "cpy",
      "src_side": "B",
      "dst": "rd2",
      "dst_side": "T"
    },
    {
      "id": "WCK",
      "src": "fsm",
      "src_side": "B",
      "dst": "wck",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "APB",
      "block": "cap",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "APB",
        "Checked APB"
      ]
    },
    {
      "id": "RSP",
      "block": "cap",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "RSP",
        "APB answer"
      ]
    },
    {
      "id": "CSR",
      "block": "fsm",
      "side": "B",
      "dir": "out",
      "pos": -60,
      "text": [
        "CSR",
        "Register block access"
      ]
    },
    {
      "id": "EVT",
      "block": "fsm",
      "side": "B",
      "dir": "out",
      "pos": 60,
      "text": [
        "EVT",
        "Events"
      ]
    },
    {
      "id": "INJ",
      "block": "chk",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "INJ",
        "Injection"
      ]
    },
    {
      "id": "VAL",
      "block": "rd2",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "VAL",
        "Register values"
      ]
    },
    {
      "id": "LOAD",
      "block": "cpy",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "LOAD",
        "Hardware loads"
      ]
    },
    {
      "id": "QUE",
      "block": "wck",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "QUE",
        "Queue writes"
      ]
    },
    {
      "id": "ACT",
      "block": "wck",
      "side": "R",
      "dir": "in",
      "pos": 1,
      "text": [
        "ACT",
        "Action registers"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "TGL",
      "name": "Request and acknowledge",
      "category": "Internal",
      "active": "APB capture starts",
      "signals": "APB capture -> u_sync_req, u_sync_ack: reg_req_tgl; u_sync_ack -> APB capture: w_ack_sync"
    },
    {
      "id": "HELD",
      "name": "Held access",
      "category": "Internal",
      "active": "APB capture starts",
      "signals": "APB capture -> Code check: reg_acc"
    },
    {
      "id": "NEW",
      "name": "New request",
      "category": "Internal",
      "active": "u_sync_req, u_sync_ack starts",
      "signals": "u_sync_req -> Access control: w_req_new; Access control -> u_sync_ack: reg_ack_tgl"
    },
    {
      "id": "OK",
      "name": "Check result",
      "category": "Internal",
      "active": "Code check starts",
      "signals": "Code check -> Access control: w_code_ok"
    },
    {
      "id": "SEL",
      "name": "Read select",
      "category": "Internal",
      "active": "Access control starts",
      "signals": "Access control -> Second read path: w_acc_addr, w_code_en"
    },
    {
      "id": "CPY",
      "name": "Copy values",
      "category": "Internal",
      "active": "Register copy starts",
      "signals": "Register copy -> Second read path: reg_copy_n"
    },
    {
      "id": "APB",
      "name": "Checked APB",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot, i_apb_pcode"
    },
    {
      "id": "RSP",
      "name": "APB answer",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_apb_pready, o_apb_pslverr, o_apb_prdata, o_apb_prcode"
    },
    {
      "id": "CSR",
      "name": "Register block access",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_csr_psel, o_csr_penable, o_csr_pwrite, o_csr_paddr, o_csr_pwdata, o_csr_pstrb, o_csr_pprot; in: i_csr_pready, i_csr_pslverr, i_csr_prdata, i_reg_wr_en, i_reg_wr_addr"
    },
    {
      "id": "EVT",
      "name": "Events",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_ev_edc, o_ev_shadow, o_fsm_err, o_inj_done"
    },
    {
      "id": "INJ",
      "name": "Injection",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_inj_bus_wr, i_inj_bus_rd, i_inj_shadow, i_inj_fsm, i_inj_chk_sel, i_inj_word"
    },
    {
      "id": "VAL",
      "name": "Register values",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_rd2_data"
    },
    {
      "id": "LOAD",
      "name": "Hardware loads",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_prot_data, i_prot_load, i_prot_load_data"
    },
    {
      "id": "WCK",
      "name": "Taken write",
      "category": "Internal",
      "active": "Access control starts",
      "signals": "Access control -> Software write check: o_wr_take, o_csr_paddr, o_csr_pwdata"
    },
    {
      "id": "QUE",
      "name": "Queue writes",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_que_wr, i_que_wdata, i_que_ovf"
    },
    {
      "id": "ACT",
      "name": "Action registers",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_act_data, i_act_clr, i_irq_data, i_irq_set"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn. The answer from the second read path to the APB capture and the events of the register copy and of the software write check to the access control, and the register select from the second read path to the access control, are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of the module. Source: `figures/m_i2c_sfty_bus_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_apb` | input | 1 | clock | CLK-APB | None | APB clock | Parent port |
| `i_rst_n_apb` | input | 1 | reset | CLK-APB | 0 in reset | Reset of the APB domain | u_rst_apb |
| `i_clk_core` | input | 1 | clock | CLK-CORE | None | Core clock | Parent port |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Reset of the core domain | u_rst_core |
| `i_apb_psel` | input | 1 | level | CLK-APB | 0 | Select after the parity check | u_glue `o_csr_psel` |
| `i_apb_penable` | input | 1 | level | CLK-APB | 0 | APB request | Parent port |
| `i_apb_pwrite` | input | 1 | level | CLK-APB | 0 | APB request | Parent port |
| `i_apb_paddr` | input | 16 | data, valid with psel | CLK-APB | 0 | APB request and its code | Parent port |
| `i_apb_pwdata` | input | 32 | data, valid with psel | CLK-APB | 0 | APB request and its code | Parent port |
| `i_apb_pstrb` | input | 4 | data, valid with psel | CLK-APB | 0 | APB request and its code | Parent port |
| `i_apb_pprot` | input | 3 | data, valid with psel | CLK-APB | 0 | APB request and its code | Parent port |
| `i_apb_pcode` | input | 8 | data, valid with psel | CLK-APB | 0 | APB request and its code | Parent port |
| `o_apb_pready` | output | 1 | level | CLK-APB | 0 | Answer | u_glue `i_csr_pready`, `i_csr_pslverr` |
| `o_apb_pslverr` | output | 1 | level | CLK-APB | 0 | Answer | u_glue `i_csr_pready`, `i_csr_pslverr` |
| `o_apb_prdata` | output | 32 | data, valid with pready | CLK-APB | 0 | Read data | u_glue `i_csr_prdata` |
| `o_apb_prcode` | output | 8 | data, valid with pready | CLK-APB | 0x00 | Code of the answer | Parent port |
| `o_csr_psel` | output | 1 | level | CLK-CORE | 0 | Access to the register block | u_csr APB port |
| `o_csr_penable` | output | 1 | level | CLK-CORE | 0 | Access to the register block | u_csr APB port |
| `o_csr_pwrite` | output | 1 | level | CLK-CORE | 0 | Access to the register block | u_csr APB port |
| `o_csr_paddr` | output | 16 | data, valid with psel | CLK-CORE | 0 | Access to the register block | u_csr APB port |
| `o_csr_pwdata` | output | 32 | data, valid with psel | CLK-CORE | 0 | Access to the register block | u_csr APB port |
| `o_csr_pstrb` | output | 4 | data, valid with psel | CLK-CORE | 0 | Access to the register block | u_csr APB port |
| `o_csr_pprot` | output | 3 | data, valid with psel | CLK-CORE | 0 | Access to the register block | u_csr APB port |
| `i_csr_pready` | input | 1 | level | CLK-CORE | 0 | Answer of the register block | u_csr APB port |
| `i_csr_pslverr` | input | 1 | level | CLK-CORE | 0 | Answer of the register block | u_csr APB port |
| `i_csr_prdata` | input | 32 | data, valid with pready | CLK-CORE | 0 | Read data of the register block | u_csr APB port |
| `i_reg_wr_en` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Write event of the register block | u_csr `o_reg_wr_en` |
| `i_reg_wr_addr` | input | 16 | data, valid with reg_wr_en | CLK-CORE | 0 | Address of the write event | u_csr `o_reg_wr_addr` |
| `i_que_wr` | input | 3 | pulse, 1 cycle each | CLK-CORE | 0 | A word is written to the command, transmit or target transmit queue (bit 0, 1, 2) | u_host `o_qmem_wr` |
| `i_que_wdata` | input | 3 x 32 | data, valid with que_wr | CLK-CORE | 0 | The three words, without parity and code | u_host `o_qmem_wr` |
| `i_que_ovf` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Software wrote a queue that takes no word; in the cycle in which `i_que_wr` would be 1 | u_host `o_irq_set[5]` |
| `i_act_data` | input | 14 | level | CLK-CORE | 0 | Action bits: `alert_req` (13), `arm` (12), `ack_val` (11), `go` (10), `i2c_ctrl_act` (9:0) | u_csr outputs |
| `i_act_clr` | input | 14 | pulse, 1 cycle each | CLK-CORE | 0 | Clear of the same bit by hardware; bit 11 is always 0 | u_host `o_done_que_clr`, u_ctrl_cmd, u_tgt |
| `i_irq_data` | input | 34 | level | CLK-CORE | 0 | Raw interrupt bits: `i2c_s_irq_raw` (33:30), `i2c_t_irq_raw` (29:14), `i2c_irq_raw` (13:0) | u_csr outputs |
| `i_irq_set` | input | 34 | pulse or level | CLK-CORE | 0 | Set of the same bit by hardware | u_host `o_s_irq_set`, `o_t_irq_set`, `o_irq_set` |
| `o_wr_take` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | The register block takes a write in this cycle | u_host, u_sfty_mon `i_reg_wr_en` |
| `o_wr_addr` | output | 16 | data, valid with wr_take | CLK-CORE | 0 | Address of this write, 0 without a write | u_host, u_sfty_mon `i_reg_wr_addr` |
| `i_rd2_data` | input | 57 x 32 | level | CLK-CORE | Workbook | Value of each readable register, in address order | u_csr outputs, u_host read ports, status signals |
| `i_prot_data` | input | 31 x 32 | level | CLK-CORE | Workbook | Protected registers | u_csr outputs, same bus as u_host `i_prot_data` |
| `i_ctrl_en_we` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Hardware load of `i2c_config.ctrl_en` | u_host |
| `i_ctrl_en_wdata` | input | 1 | data, valid with ctrl_en_we | CLK-CORE | 0 | Value of this load | u_host |
| `i_tgt_en_we` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Hardware load of `i2c_config.tgt_en` | u_host |
| `i_tgt_en_wdata` | input | 1 | data, valid with tgt_en_we | CLK-CORE | 0 | Value of this load | u_host |
| `i_arp_we` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Hardware load of address entry 0 and of the ARP flags | u_tgt |
| `i_arp_en` | input | 1 | data, valid with arp_we | CLK-CORE | 0 | Enable of the loaded address | u_tgt |
| `i_arp_addr` | input | 7 | data, valid with arp_we | CLK-CORE | 0 | Loaded address | u_tgt |
| `i_arp_av` | input | 1 | data, valid with arp_we | CLK-CORE | 0 | Loaded flag AV | u_tgt |
| `i_arp_ar` | input | 1 | data, valid with arp_we | CLK-CORE | 0 | Loaded flag AR | u_tgt |
| `i_inj_bus_wr` | input | 1 | level | CLK-CORE | 0 | Accepted injections | u_sfty_mon `o_inj` |
| `i_inj_bus_rd` | input | 1 | level | CLK-CORE | 0 | Accepted injections | u_sfty_mon `o_inj` |
| `i_inj_shadow` | input | 1 | level | CLK-CORE | 0 | Accepted injections | u_sfty_mon `o_inj` |
| `i_inj_fsm` | input | 1 | level | CLK-CORE | 0 | The state check sees an unused code | u_sfty_mon `o_inj_fsm` |
| `i_inj_chk_sel` | input | 5 | static | CLK-CORE | 0 | Register whose copy gets the error | u_csr `o_i2c_sfty_inj_chk_sel` |
| `i_inj_word` | input | 1 | level | CLK-CORE | 0 | Accepted injections | u_sfty_mon `o_inj` |
| `o_inj_done` | output | 4 | pulse, 1 cycle each | CLK-CORE | 0 | The injection was used | u_sfty_mon `i_inj_done` |
| `o_ev_edc` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Alarm events | u_sfty_mon |
| `o_ev_shadow` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Alarm events | u_sfty_mon |
| `o_fsm_err` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Alarm events | u_sfty_mon |

`LPARA_RD2_NUM` = 57 is the number of readable registers of the workbook. It does not change with a parameter; registers that are not built read 0 in both paths. The load words of the copy are made inside this module from the single load ports. The table agrees with the RTL.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| APB, Checked APB | `i_apb_psel`, `i_apb_penable`, `i_apb_pwrite`, `i_apb_paddr`, `i_apb_pwdata`, `i_apb_pstrb`, `i_apb_pprot`, `i_apb_pcode` | Peer | APB4; the code has the timing of the address |
| RSP, APB answer | `o_apb_pready`, `o_apb_pslverr`, `o_apb_prdata`, `o_apb_prcode` | This module | APB4; PREADY is 1 for one cycle after the acknowledge has crossed |
| CSR, Register block access | `o_csr_psel`, `o_csr_penable`, `o_csr_pwrite`, `o_csr_paddr`, `o_csr_pwdata`, `o_csr_pstrb`, `o_csr_pprot`, `i_csr_pready`, `i_csr_pslverr`, `i_csr_prdata`, `i_reg_wr_en`, `i_reg_wr_addr`, `o_wr_take`, `o_wr_addr` | This module | APB4 inside CLK-CORE; the write event is compared with the held access |
| EVT, Events | `o_ev_edc`, `o_ev_shadow`, `o_fsm_err`, `o_inj_done` | This module | One-cycle pulses |
| INJ, Injection | `i_inj_bus_wr`, `i_inj_bus_rd`, `i_inj_shadow`, `i_inj_fsm`, `i_inj_chk_sel`, `i_inj_word` | Peer | Level until `o_inj_done` |
| VAL, Register values | `i_rd2_data` | Peer | Level; the word of the held address is taken once |
| LOAD, Hardware loads | `i_prot_data`, `i_ctrl_en_we`, `i_ctrl_en_wdata`, `i_tgt_en_we`, `i_tgt_en_wdata`, `i_arp_we`, `i_arp_en`, `i_arp_addr`, `i_arp_av`, `i_arp_ar` | Peer | One-cycle pulses |
| QUE, Queue writes | `i_que_wr`, `i_que_wdata`, `i_que_ovf` | Peer | One-cycle pulses with their word, two cycles after `o_wr_take` |
| ACT, Action registers | `i_act_data`, `i_act_clr`, `i_irq_data`, `i_irq_set` | Peer | Level; a set or a clear changes the bit at the next clock edge |

- **Crossing (CDC-010):** `reg_acc` is stable from the request toggle to the acknowledge toggle, because the APB manager waits for PREADY.
- **Refused by u_glue:** while no access runs, `o_apb_prcode` holds the code of the present address with data 0. So an answer that u_glue makes alone also has the right code.
- **Code of a write answer** covers the address and data 0.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_ASIL_TARGET` | 0 | 0, 1, 2 as in TOP section 8 | 1 builds the crossing, the check, the read code and the software write check; 2 also the register copy |
| `PARA_TGT_ADDR_NUM` | 4 | 1 to 4 | Number of address registers in the copy and in the second read path |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

### 7.1 Safety bus access

Checks one access after the other and makes the right ones at the register block. Clock CLK-CORE. The transition table is in TOP section 10.1.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_SBUS_IDLE | Waits for a new request from CLK-APB | None | CHECK: `w_req_new` |
| ENUM_ST_SBUS_CHECK | Uses the registered result of the CRC check of the held access | `o_ev_edc` when the code is wrong | SETUP: `w_code_ok`<br>RESP: `!w_code_ok` |
| ENUM_ST_SBUS_SETUP | Setup phase of the access to the register block | `o_csr_psel` = 1, `o_csr_penable` = 0 | ACCESS: `1'b1` |
| ENUM_ST_SBUS_ACCESS | Access phase. In its first cycle, in which the register block takes the access, the word of the second read path and the software write of the copy are taken, and the reported write address is compared. Stores the read data and the error answer when ready | `o_csr_psel` = 1, `o_csr_penable` = 1 | CODE: `i_csr_pready` |
| ENUM_ST_SBUS_CODE | Makes the read code from the stored second word | `o_ev_edc` one cycle after a wrong or missing write event | RESP: `1'b1` |
| ENUM_ST_SBUS_RESP | Stores the read code and turns the acknowledge over | Acknowledge toggle | IDLE: `1'b1` |

![FSM state diagram: Safety bus access](figures/i2c_fsm_sbus.svg)

```json
{
  "page_name": "FSM_SBUS",
  "out_name": "i2c_fsm_sbus.drawio",
  "function": "Safety bus access",
  "initial": "ENUM_ST_SBUS_IDLE",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_SBUS_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_CHECK",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_SETUP",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_ACCESS",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_CODE",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_RESP",
      "conditional_exit": false,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_SBUS_IDLE",
      "dst": "ENUM_ST_SBUS_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_SBUS_ACCESS",
      "dst": "ENUM_ST_SBUS_ACCESS",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_SBUS_IDLE",
      "dst": "ENUM_ST_SBUS_CHECK",
      "label": "request",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_CHECK",
      "dst": "ENUM_ST_SBUS_SETUP",
      "label": "right code",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_CHECK",
      "dst": "ENUM_ST_SBUS_RESP",
      "label": "wrong code",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_SBUS_SETUP",
      "dst": "ENUM_ST_SBUS_ACCESS",
      "label": "next clock",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_ACCESS",
      "dst": "ENUM_ST_SBUS_CODE",
      "label": "ready",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_CODE",
      "dst": "ENUM_ST_SBUS_RESP",
      "label": "next clock",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_RESP",
      "dst": "ENUM_ST_SBUS_IDLE",
      "label": "next clock",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "request",
      "expression": "w_req_new"
    },
    {
      "label": "right code",
      "expression": "w_code_ok"
    },
    {
      "label": "wrong code",
      "expression": "!w_code_ok"
    },
    {
      "label": "next clock",
      "expression": "1'b1"
    },
    {
      "label": "ready",
      "expression": "i_csr_pready"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_SBUS_IDLE": [
        900,
        300
      ],
      "ENUM_ST_SBUS_CHECK": [
        1728,
        300
      ],
      "ENUM_ST_SBUS_SETUP": [
        2556,
        300
      ],
      "ENUM_ST_SBUS_ACCESS": [
        2556,
        762
      ],
      "ENUM_ST_SBUS_CODE": [
        1728,
        762
      ],
      "ENUM_ST_SBUS_RESP": [
        900,
        762
      ]
    }
  }
}
```

*Figure 7-1. FSM state diagram: Safety bus access. Source: `figures/i2c_fsm_sbus.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-05 | error: a flipped register bit differs from its inverted copy | i_clk_core, register, copy, inverted, register flop, o_ev_shadow | [MWF-01](figures/m_i2c_sfty_bus_wf_shadow.svg) |
| WF-032 | MFN-01 | TOP section 10.3: APB write with the right code | APB, state, o_csr_psel, register | [WF-032](../figures/i2c_wf_sfty_bus_wr.svg) |
| WF-033 | MFN-02 | TOP section 10.3: the wrong code is refused | APB, state, o_csr_psel, alarm | [WF-033](../figures/i2c_wf_sfty_bus_bad.svg) |
| WF-034 | MFN-04 | TOP section 10.3: APB read with code | APB, state, second word | [WF-034](../figures/i2c_wf_sfty_bus_rd.svg) |
| WF-044 | MFN-06 | TOP section 10.3: a wrong word reaches a queue | o_wr_take, register, i_que_wr, o_ev_edc | [WF-044](../figures/i2c_wf_sfty_word.svg) |
| WF-045 | MFN-07 | TOP section 10.3: an action bit is set without a write | o_wr_take, bit, expected value, o_ev_edc | [WF-045](../figures/i2c_wf_sfty_act.svg) |
| WF-046 | MFN-07 | TOP section 10.3: an interrupt event is not stored | set of hardware, bit, expected value, o_ev_edc | [WF-046](../figures/i2c_wf_sfty_irq.svg) |

![MWF-01: a flipped register bit differs from its inverted copy](figures/m_i2c_sfty_bus_wf_shadow.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p....."
   }
  ],
  [
   "Register block",
   {
    "name": "register",
    "wave": "=.=...",
    "data": [
     "0x05",
     "0x04"
    ]
   }
  ],
  [
   "Copy",
   {
    "name": "copy, inverted",
    "wave": "=.....",
    "data": [
     "0xFA"
    ]
   }
  ],
  [
   "Compare",
   {
    "name": "register flop",
    "wave": "0..1.."
   },
   {
    "name": "o_ev_shadow",
    "wave": "0...1."
   }
  ]
 ],
 "head": {
  "text": "MWF-01: a flipped register bit differs from its inverted copy"
 },
 "foot": {
  "text": "The compare is split into two steps, DP-016."
 },
 "config": {
  "hscale": 2
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| All readable registers | as in the workbook | Second read path |
| `i2c_sfty_inj.inj_bus_wr`, `inj_bus_rd`, `inj_csr_shadow`, `inj_word` | rwi | Injection |
| `i2c_sfty_raw.alm_bus_edc`, `alm_csr_shadow` | w1c | Set by the events |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Second read multiplexer with CRC, DP-014: 19 levels in one step, 13 after the split, counted from the structure | Split into two states |
| CLK-APB | 600 MHz | 15 gates | CRC of the present address: about 5 levels, counted from the structure | Within target |

Area estimate from the RTL scan of the safety analysis: about 360 flops and 6400 gates for ASIL B, 1385 flops and 25900 gates for ASIL D.

## 11. Reset, errors and corner cases

- Both resets are asserted together. An access that runs at that time is lost, and PREADY is 0 until the next access.
- A register that is popped by a read (`i2c_resp`, `i2c_rx`, `i2c_t_rx`) changes 3 cycles after the read event, so the second word is still the right one.
- A status bit that changes during a read gives no wrong code: the register block and the second read path take their word at the same clock edge, the end of the first access cycle.
- A software write and a hardware load of one register in the same cycle: the copy follows the rule of the register block, the hardware load wins.
- `i_inj_bus_wr` inverts one bit of the held code of the next write, `i_inj_bus_rd` one bit of the next read code, `i_inj_shadow` one bit of the copy of the selected register for one cycle. Selection 31 has no register and changes nothing. `i_inj_fsm` changes only the state value that the check sees.
- A wrong address of the write event is only reported, because the write is already done.
- The host logic and the monitor get their write event from the held access and not from the decoder of the register block. The event of the register block is stored for one cycle and then compared, which keeps the logic behind its decoder short.
- The queue word check uses the held access one and two cycles after the taken write. The state machine is then in ACCESS or CODE, and the acknowledge has not yet reached the APB side, so the access is still stable (CDC-010).
- A write to a full queue, or during its clear, gives no word but `i_que_ovf`. That is an error of software with its own event and gives no alarm.
- `i_inj_word` inverts bit 0 of the held word at the compare with the next word that reaches a queue. The word in the queue stays right.
- A role that is not built has a queue that is always full, so a write to it gives `i_que_ovf`.
- A taken write of a read-only register or of an empty address gives no write event and no alarm. The registers that can be written and read are marked in `LPARA_RD2_WR`; an address entry that is not built is left out.
- `i2c_sfty_key` reads 0 and is not in the second read path, so a lost key write gives no alarm. Software sees it in `key_open`.
- A clear of hardware and a write of the same action bit in one cycle: the clear wins, in the register block and in the expected value.
- A set of hardware and a write of 1 to the same raw interrupt bit in one cycle: the set wins, in the register block and in the expected value.
- An injection that waits (`i_inj_word`) is not used by a write of a raw interrupt register.
- After reset the expected value is the reset value of the registers: `ack_val` = 1 and all other bits 0. The first cycle after the reset gives no event.
- After a difference the expected value follows the register again, so one flip gives one event. A bit that hardware cannot clear gives an event as long as the clear stays.
- `i_inj_word` also inverts bit 0 of the expected value in the compare after the next write of an action register. The action itself stays right.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation: TEST-029 | Random accesses and clock ratios: each access once |
| MFN-02 | Simulation, formal: TEST-029, SVA-015 | No select after a wrong code |
| MFN-03 | Fault injection: TEST-029, TEST-039 | Wrong decode and missing write enable in the register block are reported |
| MFN-04 | Fault injection: TEST-029 | Wrong read multiplexer output has a wrong code |
| MFN-05 | Fault injection: TEST-030 | Each bit of register and copy |
| MFN-06 | Fault injection: TEST-038 | Wrong, lost, extra and misplaced words; no alarm for `que_ovf` |
| MFN-07 | Fault injection: TEST-039, TEST-040 | Wrong data, flips, stuck bits, blocked clears; no alarm for right writes |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis | IP owner | Open |
| MOI-03 | A status bit that changes during a read could give a wrong code | IP owner | Closed 2026-12-26: both words are taken at the same clock edge, see section 11 |

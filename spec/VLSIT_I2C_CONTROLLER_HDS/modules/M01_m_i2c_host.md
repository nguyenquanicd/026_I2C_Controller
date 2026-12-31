---
module: "m_i2c_host"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M01. m_i2c_host module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL is `rtl/m_i2c_host.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_host` |
| Parent and instance names | m_i2c_top / u_host |
| Purpose | Turns register events into queue operations, holds the six queues, makes the interrupts and DMA requests, and checks parity. |
| TOP requirements implemented | REQ-FUNC-001, REQ-IF-003, REQ-IF-004, REQ-SAFE-002, REQ-SAFE-004 |
| Clock and reset domains | CLK-CORE, `i_rst_n_core` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Six queues with separate depth | Four with `PARA_EN_CTRL` = 1, two with `PARA_EN_TGT` = 1 | REQ-FUNC-001 |
| MF-02 | Thresholds and four DMA requests | As the queues | REQ-IF-004 |
| MF-03 | 34 interrupt causes in three groups | Always | REQ-IF-003 |
| MF-04 | Parity of queues and registers | `PARA_DATA_PAR_EN` = 1 | REQ-SAFE-002 |
| MF-05 | Fault injection | Always; parity faults need `PARA_DATA_PAR_EN` = 1 | REQ-SAFE-004 |
| MF-06 | Queue CRC with sequence count | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-005 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Queue write by software | `i_reg_wr_en` with a port address | Word in the queue, level + 1 | 3; 7 to the engine | REQ-FUNC-001 |
| MFN-02 | Queue read by software | `i_reg_rd_en` with a port address | Next word at the read port, level - 1 | 3 | REQ-FUNC-001 |
| MFN-03 | Threshold and DMA request | Level passes the threshold | `o_dma_*_req` = 1 | 2 | REQ-IF-004 |
| MFN-04 | Interrupt | Event pulse, level or injection | Raw bit, then output | 2 | REQ-IF-003 |
| MFN-05 | Queue parity check | Word leaves a queue | Error flag with the word, event | 1 | REQ-SAFE-002 |
| MFN-06 | Register parity check | Every cycle | Event `s_reg_par` | 3 | REQ-SAFE-002 |
| MFN-07 | Queue CRC | Word is pushed or leaves a queue | CRC with the word; `o_ev_que_crc` for a wrong response or received word | 1 | REQ-SAFE-005 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Port decoder | function | Decodes the address of a register event into push, pop, clear and action pulses, and blocks a push into a full queue and a pop from an empty one. | Push, pop, clear and action flops (24) | `w_full` (u_fifo); port group REG | `w_push`, `w_push_data`, `w_clr` (u_fifo); `w_reg_upd` (Register parity); port group ACT |
| u_fifo | instance (`m_vlsit_sfifo_top`) | Six queues: command, response, transmit, receive, target transmit, target receive. The parity bits are stored with the word. | See 002_SyncFIFO | `w_push`, `w_push_data`, `w_clr` (Port decoder); `w_rd_en` (Output stage and level); port group QWR | `w_full` (Port decoder); `w_rd_data`, `w_empty` (Output stage and level); port group QWR |
| Output stage and level | function | Registers the first word of each queue (DP-004), checks its parity and counts the level of the queue with this stage. | Six words with valid flags (172), six level counters (42) | `w_rd_data`, `w_empty` (u_fifo); port group QRD | `w_rd_en` (u_fifo); `reg_level` (Threshold and DMA); port group RDAT; port group QRD |
| Register parity | function | Stores one parity bit for each protected register when it is written or loaded by hardware, and compares it in every cycle (DP-006). | Parity bits (32), compare flops (33) | `w_reg_upd` (Port decoder); port group CFG | `w_reg_par_err` (Interrupt logic) |
| Interrupt logic | function | Combines events with the stored raw bits, the injection and the enables, and registers three outputs. A new event wins over a clear. | Output flops (3), alert edge flop; raw bits are in the register block | `w_thr_flag` (Threshold and DMA); `w_reg_par_err` (Register parity); port group EVT | port group INT |
| Threshold and DMA | function | Compares each level with its threshold and runs the four request and acknowledge pairs. | Level flags (5), request flops (4) | `reg_level` (Output stage and level); port group DMA | `w_thr_flag` (Interrupt logic); port group DMA |

The port groups are listed in section 5.2.

### 4.2 Block diagram

![Block diagram of m_i2c_host](figures/m_i2c_host_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_host_block_diagram.drawio",
  "table_suffix": "M_I2C_HOST",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_host",
      "(m_i2c_host)"
    ],
    "block_label": [
      "u_host",
      "(m_i2c_host)"
    ],
    "block_row": [
      "m_i2c_host",
      "Turns register events into queue operations, holds the six queues, makes the interrupts and DMA requests, and checks parity.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_host frame",
    "Turns register events into queue operations, holds the six queues, makes the interrupts and DMA requests, and checks parity.",
    "Section 1"
  ],
  "frame_interfaces": [
    "REG",
    "ACT",
    "QWR",
    "RDAT",
    "QRD",
    "CFG",
    "EVT",
    "INT",
    "DMA",
    "SFTY"
  ],
  "blocks": [
    {
      "key": "dec",
      "label": [
        "Port decoder",
        "(function)"
      ],
      "width": 180,
      "row": 0,
      "col": 0,
      "row_name": "Port decoder (function)",
      "function": "Decodes the address of a register event into push, pop, clear and action pulses, and blocks a push into a full queue and a pop from an empty one.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "fifo",
      "label": [
        "u_fifo",
        "(m_vlsit_sfifo_top)"
      ],
      "width": 240,
      "row": 0,
      "col": 1,
      "row_name": "u_fifo (m_vlsit_sfifo_top)",
      "function": "Six queues: command, response, transmit, receive, target transmit, target receive. The parity bits are stored with the word.",
      "source": "Section 4.1"
    },
    {
      "key": "ost",
      "label": [
        "Output stage and level",
        "(function)"
      ],
      "width": 240,
      "row": 0,
      "col": 2,
      "row_name": "Output stage and level (function)",
      "function": "Registers the first word of each queue (DP-004), checks its parity and counts the level of the queue with this stage.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "par",
      "label": [
        "Register parity",
        "(function)"
      ],
      "width": 220,
      "row": 1,
      "col": 0,
      "row_name": "Register parity (function)",
      "function": "Stores one parity bit for each protected register when it is written or loaded by hardware, and compares it in every cycle (DP-006).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "irq",
      "label": [
        "Interrupt logic",
        "(function)"
      ],
      "width": 220,
      "row": 1,
      "col": 1,
      "row_name": "Interrupt logic (function)",
      "function": "Combines events with the stored raw bits, the injection and the enables, and registers three outputs. A new event wins over a clear.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "thr",
      "label": [
        "Threshold and DMA",
        "(function)"
      ],
      "width": 240,
      "row": 1,
      "col": 2,
      "row_name": "Threshold and DMA (function)",
      "function": "Compares each level with its threshold and runs the four request and acknowledge pairs.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "PORT",
      "src": "dec",
      "src_side": "R",
      "dst": "fifo",
      "dst_side": "L"
    },
    {
      "id": "QOUT",
      "src": "fifo",
      "src_side": "R",
      "dst": "ost",
      "dst_side": "L"
    },
    {
      "id": "LEVEL",
      "src": "ost",
      "src_side": "B",
      "dst": "thr",
      "dst_side": "T"
    },
    {
      "id": "THREV",
      "src": "thr",
      "src_side": "L",
      "dst": "irq",
      "dst_side": "R"
    },
    {
      "id": "RPAR",
      "src": "par",
      "src_side": "R",
      "dst": "irq",
      "dst_side": "L"
    },
    {
      "id": "RWR",
      "src": "dec",
      "src_side": "B",
      "dst": "par",
      "dst_side": "T"
    }
  ],
  "externals": [
    {
      "id": "REG",
      "block": "dec",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "REG",
        "Register events"
      ]
    },
    {
      "id": "ACT",
      "block": "dec",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "ACT",
        "Actions"
      ]
    },
    {
      "id": "QWR",
      "block": "fifo",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "QWR",
        "Writes of engines"
      ]
    },
    {
      "id": "RDAT",
      "block": "ost",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "RDAT",
        "Read ports"
      ]
    },
    {
      "id": "QRD",
      "block": "ost",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "QRD",
        "Reads of engines"
      ]
    },
    {
      "id": "CFG",
      "block": "par",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CFG",
        "Fields"
      ]
    },
    {
      "id": "EVT",
      "block": "irq",
      "side": "B",
      "dir": "in",
      "pos": -60,
      "text": [
        "EVT",
        "Events"
      ]
    },
    {
      "id": "INT",
      "block": "irq",
      "side": "B",
      "dir": "out",
      "pos": 60,
      "text": [
        "INT",
        "Interrupts, status"
      ]
    },
    {
      "id": "DMA",
      "block": "thr",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "DMA",
        "DMA handshake"
      ]
    },
    {
      "id": "SFTY",
      "block": "thr",
      "side": "B",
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
      "id": "PORT",
      "name": "Queue operations",
      "category": "Internal",
      "active": "Port decoder starts",
      "signals": "Port decoder -> u_fifo: w_push, w_push_data, w_clr; u_fifo -> Port decoder: w_full"
    },
    {
      "id": "QOUT",
      "name": "First words",
      "category": "Internal",
      "active": "u_fifo starts",
      "signals": "u_fifo -> Output stage and level: w_rd_data, w_empty; Output stage and level -> u_fifo: w_rd_en"
    },
    {
      "id": "LEVEL",
      "name": "Fill levels",
      "category": "Internal",
      "active": "Output stage and level starts",
      "signals": "Output stage and level -> Threshold and DMA: reg_level"
    },
    {
      "id": "THREV",
      "name": "Threshold events",
      "category": "Internal",
      "active": "Threshold and DMA starts",
      "signals": "Threshold and DMA -> Interrupt logic: w_thr_flag"
    },
    {
      "id": "RPAR",
      "name": "Register fault",
      "category": "Internal",
      "active": "Register parity starts",
      "signals": "Register parity -> Interrupt logic: w_reg_par_err"
    },
    {
      "id": "RWR",
      "name": "Register written",
      "category": "Internal",
      "active": "Port decoder starts",
      "signals": "Port decoder -> Register parity: w_reg_upd"
    },
    {
      "id": "REG",
      "name": "Register events",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_reg_wr_en, i_reg_wr_addr, i_reg_rd_en, i_reg_rd_addr, i_cmd_wdata, i_tx_wdata, i_t_tx_wdata"
    },
    {
      "id": "ACT",
      "name": "Actions",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_ctrl_run, o_tgt_run, o_ctrl_on, o_tgt_on"
    },
    {
      "id": "QWR",
      "name": "Writes of engines",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_rx_valid, i_rx_data, i_resp_valid, i_resp_data, i_t_rx_valid, i_t_rx_data; out: o_rx_ready, o_resp_ready, o_t_rx_ready"
    },
    {
      "id": "RDAT",
      "name": "Read ports",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_resp_rdata, o_rx_rdata, o_t_rx_rdata"
    },
    {
      "id": "QRD",
      "name": "Reads of engines",
      "category": "Port",
      "active": "This module",
      "signals": "in: i_cmd_ready, i_tx_ready, i_t_tx_ready; out: o_cmd_valid, o_cmd_data, o_tx_valid, o_tx_data, o_t_tx_valid, o_t_tx_data"
    },
    {
      "id": "CFG",
      "name": "Fields",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cfg_ctrl_en, i_cfg_tgt_en, i_cfg_resp_thr, i_cfg_tx_thr, i_cfg_rx_thr, i_cfg_t_tx_thr, i_cfg_t_rx_thr, i_cfg_dma_en, i_prot_data"
    },
    {
      "id": "EVT",
      "name": "Events",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_ev_resp_err, i_ev_arb_lost, i_ev_low_to, i_ev_ext_to, i_ev_rec_done, i_ev_rec_fail, i_ev_abort_done, i_ev_apb_par, i_tgt_event, i_arp_load, i_alert_n"
    },
    {
      "id": "INT",
      "name": "Interrupts, status",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_int_ctrl, o_int_tgt, o_int_safe, o_irq_sts, o_t_irq_sts, o_s_irq_sts"
    },
    {
      "id": "DMA",
      "name": "DMA handshake",
      "category": "Port",
      "active": "This module",
      "signals": "in: i_dma_tx_ack, i_dma_rx_ack, i_dma_tgt_tx_ack, i_dma_tgt_rx_ack; out: o_dma_tx_req, o_dma_rx_req, o_dma_tgt_tx_req, o_dma_tgt_rx_req"
    },
    {
      "id": "SFTY",
      "name": "Safety signals",
      "category": "Port",
      "active": "Both",
      "signals": "in: i_resp_code, i_rx_code, i_t_rx_code, i_inj_que_crc, i_inj_que_sel, i_inj_chk_sel, i_inj_open, i_qmem_rd; out: o_cmd_code, o_tx_code, o_t_tx_code, o_que_clr, o_ev_que_crc, o_ev_que_id, o_inj_que_done, o_qmem_rd, o_qmem_wr"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_host. Source: `figures/m_i2c_host_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_core` | input | 1 | clock | CLK-CORE | Running | Core clock | Parent `i_clk_core` |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Core reset, active low | u_rst_core |
| `i_reg_wr_en` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | A register was written over APB | u_csr `o_reg_wr_en`; safety build: u_sfty_bus `o_wr_take` |
| `i_reg_wr_addr` | input | 16 | data, valid with reg_wr_en | CLK-CORE | 0 | Address of the written register | u_csr `o_reg_wr_addr`; safety build: u_sfty_bus `o_wr_addr` |
| `i_reg_rd_en` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | A register was read over APB | u_csr `o_reg_rd_en` |
| `i_reg_rd_addr` | input | 16 | data, valid with reg_rd_en | CLK-CORE | 0 | Address of the read register | u_csr `o_reg_rd_addr` |
| `i_cmd_wdata` | input | 32 | data | CLK-CORE | 0 | Queue ports of software | Joined in the top |
| `i_tx_wdata` | input | 32 | data | CLK-CORE | 0 | Queue ports of software | u_csr `o_i2c_tx_wdata` |
| `i_t_tx_wdata` | input | 9 | data | CLK-CORE | 0 | Queue ports of software | Joined in the top |
| `o_resp_rdata` | output | 29 | data | CLK-CORE | 0 | Queue ports of software | `w_resp_rdata` in the top |
| `o_rx_rdata` | output | 32 | data | CLK-CORE | 0 | Queue ports of software | u_csr `i_i2c_rx_rdata` |
| `o_t_rx_rdata` | output | 16 | data | CLK-CORE | 0 | Queue ports of software | `w_t_rx_rdata` in the top |
| `i_que_clr` | input | 6 | level | CLK-CORE | 0 | Queue clears in the order command, response, transmit, receive, target transmit, receive | Joined in the top |
| `o_done_que_clr` | output | 6 | pulse, 1 cycle | CLK-CORE | 0 | Queue clears in the order command, response, transmit, receive, target transmit, receive | `w_done_que_clr` in the top |
| `o_que_lvl` | output | 6 x 8 | data | CLK-CORE | 0 | Number of words in each queue, in the order of i_que_clr | `w_que_lvl` in the top |
| `o_cmd_valid` | output | 1 | level | CLK-CORE | 0 | A command is at the head of the queue | u_ctrl_cmd `i_cmd_valid` |
| `o_cmd_data` | output | 32 | data, valid with cmd_valid | CLK-CORE | 0 | Command word | u_ctrl_cmd `i_cmd_data` |
| `o_cmd_perr` | output | 1 | level | CLK-CORE | 0 | Parity error of the command word | u_ctrl_cmd `i_cmd_perr` |
| `i_cmd_ready` | input | 1 | level | CLK-CORE | 0 | Takes the command | u_ctrl_cmd `o_cmd_ready` |
| `o_tx_valid` | output | 1 | level | CLK-CORE | 0 | A transmit word is available | u_ctrl_cmd `i_tx_valid` |
| `o_tx_data` | output | 32 | data, valid with tx_valid | CLK-CORE | 0 | Transmit word | u_ctrl_cmd `i_tx_data` |
| `o_tx_perr` | output | 1 | level | CLK-CORE | 0 | Parity error of the transmit word | u_ctrl_cmd `i_tx_perr` |
| `i_tx_ready` | input | 1 | level | CLK-CORE | 0 | Takes the transmit word | u_ctrl_cmd `o_tx_ready` |
| `i_rx_valid` | input | 1 | level | CLK-CORE | 0 | A received word is offered | u_ctrl_cmd `o_rx_valid` |
| `i_rx_data` | input | 32 | data, valid with rx_valid | CLK-CORE | 0 | Received word | u_ctrl_cmd `o_rx_data` |
| `o_rx_ready` | output | 1 | level | CLK-CORE | 1 | The receive queue has space | u_ctrl_cmd `i_rx_ready` |
| `i_resp_valid` | input | 1 | level | CLK-CORE | 0 | A response is offered | u_ctrl_cmd `o_resp_valid` |
| `i_resp_data` | input | 28 | data, valid with resp_valid | CLK-CORE | 0 | Count, command number and error code | u_ctrl_cmd `o_resp_data` |
| `o_resp_ready` | output | 1 | level | CLK-CORE | 1 | The response queue has space | u_ctrl_cmd `i_resp_ready` |
| `o_t_tx_valid` | output | 1 | level | CLK-CORE | 0 | A target transmit byte is available | u_tgt `i_t_tx_valid` |
| `o_t_tx_data` | output | 9 | data, valid with t_tx_valid | CLK-CORE | 0 | Byte and last flag | u_tgt `i_t_tx_data` |
| `o_t_tx_perr` | output | 1 | level | CLK-CORE | 0 | Parity error of the target transmit entry | u_tgt `i_t_tx_perr` |
| `i_t_tx_ready` | input | 1 | level | CLK-CORE | 0 | Takes the byte | u_tgt `o_t_tx_ready` |
| `i_t_tx_flush` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Target engine side of the queues | u_tgt `o_t_tx_flush` |
| `i_t_rx_valid` | input | 1 | level | CLK-CORE | 0 | An entry is offered | u_tgt `o_t_rx_valid` |
| `i_t_rx_data` | input | 15 | data, valid with t_rx_valid | CLK-CORE | 0 | Source, kind and byte | u_tgt `o_t_rx_data` |
| `o_t_rx_ready` | output | 1 | level | CLK-CORE | 1 | The target receive queue has space | u_tgt `i_t_rx_ready` |
| `i_cfg_ctrl_en` | input | 1 | static | CLK-CORE | Workbook | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_csr `o_i2c_config_ctrl_en` |
| `i_ctrl_active` | input | 1 | level | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_ctrl_cmd `o_ctrl_active`, u_tgt `i_ctrl_active` |
| `o_ctrl_en_we` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_csr `i_hw_we_i2c_config_ctrl_en` |
| `o_ctrl_en_wdata` | output | 1 | data | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_csr `i_hw_wdata_i2c_config_ctrl_en` |
| `o_ctrl_run` | output | 1 | level | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_ctrl_cmd `i_cfg_run` |
| `o_ctrl_on` | output | 1 | level | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_pad `i_cfg_ctrl_en` |
| `i_cfg_tgt_en` | input | 1 | static | CLK-CORE | Workbook | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_csr `o_i2c_config_tgt_en` |
| `i_tgt_active` | input | 1 | level | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_tgt `o_tgt_active` |
| `o_tgt_en_we` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_csr `i_hw_we_i2c_config_tgt_en` |
| `o_tgt_en_wdata` | output | 1 | data | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_csr `i_hw_wdata_i2c_config_tgt_en` |
| `o_tgt_run` | output | 1 | level | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_tgt `i_cfg_run` |
| `o_tgt_on` | output | 1 | level | CLK-CORE | 0 | Role enables: the register bits, their hardware loads and the enables of engines and pads | u_pad `i_cfg_tgt_en` |
| `i_arp_load` | input | 1 | pulse with data | CLK-CORE | 0 | New values of `i2c_t_addr` entry 0 and `i2c_arp` | u_tgt `o_arp_load` |
| `o_arp_we` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Load of the address resolution result | u_csr `i_hw_we_i2c_arp_av`, u_csr `i_hw_we_i2c_arp_ar`, u_tgt `i_arp_load_ack` |
| `i_prot_data` | input | 31 x 32 | data | CLK-CORE | Workbook | Protected registers, one word for each register in the order of f_prot_addr | `w_prot_data` in the top |
| `i_inj_que` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Fault injection that acts in this module | u_csr `o_i2c_inj_inj_que` |
| `i_inj_reg` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Fault injection that acts in this module | u_csr `o_i2c_inj_inj_reg` |
| `o_done_inj_que` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Fault injection that acts in this module | u_csr `i_hw_we_i2c_inj_inj_que` |
| `o_done_inj_reg` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Fault injection that acts in this module | u_csr `i_hw_we_i2c_inj_inj_reg` |
| `i_cfg_resp_thr` | input | 5 | static | CLK-CORE | Workbook | Thresholds and DMA | u_csr `o_i2c_thr_resp_thr` |
| `i_cfg_tx_thr` | input | 7 | static | CLK-CORE | Workbook | Thresholds and DMA | u_csr `o_i2c_thr_tx_thr` |
| `i_cfg_rx_thr` | input | 7 | static | CLK-CORE | Workbook | Thresholds and DMA | u_csr `o_i2c_thr_rx_thr` |
| `i_cfg_t_tx_thr` | input | 7 | static | CLK-CORE | Workbook | Thresholds and DMA | u_csr `o_i2c_t_thr_t_tx_thr` |
| `i_cfg_t_rx_thr` | input | 7 | static | CLK-CORE | Workbook | Thresholds and DMA | u_csr `o_i2c_t_thr_t_rx_thr` |
| `i_cfg_dma_en` | input | 4 | static | CLK-CORE | Workbook | Thresholds and DMA | Joined in the top |
| `i_dma_ack` | input | 4 | level | CLK-CORE | 0 | Thresholds and DMA | Joined in the top |
| `o_dma_req` | output | 4 | level | CLK-CORE | 0 | Thresholds and DMA | Joined in the top |
| `i_ev_resp_err` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_ctrl_cmd `o_ev_resp_err` |
| `i_ev_arb_lost` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_ctrl_cmd `o_ev_arb_lost` |
| `i_ev_low_to` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_ctrl_cmd `o_ev_low_to` |
| `i_ev_ext_to` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_ctrl_cmd `o_ev_ext_to` |
| `i_ev_rec_done` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_ctrl_cmd `o_ev_rec_done` |
| `i_ev_rec_fail` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_ctrl_cmd `o_ev_rec_fail` |
| `i_ev_abort_done` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_csr `i_hw_we_i2c_ctrl_act_abort`, u_ctrl_cmd `o_done_abort` |
| `i_alert_n` | input | 1 | level | CLK-CORE | 1 | Events of the engines, of the pad stage and of the APB parity check | `w_sts_pad[1]` in the top |
| `i_tgt_event` | input | 16 | pulse, 1 cycle each; status is a level | CLK-CORE | 0 | Events of the target interrupt set and the status fields | u_tgt `o_tgt_event` |
| `i_ev_apb_par` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_apb_event `o_event_dst` |
| `i_fsm_err` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events of the engines, of the pad stage and of the APB parity check | u_glue `o_fsm_err` |
| `i_irq_raw` | input | 14 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_irq_raw` in the top |
| `i_irq_en` | input | 14 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_irq_en` in the top |
| `i_irq_inj` | input | 14 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_irq_inj` in the top |
| `o_irq_set` | output | 14 | pulse, 1 cycle | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_irq_set` in the top |
| `o_irq_sts` | output | 14 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_irq_sts` in the top |
| `i_t_irq_raw` | input | 16 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_t_irq_raw` in the top |
| `i_t_irq_en` | input | 16 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_t_irq_en` in the top |
| `i_t_irq_inj` | input | 16 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_t_irq_inj` in the top |
| `o_t_irq_set` | output | 16 | pulse, 1 cycle | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_t_irq_set` in the top |
| `o_t_irq_sts` | output | 16 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_t_irq_sts` in the top |
| `i_s_irq_raw` | input | 4 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_s_irq_raw` in the top |
| `i_s_irq_en` | input | 4 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_s_irq_en` in the top |
| `i_s_irq_inj` | input | 4 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_s_irq_inj` in the top |
| `o_s_irq_set` | output | 4 | pulse, 1 cycle | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_s_irq_set` in the top |
| `o_s_irq_sts` | output | 4 | level | CLK-CORE | 0 | Interrupt causes: raw bits, enables and injections of the register block, and the set pulses | `w_s_irq_sts` in the top |
| `o_int_ctrl` | output | 1 | Level | CLK-CORE | 0 | Interrupt of the controller role | Parent port |
| `o_int_tgt` | output | 1 | Level | CLK-CORE | 0 | Interrupt of the target role | Parent port |
| `o_int_safe` | output | 1 | Level | CLK-CORE | 0 | Interrupt of the fault detection | Parent port |
| `o_cmd_code` | output | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC of the word at the output stage | u_ctrl_cmd, u_tgt |
| `o_tx_code` | output | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC of the word at the output stage | u_ctrl_cmd, u_tgt |
| `o_t_tx_code` | output | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC of the word at the output stage | u_ctrl_cmd, u_tgt |
| `i_resp_code` | input | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC made by the engine | u_ctrl_cmd, u_tgt |
| `i_rx_code` | input | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC made by the engine | u_ctrl_cmd, u_tgt |
| `i_t_rx_code` | input | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC made by the engine | u_ctrl_cmd, u_tgt |
| `o_que_clr` | output | 6 | pulse, 1 cycle each | CLK-CORE | 0 | A queue was cleared: set the sequence count to 0 | u_ctrl_cmd, u_tgt |
| `o_ev_que_crc` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Wrong CRC of a response or received word | u_sfty_mon `i_ev` |
| `o_ev_que_id` | output | 3 | data, valid with ev_que_crc | CLK-CORE | 0 | Queue number | u_sfty_mon `i_que_id` |
| `i_inj_que_crc` | input | 1 | level | CLK-CORE | 0 | Accepted CRC injection | u_sfty_mon `o_inj` |
| `i_inj_que_sel` | input | 3 | static | CLK-CORE | 0 | Queue for the CRC injection and the parity injection; 0 is the transmit queue for the parity injection | u_csr `o_i2c_sfty_inj_que_sel` |
| `i_inj_chk_sel` | input | 5 | static | CLK-CORE | 0 | Register for the parity injection: 0 the timing registers, 1 to 31 the protected register with this number minus 1 | u_csr `o_i2c_sfty_inj_chk_sel` |
| `o_inj_que_done` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | The injection was used | u_sfty_mon `i_inj_done` |
| `o_ev_par` | output | 2 | pulse, 1 cycle each | CLK-CORE | 0 | Register parity error (bit 0) and queue parity error (bit 1), without the software set of the interrupt | u_sfty_mon `i_ev_reg_par`, `i_ev_que_par` |
| `i_inj_open` | input | 1 | level | CLK-CORE | 0 | Lock for `i2c_inj` | u_sfty_mon `o_inj_open` |
| `i_qmem_rd` | input | Queue words + 12 | level | CLK-CORE | 0 | Read data, full and empty of the queues; used with `PARA_COPY` = 1 | `o_qmem_rd` of the main copy |
| `o_qmem_rd` | output | Queue words + 12 | level | CLK-CORE | 0 | Read data, full and empty of the library queues | u_sfty_dcls |
| `o_qmem_wr` | output | Queue words + 18 | level | CLK-CORE | 0 | Write data, push, pop and clear of the library queues | u_sfty_dcls |

The names, the directions and the number of the ports agree with the RTL file of 2026-12-26. Ports of one group have the function text of the group.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| REG, Register events | `i_reg_wr_en`, `i_reg_wr_addr`, `i_reg_rd_en`, `i_reg_rd_addr`, `i_cmd_wdata`, `i_tx_wdata`, `i_t_tx_wdata` | Peer | One-cycle events of the generated block. No back-pressure |
| ACT, Actions | `o_ctrl_run`, `o_tgt_run`, `o_ctrl_on`, `o_tgt_on` | This module | Levels. The requests of `i2c_ctrl_act` go from the register block directly to the engines |
| QWR, Writes of engines | `i_rx_valid`, `i_rx_data`, `o_rx_ready`, `i_resp_valid`, `i_resp_data`, `o_resp_ready`, `i_t_rx_valid`, `i_t_rx_data`, `o_t_rx_ready` | Peer | Valid and ready. A word moves when both are 1 |
| RDAT, Read ports | `o_resp_rdata`, `o_rx_rdata`, `o_t_rx_rdata` | This module | The first word is stable until its read event |
| QRD, Reads of engines | `o_cmd_valid`, `o_cmd_data`, `i_cmd_ready`, `o_tx_valid`, `o_tx_data`, `i_tx_ready`, `o_t_tx_valid`, `o_t_tx_data`, `i_t_tx_ready` | This module | Valid and ready. A word moves when both are 1 |
| CFG, Fields | `i_cfg_*`, `i_prot_data` | Peer | Quasi-static |
| EVT, Events | `i_ev_*`, `i_tgt_event`, `i_arp_load`, `i_alert_n` | Peer | One-cycle pulses; `i_alert_n` and `i_arp_load` are levels |
| INT, Interrupts, status | `o_int_ctrl`, `o_int_tgt`, `o_int_safe`, `o_irq_sts`, `o_t_irq_sts`, `o_s_irq_sts` | This module | Level, TOP section 6.4 |
| DMA, DMA handshake | `o_dma_tx_req`, `o_dma_rx_req`, `o_dma_tgt_tx_req`, `o_dma_tgt_rx_req`, `i_dma_tx_ack`, `i_dma_rx_ack`, `i_dma_tgt_tx_ack`, `i_dma_tgt_rx_ack` | This module | Request held until the acknowledge |
| SFTY, Safety signals | `o_cmd_code`, `o_tx_code`, `o_t_tx_code`, `i_resp_code`, `i_rx_code`, `i_t_rx_code`, `o_que_clr`, `o_ev_que_crc`, `o_ev_que_id`, `o_ev_par`, `i_inj_que_crc`, `i_inj_que_sel`, `i_inj_chk_sel`, `o_inj_que_done`, `i_inj_open`, `i_qmem_rd`, `o_qmem_rd`, `o_qmem_wr` | Both | Codes are valid with their word; the other signals are pulses or levels |

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_EN_CTRL` | 1 | 0, 1 | m_i2c_ctrl_cmd, m_i2c_ctrl_bit and four queues |
| `PARA_EN_TGT` | 1 | 0, 1 | m_i2c_tgt and two queues |
| `PARA_DATA_PAR_EN` | 1 | 0, 1 | One more bit for each queue byte and one for each protected register |
| `PARA_CMD_DEPTH` | 16 | 2 to 32, power of two | Queue size |
| `PARA_DATA_DEPTH` | 16 | 4 to 128, power of two | Queue size |
| `PARA_T_TX_DEPTH` | 64 | 8 to 128, power of two | Queue size |
| `PARA_T_RX_DEPTH` | 64 | 8 to 128, power of two | Queue size |
| `PARA_ASIL_TARGET` | 0 | 0, 1, 2 | 1 and 2 add 8 bits to each queue word, six sequence counters and the CRC logic; with 0 the codes are 0 |
| `PARA_COPY` | 0 | 0, 1 | 1 builds the host without library queues, for the lockstep copy of ASIL D (M09) |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

None: the module holds flags and counters only; each request is one set and clear flop.

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01, MFN-02 | success: a word goes from the APB port to the engine | i_clk_core, i_reg_wr_en, i_tx_wdata, reg_push_dly, level, o_tx_valid, o_tx_data, i_tx_ready | [MWF-01](figures/i2c_host_wf_port.svg) |
| MWF-02 | MFN-04, MFN-06 | success; corner: event and clear together; error: register fault: raw bits, enables and the two outputs | i_clk_core, event pulse, software clear, raw bit, o_int_ctrl, flipped register bit, parity flop, s_reg_par, o_int_safe | [MWF-02](figures/i2c_host_wf_irq.svg) |
| WF-024 | MFN-03 | TOP section 10.3: DMA fills the transmit queue | i_clk_core, fill level, o_dma_tx_req, i_dma_tx_ack, write to i2c_tx | [WF-024](../figures/i2c_wf_dma.svg) |
| WF-025 | MFN-05 | TOP section 10.3: parity error of a transmit word | i_clk_core, i_tx_valid, parity check, command engine, o_resp_valid, err field, s_que_par raw bit, o_int_safe | [WF-025](../figures/i2c_wf_queue_parity.svg) |

![MWF-01: a word goes from the APB port to the engine](figures/i2c_host_wf_port.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p............."
   }
  ],
  [
   "Register",
   {
    "name": "i_reg_wr_en",
    "wave": "010..........."
   },
   {
    "name": "i_tx_wdata",
    "wave": "x=.x..........",
    "data": [
     "W0"
    ]
   }
  ],
  [
   "Queue",
   {
    "name": "reg_push_dly",
    "wave": "0..10........."
   },
   {
    "name": "level",
    "wave": "=...=.......=.",
    "data": [
     "0",
     "1",
     "0"
    ]
   },
   {
    "name": "o_tx_valid",
    "wave": "0.......1..0.."
   },
   {
    "name": "o_tx_data",
    "wave": "x.......=..x..",
    "data": [
     "W0"
    ]
   },
   {
    "name": "i_tx_ready",
    "wave": "0.........10.."
   }
  ]
 ],
 "head": {
  "text": "MWF-01: a word goes from the APB port to the engine"
 },
 "foot": {
  "text": "One cell is one clock cycle. The cycles are those of the RTL."
 },
 "config": {
  "hscale": 1
 }
}
```

![MWF-02: raw bits, enables and the two outputs](figures/i2c_host_wf_irq.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p..........."
   }
  ],
  [
   "Controller",
   {
    "name": "event pulse",
    "wave": "010.10......"
   },
   {
    "name": "software clear",
    "wave": "0...1010...."
   },
   {
    "name": "raw bit",
    "wave": "0.1....0...."
   },
   {
    "name": "o_int_ctrl",
    "wave": "0..1....0..."
   }
  ],
  [
   "Safety",
   {
    "name": "flipped register bit",
    "wave": "0......1...."
   },
   {
    "name": "parity flop",
    "wave": "0.......1..."
   },
   {
    "name": "s_reg_par",
    "wave": "0........1.."
   },
   {
    "name": "o_int_safe",
    "wave": "0.........1."
   }
  ]
 ],
 "head": {
  "text": "MWF-02: raw bits, enables and the two outputs"
 },
 "foot": {
  "text": "One cell is one clock cycle. The second event is not lost."
 },
 "config": {
  "hscale": 1
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_cmd`, `i2c_tx`, `i2c_t_tx` | wo | Write ports of the queues |
| `i2c_resp`, `i2c_rx`, `i2c_t_rx` | ro | Read ports of the queues |
| `i2c_lvl`, `i2c_t_lvl` | ro | Levels |
| `i2c_thr`, `i2c_t_thr`, `i2c_dma` | rw | Thresholds and DMA enables |
| `i2c_irq_*`, `i2c_t_irq_*`, `i2c_s_irq_*` | as in the workbook | Interrupt causes |
| `i2c_ctrl_act`, `i2c_inj` | rwi | Actions and fault injection |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Protected registers to the parity event, DP-006: 18 levels in one step, about 9 after the split, counted from the structure | One flop for each register, then an OR tree |

Area and power estimate: about 330 flops and the 4000 flops of the queues, at the default parameters. Flops hold their value when their block is idle. The measured gate depth is in TOP section 13.2.

## 11. Reset, errors and corner cases

- Reset and a clear set the level to 0 and the output stage to not valid. The stored words are not cleared.
- A push into a full queue is dropped, the level does not change, and `que_ovf` is set.
- A push and a pop in one cycle leave the level unchanged.
- A clear wins over a push and a pop in the same cycle.
- An acknowledge without a request is ignored.
- An injected queue fault flips one stored parity bit of the next word that is written to the transmit queue, in a safety build to the selected queue. A safety build drops the fault of a queue that is not built, and gives `o_done_inj_que` one cycle after the push.

**Behavior fixed while the RTL was written (TOP DEC-018):**

- **Write path.** A write to a queue port is stored for one cycle before it enters the library queue. The level changes 3 cycles after `i_reg_wr_en`, and the word is at the output 7 cycles after it.
- **Output stage.** It is filled only when it is empty, with one cycle for the parity check, so two reads of one queue are at least 4 cycles apart.
- **Size.** A queue holds exactly its depth, with the output stage included.
- **Read by software.** A read removes a word only when a word was valid in the cycle of the read.
- **Full port during a clear.** A write to a full queue in the cycle of a clear is dropped and sets `que_ovf`.
- **Not built queues** report full and empty at all times.
- **Queue parity event.** It comes once for each wrong word, also when an engine refuses the word.
- **Hardware loads** wait for a cycle without a register write, and are repeated until they are done.
- **DMA.** A request falls when its enable is turned off.
- **Fault injection.** `inj_reg` inverts the stored parity bit of the timing registers (numbers 9 to 15), in a safety build of the selected register. A second fault on the same register makes the parity right again.

**Safety build:**

- **Where the CRC is made.** The write stage makes it for the command, transmit and target transmit queue. The engines make it for the other three, and the output stage checks these.
- **Sequence count.** Each side of a queue counts its words with 8 bits. The count is part of the CRC and is not stored, so a lost, repeated or stale word is found. A clear of the queue sets both counts to 0.
- **A wrong response or received word** is delivered to software and gives the event. Software reads `i2c_sfty_raw` or uses the alarm outputs before it uses the data.
- **Injection** inverts one CRC bit of the next word that is written into the selected queue.
- **Copy.** With `PARA_COPY` = 1 the logic is the same and only the queue memories are replaced by the port `i_qmem_rd`.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation: TEST-001 | `i_reg_wr_en` with a port address: word in the queue, level + 1 |
| MFN-02 | Simulation: TEST-001 | `i_reg_rd_en` with a port address: next word at the read port, level - 1 |
| MFN-03 | Simulation: TEST-019 | Level passes the threshold: `o_dma_*_req` = 1 |
| MFN-04 | Simulation: TEST-018 | Event pulse, level or injection: raw bit, then output |
| MFN-05 | Simulation: TEST-025 | Word leaves a queue: error flag with the word, event |
| MFN-06 | Simulation: TEST-025 | Every cycle: event `s_reg_par` |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis when a library is chosen | IP owner | Open |

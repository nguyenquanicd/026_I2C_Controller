---
module: "m_i2c_ctrl_bit"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M03. m_i2c_ctrl_bit module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL is `rtl/m_i2c_ctrl_bit.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_ctrl_bit` |
| Parent and instance names | m_i2c_top / u_ctrl_bit |
| Purpose | Makes the SCL waveform and forms START, bits and STOP for the controller. |
| TOP requirements implemented | REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-006, REQ-FUNC-007, REQ-ERR-001, REQ-ERR-002, REQ-CLK-003 |
| Clock and reset domains | CLK-CORE, `i_rst_n_core` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Programmable times for all conditions | Always | REQ-FUNC-003 |
| MF-02 | Second timing set for High-speed | `PARA_EN_HS` = 1 | REQ-FUNC-006 |
| MF-03 | Fixed SCL without sampling | `PARA_EN_UFM` = 1 and `speed` = 0x2 | REQ-FUNC-007 |
| MF-04 | Loss detection in each released bit | Not in Ultra Fast-mode | REQ-FUNC-004 |
| MF-05 | Extend time-out | `ext_ctrl` not 0 | REQ-ERR-001 |
| MF-06 | Stop by the watchdog | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-012 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Bit | `i_bit_valid` with a bit operation | One SCL pulse, SDA sampled | One SCL period | REQ-FUNC-003 |
| MFN-02 | START, repeated START, STOP | Operation request | SDA edge while SCL is high | Setup and hold time | REQ-FUNC-003 |
| MFN-03 | Loss of arbitration | SDA is 0 while 1 is sent | Both lines released, `o_bit_err` | 1 after the sample | REQ-FUNC-004 |
| MFN-04 | Extend time-out | Sum above the limit | Both lines released, `o_bit_err` | 1 | REQ-ERR-001 |
| MFN-05 | Recovery pulse | Pulse operation | One SCL pulse without a START | One SCL period | REQ-ERR-002 |
| MFN-06 | Ultra Fast-mode bit | `speed` = 0x2 | SCL period from the two counters only | One SCL period | REQ-FUNC-007 |
| MFN-07 | Stop | `i_sfty_stop` | Both lines released | 1 | REQ-SAFE-012 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Request decoder | function | Keeps the operation until it is done and splits it into START, bit and STOP requests. | Operation (3), data bit, High-speed flag | `w_op_end` (Bit engine); `w_ext_to` (Extend timer); port group BITRQ | `w_req_start`, `w_req_bit`, `w_req_stop`, `w_req_any`, `w_ext_to` (Bit engine); `w_wait_req` (Extend timer); port group BITRQ |
| Bit engine | function | State machine that makes SCL and the SDA edges (section 7). | State (4) | `w_req_start`, `w_req_bit`, `w_req_stop`, `w_req_any`, `w_ext_to` (Request decoder); `w_arb_lost` (Line drive and compare); `w_tmr_zero` (Bit timer); port group BUSY | `w_op_end` (Request decoder); `w_scl_nxt`, `w_sda_nxt`, `w_sample` (Line drive and compare); `w_tmr_load`, `w_tmr_sel` (Bit timer) |
| Line drive and compare | function | Registers the two line requests, samples SDA at the end of the high time and compares it with the sent bit. | Line flops (4), sample flop, loss flag | `w_scl_nxt`, `w_sda_nxt`, `w_sample` (Bit engine); port group FLT | `w_arb_lost` (Bit engine); port group RES; port group LINE |
| Bit timer | function | Down counter with a registered zero flag. It loads the time of the next phase (DP-002). | Counter (14), zero flag | `w_tmr_load`, `w_tmr_sel` (Bit engine); port group CFG | `w_tmr_zero` (Bit engine) |
| Extend timer | function | Adds the ticks in which this controller holds SCL low without a request, within one byte. | Sum (16), limit flag | `w_wait_req` (Request decoder); port group TICK | `w_ext_to` (Request decoder) |

The port groups are listed in section 5.2.

### 4.2 Block diagram

![Block diagram of m_i2c_ctrl_bit](figures/m_i2c_ctrl_bit_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_ctrl_bit_block_diagram.drawio",
  "table_suffix": "M_I2C_CTRL_BIT",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_ctrl_bit",
      "(m_i2c_ctrl_bit)"
    ],
    "block_label": [
      "u_ctrl_bit",
      "(m_i2c_ctrl_bit)"
    ],
    "block_row": [
      "m_i2c_ctrl_bit",
      "Makes the SCL waveform and forms START, bits and STOP for the controller.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_ctrl_bit frame",
    "Makes the SCL waveform and forms START, bits and STOP for the controller.",
    "Section 1"
  ],
  "frame_interfaces": [
    "BITRQ",
    "RES",
    "BUSY",
    "LINE",
    "FLT",
    "CFG",
    "TICK",
    "SFTY"
  ],
  "blocks": [
    {
      "key": "req",
      "label": [
        "Request decoder",
        "(function)"
      ],
      "width": 220,
      "row": 0,
      "col": 0,
      "row_name": "Request decoder (function)",
      "function": "Keeps the operation until it is done and splits it into START, bit and STOP requests.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "bit",
      "label": [
        "Bit engine",
        "(function)"
      ],
      "width": 140,
      "row": 0,
      "col": 1,
      "row_name": "Bit engine (function)",
      "function": "State machine that makes SCL and the SDA edges (section 7).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "drv",
      "label": [
        "Line drive and compare",
        "(function)"
      ],
      "width": 240,
      "row": 0,
      "col": 2,
      "row_name": "Line drive and compare (function)",
      "function": "Registers the two line requests, samples SDA at the end of the high time and compares it with the sent bit.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "tmr",
      "label": [
        "Bit timer",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 1,
      "row_name": "Bit timer (function)",
      "function": "Down counter with a registered zero flag. It loads the time of the next phase (DP-002).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "ext",
      "label": [
        "Extend timer",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 0,
      "row_name": "Extend timer (function)",
      "function": "Adds the ticks in which this controller holds SCL low without a request, from START to STOP.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "REQ",
      "src": "req",
      "src_side": "R",
      "dst": "bit",
      "dst_side": "L"
    },
    {
      "id": "DRV",
      "src": "bit",
      "src_side": "R",
      "dst": "drv",
      "dst_side": "L"
    },
    {
      "id": "TMR",
      "src": "bit",
      "src_side": "B",
      "dst": "tmr",
      "dst_side": "T"
    },
    {
      "id": "EXT",
      "src": "ext",
      "src_side": "T",
      "dst": "req",
      "dst_side": "B"
    }
  ],
  "externals": [
    {
      "id": "BITRQ",
      "block": "req",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "BITRQ",
        "Bit requests"
      ]
    },
    {
      "id": "RES",
      "block": "drv",
      "side": "B",
      "dir": "out",
      "pos": -60,
      "text": [
        "RES",
        "Bit results"
      ]
    },
    {
      "id": "BUSY",
      "block": "bit",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "BUSY",
        "Bus state"
      ]
    },
    {
      "id": "LINE",
      "block": "drv",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "LINE",
        "Line requests"
      ]
    },
    {
      "id": "FLT",
      "block": "drv",
      "side": "B",
      "dir": "in",
      "pos": 60,
      "text": [
        "FLT",
        "Filtered lines"
      ]
    },
    {
      "id": "CFG",
      "block": "tmr",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "CFG",
        "Times"
      ]
    },
    {
      "id": "TICK",
      "block": "ext",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "TICK",
        "Microsecond tick"
      ]
    },
    {
      "id": "SFTY",
      "block": "tmr",
      "side": "R",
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
      "id": "REQ",
      "name": "Requests",
      "category": "Internal",
      "active": "Request decoder starts",
      "signals": "Request decoder -> Bit engine: w_req_start, w_req_bit, w_req_stop, w_req_any, w_ext_to; Bit engine -> Request decoder: w_op_end"
    },
    {
      "id": "DRV",
      "name": "Line control",
      "category": "Internal",
      "active": "Bit engine starts",
      "signals": "Bit engine -> Line drive and compare: w_scl_nxt, w_sda_nxt, w_sample; Line drive and compare -> Bit engine: w_arb_lost"
    },
    {
      "id": "TMR",
      "name": "Phase times",
      "category": "Internal",
      "active": "Bit engine starts",
      "signals": "Bit engine -> Bit timer: w_tmr_load, w_tmr_sel; Bit timer -> Bit engine: w_tmr_zero"
    },
    {
      "id": "EXT",
      "name": "Extend control",
      "category": "Internal",
      "active": "Extend timer starts",
      "signals": "Extend timer -> Request decoder: w_ext_to; Request decoder -> Extend timer: w_wait_req"
    },
    {
      "id": "BITRQ",
      "name": "Bit requests",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_bit_valid, i_bit_op, i_bit_data, i_bit_hs; out: o_bit_ready"
    },
    {
      "id": "RES",
      "name": "Bit results",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_bit_done, o_bit_rdata, o_bit_err"
    },
    {
      "id": "BUSY",
      "name": "Bus state",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_bus_busy, i_low_to"
    },
    {
      "id": "LINE",
      "name": "Line requests",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_ctrl_scl, o_ctrl_sda, o_ctrl_cs_en, o_ctrl_hs"
    },
    {
      "id": "FLT",
      "name": "Filtered lines",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_scl_flt, i_sda_flt"
    },
    {
      "id": "CFG",
      "name": "Times",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cfg_speed, i_cfg_high, i_cfg_low, i_cfg_sta_su, i_cfg_sta_hd, i_cfg_buf, i_cfg_sto_su, i_cfg_dat_su, i_cfg_dat_hd, i_cfg_hs_high, i_cfg_hs_low, i_cfg_hs_dat_su, i_cfg_hs_dat_hd, i_cfg_hs_cond, i_cfg_ext_ctrl, i_cfg_low_max"
    },
    {
      "id": "TICK",
      "name": "Microsecond tick",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_tick"
    },
    {
      "id": "SFTY",
      "name": "Safety signals",
      "category": "Port",
      "active": "Both",
      "signals": "in: i_sfty_stop; out: o_scl_held"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_ctrl_bit. Source: `figures/m_i2c_ctrl_bit_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_core` | input | 1 | clock | CLK-CORE | Running | Core clock | Parent `i_clk_core` |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Core reset, active low | u_rst_core |
| `i_bit_valid` | input | 1 | level | CLK-CORE | 0 | A bit operation is requested | u_ctrl_cmd `o_bit_valid` |
| `i_bit_op` | input | 3 | data, valid with bit_valid | CLK-CORE | 0 | START, bit, STOP, recovery pulse or long low | u_ctrl_cmd `o_bit_op` |
| `i_bit_data` | input | 1 | data, valid with bit_valid | CLK-CORE | 0 | Value of SDA; 1 also for a received bit | u_ctrl_cmd `o_bit_data` |
| `i_bit_hs` | input | 1 | static during an operation | CLK-CORE | 0 | 1 = High-speed timing | u_ctrl_cmd `o_bit_hs` |
| `i_bit_cancel` | input | 1 | level | CLK-CORE | 0 | Bit requests of the command engine | u_ctrl_cmd `o_bit_cancel` |
| `i_bit_inj_arb` | input | 1 | level | CLK-CORE | 0 | Bit requests of the command engine | u_ctrl_cmd `o_bit_inj_arb` |
| `o_bit_ready` | output | 1 | level | CLK-CORE | 1 | The operation is accepted | u_ctrl_cmd `i_bit_ready` |
| `o_bit_done` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | The operation has ended | u_ctrl_cmd `i_bit_done` |
| `o_bit_rdata` | output | 1 | data, valid with bit_done | CLK-CORE | 0 | SDA sampled while SCL was high | u_ctrl_cmd `i_bit_rdata` |
| `o_bit_err` | output | 4 | pulse, 1 cycle each | CLK-CORE | 0 | Bit 0 arbitration lost, 1 low time-out, 2 extend time-out, 3 no START | u_ctrl_cmd `i_bit_err` |
| `o_fsm_err` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | A state register held an illegal value | u_glue `i_bit_fsm_err` |
| `o_ctrl_scl` | output | 1 | level | CLK-CORE | 1 | 0 = pull SCL low | u_pad `i_ctrl_scl` |
| `o_ctrl_sda` | output | 1 | level | CLK-CORE | 1 | 0 = pull SDA low | u_pad `i_ctrl_sda` |
| `o_ctrl_cs_en` | output | 1 | level | CLK-CORE | 0 | Current source request | u_pad `i_ctrl_cs_en` |
| `o_ctrl_hs` | output | 1 | level | CLK-CORE | 0 | The controller frame is in High-speed mode | u_pad `i_ctrl_hs` |
| `o_ctrl_rls` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Extend time-out: the bit engine has released both lines and the pad stage ends the frame | u_pad `i_ctrl_rls` |
| `i_scl_flt` | input | 1 | level | CLK-CORE | 1 | Filtered SCL | u_pad `o_scl_flt` |
| `i_sda_flt` | input | 1 | level | CLK-CORE | 1 | Filtered SDA | u_pad `o_sda_flt` |
| `i_bus_busy` | input | 1 | level | CLK-CORE | 1 | 1 from START until the bus is free | u_pad `o_bus_busy` |
| `i_low_to` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | SCL was low for longer than the limit | u_pad `o_low_to` |
| `i_tick` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | One microsecond has passed | u_pad `o_tick` |
| `i_cfg_speed` | input | 2 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_config_speed`, u_ctrl_cmd `i_cfg_speed`, u_pad `i_cfg_speed` |
| `i_cfg_high` | input | 14 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_scl_high` |
| `i_cfg_low` | input | 14 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_scl_low` |
| `i_cfg_sta_su` | input | 14 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_sta_sta_su` |
| `i_cfg_sta_hd` | input | 14 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_sta_sta_hd` |
| `i_cfg_buf` | input | 14 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_sto_buf`, u_pad `i_cfg_buf` |
| `i_cfg_sto_su` | input | 14 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_sto_sto_su` |
| `i_cfg_dat_su` | input | 12 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_sda_dat_su`, u_tgt `i_cfg_dat_su` |
| `i_cfg_dat_hd` | input | 12 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_sda_dat_hd`, u_tgt `i_cfg_dat_hd` |
| `i_cfg_hs_high` | input | 12 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_hs_scl_hs_high` |
| `i_cfg_hs_low` | input | 12 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_hs_scl_hs_low` |
| `i_cfg_hs_dat_su` | input | 6 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_hs_sda_hs_dat_su`, u_tgt `i_cfg_hs_dat_su` |
| `i_cfg_hs_dat_hd` | input | 6 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_hs_sda_hs_dat_hd`, u_tgt `i_cfg_hs_dat_hd` |
| `i_cfg_hs_cond` | input | 10 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_tm_hs_sda_hs_cond` |
| `i_cfg_ext_ctrl` | input | 16 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_to_ext_ext_ctrl` |
| `i_cfg_low_max` | input | 16 | static | CLK-CORE | Workbook | Quasi-static settings | u_csr `o_i2c_to_low_low_max`, u_pad `i_cfg_low_max` |
| `i_inj_ext` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Injection: the next clock extension counts as too long | u_sfty_mon `o_inj` |
| `i_inj_fsm` | input | 1 | level, until the error is reported | CLK-CORE | 0 | Injection: the state check sees an unused code | u_sfty_mon `o_inj_fsm` |
| `i_sfty_stop` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Watchdog: end the running operation | u_sfty_mon `o_sfty_stop` |
| `o_scl_held` | output | 1 | level | CLK-CORE | 0 | This engine holds SCL low and waits | u_sfty_mon `i_scl_held` |

The names, the directions and the number of the ports agree with the RTL file of 2026-12-26. Ports of one group have the function text of the group.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| BITRQ, Bit requests | `i_bit_valid`, `i_bit_op`, `i_bit_data`, `i_bit_hs`, `o_bit_ready` | Peer | Valid and ready |
| RES, Bit results | `o_bit_done`, `o_bit_rdata`, `o_bit_err` | This module | One-cycle pulses |
| BUSY, Bus state | `i_bus_busy`, `i_low_to` | Peer | Level and pulse of u_pad |
| LINE, Line requests | `o_ctrl_scl`, `o_ctrl_sda`, `o_ctrl_cs_en`, `o_ctrl_hs` | This module | 0 pulls a line low |
| FLT, Filtered lines | `i_scl_flt`, `i_sda_flt` | Peer | Level |
| CFG, Times | `i_cfg_*` | Peer | Quasi-static |
| TICK, Microsecond tick | `i_tick` | Peer | One-cycle pulse |
| SFTY, Safety signals | `i_inj_ext`, `i_inj_fsm`, `i_sfty_stop`, `o_scl_held` | Both | One-cycle pulse and three levels |

- **Order of requests:** the next request may come while the last bit is still on the bus. If it is there before the low time ends, SCL has no gap.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_EN_CTRL` | 1 | 0, 1 | m_i2c_ctrl_cmd, m_i2c_ctrl_bit and four queues |
| `PARA_EN_HS` | 1 | 0, 1 | Controller code, second timing set |
| `PARA_EN_UFM` | 1 | 0, 1 | Push-pull output values |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

### 7.1 Bit engine

Makes SCL and the SDA edges of one bit or one bus condition. Clock CLK-CORE. The transition priorities are in TOP section 10.1.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_BIT_FREE | Waits for a START request on a free bus | Both lines released | STAH: `w_req_start && !i_bus_busy` |
| ENUM_ST_BIT_STAH | Counts the START hold time | SDA low | LOWA: `w_tmr_zero` |
| ENUM_ST_BIT_LOWA | Waits for the SDA hold time, then puts the next bit on SDA | SCL low; SDA changes at the end | LOWB: `w_tmr_zero` |
| ENUM_ST_BIT_LOWB | Counts the rest of the low time; waits here when no request is present | SCL low | RISE: `w_tmr_zero && w_req_any` |
| ENUM_ST_BIT_RISE | Releases SCL and waits until the line is high | SCL released | HIGH: `i_scl_flt && w_req_bit`<br>RSTA: `i_scl_flt && w_req_start`<br>STOP: `i_scl_flt && w_req_stop` |
| ENUM_ST_BIT_HIGH | Counts the high time and samples SDA | `o_bit_rdata` valid at the end | LOWA: `w_tmr_zero \|\| !i_scl_flt` |
| ENUM_ST_BIT_RSTA | Counts the setup time, then pulls SDA low | SDA high, then low | STAH: `w_tmr_zero` |
| ENUM_ST_BIT_STOP | Counts the setup time, then releases SDA | SDA low, then released | BUF: `w_tmr_zero` |
| ENUM_ST_BIT_BUF | Counts the bus free time after the lines are high | Both lines released | FREE: `w_tmr_zero` |

From any state to ENUM_ST_BIT_BUF: `w_arb_lost \|\| i_low_to \|\| w_ext_to`. Both lines are released in the same clock.

![FSM state diagram: Bit engine](figures/i2c_fsm_bit.svg)

```json
{
  "page_name": "FSM_BIT",
  "out_name": "i2c_fsm_bit.drawio",
  "function": "Bit engine",
  "initial": "ENUM_ST_BIT_FREE",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_BIT_FREE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_STAH",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_LOWA",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_LOWB",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_RISE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_HIGH",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_RSTA",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_STOP",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_BUF",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_BIT_FREE",
      "dst": "ENUM_ST_BIT_FREE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_STAH",
      "dst": "ENUM_ST_BIT_STAH",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_LOWA",
      "dst": "ENUM_ST_BIT_LOWA",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_LOWB",
      "dst": "ENUM_ST_BIT_LOWB",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_RISE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_HIGH",
      "dst": "ENUM_ST_BIT_HIGH",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_RSTA",
      "dst": "ENUM_ST_BIT_RSTA",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_STOP",
      "dst": "ENUM_ST_BIT_STOP",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_BUF",
      "dst": "ENUM_ST_BIT_BUF",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_FREE",
      "dst": "ENUM_ST_BIT_STAH",
      "label": "START allowed",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_STAH",
      "dst": "ENUM_ST_BIT_LOWA",
      "label": "hold time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_LOWA",
      "dst": "ENUM_ST_BIT_LOWB",
      "label": "data placed",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_LOWB",
      "dst": "ENUM_ST_BIT_RISE",
      "label": "low time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_HIGH",
      "label": "bit clock high",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_RSTA",
      "label": "repeated START",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_STOP",
      "label": "STOP",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_HIGH",
      "dst": "ENUM_ST_BIT_LOWA",
      "label": "high time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RSTA",
      "dst": "ENUM_ST_BIT_STAH",
      "label": "setup time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_STOP",
      "dst": "ENUM_ST_BIT_BUF",
      "label": "setup time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_BUF",
      "dst": "ENUM_ST_BIT_FREE",
      "label": "free time over",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "START allowed",
      "expression": "w_req_start && !i_bus_busy"
    },
    {
      "label": "hold time over",
      "expression": "w_tmr_zero"
    },
    {
      "label": "data placed",
      "expression": "w_tmr_zero"
    },
    {
      "label": "low time over",
      "expression": "w_tmr_zero && w_req_any"
    },
    {
      "label": "bit clock high",
      "expression": "i_scl_flt && w_req_bit"
    },
    {
      "label": "repeated START",
      "expression": "i_scl_flt && w_req_start"
    },
    {
      "label": "STOP",
      "expression": "i_scl_flt && w_req_stop"
    },
    {
      "label": "high time over",
      "expression": "w_tmr_zero || !i_scl_flt"
    },
    {
      "label": "setup time over",
      "expression": "w_tmr_zero"
    },
    {
      "label": "free time over",
      "expression": "w_tmr_zero"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_BIT_FREE": [
        900,
        300
      ],
      "ENUM_ST_BIT_STAH": [
        1452,
        300
      ],
      "ENUM_ST_BIT_LOWA": [
        2004,
        300
      ],
      "ENUM_ST_BIT_LOWB": [
        2556,
        300
      ],
      "ENUM_ST_BIT_RISE": [
        2556,
        729
      ],
      "ENUM_ST_BIT_HIGH": [
        2004,
        679
      ],
      "ENUM_ST_BIT_RSTA": [
        1452,
        1026
      ],
      "ENUM_ST_BIT_STOP": [
        2280,
        1323
      ],
      "ENUM_ST_BIT_BUF": [
        900,
        1323
      ]
    }
  },
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_BIT_BUF",
      "expression": "w_arb_lost || i_low_to || w_ext_to",
      "note": "Both lines are released in the same clock."
    }
  ]
}
```

*Figure 7-1. FSM state diagram: Bit engine. Source: `figures/i2c_fsm_bit.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01 | success: the phases of one bit with their times | state, timer loaded with, i_bit_valid, o_ctrl_scl, o_ctrl_sda, SCL, i_scl_flt, o_bit_done | [MWF-01](figures/i2c_ctrl_bit_wf_bit.svg) |
| MWF-02 | MFN-02 | success: repeated START and STOP | SCL, SDA, state, operation | [MWF-02](figures/i2c_ctrl_bit_wf_restart.svg) |
| WF-002 | MFN-02 | TOP section 10.3: 7-bit write of two bytes, with STOP | frame, SDA driver, command engine, o_cmd_ready, o_tx_ready, o_resp_valid, o_int_ctrl | [WF-002](../figures/i2c_wf_write.svg) |
| WF-007 | MFN-01 | TOP section 10.3: a target stretches SCL after the acknowledge | phase, SCL, SDA, w_ctrl_scl, SCL request, bit engine | [WF-007](../figures/i2c_wf_stretch.svg) |
| WF-008 | MFN-03 | TOP section 10.3: arbitration lost in the address, then a retry | phase, SCL, SDA, w_ctrl_sda, its SDA, bit engine, arb_lost event | [WF-008](../figures/i2c_wf_arb_lost.svg) |
| WF-009 | MFN-04 | TOP section 10.3: transmit queue empty, then receive queue full | frame, SDA driver, SCL held low, i_tx_valid, o_tx_ready, o_rx_valid, i_rx_ready, extend sum | [WF-009](../figures/i2c_wf_queue_wait.svg) |
| WF-011 | MFN-05 | TOP section 10.3: bus recovery with up to nine clock pulses | phase, SCL, SDA, w_ctrl_sda, pulse, recover, rec_done event | [WF-011](../figures/i2c_wf_recovery.svg) |
| WF-013 | MFN-06 | TOP section 10.3: Ultra Fast-mode write with push-pull lines | phase, SCL, SDA, o_pad_sda_oe, o_pad_scl_oe, o_pad_drv_sel | [WF-013](../figures/i2c_wf_ufm_write.svg) |
| WF-027 | MFN-03 | TOP section 10.3: corner: arbitration lost in the acknowledge bit of a read | phase, SCL, SDA, w_ctrl_sda, its SDA, command engine, count, err, arb_lost event | [WF-027](../figures/i2c_wf_arb_lost_ack.svg) |

![MWF-01: the phases of one bit with their times](figures/i2c_ctrl_bit_wf_bit.svg)

```wavedrom
{
 "signal": [
  [
   "Engine",
   {
    "name": "state",
    "wave": "==.=..=.=..=.",
    "data": [
     "HIGH",
     "LOWA",
     "LOWB",
     "RISE",
     "HIGH",
     "LOWA"
    ]
   }
  ],
  [
   "Timer",
   {
    "name": "timer loaded with",
    "wave": "==.=..=.=..=.",
    "data": [
     "high",
     "dat_hd",
     "low, rest",
     "stopped",
     "high",
     "dat_hd"
    ]
   }
  ],
  [
   "Requests",
   {
    "name": "i_bit_valid",
    "wave": "1............"
   }
  ],
  [
   "Lines",
   {
    "name": "o_ctrl_scl",
    "wave": "10....1....0."
   },
   {
    "name": "o_ctrl_sda",
    "wave": "0..1........."
   }
  ],
  [
   "Bus",
   {
    "name": "SCL",
    "wave": "10.....1...0."
   },
   {
    "name": "i_scl_flt",
    "wave": "1.0.....1...0"
   }
  ],
  [
   "Result",
   {
    "name": "o_bit_done",
    "wave": "010........10"
   }
  ]
 ],
 "head": {
  "text": "MWF-01: the phases of one bit with their times"
 },
 "foot": {
  "text": "Cells are not to scale. The high time starts when the filtered SCL is high."
 },
 "config": {
  "hscale": 1
 }
}
```

![MWF-02: repeated START and STOP](figures/i2c_ctrl_bit_wf_restart.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "SCL",
    "wave": "0.1.0.1|0.1..."
   },
   {
    "name": "SDA",
    "wave": "01.0.1.|0..1.."
   }
  ],
  [
   "Engine",
   {
    "name": "state",
    "wave": "=======|====.=",
    "data": [
     "LOWA",
     "LOWB",
     "RSTA",
     "STAH",
     "LOWA",
     "LOWB",
     "HIGH",
     "LOWA",
     "LOWB",
     "STOP",
     "BUF",
     "FREE"
    ]
   },
   {
    "name": "operation",
    "wave": "=...=..|=....=",
    "data": [
     "repeated START",
     "bits",
     "STOP",
     "none"
    ]
   }
  ]
 ],
 "head": {
  "text": "MWF-02: repeated START and STOP"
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
| `i2c_tm_scl`, `i2c_tm_sta`, `i2c_tm_sto`, `i2c_tm_sda` | rw | Times of Sm, Fm, Fm+ and UFm |
| `i2c_tm_hs_scl.hs_high`, `i2c_tm_hs_scl.hs_low`, `i2c_tm_hs_sda.hs_dat_su`, `i2c_tm_hs_sda.hs_dat_hd`, `i2c_tm_hs_sda.hs_cond` | rw | Times of High-speed mode |
| `i2c_to_ext.ext_ctrl` | rw | Extend limit |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Bit timer to state, DP-002: about 10 levels (14-bit down counter), counted from the structure | Zero flag registered one cycle early |

Area and power estimate: about 70 flops, at the default parameters. Flops hold their value when their block is idle. The measured gate depth is in TOP section 13.2.

## 11. Reset, errors and corner cases

- A time value of 0 acts as 1.
- Another controller ends the high time early: the engine goes to the low phase at once, so both clocks stay joined.
- SCL is held low by another device: the engine waits in RISE until SCL is high.
- A request that comes late in the low phase gets its full SDA setup time.
- Loss and end of the high time in the same cycle: the loss wins.
- In Ultra Fast-mode the filtered lines are ignored and no loss is possible.

**Behavior fixed while the RTL was written (TOP DEC-020):**

- **Operations.** Code 5 releases SCL and SDA without a check of SDA; it is used by the recovery.
- **Error bit 3.** It reports that a START was not possible. A START or STOP that another device disturbs counts as a lost arbitration.
- **Extend time-out.** Both lines are released at once and no STOP is sent. `o_ctrl_rls` tells the pad stage that the frame has ended.
- **Long low** ends at once when `low_max` = 0.
- **SCL falls during a START hold time.** The engine goes on with the low phase.

**Safety build:**

- `i_sfty_stop` has the effect of `i_low_to`: both lines are released in the next cycle and no STOP is sent. It has no `o_bit_err` of its own, because the command engine gets the same pulse.
- `i_inj_fsm` changes only the state value that the reported check sees. The engine keeps its state, and an operation is not disturbed.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation: TEST-002, TEST-003 | `i_bit_valid` with a bit operation: one SCL pulse, SDA sampled |
| MFN-02 | Simulation: TEST-002, TEST-003 | Operation request: SDA edge while SCL is high |
| MFN-03 | Simulation: TEST-004 | SDA is 0 while 1 is sent: both lines released, `o_bit_err` |
| MFN-04 | Simulation: TEST-015 | Sum above the limit: both lines released, `o_bit_err` |
| MFN-05 | Simulation: TEST-016 | Pulse operation: one SCL pulse without a START |
| MFN-06 | Simulation: TEST-007 | `speed` = 0x2: SCL period from the two counters only |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis when a library is chosen | IP owner | Open |

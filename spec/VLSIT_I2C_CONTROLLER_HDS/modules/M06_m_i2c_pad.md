---
module: "m_i2c_pad"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M06. m_i2c_pad module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL is `rtl/m_i2c_pad.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_pad` |
| Parent and instance names | m_i2c_top / u_pad |
| Purpose | Drives all pad controls, filters the inputs, and finds bus events for both roles. |
| TOP requirements implemented | REQ-IF-001, REQ-IF-002, REQ-RESET-001, REQ-ERR-001, REQ-SAFE-003, REQ-FUNC-006, REQ-FUNC-007, REQ-CLK-003 |
| Clock and reset domains | CLK-CORE, `i_rst_n_core` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Open-drain signalling with the output enable | All modes except Ultra Fast-mode | REQ-IF-001 |
| MF-02 | Push-pull signalling | `PARA_EN_UFM` = 1 and `speed` = 0x2 | REQ-FUNC-007 |
| MF-03 | Digital spike filter for two speeds | Always | REQ-FUNC-006 |
| MF-04 | START, STOP, bus busy and low time-out | Always | REQ-ERR-001 |
| MF-05 | Loopback | `loop_en` = 1 | REQ-SAFE-003 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Drive the lines | Line requests change | Output enable or value changes | 1 | REQ-IF-001, REQ-IF-002 |
| MFN-02 | Filter | Pin changes for the filter length | Filtered line changes | 2 to 3 + filter length | REQ-FUNC-006 |
| MFN-03 | Bus events | Edges of the filtered lines | One pulse for each event | 1 | REQ-FUNC-006 |
| MFN-04 | Low time-out | SCL low for `low_max` ticks | `o_low_to` | 1 | REQ-ERR-001 |
| MFN-05 | Release in reset | `i_rst_n_core` = 0 | All enables 0 | 0 | REQ-RESET-001 |
| MFN-06 | Loopback | `loop_en` = 1 | Requests return to the filter | 1 | REQ-SAFE-003 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| u_sync | instance (`m_vlsit_afifo_cell_sync`) | Three synchronizers for SCL, SDA and the alert line. | See 000_Common | port group PINS | `w_scl_sync`, `w_sda_sync` (Spike filter) |
| Spike filter | function | Takes a new level only after it was stable for the programmed number of cycles (DP-008). In loopback it takes the merged requests. | Counters (2 x 6), filtered lines (2) | `w_scl_sync`, `w_sda_sync` (u_sync); `w_loop_scl`, `w_loop_sda` (Output merge) | `reg_scl_flt`, `reg_sda_flt` (Bus monitor); port group FLTO |
| Bus monitor | function | Finds edges, START and STOP, and holds bus busy until the bus free condition. | Last levels (2), busy flag, idle counter (8) | `reg_scl_flt`, `reg_sda_flt` (Spike filter); `w_tick` (Tick and low timer) | `w_scl_low` (Tick and low timer); port group EVO; port group STS |
| Scan clock select | function | Library clock multiplexers and the clock inverter for the two detector clocks. | None | port group SCAN | `w_scan_off_n` (Output merge); port group PCK |
| Output merge | function | Joins the requests of both roles, selects push-pull or open drain, drive and filter, and registers all pad controls. The hold of the detector is added behind the flop by an OR cell. | Pad control flops (10) | `w_scan_off_n` (Scan clock select); port group LINE | `w_loop_scl`, `w_loop_sda` (Spike filter); port group PADO |
| Tick and low timer | function | Makes the 1 us tick and counts the low time of SCL (DP-001). | Prescaler (10), low timer (16), flag | `w_scl_low` (Bus monitor); port group CFG | `w_tick` (Bus monitor); port group TIM |

The port groups are listed in section 5.2.

### 4.2 Block diagram

![Block diagram of m_i2c_pad](figures/m_i2c_pad_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_pad_block_diagram.drawio",
  "table_suffix": "M_I2C_PAD",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_pad",
      "(m_i2c_pad)"
    ],
    "block_label": [
      "u_pad",
      "(m_i2c_pad)"
    ],
    "block_row": [
      "m_i2c_pad",
      "Drives all pad controls, filters the inputs, and finds bus events for both roles.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_pad frame",
    "Drives all pad controls, filters the inputs, and finds bus events for both roles.",
    "Section 1"
  ],
  "frame_interfaces": [
    "PINS",
    "FLTO",
    "EVO",
    "STS",
    "TIM",
    "CFG",
    "LINE",
    "PADO",
    "PCK",
    "SCAN"
  ],
  "blocks": [
    {
      "key": "syn",
      "label": [
        "u_sync",
        "(m_vlsit_afifo_cell_sync)"
      ],
      "width": 260,
      "row": 0,
      "col": 0,
      "row_name": "u_sync (m_vlsit_afifo_cell_sync)",
      "function": "Three synchronizers for SCL, SDA and the alert line.",
      "source": "Section 4.1"
    },
    {
      "key": "flt",
      "label": [
        "Spike filter",
        "(function)"
      ],
      "width": 180,
      "row": 0,
      "col": 1,
      "row_name": "Spike filter (function)",
      "function": "Takes a new level only after it was stable for the programmed number of cycles (DP-008). In loopback it takes the merged requests.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "mon",
      "label": [
        "Bus monitor",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 2,
      "row_name": "Bus monitor (function)",
      "function": "Finds edges, START and STOP, and holds bus busy until the bus free condition.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "scn",
      "label": [
        "Scan clock select",
        "(function)"
      ],
      "width": 240,
      "row": 1,
      "col": 0,
      "row_name": "Scan clock select (function)",
      "function": "Library clock multiplexers and the clock inverter for the two detector clocks.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "mrg",
      "label": [
        "Output merge",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 1,
      "row_name": "Output merge (function)",
      "function": "Joins the requests of both roles, selects push-pull or open drain, drive and filter, and registers all pad controls. The hold of the detector is added behind the flop by an OR cell.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "tim",
      "label": [
        "Tick and low timer",
        "(function)"
      ],
      "width": 260,
      "row": 1,
      "col": 2,
      "row_name": "Tick and low timer (function)",
      "function": "Makes the 1 us tick and counts the low time of SCL (DP-001).",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "SYN",
      "src": "syn",
      "src_side": "R",
      "dst": "flt",
      "dst_side": "L"
    },
    {
      "id": "FLT",
      "src": "flt",
      "src_side": "R",
      "dst": "mon",
      "dst_side": "L"
    },
    {
      "id": "LOOP",
      "src": "mrg",
      "src_side": "T",
      "dst": "flt",
      "dst_side": "B"
    },
    {
      "id": "MODE",
      "src": "scn",
      "src_side": "R",
      "dst": "mrg",
      "dst_side": "L"
    },
    {
      "id": "LOWT",
      "src": "mon",
      "src_side": "B",
      "dst": "tim",
      "dst_side": "T"
    }
  ],
  "externals": [
    {
      "id": "PINS",
      "block": "syn",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "PINS",
        "Pins"
      ]
    },
    {
      "id": "FLTO",
      "block": "flt",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "FLTO",
        "Filtered lines"
      ]
    },
    {
      "id": "EVO",
      "block": "mon",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "EVO",
        "Bus events"
      ]
    },
    {
      "id": "STS",
      "block": "mon",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "STS",
        "Line status"
      ]
    },
    {
      "id": "TIM",
      "block": "tim",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "TIM",
        "Tick, time-out"
      ]
    },
    {
      "id": "CFG",
      "block": "tim",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "CFG",
        "Settings"
      ]
    },
    {
      "id": "LINE",
      "block": "mrg",
      "side": "B",
      "dir": "in",
      "pos": -60,
      "text": [
        "LINE",
        "Line requests"
      ]
    },
    {
      "id": "PADO",
      "block": "mrg",
      "side": "B",
      "dir": "out",
      "pos": 60,
      "text": [
        "PADO",
        "Pad controls"
      ]
    },
    {
      "id": "PCK",
      "block": "scn",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "PCK",
        "Detector clocks"
      ]
    },
    {
      "id": "SCAN",
      "block": "scn",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "SCAN",
        "Scan pins"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "SYN",
      "name": "Synchronized pins",
      "category": "Internal",
      "active": "u_sync starts",
      "signals": "u_sync -> Spike filter: w_scl_sync, w_sda_sync"
    },
    {
      "id": "FLT",
      "name": "Filtered lines",
      "category": "Internal",
      "active": "Spike filter starts",
      "signals": "Spike filter -> Bus monitor: reg_scl_flt, reg_sda_flt"
    },
    {
      "id": "LOOP",
      "name": "Loopback",
      "category": "Internal",
      "active": "Output merge starts",
      "signals": "Output merge -> Spike filter: w_loop_scl, w_loop_sda"
    },
    {
      "id": "MODE",
      "name": "Scan mode",
      "category": "Internal",
      "active": "Scan clock select starts",
      "signals": "Scan clock select -> Output merge: w_scan_off_n"
    },
    {
      "id": "LOWT",
      "name": "SCL level",
      "category": "Internal",
      "active": "Bus monitor starts",
      "signals": "Bus monitor -> Tick and low timer: w_scl_low; Tick and low timer -> Bus monitor: w_tick"
    },
    {
      "id": "PINS",
      "name": "Pins",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_pad_scl, i_pad_sda, i_pad_alert_n"
    },
    {
      "id": "FLTO",
      "name": "Filtered lines",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_scl_flt, o_sda_flt"
    },
    {
      "id": "EVO",
      "name": "Bus events",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_ev_start, o_ev_stop, o_ev_rise, o_ev_fall, o_bus_busy"
    },
    {
      "id": "STS",
      "name": "Line status",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_sts_pad"
    },
    {
      "id": "TIM",
      "name": "Tick, time-out",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_tick, o_low_to"
    },
    {
      "id": "CFG",
      "name": "Settings",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cfg_*"
    },
    {
      "id": "LINE",
      "name": "Line requests",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_ctrl_scl, i_ctrl_sda, i_ctrl_cs_en, i_ctrl_hs, i_tgt_scl, i_tgt_sda, i_tgt_hs, i_alert_req, i_wake_scl_low"
    },
    {
      "id": "PADO",
      "name": "Pad controls",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_pad_scl, o_pad_scl_oe, o_pad_scl_cs_en, o_pad_sda, o_pad_sda_oe, o_pad_drv_sel, o_pad_flt_sel, o_pad_alert_oe"
    },
    {
      "id": "PCK",
      "name": "Detector clocks",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_clk_scl, o_clk_sda_n"
    },
    {
      "id": "SCAN",
      "name": "Scan pins",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_dft_scan_mode, i_clk_dft_scan"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_pad. Source: `figures/m_i2c_pad_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_core` | input | 1 | clock | CLK-CORE | Running | Core clock | Parent `i_clk_core` |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Core reset, active low | u_rst_core |
| `i_ctrl_scl` | input | 1 | level | CLK-CORE | 1 | 0 = pull SCL low | u_ctrl_bit `o_ctrl_scl` |
| `i_ctrl_sda` | input | 1 | level | CLK-CORE | 1 | 0 = pull SDA low | u_ctrl_bit `o_ctrl_sda` |
| `i_ctrl_cs_en` | input | 1 | level | CLK-CORE | 0 | Current source request | u_ctrl_bit `o_ctrl_cs_en` |
| `i_ctrl_hs` | input | 1 | level | CLK-CORE | 0 | The controller frame is in High-speed mode | u_ctrl_bit `o_ctrl_hs` |
| `i_ctrl_rls` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Extend time-out: the bit engine has released both lines and the pad stage ends the frame | u_ctrl_bit `o_ctrl_rls` |
| `i_tgt_scl` | input | 1 | level | CLK-CORE | 1 | 0 = hold SCL low | u_tgt `o_tgt_scl` |
| `i_tgt_sda` | input | 1 | level | CLK-CORE | 1 | 0 = pull SDA low | u_tgt `o_tgt_sda` |
| `i_tgt_hs` | input | 1 | level | CLK-CORE | 0 | The received frame is in High-speed mode | u_tgt `o_tgt_hs` |
| `i_alert_req` | input | 1 | level | CLK-CORE | 0 | 1 = pull the alert line low | u_tgt `o_alert_req` |
| `i_wake_scl_low` | input | 1 | level | CLK-SCL | 0 | 1 = hold SCL low | u_tgt_wake `o_wake_scl_low` |
| `o_scl_flt` | output | 1 | level | CLK-CORE | 1 | Filtered SCL | u_ctrl_bit `i_scl_flt` |
| `o_sda_flt` | output | 1 | level | CLK-CORE | 1 | Filtered SDA | u_ctrl_bit `i_sda_flt` |
| `o_ev_start` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | START or repeated START seen | u_tgt `i_ev_start` |
| `o_ev_stop` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | STOP seen | u_tgt `i_ev_stop` |
| `o_ev_rise` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Rising edge of the filtered SCL | u_tgt `i_ev_rise` |
| `o_ev_fall` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Falling edge of the filtered SCL | u_tgt `i_ev_fall` |
| `o_bus_busy` | output | 1 | level | CLK-CORE | 1 | 1 from START until the bus is free | u_ctrl_bit `i_bus_busy` |
| `o_low_to` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | SCL was low for longer than the limit | u_ctrl_bit `i_low_to`, u_tgt `i_low_to`, u_glue `i_low_to` |
| `o_tick` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | One microsecond has passed | u_ctrl_bit `i_tick` |
| `o_sts_pad` | output | 4 | level | CLK-CORE | 0xE | SCL, SDA, alert line and bus busy | u_csr, u_host `i_alert_n`, u_glue `i_alert_n` |
| `i_cfg_ctrl_en` | input | 1 | level | CLK-CORE | 0 | Quasi-static settings and fault injection | u_host `o_ctrl_on` |
| `i_cfg_tgt_en` | input | 1 | level | CLK-CORE | 0 | Quasi-static settings and fault injection | u_host `o_tgt_on` |
| `i_cfg_speed` | input | 2 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_config_speed`, u_ctrl_cmd `i_cfg_speed`, u_ctrl_bit `i_cfg_speed` |
| `i_cfg_loop_en` | input | 1 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_config_loop_en` |
| `i_cfg_smb_free` | input | 1 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_config_smb_free` |
| `i_cfg_filt_an` | input | 1 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_config_filt_an` |
| `i_cfg_fs_flt` | input | 6 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_pad_fs_flt` |
| `i_cfg_hs_flt` | input | 6 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_pad_hs_flt` |
| `i_cfg_buf` | input | 14 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_tm_sto_buf`, u_ctrl_bit `i_cfg_buf` |
| `i_cfg_tick` | input | 10 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_tm_tick_tick` |
| `i_cfg_low_max` | input | 16 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_to_low_low_max`, u_ctrl_bit `i_cfg_low_max` |
| `i_cfg_idle` | input | 8 | static | CLK-CORE | Workbook | Quasi-static settings and fault injection | u_csr `o_i2c_to_low_idle` |
| `i_inj_scl` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Quasi-static settings and fault injection | u_csr `o_i2c_inj_inj_scl` |
| `i_pad_scl` | input | 1 | Level; also the clock of the detector | Asynchronous | 1 | SCL from the pad | Parent port |
| `i_pad_sda` | input | 1 | Level; also the clock of the detector | Asynchronous | 1 | SDA from the pad | Parent port |
| `i_pad_alert_n` | input | 1 | Level | Asynchronous | 1 | SMBus alert line, active low | Parent port |
| `o_pad_scl` | output | 1 | Level | CLK-CORE | 0 | SCL output value | Parent port |
| `o_pad_scl_oe` | output | 1 | Level | CLK-CORE, CLK-SCL | 0 | SCL output enable | Parent port |
| `o_pad_scl_cs_en` | output | 1 | Level | CLK-CORE | 0 | Turns the High-speed current source on | Parent port |
| `o_pad_sda` | output | 1 | Level | CLK-CORE | 0 | SDA output value | Parent port |
| `o_pad_sda_oe` | output | 1 | Level | CLK-CORE | 0 | SDA output enable | Parent port |
| `o_pad_drv_sel` | output | 2 | Static during a frame, except at the change to High-speed | CLK-CORE | 0x0 | Drive strength of both pads | Parent port |
| `o_pad_flt_sel` | output | 2 | Static during a frame, except at the change to High-speed | CLK-CORE | 0x0 | Spike filter of both pads: 50 ns, 10 ns, bypass | Parent port |
| `o_pad_alert_oe` | output | 1 | Level | CLK-CORE | 0 | 1 = pull the alert line low | Parent port |
| `o_clk_scl` | output | 1 | clock | CLK-SCL | Pin level | SCL pin after the scan multiplexer | u_tgt_wake `i_clk_scl` |
| `o_clk_sda_n` | output | 1 | clock | CLK-SDA | Pin level | Inverted SDA pin after the scan multiplexer | u_tgt_wake `i_clk_sda_n` |
| `i_dft_scan_mode` | input | 1 | Static | Asynchronous | 0 | Scan mode | Parent port |
| `i_clk_dft_scan` | input | 1 | Clock | Scan clock | 0 | Scan clock of the detector | Parent port |

The table was made from the ports of the RTL file. Ports of one group have the function text of the group.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| PINS, Pins | `i_pad_scl`, `i_pad_sda`, `i_pad_alert_n` | Peer | Asynchronous |
| FLTO, Filtered lines | `o_scl_flt`, `o_sda_flt` | This module | Level |
| EVO, Bus events | `o_ev_start`, `o_ev_stop`, `o_ev_rise`, `o_ev_fall`, `o_bus_busy` | This module | One-cycle pulses and one level |
| STS, Line status | `o_sts_pad` | This module | Level |
| TIM, Tick, time-out | `o_tick`, `o_low_to` | This module | One-cycle pulses |
| CFG, Settings | `i_cfg_*` | Peer | Quasi-static |
| LINE, Line requests | `i_ctrl_scl`, `i_ctrl_sda`, `i_ctrl_cs_en`, `i_ctrl_hs`, `i_tgt_scl`, `i_tgt_sda`, `i_tgt_hs`, `i_alert_req`, `i_wake_scl_low` | Peer | 0 pulls SCL or SDA low; `i_wake_scl_low` = 1 pulls SCL low |
| PADO, Pad controls | `o_pad_scl`, `o_pad_scl_oe`, `o_pad_scl_cs_en`, `o_pad_sda`, `o_pad_sda_oe`, `o_pad_drv_sel`, `o_pad_flt_sel`, `o_pad_alert_oe` | This module | TOP section 6.5 |
| PCK, Detector clocks | `o_clk_scl`, `o_clk_sda_n` | This module | Clock |
| SCAN, Scan pins | `i_dft_scan_mode`, `i_clk_dft_scan` | Peer | Static in functional mode |

- **SCL enable:** `o_pad_scl_oe` = (flop OR `i_wake_scl_low`) AND not scan mode. Both cells are library cells. The two inputs of the OR overlap at the handover, so the enable has no gap.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_EN_HS` | 1 | 0, 1 | Controller code, second timing set |
| `PARA_EN_UFM` | 1 | 0, 1 | Push-pull output values |
| `PARA_EN_WAKE` | 1 | 0, 1 | m_i2c_tgt_wake |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

None: the module has counters, edge detectors and one busy flag.

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-02, MFN-03 | success; corner: spike: a spike is removed and a real edge passes | i_clk_core, i_pad_scl, synchronizer output, counter, o_scl_flt, o_ev_fall | [MWF-01](figures/i2c_pad_wf_filter.svg) |
| MWF-02 | MFN-01 | corner: both roles hold SCL: SCL is released when the last hold ends | i_clk_core, i_ctrl_scl, i_tgt_scl, i_wake_scl_low, o_pad_scl_oe, o_pad_scl | [MWF-02](figures/i2c_pad_wf_merge.svg) |
| WF-001 | MFN-05 | TOP section 10.3: reset release, enable and first START | i_clk_core, i_rst_n_core, w_rst_n_core, ctrl_en, i_cmd_valid, command engine, o_pad_scl_oe, o_pad_sda_oe | [WF-001](../figures/i2c_wf_reset_enable.svg) |
| WF-010 | MFN-04 | TOP section 10.3: SCL held low for longer than the limit | phase, SCL, SDA, o_pad_sda_oe, low timer, command engine, err field, low_to event | [WF-010](../figures/i2c_wf_low_timeout.svg) |
| WF-018 | MFN-03 | TOP section 10.3: target receives a write to one of its addresses | frame, SDA driver, target engine, w_tgt_sda, o_t_rx_valid, t_match event, t_stop event | [WF-018](../figures/i2c_wf_tgt_receive.svg) |
| WF-026 | MFN-06 | TOP section 10.3: self-test in loopback | SCL pin, SDA pin, both oe outputs, inner frame, command engine, target engine, o_resp_valid, o_t_rx_valid | [WF-026](../figures/i2c_wf_loopback.svg) |

![MWF-01: a spike is removed and a real edge passes](figures/i2c_pad_wf_filter.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p............"
   }
  ],
  [
   "Input",
   {
    "name": "i_pad_scl",
    "wave": "101..0......."
   },
   {
    "name": "synchronizer output",
    "wave": "1..01..0....."
   }
  ],
  [
   "Filter",
   {
    "name": "counter",
    "wave": "=...==..===..",
    "data": [
     "0",
     "1",
     "0",
     "1",
     "2",
     "0"
    ]
   },
   {
    "name": "o_scl_flt",
    "wave": "1.........0.."
   }
  ],
  [
   "Monitor",
   {
    "name": "o_ev_fall",
    "wave": "0..........10"
   }
  ]
 ],
 "head": {
  "text": "MWF-01: a spike is removed and a real edge passes"
 },
 "foot": {
  "text": "One cell is one clock cycle. Filter length 3 for this figure."
 },
 "config": {
  "hscale": 1
 }
}
```

![MWF-02: SCL is released when the last hold ends](figures/i2c_pad_wf_merge.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p.......|......."
   }
  ],
  [
   "Requests",
   {
    "name": "i_ctrl_scl",
    "wave": "10..1...|......."
   },
   {
    "name": "i_tgt_scl",
    "wave": "1..0..1.|.0...1."
   },
   {
    "name": "i_wake_scl_low",
    "wave": "0.......|1...0.."
   }
  ],
  [
   "Pad",
   {
    "name": "o_pad_scl_oe",
    "wave": "0.1....0|1.....0"
   },
   {
    "name": "o_pad_scl",
    "wave": "0.......|......."
   }
  ]
 ],
 "head": {
  "text": "MWF-02: SCL is released when the last hold ends"
 },
 "foot": {
  "text": "One cell is one clock cycle."
 },
 "config": {
  "hscale": 1
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_pad.fs_flt`, `i2c_pad.hs_flt`, `i2c_config.filt_an` | rw | Filter lengths, and bypass of the digital filter |
| `i2c_tm_tick.tick`, `i2c_to_low` | rw | Tick and limits |
| `i2c_config.speed`, `i2c_config.loop_en`, `i2c_config.smb_free` | as in the workbook | Mode |
| `i2c_ctrl_sts.scl_in`, `i2c_ctrl_sts.sda_in`, `i2c_ctrl_sts.bus_busy`, `i2c_ctrl_sts.alert` | ro | Line levels |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Synchronizer to filtered line, DP-008: about 9 levels (6-bit counter and compare), counted from the structure | Within target |

Area and power estimate: about 80 flops, at the default parameters. Flops hold their value when their block is idle. The measured gate depth is in TOP section 13.2.

## 11. Reset, errors and corner cases

- Reset sets the enables to 0 without a clock and the filtered lines to 1.
- Both roles hold SCL: the line is released only when all holds are gone.
- The detector and the target engine overlap during the handover, so SCL is not released between them.
- A pulse shorter than the filter length does not change the filtered line and does not restart the low timer.
- With `smb_free` = 1 a bus without a STOP becomes free after both lines were high for the idle time.
- The filter and drive selects change only while SCL is low or the bus is free.

**Behavior fixed while the RTL was written (TOP DEC-023):**

- **Bus busy** is also set by a falling edge of SCL, and it stays set until the bus free time has passed.
- **Bus free timer.** It takes `buf` again while both roles are off, so the first START after a reset is not late.
- **Tick.** A value below 10 works as 10.
- **End of a frame.** A STOP, a low time-out or `i_ctrl_rls` ends the frame of the monitor.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation: TEST-017 | Line requests change: output enable or value changes |
| MFN-02 | Simulation: TEST-006 | Pin changes for the filter length: filtered line changes |
| MFN-03 | Simulation: TEST-006 | Edges of the filtered lines: one pulse for each event |
| MFN-04 | Simulation: TEST-015 | SCL low for `low_max` ticks: `o_low_to` |
| MFN-05 | Simulation: TEST-022 | `i_rst_n_core` = 0: all enables 0 |
| MFN-06 | Simulation: TEST-026 | `loop_en` = 1: requests return to the filter |
| Corner cases of section 11 | Formal | Each statement holds |

The test IDs are in TOP section 15.2. No test has been run.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis when a library is chosen | IP owner | Open |

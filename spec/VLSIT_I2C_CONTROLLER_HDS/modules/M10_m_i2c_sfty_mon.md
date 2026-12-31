---
module: "m_i2c_sfty_mon"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M10. m_i2c_sfty_mon module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL file is `rtl/m_i2c_sfty_mon.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_sfty_mon` |
| Parent and instance names | m_i2c_top / u_sfty_mon |
| Purpose | Collects all alarms, drives the alarm outputs and the safe state, guards the injections, and holds the watchdogs, the pad monitor and the compare of the detectors. |
| TOP requirements implemented | REQ-SAFE-010, REQ-SAFE-011, REQ-SAFE-012, REQ-SAFE-013, REQ-SAFE-014 |
| Clock and reset domains | CLK-CORE with `i_rst_n_core`; results of the detectors come from CLK-SCL |

The module is separate from the logic that it watches, so that one fault does not remove a function and its check together.

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Latched alarms and two alarm outputs | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-013 |
| MF-02 | Lock and one-shot injections | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-014 |
| MF-03 | Three watchdogs | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-012 |
| MF-04 | Pad monitor | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-010 |
| MF-05 | Compare of the two detectors | `PARA_ASIL_TARGET` = 2 | REQ-SAFE-011 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Alarm | Event of a checker | Bit in `i2c_sfty_raw`, then both rails | 1 to the bit, 2 to the rails | REQ-SAFE-013 |
| MFN-02 | Pad monitor | Every cycle; end of each drive | `alm_pad` | 3 to the event | REQ-SAFE-010 |
| MFN-03 | Watchdog | Limit reached | `o_sfty_stop`, `alm_wdt`, first source | 1 | REQ-SAFE-012 |
| MFN-04 | Injection | Injection bit set | Armed injection, or `inj_ref` | 2 | REQ-SAFE-014 |
| MFN-05 | Detector compare | Core clock runs and a detector holds SCL | Handover of hold and byte; `alm_wake` on a difference | 4 | REQ-SAFE-011 |
| MFN-06 | Safe state | One of four alarm bits is 1 | `o_safe_state` = 1 | 1 | REQ-SAFE-012, REQ-SAFE-010 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Detector compare | function | Takes the hold and the byte of the detectors into CLK-CORE, gives them to the target engine and compares the two detectors. | Byte (8), hold flags (2), result flops (2) | port group DET | reg_wake_err (Alarm collector and outputs); port group HND |
| Lock and injection | function | Compares the key, accepts an injection only with the lock open and no frame, keeps it until it is used and counts refused requests as one flag. | Lock, armed bits (12), refused flag | port group LOCK | w_inj_pad (Pad monitor); port group INJO |
| Pad monitor | function | Compares both enables behind their last cell with the request, and checks that a driven line was read low at least once. | Seen-low flags (2), mismatch counters (4), event flop | w_inj_pad (Lock and injection); port group LINE | reg_pad_err (Alarm collector and outputs) |
| Alarm collector and outputs | function | Joins the twelve events with the stored bits, keeps the first cause of each kind, and drives the two rails from two separate flops, and the safe state. | Causes (9), rail flops (2), safe state flop; the alarm bits are in the register block | reg_wake_err (Detector compare); reg_pad_err (Pad monitor); reg_wdt_err (Watchdogs); port group EVI | port group ALO |
| Tick | function | Own prescaler for 1 us and 1 ms. | Prescaler (10), millisecond counter (10) | port group WCFG | w_tick_us, w_tick_ms (Watchdogs) |
| Watchdogs | function | Three counters for command, SCL hold and queue wait, with the limits of the registers. | Counters (18), source (3) | w_tick_us, w_tick_ms (Tick) | reg_wdt_err (Alarm collector and outputs); port group STOP |

The port groups are listed in section 5.2. 

### 4.2 Block diagram

![Block diagram of m_i2c_sfty_mon](figures/m_i2c_sfty_mon_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_sfty_mon_block_diagram.drawio",
  "table_suffix": "M_I2C_SFTY_MON",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_sfty_mon",
      "(m_i2c_sfty_mon)"
    ],
    "block_label": [
      "u_sfty_mon",
      "(m_i2c_sfty_mon)"
    ],
    "block_row": [
      "m_i2c_sfty_mon",
      "Collects all alarms, drives the alarm outputs and the safe state, guards the injections, and holds the watchdogs, the pad monitor and the compare of the detectors.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_sfty_mon frame",
    "Collects all alarms, drives the alarm outputs and the safe state, guards the injections, and holds the watchdogs, the pad monitor and the compare of the detectors.",
    "Section 1"
  ],
  "frame_interfaces": [
    "DET",
    "HND",
    "LOCK",
    "INJO",
    "LINE",
    "EVI",
    "ALO",
    "WCFG",
    "STOP"
  ],
  "blocks": [
    {
      "key": "wak",
      "label": [
        "Detector compare",
        "(function)"
      ],
      "width": 200,
      "row": 1,
      "col": 2,
      "row_name": "Detector compare (function)",
      "function": "Takes the hold and the byte of the detectors into CLK-CORE, gives them to the target engine and compares the two detectors.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "inj",
      "label": [
        "Lock and injection",
        "(function)"
      ],
      "width": 200,
      "row": 0,
      "col": 0,
      "row_name": "Lock and injection (function)",
      "function": "Compares the key, accepts an injection only with the lock open and no frame, keeps it until it is used and counts refused requests as one flag.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "pad",
      "label": [
        "Pad monitor",
        "(function)"
      ],
      "width": 160,
      "row": 1,
      "col": 0,
      "row_name": "Pad monitor (function)",
      "function": "Compares both enables behind their last cell with the request, and checks that a driven line was read low at least once.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "alm",
      "label": [
        "Alarm collector and outputs",
        "(function)"
      ],
      "width": 280,
      "row": 1,
      "col": 1,
      "row_name": "Alarm collector and outputs (function)",
      "function": "Joins the twelve events with the stored bits, keeps the first cause of each kind, and drives the two rails from two separate flops, and the safe state.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "tik",
      "label": [
        "Tick",
        "(function)"
      ],
      "width": 120,
      "row": 2,
      "col": 0,
      "row_name": "Tick (function)",
      "function": "Own prescaler for 1 us and 1 ms.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "wdt",
      "label": [
        "Watchdogs",
        "(function)"
      ],
      "width": 140,
      "row": 2,
      "col": 1,
      "row_name": "Watchdogs (function)",
      "function": "Three counters for command, SCL hold and queue wait, with the limits of the registers.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "WEV",
      "src": "wak",
      "src_side": "L",
      "dst": "alm",
      "dst_side": "R"
    },
    {
      "id": "PINJ",
      "src": "inj",
      "src_side": "B",
      "dst": "pad",
      "dst_side": "T"
    },
    {
      "id": "PEV",
      "src": "pad",
      "src_side": "R",
      "dst": "alm",
      "dst_side": "L"
    },
    {
      "id": "TCK",
      "src": "tik",
      "src_side": "R",
      "dst": "wdt",
      "dst_side": "L"
    },
    {
      "id": "WDE",
      "src": "wdt",
      "src_side": "T",
      "dst": "alm",
      "dst_side": "B"
    }
  ],
  "externals": [
    {
      "id": "DET",
      "block": "wak",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "DET",
        "Detector results"
      ]
    },
    {
      "id": "HND",
      "block": "wak",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "HND",
        "Handover"
      ]
    },
    {
      "id": "LOCK",
      "block": "inj",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "LOCK",
        "Key and requests"
      ]
    },
    {
      "id": "INJO",
      "block": "inj",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "INJO",
        "Injections"
      ]
    },
    {
      "id": "LINE",
      "block": "pad",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "LINE",
        "Lines"
      ]
    },
    {
      "id": "EVI",
      "block": "alm",
      "side": "T",
      "dir": "in",
      "pos": -60,
      "text": [
        "EVI",
        "Events of the checkers"
      ]
    },
    {
      "id": "ALO",
      "block": "alm",
      "side": "T",
      "dir": "out",
      "pos": 60,
      "text": [
        "ALO",
        "Alarm and status"
      ]
    },
    {
      "id": "WCFG",
      "block": "tik",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "WCFG",
        "Limits and activity"
      ]
    },
    {
      "id": "STOP",
      "block": "wdt",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "STOP",
        "Stop"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "WEV",
      "name": "Detector event",
      "category": "Internal",
      "active": "Detector compare starts",
      "signals": "Detector compare -> Alarm collector and outputs: reg_wake_err"
    },
    {
      "id": "PINJ",
      "name": "Pad injection",
      "category": "Internal",
      "active": "Lock and injection starts",
      "signals": "Lock and injection -> Pad monitor: w_inj_pad"
    },
    {
      "id": "PEV",
      "name": "Pad event",
      "category": "Internal",
      "active": "Pad monitor starts",
      "signals": "Pad monitor -> Alarm collector and outputs: reg_pad_err"
    },
    {
      "id": "TCK",
      "name": "Time steps",
      "category": "Internal",
      "active": "Tick starts",
      "signals": "Tick -> Watchdogs: w_tick_us, w_tick_ms"
    },
    {
      "id": "WDE",
      "name": "Watchdog event",
      "category": "Internal",
      "active": "Watchdogs starts",
      "signals": "Watchdogs -> Alarm collector and outputs: reg_wdt_err"
    },
    {
      "id": "DET",
      "name": "Detector results",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_wake_hold, i_wake_byte, i_wake_hold_c, i_wake_byte_c, i_wake_arm"
    },
    {
      "id": "HND",
      "name": "Handover",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_wake_hold, o_wake_byte"
    },
    {
      "id": "LOCK",
      "name": "Key and requests",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_reg_wr_en, i_reg_wr_addr, i_key, i_inj_req, i_inj_chk_sel, i_frame_busy, i_inj_done"
    },
    {
      "id": "INJO",
      "name": "Injections",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_inj, o_inj_clr, o_inj_open, o_inj_fsm"
    },
    {
      "id": "LINE",
      "name": "Lines",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_req_scl_low, i_req_sda_low, i_pad_scl_oe, i_pad_sda_oe, i_scl_flt, i_sda_flt, i_pad_mode"
    },
    {
      "id": "EVI",
      "name": "Events of the checkers",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_ev, i_que_id, i_dcls_grp, i_raw"
    },
    {
      "id": "ALO",
      "name": "Alarm and status",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_safety_alarm_p, o_safety_alarm_n, o_safe_state, o_raw_set, o_sts"
    },
    {
      "id": "WCFG",
      "name": "Limits and activity",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cfg_tick, i_cfg_wd_cmd, i_cfg_wd_hold, i_cfg_wd_que, i_cmd_active, i_scl_held, i_que_wait"
    },
    {
      "id": "STOP",
      "name": "Stop",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_sfty_stop, o_inj_done_wdt"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_sfty_mon. Source: `figures/m_i2c_sfty_mon_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_core` | input | 1 | clock | CLK-CORE | None | Core clock | Parent port |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Reset of the core domain | u_rst_core |
| `i_ev_que_crc` | input | 3 | pulse, 1 cycle each | CLK-CORE | 0 | Wrong queue word seen by the host, the command engine, the target engine | u_host, u_ctrl_cmd, u_tgt |
| `i_ev_que_id` | input | 3 x 3 | data, valid with its event | CLK-CORE | 0 | Queue of the event, 0 to 5; `i2c_sfty_sts.que_id` is one higher | u_host, u_ctrl_cmd; constant 4 for u_tgt |
| `i_ev_bus_edc` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Wrong APB code or write address | u_sfty_bus |
| `i_ev_shadow` | input | 1 | level | CLK-CORE | 0 | A register differs from its copy | u_sfty_bus |
| `i_ev_dcls_eng` | input | 1 | level | CLK-CORE | 0 | An engine differs from its copy | u_sfty_dcls |
| `i_ev_dcls_host` | input | 1 | level | CLK-CORE | 0 | Host or pad logic differs from its copy | u_sfty_dcls |
| `i_dcls_grp` | input | 3 | data, valid with an event | CLK-CORE | 0 | Group of the difference | u_sfty_dcls |
| `i_ev_apb_par` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | APB parity error | u_apb_event |
| `i_ev_reg_par` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Register parity error, without the software set of the interrupt | u_host `o_ev_par` |
| `i_ev_que_par` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Queue parity error, without the software set of the interrupt | u_host `o_ev_par` |
| `i_ev_fsm` | input | 4 | pulse, 1 cycle each | CLK-CORE | 0 | Illegal state of the command engine (0), bit engine (1), target engine (2), bus stage (3) | u_ctrl_cmd, u_ctrl_bit, u_tgt, u_sfty_bus |
| `i_raw` | input | 12 | level | CLK-CORE | 0 | Stored alarm bits | u_csr `o_i2c_sfty_raw_*` |
| `o_raw_set` | output | 12 | pulse or level | CLK-CORE | 0 | Sets the alarm bits | u_csr `i_hw_we_i2c_sfty_raw_*` |
| `o_sts` | output | 15 | level | CLK-CORE | rail_n 1, others 0 | Fields of `i2c_sfty_sts` | u_csr `i_i2c_sfty_sts_*` |
| `i_reg_wr_en` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Write event from the held access | u_sfty_bus `o_wr_take` |
| `i_reg_wr_addr` | input | 16 | data, valid with reg_wr_en | CLK-CORE | 0 | Address of the write event | u_sfty_bus `o_wr_addr` |
| `i_key` | input | 32 | data, valid after its write event | CLK-CORE | 0 | Key | u_csr `o_i2c_sfty_key_key` |
| `i_inj_req` | input | 19 | level | CLK-CORE | 0 | The 13 fields of `i2c_sfty_inj`, and above them the 6 of `i2c_inj` | u_csr |
| `i_inj_wdt_sel` | input | 2 | level | CLK-CORE | 0 | Watchdog that the injection uses | u_csr |
| `i_inj_chk_sel` | input | 5 | static | CLK-CORE | 0 | Compare that the injection uses | u_csr `o_i2c_sfty_inj_chk_sel` |
| `i_frame_busy` | input | 1 | level | CLK-CORE | 0 | A frame runs or an engine is active | u_pad, u_glue |
| `i_inj_done` | input | 19 | pulse, 1 cycle each | CLK-CORE | 0 | The injection was used | Checkers |
| `o_inj` | output | 19 | level | CLK-CORE | 0 | Accepted injections in the order of `i_inj_req` | Checkers |
| `o_key_clr` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Clears the key after its compare | u_csr |
| `o_inj_clr` | output | 19 | pulse, 1 cycle each | CLK-CORE | 0 | Clears the register bit | u_csr `i_hw_we_i2c_sfty_inj_*` |
| `o_inj_open` | output | 1 | level | CLK-CORE | 0 | Allows the injections of `i2c_inj` | u_host, u_ctrl_cmd, u_tgt, u_pad |
| `o_inj_fsm` | output | 6 | level | CLK-CORE | 0 | State injection of the command engine (0), bit engine (1), target engine (2), handover (3), address resolution (4), bus stage (5) | u_ctrl_cmd, u_ctrl_bit, u_tgt, u_sfty_bus |
| `i_req_scl_n` | input | 2 | level | CLK-CORE | 11 | Requests of target and controller for SCL; 0 pulls low | u_tgt, u_ctrl_bit |
| `i_req_sda_n` | input | 2 | level | CLK-CORE | 11 | Requests of target and controller for SDA; 0 pulls low | u_tgt, u_ctrl_bit |
| `i_pad_scl_oe` | input | 1 | level | CLK-CORE | 0 | Enables behind the last library cell | Parent output cells |
| `i_pad_sda_oe` | input | 1 | level | CLK-CORE | 0 | Enables behind the last library cell | Parent output cells |
| `i_scl_flt` | input | 1 | level | CLK-CORE | 1 | Filtered lines | u_pad |
| `i_sda_flt` | input | 1 | level | CLK-CORE | 1 | Filtered lines | u_pad |
| `i_ctrl_on` | input | 1 | level | CLK-CORE | 0 | Controller role on | u_host |
| `i_tgt_on` | input | 1 | level | CLK-CORE | 0 | Target role on | u_host |
| `i_cfg_loop_en` | input | 1 | static | CLK-CORE | 0 | Loopback | u_csr |
| `i_cfg_speed` | input | 2 | static | CLK-CORE | 0 | Bus mode; Ultra Fast-mode turns the line check off | u_csr |
| `i_cfg_fs_flt` | input | 6 | static | CLK-CORE | Workbook | Filter length, for the wait of the line check | u_csr |
| `i_cfg_tick` | input | 10 | static | CLK-CORE | Workbook | Core cycles for 1 us; limits in ms | u_csr |
| `i_cfg_wd_cmd` | input | 6 | static | CLK-CORE | Workbook | Core cycles for 1 us; limits in ms | u_csr |
| `i_cfg_wd_hold` | input | 6 | static | CLK-CORE | Workbook | Core cycles for 1 us; limits in ms | u_csr |
| `i_cfg_wd_que` | input | 6 | static | CLK-CORE | Workbook | Core cycles for 1 us; limits in ms | u_csr |
| `i_cmd_active` | input | 1 | level | CLK-CORE | 0 | What each watchdog counts | u_ctrl_cmd, u_ctrl_bit, u_tgt |
| `i_scl_held` | input | 2 | level | CLK-CORE | 0 | What each watchdog counts | u_ctrl_cmd, u_ctrl_bit, u_tgt |
| `i_que_wait` | input | 2 | level | CLK-CORE | 0 | What each watchdog counts | u_ctrl_cmd, u_ctrl_bit, u_tgt |
| `o_sfty_stop` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Ends the running operation | u_ctrl_cmd, u_ctrl_bit, u_tgt |
| `i_wake_hold` | input | 1 | level | CLK-CORE | 0 | Holds of the two detectors behind their synchronizers | u_sync_hold, u_sync_hold_c |
| `i_wake_hold_c` | input | 1 | level | CLK-CORE | 0 | Holds of the two detectors behind their synchronizers | u_sync_hold, u_sync_hold_c |
| `i_wake_byte` | input | 8 | data, stable while its hold = 1 | CLK-SCL | Not reset | Bytes of the two detectors | u_tgt_wake, u_tgt_wake_c |
| `i_wake_byte_c` | input | 8 | data, stable while its hold = 1 | CLK-SCL | Not reset | Bytes of the two detectors | u_tgt_wake, u_tgt_wake_c |
| `i_wake_arm` | input | 1 | level | CLK-CORE | 0 | The detectors are armed | u_tgt |
| `o_wake_hold` | output | 1 | level | CLK-CORE | 0 | A detector holds SCL | u_tgt `i_wake_hold` |
| `o_wake_byte` | output | 8 | data, valid with wake_hold | CLK-CORE | 0 | Address byte | u_tgt `i_wake_byte` |
| `o_safety_alarm_p` | output | 1 | level | CLK-CORE | 0 | Alarm, active high | Parent port |
| `o_safety_alarm_n` | output | 1 | level | CLK-CORE | 1 | Alarm, active low | Parent port |
| `o_safe_state` | output | 1 | level | CLK-CORE | 0 | Releases both lines | u_pad |

The table agrees with the RTL.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| DET, Detector results | `i_wake_hold`, `i_wake_byte`, `i_wake_hold_c`, `i_wake_byte_c`, `i_wake_arm` | Peer | The byte is taken 1 cycle after the synchronized hold (CDC-007, CDC-011) |
| HND, Handover | `o_wake_hold`, `o_wake_byte` | This module | Level; the byte is valid with the hold |
| LOCK, Key and requests | `i_reg_wr_en`, `i_reg_wr_addr`, `i_key`, `o_key_clr`, `i_inj_req`, `i_inj_wdt_sel`, `i_inj_chk_sel`, `i_frame_busy`, `i_inj_done` | Peer | A key write opens or closes the lock in the next cycle |
| INJO, Injections | `o_inj`, `o_inj_clr`, `o_inj_open`, `o_inj_fsm` | This module | Level until `i_inj_done` |
| LINE, Lines | `i_req_scl_n`, `i_req_sda_n`, `i_pad_scl_oe`, `i_pad_sda_oe`, `i_scl_flt`, `i_sda_flt`, `i_ctrl_on`, `i_tgt_on`, `i_cfg_loop_en`, `i_cfg_speed`, `i_cfg_fs_flt` | Peer | Levels, compared in every cycle |
| EVI, Events of the checkers | `i_ev_que_crc`, `i_ev_que_id`, `i_ev_bus_edc`, `i_ev_shadow`, `i_ev_dcls_eng`, `i_ev_dcls_host`, `i_dcls_grp`, `i_ev_apb_par`, `i_ev_reg_par`, `i_ev_que_par`, `i_ev_fsm`, `i_raw` | Peer | An event sets its bit; several events in one cycle are all stored |
| ALO, Alarm and status | `o_safety_alarm_p`, `o_safety_alarm_n`, `o_safe_state`, `o_raw_set`, `o_sts` | This module | Alarm outputs as TOP section 6.4; a set of an alarm bit wins over a software clear |
| WCFG, Limits and activity | `i_cfg_tick`, `i_cfg_wd_cmd`, `i_cfg_wd_hold`, `i_cfg_wd_que`, `i_cmd_active`, `i_scl_held`, `i_que_wait` | Peer | Quasi-static limits; activity as levels |
| STOP, Stop | `o_sfty_stop` | This module | One-cycle pulse |

- **Pad monitor, enable:** the enable behind the last cell must equal the request. A difference must last 2 cycles, so that the flop of the pad stage does not make an event.
- **Pad monitor, line:** when the IP pulls a line low, the filtered line must have been 0 at least once before the drive ends. The check waits for the synchronizer and the filter after the drive has ended. It is off in loopback and in Ultra Fast-mode.
- **Detector armed or holding:** the SCL enable then depends on CLK-SCL, so both checks of SCL are off (TOP CDC-013).
- **Injections that a build cannot use** (`inj_csr_shadow`, `inj_dcls_host` and `inj_wake` in an ASIL B build) are accepted and dropped at once. No alarm follows. The same holds for a value of `i_inj_chk_sel` without a compare.
- **Injection of a line check:** the monitor sees a drive that does not exist until it counts as long. The check then misses the low level and reports it about two filter times later. Ultra Fast-mode turns this check off and drops the injection.
- **Watchdogs:** the command limit counts from the start of a command to its response. The hold limit counts one hold of SCL by this IP. The queue limit counts one wait for a queue. A limit N ends between N and N + 1 ms. A limit of 0 or above 39 works as 39, so the longest time is 40 ms.
- **Detector compare:** the target engine gets the byte of the detector that holds SCL, and of the first one when both hold it. Both results are compared 4 cycles after the first hold was seen, so that both synchronizers have settled.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_ASIL_TARGET` | 0 | 0, 1, 2 as in TOP section 8 | 1 builds all blocks except the compare of the detectors; with 2 also this compare |
| `PARA_EN_CTRL` | 1 | 0, 1 | State injections of the command and bit engine |
| `PARA_EN_TGT` | 1 | 0, 1 | State injections of the target |
| `PARA_EN_UFM` | 1 | 0, 1 | The line check is turned off while Ultra Fast-mode runs |
| `PARA_EN_WAKE` | 1 | 0, 1 | Handover of the detector results |
| `PARA_ARP_HW` | 0 | 0, 1 | State injection of the address resolution |
| `PARA_APB_PAR_EN` | 0 | 0, 1 | With 0 an APB parity injection is dropped |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

None: the lock is one flop, and each watchdog is one counter with a compare.

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-02 | error: a line that is driven low is never read low | i_clk_core, i_req_sda_low, i_pad_sda_oe, i_sda_flt, seen low, pad event, alm_pad | [MWF-01](figures/m_i2c_sfty_mon_wf_pad.svg) |
| WF-037 | MFN-03 | TOP section 10.3: the command watchdog | command engine, time, w_sfty_stop, alarm | [WF-037](../figures/i2c_wf_sfty_wdt.svg) |
| WF-038 | MFN-04 | TOP section 10.3: unlock and one injection | access, key_open, inj_armed, alarm | [WF-038](../figures/i2c_wf_sfty_inj.svg) |
| WF-039 | MFN-01 | TOP section 10.3: both rails are set and cleared | event, bit, rails | [WF-039](../figures/i2c_wf_sfty_rails.svg) |
| WF-040 | MFN-01 | TOP section 10.3: corner: two alarms in one cycle | events, bits, causes, rails | [WF-040](../figures/i2c_wf_sfty_two.svg) |
| WF-041 | MFN-01 | TOP section 10.3: corner: clear in the cycle of a new alarm | event, clear, bit, rails | [WF-041](../figures/i2c_wf_sfty_setclr.svg) |
| WF-042 | MFN-04 | TOP section 10.3: corner: injection while a frame runs | frame, inj_ref, alarm | [WF-042](../figures/i2c_wf_sfty_injbusy.svg) |
| WF-043 | MFN-05 | TOP section 10.3: corner: only one detector finds the address | holds, compare, alarm | [WF-043](../figures/i2c_wf_sfty_wake.svg) |

![MWF-01: a line that is driven low is never read low](figures/m_i2c_sfty_mon_wf_pad.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p........."
   }
  ],
  [
   "Request",
   {
    "name": "i_req_sda_low",
    "wave": "01....0..."
   }
  ],
  [
   "Cell",
   {
    "name": "i_pad_sda_oe",
    "wave": "01....0..."
   }
  ],
  [
   "Line",
   {
    "name": "i_sda_flt",
    "wave": "1........."
   }
  ],
  [
   "Monitor",
   {
    "name": "seen low",
    "wave": "0........."
   },
   {
    "name": "pad event",
    "wave": "0......10."
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_pad",
    "wave": "0.......1."
   }
  ]
 ],
 "head": {
  "text": "MWF-01: a line that is driven low is never read low"
 },
 "foot": {
  "text": "SDA is driven low for a whole bit, but the filtered line stays 1. The event comes when the drive ends."
 },
 "config": {
  "hscale": 2
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_sfty_raw` | w1c | Alarm bits; stored in the register block |
| `i2c_sfty_sts` | ro | Status and first causes |
| `i2c_sfty_key` | wo | Lock |
| `i2c_sfty_inj`, `i2c_inj` | rwi | Requests |
| `i2c_sfty_wdt` | rw | Limits |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Key compare to lock: 8 levels; watchdog counter to stop: 9 levels, counted from the structure | Within target |

Area estimate from the RTL scan of the safety analysis: about 180 flops and 3000 gates.

## 11. Reset, errors and corner cases

- Reset sets the rails to 0 and 1, closes the lock and stops the watchdogs.
- Several alarms in one cycle are all stored. The causes `que_id`, `dcls_grp` and `wdt_src` are independent of each other.
- A clear by software in the cycle of a new event leaves the bit 1.
- The safe state ends when all of `alm_dcls_eng`, `alm_dcls_host`, `alm_pad` and `alm_wdt` are 0.
- The two rail flops have separate input logic. A stuck rail makes equal levels, which the SoC takes as an alarm.
- A closed key write (any other value) drops injections that are armed and not used.
- An injection request that is refused sets `inj_ref` and clears its register bit in the next cycle.
- A watchdog that fires in the last cycle of a command wins: the response has error 0xC.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation, formal: TEST-035, SVA-014, SVA-016 | Each alarm alone and in pairs |
| MFN-02 | Fault injection: TEST-032 | Stuck cells and a stuck line |
| MFN-03 | Simulation: TEST-034, TEST-044 | Limits of 1 ms, 39, 40, 63 and 0; each part of a millisecond |
| MFN-04 | Simulation, formal: TEST-036, SVA-017 | With and without the key |
| MFN-05 | Fault injection: TEST-033 | Fault in each detector |
| MFN-06 | Formal: SVA-013 | No enable in the safe state |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis | IP owner | Open |

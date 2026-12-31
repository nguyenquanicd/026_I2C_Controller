---
module: "m_i2c_tgt"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M04. m_i2c_tgt module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL is `rtl/m_i2c_tgt.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_tgt` |
| Parent and instance names | m_i2c_top / u_tgt |
| Purpose | Answers own addresses, receives and sends bytes for another controller, and runs the SMBus device functions. |
| TOP requirements implemented | REQ-FUNC-006, REQ-FUNC-008 to REQ-FUNC-014, REQ-ERR-001, REQ-CLK-003 |
| Clock and reset domains | CLK-CORE, `i_rst_n_core` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | 1 to 4 own addresses with mask, 7-bit or 10-bit | `PARA_TGT_ADDR_NUM` | REQ-FUNC-008 |
| MF-02 | General call, host, default and alert response address | Enables in `i2c_t_ctrl` and `i2c_t_alert` | REQ-FUNC-012 |
| MF-03 | Acknowledge by software for each byte | `ack_addr`, `ack_byte`, `arp_ack` | REQ-FUNC-009 |
| MF-04 | Checksum of received and sent messages | `t_pec` = 1 | REQ-FUNC-011 |
| MF-05 | Address resolution by hardware | `PARA_ARP_HW` = 1 | REQ-FUNC-014 |
| MF-06 | Handover from and to the detector | `PARA_EN_WAKE` = 1 | REQ-FUNC-010 |
| MF-07 | Queue CRC and stop by the watchdog | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-005, REQ-SAFE-012 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Address match | Eighth bit of an address | Acknowledge and START entry, or silence | 3 | REQ-FUNC-008 |
| MFN-02 | Receive | Byte after a write address | Entry in the queue, acknowledge | 3 | REQ-FUNC-008 |
| MFN-03 | Transmit | Read address or acknowledge | Byte on SDA; SCL held low while no byte is there | 2 | REQ-FUNC-008 |
| MFN-04 | Decision by software | Byte received with the option on | SCL held low until `go` | Set by software | REQ-FUNC-009 |
| MFN-05 | Collision | SDA is 0 while 1 is sent | SDA released, `t_arb` | 1 | REQ-FUNC-012, REQ-FUNC-013 |
| MFN-06 | Address resolution by hardware | Address 0x61 | Flags and address updated | No added wait | REQ-FUNC-014 |
| MFN-07 | Alert answer | Address 0x0C while `req` = 1 | Own address sent; line released after a win | One byte | REQ-FUNC-012 |
| MFN-08 | Handover | `arm` = 1, or the detector holds SCL | Search moves between the two engines | 8 to arm, 6 to take over | REQ-FUNC-010 |
| MFN-09 | Check a queue entry | Target transmit entry at the queue head | `o_ev_que_crc` for a wrong entry, which ends the read as the last byte | 1 | REQ-SAFE-005 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Address compare | function | Compares the address byte with all entries and special addresses and registers the match vector (DP-003). | Match vector (9), source (3) | `w_cmp_en` (Target engine); `w_wake_load`, `w_wake_data` (Wake-up handover); port group CFG; port group ACT | `w_match`, `w_ten_more` (Target engine) |
| Target engine | function | State machine for address, data and acknowledge (section 7). | State (4), bit count (4) | `w_match`, `w_ten_more` (Address compare); `w_sda_lost`, `w_byte_end` (Byte data path); `w_arp_ack`, `w_arp_byte` (Address resolution); port group BUSE | `w_cmp_en` (Address compare); `w_shift`, `w_load_byte`, `w_sda_sel` (Byte data path); `w_arp_hit`, `w_byte_end` (Address resolution) |
| Byte data path | function | Shift register for both directions, compare of sent bits, queue access, line requests, and the byte for the alert answer. | Shift register (8), line flops (3), alert flag | `w_shift`, `w_load_byte`, `w_sda_sel` (Target engine); `reg_crc` (Checksum and timer); port group TQ | `w_sda_lost`, `w_byte_end` (Target engine); `w_crc_bit`, `w_scl_hold` (Checksum and timer); port group LINE; port group TQ |
| Wake-up handover | function | State machine that arms the detector and takes the frame over (section 7). The hold of the detector comes from its synchronizer in the top. | State (3), quiet counter (3) | port group WAKE | `w_wake_load`, `w_wake_data` (Address compare); port group WAKE; port group IDLE |
| Address resolution | function | State machine that runs the ARP commands (section 7). It is absent with `PARA_ARP_HW` = 0. | State (3), byte index (5), new address (7) | `w_arp_hit`, `w_byte_end` (Target engine); `w_crc_ok` (Checksum and timer) | `w_arp_ack`, `w_arp_byte` (Target engine); port group ARPL |
| Checksum and timer | function | CRC-8 over the message, byte count, extend sum and events. | CRC (8), byte count (9), sum (16), event flops (14) | `w_crc_bit`, `w_scl_hold` (Byte data path); port group TICK | `reg_crc` (Byte data path); `w_crc_ok` (Address resolution); port group EVT |

The port groups are listed in section 5.2.

### 4.2 Block diagram

![Block diagram of m_i2c_tgt](figures/m_i2c_tgt_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_tgt_block_diagram.drawio",
  "table_suffix": "M_I2C_TGT",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_tgt",
      "(m_i2c_tgt)"
    ],
    "block_label": [
      "u_tgt",
      "(m_i2c_tgt)"
    ],
    "block_row": [
      "m_i2c_tgt",
      "Answers own addresses, receives and sends bytes for another controller, and runs the SMBus device functions.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_tgt frame",
    "Answers own addresses, receives and sends bytes for another controller, and runs the SMBus device functions.",
    "Section 1"
  ],
  "frame_interfaces": [
    "CFG",
    "ACT",
    "BUSE",
    "LINE",
    "TQ",
    "EVT",
    "TICK",
    "WAKE",
    "IDLE",
    "ARPL",
    "SFTY"
  ],
  "blocks": [
    {
      "key": "adr",
      "label": [
        "Address compare",
        "(function)"
      ],
      "width": 220,
      "row": 0,
      "col": 0,
      "row_name": "Address compare (function)",
      "function": "Compares the address byte with all entries and special addresses and registers the match vector (DP-003).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "tgt",
      "label": [
        "Target engine",
        "(function)"
      ],
      "width": 180,
      "row": 0,
      "col": 1,
      "row_name": "Target engine (function)",
      "function": "State machine for address, data and acknowledge (section 7).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "dat",
      "label": [
        "Byte data path",
        "(function)"
      ],
      "width": 200,
      "row": 0,
      "col": 2,
      "row_name": "Byte data path (function)",
      "function": "Shift register for both directions, compare of sent bits, queue access, line requests, and the byte for the alert answer.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "hnd",
      "label": [
        "Wake-up handover",
        "(function)"
      ],
      "width": 240,
      "row": 1,
      "col": 0,
      "row_name": "Wake-up handover (function)",
      "function": "State machine that arms the detector and takes the frame over (section 7). The hold of the detector comes from its synchronizer in the top.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "arp",
      "label": [
        "Address resolution",
        "(function)"
      ],
      "width": 240,
      "row": 1,
      "col": 1,
      "row_name": "Address resolution (function)",
      "function": "State machine that runs the ARP commands (section 7). It is absent with `PARA_ARP_HW` = 0.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "chk",
      "label": [
        "Checksum and timer",
        "(function)"
      ],
      "width": 240,
      "row": 1,
      "col": 2,
      "row_name": "Checksum and timer (function)",
      "function": "CRC-8 over the message, byte count, extend sum and events.",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "ADR",
      "src": "adr",
      "src_side": "R",
      "dst": "tgt",
      "dst_side": "L"
    },
    {
      "id": "DAT",
      "src": "tgt",
      "src_side": "R",
      "dst": "dat",
      "dst_side": "L"
    },
    {
      "id": "ARP",
      "src": "tgt",
      "src_side": "B",
      "dst": "arp",
      "dst_side": "T"
    },
    {
      "id": "CRC",
      "src": "dat",
      "src_side": "B",
      "dst": "chk",
      "dst_side": "T"
    },
    {
      "id": "HND",
      "src": "hnd",
      "src_side": "T",
      "dst": "adr",
      "dst_side": "B"
    },
    {
      "id": "ACRC",
      "src": "chk",
      "src_side": "L",
      "dst": "arp",
      "dst_side": "R"
    }
  ],
  "externals": [
    {
      "id": "CFG",
      "block": "adr",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CFG",
        "Settings"
      ]
    },
    {
      "id": "ACT",
      "block": "adr",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "ACT",
        "Actions"
      ]
    },
    {
      "id": "BUSE",
      "block": "tgt",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "BUSE",
        "Bus events"
      ]
    },
    {
      "id": "LINE",
      "block": "dat",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "LINE",
        "Line requests"
      ]
    },
    {
      "id": "TQ",
      "block": "dat",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "TQ",
        "Target queues"
      ]
    },
    {
      "id": "EVT",
      "block": "chk",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "EVT",
        "Events, status"
      ]
    },
    {
      "id": "TICK",
      "block": "chk",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "TICK",
        "Microsecond tick"
      ]
    },
    {
      "id": "WAKE",
      "block": "hnd",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "WAKE",
        "Detector"
      ]
    },
    {
      "id": "IDLE",
      "block": "hnd",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "IDLE",
        "Clock idle"
      ]
    },
    {
      "id": "ARPL",
      "block": "arp",
      "side": "B",
      "dir": "out",
      "pos": -60,
      "text": [
        "ARPL",
        "Register load"
      ]
    },
    {
      "id": "SFTY",
      "block": "arp",
      "side": "B",
      "dir": "in",
      "pos": 60,
      "text": [
        "SFTY",
        "Safety signals"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "ADR",
      "name": "Address result",
      "category": "Internal",
      "active": "Address compare starts",
      "signals": "Address compare -> Target engine: w_match, w_ten_more; Target engine -> Address compare: w_cmp_en"
    },
    {
      "id": "DAT",
      "name": "Byte control",
      "category": "Internal",
      "active": "Target engine starts",
      "signals": "Target engine -> Byte data path: w_shift, w_load_byte, w_sda_sel; Byte data path -> Target engine: w_sda_lost, w_byte_end"
    },
    {
      "id": "ARP",
      "name": "Command bytes",
      "category": "Internal",
      "active": "Target engine starts",
      "signals": "Target engine -> Address resolution: w_arp_hit, w_byte_end; Address resolution -> Target engine: w_arp_ack, w_arp_byte"
    },
    {
      "id": "CRC",
      "name": "Message bits",
      "category": "Internal",
      "active": "Byte data path starts",
      "signals": "Byte data path -> Checksum and timer: w_crc_bit, w_scl_hold; Checksum and timer -> Byte data path: reg_crc"
    },
    {
      "id": "HND",
      "name": "Frame from the detector",
      "category": "Internal",
      "active": "Wake-up handover starts",
      "signals": "Wake-up handover -> Address compare: w_wake_load, w_wake_data"
    },
    {
      "id": "ACRC",
      "name": "Checksum result",
      "category": "Internal",
      "active": "Checksum and timer starts",
      "signals": "Checksum and timer -> Address resolution: w_crc_ok"
    },
    {
      "id": "CFG",
      "name": "Settings",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cfg_tgt"
    },
    {
      "id": "ACT",
      "name": "Actions",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_act_go, i_act_ack_val, i_act_arm, i_act_alert, i_inj_pec"
    },
    {
      "id": "BUSE",
      "name": "Bus events",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_scl_flt, i_sda_flt, i_ev_start, i_ev_stop, i_ev_rise, i_ev_fall, i_bus_busy, i_low_to"
    },
    {
      "id": "LINE",
      "name": "Line requests",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_tgt_scl, o_tgt_sda, o_tgt_hs, o_alert_req"
    },
    {
      "id": "TQ",
      "name": "Target queues",
      "category": "Port",
      "active": "This module",
      "signals": "in: i_t_tx_valid, i_t_tx_data, i_t_rx_ready; out: o_t_tx_ready, o_t_rx_valid, o_t_rx_data"
    },
    {
      "id": "EVT",
      "name": "Events, status",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_tgt_event"
    },
    {
      "id": "TICK",
      "name": "Microsecond tick",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_tick"
    },
    {
      "id": "WAKE",
      "name": "Detector",
      "category": "Port",
      "active": "This module",
      "signals": "in: i_wake_hold, i_wake_byte; out: o_wake_arm"
    },
    {
      "id": "IDLE",
      "name": "Clock idle",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_clk_core_idle"
    },
    {
      "id": "ARPL",
      "name": "Register load",
      "category": "Port",
      "active": "This module",
      "signals": "out: o_arp_load"
    },
    {
      "id": "SFTY",
      "name": "Safety signals",
      "category": "Port",
      "active": "Both",
      "signals": "in: i_t_tx_code, i_que_clr, i_sfty_stop; out: o_t_rx_code, o_ev_que_crc, o_scl_held, o_que_wait"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_tgt. Source: `figures/m_i2c_tgt_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_core` | input | 1 | clock | CLK-CORE | Running | Core clock | Parent `i_clk_core` |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Core reset, active low | u_rst_core |
| `i_t_tx_valid` | input | 1 | level | CLK-CORE | 0 | A target transmit byte is available | u_host `o_t_tx_valid` |
| `i_t_tx_data` | input | 9 | data, valid with t_tx_valid | CLK-CORE | 0 | Byte and last flag | u_host `o_t_tx_data` |
| `i_t_tx_perr` | input | 1 | level | CLK-CORE | 0 | Parity error of the target transmit entry | u_host `o_t_tx_perr` |
| `o_t_tx_ready` | output | 1 | level | CLK-CORE | 0 | Takes the byte | u_host `i_t_tx_ready` |
| `o_t_tx_flush` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Target transmit queue: last mark and byte | u_host `i_t_tx_flush` |
| `o_t_rx_valid` | output | 1 | level | CLK-CORE | 0 | An entry is offered | u_host `i_t_rx_valid` |
| `o_t_rx_data` | output | 15 | data, valid with t_rx_valid | CLK-CORE | 0 | Source, kind and byte | u_host `i_t_rx_data` |
| `i_t_rx_ready` | input | 1 | level | CLK-CORE | 1 | The target receive queue has space | u_host `o_t_rx_ready` |
| `i_act_go` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_t_ack_go` |
| `i_act_ack_val` | input | 1 | level, until its done pulse | CLK-CORE | 1 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_t_ack_ack_val` |
| `i_act_arm` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_t_wake_arm` |
| `i_act_alert` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_t_alert_req` |
| `i_inj_ext` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Injection: the next clock extension counts as too long | u_sfty_mon `o_inj` |
| `i_inj_fsm` | input | 3 | level, until the error is reported | CLK-CORE | 0 | Injection: a state check sees an unused code; engine (0), handover (1), address resolution (2) | u_sfty_mon `o_inj_fsm` |
| `i_inj_pec` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_inj_inj_pec`, u_ctrl_cmd `i_inj_pec` |
| `o_done_go` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `i_hw_we_i2c_t_ack_go` |
| `o_done_arm` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `i_hw_we_i2c_t_wake_arm` |
| `o_done_alert` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `i_hw_we_i2c_t_alert_req` |
| `o_done_inj_pec` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_glue `i_tgt_inj_pec` |
| `o_tgt_event` | output | 16 | pulse, 1 cycle each; status is a level | CLK-CORE | 0 | Events of the target interrupt set and the status fields | u_host `i_tgt_event` |
| `o_fsm_err` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | A state register held an illegal value | u_glue `i_tgt_fsm_err` |
| `o_sts_state` | output | 4 | level | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_csr `i_i2c_t_sts_tgt_state` |
| `o_sts_crc_ok` | output | 1 | level | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_csr `i_i2c_t_sts_t_crc_ok` |
| `o_sts_busy` | output | 1 | level | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_csr `i_i2c_t_sts_t_busy` |
| `o_sts_ack_hold` | output | 1 | level | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_csr `i_i2c_t_sts_t_ack_hold` |
| `o_sts_tx_hold` | output | 1 | level | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_csr `i_i2c_t_sts_t_tx_hold` |
| `o_sts_cnt` | output | 9 | data | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_csr `i_i2c_t_sts_t_cnt` |
| `o_sts_wake` | output | 2 | level | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_csr `i_i2c_t_wake_wake_sts` |
| `o_tgt_active` | output | 1 | level | CLK-CORE | 0 | Status fields of i2c_t_sts and i2c_t_wake | u_host `i_tgt_active` |
| `o_arp_load` | output | 1 | pulse with data | CLK-CORE | 0 | New values of `i2c_t_addr` entry 0 and `i2c_arp` | u_host `i_arp_load` |
| `o_arp_en` | output | 1 | level | CLK-CORE | 0 | Load of address entry 0 and of the address resolution flags | `w_arp_en` in the top |
| `o_arp_addr` | output | 7 | data | CLK-CORE | 0 | Load of address entry 0 and of the address resolution flags | `w_arp_addr` in the top |
| `o_arp_av` | output | 1 | level | CLK-CORE | 0 | Load of address entry 0 and of the address resolution flags | u_csr `i_hw_wdata_i2c_arp_av` |
| `o_arp_ar` | output | 1 | level | CLK-CORE | 0 | Load of address entry 0 and of the address resolution flags | u_csr `i_hw_wdata_i2c_arp_ar` |
| `i_arp_load_ack` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Load of address entry 0 and of the address resolution flags | u_csr `i_hw_we_i2c_arp_av`, u_csr `i_hw_we_i2c_arp_ar`, u_host `o_arp_we` |
| `o_tgt_scl` | output | 1 | level | CLK-CORE | 1 | 0 = hold SCL low | u_pad `i_tgt_scl` |
| `o_tgt_sda` | output | 1 | level | CLK-CORE | 1 | 0 = pull SDA low | u_pad `i_tgt_sda` |
| `o_tgt_hs` | output | 1 | level | CLK-CORE | 0 | The received frame is in High-speed mode | u_pad `i_tgt_hs` |
| `o_alert_req` | output | 1 | level | CLK-CORE | 0 | 1 = pull the alert line low | u_pad `i_alert_req` |
| `i_scl_flt` | input | 1 | level | CLK-CORE | 1 | Filtered SCL | u_pad `o_scl_flt` |
| `i_sda_flt` | input | 1 | level | CLK-CORE | 1 | Filtered SDA | u_pad `o_sda_flt` |
| `i_ev_start` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | START or repeated START seen | u_pad `o_ev_start` |
| `i_ev_stop` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | STOP seen | u_pad `o_ev_stop` |
| `i_ev_rise` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Rising edge of the filtered SCL | u_pad `o_ev_rise` |
| `i_ev_fall` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Falling edge of the filtered SCL | u_pad `o_ev_fall` |
| `i_bus_busy` | input | 1 | level | CLK-CORE | 1 | 1 from START until the bus is free | u_pad `o_bus_busy` |
| `i_low_to` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | SCL was low for longer than the limit | u_pad `o_low_to` |
| `i_tick` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | One microsecond has passed | u_pad `o_tick` |
| `o_wake_arm` | output | 1 | level | CLK-CORE | 0 | 1 = the detector searches | u_tgt_wake `i_wake_arm` |
| `i_wake_hold` | input | 1 | level | CLK-CORE | 0 | An own address was found | u_sync_hold; in a safety build u_sfty_mon `o_wake_hold` |
| `i_wake_byte` | input | 8 | data, stable while wake_hold = 1 | CLK-SCL; in a safety build CLK-CORE | Not reset | Received address byte | u_tgt_wake `o_wake_byte`; in a safety build u_sfty_mon `o_wake_byte` |
| `i_ctrl_active` | input | 1 | level | CLK-CORE | 0 | Wake-up detector | u_host `i_ctrl_active`, u_ctrl_cmd `o_ctrl_active` |
| `o_clk_core_idle` | output | 1 | level | CLK-CORE | 0 | 1 = the core clock may stop | Parent port |
| `i_cfg_run` | input | 1 | level | CLK-CORE | 0 | Settings | u_host `o_tgt_run` |
| `i_cfg_ack_addr` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_ack_addr` |
| `i_cfg_ack_byte` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_ack_byte` |
| `i_cfg_arp_ack` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_arp_ack` |
| `i_cfg_rx_full_nack` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_rx_full_nack` |
| `i_cfg_tx_empty_ff` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_tx_empty_ff` |
| `i_cfg_hs_tgt` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_hs_tgt` |
| `i_cfg_gc_en` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_gc_en`, u_tgt_wake `i_cfg_gc_en` |
| `i_cfg_host_en` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_host_en`, u_tgt_wake `i_cfg_host_en` |
| `i_cfg_arp_en` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_arp_en`, u_tgt_wake `i_cfg_arp_en` |
| `i_cfg_t_pec` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_ctrl_t_pec` |
| `i_cfg_pec_pos` | input | 9 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_pec_pec_pos` |
| `i_cfg_alert_addr` | input | 7 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_alert_alert_addr` |
| `i_cfg_dat_su` | input | 12 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_tm_sda_dat_su`, u_ctrl_bit `i_cfg_dat_su` |
| `i_cfg_dat_hd` | input | 12 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_tm_sda_dat_hd`, u_ctrl_bit `i_cfg_dat_hd` |
| `i_cfg_hs_dat_su` | input | 6 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_tm_hs_sda_hs_dat_su`, u_ctrl_bit `i_cfg_hs_dat_su` |
| `i_cfg_hs_dat_hd` | input | 6 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_tm_hs_sda_hs_dat_hd`, u_ctrl_bit `i_cfg_hs_dat_hd` |
| `i_cfg_ext_tgt` | input | 16 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_to_ext_ext_tgt` |
| `i_cfg_a_en` | input | PARA_TGT_ADDR_NUM | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_addr_a_en`, u_tgt_wake `i_cfg_a_en` |
| `i_cfg_a_ten` | input | PARA_TGT_ADDR_NUM | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_addr_a_ten`, u_tgt_wake `i_cfg_a_ten` |
| `i_cfg_a_mask` | input | PARA_TGT_ADDR_NUM x 10 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_addr_a_mask`, u_tgt_wake `i_cfg_a_mask` |
| `i_cfg_a_addr` | input | PARA_TGT_ADDR_NUM x 10 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_t_addr_a_addr`, u_tgt_wake `i_cfg_a_addr` |
| `i_cfg_dta_en` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_arp_dta_en` |
| `i_cfg_dta_addr` | input | 7 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_arp_dta_addr` |
| `i_cfg_addr_type` | input | 2 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_arp_addr_type` |
| `i_cfg_av` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_arp_av` |
| `i_cfg_ar` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_arp_ar` |
| `i_cfg_udid` | input | 128 | static | CLK-CORE | Workbook | Settings | `w_udid` in the top |
| `i_t_tx_code` | input | 8 | data, valid with t_tx_valid | CLK-CORE | 0 | Queue CRC | u_host `o_t_tx_code` |
| `o_t_rx_code` | output | 8 | data, valid with t_rx_valid | CLK-CORE | 0 | Queue CRC | u_host `i_t_rx_code` |
| `i_que_clr` | input | 2 | pulse, 1 cycle each | CLK-CORE | 0 | Sets the sequence count to 0 | u_host `o_que_clr` |
| `o_ev_que_crc` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Wrong CRC of a target transmit entry | u_sfty_mon `i_ev` |
| `i_sfty_stop` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Watchdog: end the running operation | u_sfty_mon `o_sfty_stop` |
| `o_scl_held` | output | 1 | level | CLK-CORE | 0 | This engine holds SCL low; it waits for a queue | u_sfty_mon |
| `o_que_wait` | output | 1 | level | CLK-CORE | 0 | This engine holds SCL low; it waits for a queue | u_sfty_mon |

The names, the directions and the number of the ports agree with the RTL file of 2026-12-26. Ports of one group have the function text of the group.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| CFG, Settings | `i_cfg_tgt` | Peer | Quasi-static |
| ACT, Actions | `i_act_*`, `i_inj_pec` | Peer | A request stays 1 until its done pulse |
| BUSE, Bus events | `i_scl_flt`, `i_sda_flt`, `i_ev_start`, `i_ev_stop`, `i_ev_rise`, `i_ev_fall`, `i_bus_busy`, `i_low_to` | Peer | Levels and one-cycle pulses of u_pad |
| LINE, Line requests | `o_tgt_scl`, `o_tgt_sda`, `o_tgt_hs`, `o_alert_req` | This module | 0 pulls SCL or SDA low |
| TQ, Target queues | `i_t_tx_valid`, `i_t_tx_data`, `o_t_tx_ready`, `o_t_rx_valid`, `o_t_rx_data`, `i_t_rx_ready` | This module | Valid and ready |
| EVT, Events, status | `o_tgt_event` | This module | One-cycle pulses |
| TICK, Microsecond tick | `i_tick` | Peer | One-cycle pulse |
| WAKE, Detector | `o_wake_arm`, `i_wake_hold`, `i_wake_byte` | This module | Level; the byte is stable while the hold is 1 |
| IDLE, Clock idle | `o_clk_core_idle` | This module | Level, TOP section 7.4 |
| ARPL, Register load | `o_arp_load` | This module | One-cycle load, repeated once if software writes at the same time |
| SFTY, Safety signals | `i_t_tx_code`, `o_t_rx_code`, `i_que_clr`, `o_ev_que_crc`, `i_sfty_stop`, `i_inj_ext`, `i_inj_fsm`, `o_scl_held`, `o_que_wait` | Both | Codes are valid with their word; the other signals are pulses or levels |

- **Bus events while armed:** in the state ENUM_ST_HND_ON the target engine ignores `i_ev_start`, because the detector owns the search.

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_EN_TGT` | 1 | 0, 1 | m_i2c_tgt and two queues |
| `PARA_EN_HS` | 1 | 0, 1 | Controller code, second timing set |
| `PARA_EN_WAKE` | 1 | 0, 1 | m_i2c_tgt_wake |
| `PARA_ARP_HW` | 0 | 0 = software with hardware support, 1 = hardware | 1 adds one state machine, about 60 flops and 400 gates (estimate) in m_i2c_tgt |
| `PARA_TGT_ADDR_NUM` | 4 | 1 to 4 | Comparators and `i2c_t_addr` entries |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

### 7.1 Target engine

Finds own addresses, receives and sends bytes, and holds SCL low when software or a queue is not ready. Clock CLK-CORE. The transition priorities are in TOP section 10.1.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_TGT_IDLE | Waits for a START | Both lines released | ADDR: `i_ev_start && w_tgt_on` |
| ENUM_ST_TGT_ADDR | Shifts in the address byte, or the second byte of a 10-bit address | Shift register | ADEC: `w_byte_end` |
| ENUM_ST_TGT_ADEC | Compares with all enabled addresses; holds SCL low when software decides | SCL low while waiting; START entry in the queue | AACK: `w_match && w_dec_ack`<br>IGN: `!w_match \|\| w_dec_nack` |
| ENUM_ST_TGT_AACK | Sends the acknowledge for one SCL period | SDA low | RX: `w_ack_end && !reg_rnw && !w_ten_more`<br>LOAD: `w_ack_end && reg_rnw`<br>ADDR: `w_ack_end && w_ten_more` |
| ENUM_ST_TGT_RX | Shifts in eight bits | Shift register | RDEC: `w_byte_end` |
| ENUM_ST_TGT_RDEC | Stores the byte; holds SCL low while the queue is full or software decides | `o_t_rx_valid`; SCL low while waiting | RACK: `w_dec_ack \|\| w_dec_nack` |
| ENUM_ST_TGT_RACK | Sends acknowledge or not acknowledge | SDA low, or released | RX: `w_ack_end && reg_ack`<br>IGN: `w_ack_end && !reg_ack` |
| ENUM_ST_TGT_LOAD | Takes the next byte; holds SCL low while the queue is empty | `o_t_tx_ready`; SCL low while waiting | TX: `i_t_tx_valid \|\| w_send_crc \|\| w_send_ff` |
| ENUM_ST_TGT_TX | Sends eight bits and compares SDA with the sent bit | SDA low for each bit 0 | CACK: `w_byte_end`<br>IGN: `w_sda_lost` |
| ENUM_ST_TGT_CACK | Releases SDA and samples the acknowledge of the controller | SDA released | LOAD: `w_ack_end && !i_sda_flt`<br>IGN: `w_ack_end && i_sda_flt` |
| ENUM_ST_TGT_IGN | Ignores the bus until the next START or STOP | Both lines released | None |

From any state to ENUM_ST_TGT_IDLE: `i_ev_stop \|\| i_low_to \|\| !w_tgt_on`. A STOP entry is stored when the target was addressed.

From any state to ENUM_ST_TGT_ADDR: `i_ev_start && w_tgt_on`. A START or repeated START is accepted in every state.

![FSM state diagram: Target engine](figures/i2c_fsm_tgt.svg)

```json
{
  "page_name": "FSM_TGT",
  "out_name": "i2c_fsm_tgt.drawio",
  "function": "Target engine",
  "initial": "ENUM_ST_TGT_IDLE",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_TGT_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_ADDR",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_ADEC",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_AACK",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_RX",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_RDEC",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_RACK",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_LOAD",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_TX",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_CACK",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TGT_IGN",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_TGT_IDLE",
      "dst": "ENUM_ST_TGT_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_ADDR",
      "dst": "ENUM_ST_TGT_ADDR",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_ADEC",
      "dst": "ENUM_ST_TGT_ADEC",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_AACK",
      "dst": "ENUM_ST_TGT_AACK",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_RX",
      "dst": "ENUM_ST_TGT_RX",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_RDEC",
      "dst": "ENUM_ST_TGT_RDEC",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_RACK",
      "dst": "ENUM_ST_TGT_RACK",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_LOAD",
      "dst": "ENUM_ST_TGT_LOAD",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_TX",
      "dst": "ENUM_ST_TGT_TX",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_CACK",
      "dst": "ENUM_ST_TGT_CACK",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_IGN",
      "dst": "ENUM_ST_TGT_IGN",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TGT_IDLE",
      "dst": "ENUM_ST_TGT_ADDR",
      "label": "START",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_ADDR",
      "dst": "ENUM_ST_TGT_ADEC",
      "label": "byte complete",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_ADEC",
      "dst": "ENUM_ST_TGT_AACK",
      "label": "accepted",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_ADEC",
      "dst": "ENUM_ST_TGT_IGN",
      "label": "no match or refused",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_AACK",
      "dst": "ENUM_ST_TGT_RX",
      "label": "write",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_AACK",
      "dst": "ENUM_ST_TGT_LOAD",
      "label": "read",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_AACK",
      "dst": "ENUM_ST_TGT_ADDR",
      "label": "second address byte",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_RX",
      "dst": "ENUM_ST_TGT_RDEC",
      "label": "byte complete",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_RDEC",
      "dst": "ENUM_ST_TGT_RACK",
      "label": "decision made",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_RACK",
      "dst": "ENUM_ST_TGT_RX",
      "label": "acknowledged",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_RACK",
      "dst": "ENUM_ST_TGT_IGN",
      "label": "refused",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_LOAD",
      "dst": "ENUM_ST_TGT_TX",
      "label": "byte ready",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_TX",
      "dst": "ENUM_ST_TGT_CACK",
      "label": "byte complete",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_TX",
      "dst": "ENUM_ST_TGT_IGN",
      "label": "collision",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_CACK",
      "dst": "ENUM_ST_TGT_LOAD",
      "label": "acknowledged",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TGT_CACK",
      "dst": "ENUM_ST_TGT_IGN",
      "label": "last byte",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "START",
      "expression": "i_ev_start && w_tgt_on"
    },
    {
      "label": "byte complete",
      "expression": "w_byte_end"
    },
    {
      "label": "accepted",
      "expression": "w_match && w_dec_ack"
    },
    {
      "label": "no match or refused",
      "expression": "!w_match || w_dec_nack"
    },
    {
      "label": "write",
      "expression": "w_ack_end && !reg_rnw && !w_ten_more"
    },
    {
      "label": "read",
      "expression": "w_ack_end && reg_rnw"
    },
    {
      "label": "second address byte",
      "expression": "w_ack_end && w_ten_more"
    },
    {
      "label": "decision made",
      "expression": "w_dec_ack || w_dec_nack"
    },
    {
      "label": "acknowledged",
      "expression": "w_ack_end && reg_ack / w_ack_end && !i_sda_flt"
    },
    {
      "label": "refused",
      "expression": "w_ack_end && !reg_ack"
    },
    {
      "label": "byte ready",
      "expression": "i_t_tx_valid || w_send_crc || w_send_ff"
    },
    {
      "label": "collision",
      "expression": "w_sda_lost"
    },
    {
      "label": "last byte",
      "expression": "w_ack_end && i_sda_flt"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_TGT_IDLE": [
        808,
        300
      ],
      "ENUM_ST_TGT_ADDR": [
        1452,
        300
      ],
      "ENUM_ST_TGT_ADEC": [
        900,
        696
      ],
      "ENUM_ST_TGT_AACK": [
        2004,
        696
      ],
      "ENUM_ST_TGT_RX": [
        2694,
        696
      ],
      "ENUM_ST_TGT_RDEC": [
        3246,
        1026
      ],
      "ENUM_ST_TGT_RACK": [
        2694,
        1422
      ],
      "ENUM_ST_TGT_IGN": [
        1452,
        1917
      ],
      "ENUM_ST_TGT_LOAD": [
        2004,
        1059
      ],
      "ENUM_ST_TGT_TX": [
        2096,
        1455
      ],
      "ENUM_ST_TGT_CACK": [
        1452,
        1323
      ]
    }
  },
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_TGT_IDLE",
      "expression": "i_ev_stop || i_low_to || !w_tgt_on",
      "note": "A STOP entry is stored when the target was addressed."
    },
    {
      "id": "G2",
      "source": "ANY STATE",
      "destination": "ENUM_ST_TGT_ADDR",
      "expression": "i_ev_start && w_tgt_on",
      "note": "A START or repeated START is accepted in every state."
    }
  ]
}
```

*Figure 7-1. FSM state diagram: Target engine. Source: `figures/i2c_fsm_tgt.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*

### 7.2 Address resolution engine

Answers the SMBus address resolution commands without software. Clock CLK-CORE. The transition priorities are in TOP section 10.1.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_ARP_IDLE | Waits for a write to 0x61 | None | CODE: `w_arp_hit && !reg_rnw` |
| ENUM_ST_ARP_CODE | Decodes the command byte | Acknowledge, or not for a general Get UDID with AR = 1 | CHK: `w_code_prep \|\| w_code_rst`<br>CMP: `w_code_asg`<br>WRD: `w_code_get && (!reg_ar \|\| w_code_dir)`<br>IDLE: `w_code_bad` |
| ENUM_ST_ARP_CHK | Receives the rest of the command with the checksum and applies it when the checksum is correct | AR, AV and the own address; event `t_arp_rst` or `t_arp_addr` | IDLE: `w_byte_end && w_chk_last` |
| ENUM_ST_ARP_CMP | Compares the byte count and 16 identifier bytes | Not acknowledged at the first difference | CHK: `w_byte_end && w_cmp_last && w_cmp_eq`<br>IDLE: `w_byte_end && !w_cmp_eq` |
| ENUM_ST_ARP_WRD | Waits for the repeated START and the read address | None | SEND: `w_arp_hit && reg_rnw` |
| ENUM_ST_ARP_SEND | Sends the count, 16 identifier bytes, the address and the checksum | SDA data; stops at a collision | IDLE: `w_send_end \|\| w_sda_lost` |

From any state to ENUM_ST_ARP_IDLE: `i_ev_stop \|\| i_low_to \|\| !w_arp_on`. An incomplete command changes nothing.

![FSM state diagram: Address resolution engine](figures/i2c_fsm_arp.svg)

```json
{
  "page_name": "FSM_ARP",
  "out_name": "i2c_fsm_arp.drawio",
  "function": "Address resolution engine",
  "initial": "ENUM_ST_ARP_IDLE",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_ARP_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_ARP_CODE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_ARP_CHK",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_ARP_CMP",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_ARP_WRD",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_ARP_SEND",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_ARP_IDLE",
      "dst": "ENUM_ST_ARP_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_CODE",
      "dst": "ENUM_ST_ARP_CODE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_CHK",
      "dst": "ENUM_ST_ARP_CHK",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_CMP",
      "dst": "ENUM_ST_ARP_CMP",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_WRD",
      "dst": "ENUM_ST_ARP_WRD",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_SEND",
      "dst": "ENUM_ST_ARP_SEND",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_IDLE",
      "dst": "ENUM_ST_ARP_CODE",
      "label": "default address",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_CODE",
      "dst": "ENUM_ST_ARP_CHK",
      "label": "prepare or reset",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_ARP_CODE",
      "dst": "ENUM_ST_ARP_CMP",
      "label": "assign",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_ARP_CODE",
      "dst": "ENUM_ST_ARP_WRD",
      "label": "get identifier",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_ARP_CODE",
      "dst": "ENUM_ST_ARP_IDLE",
      "label": "other code",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_CHK",
      "dst": "ENUM_ST_ARP_IDLE",
      "label": "checksum done",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_ARP_CMP",
      "dst": "ENUM_ST_ARP_CHK",
      "label": "all equal",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_ARP_CMP",
      "dst": "ENUM_ST_ARP_IDLE",
      "label": "difference",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_ARP_WRD",
      "dst": "ENUM_ST_ARP_SEND",
      "label": "read address",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_ARP_SEND",
      "dst": "ENUM_ST_ARP_IDLE",
      "label": "last byte or collision",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "default address",
      "expression": "w_arp_hit && !reg_rnw"
    },
    {
      "label": "prepare or reset",
      "expression": "w_code_prep || w_code_rst"
    },
    {
      "label": "assign",
      "expression": "w_code_asg"
    },
    {
      "label": "get identifier",
      "expression": "w_code_get && (!reg_ar || w_code_dir)"
    },
    {
      "label": "other code",
      "expression": "w_code_bad"
    },
    {
      "label": "checksum done",
      "expression": "w_byte_end && w_chk_last"
    },
    {
      "label": "all equal",
      "expression": "w_byte_end && w_cmp_last && w_cmp_eq"
    },
    {
      "label": "difference",
      "expression": "w_byte_end && !w_cmp_eq"
    },
    {
      "label": "read address",
      "expression": "w_arp_hit && reg_rnw"
    },
    {
      "label": "last byte or collision",
      "expression": "w_send_end || w_sda_lost"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_ARP_IDLE": [
        900,
        1422
      ],
      "ENUM_ST_ARP_CODE": [
        2142,
        1422
      ],
      "ENUM_ST_ARP_CHK": [
        1590,
        828
      ],
      "ENUM_ST_ARP_CMP": [
        2142,
        300
      ],
      "ENUM_ST_ARP_WRD": [
        2142,
        1884
      ],
      "ENUM_ST_ARP_SEND": [
        1130,
        1884
      ]
    }
  },
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_ARP_IDLE",
      "expression": "i_ev_stop || i_low_to || !w_arp_on",
      "note": "An incomplete command changes nothing."
    }
  ]
}
```

*Figure 7-2. FSM state diagram: Address resolution engine. Source: `figures/i2c_fsm_arp.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*

### 7.3 Wake-up handover

Moves the address search between the core clock and the wake-up detector without losing a START. Clock CLK-CORE. The transition priorities are in TOP section 10.1.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_HND_OFF | The core clock engine searches for addresses | `o_wake_arm` = 0 | ARM: `w_arm_req && !i_bus_busy` |
| ENUM_ST_HND_ARM | Arms the detector and checks that no START came at the same time | `o_wake_arm` = 1 | OFF: `i_bus_busy \|\| !w_arm_req`<br>ON: `w_quiet_done` |
| ENUM_ST_HND_ON | The detector searches; the core clock may stop | `o_clk_core_idle` = 1; the target engine ignores the bus | TAKE: `i_wake_hold`<br>OFF: `!w_arm_req && !i_wake_hold` |
| ENUM_ST_HND_TAKE | Loads the address byte into the target engine | Target engine holds SCL low; event `t_wake` | REL: `w_tgt_hold` |
| ENUM_ST_HND_REL | Disarms the detector, which releases its own hold | `o_wake_arm` = 0 | OFF: `!i_wake_hold` |

![FSM state diagram: Wake-up handover](figures/i2c_fsm_hnd.svg)

```json
{
  "page_name": "FSM_HND",
  "out_name": "i2c_fsm_hnd.drawio",
  "function": "Wake-up handover",
  "initial": "ENUM_ST_HND_OFF",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_HND_OFF",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_HND_ARM",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_HND_ON",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_HND_TAKE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_HND_REL",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_HND_OFF",
      "dst": "ENUM_ST_HND_OFF",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HND_ARM",
      "dst": "ENUM_ST_HND_ARM",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HND_ON",
      "dst": "ENUM_ST_HND_ON",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HND_TAKE",
      "dst": "ENUM_ST_HND_TAKE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HND_REL",
      "dst": "ENUM_ST_HND_REL",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HND_OFF",
      "dst": "ENUM_ST_HND_ARM",
      "label": "arm request",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HND_ARM",
      "dst": "ENUM_ST_HND_OFF",
      "label": "START came first",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_HND_ARM",
      "dst": "ENUM_ST_HND_ON",
      "label": "bus quiet",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_HND_ON",
      "dst": "ENUM_ST_HND_TAKE",
      "label": "address found",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_HND_ON",
      "dst": "ENUM_ST_HND_OFF",
      "label": "disarm",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_HND_TAKE",
      "dst": "ENUM_ST_HND_REL",
      "label": "hold taken over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_HND_REL",
      "dst": "ENUM_ST_HND_OFF",
      "label": "detector off",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "arm request",
      "expression": "w_arm_req && !i_bus_busy"
    },
    {
      "label": "START came first",
      "expression": "i_bus_busy || !w_arm_req"
    },
    {
      "label": "bus quiet",
      "expression": "w_quiet_done"
    },
    {
      "label": "address found",
      "expression": "i_wake_hold"
    },
    {
      "label": "disarm",
      "expression": "!w_arm_req && !i_wake_hold"
    },
    {
      "label": "hold taken over",
      "expression": "w_tgt_hold"
    },
    {
      "label": "detector off",
      "expression": "!i_wake_hold"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_HND_OFF": [
        900,
        630
      ],
      "ENUM_ST_HND_ARM": [
        1544,
        300
      ],
      "ENUM_ST_HND_ON": [
        2188,
        630
      ],
      "ENUM_ST_HND_TAKE": [
        2004,
        1059
      ],
      "ENUM_ST_HND_REL": [
        1130,
        1059
      ]
    }
  }
}
```

*Figure 7-3. FSM state diagram: Wake-up handover. Source: `figures/i2c_fsm_hnd.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01 | success: from the eighth address bit to the acknowledge | i_clk_core, i_scl_flt, i_ev_fall, state, match vector, o_t_rx_valid, o_t_rx_data, o_tgt_sda | [MWF-01](figures/i2c_tgt_wf_match.svg) |
| MWF-02 | MFN-06 | success: Assign Address handled by hardware | frame, acknowledge, target engine, ARP engine, address in entry 0, AV and AR, t_arp_addr event | [MWF-02](figures/i2c_tgt_wf_arp_assign.svg) |
| WF-016 | MFN-07 | TOP section 10.3: SMBus alert and alert response, both sides | frame, SDA driver, i_pad_alert_n, alert event, alert req, o_pad_alert_oe, t_alert_ok event | [WF-016](../figures/i2c_wf_alert.svg) |
| WF-018 | MFN-01, MFN-02 | TOP section 10.3: target receives a write to one of its addresses | frame, SDA driver, target engine, w_tgt_sda, o_t_rx_valid, t_match event, t_stop event | [WF-018](../figures/i2c_wf_tgt_receive.svg) |
| WF-019 | MFN-03 | TOP section 10.3: target sends data and waits for software | frame, SDA driver, SCL held low, target engine, i_t_tx_valid, o_t_tx_ready, t_tx_wait event | [WF-019](../figures/i2c_wf_tgt_transmit.svg) |
| WF-020 | MFN-04 | TOP section 10.3: software decides about each received byte | phase, SCL, SDA, w_tgt_scl, w_tgt_sda, t_ack_req event, go, ack_val | [WF-020](../figures/i2c_wf_byte_ack.svg) |
| WF-021 | MFN-05 | TOP section 10.3: two devices answer Get UDID; this device loses | phase, SCL, SDA, w_tgt_sda, its SDA, target engine, t_arb event, queue emptied | [WF-021](../figures/i2c_wf_arp_collision.svg) |
| WF-022 | MFN-08 | TOP section 10.3: wake-up on an own address without the core clock | phase, SCL, SDA, detector, o_wake_scl_low, o_wake_req, core clock, handover, w_tgt_scl | [WF-022](../figures/i2c_wf_wake.svg) |
| WF-030 | MFN-08 | TOP section 10.3: corner: a START arrives while the detector is armed | i_clk_core, w_sda_flt, i_bus_busy, arm, wake_sts, handover, o_clk_core_idle, target engine | [WF-030](../figures/i2c_wf_arm_race.svg) |

![MWF-01: from the eighth address bit to the acknowledge](figures/i2c_tgt_wf_match.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p......|.."
   }
  ],
  [
   "Bus",
   {
    "name": "i_scl_flt",
    "wave": "1.0....|.."
   },
   {
    "name": "i_ev_fall",
    "wave": "0.10...|.."
   }
  ],
  [
   "Engine",
   {
    "name": "state",
    "wave": "=..=..=|..",
    "data": [
     "ADDR",
     "ADEC",
     "AACK"
    ]
   }
  ],
  [
   "Compare",
   {
    "name": "match vector",
    "wave": "x...=..|..",
    "data": [
     "entry 1"
    ]
   }
  ],
  [
   "Queue",
   {
    "name": "o_t_rx_valid",
    "wave": "0....10|.."
   },
   {
    "name": "o_t_rx_data",
    "wave": "x....=x|..",
    "data": [
     "START"
    ]
   }
  ],
  [
   "Lines",
   {
    "name": "o_tgt_sda",
    "wave": "1......|0."
   }
  ]
 ],
 "head": {
  "text": "MWF-01: from the eighth address bit to the acknowledge"
 },
 "foot": {
  "text": "One cell is one clock cycle."
 },
 "config": {
  "hscale": 1
 }
}
```

![MWF-02: Assign Address handled by hardware](figures/i2c_tgt_wf_arp_assign.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.=.=.=..=.=.==.",
    "data": [
     "S",
     "0x61 W",
     "0x04",
     "0x11",
     "16 id bytes",
     "new addr",
     "PEC",
     "P",
     "free"
    ]
   },
   {
    "name": "acknowledge",
    "wave": "x=............x..",
    "data": [
     "yes"
    ]
   }
  ],
  [
   "Engines",
   {
    "name": "target engine",
    "wave": "=..=..........=..",
    "data": [
     "ADDR",
     "RX",
     "IDLE"
    ]
   },
   {
    "name": "ARP engine",
    "wave": "=..=.=....=...=..",
    "data": [
     "IDLE",
     "CODE",
     "CMP",
     "CHK",
     "IDLE"
    ]
   }
  ],
  [
   "Registers",
   {
    "name": "address in entry 0",
    "wave": "=.............=..",
    "data": [
     "none",
     "new"
    ]
   },
   {
    "name": "AV and AR",
    "wave": "=.............=..",
    "data": [
     "0, 0",
     "1, 1"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "t_arp_addr event",
    "wave": "0.............10."
   }
  ]
 ],
 "head": {
  "text": "MWF-02: Assign Address handled by hardware"
 },
 "foot": {
  "text": "One cell is one byte or one bus event. PARA_ARP_HW = 1."
 },
 "config": {
  "hscale": 1
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_t_ctrl.gc_en`, `i2c_t_ctrl.hs_tgt` and all other fields of `i2c_t_ctrl` | rw | Options of the target |
| `i2c_t_addr.a_addr`, `i2c_t_addr.a_mask`, `i2c_t_addr.a_ten`, `i2c_t_addr.a_en` | as in the workbook | Own addresses |
| `i2c_t_ack`, `i2c_t_wake`, `i2c_t_alert` | rwi | Requests |
| `i2c_t_pec.pec_pos` | rw | Place of the checksum byte, so that a wrong one can be refused; 0 checks only at the STOP |
| `i2c_t_sts.tgt_state`, `i2c_t_sts.t_busy`, `i2c_t_sts.t_ack_hold`, `i2c_t_sts.t_tx_hold` | ro | State and reason of a hold |
| `i2c_arp`, `i2c_arp_udid` | as in the workbook | Address resolution |
| `i2c_to_ext.ext_tgt` | rw | Extend limit |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Shift register to match vector, DP-003: about 13 levels in one step, about 9 after the split, counted from the structure | Match vector registered; SCL is low in this cycle |

Area and power estimate: about 170 flops, and about 60 flops and 400 gates more with `PARA_ARP_HW` = 1, at the default parameters. Flops hold their value when their block is idle. The measured gate depth is in TOP section 13.2.

## 11. Reset, errors and corner cases

- At the lowest core clock of TOP section 7.1 the hold time field is at most 5 cycles, so the acknowledge comes in time.
- A START or STOP in the middle of a byte ends the byte; the unfinished byte is not stored.
- Two entries match the same address: the entry with the lower number is reported.
- The controller stops a read: the bytes that are left stay in the queue until software clears it.
- The queue becomes ready in the same cycle in which the limit is reached: the time-out wins.
- A STOP in the middle of an Assign Address command changes nothing.
- With the target disabled in a frame, the frame is finished first.
- After a collision in an answer at 0x61 the module empties the transmit queue, so old bytes are not sent in the next command.

**Behavior fixed while the RTL was written (TOP DEC-021):**

- **Late decision.** The match of the address stays valid until the address has been answered.
- **Option off during a wait.** If software clears the acknowledge option while the target waits, hardware gives the answer.
- **`go` without a pending decision** is dropped.
- **Clear in the cycle of a load.** A byte that its queue clears in this cycle is not taken; the target waits for the next byte or sends 0xFF, as `tx_empty_ff` says.
- **Refused 10-bit address.** The entry does not own the address, so a read header after a repeated START is not answered. A refused read header keeps the owner until STOP or another address.
- **Second byte of a 10-bit address** always counts as a write; it has no direction bit.
- **High-speed code without `hs_tgt`.** The frame is ignored until the STOP.
- **Host notify** takes exactly 3 bytes and has no checksum check.
- **START while a disable is pending** ends the frame.
- **Address types.** With `PARA_ARP_HW` = 1, types 0 and 1 keep the address over a reset command and types 2 and 3 lose it. Type 0 refuses another address while `av` = 1.
- **Collision at address 0x61** empties the target transmit queue.

**Safety build:**

- A target transmit entry with a wrong CRC is handled like a parity error (TOP ERR-012), and the event is given.
- `i_sfty_stop` acts like `i_low_to`: the lines are released and the receive queue gets the STOP entry 0x7.
- In a safety build the wake-up byte comes from flops of CLK-CORE, so that both copies of the lockstep see the same value (TOP DEC-029).

- `i_inj_fsm` changes only the state value that a check sees. The three state machines keep their states. In a build without the handover or the address resolution its bit has no effect.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation: TEST-003, TEST-008 | Eighth bit of an address: acknowledge and START entry, or silence |
| MFN-02 | Simulation: TEST-003, TEST-008 | Byte after a write address: entry in the queue, acknowledge |
| MFN-03 | Simulation: TEST-003, TEST-008 | Read address or acknowledge: byte on SDA; SCL held low while no byte is there |
| MFN-04 | Simulation: TEST-009 | Byte received with the option on: SCL held low until `go` |
| MFN-05 | Simulation: TEST-012, TEST-013 | SDA is 0 while 1 is sent: SDA released, `t_arb` |
| MFN-06 | Simulation: TEST-014 | Address 0x61: flags and address updated |
| MFN-07 | Simulation: TEST-012 | Address 0x0C while `req` = 1: own address sent; line released after a win |
| MFN-08 | Simulation: TEST-010 | `arm` = 1, or the detector holds SCL: search moves between the two engines |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis when a library is chosen | IP owner | Open |

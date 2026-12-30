---
module: "m_i2c_ctrl_cmd"
top_specification: "../VLSIT_I2C_CONTROLLER_HDS.md"
revision: "0.1"
---

# M02. m_i2c_ctrl_cmd module specification

This file is one part of the IP specification. The [TOP specification](../VLSIT_I2C_CONTROLLER_HDS.md) holds the requirements, registers and targets of the whole IP and has priority. The RTL is `rtl/m_i2c_ctrl_cmd.sv`.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_i2c_ctrl_cmd` |
| Parent and instance names | m_i2c_top / u_ctrl_cmd |
| Purpose | Runs the commands of the queue as frames on the bus and writes one response for each command. |
| TOP requirements implemented | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-005, REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-011, REQ-ERR-002 |
| Clock and reset domains | CLK-CORE, `i_rst_n_core` |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | 7-bit and 10-bit frames of any length | Always | REQ-FUNC-001 |
| MF-02 | Repeat after a refused address or a loss | Limits in `i2c_ctrl_cfg` | REQ-FUNC-005 |
| MF-03 | High-speed entry | `PARA_EN_HS` = 1 | REQ-FUNC-006 |
| MF-04 | Checksum and block read | Chosen in each command | REQ-FUNC-011 |
| MF-05 | Bus recovery | Always | REQ-ERR-002 |
| MF-06 | Queue CRC and stop by the watchdog | `PARA_ASIL_TARGET` = 1 or 2 | REQ-SAFE-005, REQ-SAFE-012 |

## 3. Functions

| Function ID | Function | Trigger | Observable result | Latency (cycles) | Requirement |
|---|---|---|---|---|---|
| MFN-01 | Run a command | Command at the queue head | Frame and one response | 4 to the START request | REQ-FUNC-001 |
| MFN-02 | Refuse a command | Command is not legal | Response 0x8, nothing sent | 2 | REQ-FUNC-007 |
| MFN-03 | Repeat a frame | Address refused or loss, repeats left | STOP or bus free, then START again | One frame | REQ-FUNC-005 |
| MFN-04 | Enter High-speed | `hs` = 1 at the first command of a frame | Code, repeated START | One byte | REQ-FUNC-006 |
| MFN-05 | Checksum | `pec` = 1 | Byte sent or compared | One byte | REQ-FUNC-011 |
| MFN-06 | Recovery | `recover` or `rec_low` | `rec_done` or `rec_fail` | At most 9 bits | REQ-ERR-002 |
| MFN-07 | Check a queue word | Command or transmit word at the queue head | Word is used, or error 0xB and `o_ev_que_crc` | 1 | REQ-SAFE-005 |

Latency counts cycles of the clock domain of the function.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Command check | function | Checks the command against the build and the mode, keeps its fields during the frame, and counts the repeats. | Command fields (32), repeat counters (11) | `w_load`, `w_retry_dec` (Command engine); port group CMDI | `w_cmd_legal`, `reg_rnw`, `reg_len`, `w_retry` (Command engine); port group CMDI |
| Command engine | function | State machine that runs one command or one recovery (section 7). | State (4), pulse counter (4) | `w_cmd_legal`, `reg_rnw`, `reg_len`, `w_retry` (Command check); `w_byte_done`, `w_ack`, `w_last` (Byte data path); port group ACT | `w_load`, `w_retry_dec` (Command check); `w_resp_push`, `w_err_code` (Response builder); `w_byte_start`, `w_byte_sel` (Byte data path) |
| Response builder | function | Keeps the first error, the moved length and the command number, and writes the response word. | Error (4), length (16), number (8) | `w_resp_push`, `w_err_code` (Command engine); port group RESPO | port group RESPO |
| Byte data path | function | Shifts bytes, counts bits and bytes, and packs and unpacks 32-bit words. | Shift register (8), bit count (4), byte count (16), word (32) | `w_byte_start`, `w_byte_sel` (Command engine); `reg_crc` (Checksum); port group DATA; port group BITRQ | `w_byte_done`, `w_ack`, `w_last` (Command engine); `w_crc_bit`, `w_crc_en` (Checksum); port group DATA; port group BITRQ |
| Checksum | function | CRC-8 over all address and data bytes since the first START, one bit for each step (DP-007). | CRC (8), frame flag | `w_crc_bit`, `w_crc_en` (Byte data path) | `reg_crc` (Byte data path) |

The port groups are listed in section 5.2.

### 4.2 Block diagram

![Block diagram of m_i2c_ctrl_cmd](figures/m_i2c_ctrl_cmd_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "m_i2c_ctrl_cmd_block_diagram.drawio",
  "table_suffix": "M_I2C_CTRL_CMD",
  "layout": {
    "gap_h": 170,
    "gap_v": 190,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_ctrl_cmd",
      "(m_i2c_ctrl_cmd)"
    ],
    "block_label": [
      "u_ctrl_cmd",
      "(m_i2c_ctrl_cmd)"
    ],
    "block_row": [
      "m_i2c_ctrl_cmd",
      "Runs the commands of the queue as frames on the bus and writes one response for each command.",
      "Section 1"
    ]
  },
  "frame_row": [
    "m_i2c_ctrl_cmd frame",
    "Runs the commands of the queue as frames on the bus and writes one response for each command.",
    "Section 1"
  ],
  "frame_interfaces": [
    "CMDI",
    "ACT",
    "RESPO",
    "DATA",
    "BITRQ",
    "SFTY"
  ],
  "blocks": [
    {
      "key": "chk",
      "label": [
        "Command check",
        "(function)"
      ],
      "width": 180,
      "row": 0,
      "col": 0,
      "row_name": "Command check (function)",
      "function": "Checks the command against the build and the mode, keeps its fields during the frame, and counts the repeats.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "cmd",
      "label": [
        "Command engine",
        "(function)"
      ],
      "width": 200,
      "row": 0,
      "col": 1,
      "row_name": "Command engine (function)",
      "function": "State machine that runs one command or one recovery (section 7).",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "rsp",
      "label": [
        "Response builder",
        "(function)"
      ],
      "width": 240,
      "row": 0,
      "col": 2,
      "row_name": "Response builder (function)",
      "function": "Keeps the first error, the moved length and the command number, and writes the response word.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "shf",
      "label": [
        "Byte data path",
        "(function)"
      ],
      "width": 200,
      "row": 1,
      "col": 1,
      "row_name": "Byte data path (function)",
      "function": "Shifts bytes, counts bits and bytes, and packs and unpacks 32-bit words.",
      "source": "Section 4.1",
      "block_type": "function"
    },
    {
      "key": "crc",
      "label": [
        "Checksum",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 2,
      "row_name": "Checksum (function)",
      "function": "CRC-8 over all address and data bytes since the first START, one bit for each step (DP-007).",
      "source": "Section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "CHK",
      "src": "chk",
      "src_side": "R",
      "dst": "cmd",
      "dst_side": "L"
    },
    {
      "id": "RSP",
      "src": "cmd",
      "src_side": "R",
      "dst": "rsp",
      "dst_side": "L"
    },
    {
      "id": "BYTE",
      "src": "cmd",
      "src_side": "B",
      "dst": "shf",
      "dst_side": "T"
    },
    {
      "id": "CRCB",
      "src": "shf",
      "src_side": "R",
      "dst": "crc",
      "dst_side": "L"
    }
  ],
  "externals": [
    {
      "id": "CMDI",
      "block": "chk",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CMDI",
        "Commands"
      ]
    },
    {
      "id": "ACT",
      "block": "cmd",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "ACT",
        "Actions and settings"
      ]
    },
    {
      "id": "RESPO",
      "block": "rsp",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "RESPO",
        "Responses, events"
      ]
    },
    {
      "id": "DATA",
      "block": "shf",
      "side": "B",
      "dir": "out",
      "pos": -60,
      "text": [
        "DATA",
        "Data queues"
      ]
    },
    {
      "id": "BITRQ",
      "block": "shf",
      "side": "B",
      "dir": "out",
      "pos": 60,
      "text": [
        "BITRQ",
        "Bit requests"
      ]
    },
    {
      "id": "SFTY",
      "block": "crc",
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
      "id": "CHK",
      "name": "Checked command",
      "category": "Internal",
      "active": "Command check starts",
      "signals": "Command check -> Command engine: w_cmd_legal, reg_rnw, reg_len, w_retry; Command engine -> Command check: w_load, w_retry_dec"
    },
    {
      "id": "RSP",
      "name": "Response request",
      "category": "Internal",
      "active": "Command engine starts",
      "signals": "Command engine -> Response builder: w_resp_push, w_err_code"
    },
    {
      "id": "BYTE",
      "name": "Byte control",
      "category": "Internal",
      "active": "Command engine starts",
      "signals": "Command engine -> Byte data path: w_byte_start, w_byte_sel; Byte data path -> Command engine: w_byte_done, w_ack, w_last"
    },
    {
      "id": "CRCB",
      "name": "Bits for the checksum",
      "category": "Internal",
      "active": "Byte data path starts",
      "signals": "Byte data path -> Checksum: w_crc_bit, w_crc_en; Checksum -> Byte data path: reg_crc"
    },
    {
      "id": "CMDI",
      "name": "Commands",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_cmd_valid, i_cmd_data; out: o_cmd_ready"
    },
    {
      "id": "ACT",
      "name": "Actions and settings",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_act_abort, i_act_resume, i_act_recover, i_act_rec_low, i_inj_arb, i_inj_nack, i_inj_pec, i_inj_fsm, i_cfg_run, i_cfg_speed, i_cfg_start_byte, i_cfg_hs_code, i_cfg_retry_nack, i_cfg_retry_arb, i_cfg_nack_go"
    },
    {
      "id": "RESPO",
      "name": "Responses, events",
      "category": "Port",
      "active": "This module",
      "signals": "in: i_resp_ready; out: o_resp_valid, o_resp_data, o_ev_resp_err, o_ev_arb_lost, o_ev_low_to, o_ev_ext_to, o_ev_rec_done, o_ev_rec_fail, o_ev_que_crc, o_ev_que_id, o_sts_state, o_sts_own"
    },
    {
      "id": "DATA",
      "name": "Data queues",
      "category": "Port",
      "active": "This module",
      "signals": "in: i_tx_valid, i_tx_data, i_rx_ready; out: o_tx_ready, o_rx_valid, o_rx_data"
    },
    {
      "id": "BITRQ",
      "name": "Bit requests",
      "category": "Port",
      "active": "This module",
      "signals": "in: i_bit_ready, i_bit_done, i_bit_rdata, i_bit_err; out: o_bit_valid, o_bit_op, o_bit_data, o_bit_hs"
    },
    {
      "id": "SFTY",
      "name": "Safety signals",
      "category": "Port",
      "active": "Both",
      "signals": "in: i_cmd_code, i_tx_code, i_que_clr, i_sfty_stop, i_inj_fsm; out: o_rx_code, o_resp_code, o_ev_que_crc, o_ev_que_id, o_cmd_active, o_que_wait"
    }
  ],
  "legend_note": "Dashed boxes are logic written in this module, solid boxes are instances. Clock and reset reach every block and are not drawn.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 4-2. Block diagram of m_i2c_ctrl_cmd. Source: `figures/m_i2c_ctrl_cmd_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| `i_clk_core` | input | 1 | clock | CLK-CORE | Running | Core clock | Parent `i_clk_core` |
| `i_rst_n_core` | input | 1 | reset | CLK-CORE | 0 in reset | Core reset, active low | u_rst_core |
| `i_cmd_valid` | input | 1 | level | CLK-CORE | 0 | A command is at the head of the queue | u_host `o_cmd_valid` |
| `i_cmd_data` | input | 32 | data, valid with cmd_valid | CLK-CORE | 0 | Command word | u_host `o_cmd_data` |
| `i_cmd_perr` | input | 1 | level | CLK-CORE | 0 | Parity error of the command word | u_host `o_cmd_perr` |
| `o_cmd_ready` | output | 1 | level | CLK-CORE | 0 | Takes the command | u_host `i_cmd_ready` |
| `i_tx_valid` | input | 1 | level | CLK-CORE | 0 | A transmit word is available | u_host `o_tx_valid` |
| `i_tx_data` | input | 32 | data, valid with tx_valid | CLK-CORE | 0 | Transmit word | u_host `o_tx_data` |
| `i_tx_perr` | input | 1 | level | CLK-CORE | 0 | Parity error of the transmit word | u_host `o_tx_perr` |
| `o_tx_ready` | output | 1 | level | CLK-CORE | 0 | Takes the transmit word | u_host `i_tx_ready` |
| `o_rx_valid` | output | 1 | level | CLK-CORE | 0 | A received word is offered | u_host `i_rx_valid` |
| `o_rx_data` | output | 32 | data, valid with rx_valid | CLK-CORE | 0 | Received word | u_host `i_rx_data` |
| `i_rx_ready` | input | 1 | level | CLK-CORE | 1 | The receive queue has space | u_host `o_rx_ready` |
| `o_resp_valid` | output | 1 | level | CLK-CORE | 0 | A response is offered | u_host `i_resp_valid` |
| `o_resp_data` | output | 28 | data, valid with resp_valid | CLK-CORE | 0 | Count, command number and error code | u_host `i_resp_data` |
| `i_resp_ready` | input | 1 | level | CLK-CORE | 1 | The response queue has space | u_host `o_resp_ready` |
| `i_act_abort` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_ctrl_act_abort` |
| `i_act_resume` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_ctrl_act_resume` |
| `i_act_recover` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_ctrl_act_recover` |
| `i_act_rec_low` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `o_i2c_ctrl_act_rec_low` |
| `o_done_abort` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `i_hw_we_i2c_ctrl_act_abort`, u_host `i_ev_abort_done` |
| `o_done_resume` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `i_hw_we_i2c_ctrl_act_resume` |
| `o_done_recover` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `i_hw_we_i2c_ctrl_act_recover` |
| `o_done_rec_low` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Requests of software. Each level stays 1 until its done pulse | u_csr `i_hw_we_i2c_ctrl_act_rec_low` |
| `i_inj_arb` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Fault injection, with a done pulse for each fault | u_csr `o_i2c_inj_inj_arb` |
| `i_inj_nack` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Fault injection, with a done pulse for each fault | u_csr `o_i2c_inj_inj_nack` |
| `i_inj_pec` | input | 1 | level, until its done pulse | CLK-CORE | 0 | Fault injection, with a done pulse for each fault | u_csr `o_i2c_inj_inj_pec`, u_tgt `i_inj_pec` |
| `o_done_inj_arb` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Fault injection, with a done pulse for each fault | u_csr `i_hw_we_i2c_inj_inj_arb` |
| `o_done_inj_nack` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Fault injection, with a done pulse for each fault | u_csr `i_hw_we_i2c_inj_inj_nack` |
| `o_done_inj_pec` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Fault injection, with a done pulse for each fault | u_glue `i_ctrl_inj_pec` |
| `o_ev_resp_err` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events and status | u_host `i_ev_resp_err` |
| `o_ev_arb_lost` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events and status | u_host `i_ev_arb_lost` |
| `o_ev_low_to` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events and status | u_host `i_ev_low_to` |
| `o_ev_ext_to` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events and status | u_host `i_ev_ext_to` |
| `o_ev_rec_done` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events and status | u_host `i_ev_rec_done` |
| `o_ev_rec_fail` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Events and status | u_host `i_ev_rec_fail` |
| `o_fsm_err` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | A state register held an illegal value | u_glue `i_cmd_fsm_err` |
| `o_sts_state` | output | 4 | level | CLK-CORE | 0 | Events and status | u_csr `i_i2c_ctrl_sts_cmd_state`, u_glue `i_cmd_state` |
| `o_sts_own` | output | 1 | level | CLK-CORE | 0 | Events and status | u_csr `i_i2c_ctrl_sts_own` |
| `o_ctrl_active` | output | 1 | level | CLK-CORE | 0 | Events and status | u_host `i_ctrl_active`, u_tgt `i_ctrl_active`, u_glue `i_ctrl_active` |
| `o_bit_valid` | output | 1 | level | CLK-CORE | 0 | A bit operation is requested | u_ctrl_bit `i_bit_valid` |
| `o_bit_op` | output | 3 | data, valid with bit_valid | CLK-CORE | 0 | START, bit, STOP, recovery pulse or long low | u_ctrl_bit `i_bit_op` |
| `o_bit_data` | output | 1 | data, valid with bit_valid | CLK-CORE | 0 | Value of SDA; 1 also for a received bit | u_ctrl_bit `i_bit_data` |
| `o_bit_hs` | output | 1 | static during an operation | CLK-CORE | 0 | 1 = High-speed timing | u_ctrl_bit `i_bit_hs` |
| `o_bit_cancel` | output | 1 | level | CLK-CORE | 0 | Bit requests | u_ctrl_bit `i_bit_cancel` |
| `o_bit_inj_arb` | output | 1 | level | CLK-CORE | 0 | Bit requests | u_ctrl_bit `i_bit_inj_arb` |
| `i_bit_ready` | input | 1 | level | CLK-CORE | 1 | The operation is accepted | u_ctrl_bit `o_bit_ready` |
| `i_bit_done` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | The operation has ended | u_ctrl_bit `o_bit_done` |
| `i_bit_rdata` | input | 1 | data, valid with bit_done | CLK-CORE | 0 | SDA sampled while SCL was high | u_ctrl_bit `o_bit_rdata` |
| `i_bit_err` | input | 4 | pulse, 1 cycle each | CLK-CORE | 0 | Bit 0 arbitration lost, 1 low time-out, 2 extend time-out, 3 no START | u_ctrl_bit `o_bit_err` |
| `i_scl_flt` | input | 1 | level | CLK-CORE | 1 | Lines and tick for the result of a recovery | u_ctrl_bit `i_scl_flt`, u_tgt `i_scl_flt`, u_pad `o_scl_flt` |
| `i_sda_flt` | input | 1 | level | CLK-CORE | 1 | Lines and tick for the result of a recovery | u_ctrl_bit `i_sda_flt`, u_tgt `i_sda_flt`, u_pad `o_sda_flt` |
| `i_tick` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Lines and tick for the result of a recovery | u_ctrl_bit `i_tick`, u_tgt `i_tick`, u_pad `o_tick` |
| `i_cfg_run` | input | 1 | level | CLK-CORE | 0 | Settings | u_host `o_ctrl_run` |
| `i_cfg_speed` | input | 2 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_config_speed`, u_ctrl_bit `i_cfg_speed`, u_pad `i_cfg_speed` |
| `i_cfg_start_byte` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_config_start_byte` |
| `i_cfg_hs_code` | input | 3 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_ctrl_cfg_hs_code` |
| `i_cfg_retry_nack` | input | 8 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_ctrl_cfg_retry_nack` |
| `i_cfg_retry_arb` | input | 3 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_ctrl_cfg_retry_arb` |
| `i_cfg_nack_go` | input | 1 | static | CLK-CORE | Workbook | Settings | u_csr `o_i2c_ctrl_cfg_nack_go` |
| `i_cmd_code` | input | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC | u_host |
| `i_tx_code` | input | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC | u_host |
| `o_rx_code` | output | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC | u_host |
| `o_resp_code` | output | 8 | data, valid with their word | CLK-CORE | 0 | Queue CRC | u_host |
| `i_que_clr` | input | 4 | pulse, 1 cycle each | CLK-CORE | 0 | Sets the sequence count to 0 | u_host `o_que_clr` |
| `o_ev_que_crc` | output | 1 | pulse, 1 cycle | CLK-CORE | 0 | Wrong CRC of a command or transmit word | u_sfty_mon `i_ev` |
| `o_ev_que_id` | output | 3 | data, valid with ev_que_crc | CLK-CORE | 0 | Queue number | u_sfty_mon `i_que_id` |
| `i_sfty_stop` | input | 1 | pulse, 1 cycle | CLK-CORE | 0 | Watchdog: end the running operation | u_sfty_mon `o_sfty_stop` |
| `i_inj_fsm` | input | 1 | level | CLK-CORE | 0 | Forces an unused state code once | u_sfty_mon `o_inj` |
| `o_cmd_active` | output | 1 | level | CLK-CORE | 0 | A command runs; the engine waits for a queue | u_sfty_mon |
| `o_que_wait` | output | 1 | level | CLK-CORE | 0 | A command runs; the engine waits for a queue | u_sfty_mon |

The names, the directions and the number of the ports agree with the RTL file of 2026-12-26. Ports of one group have the function text of the group.

### 5.2 Interface groups and protocol

| Group | Ports | Active side | Protocol |
|---|---|---|---|
| CMDI, Commands | `i_cmd_valid`, `i_cmd_data`, `o_cmd_ready` | Peer | Valid and ready |
| ACT, Actions and settings | `i_act_*`, `i_inj_*`, `i_cfg_*` | Peer | A request stays 1 until its done pulse; settings are quasi-static |
| RESPO, Responses, events | `o_resp_valid`, `o_resp_data`, `i_resp_ready`, `o_ev_*` | This module | Valid and ready; events are one-cycle pulses |
| DATA, Data queues | `i_tx_valid`, `i_tx_data`, `o_tx_ready`, `o_rx_valid`, `o_rx_data`, `i_rx_ready` | This module | Valid and ready |
| BITRQ, Bit requests | `o_bit_valid`, `o_bit_op`, `o_bit_data`, `o_bit_hs`, `i_bit_ready`, `i_bit_done`, `i_bit_rdata`, `i_bit_err` | This module | Valid and ready, one operation at a time. A missing valid holds SCL low inside a frame |
| SFTY, Safety signals | `i_cmd_code`, `i_tx_code`, `o_rx_code`, `o_resp_code`, `i_que_clr`, `o_ev_que_crc`, `o_ev_que_id`, `i_sfty_stop`, `i_inj_fsm`, `o_cmd_active`, `o_que_wait` | Both | Codes are valid with their word; the other signals are pulses or levels |

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| `PARA_EN_CTRL` | 1 | 0, 1 | m_i2c_ctrl_cmd, m_i2c_ctrl_bit and four queues |
| `PARA_EN_HS` | 1 | 0, 1 | Controller code, second timing set |
| `PARA_EN_UFM` | 1 | 0, 1 | Push-pull output values |
| `PARA_ASIL_TARGET` | 0 | 0, 1, 2 | 1 and 2 add the queue CRC, four sequence counters and one cycle before a command is taken |

The port list does not change with a parameter. Ports of a removed function are tied to 0.

## 7. FSMs

### 7.1 Command engine

Runs one command after the other as frames on the bus and writes one response for each command. Clock CLK-CORE. The transition priorities are in TOP section 10.1.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_CMD_IDLE | Waits for a command or a recovery request | `o_ctrl_busy` = 0 | LOAD: `i_cmd_valid && w_run`<br>RECOV: `w_recover_req` |
| ENUM_ST_CMD_LOAD | Takes the command, checks it and loads the byte counter | `o_cmd_ready` for one clock | IDLE: `!i_cmd_valid` (cleared)<br>START: `i_cmd_valid && w_cmd_legal`<br>RESP: `i_cmd_valid && !w_cmd_legal` |
| ENUM_ST_CMD_START | Asks for a START or a repeated START | START request to the bit engine | CODE: `i_bit_done && w_need_code`<br>ADDR: `i_bit_done && !w_need_code` |
| ENUM_ST_CMD_CODE | Sends the byte and expects no acknowledge, then asks for a repeated START | Byte bits; High-speed timing is selected after the ninth bit | START: `w_byte_done` |
| ENUM_ST_CMD_ADDR | Sends one or two address bytes and samples the acknowledge | Address bits, arbitration check | WRITE: `w_byte_done && w_ack && !reg_rnw && (reg_len != 0)`<br>READ: `w_byte_done && w_ack && reg_rnw && (reg_len != 0)`<br>STOP: `w_byte_done && (!w_ack \|\| (reg_len == 0))` |
| ENUM_ST_CMD_WRITE | Sends data bytes; holds SCL low while the transmit queue is empty | `o_tx_ready` once for each word | PEC: `w_byte_done && (w_last \|\| !w_ack)` |
| ENUM_ST_CMD_READ | Receives data bytes; holds SCL low while the receive queue is full | `o_rx_valid` once for each word | PEC: `w_byte_done && w_last` |
| ENUM_ST_CMD_PEC | Sends the checksum, or receives and compares it. Passes on at once when the command has no checksum or a byte was refused | Checksum bits | STOP: `w_byte_done \|\| !w_pec_run` |
| ENUM_ST_CMD_STOP | Asks for a STOP and waits until it is on the bus | STOP request | RESP: `i_bit_done && !w_retry`<br>START: `i_bit_done && w_retry` |
| ENUM_ST_CMD_RESP | Writes one response when the queue has space | `o_resp_valid` | IDLE: `i_resp_ready && (!w_err \|\| w_nack_go)`<br>HALT: `i_resp_ready && w_err && !w_nack_go` |
| ENUM_ST_CMD_HALT | Keeps all other commands in the queue until software resumes | `i2c_ctrl_sts.halted` = 1 | IDLE: `w_resume`<br>RECOV: `w_recover_req` |
| ENUM_ST_CMD_RECOV | Sends clock pulses or the long low, then a STOP | Pulse requests; events `rec_done` or `rec_fail` | IDLE: `w_recover_done` |

From any state to ENUM_ST_CMD_RESP: `w_bus_err`. Arbitration lost without a retry, or a time-out. The bit engine has already released both lines.

![FSM state diagram: Command engine](figures/i2c_fsm_cmd.svg)

```json
{
  "page_name": "FSM_CMD",
  "out_name": "i2c_fsm_cmd.drawio",
  "function": "Command engine",
  "initial": "ENUM_ST_CMD_IDLE",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_CMD_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_LOAD",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_START",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_CODE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_ADDR",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_WRITE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_READ",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_PEC",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_STOP",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_RESP",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_HALT",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_CMD_RECOV",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_CMD_IDLE",
      "dst": "ENUM_ST_CMD_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_START",
      "dst": "ENUM_ST_CMD_START",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_CODE",
      "dst": "ENUM_ST_CMD_CODE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_ADDR",
      "dst": "ENUM_ST_CMD_ADDR",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_WRITE",
      "dst": "ENUM_ST_CMD_WRITE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_READ",
      "dst": "ENUM_ST_CMD_READ",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_PEC",
      "dst": "ENUM_ST_CMD_PEC",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_STOP",
      "dst": "ENUM_ST_CMD_STOP",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_RESP",
      "dst": "ENUM_ST_CMD_RESP",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_HALT",
      "dst": "ENUM_ST_CMD_HALT",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_RECOV",
      "dst": "ENUM_ST_CMD_RECOV",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_IDLE",
      "dst": "ENUM_ST_CMD_LOAD",
      "label": "command ready",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_IDLE",
      "dst": "ENUM_ST_CMD_RECOV",
      "label": "recovery",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_LOAD",
      "dst": "ENUM_ST_CMD_START",
      "label": "legal",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_LOAD",
      "dst": "ENUM_ST_CMD_RESP",
      "label": "not legal",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_START",
      "dst": "ENUM_ST_CMD_CODE",
      "label": "prefix byte",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_START",
      "dst": "ENUM_ST_CMD_ADDR",
      "label": "START sent",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_CODE",
      "dst": "ENUM_ST_CMD_START",
      "label": "prefix sent",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_CMD_ADDR",
      "dst": "ENUM_ST_CMD_WRITE",
      "label": "write",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_ADDR",
      "dst": "ENUM_ST_CMD_READ",
      "label": "read",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_ADDR",
      "dst": "ENUM_ST_CMD_STOP",
      "label": "refused or empty",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_WRITE",
      "dst": "ENUM_ST_CMD_PEC",
      "label": "write data over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_READ",
      "dst": "ENUM_ST_CMD_PEC",
      "label": "read data over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_PEC",
      "dst": "ENUM_ST_CMD_STOP",
      "label": "checksum done",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_STOP",
      "dst": "ENUM_ST_CMD_RESP",
      "label": "bus released",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_STOP",
      "dst": "ENUM_ST_CMD_START",
      "label": "retry",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_RESP",
      "dst": "ENUM_ST_CMD_IDLE",
      "label": "stored",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_RESP",
      "dst": "ENUM_ST_CMD_HALT",
      "label": "error stored",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_HALT",
      "dst": "ENUM_ST_CMD_IDLE",
      "label": "resume",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_HALT",
      "dst": "ENUM_ST_CMD_RECOV",
      "label": "recovery",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_CMD_RECOV",
      "dst": "ENUM_ST_CMD_IDLE",
      "label": "recovery done",
      "route_type": "curved"
    }
  ],
  "condition_aliases": [
    {
      "label": "command ready",
      "expression": "i_cmd_valid && w_run"
    },
    {
      "label": "recovery",
      "expression": "w_recover_req"
    },
    {
      "label": "legal",
      "expression": "w_cmd_legal"
    },
    {
      "label": "not legal",
      "expression": "!w_cmd_legal"
    },
    {
      "label": "prefix byte",
      "expression": "i_bit_done && w_need_code"
    },
    {
      "label": "START sent",
      "expression": "i_bit_done && !w_need_code"
    },
    {
      "label": "prefix sent",
      "expression": "w_byte_done"
    },
    {
      "label": "write",
      "expression": "w_byte_done && w_ack && !reg_rnw && (reg_len != 0)"
    },
    {
      "label": "read",
      "expression": "w_byte_done && w_ack && reg_rnw && (reg_len != 0)"
    },
    {
      "label": "refused or empty",
      "expression": "w_byte_done && (!w_ack || (reg_len == 0))"
    },
    {
      "label": "write data over",
      "expression": "w_byte_done && (w_last || !w_ack)"
    },
    {
      "label": "read data over",
      "expression": "w_byte_done && w_last"
    },
    {
      "label": "checksum done",
      "expression": "w_byte_done || !w_pec_run"
    },
    {
      "label": "bus released",
      "expression": "i_bit_done && !w_retry"
    },
    {
      "label": "retry",
      "expression": "i_bit_done && w_retry"
    },
    {
      "label": "stored",
      "expression": "i_resp_ready && (!w_err || w_nack_go)"
    },
    {
      "label": "error stored",
      "expression": "i_resp_ready && w_err && !w_nack_go"
    },
    {
      "label": "resume",
      "expression": "w_resume"
    },
    {
      "label": "recovery done",
      "expression": "w_recover_done"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_CMD_IDLE": [
        900,
        630
      ],
      "ENUM_ST_CMD_LOAD": [
        1406,
        630
      ],
      "ENUM_ST_CMD_START": [
        1912,
        630
      ],
      "ENUM_ST_CMD_CODE": [
        1912,
        234
      ],
      "ENUM_ST_CMD_ADDR": [
        2464,
        630
      ],
      "ENUM_ST_CMD_WRITE": [
        2970,
        333
      ],
      "ENUM_ST_CMD_READ": [
        2970,
        762
      ],
      "ENUM_ST_CMD_PEC": [
        3476,
        564
      ],
      "ENUM_ST_CMD_STOP": [
        2464,
        1422
      ],
      "ENUM_ST_CMD_RESP": [
        1406,
        1422
      ],
      "ENUM_ST_CMD_HALT": [
        900,
        1488
      ],
      "ENUM_ST_CMD_RECOV": [
        393,
        1257
      ]
    }
  },
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_CMD_RESP",
      "expression": "w_bus_err",
      "note": "Arbitration lost without a retry, or a time-out. The bit engine has already released both lines."
    }
  ]
}
```

*Figure 7-1. FSM state diagram: Command engine. Source: `figures/i2c_fsm_cmd.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*

## 8. Waveforms

Figures with a WF number belong to the TOP specification.

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01 | success: a command is loaded and the START is asked for | i_clk_core, i_cmd_valid, o_cmd_ready, state, o_bit_valid, o_bit_op, i_bit_ready, i_bit_done | [MWF-01](figures/i2c_ctrl_cmd_wf_load.svg) |
| MWF-02 | MFN-02 | error: a read command in Ultra Fast-mode is refused | i_clk_core, i_cmd_valid, o_cmd_ready, state, o_resp_valid, err field, resume | [MWF-02](figures/i2c_ctrl_cmd_wf_refuse.svg) |
| WF-002 | MFN-01 | TOP section 10.3: 7-bit write of two bytes, with STOP | frame, SDA driver, command engine, o_cmd_ready, o_tx_ready, o_resp_valid, o_int_ctrl | [WF-002](../figures/i2c_wf_write.svg) |
| WF-003 | MFN-01 | TOP section 10.3: EEPROM read with two commands and one repeated START | frame, SDA driver, command, o_tx_ready, o_rx_valid, response | [WF-003](../figures/i2c_wf_write_read.svg) |
| WF-004 | MFN-01 | TOP section 10.3: 10-bit read of address 0x2A5 | frame, SDA driver, command engine, direction bit | [WF-004](../figures/i2c_wf_read_10bit.svg) |
| WF-005 | MFN-03 | TOP section 10.3: address not acknowledged, one retry, then an error | frame, SDA driver, command engine, retries left, o_resp_valid, err field, halted | [WF-005](../figures/i2c_wf_addr_nack.svg) |
| WF-008 | MFN-03 | TOP section 10.3: arbitration lost in the address, then a retry | phase, SCL, SDA, w_ctrl_sda, its SDA, bit engine, arb_lost event | [WF-008](../figures/i2c_wf_arb_lost.svg) |
| WF-011 | MFN-06 | TOP section 10.3: bus recovery with up to nine clock pulses | phase, SCL, SDA, w_ctrl_sda, pulse, recover, rec_done event | [WF-011](../figures/i2c_wf_recovery.svg) |
| WF-012 | MFN-04 | TOP section 10.3: change to High-speed mode | frame, SDA driver, SCL timing, o_pad_scl_cs_en, o_pad_drv_sel, o_pad_flt_sel | [WF-012](../figures/i2c_wf_hs_entry.svg) |
| WF-014 | MFN-05 | TOP section 10.3: SMBus Write Byte with checksum | frame, SDA driver, command engine, checksum over, o_resp_valid | [WF-014](../figures/i2c_wf_smbus_pec_write.svg) |
| WF-015 | MFN-05 | TOP section 10.3: SMBus read with a wrong checksum | frame, SDA driver, calculated, received, o_resp_valid, err field, resp_err event | [WF-015](../figures/i2c_wf_pec_error.svg) |
| WF-028 | MFN-06 | TOP section 10.3: corner: SCL is held low during a bus recovery | phase, SCL, SDA, w_ctrl_scl, pulse, low timer, command engine, low_to event, rec_fail event | [WF-028](../figures/i2c_wf_recovery_timeout.svg) |

![MWF-01: a command is loaded and the START is asked for](figures/i2c_ctrl_cmd_wf_load.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p.....|....."
   }
  ],
  [
   "Queue",
   {
    "name": "i_cmd_valid",
    "wave": "01.0..|....."
   },
   {
    "name": "o_cmd_ready",
    "wave": "0.10..|....."
   }
  ],
  [
   "Engine",
   {
    "name": "state",
    "wave": "=.==..|.=...",
    "data": [
     "IDLE",
     "LOAD",
     "START",
     "ADDR"
    ]
   }
  ],
  [
   "Bit request",
   {
    "name": "o_bit_valid",
    "wave": "0...10|..1.0"
   },
   {
    "name": "o_bit_op",
    "wave": "x...=x|..=.x",
    "data": [
     "START",
     "bit"
    ]
   },
   {
    "name": "i_bit_ready",
    "wave": "1....0|.1..0"
   },
   {
    "name": "i_bit_done",
    "wave": "0.....|10..."
   }
  ]
 ],
 "head": {
  "text": "MWF-01: a command is loaded and the START is asked for"
 },
 "foot": {
  "text": "One cell is one clock cycle."
 },
 "config": {
  "hscale": 1
 }
}
```

![MWF-02: a read command in Ultra Fast-mode is refused](figures/i2c_ctrl_cmd_wf_refuse.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p......|..."
   }
  ],
  [
   "Queue",
   {
    "name": "i_cmd_valid",
    "wave": "01.0...|..."
   },
   {
    "name": "o_cmd_ready",
    "wave": "0.10...|..."
   }
  ],
  [
   "Engine",
   {
    "name": "state",
    "wave": "=.==.=.|.=.",
    "data": [
     "IDLE",
     "LOAD",
     "RESP",
     "HALT",
     "IDLE"
    ]
   }
  ],
  [
   "Response",
   {
    "name": "o_resp_valid",
    "wave": "0...10.|..."
   },
   {
    "name": "err field",
    "wave": "x...=x.|...",
    "data": [
     "0x8"
    ]
   }
  ],
  [
   "Register",
   {
    "name": "resume",
    "wave": "0......|10."
   }
  ]
 ],
 "head": {
  "text": "MWF-02: a read command in Ultra Fast-mode is refused"
 },
 "foot": {
  "text": "One cell is one clock cycle. Nothing is sent. Software writes resume later."
 },
 "config": {
  "hscale": 1
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `i2c_config.ctrl_en`, `i2c_config.speed`, `i2c_config.start_byte` | as in the workbook | Enable and mode |
| `i2c_ctrl_cfg` | rw | Repeats, High-speed code |
| `i2c_ctrl_act` | rwi | Abort, resume, recovery |
| `i2c_ctrl_sts.cmd_state`, `i2c_ctrl_sts.halted` | ro | State |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-CORE | 600 MHz | 15 gates | Byte counter and state to the next state: about 11 levels (16-bit zero flag is registered, 5-input conditions, state decode), counted from the structure | Within target |

Area and power estimate: about 210 flops, at the default parameters. Flops hold their value when their block is idle. The measured gate depth is in TOP section 13.2.

## 11. Reset, errors and corner cases

- A command without STOP keeps SCL low until the next command comes.
- `len` = 0 with a read direction sends the address and a STOP without a data byte.
- The last byte of a read command is not acknowledged, also when the next command goes on with a repeated START.
- Abort in a wait for a queue ends the wait at once; abort in a byte waits for the end of the byte.
- A block count is checked before its acknowledge, so a wrong count is refused.
- The disable of the role is delayed until the frame has ended.
- A START of the target role of this IP does not affect this module.

**Behavior fixed while the RTL was written (TOP DEC-019):**

- **Illegal command after an open frame.** The frame ends with a STOP, then the error is reported.
- **Bus error without an active command.** The engine halts and sends no response.
- **Repeats.** Only the first command of a frame is repeated, and only when no data byte has moved.
- **Recovery.** It needs `ctrl_en` = 1, sends at least one pulse and a STOP, and checks the lines about 3 us later. After a failure, or when it started from the halt, the engine is in the halt.
- **Abort.** At a received byte the engine answers with NACK. A receive word that was not stored is not counted.
- **Clear in the cycle of a load.** A command or a transmit word that its queue clears in this cycle is not taken: LOAD goes back to IDLE, and a write waits for the next word.
- **10-bit read.** Every read sends the full write address, then a repeated START and the read byte.
- **START byte.** It comes before the High-speed code.
- **Command number.** It is 0 again after the controller role was off.

**Safety build:**

- A command or transmit word is taken only after the registered result of its CRC check. A wrong word is handled like a parity error: error 0xB, STOP, halt.
- `i_sfty_stop` acts like a low time-out in every state except IDLE and HALT, and the response has error 0xC. A response that waits for space in its queue is dropped.
- The injection of a state error is accepted only in IDLE. The engine returns to IDLE in the next cycle and gives `o_fsm_err`.

## 12. Verification notes

| Item | Method | Check |
|---|---|---|
| MFN-01 | Simulation: TEST-001 | Command at the queue head: frame and one response |
| MFN-02 | Simulation: TEST-007 | Command is not legal: response 0x8, nothing sent |
| MFN-03 | Simulation: TEST-004, TEST-005 | Address refused or loss, repeats left: STOP or bus free, then START again |
| MFN-04 | Simulation: TEST-006 | `hs` = 1 at the first command of a frame: code, repeated START |
| MFN-05 | Simulation: TEST-011 | `pec` = 1: byte sent or compared |
| MFN-06 | Simulation: TEST-016 | `recover` or `rec_low`: `rec_done` or `rec_fail` |
| Corner cases of section 11 | Simulation, assertions | Each statement holds |

The test IDs are in TOP section 15.2. The results are in `verification/docs/dv_spec.md`.

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Logic depth and area are estimates; confirm them by synthesis when a library is chosen | IP owner | Open |

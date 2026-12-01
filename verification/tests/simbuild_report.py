#!/usr/bin/env python3
"""Assemble rtl_ip_report.md for the I2C IP (analysis sections 1 to 7 and plan section 8).

Purpose: combine tool output (scan.json, mermaid.md, baseline_regs.json, regs.json) with hand-written analysis.
Usage:   python build_report.py OUT.md
Exit:    0 ok.
"""
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ports_info  # noqa: E402

W = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1]
scan = json.load(open(W + r'\scan.json', encoding='utf-8'))
base = json.load(open(W + r'\baseline_regs.json', encoding='utf-8'))
mod = json.load(open(W + r'\regs.json', encoding='utf-8'))
mer = open(W + r'\mermaid.md', encoding='utf-8-sig').read()
LOGICAL = r'C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C\logical'


def code_lines(path):
    n = 0
    incom = False
    for ln in open(path, encoding='utf-8', errors='replace'):
        t = ln.strip()
        if incom:
            if '*/' in t:
                incom = False
            continue
        if not t or t.startswith('//'):
            continue
        if t.startswith('/*'):
            if '*/' not in t:
                incom = True
            continue
        n += 1
    return n


files = sorted(f for f in os.listdir(LOGICAL) if f.endswith('.sv'))
tot = {f: code_lines(os.path.join(LOGICAL, f)) for f in files}
BASE_LINES = sum(tot.values())

# ---------- tables from the scan
import subprocess
_PY = sys.executable
_SK = os.path.join(os.path.expanduser('~'), '.claude', 'skills', 'vlsit-rtl-spec-change-implementer', 'scripts', 'vlsit_rtl_ip_scan.py')
_tab = subprocess.run([_PY, _SK, 'tables', os.path.join(W, 'scan.json')], capture_output=True, text=True, encoding='utf-8').stdout
_h = _tab.split('### Hierarchy (top-down)')[1].split('### Instance totals under the top')[0].strip()
_t = _tab.split('### Instance totals under the top')[1].split('### Module interfaces')[0].strip()
hier = [_h]
totals = [_t]

ports_md = []
order = ['m_legacy_i2c_wrap', 'apb_i2c', 'i2c_input_filter', 'i2c_master_byte_ctrl', 'i2c_master_bit_ctrl', 'i2c_slave_ctrl', 'i2c_ufm_ctrl', 'm_legacy_i2c_dma_cdc', 'm_legacy_i2c_dma_cdc_channel', 'm_legacy_i2c_misc']
for i, mname in enumerate(order, 1):
    m = scan['modules'][mname]
    info = ports_info.INFO[mname]
    ports_md.append('### 5.%d `%s`\n' % (i, mname))
    ports_md.append('| Port | Direction | Width | Clock / reset domain | Kind (level / pulse / bus) | Standard or custom protocol | Function | Evidence |')
    ports_md.append('|---|---|---|---|---|---|---|---|')
    for p in m['ports']:
        e = info.get(p['name'])
        if e is None:
            e = ('clk', 'unknown', 'custom', 'inference: no description written')
        ports_md.append('| `%s` | %s | %s | %s | %s | %s | %s | `%s:%s` |' % (p['name'], p['dir'], p['width'] or '1', e[0], e[1], e[2], e[3], m['file'], p['line']))
    if m['params']:
        ports_md.append('\nParameters: ' + '; '.join('`%s` = `%s` (%s)' % (q['name'], q['default'], q['kind']) for q in m['params']) + '. The FSM state encodings and DMA states are localparams and set no instance count.\n')
    else:
        ports_md.append('\nParameters: none.\n')

# ---------- CSR table
EVID = {'i2c_pre': 'apb_i2c.sv:249-250,327-328', 'i2c_ctrl': 'apb_i2c.sv:251-255,329-330,506-509', 'i2c_rx': 'apb_i2c.sv:331-340,394-395,422', 'i2c_status': 'apb_i2c.sv:341-342,845-850',
        'i2c_tx': 'apb_i2c.sv:256-257,343-344,415', 'i2c_cmd': 'apb_i2c.sv:297-322,383-388', 'i2c_tlow': 'apb_i2c.sv:258-259', 'i2c_thigh': 'apb_i2c.sv:260-261', 'i2c_thd_sta': 'apb_i2c.sv:262-263',
        'i2c_tsu_sta': 'apb_i2c.sv:264-265', 'i2c_thd_dat': 'apb_i2c.sv:266-267', 'i2c_tsu_sto': 'apb_i2c.sv:268-269', 'i2c_tbuf': 'apb_i2c.sv:270-271', 'i2c_tsp': 'apb_i2c.sv:272-273',
        'i2c_slave_addr': 'apb_i2c.sv:274-275', 'i2c_slave_ctrl': 'apb_i2c.sv:276-277,510-514', 'i2c_slave_status': 'apb_i2c.sv:775-811', 'i2c_tx_fifo_ctrl': 'apb_i2c.sv:278-282,399-400',
        'i2c_rx_fifo_ctrl': 'apb_i2c.sv:283-287,401-402', 'i2c_fifo_status': 'apb_i2c.sv:487-499', 'i2c_clks': 'apb_i2c.sv:218-224,375-376', 'i2c_burst': 'new (section 8)'}
csr = ['| Offset | Register | Field | Bits | Access | Reset | Function | Evidence |', '|---|---|---|---|---|---|---|---|']
for r in base['registers']:
    for fl in r['fields']:
        if fl['name'] == 'reserved':
            continue
        fn = fl['description'].split('\n')[0]
        csr.append('| %s | `%s` | `%s` | %s | %s | %s | %s | `%s` |' % (r['offset'], r['name'], fl['name'], fl['bits'], fl['type'], fl['reset'], fn, EVID[r['name']]))

# ---------- software sequence
seq = [
    '| Step | Action | Register / offset | Value | Wait or condition | Purpose | Evidence |', '|---|---|---|---|---|---|---|',
    '| 1 | write | `i2c_pre` (0x00) | prescale, SCL = clock / (4 x (value + 1)) (inference) | none | Legacy bit timing; skip when `timing_en` is used | `apb_i2c.sv:249` |',
    '| 2 | write | `i2c_tlow` .. `i2c_tsp` (0x18-0x34) | timing counts, cycles minus one | none | Only for programmable timing mode | `apb_i2c.sv:258-273` |',
    '| 3 | write | `i2c_ctrl` (0x04) | 0xC0 (EN, IEN), plus 0x20 for `timing_en` | none | Enable the core and the interrupt; `ufm` (bit 4) may be set only while EN = 0 | `apb_i2c.sv:251-255` |',
    '| 4 | write (optional) | `i2c_tx_fifo_ctrl` (0x44), `i2c_rx_fifo_ctrl` (0x48) | EN = 1, watermark, DMA | none | Select the 8-byte FIFOs | `apb_i2c.sv:278-287` |',
    '| 5 | write (slave only) | `i2c_slave_addr` (0x38), `i2c_slave_ctrl` (0x3C) | own address, EN | none | Enable the slave controller | `apb_i2c.sv:274-277` |',
    '| 6 | write | `i2c_tx` (0x10) | address byte (address << 1, bit 0 = R/W) | none | First byte of a master transfer | `apb_i2c.sv:256` |',
    '| 7 | write | `i2c_cmd` (0x14) | 0x90 (STA, WR) | wait irq or `tip` = 0 in `i2c_status` (0x0C) | START and address byte | `apb_i2c.sv:301-312` |',
    '| 8 | read | `i2c_status` (0x0C) | bit 7 `rxack` must be 0 | none | Check the address acknowledge | `apb_i2c.sv:845` |',
    '| 9 | per data byte: write `i2c_tx`, write `i2c_cmd` | 0x10, 0x14 | byte; 0x11 (WR + IACK), 0x51 for the last byte (WR, STO, IACK) | wait irq or `tip` = 0 after **every** byte | One command per byte; the command bits clear at completion | `apb_i2c.sv:316-321` |',
    '| 10 | read transfer: write `i2c_cmd`; read `i2c_rx` (0x08) | 0x14, 0x08 | 0x21 (RD + IACK), 0x69 for the last byte (RD, STO, ACK = NACK, IACK) | wait irq per byte | One command per received byte; `ack` = 1 means NACK | `apb_i2c.sv:383-388` |',
]

# ---------- builder
def sec(title):
    return '\n## %s\n' % title


R = []
R.append('# RTL IP Report — I2C controller (`m_legacy_i2c_wrap`) — automatic multi-byte burst, NACK status and corrective items — plan version 2\n')
R.append('Status: Awaiting user sign-off\n')

R.append(sec('1. Inputs and scope'))
R.append('| Item | Value |\n|---|---|')
R.append('| RTL directories | `%s`; 10 RTL files analyzed (`apb_i2c.sv`, `i2c_input_filter.sv`, `i2c_master_bit_ctrl.sv`, `i2c_master_byte_ctrl.sv`, `i2c_slave_ctrl.sv`, `i2c_ufm_ctrl.sv`, `m_legacy_i2c_dma_cdc.sv`, `m_legacy_i2c_misc.sv`, `m_legacy_i2c_wrap.sv`, `i2c_master_defines.sv`), 10 modules. The sub-folder `emacs\\` is out of scope at the user\'s instruction (2026-11-18). |' % LOGICAL)
R.append('| Top module | `m_legacy_i2c_wrap` (confirmed by the user, 2026-11-18; candidates found: `m_legacy_i2c_wrap`) |')
R.append('| Specification | Not supplied: behavior derived from the RTL; comparison with a written old specification was unavailable |')
R.append('| CSR workbook | Not supplied: register map derived from the RTL (`apb_i2c.sv`) |')
R.append('| Requirement source | User prompt of 2026-11-18: (1) analyze whether the design needs a command-enable write after every byte and remove that need so the IP behaves like a commercial I2C controller; (2) propose further simple, useful features of commercial I2C controllers; follow-up of 2026-11-18: study how commercial MCU I2C controllers transfer, and list the bug fixes and design updates for review |')
R.append('| Task-start snapshot | `C:\\HQuan\\002_LEGACY\\003_LEGACY_IPDesign\\015_I2C\\work\\snapshot_baseline` (11 files copied by `vlsit_rtl_change_metrics.py snapshot`, which includes `emacs\\m_legacy_i2c_wrap.sv`) |')
R.append('| Tools available | Python 3.12 (`C:\\Users\\PC\\AppData\\Local\\Programs\\Python\\Python312\\python.exe`). Lint and simulation tools are detected at step 9 after approval (RSC-022 forbids running executable checks now) |')
R.append('| Analysis limits | Text-level scan; compiler directives and generate blocks are not elaborated (no generate block exists); no simulation was run; the scan was repeated on a copy of the ten main-directory files because the `emacs\\` copy of the wrapper would otherwise replace the real one |')
R.append('| Pre-existing working-tree changes | The folder is not under git. The evolution-history comments of `apb_i2c.sv` (versions 0.1 to 0.3, dated 2026-10-28 to 2026-11-03) show earlier edits; they are part of the baseline |')
R.append('| Baseline RTL code lines | %d (nonblank, non-comment, ten `.sv` files; `%s`) |' % (BASE_LINES, ', '.join('%s %d' % (k, v) for k, v in tot.items())))

R.append(sec('2. Hierarchy (top-down)'))
R.append('Output of `vlsit_rtl_ip_scan.py tables` (confirmed in the source; no parameter sets an instance count and the design has no generate block).\n')
R.append('\n'.join(hier))
R.append('\n' + '\n'.join(totals))
R.append('\nUnresolved or unreachable modules: none (0 unresolved instances; `m_legacy_i2c_dma_cdc_channel` is defined in `m_legacy_i2c_dma_cdc.sv` and instantiated twice).')

R.append(sec('3. Block diagrams'))
R.append('Each diagram shows the children of one module. Mermaid is in this report; the draw.io file is linked in 3.4.\n')
parts = re.split(r'(?m)^(?=#### )', mer)
for ptxt in parts:
    ptxt = ptxt.strip()
    if not ptxt:
        continue
    head = ptxt.split('\n', 1)[0]
    if head.startswith('#### TOP'):
        R.append('### 3.1 TOP block diagram: `m_legacy_i2c_wrap`\n' + ptxt.split('\n', 1)[1] + '\n')
    elif head.startswith('#### Level 1'):
        if 'apb_i2c' in head and '3.2' not in ''.join(R):
            R.append('### 3.2 Level 1 block diagrams\n')
        R.append(ptxt + '\n')
    else:
        if '### 3.3' not in ''.join(R):
            R.append('### 3.3 Level 2 block diagrams\n')
        R.append(ptxt + '\n')
R.append('### 3.4 draw.io diagram\nNot produced yet: `vlsit-rtl-hierarchy-diagram` is installed; the file will be produced and linked here before the final response (open item, no RTL impact).\n')

R.append(sec('4. Functional analysis by instance'))
R.append('| Instance (path) | Module | Role in the IP | Receives from | Sends to | Behavior across the interface | Evidence |\n|---|---|---|---|---|---|---|')
rows = [
    ('`m_legacy_i2c_wrap`', '`m_legacy_i2c_wrap`', 'Integration wrapper that maps the APB, pad and DMA pins of the SoC onto the core', 'SoC: APB bus, pad inputs, DMA acknowledges, two clocks and resets', 'SoC: APB read data, interrupt, active-high pad enables, DMA requests', 'Single APB beat per access; DMA handshakes cross from the core clock to `i_i2c_dma_aclk` only in `u_legacy_i2c_dma_cdc`', '`m_legacy_i2c_wrap.sv:104-152`'),
    ('`u_apb_i2c`', '`apb_i2c`', 'Register file, command and status control, TX and RX FIFOs, DMA request state machines, pad multiplexer and interrupt; owns all four protocol engines', '`i_i2c_apb_*` (register access), `i_i2c_pad_scl/sda` (bus levels), `w_core_dma_*_clr` from `u_legacy_i2c_dma_cdc`', '`o_i2c_apb_prdata`, `o_i2c_int`, `o_i2c_pad_scl/sda`, `w_i2c_pad_*_oen_n` to `u_legacy_i2c_misc`, `w_core_dma_*_req` to `u_legacy_i2c_dma_cdc`', 'One clock domain (`HCLK`). The APB write that sets `r_cmd` starts the master; completion (`cmd_ack`) clears the command bits and sets the interrupt flag', '`apb_i2c.sv:44-870`'),
    ('`u_apb_i2c.input_filter`', '`i2c_input_filter`', 'Synchronizes and filters SCL and SDA for every protocol engine', '`scl_pad_i`, `sda_pad_i` (asynchronous), `r_pre`, `r_tsp`, `s_timing_en`, `s_core_en`', '`scl_filtered`, `sda_filtered` to `byte_controller` and `slave_controller`', 'Two-flop synchronizer, then a majority filter (legacy) or a TSP stable-time filter. Adds latency of two clocks plus the filter period to every bus observation; the UFm controller does not use it', '`apb_i2c.sv:663-675`, `i2c_input_filter.sv:36-113`'),
    ('`u_apb_i2c.byte_controller`', '`i2c_master_byte_ctrl`', 'Byte-level master FSM: START, 8 data bits, acknowledge slot, STOP', '`sta`, `sto`, `rd`, `wr`, `ack` (bits of `r_cmd`), `tx_data_path`, timing registers', '`master_done` (`cmd_ack`) to the done logic of `apb_i2c`; `s_master_rx` (shift register), `s_irxack`, `master_busy`, `master_al`', 'Command-level handshake: the commands are held levels; `go = (read | write | stop) & ~cmd_ack` starts one command, `cmd_ack` pulses once at the end, and the FSM waits in `ST_IDLE` for the next command', '`apb_i2c.sv:678-709`, `i2c_master_byte_ctrl.sv:181,219-343`'),
    ('`u_apb_i2c.byte_controller.bit_controller`', '`i2c_master_bit_ctrl`', 'Bit-level master FSM that drives SCL and SDA, detects START and STOP, clock stretching and arbitration', 'Bit commands (`cmd`) and `din` from the byte controller, filtered bus levels, timing counts', '`cmd_ack` (bit command done), `dout`, `busy`, `al`, `scl_oen`, `sda_oen`', 'Each bit command takes four states; after a write, read or START the FSM returns to idle with **SCL driven low** until the next command arrives (`wr_d`, `rd_d`, `start_e` set `scl_oen = 0`)', '`i2c_master_bit_ctrl.sv:441-595`'),
    ('`u_apb_i2c.ufm_controller`', '`i2c_ufm_ctrl`', 'Separate push-pull write-only controller for Ultra Fast-mode', '`sta`, `sto`, `wr`, `tx_data_path`, timing registers; enabled by `s_ufm_mode`', '`ufm_done`, `ufm_busy`, `ufm_scl_o`, `ufm_sda_o`', 'Same command-level handshake as the byte controller (command held until `cmd_done`); drives SCL and SDA directly with no input filter and no acknowledge sampling', '`apb_i2c.sv:713-732`, `i2c_ufm_ctrl.sv:99-183`'),
    ('`u_apb_i2c.slave_controller`', '`i2c_slave_ctrl`', 'Slave FSM: address match (7-bit, 10-bit, general call), receive, transmit, optional clock stretching', '`scl_filtered`, `sda_filtered`, slave configuration bits, `tx_data_path`, `slave_tx_data_valid`, `slave_rx_pending`', '`s_slave_rx` and event pulses (`rx_valid`, `tx_done`, `stop`, `master_nack`, `tx_load`, `stretch`), `slave_scl_oen`, `slave_sda_oen`', 'Event pulses set sticky `r_slave_status` bits and the interrupt flag; the slave is disabled while a local master owns the bus (`master_owner`)', '`apb_i2c.sv:737-765`, `i2c_slave_ctrl.sv:111-330`'),
    ('`u_legacy_i2c_dma_cdc`', '`m_legacy_i2c_dma_cdc`', 'Moves the two FIFO DMA requests to the DMA clock domain and the clear pulses back', '`w_core_dma_tx_req`, `w_core_dma_rx_req`, `i_i2c_dma_tx_clr`, `i_i2c_dma_rx_clr`', '`o_i2c_dma_tx_req`, `o_i2c_dma_rx_req`, `w_core_dma_tx_clr`, `w_core_dma_rx_clr`', 'Held request level, two-flop synchronizer into the DMA clock; clear travels as a toggle with an acknowledge round trip and is released only after the core lowered its request', '`m_legacy_i2c_wrap.sv:132-145`, `m_legacy_i2c_dma_cdc.sv:60-187`'),
    ('`u_legacy_i2c_dma_cdc.u_tx`, `u_legacy_i2c_dma_cdc.u_rx`', '`m_legacy_i2c_dma_cdc_channel`', 'One DMA request channel each (TX and RX)', 'Core request, DMA clear', 'Core clear pulse, DMA request', 'Four-state FSM `DMA_IDLE`, `DMA_REQ`, `DMA_WAIT_ACK`, `DMA_REARM`', '`m_legacy_i2c_dma_cdc.sv:36-56,60-187`'),
    ('`u_legacy_i2c_misc`', '`m_legacy_i2c_misc`', 'Converts the active-low core pad enables to the active-high enables of the pad cell', '`w_i2c_pad_scl_oen_n`, `w_i2c_pad_sda_oen_n`', '`o_i2c_pad_scl_oe`, `o_i2c_pad_sda_oe`', 'Combinational inversion only', '`m_legacy_i2c_misc.sv:29-30`'),
]
for r in rows:
    R.append('| ' + ' | '.join(r) + ' |')
R.append('\nDesign facts that the source proves and that matter for the requested change:\n')
R.append('1. **The master takes exactly one command per APB write.** `r_cmd[7:4]` (STA, STO, RD, WR) are loaded by the CMD write (`apb_i2c.sv:301-312`) and cleared in the cycle after `s_done` or `i2c_al` (`apb_i2c.sv:316-321`).')
R.append('2. **The byte controller needs a held command level to start.** `go = (read | write | stop) & ~cmd_ack` (`i2c_master_byte_ctrl.sv:181`); after a write or read byte the FSM goes to `ST_IDLE` with `cmd_ack` for one cycle (`i2c_master_byte_ctrl.sv:308-325`) and does nothing until `r_cmd` is written again.')
R.append('3. **SCL is held low between bytes.** After the acknowledge slot the bit controller sets `scl_oen = 0` (`i2c_master_bit_ctrl.sv:554-561,588-595`) and idles with `cmd = NOP`; the bus stalls, legally (master clock stretching), for the whole software latency.')
R.append('4. **The FIFOs and the DMA do not remove the per-byte command.** The TX FIFO pops at `s_done && wr` (`apb_i2c.sv:416-418`) and the RX FIFO pushes at `s_done && rd` (`apb_i2c.sv:419-421`), but nothing issues the next WR or RD. The DMA moves bytes through the TX and RX APB addresses only (`apb_i2c.sv:429-430`), so a DMA cannot drive a master transfer without a CPU write of CMD for every byte.')
R.append('5. **One interrupt per byte.** `irq_flag` is set at every `s_done` (`apb_i2c.sv:829-831`), and `rxack` holds only the last byte (`apb_i2c.sv:827`).')
R.append('6. **The acknowledge control is a sticky software bit.** `r_cmd[3]` is preserved across commands (`apb_i2c.sv:316-319`); software must set it to 1 for the last read byte (`i2c_master_byte_ctrl.sv:305`).')
R.append('\nCost estimate (illustrative arithmetic, not a measurement): a byte with its acknowledge occupies 9 SCL periods, 22.5 us at 400 kHz. If software needs `g` between the completion of a byte and the CMD write of the next one (interrupt latency, handler, one or two APB writes), the bus efficiency is 22.5 / (22.5 + g): 69 % for g = 10 us and 43 % for g = 30 us.')

R.append(sec('5. Module interfaces and signals'))
R.append('Domains: the core domain is `HCLK` of `apb_i2c` (`i_i2c_clk` of the wrapper, `clk` in the sub-modules); every sub-module of `apb_i2c` is synchronous to it; reset is asynchronous, active low, with no release synchronizer. Where a function is not proven by the source it is marked as inference.\n')
R.append('\n'.join(ports_md))

R.append(sec('6. CSR map'))
R.append('Source: derived from the RTL, `apb_i2c.sv:22-42` (offsets, `s_apb_addr = PADDR[6:2]` at line 212) and the write and read decoders (lines 226-380). The baseline register description is `work\\baseline_regs.json`; its CSR workbook is **not yet written**: `vlsit_csr_tool.py validate` rejects the map because rule R-067 of the specification skill requires a read-only version register at offset 0x0, while offset 0x0 of this IP is `i2c_pre` (a software contract, RSC-130). The decision is requested in 8.11. No other validation error remains (the five reported errors are all R-067).\n')
R.append('\n'.join(csr))
R.append('\nReserved bits: STATUS [4:2] read 0 (`apb_i2c.sv:848`); the CTRL bits [3:0] are stored and read back but used nowhere (`apb_i2c.sv:253-255`, no reader). PSLVERR is tied to 0 and PREADY to 1 (`apb_i2c.sv:867-868`): an access to an unmapped offset reads 0 and a write has no effect. The map has no version register.')

R.append(sec('7. Software sequence (basic configuration)'))
R.append('Derived from the RTL; every value is an inference of the decode in the cited lines.\n')
R.append('\n'.join(seq))

# ---------------- section 8
R.append(sec('8. Requirement and modification analysis'))
R.append('### 8.1 Requirement\n')
R.append('**Question of the user, answered from the source.** The design does require a write of the command bit for every byte. Evidence: facts 1 to 5 of section 4. With the TX and RX FIFOs and the DMA enabled the situation is the same, and SCL stays low between the bytes while software prepares the next command. A commercial controller removes the per-byte command (general knowledge, **not verified in this run**: a command or data FIFO whose entries carry the read/write, START and STOP flags in the style of the Synopsys DesignWare APB I2C; a byte count with automatic end in the style of the STMicroelectronics I2C NBYTES and AUTOEND fields; a TX FIFO with START and STOP flag bits in the style of the Xilinx AXI IIC).\n')
R.append('**Requested behavior (REQ-1).** After one command write the master shall transfer a programmed number of bytes without further command writes, take bytes from the TX FIFO or deliver them into the RX FIFO, acknowledge every read byte except the last, end with a STOP when requested, raise one interrupt at the end, and stall on an empty TX FIFO or a full RX FIFO instead of losing data.\n')
R.append('**Preserved behavior (REQ-2).** Every existing register, field, offset, access type and reset value stays; with the new register at its reset value the master, the slave, the UFm controller, the FIFOs and the DMA behave bit-exactly as in the baseline, and the legacy software sequence of section 7 is unchanged.\n')
R.append('**Additional simple features proposed by the analyst (REQ-3, REQ-4; each is optional at the gate).**\n')
R.append('| Item | Proposal | Why a commercial controller has it | Cost |\n|---|---|---|---|')
R.append('| REQ-3 (A2) | Two sticky status flags, ADDR_NACK and DATA_NACK, in the reserved bits STATUS [4:3], cleared by IACK or by a START command | The cause of a failed transfer (device absent or data refused) is a standard status of commercial controllers (general knowledge: the abort-source register of the DesignWare I2C); today only the last-byte `rxack` is visible and it is overwritten by the next byte | About 14 lines, no new register |')
R.append('| REQ-4 (A3) | On a NACK during a burst, abort the burst, and send a STOP when STO was requested | A burst must not leave the bus owned with SCL low after a failed byte; commercial controllers generate the STOP on abort (general knowledge) | About 8 lines |')
R.append('| Considered and not proposed now | SCL-low timeout (SMBus), bus-clear by nine SCL pulses, a split interrupt status register with masks, a software reset bit | Useful, but each needs a change in the bit controller, a new register block, or both: more than the minimal-change goal allows | none |\n')

R.append('**Refinements from the study of commercial MCU controllers (REQ-5, REQ-6; plan version 2).** STMicroelectronics (NBYTES, AUTOEND, RELOAD), Synopsys DesignWare (command FIFO, abort flush), NXP LPI2C (command FIFO) and Xilinx AXI IIC (START and STOP flags in the TX FIFO) all remove the per-byte command; sources and comparison are in the chat answer of 2026-11-18 (web summaries, databooks not read).\n')
R.append('| Item | Proposal | Why |\n|---|---|---|')
R.append('| REQ-5 (A4) | The last byte of a read burst is not acknowledged when STO is set in the command **or** the `ack` bit of CMD is 1; otherwise it is acknowledged. All other read bytes are acknowledged | Chaining two read bursts (the RELOAD case of ST, more than 255 bytes) needs an acknowledged last byte; a read followed by a repeated START needs a NACK |')
R.append('| REQ-6 (A5) | On a burst abort by NACK the TX FIFO is flushed (when enabled) | Unsent bytes would otherwise be sent by the next transfer; DesignWare flushes the TX FIFO on abort |\n')
R.append('**Corrective items (RSC-123).** Each confirmed defect of 8.9 becomes its own item with its own approval and tests; none is applied unless you confirm it. The proposed fixes keep the data policy and only add reporting in reserved bits:\n')
R.append('| Item | Defect | Proposed fix | Software impact |\n|---|---|---|---|')
R.append('| C1 | BUG-001: a master byte dropped on a full RX FIFO | Sticky `rx_ovf` in FIFO_STATUS [15], set at the dropped push and cleared by IACK or the RX flush; one interrupt pulse; the byte is still dropped as before | Existing software sees the same data; reads of the reserved bit change only after an overrun |')
R.append('| C2 | BUG-002: a TX write to a full FIFO dropped silently | Sticky `tx_ovf` in FIFO_STATUS [7], cleared by IACK or the TX flush; no interrupt | Same |')
R.append('| C3 | BUG-003: a WR command on an empty TX FIFO ignored as a whole | Sticky `cmd_err` in STATUS [2], one interrupt pulse; the command is still ignored as before | Same |')
R.append('| C4 | BUG-004: FIXME comment | None proposed: reject, because only a comment in a second file would change | None |\n')
R.append('### 8.2 Mapping to the RTL\n')
R.append('| Requirement item | Module | Code region | Why this location | Evidence |\n|---|---|---|---|---|')
R.append('| REQ-1 burst length and start | `apb_i2c` | new register `REG_BURST` (0x54) in the register define list, the write decoder and the read decoder; one counter `r_burst_left` loaded when a WR or RD command is accepted | The command acceptance and the register file are already here; the byte controller needs no change | `apb_i2c.sv:22-42,248-290,301-312,324-380` |')
R.append('| REQ-1 keep the command active | `apb_i2c` | `r_cmd` update: at `s_done`, keep RD and WR and clear STA while more bytes remain and no NACK occurred | `r_cmd` is the held command that the byte controller already re-evaluates (`go`) | `apb_i2c.sv:313-321`, `i2c_master_byte_ctrl.sv:181` |')
R.append('| REQ-1 read acknowledge and STOP | `apb_i2c` (instance inputs) | `byte_controller` inputs `.ack_in`, `.stop`, `.read`, `.write` | The byte controller samples `ack_in` and `stop` at the end of the byte and `go` at idle, so gating them at the instance is enough | `apb_i2c.sv:692-696`, `i2c_master_byte_ctrl.sv:181,305,311` |')
R.append('| REQ-1 stall on empty TX FIFO or full RX FIFO | `apb_i2c` | the same instance gating; flags `tx_fifo_empty` and `rx_fifo_full` already exist | Data are protected without new FIFO logic | `apb_i2c.sv:403-406` |')
R.append('| REQ-1 one interrupt at the end | `apb_i2c` | `irq_flag` set term `s_done` replaced by a qualified term; `master_owner` clear term likewise | A per-byte interrupt would defeat the burst; the slave must stay paused until the end | `apb_i2c.sv:617-630,829-831` |')
R.append('| REQ-3 NACK flags | `apb_i2c` | two flags next to `al`; STATUS bits [3] and [4] | `al` and `rxack` are handled in the same block and STATUS [4:2] are reserved | `apb_i2c.sv:814-833,845-850` |')
R.append('| REQ-4 abort and auto-STOP | `apb_i2c` | the `r_cmd` and counter logic of REQ-1 | The abort decision uses `s_irxack` at `s_done`, available in the same place | `apb_i2c.sv:699,316-321` |')
R.append('| REQ-5 last-byte acknowledge | `apb_i2c` | `.ack_in` of the byte controller | `ack_in` is sampled at the end of a read byte | `apb_i2c.sv:696`, `i2c_master_byte_ctrl.sv:305` |')
R.append('| REQ-6 flush on abort | `apb_i2c` | `tx_fifo_flush` wire gets one more term | The flush wire already resets pointers, count and the DMA state | `apb_i2c.sv:399-400,528-533,442` |')
R.append('| C1 RX overrun flag | `apb_i2c` | flag next to `rx_fifo_push`; FIFO_STATUS [15]; interrupt term | The drop happens in this expression | `apb_i2c.sv:419-421,499,829-831` |')
R.append('| C2 TX overflow flag | `apb_i2c` | flag next to `tx_fifo_push`; FIFO_STATUS [7] | The drop happens in this expression | `apb_i2c.sv:415,494` |')
R.append('| C3 rejected command flag | `apb_i2c` | flag at the CMD write decode; STATUS [2]; interrupt term | `master_cmd_blocked` decides the rejection | `apb_i2c.sv:301-312,503,848` |\n')

R.append('### 8.3 Strategies (at most three, ranked, one recommended)\n')
R.append('| Strategy | Functional coverage | RTL change size | Software-flow impact | New module | Interface and compatibility | Risk |\n|---|---|---|---|---|---|---|')
R.append('| A (recommended): burst register with automatic continuation | Write and read bursts of 1 to 255 bytes, automatic acknowledge and NACK, automatic STOP, one interrupt, stall instead of loss; works with the existing FIFOs and the existing DMA | About 75 added and 8 changed code lines in `apb_i2c.sv` only (burst, NACK flags, REQ-5, REQ-6) | **Legacy sequence unchanged** (the new register resets to 0 = one byte per command); a new optional burst sequence is added | none | No port change; one new register at a free offset; STATUS reserved bits used | Medium: command-hold timing, stall conditions and the abort path need directed tests (8.10) |')
R.append('| B: continue writes while the TX FIFO is not empty (one CTRL bit, no count) | Write bursts only; the end is the empty FIFO, so no automatic STOP and no read burst; an underrun silently ends the burst | About 25 lines | New CTRL bit (CTRL [3:0] are free) | none | Compatible | Low size but low value: reads still need a command per byte, and STOP still needs a software write at the right moment |')
R.append('| C: per-entry command flags in the FIFOs (DesignWare / Xilinx style) | Closest to commercial controllers; read and write, START, STOP per entry | 120 lines or more; TX FIFO width 8 to 10 bits, new command sequencer, RX flow redefined | New software model for the FIFO registers | Likely none, but the FIFO block is rewritten in part | The TX and RX register semantics change | High; conflicts with RSC-002 and RSC-040 (a redesign of the FIFO path) |\n')

R.append('### 8.4 Affected files\n')
R.append('| Module | File | Code region | Proposed change | Reason |\n|---|---|---|---|---|')
R.append('| `apb_i2c` | `apb_i2c.sv` | header comment (lines 13-18) | One evolution-history row (version 0.4, 2026-11-18) | The file keeps a change history |')
R.append('| `apb_i2c` | `apb_i2c.sv` | define list (line 42) | `` `define REG_BURST 5\'h15 //BASEADDR+0x54 `` | New register address |')
R.append('| `apb_i2c` | `apb_i2c.sv` | declarations (lines 78-116) | `r_burst`, `r_burst_left`, `r_addr_nack`, `r_data_nack`, `r_addr_phase` and a few wires | Burst state and flags |')
R.append('| `apb_i2c` | `apb_i2c.sv` | register write block (lines 226-292) | `r_burst` reset and write case `REG_BURST` | New register |')
R.append('| `apb_i2c` | `apb_i2c.sv` | `r_cmd` block (lines 297-322) | In the `s_done` clear term keep RD, WR and STO while a burst continues; on a NACK abort with STO set, load a STOP-only command | Hold the command for the next byte and generate the auto-STOP |')
R.append('| `apb_i2c` | `apb_i2c.sv` | read mux (lines 324-380) | New case `REG_BURST` returning `{16\'h0, r_burst_left, r_burst}` | Read-back and bytes left |')
R.append('| `apb_i2c` | `apb_i2c.sv` | TX and RX FIFO control wires (lines 399-422, 494, 499) | REQ-6: one more term in `tx_fifo_flush`; C1 and C2: overflow flags set at the dropped push, FIFO_STATUS [7] and [15] | Flush on abort; overflow reporting |')
R.append('| `apb_i2c` | `apb_i2c.sv` | `master_owner` (lines 617-630), `byte_controller` instance (lines 692-696), `irq_flag` (lines 829-831), status assign (lines 845-848) | Qualify the end terms; gate `.stop`, `.read`, `.write`, `.ack_in`; qualify the interrupt; drive STATUS [3] and [4] | Burst semantics |')
R.append('| all other modules | none | none | none | Byte, bit, slave, UFm, filter, DMA CDC, misc and wrapper need no change |\n')

R.append('### 8.5 Style profile\n')
R.append('| Convention | Current RTL evidence | Rule applied to the change |\n|---|---|---|')
R.append('| Module and file naming | one module per file, snake case file names equal to the module (`apb_i2c.sv:44`); wrapper uses the `m_legacy_i2c_` prefix | keep; no new file |')
R.append('| Signal naming | registers `r_<name>`, wires `s_<name>` or plain, localparams upper case (`apb_i2c.sv:76-102,204-206`); register addresses are `` `define REG_<NAME> `` with the offset in a comment (`apb_i2c.sv:22-42`) | new registers `r_burst`, `r_burst_left`; new wires `s_burst_*`; `` `define REG_BURST `` |')
R.append('| Reset and clock enable | `always_ff @(posedge HCLK, negedge HRESETn)` with `if (!HRESETn)` first, non-blocking assignments, no delays (`apb_i2c.sv:226-228`, `297-300`) | keep |')
R.append('| FSM encoding and comments | the DMA FSM uses three localparams and a separate next-state block (`apb_i2c.sv:204-206,440-472`); comments are `//` lines above the block describing the behavior | no new FSM; one `//` comment block per new item in precise English |')
R.append('| Header and indentation | ETH licence header and an "Evolution History" table (`apb_i2c.sv:3-18`); four-space indentation; `begin` on its own line after `always_ff` | add one history row; keep indentation and `begin` placement |')
R.append('\nFormat change requested by the user: none.\n')

R.append('### 8.6 Minimal-change rationale\n')
R.append('1. The per-byte command exists because `r_cmd` clears at `s_done`. Keeping the command through the burst reuses the byte controller exactly as it is: its `go` re-arms one cycle after `cmd_ack` (`i2c_master_byte_ctrl.sv:181`) with `ld` and `din` valid because the TX FIFO pointer moves in the `cmd_ack` cycle (`apb_i2c.sv:416-418,538-539`). No byte-controller or bit-controller edit is needed.')
R.append('2. The acknowledge value and the STOP request are sampled at the end of a byte, so gating `.ack_in` and `.stop` at the instance gives the automatic NACK on the last read byte and a STOP only on the last byte. `.stop` is also masked while a byte is stalled, otherwise the idle state of the byte controller would send a STOP instead of waiting (`i2c_master_byte_ctrl.sv:231-253`).')
R.append('3. Stalling instead of failing uses the flags that exist (`tx_fifo_empty`, `rx_fifo_full`), so the FIFO block is untouched. A stalled burst holds SCL low, which is legal.')
R.append('4. **Unchanged on purpose:** the FIFO logic (`apb_i2c.sv:397-422,520-611`), the DMA state machines (`apb_i2c.sv:429-486`) and the DMA CDC, the slave and UFm paths, the timing and filter logic, the pad multiplexer, and every existing register. The burst applies only to the open-drain master (`s_master_en`) and only when the matching FIFO is enabled; UFm and the slave are excluded.')
R.append('4a. REQ-5 and REQ-6 are one expression and one wire term. The corrective items C1 to C3 add flags in reserved bits only; the dropping behavior that software may depend on is not changed, so no existing sequence can break (RSC-123: separate items, separate tests).')
R.append('5. A command write while a burst runs ends the burst (rule stated in the register description); the abort leaves the bus with SCL low and no STOP unless the software sends one, like a legacy command sequence.\n')

R.append('### 8.7 CSR delta\n')
R.append('| Register | Baseline state | New state | Offset | Free-range evidence | Policy | Approval |\n|---|---|---|---|---|---|---|')
R.append('| `i2c_burst` | absent | [7:0] `bytes` rw, reset 0; [15:8] `left` ro, reset 0 | 0x54 | highest used index `REG_CLKS` = 5\'h14 (0x50), `apb_i2c.sv:42`; index 5\'h15 is decoded nowhere (`apb_i2c.sv:248-290,326-379`); 4-byte aligned | added-free | requested at the gate |')
R.append('| `i2c_fifo_status` | bits [7] and [15] reserved, read 0 (`apb_i2c.sv:494,499`) | bit [7] `tx_ovf` ro, bit [15] `rx_ovf` ro (items C2 and C1) | 0x4C | existing fields keep their positions and types (RSC-132) | added-free (reserved bits) | requested at the gate, per item |')
R.append('| `i2c_status` | bits [4:2] reserved, read 0 (`apb_i2c.sv:848`) | bit [2] `cmd_err` ro (item C3), bit [3] `addr_nack` ro, bit [4] `data_nack` ro | 0x0C | existing fields keep their bit positions and access types (RSC-132) | added-free (reserved bits) | requested at the gate (REQ-3 optional) |')
R.append('| all other registers | unchanged | unchanged | n/a | n/a | unchanged | n/a |')
R.append('\nVersion register: the map has none (offset 0x0 is `i2c_pre`), so RSC-134 cannot be applied; the decision is in 8.11 (item D3). The modified description is `work\\regs.json`; its workbook is written after the decision.\n')

R.append('### 8.8 Software-sequence delta\n')
R.append('Section 7 is **unchanged**: with `i2c_burst` = 0 the master, the status bits and the interrupt follow the baseline. New optional sequence for a write burst of N bytes (N includes the address byte):\n')
R.append('| Step | Action | Register | Value | Wait | Purpose |\n|---|---|---|---|---|---|')
R.append('| 1 | write | `i2c_tx_fifo_ctrl` (0x44) | EN = 1 (optionally DMA = 1) | none | The write burst takes its bytes from the TX FIFO |')
R.append('| 2 | write | `i2c_tx` (0x10) | address byte, then data bytes (at most 8 queued; further bytes are written when `tx_wm` or the DMA asks) | none | Fill the FIFO |')
R.append('| 3 | write | `i2c_burst` (0x54) | N | none | Burst length |')
R.append('| 4 | write | `i2c_cmd` (0x14) | 0xD1 = STA, STO, WR, IACK (STO is the automatic end) | one interrupt at the end | Starts the burst; no further command write |')
R.append('| 5 | read | `i2c_status` (0x0C), `i2c_burst` (0x54) | `addr_nack`, `data_nack`, `left` | after the interrupt | Success when both flags are 0 and `left` is 0 |')
R.append('\nWrite then read (register read), three commands, one interrupt each: (1) TX FIFO = [address write, register], `i2c_burst` = 2, `i2c_cmd` = STA + WR; (2) TX FIFO = [address read], `i2c_burst` = 1, `i2c_cmd` = STA + WR (repeated START); (3) RX FIFO enabled, `i2c_burst` = M, `i2c_cmd` = RD + STO. More than 255 bytes: consecutive bursts, the last one with STO; with REQ-5 a read burst without STO and with `ack` = 0 ends with an acknowledged byte so the next burst continues the same read. Flags are cleared with IACK; `left` shows the unsent bytes after an abort and the TX FIFO is already flushed (REQ-6).\n\nRead burst: enable the RX FIFO, write `i2c_burst` = N, write `i2c_cmd` = 0x61 (STO, RD, IACK) after the address phase (`STA | WR` with the read address in the legacy way, or a burst of 1); the hardware acknowledges every byte but the last, sends the STOP and raises one interrupt; software drains `i2c_rx` (or the DMA does).\n')

R.append('### 8.9 Pre-existing defects\n')
R.append('| ID | RTL evidence | Observed behavior | Required behavior | Evidence | Status | Decision date |\n|---|---|---|---|---|---|---|')
R.append('| BUG-001 | `apb_i2c.sv:419-421` | In master mode with the RX FIFO full, a completed read byte is not pushed and is lost silently: no flag, no interrupt, no stall | A byte must not be lost silently; report an overrun or stall the master | Source reading: `rx_fifo_push` requires `!rx_fifo_full` and nothing else observes the drop | PENDING | pending user decision |')
R.append('| BUG-002 | `apb_i2c.sv:415` | A TX write to a full TX FIFO is dropped silently while `r_tx` still updates; `PSLVERR` is tied to 0 | The write must be flagged or rejected | Source reading | PENDING | pending user decision |')
R.append('| BUG-003 | `apb_i2c.sv:301-312,503` | With the TX FIFO enabled and empty, a CMD write with WR set is ignored **as a whole**: its STA, STO and RD bits are dropped as well and nothing reports it | A write command on an empty FIFO should be reported; the other bits should survive or the command should be flagged | Source reading: the blocked branch keeps only ACK and IACK | PENDING | pending user decision |')
R.append('| BUG-004 | `i2c_master_bit_ctrl.sv:636-639` | A comment "FIXME ANTONIO CHECK" marks `scl_o` and `sda_o` tied to 0 | Remove the open question or document it | Source reading; no functional effect found | PENDING | pending user decision |')
R.append('\nProposed decisions: BUG-001 to BUG-003 CONFIRMED as corrective items C1 to C3 (fixes in 8.1); BUG-004 REJECTED (a comment only). None of these is fixed by this plan unless you confirm it.\nNone of these is fixed by this plan. A confirmed defect becomes its own corrective item with its own approval and tests (RSC-123). The burst feature does not depend on them: it stalls on a full RX FIFO and an empty TX FIFO, so BUG-001 cannot occur inside a burst.\n')

R.append('### 8.10 Test plan\n')
R.append('Tests live in `C:\\HQuan\\002_LEGACY\\003_LEGACY_IPDesign\\015_I2C\\verification\\` (outside the RTL tree). Bench: APB master model, I2C slave model with programmable ACK/NACK and stretching, pad wired-AND model. Each bench prints `TB_RESULT: PASS <name>` or `TB_RESULT: FAIL <name>`. Expected values come from the register description of section 6, the approved requirement, or the observed baseline behavior, never from the modified RTL.\n')
R.append('| Test | Kind | What it checks | Requirement item | Expected on baseline | Expected on modified | Source of the expected value |\n|---|---|---|---|---|---|---|')
tests = [
    ('tb_reset_regs', 'basic', 'Reset values and read-back of all 21 baseline registers', 'REQ-2', 'pass', 'pass', 'section 6 and `baseline_regs.json`'),
    ('tb_legacy_write', 'basic', 'Per-byte write: STA+WR address, WR data bytes, one interrupt per byte, RXACK, STOP; BURST left at 0', 'REQ-2', 'pass', 'pass', 'section 7, baseline behavior'),
    ('tb_legacy_read', 'basic', 'Per-byte read with ACK and with NACK + STO on the last byte', 'REQ-2', 'pass', 'pass', 'section 7, baseline behavior'),
    ('tb_legacy_fifo', 'basic', 'TX and RX FIFOs with one command per byte, watermark interrupt, flush', 'REQ-2', 'pass', 'pass', 'baseline behavior'),
    ('tb_slave_dual', 'basic', 'Slave receive and transmit in single-role and dual-role modes, no self-address recognition', 'REQ-2', 'pass', 'pass', 'baseline behavior'),
    ('tb_ufm_write', 'basic', 'UFm write byte and STOP', 'REQ-2', 'pass', 'pass', 'baseline behavior'),
    ('tb_burst_write', 'feature', 'N = 4 write burst from the TX FIFO: address plus 3 data bytes after one CMD write; bytes on the bus in order; one interrupt; STOP after the last byte; `left` counts 4 to 0', 'REQ-1', 'fail', 'pass', 'approved requirement'),
    ('tb_burst_read', 'feature', 'N = 4 read burst into the RX FIFO: ACK on bytes 1 to 3, NACK on byte 4, STOP, 4 bytes in the FIFO in order, one interrupt', 'REQ-1', 'fail', 'pass', 'approved requirement; I2C protocol rule for the last read byte'),
    ('tb_burst_stall_tx', 'feature', 'Write burst of 3 bytes with one byte queued: SCL stays low and no STOP is sent until the next bytes are pushed, then the burst completes with no loss or duplicate', 'REQ-1', 'fail', 'pass', 'approved requirement'),
    ('tb_burst_stall_rx', 'feature', 'Read burst of 10 bytes with an 8-byte FIFO and delayed draining: the master pauses, no byte is lost', 'REQ-1', 'fail', 'pass', 'approved requirement'),
    ('tb_burst_nack_abort', 'feature', 'Slave NACKs data byte 2 of 4: burst aborts, STOP is sent when STO was set, `data_nack` = 1, `addr_nack` = 0, `left` = 2, one interrupt', 'REQ-3, REQ-4', 'fail', 'pass', 'approved requirement'),
    ('tb_burst_addr_nack', 'feature', 'No slave answers the address: `addr_nack` = 1, STOP, `left` = N - 1; flags clear on IACK and on a START command', 'REQ-3, REQ-4', 'fail', 'pass', 'approved requirement'),
    ('tb_burst_misc', 'feature', 'Burst ignored with the matching FIFO disabled and in UFm; `i2c_burst` read-back and read-only `left`; a CMD write during a burst ends it; DMA-fed write burst', 'REQ-1', 'fail', 'pass', 'approved requirement'),
    ('tb_burst_ack_rule', 'feature', 'Last byte of a read burst: NACK with STO, NACK with ack = 1 and no STO, ACK otherwise; two chained 4-byte read bursts read 8 bytes with one NACK at the end', 'REQ-5', 'fail', 'pass', 'approved requirement; I2C protocol rule'),
    ('tb_abort_flush', 'feature', 'After a NACK abort the TX FIFO is empty (flushed) and the next burst sends only its own bytes', 'REQ-6', 'fail', 'pass', 'approved requirement'),
    ('tb_fix_rx_ovf', 'feature', 'Legacy RX FIFO full: the byte is dropped as in the baseline, rx_ovf sets, one interrupt, clear by IACK and by flush', 'C1', 'fail', 'pass', 'approved corrective item'),
    ('tb_fix_tx_ovf', 'feature', 'TX write to a full FIFO: byte dropped as in the baseline, tx_ovf sets, clear by IACK and flush, no interrupt', 'C2', 'fail', 'pass', 'approved corrective item'),
    ('tb_fix_cmd_err', 'feature', 'WR command with an empty TX FIFO: ignored as in the baseline, cmd_err sets, one interrupt, clear by IACK and by the next accepted write command', 'C3', 'fail', 'pass', 'approved corrective item'),
]
for t in tests:
    R.append('| `%s` | %s | %s | %s | %s | %s | %s |' % t)
R.append('\nValidation commands (run at step 9 after approval, with the Python path of this run): `vlsit_ip_verify.py tools`; `vlsit_ip_verify.py lint-diff --baseline work\\snapshot_baseline --modified logical --top m_legacy_i2c_wrap --out-dir verification\\logs`; `vlsit_ip_verify.py matrix --baseline work\\snapshot_baseline --modified logical --tests verification\\tests.json --out-dir verification\\logs`; `vlsit_rtl_change_metrics.py compare work\\snapshot_baseline logical`. The folder `logical\\emacs\\` is a pre-existing copy and is excluded from the lint top and from the percentage by the user\'s instruction. If no lint or simulation tool is installed, the checks are reported NOT RUN and nothing is installed without your agreement.\n')

R.append('### 8.11 Budget and approval\n')
R.append('| Item | Value |\n|---|---|')
R.append('| Change budget | 6 % of the baseline RTL code lines as the ceiling; about 111 changed code lines are planned (burst feature about 83, corrective items about 28; see the figure below) |')
R.append('| Baseline RTL code lines | %d |' % BASE_LINES)
R.append('| Maximum files changed | 1 (`apb_i2c.sv`) |')
R.append('| New modules | none (no existing module needs a replacement; `apb_i2c` hosts the change, RSC-222) |')
R.append('| Register policy | existing registers unchanged; `i2c_burst` at the free offset 0x54; STATUS reserved bits [4:3] used |')
R.append('\nBudget figure: the planned edits are about 111 changed code lines in one file, which is %.1f %% of the %d baseline lines; the budget is set to 6 %% (%d lines) as the ceiling. A larger change returns to this gate (RSC-048).\n' % (111 * 100.0 / BASE_LINES, BASE_LINES, int(BASE_LINES * 0.06)))
R.append('**Decisions requested at this gate (besides the plan itself):**\n')
R.append('- **D1.** Include REQ-3 (sticky ADDR_NACK / DATA_NACK flags in STATUS [4:3])? Recommended: yes.')
R.append('- **D2.** Include REQ-4 (burst abort on NACK with automatic STOP when STO was requested)? Recommended: yes.')
R.append('- **D3.** CSR workbook: `vlsit_csr_tool.py` rejects every map without a version register at 0x0 (rule R-067), and 0x0 is `i2c_pre` here. Options: (a) write the workbook with a local copy of the tool in `work\\` that skips only the R-067 check and record the deviation in the report (recommended, the installed skill is not edited); (b) skip the workbook and keep the JSON description only; (c) another decision of yours. RSC-134 (version increment) cannot apply, because the map has no version register.')
R.append('- **D4.** Author name for the new evolution-history row of `apb_i2c.sv` (the existing rows name "Phuong Le").')
R.append('- **D5.** Defects: confirm or reject each of BUG-001, BUG-002, BUG-003 as the corrective items C1, C2, C3 of 8.1 (recommended: confirm all three) and BUG-004 (recommended: reject; give your reason).')
R.append('- **D6.** Include REQ-5 (last read byte NACK when STO or `ack` = 1, otherwise ACK)? Recommended: yes.')
R.append('- **D7.** Include REQ-6 (flush the TX FIFO on a burst abort)? Recommended: yes.')
R.append('- **D8.** Accept the budget of 6 % (about 145 code lines) for the whole change, or ask me to drop items to stay near the earlier 3 %?')
R.append('\nDo you approve plan version 2, including the listed RTL files, the defect decisions, the proposed behavior, the tests and the validation commands? Reply APPROVE, REVISE, or STOP.\n')

open(OUT, 'w', encoding='utf-8').write('\n'.join(R))
print('wrote', OUT, 'baseline lines', BASE_LINES)

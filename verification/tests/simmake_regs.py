#!/usr/bin/env python3
"""Build baseline_regs.json (and regs.json with --modified) for the I2C IP.

Purpose: write the CSR JSON description derived from apb_i2c.sv (RSC-204, RSC-133).
Usage:   python make_regs.py baseline|modified OUT.json
Exit:    0 ok.
"""
import json
import sys

MODE = sys.argv[1]
OUT = sys.argv[2]


def desc(full, usage, values, unit, limits):
    v = ';\n'.join(values) + '.'
    return '%s\n\nUsage: %s\n\nValues:\n%s\n\nUnit: %s.\n\nLimits: %s.' % (full, usage, v, unit, limits)


def f(name, bits, typ, reset, full, usage, values, unit='none', limits='none'):
    return {'name': name, 'bits': bits, 'type': typ, 'reset': reset, 'description': desc(full, usage, values, unit, limits)}


def rsv(bits):
    return {'name': 'reserved', 'bits': bits, 'type': 'ro', 'reset': '0x0', 'description': ''}


regs = []


def reg(name, off, d, fields):
    regs.append({'name': name, 'offset': off, 'description': d, 'fields': fields})


reg('i2c_pre', '0x00', 'I2C clock prescale register. Sets the SCL clock divider of the legacy timing mode.', [
    f('prescale', '[15:0]', 'rw', '0x0', 'Clock prescale value. Divides the register clock to form four SCL phases per bit in the legacy timing mode and sets the legacy input filter period.',
      'Software writes it before it sets en of i2c_ctrl; the value is ignored for bit timing when timing_en of i2c_ctrl is 1.',
      ['0x0000 to 0xFFFF prescale value'], 'register clock cycles', 'The SCL frequency is the register clock divided by 4 x (value + 1): the bit controller has four states per bit and the byte controller header calls this value 4x SCL (inference).'),
    rsv('[31:16]')])
reg('i2c_ctrl', '0x04', 'I2C control register. Enables the core, the interrupt and the timing and UFm modes.', [
    f('spare', '[3:0]', 'rw', '0x0', 'Unused control bits. The bits are stored and read back but no logic uses them.', 'Software leaves them at zero.', ['0x0 reset value;', '0x1 to 0xF stored, no effect'], 'none', 'None.'),
    f('ufm', '[4]', 'rw', '0x0', 'Ultra Fast-mode select. Selects the push-pull unidirectional master of i2c_ufm_ctrl instead of the open-drain master.', 'Software changes it only while en is 0; a write while en is 1 keeps the old value.',
      ['0x0 open-drain master and slave (reset value);', '0x1 Ultra Fast-mode push-pull master'], 'none', 'Changes are ignored while en is 1.'),
    f('timing_en', '[5]', 'rw', '0x0', 'Programmable timing enable. Selects the timing registers i2c_tlow to i2c_tsp instead of the prescale register for the bit timing and the input filter.', 'Software sets it together with the timing registers before it sets en.',
      ['0x0 legacy prescaler timing (reset value);', '0x1 programmable timing registers'], 'none', 'None.'),
    f('ien', '[6]', 'rw', '0x0', 'Interrupt enable. Lets the pending flag irq of i2c_status drive the interrupt output.', 'Software sets it when it uses interrupts and clears the flag with iack of i2c_cmd.',
      ['0x0 interrupt output low (reset value);', '0x1 interrupt output follows irq'], 'none', 'None.'),
    f('en', '[7]', 'rw', '0x0', 'Core enable. Enables the input filter, the master or UFm controller and, with slave_en, the slave controller. Commands written while it is 0 are ignored.', 'Software sets it after it programs the prescale or timing registers.',
      ['0x0 core disabled (reset value);', '0x1 core enabled'], 'none', 'None.')])
reg('i2c_rx', '0x08', 'I2C receive register. Returns the last received byte or pops the RX FIFO.', [
    f('data', '[7:0]', 'ro', '0x0', 'Received data. Without the RX FIFO it returns the slave byte when the slave is enabled in single-role mode or when the last RX came from the slave, otherwise the master byte; with the RX FIFO a read returns the oldest byte and pops it.', 'Software reads it after irq or after rx_empty of i2c_fifo_status is 0.',
      ['0x00 to 0xFF received byte; 0x00 when the RX FIFO is empty'], 'none', 'None.'),
    rsv('[31:8]')])
reg('i2c_status', '0x0C', 'I2C status register. Reports acknowledge, bus busy, arbitration lost, transfer in progress and the interrupt flag.', [
    f('irq', '[0]', 'ro', '0x0', 'Interrupt pending flag. Set when a master command completes, arbitration is lost, a slave event occurs or a FIFO watermark is reached; cleared by iack of i2c_cmd.', 'Software reads it in the interrupt handler or polls it, then writes iack.',
      ['0x0 no event pending (reset value);', '0x1 event pending'], 'none', 'None.'),
    f('tip', '[1]', 'ro', '0x0', 'Transfer in progress. Follows the read or write command bit of i2c_cmd, so it is 1 from the command write until the byte completes.', 'Software polls it when it does not use interrupts.',
      ['0x0 no byte transfer;', '0x1 byte transfer running'], 'none', 'None.'),
    rsv('[4:2]'),
    f('al', '[5]', 'ro', '0x0', 'Arbitration lost. Set when the master loses arbitration or sees a STOP it did not request; cleared when software writes a command with sta set.', 'Software checks it after a command ends.',
      ['0x0 no arbitration loss (reset value);', '0x1 arbitration lost'], 'none', 'None.'),
    f('busy', '[6]', 'ro', '0x0', 'Bus busy. Set at a START condition on the filtered bus and cleared at a STOP condition; in UFm mode it comes from the UFm controller.', 'Software checks it before it starts a transfer on a multi-master bus.',
      ['0x0 bus free (reset value);', '0x1 bus busy'], 'none', 'None.'),
    f('rxack', '[7]', 'ro', '0x0', 'Received acknowledge. The acknowledge bit that the addressed device returned for the last written byte; 1 means no acknowledge. Always 1 in UFm mode.', 'Software reads it after each write byte completes.',
      ['0x0 acknowledge received;', '0x1 no acknowledge received'], 'none', 'None.'),
    rsv('[31:8]')])
reg('i2c_tx', '0x10', 'I2C transmit register. Holds the next byte to send or pushes it into the TX FIFO.', [
    f('data', '[7:0]', 'rw', '0x0', 'Transmit data. In the master it is the byte or the address with the R/W bit that the next write command sends; in the slave it is the byte for the next read from a master; with the TX FIFO a write pushes the byte.', 'Software writes it before the write command of i2c_cmd; with the FIFO it writes ahead of time.',
      ['0x00 to 0xFF data byte'], 'none', 'A write to a full TX FIFO is dropped without any indication.'),
    rsv('[31:8]')])
reg('i2c_cmd', '0x14', 'I2C command register. Starts a master START, STOP, read or write step and acknowledges the interrupt.', [
    f('iack', '[0]', 'rwi', '0x0', 'Interrupt acknowledge. Writing 1 clears irq of i2c_status; the bit clears itself.', 'Software writes it in the interrupt handler, usually together with the next command.',
      ['0x0 no action (reset value);', '0x1 clear irq'], 'none', 'None.'),
    rsv('[2:1]'),
    f('ack', '[3]', 'rw', '0x0', 'Acknowledge control. The value that the master sends in the acknowledge slot of a read byte; 1 sends no acknowledge. The value is kept between commands.', 'Software sets it to 1 together with the last read byte.',
      ['0x0 send acknowledge (reset value);', '0x1 send no acknowledge'], 'none', 'None.'),
    f('wr', '[4]', 'rwi', '0x0', 'Write command. Sends the byte of i2c_tx (or the TX FIFO head) and reads the acknowledge; cleared by hardware when the byte completes.', 'Software writes it once per byte; it is ignored when the TX FIFO is enabled and empty.',
      ['0x0 no action (reset value);', '0x1 write one byte'], 'none', 'None.'),
    f('rd', '[5]', 'rwi', '0x0', 'Read command. Receives one byte and sends the acknowledge of ack; cleared by hardware when the byte completes.', 'Software writes it once per byte.',
      ['0x0 no action (reset value);', '0x1 read one byte'], 'none', 'None.'),
    f('sto', '[6]', 'rwi', '0x0', 'STOP command. Sends a STOP condition after the acknowledge slot of the current byte, or alone when no read or write bit is set; cleared by hardware.', 'Software writes it with the last byte of a transfer.',
      ['0x0 no action (reset value);', '0x1 send STOP'], 'none', 'None.'),
    f('sta', '[7]', 'rwi', '0x0', 'START command. Sends a START or repeated START condition before the byte; cleared by hardware.', 'Software writes it with the write command of the address byte.',
      ['0x0 no action (reset value);', '0x1 send START'], 'none', 'None.')])
for nm, off, full in (('i2c_tlow', '0x18', 'SCL low period'), ('i2c_thigh', '0x1C', 'SCL high period'), ('i2c_thd_sta', '0x20', 'START hold period'),
                      ('i2c_tsu_sta', '0x24', 'repeated START setup period'), ('i2c_thd_dat', '0x28', 'data hold period'),
                      ('i2c_tsu_sto', '0x2C', 'STOP setup period'), ('i2c_tbuf', '0x30', 'bus free period'), ('i2c_tsp', '0x34', 'input spike filter period')):
    reg(nm, off, 'I2C %s register. Programs the %s when timing_en of i2c_ctrl is 1.' % (full, full), [
        f('cnt', '[15:0]', 'rw', '0x0', 'Programmed %s. Register clock cycles minus one, used only in programmable timing mode.' % full, 'Software writes it before it sets en and timing_en of i2c_ctrl.',
          ['0x0000 to 0xFFFF cycles minus one'], 'register clock cycles', 'The bit controller raises very small values to its internal minimum.'),
        rsv('[31:16]')])
reg('i2c_slave_addr', '0x38', 'I2C slave address register. Holds the 7-bit or 10-bit address that the slave controller recognizes.', [
    f('addr', '[9:0]', 'rw', '0x0', 'Slave address. In 7-bit mode bits 6:0 are compared with the received address; in 10-bit mode bits 9:0 are used.', 'Software writes it before it sets en of i2c_slave_ctrl.',
      ['0x000 to 0x3FF address'], 'none', 'In 7-bit mode the value 0x00 never matches.'),
    rsv('[31:10]')])
reg('i2c_slave_ctrl', '0x3C', 'I2C slave control register. Enables the slave controller and selects its address and stretching options.', [
    f('en', '[0]', 'rw', '0x0', 'Slave enable. Enables the slave controller; with dual of this register 0 the master is disabled.', 'Software sets it after it writes i2c_slave_addr.',
      ['0x0 slave disabled (reset value);', '0x1 slave enabled'], 'none', 'None.'),
    f('stretch', '[1]', 'rw', '0x0', 'Clock stretching enable. The slave holds SCL low while it waits for TX data or while received data is pending.', 'Software sets it when it cannot answer in time.',
      ['0x0 no stretching (reset value);', '0x1 stretching enabled'], 'none', 'None.'),
    f('gc', '[2]', 'rw', '0x0', 'General call enable. Lets the slave acknowledge the general call address 0x00 for writes.', 'Software sets it before the master sends a general call.',
      ['0x0 general call ignored (reset value);', '0x1 general call acknowledged'], 'none', 'None.'),
    f('addr10', '[3]', 'rw', '0x0', '10-bit address enable. Selects 10-bit address matching instead of 7-bit.', 'Software sets it with the address in i2c_slave_addr.',
      ['0x0 7-bit address (reset value);', '0x1 10-bit address'], 'none', 'None.'),
    f('dual', '[4]', 'rw', '0x0', 'Dual-role enable. Lets the master and the slave work in the same core; the slave pauses while a local master transaction owns the bus.', 'Software sets it together with en of this register.',
      ['0x0 single role (reset value);', '0x1 dual role'], 'none', 'None.'),
    rsv('[31:5]')])
reg('i2c_slave_status', '0x40', 'I2C slave status register. Reports slave events and the live slave state.', [
    f('stretch_act', '[0]', 'ro', '0x0', 'Stretch active. The slave holds SCL low now.', 'Software reads it to see a waiting slave.', ['0x0 not stretching;', '0x1 stretching'], 'none', 'None.'),
    f('addr_match', '[1]', 'w1c', '0x0', 'Address match event. Set when the slave address matched; write 1 to clear.', 'Software clears it in the slave handler.', ['0x0 no event;', '0x1 event pending'], 'none', 'None.'),
    f('dir', '[2]', 'ro', '0x0', 'Last direction. The R/W bit of the last matched address; 1 is a read by the master.', 'Software reads it to select the transmit or receive path.', ['0x0 master write;', '0x1 master read'], 'none', 'None.'),
    f('active', '[3]', 'ro', '0x0', 'Slave active. The slave is addressed now.', 'Software reads it to see an open transfer.', ['0x0 not addressed;', '0x1 addressed'], 'none', 'None.'),
    f('master_nack', '[4]', 'w1c', '0x0', 'Master no-acknowledge event. The master did not acknowledge a byte the slave sent; write 1 to clear.', 'Software clears it after it reads the event.', ['0x0 no event;', '0x1 event pending'], 'none', 'None.'),
    f('stop_det', '[5]', 'w1c', '0x0', 'STOP detected event. A STOP followed a transfer to this slave; write 1 to clear.', 'Software clears it after it reads the event.', ['0x0 no event;', '0x1 event pending'], 'none', 'None.'),
    f('tx_done', '[6]', 'w1c', '0x0', 'Transmit done event. The slave sent a byte; write 1 to clear.', 'Software clears it after it reads the event.', ['0x0 no event;', '0x1 event pending'], 'none', 'None.'),
    f('rx_valid', '[7]', 'w1c', '0x0', 'Receive valid event. The slave received a byte; write 1 to clear. With the RX FIFO disabled the slave stretches or drops data while this bit is 1.', 'Software reads i2c_rx and then clears it.', ['0x0 no byte;', '0x1 byte pending'], 'none', 'None.'),
    f('gc_match', '[8]', 'w1c', '0x0', 'General call event. The slave matched the general call address; write 1 to clear.', 'Software clears it after it reads the event.', ['0x0 no event;', '0x1 event pending'], 'none', 'None.'),
    f('addr10_match', '[9]', 'w1c', '0x0', '10-bit match event. The slave matched a 10-bit address; write 1 to clear.', 'Software clears it after it reads the event.', ['0x0 no event;', '0x1 event pending'], 'none', 'None.'),
    rsv('[31:10]')])
for nm, off, who in (('i2c_tx_fifo_ctrl', '0x44', 'TX'), ('i2c_rx_fifo_ctrl', '0x48', 'RX')):
    reg(nm, off, 'I2C %s FIFO control register. Enables the %s FIFO, its DMA request and its watermark.' % (who, who), [
        f('en', '[0]', 'rw', '0x0', '%s FIFO enable. Selects the 8-byte %s FIFO instead of the single-byte register path.' % (who, who), 'Software sets it before it uses the FIFO.', ['0x0 FIFO disabled (reset value);', '0x1 FIFO enabled'], 'none', 'None.'),
        f('flush', '[1]', 'rwi', '0x0', '%s FIFO flush. Writing 1 empties the FIFO and resets its pointers; the bit reads 0.' % who, 'Software writes it to discard data.', ['0x0 no action;', '0x1 flush'], 'none', 'None.'),
        f('dma', '[2]', 'rw', '0x0', '%s DMA enable. Lets the FIFO drive the DMA request when en and the core enable are 1.' % who, 'Software sets it with the DMA channel setup.', ['0x0 no DMA request (reset value);', '0x1 DMA request enabled'], 'none', 'None.'),
        rsv('[3]'),
        f('wm', '[7:4]', 'rw', '0x0', '%s watermark. %s' % (who, 'TX: the level at or below which the watermark flag and the DMA request are active. RX: the level at or above which they are active.'), 'Software writes it before it enables the FIFO.', ['0x0 to 0x8 watermark level;', '0x9 to 0xF written as 0x8'], 'bytes', 'Values above 8 are clamped to 8.'),
        rsv('[31:8]')])
reg('i2c_fifo_status', '0x4C', 'I2C FIFO status register. Reports the TX and RX FIFO levels and flags.', [
    f('tx_count', '[3:0]', 'ro', '0x0', 'TX FIFO count. Number of bytes in the TX FIFO.', 'Software reads it to see the free space.', ['0x0 to 0x8 bytes'], 'bytes', 'None.'),
    f('tx_empty', '[4]', 'ro', '0x1', 'TX FIFO empty. The TX FIFO holds no byte.', 'Software reads it before it writes a command.', ['0x0 not empty;', '0x1 empty'], 'none', 'None.'),
    f('tx_full', '[5]', 'ro', '0x0', 'TX FIFO full. The TX FIFO holds 8 bytes.', 'Software reads it before it pushes.', ['0x0 not full;', '0x1 full'], 'none', 'None.'),
    f('tx_wm', '[6]', 'ro', '0x0', 'TX watermark. The TX count is at or below the watermark and the FIFO is enabled.', 'Software or DMA refills the FIFO.', ['0x0 above watermark;', '0x1 at or below watermark'], 'none', 'None.'),
    rsv('[7]'),
    f('rx_count', '[11:8]', 'ro', '0x0', 'RX FIFO count. Number of bytes in the RX FIFO.', 'Software reads it to see the available data.', ['0x0 to 0x8 bytes'], 'bytes', 'None.'),
    f('rx_empty', '[12]', 'ro', '0x1', 'RX FIFO empty. The RX FIFO holds no byte.', 'Software reads it before it reads i2c_rx.', ['0x0 not empty;', '0x1 empty'], 'none', 'None.'),
    f('rx_full', '[13]', 'ro', '0x0', 'RX FIFO full. The RX FIFO holds 8 bytes; further master bytes are dropped.', 'Software drains it.', ['0x0 not full;', '0x1 full'], 'none', 'None.'),
    f('rx_wm', '[14]', 'ro', '0x0', 'RX watermark. The RX count is at or above the watermark and the FIFO is enabled.', 'Software or DMA drains the FIFO.', ['0x0 below watermark;', '0x1 at or above watermark'], 'none', 'None.'),
    rsv('[15]'), rsv('[31:16]')])
reg('i2c_clks', '0x50', 'I2C clock counter register. Free-running counter that proves the register clock runs.', [
    f('count', '[31:0]', 'ro', '0x0', 'Free-running counter. Increments every register clock cycle, runs without the core enable and wraps.', 'Software reads it twice to check the clock.', ['0x00000000 to 0xFFFFFFFF count'], 'register clock cycles', 'None.')])

if MODE == 'modified':
    for r in regs:
        if r['name'] == 'i2c_status':
            r['fields'] = [x for x in r['fields'] if not (x['name'] == 'reserved' and x['bits'] == '[4:2]')]
            r['fields'].insert(2, f('cmd_err', '[2]', 'ro', '0x0', 'Command rejected flag. Set when a command with wr set was ignored because the TX FIFO is enabled and empty; cleared by iack of i2c_cmd or by the next accepted write command.', 'Software reads it when a command seems to have no effect.',
                                    ['0x0 no rejected command (reset value);', '0x1 a write command was ignored'], 'none', 'None.'))
            r['fields'].insert(3, f('addr_nack', '[3]', 'ro', '0x0', 'Address no-acknowledge flag. Set when a write byte that follows a START got no acknowledge; cleared by iack of i2c_cmd or by a command with sta.', 'Software reads it after a transfer ends or aborts to find the failing phase.',
                                    ['0x0 no address NACK (reset value);', '0x1 address byte not acknowledged'], 'none', 'None.'))
            r['fields'].insert(4, f('data_nack', '[4]', 'ro', '0x0', 'Data no-acknowledge flag. Set when a write byte that does not follow a START got no acknowledge; cleared by iack of i2c_cmd or by a command with sta.', 'Software reads it after a transfer ends or aborts.',
                                    ['0x0 no data NACK (reset value);', '0x1 data byte not acknowledged'], 'none', 'None.'))
        if r['name'] == 'i2c_fifo_status':
            for x in r['fields']:
                if x['name'] == 'reserved' and x['bits'] == '[7]':
                    x.update(f('tx_ovf', '[7]', 'ro', '0x0', 'TX overflow flag. Set when software wrote i2c_tx while the TX FIFO was full and the byte was dropped; cleared by iack of i2c_cmd or by a TX FIFO flush.', 'Software checks it after it queues data.',
                               ['0x0 no overflow (reset value);', '0x1 a TX byte was dropped'], 'none', 'None.'))
                if x['name'] == 'reserved' and x['bits'] == '[15]':
                    x.update(f('rx_ovf', '[15]', 'ro', '0x0', 'RX overrun flag. Set when a received master byte was dropped because the RX FIFO was full; cleared by iack of i2c_cmd or by an RX FIFO flush.', 'Software checks it after a receive transfer.',
                               ['0x0 no overrun (reset value);', '0x1 a received byte was dropped'], 'none', 'None.'))
    reg('i2c_burst', '0x54', 'I2C burst register. Sets the number of bytes of an automatic read or write burst and shows the bytes left.', [
        f('bytes', '[7:0]', 'rw', '0x0', 'Burst length. The number of bytes that one read or write command of i2c_cmd transfers without further commands; 0 keeps the one-byte-per-command behavior.', 'Software writes it before the command; it needs the TX FIFO for a write burst and the RX FIFO for a read burst.',
          ['0x00 one byte per command (reset value);', '0x01 to 0xFF bytes per burst'], 'bytes', 'Ignored in UFm mode and when the matching FIFO is disabled.'),
        f('left', '[15:8]', 'ro', '0x0', 'Bytes left. The number of bytes of the running burst that have not completed, including the current one; 0 when no burst runs.', 'Software reads it after an abort to see how many bytes were not sent.',
          ['0x00 no burst running;', '0x01 to 0xFF bytes left'], 'bytes', 'None.'),
        f('run', '[16]', 'ro', '0x0', 'Burst running. 1 while a burst runs, including the time it waits for TX data or RX space; 0 otherwise.', 'Software polls it or reads it together with left; an interrupt acknowledge written to i2c_cmd does not end a running burst.',
          ['0x0 no burst running (reset value);', '0x1 burst running'], 'none', 'None.'),
        f('abort', '[17]', 'ro', '0x0', 'Burst aborted. Set when a not acknowledged write byte aborted the burst; cleared by iack of i2c_cmd or when the next burst starts.', 'Software reads it after the end interrupt together with addr_nack and data_nack of i2c_status.',
          ['0x0 last burst not aborted (reset value);', '0x1 last burst aborted'], 'none', 'None.'),
        rsv('[31:18]')])

doc = {'module': 'm_vlsit_csr_i2c', 'prefix': 'i2c', 'async': 0, 'registers': regs}
json.dump(doc, open(OUT, 'w', encoding='utf-8'), indent=1)
print('wrote', OUT, len(regs), 'registers')

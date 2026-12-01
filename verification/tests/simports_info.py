"""Port function dictionary for the I2C report (section 5). Imported by build_report.py."""

H = 'HCLK / HRESETn'
APB = 'APB3-style slave (PREADY tied 1, PSLVERR tied 0)'
CUST = 'custom'
PAD = 'asynchronous pad input'


def P(domain, kind, proto, fn):
    return (domain, kind, proto, fn)


COMMON_T = {
    't_low_cnt': 'SCL low period in register clock cycles minus one (i2c_tlow); used only when timing_en = 1',
    't_high_cnt': 'SCL high period (i2c_thigh); used only when timing_en = 1',
    't_hd_sta_cnt': 'START hold period (i2c_thd_sta)',
    't_su_sta_cnt': 'repeated-START setup period (i2c_tsu_sta)',
    't_hd_dat_cnt': 'data hold period after SCL falls (i2c_thd_dat)',
    't_su_sto_cnt': 'STOP setup period (i2c_tsu_sto)',
    't_buf_cnt': 'bus-free period after STOP (i2c_tbuf)',
}

INFO = {}

INFO['m_legacy_i2c_wrap'] = {
    'o_i2c_pad_scl_oe': P('i2c_clk', 'level', 'pad interface', 'SCL pad output enable, active high; 1 pulls SCL low. Inverted copy of the core active-low enable (m_legacy_i2c_misc)'),
    'o_i2c_pad_sda_oe': P('i2c_clk', 'level', 'pad interface', 'SDA pad output enable, active high; 1 pulls SDA low'),
    'o_i2c_dma_tx_req': P('i_i2c_dma_aclk', 'level', 'custom request / clear', 'TX DMA request, held while the TX FIFO needs data; synchronized to the DMA clock'),
    'o_i2c_dma_rx_req': P('i_i2c_dma_aclk', 'level', 'custom request / clear', 'RX DMA request, held while the RX FIFO holds data at or above the watermark'),
    'i_i2c_dma_aclk': P('clock', 'clock', 'n/a', 'DMA-side clock of m_legacy_i2c_dma_cdc; asynchronous to i_i2c_clk'),
    'i_i2c_dma_areset_n': P('i_i2c_dma_aclk', 'level', 'n/a', 'DMA-side reset, active low; combined with i_i2c_rst_n inside the DMA CDC'),
    'i_i2c_dma_tx_clr': P('i_i2c_dma_aclk', 'pulse (rising edge used)', 'custom request / clear', 'DMA acknowledge of one TX APB beat; its rising edge ends the request'),
    'i_i2c_dma_rx_clr': P('i_i2c_dma_aclk', 'pulse (rising edge used)', 'custom request / clear', 'DMA acknowledge of one RX APB beat'),
    'i_i2c_apb_paddr': P('i_i2c_clk', 'bus', 'APB', 'APB address; bits [6:2] select the register (apb_i2c.sv:212)'),
    'i_i2c_apb_penable': P('i_i2c_clk', 'level', 'APB', 'APB enable (access phase)'),
    'i_i2c_apb_psel': P('i_i2c_clk', 'level', 'APB', 'APB select'),
    'i_i2c_apb_pwdata': P('i_i2c_clk', 'bus', 'APB', 'APB write data'),
    'i_i2c_apb_pwrite': P('i_i2c_clk', 'level', 'APB', 'APB write enable'),
    'i_i2c_clk': P('clock', 'clock', 'n/a', 'Core and APB clock (HCLK of apb_i2c)'),
    'i_i2c_pad_scl': P('asynchronous', 'level', PAD, 'SCL pad input; synchronized and filtered in i2c_input_filter'),
    'i_i2c_pad_sda': P('asynchronous', 'level', PAD, 'SDA pad input'),
    'i_i2c_rst_n': P('i_i2c_clk', 'level', 'n/a', 'Core reset, active low, asynchronous assertion; no synchronizer for the release in this module'),
    'o_i2c_apb_prdata': P('i_i2c_clk', 'bus', 'APB', 'APB read data'),
    'o_i2c_apb_pready': P('i_i2c_clk', 'level', 'APB', 'Always 1: every access completes in one beat'),
    'o_i2c_apb_pslverr': P('i_i2c_clk', 'level', 'APB', 'Always 0: no error response'),
    'o_i2c_int': P('i_i2c_clk', 'level', 'level interrupt', 'Interrupt request: irq flag AND ien, registered once (apb_i2c.sv:836-842)'),
    'o_i2c_pad_scl': P('i_i2c_clk', 'level', 'pad interface', 'SCL pad output data; 0 in open-drain modes, the driven level in UFm'),
    'o_i2c_pad_sda': P('i_i2c_clk', 'level', 'pad interface', 'SDA pad output data; 0 in open-drain modes, the driven level in UFm'),
}

INFO['apb_i2c'] = {
    'HCLK': P('clock', 'clock', 'n/a', 'Core and APB clock'),
    'HRESETn': P(H, 'level', 'n/a', 'Asynchronous active-low reset of all registers (FIFO memories are not reset, apb_i2c.sv:549-552)'),
    'PADDR': P(H, 'bus', 'APB', 'Address; [6:2] decoded into 5-bit register index (apb_i2c.sv:212)'),
    'PWDATA': P(H, 'bus', 'APB', 'Write data'),
    'PWRITE': P(H, 'level', 'APB', 'Write enable'),
    'PSEL': P(H, 'level', 'APB', 'Select; setup phase is PSEL without PENABLE'),
    'PENABLE': P(H, 'level', 'APB', 'Access phase; writes and FIFO pops take effect here'),
    'PRDATA': P(H, 'bus', 'APB', 'Read data, combinational on PADDR (apb_i2c.sv:324-380)'),
    'PREADY': P(H, 'level', 'APB', 'Tied to 1'),
    'PSLVERR': P(H, 'level', 'APB', 'Tied to 0'),
    'interrupt_o': P(H, 'level', 'level interrupt', 'irq_flag AND ien, registered'),
    'dma_tx_clr_i': P(H, 'pulse (one core clock)', 'custom request / clear', 'TX DMA clear pulse from m_legacy_i2c_dma_cdc; ends the TX request'),
    'dma_rx_clr_i': P(H, 'pulse (one core clock)', 'custom request / clear', 'RX DMA clear pulse'),
    'dma_tx_req_o': P(H, 'level', 'custom request / clear', 'TX FIFO DMA request (state DMA_REQ AND dma_tx_enable)'),
    'dma_rx_req_o': P(H, 'level', 'custom request / clear', 'RX FIFO DMA request'),
    'scl_pad_i': P('asynchronous', 'level', PAD, 'SCL pad input'),
    'scl_pad_o': P(H, 'level', 'pad interface', 'SCL pad data: 0 unless UFm (apb_i2c.sv:856-857)'),
    'scl_padoen_o': P(H, 'level', 'pad interface', 'SCL output enable, active low; AND of master and slave enables (apb_i2c.sv:860-862)'),
    'sda_pad_i': P('asynchronous', 'level', PAD, 'SDA pad input'),
    'sda_pad_o': P(H, 'level', 'pad interface', 'SDA pad data'),
    'sda_padoen_o': P(H, 'level', 'pad interface', 'SDA output enable, active low'),
}

INFO['i2c_input_filter'] = {
    'clk': P('clock', 'clock', 'n/a', 'Core clock'),
    'nReset': P('clk', 'level', 'n/a', 'Asynchronous active-low reset'),
    'ena': P('clk', 'level', 'custom', 'Core enable (en of i2c_ctrl); clears the legacy filter counter when 0'),
    'timing_en': P('clk', 'level', 'custom', 'Selects the TSP stable-time filter (1) or the legacy majority filter (0)'),
    'clk_cnt': P('clk', 'bus, static', 'custom', 'Prescale value; legacy filter period is clk_cnt[15:2]'),
    't_sp_cnt': P('clk', 'bus, static', 'custom', 'TSP stable time in clock cycles minus one'),
    'scl_i': P('asynchronous', 'level', PAD, 'Raw SCL; passes a two-flop synchronizer (cSCL)'),
    'sda_i': P('asynchronous', 'level', PAD, 'Raw SDA; two-flop synchronizer (cSDA)'),
    'scl_filtered': P('clk', 'level', 'custom', 'Filtered SCL used by the master, the slave; reset value 1'),
    'sda_filtered': P('clk', 'level', 'custom', 'Filtered SDA; reset value 1'),
}

INFO['i2c_master_bit_ctrl'] = {
    'clk': P('clock', 'clock', 'n/a', 'Core clock'),
    'nReset': P('clk', 'level', 'n/a', 'Asynchronous active-low reset'),
    'ena': P('clk', 'level', 'custom', 'Master enable; when 0 the clock divider reloads each cycle'),
    'clk_cnt': P('clk', 'bus, static', 'custom', 'Legacy prescale value (four phases per SCL period)'),
    'timing_en': P('clk', 'level', 'custom', 'Selects programmable timing counters'),
    'cmd': P('clk', 'bus (one-hot)', 'custom command / ack', 'Bit command from the byte controller: START, STOP, WRITE, READ (i2c_master_defines.sv:55-59)'),
    'cmd_ack': P('clk', 'pulse (one core clock)', 'custom command / ack', 'The bit command completed'),
    'busy': P('clk', 'level', 'custom', 'Bus busy: set at START, cleared at STOP condition on the filtered bus'),
    'al': P('clk', 'level', 'custom', 'Arbitration lost: SDA high driven but bus low, or an unrequested STOP'),
    'din': P('clk', 'level', 'custom', 'Bit to send (write) or acknowledge level'),
    'dout': P('clk', 'level', 'custom', 'Bit sampled on the SCL rising edge'),
    'scl_i': P('clk', 'level', 'custom', 'Filtered SCL'),
    'scl_o': P('clk', 'level', 'custom', 'Tied to 0 (open drain); FIXME comment at i2c_master_bit_ctrl.sv:636'),
    'scl_oen': P('clk', 'level', 'custom', 'SCL output enable, active low'),
    'sda_i': P('clk', 'level', 'custom', 'Filtered SDA'),
    'sda_o': P('clk', 'level', 'custom', 'Tied to 0'),
    'sda_oen': P('clk', 'level', 'custom', 'SDA output enable, active low'),
}
INFO['i2c_master_bit_ctrl'].update({k: P('clk', 'bus, static', 'custom', v) for k, v in COMMON_T.items()})

INFO['i2c_master_byte_ctrl'] = {
    'clk': P('clock', 'clock', 'n/a', 'Core clock'),
    'nReset': P('clk', 'level', 'n/a', 'Asynchronous active-low reset'),
    'ena': P('clk', 'level', 'custom', 'Master enable (s_master_en)'),
    'clk_cnt': P('clk', 'bus, static', 'custom', 'Prescale, forwarded to the bit controller'),
    'timing_en': P('clk', 'level', 'custom', 'Timing mode select, forwarded'),
    'start': P('clk', 'level', 'custom command / ack', 'STA bit of the command register; held until the command completes'),
    'stop': P('clk', 'level', 'custom command / ack', 'STO bit; sampled in state ST_ACK and in ST_IDLE (i2c_master_byte_ctrl.sv:181, 311)'),
    'read': P('clk', 'level', 'custom command / ack', 'RD bit'),
    'write': P('clk', 'level', 'custom command / ack', 'WR bit'),
    'ack_in': P('clk', 'level', 'custom command / ack', 'Acknowledge value sent after a read byte (1 = no acknowledge)'),
    'din': P('clk', 'bus', 'custom', 'Byte to send; loaded into the shift register one cycle after go'),
    'cmd_ack': P('clk', 'pulse (one core clock)', 'custom command / ack', 'The whole command (byte plus acknowledge, or STOP) completed'),
    'ack_out': P('clk', 'level', 'custom command / ack', 'Acknowledge bit read from the slave after a write byte (1 = NACK)'),
    'dout': P('clk', 'bus', 'custom', 'Shift register: the received byte after a read'),
    'i2c_busy': P('clk', 'level', 'custom', 'Bus busy from the bit controller'),
    'i2c_al': P('clk', 'level', 'custom', 'Arbitration lost; resets the FSM to idle (i2c_master_byte_ctrl.sv:357-366)'),
    'scl_i': P('clk', 'level', 'custom', 'Filtered SCL'),
    'scl_o': P('clk', 'level', 'custom', 'Tied 0'),
    'scl_oen': P('clk', 'level', 'custom', 'SCL enable, active low'),
    'sda_i': P('clk', 'level', 'custom', 'Filtered SDA'),
    'sda_o': P('clk', 'level', 'custom', 'Tied 0'),
    'sda_oen': P('clk', 'level', 'custom', 'SDA enable, active low'),
}
INFO['i2c_master_byte_ctrl'].update({k: P('clk', 'bus, static', 'custom', v) for k, v in COMMON_T.items()})

INFO['i2c_slave_ctrl'] = {
    'clk': P('clock', 'clock', 'n/a', 'Core clock'),
    'nReset': P('clk', 'level', 'n/a', 'Asynchronous active-low reset'),
    'ena': P('clk', 'level', 'custom', 'Slave enable (s_slave_en: slave mode, no UFm, not owned by a local master)'),
    'stretch_en': P('clk', 'level', 'custom', 'Clock stretching enable'),
    'general_call_en': P('clk', 'level', 'custom', 'Acknowledge address 0x00 for writes'),
    'addr_10bit_en': P('clk', 'level', 'custom', '10-bit address matching'),
    'slave_addr': P('clk', 'bus, static', 'custom', 'Own address; [6:0] for 7-bit, [9:0] for 10-bit'),
    'tx_data': P('clk', 'bus', 'custom', 'Byte to send on a master read (TX register or FIFO head)'),
    'tx_valid': P('clk', 'level', 'custom', 'tx_data holds an unconsumed byte'),
    'rx_pending': P('clk', 'level', 'custom', 'Received data not yet consumed (stretch condition)'),
    'rx_data': P('clk', 'bus', 'custom', 'Last received byte, valid with rx_valid_pulse'),
    'scl_i': P('clk', 'level', 'custom', 'Filtered SCL'),
    'sda_i': P('clk', 'level', 'custom', 'Filtered SDA'),
    'scl_oen': P('clk', 'level', 'custom', 'SCL enable, active low; 0 only while stretching'),
    'sda_oen': P('clk', 'level', 'custom', 'SDA enable, active low; pulls low for ACK and transmitted 0 bits'),
    'addressed': P('clk', 'level', 'custom', 'This slave is addressed'),
    'direction': P('clk', 'level', 'custom', 'Last R/W bit (1 = master read)'),
    'address_match_pulse': P('clk', 'pulse', 'custom', 'Address matched'),
    'general_call_pulse': P('clk', 'pulse', 'custom', 'General call matched'),
    'addr_10_match_pulse': P('clk', 'pulse', 'custom', '10-bit address matched'),
    'rx_valid_pulse': P('clk', 'pulse', 'custom', 'A byte was received'),
    'tx_done_pulse': P('clk', 'pulse', 'custom', 'A byte was sent'),
    'stop_pulse': P('clk', 'pulse', 'custom', 'STOP seen while addressed'),
    'master_nack_pulse': P('clk', 'pulse', 'custom', 'Master did not acknowledge a sent byte'),
    'tx_load_pulse': P('clk', 'pulse', 'custom', 'tx_data was loaded into the shifter (consumed)'),
    'stretch_pulse': P('clk', 'pulse', 'custom', 'Stretching started'),
}

INFO['i2c_ufm_ctrl'] = {
    'clk': P('clock', 'clock', 'n/a', 'Core clock'),
    'nreset': P('clk', 'level', 'n/a', 'Asynchronous active-low reset'),
    'ena': P('clk', 'level', 'custom', 'UFm mode enable; resets the FSM when 0'),
    'cmd_start': P('clk', 'level', 'custom command / ack', 'STA bit'),
    'cmd_stop': P('clk', 'level', 'custom command / ack', 'STO bit'),
    'cmd_write': P('clk', 'level', 'custom command / ack', 'WR bit'),
    'tx_data': P('clk', 'bus', 'custom', 'Byte to send; latched when the command starts'),
    'cmd_done': P('clk', 'pulse', 'custom command / ack', 'The command completed'),
    'busy': P('clk', 'level', 'custom', 'UFm bus owned by this controller'),
    'scl_o': P('clk', 'level', 'push-pull', 'Driven SCL level'),
    'sda_o': P('clk', 'level', 'push-pull', 'Driven SDA level; high in the ninth clock'),
}
INFO['i2c_ufm_ctrl'].update({k: P('clk', 'bus, static', 'custom', v) for k, v in COMMON_T.items()})

INFO['m_legacy_i2c_dma_cdc'] = {
    'i_i2c_clk': P('clock', 'clock', 'n/a', 'Core clock'),
    'i_i2c_rst_n': P('i_i2c_clk', 'level', 'n/a', 'Core reset'),
    'i_dma_aclk': P('clock', 'clock', 'n/a', 'DMA clock'),
    'i_dma_areset_n': P('i_dma_aclk', 'level', 'n/a', 'DMA reset'),
    'i_core_tx_req': P('i_i2c_clk', 'level', 'custom request / clear', 'Held TX request from apb_i2c'),
    'i_core_rx_req': P('i_i2c_clk', 'level', 'custom request / clear', 'Held RX request from apb_i2c'),
    'o_core_tx_clr': P('i_i2c_clk', 'pulse (one core clock)', 'custom request / clear', 'TX clear pulse to apb_i2c'),
    'o_core_rx_clr': P('i_i2c_clk', 'pulse (one core clock)', 'custom request / clear', 'RX clear pulse to apb_i2c'),
    'o_dma_tx_req': P('i_dma_aclk', 'level', 'custom request / clear', 'TX request in the DMA domain'),
    'o_dma_rx_req': P('i_dma_aclk', 'level', 'custom request / clear', 'RX request in the DMA domain'),
    'i_dma_tx_clr': P('i_dma_aclk', 'pulse (rising edge used)', 'custom request / clear', 'DMA acknowledge for TX'),
    'i_dma_rx_clr': P('i_dma_aclk', 'pulse (rising edge used)', 'custom request / clear', 'DMA acknowledge for RX'),
}
INFO['m_legacy_i2c_dma_cdc_channel'] = {
    'i_i2c_clk': P('clock', 'clock', 'n/a', 'Core clock'), 'i_i2c_rst_n': P('i_i2c_clk', 'level', 'n/a', 'Core reset'),
    'i_dma_aclk': P('clock', 'clock', 'n/a', 'DMA clock'), 'i_dma_areset_n': P('i_dma_aclk', 'level', 'n/a', 'DMA reset'),
    'i_core_req': P('i_i2c_clk', 'level', 'custom request / clear', 'Held request level from the core, synchronized by two flops into the DMA domain'),
    'o_core_clr': P('i_i2c_clk', 'pulse (one core clock)', 'custom request / clear', 'One-cycle clear from a toggle round trip'),
    'o_dma_req': P('i_dma_aclk', 'level', 'custom request / clear', 'Request while state is DMA_REQ and the synchronized request is high (m_legacy_i2c_dma_cdc.sv:105-106)'),
    'i_dma_clr': P('i_dma_aclk', 'pulse (rising edge used)', 'custom request / clear', 'Acknowledge; its rising edge toggles clr_toggle_dma'),
}
INFO['m_legacy_i2c_misc'] = {
    'i_i2c_pad_scl_oen_n': P('i2c_clk', 'level', 'pad interface', 'Active-low SCL enable from the core'),
    'i_i2c_pad_sda_oen_n': P('i2c_clk', 'level', 'pad interface', 'Active-low SDA enable from the core'),
    'o_i2c_pad_scl_oe': P('i2c_clk', 'level', 'pad interface', 'Active-high SCL enable (inversion)'),
    'o_i2c_pad_sda_oe': P('i2c_clk', 'level', 'pad interface', 'Active-high SDA enable (inversion)'),
}

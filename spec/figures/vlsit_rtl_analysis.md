# I2C IP RTL Analysis (level 2)

Skill: `vlsit-rtl-hierarchy-diagram`. Date: 2026-11-18. Facts proven by RTL and interpretation are labeled; every line number refers to the files named in 1.

## 1. Scope and evidence

- RTL root given by the user: `C:\HQuan\002_LEGACY\003_LEGACY_IPDesign\015_I2C\logical`. The sub-folder `emacs\` holds a second copy of the wrapper and was excluded on the user's instruction. The analysis ran on `work\lint_modified`, a byte-identical copy of the ten `logical\*.sv` files (compared with `cmp`; no difference), so that the copy of the wrapper in `emacs\` is not counted twice.
- Selected top: `m_legacy_i2c_wrap` (named by the user; the only module that no other module instantiates). Selected diagram level **N = 2** (chosen by the user on 2026-11-18; the hierarchy reaches depth 3 through the bit controller, which is listed in 2 but not drawn).
- Files inspected: `m_legacy_i2c_wrap.sv`, `apb_i2c.sv` (modified RTL with the `i2c_burst` feature), `i2c_input_filter.sv`, `i2c_master_byte_ctrl.sv`, `i2c_master_bit_ctrl.sv` (instance only), `i2c_ufm_ctrl.sv`, `i2c_slave_ctrl.sv`, `m_legacy_i2c_dma_cdc.sv` (contains `m_legacy_i2c_dma_cdc` and `m_legacy_i2c_dma_cdc_channel`), `m_legacy_i2c_misc.sv`, `i2c_master_defines.sv`.
- Configuration: no `ifdef` selects hierarchy; the parameter `PARA_APB_ADDR_WIDTH` is 16 by default (`m_legacy_i2c_wrap.sv:31`) and `APB_ADDR_WIDTH` of the core takes it. Evidence level: static analysis only; no simulation was used for this analysis (the behavior was verified separately in `rtl_ip_report.md`, section 9).
- Children at level 2 (`i2c_input_filter`, `i2c_master_byte_ctrl`, `i2c_ufm_ctrl`, `i2c_slave_ctrl`, the two DMA channels) are drawn as blocks and marked not expanded. Their function was read from their RTL (ports, state machines, comments), not from their names.

## 2. Hierarchy

| Depth | Instance | Module | File:line | Parent | Notes |
|---|---|---|---|---|---|
| 0 | TOP | m_legacy_i2c_wrap | m_legacy_i2c_wrap.sv:30 | - | no own logic (instances and wires only) |
| 1 | u_apb_i2c | apb_i2c | m_legacy_i2c_wrap.sv:104 | TOP | parameter APB_ADDR_WIDTH = PARA_APB_ADDR_WIDTH; large own logic (functional groups) |
| 2 | input_filter | i2c_input_filter | apb_i2c.sv:803 | u_apb_i2c | own logic; not expanded (level N reached) |
| 2 | byte_controller | i2c_master_byte_ctrl | apb_i2c.sv:818 | u_apb_i2c | own logic and a child; not expanded |
| 3 | bit_controller | i2c_master_bit_ctrl | i2c_master_byte_ctrl.sv:153 | byte_controller | below level N; listed only |
| 2 | ufm_controller | i2c_ufm_ctrl | apb_i2c.sv:854 | u_apb_i2c | own logic; not expanded |
| 2 | slave_controller | i2c_slave_ctrl | apb_i2c.sv:878 | u_apb_i2c | own logic; not expanded |
| 1 | u_legacy_i2c_dma_cdc | m_legacy_i2c_dma_cdc | m_legacy_i2c_wrap.sv:132 | TOP | no own logic (two instances) |
| 2 | u_tx | m_legacy_i2c_dma_cdc_channel | m_legacy_i2c_dma_cdc.sv:36 | u_legacy_i2c_dma_cdc | own logic (state machine, synchronizers); not expanded |
| 2 | u_rx | m_legacy_i2c_dma_cdc_channel | m_legacy_i2c_dma_cdc.sv:47 | u_legacy_i2c_dma_cdc | same module as u_tx, separate instance |
| 1 | u_legacy_i2c_misc | m_legacy_i2c_misc | m_legacy_i2c_wrap.sv:147 | TOP | own logic: two inverters (fewer than two functional groups, not expanded) |

## 3. Module functions

| Module | Main function (from RTL) | Key state / datapath / control | Instances | Instance-specific role |
|---|---|---|---|---|
| m_legacy_i2c_wrap | Integration wrapper: connects the core, the DMA clock-domain adapter and the pad glue | wires only | TOP | none |
| apb_i2c | I2C core with APB register file, two 8-byte FIFOs, burst engine, master, UFm master and slave controllers | register bank, FIFO memories and pointers, command register, burst counter, DMA FSMs, status and interrupt flags | u_apb_i2c | the only core instance |
| i2c_input_filter | Two-flip-flop synchronizer plus majority filter (legacy) or programmed spike filter (timing mode) for SCL and SDA | synchronizer registers, filter counters (`i2c_input_filter.sv:30-100`) | input_filter | shared by master and slave paths |
| i2c_master_byte_ctrl | Master byte sequencer on top of the bit controller | byte state machine, shift register, bit counter | byte_controller | the standard and fast mode master |
| i2c_ufm_ctrl | Ultra Fast-mode push-pull write master | three-part FSM (next state, state memory, outputs) | ufm_controller | the UFm master |
| i2c_slave_ctrl | Slave protocol engine, 7-bit and 10-bit address, general call, clock stretching | FSM with combinational next-state block (`:110`) and registered datapath (`:492`) | slave_controller | the slave |
| m_legacy_i2c_dma_cdc | Two handshake channels | none (instances only) | u_legacy_i2c_dma_cdc | none |
| m_legacy_i2c_dma_cdc_channel | Request/clear handshake between the core clock and the DMA clock | 4-state FSM in the DMA domain, two-flop synchronizers, toggle round trip (`m_legacy_i2c_dma_cdc.sv:60-189`) | u_tx, u_rx | TX FIFO request (u_tx) and RX FIFO request (u_rx), identical |
| m_legacy_i2c_misc | Active-low to active-high enable inversion | two assigns (`:29-30`) | u_legacy_i2c_misc | pad enable glue |

### 3a. Functional groups (modules with own logic, RHD-080..085)

Only `apb_i2c` is expanded: the other modules with own logic either sit at level N (children) or form fewer than two groups (`m_legacy_i2c_misc`). Statements outside the two groups are declarations and the four instances (`apb_i2c.sv:801-906`).

| Module | Group | Function | Constructs and line ranges | State elements | Signals driven | Inputs | Outputs | Merge note |
|---|---|---|---|---|---|---|---|---|
| apb_i2c | FA: Control, status and interrupt | APB register file and read mux, command register, mode and role decode, master burst engine with sticky error flags, bus-ownership and RX-source tracking, slave and master status registers, interrupt flag, pad mux | `apb_i2c.sv:242-434` (address decode, clock counter, register write, command register, read mux, command decode), `:553-567` (mode decode), `:569-658` (burst, sticky flags), `:753-799` (ownership, RX source, slave TX valid), `:908-1011` (stretch, slave status, status and interrupt, pad mux, APB response) | r_pre, r_ctrl, r_tx, timing registers, slave registers, FIFO control registers, r_burst, r_cmd, r_clks, burst counters and flags, sticky flags, master_owner, rx_source_slave, slave_tx_valid, r_slave_status, al, rxack, tip, irq_flag, interrupt_o | PRDATA, PREADY, PSLVERR, interrupt_o, scl/sda pad data and enables, controller configuration and commands | APB request, FIFO status and flags, controller results, slave events | FLT, BCFG, UCFG, SCFG, OEN, FCT, o_i2c_int, o_i2c_pad_scl, o_i2c_pad_sda, APB response | Merged by functional affinity (host-visible control and status) from nine candidate groups; see the table below. |
| apb_i2c | FD: FIFOs and DMA request | TX and RX 8-byte FIFOs with pointers, counts, read-data stage, watermarks and status word, master-command blocking, transmit data selection, two DMA request state machines | `apb_i2c.sv:436-552` (strobes, flush, flags, push and pop, watermark, DMA levels and state machines, FIFO status, command block), `:660-751` (pointer and count registers, storage, watermark delay) | tx/rx pointers and counts, tx_fifo_mem, rx_fifo_mem, rx_fifo_read_data, watermark delay registers, DMA clear synchronizers and DMA state registers | tx_data_path, slave_tx_data_valid, slave_rx_pending, fifo_status, watermarks, DMA requests | APB access strobes, control from FA, controller results | TXD, SQ, FST, DMTX, DMRX | Merged from FIFO and DMA candidates. |

Candidate functional groups before the merge (the two groups above are unions of these, partition by function, 11 candidates reduced to 2 by affinity because 11 exceeds the limit of 10 and because a finer split makes the diagram unreadable: a trial with four groups produced 33 connectors and 73 crossings):

| Candidate | Lines | Joined into |
|---|---|---|
| Register write | 256-325 | FA |
| Command register | 327-365, 429-434 | FA |
| Read mux and APB response | 367-426, 1010-1011 | FA |
| Clock status counter | 248-254 | FA |
| Mode and role decode | 553-567 | FA |
| Master burst and sticky flags | 569-658 | FA |
| Bus ownership, RX source, slave TX valid | 753-799 | FA |
| Slave status register | 908-952 | FA |
| Status, interrupt, pad mux | 954-1008 | FA |
| TX and RX FIFOs, status word, command block | 436-476, 536-552, 660-751 | FD |
| DMA request state machines | 478-535 | FD |

## 4. Signal analysis (per inter-block connection)

Level or pulse is justified by the RTL: a signal is a pulse when it is a one-cycle assignment or an edge detector output (names ending in `_pulse` are assigned from one-cycle events in `i2c_slave_ctrl`; `cmd_ack` clears the command bits at `apb_i2c.sv:360`); registered values held until written are levels.

| Interface | Signals at the source -> signals at the destination | Src -> dst | Type | Evidence |
|---|---|---|---|---|
| CLK | i_i2c_clk (clock; HCLK of the core, clk/clk of the children, i_i2c_clk of the CDC); i_i2c_rst_n (active-low asynchronous reset; HRESETn, nReset, nreset, i_i2c_rst_n) | outside (clock and reset source) -> IF, BC, UC, SC, FA, FD, TXC, RXC | clock/reset | m_legacy_i2c_wrap.sv:120-121, 133-134 |
| DCLK | i_i2c_dma_aclk (clock; i_dma_aclk); i_i2c_dma_areset_n (active-low asynchronous reset; i_dma_areset_n) | outside (clock and reset source) -> TXC, RXC | clock/reset | m_legacy_i2c_wrap.sv:135-136 |
| APB | master -> slave: i_i2c_apb_paddr[PARA_APB_ADDR_WIDTH-1:0] (PADDR, address, level), i_i2c_apb_pwdata[31:0] (PWDATA, data), i_i2c_apb_pwrite (PWRITE), i_i2c_apb_psel (PSEL), i_i2c_apb_penable (PENABLE); slave -> master: o_i2c_apb_prdata[31:0] (PRDATA, data), o_i2c_apb_pready (PREADY, constant 1), o_i2c_apb_pslverr (PSLVERR, constant 0) | outside (APB master) -> FA, FD (FA decodes and answers; FD taps the access strobes and write data of the FIFO data and control registers) | standard | m_legacy_i2c_wrap.sv:109-126; apb_i2c.sv:242, 277, 436-441, 445, 910 |
| o_i2c_int | o_i2c_int (level, registered; high while the pending flag is set and the interrupt enable bit is set) | FA -> outside | control, status, data or event | apb_i2c.sv:977-983 |
| i_i2c_pad_scl | i_i2c_pad_scl (level, asynchronous to the core clock) | outside (pad) -> IF | control, status, data or event | m_legacy_i2c_wrap.sv:129 |
| i_i2c_pad_sda | i_i2c_pad_sda (level, asynchronous to the core clock) | outside (pad) -> IF | control, status, data or event | m_legacy_i2c_wrap.sv:130 |
| o_i2c_pad_scl | o_i2c_pad_scl (level; pad mux output, constant 0 when neither controller drives) | FA -> outside (pad) | control, status, data or event | m_legacy_i2c_wrap.sv:115; apb_i2c.sv:999-1000 |
| o_i2c_pad_sda | o_i2c_pad_sda (level; pad mux output, constant 0 when neither controller drives) | FA -> outside (pad) | control, status, data or event | m_legacy_i2c_wrap.sv:117; apb_i2c.sv:1001-1002 |
| o_i2c_pad_scl_oe | o_i2c_pad_scl_oe (level, active high, inverse of the core enable) | MISC -> outside (pad) | control, status, data or event | m_legacy_i2c_misc.sv:29 |
| o_i2c_pad_sda_oe | o_i2c_pad_sda_oe (level, active high, inverse of the core enable) | MISC -> outside (pad) | control, status, data or event | m_legacy_i2c_misc.sv:30 |
| o_i2c_dma_tx_req | o_i2c_dma_tx_req (level, DMA clock domain; high in the request state while the synchronized core request is high) | TXC -> outside (DMA controller) | handshake | m_legacy_i2c_dma_cdc.sv:105 |
| i_i2c_dma_tx_clr | i_i2c_dma_tx_clr (pulse, DMA clock domain; a rising edge is detected, one beat completed) | outside (DMA controller) -> TXC | handshake | m_legacy_i2c_dma_cdc.sv:104 |
| o_i2c_dma_rx_req | o_i2c_dma_rx_req (level, DMA clock domain) | RXC -> outside (DMA controller) | handshake | m_legacy_i2c_dma_cdc.sv:105 |
| i_i2c_dma_rx_clr | i_i2c_dma_rx_clr (pulse, DMA clock domain) | outside (DMA controller) -> RXC | handshake | m_legacy_i2c_dma_cdc.sv:104 |
| FLT | FA -> IF: clk_cnt[15:0] (r_pre, level), t_sp_cnt[15:0] (r_tsp, level), ena (s_core_en, level), timing_en (s_timing_en, level) | FA -> IF | control, status, data or event | apb_i2c.sv:803-815 |
| FBUS | IF -> BC and IF -> SC: scl_filtered (level, synchronized), sda_filtered (level, synchronized) | IF -> BC, SC | control, status, data or event | apb_i2c.sv:813-814, 844, 847, 891-892 |
| BCFG | FA -> BC: ena (s_master_en, level), clk_cnt[15:0] (r_pre), timing_en (level), t_low_cnt, t_high_cnt, t_hd_sta_cnt, t_su_sta_cnt, t_hd_dat_cnt, t_su_sto_cnt, t_buf_cnt (each 16 bit, level), start (sta, level command bit), stop (sto gated by the burst, level), read (rd gated by the burst, level), write (wr gated by the burst, level), ack_in (burst-aware acknowledge, level), din is carried by TXD | FA -> BC | handshake | apb_i2c.sv:818-837 |
| UCFG | FA -> UC: ena (s_ufm_mode, level), cmd_start (sta), cmd_stop (sto), cmd_write (wr), t_low_cnt, t_high_cnt, t_hd_sta_cnt, t_su_sta_cnt, t_hd_dat_cnt, t_su_sto_cnt, t_buf_cnt (each 16 bit, level); tx_data is carried by TXD | FA -> UC | handshake | apb_i2c.sv:854-868 |
| SCFG | FA -> SC: ena (s_slave_en, level), stretch_en (level), general_call_en (level), addr_10bit_en (level), slave_addr[9:0] (level) | FA -> SC | control, status, data or event | apb_i2c.sv:878-888 |
| MST | BC -> FA: cmd_ack (master_done, one-cycle pulse), ack_out (s_irxack, level held after each byte), i2c_busy (master_busy, level), i2c_al (master_al, level; duration set inside the child), scl_o, scl_oen, sda_o, sda_oen (level); BC -> FA and BC -> FD: dout[7:0] (s_master_rx, data) | BC -> FA (all signals), BC -> FD (dout only) | handshake | apb_i2c.sv:838-849, 565-567, 735 |
| UST | UC -> FA: cmd_done (ufm_done, pulse), busy (ufm_busy, level), scl_o (ufm_scl_o, level), sda_o (ufm_sda_o, level) | UC -> FA | handshake | apb_i2c.sv:869-872, 565, 999-1008 |
| SLV | SC -> FA and SC -> FD: rx_data[7:0] (s_slave_rx, data), rx_valid_pulse (pulse), tx_load_pulse (pulse); SC -> FA only: address_match_pulse, general_call_pulse, addr_10_match_pulse, tx_done_pulse, stop_pulse, master_nack_pulse, stretch_pulse (all pulses, folded into sticky flags), addressed (level), direction (level), scl_oen, sda_oen (level, active-low enables) | SC -> FA (all signals), SC -> FD (rx_data, rx_valid_pulse, tx_load_pulse) | control, status, data or event | apb_i2c.sv:890, 895-905, 912-952 |
| TXD | FD -> BC (din), FD -> UC (tx_data), FD -> SC (tx_data): tx_data_path[7:0] (data, level; the FIFO head when the TX FIFO is enabled, else the single TX register) | FD -> BC, UC, SC | control, status, data or event | apb_i2c.sv:458, 838, 861, 887 |
| SQ | FD -> SC: tx_valid (slave_tx_data_valid, level), rx_pending (slave_rx_pending, level) | FD -> SC | handshake | apb_i2c.sv:459-462, 889 |
| FCT | FA -> FD: r_tx[7:0] (TX register, data), r_tx_fifo_ctrl[7:0], r_rx_fifo_ctrl[7:0] (level), s_core_en, s_master_en, s_slave_en, s_ufm_mode (level), s_done (pulse, selected master or UFm done), rd, wr (level command bits), burst_flush_tx (pulse), slave_tx_valid (level), r_slave_status[7] (level, RX valid flag) | FA -> FD | control, status, data or event | apb_i2c.sv:443-476, 480-481, 593 |
| FST | FD -> FA: fifo_status[15:0], rx_fifo_data[7:0], rx_fifo_read_data[7:0], tx_fifo_empty, tx_fifo_full, rx_fifo_empty, rx_fifo_full, tx_watermark, rx_watermark (level), fifo_irq_pulse (pulse), master_cmd_blocked (level), tx_fifo_flush_apb, rx_fifo_flush (one-cycle strobes from the APB access) | FD -> FA | control, status, data or event | apb_i2c.sv:417, 456-457, 539-548, 552 |
| DMTX | FD -> TXC: dma_tx_req_o to i_core_tx_req (level); TXC -> FD: o_core_tx_clr to dma_tx_clr_i (pulse, one core clock) | FD -> TXC (request), TXC -> FD (clear) | handshake | m_legacy_i2c_wrap.sv:127, 137, 139; apb_i2c.sv:486, 489-504 |
| DMRX | FD -> RXC: dma_rx_req_o to i_core_rx_req (level); RXC -> FD: o_core_rx_clr to dma_rx_clr_i (pulse, one core clock) | FD -> RXC (request), RXC -> FD (clear) | handshake | m_legacy_i2c_wrap.sv:128, 138, 140; apb_i2c.sv:487, 506-521 |
| OEN | FA -> MISC: scl_padoen_o to i_i2c_pad_scl_oen_n (level, active low), sda_padoen_o to i_i2c_pad_sda_oen_n (level, active low) | FA -> MISC | control, status, data or event | m_legacy_i2c_wrap.sv:116, 118, 148-149; apb_i2c.sv:1003-1008 |

## 5. Interface classification

| Interface | Category | Protocol and version | Active side -> passive side, with evidence | Mandatory signals present | Missing | Evidence |
|---|---|---|---|---|---|---|
| CLK | custom (clock/reset) | none | outside (clock and reset source) -> IF, BC, UC, SC, FA, FD, TXC, RXC | n/a | n/a | m_legacy_i2c_wrap.sv:120-121, 133-134 |
| DCLK | custom (clock/reset) | none | outside (clock and reset source) -> TXC, RXC | n/a | n/a | m_legacy_i2c_wrap.sv:135-136 |
| APB | standard (protocol-like) | AMBA APB, PREADY and PSLVERR present, so APB3 level; no PPROT or PSTRB, so not APB4 | outside APB master -> FA and FD. The core completes every access in two phases without wait states (PREADY constant 1, `apb_i2c.sv:1010`); register writes happen when PSEL, PENABLE and PWRITE are high (`:277`) | PSEL, PENABLE, PADDR, PWRITE, PWDATA, PRDATA | PPROT, PSTRB (optional); PSLVERR is tied to 0, never signals an error | `apb_i2c.sv:277, 436-441, 1010-1011` |
| o_i2c_int | custom (interrupt) | none | FA -> outside | n/a | n/a | apb_i2c.sv:977-983 |
| i_i2c_pad_scl | custom (dedicated pin) | none | outside (pad) -> IF | n/a | n/a | m_legacy_i2c_wrap.sv:129 |
| i_i2c_pad_sda | custom (dedicated pin) | none | outside (pad) -> IF | n/a | n/a | m_legacy_i2c_wrap.sv:130 |
| o_i2c_pad_scl | custom (dedicated pin) | none | FA -> outside (pad) | n/a | n/a | m_legacy_i2c_wrap.sv:115; apb_i2c.sv:999-1000 |
| o_i2c_pad_sda | custom (dedicated pin) | none | FA -> outside (pad) | n/a | n/a | m_legacy_i2c_wrap.sv:117; apb_i2c.sv:1001-1002 |
| o_i2c_pad_scl_oe | custom (dedicated pin) | none | MISC -> outside (pad) | n/a | n/a | m_legacy_i2c_misc.sv:29 |
| o_i2c_pad_sda_oe | custom (dedicated pin) | none | MISC -> outside (pad) | n/a | n/a | m_legacy_i2c_misc.sv:30 |
| o_i2c_dma_tx_req | handshake (request; clear is i_i2c_dma_tx_clr) | none | TXC -> outside (DMA controller) | n/a | n/a | m_legacy_i2c_dma_cdc.sv:105 |
| i_i2c_dma_tx_clr | handshake (clear; request is o_i2c_dma_tx_req) | none | outside (DMA controller) -> TXC | n/a | n/a | m_legacy_i2c_dma_cdc.sv:104 |
| o_i2c_dma_rx_req | handshake (request; clear is i_i2c_dma_rx_clr) | none | RXC -> outside (DMA controller) | n/a | n/a | m_legacy_i2c_dma_cdc.sv:105 |
| i_i2c_dma_rx_clr | handshake (clear; request is o_i2c_dma_rx_req) | none | outside (DMA controller) -> RXC | n/a | n/a | m_legacy_i2c_dma_cdc.sv:104 |
| FLT | custom (control) | none | FA -> IF | n/a | n/a | apb_i2c.sv:803-815 |
| FBUS | custom (data path) | none | IF -> BC, SC | n/a | n/a | apb_i2c.sv:813-814, 844, 847, 891-892 |
| BCFG | handshake (command side; done is cmd_ack in MST) | none | FA -> BC | n/a | n/a | apb_i2c.sv:818-837 |
| UCFG | handshake (command side; done is cmd_done in UST) | none | FA -> UC | n/a | n/a | apb_i2c.sv:854-868 |
| SCFG | custom (control) | none | FA -> SC | n/a | n/a | apb_i2c.sv:878-888 |
| MST | handshake (done side of BCFG) with pad outputs | none | BC -> FA (all signals), BC -> FD (dout only) | n/a | n/a | apb_i2c.sv:838-849, 565-567, 735 |
| UST | handshake (done side of UCFG) with pad outputs | none | UC -> FA | n/a | n/a | apb_i2c.sv:869-872, 565, 999-1008 |
| SLV | custom (event pulses, data, pad enables) | none | SC -> FA (all signals), SC -> FD (rx_data, rx_valid_pulse, tx_load_pulse) | n/a | n/a | apb_i2c.sv:890, 895-905, 912-952 |
| TXD | custom (data path) | none | FD -> BC, UC, SC | n/a | n/a | apb_i2c.sv:458, 838, 861, 887 |
| SQ | handshake (valid / pending) | none | FD -> SC | n/a | n/a | apb_i2c.sv:459-462, 889 |
| FCT | custom (control) | none | FA -> FD | n/a | n/a | apb_i2c.sv:443-476, 480-481, 593 |
| FST | custom (status, data) | none | FD -> FA | n/a | n/a | apb_i2c.sv:417, 456-457, 539-548, 552 |
| DMTX | handshake (request / clear) | none | FD -> TXC (request), TXC -> FD (clear) | n/a | n/a | m_legacy_i2c_wrap.sv:127, 137, 139; apb_i2c.sv:486, 489-504 |
| DMRX | handshake (request / clear) | none | FD -> RXC (request), RXC -> FD (clear) | n/a | n/a | m_legacy_i2c_wrap.sv:128, 138, 140; apb_i2c.sv:487, 506-521 |
| OEN | custom (control) | none | FA -> MISC | n/a | n/a | m_legacy_i2c_wrap.sv:116, 118, 148-149; apb_i2c.sv:1003-1008 |

## 6. Signal groups (with mnemonics, RHD-059)

| Mnemonic | Interface name | Catalog match | Endpoints | Signals | Active -> passive |
|---|---|---|---|---|---|
| CLK | Clock and reset, I2C domain | Clock/reset interface | outside (clock and reset source) -> IF, BC, UC, SC, FA, FD, TXC, RXC | i_i2c_clk (clock; HCLK of the core, clk/clk of the children, i_i2c_clk of the CDC); i_i2c_rst_n (active-low asynchronous reset; HRESETn, nReset, nreset, i_i2c_rst_n) | outside (clock and reset source) -> IF, BC, UC, SC, FA, FD, TXC, RXC |
| DCLK | Clock and reset, DMA domain | Clock/reset interface | outside (clock and reset source) -> TXC, RXC | i_i2c_dma_aclk (clock; i_dma_aclk); i_i2c_dma_areset_n (active-low asynchronous reset; i_dma_areset_n) | outside (clock and reset source) -> TXC, RXC |
| APB | APB host bus (APB3 style, no PPROT or PSTRB) | APB interface | outside (APB master) -> FA, FD (FA decodes and answers; FD taps the access strobes and write data of the FIFO data and control registers) | master -> slave: i_i2c_apb_paddr[PARA_APB_ADDR_WIDTH-1:0] (PADDR, address, level), i_i2c_apb_pwdata[31:0] (PWDATA, data), i_i2c_apb_pwrite (PWRITE), i_i2c_apb_psel (PSEL), i_i2c_apb_penable (PENABLE); slave -> master: o_i2c_apb_prdata[31:0] (PRDATA, data), o_i2c_apb_pready (PREADY, constant 1), o_i2c_apb_pslverr (PSLVERR, constant 0) | outside (APB master) -> FA, FD (FA decodes and answers; FD taps the access strobes and write data of the FIFO data and control registers) |
| o_i2c_int | Interrupt request | Interrupt interface | FA -> outside | o_i2c_int (level, registered; high while the pending flag is set and the interrupt enable bit is set) | FA -> outside |
| i_i2c_pad_scl | SCL line input pin | Dedicated pin / handshake (RHD-100) | outside (pad) -> IF | i_i2c_pad_scl (level, asynchronous to the core clock) | outside (pad) -> IF |
| i_i2c_pad_sda | SDA line input pin | Dedicated pin / handshake (RHD-100) | outside (pad) -> IF | i_i2c_pad_sda (level, asynchronous to the core clock) | outside (pad) -> IF |
| o_i2c_pad_scl | SCL output data pin | Dedicated pin / handshake (RHD-100) | FA -> outside (pad) | o_i2c_pad_scl (level; pad mux output, constant 0 when neither controller drives) | FA -> outside (pad) |
| o_i2c_pad_sda | SDA output data pin | Dedicated pin / handshake (RHD-100) | FA -> outside (pad) | o_i2c_pad_sda (level; pad mux output, constant 0 when neither controller drives) | FA -> outside (pad) |
| o_i2c_pad_scl_oe | SCL output enable pin | Dedicated pin / handshake (RHD-100) | MISC -> outside (pad) | o_i2c_pad_scl_oe (level, active high, inverse of the core enable) | MISC -> outside (pad) |
| o_i2c_pad_sda_oe | SDA output enable pin | Dedicated pin / handshake (RHD-100) | MISC -> outside (pad) | o_i2c_pad_sda_oe (level, active high, inverse of the core enable) | MISC -> outside (pad) |
| o_i2c_dma_tx_req | DMA TX request | Dedicated pin / handshake (RHD-100) | TXC -> outside (DMA controller) | o_i2c_dma_tx_req (level, DMA clock domain; high in the request state while the synchronized core request is high) | TXC -> outside (DMA controller) |
| i_i2c_dma_tx_clr | DMA TX clear | Dedicated pin / handshake (RHD-100) | outside (DMA controller) -> TXC | i_i2c_dma_tx_clr (pulse, DMA clock domain; a rising edge is detected, one beat completed) | outside (DMA controller) -> TXC |
| o_i2c_dma_rx_req | DMA RX request | Dedicated pin / handshake (RHD-100) | RXC -> outside (DMA controller) | o_i2c_dma_rx_req (level, DMA clock domain) | RXC -> outside (DMA controller) |
| i_i2c_dma_rx_clr | DMA RX clear | Dedicated pin / handshake (RHD-100) | outside (DMA controller) -> RXC | i_i2c_dma_rx_clr (pulse, DMA clock domain) | outside (DMA controller) -> RXC |
| FLT | Input filter configuration | Control interface | FA -> IF | FA -> IF: clk_cnt[15:0] (r_pre, level), t_sp_cnt[15:0] (r_tsp, level), ena (s_core_en, level), timing_en (s_timing_en, level) | FA -> IF |
| FBUS | Filtered bus lines | Data path interface | IF -> BC, SC | IF -> BC and IF -> SC: scl_filtered (level, synchronized), sda_filtered (level, synchronized) | IF -> BC, SC |
| BCFG | Master byte-controller command and configuration | (proposed group) command and configuration | FA -> BC | FA -> BC: ena (s_master_en, level), clk_cnt[15:0] (r_pre), timing_en (level), t_low_cnt, t_high_cnt, t_hd_sta_cnt, t_su_sta_cnt, t_hd_dat_cnt, t_su_sto_cnt, t_buf_cnt (each 16 bit, level), start (sta, level command bit), stop (sto gated by the burst, level), read (rd gated by the burst, level), write (wr gated by the burst, level), ack_in (burst-aware acknowledge, level), din is carried by TXD | FA -> BC |
| UCFG | UFm controller command and configuration | (proposed group) command and configuration | FA -> UC | FA -> UC: ena (s_ufm_mode, level), cmd_start (sta), cmd_stop (sto), cmd_write (wr), t_low_cnt, t_high_cnt, t_hd_sta_cnt, t_su_sta_cnt, t_hd_dat_cnt, t_su_sto_cnt, t_buf_cnt (each 16 bit, level); tx_data is carried by TXD | FA -> UC |
| SCFG | Slave controller configuration | Control interface | FA -> SC | FA -> SC: ena (s_slave_en, level), stretch_en (level), general_call_en (level), addr_10bit_en (level), slave_addr[9:0] (level) | FA -> SC |
| MST | Master result and pad drive | (proposed group) command/done pair with pad outputs | BC -> FA (all signals), BC -> FD (dout only) | BC -> FA: cmd_ack (master_done, one-cycle pulse), ack_out (s_irxack, level held after each byte), i2c_busy (master_busy, level), i2c_al (master_al, level; duration set inside the child), scl_o, scl_oen, sda_o, sda_oen (level); BC -> FA and BC -> FD: dout[7:0] (s_master_rx, data) | BC -> FA (all signals), BC -> FD (dout only) |
| UST | UFm result and pad drive | (proposed group) command/done pair with pad outputs | UC -> FA | UC -> FA: cmd_done (ufm_done, pulse), busy (ufm_busy, level), scl_o (ufm_scl_o, level), sda_o (ufm_sda_o, level) | UC -> FA |
| SLV | Slave events, receive data and pad drive | (proposed group) slave event pulses | SC -> FA (all signals), SC -> FD (rx_data, rx_valid_pulse, tx_load_pulse) | SC -> FA and SC -> FD: rx_data[7:0] (s_slave_rx, data), rx_valid_pulse (pulse), tx_load_pulse (pulse); SC -> FA only: address_match_pulse, general_call_pulse, addr_10_match_pulse, tx_done_pulse, stop_pulse, master_nack_pulse, stretch_pulse (all pulses, folded into sticky flags), addressed (level), direction (level), scl_oen, sda_oen (level, active-low enables) | SC -> FA (all signals), SC -> FD (rx_data, rx_valid_pulse, tx_load_pulse) |
| TXD | Transmit data path | Data path interface | FD -> BC, UC, SC | FD -> BC (din), FD -> UC (tx_data), FD -> SC (tx_data): tx_data_path[7:0] (data, level; the FIFO head when the TX FIFO is enabled, else the single TX register) | FD -> BC, UC, SC |
| SQ | Slave transmit and receive qualifiers | Handshake interface | FD -> SC | FD -> SC: tx_valid (slave_tx_data_valid, level), rx_pending (slave_rx_pending, level) | FD -> SC |
| FCT | FIFO and DMA control | Control interface | FA -> FD | FA -> FD: r_tx[7:0] (TX register, data), r_tx_fifo_ctrl[7:0], r_rx_fifo_ctrl[7:0] (level), s_core_en, s_master_en, s_slave_en, s_ufm_mode (level), s_done (pulse, selected master or UFm done), rd, wr (level command bits), burst_flush_tx (pulse), slave_tx_valid (level), r_slave_status[7] (level, RX valid flag) | FA -> FD |
| FST | FIFO status and read data | Status interface | FD -> FA | FD -> FA: fifo_status[15:0], rx_fifo_data[7:0], rx_fifo_read_data[7:0], tx_fifo_empty, tx_fifo_full, rx_fifo_empty, rx_fifo_full, tx_watermark, rx_watermark (level), fifo_irq_pulse (pulse), master_cmd_blocked (level), tx_fifo_flush_apb, rx_fifo_flush (one-cycle strobes from the APB access) | FD -> FA |
| DMTX | TX FIFO DMA handshake (core side) | Handshake interface | FD -> TXC (request), TXC -> FD (clear) | FD -> TXC: dma_tx_req_o to i_core_tx_req (level); TXC -> FD: o_core_tx_clr to dma_tx_clr_i (pulse, one core clock) | FD -> TXC (request), TXC -> FD (clear) |
| DMRX | RX FIFO DMA handshake (core side) | Handshake interface | FD -> RXC (request), RXC -> FD (clear) | FD -> RXC: dma_rx_req_o to i_core_rx_req (level); RXC -> FD: o_core_rx_clr to dma_rx_clr_i (pulse, one core clock) | FD -> RXC (request), RXC -> FD (clear) |
| OEN | Active-low pad enables | Control interface | FA -> MISC | FA -> MISC: scl_padoen_o to i_i2c_pad_scl_oen_n (level, active low), sda_padoen_o to i_i2c_pad_sda_oen_n (level, active low) | FA -> MISC |

Ungrouped signals: none. Signals that stay inside one functional group are not interfaces.

Proposed groups (RHD-078): a command-and-configuration group of a controller (BCFG, UCFG), a command-done-and-pad-drive result group (MST, UST) and a slave event-pulse group (SLV); none is in the catalog `reference/vlsit_interface_groups.md`; see the question at the end of the delivery report.

## 7. Conditional and unresolved items

- The bit controller (`i2c_master_bit_ctrl`, depth 3) is not drawn at N = 2; its signals reach the byte controller only, so no interface is missing at level 2.
- The duration of `i2c_al` (level or pulse) is decided inside the not-expanded byte controller; the interface table marks it as 'duration set inside the child'.
- The slave pad enable is read twice in the core (pad mux and clock-stretch indication); both uses belong to FA, so one connector SLV carries it.
- The CLK tree has eight sinks (the clocked blocks); the pad glue `m_legacy_i2c_misc` has no clock and no reset.
- Level N = 2 stops at the DMA channels and the four controllers; their internal behavior is summarized in the block table only.
- Library hash: `rule.md` RHD-096 and the CAN example spec carry the SHA-256 `D1631ACF...AFABB6`, but the bundled `assets/VLSIT_DRAWIO_LIB_V1.drawio.xml` hashes to `15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C`. The diagram uses the real hash (the validator requires it) and the rule text needs the user's decision (RHD-094).

## 8. Diagram mapping

Page `BLOCK_DIAGRAM`: frame TOP (m_legacy_i2c_wrap) containing the frame u_apb_i2c (blocks IF, SC, BC, FA, FD, UC), the frame u_legacy_i2c_dma_cdc (blocks TXC, RXC) and the block MISC. Page `BLOCK_INFORMATION`: the Block Functions & Interfaces table, the Interface Table, the legend.

| Connector label | Between | Interface |
|---|---|---|
| FLT | FA -> IF | FLT |
| BCFG | FA -> BC | BCFG |
| UCFG | FA -> UC | UCFG |
| SCFG | FA -> SC | SCFG |
| MST | BC -> FA | MST |
| MST | BC -> FD | MST |
| UST | UC -> FA | UST |
| FCT | FA -> FD | FCT |
| FST | FD -> FA | FST |
| SLV | SC -> FA | SLV |
| SLV | SC -> FD | SLV |
| TXD | FD -> BC | TXD |
| TXD | FD -> UC | TXD |
| TXD | FD -> SC | TXD |
| SQ | FD -> SC | SQ |
| FBUS | IF -> BC | FBUS |
| FBUS | IF -> SC | FBUS |
| DMTX | FD -> TXC | DMTX |
| DMRX | FD -> RXC | DMRX |
| OEN | FA -> MISC | OEN |
| i_i2c_pad_scl | IF -> outside | i_i2c_pad_scl |
| i_i2c_pad_sda | IF -> outside | i_i2c_pad_sda |
| o_i2c_int | FA -> outside | o_i2c_int |
| o_i2c_pad_scl | FA -> outside | o_i2c_pad_scl |
| o_i2c_pad_sda | FA -> outside | o_i2c_pad_sda |
| o_i2c_pad_scl_oe | MISC -> outside | o_i2c_pad_scl_oe |
| o_i2c_pad_sda_oe | MISC -> outside | o_i2c_pad_sda_oe |
| o_i2c_dma_tx_req | TXC -> outside | o_i2c_dma_tx_req |
| i_i2c_dma_tx_clr | TXC -> outside | i_i2c_dma_tx_clr |
| o_i2c_dma_rx_req | RXC -> outside | o_i2c_dma_rx_req |
| i_i2c_dma_rx_clr | RXC -> outside | i_i2c_dma_rx_clr |
| CLK (tree) | outside -> IF, BC, UC, SC, FA, FD, TXC, RXC | CLK |
| APB (tree) | outside -> FA, FD | APB |
| DCLK (tree) | outside -> TXC, RXC | DCLK |

Block keys: IF = input_filter, SC = slave_controller, BC = byte_controller, FA and FD = functional groups of apb_i2c, UC = ufm_controller, TXC and RXC = u_tx and u_rx, MISC = u_legacy_i2c_misc.

## 9. Delivery data (RHD-063)

- Diagram: `vlsit_rtl_hierarchy.drawio`, tabs `BLOCK_DIAGRAM` and `BLOCK_INFORMATION`. Top `m_legacy_i2c_wrap`, level N = 2 (effective 2).
- Library: `assets/VLSIT_DRAWIO_LIB_V1.drawio.xml`, SHA-256 `15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C`; templates used: entry 32 (blocks, frames), entry 0 (labels), entry 1 (connectors), entry 5 (pads).
- Generator: `scripts/vlsit_drawio_nested_diagram.py` (new, nested frames; see the skill improvement log), spec in `work\spec_data.py` and `work\spec_text.py`.
- Validation: `vlsit_library_symbols.py validate` PASS (123 library cells, 2 pages); `vlsit_drawio_geometry_check.py --allow-shared-start` 0 findings; XML well-formed; `grid="0"` on both pages. A PNG preview from the generator was inspected; draw.io itself was not run, so the rendering of line jumps was not checked.
- Layout: 9 blocks on a 3 x 4 grid; gaps 100 px horizontal (160 px between the core frame and the DMA frame) and 90 px vertical; frame margin 60 px for the sub-frames; the distance from the TOP frame to the sub-frames is 140 px because three distribution trees and 12 boundary labels need the space.
- Connectors: 46 lines on the page (20 internal connectors counting one per sink, 11 boundary stubs, 3 tree entry stubs, 12 tree branches): bends 0:18, 1:1, 2:17, 3:2, 4:5, 5:3 (none above 5; the three 5-bend lines are 6.5 % of 46, within 10 %). Crossings counted per physical point: 35 (internal with internal 13, internal with tree 11, boundary stub with tree 11); the most crossed line is the MST connector with 6 crossings in total, 5 of them with internal connectors.

### Rule status that is not fully met (accepted by the user on 2026-11-19)

The user reviewed the deviations below and chose to keep the diagram as it is, including the maximum of 5 crossings on `MST`.

- **RHD-097** (amended on 2026-11-18: the limit of two crossings applies to interface connectors that join two blocks; crossings with distribution trees and boundary stubs are reported but not limited). Among the 20 internal connectors there are 13 crossings, and the most crossed internal connector is `MST` (BC to FD) with 5 crossings, followed by `SLV`, `SQ` and `TXD` with 3, so the amended limit of 2 is still **not met**. Rip-up and reroute with a higher crossing cost and layouts D, F, G, H and J (seeds 1 to 4) did not reach it: the byte controller and the FIFO group exchange two multi-signal interfaces across the register group. All crossings carry arc jumps (RHD-057). Crossings with trees: 11 internal connectors and 11 boundary stubs.
- **RHD-053**: horizontal gap 100 px is below 1.5 block heights (120 px for 80 px blocks) and vertical gap 90 px is below 1.25 block heights (100 px); the TOP frame margin (140 px) exceeds 60 px. Reason: block heights are small because of RHD-052 (text fill), and the trees and labels need the room.
- **RHD-081**: partition into functional groups by function was merged to two groups from 11 candidates (see 3a); the limit of 10 is respected, but the merge goes beyond what the limit requires. Reason: legibility.
- **RHD-084**: the labels of FA and FD have three lines (name wrapped over two lines, then `(FG of apb_i2c)`), because the group names do not fit one line at the block widths allowed by RHD-052.
- **RHD-045/RHD-059**: an interface with several sinks (MST, SLV, TXD, FBUS) is drawn as one connector per sink, all with the same mnemonic.

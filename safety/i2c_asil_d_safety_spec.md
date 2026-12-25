# I2C_ASIL_D Safety Specification

| Item | Value |
|---|---|
| Version / date | 0.1 / 2026-12-26 |
| Target | ASIL D |
| Source specification | 026_I2C_Controller specification 2.0 and RTL of commit f4ba2a0 |
| Development | Safety Element out of Context (SEooC) |
| Selected configuration | CFG-4 ASIL D set |
| Result | PASS (estimate), score 95.2 |
| Credited mechanisms at integration | SM-15, SM-16, SM-17 |
| Evidence level | ESTIMATE |
| Diagrams | i2c_asil_d_safety.drawio |
| FMEDA workbook | i2c_asil_d_fmeda.xlsx |

> This document supports an ISO 26262:2018 safety case. It is not a certificate, a confirmation review or a functional safety assessment. Failure rates or coverages are assumptions, so the verdict compares configurations and is not sign-off evidence.

## Tóm tắt tiếng Việt (Vietnamese summary)

**Kết quả (ước tính, chưa phải bằng chứng sign-off).** Báo cáo này xét mục tiêu ASIL D, tức `PARA_ASIL_TARGET` = 2. RTL hiện tại (CFG-1) không đạt: SPFM là 40,02 % cho lỗi vĩnh viễn và 54,86 % cho lỗi tạm thời.

**Bộ ASIL D (CFG-4) qua mọi ngưỡng, nhưng gần như không có biên:** SPFM là 99,17 % cho lỗi vĩnh viễn và 99,39 % cho lỗi tạm thời, cần 99 %. Nếu chỉ tính logic chức năng thì còn 98,62 % và 98,93 %, dưới ngưỡng (mục 8). Nếu lockstep chỉ bao phủ 97 % thì cũng trượt.

**Phần SoC phải tự làm:** bộ giám sát clock (SM-15), bộ giám sát reset (SM-16) và LBIST khi khởi động (SM-17) **nằm ngoài IP** nhưng được tính vào điểm. Yêu cầu ở AOU-04 đến AOU-06. Cột Element alone cho kết quả khi thiếu các phần này.

**Lockstep:** có hai vùng, đều chỉ trong miền `i_clk_core` và không có synchronizer bên trong. `u_sync_hold` và các synchronizer của `u_pad` phải được đưa ra ngoài trước.

**Rủi ro chính:**

1. Tỉ lệ lỗi là số giữ chỗ, độ bao phủ lấy từ tài liệu và lập luận. Cần dữ liệu của nhà máy và tiêm lỗi thật.
2. Các cơ chế SM-07 đến SM-14 và tham số `PARA_ASIL_TARGET` chưa có trong RTL và spec.
3. Với RTL hiện tại, ngõ báo lỗi an toàn tắt sau reset. Phần mềm phải bật bốn bit của `i2c_s_irq_en` (AOU-02).
4. SM-01 chưa có đường tiêm lỗi; SM-02 đến SM-05 chỉ có một phần (REC-08).

## 1. Scope and element description

The element is the I2C 2.0 controller and target with both parity options on (`PARA_APB_PAR_EN` = 1, `PARA_DATA_PAR_EN` = 1), both roles, High-speed mode, Ultra Fast-mode and wake-up built, and `PARA_ARP_HW` = 0.

Parameter `PARA_ASIL_TARGET` selects the set of mechanisms at elaboration. It is a requirement of this document; the RTL does not contain it yet.

| Value | Set | Configuration here |
|---|---|---|
| 0 (default) | no added mechanism, same behaviour as today | CFG-1 |
| 1 | ASIL B set | CFG-5 |
| 2 | ASIL D set | CFG-4 |

This analysis describes the RTL below `m_i2c_top` (82 files, inventory `m_i2c_top_rtl_inventory.json`). Blocks, sizes and mechanisms come from the RTL; CFG-1 is the design as built.

| Top parameter | Value |
|---|---|
| PARA_EN_CTRL | 1 |
| PARA_EN_TGT | 1 |
| PARA_EN_HS | 1 |
| PARA_EN_UFM | 1 |
| PARA_EN_WAKE | 1 |
| PARA_ARP_HW | 0 |
| PARA_APB_PAR_EN | 1 |
| PARA_DATA_PAR_EN | 1 |
| PARA_TGT_ADDR_NUM | 4 |
| PARA_CMD_DEPTH | 16 |
| PARA_DATA_DEPTH | 16 |
| PARA_T_TX_DEPTH | 64 |
| PARA_T_RX_DEPTH | 64 |
| LPARA_VERSION | 131072 |
| LPARA_ADDR_BITS | 40 |

| Block | Name | Parent | Function | Gates | Flops | Memory bits | Safety related |
|---|---|---|---|---|---|---|---|
| CPU | CPU and APB manager | - | driver software, queue service, reaction to errors | - | - | - | external |
| BUS | I2C bus and devices | - | SCL, SDA, pull-ups and the other devices; their faults are outside the IP | - | - | - | external |
| SOCMON | SoC clock, reset, LBIST | - | external monitors and LBIST; built by the SoC integrator, NOT in this IP | - | - | - | external |
| SYS | SoC fault manager | - | receives the alarms and brings the SoC to the safe state | - | - | - | external |
| IP | m_i2c_top | - | I2C controller and target with queues, SMBus support and wake-up | - | - | - | yes |
| GLUE | u_glue, u_apb_event, u_tie | IP | APB parity check, access gate, response, start-stop glue, APB error event | 385 | 11 | 0 | yes |
| CLKRST | u_rst_core, u_rst_apb | IP | reset synchronisers with scan bypass; entry of both clocks | 58 | 4 | 0 | yes |
| CSR | u_csr | IP | registers, APB decode, crossing to i_clk_core, read multiplexer | 19815 | 873 | 0 | yes |
| HOST | u_host | IP | six queues, register parity, interrupts and DMA requests | - | - | - | yes |
| HCTL | own logic of u_host | HOST | write and output stage of the queues, levels, parity checks, interrupts, DMA | 13000 | 749 | 0 | yes |
| QCMD | command queue | HOST | 17 words, commands of the software | 7773 | 650 | 0 | yes |
| QRESP | response queue | HOST | 17 words, result of each command | 7773 | 650 | 0 | yes |
| QTX | transmit queue | HOST | 17 words, data the controller sends | 7773 | 650 | 0 | yes |
| QRX | receive queue | HOST | 17 words, data the controller read | 7773 | 650 | 0 | yes |
| QTTX | target transmit queue | HOST | 65 bytes, data the target sends | 8253 | 696 | 0 | yes |
| QTRX | target receive queue | HOST | 65 words, bytes and events the target received | 11655 | 1151 | 0 | yes |
| CMD | u_ctrl_cmd | IP | controller command engine: addresses, bytes, PEC, response, recovery | 4149 | 188 | 0 | yes |
| BIT | u_ctrl_bit | IP | controller bit engine: SCL and SDA timing, START, STOP, arbitration | 3637 | 219 | 0 | yes |
| TGT | u_tgt | IP | target engine: address match, bytes, PEC, clock hold, wake handover | 3853 | 198 | 0 | yes |
| WAKE | u_tgt_wake | IP | address detector clocked by SCL and SDA while the core clock is off | 394 | 18 | 0 | yes |
| PAD | u_pad | IP | input synchronisers and filters, bus state, SCL low timer, output flops and cells | 1857 | 113 | 0 | yes |
| QGEN | u_que_crc_gen | HOST | CRC-8 over word and sequence count, at the push of each queue | 1200 | 40 | 0 | yes |
| QSTO | CRC bits of the queues | HOST | 8 check bits stored with each word | 11405 | 1584 | 0 | yes |
| QCHK | u_que_crc_chk | HOST | checks CRC and sequence count where the word is used | 1200 | 40 | 0 | yes |
| CSRSHA | u_csr_shadow | IP | inverted copy of the registers with its own write decode and read multiplexer, and the compare | 12000 | 760 | 0 | yes |
| LSA_CPY | engines, second copy | IP | copy of u_ctrl_cmd, u_ctrl_bit and u_tgt without u_sync_hold | 11612 | 603 | 0 | yes |
| LSA_CMP | engines, delay and compare | IP | 2 cycle delay of the inputs of the copy and of the main outputs, compare | 4000 | 560 | 0 | yes |
| LSB_CPY | host and pad logic, second copy | IP | copy of the own logic of u_host and of u_pad behind the synchronisers | 14776 | 856 | 0 | yes |
| LSB_CMP | host and pad, delay and compare | IP | 2 cycle delay of the inputs of the copy and of the main outputs, compare | 5000 | 620 | 0 | yes |
| PADMON | u_pad_monitor | IP | compares the output enables behind the last cell with the request, and a driven low with the line | 150 | 10 | 0 | yes |
| BUSEDC | u_bus_edc | IP | checks address and write codes behind the register crossing, adds the read code | 1500 | 45 | 0 | yes |
| FAULT | u_fault | IP | latches each alarm and drives the two alarm rails | 600 | 45 | 0 | yes |
| ERRINJ | u_err_inj | IP | key, one shot and select for the error injection | 900 | 55 | 0 | yes |
| WDT | u_wdt | IP | time limit of a command, of an SCL hold and of a wait for a queue | 700 | 62 | 0 | yes |
| WAKE2 | u_tgt_wake, second copy | IP | second detector on its own clock cells; compare of result and byte in i_clk_core | 500 | 30 | 0 | yes |

## 2. Assumptions and Assumptions of Use

### Work of the SoC integrator

**The clock monitor, the reset monitor and the start-up LBIST are NOT part of this IP. The scores count them. If one is missing, use the configuration with the letter N.**

The numbers without them are only a little lower. That does not make the monitors optional: the FMEDA counts only the clock and reset cells inside the IP, and the coverage of the lockstep assumes that one clock or reset fault cannot hit both copies unseen (DFI-01, DFI-02).

| What the SoC builds | Signals | Reference |
|---|---|---|
| Clock monitor (SM-15) | `i_clk_apb`, `i_clk_core` at the pins of the IP | AOU-04 |
| Reset monitor (SM-16) | both reset inputs and both synchronised resets | AOU-05 |
| Start-up LBIST (SM-17) | scan ports of the IP | AOU-06 |
| Supply and temperature monitor | supply domain of the IP; not in the score | AOU-07 |
| Fault manager | both alarm rails, clock, reset and LBIST alarm | AOU-13 |

### All assumptions

| ID | Topic | Status | Assumption |
|---|---|---|---|
| AOU-01 | Goals | open | The integrator confirms SG-01 to SG-04, their ASIL, the FTTI of 10 ms and 50 ms and the IP share of 1 % against the hazard analysis of the item. |
| AOU-02 | Alarms on | open | Software sets all four bits of i2c_s_irq_en before the first transfer; their reset value is 0. Without this SM-01 to SM-04 give no alarm in the RTL as built. |
| AOU-03 | Time-outs on | open | Software sets the SCL low limit and both extend limits to values above 0 and at most 35 ms. A limit of 0 turns SM-05 off. |
| AOU-04 | SoC MUST BUILD: clock monitor (SM-15) | open | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. |
| AOU-05 | SoC MUST BUILD: reset monitor (SM-16) | open | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets, which the IP brings out as observation outputs when PARA_ASIL_TARGET is 1 or 2. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. |
| AOU-06 | SoC MUST BUILD: start-up test (SM-17) | open | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. |
| AOU-07 | SoC MUST BUILD: supply and temperature | open | The SoC monitors the supply and the temperature of the IP. This is not in the score, but the lockstep depends on it (DFI-03). |
| AOU-08 | Bus and devices | open | Faults of the wires, the pull-ups and the other devices are outside the IP. Safety messages use the PEC, or software adds its own CRC and message counter to the data. |
| AOU-09 | Message length | open | A safety message with PEC ends within 8 ms, because the PEC is only checked at its end. At 100 kHz this is at most 80 bytes; a longer block is split. |
| AOU-10 | Write check | open | Software reads a safety register of a device back after it wrote it. In Ultra Fast-mode there is no acknowledge, so this mode needs another check. |
| AOU-11 | Command deadline | open | Software waits for a response with a time limit of 50 ms and treats a missing response as an error. |
| AOU-12 | APB manager | open | The APB manager makes and checks the parity. For PARA_ASIL_TARGET 1 and 2 it also makes the code of address and write data and checks the code of the read data (SM-11). |
| AOU-13 | Alarm | open | The SoC connects both rails of the alarm, treats equal rails as an alarm, and reaches the safe state within the FTTI. |
| AOU-14 | Scan | open | i_scan_mode is tied to 0 in the mission mode by logic that a single fault cannot switch without an alarm. |
| AOU-15 | Lifetime | open | The lifetime is 10 000 operating hours. |

## 3. Malfunctions

| ID | Function | Guide word | Malfunction | Effect at the element boundary |
|---|---|---|---|---|
| MF-01 | Controller read | incorrect | Wrong read data or a wrong transfer status is delivered. | the system acts on a wrong value |
| MF-02 | Controller write | incorrect | A wrong address, data byte or byte count is sent. | another device or a wrong setting is changed |
| MF-03 | Controller command | unintended | A command is sent without a request, sent twice, or reported as done without success. | a device is changed, or a failed command is trusted |
| MF-04 | Target transmit | incorrect | The target sends wrong data or answers to a wrong address. | the external controller acts on a wrong value |
| MF-05 | Target receive | incorrect | The target delivers a wrong, lost or extra byte. | software acts on a wrong value |
| MF-06 | Bus access | too late, never | The IP hangs, or SCL or SDA stays low. | no device on the bus can be reached |
| MF-07 | Wake-up | missing | The IP does not wake up for its address, or wakes up without it. | no service, or more power |

## 4. Safety goals

| ID | Safety goal | ASIL | Status | Safe state | FTTI (ms) | Malfunctions |
|---|---|---|---|---|---|---|
| SG-01 | The controller shall not deliver wrong data or status without an indication. | D | assumed | error reported, software discards the data | 10 | MF-01 |
| SG-02 | The controller shall not send a wrong or unintended command without an indication. | D | assumed | error reported, bus released, no new command | 10 | MF-02, MF-03 |
| SG-03 | The target shall not send or accept wrong data without an indication. | D | assumed | error reported, NACK or bus released | 10 | MF-04, MF-05 |
| SG-04 | The IP shall not block the bus or stop its service without an indication. | D | assumed | error reported, SCL and SDA released | 50 | MF-06, MF-07 |

## 5. Safety requirements

### Functional safety requirements (FSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| FSR-01 | Wrong read data, status or received bytes shall be detected and indicated within the FTTI. | D | SG-01, SG-03 | - | - |
| FSR-02 | A wrong or unintended command or byte shall be detected and indicated within the FTTI. | D | SG-02, SG-03 | - | - |
| FSR-03 | A blocked transfer or bus shall be ended and indicated within the FTTI. | D | SG-04 | - | - |
| FSR-04 | Each checker shall be testable at start-up, and its alarm shall reach the SoC. | D | SG-01, SG-02, SG-03, SG-04 | - | - |

### Technical safety requirements (TSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| TSR-01 | Each word shall carry a code from its source to the logic that uses it. | D | FSR-01, FSR-02 | - | - |
| TSR-02 | The registers shall be monitored all the time. | D | FSR-02 | - | - |
| TSR-03 | The control logic shall be duplicated and compared, each lockstep within one clock domain. | D | FSR-01, FSR-02 | - | - |
| TSR-04 | Each command, clock hold and queue wait shall have a time limit. | D | FSR-03 | - | - |
| TSR-05 | Alarms shall be latched, shall not be switched off by a reset value, and shall leave the IP on two rails. | D | FSR-04 | - | - |
| TSR-06 | Software shall be able to inject one error into each checker without a risk for the function. | D | FSR-04 | - | - |
| TSR-07 | Clocks and resets shall be monitored outside the IP. | D | FSR-03 | - | - |

### Hardware safety requirements (HSR)

| ID | Requirement | ASIL | Parents | Allocated to | Verification |
|---|---|---|---|---|---|
| HSR-01 | The APB parity check shall refuse an access with a bad setup phase and report it. | D | TSR-01 | SM-01 | fault injection at the APB pins |
| HSR-02 | Each queue word shall carry a parity bit for each byte from the push to the output stage. | D | TSR-01 | SM-02 | bit flip in each queue |
| HSR-03 | Each queue word shall carry a CRC-8 with a sequence count from the push to the place of use, for PARA_ASIL_TARGET 1 and 2. | D | TSR-01 | SM-07 | flip of each storage, pointer and select bit; coverage at least 99 % |
| HSR-04 | The PEC shall be available for each SMBus message of both roles. | D | TSR-01 | SM-06 | message with a wrong PEC in both roles |
| HSR-05 | Address and data of each APB access shall be checked behind the register crossing, for PARA_ASIL_TARGET 1 and 2. | D | TSR-01 | SM-11 | fault injection in decode, crossing and read multiplexer |
| HSR-06 | The configuration registers shall be protected by parity, and by a second copy for PARA_ASIL_TARGET 2. | D | TSR-02 | SM-03, SM-08 | bit flip in each register bit |
| HSR-07 | The engines shall run in lockstep in i_clk_core for PARA_ASIL_TARGET 1 and 2. No synchroniser, clock cell or signal of another clock domain shall be inside. | D | TSR-03 | SM-09A | fault injection in both copies; CDC check of the boundary |
| HSR-08 | The control logic of u_host and the pad logic behind the synchronisers shall run in lockstep in i_clk_core for PARA_ASIL_TARGET 2, with the same boundary rule. | D | TSR-03 | SM-09B | fault injection in both copies; CDC check of the boundary |
| HSR-09 | The output enables shall be compared behind the last cell with the request of the engine. | D | TSR-03 | SM-10 | stuck-at on both output cells |
| HSR-10 | The wake-up detector shall exist twice for PARA_ASIL_TARGET 2, and the results shall be compared in i_clk_core. | D | TSR-03 | SM-14 | bit flip and stuck-at in each detector |
| HSR-11 | An unused state code shall end in the first state and raise an event. | D | TSR-03 | SM-04 | forced state codes |
| HSR-12 | The bus time-outs shall release both lines. | D | TSR-04 | SM-05 | SCL held low, extend beyond each limit |
| HSR-13 | Watchdogs that software cannot turn off shall end a command, a clock hold and a queue wait after at most 40 ms. | D | TSR-04 | SM-13 | blocked queue, stopped engine, held SCL |
| HSR-14 | Each alarm shall be latched without an enable bit and shall drive o_safety_alarm_p and o_safety_alarm_n with opposite levels. | D | TSR-05 | SM-12 | each alarm source; stuck-at on each rail |
| HSR-15 | Software shall be able to inject one error into each checker. The injection needs a key and an idle bus, works once, and shows its armed state. | D | TSR-06 | SM-12 | each injection, with and without the key |
| HSR-16 | The SoC shall monitor both clocks and both resets, and shall run LBIST at start-up (AOU-04 to AOU-06). | D | TSR-07 | SM-15, SM-16, SM-17 | review of the SoC safety concept |
| HSR-17 | With PARA_ASIL_TARGET 0 the IP shall behave cycle for cycle like the present RTL. | D | TSR-05 | IP | regression and equivalence check |

## 6. Safety mechanisms

### Lockstep rules

| Lockstep | Clock | Logic inside | Moved out first |
|---|---|---|---|
| SM-09A | `i_clk_core` | `u_ctrl_cmd`, `u_ctrl_bit`, `u_tgt` | `u_sync_hold`; byte of the wake detector gets a stage in `i_clk_core` |
| SM-09B | `i_clk_core` | own logic of `u_host`, `u_pad` from behind the synchronisers to the output flops | three input synchronisers, clock cells of the wake detector |

1. One clock domain, no synchroniser inside, and only inputs and outputs of that domain.
2. The main copy drives the function without delay.
3. The second copy gets each input 2 cycles later, and the comparator delays the main outputs by 2 cycles.
4. The reset of the second copy is released 2 cycles later, and the compare starts after that.

The registers, the queues, the synchronisers, the output cells and the wake detector stay outside. SM-07, SM-08, SM-10, SM-11 and SM-14 cover them. SM-14 is a duplicate with a compare of the result, not a lockstep, because the detector runs on SCL and SDA.

### Start-up test by software

1. Tell the SoC fault manager that a test starts, and check that no alarm is active.
2. Turn the loopback on (`i2c_config.loop_en`), so that the pads stay released.
3. Write the key, set one bit of `ERR_INJ`, and start a transfer that uses the checker.
4. Read the alarm status and both alarm rails within the sum of FDTI and FRTI.
5. Clear the status, run a good transfer, and repeat for the next checker.
6. Lock the injection and turn the loopback off. A missing alarm means that the checker is lost.

The register names of the new injections are proposals (OI-03).

| ID | Name | Type | Principle | Alarm | DC RF | DC latent | FDTI + FRTI (ms) | FTTI (ms) | Coverage basis | Confidence |
|---|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB parity | information redundancy | Odd parity on select, address, control, write data and strobes at the APB pins; parity is added to the response. A bad setup phase hides the access from the registers. | PSLVERR, i2c_s_irq_raw.s_apb_par | 60.00 % | 60.00 % | 0.011 | 10 | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-02 | Queue word parity | information redundancy | One parity bit for each byte, made at the push and checked at the output stage of the queue. | error 0xB for a command or transmit word, i2c_s_irq_raw.s_que_par | 60.00 % | 60.00 % | 0.011 | 10 | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-03 | Register parity | information redundancy | One parity bit for each of 31 configuration registers, made from the stored value after a write and compared in every cycle. | i2c_s_irq_raw.s_reg_par | 60.00 % | 60.00 % | 0.011 | 10 | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-04 | Illegal state detection | plausibility check | An unused state code of an engine sends it back to the first state and raises an event. | i2c_s_irq_raw.s_fsm | 10.00 % | 10.00 % | 0.011 | 10 | low: the state register is a small part of an engine and a wrong legal state is not seen; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-05 | SCL low and extend time-outs | temporal monitoring | Limits for SCL held low and for the summed clock extension of controller and target; both lines are released. | error 0x5 or 0x6, STOP entry of the target | 60.00 % | 60.00 % | 36 | 50 | ISO 26262-5 Annex D, time monitoring without independent time base: low; the limits may be set to 0 = off; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-06 | Packet error code (PEC) | information redundancy | CRC-8 of SMBus over address and data, made in the sending engine and checked by the receiver at the end of the message. | error 0x4, NACK, PEC result in the STOP entry | 60.00 % | 60.00 % | 9 | 10 | a CRC over the message is high for the bus, but code and data use the same shift register, so low for faults inside the engine; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-07 | Queue CRC with sequence count | information redundancy | CRC-8 over each word and a count that both sides keep. It is made before the push and checked where the word is used, behind the output stage. | alm_que_crc, command refused or word marked | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, information redundancy: high; the count finds lost, repeated and stale words; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-08 | Register shadow copy | hardware redundancy | Inverted copy of the registers with its own write decode and read multiplexer, compared in every cycle and at each read. | alm_csr_shadow | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, block replication: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-09A | Engine lockstep (DCLS) | hardware redundancy | Second copy of u_ctrl_cmd, u_ctrl_bit and u_tgt, all in i_clk_core. Its inputs are 2 cycles late; the main outputs are delayed 2 cycles only for the compare. | alm_dcls_eng, bus released | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-09B | Host and pad lockstep (DCLS) | hardware redundancy | Second copy of the own logic of u_host and of u_pad between the synchronisers and the output flops, all in i_clk_core, with the same 2 cycle offset. | alm_dcls_host | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-10 | Pad output monitor | output monitoring | Compares both output enables behind the last cell with the level that the active engine asks for, and a driven low with the synchronised line. | alm_pad | 90.00 % | 90.00 % | 0.011 | 10 | ISO 26262-5 Annex D, monitored outputs: medium, because it is blind during the edges; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-11 | APB code behind the registers | information redundancy | CRC-8 on address and write data, checked behind the crossing in the register clock; the ready is given only after that check. Read data get a code at their source, in front of the read multiplexer, checked by the APB manager. | alm_bus_edc, PSLVERR | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, information redundancy: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-12 | Alarm collector and error injection | self-test | Latches every alarm without an enable, drives two rails, and lets software inject one error into each checker, new and existing. | o_safety_alarm_p/n | 0.00 % | 90.00 % | 52 | n/a | one injection for each checker and alarm at start-up: medium | assumed |
| SM-13 | Transaction watchdogs | temporal monitoring | Limits for a command, for an SCL hold and for a wait on a queue. They cannot be turned off and use their own tick counter. | alm_wdt, both lines released | 90.00 % | 90.00 % | 41 | 50 | ISO 26262-5 Annex D, time monitoring: medium; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-14 | Duplicate wake-up detector | hardware redundancy | Second detector on separate clock cells. This is not a lockstep: only the result and the byte are compared in i_clk_core after the clock runs. Either copy may request the wake-up. | alm_wake | 99.00 % | 99.00 % | 0.02 | 50 | ISO 26262-5 Annex D, block replication: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-15 | External clock monitor (at integration, AOU-04) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_clk_apb and i_clk_core for stop and frequency against an independent clock. | SoC clock alarm, not through the IP | 90.00 % | 90.00 % | 2 | 10 | ISO 26262-5 Annex D, clock monitoring: medium; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-16 | External reset monitor (at integration, AOU-05) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks both reset inputs and both synchronised resets for an unexpected level. | SoC reset alarm, not through the IP | 90.00 % | 90.00 % | 2 | 10 | reset monitoring: medium; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-17 | External start-up LBIST (at integration, AOU-06) | self-test (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Logic self-test of the IP at each power-up before the first use. | SoC self-test result | 0.00 % | 90.00 % | 101 | n/a | stuck-at coverage target of the test insertion | assumed |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-15 | External clock monitor | AOU-04 | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. |
| SM-16 | External reset monitor | AOU-05 | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets, which the IP brings out as observation outputs when PARA_ASIL_TARGET is 1 or 2. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. |
| SM-17 | External start-up LBIST | AOU-06 | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. |

### Error injection for software tests in silicon

Software uses these controls on the real chip to prove that each mechanism still detects an error and that its alarm arrives. Scope `detector`: the error enters before the check. Scope `alarm`: only the alarm is forced, so the detector stays untested.

| ID | Mechanism | State | Scope | Software control | Injected error | Expected reaction | Return to normal | Guard against unintended use | Hardware, evidence or reason |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB parity | absent | - | - | - | - | - | - | - |
| SM-02 | Queue word parity | partial | detector | i2c_inj.inj_que | inverts one parity bit of the next word of the transmit queue | error 0xB and s_que_par | hardware clears the bit after one use; software clears the raw interrupt bit | reset value off and one shot, but no key and no check that the bus is idle (REC-08) | m_i2c_host.sv:353, m_i2c_host.sv:758 |
| SM-03 | Register parity | partial | detector | i2c_inj.inj_reg | inverts the stored parity of the timing registers | s_reg_par | hardware clears the bit after one use; software clears the raw interrupt bit | reset value off and one shot, but no key and no check that the bus is idle (REC-08) | m_i2c_host.sv:640, m_i2c_host.sv:650 |
| SM-04 | Illegal state detection | partial | alarm | i2c_s_irq_inj, bit s_fsm | sets the raw interrupt bit only; no illegal state is made | o_int_safe | hardware clears the bit after one use; software clears the raw interrupt bit | reset value off and one shot, but no key and no check that the bus is idle (REC-08) | m_i2c_host.sv:708 |
| SM-05 | SCL low and extend time-outs | partial | detector | i2c_inj.inj_scl | makes the low timer see SCL low | time-out error and interrupt | hardware clears the bit after one use; software clears the raw interrupt bit | reset value off and one shot, but no key and no check that the bus is idle (REC-08) | m_i2c_pad.sv:200 |
| SM-06 | Packet error code (PEC) | implemented | detector | i2c_inj.inj_pec with i2c_config.loop_en | inverts one bit of the sent PEC; the own target or controller checks it in loopback | error 0x4 or bad PEC in the STOP entry | hardware clears the bit after one use; software clears the raw interrupt bit | reset value off and one shot, but no key and no check that the bus is idle (REC-08) | m_i2c_ctrl_cmd.sv:408, m_i2c_tgt.sv:475 |
| SM-07 | Queue CRC with sequence count | planned | detector | ERR_INJ.que_crc | inverts one check bit in the chosen queue | alm_que_crc and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | XOR in u_que_crc_gen; control in u_err_inj |
| SM-08 | Register shadow copy | planned | detector | ERR_INJ.csr | inverts one bit of the copy at the compare | alm_csr_shadow and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | XOR in u_csr_shadow; control in u_err_inj |
| SM-09A | Engine lockstep (DCLS) | planned | detector | ERR_INJ.dcls_eng | inverts one compare input of the chosen signal group | alm_dcls_eng and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | XOR in the compare; control in u_err_inj |
| SM-09B | Host and pad lockstep (DCLS) | planned | detector | ERR_INJ.dcls_host | inverts one compare input of the chosen signal group | alm_dcls_host and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | XOR in the compare; control in u_err_inj |
| SM-10 | Pad output monitor | planned | detector | ERR_INJ.pad | inverts one monitored enable at the compare | alm_pad and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | XOR in u_pad_monitor; control in u_err_inj |
| SM-11 | APB code behind the registers | planned | detector | ERR_INJ.bus_edc | inverts one bit of the received code, and one bit of the read code | alm_bus_edc and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | XOR in u_bus_edc; control in u_err_inj |
| SM-12 | Alarm collector and error injection | planned | detector | ERR_INJ.all fields, one after the other | an error at each checker, so that each alarm input and both rails are seen | o_safety_alarm_p/n and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | u_err_inj; control in u_err_inj |
| SM-13 | Transaction watchdogs | planned | detector | ERR_INJ.wdt | loads a limit of a few cycles for the next command | alm_wdt and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | limit multiplexer in u_wdt; control in u_err_inj |
| SM-14 | Duplicate wake-up detector | planned | detector | ERR_INJ.wake | inverts one bit of the second byte at the compare | alm_wake and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer | reset value off, one shot; accepted only after the key is written and while no transfer runs; the armed state is visible; an unintended injection changes the check side only and gives a false alarm (row of u_err_inj) | XOR in the compare; control in u_err_inj |
| SM-15 | External clock monitor | by the integrator | - | - | - | SoC clock alarm, not through the IP | - | - | AOU-04 |
| SM-16 | External reset monitor | by the integrator | - | - | - | SoC reset alarm, not through the IP | - | - | AOU-05 |
| SM-17 | External start-up LBIST | by the integrator | - | - | - | SoC self-test result | - | - | AOU-06 |

Software test sequence, for each row: bring the element into the state that the guard requires, clear the status, activate the control, wait for the expected reaction within FDTI + FRTI, then return to normal and check that no alarm is left. A missing reaction is a failure of the mechanism.

| ID | Activate | Check | Return to normal |
|---|---|---|---|
| SM-02 | i2c_inj.inj_que | error 0xB and s_que_par | hardware clears the bit after one use; software clears the raw interrupt bit |
| SM-03 | i2c_inj.inj_reg | s_reg_par | hardware clears the bit after one use; software clears the raw interrupt bit |
| SM-04 | i2c_s_irq_inj, bit s_fsm | o_int_safe | hardware clears the bit after one use; software clears the raw interrupt bit |
| SM-05 | i2c_inj.inj_scl | time-out error and interrupt | hardware clears the bit after one use; software clears the raw interrupt bit |
| SM-06 | i2c_inj.inj_pec with i2c_config.loop_en | error 0x4 or bad PEC in the STOP entry | hardware clears the bit after one use; software clears the raw interrupt bit |
| SM-07 | ERR_INJ.que_crc | alm_que_crc and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-08 | ERR_INJ.csr | alm_csr_shadow and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-09A | ERR_INJ.dcls_eng | alm_dcls_eng and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-09B | ERR_INJ.dcls_host | alm_dcls_host and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-10 | ERR_INJ.pad | alm_pad and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-11 | ERR_INJ.bus_edc | alm_bus_edc and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-12 | ERR_INJ.all fields, one after the other | o_safety_alarm_p/n and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-13 | ERR_INJ.wdt | alm_wdt and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |
| SM-14 | ERR_INJ.wake | alm_wake and its bit in the alarm status | the bit clears itself; software clears the status and runs a good transfer |

### Mechanisms found in the RTL

| ID | Name | State in the RTL | Evidence | Note |
|---|---|---|---|---|
| SM-01 | APB parity | implemented | m_i2c_glue.sv:118, m_i2c_glue.sv:125, m_i2c_glue.sv:135, m_i2c_glue.sv:141 |  |
| SM-02 | Queue word parity | partial | m_i2c_host.sv:353, m_i2c_host.sv:356, m_i2c_host.sv:580 | pointers and order are not checked; a bad received word or response is delivered and only the event is raised |
| SM-03 | Register parity | partial | m_i2c_host.sv:650, m_i2c_host.sv:651, m_i2c_host.sv:665 | a value that is wrong when it is written, the write decode and the read multiplexer are not checked |
| SM-04 | Illegal state detection | partial | m_i2c_ctrl_cmd.sv:1051, m_i2c_ctrl_bit.sv:225, m_i2c_tgt.sv:1045, m_i2c_glue.sv:91 | a wrong but legal state is not detected; the wake detector has no unused code |
| SM-05 | SCL low and extend time-outs | partial | m_i2c_pad.sv:200, m_i2c_pad.sv:391, m_i2c_ctrl_bit.sv:616, m_i2c_tgt.sv:1021 | off when the limit is 0; no limit when the core clock is missing or a command is lost; no injection for the two extend limits |
| SM-06 | Packet error code (PEC) | partial | m_i2c_ctrl_cmd.sv:451, m_i2c_ctrl_cmd.sv:502, m_i2c_tgt.sv:881, m_i2c_tgt.sv:887 | optional for each command; the queue, register and APB path is not covered; not available for devices without PEC |
| SM-07 | Queue CRC with sequence count | absent | - |  |
| SM-08 | Register shadow copy | absent | - |  |
| SM-09A | Engine lockstep (DCLS) | absent | - |  |
| SM-09B | Host and pad lockstep (DCLS) | absent | - |  |
| SM-10 | Pad output monitor | absent | - |  |
| SM-11 | APB code behind the registers | absent | - |  |
| SM-12 | Alarm collector and error injection | absent | - |  |
| SM-13 | Transaction watchdogs | absent | - |  |
| SM-14 | Duplicate wake-up detector | absent | - |  |
| SM-15 | External clock monitor | external | - |  |
| SM-16 | External reset monitor | external | - |  |
| SM-17 | External start-up LBIST | external | - |  |

### Answers to the mechanism candidates of the RTL scan

| ID | Answer |
|---|---|
| SC-001 | No safety mechanism: the names contain tmr for timer; there is no voter. |
| SC-002 | SM-06 |
| SC-003 | The injections of the arbitration, the acknowledge and the PEC; the last one tests SM-06. |
| SC-004 | SM-02 |
| SC-005 | Merge of the injection acknowledges; belongs to SM-05 and SM-06. |
| SC-006 | SM-01 |
| SC-007 | The safety interrupt is one rail and off after reset; it is not credited as a mechanism (REC-03). |
| SC-008 | The injections of SM-02 and SM-03 and the interrupt test bits. |
| SC-009 | The parity generators and checkers of SM-02 and SM-03. |
| SC-010 | No safety mechanism: the process names contain tmr for timer; there is no voter. |
| SC-011 | No safety mechanism: a state of the address resolution protocol; the block is not built with PARA_ARP_HW = 0. |
| SC-012 | SM-06 |
| SC-013 | The injection of SM-06 in the target. |
| SC-014 | SM-06 |
| SC-015 | Wires of the injections in SC-003, SC-005 and SC-008. |
| SC-016 | Wires of SM-01 and SM-02. |
| SC-017 | Register bits of the injections. |
| SC-018 | Capability and interrupt bits of SM-01 to SM-03. |

### Protection of each block (CFG-4)

| Block | State | Protected by | Failure modes without a mechanism |
|---|---|---|---|
| m_i2c_top/u_glue, u_apb_event, u_tie | covered | SM-01, SM-11, SM-13 | - |
| m_i2c_top/u_rst_core, u_rst_apb | covered | SM-15, SM-16 | - |
| m_i2c_top/u_csr | covered | SM-03, SM-08, SM-11, SM-13 | - |
| m_i2c_top/u_host/own logic of u_host | covered | SM-02, SM-07, SM-09B, SM-13 | - |
| m_i2c_top/u_host/command queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/response queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/transmit queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/receive queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/target transmit queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/target receive queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_ctrl_cmd | covered | SM-04, SM-05, SM-06, SM-09A, SM-13 | - |
| m_i2c_top/u_ctrl_bit | covered | SM-04, SM-05, SM-06, SM-09A, SM-13 | - |
| m_i2c_top/u_tgt | covered | SM-04, SM-05, SM-06, SM-09A, SM-13 | - |
| m_i2c_top/u_tgt_wake | covered | SM-05, SM-13, SM-14 | - |
| m_i2c_top/u_pad | covered | SM-05, SM-06, SM-09B, SM-10, SM-13, SM-14 | - |
| m_i2c_top/u_host/u_que_crc_gen | safety mechanism | - | - |
| m_i2c_top/u_host/CRC bits of the queues | safety mechanism | - | - |
| m_i2c_top/u_host/u_que_crc_chk | safety mechanism | - | - |
| m_i2c_top/u_csr_shadow | safety mechanism | - | - |
| m_i2c_top/engines, second copy | safety mechanism | - | - |
| m_i2c_top/engines, delay and compare | safety mechanism | - | - |
| m_i2c_top/host and pad logic, second copy | safety mechanism | - | - |
| m_i2c_top/host and pad, delay and compare | safety mechanism | - | - |
| m_i2c_top/u_pad_monitor | safety mechanism | - | - |
| m_i2c_top/u_bus_edc | safety mechanism | - | - |
| m_i2c_top/u_fault | safety mechanism | - | - |
| m_i2c_top/u_err_inj | safety mechanism | - | - |
| m_i2c_top/u_wdt | safety mechanism | - | - |
| m_i2c_top/u_tgt_wake, second copy | safety mechanism | - | - |

### Protection of each data route (CFG-4)

**RT-01 Commands, software to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_csr | SM-11 |  |
| u_csr | own logic of u_host | SM-08 |  |
| own logic of u_host | command queue | SM-02, SM-07 |  |

**RT-02 Transmit data, software to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_csr | SM-11 |  |
| u_csr | own logic of u_host | SM-08 |  |
| own logic of u_host | transmit queue | SM-02, SM-07 |  |

**RT-03 Target transmit data, software to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_csr | SM-11 |  |
| u_csr | own logic of u_host | SM-08 |  |
| own logic of u_host | target transmit queue | SM-02, SM-07 |  |

**RT-04 Commands, queue to bus**

| From | To | Protected by | Note |
|---|---|---|---|
| command queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_ctrl_cmd | SM-07 |  |
| u_ctrl_cmd | u_ctrl_bit | SM-06, SM-09A |  |
| u_ctrl_bit | u_pad | SM-06, SM-09A, SM-10 |  |
| u_pad | I2C bus and devices | SM-06 |  |

**RT-05 Transmit data, queue to bus**

| From | To | Protected by | Note |
|---|---|---|---|
| transmit queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_ctrl_cmd | SM-07 |  |
| u_ctrl_cmd | u_ctrl_bit | SM-06, SM-09A |  |
| u_ctrl_bit | u_pad | SM-06, SM-09A, SM-10 |  |
| u_pad | I2C bus and devices | SM-06 |  |

**RT-06 Target transmit data, queue to bus**

| From | To | Protected by | Note |
|---|---|---|---|
| target transmit queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_tgt | SM-07 |  |
| u_tgt | u_pad | SM-06, SM-09A, SM-10 |  |
| u_pad | I2C bus and devices | SM-06 |  |

**RT-07 Read data, bus to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| I2C bus and devices | u_pad | SM-06 |  |
| u_pad | u_ctrl_bit | SM-06, SM-09B |  |
| u_ctrl_bit | u_ctrl_cmd | SM-06, SM-09A |  |
| u_ctrl_cmd | own logic of u_host | SM-09A, SM-07 |  |
| own logic of u_host | receive queue | SM-02, SM-07 |  |

**RT-08 Response, engine to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| u_ctrl_cmd | own logic of u_host | SM-07 |  |
| own logic of u_host | response queue | SM-02, SM-07 |  |

**RT-09 Target receive data, bus to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| I2C bus and devices | u_pad | SM-06 |  |
| u_pad | u_tgt | SM-06, SM-09B |  |
| u_tgt | own logic of u_host | SM-09A, SM-07 |  |
| own logic of u_host | target receive queue | SM-02, SM-07 |  |

**RT-10 Read data, queue to software**

| From | To | Protected by | Note |
|---|---|---|---|
| receive queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_csr | SM-11 |  |
| u_csr | u_glue, u_apb_event, u_tie | SM-11 |  |
| u_glue, u_apb_event, u_tie | CPU and APB manager | SM-11, SM-01 |  |

**RT-11 Response, queue to software**

| From | To | Protected by | Note |
|---|---|---|---|
| response queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_csr | SM-11 |  |
| u_csr | u_glue, u_apb_event, u_tie | SM-11 |  |
| u_glue, u_apb_event, u_tie | CPU and APB manager | SM-11, SM-01 |  |

**RT-12 Target receive data, queue to software**

| From | To | Protected by | Note |
|---|---|---|---|
| target receive queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_csr | SM-11 |  |
| u_csr | u_glue, u_apb_event, u_tie | SM-11 |  |
| u_glue, u_apb_event, u_tie | CPU and APB manager | SM-11, SM-01 |  |

**RT-13 Configuration to the engines**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_csr | SM-11 |  |
| u_csr | u_ctrl_bit | SM-03, SM-08 |  |

**RT-14 Wake-up**

| From | To | Protected by | Note |
|---|---|---|---|
| I2C bus and devices | u_pad | UNPROTECTED | the bus itself is outside the IP; without PEC a disturbed bit is not seen, so software checks the content (AOU-08) |
| u_pad | u_tgt_wake | SM-14 |  |
| u_tgt_wake | u_tgt | SM-14 |  |

## 7. Dependent failure analysis

| ID | Initiator | Elements | Coupling mechanism | Measure | Residual |
|---|---|---|---|---|---|
| DFI-01 | Common clock | both copies of SM-09A and SM-09B | one i_clk_core for main and copy | copy runs 2 cycles late; external clock monitor SM-15 (AOU-04) | low with SM-15, open without it |
| DFI-02 | Common reset | both copies of SM-09A and SM-09B | one synchronised reset | separate reset synchroniser for the copy, released 2 cycles later; external reset monitor SM-16 (AOU-05) | low with SM-16, open without it |
| DFI-03 | Common supply and temperature | both copies of each duplicate | one supply domain | 2 cycle offset; supply and temperature monitor of the SoC (AOU-07) | to be confirmed by the integrator |
| DFI-04 | Shared configuration | both copies of SM-09A | both read the same registers, so a wrong register is not seen | register protection SM-03 or SM-08 | with SM-03 only, 40 % of the register faults stay |
| DFI-05 | Shared pad input | both copies of SM-09B, both detectors of SM-14 | same synchronisers and same pins | PEC for faults in front of the lockstep (SM-06, AOU-08) | messages without PEC are not covered |
| DFI-06 | Shared tick | SM-05 and the bus idle timer | one prescaler in u_pad | SM-13 uses its own tick counter | low |
| DFI-07 | Same polynomial | SM-06, SM-07, SM-11 | each is a CRC-8, but on separate hardware and over separate hops | separate generators and checkers, no reuse of a code | low |
| DFI-08 | Alarm path | all checkers | one collector | two rails, injection through every alarm, direct error responses to software | low |
| DFI-09 | Common design fault | both copies of each lockstep | the same RTL | verification of the function; not covered by hardware | systematic, outside the FMEDA |

## 8. FMEDA results

### Sensitivity of the result

Limits: 90 % for ASIL B and 99 % for ASIL D. Values are permanent / transient SPFM, rounded down.

| Check | CFG-3, B | CFG-5, B | CFG-6, B | CFG-4, D |
|---|---|---|---|---|
| SPFM as counted by the method | **88.36 %** / 94.30 % | 92.52 % / 95.76 % | 96.55 % / 97.10 % | 99.17 % / 99.39 % |
| Functional logic alone, without the hardware of the mechanisms | **84.60 %** / 91.80 % | **89.99 %** / 93.87 % | 95.01 % / 95.51 % | **98.62 %** / **98.93 %** |
| Lockstep coverage 95 % in place of 99 % | not run | 92.17 % / 95.51 % | 96.22 % / 96.87 % | **98.80 %** / 99.14 % |
| Lockstep coverage 97 % in place of 99 % | not run | not run | not run | **98.99 %** / 99.27 % |
| Queue CRC coverage (SM-07) 97 % in place of 99 % | not run | not run | not run | **98.59 %** / **98.67 %** |

Bold values miss the limit. The method counts the hardware of the mechanisms as safety related, and that hardware has no single-point faults, so it raises the SPFM (OI-07).

**The ASIL B set CFG-5 passes as the method counts, but not for the functional logic alone (OI-08). The ASIL D result has almost no margin.** The ASIL D result holds only when fault injection proves about 99 % for the lockstep and for the queue CRC.

Limits for ASIL D: SPFM >= 99 %, LFM >= 90 %, PMHF < 0.1 FIT (1 % share of the item target).

Selected configuration, failure modes ranked by residual failure rate:

| Row | Block | Type | Failure mode | Lambda (FIT) | DC RF | Residual (FIT) |
|---|---|---|---|---|---|---|
| FM-072 | QTRX | transient | Bit of a stored received byte wrong | 0.55248 | 99.00 % | 0.005525 |
| FM-066 | QTTX | transient | Bit of a stored target byte wrong | 0.32364 | 99.00 % | 0.003236 |
| FM-042 | QCMD | transient | Bit of a stored command wrong | 0.30550 | 99.00 % | 0.003055 |
| FM-048 | QRESP | transient | Bit of a stored response wrong | 0.30550 | 99.00 % | 0.003055 |
| FM-054 | QTX | transient | Bit of a stored data word wrong | 0.30550 | 99.00 % | 0.003055 |
| FM-060 | QRX | transient | Bit of a stored read word wrong | 0.30550 | 99.00 % | 0.003055 |
| FM-032 | HCTL | transient | Bit of a word wrong | 0.21721 | 99.00 % | 0.002172 |
| FM-110 | PAD | transient | Input synchroniser wrong | 0.00282 | 60.00 % | 0.001130 |
| FM-018 | CSR | transient | Timing value wrong | 0.11349 | 99.00 % | 0.000908 |
| FM-028 | CSR | transient | Threshold or DMA enable wrong | 0.01746 | 90.00 % | 0.000873 |
| FM-020 | CSR | transient | Role, own address or mode wrong | 0.07421 | 99.00 % | 0.000742 |
| FM-016 | CSR | transient | Address, data or handshake wrong | 0.06984 | 99.00 % | 0.000698 |
| FM-086 | BIT | transient | Bit time or sample point wrong | 0.06789 | 99.00 % | 0.000679 |
| FM-070 | QTTX | transient | Queue blocked | 0.00487 | 90.00 % | 0.000487 |
| FM-034 | HCTL | transient | Word lost, repeated or stale | 0.04868 | 99.00 % | 0.000487 |

The complete tables are in the workbook.

## 9. Safety score of each configuration

The verdict column uses the limits of the target ASIL of this file for every row.

| Config | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Verdict | Failed gates | Worst row | At integration | Element alone |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CFG-0 | No mechanism | 8.02 % | 6.25 % | 62.45 % | 3.3773 | 0.00 % | 16.5 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | FM-072 | - | same |
| CFG-1 | RTL as built | 40.02 % | 54.86 % | 60.34 % | 1.6569 | 0.00 % | 27.4 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | FM-072 | SM-15, SM-16 | FAIL (estimate), 27.3 |
| CFG-2 | ASIL B without lockstep | 81.86 % | 90.32 % | 94.10 % | 0.4597 | 16.30 % | 48.2 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | FM-016 | SM-15, SM-16 | FAIL (estimate), 48.1 |
| CFG-3 | ASIL B set without SM-11 | 88.36 % | 94.30 % | 97.16 % | 0.3097 | 32.36 % | 52.3 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | FM-016 | SM-15, SM-16, SM-17 | FAIL (estimate), 52.2 |
| CFG-4 | ASIL D set | 99.17 % | 99.39 % | 97.32 % | 0.0392 | 66.77 % | 95.2 | PASS (estimate) | - | FM-072 | SM-15, SM-16, SM-17 | PASS (estimate), 95.2 |
| CFG-5N | ASIL B set, SoC part missing | 92.48 % | 95.72 % | 96.25 % | 0.2305 | 33.89 % | 57.0 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | FM-022 | - | same |
| CFG-4N | ASIL D set, SoC part missing | 99.14 % | 99.36 % | 97.31 % | 0.0411 | 66.77 % | 95.2 | PASS (estimate) | - | FM-072 | - | same |
| CFG-5 | ASIL B set | 92.52 % | 95.76 % | 97.21 % | 0.2286 | 33.89 % | 57.1 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | FM-022 | SM-15, SM-16, SM-17 | FAIL (estimate), 57.0 |
| CFG-6 | ASIL B set with SM-08, not SM-11 | 96.55 % | 97.10 % | 97.34 % | 0.1628 | 44.59 % | 65.0 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | FM-016 | SM-15, SM-16, SM-17 | FAIL (estimate), 64.7 |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-15 | External clock monitor | AOU-04 | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. |
| SM-16 | External reset monitor | AOU-05 | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets, which the IP brings out as observation outputs when PARA_ASIL_TARGET is 1 or 2. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. |
| SM-17 | External start-up LBIST | AOU-06 | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. |

A configuration passes only when every gate passes. The score ranks configurations and never offsets a failed gate.

| Config | Mechanisms | Note |
|---|---|---|
| CFG-0 | none | reference point |
| CFG-1 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-15, SM-16 | PARA_ASIL_TARGET = 0, both parity options on, safety interrupts enabled by software |
| CFG-2 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-12, SM-13, SM-15, SM-16 | comparison only |
| CFG-3 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-12, SM-13, SM-15, SM-16, SM-17 | first proposal of the ASIL B set; fails, replaced by CFG-5 on 2026-12-26 (REC-13) |
| CFG-4 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-15, SM-16, SM-17 | PARA_ASIL_TARGET = 2, with the external monitors and LBIST of the SoC |
| CFG-5N | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13 | when the integrator leaves out SM-15, SM-16 and SM-17 |
| CFG-4N | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14 | when the integrator leaves out SM-15, SM-16 and SM-17 |
| CFG-5 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13, SM-15, SM-16, SM-17 | PARA_ASIL_TARGET = 1, with the external monitors and LBIST of the SoC; chosen on 2026-12-26 (REC-13) |
| CFG-6 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-10, SM-12, SM-13, SM-15, SM-16, SM-17 | alternative, not chosen: larger, with more margin (REC-13) |

## 10. Verification and fault injection plan

Nothing in this plan has been run. The mechanisms SM-07 to SM-14 do not exist in the RTL yet.

| ID | Target | Fault model | Mechanism | Pass criterion |
|---|---|---|---|---|
| FI-01 | storage, pointers and read select of the six queues | bit flip and stuck-at | SM-07 | measured coverage not below the FMEDA value |
| FI-02 | each register bit, write decode, read multiplexer | bit flip and stuck-at | SM-08 | alarm within the FDTI |
| FI-03 | each flop of both copies of the engines | bit flip and stuck-at | SM-09A | measured coverage at least 99 % |
| FI-04 | each flop of both copies of the host and pad logic | bit flip and stuck-at | SM-09B | measured coverage at least 99 % |
| FI-05 | both output cells | stuck-at | SM-10 | measured coverage at least 90 % |
| FI-06 | path from u_glue to u_host and back | bit flip and stuck-at | SM-11 | no wrong word without an alarm |
| FI-07 | blocked queue, stopped engine, held SCL | stuck-at | SM-13 | both lines released within 41 ms |
| FI-08 | each flop and clock cell of both wake detectors | bit flip and stuck-at | SM-14 | alarm after the wake-up, no missed wake-up |
| FI-09 | SoC: both clocks and both resets | stop, wrong frequency, unexpected reset | SM-15 | SoC alarm within 1 ms while the IP does not run |

## 11. Open issues

| ID | Issue | Owner | Impact |
|---|---|---|---|
| OI-01 | All failure rates are placeholders, and the coverages come from literature or argument. | foundry contact, safety manager | the verdict is an estimate and not sign-off evidence |
| OI-02 | None of SM-07 to SM-14 and no parameter PARA_ASIL_TARGET exists in the RTL. The sizes of these blocks are estimates. | designer | area, SPFM and LFM change after the RTL is written |
| OI-03 | The specification 2.0 does not contain PARA_ASIL_TARGET, the alarm outputs, the watchdogs or the key for the injection. | designer | the specification, the CSR workbook and the RTL need an update before CFG-5 or CFG-4 exists |
| OI-04 | REQ-SAFE-004 asks for an injection of each fault type, but none exists for the APB parity, the unused states and the extend limits. | designer | the start-up test of SM-01, SM-04 and SM-05 is not complete (REC-08) |
| OI-05 | The shares of the failure modes come from flop counts for transient faults, and from a split of the estimated gates for permanent faults. | designer | replace them after synthesis |
| OI-06 | The clock trees are not in the RTL, so their failure rate is only a share of the small block CLKRST. | physical design | the clock contribution is larger after the clock tree is built |
| OI-07 | The method counts the hardware of the mechanisms in the SPFM, and this hardware has no single-point faults. | safety manager | section 8 also gives the value for the functional logic alone |
| OI-08 | The ASIL B set CFG-5 has a small margin: 92.52 % against 90 %, and 89.99 % when the hardware of the mechanisms is left out of the count. | designer, safety manager | if fault injection or real sizes lower the value, SM-08 is the next step (CFG-6) |

## 12. Improvement recommendations

The effect is that of the recommendation alone, added to CFG-1.

| ID | Priority | Finding | Change | Mechanisms | Blocks | Effect | Alternative | Verification | Status |
|---|---|---|---|---|---|---|---|---|---|
| REC-01 | must | The parity of a queue word does not see a lost, repeated or stale word, ends at the output stage, and a bad received word or response is still delivered (m_i2c_host.sv:356). | Add SM-07: CRC-8 with a sequence count from the push to the place of use, for all six queues. Mark a bad received word so that software cannot take it as good. | SM-07, SM-02 | own logic of u_host, command queue, response queue, transmit queue, receive queue, target transmit queue, target receive queue | 1.6569 -> 0.5415 FIT, score 27.4 -> 41.1, area 14.06 % | Store the CRC in place of the parity bits: 520 flops less, but SM-02 is then removed. | Flip each storage, pointer and select bit; measure the coverage. | proposed |
| REC-02 | must | The three engines have no redundancy. Only unused state codes are seen (m_i2c_ctrl_cmd.sv:1051, m_i2c_ctrl_bit.sv:225, m_i2c_tgt.sv:1045). | Add SM-09A in i_clk_core. Move u_sync_hold (m_i2c_tgt.sv:1136) out of u_tgt first, and pass the byte of the wake detector through a stage in i_clk_core, so that no signal of another domain enters the lockstep. | SM-09A, SM-04 | u_ctrl_cmd, u_ctrl_bit, u_tgt | 1.6569 -> 1.4943 FIT, score 27.4 -> 28.4, area 15.90 % | PEC and a CRC by software: much smaller, but no cover for unintended commands. | Fault injection in both copies; CDC check of the boundary. | proposed |
| REC-03 | must | The safety interrupt has one rail and is off after reset, because all bits of i2c_s_irq_en reset to 0 (m_vlsit_csr_i2c.sv:2678, m_i2c_host.sv:730). | Add SM-12: alarm collector without an enable, two rails, alarm status register. Until then software sets the enables (AOU-02). | SM-12 | own logic of u_host, u_csr | 1.6569 -> 1.6569 FIT, score 27.4 -> 28.6, area 1.52 % | Reset the four enable bits to 1: one small change that removes AOU-02, but the rail stays single. | Raise each alarm directly after reset; stuck-at on each rail. | proposed |
| REC-04 | must | The time-outs are off when their limit is 0, and nothing limits a command that waits for a queue (m_i2c_ctrl_bit.sv:616, m_i2c_tgt.sv:1021). | Add SM-13: watchdogs with an upper limit of 40 ms that software cannot turn off, on their own tick counter. | SM-13, SM-05 | u_ctrl_cmd, u_tgt, u_pad, own logic of u_host | 1.6569 -> 1.5751 FIT, score 27.4 -> 28.3, area 0.71 % | Forbid the value 0 in PARA_ASIL_TARGET 1 and 2: smaller, but a blocked queue stays unseen. | Block each queue and stop each engine; measure the time to the alarm. | proposed |
| REC-05 | must | Register parity is made from the stored value, so a wrong write is not seen, and the decode and the read multiplexer have no check (m_i2c_host.sv:650). | Add SM-08 for target 2: inverted copy with its own decode and read multiplexer. | SM-08, SM-03 | u_csr | 1.6569 -> 1.5100 FIT, score 27.4 -> 28.7, area 12.22 % | For target 1: software reads each register back after the write, before it sets the enable. This covers the write but not later faults of the read path. | Flip each register bit; fault injection in the decode and the read multiplexer. | proposed |
| REC-06 | must | The APB parity ends in u_glue; the way from there to the queues and back has no code (m_i2c_glue.sv:131). | Add SM-11 for target 1 and 2: code checked behind the register crossing, read code made at the source, in front of the read multiplexer. The word between the registers and the queues is only covered by SM-08, so it stays open for target 1. | SM-11 | u_glue, u_apb_event, u_tie, u_csr | 1.6569 -> 1.5758 FIT, score 27.4 -> 28.1, area 1.52 % | A CRC and a message counter made by software over the data bytes: covers the whole way to the other device, but not the command words. | Fault injection between u_glue, u_csr and u_host. | accepted |
| REC-07 | must | The output of the engines is not checked behind the last cell, and a sent 0 that reads as 1 is not seen (m_i2c_ctrl_bit.sv:259, m_i2c_pad.sv:472). | Add SM-10: compare both output enables behind the cells, and a driven low with the line. | SM-10 | u_pad | 1.6569 -> 1.6542 FIT, score 27.4 -> 27.4, area 0.15 % | Rely on the PEC and on the missing acknowledge: no cover for a line that stays low. | Stuck-at on both output cells. | proposed |
| REC-08 | must | The injection bits need no key and are taken while a transfer runs. SM-01 has none, SM-02 has one for the transmit queue only, SM-03 for the timing registers only, SM-04 only sets the interrupt flag, and SM-05 has none for the extend limits. | Move all injections into u_err_inj with a key and an idle check. Add: one bit of the APB parity compare, one parity bit in each queue, one parity bit for each register, one forced unused state for each engine, one short limit for each extend timer. | SM-12, SM-01, SM-02, SM-03, SM-04, SM-05, SM-06 | u_glue, u_apb_event, u_tie, own logic of u_host, u_ctrl_cmd, u_ctrl_bit, u_tgt, u_pad | 1.6569 -> 1.6569 FIT, score 27.4 -> 28.6, area 1.52 % | Test these checkers in production only: a later defect stays latent. | Inject once into each checker, with and without the key. | proposed |
| REC-09 | must | The levels, output stages and interrupts of u_host and the filters and timers of u_pad have no redundancy. | Add SM-09B for target 2 in i_clk_core. Move u_sync_scl, u_sync_sda and u_sync_alert and the clock cells of the wake detector out of u_pad first. | SM-09B | own logic of u_host, u_pad | 1.6569 -> 1.4426 FIT, score 27.4 -> 29.0, area 20.14 % | Parity on the level counters and SM-07: smaller, but the interrupts and the bus state stay open. | Fault injection in both copies; CDC check of the boundary. | proposed |
| REC-10 | must | The wake detector works alone while the core clock is off, and a missed address gives no report (m_i2c_tgt_wake.sv:172). | Add SM-14 for target 2: a second detector on its own clock cells, compared after the clock runs. It is not a lockstep, because it is not in i_clk_core. | SM-14 | u_tgt_wake, u_pad | 1.6569 -> 1.6504 FIT, score 27.4 -> 27.4, area 0.50 % | Do not use the wake-up function in a safety application (assumption of use). | Bit flip and stuck-at in each detector; metastability model on the compare. | proposed |
| REC-11 | must | The IP cannot see a failed clock or reset, and this function stays outside the IP by decision. | SoC integrator: build SM-15, SM-16 and SM-17 as in AOU-04 to AOU-06. IP: bring out both synchronised resets. | SM-15, SM-16, SM-17 | u_rst_core, u_rst_apb | 1.6569 -> 1.6569 FIT, score 27.4 -> 42.3, area 0.00 % | none inside the IP | Review of the SoC safety concept. | proposed |
| REC-13 | must | The ASIL B set without SM-11 (CFG-3) misses the SPFM for permanent faults: 88.36 % against 90 %. The largest part comes from u_csr: read multiplexer, write decode and APB crossing have no check in that set. | Add SM-11 to the ASIL B set (CFG-5): 92.52 % and 1.5 points more area. The APB manager must then make and check the code for target 1 too. | SM-11, SM-08 | u_csr, u_glue, u_apb_event, u_tie | 1.6569 -> 1.4360 FIT, score 27.4 -> 28.9, area 13.75 % | Add SM-08 in place of SM-11 (CFG-6): 96.55 %, no change of the APB manager, but 12 points more area. It also passes when the hardware of the mechanisms is left out of the count. | Fault injection in u_csr; measured coverage of SM-11 at least 99 %. | accepted |
| REC-12 | should | The PEC is optional for each command, and it is checked only at the end of the message. | Software uses the PEC for each safety message and keeps the message within 8 ms (AOU-08, AOU-09). | SM-06 | u_ctrl_cmd, u_tgt | not visible in the metrics | A CRC and a message counter in the data for devices without PEC. | Message with a wrong PEC in both roles. | proposed |

### Effect of further mechanisms

Start: CFG-1 RTL as built

| SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|
| 40.02 % | 54.86 % | 60.34 % | 1.6569 | 0.00 % | 27.4 | SPFM permanent, SPFM transient, LFM, PMHF |

Each further mechanism alone:

| Add | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|---|---|
| SM-07 | Queue CRC with sequence count | 76.41 % | 88.47 % | 85.96 % | 0.5415 | 14.06 % | 41.1 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-09B | Host and pad lockstep (DCLS) | 56.31 % | 67.70 % | 67.95 % | 1.4426 | 20.14 % | 29.0 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-09A | Engine lockstep (DCLS) | 53.60 % | 65.20 % | 65.12 % | 1.4943 | 15.90 % | 28.4 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-08 | Register shadow copy | 55.83 % | 62.72 % | 66.95 % | 1.5100 | 12.22 % | 28.7 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-13 | Transaction watchdogs | 46.21 % | 57.31 % | 65.45 % | 1.5751 | 0.71 % | 28.3 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-11 | APB code behind the registers | 46.23 % | 57.21 % | 64.44 % | 1.5758 | 1.52 % | 28.1 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-14 | Duplicate wake-up detector | 40.65 % | 55.23 % | 60.57 % | 1.6504 | 0.50 % | 27.4 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-10 | Pad output monitor | 40.20 % | 55.00 % | 60.50 % | 1.6542 | 0.15 % | 27.4 | SPFM permanent, SPFM transient, LFM, PMHF |
| SM-17 | External start-up LBIST (at integration, AOU-06) | 40.02 % | 54.86 % | 91.25 % | 1.6569 | 0.00 % | 42.3 | SPFM permanent, SPFM transient, PMHF |
| SM-12 | Alarm collector and error injection | 40.92 % | 55.51 % | 68.14 % | 1.6569 | 1.52 % | 28.6 | SPFM permanent, SPFM transient, LFM, PMHF |

Step by step, largest gain first:

| Step | Add | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|---|---|---|
| 1 | SM-17 | External start-up LBIST (at integration, AOU-06) | 40.02 % | 54.86 % | 91.25 % | 1.6569 | 0.00 % | 42.3 | SPFM permanent, SPFM transient, PMHF |
| 2 | SM-07 | Queue CRC with sequence count | 76.41 % | 88.47 % | 97.35 % | 0.5415 | 14.06 % | 46.8 | SPFM permanent, SPFM transient, PMHF |
| 3 | SM-08 | Register shadow copy | 86.94 % | 92.16 % | 97.54 % | 0.3946 | 26.29 % | 49.9 | SPFM permanent, SPFM transient, PMHF |
| 4 | SM-09A | Engine lockstep (DCLS) | 92.76 % | 95.92 % | 97.67 % | 0.2321 | 42.19 % | 55.4 | SPFM permanent, SPFM transient, PMHF |
| 5 | SM-13 | Transaction watchdogs | 96.47 % | 97.05 % | 97.37 % | 0.1643 | 42.91 % | 64.9 | SPFM permanent, SPFM transient, PMHF |
| 6 | SM-11 | APB code behind the registers | 97.74 % | 98.40 % | 97.36 % | 0.0902 | 44.44 % | 81.2 | SPFM permanent, SPFM transient |
| 7 | SM-09B | Host and pad lockstep (DCLS) | 98.98 % | 99.30 % | 97.34 % | 0.0452 | 64.58 % | 94.9 | SPFM permanent |
| 8 | SM-14 | Duplicate wake-up detector | 99.16 % | 99.39 % | 97.34 % | 0.0392 | 65.09 % | 95.4 | none |

CFG-1+SM-17+SM-07+SM-08+SM-09A+SM-13+SM-11+SM-09B+SM-14 reaches every gate (estimate).

Largest residual failure modes that remain at the end of the path:

| Row | Block | Type | Failure mode | DC RF | Residual (FIT) |
|---|---|---|---|---|---|
| FM-072 | target receive queue | transient | Bit of a stored received byte wrong | 99.00 % | 0.005525 |
| FM-066 | target transmit queue | transient | Bit of a stored target byte wrong | 99.00 % | 0.003236 |
| FM-042 | command queue | transient | Bit of a stored command wrong | 99.00 % | 0.003055 |
| FM-048 | response queue | transient | Bit of a stored response wrong | 99.00 % | 0.003055 |
| FM-054 | transmit queue | transient | Bit of a stored data word wrong | 99.00 % | 0.003055 |
| FM-060 | receive queue | transient | Bit of a stored read word wrong | 99.00 % | 0.003055 |
| FM-032 | own logic of u_host | transient | Bit of a word wrong | 99.00 % | 0.002172 |
| FM-110 | u_pad | transient | Input synchroniser wrong | 60.00 % | 0.001130 |

## 13. Abbreviations

| Term | Meaning |
|---|---|
| ASIL | Automotive Safety Integrity Level |
| SM | Safety Mechanism |
| SG | Safety Goal |
| FSR / TSR / HSR | Functional / Technical / Hardware Safety Requirement |
| SEooC | Safety Element out of Context |
| FTTI | Fault Tolerant Time Interval |
| FDTI / FRTI | Fault Detection / Fault Reaction Time Interval |
| DC | Diagnostic Coverage |
| SPFM / LFM | Single-Point / Latent Fault Metric |
| PMHF | Probabilistic Metric for random Hardware Failures |
| FIT | Failures In Time, 1 per 1e9 hours |
| DFA | Dependent Failure Analysis |
| FMEDA | Failure Modes, Effects and Diagnostic Analysis |
| AoU | Assumption of Use: a condition the SoC integrator must meet |
| ARP | Address Resolution Protocol of SMBus |
| CDC | Clock Domain Crossing |
| CSR | Control and Status Register |
| DCLS | Dual-Core Lockstep: two copies of the same logic with compared outputs |
| DMA | Direct Memory Access |
| CRC | Cyclic Redundancy Check |
| LBIST | Logic Built-In Self-Test |
| NACK | Not Acknowledge |
| PEC | Packet Error Code: the CRC-8 of SMBus |
| SCL, SDA | Serial clock and serial data line of I2C |
| UFm | Ultra Fast-mode: one-way I2C without acknowledge |

# I2C_ASIL_D Safety Specification

| Item | Value |
|---|---|
| Version / date | 0.8 / 2026-12-31 |
| Target | ASIL D |
| Source specification | VLSIT_I2C_CONTROLLER_HDS 2.0 and RTL of 2026-12-31 with the fix of BUG-018 |
| Development | Safety Element out of Context (SEooC) |
| Selected configuration | CFG-11 ASIL D set |
| Result | PASS (estimate), score 93.3 |
| Credited mechanisms at integration | SM-15, SM-16, SM-17 |
| Evidence level | ESTIMATE |
| Diagrams | i2c_asil_d_safety.drawio |
| FMEDA workbook | i2c_asil_d_fmeda.xlsx |
| Safety manual | i2c_asil_d_safety_manual.md |

> This document supports an ISO 26262:2018 safety case. It is not a certificate, a confirmation review or a functional safety assessment. Failure rates or coverages are assumptions, so the verdict compares configurations and is not sign-off evidence.

## Tóm tắt tiếng Việt (Vietnamese summary)

**Kết quả là ước tính, chưa phải bằng chứng sign-off.** Bản 0.8 phân tích lại từ RTL đã sửa BUG-018 (REC-08). Phần mềm nay tiêm được lỗi vào từng bộ so sánh của các cơ chế, chọn bằng `chk_sel` và `que_sel`. Không thêm cơ chế nào; kết quả chỉ đổi rất ít vì mạch chọn làm tăng số cổng.

**Bộ ASIL D trong RTL (CFG-11) đạt cho cả bốn mục tiêu an toàn, nhưng kết luận này chưa chắc chắn:** mục tiêu yếu nhất là SG-04 với SPFM 99,61 % cho lỗi vĩnh viễn và 99,64 % cho lỗi tạm thời, cần 99 %. Tính gộp mọi mục tiêu cũng đạt, với 99,23 % và 99,42 %. Kết quả đạt chỉ khi tính cả phần cứng của các cơ chế an toàn; riêng logic chức năng được 99,06 % và 98,59 %. Kết quả cũng dựa vào tỉ lệ phân chia lỗi do kỹ sư ước lượng: nếu chia đều thì chỉ còn 98,14 %.

**Điểm cần chú ý:** mô hình chưa tính nhiễu thoáng qua trong mạch tổ hợp vì chưa có số liệu, và việc bỏ qua này làm kết quả đẹp hơn. Bộ ASIL D chỉ đạt khi tỉ lệ này không quá khoảng 83 FIT cho một triệu cổng (OI-16).

**Phần SoC phải tự làm:** giám sát clock (SM-15), giám sát reset (SM-16) và LBIST khi khởi động (SM-17) nằm ngoài IP nhưng được tính vào điểm. Yêu cầu ở AOU-04 đến AOU-06. Cột Element alone cho kết quả khi thiếu các phần này. SoC cũng cần giới hạn thời gian cho mỗi truy cập APB (AOU-16), và phải giới hạn phần mềm nào được ghi thanh ghi của IP (AOU-17).

**Điểm yếu chính còn lại trong RTL:**

1. IP không tự thấy một truy cập APB không bao giờ kết thúc (REC-15).

**Chưa có:** tỉ lệ lỗi của nhà máy, netlist để đếm các ô dự phòng (OI-17), chiến dịch tiêm lỗi để đo độ bao phủ (OI-18). Trong 20 hoạt động chống lỗi thiết kế chỉ có lint là xong.

## 1. Scope and element description

The element is the I2C 2.0 controller and target with both parity options on (`PARA_APB_PAR_EN` = 1, `PARA_DATA_PAR_EN` = 1), both roles, High-speed mode, Ultra Fast-mode and wake-up built, and `PARA_ARP_HW` = 0. The RTL was scanned with `PARA_ASIL_TARGET` = 2.

| `PARA_ASIL_TARGET` | Set | Configuration here |
|---|---|---|
| 0 (default) | parity and time-outs only | CFG-1 (comparison) |
| 1 | ASIL B set | CFG-10 |
| 2 | ASIL D set | CFG-11, as built |
| - | set of version 0.4, without SM-19 | CFG-8 (comparison) |

### What changed since version 0.7

The RTL has the fix of BUG-018 (REC-08). No mechanism was added and no failure rate, share or coverage was changed. The small changes of the results come from the size of the selection logic.

| Part | Version 0.7 | Now |
|---|---|---|
| Queue parity SM-02 | injection in 1 of 6 queues | 6 of 6 |
| Register parity SM-03 | 7 of 31 registers | 31 of 31 |
| State check SM-04 | 1 of 6 checks | 6 of 6 |
| Engine lockstep SM-09A | 1 of 3 groups | 3 of 3 |
| Host and pad lockstep SM-09B | 1 of 2 groups | 2 of 2 |
| Pad monitor SM-10 | 1 of 4 checks | 4 of 4 |
| APB parity SM-01 | 1 of 10 parity bits | 10 of 10 |
| Register copy SM-08 | 1 of 31 registers | 31 of 31 |
| Lowest SPFM permanent / transient | 99.61 % / 99.64 % | 99.60 % / 99.64 % |

The text estimate of the sizes grew most in `u_host` (15265 to 17007 gates). The injected fault reaches one bit of each compare; the other bits of a compare are still covered only by the LBIST of the SoC (AOU-06).



This analysis describes the RTL below `m_i2c_top` (85 files, inventory `m_i2c_top_rtl_inventory.json`). Blocks, sizes and mechanisms come from the RTL; CFG-11 is the design as built.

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
| PARA_ASIL_TARGET | 2 |
| LPARA_PAR_ON | 1 |
| LPARA_CRC_W | 8 |
| LPARA_WORD_W | 44 |
| LPARA_QMEM_W | 219 |
| LPARA_VERSION | 131072 |
| LPARA_CAP_WORD | 5359 |
| LPARA_CAP_DEP_WORD | 1077940240 |
| LPARA_ADDR_BITS | 40 |

| Block | Name | Parent | Function | Gates | Flops | Memory bits | Safety related |
|---|---|---|---|---|---|---|---|
| CPU | CPU and APB manager | - | driver software, queue service, reaction to errors | - | - | - | external |
| BUS | I2C bus and devices | - | SCL, SDA, pull-ups and the other devices; their faults are outside the IP | - | - | - | external |
| SOCMON | SoC clock, reset, LBIST | - | external monitors and LBIST; built by the SoC integrator, NOT in this IP | - | - | - | external |
| SYS | SoC fault manager | - | receives the alarms and brings the SoC to the safe state | - | - | - | external |
| IP | m_i2c_top | - | I2C controller and target with queues, SMBus support and wake-up | - | - | - | yes |
| GLUE | u_glue, u_apb_event, u_tie | IP | APB parity check, access gate, response, start-stop glue, APB error event | 785 | 22 | 0 | yes |
| CLKRST | u_rst_core, u_rst_apb | IP | reset synchronisers with scan bypass; entry of both clocks | 58 | 4 | 0 | yes |
| SBUS | u_sfty_bus | IP | APB crossing, request and answer code, second read path, queue word check, action and interrupt register check, copy of 31 registers | 25901 | 1385 | 0 | yes |
| CSR | u_csr | IP | registers in i_clk_core, decode, read multiplexer | 21408 | 914 | 0 | yes |
| HOST | u_host | IP | six queues, register parity, interrupts and DMA requests | - | - | - | yes |
| HCTL | own logic of u_host | HOST | write and output stage of the queues, levels, CRC and parity, interrupts, DMA | 17007 | 910 | 0 | yes |
| QCMD | command queue | HOST | 17 words, commands of the software | 8781 | 786 | 0 | yes |
| QRESP | response queue | HOST | 17 words, result of each command | 8781 | 786 | 0 | yes |
| QTX | transmit queue | HOST | 17 words, data the controller sends | 8781 | 786 | 0 | yes |
| QRX | receive queue | HOST | 17 words, data the controller read | 8781 | 786 | 0 | yes |
| QTTX | target transmit queue | HOST | 65 bytes, data the target sends | 12141 | 1216 | 0 | yes |
| QTRX | target receive queue | HOST | 65 words, bytes and events the target received | 15543 | 1671 | 0 | yes |
| CMD | u_ctrl_cmd | IP | controller command engine: addresses, bytes, PEC, response, recovery | 4931 | 229 | 0 | yes |
| BIT | u_ctrl_bit | IP | controller bit engine: SCL and SDA timing, START, STOP, arbitration | 3718 | 219 | 0 | yes |
| TGT | u_tgt | IP | target engine: address match, bytes, PEC, clock hold, wake handover | 4212 | 216 | 0 | yes |
| WAKE | gen_wake | IP | address detector clocked by SCL and SDA while the core clock is off, its clock cells and hold synchroniser | 425 | 20 | 0 | yes |
| PAD | u_pad and pin cells | IP | input synchronisers and filters, bus state, SCL low timer, output flops and cells | 1883 | 113 | 0 | yes |
| LSA_CPY | u_copy_cmd, u_copy_bit, u_copy_tgt | IP | second copy of the three engines | 12826 | 664 | 0 | yes |
| DCLS | u_sfty_dcls, own logic | IP | 2 cycle delay of the inputs of the copies and of the main outputs, compare, reset of the copies | 63663 | 6642 | 0 | yes |
| LSB_CPY | u_copy_host, u_copy_pad | IP | second copy of the own logic of u_host and of u_pad | 18534 | 1017 | 0 | yes |
| WAKE2 | gen_wake_c | IP | second detector on its own clock cells and synchroniser | 427 | 20 | 0 | yes |
| MON | u_sfty_mon | IP | alarms, two rails, lock and injections, watchdogs, pad monitor, detector handover | 3325 | 187 | 0 | yes |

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
| AOU-02 | Alarms on | open | Not needed for the safety alarms any more: they are latched in i2c_sfty_raw without an enable (m_i2c_sfty_mon.sv:240). Software still sets i2c_s_irq_en when it wants o_int_safe as a second report. |
| AOU-03 | Time-outs on | open | Software sets the SCL low limit and both extend limits to values above 0 and at most 35 ms. A limit of 0 turns SM-05 off. SM-05 has no alarm bit, so software reads the error in the response and in the STOP entry. |
| AOU-04 | SoC MUST BUILD: clock monitor (SM-15) | open | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. |
| AOU-05 | SoC MUST BUILD: reset monitor (SM-16) | open | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets at o_rst_n_core_mon and o_rst_n_apb_mon. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. |
| AOU-06 | SoC MUST BUILD: start-up test (SM-17) | open | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. The time between two such tests is at most 12 h (the assumed multiple-point fault detection interval). Software repeats the injection for each selection of the coding tables in HDS 11.2.17, because one injection tests one compare. |
| AOU-07 | SoC MUST BUILD: supply and temperature | open | The SoC monitors the supply and the temperature of the IP. This is not in the score, but the lockstep depends on it (DFI-03). |
| AOU-08 | Bus and devices | open | Faults of the wires, the pull-ups and the other devices are outside the IP. Safety messages use the PEC, or software adds its own CRC and message counter to the data. |
| AOU-09 | Message length | open | A safety message with PEC ends within 8 ms, because the PEC is only checked at its end. At 100 kHz this is at most 80 bytes; a longer block is split. |
| AOU-10 | Write check | open | Software reads a safety register of a device back after it wrote it. In Ultra Fast-mode there is no acknowledge, so this mode needs another check. |
| AOU-11 | Command deadline | open | Software waits for a response with a time limit of 50 ms and treats a missing response as an error. |
| AOU-12 | APB manager | open | The APB manager makes and checks the parity. It also makes i_apb_pcode for address, write flag, strobes and write data, and checks o_apb_prcode for address and read data (SM-11). It drives i_apb_pprot right, because PPROT is only in the parity and not in the code. |
| AOU-13 | Alarm | open | The SoC connects o_safety_alarm_p and o_safety_alarm_n, treats equal levels as an alarm, and reaches the safe state within the FTTI. After alm_que_crc software discards all received data since the last good check, because a wrong received word is still given to software. After an alarm of the wake detector pair the wake-up still worked, but one detector is broken: software stops the use of the wake-up function until the next start-up test passes. Before software clears an alarm of the safe state it turns the wake detector off (i2c_t_wake.arm = 0); if SCL then stays low it resets the core. |
| AOU-14 | Scan | open | i_dft_scan_mode is tied to 0 in the mission mode by logic that a single fault cannot switch without an alarm. |
| AOU-15 | Lifetime | open | The lifetime is 10 000 operating hours. |
| AOU-16 | APB time limit | open | The APB manager or the interconnect ends an access that gets no PREADY and reports it to the fault manager within 1 ms. The IP does not see this fault. It is not credited in the score. |
| AOU-17 | Access to the registers | open | The IP does not check who makes an APB access (ASM-004 of the HDS). The SoC lets only the safety software write the registers and queues, or treats all software that can write them as software of the same ASIL. |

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
| HSR-05 | Address and data of each APB access shall be checked behind the APB crossing, for PARA_ASIL_TARGET 1 and 2. | D | TSR-01 | SM-11 | fault injection in decode, crossing and read multiplexer |
| HSR-06 | The configuration registers shall be protected by parity, and by a second copy for PARA_ASIL_TARGET 2. | D | TSR-02 | SM-03, SM-08 | bit flip in each register bit |
| HSR-07 | The engines shall run in lockstep in i_clk_core for PARA_ASIL_TARGET 1 and 2. No synchroniser, clock cell or signal of another clock domain shall be inside. | D | TSR-03 | SM-09A | fault injection in both copies; CDC check of the boundary |
| HSR-08 | The control logic of u_host and the pad logic behind the synchronisers shall run in lockstep in i_clk_core for PARA_ASIL_TARGET 2, with the same boundary rule. | D | TSR-03 | SM-09B | fault injection in both copies; CDC check of the boundary |
| HSR-09 | The output enables shall be compared behind the last cell with the request of the engine. | D | TSR-03 | SM-10 | stuck-at on both output cells |
| HSR-10 | The wake-up detector shall exist twice for PARA_ASIL_TARGET 2, and the results shall be compared in i_clk_core. | D | TSR-03 | SM-14 | bit flip and stuck-at in each detector |
| HSR-11 | An unused state code shall end in the first state and raise an event. | D | TSR-03 | SM-04 | forced state codes |
| HSR-12 | The bus time-outs shall release both lines. | D | TSR-04 | SM-05 | SCL held low, extend beyond each limit |
| HSR-13 | Watchdogs that software cannot turn off shall end a command, a clock hold and a queue wait after at most 40 ms, plus a reaction of a few core cycles. | D | TSR-04 | SM-13 | blocked queue, stopped engine, held SCL |
| HSR-14 | Each alarm shall be latched without an enable bit and shall drive o_safety_alarm_p and o_safety_alarm_n with opposite levels. | D | TSR-05 | SM-12 | each alarm source; stuck-at on each rail |
| HSR-15 | Software shall be able to inject one error into each checker. The injection needs a key and an idle bus, works once, and shows its armed state. | D | TSR-06 | SM-12 | each injection, with and without the key |
| HSR-16 | The SoC shall monitor both clocks and both resets, and shall run LBIST at start-up (AOU-04 to AOU-06). | D | TSR-07 | SM-15, SM-16, SM-17 | review of the SoC safety concept |
| HSR-17 | With PARA_ASIL_TARGET 0 the IP shall behave cycle for cycle like the present RTL. | D | TSR-05 | IP | equivalence check in five configurations (TEST-037) |
| HSR-18 | Each word that software writes to a queue shall be compared at the queue with the held APB access, for PARA_ASIL_TARGET 1 and 2, and this check shall have its own injection. | D | TSR-01 | SM-18 | bit flip and stuck-at in i2c_cmd, i2c_tx, i2c_t_tx, the write data capture and the port decode |
| HSR-19 | The action bits of i2c_ctrl_act, i2c_t_ack, i2c_t_wake and i2c_t_alert and the raw interrupt bits shall be compared in every cycle with the value that follows from the held APB access and the sets and clears of the hardware, and an accepted write without a write event shall be reported, for PARA_ASIL_TARGET 1 and 2; this check shall have its own injection. | D | TSR-01 | SM-19 | wrong data, bit flip and stuck-at in each of the 12 bits; missing write event for each register (TEST-039) |

## 6. Safety mechanisms

### Lockstep rules

| Lockstep | Clock | Logic inside | Built with target |
|---|---|---|---|
| SM-09A | `i_clk_core` | `u_ctrl_cmd`, `u_ctrl_bit`, `u_tgt` | 1 and 2 |
| SM-09B | `i_clk_core` | own logic of `u_host`, `u_pad` | 2 |

1. One clock domain, no synchroniser and no clock cell inside. The RTL keeps this rule: all synchronisers and clock cells are instances of the top.
2. The main copy drives the function without delay.
3. The second copy gets each input 2 cycles later, and the comparator delays the main outputs by 2 cycles.
4. The reset of the second copy is released 2 cycles later, and the compare starts after that.

The registers, the queue memories, the synchronisers, the output cells and the wake detector stay outside. SM-14 is a duplicate with a compare of the result, not a lockstep, because the detector runs on SCL and SDA.

### Start-up test by software

The sequence is in section 11.2.17 of the HDS: open the lock with `i2c_sfty_key`, set one bit of `i2c_sfty_inj` or `i2c_inj`, use the checker, read `i2c_sfty_raw` and both rails, clear, repeat, close the lock. `inj_wake` needs a wake-up from the bus. `chk_sel` and `que_sel` select the compare; software repeats the injection for each selection.

| ID | Name | Type | Principle | Alarm | DC RF | DC latent | FDTI + FRTI (ms) | FTTI (ms) | Coverage basis | Confidence |
|---|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB parity | information redundancy | Odd parity on select, address, control, write data and strobes at the APB pins; parity is added to the response. A bad setup phase hides the access from the registers. | alm_apb_par, PSLVERR | 60.00 % | 60.00 % | 0.011 | 10 | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-02 | Queue word parity | information redundancy | One parity bit for each byte, made at the push and checked at the output stage of the queue. | alm_que_par, error 0xB for a command or transmit word | 60.00 % | 60.00 % | 0.011 | 10 | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-03 | Register parity | information redundancy | One parity bit for each of 31 configuration registers, made from the stored value after a write and compared in every cycle. | alm_reg_par | 60.00 % | 60.00 % | 0.011 | 10 | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-04 | Illegal state detection | plausibility check | An unused state code of an engine or of the bus stage sends it back to the first state and raises an event. | alm_fsm | 10.00 % | 10.00 % | 0.011 | 10 | low: the state register is a small part of an engine and a wrong legal state is not seen; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-05 | SCL low and extend time-outs | temporal monitoring | Limits for SCL held low and for the summed clock extension of controller and target; both lines are released. | error 0x5 or 0x6, STOP entry of the target | 60.00 % | 60.00 % | 36 | 50 | ISO 26262-5 Annex D, time monitoring without independent time base: low; the limits may be set to 0 = off; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-06 | Packet error code (PEC) | information redundancy | CRC-8 of SMBus over address and data, made in the sending engine and checked by the receiver at the end of the message. | error 0x4, NACK, PEC result in the STOP entry | 60.00 % | 60.00 % | 9 | 10 | a CRC over the message is high for the bus, but code and data use the same shift register, so low for faults inside the engine; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-07 | Queue CRC with sequence count | information redundancy | CRC-8 over queue number, an 8 bit count and the word. It is made at the push and checked at the place of use: in the engines for command and transmit words, at the output stage of u_host for words to software. | alm_que_crc with que_id; a command or transmit word is refused, a word to software is still given | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, information redundancy: high; the count finds lost, repeated and stale words; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-08 | Register shadow copy | hardware redundancy | Inverted copy of 31 registers with its own write decode, compared in every cycle. The second read path uses the copy. | alm_csr_shadow | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, block replication: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-09A | Engine lockstep (DCLS) | hardware redundancy | Second copy of u_ctrl_cmd, u_ctrl_bit and u_tgt, all in i_clk_core. Its inputs are 2 cycles late; the main outputs are delayed 2 cycles only for the compare. | alm_dcls_eng with dcls_grp, safe state | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-09B | Host and pad lockstep (DCLS) | hardware redundancy | Second copy of the own logic of u_host and of u_pad between the synchronisers and the output cells, all in i_clk_core, with the same 2 cycle offset. | alm_dcls_host with dcls_grp, safe state | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-10 | Pad output monitor | output monitoring | Compares both output enables behind the last cell with the level that the engines ask for, and checks that a line that is pulled low is read low. | alm_pad, safe state | 90.00 % | 90.00 % | 0.011 | 10 | ISO 26262-5 Annex D, monitored outputs: medium, because it is blind for two cycles and for SCL while the wake detector is armed; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-11 | APB code behind the crossing | information redundancy | CRC-8 on address, write flag, strobes and write data, checked in i_clk_core before the access reaches the registers. The answer code is made from a second read path with its own decode and is checked by the APB manager. The write event of the registers is compared with the held address. | alm_bus_edc, PSLVERR; read errors are seen by the APB manager | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, information redundancy: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-12 | Alarm collector and error injection | self-test | Latches every alarm without an enable, drives two rails from separate logic, and lets software inject one error into each kind of checker behind a key. | o_safety_alarm_p/n, i2c_sfty_raw | 0.00 % | 90.00 % | 52 | n/a | one injection for each kind of checker and its alarm at start-up: medium | assumed |
| SM-13 | Transaction watchdogs | temporal monitoring | Limits for a command, for an SCL hold and for a wait on a queue. They cannot be turned off and use their own prescaler. | alm_wdt with wdt_src, error 0xC, both lines released | 90.00 % | 90.00 % | 41 | 50 | ISO 26262-5 Annex D, time monitoring: medium; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-14 | Duplicate wake-up detector | hardware redundancy | Second detector on separate clock cells. This is not a lockstep: only the result and the byte are compared in i_clk_core after the clock runs. Either copy may request the wake-up. | alm_wake | 99.00 % | 99.00 % | 0.02 | 50 | ISO 26262-5 Annex D, block replication: high; a detected fault latches an alarm or error, so it is not latent | literature |
| SM-18 | Queue word check | hardware redundancy | Two cycles after the register block takes a write, the word at the write stage of the command, transmit and target transmit queue is compared with the held APB access. The queue of the held address must get a word or report an overflow, and no other queue may get one. | alm_bus_edc | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, comparison of two independent paths: high; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-19 | Action and interrupt register check | hardware redundancy | The ten action bits of i2c_ctrl_act, both bits of i2c_t_ack, i2c_t_wake.arm, i2c_t_alert.alert_req and the 34 raw interrupt bits are compared in every cycle with a second value, made from the held APB access and the sets and clears of the hardware. An accepted write of a register that software can write and read, but that gives no write event, is reported as well. | alm_bus_edc | 99.00 % | 99.00 % | 0.011 | 10 | ISO 26262-5 Annex D, comparison of two independent paths: high; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-15 | External clock monitor (at integration, AOU-04) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks i_clk_apb and i_clk_core for stop and frequency against an independent clock. | SoC clock alarm, not through the IP | 90.00 % | 90.00 % | 2 | 10 | ISO 26262-5 Annex D, clock monitoring: medium; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-16 | External reset monitor (at integration, AOU-05) | monitoring (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Checks both reset inputs and both synchronised resets for an unexpected level. | SoC reset alarm, not through the IP | 90.00 % | 90.00 % | 2 | 10 | reset monitoring: medium; a detected fault latches an alarm or error, so it is not latent | assumed |
| SM-17 | External start-up LBIST (at integration, AOU-06) | self-test (external) | EXTERNAL: built by the SoC integrator, not part of this IP. Logic self-test of the IP at each power-up before the first use. | SoC self-test result | 0.00 % | 90.00 % | 101 | n/a | stuck-at coverage target of the test insertion | assumed |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-15 | External clock monitor | AOU-04 | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. |
| SM-16 | External reset monitor | AOU-05 | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets at o_rst_n_core_mon and o_rst_n_apb_mon. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. |
| SM-17 | External start-up LBIST | AOU-06 | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. The time between two such tests is at most 12 h (the assumed multiple-point fault detection interval). Software repeats the injection for each selection of the coding tables in HDS 11.2.17, because one injection tests one compare. |

### Evidence of the coverage

A mechanism that runs only at start-up or on demand gets no credit for transient faults.

| ID | Name | Runs | DC permanent | DC transient | DC latent | Method | Formula or basis | Campaigns | Confidence |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB parity | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | - | literature |
| SM-02 | Queue word parity | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | - | literature |
| SM-03 | Register parity | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, one-bit redundancy: low; a detected fault latches an alarm or error, so it is not latent | - | literature |
| SM-04 | Illegal state detection | continuous | 10.00 % | 10.00 % | 10.00 % | expert | low: the state register is a small part of an engine and a wrong legal state is not seen; a detected fault latches an alarm or error, so it is not latent | - | assumed |
| SM-05 | SCL low and extend time-outs | continuous | 60.00 % | 60.00 % | 60.00 % | expert | ISO 26262-5 Annex D, time monitoring without independent time base: low; the limits may be set to 0 = off; a detected fault latches an alarm or error, so it is not latent | - | literature |
| SM-06 | Packet error code (PEC) | continuous | 60.00 % | 60.00 % | 60.00 % | expert | a CRC over the message is high for the bus, but code and data use the same shift register, so low for faults inside the engine; a detected fault latches an alarm or error, so it is not latent | - | assumed |
| SM-07 | Queue CRC with sequence count | continuous | 99.00 % | 99.00 % | 99.00 % | formula | CRC-8 with x^8 + x^2 + x + 1 over 43 bits (m_i2c_host.sv:59): every error of 1 to 3 bits and every burst of up to 8 bits is found (enumerated), other errors with 1 - 2^-8 = 99.6 %; 99 % is claimed. A wrong count is a burst inside 8 bits, so it is found unless the error is a multiple of 256 words. | FI-01, FI-21 | literature |
| SM-08 | Register shadow copy | continuous | 99.00 % | 99.00 % | 99.00 % | expert | ISO 26262-5 Annex D, block replication: high; a detected fault latches an alarm or error, so it is not latent | FI-02, FI-22 | literature |
| SM-09A | Engine lockstep (DCLS) | continuous | 99.00 % | 99.00 % | 99.00 % | expert | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm or error, so it is not latent | FI-03, FI-11, FI-23 | literature |
| SM-09B | Host and pad lockstep (DCLS) | continuous | 99.00 % | 99.00 % | 99.00 % | expert | ISO 26262-5 Annex D, hardware redundancy: high; a detected fault latches an alarm or error, so it is not latent | FI-04, FI-24 | literature |
| SM-10 | Pad output monitor | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D, monitored outputs: medium, because it is blind for two cycles and for SCL while the wake detector is armed; a detected fault latches an alarm or error, so it is not latent | FI-05 | literature |
| SM-11 | APB code behind the crossing | continuous | 99.00 % | 99.00 % | 99.00 % | formula | CRC-8 with x^8 + x^2 + x + 1 over 53 bits (m_i2c_sfty_bus.sv:99): every error of 1 to 3 bits and every burst of up to 8 bits is found (enumerated), other errors with 1 - 2^-8 = 99.6 %; 99 % is claimed. The code is checked once for each access; the time after the check has its own coverage in the FMEDA. | FI-06, FI-26 | literature |
| SM-12 | Alarm collector and error injection | startup | 0.00 % | 0.00 % | 90.00 % | expert | one injection for each kind of checker and its alarm at start-up: medium | FI-12 | assumed |
| SM-13 | Transaction watchdogs | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D, time monitoring: medium; a detected fault latches an alarm or error, so it is not latent | FI-07 | literature |
| SM-14 | Duplicate wake-up detector | continuous | 99.00 % | 99.00 % | 99.00 % | expert | ISO 26262-5 Annex D, block replication: high; a detected fault latches an alarm or error, so it is not latent | FI-08, FI-28 | literature |
| SM-18 | Queue word check | continuous | 99.00 % | 99.00 % | 99.00 % | expert | ISO 26262-5 Annex D, comparison of two independent paths: high; a detected fault latches an alarm or error, so it is not latent | FI-10, FI-30 | assumed |
| SM-19 | Action and interrupt register check | continuous | 99.00 % | 99.00 % | 99.00 % | expert | ISO 26262-5 Annex D, comparison of two independent paths: high; a detected fault latches an alarm or error, so it is not latent | FI-13, FI-33 | assumed |
| SM-15 | External clock monitor | continuous | 90.00 % | 90.00 % | 90.00 % | expert | ISO 26262-5 Annex D, clock monitoring: medium; a detected fault latches an alarm or error, so it is not latent | FI-09 | assumed |
| SM-16 | External reset monitor | continuous | 90.00 % | 90.00 % | 90.00 % | expert | reset monitoring: medium; a detected fault latches an alarm or error, so it is not latent | - | assumed |
| SM-17 | External start-up LBIST | startup | 0.00 % | 0.00 % | 90.00 % | expert | stuck-at coverage target of the test insertion | - | assumed |

### Error injection for software tests in silicon

Software uses these controls on the real chip to prove that each mechanism still detects an error and that its alarm arrives. Scope `detector`: the error enters before the check. Scope `alarm`: only the alarm is forced, so the detector stays untested.

| ID | Mechanism | State | Scope | Software control | Injected error | Expected reaction | Return to normal | Guard against unintended use | Hardware, evidence or reason |
|---|---|---|---|---|---|---|---|---|---|
| SM-01 | APB parity | implemented | detector | i2c_sfty_inj.inj_apb_par with chk_sel | inverts one received parity bit in one setup phase; chk_sel selects one of the 10 bits of PADDRCHK, PCTRLCHK, PSELCHK, PENABLECHK, PWDATACHK and PSTRBCHK | PSLVERR, alm_apb_par and s_apb_par | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_glue.sv:142, m_i2c_glue.sv:155 |
| SM-02 | Queue word parity | implemented | detector | i2c_inj.inj_que with que_sel | inverts one parity bit of the next word of the selected queue, one of six | alm_que_par and s_que_par; error 0xB for the command and transmit queue | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_host.sv:434, m_i2c_host.sv:443 |
| SM-03 | Register parity | implemented | detector | i2c_inj.inj_reg with chk_sel | inverts the stored parity of one of the 31 protected registers, or of the seven timing registers together | alm_reg_par and s_reg_par | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_host.sv:413, m_i2c_host.sv:855 |
| SM-04 | Illegal state detection | implemented | detector | i2c_sfty_inj.inj_fsm with chk_sel | shows an unused code to the state check of the selected engine: command, bit, target, handover, address resolution, bus stage; only the command engine really leaves its state, from IDLE | alm_fsm and s_fsm | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_mon.sv:308, m_i2c_ctrl_bit.sv:242, m_i2c_tgt.sv:387, m_i2c_sfty_bus.sv:553, m_i2c_ctrl_cmd.sv:444, m_i2c_ctrl_cmd.sv:715 |
| SM-05 | SCL low and extend time-outs | implemented | detector | i2c_inj.inj_scl, i2c_sfty_inj.inj_ext | makes the low timer see SCL low; makes the extend timer of both roles reach its limit | time-out error and interrupt | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_pad.sv:202, m_i2c_ctrl_bit.sv:637, m_i2c_tgt.sv:1131 |
| SM-06 | Packet error code (PEC) | implemented | detector | i2c_inj.inj_pec with i2c_config.loop_en | inverts one bit of the sent PEC; the own target or controller checks it in loopback | error 0x4 or bad PEC in the STOP entry | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_ctrl_cmd.sv:563, m_i2c_tgt.sv:582 |
| SM-07 | Queue CRC with sequence count | implemented | detector | i2c_sfty_inj.inj_que_crc with que_sel | inverts one check bit of the next word of the chosen queue, all six queues | alm_que_crc and que_id | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_host.sv:542, m_i2c_host.sv:547, m_i2c_host.sv:552 |
| SM-08 | Register shadow copy | implemented | detector | i2c_sfty_inj.inj_csr_shadow with chk_sel | inverts one compared bit of the copy of one of the 31 protected registers for one cycle | alm_csr_shadow | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_bus.sv:606, m_i2c_sfty_bus.sv:631 |
| SM-09A | Engine lockstep (DCLS) | implemented | detector | i2c_sfty_inj.inj_dcls_eng with chk_sel | inverts one compared output bit of the command, bit or target engine for one cycle | alm_dcls_eng, dcls_grp = number of the group, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_dcls.sv:727, m_i2c_sfty_dcls.sv:740, m_i2c_sfty_dcls.sv:894 |
| SM-09B | Host and pad lockstep (DCLS) | implemented | detector | i2c_sfty_inj.inj_dcls_host with chk_sel | inverts one compared output bit of the host logic or of the pad logic for one cycle | alm_dcls_host, dcls_grp = 4 or 5, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_dcls.sv:1160 |
| SM-10 | Pad output monitor | implemented | detector | i2c_sfty_inj.inj_pad with chk_sel | inverts the monitored enable of SCL or SDA at the compare, or shows a drive without a low line to the line check of SCL or SDA | alm_pad, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_mon.sv:356, m_i2c_sfty_mon.sv:362, m_i2c_sfty_mon.sv:389 |
| SM-11 | APB code behind the crossing | implemented | detector | i2c_sfty_inj.inj_bus_wr and inj_bus_rd | inverts one bit of the checked code of the next write; inverts one bit of the answer code of the next read of i2c_version | alm_bus_edc and PSLVERR; error seen by the APB manager | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_bus.sv:373, m_i2c_sfty_bus.sv:526 |
| SM-12 | Alarm collector and error injection | implemented | detector | all bits of i2c_sfty_inj and i2c_inj with each selection, one after the other | an error at each checker, so that the alarm bits and both rails are seen | o_safety_alarm_p/n, i2c_sfty_raw | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_mon.sv:300, m_i2c_sfty_mon.sv:335 |
| SM-13 | Transaction watchdogs | implemented | detector | i2c_sfty_inj.inj_wdt with wdt_sel | ends the chosen watchdog after 16 clocks of activity | alm_wdt and wdt_src | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_mon.sv:450, m_i2c_sfty_mon.sv:457 |
| SM-14 | Duplicate wake-up detector | implemented | detector | i2c_sfty_inj.inj_wake | inverts one bit of the second byte at the compare | alm_wake | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_mon.sv:548 |
| SM-18 | Queue word check | implemented | detector | i2c_sfty_inj.inj_word | inverts bit 0 of the expected word at the next push of software | alm_bus_edc | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_bus.sv:493, m_i2c_sfty_bus.sv:660 |
| SM-19 | Action and interrupt register check | implemented | detector | i2c_sfty_inj.inj_word | inverts bit 0 of the expected action bits at the next write of i2c_ctrl_act, i2c_t_ack, i2c_t_wake or i2c_t_alert; the interrupt bits share the compare and its flop | alm_bus_edc | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm | m_i2c_sfty_bus.sv:458, m_i2c_sfty_bus.sv:678 |
| SM-15 | External clock monitor | by the integrator | - | - | - | SoC clock alarm, not through the IP | - | - | AOU-04 |
| SM-16 | External reset monitor | by the integrator | - | - | - | SoC reset alarm, not through the IP | - | - | AOU-05 |
| SM-17 | External start-up LBIST | by the integrator | - | - | - | SoC self-test result | - | - | AOU-06 |

Software test sequence, for each row: bring the element into the state that the guard requires, clear the status, activate the control, wait for the expected reaction within FDTI + FRTI, then return to normal and check that no alarm is left. A missing reaction is a failure of the mechanism.

| ID | Activate | Check | Return to normal |
|---|---|---|---|
| SM-01 | i2c_sfty_inj.inj_apb_par with chk_sel | PSLVERR, alm_apb_par and s_apb_par | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-02 | i2c_inj.inj_que with que_sel | alm_que_par and s_que_par; error 0xB for the command and transmit queue | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-03 | i2c_inj.inj_reg with chk_sel | alm_reg_par and s_reg_par | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-04 | i2c_sfty_inj.inj_fsm with chk_sel | alm_fsm and s_fsm | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-05 | i2c_inj.inj_scl, i2c_sfty_inj.inj_ext | time-out error and interrupt | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-06 | i2c_inj.inj_pec with i2c_config.loop_en | error 0x4 or bad PEC in the STOP entry | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-07 | i2c_sfty_inj.inj_que_crc with que_sel | alm_que_crc and que_id | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-08 | i2c_sfty_inj.inj_csr_shadow with chk_sel | alm_csr_shadow | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-09A | i2c_sfty_inj.inj_dcls_eng with chk_sel | alm_dcls_eng, dcls_grp = number of the group, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-09B | i2c_sfty_inj.inj_dcls_host with chk_sel | alm_dcls_host, dcls_grp = 4 or 5, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-10 | i2c_sfty_inj.inj_pad with chk_sel | alm_pad, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-11 | i2c_sfty_inj.inj_bus_wr and inj_bus_rd | alm_bus_edc and PSLVERR; error seen by the APB manager | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-12 | all bits of i2c_sfty_inj and i2c_inj with each selection, one after the other | o_safety_alarm_p/n, i2c_sfty_raw | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-13 | i2c_sfty_inj.inj_wdt with wdt_sel | alm_wdt and wdt_src | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-14 | i2c_sfty_inj.inj_wake | alm_wake | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-18 | i2c_sfty_inj.inj_word | alm_bus_edc | hardware clears the bit after one use; software clears the alarm and runs a good transfer |
| SM-19 | i2c_sfty_inj.inj_word | alm_bus_edc | hardware clears the bit after one use; software clears the alarm and runs a good transfer |

### Mechanisms found in the RTL

| ID | Name | State in the RTL | Evidence | Note |
|---|---|---|---|---|
| SM-01 | APB parity | implemented | m_i2c_glue.sv:154, m_i2c_glue.sv:160, m_i2c_glue.sv:166, m_i2c_glue.sv:187, m_i2c_glue.sv:194 |  |
| SM-02 | Queue word parity | implemented | m_i2c_host.sv:442, m_i2c_host.sv:445, m_i2c_host.sv:794 | pointers and order are left to SM-07; only the transmit queue has an injection |
| SM-03 | Register parity | implemented | m_i2c_host.sv:850, m_i2c_host.sv:868, m_i2c_host.sv:869, m_i2c_host.sv:879 | the parity is made from the stored value, so a value that is wrong when it is written is not seen |
| SM-04 | Illegal state detection | partial | m_i2c_ctrl_cmd.sv:1216, m_i2c_ctrl_bit.sv:239, m_i2c_tgt.sv:1155, m_i2c_sfty_bus.sv:553, m_i2c_glue.sv:115 | a wrong but legal state is not detected; the injection reaches the command engine only |
| SM-05 | SCL low and extend time-outs | partial | m_i2c_pad.sv:203, m_i2c_ctrl_bit.sv:302, m_i2c_ctrl_bit.sv:637, m_i2c_tgt.sv:720, m_i2c_tgt.sv:462 | off when the limit is 0 (SM-13 stays on); no alarm bit, only the error report; shares the prescaler of u_pad |
| SM-06 | Packet error code (PEC) | partial | m_i2c_ctrl_cmd.sv:563, m_i2c_ctrl_cmd.sv:661, m_i2c_tgt.sv:582, m_i2c_tgt.sv:610 | optional for each command; the queue, register and APB path is not covered; not available for devices without PEC |
| SM-07 | Queue CRC with sequence count | implemented | m_i2c_host.sv:320, m_i2c_host.sv:546, m_i2c_host.sv:553, m_i2c_host.sv:570, m_i2c_ctrl_cmd.sv:421, m_i2c_ctrl_cmd.sv:433, m_i2c_tgt.sv:421, m_i2c_tgt.sv:429 | the code is made from the register i2c_cmd, i2c_tx or i2c_t_tx, so a word that is wrong before the push gets a right code; the count of the host side moves with each push or pop, so a wrong push or pop on the software side is not seen |
| SM-08 | Register shadow copy | implemented | m_i2c_sfty_bus.sv:618, m_i2c_sfty_bus.sv:628, m_i2c_sfty_bus.sv:630, m_i2c_sfty_bus.sv:641 | 31 protected registers; i2c_cmd, i2c_tx, i2c_t_tx, i2c_ctrl_act, the raw interrupt bits and i2c_t_wake have no copy |
| SM-09A | Engine lockstep (DCLS) | implemented | m_i2c_sfty_dcls.sv:577, m_i2c_sfty_dcls.sv:671, m_i2c_sfty_dcls.sv:791, m_i2c_sfty_dcls.sv:722, m_i2c_sfty_dcls.sv:1239, m_i2c_sfty_dcls.sv:520 | the injection reaches the compare of the command engine; the compares of the bit and target engine have none |
| SM-09B | Host and pad lockstep (DCLS) | implemented | m_i2c_sfty_dcls.sv:955, m_i2c_sfty_dcls.sv:1095, m_i2c_sfty_dcls.sv:1152, m_i2c_sfty_dcls.sv:1240 | the queue memories are outside and covered by SM-07; the injection reaches the compare of the host logic, the compare of the pad logic has none |
| SM-10 | Pad output monitor | implemented | m_i2c_sfty_mon.sv:362, m_i2c_sfty_mon.sv:376, m_i2c_sfty_mon.sv:378, m_i2c_sfty_mon.sv:394 | SCL is not checked while the wake detector is armed (m_i2c_sfty_mon.sv:524); the check of SDA and the line check have no injection |
| SM-11 | APB code behind the crossing | implemented | m_i2c_sfty_bus.sv:370, m_i2c_sfty_bus.sv:389, m_i2c_sfty_bus.sv:447, m_i2c_sfty_bus.sv:520, m_i2c_sfty_bus.sv:527, m_i2c_sfty_bus.sv:550 | PPROT is not in the code, and a missing PREADY is not seen; the write data behind u_csr are the task of SM-08, SM-18 and SM-19 |
| SM-12 | Alarm collector and error injection | implemented | m_i2c_sfty_mon.sv:240, m_i2c_sfty_mon.sv:264, m_i2c_sfty_mon.sv:265, m_i2c_sfty_mon.sv:268, m_i2c_sfty_mon.sv:334 |  |
| SM-13 | Transaction watchdogs | implemented | m_i2c_sfty_mon.sv:433, m_i2c_sfty_mon.sv:456, m_i2c_sfty_mon.sv:466, m_i2c_sfty_mon.sv:486 | the prescaler takes its setting i2c_tm_tick from the same register as SM-05 |
| SM-14 | Duplicate wake-up detector | implemented | m_i2c_top.sv:1739, m_i2c_top.sv:1790, m_i2c_sfty_mon.sv:545, m_i2c_sfty_mon.sv:556 |  |
| SM-18 | Queue word check | implemented | m_i2c_sfty_bus.sv:502, m_i2c_sfty_bus.sv:503, m_i2c_sfty_bus.sv:504, m_i2c_sfty_bus.sv:550 | covers the three queues that software writes; words that software reads and writes of other registers are not compared |
| SM-19 | Action and interrupt register check | implemented | m_i2c_sfty_bus.sv:446, m_i2c_sfty_bus.sv:477, m_i2c_sfty_bus.sv:478, m_i2c_sfty_bus.sv:480, m_i2c_sfty_bus.sv:550 | i2c_sfty_key and the raw alarm bits are not compared; the sets and clears of the hardware come from the function and are common to both sides, so an event that is lost before the set input is not seen |
| SM-15 | External clock monitor | external | - |  |
| SM-16 | External reset monitor | external | - |  |
| SM-17 | External start-up LBIST | external | - |  |

### Answers to the findings of the RTL scan

| ID | Answer |
|---|---|
| RF-001 | DFI-01 |
| RF-002 | DFI-01 |
| RF-003 | DFI-01 |
| RF-004 | DFI-01 |
| RF-005 | DFI-01 |

### Answers to the mechanism candidates of the RTL scan

| ID | Answer |
|---|---|
| SC-001 | no mechanism of its own: library cell that blocks the hold of the wake detectors in the safe state (REC-17); counted in block PAD |
| SC-002 | no mechanism of its own: library cell that blocks the hold of the wake detectors in the safe state (REC-17); counted in block PAD |
| SC-003 | SM-09A |
| SC-004 | SM-13 |
| SC-005 | No safety mechanism: a comment of the library cell; the cell is a synchroniser. |
| SC-006 | SM-05 |
| SC-007 | No safety mechanism: tmr is the bit timer; there is no voter. |
| SC-008 | SM-07 |
| SC-009 | SM-07 |
| SC-010 | SM-04 |
| SC-011 | SM-02 |
| SC-012 | SM-01 |
| SC-013 | SM-01 |
| SC-014 | The interrupt o_int_safe is a second report; the credited alarm is SM-12. |
| SC-015 | no mechanism of its own: the name chk_sel is the selection of the injected check (REC-08) |
| SC-016 | SM-07 |
| SC-017 | SM-07 |
| SC-018 | SM-02 |
| SC-019 | SM-05 |
| SC-020 | No safety mechanism: the process names contain tmr for timer; there is no voter. |
| SC-021 | SM-18 |
| SC-022 | SM-11 |
| SC-023 | SM-11 |
| SC-024 | SM-08 |
| SC-025 | Signals of the copied host and pad logic inside the lockstep of SM-09A and SM-09B. |
| SC-026 | no mechanism of its own: the name chk_sel is the selection of the injected check (REC-08) |
| SC-027 | Signals of SM-07 that pass through the lockstep compare. |
| SC-028 | SM-09A |
| SC-029 | Signals of SM-02 that pass through the lockstep compare. |
| SC-030 | SM-12 |
| SC-031 | SM-12 |
| SC-032 | SM-12 |
| SC-033 | SM-12 |
| SC-034 | SM-12 |
| SC-035 | SM-13 |
| SC-036 | SM-07 |
| SC-037 | SM-06 |
| SC-038 | SM-05 |
| SC-039 | SM-12 |
| SC-040 | SM-16 |
| SC-041 | SM-07 |
| SC-042 | SM-12 |
| SC-043 | SM-09A |
| SC-044 | SM-01 |
| SC-045 | SM-13 |
| SC-046 | SM-12 |
| SC-047 | no mechanism of its own: the name chk_sel is the selection of the injected check (REC-08) |
| SC-048 | Alarm bit and status bit of SM-06, SM-07 and SM-11. |
| SC-049 | SM-12 |
| SC-050 | Alarm bits of the lockstep. |
| SC-051 | Alarm and capability bits of SM-01 to SM-03. |
| SC-052 | Alarm bit and limits of SM-13. |

### Protection of each block (CFG-11)

| Block | State | Protected by | Failure modes without a mechanism |
|---|---|---|---|
| m_i2c_top/u_glue, u_apb_event, u_tie | partly covered | SM-01, SM-11, SM-13 | FM-006, FM-007 |
| m_i2c_top/u_rst_core, u_rst_apb | covered | SM-15, SM-16 | - |
| m_i2c_top/u_sfty_bus | safety mechanism | - | - |
| m_i2c_top/u_csr | covered | SM-03, SM-08, SM-11, SM-13, SM-18, SM-19 | - |
| m_i2c_top/u_host/own logic of u_host | covered | SM-02, SM-07, SM-09B, SM-13, SM-18 | - |
| m_i2c_top/u_host/command queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/response queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/transmit queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/receive queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/target transmit queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_host/target receive queue | covered | SM-02, SM-07, SM-13 | - |
| m_i2c_top/u_ctrl_cmd | covered | SM-04, SM-05, SM-06, SM-09A, SM-13 | - |
| m_i2c_top/u_ctrl_bit | covered | SM-04, SM-05, SM-06, SM-09A, SM-13 | - |
| m_i2c_top/u_tgt | covered | SM-04, SM-05, SM-06, SM-09A, SM-13 | - |
| m_i2c_top/gen_wake | covered | SM-05, SM-13, SM-14 | - |
| m_i2c_top/u_pad and pin cells | covered | SM-05, SM-06, SM-09B, SM-10, SM-13 | - |
| m_i2c_top/u_copy_cmd, u_copy_bit, u_copy_tgt | safety mechanism | - | - |
| m_i2c_top/u_sfty_dcls, own logic | safety mechanism | - | - |
| m_i2c_top/u_copy_host, u_copy_pad | safety mechanism | - | - |
| m_i2c_top/gen_wake_c | safety mechanism | - | - |
| m_i2c_top/u_sfty_mon | safety mechanism | - | - |

### Protection of each data route (CFG-11)

**RT-01 Commands, software to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_sfty_bus | SM-11 |  |
| u_sfty_bus | u_csr | SM-18 |  |
| u_csr | own logic of u_host | SM-18 |  |
| own logic of u_host | command queue | SM-02, SM-07 |  |

**RT-02 Transmit data, software to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_sfty_bus | SM-11 |  |
| u_sfty_bus | u_csr | SM-18 |  |
| u_csr | own logic of u_host | SM-18 |  |
| own logic of u_host | transmit queue | SM-02, SM-07 |  |

**RT-03 Target transmit data, software to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_sfty_bus | SM-11 |  |
| u_sfty_bus | u_csr | SM-18 |  |
| u_csr | own logic of u_host | SM-18 |  |
| own logic of u_host | target transmit queue | SM-02, SM-07 |  |

**RT-04 Commands, queue to bus**

| From | To | Protected by | Note |
|---|---|---|---|
| command queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_ctrl_cmd | SM-07 |  |
| u_ctrl_cmd | u_ctrl_bit | SM-06, SM-09A |  |
| u_ctrl_bit | u_pad and pin cells | SM-06, SM-09A, SM-10 |  |
| u_pad and pin cells | I2C bus and devices | SM-06 |  |

**RT-05 Transmit data, queue to bus**

| From | To | Protected by | Note |
|---|---|---|---|
| transmit queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_ctrl_cmd | SM-07 |  |
| u_ctrl_cmd | u_ctrl_bit | SM-06, SM-09A |  |
| u_ctrl_bit | u_pad and pin cells | SM-06, SM-09A, SM-10 |  |
| u_pad and pin cells | I2C bus and devices | SM-06 |  |

**RT-06 Target transmit data, queue to bus**

| From | To | Protected by | Note |
|---|---|---|---|
| target transmit queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_tgt | SM-07 |  |
| u_tgt | u_pad and pin cells | SM-06, SM-09A, SM-10 |  |
| u_pad and pin cells | I2C bus and devices | SM-06 |  |

**RT-07 Read data, bus to queue**

| From | To | Protected by | Note |
|---|---|---|---|
| I2C bus and devices | u_pad and pin cells | SM-06 |  |
| u_pad and pin cells | u_ctrl_bit | SM-06, SM-09B |  |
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
| I2C bus and devices | u_pad and pin cells | SM-06 |  |
| u_pad and pin cells | u_tgt | SM-06, SM-09B |  |
| u_tgt | own logic of u_host | SM-09A, SM-07 |  |
| own logic of u_host | target receive queue | SM-02, SM-07 |  |

**RT-10 Read data, queue to software**

| From | To | Protected by | Note |
|---|---|---|---|
| receive queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_csr | SM-11 |  |
| u_csr | u_sfty_bus | SM-11 |  |
| u_sfty_bus | u_glue, u_apb_event, u_tie | SM-11 |  |
| u_glue, u_apb_event, u_tie | CPU and APB manager | SM-11, SM-01 |  |

**RT-11 Response, queue to software**

| From | To | Protected by | Note |
|---|---|---|---|
| response queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_csr | SM-11 |  |
| u_csr | u_sfty_bus | SM-11 |  |
| u_sfty_bus | u_glue, u_apb_event, u_tie | SM-11 |  |
| u_glue, u_apb_event, u_tie | CPU and APB manager | SM-11, SM-01 |  |

**RT-12 Target receive data, queue to software**

| From | To | Protected by | Note |
|---|---|---|---|
| target receive queue | own logic of u_host | SM-02, SM-07 |  |
| own logic of u_host | u_csr | SM-11 |  |
| u_csr | u_sfty_bus | SM-11 |  |
| u_sfty_bus | u_glue, u_apb_event, u_tie | SM-11 |  |
| u_glue, u_apb_event, u_tie | CPU and APB manager | SM-11, SM-01 |  |

**RT-13 Configuration to the engines**

| From | To | Protected by | Note |
|---|---|---|---|
| CPU and APB manager | u_glue, u_apb_event, u_tie | SM-01, SM-11 |  |
| u_glue, u_apb_event, u_tie | u_sfty_bus | SM-11 |  |
| u_sfty_bus | u_csr | SM-08 |  |
| u_csr | u_ctrl_bit | SM-08, SM-03 |  |

**RT-14 Wake-up**

| From | To | Protected by | Note |
|---|---|---|---|
| I2C bus and devices | gen_wake | SM-14 |  |
| gen_wake | u_sfty_mon | SM-14 |  |
| u_sfty_mon | u_tgt | UNPROTECTED | handover stage behind the compare; the target engine checks the byte again, a lost hold is not seen |

## 7. Dependent failure analysis

A measure that depends on the SoC or on the layout stays open until its evidence exists. Entries with `open` are not credited as solved. A design fault reaches both copies of a lockstep; it is not a dependent failure of the hardware and is treated in section 13.

| ID | Class | Initiator | Redundancy | Elements | Coupling | Avoid or control | Mechanisms | Measure checked against the same initiator | Verification | Result |
|---|---|---|---|---|---|---|---|---|---|---|
| DFI-01 | clock source and tree | Common clock | SM-08, SM-09A, SM-09B, SM-14 | both copies of SM-09A and SM-09B | one i_clk_core for main and copy | copy runs 2 cycles late; external clock monitor SM-15 (AOU-04) | SM-15 | the monitor runs from an independent clock, so a stopped i_clk_core does not stop it | stop and slow both clocks in simulation; review of the clock tree | open until the integrator confirms AOU-04 |
| DFI-02 | reset | Common reset | SM-09A, SM-09B, SM-08 | both copies of SM-09A and SM-09B | one synchronised reset | the reset of the copies comes from two flops and a scan multiplexer behind the common synchroniser, 2 cycles later (m_i2c_sfty_dcls.sv:520, m_i2c_top.sv:2034); external reset monitor SM-16 (AOU-05) | SM-16 | the monitor belongs to the SoC and does not use the resets of the IP | pull each reset branch in simulation; review of the reset tree | open until the integrator confirms AOU-05 |
| DFI-03 | supply voltage | Common supply and temperature | SM-08, SM-09A, SM-09B, SM-14 | both copies of each duplicate | one supply domain | 2 cycle offset; supply and temperature monitor of the SoC (AOU-07) | - | - | review of the safety manual of the SoC | open until the integrator confirms AOU-07 |
| DFI-04 | common configuration | Shared configuration | SM-09A, SM-09B | both copies of SM-09A | both read the same registers, so a wrong register is not seen | register protection SM-03 or SM-08 | SM-08 | the check compares stored values in every cycle and does not use the lockstep | test 22 (dv_spec) with a wrong bit in the registers and in the copy; FI-02 for the coverage | function shown by test; coverage not measured |
| DFI-05 | shared bus or resource | Shared pad input | SM-09B, SM-14 | both copies of SM-09B, both detectors of SM-14 | same synchronisers and same pins | PEC for faults in front of the lockstep (SM-06, AOU-08); SM-14 has its own clock cells and synchroniser | SM-06 | the PEC is made by the other device, so a wrong sample of the pin does not change both sides | tests 2 and 8 with a wrong PEC; fault campaign on both synchronisers | messages without PEC stay open (AOU-08) |
| DFI-06 | common configuration | Shared tick setting | SM-05, SM-13 | SM-05 and SM-13 | SM-05 and SM-13 have separate prescalers but read the same register i2c_tm_tick | i2c_tm_tick is covered by SM-03 and SM-08; values below 10 work as 10 (m_i2c_sfty_mon.sv:440) | SM-08 | the register check needs no tick | flip i2c_tm_tick in simulation; review of the lower limit in m_i2c_sfty_mon.sv | covered as in the FMEDA; not measured |
| DFI-07 | shared bus or resource | Same polynomial | SM-07, SM-11 | SM-06, SM-07, SM-11 | each is a CRC-8, but on separate hardware and over separate hops | separate generators and checkers, no reuse of a code | - | - | review of the generators and checkers in the RTL | no shared generator found in the review |
| DFI-08 | shared bus or resource | Alarm path | SM-12 | all checkers | one register i2c_sfty_raw feeds both rails | two rails with separate logic and flops, injection through the alarm bits, direct error responses to software | - | - | test 27 (dv_spec) with stuck alarm outputs; stuck-at in the netlist (FI-12) | function shown by test; coverage not measured |
| DFI-10 | shared bus or resource | Held APB access | SM-08 | registers and register copy of SM-08 | both take address and data from the same flops of the APB side | code check of SM-11 before the access; the time after the check is three cycles | SM-11 | the code is made by the APB manager, outside the shared flops | test 21 with a wrong code; fault campaign FI-06 | function shown by test; coverage not measured |
| DFI-11 | shared bus or resource | Word before the CRC | SM-07, SM-09B | u_host and its copy, SM-07 | both copies and the CRC take the same register word | SM-18 compares the word at the queue with the held access | SM-18 | the reference is the held access behind the code of SM-11, not the register word | test 29 (dv_spec); fault campaign FI-10 | function shown by test; coverage not measured |
| DFI-12 | clock glitch | Short pulse on i_clk_core | SM-09A, SM-09B, SM-08 | both copies of each lockstep, register copy | one pulse reaches both copies | 2 cycles between the lockstep copies, so the pulse meets different states; the register copy has no offset | - | - | short clock pulse in the gate-level simulation with delays | open, planned in FI-11 |
| DFI-13 | test and debug logic | Scan mode active in operation | SM-08, SM-09A, SM-09B, SM-14, SM-10 | all blocks | i_dft_scan_mode bypasses both reset synchronisers, gives the reset of the copies without its delay, clocks both detectors from the scan clock and releases SCL and SDA (m_i2c_top.sv:678, :1691, :1845, :2035) | tie-off by the SoC (AOU-14); the released lines are the safe level | - | - | request scan mode in operation in the SoC simulation | open until the integrator confirms AOU-14 |
| DFI-14 | short circuit between signals | Short or crosstalk between signals of both copies | SM-08, SM-09A, SM-09B, SM-14, SM-12 | both copies of each duplicate, both alarm rails | neighbouring cells and wires | separate regions for the copies in the floorplan; the two rails have opposite levels | - | - | distance check of the regions and of both rails | open, no layout exists |
| DFI-15 | latch-up or local heating | Latch-up or local heating | SM-08, SM-09A, SM-09B, SM-14 | both copies of each duplicate | common substrate and neighbouring cells | separate regions with guard rings of the library; temperature monitor of the SoC (AOU-07) | - | - | latch-up rules of the technology; distance check | open, no layout exists |
| DFI-16 | shared bus or resource | Set or clear of an action or interrupt bit by the hardware | SM-19 | action registers and raw interrupt bits, expected value of SM-19 | both sides take the same set and clear signals | a set or clear that comes too early or not at all comes from the host and engine logic, whose copies are compared by SM-09A and SM-09B | SM-09B | the clear comes from outside the check | tests 30 and 31 (dv_spec) with stuck bits; fault campaign FI-13 | function shown by test; coverage not measured |

## 8. FMEDA results

### Sensitivity of the result

Permanent / transient single-point fault metric, rounded down. The limit is 99 %; bold values miss it.

| Check | CFG-8 | CFG-11 |
|---|---|---|
| As counted by the method | 99.39 % / 99.45 % | 99.60 % / 99.64 % |
| Functional logic alone, without the hardware of the mechanisms | **98.07 %** / **97.80 %** | 99.05 % / **98.59 %** |
| Lockstep coverage 97 % in place of 99 % | 99.34 % / 99.39 % | 99.57 % / 99.60 % |
| Lockstep coverage 95 % in place of 99 % | 99.27 % / 99.33 % | 99.54 % / 99.54 % |
| Queue CRC coverage (SM-07) 97 % in place of 99 % | 99.22 % / 99.23 % | 99.53 % / 99.43 % |
| Coverage of SM-11 90 % in place of 99 % | 99.11 % / 99.36 % | 99.41 % / 99.56 % |
| Coverage of SM-08 97 % in place of 99 % | 99.31 % / 99.40 % | 99.60 % / 99.60 % |
| Coverage of SM-19 90 % in place of 99 % | 99.39 % / 99.45 % | 99.60 % / 99.63 % |

The method counts the hardware of the mechanisms as safety related. That hardware has few single-point faults, so it raises the metric (OI-07); the second row leaves it out. The column CFG-8 has the RTL of now with SM-19 not credited.

**CFG-11, the set in the RTL, passes for each goal; the weakest is SG-04.** SM-19 raises the metric from 99.39 % / 99.45 % to 99.60 % / 99.64 %. **The pass still depends on two things.** The hardware of the mechanisms is counted: the functional logic alone reaches 99.06 % / 98.59 %, below the limit. The shares of the failure modes are engineering judgment: with equal shares for all modes of a block the result is 98.14 % / 98.35 %, a fail. The coverage of SM-07 may fall to about 93 % and that of SM-08 to about 81 % before the set fails; neither is measured. The largest remaining parts are in the table of the worst rows below; an APB access that never ends is one of them (AOU-16, not credited).

**The verdict is given for each goal.** Each goal is judged with its own failure modes and the weakest goal decides. The assignment of the failure modes to the goals matters, so it was tried with pessimistic assignments; the inputs of the model stay as they are:

| Assignment of the failure modes | Lowest SPFM permanent / transient |
|---|---|
| As modelled | 99.60 % / 99.64 % |
| Every mode of the register block and the bus stage counts for all goals | 99.51 % / 99.57 % |
| Every blocked access or queue counts for all goals | 99.35 % / 99.56 % |
| Every mode of the IP counts for all goals (one total) | 99.22 % / 99.41 % |

### Transients of combinational logic

A particle can also make a short pulse in a gate, and a flop can store it. The model has no rate for this, because no data of a foundry exist. **Leaving it out makes the result better than it may be:** the core clock is up to 600 MHz, and a fast clock stores more of these pulses. The table adds a rate as a trial:

| Added rate (FIT per million gates) | Lowest SPFM transient | PMHF (FIT) | Verdict of CFG-11 |
|---|---|---|---|
| 0 (as counted) | 99.64 % | 0.0279 | PASS |
| 10 | 99.63 % | 0.0366 | PASS |
| 20 | 99.62 % | 0.0452 | PASS |
| 50 | 99.60 % | 0.0712 | PASS |
| 100 | 99.58 % | 0.1132 | **FAIL** |
| 200 | 99.57 % | 0.1987 | **FAIL** |

**The set passes up to about 83 FIT per million gates.** For comparison, the model uses 500 FIT per million flops, also a placeholder.

**Trial without PEC.** SM-06 works only in messages with PEC. When no message uses it the lowest metric is 99.61 % / 99.62 %, still a pass.


Limits for ASIL D: SPFM >= 99 %, LFM >= 90 %, PMHF < 0.1 FIT (1 % share of the item target).

Selected configuration, failure modes ranked by residual failure rate:

| Row | Block | Type | Failure mode | Lambda (FIT) | DC RF | Residual (FIT) |
|---|---|---|---|---|---|---|
| FM-016 | SBUS | transient | Held address, data or strobe wrong | 0.03203 | 70.00 % | 0.009608 |
| FM-022 | SBUS | transient | Access never gets its ready | 0.00596 | 10.00 % | 0.005366 |
| FM-133 | QTRX | transient | Bit of a stored received byte wrong | 0.48750 | 99.00 % | 0.004875 |
| FM-194 | MON | transient | Hold or byte lost between detector and target engine | 0.00421 | 0.00 % | 0.004207 |
| FM-125 | QTTX | transient | Bit of a stored target byte wrong | 0.29250 | 99.00 % | 0.002925 |
| FM-093 | QCMD | transient | Bit of a stored command wrong | 0.27200 | 99.00 % | 0.002720 |
| FM-101 | QRESP | transient | Bit of a stored response wrong | 0.27200 | 99.00 % | 0.002720 |
| FM-109 | QTX | transient | Bit of a stored data word wrong | 0.27200 | 99.00 % | 0.002720 |
| FM-117 | QRX | transient | Bit of a stored read word wrong | 0.27200 | 99.00 % | 0.002720 |
| FM-075 | HCTL | transient | Bit of a word wrong | 0.21744 | 99.00 % | 0.002174 |
| FM-182 | PAD | transient | Input synchroniser wrong | 0.00282 | 60.00 % | 0.001130 |
| FM-020 | SBUS | transient | Error answer lost | 0.00104 | 0.00 % | 0.001039 |
| FM-057 | CSR | transient | Timing value wrong | 0.11664 | 99.00 % | 0.000933 |
| FM-007 | GLUE | transient | Access never gets its ready | 0.00077 | 0.00 % | 0.000770 |
| FM-059 | CSR | transient | Role, own address or mode wrong | 0.07541 | 99.00 % | 0.000754 |

The complete tables are in the workbook.

### Result of each safety goal (CFG-11)

| Goal | Text | ASIL | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Limits (SPFM, LFM, PMHF) | Unused allowance | Own modes controlled | Verdict | Failed gates |
|---|---|---|---|---|---|---|---|---|---|---|---|
| SG-01 | The controller shall not deliver wrong data or status without an indication. | D | 99.72 % | 99.66 % | 96.68 % | 0.0249 | >= 99 %, >= 90 %, < 0.1 FIT | 66.19 % | 99.63 % | PASS | - |
| SG-02 | The controller shall not send a wrong or unintended command without an indication. | D | 99.76 % | 99.66 % | 96.68 % | 0.0245 | >= 99 %, >= 90 %, < 0.1 FIT | 66.62 % | 99.64 % | PASS | - |
| SG-03 | The target shall not send or accept wrong data without an indication. | D | 99.70 % | 99.64 % | 96.74 % | 0.0279 | >= 99 %, >= 90 %, < 0.1 FIT | 64.83 % | 99.63 % | PASS | - |
| SG-04 | The IP shall not block the bus or stop its service without an indication. | D | 99.60 % | 99.84 % | 97.32 % | 0.0162 | >= 99 %, >= 90 %, < 0.1 FIT | 60.56 % | 99.29 % | PASS | - |

Each safety goal is judged on its own and the weakest one decides. A goal counts all failure modes of the blocks that can violate it; modes without effect on it are safe faults. `Own modes controlled` leaves these safe faults out: a low value next to a PASS means that the logic of this goal is weak and only small compared with its blocks. `Unused allowance` is the part of the permitted uncovered failure rate that is still free.

### Result of each block (CFG-11)

A block without protection stays visible here, also when the total passes.

| Block | Name | SPFM perm. | SPFM trans. | Residual (FIT) | Part of all residual | Note |
|---|---|---|---|---|---|---|
| SBUS | u_sfty_bus | 98.70 % | 97.62 % | 0.017089 | 29.46 % | mechanism, counted in the LFM |
| QTRX | target receive queue | 98.91 % | 99.33 % | 0.005855 | 10.09 % | below the target |
| MON | u_sfty_mon | 95.30 % | 95.30 % | 0.004707 | 8.11 % | mechanism, counted in the LFM |
| QTTX | target transmit queue | 98.85 % | 99.41 % | 0.003847 | 6.63 % | below the target |
| QCMD | command queue | 98.50 % | 99.17 % | 0.003514 | 6.05 % | below the target |
| QRESP | response queue | 98.50 % | 99.17 % | 0.003514 | 6.05 % | below the target |
| QTX | transmit queue | 98.50 % | 99.17 % | 0.003514 | 6.05 % | below the target |
| QRX | receive queue | 98.50 % | 99.17 % | 0.003514 | 6.05 % | below the target |
| HCTL | own logic of u_host | 99.35 % | 99.31 % | 0.003321 | 5.72 % | - |
| CSR | u_csr | 99.29 % | 99.47 % | 0.002709 | 4.67 % | - |
| PAD | u_pad and pin cells | 97.27 % | 97.35 % | 0.001600 | 2.75 % | below the target |
| GLUE | u_glue, u_apb_event, u_tie | 84.10 % | 90.82 % | 0.001259 | 2.17 % | below the target |
| BIT | u_ctrl_bit | 99.00 % | 99.00 % | 0.001169 | 2.01 % | - |
| TGT | u_tgt | 99.08 % | 99.09 % | 0.001057 | 1.82 % | - |
| CMD | u_ctrl_cmd | 99.15 % | 99.17 % | 0.001023 | 1.76 % | - |
| CLKRST | u_rst_core, u_rst_apb | 90.00 % | 90.00 % | 0.000212 | 0.36 % | below the target |
| WAKE | gen_wake | 99.24 % | 99.24 % | 0.000082 | 0.14 % | - |
| WAKE2 | gen_wake_c | 99.81 % | 99.85 % | 0.000017 | 0.02 % | mechanism, counted in the LFM |
| LSA_CPY | u_copy_cmd, u_copy_bit, u_copy_tgt | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| DCLS | u_sfty_dcls, own logic | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |
| LSB_CPY | u_copy_host, u_copy_pad | 100.00 % | 100.00 % | 0.000000 | 0.00 % | mechanism, counted in the LFM |

### Sensitivity of the verdict (CFG-11)

Verdict of CFG-11 with other inputs:

| Changed input | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Weakest goal | Verdict |
|---|---|---|---|---|---|---|
| As modelled | 99.60 % | 99.64 % | 96.68 % | 0.0279 | SG-04 | PASS |
| Equal shares for all failure modes of a block | 98.14 % | 98.35 % | 96.81 % | 0.1621 | SG-04 | FAIL |
| No safe faults | 61.45 % | 56.75 % | 94.70 % | 3.4407 | SG-03 | FAIL |
| All base failure rates doubled | 99.60 % | 99.64 % | 96.68 % | 0.0558 | SG-03 | PASS |

Coverage of one mechanism that may be lost, as a fraction of its value, while every gate still passes. A mechanism that decides the verdict needs evidence first:

| Mechanism | Name | Coverage that may be lost | Meaning | Coverage method |
|---|---|---|---|---|
| SM-07 | Queue CRC with sequence count | 6.07 % | DECIDES THE VERDICT | formula |
| SM-08 | Register shadow copy | 18.16 % | - | expert |
| SM-11 | APB code behind the crossing | 19.53 % | - | formula |
| SM-09A | Engine lockstep (DCLS) | 22.38 % | - | expert |
| SM-13 | Transaction watchdogs | 39.40 % | - | expert |
| SM-01 | APB parity | none is needed | - | expert |
| SM-02 | Queue word parity | none is needed | - | expert |
| SM-03 | Register parity | none is needed | - | expert |
| SM-04 | Illegal state detection | none is needed | - | expert |
| SM-05 | SCL low and extend time-outs | none is needed | - | expert |
| SM-06 | Packet error code (PEC) | none is needed | - | expert |
| SM-09B | Host and pad lockstep (DCLS) | none is needed | - | expert |
| SM-10 | Pad output monitor | none is needed | - | expert |
| SM-12 | Alarm collector and error injection | none is needed | - | expert |
| SM-14 | Duplicate wake-up detector | none is needed | - | expert |
| SM-15 | External clock monitor | none is needed | - | expert |
| SM-16 | External reset monitor | none is needed | - | expert |
| SM-17 | External start-up LBIST | none is needed | - | expert |
| SM-18 | Queue word check | none is needed | - | expert |
| SM-19 | Action and interrupt register check | none is needed | - | expert |

### Base failure rates

| Item | Value and source |
|---|---|
| Method | placeholder values, not from a handbook or a supplier; replace them before the result is used |
| Technology | not chosen (generic CMOS, assumed) |
| Mission profile | 10 000 operating hours, assumed (AOU-15); no temperature profile given |
| Junction temperature (C) | not given; the placeholders are not scaled with the temperature |
| Confidence level | not given; the values are assumed, not measured |
| Soft error conditions | sea level assumed; no derating by altitude, shielding or operating time |
| Package | not included; the integrator adds the share of the package |
| Scaling to the target conditions | none |
| Transients of combinational logic | not counted, because no data exist. This is an open point and not a proof that they are small: the core clock is up to 600 MHz. With an added rate the D set passes up to about 84 FIT per million gates (section 8) |
| logic_permanent_per_mgate = 2 FIT | placeholder; replace with foundry data (assumed) |
| memory_permanent_per_mbit = 1 FIT | placeholder; replace with foundry data (assumed) |
| flop_transient_per_mflop = 500 FIT | placeholder; replace with foundry data (assumed) |
| memory_transient_per_mbit = 700 FIT | placeholder; replace with foundry data (assumed) |

## 9. Safety score of each configuration

The verdict column uses the limits of the target ASIL of this file for every row.

`optimize` proves that no smaller set saves much: the smallest set that passes needs 106.14 % area against 106.50 %. The difference is the second wake detector (SM-14); SM-19 is also not needed for the pass and is kept for the margin.

| Config | Name | SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Verdict | Failed gates | Weakest goal | Worst row | At integration | Element alone |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| CFG-0 | No mechanism | 41.25 % | 39.54 % | 84.12 % | 1.5292 | 0.00 % | 25.1 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | SG-02 | FM-133 | - | same |
| CFG-1 | Parity and time-outs only | 61.72 % | 70.54 % | 76.23 % | 0.7393 | 0.00 % | 33.3 | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF | SG-03 | FM-133 | SM-15, SM-16 | FAIL (estimate), 33.2 |
| CFG-9 | ASIL B set of version 0.4 | 96.17 % | 97.82 % | 96.37 % | 0.1556 | 90.17 % | 61.0 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | SG-03 | FM-057 | SM-15, SM-16, SM-17 | FAIL (estimate), 60.7 |
| CFG-10 | ASIL B set | 96.51 % | 98.05 % | 96.38 % | 0.1393 | 90.17 % | 64.0 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | SG-03 | FM-057 | SM-15, SM-16, SM-17 | FAIL (estimate), 63.7 |
| CFG-10N | ASIL B set, SoC part missing | 96.48 % | 98.02 % | 95.79 % | 0.1412 | 90.17 % | 63.7 | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF | SG-03 | FM-057 | - | same |
| CFG-8 | ASIL D set of version 0.4 | 99.39 % | 99.45 % | 96.67 % | 0.0442 | 106.34 % | 93.3 | PASS (estimate) | - | SG-03 | FM-016 | SM-15, SM-16, SM-17 | PASS (estimate), 93.3 |
| CFG-11 | ASIL D set | 99.60 % | 99.64 % | 96.68 % | 0.0279 | 106.34 % | 93.3 | PASS (estimate) | - | SG-04 | FM-016 | SM-15, SM-16, SM-17 | PASS (estimate), 93.3 |
| CFG-11N | ASIL D set, SoC part missing | 99.58 % | 99.62 % | 96.66 % | 0.0298 | 106.34 % | 93.3 | PASS (estimate) | - | SG-04 | FM-016 | - | same |

> **Note:** Mechanisms under `At integration` are implemented outside this element, by the integrator, and are credited in the metrics, score and verdict. The credit is valid only when the integrator fulfils the named Assumption of Use; `Element alone` shows the result without it. Their hardware, failure rate and area are not in this FMEDA.

| ID | Mechanism at integration | Assumption of Use | Text |
|---|---|---|---|
| SM-15 | External clock monitor | AOU-04 | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. |
| SM-16 | External reset monitor | AOU-05 | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets at o_rst_n_core_mon and o_rst_n_apb_mon. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. |
| SM-17 | External start-up LBIST | AOU-06 | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. The time between two such tests is at most 12 h (the assumed multiple-point fault detection interval). Software repeats the injection for each selection of the coding tables in HDS 11.2.17, because one injection tests one compare. |

A configuration passes only when every gate passes. The score ranks configurations and never offsets a failed gate.

| Config | Mechanisms | Note |
|---|---|---|
| CFG-0 | none | reference point |
| CFG-1 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-15, SM-16 | mechanisms of a build with PARA_ASIL_TARGET = 0; comparison only, the check bits of the queues are still counted |
| CFG-9 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13, SM-15, SM-16, SM-17, SM-18 | SM-19 not credited; comparison |
| CFG-10 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13, SM-15, SM-16, SM-17, SM-18, SM-19 | PARA_ASIL_TARGET = 1, with the external monitors and LBIST of the SoC |
| CFG-10N | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13, SM-18, SM-19 | when the integrator leaves out SM-15, SM-16 and SM-17 |
| CFG-8 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-15, SM-16, SM-17, SM-18 | SM-19 not credited; comparison |
| CFG-11 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-15, SM-16, SM-17, SM-18, SM-19 | PARA_ASIL_TARGET = 2, with the external monitors and LBIST of the SoC |
| CFG-11N | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-18, SM-19 | when the integrator leaves out SM-15, SM-16 and SM-17 |

### Least hardware for ASIL D

Designs that reach every gate:

| Design | Aim | Mechanisms | Area | Latency (cycles) | Unused allowance | Weakest goal | Verdict | Proof |
|---|---|---|---|---|---|---|---|---|
| Selected: CFG-11 | choice of the user | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-15, SM-16, SM-17, SM-18, SM-19 | 106.34 % | 14 | 60.56 % | SG-04 | PASS | - |
| Smallest area | least added area that passes | SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-11, SM-12, SM-13, SM-18, SM-15, SM-16 | 105.98 % | 14 | 37.23 % | SG-03 | PASS | proven minimum |
| Balanced | least added area that keeps 25 % of every allowance unused | SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-11, SM-12, SM-13, SM-18, SM-15, SM-16 | 105.98 % | 14 | 37.23 % | SG-03 | PASS | proven minimum |
| Largest margin | largest margin that was found | SM-04, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-11, SM-12, SM-13, SM-14, SM-18, SM-19, SM-15, SM-16 | 106.34 % | 14 | 60.56 % | SG-04 | PASS | best found |

The search obeys every gate of every goal, the fault tolerant time, the alarm path, `requires` and `excludes`, the measures against dependent failures, and the limits in `optimize`. It cannot know a reason that is missing in the model: a mechanism that serves availability, debug or a customer requirement belongs in `optimize.must`.

What each mechanism of CFG-11 buys:

| Mechanism | Name | Added kgate | Latency (cycles) | Power | Verification effort | Residual FIT it removes | FIT per kgate | What fails without it |
|---|---|---|---|---|---|---|---|---|
| SM-09A | Engine lockstep (DCLS) | 76.49 | 0 | - | high | 0.148330 | 0.001939 | SPFM permanent, SPFM transient, PMHF, SM-09B needs it |
| SM-11 | APB code behind the crossing | 25.90 | 13 | - | high | 0.020909 | 0.000807 | SPFM permanent, SM-08 needs it, SM-18 needs it, SM-19 needs it |
| SM-09B | Host and pad lockstep (DCLS) | 18.53 | 0 | - | high | 0.050109 | 0.002704 | SPFM permanent, SM-19 needs it |
| SM-12 | Alarm collector and error injection | 3.33 | 0 | - | medium | -0.004707 | -0.001416 | SM-07 needs it, SM-08 needs it, SM-09A needs it, SM-09B needs it, SM-10 needs it, SM-11 needs it, SM-13 needs it, SM-14 needs it, SM-18 needs it, SM-19 needs it, alarm path |
| SM-14 | Duplicate wake-up detector | 0.43 | 0 | - | medium | 0.006472 | 0.015156 | extra: only check of the wake detector, whose faults are controlled to about 40 % without it |
| SM-01 | APB parity | 0.00 | 0 | - | low | 0.000094 | no gates | extra: first check of an access; also covers PPROT and select, which the code of SM-11 does not contain |
| SM-02 | Queue word parity | 0.00 | 0 | - | low | 0.000000 | no gates | extra: finds a wrong queue word with target 0; stays for one register map and one driver |
| SM-03 | Register parity | 0.00 | 0 | - | low | 0.000000 | no gates | extra: finds a wrong register with target 0; stays for one register map and one driver |
| SM-04 | Illegal state detection | 0.00 | 0 | - | low | 0.000655 | no gates | extra: leads back to the idle state; no added hardware that counts |
| SM-05 | SCL low and extend time-outs | 0.00 | 0 | - | low | 0.000000 | no gates | extra: SMBus asks for these time-outs |
| SM-06 | Packet error code (PEC) | 0.00 | 0 | - | medium | 0.001808 | no gates | SM-09B needs it, SM-14 needs it |
| SM-07 | Queue CRC with sequence count | 0.00 | 1 | - | medium | 0.878078 | no gates | SPFM permanent, SPFM transient, PMHF |
| SM-08 | Register shadow copy | 0.00 | 0 | - | medium | 0.080581 | no gates | SPFM permanent, SPFM transient, PMHF, SM-05 needs it, SM-09A needs it, SM-09B needs it, SM-13 needs it |
| SM-10 | Pad output monitor | 0.00 | 0 | - | medium | 0.000000 | no gates | extra: only check of the output cells, which sit behind the lockstep |
| SM-13 | Transaction watchdogs | 0.00 | 0 | - | medium | 0.033066 | no gates | SPFM permanent |
| SM-15 | External clock monitor | 0.00 | 0 | - | medium | 0.000042 | no gates | SM-08 needs it, SM-09A needs it, SM-09B needs it, SM-14 needs it |
| SM-16 | External reset monitor | 0.00 | 0 | - | medium | 0.001863 | no gates | SM-08 needs it, SM-09A needs it, SM-09B needs it |
| SM-17 | External start-up LBIST | 0.00 | 0 | - | medium | 0.000000 | no gates | extra: finds latent faults that the error injections do not reach, such as the other bits of a compare |
| SM-18 | Queue word check | 0.00 | 0 | - | medium | 0.013828 | no gates | SM-07 needs it, SM-09B needs it |
| SM-19 | Action and interrupt register check | 0.00 | 0 | - | medium | 0.016285 | no gates | extra: closes the write path of the action registers and the raw interrupt bits (REC-16, REC-18) |

## 10. Verification and fault injection plan

The plan below measures coverage and **has not been run**. The simulation of the IP shows the function of the mechanisms: TEST-028 to TEST-036 and TEST-038 to TEST-045 pass, and 60 of 60 faults put into copies of the RTL were found; faults 23 to 45 and 51 to 60 are in the safety mechanisms (`verification/docs/dv_spec.md`, 2026-12-31). These faults were chosen by hand, so they are no coverage value. The population of the bit flips is the number of flops times 1 000 random times; the population of the stuck-at faults is two for each estimated gate and has to be replaced by the fault list of the netlist.

| ID | Target | Fault model | Level | Mechanism | Faults / fault list | Faults needed | Confidence | Workload | Observation points | Diagnostic points | Window (ms) | Pass criterion | Measured coverage |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| FI-01 | storage, pointers and read select of the six queues | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-07 | 4144 / 6031000 | 4144 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 1 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-02 | 31 protected registers, write decode and copy | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-08 | 4138 / 1818000 | 4138 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-03 | both copies of the engines | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-09A | 4134 / 1328000 | 4134 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-04 | both copies of the host and pad logic | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-09B | 4139 / 2038000 | 4139 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-05 | output flops and cells of SCL and SDA | stuck-at 0 and 1, about 40 places x 10 times | netlist | SM-10 | 250 / 400 | 250 | 99 %, +/- 5 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.1 | measured coverage at least 90 % at the lower bound | not run |
| FI-06 | path from u_glue to u_csr and back | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-11 | 4095 / 322000 | 4095 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | no wrong word without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-07 | blocked queue, stopped engine, held SCL | stuck-at on state, pointers and valid flags, about 600 places x 2 | netlist | SM-13 | 428 / 1200 | 428 | 99 %, +/- 5 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 41 | both lines released within 41 ms; coverage at least 90 % at the lower bound | not run |
| FI-08 | both wake detectors with their clock cells | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-14 | 3758 / 40000 | 3758 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 1 | no missed wake-up without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-09 | SoC: both clocks and both resets | stop, wrong frequency, unexpected reset; 12 cases x 100 times | rtl | SM-15 | 428 / 1200 | 428 | 99 %, +/- 5 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | fault manager of the SoC | 1 | SoC alarm within 1 ms while the IP does not run (work of the integrator) | not run |
| FI-10 | write data capture, i2c_cmd, i2c_tx, i2c_t_tx, port decode | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-18 | 4043 / 160000 | 4043 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | no wrong word without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-11 | i_clk_core of both copies | short clock pulse with random width and time | netlist | SM-09A | 623 / 10000 | 623 | 99 %, +/- 5 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | no pulse leaves both copies equal and wrong | not run |
| FI-12 | i2c_sfty_raw, both rails and their logic | stuck-at 0 and 1, about 200 places x 2 | netlist | SM-12 | 250 / 400 | 250 | 99 %, +/- 5 % | start-up sequence of HDS 11.2.17 | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 51 | each fault seen by the start-up injections or by unequal rails; at least 90 % at the lower bound | not run |
| FI-13 | action registers, raw interrupt bits, their write decode and the check | bit flip in a flop, population = flops x 1 000 random times | rtl | SM-19 | 3979 / 98000 | 3979 | 99 %, +/- 2 % | abort, resume, recovery, each queue clear and the acknowledge by software between messages, with hardware clears in the same cycle; wake-up, alert request, and events next to clears of the raw interrupt bits | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | no wrong or lost action or interrupt event without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-21 | storage, pointers and read select of the six queues | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-07 | 4015 / 125616 | 4015 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 1 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-22 | 31 protected registers, write decode and copy | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-08 | 3955 / 85272 | 3955 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-23 | both copies of the engines | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-09A | 3836 / 51084 | 3836 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-24 | both copies of the host and pad logic | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-09B | 3909 / 67876 | 3909 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-26 | path from u_glue to u_csr and back | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-11 | 3075 / 11886 | 3075 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | no wrong word without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-28 | both wake detectors with their clock cells | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-14 | 1208 / 1704 | 1208 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 1 | no missed wake-up without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-30 | write data capture, i2c_cmd, i2c_tx, i2c_t_tx, port decode | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-18 | 1741 / 3000 | 1741 | 99 %, +/- 2 % | controller and target messages of random length with PEC, queue at both limits, clock hold by the other device | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | no wrong word without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |
| FI-33 | action registers, raw interrupt bits, their write decode and the check | stuck-at 0 and 1, population = 2 x estimated gates | netlist | SM-19 | 1580 / 2550 | 1580 | 99 %, +/- 2 % | abort, resume, recovery, each queue clear and the acknowledge by software between messages, with hardware clears in the same cycle; wake-up, alert request, and events next to clears of the raw interrupt bits | SCL, SDA, o_apb_prdata, o_apb_pslverr, interrupts | i2c_sfty_raw and both alarm rails | 0.01 | no wrong or lost action or interrupt event without an alarm; lower bound of the measured coverage at least 99 % (not more than a few undetected dangerous faults); else lower the value in the FMEDA | not run |

The coverage counts detected faults against all dangerous faults; safe faults are left out. The model may claim at most the lower bound.

## 11. Open issues

| ID | Issue | Owner | Impact |
|---|---|---|---|
| OI-01 | All failure rates are placeholders. The coverages come from judgment, except SM-07 and SM-11, which have a formula; none is measured. | foundry contact, safety manager | the verdict is an estimate and not sign-off evidence |
| OI-05 | The shares of the failure modes come from flop counts for transient faults, and from a split of the estimated gates for permanent faults. | designer | replace them after synthesis |
| OI-06 | The clock trees are not in the RTL, so their failure rate is only a share of the small block CLKRST. | physical design | the clock contribution is larger after the clock tree is built |
| OI-07 | The method counts the hardware of the mechanisms in the SPFM, and this hardware has no single-point faults. | safety manager | section 8 also gives the value for the functional logic alone |
| OI-10 | The sizes are a text estimate from the RTL, not a synthesis result. The delay stages of the lockstep are larger than planned (6 624 flops against 1 180). | designer | area and the weight of each block change after synthesis |
| OI-13 | Closed by REC-18: the raw interrupt bits, i2c_t_wake.arm and i2c_t_alert.alert_req are compared by SM-19. An interrupt event that is lost before the register is covered by the lockstep in the ASIL D set and by nothing in the ASIL B set. | designer | none for the register bits; the event logic of the ASIL B set stays a single-point fault and is counted |
| OI-14 | The verdict is given for each goal, so the goals named by each failure mode decide it. One total over all goals gives 99.23 % / 99.42 %, also a pass. An independent review of the assignment has not been made. | safety engineer | a missing goal would make the result too good |
| OI-11 | PPROT is in the APB parity but not in the request code (m_i2c_sfty_bus.sv:370). | designer | a wrong protection level can refuse an access, or allow one that software should not make |
| OI-16 | Transients of combinational logic are not counted, because no data exist. The set passes only up to about 84 FIT per million gates. | foundry contact, safety manager | the verdict can change to a fail when the data are known |
| OI-17 | No netlist exists, so nobody has checked that synthesis keeps both copies, the register copy, the code flops and both rails. An equivalence check does not find a merged copy. | integrator, IP designer | a merged copy removes the coverage of its mechanism |
| OI-18 | None of the planned fault campaigns has been run (section 11). | verification engineer | SM-07 and SM-08 decide the verdict and need it first |
| OI-19 | A synthesis tool that changes the state codes, or removes states that it cannot reach, can remove the compare of SM-04 and changes the depth of the state logic. Yosys did this on the RTL before 2026-12-31. No assumption of use forbids it yet. | SoC synthesis engineer; decision of the safety engineer on a new assumption of use | SM-04 and the state compares of SM-09A can be missing in the netlist although the RTL has them; check the netlist for them |

## 12. Improvement recommendations

The effect is that of the recommendation alone, added to CFG-11.

| ID | Priority | Finding | Change | Mechanisms | Blocks | Effect | Alternative | Verification | Status |
|---|---|---|---|---|---|---|---|---|---|
| REC-01 | must | v0.1: The parity of a queue word does not see a lost, repeated or stale word, ends at the output stage, and a bad received word or response is still delivered. | Done in the RTL of commit e723c75. SM-07 covers all six queues. A bad received word is still given to software, with the alarm (AOU-13). | SM-07, SM-02 | own logic of u_host, command queue, response queue, transmit queue, receive queue, target transmit queue, target receive queue | not visible in the metrics | Store the CRC in place of the parity bits: 520 flops less, but SM-02 is then removed. | Flip each storage, pointer and select bit; measure the coverage. | done |
| REC-02 | must | v0.1: The three engines have no redundancy. Only unused state codes are seen. | Done in the RTL of commit e723c75. Add SM-09A in i_clk_core. Move u_sync_hold (m_i2c_tgt.sv:1148) out of u_tgt first, and pass the byte of the wake detector through a stage in i_clk_core, so that no signal of another domain enters the lockstep. | SM-09A, SM-04 | u_ctrl_cmd, u_ctrl_bit, u_tgt | not visible in the metrics | PEC and a CRC by software: much smaller, but no cover for unintended commands. | Fault injection in both copies; CDC check of the boundary. | done |
| REC-03 | must | v0.1: The safety interrupt has one rail and is off after reset, because all bits of i2c_s_irq_en reset to 0. | Done in the RTL of commit e723c75. SM-12 latches each alarm without an enable and drives two rails. | SM-12 | own logic of u_host, u_csr | not visible in the metrics | Reset the four enable bits to 1: one small change that removes AOU-02, but the rail stays single. | Raise each alarm directly after reset; stuck-at on each rail. | done |
| REC-04 | must | v0.1: The time-outs are off when their limit is 0, and nothing limits a command that waits for a queue. | Done in the RTL of commit e723c75. Add SM-13: watchdogs with an upper limit of 40 ms that software cannot turn off, on their own tick counter. | SM-13, SM-05 | u_ctrl_cmd, u_tgt, u_pad and pin cells, own logic of u_host | not visible in the metrics | Forbid the value 0 in PARA_ASIL_TARGET 1 and 2: smaller, but a blocked queue stays unseen. | Block each queue and stop each engine; measure the time to the alarm. | done |
| REC-05 | must | v0.1: Register parity is made from the stored value, so a wrong write is not seen, and the decode and the read multiplexer have no check. | Done in the RTL of commit e723c75. Add SM-08 for target 2: inverted copy with its own decode and read multiplexer. | SM-08, SM-03 | u_csr | not visible in the metrics | For target 1: software reads each register back after the write, before it sets the enable. This covers the write but not later faults of the read path. | Flip each register bit; fault injection in the decode and the read multiplexer. | done |
| REC-06 | must | v0.1: The APB parity ends in u_glue; the way from there to the queues and back has no code. | Done in the RTL of commit e723c75. SM-11 checks the code behind the crossing and makes the read code from a second read path. The word between the registers and the queues was open in version 0.2 and is covered by SM-18 (REC-14). | SM-11 | u_glue, u_apb_event, u_tie, u_csr | not visible in the metrics | A CRC and a message counter made by software over the data bytes: covers the whole way to the other device, but not the command words. | Fault injection between u_glue, u_csr and u_host. | done |
| REC-07 | must | v0.1: The output of the engines is not checked behind the last cell, and a sent 0 that reads as 1 is not seen. | Done in the RTL of commit e723c75. Add SM-10: compare both output enables behind the cells, and a driven low with the line. | SM-10 | u_pad and pin cells | not visible in the metrics | Rely on the PEC and on the missing acknowledge: no cover for a line that stays low. | Stuck-at on both output cells. | done |
| REC-09 | must | v0.1: The levels, output stages and interrupts of u_host and the filters and timers of u_pad have no redundancy. | Done in the RTL of commit e723c75. Add SM-09B for target 2 in i_clk_core. Move u_sync_scl, u_sync_sda and u_sync_alert and the clock cells of the wake detector out of u_pad first. | SM-09B | own logic of u_host, u_pad and pin cells | not visible in the metrics | Parity on the level counters and SM-07: smaller, but the interrupts and the bus state stay open. | Fault injection in both copies; CDC check of the boundary. | done |
| REC-10 | must | v0.1: The wake detector works alone while the core clock is off, and a missed address gives no report. | Done in the RTL of commit e723c75. Add SM-14 for target 2: a second detector on its own clock cells, compared after the clock runs. It is not a lockstep, because it is not in i_clk_core. | SM-14 | gen_wake, u_pad and pin cells | not visible in the metrics | Do not use the wake-up function in a safety application (assumption of use). | Bit flip and stuck-at in each detector; metastability model on the compare. | done |
| REC-11 | must | The IP cannot see a failed clock or reset, and this function stays outside the IP by decision. | SoC integrator: build SM-15, SM-16 and SM-17 as in AOU-04 to AOU-06. The IP part is done: both synchronised resets are outputs (m_i2c_top.sv:132). | SM-15, SM-16, SM-17 | u_rst_core, u_rst_apb | not visible in the metrics | none inside the IP | Review of the SoC safety concept. | proposed |
| REC-13 | must | v0.1: the ASIL B set without SM-11 missed the SPFM. | Done in the RTL of commit e723c75. SM-11 is in the ASIL B set. | SM-11, SM-08 | u_csr, u_glue, u_apb_event, u_tie | not visible in the metrics | none open | Fault injection in u_csr; measured coverage of SM-11 at least 99 %. | done |
| REC-14 | must | v0.2: a command or data word has no code and no copy between the code check of the bus stage and the push into the queue. The write data capture of u_csr, the registers i2c_cmd, i2c_tx and i2c_t_tx and their write decode are on this way. The CRC is made after it, so a wrong word gets a right CRC (m_i2c_sfty_bus.sv:389, m_i2c_host.sv:388, m_i2c_host.sv:546). | Done in the RTL of 2026-12-28 (HDS DEC-032, DEC-033). SM-18 compares each word that software writes to a queue with the held access and reports a lost, added or misplaced word. No change for the APB manager or for software. | SM-18 | u_csr, own logic of u_host, u_sfty_bus | not visible in the metrics | Make the CRC in u_sfty_bus from the held access and carry it with the word: the same cover, but it changes the host interface. Or an end-to-end CRC and counter by software: no RTL change, but no cover for the command words. | Bit flip and stuck-at in the write data capture, the three registers and the port decode. | done |
| REC-17 | must | v0.6: the safe state released the lines in u_pad, but the hold of the wake detector was added behind it. A detector with a stuck hold kept SCL low, and the IP could only report it. This is BUG-013 of the implementation review, rated critical; the priority could of version 0.6 was too low. | Done in the RTL of 2026-12-29 (HDS DEC-039). The hold of both detectors is gated with the flop of the safe state in front of the last cells of the SCL enable. | SM-10, SM-13 | u_pad and pin cells, gen_wake | not visible in the metrics | The SoC resets the IP after the alarm. This is still needed when the hold stays after the alarm is cleared (HDS section 11.2.18). | TEST-043 of the HDS (test 34 of dv_spec): stuck hold of each detector, and a hold of a real wake-up. | done |
| REC-08 | should | v0.7: some checkers were only partly reached: SM-02 in the transmit queue only, SM-03 in the seven timing registers only (7 of 31; versions up to 0.7 named 10 by mistake), SM-04 in the command engine only, SM-09A in the compare of the command engine only, SM-10 for SCL only and without the line check, SM-09B in the compare of the host logic only. The same held for SM-01 (1 of 10 parity bits) and SM-08 (1 of 31 registers), which this list had missed. This is BUG-018 of the implementation review. | Done in the RTL of 2026-12-31 (HDS DEC-041). The field i2c_sfty_inj.chk_sel selects the compare, and que_sel also selects the queue of inj_que. The value 0 keeps the compare of the older RTL. | SM-02, SM-03, SM-04, SM-09A, SM-10, SM-09B | u_sfty_mon, own logic of u_host, u_ctrl_cmd, u_ctrl_bit, u_tgt, u_sfty_dcls, own logic | not visible in the metrics | Leave these parts to the start-up LBIST (SM-17); the latent fault metric already counts it. | TEST-045 of the HDS (test 36 of dv_spec): each selection, one after the other. | done |
| REC-12 | should | The PEC is optional for each command, and it is checked only at the end of the message. | Software uses the PEC for each safety message and keeps the message within 8 ms (AOU-08, AOU-09). | SM-06 | u_ctrl_cmd, u_tgt | not visible in the metrics | A CRC and a message counter in the data for devices without PEC. | Message with a wrong PEC in both roles. | proposed |
| REC-15 | should | An APB access that never gets PREADY is not seen by the IP. The bus stage reports only an unused state (m_i2c_sfty_bus.sv:553). | SoC integrator: time limit for each APB access (AOU-16). | SM-04, SM-11 | u_glue, u_apb_event, u_tie, u_sfty_bus | not visible in the metrics | A time limit in u_glue that ends the access with PSLVERR and sets alm_bus_edc: about 60 gates, but it uses the APB clock. | Stop the state machine of the bus stage in each state. | proposed |
| REC-16 | should | v0.4: the write event check compared only events that came. A write that reached no register was not reported, and the action bits had no check. | Done in the RTL of 2026-12-28 (HDS DEC-034, DEC-035). SM-19 compares both action registers in every cycle and reports a lost write event. No change for the APB manager or for software. | SM-19 | u_sfty_bus, u_csr | not visible in the metrics | Software reads the queue levels and the status after each clear. | Stuck-at 0 on each write enable; bit flip in each action bit. | done |
| REC-18 | could | v0.5: the 34 raw interrupt bits, i2c_t_wake.arm and i2c_t_alert.alert_req had no check of their value. | Done in the RTL of 2026-12-28 (HDS DEC-036, DEC-037). SM-19 compares both bits and the 34 raw interrupt bits in every cycle. An expected value that is made again in every cycle takes the place of a second copy. No change for the APB manager or for software. | SM-19 | u_sfty_bus, u_csr | not visible in the metrics | Software uses a time limit for each expected interrupt and reads the status when it ends. | Bit flip and stuck-at in each of these bits. | done |

### Effect of further mechanisms

Start: CFG-11 ASIL D set

| SPFM perm. | SPFM trans. | LFM | PMHF (FIT) | Area | Score | Failed gates |
|---|---|---|---|---|---|---|
| 99.60 % | 99.64 % | 96.68 % | 0.0279 | 106.34 % | 93.3 | none |

CFG-11 reaches every gate (estimate).

Largest residual failure modes that remain at the end of the path:

| Row | Block | Type | Failure mode | DC RF | Residual (FIT) |
|---|---|---|---|---|---|
| FM-016 | u_sfty_bus | transient | Held address, data or strobe wrong | 70.00 % | 0.009608 |
| FM-022 | u_sfty_bus | transient | Access never gets its ready | 10.00 % | 0.005366 |
| FM-133 | target receive queue | transient | Bit of a stored received byte wrong | 99.00 % | 0.004875 |
| FM-194 | u_sfty_mon | transient | Hold or byte lost between detector and target engine | 0.00 % | 0.004207 |
| FM-125 | target transmit queue | transient | Bit of a stored target byte wrong | 99.00 % | 0.002925 |
| FM-093 | command queue | transient | Bit of a stored command wrong | 99.00 % | 0.002720 |
| FM-101 | response queue | transient | Bit of a stored response wrong | 99.00 % | 0.002720 |
| FM-109 | transmit queue | transient | Bit of a stored data word wrong | 99.00 % | 0.002720 |

## 13. Systematic faults and freedom from interference

**Only lint is done.** The evidence that exists for the other activities is named in the last column; it is not enough to call them done. The metrics of section 8 say nothing about design faults.

All blocks have the ASIL of this file; no block of lower criticality is inside the IP. The interference table is about software and devices around it. The IP does not check who makes an APB access, so FFI-01 needs AOU-17.

Random hardware metrics say nothing about design errors. These activities control them:

| Activity | Status | Evidence or reason | Owner |
|---|---|---|---|
| Requirements are traced to design and tests | open | - | IP designer: the table in dv_spec 2.6 links each requirement to tests; REQ-IF-002 has no test, and REQ-SAFE-014 is only met in part (OPN-004) |
| Robust design principles are kept: synchronous, modular, defined after reset | open | - | IP designer: one edge, no latches, defined reset values, all asynchronous parts listed in HDS 7.1 to 7.3; no independent review is recorded |
| RTL coding rules are checked | open | - | owner of the register generator: rule check of 2026-12-28: no finding in the hand-written files; 60 in the generated register block (59 port names over 30 characters, 1 long comment line) |
| Lint is clean or every finding is explained | done | Verilator -Wall on 2026-12-28 for targets 1 and 2: no error, 2 warnings, both in the generated register block and explained: unused PPROT bits (ASM-004) and a net of the branch with two clocks | - |
| Clock domain crossings are reviewed | open | - | IP designer: crossings CDC-001 to CDC-013 are listed in HDS 7.2 and run with a metastability model, 64 of 64; no CDC tool run (dv_spec G4) |
| Reset domain crossings are reviewed | open | - | IP designer: resets listed in HDS 7.3; no RDC tool run (dv_spec G4) |
| Third-party macros are validated and used within their constraints | open | - | library owner: cells and modules of the common library are used; no version list and no delay data (dv_spec G5) |
| Functional verification covers every requirement | open | - | verification engineer: 125 of 125 runs in eight configurations and 37 of 37 hand-made faults on 2026-12-28 (dv_spec 10.1); no formal proof (G1) and no engineer review of the waveforms (G7) |
| Code and functional coverage are closed | open | - | verification engineer: no code and no functional coverage was measured (dv_spec G2) |
| Timing constraints and timing are reviewed | open | - | IP designer, integrator: sdc/vlsit_i2c.sdc exists; no timing run (dv_spec G5) |
| Netlist is equivalent to the RTL, safety logic is not optimised away | open | - | integrator: no netlist exists; the proof TEST-037 compares RTL with RTL for target 0 and says nothing about kept copies |
| Production test and its isolation in operation are reviewed | open | - | integrator, test team: scan ports exist; no test insertion and no pattern report |
| Equivalence, timing and clock crossings are checked again after test insertion and after layout | open | - | integrator: after test insertion and after layout: equivalence, timing, crossings and the count of the redundant cells |
| Physical independence is checked in the layout | open | - | integrator, physical design: separate regions for the copies, separate clock and reset branches (DFI-14, DFI-15) |
| Voltage drop, electromigration and crosstalk are signed off | open | - | integrator, physical design: voltage drop, electromigration, crosstalk |
| Design rules and layout against schematic are clean | open | - | integrator, physical design: design rules, layout against schematic |
| Manufacturing test coverage and screening of early failures are defined | open | - | integrator, test team: test coverage of the safety parts and screening of early failures |
| Characterisation, error injection and qualification are done on silicon | open | - | integrator, test team: characterisation, and each error injection on samples |
| Versions of specification, RTL, model and evidence are recorded | open | - | project lead: specification, RTL, model and tests are in one repository, and the RTL inventory keeps a checksum for each file; no build record of tools and libraries |
| Confidence in the tools is assessed | open | - | safety manager: no assessment of the tools; the workbook formulas give a second calculation of the metrics |

### Redundancy in the netlist

An equivalence check does not find a merged copy; the cells have to be counted in the netlist.

| ID | Mechanism | Kept through synthesis, test insertion and layout by |
|---|---|---|
| SM-05 | SCL low and extend time-outs | timers in kept modules, prescaler not shared with SM-13; prescaler flops of u_pad and u_sfty_mon counted in the netlist; not checked yet, no netlist exists |
| SM-07 | Queue CRC with sequence count | code made in one kept module and checked in another, with the queue flops between; code flops of all six queues counted in the netlist; not checked yet, no netlist exists |
| SM-08 | Register shadow copy | copy stored inverted; hierarchy of u_sfty_bus and u_csr kept, no merging of registers; flops of the copy counted in the netlist; not checked yet, no netlist exists |
| SM-09A | Engine lockstep (DCLS) | hierarchy of the copies kept, no merging of registers, no optimisation through the boundary; 2 cycle delay; flops of both copies, all compare groups and alarm flops counted in the netlist after synthesis and after layout; not checked yet, no netlist exists |
| SM-09B | Host and pad lockstep (DCLS) | as SM-09A for u_copy_host and u_copy_pad; not checked yet, no netlist exists |
| SM-10 | Pad output monitor | the monitor reads the net behind the output cells, which are library instances (m_i2c_top.sv:1845); hierarchy of u_sfty_mon kept; not checked yet, no netlist exists |
| SM-11 | APB code behind the crossing | code made by the APB manager and checked in u_sfty_bus; second read multiplexer not shared with the one of u_csr; flops of both counted in the netlist; not checked yet, no netlist exists |
| SM-12 | Alarm collector and error injection | two alarm flops with separate logic, no merging of the inverted flop (m_i2c_sfty_mon.sv:257 to :272); both found in the netlist; not checked yet, no netlist exists |
| SM-13 | Transaction watchdogs | own prescaler in u_sfty_mon, hierarchy kept; not checked yet, no netlist exists |
| SM-14 | Duplicate wake-up detector | separate library clock cells and synchroniser for each detector (m_i2c_top.sv:1749); hierarchy of both kept; flops of both counted in the netlist; not checked yet, no netlist exists |
| SM-19 | Action and interrupt register check | hierarchy of u_sfty_bus kept; the 14 and 34 expected bits, the compare and its flop found in the netlist; not checked yet, no netlist exists |

### Freedom from interference

| ID | Kind | From | To | Interference | Measure | Verification |
|---|---|---|---|---|---|---|
| FFI-01 | memory | other software on the APB | registers and queues | it changes the setup or puts a word into a queue, with a right code | address filter of the SoC (AOU-17); the IP does not check the access rights | write from each manager without the right in the SoC simulation |
| FFI-02 | time | other software or DMA | queues of the IP | a queue is not served in time, so the bus is held | SM-13 ends the transfer after at most 40 ms and raises an alarm | test 26 and FI-07 |
| FFI-03 | information | other devices on the bus | received data | wrong, repeated or foreign data | PEC, or a CRC with a counter by software (AOU-08) | tests 2 and 8; review of the message list |

## 14. Abbreviations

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

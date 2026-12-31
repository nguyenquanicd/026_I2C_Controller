# I2C_ASIL_D Safety Manual

For the integrator of this element. The analysis behind it is in the safety specification and the FMEDA workbook.

| Item | Value |
|---|---|
| Version / date | 0.8 / 2026-12-31 |
| Capability | ASIL D |
| Development | Safety Element out of Context (SEooC) |
| Configuration | CFG-11 ASIL D set |
| Result | PASS (estimate, not for sign-off) |
| PMHF of the weakest goal | 0.0279 FIT |
| Share of the item target used as budget | 1.00 % |
| Operating hours | 10000 |
| Multiple-point fault detection interval | 12 h |

## 1. Safety goals and safe states

| Goal | Text | ASIL | Status | Safe state | FTTI (ms) |
|---|---|---|---|---|---|
| SG-01 | The controller shall not deliver wrong data or status without an indication. | D | assumed | error reported, software discards the data | 10 |
| SG-02 | The controller shall not send a wrong or unintended command without an indication. | D | assumed | error reported, bus released, no new command | 10 |
| SG-03 | The target shall not send or accept wrong data without an indication. | D | assumed | error reported, NACK or bus released | 10 |
| SG-04 | The IP shall not block the bus or stop its service without an indication. | D | assumed | error reported, SCL and SDA released | 50 |

## 2. What the integrator must do

The capability above is valid only when every row is confirmed for the target system.

| ID | Topic | Assumption of Use | How to confirm it | Status |
|---|---|---|---|---|
| AOU-01 | Goals | The integrator confirms SG-01 to SG-04, their ASIL, the FTTI of 10 ms and 50 ms and the IP share of 1 % against the hazard analysis of the item. | Compare goals, ASIL, FTTI and share with the hazard analysis of the item; record it in the integration review. | open |
| AOU-02 | Alarms on | Not needed for the safety alarms any more: they are latched in i2c_sfty_raw without an enable (m_i2c_sfty_mon.sv:240). Software still sets i2c_s_irq_en when it wants o_int_safe as a second report. | Review the driver: it reads i2c_sfty_raw, or both rails are connected. | open |
| AOU-03 | Time-outs on | Software sets the SCL low limit and both extend limits to values above 0 and at most 35 ms. A limit of 0 turns SM-05 off. SM-05 has no alarm bit, so software reads the error in the response and in the STOP entry. | Read the limits back after start-up; hold SCL low in a test and look for the error in the response. | open |
| AOU-04 | SoC MUST BUILD: clock monitor (SM-15) | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. | Stop each clock and move its frequency out of the range in the SoC test; measure the time to the alarm. | open |
| AOU-05 | SoC MUST BUILD: reset monitor (SM-16) | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets at o_rst_n_core_mon and o_rst_n_apb_mon. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. | Pull and hold each reset in the SoC test; measure the time to the alarm. | open |
| AOU-06 | SoC MUST BUILD: start-up test (SM-17) | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. The time between two such tests is at most 12 h (the assumed multiple-point fault detection interval). Software repeats the injection for each selection of the coding tables in HDS 11.2.17, because one injection tests one compare. | Read the LBIST coverage report for the instance of the IP; run the start-up sequence of HDS 11.2.17 and check the longest time between two runs. | open |
| AOU-07 | SoC MUST BUILD: supply and temperature | The SoC monitors the supply and the temperature of the IP. This is not in the score, but the lockstep depends on it (DFI-03). | Read the data of both monitors in the safety manual of the SoC. | open |
| AOU-08 | Bus and devices | Faults of the wires, the pull-ups and the other devices are outside the IP. Safety messages use the PEC, or software adds its own CRC and message counter to the data. | Review the list of safety messages: each one has PEC or a CRC with a counter; disturb SDA in a test. | open |
| AOU-09 | Message length | A safety message with PEC ends within 8 ms, because the PEC is only checked at its end. At 100 kHz this is at most 80 bytes; a longer block is split. | Calculate the time of the longest safety message at the lowest bus clock. | open |
| AOU-10 | Write check | Software reads a safety register of a device back after it wrote it. In Ultra Fast-mode there is no acknowledge, so this mode needs another check. | Review the driver; answer with a wrong value in a test. | open |
| AOU-11 | Command deadline | Software waits for a response with a time limit of 50 ms and treats a missing response as an error. | Hold a response back in a test; the driver reports an error within 50 ms. | open |
| AOU-12 | APB manager | The APB manager makes and checks the parity. It also makes i_apb_pcode for address, write flag, strobes and write data, and checks o_apb_prcode for address and read data (SM-11). It drives i_apb_pprot right, because PPROT is only in the parity and not in the code. | Turn one bit of each check field over in the SoC simulation; both sides report it. | open |
| AOU-13 | Alarm | The SoC connects o_safety_alarm_p and o_safety_alarm_n, treats equal levels as an alarm, and reaches the safe state within the FTTI. After alm_que_crc software discards all received data since the last good check, because a wrong received word is still given to software. After an alarm of the wake detector pair the wake-up still worked, but one detector is broken: software stops the use of the wake-up function until the next start-up test passes. Before software clears an alarm of the safe state it turns the wake detector off (i2c_t_wake.arm = 0); if SCL then stays low it resets the core. | Inject one error by software; check both rails, the reaction of the fault manager and the time to the safe state. | open |
| AOU-14 | Scan | i_dft_scan_mode is tied to 0 in the mission mode by logic that a single fault cannot switch without an alarm. | Review the tie-off and the test controller in the netlist; try to enter scan mode in operation. | open |
| AOU-15 | Lifetime | The lifetime is 10 000 operating hours. | Compare with the mission profile of the item. | open |
| AOU-16 | APB time limit | The APB manager or the interconnect ends an access that gets no PREADY and reports it to the fault manager within 1 ms. The IP does not see this fault. It is not credited in the score. | Hold PREADY low in the SoC simulation; the interconnect ends the access and reports it within 1 ms. | open |
| AOU-17 | Access to the registers | The IP does not check who makes an APB access (ASM-004 of the HDS). The SoC lets only the safety software write the registers and queues, or treats all software that can write them as software of the same ASIL. | Review the address filter of the SoC; try a write from each manager without the right. | open |

These mechanisms are outside the element, but the result counts them. Without them the element has the result PASS.

| ID | Mechanism to provide | Coverage needed | Detection and reaction (ms) | Assumption of Use |
|---|---|---|---|---|
| SM-15 | External clock monitor | 90.00 % | 2 | AOU-04 |
| SM-16 | External reset monitor | 90.00 % | 2 | AOU-05 |
| SM-17 | External start-up LBIST | 0.00 % | 101 | AOU-06 |

## 3. Alarms and reaction

Collector: MON (u_sfty_mon) with i2c_sfty_raw in the register block; SoC fault manager for SM-15 to SM-17. Output: o_safety_alarm_p/n. Reaction: Every alarm is latched and drives both rails. The alarms of SM-09A, SM-09B, SM-10 and SM-13 also set the safe state (m_i2c_sfty_mon.sv:268): the command ends with error 0xC and SCL and SDA are released by u_pad; the hold of the wake detectors is blocked as well. SM-05 and SM-06 only report an error. The alarms of SM-15, SM-16 and SM-17 go straight to the SoC fault manager. A hold of SCL by a broken wake detector cannot be released by the IP.

| ID | Mechanism | Alarm | Detection (ms) | Reaction (ms) | Corrected error visible through |
|---|---|---|---|---|---|
| SM-01 | APB parity | alm_apb_par, PSLVERR | 0.001 | 0.01 | - |
| SM-02 | Queue word parity | alm_que_par, error 0xB for a command or transmit word | 0.001 | 0.01 | - |
| SM-03 | Register parity | alm_reg_par | 0.001 | 0.01 | - |
| SM-04 | Illegal state detection | alm_fsm | 0.001 | 0.01 | - |
| SM-05 | SCL low and extend time-outs | error 0x5 or 0x6, STOP entry of the target | 35 | 1 | - |
| SM-06 | Packet error code (PEC) | error 0x4, NACK, PEC result in the STOP entry | 8 | 1 | - |
| SM-07 | Queue CRC with sequence count | alm_que_crc with que_id; a command or transmit word is refused, a word to software is still given | 0.001 | 0.01 | - |
| SM-08 | Register shadow copy | alm_csr_shadow | 0.001 | 0.01 | - |
| SM-09A | Engine lockstep (DCLS) | alm_dcls_eng with dcls_grp, safe state | 0.001 | 0.01 | - |
| SM-09B | Host and pad lockstep (DCLS) | alm_dcls_host with dcls_grp, safe state | 0.001 | 0.01 | - |
| SM-10 | Pad output monitor | alm_pad, safe state | 0.001 | 0.01 | - |
| SM-11 | APB code behind the crossing | alm_bus_edc, PSLVERR; read errors are seen by the APB manager | 0.001 | 0.01 | - |
| SM-12 | Alarm collector and error injection | o_safety_alarm_p/n, i2c_sfty_raw | 51 | 1 | - |
| SM-13 | Transaction watchdogs | alm_wdt with wdt_src, error 0xC, both lines released | 40 | 1 | - |
| SM-14 | Duplicate wake-up detector | alm_wake | 0.01 | 0.01 | either detector wakes the IP, so one missed address is corrected; the compare after the wake-up then raises the detector alarm in i2c_sfty_raw and on both rails (AOU-13) |
| SM-18 | Queue word check | alm_bus_edc | 0.001 | 0.01 | - |
| SM-19 | Action and interrupt register check | alm_bus_edc | 0.001 | 0.01 | - |
| SM-15 | External clock monitor | SoC clock alarm, not through the IP | 1 | 1 | - |
| SM-16 | External reset monitor | SoC reset alarm, not through the IP | 1 | 1 | - |
| SM-17 | External start-up LBIST | SoC self-test result | 100 | 1 | - |

## 4. Tests that software runs

| ID | Mechanism | Runs | Longest interval (h) | Error injection | Expected reaction | Return to normal | Guard |
|---|---|---|---|---|---|---|---|
| SM-01 | APB parity | continuous | - | i2c_sfty_inj.inj_apb_par with chk_sel | PSLVERR, alm_apb_par and s_apb_par | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-02 | Queue word parity | continuous | - | i2c_inj.inj_que with que_sel | alm_que_par and s_que_par; error 0xB for the command and transmit queue | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-03 | Register parity | continuous | - | i2c_inj.inj_reg with chk_sel | alm_reg_par and s_reg_par | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-04 | Illegal state detection | continuous | - | i2c_sfty_inj.inj_fsm with chk_sel | alm_fsm and s_fsm | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-05 | SCL low and extend time-outs | continuous | - | i2c_inj.inj_scl, i2c_sfty_inj.inj_ext | time-out error and interrupt | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-06 | Packet error code (PEC) | continuous | - | i2c_inj.inj_pec with i2c_config.loop_en | error 0x4 or bad PEC in the STOP entry | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-07 | Queue CRC with sequence count | continuous | - | i2c_sfty_inj.inj_que_crc with que_sel | alm_que_crc and que_id | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-08 | Register shadow copy | continuous | - | i2c_sfty_inj.inj_csr_shadow with chk_sel | alm_csr_shadow | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-09A | Engine lockstep (DCLS) | continuous | - | i2c_sfty_inj.inj_dcls_eng with chk_sel | alm_dcls_eng, dcls_grp = number of the group, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-09B | Host and pad lockstep (DCLS) | continuous | - | i2c_sfty_inj.inj_dcls_host with chk_sel | alm_dcls_host, dcls_grp = 4 or 5, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-10 | Pad output monitor | continuous | - | i2c_sfty_inj.inj_pad with chk_sel | alm_pad, safe state | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-11 | APB code behind the crossing | continuous | - | i2c_sfty_inj.inj_bus_wr and inj_bus_rd | alm_bus_edc and PSLVERR; error seen by the APB manager | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-12 | Alarm collector and error injection | startup | 12 | all bits of i2c_sfty_inj and i2c_inj with each selection, one after the other | o_safety_alarm_p/n, i2c_sfty_raw | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-13 | Transaction watchdogs | continuous | - | i2c_sfty_inj.inj_wdt with wdt_sel | alm_wdt and wdt_src | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-14 | Duplicate wake-up detector | continuous | - | i2c_sfty_inj.inj_wake | alm_wake | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-18 | Queue word check | continuous | - | i2c_sfty_inj.inj_word | alm_bus_edc | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |
| SM-19 | Action and interrupt register check | continuous | - | i2c_sfty_inj.inj_word | alm_bus_edc | hardware clears the bit after one use; software clears the alarm and runs a good transfer | reset value off, one shot; accepted only while the lock is open (key 0x5AFEC0DE) and no frame runs (m_i2c_sfty_mon.sv:300); the armed state and a refused request can be read; an injection without a request changes the check side only and gives a false alarm |

For each row with an error injection: bring the element into the state that the guard requires, clear the status, activate the control, wait for the expected reaction, return to normal and check that no alarm is left. Treat a missing reaction as a failure of the mechanism.

## 5. Configurations

| Config | Mechanisms | Result | Area | PMHF (FIT) | Note |
|---|---|---|---|---|---|
| CFG-0 | none | FAIL | 0.00 % | 1.5292 | reference point |
| CFG-1 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-15, SM-16 | FAIL | 0.00 % | 0.7393 | mechanisms of a build with PARA_ASIL_TARGET = 0; comparison only, the check bits of the queues are still counted |
| CFG-9 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13, SM-15, SM-16, SM-17, SM-18 | FAIL | 90.17 % | 0.1556 | SM-19 not credited; comparison |
| CFG-10 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13, SM-15, SM-16, SM-17, SM-18, SM-19 | FAIL | 90.17 % | 0.1393 | PARA_ASIL_TARGET = 1, with the external monitors and LBIST of the SoC |
| CFG-10N | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-09A, SM-10, SM-11, SM-12, SM-13, SM-18, SM-19 | FAIL | 90.17 % | 0.1412 | when the integrator leaves out SM-15, SM-16 and SM-17 |
| CFG-8 | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-15, SM-16, SM-17, SM-18 | PASS | 106.34 % | 0.0442 | SM-19 not credited; comparison |
| CFG-11 (this manual) | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-15, SM-16, SM-17, SM-18, SM-19 | PASS | 106.34 % | 0.0279 | PARA_ASIL_TARGET = 2, with the external monitors and LBIST of the SoC |
| CFG-11N | SM-01, SM-02, SM-03, SM-04, SM-05, SM-06, SM-07, SM-08, SM-09A, SM-09B, SM-10, SM-11, SM-12, SM-13, SM-14, SM-18, SM-19 | PASS | 106.34 % | 0.0298 | when the integrator leaves out SM-15, SM-16 and SM-17 |

## 6. Failure modes at the boundary

The rate is the total of the goals that the failure can violate. It must not be added over the rows.

| Port | Failure mode | Goals | Residual rate of these goals (FIT, upper bound) | How the integrator sees it |
|---|---|---|---|---|
| o_apb_prdata | wrong data | SG-01, SG-03 | 0.0279 | o_apb_prcode does not fit; the APB manager has to check it (AOU-12) |
| o_apb_pslverr | error answer lost | SG-01, SG-02, SG-03 | 0.0279 | none for this port alone; software reads i2c_sfty_raw |
| o_apb_pready | access never ends | SG-04 | 0.0162 | none from the IP; time limit of the interconnect (AOU-16) |
| o_int_ctrl, o_int_tgt, o_int_safe | interrupt lost or late | SG-01, SG-02, SG-03 | 0.0279 | alarm of SM-09B when u_host is wrong; a lost raw event has no alarm; time limit of software (AOU-11) |
| o_dma_*_req | request lost | SG-04 | 0.0162 | queue wait limit of SM-13 |
| o_pad_scl_oe, o_pad_sda_oe | line released or driven by mistake | SG-02, SG-03 | 0.0279 | alarm of SM-10; PEC at the receiver |
| o_pad_scl_oe, o_pad_sda_oe | line stays low | SG-04 | 0.0162 | alarm of SM-10 or SM-13; the safe state also releases a hold of a broken wake detector, until software clears the alarm |
| o_wake_req | no wake-up after the own address | SG-04 | 0.0162 | the other detector wakes the IP and the compare raises an alarm |
| o_clk_core_idle | 1 while the core clock is needed | SG-04 | 0.0162 | clock monitor of the SoC, when it does not accept the stop (AOU-04) |
| o_safety_alarm_p, o_safety_alarm_n | alarm not raised | SG-01, SG-02, SG-03, SG-04 | 0.0279 | equal levels on both rails; else only the start-up test |
| o_rst_n_core_mon, o_rst_n_apb_mon | wrong level to the reset monitor | SG-01, SG-02, SG-03, SG-04 | 0.0279 | self-test of the reset monitor (AOU-05) |

## 7. Failure rate assumptions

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

The integrator scales the rates when the mission profile, the package or the technology differs.

## 8. Responsibilities

| Activity | Supplier of the element | Integrator |
|---|---|---|
| Safety goals, ASIL, FTTI, share of the IP | assumes them | confirms them for the item (AOU-01) |
| Clock, reset, supply and temperature monitors | states what they must reach | builds and tests them (AOU-04, AOU-05, AOU-07) |
| Start-up test | delivers scan ports, error injections and the sequence of HDS 11.2.17 | builds the LBIST, runs both tests at least every 12 h and reacts (AOU-06) |
| Failure rates | states placeholders and their conditions | gives the data of the foundry, also for transients in combinational logic, and adds the package |
| Fault injection | plans the campaigns; they have not been run | tests the way from the alarm rails to the safe state and runs FI-09 |
| Driver software | describes the registers and the sequences | limits, deadlines, write check, PEC (AOU-03, AOU-08 to AOU-11) |
| Synthesis, scan, layout | says which redundant cells stay (HDS 14.3, field preserved) | keeps them, counts them in the netlist after synthesis and after layout, separates the copies |
| Production test and qualification | none | plans and runs them |
| Change of RTL or parameters | repeats the scan and this analysis | uses only the parameters of section 1 |

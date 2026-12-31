---
document_type: asic_ip_design_specification
document_id: "VLSIT-I2C-CONTROLLER-HDS"
title: "I2C Controller Design Specification"
ip_name: "I2C Controller"
version: "0.1"
status: "Draft"
language: "SystemVerilog IEEE 1800-2017"
rtl_rules: "VLSIT_RTL_Design_Rule.md"
csr_spec: "VLSIT_I2C_CONTROLLER_CSR.xlsx"
---

# I2C Controller Design Specification

> **Purpose:** Normative design contract for architecture, RTL, verification, DFT, and physical integration of this IP.
>
> **Status of this draft (0.1, 2026-12-26):** the RTL in `026_I2C_Controller/rtl/` follows this specification and has replaced the older design. The safety mechanisms of FEAT-013 are in the RTL since 2026-12-26 (`PARA_ASIL_TARGET` = 1 or 2). With 0 the RTL is equivalent to the RTL before them (TEST-037). It was simulated; the results and the gaps are in `verification/docs/dv_spec.md`. The logic depth was measured with generic gates and with the cell models of `000_Common`, which have no delay data. No timing analysis, no CDC tool and no formal proof have been run.
>
> Requirement terms: **shall** = mandatory and testable; **should** = recommended; **may** = optional.

## Document map

1. [Purpose, scope, and product context](#1-purpose-scope-and-product-context)
2. [Normative references and precedence](#2-normative-references-and-precedence)
3. [Requirements and traceability](#3-requirements-and-traceability)
4. [Features and configurations](#4-features-and-configurations)
5. [Architecture](#5-architecture)
6. [External interfaces and ports](#6-external-interfaces-and-ports)
7. [Clock, reset, and power](#7-clock-reset-and-power)
8. [Parameters and elaboration configurations](#8-parameters-and-elaboration-configurations)
9. [Data representation and arithmetic](#9-data-representation-and-arithmetic)
10. [Detailed functional behavior](#10-detailed-functional-behavior)
11. [Register and programming model (CSR from workbook)](#11-register-and-programming-model)
12. [Error handling and recovery](#12-error-handling-and-recovery)
13. [Performance, power, and area](#13-performance-power-and-area)
14. [RTL implementation contract](#14-rtl-implementation-contract)
15. [Verification specification](#15-verification-specification)
16. [DFT and testability](#16-dft-and-testability)
17. [Physical design and timing integration](#17-physical-design-and-timing-integration)
18. [Security, safety, and reliability](#18-security-safety-and-reliability)
19. [Requirement-to-verification traceability](#19-requirement-to-verification-traceability)
20. [Assumptions, dependencies, and decisions](#20-assumptions-dependencies-and-decisions)
21. [Glossary](#21-glossary)
22. [References used to shape this template](#22-references-used-to-shape-this-template)

## 1. Purpose, scope, and product context

### 1.1 Purpose and scope

This IP connects a system-on-chip (SoC) to an I2C bus, an SMBus or a PMBus. It works as controller and as target at the same time on one pair of pads. Software describes each transfer with one command word, so an interrupt is needed only at the end of a transfer and not for each byte.

**Included:** Standard-mode, Fast-mode, Fast-mode Plus and High-speed mode as controller and target; Ultra Fast-mode as write-only controller; 7-bit and 10-bit addresses; several controllers on one bus; clock stretching; command, response and data queues; DMA requests; SMBus packet error checking (PEC), alert, host notify, time-outs and address resolution protocol (ARP); several own addresses with masks; an acknowledge decision for each byte; wake-up without the core clock; bus recovery; loopback, parity and fault injection.

**Excluded:** the pad cells, the analog spike filter, the pull-up resistors and the High-speed current source, which the integrator supplies; the Ultra Fast-mode target; the CBUS and the Device ID answer of a target; the PMBus command set, which is software; I3C, for which the separate I3C IP exists.

### 1.2 Deployment assumptions

| Item | Specification |
|---|---|
| Target SoC / product class | Server or board management controller, mobile or wearable device, automotive or industrial controller, microcontroller (user answer 2026-12-24) |
| Technology / library assumptions | Technology independent. The limit is the logic depth of section 13.1 |
| Operating modes and workload | Controller, target, or both; SCL from 10 kHz to 5 MHz |
| Security / privilege context | APB protection is checked at the register block when enabled |
| External dependencies | Pads that meet section 6.5, an analog spike filter for wake-up, an optional DMA controller |

### 1.3 Feature summary

| Feature ID | Feature | Required / optional | Configuration condition | Requirements |
|---|---|---|---|---|
| FEAT-001 | Controller with command, response and data queues | Optional | `PARA_EN_CTRL` = 1 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003 |
| FEAT-002 | Several controllers on one bus, clock stretching, automatic repeat | Optional | `PARA_EN_CTRL` = 1 | REQ-FUNC-004, REQ-FUNC-005 |
| FEAT-003 | High-speed mode up to 3.4 MHz | Optional | `PARA_EN_HS` = 1 | REQ-FUNC-006 |
| FEAT-004 | Ultra Fast-mode write up to 5 MHz | Optional | `PARA_EN_UFM` = 1 | REQ-FUNC-007 |
| FEAT-005 | Target with several addresses, masks and an acknowledge decision for each byte | Optional | `PARA_EN_TGT` = 1 | REQ-FUNC-008, REQ-FUNC-009 |
| FEAT-006 | Wake-up on an own address without the core clock | Optional | `PARA_EN_WAKE` = 1 | REQ-FUNC-010 |
| FEAT-007 | Packet error checking by hardware | Required | Always present | REQ-FUNC-011 |
| FEAT-008 | SMBus alert and host notify | Required | Always present | REQ-FUNC-012 |
| FEAT-009 | SMBus address resolution, by software or by hardware | Optional | `PARA_ARP_HW` selects who runs it | REQ-FUNC-013, REQ-FUNC-014 |
| FEAT-010 | Time-outs and bus recovery | Required | Always present | REQ-ERR-001, REQ-ERR-002 |
| FEAT-011 | Interrupts and DMA requests | Required | Always present | REQ-IF-003, REQ-IF-004 |
| FEAT-012 | Parity on APB, registers and queues; fault injection; loopback | Optional | `PARA_APB_PAR_EN`, `PARA_DATA_PAR_EN` | REQ-SAFE-001 to REQ-SAFE-004 |
| FEAT-013 | Safety mechanisms for ASIL B or ASIL D: codes behind the parity, lockstep, monitors, watchdogs, alarm outputs | Optional | `PARA_ASIL_TARGET` = 1 (ASIL B) or 2 (ASIL D) | REQ-SAFE-005 to REQ-SAFE-016, REQ-SAFE-018, REQ-SAFE-019 |

### 1.4 Real-world applications of the features

The rows marked ASM-001 were proposed by the author and accepted by the user (section 20).

| Feature ID | Real-world application (named system, example product) | What the application needs from the feature | Typical values | Consequence if missing or wrong | Requirements | Source |
|---|---|---|---|---|---|---|
| FEAT-001 | Board controller that reads the board data from a serial EEPROM such as the Microchip AT24C256 | An offset write and a read with a repeated START, without software in between | 2 commands, 64 data bytes, 1 interrupt at 400 kHz | One interrupt for each byte: 66 instead of 1 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-003 | ASM-001 |
| FEAT-002 | Rack server in which two management controllers share the power supply bus | Arbitration without data loss, and a repeat without software | 2 controllers, 100 kHz, 7 retries | A command for one power supply is damaged by the other controller | REQ-FUNC-004, REQ-FUNC-005 | ASM-001 |
| FEAT-003 | Battery-powered data logger with a 16-bit converter such as the TI ADS1115 | Short bus activity, so that the logger returns to sleep | 3.4 MHz, 3 bytes for each sample | Eight times longer bus activity than at 400 kHz | REQ-FUNC-006 | ASM-001 |
| FEAT-004 | Video wall panel with LED drivers such as the NXP PCU9955 | A steady stream of brightness values in one direction | 5 MHz, 16 bytes for each driver | Visible steps when the picture changes | REQ-FUNC-007 | ASM-001 |
| FEAT-005 | Companion microcontroller that replaces an EEPROM and a temperature sensor on a graphics card | One device answers two addresses and may refuse single bytes | 2 to 4 addresses, 1 mask for a block of 8 addresses | A second microcontroller is needed, or a wrong write is accepted | REQ-FUNC-008, REQ-FUNC-009 | ASM-001 |
| FEAT-006 | Smart watch in which the sensor hub calls the sleeping application processor | The processor sleeps with its clock off and answers the first call | Clock start 10 us to 100 us while SCL is held low | The processor clock must run all day, or the first message is lost | REQ-FUNC-010 | ASM-001 |
| FEAT-007 | Notebook battery pack with a gas gauge such as the TI BQ40Z50 | A damaged charge current value is found before it is used | 1 checksum byte for each message | The charger uses a wrong current | REQ-FUNC-011 | REF-002 section 6.4; ASM-001 |
| FEAT-008 | Notebook touchpad that reports a touch over SMBus | A device can speak first without its own interrupt wire | 3 bytes for each notify message | The host must ask all the time and the pointer moves late | REQ-FUNC-012 | REF-002 section 6.5.9; ASM-001 |
| FEAT-009 | Server backplane with several identical NVMe drives behind one SMBus | Each drive gets its own address although all are built alike | 128-bit identifier, 1 default address 0x61 | Two drives answer the same address and both are unusable | REQ-FUNC-013, REQ-FUNC-014 | REF-002 section 6.6; ASM-001 |
| FEAT-010 | Motor control unit of an electric pump that keeps running after a sensor reset in the middle of a byte | The bus is free again without a power cycle | 9 clock pulses; 25 ms to 35 ms low time-out | SDA stays low and all sensors are lost until power-off | REQ-ERR-001, REQ-ERR-002 | REF-001 section 3.1.16; ASM-001 |
| FEAT-011 | Management controller with Linux that reads 20 fans and sensors in turn | Few interrupts and data moved without the processor | 16-word queues, bursts of 8 words | Processor load rises and the queue runs empty | REQ-IF-003, REQ-IF-004 | ASM-001 |
| FEAT-012 | Brake system power monitor in a car | A flipped bit in a register or a queue is reported and can be tested at start-up | 1 parity bit for each byte, 6 fault types | A wrong value reaches the safety software unseen | REQ-SAFE-001 to REQ-SAFE-004 | ASM-001 |
| FEAT-013 | Battery management unit of an electric car that reads cell monitors and sets a protection chip | A wrong word or a blocked bus gets known in time, and the bus is released | Wrong data within 10 ms, blocked bus within 50 ms | A cell is charged above its limit without an alarm | REQ-SAFE-005 to REQ-SAFE-013 | ASM-007 |

## 2. Normative references and precedence

### 2.1 Normative references

| Ref ID | Document and revision | Applicable clauses | Authority / notes |
|---|---|---|---|
| REF-001 | NXP UM10204 Rev 7.0, I2C-bus specification and user manual | 3, 5, tables 4, 11, 13, 15 | I2C protocol authority |
| REF-002 | System Management Bus (SMBus) Specification 3.3.1, 20-Oct-2024 | 4, 6, table 2, appendix A.2 | SMBus protocol authority |
| REF-003 | Arm AMBA APB, IHI 0024 | APB4; parity check signals of APB5 | Host port |
| REF-004 | VLSIT RTL Design Rules v2, VLSIT_RTL_Design_Rule.md | All applicable rules | Mandatory coding and naming rule (user answer 2026-12-24) |
| REF-005 | IEEE 1800-2017 SystemVerilog | Synthesizable subset | Subject to REF-004 |
| REF-006 | VLSIT_I2C_CONTROLLER_CSR.xlsx | All sheets | Sole authority for registers |
| REF-007 | Safety analysis of this IP: [ASIL B](../../safety/i2c_asil_b_safety_spec.md), [ASIL D](../../safety/i2c_asil_d_safety_spec.md); safety manual for the integrator: [ASIL B](../../safety/i2c_asil_b_safety_manual.md), [ASIL D](../../safety/i2c_asil_d_safety_manual.md) | Mechanisms SM-01 to SM-19, assumptions AOU-01 to AOU-17; version 0.8 from the RTL | Source of FEAT-013; its numbers are estimates |

The NXP and SMBus documents are not delivered with this IP. This specification paraphrases them and names the clause.

### 2.2 Source-of-truth and conflict handling

1. REF-001 defines the I2C behavior. On a bus that is used as SMBus or PMBus, REF-002 adds the time-outs, the checksum and the special addresses, and wins where it is stricter.
2. REF-004 is the coding rule. A requirement that conflicts with it is changed here, not waived in the RTL.
3. REF-006 is the only place that defines registers.
4. Open conflicts are recorded in section 20.

### 2.3 Compliance declaration

| Standard | Revision / profile | Role implemented | Options | Deviations |
|---|---|---|---|---|
| NXP I2C | UM10204 Rev 7.0; Sm, Fm, Fm+, Hs | Controller, target | 10-bit address, stretching, arbitration, START byte, general call | A target does not answer the Device ID read |
| NXP I2C | UM10204 Rev 7.0; UFm | Controller | None | No target in this mode |
| SMBus | 3.3.1, 100 kHz, 400 kHz, 1 MHz classes | Controller, target, host | PEC, alert, host notify, ARP target | The ARP controller is software |
| AMBA APB | APB4 | Completer | PSTRB, PPROT, PSLVERR; optional parity check signals | None |

## 3. Requirements and traceability

Simulation is written as SIM, formal proof as FORMAL, static timing analysis as STA, and inspection as INSP.

| ID | Requirement using shall/should/may | Source | Applies to | Verification method |
|---|---|---|---|---|
| REQ-FUNC-001 | The controller shall run each command of the queue as address, 0 to 65535 data bytes, optional checksum, and STOP or repeated START. | user answer 2026-12-24 | FEAT-001 | SIM |
| REQ-FUNC-002 | The controller shall write one response with the moved byte count and an error code for each command that it has taken. | user answer 2026-12-24 | FEAT-001 | SIM, FORMAL |
| REQ-FUNC-003 | The controller shall support 7-bit and 10-bit addresses and SCL rates up to 100 kHz, 400 kHz and 1 MHz with the times of REF-001 table 11. | REF-001 section 3, table 11 | FEAT-001 | SIM with a timing checker |
| REQ-FUNC-004 | The controller shall release both lines within the bit in which it loses arbitration, also in an acknowledge bit. | REF-001 section 3.1.8 | FEAT-002 | SIM, FORMAL |
| REQ-FUNC-005 | The controller shall repeat a frame up to the programmed number of times when its address is refused, or when it loses arbitration before the first data byte. | user answer 2026-12-24 | FEAT-002 | SIM |
| REQ-FUNC-006 | The IP shall enter High-speed mode with the controller code at Fast-mode timing, use the times of REF-001 table 13 until the STOP, and return to the earlier mode after the STOP. | REF-001 section 5.3.2 | FEAT-003 | SIM |
| REQ-FUNC-007 | In Ultra Fast-mode the controller shall drive both lines push-pull, accept only write commands, and ignore SCL, SDA and the ninth bit. | REF-001 section 5.4, table 15 | FEAT-004 | SIM |
| REQ-FUNC-008 | The target shall answer each enabled own address, compared under its mask, and each enabled special address, and shall store the number of the address that matched. | user answer 2026-12-24 | FEAT-005 | SIM |
| REQ-FUNC-009 | The target shall hold SCL low after an address or a data byte until software has decided about the acknowledge, when that option is on. | user answer 2026-12-24 | FEAT-005 | SIM |
| REQ-FUNC-010 | With the core clock off, the IP shall find an own address, ask for the clock and hold SCL low until the clock runs, without losing the frame. | user answer 2026-12-24 | FEAT-006 | SIM with a stopped clock |
| REQ-FUNC-011 | The IP shall make and check the SMBus checksum with the polynomial $x^8 + x^2 + x + 1$ over all address and data bytes since the first START. | REF-002 section 6.4; REF-007 HSR-04 | FEAT-007 | SIM, FORMAL |
| REQ-FUNC-012 | The IP shall report and drive the alert line, answer the alert response address, and receive host notify messages at the address 0x08. | REF-002 section 6.5.9, appendix A.2 | FEAT-008 | SIM |
| REQ-FUNC-013 | With `PARA_ARP_HW` = 0 the target shall give software the address match, the acknowledge decision, the checksum result and the collision detection that the address resolution needs. | user answer 2026-12-24 | FEAT-009 | SIM with a software model |
| REQ-FUNC-014 | With `PARA_ARP_HW` = 1 the target shall run all commands of the address resolution without software and shall load the assigned address. | user answer 2026-12-24; REF-002 section 6.6 | FEAT-009 | SIM |
| REQ-ERR-001 | The IP shall end a transfer when SCL is low for longer than the low limit, or when the sum of extensions is above its limit. | REF-002 table 2; REF-007 HSR-12 | FEAT-010 | SIM |
| REQ-ERR-002 | The IP shall free a bus with SDA stuck low by up to nine clock pulses and a STOP, or by a long low on SCL, when software asks for it. | REF-001 section 3.1.16; REF-002 section 4.2.5 | FEAT-010 | SIM |
| REQ-IF-001 | Outside Ultra Fast-mode the IP shall hold `o_pad_scl` and `o_pad_sda` at 0 and shall signal with the output enables only. | REF-001 section 3.1.1 | All | FORMAL |
| REQ-IF-002 | Every pad control shall come directly from a flop, or from flops through library cells that cannot make a pulse. | Derived from REQ-IF-001 | All | INSP, FORMAL |
| REQ-IF-003 | Each interrupt cause shall have its own enable, raw state, injection and status bit. | user answer 2026-12-24 | FEAT-011 | SIM |
| REQ-IF-004 | The IP shall raise a DMA request when a data queue passes its threshold and shall hold it until it is acknowledged. | user answer 2026-12-24 | FEAT-011 | SIM |
| REQ-CLK-001 | The APB clock and the core clock shall be asynchronous, each up to 600 MHz. | user answer 2026-12-24 | All | CDC analysis, STA |
| REQ-CLK-002 | No register-to-register path shall contain more than 15 logic gates. | user answer 2026-12-24 | All | STA |
| REQ-CLK-003 | At the lowest core clock of section 7.1, the controller shall reach the full SCL rate and the target shall meet the data valid time of REF-001. | user answer 2026-12-24; REF-001 tables 11 and 13 | FEAT-001 | SIM with a timing checker |
| REQ-RESET-001 | Reset shall release both lines and the alert line without a clock. | Derived from REQ-IF-001 | All | SIM with stopped clocks |
| REQ-PARAM-001 | An illegal parameter combination shall stop elaboration. | REF-004 | All | Elaboration test |
| REQ-RTL-001 | The RTL shall not contain latches. | user rule 2026-12-23 | All | Lint, synthesis log |
| REQ-SAFE-001 | With `PARA_APB_PAR_EN` = 1 the IP shall refuse an APB access with a parity error and shall add parity to its answers. | user answer 2026-12-24; REF-007 HSR-01 | FEAT-012 | SIM, FORMAL |
| REQ-SAFE-002 | With `PARA_DATA_PAR_EN` = 1 the IP shall detect any single changed bit in a stored queue word and in a protected register. | user answer 2026-12-24; REF-007 HSR-02, HSR-06 | FEAT-012 | FORMAL, fault injection |
| REQ-SAFE-003 | The IP shall offer a loopback that keeps the pads released. | user answer 2026-12-24 | FEAT-012 | SIM |
| REQ-SAFE-004 | Software shall be able to inject each fault type of `i2c_inj` once and see its report. | user answer 2026-12-24 | FEAT-012 | SIM |
| REQ-SAFE-005 | With `PARA_ASIL_TARGET` = 1 or 2 each queue word shall carry a CRC-8 with a sequence count from the push to its place of use, and a wrong word shall raise an alarm. | REF-007 HSR-03, SM-07; user decision 2026-12-26 | FEAT-013 | SIM, fault injection |
| REQ-SAFE-006 | With `PARA_ASIL_TARGET` = 1 or 2 the IP shall check a CRC-8 over the address and data of each APB access behind the clock crossing and before the register block, shall refuse a wrong access, and shall return a CRC-8 with each answer. | REF-007 HSR-05, SM-11; user decision 2026-12-26 | FEAT-013 | SIM, FORMAL |
| REQ-SAFE-007 | With `PARA_ASIL_TARGET` = 2 an inverted copy of the protected registers, with its own write decoder, shall be compared in every cycle. | REF-007 HSR-06, SM-08 | FEAT-013 | FORMAL, fault injection |
| REQ-SAFE-008 | With `PARA_ASIL_TARGET` = 1 or 2 a second copy of the command, bit and target engines shall run in lockstep inside CLK-CORE. The lockstep shall contain no synchronizer, no clock cell and no signal of another clock domain. | REF-007 HSR-07, SM-09A; user rule 2026-12-25 | FEAT-013 | SIM, CDC analysis, fault injection |
| REQ-SAFE-009 | With `PARA_ASIL_TARGET` = 2 a second copy of the own logic of the host and of the pad stage shall run in lockstep under the rule of REQ-SAFE-008. | REF-007 HSR-08, SM-09B; user rule 2026-12-25 | FEAT-013 | SIM, CDC analysis, fault injection |
| REQ-SAFE-010 | With `PARA_ASIL_TARGET` = 1 or 2 the IP shall compare both line enables behind their last cell with the request of the engines, and shall check that a line that it pulls low is read low. | REF-007 HSR-09, SM-10 | FEAT-013 | SIM, fault injection |
| REQ-SAFE-011 | With `PARA_ASIL_TARGET` = 2 the wake-up detector shall exist twice, and the two results shall be compared in CLK-CORE. | REF-007 HSR-10, SM-14 | FEAT-013 | SIM with a stopped clock |
| REQ-SAFE-012 | With `PARA_ASIL_TARGET` = 1 or 2 watchdogs that software cannot turn off shall end a command, a hold of SCL and a wait for a queue after at most 40 ms, plus a reaction of a few core cycles. | REF-007 HSR-13, SM-13 | FEAT-013 | SIM |
| REQ-SAFE-013 | With `PARA_ASIL_TARGET` = 1 or 2 each alarm shall be latched without an enable bit and shall drive `o_safety_alarm_p` and `o_safety_alarm_n` to opposite levels. | REF-007 HSR-14, SM-12 | FEAT-013 | SIM, FORMAL |
| REQ-SAFE-014 | With `PARA_ASIL_TARGET` = 1 or 2 software shall be able to inject one error in front of each checker. An injection needs the key and an idle bus, works once, and shows its armed state. | REF-007 HSR-15, SM-12 | FEAT-013 | SIM |
| REQ-SAFE-015 | With `PARA_ASIL_TARGET` = 0 the IP shall behave in every cycle like version 2.0 without FEAT-013. | REF-007, HSR-17 | FEAT-013 | Equivalence check, regression |
| REQ-SAFE-016 | With `PARA_ASIL_TARGET` = 1 or 2 the IP shall bring both synchronized resets out for a monitor of the SoC. | REF-007 HSR-16, AOU-05 | FEAT-013 | SIM |
| REQ-SAFE-017 | A state register with a code that is not listed shall go to its first state and shall report the error. | REF-007 HSR-11, SM-04 | All | SIM, FORMAL |
| REQ-SAFE-018 | With `PARA_ASIL_TARGET` = 1 or 2 the IP shall compare each word that software writes to the command, transmit or target transmit queue with the checked APB access, at the write stage of the queue. It shall raise an alarm for a wrong word, a lost word, an extra word and a word in the wrong queue. A word that is refused by a full or clearing queue is reported with `que_ovf` instead. | REF-007 HSR-18, SM-18; user decision 2026-12-28 | FEAT-013 | SIM, fault injection |
| REQ-SAFE-019 | With `PARA_ASIL_TARGET` = 1 or 2 the IP shall compare the ten bits of `i2c_ctrl_act`, the two bits of `i2c_t_ack`, `i2c_t_wake.arm`, `i2c_t_alert.alert_req` and the 34 bits of `i2c_irq_raw`, `i2c_t_irq_raw` and `i2c_s_irq_raw` in every cycle with the value that follows from the checked APB access and from the sets and clears of hardware. It shall raise an alarm for a bit that is set, lost or kept without a reason. It shall also raise an alarm when a taken write of a register that software can write and read gives no write event of the register block. | REF-007 HSR-19, SM-19 and SM-11; user decisions 2026-12-28 (DEC-034, DEC-036) | FEAT-013 | SIM, fault injection |

## 4. Features and configurations

| Configuration ID | Enabled features | Disabled features | Interfaces / widths | Intended use | Verification target |
|---|---|---|---|---|---|
| CFG-FULL | All; address resolution by software; no APB parity | FEAT-012 on APB only | APB4 32-bit, 1 bus | Default | Full regression |
| CFG-SAFE | All, with APB parity and address resolution by hardware | None | Same ports | Automotive, server drive | Full regression |
| CFG-CTRL | FEAT-001 to FEAT-004, FEAT-007, FEAT-008 as controller, FEAT-010, FEAT-011 | Target, wake-up, address resolution, parity | Same ports | Sensor hub | Controller regression |
| CFG-TGT | FEAT-003, FEAT-005 to FEAT-011 as target | Controller, Ultra Fast-mode, parity | Same ports | Companion chip | Target regression |
| CFG-MIN | FEAT-001, FEAT-002, FEAT-007, FEAT-010, FEAT-011 | High-speed, Ultra Fast-mode, target, wake-up, parity | Same ports, queues of 4 | Smallest microcontroller | Controller regression |
| CFG-ASILB | All, with APB parity and the ASIL B set of FEAT-013; address resolution by software | SM-08, SM-09B, SM-14 | Same ports | Safety function up to ASIL B | Full regression, fault injection |
| CFG-ASILD | All, with APB parity and the ASIL D set of FEAT-013; address resolution by software | None | Same ports | Safety function up to ASIL D | Full regression, fault injection |

A feature disabled by a parameter is absent from the netlist. Its ports remain, its outputs keep the idle value of section 6.2, its control bits have no effect, and its capability bits read as 0. A feature that is present can also be turned off by software.

| Illegal combination | Reason | Response |
|---|---|---|
| `PARA_EN_CTRL` = 0 and `PARA_EN_TGT` = 0 | No role is left | Elaboration error |
| `PARA_EN_WAKE` = 1 or `PARA_ARP_HW` = 1 with `PARA_EN_TGT` = 0 | Both belong to the target | Elaboration error |
| `PARA_EN_UFM` = 1 with `PARA_EN_CTRL` = 0 | Only a controller exists in this mode | Elaboration error |
| A queue depth that is not a power of two or is out of range | Pointers return to 0 by their width | Elaboration error |
| `PARA_ASIL_TARGET` above 2 | No such level | Elaboration error |
| `PARA_ASIL_TARGET` = 1 or 2 with `PARA_APB_PAR_EN` = 0 or `PARA_DATA_PAR_EN` = 0 | The analysis of REF-007 counts both parities | Elaboration error |

## 5. Architecture

### 5.1 Overview and block responsibilities

Software reaches the IP through APB4. The generated register block moves each access into the core clock domain, so all queues and engines use one clock. The controller and the target are separate engines and may both be active. Both engines sample the bus with the core clock behind a spike filter. A small detector that uses SCL as its clock replaces the target while the core clock is off.

| Block | Responsibility | Inputs / outputs | Clock/reset domain | State or storage |
|---|---|---|---|---|
| Glue logic (m_i2c_glue) | Checks and makes the parity of the APB signals, blocks an access with an error; makes the controller status and joins events of the engines | APB4; checked APB; status and events | CLK-APB, CLK-CORE | Two error flops |
| Register block | APB4 access, settings, crossing to the core clock | Checked APB; register fields | CLK-APB, CLK-CORE; only CLK-CORE with `PARA_ASIL_TARGET` above 0 | Registers |
| Host logic | Queue ports, thresholds, interrupts, DMA, parity of registers and queues | Register events; queues | CLK-CORE | Six queues |
| Command engine | Commands, responses, checksum, repeat, recovery | Queues; bit requests | CLK-CORE | State machine, byte counter |
| Bit engine | SCL, START, STOP, one bit at a time, arbitration, extend time-out | Bit requests; line requests | CLK-CORE | State machine, timer |
| Target engine | Address match, bytes, acknowledge, stretching, checksum, alert answer, hardware address resolution | Filtered lines; target queues | CLK-CORE | State machines, shift register |
| Wake-up detector | Address search without the core clock | Pin clocks; hold | CLK-SCL, CLK-SDA | State machine, shift register |
| Pad stage | Output merge, spike filter, START and STOP detection, low time-out, loopback, alert | Line requests; pads | CLK-CORE | Filter counters, output flops |
| Pin cells | Pin synchronizers, output cells, scan clock cells of the detector; instances in the top | Pads; pad stage; detector | CLK-CORE, CLK-SCL, CLK-SDA | Synchronizer flops |
| Safety bus logic (m_i2c_sfty_bus) | Own crossing of the APB access, check of its code, second read path, register copy | Checked APB; register block | CLK-APB, CLK-CORE | State machine, access flops, copy |
| Lockstep (m_i2c_sfty_dcls) | Second copies of the engines, and for ASIL D of the host and pad logic, with their compare | All inputs and outputs of the main copies | CLK-CORE | Copies, delay flops |
| Safety monitor (m_i2c_sfty_mon) | Alarms, alarm outputs, injection, watchdogs, pad monitor, compare of the detectors | Events; register fields; lines | CLK-CORE | Limits, cause, output flops |

Main decisions and their cost:

- **Target sampled with the core clock.** The logic is one clock domain and easy to constrain. The cost is a lowest core clock for each bus mode (section 7.1) and that a sleeping SoC needs the wake-up detector.
- **One command word for each transfer.** The address, length and ending are known in advance, so the IP needs no software during a transfer. The cost is a 32-bit queue.
- **Bus events in the pad stage.** START, STOP, bus busy and the low timer are needed by both roles. They exist once, also when one role is removed.
- **Separate queues for the two roles.** A transfer of one role never blocks the other one.
- **Safety logic beside the function.** The last three blocks of the table exist only with `PARA_ASIL_TARGET` above 0. The main copy of each block drives the function without an added delay; only the APB access and the check of a command word take more cycles. The cost is about 36 percent more area for ASIL B and 105 percent for ASIL D (estimate of REF-007 from the RTL).
- **Own APB crossing in a safety build.** The generated register block does not show the write data behind its crossing and cannot delay an access. So m_i2c_sfty_bus makes the crossing and checks the code first, and the register block then works with CLK-CORE on both of its clocks (DEC-027).

#### Safety mechanisms and their place

SM numbers are those of REF-007. SM-01 to SM-06 are the parity, state, time-out and checksum functions of version 2.0 and are present in both levels. SM-15 to SM-17 are the duty of the SoC (section 18).

| Mechanism | ASIL B | ASIL D | Place | Alarm bit in `i2c_sfty_raw` | Reaction |
|---|---|---|---|---|---|
| SM-07 queue CRC with sequence count | Yes | Yes | Function blocks of m_i2c_host, m_i2c_ctrl_cmd and m_i2c_tgt | `alm_que_crc` | A command or transmit word is not sent, error 0xB; a response, received word or target word is delivered (ERR-012) |
| SM-08 register copy | No | Yes | m_i2c_sfty_bus | `alm_csr_shadow` | Alarm only |
| SM-09A lockstep of the engines | Yes | Yes | m_i2c_sfty_dcls | `alm_dcls_eng` | Safe state |
| SM-09B lockstep of host and pad logic | No | Yes | m_i2c_sfty_dcls | `alm_dcls_host` | Safe state |
| SM-10 pad monitor | Yes | Yes | m_i2c_sfty_mon | `alm_pad` | Safe state |
| SM-11 APB code | Yes | Yes | m_i2c_sfty_bus | `alm_bus_edc` | Access refused with PSLVERR |
| SM-12 alarm collector and injection | Yes | Yes | m_i2c_sfty_mon | All | Alarm outputs |
| SM-13 watchdogs | Yes | Yes | m_i2c_sfty_mon | `alm_wdt` | Error 0xC, safe state |
| SM-14 second wake-up detector | No | Yes | Second instance of m_i2c_tgt_wake; compare in m_i2c_sfty_mon | `alm_wake` | Alarm only |
| SM-18 queue word check | Yes | Yes | m_i2c_sfty_bus | `alm_bus_edc` | Alarm only; the word stays in the queue |
| SM-19 action and interrupt register check | Yes | Yes | m_i2c_sfty_bus | `alm_bus_edc` | Alarm only; the action or the interrupt is not changed |

**Safe state:** all pad output enables are 0. It starts 2 core cycles after the alarm bit and lasts while one of `alm_dcls_eng`, `alm_dcls_host`, `alm_pad` and `alm_wdt` is set. Another device may still hold the bus low.

**Lockstep.** The second copy of a block gets every input of the main copy 2 cycles later, and its reset is released 2 cycles later. The outputs of the main copy are delayed by 2 cycles only for the compare. The compare takes two steps: one flop holds the result of four compared bits, and one flop holds the result of the block. Each copy gets the inputs of its own main block, so `dcls_grp` names the block that failed first. Registers, queues, synchronizers, library cells and the detector stay outside; SM-07, SM-08, SM-10, SM-11, SM-14, SM-18 and SM-19 cover them.

**Way of a written queue word.** The APB code (SM-11) ends in m_i2c_sfty_bus, and the queue CRC (SM-07) starts at the push. Between them are the write data capture and the write decode of u_csr, the registers `i2c_cmd`, `i2c_tx` and `i2c_t_tx`, and the port decode of the host. SM-18 covers this gap: it takes the word and its strobe from the write stage of the queue, behind the place where the CRC is made, and compares them with the held access, which is still stable then. The two checks overlap, so no part of the way is without a check.

**Action and interrupt registers.** A write of `i2c_ctrl_act`, `i2c_t_ack`, `i2c_t_wake` or `i2c_t_alert` starts an action and not a transfer of a word, so neither the queue CRC nor SM-18 sees it. SM-19 makes the next value of the 14 action bits a second time: a clear of hardware gives 0, a taken write gives the held data, and else the bit keeps its value. It does the same for the 34 raw interrupt bits: a set of hardware gives 1, a taken write of 1 gives 0, and else the bit keeps its value. One cycle later it compares these values with the registers. So it finds a wrong or lost write, a bit that changes on its own, a bit that cannot be set or cleared, and an interrupt event that the register does not store. It does not see an event that is lost before the set input of the register; the lockstep (SM-09) covers that part in the ASIL D set.

### 5.2 Block diagram

![Block diagram of m_i2c_top](figures/i2c_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "i2c_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 170,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "I2C controller and target",
      "(m_i2c_top)"
    ],
    "block_label": [
      "I2C controller and target",
      "(m_i2c_top)"
    ],
    "block_row": [
      "m_i2c_top",
      "I2C, SMBus and PMBus controller and target with APB4 port",
      "Section 5"
    ]
  },
  "frame_row": [
    "m_i2c_top frame",
    "I2C, SMBus and PMBus controller and target with APB4 port",
    "Section 5"
  ],
  "frame_interfaces": [
    "CRST",
    "APB",
    "APBP",
    "INT",
    "DMA",
    "WKUP",
    "DFT",
    "BUS",
    "ALERT",
    "APBC",
    "ALARM",
    "RMON"
  ],
  "blocks": [
    {
      "key": "tie",
      "label": [
        "u_tie",
        "(m_vlsit_tie)"
      ],
      "width": 180,
      "row": 1,
      "col": 2,
      "row_name": "u_tie (m_vlsit_tie)",
      "function": "Tie cells that give the constant version number to the register block.",
      "source": "Section 14.2"
    },
    {
      "key": "par",
      "label": [
        "u_glue",
        "(m_i2c_glue)"
      ],
      "width": 160,
      "row": 2,
      "col": 0,
      "row_name": "u_glue (m_i2c_glue)",
      "function": "Glue logic. It checks the parity of the APB inputs, blocks an access with an error and makes the parity of the APB outputs; without `PARA_APB_PAR_EN` it passes the bus through. It also makes the controller status and joins the state errors and done pulses of the engines.",
      "source": "Section 14.2"
    },
    {
      "key": "rst_core",
      "label": [
        "u_rst_core",
        "(m_vlsit_rst_sync_scan)"
      ],
      "width": 300,
      "row": 1,
      "col": 0,
      "row_name": "u_rst_core (m_vlsit_rst_sync_scan)",
      "function": "Reset synchronizers, one for each clock domain. They assert at once and release with the clock.",
      "source": "Section 14.2"
    },
    {
      "key": "csr",
      "label": [
        "u_csr",
        "(m_vlsit_csr_i2c)"
      ],
      "width": 220,
      "row": 2,
      "col": 2,
      "row_name": "u_csr (m_vlsit_csr_i2c)",
      "function": "Generated register block. It accepts APB accesses, moves them from the bus clock to the core clock and holds the software settings.",
      "source": "Section 14.2"
    },
    {
      "key": "host",
      "label": [
        "u_host",
        "(m_i2c_host)"
      ],
      "width": 160,
      "row": 2,
      "col": 3,
      "row_name": "u_host (m_i2c_host)",
      "function": "Host logic. It turns register accesses into queue operations, holds the six queues, compares fill levels with thresholds, checks the parity of queues and registers, and creates interrupts and DMA requests.",
      "source": "Section 14.2"
    },
    {
      "key": "ctrl_cmd",
      "label": [
        "u_ctrl_cmd",
        "(m_i2c_ctrl_cmd)"
      ],
      "width": 220,
      "row": 1,
      "col": 4,
      "row_name": "u_ctrl_cmd (m_i2c_ctrl_cmd)",
      "function": "Command engine. It turns one command into START, address, data, checksum and STOP, repeats refused or lost frames, runs the bus recovery and writes responses.",
      "source": "Section 14.2"
    },
    {
      "key": "ctrl_bit",
      "label": [
        "u_ctrl_bit",
        "(m_i2c_ctrl_bit)"
      ],
      "width": 220,
      "row": 1,
      "col": 5,
      "row_name": "u_ctrl_bit (m_i2c_ctrl_bit)",
      "function": "Bit engine. It makes SCL from the core clock, forms START, STOP and data bits with the programmed times, follows clock stretching and detects lost arbitration.",
      "source": "Section 14.2"
    },
    {
      "key": "tgt",
      "label": [
        "u_tgt",
        "(m_i2c_tgt)"
      ],
      "width": 140,
      "row": 2,
      "col": 4,
      "row_name": "u_tgt (m_i2c_tgt)",
      "function": "Target engine. It compares addresses, receives and sends bytes, holds SCL low when software or a queue is not ready, checks the checksum and can answer the SMBus address resolution.",
      "source": "Section 14.2"
    },
    {
      "key": "tgt_wake",
      "label": [
        "u_tgt_wake, u_tgt_wake_c",
        "(m_i2c_tgt_wake)"
      ],
      "width": 260,
      "row": 3,
      "col": 4,
      "row_name": "u_tgt_wake, u_tgt_wake_c (m_i2c_tgt_wake)",
      "function": "Wake-up detector. It uses SCL as clock, finds an own address while the core clock is off, holds SCL low and asks for the clock. The second instance u_tgt_wake_c exists only with `PARA_ASIL_TARGET` = 2.",
      "source": "Section 14.2"
    },
    {
      "key": "pad",
      "label": [
        "u_pad",
        "(m_i2c_pad)"
      ],
      "width": 140,
      "row": 2,
      "col": 5,
      "row_name": "u_pad (m_i2c_pad)",
      "function": "Pad stage. It joins the requests of all engines, filters the synchronized pins, finds START, STOP, bus busy and time-outs, and releases the lines in loopback and in the safe state.",
      "source": "Section 14.2"
    },
    {
      "key": "sbus",
      "label": [
        "u_sfty_bus",
        "(m_i2c_sfty_bus)"
      ],
      "width": 200,
      "row": 2,
      "col": 1,
      "row_name": "u_sfty_bus (m_i2c_sfty_bus)",
      "function": "Safety bus logic, built with `PARA_ASIL_TARGET` above 0. It moves the APB access to the core clock, checks its code before the register block, makes the code of the answer, and for ASIL D keeps an inverted copy of the registers. Without a safety build u_glue is connected to u_csr directly.",
      "source": "Section 14.2"
    },
    {
      "key": "smon",
      "label": [
        "u_sfty_mon",
        "(m_i2c_sfty_mon)"
      ],
      "width": 200,
      "row": 3,
      "col": 2,
      "row_name": "u_sfty_mon (m_i2c_sfty_mon)",
      "function": "Safety monitor, built with `PARA_ASIL_TARGET` above 0. It collects the alarms, drives both alarm outputs and the safe state, guards the injections, and holds the watchdogs, the pad monitor and the compare of the detectors.",
      "source": "Section 14.2"
    },
    {
      "key": "dcls",
      "label": [
        "u_sfty_dcls",
        "(m_i2c_sfty_dcls)"
      ],
      "width": 200,
      "row": 0,
      "col": 5,
      "row_name": "u_sfty_dcls (m_i2c_sfty_dcls)",
      "function": "Lockstep, built with `PARA_ASIL_TARGET` above 0. It holds the second copies of u_ctrl_cmd, u_ctrl_bit and u_tgt, and for ASIL D of u_host and u_pad, and compares them with the main copies.",
      "source": "Section 14.2"
    },
    {
      "key": "pins",
      "label": [
        "Pin cells",
        "(000_Common)"
      ],
      "width": 160,
      "row": 3,
      "col": 5,
      "row_name": "Pin cells (000_Common)",
      "function": "Library instances of the top: synchronizers u_sync_scl, u_sync_sda, u_sync_alert, u_sync_hold and u_sync_hold_c, the OR and AND cells of the line enables, and the inverters and scan clock multiplexers of the detector clocks.",
      "source": "Section 14.2"
    }
  ],
  "connectors": [
    {
      "id": "RST",
      "src": "rst_core",
      "src_side": "B",
      "dst": "par",
      "dst_side": "T"
    },
    {
      "id": "PAPB",
      "src": "par",
      "src_side": "R",
      "dst": "sbus",
      "dst_side": "L"
    },
    {
      "id": "VER",
      "src": "tie",
      "src_side": "B",
      "dst": "csr",
      "dst_side": "T"
    },
    {
      "id": "REG",
      "src": "csr",
      "src_side": "R",
      "dst": "host",
      "dst_side": "L"
    },
    {
      "id": "CQ",
      "src": "host",
      "src_side": "T",
      "dst": "ctrl_cmd",
      "dst_side": "L"
    },
    {
      "id": "TQ",
      "src": "host",
      "src_side": "R",
      "dst": "tgt",
      "dst_side": "L"
    },
    {
      "id": "BITRQ",
      "src": "ctrl_cmd",
      "src_side": "R",
      "dst": "ctrl_bit",
      "dst_side": "L"
    },
    {
      "id": "CPAD",
      "src": "ctrl_bit",
      "src_side": "B",
      "dst": "pad",
      "dst_side": "T"
    },
    {
      "id": "TPAD",
      "src": "tgt",
      "src_side": "R",
      "dst": "pad",
      "dst_side": "L"
    },
    {
      "id": "WAKE",
      "src": "tgt",
      "src_side": "B",
      "dst": "tgt_wake",
      "dst_side": "T"
    },
    {
      "id": "WPAD",
      "src": "tgt_wake",
      "src_side": "R",
      "dst": "pins",
      "dst_side": "L"
    },
    {
      "id": "SAPB",
      "src": "sbus",
      "src_side": "R",
      "dst": "csr",
      "dst_side": "L"
    },
    {
      "id": "SREG",
      "src": "csr",
      "src_side": "B",
      "dst": "smon",
      "dst_side": "T"
    },
    {
      "id": "LS",
      "src": "ctrl_bit",
      "src_side": "T",
      "dst": "dcls",
      "dst_side": "B"
    },
    {
      "id": "PCEL",
      "src": "pad",
      "src_side": "B",
      "dst": "pins",
      "dst_side": "T"
    }
  ],
  "externals": [
    {
      "id": "CRST",
      "block": "rst_core",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRST",
        "clocks, resets"
      ]
    },
    {
      "id": "APB",
      "block": "par",
      "side": "L",
      "dir": "in",
      "pos": -8,
      "text": [
        "APB",
        "APB4"
      ]
    },
    {
      "id": "APBP",
      "block": "par",
      "side": "L",
      "dir": "in",
      "pos": 12,
      "text": [
        "APBP",
        "APB parity"
      ]
    },
    {
      "id": "INT",
      "block": "host",
      "side": "B",
      "dir": "out",
      "pos": -40,
      "text": [
        "INT",
        "interrupts"
      ]
    },
    {
      "id": "DMA",
      "block": "host",
      "side": "B",
      "dir": "out",
      "pos": 40,
      "text": [
        "DMA",
        "DMA requests"
      ]
    },
    {
      "id": "WKUP",
      "block": "tgt_wake",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "WKUP",
        "wake-up, clock idle"
      ]
    },
    {
      "id": "DFT",
      "block": "pins",
      "side": "B",
      "dir": "in",
      "pos": 0,
      "text": [
        "DFT",
        "scan"
      ]
    },
    {
      "id": "BUS",
      "block": "pins",
      "side": "R",
      "dir": "out",
      "pos": -8,
      "text": [
        "BUS",
        "SCL, SDA pads"
      ]
    },
    {
      "id": "ALERT",
      "block": "pins",
      "side": "R",
      "dir": "out",
      "pos": 12,
      "text": [
        "ALERT",
        "alert pad"
      ]
    },
    {
      "id": "APBC",
      "block": "sbus",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "APBC",
        "APB codes"
      ]
    },
    {
      "id": "ALARM",
      "block": "smon",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "ALARM",
        "safety alarm"
      ]
    },
    {
      "id": "RMON",
      "block": "rst_core",
      "side": "T",
      "dir": "out",
      "pos": 0,
      "text": [
        "RMON",
        "reset monitor"
      ]
    }
  ],
  "nets": [],
  "interfaces": [
    {
      "id": "RST",
      "name": "Synchronized resets",
      "category": "custom",
      "active": "u_rst_core -> u_glue",
      "signals": "u_rst_core -> u_glue: w_rst_n_apb"
    },
    {
      "id": "PAPB",
      "name": "Checked APB access",
      "category": "APB4",
      "active": "u_glue -> u_sfty_bus",
      "signals": "u_glue -> u_sfty_bus: w_apb_psel; u_sfty_bus -> u_glue: w_apb_pready, w_apb_prdata, w_apb_pslverr"
    },
    {
      "id": "VER",
      "name": "Version number",
      "category": "custom",
      "active": "u_tie -> u_csr",
      "signals": "u_tie -> u_csr: w_ver_major, w_ver_minor"
    },
    {
      "id": "REG",
      "name": "Register fields and queue port events",
      "category": "custom",
      "active": "u_csr -> u_host",
      "signals": "u_csr -> u_host: w_reg_wr_en, w_reg_wr_addr, w_reg_rd_en, w_reg_rd_addr, w_cfg_host, w_queue_wdata; u_host -> u_csr: w_sts_host, w_queue_rdata"
    },
    {
      "id": "CQ",
      "name": "Controller queues and actions",
      "category": "custom",
      "active": "u_host -> u_ctrl_cmd",
      "signals": "u_host -> u_ctrl_cmd: w_cmd_valid, w_cmd_data, w_tx_valid, w_tx_data, w_rx_ready, w_resp_ready, w_ctrl_act; u_ctrl_cmd -> u_host: w_cmd_ready, w_tx_ready, w_rx_valid, w_rx_data, w_resp_valid, w_resp_data, w_ctrl_event"
    },
    {
      "id": "TQ",
      "name": "Target queues and events",
      "category": "custom",
      "active": "u_host -> u_tgt",
      "signals": "u_host -> u_tgt: w_t_tx_valid, w_t_tx_data, w_t_rx_ready, w_tgt_act; u_tgt -> u_host: w_t_tx_ready, w_t_rx_valid, w_t_rx_data, w_tgt_event, w_arp_load"
    },
    {
      "id": "BITRQ",
      "name": "Bit and bus condition requests",
      "category": "custom",
      "active": "u_ctrl_cmd -> u_ctrl_bit",
      "signals": "u_ctrl_cmd -> u_ctrl_bit: w_bit_valid, w_bit_op, w_bit_data, w_bit_hs; u_ctrl_bit -> u_ctrl_cmd: w_bit_ready, w_bit_done, w_bit_rdata, w_bit_err"
    },
    {
      "id": "CPAD",
      "name": "Controller line requests and bus state",
      "category": "custom",
      "active": "u_ctrl_bit -> u_pad",
      "signals": "u_ctrl_bit -> u_pad: w_ctrl_scl, w_ctrl_sda, w_ctrl_cs_en, w_ctrl_hs; u_pad -> u_ctrl_bit: w_scl_flt, w_sda_flt, w_bus_busy, w_low_to, w_tick"
    },
    {
      "id": "TPAD",
      "name": "Target line requests and bus events",
      "category": "custom",
      "active": "u_tgt -> u_pad",
      "signals": "u_tgt -> u_pad: w_tgt_scl, w_tgt_sda, w_tgt_hs, w_alert_req; u_pad -> u_tgt: w_scl_flt, w_sda_flt, w_ev_start, w_ev_stop, w_ev_rise, w_ev_fall, w_bus_busy, w_low_to, w_tick"
    },
    {
      "id": "WAKE",
      "name": "Wake-up handover",
      "category": "custom",
      "active": "u_tgt -> u_tgt_wake",
      "signals": "u_tgt -> u_tgt_wake: w_wake_arm; u_tgt_wake -> u_tgt: w_wake_hold through u_sync_hold, w_wake_byte; in a safety build both go through u_sfty_mon"
    },
    {
      "id": "WPAD",
      "name": "Pin clocks and low hold",
      "category": "custom",
      "active": "u_tgt_wake -> Pin cells",
      "signals": "Pin cells -> u_tgt_wake: w_clk_scl, w_clk_sda_n; u_tgt_wake -> Pin cells: w_wake_scl_low"
    },
    {
      "id": "CRST",
      "name": "clocks, resets",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_clk_core, i_rst_n_core, i_clk_apb, i_rst_n_apb, i_dft_scan_mode"
    },
    {
      "id": "APB",
      "name": "APB4",
      "category": "APB4",
      "active": "Peer",
      "signals": "in: i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot; out: o_apb_pready, o_apb_prdata, o_apb_pslverr"
    },
    {
      "id": "APBP",
      "name": "APB parity",
      "category": "APB5 parity",
      "active": "Peer",
      "signals": "in: i_apb_paddrchk, i_apb_pctrlchk, i_apb_pselchk, i_apb_penablechk, i_apb_pwdatachk, i_apb_pstrbchk; out: o_apb_preadychk, o_apb_prdatachk, o_apb_pslverrchk"
    },
    {
      "id": "INT",
      "name": "interrupts",
      "category": "Port",
      "active": "u_host",
      "signals": "out: o_int_ctrl, o_int_tgt, o_int_safe"
    },
    {
      "id": "DMA",
      "name": "DMA requests",
      "category": "Port",
      "active": "u_host",
      "signals": "out: o_dma_tx_req, o_dma_rx_req, o_dma_tgt_tx_req, o_dma_tgt_rx_req; in: i_dma_tx_ack, i_dma_rx_ack, i_dma_tgt_tx_ack, i_dma_tgt_rx_ack"
    },
    {
      "id": "WKUP",
      "name": "wake-up, clock idle",
      "category": "Port",
      "active": "u_tgt_wake",
      "signals": "out: o_wake_req, o_clk_core_idle"
    },
    {
      "id": "DFT",
      "name": "scan",
      "category": "Port",
      "active": "Peer",
      "signals": "in: i_dft_scan_mode, i_dft_scan_en, i_clk_dft_scan, i_rst_n_dft_scan"
    },
    {
      "id": "BUS",
      "name": "SCL, SDA pads",
      "category": "I2C",
      "active": "Pin cells, u_pad",
      "signals": "in: i_pad_scl, i_pad_sda; out: o_pad_scl, o_pad_scl_oe, o_pad_scl_cs_en, o_pad_sda, o_pad_sda_oe, o_pad_drv_sel, o_pad_flt_sel"
    },
    {
      "id": "ALERT",
      "name": "alert pad",
      "category": "SMBus",
      "active": "Pin cells, u_pad",
      "signals": "in: i_pad_alert_n; out: o_pad_alert_oe"
    },
    {
      "id": "SAPB",
      "name": "APB access in the core clock",
      "category": "custom",
      "active": "u_sfty_bus -> u_csr",
      "signals": "u_sfty_bus -> u_csr: w_csr_psel, w_csr_penable, w_csr_pwrite, w_csr_paddr, w_csr_pwdata, w_csr_pstrb; u_csr -> u_sfty_bus: w_csr_pready, w_csr_prdata, w_csr_pslverr, w_reg_wr_en, w_reg_wr_addr, w_rd2_data"
    },
    {
      "id": "SREG",
      "name": "Safety registers",
      "category": "custom",
      "active": "u_csr -> u_sfty_mon",
      "signals": "u_csr -> u_sfty_mon: w_sfty_raw, w_sfty_key, w_sfty_inj, w_sfty_wdt; u_sfty_mon -> u_csr: w_sfty_raw_set, w_sfty_sts, w_sfty_inj_clr"
    },
    {
      "id": "LS",
      "name": "Inputs and outputs of the main copies",
      "category": "custom",
      "active": "Main copies -> u_sfty_dcls",
      "signals": "u_ctrl_bit, u_ctrl_cmd, u_tgt, u_host, u_pad -> u_sfty_dcls: all ports except clock and reset"
    },
    {
      "id": "PCEL",
      "name": "Line enables and synchronized pins",
      "category": "custom",
      "active": "u_pad -> Pin cells",
      "signals": "u_pad -> Pin cells: w_scl_oe, w_sda_oe, w_scan_off; Pin cells -> u_pad: w_scl_sync, w_sda_sync, w_alert_n_sync"
    },
    {
      "id": "APBC",
      "name": "APB codes",
      "category": "APB4",
      "active": "Peer",
      "signals": "in: i_apb_pcode; out: o_apb_prcode"
    },
    {
      "id": "ALARM",
      "name": "safety alarm",
      "category": "APB4",
      "active": "u_sfty_mon",
      "signals": "out: o_safety_alarm_p, o_safety_alarm_n"
    },
    {
      "id": "RMON",
      "name": "reset monitor",
      "category": "APB4",
      "active": "u_rst_core, u_rst_apb",
      "signals": "out: o_rst_n_core_mon, o_rst_n_apb_mon"
    }
  ],
  "legend_note": "Clocks and resets reach every block and are not drawn after the reset synchronizers. These wires are also not drawn: the state errors and status through u_glue, and between u_sfty_mon and the checkers the alarm events, injections, stop and safe state, and the queue words from u_host to u_sfty_bus. u_sfty_bus, u_sfty_mon and u_sfty_dcls exist only with PARA_ASIL_TARGET above 0. Every box is an instance or a group of library instances; the top holds connections only.",
  "library_sha256": "15DFB183E267D2A94F8CAB316E01EB3D2E9D2F9C006DC816790A394F4123506C"
}
```

*Figure 5-1. Block diagram of m_i2c_top. Source: `figures/i2c_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

### 5.3 Transaction and dataflow

**Controller write:** software writes the data words and one command word, in any order. The command engine takes the command, asks the bit engine for a START, sends the address and then the data bytes. When the transmit queue is empty it holds SCL low and waits. At the end it sends the checksum if asked, then a STOP, and writes one response.

**Register read of a sensor:** software writes two commands. The first one writes the register number and has no STOP. The second one reads and has the STOP. The hardware puts a repeated START between them. Only the last response needs an interrupt.

**Target write:** the target engine compares the address, answers it and puts one entry for the START into its receive queue. Each data byte makes one entry, and the STOP makes the last one. Software can therefore find the borders of all messages without other registers.

**Target read:** after the address the target engine takes bytes from its transmit queue. If the queue is empty it holds SCL low and raises an event.

**Wake-up:** software arms the detector and stops the core clock. When the detector finds an own address it holds SCL low and raises `o_wake_req`. After the clock has returned, the target engine takes over the address byte and goes on as with any other frame.

**Codes on the way of a word (safety build):** the APB manager sends a CRC-8 with each write. m_i2c_sfty_bus checks it in the core clock and only then writes the register block. m_i2c_host adds the queue CRC and the sequence count, and the engine checks both before it uses the word. A received word takes the same way back, and m_i2c_sfty_bus returns it with a CRC-8 that the APB manager checks. Between the register block and the queue CRC a word has no code for ASIL B; for ASIL D the register copy covers this part.

### 5.4 Invariants

| ID | Invariant |
|---|---|
| INV-001 | Outside Ultra Fast-mode `o_pad_scl` and `o_pad_sda` are 0. |
| INV-002 | This IP never releases SCL in the middle of a low period that one of its engines still holds. |
| INV-003 | A command that was taken gives exactly one response, unless the controller queues are cleared. |
| INV-004 | SDA is changed by this IP only while SCL is low, except to form START, repeated START and STOP. |
| INV-005 | In loopback, all pad output enables are 0. |
| INV-006 | A queue is never written when full and never read when empty. |
| INV-007 | The wake-up detector and the target engine never search for an address at the same time. |
| INV-008 | A target whose address was not matched does not drive any line. |
| INV-009 | In the safe state all pad output enables are 0. |
| INV-010 | Outside reset `o_safety_alarm_p` and `o_safety_alarm_n` have opposite levels. |
| INV-011 | No access with a wrong code reaches the register block of a safety build. |
| INV-012 | Every input of m_i2c_sfty_dcls comes from a flop of CLK-CORE, directly or through logic. |
| INV-013 | In a safety build a write of `i2c_cmd`, `i2c_tx` or `i2c_t_tx` that the register block takes gives one word in the queue of that register, or the event `que_ovf`. |
| INV-014 | In a safety build each action bit (`i2c_ctrl_act`, `i2c_t_ack`, `i2c_t_wake.arm`, `i2c_t_alert.alert_req`) changes only by a taken write of its register or by a clear of hardware, and each raw interrupt bit only by a set of hardware or by a taken write of 1. |

## 6. External interfaces and ports

### 6.1 Interface inventory

| Interface ID | Type and revision | Role | Direction at IP boundary | Clock domain | Required / optional | Configurations |
|---|---|---|---|---|---|---|
| IF-001 | APB4 (REF-003) with optional parity check signals | Completer | Requests in, responses out | CLK-APB | Required | All; parity with `PARA_APB_PAR_EN` = 1 |
| IF-002 | I2C pads (REF-001, REF-002) | Controller, target | Both | CLK-CORE, CLK-SCL | Required | All |
| IF-003 | SMBus alert pad (REF-002) | Host, device | Both | CLK-CORE | Optional use | All |
| IF-004 | Interrupts | Source | Out | CLK-CORE | Required | All |
| IF-005 | DMA request and acknowledge | Source | Both | CLK-CORE | Optional use | All |
| IF-006 | Wake-up and clock control | Source | Out | CLK-SCL, CLK-CORE | Optional | `PARA_EN_WAKE` = 1 |
| IF-007 | Scan | Sink | In | Scan clock | Required | All |
| IF-008 | APB code signals | Sink, source | Both | CLK-APB | Required in a safety build | `PARA_ASIL_TARGET` = 1 or 2 |
| IF-009 | Safety alarm, two rails | Source | Out | CLK-CORE | Required in a safety build | `PARA_ASIL_TARGET` = 1 or 2 |
| IF-010 | Reset observation | Source | Out | CLK-CORE, CLK-APB | Required in a safety build | `PARA_ASIL_TARGET` = 1 or 2 |

### 6.2 Complete port list

| Port | Direction | Width | Meaning | Clock domain | Signal type | Reset / idle value | Timing / sampling | Configurations |
|---|---|---|---|---|---|---|---|---|
| `i_clk_core` | Input | 1 | Core clock | CLK-CORE | Clock | None | Rising edge; may stop while `o_clk_core_idle` = 1 | All |
| `i_rst_n_core` | Input | 1 | Core reset, active low | Asynchronous | Reset | None | Release synchronized inside, 2 cycles | All |
| `i_clk_apb` | Input | 1 | APB clock | CLK-APB | Clock | None | Rising edge | All |
| `i_rst_n_apb` | Input | 1 | APB reset, active low | Asynchronous | Reset | None | Release synchronized inside, 2 cycles | All |
| `i_apb_psel` | Input | 1 | APB select | CLK-APB | Level | 0 | Setup and hold to `i_clk_apb` | All |
| `i_apb_penable` | Input | 1 | APB enable, 1 in the access phase | CLK-APB | Level | 0 | Setup and hold to `i_clk_apb` | All |
| `i_apb_pwrite` | Input | 1 | 1 = write, 0 = read | CLK-APB | Data, valid with `i_apb_psel` | 0 | Setup and hold to `i_clk_apb` | All |
| `i_apb_paddr` | Input | 16 | Byte address | CLK-APB | Data, valid with `i_apb_psel` | 0 | Setup and hold to `i_clk_apb` | All |
| `i_apb_pwdata` | Input | 32 | Write data | CLK-APB | Data, valid with `i_apb_psel` and `i_apb_pwrite` | 0 | Setup and hold to `i_clk_apb` | All |
| `i_apb_pstrb` | Input | 4 | Byte strobes; all ones for a write | CLK-APB | Data, valid with `i_apb_psel` and `i_apb_pwrite` | 0 | Setup and hold to `i_clk_apb` | All |
| `i_apb_pprot` | Input | 3 | Protection attributes; not checked (ASM-004) | CLK-APB | Data, valid with `i_apb_psel` | 0 | Setup and hold to `i_clk_apb` | All |
| `o_apb_pready` | Output | 1 | 1 = access complete | CLK-APB | Level | 0 | Section 11.4 | All |
| `o_apb_prdata` | Output | 32 | Read data | CLK-APB | Data, valid with `o_apb_pready` | 0 | One cycle | All |
| `o_apb_pslverr` | Output | 1 | 1 = access refused | CLK-APB | Data, valid with `o_apb_pready` | 0 | One cycle | All |
| `i_apb_paddrchk` | Input | 2 | Odd parity of `i_apb_paddr`, one bit for each byte | CLK-APB | Data, valid with `i_apb_psel` | Any | Setup and hold to `i_clk_apb` | `PARA_APB_PAR_EN` = 1 |
| `i_apb_pctrlchk` | Input | 1 | Odd parity of `i_apb_pprot` and `i_apb_pwrite` | CLK-APB | Data, valid with `i_apb_psel` | Any | Setup and hold to `i_clk_apb` | `PARA_APB_PAR_EN` = 1 |
| `i_apb_pselchk` | Input | 1 | Odd parity of `i_apb_psel` | CLK-APB | Data, always valid | 1 | Setup and hold to `i_clk_apb` | `PARA_APB_PAR_EN` = 1 |
| `i_apb_penablechk` | Input | 1 | Odd parity of `i_apb_penable` | CLK-APB | Data, valid with `i_apb_psel` | 1 | Setup and hold to `i_clk_apb` | `PARA_APB_PAR_EN` = 1 |
| `i_apb_pwdatachk` | Input | 4 | Odd parity of `i_apb_pwdata`, one bit for each byte | CLK-APB | Data, valid with `i_apb_psel` and `i_apb_pwrite` | Any | Setup and hold to `i_clk_apb` | `PARA_APB_PAR_EN` = 1 |
| `i_apb_pstrbchk` | Input | 1 | Odd parity of `i_apb_pstrb` | CLK-APB | Data, valid with `i_apb_psel` and `i_apb_pwrite` | Any | Setup and hold to `i_clk_apb` | `PARA_APB_PAR_EN` = 1 |
| `o_apb_preadychk` | Output | 1 | Odd parity of `o_apb_pready` | CLK-APB | Data, always valid | 1 | 0 when parity is not built | `PARA_APB_PAR_EN` = 1 |
| `o_apb_prdatachk` | Output | 4 | Odd parity of `o_apb_prdata`, one bit for each byte | CLK-APB | Data, valid with `o_apb_pready` | 0xF | 0 when parity is not built | `PARA_APB_PAR_EN` = 1 |
| `o_apb_pslverrchk` | Output | 1 | Odd parity of `o_apb_pslverr` | CLK-APB | Data, valid with `o_apb_pready` | 1 | 0 when parity is not built | `PARA_APB_PAR_EN` = 1 |
| `i_apb_pcode` | Input | 8 | CRC-8 of the access: `i_apb_paddr`, `i_apb_pwrite`, `i_apb_pstrb`, `i_apb_pwdata` (section 9) | CLK-APB | Data, valid with `i_apb_psel` | Any | Setup and hold to `i_clk_apb` | `PARA_ASIL_TARGET` = 1 or 2 |
| `o_apb_prcode` | Output | 8 | CRC-8 of the answer: address and `o_apb_prdata` (section 9) | CLK-APB | Data, valid with `o_apb_pready` | 0x00 | From a flop; 0 when it is not built | `PARA_ASIL_TARGET` = 1 or 2 |
| `o_int_ctrl` | Output | 1 | Interrupt of the controller role | CLK-CORE | Level | 0 | From a flop | All |
| `o_int_tgt` | Output | 1 | Interrupt of the target role | CLK-CORE | Level | 0 | From a flop | All |
| `o_int_safe` | Output | 1 | Interrupt of the fault detection | CLK-CORE | Level | 0 | From a flop | All |
| `o_safety_alarm_p` | Output | 1 | 1 = a safety alarm is latched | CLK-CORE | Level | 0 | From a flop; constant 0 when it is not built | `PARA_ASIL_TARGET` = 1 or 2 |
| `o_safety_alarm_n` | Output | 1 | 0 = a safety alarm is latched | CLK-CORE | Level | 1 | From its own flop; constant 1 when it is not built | `PARA_ASIL_TARGET` = 1 or 2 |
| `o_rst_n_core_mon` | Output | 1 | Synchronized core reset for the reset monitor of the SoC | CLK-CORE | Level | 0 | Asynchronous for the receiver; 0 when it is not built | `PARA_ASIL_TARGET` = 1 or 2 |
| `o_rst_n_apb_mon` | Output | 1 | Synchronized APB reset for the reset monitor of the SoC | CLK-APB | Level | 0 | Asynchronous for the receiver; 0 when it is not built | `PARA_ASIL_TARGET` = 1 or 2 |
| `o_dma_tx_req` | Output | 1 | Controller transmit queue needs data | CLK-CORE | Level | 0 | Stays 1 until the acknowledge | All |
| `i_dma_tx_ack` | Input | 1 | The transmit burst is written | CLK-CORE | Pulse, 1 cycle | 0 | Setup and hold to `i_clk_core` | All |
| `o_dma_rx_req` | Output | 1 | Controller receive queue holds data | CLK-CORE | Level | 0 | Stays 1 until the acknowledge | All |
| `i_dma_rx_ack` | Input | 1 | The receive burst is read | CLK-CORE | Pulse, 1 cycle | 0 | Setup and hold to `i_clk_core` | All |
| `o_dma_tgt_tx_req` | Output | 1 | Target transmit queue needs data | CLK-CORE | Level | 0 | Stays 1 until the acknowledge | `PARA_EN_TGT` = 1 |
| `i_dma_tgt_tx_ack` | Input | 1 | The target transmit burst is written | CLK-CORE | Pulse, 1 cycle | 0 | Setup and hold to `i_clk_core` | `PARA_EN_TGT` = 1 |
| `o_dma_tgt_rx_req` | Output | 1 | Target receive queue holds entries | CLK-CORE | Level | 0 | Stays 1 until the acknowledge | `PARA_EN_TGT` = 1 |
| `i_dma_tgt_rx_ack` | Input | 1 | The target receive burst is read | CLK-CORE | Pulse, 1 cycle | 0 | Setup and hold to `i_clk_core` | `PARA_EN_TGT` = 1 |
| `o_wake_req` | Output | 1 | An own address was found; the core clock is needed | CLK-SCL | Level | 0 | Asynchronous for the receiver; stays 1 until the handover is done | `PARA_EN_WAKE` = 1 |
| `o_clk_core_idle` | Output | 1 | 1 = the core clock may stop | CLK-CORE | Level | 0 | From a flop; 1 only while the detector is armed | `PARA_EN_WAKE` = 1 |
| `i_pad_scl` | Input | 1 | SCL from the pad | Asynchronous | Level; also the clock of the detector | 1 | Synchronized inside; period and pulses as REF-001 | All |
| `o_pad_scl` | Output | 1 | SCL output value | CLK-CORE | Level | 0 | Section 6.5 | All |
| `o_pad_scl_oe` | Output | 1 | SCL output enable | CLK-CORE, CLK-SCL | Level | 0 | Flops and at most two library cells; three from the detectors with `PARA_ASIL_TARGET` = 2 | All |
| `o_pad_scl_cs_en` | Output | 1 | Turns the High-speed current source on | CLK-CORE | Level | 0 | From a flop | `PARA_EN_HS` = 1 |
| `i_pad_sda` | Input | 1 | SDA from the pad | Asynchronous | Level; also the clock of the detector | 1 | Synchronized inside; period and pulses as REF-001 | All |
| `o_pad_sda` | Output | 1 | SDA output value | CLK-CORE | Level | 0 | Section 6.5 | All |
| `o_pad_sda_oe` | Output | 1 | SDA output enable | CLK-CORE | Level | 0 | Flops and at most two library cells | All |
| `o_pad_drv_sel` | Output | 2 | Drive strength of both pads | CLK-CORE | Static during a frame, except at the change to High-speed | 0x0 | Changes only while SCL is low or the bus is free | All |
| `o_pad_flt_sel` | Output | 2 | Spike filter of both pads: 50 ns, 10 ns, bypass | CLK-CORE | Static during a frame, except at the change to High-speed | 0x0 | Changes only while SCL is low or the bus is free | All |
| `i_pad_alert_n` | Input | 1 | SMBus alert line, active low | Asynchronous | Level | 1 | Synchronized inside; tie to 1 when not used | All |
| `o_pad_alert_oe` | Output | 1 | 1 = pull the alert line low | CLK-CORE | Level | 0 | From a flop | `PARA_EN_TGT` = 1 |
| `i_dft_scan_mode` | Input | 1 | Scan mode | Asynchronous | Static | 0 | Changes only in reset | All |
| `i_dft_scan_en` | Input | 1 | Scan shift enable | Scan clock | Level | 0 | Used only by scan insertion | All |
| `i_clk_dft_scan` | Input | 1 | Scan clock of the detector | Scan clock | Clock | 0 | Rising edge | All |
| `i_rst_n_dft_scan` | Input | 1 | Scan reset, active low | Asynchronous | Reset | 1 | Used in scan mode | All |

### 6.3 Protocol behavior

| Case | Legal behavior | Illegal / unsupported case | IP response | Requirement IDs |
|---|---|---|---|---|
| APB register access | Aligned 32-bit access | Partial strobe or misaligned address | Behavior of the register generator, section 11.4 | REQ-CLK-001 |
| APB access with parity | Correct odd parity in the setup phase | Wrong parity | The access is not made; `o_apb_pslverr` = 1 in the first access cycle; event `s_apb_par` | REQ-SAFE-001 |
| APB access with code, safety build | Right `i_apb_pcode` in the setup phase | Wrong code | The access is not made; `o_apb_pslverr` = 1 at the end of the access; `alm_bus_edc` | REQ-SAFE-006 |
| Write of a queue register, safety build | The queue gets the word of the access two core cycles after the register block has taken it | Another word, no word, an extra word, or a word in another queue | `alm_bus_edc`; no PSLVERR, because the access is already done | REQ-SAFE-018 |
| Write of an action register, safety build | The bits have the held data one core cycle after the register block has taken the write, or 0 when hardware clears in the same cycle | Another value, or a change without a write or clear | `alm_bus_edc`; no PSLVERR | REQ-SAFE-019 |
| Raw interrupt bit, safety build | The bit is 1 one core cycle after the set of hardware and 0 one cycle after a taken write of 1; the set wins | Another value | `alm_bus_edc`; no PSLVERR | REQ-SAFE-019 |
| Write of any other register, safety build | The register block reports the held address in the cycle in which it takes the write | Another address, or no write event for a register that can be written and read | `alm_bus_edc`; no PSLVERR | REQ-SAFE-006, REQ-SAFE-019 |
| I2C bit | Lines open drain, SDA stable while SCL is high | SCL held low for too long | Error 0x5, both lines released | REQ-FUNC-003, REQ-ERR-001 |
| Arbitration | SDA is compared with each sent 1 while SCL is high, also in the acknowledge of a read | SDA is 0 | Both lines released in the same bit; repeat or error 0x3 | REQ-FUNC-004, REQ-FUNC-005 |
| High-speed transfer | Controller code at the earlier speed, not acknowledged, then a repeated START | The code is acknowledged | The frame goes on; REF-001 allows no device to do this | REQ-FUNC-006 |
| Ultra Fast-mode transfer | Write command | Read command or `hs` = 1 | Error 0x8, nothing is sent | REQ-FUNC-007 |
| Reserved addresses as controller | Sent as written, for example 0x00 for the general call or 0x7C for the Device ID | None | Normal response | REQ-FUNC-001 |
| Own address as target | Match under the mask | No match | The target releases both lines until the next START | REQ-FUNC-008 |
| SMBus Quick Command | Command with `len` = 0 and STOP; the direction bit is the data | None | START and STOP entry in the target | REQ-FUNC-001, REQ-FUNC-008 |
| SMBus block read | `blk` = 1; the first received byte is the count | Count 0 or above `len` | NACK, STOP, error 0x7 | REQ-FUNC-001 |
| STOP or START in the middle of a byte | Not sent by this IP | Sent by another controller | The target drops the unfinished byte and follows the new condition | REQ-FUNC-008 |

### 6.4 Interrupts and events

| Signal/event | Polarity | Assert condition | Clear/deassert condition | Mask/priority | Crossing | Reset state |
|---|---|---|---|---|---|---|
| `o_int_ctrl` | High | A bit of `i2c_irq_sts` is 1 | All enabled causes cleared | One enable for each cause | None; the receiver synchronizes it | 0 |
| `o_int_tgt` | High | A bit of `i2c_t_irq_sts` is 1 | All enabled causes cleared | One enable for each cause | None; the receiver synchronizes it | 0 |
| `o_int_safe` | High | A bit of `i2c_s_irq_sts` is 1 | All enabled causes cleared | One enable for each cause | None; the receiver synchronizes it | 0 |
| `o_safety_alarm_p`, `o_safety_alarm_n` | High, low | A bit of `i2c_sfty_raw` is 1 | All bits of `i2c_sfty_raw` cleared | No enable; equal levels also mean an alarm | None; the receiver synchronizes each rail | 0, 1 |
| `o_dma_*_req` | High | Queue passes its threshold | One cycle after the acknowledge | Enable in `i2c_dma` | None | 0 |
| `o_wake_req` | High | The detector has found an own address | The target engine has taken over | `i2c_t_wake.arm` | Comes from the SCL domain; the receiver synchronizes it | 0 |

The threshold causes `resp_rdy`, `tx_req`, `rx_req`, `t_rx_req` and `t_tx_req` are set again in the next cycle while the condition is still true. Software serves the queue first and clears the bit afterwards.

### 6.5 Pad control

In the tables, oe is the output enable and out is the output value.

| Mode | SCL out / oe | SDA out / oe | `o_pad_drv_sel` | `o_pad_flt_sel` | SCL current source |
|---|---|---|---|---|---|
| Standard-mode, Fast-mode | 0 / 1 for a low, 0 / 0 for a high | The same | 0x0 | 0x0, 50 ns | Off |
| Fast-mode Plus | The same | The same | 0x1 | 0x0, 50 ns | Off |
| High-speed after the controller code | The same | The same | 0x2 | 0x1, 10 ns | On while SCL is high; off after each repeated START and acknowledge until SCL is high again |
| Ultra Fast-mode | value / 1 from START to STOP; 1 / 1 on a free bus | value / 1 | 0x3 | 0x2, bypassed | Off |
| Loopback, reset, both roles off | 0 / 0 | 0 / 0 | 0x0 | 0x0 | Off |

| ID | Requirement on the integrator |
|---|---|
| PADREQ-01 | Drive 0x0 sinks 3 mA at 0.4 V and 6 mA at 0.6 V; drive 0x1 sinks 20 mA at 0.4 V; drive 0x3 is push-pull. |
| PADREQ-02 | A pad without a filter select leaves `o_pad_flt_sel` open. The digital filter of the IP is then used. |
| PADREQ-03 | Wake-up needs an analog filter of 50 ns and hysteresis in the pad, because the detector uses SCL and SDA as clocks. |
| PADREQ-04 | The pads stay high impedance without core power if the bus stays powered. |
| PADREQ-05 | High-speed mode as controller needs a switched current source, or a strong pull-up, on SCL. The IP controls it with `o_pad_scl_cs_en`. |
| PADREQ-06 | The alert line needs its own open-drain pad with a pull-up resistor. |

## 7. Clock, reset, and power

### 7.1 Clock domains

| Domain | Clock port | Edge | Frequency range | Source | Relationship to other clocks | Gating policy |
|---|---|---|---|---|---|---|
| CLK-CORE | `i_clk_core` | Rising | Up to 600 MHz; the lowest value depends on mode and role, see the table below | SoC | Asynchronous to all | May stop while `o_clk_core_idle` = 1 |
| CLK-APB | `i_clk_apb` | Rising | Up to 600 MHz | SoC | Asynchronous to all | SoC decision |
| CLK-SCL | `i_pad_scl` | Both | Up to 1 MHz; stops between frames | Bus | Asynchronous to all | Used only by the wake-up detector |
| CLK-SDA | `i_pad_sda` | Both | Irregular edges | Bus | Ordered with CLK-SCL by the protocol | Used only by the wake-up detector |

#### Lowest core clock

The lowest core clock depends on the bus mode, on the role and on the spike filter. If both roles are used, the higher value applies. The values are in MHz.

| Bus mode | Controller, digital filter | Target, digital filter | Controller, analog filter | Target, analog filter |
|---|---:|---:|---:|---:|
| Sm, 100 kHz | 2 | 5 | 2 | 5 |
| Fm, 400 kHz | 10 | 22 | 7 | 17 |
| Fm+, 1 MHz | 25 | 43 | 15 | 31 |
| Hs, 3.4 MHz, 100 pF | 85 | 190 | 65 | 145 |
| UFm, 5 MHz | 40 | N/A: no target | 40 | N/A: no target |

"Analog filter" means that the pads remove the spikes and `i2c_config.filt_an` = 1. A frame in High-speed mode starts at an earlier speed; the Hs row covers both parts.

**Target.** After a falling edge of SCL the target must place SDA inside the data valid time of REF-001. It cannot slow the bus for this. The limit is:

$$f_{core} \ge \frac{10 + N_{flt}}{t_{valid} - t_{edge}}$$

The 10 cycles are 3 for the synchronizer, 1 for the edge detector, 5 for the address decision and the start of the acknowledge, and 1 for the pad flop. $N_{flt}$ is the filter length in cycles, 0 with the analog filter. The time $t_{valid} - t_{edge}$ is 2450 ns, 600 ns and 330 ns for Sm, Fm and Fm+, which is the data valid time minus the longest rise time. For Hs it is 70 ns, the longest data hold time. The hold time field (`dat_hd` or `hs_dat_hd`) must be at most 5 cycles at the lowest clock, because it runs in parallel with the decision.

**Controller.** The controller makes SCL itself, so a lower core clock gives a lower SCL rate and no wrong bit. The table gives the clock at which the full SCL rate is still possible: rise time + low time + $N_{flt}$ + 5 cycles must fit into one SCL period. In Ultra Fast-mode the limit comes from the low time, which needs 6 cycles to get the next bit, and the high time of 2 cycles.

**Digital filter length.** To remove every spike shorter than $t_{SP}$, the filter needs $N_{flt} = \lceil t_{SP} \cdot f_{core} \rceil + 1$ cycles. $t_{SP}$ is 50 ns, and 10 ns in High-speed mode. The table uses this length. At 600 MHz it gives 31 and 7 cycles, the reset values of `i2c_pad.fs_flt` and `i2c_pad.hs_flt`.

These limits come from a cycle count of the architecture (ASM-002). TEST-027 checks them.

### 7.2 CDC and RDC

| Crossing ID | From → to | Signals | Structure | Reset handling | Constraints / verification |
|---|---|---|---|---|---|
| CDC-001 | CLK-APB → CLK-CORE and back | Register access | Request and acknowledge of the generated register block | Both resets asserted together | CDC analysis |
| CDC-002 | Pins → CLK-CORE | SCL, SDA, alert | m_vlsit_afifo_cell_sync for each pin, then the filter | Set to 1 | The filter output is 2 to 3 cycles plus the filter length behind the pin |
| CDC-003 | CLK-APB → CLK-CORE | APB parity event | m_vlsit_event_sync | Both sides reset | Events are at least one APB access apart |
| CDC-004 | CLK-CORE → CLK-SCL | Own addresses, masks, special address enables | Quasi-static: they change only while `o_wake_arm` = 0 | Detector held in reset while disarmed | Assertion of stable values |
| CDC-005 | CLK-CORE → CLK-SCL, CLK-SDA | `o_wake_arm` | Asynchronous reset of the detector; it changes only on a free bus, or while SCL is held low | Section 7.3 | Assertion: no edge of SCL within 8 core cycles after arming, else the arming is cancelled |
| CDC-006 | CLK-SCL → CLK-CORE | `o_wake_hold` | m_vlsit_afifo_cell_sync | Reset to 0 | Level; it stays until the core clears it |
| CDC-007 | CLK-SCL → CLK-CORE | `o_wake_byte` | Bundled data, stable while the hold is 1; in a safety build it is taken by flops of m_i2c_sfty_mon | None | Sampled at least 2 cycles after the hold was seen |
| CDC-008 | CLK-SDA → CLK-SCL | START and STOP toggles | Sampled at the next falling edge of SCL | Same reset | The START hold time gives at least 0.26 us |
| CDC-009 | CLK-SCL → SCL pad | `o_wake_scl_low` | Flop, joined with the core request by one library OR cell | Reset to released | Changes only while SCL is low |
| CDC-010 | CLK-APB → CLK-CORE and back | APB access of m_i2c_sfty_bus, `PARA_ASIL_TARGET` = 1 or 2 | One request toggle and one acknowledge toggle, each through m_vlsit_afifo_cell_sync; address, data and code are stable from the request to the acknowledge | Both resets asserted together | CDC analysis; replaces CDC-001 in a safety build |
| CDC-011 | CLK-SCL → CLK-CORE | `o_wake_hold` and `o_wake_byte` of the second detector, `PARA_ASIL_TARGET` = 2 | As CDC-006 and CDC-007, with its own synchronizer | Reset to 0 | As CDC-006 and CDC-007 |
| CDC-012 | CLK-CORE → CLK-APB | Injection of an APB parity error, `PARA_ASIL_TARGET` = 1 or 2 | m_vlsit_afifo_cell_sync; the level stays until the error event has returned over CDC-003 | Reset to 0 | CDC analysis |
| CDC-014 | CLK-CORE → CLK-APB | `i2c_sfty_inj.chk_sel`, the parity group of the injection of CDC-012, `PARA_ASIL_TARGET` = 1 or 2 | No synchronizer: 5 quasi-static bits, decoded into 10 flops of `i_clk_apb` only while the synchronized level of CDC-012 is 1. Software writes them with the injection bit and does not change them before the bit reads 0 | Reset to 0 | CDC analysis; the value is stable while it is used |
| CDC-013 | CLK-SCL → CLK-CORE | SCL output enable behind the OR cell, read by the pad monitor, `PARA_ASIL_TARGET` = 1 or 2 | The hold of the detector is a constant 0 while the detector is disarmed; the compare is off while it is armed or holds | Detector held in reset while disarmed | Assertion: the hold is 0 in every compared cycle |

In a safety build m_vlsit_csr_i2c is built with `PARA_ASYNCHRONOUS` = 0 and gets `i_clk_core` on both clock ports, so CDC-001 does not exist. All synchronizers are instances of m_i2c_top or of m_i2c_sfty_bus; none is inside a block of the lockstep (REQ-SAFE-008).

**Detection of START and STOP without the core clock.** A flop on the falling edge of SDA toggles if SCL is high; this is a START. A flop on the rising edge of SDA toggles if SCL is high; this is a STOP. The SCL domain compares both toggles with its last copies at each falling edge of SCL. No latch is used.

### 7.3 Reset domains and sequencing

| Reset ID | Port | Polarity / assertion | Sync or async | Scope | Deassertion | Reset value |
|---|---|---|---|---|---|---|
| RST-CORE | `i_rst_n_core` | Active low | Asynchronous assertion, synchronized release | CLK-CORE | u_rst_core, 2 cycles of `i_clk_core` | Lines released, both roles off |
| RST-APB | `i_rst_n_apb` | Active low | Asynchronous assertion, synchronized release | CLK-APB | u_rst_apb, 2 cycles of `i_clk_apb` | Generator value |
| RST-WAKE | None, internal | Active low | Asynchronous assertion | Wake-up detector | When the detector is armed on a free bus | SCL released, no request |
| RST-QUE | Bits of `i2c_ctrl_act` | Pulse | Synchronous | One queue for each bit | Self clearing | Queue empty |

Both input resets are asserted together. Their release may come in any order. The first APB access waits until both domains are out of reset.

The core reset clears all output enables without a clock (REQ-RESET-001). A reset in the middle of a transfer can leave another device in the middle of a byte. Software checks `i2c_ctrl_sts.sda_in` after start-up and runs the recovery of section 11.2.12 when it is 0.

After the target is enabled it ignores the bus until it has seen a START. After the controller is enabled it treats the bus as busy until both lines were high for the bus free time.

### 7.4 Power intent (if applicable)

The IP has one power domain and no retention, so no UPF file is delivered. The clock can be stopped: `o_clk_core_idle` = 1 tells the SoC that `i_clk_core` may stop, and `o_wake_req` = 1 asks for it again. Both `i_clk_apb` and `i_clk_core` may stop together. The settings stay in their flops. If the SoC removes the power of the IP, wake-up is not possible.

## 8. Parameters and elaboration configurations

The integrator can set 14 parameters.

| Parameter | Purpose | Default | Legal values / range | Unit | Dependencies / invalid combinations | Effect |
|---|---|---|---|---|---|---|
| PARA_EN_CTRL | Controller role | 1 | 0, 1 | none | At least one role | m_i2c_ctrl_cmd, m_i2c_ctrl_bit and four queues |
| PARA_EN_TGT | Target role | 1 | 0, 1 | none | At least one role | m_i2c_tgt and two queues |
| PARA_EN_HS | High-speed mode | 1 | 0, 1 | none | None | Controller code, second timing set |
| PARA_EN_UFM | Ultra Fast-mode | 1 | 0, 1 | none | Needs the controller role | Push-pull output values |
| PARA_EN_WAKE | Wake-up detector | 1 | 0, 1 | none | Needs the target role | m_i2c_tgt_wake |
| PARA_ARP_HW | Who runs the SMBus address resolution | 0 | 0 = software with hardware support, 1 = hardware | none | 1 needs the target role | 1 adds one state machine, about 60 flops and 400 gates (estimate) in m_i2c_tgt |
| PARA_APB_PAR_EN | APB parity | 0 | 0, 1 | none | None | Parity check in m_i2c_glue. With 0 the check inputs are ignored and the check outputs are 0 |
| PARA_DATA_PAR_EN | Parity of queues and registers | 1 | 0, 1 | none | None | One more bit for each queue byte and one for each protected register |
| PARA_TGT_ADDR_NUM | Own address entries | 4 | 1 to 4 | entry | None | Comparators and `i2c_t_addr` entries |
| PARA_CMD_DEPTH | Command and response queue | 16 | 2 to 32, power of two | entry | None | Queue size |
| PARA_DATA_DEPTH | Controller transmit and receive queue | 16 | 4 to 128, power of two | 32-bit word | None | Queue size |
| PARA_T_TX_DEPTH | Target transmit queue | 64 | 8 to 128, power of two | byte | None | Queue size |
| PARA_T_RX_DEPTH | Target receive queue | 64 | 8 to 128, power of two | entry | None | Queue size |
| PARA_ASIL_TARGET | Safety level | 0 | 0 = no safety mechanism, 1 = ASIL B, 2 = ASIL D | none | 1 and 2 need `PARA_APB_PAR_EN` = 1 and `PARA_DATA_PAR_EN` = 1 | m_i2c_sfty_bus, m_i2c_sfty_dcls, m_i2c_sfty_mon, queue CRC; with 2 also the second detector |

All parameters are `parameter logic [31:0]` with the three comment lines of REF-004. The ports do not depend on parameters.

| Configuration | Parameter overrides | Features/interfaces | Expected hierarchy | Elaboration/lint/synthesis target |
|---|---|---|---|---|
| CFG-FULL | None | Section 4 | All modules of 14.2 | All |
| CFG-SAFE | `PARA_ARP_HW` = 1, `PARA_APB_PAR_EN` = 1 | Section 4 | All modules of 14.2 | All |
| CFG-CTRL | `PARA_EN_TGT` = 0, `PARA_EN_WAKE` = 0, `PARA_DATA_PAR_EN` = 0 | Section 4 | No target modules | All |
| CFG-TGT | `PARA_EN_CTRL` = 0, `PARA_EN_UFM` = 0, `PARA_DATA_PAR_EN` = 0 | Section 4 | No controller modules | All |
| CFG-MIN | As CFG-CTRL, `PARA_EN_HS` = 0, `PARA_EN_UFM` = 0, `PARA_CMD_DEPTH` = 4, `PARA_DATA_DEPTH` = 4 | Section 4 | No target modules | All |
| CFG-ASILB | `PARA_ASIL_TARGET` = 1, `PARA_APB_PAR_EN` = 1 | Section 4 | All modules of 14.2 | All |
| CFG-ASILD | `PARA_ASIL_TARGET` = 2, `PARA_APB_PAR_EN` = 1 | Section 4 | All modules of 14.2, two detectors | All |

An illegal value stops elaboration with an error message (REQ-PARAM-001).

## 9. Data representation and arithmetic

All hardware values are unsigned 4-state logic vectors. Bit 0 is the least significant bit. No quantity is signed and no operation divides.

**Order on the bus.** Every byte is sent with its most significant bit first. In the controller data queues the first byte on the bus is in bits [7:0] of a word, the next one in [15:8], and so on. Each command starts with a new word. Unused bytes of the last write word are ignored, and unused bytes of the last read word are 0.

| Quantity | Width | Encoding / range | Extension / truncation | Overflow / invalid behavior |
|---|---:|---|---|---|
| Command length | 16 | 0 to 65535 bytes | None | 0 sends only the address |
| Remaining byte counter | 16 | Loaded with the length, counts down | None | Stops at 0 |
| Block count | 8 | First received byte, 1 to 255 | Zero-extended to 16 bits | 0 or a value above `len` gives error 0x7 |
| Moved byte count | 16 | 0 to 65535 | None | Cannot pass the length |
| Command number | 8 | Counts taken commands | The carry is dropped | Returns to 0 after 255 |
| Bit times | 14 and 12 | Core cycles; the counter loads the value minus 1 | None | 0 acts as 1 |
| Microsecond tick | 10 | 10 to 1000 core cycles | None | A smaller value acts as 10 |
| Time-out counters | 16 | Ticks of 1 us, at most 65535 | None | The counter stops at its limit; the error is at most 1 us, always on the long side |
| Extend sums | 16 | Sum of ticks | None | Stop at 65535 |
| Queue level | 8 | 0 to the depth | Zero-extended to the field | A write when full or a read when empty is blocked |
| Checksum | 8 | $x^8 + x^2 + x + 1$, start value 0, most significant bit first | None | None |
| Parity | 1 | $P = \overline{D_7 \oplus D_6 \oplus \dots \oplus D_0}$, odd over the byte and its parity bit | None | A wrong value gives an event and, in the transmit path, error 0xB |
| APB code | 8 | CRC-8, $x^8 + x^2 + x + 1$, start value 0xFF, most significant bit first | None | A wrong value refuses the access |
| Queue CRC | 8 | As the APB code | None | A wrong value gives `alm_que_crc` |
| Queue sequence count | 8 | Counts the words of one queue on each side | The carry is dropped | Returns to 0 after 255; a clear of the queue sets both sides to 0 |
| Watchdog time | 16 and 6 | 1 us steps, then 1 ms steps, limits 1 to 39; a limit N ends after N to N + 1 ms | None | The counter stops at its limit |

The codes of a safety build cover these bits in this order, the first one enters the CRC first:

| Code | Covered bits | Number of bits |
|---|---|---:|
| `i_apb_pcode`, write | `i_apb_paddr[15:0]`, 1, `i_apb_pstrb[3:0]`, `i_apb_pwdata[31:0]` | 53 |
| `i_apb_pcode`, read | `i_apb_paddr[15:0]`, 0, 0x0, 0x00000000 | 53 |
| `o_apb_prcode` | Address of the access, `o_apb_prdata[31:0]`; the data of a write or of a refused access are 0 | 48 |
| Queue CRC | Queue number `que_id[2:0]`, sequence count, word; a word of a target queue is extended with 0 to 32 bits | 43 |

The polynomial finds every change of up to three bits in words of this length. The start value 0xFF makes the code of an all-zero word different from 0.

The checksum over a message that includes its own correct checksum byte is 0. The target uses this to check a message whose length it does not know.

Address compare: entry $n$ matches when $((A \oplus A_n) \wedge \overline{M_n}) = 0$, where $A$ is the received address, $A_n$ the programmed one and $M_n$ the mask. With a 7-bit entry only the lowest seven bits are used.

## 10. Detailed functional behavior

### 10.1 Modes and state transitions

The IP has seven state machines. Six run in CLK-CORE and one in CLK-SCL, which has edges only while a controller toggles SCL. A state machine exists only when its role or feature is built.

Rules for all of them:

- The state register is reset asynchronously by the reset of its domain and holds its state when no transition applies.
- An encoding that is not listed goes to the first state of the table at the next clock edge and sets `s_fsm`.
- Registered outputs change one clock after the state unless the table states otherwise.
- `w_tmr_zero` is the registered zero flag of DP-002.
- A transition from any state has priority over the other transitions.
- In a safety build a pulse of `w_sfty_stop` (watchdog) acts in the command, bit and target engines like the low time-out, with error 0xC for the controller.

#### FSM Command engine

Purpose, owning block, clock and reset: Runs one command after the other as frames on the bus and writes one response for each command. Block m_i2c_ctrl_cmd, clock CLK-CORE, reset `i_rst_n_core`.

Built when: `PARA_EN_CTRL` = 1. CODE is used only for the START byte and with `PARA_EN_HS` = 1.

<!-- FSM-DIAGRAM:cmd -->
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

*Figure 10-1. FSM state diagram: Command engine. Source: `figures/i2c_fsm_cmd.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:cmd -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_CMD_IDLE | Reset, a frame has ended, or the engine is disabled | Waits for a command or a recovery request | Holds while no exit is true | `o_ctrl_busy` = 0 |
| ENUM_ST_CMD_LOAD | A command is at the head of the queue | Takes the command, checks it and loads the byte counter | One clock | `o_cmd_ready` for one clock |
| ENUM_ST_CMD_START | The command is legal | Asks for a START or a repeated START | Holds while no exit is true | START request to the bit engine |
| ENUM_ST_CMD_CODE | The frame needs a START byte or the High-speed code | Sends the byte and expects no acknowledge, then asks for a repeated START | Holds while no exit is true | Byte bits; High-speed timing is selected after the ninth bit |
| ENUM_ST_CMD_ADDR | START sent | Sends one or two address bytes and samples the acknowledge | Holds while no exit is true | Address bits, arbitration check |
| ENUM_ST_CMD_WRITE | Address of a write acknowledged | Sends data bytes; holds SCL low while the transmit queue is empty | Holds while no exit is true | `o_tx_ready` once for each word |
| ENUM_ST_CMD_READ | Address of a read acknowledged | Receives data bytes; holds SCL low while the receive queue is full | Holds while no exit is true | `o_rx_valid` once for each word |
| ENUM_ST_CMD_PEC | The data bytes are over | Sends the checksum, or receives and compares it. Passes on at once when the command has no checksum or a byte was refused | Holds while no exit is true | Checksum bits |
| ENUM_ST_CMD_STOP | The frame ends | Asks for a STOP and waits until it is on the bus | Holds while no exit is true | STOP request |
| ENUM_ST_CMD_RESP | The command has ended | Writes one response when the queue has space | Holds while no exit is true | `o_resp_valid` |
| ENUM_ST_CMD_HALT | The response has an error code | Keeps all other commands in the queue until software resumes | Holds while no exit is true | `i2c_ctrl_sts.halted` = 1 |
| ENUM_ST_CMD_RECOV | Software asks for a recovery | Sends clock pulses or the long low, then a STOP | Holds while no exit is true | Pulse requests; events `rec_done` or `rec_fail` |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_CMD_IDLE | ENUM_ST_CMD_LOAD | command ready | `i_cmd_valid && w_run`. |
| ENUM_ST_CMD_IDLE | ENUM_ST_CMD_RECOV | recovery | `w_recover_req`. Wins over a new command. |
| ENUM_ST_CMD_LOAD | ENUM_ST_CMD_START | legal | `w_cmd_legal`. |
| ENUM_ST_CMD_LOAD | ENUM_ST_CMD_RESP | not legal | `!w_cmd_legal`. |
| ENUM_ST_CMD_START | ENUM_ST_CMD_CODE | prefix byte | `i_bit_done && w_need_code`. |
| ENUM_ST_CMD_START | ENUM_ST_CMD_ADDR | START sent | `i_bit_done && !w_need_code`. |
| ENUM_ST_CMD_CODE | ENUM_ST_CMD_START | prefix sent | `w_byte_done`. |
| ENUM_ST_CMD_ADDR | ENUM_ST_CMD_WRITE | write | `w_byte_done && w_ack && !reg_rnw && (reg_len != 0)`. After the last address byte. |
| ENUM_ST_CMD_ADDR | ENUM_ST_CMD_READ | read | `w_byte_done && w_ack && reg_rnw && (reg_len != 0)`. After the last address byte. |
| ENUM_ST_CMD_ADDR | ENUM_ST_CMD_STOP | refused or empty | `w_byte_done && (!w_ack \|\| (reg_len == 0))`. After the last address byte. |
| ENUM_ST_CMD_WRITE | ENUM_ST_CMD_PEC | write data over | `w_byte_done && (w_last \|\| !w_ack)`. |
| ENUM_ST_CMD_READ | ENUM_ST_CMD_PEC | read data over | `w_byte_done && w_last`. |
| ENUM_ST_CMD_PEC | ENUM_ST_CMD_STOP | checksum done | `w_byte_done \|\| !w_pec_run`. Without a checksum the state lasts one clock. |
| ENUM_ST_CMD_STOP | ENUM_ST_CMD_RESP | bus released | `i_bit_done && !w_retry`. |
| ENUM_ST_CMD_STOP | ENUM_ST_CMD_START | retry | `i_bit_done && w_retry`. Address refused or lost, retries left. |
| ENUM_ST_CMD_RESP | ENUM_ST_CMD_IDLE | stored | `i_resp_ready && (!w_err \|\| w_nack_go)`. |
| ENUM_ST_CMD_RESP | ENUM_ST_CMD_HALT | error stored | `i_resp_ready && w_err && !w_nack_go`. |
| ENUM_ST_CMD_HALT | ENUM_ST_CMD_IDLE | resume | `w_resume`. |
| ENUM_ST_CMD_HALT | ENUM_ST_CMD_RECOV | recovery | `w_recover_req`. Wins over resume. |
| ENUM_ST_CMD_RECOV | ENUM_ST_CMD_IDLE | recovery done | `w_recover_done`. |
| Any state | ENUM_ST_CMD_RESP | global control G1 | `w_bus_err`. Arbitration lost without a retry, or a time-out. The bit engine has already released both lines. |

Abort: `i2c_ctrl_act.abort` acts at the next byte border as if the byte were the last one, and the response gets error 0x9.

Command without STOP: the engine passes through STOP without a request to the bit engine, writes the response, and the next command starts with a repeated START. SCL stays low until that command is in the queue; the extend time-out limits this time.

#### FSM Bit engine

Purpose, owning block, clock and reset: Makes SCL and the SDA edges of one bit or one bus condition. Block m_i2c_ctrl_bit, clock CLK-CORE, reset `i_rst_n_core`.

Built when: `PARA_EN_CTRL` = 1.

<!-- FSM-DIAGRAM:bit -->
![FSM state diagram: Bit engine](figures/i2c_fsm_bit.svg)

```json
{
  "page_name": "FSM_BIT",
  "out_name": "i2c_fsm_bit.drawio",
  "function": "Bit engine",
  "initial": "ENUM_ST_BIT_FREE",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_BIT_FREE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_STAH",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_LOWA",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_LOWB",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_RISE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_HIGH",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_RSTA",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_STOP",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_BIT_BUF",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_BIT_FREE",
      "dst": "ENUM_ST_BIT_FREE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_STAH",
      "dst": "ENUM_ST_BIT_STAH",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_LOWA",
      "dst": "ENUM_ST_BIT_LOWA",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_LOWB",
      "dst": "ENUM_ST_BIT_LOWB",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_RISE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_HIGH",
      "dst": "ENUM_ST_BIT_HIGH",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_RSTA",
      "dst": "ENUM_ST_BIT_RSTA",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_STOP",
      "dst": "ENUM_ST_BIT_STOP",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_BUF",
      "dst": "ENUM_ST_BIT_BUF",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_BIT_FREE",
      "dst": "ENUM_ST_BIT_STAH",
      "label": "START allowed",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_STAH",
      "dst": "ENUM_ST_BIT_LOWA",
      "label": "hold time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_LOWA",
      "dst": "ENUM_ST_BIT_LOWB",
      "label": "data placed",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_LOWB",
      "dst": "ENUM_ST_BIT_RISE",
      "label": "low time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_HIGH",
      "label": "bit clock high",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_RSTA",
      "label": "repeated START",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RISE",
      "dst": "ENUM_ST_BIT_STOP",
      "label": "STOP",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_HIGH",
      "dst": "ENUM_ST_BIT_LOWA",
      "label": "high time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_RSTA",
      "dst": "ENUM_ST_BIT_STAH",
      "label": "setup time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_STOP",
      "dst": "ENUM_ST_BIT_BUF",
      "label": "setup time over",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_BIT_BUF",
      "dst": "ENUM_ST_BIT_FREE",
      "label": "free time over",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "START allowed",
      "expression": "w_req_start && !i_bus_busy"
    },
    {
      "label": "hold time over",
      "expression": "w_tmr_zero"
    },
    {
      "label": "data placed",
      "expression": "w_tmr_zero"
    },
    {
      "label": "low time over",
      "expression": "w_tmr_zero && w_req_any"
    },
    {
      "label": "bit clock high",
      "expression": "i_scl_flt && w_req_bit"
    },
    {
      "label": "repeated START",
      "expression": "i_scl_flt && w_req_start"
    },
    {
      "label": "STOP",
      "expression": "i_scl_flt && w_req_stop"
    },
    {
      "label": "high time over",
      "expression": "w_tmr_zero || !i_scl_flt"
    },
    {
      "label": "setup time over",
      "expression": "w_tmr_zero"
    },
    {
      "label": "free time over",
      "expression": "w_tmr_zero"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_BIT_FREE": [
        900,
        300
      ],
      "ENUM_ST_BIT_STAH": [
        1452,
        300
      ],
      "ENUM_ST_BIT_LOWA": [
        2004,
        300
      ],
      "ENUM_ST_BIT_LOWB": [
        2556,
        300
      ],
      "ENUM_ST_BIT_RISE": [
        2556,
        729
      ],
      "ENUM_ST_BIT_HIGH": [
        2004,
        679
      ],
      "ENUM_ST_BIT_RSTA": [
        1452,
        1026
      ],
      "ENUM_ST_BIT_STOP": [
        2280,
        1323
      ],
      "ENUM_ST_BIT_BUF": [
        900,
        1323
      ]
    }
  },
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_BIT_BUF",
      "expression": "w_arb_lost || i_low_to || w_ext_to",
      "note": "Both lines are released in the same clock."
    }
  ]
}
```

*Figure 10-2. FSM state diagram: Bit engine. Source: `figures/i2c_fsm_bit.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:bit -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_BIT_FREE | Reset, or the bus free time is over | Waits for a START request on a free bus | Holds while no exit is true | Both lines released |
| ENUM_ST_BIT_STAH | SDA pulled low while SCL is high | Counts the START hold time | Holds while no exit is true | SDA low |
| ENUM_ST_BIT_LOWA | SCL pulled low | Waits for the SDA hold time, then puts the next bit on SDA | Holds while no exit is true | SCL low; SDA changes at the end |
| ENUM_ST_BIT_LOWB | The next bit is on SDA | Counts the rest of the low time; waits here when no request is present | Holds while no exit is true | SCL low |
| ENUM_ST_BIT_RISE | Low time is over and a request is present | Releases SCL and waits until the line is high | Holds while no exit is true | SCL released |
| ENUM_ST_BIT_HIGH | SCL is seen high | Counts the high time and samples SDA | Holds while no exit is true | `o_bit_rdata` valid at the end |
| ENUM_ST_BIT_RSTA | SCL is high and a repeated START is asked for | Counts the setup time, then pulls SDA low | Holds while no exit is true | SDA high, then low |
| ENUM_ST_BIT_STOP | SCL is high and a STOP is asked for | Counts the setup time, then releases SDA | Holds while no exit is true | SDA low, then released |
| ENUM_ST_BIT_BUF | STOP or loss of the bus | Counts the bus free time after the lines are high | Holds while no exit is true | Both lines released |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_BIT_FREE | ENUM_ST_BIT_STAH | START allowed | `w_req_start && !i_bus_busy`. |
| ENUM_ST_BIT_STAH | ENUM_ST_BIT_LOWA | hold time over | `w_tmr_zero`. |
| ENUM_ST_BIT_LOWA | ENUM_ST_BIT_LOWB | data placed | `w_tmr_zero`. |
| ENUM_ST_BIT_LOWB | ENUM_ST_BIT_RISE | low time over | `w_tmr_zero && w_req_any`. |
| ENUM_ST_BIT_RISE | ENUM_ST_BIT_HIGH | bit clock high | `i_scl_flt && w_req_bit`. |
| ENUM_ST_BIT_RISE | ENUM_ST_BIT_RSTA | repeated START | `i_scl_flt && w_req_start`. |
| ENUM_ST_BIT_RISE | ENUM_ST_BIT_STOP | STOP | `i_scl_flt && w_req_stop`. |
| ENUM_ST_BIT_HIGH | ENUM_ST_BIT_LOWA | high time over | `w_tmr_zero \|\| !i_scl_flt`. Another controller may end the high time early. |
| ENUM_ST_BIT_RSTA | ENUM_ST_BIT_STAH | setup time over | `w_tmr_zero`. |
| ENUM_ST_BIT_STOP | ENUM_ST_BIT_BUF | setup time over | `w_tmr_zero`. |
| ENUM_ST_BIT_BUF | ENUM_ST_BIT_FREE | free time over | `w_tmr_zero`. |
| Any state | ENUM_ST_BIT_BUF | global control G1 | `w_arb_lost \|\| i_low_to \|\| w_ext_to`. Both lines are released in the same clock. |

Recovery pulses use LOWA, LOWB, RISE and HIGH with SDA released, and need no START. The long low uses LOWB with the long timer.

#### FSM Target engine

Purpose, owning block, clock and reset: Finds own addresses, receives and sends bytes, and holds SCL low when software or a queue is not ready. Block m_i2c_tgt, clock CLK-CORE, reset `i_rst_n_core`.

Built when: `PARA_EN_TGT` = 1.

<!-- FSM-DIAGRAM:tgt -->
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

*Figure 10-3. FSM state diagram: Target engine. Source: `figures/i2c_fsm_tgt.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:tgt -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_TGT_IDLE | Reset, STOP or target disabled | Waits for a START | Holds while no exit is true | Both lines released |
| ENUM_ST_TGT_ADDR | START or repeated START | Shifts in the address byte, or the second byte of a 10-bit address | Holds while no exit is true | Shift register |
| ENUM_ST_TGT_ADEC | Eighth bit received | Compares with all enabled addresses; holds SCL low when software decides | Holds while no exit is true | SCL low while waiting; START entry in the queue |
| ENUM_ST_TGT_AACK | Address accepted | Sends the acknowledge for one SCL period | Holds while no exit is true | SDA low |
| ENUM_ST_TGT_RX | Write address acknowledged, or a byte acknowledged | Shifts in eight bits | Holds while no exit is true | Shift register |
| ENUM_ST_TGT_RDEC | Byte received | Stores the byte; holds SCL low while the queue is full or software decides | Holds while no exit is true | `o_t_rx_valid`; SCL low while waiting |
| ENUM_ST_TGT_RACK | Decision made | Sends acknowledge or not acknowledge | Holds while no exit is true | SDA low, or released |
| ENUM_ST_TGT_LOAD | Read address acknowledged, or the controller asks for more | Takes the next byte; holds SCL low while the queue is empty | Holds while no exit is true | `o_t_tx_ready`; SCL low while waiting |
| ENUM_ST_TGT_TX | Byte loaded | Sends eight bits and compares SDA with the sent bit | Holds while no exit is true | SDA low for each bit 0 |
| ENUM_ST_TGT_CACK | Eighth bit sent | Releases SDA and samples the acknowledge of the controller | Holds while no exit is true | SDA released |
| ENUM_ST_TGT_IGN | Not addressed, refused, or collision | Ignores the bus until the next START or STOP | Holds while no exit is true | Both lines released |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_TGT_IDLE | ENUM_ST_TGT_ADDR | START | `i_ev_start && w_tgt_on`. |
| ENUM_ST_TGT_ADDR | ENUM_ST_TGT_ADEC | byte complete | `w_byte_end`. |
| ENUM_ST_TGT_ADEC | ENUM_ST_TGT_AACK | accepted | `w_match && w_dec_ack`. |
| ENUM_ST_TGT_ADEC | ENUM_ST_TGT_IGN | no match or refused | `!w_match \|\| w_dec_nack`. |
| ENUM_ST_TGT_AACK | ENUM_ST_TGT_RX | write | `w_ack_end && !reg_rnw && !w_ten_more`. |
| ENUM_ST_TGT_AACK | ENUM_ST_TGT_LOAD | read | `w_ack_end && reg_rnw`. |
| ENUM_ST_TGT_AACK | ENUM_ST_TGT_ADDR | second address byte | `w_ack_end && w_ten_more`. |
| ENUM_ST_TGT_RX | ENUM_ST_TGT_RDEC | byte complete | `w_byte_end`. |
| ENUM_ST_TGT_RDEC | ENUM_ST_TGT_RACK | decision made | `w_dec_ack \|\| w_dec_nack`. |
| ENUM_ST_TGT_RACK | ENUM_ST_TGT_RX | acknowledged | `w_ack_end && reg_ack`. |
| ENUM_ST_TGT_RACK | ENUM_ST_TGT_IGN | refused | `w_ack_end && !reg_ack`. |
| ENUM_ST_TGT_LOAD | ENUM_ST_TGT_TX | byte ready | `i_t_tx_valid \|\| w_send_crc \|\| w_send_ff`. |
| ENUM_ST_TGT_TX | ENUM_ST_TGT_CACK | byte complete | `w_byte_end`. |
| ENUM_ST_TGT_TX | ENUM_ST_TGT_IGN | collision | `w_sda_lost`. Wins over byte complete. |
| ENUM_ST_TGT_CACK | ENUM_ST_TGT_LOAD | acknowledged | `w_ack_end && !i_sda_flt`. |
| ENUM_ST_TGT_CACK | ENUM_ST_TGT_IGN | last byte | `w_ack_end && i_sda_flt`. |
| Any state | ENUM_ST_TGT_IDLE | global control G1 | `i_ev_stop \|\| i_low_to \|\| !w_tgt_on`. A STOP entry is stored when the target was addressed. |
| Any state | ENUM_ST_TGT_ADDR | global control G2 | `i_ev_start && w_tgt_on`. A START or repeated START is accepted in every state. |

In High-speed mode the same states run; a received controller code selects the High-speed filter and hold time until the next STOP. A frame that the wake-up detector has found enters ADEC directly with the byte from the detector.

#### FSM Address resolution engine

Purpose, owning block, clock and reset: Answers the SMBus address resolution commands without software. Block m_i2c_tgt, clock CLK-CORE, reset `i_rst_n_core`.

Built when: `PARA_ARP_HW` = 1. With 0 this state machine is absent and software runs the commands (section 11.2.13).

<!-- FSM-DIAGRAM:arp -->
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

*Figure 10-4. FSM state diagram: Address resolution engine. Source: `figures/i2c_fsm_arp.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:arp -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_ARP_IDLE | Reset, STOP or another address | Waits for a write to 0x61 | Holds while no exit is true | None |
| ENUM_ST_ARP_CODE | Device default address acknowledged | Decodes the command byte | Holds while no exit is true | Acknowledge, or not for a general Get UDID with AR = 1 |
| ENUM_ST_ARP_CHK | Prepare or reset command, or all identifier bytes are equal | Receives the rest of the command with the checksum and applies it when the checksum is correct | Holds while no exit is true | AR, AV and the own address; event `t_arp_rst` or `t_arp_addr` |
| ENUM_ST_ARP_CMP | Assign Address command | Compares the byte count and 16 identifier bytes | Holds while no exit is true | Not acknowledged at the first difference |
| ENUM_ST_ARP_WRD | Get UDID command | Waits for the repeated START and the read address | Holds while no exit is true | None |
| ENUM_ST_ARP_SEND | Read address acknowledged | Sends the count, 16 identifier bytes, the address and the checksum | Holds while no exit is true | SDA data; stops at a collision |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_ARP_IDLE | ENUM_ST_ARP_CODE | default address | `w_arp_hit && !reg_rnw`. |
| ENUM_ST_ARP_CODE | ENUM_ST_ARP_CHK | prepare or reset | `w_code_prep \|\| w_code_rst`. |
| ENUM_ST_ARP_CODE | ENUM_ST_ARP_CMP | assign | `w_code_asg`. |
| ENUM_ST_ARP_CODE | ENUM_ST_ARP_WRD | get identifier | `w_code_get && (!reg_ar \|\| w_code_dir)`. |
| ENUM_ST_ARP_CODE | ENUM_ST_ARP_IDLE | other code | `w_code_bad`. Also a general Get UDID with AR = 1. |
| ENUM_ST_ARP_CHK | ENUM_ST_ARP_IDLE | checksum done | `w_byte_end && w_chk_last`. |
| ENUM_ST_ARP_CMP | ENUM_ST_ARP_CHK | all equal | `w_byte_end && w_cmp_last && w_cmp_eq`. |
| ENUM_ST_ARP_CMP | ENUM_ST_ARP_IDLE | difference | `w_byte_end && !w_cmp_eq`. |
| ENUM_ST_ARP_WRD | ENUM_ST_ARP_SEND | read address | `w_arp_hit && reg_rnw`. |
| ENUM_ST_ARP_SEND | ENUM_ST_ARP_IDLE | last byte or collision | `w_send_end \|\| w_sda_lost`. |
| Any state | ENUM_ST_ARP_IDLE | global control G1 | `i_ev_stop \|\| i_low_to \|\| !w_arp_on`. An incomplete command changes nothing. |

#### FSM Wake-up handover

Purpose, owning block, clock and reset: Moves the address search between the core clock and the wake-up detector without losing a START. Block m_i2c_tgt, clock CLK-CORE, reset `i_rst_n_core`.

Built when: `PARA_EN_WAKE` = 1.

<!-- FSM-DIAGRAM:hnd -->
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
      "expression": "w_wake_hold_sync"
    },
    {
      "label": "disarm",
      "expression": "!w_arm_req && !w_wake_hold_sync"
    },
    {
      "label": "hold taken over",
      "expression": "w_tgt_hold"
    },
    {
      "label": "detector off",
      "expression": "!w_wake_hold_sync"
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

*Figure 10-5. FSM state diagram: Wake-up handover. Source: `figures/i2c_fsm_hnd.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:hnd -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_HND_OFF | Reset, or the frame was taken over | The core clock engine searches for addresses | Holds while no exit is true | `o_wake_arm` = 0 |
| ENUM_ST_HND_ARM | Software sets `i2c_t_wake.arm` | Arms the detector and checks that no START came at the same time | Holds while no exit is true | `o_wake_arm` = 1 |
| ENUM_ST_HND_ON | The bus stayed free for 8 clocks | The detector searches; the core clock may stop | Holds while no exit is true | `o_clk_core_idle` = 1; the target engine ignores the bus |
| ENUM_ST_HND_TAKE | The detector holds SCL low and the clock runs again | Loads the address byte into the target engine | Holds while no exit is true | Target engine holds SCL low; event `t_wake` |
| ENUM_ST_HND_REL | The target engine holds SCL low | Disarms the detector, which releases its own hold | Holds while no exit is true | `o_wake_arm` = 0 |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_HND_OFF | ENUM_ST_HND_ARM | arm request | `w_arm_req && !i_bus_busy`. |
| ENUM_ST_HND_ARM | ENUM_ST_HND_OFF | START came first | `i_bus_busy \|\| !w_arm_req`. Wins over bus quiet. |
| ENUM_ST_HND_ARM | ENUM_ST_HND_ON | bus quiet | `w_quiet_done`. |
| ENUM_ST_HND_ON | ENUM_ST_HND_TAKE | address found | `w_wake_hold_sync`. |
| ENUM_ST_HND_ON | ENUM_ST_HND_OFF | disarm | `!w_arm_req && !w_wake_hold_sync`. |
| ENUM_ST_HND_TAKE | ENUM_ST_HND_REL | hold taken over | `w_tgt_hold`. |
| ENUM_ST_HND_REL | ENUM_ST_HND_OFF | detector off | `!w_wake_hold_sync`. |

When a START comes first, the request is dropped: `i2c_t_wake.arm` reads 0 and software tries again after the frame.

#### FSM Wake-up detector

Purpose, owning block, clock and reset: Finds an own address with SCL as the only clock. Block m_i2c_tgt_wake, clock CLK-SCL, reset `w_rst_n_wake` (0 while disarmed or in core reset).

Built when: `PARA_EN_WAKE` = 1.

<!-- FSM-DIAGRAM:wake -->
![FSM state diagram: Wake-up detector](figures/i2c_fsm_wake.svg)

```json
{
  "page_name": "FSM_WAKE",
  "out_name": "i2c_fsm_wake.drawio",
  "function": "Wake-up detector",
  "initial": "ENUM_ST_WAKE_SRCH",
  "reset": {
    "signal": "w_rst_n_wake",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_WAKE_SRCH",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_WAKE_BITS",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_WAKE_HOLD",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_WAKE_MISS",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_WAKE_SRCH",
      "dst": "ENUM_ST_WAKE_SRCH",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_BITS",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_HOLD",
      "dst": "ENUM_ST_WAKE_HOLD",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_MISS",
      "dst": "ENUM_ST_WAKE_MISS",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_SRCH",
      "dst": "ENUM_ST_WAKE_BITS",
      "label": "START",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_HOLD",
      "label": "own address",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_MISS",
      "label": "other address",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_BITS",
      "dst": "ENUM_ST_WAKE_SRCH",
      "label": "STOP",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_MISS",
      "dst": "ENUM_ST_WAKE_BITS",
      "label": "repeated START",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_WAKE_MISS",
      "dst": "ENUM_ST_WAKE_SRCH",
      "label": "STOP",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "START",
      "expression": "w_start_seen"
    },
    {
      "label": "own address",
      "expression": "w_bit8 && w_wake_match && !w_start_seen"
    },
    {
      "label": "other address",
      "expression": "w_bit8 && !w_wake_match && !w_start_seen"
    },
    {
      "label": "STOP",
      "expression": "w_stop_seen && !w_start_seen"
    },
    {
      "label": "repeated START",
      "expression": "w_start_seen"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_WAKE_SRCH": [
        900,
        300
      ],
      "ENUM_ST_WAKE_BITS": [
        1728,
        300
      ],
      "ENUM_ST_WAKE_HOLD": [
        2556,
        300
      ],
      "ENUM_ST_WAKE_MISS": [
        1728,
        762
      ]
    }
  }
}
```

*Figure 10-6. FSM state diagram: Wake-up detector. Source: `figures/i2c_fsm_wake.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:wake -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_WAKE_SRCH | Disarmed, or a STOP was seen | Waits for a START | Holds while no exit is true | None |
| ENUM_ST_WAKE_BITS | START seen | Shifts in one bit at each rising edge of SCL | Holds while no exit is true | Shift register, bit counter |
| ENUM_ST_WAKE_HOLD | An own address was found | Holds SCL low and asks for the core clock | Holds while no exit is true | `o_wake_scl_low` = 1, `o_wake_req` = 1 |
| ENUM_ST_WAKE_MISS | The address does not match | Ignores the frame | Holds while no exit is true | None |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_WAKE_SRCH | ENUM_ST_WAKE_BITS | START | `w_start_seen`. |
| ENUM_ST_WAKE_BITS | ENUM_ST_WAKE_HOLD | own address | `w_bit8 && w_wake_match && !w_start_seen`. |
| ENUM_ST_WAKE_BITS | ENUM_ST_WAKE_MISS | other address | `w_bit8 && !w_wake_match && !w_start_seen`. |
| ENUM_ST_WAKE_BITS | ENUM_ST_WAKE_SRCH | STOP | `w_stop_seen && !w_start_seen`. Wins over the bit count. |
| ENUM_ST_WAKE_MISS | ENUM_ST_WAKE_BITS | repeated START | `w_start_seen`. |
| ENUM_ST_WAKE_MISS | ENUM_ST_WAKE_SRCH | STOP | `w_stop_seen && !w_start_seen`. |

The state changes on the falling edge of SCL. START and STOP are toggles in the SDA clock domain that the next falling edge of SCL samples. A START that was seen since the last falling edge has the highest priority: it clears the bit count and the detector stays in, or enters, BITS. This covers a STOP and a START between two falling edges. HOLD ends only through the reset of the detector.

#### FSM Safety bus access

Purpose, owning block, clock and reset: Checks one APB access after the other and makes the right ones at the register block. Block m_i2c_sfty_bus, clock CLK-CORE, reset `i_rst_n_core`.

Built when: `PARA_ASIL_TARGET` above 0.

<!-- FSM-DIAGRAM:sbus -->
![FSM state diagram: Safety bus access](figures/i2c_fsm_sbus.svg)

```json
{
  "page_name": "FSM_SBUS",
  "out_name": "i2c_fsm_sbus.drawio",
  "function": "Safety bus access",
  "initial": "ENUM_ST_SBUS_IDLE",
  "reset": {
    "signal": "i_rst_n_core",
    "active_level": "low"
  },
  "states": [
    {
      "name": "ENUM_ST_SBUS_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_CHECK",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_SETUP",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_ACCESS",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_CODE",
      "conditional_exit": false,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_SBUS_RESP",
      "conditional_exit": false,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_SBUS_IDLE",
      "dst": "ENUM_ST_SBUS_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_SBUS_ACCESS",
      "dst": "ENUM_ST_SBUS_ACCESS",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_SBUS_IDLE",
      "dst": "ENUM_ST_SBUS_CHECK",
      "label": "request",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_CHECK",
      "dst": "ENUM_ST_SBUS_SETUP",
      "label": "right code",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_CHECK",
      "dst": "ENUM_ST_SBUS_RESP",
      "label": "wrong code",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_SBUS_SETUP",
      "dst": "ENUM_ST_SBUS_ACCESS",
      "label": "next clock",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_ACCESS",
      "dst": "ENUM_ST_SBUS_CODE",
      "label": "ready",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_CODE",
      "dst": "ENUM_ST_SBUS_RESP",
      "label": "next clock",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_SBUS_RESP",
      "dst": "ENUM_ST_SBUS_IDLE",
      "label": "next clock",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "request",
      "expression": "w_req_new"
    },
    {
      "label": "right code",
      "expression": "w_code_ok"
    },
    {
      "label": "wrong code",
      "expression": "!w_code_ok"
    },
    {
      "label": "next clock",
      "expression": "1'b1"
    },
    {
      "label": "ready",
      "expression": "i_csr_pready"
    }
  ],
  "layout": {
    "margin": 160,
    "positions": {
      "ENUM_ST_SBUS_IDLE": [
        900,
        300
      ],
      "ENUM_ST_SBUS_CHECK": [
        1728,
        300
      ],
      "ENUM_ST_SBUS_SETUP": [
        2556,
        300
      ],
      "ENUM_ST_SBUS_ACCESS": [
        2556,
        762
      ],
      "ENUM_ST_SBUS_CODE": [
        1728,
        762
      ],
      "ENUM_ST_SBUS_RESP": [
        900,
        762
      ]
    }
  }
}
```

*Figure 10-7. FSM state diagram: Safety bus access. Source: `figures/i2c_fsm_sbus.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:sbus -->

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_SBUS_IDLE | Reset, or the answer has been sent | Waits for a new request from CLK-APB | Holds while no exit is true | None |
| ENUM_ST_SBUS_CHECK | A request has crossed | Uses the registered result of the CRC check of the held access | One clock | `o_ev_edc` when the code is wrong |
| ENUM_ST_SBUS_SETUP | The code is right | Setup phase of the access to the register block | One clock | `o_csr_psel` = 1, `o_csr_penable` = 0 |
| ENUM_ST_SBUS_ACCESS | The setup phase is over | Access phase; takes the word of the second read path and compares the reported write address in its first cycle, and stores the read data and the error answer when ready | Holds while no exit is true | `o_csr_psel` = 1, `o_csr_penable` = 1 |
| ENUM_ST_SBUS_CODE | The register block has answered | Makes the read code from the stored second word | One clock | `o_ev_edc` when the address differs |
| ENUM_ST_SBUS_RESP | The answer is complete, or the access is refused | Stores the read code and turns the acknowledge over | One clock | Acknowledge toggle |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_SBUS_IDLE | ENUM_ST_SBUS_CHECK | request | `w_req_new`. |
| ENUM_ST_SBUS_CHECK | ENUM_ST_SBUS_SETUP | right code | `w_code_ok`. |
| ENUM_ST_SBUS_CHECK | ENUM_ST_SBUS_RESP | wrong code | `!w_code_ok`. |
| ENUM_ST_SBUS_SETUP | ENUM_ST_SBUS_ACCESS | next clock | `1'b1`. |
| ENUM_ST_SBUS_ACCESS | ENUM_ST_SBUS_CODE | ready | `i_csr_pready`. |
| ENUM_ST_SBUS_CODE | ENUM_ST_SBUS_RESP | next clock | `1'b1`. |
| ENUM_ST_SBUS_RESP | ENUM_ST_SBUS_IDLE | next clock | `1'b1`. |

One access is in the state machine at a time, because the APB manager waits for PREADY. After a wrong code the read data are 0. An encoding that is not listed goes to IDLE and sets `alm_fsm`; the APB manager then gets no answer, and its own time-out or the watchdog of the SoC ends the access.

### 10.2 Operations

| Operation ID | Operation | Inputs / preconditions | Processing semantics | Result / completion | Latency / ordering | Waveforms |
|---|---|---|---|---|---|---|
| OP-001 | Enable after reset | Reset released, timing set, `ctrl_en` or `tgt_en` = 1 | The controller waits until both lines were high for the bus free time. The target waits for a START | Role is ready | Bus free time after the enable | WF-001 |
| OP-002 | Write | Command with `rnw` = 0 | START, address, `len` bytes from the transmit queue, STOP if asked. SCL stays low while the queue is empty | Response with the count of acknowledged bytes | START at most 12 core cycles after the command on a free bus | WF-002, WF-005, WF-006, WF-007, WF-009 |
| OP-003 | Read and combined transfer | Command with `rnw` = 1, after a command without STOP or on a free bus | Address with read bit, `len` bytes, acknowledge for each byte except the last one of the command | Data in the receive queue, one response | The last data word is in the queue before the response | WF-003, WF-004, WF-009 |
| OP-004 | Arbitration and repeat | Other controllers on the bus | Each released SDA bit is compared. After a loss both lines are released. A repeat is made only if no data byte of the frame was moved | Repeat, or error 0x3 | Release within the high time of the lost bit | WF-005, WF-008, WF-027 |
| OP-005 | High-speed transfer | `hs` = 1 | Controller code at the earlier speed, repeated START, then High-speed timing until the STOP | As OP-002 and OP-003 | 9 bits and one START more | WF-012 |
| OP-006 | Ultra Fast-mode write | `speed` = 0x2 | Push-pull bits; nothing is sampled | Response without a check | SCL period = low time + high time | WF-013 |
| OP-007 | Checksum | `pec` = 1 in a command, or `t_pec` = 1 | One byte is added or compared at the end; it covers the whole message since the first START | No error, 0x4, or `t_pec_err` | 9 bits more | WF-014, WF-015 |
| OP-008 | Time-outs | Limit not 0 | The low timer counts each low phase. The extend sums count the low time that this IP causes | Error 0x5 or 0x6, both lines released | At most 1 us after the limit | WF-010, WF-028 |
| OP-009 | Bus recovery | `recover` or `rec_low` = 1, engine idle or halted | Up to nine pulses, STOP; or a long low of SCL | `rec_done` or `rec_fail` | At most 9 bits, or `low_max` ticks | WF-011, WF-028 |
| OP-010 | Target receive | Own address, write | Each byte is stored and acknowledged. SCL is held low while the queue is full or software decides | Entries in the target receive queue | Entry at most 6 core cycles after the filtered SCL edge | WF-018, WF-020 |
| OP-011 | Target transmit | Own address, read | Bytes from the target transmit queue until the controller does not acknowledge | STOP entry | SDA changes `dat_hd` cycles after the filtered SCL edge | WF-019 |
| OP-012 | Address resolution | `arp_en` = 1, address 0x61 | By software or by hardware, sections 11.2.13 and 11.2.14 | New address in entry 0 | Hardware: no added SCL low time | WF-021 |
| OP-013 | Alert | `req` = 1, or a falling edge of the alert line | The device answers the address 0x0C and releases the line when it wins | `alert`, `t_alert_ok` | Release after the acknowledge bit of its address byte | WF-016 |
| OP-014 | Host notify | `host_en` = 1 | As OP-010 with the address 0x08 | `t_host_ntf` after the STOP | As OP-010 | WF-017 |
| OP-015 | Wake-up | `arm` = 1, bus free | The detector searches with SCL as clock and holds SCL low after its last address bit | `o_wake_req`, then OP-010 or OP-011 | Clock start time plus about 12 core cycles | WF-022, WF-029, WF-030 |
| OP-016 | APB and DMA | Clocks running | One register access at a time; one request for each queue | Section 11.4 | Request 2 cycles after the level has passed the threshold | WF-023, WF-024 |
| OP-017 | Fault detection and self-test | Parity built, or `loop_en` = 1 | Queue words are checked when they are read, registers in every cycle | Bit in `i2c_s_irq_raw`; error 0xB for a transmit word | Register fault: at most 3 core cycles | WF-025, WF-026 |
| OP-018 | Abort | `abort` = 1, a command runs | The running byte is finished, then STOP; a wait for a queue ends at once | Response with error 0x9, then `abort_done` | At most one byte plus STOP | WF-031 |
| OP-019 | APB access in a safety build | `PARA_ASIL_TARGET` above 0 | The access crosses to CLK-CORE, its code is checked, then the register block is accessed. The answer returns with its code | As OP-016; a wrong code gives PSLVERR and `alm_bus_edc` | 8 core cycles and 5 APB cycles (estimate) | WF-032, WF-033, WF-034 |
| OP-020 | Safety check and alarm | `PARA_ASIL_TARGET` above 0 | All checkers work in every cycle and cannot be turned off | Bit in `i2c_sfty_raw`, both alarm outputs, safe state where section 5.1 says so | Lockstep: alarm outputs 7 core cycles after the wrong output | WF-035, WF-036, WF-037, WF-039, WF-040, WF-041, WF-043, WF-044, WF-045, WF-046 |
| OP-021 | Error injection | Key written, no frame running | One bit of `i2c_sfty_inj` or `i2c_inj` makes one error in front of its checker | Alarm of that checker; the bit reads 0 again | One use | WF-038, WF-042 |

Every operation ends with a STOP, a repeated START, or a release of both lines. A time-out, an arbitration loss and an abort can end each operation of the controller; section 12 gives the result.

### 10.3 Cycle-level behavior

**Waveform plan.** The user confirmed WF-001 to WF-026 and asked for corner cases on 2026-12-24 (DEC-009). The author chose WF-027 to WF-031 as the corner cases. WF-032 to WF-043 belong to the safety builds; the user confirmed 8 figures and 4 corner cases on 2026-12-26 (DEC-030). WF-044 was added by the author with SM-18 (DEC-033). WF-045 was added by the author with SM-19 (DEC-035). WF-046 was added by the author with the interrupt bits (DEC-037). The cells of a figure show the order of events; the times are in the table after the figures.

| Waveform ID | Function / operation | Scenario (success / error / corner) | Signals shown | Figure | Confirmed by user |
|---|---|---|---|---|---|
| WF-001 | OP-001 enable | success | i_clk_core, i_rst_n_core, w_rst_n_core, ctrl_en, i_cmd_valid, command engine, o_pad_scl_oe | [WF-001](figures/i2c_wf_reset_enable.svg) | 2026-12-24 |
| WF-002 | OP-002 write | success | frame, SDA driver, command engine, o_cmd_ready, o_tx_ready, o_resp_valid, o_int_ctrl | [WF-002](figures/i2c_wf_write.svg) | 2026-12-24 |
| WF-003 | OP-003 combined read | success | frame, SDA driver, command, o_tx_ready, o_rx_valid, response | [WF-003](figures/i2c_wf_write_read.svg) | 2026-12-24 |
| WF-004 | OP-003 10-bit read | success | frame, SDA driver, command engine, direction bit | [WF-004](figures/i2c_wf_read_10bit.svg) | 2026-12-24 |
| WF-005 | OP-002, OP-004 address refused | error, with one repeat | frame, SDA driver, command engine, retries left, o_resp_valid, err field, halted | [WF-005](figures/i2c_wf_addr_nack.svg) | 2026-12-24 |
| WF-006 | OP-002 data refused | error | frame, SDA driver, command engine, moved bytes, o_resp_valid, err, count | [WF-006](figures/i2c_wf_data_nack.svg) | 2026-12-24 |
| WF-007 | OP-002 stretching by a target | corner | phase, SCL, SDA, w_ctrl_scl, SCL request, bit engine | [WF-007](figures/i2c_wf_stretch.svg) | 2026-12-24 |
| WF-008 | OP-004 arbitration | error, then repeat | phase, SCL, SDA, w_ctrl_sda, its SDA, bit engine, arb_lost event | [WF-008](figures/i2c_wf_arb_lost.svg) | 2026-12-24 |
| WF-009 | OP-002, OP-003 queue not ready | corner: backpressure | frame, SDA driver, SCL held low, i_tx_valid, o_tx_ready, o_rx_valid, i_rx_ready | [WF-009](figures/i2c_wf_queue_wait.svg) | 2026-12-24 |
| WF-010 | OP-008 low time-out | error | phase, SCL, SDA, o_pad_sda_oe, low timer, command engine, err field | [WF-010](figures/i2c_wf_low_timeout.svg) | 2026-12-24 |
| WF-011 | OP-009 recovery | success after an error | phase, SCL, SDA, w_ctrl_sda, pulse, recover, rec_done event | [WF-011](figures/i2c_wf_recovery.svg) | 2026-12-24 |
| WF-012 | OP-005 High-speed entry | success | frame, SDA driver, SCL timing, o_pad_scl_cs_en, o_pad_drv_sel, o_pad_flt_sel | [WF-012](figures/i2c_wf_hs_entry.svg) | 2026-12-24 |
| WF-013 | OP-006 Ultra Fast-mode | success | phase, SCL, SDA, o_pad_sda_oe, o_pad_scl_oe, o_pad_drv_sel | [WF-013](figures/i2c_wf_ufm_write.svg) | 2026-12-24 |
| WF-014 | OP-007 checksum sent | success | frame, SDA driver, command engine, checksum over, o_resp_valid | [WF-014](figures/i2c_wf_smbus_pec_write.svg) | 2026-12-24 |
| WF-015 | OP-007 checksum received | error | frame, SDA driver, calculated, received, o_resp_valid, err field, resp_err event | [WF-015](figures/i2c_wf_pec_error.svg) | 2026-12-24 |
| WF-016 | OP-013 alert | success | frame, SDA driver, i_pad_alert_n, alert event, alert req, o_pad_alert_oe, t_alert_ok event | [WF-016](figures/i2c_wf_alert.svg) | 2026-12-24 |
| WF-017 | OP-014 host notify | success | frame, SDA driver, queue entry, o_t_rx_valid, t_host_ntf event | [WF-017](figures/i2c_wf_host_notify.svg) | 2026-12-24 |
| WF-018 | OP-010 target receive | success | frame, SDA driver, target engine, w_tgt_sda, o_t_rx_valid, t_match event, t_stop event | [WF-018](figures/i2c_wf_tgt_receive.svg) | 2026-12-24 |
| WF-019 | OP-011 target transmit | corner: queue empty | frame, SDA driver, SCL held low, target engine, i_t_tx_valid, o_t_tx_ready, t_tx_wait event | [WF-019](figures/i2c_wf_tgt_transmit.svg) | 2026-12-24 |
| WF-020 | OP-010 acknowledge by software | success, then refusal | phase, SCL, SDA, w_tgt_scl, w_tgt_sda, t_ack_req event, go | [WF-020](figures/i2c_wf_byte_ack.svg) | 2026-12-24 |
| WF-021 | OP-012 collision in Get UDID | corner: collision | phase, SCL, SDA, w_tgt_sda, its SDA, target engine, t_arb event | [WF-021](figures/i2c_wf_arp_collision.svg) | 2026-12-24 |
| WF-022 | OP-015 wake-up | success | phase, SCL, SDA, detector, o_wake_scl_low, o_wake_req, core clock | [WF-022](figures/i2c_wf_wake.svg) | 2026-12-24 |
| WF-023 | OP-016 APB | success, then parity error | i_clk_apb, i_apb_psel, i_apb_penable, i_apb_paddr, i_apb_paddrchk, o_apb_pready, o_apb_pslverr | [WF-023](figures/i2c_wf_apb_parity.svg) | 2026-12-24 |
| WF-024 | OP-016 DMA | success | i_clk_core, fill level, o_dma_tx_req, i_dma_tx_ack, write to i2c_tx | [WF-024](figures/i2c_wf_dma.svg) | 2026-12-24 |
| WF-025 | OP-017 queue parity | error | i_clk_core, i_tx_valid, parity check, command engine, o_resp_valid, err field, s_que_par raw bit | [WF-025](figures/i2c_wf_queue_parity.svg) | 2026-12-24 |
| WF-026 | OP-017 loopback | success | SCL pin, SDA pin, both oe outputs, inner frame, command engine, target engine, o_resp_valid | [WF-026](figures/i2c_wf_loopback.svg) | 2026-12-24 |
| WF-027 | OP-004 loss in an acknowledge bit | corner | phase, SCL, SDA, w_ctrl_sda, its SDA, command engine, count, err | [WF-027](figures/i2c_wf_arb_lost_ack.svg) | 2026-12-24 |
| WF-028 | OP-008, OP-009 time-out in the recovery | corner, error | phase, SCL, SDA, w_ctrl_scl, pulse, low timer, command engine | [WF-028](figures/i2c_wf_recovery_timeout.svg) | 2026-12-24 |
| WF-029 | OP-015 STOP at the last address bit | corner | phase, SCL, SDA, detector, bits, o_wake_scl_low, o_wake_req | [WF-029](figures/i2c_wf_wake_stop.svg) | 2026-12-24 |
| WF-030 | OP-015 arming against a START | corner | i_clk_core, w_sda_flt, i_bus_busy, arm, wake_sts, handover, o_clk_core_idle | [WF-030](figures/i2c_wf_arm_race.svg) | 2026-12-24 |
| WF-031 | OP-018 abort in a wait | corner | frame, SDA driver, SCL held low, i_tx_valid, abort, command engine, err, count | [WF-031](figures/i2c_wf_abort_wait.svg) | 2026-12-24 |
| WF-032 | OP-019 APB write with code | success | i_apb_psel, i_apb_penable, o_apb_pready, o_apb_pslverr, i_apb_pcode, state, o_csr_psel, register, alm_bus_edc | [WF-032](figures/i2c_wf_sfty_bus_wr.svg) | 2026-12-26 |
| WF-033 | OP-019 APB write with wrong code | error | i_apb_psel, i_apb_penable, o_apb_pready, o_apb_pslverr, i_apb_pcode, state, o_csr_psel, register, alm_bus_edc, o_safety_alarm_p, o_safety_alarm_n | [WF-033](figures/i2c_wf_sfty_bus_bad.svg) | 2026-12-26 |
| WF-034 | OP-019 APB read with code | success | i_apb_psel, i_apb_penable, o_apb_pready, o_apb_pslverr, o_apb_prdata, o_apb_prcode, state, o_csr_psel, i_csr_prdata, second word | [WF-034](figures/i2c_wf_sfty_bus_rd.svg) | 2026-12-26 |
| WF-035 | OP-020 queue CRC | error | i_clk_core, i_tx_valid, word, CRC, check, command engine, err, alm_que_crc, o_safety_alarm_p, o_safety_alarm_n | [WF-035](figures/i2c_wf_sfty_que_crc.svg) | 2026-12-26 |
| WF-036 | OP-020 lockstep | error | i_clk_core, w_rst_n_core, main output, main, 2 late, second copy, difference, alm_dcls_eng, o_safety_alarm_p, o_safety_alarm_n, o_pad_sda_oe | [WF-036](figures/i2c_wf_sfty_dcls.svg) | 2026-12-26 |
| WF-037 | OP-020 watchdog | error | command engine, time, w_sfty_stop, err, alm_wdt, o_safety_alarm_p, o_safety_alarm_n, o_pad_scl_oe, safe_state | [WF-037](figures/i2c_wf_sfty_wdt.svg) | 2026-12-26 |
| WF-038 | OP-021 injection | success | access, key_open, inj_pad, inj_armed, error made, alm_pad, o_safety_alarm_p, o_safety_alarm_n, inj_ref | [WF-038](figures/i2c_wf_sfty_inj.svg) | 2026-12-26 |
| WF-039 | OP-020 alarm outputs | success | i_clk_core, event, write 1, i2c_sfty_raw bit, o_safety_alarm_p, o_safety_alarm_n, rail_p, rail_n | [WF-039](figures/i2c_wf_sfty_rails.svg) | 2026-12-26 |
| WF-040 | OP-020 two alarms | corner | i_clk_core, CRC event, lockstep event, alm_que_crc, alm_dcls_eng, que_id, dcls_grp, o_safety_alarm_p, o_safety_alarm_n | [WF-040](figures/i2c_wf_sfty_two.svg) | 2026-12-26 |
| WF-041 | OP-020 set and clear | corner | i_clk_core, event, write 1, i2c_sfty_raw bit, o_safety_alarm_p, o_safety_alarm_n | [WF-041](figures/i2c_wf_sfty_setclr.svg) | 2026-12-26 |
| WF-042 | OP-021 refused injection | corner | frame, bus busy, key_open, access, inj_pad, inj_armed, inj_ref, alm_pad | [WF-042](figures/i2c_wf_sfty_injbusy.svg) | 2026-12-26 |
| WF-043 | OP-020 two detectors | corner | frame, SCL held low, hold, first, hold, second, o_wake_req, core clock, compare, alm_wake, o_safety_alarm_p, o_safety_alarm_n | [WF-043](figures/i2c_wf_sfty_wake.svg) | 2026-12-26 |
| WF-044 | OP-020 queue word | error: the register holds another word than the access | i_clk_core, o_wr_take, held word, register, i_que_wr, i_que_wdata, compare flop, o_ev_edc, alm_bus_edc, o_safety_alarm_p | [WF-044](figures/i2c_wf_sfty_word.svg) | 2026-12-28 |
| WF-045 | OP-020 action register | error: a bit is set without a write | i_clk_core, o_wr_take, i2c_ctrl_act.abort, expected value, hardware clear, compare flop, o_ev_edc, alm_bus_edc, o_safety_alarm_p | [WF-045](figures/i2c_wf_sfty_act.svg) | 2026-12-28 |
| WF-046 | OP-020 interrupt event | error: an interrupt event is not stored | i_clk_core, set of hardware, i2c_irq_raw bit, expected value, o_wr_take, compare flop, o_ev_edc, alm_bus_edc, o_safety_alarm_p | [WF-046](figures/i2c_wf_sfty_irq.svg) | 2026-12-28 |

![WF-001: reset release, enable and first START](figures/i2c_wf_reset_enable.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p......|.........|.."
   }
  ],
  [
   "Reset",
   {
    "name": "i_rst_n_core",
    "wave": "0.1....|.........|.."
   },
   {
    "name": "w_rst_n_core",
    "wave": "0....1.|.........|.."
   }
  ],
  [
   "Register",
   {
    "name": "ctrl_en",
    "wave": "0......|1........|.."
   }
  ],
  [
   "Queue",
   {
    "name": "i_cmd_valid",
    "wave": "0......|..1..0...|.."
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "=......|....==...|=.",
    "data": [
     "IDLE",
     "LOAD",
     "START",
     "ADDR"
    ]
   }
  ],
  [
   "Pads",
   {
    "name": "o_pad_scl_oe",
    "wave": "0......|.........|1."
   },
   {
    "name": "o_pad_sda_oe",
    "wave": "0......|.......1.|.."
   }
  ]
 ],
 "head": {
  "text": "WF-001: reset release, enable and first START"
 },
 "foot": {
  "text": "One cell is one core clock cycle; // marks left-out time."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-002: 7-bit write of two bytes, with STOP](figures/i2c_wf_write.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "=.==.==.==.===..",
    "data": [
     "free",
     "S",
     "0x50 W",
     "ACK",
     "D0",
     "ACK",
     "D1",
     "ACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=.=..==.==.===..",
    "data": [
     "none",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "====..=.....===.",
    "data": [
     "IDLE",
     "LOAD",
     "START",
     "ADDR",
     "WRITE",
     "STOP",
     "RESP",
     "IDLE"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "o_cmd_ready",
    "wave": "010............."
   },
   {
    "name": "o_tx_ready",
    "wave": "0.....1.0......."
   },
   {
    "name": "o_resp_valid",
    "wave": "0............10."
   }
  ],
  [
   "Interrupt",
   {
    "name": "o_int_ctrl",
    "wave": "0.............1."
   }
  ]
 ],
 "head": {
  "text": "WF-002: 7-bit write of two bytes, with STOP"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-003: EEPROM read with two commands and one repeated START](figures/i2c_wf_write_read.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "===.==.===.==..===.",
    "data": [
     "free",
     "S",
     "0x50 W",
     "ACK",
     "offset",
     "ACK",
     "Sr",
     "0x50 R",
     "ACK",
     "D0 to D3, ACK",
     "NACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "==..==.==..==..===.",
    "data": [
     "none",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "tgt, ctrl",
     "none",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command",
    "wave": "==......=........=.",
    "data": [
     "none",
     "0: write, 1 byte",
     "1: read, 4 bytes",
     "none"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "o_tx_ready",
    "wave": "0....1.0..........."
   },
   {
    "name": "o_rx_valid",
    "wave": "0..............10.."
   },
   {
    "name": "response",
    "wave": "=.......==.......=.",
    "data": [
     "none",
     "ok 0",
     "none",
     "ok 1"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-003: EEPROM read with two commands and one repeated START"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. Command 0 has no STOP; command 1 has the STOP."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-004: 10-bit read of address 0x2A5](figures/i2c_wf_read_10bit.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.==.===.==.===",
    "data": [
     "S",
     "0xF4",
     "ACK",
     "0xA5",
     "ACK",
     "Sr",
     "0xF5",
     "ACK",
     "D0",
     "NACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=..==.==..=..===",
    "data": [
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "none",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "==.........=..==",
    "data": [
     "START",
     "ADDR",
     "READ",
     "STOP",
     "RESP"
    ]
   },
   {
    "name": "direction bit",
    "wave": "x=..x...=..x....",
    "data": [
     "W",
     "R"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-004: 10-bit read of address 0x2A5"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. The IP sends the two extra bytes of the 10-bit format."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-005: address not acknowledged, one retry, then an error](figures/i2c_wf_addr_nack.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.===.==.===..",
    "data": [
     "S",
     "0x51 W",
     "NACK",
     "P",
     "free",
     "S",
     "0x51 W",
     "NACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=..===.=..===..",
    "data": [
     "ctrl",
     "none",
     "ctrl",
     "none",
     "ctrl",
     "none",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "==..==..=..===.",
    "data": [
     "START",
     "ADDR",
     "STOP",
     "START",
     "ADDR",
     "STOP",
     "RESP",
     "HALT"
    ]
   },
   {
    "name": "retries left",
    "wave": "=....=.........",
    "data": [
     "1",
     "0"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "o_resp_valid",
    "wave": "0...........10."
   },
   {
    "name": "err field",
    "wave": "x...........=x.",
    "data": [
     "0x1"
    ]
   }
  ],
  [
   "Status",
   {
    "name": "halted",
    "wave": "0............1."
   }
  ]
 ],
 "head": {
  "text": "WF-005: address not acknowledged, one retry, then an error"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. retry_nack = 1."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-006: data byte not acknowledged](figures/i2c_wf_data_nack.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.==.==.===...",
    "data": [
     "ACK",
     "D0",
     "ACK",
     "D1",
     "ACK",
     "D2",
     "NACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "==.==.==.===...",
    "data": [
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "none",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "==........==.=.",
    "data": [
     "ADDR",
     "WRITE",
     "STOP",
     "RESP",
     "HALT"
    ]
   },
   {
    "name": "moved bytes",
    "wave": "=...=..=.......",
    "data": [
     "0",
     "1",
     "2"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "o_resp_valid",
    "wave": "0..........1.0."
   },
   {
    "name": "err, count",
    "wave": "x..........=.x.",
    "data": [
     "0x2, 2"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-006: data byte not acknowledged"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. Two of five bytes were taken by the target."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-007: a target stretches SCL after the acknowledge](figures/i2c_wf_stretch.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=...=.......=.=...",
    "data": [
     "ACK",
     "target holds SCL low",
     "bit 7",
     "bit 6"
    ]
   },
   {
    "name": "SCL",
    "wave": "0.1.0.......1.0.1."
   },
   {
    "name": "SDA",
    "wave": "0..........1..0..."
   }
  ],
  [
   "This controller",
   {
    "name": "w_ctrl_scl",
    "wave": "0.1.0.1.......0.1."
   }
  ],
  [
   "Target",
   {
    "name": "SCL request",
    "wave": "1...0.......1....."
   }
  ],
  [
   "This controller",
   {
    "name": "bit engine",
    "wave": "=.=.=.=.....=.=.=.",
    "data": [
     "LOWB",
     "HIGH",
     "LOWA",
     "RISE",
     "HIGH",
     "LOWA",
     "HIGH"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-007: a target stretches SCL after the acknowledge"
 },
 "foot": {
  "text": "One cell is about a quarter of an SCL period."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-008: arbitration lost in the address, then a retry](figures/i2c_wf_arb_lost.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=.=.=.=.|=.=.=.",
    "data": [
     "S",
     "bit = 1",
     "bit = 0",
     "1 against 0",
     "lost",
     "P",
     "bus free time",
     "S, retry"
    ]
   },
   {
    "name": "SCL",
    "wave": "1.01010101|......"
   },
   {
    "name": "SDA",
    "wave": "101.0.....|.1...0"
   }
  ],
  [
   "This controller",
   {
    "name": "w_ctrl_sda",
    "wave": "101.0.1...|.....0"
   }
  ],
  [
   "Other controller",
   {
    "name": "its SDA",
    "wave": "101.0.....|.1...."
   }
  ],
  [
   "This controller",
   {
    "name": "bit engine",
    "wave": "=========.|....==",
    "data": [
     "FREE",
     "STAH",
     "LOWA",
     "HIGH",
     "LOWA",
     "HIGH",
     "LOWA",
     "HIGH",
     "BUF",
     "FREE",
     "STAH"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "arb_lost event",
    "wave": "0.......10|......"
   }
  ]
 ],
 "head": {
  "text": "WF-008: arbitration lost in the address, then a retry"
 },
 "foot": {
  "text": "One cell is half an SCL period. // marks the frame of the other controller."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-009: transmit queue empty, then receive queue full](figures/i2c_wf_queue_wait.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "=.=..=.|=.=..=.",
    "data": [
     "write D3, ACK",
     "wait",
     "D4, ACK",
     "read D7, ACK",
     "wait",
     "D8, ACK"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=.=..=.|=.=..=.",
    "data": [
     "ctrl, tgt",
     "none",
     "ctrl, tgt",
     "tgt, ctrl",
     "none",
     "tgt, ctrl"
    ]
   },
   {
    "name": "SCL held low",
    "wave": "0.1..0.|..1..0."
   }
  ],
  [
   "Transmit queue",
   {
    "name": "i_tx_valid",
    "wave": "0...10.|......."
   },
   {
    "name": "o_tx_ready",
    "wave": "0...10.|......."
   }
  ],
  [
   "Receive queue",
   {
    "name": "o_rx_valid",
    "wave": "0......|..1..0."
   },
   {
    "name": "i_rx_ready",
    "wave": "1......|0...1.."
   }
  ],
  [
   "Timer",
   {
    "name": "extend sum",
    "wave": "=.=..=.|..=..=.",
    "data": [
     "0",
     "counts",
     "0",
     "counts",
     "0"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-009: transmit queue empty, then receive queue full"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. The controller holds SCL low until the queue is ready."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-010: SCL held low for longer than the limit](figures/i2c_wf_low_timeout.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=...=..|=...=.",
    "data": [
     "data",
     "SCL stuck low",
     "limit reached",
     "line released"
    ]
   },
   {
    "name": "SCL",
    "wave": "0.1.0..|....1."
   },
   {
    "name": "SDA",
    "wave": "0......|.1...."
   }
  ],
  [
   "This controller",
   {
    "name": "o_pad_sda_oe",
    "wave": "1......|.0...."
   }
  ],
  [
   "Timer",
   {
    "name": "low timer",
    "wave": "=...=..|=...=.",
    "data": [
     "0",
     "counts us",
     "30000",
     "0"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "=......|.==...",
    "data": [
     "WRITE",
     "RESP",
     "HALT"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "err field",
    "wave": "x......|..=.x.",
    "data": [
     "0x5"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "low_to event",
    "wave": "0......|10...."
   }
  ]
 ],
 "head": {
  "text": "WF-010: SCL held low for longer than the limit"
 },
 "foot": {
  "text": "Times are not to scale. The IP releases both lines and cannot send a STOP while SCL is low."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-011: bus recovery with up to nine clock pulses](figures/i2c_wf_recovery.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=.....|=..=...=.",
    "data": [
     "SDA stuck low",
     "pulses",
     "released",
     "STOP",
     "free"
    ]
   },
   {
    "name": "SCL",
    "wave": "1.010101|0.10.1..."
   },
   {
    "name": "SDA",
    "wave": "0.......|.1..0.1.."
   }
  ],
  [
   "This controller",
   {
    "name": "w_ctrl_sda",
    "wave": "1.......|....0.1.."
   }
  ],
  [
   "Counter",
   {
    "name": "pulse",
    "wave": "=.=.=.=.|=........",
    "data": [
     "0",
     "1",
     "2",
     "3",
     "7"
    ]
   }
  ],
  [
   "Register",
   {
    "name": "recover",
    "wave": "01......|.......0."
   }
  ],
  [
   "Interrupt",
   {
    "name": "rec_done event",
    "wave": "0.......|.......1."
   }
  ]
 ],
 "head": {
  "text": "WF-011: bus recovery with up to nine clock pulses"
 },
 "foot": {
  "text": "One cell is half an SCL period. The target releases SDA after the pulse in which its byte ends."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-012: change to High-speed mode](figures/i2c_wf_hs_entry.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "===.===.==.===.",
    "data": [
     "free",
     "S",
     "0000 1001",
     "NACK",
     "Sr",
     "0x48 W",
     "ACK",
     "D0",
     "ACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "==..==..==.===.",
    "data": [
     "none",
     "ctrl",
     "none",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Timing",
   {
    "name": "SCL timing",
    "wave": "=....=.......=.",
    "data": [
     "Fm",
     "Hs",
     "Fm"
    ]
   }
  ],
  [
   "Pads",
   {
    "name": "o_pad_scl_cs_en",
    "wave": "0.....1.....0.."
   },
   {
    "name": "o_pad_drv_sel",
    "wave": "=....=.......=.",
    "data": [
     "0x0",
     "0x2",
     "0x0"
    ]
   },
   {
    "name": "o_pad_flt_sel",
    "wave": "=....=.......=.",
    "data": [
     "0x0",
     "0x1",
     "0x0"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-012: change to High-speed mode"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. No device acknowledges the controller code. The short off times of the current source after Sr and ACK are not drawn."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-013: Ultra Fast-mode write with push-pull lines](figures/i2c_wf_ufm_write.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=.=.=.|=.=.=.=.|=..",
    "data": [
     "S",
     "A6",
     "A5",
     "A4",
     "W",
     "ninth bit",
     "D7",
     "D6",
     "P"
    ]
   },
   {
    "name": "SCL",
    "wave": "1.010101|01010101|01."
   },
   {
    "name": "SDA",
    "wave": "101.0.1.|0.1...0.|..1"
   }
  ],
  [
   "Pads",
   {
    "name": "o_pad_sda_oe",
    "wave": "1.......|........|..."
   },
   {
    "name": "o_pad_scl_oe",
    "wave": "1.......|........|..."
   },
   {
    "name": "o_pad_drv_sel",
    "wave": "=.......|........|...",
    "data": [
     "0x3"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-013: Ultra Fast-mode write with push-pull lines"
 },
 "foot": {
  "text": "One cell is half an SCL period, 100 ns at 5 MHz. The ninth bit is always 1 and is not checked."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-014: SMBus Write Byte with checksum](figures/i2c_wf_smbus_pec_write.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.==.==.==.===.",
    "data": [
     "S",
     "0x58 W",
     "ACK",
     "code",
     "ACK",
     "data",
     "ACK",
     "PEC",
     "ACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=..==.==.==.===.",
    "data": [
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "==..=.....=..===",
    "data": [
     "START",
     "ADDR",
     "WRITE",
     "PEC",
     "STOP",
     "RESP",
     "IDLE"
    ]
   }
  ],
  [
   "Checksum",
   {
    "name": "checksum over",
    "wave": "==..=..=..=...=.",
    "data": [
     "cleared",
     "address",
     "2 bytes",
     "3 bytes",
     "sent",
     "idle"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "o_resp_valid",
    "wave": "0.............10"
   }
  ]
 ],
 "head": {
  "text": "WF-014: SMBus Write Byte with checksum"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. len = 2, pec = 1. Software writes only the command code and the data."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-015: SMBus read with a wrong checksum](figures/i2c_wf_pec_error.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.==.==.===..",
    "data": [
     "Sr",
     "0x58 R",
     "ACK",
     "data",
     "ACK",
     "PEC",
     "NACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=..=..==.===..",
    "data": [
     "ctrl",
     "tgt",
     "ctrl",
     "tgt",
     "none",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Checksum",
   {
    "name": "calculated",
    "wave": "=.....=.......",
    "data": [
     "runs",
     "0x3C"
    ]
   },
   {
    "name": "received",
    "wave": "x........=....",
    "data": [
     "0x3D"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "o_resp_valid",
    "wave": "0..........10."
   },
   {
    "name": "err field",
    "wave": "x..........=x.",
    "data": [
     "0x4"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "resp_err event",
    "wave": "0..........10."
   }
  ]
 ],
 "head": {
  "text": "WF-015: SMBus read with a wrong checksum"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. The data bytes stay in the receive queue; software discards them."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-016: SMBus alert and alert response, both sides](figures/i2c_wf_alert.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "=....==.==.===.",
    "data": [
     "free",
     "S",
     "0x0C R",
     "ACK",
     "own address",
     "NACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=....=..=..===.",
    "data": [
     "none",
     "ctrl",
     "tgt",
     "none",
     "ctrl",
     "none"
    ]
   }
  ],
  [
   "Alert line",
   {
    "name": "i_pad_alert_n",
    "wave": "1.0..........1."
   }
  ],
  [
   "Controller",
   {
    "name": "alert event",
    "wave": "0..10.........."
   }
  ],
  [
   "Target",
   {
    "name": "alert req",
    "wave": "01..........0.."
   },
   {
    "name": "o_pad_alert_oe",
    "wave": "0.1..........0."
   },
   {
    "name": "t_alert_ok event",
    "wave": "0...........10."
   }
  ]
 ],
 "head": {
  "text": "WF-016: SMBus alert and alert response, both sides"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. Software queues the read of address 0x0C after the interrupt."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-017: host notify received at the address 0x08](figures/i2c_wf_host_notify.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.==.==.==.===.",
    "data": [
     "S",
     "0x08 W",
     "ACK",
     "address",
     "ACK",
     "low byte",
     "ACK",
     "high byte",
     "ACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=..==.==.==.===.",
    "data": [
     "other",
     "this",
     "other",
     "this",
     "other",
     "this",
     "other",
     "this",
     "other",
     "none"
    ]
   }
  ],
  [
   "Target",
   {
    "name": "queue entry",
    "wave": "x..=x.=x.=x.=x=x",
    "data": [
     "START",
     "data",
     "data",
     "data",
     "STOP"
    ]
   },
   {
    "name": "o_t_rx_valid",
    "wave": "0..10.10.10.1010"
   }
  ],
  [
   "Interrupt",
   {
    "name": "t_host_ntf event",
    "wave": "0.............10"
   }
  ]
 ],
 "head": {
  "text": "WF-017: host notify received at the address 0x08"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. Each byte and each bus event makes one entry in the target receive queue."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-018: target receives a write to one of its addresses](figures/i2c_wf_tgt_receive.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "==.==.==.===.",
    "data": [
     "S",
     "own addr W",
     "ACK",
     "D0",
     "ACK",
     "D1",
     "ACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=..==.==.===.",
    "data": [
     "other",
     "this",
     "other",
     "this",
     "other",
     "this",
     "other",
     "none"
    ]
   }
  ],
  [
   "Target",
   {
    "name": "target engine",
    "wave": "=..==.==.===.",
    "data": [
     "ADDR",
     "AACK",
     "RX",
     "RACK",
     "RX",
     "RACK",
     "RX",
     "IDLE"
    ]
   },
   {
    "name": "w_tgt_sda",
    "wave": "1..01.01.01.."
   },
   {
    "name": "o_t_rx_valid",
    "wave": "0..10.10.1010"
   }
  ],
  [
   "Interrupt",
   {
    "name": "t_match event",
    "wave": "0..10........"
   },
   {
    "name": "t_stop event",
    "wave": "0..........10"
   }
  ]
 ],
 "head": {
  "text": "WF-018: target receives a write to one of its addresses"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-019: target sends data and waits for software](figures/i2c_wf_tgt_transmit.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "=.==...=.===.===",
    "data": [
     "own addr R",
     "ACK",
     "wait",
     "D0",
     "ACK",
     "load",
     "D1",
     "NACK",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=.==...=.===.===",
    "data": [
     "other",
     "this",
     "none",
     "this",
     "other",
     "none",
     "this",
     "none",
     "other",
     "none"
    ]
   },
   {
    "name": "SCL held low",
    "wave": "0..1...0........"
   }
  ],
  [
   "Target",
   {
    "name": "target engine",
    "wave": "=.==...=.===.===",
    "data": [
     "ADDR",
     "AACK",
     "LOAD",
     "TX",
     "CACK",
     "LOAD",
     "TX",
     "CACK",
     "IGN",
     "IDLE"
    ]
   }
  ],
  [
   "Queue",
   {
    "name": "i_t_tx_valid",
    "wave": "0.....1....0...."
   },
   {
    "name": "o_t_tx_ready",
    "wave": "0.....10..10...."
   }
  ],
  [
   "Interrupt",
   {
    "name": "t_tx_wait event",
    "wave": "0..10..........."
   }
  ]
 ],
 "head": {
  "text": "WF-019: target sends data and waits for software"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. The transmit queue is empty when the read arrives."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-020: software decides about each received byte](figures/i2c_wf_byte_ack.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=....=..=.|=...=..=",
    "data": [
     "bit 0",
     "wait for software",
     "ACK",
     "next byte",
     "wait for software",
     "NACK",
     "ignored"
    ]
   },
   {
    "name": "SCL",
    "wave": "010......101|0.....10"
   },
   {
    "name": "SDA",
    "wave": "1......0..1.|........"
   }
  ],
  [
   "Target",
   {
    "name": "w_tgt_scl",
    "wave": "1.0......1..|0.....1."
   },
   {
    "name": "w_tgt_sda",
    "wave": "1......0..1.|........"
   }
  ],
  [
   "Interrupt",
   {
    "name": "t_ack_req event",
    "wave": "0.10........|10......"
   }
  ],
  [
   "Register",
   {
    "name": "go",
    "wave": "0.....1.0...|...1.0.."
   },
   {
    "name": "ack_val",
    "wave": "=...........|.=......",
    "data": [
     "1",
     "0"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-020: software decides about each received byte"
 },
 "foot": {
  "text": "One cell is about half an SCL period; the wait depends on software. ack_byte = 1."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-021: two devices answer Get UDID; this device loses](figures/i2c_wf_arp_collision.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=.=.=.=.=.|=..=",
    "data": [
     "bit 7",
     "bit 6",
     "1 against 0",
     "bit 4",
     "bit 3",
     "bit 2",
     "P",
     "free"
    ]
   },
   {
    "name": "SCL",
    "wave": "010101010101|01.."
   },
   {
    "name": "SDA",
    "wave": "0.1.0.1.0.1.|0.1."
   }
  ],
  [
   "This device",
   {
    "name": "w_tgt_sda",
    "wave": "0.1.........|...."
   }
  ],
  [
   "Other device",
   {
    "name": "its SDA",
    "wave": "0.1.0.1.0...|..1."
   }
  ],
  [
   "This device",
   {
    "name": "target engine",
    "wave": "=.....=.....|...=",
    "data": [
     "TX",
     "IGN",
     "IDLE"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "t_arb event",
    "wave": "0.....10....|...."
   }
  ],
  [
   "Queue",
   {
    "name": "queue emptied",
    "wave": "0.....10....|...."
   }
  ]
 ],
 "head": {
  "text": "WF-021: two devices answer Get UDID; this device loses"
 },
 "foot": {
  "text": "One cell is half an SCL period. Both devices send the same bits up to bit 5."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-022: wake-up on an own address without the core clock](figures/i2c_wf_wake.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "===.|=.=.......=.=.",
    "data": [
     "free",
     "S",
     "A6",
     "W",
     "SCL held low",
     "ACK",
     "D7"
    ]
   },
   {
    "name": "SCL",
    "wave": "1.01|010........101"
   },
   {
    "name": "SDA",
    "wave": "101.|0...........1."
   }
  ],
  [
   "Detector",
   {
    "name": "detector",
    "wave": "=.=.|..=......=....",
    "data": [
     "SRCH",
     "BITS",
     "HOLD",
     "SRCH"
    ]
   },
   {
    "name": "o_wake_scl_low",
    "wave": "0...|..1......0...."
   }
  ],
  [
   "SoC",
   {
    "name": "o_wake_req",
    "wave": "0...|..1......0...."
   },
   {
    "name": "core clock",
    "wave": "=...|...=..=.......",
    "data": [
     "off",
     "starting",
     "on"
    ]
   }
  ],
  [
   "Core side",
   {
    "name": "handover",
    "wave": "=...|.......=.==...",
    "data": [
     "ON",
     "TAKE",
     "REL",
     "OFF"
    ]
   },
   {
    "name": "w_tgt_scl",
    "wave": "1...|........0..1.."
   }
  ]
 ],
 "head": {
  "text": "WF-022: wake-up on an own address without the core clock"
 },
 "foot": {
  "text": "One cell is about half an SCL period. The core clock returns while SCL is held low."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-023: APB write, then a write with an address parity error](figures/i2c_wf_apb_parity.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_apb",
    "wave": "p...|........"
   }
  ],
  [
   "APB",
   {
    "name": "i_apb_psel",
    "wave": "01..|.0.1.0.."
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.|.0..10.."
   },
   {
    "name": "i_apb_paddr",
    "wave": "x=..|.x.=.x..",
    "data": [
     "A0",
     "A1"
    ]
   },
   {
    "name": "i_apb_paddrchk",
    "wave": "x=..|.x.=.x..",
    "data": [
     "good",
     "bad"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0...|10..10.."
   },
   {
    "name": "o_apb_pslverr",
    "wave": "0...|....10.."
   }
  ],
  [
   "Inside",
   {
    "name": "w_apb_psel",
    "wave": "01..|.0......"
   },
   {
    "name": "s_apb_par event",
    "wave": "0...|.....10."
   }
  ]
 ],
 "head": {
  "text": "WF-023: APB write, then a write with an address parity error"
 },
 "foot": {
  "text": "One cell is one APB clock cycle. The wait time of the first access depends on the clock ratio."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-024: DMA fills the transmit queue](figures/i2c_wf_dma.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p...|..|......"
   }
  ],
  [
   "Queue",
   {
    "name": "fill level",
    "wave": "==..|.=|.=....",
    "data": [
     "8",
     "7",
     "8",
     "15"
    ]
   }
  ],
  [
   "DMA",
   {
    "name": "o_dma_tx_req",
    "wave": "0.1.|..|...0.."
   },
   {
    "name": "i_dma_tx_ack",
    "wave": "0...|..|..10.."
   }
  ],
  [
   "APB",
   {
    "name": "write to i2c_tx",
    "wave": "0...|10|10...."
   }
  ]
 ],
 "head": {
  "text": "WF-024: DMA fills the transmit queue"
 },
 "foot": {
  "text": "One cell is one core clock cycle; // marks left-out time. Threshold 8 words, burst of 8 words."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-025: parity error of a transmit word](figures/i2c_wf_queue_parity.svg)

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
    "name": "i_tx_valid",
    "wave": "0.1.0..|..."
   },
   {
    "name": "parity check",
    "wave": "x.=.x..|...",
    "data": [
     "wrong"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "=...=.=|==.",
    "data": [
     "WRITE",
     "PEC",
     "STOP",
     "RESP",
     "HALT"
    ]
   }
  ],
  [
   "Queue",
   {
    "name": "o_resp_valid",
    "wave": "0......|10."
   },
   {
    "name": "err field",
    "wave": "x......|=x.",
    "data": [
     "0xB"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "s_que_par raw bit",
    "wave": "0...1..|..."
   },
   {
    "name": "o_int_safe",
    "wave": "0.....1|..."
   }
  ]
 ],
 "head": {
  "text": "WF-025: parity error of a transmit word"
 },
 "foot": {
  "text": "One cell is one core clock cycle; // marks left-out time. The word is not sent."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-026: self-test in loopback](figures/i2c_wf_loopback.svg)

```wavedrom
{
 "signal": [
  [
   "Pads",
   {
    "name": "SCL pin",
    "wave": "1..........."
   },
   {
    "name": "SDA pin",
    "wave": "1..........."
   },
   {
    "name": "both oe outputs",
    "wave": "0..........."
   }
  ],
  [
   "Inside",
   {
    "name": "inner frame",
    "wave": "===.==.===..",
    "data": [
     "free",
     "S",
     "own addr W",
     "ACK",
     "D0",
     "ACK",
     "P",
     "free"
    ]
   }
  ],
  [
   "Controller",
   {
    "name": "command engine",
    "wave": "===..=..===.",
    "data": [
     "IDLE",
     "START",
     "ADDR",
     "WRITE",
     "STOP",
     "RESP",
     "IDLE"
    ]
   }
  ],
  [
   "Target",
   {
    "name": "target engine",
    "wave": "=.=.==.===..",
    "data": [
     "IDLE",
     "ADDR",
     "AACK",
     "RX",
     "RACK",
     "RX",
     "IDLE"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "o_resp_valid",
    "wave": "0........10."
   },
   {
    "name": "o_t_rx_valid",
    "wave": "0...10.1010."
   }
  ]
 ],
 "head": {
  "text": "WF-026: self-test in loopback"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. The pads stay released; the frame runs only inside the IP."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-027: corner: arbitration lost in the acknowledge bit of a read](figures/i2c_wf_arb_lost_ack.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=.=.=...|=..",
    "data": [
     "D1 bit 0",
     "1 against 0",
     "lost",
     "other frame",
     "P"
    ]
   },
   {
    "name": "SCL",
    "wave": "0101010101|01."
   },
   {
    "name": "SDA",
    "wave": "1.0.1.0.1.|0.1"
   }
  ],
  [
   "This controller",
   {
    "name": "w_ctrl_sda",
    "wave": "1.........|..."
   }
  ],
  [
   "Other controller",
   {
    "name": "its SDA",
    "wave": "1.0.1.....|0.1"
   }
  ],
  [
   "This controller",
   {
    "name": "command engine",
    "wave": "=...==....|...",
    "data": [
     "READ",
     "RESP",
     "HALT"
    ]
   },
   {
    "name": "count, err",
    "wave": "x...=x....|...",
    "data": [
     "2, 0x3"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "arb_lost event",
    "wave": "0...10....|..."
   }
  ]
 ],
 "head": {
  "text": "WF-027: corner: arbitration lost in the acknowledge bit of a read"
 },
 "foot": {
  "text": "One cell is half an SCL period. This controller ends its read; the other one goes on."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-028: corner: SCL is held low during a bus recovery](figures/i2c_wf_recovery_timeout.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=...=...|=.=.",
    "data": [
     "SDA stuck low",
     "pulses",
     "a device holds SCL",
     "limit reached",
     "lines released"
    ]
   },
   {
    "name": "SCL",
    "wave": "1.01010...|...."
   },
   {
    "name": "SDA",
    "wave": "0.........|...."
   }
  ],
  [
   "This controller",
   {
    "name": "w_ctrl_scl",
    "wave": "1.010101..|...."
   }
  ],
  [
   "Counter",
   {
    "name": "pulse",
    "wave": "=.=.=.=...|....",
    "data": [
     "0",
     "1",
     "2",
     "3"
    ]
   }
  ],
  [
   "Timer",
   {
    "name": "low timer",
    "wave": "=......=..|=...",
    "data": [
     "0",
     "counts us",
     "30000"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "=.........|..=.",
    "data": [
     "RECOV",
     "HALT"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "low_to event",
    "wave": "0.........|1.0."
   },
   {
    "name": "rec_fail event",
    "wave": "0.........|1.0."
   }
  ]
 ],
 "head": {
  "text": "WF-028: corner: SCL is held low during a bus recovery"
 },
 "foot": {
  "text": "Times are not to scale. The recovery ends without a STOP and the engine halts."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-029: corner: a STOP instead of the last address bit](figures/i2c_wf_wake_stop.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "phase",
    "wave": "=.=.|=.=..===..",
    "data": [
     "S",
     "A6",
     "A0",
     "P",
     "free",
     "next S",
     "A6"
    ]
   },
   {
    "name": "SCL",
    "wave": "1.01|0101...0.1"
   },
   {
    "name": "SDA",
    "wave": "101.|0...1.0.1."
   }
  ],
  [
   "Detector",
   {
    "name": "detector",
    "wave": "=.=.|..........",
    "data": [
     "SRCH",
     "BITS"
    ]
   },
   {
    "name": "bits",
    "wave": "=..=|==.=...=.=",
    "data": [
     "0",
     "1",
     "6",
     "7",
     "8",
     "0",
     "1"
    ]
   },
   {
    "name": "o_wake_scl_low",
    "wave": "0...|.........."
   }
  ],
  [
   "SoC",
   {
    "name": "o_wake_req",
    "wave": "0...|.........."
   },
   {
    "name": "core clock",
    "wave": "=...|..........",
    "data": [
     "off"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-029: corner: a STOP instead of the last address bit"
 },
 "foot": {
  "text": "One cell is about half an SCL period. The rising edge of the STOP counts as bit 8, but the START seen before the next falling edge clears the count, so no address is compared."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-030: corner: a START arrives while the detector is armed](figures/i2c_wf_arm_race.svg)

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
   "Bus",
   {
    "name": "w_sda_flt",
    "wave": "1...0....."
   },
   {
    "name": "i_bus_busy",
    "wave": "0....1...."
   }
  ],
  [
   "Register",
   {
    "name": "arm",
    "wave": "0.1...0..."
   },
   {
    "name": "wake_sts",
    "wave": "=.........",
    "data": [
     "0x0"
    ]
   }
  ],
  [
   "Core side",
   {
    "name": "handover",
    "wave": "=..=..=...",
    "data": [
     "OFF",
     "ARM",
     "OFF"
    ]
   },
   {
    "name": "o_clk_core_idle",
    "wave": "0........."
   },
   {
    "name": "target engine",
    "wave": "=....=....",
    "data": [
     "IDLE",
     "ADDR"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-030: corner: a START arrives while the detector is armed"
 },
 "foot": {
  "text": "One cell is one core clock cycle; // marks left-out time. The core clock engine keeps the frame and the clock must stay on."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-031: corner: abort while the controller waits for write data](figures/i2c_wf_abort_wait.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "=.=..==....",
    "data": [
     "D0, ACK",
     "wait",
     "P",
     "free"
    ]
   },
   {
    "name": "SDA driver",
    "wave": "=.=..==....",
    "data": [
     "ctrl, tgt",
     "none",
     "ctrl",
     "none"
    ]
   },
   {
    "name": "SCL held low",
    "wave": "0.1..0....."
   }
  ],
  [
   "Queue",
   {
    "name": "i_tx_valid",
    "wave": "0.........."
   }
  ],
  [
   "Register",
   {
    "name": "abort",
    "wave": "0...1...0.."
   }
  ],
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "=....==.=..",
    "data": [
     "WRITE",
     "STOP",
     "RESP",
     "HALT"
    ]
   }
  ],
  [
   "Queues",
   {
    "name": "err, count",
    "wave": "x.....=.x..",
    "data": [
     "0x9, 1"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "abort_done event",
    "wave": "0.......10."
   }
  ]
 ],
 "head": {
  "text": "WF-031: corner: abort while the controller waits for write data"
 },
 "foot": {
  "text": "One cell is one byte or one bus event, not a fixed time. The abort ends the wait; the response counts the bytes that were sent."
 },
 "config": {
  "hscale": 1
 }
}
```

![WF-032: APB write with the right code](figures/i2c_wf_sfty_bus_wr.svg)

```wavedrom
{
 "signal": [
  [
   "APB",
   {
    "name": "i_apb_psel",
    "wave": "01..........0"
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.........0"
   },
   {
    "name": "o_apb_pready",
    "wave": "0..........10"
   },
   {
    "name": "o_apb_pslverr",
    "wave": "0............"
   },
   {
    "name": "i_apb_pcode",
    "wave": "x=..........x",
    "data": [
     "right"
    ]
   }
  ],
  [
   "m_i2c_sfty_bus",
   {
    "name": "state",
    "wave": "=...======...",
    "data": [
     "IDLE",
     "CHECK",
     "SETUP",
     "ACCESS",
     "CODE",
     "RESP",
     "IDLE"
    ]
   }
  ],
  [
   "Register block",
   {
    "name": "o_csr_psel",
    "wave": "0....1.0....."
   },
   {
    "name": "register",
    "wave": "=......=.....",
    "data": [
     "old",
     "new"
    ]
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_bus_edc",
    "wave": "0............"
   }
  ]
 ],
 "head": {
  "text": "WF-032: APB write with the right code"
 },
 "foot": {
  "text": "Cells show the order of events. The two clocks are asynchronous, so the number of cells between APB and state is not exact."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-033: the wrong code is refused before the register block](figures/i2c_wf_sfty_bus_bad.svg)

```wavedrom
{
 "signal": [
  [
   "APB",
   {
    "name": "i_apb_psel",
    "wave": "01........0"
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.......0"
   },
   {
    "name": "o_apb_pready",
    "wave": "0........10"
   },
   {
    "name": "o_apb_pslverr",
    "wave": "0........10"
   },
   {
    "name": "i_apb_pcode",
    "wave": "x=........x",
    "data": [
     "wrong"
    ]
   }
  ],
  [
   "m_i2c_sfty_bus",
   {
    "name": "state",
    "wave": "=...===....",
    "data": [
     "IDLE",
     "CHECK",
     "RESP",
     "IDLE"
    ]
   }
  ],
  [
   "Register block",
   {
    "name": "o_csr_psel",
    "wave": "0.........."
   },
   {
    "name": "register",
    "wave": "=..........",
    "data": [
     "old"
    ]
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_bus_edc",
    "wave": "0.....1...."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0.......1.."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1.......0.."
   }
  ]
 ],
 "head": {
  "text": "WF-033: the wrong code is refused before the register block"
 },
 "foot": {
  "text": "Cells show the order of events. The two clocks are asynchronous, so the number of cells between APB and state is not exact. The event sets the alarm bit one cycle later."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-034: APB read; the code comes from the second read path](figures/i2c_wf_sfty_bus_rd.svg)

```wavedrom
{
 "signal": [
  [
   "APB",
   {
    "name": "i_apb_psel",
    "wave": "01..........0"
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.........0"
   },
   {
    "name": "o_apb_pready",
    "wave": "0..........10"
   },
   {
    "name": "o_apb_pslverr",
    "wave": "0............"
   },
   {
    "name": "o_apb_prdata",
    "wave": "=..........==",
    "data": [
     "0x0",
     "D",
     "0x0"
    ]
   },
   {
    "name": "o_apb_prcode",
    "wave": "=..........==",
    "data": [
     "0x00",
     "CRC(D)",
     "0x00"
    ]
   }
  ],
  [
   "m_i2c_sfty_bus",
   {
    "name": "state",
    "wave": "=...======...",
    "data": [
     "IDLE",
     "CHECK",
     "SETUP",
     "ACCESS",
     "CODE",
     "RESP",
     "IDLE"
    ]
   }
  ],
  [
   "Register block",
   {
    "name": "o_csr_psel",
    "wave": "0....1.0....."
   },
   {
    "name": "i_csr_prdata",
    "wave": "x.....=x.....",
    "data": [
     "D"
    ]
   }
  ],
  [
   "Second read path",
   {
    "name": "second word",
    "wave": "x......=.....",
    "data": [
     "D"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-034: APB read; the code comes from the second read path"
 },
 "foot": {
  "text": "Cells show the order of events. The two clocks are asynchronous, so the number of cells between APB and state is not exact."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-035: a transmit word with a wrong queue CRC](figures/i2c_wf_sfty_que_crc.svg)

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
   "Queue",
   {
    "name": "i_tx_valid",
    "wave": "01....0..."
   },
   {
    "name": "word",
    "wave": "x=....x...",
    "data": [
     "D1"
    ]
   },
   {
    "name": "CRC",
    "wave": "x=....x...",
    "data": [
     "wrong"
    ]
   }
  ],
  [
   "Engine",
   {
    "name": "check",
    "wave": "x.=.......",
    "data": [
     "error"
    ]
   },
   {
    "name": "command engine",
    "wave": "=..=...==.",
    "data": [
     "WRITE",
     "STOP",
     "RESP",
     "HALT"
    ]
   }
  ],
  [
   "Response",
   {
    "name": "err",
    "wave": "x......=x.",
    "data": [
     "0xB"
    ]
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_que_crc",
    "wave": "0..1......"
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0....1...."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1....0...."
   }
  ]
 ],
 "head": {
  "text": "WF-035: a transmit word with a wrong queue CRC"
 },
 "foot": {
  "text": "One cell is one core cycle at the check; the STOP takes several SCL periods. The word is not sent."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-036: a fault in the main copy changes an output](figures/i2c_wf_sfty_dcls.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p............."
   }
  ],
  [
   "Reset",
   {
    "name": "w_rst_n_core",
    "wave": "1..........0.1"
   }
  ],
  [
   "Bit engine",
   {
    "name": "main output",
    "wave": "==.........=..",
    "data": [
     "A",
     "fault",
     "A"
    ]
   },
   {
    "name": "main, 2 late",
    "wave": "=..=.......=..",
    "data": [
     "A",
     "fault",
     "A"
    ]
   },
   {
    "name": "second copy",
    "wave": "=.............",
    "data": [
     "A"
    ]
   },
   {
    "name": "difference",
    "wave": "0...1......0.."
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_dcls_eng",
    "wave": "0.....1....0.."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0.......1..0.."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1.......0..1.."
   }
  ],
  [
   "Pads",
   {
    "name": "o_pad_sda_oe",
    "wave": "1.......0....."
   }
  ]
 ],
 "head": {
  "text": "WF-036: a fault in the main copy changes an output"
 },
 "foot": {
  "text": "The core reset ends the difference. A write to the alarm bit alone sets it again, because the copies stay different."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-037: the command watchdog ends a command that does not finish](figures/i2c_wf_sfty_wdt.svg)

```wavedrom
{
 "signal": [
  [
   "Engine",
   {
    "name": "command engine",
    "wave": "=...==.....",
    "data": [
     "WRITE",
     "RESP",
     "HALT"
    ]
   }
  ],
  [
   "Watchdog",
   {
    "name": "time",
    "wave": "===.....=..",
    "data": [
     "1 ms",
     "...",
     "limit",
     "0 ms"
    ]
   },
   {
    "name": "w_sfty_stop",
    "wave": "0..10......"
   }
  ],
  [
   "Response",
   {
    "name": "err",
    "wave": "x...=x.....",
    "data": [
     "0xC"
    ]
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_wdt",
    "wave": "0...1...0.."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0.....1..0."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1.....0..1."
   }
  ],
  [
   "Pads",
   {
    "name": "o_pad_scl_oe",
    "wave": "1....0....."
   }
  ],
  [
   "Status",
   {
    "name": "safe_state",
    "wave": "0....1...0."
   }
  ]
 ],
 "head": {
  "text": "WF-037: the command watchdog ends a command that does not finish"
 },
 "foot": {
  "text": "Cells are not to scale: the wait is up to 40 ms, the reaction a few core cycles."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-038: unlock and one injection](figures/i2c_wf_sfty_inj.svg)

```wavedrom
{
 "signal": [
  [
   "APB write",
   {
    "name": "access",
    "wave": "=====....==",
    "data": [
     "none",
     "key",
     "none",
     "inj_pad",
     "none",
     "key 0",
     "none"
    ]
   }
  ],
  [
   "Lock",
   {
    "name": "key_open",
    "wave": "0.1.......0"
   }
  ],
  [
   "Injection",
   {
    "name": "inj_pad",
    "wave": "0...10....."
   },
   {
    "name": "inj_armed",
    "wave": "0...10....."
   }
  ],
  [
   "Checker",
   {
    "name": "error made",
    "wave": "0....10...."
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_pad",
    "wave": "0.....1...."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0.......1.."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1.......0.."
   }
  ],
  [
   "Status",
   {
    "name": "inj_ref",
    "wave": "0.........."
   }
  ]
 ],
 "head": {
  "text": "WF-038: unlock and one injection"
 },
 "foot": {
  "text": "The bit reads 0 again after one use; the lock stays open until it is closed."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-039: both rails are set and cleared](figures/i2c_wf_sfty_rails.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p.........."
   }
  ],
  [
   "Checker",
   {
    "name": "event",
    "wave": "010........"
   }
  ],
  [
   "Register",
   {
    "name": "write 1",
    "wave": "0.....10..."
   },
   {
    "name": "i2c_sfty_raw bit",
    "wave": "0.1....0..."
   }
  ],
  [
   "Outputs",
   {
    "name": "o_safety_alarm_p",
    "wave": "0...1....0."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1...0....1."
   }
  ],
  [
   "Status",
   {
    "name": "rail_p, rail_n",
    "wave": "=...=....=.",
    "data": [
     "0, 1",
     "1, 0",
     "0, 1"
    ]
   }
  ]
 ],
 "head": {
  "text": "WF-039: both rails are set and cleared"
 },
 "foot": {
  "text": "The time from the clear to the rails is two core cycles."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-040: corner: two alarms in one cycle](figures/i2c_wf_sfty_two.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p......"
   }
  ],
  [
   "Events",
   {
    "name": "CRC event",
    "wave": "010...."
   },
   {
    "name": "lockstep event",
    "wave": "010...."
   }
  ],
  [
   "Register",
   {
    "name": "alm_que_crc",
    "wave": "0.1...."
   },
   {
    "name": "alm_dcls_eng",
    "wave": "0.1...."
   },
   {
    "name": "que_id",
    "wave": "=.=....",
    "data": [
     "0x0",
     "0x3"
    ]
   },
   {
    "name": "dcls_grp",
    "wave": "=.=....",
    "data": [
     "0x0",
     "0x2"
    ]
   }
  ],
  [
   "Outputs",
   {
    "name": "o_safety_alarm_p",
    "wave": "0...1.."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1...0.."
   }
  ]
 ],
 "head": {
  "text": "WF-040: corner: two alarms in one cycle"
 },
 "foot": {
  "text": "Both bits are kept. The cause fields hold the first cause of their own kind, so neither hides the other."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-041: corner: software clears in the cycle of a new alarm](figures/i2c_wf_sfty_setclr.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p....."
   }
  ],
  [
   "Checker",
   {
    "name": "event",
    "wave": "0.10.."
   }
  ],
  [
   "Register",
   {
    "name": "write 1",
    "wave": "0.10.."
   },
   {
    "name": "i2c_sfty_raw bit",
    "wave": "1....."
   }
  ],
  [
   "Outputs",
   {
    "name": "o_safety_alarm_p",
    "wave": "1....."
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "0....."
   }
  ]
 ],
 "head": {
  "text": "WF-041: corner: software clears in the cycle of a new alarm"
 },
 "foot": {
  "text": "The hardware set wins. The rails do not change, and software finds the bit still 1 when it reads it back."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-042: corner: an injection while a frame runs](figures/i2c_wf_sfty_injbusy.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "=...==......",
    "data": [
     "D3",
     "P",
     "free"
    ]
   },
   {
    "name": "bus busy",
    "wave": "1.....0....."
   }
  ],
  [
   "Lock",
   {
    "name": "key_open",
    "wave": "1..........."
   }
  ],
  [
   "APB write",
   {
    "name": "access",
    "wave": "===....==...",
    "data": [
     "none",
     "inj_pad",
     "none",
     "inj_pad",
     "none"
    ]
   }
  ],
  [
   "Injection",
   {
    "name": "inj_pad",
    "wave": "0.10....10.."
   },
   {
    "name": "inj_armed",
    "wave": "0.......10.."
   }
  ],
  [
   "Status",
   {
    "name": "inj_ref",
    "wave": "0..1....0..."
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_pad",
    "wave": "0.........1."
   }
  ]
 ],
 "head": {
  "text": "WF-042: corner: an injection while a frame runs"
 },
 "foot": {
  "text": "The request is dropped and no error is made. A new request after the STOP is taken."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-043: corner: only one detector finds the address](figures/i2c_wf_sfty_wake.svg)

```wavedrom
{
 "signal": [
  [
   "Bus",
   {
    "name": "frame",
    "wave": "===......",
    "data": [
     "free",
     "address",
     "wait"
    ]
   },
   {
    "name": "SCL held low",
    "wave": "0.1......"
   }
  ],
  [
   "Detectors",
   {
    "name": "hold, first",
    "wave": "0........"
   },
   {
    "name": "hold, second",
    "wave": "0.1......"
   }
  ],
  [
   "Core",
   {
    "name": "o_wake_req",
    "wave": "0.1......"
   },
   {
    "name": "core clock",
    "wave": "=...=....",
    "data": [
     "off",
     "on"
    ]
   },
   {
    "name": "compare",
    "wave": "=....==..",
    "data": [
     "none",
     "differ",
     "none"
    ]
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_wake",
    "wave": "0.....1.."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0.......1"
   },
   {
    "name": "o_safety_alarm_n",
    "wave": "1.......0"
   }
  ]
 ],
 "head": {
  "text": "WF-043: corner: only one detector finds the address"
 },
 "foot": {
  "text": "Either detector holds SCL and asks for the clock, so the wake-up is not lost. The compare starts when the clock runs."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-044: error: a wrong word reaches the transmit queue](figures/i2c_wf_sfty_word.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p........"
   }
  ],
  [
   "m_i2c_sfty_bus",
   {
    "name": "o_wr_take",
    "wave": "010......"
   },
   {
    "name": "held word",
    "wave": "=........",
    "data": [
     "0x44332211"
    ]
   }
  ],
  [
   "Way of the word",
   {
    "name": "register i2c_tx",
    "wave": "=.=......",
    "data": [
     "old",
     "0x44332210"
    ]
   },
   {
    "name": "i_que_wr",
    "wave": "0..10...."
   },
   {
    "name": "i_que_wdata",
    "wave": "=..=.....",
    "data": [
     "old",
     "0x44332210"
    ]
   }
  ],
  [
   "Compare",
   {
    "name": "compare flop",
    "wave": "0...10..."
   },
   {
    "name": "o_ev_edc",
    "wave": "0....10.."
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_bus_edc",
    "wave": "0.....1.."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0.......1"
   }
  ]
 ],
 "head": {
  "text": "WF-044: error: a wrong word reaches the transmit queue"
 },
 "foot": {
  "text": "The register block takes the write in cell 1. The queue gets the word in cell 3, and the alarm bit is set in cell 6."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-045: error: an action bit is set without a write](figures/i2c_wf_sfty_act.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p..........."
   }
  ],
  [
   "m_i2c_sfty_bus",
   {
    "name": "o_wr_take",
    "wave": "010........."
   }
  ],
  [
   "Action bit",
   {
    "name": "abort",
    "wave": "0.1.0.1....."
   },
   {
    "name": "clear of hardware",
    "wave": "0..10......."
   },
   {
    "name": "expected value",
    "wave": "0.1.0..1...."
   }
  ],
  [
   "Compare",
   {
    "name": "compare flop",
    "wave": "0......10..."
   },
   {
    "name": "o_ev_edc",
    "wave": "0.......10.."
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_bus_edc",
    "wave": "0........1.."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0..........1"
   }
  ]
 ],
 "head": {
  "text": "WF-045: error: an action bit is set without a write"
 },
 "foot": {
  "text": "Cells 1 to 4: a right write and its clear, no alarm. Cell 6: the bit goes to 1 without a write. The alarm bit is set in cell 9; the outputs follow 2 cells later."
 },
 "config": {
  "hscale": 2
 }
}
```

![WF-046: error: an interrupt event is not stored](figures/i2c_wf_sfty_irq.svg)

```wavedrom
{
 "signal": [
  [
   "Clock",
   {
    "name": "i_clk_core",
    "wave": "p............."
   }
  ],
  [
   "Interrupt bit",
   {
    "name": "set of hardware",
    "wave": "010....10....."
   },
   {
    "name": "o_wr_take, data 1",
    "wave": "0...10........"
   },
   {
    "name": "raw bit",
    "wave": "0.1..0........"
   },
   {
    "name": "expected value",
    "wave": "0.1..0..10...."
   }
  ],
  [
   "Compare",
   {
    "name": "compare flop",
    "wave": "0........10..."
   },
   {
    "name": "o_ev_edc",
    "wave": "0.........10.."
   }
  ],
  [
   "Alarm",
   {
    "name": "alm_bus_edc",
    "wave": "0..........1.."
   },
   {
    "name": "o_safety_alarm_p",
    "wave": "0............1"
   }
  ]
 ],
 "head": {
  "text": "WF-046: error: an interrupt event is not stored"
 },
 "foot": {
  "text": "Cells 1 to 5: a right event and its clear by software. Cell 7: the register does not store the event."
 }
}
```

| Cycle / event | Input condition | State/action | Output condition |
|---|---|---|---|
| Command written to an empty queue, bus free | `o_reg_wr_en` for `i2c_cmd` | Host 7 cycles, command engine 2, bit engine 2, pad stage 1 (from the waveform of test 1) | SDA enable 12 core cycles after `o_reg_wr_en` |
| SCL pin changes | Both filter samples equal | 2 to 3 cycles of synchronizer, then `fs_flt` or `hs_flt` cycles | Filtered SCL changes; edge pulse 1 cycle later |
| SCL released | SCL seen high | Rise time of the wire, then the filter delay | The high counter starts |
| SCL pulled low by this controller | High counter is 0 | `dat_hd` cycles, then SDA changes; low time counts from the SCL edge | SCL released after `low` cycles if the next bit is ready |
| Next bit comes late | SCL low, no request | The low time grows | `dat_su` cycles between the SDA change and the SCL release |
| Target sends a bit | Falling edge of the filtered SCL | `dat_hd` cycles | SDA pin changes after synchronizer, filter and `dat_hd` |
| Target answers an address | Falling edge of the filtered SCL after the eighth bit | 5 cycles for the decision and the acknowledge, 1 for the pad | SDA pin changes at most 10 cycles plus the filter length after the SCL pin; this sets the lowest core clock of section 7.1 |
| Target must wait | Falling edge after the eighth or ninth bit | SCL is pulled low 2 cycles after the filtered edge | SCL released `dat_su` cycles after SDA is ready |
| Low time-out | Low timer = `low_max` | Next cycle | Both lines released, event set |
| Wake-up | Falling edge of SCL after the eighth bit | SCL held low by the detector without a core clock | Core request follows; the detector is released 4 to 6 cycles later |
| Lockstep difference | An output of the two copies differs | 2 cycles compare, 1 cycle to the latched bit, 2 cycles to the outputs; the wrong output itself is 2 cycles old | Alarm outputs and safe state 7 cycles after the wrong output |
| Watchdog | Limit reached | Next cycle | `w_sfty_stop` and `alm_wdt`; lines released 2 cycles later |
| Wrong queue word | The word at the write stage of a queue differs from the held access | 2 cycles to the write stage, 1 for the compare, 1 for the event, 1 for the alarm bit, 2 to the outputs | `alm_bus_edc` 5 cycles and the alarm outputs 7 cycles after the register block took the write |
| Wrong action or interrupt bit | An action bit or a raw interrupt bit differs from its expected value | 1 cycle for the compare, 1 for the event, 1 for the alarm bit, 2 to the outputs | `alm_bus_edc` 3 cycles and the alarm outputs 5 cycles after the wrong bit |
| Missing write event | A write is taken and the register block reports none | 1 cycle to the stored event, 1 for the event, 1 for the alarm bit, 2 to the outputs | `alm_bus_edc` 3 cycles and the alarm outputs 5 cycles after the write was taken |

The cycles are core clock cycles.

### 10.4 Arbitration, buffering, and throughput

**Bus arbitration.** The controller compares SDA with each bit in which it has released the line. This includes the acknowledge after the last read byte, because another controller may go on with the same read. After a loss the other controller may address this IP: the target engine sees the whole frame, because it always reads the bus on its own.

**Collision of two targets.** A target compares its data in the same way. A device that loses in Get UDID or in an alert response stops at once and releases SDA.

**Queues.** A push and a pop in one cycle are both accepted when the queue is neither full nor empty; the level does not change. A push when full and a pop when empty are blocked, and the event `que_ovf` or `que_unf` is set for an access by software.

| Queue | Full or empty case | Reaction |
|---|---|---|
| Command | Full | The APB write is dropped, `que_ovf` |
| Response | Full | The command engine waits in RESP with a free bus, or with SCL low if the frame is open |
| Transmit | Empty in a transfer | SCL is held low; error 0x6 after `ext_ctrl` |
| Receive | Full in a transfer | SCL is held low before the acknowledge; error 0x6 after `ext_ctrl` |
| Target transmit | Empty in a read | SCL is held low, `t_tx_wait`; or 0xFF is sent with `tx_empty_ff` = 1 |
| Target receive | Full in a write | SCL is held low; or the byte is refused with `rx_full_nack` = 1, `t_ovf` |

In High-speed mode a target may hold SCL low only after the acknowledge bit. The engine then stores the byte first and waits before the next bit.

**Order of commands.** Commands run in the order of the queue. The command that follows a command without STOP is checked before the bus is touched; if it is not legal the frame ends with a STOP.

**Error order.** If several errors come in the same cycle, the response shows the first one of this list: low time-out, extend time-out, arbitration lost, abort, refused, checksum.

**Throughput.** One byte takes 9 SCL periods. A 32-bit word takes 90 us at 400 kHz, 36 us at 1 MHz, 10.6 us at 3.4 MHz and 7.2 us at 5 MHz. With 16 words and a threshold of 8, the DMA controller has at least 57 us to answer at 5 MHz.

### 10.5 Memories and storage

| Storage ID | Kind | Depth × width | Ports | Read latency | Write mask | Reset/init | ECC/parity | Implementation |
|---|---|---|---|---|---|---|---|---|
| MEM-001 | Command queue | PARA_CMD_DEPTH × 36 (44) | 1 write, 1 read | 1 cycle | None | Pointers only | 1 bit per byte | Flops, m_vlsit_sfifo_top |
| MEM-002 | Response queue | PARA_CMD_DEPTH × 36 (44) | 1 write, 1 read | 1 cycle | None | Pointers only | 1 bit per byte | Flops, m_vlsit_sfifo_top |
| MEM-003 | Transmit queue | PARA_DATA_DEPTH × 36 (44) | 1 write, 1 read | 1 cycle | None | Pointers only | 1 bit per byte | Flops, m_vlsit_sfifo_top |
| MEM-004 | Receive queue | PARA_DATA_DEPTH × 36 (44) | 1 write, 1 read | 1 cycle | None | Pointers only | 1 bit per byte | Flops, m_vlsit_sfifo_top |
| MEM-005 | Target transmit queue | PARA_T_TX_DEPTH × 10 (18) | 1 write, 1 read | 1 cycle | None | Pointers only | 1 bit per entry | Flops, m_vlsit_sfifo_top |
| MEM-006 | Target receive queue | PARA_T_RX_DEPTH × 17 (25) | 1 write, 1 read | 1 cycle | None | Pointers only | 2 bits per entry | Flops, m_vlsit_sfifo_top |

The width includes the parity bits; the value in brackets is the width with `PARA_ASIL_TARGET` above 0, with the 8 bits of the queue CRC. The sequence count is not stored: both sides keep their own counter. The read latency is the output stage that the host logic adds behind the library queue. A read of an empty queue returns 0. No SRAM macro is used, because all queues together are below 5 Kbit at the default size.

## 11. Register and programming model

### 11.1 CSR specification source

The workbook REF-006 is the only place that defines registers, fields, offsets, access types and reset values. This section names registers and fields but does not repeat those data.

| Item | Specification |
|---|---|
| CSR workbook file | [VLSIT_I2C_CONTROLLER_CSR.xlsx](VLSIT_I2C_CONTROLLER_CSR.xlsx), beside this file |
| Sheet used for this IP | `ASYNC_CSR`, 55 registers. The sheet `CSR` still holds the sample rows of the template and is not used |
| Workbook revision / date | 0.1 / 2026-12-30 |
| CSR generator | APB-CSR-Generator v3.7 or later (`https://github.com/nguyenquanicd/APB-CSR-Generator`), register event sideband on |
| CSR module name | `m_vlsit_csr_i2c` |
| Register prefix | `i2c` |
| IP version | 2.0 |
| Asynchronous | 1; the instance sets `PARA_ASYNCHRONOUS` = 0 in a safety build |
| APB clock and register clock | CLK-APB drives `i_clk_apb`; CLK-CORE drives `i_clk_reg`. In a safety build CLK-CORE drives both |
| Source of `i_protect_en` and `i_slverr_en` | Constant tie-off: `i_protect_en` = 0, `i_slverr_en` = 1 (ASM-004) |

| Group | Registers | Content |
|---|---|---|
| Identification | `i2c_version`, `i2c_cap`, `i2c_cap_dep` | Version, built functions, queue sizes |
| Control and status | `i2c_config`, `i2c_ctrl_cfg`, `i2c_ctrl_act`, `i2c_ctrl_sts`, `i2c_lvl`, `i2c_t_lvl`, `i2c_thr`, `i2c_t_thr`, `i2c_dma`, `i2c_pad` | Common settings and the controller role |
| Interrupts | `i2c_irq_*`, `i2c_t_irq_*`, `i2c_s_irq_*` | Raw, enable, injection and status for the controller, the target and the fault detection |
| Timing | `i2c_tm_*`, `i2c_to_low`, `i2c_to_ext` | Bit times and time-outs |
| Queue ports | `i2c_cmd`, `i2c_resp`, `i2c_tx`, `i2c_rx`, `i2c_t_tx`, `i2c_t_rx` | One address for each queue |
| Target | `i2c_t_ctrl`, `i2c_t_ack`, `i2c_t_pec`, `i2c_t_wake`, `i2c_t_alert`, `i2c_t_sts`, `i2c_t_addr`, `i2c_arp`, `i2c_arp_udid` | Target role and address resolution |
| Test | `i2c_inj` | Fault injection |
| Safety | `i2c_sfty_raw`, `i2c_sfty_sts`, `i2c_sfty_key`, `i2c_sfty_inj`, `i2c_sfty_wdt` | Alarms, status, key, injection and watchdog limits. With `PARA_ASIL_TARGET` = 0 they have no effect and read 0, except the fields `chk_sel`, `que_sel`, `wdt_sel` and those of `i2c_sfty_wdt`, which can still be written and read back |

### 11.2 Software sequences

Every step names the interface that it uses. M means mandatory, O means that the step depends on the condition in its description. `Poll` means to read until the value is seen, with a time limit in the driver.

#### 11.2.1 Initialization

**Scope and prerequisites:** After power-up or reset, for every configuration. Both clocks run.

**Limitations:** Timing, filter and mode may change only while both roles are off. A role that is turned off ends its running frame first; poll `i2c_config` until the bit reads 0.

![Initialization flow of m_i2c_top](figures/i2c_init_flow.svg)

```json
{
  "title": "Initialization and first use of m_i2c_top",
  "out_name": "i2c_init_flow.drawio",
  "nodes": [
    {
      "id": "BEGIN",
      "kind": "start",
      "text": "Start"
    },
    {
      "id": "IN01",
      "kind": "step",
      "option": "M",
      "text": "Release resets with both clocks on"
    },
    {
      "id": "IN02",
      "kind": "step",
      "option": "M",
      "text": "Read version and options"
    },
    {
      "id": "IN03",
      "kind": "step",
      "option": "M",
      "text": "Set timing and filter"
    },
    {
      "id": "IN04",
      "kind": "decision",
      "option": "M",
      "text": "Is this an SMBus?"
    },
    {
      "id": "IN05",
      "kind": "step",
      "option": "O",
      "text": "Set the time-outs"
    },
    {
      "id": "IN06",
      "kind": "step",
      "option": "M",
      "text": "Set the bus mode"
    },
    {
      "id": "IN07",
      "kind": "decision",
      "option": "M",
      "text": "Is the target used?"
    },
    {
      "id": "IN08",
      "kind": "step",
      "option": "O",
      "text": "Set the own addresses"
    },
    {
      "id": "IN09",
      "kind": "step",
      "option": "M",
      "text": "Set thresholds and interrupts"
    },
    {
      "id": "IN10",
      "kind": "step",
      "option": "M",
      "text": "Turn the roles on"
    },
    {
      "id": "IN11",
      "kind": "decision",
      "option": "M",
      "text": "Is SDA high?"
    },
    {
      "id": "IN12",
      "kind": "step",
      "option": "O",
      "text": "Recover the bus"
    },
    {
      "id": "IN13",
      "kind": "step",
      "option": "M",
      "text": "Queue commands"
    },
    {
      "id": "FINISH",
      "kind": "end",
      "text": "End"
    }
  ],
  "edges": [
    {
      "src": "BEGIN",
      "dst": "IN01"
    },
    {
      "src": "IN01",
      "dst": "IN02"
    },
    {
      "src": "IN02",
      "dst": "IN03"
    },
    {
      "src": "IN03",
      "dst": "IN04"
    },
    {
      "src": "IN04",
      "dst": "IN05",
      "label": "yes"
    },
    {
      "src": "IN04",
      "dst": "IN06",
      "label": "no"
    },
    {
      "src": "IN05",
      "dst": "IN06"
    },
    {
      "src": "IN06",
      "dst": "IN07"
    },
    {
      "src": "IN07",
      "dst": "IN08",
      "label": "yes"
    },
    {
      "src": "IN07",
      "dst": "IN09",
      "label": "no"
    },
    {
      "src": "IN08",
      "dst": "IN09"
    },
    {
      "src": "IN09",
      "dst": "IN10"
    },
    {
      "src": "IN10",
      "dst": "IN11"
    },
    {
      "src": "IN11",
      "dst": "IN12",
      "label": "no"
    },
    {
      "src": "IN11",
      "dst": "IN13",
      "label": "yes"
    },
    {
      "src": "IN12",
      "dst": "IN13"
    },
    {
      "src": "IN13",
      "dst": "FINISH"
    }
  ]
}
```

*Figure 11-1. Initialization flow of m_i2c_top. Source: `figures/i2c_init_flow.drawio` (draw.io, VLSIT library, generated by `vlsit_flow_diagram.py`).*

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| IN01 | Release resets with both clocks on | M | Clock and reset pins | N/A: SoC controls | Both reset inputs are released. All lines stay released. |
| IN02 | Read version and options | M | APB4 read | Read `i2c_version.ver_major`, `i2c_cap`, `i2c_cap_dep` | Selects the driver path, the features that exist and the queue sizes. |
| IN03 | Set timing and filter | M | APB4 write | `i2c_tm_scl`, `i2c_tm_sta`, `i2c_tm_sto`, `i2c_tm_sda`, `i2c_tm_tick`, `i2c_pad` | Values from the table below. The reset values are for Fast-mode at 600 MHz. |
| IN04 | Is this an SMBus? | M | Driver decision | N/A: decision in software | Yes for SMBus and PMBus; go to IN05. No for I2C; go to IN06. |
| IN05 | Set the time-outs | O | APB4 write | `i2c_to_low.low_max`, `i2c_to_low.idle`, `i2c_to_ext` | 25 ms to 35 ms low limit, 25 ms and 10 ms sums. On a pure I2C bus the low limit may be 0x0. |
| IN06 | Set the bus mode | M | APB4 write | `i2c_config.speed`, `i2c_config.smb_free`, `i2c_config.filt_an` | Both roles are still off in this write. |
| IN07 | Is the target used? | M | Driver decision | N/A: decision in software | Yes when other controllers address this device; go to IN08. No; go to IN09. |
| IN08 | Set the own addresses | O | APB4 write | `i2c_t_addr`, `i2c_t_ctrl` | Address, mask and enable of each entry, and the special addresses. |
| IN09 | Set thresholds and interrupts | M | APB4 write | `i2c_thr`, `i2c_t_thr`, `i2c_irq_en`, `i2c_t_irq_en`, `i2c_s_irq_en` | Enables only the causes that the driver serves. |
| IN10 | Turn the roles on | M | APB4 write | `i2c_config.ctrl_en`, `i2c_config.tgt_en` = 0x1 | The controller waits for the bus free time before its first START. |
| IN11 | Is SDA high? | M | APB4 read | Read `i2c_ctrl_sts.sda_in` | 0x1: go to IN13. 0x0: a device was reset in the middle of a byte; go to IN12. |
| IN12 | Recover the bus | O | APB4 write | `i2c_ctrl_act.recover` = 0x1 | Section 11.2.12. |
| IN13 | Queue commands | M | APB4 write | `i2c_tx`, `i2c_cmd` | The IP is ready. Sections 11.2.4 to 11.2.16 describe the modes. |

Timing values for a core clock of 600 MHz, in core clock cycles. Other frequencies need other values; section 7.1 gives the lowest core clock and the filter length.

| Field | Sm, 100 kHz | Fm, 400 kHz | Fm+, 1 MHz | UFm, 5 MHz |
|---|---:|---:|---:|---:|
| `i2c_tm_scl.low` | 3120 | 900 | 330 | 60 |
| `i2c_tm_scl.high` | 2840 | 600 | 230 | 60 |
| `i2c_tm_sta.sta_su` | 2880 | 420 | 168 | 36 |
| `i2c_tm_sta.sta_hd` | 2460 | 420 | 168 | 36 |
| `i2c_tm_sto.sto_su` | 2460 | 420 | 168 | 36 |
| `i2c_tm_sto.buf` | 2880 | 900 | 330 | 60 |
| `i2c_tm_sda.dat_su` | 180 | 120 | 36 | 4 |
| `i2c_tm_sda.dat_hd` | 180 | 180 | 60 | 12 |

The IP starts the high time when it sees SCL high. The real period is therefore low time + rise time + 35 cycles of filter and synchronizer + high time. In Ultra Fast-mode the IP does not look at SCL and the period is low time + high time.

#### 11.2.2 Interrupt service

**Scope and prerequisites:** Any mode with interrupts on.

**Limitations:** A cause is cleared by writing 1 to its raw bit. A new event in the same cycle keeps the bit at 1, so no event is lost.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| IR01 | Find the group | M | Interrupt pins | N/A: `o_int_ctrl`, `o_int_tgt`, `o_int_safe` are separate pins | One handler for each pin, or one common handler that reads all three status registers. |
| IR02 | Read the causes | M | APB4 read | Read `i2c_irq_sts`, `i2c_t_irq_sts` or `i2c_s_irq_sts` | Shows only enabled causes. |
| IR03 | Serve responses | O | APB4 read | Read `i2c_resp` until `i2c_resp.valid` = 0x0 | When `resp_rdy` or `resp_err` is set. Match by `i2c_resp.seq`. |
| IR04 | Serve data queues | O | APB4 read or write | `i2c_rx`, `i2c_tx`, `i2c_t_rx`, `i2c_t_tx`; levels in `i2c_lvl`, `i2c_t_lvl` | When a threshold cause is set. Not needed with DMA. |
| IR05 | Serve errors | O | APB4 read or write | `i2c_ctrl_sts.halted`, `i2c_ctrl_act` | When an error cause is set: section 12. |
| IR06 | Clear the causes | M | APB4 write | `i2c_irq_raw`, `i2c_t_irq_raw` or `i2c_s_irq_raw`: write back the served bits | After the queue was served, because a threshold cause returns while its condition is true. |
| IR07 | Check again | M | APB4 read | Read the status register of IR02 | 0x0 ends the handler; otherwise go to IR03. |


#### 11.2.3 DMA

**Scope and prerequisites:** Long transfers. A DMA controller can access the APB port and has one request and one acknowledge for each queue.

**Limitations:** The DMA controller sends the acknowledge after the last access of a burst. Software does not touch a queue port that belongs to the DMA. The burst size must not be above the free space or the fill level that the threshold guarantees.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| DM01 | Prepare the DMA channel | M | DMA controller | N/A: registers of the DMA controller | Fixed address `i2c_tx`, `i2c_rx`, `i2c_t_tx` or `i2c_t_rx`, 32-bit accesses. |
| DM02 | Set the threshold | M | APB4 write | `i2c_thr` or `i2c_t_thr` | Transmit: queue depth minus burst size plus 1. Receive: burst size minus 1. |
| DM03 | Turn the request on | M | APB4 write | `i2c_dma.tx_dma`, `i2c_dma.rx_dma`, `i2c_dma.t_tx_dma`, `i2c_dma.t_rx_dma` | The request rises when the threshold is passed. |
| DM04 | Queue the command | M | APB4 write | `i2c_cmd` | Controller only. Software writes the command, the DMA moves the data. |
| DM05 | Wait for the end | M | Interrupt or APB4 read, repeated | `i2c_irq_raw.resp_rdy`, then read `i2c_resp` | The response comes after the last word was written to the receive queue. |
| DM06 | Read the rest | O | APB4 read | `i2c_lvl.rx_lvl`, `i2c_rx` | Words below the threshold give no request. Software reads them. |
| DM07 | Handle an error | O | APB4 write | `i2c_dma` = 0x0, then section 12 | When `i2c_resp.err` is not 0x0. Stop the DMA channel before the queues are cleared. |
| DM08 | Turn the request off | M | APB4 write | `i2c_dma` = 0x0 | A pending request falls in the next cycle. |


#### 11.2.4 Mode 1: controller transfer, register read

**Scope and prerequisites:** The controller is on. Example: read 4 bytes from offset 0x10 of a device at 0x50.

**Limitations:** The first command has no STOP, so the second one must follow; until then SCL stays low and the extend limit counts.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| RD01 | Write the offset | M | APB4 write | `i2c_tx.wdata` = 0x10 | One byte in bits [7:0]. |
| RD02 | Queue the write command | M | APB4 write | `i2c_cmd`: `addr` = 0x50, `rnw` = 0x0, `len` = 0x1, `stop` = 0x0 | Sends START, address, offset. |
| RD03 | Queue the read command | M | APB4 write | `i2c_cmd`: `addr` = 0x50, `rnw` = 0x1, `len` = 0x4, `stop` = 0x1 | Sends repeated START, address, reads 4 bytes, STOP. |
| RD04 | Wait for the end | M | Interrupt or APB4 read, repeated | `i2c_irq_raw.resp_rdy` with `i2c_thr.resp_thr` = 0x1 | One interrupt for both commands. |
| RD05 | Read two responses | M | APB4 read | `i2c_resp` | Both `err` fields must be 0x0; the second `count` is 0x4. |
| RD06 | Read the data | M | APB4 read | `i2c_rx.rdata` | One word; the first byte is in bits [7:0]. |


#### 11.2.5 Mode 2: SMBus and PMBus transfer with checksum

**Scope and prerequisites:** The time-outs of IN05 are set. Example: Block Read of a PMBus power supply.

**Limitations:** The checksum is not used with a Quick Command or a host notify. With `blk` the largest count is 255.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| SM01 | Write the command code | M | APB4 write | `i2c_tx.wdata` | One byte. |
| SM02 | Queue the write command | M | APB4 write | `i2c_cmd`: `rnw` = 0x0, `len` = 0x1, `stop` = 0x0, `pec` = 0x0 | The checksum starts here but is not sent yet. |
| SM03 | Queue the block read | M | APB4 write | `i2c_cmd`: `rnw` = 0x1, `blk` = 0x1, `pec` = 0x1, `len` = 0x20, `stop` = 0x1 | The first byte sets the length. The checksum covers both commands. |
| SM04 | Read the responses | M | APB4 read | `i2c_resp.err`, `i2c_resp.count` | 0x4: wrong checksum. 0x7: count of 0 or above `len`. The count byte is included in `count`. |
| SM05 | Read the data | M | APB4 read | `i2c_rx` | The first byte is the block count. The checksum byte is not in the queue. |
| SM06 | Repeat after an error | O | APB4 write | `i2c_ctrl_act.rx_clr`, `i2c_ctrl_act.resume` = 0x1, then SM01 | Data with a wrong checksum is thrown away. |


#### 11.2.6 Mode 3: bus scan and wait for a busy EEPROM

**Scope and prerequisites:** The controller is on and no other command waits.

**Limitations:** `nack_go` works only for commands without write data. `retry_nack` counts repeats, not time.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| SC01 | Let the queue go on after a NACK | O | APB4 write | `i2c_ctrl_cfg.nack_go` = 0x1 | For a scan only. |
| SC02 | Queue one empty command for each address | O | APB4 write | `i2c_cmd`: `len` = 0x0, `stop` = 0x1, addresses 0x08 to 0x77 | Use as many as the queue takes, then read responses. Some devices act on a Quick Command; REF-002 does not advise it for every device. |
| SC03 | Read the responses | O | APB4 read | `i2c_resp.err` | 0x0: a device answered. 0x1: no device. |
| SC04 | Set the repeats | O | APB4 write | `i2c_ctrl_cfg.retry_nack`, `i2c_ctrl_cfg.nack_go` = 0x0 | For the EEPROM wait: write time divided by the time of one address frame. |
| SC05 | Queue the next EEPROM transfer | O | APB4 write | `i2c_tx`, `i2c_cmd` | The IP repeats the address until the EEPROM has finished its write. |
| SC06 | Read the response | O | APB4 read | `i2c_resp.err` | 0x1 means that the EEPROM stayed busy for all repeats. |


#### 11.2.7 Mode 4: High-speed transfer

**Scope and prerequisites:** `i2c_cap.hs` = 1. The pads support High-speed mode (PADREQ-05).

**Limitations:** All commands of one frame have the same `hs` bit. Another controller can win only during the controller code.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| HS01 | Set the High-speed timing | M | APB4 write | `i2c_tm_hs_scl`, `i2c_tm_hs_sda`, `i2c_pad.hs_flt` | Reset values are for 100 pF at 600 MHz. |
| HS02 | Give the controller its number | M | APB4 write | `i2c_ctrl_cfg.hs_code` | Each controller of the bus has another number. |
| HS03 | Queue the commands | M | APB4 write | `i2c_cmd` with `hs` = 0x1 | The IP sends the code at the lower speed, then the rest at the higher speed. |
| HS04 | Read the responses | M | APB4 read | `i2c_resp` | As in 11.2.4. After the STOP the bus is in the lower speed again. |


#### 11.2.8 Mode 5: Ultra Fast-mode write

**Scope and prerequisites:** `i2c_cap.ufm` = 1. All devices of the bus are Ultra Fast-mode receivers.

**Limitations:** Write only, one controller, no acknowledge. An error of a receiver cannot be seen.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| UF01 | Turn the roles off | M | APB4 write | `i2c_config.ctrl_en`, `i2c_config.tgt_en` = 0x0, poll until both read 0x0 | The mode may not change on a running bus. |
| UF02 | Set timing and mode | M | APB4 write | `i2c_tm_*` from the table of 11.2.1, `i2c_config.speed` = 0x2 | Both lines are driven high. |
| UF03 | Turn the controller on | M | APB4 write | `i2c_config.ctrl_en` = 0x1 | The target stays off in this mode. |
| UF04 | Send the data | M | APB4 write | `i2c_tx`, `i2c_cmd` with `rnw` = 0x0 | `len` up to 65535. |
| UF05 | Read the response | M | APB4 read | `i2c_resp` | `err` = 0x0 means only that all bytes were sent. |


#### 11.2.9 Mode 6: target receive and transmit

**Scope and prerequisites:** `i2c_config.tgt_en` = 1 and at least one entry of `i2c_t_addr` is on.

**Limitations:** A controller may stop a read at any byte. Bytes that were not sent stay in the transmit queue.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| TG01 | Wait for a message | M | Interrupt or APB4 read, repeated | `i2c_t_irq_raw.t_match`, `i2c_t_irq_raw.t_stop`, `i2c_t_irq_raw.t_rx_req` | `t_match` reports the START, `t_stop` the end. |
| TG02 | Read the entries | M | APB4 read | `i2c_t_rx` until `i2c_t_rx.t_valid` = 0x0 | `t_kind` separates START, data and STOP entries. `t_src` tells which own address was used. |
| TG03 | Is it a read of this device? | M | Driver decision | N/A: decision in software | Yes when the START entry says that the controller reads; go to TG04. No; go to TG06. |
| TG04 | Write the answer | O | APB4 write | `i2c_t_tx.t_wdata`, `i2c_t_tx.t_last` | SCL is held low until the first byte is there, within the limit of `i2c_to_ext.ext_tgt`. |
| TG05 | Throw away unsent bytes | O | APB4 write | `i2c_t_ctrl` unchanged, `i2c_ctrl_act.t_tx_clr` = 0x1 | After the STOP entry, when the controller took fewer bytes. |
| TG06 | Check the end | M | APB4 read | `i2c_t_rx.t_kind` of the STOP entry | 0x5: use the message. 0x6 or 0x7: throw it away. |
| TG07 | Clear the causes | M | APB4 write | `i2c_t_irq_raw` | As in 11.2.2. |


#### 11.2.10 Mode 7: target with an acknowledge decision for each byte

**Scope and prerequisites:** The target is on. Software must check a byte before it is accepted.

**Limitations:** SCL is held low during each decision, so the message is slow. On an SMBus the sum must stay below 25 ms.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| AK01 | Turn the option on | M | APB4 write | `i2c_t_ctrl.ack_addr`, `i2c_t_ctrl.ack_byte` | Before `i2c_config.tgt_en` is set. |
| AK02 | Wait for a byte | M | Interrupt or APB4 read, repeated | `i2c_t_irq_raw.t_ack_req` | The byte is already in the queue. |
| AK03 | Read the byte | M | APB4 read | `i2c_t_rx`, `i2c_t_sts.t_cnt` | `t_cnt` is the number of the byte in the message. |
| AK04 | Clear the cause | M | APB4 write | `i2c_t_irq_raw.t_ack_req` | Before the answer, so that the next request is seen. |
| AK05 | Answer | M | APB4 write | `i2c_t_ack.ack_val`, `i2c_t_ack.go` = 0x1 in one write | 0x1 acknowledges. After 0x0 the target ignores the rest of the frame. |


#### 11.2.11 Mode 8: sleep and wake-up

**Scope and prerequisites:** `i2c_cap.wake` = 1, `i2c_config.filt_an` = 1, the target is on, all controller commands are done.

**Limitations:** Only 7-bit addresses and the first byte of 10-bit addresses are compared. High-speed frames do not wake. Bus speed is at most 1 MHz.

The time from the hold to the acknowledge is the clock start time plus about 12 core clock cycles. On an SMBus it counts for the extend limit of 25 ms.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| WK01 | Arm the detector | M | APB4 write | `i2c_t_wake.arm` = 0x1 | Asks for the change from the core clock search to the detector. |
| WK02 | Check the state | M | APB4 read, repeated | `i2c_t_wake.wake_sts`, `i2c_t_wake.arm` | 0x1: go on. `arm` = 0x0: a START came first; serve the message and start again at WK01. |
| WK03 | Stop the core clock | M | SoC clock control | N/A: SoC registers | Allowed while `o_clk_core_idle` = 1. |
| WK04 | Start the clock on request | M | `o_wake_req` = 1 to the SoC | N/A: no register access without a clock | The IP holds SCL low. The SoC starts `i_clk_core` and `i_clk_apb`. |
| WK05 | Serve the message | M | Interrupt | `i2c_t_irq_raw.t_wake`, then 11.2.9 | The START entry and all bytes are in the queue as usual. |
| WK06 | Leave without a message | O | APB4 write | `i2c_t_wake.arm` = 0x0, poll `i2c_t_wake.wake_sts` until 0x0 | When the SoC wakes up for another reason. |


#### 11.2.12 Bus recovery

**Scope and prerequisites:** SDA or SCL is low although no transfer runs, or a response had the error 0x5 or 0xA.

**Limitations:** The clock pulses cannot help when SCL itself is held low. Then only the other device, or its reset, can free the bus.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| RC01 | Look at the lines | M | APB4 read | `i2c_ctrl_sts.scl_in`, `i2c_ctrl_sts.sda_in`, `i2c_ctrl_sts.halted` | SCL low: go to RC04. SDA low: go to RC02. |
| RC02 | Send clock pulses | M | APB4 write | `i2c_ctrl_act.recover` = 0x1 | Up to nine pulses until SDA is high, then a STOP. |
| RC03 | Read the result | M | Interrupt or APB4 read, repeated | `i2c_irq_raw.rec_done`, `i2c_irq_raw.rec_fail` | `rec_done`: go to RC05. |
| RC04 | Hold SCL low for a long time | O | APB4 write | `i2c_ctrl_act.rec_low` = 0x1 | SMBus devices reset their interface after 35 ms. Set `i2c_to_low.low_max` to at least 35000 first. |
| RC05 | Clear the queues | M | APB4 write | `i2c_ctrl_act`: `cmd_clr`, `tx_clr`, `rx_clr`, `resp_clr` | Poll until all bits read 0. A word that was taken before the clear is still used; a word is never used after its clear. |
| RC06 | Go on | M | APB4 write | `i2c_ctrl_act.resume` = 0x1 | New commands may be queued. If both ways failed, reset the other device. |


#### 11.2.13 Address resolution by software (`PARA_ARP_HW` = 0)

**Scope and prerequisites:** SMBus device that gets its address from the bus. `i2c_cap.arp_hw` = 0. The target is off at the start.

**Limitations:** Software must answer each byte in time: the message `Assign Address` has 21 bytes with the address, and the sum of all waits must stay below 25 ms, so each answer has about 1.1 ms. A device with a slower interrupt response needs `PARA_ARP_HW` = 1.

What the hardware does and what software does:

| Task | Hardware | Software |
|---|---|---|
| Address 0x61 | Compares it and marks entries with `t_src` = 0x6 | Turns it on with `arp_en` |
| Acknowledge | Holds SCL low and sends the answer | Decides for each byte with `i2c_t_ack` |
| Checksum | Runs over all bytes; result in `t_crc_ok`; added after the byte with `t_last` | Accepts the command only with a correct checksum |
| Collision in Get UDID | Compares each sent 1 with SDA, stops at once, empties the queue | Nothing |
| Identifier and flags | Registers without a function | Compares, answers and updates them |
| New address | Uses `i2c_t_addr` entry 0 | Writes it |

![Address resolution by software](figures/i2c_arp_flow.svg)

```json
{
  "title": "Address resolution by software",
  "out_name": "i2c_arp_flow.drawio",
  "nodes": [
    {
      "id": "BEGIN",
      "kind": "start",
      "text": "Start"
    },
    {
      "id": "AR01",
      "kind": "step",
      "option": "M",
      "text": "Load the flags and the identifier"
    },
    {
      "id": "AR02",
      "kind": "step",
      "option": "M",
      "text": "Turn the support on"
    },
    {
      "id": "AR03",
      "kind": "step",
      "option": "M",
      "text": "Wait for a byte"
    },
    {
      "id": "AR04",
      "kind": "decision",
      "option": "M",
      "text": "Is it Prepare or Reset?"
    },
    {
      "id": "AR05",
      "kind": "step",
      "option": "O",
      "text": "Accept the bytes"
    },
    {
      "id": "AR06",
      "kind": "step",
      "option": "O",
      "text": "Change the flags"
    },
    {
      "id": "AR07",
      "kind": "decision",
      "option": "M",
      "text": "Is it Get UDID, and may this device answer?"
    },
    {
      "id": "AR08",
      "kind": "step",
      "option": "O",
      "text": "Fill the answer"
    },
    {
      "id": "AR09",
      "kind": "step",
      "option": "O",
      "text": "Acknowledge the code"
    },
    {
      "id": "AR10",
      "kind": "step",
      "option": "O",
      "text": "Watch the result"
    },
    {
      "id": "AR11",
      "kind": "decision",
      "option": "M",
      "text": "Is it Assign Address?"
    },
    {
      "id": "AR12",
      "kind": "step",
      "option": "O",
      "text": "Compare the identifier"
    },
    {
      "id": "AR13",
      "kind": "step",
      "option": "O",
      "text": "Take the new address"
    },
    {
      "id": "AR14",
      "kind": "decision",
      "option": "O",
      "text": "Is the checksum correct?"
    },
    {
      "id": "AR15",
      "kind": "step",
      "option": "O",
      "text": "Use the address, then acknowledge"
    },
    {
      "id": "AR16",
      "kind": "step",
      "option": "O",
      "text": "Refuse"
    },
    {
      "id": "DONE1",
      "kind": "end",
      "text": "Back to AR03"
    },
    {
      "id": "DONE2",
      "kind": "end",
      "text": "Back to AR03"
    },
    {
      "id": "DONE3",
      "kind": "end",
      "text": "Back to AR03"
    },
    {
      "id": "DONE4",
      "kind": "end",
      "text": "Back to AR03"
    }
  ],
  "edges": [
    {
      "src": "BEGIN",
      "dst": "AR01"
    },
    {
      "src": "AR01",
      "dst": "AR02"
    },
    {
      "src": "AR02",
      "dst": "AR03"
    },
    {
      "src": "AR03",
      "dst": "AR04"
    },
    {
      "src": "AR04",
      "dst": "AR05",
      "label": "yes"
    },
    {
      "src": "AR04",
      "dst": "AR07",
      "label": "no"
    },
    {
      "src": "AR05",
      "dst": "AR06"
    },
    {
      "src": "AR06",
      "dst": "DONE1"
    },
    {
      "src": "AR07",
      "dst": "AR08",
      "label": "yes"
    },
    {
      "src": "AR07",
      "dst": "AR11",
      "label": "no"
    },
    {
      "src": "AR08",
      "dst": "AR09"
    },
    {
      "src": "AR09",
      "dst": "AR10"
    },
    {
      "src": "AR10",
      "dst": "DONE2"
    },
    {
      "src": "AR11",
      "dst": "AR12",
      "label": "yes"
    },
    {
      "src": "AR11",
      "dst": "AR16",
      "label": "no"
    },
    {
      "src": "AR12",
      "dst": "AR13"
    },
    {
      "src": "AR13",
      "dst": "AR14"
    },
    {
      "src": "AR14",
      "dst": "AR15",
      "label": "yes"
    },
    {
      "src": "AR14",
      "dst": "AR16",
      "label": "no"
    },
    {
      "src": "AR15",
      "dst": "DONE3"
    },
    {
      "src": "AR16",
      "dst": "DONE4"
    }
  ]
}
```

*Figure 11-2. Address resolution by software. Source: `figures/i2c_arp_flow.drawio` (draw.io, VLSIT library, generated by `vlsit_flow_diagram.py`).*

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| AR01 | Load the flags and the identifier | M | APB4 write | `i2c_arp.av`, `i2c_arp.ar` = 0x0, `i2c_arp_udid` | `av` = 0x1 only when a stored address exists; then also load `i2c_t_addr` entry 0. With `PARA_ARP_HW` = 0 the registers only store these values for software. |
| AR02 | Turn the support on | M | APB4 write | `i2c_t_ctrl`: `arp_en`, `arp_ack`, `t_pec` = 0x1; `i2c_t_irq_en.t_ack_req`, `i2c_t_irq_en.t_arb` = 0x1 | Hardware now answers the address 0x61, stops after each byte, runs the checksum and watches for a collision. |
| AR03 | Wait for a byte | M | Interrupt | `i2c_t_irq_raw.t_ack_req`, read `i2c_t_rx` | SCL is held low. `t_src` = 0x6 marks this address. Clear the cause, then answer each address byte with `ack_val` = 0x1. The first data byte is the command code. |
| AR04 | Is it Prepare or Reset? | M | Driver decision | N/A: decision on the command code | Yes for 0x01, 0x02 and the directed reset (own address with bit 0 = 0): AR05. No: AR07. |
| AR05 | Accept the bytes | O | APB4 write | `i2c_t_ack`: `ack_val` = 0x1, `go` = 0x1 | The code, then the checksum byte. Acknowledge the checksum byte only when `i2c_t_sts.t_crc_ok` = 0x1; otherwise refuse it and leave out AR06. |
| AR06 | Change the flags | O | APB4 write | `i2c_arp.ar` = 0x0; for a reset also `i2c_arp.av` | A reset clears `av`, and `a_en` of entry 0, unless the address is kept without power. A device with a default address loads it and sets `av`. A random number device makes a new identifier. Go to AR03. |
| AR07 | Is it Get UDID, and may this device answer? | M | APB4 read | `i2c_arp.ar`, `i2c_arp.av` | General code 0x03: yes only when `ar` = 0x0. Directed (own address with bit 0 = 1): yes when `av` = 0x1. Yes: AR08. No: AR11. |
| AR08 | Fill the answer | O | APB4 write | `i2c_t_tx`: 0x11, 16 bytes from `i2c_arp_udid` entry 3 down to 0, address byte with `t_last` | The address byte is the own address with bit 0 = 1, or 0xFF when `av` = 0x0. 18 writes before the acknowledge. |
| AR09 | Acknowledge the code | O | APB4 write | `i2c_t_ack`: `ack_val` = 0x1, `go` = 0x1 | The controller sends a repeated START and reads. Acknowledge the read address in the same way. |
| AR10 | Watch the result | O | Interrupt | `i2c_t_irq_raw.t_stop`, `i2c_t_irq_raw.t_arb` | Hardware sends all bytes and the checksum. After `t_arb` another device has won: hardware has released SDA and emptied the queue. This device stays silent until the next command. Go to AR03. |
| AR11 | Is it Assign Address? | M | Driver decision | N/A: decision on the command code | Yes for 0x04, also when `ar` = 0x1: AR12. No: AR16. |
| AR12 | Compare the identifier | O | Interrupt, then APB4 write | Read `i2c_t_rx`; write `i2c_t_ack` | Acknowledge the code. Byte 1 after it must be 0x11, bytes 2 to 17 the identifier. Acknowledge each equal byte. At the first difference go to AR16. |
| AR13 | Take the new address | O | Interrupt, then APB4 write | Read `i2c_t_rx`; write `i2c_t_ack`: `ack_val` = 0x1 | Byte 18: bits [7:1] are the new address and bit 0 is ignored. Keep it in memory; do not use it yet. |
| AR14 | Is the checksum correct? | O | APB4 read | `i2c_t_sts.t_crc_ok` | After the request for byte 19. 0x1: AR15. 0x0: AR16. |
| AR15 | Use the address, then acknowledge | O | APB4 write | `i2c_t_addr` entry 0: `a_en` = 0x0, then `a_addr` with `a_en` = 0x1; `i2c_arp.av`, `i2c_arp.ar` = 0x1; last `i2c_t_ack`: `ack_val` = 0x1 | The address must be valid before the acknowledge ends the command. Store it afterwards if it must survive power-off. Go to AR03. |
| AR16 | Refuse | O | APB4 write | `i2c_t_ack`: `ack_val` = 0x0, `go` = 0x1 | Unknown code, a difference, a wrong checksum, or this device must not answer. Nothing is changed and the target ignores the rest of the frame. Go to AR03. |


#### 11.2.14 Address resolution by hardware (`PARA_ARP_HW` = 1)

**Scope and prerequisites:** SMBus device that gets its address from the bus. `i2c_cap.arp_hw` = 1. The target is off at the start.

**Limitations:** Only entry 0 of `i2c_t_addr` gets the assigned address. A random number device must write a new identifier after a reset command.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| AH01 | Load the identifier | M | APB4 write | `i2c_arp_udid`, `i2c_arp.addr_type` | All 128 bits. |
| AH02 | Load the flags | M | APB4 write | `i2c_arp.ar` = 0x0, `i2c_arp.av`, and entry 0 of `i2c_t_addr` | `av` = 0x1 only with a stored address. |
| AH03 | Load a default address | O | APB4 write | `i2c_arp.dta_addr`, `i2c_arp.dta_en` | Only for a device with a default address. |
| AH04 | Turn it on | M | APB4 write | `i2c_t_ctrl.arp_en`, `i2c_t_ctrl.t_pec` = 0x1, then `i2c_config.tgt_en` = 0x1 | From here on no software is needed. The bytes of these commands are not stored in the receive queue. |
| AH05 | React to a new address | O | Interrupt | `i2c_t_irq_raw.t_arp_addr`, read `i2c_t_addr` | Store the address if it must survive power-off. |
| AH06 | React to a reset | O | Interrupt | `i2c_t_irq_raw.t_arp_rst`, write `i2c_arp_udid` | A random number device writes a new random part. |


#### 11.2.15 SMBus alert and host notify

**Scope and prerequisites:** Controller as SMBus host with the alert pin connected, or target as SMBus device.

**Limitations:** The host reads one device for each alert response. If the line is still low, it reads again.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| AL01 | Device: ask for attention | O | APB4 write | `i2c_t_alert.alert_addr`, `i2c_t_alert.req` = 0x1 | Pulls the alert line low. |
| AL02 | Host: see the alert | O | Interrupt | `i2c_irq_raw.alert`, `i2c_ctrl_sts.alert` | The cause is the falling edge, the status bit is the level. |
| AL03 | Host: read the alert response address | O | APB4 write | `i2c_cmd`: `addr` = 0x0C, `rnw` = 0x1, `len` = 0x1, `stop` = 0x1 | The device with the lowest address wins. |
| AL04 | Host: read the answer | O | APB4 read | `i2c_resp`, `i2c_rx` | Bits [7:1] are the address of the device. Error 0x1 means that no device has answered. |
| AL05 | Device: see the answer | O | Interrupt | `i2c_t_irq_raw.t_alert_ok` | Hardware has released the line because this device won. |
| AL06 | Host: accept notify messages | O | APB4 write | `i2c_t_ctrl.host_en`, `i2c_config.tgt_en` = 0x1 | The target of this IP answers the address 0x08. |
| AL07 | Host: read the notify message | O | Interrupt, then APB4 read | `i2c_t_irq_raw.t_host_ntf`, `i2c_t_rx` | START, address of the device, two data bytes, STOP. |
| AL08 | Device: send a notify message | O | APB4 write | `i2c_tx`, `i2c_cmd`: `addr` = 0x08, `len` = 0x3, `pec` = 0x0, `stop` = 0x1 | The first byte is the own address shifted left by one bit. Set `i2c_ctrl_cfg.retry_arb`, because several devices may send at once. |


#### 11.2.16 Mode 9: self-test with loopback and fault injection

**Scope and prerequisites:** At start-up, before the pads are used. `i2c_cap.ctrl` = 1 and `i2c_cap.tgt` = 1.

**Limitations:** The pads and the wires are not tested. Each injection bit makes one fault.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| ST01 | Turn the loopback on | M | APB4 write | `i2c_config.loop_en` = 0x1, then `i2c_config.ctrl_en`, `i2c_config.tgt_en` = 0x1 | The pads stay released. |
| ST02 | Send to the own address | M | APB4 write | `i2c_tx`, `i2c_cmd` with `pec` = 0x1; `i2c_t_addr` | The controller talks to the target of the same IP. |
| ST03 | Compare | M | APB4 read | `i2c_resp`, `i2c_t_rx` | All bytes equal, STOP entry without an error. |
| ST04 | Inject one fault | O | APB4 write | One bit of `i2c_inj` = 0x1 | Then repeat ST02. `inj_arb` also needs `i2c_config.smb_free` = 0x1 and `i2c_to_low.idle` above 0, because the bus gets free without a STOP. |
| ST05 | Check the report | O | APB4 read | `i2c_resp.err`, `i2c_s_irq_raw` | `inj_arb`: 0x3. `inj_nack`: 0x1 or 0x2. `inj_pec`: 0x2 or `t_pec_err`. `inj_que`: 0xB and `s_que_par`. `inj_reg`: `s_reg_par`. `inj_scl`: 0x5. |
| ST06 | Leave the self-test | M | APB4 write | Both roles off, `i2c_config.loop_en` = 0x0, `i2c_ctrl_act` clears, `i2c_ctrl_act.resume` | Clear all interrupt causes, then start 11.2.1. |


#### 11.2.17 Mode 10: start-up test of the safety mechanisms

**Scope and prerequisites:** Once after each power-up, before the first transfer, for `i2c_cap.asil` above 0. The start-up test of the SoC (LBIST) has passed, and the initialization of 11.2.1 is done with both roles on and `i2c_config.loop_en` = 0x1.

**Limitations:** One injection at a time. The fault manager of the SoC must know that a test runs, because the alarm outputs get active. The test ends before the FTTI starts to count for the function.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| SS01 | Check that no alarm is active | M | APB4 read | `i2c_sfty_raw`, `i2c_sfty_sts` | `i2c_sfty_raw` = 0x0, `rail_p` = 0x0, `rail_n` = 0x1. Any other value is a failure. |
| SS02 | Set the watchdog limits | O | APB4 write | `i2c_sfty_wdt` | Only if limits below 40 ms are needed. A limit N ends after N to N + 1 ms, so write one less than the longest time that is allowed. Turn both roles off first. |
| SS03 | Open the lock | M | APB4 write, read | `i2c_sfty_key.key` = 0x5AFEC0DE | `i2c_sfty_sts.key_open` reads 0x1. |
| SS04 | Arm one injection | M | APB4 write | One bit of `i2c_sfty_inj`, together with `chk_sel`, `que_sel` or `wdt_sel`. For `i2c_inj` write `chk_sel` and `que_sel` first | `inj_armed` = 0x1 and `inj_ref` = 0x0. With `inj_ref` = 0x1 the request was refused: wait until no frame runs and write again. After a stop in the middle of a frame the bus gets free only by the idle time, so `i2c_config.smb_free` = 0x1 and `i2c_to_low.idle` above 0 are needed. |
| SS05 | Use the checker | M | APB4 | See the next table | The error is made once. |
| SS06 | Check the alarm | M | APB4 read, alarm outputs | `i2c_sfty_raw`, `i2c_sfty_sts` | The bit of the checker is 1, `rail_p` = 0x1 and `rail_n` = 0x0, and the SoC sees both rails. Time limit 1 ms, for `inj_wdt` and `inj_ext` 50 ms. |
| SS07 | Clear | M | APB4 write | `i2c_sfty_raw` write 1, then `i2c_ctrl_act` clears and `i2c_ctrl_act.resume` | Both rails return. `safe_state` = 0x0. |
| SS08 | Repeat | M | APB4 | As SS04 to SS07 | Once for each checker and for each selection of the coding table below, also for `i2c_inj.inj_que`, `inj_reg`, `inj_scl` and `inj_pec`. |
| SS09 | Close the lock | M | APB4 write, read | `i2c_sfty_key.key` = 0x0 | `key_open` reads 0x0. |
| SS10 | Run a good transfer in loopback | M | APB4 | As 11.2.16, ST02 and ST03 | No alarm. Then set `i2c_config.loop_en` = 0x0. |

| Injection | Access or transfer that uses the checker | Expected bits |
|---|---|---|
| `inj_que_crc` | A loopback transfer through the queue of `que_sel` | `alm_que_crc`, `que_id`; error 0xB for queues 1, 3 |
| `inj_bus_wr` | The next APB write; it is refused | `alm_bus_edc`, PSLVERR |
| `inj_bus_rd` | The next read of `i2c_version` | Error seen by the APB manager; no bit in this IP |
| `inj_dcls_eng`, `inj_dcls_host` | None; the compare runs in every cycle | `alm_dcls_eng` or `alm_dcls_host`, `dcls_grp`, `safe_state` |
| `inj_pad` | None; the enables are compared in every cycle. The line checks need no transfer either: the monitor sees a drive that does not exist, and reports it after about two filter times | `alm_pad`, `safe_state` |
| `inj_wdt` | A loopback transfer; for `wdt_sel` = 0x3 with an empty transmit queue, for 0x2 also with SCL held by the target | `alm_wdt`, `wdt_src`, error 0xC |
| `inj_csr_shadow` | None; the compare runs in every cycle | `alm_csr_shadow` |
| `inj_wake` | A wake-up from the bus, or none if the test is done by the SoC with a pin access | `alm_wake` |
| `inj_apb_par` | The next APB access; it is refused. Selections 0x5 to 0x9 wait for the next write | `alm_apb_par`, `s_apb_par`, PSLVERR |
| `inj_fsm` | None; the checks run in every cycle | `alm_fsm`, `s_fsm` |
| `inj_ext` | A loopback transfer with a clock extension | Error 0x6 or STOP entry 0x7; no alarm bit |
| `inj_word` | The next write of `i2c_cmd`, `i2c_tx` or `i2c_t_tx` that reaches its queue, or the next write of `i2c_ctrl_act`, `i2c_t_ack`, `i2c_t_wake` or `i2c_t_alert`; the word or the action itself is right. Do it once for each of the seven registers. The raw interrupt bits use the same compare flop as the action registers | `alm_bus_edc`; no PSLVERR |
| `i2c_inj.inj_que` | A loopback transfer through the queue of `que_sel` | `alm_que_par`, `s_que_par`; error 0xB for the command and transmit queue |
| `i2c_inj.inj_reg` | None; the parity is compared in every cycle. The parity stays wrong until the register is written or the injection is repeated | `alm_reg_par`, `s_reg_par` |

Coding of `i2c_sfty_inj.chk_sel`. The value 0x0 is the compare that older software uses. A selection without a compare in the build drops the injection: the bit reads 0 and no alarm follows.

| Injection | Selection | Compare that gets the error |
|---|---|---|
| `inj_apb_par` | 0x0 to 0x9 | 0x0 PADDRCHK[0], 0x1 PADDRCHK[1], 0x2 PCTRLCHK, 0x3 PSELCHK, 0x4 PENABLECHK, 0x5 to 0x8 PWDATACHK[0] to [3], 0x9 PSTRBCHK |
| `inj_fsm` | 0x0 to 0x5 | State check of: 0x0 command engine, 0x1 bit engine, 0x2 target engine, 0x3 wake-up handover, 0x4 address resolution engine, 0x5 bus stage |
| `inj_dcls_eng` | 0x0 to 0x2 | 0x0 command engine (target engine in a build without the controller role), 0x1 bit engine, 0x2 target engine |
| `inj_dcls_host` | 0x0, 0x1 | 0x0 host logic, 0x1 pad logic |
| `inj_pad` | 0x0 to 0x3 | 0x0 enable of SCL, 0x1 enable of SDA, 0x2 line SCL, 0x3 line SDA |
| `inj_csr_shadow` | 0x0 to 0x1E | Register with the number of the next table |
| `i2c_inj.inj_reg` | 0x0 to 0x1F | 0x0 the seven registers 9 to 15 together, 0x1 to 0x1F the register with this number minus 1 |
| `i2c_inj.inj_que` | `que_sel` | 0x0 and 0x3 transmit queue; 0x1 to 0x6 coding as `i2c_sfty_sts.que_id` |

| Number | Protected register | Number | Protected register | Number | Protected register |
|---|---|---|---|---|---|
| 0 | `i2c_config` | 11 | `i2c_tm_sto` | 22 | `i2c_t_addr` entry 0 |
| 1 | `i2c_ctrl_cfg` | 12 | `i2c_tm_sda` | 23 | `i2c_t_addr` entry 1 |
| 2 | `i2c_thr` | 13 | `i2c_tm_hs_scl` | 24 | `i2c_t_addr` entry 2 |
| 3 | `i2c_t_thr` | 14 | `i2c_tm_hs_sda` | 25 | `i2c_t_addr` entry 3 |
| 4 | `i2c_dma` | 15 | `i2c_tm_tick` | 26 | `i2c_arp` |
| 5 | `i2c_pad` | 16 | `i2c_to_low` | 27 | `i2c_arp_udid` entry 0 |
| 6 | `i2c_irq_en` | 17 | `i2c_to_ext` | 28 | `i2c_arp_udid` entry 1 |
| 7 | `i2c_t_irq_en` | 18 | `i2c_t_ctrl` | 29 | `i2c_arp_udid` entry 2 |
| 8 | `i2c_s_irq_en` | 19 | `i2c_t_ack` | 30 | `i2c_arp_udid` entry 3 |
| 9 | `i2c_tm_scl` | 20 | `i2c_t_pec` | - | - |
| 10 | `i2c_tm_sta` | 21 | `i2c_t_alert` | - | - |

A missing reaction means that the mechanism is lost. The IP is then not used for a safety function. The injection of a line check tests the compare in loopback. The real level of the lines is judged only outside loopback.

#### 11.2.18 Reaction to a safety alarm

**Scope and prerequisites:** `i2c_cap.asil` above 0 and an active alarm output outside a test.

**Limitations:** The SoC reaches the safe state of the item on its own; this sequence only finds the cause. After a real difference of a lockstep the two copies stay different, so the alarm comes again after a clear and only a core reset helps.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| SA01 | Read the cause | M | APB4 read | `i2c_sfty_raw`, `i2c_sfty_sts` | Store both values before the clear; `wdt_src`, `que_id` and `dcls_grp` name the first cause. |
| SA02 | Drop the data | M | Software | None | Data of all transfers since the last good check are not used. |
| SA03 | Reset the IP | O | SoC reset | None | After `alm_dcls_eng`, `alm_dcls_host`, `alm_pad` or `alm_csr_shadow`. Then 11.2.1 and 11.2.17. |
| SA03a | Turn the wake detector off | O | APB4 write | `i2c_t_wake.arm` = 0x0 | Before the clear when the detector is armed. The safe state blocks its hold of SCL; a hold that still exists pulls SCL low again after the clear. If SCL stays low, reset the core. |
| SA04 | Clear and go on | O | APB4 write | `i2c_ctrl_act` clears, `i2c_sfty_raw` write 1, `i2c_ctrl_act.resume` | After the other alarms, if the safety concept of the item allows it. |
| SA05 | Free the bus | O | APB4 | Section 11.2.12 | After `alm_wdt`, when a line is still low. |
| SA06 | Count | M | Software | None | A second alarm of the same kind is treated as a permanent fault. |

### 11.3 CSR connection to the design

| Workbook register.field | Direction at the CSR | Design signal | Clock domain of the signal | Behavior notes |
|---|---|---|---|---|
| `i2c_version` | status in | Constant of u_tie | Static | `ver_major` and `ver_minor` are driven by library tie cells through `m_vlsit_tie` |
| `i2c_cap`, `i2c_cap_dep` | status in | Constants from the parameters of section 8 | Static | A function that is not built reads 0 |
| `i2c_config.ctrl_en`, `i2c_config.tgt_en` | control out and hardware load | Enables of the two engines | CLK-CORE | After software writes 0, hardware loads 1 until the running frame has ended, then 0 |
| `i2c_config` other fields, `i2c_pad`, `i2c_tm_*`, `i2c_to_*` | control out | `i_cfg_*` of the engines and the pad stage | CLK-CORE | Quasi-static: software changes them only while both roles are off |
| `i2c_ctrl_cfg` | control out | `i_cfg_*` of m_i2c_ctrl_cmd | CLK-CORE | Sampled when a command is taken |
| `i2c_ctrl_act` | hardware load | Requests of m_i2c_host and m_i2c_ctrl_cmd | CLK-CORE | Software writes 1; hardware loads 0 when the action is complete |
| `i2c_ctrl_sts`, `i2c_t_sts` | status in | States and filtered lines | CLK-CORE | Read only |
| `i2c_lvl`, `i2c_t_lvl` | status in | Level counters of m_i2c_host | CLK-CORE | A word in the output stage counts as stored |
| `i2c_thr`, `i2c_t_thr`, `i2c_dma` | control out | Threshold compare and DMA requests | CLK-CORE | Take effect in the next cycle |
| `i2c_irq_raw`, `i2c_t_irq_raw`, `i2c_s_irq_raw` | hardware load | Event OR stored value | CLK-CORE | A hardware set wins over a software clear in the same cycle |
| `i2c_irq_inj`, `i2c_t_irq_inj`, `i2c_s_irq_inj` | control out | Injection pulses | CLK-CORE | A written 1 sets the raw bit once |
| `i2c_irq_sts`, `i2c_t_irq_sts`, `i2c_s_irq_sts` | status in | raw AND enable | CLK-CORE | The interrupt outputs are the registered OR of these bits |
| `i2c_cmd`, `i2c_tx`, `i2c_t_tx` | control out | Push of a queue | CLK-CORE | `o_reg_wr_en` with the port address pushes the field value. In a safety build the write event comes from the bus stage (`o_wr_take`, `o_wr_addr`) in the same cycle, and the bus stage compares the event of the register block with it |
| `i2c_resp`, `i2c_rx`, `i2c_t_rx` | status in | Output stage of a queue | CLK-CORE | `o_reg_rd_en` with the port address removes the word. An empty queue gives 0 |
| `i2c_t_ctrl`, `i2c_t_pec` | control out | `i_cfg_*` of m_i2c_tgt | CLK-CORE | Quasi-static, except `tx_empty_ff` and `rx_full_nack` |
| `i2c_t_ack.go`, `i2c_t_wake.arm`, `i2c_t_alert.req` | hardware load | Requests of m_i2c_tgt | CLK-CORE | Hardware loads 0 when the request is served or dropped |
| `i2c_t_addr` | control out and hardware load | Address compare; also the detector (CDC-004) | CLK-CORE | Software may change an entry while its `a_en` = 0. Hardware loads entry 0 only with `PARA_ARP_HW` = 1. Entries at and above `PARA_TGT_ADDR_NUM` read 0 |
| `i2c_arp`, `i2c_arp_udid` | control out and hardware load | Address resolution engine | CLK-CORE | With `PARA_ARP_HW` = 0 the fields only store values for software |
| `i2c_inj` | hardware load | Fault injection points | CLK-CORE | Hardware loads 0 after the one fault |
| `i2c_cap.asil` | status in | Constant from `PARA_ASIL_TARGET` | Static | 0 without safety mechanisms |
| `i2c_sfty_raw` | hardware load | Alarm events of m_i2c_sfty_mon OR stored value | CLK-CORE | A hardware set wins over a software clear in the same cycle |
| `i2c_sfty_sts` | status in | Status of m_i2c_sfty_mon | CLK-CORE | Read only |
| `i2c_sfty_key` | write-only control out | Lock of m_i2c_sfty_mon | CLK-CORE | Hardware clears the field in the cycle after the write; the lock keeps the result of the compare |
| `i2c_sfty_inj` | hardware load | Injection points | CLK-CORE | Hardware loads 0 after one use, or at once after a refused request. In a safety build the lock applies to `i2c_inj` too |
| `i2c_sfty_wdt` | control out | Watchdog limits | CLK-CORE | Quasi-static; 0x0 and values above 0x27 act as 0x27. The reset value 0x28 also acts as 0x27 |

If software writes a field in the cycle in which hardware loads it, the generated register block gives priority to the hardware load. For `i2c_config`, `i2c_t_addr` and `i2c_arp` the IP holds its load back for one cycle after `o_reg_wr_en` for that register, so the software value is not lost. The constants `i_protect_en` = 0 and `i_slverr_en` = 1 are tied off in the top (ASM-004).

### 11.4 APB access behavior of the CSR

| Case | Behavior |
|---|---|
| Normal read or write | The access crosses to CLK-CORE and back, so the number of wait states depends on the clock ratio. Software and masters wait for PREADY |
| Core clock stopped | The access does not complete. The SoC runs `i_clk_core` while it uses the registers |
| Write with PSTRB not all ones | PSLVERR, no change |
| Address not word aligned | PSLVERR, no change |
| Aligned address without a register | OKAY; a read returns 0 and a write is ignored |
| Non-secure access (PPROT[1] = 1) | Accepted, because `i_protect_en` = 0 |
| Parity error in the setup phase, `PARA_APB_PAR_EN` = 1 | The register block does not see the access. PREADY = 1 and PSLVERR = 1 in the first access cycle; read data 0; event `s_apb_par` |
| Parity error only in the access phase | The access goes on with the values of the setup phase; event `s_apb_par` |
| Safety build, right code | The access crosses to CLK-CORE and is checked there, then the register block is accessed. PREADY comes after the answer has crossed back |
| Safety build, wrong code | The register block does not see the access. PSLVERR = 1 with PREADY, read data 0 with a right code; `alm_bus_edc` |
| Safety build, write of `i2c_cmd`, `i2c_tx` or `i2c_t_tx` | As every write. The word at the queue is compared with the access; a difference sets `alm_bus_edc` after the access is done, without PSLVERR |
| Safety build, write of `i2c_ctrl_act`, `i2c_t_ack`, `i2c_t_wake` or `i2c_t_alert`, or of a raw interrupt register | As every write. The bits are compared with the access one cycle later; a difference sets `alm_bus_edc`, without PSLVERR |
| Safety build, parity error in the setup phase | As without the safety build: refused in CLK-APB, and `o_apb_prcode` is the code of the address with data 0 |
| Read of a `wo` field | Returns 0 |
| Reserved bits | Read as 0; a write is ignored |
| Reset | Registers take the reset value of the workbook |

## 12. Error handling and recovery

| Error ID | Detection condition | Observable response/status | Interrupt | Clear/recovery | Reset behavior |
|---|---|---|---|---|---|
| ERR-001 | Address not acknowledged after all repeats | Response error 0x1, count 0 | `resp_err` | STOP is sent; the engine halts until `i2c_ctrl_act.resume`, except with `nack_go` = 1 | Halt cleared |
| ERR-002 | Data or checksum byte not acknowledged | Error 0x2, count of accepted bytes | `resp_err` | As ERR-001 | Halt cleared |
| ERR-003 | Arbitration lost after all repeats, or after the first data byte | Error 0x3 | `arb_lost`, `resp_err` | Both lines released; software queues the transfer again | Lines released |
| ERR-004 | Received checksum is wrong | Error 0x4 | `resp_err` | Software throws the data away | Halt cleared |
| ERR-005 | SCL low for longer than `low_max` | Error 0x5 in the controller, STOP entry 0x7 in the target | `low_to`, `t_low_to` | Both lines released; no STOP is possible. Section 11.2.12 | Timer 0 |
| ERR-006 | Extensions of this controller in one byte above `ext_ctrl`, or of this target in one message above `ext_tgt` | Error 0x6, or STOP entry 0x7 | `ext_to`, `t_ext_to` | Both lines released at once, without a STOP | Timer 0 |
| ERR-007 | Block count of 0 or above `len` | Error 0x7 | `resp_err` | NACK, STOP | Halt cleared |
| ERR-008 | Command that this build or mode does not support | Error 0x8, nothing is sent | `resp_err` | Software corrects the command | Halt cleared |
| ERR-009 | Software abort | Error 0x9 | `abort_done` | STOP at the next byte border | Request cleared |
| ERR-010 | SDA low when a START is due, for longer than `low_max` | Error 0xA | `resp_err` | Section 11.2.12 | Timer 0 |
| ERR-011 | Parity or, in a safety build, queue CRC of a command or transmit word is wrong | Error 0xB; the word is not sent | `s_que_par`, `resp_err` | Queues are cleared by software | Queues empty |
| ERR-012 | Parity of a response, received word or target word is wrong | Word is delivered; the target ends a read as at the last byte | `s_que_par` | Software throws the message away | Queues empty |
| ERR-013 | Parity of a protected register is wrong | Event only; the IP goes on | `s_reg_par` | Software turns both roles off and writes all settings again | Parity set for the reset values |
| ERR-014 | State register holds an illegal value | Goes to the first state in the next cycle, lines released | `s_fsm` | Software clears the queues and starts again | First state |
| ERR-015 | APB parity error | PSLVERR, or event only (section 11.4) | `s_apb_par` | Software repeats the access | None |
| ERR-016 | Write to a full or read of an empty queue port | Word dropped, or 0 returned | `que_ovf`, `que_unf` | Software reads the level first | Queues empty |
| ERR-017 | Recovery without success | `rec_fail` | `rec_fail` | Long low on SCL, or reset of the other device | Idle |
| ERR-018 | Target: receive queue full with `rx_full_nack` = 1 | Byte refused, STOP entry 0x7 | `t_ovf` | Controller repeats the message | Queues empty |
| ERR-019 | Target: checksum wrong at the STOP | STOP entry 0x6 | `t_pec_err` | Software throws the message away | None |
| ERR-020 | Target: collision while sending | STOP entry 0x7; transmit queue emptied for address 0x61 | `t_arb` | None; the other device goes on | None |
| ERR-021 | Queue CRC or sequence count wrong | Error 0xB for a command or transmit word; other words are handled as in ERR-012 | `alm_que_crc`, alarm outputs | Software clears the queues and the alarm | Counts 0 |
| ERR-022 | APB code wrong behind the crossing, or the register block reports another write address or no write | PSLVERR, or alarm only for the address | `alm_bus_edc`, alarm outputs | Software repeats the access | Idle |
| ERR-023 | Outputs of a lockstep pair differ | Safe state | `alm_dcls_eng`, `alm_dcls_host`, alarm outputs | Core reset | Compare starts 4 cycles after the reset |
| ERR-024 | Line enable or line does not follow the request | Safe state | `alm_pad`, alarm outputs | Core reset; if it stays, the pad is defective | Enables 0 |
| ERR-025 | Watchdog limit reached | Error 0xC in the controller, STOP entry 0x7 in the target; safe state | `alm_wdt`, alarm outputs | Clear, then section 11.2.12 | Timers 0 |
| ERR-026 | Register and its copy differ | Alarm only | `alm_csr_shadow`, alarm outputs | Core reset, then all settings again | Both reset values |
| ERR-027 | Results of the two detectors differ | Alarm only; the frame is taken with the byte of the first detector that holds SCL | `alm_wake`, alarm outputs | Software drops the message | Not armed |
| ERR-028 | A word that software wrote reaches its queue wrong, or it is lost, extra or in the wrong queue | Alarm only; the word is used | `alm_bus_edc`, alarm outputs | Software clears the queues and the alarm, then repeats the command | No compare without a write |
| ERR-029 | An action bit or a raw interrupt bit is set, lost or kept without a reason | Alarm only; the action is made | `alm_bus_edc`, alarm outputs | Software treats the running command and the queues as invalid, reads the status of all engines, clears the queues and repeats the command | The compare goes on in every cycle |

- **Halt:** after an error the engine takes no command until software writes `resume`. The commands that wait belong to the same message in most cases, so they are not run without the decision of software.
- **Data after an error:** hardware does not empty the data queues. Software clears them before `resume`.
- **Target:** an error never stops the target. It waits for the next START.
- **Time-outs in a wait for software:** the limits also end a wait that is caused by slow software.
- **Fatal conditions:** none without a safety build. In a safety build a lasting difference of a lockstep pair keeps the IP in the safe state until a core reset.
- **Limits of a safety build:** a command must end within 39 ms, because the watchdog can end it between 39 ms and 40 ms. At 100 kHz this is about 440 bytes without stretching; software splits a longer transfer.

## 13. Performance, power, and area

No cell library has been chosen, so area and power have no hard limits yet. All numbers marked as estimate were counted from the storage and the states of this specification. The RTL was synthesized to generic two-input gates and to the cell models of `000_Common`; neither has delay data. The results are in section 13.2.

| Metric ID | Metric | Target / limit | Conditions | Measurement method | Hard / goal |
|---|---|---|---|---|---|
| PPA-001 | Maximum frequency | 600 MHz for CLK-CORE and CLK-APB | All configurations, slow corner | STA with section 17.1 | Hard |
| PPA-002 | Area, CFG-FULL | Estimate: 4000 flops in queues, 900 in registers, 700 in engines | Default sizes | Cell area after synthesis | Goal |
| PPA-003 | Area, CFG-MIN | Estimate: 600 flops in queues, 500 in registers, 250 in engines | Queues of 4 | Cell area after synthesis | Goal |
| PPA-005 | Area, CFG-ASILB and CFG-ASILD | Estimate of REF-007 from the RTL: 36 and 106 percent on top of the function with its parity and queue code, with software address resolution | Default sizes | Cell area after synthesis | Goal |
| PPA-004 | Dynamic power | Storage flops of idle queues do not toggle; the core clock can stop | Bus idle | Gate-level activity | Goal |
| PERF-001 | SCL rate | At most 100 kHz, 400 kHz, 1 MHz, 3.4 MHz, 5 MHz | Values of section 11.2.1, core clock of section 7.1 | Simulation | Hard |
| PERF-002 | Command to START | At most 12 core cycles | Bus free, queue empty before | Simulation | Hard |
| PERF-005 | Command to START in a safety build | At most 13 core cycles | As PERF-002; one more cycle for the check of the queue CRC | Simulation | Hard |
| PERF-003 | Gap between two bytes | 0 when the queue is ready | All speeds | Simulation | Hard |
| PERF-004 | Interrupts for each transfer | 1 | Transfer fits into the queues or uses DMA | Simulation | Hard |

### 13.1 Frequency and combinational logic depth targets

The user set the limit as a number of gates: fewer than 16 between two flops. The usable time assumes 0.30 ns for clock-to-Q, setup and uncertainty (ASM-003). At 600 MHz this leaves 1.37 ns, or about 91 ps for each gate with its wire.

| Target ID | Clock domain | Target frequency (period) | Hard / goal | Usable logic time per stage | Maximum combinational depth per register-to-register stage | Input and output logic budget | Technology basis | Source |
|---|---|---|---|---|---|---|---|---|
| FREQ-001 | CLK-CORE | 600 MHz (1.667 ns) | Hard | 1.37 ns | 15 gates | Outputs from flops; at most two library cells at a pad enable | Technology independent, gate count | user answer 2026-12-24 |
| FREQ-002 | CLK-APB | 600 MHz (1.667 ns) | Hard | 1.37 ns | 15 gates | 50 percent of the period outside the IP | Technology independent, gate count | user answer 2026-12-24 |
| FREQ-003 | CLK-SCL | 1 MHz, shortest high time 260 ns | Hard | 250 ns | 15 gates | None | Technology independent, gate count | REF-001 table 11 |
| FREQ-004 | CLK-SDA | 1 MHz, shortest interval 260 ns | Hard | 250 ns | 15 gates | None | Technology independent, gate count | REF-001 table 11 |

### 13.2 Deep combinational paths and architecture decisions

| Path ID | Block / function | Start register -> end register | Estimated depth (method) | Target | Decision | Latency or interface impact | Requirement |
|---|---|---|---|---|---|---|---|
| DP-001 | Time-outs up to 65 ms | Timer -> state | More than 25 for a 26-bit count and compare (counted) | FREQ-001 | Split: a 10-bit prescaler makes a 1 us tick, a 16-bit counter counts ticks, and the compare result is registered | Limit is late by at most 1 us | REQ-CLK-002 |
| DP-002 | Bit engine, 14-bit bit timer | Timer -> state | 10 (down counter, zero flag registered one cycle early) | FREQ-001 | Meets target | None | REQ-CLK-002 |
| DP-003 | Address compare, 4 entries with mask and 5 special addresses | Shift register -> state | 13 (10-bit compare 5, OR tree 4, decode 4) | FREQ-001 | Split: match vector is registered, then decoded | 1 cycle; SCL is low at that time | REQ-CLK-002 |
| DP-004 | Host, queue output multiplexer, 128 words | Read pointer -> output | 14 (128-to-1 multiplexer in library queue) | FREQ-001 | Output stage registered in the host | 1 cycle, table of section 10.5 | REQ-CLK-002 |
| DP-005 | Host, fill level and threshold | Counter -> request | 12 (8-bit up/down counter 6, compare 6) | FREQ-001 | Compare is registered | Request 1 cycle later | REQ-CLK-002 |
| DP-006 | Host, parity of about 480 protected register bits | Registers -> event | 18 (XOR tree for all bits, OR) | FREQ-001 | Split: one flop for each register, then an OR tree and a flop | Event 2 to 3 cycles after the fault | REQ-SAFE-002, REQ-CLK-002 |
| DP-007 | Checksum | CRC -> CRC | 3 (one bit for each step) | FREQ-001 | Meets target; the next bit comes at least 8 cycles later | None | REQ-CLK-002 |
| DP-008 | Pad stage, filter counter | Synchronizer -> filtered line | 9 (6-bit counter and compare) | FREQ-001 | Meets target | None | REQ-CLK-002 |
| DP-009 | Register block, read multiplexer of 56 words | Address -> read data | 13 (decode 5, AND-OR tree 8) | FREQ-001 | Meets target; to be confirmed by synthesis | None | REQ-CLK-002 |
| DP-010 | Glue logic, APB parity | Pins -> select | 7 (parity of 32 bits 5, combine 2) | FREQ-002 | Meets target inside the input budget; the result gates the select signal | The arrival time of PWDATA adds to this path | REQ-SAFE-001, REQ-CLK-002 |
| DP-011 | Wake-up detector, 4 entries | Shift register -> state | 13 (as DP-003) | FREQ-003 | Meets target | None | REQ-FUNC-010 |
| DP-012 | Queue CRC, check of 43 bits | Output stage -> error flop | 9 (XOR tree 6, compare 3; counted) | FREQ-001 | Result is registered before the word is used | 1 cycle, PERF-005 | REQ-SAFE-005 |
| DP-013 | APB code, check of 53 bits | Access flops -> error flop | 9 (XOR tree 6, compare 3; counted) | FREQ-001 | Result is registered; the CHECK state uses it | 1 cycle in the access | REQ-SAFE-006 |
| DP-014 | Second read multiplexer, 61 words, and read code | Register values -> code | 19 (multiplexer 13, XOR tree 6; counted) | FREQ-001 | Split: the decoded address is registered in the CHECK state, then the word, then the code is made | 1 cycle in the access | REQ-SAFE-006 |
| DP-015 | Lockstep compare, up to about 440 outputs of one block | Copy -> error flop | 23 (output of the copy 13, XOR 1, OR tree 9; measured) | FREQ-001 | Split: one flop for four compared bits, then one error flop for each block, then the alarm bit | Part of the 7 cycles of OP-020 | REQ-SAFE-008, REQ-SAFE-009 |
| DP-016 | Compare of about 480 register bits with their copy | Registers -> event | 11 (XOR 1, OR tree 9; counted) | FREQ-001 | Split: one flop for each register, then an OR tree and a flop | Event 2 to 3 cycles after the fault | REQ-SAFE-007 |
| DP-017 | Compare of a queue word of 32 bits with the held access | Write stage of the queue, held access -> error flop | 9 (XOR 1, OR tree 6, enable 2; counted) | FREQ-001 | Result is registered for each queue, then joined with the other bus events and registered again | Event 4 cycles after the register block took the write | REQ-SAFE-018 |
| DP-018 | Next value of the 14 action bits and the 34 raw interrupt bits, and their compare | Held access, sets and clears of the engines -> expected value; expected value, register -> error flop | 11 (expected value 11, compare 11; measured, the larger of ASIL B and D) | FREQ-001 | The expected value and the compare each end in a flop | Event 2 cycles after the wrong bit | REQ-SAFE-019 |

**Measured depth.** The RTL was mapped with yosys (2026-12-25) in the default configuration, first to generic two-input gates, then to the cells `VLSIT_CELL_*` of `000_Common`. The table lists every path group above the limit of 15 in one of the two mappings. The cells of `000_Common` have no delay data and no timing tool was available, so these are counts and not a timing result. A cell with 3 or 4 inputs is slower than a two-input gate.

| Path | Generic gates | Cells of 000_Common | Why, and what follows |
|---|---|---|---|
| Register address flop to the parity logic | 19 | 15 | The address is stable two core periods before its use (EXC-001), so this is not a one-cycle path |
| Read pointer to read data of the library queue | 18 | 12 | Reads are at least 4 cycles apart; EXC-007 would allow two cycles |
| Write pointer to the full flag of the library queue | 17 | 11 | A real one-cycle path in a reused module; open, BUG-007 |
| Six end points of the bit engine and `reg_err` | 16 | 13 | One gate above the limit; a mapping for speed leaves one register at 16 |
| State of the target engine to `reg_ack` of `m_i2c_tgt` | 14 | 16 | One cell above the limit, 4 of the 16 cells are inverters; open, BUG-007 |

**Measured depth of the safety builds.** The RTL with `PARA_APB_PAR_EN` = 1 was mapped to generic two-input gates before and after the correction of BUG-018 (2026-12-31), in two mappings each and with the state codes kept. There is no delay data.

| Build | Gates before, after | Deepest path before | Deepest path after |
|---|---|---|---|
| `PARA_ASIL_TARGET` = 1 | 28022 and 29878, 28345 and 30245 | 18 and 20 | 19 and 19 |
| `PARA_ASIL_TARGET` = 2 | 34483 and 36537, 35082 and 37179 | 19 and 19 | 17 and 18 |

- The deepest paths are those of the table above, the state of the bit engine, and their lockstep copies. They are the logic of the build without safety mechanisms and belong to BUG-007.
- The APB parity check into the start of the bus stage has 16 gates in some mappings and at most 15 in the others. The injection selections are decoded into flops, so they are not part of this path.
- The end of the PEC injection (`o_done_inj_pec`) into the injection control has 16 to 17 gates, before and after the correction.

**State codes.** Synthesis keeps the state codes of the RTL and keeps the compare for unused states (SM-04). A tool that recodes a state machine can remove this compare as logic that is never reached.

## 14. RTL implementation contract

### 14.1 Required coding baseline

REF-004 is the mandatory coding rule. No exception to it is planned. The points below matter most for this IP.

- One module for each `.sv` file, with the same name. The hierarchy is that of section 14.2.
- Ports are `input wire` and `output logic`. Names follow the prefixes `i_`, `o_`, `w_`, `reg_`, `PARA_`, `LPARA_` and `ENUM_ST_`.
- State uses `always_ff` with one clock for each process. Next-state logic is in a separate `always_comb` with a default for every output.
- **No latches** (REQ-RTL-001). The detector uses flops on both edges of SCL and SDA, each edge in its own process.
- Synchronizers are the library modules m_vlsit_afifo_cell_sync and m_vlsit_event_sync. Reset release uses m_vlsit_rst_sync_scan.
- The OR cells that add the holds of the detectors to the SCL enable (one more for the second detector), the AND cells that turn the enables off in scan mode, the scan clock multiplexers, and in a safety build the scan multiplexer for the reset of the lockstep copies are library cells. They are instantiated in m_i2c_top and are not written as RTL logic.
- Flops on SCL and SDA are allowed only in m_i2c_tgt_wake.
- The parity of registers and queues is not removed by synthesis: the integrator keeps these flops (section 14.3).
- **Lockstep** (REQ-SAFE-008): m_i2c_sfty_dcls has one clock and one reset, and all its ports belong to CLK-CORE. It contains no synchronizer and no library clock cell. Synthesis must not merge the two copies (section 14.3).
- Assertions and test code stay outside the RTL files.
- Lint findings are fixed in the RTL. If a finding cannot be removed, its reason is reported.

### 14.2 RTL hierarchy

The hierarchy has 12 modules for this IP: the top, the generated register block and 10 modules that need their own specification. Three of the 10 exist only in a safety build. The top holds connections and the parameter checks only; a parameter check is an instance that exists only in an illegal configuration.

| Module | Responsibility | Parent / instance | Clock/reset domains | Interface | Source | Module specification |
|---|---|---|---|---|---|---|
| m_i2c_top | Structural top: interface, parameters with their checks, connections and instances | None | All | Section 6.2 | top | N/A: this file |
| m_vlsit_csr_i2c | Registers and APB to core crossing | m_i2c_top/u_csr | CLK-APB, CLK-CORE | APB4, fields | generated | N/A: CSR workbook |
| m_i2c_host | Queues, thresholds, interrupts, DMA, parity; separate because it serves both roles | m_i2c_top/u_host | CLK-CORE | Fields, queues | new | [M01](modules/M01_m_i2c_host.md) |
| m_i2c_ctrl_cmd | Command engine; separate because of its state machine and because it is optional | m_i2c_top/u_ctrl_cmd | CLK-CORE | Queues, bit requests | new | [M02](modules/M02_m_i2c_ctrl_cmd.md) |
| m_i2c_ctrl_bit | Bit engine; separate because it holds all bus timing of the controller | m_i2c_top/u_ctrl_bit | CLK-CORE | Bit requests, line requests | new | [M03](modules/M03_m_i2c_ctrl_bit.md) |
| m_i2c_tgt | Target engine, handover and hardware address resolution; separate because it is optional | m_i2c_top/u_tgt | CLK-CORE | Queues, line requests | new | [M04](modules/M04_m_i2c_tgt.md) |
| m_i2c_tgt_wake | Wake-up detector; separate because it has other clocks | m_i2c_top/u_tgt_wake; with `PARA_ASIL_TARGET` = 2 also u_tgt_wake_c | CLK-SCL, CLK-SDA | Pin clocks, hold | new | [M05](modules/M05_m_i2c_tgt_wake.md) |
| m_i2c_pad | Pad stage and bus events; separate because all pad rules are proved here and both roles use it | m_i2c_top/u_pad | CLK-CORE | Pads, filtered lines | new | [M06](modules/M06_m_i2c_pad.md) |
| m_i2c_glue | APB parity check, controller status and joined events; one module for the small logic that belongs to no other block | m_i2c_top/u_glue | CLK-APB, CLK-CORE | APB4, status, events | new | [M07](modules/M07_m_i2c_glue.md) |
| m_i2c_sfty_bus | APB crossing, code check, second read path, check of queue words, action registers and raw interrupt bits, and register copy; separate because it has two clocks and stands between glue logic and register block | m_i2c_top/u_sfty_bus | CLK-APB, CLK-CORE | APB4, codes, register values | new | [M08](modules/M08_m_i2c_sfty_bus.md) |
| m_i2c_sfty_dcls | Second copies and compare; separate so that the border of the lockstep is a module border inside one clock domain | m_i2c_top/u_sfty_dcls | CLK-CORE | Inputs and outputs of the main copies | new | [M09](modules/M09_m_i2c_sfty_dcls.md) |
| m_i2c_sfty_mon | Alarms, injection, watchdogs, pad monitor and detector compare; separate from the logic that it watches | m_i2c_top/u_sfty_mon | CLK-CORE | Events, fields, alarm outputs | new | [M10](modules/M10_m_i2c_sfty_mon.md) |
| m_vlsit_sfifo_top | Synchronous queue | m_i2c_host/u_fifo_* | CLK-CORE | Push and pop | reused | N/A: 002_SyncFIFO, DEP-002 |
| m_vlsit_afifo_cell_sync | Two-flop synchronizer of one bit | m_i2c_top/u_sync_scl, u_sync_sda, u_sync_alert, u_sync_hold, u_sync_hold_c, u_sync_inj; m_i2c_sfty_bus | CLK-CORE, CLK-APB | Bit | reused | N/A: library, DEP-002 |
| m_vlsit_event_sync | Pulse crossing | m_i2c_top/u_apb_event | CLK-APB, CLK-CORE | Pulse | reused | N/A: library, DEP-002 |
| m_vlsit_rst_sync_scan | Reset release with scan bypass | m_i2c_top/u_rst_core, u_rst_apb | CLK-CORE, CLK-APB | Reset | reused | N/A: library, DEP-002 |
| m_vlsit_tie | Tie cells of the version register | m_i2c_top/u_tie | None | Constant | reused | N/A: library, DEP-002 |
| m_vlsit_clk_inv | Inverted SDA clock of the detector; one for each detector | m_i2c_top/u_clk_inv_sda, u_clk_inv_sda_c | CLK-SDA | Clock | reused | N/A: library, DEP-002 |
| VLSIT_CELL_OR2, VLSIT_CELL_AND2, VLSIT_CELL_CKMUX2 | Library cells of the pad enables and of the scan clocks; the clock cells exist once for each detector | m_i2c_top | None | Cell pins | reused | N/A: library, DEP-002 |

### 14.3 Synthesis assumptions

| Item | Value / source |
|---|---|
| Top / source file list | m_i2c_top; one file for each module of section 14.2, the generated register block and the library modules |
| Frontend version and options | SystemVerilog 2017 without vendor extensions; the tool is chosen by the integrator |
| Parameters/configuration | The seven configurations of section 4, and the largest legal value of every size parameter |
| Libraries/corners | Not chosen. The depth limit of section 13.1 replaces a library until then |
| Memory flow | None; all queues are flops |
| Lint rule configuration | Rule checker of REF-004, and a lint tool with all width, latch, clock and unused-signal rules on |
| Cells that must be kept | Library cells of the pad enables, synchronizers, tie cells, all parity flops, and in a safety build both copies of each lockstep pair, the register copy, both detectors and both alarm flops |

## 15. Verification specification

This section is the plan. The testbench is in `verification/env/i2c_v2/`. `verification/docs/dv_spec.md` says which part of the plan has been run; block simulation, formal proofs, coverage and tool analysis of the crossings have not been done.

### 15.1 Scope and strategy

| Level | Content |
|---|---|
| Block simulation | m_i2c_pad, m_i2c_tgt_wake and the address resolution engine alone |
| IP simulation | m_i2c_top with an APB driver, a DMA model, and a bus model with pull-up, rise time, several controllers and targets |
| Protocol compliance | A checker written from REF-001 and REF-002, independent of the RTL |
| Formal | Pad rules, queues, checksum, parity |
| Static checks | Lint, CDC, RDC, rule checker of REF-004 |
| Synthesis checks | Latch report, logic depth, longest path |
| Emulation, silicon | Integrator |

Every random test prints its seed. A second instance of the IP is used as the other side only in addition to the bus model, because two equal designs can share an error.

### 15.2 Requirement-based test plan

| Test ID | Requirements | Scenario / stimulus | Expected result | Test type | Configuration |
|---|---|---|---|---|---|
| TEST-001 | REQ-FUNC-001, REQ-FUNC-002 | Random commands: 0, 1, 2, 4, 5, 255 and 4096 bytes, read and write, with and without STOP, block read | Bus traffic equals the reference model; one response with the right count for each command | Directed, random | CFG-FULL, CFG-CTRL, CFG-MIN |
| TEST-002 | REQ-FUNC-003 | Sm, Fm, Fm+ with 7-bit and 10-bit addresses, rise times from 20 ns to the maximum | All times inside REF-001 table 11 | Directed, with timing checker | CFG-FULL, CFG-MIN |
| TEST-003 | REQ-FUNC-003, REQ-FUNC-008 | Target model and this target stretch SCL in every bit where they may | No bit is lost; the high time restarts after the release | Random | CFG-FULL |
| TEST-004 | REQ-FUNC-004, REQ-FUNC-005 | Second controller starts in the same cycle; loss in every address bit, data bit and acknowledge bit | Lines released in the lost bit; repeat or error 0x3; the other frame is not damaged | Directed, random | CFG-FULL, CFG-CTRL |
| TEST-005 | REQ-FUNC-005 | Device refuses its address 0, 1, `retry_nack` and `retry_nack` + 1 times; bus scan with `nack_go` | Number of frames and response as programmed | Directed | CFG-CTRL |
| TEST-006 | REQ-FUNC-006 | High-speed transfers in both roles, 100 pF and 400 pF models, second controller during the code | Times inside REF-001 table 13; current source as in section 6.5; return to the earlier mode | Directed | CFG-FULL |
| TEST-007 | REQ-FUNC-007 | Ultra Fast-mode writes; read and High-speed commands | Period = low + high; illegal commands give 0x8 | Directed | CFG-FULL |
| TEST-008 | REQ-FUNC-008 | All entries, masks, 10-bit, general call, host address; not enabled addresses | Only enabled addresses answer; right `t_src` | Directed, random | CFG-FULL, CFG-TGT |
| TEST-009 | REQ-FUNC-009 | Acknowledge decision after 0, 1 and many cycles; decision and time-out together | SCL low until the decision; the time-out wins | Directed | CFG-TGT |
| TEST-010 | REQ-FUNC-010 | Wake-up with clock start times from 0 to 100 us; frame for another device; STOP in every bit; START at the time of the arming | No frame lost; no wake-up for other addresses | Directed, stopped clock | CFG-FULL, CFG-TGT |
| TEST-011 | REQ-FUNC-011 | SMBus messages with right and wrong checksum in both roles | Error 0x4 or `t_pec_err` only for the wrong ones | Random | CFG-FULL |
| TEST-012 | REQ-FUNC-012 | Three devices pull the alert line; host notify with arbitration | Lowest address first; the line is released only by the winner | Directed | CFG-FULL |
| TEST-013 | REQ-FUNC-013 | Software model of section 11.2.13 with an ARP controller and three devices, answer time up to 1.1 ms | Each device gets its own address | Directed, random | CFG-FULL |
| TEST-014 | REQ-FUNC-014 | As TEST-013 without software; every command, general and directed, with wrong checksum | Flags and addresses as REF-002 section 6.6 | Directed, random | CFG-SAFE |
| TEST-015 | REQ-ERR-001 | SCL held low by the model, by the empty queue and by the acknowledge decision, for less and for more than the limit | Errors 0x5 and 0x6 only above the limit | Directed | CFG-FULL |
| TEST-016 | REQ-ERR-002 | SDA stuck for 0 to 10 pulses; SCL stuck; long low | `rec_done` up to nine pulses, else `rec_fail` | Directed | CFG-CTRL |
| TEST-017 | REQ-IF-001, REQ-IF-002 | Line monitor in all other tests | No high value is driven outside Ultra Fast-mode; no pulse at an enable | Checker in every test | All |
| TEST-018 | REQ-IF-003 | Each cause by event and by injection; clear in the cycle of a new event | One bit for each cause; no event is lost | Directed | CFG-SAFE |
| TEST-019 | REQ-IF-004 | DMA model with random acknowledge delay on four queues | No overflow or underflow; the request falls one cycle after the acknowledge | Random | CFG-FULL |
| TEST-020 | REQ-CLK-001 | Random clock ratio from 1:12 to 12:1 | Every access completes once | Random, CDC analysis | All |
| TEST-021 | REQ-CLK-002, REQ-RTL-001 | Synthesis of all configurations and of the largest parameters | At most 15 gates in each path; no latch | Synthesis, STA, lint | All |
| TEST-022 | REQ-RESET-001 | Reset at random times, with running and with stopped clocks | All enables 0 without a clock | Directed | All |
| TEST-023 | REQ-PARAM-001 | Every illegal combination of section 4 | Elaboration stops with a message | Elaboration | Illegal sets |
| TEST-024 | REQ-SAFE-001 | One wrong bit in each APB signal and each check bit | Access refused, PSLVERR, event; no register changes | Directed | CFG-SAFE |
| TEST-025 | REQ-SAFE-002, REQ-SAFE-004 | One flipped bit in every queue word and protected register; each bit of `i2c_inj` | Report as in section 12 | Fault injection | CFG-SAFE, CFG-FULL |
| TEST-026 | REQ-SAFE-003 | Section 11.2.16 with traffic of another controller on the pins | The self-test passes; the pads stay released | Directed | CFG-FULL |
| TEST-027 | REQ-CLK-003 | Each bus mode and role at the lowest core clock of section 7.1, with both filter settings, random clock phase and the longest rise and fall times | Full SCL rate as controller; data valid time kept as target | Directed, random | CFG-FULL, CFG-CTRL, CFG-TGT |
| TEST-028 | REQ-SAFE-005 | Flip of each stored bit, repeated, lost and stale words in all six queues | `alm_que_crc` with the right `que_id`; no wrong command or transmit byte on the bus | Fault injection | CFG-ASILB, CFG-ASILD |
| TEST-029 | REQ-SAFE-006, REQ-CLK-001 | Random accesses at clock ratios from 1:12 to 12:1; each bit of address, control, data and code wrong behind the pins; wrong decode and wrong read multiplexer output | Wrong writes never change a register; a wrong answer never has a right code | Random, fault injection | CFG-ASILB, CFG-ASILD |
| TEST-030 | REQ-SAFE-007 | Flip of each register bit and of each bit of the copy; hardware loads and software writes in the same cycle | `alm_csr_shadow` for each flip, none without a flip | Fault injection | CFG-ASILD |
| TEST-031 | REQ-SAFE-008, REQ-SAFE-009 | Stuck-at and flips in both copies of each block; all other tests as background traffic | Alarm bit within 5 cycles and alarm outputs within 7 cycles of the wrong output, right `dcls_grp`; no alarm without a fault | Fault injection | CFG-ASILB, CFG-ASILD |
| TEST-032 | REQ-SAFE-010 | Stuck-at on both enable cells; a line that does not follow | `alm_pad`, safe state | Fault injection | CFG-ASILB, CFG-ASILD |
| TEST-033 | REQ-SAFE-011 | Fault in one detector during a wake-up, for each of the two | The clock is requested by the other one; `alm_wake` | Fault injection, stopped clock | CFG-ASILD |
| TEST-034 | REQ-SAFE-012 | Stopped engine, held SCL and blocked queue with limits of 1 ms, 40 ms and 0 | Error 0xC and `alm_wdt` at the limit; 0 and values above 39 end after 39 to 40 ms | Directed | CFG-ASILB, CFG-ASILD |
| TEST-035 | REQ-SAFE-013, REQ-SAFE-016 | Each alarm alone and two in one cycle; clear in the cycle of a new alarm; stuck-at on each rail; reset | No alarm is lost; rails opposite outside reset; reset outputs follow the resets | Directed, fault injection | CFG-ASILB, CFG-ASILD |
| TEST-036 | REQ-SAFE-014, REQ-SAFE-004 | Section 11.2.17 for every injection; the same without the key and during a frame | Table of 11.2.17; refused requests set `inj_ref` and make no error | Directed | CFG-ASILB, CFG-ASILD |
| TEST-037 | REQ-SAFE-015 | Comparison of the design with `PARA_ASIL_TARGET` = 0 with the RTL before the update | Equal in all configurations | Equivalence check | CFG-FULL, CFG-SAFE, CFG-CTRL, CFG-TGT, CFG-MIN |
| TEST-038 | REQ-SAFE-018 | Each bit of the three queue registers wrong after a write; a write with no strobe, with the strobe of another queue, and a strobe without a write; writes to a full queue; `inj_word`; random writes to all three queues at clock ratios from 1:12 to 12:1 | `alm_bus_edc` for each fault, no other alarm bit from this check; none for a right word and none for `que_ovf` | Fault injection, random | CFG-ASILB, CFG-ASILD |
| TEST-039 | REQ-SAFE-019, REQ-SAFE-006 | Each bit of `i2c_ctrl_act` and `i2c_t_ack`, `i2c_t_wake.arm` and `i2c_t_alert.alert_req`: wrong write data, flip without a write, stuck at 0 and at 1, clear of hardware blocked; a lost write enable for each register that can be written and read; writes of read-only and empty addresses; clears next to writes; random writes at clock ratios from 1:12 to 12:1; `inj_word` with each of the four registers | `alm_bus_edc` for each fault, no other alarm bit from this check; none for right writes, for read-only and for empty addresses | Fault injection, random | CFG-ASILB, CFG-ASILD |
| TEST-040 | REQ-SAFE-019 | Each of the 34 bits of `i2c_irq_raw`, `i2c_t_irq_raw` and `i2c_s_irq_raw`: set by hardware and clear by software, flip in both directions, stuck at 0 and at 1, wrong write data; an event at each cycle distance to a clear; random events and clears at clock ratios from 1:12 to 12:1 | `alm_bus_edc` for each fault, no other alarm bit; none for right events and clears; an event in the cycle of a clear is kept | Fault injection, random | CFG-ASILB, CFG-ASILD |
| TEST-041 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-008 | Clear of the command, transmit and target transmit queue at each cycle around the use of a word | A word is taken only while it is valid; frames, taken commands and responses are equal; the next command is right | Directed | CFG-FULL, CFG-ASILB, CFG-ASILD |
| TEST-042 | REQ-FUNC-008, REQ-FUNC-009 | 10-bit address refused by software, then a repeated START or a STOP and the read header; read header refused, then repeated; 7-bit address between them | No answer and no request after a refused address; a repeated read header is answered | Directed | CFG-FULL, CFG-TGT, CFG-ASILB, CFG-ASILD |
| TEST-043 | REQ-SAFE-010, INV-009 | Safe state while a detector holds SCL: stuck hold, hold of a real wake-up, stuck hold of the second detector | `o_pad_scl_oe` = 0 in the safe state; normal operation after a reset | Fault injection | CFG-ASILB, CFG-ASILD |
| TEST-044 | REQ-SAFE-012 | Hold of SCL that starts at different times inside a millisecond, with limits 1, 39, 40, 63 and 0 | End after N to N + 1 ms, and after at most 40 ms plus some core cycles | Directed | CFG-ASILB, CFG-ASILD |
| TEST-045 | REQ-SAFE-014 | Every injection with every selection of the coding tables of 11.2.17; selections without a compare; the same without the key and in a frame. One run has `PARA_ARP_HW` = 1 for the address resolution engine | Only the selected compare sees the error, once, with the alarm of its checker; no alarm for a selection without a compare or for a refused request | Fault injection | CFG-ASILB, CFG-ASILD |

### 15.3 Assertions and coverage

Assertions are off while the reset of their domain is active. An unknown value on an output enable, a state register or a valid flag is a failure.

| Property / coverage ID | Intent | Requirements | Checker / source set | Acceptance criterion |
|---|---|---|---|---|
| SVA-001 | INV-001: output values are 0 outside Ultra Fast-mode | REQ-IF-001 | m_i2c_pad | Proven |
| SVA-002 | Every pad control is a flop output, or comes from flops through library cells | REQ-IF-002 | m_i2c_pad | Proven |
| SVA-003 | INV-002: SCL is not released while an engine holds it | REQ-FUNC-009, REQ-FUNC-010 | m_i2c_pad | Proven |
| SVA-004 | INV-003: one response for each taken command | REQ-FUNC-002 | m_i2c_ctrl_cmd | Proven |
| SVA-005 | INV-004: SDA changes only while SCL is low, except in START and STOP | REQ-FUNC-003 | m_i2c_ctrl_bit, m_i2c_tgt | Proven |
| SVA-006 | After a loss SDA is released before the next SCL edge | REQ-FUNC-004 | m_i2c_ctrl_bit | Proven |
| SVA-007 | INV-005: no enable is 1 in loopback | REQ-SAFE-003 | m_i2c_pad | Proven |
| SVA-008 | INV-006: no push when full, no pop when empty | REQ-IF-004 | m_i2c_host | Proven |
| SVA-009 | INV-007 and INV-008: one address search at a time; a target that is not addressed is silent | REQ-FUNC-008, REQ-FUNC-010 | m_i2c_tgt | Proven |
| SVA-010 | Any single changed bit of a protected register sets the event | REQ-SAFE-002 | m_i2c_host | Proven |
| SVA-011 | The checksum logic equals the polynomial division of REF-002 | REQ-FUNC-011 | m_i2c_ctrl_cmd, m_i2c_tgt | Proven |
| SVA-012 | Every state register holds a listed state | REQ-RTL-001 | Each state machine | Proven |
| SVA-013 | INV-009: no enable is 1 in the safe state | REQ-SAFE-010, REQ-SAFE-012 | m_i2c_pad | Proven |
| SVA-014 | INV-010: the rails are opposite outside reset | REQ-SAFE-013 | m_i2c_sfty_mon | Proven |
| SVA-015 | INV-011: no select of the register block after a wrong code | REQ-SAFE-006 | m_i2c_sfty_bus | Proven |
| SVA-016 | An alarm bit is cleared only by software or reset | REQ-SAFE-013 | m_i2c_sfty_mon | Proven |
| SVA-017 | No injection without the key or during a frame | REQ-SAFE-014 | m_i2c_sfty_mon | Proven |
| COV-001 | Every transition of section 10.1 | REQ-FUNC-001 to REQ-FUNC-014 | Verification | 100 percent, or a written reason |
| COV-002 | Speed x address type x direction x end reason | REQ-FUNC-001, REQ-FUNC-003, REQ-FUNC-006, REQ-FUNC-007 | Verification | All legal crosses hit |
| COV-003 | Every error of section 12 | REQ-ERR-001, REQ-ERR-002 | Verification | Each one hit |
| COV-004 | Queue levels 0, 1, threshold - 1, threshold, full - 1, full, with push and pop in one cycle | REQ-IF-004 | Verification | All hit |
| COV-005 | Line and toggle coverage of all modules with Source new or top | REQ-SAFE-004 | Verification | Measured first, then a target is agreed |

### 15.4 Formal, CDC, and RDC

| Analysis | Scope | Assumptions / constraints | Evaluation method |
|---|---|---|---|
| Formal | SVA-001 to SVA-017 | Legal settings; SCL and SDA are free inputs | Unbounded proof, or a bound with a written reason |
| CDC | CDC-001 to CDC-014 | CDC-004 values stable while armed; edge order of CDC-008 | Each crossing is matched to its structure; no waiver without a reason. No crossing starts or ends inside m_i2c_sfty_dcls |
| RDC | RST-CORE, RST-APB, RST-WAKE | RST-CORE and RST-APB are asserted together | The detector is armed only on a free bus, so its release has no recovery conflict with SCL |

## 16. DFT and testability

| Topic | Requirement / decision |
|---|---|
| Scan architecture and scan eligibility | Full scan. All flops are eligible, including those on SCL and SDA |
| Scan/test clocks, controls, reset behavior | With `i_dft_scan_mode` = 1 the detector clocks come from `i_clk_dft_scan` and the internal resets from `i_rst_n_dft_scan` |
| Test-mode entry/exit and safe state | The mode changes only in reset. In scan mode all pad output enables are 0 |
| MBIST, memory repair, LBIST | No MBIST, because no memory macro is used. In a safety build the SoC adds a start-up LBIST with at least 90 percent stuck-at coverage (REF-007, AOU-06); the IP contains no LBIST logic |
| Test access, wrappers, test points | None required |
| Clock-gating test enable | The IP contains no clock gate. If synthesis inserts gates, `i_dft_scan_en` drives their test pin |
| ATPG constraints and exclusions | `i_dft_scan_mode` = 1. Falling-edge flops form their own chains or stand at the start of a chain |
| DFT insertion architecture and generated test artifacts | Chosen by the SoC flow; the IP is delivered without scan chains |

Scan mode has priority over all functional controls, and reset has priority over scan mode. The integrator ties the four scan ports to 0, 0, 0 and 1 when scan is not used.

## 17. Physical design and timing integration

### 17.1 Timing constraints and budgets

The IP owner delivers one SDC file, `vlsit_i2c.sdc`, with the constraints of this section. The integrator supplies clock latency, uncertainty, loads and pad delays. The file is `sdc/vlsit_i2c.sdc`. Its names were compared with a synthesized netlist; it has not been read by a timing tool.

#### 17.1.1 Clock and analysis scenarios

| Clock ID | Port / source object | Primary/generated and master | Period, waveform, phase / ratio | Latency / uncertainty / transition | Clock group / mode | Constraint source |
|---|---|---|---|---|---|---|
| CLK-CORE | `i_clk_core` | Primary | 1.667 ns, 50 percent | SoC; 0.30 ns total margin in ASM-003 | Asynchronous to all, functional | `vlsit_i2c.sdc` |
| CLK-APB | `i_clk_apb` | Primary | 1.667 ns, 50 percent | SoC | Asynchronous to all, functional | `vlsit_i2c.sdc` |
| CLK-SCL | `i_pad_scl` | Primary | 1000 ns, high time 260 ns | SoC | Asynchronous to CLK-CORE, functional | `vlsit_i2c.sdc` |
| CLK-SDA | `i_pad_sda` | Primary | 1000 ns, high time 260 ns | SoC | Ordered with CLK-SCL, see EXC-005 | `vlsit_i2c.sdc` |
| CLK-SCAN | `i_clk_dft_scan` | Primary | SoC value | SoC | Exclusive with CLK-SCL and CLK-SDA | SoC |

Setup is checked in the slow corner, hold in all corners. In functional mode `i_dft_scan_mode` = 0 is set as a case; in scan mode it is 1.

#### 17.1.2 Interface timing budgets

| Interface / port group | Direction | Reference clock | External min / max delay | Input transition / output load | IP timing budget | Mode / condition | Constraint source |
|---|---|---|---|---|---|---|---|
| APB4, check and code inputs | Input | CLK-APB | 0 / 50 percent of the period | SoC | 50 percent of the period | Functional | `vlsit_i2c.sdc` |
| APB4, check and code outputs | Output | CLK-APB | 0 / 50 percent of the period | SoC | 50 percent of the period | Functional | `vlsit_i2c.sdc` |
| DMA acknowledges | Input | CLK-CORE | 0 / 50 percent of the period | SoC | 50 percent of the period | Functional | `vlsit_i2c.sdc` |
| Interrupts, alarm outputs, DMA requests, `o_clk_core_idle` | Output | CLK-CORE | 0 / 50 percent of the period | SoC | Directly from a flop | Functional | `vlsit_i2c.sdc` |
| `i_pad_scl`, `i_pad_sda`, `i_pad_alert_n` | Input | None | Asynchronous | Pad | EXC-002 | Functional | `vlsit_i2c.sdc` |
| `i_pad_sda` to flops on SCL | Input | CLK-SCL | Setup 50 ns, hold 0 ns at the pin | Pad | Difference of the two input paths at most 5 ns | Wake-up | REF-001 table 11 |
| `o_pad_*` | Output | CLK-CORE | Difference between SCL and SDA paths at most 2 ns | Up to 550 pF at the pin | At most two library cells after the flop | Functional | `vlsit_i2c.sdc` |

Maximum transition, capacitance and fanout come from the library.

#### 17.1.3 Timing exception inventory

| Exception ID | Type / SDC command | From | Through | To | Value and setup/hold/min/max meaning | Mode / condition | Technical rationale |
|---|---|---|---|---|---|---|---|
| EXC-001 | `set_max_delay` with `set_false_path -hold` | Request, acknowledge and data flops of m_vlsit_csr_i2c, event flop of u_apb_event | None | First flop in the other domain | One period of the receiving clock for requests and acknowledges; two core periods for address, write data and strobes | Functional | CDC-001, CDC-003: data is stable before the request is seen |
| EXC-002 | `set_false_path` | `i_pad_scl`, `i_pad_sda`, `i_pad_alert_n` | None | First flop of the pin synchronizers | No check | Functional | CDC-002: the synchronizer resolves the level |
| EXC-003 | `set_false_path` | Address, mask and enable fields | None | Flops of m_i2c_tgt_wake | No check | Functional | CDC-004: stable before the detector is armed |
| EXC-004 | `set_max_delay` with `set_false_path -hold` | Hold flop and address byte of m_i2c_tgt_wake | None | CLK-CORE flops | One core period | Functional | CDC-006, CDC-007 |
| EXC-005 | `set_max_delay` with `set_false_path -hold` | START and STOP toggles (CLK-SDA) | None | CLK-SCL falling-edge flops | 100 ns | Wake-up | CDC-008: START hold time is at least 260 ns |
| EXC-006 | `set_false_path` | `o_wake_arm` flop | None | Reset pins of m_i2c_tgt_wake | No check | Functional | CDC-005: no SCL edge near the release |
| EXC-007 | `set_multicycle_path` 2 for setup, 1 for hold | Read pointers of the library queues | None | Registered read data of the same queues | Two core periods | Proposal, off by default (`i2c_que_mcp` = 0) | Reads of one queue are at least 4 cycles apart. The IP owner and the integrator must accept it, BUG-007 |
| EXC-008 | `set_max_delay` with `set_false_path -hold` | Toggles, address, data and code flops of m_i2c_sfty_bus | None | First flop in the other domain | One period of the receiving clock for the toggles; two periods for the other flops | Functional, `PARA_ASIL_TARGET` above 0 | CDC-010: data is stable before the toggle is seen |

### 17.2 Physical assumptions

| Topic | Requirement / assumption |
|---|---|
| Floorplan | The pad stage and the detector are placed near the SCL and SDA pads |
| Clock tree | CLK-SCL and CLK-SDA drive about 40 flops (estimate); no balancing against the core clock |
| Pad controls | The flops and the library cells of one pad are placed next to each other |
| Synchronizers | Both flops of a synchronizer are placed next to each other |
| Lockstep copies | In a safety build the two copies of a block, the two detectors and the two alarm flops are placed apart from each other, so that one local defect does not hit both |
| Power intent | One power domain; the integrator adds isolation if the SoC can turn the IP off |
| Physical macros | None |

## 18. Security, safety, and reliability

| Topic | Requirement / rationale | Verification method / expected behavior |
|---|---|---|
| Security boundary and threat assumptions | Required. The bus is not trusted: any device can send any bit pattern. No pattern may lock the IP for longer than the time-outs or write outside the queues | TEST-015, TEST-016, random bus noise |
| Access control / privilege | Required. The IP accepts every APB access, because its non-secure check is off (ASM-004). The SoC interconnect restricts the address range | Review of the integration |
| Secure clearing / zeroization | Limited. A queue clear resets the pointers and not the stored words. The words cannot be read through registers afterwards; scan can still read them | TEST-016 |
| Information leakage / side channels | Data on the bus is not encrypted, as in the bus standards | Review |
| ECC/parity and fault detection | Required with `PARA_DATA_PAR_EN` = 1 and `PARA_APB_PAR_EN` = 1: single bit faults are detected, not corrected | TEST-024, TEST-025, SVA-010 |
| Safety goal / integrity level | With `PARA_ASIL_TARGET` = 0 none is claimed. With `PARA_ASIL_TARGET` = 2 the IP is an element out of context for ASIL D, with 1 for ASIL B, both with the assumed goals of REF-007. The subsection below is generated from the model for the higher level; the ASIL B set reaches SPFM 94.64 percent (limit 90), LFM 97.20 percent (limit 60) and PMHF 0.1394 FIT for its weakest goal and passes as an estimate. The ASIL D set passes as an estimate with little evidence behind it: the lowest SPFM is 99.60 percent for its weakest goal (limit 99), and 99.22 percent as one total over all goals, see OPN-003. Failure rates are placeholders, short pulses in combinational logic are not counted, and no fault campaign has been run | REF-007, TEST-028 to TEST-036, TEST-038 to TEST-040, TEST-043 to TEST-045 |
| Diagnostics, fail-safe state, recovery | Required. Reset releases all lines. In a safety build section 5.1 defines the safe state and section 11.2.18 the recovery. Loopback and fault injection test the detection at start-up | TEST-022, TEST-025, TEST-026 |

**Duties of the SoC in a safety build** (REF-007; the results of the analysis count them):

| Duty | Content | Assumption |
|---|---|---|
| Clock monitor, SM-15 | Watches `i_clk_apb` and `i_clk_core` against an independent clock and gives its alarm within 1 ms | AOU-04 |
| Reset monitor, SM-16 | Watches both reset inputs, `o_rst_n_core_mon` and `o_rst_n_apb_mon` | AOU-05 |
| Start-up LBIST, SM-17 | Runs before the first transfer and at least every 12 h; software then does section 11.2.17 | AOU-06 |
| APB manager | Makes `i_apb_pcode` and the parity, and checks `o_apb_prcode` and the parity of each answer, for both levels | AOU-12 |
| APB time limit | Ends an APB access that gets no PREADY and reports it within 1 ms; the IP does not see this fault, and the results do not count it | AOU-16 |
| Access rights | Lets only the safety software write the registers and queues; the IP does not check who makes an access (ASM-004) | AOU-17 |
| Scan mode | Keeps `i_dft_scan_mode` at 0 in operation; the IP has no alarm for scan mode | AOU-14 |
| Alarm | Connects both rails; equal rails are an alarm | AOU-13 |
| Bus | Uses the PEC, or a check by software, for each safety message; a message with PEC ends within 8 ms | AOU-08, AOU-09 |

<!-- VLSIT_SAFETY_START model=../../safety/i2c_asil_d_safety.json sha256=4e57d013a11283536f6081bd258e12e680a0aa1d7b16e159ed135a90326cbcae -->
### 18.1 Functional safety analysis

Generated by `vlsit_safety_link.py` from the safety model; change the model, not this subsection. Target **ASIL D**, selected configuration **CFG-11 ASIL D set**, evidence level **ESTIMATE**.

The values are estimates from assumed sizes, failure rates or coverages. They support the choice of the architecture and are not evidence for a sign-off.

| Configuration | SPFM permanent | SPFM transient | LFM | PMHF (FIT) | Area | Result | Failed gates |
|---|---|---|---|---|---|---|---|
| CFG-0 No mechanism | 41.25 % | 39.55 % | 84.12 % | 1.5292 | 0.00 % | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF |
| CFG-1 Parity and time-outs only | 61.72 % | 70.55 % | 76.23 % | 0.7393 | 0.00 % | FAIL (estimate) | SPFM permanent, SPFM transient, LFM, PMHF |
| CFG-9 ASIL B set of version 0.4 | 96.18 % | 97.83 % | 96.38 % | 0.1556 | 90.17 % | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF |
| CFG-10 ASIL B set | 96.52 % | 98.06 % | 96.39 % | 0.1393 | 90.17 % | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF |
| CFG-10N ASIL B set, SoC part missing | 96.49 % | 98.03 % | 95.79 % | 0.1412 | 90.17 % | FAIL (estimate) | SPFM permanent, SPFM transient, PMHF |
| CFG-8 ASIL D set of version 0.4 | 99.40 % | 99.45 % | 96.68 % | 0.0442 | 106.35 % | PASS (estimate) | none |
| CFG-11 ASIL D set (selected) | 99.61 % | 99.65 % | 96.68 % | 0.0279 | 106.35 % | PASS (estimate) | none |
| CFG-11N ASIL D set, SoC part missing | 99.58 % | 99.62 % | 96.67 % | 0.0298 | 106.35 % | PASS (estimate) | none |

SPFM is the single-point fault metric, LFM the latent fault metric, PMHF the probabilistic metric for random hardware failures.

| Safety goal | Text | Safe state | FTTI (ms) |
|---|---|---|---|
| SG-01 | The controller shall not deliver wrong data or status without an indication. | error reported, software discards the data | 10 |
| SG-02 | The controller shall not send a wrong or unintended command without an indication. | error reported, bus released, no new command | 10 |
| SG-03 | The target shall not send or accept wrong data without an indication. | error reported, NACK or bus released | 10 |
| SG-04 | The IP shall not block the bus or stop its service without an indication. | error reported, SCL and SDA released | 50 |

| Mechanism | Name | Protects | Hardware | Alarm | Error injection by software | Hardware safety requirement | HDS requirement |
|---|---|---|---|---|---|---|---|
| SM-01 | APB parity | u_glue, u_apb_event, u_tie | no block of its own | alm_apb_par, PSLVERR | i2c_sfty_inj.inj_apb_par with chk_sel (implemented) | HSR-01 | REQ-SAFE-001 |
| SM-02 | Queue word parity | command queue, own logic of u_host, receive queue, response queue, target receive queue, target transmit queue, transmit queue | no block of its own | alm_que_par, error 0xB for a command or transmit word | i2c_inj.inj_que with que_sel (implemented) | HSR-02 | REQ-SAFE-002 |
| SM-03 | Register parity | u_csr | no block of its own | alm_reg_par | i2c_inj.inj_reg with chk_sel (implemented) | HSR-06 | REQ-SAFE-002, REQ-SAFE-007 |
| SM-04 | Illegal state detection | u_ctrl_bit, u_ctrl_cmd, u_sfty_bus, u_tgt | no block of its own | alm_fsm | i2c_sfty_inj.inj_fsm with chk_sel (implemented) | HSR-11 | REQ-SAFE-017 |
| SM-05 | SCL low and extend time-outs | gen_wake, gen_wake_c, u_ctrl_bit, u_ctrl_cmd, u_pad and pin cells, u_tgt | no block of its own | error 0x5 or 0x6, STOP entry of the target | i2c_inj.inj_scl, i2c_sfty_inj.inj_ext (implemented) | HSR-12 | REQ-ERR-001 |
| SM-06 | Packet error code (PEC) | u_ctrl_bit, u_ctrl_cmd, u_pad and pin cells, u_tgt | no block of its own | error 0x4, NACK, PEC result in the STOP entry | i2c_inj.inj_pec with i2c_config.loop_en (implemented) | HSR-04 | REQ-FUNC-011 |
| SM-07 | Queue CRC with sequence count | command queue, own logic of u_host, receive queue, response queue, target receive queue, target transmit queue, transmit queue | no block of its own | alm_que_crc with que_id; a command or transmit word is refused, a word to software is still given | i2c_sfty_inj.inj_que_crc with que_sel (implemented) | HSR-03 | REQ-SAFE-005 |
| SM-08 | Register shadow copy | u_csr | no block of its own | alm_csr_shadow | i2c_sfty_inj.inj_csr_shadow with chk_sel (implemented) | HSR-06 | REQ-SAFE-002, REQ-SAFE-007 |
| SM-09A | Engine lockstep (DCLS) | u_ctrl_bit, u_ctrl_cmd, u_tgt | u_copy_cmd, u_copy_bit, u_copy_tgt, u_sfty_dcls, own logic | alm_dcls_eng with dcls_grp, safe state | i2c_sfty_inj.inj_dcls_eng with chk_sel (implemented) | HSR-07 | REQ-SAFE-008 |
| SM-09B | Host and pad lockstep (DCLS) | own logic of u_host, u_pad and pin cells | u_copy_host, u_copy_pad | alm_dcls_host with dcls_grp, safe state | i2c_sfty_inj.inj_dcls_host with chk_sel (implemented) | HSR-08 | REQ-SAFE-009 |
| SM-10 | Pad output monitor | u_pad and pin cells | no block of its own | alm_pad, safe state | i2c_sfty_inj.inj_pad with chk_sel (implemented) | HSR-09 | REQ-SAFE-010 |
| SM-11 | APB code behind the crossing | u_csr, u_glue, u_apb_event, u_tie, u_sfty_bus | u_sfty_bus | alm_bus_edc, PSLVERR; read errors are seen by the APB manager | i2c_sfty_inj.inj_bus_wr and inj_bus_rd (implemented) | HSR-05 | REQ-SAFE-006 |
| SM-12 | Alarm collector and error injection | latent faults only | u_sfty_mon | o_safety_alarm_p/n, i2c_sfty_raw | all bits of i2c_sfty_inj and i2c_inj with each selection, one after the other (implemented) | HSR-14, HSR-15 | REQ-SAFE-013, REQ-SAFE-014 |
| SM-13 | Transaction watchdogs | command queue, gen_wake, gen_wake_c, own logic of u_host, receive queue, response queue, target receive queue, target transmit queue, transmit queue, u_csr, u_ctrl_bit, u_ctrl_cmd, u_glue, u_apb_event, u_tie, u_pad and pin cells, u_sfty_mon, u_tgt | no block of its own | alm_wdt with wdt_src, error 0xC, both lines released | i2c_sfty_inj.inj_wdt with wdt_sel (implemented) | HSR-13 | REQ-SAFE-012 |
| SM-14 | Duplicate wake-up detector | gen_wake, gen_wake_c | gen_wake_c | alm_wake | i2c_sfty_inj.inj_wake (implemented) | HSR-10 | REQ-SAFE-011 |
| SM-18 | Queue word check | own logic of u_host, u_csr | no block of its own | alm_bus_edc | i2c_sfty_inj.inj_word (implemented) | HSR-18 | REQ-SAFE-018 |
| SM-19 | Action and interrupt register check | u_csr | no block of its own | alm_bus_edc | i2c_sfty_inj.inj_word (implemented) | HSR-19 | REQ-SAFE-019 |
| SM-15 | External clock monitor | u_rst_core, u_rst_apb | no block of its own | SoC clock alarm, not through the IP | by the integrator (AOU-04) | HSR-16 | REQ-SAFE-016 |
| SM-16 | External reset monitor | u_rst_core, u_rst_apb | no block of its own | SoC reset alarm, not through the IP | by the integrator (AOU-05) | HSR-16 | REQ-SAFE-016 |
| SM-17 | External start-up LBIST | latent faults only | no block of its own | SoC self-test result | by the integrator (AOU-06) | HSR-16 | REQ-SAFE-016 |

**Implemented at integration, outside this IP, and credited in the result above:** SM-15 External clock monitor (AOU-04), SM-16 External reset monitor (AOU-05), SM-17 External start-up LBIST (AOU-06). The credit is valid only when the integrator fulfils the named assumption of use. Without it the IP alone has the result PASS, score 93.3.

| Hardware safety requirement | Text | HDS requirement |
|---|---|---|
| HSR-01 | The APB parity check shall refuse an access with a bad setup phase and report it. | REQ-SAFE-001 |
| HSR-02 | Each queue word shall carry a parity bit for each byte from the push to the output stage. | REQ-SAFE-002 |
| HSR-03 | Each queue word shall carry a CRC-8 with a sequence count from the push to the place of use, for PARA_ASIL_TARGET 1 and 2. | REQ-SAFE-005 |
| HSR-04 | The PEC shall be available for each SMBus message of both roles. | REQ-FUNC-011 |
| HSR-05 | Address and data of each APB access shall be checked behind the APB crossing, for PARA_ASIL_TARGET 1 and 2. | REQ-SAFE-006 |
| HSR-06 | The configuration registers shall be protected by parity, and by a second copy for PARA_ASIL_TARGET 2. | REQ-SAFE-002, REQ-SAFE-007 |
| HSR-07 | The engines shall run in lockstep in i_clk_core for PARA_ASIL_TARGET 1 and 2. No synchroniser, clock cell or signal of another clock domain shall be inside. | REQ-SAFE-008 |
| HSR-08 | The control logic of u_host and the pad logic behind the synchronisers shall run in lockstep in i_clk_core for PARA_ASIL_TARGET 2, with the same boundary rule. | REQ-SAFE-009 |
| HSR-09 | The output enables shall be compared behind the last cell with the request of the engine. | REQ-SAFE-010 |
| HSR-10 | The wake-up detector shall exist twice for PARA_ASIL_TARGET 2, and the results shall be compared in i_clk_core. | REQ-SAFE-011 |
| HSR-11 | An unused state code shall end in the first state and raise an event. | REQ-SAFE-017 |
| HSR-12 | The bus time-outs shall release both lines. | REQ-ERR-001 |
| HSR-13 | Watchdogs that software cannot turn off shall end a command, a clock hold and a queue wait after at most 40 ms, plus a reaction of a few core cycles. | REQ-SAFE-012 |
| HSR-14 | Each alarm shall be latched without an enable bit and shall drive o_safety_alarm_p and o_safety_alarm_n with opposite levels. | REQ-SAFE-013 |
| HSR-15 | Software shall be able to inject one error into each checker. The injection needs a key and an idle bus, works once, and shows its armed state. | REQ-SAFE-014 |
| HSR-16 | The SoC shall monitor both clocks and both resets, and shall run LBIST at start-up (AOU-04 to AOU-06). | REQ-SAFE-016 |
| HSR-17 | With PARA_ASIL_TARGET 0 the IP shall behave cycle for cycle like the present RTL. | REQ-SAFE-015 |
| HSR-18 | Each word that software writes to a queue shall be compared at the queue with the held APB access, for PARA_ASIL_TARGET 1 and 2, and this check shall have its own injection. | REQ-SAFE-018 |
| HSR-19 | The action bits of i2c_ctrl_act, i2c_t_ack, i2c_t_wake and i2c_t_alert and the raw interrupt bits shall be compared in every cycle with the value that follows from the held APB access and the sets and clears of the hardware, and an accepted write without a write event shall be reported, for PARA_ASIL_TARGET 1 and 2; this check shall have its own injection. | REQ-SAFE-019 |

Assumptions of use for the integrator:

| ID | Assumption |
|---|---|
| AOU-01 | The integrator confirms SG-01 to SG-04, their ASIL, the FTTI of 10 ms and 50 ms and the IP share of 1 % against the hazard analysis of the item. |
| AOU-02 | Not needed for the safety alarms any more: they are latched in i2c_sfty_raw without an enable (m_i2c_sfty_mon.sv:240). Software still sets i2c_s_irq_en when it wants o_int_safe as a second report. |
| AOU-03 | Software sets the SCL low limit and both extend limits to values above 0 and at most 35 ms. A limit of 0 turns SM-05 off. SM-05 has no alarm bit, so software reads the error in the response and in the STOP entry. |
| AOU-04 | The IP has no clock monitor. The SoC monitors i_clk_apb and i_clk_core at the pins of the IP for stop and for a frequency outside the allowed range, against an independent clock. The alarm comes within 1 ms, goes straight to the fault manager, and covers at least 90 % of the clock faults. The SoC tests the monitor at each start-up. While the core clock is gated on purpose for the wake-up function, the monitor accepts the stop. |
| AOU-05 | The IP has no reset monitor. The SoC monitors both reset inputs and both synchronised resets at o_rst_n_core_mon and o_rst_n_apb_mon. A reset without a request, or a missing reset, raises an alarm within 1 ms that does not pass through the IP. It covers at least 90 % and is tested at each start-up. |
| AOU-06 | The SoC runs LBIST on the IP at each power-up before the first transfer, with a stuck-at coverage of at least 90 % and within 100 ms. Software then injects one error into each checker and reads the alarm back. The time between two such tests is at most 12 h (the assumed multiple-point fault detection interval). Software repeats the injection for each selection of the coding tables in HDS 11.2.17, because one injection tests one compare. |
| AOU-07 | The SoC monitors the supply and the temperature of the IP. This is not in the score, but the lockstep depends on it (DFI-03). |
| AOU-08 | Faults of the wires, the pull-ups and the other devices are outside the IP. Safety messages use the PEC, or software adds its own CRC and message counter to the data. |
| AOU-09 | A safety message with PEC ends within 8 ms, because the PEC is only checked at its end. At 100 kHz this is at most 80 bytes; a longer block is split. |
| AOU-10 | Software reads a safety register of a device back after it wrote it. In Ultra Fast-mode there is no acknowledge, so this mode needs another check. |
| AOU-11 | Software waits for a response with a time limit of 50 ms and treats a missing response as an error. |
| AOU-12 | The APB manager makes and checks the parity. It also makes i_apb_pcode for address, write flag, strobes and write data, and checks o_apb_prcode for address and read data (SM-11). It drives i_apb_pprot right, because PPROT is only in the parity and not in the code. |
| AOU-13 | The SoC connects o_safety_alarm_p and o_safety_alarm_n, treats equal levels as an alarm, and reaches the safe state within the FTTI. After alm_que_crc software discards all received data since the last good check, because a wrong received word is still given to software. After an alarm of the wake detector pair the wake-up still worked, but one detector is broken: software stops the use of the wake-up function until the next start-up test passes. Before software clears an alarm of the safe state it turns the wake detector off (i2c_t_wake.arm = 0); if SCL then stays low it resets the core. |
| AOU-14 | i_dft_scan_mode is tied to 0 in the mission mode by logic that a single fault cannot switch without an alarm. |
| AOU-15 | The lifetime is 10 000 operating hours. |
| AOU-16 | The APB manager or the interconnect ends an access that gets no PREADY and reports it to the fault manager within 1 ms. The IP does not see this fault. It is not credited in the score. |
| AOU-17 | The IP does not check who makes an APB access (ASM-004 of the HDS). The SoC lets only the safety software write the registers and queues, or treats all software that can write them as software of the same ASIL. |

Open recommendations:

| ID | Priority | Finding | Change | Status |
|---|---|---|---|---|
| REC-11 | must | The IP cannot see a failed clock or reset, and this function stays outside the IP by decision. | SoC integrator: build SM-15, SM-16 and SM-17 as in AOU-04 to AOU-06. The IP part is done: both synchronised resets are outputs (m_i2c_top.sv:132). | proposed |
| REC-12 | should | The PEC is optional for each command, and it is checked only at the end of the message. | Software uses the PEC for each safety message and keeps the message within 8 ms (AOU-08, AOU-09). | proposed |
| REC-15 | should | An APB access that never gets PREADY is not seen by the IP. The bus stage reports only an unused state (m_i2c_sfty_bus.sv:553). | SoC integrator: time limit for each APB access (AOU-16). | proposed |

Details: [Safety model](../../safety/i2c_asil_d_safety.json), [Safety specification](../../safety/i2c_asil_d_safety_spec.md), [FMEDA workbook](../../safety/i2c_asil_d_fmeda.xlsx), [Protection diagrams](../../safety/i2c_asil_d_safety.drawio).
<!-- VLSIT_SAFETY_END -->

## 19. Requirement-to-verification traceability

The entries are the plan. The simulation tests that exist and their results are in section 2.6 of `verification/docs/dv_spec.md`.

| Requirement ID | RTL module/location | Test/property | Verification method / analysis | Configuration |
|---|---|---|---|---|
| REQ-FUNC-001 | m_i2c_ctrl_cmd, m_i2c_host | TEST-001, TEST-041, COV-001, COV-002 | Directed, random | CFG-CTRL, CFG-FULL, CFG-MIN |
| REQ-FUNC-002 | m_i2c_ctrl_cmd | TEST-001, TEST-041, SVA-004, COV-001 | Directed, random, formal | CFG-CTRL, CFG-FULL, CFG-MIN |
| REQ-FUNC-003 | m_i2c_ctrl_bit, m_i2c_ctrl_cmd | TEST-002, TEST-003, SVA-005, COV-001, COV-002 | Directed, with timing checker, Random, formal | CFG-FULL, CFG-MIN |
| REQ-FUNC-004 | m_i2c_ctrl_bit | TEST-004, SVA-006, COV-001 | Directed, random, formal | CFG-CTRL, CFG-FULL |
| REQ-FUNC-005 | m_i2c_ctrl_cmd | TEST-004, TEST-005, COV-001 | Directed, random | CFG-CTRL, CFG-FULL |
| REQ-FUNC-006 | m_i2c_ctrl_cmd, m_i2c_ctrl_bit, m_i2c_pad, m_i2c_tgt | TEST-006, COV-001, COV-002 | Directed | CFG-FULL |
| REQ-FUNC-007 | m_i2c_ctrl_cmd, m_i2c_ctrl_bit, m_i2c_pad | TEST-007, COV-001, COV-002 | Directed | CFG-FULL |
| REQ-FUNC-008 | m_i2c_tgt | TEST-003, TEST-041, TEST-042, TEST-008, SVA-009, COV-001 | Random, Directed, formal | CFG-FULL, CFG-TGT |
| REQ-FUNC-009 | m_i2c_tgt | TEST-009, TEST-042, SVA-003, COV-001 | Directed, formal | CFG-TGT |
| REQ-FUNC-010 | m_i2c_tgt_wake, m_i2c_tgt, m_i2c_pad | TEST-010, SVA-003, SVA-009, COV-001 | Directed, stopped clock, formal | CFG-FULL, CFG-TGT |
| REQ-FUNC-011 | m_i2c_ctrl_cmd, m_i2c_tgt | TEST-011, SVA-011, COV-001 | Random, formal | CFG-FULL |
| REQ-FUNC-012 | m_i2c_tgt, m_i2c_pad | TEST-012, COV-001 | Directed | CFG-FULL |
| REQ-FUNC-013 | m_i2c_tgt | TEST-013, COV-001 | Directed, random | CFG-FULL |
| REQ-FUNC-014 | m_i2c_tgt | TEST-014, COV-001 | Directed, random | CFG-SAFE |
| REQ-ERR-001 | m_i2c_pad, m_i2c_ctrl_bit, m_i2c_tgt | TEST-015, COV-003 | Directed | CFG-FULL |
| REQ-ERR-002 | m_i2c_ctrl_cmd, m_i2c_ctrl_bit | TEST-016, COV-003 | Directed | CFG-CTRL |
| REQ-IF-001 | m_i2c_pad | TEST-017, SVA-001 | Checker in every test, formal | All |
| REQ-IF-002 | m_i2c_pad | TEST-017, SVA-002 | Checker in every test, formal | All |
| REQ-IF-003 | m_i2c_host | TEST-018 | Directed | CFG-SAFE |
| REQ-IF-004 | m_i2c_host | TEST-019, SVA-008, COV-004 | Random, formal | CFG-FULL |
| REQ-CLK-001 | m_vlsit_csr_i2c | TEST-020 | Random, CDC analysis | All |
| REQ-CLK-002 | All modules | TEST-021 | Synthesis, STA, lint | All |
| REQ-CLK-003 | m_i2c_pad, m_i2c_ctrl_bit, m_i2c_tgt | TEST-027 | Directed, random | CFG-CTRL, CFG-FULL, CFG-TGT |
| REQ-RESET-001 | m_i2c_pad | TEST-022 | Directed | All |
| REQ-PARAM-001 | m_i2c_top | TEST-023 | Elaboration | Illegal sets |
| REQ-RTL-001 | All modules | TEST-021, SVA-012 | Synthesis, STA, lint, formal | All |
| REQ-SAFE-001 | m_i2c_glue | TEST-024 | Directed | CFG-SAFE |
| REQ-SAFE-002 | m_i2c_host | TEST-025, SVA-010 | Fault injection, formal | CFG-FULL, CFG-SAFE |
| REQ-SAFE-003 | m_i2c_pad | TEST-026, SVA-007 | Directed, formal | CFG-FULL |
| REQ-SAFE-004 | m_i2c_host | TEST-025, COV-005 | Fault injection | CFG-FULL, CFG-SAFE |
| REQ-SAFE-005 | m_i2c_host, m_i2c_ctrl_cmd, m_i2c_tgt | TEST-028 | Fault injection | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-006 | m_i2c_sfty_bus | TEST-029, SVA-015 | Random, fault injection, formal | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-007 | m_i2c_sfty_bus | TEST-030 | Fault injection | CFG-ASILD |
| REQ-SAFE-008 | m_i2c_sfty_dcls | TEST-031 | Fault injection, CDC analysis | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-009 | m_i2c_sfty_dcls | TEST-031 | Fault injection, CDC analysis | CFG-ASILD |
| REQ-SAFE-010 | m_i2c_sfty_mon, m_i2c_pad | TEST-032, TEST-043, SVA-013 | Fault injection, formal | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-011 | m_i2c_tgt_wake, m_i2c_sfty_mon | TEST-033 | Fault injection, stopped clock | CFG-ASILD |
| REQ-SAFE-012 | m_i2c_sfty_mon | TEST-034, TEST-044, SVA-013 | Directed, formal | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-013 | m_i2c_sfty_mon | TEST-035, SVA-014, SVA-016 | Directed, fault injection, formal | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-014 | m_i2c_sfty_mon, m_i2c_host, m_i2c_ctrl_bit, m_i2c_tgt, m_i2c_glue, m_i2c_sfty_bus, m_i2c_sfty_dcls | TEST-036, TEST-045, SVA-017 | Directed, formal | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-015 | All modules | TEST-037 | Equivalence check | CFG-FULL, CFG-SAFE, CFG-CTRL, CFG-TGT, CFG-MIN |
| REQ-SAFE-016 | m_i2c_top | TEST-035 | Directed | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-017 | Each state machine | TEST-025, TEST-036, SVA-012 | Fault injection, formal | All |
| REQ-SAFE-018 | m_i2c_sfty_bus, m_i2c_host | TEST-038, TEST-036 | Fault injection, random | CFG-ASILB, CFG-ASILD |
| REQ-SAFE-019 | m_i2c_sfty_bus | TEST-039, TEST-040, TEST-036 | Fault injection, random | CFG-ASILB, CFG-ASILD |

## 20. Assumptions, dependencies, and decisions

| ID | Type | Assumption / dependency / unresolved decision | Technical impact / version / configuration | Resolution / status |
|---|---|---|---|---|
| ASM-001 | Assumption | The systems, example products and numbers of section 1.4 are proposed by the author. | They set the queue sizes and the test workloads | Accepted by the user 2026-12-24 |
| ASM-002 | Assumption | The target needs 10 core cycles plus the filter length from a falling edge of SCL to its SDA pin, and the controller needs 5 cycles plus the filter length in addition to its low time. | The lowest core clocks of section 7.1 | Confirmed by simulation 2026-12-25: test 17 passes at the lowest clocks of section 7.1 |
| ASM-003 | Assumption | 0.30 ns covers clock-to-Q, setup and uncertainty at 600 MHz. | Time for each gate in 13.1 | Open: replace when a library is chosen |
| ASM-004 | Assumption | Error responses are always on and the non-secure check is always off, so the IP has no ports for them. | Section 11.4 | Accepted by the user 2026-12-24 |
| ASM-005 | Assumption | The default of `PARA_ARP_HW` is 0. The user asked for both variants and did not name a default. | CFG-FULL uses software, CFG-SAFE hardware | Accepted by the user 2026-12-24 |
| ASM-006 | Assumption | The defaults of the queue depths and the queue parity are chosen by the author. | Area of section 13 | Accepted by the user 2026-12-24 |
| ASM-007 | Assumption | The application of FEAT-013 in section 1.4, the reset observation outputs, and the detail choices of DEC-028 are proposed by the author. | Sections 1.4, 6.2 and 11 | Accepted by the user 2026-12-26 |
| DEP-001 | Dependency | Pads meet section 6.5. | Electrical compliance; wake-up needs the analog filter | Integrator |
| DEP-002 | Dependency | Library modules of `000_Common` and `002_SyncFIFO`: m_vlsit_sfifo_top, m_vlsit_afifo_cell_sync, m_vlsit_event_sync, m_vlsit_rst_sync_scan, m_vlsit_tie, m_vlsit_clk_inv, VLSIT_CELL_OR2, VLSIT_CELL_AND2, VLSIT_CELL_CKMUX2. | Names and versions are fixed when the RTL starts | Checked 2026-12-25: all modules exist and are used unchanged |
| DEP-003 | Dependency | APB-CSR-Generator builds the register block with the event sideband. | Section 11 | Generated 2026-12-25 into `rtl/csr/`. The workbook option `Register Event Sideband` = 1 is needed |
| DEC-001 | Decision | Version 2.0 is a new design with a new register map. Drivers of the older RTL do not work with it. | The RTL of version 2.0 has replaced the older RTL in `rtl/`. The older RTL is in the git history | Decided by the user 2026-12-24 |
| DEC-002 | Decision | Command queue, separate transmit and receive queues, and a response queue. | One interrupt for each transfer | Decided by the user 2026-12-24 |
| DEC-003 | Decision | SMBus and PMBus, High-speed and Ultra Fast-mode, the advanced target with wake-up, and the safety functions are all part of the IP. | Each group can be left out by a parameter | Decided by the user 2026-12-24 |
| DEC-004 | Decision | The target samples the bus with the core clock; a detector clocked by SCL is used only for wake-up. | Lowest core clocks of section 7.1 | Decided by the user 2026-12-24 |
| DEC-005 | Decision | Core clock and APB clock up to 600 MHz, asynchronous, fewer than 16 gates. | Section 13 | Decided by the user 2026-12-24 |
| DEC-006 | Decision | Names follow REF-004, with the prefix `i2c`. | All names | Decided by the user 2026-12-24 |
| DEC-007 | Decision | Hierarchy of 8 modules, 6 of them with a module specification. | Section 14.2 | Decided by the user 2026-12-24 |
| DEC-008 | Decision | The parameter `PARA_ARP_HW` selects address resolution by software or by hardware. The software flow is part of this specification. | Sections 11.2.13 and 11.2.14 | Decided by the user 2026-12-24 |
| DEC-009 | Decision | Waveform plan of 26 figures and corner cases. | Section 10.3; the author chose WF-027 to WF-031 as corner cases | Decided by the user 2026-12-24 |
| DEC-010 | Decision | START and STOP detection, bus busy and the low timer are in the pad stage. | One copy for both roles | Author choice 2026-12-24 |
| DEC-011 | Decision | The engine halts after an error until software resumes. | A message that has failed in the middle is not continued | Author choice 2026-12-24 |
| DEC-012 | Decision | The target does not answer the Device ID read of REF-001 and has no Ultra Fast-mode. | Section 2.3 | Author choice 2026-12-24 |
| DEC-015 | Decision | The architecture stays as it is. The lowest core clock is given for each bus mode and role, and the earlier rule of 20 times the SCL rate is removed. | Section 7.1, REQ-CLK-003 | Decided by the user 2026-12-24 |
| DEC-016 | Decision | The reset values of `fs_flt` and `hs_flt` are 31 and 7, one cycle more than 50 ns and 10 ns at 600 MHz, so that every shorter spike is removed. | `i2c_pad`, section 7.1 | Decided by the user 2026-12-24 |
| DEC-014 | Decision | The module specifications add 16 waveforms: MWF-01 and MWF-02 in M01 to M06 and MWF-01 in M07 to M10. | They show functions inside a module that WF-001 to WF-031 do not show | Author choice 2026-12-24 |
| DEC-013 | Decision | The deliverable is Markdown only. | No DOCX or PDF | Decided by the user 2026-12-24 |
| DEC-018 | Decision | Host: queue words pass a write stage and a checked output stage. Capacity, parity event and hardware loads are fixed. | Module file M01, section 11 | Author choice 2026-12-25 |
| DEC-019 | Decision | Command engine: order after illegal commands, recovery, abort and repeats are fixed. | Module file M02, section 11 | Author choice 2026-12-25 |
| DEC-020 | Decision | Bit engine: an extend time-out releases both lines at once; a disturbed START or STOP counts as a lost arbitration. | Module file M03, section 11 | Author choice 2026-12-25 |
| DEC-021 | Decision | Target: late decisions, options changed during a wait, and the address types of the resolution protocol are fixed. | Module file M04, section 11 | Author choice 2026-12-25 |
| DEC-022 | Decision | Detector: the first byte of a 10-bit read and the alert response address do not wake the core. | Module file M05, section 11 | Author choice 2026-12-25 |
| DEC-023 | Decision | Pad stage: bus busy covers the bus free time, and the free timer reloads while both roles are off. | Module file M06, section 11 | Author choice 2026-12-25 |
| DEC-024 | Decision | Top: the APB parity is checked in the APB clock before the register block (in m_i2c_glue since DEC-025), and an illegal parameter stops the elaboration through a module that does not exist (`m_i2c_illegal_*`). | Sections 4 and 11.4 | Author choice 2026-12-25 |
| DEC-025 | Decision | The logic of the top moved without a change into the new module m_i2c_glue, so that the top holds connections only. This adds one module to DEC-007. The other modules are not changed. | Sections 5 and 14.2, module file M07. Equivalence with the old top was proved in 7 configurations | Requested by the user 2026-12-25 |
| DEC-017 | Decision | After an extend time-out both lines are released at once and no STOP is sent. | Row ERR-006 of section 12 now agrees with OP-008 and the RTL (BUG-008) | Decided by the user 2026-12-25 |
| DEC-026 | Decision | The parameter `PARA_ASIL_TARGET` selects no safety set, the ASIL B set (CFG-5 of REF-007) or the ASIL D set (CFG-4 of REF-007). Three modules are added: m_i2c_sfty_bus, m_i2c_sfty_dcls, m_i2c_sfty_mon. | Sections 4, 5.1, 8 and 14.2 | Decided by the user 2026-12-26 |
| DEC-027 | Decision | SM-11 uses an own APB crossing in front of the register block, because the generated block neither shows the write data behind its crossing nor delays an access. | CDC-010; the register block works with one clock in a safety build | Decided by the user 2026-12-26 |
| DEC-028 | Decision | Details of the safety logic: the key value, the start value 0xFF of the codes, the place of the second read path in m_i2c_sfty_bus, error 0xC, limits in steps of 1 ms, and the safe state that ends with the clear of its alarms. | Sections 5.1, 9 and 11 | Author choice 2026-12-26 |
| DEC-029 | Decision | The pin synchronizers, output cells and scan clock cells move from m_i2c_pad, and the synchronizer of the detector hold from m_i2c_tgt, to the top as instances. The lockstep then has no other clock inside. | Section 14.2, module files M04 and M06; the inverted scan mode for the output cells is the new output `o_scan_off` of m_i2c_pad, and in a safety build the detector byte is taken in m_i2c_sfty_mon, so the top keeps connections only. The function does not change (TEST-037) | Follows from the user rule of 2026-12-25 on lockstep |
| DEC-030 | Decision | The waveform plan gets WF-032 to WF-043: 8 figures and 4 corner cases for the safety builds. | Section 10.3 | Decided by the user 2026-12-26 |
| DEC-031 | Decision | `i2c_version` stays 2.0. Software finds the safety level in `i2c_cap.asil`. | Section 11 | Decided by the user 2026-12-26 |
| DEC-032 | Decision | The queue word check SM-18 is added. It closes the gap between SM-11 and SM-07 that version 0.2 of REF-007 found. The sets of DEC-026 with SM-18 are CFG-9 (ASIL B) and CFG-8 (ASIL D). | REQ-SAFE-018; REC-14 of REF-007 | Decided by the user 2026-12-28 |
| DEC-033 | Decision | Details of SM-18: it is built for both levels; it uses the write stage of the queue and no new output of m_i2c_host; it shares `alm_bus_edc` with SM-11, so no alarm bit is added; it reports and does not remove the word; its injection is `i2c_sfty_inj.inj_word`, bit 12. | Sections 5.1, 10.3, 11 and 12, module files M08 and M10 | Author choice 2026-12-28 |
| DEC-034 | Decision | The check of the two action registers `i2c_ctrl_act` and `i2c_t_ack` (SM-19) and the report of a missing write event (SM-11) are added. | REQ-SAFE-019; REC-16 of REF-007 | Decided by the user 2026-12-28 |
| DEC-035 | Decision | Details of SM-19: it is built for both levels; it compares in every cycle and not only after a write; it shares `alm_bus_edc` and the injection `inj_word`, so the register map does not change; it reports and does not stop the action. The missing write event is found for the 40 registers that can be written and read, because their decoder already exists in the second read path. `i2c_sfty_key` is left out: a lost key write leaves the lock closed, which software sees in `key_open`. | Sections 5.1, 10.3 and 12, module file M08 | Author choice 2026-12-28 |
| DEC-036 | Decision | SM-19 also checks `i2c_t_wake.arm`, `i2c_t_alert.alert_req` and the raw interrupt bits. | REQ-SAFE-019; REC-18 of REF-007 | Decided by the user 2026-12-28 |
| DEC-037 | Decision | Details: the raw interrupt bits get an expected value that is made again in every cycle, and not a copy that lives on its own. It needs the same 34 flops, it finds a changed, lost or stuck bit in the same way, and an error in the check itself does not stay. The bits share the compare flop, `alm_bus_edc` and `inj_word` of SM-19, so the register map does not change. A write of a raw interrupt register does not use up `inj_word`, because an interrupt routine can make it at any time. | Sections 5.1, 10.3, 11 and 12, module file M08 | Author choice 2026-12-28 |
| DEC-038 | Decision | The longest watchdog limit is 39, so the time stays at most 40 ms. Not chosen: a largest limit of 38, which also covers the reaction of some core cycles but takes 1 ms from software. | REQ-SAFE-012; BUG-014 | Decided by the user 2026-12-29 |
| DEC-039 | Decision | The safe state also blocks the hold of the wake detectors, in front of the last cells of the SCL enable. Software turns the detector off before it clears the alarm. | INV-009; BUG-013, REC-17 of REF-007 | Decided by the user 2026-12-29 |
| DEC-040 | Decision | A word of a queue is used only while it is valid. A 10-bit address belongs to an entry only after an ACK; a refused read header keeps the owner, so the controller can repeat it. | REQ-FUNC-001, 002, 008, 009; BUG-012, BUG-015 | Decided by the user 2026-12-29 |
| DEC-041 | Decision | One field `i2c_sfty_inj.chk_sel` selects the compare for all injections, and `que_sel` also selects the queue of `inj_que`. Value 0 keeps the compare of the older RTL. Not chosen: an own field for each injection, which needs more register bits although only one injection runs at a time; a limit of REQ-SAFE-014 that leaves the other compares to the LBIST. | REQ-SAFE-014; BUG-018, REC-08 of REF-007 | Decided by the user 2026-12-30 |
| OPN-001 | Closed | The RTL, the SDC file and the generated register block contain FEAT-013. | None | Closed 2026-12-26 |
| OPN-002 | Closed | REF-007 is written again from the RTL of 2026-12-27 (version 0.2). It has the read code in m_i2c_sfty_bus and the sizes of the RTL scan. | None | Closed 2026-12-27 |
| OPN-003 | Open | The estimate for ASIL D rests on inputs that are not confirmed. With SM-18 and SM-19 in the RTL each goal passes; the lowest SPFM of the weakest goal is 99.60 percent against 99. The function alone, without the hardware of the mechanisms, reaches 98.59 percent; with equal shares for all failure modes of a block the result is 98.14 percent; the total over all goals is 99.22 percent. Short pulses in combinational logic are not counted; the ASIL D set passes only while their rate is at most about 83 FIT per million gates. No failure rate of a foundry, no size after synthesis and no measured coverage exists. | OI-14 and OI-16 to OI-18 of REF-007: review the goals of each failure mode, get the rates of the foundry, count the redundant cells in the netlist, and measure the coverage of SM-07 and SM-08 first. | Before a claim for ASIL D |
| OPN-004 | Closed | The injections reach every compare of SM-01 to SM-04 and SM-08 to SM-10 (`chk_sel`, `que_sel`; DEC-041). The text before this change named 21 registers without an injection; the RTL had 24, because it reached the seven registers 9 to 15 only. | None | Closed 2026-12-30 |

## 21. Glossary

| Term / acronym | Definition |
|---|---|
| ARA | Alert response address, 0x0C |
| ARP | Address resolution protocol of SMBus |
| CDC, RDC | Clock domain crossing, reset domain crossing |
| ASIL | Automotive safety integrity level of ISO 26262, A to D |
| Controller | Device that makes SCL and starts a transfer; older texts say master |
| CRC | Cyclic redundancy check |
| CSR | Control and status register |
| DCLS | Dual-core lockstep: two equal copies of a block whose outputs are compared |
| Fm, Fm+ | Fast-mode (400 kHz), Fast-mode Plus (1 MHz) |
| Frame | Everything from a START to the STOP |
| FTTI | Fault tolerant time interval: longest time from a fault to a hazard |
| Hs | High-speed mode, up to 3.4 MHz |
| LBIST | Logic built-in self-test |
| Safe state | All pad output enables are 0, section 5.1 |
| PEC | Packet error code, the checksum byte of SMBus |
| PMBus | Power management bus; it uses SMBus as transport |
| SCL, SDA | Clock line and data line of the bus |
| Sm | Standard-mode, 100 kHz |
| SMBus | System management bus |
| Sr | Repeated START |
| Stretching | A device holds SCL low to get more time |
| Target | Device that is addressed by a controller; older texts say slave |
| UDID | Unique device identifier of SMBus, 128 bits |
| UFm | Ultra Fast-mode, write only, 5 MHz |

## 22. References used to shape this template

This specification uses the VLSIT ASIC IP design specification template. Its structure follows common practice for IP documents: requirements with identifiers, one source for registers, and a trace from each requirement to its test. The earlier design in this repository and public descriptions of other I2C controllers were studied for the feature list; no text or code was copied.

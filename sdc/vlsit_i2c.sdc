# vlsit_i2c.sdc - timing constraints of the I2C controller 2.0, top module m_i2c_top.
# Source: specification section 17.1; EXC numbers are those of table 17.1.3.
# Units: ns. The integrator sets the uncertainty, the latency, the loads and the input transitions.
# When m_i2c_top is not the current design, replace the ports by the nets that drive them.
# State of this file: object names were compared with the netlist of a generic synthesis, those of
# EXC-008 with the RTL only. It has not been run in a timing tool, because none was available.

# ---- Build and clock values. Change them to match the integration.
set i2c_t_core   1.667 ;# period of i_clk_core
set i2c_t_apb    1.667 ;# period of i_clk_apb
set i2c_has_wake 1     ;# PARA_EN_WAKE
set i2c_asil     0     ;# PARA_ASIL_TARGET
set i2c_que_mcp  0     ;# 1 = use EXC-007, after the IP owner and the integrator have accepted it

# ---- Registers by the end of their hierarchical name. Synthesis adds _reg to the name of a flop.
proc i2c_regs {name} { return [get_cells -hierarchical -filter "full_name =~ *${name}_reg*"] }

# ---- Clocks
create_clock -name CLK_CORE -period $i2c_t_core [get_ports i_clk_core]
create_clock -name CLK_APB  -period $i2c_t_apb  [get_ports i_clk_apb]
if {$i2c_has_wake} {
  # SCL is high for 260 ns at least. The detector uses both edges.
  create_clock -name CLK_SCL -period 1000 -waveform {0 260} [get_ports i_pad_scl]
  create_clock -name CLK_SDA -period 1000 -waveform {0 260} [get_ports i_pad_sda]
}

# ---- Functional mode
set_case_analysis 0 [get_ports i_dft_scan_mode]
set_case_analysis 0 [get_ports i_dft_scan_en]

# ---- Interfaces: half of the period is outside the IP
set i2c_apb_in [get_ports {i_apb_psel i_apb_penable i_apb_pwrite i_apb_paddr* i_apb_pwdata* i_apb_pstrb* i_apb_pprot* i_apb_pctrlchk i_apb_pselchk i_apb_penablechk i_apb_pcode*}]
set_input_delay  -clock CLK_APB -max [expr {0.5 * $i2c_t_apb}] $i2c_apb_in
set_input_delay  -clock CLK_APB -min 0 $i2c_apb_in
set_output_delay -clock CLK_APB -max [expr {0.5 * $i2c_t_apb}] [get_ports {o_apb_*}]
set_output_delay -clock CLK_APB -min 0 [get_ports {o_apb_*}]
set_input_delay  -clock CLK_CORE -max [expr {0.5 * $i2c_t_core}] [get_ports {i_dma_*}]
set_input_delay  -clock CLK_CORE -min 0 [get_ports {i_dma_*}]
set_output_delay -clock CLK_CORE -max [expr {0.5 * $i2c_t_core}] [get_ports {o_int_* o_dma_* o_clk_core_idle o_safety_alarm_*}]
set_output_delay -clock CLK_CORE -min 0 [get_ports {o_int_* o_dma_* o_clk_core_idle o_safety_alarm_*}]

# Pads: from the flop to the pin through two library cells at most, equal within 2 ns
set_max_delay 2.0 -to [get_ports {o_pad_*}]
set_min_delay 0.0 -to [get_ports {o_pad_*}]

# ---- EXC-002: the pin synchronizers resolve the levels
set_false_path -from [get_ports {i_pad_scl i_pad_sda i_pad_alert_n}] -to [get_clocks CLK_CORE]

# ---- Resets: the assertion is asynchronous; the release is timed from the reset synchronizers
set_false_path -from [get_ports {i_rst_n_core i_rst_n_apb}]
# The reset outputs are asynchronous for their receiver.
set_false_path -to [get_ports {o_rst_n_core_mon o_rst_n_apb_mon}]

# ---- EXC-001: register access between the APB clock and the core clock
# Request, acknowledge and event toggles: one period of the receiving clock.
set_max_delay $i2c_t_core -from [get_clocks CLK_APB] -to [get_clocks CLK_CORE]
set_max_delay $i2c_t_apb  -from [get_clocks CLK_CORE] -to [get_clocks CLK_APB]
set_false_path -hold -from [get_clocks CLK_APB] -to [get_clocks CLK_CORE]
set_false_path -hold -from [get_clocks CLK_CORE] -to [get_clocks CLK_APB]
# Address, data and strobes change together with the request. The core uses them when the request
# has passed two flops, so they have two core periods.
if {$i2c_asil == 0} {
  foreach i2c_r {reg_addr reg_wdata reg_wstrb} {
    set_max_delay [expr {2 * $i2c_t_core}] -from [i2c_regs u_csr*$i2c_r] -to [get_clocks CLK_CORE]
  }
} else {
  # ---- EXC-008: the safety build has its own crossing in m_i2c_sfty_bus instead. The toggles have the
  # one period from above. The held access and the held answer are stable before their toggle is seen.
  set_max_delay [expr {2 * $i2c_t_core}] -from [i2c_regs u_sfty_bus*reg_acc] -to [get_clocks CLK_CORE]
  foreach i2c_r {reg_ans_slverr reg_ans_data reg_ans_code} {
    set_max_delay [expr {2 * $i2c_t_apb}] -from [i2c_regs u_sfty_bus*$i2c_r] -to [get_clocks CLK_APB]
  }
}

if {$i2c_has_wake} {
  # ---- EXC-003, EXC-006: settings and arming are stable before SCL can move
  set_false_path -from [get_clocks CLK_CORE] -to [get_clocks {CLK_SCL CLK_SDA}]
  # ---- EXC-004: hold flag and address byte, one core period
  set_max_delay $i2c_t_core -from [get_clocks {CLK_SCL CLK_SDA}] -to [get_clocks CLK_CORE]
  set_false_path -hold -from [get_clocks {CLK_SCL CLK_SDA}] -to [get_clocks CLK_CORE]
  # ---- EXC-005: START and STOP toggles are sampled at the next falling edge of SCL
  set_max_delay 100 -from [get_clocks CLK_SDA] -to [get_clocks CLK_SCL]
  set_false_path -hold -from [get_clocks CLK_SDA] -to [get_clocks CLK_SCL]
  # SDA is stable 50 ns before SCL rises, SCL is high 260 ns before SDA moves in a START or STOP
  set_input_delay -clock CLK_SCL -max 950 [get_ports i_pad_sda] -add_delay
  set_input_delay -clock CLK_SCL -min 0   [get_ports i_pad_sda] -add_delay
  set_input_delay -clock CLK_SDA -max 740 [get_ports i_pad_scl] -add_delay
  set_input_delay -clock CLK_SDA -min 0   [get_ports i_pad_scl] -add_delay
}

# ---- EXC-007 (proposal, off by default): read pointer to read data of the library queues
# Two reads of one queue are at least four cycles apart and the word is used only at the next read.
# The register loads in every cycle, so it may take an unstable value once; that value is not used.
if {$i2c_que_mcp} {
  set_multicycle_path 2 -setup -from [i2c_regs u_host*reg_rptr] -to [i2c_regs u_host*reg_rd_data]
  set_multicycle_path 1 -hold  -from [i2c_regs u_host*reg_rptr] -to [i2c_regs u_host*reg_rd_data]
}

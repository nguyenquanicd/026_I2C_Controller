  // Trace of the target engine, only for the analysis of a failure (+DBG)
  always @(posedge clk) if ($test$plusargs("DBG") && $time < 200_000_000) begin
    static logic [40:0] o; logic [40:0] n;
    n = {dut.gen_tgt.u_tgt.reg_fsm_tgt_current_state, dut.gen_tgt.u_tgt.gen_wake.reg_fsm_hnd_current_state, dut.gen_tgt.u_tgt.gen_wake.w_arm_req, dut.gen_tgt.u_tgt.i_act_arm, dut.gen_tgt.u_tgt.i_cfg_run, dut.gen_tgt.u_tgt.reg_busy, dut.gen_tgt.u_tgt.i_bus_busy, dut.gen_tgt.u_tgt.i_act_go, dut.gen_tgt.u_tgt.reg_stored, dut.gen_tgt.u_tgt.w_sw_ack, dut.w_que_lvl[5]};
    if (n !== o) $display("dbg %0t tgt %0d hnd %0d arm_req %b act %b run %b busy %b bus %b go %b stored %b swack %b lvl %0d", $time, dut.gen_tgt.u_tgt.reg_fsm_tgt_current_state, dut.gen_tgt.u_tgt.gen_wake.reg_fsm_hnd_current_state, dut.gen_tgt.u_tgt.gen_wake.w_arm_req, dut.gen_tgt.u_tgt.i_act_arm, dut.gen_tgt.u_tgt.i_cfg_run, dut.gen_tgt.u_tgt.reg_busy, dut.gen_tgt.u_tgt.i_bus_busy, dut.gen_tgt.u_tgt.i_act_go, dut.gen_tgt.u_tgt.reg_stored, dut.gen_tgt.u_tgt.w_sw_ack, dut.w_que_lvl[5]);
    o = n;
  end
  always @(posedge pclk) if ($test$plusargs("DBG") && $time < 60_000_000 && psel && pen && prdy) $display("apb %0t %s %h %h", $time, pwr ? "W" : "R", pa, pwr ? pwd : prd);

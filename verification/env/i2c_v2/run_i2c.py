"""Build and run the testbench of the I2C controller 2.0 with Verilator 5.

  python run_i2c.py --out <work folder>                      all configurations, all tests
  python run_i2c.py --out <work folder> --cfg fast --test 4  one test
  python run_i2c.py --out <work folder> --cfg fast --test 4 --vcd     with a waveform (t4.vcd)
  python run_i2c.py --out <work folder> --cfg fast --msync 1 2 3 4    metastability model, four seeds
  python run_i2c.py --out <work folder> --faults             injected faults: every test must fail
Exit code: 0 all runs pass, 1 a run or a build fails, 2 wrong use or a tool is missing.
Verilator (with --timing), make and a C++20 compiler must be in PATH. The build output goes only to --out.
"""
import argparse, concurrent.futures as cf, os, re, shutil, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.environ.get('I2C_ROOT') or os.path.abspath(os.path.join(HERE, '..', '..', '..'))
REPO = os.path.dirname(ROOT)
CFG = {  # name: (build options, tests)
    'fast': ([], [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 18, 19, 32, 33]),
    'safe': (['-GP_APBP=1', '-GP_ARP=1'], [4, 7, 8, 9, 10, 12, 13, 14, 15, 18, 19]),
    'min': (['-GP_TGT=0', '-GP_HS=0', '-GP_UFM=0', '-GP_WAKE=0', '-GP_DPAR=0', '-GP_CD=4', '-GP_DD=4'], [1, 2, 3, 4, 11, 16, 18]),
    'ctrl': (['-GP_TGT=0', '-GP_WAKE=0'], [1, 2, 3, 4, 5, 6, 11, 16, 18]),
    'tgt': (['-GP_CTRL=0', '-GP_WAKE=1', '-GP_UFM=0', '-GP_DPAR=0'], [7, 8, 9, 10, 18, 19, 33]),
    'syn': (['-GP_APBP=1', '+define+VLSIT_SYNTHESIS'], [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 19]),
    'asilb': (['-GP_ASIL=1', '-GP_APBP=1', '+define+TB_ASIL'], [t for t in range(1, 37) if t not in (22, 25)]),
    'asild': (['-GP_ASIL=2', '-GP_APBP=1', '+define+TB_ASIL', '+define+TB_ASIL_D'], list(range(1, 37))),
    'asild_arp': (['-GP_ASIL=2', '-GP_APBP=1', '-GP_ARP=1', '+define+TB_ASIL', '+define+TB_ASIL_D'], [19, 23, 36]),
}
FAULTS = [  # test, configuration, module, text, replacement, meaning
    (1, 'fast', 'm_i2c_ctrl_cmd', "  assign w_blk_first    = reg_blk & (reg_moved == '0);", "  assign w_blk_first    = 1'b0;", 'block count is not taken from the first byte'),
    (2, 'fast', 'm_i2c_ctrl_cmd', '(~reg_crc_same | (i_bit_rdata != reg_crc[0]))', "1'b0", 'wrong received checksum is accepted'),
    (3, 'fast', 'm_i2c_ctrl_cmd', "(reg_rnw | (reg_len == '0))", "1'b1", 'nack_go also passes over a write with data'),
    (4, 'fast', 'm_i2c_ctrl_bit', '(~reg_smp | i_bit_inj_arb)', "1'b0", 'lost arbitration is not seen'),
    (5, 'fast', 'm_i2c_ctrl_cmd', "{5'b00001, i_cfg_hs_code}", "{5'b00001, ~i_cfg_hs_code}", 'wrong High-speed controller code'),
    (6, 'fast', 'm_i2c_ctrl_cmd', 'w_ufm | ~(i_bit_rdata | w_nack_inj)', '~(i_bit_rdata | w_nack_inj)', 'Ultra Fast-mode expects an acknowledge'),
    (7, 'fast', 'm_i2c_tgt', '  assign w_rnw      = reg_shift[0] & ~reg_ten_more;', '  assign w_rnw      = reg_shift[0];', 'direction from the second address byte (BUG-001)'),
    (8, 'fast', 'm_i2c_tgt', '(w_st_adec & w_ten_hit), w_dec_adr, w_miss})', '(w_st_adec & w_ten_hit), (w_st_adec & w_adr_hit), w_miss})', '10-bit flag cleared before the decision (BUG-005)'),
    (9, 'fast', 'm_i2c_tgt', "(reg_step_cnt == 4'd10);", "(reg_step_cnt == 4'd5);", 'handover from the detector ends too early'),
    (10, 'fast', 'm_i2c_tgt', 'w_st_tx & i_ev_rise & reg_sda & ~i_sda_flt;', "1'b0;", 'lost alert response is not seen'),
    (11, 'fast', 'm_i2c_pad', 'w_low_to_nxt = reg_tick & w_scl_low & reg_low_hit & ~reg_low_done;', "w_low_to_nxt = 1'b0;", 'low time-out never ends'),
    (12, 'fast', 'm_i2c_host', 'reg_int_ctrl  <= |o_irq_sts;', 'reg_int_ctrl  <= |o_irq_sts[7:0];', 'interrupt causes 8 and above are lost'),
    (13, 'fast', 'm_i2c_host', "assign w_inj_par[gq] = w_inj_que &", "assign w_inj_par[gq] = 1'b0 &", 'queue fault injection has no effect'),
    (14, 'fast', 'm_i2c_host', '(f_word_par(reg_out_data[gq], w_par_mask[gq]) != reg_out_par[gq])', "1'b0", 'queue parity is not checked'),
    (15, 'safe', 'm_i2c_glue', '~^i_apb_paddr[7:0]}) |', 'i_apb_paddrchk[0]}) |', 'address parity bit 0 is not checked'),
    (16, 'fast', 'm_i2c_ctrl_bit', 'ENUM_ST_BIT_HIGH: w_tmr_sel = ENUM_TM_HD;', 'ENUM_ST_BIT_HIGH: w_tmr_sel = ENUM_TM_BUF;', 'wrong time after the high time'),
    (17, 'fast', 'm_i2c_tgt', '      reg_rx_rdy       <= i_t_rx_ready;', '      reg_rx_rdy       <= i_t_rx_ready & i_tick;', 'target decides only at a tick (too late at the lowest clock)'),
    (18, 'fast', 'm_i2c_host', '      reg_port_vld   <= {w_out_vld[5], w_out_vld[3], w_out_vld[1]};', "      reg_port_vld   <= '1;", 'read of an empty queue removes a late word (BUG-002)'),
    (19, 'safe', 'm_i2c_tgt', "(i_cfg_addr_type != '0) | ~i_cfg_av |", "1'b1 | ~i_cfg_av |", 'a fixed address accepts a new one'),
    (3, 'fast', 'm_i2c_pad', '(w_lines_high & ~w_bus_end & reg_role_on)', '(w_lines_high & ~w_bus_end)', 'bus free timer keeps its reset value until the first frame (BUG-003)'),
    (13, 'fast', 'm_i2c_host', '|(w_out_vld & reg_out_perr & ~reg_perr_dly)', '|(w_pop & reg_out_perr)', 'parity event only for a word that is taken (BUG-004)'),
    (8, 'fast', 'm_i2c_tgt', "6'b1001?0: w_dec_set = 1'b1;", "6'b1001?0: w_dec_set = 1'b0;", 'no answer when the software option is cleared during the wait (BUG-006)'),
    (20, 'asilb', 'm_i2c_host', 'assign w_code_bad[gc]  = (reg_out_code[gc] !=', "assign w_code_bad[gc]  = 1'b0 & (reg_out_code[gc] !=", 'queue code is not checked on the software side'),
    (20, 'asilb', 'm_i2c_host', "reg_clr_pls[gc] ? '0 : (reg_word_cnt[gc] + {7'd0, w_step[gc]});", "'0;", 'sequence count of the queues stands still'),
    (21, 'asilb', 'm_i2c_sfty_bus', '(w_req_code == reg_acc.code)', "1'b1", 'APB code is not checked'),
    (22, 'asild', 'm_i2c_sfty_bus', 'reg_ev_shadow <= |reg_copy_bad;', 'reg_ev_shadow <= |reg_copy_bad[29:0];', 'last register of the register copy is not compared'),
    (23, 'asilb', 'm_i2c_sfty_dcls', 'reg_grp_err     <= w_grp_bad & {5{reg_cmp_on}};', "reg_grp_err     <= w_grp_bad & {{2{reg_cmp_on}}, 1'b0, {2{reg_cmp_on}}};", 'target engine is not compared'),
    (24, 'asilb', 'm_i2c_sfty_mon', 'reg_line_err <= |w_line_bad;', "reg_line_err <= 1'b0;", 'a line that never goes low is not seen'),
    (25, 'asild', 'm_i2c_sfty_mon', 'reg_wake_err <= w_cmp_now & ((i_wake_hold != i_wake_hold_c) | w_byte_bad);', 'reg_wake_err <= w_cmp_now & w_byte_bad;', 'a silent wake-up detector is not seen'),
    (26, 'asilb', 'm_i2c_sfty_mon', "((w_wd_cfg[gw] == '0) | (w_wd_cfg[gw] > LPARA_WD_MAX[5:0])) ?", "(w_wd_cfg[gw] > LPARA_WD_MAX[5:0]) ?", 'watchdog limit 0 is not 40 ms'),
    (27, 'asilb', 'm_i2c_sfty_mon', 'assign o_safety_alarm_n = reg_alarm_n;', "assign o_safety_alarm_n = 1'b1;", 'second alarm output never moves'),
    (28, 'asilb', 'm_i2c_sfty_mon', 'assign w_inj_ok   = reg_open & ~i_frame_busy;', 'assign w_inj_ok   = ~i_frame_busy;', 'injection is accepted without the key'),
    (28, 'asilb', 'm_i2c_glue', "(PARA_ASIL_TARGET != '0) & i_apb_psel & ~i_apb_penable &", "(PARA_ASIL_TARGET != '0) & i_apb_psel &", 'parity injection is lost in an access phase (BUG-011)'),
    (24, 'asilb', 'm_i2c_sfty_dcls', 'assign o_rst_n_dly = reg_rst_n_dly[1];', "assign o_rst_n_dly = reg_rst_n_dly[1] & (reg_wait_cnt > 3'd3);", 'lockstep copies leave the reset two cycles late (BUG-010)'),
    (29, 'asilb', 'm_i2c_sfty_bus', '(i_que_wdata[gk] != w_word_exp)', "1'b0", 'word of a queue is not compared'),
    (29, 'asilb', 'm_i2c_sfty_bus', 'reg_que_exp[gk] ? ~(i_que_wr[gk] | i_que_ovf) : i_que_wr[gk];', "1'b0;", 'lost, extra and misplaced words are not seen'),
    (29, 'asilb', 'm_i2c_sfty_bus', '~(i_que_wr[gk] | i_que_ovf)', '~i_que_wr[gk]', 'overflow of a queue gives an alarm'),
    (30, 'asilb', 'm_i2c_sfty_bus', "{reg_irq_exp, reg_act_exp[LPARA_ACT_NUM-1:1],", "{reg_irq_exp, i_act_data[LPARA_ACT_NUM-1:1],", 'action bits are not compared'),
    (30, 'asilb', 'm_i2c_sfty_bus', ' & ~i_act_clr;', ';', 'clear of hardware is missing in the expected action bits'),
    (30, 'asilb', 'm_i2c_sfty_bus', 'reg_take_dly & ~reg_csr_wr & (|w_wr_exp)', "1'b0", 'missing write event is not seen'),
    (30, 'asilb', 'm_i2c_sfty_bus', "LPARA_RD2_WR = 57'h1BFFBE3FEEEFE38", "LPARA_RD2_WR = '1", 'write of a read-only register gives an alarm'),
    (30, 'asilb', 'm_i2c_sfty_bus', "LPARA_ADR_T_WAKE = 16'h00D4", "LPARA_ADR_T_WAKE = 16'h00D8", 'arm bit is expected at a wrong address'),
    (31, 'asilb', 'm_i2c_sfty_bus', "{reg_irq_exp, reg_act_exp[LPARA_ACT_NUM-1:1],", "{i_irq_data, reg_act_exp[LPARA_ACT_NUM-1:1],", 'raw interrupt bits are not compared'),
    (31, 'asilb', 'm_i2c_sfty_bus', "i_irq_set | (i_irq_data & ~w_irq_clr)", "(i_irq_set | i_irq_data) & ~w_irq_clr", 'clear of software comes before a set in the expected interrupt bits'),
    (31, 'asilb', 'm_i2c_sfty_bus', "{16{w_take_t_irq}}", "{16{w_take_irq}}", 'target interrupt bits are cleared by a wrong register'),
    (32, 'fast', 'm_i2c_ctrl_cmd', "w_st_load & w_cmd_vld & ~w_bus_err", "w_st_load & ~w_bus_err", 'a cleared command is still loaded'),
    (32, 'fast', 'm_i2c_ctrl_cmd', "((reg_fsm_cmd_current_state != ENUM_ST_CMD_WRITE) | w_tx_vld)", "1'b1", 'a cleared transmit word of the controller is still sent'),
    (32, 'fast', 'm_i2c_tgt', "(~reg_tx_que | w_t_tx_vld)", "1'b1", 'a cleared byte of the target is still sent'),
    (33, 'fast', 'm_i2c_tgt', "({PARA_TGT_ADDR_NUM{reg_ack}} |", "({PARA_TGT_ADDR_NUM{1'b1}} |", 'a refused 10-bit address is still owned'),
    (33, 'fast', 'm_i2c_tgt', "(reg_ten_own & {PARA_TGT_ADDR_NUM{~reg_ten_more}})", "'0", 'a refused read header drops the 10-bit address'),
    (34, 'asild', 'm_i2c_top', ".B (w_wake_scl_on), .Z (w_scl_oe_hold)", ".B (w_wake_scl_any), .Z (w_scl_oe_hold)", 'the detector keeps SCL low in the safe state'),
    (35, 'asild', 'm_i2c_sfty_mon', "LPARA_WD_MAX = 32'd39", "LPARA_WD_MAX = 32'd40", 'the longest watchdog time is 41 ms'),
    (36, 'asild', 'm_i2c_host', "(i_inj_que_sel == (3'(gq) + 3'd1))", "(i_inj_que_sel == 3'(gq))", 'parity injection reaches the wrong queue'),
    (36, 'asild', 'm_i2c_host', 'w_out_perr[gq] = (f_word_par(reg_out_data[gq], w_par_mask[gq]) != reg_out_par[gq]);', 'w_out_perr[gq] = (gq != 1) & (f_word_par(reg_out_data[gq], w_par_mask[gq]) != reg_out_par[gq]);', 'parity of the response queue is not compared'),
    (36, 'asild', 'm_i2c_ctrl_bit', 'reg_fsm_err    <= (w_state_chk > ENUM_ST_BIT_BUF);', "reg_fsm_err    <= 1'b0;", 'state check of the bit engine is missing'),
    (36, 'asild', 'm_i2c_tgt', '((reg_fsm_hnd_current_state | {3{w_inj_fsm[1]}}) > ENUM_ST_HND_REL)', '(reg_fsm_hnd_current_state > ENUM_ST_HND_REL)', 'state injection of the handover does not reach its check'),
    (36, 'asild', 'm_i2c_sfty_dcls', 'assign w_grp_bad[4] = |reg_df_pad;', "assign w_grp_bad[4] = 1'b0;", 'compare of the pad copies is missing'),
    (36, 'asild', 'm_i2c_sfty_bus', "(w_inj_pls & (i_inj_chk_sel == 5'(gr)))", "(w_inj_pls & (i_inj_chk_sel[3:0] == 4'(gr)))", 'register copy injection reaches two registers'),
    (36, 'asild', 'm_i2c_sfty_mon', 'reg_line_err <= |w_line_bad;', 'reg_line_err <= w_line_bad[0];', 'line check of SDA is not reported'),
    (36, 'asild', 'm_i2c_glue', '((i_apb_pstrbchk ^ w_flip[9]) == ^i_apb_pstrb)', "1'b0", 'parity of the strobes is not checked'),
]


def build(out, name, opts, rtl, vcd):
    d = os.path.join(out, name)
    os.makedirs(d, exist_ok=True)
    exe = os.path.join(d, 'Vtb_i2c_top' + ('.exe' if os.name == 'nt' else ''))
    if os.path.exists(exe):
        os.remove(exe)      # a failed build never leaves an old program behind
    tool = shutil.which('verilator_bin.exe') or shutil.which('verilator')
    if not tool:
        sys.exit('verilator not found in PATH')
    lib = [os.path.join(REPO, '000_Common', 'rtl_lib'), os.path.join(REPO, '000_Common', 'rtl_cells'), os.path.join(REPO, '002_SyncFIFO', 'rtl')]
    cmd = [tool, '--binary', '--timing', '--assert', '-j', '8', '--output-split', '6000', '--output-split-cfuncs', '1500', '-Wno-fatal', '-Wno-lint',
           '-Wno-style', '-Wno-MULTIDRIVEN', '--top-module', 'tb_i2c_top', '--Mdir', d.replace('\\', '/'), '-O3', '-CFLAGS', os.environ.get('I2C_CFLAGS', '-O1'),
           '-MAKEFLAGS', 'PYTHON3=' + sys.executable.replace('\\', '/')]
    cmd += (['--trace', '+define+TB_VCD'] if vcd else []) + opts + ['-I' + HERE.replace('\\', '/')]
    for p in [rtl, os.path.join(ROOT, 'rtl', 'csr')] + lib:
        cmd += ['-y', p.replace('\\', '/')]
    cmd.append(os.path.join(HERE, 'tb_i2c_env.sv').replace('\\', '/'))
    with open(os.path.join(d, 'build.log'), 'w', encoding='utf8') as f:
        rc = subprocess.run(cmd, stdout=f, stderr=subprocess.STDOUT).returncode
    print(f'build {name}: {"ok" if rc == 0 and os.path.exists(exe) else "FAILED, see build.log in " + d}', flush=True)
    return exe if rc == 0 and os.path.exists(exe) else None


LIMIT = 400     # seconds for one run; a build without optimization can need more


def run(exe, test, args, tag):
    d, env, gxx = os.path.dirname(exe), dict(os.environ), shutil.which('g++')
    if gxx:     # on Windows the program needs the libraries of the compiler that built it, before all others in PATH
        env['PATH'] = os.path.dirname(gxx) + os.pathsep + env['PATH']
    for _ in range(10):     # a virus scanner can hold a new program for some seconds
        try:
            open(exe, 'rb').close(); break
        except PermissionError:
            time.sleep(3)
    try:
        r = subprocess.run([exe, f'+TEST={test}'] + args, cwd=d, env=env, capture_output=True, text=True, errors='replace', timeout=LIMIT)
        o = r.stdout + (f'\nFAIL the program ended with code {r.returncode}\n' if r.returncode else '')
    except subprocess.TimeoutExpired as e:
        o = (e.stdout or b'').decode(errors='replace') if isinstance(e.stdout, bytes) else (e.stdout or '')
        o += '\nFAIL time limit of the run\n'
    with open(os.path.join(d, f'{tag}.log'), 'w', encoding='utf8') as f:
        f.write(o)
    m = re.search(r'^(PASSED|FAILED) test .*: (\d+) checks, (\d+) errors', o, re.M)
    bad = re.findall(r'^FAIL .*', o, re.M)
    ok = bool(m) and m[1] == 'PASSED' and int(m[2]) > 0 and not bad
    hits = {int(a): (int(b), c) for a, b, c in re.findall(r'^AHIT (\d+) (\d+) \d+ (.*)$', o, re.M)}
    return ok, (m[0] if m else f'no verdict, test {test}'), (bad[0] if bad else ''), hits


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument('--out', required=True)
    a.add_argument('--cfg', nargs='+', choices=sorted(CFG), default=list(CFG))
    a.add_argument('--test', nargs='+', type=int)
    a.add_argument('--msync', nargs='+', type=int, default=[], help='seeds of the metastability model')
    a.add_argument('--vcd', action='store_true')
    a.add_argument('--jobs', type=int, default=6)
    a.add_argument('--faults', nargs='*', type=int, metavar='N', help='injected faults, all or by number')
    a.add_argument('--limit', type=int, default=400, help='seconds for one run')
    o = a.parse_args()
    global LIMIT
    LIMIT = o.limit
    out, rtl, bad, total = os.path.abspath(o.out), os.path.join(ROOT, 'rtl'), 0, 0
    os.makedirs(out, exist_ok=True)
    if o.faults is not None:
        for i, (t, c, mod, old, new, what) in enumerate(FAULTS, 1):
            if o.faults and i not in o.faults:
                continue
            r = os.path.join(out, f'fault_rtl_{i}')
            os.makedirs(r, exist_ok=True)
            for f in os.listdir(rtl):
                if f.endswith('.sv'):
                    shutil.copy(os.path.join(rtl, f), r)
            p = os.path.join(r, mod + '.sv')
            x = open(p, encoding='utf8').read()
            total += 1
            if x.count(old) != 1:
                print(f'fault {i}: NOT APPLIED, the text is no longer in {mod}.sv'); bad += 1; continue
            open(p, 'w', encoding='utf8', newline='\n').write(x.replace(old, new))
            exe = build(out, f'fault_{i}', CFG[c][0], r, False)
            if not exe:
                bad += 1; continue
            ok, _, first, _ = run(exe, t, [], f'test_{t}')
            # A run that was stopped or that crashed says nothing about the fault, so only a failed check counts.
            seen = not ok and bool(first) and not re.match(r'FAIL (time limit|the program ended)', first)
            bad += not seen
            print(f'fault {i} ({what}): test {t} {"finds it: " + first if seen else "DOES NOT FIND IT, " + (first or "no error")}', flush=True)
        print(f'{total - bad} of {total} faults found')
        return 1 if bad or not total else 0
    hits = {}
    for c in o.cfg:
        tests = [t for t in CFG[c][1] if not o.test or t in o.test]
        if not tests:
            continue
        exe = build(out, c, CFG[c][0], rtl, o.vcd)
        if not exe:
            bad += 1; continue
        jobs = [(t, [f'+AFIFO_MSYNC_SEED={s}', '+AFIFO_MSYNC_WIN_PCT=100'] if s else [], f'test_{t}' + (f'_seed_{s}' if s else '')) for s in (o.msync or [0]) for t in tests]
        with cf.ThreadPoolExecutor(o.jobs) as ex:
            for (t, _, tag), (ok, line, first, h) in zip(jobs, ex.map(lambda j: run(exe, *j), jobs)):
                total += 1; bad += not ok
                print(f'  {c} {tag}: {line}' + ('' if ok else '\n      ' + first), flush=True)
                for k, (n, s) in h.items():
                    hits[k] = (hits.get(k, (0, s))[0] + n, s)
    never = [f'{k} {s}' for k, (n, s) in sorted(hits.items()) if n == 0]
    print(f'{total - bad} of {total} runs pass; {len(hits) - len(never)} of {len(hits)} assertions were reached')
    if not o.test and set(o.cfg) == set(CFG) and never:
        print('never reached: ' + '; '.join(never)); bad += 1
    return 1 if bad or not total else 0


if __name__ == '__main__':
    sys.exit(main())

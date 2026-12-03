#!/usr/bin/env python3
"""Regression of the CAN FD controller RTL leaves (Verilator, standard library only).

Usage: python run_regression.py [name ...]     (no name = all tests)
Run from any folder. Needs the OSS CAD Suite (verilator_bin.exe, slang not needed) and, on Windows, the MSYS2
ucrt64 runtime for the built binaries. Exit status 0 when every selected test passes.
"""
import os
import re
import shutil
import subprocess
import sys
import json
import datetime

HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.abspath(os.path.join(HERE, '..', '..'))
RTL = os.path.join(IP, 'rtl')
TB = os.path.join(IP, 'verification', 'tests', 'unit')
BUILD = os.path.join(IP, 'verification', 'sim', 'regression')
VERILATOR = os.environ.get('VERILATOR', r'C:/Tools/oss-cad-suite/bin/verilator_bin.exe')
VROOT = os.environ.get('VERILATOR_ROOT', r'C:/Tools/oss-cad-suite/share/verilator')
RUNTIME = [r'C:\Users\PC\Tools\msys64\ucrt64\bin', r'C:\Users\PC\Tools\msys64\usr\bin',
           r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib']
PYTHON3 = sys.executable.replace(chr(92), '/')


def env():
    e = dict(os.environ)
    e['VERILATOR_ROOT'] = VROOT
    e['PATH'] = os.pathsep.join([p for p in RUNTIME if os.path.isdir(p)] + [e.get('PATH', '')])
    # Pin the shell across launchers; generated make recipes use POSIX quoting.
    if os.name == 'nt':
        shell = os.environ.get('VLSIT_BUILD_SHELL', r'C:/Users/PC/Tools/msys64/usr/bin/sh.exe')
        if not os.path.isfile(shell):
            raise RuntimeError('Missing MSYS2 build shell: ' + shell)
        e['SHELL'] = shell
        e['MAKESHELL'] = shell
        e['CONFIG_SHELL'] = shell
    return e


def build_and_run(name, top, sources, gparams=(), plusargs=()):
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
    mdir = os.path.join(os.path.dirname(BUILD), 'regression_' + name + '_' + stamp)
    os.makedirs(mdir)
    cmd = [VERILATOR, '--binary', '--timing', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--top-module', top,
           '--Mdir', mdir, '-MAKEFLAGS', 'PYTHON3=' + PYTHON3, '-CFLAGS', '-D_GLIBCXX_USE_CXX11_ABI=0']
    cmd += ['-G%s' % g for g in gparams] + sources
    with open(os.path.join(mdir, 'command.json'), 'w', encoding='utf-8') as log:
        json.dump(cmd, log, indent=2)
    b = subprocess.run(cmd, cwd=RTL, env=env(), capture_output=True, text=True)
    with open(os.path.join(mdir, 'build.log'), 'w', encoding='utf-8') as log:
        log.write(b.stdout + b.stderr)
    if b.returncode != 0:
        return False, 'build failed: ' + (b.stdout + b.stderr)[-300:]
    exe = os.path.join(mdir, 'V' + top + ('.exe' if os.name == 'nt' else ''))
    r = subprocess.run([exe] + list(plusargs), cwd=RTL, env=env(), capture_output=True, text=True)
    with open(os.path.join(mdir, 'run.log'), 'w', encoding='utf-8') as log:
        log.write(r.stdout + r.stderr)
    return r.returncode == 0, r.stdout + r.stderr


def filelist(name):
    return ['-f', 'filelist.f']  # One authoritative RTL source list; top selects the test target.


def t(name):
    return os.path.join(TB, name)


def check_pass(pattern):
    return lambda out: bool(re.search(pattern, out)) and 'FAIL' not in out


def check_offset(value):
    def f(out):
        v = set(re.findall(r'sample (\d+) clocks', out))
        return v == {str(value)}
    return f


VEC = os.path.join(os.path.dirname(BUILD), 'vectors.txt')
ISOVEC = os.path.join(os.path.dirname(BUILD), 'iso_vectors.txt')
RANDVEC = os.path.join(os.path.dirname(BUILD), 'rand_vectors.txt')
TESTS = [
    # name, top, sources, gparams, plusargs, checker, description
    ('btl_sample_m1', 'tb_btl_edge', filelist('filelist_btl.f') + [t('tb_btl_edge.sv')], ['NBRP=0'], [], check_offset(13),
     'BTL: constant sample point, m = 1 (F1)'),
    ('btl_sample_m2', 'tb_btl_edge', filelist('filelist_btl.f') + [t('tb_btl_edge.sv')], ['NBRP=1'], [], check_offset(26),
     'BTL: constant sample point, m = 2 (F1)'),
    ('btl_sample_641', 'tb_btl_edge', filelist('filelist_btl.f') + [t('tb_btl_edge.sv')],
     ['NBRP=0', 'NPROP=383', 'NPHS1=127', 'NPHS2=127'], [], check_offset(513), 'BTL: 641-tq nominal bit (F6)'),
    ('btl_efbi_m0', 'tb_btl_efbi', filelist('filelist_btl.f') + [t('tb_btl_efbi.sv')], ['NBRP=0'], [], check_pass(r'TB PASS'),
     'BTL: edge filter counts nominal time quanta, m = 1 (REQ-BTL-004, TBD-031)'),
    ('btl_efbi_m1', 'tb_btl_efbi', filelist('filelist_btl.f') + [t('tb_btl_efbi.sv')], ['NBRP=1'], [], check_pass(r'TB PASS'),
     'BTL: edge filter counts nominal time quanta, m = 2 (REQ-BTL-004, TBD-031)'),
    ('btl_efbi_m3', 'tb_btl_efbi', filelist('filelist_btl.f') + [t('tb_btl_efbi.sv')], ['NBRP=3'], [], check_pass(r'TB PASS'),
     'BTL: edge filter counts nominal time quanta, m = 4 (REQ-BTL-004, TBD-031)'),
    ('btl_efbi_m7', 'tb_btl_efbi', filelist('filelist_btl.f') + [t('tb_btl_efbi.sv')], ['NBRP=7'], [], check_pass(r'TB PASS'),
     'BTL: edge filter counts nominal time quanta, m = 8 (REQ-BTL-004, TBD-031)'),
    ('btl_osc_n1p', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=0', 'NPROP=7', 'NPHS1=3', 'NPHS2=3', 'NSJW=0', 'DEV_PPM=5220'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n1 at 0.9 x the limit df 0.0029, transmitter slower (TBD-030)'),
    ('btl_osc_n1m', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=0', 'NPROP=7', 'NPHS1=3', 'NPHS2=3', 'NSJW=0', 'DEV_PPM=-5220'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n1 at 0.9 x the limit df 0.0029, transmitter faster (TBD-030)'),
    ('btl_osc_n2p', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=1', 'NPROP=6', 'NPHS1=4', 'NPHS2=4', 'NSJW=1', 'DEV_PPM=10080'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n2 at 0.9 x the limit df 0.0056, transmitter slower (TBD-030)'),
    ('btl_osc_n2m', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=1', 'NPROP=6', 'NPHS1=4', 'NPHS2=4', 'NSJW=1', 'DEV_PPM=-10080'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n2 at 0.9 x the limit df 0.0056, transmitter faster (TBD-030)'),
    ('btl_osc_n3p', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=0', 'NPROP=3', 'NPHS1=7', 'NPHS2=6', 'NSJW=3', 'DEV_PPM=18000'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n3 at 0.9 x the limit df 0.0100, transmitter slower (TBD-030)'),
    ('btl_osc_n3m', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=0', 'NPROP=3', 'NPHS1=7', 'NPHS2=6', 'NSJW=3', 'DEV_PPM=-18000'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n3 at 0.9 x the limit df 0.0100, transmitter faster (TBD-030)'),
    ('btl_osc_n1_out_p', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=0', 'NPROP=7', 'NPHS1=3', 'NPHS2=3', 'NSJW=0', 'DEV_PPM=23200', 'WANT_ERR=1'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n1 at 4 x the limit gives wrong samples (the sweep detects errors)'),
    ('btl_osc_n1_out_m', 'tb_btl_osc', filelist('filelist_btl.f') + [t('tb_btl_osc.sv')], ['NBRP=0', 'NPROP=7', 'NPHS1=3', 'NPHS2=3', 'NSJW=0', 'DEV_PPM=-23200', 'WANT_ERR=1'], [], check_pass(r'TB PASS'),
     'BTL: oscillator tolerance, n1 at 4 x the limit gives wrong samples (the sweep detects errors)'),
    ('btl_oscfd_f1p', 'tb_btl_oscfd', filelist('filelist_btl.f') + [t('tb_btl_oscfd.sv')], ['NBRP=0', 'NPROP=7', 'NPHS1=7', 'NPHS2=7', 'NSJW=3', 'DBRP=0', 'DPROP=2', 'DPHS1=2', 'DPHS2=1', 'DSJW=1', 'DEV_PPM=8100'], [], check_pass(r'TB PASS'),
     'BTL: FD frame with BRS, f1 at 0.9 x the limit df 0.0045, transmitter slower (TBD-030)'),
    ('btl_oscfd_f1m', 'tb_btl_oscfd', filelist('filelist_btl.f') + [t('tb_btl_oscfd.sv')], ['NBRP=0', 'NPROP=7', 'NPHS1=7', 'NPHS2=7', 'NSJW=3', 'DBRP=0', 'DPROP=2', 'DPHS1=2', 'DPHS2=1', 'DSJW=1', 'DEV_PPM=-8100'], [], check_pass(r'TB PASS'),
     'BTL: FD frame with BRS, f1 at 0.9 x the limit df 0.0045, transmitter faster (TBD-030)'),
    ('btl_oscfd_f2p', 'tb_btl_oscfd', filelist('filelist_btl.f') + [t('tb_btl_oscfd.sv')], ['NBRP=1', 'NPROP=6', 'NPHS1=4', 'NPHS2=4', 'NSJW=1', 'DBRP=0', 'DPROP=3', 'DPHS1=3', 'DPHS2=2', 'DSJW=2', 'DEV_PPM=10080'], [], check_pass(r'TB PASS'),
     'BTL: FD frame with BRS, f2 at 0.9 x the limit df 0.0056, transmitter slower (TBD-030)'),
    ('btl_oscfd_f2m', 'tb_btl_oscfd', filelist('filelist_btl.f') + [t('tb_btl_oscfd.sv')], ['NBRP=1', 'NPROP=6', 'NPHS1=4', 'NPHS2=4', 'NSJW=1', 'DBRP=0', 'DPROP=3', 'DPHS1=3', 'DPHS2=2', 'DSJW=2', 'DEV_PPM=-10080'], [], check_pass(r'TB PASS'),
     'BTL: FD frame with BRS, f2 at 0.9 x the limit df 0.0056, transmitter faster (TBD-030)'),
    ('btl_oscfd_f3p', 'tb_btl_oscfd', filelist('filelist_btl.f') + [t('tb_btl_oscfd.sv')], ['NBRP=1', 'NPROP=11', 'NPHS1=7', 'NPHS2=6', 'NSJW=6', 'DBRP=1', 'DPROP=2', 'DPHS1=2', 'DPHS2=1', 'DSJW=1', 'DEV_PPM=7380'], [], check_pass(r'TB PASS'),
     'BTL: FD frame with BRS, f3 at 0.9 x the limit df 0.0041, transmitter slower (TBD-030)'),
    ('btl_oscfd_f3m', 'tb_btl_oscfd', filelist('filelist_btl.f') + [t('tb_btl_oscfd.sv')], ['NBRP=1', 'NPROP=11', 'NPHS1=7', 'NPHS2=6', 'NSJW=6', 'DBRP=1', 'DPROP=2', 'DPHS1=2', 'DPHS2=1', 'DSJW=1', 'DEV_PPM=-7380'], [], check_pass(r'TB PASS'),
     'BTL: FD frame with BRS, f3 at 0.9 x the limit df 0.0041, transmitter faster (TBD-030)'),
    ('btl_oscfd_f1_out', 'tb_btl_oscfd', filelist('filelist_btl.f') + [t('tb_btl_oscfd.sv')], ['NBRP=0', 'NPROP=7', 'NPHS1=7', 'NPHS2=7', 'NSJW=3', 'DBRP=0', 'DPROP=2', 'DPHS1=2', 'DPHS2=1', 'DSJW=1', 'DEV_PPM=54000', 'WANT_ERR=1'], [], check_pass(r'TB PASS'),
     'BTL: FD frame, f1 at 6 x the limit gives wrong samples (the sweep detects errors)'),
    ('btl_range', 'tb_btl_range', filelist('filelist_btl.f') + [t('tb_btl_range.sv')], [], [], check_pass(r'TB PASS'),
     'BTL: configuration ranges (F6)'),
    ('stuf_fixed_form', 'tb_stuf_fixed_form', ['m_canfd_stuf.sv', t('tb_stuf_fixed_form.sv')], [], [], check_pass(r'TB PASS'),
     'STUF: fixed stuff violation is a form error (F3)'),
    ('tdc_m1', 'tb_tdc_unit', ['m_canfd_tdc.sv', t('tb_tdc_unit.sv')], ['M=1'], [], check_pass(r'TB PASS'),
     'TDC in tq.min, m = 1 (F5)'),
    ('tdc_m2', 'tb_tdc_unit', ['m_canfd_tdc.sv', t('tb_tdc_unit.sv')], ['M=2'], [], check_pass(r'TB PASS'),
     'TDC in tq.min, m = 2 (F5)'),
    ('tdc_m2_d11', 'tb_tdc_unit', ['m_canfd_tdc.sv', t('tb_tdc_unit.sv')], ['M=2', 'DELAY=11', 'TDCO=4'], [],
     check_pass(r'TB PASS'), 'TDC in tq.min, m = 2, odd delay (F5)'),
    ('bsp_ack_tolerance', 'tb_bsp_ack_tolerance', filelist('filelist_bsp.f') + [t('tb_bsp_ack_tolerance.sv')], [], [],
     check_pass(r'TB PASS'), 'BSP: ISO FD ACK tolerances (F4)'),
    ('irq_event_map', 'tb_irq_event_map', ['m_canfd_irq.sv', t('tb_irq_event_map.sv')], [], [], check_pass(r'TB PASS'),
     'IRQ: TT summary bits 26/25 and the BUS-domain event input (DEC-110)'),
    ('init_pnf', 'tb_init_pnf', filelist('filelist_cdc.f') + ['m_canfd_safe.sv', t('tb_init_pnf.sv')], [], [],
     check_pass(r'TB PASS'), 'SAFE bus-off INIT set and CDC PNF done pulse (DEC-110)'),
    ('pwr_eml_dec112', 'tb_pwr_eml_dec112', ['m_canfd_pwr.sv', 'm_canfd_eml.sv', t('tb_pwr_eml_dec112.sv')], [], [],
     check_pass(r'TB PASS'), 'PWR clock-stop INIT request and wake done; EML restart on INIT clear (DEC-112)'),
    ('tt_cmd_done', 'tb_tt_cmd_done', filelist('filelist_tt.f') + [t('tb_tt_cmd_done.sv')], [], [], check_pass(r'TB PASS'),
     'TT: one done pulse per command rising edge (DEC-112)'),
    ('tt_extsync', 'tb_tt_extsync', filelist('filelist_tt.f') + [t('tb_tt_extsync.sv')], ['EXT=1'], [],
     check_pass(r'TB PASS EXT=1'), 'TT: ECS and SGT one done pulse per command, global time preset (EXTSYNC build)'),
    ('tt_extsync_off', 'tb_tt_extsync', filelist('filelist_tt.f') + [t('tb_tt_extsync.sv')], ['EXT=0'], [],
     check_pass(r'TB PASS EXT=0'), 'TT: ECS and SGT without PARA_CANFD_TT_EXTSYNC_EN: no effect, no done pulse'),
    ('wprot_init_hold', 'tb_wprot_init_hold', ['m_canfd_wprot.sv', t('tb_wprot_init_hold.sv')], [], [],
     check_pass(r'TB PASS'), 'WPROT: INIT kept at 1 while the clock stop request is held (DEC-112)'),
    ('cdc_cmd_stop', 'tb_cdc_cmd_stop', filelist('filelist_cdc.f') + [t('tb_cdc_cmd_stop.sv')], [], [],
     check_pass(r'TB PASS'), 'CDC: command levels, done word, clock stop handshake (DEC-112)'),
    ('wake_faddr', 'tb_wake_faddr', filelist('filelist_tt.f') + ['m_canfd_wake.sv', 'm_canfd_faddr.sv', 'm_canfd_eml.sv',
                                                t('tb_wake_faddr.sv')], [], [], check_pass(r'TB PASS'),
     'WAKE detector, fault address select, EML bus-off pulse (DEC-113)'),
    ('bsp_events_arb', 'tb_bsp_events_act', filelist('filelist_bsp.f') + [t('tb_bsp_events_act.sv')], ['DATA_PH=0'], [],
     check_pass(r'TB PASS DATA_PH=0'), 'BSP: activity code and arbitration-phase error pulses (DEC-113)'),
    ('bsp_events_dat', 'tb_bsp_events_act', filelist('filelist_bsp.f') + [t('tb_bsp_events_act.sv')], ['DATA_PH=1'], [],
     check_pass(r'TB PASS DATA_PH=1'), 'BSP: activity code and data-phase error pulses (DEC-113)'),
    ('rxh_nd_pair', 'tb_rxh_nd_pair', filelist('filelist_rxh.f') + [t('tb_rxh_nd_pair.sv')], [], [],
     check_pass(r'TB PASS'), 'RXH: hardware load pair of the Rx buffer new-data registers (DEC-113)'),
    ('bsp_iso_rx', 'tb_bsp_iso_rx', filelist('filelist_bsp.f') + [t('tb_bsp_iso_rx.sv')], [], ['+VECTORS=' + ISOVEC],
     check_pass(r'TB PASS'), 'BSP: ISO 11898-1 review probes (RRS, CRC error flag, FDF arbitration, bit error, suspend)'),
    ('bsp_rand', 'tb_bsp_rand', filelist('filelist_bsp.f') + [t('tb_bsp_rand.sv')], [], ['+VECTORS=' + RANDVEC],
     check_pass(r'TB PASS: \d+ cases'), 'BSP: combined constrained-random campaign of 924 cases (rx with one corrupted bit, tx against ACK patterns and forced bits, stress)'),
    ('bsp_frame_tx', 'tb_bsp_frame_cosim', filelist('filelist_bsp.f') + [t('tb_bsp_frame_cosim.sv')], ['MODE=0'],
     ['+VECTORS=' + VEC], check_pass(r'PASS MODE=0: \d+ frames'), 'BSP transmit wire bits against the frame model'),
    ('bsp_frame_rx', 'tb_bsp_frame_cosim', filelist('filelist_bsp.f') + [t('tb_bsp_frame_cosim.sv')], ['MODE=1'],
     ['+VECTORS=' + VEC], check_pass(r'PASS MODE=1: \d+ frames'), 'BSP receive, ACK and frame content against the frame model'),
]


def main():
    wanted = set(sys.argv[1:])
    os.makedirs(os.path.dirname(BUILD), exist_ok=True)
    results = []
    m = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_frame_model.py'), 'selftest'], capture_output=True, text=True)
    results.append(('frame_model_selftest', m.returncode == 0 and 'PASS' in m.stdout, 'frame model self test'))
    o = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_osc_tolerance.py'), 'selftest'], capture_output=True, text=True)
    results.append(('osc_tolerance_selftest', o.returncode == 0 and 'SELFTEST PASS' in o.stdout, 'oscillator tolerance calculator and model sweep (ISO 7.3.6, TBD-030)'))
    b = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_bit_timing_model.py'), 'selftest'], capture_output=True, text=True)
    results.append(('bit_timing_model_selftest', b.returncode == 0 and 'SELFTEST PASS' in b.stdout, 'bit timing model self test (edge filter in quanta, TBD-031)'))
    g = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_frame_model.py'), 'vectors', VEC], capture_output=True, text=True)
    results.append(('frame_model_vectors', g.returncode == 0, g.stdout.strip()))
    g2 = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_frame_model.py'), 'isovectors', ISOVEC], capture_output=True, text=True)
    g3 = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_frame_model.py'), 'randvectors', RANDVEC, '600', '300', '24', '1'], capture_output=True, text=True)
    results.append(('frame_model_randvectors', g3.returncode == 0, g3.stdout.strip()))
    results.append(('frame_model_isovectors', g2.returncode == 0, g2.stdout.strip()))
    # Elaboration of every binary-enable configuration (DEC-167): no register may lack a load path in any build
    # (Design Compiler ELAB-395). Needs yosys with the slang plugin (OSS CAD Suite).
    if not wanted or 'param_elab' in wanted:
        pe = subprocess.run([sys.executable, os.path.join(HERE, 'tools', 'dead_reg_check.py'), '--out',
                             os.path.join(os.path.dirname(BUILD), 'param_elab')], cwd=RTL, capture_output=True, text=True)
        last = (pe.stdout.strip().splitlines() or ['no output'])[-1]
        results.append(('param_elab', pe.returncode == 0 and 'RESULT: 0 findings' in pe.stdout,
                        'yosys-slang elaboration of 35 parameter configurations, never-loaded registers: ' + last))
    for name, top, src, gp, pa, chk, desc in TESTS:
        if wanted and name not in wanted:
            continue
        ok, out = build_and_run(name, top, src, gp, pa)
        passed = ok and chk(out)
        results.append((name, passed, desc if passed else desc + ' | ' + out[-200:].replace('\n', ' ')))
    width = max(len(r[0]) for r in results)
    for name, ok, desc in results:
        print('%s  %-*s  %s' % ('PASS' if ok else 'FAIL', width, name, desc))
    bad = [r for r in results if not r[1]]
    print('REGRESSION %s: %d of %d passed' % ('PASS' if not bad else 'FAIL', len(results) - len(bad), len(results)))
    return 0 if not bad else 1


if __name__ == '__main__':
    sys.exit(main())

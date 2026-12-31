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
VERILATOR = os.environ.get('VERILATOR', r'tools/oss-cad-suite/bin/verilator_bin.exe')
VROOT = os.environ.get('VERILATOR_ROOT', r'tools/oss-cad-suite/share/verilator')
RUNTIME = [r'tools/msys64\ucrt64\bin', r'tools/msys64\usr\bin',
           r'tools/oss-cad-suite/bin', r'tools/oss-cad-suite/lib']
PYTHON3 = sys.executable.replace(chr(92), '/')


def env():
    e = dict(os.environ)
    e['VERILATOR_ROOT'] = VROOT
    e['PATH'] = os.pathsep.join([p for p in RUNTIME if os.path.isdir(p)] + [e.get('PATH', '')])
    # Pin the shell across launchers; generated make recipes use POSIX quoting.
    if os.name == 'nt':
        shell = os.environ.get('VLSIT_BUILD_SHELL', r'tools/msys64/usr/bin/sh.exe')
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
    cmd = [VERILATOR, '--binary', '--timing', '-Wno-fatal', '-Werror-USERERROR', '-Werror-USERFATAL', '-Wno-lint', '-Wno-style', '--top-module', top,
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
    ('txh_word_clk_p0', 'tb_txh_word_clk', filelist('filelist_txh.f') + [t('tb_txh_word_clk.sv')], ['PIPE=0'], [],
     check_pass(r'TB PASS'), 'TEST-141: 3 + W BUS clocks for one message RAM word of the Tx handler, PIPE_STAGES = 0 (DEC-191)'),
    ('txh_word_clk_p1', 'tb_txh_word_clk', filelist('filelist_txh.f') + [t('tb_txh_word_clk.sv')], ['PIPE=1'], [],
     check_pass(r'TB PASS'), 'TEST-141: 3 + W BUS clocks for one message RAM word of the Tx handler, PIPE_STAGES = 1 (DEC-191)'),
    ('txh_word_clk_p2', 'tb_txh_word_clk', filelist('filelist_txh.f') + [t('tb_txh_word_clk.sv')], ['PIPE=2'], [],
     check_pass(r'TB PASS'), 'TEST-141: 3 + W BUS clocks for one message RAM word of the Tx handler, PIPE_STAGES = 2 (DEC-191)'),
    ('rxh_nd_pair', 'tb_rxh_nd_pair', filelist('filelist_rxh.f') + [t('tb_rxh_nd_pair.sv')], [], [],
     check_pass(r'TB PASS'), 'RXH: hardware load pair of the Rx buffer new-data registers (DEC-113)'),
    ('bsp_iso_rx', 'tb_bsp_iso_rx', filelist('filelist_bsp.f') + [t('tb_bsp_iso_rx.sv')], [], ['+VECTORS=' + ISOVEC],
     check_pass(r'TB PASS'), 'BSP: ISO 11898-1 review probes (RRS, CRC error flag, FDF arbitration, bit error, suspend)'),
    ('bsp_rand', 'tb_bsp_rand', filelist('filelist_bsp.f') + [t('tb_bsp_rand.sv')], [], ['+VECTORS=' + RANDVEC],
     check_pass(r'TB PASS: \d+ cases'), 'BSP: combined constrained-random campaign of 924 cases (rx with one corrupted bit, tx against ACK patterns and forced bits, stress)'),
    ('bsp_arb_sweep', 'tb_bsp_arb_sweep', [os.path.join(HERE, 'system', 'can_iso_pkg.sv')] + filelist('filelist_bsp.f') +
     [t('tb_bsp_arb_sweep.sv')], [], ['+SEED=1'], check_pass(r'TB PASS: \d+ cases, matrix complete'),
     'BSP: arbitration sweep, every ordered pair of the six frame types at every arbitration bit'),
    ('bsp_arb_sweep_cc', 'tb_bsp_arb_sweep', [os.path.join(HERE, 'system', 'can_iso_pkg.sv')] + filelist('filelist_bsp.f') +
     [t('tb_bsp_arb_sweep.sv')], ['FD_EN=0'], ['+SEED=2'], check_pass(r'TB PASS: \d+ cases, matrix complete'),
     'BSP: arbitration sweep of a build without FD frames'),
    ('bsp_arb_sweep_nr', 'tb_bsp_arb_sweep', [os.path.join(HERE, 'system', 'can_iso_pkg.sv')] + filelist('filelist_bsp.f') +
     [t('tb_bsp_arb_sweep.sv')], ['RTR_EN=0'], ['+SEED=3'], check_pass(r'TB PASS: \d+ cases, matrix complete'),
     'BSP: arbitration sweep of a build without remote frames'),
    ('bsp_frame_tx', 'tb_bsp_frame_cosim', filelist('filelist_bsp.f') + [t('tb_bsp_frame_cosim.sv')], ['MODE=0'],
     ['+VECTORS=' + VEC], check_pass(r'PASS MODE=0: \d+ frames'), 'BSP transmit wire bits against the frame model'),
    ('bsp_frame_rx', 'tb_bsp_frame_cosim', filelist('filelist_bsp.f') + [t('tb_bsp_frame_cosim.sv')], ['MODE=1'],
     ['+VECTORS=' + VEC], check_pass(r'PASS MODE=1: \d+ frames'), 'BSP receive, ACK and frame content against the frame model'),
    # --- impl-2026-12-21 B1 begin ---
    # Directed probes of the bugs of batch B1 (review/impl_2026-12-21/bug_fix/B1_bug_report.md); each case prints
    # PASS/FAIL with its BUG ID. tb_bsp_b1 runs one case per entry (+CASE=...), RTR_EN selects PARA_CANFD_RTR_EN.
] + [
    ('b1_bsp_' + case + ('' if rtr == 1 else '_rtr0'), 'tb_bsp_b1', filelist('filelist_bsp.f') + [t('tb_bsp_b1.sv')],
     ['RTR_EN=%d' % rtr], ['+CASE=' + case], check_pass(r'TB PASS'), 'BSP B1 probe: ' + desc)
    for case, rtr, desc in [
        ('ts_arbloss', 1, 'Rx timestamp after a lost arbitration (BUG-103)'),
        ('ovl_after_err', 1, 'overload delimiter and intermission after an error frame (BUG-104, BUG-105)'),
        ('interm_after_ovl', 1, 'intermission after an overload frame (BUG-105)'),
        ('sof_after_ack2', 1, 'SOF in the first idle bit after a two-bit ISO FD ACK (BUG-106)'),
        ('rtr_rx', 1, 'remote frame received, RTR_EN=1 (BUG-107 control)'),
        ('rtr_rx', 0, 'remote frame received, RTR_EN=0: rx_success (BUG-107)'),
        ('ovl_bit_err', 1, 'bit error of an overload flag after a passive error flag (BUG-108, BUG-115)'),
        ('dlc_fd_off', 1, 'FD-flagged element with FD disabled: DLC <= 8 (BUG-109)'),
        ('rx_crc_lec', 1, 'receiver CRC error captured as first error, code 6 (BUG-110)'),
        ('sts_rbrs_resi', 1, 'cfd_sts.rbrs and resi of a received FD frame (BUG-113)'),
        ('rx_brs_brse0', 1, 'stored Rx BRS flag with brse = 0 (BUG-121)'),
        ('ovl_dom_after', 1, 'dominant bit after an overload flag: no REC+8 (BUG-114)'),
        ('passive_ack_init', 1, 'passive ACK-error decision dropped by INIT (BUG-116)'),
        ('cfg_invalid', 1, 'rejected timing tuple: node stays off the bus (BUG-117)'),
        ('silent_flag', 1, 'silent node: no bit error of the suppressed flag (BUG-118)'),
        ('mon_flag', 1, 'bus monitoring mode: no bit error of the internally rerouted flag (BUG-126)'),
        ('del_dom_stale', 1, 'rule-6 dominant sequence after a form error in the delimiter (BUG-125)'),
        ('rtr_tx', 1, 'remote frame transmit, RTR_EN=1 (BUG-119 control)'),
        ('rtr_tx', 0, 'no remote frame transmitted with RTR_EN=0 (BUG-119)'),
        ('dom_stk', 1, 'dom_stk above dom_lim (BUG-122)'),
        ('busoff_integ', 1, 'bus-off recovery is bus integration for the BTL (BUG-102)'),
    ]
] + [
    ('b1_btl_m1', 'tb_btl_b1', filelist('filelist_btl.f') + [t('tb_btl_b1.sv')], ['NBRP=0', 'NSJW=0'], [],
     check_pass(r'TB PASS'), 'BTL B1 probe: soft resync by exactly SJW, m=1 SJW=1 (BUG-101); cfg_fix pulse and invalid tuple (BUG-117)'),
    ('b1_btl_m2', 'tb_btl_b1', filelist('filelist_btl.f') + [t('tb_btl_b1.sv')], ['NBRP=1', 'NSJW=1'], [],
     check_pass(r'TB PASS'), 'BTL B1 probe: soft resync by exactly SJW, m=2 SJW=2 (BUG-101); cfg_fix pulse and invalid tuple (BUG-117)'),
    ('b1_eml_mirror', 'tb_eml_b1', ['m_canfd_eml.sv', t('tb_eml_b1.sv')], [], [],
     check_pass(r'TB PASS'), 'EML B1 probe: SM-06 mirror holds in restricted operation (BUG-111, BUG-112)'),
    # --- impl-2026-12-21 B1 end ---
    # --- impl-2026-12-21 B2 begin ---
    ('b2_txh_201', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=201'], [], check_pass(r'TB PASS'),
     'TXH: Tx event FIFO fill when a software acknowledge coincides with an event push (BUG-201, PB-23)'),
    ('b2_txh_206', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=206', 'TXBUF_MAX=8'], [], check_pass(r'TB PASS'),
     'TXH: TXBUF_MAX=8, a request bit above the limit is cleared by the soft reset (BUG-206, PB-27)'),
    ('b2_txh_207', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=207'], [], check_pass(r'TB PASS'),
     'TXH: no RAM access for a sent buffer; one cancel gives one cdone and one tx_can (BUG-207, PB-28)'),
    ('b2_txh_208', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=208'], [], check_pass(r'TB PASS'),
     'TXH: a cancel written without a request does not cancel a later request (BUG-208, PB-29)'),
    ('b2_txh_220', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=220'], [], check_pass(r'TB PASS'),
     'TXH: a cancelled periodic buffer keeps no stale request clear (BUG-220, sweep of BUG-207)'),
    ('b2_txh_211', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=211'], [], check_pass(r'TB PASS'),
     'TXH: base frame beats extended frame with the same base id, word0[17:0] not zero (BUG-211, PB-32)'),
    ('b2_txh_216', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=216'], [], check_pass(r'TB PASS'),
     'TXH: unused payload bytes of the last fetched word are zero (BUG-216, F-40)'),
    ('b2_txh_217', 'tb_b2_txh', filelist('') + [t('tb_b2_txh.sv')], ['CASE=217'], [], check_pass(r'TB PASS'),
     'TXH: merged arbitrating window sends its highest-priority pending buffer first (BUG-217, F-72)'),
    ('b2_rxh_202', 'tb_b2_rxh', filelist('') + [t('tb_b2_rxh.sv')], ['CASE=202'], [], check_pass(r'TB PASS'),
     'RXH: soft-reset pulse in the clock of a new frame head clears indexes and fill (BUG-202, PB-24)'),
    ('b2_rxh_203', 'tb_b2_rxh', filelist('') + [t('tb_b2_rxh.sv')], ['CASE=203', 'W=2'], [], check_pass(r'TB PASS'),
     'RXH: soft-reset pulse during a store leaves indexes and fill at 0 (BUG-203, PB-33; BUG-213, F-35)'),
    ('b2_rxh_204', 'tb_b2_rxh', filelist('') + [t('tb_b2_rxh.sv')], ['CASE=204'], [], check_pass(r'TB PASS'),
     'RXH: overwrite mode changes the generation before the data of the element (BUG-204, PB-25)'),
    ('b2_rxh_205', 'tb_b2_rxh', filelist('') + [t('tb_b2_rxh.sv')], ['CASE=205'], [], check_pass(r'TB PASS'),
     'RXH: sf_num above 128 does not stop the receive path (BUG-205, PB-26)'),
    ('b2_rxh_209', 'tb_b2_rxh', filelist('') + [t('tb_b2_rxh.sv')], ['CASE=209'], [], check_pass(r'TB PASS'),
     'RXH+CSR: software W1C of a new-data bit is not undone by a hardware set (BUG-209, PB-30)'),
    ('b2_rxh_214', 'tb_b2_rxh', filelist('') + [t('tb_b2_rxh.sv')], ['CASE=214'], [], check_pass(r'TB PASS'),
     'RXH+CSR: the soft reset clears the new-data flags (BUG-214, F-36)'),
    ('b2_mram_210', 'tb_b2_mram', filelist('') + [t('tb_b2_mram.sv')], ['CASE=210'], [], check_pass(r'TB PASS'),
     'MRAM: an out-of-range request is rejected once (BUG-210, PB-31)'),
    ('b2_top_212', 'tb_b2_top', filelist('') + [t('tb_b2_top.sv')], ['CASE=212', 'WDT_EN=1', 'LEVEL=0'], [], check_pass(r'TB PASS'),
     'TOP: AUTO_MASK bit 1 enables the Message RAM watchdog from reset (BUG-212, PB-38)'),
    ('b2_top_218', 'tb_b2_top', filelist('') + [t('tb_b2_top.sv')], ['CASE=218', 'WDT_EN=0', 'LEVEL=1'], [], check_pass(r'TB PASS'),
     'TOP: safety level 1 builds the Message RAM watchdog in m_canfd_mram (BUG-218, sweep of BUG-212)'),
    # --- impl-2026-12-21 B2 end ---
    # --- impl-2026-12-21 B3 begin ---
    ('tt_b3_halfstep', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=1', 'L2=1'], [],
     check_pass(r'TB PASS CASE=1'), 'TT B3: BUG-301 level-2 phase half-step (HDS 10.13.8)'),
    ('tt_b3_mcount', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=2'], [],
     check_pass(r'TB PASS CASE=2'), 'TT B3: BUG-302 master cycle count = count of its reference (HDS 10.13.3)'),
    ('tt_b3_sgt_keep', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=3', 'L2=1', 'EXT=1'], [],
     check_pass(r'TB PASS CASE=3'), 'TT B3: BUG-303 SGT preset kept over the own reference (REQ-TT-013)'),
    ('tt_b3_gap_watch', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=4'], [],
     check_pass(r'TB PASS CASE=4'), 'TT B3: BUG-306 no wtr for a master in a gap (HDS 10.13.7)'),
    ('tt_b3_tten0', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=5', 'TTEN=0'], [],
     check_pass(r'TB PASS CASE=5'), 'TT B3: BUG-307 TT_EN=0 has no TT behaviour (REQ-TT-001)'),
    ('tt_b3_mode0_wd', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=6'], [],
     check_pass(r'TB PASS CASE=6'), 'TT B3: BUG-308 no watchdog in tt_mode 0 (HDS 10.13.10)'),
    ('tt_b3_swatch', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=7'], [],
     check_pass(r'TB PASS CASE=7'), 'TT B3: BUG-309 stop-watch re-armed by the swe clear (HDS 10.13.9)'),
    ('tt_b3_skip', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=8'], [],
     check_pass(r'TB PASS CASE=8'), 'TT B3: BUG-310 skipped entries do not delay a trigger (HDS 10.13.4)'),
    ('tt_b3_window', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=9'], [],
     check_pass(r'TB PASS CASE=9'), 'TT B3: BUG-311 Tx trigger tew later opens a new window (HDS 10.13.3)'),
    ('tt_b3_cache_ct', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=10', 'TRIG=32', 'RAM_LAT=8'], [],
     check_pass(r'TB PASS CASE=10'), 'TT B3: BUG-312 cycle time starts at the list start (HDS 10.13.6)'),
    ('tt_b3_cfgerr', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=11'], [],
     check_pass(r'TB PASS CASE=11'), 'TT B3: BUG-314 configuration errors of HDS 10.13.4'),
    ('tt_b3_gte_lvl', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=12', 'L2=1'], [],
     check_pass(r'TB PASS CASE=12'), 'TT B3: BUG-315 gte is an S1 source (HDS 10.13.10)'),
    ('tt_b3_iwt', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=13'], [],
     check_pass(r'TB PASS CASE=13'), 'TT B3: BUG-317 iwt at the maximum cycle time (HDS 10.13.6)'),
    ('tt_b3_mode1', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=14'], [],
     check_pass(r'TB PASS CASE=14'), 'TT B3: BUG-318 tt_mode 1 is configuration only'),
    ('tt_b3_events', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=15'], [],
     check_pass(r'TB PASS CASE=15'), 'TT B3: BUG-319 sbc/ssm/csm meaning (HDS 10.13.10)'),
    ('tt_b3_rdlc0', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=16'], [],
     check_pass(r'TB PASS CASE=16'), 'TT B3: BUG-321 no reference of DLC 0 (HDS 10.13.5)'),
    ('tt_b3_refprio', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=17'], [],
     check_pass(r'TB PASS CASE=17'), 'TT B3: BUG-322 reference restart wins over a trigger (HDS 10.13.4)'),
    ('tt_b3_refgap', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=18'], [],
     check_pass(r'TB PASS CASE=18'), 'TT B3: BUG-323 Tx_Ref_Trigger_Gap only in a gap (HDS 10.13.7)'),
    ('tt_b3_ecs', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=19', 'L2=1', 'EXT=1'], [],
     check_pass(r'TB PASS CASE=19'), 'TT B3: BUG-316 ECS applies its NumCfg in the current master (REQ-TT-013)'),
    ('tt_b3_busoff', 'tb_tt_b3', filelist('filelist_tt.f') + [t('tb_tt_b3.sv')], ['CASE=20'], [],
     check_pass(r'TB PASS CASE=20'), 'TT B3: BUG-315 bus-off is S3, INIT request until INIT (REQ-TT-011)'),
    ('tt_miss_b3', 'tb_tt_miss_b3', ['m_canfd_tt_miss.sv', t('tb_tt_miss_b3.sv')], [], [], check_pass(r'TB PASS'),
     'TT B3: BUG-304 held CDC miss data not re-applied (CDC-015)'),
    ('bsp_ttref_b3', 'tb_bsp_ttref_b3', filelist('filelist_bsp.f') + [t('tb_bsp_ttref_b3.sv')], [], [], check_pass(r'TB PASS'),
     'TT B3: BUG-305 accepted reference frame dropped at a foreign SOF (REQ-TT-021)'),
    # --- impl-2026-12-21 B3 end ---
    # --- impl-2026-12-21 B4 begin ---
    ('pwr_b4_trcvlvl', 'tb_pwr_b4', filelist('filelist_pwr.f') + [t('tb_pwr_b4.sv')], ['CASE=1'], [],
     check_pass(r'TB PASS CASE=1'), 'PWR/WAKE: transceiver wake level already high at the sleep entry wakes the node (BUG-403)'),
    ('pwr_b4_refuse', 'tb_pwr_b4', filelist('filelist_pwr.f') + [t('tb_pwr_b4.sv')], ['CASE=2'], [],
     check_pass(r'TB PASS CASE=2'), 'PWR: a refused sleep request never becomes a sleep entry (BUG-404)'),
    ('pwr_b4_stopack_tx', 'tb_pwr_b4', filelist('filelist_pwr.f') + [t('tb_pwr_b4.sv')], ['CASE=3'], [],
     check_pass(r'TB PASS CASE=3'), 'PWR: no clock stop acknowledge with a Tx request pending (BUG-409)'),
    ('pwr_b4_stopack_pn', 'tb_pwr_b4', filelist('filelist_pwr.f') + [t('tb_pwr_b4.sv')], ['CASE=4'], [],
     check_pass(r'TB PASS CASE=4'), 'PWR: no CAN clock stop acknowledge with pn_on = 1 (BUG-409)'),
    ('pwr_b4_pnstop', 'tb_pwr_b4', filelist('filelist_pwr.f') + [t('tb_pwr_b4.sv')], ['CASE=5'], [],
     check_pass(r'TB PASS CASE=5'), 'PWR: clock stop in a partial-networking sleep does not request INIT (BUG-402)'),
    ('wprot_b4_initbits', 'tb_wprot_b4', ['m_canfd_wprot.sv', t('tb_wprot_b4.sv')], [], [],
     check_pass(r'TB PASS'), 'WPROT: init_bo_en/init_stp_en protected outside the configuration window (BUG-417)'),
    # --- impl-2026-12-21 B4 end ---
]

# --- impl-2026-12-21 B6 begin ---
# Missing verification of batch B6 (review/impl_2026-12-21/bug_fix/B6_bug_report.md). The bit-timing tests compile the
# checker verification/sva/m_canfd_btl_sva.sv (SVA-010, SVA-011, SVA-014, bound to m_canfd_btl) with --assert.
SVA = os.path.join(IP, 'verification', 'sva')
BTLVEC = os.path.join(os.path.dirname(BUILD), 'btl_cmp_vectors_fd%d.txt')


def _b6_btl_vectors():
    # TEST-036 vectors from the reference model BtlCycle (can_bit_timing_model.py cmpvectors), written only when a
    # b6_btl_cmp test is selected (or all tests run) and only when this file is the main program
    os.makedirs(os.path.dirname(BUILD), exist_ok=True)
    for fd in (0, 1):
        g = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_bit_timing_model.py'),
                            'cmpvectors', BTLVEC % fd, '160', str(11 + fd), str(fd)], capture_output=True, text=True)
        print(('PASS' if g.returncode == 0 else 'FAIL') + '  btl_cmp_vectors_fd%d  ' % fd + (g.stdout + g.stderr).strip())


PNVEC = os.path.join(os.path.dirname(BUILD), 'pn_cmp_vectors.txt')


def _b6_pn_vectors():
    # TEST-061 vectors from can_pn_model.py cmpvectors (random filters and frames, expected filter index)
    os.makedirs(os.path.dirname(BUILD), exist_ok=True)
    g = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', 'can_pn_model.py'), 'cmpvectors', PNVEC,
                        '400', '7', '8'], capture_output=True, text=True)
    print(('PASS' if g.returncode == 0 else 'FAIL') + '  pn_cmp_vectors  ' + (g.stdout + g.stderr).strip())


if __name__ == '__main__' and (not sys.argv[1:] or any(a.startswith('b6_btl_cmp') for a in sys.argv[1:])):
    _b6_btl_vectors()
if __name__ == '__main__' and (not sys.argv[1:] or 'b6_pn_cmp' in sys.argv[1:]):
    _b6_pn_vectors()

TESTS += [
    ('b6_btl_cmp_fd', 'tb_btl_cmp', filelist('filelist_btl.f') + ['--assert', os.path.join(SVA, 'm_canfd_btl_sva.sv'),
                                                                  t('tb_btl_cmp.sv')], ['FD=1'], ['+VECTORS=' + BTLVEC % 1],
     check_pass(r'TB PASS FD=1'), 'TEST-036: m_canfd_btl against BtlCycle every clock, FD build, SVA-010/011/014 (BUG-601)'),
    ('b6_btl_cmp_cc', 'tb_btl_cmp', filelist('filelist_btl.f') + ['--assert', os.path.join(SVA, 'm_canfd_btl_sva.sv'),
                                                                  t('tb_btl_cmp.sv')], ['FD=0'],
     ['+VECTORS=' + BTLVEC % 0], check_pass(r'TB PASS FD=0'),
     'TEST-036: m_canfd_btl against BtlCycle every clock, Classic-only build, SVA-010/011 (BUG-601)'),
] + [
    ('b6_' + case, 'tb_bsp_eml_err', filelist('filelist_bsp.f') + [t('can_rx_err_inj.sv'), t('tb_bsp_eml_err.sv')], [],
     ['+CASE=' + case], check_pass(r'TB PASS CASE=' + case), desc)
    for case, desc in [
        ('t040a', 'TEST-040 a: counter rules 1-8, flag bit errors, rule 6 sequences, exception 2, LEC codes, BSP+EML against the counter model (BUG-603)'),
        ('t040b', 'TEST-040 b: REC 126/127/128/255, rules 8-12, exception 1, passive flags, bus-off and recovery (BUG-603)'),
        ('t050', 'TEST-050: dom_lim 0/1/16/32/255 at limit-1, limit, limit+1 in the arbitration and the data phase (BUG-603)'),
        ('t064', 'TEST-064: receiver-only CC and ISO FD CRC errors by the receiver-side injector, no ACK, flag timing (BUG-603)'),
        ('lec_bit', 'LEC bit1 (sent recessive, read dominant) = 4 and bit0 = 5, M_CAN coding of the cfd_psr.lec CSR (BUG-612)'),
        ('r7_flag', 'CAN_51: a bit error in the own active error flag starts a new flag, receiver and transmitter (BUG-645)'),
        ('r7_ovl', 'CAN_52, CAN_51: a bit error in an overload flag, counter rule 6 after it, no failed result of a good frame (BUG-641, BUG-644, BUG-645)'),
        ('r7_code', 'CAN_47: a transmitter reports the bit error at delimiters, EOF and fixed stuff bits (BUG-642)'),
        ('r7_crc', 'CAN_48: a dominant ACK delimiter after a CRC error is not a form error (BUG-643)'),
        ('r7_phase', 'CAN_11: phase of an error at the CRC delimiter and at the BRS bit (BUG-646)'),
        ('r7_sts', 'CAN_15, CAN_30: rbrs and resi keep the last FD frame; no ESI in a Classic loopback element (BUG-647)'),
        ('r7_boff', 'CAN_67: idle at the end of the bus-off recovery (BUG-648)'),
        ('r7_mode', 'no overload request in bus monitoring and restricted operation (BUG-649)'),
        ('r7_silent', 'CAN_53: a good frame lowers REC of a sleeping node (BUG-651)'),
        ('silent', 'PB-21: a silent (sleeping) node counts REC+1 per error, no +8 for its suppressed flag (BUG-604)'),
    ]
] + [
    ('b6_pn_cmp', 'tb_bsp_pn_cmp', filelist('filelist_bsp.f') + [t('tb_bsp_pn_cmp.sv')], [], ['+VECTORS=' + PNVEC],
     check_pass(r'TB PASS'), 'TEST-061: silent m_canfd_bsp + m_canfd_pn against can_pn_model.py, 400 random filter/frame cases (BUG-603)'),
]
# --- impl-2026-12-21 B6 end ---
# --- impl-2026-12-21 COV-A begin ---
# Coverage closure of m_canfd_txh, m_canfd_rxh, m_canfd_mram and m_canfd_dma (HDS 10.11, 10.12, 10.13.5, 10.14,
# 15.2 Message RAM arbitration); every case checks the behaviour against the HDS.
TESTS += [
    ('cova_txh_' + name, 'tb_cova_txh', filelist('') + [t('tb_cova_txh.sv')], ['CASE=%d' % case] + gp, [],
     check_pass(r'TB PASS'), 'COV-A TXH: ' + desc)
    for name, case, gp, desc in [
        ('sizes', 1, [], 'element sizes 8..64 B with DLC 15, Classic DLC > 8, remote frame (HDS 10.12.1)'),
        ('sizes_d8', 1, ['DATA_MAX=8'], 'PARA_CANFD_DATA_MAX = 8: DLC and payload cut to 8 bytes'),
        ('sizes_d48', 1, ['DATA_MAX=48'], 'PARA_CANFD_DATA_MAX = 48: DLC 15 cut to 48 bytes'),
        ('fifo', 2, [], 'FIFO order and indexes, queue order, cancel in the FIFO, prio_mode, express (HDS 10.12.3/4/8)'),
        ('fifo_p1', 2, ['PIPE=1'], 'CASE 2 with PARA_CANFD_TXH_PIPE_STAGES = 1'),
        ('fifo_p2', 2, ['PIPE=2'], 'CASE 2 with PARA_CANFD_TXH_PIPE_STAGES = 2'),
        ('cancel', 3, [], 'cancellation in every handler state, late cancel, canc_ie (HDS 10.12.9)'),
        ('ramerr', 4, [], 'RAM errors, range faults, Tx event lost/full/invalid size (HDS 10.12.2/5, DEC-028, DEC-063)'),
        ('ramerr_txe4', 4, ['TXE_MAX=4'], 'CASE 4 with PARA_CANFD_TXE_MAX = 4'),
        ('retry', 5, [], 'retransmission limit codes, lost arbitration re-offer, dar (HDS 10.12.5, 10.12.6)'),
        ('evt', 6, [], 'Tx event FIFO words, mm16, watermark, full, lost, acknowledge wrap (HDS 10.12.5)'),
        ('evt_off', 6, ['TXEVT_EN=0'], 'PARA_CANFD_TXEVT_EN = 0: no event write'),
        ('trtx', 7, [], 'trigger transmit data request and confirm (HDS 10.12.7)'),
        ('trtx_off', 7, ['TRTX_EN=0'], 'PARA_CANFD_TRTX_EN = 0: TRTX header sent without confirm'),
        ('tt', 8, [], 'TT trigger descriptors, window expiry in every state, merged windows, periodic buffers (HDS 10.13.5)'),
        ('buf1', 9, ['TXBUF_MAX=1'], 'PARA_CANFD_TXBUF_MAX = 1: request above the limit, FIFO of one buffer'),
        ('aw8', 9, ['MRAM_AW=8'], 'PARA_CANFD_MRAM_AW = 8: section inside and beyond a 256-word RAM'),
        ('srst', 10, [], 'soft reset in idle, during a frame and during the header cache fill (HDS 10.10)'),
        ('ring', 11, [], 'FIFO and queue indexes and free level against a ring model, smaller sizes (BUG-655, BUG-656)'),
        ('ring_p2', 11, ['PIPE=2'], 'CASE 11 with PARA_CANFD_TXH_PIPE_STAGES = 2'),
        ('srst_w2', 10, ['RAMW=2'], 'CASE 10 with two Message RAM wait clocks'),
        ('evt_w2', 6, ['RAMW=2'], 'CASE 6 with two Message RAM wait clocks on every event word'),
        ('fifo_ie0', 2, ['IE=0'], 'CASE 2 with every done_ie / canc_ie bit 0'),
        ('cancel_ie0', 3, ['IE=0'], 'CASE 3 with every canc_ie bit 0: cdone without tx_can'),
        ('ramerr_ie0', 4, ['IE=0'], 'CASE 4 with every canc_ie bit 0'),
        ('retry_ie0', 5, ['IE=0'], 'CASE 5 with every done_ie / canc_ie bit 0'),
        ('tt_ie0', 8, ['IE=0'], 'CASE 8 with every done_ie / canc_ie bit 0'),
    ]
]
TESTS += [
    ('cova_dma_' + name, 'tb_cova_dma', filelist('') + [t('tb_cova_dma.sv')], gp, [], check_pass(r'TB PASS'),
     'COV-A DMA: ' + desc)
    for name, gp, desc in [
        ('hs0', [], 'level handshake: service, re-arm, burst, flush timeout, Tx channels, soft reset (HDS 10.14)'),
        ('hs1', ['HS=1'], 'four-phase handshake (HDS 10.14.2)'),
        ('saf', ['SAF_DMA=1', 'SAF_SAN=1'], 'request watchdog and handshake sanity (SM-14, SM-16(b))'),
        ('saf_hs1', ['HS=1', 'SAF_DMA=1', 'SAF_SAN=1'], 'safety monitors with the four-phase handshake'),
    ]
]
TESTS += [
    ('cova_mram_' + name, 'tb_cova_mram', filelist('') + [t('tb_cova_mram.sv')], gp, [], check_pass(r'TB PASS'),
     'COV-A MRAM: ' + desc)
    for name, gp, desc in [
        ('tt', [], 'random Rx/Tx/TT traffic against a round-robin model, range rejection (DEC-090, BUG-210)'),
        ('nott', ['TT_EN=0'], 'PARA_CANFD_TT_EN = 0: TT client never served'),
        ('saf', ['WDT_EN=1', 'RAM_EN=1', 'SEED=7'], 'access watchdog, ECC flags (SM-07, cfd_mram_wdt)'),
        ('saf_aw8', ['WDT_EN=1', 'RAM_EN=1', 'TT_EN=0', 'AW=8', 'SEED=3'], 'safety build, 256-word RAM, no TT'),
        ('e2e', ['E2E=1', 'SEED=11'], 'PARA_CANFD_SAF_E2E_BUILD = 1: request signature, event on a changed request register (SM-08)'),
    ]
]
TESTS += [
    ('cova_rxh_' + name, 'tb_cova_rxh', filelist('') + [t('tb_cova_rxh.sv')], gp, [], check_pass(r'TB PASS'),
     'COV-A RXH: ' + desc)
    for name, gp, desc in [
        ('full', [], 'element sizes, remote frames, filter RAM errors, FIFO 1, acknowledges, hp, buffers, span and store errors (HDS 10.11)'),
        ('min', ['RXFIFO_NUM=1', 'RXF_MAX=4', 'RXBUF_MAX=0', 'DATA_MAX=8', 'RTR_EN=0', 'TS_EN=0'],
         'smallest build: one FIFO, no buffers, 8-byte payload, no remote frames, no time stamp'),
        ('mid', ['RXBUF_MAX=16', 'DATA_MAX=24', 'TS_W=16'], '16 buffers, 24-byte payload, 16-bit time stamp'),
        ('e2e', ['E2E=1'], 'PARA_CANFD_SAF_E2E_BUILD = 1: frame signature, event on a changed frame register (SM-08)'),
    ]
]
# --- impl-2026-12-21 COV-A end ---
# --- impl-2026-12-21 COV-B begin ---
# Coverage closure of the remaining non-CSR leaves (m_canfd_flt, _ts, _wake, _pn, _pwr, _wprot, _eml, _btl, _bsp, _tt,
# _cdc); every case checks the behaviour against the HDS (section given in the header of each testbench).
TESTS += [
    ('covb_' + name, top, filelist('') + [t(top + '.sv')], gp, [], check_pass(r'TB PASS'), 'COV-B ' + desc)
    for name, top, gp, desc in [
        ('flt', 'tb_covb_flt', [], 'FLT: element types 0..3, disabled element, format mismatch, random against the table (HDS 10.11.2)'),
        ('ts', 'tb_covb_ts', [], 'TS: counter rate, ts_pres, SOF capture, ts_sel 0/2/3 give zero (REQ-TS-001/002, DEC-133)'),
        ('ts_off', 'tb_covb_ts', ['TS_EN=0'], 'TS: PARA_CANFD_TS_EN = 0, counter and stamps zero for every control'),
        ('wake', 'tb_covb_wake', [], 'WAKE: wup_len x 8 limit, one event per run, 5000-clock run, transceiver level (HDS 10.15.5, BUG-403)'),
        ('pn', 'tb_covb_pn', [], 'PN: remote frames against identifier, DLC and data-mask filters, first match, CRC error (HDS 10.15.6)'),
        ('pwr', 'tb_covb_pwr', [], 'PWR: wake event in SLEEP_PEND for each source, RESTART with and without transceiver control (HDS 10.15.2-7)'),
        ('wprot', 'tb_covb_wprot', [], 'WPROT: protected fields of cfd_tt_wd, cfd_tt_clk, cfd_tt_gap, all gates, lock violation (HDS 11.4, DEC-142)'),
        ('eml', 'tb_covb_eml', [], 'EML: TEC/REC against a counter model at the limits, restricted operation, rule-12 recovery (HDS 10.8.3)'),
        ('eml_saf', 'tb_covb_eml', ['SAF_CNT=1'], 'EML: same with PARA_CANFD_SAF_CNT_EN = 1, the SM-06 mirror never differs'),
        ('btl_fd', 'tb_covb_btl', ['FD=1'], 'BTL: nprop codes 384..511 clamp to 384 tq, data-tuple clamps reported (HDS 10.6.1)'),
        ('btl_cc', 'tb_covb_btl', ['FD=0'], 'BTL: PARA_CANFD_FD_EN = 0, the data tuple is not checked, nominal clamps still reported'),
    ] + [
        ('bsp_d%d' % d, 'tb_covb_bsp', ['DATA_MAX=%d' % d],
         'BSP: PARA_CANFD_DATA_MAX = %d, FD DLC 15 sent as the largest fitting DLC, 64-byte frame received and acknowledged, '
         'bit errors at r0 and in the stuff count (HDS 10.7.6, 10.8.1)' % d)
        for d in (8, 12, 16, 20, 24, 32, 48, 64)
    ]
]
TESTS += [
    ('covb_tt_' + name, 'tb_covb_tt', filelist('filelist_tt.f') + [t('tb_covb_tt.sv')], gp, [], check_pass(r'TB PASS'),
     'COV-B TT: ' + desc)
    for name, gp, desc in [
        ('codes', ['CASE=1'], 'cycle codes of every period against the table, 66 basic cycles (HDS 10.13.3)'),
        ('tsrc', ['CASE=2', 'L2=1'], 'time-mark and stop-watch sources, global time (HDS 10.13.9, REQ-TT-007)'),
        ('tsrc_l1', ['CASE=2'], 'time-mark and stop-watch sources without level 2 (HDS 10.13.9)'),
        ('cache', ['CASE=3', 'RAM_LAT=6'], 'INIT during a trigger read, RAM error during the load (HDS 10.13.4, DEC-097, BUG-324)'),
        ('gtw', ['CASE=4', 'L2=1'], 'global time wrap gtw, Disc reference dis and direct alignment (HDS 10.13.8)'),
        ('mtx_slave', ['CASE=5'], 'slave: txo / txu / none at the matrix-cycle end against ett (HDS 10.13.3, 10.13.10)'),
        ('mtx_master', ['CASE=6'], 'master: txo / txu / none; reference results cancel, error, lost arbitration (HDS 10.13.5)'),
        ('trig', ['CASE=7'], 'window tag, full descriptor FIFO, buffer beyond the build, run-time cfe checks (HDS 10.13.4/5)'),
        ('backup', ['CASE=8'], 'backup master refo, current master, cancel by a received reference (REQ-TT-003, DEC-160)'),
        ('gap_master', ['CASE=9'], 'master in a gap: Watch triggers ignored, end at Tx_Ref_Trigger_Gap and by fgp (HDS 10.13.7)'),
        ('gap_slave', ['CASE=10'], 'slave: Watch trigger out of sync, gap start, wtr at Watch_Trigger_Gap (HDS 10.13.6/7)'),
        ('appwd', ['CASE=11'], 'application watchdog appwd_lim x 256 NTU, kick restarts it (REQ-TT-008)'),
        ('enc', ['CASE=12', 'L2=1'], 'encodings: tm_src 0 local / 1 cycle (DEC-159, BUG-615), sws 1 local / 2 cycle / 3 global (BUG-616)'),
    ]
] + [
    ('covb_cdc', 'tb_covb_cdc', filelist('filelist_cdc.f') + [t('tb_covb_cdc.sv')], [], [], check_pass(r'TB PASS'),
     'COV-B CDC: sgt and ecs cross with the payload of their edge, one CAN command per edge (HDS CDC-008, BUG-316)'),
]
# --- impl-2026-12-21 COV-B end ---
# --- impl-2026-12-21 COV-C begin ---
# Coverage closure of the generated register block m_vlsit_csr_canfd (HDS 11.4, REQ-IF-001). The register table of
# the testbench is generated at build time from spec/csr/debug.json (the record of the generation that produced the
# RTL) and the port list of rtl/csr/m_vlsit_csr_canfd.sv, so a regenerated block is checked without a testbench edit.
CSRTAB_DIR = os.path.dirname(BUILD)
CSRTAB = os.path.join(CSRTAB_DIR, 'covc_csr_table.svh')


def _covc_csr_table():
    os.makedirs(CSRTAB_DIR, exist_ok=True)
    g = subprocess.run([sys.executable, os.path.join(HERE, 'tools', 'gen_csr_table.py'),
                        os.path.join(IP, 'spec', 'csr', 'debug.json'), os.path.join(RTL, 'csr', 'm_vlsit_csr_canfd.sv'),
                        CSRTAB], capture_output=True, text=True)
    print(('PASS' if g.returncode == 0 else 'FAIL') + '  covc_csr_table  ' + (g.stdout + g.stderr).strip())


if __name__ == '__main__' and (not sys.argv[1:] or any(a.startswith('covc_csr') for a in sys.argv[1:])):
    _covc_csr_table()

TESTS += [
    ('covc_csr_' + name, 'tb_covc_csr', filelist('') + ['-I' + CSRTAB_DIR, t('tb_covc_csr.sv')], gp, [],
     check_pass(r'TB PASS'), 'COV-C CSR: ' + desc)
    for name, gp, desc in [
        ('n1', ['CSR_PNF_N=1', 'SEED=1'], 'register block alone, PARA_CFD_PNF_*_COUNT = 1: reset values, rw/rwi/w1c/ro '
         'access rules, hardware loads, byte strobes, PSLVERR, reserved offsets, reset (HDS 11.4, REQ-IF-001)'),
        ('n8', ['CSR_PNF_N=8', 'SEED=2'], 'register block alone, PARA_CFD_PNF_*_COUNT = 8 (maximum): the same checks '
         'with every wake-up filter register built'),
    ]
]
# --- impl-2026-12-21 COV-C end ---
# --- impl-2026-12-21 B6-X begin ---
# BUG-605 (part) and BUG-619: tb_b6x_txh MODE 1 against the transmit model can_tx_model.py (TEST-045 profile 'retry':
# random requests, cancellations, confirms, FIFO/queue splits, retry codes, dar, lost arbitration, event FIFO full).
B6XVEC = {k: os.path.join(os.path.dirname(BUILD), 'b6x_%s_vec.txt' % k) for k in ('txcmp', 'txretry', 'rxcmp', 'ttcmp')}
B6XGEN = [('txcmp', 'can_tx_model.py', ['40', '1', 'cmp']), ('txretry', 'can_tx_model.py', ['40', '2', 'retry']),
          ('rxcmp', 'can_rx_model.py', ['60', '1']), ('ttcmp', 'can_tt_model.py', ['24', '1'])]


def _b6x_vectors():
    os.makedirs(os.path.dirname(BUILD), exist_ok=True)
    for k, model, args in B6XGEN:
        g = subprocess.run([sys.executable, os.path.join(IP, 'verification', 'models', model), 'cmpvectors', B6XVEC[k]] + args,
                           capture_output=True, text=True)
        print(('PASS' if g.returncode == 0 else 'FAIL') + '  b6x_vectors_%s  ' % k + (g.stdout + g.stderr).strip())


if __name__ == '__main__' and (not sys.argv[1:] or any(a.startswith('b6x_') for a in sys.argv[1:])):
    _b6x_vectors()

TESTS += [
    ('b6x_txh_cmp', 'tb_b6x_txh', filelist('') + [t('tb_b6x_txh.sv')], ['MODE=1'], ['+VECTORS=' + B6XVEC['txcmp']],
     check_pass(r'TB PASS'), 'B6-X TXH vs can_tx_model (TEST-044): candidates, priority keys, FIFO/queue, express, TRTX (BUG-605)'),
    ('b6x_txh_retry', 'tb_b6x_txh', filelist('') + [t('tb_b6x_txh.sv')], ['MODE=1'], ['+VECTORS=' + B6XVEC['txretry']],
     check_pass(r'TB PASS'),
     'B6-X TXH vs can_tx_model (TEST-045 retry profile): order, cancel, retry codes, dar, FIFO get index (BUG-605, BUG-619)'),
    ('b6x_txh_budget', 'tb_b6x_txh', filelist('') + [t('tb_b6x_txh.sv')], ['MODE=2'], [], check_pass(r'TB PASS'),
     'B6-X TXH (TEST-046, REQ-MSG-016): re-scan and fetch time within the 10.12.5 budget for wait states 0..7 (BUG-605)'),
    ('b6x_rxh_cmp', 'tb_b6x_rxh', filelist('') + [t('tb_b6x_rxh.sv')], ['MODE=1'], ['+VECTORS=' + B6XVEC['rxcmp']],
     check_pass(r'TB PASS'), 'B6-X RXH vs can_rx_model (TEST-042, TEST-014, TEST-019): filters, store, acknowledge, overwrite, blocking (BUG-605)'),
    ('b6x_rxh_budget', 'tb_b6x_rxh', filelist('') + [t('tb_b6x_rxh.sv')], ['MODE=2'], [], check_pass(r'TB PASS'),
     'B6-X RXH (TEST-043, REQ-MSG-013/014): frames through m_canfd_cdc, store within the budget (BUG-605)'),
    ('b6x_tt_seq', 'tb_b6x_tt', filelist('') + [t('tb_b6x_tt.sv')], ['CASE=1'], ['+VECTORS=' + B6XVEC['ttcmp']],
     check_pass(r'TB PASS'), 'B6-X TT vs can_tt_model (TEST-051): random trigger lists of a level-1 time slave (BUG-608)'),
    ('b6x_tt_ntu', 'tb_b6x_tt', filelist('') + [t('tb_b6x_tt.sv')], ['CASE=2'], [], check_pass(r'TB PASS'),
     'B6-X TT (TEST-054): network time unit generator, level 1 (BUG-608)'),
    ('b6x_tt_ntu_l2', 'tb_b6x_tt', filelist('') + [t('tb_b6x_tt.sv')], ['CASE=2', 'L2=1'], [], check_pass(r'TB PASS'),
     'B6-X TT (TEST-054): network time unit generator, level 2 (BUG-608)'),
    ('b6x_tt_drift', 'tb_b6x_tt', filelist('') + [t('tb_b6x_tt.sv')], ['CASE=3', 'L2=1'], [], check_pass(r'TB PASS'),
     'B6-X TT (TEST-054): level 2 drift compensation -5000 to +5000 ppm, limit SDL (BUG-608)'),
    ('b6x_tt_drift_max', 'tb_b6x_tt', filelist('') + [t('tb_b6x_tt.sv')], ['CASE=3', 'L2=1', 'NUMCFG3=65504', 'DENOM3=8190'], [],
     check_pass(r'TB PASS'), 'B6-X TT (TEST-054): level 2 drift compensation with NumCfg 131040, NumAct above 17 bits (BUG-620)'),
]
# --- impl-2026-12-21 B6-X end ---
# --- impl-2026-12-21 B6-Y begin ---
# BUG-606 (REQ-VER-002: CFG-MIN and the parameter extremes) and BUG-607 (safety level presets): system builds of three
# m_canfd_top nodes and the reference node (verification/env/system), each with its build defines of can_node.sv. The pass
# needs "TB PASS", no FAIL line, and the bus monitor and its scoreboard with no failure (as run_system.py).
SYS = os.path.join(IP, 'verification', 'env', 'system')
SYST = os.path.join(IP, 'verification', 'tests', 'system')


def _b6y_sys(test, defines):
    return (['-f', 'filelist.f', '-I' + SYS, '-I' + SYST, '-MAKEFLAGS', '-j4'] + ['+define+%s' % d for d in defines] +
            [os.path.join(SYS, s) for s in ('can_iso_pkg.sv', 'can_bus_monitor.sv', 'can_bfm.sv', 'can_node.sv', 'can_bus.sv')] +
            [os.path.join(SYST, test + '.sv')])


def _b6y_check(out):
    return (bool(re.search(r'TB PASS:\s*[1-9]\d* checks,\s*0 errors', out)) and 'FAIL' not in out and
            bool(re.search(r'BUSMON SUMMARY:.*fail=0\b', out)) and bool(re.search(r'BUSMON-SB SUMMARY:.*unmatched=0\b', out)))


B6Y_MIN = ['FD_EN_N=0', 'NISO_EN_N=0', 'RTR_EN_N=0', 'TDC_EN_N=0', 'TXEVT_EN_N=0', 'TRTX_EN_N=0', 'TS_EN_N=0', 'TOUT_EN_N=0',
           'DMA_EN_N=0', 'PN_EN_N=0', 'RED_EN_N=0', 'IRQ_INJ_N=0', 'RXFIFO_NUM_N=1', 'RXBUF_MAX_N=0', 'TXBUF_MAX_N=4',
           'MRAM_AW_N=10', 'RXHOLD_DEPTH_N=2', 'DATA_MAX_N=8']
B6Y_EXT = ['FD_EN_N=1', 'NISO_EN_N=0', 'TRTX_EN_N=0', 'TS_W_N=16', 'TOUT_EN_N=0', 'DMA_EN_N=0', 'RED_EN_N=0', 'IRQ_INJ_N=0',
           'RXFIFO_NUM_N=1', 'MRAM_AW_N=8', 'RXBUF_MAX_N=1', 'TXBUF_MAX_N=1', 'RXF_MAX_N=2', 'TXE_MAX_N=1', 'DATA_MAX_N=12',
           'PN_NUM_N=8', 'RXHOLD_DEPTH_N=8', 'TXH_PIPE_N0=2', 'TXH_PIPE_N1=2', 'TXH_PIPE_N2=2']
TESTS += [
    ('b6y_cfg_min', 'tb_sys_cfgx', _b6y_sys('tb_sys_cfgx', B6Y_MIN), [], [], _b6y_check,
     'B6-Y CFG-MIN (HDS section 8): register, smoke, FD and remote frames refused, no Tx event, no DMA request, reset (BUG-606)'),
    ('b6y_cfg_ext', 'tb_sys_cfgx', _b6y_sys('tb_sys_cfgx', B6Y_EXT), [], [], _b6y_check,
     'B6-Y size extremes: MRAM_AW 8, TXBUF_MAX 1, RXF_MAX 2, TXE_MAX 1, DATA_MAX 12, RXBUF_MAX 1, PN_NUM 8, RXHOLD_DEPTH 8, '
     'TXH_PIPE_STAGES 2, TS_W 16 with FD (BUG-606)'),
    ('b6y_saf_l1', 'tb_sys_saflvl', _b6y_sys('tb_sys_saflvl', ['SAF_LEVEL_N=1']), [], [], _b6y_check,
     'B6-Y PARA_CANFD_SAF_LEVEL = 1 alone: preset flags, RAM errors, RAM watchdog, CNT absent, injection (BUG-607, PB-37)'),
    ('b6y_saf_l2', 'tb_sys_saflvl', _b6y_sys('tb_sys_saflvl', ['SAF_LEVEL_N=2']), [], [], _b6y_check,
     'B6-Y PARA_CANFD_SAF_LEVEL = 2 alone (CFG-SAFE without DUP): counter compare, RAM errors, RAM watchdog, injection (BUG-607, PB-37)'),
]
# TEST-030 / TEST-062 elaboration sweep (legal configurations build, illegal combinations of HDS section 8 stop with
# REQ-PARAM-002); run only when named, like covc_csr_table: python run_regression.py b6y_param_sweep
if __name__ == '__main__' and 'b6y_param_sweep' in sys.argv[1:]:
    _ps = subprocess.run([sys.executable, os.path.join(HERE, 'tools', 'param_sweep.py'), '--jobs', '2'],
                         env=dict(env(), VERILATOR=VERILATOR), capture_output=True, text=True)
    print(_ps.stdout + _ps.stderr)
    print(('PASS' if _ps.returncode == 0 else 'FAIL') + '  b6y_param_sweep  ' +
          ((_ps.stdout.strip().splitlines() or ['no output'])[-1]))
# --- impl-2026-12-21 B6-Y end ---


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
    # Structural CDC and RDC gate (BUG-611): every crossing has a known synchronizer, every flop has the reset of its own
    # domain. Needs yosys with the slang plugin like param_elab; the result file keeps the RTL commit and hashes.
    if not wanted or 'cdc_struct' in wanted:
        cs = subprocess.run([sys.executable, os.path.join(HERE, 'tools', 'cdc_struct_check.py'), '--out',
                             os.path.join(os.path.dirname(BUILD), 'cdc_struct')], cwd=RTL, capture_output=True, text=True)
        last = (cs.stdout.strip().splitlines() or ['no output'])[-1]
        results.append(('cdc_struct', cs.returncode == 0 and 'RESULT: 0 findings' in cs.stdout,
                        'structural CDC/RDC check of 3 builds: ' + last))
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

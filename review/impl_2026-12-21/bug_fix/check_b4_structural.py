#!/usr/bin/env python3
"""Structural and elaboration checks of batch B4 (impl review 2026-12-21). Read-only on the IP.

Usage (Windows, OSS CAD Suite slang):  python check_b4_structural.py <check> [--ip <016_CAN_Controller folder>]
Checks (each prints CHECK <name>: PASS|FAIL and the reasons; exit 1 on FAIL):
  elab_illegal   BUG-406/408/411/413/418: every illegal parameter value of HDS section 8 (REQ-PARAM-002, REQ-SAFE-004) and
                 of the review (RXHOLD_DEPTH, TXH_PIPE_STAGES) must stop slang with an error that names the parameter;
                 every legal configuration must build with 0 errors.
  feat_removal   BUG-412/405: with PARA_CANFD_TDC_EN / DMA_EN / TT_EN = 0 the instances u_tdc / u_dma / u_tt (and the TT
                 crossings of u_cdc) must not exist (REQ-PARAM-001 "no bit of its state shall remain").
  saf_level      BUG-407: with SAF_LEVEL = 1 / 2 the producers u_mram (RAM, WDT) and u_eml (CNT) must get the build bit 1.
  regpar_scope   BUG-414: every protected configuration register (m_canfd_wprot) must be covered by the parity map
                 (REQ-SAFE-003 "every configuration register shall carry a parity bit").
  readme_status  BUG-416: the README must not say that PARA_CANFD_SAF_DUP_EN does not instantiate the duplicate core.
  output_regs    BUG-419: the listed IP outputs must be driven by a flop (REQ-RTL-002 "every output ... a register output").
  sva006         BUG-420: an assertion with the tag SVA-006 must exist in rtl/ or verification/.
The environment variable OSS_CAD_SUITE points at the OSS CAD Suite (default C:/AIUsage/shared/eda/oss-cad-suite-20261220/oss-cad-suite).
"""
import argparse
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
OSS = os.environ.get('OSS_CAD_SUITE', r'C:/AIUsage/shared/eda/oss-cad-suite-20261220/oss-cad-suite')


def env():
    e = dict(os.environ)
    e['PATH'] = os.pathsep.join([os.path.join(OSS, 'bin'), os.path.join(OSS, 'lib'), e.get('PATH', '')])
    return e


def slang(rtl, gparams, tool='slang'):
    cmd = [os.path.join(OSS, 'bin', tool + '.exe' if os.name == 'nt' else tool), '-f', 'filelist.f', '--top', 'm_canfd_top']
    if tool == 'slang-hier':
        cmd += ['--params']
    for g in gparams:
        cmd += ['-G', g]
    r = subprocess.run(cmd, cwd=rtl, env=env(), capture_output=True, text=True, errors='replace')
    return r.returncode, r.stdout + r.stderr


# (name, -G list, parameter that the error message must name) - HDS section 8 "Illegal combinations" and review extras
ILLEGAL = [
    ('niso_without_fd', ['PARA_CANFD_FD_EN=0', 'PARA_CANFD_TDC_EN=0', 'PARA_CANFD_NISO_EN=1'], 'PARA_CANFD_NISO_EN'),
    ('tdc_ne_fd_a', ['PARA_CANFD_TDC_EN=0'], 'PARA_CANFD_TDC_EN'),
    ('tdc_ne_fd_b', ['PARA_CANFD_FD_EN=0', 'PARA_CANFD_NISO_EN=0', 'PARA_CANFD_DATA_MAX=8'], 'PARA_CANFD_TDC_EN'),
    ('tsext_without_ts', ['PARA_CANFD_TS_EN=0', 'PARA_CANFD_TS_EXT_EN=1'], 'PARA_CANFD_TS_EXT_EN'),
    ('l2_without_tt', ['PARA_CANFD_TT_L2_EN=1'], 'PARA_CANFD_TT_L2_EN'),
    ('extsync_without_l2', ['PARA_CANFD_TT_EN=1', 'PARA_CANFD_TT_EXTSYNC_EN=1'], 'PARA_CANFD_TT_EXTSYNC_EN'),
    ('ts_w_24', ['PARA_CANFD_TS_W=24'], 'PARA_CANFD_TS_W'),
    ('ts_w_64', ['PARA_CANFD_TS_W=64'], 'PARA_CANFD_TS_W'),
    ('pn_num_0', ['PARA_CANFD_PN_NUM=0'], 'PARA_CANFD_PN_NUM'),
    ('pn_num_9', ['PARA_CANFD_PN_NUM=9'], 'PARA_CANFD_PN_NUM'),
    ('trig_num_0', ['PARA_CANFD_TT_EN=1', 'PARA_CANFD_TRIG_NUM=0'], 'PARA_CANFD_TRIG_NUM'),
    ('trig_num_65', ['PARA_CANFD_TT_EN=1', 'PARA_CANFD_TRIG_NUM=65'], 'PARA_CANFD_TRIG_NUM'),
    ('mram_aw_7', ['PARA_CANFD_MRAM_AW=7'], 'PARA_CANFD_MRAM_AW'),
    ('mram_aw_15', ['PARA_CANFD_MRAM_AW=15'], 'PARA_CANFD_MRAM_AW'),
    ('txbuf_0', ['PARA_CANFD_TXBUF_MAX=0'], 'PARA_CANFD_TXBUF_MAX'),
    ('txbuf_33', ['PARA_CANFD_TXBUF_MAX=33'], 'PARA_CANFD_TXBUF_MAX'),
    ('rxbuf_65', ['PARA_CANFD_RXBUF_MAX=65'], 'PARA_CANFD_RXBUF_MAX'),
    ('rxf_max_1', ['PARA_CANFD_RXF_MAX=1'], 'PARA_CANFD_RXF_MAX'),
    ('rxf_max_65', ['PARA_CANFD_RXF_MAX=65'], 'PARA_CANFD_RXF_MAX'),
    ('rxfifo_num_3', ['PARA_CANFD_RXFIFO_NUM=3'], 'PARA_CANFD_RXFIFO_NUM'),
    ('dma_hs_2', ['PARA_CANFD_DMA_HS=2'], 'PARA_CANFD_DMA_HS'),
    ('data_max_10', ['PARA_CANFD_DATA_MAX=10'], 'PARA_CANFD_DATA_MAX'),
    ('data_max_16_classic', ['PARA_CANFD_FD_EN=0', 'PARA_CANFD_NISO_EN=0', 'PARA_CANFD_TDC_EN=0', 'PARA_CANFD_DATA_MAX=16'], 'PARA_CANFD_DATA_MAX'),
    ('txe_max_0', ['PARA_CANFD_TXE_MAX=0'], 'PARA_CANFD_TXE_MAX'),
    ('txe_max_33', ['PARA_CANFD_TXE_MAX=33'], 'PARA_CANFD_TXE_MAX'),
    ('saf_level_3', ['PARA_CANFD_SAF_LEVEL=3'], 'PARA_CANFD_SAF_LEVEL'),
    ('saf_trg_without_tt', ['PARA_CANFD_SAF_TRG_EN=1'], 'PARA_CANFD_SAF_TRG_EN'),
    ('saf_dma_without_dma', ['PARA_CANFD_DMA_EN=0', 'PARA_CANFD_SAF_DMA_EN=1'], 'PARA_CANFD_SAF_DMA_EN'),
    ('saf_auto_16384', ['PARA_CANFD_SAF_AUTO_MASK=16384'], 'PARA_CANFD_SAF_AUTO_MASK'),
    ('saf_auto_unbuilt', ['PARA_CANFD_SAF_AUTO_MASK=1'], 'PARA_CANFD_SAF_AUTO_MASK'),
    ('saf_ram_en_2', ['PARA_CANFD_SAF_RAM_EN=2'], 'PARA_CANFD_SAF_RAM_EN'),
    ('fd_en_2', ['PARA_CANFD_FD_EN=2'], 'PARA_CANFD_FD_EN'),
    ('cell_type_2', ['PARA_CANFD_CELL_TYPE=2'], 'PARA_CANFD_CELL_TYPE'),
    ('dup_held_2', ['PARA_CANFD_SAF_DUP_HELD_EN=2'], 'PARA_CANFD_SAF_DUP_HELD_EN'),
    # not in the HDS list, needed by the RTL (review PB-35 / F-47 / F-50)
    ('rxhold_3', ['PARA_CANFD_RXHOLD_DEPTH=3'], 'PARA_CANFD_RXHOLD_DEPTH'),
    ('rxhold_1', ['PARA_CANFD_RXHOLD_DEPTH=1'], 'PARA_CANFD_RXHOLD_DEPTH'),
    ('txh_pipe_3', ['PARA_CANFD_TXH_PIPE_STAGES=3'], 'PARA_CANFD_TXH_PIPE_STAGES'),
]

# legal points (lint configurations of lint/lint_20261205/configs.txt and of the review lint run that the HDS allows)
LEGAL = [
    ('full', []),
    ('full_pipe2', ['PARA_CANFD_TXH_PIPE_STAGES=2']),
    ('min', ['PARA_CANFD_FD_EN=0', 'PARA_CANFD_NISO_EN=0', 'PARA_CANFD_RTR_EN=0', 'PARA_CANFD_TDC_EN=0', 'PARA_CANFD_TXEVT_EN=0',
             'PARA_CANFD_TRTX_EN=0', 'PARA_CANFD_TS_EN=0', 'PARA_CANFD_TOUT_EN=0', 'PARA_CANFD_DMA_EN=0', 'PARA_CANFD_PN_EN=0',
             'PARA_CANFD_RED_EN=0', 'PARA_CANFD_IRQ_INJ_EN=0', 'PARA_CANFD_RXFIFO_NUM=1', 'PARA_CANFD_RXBUF_MAX=0',
             'PARA_CANFD_TXBUF_MAX=4', 'PARA_CANFD_MRAM_AW=10', 'PARA_CANFD_RXHOLD_DEPTH=2', 'PARA_CANFD_DATA_MAX=8']),
    ('fdlite_d16', ['PARA_CANFD_NISO_EN=0', 'PARA_CANFD_RTR_EN=0', 'PARA_CANFD_TRTX_EN=0', 'PARA_CANFD_TS_W=16',
                    'PARA_CANFD_DMA_EN=0', 'PARA_CANFD_PN_EN=0', 'PARA_CANFD_RED_EN=0', 'PARA_CANFD_IRQ_INJ_EN=0',
                    'PARA_CANFD_RXFIFO_NUM=1', 'PARA_CANFD_RXBUF_MAX=0', 'PARA_CANFD_TXBUF_MAX=8', 'PARA_CANFD_TXE_MAX=8',
                    'PARA_CANFD_RXF_MAX=16', 'PARA_CANFD_MRAM_AW=12', 'PARA_CANFD_DATA_MAX=16']),
    ('tt_extsync', ['PARA_CANFD_TT_EN=1', 'PARA_CANFD_TT_L2_EN=1', 'PARA_CANFD_TT_EXTSYNC_EN=1']),
    ('saf1', ['PARA_CANFD_SAF_LEVEL=1']),
    ('saf2_dcls_tt', ['PARA_CANFD_SAF_LEVEL=2', 'PARA_CANFD_SAF_DUP_EN=1', 'PARA_CANFD_TT_EN=1', 'PARA_CANFD_TT_L2_EN=1']),
    ('classic', ['PARA_CANFD_FD_EN=0', 'PARA_CANFD_NISO_EN=0', 'PARA_CANFD_TDC_EN=0', 'PARA_CANFD_DATA_MAX=8']),
    ('data12_rxf1', ['PARA_CANFD_DATA_MAX=12', 'PARA_CANFD_RXFIFO_NUM=1', 'PARA_CANFD_RXHOLD_DEPTH=4']),
    ('pn1_rxbuf0', ['PARA_CANFD_PN_NUM=1', 'PARA_CANFD_RXBUF_MAX=0']),
    ('dmahs_tsext32', ['PARA_CANFD_DMA_HS=1', 'PARA_CANFD_TS_EXT_EN=1']),
    ('auto_ram_built', ['PARA_CANFD_SAF_RAM_EN=1', 'PARA_CANFD_SAF_AUTO_MASK=1']),
]


def chk_elab_illegal(ip):
    rtl = os.path.join(ip, 'rtl')
    bad = []
    with ThreadPoolExecutor(6) as ex:
        ill = list(ex.map(lambda c: (c, slang(rtl, c[1])), ILLEGAL))
        leg = list(ex.map(lambda c: (c, slang(rtl, c[1])), LEGAL))
    for (name, g, par), (rc, out) in ill:
        errs = [l for l in out.splitlines() if 'error' in l.lower()]
        named = any(par in l for l in errs)
        state = 'rejected, names %s' % par if (rc != 0 and named) else ('rejected, message does not name %s' % par if rc != 0 else 'ACCEPTED')
        print('  illegal %-22s %-60s %s' % (name, ' '.join(g), state))
        if not (rc != 0 and named):
            bad.append('illegal %s: %s' % (name, state))
    for (name, g), (rc, out) in leg:
        m = re.search(r'Build (succeeded|failed): (\d+) errors?', out)
        state = 'builds' if rc == 0 else 'FAILS: ' + ' | '.join(l for l in out.splitlines() if 'error' in l)[:200]
        print('  legal   %-22s %s' % (name, state))
        if rc != 0:
            bad.append('legal %s does not build' % name)
    return bad


def hier(ip, g):
    rc, out = slang(os.path.join(ip, 'rtl'), g, 'slang-hier')
    if rc != 0:
        raise SystemExit('slang-hier failed: ' + out[-500:])
    return out


def chk_feat_removal(ip):
    bad = []
    cases = [
        ('TDC_EN=0 (classic, legal)', ['PARA_CANFD_FD_EN=0', 'PARA_CANFD_NISO_EN=0', 'PARA_CANFD_TDC_EN=0', 'PARA_CANFD_DATA_MAX=8'], [r'm_canfd_top\.u_tdc"']),
        ('DMA_EN=0', ['PARA_CANFD_DMA_EN=0'], [r'm_canfd_top\.u_dma"']),
        ('TT_EN=0 (default)', [], [r'm_canfd_top\.u_tt"', r'm_canfd_top\.u_cdc\.u_vlsit_afifo_top_1"',
                                   r'm_canfd_top\.u_cdc\.u_canfd_sync_hsk_4"', r'm_canfd_top\.u_cdc\.u_canfd_sync_hsk_5"',
                                   r'm_canfd_top\.u_cdc\.u_canfd_sync_hsk_8"', r'm_canfd_top\.u_cdc\.u_vlsit_event_sync_3"']),
    ]
    for name, g, pats in cases:
        out = hier(ip, g)
        for p in pats:
            present = re.search(p, out) is not None
            print('  %-28s instance %-45s %s' % (name, p.replace('\\', '').rstrip('"'), 'PRESENT' if present else 'absent'))
            if present:
                bad.append('%s: %s still instantiated' % (name, p.replace('\\', '').rstrip('"')))
    return bad


def chk_saf_level(ip):
    bad = []
    for lvl, want in (('1', {'u_mram': ['PARA_CANFD_SAF_RAM_EN', 'PARA_CANFD_SAF_WDT_EN']}),
                      ('2', {'u_mram': ['PARA_CANFD_SAF_RAM_EN', 'PARA_CANFD_SAF_WDT_EN'], 'u_eml': ['PARA_CANFD_SAF_CNT_EN']})):
        out = hier(ip, ['PARA_CANFD_SAF_LEVEL=' + lvl])
        for inst, pars in want.items():
            line = next((l for l in out.splitlines() if 'Instance="m_canfd_top.%s"' % inst in l), '')
            for p in pars:
                m = re.search(p + r"=32'd(\d+)", line)
                v = m.group(1) if m else '?'
                print('  SAF_LEVEL=%s %-7s %-24s = %s (expected 1)' % (lvl, inst, p, v))
                if v != '1':
                    bad.append('SAF_LEVEL=%s: %s.%s = %s' % (lvl, inst, p, v))
    return bad


def chk_regpar_scope(ip):
    w = open(os.path.join(ip, 'rtl', 'm_canfd_wprot.sv'), encoding='utf-8').read()
    addr = dict(re.findall(r"LPARA_ADDR_(CFD_\w+)\s*=\s*32'h([0-9A-Fa-f_]+)", w))
    prot = sorted(set(re.findall(r'LPARA_ADDR_(CFD_\w+)[,:]', w.split('p_com_decode')[1].split('endcase')[0])))
    m = open(os.path.join(ip, 'rtl', 'm_canfd_regpar_map.svh'), encoding='utf-8').read()
    cov = set(int(x, 16) for x in re.findall(r"16'h([0-9A-Fa-f]{4})", m))
    bad = []
    for r in prot:
        a = int(addr[r].replace('_', ''), 16)
        state = 'covered' if a in cov else 'NOT COVERED'
        print('  protected %-14s 0x%03X parity %s' % (r.lower(), a, state))
        if a not in cov:
            bad.append('%s (0x%03X) is protected configuration without parity' % (r.lower(), a))
    return bad


def chk_readme(ip):
    bad = []
    for i, l in enumerate(open(os.path.join(ip, 'README.md'), encoding='utf-8'), 1):
        for pat in (r'DUP_EN` does not yet instantiate', r'DUP_EN` chưa tạo lõi'):
            if re.search(pat, l):
                bad.append('README.md:%d stale note "%s"' % (i, pat))
                print('  README.md:%d contains the stale note: %s' % (i, pat))
    return bad


OUTPUTS = [('m_canfd_irq.sv', 'o_irq_0'), ('m_canfd_irq.sv', 'o_irq_1'), ('m_canfd_pwr.sv', 'o_trcv_en'),
           ('m_canfd_pwr.sv', 'o_can_tx'), ('m_canfd_pwr.sv', 'o_can_tx_b'), ('m_canfd_mram.sv', 'o_mram_req'),
           ('m_canfd_mram.sv', 'o_mram_be'), ('m_canfd_top.sv', 'o_saf_err')]
# Phase B (engineer decision D13, 2026-12-22): documented REQ-RTL-002 exceptions (HDS 4.x port table). They are listed,
# not failed. o_mram_be is the same state decode as o_mram_req (byte enables valid only with the request).
EXCEPTIONS = {'o_can_tx': 'Tx path: a flop would add one clock to the loop delay (TDC)',
              'o_can_tx_b': 'Tx path: a flop would add one clock to the loop delay (TDC)',
              'o_mram_req': 'RAM handshake: decode of the reg_mram_state flop',
              'o_mram_be': 'same decode as o_mram_req, valid only with the request'}


def chk_output_regs(ip):
    bad = []
    for f, o in OUTPUTS:
        src = open(os.path.join(ip, 'rtl', f), encoding='utf-8').read()
        m = re.search(r'assign\s+%s\s*=\s*(.*?);' % o, src, re.S)
        rhs = ' '.join(m.group(1).split()) if m else '(not an assign)'
        flop = re.fullmatch(r'reg_\w+', rhs) is not None
        exc = (not flop) and o in EXCEPTIONS
        print('  %-16s %-14s <- %s  [%s]' % (f, o, rhs[:90], 'flop' if flop else
                                              ('EXCEPTION: ' + EXCEPTIONS[o]) if exc else 'LOGIC'))
        if not flop and not exc:
            bad.append('%s %s is driven by logic: %s' % (f, o, rhs[:80]))
    return bad


def chk_sva006(ip):
    hits = []
    for d in ('rtl', 'verification'):
        for root, _, files in os.walk(os.path.join(ip, d)):
            if 'sim' in root.split(os.sep):
                continue
            for fn in files:
                if fn.endswith(('.sv', '.svh', '.v')):
                    t = open(os.path.join(root, fn), encoding='utf-8', errors='replace').read()
                    if 'SVA-006' in t and re.search(r'assert\s+property', t):
                        hits.append(os.path.join(root, fn))
    print('  files with SVA-006 and an assert property: %d' % len(hits))
    return [] if hits else ['no assertion SVA-006 in rtl/ or verification/']


CHECKS = {'elab_illegal': chk_elab_illegal, 'feat_removal': chk_feat_removal, 'saf_level': chk_saf_level,
          'regpar_scope': chk_regpar_scope, 'readme_status': chk_readme, 'output_regs': chk_output_regs,
          'sva006': chk_sva006}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('check', choices=sorted(CHECKS))
    ap.add_argument('--ip', default=os.path.abspath(os.path.join(HERE, '..', '..', '..')))
    a = ap.parse_args()
    bad = CHECKS[a.check](a.ip)
    for b in bad:
        print('  FAIL: ' + b)
    print('CHECK %s: %s (%d findings)' % (a.check, 'PASS' if not bad else 'FAIL', len(bad)))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())

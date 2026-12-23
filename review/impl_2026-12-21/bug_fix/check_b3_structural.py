#!/usr/bin/env python3
"""Structural checks of batch B3 (implementation review 2026-12-21) for findings that are not simulated behaviour.

Usage: python check_b3_structural.py <check> [--ip <016_CAN_Controller folder>]
Checks (each prints PASS or FAIL lines and ends with 'RESULT: PASS' or 'RESULT: FAIL'; exit 0 only on PASS):
  s3_reaction  BUG-315: m_canfd_tt has a CAN bus-off input and an output that requests INIT / bus monitoring on an S3
               fault, and the top connects that output to more than the status snapshot (HDS 10.13.10, REQ-TT-011).
  ecs_numcfg   BUG-316: cfd_tt_turn can be written outside INIT and its numcfg reaches TT outside the INIT-edge
               snapshot, so ECS can load a new NumCfg at run time (REQ-TT-013, debug.json numcfg).
  ref_layout   BUG-320: m_canfd_tt uses named localparams for the reference-message layout and no literal bit slice
               of the frame record at bytes 0..3 of the data field (REQ-TT-017).
  rdlc_reset   BUG-321: the reset value of cfd_tt_mtx.rdlc lies in its legal range 1..8 (debug.json and the generated
               RTL), or m_canfd_tt checks the DLC for level 1 (HDS 10.13.5).
Standard library only.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def read(ip, rel):
    with open(os.path.join(ip, rel), encoding='utf-8', errors='replace') as f:
        return f.read()


def strip_comments(text):
    text = re.sub(r'/\*.*?\*/', '', text, flags=re.S)
    return re.sub(r'//[^\n]*', '', text)


def s3_reaction(ip):
    tt = strip_comments(read(ip, 'rtl/m_canfd_tt.sv'))
    top = strip_comments(read(ip, 'rtl/m_canfd_top.sv'))
    res = []
    res.append(('m_canfd_tt has a bus-off input', bool(re.search(r'input\s+wire\s+\w*\s*i_\w*bus_off\w*', tt))))
    # phase B (2026-12-22): the request output may be named o_tt_*init*, o_tt_*mon* or o_tt_*s3*; the top must read the
    # net on that output beyond its declaration and driver (phase A looked only at w_tt_fail_can, a guessed name)
    m = re.search(r'output\s+logic\s+\w*\s*(o_tt_\w*(?:init|mon|s3)\w*)', tt)
    res.append(('m_canfd_tt has an S3 INIT / monitor request output', m is not None))
    net = None
    if m:
        c = re.search(r'\.' + m.group(1) + r'\s*\(\s*(\w+)\s*\)', top)
        net = c.group(1) if c else None
    readers = 0
    for nm in [n for n in (net, 'w_tt_fail_can') if n]:
        for mm in re.finditer(r'\b%s\b' % nm, top):
            pos = mm.start()
            line = top[top.rfind('\n', 0, pos) + 1: top.find('\n', pos)]
            if 'logic' in line.split(nm)[0] or '.o_tt_' in line or 'i_sts_can' in line:
                continue
            readers += 1
    res.append(('top reads the S3 request (%s) beyond its declaration, driver and status snapshot (%d uses)' % (net, readers),
                readers > 0))
    return res


def ecs_numcfg(ip):
    wp = strip_comments(read(ip, 'rtl/m_canfd_wprot.sv'))
    cdc = strip_comments(read(ip, 'rtl/m_canfd_cdc.sv'))
    res = []
    blk = re.search(r'casez\s*\(\{16\'d0,\s*i_apb_paddr\}\)(.*?)w_cfg_addr_full\s*=\s*1\'b1', wp, re.S)
    prot = blk is not None and 'LPARA_ADDR_CFD_TT_TURN' in blk.group(1)
    res.append(('cfd_tt_turn is writable outside INIT (not in the INIT/CCE protected list)', not prot))
    snap = re.search(r'if\s*\(w_init_can_sync\s*!=\s*reg_init_can_d\)\s*begin\s*reg_cfg_can\s*<=\s*i_cfg_bus', cdc)
    other = re.search(r'numcfg', cdc)
    res.append(('numcfg reaches CAN outside the INIT-edge snapshot (own transfer with ECS)', snap is None or other is not None))
    return res


def ref_layout(ip):
    tt = strip_comments(read(ip, 'rtl/m_canfd_tt.sv'))
    res = []
    res.append(('named localparams of the reference layout (LPARA_REF_..._LSB/OFF)',
                bool(re.search(r'localparam[^;]*LPARA_REF_\w*(BYTE|OFF|LSB|BIT)\w*', tt))))
    lit = re.findall(r'frame_can\[(1[2-5]\d)(?::(1[2-5]\d))?\]', tt)
    res.append(('no literal slice of the frame record in bits 128..159 (%d found: %s)' % (len(lit), sorted(set(':'.join(x).strip(':') for x in lit))),
                len(lit) == 0))
    return res


def rdlc_reset(ip):
    res = []
    dj = json.loads(read(ip, "spec/csr/debug.json"), strict=False)
    found = []

    def walk(o):
        if isinstance(o, dict):
            if o.get('Bit Name') == 'rdlc':
                found.append(o.get('Reset Value'))
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)
    walk(dj)
    val = int(found[0], 16) if found else -1
    csr = read(ip, 'rtl/csr/m_vlsit_csr_canfd.sv')
    m = re.search(r"reg_cfd_tt_mtx_rdlc\s*<=\s*4'h([0-9A-Fa-f])\s*;", csr)
    rv = int(m.group(1), 16) if m else -1
    # phase B (2026-12-22): the reset value is checked on its own (decision D-321-1 A: reset 0x4 by the B4 CSR
    # regeneration); the RTL range check is verified by tt_b3_rdlc0 and reported here for information only
    tt = strip_comments(read(ip, 'rtl/m_canfd_tt.sv'))
    l1chk = bool(re.search(r"i_ref_dlc\s*==\s*4'd0", tt))
    res.append(('debug.json reset value of rdlc is legal (1..8): %s' % found, 1 <= val <= 8))
    res.append(('generated RTL reset value of rdlc is legal (1..8): %d' % rv, 1 <= rv <= 8))
    print('INFO m_canfd_tt range check of rdlc (dlc 0 -> cfe) present: %s' % l1chk)
    return res


CHECKS = {'s3_reaction': s3_reaction, 'ecs_numcfg': ecs_numcfg, 'ref_layout': ref_layout, 'rdlc_reset': rdlc_reset}


def main():
    args = sys.argv[1:]
    ip = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
    if '--ip' in args:
        ip = args[args.index('--ip') + 1]
    if not args or args[0] not in CHECKS:
        print(__doc__)
        return 2
    res = CHECKS[args[0]](ip)
    for what, ok in res:
        print('%s %s' % ('PASS' if ok else 'FAIL', what))
    good = all(ok for _, ok in res)
    print('RESULT: %s %s' % ('PASS' if good else 'FAIL', args[0]))
    return 0 if good else 1


if __name__ == '__main__':
    sys.exit(main())

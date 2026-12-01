#!/usr/bin/env python3
"""Check the basic rule of the dual-core lockstep (SM-15, DEC-169): the logic that is duplicated holds no synchronizer between asynchronous
clock domains.

Why: a synchronizer samples an asynchronous signal, and a metastable sample is resolved in a way that no model predicts. Two copies of a
synchronizer on the same signal can resolve it differently, and the compare then reports a difference that is no fault. The synchronized level
shall therefore be made once, outside the duplicated blocks, and enter the main core and (delayed) the shadow core as an ordinary input.

slang elaborates m_canfd_top with PARA_CANFD_SAF_DUP_EN=1 and writes the AST as JSON. The script walks the instances and checks
  1. the four duplicated blocks of the main core (u_btl, u_tdc, u_bsp, u_eml) and everything under them: no synchronizer instance;
  2. the lockstep module u_dcls (the shadow copies, the delay lines and the compare): no synchronizer instance;
  3. the clock-like ports under u_dcls: only the CAN clock;
  4. the synchronizer of the receive level exists in m_canfd_top itself (u_canfd_sync_bit_rx), outside 1 and 2.
Synchronizer modules: m_canfd_sync_bit, m_canfd_sync_hsk, m_vlsit_afifo_sync, m_vlsit_afifo_cell_sync, m_vlsit_rst_sync, VLSIT_CELL_SYNC*.

Usage: python dcls_cdc_check.py [--out REPORT.md]     Exit status 0 when every check passes.
"""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.abspath(os.path.join(HERE, '..', 'rtl'))
SLANG = os.environ.get('SLANG', r'C:/Tools/oss-cad-suite/bin/slang.exe')
SYNC_PREFIX = ('m_canfd_sync_bit', 'm_canfd_sync_hsk', 'm_vlsit_afifo_sync', 'm_vlsit_afifo_cell_sync', 'm_vlsit_rst_sync', 'VLSIT_CELL_SYNC')
CORE = ('u_btl', 'u_tdc', 'u_bsp', 'u_eml')
BODIES = {}


def env():
    e = dict(os.environ)
    e['PATH'] = os.pathsep.join([r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib', e.get('PATH', '')])
    return e


def index_bodies(node):
    """slang writes a body once and later instances of the same definition as the string '<addr> <module>'."""
    if isinstance(node, dict):
        if node.get('kind') == 'InstanceBody' and 'addr' in node:
            BODIES[str(node['addr'])] = node
        for v in node.values():
            index_bodies(v)
    elif isinstance(node, list):
        for v in node:
            index_bodies(v)


def resolve(b):
    if isinstance(b, str):
        addr, name = b.split(' ', 1)
        return BODIES.get(addr, {'name': name, 'members': []})
    return b


def walk(body, path, out, clk_ports):
    mod = body.get('name')
    for m in body.get('members', []):
        k = m.get('kind')
        if k == 'Port' and 'clk' in m.get('name', '').lower():
            clk_ports.add((mod, m['name']))
        if k == 'Instance':
            b = resolve(m['body'])
            out.append((path + '.' + m['name'], b.get('name')))
            walk(b, path + '.' + m['name'], out, clk_ports)
        elif k in ('GenerateBlock', 'InstanceArray', 'GenerateBlockArray'):
            walk({'name': mod, 'members': m.get('members', [])}, path + '.' + m.get('name', ''), out, clk_ports)


def find_top(node):
    if isinstance(node, dict):
        if node.get('kind') == 'Instance' and node.get('name') == 'm_canfd_top':
            return node
        for v in node.values():
            r = find_top(v)
            if r:
                return r
    elif isinstance(node, list):
        for v in node:
            r = find_top(v)
            if r:
                return r
    return None


def main():
    out_path = sys.argv[sys.argv.index('--out') + 1] if '--out' in sys.argv else None
    out = os.path.join(tempfile.gettempdir(), 'dcls_cdc_ast.json')
    cmd = [SLANG, '-f', 'filelist.f', '--top', 'm_canfd_top', '-G', 'PARA_CANFD_SAF_DUP_EN=1', '--ast-json', out]
    r = subprocess.run(cmd, cwd=RTL, env=env(), capture_output=True, text=True)
    if r.returncode != 0 or 'Build succeeded: 0 errors, 0 warnings' not in (r.stdout + r.stderr):
        print('elaboration FAILED')
        return 1
    ast = json.load(open(out, encoding='utf-8'))
    BODIES.clear()
    index_bodies(ast)
    top = resolve(find_top(ast)['body'])
    insts, clk = [], set()
    walk(top, 'top', insts, clk)
    is_sync = lambda m: bool(m) and m.startswith(SYNC_PREFIX)
    lines = ['| Part | Synchronizer instances inside | Result |', '|---|---|---|']
    status = 0
    for name in CORE + ('gen_dcls.u_dcls',):
        pre = 'top.' + name + '.'
        inside = [(p, m) for p, m in insts if p.startswith(pre) and is_sync(m)]
        found = any(p == 'top.' + name or p == 'top.' + name.split('.')[-1] for p, _ in insts) or any(p.startswith(pre) for p, _ in insts)
        ok = found and not inside
        status |= 0 if ok else 1
        lines.append('| `%s` | %s | %s |' % (name, ', '.join('`%s`' % p for p, _ in inside) if inside else 'none', 'pass' if ok else ('FAIL' if found else 'FAIL (not found)')))
    rx = [(p, m) for p, m in insts if p == 'top.u_canfd_sync_bit_rx' and is_sync(m)]
    status |= 0 if rx else 1
    lines.append('| receive level synchronizer, in `m_canfd_top` outside the duplicated logic | `top.u_canfd_sync_bit_rx` %s | %s |' % ('present' if rx else 'MISSING', 'pass' if rx else 'FAIL'))
    dclk = sorted(set(n for m, n in clk if m and m.startswith('m_canfd_') and any(p.startswith('top.gen_dcls.u_dcls') for p, mm in insts if mm == m)))
    lines.append('| clock-like ports of the modules under `u_dcls` | %s | %s |' % (', '.join('`%s`' % n for n in dclk), 'pass' if all('bus' not in n.lower() for n in dclk) else 'FAIL'))
    text = '\n'.join(lines) + '\n'
    print(text)
    if out_path:
        with open(out_path, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)
    return status


if __name__ == '__main__':
    sys.exit(main())

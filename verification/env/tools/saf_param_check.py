#!/usr/bin/env python3
"""Check that every safety mechanism has an elaboration parameter and that the parameter adds or removes hardware.

For the default build (all PARA_CANFD_SAF_*_EN = 0) and for each parameter set to 1 alone, slang elaborates m_canfd_top and writes the
AST as JSON. The script lists the instance, generate-block and variable names that exist only with the parameter on. A parameter whose
list is empty has no named hardware of its own (it only gates an event or an enable); that is reported, not hidden.

Usage: python saf_param_check.py [--out REPORT.md]     (run from any folder; needs slang in the OSS CAD Suite)
Exit status 0 when every elaboration passes.
"""
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.abspath(os.path.join(HERE, '..', 'rtl'))
SLANG = os.environ.get('SLANG', r'C:/Tools/oss-cad-suite/bin/slang.exe')
MECH = [
    ('SM-01', 'RAM'), ('SM-02', 'WDT'), ('SM-03', 'REG'), ('SM-04', 'LOCK'), ('SM-05', 'CLK'), ('SM-06', 'CNT'), ('SM-07', 'FSM'),
    ('SM-08', 'E2E'), ('SM-12', 'TXC'), ('SM-13', 'TRG'), ('SM-14', 'DMA'), ('SM-15', 'DUP'), ('SM-16', 'SAN'), ('INJ', 'INJ'),
]


def env():
    e = dict(os.environ)
    e['PATH'] = os.pathsep.join([r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib', e.get('PATH', '')])
    return e


def names(node, acc):
    if isinstance(node, dict):
        n = node.get('name')
        k = node.get('kind')
        if n and k in ('Instance', 'GenerateBlock', 'Variable', 'Net', 'InstanceBody'):
            acc.add((k, n))
        for v in node.values():
            names(v, acc)
    elif isinstance(node, list):
        for v in node:
            names(v, acc)


def elaborate(params):
    out = os.path.join(tempfile.gettempdir(), 'saf_param_ast.json')
    cmd = [SLANG, '-f', 'filelist.f', '--top', 'm_canfd_top', '--ast-json', out]
    for p in params:
        cmd += ['-G', p]
    r = subprocess.run(cmd, cwd=RTL, env=env(), capture_output=True, text=True)
    ok = r.returncode == 0 and 'Build succeeded: 0 errors, 0 warnings' in (r.stdout + r.stderr)
    acc = set()
    if ok:
        with open(out, encoding='utf-8') as f:
            names(json.load(f), acc)
    return ok, acc


def main():
    out_path = None
    if '--out' in sys.argv:
        out_path = sys.argv[sys.argv.index('--out') + 1]
    ok0, base = elaborate([])
    lines = ['| Mechanism | Parameter | Elaboration | Hardware that exists only when the parameter is 1 (named instances, generate blocks, variables) |',
             '|---|---|---|---|']
    status = 0 if ok0 else 1
    for sm, k in MECH:
        p = 'PARA_CANFD_SAF_%s_EN' % k
        ok, acc = elaborate(['%s=1' % p])
        if not ok:
            status = 1
        new = sorted(n for kind, n in (acc - base) if kind in ('Instance', 'GenerateBlock'))
        newv = sorted(n for kind, n in (acc - base) if kind == 'Variable')
        txt = ', '.join('`%s`' % n for n in new[:8]) + (' ... (%d in all)' % len(new) if len(new) > 8 else '')
        if not new:
            txt = 'no named instance or block; %d new variables' % len(newv) if newv else 'no named hardware (event or enable gating only)'
        lines.append('| %s | `%s` | %s | %s |' % (sm, p, 'pass' if ok else 'FAIL', txt))
    text = '\n'.join(lines) + '\n'
    print('default build: %s' % ('pass' if ok0 else 'FAIL'))
    print(text)
    if out_path:
        with open(out_path, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)
    return status


if __name__ == '__main__':
    sys.exit(main())

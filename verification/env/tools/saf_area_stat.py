#!/usr/bin/env python3
"""Area estimate of the safety mechanisms: generic synthesis (Yosys with the slang front end) of m_canfd_top for the default build and
for each configuration given on the command line, and the difference in flip-flops and cells.

Usage: python saf_area_stat.py [--out REPORT.md] NAME=PARAM[,PARAM...] ...
   e.g. python saf_area_stat.py --out ../lint/saf_area_stat.md e2e=PARA_CANFD_SAF_E2E_EN=1 dcls=PARA_CANFD_SAF_DUP_EN=1
The numbers are generic gates after `synth -flatten` (no library, no timing); they show the order of magnitude and the difference, not the
area of an implementation. Run it from any folder; needs the OSS CAD Suite (yosys with the slang plugin).
"""
import os
import re
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.abspath(os.path.join(HERE, '..', 'rtl'))
YOSYS = os.environ.get('YOSYS', r'C:/Tools/oss-cad-suite/bin/yosys.exe')
CELLS = ' '.join(sorted(os.path.join(os.path.abspath(os.path.join(HERE, '..', '..', '000_Common', 'rtl_cells')), f) for f in os.listdir(os.path.join(HERE, '..', '..', '000_Common', 'rtl_cells')) if f.endswith('.sv')))


def env():
    e = dict(os.environ)
    e['PATH'] = os.pathsep.join([r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib', e.get('PATH', '')])
    return e


def synth(params):
    g = ' '.join('-G %s' % p for p in params)
    script = ('read_slang -D VLSIT_SYNTHESIS %s -f filelist.f --top m_canfd_top %s; hierarchy -top m_canfd_top; synth -top m_canfd_top -flatten; stat' % (CELLS, g))
    r = subprocess.run([YOSYS, '-m', 'slang', '-q', '-p', script, '-p', 'tee -o %s stat' % os.path.join(tempfile.gettempdir(), 'saf_stat.txt')],
                       cwd=RTL, env=env(), capture_output=True, text=True)
    out = r.stdout + r.stderr
    if r.returncode != 0:
        return None, out[-600:]
    out = open(os.path.join(tempfile.gettempdir(), 'saf_stat.txt'), encoding='utf-8').read()
    cells = re.search(r'^\s*(\d+)\s+cells', out, re.M)
    total = int(cells.group(1)) if cells else None
    ff = sum(int(m.group(1)) for m in re.finditer(r'^\s*(\d+)\s+\$_(?:S?DFF|DFFE|SDFFE|DFFSR|ALDFF|ADFF|ADFFE|DLATCH)\w*_', out, re.M))
    return (total, ff), out


def main():
    out_path = None
    args = sys.argv[1:]
    if '--out' in args:
        i = args.index('--out')
        out_path = args[i + 1]
        del args[i:i + 2]
    base, log = synth([])
    if base is None:
        print('default build failed:', log)
        return 1
    lines = ['| Build | Parameters | Cells | Flip-flops | Cells vs default | Flip-flops vs default |', '|---|---|---|---|---|---|',
             '| default | none | %d | %d | | |' % base]
    for a in args:
        name, plist = a.split('=', 1)
        params = plist.split(',')
        res, log = synth(params)
        if res is None:
            lines.append('| %s | %s | FAILED | | | |' % (name, plist))
            continue
        lines.append('| %s | %s | %d | %d | %+d | %+d |' % (name, ' '.join(params), res[0], res[1], res[0] - base[0], res[1] - base[1]))
    text = '\n'.join(lines) + '\n'
    print(text)
    if out_path:
        open(out_path, 'w', encoding='utf-8', newline='\n').write(text)
    return 0


if __name__ == '__main__':
    sys.exit(main())

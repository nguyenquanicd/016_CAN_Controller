"""Verilator -Wall lint of m_canfd_top for every configuration of lint/lint_20261205/configs.txt,
in the simulation branch and in the synthesis branch (VLSIT_SYNTHESIS, with the VLSIT_CELL models).
Usage: python lint/run_lint_matrix.py OUTDIR [--waiver lint/vlsit_canfd_waiver.vlt]
Writes OUTDIR/{sim,syn}_<config>.txt and OUTDIR/summary.txt; exit 1 if any error or any warning left."""
import collections, os, re, subprocess, sys
IP = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RTL = os.path.join(IP, 'rtl')
CELLS = os.path.normpath(os.path.join(IP, '..', '000_Common', 'rtl_cells'))
VERILATOR = 'C:/Tools/oss-cad-suite/bin/verilator_bin.exe'
out = os.path.abspath(sys.argv[1]); os.makedirs(out, exist_ok=True)
waiver = []
if '--waiver' in sys.argv:
    waiver = [os.path.abspath(sys.argv[sys.argv.index('--waiver') + 1])]
cfgs = []
for l in open(os.path.join(IP, 'lint', 'lint_20261205', 'configs.txt')):
    p = l.split()
    if p:
        cfgs.append((p[0], p[1:]))
cells = [os.path.join(CELLS, f) for f in sorted(os.listdir(CELLS)) if f.endswith('.sv')]
env = dict(os.environ); env['PATH'] = 'C:/Tools/oss-cad-suite/bin;C:/Tools/oss-cad-suite/lib;' + env.get('PATH', '')
pat = re.compile(r'^%(Warning|Error)-?([A-Z0-9_]*)')
rows, bad = [], 0
for br in ('sim', 'syn'):
    for name, g in cfgs:
        cmd = [VERILATOR, '--lint-only', '-Wall', '-Wno-fatal', '--top-module', 'm_canfd_top'] + waiver
        if br == 'syn':
            cmd += ['+define+VLSIT_SYNTHESIS'] + cells
        cmd += ['-f', 'filelist.f'] + g
        r = subprocess.run(cmd, cwd=RTL, env=env, capture_output=True, text=True)
        txt = r.stdout + r.stderr
        open(os.path.join(out, '%s_%s.txt' % (br, name)), 'w').write(txt)
        c = collections.Counter((m.group(1)[0] + ':' + (m.group(2) or 'ERR')) for m in map(pat.match, txt.splitlines()) if m)
        bad += sum(c.values())
        rows.append('%s %-15s exit=%d %s' % (br, name, r.returncode, ' '.join('%s=%d' % kv for kv in sorted(c.items())) or 'clean'))
open(os.path.join(out, 'summary.txt'), 'w').write('\n'.join(rows) + '\n')
print('\n'.join(rows))
sys.exit(1 if bad else 0)

#!/usr/bin/env python3
"""Hierarchical generic synthesis (Yosys + slang, no flatten) of m_canfd_top for one configuration of synth_cfg.py:
per-module statistics as JSON (stat -json), longest combinational path per module (ltp -noff) and of the flattened top.
Usage: python syn_hier.py NAME   -> NAME_hier.json, NAME_ltp.txt, NAME_ltp_flat.txt, NAME_hier.log"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib.util
spec = importlib.util.spec_from_file_location('sc', os.path.join(HERE, 'synth_cfg.py'))
src = open(os.path.join(HERE, 'synth_cfg.py')).read().replace('\nmain()\n', '\n')
ns = {'__file__': os.path.join(HERE, 'synth_cfg.py')}
exec(compile(src, 'synth_cfg.py', 'exec'), ns)
name = sys.argv[1]
g = ' '.join('-G PARA_CANFD_%s=%d' % kv for kv in ns['CFGS'][name].items())
cells = ' '.join(os.path.join(ns['CDIR'], f).replace(chr(92), '/') for f in sorted(os.listdir(ns['CDIR'])) if f.endswith('.sv'))
o = lambda s: os.path.join(HERE, name + s).replace(chr(92), '/')
script = ('read_slang -D VLSIT_SYNTHESIS %s -f filelist.f --top m_canfd_top --keep-hierarchy %s; hierarchy -top m_canfd_top; synth -top m_canfd_top; '
          'tee -q -o %s stat -json; tee -q -o %s ltp -noff; flatten; opt_clean; tee -q -o %s ltp -noff'
          % (cells, g, o('_hier.json'), o('_ltp.txt'), o('_ltp_flat.txt')))
e = dict(os.environ); e['PATH'] = os.pathsep.join([r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib', e.get('PATH', '')])
t0 = time.time()
r = subprocess.run([ns['YOSYS'], '-m', 'slang', '-q', '-p', script], cwd=ns['RTL'], env=e, capture_output=True, text=True)
open(o('_hier.log'), 'w').write('params: %s\nexit %d, %.0f s\n%s%s' % (g or 'defaults', r.returncode, time.time() - t0, r.stdout[-3000:], r.stderr[-3000:]))
print(name, 'exit', r.returncode, '%.0f s' % (time.time() - t0))

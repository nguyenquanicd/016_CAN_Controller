#!/usr/bin/env python3
"""Generic synthesis of one module of the IP as its own top (module parameter defaults), flattened, with the longest
combinational path (ltp -noff). Only the length and the named nodes of the path are kept.
Usage: python syn_mod.py MODULE [MODULE ...]  -> mod_<MODULE>.txt"""
import os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.normpath(os.path.join(HERE, '..', '..'))
RTL = os.path.join(IP, 'rtl'); CDIR = os.path.normpath(os.path.join(IP, '..', '000_Common', 'rtl_cells'))
YOSYS = r'C:/Tools/oss-cad-suite/bin/yosys.exe'
cells = ' '.join(os.path.join(CDIR, f).replace(chr(92), '/') for f in sorted(os.listdir(CDIR)) if f.endswith('.sv'))
e = dict(os.environ); e['PATH'] = os.pathsep.join([r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib', e.get('PATH', '')])
for mod in sys.argv[1:]:
    tmp = os.path.join(HERE, 'tmp_%s' % mod).replace(chr(92), '/')
    script = ('read_slang -D VLSIT_SYNTHESIS %s -f filelist.f --top %s; hierarchy -top %s; synth -top %s -flatten; '
              'tee -q -o %s.stat stat; tee -q -o %s.ltp ltp -noff' % (cells, mod, mod, mod, tmp, tmp))
    t0 = time.time()
    r = subprocess.run([YOSYS, '-m', 'slang', '-q', '-p', script], cwd=RTL, env=e, capture_output=True, text=True, timeout=1500)
    out = ['module %s exit %d %.0f s' % (mod, r.returncode, time.time() - t0)]
    if r.returncode == 0:
        st = open(tmp + '.stat').read()
        c = re.search(r'^\s*(\d+)\s+cells', st, re.M); ff = sum(int(m.group(1)) for m in re.finditer(r'^\s*(\d+)\s+\$_\w*DFF\w*\s*$', st, re.M))
        out.append('cells %s ff %d' % (c.group(1) if c else '?', ff))
        with open(tmp + '.ltp') as f:
            for line in f:
                if 'Longest' in line or re.match(r'\s+(\d+|ff): ' + chr(92) * 2, line):
                    out.append(line.rstrip()[:200])
        os.remove(tmp + '.ltp'); os.remove(tmp + '.stat')
    else:
        out.append((r.stdout + r.stderr)[-800:])
    open(os.path.join(HERE, 'mod_%s.txt' % mod), 'w').write('\n'.join(out) + '\n')
    print(out[0], out[1] if len(out) > 1 else '')

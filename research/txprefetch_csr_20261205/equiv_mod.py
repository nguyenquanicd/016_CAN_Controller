"""Formal equivalence (Yosys + slang) of one module before and after the DEC-180 removal of PARA_CANFD_TX_PREFETCH.
Usage: python equiv_mod.py MODULE [-G PARA=VAL ...]; gold = orig/MODULE.sv, gate = ../../rtl/MODULE.sv.
The rest of the design comes from rtl/filelist.f; flops are matched by name (equiv_make)."""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.normpath(os.path.join(HERE, '..', '..', 'rtl'))
CELLS = os.path.normpath(os.path.join(RTL, '..', '..', '000_Common', 'rtl_cells'))
YOSYS = 'C:/Tools/oss-cad-suite/bin/yosys.exe'


def flist(mod, gold):
    lines = open(os.path.join(RTL, 'filelist.f')).read().splitlines()
    out = []
    for l in lines:
        t = l.split('#')[0].strip()
        if not t:
            continue
        if t.endswith(mod + '.sv') and gold:
            t = os.path.join(HERE, 'orig', mod + '.sv')
        elif not t.startswith('+'):
            t = os.path.join(RTL, t)
        out.append(t.replace(chr(92), '/'))
    p = os.path.join(HERE, 'fl_%s_%s.f' % (mod, 'gold' if gold else 'gate'))
    open(p, 'w').write('\n'.join(out) + '\n')
    return p.replace(chr(92), '/')


def main():
    mod = sys.argv[1]
    g = ' '.join(sys.argv[2:])
    cells = ' '.join(os.path.join(CELLS, f).replace(chr(92), '/') for f in sorted(os.listdir(CELLS)) if f.endswith('.sv'))
    s = ''
    for name, gold in (('gold', True), ('gate', False)):
        s += ('read_slang -D VLSIT_SYNTHESIS %s -f %s --top %s %s; hierarchy -top %s; proc; memory -nomap; '
              'memory_map; opt_clean; flatten; rename %s %s; design -stash %s; ' % (cells, flist(mod, gold), mod, g, mod, mod, name, name))
    s += ('design -copy-from gold -as gold gold; design -copy-from gate -as gate gate; equiv_make gold gate equiv; '
          'hierarchy -top equiv; async2sync; equiv_simple -undef; equiv_induct -undef; equiv_status -assert')
    log = os.path.join(HERE, 'equiv_%s.log' % mod)
    t0 = time.time()
    r = subprocess.run([YOSYS, '-m', 'slang', '-q', '-l', log, '-p', s], cwd=RTL, capture_output=True, text=True, timeout=1800)
    with open(log, 'a') as f:
        f.write('\nparams: %s\nexit %d, %d s\n%s%s' % (g or 'defaults', r.returncode, time.time() - t0, r.stdout[-3000:], r.stderr[-3000:]))
    print(mod, 'exit', r.returncode, '%d s' % (time.time() - t0))
    sys.exit(r.returncode)


main()

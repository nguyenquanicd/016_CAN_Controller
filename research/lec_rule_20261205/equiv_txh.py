"""Formal equivalence of m_canfd_txh before and after the R-102 change (DEC-178), Yosys + slang.
Usage: python equiv_txh.py NAME   (configurations in CFGS); writes equiv_NAME.log next to this file.
Gold = rtl_orig/m_canfd_txh.sv, gate = ../../rtl/m_canfd_txh.sv. The flops keep their names, so
equiv_make pairs them by name; equiv_simple proves the combinational cones, equiv_induct the rest.
"""
import os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.normpath(os.path.join(HERE, '..', '..'))
YOSYS = 'C:/Tools/oss-cad-suite/bin/yosys.exe'
CFGS = {
    # TXBUF_MAX 32 (default) and 24 exceed the 30-minute limit (default timed out in equiv_simple, 2026-12-05);
    # the other options are therefore checked with 4 buffers (designer's agreement 2026-12-05).
    'txbuf4': {'TXBUF_MAX': 4},
    'txbuf1': {'TXBUF_MAX': 1},
    'pipe1': {'TXBUF_MAX': 4, 'TXH_PIPE_STAGES': 1},
    'pipe2': {'TXBUF_MAX': 4, 'TXH_PIPE_STAGES': 2},
    'txc': {'TXBUF_MAX': 4, 'SAF_TXC_BUILD': 1},
    'pipe2_txc': {'TXBUF_MAX': 4, 'TXH_PIPE_STAGES': 2, 'SAF_TXC_BUILD': 1},
    'notrtx_noevt': {'TXBUF_MAX': 4, 'TRTX_EN': 0, 'TXEVT_EN': 0, 'TX_PREFETCH': 0},
}
SKIP = ('default', 'txbuf24', 'txbuf24_pipe2_txc')


def read(path, name, g):
    p = path.replace(chr(92), '/')
    return ('read_slang -D VLSIT_SYNTHESIS %s --top m_canfd_txh %s; hierarchy -top m_canfd_txh; '
            'proc; memory -nomap; memory_map; opt_clean; flatten; rename m_canfd_txh %s; design -stash %s; '
            % (p, g, name, name))


def main():
    name = sys.argv[1]
    if name in SKIP:
        print(name, 'skipped (exceeds 30 min)'); sys.exit(0)
    g = ' '.join('-G PARA_CANFD_%s=%d' % kv for kv in CFGS[name].items())
    gold = os.path.join(HERE, 'rtl_orig', 'm_canfd_txh.sv')
    gate = os.environ.get('EQUIV_GATE') or os.path.join(IP, 'rtl', 'm_canfd_txh.sv')  # EQUIV_GATE: sanity mutant
    script = (read(gold, 'gold', g) + read(gate, 'gate', g) +
              'design -copy-from gold -as gold gold; design -copy-from gate -as gate gate; '
              'equiv_make gold gate equiv; hierarchy -top equiv; async2sync; '
              'equiv_simple -undef; equiv_induct -undef; equiv_status -assert')
    log = os.path.join(HERE, 'equiv_%s%s.log' % (name, '_mutant' if os.environ.get('EQUIV_GATE') else ''))
    t0 = time.time()
    r = subprocess.run([YOSYS, '-m', 'slang', '-q', '-l', log, '-p', script], cwd=HERE,
                       capture_output=True, text=True, timeout=1800)
    with open(log, 'a') as f:
        f.write('\nparams: %s\nexit %d, %d s\n' % (g or 'defaults', r.returncode, time.time() - t0))
        f.write(r.stdout[-4000:] + r.stderr[-4000:])
    print(name, 'exit', r.returncode, '%d s' % (time.time() - t0))
    sys.exit(r.returncode)


if __name__ == '__main__':
    main()

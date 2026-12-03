#!/usr/bin/env python3
"""Coverage of the whole CAN FD controller (m_canfd_top and all children) with the large random system test.

Builds tb_sys_rand_big once with Verilator line and toggle coverage, runs the same executable for several seeds in
parallel, merges the coverage files and prints line (statement and branch) and toggle coverage per design file.
Usage: python run_sys_coverage.py [--seeds N] [--iter N] [--extra tb_sys_x ...]
  --extra : more retained system testcases built with coverage and merged (for example the directed error and
            power tests that reach what the random scenarios do not); build defines follow the name after commas,
            for example tb_sys_tt,TT_EN_N=1
  --seeds 0 skips the random test (only the --extra tests are merged)
Each build is deleted after its run (cov.dat, logs and receipts are kept); a test is stopped after 30 minutes.
Output: verification/sim/syscov_<stamp>/ (merged.dat, annotate_line/, annotate_toggle/, uncovered_*.txt, seed logs).
"""
import argparse
import datetime
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_regression as rr  # noqa: E402

VCOV = os.environ.get('VERILATOR_COVERAGE', r'C:/Tools/oss-cad-suite/bin/verilator_coverage_bin.exe')
SIM = os.path.join(rr.IP, 'verification', 'sim')


def newest(prefix):
    dirs = [d for d in os.listdir(SIM) if d.startswith(prefix + '_20')]
    dirs.sort(key=lambda d: os.path.getmtime(os.path.join(SIM, d)))
    return os.path.join(SIM, dirs[-1]) if dirs else None


KEEP = {'receipt.json', 'run.log', 'command.json', 'input_hashes.json', 'tool_versions.json', 'build.log', 'cov.dat'}


def clean(d):
    """Delete the Verilator build of run directory d (about 400 MB); keep the logs, receipts, cov.dat and waveforms."""
    if not d or not os.path.isdir(d):
        return
    for f in os.listdir(d):
        p = os.path.join(d, f)
        if os.path.isfile(p) and f not in KEEP and os.path.splitext(f)[1].lower() not in ('.vcd', '.fst', '.log'):
            try:
                os.remove(p)
            except OSError:
                pass


def build_run(top, args, defines=()):
    env = rr.env()
    env['VLSIT_COV'] = '1'
    env['VLSIT_RUN_ARGS'] = args
    env.setdefault('VLSIT_SIM_TIMEOUT_S', '1800')   # 30 minutes per test
    r = subprocess.run([sys.executable, os.path.join(rr.IP, 'verification', 'env', 'run_system.py'), top] +
                       ['+define+' + d for d in defines],
                       env=env, capture_output=True, text=True)
    print(top, [l for l in r.stdout.splitlines() if 'RESULT' in l][-1:], flush=True)
    return newest(top)


def report(outdir, dats):
    merged = os.path.join(outdir, 'merged.dat')
    subprocess.run([VCOV, '--write', merged] + dats, capture_output=True, text=True, env=rr.env())
    rows = []
    for kind in ('line', 'toggle'):
        ann = os.path.join(outdir, 'annotate_' + kind)
        subprocess.run([VCOV, '--annotate', ann, '--annotate-all', '--annotate-min', '1', '--filter-type', kind, merged],
                       capture_output=True, text=True, env=rr.env(), cwd=rr.RTL)
        if not os.path.isdir(ann):
            continue
        for f in sorted(os.listdir(ann)):
            if not f.startswith(('m_canfd_', 'm_vlsit_csr')):
                continue
            pts = cov = 0
            miss = []
            for i, line in enumerate(open(os.path.join(ann, f), encoding='utf-8', errors='replace'), 1):
                m = re.match(r'^([% ])(\d{6}) ', line)
                if m:
                    pts += 1
                    if m.group(1) == ' ':
                        cov += 1
                    else:
                        miss.append(i)
            rows.append((f, kind, pts, cov, miss))
            open(os.path.join(outdir, 'uncovered_%s_%s.txt' % (f, kind)), 'w').write(chr(10).join(map(str, miss)))
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--seeds', type=int, default=8)
    ap.add_argument('--iter', type=int, default=120)
    ap.add_argument('--extra', nargs='*', default=[])
    a = ap.parse_args()
    outdir = os.path.join(SIM, 'syscov_' + datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%SZ'))
    os.makedirs(outdir)
    dats = []
    if a.seeds == 0:
        first = None
    else:
        first = build_run('tb_sys_rand_big', '+SEED=1 +ITER=%d' % a.iter)
    procs = []
    if first:
        dats.append(os.path.join(first, 'cov.dat'))
        exe = os.path.join(first, 'Vtb_sys_rand_big.exe')
    elif a.seeds:
        print('no run directory for tb_sys_rand_big')
        return 1
    for s in range(2, a.seeds + 1):
        dat = os.path.join(outdir, 'cov_seed%d.dat' % s)
        log = open(os.path.join(outdir, 'seed%d.log' % s), 'w')
        p = subprocess.Popen([exe, '+SEED=%d' % s, '+ITER=%d' % a.iter, '+verilator+coverage+file+' + dat], cwd=first,
                             env=rr.env(), stdout=log, stderr=subprocess.STDOUT)
        procs.append((s, p, dat, log))
    for s, p, dat, log in procs:
        p.wait()
        log.close()
        txt = open(os.path.join(outdir, 'seed%d.log' % s), errors='replace').read()
        verdict = [l for l in txt.splitlines() if 'TB PASS' in l or 'TB FAIL' in l][-1:]
        print('seed', s, verdict, flush=True)
        if os.path.isfile(dat):
            dats.append(dat)
    clean(first)
    # directed tests: several builds at once (VLSIT_COV_JOBS, default 3); each build needs about 1 GB of memory
    import concurrent.futures as cf
    def one(t):
        top, *defs = t.split(',')
        d = build_run(top, '', defs)
        clean(d)
        return d
    with cf.ThreadPoolExecutor(int(os.environ.get('VLSIT_COV_JOBS', '3'))) as pool:
        for d in pool.map(one, a.extra):
            if d and os.path.isfile(os.path.join(d, 'cov.dat')):
                dats.append(os.path.join(d, 'cov.dat'))
    tot = {'line': [0, 0], 'toggle': [0, 0]}
    for f, kind, pts, cov, miss in report(outdir, dats):
        print('%-26s %-7s points %6d covered %6d  %.1f %%' % (f, kind, pts, cov, 100.0 * cov / pts if pts else 0.0))
        tot[kind][0] += pts
        tot[kind][1] += cov
    for k, (p, c) in tot.items():
        print('TOTAL %-7s points %6d covered %6d  %.1f %%' % (k, p, c, 100.0 * c / p if p else 0.0))
    print('output', outdir)
    return 0


if __name__ == '__main__':
    sys.exit(main())

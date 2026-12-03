#!/usr/bin/env python3
"""Line and branch coverage of the BSP block (m_canfd_bsp with its stuffing and CRC leaves).

Builds every BSP unit testbench with Verilator --coverage-line --coverage-toggle, runs it with its own seed
arguments, merges the coverage files and reports the coverage of each design file. Usage:
    python run_bsp_coverage.py [test ...]        (no name = all BSP tests)
Output folder: verification/sim/cov_bsp_<stamp>/ (kept; nothing is deleted).
"""
import datetime
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_regression as rr  # noqa: E402

VCOV = os.environ.get('VERILATOR_COVERAGE', r'C:/Tools/oss-cad-suite/bin/verilator_coverage_bin.exe')
SRC = ['m_canfd_bsp.sv', 'm_canfd_stuf.sv', 'm_canfd_crc.sv']
T = rr.TB
RAND = os.path.join(rr.IP, 'verification', 'sim', 'rand_vectors.txt')
# name, top, testbench, gparams, plusargs
TESTS = [
    ('bsp_ack_tolerance', 'tb_bsp_ack_tolerance', 'tb_bsp_ack_tolerance.sv', [], []),
    ('bsp_events_arb', 'tb_bsp_events_act', 'tb_bsp_events_act.sv', ['DATA_PH=0'], []),
    ('bsp_events_dat', 'tb_bsp_events_act', 'tb_bsp_events_act.sv', ['DATA_PH=1'], []),
    ('bsp_frame_tx', 'tb_bsp_frame_cosim', 'tb_bsp_frame_cosim.sv', ['MODE=0'], ['+VECTORS=' + rr.VEC]),
    ('bsp_frame_rx', 'tb_bsp_frame_cosim', 'tb_bsp_frame_cosim.sv', ['MODE=1'], ['+VECTORS=' + rr.VEC]),
    ('bsp_iso_rx', 'tb_bsp_iso_rx', 'tb_bsp_iso_rx.sv', [], ['+VECTORS=' + rr.ISOVEC]),
    ('bsp_rand', 'tb_bsp_rand', 'tb_bsp_rand.sv', [], ['+VECTORS=' + RAND]),
    # DATA_MAX 16: the Tx DLC clamp of f_max_dlc is reachable only in a build with a smaller payload; coverage-only run
]
# each DATA_MAX value reaches one arm of f_max_dlc (the clamp of a Tx DLC above the payload capacity); coverage-only runs
for _dm in (8, 12, 16, 20, 24, 32, 48):
    TESTS.append(('bsp_rand_dm%d' % _dm, 'tb_bsp_rand', 'tb_bsp_rand.sv', ['DATA_MAX=%d' % _dm], ['+VECTORS=' + RAND, '+COVONLY']))



def build_run(outdir, name, top, tb, gp, pa):
    mdir = os.path.join(outdir, name)
    os.makedirs(mdir)
    cmd = [rr.VERILATOR, '--binary', '--timing', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--coverage-line',
           '--coverage-toggle', '--top-module', top, '--Mdir', mdir, '-MAKEFLAGS', 'PYTHON3=' + rr.PYTHON3,
           '-CFLAGS', '-D_GLIBCXX_USE_CXX11_ABI=0'] + ['-G%s' % g for g in gp] + SRC + [os.path.join(T, tb)]
    b = subprocess.run(cmd, cwd=rr.RTL, env=rr.env(), capture_output=True, text=True)
    open(os.path.join(mdir, 'build.log'), 'w', encoding='utf-8').write(b.stdout + b.stderr)
    if b.returncode:
        return None, 'build failed: ' + (b.stdout + b.stderr)[-300:]
    dat = os.path.join(mdir, 'cov.dat')
    r = subprocess.run([os.path.join(mdir, 'V' + top + '.exe'), '+verilator+coverage+file+' + dat] + pa,
                       cwd=rr.RTL, env=rr.env(), capture_output=True, text=True)
    open(os.path.join(mdir, 'run.log'), 'w', encoding='utf-8').write(r.stdout + r.stderr)
    tail = [l for l in (r.stdout + r.stderr).splitlines() if re.search(r'TB (PASS|FAIL)|FAIL|PASS MODE', l)][-1:]
    return dat, (tail[0] if tail else 'no verdict line')


def report(outdir, dats):
    """Per design file: line/branch points and toggle points, merged over every test (annotated with the source)."""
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
            if not f.startswith('m_canfd_'):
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
    return rows


def main():
    subprocess.run([sys.executable, os.path.join(rr.IP, 'verification', 'models', 'can_frame_model.py'), 'randvectors', RAND, os.environ.get('RAND_RX', '600'), os.environ.get('RAND_TX', '250'), os.environ.get('RAND_S', '12'), os.environ.get('RAND_SEED', '1')], check=True)
    wanted = set(sys.argv[1:])
    outdir = os.path.join(rr.IP, 'verification', 'sim', 'cov_bsp_' + datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%SZ'))
    os.makedirs(outdir)
    dats = []
    for name, top, tb, gp, pa in TESTS:
        if wanted and name not in wanted:
            continue
        if not os.path.isfile(os.path.join(T, tb)):
            print('SKIP %s (no testbench yet)' % name)
            continue
        dat, msg = build_run(outdir, name, top, tb, gp, pa)
        print('%-20s %s' % (name, msg), flush=True)
        if dat and os.path.isfile(dat):
            dats.append(dat)
    for f, kind, pts, cov, miss in report(outdir, dats):
        print('%-22s %-7s points %5d covered %5d  %.1f %%' % (f, kind, pts, cov, 100.0 * cov / pts if pts else 0.0))
        open(os.path.join(outdir, 'uncovered_%s_%s.txt' % (f, kind)), 'w').write(chr(10).join(map(str, miss)))
    print('output', outdir)


if __name__ == '__main__':
    main()

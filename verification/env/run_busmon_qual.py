"""Qualification of the bus monitor environment (not of the RTL): builds the qualification testbenches of
verification/tests/env_qual with Verilator and runs them against vectors of the independent Python frame model.
Usage: python verification/env/run_busmon_qual.py [iso_pkg] ...   Exit 0 when every selected step passes.
Evidence: verification/sim/busmon_qual_<step>_<UTC stamp>/ (command.json, vectors, build.log, run.log).
"""
import datetime, json, os, re, subprocess, sys
from run_regression import env, VERILATOR, IP

QUAL = os.path.join(IP, 'verification', 'tests', 'env_qual')
SYS = os.path.join(IP, 'verification', 'env', 'system')
MODEL = os.path.join(IP, 'verification', 'models', 'can_frame_model.py')


def run_step(name, top, sources, plusargs, pattern, prep=None):
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
    out = os.path.join(IP, 'verification', 'sim', 'busmon_qual_%s_%s' % (name, stamp))
    os.makedirs(out)
    extra = prep(out) if prep else []
    cmd = [VERILATOR, '--binary', '--timing', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--top-module', top,
           '--Mdir', out, '-MAKEFLAGS', 'PYTHON3=' + sys.executable.replace(chr(92), '/'),
           '-CFLAGS', '-D_GLIBCXX_USE_CXX11_ABI=0', '-I' + SYS] + sources
    json.dump({'build': cmd, 'run_plusargs': plusargs + extra}, open(os.path.join(out, 'command.json'), 'w'), indent=2)
    b = subprocess.run(cmd, cwd=out, env=env(), capture_output=True, text=True, timeout=1200)
    open(os.path.join(out, 'build.log'), 'w').write(b.stdout + b.stderr)
    if b.returncode:
        print('BUILD FAIL', name, out); print((b.stdout + b.stderr)[-1500:]); return False
    exe = os.path.join(out, 'V' + top + ('.exe' if os.name == 'nt' else ''))
    r = subprocess.run([exe] + plusargs + extra, cwd=out, env=env(), capture_output=True, text=True, timeout=1800)
    log = r.stdout + r.stderr
    open(os.path.join(out, 'run.log'), 'w').write(log)
    ok = r.returncode == 0 and re.search(pattern, log) is not None and 'FAIL' not in log
    print('%s %s %s' % (name, 'PASS' if ok else 'FAIL', out))
    print('\n'.join(l for l in log.splitlines() if re.search(r'SUMMARY|PASS|FAIL', l))[-3000:])
    return ok


def prep_iso(out):
    rows = []
    for seed in (1, 2, 3, 4):
        f = os.path.join(out, 'vectors_%d.txt' % seed)
        subprocess.run([sys.executable, MODEL, 'vectors', f, str(seed)], check=True, capture_output=True)
        rows += open(f).read().splitlines()
    allf = os.path.join(out, 'vectors_all.txt')
    open(allf, 'w').write('\n'.join(rows) + '\n')
    return ['+VECTORS=' + allf]


# Faults put into a scratch copy of can_iso_pkg.sv; each must make the qualification fail (it proves that the checks bite).
PKG_MUTANTS = [
    ('crc17_init0', "(n == 17) ? 21'h10000", "(n == 17) ? 21'h0"),
    ('crc21_poly', "21'h102899", "21'h102898"),
    ('sbc_parity', "5: return 4'b1111;", "5: return 4'b1110;"),
    ('fd_trailing_dyn', "(!fd || i != body.size() - 1)", "(1)"),
    ('fsb_polarity', "wire_q.push_back(~wire_q[wire_q.size() - 1]);", "wire_q.push_back(wire_q[wire_q.size() - 1]);"),
    ('dec_stuff_check', "if (b == last) begin ev |= violate(V_STUFF", "if (1'b0) begin ev |= violate(V_STUFF"),
    ('dec_fsb_check', "if (b == last) begin ev |= violate(V_FORM, \"fixed stuff", "if (1'b0) begin ev |= violate(V_FORM, \"fixed stuff"),
    ('dec_crc_excl_stuff', "            crc_bits_q.push_back(b);                                   // the FD CRC includes dynamic stuff bits", ""),
    ('dec_two_bit_ack', "if (!b) begin ev |= EV_ACKF; ack_bits = 2; ph = P_ACKDEL; end", "if (!b) ev |= violate(V_FORM, \"x\");"),
    ('dec_eof_len', "else if (eof_i == 7) begin", "else if (eof_i == 6) begin"),
]


def run_mutants():
    import shutil
    src = open(os.path.join(SYS, 'can_iso_pkg.sv')).read()
    killed = 0
    only = [x for x in os.environ.get('PKGMUT', '').split(',') if x]
    for name, old, new in PKG_MUTANTS:
        if only and name not in only:
            continue
        assert src.count(old) == 1, (name, src.count(old))
        stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
        d = os.path.join(IP, 'verification', 'sim', 'busmon_pkgsrc_%s_%s' % (name, stamp))
        os.makedirs(d)
        mp = os.path.join(d, 'can_iso_pkg.sv')
        open(mp, 'w').write(src.replace(old, new))
        ok = run_step('pkgmut_' + name, 'tb_iso_pkg_qual', [mp, os.path.join(QUAL, 'tb_iso_pkg_qual.sv')], [],
                      r'QUAL PASS: \d+ rows', prep_iso)
        print('MUTANT', name, 'SURVIVED' if ok else 'KILLED')
        killed += 0 if ok else 1
    print('PKG MUTANTS: %d killed of %d' % (killed, len(only) or len(PKG_MUTANTS)))
    return killed == (len(only) or len(PKG_MUTANTS))


SCENARIOS = ['clean', 'clean5', 'arb', 'noack', 'flip', 'clkdev', 'rate', 'dlate', 'dok']


def run_monitor():
    # one build, one run per scenario (each run log in its own folder beside the build)
    src = [os.path.join(SYS, f) for f in ('can_iso_pkg.sv', 'can_bus_monitor.sv', 'can_bus.sv', 'can_bfm.sv')]
    src.append(os.path.join(QUAL, 'tb_busmon_qual.sv'))
    only = [x for x in os.environ.get('SCEN', '').split(',') if x] or SCENARIOS
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
    out = os.path.join(IP, 'verification', 'sim', 'busmon_qual_monitor_' + stamp)
    os.makedirs(out)
    cmd = [VERILATOR, '--binary', '--timing', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--top-module', 'tb_busmon_qual',
           '--Mdir', out, '-MAKEFLAGS', 'PYTHON3=' + sys.executable.replace(chr(92), '/'),
           '-CFLAGS', '-D_GLIBCXX_USE_CXX11_ABI=0', '-I' + SYS] + src
    b = subprocess.run(cmd, cwd=out, env=env(), capture_output=True, text=True, timeout=1200)
    open(os.path.join(out, 'build.log'), 'w').write(b.stdout + b.stderr)
    if b.returncode:
        print('BUILD FAIL monitor', out); print((b.stdout + b.stderr)[-1500:]); return False
    exe = os.path.join(out, 'Vtb_busmon_qual' + ('.exe' if os.name == 'nt' else ''))
    res = []
    for sc in only:
        r = subprocess.run([exe, '+SCEN=' + sc], cwd=out, env=env(), capture_output=True, text=True, timeout=1800)
        log = r.stdout + r.stderr
        open(os.path.join(out, 'run_%s.log' % sc), 'w').write(log)
        ok = r.returncode == 0 and ('QUAL PASS ' + sc) in log and 'QUAL FAIL' not in log and 'TB FAIL' not in log
        res.append(ok)
        print('monitor_%s %s' % (sc, 'PASS' if ok else 'FAIL'))
        print(chr(10).join(l for l in log.splitlines() if re.search(r'QUAL (PASS|FAIL)|BUSMON SUMMARY|BFM SUMMARY', l)))
    json.dump({'build': cmd, 'scenarios': dict(zip(only, res))}, open(os.path.join(out, 'command.json'), 'w'), indent=2)
    print('evidence:', out)
    return all(res)


STEPS = {
    'monitor': run_monitor,
    'iso_pkg_mutants': run_mutants,
    'iso_pkg': lambda: run_step('iso_pkg', 'tb_iso_pkg_qual', [os.path.join(SYS, 'can_iso_pkg.sv'),
                                os.path.join(QUAL, 'tb_iso_pkg_qual.sv')], [], r'QUAL PASS: \d+ rows', prep_iso),
}

if __name__ == '__main__':
    sel = sys.argv[1:] or [k for k in STEPS if not k.endswith('_mutants')]
    res = [STEPS[s]() for s in sel]
    print('BUSMON QUAL:', 'PASS' if all(res) else 'FAIL', dict(zip(sel, res)))
    sys.exit(0 if all(res) else 1)

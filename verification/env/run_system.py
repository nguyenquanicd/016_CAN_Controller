"""Build and run one retained system testcase using the sole RTL filelist."""
from pathlib import Path
import json
import os
import re
import subprocess
import sys
import datetime
import hashlib
import shutil
import time
from run_regression import env, VERILATOR

IP = Path(__file__).resolve().parents[2]

def main():
    top = sys.argv[1] if len(sys.argv) > 1 else 'tb_sys_smoke'
    if not re.fullmatch(r'tb_sys_[A-Za-z0-9_]+', top):
        raise SystemExit('Expected a retained tb_sys_* module name')
    test = IP / 'verification/tests/system' / (top + '.sv')
    if not test.is_file():
        raise SystemExit('No retained testcase: ' + str(test))
    run_id = top + '_' + datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
    out = IP / 'verification/sim' / run_id
    out.mkdir(exist_ok=False)
    started = time.monotonic()
    free_before = shutil.disk_usage(IP).free
    if free_before < 2*1024**3:
        raise SystemExit('Less than 2 GiB disk headroom; retained runs will not be deleted')
    support = IP / 'verification/env/system'
    # VLSIT_COV=1: line, branch and toggle points; VLSIT_COV=line: without toggle points (much smaller build)
    cov_flags = {'1': ['--coverage-line', '--coverage-toggle'], 'line': ['--coverage-line']}.get(os.environ.get('VLSIT_COV', ''), [])
    cmd = [VERILATOR, '--binary', '--timing', '-Wno-fatal', '-Werror-USERERROR', '-Werror-USERFATAL', '-Wno-lint', '-Wno-style'] + cov_flags + [
           '--top-module', top, '--Mdir', str(out),
           # Compiler optimisation and make jobs only change build and run time, never the model or the checks.
           '-MAKEFLAGS', '-j%s OPT_FAST=%s OPT_GLOBAL=%s PYTHON3=' % (os.environ.get('VLSIT_MAKE_JOBS', '4'),
                                                              os.environ.get('VLSIT_OPT', '-O2'),
                                                              os.environ.get('VLSIT_OPT', '-O2')) + sys.executable.replace('\\', '/') + ' SHELL=' + env().get('SHELL','/bin/sh'),
           '-CFLAGS', '-D_GLIBCXX_USE_CXX11_ABI=0', '-f', 'filelist.f',
           '-I' + str(support), '-I' + str(test.parent),
           str(support / 'can_iso_pkg.sv'), str(support / 'can_bus_monitor.sv'), str(support / 'can_bfm.sv'),
           str(support / 'can_node.sv'), str(support / 'can_bus.sv'), str(test)] + sys.argv[2:]
    (out / 'command.json').write_text(json.dumps(cmd, indent=2), encoding='utf-8')
    environment = env()
    simulation_timeout = int(os.environ.get('VLSIT_SIM_TIMEOUT_S','1800'))
    if simulation_timeout <= 0:
        raise SystemExit('VLSIT_SIM_TIMEOUT_S must be positive')
    build_timeout = int(os.environ.get('VLSIT_BUILD_TIMEOUT_S','1200'))
    if build_timeout <= 0:
        raise SystemExit('VLSIT_BUILD_TIMEOUT_S must be positive')
    receipt_sources = [IP/'rtl'/line.strip() for line in (IP/'rtl/filelist.f').read_text().splitlines()
                       if line.strip() and not line.strip().startswith(('//', '#', '+', '-'))]
    receipt_sources += list((IP/'verification/env/system').glob('*.sv*'))
    receipt_sources += list(test.parent.glob('*.sv'))
    source_hashes = {os.path.relpath(p,IP).replace('\\','/'):hashlib.sha256(p.read_bytes()).hexdigest()
                     for p in receipt_sources}
    (out/'input_hashes.json').write_text(json.dumps(source_hashes,indent=2),encoding='utf-8')
    tool_versions = {'python':sys.version}
    for label, command in [('verilator',[VERILATOR,'--version']),('compiler',['g++','--version']),
                           ('make',['make','--version']),('shell',[environment.get('SHELL','/bin/sh'),'--version'])]:
        version = subprocess.run(command,env=environment,capture_output=True,text=True,timeout=120)
        tool_versions[label] = {'argv':command,'exit_code':version.returncode,'output':version.stdout+version.stderr}
    (out/'tool_versions.json').write_text(json.dumps(tool_versions,indent=2),encoding='utf-8')
    receipt = {'run_id':run_id,'top':top,'cwd':str(IP/'rtl'),'build_argv':cmd,
               'environment':{k:environment[k] for k in ('PATH','SHELL','MAKESHELL','VERILATOR_ROOT') if k in environment},
               'test_sha256':hashlib.sha256(test.read_bytes()).hexdigest(),
               'filelist_sha256':hashlib.sha256((IP/'rtl/filelist.f').read_bytes()).hexdigest(),
               'simulation_timeout_s':simulation_timeout,'build_timeout_s':build_timeout,'status':'building'}
    def save():
        receipt['elapsed_s'] = round(time.monotonic()-started,3)
        receipt['resource_usage'] = {'disk_free_before':free_before,'disk_free_after':shutil.disk_usage(IP).free,
            'run_bytes':sum(p.stat().st_size for p in out.rglob('*') if p.is_file()),'concurrent_jobs':1,
            'peak_ram':'not_measured','waveform':'not_captured: existing test has no dump instrumentation'}
        (out/'receipt.json').write_text(json.dumps(receipt,indent=2),encoding='utf-8')
    print('RUN:',out,flush=True)
    build_started = time.monotonic()
    try:
        with (out / 'build.log').open('w', encoding='utf-8') as log:
            build = subprocess.run(cmd, cwd=IP / 'rtl', env=environment, stdout=log, stderr=subprocess.STDOUT,timeout=build_timeout)
    except subprocess.TimeoutExpired:
        receipt['status']='build_timeout'
        save()
        print('BUILD TIMEOUT:',out,flush=True)
        return 1
    receipt['build_exit_code'] = build.returncode
    receipt['build_elapsed_s'] = round(time.monotonic()-build_started,3)
    if build.returncode:
        receipt['status']='build_failed'
        save()
        print('BUILD FAIL:', out / 'build.log')
        return build.returncode
    executable = out / ('V' + top + ('.exe' if os.name == 'nt' else ''))
    simulation_started = time.monotonic()
    # optional run-time plusargs (VLSIT_RUN_ARGS, space separated) and coverage data file (VLSIT_COV=1 or line)
    run_args = os.environ.get('VLSIT_RUN_ARGS', '').split()
    if os.environ.get('VLSIT_COV') in ('1', 'line'):
        run_args.append('+verilator+coverage+file+' + str(out / 'cov.dat'))
    receipt['run_argv']=[str(executable)] + run_args
    receipt['run_cwd']=str(out)
    try:
        with (out/'run.log').open('w',encoding='utf-8') as log:
            run = subprocess.run([str(executable)] + run_args, cwd=out, env=environment, stdout=log,
                                 stderr=subprocess.STDOUT, timeout=simulation_timeout)
    except subprocess.TimeoutExpired:
        receipt['status']='simulation_timeout'
        save()
        print('SIMULATION TIMEOUT:',out,flush=True)
        return 1
    output = (out/'run.log').read_text(encoding='utf-8')
    print(output[-2500:])
    print(chr(10).join(l for l in output.splitlines() if 'BUSMON' in l)[-3000:])
    receipt['run_exit_code']=run.returncode
    receipt['simulation_elapsed_s']=round(time.monotonic()-simulation_started,3)
    match = re.search(r'TB PASS:\s*(\d+) checks,\s*0 errors',output)
    # The passive bus monitor and its scoreboard must have reported, with no failure (can_bus_monitor.sv, sys_env.svh).
    busmon = re.search(r'BUSMON SUMMARY:.*fail=(\d+)', output)
    busmon_sb = re.search(r'BUSMON-SB SUMMARY:.*unmatched=(\d+)', output)
    receipt['busmon'] = busmon.group(0) if busmon else None
    receipt['busmon_sb'] = busmon_sb.group(0) if busmon_sb else None
    passed = (run.returncode == 0 and bool(match) and int(match.group(1))>0 and 'TB FAIL' not in output and
              bool(busmon) and busmon.group(1) == '0' and bool(busmon_sb) and busmon_sb.group(1) == '0')
    receipt['status']='pass' if passed else 'simulation_failed'
    receipt['checks']=int(match.group(1)) if match else None
    save()
    print('RESULT:',top,receipt['status'],'checks=',receipt['checks'],'run=',run_id,flush=True)
    return 0 if passed else 1

if __name__ == '__main__':
    sys.exit(main())

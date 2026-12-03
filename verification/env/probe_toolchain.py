"""AI-authored diagnostic: record native compiler and bundled-tool compatibility."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import sys
import shlex
import datetime
from run_regression import env

IP = Path(__file__).resolve().parents[2]
out = IP/'verification/sim'/('toolchain_probe_'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ'))
out.mkdir(exist_ok=True)
source = out/'probe.cpp'
source.write_text('#include <iostream>\nint main(){std::cout << "PROBE PASS\\n";}\n')
legacy = env()
ucrt = Path('C:/Users/PC/Tools/msys64/ucrt64/bin')
msys = ucrt.parents[1]/'usr/bin'
native = dict(legacy)
native['PATH'] = os.pathsep.join([str(ucrt), str(msys), os.path.join(os.environ['SystemRoot'],'System32'), os.environ['SystemRoot']])
bundled = dict(native)
bundled['PATH'] = 'C:/Tools/oss-cad-suite/lib' + os.pathsep + native['PATH']
records = []
for name, environment in [('configured',legacy),('native',native),('bundled',bundled)]:
    commands = [
        [str(ucrt/'g++.exe'), '--version'],
        [str(ucrt/'g++.exe'), '-v', str(source), '-o', str(out/(name+'.exe'))],
        ['C:/Tools/oss-cad-suite/bin/verilator_bin.exe', '--version'],
    ]
    for index, command in enumerate(commands):
        run = subprocess.run(command,env=environment,capture_output=True,text=True,timeout=60)
        (out/f'{name}_{index}.log').write_text(run.stdout+run.stderr,encoding='utf-8')
        records.append({'environment':name,'argv':command,'exit_code':run.returncode,
                        'PATH':environment['PATH'],'log':f'{name}_{index}.log'})
        print(name,index,run.returncode,flush=True)
    exe = out/(name+'.exe')
    if exe.exists():
        run = subprocess.run([str(exe)],env=environment,capture_output=True,text=True,timeout=10)
        records.append({'environment':name,'argv':[str(exe)],'exit_code':run.returncode,'output':run.stdout+run.stderr})
(out/'results.json').write_text(json.dumps(records,indent=2),encoding='utf-8')
build = IP/'verification/sim/tb_sys_smoke'
line = next(s for s in (build/'build.log').read_text(encoding='utf-8').splitlines() if s.startswith('g++ '))
command = shlex.split(line)
command[0] = str(ucrt/'g++.exe')
command.insert(1, '-v')
command[command.index('-o')+1] = str(out/'verilated_probe.o')
run = subprocess.run(command,cwd=build,env=legacy,capture_output=True,text=True,timeout=120)
(out/'runtime_compile.log').write_text(run.stdout+run.stderr,encoding='utf-8')
(out/'runtime_command.json').write_text(json.dumps(command,indent=2),encoding='utf-8')
print('Runtime compile exit:',run.returncode)
print('Disk free bytes:',shutil.disk_usage(IP).free)

"""AI-authored serial selector for retained system testbenches; no new stimuli."""
from pathlib import Path
import datetime
import json
import os
import re
import subprocess
import sys
import time

IP = Path(__file__).resolve().parents[2]
# Each argument is a test name, optionally followed by build defines: tb_sys_dcls,SAF_MASK_N=4096 (passed as +define+).
# A single argument @<file> reads the entries from a file (one per line, '#' starts a comment).
args = sys.argv[1:] or ['tb_sys_smoke','tb_sys_arb','tb_sys_fd','tb_sys_irq']
if len(args) == 1 and args[0].startswith('@'):
    args = [l.split('#')[0].strip() for l in Path(args[0][1:]).read_text(encoding='utf-8').splitlines()]
    args = [a for a in args if a]
tests = [a.split(',')[0] for a in args]
entries = [(a.split(',')[0], ['+define+' + d for d in a.split(',')[1:]]) for a in args]
if any(not re.fullmatch(r'tb_sys_[A-Za-z0-9_]+',t) for t in tests):
    raise SystemExit('Expected retained tb_sys_* names')
run_id = 'system_suite_' + datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
out = IP/'verification/sim'/run_id
out.mkdir()
rows = []
for test, defs in entries:
    command = [sys.executable,str(IP/'verification/env/run_system.py'),test] + defs
    start = time.monotonic()
    print('START',test,flush=True)
    tag = test + ''.join('_' + d.split('+')[-1].replace('=', '') for d in defs)
    with (out/(tag+'.log')).open('w',encoding='utf-8') as log:
        result = subprocess.run(command,cwd=IP,stdout=log,stderr=subprocess.STDOUT)
    text = (out/(tag+'.log')).read_text(encoding='utf-8')
    run = re.search(r'^RUN: (.+)$',text,re.M)
    receipt = Path(run.group(1).strip())/'receipt.json' if run else None
    record = json.loads(receipt.read_text()) if receipt and receipt.exists() else {}
    # Delete the Verilator objects of the run after it ended (VLSIT_KEEP_BUILD=1 keeps them); the logs, the
    # receipt, the command, the hashes, coverage data and waveforms stay for replay and review.
    if receipt and os.environ.get('VLSIT_KEEP_BUILD') != '1':
        for f in receipt.parent.iterdir():
            if f.is_file() and f.suffix not in ('.log', '.json', '.vcd', '.fst', '.dat', '.svg', '.txt'):
                f.unlink()
    rows.append({'test':test,'defines':defs,'argv':command,'exit_code':result.returncode,'status':record.get('status','runner_failed'),
                 'checks':record.get('checks'),'run_id':record.get('run_id'),'elapsed_s':round(time.monotonic()-start,3)})
    (out/'summary.json').write_text(json.dumps(rows,indent=2),encoding='utf-8')
    print(test,rows[-1]['status'],'checks',rows[-1]['checks'],flush=True)
print('SUITE:',out,flush=True)
sys.exit(0 if all(r['status']=='pass' and r['exit_code']==0 for r in rows) else 1)

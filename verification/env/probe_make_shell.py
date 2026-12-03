"""AI-authored make-environment comparison; results are not a root-cause proof."""
from pathlib import Path
import datetime
import json
import os
import subprocess
from run_regression import env

IP = Path(__file__).resolve().parents[2]
out = IP/'verification/sim'/('make_shell_probe_'+datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ'))
out.mkdir()
mk = out/'probe.mk'
mk.write_text('all:\n\t@echo SHELL=$(SHELL)\n\t@test -f probe.mk && echo POSIX_RECIPE_PASS\n')
fixed = env()
inherited = dict(fixed)
for key in ('SHELL','MAKESHELL','CONFIG_SHELL'):
    if key in os.environ: inherited[key]=os.environ[key]
    else: inherited.pop(key,None)
rows=[]
for name,environment in [('inherited',inherited),('fixed',fixed)]:
    command = ['C:/Users/PC/Tools/msys64/usr/bin/make.exe','-f','probe.mk']
    result = subprocess.run(command,cwd=out,env=environment,capture_output=True,text=True,timeout=30)
    (out/(name+'.log')).write_text(result.stdout+result.stderr,encoding='utf-8')
    rows.append({'case':name,'argv':command,'cwd':str(out),'exit_code':result.returncode,
                 'shell':environment.get('SHELL'),'makeshell':environment.get('MAKESHELL'),
                 'output':result.stdout+result.stderr})
(out/'results.json').write_text(json.dumps(rows,indent=2),encoding='utf-8')
print(json.dumps(rows,indent=2))

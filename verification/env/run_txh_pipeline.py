"""Run retained TXH baseline and 0/1/2-stage tests, retaining commands, hashes and waves.
Usage: python verification/env/run_txh_pipeline.py [--baseline] [--mode 0|1|2]
Exit: 0 all checks passed, 1 build/simulation/check failure. No coverage collection.
"""
from pathlib import Path
import argparse,datetime,hashlib,json,os,subprocess,sys
IP=Path(__file__).resolve().parents[2]
def main():
 p=argparse.ArgumentParser();p.add_argument('--baseline',action='store_true');p.add_argument('--negative',action='store_true');p.add_argument('--mode',type=int,choices=[0,1,2]);args=p.parse_args()
 modes=[0] if args.baseline else ([args.mode] if args.mode is not None else [0,1,2])
 e=dict(os.environ);e['PATH']='C:/Tools/oss-cad-suite/bin;C:/Tools/oss-cad-suite/lib;'+e.get('PATH','')
 rtl=IP/('verification/tests/txh_pipeline/m_canfd_txh_before_merge_b13f5a8.sv' if args.baseline else 'rtl/m_canfd_txh.sv')
 tb=IP/'verification/tests/txh_pipeline/tb_txh_pipeline.sv'
 failed=False
 for mode in modes:
  stamp=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
  out=IP/'verification/sim'/f'txh_pipe_{"before" if args.baseline else "after"}_{mode}_{stamp}';out.mkdir()
  cmd=['C:/Tools/oss-cad-suite/bin/iverilog.exe','-g2012','-s','tb_txh_pipeline',f'-Ptb_txh_pipeline.PIPE={mode}','-o',str(out/'test.vvp')]
  if args.baseline:cmd+=['-DBASELINE']
  if args.negative:cmd+=['-DNEGATIVE']
  cmd += [str(rtl),str(tb)]
  receipt={'mode':mode,'baseline':args.baseline,'build_argv':cmd,'sources':{str(f.relative_to(IP)):hashlib.sha256(f.read_bytes()).hexdigest() for f in [rtl,tb]},'coverage':'not_requested'}
  for label,argv in [('build',cmd),('run',['C:/Tools/oss-cad-suite/bin/vvp.exe',str(out/'test.vvp')])]:
   r=subprocess.run(argv,cwd=out,env=e,capture_output=True,text=True,timeout=int(os.environ.get("VLSIT_SIM_TIMEOUT_S","1200")))
   (out/(label+'.log')).write_text(r.stdout+r.stderr,encoding='utf-8');receipt[label+'_exit']=r.returncode
   if r.returncode and not (args.negative and label=='run'):failed=True;print(label,'FAIL',out,(r.stdout+r.stderr)[-2500:],flush=True);break
  if args.negative:
   log=(out/'run.log').read_text();seen=set(__import__('re').findall(r'TB_RESULT: FAIL C(\d+) ',log))
   receipt['negative_cases_detected']=sorted(map(int,seen));failed |= len(seen)!=17
  receipt['waveform']='txh_pipeline.vcd' if (out/'txh_pipeline.vcd').exists() else None
  (out/'receipt.json').write_text(json.dumps(receipt,indent=2));print('RUN',out,flush=True)
  if receipt.get('run_exit')==0 and not args.negative:
   log=(out/'run.log').read_text();ok='TB PASS:' in log and 'TB_RESULT: FAIL' not in log
   failed |= not ok;print(next((line for line in log.splitlines() if line.startswith('TB PASS:')),'MISSING VERDICT'),flush=True)
 return int(failed)
if __name__=='__main__':sys.exit(main())

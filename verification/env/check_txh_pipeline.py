"""Audit retained pipeline waveforms and run lint parameter builds.
Usage: python verification/env/check_txh_pipeline.py
Outputs: per-case VCDs, cycle comparison and 21-build lint evidence under review/lint.
Exit: 0 checks pass, 1 failure. Does not claim formal equivalence or human sign-off.
"""
from pathlib import Path
import hashlib,json,os,re,subprocess,sys
IP=Path(__file__).resolve().parents[2]
def read_vcd(path):
 lines=path.read_text().splitlines();end=next(i for i,l in enumerate(lines) if '$enddefinitions' in l)
 header=lines[:end+1];names={}
 for l in header:
  if l.startswith('$var '):
   q=l.split();names[q[3]]=q[4]
 groups=[];now=0;group=[]
 for l in lines[end+1:]:
  if l.startswith('#'):
   if group:groups.append((now,group))
   now=int(l[1:]);group=[]
  else:group.append(l)
 if group:groups.append((now,group))
 return header,names,groups
def apply(lines,state):
 for l in lines:
  if l and l[0] in 'bBrR':
   q=l.split();state[q[1]]=q[0][1:]
  elif l and l[0] in '01xz':state[l[1:]]=l[0]
def waves(run):
 header,names,groups=read_vcd(run/'txh_pipeline.vcd');state={};case_code=next(k for k,v in names.items() if v=='case_id');case=0;chunks={};samples=[]
 ids={name:code for code,name in names.items()};prev_clk='x'
 widths={line.split()[3]:int(line.split()[2]) for line in header if line.startswith('$var ')}
 for time,lines in groups:
  apply(lines,state);newcase=int(state.get(case_code,'0'),2)
  if newcase!=case and newcase:
   case=newcase
   snap=['b'+v+' '+k if widths[k]>1 else v+k for k,v in state.items()]
   chunks[case]=header+['#'+str(time),'$dumpvars']+snap+['$end']
  elif case:chunks[case]+=['#'+str(time)]+lines
  clk=state.get(ids['i_clk_bus'],'x')
  if clk=='1' and prev_clk!='1':
   def val(n):
    v=state.get(ids[n],'x');return int(v,2) if not re.search('[xz]',v) else v
   fv=val('o_tx_frame_valid_bus');rq=val('o_tx_ram_req')
   samples.append((time,case,fv,val('o_tx_frame_bus') if fv==1 else None,rq,val('o_tx_ram_addr') if rq==1 else None))
  prev_clk=clk
 for case,lines in chunks.items():(run/f'C{case:02d}.vcd').write_text('\n'.join(lines)+'\n')
 return samples,len(chunks)
def main():
 runs={}
 for kind,mode in [('before',0),('after',0),('after',1),('after',2)]:
  valid=[]
  for run in (IP/'verification/sim').glob(f'txh_pipe_{kind}_{mode}_*'):
   log=run/'run.log'
   receipt_path=run/'receipt.json'
   if not (log.is_file() and receipt_path.is_file()):
    continue
   receipt=json.loads(receipt_path.read_text())
   if receipt.get('run_exit')!=0 or not re.search(r'TB PASS: [1-9][0-9]* checks, 0 errors',log.read_text()):
    continue
   sources=receipt['sources']
   if not sources or any(hashlib.sha256((IP/path).read_bytes()).hexdigest()!=digest
                         for path,digest in sources.items()):
    continue
   valid.append(run)
  assert valid,(kind,mode,'No passing run matches the current source hashes')
  runs[(kind,mode)]=sorted(valid)[-1]
 sample={};result={}
 for key,run in runs.items():
  sample[key],count=waves(run);assert count==17
  result[str(key)]={'run':str(run.relative_to(IP)),'cases':count,'vcd_sha256':hashlib.sha256((run/'txh_pipeline.vcd').read_bytes()).hexdigest()}
 assert sample[('before',0)]==sample[('after',0)],'Mode-0 sampled public output trace differs'
 result['mode0_cycle_comparison']={'samples':len(sample[('before',0)]),'mismatches':0}
 e=dict(os.environ);e['PATH']='C:/Tools/oss-cad-suite/lib;'+e['PATH'];out=IP/'lint/txh_pipeline_matrix';out.mkdir(exist_ok=True)
 matrix=[]
 for count in [1,2,3,7,16,31,32]:
  for mode in [0,1,2]:
   wrapper=f'`timescale 1ns/1ps\nmodule txh_build; m_canfd_txh #(.PARA_CANFD_TXBUF_MAX({count}), .PARA_CANFD_TXH_PIPE_STAGES({mode})) u_dut(); endmodule\n'
   w=out/f'build_{count}_{mode}.sv';w.write_text(wrapper)
   cmd=['C:/Tools/oss-cad-suite/bin/slang.exe','--top','txh_build','-Wno-unconnected-input-port','-Wno-unconnected-output-port',str(IP/'rtl/m_canfd_txh.sv'),str(w)]
   r=subprocess.run(cmd,env=e,capture_output=True,text=True);(out/f'build_{count}_{mode}.log').write_text(r.stdout+r.stderr)
   assert r.returncode==0,(count,mode,r.stderr)
   matrix.append({'buffers':count,'stages':mode,'exit':r.returncode,'argv':cmd})
 result['parameter_builds']=matrix
 (IP/'review/reference/txh_pipeline_20261128/waveform_lint_results.json').write_text(json.dumps(result,indent=2))
 print('PASS: 17 per-case waves x 4 baseline/mode runs; mode-0 cycle samples',len(sample[('before',0)]),'match; 21 parameter builds pass')
if __name__=='__main__':main()

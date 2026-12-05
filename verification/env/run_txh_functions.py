"""Compare delivered FIFO/head selection functions with the frozen task baseline.
Usage: python verification/env/run_txh_functions.py. Outputs timestamped command/hash/log evidence.
Exit 0 means all 294144 simulated comparisons match; 1 means failure. Not formal equivalence.
"""
from pathlib import Path
import datetime,hashlib,json,os,re,subprocess
IP=Path(__file__).resolve().parents[2]
stamp=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S_%fZ')
out=IP/'verification/sim'/('txh_functions_final_'+stamp);out.mkdir()
# Baseline: the Tx handler of this repository before the merge of the VLSIT_BK timing change (commit b13f5a8, with SM-12).
base=IP/'verification/tests/txh_pipeline/m_canfd_txh_before_merge_b13f5a8.sv';rtl=IP/'rtl/m_canfd_txh.sv';template=IP/'verification/tests/txh_pipeline/tb_txh_functions.sv'
s=template.read_text();r=rtl.read_text();a=r.index('  // Choose the earlier valid');b=r.index('  // Build the software-visible',a)
new=r[a:b]
# The SM-12 check block (generate) lies between the two functions; the testbench drives w_key_bad itself.
new=re.sub(r'  // SM-12: the check runs.*?  endgenerate\s*\n',lambda _:'',new,flags=re.S)
# The packing generate of DEC-178 lies there too; the testbench builds the packed views itself.
new=re.sub(r'  // Pack each cached key.*?  endgenerate\s*\n',lambda _:'',new,flags=re.S)
new=new.replace('f_fifo_head','f_head_candidate').replace('f_select_candidate','f_tree_candidate')
a=s.index('  // Choose the earlier valid');b=s.index('  logic [31:0] seed',a);s=s[:a]+new+s[b:]
# Bind the old oracle to the actual frozen functions, too.
import re
for name in ['f_fifo_head','f_select_candidate']:
 pat=r'  function automatic logic \[5:0\] '+name+r'.*?  endfunction'
 original=re.search(pat,base.read_text(),re.S).group();s=re.sub(pat,lambda _:original,s,count=1,flags=re.S)
(out/'tb_txh_functions.sv').write_text(s)
e=dict(os.environ);e['PATH']='C:/Tools/oss-cad-suite/bin;C:/Tools/oss-cad-suite/lib;'+e.get('PATH','')
commands=[['C:/Tools/oss-cad-suite/bin/iverilog.exe','-g2012','-s','tb_txh_functions','-o',str(out/'test.vvp'),str(out/'tb_txh_functions.sv')],['C:/Tools/oss-cad-suite/bin/vvp.exe',str(out/'test.vvp')]]
receipt={'sources':{str(p.relative_to(IP)):hashlib.sha256(p.read_bytes()).hexdigest() for p in [base,rtl,template]},'commands':commands}
print(out,flush=True)
for label,cmd in zip(['build','run'],commands):
 r=subprocess.run(cmd,cwd=out,env=e,capture_output=True,text=True,timeout=int(os.environ.get("VLSIT_SIM_TIMEOUT_S","1200")));(out/(label+'.log')).write_text(r.stdout+r.stderr);receipt[label+'_exit']=r.returncode
 (out/'receipt.json').write_text(json.dumps(receipt,indent=2));assert r.returncode==0,(label,r.stdout+r.stderr)
print(r.stdout)

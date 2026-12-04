import json,re,sys,glob,os
def load(root):
    out={}
    for s in glob.glob(os.path.join(root,'verification/sim/system_suite_*/summary.json')):
        for r in json.load(open(s)):
            if r['status']=='pass' or not r.get('run_id'): 
                if r['status']!='pass': out[(r['test'],tuple(r['defines']))]=None
                continue
            log=os.path.join(root,'verification/sim',r['run_id'],'run.log')
            L=[re.sub(r'[0-9]+(\.[0-9]+)?','#',l.strip()) for l in open(log,errors='replace') if 'FAIL' in l]
            out[(r['test'],tuple(r['defines']))]=(len(L),sorted(set(L)))
    return out
a=load(sys.argv[1]); b=load(sys.argv[2])
for k in sorted(b):
    if k not in a: continue
    pa,pb=a[k],b[k]
    if pa is None or pb is None: print(k[0],k[1],'pre',pa is None and 'no-log' or pa[0],'post',pb is None and 'no-log' or pb[0]); continue
    same = pa[1]==pb[1]
    print(k[0],' '.join(k[1]),'FAIL lines pre',pa[0],'post',pb[0],'same kinds' if same else 'DIFFERENT')
    if not same:
        for l in sorted(set(pa[1])^set(pb[1]))[:6]: print('   ', 'pre ' if l in pa[1] else 'post', l[:200])

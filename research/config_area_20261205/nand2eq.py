import re,sys,glob
W={'NOT':0.67,'NAND':1.0,'NOR':1.0,'AND':1.33,'OR':1.33,'ANDNOT':1.33,'ORNOT':1.33,'XOR':2.33,'XNOR':2.33,'MUX':2.33,'AOI3':1.33,'OAI3':1.33,'AOI4':1.67,'OAI4':1.67,'NMUX':2.33,'BUF':1.0}
def ffw(t):
    w=4.33
    if 'DFFE' in t: w+=1.0
    if re.search(r'_DFFE?_P[NP][01]|ADFF|DFFSR',t): w+=0.67
    if 'SDFF' in t: w+=1.0
    return w
for f in sys.argv[1:]:
    c=ff=0;comb=seq=0.0;other=0
    for line in open(f):
        m=re.match(r'\s+(\d+)\s+(\S+)',line)
        if not m: continue
        n,t=int(m.group(1)),m.group(2)
        if t.startswith('$_'):
            c+=n
            if 'DFF' in t or 'DLATCH' in t: ff+=n; seq+=n*ffw(t)
            else: comb+=n*W.get(t.strip('$_').split('_')[0],1.0)
        elif not t.startswith('$') and t!='cells': other+=n
    print('%-16s cells %6d ff %6d comb %8.0f seq %8.0f nand2eq %8.0f other %d'%(f[:-5],c,ff,comb,seq,comb+seq,other))

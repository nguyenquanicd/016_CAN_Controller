import json,re,sys,collections
d=json.load(open(sys.argv[1]))
W={'NOT':0.67,'NAND':1.0,'NOR':1.0,'AND':1.33,'OR':1.33,'ANDNOT':1.33,'ORNOT':1.33,'XOR':2.33,'XNOR':2.33,'MUX':2.33,'AOI3':1.33,'OAI3':1.33,'AOI4':1.67,'OAI4':1.67,'NMUX':2.33,'BUF':1.0}
def ffw(t): # flop weights: base DFF 4.33, +1 enable, +0.67 async reset/set, +1 sync reset
    w=4.33
    if 'DFFE' in t or 'SDFFE' in t or 'SDFFCE' in t: w+=1.0
    if re.search(r'_DFFE?_P[NP][01]|ADFF|DFFSR|_PN[01]|_PP[01]',t): w+=0.67
    if 'SDFF' in t: w+=1.0
    return w
agg=collections.defaultdict(lambda: [0,0,0.0])  # cells, ff, nand2eq
tot=[0,0,0.0]
for k,v in d['modules'].items():
    m=re.search(r'\$m_canfd_top\.([A-Za-z0-9_]+)',k)
    grp=m.group(1) if m else ('(top glue)' if k.lstrip(chr(92))=='m_canfd_top' else '(other) '+k[:40])
    for t,n in v['num_cells_by_type'].items():
        if not t.startswith('$_'): continue
        base=t.strip('$_').split('_')[0]
        if 'DFF' in t or 'DLATCH' in t:
            agg[grp][1]+=n; agg[grp][0]+=n; agg[grp][2]+=n*ffw(t)
        else:
            agg[grp][0]+=n; agg[grp][2]+=n*W.get(base,1.0)
    # library cells (VLSIT_CELL_*) count as cells: sync DFF ~ 2 flops
    for t,n in v['num_cells_by_type'].items():
        if t.startswith('\VLSIT_CELL_SYNC') or t.startswith('VLSIT_CELL_SYNC'):
            pass
for g,(c,f,a) in agg.items():
    tot[0]+=c; tot[1]+=f; tot[2]+=a
rows=sorted(agg.items(),key=lambda x:-x[1][2])
json.dump({'total':tot,'rows':rows},open(sys.argv[2],'w'))
print('total cells %d ff %d nand2eq %.0f'%tuple(tot))
for g,(c,f,a) in rows: print('%-28s %7d %6d %9.0f %5.1f%%'%(g,c,f,a,100*a/tot[2]))

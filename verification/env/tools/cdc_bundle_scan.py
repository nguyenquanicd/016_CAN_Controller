#!/usr/bin/env python3
"""List the BUS-domain producers (u_csr outputs) that feed CAN-domain modules, and CAN-domain producers that feed
the CSR, in the current top: the candidate content of the CDC bundles cfg, cmd, sts, pnf, event (read-only)."""
import collections, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rework_top as rt
mods, _ = rt.read_modules()
top = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'rtl', 'm_canfd_top.sv')
head, params, portstext, body = rt.split_top(open(top, encoding='utf-8').read().replace('\r\n', '\n'))
decls, assigns, insts = rt.parse_body(body)
dom = {}
for it in insts:
    clk = [p for p in mods.get(it['mod'], {}) if p.startswith('i_clk_')]
    c = any('can' in p for p in clk); b = any('bus' in p for p in clk)
    dom[it['u']] = 'both' if c and b else 'can' if c else 'bus' if b else '?'
prod = {}
cons = collections.defaultdict(list)
for it in insts:
    for p, e in it['conns']:
        d = mods[it['mod']].get(p)
        for n in re.findall(r'\bw_\w+', e):
            if d == 'output': prod[n] = (it['u'], p)
            elif d == 'input': cons[n].append((it['u'], p))
print({k: v for k, v in dom.items()})
for n, (u, p) in sorted(prod.items(), key=lambda x: x[1]):
    if u == 'u_csr':
        cc = [c for c in cons[n] if dom.get(c[0]) == 'can']
        if cc: print('BUS->CAN %-34s -> %s' % (p, ', '.join('%s.%s' % c for c in cc)))
for n, (u, p) in sorted(prod.items(), key=lambda x: x[1]):
    if dom.get(u) == 'can':
        cc = [c for c in cons[n] if c[0] in ('u_csr',)]
        if cc: print('CAN->CSR %s.%s -> %s' % (u, p, ', '.join('%s.%s' % c for c in cc)))

# ---- widths and status candidates (appended)
csr = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'rtl', 'csr', 'm_vlsit_csr_canfd.sv'), encoding='utf-8').read()
def width(port):
    m = re.search(r'(?:input|output)\s+(?:wire|logic)\s*(\[[^\]]*\])?\s*' + port + r'\b', csr)
    if not m or not m.group(1): return 1
    a, b = re.findall(r'\d+', m.group(1))[:2]
    return abs(int(a) - int(b)) + 1
if '--table' in sys.argv:
    tot = 0
    print('\nCFG bundle (BUS->CAN), bit 0 = first row:')
    for n, (u, p) in sorted(prod.items(), key=lambda x: x[1]):
        if u == 'u_csr':
            for c in cons[n]:
                if dom.get(c[0]) == 'can':
                    w = width(p); print('| %d | %s | %d | %s.%s |' % (tot, p, w, c[0], c[1])); tot += w
    print('total', tot)
    sts = [m.group(1) for m in re.finditer(r'input\s+wire\s*(?:\[[^\]]*\])?\s*(i_cfd_(?:sts|ecnt|lec|tdc_tdcv)\w*)', csr)]
    print('\nSTS candidates (CAN->BUS):')
    canout = [(it['u'], p) for it in insts if dom[it['u']] == 'can' for p, e in it['conns'] if mods[it['mod']].get(p) == 'output']
    t2 = 0
    for s_ in sts:
        core = re.sub(r'^i_cfd_', '', s_); last = core.split('_', 1)[1] if '_' in core else core
        cand = [f'{u}.{p}' for u, p in canout if last in p]
        print('| %d | %s | %d | %s |' % (t2, s_, width(s_), ', '.join(cand[:3]) or '-')); t2 += width(s_)
    print('total', t2)

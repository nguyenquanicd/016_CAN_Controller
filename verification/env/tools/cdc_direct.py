#!/usr/bin/env python3
"""List every connection of m_canfd_top between a CAN-only and a BUS-only instance that does not pass a synchronizer module (structural crossing check, DEC-171). Same path convention as its sibling tools (../rtl)."""
import collections, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rework_top as rt
mods, _ = rt.read_modules()
top = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'rtl', 'm_canfd_top.sv')
head, params, portstext, body = rt.split_top(open(top, encoding='utf-8').read().replace('\r\n', '\n'))
decls, assigns, insts = rt.parse_body(body)
SYNC = ('m_canfd_cdc', 'm_canfd_sync_bit', 'm_canfd_sync_hsk', 'm_vlsit_event_sync', 'm_vlsit_afifo_top', 'm_vlsit_afifo_sync', 'm_canfd_rst', 'm_canfd_wake')
dom = {}
for it in insts:
    clk = [p for p in mods.get(it['mod'], {}) if p.startswith('i_clk_')]
    c = any('can' in p for p in clk); b = any('bus' in p for p in clk)
    dom[it['u']] = 'both' if c and b else 'can' if c else 'bus' if b else '?'
prod = {}; cons = collections.defaultdict(list)
for it in insts:
    for p, e in it['conns']:
        d = mods[it['mod']].get(p)
        for n in re.findall(r'\bw_\w+', e):
            if d == 'output': prod[n] = (it['u'], it['mod'], p)
            elif d == 'input': cons[n].append((it['u'], it['mod'], p))
bad = 0
for n, (u, m, p) in sorted(prod.items()):
    for (cu, cm, cp) in cons[n]:
        a, b = dom[u], dom[cu]
        if a in ('can', 'bus') and b in ('can', 'bus') and a != b and m not in SYNC and cm not in SYNC:
            print('DIRECT %s -> %s : %s.%s (%s) -> %s.%s (%s)' % (a, b, u, p, m, cu, cp, cm)); bad += 1
print('direct crossings between a CAN-only and a BUS-only module:', bad)

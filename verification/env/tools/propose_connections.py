#!/usr/bin/env python3
"""Propose connections for the child inputs that no module drives in m_canfd_top.sv (read-only analysis).

Tier A: the producer port has the same signal name as the input apart from the i_/o_ prefix and the domain
suffix, no other producer has it, and the domains are compatible and known. Tier B: everything else.
Writes a Markdown report and, with --overrides, the Tier A lines for rework_top.py.
"""
import argparse
import collections
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rework_top as rt


def dom_of_port(name):
    m = re.search(r'_(bus|can)$', name)
    return m.group(1) if m else None


def core(p):
    p = re.sub(r'^(i|o)_', '', p)
    p = re.sub(r'_(bus|can)$', '', p)
    return p


def toks(name):
    return set(core(name).split('_'))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('top')
    ap.add_argument('--report')
    ap.add_argument('--overrides')
    a = ap.parse_args()
    mods, _ = rt.read_modules()
    src = open(a.top, encoding='utf-8').read().replace('\r\n', '\n')
    head, params, portstext, body = rt.split_top(src)
    ports = rt.parse_ports(portstext)
    decls, assigns, insts = rt.parse_body(body)
    inst_dom = {}
    for it in insts:
        clk = [p for p in mods.get(it['mod'], {}) if p.startswith('i_clk_')]
        can = any('can' in p for p in clk)
        bus = any('bus' in p for p in clk)
        inst_dom[it['u']] = 'can' if can and not bus else 'bus' if bus and not can else None
    prods = collections.defaultdict(list)
    undriven = []
    for it in insts:
        for p, e in it['conns']:
            d = mods.get(it['mod'], {}).get(p, '?')
            if d == 'output':
                prods[core(p)].append((it['u'], p, e))
            elif d == 'input' and e.startswith('w_open_'):
                undriven.append((it['u'], p, e))
    for pt in ports:
        if pt[0] == 'input' and not pt[3].startswith(('i_clk', 'i_rst')):
            prods[core(pt[3])].append(('TOP', pt[3], pt[3]))
    allprod = [x for lst in prods.values() for x in lst]

    def fuzzy(u, p):
        ta = toks(p)
        best = []
        for (pu, pp, pw) in allprod:
            if pu in (u, 'TOP'):
                continue
            tb = toks(pp)
            sc = len(ta & tb) / len(ta | tb)
            if sc >= 0.5:
                best.append((sc, pu, pp))
        best.sort(reverse=True)
        return best[:2]

    tier_a, tier_b = [], []
    for u, p, w in undriven:
        cands = []
        for (pu, pp, pw) in prods.get(core(p), []):
            if pu == u:
                continue
            dc = dom_of_port(p) or inst_dom.get(u)
            dp = dom_of_port(pp) or inst_dom.get(pu)
            if not dc or not dp or dc != dp:
                continue                      # an unknown or different domain needs the designer
            cands.append((pu, pp))
        if len(cands) == 1:
            tier_a.append((u, p, cands[0]))
        else:
            tier_b.append((u, p, cands, fuzzy(u, p)))
    print('undriven inputs %d: tier A %d, tier B %d' % (len(undriven), len(tier_a), len(tier_b)))
    if a.overrides:
        with open(a.overrides, 'w', encoding='utf-8') as f:
            f.write('# Tier A: same name, compatible domain, one producer. Written by propose_connections.py.\n')
            for u, p, c in tier_a:
                f.write('%s.%s = %s.%s\n' % (u, p, c[0], c[1]))
    if a.report:
        by_inst = collections.OrderedDict()
        for row in tier_b:
            by_inst.setdefault(row[0], []).append(row)
        with open(a.report, 'w', encoding='utf-8') as f:
            f.write('# m_canfd_top: inputs of child modules that no module drives\n\n')
            f.write('Written by `tools/propose_connections.py` from the current `rtl/m_canfd_top.sv`. ')
            f.write('These inputs stay as the placeholder nets `w_open_NNNN` and are not tied to invented values (R-005). ')
            f.write('The 17 connections of Tier A (same name apart from the prefix and the domain suffix, one producer, ')
            f.write('known and equal domain) were applied from `tools/top_tierA_connections.txt`; ')
            f.write('%d of Tier A are still open.\n\n' % len(tier_a))
            f.write('Open inputs: %d. The last column is a name-similarity hint ' % len(tier_b))
            f.write('(token overlap of at least 0.5), not a proposal.\n\n')
            f.write('| Instance | Open inputs |\n|---|---|\n')
            for u, rows in by_inst.items():
                f.write('| `%s` | %d |\n' % (u, len(rows)))
            for u, rows in by_inst.items():
                f.write('\n## %s (%d)\n\n| Input port | Similar producers (score) |\n|---|---|\n' % (u, len(rows)))
                for _, p, c, fz in rows:
                    f.write('| `%s` | %s |\n' % (p, ', '.join('`%s.%s` (%.2f)' % (x[1], x[2], x[0]) for x in fz) or 'none'))


if __name__ == '__main__':
    main()

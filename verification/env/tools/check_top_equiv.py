#!/usr/bin/env python3
"""Prove that two versions of m_canfd_top.sv make the same connections.

A connection is a pair (producer, consumer): a producer is an instance output or a top input, a consumer is an
instance input or a top output. A consumer that no producer drives is recorded as undriven. The two files are
equal when they contain the same pairs, whatever the names of the wires are.

Usage: python check_top_equiv.py OLD.sv NEW.sv [--allow FILE]
  --allow lists pairs "producer -> consumer" (one per line) that the new top may add, for an approved override.
Exit status 0 when the sets are equal (apart from the allowed additions).
"""
import argparse
import collections
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rework_top as rt


def pairs_of(path, mods):
    src = open(path, encoding='utf-8').read().replace('\r\n', '\n')
    head, params, portstext, body = rt.split_top(src)
    ports = rt.parse_ports(portstext)
    decls, assigns, insts = rt.parse_body(body)
    tin = {p[3] for p in ports if p[0] == 'input'}
    tout = {p[3] for p in ports if p[0] == 'output'}
    prod = collections.defaultdict(set)
    cons = collections.defaultdict(set)
    pairs = set()
    for it in insts:
        for p, e in it['conns']:
            d = mods.get(it['mod'], {}).get(p, '?')
            ep = '%s.%s' % (it['u'], p)
            if e.startswith('{') and d != 'output':
                for n in re.findall(r'\bw_\w+', e):
                    cons[n].add(ep)
                continue
            if d != 'output' and re.search(r'\bw_\w+', e) and e not in tin:
                for n in re.findall(r'\bw_\w+', e):
                    cons[n].add(ep)
                continue
            if e.startswith('{'):
                names = [x.strip() for x in e.strip('{}').split(',')]
                for i, n in enumerate(names):
                    pairs.add((ep, 'TOP.' + n))
                continue
            if e == '':
                continue
            if d != 'output' and not re.fullmatch(r'\w+', e):
                pairs.add(('CONST:' + e, ep))
                continue
            if d == 'output':
                prod[e].add(ep)
                if e in tout:
                    cons[e].add('TOP.' + e)
            else:
                cons[e].add(ep)
                if e in tin:
                    prod[e].add('TOP.' + e)
    for o, w, sel in assigns:
        cons[w].add('TOP.' + o)
    for net in set(prod) | set(cons):
        if prod.get(net):
            for p in prod[net]:
                for c in cons.get(net, ()):
                    if p != c:
                        pairs.add((p, c))
        else:
            for c in cons.get(net, ()):
                if not c.startswith('TOP.'):
                    pairs.add(('UNDRIVEN', c))
    return pairs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('old')
    ap.add_argument('new')
    ap.add_argument('--allow')
    ap.add_argument('--overrides', action='append', default=[])
    a = ap.parse_args()
    mods, _ = rt.read_modules()
    old = pairs_of(a.old, mods)
    new = pairs_of(a.new, mods)
    allow = set()
    if a.allow and os.path.exists(a.allow):
        for line in open(a.allow, encoding='utf-8'):
            line = line.split('#')[0].strip()
            if '->' in line:
                p, c = [x.strip() for x in line.split('->')]
                allow.add((p, c))
    over = {}
    for ofile in a.overrides:
        for line in open(ofile, encoding='utf-8'):
            line = line.split('#')[0].strip()
            if '=' in line:
                c, v = [x.strip() for x in line.split('=', 1)]
                over[c] = v
    # a consumer that an approved override connects may change; every override that names producers must show
    # exactly those (producer, consumer) pairs in the new top
    missing = []
    for c, v in over.items():
        refs = re.findall(r'u_\w+\.\w+', v) if not v.startswith('TOP.') else [v]
        for r in refs:
            if (r, c) not in new:
                missing.append((r, c))
    removed = {x for x in old - new if x[1] not in over}
    added = {x for x in new - old if x[1] not in over and x not in allow}
    print('connections: old %d, new %d, overridden consumers %d, removed %d, added %d, override pairs missing %d'
          % (len(old), len(new), len(over), len(removed), len(added), len(missing)))
    for x in sorted(missing)[:20]:
        print('MISSING', x)
    for x in sorted(removed)[:20]:
        print('REMOVED', x)
    for x in sorted(added)[:20]:
        print('ADDED', x)
    ok = not removed and not added and not missing
    print('EQUIVALENT' if ok else 'DIFFERENT')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())

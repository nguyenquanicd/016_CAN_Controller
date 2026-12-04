"""Compare the FAIL lines (numbers removed) of the failing builds of two sets of system suites.
Usage: python compare_suites.py <sim folder> <glob of the old suites> <glob of the new suites>"""
import json, re, sys, glob, os
def load(sim, pat):
    out = {}
    for s in sorted(glob.glob(os.path.join(sim, pat, 'summary.json'))):
        for r in json.load(open(s)):
            k = (r['test'], tuple(r['defines']))
            if r['status'] == 'pass':
                out[k] = 'pass'; continue
            log = os.path.join(sim, r['run_id'], 'run.log')
            if not os.path.exists(log):
                out[k] = 'no-log'; continue
            L = [re.sub(r'[0-9]+(\.[0-9]+)?', '#', l.strip()) for l in open(log, errors='replace') if 'FAIL' in l]
            out[k] = (len(L), sorted(set(L)))
    return out
sim, pa, pb = sys.argv[1:4]
a, b = load(sim, pa), load(sim, pb)
print('old builds', len(a), 'new builds', len(b))
for k in sorted(set(a) | set(b)):
    x, y = a.get(k, 'absent'), b.get(k, 'absent')
    if x == 'pass' and y == 'pass': continue
    name = k[0] + ' ' + ' '.join(k[1])
    if isinstance(x, str) or isinstance(y, str):
        print(name, 'old', x if isinstance(x, str) else 'FAIL %d' % x[0], 'new', y if isinstance(y, str) else 'FAIL %d' % y[0]); continue
    same = x[1] == y[1]
    print(name, 'FAIL lines old', x[0], 'new', y[0], 'same kinds' if same else 'DIFFERENT')
    if not same:
        for l in sorted(set(x[1]) ^ set(y[1]))[:8]:
            print('   ', 'old ' if l in x[1] else 'new ', l[:200])

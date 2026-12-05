import re, glob, collections, json, sys
prefix = sys.argv[1] if len(sys.argv) > 1 else 'syn_'
U = collections.OrderedDict()
pat = re.compile(r"^%Warning-([A-Z0-9_]+): (.+?):(\d+):\d+: (.*)$")  # path may start with a drive letter
for f in sorted(glob.glob(prefix + '*.txt')):
    cfg = f[len(prefix):-4]
    for l in open(f, encoding='utf-8', errors='replace'):
        m = pat.match(l.rstrip())
        if m:
            k = (m[1], re.split(r'[\\/]', m[2])[-1], int(m[3]), m[4])
            U.setdefault(k, []).append(cfg)
json.dump([list(k) + [v] for k, v in U.items()], open(prefix + 'uniq.json', 'w'), indent=0)
c = collections.Counter(k[0] for k in U)
print(len(U), dict(c))
show = sys.argv[2].split(',') if len(sys.argv) > 2 else []
for k, v in U.items():
    if k[0] in show:
        print(k[0], '%s:%d' % (k[1], k[2]), k[3][:150], '|', len(v), ','.join(v) if len(v) < 13 else 'all')

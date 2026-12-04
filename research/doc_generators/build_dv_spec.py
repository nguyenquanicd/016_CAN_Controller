import os, re
HERE = os.path.dirname(os.path.abspath(__file__))
INV = open(os.path.join(HERE, 'tests_inventory.md'), encoding='utf-8').read()
T = open(os.path.join(HERE, 'dv_template.md'), encoding='utf-8').read()
OUT = os.path.join(HERE, '..', '..', 'spec', 'VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md')


def body(head_re, level):
    """Body after a heading of the given level up to the next heading of the same or higher level."""
    m = re.search(head_re, INV, re.M)
    a = m.end()
    stop = re.compile(r'^#{1,%d} ' % level, re.M)
    n = stop.search(INV, a)
    txt = INV[a:n.start()] if n else INV[a:]
    return txt.strip('\n').rstrip('-\n ').strip('\n')


def renum(txt, old, new, newlevel):
    """Turn '### old.k title' (or '## ...') sub-headings into headings of newlevel numbered new.k(+off)."""
    def f(m):
        k = int(m.group(1))
        return '%s %s.%d %s' % ('#' * newlevel, new, k, m.group(2))
    return re.sub(r'^#{2,4} %s\.(\d+) (.+)$' % re.escape(old), f, txt, flags=re.M)


def fixrefs(t):
    t = t.replace('That contradicts HDS:3966, which does not name them.', 'That contradicted HDS:3966, which does not name them. HDS 15.5.6 was corrected on 2026-12-04: it now states that no earlier passing run of the four is recorded.')
    t = t.replace('and its 51-build count leaves no room for them.', 'and its 51-build count leaves no room for them. Corrected in HDS 15.5.6 on 2026-12-04.')
    t = t.replace('HDS:3968 says the cause is "not yet checked".', 'HDS:3968 said the cause was "not yet checked"; on 2026-12-04 HDS 15.5.6 was updated to name the missing `sb_allow_unmatched` call. The triage itself is still open.')
    t = t.replace('as "frames that were not acknowledged".', 'as "frames that were not acknowledged". Corrected in HDS 15.5.6 on 2026-12-04.')
    t = t.replace('Waveform helpers (not requested; listed for completeness)', 'Waveform helpers dcls_wave.svh and e2e_wave.svh')
    t = t.replace('(section 2)', '(section 8)').replace('(section 8.10)', '(section 4.10)')
    t = t.replace('(section 1.2, Reqs column)', '(section 7.1.2, Reqs column)')
    return t


sec = {}
sec['INV1.1'] = body(r'^### 1\.1 .+\n', 3)
sec['INV1.2'] = body(r'^### 1\.2 .+\n', 3)
sec['INV1.3'] = body(r'^### 1\.3 .+\n', 3)
sec['INV1.4'] = body(r'^### 1\.4 .+\n', 3)
inv2 = body(r'^## 2\. .+\n', 2)
# 2.1 -> 8.2, 2.2 -> 8.3, 2.3 -> 8.4
inv2 = re.sub(r'^### 2\.(\d) (.+)$', lambda m: '### 8.%d %s' % (int(m.group(1)) + 1, m.group(2)), inv2, flags=re.M)
sec['INV2'] = inv2
sec['INV3'] = body(r'^## 3\. .+\n', 2)
sec['INV4.1'] = body(r'^### 4\.1 .+\n', 3)
sec['INV4.2'] = body(r'^### 4\.2 .+\n', 3)
sec['INV4.3'] = body(r'^### 4\.3 .+\n', 3)
sec['INV5Q'] = renum(body(r'^## 5\. .+\n', 2), '5', '7.3', 4)
sec['INV6'] = renum(body(r'^## 6\. .+\n', 2), '6', '7.4', 4)
sec['INV7'] = renum(body(r'^## 7\. .+\n', 2), '7', '9', 3)
sec['INV8'] = renum(body(r'^## 8\. .+\n', 2), '8', '4', 3)
sec['INV9'] = body(r'^## 9\. .+\n', 2)
for k, v in sec.items():
    T = T.replace('@@%s@@' % k, fixrefs(v))
assert '@@' not in T, re.findall(r'@@\w+[\d.]*\w*@@', T)
T = re.sub(r'\n{3,}', '\n\n', T)
open(OUT, 'w', encoding='utf-8', newline='\n').write(T)
heads = re.findall(r'^(#{2,4}) (.+)$', T, re.M)
print('written', OUT, len(T.splitlines()), 'lines')
for h, t in heads:
    print(h, t)

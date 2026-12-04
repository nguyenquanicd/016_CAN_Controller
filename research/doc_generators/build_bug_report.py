import csv, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bug_narrative as N

HERE = os.path.dirname(os.path.abspath(__file__))
INV = open(os.path.join(HERE, 'bug_inventory.md'), encoding='utf-8').read()
IP = os.path.normpath(os.path.join(HERE, '..', '..')).replace(os.sep, '/')
CSVF = IP + '/spec/figures/bug_report/bug_fix_data.csv'
OUT = IP + '/spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md'


def section(text, start_pat, end_pat):
    a = re.search(start_pat, text, re.M).end()
    m = re.search(end_pat, text[a:], re.M)
    return text[a:a + m.start()] if m else text[a:]


def clean(t):
    t = t.replace("compiler's classification", "report's classification").replace('the compiler', 'this report')
    t = t.replace('*assessed*', '*assessed*')
    return t.strip('\n')


rows = list(csv.DictReader(open(CSVF, encoding='utf-8')))
ids = [r['bug_id'] for r in rows]
E3 = ['RV-002', 'RV-004', 'RV-008', 'RV-011', 'tx_pause', 'R6', 'R10', 'F4(11-11)', 'DEC-129a', 'TBD-043b', 'TBD-057',
      'TBD-072', 'F-8(BK)', 'dom_stk', 'ELAB-395']
E2 = ['F1(11-11)', 'F5(11-11)', 'TBD-041', 'TBD-044', 'F-16(BK)', 'TBD-076'] + \
     [r['bug_id'].split('/')[0] for r in rows if r['phase'] == 'P8']
E0p = {'P1', 'P3'}
E0x = ['F2(11-11)']


def match(lst, bid):
    return any(bid.startswith(x) for x in lst)


lev = {}
for r in rows:
    b = r['bug_id']
    if match(E3, b):
        lev[b] = 'E3'
    elif match(E2, b):
        lev[b] = 'E2'
    elif r['phase'] in E0p or match(E0x, b):
        lev[b] = 'E0'
    else:
        lev[b] = 'E1'
cnt = {k: sum(1 for v in lev.values() if v == k) for k in ('E3', 'E2', 'E1', 'E0')}
assert sum(cnt.values()) == len(rows) == 101, cnt
names = {'E3': 'E3 - mutation / fix undone', 'E2': 'E2 - before / after measurement',
         'E1': 'E1 - first-run failure only', 'E0': 'E0 - static checks only on the fix day'}
tab = ['| Evidence level (section 2.3) | Bugs | Share | Bug IDs |', '|---|---|---|---|']
for k in ('E3', 'E2', 'E1', 'E0'):
    lst = [b.split('/')[0] for b in ids if lev[b] == k]
    tab.append('| %s | %d | %.0f %% | %s |' % (names[k], cnt[k], 100.0 * cnt[k] / 101, ', '.join(lst)))
tab.append('')
tab.append('The level is assigned from the "Guard; old-RTL evidence" column of the phase tables. All P8 fixes are E2 because the BK review accepted a fix only with a test that fails on the RTL before the fix and passes after (BR:73). TBD-072 is E3 ("fails without the fix", OH:1462).')
evid = '\n'.join(tab)


def subst(t):
    t = t.replace('@@EVIDENCE_TABLE@@', evid).replace('@@E32@@', str(cnt['E3'] + cnt['E2']))
    t = t.replace('@@E1@@', str(cnt['E1'])).replace('@@E0@@', str(cnt['E0'])).replace('@@E10@@', str(cnt['E1'] + cnt['E0']))
    # phases occupy sections 4..15; renumber the tail (written as 15..17) to 16..18
    for a, b in (('17', '18'), ('16', '17'), ('15', '16')):
        t = re.sub(r'(## )%s\. ' % a, r'\g<1>%s. ' % b, t)
        t = re.sub(r'(section )%s\b' % a, r'\g<1>%s' % b, t)
    return t


out = [subst(N.HEAD)]
out.append(clean(section(INV, r'^## 2\. Phases \(chronological\)\n', r'^## 3\.')))
out.append(subst(N.PHASE_TABLE_INTRO))
out.append('### 3.1 Statistics per phase\n')
out.append(clean(section(INV, r'^## 5\. Per-phase statistics\n', r'^## 6\.')))
out.append(subst(N.FIG_MOD))
titles = re.findall(r'^### (P\d+)\. (.+)$', INV, re.M)
for i, (p, title) in enumerate(titles):
    body = section(INV, r'^### %s\. .+\n' % p, r'^### P\d+\.|^## 4\.')
    out.append('## %d. Phase %s - %s\n' % (4 + i, p, title))
    out.append(subst(N.PHASE[p]).strip('\n'))
    if p == 'P11':
        body = ''
    if '|---' in body:
        out.append('\n**Bug table.**\n')
    out.append(clean(body))
    out.append('')
out.append(subst(N.TAIL))
out.append('## Appendix A - DEC and TBD rows that are not RTL bug fixes\n')
out.append(clean(section(INV, r'^## 4\. DEC and TBD rows that are not RTL bug fixes\n', r'^## 5\.')))
out.append('\n## Appendix B - Sources and citation keys\n')
out.append(clean(section(INV, r'^## 0\. Sources and citation keys\n', r'^## 1\.')))
out.append(subst(N.APPX))
txt = '\n'.join(out)
txt = re.sub(r'\n{3,}', '\n\n', txt)
open(OUT, 'w', encoding='utf-8', newline='\n').write(txt)
print('written', OUT, len(txt.splitlines()), 'lines', cnt)

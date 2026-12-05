#!/usr/bin/env python3
"""Build the two bug documents of the CAN FD controller from the same inputs.

  spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md      bug findings: symptom, analysis, basis (standard clause or inference),
                                                   and the verification of every fix (which test, result, status)
  spec/VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md  confirmation of every bug (who decided, how strongly reproduced)
                                                   and the fix (what was changed, where, when)

Inputs (edit these, never the generated md):
  bug_inventory.md                     facts per bug with citations (phase tables P1..P13)
  bug_narrative.py                     authored text per phase (context, how found, root-cause analysis)
  bug_basis.csv                        ISO clauses stated by the cited sources (written by extract_bug_basis.py)
  tests_inventory.md                   test descriptions and unit regression row names (results of 2026-12-03, DV snapshot)
  tests_results_20261205.md            results used here: system suite and reference-node tests of 2026-12-05 after
                                       DEC-176 (59 builds), unit regression of 2026-12-04 after DEC-174 (RD below)
  spec/VLSIT_CAN_FD_CONTROLLER_HDS.md  TEST rows (TEST-nnn and SYS-C-nn to testbench names)
  spec/figures/bug_report/bug_fix_data.csv  phase, fix date, module, category per bug (chart data)

Standard library only. Run: python research/doc_generators/build_bug_reports.py
"""
import csv
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.normpath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
import bug_narrative as N  # noqa: E402
from bug_rows import read_rows  # noqa: E402

INV_P = os.path.join(HERE, 'bug_inventory.md')
INV = open(INV_P, encoding='utf-8').read()
TINV = open(os.path.join(HERE, 'tests_inventory.md'), encoding='utf-8').read()
RD = '2026-12-05'   # date of the results in TRES
TRES = open(os.path.join(HERE, 'tests_results_20261205.md'), encoding='utf-8').read()
HDS = open(os.path.join(IP, 'spec', 'VLSIT_CAN_FD_CONTROLLER_HDS.md'), encoding='utf-8').read().replace('\r\n', '\n')
CSVF = os.path.join(IP, 'spec', 'figures', 'bug_report', 'bug_fix_data.csv')
OUT1 = os.path.join(IP, 'spec', 'VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md')
OUT2 = os.path.join(IP, 'spec', 'VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md')
F1 = 'VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md'
F2 = 'VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md'

ROWS = read_rows(INV_P)
CSVR = list(csv.DictReader(open(CSVF, encoding='utf-8')))
assert len(ROWS) == len(CSVR) == 102
for r, c in zip(ROWS, CSVR):
    assert r['phase'] == c['phase'], (r['id'], c['bug_id'])
    r['csv_id'] = c['bug_id']
    r['cat'] = c['category']
    r['date_fixed'] = c['date_fixed']
    r['mods'] = c['module'].replace(';', ', ')
BASIS = {b['bug_id']: b for b in csv.DictReader(open(os.path.join(HERE, 'bug_basis.csv'), encoding='utf-8'))}
assert all(r['id'] in BASIS for r in ROWS), 'bug_basis.csv is stale: run extract_bug_basis.py'


def section(text, start_pat, end_pat):
    a = re.search(start_pat, text, re.M).end()
    m = re.search(end_pat, text[a:], re.M)
    return text[a:a + m.start()] if m else text[a:]


def clean(t):
    return t.replace("compiler's classification", "report's classification").replace('the compiler', 'this report').strip('\n')


def cell(t):
    return t.replace('|', '\\|').replace('\n', ' ').strip()


def short(r):
    return r['id'].split(' / ')[0]


# ---------------------------------------------------------------- evidence level (same rule as the former report)
E3 = ['RV-002', 'RV-004', 'RV-008', 'RV-011', 'tx_pause', 'R6', 'R10', 'F4(11-11)', 'DEC-129a', 'TBD-043b', 'TBD-057',
      'TBD-072', 'F-8(BK)', 'dom_stk', 'ELAB-395', 'TBD-077']
E2 = ['F1(11-11)', 'F5(11-11)', 'TBD-041', 'TBD-044', 'F-16(BK)', 'TBD-076']
for r in ROWS:
    b = r['csv_id']
    if any(b.startswith(x) for x in E3):
        r['ev'] = 'E3'
    elif any(b.startswith(x) for x in E2) or r['phase'] == 'P8':
        r['ev'] = 'E2'
    elif r['phase'] in ('P1', 'P3') or b.startswith('F2(11-11)'):
        r['ev'] = 'E0'
    else:
        r['ev'] = 'E1'
EVCNT = {k: sum(1 for r in ROWS if r['ev'] == k) for k in ('E3', 'E2', 'E1', 'E0')}
assert EVCNT == {'E3': 16, 'E2': 18, 'E1': 54, 'E0': 14}, EVCNT

# ---------------------------------------------------------------- basis of each finding
for r in ROWS:
    b = BASIS[r['id']]
    cl = b['iso_clauses'].replace('; ', ', ')
    if 'not an ISO violation' in r['sev']:
        r['basis_kind'] = 'HDS requirement'
        r['basis'] = ('**HDS requirement** (source states: not an ISO violation; the cited line names ISO %s as context)' % cl
                      if cl else '**HDS requirement** (source states: not an ISO violation)')
    elif cl:
        r['basis_kind'] = 'Standard, clause stated'
        r['basis'] = '**Standard**: ISO 11898-1:2024 %s (stated at %s)' % (
            cl, '; '.join(dict.fromkeys(loc for x in b['stated_at'].split('; ')
                                         for loc in x.split(' (', 1)[1].rstrip(')').split(', '))))
    elif r['cat'] == 'protocol violation':
        r['basis_kind'] = 'Standard, no clause in the records'
        r['basis'] = '**Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*)'
    else:
        r['basis_kind'] = 'Inference'
        r['basis'] = '**Inference** from the HDS behavior and design intent (%s); no standard clause applies' % r['cat']
BKCNT = {}
for r in ROWS:
    BKCNT[r['basis_kind']] = BKCNT.get(r['basis_kind'], 0) + 1

# ---------------------------------------------------------------- test results of RD (tests_results_20261205.md)
RES = {}   # tb name -> list of (config, status)
for m in re.finditer(r'^\| (tb_sys_\w+) \| ([^|]+) \| (pass|simulation_failed) \| ', TRES, re.M):
    RES.setdefault(m.group(1), []).append((m.group(2).strip(), 'PASS' if m.group(3) == 'pass' else 'FAIL'))
assert 'tb_sys_bfm' in RES and 'tb_sys_bfm5' in RES, 'reference-node results missing in tests_results_20261205.md'
unit_sec = section(TINV, r'^### 4\.1 ', r'^### 4\.2 ')
for m in re.finditer(r'^\| [\d-]+ \| [\w/]+ \| (tb_\w+) \|', unit_sec, re.M):
    RES.setdefault(m.group(1), [('unit regression', 'PASS')])
assert sum(len(v) for k, v in RES.items() if k.startswith('tb_sys_') and k not in ('tb_sys_bfm', 'tb_sys_bfm5')) == 59
assert 'REGRESSION PASS: 51 of 51 passed' in TRES
TBFILES = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(IP, 'verification', '**', 'tb_*.sv'),
                                                                         recursive=True)
           if os.sep + 'sim' + os.sep not in p}

TESTMAP, SYSCMAP = {}, {}
for m in re.finditer(r'^\| (TEST-\d+) \| [^|]* \| ([^|]*)\|', HDS, re.M):
    tbs = re.findall(r'\b(tb_[a-z0-9_]+)', m.group(2))
    TESTMAP[m.group(1)] = list(dict.fromkeys(tbs))
    for s in re.finditer(r'SYS-C-(\d+)[a-z]?\b[^`]{0,80}?`[^`]*?(tb_[a-z0-9_]+)', m.group(2)):
        SYSCMAP.setdefault('SYS-C-' + s.group(1), s.group(2))


def tests_of(r):
    text = r['guard'] + ' ' + r['rootfix']
    tbs = []
    for m in re.finditer(r'\b(tb_[a-z0-9_]+)\b|\b(TEST-\d+)\b|\b(SYS-C-\d+)\b', text):
        if m.group(1):
            tbs.append(m.group(1))
        elif m.group(2):
            tbs += TESTMAP.get(m.group(2), [])
        else:
            if m.group(3) in SYSCMAP:
                tbs.append(SYSCMAP[m.group(3)])
    # tb_sys_lbkfd(5) style and tb_sys_bfm/bfm5 style shorthand
    for m in re.finditer(r'\b(tb_[a-z0-9_]+)/([a-z0-9_]+)\b', text):
        stem = m.group(1).rsplit('_', 1)[0]
        tbs.append(stem + '_' + m.group(2))
    for name, tb in UNITNAME.items():
        if re.search(r'(?<![\w/])%s(?![\w/])' % re.escape(name), text):
            tbs.append(tb)
    tbs += GUARD_EXTRA.get(short(r), ([], ''))[0]
    return list(dict.fromkeys(t for t in tbs if not t.endswith('_')))


# regression row names of the unit regression (tests inventory 4.1) -> testbench
UNITNAME = {}
for m in re.finditer(r'^\| \d+ \| (\w+) \| (tb_\w+) \|', section(TINV, r'^### 4\.1 ', r'^### 4\.2 '), re.M):
    UNITNAME[m.group(1)] = m.group(2)
# guard tests that a row names only indirectly; each entry gives the record that names the test
GUARD_EXTRA = {'TBD-043 b': (['tb_sys_fdrep'], 'DEC-131 (OH:1431) names `tb_sys_fdrep` as the reproducer of TBD-043')}
STATIC = re.compile(r'slang|lint|check_top_equiv|dead_reg_check|rule check|vlsit_rtl_check|elaboration|Design Compiler',
                    re.I)


def result_of(tb):
    if tb in RES:
        v = RES[tb]
        n_f = sum(1 for _, s in v if s == 'FAIL')
        if n_f == 0:
            return 'PASS', 'PASS' if len(v) == 1 else 'PASS (%d builds)' % len(v)
        if n_f == len(v):
            return 'FAIL', 'FAIL' if len(v) == 1 else 'FAIL (%d builds)' % len(v)
        return 'MIXED', ', '.join('%s %s' % (c, s) for c, s in v)
    if tb in TBFILES:
        return 'NOTRUN', 'not run ' + RD
    return 'MISSING', 'no such testbench in OPEN'


ST_ORDER = ['VERIFIED', 'PASS-E1', 'PASS-E0', 'PARTLY', 'NOT CONFIRMED', 'NOT RE-RUN', 'STATIC', 'NO TEST']
ST_TEXT = {
    'VERIFIED': '**FIXED - verified**',
    'PASS-E1': '**FIXED - test passes** (old-RTL failure shown on the first run only)',
    'PASS-E0': '**FIXED - test passes** (test never shown to detect this bug)',
    'PARTLY': '**PARTLY** - passes in one test, fails in another',
    'NOT CONFIRMED': '**NOT CONFIRMED** - guard test fails',
    'NOT RE-RUN': '**NOT RE-RUN** - guard test not run on ' + RD,
    'STATIC': '**NO SIMULATION TEST** - static check only',
    'NO TEST': '**NO TEST** named in the records',
}
prev = None
for r in ROWS:
    tbs = tests_of(r)
    g = r['guard'].strip()
    m = re.match(r'same as ([A-Za-z0-9-]+)', g)
    if not tbs and m:
        src = [x for x in ROWS if short(x).startswith(m.group(1))]
        tbs = src[0]['tbs'] if src else []
        r['inherit'] = 'same as %s' % m.group(1)
    elif not tbs and g.startswith('as above') and prev is not None and prev['phase'] == r['phase']:
        tbs = prev['tbs']
        r['inherit'] = 'as above (%s)' % short(prev)
    r['tbs'] = tbs
    prev = r
    res = [(tb,) + result_of(tb) for tb in tbs]
    r['tests'] = res
    ran = [x for x in res if x[1] in ('PASS', 'FAIL', 'MIXED')]
    p = [x for x in ran if x[1] == 'PASS']
    f = [x for x in ran if x[1] in ('FAIL', 'MIXED')]
    if not tbs:
        st = 'STATIC' if STATIC.search(r['guard']) else 'NO TEST'
    elif not ran:
        st = 'NOT RE-RUN'
    elif f and p:
        st = 'PARTLY'
    elif f:
        st = 'NOT CONFIRMED'
    elif r['ev'] in ('E3', 'E2'):
        st = 'VERIFIED'
    elif r['ev'] == 'E1':
        st = 'PASS-E1'
    else:
        st = 'PASS-E0'
    r['status'] = st
STCNT = {k: sum(1 for r in ROWS if r['status'] == k) for k in ST_ORDER}

# ---------------------------------------------------------------- confirmation and fix record
PHASE_DEC = {'P2': 'ISO review 2026-11-11, disposition in RV Appendix E (RV:578-585)', 'P7': 'OPEN DEC-171',
             'P8': 'BK DEC-163 (BH:5798)', 'P12': 'OPEN DEC-173', 'P13': 'OPEN DEC-174'}
WHERE = {
    'P1': 'common_rtl/012_CAN_Controller (before the move of 2026-11-16)',
    'P2': 'common_rtl/012_CAN_Controller', 'P3': 'common_rtl/012_CAN_Controller',
    'P4': 'common_rtl/012_CAN_Controller', 'P5': 'OPEN copy', 'P6': 'OPEN copy', 'P7': 'OPEN copy',
    'P8': 'BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff',
    'P9': 'BK commit 337aa8c, merged into OPEN by bb84fff',
    'P10': 'BK commit 337aa8c, merged into OPEN by bb84fff',
    'P12': 'OPEN commit 2424964',
    'P13': 'OPEN copy, `rtl/m_canfd_btl.sv` (DEC-174)',
}
for r in ROWS:
    ids = r['id'] + ' ' + r['csv_id'].replace('BK-DEC', 'BK DEC').replace('DEC-163(OPEN)', 'OPEN DEC-163')
    m = re.search(r'(BK DEC-\d+|OPEN DEC-\d+)', ids)
    if m:
        dec = m.group(1)
        if dec == 'BK DEC-163':
            dec += ' (BH:5798)'
    else:
        m = re.search(r'\bDEC-\d+', r['id']) or re.search(r'\bDEC-\d+', r['csv_id'])
        dec = 'OPEN ' + m.group(0) if m else PHASE_DEC.get(r['phase'], 'record of the phase')
    note = ''
    if 'Suspected' in r['sev']:
        note = '; the review rated it "Suspected" (RV:422); the fix was decided without a reproduction'
    if 'if confirmed' in r['sev']:
        note = '; the review rated it "high if confirmed" (BR:36); confirmed by the designer\'s order to fix per ISO'
    if dec.startswith('BK'):
        note += '; no DEC row in the OPEN HDS'
    r['confirmed_by'] = dec + note
    r['repro'] = {'E3': 'Yes - guard test fails with the fix removed', 'E2': 'Yes - measured before and after',
                  'E1': 'Yes - the new test failed before the fix', 'E0': 'No - confirmed by code reading only'}[r['ev']]
    r['where'] = WHERE.get(r['phase'], '-')


# ---------------------------------------------------------------- common pieces
def head(title, doc, companion, status):
    return '\n'.join([
        '# VLSIT CAN FD Controller - %s' % title, '',
        '| Item | Value |', '|---|---|',
        '| Document | `spec/%s` |' % doc,
        '| IP | VLSIT CAN FD controller (`VLSIT_OPEN_IP_CORE/016_CAN_Controller`) |',
        '| RTL baseline | Commit `2424964` (2026-12-04): merge `bb84fff` of the VLSIT_BK protocol fixes plus DEC-173 |',
        '| Period covered | 2026-11-09 (first RTL review) to 2026-12-04 (DEC-174) |',
        '| Date | 2026-12-05 |',
        '| Companion documents | `spec/%s`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (design specification, DEC and TBD tables), '
        '`spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` (verification environment and test status) |' % companion,
        '| Status | %s |' % status, ''])


HEAD_TXT = N.HEAD
SCOPE_21 = section(HEAD_TXT, r'^### 2\.1 .+\n', r'^### 2\.2 ')
SCOPE_22 = section(HEAD_TXT, r'^### 2\.2 .+\n', r'^### 2\.3 ')
EVID_23 = section(HEAD_TXT, r'^### 2\.3 .+\n', r'^## 3\. ')
TIMELINE = clean(section(INV, r'^## 2\. Phases \(chronological\)\n', r'^## 3\.'))
STATS = clean(section(INV, r'^## 5\. Per-phase statistics\n', r'^## 6\.'))
CITEKEYS = clean(section(INV, r'^## 0\. Sources and citation keys\n', r'^## 1\.'))
NONBUG = clean(section(INV, r'^## 4\. DEC and TBD rows that are not RTL bug fixes\n', r'^## 5\.'))
TITLES = re.findall(r'^### (P\d+)\. (.+)$', INV, re.M)
CROSS = section(N.TAIL, r'^## 15\. .+\n', r'^## 16\. ')
OPEN_ITEMS = section(N.TAIL, r'^## 17\. .+\n', r'\Z')
FIGNOTE = section(N.FIG_MOD, r'\*\*Reading of the timeline\.\*\*\n', r'\Z')


def drop_col(table, col_idx):
    out = []
    for line in table.strip('\n').split('\n'):
        if line.startswith('|'):
            c = re.split(r'(?<!\\)\|', line.strip())[1:-1]
            del c[col_idx]
            out.append('|' + '|'.join(c) + '|')
        else:
            out.append(line)
    return '\n'.join(out)


def keep_col(table, idx):
    out = []
    for line in table.strip('\n').split('\n'):
        if line.startswith('|'):
            c = re.split(r'(?<!\\)\|', line.strip())[1:-1]
            out.append('|' + '|'.join(c[i] for i in idx) + '|')
    return '\n'.join(out)


def phase_rows(p):
    return [r for r in ROWS if r['phase'] == p]


def tests_cell(r):
    if not r['tests']:
        return '-'
    pre = ''
    if r.get('inherit'):
        pre = '(%s) ' % r['inherit']
    if short(r) in GUARD_EXTRA:
        pre = '(%s) ' % GUARD_EXTRA[short(r)][1]
    return pre + '<br>'.join('`%s`: %s' % (tb, txt) for tb, _, txt in r['tests'])


# ================================================================ FILE 1: findings + verification
o = [head('RTL Bug Report (findings and verification)', F1, F2,
          'Draft for the designer\'s review. Every fact is taken from a project record and carries a citation key '
          '(Appendix A); test results are those of the regression of %s after DEC-176 (`tests_results_20261205.md`)' % RD)]
o.append('''This document states, for each of the 102 RTL bugs, what was observed, the analysis of the cause and the basis of
the finding (a clause of ISO 11898-1:2024 named by the record, the HDS, or an inference), and, after the fix, which
test checks it and whether that test passed. The confirmation of each bug and the fix itself (what was changed, where
and when) are in the companion document `%s`.

## 1. Summary

- **102 distinct RTL bugs** found between 2026-11-09 and 2026-12-04 in thirteen phases (P1 to P13).
- **Basis of the finding** (section 2.3): %d cite a clause of ISO 11898-1:2024 in the record; %d are protocol violations
  whose record names no clause; %d rests on an HDS requirement that is not an ISO rule; %d are inferences from the HDS
  behavior and design intent (robustness, data loss, safety, cosmetic).
- **Verification after the fix** (section 16), using the results of 2026-12-05 (after DEC-176):

| Status | Bugs |
|---|---|
%s

- All 59 system builds pass on 2026-12-05. On 2026-12-04, 18 of the then 62 builds failed; the triage of 2026-12-04
  (TR) traced 17 of them to testbench or test faults and `tb_sys_txcd` to the RTL defect TBD-077 (P13, fixed by
  DEC-174) plus two faults of the test. The testbench and test changes of TR section 3 (DEC-176) removed the three
  debug copies from the list and corrected the other 15; no RTL was changed for them.
- Before 2026-12-03 every system result was DUT-to-DUT only (OH:3615, OH:1472): a defect shared by the transmitter and
  the receiver of the DUT passes such a test.
''' % (F2, BKCNT.get('Standard, clause stated', 0), BKCNT.get('Standard, no clause in the records', 0),
       BKCNT.get('HDS requirement', 0), BKCNT.get('Inference', 0),
       '\n'.join('| %s | %d |' % (ST_TEXT[k], STCNT[k]) for k in ST_ORDER)))
o.append('![Figure 1 - RTL bugs per phase and category](figures/bug_report/bug_phase_category.svg)\n\n'
         '*Figure 1 - RTL bugs found per phase, stacked by category.*\n')
o.append('## 2. Scope, sources and method\n\n### 2.1 Two copies of the IP and their merge\n' + SCOPE_21.strip('\n') + '\n')
o.append('### 2.2 Counting and classification rules\n' + SCOPE_22.strip('\n') + '\n')
o.append('''### 2.3 Basis of a finding

| Basis | Meaning |
|---|---|
| **Standard**: ISO 11898-1:2024 clause | A cited record (OPEN HDS, review, BK HDS or BK review) names the clause next to the finding. The clause numbers were extracted from the cited lines by `research/doc_generators/extract_bug_basis.py`; the location is given as a citation key |
| **Standard, clause not cited** | The bug violates a protocol rule (category "protocol violation"), but no record names the clause. The classification is the report's assessment |
| **HDS requirement** | The record states that the behavior is not an ISO violation but contradicts a requirement of the HDS |
| **Inference** | Robustness, data-loss, safety or cosmetic defects: the expected behavior follows from the HDS and the design intent; no standard clause applies |

The standard itself was not re-read for this report: a clause is listed only where a record names it.

### 2.4 Evidence levels

''' + EVID_23.strip('\n') + '''

### 2.5 Verification status after the fix

The guard tests of a bug are the testbenches named in the "Guard; old-RTL evidence" and "Root cause -> fix" columns of
the record, with TEST-nnn and SYS-C-nn resolved through the TEST table of the HDS and unit regression names (for example
`irq_event_map`) resolved to their testbench. A record that says "same as X" or "as above" takes the tests of that row. Each is looked up in the results of
2026-12-05 after DEC-176 (`tests_results_20261205.md`): the system suite (59 builds), `tb_sys_bfm` and `tb_sys_bfm5`,
and the 44 testbench rows of the unit regression of 2026-12-04 (51 of 51 rows pass; the RTL has not changed since).

| Status | Rule |
|---|---|
''' + '\n'.join('| %s | %s |' % (ST_TEXT[k], v) for k, v in [
    ('VERIFIED', 'Every guard test that ran on 2026-12-05 passed, and the record shows that a guard test fails on the old RTL (E3 or E2)'),
    ('PASS-E1', 'Every guard test that ran passed; the only old-RTL evidence is that the new test failed on its first run (E1)'),
    ('PASS-E0', 'Every guard test that ran passed; the fix was made after code reading and no test was shown to detect the bug (E0)'),
    ('PARTLY', 'At least one guard test passed and at least one failed on 2026-12-05'),
    ('NOT CONFIRMED', 'Every guard test that ran failed on 2026-12-05 (the failure is untriaged; it may be unrelated to this bug)'),
    ('NOT RE-RUN', 'The guard tests exist but were not part of the 2026-12-05 runs (for example `tb_sys_rand_big`)'),
    ('STATIC', 'The record names only a static check (lint, slang, equivalence or register-rule script) and no simulation test; whether that check was re-run on 2026-12-05 is not recorded'),
    ('NO TEST', 'The record names no guard test')]) + '\n')
o.append('## 3. Timeline of the findings\n\nSections 4 to 15 give, per phase, the context, how the bugs were found, the '
         'root-cause analysis and the findings table.\n\n' + TIMELINE + '\n\n### 3.1 Statistics per phase\n\n' + STATS + '\n')
o.append('![Figure 2 - RTL bugs per module](figures/bug_report/bug_module.svg)\n\n*Figure 2 - RTL bugs per module '
         '(a bug that spans two modules counts for both).*\n\n![Figure 3 - RTL bugs per detection method]'
         '(figures/bug_report/bug_detection.svg)\n\n*Figure 3 - RTL bugs per main detection method of the phase.*\n\n'
         '**Reading of the timeline.**\n' + FIGNOTE.strip('\n') + '\n')
for i, (p, title) in enumerate(TITLES):
    o.append('## %d. Phase %s - %s\n' % (4 + i, p, title))
    o.append(N.PHASE[p].strip('\n'))
    rows = phase_rows(p)
    if rows:
        o.append('\n**Findings.** Fix and confirmation: `%s` section %d. Verification: section 16.\n' % (F2, 3 + i))
        o.append('| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |')
        o.append('|---|---|---|---|---|---|---|')
        for r in rows:
            o.append('| %s | %s | %s | %s | %s | %s | %s |' % (
                cell(r['id']), cell(r['dates'].split('→')[0]), cell(r['mod']), cell(r['sev']), cell(r['symptom']),
                cell(r['cause'] or 'Not recorded separately; the symptom column states the defect'), r['basis']))
    o.append('')
o.append('## 16. Verification of the fixes\n')
o.append('One row per bug. "Result" is the result of each guard test on 2026-12-05; "Evidence" is the level of section '
         '2.4; "Status" follows the rule of section 2.5. The old-RTL evidence of each bug is the "Guard" column of the '
         'record, repeated in the last column.\n')
o.append('| ID | Phase | Guard tests and result on 2026-12-05 | Evidence | Status | Old-RTL evidence (record) |')
o.append('|---|---|---|---|---|---|')
for r in ROWS:
    o.append('| %s | %s | %s | %s | %s | %s |' % (cell(short(r)), r['phase'], tests_cell(r), r['ev'], ST_TEXT[r['status']],
                                             cell(r['guard'])))
fails = sorted({tb for r in ROWS for tb, k, _ in r['tests'] if k in ('FAIL', 'MIXED')})
notrun = sorted({tb for r in ROWS for tb, k, _ in r['tests'] if k == 'NOTRUN'})
missing = sorted({tb for r in ROWS for tb, k, _ in r['tests'] if k == 'MISSING'})
o.append('\n### 16.1 Guard tests that did not pass on 2026-12-05\n')
if not (fails + notrun + missing):
    o.append('None: every guard test named by the records passed (system and reference-node tests on %s, unit tests in the regression of 2026-12-04).' % RD)
else:
    o.append('| Test | Result | Bugs that it guards |')
    o.append('|---|---|---|')
for tb in fails + notrun + missing:
    k, txt = result_of(tb)
    o.append('| `%s` | %s | %s |' % (tb, txt, ', '.join(short(r) for r in ROWS if tb in [t[0] for t in r['tests']])))
o.append('''
The system-build failures of 2026-12-04 are analysed in the triage of 2026-12-04 (TR). The triage traced one failure,
the bus-monitor failure of `tb_sys_txcd`, to TBD-077 (P13), which DEC-174 fixed. The other failures were testbench or
test faults, not one of the bugs above; DEC-176 corrected them and all 59 builds pass on 2026-12-05.

### 16.2 Limits of this verification

1. The status is derived from the test names in the records and the results of the regression of 2026-12-05, run
   after DEC-176 (not for a single bug). No test was checked to exercise the exact scenario of each bug.
2. A PASS shows the current RTL passes the test; it shows detection of the bug only where the evidence level is E3 or E2.
3. Mutation runs of the BK fixes (P8 to P10) were made in the BK copy and were not repeated in OPEN after the merge (GO).
4. The bus monitor and the reference node (DEC-172) check the bus independently only in the tests run after
   2026-12-03; earlier passes of the same tests were DUT-to-DUT only.
''')
o.append('## 17. Cross-phase root-cause analysis\n\nThe measures taken against each class are in `%s` section 15.\n' % F2)
o.append(drop_col(CROSS, 3) + '\n')
o.append('## 18. Open findings at the date of this report\n\nFindings observed but not yet confirmed or rejected as RTL '
         'bugs; their disposition is tracked in `%s` section 16.\n' % F2)
o.append(keep_col(OPEN_ITEMS, [0, 1]).replace('@@E10@@', str(EVCNT['E1'] + EVCNT['E0'])) + '\n')
o.append('## Appendix A - Sources and citation keys\n\n' + CITEKEYS + '\n')
o.append('''## Appendix B - Reproduction

```
python research/doc_generators/extract_bug_basis.py     # ISO clauses stated by the cited records -> bug_basis.csv
python research/doc_generators/build_bug_reports.py     # this document and the fix report
python verification/env/tools/make_bug_charts.py        # figures in spec/figures/bug_report/
```
''')

# ================================================================ FILE 2: confirmation + fix
q = [head('RTL Bug Fix Report (confirmation and fixes)', F2, F1,
          'Draft for the designer\'s review. Every fact is taken from a project record and carries a citation key '
          '(Appendix B of `%s`); nothing was re-simulated for this report' % F1)]
dec_open = sum(1 for r in ROWS if r['confirmed_by'].startswith('OPEN'))
dec_bk = sum(1 for r in ROWS if r['confirmed_by'].startswith('BK'))
q.append('''This document states, for each of the 102 RTL bugs, whether it is confirmed as a bug, by which decision record
and how strongly it was reproduced, and how it was fixed. The symptom, the analysis, the basis in the standard and the
verification of each fix after the change are in `%s`.

## 1. Summary

- **102 bugs confirmed and fixed** between 2026-11-09 and 2026-12-04. Each one is named as an RTL defect by a
  decision record or review disposition, and the RTL was changed.
- **Confirmed by:** %d by a DEC row of the OPEN HDS, %d by a DEC row of the BK HDS only (no OPEN DEC row yet), %d by the
  disposition of the 2026-11-11 ISO review.
- **Reproduced before the fix:** %d by mutation or fix-undo (E3), %d by a before/after measurement (E2), %d by a new
  test that failed before the fix (E1); %d were confirmed by code reading only (E0).
- **Not confirmed as RTL bugs:** the 17 system-build failures of 2026-12-04 that the triage traced to testbench or test faults (corrected by DEC-176) and the DEC and TBD rows
  that the records classify as decisions, features or testbench defects (Appendix A).

![Figure 1 - Cumulative RTL bug fixes](figures/bug_report/bug_cumulative.svg)

*Figure 1 - Cumulative number of fixed RTL bugs over the fix date.*

## 2. Confirmation rule

| Field | Meaning |
|---|---|
| Confirmed | "Yes" when a record names the item as an RTL defect and the RTL was changed (section 2.2 of `%s`) |
| Confirmed by | The decision record: OPEN DEC-nnn (OPEN HDS), BK DEC-nnn (BK HDS), or the review disposition. Qualifiers of the record (for example "Suspected") are kept |
| Reproduced before fix | From the evidence level: E3 the guard test fails with the fix removed; E2 a measurement before and after; E1 the new test failed before the fix; E0 code reading only |
| Fix | The change named by the record (text after the arrow of the record) |
| Fixed on / where | Fix date of the record; the copy and commit that hold the fix. P8 to P10 were fixed in the BK copy and reached OPEN with the merge `bb84fff` on 2026-12-03 |
''' % (F1, dec_open, dec_bk, len(ROWS) - dec_open - dec_bk, EVCNT['E3'], EVCNT['E2'], EVCNT['E1'], EVCNT['E0'], F1))
for i, (p, title) in enumerate(TITLES):
    q.append('## %d. Phase %s - %s\n' % (3 + i, p, title))
    rows = phase_rows(p)
    if not rows:
        q.append(clean(N.PHASE[p]).strip('\n') + '\n')
        continue
    q.append('Findings and analysis: `%s` section %d. Verification after the fix: `%s` section 16.\n' % (F1, 4 + i, F1))
    q.append('| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |')
    q.append('|---|---|---|---|---|---|---|---|')
    for r in rows:
        fix = r['fix']
        if len(re.sub(r'\([^)]*\)', '', fix).strip()) < 40 and fix != r['rootfix']:
            fix = 'Was: %s. Now: %s' % ((r['cause'] or r['symptom']).rstrip('. '), fix)
        q.append('| %s | Yes | %s | %s | %s | %s | %s | %s |' % (
            cell(r['id']), cell(r['confirmed_by']), r['repro'], cell(fix), cell(r['mods']), r['date_fixed'], r['where']))
    q.append('')
q.append('## 15. Prevention measures per root-cause class\n')
q.append('The classes are analysed in `%s` section 17.\n' % F1)
q.append(keep_col(CROSS, [0, 1, 3]) + '\n')
q.append('## 16. Items not confirmed as RTL bugs\n\n### 16.1 Pending triage\n')
q.append(drop_col(OPEN_ITEMS, 1).replace('@@E10@@', str(EVCNT['E1'] + EVCNT['E0'])) + '\n')
q.append('''For the 18 failing builds the state is: observed, not confirmed, not rejected. All 18 fail with the same kinds
and numbers of FAIL lines on the RTL before DEC-173 (TC), so DEC-173 did not cause them; whether any of them is an RTL
defect is unknown until each build is triaged.

### 16.2 Records that are not RTL bugs

''' + NONBUG + '\n')
q.append('''## 17. Reproduction

```
python research/doc_generators/build_bug_reports.py
```

The fix dates of P8 to P10 are the dates in the BK copy. Fixes before 2026-11-16 were made at the earlier location
`common_rtl/012_CAN_Controller`; the commit of each single fix of P1 to P7 is not resolved in this report.
''')

for path, parts in ((OUT1, o), (OUT2, q)):
    txt = re.sub(r'\n{3,}', '\n\n', '\n'.join(parts))
    open(path, 'w', encoding='utf-8', newline='\n').write(txt)
    print('written', os.path.relpath(path, IP), len(txt.splitlines()), 'lines')
print('evidence', EVCNT)
print('basis', BKCNT)
print('status', STCNT)

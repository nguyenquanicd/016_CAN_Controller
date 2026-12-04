#!/usr/bin/env python3
"""Write bug_basis.csv: for every bug row of bug_inventory.md, the ISO 11898-1 clauses that the cited source lines
state, and where they are stated.

The citations in the symptom and root-cause columns of a row (OH:n, RV:n, BR:n, BH:n, ranges a-b; not the guard
column, whose citations describe tests) are opened and searched for a clause number that follows
the word "ISO" within 40 characters or a section sign that does not follow "HDS " ("HDS §10.8.3" is an HDS section) (for example "ISO 11898-1:2024 6.6.21.3.1", "ISO 6.6.7.5" or
"ISO 11898-1:2024 (REF-007) 6.6.7.3, 6.6.8"). The text of the row itself is searched the same way. When a cited line
lists several findings with markers such as "(F-11)", only the part of the line after the marker of this finding is
searched. A clause is reported only if it was found this way; nothing is guessed.

The source files are the OPEN HDS and review in this IP and two files of the VLSIT_BK copy. A missing file is
reported and its citations are skipped. Run once when the inventory changes; build_bug_reports.py reads the CSV.
Standard library only.
"""
import csv
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.normpath(os.path.join(HERE, '..', '..'))
BK = os.path.normpath(os.path.join(IP, '..', '..', 'VLSIT_BK', 'IP', '016_CAN_Controller'))
SRC = {
    'OH': os.path.join(IP, 'spec', 'VLSIT_CAN_FD_CONTROLLER_HDS.md'),
    'RV': os.path.join(IP, 'research', 'CAN_Controller_review_2026-11-14.md'),
    'BR': os.path.join(BK, 'review', 'rtl_iso_review_2026-11-30.md'),
    'BH': os.path.join(BK, 'spec', 'VLSIT_CAN_FD_CONTROLLER_HDS.md'),
}
OUT = os.path.join(HERE, 'bug_basis.csv')

sys.path.insert(0, HERE)
from bug_rows import read_rows  # noqa: E402

CL = r'(?:[5-9]|1[0-3])\.\d+(?:\.\d+){0,3}(?: ?[a-z]\))?'
CLAUSE = re.compile(r'(?:ISO(?: 11898-1(?::20\d\d)?)?|(?<!HDS )\u00a7)(?:\s*\([^)]*\))?[^0-9\n]{0,40}?\b('
                    + CL + r'(?:\s*(?:,|and|or|/)\s*' + CL + r')*)')
ONE = re.compile(r'(?:[5-9]|1[0-3])\.\d+(?:\.\d+){0,3}')
MARK = re.compile(r'\(((?:[A-Z]{1,3}-?\d+)(?:,\s*[A-Z]{1,3}-?\d+)*)\)')
CITE = re.compile(r'\b(OH|RV|BR|BH):(\d+)(?:-(\d+))?')


def clauses_in(text):
    for m in CLAUSE.finditer(text):
        for c in ONE.findall(m.group(1)):
            yield c


def segment(line, label):
    """The part of a line that belongs to one finding when the line lists several as (F-n) markers."""
    marks = list(MARK.finditer(line))
    hit = [m for m in marks if label in [x.strip() for x in m.group(1).split(',')]]
    if not hit:
        return line
    start = hit[0].start()
    nxt = [m.start() for m in marks if m.start() > start]
    return line[start:nxt[0] if nxt else len(line)]


def load(key):
    p = SRC[key]
    if not os.path.exists(p):
        print('missing source', key, p)
        return None
    return open(p, encoding='utf-8', errors='replace').read().replace('\r\n', '\n').split('\n')


def main():
    files = {k: load(k) for k in SRC}
    rows = read_rows(os.path.join(HERE, 'bug_inventory.md'))
    out = []
    for r in rows:
        label = r['id'].split()[0]
        # symptom and root cause only: citations in the guard column point to tests, not to the finding
        text = ' '.join([r['symptom'], r['rootfix'].split('**Later replaced**')[0]])
        found = {}
        for c in clauses_in(text):
            found.setdefault(c, set()).add('inventory row')
        for m in CITE.finditer(text):
            key, a = m.group(1), int(m.group(2))
            b = int(m.group(3)) if m.group(3) else a
            lines = files.get(key)
            if not lines:
                continue
            for n in range(a, min(b, a + 40) + 1):
                if 1 <= n <= len(lines):
                    for c in clauses_in(segment(lines[n - 1], label)):
                        found.setdefault(c, set()).add('%s:%d' % (key, n))
        clauses = sorted(found, key=lambda s: [int(x) for x in s.split('.')])
        out.append({'bug_id': r['id'], 'iso_clauses': '; '.join(clauses),
                    'stated_at': '; '.join('%s (%s)' % (c, ', '.join(sorted(found[c]))) for c in clauses)})
    with open(OUT, 'w', encoding='utf-8', newline='') as f:
        w = csv.DictWriter(f, fieldnames=['bug_id', 'iso_clauses', 'stated_at'])
        w.writeheader()
        w.writerows(out)
    n = sum(1 for o in out if o['iso_clauses'])
    print('written %s: %d rows, %d with a stated ISO clause' % (OUT, len(out), n))


if __name__ == '__main__':
    main()

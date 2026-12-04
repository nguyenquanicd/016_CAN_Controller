"""Read the per-phase bug tables of bug_inventory.md into one record per bug (shared by the generators)."""
import re


def split_cells(line):
    cells = re.split(r'(?<!\\)\|', line.strip())[1:-1]
    return [c.strip() for c in cells]


def read_rows(path):
    text = open(path, encoding='utf-8').read()
    sec = text[text.index('## 3. Bug tables per phase'):text.index('## 4. DEC and TBD rows')]
    rows = []
    phase = None
    for line in sec.split('\n'):
        m = re.match(r'^### (P\d+)\. ', line)
        if m:
            phase = m.group(1)
            continue
        if not line.startswith('| ') or line.startswith('| ID ') or line.startswith('|---'):
            continue
        c = split_cells(line)
        if len(c) != 7:
            raise ValueError('bad row: ' + line[:80])
        rf = c[5]
        # the record writes "cause → fix"; an unspaced arrow is part of a name (DLC→DATA). With more than one spaced
        # arrow the split is ambiguous (S-1: "Last EOF bit → SUSP directly → EOF → INTERM → SUSP"), so both fields
        # keep the whole text.
        n = rf.count(' → ')
        if n == 1:
            cause, fix = rf.split(' → ', 1)
        elif n > 1:
            cause, fix = rf, rf
        elif rf.startswith('→ '):
            cause, fix = '', rf[2:]
        else:
            cause, fix = rf, ''
        rows.append(dict(phase=phase, id=c[0], dates=c[1], mod=c[2], sev=c[3], symptom=c[4], rootfix=rf,
                         cause=cause.strip(), fix=fix.strip(), guard=c[6]))
    return rows


def phase_info(path):
    """Title and source paragraph of each phase section."""
    text = open(path, encoding='utf-8').read()
    sec = text[text.index('## 3. Bug tables per phase'):text.index('## 4. DEC and TBD rows')]
    info = {}
    for m in re.finditer(r'^### (P\d+)\. (.+)\n(.*?)(?=^### P\d+\. |\Z)', sec, re.M | re.S):
        body = m.group(3)
        pre = body.split('\n| ID ')[0].strip()
        post = ''
        if '| ID ' in body:
            tail = body.split('| ID ', 1)[1].split('\n')
            post = '\n'.join(l for l in tail if not l.startswith('|')).strip()
        info[m.group(1)] = dict(title=m.group(2).strip(), pre=pre, post=post)
    return info

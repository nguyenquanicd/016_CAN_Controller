"""BUG-123 (Update document, option A): the HDS must not promise a bit-timing mirror for SM-06.
PASS when REQ-SAFE-007, the parameter row, the SM-06 row and FM-02 describe only the error-counter mirror.
Usage: python check_sm06_hds.py <HDS path>"""
import re
import sys

t = open(sys.argv[1], encoding='utf-8').read()
bad = []
for key in ('| REQ-SAFE-007 |', '| PARA_CANFD_SAF_CNT_EN |', '| SM-06 |'):
    row = [l for l in t.splitlines() if l.startswith(key)][0]
    if re.search(r'bit-timing and error-counter|bit-timing/error-counter|bit-timing state with mirror', row):
        bad.append(key)
fm02 = [l for l in t.splitlines() if l.startswith('| FM-02 |')][0]
if 'SM-06' in fm02:
    bad.append('| FM-02 |')
if bad:
    print('FAIL BUG-123 the HDS still names a bit-timing mirror in %s' % bad)
    sys.exit(1)
print('PASS BUG-123 REQ-SAFE-007, SM-06, the parameter row and FM-02 name only the error-counter mirror')

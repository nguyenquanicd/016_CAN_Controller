"""BUG-124 structural check: the m_canfd_btl header must not name a minimum time-quantum event
(DEC-104 removed it, REQ-BTL-012). Exit 1 (FAIL) when the stale text is present, 0 (PASS) otherwise.
Usage: python check_btl_header.py <path to rtl/m_canfd_btl.sv>"""
import re
import sys

text = open(sys.argv[1], encoding='utf-8').read()
header = text.split('*/', 1)[0]
hits = [l.strip() for l in header.splitlines() if re.search(r'minimum[- ]tq|min(imum)?[ _-]?tq', l, re.I)]
ports = re.findall(r'\bo_min_tq\w*', text)
if hits or ports:
    print('FAIL BUG-124 stale minimum-tq text in the header: %s; ports: %s' % (hits, ports))
    sys.exit(1)
print('PASS BUG-124 the header names no minimum-tq event and the module has no such port')

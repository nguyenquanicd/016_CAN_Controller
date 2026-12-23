"""BUG-123 structural check against REQ-SAFE-007 ('the bit-timing and error-counter mirror registers shall be
compared with the primary state every CAN clock'). PASS needs, in the RTL, a mirror of the bit-timing state of
m_canfd_btl (a register named *_mirror or *_m in m_canfd_btl.sv, or a bit-timing mirror compare reaching cnt_cmp)
in addition to the TEC/REC mirror of m_canfd_eml. Exit 1 (FAIL) when only the counter mirror exists.
If the engineer decides to correct the requirement text instead (decision of the fix plan), this check is
retired and replaced by a check of the HDS wording.
Usage: python check_sm06_bit_timing.py <rtl folder>"""
import os
import re
import sys

rtl = sys.argv[1]
btl = open(os.path.join(rtl, 'm_canfd_btl.sv'), encoding='utf-8').read()
eml = open(os.path.join(rtl, 'm_canfd_eml.sv'), encoding='utf-8').read()
cnt_mirror = bool(re.search(r'reg_tec_mirror', eml)) and bool(re.search(r'reg_rec_mirror', eml))
btl_code = re.sub(r'//.*', '', re.sub(r'/\*.*?\*/', '', btl, flags=re.S))
bt_mirror = re.findall(r'\breg_\w*(?:_mirror|_m)\b', btl_code)
print('error-counter mirror in m_canfd_eml: %s' % cnt_mirror)
print('bit-timing mirror registers in m_canfd_btl: %s' % (sorted(set(bt_mirror)) or 'none'))
if cnt_mirror and bt_mirror:
    print('PASS BUG-123 both mirrors of REQ-SAFE-007 exist')
    sys.exit(0)
print('FAIL BUG-123 REQ-SAFE-007 names a bit-timing mirror; the RTL has only the error-counter mirror')
sys.exit(1)

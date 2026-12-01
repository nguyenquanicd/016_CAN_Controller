#!/usr/bin/env python3
"""Write rtl/m_canfd_regpar_map.svh: for the register parity of SM-03 (TBD-060) the register offset of every register that has a field in the
configuration bundle (the 'S' rows of cdc_bundle_table.MAP) and the mask of its bits in the bundle (first row = bit 0, as in
make_cdc_overrides.py). Run after a change of the bundle table or of the workbook."""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cdc_bundle_table as t  # noqa: E402

JSON = os.path.join(HERE, '..', 'spec', 'regs_canfd.json')
OUT = os.path.join(HERE, '..', 'rtl', 'm_canfd_regpar_map.svh')
regs = json.load(open(JSON, encoding='utf-8'))['registers']
names = sorted(((r['name'], int(r['offset'], 16)) for r in regs), key=lambda x: -len(x[0]))


def reg_of(port):
    base = port[2:]            # without o_
    for n, off in names:
        if base.startswith(n + '_'):
            return n, off
    raise SystemExit('no register for ' + port)


rows = [(p, t.width(p)) for p, c, k in t.MAP if k == 'S']
total = sum(w for _, w in rows)
by_reg = {}
lo = 0
for p, w in rows:
    n, off = reg_of(p)
    by_reg.setdefault((off, n), 0)
    by_reg[(off, n)] |= ((1 << w) - 1) << lo
    lo += w
order = sorted(by_reg)
lines = ['// Register offsets and bundle masks for the register parity SM-03 (TBD-060).',
         '// Written by tools/make_regpar_map.py from the configuration bundle table; do not edit by hand.',
         "localparam logic [31:0] LPARA_REGPAR_W = 32'd%d;" % total,
         "localparam logic [31:0] LPARA_REGPAR_NUM = 32'd%d;" % len(order),
         'localparam logic [15:0] LPARA_REGPAR_OFF [%d] = \'{' % len(order)]
lines.append(',\n'.join("  16'h%04X" % off for off, n in order) + "\n};")
lines.append("localparam logic [%d:0] LPARA_REGPAR_MASK [%d] = '{" % (total - 1, len(order)))
lines.append(',\n'.join("  %d'h%X" % (total, by_reg[k]) for k in order) + "\n};")
open(OUT, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
print('registers', len(order), 'bits', total, '->', OUT)

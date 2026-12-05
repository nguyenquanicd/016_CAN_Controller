"""DEC-180 (L-05): remove the CSR fields that have no consumer in the RTL.
cfd_pn_cfg.pn_err_ign [1] and cfd_tt_cfg.eecs [7], cfd_tt_cfg.l2_sel [6] become reserved (ro, reset 0).
The descriptions that named the removed fields are rewritten to the implemented behavior.
Edits spec/CAN_FD_Controller_CSR.xlsx (sheet CSR) and spec/regs_canfd.json in place; originals in orig/.
Usage: python csr_remove_fields.py   (run from the IP folder)"""
import json
import openpyxl

WB = 'spec/CAN_FD_Controller_CSR.xlsx'
JS = 'spec/regs_canfd.json'
RSV = 'This field is unused.\nRead-as-zero and write-ignored.'

ECS = ('External clock synchronisation command. A new numcfg of cfd_tt_turn takes effect; hardware clears the bit.\n\n'
       'Usage: software writes the new numcfg first and then 1 here, only in the current time master. The command acts '
       'only when the option PARA_CANFD_TT_EXTSYNC_EN is built; the hardware does not check the time master role.\n\n'
       'Values:\n0x0 no action;\n0x1 apply the new time unit ratio.\n\nUnit: none.\n\nLimits: none.')
SGT = ('Set global time command. The value of cfd_tt_gpre becomes the global time phase; the next reference message '
       'carries the Disc bit.\n\n'
       'Usage: software writes cfd_tt_gpre first and then 1 here, only in the current time master. The command acts '
       'only when the option PARA_CANFD_TT_EXTSYNC_EN is built; the hardware does not check the time master role.\n\n'
       'Values:\n0x0 no action;\n0x1 apply the global time preset.\n\nUnit: none.\n\nLimits: none.')
L2 = ('TTCAN level 2 support. Shows whether the global time function is built. Level 2 is selected at build time by '
      'PARA_CANFD_TT_L2_EN; there is no level select bit in cfd_tt_cfg.\n\n'
      'Usage: software reads it to know whether the node operates in level 1 (0) or level 2 (1).\n\n'
      'Values:\n0x0 not built (level 1);\n0x1 built (level 2).\n\nUnit: none.\n\nLimits: none.')


def find(ws, reg, field):
    cur = None
    for r in range(1, ws.max_row + 1):
        if ws.cell(r, 1).value and ws.cell(r, 2).value:
            cur = ws.cell(r, 1).value
        if cur == reg and ws.cell(r, 3).value == field:
            return r
    raise SystemExit('not found: %s.%s' % (reg, field))


wb = openpyxl.load_workbook(WB)
ws = wb['CSR']
r = find(ws, 'cfd_pn_cfg', 'pn_err_ign')
ws.cell(r, 3).value, ws.cell(r, 5).value, ws.cell(r, 6).value, ws.cell(r, 7).value = 'reserved', 'ro', '0x0', RSV
r_e = find(ws, 'cfd_tt_cfg', 'eecs')
r_l = find(ws, 'cfd_tt_cfg', 'l2_sel')
assert r_l == r_e + 1
ws.cell(r_e, 3).value, ws.cell(r_e, 4).value, ws.cell(r_e, 5).value = 'reserved', '[7:6]', 'ro'
ws.cell(r_e, 6).value, ws.cell(r_e, 7).value = '0x0', RSV
ws.delete_rows(r_l, 1)
ws.cell(find(ws, 'cfd_tt_clk', 'ecs'), 7).value = ECS
ws.cell(find(ws, 'cfd_tt_clk', 'sgt'), 7).value = SGT
ws.cell(find(ws, 'cfd_feat0', 'tt_l2_en'), 7).value = L2
wb.save(WB)

d = json.load(open(JS, encoding='utf-8'))
regs = d['registers'] if isinstance(d, dict) else d
n = 0
for reg in regs:
    keep = []
    for f in reg.get('fields', []):
        key = (reg['name'], f['name'])
        if key in (('cfd_pn_cfg', 'pn_err_ign'), ('cfd_tt_cfg', 'eecs'), ('cfd_tt_cfg', 'l2_sel')):
            n += 1
            continue
        if key == ('cfd_tt_clk', 'ecs'):
            f['description'] = ECS
        if key == ('cfd_tt_clk', 'sgt'):
            f['description'] = SGT
        if key == ('cfd_feat0', 'tt_l2_en'):
            f['description'] = L2
        keep.append(f)
    reg['fields'] = keep
assert n == 3, n
# Same format as before: indent 2, ASCII escapes, CRLF, no final newline (round-trip checked)
open(JS, 'wb').write(json.dumps(d, indent=2).replace('\n', '\r\n').encode('utf-8'))
print('ok')

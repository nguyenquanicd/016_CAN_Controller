"""DEC-183 step 2 (designer's order 2026-12-09): the version register moves to offset 0x0 and is named
cfd_version (microspec rule R-067); cfd_feat0 takes the freed offset 0x008. The workbook rows are reordered so
that cfd_version is the first register; regs_canfd.json is reordered the same way.
Usage: python research/csr_version_20261209/csr_version_move.py   (run from the IP folder)"""
import copy
import json
import openpyxl

WB = 'spec/CAN_FD_Controller_CSR.xlsx'
JS = 'spec/regs_canfd.json'
wb = openpyxl.load_workbook(WB)
ws = wb['CSR']
assert ws.cell(16, 1).value == 'cfd_feat0' and ws.cell(56, 1).value == 'cfd_ver' and ws.cell(59, 1).value == 'cfd_nbt2'
NC = ws.max_column
rows = list(range(56, 59)) + list(range(16, 56))
snap = [([(ws.cell(r, c).value, copy.copy(ws.cell(r, c)._style)) for c in range(1, NC + 1)], ws.row_dimensions[r].height)
        for r in rows]
for k, (cells, h) in enumerate(snap):
    r = 16 + k
    for c, (v, st) in enumerate(cells, start=1):
        ws.cell(r, c).value = v
        ws.cell(r, c)._style = st
    ws.row_dimensions[r].height = h
assert ws.cell(16, 1).value == 'cfd_ver' and ws.cell(19, 1).value == 'cfd_feat0'
ws.cell(16, 1).value = 'cfd_version'
ws.cell(16, 2).value = '0x0'
ws.cell(19, 2).value = '0x8'
wb.save(WB)

raw = open(JS, encoding='utf-8').read()
nl = '\r\n' if '\r\n' in raw else '\n'
d = json.loads(raw)
regs = d['registers']
ver = [x for x in regs if x['name'] == 'cfd_ver'][0]
feat0 = [x for x in regs if x['name'] == 'cfd_feat0'][0]
regs.remove(ver)
ver['name'] = 'cfd_version'
ver['offset'] = '0x000'
feat0['offset'] = '0x008'
regs.insert(0, ver)
d['ip_version'] = {'major': 1, 'minor': 0}
open(JS, 'w', encoding='utf-8', newline='').write(json.dumps(d, indent=2, ensure_ascii=False).replace('\n', nl))
print('ok')

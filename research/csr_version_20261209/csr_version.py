"""DEC-183: cfd_ver becomes two fields, ver_major [31:16] = 0x0001 and ver_minor [15:0] = 0x0000
(designer's order 2026-12-09). Edits spec/CAN_FD_Controller_CSR.xlsx (sheet CSR, the reserved row
[31:16] becomes ver_major, ip_ver becomes ver_minor) and spec/regs_canfd.json in place; originals in orig/.
Usage: python research/csr_version_20261209/csr_version.py   (run from the IP folder)"""
import json
import openpyxl

WB = 'spec/CAN_FD_Controller_CSR.xlsx'
JS = 'spec/regs_canfd.json'
REG_DESC = 'CAN FD version register. Shows the major and the minor version number of this IP.'
MAJ = ('Major version number. Shows the major version of the controller; it changes when the register layout or the '
       'behavior changes incompatibly.\n\n'
       'Usage: read by the driver to select the register layout it supports.\n\n'
       'Values:\n0x0001 major version 1 of this specification.\n\n'
       'Unit: none.\n\n'
       'Limits: The value changes only with a new release of the IP; it is tied by tie cells, not by a register.')
MIN = ('Minor version number. Shows the minor version of the controller; it changes with compatible additions and '
       'fixes.\n\n'
       'Usage: read by the driver to know the compatible revision of the major version.\n\n'
       'Values:\n0x0000 minor version 0 of this specification.\n\n'
       'Unit: none.\n\n'
       'Limits: The value changes only with a new release of the IP; it is tied by tie cells, not by a register.')

wb = openpyxl.load_workbook(WB)
ws = wb['CSR']
assert ws.cell(56, 1).value == 'cfd_ver'
assert ws.cell(57, 3).value == 'reserved' and ws.cell(57, 4).value == '[31:16]'
assert ws.cell(58, 3).value == 'ip_ver' and ws.cell(58, 4).value == '[15:0]'
ws.cell(56, 6).value = '0x00010000'
ws.cell(56, 7).value = REG_DESC
ws.cell(57, 3).value = 'ver_major'
ws.cell(57, 5).value = 'ro'
ws.cell(57, 6).value = '0x0001'
ws.cell(57, 7).value = MAJ
ws.cell(58, 3).value = 'ver_minor'
ws.cell(58, 6).value = '0x0000'
ws.cell(58, 7).value = MIN
wb.save(WB)

d = json.load(open(JS, encoding='utf-8'))
regs = d['registers'] if isinstance(d, dict) else d
r = [x for x in regs if x['name'] == 'cfd_ver']
assert len(r) == 1
r = r[0]
r['description'] = REG_DESC
r['fields'] = [
    {'name': 'ver_major', 'bits': '[31:16]', 'type': 'ro', 'reset': '0x0001', 'description': MAJ},
    {'name': 'ver_minor', 'bits': '[15:0]', 'type': 'ro', 'reset': '0x0000', 'description': MIN},
]
raw = open(JS, encoding='utf-8').read()
nl = '\r\n' if '\r\n' in raw else '\n'
open(JS, 'w', encoding='utf-8', newline='').write(json.dumps(d, indent=2, ensure_ascii=False).replace('\n', nl))
print('ok')

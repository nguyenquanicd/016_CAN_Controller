#!/usr/bin/env python3
"""DEC-110: add the command fields of the CDC bundles to the CSR workbook (idempotent).

cfd_ctrl.init becomes rwi (hardware set by safety, bus-off and clock stop); cfd_ctrl gets init_stp_en [20] and init_bo_en [19];
cfd_pn_cfg gets pnf_upd [2]. The new fields take the cell style of their neighbour row.
"""
import copy
import sys
import openpyxl

PATH = sys.argv[1] if len(sys.argv) > 1 else 'CAN_FD_Controller_CSR.xlsx'
wb = openpyxl.load_workbook(PATH)
ws = wb['CSR']


def find(reg, field):
    cur = None
    for r in range(1, ws.max_row + 1):
        if ws.cell(r, 1).value:
            cur = ws.cell(r, 1).value
        if cur == reg and ws.cell(r, 3).value == field:
            return r
    return None


def clone_style(src, dst):
    for c in range(1, ws.max_column + 1):
        ws.cell(dst, c)._style = copy.copy(ws.cell(src, c)._style)
    ws.row_dimensions[dst].height = ws.row_dimensions[src].height


def add_after(reg, after_field, name, bits, access, reset, text):
    r = find(reg, after_field)
    ws.insert_rows(r + 1)
    clone_style(r, r + 1)
    ws.cell(r + 1, 3).value, ws.cell(r + 1, 4).value, ws.cell(r + 1, 5).value = name, bits, access
    ws.cell(r + 1, 6).value, ws.cell(r + 1, 7).value = reset, text


if find('cfd_ctrl', 'init_bo_en') is None:
    r = find('cfd_ctrl', 'reserved')
    ws.cell(r, 4).value = '[31:21]'
    add_after('cfd_ctrl', 'reserved', 'init_stp_en', '[20]', 'rw', '0x1',
              'Clock stop sets init. When set, a clock stop request on i_clk_stop_req loads init with 1 once the '
              'controller is idle with nothing pending, so that the clock stop can be acknowledged.\n\n'
              'Usage: software clears it only if the clock stop must not stop the protocol engine by itself.\n\n'
              'Values:\n0x0 a clock stop request does not set init;\n0x1 a clock stop request sets init.\n\n'
              'Unit: none.\n\nLimits: none.')
    add_after('cfd_ctrl', 'init_stp_en', 'init_bo_en', '[19]', 'rw', '0x1',
              'Bus-off sets init. When set, the controller loads init with 1 when it goes bus-off, so that the bus '
              'integration stops until software requests the restart by clearing init.\n\n'
              'Usage: software clears it only if it handles bus-off without a stop of the protocol engine.\n\n'
              'Values:\n0x0 bus-off does not set init;\n0x1 bus-off sets init.\n\nUnit: none.\n\nLimits: none.')
    add_after('cfd_ctrl', 'init_bo_en', 'reserved', '[18:17]', 'ro', '0x0',
              'This field is unused.\nRead-as-zero and write-ignored.')
    for rr in range(1, ws.max_row + 1):
        if ws.cell(rr, 1).value == 'cfd_ctrl':
            ws.cell(rr, 6).value = '0x00180001'
r = find('cfd_ctrl', 'init')
ws.cell(r, 5).value = 'rwi'
if find('cfd_pn_cfg', 'pnf_upd') is None:
    r = find('cfd_pn_cfg', 'reserved')
    ws.cell(r, 4).value = '[31:3]'
    add_after('cfd_pn_cfg', 'reserved', 'pnf_upd', '[2]', 'rwi', '0x0',
              'Wake-up filter update. Software writes 1 after it has programmed the wake-up filters; the filters are '
              'copied to the CAN domain as one bundle and hardware clears this bit when the copy is complete.\n\n'
              'Usage: software writes the cfd_pnf_* registers, then writes 1; it must not change a filter register '
              'until the bit reads 0.\n\nValues:\n0x0 no update pending;\n0x1 update the wake-up filters.\n\n'
              'Unit: none.\n\nLimits: none.')
wb.save(PATH)
print('saved', PATH)

#!/usr/bin/env python3
"""Write tools/top_conn_cdc.txt and tools/top_cdc_localparams.txt: the CDC bundle connections of m_canfd_top
(decision DEC-111). The bit tables come from tools/cdc_bundle_table.py (MAP, STS, PNF), the widths from the generated
register block, so nothing is typed twice.

Sender side:   u_cdc.i_<bundle> = {last field, ..., first field}   (first field = bit 0)
Receiver side: <consumer> = u_cdc.o_<bundle>[hi:lo]
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cdc_bundle_table as t  # noqa: E402  (writes the review report as a side effect)

width = t.width


def sel(name, lo, w):
    return '%s[%d]' % (name, lo) if w == 1 else '%s[%d:%d]' % (name, lo + w - 1, lo)


lines = ['# CDC bundles (DEC-111). Written by make_cdc_overrides.py; do not edit by hand.']
lp = ['// Bundle widths (DEC-111). Written by make_cdc_overrides.py.']

# ---- cfg bundle, BUS to CAN
rows = [(p, c, width(p)) for p, c, k in t.MAP if k == 'S']
total = sum(w for _, _, w in rows)
lines.append('u_cdc.i_cfg_bus = EXPR:{%s}' % ', '.join('u_csr.%s' % p for p, _, _ in reversed(rows)))
lo = 0
for p, c, w in rows:
    lines.append('%s = EXPR:%s' % (c, sel('u_cdc.o_cfg_can', lo, w)))
    lo += w
lines.append('u_tt.i_tt_en = EXPR:PARA_CANFD_TT_EN[0]')
pos = {}
acc = 0
for p_, _, w_ in rows:
    pos[p_] = (acc, w_)
    acc += w_
lines.append('u_wake.i_wake_bus_en = EXPR:%s' % sel('u_cdc.o_cfg_can', pos['o_cfd_wake_wake_bus'][0], 1))
lp.append("LPARA_CANFD_DATA_MAX_CODE = (PARA_CANFD_DATA_MAX == 32'd8) ? 32'd0 : (PARA_CANFD_DATA_MAX == 32'd12) ? 32'd1 : "
          "(PARA_CANFD_DATA_MAX == 32'd16) ? 32'd2 : (PARA_CANFD_DATA_MAX == 32'd20) ? 32'd3 : "
          "(PARA_CANFD_DATA_MAX == 32'd24) ? 32'd4 : (PARA_CANFD_DATA_MAX == 32'd32) ? 32'd5 : "
          "(PARA_CANFD_DATA_MAX == 32'd48) ? 32'd6 : 32'd7")
lp.append("LPARA_CANFD_CFG_W = 32'd%d" % total)

# ---- cmd word, BUS to CAN
cmd = [(p, c) for p, c, k in t.MAP if k == 'R']
lines.append('u_cdc.i_cmd_bus = EXPR:{%s}' % ', '.join('u_csr.%s' % p for p, _ in reversed(cmd)))
for i, (p, c) in enumerate(cmd):
    lines.append('%s = EXPR:u_cdc.o_cmd_can[%d]' % (c, i))
lev_total = len(cmd)
lev_parts = []
for cons, fields in t.LEVELS:
    lev_parts += fields
    lines.append('%s = EXPR:%s' % (cons, sel('u_cdc.o_cmd_can', lev_total, len(fields))))
    lev_total += len(fields)
lines[[i for i, l in enumerate(lines) if l.startswith('u_cdc.i_cmd_bus')][0]] = 'u_cdc.i_cmd_bus = EXPR:{%s}' % ', '.join(
    ['u_csr.%s' % p for p in reversed(lev_parts)] + ['u_csr.%s' % p for p, _ in reversed(cmd)])
lp.append("LPARA_CANFD_CMD_W = 32'd%d" % lev_total)
lp.append("LPARA_CANFD_CMD_DONE_W = 32'd6")
lp.append("LPARA_CANFD_FAULT_W = 32'd14")
lp.append("LPARA_CANFD_RXB_W = 32'd64")

# ---- sts bundle, CAN to BUS (the snapshot is refreshed continuously, HDS 11.3 and CDC-004)
sts_total = sum(width(ci) for _, ci in t.STS)
lines.append('u_cdc.i_sts_can = EXPR:{%s}' % ', '.join(pr for pr, _ in reversed(t.STS)))
lines.append("u_cdc.i_sts_valid_can = EXPR:1'b1")
lines += ["u_csr.i_hw_we_cfd_wksrc_%s = EXPR:1'b1" % n for n in ('slp_blk', 'src_wuf', 'src_trcv', 'src_bus')]
lines.append("u_cdc.i_sts_ready_bus = EXPR:1'b1")
lo = 0
for pr, ci in t.STS:
    w = width(ci)
    lines.append('u_csr.%s = EXPR:%s' % (ci, sel('u_cdc.o_sts_bus', lo, w)))
    lo += w
off = {}
acc = 0
for _, ci in t.STS:
    off[ci] = acc
    acc += width(ci)
lines.append('u_txh.i_cfd_sts_bus_off = EXPR:%s' % sel('u_cdc.o_sts_bus', off['i_cfd_sts_bo'], 1))
lines.append('u_csr.i_cfd_ecnt_rp = EXPR:%s' % sel('u_cdc.o_sts_bus', off['i_cfd_ecnt_rec'] + 7, 1))
lp.append("LPARA_CANFD_STS_W = 32'd%d" % sts_total)

# ---- pnf bundle, BUS to CAN: whole arrays of PARA_CANFD_PN_NUM filters, group after group
lines.append('u_cdc.i_pnf_bus = EXPR:{%s}' % ', '.join('u_csr.%s' % g[1] for g in reversed(t.PNF)))
off = 0
for g in t.PNF:
    nm = g[0].upper()
    lp.append("LPARA_CANFD_PNF_%s_LSB = 32'd%d * PARA_CANFD_PN_NUM" % (nm, off))
    lp.append("LPARA_CANFD_PNF_%s_W = 32'd%d * PARA_CANFD_PN_NUM" % (nm, g[3]))
    lines.append('u_pn.%s = EXPR:u_cdc.o_pnf_can[LPARA_CANFD_PNF_%s_LSB +: LPARA_CANFD_PNF_%s_W]' % (g[2], nm, nm))
    off += g[3]
for nm in ('CFG', 'STS', 'PNF', 'CMD'):
    lines.append('u_cdc.@PARA_CANFD_%s_W = LPARA_CANFD_%s_W' % (nm, nm))
lines.append('u_pn.i_pnf_cfg_valid = u_cdc.o_pnf_valid_can')
lines.append('u_cdc.i_pnf_ready_can = u_pn.o_pnf_cfg_ready')
lp.append("LPARA_CANFD_PNF_W = 32'd%d * PARA_CANFD_PN_NUM" % off)

open(os.path.join(HERE, 'top_conn_cdc.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
open(os.path.join(HERE, 'top_cdc_localparams.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(lp) + '\n')
print('cfg %d, cmd+levels %d, sts %d, pnf %d x PARA_CANFD_PN_NUM; %d override lines' % (total, lev_total, sts_total, off, len(lines)))

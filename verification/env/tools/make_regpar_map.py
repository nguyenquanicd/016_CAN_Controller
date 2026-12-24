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

IP = os.path.join(HERE, '..', '..', '..')   # the tools moved to verification/env/tools
JSON = os.path.join(IP, 'spec', 'regs_canfd.json')
OUT = os.path.join(IP, 'rtl', 'm_canfd_regpar_map.svh')
regs = json.load(open(JSON, encoding='utf-8'))['registers']
names = sorted(((r['name'], int(r['offset'], 16)) for r in regs), key=lambda x: -len(x[0]))


def reg_of(port):
    base = port[2:]            # without o_
    for n, off in names:
        if base.startswith(n + '_'):
            return n, off
    raise SystemExit('no register for ' + port)


# BUG-414 (REQ-SAFE-003): the protected configuration registers that only the BUS domain uses follow the bundle, in this
# order (bit 0 of the first one next to the last bundle bit); saf_ctrl without the run-time unlock_key
BUS_ONLY = ['o_cfd_gfc_anfs', 'o_cfd_gfc_anfe', 'o_cfd_gfc_rrfs', 'o_cfd_gfc_rrfe', 'o_cfd_xidam_xidam',
            'o_cfd_sf_cfg_sf_start', 'o_cfd_sf_cfg_sf_num', 'o_cfd_ef_cfg_ef_start', 'o_cfd_ef_cfg_ef_num',
            'o_cfd_rxf0_cfg_start', 'o_cfd_rxf0_cfg_num', 'o_cfd_rxf0_cfg_wm', 'o_cfd_rxf0_cfg_ovw',
            'o_cfd_rxf1_cfg_start', 'o_cfd_rxf1_cfg_num', 'o_cfd_rxf1_cfg_wm', 'o_cfd_rxf1_cfg_ovw',
            'o_cfd_rxb_cfg_start', 'o_cfd_rxb_cfg_num', 'o_cfd_esz_rxf0_dsz', 'o_cfd_esz_rxf1_dsz', 'o_cfd_esz_rxb_dsz',
            'o_cfd_esz_txb_dsz', 'o_cfd_txb_cfg_start', 'o_cfd_txb_cfg_ded_num', 'o_cfd_txb_cfg_fifo_num',
            'o_cfd_txb_cfg_qmode', 'o_cfd_txe_cfg_start', 'o_cfd_txe_cfg_num', 'o_cfd_txe_cfg_wm', 'o_cfd_txe_cfg_mm16',
            'o_cfd_mram_wdt_limit', 'o_cfd_mram_wdt_wdt_en', 'o_cfd_mram_wdt_dma_lim', 'o_cfd_ttb_per_per',
            'o_cfd_saf_ctrl_lock_en', 'o_cfd_saf_ctrl_par_chk_en', 'o_cfd_saf_ctrl_clk_chk_en', 'o_cfd_saf_ctrl_cnt_chk_en',
            'o_cfd_saf_ctrl_e2e_chk_en', 'o_cfd_saf_ctrl_ram_chk_en', 'o_cfd_saf_ctrl_fsm_chk_en',
            'o_cfd_saf_ctrl_txc_chk_en', 'o_cfd_saf_ctrl_trg_chk_en', 'o_cfd_saf_ctrl_dma_chk_en',
            'o_cfd_saf_ctrl_dup_chk_en', 'o_cfd_saf_ctrl_auto_off', 'o_cfd_saf_ctrl_san_chk_en', 'o_cfd_saf_clk_win_len',
            'o_cfd_saf_clk2_exp_cnt', 'o_cfd_saf_clk2_tol', 'o_cfd_saf_rct_r_ram_cor', 'o_cfd_saf_rct_r_ram_unc',
            'o_cfd_saf_rct_r_ram_wdt', 'o_cfd_saf_rct_r_reg_par', 'o_cfd_saf_rct_r_clk_err', 'o_cfd_saf_rct_r_cnt_cmp',
            'o_cfd_saf_rct_r_st_cmp', 'o_cfd_saf_rct_r_e2e_err', 'o_cfd_saf_rct_r_lk_viol', 'o_cfd_saf_rct_r_txc_par',
            'o_cfd_saf_rct_r_trg_par', 'o_cfd_saf_rct_r_dma_wdt', 'o_cfd_saf_rct_r_dup_cmp', 'o_cfd_saf_rct_r_san_err']
rows = [(p, t.width(p)) for p, c, k in t.MAP if k == 'S'] + [(p, t.width(p)) for p in BUS_ONLY]
total = sum(w for _, w in rows)
by_reg = {}
lo = 0
for p, w in rows:
    n, off = reg_of(p)
    by_reg.setdefault((off, n), 0)
    by_reg[(off, n)] |= ((1 << w) - 1) << lo
    lo += w
order = sorted(by_reg)
# No `timescale: the file is included inside the module m_canfd_regpar, where IEEE 1800-2017 22.7 does not allow it.
lines = ['/*',
         ' * Project      : CAN FD Controller',
         ' * Author       : Nguyen Hung Quan (user)',
         ' * AI Flow      : VLSIT RTL Generator AI Automation Flow',
         ' * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model',
         ' * Date         : 2026-12-25',
         ' * Description  : Register offsets and bundle masks for the register parity SM-03.',
         ' *                Written by verification/env/tools/make_regpar_map.py from the configuration',
         ' *                bundle table; do not edit by hand. Included inside m_canfd_regpar.',
         ' *                Width of the checked vector: %d bits (LPARA_CANFD_REGPAR_W of m_canfd_top).' % total,
         ' * Decision     : TBD-060',
         ' */',
         "localparam logic [31:0] LPARA_REGPAR_NUM = 32'd%d;" % len(order),
         'localparam logic [15:0] LPARA_REGPAR_OFF [%d] = \'{' % len(order)]
lines.append(',\n'.join("  16'h%04X" % off for off, n in order) + "\n};")
lines.append("localparam logic [%d:0] LPARA_REGPAR_MASK [%d] = '{" % (total - 1, len(order)))
lines.append(',\n'.join("  %d'h%X" % (total, by_reg[k]) for k in order) + "\n};")
open(OUT, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
if '--concat' in sys.argv:
    # the BUS-only part of w_cfg_bus_vec in m_canfd_top (MSB first)
    print('{' + ', '.join('w_' + p[2:] for p in reversed(BUS_ONLY)) + '}')
print('registers', len(order), 'bits', total, '->', OUT)

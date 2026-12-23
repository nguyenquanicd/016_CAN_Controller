#!/usr/bin/env python3
"""Write research/top_cdc_bundle_proposal_2026-11-11.md (v2): the bit tables of the CDC bundles, derived from the
generated register block (read-only). The mapping of CAN-module inputs to CSR outputs that the names do not give is
listed in MAP and is marked for the designer's review."""
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.join(HERE, '..', '..', '..')   # the tools moved to verification/env/tools
CSR = os.path.join(IP, 'rtl', 'csr', 'm_vlsit_csr_canfd.sv')
OUT = os.path.join(IP, 'research', 'top_cdc_bundle_proposal_2026-11-11.md')
csr = open(CSR, encoding='utf-8').read()


def width(port):
    m = re.search(r'(?:input|output)\s+(?:wire|logic)\s*(\[[^\]]*\])?\s*' + port + r'\b', csr)
    if not m or not m.group(1):
        return 1
    a, b = re.findall(r'\d+', m.group(1))[:2]
    return abs(int(a) - int(b)) + 1


# (CSR output, CAN-domain consumer, class): S static (cfg), R runtime (own path), ? to decide
MAP = [
    ('o_cfd_ctrl_brse', 'u_bsp.i_cfd_ctrl_brse', 'S'), ('o_cfd_ctrl_dar', 'u_bsp.i_cfd_ctrl_dar', 'S'),
    ('o_cfd_ctrl_efbi', 'u_btl.i_cfd_ctrl_efbi', 'S'), ('o_cfd_ctrl_fdoe', 'u_bsp.i_cfd_ctrl_fdoe', 'S'),
    ('o_cfd_ctrl_lbk_ext', 'u_bsp.i_cfd_ctrl_lbk_ext', 'S'), ('o_cfd_ctrl_lbk_int', 'u_bsp.i_cfd_ctrl_lbk_int', 'S'),
    ('o_cfd_ctrl_mon', 'u_bsp.i_cfd_ctrl_mon', 'S'), ('o_cfd_ctrl_niso', 'u_bsp.i_cfd_ctrl_niso', 'S'),
    ('o_cfd_ctrl_ovl_en', 'u_bsp.i_cfd_ctrl_ovl_en', 'S'), ('o_cfd_ctrl_pxd', 'u_bsp.i_cfd_ctrl_pxd', 'S'),
    ('o_cfd_ctrl_rest', 'u_bsp.i_cfd_ctrl_rest', 'S'), ('o_cfd_ctrl_tdc_ena', 'u_bsp.i_cfd_ctrl_tdc_ena', 'S'),
    ('o_cfd_dbt_dbrp', 'u_btl.i_cfd_dbt_dbrp', 'S'), ('o_cfd_dbt_dphs1', 'u_btl.i_cfd_dbt_dphs1', 'S'),
    ('o_cfd_dbt_dphs2', 'u_btl.i_cfd_dbt_dphs2', 'S'), ('o_cfd_dbt_dprop', 'u_btl.i_cfd_dbt_dprop', 'S'),
    ('o_cfd_dom_cfg_dom_lim', 'u_bsp.i_cfd_dom_cfg_dom_lim', 'S'), ('o_cfd_nbt2_dsjw', 'u_btl.i_cfd_nbt2_dsjw', 'S'),
    ('o_cfd_nbt2_nsjw', 'u_btl.i_cfd_nbt2_nsjw', 'S'), ('o_cfd_nbt_nbrp', 'u_btl.i_cfd_nbt_nbrp', 'S'),
    ('o_cfd_nbt_nphs1', 'u_btl.i_cfd_nbt_nphs1', 'S'), ('o_cfd_nbt_nphs2', 'u_btl.i_cfd_nbt_nphs2', 'S'),
    ('o_cfd_nbt_nprop', 'u_btl.i_cfd_nbt_nprop', 'S'), ('o_cfd_tdc_tdcf', 'u_tdc.i_cfd_tdc_tdcf', 'S'),
    ('o_cfd_tdc_tdco', 'u_tdc.i_cfd_tdc_tdco', 'S'),
    # CAN modules whose input is still open; the CSR field is chosen by meaning (review)
    ('o_cfd_ctrl_bus_sel', 'u_pwr.i_bus_sel_cfg', 'S'), ('o_cfd_bo_cfg_bo_cnt', 'u_eml.i_bo_cnt', 'S'),
    ('o_cfd_pn_cfg_pn_on', 'u_pn.i_pn_on', 'S'), ('o_cfd_wake_wake_bus', 'u_pwr.i_wake_bus_en', 'S'),
    ('o_cfd_wake_trcv_on', 'u_pwr.i_trcv_on', 'S'), ('o_cfd_wake_trcv_auto', 'u_pwr.i_trcv_auto', 'S'),
    ('o_cfd_wake_trcv_dly', 'u_pwr.i_trcv_delay', 'S'), ('o_cfd_wake_wup_len', 'u_wake.i_wup_len', 'S'),
    ('o_cfd_tt_cfg_tt_mode', 'u_tt.i_tt_mode', 'S'), ('o_cfd_tt_cfg_tm_en', 'u_tt.i_tm_en', 'S'),
    ('o_cfd_tt_cfg_tm_prio', 'u_tt.i_tm_prio', 'S'), ('o_cfd_tt_ref_ref_xtd', 'u_tt.i_ref_xtd', 'S'),
    ('o_cfd_tt_ref_ref_id', 'u_tt.i_ref_id', 'S'), ('o_cfd_tt_turn_numcfg', 'u_tt.i_numcfg', 'S'),
    ('o_cfd_tt_turd_denom', 'u_tt.i_denom', 'S'), ('o_cfd_tt_turd_ldsdl', 'u_tt.i_ldsdl', 'S'),
    ('o_cfd_tt_mtx_tew', 'u_tt.i_tx_en_window', 'S'),
    ('o_cfd_tt_mtx_rdlc', 'u_tt.i_ref_dlc', 'S'), ('o_cfd_tt_mtx_ett', 'u_tt.i_expected_tx_triggers', 'S'),
    ('o_cfd_tt_wd_appwd_lim', 'u_tt.i_appwd_lim', 'S'), ('o_cfd_tt_tmark_tm_src', 'u_tt.i_tmark_src', 'S'),
    ('o_cfd_tt_tmark_tmark', 'u_tt.i_tmark', 'S'), ('o_cfd_tt_clk_sws', 'u_tt.i_swatch_src', 'S'),
    ('o_cfd_ts_cfg_ts_pres', 'u_ts.i_ts_pres', 'S'), ('o_cfd_ts_cfg_ts_sel', 'u_ts.i_ts_sel', 'S'),
    ('o_cfd_tt_cfg_ccm', 'u_tt.i_matrix_cycles_last', 'S'),
    ('o_cfd_trig_cfg_start', 'u_tt.i_trig_start', 'S'), ('o_cfd_trig_cfg_num', 'u_tt.i_trig_num', 'S'),
    # runtime levels and commands: not in the INIT snapshot
    ('o_cfd_ctrl_sleep_req', 'u_pwr.i_sleep_req', 'R'), ('o_cfd_tt_wd_kick', 'u_tt.i_appwd_kick', 'R'),
    ('o_cfd_tt_clk_ecs', 'u_tt.i_tt_ecs_cmd_can', 'R'),
    ('o_cfd_tt_gap_nig', 'u_tt.i_gap_nig', 'R'), ('o_cfd_tt_gap_epe', 'u_tt.i_gap_epe', 'S'),
    ('o_cfd_tt_gap_fgp', 'u_tt.i_gap_fgp', 'R'), ('o_cfd_tt_gap_tmg', 'u_tt.i_gap_tmg', 'S'),
    ('o_cfd_tt_cfg_refo', 'u_tt.i_refo', 'S'),     # TBD-071: initial reference trigger offset of a backup master
]
# Safety controls that software changes at run time: levels of the CAN-domain safety leaf (consumer, CSR fields bit 0 up)
SAF_RUN = ['ram_chk_en', 'wdt_en', 'par_chk_en', 'lock_en', 'clk_chk_en', 'cnt_chk_en', 'fsm_chk_en', 'e2e_chk_en',
           'txc_chk_en', 'trg_chk_en', 'dma_chk_en', 'dup_chk_en', 'san_chk_en']
SAF_FLAGS = ['ram_cor', 'ram_unc', 'ram_wdt', 'reg_par', 'clk_err', 'cnt_cmp', 'st_cmp', 'e2e_err', 'lk_viol',
             'txc_par', 'trg_par', 'dma_wdt', 'dup_cmp', 'san_err']
LEVELS = [
    ('u_safe.i_saf_run_en_can', ['o_cfd_mram_wdt_wdt_en' if n == 'wdt_en' else 'o_cfd_saf_ctrl_' + n for n in SAF_RUN]),
    ('u_safe.i_saf_auto_off_can', ['o_cfd_saf_ctrl_auto_off']),
    ('u_safe.i_saf_reaction_can', ['o_cfd_saf_rct_r_' + f for f in SAF_FLAGS]),
]
NOSRC = ['u_tt.i_swatch_en']
# CAN producer -> CSR status input (the CAN to BUS status bundle); inputs without a producer are left out
STS = [
    ('u_tdc.o_tdcv', 'i_cfd_tdc_tdcv'), ('u_bsp.o_sts_dom_stk', 'i_cfd_sts_dom_stk'),
    ('u_bsp.o_sts_pxe', 'i_cfd_sts_pxe'), ('u_bsp.o_sts_rfdf', 'i_cfd_sts_rfdf'),
    ('u_bsp.o_sts_rbrs', 'i_cfd_sts_rbrs'), ('u_bsp.o_sts_resi', 'i_cfd_sts_resi'),
    ('u_bsp.o_sts_init_ack', 'i_cfd_sts_init_ack'), ('u_bsp.o_sts_act', 'i_cfd_sts_act'),
    ('u_eml.o_err_warning', 'i_cfd_sts_ew'), ('u_eml.o_err_passive', 'i_cfd_sts_ep'),
    ('u_eml.o_bus_off', 'i_cfd_sts_bo'), ('u_pwr.o_sleep', 'i_cfd_sts_sleep'),
    ('u_pwr.o_wake_pend', 'i_cfd_sts_wake_pend'), ('u_eml.o_tec', 'i_cfd_ecnt_tec'),
    ('u_eml.o_rec', 'i_cfd_ecnt_rec'), ('u_eml.o_lec', 'i_cfd_lec_lec'), ('u_eml.o_dlec', 'i_cfd_lec_dlec'),
    ('u_pn.o_pn_wake_idx', 'i_cfd_wksrc_wuf_idx'),
    ('u_tt.o_tt_fail_can', 'i_cfd_tt_sts_tt_fail'), ('u_tt.o_tt_err_level_can', 'i_cfd_tt_sts_ttel'),
    ('u_tt.o_tt_cycle_count_can', 'i_cfd_tt_sts_cyc_cnt'), ('u_tt.o_tt_sync_state_can', 'i_cfd_tt_sts_sync_st'),
    ('u_tt.o_tt_cycle_time_can', 'i_cfd_tt_ctime_cyc_time'), ('u_tt.o_tt_global_time_can', 'i_cfd_tt_gtime_glob_time'),
    ('u_tt.o_tt_local_time_can', 'i_cfd_tt_ltime_loc_time'), ('u_tt.o_tt_stopwatch_can', 'i_cfd_tt_swt_swt_time'),
    ('u_tt.o_tt_qgtp_can', 'i_cfd_tt_clk_qgtp'), ('u_tt.o_tt_qcs_can', 'i_cfd_tt_clk_qcs'),
    ('u_cfgfix.o_cfg_fix', 'i_cfd_sts_cfg_fix'), ('u_pwr.o_bus_sel', 'i_cfd_sts_red_act'), ('u_tt.o_tt_in_gap_can', 'i_cfd_tt_gap_in_gap'),
    ('u_pwr.o_sleep_blocked', 'i_hw_wdata_cfd_wksrc_slp_blk'), ('u_pwr.o_wake_src_wuf', 'i_hw_wdata_cfd_wksrc_src_wuf'),
    ('u_pwr.o_wake_src_trcv', 'i_hw_wdata_cfd_wksrc_src_trcv'), ('u_pwr.o_wake_src_bus', 'i_hw_wdata_cfd_wksrc_src_bus'),
    ('u_tt.o_tt_master_st_can', 'i_cfd_tt_sts_master_st'),     # TBD-071
]
STS_NOSRC = []
PNF = [('on', 'o_cfd_pnf_id_pnf_on', 'i_pnf_cfg_on', 1), ('xtd', 'o_cfd_pnf_id_pnf_xtd', 'i_pnf_cfg_xtd', 1),
       ('id', 'o_cfd_pnf_id_pnf_id', 'i_pnf_cfg_id', 29), ('idm', 'o_cfd_pnf_idm_pnf_idm', 'i_pnf_cfg_idm', 29),
       ('dlc_en', 'o_cfd_pnf_dlc_pnf_dlc_en', 'i_pnf_cfg_dlc_en', 1),
       ('dlc', 'o_cfd_pnf_dlc_pnf_dlc', 'i_pnf_cfg_dlc', 4), ('d0', 'o_cfd_pnf_d0_pnf_d0', 'i_pnf_cfg_d0', 32),
       ('d1', 'o_cfd_pnf_d1_pnf_d1', 'i_pnf_cfg_d1', 32), ('dm0', 'o_cfd_pnf_dm0_pnf_dm0', 'i_pnf_cfg_dm0', 32),
       ('dm1', 'o_cfd_pnf_dm1_pnf_dm1', 'i_pnf_cfg_dm1', 32)]


out = [
    '# m_canfd_top: proposal for the content of the CDC bundles, version 2 (for review, nothing applied)', '',
    'Written by `tools/cdc_bundle_table.py` from the register block `rtl/csr/m_vlsit_csr_canfd.sv`. Rule: a bundle is '
    'the concatenation of the CSR fields in the order of the first table; `LPARA_CANFD_*_W` follow the totals.', '',
    'Decisions already taken (DEC-110): `cfd_ctrl.init` is not in the bundle; the cfg bundle holds every CSR field '
    'that a CAN-domain module reads. The snapshot is taken only on the INIT edges, so a field that software may '
    'change while INIT = 0 cannot be in it (class R, below).', '',
    '## CFG bundle, BUS to CAN (static rows, plus rows to decide)', '',
    '| Bit | CSR output | Width | Consumer | Class |', '|---|---|---|---|---|']
bit = 0
for p, c, k in MAP:
    if k in 'S?':
        w = width(p)
        out.append('| %d | `%s` | %d | `%s` | %s |' % (bit, p, w, c, 'static' if k == 'S' else '**decide**'))
        bit += w
out += ['', 'Total with every row: **%d** bits (`LPARA_CANFD_CFG_W`).' % bit, '',
        '## Runtime fields (class R): cannot use the INIT snapshot', '',
        '| CSR output | Width | Consumer | Proposed path |', '|---|---|---|---|']
cmdbit = 0
for p, c, k in MAP:
    if k == 'R':
        out.append('| `%s` | %d | `%s` | CMD bit %d (one pulse per rising edge) |' % (p, width(p), c, cmdbit))
        cmdbit += 1
out += ['', 'The CMD word uses %d of `PARA_CANFD_CMD_W` = 8 bits; the other bits stay 0. `wake_ack`, `sgt` and `ecs` '
        'already have their own ports on `u_cdc`.' % cmdbit, '',
        '## CAN-domain inputs with no CSR field of that meaning', '']
out += ['- `%s`' % n for n in NOSRC]
out += ['', '`u_tt.i_tt_en` takes `PARA_CANFD_TT_EN` (designer answer); `swatch_en` and `matrix_cycles_last` have no '
        'register and stay open.', '', '## STS bundle, CAN to BUS (inputs with a producer only)', '',
        '| Bit | CAN producer | Width | CSR input |', '|---|---|---|---|']
sb = 0
for pr, ci in STS:
    w = width(ci)
    out.append('| %d | `%s` | %d | `%s` |' % (sb, pr, w, ci))
    sb += w
out += ['', 'Total **%d** bits (`LPARA_CANFD_STS_W`). No producer, left open: %s.' % (sb, ', '.join('`%s`' % x for x in STS_NOSRC)), '',
        '## PNF bundle, BUS to CAN', '', 'Groups in this order from bit 0, each the whole array of `PARA_CANFD_PN_NUM` '
        'filters: ' + ', '.join('%s (%d)' % (g[0], g[3]) for g in PNF) + '; `LPARA_CANFD_PNF_W` = 193 x `PARA_CANFD_PN_NUM`.']
open(OUT, 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
print('cfg bits', bit, 'cmd bits', cmdbit, 'sts bits', sb)

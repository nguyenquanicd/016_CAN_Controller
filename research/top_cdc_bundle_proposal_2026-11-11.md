# m_canfd_top: proposal for the content of the CDC bundles, version 2 (for review, nothing applied)

Written by `tools/cdc_bundle_table.py` from the register block `rtl/csr/m_vlsit_csr_canfd.sv`. Rule: a bundle is the concatenation of the CSR fields in the order of the first table; `LPARA_CANFD_*_W` follow the totals.

Decisions already taken (DEC-110): `cfd_ctrl.init` is not in the bundle; the cfg bundle holds every CSR field that a CAN-domain module reads. The snapshot is taken only on the INIT edges, so a field that software may change while INIT = 0 cannot be in it (class R, below).

## CFG bundle, BUS to CAN (static rows, plus rows to decide)

| Bit | CSR output | Width | Consumer | Class |
|---|---|---|---|---|
| 0 | `o_cfd_ctrl_brse` | 1 | `u_bsp.i_cfd_ctrl_brse` | static |
| 1 | `o_cfd_ctrl_dar` | 1 | `u_bsp.i_cfd_ctrl_dar` | static |
| 2 | `o_cfd_ctrl_efbi` | 1 | `u_btl.i_cfd_ctrl_efbi` | static |
| 3 | `o_cfd_ctrl_fdoe` | 1 | `u_bsp.i_cfd_ctrl_fdoe` | static |
| 4 | `o_cfd_ctrl_lbk_ext` | 1 | `u_bsp.i_cfd_ctrl_lbk_ext` | static |
| 5 | `o_cfd_ctrl_lbk_int` | 1 | `u_bsp.i_cfd_ctrl_lbk_int` | static |
| 6 | `o_cfd_ctrl_mon` | 1 | `u_bsp.i_cfd_ctrl_mon` | static |
| 7 | `o_cfd_ctrl_niso` | 1 | `u_bsp.i_cfd_ctrl_niso` | static |
| 8 | `o_cfd_ctrl_ovl_en` | 1 | `u_bsp.i_cfd_ctrl_ovl_en` | static |
| 9 | `o_cfd_ctrl_pxd` | 1 | `u_bsp.i_cfd_ctrl_pxd` | static |
| 10 | `o_cfd_ctrl_rest` | 1 | `u_bsp.i_cfd_ctrl_rest` | static |
| 11 | `o_cfd_ctrl_tdc_ena` | 1 | `u_bsp.i_cfd_ctrl_tdc_ena` | static |
| 12 | `o_cfd_dbt_dbrp` | 5 | `u_btl.i_cfd_dbt_dbrp` | static |
| 17 | `o_cfd_dbt_dphs1` | 7 | `u_btl.i_cfd_dbt_dphs1` | static |
| 24 | `o_cfd_dbt_dphs2` | 7 | `u_btl.i_cfd_dbt_dphs2` | static |
| 31 | `o_cfd_dbt_dprop` | 8 | `u_btl.i_cfd_dbt_dprop` | static |
| 39 | `o_cfd_dom_cfg_dom_lim` | 8 | `u_bsp.i_cfd_dom_cfg_dom_lim` | static |
| 47 | `o_cfd_nbt2_dsjw` | 7 | `u_btl.i_cfd_nbt2_dsjw` | static |
| 54 | `o_cfd_nbt2_nsjw` | 7 | `u_btl.i_cfd_nbt2_nsjw` | static |
| 61 | `o_cfd_nbt_nbrp` | 9 | `u_btl.i_cfd_nbt_nbrp` | static |
| 70 | `o_cfd_nbt_nphs1` | 7 | `u_btl.i_cfd_nbt_nphs1` | static |
| 77 | `o_cfd_nbt_nphs2` | 7 | `u_btl.i_cfd_nbt_nphs2` | static |
| 84 | `o_cfd_nbt_nprop` | 9 | `u_btl.i_cfd_nbt_nprop` | static |
| 93 | `o_cfd_tdc_tdcf` | 7 | `u_tdc.i_cfd_tdc_tdcf` | static |
| 100 | `o_cfd_tdc_tdco` | 8 | `u_tdc.i_cfd_tdc_tdco` | static |
| 108 | `o_cfd_ctrl_bus_sel` | 1 | `u_pwr.i_bus_sel_cfg` | static |
| 109 | `o_cfd_bo_cfg_bo_cnt` | 8 | `u_eml.i_bo_cnt` | static |
| 117 | `o_cfd_pn_cfg_pn_on` | 1 | `u_pn.i_pn_on` | static |
| 118 | `o_cfd_wake_wake_bus` | 1 | `u_pwr.i_wake_bus_en` | static |
| 119 | `o_cfd_wake_trcv_on` | 1 | `u_pwr.i_trcv_on` | static |
| 120 | `o_cfd_wake_trcv_auto` | 1 | `u_pwr.i_trcv_auto` | static |
| 121 | `o_cfd_wake_trcv_dly` | 16 | `u_pwr.i_trcv_delay` | static |
| 137 | `o_cfd_wake_wup_len` | 8 | `u_wake.i_wup_len` | static |
| 145 | `o_cfd_tt_cfg_tt_mode` | 2 | `u_tt.i_tt_mode` | static |
| 147 | `o_cfd_tt_cfg_tm_en` | 1 | `u_tt.i_tm_en` | static |
| 148 | `o_cfd_tt_cfg_tm_prio` | 3 | `u_tt.i_tm_prio` | static |
| 151 | `o_cfd_tt_ref_ref_xtd` | 1 | `u_tt.i_ref_xtd` | static |
| 152 | `o_cfd_tt_ref_ref_id` | 29 | `u_tt.i_ref_id` | static |
| 181 | `o_cfd_tt_turn_numcfg` | 16 | `u_tt.i_numcfg` | static |
| 197 | `o_cfd_tt_turd_denom` | 14 | `u_tt.i_denom` | static |
| 211 | `o_cfd_tt_turd_ldsdl` | 3 | `u_tt.i_ldsdl` | static |
| 214 | `o_cfd_tt_mtx_tew` | 8 | `u_tt.i_tx_en_window` | static |
| 222 | `o_cfd_tt_mtx_rdlc` | 4 | `u_tt.i_ref_dlc` | static |
| 226 | `o_cfd_tt_mtx_ett` | 8 | `u_tt.i_expected_tx_triggers` | static |
| 234 | `o_cfd_tt_wd_appwd_lim` | 8 | `u_tt.i_appwd_lim` | static |
| 242 | `o_cfd_tt_tmark_tm_src` | 2 | `u_tt.i_tmark_src` | static |
| 244 | `o_cfd_tt_tmark_tmark` | 16 | `u_tt.i_tmark` | static |
| 260 | `o_cfd_tt_clk_sws` | 2 | `u_tt.i_swatch_src` | static |
| 262 | `o_cfd_ts_cfg_ts_pres` | 4 | `u_ts.i_ts_pres` | static |
| 266 | `o_cfd_ts_cfg_ts_sel` | 2 | `u_ts.i_ts_sel` | static |
| 268 | `o_cfd_tt_cfg_ccm` | 6 | `u_tt.i_matrix_cycles_last` | static |
| 274 | `o_cfd_trig_cfg_start` | 16 | `u_tt.i_trig_start` | static |
| 290 | `o_cfd_trig_cfg_num` | 7 | `u_tt.i_trig_num` | static |
| 297 | `o_cfd_tt_gap_epe` | 1 | `u_tt.i_gap_epe` | static |
| 298 | `o_cfd_tt_gap_tmg` | 1 | `u_tt.i_gap_tmg` | static |
| 299 | `o_cfd_tt_cfg_refo` | 7 | `u_tt.i_refo` | static |

Total with every row: **306** bits (`LPARA_CANFD_CFG_W`).

## Runtime fields (class R): cannot use the INIT snapshot

| CSR output | Width | Consumer | Proposed path |
|---|---|---|---|
| `o_cfd_ctrl_sleep_req` | 1 | `u_pwr.i_sleep_req` | CMD bit 0 (one pulse per rising edge) |
| `o_cfd_tt_wd_kick` | 1 | `u_tt.i_appwd_kick` | CMD bit 1 (one pulse per rising edge) |
| `o_cfd_tt_clk_ecs` | 1 | `u_tt.i_tt_ecs_cmd_can` | CMD bit 2 (one pulse per rising edge) |
| `o_cfd_tt_gap_nig` | 1 | `u_tt.i_gap_nig` | CMD bit 3 (one pulse per rising edge) |
| `o_cfd_tt_gap_fgp` | 1 | `u_tt.i_gap_fgp` | CMD bit 4 (one pulse per rising edge) |

The CMD word uses 5 of `PARA_CANFD_CMD_W` = 8 bits; the other bits stay 0. `wake_ack`, `sgt` and `ecs` already have their own ports on `u_cdc`.

## CAN-domain inputs with no CSR field of that meaning

- `u_tt.i_swatch_en`

`u_tt.i_tt_en` takes `PARA_CANFD_TT_EN` (designer answer); `swatch_en` and `matrix_cycles_last` have no register and stay open.

## STS bundle, CAN to BUS (inputs with a producer only)

| Bit | CAN producer | Width | CSR input |
|---|---|---|---|
| 0 | `u_tdc.o_tdcv` | 7 | `i_cfd_tdc_tdcv` |
| 7 | `u_bsp.o_sts_dom_stk` | 1 | `i_cfd_sts_dom_stk` |
| 8 | `u_bsp.o_sts_pxe` | 1 | `i_cfd_sts_pxe` |
| 9 | `u_bsp.o_sts_rfdf` | 1 | `i_cfd_sts_rfdf` |
| 10 | `u_bsp.o_sts_rbrs` | 1 | `i_cfd_sts_rbrs` |
| 11 | `u_bsp.o_sts_resi` | 1 | `i_cfd_sts_resi` |
| 12 | `u_bsp.o_sts_init_ack` | 1 | `i_cfd_sts_init_ack` |
| 13 | `u_bsp.o_sts_act` | 2 | `i_cfd_sts_act` |
| 15 | `u_eml.o_err_warning` | 1 | `i_cfd_sts_ew` |
| 16 | `u_eml.o_err_passive` | 1 | `i_cfd_sts_ep` |
| 17 | `u_eml.o_bus_off` | 1 | `i_cfd_sts_bo` |
| 18 | `u_pwr.o_sleep` | 1 | `i_cfd_sts_sleep` |
| 19 | `u_pwr.o_wake_pend` | 1 | `i_cfd_sts_wake_pend` |
| 20 | `u_eml.o_tec` | 9 | `i_cfd_ecnt_tec` |
| 29 | `u_eml.o_rec` | 8 | `i_cfd_ecnt_rec` |
| 37 | `u_eml.o_lec` | 3 | `i_cfd_lec_lec` |
| 40 | `u_eml.o_dlec` | 3 | `i_cfd_lec_dlec` |
| 43 | `u_pn.o_pn_wake_idx` | 4 | `i_cfd_wksrc_wuf_idx` |
| 47 | `u_tt.o_tt_fail_can` | 1 | `i_cfd_tt_sts_tt_fail` |
| 48 | `u_tt.o_tt_err_level_can` | 2 | `i_cfd_tt_sts_ttel` |
| 50 | `u_tt.o_tt_cycle_count_can` | 6 | `i_cfd_tt_sts_cyc_cnt` |
| 56 | `u_tt.o_tt_sync_state_can` | 2 | `i_cfd_tt_sts_sync_st` |
| 58 | `u_tt.o_tt_cycle_time_can` | 16 | `i_cfd_tt_ctime_cyc_time` |
| 74 | `u_tt.o_tt_global_time_can` | 16 | `i_cfd_tt_gtime_glob_time` |
| 90 | `u_tt.o_tt_local_time_can` | 16 | `i_cfd_tt_ltime_loc_time` |
| 106 | `u_tt.o_tt_stopwatch_can` | 16 | `i_cfd_tt_swt_swt_time` |
| 122 | `u_tt.o_tt_qgtp_can` | 1 | `i_cfd_tt_clk_qgtp` |
| 123 | `u_tt.o_tt_qcs_can` | 1 | `i_cfd_tt_clk_qcs` |
| 124 | `u_cfgfix.o_cfg_fix` | 1 | `i_cfd_sts_cfg_fix` |
| 125 | `u_pwr.o_bus_sel` | 1 | `i_cfd_sts_red_act` |
| 126 | `u_tt.o_tt_in_gap_can` | 1 | `i_cfd_tt_gap_in_gap` |
| 127 | `u_pwr.o_sleep_blocked` | 1 | `i_hw_wdata_cfd_wksrc_slp_blk` |
| 128 | `u_pwr.o_wake_src_wuf` | 1 | `i_hw_wdata_cfd_wksrc_src_wuf` |
| 129 | `u_pwr.o_wake_src_trcv` | 1 | `i_hw_wdata_cfd_wksrc_src_trcv` |
| 130 | `u_pwr.o_wake_src_bus` | 1 | `i_hw_wdata_cfd_wksrc_src_bus` |
| 131 | `u_tt.o_tt_master_st_can` | 2 | `i_cfd_tt_sts_master_st` |

Total **133** bits (`LPARA_CANFD_STS_W`). No producer, left open: .

## PNF bundle, BUS to CAN

Groups in this order from bit 0, each the whole array of `PARA_CANFD_PN_NUM` filters: on (1), xtd (1), id (29), idm (29), dlc_en (1), dlc (4), d0 (32), d1 (32), dm0 (32), dm1 (32); `LPARA_CANFD_PNF_W` = 193 x `PARA_CANFD_PN_NUM`.

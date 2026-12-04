# Test results of 2026-12-04 (after DEC-174)

Input of `build_bug_reports.py` (results of the system suite and the unit regression with `rtl/m_canfd_btl.sv` changed by DEC-174, RTL baseline 95a5664 + DEC-174). The test descriptions stay in `tests_inventory.md` (results of 2026-12-03 there are kept as the snapshot of the DV specification).

## 1. System suite

Suite `verification/sim/system_suite_20261204T142029_684148Z` (one suite, 62 builds of `verification/env/system_tests.txt`, run serially, started 2026-12-04 21:20 local time). Log: `research/regression_triage_20261204/system_suite_postfix.log`.

Total: **62 builds, 44 pass, 18 fail**. The failing set is the same 18 builds as on 2026-12-03; comparison of the FAIL lines: `research/regression_triage_20261204/compare_20261203_20261204.txt`.

| Test | Defines | Status | Checks | Run id | Elapsed (s) |
|---|---|---|---|---|---|
| tb_sys_arb | - | pass | 360 | tb_sys_arb_20261204T142029_871806Z | 135.218 |
| tb_sys_boff | - | pass | 60 | tb_sys_boff_20261204T142245_094468Z | 299.657 |
| tb_sys_delerr | - | pass | 113 | tb_sys_delerr_20261204T142744_800159Z | 137.468 |
| tb_sys_err | - | pass | 170 | tb_sys_err_20261204T143002_203680Z | 157.750 |
| tb_sys_esi | - | pass | 159 | tb_sys_esi_20261204T143239_985105Z | 134.282 |
| tb_sys_fd | - | pass | 1171 | tb_sys_fd_20261204T143454_377123Z | 288.093 |
| tb_sys_fd5 | - | pass | 1020 | tb_sys_fd5_20261204T143942_726167Z | 194.734 |
| tb_sys_fderr | - | pass | 404 | tb_sys_fderr_20261204T144257_116530Z | 163.766 |
| tb_sys_fdrep | - | pass | 63 | tb_sys_fdrep_20261204T144540_906801Z | 133.531 |
| tb_sys_fifo | - | pass | 1234 | tb_sys_fifo_20261204T144754_452904Z | 271.812 |
| tb_sys_flt | - | pass | 234 | tb_sys_flt_20261204T145226_278126Z | 232.750 |
| tb_sys_initx | - | simulation_failed | 12 | tb_sys_initx_20261204T145621_734701Z | 225.141 |
| tb_sys_integ | - | pass | 3 | tb_sys_integ_20261204T150014_486271Z | 215.500 |
| tb_sys_irq | - | pass | 126 | tb_sys_irq_20261204T150342_554904Z | 194.719 |
| tb_sys_lbkfd | - | pass | 221 | tb_sys_lbkfd_20261204T150657_227249Z | 246.718 |
| tb_sys_lbkfd5 | - | pass | 221 | tb_sys_lbkfd5_20261204T151104_095672Z | 217.656 |
| tb_sys_mode | - | pass | 168 | tb_sys_mode_20261204T151441_763837Z | 287.547 |
| tb_sys_monitor | - | pass | 337 | tb_sys_monitor_20261204T151929_269374Z | 218.359 |
| tb_sys_ovl | - | pass | 188 | tb_sys_ovl_20261204T152307_514006Z | 399.813 |
| tb_sys_pnwake | - | pass | 60 | tb_sys_pnwake_20261204T152947_365720Z | 248.718 |
| tb_sys_prot | - | pass | 112 | tb_sys_prot_20261204T153402_874987Z | 183.938 |
| tb_sys_pwr | - | pass | 75 | tb_sys_pwr_20261204T153700_160416Z | 182.703 |
| tb_sys_rv | - | pass | 44 | tb_sys_rv_20261204T154002_852411Z | 253.312 |
| tb_sys_saf | - | pass | 14 | tb_sys_saf_20261204T154416_153632Z | 102.938 |
| tb_sys_smoke | - | pass | 22 | tb_sys_smoke_20261204T154559_061037Z | 88.734 |
| tb_sys_srst | - | pass | 11 | tb_sys_srst_20261204T154727_838115Z | 98.781 |
| tb_sys_susp | - | pass | 8 | tb_sys_susp_20261204T154906_638353Z | 101.094 |
| tb_sys_tout | - | pass | 40 | tb_sys_tout_20261204T155047_662078Z | 157.297 |
| tb_sys_ts | - | pass | 22 | tb_sys_ts_20261204T155325_040697Z | 122.875 |
| tb_sys_lock | SAF_LOCK_N=1 | pass | 124 | tb_sys_lock_20261204T155527_911870Z | 124.828 |
| tb_sys_saf_a | SAF_MASK_N=2056 | pass | 14 | tb_sys_saf_a_20261204T155732_795692Z | 105.187 |
| tb_sys_saf_b | SAF_MASK_N=2152 | pass | 14 | tb_sys_saf_b_20261204T155917_931958Z | 100.032 |
| tb_sys_saf_c | SAF_MASK_N=2192 | pass | 14 | tb_sys_saf_c_20261204T160057_954911Z | 97.625 |
| tb_sys_safev | SAF_MASK_N=33 | pass | 24 | tb_sys_safev_20261204T160235_523355Z | 121.000 |
| tb_sys_tsx | TS_EXT_N=1 | pass | 15 | tb_sys_tsx_20261204T160436_593527Z | 124.640 |
| tb_sys_tsx16 | TS_EXT_N=1, TS_W_N=16 | pass | 16 | tb_sys_tsx16_20261204T160641_147571Z | 138.328 |
| tb_sys_clkm | SAF_MASK_N=2064 | pass | 5 | tb_sys_clkm_20261204T160859_680566Z | 185.000 |
| tb_sys_dcls | SAF_MASK_N=4096 | simulation_failed | 177 | tb_sys_dcls_20261204T161204_623763Z | 240.844 |
| tb_sys_dcls | SAF_MASK_N=4096, DCLS_HELD_N=1 | simulation_failed | 177 | tb_sys_dcls_20261204T161605_674667Z | 189.656 |
| tb_sys_dcls_sync | SAF_MASK_N=4096 | pass | 142 | tb_sys_dcls_sync_20261204T161915_126767Z | 136.829 |
| tb_sys_dcls_sync | SAF_MASK_N=4096, DCLS_HELD_N=1 | pass | 142 | tb_sys_dcls_sync_20261204T162131_895031Z | 135.812 |
| tb_sys_rvstop | SAF_MASK_N=4096 | simulation_failed | 18 | tb_sys_rvstop_20261204T162347_756537Z | 122.531 |
| tb_sys_dma | SAF_MASK_N=3072 | pass | 10 | tb_sys_dma_20261204T162550_224086Z | 114.391 |
| tb_sys_dmad | SAF_MASK_N=3072 | simulation_failed | None | tb_sys_dmad_20261204T162744_596262Z | 107.984 |
| tb_sys_e2e | SAF_MASK_N=128 | simulation_failed | 110 | tb_sys_e2e_20261204T162932_589733Z | 210.391 |
| tb_sys_fsmc | SAF_MASK_N=2112 | pass | 15 | tb_sys_fsmc_20261204T163302_961092Z | 108.062 |
| tb_sys_regp | SAF_MASK_N=2052 | pass | 16 | tb_sys_regp_20261204T163451_027090Z | 132.516 |
| tb_sys_txcd | SAF_MASK_N=2304 | simulation_failed | None | tb_sys_txcd_20261204T163703_669450Z | 185.937 |
| tb_sys_rvinj | IRQ_INJ_N=1 | pass | 16 | tb_sys_rvinj_20261204T164009_791309Z | 143.110 |
| tb_sys_rvinj | IRQ_INJ_N=0 | pass | 16 | tb_sys_rvinj_20261204T164232_723920Z | 109.062 |
| tb_sys_tt | TT_EN_N=1 | simulation_failed | 21 | tb_sys_tt_20261204T164421_709466Z | 330.265 |
| tb_sys_ttb | TT_EN_N=1 | simulation_failed | 9 | tb_sys_ttb_20261204T164951_954277Z | 206.813 |
| tb_sys_ttg | TT_EN_N=1 | simulation_failed | 16 | tb_sys_ttg_20261204T165318_745385Z | 226.515 |
| tb_sys_ttm | TT_EN_N=1 | simulation_failed | 3 | tb_sys_ttm_20261204T165705_274083Z | 164.281 |
| tb_sys_ttn | TT_EN_N=1 | simulation_failed | 9 | tb_sys_ttn_20261204T165949_574539Z | 181.922 |
| tb_sys_ttr | TT_EN_N=1 | simulation_failed | 8 | tb_sys_ttr_20261204T170251_502969Z | 160.516 |
| tb_sys_ttw | TT_EN_N=1 | simulation_failed | 6 | tb_sys_ttw_20261204T170532_060478Z | 138.844 |
| tb_sys_ttx0 | TT_EN_N=1 | simulation_failed | None | tb_sys_ttx0_20261204T170750_801758Z | 161.890 |
| tb_sys_san | TT_EN_N=1, SAF_MASK_N=10240 | simulation_failed | 8 | tb_sys_san_20261204T171035_474264Z | 156.953 |
| tb_sys_sand | TT_EN_N=1, SAF_MASK_N=10240 | simulation_failed | None | tb_sys_sand_20261204T171309_707306Z | 158.516 |
| tb_sys_trgp | TT_EN_N=1, SAF_MASK_N=2560 | simulation_failed | 7 | tb_sys_trgp_20261204T171548_206448Z | 154.734 |
| tb_sys_txcp | TT_EN_N=1, SAF_MASK_N=2304 | pass | 7 | tb_sys_txcp_20261204T171822_932441Z | 90.156 |

## 2. Unit regression

`verification/env/run_regression.py`, 2026-12-04: `REGRESSION PASS: 51 of 51 passed` (log `research/regression_triage_20261204/unit_regression_postfix.log`). The eight `btl_osc_*` rows run `tb_btl_osc.sv` with the transmit-point check of TEST-129.

## 3. Reference-node tests

Run 2026-12-04 with DEC-174 (logs `research/regression_triage_20261204/bfm_postfix.log`, `bfm5_postfix.log`).

| Test | Defines | Status | Checks | Run id | Monitor / scoreboard |
|---|---|---|---|---|---|
| tb_sys_bfm | - | pass | 4446 | tb_sys_bfm_20261204T172200_895472Z | BUSMON fail=0 (129 frames, 3 excused by declared allowances); BUSMON-SB 127 of 127 matched |
| tb_sys_bfm5 | - | pass | 4446 | tb_sys_bfm5_20261204T172200_937181Z | BUSMON fail=0 (130 frames, 3 excused); BUSMON-SB 128 of 128 matched |

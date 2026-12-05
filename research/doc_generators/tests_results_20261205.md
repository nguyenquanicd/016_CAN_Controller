# Test results of 2026-12-05 (after DEC-176)

Input of `build_bug_reports.py` (results of the system suite after the testbench and test changes of DEC-176; RTL baseline 95a5664 + DEC-174, unchanged since 2026-12-04, committed as 926a0c5). The test descriptions stay in `tests_inventory.md`. The results of 2026-12-04 (62 builds, 44 pass) are kept in `tests_results_20261204.md`.

## 1. System suite

Three suites run in parallel over the 59 builds of `verification/env/system_tests.txt` (2026-12-05 local time): `verification/sim/system_suite_20261204T210810_015297Z`, `system_suite_20261204T210813_204020Z`, `system_suite_20261204T210816_646389Z`. Logs: `research/regression_triage_20261204/system_suite_tbfix_g{1,2,3}.log`.

Total: **59 builds, 59 pass, 0 fail, 7844 checks**. Every build has `BUSMON SUMMARY ... fail=0` and `BUSMON-SB SUMMARY ... unmatched=0`. "Declared" counts frames accepted by a scoreboard declaration of DEC-176; "abort" counts monitor findings excused by a declared abort.

| Test | Defines | Status | Checks | Run id | Elapsed (s) | Monitor frames / excused / fail | SB matched / declared / unmatched |
|---|---|---|---|---|---|---|---|
| tb_sys_arb | - | pass | 360 | tb_sys_arb_20261204T210810_247192Z | 352.438 | 15 / 0 / 0 | 15 / 0 / 0 |
| tb_sys_boff | - | pass | 60 | tb_sys_boff_20261204T210813_471169Z | 597.375 | 66 / 212 / 0 | 2 / 0 / 0 |
| tb_sys_clkm | +define+SAF_MASK_N=2064 | pass | 5 | tb_sys_clkm_20261204T215757_985332Z | 188.093 | 1 / 0 / 0 | 1 / 0 / 0 |
| tb_sys_dcls | +define+SAF_MASK_N=4096 | pass | 178 | tb_sys_dcls_20261204T220102_894763Z | 252.969 | 11 / 0 / 0 | 10 / 1 / 0 |
| tb_sys_dcls | +define+SAF_MASK_N=4096 +define+DCLS_HELD_N=1 | pass | 178 | tb_sys_dcls_20261204T214836_658834Z | 276.875 | 11 / 0 / 0 | 10 / 1 / 0 |
| tb_sys_dcls_sync | +define+SAF_MASK_N=4096 | pass | 142 | tb_sys_dcls_sync_20261204T220106_000177Z | 212.047 | 5 / 0 / 0 | 5 / 0 / 0 |
| tb_sys_dcls_sync | +define+SAF_MASK_N=4096 +define+DCLS_HELD_N=1 | pass | 142 | tb_sys_dcls_sync_20261204T220515_840972Z | 185.375 | 5 / 0 / 0 | 5 / 0 / 0 |
| tb_sys_delerr | - | pass | 113 | tb_sys_delerr_20261204T210817_347633Z | 331.266 | 7 / 15 / 0 | 3 / 0 / 0 |
| tb_sys_dma | +define+SAF_MASK_N=3072 | pass | 10 | tb_sys_dma_20261204T220438_105333Z | 166.532 | 2 / 0 / 0 | 2 / 0 / 0 |
| tb_sys_e2e | +define+SAF_MASK_N=128 | pass | 113 | tb_sys_e2e_20261204T220821_203952Z | 476.047 | 10 / 0 / 0 | 7 / 3 / 0 |
| tb_sys_err | - | pass | 170 | tb_sys_err_20261204T211402_754446Z | 259.110 | 24 / 17 / 0 | 20 / 0 / 0 |
| tb_sys_esi | - | pass | 159 | tb_sys_esi_20261204T211810_848592Z | 198.969 | 4 / 0 / 0 | 4 / 0 / 0 |
| tb_sys_fd | - | pass | 1171 | tb_sys_fd_20261204T211348_440931Z | 284.656 | 28 / 0 / 0 | 28 / 0 / 0 |
| tb_sys_fd5 | - | pass | 1020 | tb_sys_fd5_20261204T211821_926407Z | 226.719 | 20 / 0 / 0 | 20 / 0 / 0 |
| tb_sys_fderr | - | pass | 404 | tb_sys_fderr_20261204T212129_844140Z | 183.031 | 11 / 2 / 0 | 9 / 0 / 0 |
| tb_sys_fdrep | - | pass | 63 | tb_sys_fdrep_20261204T211833_066019Z | 169.922 | 3 / 1 / 0 | 2 / 0 / 0 |
| tb_sys_fifo | - | pass | 1234 | tb_sys_fifo_20261204T212208_623977Z | 358.078 | 56 / 0 / 0 | 56 / 0 / 0 |
| tb_sys_flt | - | pass | 234 | tb_sys_flt_20261204T212432_852121Z | 237.282 | 27 / 0 / 0 | 27 / 0 / 0 |
| tb_sys_fsmc | +define+SAF_MASK_N=2112 | pass | 15 | tb_sys_fsmc_20261204T215642_454123Z | 190.594 | 1 / 0 / 0 | 1 / 0 / 0 |
| tb_sys_initx | - | pass | 12 | tb_sys_initx_20261204T212123_078144Z | 163.610 | 2 / 2 / 0 | 1 / 0 / 0 |
| tb_sys_integ | - | pass | 3 | tb_sys_integ_20261204T212806_582371Z | 135.062 | 0 / 3 / 0 | 0 / 0 / 0 |
| tb_sys_irq | - | pass | 126 | tb_sys_irq_20261204T212830_147532Z | 231.484 | 6 / 4 / 0 | 4 / 0 / 0 |
| tb_sys_lbkfd | - | pass | 221 | tb_sys_lbkfd_20261204T212406_399233Z | 160.890 | 2 / 0 / 0 | 2 / 0 / 0 |
| tb_sys_lbkfd5 | - | pass | 221 | tb_sys_lbkfd5_20261204T213021_895413Z | 158.937 | 2 / 0 / 0 | 2 / 0 / 0 |
| tb_sys_lock | +define+SAF_LOCK_N=1 | pass | 124 | tb_sys_lock_20261204T213814_991647Z | 253.875 | 6 / 0 / 0 | 6 / 0 / 0 |
| tb_sys_mode | - | pass | 168 | tb_sys_mode_20261204T213221_692814Z | 260.422 | 17 / 8 / 0 | 15 / 0 / 0 |
| tb_sys_monitor | - | pass | 337 | tb_sys_monitor_20261204T212647_197738Z | 205.453 | 13 / 0 / 0 | 13 / 0 / 0 |
| tb_sys_ovl | - | pass | 188 | tb_sys_ovl_20261204T213300_756167Z | 338.438 | 19 / 12 / 0 | 18 / 0 / 0 |
| tb_sys_pnwake | - | pass | 60 | tb_sys_pnwake_20261204T213641_982381Z | 189.234 | 10 / 0 / 0 | 10 / 0 / 0 |
| tb_sys_prot | - | pass | 112 | tb_sys_prot_20261204T213012_684635Z | 187.329 | 6 / 0 / 0 | 6 / 0 / 0 |
| tb_sys_pwr | - | pass | 75 | tb_sys_pwr_20261204T213839_188029Z | 279.734 | 8 / 5 / 0 | 7 / 0 / 0 |
| tb_sys_regp | +define+SAF_MASK_N=2052 | pass | 16 | tb_sys_regp_20261204T220724_584504Z | 183.672 | 1 / 0 / 0 | 1 / 0 / 0 |
| tb_sys_rv | - | pass | 44 | tb_sys_rv_20261204T213959_004416Z | 439.157 | 22 / 1 / 0 | 22 / 0 / 0 |
| tb_sys_rvinj | +define+IRQ_INJ_N=0 | pass | 16 | tb_sys_rvinj_20261204T221028_985483Z | 286.125 | 1 / 0 / 0 | 1 / 0 / 0 |
| tb_sys_rvinj | +define+IRQ_INJ_N=1 | pass | 16 | tb_sys_rvinj_20261204T215959_478377Z | 174.578 | 1 / 0 / 0 | 1 / 0 / 0 |
| tb_sys_rvstop | +define+SAF_MASK_N=4096 | pass | 18 | tb_sys_rvstop_20261204T215313_464188Z | 208.984 | 3 / 3 / 0 | 0 / 0 / 0 |
| tb_sys_saf | - | pass | 14 | tb_sys_saf_20261204T213320_053415Z | 152.546 | 0 / 0 / 0 | 0 / 0 / 0 |
| tb_sys_saf_a | +define+SAF_MASK_N=2056 | pass | 14 | tb_sys_saf_a_20261204T215108_184355Z | 185.688 | 0 / 0 / 0 | 0 / 0 / 0 |
| tb_sys_saf_b | +define+SAF_MASK_N=2152 | pass | 14 | tb_sys_saf_b_20261204T215421_926233Z | 200.594 | 0 / 0 / 0 | 0 / 0 / 0 |
| tb_sys_saf_c | +define+SAF_MASK_N=2192 | pass | 14 | tb_sys_saf_c_20261204T214229_015817Z | 170.672 | 0 / 0 / 0 | 0 / 0 / 0 |
| tb_sys_safev | +define+SAF_MASK_N=33 | pass | 24 | tb_sys_safev_20261204T215413_959812Z | 224.141 | 3 / 0 / 0 | 3 / 0 / 0 |
| tb_sys_san | +define+TT_EN_N=1 +define+SAF_MASK_N=10240 | pass | 8 | tb_sys_san_20261204T221757_681431Z | 407.563 | 9 / 0 / 0 | 4 / 5 / 0 |
| tb_sys_smoke | - | pass | 22 | tb_sys_smoke_20261204T214319_146699Z | 153.016 | 1 / 0 / 0 | 1 / 0 / 0 |
| tb_sys_srst | - | pass | 11 | tb_sys_srst_20261204T214710_580692Z | 195.937 | 2 / 0 / 0 | 2 / 0 / 0 |
| tb_sys_susp | - | pass | 8 | tb_sys_susp_20261204T213552_578539Z | 142.375 | 7 / 0 / 0 | 7 / 0 / 0 |
| tb_sys_tout | - | pass | 40 | tb_sys_tout_20261204T214552_007368Z | 316.125 | 9 / 0 / 0 | 9 / 0 / 0 |
| tb_sys_trgp | +define+TT_EN_N=1 +define+SAF_MASK_N=2560 | pass | 7 | tb_sys_trgp_20261204T223012_419511Z | 329.360 | 14 / 0 / 0 | 4 / 10 / 0 |
| tb_sys_ts | - | pass | 22 | tb_sys_ts_20261204T215026_895951Z | 233.828 | 9 / 0 / 0 | 9 / 0 / 0 |
| tb_sys_tsx | +define+TS_EXT_N=1 | pass | 15 | tb_sys_tsx_20261204T215741_922559Z | 201.062 | 4 / 0 / 0 | 4 / 0 / 0 |
| tb_sys_tsx16 | +define+TS_EXT_N=1 +define+TS_W_N=16 | pass | 16 | tb_sys_tsx16_20261204T214519_685200Z | 196.750 | 4 / 0 / 0 | 4 / 0 / 0 |
| tb_sys_tt | +define+TT_EN_N=1 | pass | 21 | tb_sys_tt_20261204T222128_412145Z | 579.375 | 58 / 0 / 0 | 31 / 27 / 0 |
| tb_sys_ttb | +define+TT_EN_N=1 | pass | 9 | tb_sys_ttb_20261204T220247_397949Z | 380.985 | 31 / 0 / 0 | 18 / 13 / 0 |
| tb_sys_ttg | +define+TT_EN_N=1 | pass | 16 | tb_sys_ttg_20261204T221515_097143Z | 552.313 | 28 / 0 / 0 | 13 / 15 / 0 |
| tb_sys_ttm | +define+TT_EN_N=1 | pass | 3 | tb_sys_ttm_20261204T223107_069653Z | 283.360 | 15 / 0 / 0 | 7 / 8 / 0 |
| tb_sys_ttn | +define+TT_EN_N=1 | pass | 9 | tb_sys_ttn_20261204T220908_379787Z | 528.281 | 24 / 0 / 0 | 11 / 13 / 0 |
| tb_sys_ttr | +define+TT_EN_N=1 | pass | 8 | tb_sys_ttr_20261204T222426_882848Z | 345.453 | 26 / 0 / 0 | 14 / 12 / 0 |
| tb_sys_ttw | +define+TT_EN_N=1 | pass | 6 | tb_sys_ttw_20261204T223550_416727Z | 226.297 | 13 / 0 / 0 | 6 / 7 / 0 |
| tb_sys_txcd | +define+SAF_MASK_N=2304 | pass | 8 | tb_sys_txcd_20261204T221618_370227Z | 310.172 | 6 / 0 / 0 | 6 / 0 / 0 |
| tb_sys_txcp | +define+TT_EN_N=1 +define+SAF_MASK_N=2304 | pass | 7 | tb_sys_txcp_20261204T223936_587756Z | 206.188 | 0 / 0 / 0 | 0 / 0 / 0 |

## 2. Unit regression

Not rerun on 2026-12-05 (no RTL change since 2026-12-04). Result of 2026-12-04: `REGRESSION PASS: 51 of 51 passed` (log `research/regression_triage_20261204/unit_regression_postfix.log`).

## 3. Reference-node tests

Run 2026-12-05 after DEC-176 (logs `research/regression_triage_20261204/bfm_tbfix.log`, `bfm5_tbfix.log`).

| Test | Defines | Status | Checks | Run id | Monitor / scoreboard |
|---|---|---|---|---|---|
| tb_sys_bfm | - | pass | 4446 | tb_sys_bfm_20261204T234342_637990Z | BUSMON fail=0 (129 frames, 3 excused); BUSMON-SB 127 of 127 matched, unmatched 0 |
| tb_sys_bfm5 | - | pass | 4446 | tb_sys_bfm5_20261204T234345_245414Z | BUSMON fail=0 (130 frames, 3 excused); BUSMON-SB 128 of 128 matched, unmatched 0 |

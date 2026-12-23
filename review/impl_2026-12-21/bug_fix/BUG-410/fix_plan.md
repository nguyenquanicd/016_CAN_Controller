# Fix plan - BUG-410

Review ID F-46, severity Low. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced: `tb_sys_b4_cfg` case B4-410 FAIL, run ID `BUG-410_before_1`, run verification/sim/tb_sys_b4_cfg_20261222T120715_195960Z (Verilator 5.054, build +define+SAF_MASK_N=1, N2 DMA_EN=0 and SAF_LEVEL=2 by defparam, seed 1; logs fix_B4/logs/sys_b4_cfg_before_v54_r4.log): ef_num = 100 reads 200 extended words (offset 199, limit 128 words); sf_num = 200 gives 710 standard element reads for one frame and the frame is not stored (the BUG-205 hang). |
| Root cause | `rtl/csr/m_vlsit_csr_canfd.sv:4040` (sf_num 8 bits, ef_num 7 bits, no clamp) and `rtl/m_canfd_rxh.sv:647-661` (`reg_filter_count` loaded from the unclamped value). ef_num 65..127 walks more than 64 elements; sf_num 129..255 makes the 7-bit index wrap and the walk never ends (= BUG-205 of batch B2, PB-26). |
| Requirement clauses | REQ-MSG-003 (up to 128 standard and 64 extended elements) - covered; HDS section 9 closing paragraph (out-of-range scalar fields clamped and cfg_fix set) - covered. |
| Similar-bug sweep | `similar` `_num` fields and `reg_*count <= i_*` (similar.txt): sf_num (csr:4040) and ef_num (csr:4068) = this bug (rxh.sv:659 loads sf_num unclamped). rxf0/rxf1 num are range-checked in rxh.sv:771-803 against RXF_MAX and txe num in txh.sv:801 against TXE_MAX (out-of-range = list treated as invalid, no cfg_fix); rxb/txb/trig num were not traced in phase A (trig is B3). cfg_fix today only ORs btl and eml (m_canfd_cfgfix.sv:23): no BUS-side field sets it. No new bug filed. |
| Change | Clamp in `m_canfd_top.sv` where the CSR fields enter the CAN/BUS config bundle: `sf_num_eff = (sf_num > 128) ? 128 : sf_num`, `ef_num_eff = (ef_num > 64) ? 64 : ef_num`, and OR `(sf_num > 128) | (ef_num > 64)` into cfd_sts.cfg_fix (new input of m_canfd_cfgfix or an OR in top at :3360; cfgfix is CAN-domain - use the CAN copy of the fields). This removes the BUG-205 hang without touching rxh (B2); B2 may still widen `reg_filter_idx` - coordinate one change. |
| Touched signals | `w_cfd_sf_cfg_sf_num`, `w_cfd_ef_cfg_ef_num`, cfg bundle bits, `i_cfd_sts_cfg_fix` (top, csr). |
| Side effects | Software reading back sf_num still sees 200 (the CSR keeps the written value) but the walk uses 128 and cfg_fix = 1 tells it. Risk low. |
| Behavior choices for the engineer | (a) clamp in top + cfg_fix (recommended, single owner B4, also fixes BUG-205); (b) clamp in rxh (B2) only; (c) both. |
| Documents | HDS section 9 list of clamped fields (+sf_num, ef_num); bug report; tell B2 (BUG-205). |
| Stimulus / oracle / coverage | `verification/tests/system/tb_sys_b4_cfg.sv` B4-410: ef_num = 100 -> at most 128 extended words read and the frame stored; sf_num = 200 -> at most 128 element reads per frame and the frame stored. |
| Testcases (<= 5) | 1 `tb_sys_b4_cfg` B4-410 fail-before/pass-after; 2 existing filter system test; 3 B2 BUG-205 test. |
| Lint configurations | `full`, `min`. |
| Files to change | `rtl/m_canfd_top.sv` (B4); coordination with B2 (`m_canfd_rxh.sv`). |

## Decision needed

(a) clamp in top + cfg_fix (recommended, single owner B4, also fixes BUG-205); (b) clamp in rxh (B2) only; (c) both.


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D6): cfg_fix for list sizes above the limit; clamp in the top.
Implementation note: Only the `cfg_fix` part was implemented. B2 BUG-205 (staged) already clamps in `m_canfd_rxh`, so a second clamp in the top would duplicate it.

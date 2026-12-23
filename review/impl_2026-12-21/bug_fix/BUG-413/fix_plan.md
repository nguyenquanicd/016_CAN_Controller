# Fix plan - BUG-413

Review ID F-58, severity High. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally: `check_b4_structural.py elab_illegal` FAIL, run ID `BUG-413_before_1`: SAF_LEVEL 3, SAF_TRG_EN without TT, SAF_DMA_EN without DMA, AUTO_MASK 16384, AUTO_MASK 1 with RAM unbuilt, SAF_RAM_EN 2, SAF_DUP_HELD_EN 2 all ACCEPTED. |
| Root cause | No check in `rtl/m_canfd_top.sv:221-262` for the safety rows: SAF_LEVEL = 3, SAF_TRG_EN without TT, SAF_DMA_EN without DMA, AUTO_MASK = 16384, AUTO_MASK with an unbuilt mechanism, SAF_*_EN = 2, DUP_HELD = 2 all build (slang). Same root cause as BUG-411. |
| Requirement clauses | REQ-SAFE-004 clause 4 ("an explicit single parameter whose required feature is missing shall stop the elaboration") - covered; REQ-PARAM-002 safety rows - covered; clause 2 resolution - BUG-407. |
| Similar-bug sweep | See BUG-411. |
| Change | One elaboration-check block in `rtl/m_canfd_top.sv` right after the parameter list (before the first localparam use, ~line 263): `generate if (<illegal condition>) begin : gen_chk_<name> $error("PARA_CANFD_<X> = %0d: <rule>", PARA_CANFD_<X>); end endgenerate`, one generate-if per line of the HDS section 8 list (master plan in BUG-411; BUG-406/408/413/418 add their rows to the same block). |
| Touched signals | parameters only. |
| Side effects | lint `saf2_dcls_tt` legal; dead_reg_check `flip:SAF_TRG_EN` becomes illegal without TT (pair it). |
| Behavior choices for the engineer | AUTO_MASK with an unbuilt mechanism: error (HDS) vs mask silently (current `& w_saf_build`, safe.sv:220). |
| Documents | None. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py elab_illegal` rows saf_*. |
| Testcases (<= 5) | 1 `check_b4_structural.py elab_illegal` fail-before/pass-after; 2 `param_elab`; 3 `tb_sys_trgp` (TRG with TT, must still build). |
| Lint configurations | `full`, `saf2`. |
| Files to change | `rtl/m_canfd_top.sv` (B4). |

## Decision needed

AUTO_MASK with an unbuilt mechanism: error (HDS) vs mask silently (current `& w_saf_build`, safe.sv:220).


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D9): `$error` when the AUTO_MASK names a mechanism that is not built.

# Fix plan - BUG-408

Review ID F-05, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally: `check_b4_structural.py elab_illegal` FAIL, run ID `BUG-408_before_1`: TS_W 24 and 64, L2 without TT, EXTSYNC without L2, TRIG_NUM 0 and 65 with TT all ACCEPTED by slang. |
| Root cause | No elaboration check for `PARA_CANFD_TS_W` (HDS line 1072: 16 or 32); `rtl/m_canfd_ts.sv:30-31,69,90-101` sizes the counter from the parameter and drops upper bits only for 16, so TS_W = 24/64 builds a design whose stamps do not match the register fields (`cfd_feat0.ts_w32` = (TS_W == 32), top:2623). Same root cause as BUG-411 (master). |
| Requirement clauses | REQ-PARAM-002 example "PARA_CANFD_TS_W other than 16 or 32" - covered; also the TT rows (L2 without TT, EXTSYNC without L2, TRIG_NUM) are added to the same block. |
| Similar-bug sweep | See BUG-411. |
| Change | One elaboration-check block in `rtl/m_canfd_top.sv` right after the parameter list (before the first localparam use, ~line 263): `generate if (<illegal condition>) begin : gen_chk_<name> $error("PARA_CANFD_<X> = %0d: <rule>", PARA_CANFD_<X>); end endgenerate`, one generate-if per line of the HDS section 8 list (master plan in BUG-411; BUG-406/408/413/418 add their rows to the same block). |
| Touched signals | parameters only. |
| Side effects | lint config `dmahs_tsext` uses TS_W = 64 and becomes illegal. |
| Behavior choices for the engineer | See BUG-411. |
| Documents | None. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py elab_illegal` rows ts_w_24, ts_w_64, l2_without_tt, extsync_without_l2, trig_num_*. |
| Testcases (<= 5) | 1 `check_b4_structural.py elab_illegal` fail-before/pass-after; 2 `param_elab`. |
| Lint configurations | `full`, `tt`, `tt_extsync`, `dmahs_tsext`. |
| Files to change | `rtl/m_canfd_top.sv` (B4). |


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D7): TS_W other than 16 or 32 stops the elaboration (64 is illegal).
Implementation note: The lint configuration `dmahs_tsext` now uses TS_W = 32.

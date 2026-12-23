# Fix plan - BUG-406

Review ID PB-35, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally (elaboration, not behavioural - allowed for a parameter-check finding): `check_b4_structural.py elab_illegal` with OSS CAD Suite slang on Windows FAIL, run ID `BUG-406_before_1`: MRAM_AW 7/15, TXBUF_MAX 33, TS_W 24/64, PN_NUM 9, DATA_MAX 10, SAF_LEVEL 3, DMA_HS 2, RXHOLD_DEPTH 3 ACCEPTED; PN_NUM 0, TXBUF_MAX 0, RXBUF_MAX 65, RXHOLD_DEPTH 1 rejected by accident without naming the parameter. Log fix_B4/logs/struct_elab_illegal_before.log. |
| Root cause | `rtl/m_canfd_top.sv:13-262` (parameter list): no `$error`/`$fatal` anywhere in rtl/; values outside the HDS section 8 ranges elaborate silently (slang: 30 of 37 illegal values ACCEPTED, 4 rejected by accident without naming the parameter). Same root cause as BUG-411 (master). |
| Requirement clauses | REQ-PARAM-002: see BUG-411 (one block). Rows owned here: RXHOLD_DEPTH, MRAM_AW, TXBUF_MAX, TS_W, PN_NUM, DATA_MAX, SAF_LEVEL, DMA_HS (the PB-35 examples) - covered. |
| Similar-bug sweep | See BUG-411 (one sweep for all elaboration-check bugs). |
| Change | One elaboration-check block in `rtl/m_canfd_top.sv` right after the parameter list (before the first localparam use, ~line 263): `generate if (<illegal condition>) begin : gen_chk_<name> $error("PARA_CANFD_<X> = %0d: <rule>", PARA_CANFD_<X>); end endgenerate`, one generate-if per line of the HDS section 8 list (master plan in BUG-411; BUG-406/408/413/418 add their rows to the same block). |
| Touched signals | parameters only; no signal. |
| Side effects | See BUG-411 (Verilator -Wno-fatal and existing illegal lint configurations). |
| Behavior choices for the engineer | See BUG-411. |
| Documents | HDS section 8 (no change if the list is complete; add RXHOLD_DEPTH power of two, BUG-418). |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py elab_illegal` rows mram_aw_*, txbuf_*, ts_w_*, pn_num_*, data_max_*, saf_level_3, dma_hs_2, rxhold_*. |
| Testcases (<= 5) | 1 `check_b4_structural.py elab_illegal` fail-before/pass-after; 2 `param_elab` (35 legal configurations must still pass). |
| Lint configurations | `full`, `classic`, `no_tdc` (becomes illegal, see decision). |
| Files to change | `rtl/m_canfd_top.sv` (B4). |


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D7): elaboration `$error` checks in `m_canfd_top`, plus `-Werror-USERERROR -Werror-USERFATAL` in the Verilator flows.

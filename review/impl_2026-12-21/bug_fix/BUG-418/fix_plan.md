# Fix plan - BUG-418

Review ID F-78, severity High. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally: `check_b4_structural.py elab_illegal` FAIL, run ID `BUG-418_before_1`: RXHOLD_DEPTH 3 and TXH_PIPE_STAGES 3 ACCEPTED, RXHOLD_DEPTH 1 rejected by accident, RXF_MAX 1/65 and TXE_MAX 0/33 ACCEPTED. |
| Root cause | Same as BUG-411: no `$error` in a generate-if in `rtl/m_canfd_top.sv`. F-78 is the review row for the HDS list itself; plus the two RTL-only limits not in the HDS: `PARA_CANFD_RXHOLD_DEPTH` must be a power of two >= 2 (`m_canfd_cdc.sv:89-91` uses $clog2 for the gray pointers; 3 builds silently, 1 fails by accident) and `PARA_CANFD_TXH_PIPE_STAGES` <= 2 (`m_canfd_txh.sv:679-703`; 3 builds silently, review F-50). |
| Requirement clauses | REQ-PARAM-002 - covered (with BUG-411); newly found: the two RTL-only limits must be added to HDS section 8 (decision). |
| Similar-bug sweep | See BUG-411. |
| Change | One elaboration-check block in `rtl/m_canfd_top.sv` right after the parameter list (before the first localparam use, ~line 263): `generate if (<illegal condition>) begin : gen_chk_<name> $error("PARA_CANFD_<X> = %0d: <rule>", PARA_CANFD_<X>); end endgenerate`, one generate-if per line of the HDS section 8 list (master plan in BUG-411; BUG-406/408/413/418 add their rows to the same block). Rows owned here: RXHOLD_DEPTH power of two >= 2, TXH_PIPE_STAGES <= 2, RXF_MAX, TXE_MAX. |
| Touched signals | parameters only. |
| Side effects | See BUG-411. |
| Behavior choices for the engineer | Add RXHOLD_DEPTH and TXH_PIPE_STAGES to the HDS list (recommended). |
| Documents | HDS section 8 parameter table and illegal list (+2 rows); bug report. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py elab_illegal` rows rxhold_3, rxhold_1, txh_pipe_3, rxf_max_*, txe_max_*. |
| Testcases (<= 5) | 1 `check_b4_structural.py elab_illegal` fail-before/pass-after; 2 `param_elab`; 3 `full_pipe2` lint build. |
| Lint configurations | `full`, `data12_rxf1`. |
| Files to change | `rtl/m_canfd_top.sv` (B4). |

## Decision needed

Add RXHOLD_DEPTH and TXH_PIPE_STAGES to the HDS list (recommended).


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D7): elaboration checks for RXHOLD_DEPTH, TXH_PIPE_STAGES and RXFIFO_NUM.

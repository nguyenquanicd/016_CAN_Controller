# Fix plan - BUG-411

Review ID F-47, severity High. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally: `check_b4_structural.py elab_illegal` FAIL (37 findings), run ID `BUG-411_before_1`: 30 of 37 illegal values ACCEPTED, 4 rejected without naming the parameter, (niso_without_fd, tdc_ne_fd, tsext_without_ts, ... all listed in the log); 12 of 12 legal configurations build. |
| Root cause | `rtl/m_canfd_top.sv:13-262`: no elaboration check exists (grep `$error|$fatal` in rtl/ = 0). slang on RTL 1853791: 30 of 37 illegal values of HDS section 8 (and of the review) build with 0 errors; 4 fail by accident (PN_NUM = 0, TXBUF_MAX = 0, RXBUF_MAX = 65, RXHOLD_DEPTH = 1) without naming the parameter; all 12 legal configurations build. |
| Requirement clauses | REQ-PARAM-002 / HDS 8 (line 1112) list, one clause per row: NISO without FD; TDC_EN != FD_EN; TS_EXT without TS; L2 without TT; EXTSYNC without L2; TS_W not 16/32; PN_NUM 1-8; TRIG_NUM 1-64 with TT; MRAM_AW 8-14; TXBUF_MAX 1-32; RXBUF_MAX <= 64; RXF_MAX 2-64; DMA_HS 0/1; DATA_MAX one of 8 values and <= 8 without FD; TXE_MAX 1-32; SAF_LEVEL <= 2; SAF_TRG without TT; SAF_DMA without DMA; AUTO_MASK <= 16383 and only built mechanisms; every option 0/1 - all covered by the block. Newly found (not in the HDS list): RXFIFO_NUM 1/2, CELL_TYPE 0/1, RXHOLD_DEPTH power of two >= 2, TXH_PIPE_STAGES <= 2 (BUG-418). |
| Similar-bug sweep | `similar` `$error|$fatal|generate if` (similar.txt): no check in any module, including sub-modules with their own ranges (cdc RXHOLD_DEPTH, txh TXH_PIPE_STAGES). One central block in top is enough (sub-modules are only instantiated from top). |
| Change | One elaboration-check block in `rtl/m_canfd_top.sv` right after the parameter list (before the first localparam use, ~line 263): `generate if (<illegal condition>) begin : gen_chk_<name> $error("PARA_CANFD_<X> = %0d: <rule>", PARA_CANFD_<X>); end endgenerate`, one generate-if per line of the HDS section 8 list (master plan in BUG-411; BUG-406/408/413/418 add their rows to the same block). About 30 generate-ifs, message names the parameter and value. |
| Touched signals | parameters only. |
| Side effects | (1) Verilator 5.054 reports `$error` in a generate as %Warning-USERERROR and continues with `-Wno-fatal` (probe in fix_B4/scripts/dp): run_regression.py, run_system.py and the lint flow would not stop. Add `-Werror-USERERROR -Werror-USERFATAL` to their Verilator commands (verification env, not RTL). (2) Existing illegal configurations: lint `no_tdc` (TDC_EN = 0 with FD = 1) and `dmahs_tsext` (TS_W = 64); dead_reg_check flips `flip:FD_EN`, `flip:TDC_EN`, `flip:TT_L2_EN`, `flip:TT_EXTSYNC_EN`, `flip:SAF_TRG_EN` produce illegal combinations - they must be paired (FD+TDC+NISO, TT+L2, ...). Risk medium (flow churn). |
| Behavior choices for the engineer | (a) TDC_EN must equal FD_EN as the HDS says (drops lint `no_tdc`) vs relax to "TDC_EN <= FD_EN"; (b) add -Werror-USERERROR to the Verilator flows (recommended); (c) add RXFIFO_NUM, CELL_TYPE, RXHOLD_DEPTH, TXH_PIPE_STAGES rows to the HDS list. |
| Documents | HDS section 8 list (+4 rows), lint configs list, `verification/env/tools/dead_reg_check.py` flips; bug report. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py elab_illegal`: each illegal value must fail with a message naming the parameter; each legal configuration must build. |
| Testcases (<= 5) | 1 `check_b4_structural.py elab_illegal` fail-before/pass-after; 2 `param_elab` (35 configurations); 3 full Verilator regression (no false stop). |
| Lint configurations | `full`, `min`, `dmahs_tsext`. |
| Files to change | `rtl/m_canfd_top.sv` (B4); verification env scripts (Verilator flags) and lint configs (outside RTL). |

## Decision needed

(a) TDC_EN must equal FD_EN as the HDS says (drops lint `no_tdc`) vs relax to "TDC_EN <= FD_EN"; (b) add -Werror-USERERROR to the Verilator flows (recommended); (c) add RXFIFO_NUM, CELL_TYPE, RXHOLD_DEPTH, TXH_PIPE_STAGES rows to the HDS list.


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D7): (a) TDC_EN must equal FD_EN; (b) `-Werror-USERERROR -Werror-USERFATAL` in the Verilator flows; (c) the extra rows in HDS section 8.
Implementation note: The lint configuration `no_tdc` was dropped; `classic` gets DATA_MAX = 8. Exception to the ownership rule: the shared Verilator command lines of `run_regression.py` and `run_system.py` were changed.

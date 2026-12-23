# Fix plan - BUG-417

Review ID F-65, severity Low. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced (Verilator 5.054): `wprot_b4_initbits` (tb_wprot_b4) FAIL, run ID `BUG-417_before_1`: a write clearing cfd_ctrl bits 20:19 passes unchanged to the CSR with INIT = 0, with INIT = 1 & CCE = 0 and with the safety lock closed (3 errors); in the window the bits are written (expected). |
| Root cause | `rtl/m_canfd_wprot.sv:46` `LPARA_MASK_CFD_CTRL = 32'h0001_DFFC` excludes cfd_ctrl bits 19 (init_bo_en) and 20 (init_stp_en) (CSR `m_vlsit_csr_canfd.sv:248-249, 2571-2575`, reset 1). They are writable at any time and absent from `spec/regs_canfd.json` and the workbook, although they select a safety reaction (DEC-112) like the protected cfd_saf_rct. |
| Requirement clauses | REQ-SAFE-003 clause 1 (registers that change the protocol/safety configuration writable only with INIT & CCE) - covered (if option A); DEC-112 - covered; register description completeness (workbook/regs_canfd.json) - covered. |
| Similar-bug sweep | `similar` on wprot masks (similar.txt): the mixed registers CTRL, WAKE, TT_WD, TT_CLK, TT_GAP, SAF_CTRL; the other masks were not compared bit by bit with the CSR field list in phase A. No new bug filed. |
| Change | Option A: `LPARA_MASK_CFD_CTRL = 32'h0019_DFFC` (bits 19/20 protected) in `m_canfd_wprot.sv:46`; add both fields to the workbook `spec/CAN_FD_Controller_CSR.xlsx` and `spec/regs_canfd.json` (one combined CSR regeneration with B3 `cfd_tt_mtx.rdlc` reset 0x4). Option B: keep them run-time, only document them. |
| Touched signals | `LPARA_MASK_CFD_CTRL` (wprot:46), `i_cfg_word_ctrl_current` (top:1183-1213). |
| Side effects | Software that toggles init_bo_en at run time must open the window (A). Risk low. |
| Behavior choices for the engineer | A protect (recommended) vs B document as run-time. |
| Documents | Workbook + regs_canfd.json (fields 19/20), HDS cfd_ctrl table; bug report. |
| Stimulus / oracle / coverage | `wprot_b4_initbits` (tb_wprot_b4): a write clearing bits 20:19 with the window closed (INIT = 0, CCE = 0, or lock) keeps them; in the window they are written; run-time bit 13 (sleep_req) always passes. |
| Testcases (<= 5) | 1 `wprot_b4_initbits` fail-before/pass-after; 2 `wprot_init_hold` (existing, regression); 3 `tb_sys_boff` (bus-off INIT path). |
| Lint configurations | `full`. |
| Files to change | `rtl/m_canfd_wprot.sv` (B4), workbook / regs_canfd.json / CSR regeneration (combined with B3). |

## Decision needed

A protect (recommended) vs B document as run-time.


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D12): protect bits 19 and 20 in the configuration window and add them to the workbook.

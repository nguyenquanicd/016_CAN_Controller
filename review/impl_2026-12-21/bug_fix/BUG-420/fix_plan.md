# Fix plan - BUG-420

Review ID F-08, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally: `check_b4_structural.py sva006` FAIL, run ID `BUG-420_before_1`: 0 files with SVA-006 and an `assert property` in rtl/ or verification/. |
| Root cause | No assertion exists in rtl/ or verification/ (no `assert property`, no bind); SVA-006 (HDS line 3773: "a configuration register that the CAN domain uses does not change while INIT is 0", REQ-CLK-002) is not implemented. The crossing audit of `m_canfd_cdc.sv:531-1040` was only skimmed by the review. Not an RTL logic defect: a verification gap. |
| Requirement clauses | REQ-CLK-002: (1) every crossing uses a 7.2 structure - out of scope for phase A (needs a CDC tool or the vlsit-cdc-review skill); (2) configuration changes only with INIT = 1 (quasi-static) - covered by SVA-006 (missing). HDS 15.3 lists 30 SVA IDs: none implemented (newly found, filed as BUG-421). |
| Similar-bug sweep | `similar` `SVA-0\d\d|assert property` over rtl/ and verification/ (similar.txt): 0 assertions; SVA IDs only appear in comments. |
| Change | Add `verification/sva/canfd_sva_bind.sv` with SVA-006 bound to m_canfd_top: `property p_cfg_stable; @(posedge i_clk_can) disable iff (!rst) !w_init_can |-> $stable(w_cfg_can); endproperty` (w_cfg_can is the CAN copy of the 306-bit bundle), compiled in the system flow with `--assert`. CDC audit: run the vlsit-cdc-review skill on m_canfd_cdc (separate task). |
| Touched signals | none (verification). |
| Side effects | Verilator `--assert` slows simulation; the bundle copy may legally change in the clock INIT falls - the property needs `$past(w_init_can)`. Risk low. |
| Behavior choices for the engineer | SVA file location and simulator support (Verilator assert) vs a formal run; whether the CDC audit is part of this bug. |
| Documents | HDS 15.3 (mark SVA-006 implemented); bug report. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py sva006` (an SVA-006 assertion exists); phase B: the bound property passes the system regression and a negative test (force a bundle bit with INIT = 0) fails it. |
| Testcases (<= 5) | 1 `check_b4_structural.py sva006` fail-before/pass-after; 2 system regression with --assert; 3 negative force test. |
| Lint configurations | `full` (no RTL change). |
| Files to change | new `verification/sva/` file, run_system.py (assert flag) - verification only. |

## Decision needed

SVA file location and simulator support (Verilator assert) vs a formal run; whether the CDC audit is part of this bug.


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D14): a bind file under `verification/sva/` (Verilator `--assert`); the CDC audit is a separate vlsit-cdc-review task.
Implementation note: SVA-006 found BUG-422.

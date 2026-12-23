# Fix plan - BUG-416

Review ID F-64, severity Low. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Document-only, reproduced by `check_b4_structural.py readme_status` FAIL, run ID `BUG-416_before_1`: README.md:89 (EN) and :106 (VN) contain the stale sentence. |
| Root cause | `README.md:89` (EN) and `:106` (VN) still say that PARA_CANFD_SAF_DUP_EN does not yet instantiate the duplicate core, while `rtl/m_canfd_top.sv:1657-1821` builds it under `LPARA_CANFD_SAF_BUILD[12]` (gen_dcls) and lint configs saf2_dcls and saf2_dcls_held build it. Document-only (the review said the sentence was not found; it is there, grep confirmed). |
| Requirement clauses | Documentation of REQ-SAFE-010 status - covered. |
| Similar-bug sweep | `similar` "not yet|does not yet|chưa" in README.md (similar.txt): lines 89 and 106 (this bug); other hits are planned-feature notes still true (checked per hit). |
| Change | Edit `README.md:89` and `:106`: state that DUP_EN builds the delayed duplicate core (gen_dcls) with the dcls_held option, and list what remains open (if anything per REQ-SAFE-010). Document-only. |
| Touched signals | none (document). |
| Side effects | None. |
| Behavior choices for the engineer | None. |
| Documents | README.md (EN and VN status lines). |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py readme_status` (the stale sentence must be absent). |
| Testcases (<= 5) | 1 `check_b4_structural.py readme_status` fail-before/pass-after. |
| Lint configurations | none (document). |
| Files to change | `README.md` (B4). |


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option: README status lines updated (English and Vietnamese).

# Fix plan - BUG-123

SM-06 mirrors only the error counters, not the bit timing

| Item | Value |
|---|---|
| Reproduction | Structural check, not behavioural: BUG-123/check_sm06_bit_timing.py -> FAIL (no bit-timing mirror in m_canfd_btl), BUG-123_before_1, check_before.log. |
| Root cause | REQ-SAFE-007 (HDS 294), SM-06 row (4125) and FM-02 (4221) name a bit-timing mirror; rtl/m_canfd_eml.sv:298-318 mirrors TEC/REC only; HDS 18.3 (4203) and the parameter row (1100) already say "error counters". |
| Requirement clauses | REQ-SAFE-007 - covered; FM-02 - newly found; DEC-171 - covered. |
| Similar-bug sweep | none. |
| Change | Option A: HDS only. Option B: bit-timing mirror in m_canfd_btl with a new fault port (top/DCLS, B4). |
| Touched signals | (B) new mirror registers and port |
| Side effects | (B) area and a port change through top/DCLS (B4) - High effort; (A) none. |
| Behavior choices for the engineer | see Decision needed |
| Documents | (A) REQ-SAFE-007: "the error-counter mirror registers shall be compared ..."; SM-06 row; FM-02 drop SM-06; README safety list. |
| Stimulus / oracle / coverage | structural script. |
| Testcases (<= 5) | check_sm06_bit_timing (structural); b1_eml_mirror; tb_sys_safev. |
| Files to change | (A) HDS lines 294, 1100, 4125, 4221; README. (B) rtl/m_canfd_btl.sv + B4 top/dcls. |
| Lint baseline | lint_before_full.log, lint_before_saf2.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
// option B sketch (m_canfd_btl, PARA_CANFD_SAF_CNT_EN == 1): own copy of the t/div/len1/len2 next-state
// logic, o_saf_bt_fault = (reg_t_m != reg_t) | (reg_div_m != reg_div) | ...; ORed into cnt_cmp in the top
```

## Decision needed

Option A: correct REQ-SAFE-007, SM-06 row and FM-02 to "error-counter mirror" (bit timing covered by SM-15/SM-09). Option B: add the mirror. Recommendation: A; this changes the engineer confirmation from Fix RTL to Update document.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: option A (Update document: REQ-SAFE-007, SM-06, FM-02).

## Result (phase B)

- Status: Fixed (document) - awaiting regression.
- Files: spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, README.md.
- Runs: before BUG-123_before_1, BUG-123_doc_before_1; after BUG-123_doc_after_1, BUG-123_after_nb1 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

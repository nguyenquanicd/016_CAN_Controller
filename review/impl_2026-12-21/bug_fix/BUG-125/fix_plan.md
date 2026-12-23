# Fix plan - BUG-125

Stale reg_del_dom_count after a form error in the error delimiter (new, sweep)

| Item | Value |
|---|---|
| Reproduction | BUG-125_before_1 (b1_bsp_del_dom_stale), Verilator 5.054, WSL Ubuntu-24.04: rule-6 event after 7 dominant delimiter samples (expected 8); control passes with 8. |
| Root cause | `rtl/m_canfd_bsp.sv:2008-2024`: cleared only by a recessive ERR_DEL sample, a full sequence or reset (1840). |
| Requirement clauses | HDS 10.8.3 rule 6 - covered. |
| Similar-bug sweep | found by the BUG-104 sweep. |
| Change | Clear the counter outside ERR_DEL. |
| Touched signals | reg_del_dom_count |
| Side effects | none outside the failing scenario. |
| Behavior choices for the engineer | see Decision needed |
| Documents | none. |
| Stimulus / oracle / coverage | tb_bsp_b1 case del_dom_stale (+ control). |
| Testcases (<= 5) | b1_bsp_del_dom_stale - fail/pass; b1_bsp_ovl_dom_after. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
if (reg_fsm_bsp_current_state != ENUM_ST_ERR_DEL) reg_del_dom_count <= 3'd0;
else if (i_sample) begin ... end
```

## Decision needed

Engineer confirmation of the new bug (Pending).

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL as planned.

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-125_before_1; after BUG-125_after_1, BUG-125_after_nb1 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

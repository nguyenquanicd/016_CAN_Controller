# Fix plan - BUG-114

Dominant bit after an overload flag adds REC+8 (rule 2 applies to the error flag)

| Item | Value |
|---|---|
| Reproduction | BUG-114_before_1 (b1_bsp_ovl_dom_after), Verilator 5.054, WSL Ubuntu-24.04: 1 dominant-after-flag event (expected 0). |
| Root cause | `rtl/m_canfd_bsp.sv:2008-2011`: ERR_DEL is shared by error and overload delimiters; the rule-2 event fires after either. |
| Requirement clauses | HDS 10.8.3 rule 2 - covered; rule 6 seq8 events after an overload flag (2012-2017) - newly found, same qualifier. |
| Similar-bug sweep | new BUG-125 (same block). |
| Change | New flop reg_del_after_ovl (set when OVL ends, cleared when ERR_FLAG ends); qualify rule-2/6 events with it. |
| Touched signals | new reg_del_after_ovl; reg_evt_rx_dom_after_flag, reg_evt_*_dom_seq8 |
| Side effects | New flop: reset + frame-start clear - Low. |
| Behavior choices for the engineer | none |
| Documents | No text change; revision history. |
| Stimulus / oracle / coverage | tb_bsp_b1 case ovl_dom_after. |
| Testcases (<= 5) | b1_bsp_ovl_dom_after - fail/pass; b1_bsp_del_dom_stale; bsp_events_dat. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
// 3'b01? arm: reg_del_after_ovl <= (reg_fsm_bsp_current_state == ENUM_ST_OVL);
if ((reg_fsm_bsp_current_state == ENUM_ST_ERR_DEL) && i_sample && !reg_del_after_ovl) begin ... end
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-114_before_1; after BUG-114_after_1, BUG-114_after_nb1, BUG-114_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

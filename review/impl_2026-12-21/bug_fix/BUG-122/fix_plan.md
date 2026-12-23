# Fix plan - BUG-122

dom_stk is raised at the dom_lim-th dominant sample, not above it

| Item | Value |
|---|---|
| Reproduction | BUG-122_before_1 (b1_bsp_dom_stk, lim 16 and 20), Verilator 5.054, WSL Ubuntu-24.04: raised at 16/20 (expected 17/21). |
| Root cause | `rtl/m_canfd_bsp.sv:1802-1805`: reg_dom_count + 1 >= w_dom_limit fires at the limit-th sample. |
| Requirement clauses | REQ-ERR-008 ("exceeds"), HDS 10.8.6, TEST-050 - covered; limit 255 with the saturating counter - still reachable. |
| Similar-bug sweep | rxh 356/740, wake.sv:81 - not defects. |
| Change | Compare the count before the sample with the limit. |
| Touched signals | w_dom_reached, reg_dom_stk, reg_evt_dom_to |
| Side effects | One bit later - intended. |
| Behavior choices for the engineer | none |
| Documents | No text change; revision history. |
| Stimulus / oracle / coverage | tb_bsp_b1 case dom_stk. |
| Testcases (<= 5) | b1_bsp_dom_stk - fail/pass; bsp_events_dat; irq_event_map. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
assign w_dom_reached = (w_dom_limit != 8'd0) & (reg_dom_count >= w_dom_limit);
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-122_before_1; after BUG-122_after_1, BUG-122_after_nb1, BUG-122_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

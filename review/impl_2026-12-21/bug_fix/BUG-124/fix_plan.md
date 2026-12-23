# Fix plan - BUG-124

Stale comment in the m_canfd_btl header

| Item | Value |
|---|---|
| Reproduction | Structural check, not behavioural: BUG-124/check_btl_header.py -> FAIL ("minimum-tq event", line 8), BUG-124_before_1, check_before.log. |
| Root cause | `rtl/m_canfd_btl.sv:8` names a minimum-tq event removed by DEC-104 (REQ-BTL-012). |
| Requirement clauses | REQ-BTL-012 - covered. |
| Similar-bug sweep | similar.txt 0 hits (tool skips comments); manual grep of rtl/: only line 8. |
| Change | Delete "minimum-tq event," from the comment. |
| Touched signals | none |
| Side effects | none. |
| Behavior choices for the engineer | none |
| Documents | none. |
| Stimulus / oracle / coverage | structural script. |
| Testcases (<= 5) | check_btl_header; lint full. |
| Files to change | rtl/m_canfd_btl.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

``*                hard/soft synchronization, edge filter and timing checks.``

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_btl.sv.
- Runs: before BUG-124_before_1; after BUG-124_after_1, BUG-124_after_nb1 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

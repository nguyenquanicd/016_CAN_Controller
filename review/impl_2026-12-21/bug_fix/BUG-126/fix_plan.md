# Fix plan - BUG-126

Bus monitoring mode counts REC+8 per bit of its internally rerouted error flag (new, sweep)

| Item | Value |
|---|---|
| Reproduction | BUG-126_before_1 (b1_bsp_mon_flag, mon=1), Verilator 5.054, WSL Ubuntu-24.04: 6 bit-error-in-flag events (expected 0). |
| Root cause | `rtl/m_canfd_bsp.sv:740-742`, `913-916` (same cause as BUG-118). |
| Requirement clauses | REQ-FUNC-019, ISO 6.6.20 as quoted in DEC-139 - covered. |
| Similar-bug sweep | found by the BUG-118 sweep; DEC-139 REC 49 = 1 + 6 x 8 of this defect. |
| Change | Fixed by the BUG-118 change (w_flag_internal includes i_cfd_ctrl_mon). |
| Touched signals | w_flag_bit_err |
| Side effects | tb_sys_monitor expectation must be re-derived - Medium. |
| Behavior choices for the engineer | see Decision needed |
| Documents | DEC-139 note; HDS 10.8.3. |
| Stimulus / oracle / coverage | tb_bsp_b1 case mon_flag. |
| Testcases (<= 5) | b1_bsp_mon_flag - fail/pass; tb_sys_monitor (system). |
| Files to change | rtl/m_canfd_bsp.sv (shared with BUG-118); HDS; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

see BUG-118.

## Decision needed

Engineer confirmation of the new bug (Pending); same options as BUG-118.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL, option A of BUG-118.

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-126_before_1; after BUG-126_after_1, BUG-126_after_nb1 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).
- Note: Fixed by the same change as BUG-118.

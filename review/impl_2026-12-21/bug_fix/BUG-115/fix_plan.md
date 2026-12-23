# Fix plan - BUG-115

Overload-flag bit errors are not counted when the previous error flag was passive

| Item | Value |
|---|---|
| Reproduction | BUG-115_before_1 (b1_bsp_ovl_bit_err), Verilator 5.054, WSL Ubuntu-24.04: same run as BUG-108. |
| Root cause | `rtl/m_canfd_bsp.sv:913-916`: w_flag_bit_err applies ~reg_err_passive (type of the last error flag) also to ENUM_ST_OVL; an overload flag is always dominant. |
| Requirement clauses | HDS 10.8.3 rules 4/5 - covered; overload flag of an error-passive node - covered; passive error flag - unchanged. |
| Similar-bug sweep | Duplicate root cause of BUG-108; fixed by the same change. |
| Change | Apply ~reg_err_passive only to ERR_FLAG. |
| Touched signals | w_flag_bit_err (tx/rx_bit_err_flag events -> EML +8) |
| Side effects | Same term edited by BUG-118/BUG-126 - one combined edit. |
| Behavior choices for the engineer | none |
| Documents | No text change; revision history. |
| Stimulus / oracle / coverage | tb_bsp_b1 case ovl_bit_err. |
| Testcases (<= 5) | b1_bsp_ovl_bit_err - fail/pass; b1_bsp_silent_flag (same term); bsp_events_dat. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
assign w_flag_bit_err = i_sample & w_rx_wire_bit &
                        (((reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) & ~reg_err_passive) |
                          (reg_fsm_bsp_current_state == ENUM_ST_OVL));
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-115_before_1; after BUG-115_after_1, BUG-115_after_nb1 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).
- Note: Fixed by the same change as BUG-108.

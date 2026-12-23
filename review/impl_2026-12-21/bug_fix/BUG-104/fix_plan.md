# Fix plan - BUG-104

Stale reg_err_del_count shortens an overload delimiter

| Item | Value |
|---|---|
| Reproduction | BUG-104_before_1 (b1_bsp_ovl_after_err), Verilator 5.054, WSL Ubuntu-24.04: overload delimiter 1 bit (expected 8). |
| Root cause | `rtl/m_canfd_bsp.sv:1691-1693`: arm 3'b01? (flag done) clears reg_err_del_first_seen but not reg_err_del_count; after an error delimiter ended by a dominant 8th bit (-> OVL, 1228) the count stays 7 and w_err_del_done (984-986) ends the overload delimiter after one recessive bit. |
| Requirement clauses | REF-007 6.6.16 / HDS 10.8.2 (8-bit overload delimiter) - covered; error delimiter after an overload flag - covered by the same arm. |
| Similar-bug sweep | reg_interm_count (BUG-105), reg_del_dom_count (new BUG-125); reg_suspend_count, reg_crc_wait_count - not defects. |
| Change | Clear reg_err_del_count in the 3'b01? arm. |
| Touched signals | reg_err_del_count (w_err_del_done, OVL transition 1228) |
| Side effects | Only the failing scenario changes - Low. |
| Behavior choices for the engineer | none |
| Documents | No text change; revision history. |
| Stimulus / oracle / coverage | tb_bsp_b1 case ovl_after_err. |
| Testcases (<= 5) | b1_bsp_ovl_after_err - fail/pass; bsp_events_dat; bsp_frame_rx. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
3'b01?: begin
  reg_err_del_count <= 4'd0;
  reg_err_del_first_seen <= 1'b0;
end
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-104_before_1; after BUG-104_after_1, BUG-104_after_nb1, BUG-104_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

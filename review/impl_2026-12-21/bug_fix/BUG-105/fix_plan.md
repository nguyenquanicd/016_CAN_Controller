# Fix plan - BUG-105

Stale reg_interm_count after INTERM -> OVL shortens the following intermission

| Item | Value |
|---|---|
| Reproduction | BUG-105_before_1 (b1_bsp_interm_after_ovl: next intermission 2 / 1 bits after OVL at bit 1 / 2), BUG-105_before_2 (b1_bsp_ovl_after_err: 2 bits), Verilator 5.054, WSL Ubuntu-24.04. |
| Root cause | `rtl/m_canfd_bsp.sv:1650-1655`: reg_interm_count advances also on the step that leaves INTERM for OVL and is cleared only at a frame start (1580) or at 2. |
| Requirement clauses | HDS 10.7.5 (3-bit intermission after an overload frame) - covered; o_hard_sync_en uses reg_interm_count != 0 (ISO 7.3.5.1 c) - newly found, wrong hard-sync window with the stale count, fixed by the same change; SOF at bit 3 - covered. |
| Similar-bug sweep | see BUG-104. |
| Change | Clear reg_interm_count when the next state is not INTERM. |
| Touched signals | reg_interm_count (w_rx_sof_start, o_hard_sync_en, INTERM exits) |
| Side effects | Hard-sync window after an overload frame moves to bits 2-3 - intended. |
| Behavior choices for the engineer | none |
| Documents | No text change; revision history. |
| Stimulus / oracle / coverage | tb_bsp_b1 cases interm_after_ovl, ovl_after_err. |
| Testcases (<= 5) | b1_bsp_interm_after_ovl, b1_bsp_ovl_after_err - fail/pass; bsp_frame_tx - back-to-back frames; bsp_events_dat. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
ENUM_ST_INTERM: begin
  if ((reg_interm_count == 4'd2) || (w_fsm_bsp_nxt_state != ENUM_ST_INTERM))
    reg_interm_count <= 4'd0;
  else
    reg_interm_count <= reg_interm_count + 4'd1;
end
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-105_before_1, BUG-105_before_2; after BUG-105_after_1, BUG-105_after_2, BUG-105_after_nb1, BUG-105_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

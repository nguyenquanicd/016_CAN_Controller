# Fix plan - BUG-102

Bus-off recovery is not treated as bus integration by the BTL

| Item | Value |
|---|---|
| Reproduction | BUG-102_before_1 (b1_bsp_busoff_integ), Verilator 5.054, WSL Ubuntu-24.04: 20 recovery samples, all with o_bus_integrating or o_hard_sync_en low (expected 0). |
| Root cause | `rtl/m_canfd_bsp.sv:773-779`: `o_bus_integrating` / `o_hard_sync_en` decode ENUM_ST_INTEG (and IDLE/INTERM/SUSP) but not the recovery state BUS_OFF with `w_bo_recover` (546): no hard sync and no EFBI filter during recovery. |
| Requirement clauses | REQ-BTL-004 - covered; REQ-BTL-010 / HDS 10.6.7 ("Bus-off recovery uses the corresponding recovery condition") - covered; HDS port table `i_bus_integrating` ("bus integration or bus-off recovery") - covered; bus-off before the restart request (w_bo_recover = 0) - newly found, stays 0; REQ-ERR-007 do-not-transmit - unchanged. |
| Similar-bug sweep | reg_evt_idle11 (2003) already uses INTEG || w_bo_recover - consistent; no new bug. |
| Change | Add w_bo_recover to both decodes. |
| Touched signals | o_bus_integrating, o_hard_sync_en (m_canfd_btl, top, DCLS compare) |
| Side effects | Hard sync and EFBI in recovery - intended; DCLS both lanes same; tb_sys_boff recovery timing may shift - Low, re-run. |
| Behavior choices for the engineer | none |
| Documents | No text change (HDS already requires it); revision history. README: none. |
| Stimulus / oracle / coverage | tb_bsp_b1 case busoff_integ. |
| Testcases (<= 5) | b1_bsp_busoff_integ - fail/pass; btl_efbi_m1 - filter neighbour; bsp_frame_rx - normal path; pwr_eml_dec112 - recovery neighbour. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
o_bus_integrating = (reg_fsm_bsp_current_state == ENUM_ST_INTEG) | w_bo_recover;
o_hard_sync_en    = (reg_fsm_bsp_current_state == ENUM_ST_INTEG) | w_bo_recover | ... ;  // rest unchanged
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-102_before_1; after BUG-102_after_1, BUG-102_after_nb1, BUG-102_after_nb2, BUG-102_after_nb3 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

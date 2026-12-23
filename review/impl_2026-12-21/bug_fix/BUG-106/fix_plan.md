# Fix plan - BUG-106

SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD)

| Item | Value |
|---|---|
| Reproduction | BUG-106_before_1 (b1_bsp_sof_after_ack2), Verilator 5.054, WSL Ubuntu-24.04: 1 frame stored (expected 2). |
| Root cause | `rtl/m_canfd_bsp.sv:607-613`: IDLE SOF needs reg_idle_count >= 11; the counter (1749-1764) is cleared by the tolerated dominant ACK delimiter (REQ-FUNC-013), leaving EOF 7 + intermission 3 = 10 recessive samples. |
| Requirement clauses | REF-007 (bus idle: any dominant bit is SOF) - covered; IDLE from INTEG - unchanged (11 already counted); IDLE from SUSP - covered; bus-off recovery / restricted re-integration go through INTEG - newly found, the 11 term is redundant. |
| Similar-bug sweep | w_rx_sof_pre (611-613) uses the same term - part of the fix. |
| Change | See Decision needed (option A: drop the idle-count term in IDLE). |
| Touched signals | w_rx_sof_start, w_rx_sof_pre (reg_idle_count kept for recovery) |
| Side effects | A dominant bit in IDLE always starts a frame (ISO) - intended. |
| Behavior choices for the engineer | see Decision needed |
| Documents | HDS 10.7.5 IDLE row: "any dominant sample in IDLE is a SOF". |
| Stimulus / oracle / coverage | tb_bsp_b1 case sof_after_ack2. |
| Testcases (<= 5) | b1_bsp_sof_after_ack2 - fail/pass; bsp_ack_tolerance - owner of REQ-FUNC-013; bsp_frame_rx; bsp_rand. |
| Files to change | rtl/m_canfd_bsp.sv; HDS 10.7.5; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
// option A
assign w_rx_sof_start = i_sample & ~w_rx_wire_bit &
                        ((reg_fsm_bsp_current_state == ENUM_ST_IDLE) | ...);   // no reg_idle_count term
assign w_rx_sof_pre   = (reg_fsm_bsp_current_state == ENUM_ST_IDLE) & ~i_rx_sync & ~reg_rx_start_seen;
```

## Decision needed

Option A: remove the reg_idle_count >= 11 term from the IDLE SOF decodes (IDLE is entered only after 11 counted bits or a complete intermission/suspend). Option B: load reg_idle_count with 11 when INTERM ends. Option C: lower the IDLE threshold to 3. Recommendation: A.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: option A (remove the idle-count term of the IDLE SOF decode).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-106_before_1; after BUG-106_after_1, BUG-106_after_nb1, BUG-106_after_nb2, BUG-106_after_nb3 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

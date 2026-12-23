# Fix plan - BUG-107

Acknowledged remote frame gives no rx_success when PARA_CANFD_RTR_EN=0

| Item | Value |
|---|---|
| Reproduction | BUG-107_before_1 (b1_bsp_rtr_rx_rtr0, RTR_EN=0), Verilator 5.054, WSL Ubuntu-24.04: rx_success 0 (expected 1); control b1_bsp_rtr_rx (RTR_EN=1) passes. |
| Root cause | `rtl/m_canfd_bsp.sv:993-994`: the RTR_EN=0 term removes the frame from w_rx_end_good, which also gates reg_evt_rx_success (1980-1983) and so the REC decrement, although the frame was acknowledged. |
| Requirement clauses | REQ-FUNC-002 (acknowledged, discarded) - covered; ISO rule 8 (REC decrement) - newly found; rxh:640 (B2) - consistent. |
| Similar-bug sweep | rxh.sv:640 - not a defect. |
| Change | Separate the success term from the store term. |
| Touched signals | reg_evt_rx_success, reg_rx_frame_valid_can |
| Side effects | REC decrement after a discarded remote frame - intended. |
| Behavior choices for the engineer | none |
| Documents | REQ-FUNC-002: "a received remote frame counts as a successful reception although it is not stored". |
| Stimulus / oracle / coverage | tb_bsp_b1 case rtr_rx, RTR_EN=0/1. |
| Testcases (<= 5) | b1_bsp_rtr_rx_rtr0 (RTR_EN=0) - fail/pass; b1_bsp_rtr_rx (RTR_EN=1); bsp_frame_rx. |
| Files to change | rtl/m_canfd_bsp.sv; HDS REQ-FUNC-002; bug report. |
| Lint baseline | lint_before_full.log, lint_before_min.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
assign w_rx_ok_good  = w_tx_end_good & ~reg_tx_role & reg_rx_store_en;
assign w_rx_end_good = w_rx_ok_good & ~(reg_rx_rtr & ~reg_frame_fd & (PARA_CANFD_RTR_EN != 32'd1));
if (w_rx_ok_good  && !i_pwr_silent) reg_evt_rx_success <= 1'b1;
if (w_rx_end_good && !i_pwr_silent) reg_rx_frame_valid_can <= 1'b1;
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-107_before_1; after BUG-107_after_1, BUG-107_after_nb1, BUG-107_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

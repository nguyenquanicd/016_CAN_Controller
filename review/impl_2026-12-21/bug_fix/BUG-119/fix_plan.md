# Fix plan - BUG-119

PARA_CANFD_RTR_EN=0 does not block remote-frame transmission

| Item | Value |
|---|---|
| Reproduction | BUG-119_before_1 (b1_bsp_rtr_tx_rtr0, RTR_EN=0), Verilator 5.054, WSL Ubuntu-24.04: 1 remote frame sent (expected 0); control RTR_EN=1 passes. |
| Root cause | `rtl/m_canfd_bsp.sv:1384, 686, 692, 524-528` use the element RTR bit without PARA_CANFD_RTR_EN; `m_canfd_txh.sv:773-775` (B2) passes it. |
| Requirement clauses | REQ-FUNC-002 - covered; behaviour of such an element - unspecified, Decision needed. |
| Similar-bug sweep | txh.sv:773-775 (B2) - only for option B; rxh:640 - not a defect. |
| Change | Gate the element RTR bit with the parameter in the BSP. |
| Touched signals | reg_tx_rtr, w_tx_len_cfg, w_tx_dlc_cfg |
| Side effects | Element sent as a data frame with its DLC payload - Low. |
| Behavior choices for the engineer | see Decision needed |
| Documents | REQ-FUNC-002 and the RTR_EN parameter row: "with RTR_EN = 0 the RTR bit of a Tx element is ignored". README parameter table: same. |
| Stimulus / oracle / coverage | tb_bsp_b1 case rtr_tx RTR_EN=0/1. |
| Testcases (<= 5) | b1_bsp_rtr_tx_rtr0 (RTR_EN=0) - fail/pass; b1_bsp_rtr_tx (RTR_EN=1); bsp_frame_tx. |
| Files to change | rtl/m_canfd_bsp.sv; option B rtl/m_canfd_txh.sv [B2]; HDS; README; bug report. |
| Lint baseline | lint_before_full.log, lint_before_min.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
w_tx_rtr_eff = w_tx_header0[29] & (PARA_CANFD_RTR_EN == 32'd1);
reg_tx_rtr <= w_tx_rtr_eff;   // and use w_tx_rtr_eff at 524-528, 686, 692, 1386
```

## Decision needed

Option A: send as a data frame (RTR ignored) - B1 only. Option B: do not send, report the buffer failed/cancelled (TXH, B2). Recommendation: A.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: option A (RTR bit ignored, sent as a data frame).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, README.md.
- Runs: before BUG-119_before_1; after BUG-119_after_1, BUG-119_after_nb1, BUG-119_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

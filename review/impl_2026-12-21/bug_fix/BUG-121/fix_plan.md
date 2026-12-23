# Fix plan - BUG-121

Stored Rx BRS flag is masked by cfd_ctrl.brse

| Item | Value |
|---|---|
| Reproduction | BUG-121_before_1 (b1_bsp_rx_brs_brse0, brse=0), Verilator 5.054, WSL Ubuntu-24.04: stored BRS 0 (expected 1). |
| Root cause | `rtl/m_canfd_bsp.sv:1466`: reg_frame_brs <= w_rx_bit & i_cfd_ctrl_brse for a receiver; the BTL switches on the received bit (btl:417-418). |
| Requirement clauses | Rx element BRS - covered; transmitter BRS (1387) - unchanged; TDC enable (818, tx only) - unchanged. |
| Similar-bug sweep | BUG-113 uses the same register - consistent. |
| Change | Store the received bit unmasked for a receiver. |
| Touched signals | reg_frame_brs |
| Side effects | Transmitter value unchanged. |
| Behavior choices for the engineer | none |
| Documents | brse field text: "controls only the BRS bit the node sends". |
| Stimulus / oracle / coverage | tb_bsp_b1 case rx_brs_brse0. |
| Testcases (<= 5) | b1_bsp_rx_brs_brse0 - fail/pass; bsp_iso_rx; tdc_m1. |
| Files to change | rtl/m_canfd_bsp.sv; HDS brse text; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
ENUM_ST_BRS: reg_frame_brs <= reg_tx_role ? reg_tx_brs : w_rx_bit;
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-121_before_1; after BUG-121_after_1, BUG-121_after_nb1, BUG-121_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

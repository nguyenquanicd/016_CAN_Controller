# Fix plan - BUG-103

Rx timestamp is not captured for a frame received after a lost arbitration

| Item | Value |
|---|---|
| Reproduction | BUG-103_before_1 (b1_bsp_ts_arbloss), Verilator 5.054, WSL Ubuntu-24.04: stored id 123, rx timestamp 0, counter at the SOF sample 1136. |
| Root cause | `rtl/m_canfd_bsp.sv:1436` loads reg_rx_timestamp only at a receive SOF and 1547 only for a transmitter; o_rx_sof_sample (822) is masked by w_tx_start | w_tx_join; the arbitration-loss block (1502-1507) does not copy the Tx SOF timestamp. |
| Requirement clauses | REQ-TS-002 - covered; loopback timestamp (1547) - unchanged; TTCAN reference message after a lost arbitration (B3 time mark) - newly found, B3 to check its own SOF source. |
| Similar-bug sweep | PN wake filter o_rx_sof_sample masked by tx - not a defect (sleeping node never transmits). |
| Change | Copy i_tx_timestamp_can into reg_rx_timestamp at arbitration loss. |
| Touched signals | reg_rx_timestamp (-> Rx element via m_canfd_rxh) |
| Side effects | i_tx_timestamp_can holds the SOF value for the whole frame (m_canfd_ts) - Low. |
| Behavior choices for the engineer | none |
| Documents | HDS 10.14 timestamp capture: "a frame received after a lost arbitration carries the time of the SOF the node sent". README: none. |
| Stimulus / oracle / coverage | tb_bsp_b1 case ts_arbloss. |
| Testcases (<= 5) | b1_bsp_ts_arbloss - fail/pass; bsp_events_arb - arbitration neighbour; bsp_frame_rx - normal Rx. |
| Files to change | rtl/m_canfd_bsp.sv; HDS 10.14; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
if (w_arb_loss) begin
  reg_tx_role <= 1'b0;
  reg_rx_store_en <= 1'b1;
  reg_rx_timestamp <= i_tx_timestamp_can;   // own SOF of this frame (REQ-TS-002)
  reg_tx_buf_valid <= 1'b0;
end
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-103_before_1; after BUG-103_after_1, BUG-103_after_nb1, BUG-103_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

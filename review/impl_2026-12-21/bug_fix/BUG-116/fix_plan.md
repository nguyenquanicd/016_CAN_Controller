# Fix plan - BUG-116

Pending passive-ACK decision survives an INIT and later adds TEC+8 to an unrelated error

| Item | Value |
|---|---|
| Reproduction | BUG-116_before_1 (b1_bsp_passive_ack_init), Verilator 5.054, WSL Ubuntu-24.04: 1 TEC event after INIT release (expected 0). |
| Root cause | `rtl/m_canfd_bsp.sv:1926-1945`: reg_tx_passive_ack_pending is cleared only at flag completion; INIT (1241-1242) abandons the flag. |
| Requirement clauses | HDS 10.8.3 exception 1 - covered; INIT abandon - covered; restricted-operation exit (w_rest_exc) - newly found, same clear. |
| Similar-bug sweep | reg_tx_passive_ack_dom_seen - part of the fix. |
| Change | Clear the pending pair when the FSM leaves ERR_FLAG to any state other than ERR_DEL. |
| Touched signals | reg_tx_passive_ack_pending, reg_tx_passive_ack_dom_seen |
| Side effects | Normal path unchanged. |
| Behavior choices for the engineer | none |
| Documents | No text change; revision history. |
| Stimulus / oracle / coverage | tb_bsp_b1 case passive_ack_init. |
| Testcases (<= 5) | b1_bsp_passive_ack_init - fail/pass; bsp_events_arb; init_pnf. |
| Files to change | rtl/m_canfd_bsp.sv; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
if (reg_tx_passive_ack_pending && (w_fsm_bsp_nxt_state != ENUM_ST_ERR_FLAG) &&
    (w_fsm_bsp_nxt_state != ENUM_ST_ERR_DEL)) begin
  reg_tx_passive_ack_pending <= 1'b0;
  reg_tx_passive_ack_dom_seen <= 1'b0;
end
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv.
- Runs: before BUG-116_before_1; after BUG-116_after_1, BUG-116_after_nb1, BUG-116_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

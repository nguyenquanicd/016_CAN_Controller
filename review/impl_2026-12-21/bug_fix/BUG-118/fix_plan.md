# Fix plan - BUG-118

A silent node (sleep, wake pending, restart) counts REC+8 per bit of its suppressed error flag

| Item | Value |
|---|---|
| Reproduction | BUG-118_before_1 (b1_bsp_silent_flag), Verilator 5.054, WSL Ubuntu-24.04: 6 bit-error-in-flag events (expected 0). |
| Root cause | `rtl/m_canfd_bsp.sv:740-742` forces the Tx bit recessive while i_pwr_silent; w_flag_bit_err (913-916) compares with the bus. |
| Requirement clauses | REQ-PWR-007 / HDS 10.15.6 ("as in a listening node") - covered; bus monitoring mode (ISO 6.6.20) - newly found -> new BUG-126; rule-2/6 reads after a suppressed flag - see Decision needed. |
| Similar-bug sweep | new BUG-126 (reproduced); restricted operation avoids ERR_FLAG (1245) - not a defect. |
| Change | Treat the read-back of a suppressed (internal) flag as the sent value. |
| Touched signals | w_flag_bit_err |
| Side effects | tb_sys_monitor (SYS-C-18m, DEC-139) expects REC 49 = the defect value - Medium, expectation to be re-derived; combined with BUG-108. |
| Behavior choices for the engineer | see Decision needed |
| Documents | HDS 10.15.6, 10.8.3: "a node whose flag is suppressed reads its own flag bits as sent"; correct the DEC-139 REC 49 explanation. |
| Stimulus / oracle / coverage | tb_bsp_b1 cases silent_flag, mon_flag. |
| Testcases (<= 5) | b1_bsp_silent_flag - fail/pass; b1_bsp_mon_flag; b1_bsp_ovl_bit_err; bsp_events_dat. |
| Files to change | rtl/m_canfd_bsp.sv; HDS 10.15.6, 10.8.3, DEC-139; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
w_flag_internal = i_pwr_silent | i_cfd_ctrl_mon;   // flag rerouted internally (ISO 6.6.20)
assign w_flag_bit_err = i_sample & w_rx_wire_bit & ~w_flag_internal &
                        (((reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) & ~reg_err_passive) |
                          (reg_fsm_bsp_current_state == ENUM_ST_OVL));
```

## Decision needed

Option A: gate only the flag bit error for silent and monitor nodes. Option B: route them like restricted operation (no ERR_FLAG, counters unchanged). Option C: A plus internal read for rules 2/6. Recommendation: A.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: option A (no flag bit error for silent and monitor nodes).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-118_before_1; after BUG-118_after_1, BUG-118_after_nb1, BUG-118_after_nb2, BUG-118_after_nb3 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).
- Note: tb_sys_monitor checks only an increase of REC, so its expectation did not change; the DEC-139 explanation was corrected.

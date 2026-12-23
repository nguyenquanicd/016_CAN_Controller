# Fix plan - BUG-110

Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error interrupt

| Item | Value |
|---|---|
| Reproduction | BUG-110_before_1 (b1_bsp_rx_crc_lec), Verilator 5.054, WSL Ubuntu-24.04: 0 error starts, code 0 (expected 6). |
| Root cause | `rtl/m_canfd_bsp.sv:1902-1913`: the capture fires on w_err_first || w_del_form_err; a receiver CRC error starts its flag through w_crc_flag_start (951-954), which is not in w_err_detect. |
| Requirement clauses | HDS 10.8.4 / lec code 6 - covered; protocol-error interrupt - covered; phase lec vs dlec for FD - newly found, Decision needed; restricted operation still records lec - covered. |
| Similar-bug sweep | w_rx_sbc_err (stuff-count error) - same path, part of the fix. |
| Change | Add w_crc_flag_start to the capture condition. |
| Touched signals | reg_err_start, reg_err_phase_data, reg_err_code, reg_err_seen |
| Side effects | New lec/irq events for CRC errors; system tests tb_sys_err / tb_sys_fderr - Medium, re-run. |
| Behavior choices for the engineer | see Decision needed |
| Documents | HDS 10.8.4 and lec/dlec field text: "a CRC error is recorded with code 6 when the receiver starts its CRC error flag". |
| Stimulus / oracle / coverage | tb_bsp_b1 case rx_crc_lec. |
| Testcases (<= 5) | b1_bsp_rx_crc_lec - fail/pass; bsp_events_dat; bsp_iso_rx. |
| Files to change | rtl/m_canfd_bsp.sv; HDS 10.8.4 + register text; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
if (w_err_first || w_del_form_err || (w_crc_flag_start && !reg_err_seen)) begin
  reg_err_start <= 1'b1;
  reg_err_phase_data <= w_crc_flag_start ? (reg_frame_fd & reg_frame_brs) : i_data_phase;
  ... // default arm gives 3'b110
```

## Decision needed

FD frame with BRS: Option A record in DLEC (CRC sent at the data rate). Option B record in LEC (flag in nominal phase). Recommendation: A for BRS frames, LEC otherwise.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: option A (dlec for FD frames with BRS, lec otherwise).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-110_before_1; after BUG-110_after_1, BUG-110_after_nb1, BUG-110_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

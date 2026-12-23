# Fix plan - BUG-112

Error-counter mirror lacks the restricted-operation hold of the primary counters

| Item | Value |
|---|---|
| Reproduction | BUG-112_before_1 (b1_eml_mirror), Verilator 5.054, WSL Ubuntu-24.04: same run as BUG-111. |
| Root cause | `rtl/m_canfd_eml.sv:304-315`: the mirror lacks the `else if (i_cfd_ctrl_rest)` hold of the primary counters (167-169). |
| Requirement clauses | REQ-SAFE-007 - covered; REQ-FUNC-020 freeze - covered for the mirror; DEC-171 (own next-state copy) - covered. |
| Similar-bug sweep | Duplicate root cause of BUG-111. |
| Change | Add the hold branch to p_ff_safety_mirror. |
| Touched signals | reg_tec_mirror, reg_rec_mirror, o_saf_fault |
| Side effects | Shared input (common cause, accepted by DEC-171) - Low. |
| Behavior choices for the engineer | none |
| Documents | HDS 10.8.3 design paragraph: "the mirror holds in restricted operation". |
| Stimulus / oracle / coverage | tb_eml_b1. |
| Testcases (<= 5) | b1_eml_mirror (SAF_CNT_EN=1) - fail/pass; pwr_eml_dec112; tb_sys_safev (system). |
| Files to change | rtl/m_canfd_eml.sv; HDS 10.8.3; bug report. |
| Lint baseline | lint_before_full.log, lint_before_saf2.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
end else if (i_cfd_ctrl_rest) begin
  reg_tec_mirror <= reg_tec_mirror;
  reg_rec_mirror <= reg_rec_mirror;
end else begin
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_eml.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-112_before_1; after BUG-112_after_1, BUG-112_after_nb1 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).
- Note: Fixed by the same change as BUG-111.

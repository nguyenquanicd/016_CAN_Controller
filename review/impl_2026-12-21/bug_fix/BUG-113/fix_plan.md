# Fix plan - BUG-113

cfd_sts.rbrs and cfd_sts.resi read the wrong signals

| Item | Value |
|---|---|
| Reproduction | BUG-113_before_1 (b1_bsp_sts_rbrs_resi), Verilator 5.054, WSL Ubuntu-24.04: rbrs=0 resi=0 (expected 1 1). |
| Root cause | `rtl/m_canfd_bsp.sv:801-802`: o_sts_rbrs = i_data_phase, o_sts_resi = reg_rx_res; the last-frame registers reg_rx_frame_brs/esi exist (1538-1542). |
| Requirement clauses | cfd_sts rbrs/resi (FD-10 software step) - covered; pxe (res bit) - unchanged. |
| Similar-bug sweep | o_sts_pxe - not a defect. |
| Change | Drive the status from the last-frame registers. |
| Touched signals | o_sts_rbrs, o_sts_resi |
| Side effects | Loopback frames update them too (as rfdf) - consistent. |
| Behavior choices for the engineer | none |
| Documents | Register table cfd_sts: "rbrs/resi: BRS and ESI of the last stored frame". |
| Stimulus / oracle / coverage | tb_bsp_b1 case sts_rbrs_resi. |
| Testcases (<= 5) | b1_bsp_sts_rbrs_resi - fail/pass; b1_bsp_rx_brs_brse0; bsp_frame_rx. |
| Files to change | rtl/m_canfd_bsp.sv; HDS register table; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
o_sts_rbrs = reg_rx_frame_brs;
o_sts_resi = reg_rx_frame_esi;
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-113_before_1; after BUG-113_after_1, BUG-113_after_nb1, BUG-113_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

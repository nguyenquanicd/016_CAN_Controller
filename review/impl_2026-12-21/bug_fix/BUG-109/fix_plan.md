# Fix plan - BUG-109

Classic frame sent with DLC code 9..15 when an FD-flagged element is sent with FD disabled

| Item | Value |
|---|---|
| Reproduction | BUG-109_before_1 (b1_bsp_dlc_fd_off), Verilator 5.054, WSL Ubuntu-24.04: DLC on the wire 12 (expected <= 8). |
| Root cause | `rtl/m_canfd_bsp.sv:513-529` keys the clamp to the raw element bit w_tx_header1[5], while reg_tx_fd (1385-1386) is header1[5] & FD_EN & fdoe & ~rtr; with fdoe=0 the Classical frame keeps DLC 9..15 and the FD length. |
| Requirement clauses | Data field length of a Classical frame (8 bytes max) - covered; ISO allows DLC 9..15 in a Classical frame - newly found, see Decision needed. |
| Similar-bug sweep | rxh length decode (B2) - receive side, not a defect. |
| Change | Use the effective FD flag in p_com_tx_len. |
| Touched signals | w_tx_dlc_cfg, w_tx_len_cfg |
| Side effects | Tx event DLC shows 8 (B2 reader) - Low. |
| Behavior choices for the engineer | see Decision needed |
| Documents | HDS 10.7.2 / Tx element: "an FDF=1 element sent while FD is off is sent as Classical with DLC = min(DLC, 8)". |
| Stimulus / oracle / coverage | tb_bsp_b1 case dlc_fd_off. |
| Testcases (<= 5) | b1_bsp_dlc_fd_off - fail/pass; bsp_frame_tx; bsp_rand. |
| Files to change | rtl/m_canfd_bsp.sv; HDS 10.7.2; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
w_tx_fd_eff  = w_tx_header1[5] & (PARA_CANFD_FD_EN == 32'd1) & i_cfd_ctrl_fdoe & ~w_tx_header0[29];
w_tx_len_raw = f_dlc_len(w_tx_dlc_cfg, w_tx_fd_eff);
if (!w_tx_fd_eff && (w_tx_len_raw > 7'd8)) begin w_tx_dlc_cfg = 4'd8; w_tx_len_raw = 7'd8; end
```

## Decision needed

Option A: send DLC 8 with 8 bytes (same rule as FDF=0 elements). Option B: keep DLC 9..15 with 8 bytes (legal ISO). Recommendation: A.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: option A (Classical frame with DLC = min(DLC, 8), at most 8 bytes).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-109_before_1; after BUG-109_after_1, BUG-109_after_nb1, BUG-109_after_nb2 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).
- Note: Note: the plan said option A was "the same rule as FDF=0 elements"; the RTL actually keeps DLC 9..15 (8 bytes) for FDF=0 elements (legal ISO). Option A was implemented as approved only for FDF=1 elements sent with FD off.

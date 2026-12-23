# Fix plan - BUG-308

Review ID PB-49, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_mode0_wd` (TT_EN=1, tt_mode 0, appwd_lim 1 (CSR reset value), seed 1) FAIL, run ID `BUG-308_before_v54` (checker: "tt_mode 0: apw 1 tt_fail 1 level 3, expected 0 0 0"); the Verilator 5.020 run `BUG-308_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:752` runs the NTU generator with `i_tt_en` only, so `w_ntu_tick` exists in mode 0 and the watchdog (`:1102-1119`) counts and fires with the reset limit 1 (`rtl/csr/m_vlsit_csr_canfd.sv:5477`). |
| Requirement clauses | REQ-TT-008 / HDS 10.13.10: watchdog served by kick within appwd_lim x 256 NTU, limit 0 disables - covered in TT modes; mode 0 is event-driven CAN (CSR tt_mode) - newly broken; time mark `tmi` (`:1089`) also fires in mode 0 every 65536 NTU (sweep) - same fix; global-time wrap `gtw` (`:762`) in mode 0 - same fix. |
| Similar-bug sweep | `similar` (similar.txt): :752 NTU enable = this bug; :1089 time mark, :1085 window counter, :1106 watchdog - all fed by `w_ntu_tick`, fixed together. |
| Change | Common gate (used by BUG-307, BUG-308, BUG-318; implement once): ```systemverilog // TT runs only in a build with TT, with the TT feature enabled and in a time-triggered mode (2 or 3); mode 1 is configuration only assign w_tt_run = (PARA_CANFD_TT_EN == 32'd1) & i_tt_en & i_tt_mode[1]; ``` ```systemverilog if (w_tt_run && i_cdc_ready_can && (i_denom != 14'd0) && (reg_num_act != 17'd0)) begin   // :752 ``` |
| Touched signals | `w_ntu_tick`/`w_micro_tick` consumers (local time, cycle time, watchdog, time mark, windows, sequencer, backup offset), `reg_ntu_acc` (xref.txt). |
| Side effects | Local, cycle and global time stop in modes 0/1 (`cfd_tt_ltime` reads constant); time mark gives no event in mode 0. Risk low. |
| Behavior choices for the engineer | D-318-1 (shared). D-308-1: alternative = CSR reset of `appwd_lim` 0 (disabled); not recommended (HDS: limit 0 is for development only). |
| Documents | HDS 10.13.2 ("the NTU generator, local time and watchdog run only in tt_mode 2 and 3"), 10.13.10. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_mode0_wd` (CASE 6). |
| Testcases (<= 5) | 1 `tt_b3_mode0_wd`; 2 `tt_b3_mode1`; 3 `tt_b3_tten0`; 4 system `tb_sys_tt` (watchdog served in mode 2). |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.2/10.13.10, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-308-1: option A (Recommended).
- D-318-1: option A (Recommended).

# Fix plan - BUG-318

Review ID F-74, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_mode1` (TT_EN=1, tt_mode 1, tm_en 1, seed 1) FAIL, run ID `BUG-318_before_v54` (checker: "tt_mode 1: 1 trigger words loaded", "2 reference messages sent", "o_tt_active_can 1"; all expected 0); the Verilator 5.020 run `BUG-318_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:376` (`w_cache_start` with `tt_mode != 0`), `:1149` (`o_tt_active_can`) and the top `m_canfd_top.sv:1986` (`i_tt_mode_act_bus = TT_EN & |tt_mode`) treat mode 1 as running; the CSR (`spec/csr/debug.json:7862-7874`) defines 1 = TT configuration. |
| Requirement clauses | REQ-TT-002 modes - mode 1 broken; HDS 10.13.4 cache copied "when the node leaves the TT configuration mode" - newly found: the cache is loaded at INIT exit in mode 1 too; HDS 10.13.11/10.15 sleep refused in a time-triggered mode (2/3) - broken for mode 1 in two places (tt `o_tt_active_can`, top `i_tt_mode_act_bus`); permit in mode 1 (`:529`) - D-318-1. |
| Similar-bug sweep | `similar` mode tests (similar.txt): tt :376, :529, :1149 and top :1986 - all part of this fix; `w_event_sync_mode` (== 3) - right. |
| Change | Common gate (used by BUG-307, BUG-308, BUG-318; implement once): ```systemverilog // TT runs only in a build with TT, with the TT feature enabled and in a time-triggered mode (2 or 3); mode 1 is configuration only assign w_tt_run = (PARA_CANFD_TT_EN == 32'd1) & i_tt_en & i_tt_mode[1]; ``` `w_cache_start = reg_init_d & ~i_init & w_tt_run;` `o_tt_active_can = w_tt_run & ~reg_tt_fail;` permit (`:529`) `... | ~i_tt_mode[1] | ...` (mode 1 behaves as event-driven, D-318-1 A). Top (B4 file) `:1986`: `.i_tt_mode_act_bus (PARA_CANFD_TT_EN[0] & w_cfd_tt_cfg_tt_mode[1])`. |
| Touched signals | `w_cache_start`, `o_tt_active_can`, `o_tx_permit_can`, NTU enable (BUG-308), reference receive (BUG-307); top `i_tt_mode_act_bus` of m_canfd_pwr (xref.txt). |
| Side effects | Software that wrote mode 1 and expected a schedule loses it (system tests use 2/3). Risk low. |
| Behavior choices for the engineer | D-318-1: tt_mode 1 with INIT = 0: (A) event-driven CAN (no schedule, no reference, NTU stopped, sleep allowed; recommended) or (B) NTU and local time run (clock calibration) without a schedule. |
| Documents | HDS REQ-TT-002, 10.13.4 (cache load when leaving INIT in mode 2/3), 10.15 sleep refusal (modes 2/3). Bug report. |
| Stimulus / oracle / coverage | `tt_b3_mode1` (CASE 14). |
| Testcases (<= 5) | 1 `tt_b3_mode1`; 2 `tt_b3_mode0_wd`; 3 `tt_b3_tten0`; 4 system `tb_sys_pwr` (sleep refusal). |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv` (B3), **`rtl/m_canfd_top.sv:1986` (B4 module - outside batch B3)**, HDS, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-318-1: option A (Recommended).

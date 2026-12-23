# Fix plan - BUG-307

Review ID PB-48, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_tten0` (PARA_CANFD_TT_EN=0, i_tt_en=0 (as the top ties it), tt_mode 2, seed 1) FAIL, run ID `BUG-307_before_v54` (checker: csm 1, ssm 2, o_tt_sync_mark 2 pulses, sync state 2 / count 1, o_tt_active_can 1; expected all 0); the Verilator 5.020 run `BUG-307_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:463-469` `w_rx_ref_match` has no TT-enable or mode term, so the receive block (`:827-891`) runs in a build without TT; `m_canfd_tt.sv:1149` `o_tt_active_can` follows `i_tt_mode` only. The top ties `i_tt_en` to `PARA_CANFD_TT_EN[0]` (`m_canfd_top.sv:2274`) but passes the CSR `tt_mode` unchanged (`:2275`). The stop-watch (`:1094`) also captures with TT_EN = 0 when `sws` != 0 (sweep). |
| Requirement clauses | REQ-TT-001 (TT only with PARA_CANFD_TT_EN) - newly broken; task rule "ports and CSRs inert without the option" - broken for events (ssm/csm/sbc/swe), the `o_tt_sync_mark` pin, status (sync state, count, cycle time) and `o_tt_active_can` (sleep refusal, `m_canfd_pwr.sv:133/165`); permit (`:529`) - right (1 without TT); NTU generator (`:752`) - right (needs `i_tt_en`); cache start (`:376`) - right. |
| Similar-bug sweep | `similar` `i_tt_en|PARA_CANFD_TT_EN[0]|w_rx_ref_match` (similar.txt): top :1986 `i_tt_mode_act_bus` of PWR is gated with TT_EN - right for 307 but uses `|tt_mode` (BUG-318); top :2618 feature bit - right; tt :376/:529/:752 - right; stop-watch :1094 - part of this fix; time mark :1089 needs NTU ticks, so inert. |
| Change | Common gate (used by BUG-307, BUG-308, BUG-318; implement once): ```systemverilog // TT runs only in a build with TT, with the TT feature enabled and in a time-triggered mode (2 or 3); mode 1 is configuration only assign w_tt_run = (PARA_CANFD_TT_EN == 32'd1) & i_tt_en & i_tt_mode[1]; ``` ```systemverilog assign w_tt_built = (PARA_CANFD_TT_EN == 32'd1) & i_tt_en; assign w_rx_ref_match = w_tt_run & i_rx_frame_valid_can & ...unchanged...; if (w_swatch_edge && w_swatch_en && reg_swatch_armed && w_tt_built) ... assign o_tt_active_can = w_tt_run & ~reg_tt_fail; ``` No top masking needed: all TT events, the sync-mark pin and the status then stay 0 in a build without TT (the review proposal to mask in the top is not needed, which keeps batch B4's top out of this fix). |
| Touched signals | `w_rx_ref_match` (reader :827 only), `o_tt_active_can` (top `w_tt_active_can` -> `m_canfd_pwr.i_tt_active`), stop-watch capture, new `w_tt_run`/`w_tt_built` (xref.txt). |
| Side effects | With TT built, references are now ignored in modes 0 and 1 (BUG-318 decision). Risk low. |
| Behavior choices for the engineer | Shared with BUG-308/318: D-318-1 (what mode 1 does). |
| Documents | HDS 10.13.11 (add "without PARA_CANFD_TT_EN, or in tt_mode 0/1, m_canfd_tt ignores reference frames, raises no TT event and does not refuse sleep"), 14.2.6 `m_canfd_tt` port note. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_tten0` (CASE 5). |
| Testcases (<= 5) | 1 `tt_b3_tten0`; 2 `tt_b3_mode0_wd`; 3 `tt_b3_mode1`; 4 `irq_event_map`; 5 system `tb_sys_smoke` (TT off build). |
| Lint configurations | `full`, `min` (TT off), `tt`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.11, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-318-1: option A (Recommended).

# Fix plan - BUG-309

Review ID PB-50, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_swatch` (TT_EN=1, sws = cycle time, seed 1) FAIL, run ID `BUG-309_before_v54` (checker: "edge after the swe clear: 1 swe events ... expected a second capture"; the RTL has no input that tells TT that software cleared swe, so the TB models the clear in its own state); the Verilator 5.020 run `BUG-309_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:1094-1100`: `reg_swatch_armed` is cleared at a capture and set again only while `swatch_src` = 0; no input carries the state of `cfd_ttirq_raw.swe` (BUS domain) to TT. |
| Requirement clauses | HDS 10.13.9 / REQ-TT-007: (1) sws selects local/cycle/global - covered; (2) with sws != 0 and swe clear the next rising edge captures and sets swe - first capture right, later ones broken; (3) software clears swe to arm the next capture - newly broken; (4) time mark `tmi` and `o_tt_time_mark` - unaffected. |
| Similar-bug sweep | `similar` `armed` (similar.txt): m_canfd_tdc.sv `reg_tdc_rx_armed` - not a defect (re-armed by the bus edge, no software state). |
| Change | (option A of D-309-1) TT input `i_swe_raw_can` = `cfd_ttirq_raw.swe` synchronised into CLK-CAN by one `m_canfd_sync_bit` in the top (quasi-static level, new CDC entry): ```systemverilog logic reg_swe_raw_d; if (w_swatch_edge && w_swatch_en && reg_swatch_armed && w_tt_built) begin ...unchanged capture... end else if (!w_swatch_en || (reg_swe_raw_d && !i_swe_raw_can)) reg_swatch_armed <= 1'b1;   // re-arm at the software clear reg_swe_raw_d <= i_swe_raw_can; ``` |
| Touched signals | `reg_swatch_armed` (:273/:623/:707/:1096/:1099), new port `i_swe_raw_can`, new flop `reg_swe_raw_d`; top: new synchroniser and connection (xref.txt). |
| Side effects | New CDC crossing (level, 2-FF): add it to the CDC table and the SDC list. A capture whose swe event is lost would block re-arming until sws is written 0 (escape path). Risk medium (top + CDC). |
| Behavior choices for the engineer | D-309-1: how TT learns the swe clear: (A) synchronised level of `cfd_ttirq_raw.swe`, re-arm at its falling edge (recommended); (B) a W1C pulse of swe sent as a command through the CDC command word (like `kick`); (C) change the HDS: re-arm automatically after each capture, no software clear needed. |
| Documents | HDS 10.13.9 (re-arm source), 14.2.6 port list of `m_canfd_tt`, CDC table. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_swatch` (CASE 7): in phase B connect the new port and drive it from the TB swe model (stimulus change: the before-TB cannot connect a port that does not exist yet). |
| Testcases (<= 5) | 1 `tt_b3_swatch`; 2 `tt_cmd_done`; 3 system `tb_sys_tt`. |
| Lint configurations | `tt`, `full` (top changes). |
| Files to change | `rtl/m_canfd_tt.sv` (B3), **`rtl/m_canfd_top.sv` (B4 module - outside batch B3)**, HDS 10.13.9/14.2.6/CDC table, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-309-1: option A (Recommended).

## Phase B notes (2026-12-22)

TB change: CASE 7 (tt_b3_swatch) now drives `i_swe_raw_can` from a TB model of `cfd_ttirq_raw.swe` (set on the swe event, cleared by the TB) and pulses the clear before the second capture. Reason: the fix re-arms the stop-watch on the falling edge of the synchronised raw bit, which the old test did not model; the old test re-armed by `!w_swatch_en` only.

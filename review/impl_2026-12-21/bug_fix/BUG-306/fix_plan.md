# Fix plan - BUG-306

Review ID PB-47, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log`, `command_before_*.json`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL ed45112 with Verilator 5.054: `tt_b3_gap_watch` (TT_EN=1, L1, tt_mode 3, seed 1) FAIL, run ID `BUG-306_before_v54` (checker: "master in the gap: 1 wtr events, tt_fail 1 (expected 0, 0)"; the gap itself started correctly); the Verilator 5.020 run `BUG-306_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:995-1011`: Watch and Watch_Gap share one branch that does not look at `reg_gap_active` or the master role. A master starts the gap at its Tx_Ref trigger (`:944-948`, `gap_pending` cleared), the sequencer continues, and at the Watch mark the last `else` raises `wtr`, `tt_fail`, level 3. |
| Requirement clauses | HDS 10.13.7: (1) gap starts at the end of a cycle with Next_is_Gap (master at Tx_Ref, slave at Watch) - covered, right; (2) in gap the nodes use the gap variants of the reference and watch triggers - newly broken for Watch (this bug) and for Tx_Ref/Tx_Ref_Gap (similar finding BUG-323); (3) only the master ends a gap (fgp, pin, tmg, Tx_Ref_Gap) - unaffected; (4) all transmissions stop in a gap - unaffected; (5) mode 2 ignores Next_is_Gap - unaffected. REQ-TT-014 - same. |
| Similar-bug sweep | `similar` trigger types (similar.txt): :427 `w_ref_due` treats Tx_Ref and Tx_Ref_Gap alike in and out of a gap, :942 same - **new bug BUG-323** (Pending); :995 = this bug. |
| Change | Split the case item: ```systemverilog 3'(LPARA_TRIG_WATCH): begin   if (reg_gap_active) begin end          // in a gap the Watch_Trigger_Gap applies (10.13.7)   else <existing three-way branch> end 3'(LPARA_TRIG_WATCH_GAP): begin   if (!reg_gap_active) begin end         // outside a gap only the Watch_Trigger applies   else if (reg_master_st == 2'd1) begin end   // D-306-1 option A   else begin wtr; tt_fail; level 3 end   // the gap-ending reference did not come end ``` |
| Touched signals | `reg_irq_event[WTR/IWT/GAP]`, `reg_tt_fail`, `reg_err_level`, `reg_gap_active`, `reg_sync_state` in the trigger case (xref.txt). No parameter branch. |
| Side effects | A slave in a gap whose list has a Watch (not gap) after the gap start no longer raises wtr there; its Watch_Gap does. A list without Watch_Gap in mode 3 never detects a lost gap end (configuration responsibility - HDS 10.13.4 typical list contains it). Risk low. |
| Behavior choices for the engineer | D-306-1: Watch_Trigger_Gap for the current master in a gap: (A) ignored - the master itself ends the gap (proposal of the review, recommended) or (B) wtr when the master did not manage to send its gap-ending reference by that mark. |
| Documents | HDS 10.13.7 (state which watch variant each node uses in and out of a gap, and the master rule of D-306-1). Bug report. |
| Stimulus / oracle / coverage | `tt_b3_gap_watch` (CASE 4); add a Watch_Gap slave check in phase B if D-306-1 = B. |
| Testcases (<= 5) | 1 `tt_b3_gap_watch`; 2 system `tb_sys_ttg` (gap, TEST-055); 3 `tt_b3_iwt` (Watch in OUT); 4 `tt_cmd_done` (nig/fgp). |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.7, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-306-1: option A (Recommended).

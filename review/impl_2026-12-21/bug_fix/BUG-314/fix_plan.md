# Fix plan - BUG-314

Review ID F-69, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL ed45112 with Verilator 5.054: `tt_b3_cfgerr` (TT_EN=1, tew 10, seed 1) FAIL, run ID `BUG-314_before_v54` (checker: "a) Tx_Merged not followed by Single/Merged: 0 cfe, expected 1", "b) Rx trigger inside a Tx_Enable window: 0 cfe, expected 1", "c) EndOfList after the Watch trigger: 1 cfe, expected 0"; level-1 rdlc 0 is reproduced by `tt_b3_rdlc0` (BUG-321)); the Verilator 5.020 run `BUG-314_before_1` (same checker messages) is superseded. |
| Root cause | Load checks at `m_canfd_tt.sv:772-821` cover trig_num, matrix length, level-2 rdlc, EndOfList anywhere and order only; run-time checks `:936-1035` cover msg range, Tx_Ref without tm_en and mark < cycle time. Missing: merged chain, Rx in Tx window, Rx near Tx_Ref, trigger before the end of the reference message, level-1 rdlc; `:801` rejects every EndOfList word inside trig_num. |
| Requirement clauses | HDS 10.13.4 error list: (1) matching mark below cycle time - covered (run time); (2) Tx_Merged not followed by Single/Merged - newly implemented (a); (3) Tx_Ref without potential master - covered; (4) Rx inside the Tx_Enable window of a matching Tx trigger or between a merged trigger and the next - newly implemented (b); (5) Rx near Tx_Ref reversed by the offset - D-314-2; (6) EndOfList reached - covered via (c); (7) trigger earlier than the end of the reference message - D-314-2; (8) unused words after the Watch are EndOfList - newly implemented (c); (9) no two triggers at the same time and count - not checked today: newly found, D-314-3. HDS 10.13.5 rdlc >= 1 (L1), >= 4 (L2) - L1 newly implemented (with BUG-321). REQ-TT-004 "every configuration error of 10.13.4 shall raise cfe" - the decisions decide which clauses become software rules. |
| Similar-bug sweep | `similar` `LPARA_EVT_CFE] <= 1` (similar.txt): six cfe sources (:777 start, :805 load, :957 Tx_Ref without tm_en, :983 msg range, :1013 type 7, :1030 late mark) - all kept. |
| Change | Load-time checks in one pass while the words arrive: ```systemverilog // new flops: reg_prev_type[2:0], reg_txwin_end[16:0], reg_txwin_code[6:0], reg_txwin_open, reg_watch_seen (cleared at cache start) w_err_merge    = reg_prev_valid & (reg_prev_type == MRG) & (w_type != SGL) & (w_type != MRG); w_err_merge_end= last word & (w_type == MRG); w_err_rx_win   = (w_type == RX) & reg_txwin_open & f_code_overlap(w_code, reg_txwin_code) &                  ((17'(w_mark) < reg_txwin_end) | (reg_prev_type == MRG)); w_end_ok       = (w_type == END) & reg_watch_seen;    // list ends: reg_loaded_num <= load index, cache valid w_err_end      = (w_type == END) & ~reg_watch_seen;   // replaces the blanket EndOfList error of :801 // Tx SGL/MRG word: reg_txwin_end <= mark + tew, reg_txwin_code <= code, reg_txwin_open <= 1; WATCH/WATCH_GAP: reg_watch_seen <= 1 // cache start (:773-776) adds: i_tm_en && ((i_ref_dlc == 4'd0) || (i_ref_dlc > 4'd8) || (L2 && i_ref_dlc < 4'd4)) // f_code_overlap(a, b): the two cycle codes are active in a common cycle (compare the phase bits of the shorter period) ``` |
| Touched signals | `reg_cache_loading/valid`, `reg_loaded_num` (now possibly shorter than `i_trig_num`; readers :402 SM-16, :811, :1018, :1024), `reg_prev_*`, new flops (xref.txt). |
| Side effects | `reg_loaded_num` becomes the effective list length (SM-16 index rule uses it - right). Lists that ran before can now raise cfe (merged at the end, Rx in a window) - intended. About 45 flops. Risk medium. |
| Behavior choices for the engineer | D-314-1: "Tx_Merged not followed by ..." = (A) the next word in list order (recommended) or (B) the next word whose cycle code overlaps. D-314-2: clauses (5) and (7) need the reference length in NTU, unknown to the hardware: (A) HDS states them as software rules not checked by hardware (recommended) or (B) add a CSR field "minimum first mark" and check it. D-314-3: two triggers with the same mark and overlapping codes: (A) check at load against the previous word (recommended) or (B) software rule. |
| Documents | HDS 10.13.4 (checked errors, load or run time, EndOfList rule), REQ-TT-004, 10.13.5 rdlc. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_cfgerr` (CASE 11; phase B adds D-314-3 and the merged-at-end case). |
| Testcases (<= 5) | 1 `tt_b3_cfgerr`; 2 `tt_b3_rdlc0`; 3 `tt_b3_skip` (legal list stays legal); 4 system `tb_sys_ttw` (merged-window lists). |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.4/10.13.5/REQ-TT-004, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-314-1: option A (Recommended).
- D-314-2: option A (Recommended).
- D-314-3: option A (Recommended).

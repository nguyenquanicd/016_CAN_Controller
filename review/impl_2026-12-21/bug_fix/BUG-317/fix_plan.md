# Fix plan - BUG-317

Review ID F-73, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_iwt` (TT_EN=1, slave, list = Watch at 50, no traffic, seed 1) FAIL, run ID `BUG-317_before_v54` (checker: "no message seen: iwt raised 1 times at cycle time 51 before the maximum cycle time"); the Verilator 5.020 run `BUG-317_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:1002-1004` raises `iwt` at the first Watch trigger in state OUT; there is no "message seen" state and no Initial_Watch_Trigger at the maximum cycle time. |
| Requirement clauses | HDS 10.13.6 table / REQ-TT-016: (1) watch ignored until a message was seen - missing; (2) iwt at the Initial_Watch_Trigger (maximum cycle time) - missing; (3) the unit freezes and waits for the first reference - D-317-2; (4) a node that sees another message before the Watch_Trigger goes to the fatal error - missing (D-317-1); (5) out of sync -> synchronising -> in schedule/gap - right; (6) iwt level 3 "restartable" (10.13.10 table) - D-317-3. |
| Similar-bug sweep | `similar` `LPARA_EVT_IWT|LPARA_SYNC_OUT))` (similar.txt): :1002 = this bug; :872/:885/:1044/:1072 OUT handling - right. |
| Change | ```systemverilog logic reg_msg_seen, reg_iwt_done;    // cleared in INIT if (i_rx_frame_valid_can) reg_msg_seen <= 1'b1; // Watch trigger in state OUT: if (reg_msg_seen) begin wtr; tt_fail; level 3; end     // D-317-1 A: a message but no reference // else ignored: the Initial_Watch_Trigger decides // Initial_Watch_Trigger: if (w_ntu_tick && reg_cache_valid && (reg_sync_state == 2'(LPARA_SYNC_OUT)) && (reg_cycle_time == 16'hFFFF) && !reg_iwt_done) begin   reg_irq_event[LPARA_EVT_IWT] <= 1'b1; reg_iwt_done <= 1'b1; reg_err_level <= 2'(LPARA_TT_SEVERE); end ``` |
| Touched signals | `reg_sync_state`, `reg_irq_event[IWT/WTR]`, `reg_err_level`, `reg_cycle_time` (freeze option), new flops (xref.txt). |
| Side effects | On a silent bus iwt comes after 65536 NTU (about 65 ms at 1 us NTU) instead of at the Watch mark - intended by the HDS. Risk low. |
| Behavior choices for the engineer | D-317-1: event for "a message but no reference before the Watch_Trigger" in OUT: (A) wtr + tt_fail (S3; recommended, REQ-TT-016 "fatal error") or (B) iwt. D-317-2: "freezes": (A) cycle time stops at 0xFFFF until a reference arrives (recommended) or (B) it wraps, iwt once. D-317-3: level after iwt: (A) 3 until the first reference, then 0 ("restartable", recommended) or (B) 3 until INIT (today). |
| Documents | HDS 10.13.6 table, 10.13.10 table (iwt level), REQ-TT-016. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_iwt` (CASE 13; phase B adds the "message seen" sub-case and the freeze check). |
| Testcases (<= 5) | 1 `tt_b3_iwt`; 2 `tt_b3_gap_watch`; 3 system `tb_sys_tt` (start-up); 4 system `tb_sys_ttb` (backup master start-up). |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.6/10.13.10, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-317-1: option A (Recommended).
- D-317-2: option A (Recommended).
- D-317-3: option A (Recommended).

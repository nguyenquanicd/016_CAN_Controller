# Fix plan - BUG-302

Review ID PB-43, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log`, `command_before_*.json`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_mcount` (TT_EN=1, L1, ccm=3, seed 1) FAIL, run ID `BUG-302_before_v54` (checker: "reference 1 carried count 0; master count in the cycle it starts 1" for all 6 references); the Verilator 5.020 run `BUG-302_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:434` puts the current `reg_cycle_count` (count of the cycle that is ending) into byte 0, and `m_canfd_tt.sv:1042-1047` increments the count at the success of that frame. The slaves load the transmitted value (`:869`), so during the basic cycle started by the frame the master counts N+1 and the slaves N. |
| Requirement clauses | HDS 10.13.3 "the cycle count comes from the reference message (a master counts, a slave takes the received count)" - covered; HDS 10.13.5 byte 0 = Cycle_Count - covered; HDS 10.13.3 triggers matched by cycle code against the count - covered (master triggers use N+1 today); REQ-TT-011 txu/txo evaluated per matrix cycle at its end (`:1062-1070`) - newly found consequence: today evaluated when the count of the starting cycle is last; with the fix evaluated at the reference that ends the last cycle (same expression, reg_cycle_count == ccm, now with the right meaning); backup master taking over continues the count - covered by the same change (it sends the next count of the received count). |
| Similar-bug sweep | `similar` `reg_cycle_count <=` (similar.txt): :602/:681 reset/INIT - not a defect; :869 slave load - correct; :1043/:1046 = this bug. |
| Change | Add `logic [5:0] w_ref_count_nxt, reg_ref_count_tx;` ```systemverilog // count of the basic cycle that this reference message starts; the first reference of a node out of synchronisation starts cycle 0 assign w_ref_count_nxt = (reg_sync_state == 2'(LPARA_SYNC_OUT)) ? 6'd0 :                          ((reg_cycle_count == i_matrix_cycles_last) ? 6'd0 : (reg_cycle_count + 6'd1)); assign w_ref_byte0 = {(...unchanged Next_is_Gap term...), 1'b0, w_ref_count_nxt}; // p_ff_tt_ctrl: if (o_tt_ref_frame_valid_can) reg_ref_count_tx <= w_ref_count_nxt;   (reset/INIT: '0) // success branch (replaces :1042-1047): reg_cycle_count <= reg_ref_count_tx; if (reg_ref_count_tx == 6'd0) reg_matrix_ok <= (reg_sync_state != 2'(LPARA_SYNC_OUT)); ``` The txu/txo block at :1062-1070 stays (reg_cycle_count == ccm now means the ending cycle was the last). |
| Touched signals | `w_ref_byte0` (:433, read :505, :906, :910), `reg_cycle_count` (assign :602/:681/:869/:1043/:1046; read :382 cycle match, :434, :546 output, :859, :1042, :1064), new `reg_ref_count_tx`, `w_ref_count_nxt` (xref.txt). Level-1 and level-2 branches identical. |
| Side effects | (1) Master triggers now matched with the same count as the slaves - intended. (2) The first own reference carries 0 (today 0 as well) and the master count stays 0 in that cycle (today 1) - intended. (3) Gap: the gap-ending reference carries the next count - consistent. (4) A Next_is_Gap/Disc capture at frame valid already exists (`reg_ref_nig_tx`): same pattern, low risk. (5) tb_sys_tt* system tests use cycle codes 0: unaffected, to be re-run in phase B as neighbours (not run here). |
| Behavior choices for the engineer | D-302-1: count carried by the first reference of a node out of synchronisation: (A) 0 (recommended: matrix starts at cycle 0, as today) or (B) count + 1. |
| Documents | HDS 10.13.3 (add: "the time master sends in byte 0 the count of the basic cycle that the reference message starts and uses that count during the cycle"), 10.13.5 example unchanged. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_mcount` (CASE 2). |
| Testcases (<= 5) | 1 `tt_b3_mcount`; 2 `tt_b3_events` (ssm at count 0 uses the same count after BUG-319); 3 `tt_cmd_done`; 4 system `tb_sys_tt` (3 nodes, level 1) as neighbour. |
| Lint configurations | `tt`, `tt_extsync`, `full`; add a level-1 TT configuration (TT_EN=1, L2=0) - no baseline exists (see summary). |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.3, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-302-1: option A (Recommended).

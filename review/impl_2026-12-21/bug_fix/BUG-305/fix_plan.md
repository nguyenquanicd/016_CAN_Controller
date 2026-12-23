# Fix plan - BUG-305

Review ID PB-46, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log`, `command_before_*.json`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `bsp_ttref_b3` (default, seed 1) FAIL, run ID `BUG-305_before_v54` (checker: "C1 TT-owned terminal results 0", "C2 ordinary Tx frame ready after the foreign frame: 0", "C3 stale reference frame transmitted later: 169 dominant clocks"; the acceptance check passed); the Verilator 5.020 run `BUG-305_before_1` (same checker messages) is superseded. |
| Root cause | `rtl/m_canfd_bsp.sv:553-603` (B1 module): a TT-owned frame accepted in IDLE/INTEG (`w_tx_accept`, :571; owner at :1374) is released only by a start, a terminal result, INIT abandon (:974) or the trigger-expiry `w_tx_trigger_expire_pending` (:578), which needs `reg_tx_trigger_valid` = 0 for TT frames; the join path excludes TT (:598). When a foreign SOF takes the bus before the transmit point, `reg_tx_buf_valid` stays 1: no TT result, `w_tx_frame_ready_base` (:553) stays 0 for every ordinary frame, and the stale reference starts when a permit opens later. TT side: `reg_ref_hold` ends at that SOF (`m_canfd_tt.sv:517-524`, correct). |
| Requirement clauses | REQ-TT-021 (1) one same-cycle attempt only with ready and permit - covered (TT side right); (2) no late or queued reference - newly broken (C3); (3) a dropped attempt raises `txu` - newly broken (no result reaches TT; TT raises txu on a cancel result, `m_canfd_tt.sv:1078-1080`); (4) no `cfd_ttb_miss` - unaffected. REQ-TT-019 exactly one TT-owned terminal result - newly broken (C1). WF-078 - covered by the same change. |
| Similar-bug sweep | `similar` `reg_tx_owner_tt` (similar.txt): :573 result routing, :598 join exclusion (intended: the reference start belongs to the schedule), :1895/:1971/:1996 and :2052-2055 owner masks of the TXH result - not defects. The ordinary-frame counterpart is the existing `w_tx_trigger_expire_pending` (:578) - template of the fix. |
| Change | In `m_canfd_bsp.sv` (B1 file - coordinate with batch B1): ```systemverilog // A TT reference frame that did not start before the bus left idle is dropped: one cancel result to TT (REQ-TT-021) assign w_tt_ref_expire = reg_tx_buf_valid & reg_tx_owner_tt & ~reg_tx_role & ~reg_tx_result_valid &                          (reg_fsm_bsp_current_state != ENUM_ST_IDLE) &                          (reg_fsm_bsp_current_state != ENUM_ST_INTEG); // buffer block, next to :1529:  if (w_tt_ref_expire) reg_tx_buf_valid <= 1'b0; // result block, next to :1876: if (w_tt_ref_expire) begin   reg_tx_result_valid <= 1'b1; reg_tx_result_success <= 1'b0; reg_tx_result_cancel <= 1'b1;   reg_tx_result_err <= 1'b0; reg_tx_result_arb_lost <= 1'b0; reg_tx_result_timestamp <= '0;   reg_tx_result_trigger_valid <= 1'b0; end ``` No change in m_canfd_tt (txu on cancel exists). |
| Touched signals | `reg_tx_buf_valid` (7 assignments), `reg_tx_result_*`, new `w_tt_ref_expire`; readers `w_tx_frame_ready_base` :553, `w_tx_start` :582, `o_tt_ref_result_*` (xref.txt). BSP parameter branches (FD/ISO, :939...:1463) do not touch this path. |
| Side effects | (1) The state check must exclude the clock in which BSP itself starts the frame (`reg_tx_role` is set in the same edge as the SOF state, :1395) - covered by `~reg_tx_role`; to verify on the FSM states that BSP enters from IDLE at its own start (SOF). (2) A cancel result raises `txu` in TT (S1 level) - intended (REQ-TT-021). (3) A frame accepted in INTEG keeps waiting while INTEG lasts (unchanged). Risk medium (frame engine FSM, other batch). |
| Behavior choices for the engineer | D-305-1: result kind for the dropped reference: (A) cancel (recommended; TT already maps it to txu) or (B) a new "not started" flag. |
| Documents | HDS 10.13.5 direct reference path ("a reference frame that BSP accepted but could not start before the bus left idle is dropped with a cancel result; TT raises txu"), 14.2.5.2. Bug report. |
| Stimulus / oracle / coverage | `bsp_ttref_b3` (new unit TB of m_canfd_bsp, harness of tb_bsp_events_act). |
| Testcases (<= 5) | 1 `bsp_ttref_b3`; 2 `bsp_events_arb`; 3 `bsp_frame_tx` (frame co-simulation); 4 system `tb_sys_tt` (reference path). |
| Lint configurations | `full`, `tt`, `min` (BSP in every build). |
| Files to change | `rtl/m_canfd_bsp.sv` (**B1 module - outside batch B3**), HDS 10.13.5/14.2.5.2, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-305-1: option A (Recommended).

## Phase B notes (2026-12-22)

Neighbour runs bsp_events_arb and bsp_frame_tx are part of the full unit regression after the fix (fix_B3 logs/full_unit_after.log). Hunk in m_canfd_bsp.sv for batch B1: new w_tt_ref_expire, its clear of reg_tx_buf_valid after the expire-pending block, and the TT cancel result before the no-start expiry return.

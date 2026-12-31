# Fix plan - BUG-303

Review ID PB-44, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log`, `command_before_*.json`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL ed45112 with Verilator 5.054: `tt_b3_sgt_keep` (TT_EN=1, L2=1, EXTSYNC=1, seed 1) FAIL, run ID `BUG-303_before_v54` (checker: "global offset after the own reference 0000, expected the preset offset 3fcd"; Disc = 1 then 0 were correct); the Verilator 5.020 run `BUG-303_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:1051-1057`: at every successful own reference of a level-2 time master `reg_global_offset <= 0` and `reg_disc_nxt <= 0`, which undoes the SGT preset (`:744-749`) and also clears a Disc requested by an SGT that came after the frame was built. |
| Requirement clauses | REQ-TT-013 (1) ECS new NumCfg - out of scope (BUG-316); (2) SGT applies `gt_pre` as the global time phase - newly broken at the next own reference (this bug); (3) next reference carries Disc - covered, right; (4) atomic `gt_pre` with `sgt` - out of scope (CDC, right). HDS 10.13.5 "Disc_Bit is asserted in the next master reference after an accepted sgt, then cleared after that reference succeeds" - covered (clear must follow the reference that carried it). HDS 10.13.2 "a potential master that never saw another master has Local_Offset 0" - covered (only the first own reference without a valid phase may zero the offset); a backup master that takes over keeps its global time - newly found case, same fix. |
| Similar-bug sweep | `similar` offset/disc/phase assignments (similar.txt): reset/INIT :586-589/:668-671 - not defects; SGT :745-747 - right; receive :830/:832 - right (BUG-301 aside); :1053 = this bug. Disc capture pattern exists for Next_is_Gap (`reg_ref_nig_tx`, :905) - template. |
| Change | ```systemverilog logic reg_ref_disc_tx;   // Disc value carried by the accepted reference frame (reset/INIT 0) if (o_tt_ref_frame_valid_can) reg_ref_disc_tx <= reg_disc_nxt;         // placed BEFORE the SGT block if (EXTSYNC && i_tt_sgt_cmd_can) begin ...existing...; reg_ref_disc_tx <= 1'b0; end  // a later SGT needs a new Disc // success branch (replaces :1051-1057): if (reg_ref_disc_tx) reg_disc_nxt <= 1'b0; if (i_tm_en && (PARA_CANFD_TT_L2_EN == 32'd1)) begin   if (!reg_global_phase_valid) reg_global_offset <= '0;   // first own reference: local time is the global time   reg_global_phase_valid <= 1'b1; reg_qcs <= 1'b0; reg_ref_history_valid <= 1'b0; end ``` |
| Touched signals | `reg_global_offset` (6 assignments, readers :437 global time, :458 error), `reg_disc_nxt` (:436 byte 1, :589/:671/:747/:1051), `reg_global_phase_valid`, new `reg_ref_disc_tx` (xref.txt). Only the L2 branch; the Disc flop exists only when L2/EXTSYNC are used (level 1: constant 0, no new lint warning expected: to be checked in the `tt` config). |
| Side effects | (1) Master global time = local + preset after SGT (intended); its Master_Ref_Mark (`:508`) carries that time; slaves already jump on Disc. (2) A backup master that becomes current master keeps the offset learned as slave (global time continuous) - intended by 10.13.2. (3) Disc stays 1 if the reference that carried it failed (txu) - intended (next reference must carry it). Risk medium (global time of the whole network). |
| Behavior choices for the engineer | None (HDS 10.13.2/10.13.5 decide it). Confirm item: a backup master keeps its learned offset when it takes over. |
| Documents | HDS 10.13.8 ("the time master keeps the preset phase; Local_Offset is set to 0 only at its first reference without a valid phase"), 10.13.5 Disc sentence (cleared after the reference that carried it succeeds). Bug report. |
| Stimulus / oracle / coverage | `tt_b3_sgt_keep` (CASE 3). The existing `tt_extsync` oracle stays valid. |
| Testcases (<= 5) | 1 `tt_b3_sgt_keep`; 2 `tt_extsync`; 3 `tt_extsync_off`; 4 `tt_b3_halfstep` (receive side unchanged). |
| Lint configurations | `tt`, `tt_extsync`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.5/10.13.8, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).

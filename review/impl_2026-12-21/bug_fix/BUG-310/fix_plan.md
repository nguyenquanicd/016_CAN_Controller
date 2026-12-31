# Fix plan - BUG-310

Review ID PB-51, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL ed45112 with Verilator 5.054: `tt_b3_skip` (TT_EN=1, ccm 3, seed 1) FAIL, run ID `BUG-310_before_v54` (checker: "no cfe for a sorted list with equal marks of other cycles: 107 cfe" and "Rx trigger at mark 101 activated 0 times"; list: four Rx triggers at mark 100 for cycles 0..3, one every-cycle Rx at 101); the Verilator 5.020 run `BUG-310_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:937-939` / `:1023-1028`: the skip of a non-matching entry (`3'b01?`) needs `w_ntu_tick`, so k skipped entries cost k NTU; the matching entry is then below the cycle time and branch `3'b001` (`:1029-1033`) raises `cfe`. |
| Requirement clauses | HDS 10.13.4: (1) the sequencer finds the first trigger whose cycle code matches - broken (k NTU late); (2) waits for its mark and activates it - broken; (3) list sorted by mark, triggers of different cycles may share a mark - legal list rejected; (4) a matching trigger with a mark below the cycle time is a configuration error - right for real errors. SVA-024 (list order) - unaffected. |
| Similar-bug sweep | `similar` `w_ntu_tick & reg_cache_valid` (similar.txt): :394 `w_trg_read` (SM-13 parity read of a skipped word on NTU only) - part of this fix; :416 trigger tick - right; :938/:939 = this bug. Found while tracing: at the clock of a received reference the index reset (`:873`) is overridden by the later index advance in the case statement (`:1018-1027`) - **new bug BUG-322** (Pending); the fix of 310 gives the reference restart priority. |
| Change | ```systemverilog // skip non-matching entries every CAN clock; a reference restart in this clock wins (BUG-322) assign w_ref_success = i_tt_ref_result_valid_can & o_tt_ref_result_ready_can & i_tt_ref_result_success_can; assign w_skip = reg_cache_valid & ~reg_list_done & ~w_cycle_match & ~w_rx_ref_match & ~w_ref_success; casez ({w_trigger_tick, (w_skip | (w_trigger_tick_raw & w_trg_par_bad)), (...unchanged late-mark term...)}) assign w_trg_read = reg_cache_valid & ~reg_list_done & (w_cycle_match ? (w_ntu_tick & (reg_cycle_time == w_trigger_mark)) : 1'b1); ``` |
| Touched signals | `reg_sched_idx`, `reg_list_done` (xref.txt); SM-13 `w_trg_read`/`o_trg_par_event_can` (PARA_CANFD_SAF_TRG_BUILD branch); SM-16 `o_san_event_can` (PARA_CANFD_SAF_SAN_BUILD branch: one index change per clock - its order rule must still hold for skipped words). |
| Side effects | Skips take one CAN clock each: a matching trigger 1 NTU after the previous one is still late when more entries of other cycles than CAN clocks per NTU lie between them (NTU >= 8 clocks). SM-13 reads skipped words at the skip clock. Risk medium (sequencer core, safety branches). |
| Behavior choices for the engineer | D-310-1: (A) one skip per CAN clock + HDS constraint "between two matching triggers fewer entries of other cycles than CAN clocks per NTU" (recommended, small); (B) combinational look-ahead to the next matching index (priority encoder over TRIG_NUM words, no constraint, more area). |
| Documents | HDS 10.13.4 (sequencer timing, constraint for A), 18.3 SM-13 read point. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_skip` (CASE 8). |
| Testcases (<= 5) | 1 `tt_b3_skip`; 2 `tt_b3_window`; 3 system `tb_sys_tt`; 4 system `tb_sys_san` or `tb_sys_saf` (safety branches). |
| Lint configurations | `tt`, `saf2_dcls_tt` (safety branches with TT), `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.4, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-310-1: option A (Recommended).

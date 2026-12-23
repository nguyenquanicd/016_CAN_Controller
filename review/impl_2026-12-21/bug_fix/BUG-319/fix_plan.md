# Fix plan - BUG-319

Review ID F-75, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_events` (TT_EN=1, slave, ccm 3, counts 1,2,3,0,1, seed 1) FAIL, run ID `BUG-319_before_v54` (checker: sbc 0 at every reference (expected 1), ssm 1 at every reference (expected only at count 0), csm 1 at references 3-5 in schedule (expected 0)); the Verilator 5.020 run `BUG-319_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:883` raises `ssm` at every received reference, `:1061` raises `sbc` only at the own reference, `:889` and `:1076` raise `csm` at every reference after the first whether the state changes or not. |
| Requirement clauses | HDS 10.13.10 table: ssm = start of matrix cycle - broken; sbc = start of basic cycle - broken for slaves; csm = change of synchronisation mode - broken; gap = start of gap - right; REQ-TT-007 `o_tt_sync_mark` at each basic cycle start - right (`:884`, `:1071`). |
| Similar-bug sweep | `similar` `LPARA_EVT_(SSM|SBC|CSM)` (similar.txt): the four sites above; state changes to GAP (`:947`, `:1000`) raise no csm today - covered by the edge detector. |
| Change | ```systemverilog logic [1:0] reg_sync_state_prev;                        // like reg_err_level_prev (cel) reg_sync_state_prev <= reg_sync_state; if (!i_init && (reg_sync_state != reg_sync_state_prev)) reg_irq_event[LPARA_EVT_CSM] <= 1'b1;   // remove :889 and :1076 // receive (replaces :883): SBC <= 1; if (received count == 0) SSM <= 1; // own success: SBC (kept); if (reg_ref_count_tx == 0) SSM <= 1;   // needs BUG-302 ``` |
| Touched signals | `reg_irq_event[13:15]`, new `reg_sync_state_prev` (xref.txt); csm comes one clock after the state change (as cel). |
| Side effects | Software that used ssm as "reference received" must use sbc; the `tt_mark` summary fires less often. Risk low. |
| Behavior choices for the engineer | D-319-1: csm on every change of `sync_state`, including OUT -> FIRST and SCHEDULE <-> GAP (recommended), or only FIRST -> SCHEDULE/GAP and back to OUT. |
| Documents | HDS 10.13.10 event table (exact definitions). Bug report. |
| Stimulus / oracle / coverage | `tt_b3_events` (CASE 15). |
| Testcases (<= 5) | 1 `tt_b3_events`; 2 `tt_b3_mcount`; 3 `irq_event_map`; 4 system `tb_sys_ttg` (gap: csm). |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.10, bug report. Implement after BUG-302. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-319-1: option A (Recommended).

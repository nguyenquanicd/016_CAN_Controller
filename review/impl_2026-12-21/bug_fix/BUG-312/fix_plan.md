# Fix plan - BUG-312

Review ID PB-53, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_cache_ct` (TT_EN=1, PARA_CANFD_TRIG_NUM 32, RAM latency 8 clocks per word, seed 1) FAIL, run ID `BUG-312_before_v54` (checker: "first trigger at mark 2 after a 32-word load: 105 cfe (expected 0)"); the Verilator 5.020 run `BUG-312_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:752-761` increments `reg_cycle_time` from the INIT exit while the cache is loading (`:772-821`, valid only at the end); the sequencer starts with `reg_cache_valid` and sees a cycle time above the first marks (branch `3'b001`, `cfe`). |
| Requirement clauses | HDS 10.13.6 "every node starts with cycle time 0 at the beginning of its list" - broken; HDS 10.13.4 "the cache is not used until the complete list has loaded" - right; local time free-running (Sync_Mark, global time, 10.13.2) - must stay (audit correction); SVA-023 (cycle time restarts only at a reference) - the hold at start-up must be stated. |
| Similar-bug sweep | `similar` `reg_cycle_time <=|reg_cache_valid <= 1` (similar.txt): :758 = this bug; :868/:1041 restart at a reference - right; :813 cache valid - start point. |
| Change | ```systemverilog reg_cycle_time <= reg_cache_valid ? (reg_cycle_time + 16'd1) : 16'd0;   // :758 - cycle time starts at the list start // :813, where reg_cache_valid <= 1: reg_cycle_time <= '0; ``` Local time unchanged. |
| Touched signals | `reg_cycle_time` (readers: trigger tick :416-417, late-mark term :939, time sources :478/:485, status :548), `reg_cache_valid` (xref.txt). |
| Side effects | A reference received while the cache loads still restarts the cycle time, but the next NTU tick sets it back to 0 until the cache is valid (start-up only). `cfd_tt_ctime` reads 0 while TT is inactive after a RAM fault (DEC-097). Risk low. |
| Behavior choices for the engineer | None (audit correction applied: local time keeps running). |
| Documents | HDS 10.13.6 (cycle time held at 0 until the cache is valid), SVA-023 wording. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_cache_ct` (CASE 10). |
| Testcases (<= 5) | 1 `tt_b3_cache_ct`; 2 `tt_b3_skip`; 3 system `tb_sys_tt` (start-up). |
| Lint configurations | `tt` (TRIG_NUM 32), `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.6, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).

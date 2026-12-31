# Fix plan - BUG-311

Review ID PB-52, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL ed45112 with Verilator 5.054: `tt_b3_window` (TT_EN=1, tew 5, seed 1) FAIL, run ID `BUG-311_before_v54` (checker: "trigger at 105 = 100 + tew opens a new window: tag 1, first 1" and "Tx_Enable open for tew NTU after the second trigger: closed in 32 clocks"); the Verilator 5.020 run `BUG-311_before_1` (same checker messages) is superseded. |
| Root cause | `m_canfd_tt.sv:979` reloads `reg_tx_window_left` in the trigger case, but the decrement at `:1085-1086` comes later in the same always block and wins on the same NTU tick; `:965` opens a new tag only when the counter is 0, so a trigger exactly tew after the previous one (counter 1) reuses the closing window and loses it in the same tick. |
| Requirement clauses | HDS 10.13.3: (1) a Tx_Enable window of tew NTU opens at the mark of a Tx trigger - broken (case b); (2) a transmission starts only inside its window (WF-055) - consequence: the descriptor reaches TXH after its window closed (miss); REQ-TT-006 (3) 32-bit tag per contiguous window - case b wrong tag; (4) merged window = one window for Tx_Merged ... Tx_Single - case a (overlap) not defined in the HDS (D-311-1). |
| Similar-bug sweep | `similar` `_left <=|_left -` (similar.txt): only `reg_tx_window_left` (:618/:704 reset/INIT, :979, :1086). Same "later statement wins" order checked for `reg_ref_delay` (:894-899 vs :951: different clocks - not a defect) and `reg_sched_idx` (BUG-322). |
| Change | Move the decrement in front of the trigger case so that the reload wins, and open a new tag when the old window ends in this tick: ```systemverilog if (w_ntu_tick && (reg_tx_window_left != 16'd0)) reg_tx_window_left <= reg_tx_window_left - 16'd1;  // moved above the casez if (reg_tx_window_left <= 16'd1) begin   // :965, was == 0 (a trigger comes on an NTU tick: 1 means the window closes now)   reg_tx_window_seq <= reg_tx_window_seq + 32'd1; reg_tx_trigger_window_seq <= reg_tx_window_seq + 32'd1; end else reg_tx_trigger_window_seq <= reg_tx_window_seq; reg_tx_window_left <= {8'd0, i_tx_en_window};   // :979 unchanged, now wins ``` |
| Touched signals | `reg_tx_window_left` (permit :530), `reg_tx_window_seq` (`o_tx_window_seq_can` to the BSP/TXH tag compare), `reg_tx_trigger_window_seq` (xref.txt). |
| Side effects | Case a now extends the window to the later mark + tew and keeps the tag (D-311-1 A); BSP compares the tag (`m_canfd_bsp.sv:578`), so earlier descriptors stay valid longer. Risk medium. |
| Behavior choices for the engineer | D-311-1: Tx trigger inside an open window: (A) extend to its mark + tew, same tag (recommended; a merged window Tx_Merged ... Tx_Single is one window) or (B) a Tx_Single always opens a new window with a new tag. Case b opens a new window in both. |
| Documents | HDS 10.13.3 (overlapping triggers and the tag), REQ-TT-006 if B. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_window` (CASE 9). |
| Testcases (<= 5) | 1 `tt_b3_window`; 2 system `tb_sys_ttw` (SYS-C-23 arbitrating/merged windows); 3 `tt_b3_skip`; 4 system `tb_sys_tt`. |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.3, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-311-1: option A (Recommended).

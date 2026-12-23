# BUG-323 fix plan - Tx_Ref_Trigger_Gap and Watch variants are not selected by the gap state

Found by the phase-A similar-bug sweep of BUG-306 (2026-12-22). Root cause and proposed action: see `B3_bug_report.md` BUG-323.

## Fix

`m_canfd_tt.sv`: `w_ref_trig_sel = (type==REF & ~gap_active) | (type==REF_GAP & gap_active)` qualifies `w_ref_due` and the Tx_Ref branch of the trigger case (a non-selected variant does nothing); fixed together with BUG-306 (Watch / Watch_Gap split).

## Decision

Engineer approved all recommendations on 2026-12-22 (Nguyen Quan). Action: Fix RTL.

## Verification

Before: `BUG-323_before_v54` tt_b3_refgap FAIL ("2 reference messages sent"). After: `BUG-323_after_1` tt_b3_refgap PASS; neighbour tt_b3_gap_watch PASS.

## Phase B notes (2026-12-22)

TB change: new CASE 18 (tt_b3_refgap); the first version had an unbounded loop that hung on the old RTL (own process stopped); the loop is now bounded. Lint: as BUG-306 (lint_diff_*.txt).

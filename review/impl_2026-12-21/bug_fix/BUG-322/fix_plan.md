# BUG-322 fix plan - a received reference does not restart the trigger list in the clock of a trigger

Found by the phase-A similar-bug sweep of BUG-310 (2026-12-22). Root cause and proposed action: see `B3_bug_report.md` BUG-322.

## Fix

`m_canfd_tt.sv`: `w_ref_success` and `w_rx_ref_match` take priority over a trigger in the same CAN clock: the skip term excludes them, and the index advance of the 3'b1?? and 3'b01? branches of the trigger case is gated by `!w_rx_ref_match`, so the list restarts at entry 0 (fixed together with BUG-310).

## Decision

Engineer approved all recommendations on 2026-12-22 (Nguyen Quan). Action: Fix RTL.

## Verification

Before: `BUG-322_before_v54` tt_b3_refprio FAIL ("Rx trigger at 30 activated 0 times"). After: `BUG-322_after_1` tt_b3_refprio PASS; neighbour tt_b3_skip PASS.

## Phase B notes (2026-12-22)

TB change: new CASE 17 (tt_b3_refprio) - reference frame-valid aligned with the trigger tick at mark 30; checks the Rx trigger at 30 in the next basic cycle. Lint: as BUG-310 (lint_diff_*.txt; NEW `w_cmd_can[2]` is from BUG-316).

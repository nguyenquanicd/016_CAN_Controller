# Fix plan - BUG-101

Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick

| Item | Value |
|---|---|
| Reproduction | BUG-101_before_1 (b1_btl_m1, m=1 SJW=1), BUG-101_before_2 (b1_btl_m2, m=2 SJW=2), Verilator 5.054, WSL Ubuntu-24.04: every case one CAN clock long, e.g. seg1_lengthen distance 15 (expected 14 = 13 + SJW x m), seg2_shorten 13 (expected 12). |
| Root cause | `rtl/m_canfd_btl.sv:359-404`: the edge branch and the tick body (`else if (w_tick)`, 405-433) are exclusive, so in the clock of a soft resync (380 `reg_len1 += sjw`, 396 `reg_len2 -= sjw`) neither `reg_div` is cleared nor `reg_t` advanced: the bit is one CAN clock longer than the e = SJW correction. The restart branches (373-378, 386-394) are correct. |
| Requirement clauses | REQ-BTL-003 (resync by at most SJW) - covered; REQ-BTL-006 (one tx_point per bit, DEC-174) - covered; HDS 10.6.4 pseudo-code ("otherwise per clock: tick") - newly found: the text does not say the tick is still processed in the clock of a soft resync; edge in the clock of the sample tick (t == len1, last div) - newly found: the sample must move to the new len1; data phase of a transmitter (no_resync) - out of scope. |
| Similar-bug sweep | similar.txt: m_canfd_tdc counters, m_canfd_tt cycle counter (B3) - different structure, not defects. |
| Change | Compute the adjusted lengths combinationally and let the tick body run in the same clock. |
| Touched signals | reg_t, reg_div, reg_len1, reg_len2, reg_synced, reg_sample, reg_tx_point, w_cell_end; new w_soft1, w_soft2, w_len1_use, w_len2_use |
| Side effects | Sample/tx_point one clock earlier in every soft-resync bit - intended; oscillator-tolerance tests (btl_osc_*, btl_oscfd_*) margins - Medium, re-run all; w_cell_end read by the error switch (424-426) - Low; DCLS instantiates btl (dcls:440) - no port change; adder now in the compare path - Low. |
| Behavior choices for the engineer | none |
| Documents | HDS 10.6.4 pseudo-code: after "len1 += sjw ; synced = 1" and "len2 -= sjw ; synced = 1" add "and process the tick of this clock with the new lengths"; WF-031/WF-032: bit length N + SJW x m / N - SJW x m clocks. README: none. |
| Stimulus / oracle / coverage | new tb_btl_b1 (exact clock-distance oracle); existing btl_sample_* do not measure the soft-resync bit length. |
| Testcases (<= 5) | b1_btl_m1 (NBRP=0,NSJW=0), b1_btl_m2 (NBRP=1,NSJW=1) - fail/pass; btl_sample_m1 (+m2, 641 as configs) - normal path; btl_osc_n1p (+ all osc/oscfd points as configs) - side effect; tdc_m2 - reader of sample/tx_point. |
| Files to change | rtl/m_canfd_btl.sv; HDS 10.6.4 (+WF-031/032); bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
// p_com_seg (beside w_len2_cur)
w_soft1 = w_edge_accept & ~w_edge_noop & ~i_hard_sync_en & ~i_hs_edl & (w_seg == ENUM_SEG_1) & ~i_tx_dom &
          (reg_t > {2'b00, w_sjw_active});
w_soft2 = w_edge_accept & ~w_edge_noop & ~i_hard_sync_en & ~i_hs_edl & (w_seg == ENUM_SEG_2) &
          ~(w_seg2_err < w_sjw_plus1);
w_len1_use = w_soft1 ? reg_len1 + sjw : reg_len1;
w_len2_use = w_soft2 ? w_len2_cur - sjw : w_len2_cur;
w_cell_end = w_len1_use + w_len2_use;
// p_ff: the edge branch keeps restart / hard sync / SYNC only; a soft resync sets reg_synced and the
// tick logic runs in the same clock, comparing reg_t with w_len1_use and w_cell_end and storing
// reg_len1 <= w_len1_use, reg_len2 <= w_len2_use when the cell does not wrap
```

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed - awaiting regression.
- Files: rtl/m_canfd_btl.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-101_before_1, BUG-101_before_2; after BUG-101_after_1, BUG-101_after_2, BUG-101_after_nb1, BUG-101_after_nb2, BUG-101_after_nb3 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

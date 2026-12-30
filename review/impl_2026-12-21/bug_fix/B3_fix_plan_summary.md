# Batch B3 - fix plan summary (phase A, 2026-12-22)

Scope: time-triggered CAN (`m_canfd_tt`, `m_canfd_tt_miss`) and the TT reset value in the generated CSR; bugs BUG-301 to
BUG-321 of `B3_bug_report.md` (review 2026-12-21, RTL 1853791, worktree branch `fix/impl-2026-12-21-B3`). Decisions by
Nguyen Quan, 2026-12-22. Phase A made no RTL, HDS or commit change; every plan waits for approval (skill rule R-009).

Reproduction: Verilator 5.054 (WSL, `tools/verilator-5.054`), seed 1, unit runner `verification/env/run_regression.py`.
The first runs with Verilator 5.020 (run IDs `*_before_1`) gave identical checker messages and are superseded by
`*_before_v54`. Structural checks: `review/impl_2026-12-21/bug_fix/check_b3_structural.py <check>` (Python, no simulator).
Every FAIL below is a checker message of the test, not a tool error.

New test files: `verification/tests/unit/tb_tt_b3.sv` (16 scenarios, CASE 1-16), `tb_tt_miss_b3.sv`, `tb_bsp_ttref_b3.sv`;
18 entries in `run_regression.py` inside `# --- impl-2026-12-21 B3 begin/end ---` (names `tt_b3_*`, `tt_miss_b3`, `bsp_ttref_b3`).

Counts: 20 Fix-RTL bugs reproduced (16 by simulation, 2 by simulation + structural check, 2 by structural check only:
BUG-316, BUG-320); 0 not reproduced; 1 document-only (BUG-313). 2 new bugs from the sweep (BUG-322, BUG-323, Pending).

## 1. Bugs

| Bug | Review | Sev. | Reproduced (run ID) | Root cause | Planned change | Risk | Decision | HDS sections |
|---|---|---|---|---|---|---|---|---|
| BUG-301 | PB-42 | Critical | `tt_b3_halfstep` BUG-301_before_v54 (err -1: offset jumps 0x8000) | m_canfd_tt.sv:460-461 | 16-bit half-step `{e[15],e[15:1]} + e[0]` | Low | N | none (10.13.8 already right) |
| BUG-302 | PB-43 | High | `tt_b3_mcount` BUG-302_before_v54 | m_canfd_tt.sv:434, :1042-1047 | byte 0 = count of the cycle the reference starts; load it at success | Medium | Y (D-302-1) | 10.13.3 |
| BUG-303 | PB-44 | High | `tt_b3_sgt_keep` BUG-303_before_v54 | m_canfd_tt.sv:1051-1057 | zero the offset only without a valid phase; clear Disc only after the reference that carried it | Medium | N | 10.13.5, 10.13.8 |
| BUG-304 | PB-45 | High | `tt_miss_b3` BUG-304_before_v54 | m_canfd_tt_miss.sv:65-75 | qualify the held CDC masks with `i_miss_valid_bus` | Low | N | 14.2.6 (CDC-015) |
| BUG-305 | PB-46 | High | `bsp_ttref_b3` BUG-305_before_v54 | m_canfd_bsp.sv:553-603 | drop a TT frame that did not start before the bus left idle, cancel result to TT | Medium | Y (D-305-1) | 10.13.5, 14.2.5.2 |
| BUG-306 | PB-47 | High | `tt_b3_gap_watch` BUG-306_before_v54 | m_canfd_tt.sv:995-1011 | Watch ignored in a gap, Watch_Gap only in a gap | Low | Y (D-306-1) | 10.13.7 |
| BUG-307 | PB-48 | Medium | `tt_b3_tten0` BUG-307_before_v54 | m_canfd_tt.sv:463-469, :1149 | gate reference receive, stop-watch and `o_tt_active_can` with `w_tt_run` | Low | Y (D-318-1) | 10.13.11 |
| BUG-308 | PB-49 | Medium | `tt_b3_mode0_wd` BUG-308_before_v54 | m_canfd_tt.sv:752 | NTU generator only with `w_tt_run` (modes 2/3) | Low | Y (D-318-1, D-308-1) | 10.13.2, 10.13.10 |
| BUG-309 | PB-50 | Medium | `tt_b3_swatch` BUG-309_before_v54 | m_canfd_tt.sv:1094-1100 | new input: synchronised `swe`, re-arm at its falling edge | Medium | Y (D-309-1) | 10.13.9, 14.2.6, CDC table |
| BUG-310 | PB-51 | Medium | `tt_b3_skip` BUG-310_before_v54 | m_canfd_tt.sv:937-939, :1023-1028 | skip non-matching entries every clock, reference restart first | Medium | Y (D-310-1) | 10.13.4 |
| BUG-311 | PB-52 | Medium | `tt_b3_window` BUG-311_before_v54 | m_canfd_tt.sv:965-979, :1085-1086 | reload wins over the decrement; new tag when left <= 1 | Medium | Y (D-311-1) | 10.13.3 |
| BUG-312 | PB-53 | Medium | `tt_b3_cache_ct` BUG-312_before_v54 | m_canfd_tt.sv:752-761 | cycle time 0 until the cache is valid (local time keeps running) | Low | N | 10.13.6 |
| BUG-313 | F-68 | High | document-only | (no RTL; m_canfd_tt.sv:528-534) | HDS: REQ-TT-018 not supported, Classical frames only | - | N | 10.13, 10.13.11, REQ-TT-001/018, WF-072, TEST-065, COV-013, DEC-072, TBD-017 |
| BUG-314 | F-69 | High | `tt_b3_cfgerr` BUG-314_before_v54 | m_canfd_tt.sv:772-821 | load-time checks: merged chain, Rx in Tx window, EndOfList after Watch, rdlc range | Medium | Y (D-314-1/2/3) | 10.13.4, 10.13.5, REQ-TT-004 |
| BUG-315 | F-70 | High | `tt_b3_gte_lvl` BUG-315_before_v54; structural BUG-315_before_2 | m_canfd_tt.sv:1121-1127; no S3 output | gte -> S1; bus-off input; S3 request output to the INIT set | High | Y (D-315-1/2) | 10.13.6, 10.13.10, REQ-TT-011 |
| BUG-316 | F-71 | High | structural `ecs_numcfg` BUG-316_before_1 | m_canfd_wprot.sv:138-141, m_canfd_cdc.sv:362-378 | numcfg writable at run time, sent with the ECS command; TT keeps NumCfg in a register | High | Y (D-316-1/2) | 10.13.8, REQ-TT-013, CDC-008 |
| BUG-317 | F-73 | Medium | `tt_b3_iwt` BUG-317_before_v54 | m_canfd_tt.sv:1002-1004 | "message seen" flag; iwt at the maximum cycle time | Low | Y (D-317-1/2/3) | 10.13.6, 10.13.10 |
| BUG-318 | F-74 | Medium | `tt_b3_mode1` BUG-318_before_v54 | m_canfd_tt.sv:376, :1149; m_canfd_top.sv:1986 | mode 1 = configuration only (`i_tt_mode[1]`) | Low | Y (D-318-1) | REQ-TT-002, 10.13.4, 10.15 |
| BUG-319 | F-75 | Medium | `tt_b3_events` BUG-319_before_v54 | m_canfd_tt.sv:883, :889, :1061, :1076 | sbc every reference, ssm at count 0, csm on a sync-state change | Low | Y (D-319-1) | 10.13.10 |
| BUG-320 | F-76 | Medium | structural `ref_layout` BUG-320_before_1 | m_canfd_tt.sv:433-438, :505-508, :829-882 | named localparams for the reference layout | Low | N | 10.13.5 |
| BUG-321 | F-86 | Medium | `tt_b3_rdlc0` BUG-321_before_v54; structural BUG-321_before_2 | workbook rdlc reset 0x0 -> m_vlsit_csr_canfd.sv:5443; m_canfd_tt.sv:773-777 | workbook reset 0x4 + regeneration; rdlc range check (with BUG-314) | Low | Y (D-321-1) | 10.13.4, 10.13.5 |

Per-bug detail: `bug_fix/<BUG-ID>/fix_plan.md` (root cause, xref, whole requirement, sweep, code, side effects, tests).

## 2. Decisions needed (options, recommendation)

| ID | Bug | Question | Options | Recommended |
|---|---|---|---|---|
| D-302-1 | 302 | Count in the first reference of a node out of synchronisation | A 0; B count + 1 | A |
| D-305-1 | 305 | Result for a reference frame dropped before its start | A cancel (TT maps it to txu); B new "not started" flag | A |
| D-306-1 | 306 | Watch_Trigger_Gap for the current master in a gap | A ignored (the master ends the gap itself); B wtr if its gap-ending reference did not go out | A |
| D-308-1 | 308 | Alternative: reset `appwd_lim` to 0 | A gate by mode (plan); B CSR reset 0 | A |
| D-309-1 | 309 | How TT learns that software cleared `swe` | A synchronised `swe` level, re-arm at its falling edge; B W1C pulse through the CDC command word; C HDS: automatic re-arm | A |
| D-310-1 | 310 | Skip speed | A one entry per CAN clock + HDS constraint (fewer other-cycle entries between two matching triggers than clocks per NTU); B look-ahead priority encoder | A |
| D-311-1 | 311 | Tx trigger inside an open window | A extend to mark + tew, same tag (merged-window semantics); B Tx_Single always opens a new tagged window | A |
| D-314-1 | 314 | "Tx_Merged not followed by Single/Merged" | A next word in list order; B next word with an overlapping cycle code | A |
| D-314-2 | 314 | "Rx near Tx_Ref" and "trigger before the end of the reference message" (need the reference length in NTU) | A HDS: software rules, not checked by hardware; B new CSR "minimum first mark" + check | A |
| D-314-3 | 314 | Two triggers with the same mark and overlapping cycle codes (not checked today) | A check at load against the previous word; B software rule | A |
| D-315-1 | 315 | S3 reaction | A hardware INIT set (HDS drops "bus monitoring"); B TT-forced monitor mode without INIT; C silent at once + INIT after the CDC | A |
| D-315-2 | 315 | Error level decrease | A S1/S2 re-evaluated per matrix cycle, S3 until INIT; B sticky until INIT (HDS text) | A |
| D-316-1 | 316 | ECS only for the current time master | A yes (REQ-TT-013); B any node (today) | A |
| D-316-2 | 316 | Include run-time `tmark`/`tm_src` (DEC-142) | A same change; B separate bug | A |
| D-317-1 | 317 | Event when a message but no reference was seen before the Watch in state OUT | A wtr + tt_fail (S3); B iwt | A |
| D-317-2 | 317 | "Freezes" after iwt | A cycle time holds at 0xFFFF until a reference; B wraps, iwt once | A |
| D-317-3 | 317 | Level after iwt | A 3 until the first reference, then 0; B 3 until INIT | A |
| D-318-1 | 307/308/318 | tt_mode 1 with INIT = 0 | A event-driven CAN: no schedule, no reference, NTU stopped, sleep allowed; B NTU runs, no schedule | A |
| D-319-1 | 319 | csm on which state changes | A every change incl. OUT->FIRST and SCHEDULE<->GAP; B only FIRST->SCHEDULE/GAP and back to OUT | A |
| D-321-1 | 321 | rdlc reset | A 0x4 + range check; B 0x1 + check; C check only | A |

## 3. New bugs from the sweep (appended to `B3_bug_report.md`, Engineer Confirmation Pending)

- **BUG-322** (Medium, FACT by code order, not simulated): a received reference does not restart the trigger index when a
  trigger is executed or skipped in the same clock (`m_canfd_tt.sv:873` overridden by `:1018-1027`). Proposed inside the
  BUG-310 change (reference restart priority).
- **BUG-323** (Medium, INFERENCE, not simulated): Tx_Ref_Trigger / Tx_Ref_Trigger_Gap are not selected by the gap state
  (`:425-427`, `:942`): a Tx_Ref_Trigger_Gap outside a gap sends a late reference. Fix with BUG-306.

Sweep hits recorded as not defects are listed in each fix plan (e.g. other `m_canfd_sync_hsk` consumers for BUG-304, other TT
reset values for BUG-321).

## 4. Files the batch will touch

| File | Bugs | Owner batch |
|---|---|---|
| `rtl/m_canfd_tt.sv` | 301-303, 306-312, 314-321 | B3 |
| `rtl/m_canfd_tt_miss.sv` | 304 | B3 |
| `rtl/m_canfd_bsp.sv` | 305 | **B1 - outside B3** |
| `rtl/m_canfd_top.sv` | 309 (swe sync), 315 (bus-off in, S3 -> INIT set), 316 (ECS bundle), 318 (line 1986) | **B4 - outside B3** |
| `rtl/m_canfd_wprot.sv`, `rtl/m_canfd_cdc.sv` | 316 (and 309 if option B) | **B4 - outside B3** |
| `rtl/m_canfd_safe.sv` / `rtl/m_canfd_pwr.sv` (maybe) | 315 | **B4 - outside B3** |
| `spec/CAN_FD_Controller_CSR.xlsx`, `rtl/csr/m_vlsit_csr_canfd.sv` (generated), `spec/csr/debug.json`, `spec/csr/CSR_GENERATED.md` | 321 (rdlc reset) | **CSR shared with B4 - one regeneration for both batches** (generator APB-CSR-Generator commit 7230ab2; local clone at a5ec92e) |
| `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` | all | shared |
| `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` | 313 | shared |
| `verification/tests/unit/tb_tt_b3.sv` (+ port of 309, 315, 316 in phase B), `tb_tt_miss_b3.sv`, `tb_bsp_ttref_b3.sv`, `verification/env/run_regression.py` | tests | B3 |

Suggested implementation order inside `m_canfd_tt.sv` (same lines): 320 -> 301 -> 302 -> 303 -> 319; 307/308/318 (common gate);
310 + 322; 311; 312; 306 + 323; 314 + 321; 317; 309, 315, 316 last (they need B4 top/CDC changes).

## 5. Not run / open

- No system test (`tb_sys_tt*`) was run in phase A; they are the planned neighbour tests of phase B (baseline status with 5.054
  unknown to this batch).
- Lint: no new lint was run (no RTL change). The baseline logs of the configurations `tt`, `tt_extsync`, `min`, `full` (sim,
  Verilator 5.055, 2026-12-21) are copied into each bug folder as `lint_before_<config>.log`. There is no level-1-only TT
  lint configuration (TT_EN=1, L2=0); phase B should add one for BUG-302/306/321. `saf2_dcls_tt` is relevant for BUG-310/315.
- BUG-316 and BUG-320 have structural reproductions only; BUG-316 needs a system or multi-module test in phase B.
- BUG-309/315/316 add ports to `m_canfd_tt`: their TB scenarios must connect the new ports in phase B (stimulus change).

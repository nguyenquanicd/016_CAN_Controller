# CAN FD Controller - bug report of the implementation review 2026-12-21, batch B3

| Item | Value |
|---|---|
| Document | `review/impl_2026-12-21/bug_fix/B3_bug_report.md` |
| IP | 016_CAN_Controller |
| Version | 0.2 |
| Date | 2026-12-22 |
| Status | Fixed - committed on fix/impl-2026-12-21 |
| Author | Claude (review), decisions by Nguyen Quan |

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-301 | Phase half-step loses its carry for error -1 | Critical | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-302 | Master cycle count runs one ahead of the slaves | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-303 | The master wipes the global-time preset at every own reference | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-304 | Held CDC miss data is re-applied to the CSR | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-305 | An accepted reference frame can stay pending in BSP and leave late | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-306 | A master's Watch trigger fires `wtr` inside a gap | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-307 | TT block is not inert with PARA_CANFD_TT_EN = 0 | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-308 | Watchdog fires in tt_mode 0 with the reset value | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-309 | Stop-watch is not re-armed when software clears swe | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-310 | Sequencer skips non-matching entries one per NTU | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-311 | Window counter is not re-armed and loses a trigger exactly tew later | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-312 | Cycle time runs while the trigger cache is still loading | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-313 | REQ-TT-018 (FD eligibility in TT windows) is not implemented | High | Specification defect | Update document | Update document | Fixed - committed on fix/impl-2026-12-21 |
| BUG-314 | Several configuration errors of 10.13.4 are not detected | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-315 | Fatal reaction and error-level mapping are incomplete | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-316 | `ecs` cannot load a new NumCfg | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-317 | `iwt` timing and the "message seen" rule | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-318 | tt_mode 1 behaves like an active TT mode | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-319 | Meaning of `ssm`, `sbc` and `csm` | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-320 | Reference message layout has no named constants | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-321 | Reset value of cfd_tt_mtx.rdlc is outside its legal range (found by the audit of | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |
| BUG-322 | A received reference does not restart the trigger index when a trigger is processed in the same clock | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-323 | Tx_Ref_Trigger_Gap and Watch variants are not selected by the gap state | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-324 | A trigger-cache load aborted by INIT leaves a stale RAM response that shifts the next load by one word | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |

## 2. Summary

Bugs: 24. Version 0.2 (2026-12-22, phase B): 22 Fixed - awaiting regression (21 Fix RTL, BUG-313 Update document), 1 Fixed (range check) - reset awaiting B4 CSR (BUG-321), 0 Open. BUG-324 was found by the phase-B system regression; its Engineer Confirmation Fix RTL is recorded per session goal 'auto fix bugs with less RTL changes' (Nguyen Quan, 2026-12-22). BUG-322 and BUG-323 were added by the phase-A similar-bug sweep on 2026-12-22 (Engineer Confirmation Fix RTL by Nguyen Quan on 2026-12-22). Decisions recorded by Nguyen Quan on 2026-12-22 ("fix all RTL bugs; update the HDS so that RTL and HDS agree"; all recommendations approved, option A). Open item outside this batch: D-316-2 (run-time tmark / tm_src) is not implemented, see BUG-316/fix_plan.md.

## 3. Bugs

### BUG-301 Phase half-step loses its carry for error -1

| Field | Value |
|---|---|
| ID | BUG-301 |
| Title | Phase half-step loses its carry for error -1 |
| Review ID | PB-42 (vlsit_impl_2026-12-21.md, local PB-G-01), severity Critical, confidence FACT |
| Testcase | directed level-2 test (TEST-054 or a new one) with a slave that is one NTU ahead of the master global time; or the SVA `step == (signed'(err) >>> 1) + err[0]` for all 65536 err values; or the same iverilog width check with the real expression. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | `w_offset_step = {err[15], (err[15:1] + 15'(err[0]))}`. For err = 0xFFFF, err[15:1] = 0x7FFF and the 15-bit sum with err[0] = 1 wraps to 0, so the step is {1, 0x0000} = 0x8000; line 832 adds it to `reg_global_offset`, which moves by -32768 NTU instead of 0. A 5-line iverilog check of the same expression printed err=-1: rtl_step=-32768, expected 0; err=-2, -3, -5, +5 matched the expected values. After the jump the next error is +32767 and the offset needs several references to return, while the slave global time (time mark, stop-watch and the `gte`/`dis` logic) is wrong. |
| Expected | DEC-099 half step = arithmetic shift right of the error plus its low bit in the 16-bit modulo space, which is 0 for err = -1. |
| Root-cause analysis | `m_canfd_tt.sv:460-461`. Trigger: level-2 build (PARA_CANFD_TT_L2_EN = 1); a slave with a valid global phase and Disc = 0 receives a reference whose `w_offset_err = w_offset_target - reg_global_offset` is 0xFFFF (-1); the error settles at -1 whenever the master and the slave global time differ by one NTU in the negative direction. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-301_before_1 (tt_b3_halfstep, TT_EN=1,L2=1, FAIL); BUG-301_before_v54 (tt_b3_halfstep, TT_EN=1,L2=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-301_after_1 (tt_b3_halfstep, TT_EN=1,L2=1, PASS); BUG-301_after_nb1 (tt_b3_sgt_keep, TT_EN=1,L2=1,EXTSYNC=1, PASS). Logs and `runs.json` in `bug_fix/BUG-301/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | build the step in 16 bits: `w_offset_step = {w_offset_err[15], w_offset_err[15:1]} + 16'(w_offset_err[0]);` |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-302 Master cycle count runs one ahead of the slaves

| Field | Value |
|---|---|
| ID | BUG-302 |
| Title | Master cycle count runs one ahead of the slaves |
| Review ID | PB-43 (vlsit_impl_2026-12-21.md, local PB-G-02), severity High, confidence INFERENCE |
| Testcase | system test with a master list that has a Tx_Single of cycle code 0000110 (every fourth cycle) plus a slave checking the cycle in which the message appears; or an SVA comparing the master `cycle_count` with the count carried in its last reference. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | byte0 of the reference carries `reg_cycle_count` (N). At the success of that frame the master executes `reg_cycle_count <= reg_cycle_count + 1` (or 0 after the last cycle), so during the basic cycle that this reference starts the master counts N+1 while every slave takes N from the frame (line 869). Master triggers are matched with N+1, slave triggers with N; the txu/txo matrix check at the reference with count == last (lines 1062-1070) is made at the start of the last cycle instead of its end, and a backup master that takes over repeats or skips a count. All the system tests use master cycle codes of 0, so this is not exposed. |
| Expected | HDS 10.13.3 and 10.13.5: the cycle count comes from the reference message; a master counts, a slave takes the received count; all nodes share the same count in a basic cycle. |
| Root-cause analysis | `m_canfd_tt.sv:434` and `m_canfd_tt.sv:1041-1047` (slave side: `m_canfd_tt.sv:869`). Trigger: any node that is a time master (tm_en = 1) and sends a reference; visible when a master trigger has a cycle code other than 0 or the matrix has more than one basic cycle. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-302_before_1 (tt_b3_mcount, TT_EN=1,L1, FAIL); BUG-302_before_v54 (tt_b3_mcount, TT_EN=1,L1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-302_after_1 (tt_b3_mcount, TT_EN=1,L1, PASS); BUG-302_after_nb1 (tt_b3_events, TT_EN=1, PASS); BUG-302_after_nb2 (tt_cmd_done, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-302/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | build byte0 from the count of the cycle that the frame starts (next count, wrapping at `i_matrix_cycles_last`), capture it at `o_tt_ref_frame_valid_can` and load `reg_cycle_count` from the captured value at success instead of incrementing. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-303 The master wipes the global-time preset at every own reference

| Field | Value |
|---|---|
| ID | BUG-303 |
| Title | The master wipes the global-time preset at every own reference |
| Review ID | PB-44 (vlsit_impl_2026-12-21.md, local PB-G-03), severity High, confidence INFERENCE |
| Testcase | level-2 system test (master + slave) that applies `sgt` and checks the slave global time two cycles later; or an SVA that `global_offset` is unchanged by a reference success without a new `sgt`. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | SGT sets `reg_global_offset <= gt_pre - local_time` and `reg_disc_nxt`; the next reference carries the preset time and Disc = 1, but at its success the master executes `reg_disc_nxt <= 0` and, for `i_tm_en && L2`, `reg_global_offset <= 0` (lines 1051-1055). From then on the master global time equals its local time again while the slaves, which accepted the jump, converge back to the master local time through the half-step filter. An SGT that arrives between the frame build and the result is also cleared without having been announced. |
| Expected | REQ-TT-013 and the unit-test oracle: SGT applies cfd_tt_gpre as the global time phase, with Disc announcing the discontinuity; HDS 10.13.5 says Master_Ref_Mark is the global time of the master. |
| Root-cause analysis | `m_canfd_tt.sv:1051-1057` (preset at `m_canfd_tt.sv:744-749`). Trigger: level 2 with EXTSYNC: software writes `gt_pre` and `sgt` on the time master; the master then sends its next reference. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-303_before_1 (tt_b3_sgt_keep, TT_EN=1,L2=1,EXTSYNC=1, FAIL); BUG-303_before_v54 (tt_b3_sgt_keep, TT_EN=1,L2=1,EXTSYNC=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-303_after_1 (tt_b3_sgt_keep, TT_EN=1,L2=1,EXTSYNC=1, PASS); BUG-303_after_nb1 (tt_extsync, EXTSYNC=1, PASS); BUG-303_after_nb2 (tt_extsync_off, EXTSYNC=0, PASS); BUG-303_after_nb3 (tt_b3_halfstep, TT_EN=1,L2=1, PASS). Logs and `runs.json` in `bug_fix/BUG-303/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | reset the offset only when `reg_global_phase_valid` is 0 (first own reference); keep the offset otherwise, and clear `reg_disc_nxt` only when the Disc value sent equals the pending one (capture it at frame-valid). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-304 Held CDC miss data is re-applied to the CSR

| Field | Value |
|---|---|
| ID | BUG-304 |
| Title | Held CDC miss data is re-applied to the CSR |
| Review ID | PB-45 (vlsit_impl_2026-12-21.md, local PB-G-04), severity High, confidence FACT |
| Testcase | directed test: cause a miss through the CDC for buffer A, W1C it, then cause a local miss on buffer B and check that bit A stays 0; or an SVA `o_cfd_*_wdata & ~csr_value` is a subset of the currently valid set masks. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the handshake destination register `reg_data_dst` keeps its last value after `valid` drops. `m_canfd_tt_miss` forms `wdata = csr / i_ttb_miss_set_bus / local_pending` and `we = commit & (/i_ttb_miss_set_bus / /local_pending)`, with `commit = ready & (i_miss_valid_bus / /local_pending)`; the held data is not qualified by `i_miss_valid_bus`. A local miss therefore commits the old CDC mask again and sets the cleared bits. The same holds for `ttr_miss0/1` (`we = commit & /i_ttr_miss_set_bus`). |
| Expected | CDC-015 and REQ-TT-009/010: a miss bit is set only for a miss that was reported; a bit cleared by W1C stays clear until a new miss. |
| Root-cause analysis | `m_canfd_tt_miss.sv:65-75` with `m_canfd_sync_hsk.sv:89-109`. Trigger: a miss bit is set through the CDC (for example `cfd_ttr_miss0` bit 3), software clears it by W1C, and later any local TXH miss pulse (`i_ttb_miss_local_set_bus`) occurs. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-304_before_1 (tt_miss_b3, default, FAIL); BUG-304_before_v54 (tt_miss_b3, default, FAIL). After (Verilator 5.054, 2026-12-22): BUG-304_after_1 (tt_miss_b3, default, PASS). Logs and `runs.json` in `bug_fix/BUG-304/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | mask the CDC masks with the valid level: `w_set_ttb = i_miss_valid_bus ? i_ttb_miss_set_bus : '0` (same for ttr0/ttr1) and use it in both wdata and we. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt_miss.sv, verification/tests/unit/tb_tt_miss_b3.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-305 An accepted reference frame can stay pending in BSP and leave late

| Field | Value |
|---|---|
| ID | BUG-305 |
| Title | An accepted reference frame can stay pending in BSP and leave late |
| Review ID | PB-46 (vlsit_impl_2026-12-21.md, local PB-G-05), severity High, confidence INFERENCE |
| Testcase | directed test: accept a reference frame and inject a foreign SOF in the same bit time; check that BSP drops the frame and TT gets `cancel`; SVA: a TT-owned `reg_tx_buf_valid` is not held while the state is not IDLE/INTEG/SOF. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | BSP accepts the frame (`w_tx_accept`, owner TT) but starts it only at `i_tx_point`. The foreign SOF moves BSP out of IDLE. `reg_ref_hold` is cleared by `i_sof_sample_can`; `w_tx_join` excludes the TT owner (`~reg_tx_owner_tt`); `w_tx_trigger_expire_pending` needs `reg_tx_trigger_valid`, which is 0 for a TT-owned frame. So `reg_tx_buf_valid` stays 1 with the old frame; `w_tx_frame_ready_base` (line 553) is 0 and every ordinary Tx frame and every following reference (`o_tt_ref_frame_ready_can` = 0, only `txu`) is refused, until some permit opens (a Tx_Enable window or the clock of the next `w_ref_due`, line 533); then `w_tx_start` sends the stale frame with its old cycle count and global time. |
| Expected | REQ-TT-021 / WF-078: no late frame after BSP becomes idle; the next attempt belongs to the next scheduled trigger; REQ-TT-019: exactly one TT-owned outcome. |
| Root-cause analysis | `m_canfd_tt.sv:517-524`; `m_canfd_bsp.sv:553-571`, `m_canfd_bsp.sv:578-581`, `m_canfd_bsp.sv:595-603`. Trigger: the time master's reference frame is accepted in IDLE or INTEG, and before its transmit point another node's SOF is sampled (two potential masters triggering together, or any frame that starts at that moment). |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-305_before_1 (bsp_ttref_b3, default, FAIL); BUG-305_before_v54 (bsp_ttref_b3, default, FAIL). After (Verilator 5.054, 2026-12-22): BUG-305_after_1 (bsp_ttref_b3, default, PASS). Logs and `runs.json` in `bug_fix/BUG-305/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | add a TT-owner expiry in BSP: `reg_tx_buf_valid & reg_tx_owner_tt & ~reg_tx_role & (state != IDLE & state != INTEG)` releases the buffer and returns a cancel result to TT. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_bsp.sv (TT reference drop with cancel result), verification/tests/unit/tb_bsp_ttref_b3.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-306 A master's Watch trigger fires `wtr` inside a gap

| Field | Value |
|---|---|
| ID | BUG-306 |
| Title | A master's Watch trigger fires `wtr` inside a gap |
| Review ID | PB-47 (vlsit_impl_2026-12-21.md, local PB-G-06), severity High, confidence INFERENCE |
| Testcase | system test of tb_sys_ttg with a Watch trigger added to the master list; SVA: no `wtr` while `gap_active` and `master_st == 1`. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | at the Tx_Ref trigger `gap_active` = 1, `gap_pending` = 0 and the state becomes GAP. The sequencer goes on; cycle time is not restarted, so it reaches the Watch mark. The first branch needs `gap_pending`, the second needs state OUT, so the last branch runs: `wtr`, `tt_fail`, level 3. Watch and Watch_Gap are not distinguished by the gap state or by the master role. |
| Expected | HDS 10.13.7: in a gap the nodes use the gap variants of the reference and watch triggers; a master that holds the gap does not expect a reference. |
| Root-cause analysis | `m_canfd_tt.sv:995-1011` (gap start at `m_canfd_tt.sv:944-948`). Trigger: tt_mode 3, a node with tm_en = 1 whose trigger list contains a Watch trigger after its Tx_Ref trigger; the reference had Next_is_Gap = 1 so the master starts a gap at its Tx_Ref trigger. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-306_before_1 (tt_b3_gap_watch, TT_EN=1,L1,tt_mode3, FAIL); BUG-306_before_v54 (tt_b3_gap_watch, TT_EN=1,L1,tt_mode3, FAIL). After (Verilator 5.054, 2026-12-22): BUG-306_after_1 (tt_b3_gap_watch, TT_EN=1,L1,tt_mode3, PASS); BUG-306_after_nb1 (tt_b3_iwt, TT_EN=1, PASS); BUG-306_after_nb2 (tt_cmd_done, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-306/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | qualify the Watch cases: ignore `LPARA_TRIG_WATCH` while `reg_gap_active`, and ignore `LPARA_TRIG_WATCH_GAP` for a node that is the current master. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-307 TT block is not inert with PARA_CANFD_TT_EN = 0

| Field | Value |
|---|---|
| ID | BUG-307 |
| Title | TT block is not inert with PARA_CANFD_TT_EN = 0 |
| Review ID | PB-48 (vlsit_impl_2026-12-21.md, local PB-G-07), severity Medium, confidence FACT |
| Testcase | directed test with TT_EN=0: send a frame with ID 0 and check `cfd_ttirq_raw` and `o_tt_sync_mark`; write tt_mode = 2 and request sleep. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | `w_rx_ref_match` has no `i_tt_en`/`i_tt_mode` term, so the receive block sets sync state FIRST/SCHEDULE, cycle count, master state, restarts cycle time and raises events `ssm`/`csm`; `reg_evt_sync_mark` drives the `o_tt_sync_mark` pin; the events reach the TT interrupt bank and the summaries (no TT_EN gating in the top, the CDC or the IRQ block). `tt_mode` is not gated by the feature bit and `o_tt_active_can` follows it, which blocks sleep in `m_canfd_pwr.sv` (INFERENCE for the sleep effect). |
| Expected | a build without TT has no TT behaviour: ports and CSRs inert (task request); REQ-TT-001. |
| Root-cause analysis | `m_canfd_tt.sv:827-891` and `m_canfd_tt.sv:1149`. Trigger: build with PARA_CANFD_TT_EN = 0; a Classic frame whose identifier matches `ref_id` (reset 0: standard IDs 0 to 7) is received, or software writes `cfd_tt_cfg.tt_mode` != 0. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-307_before_1 (tt_b3_tten0, TT_EN=0, FAIL); BUG-307_before_v54 (tt_b3_tten0, TT_EN=0, FAIL). After (Verilator 5.054, 2026-12-22): BUG-307_after_1 (tt_b3_tten0, TT_EN=0, PASS); BUG-307_after_nb1 (tt_b3_mode0_wd, TT_EN=1,tt_mode0, PASS); BUG-307_after_nb2 (tt_b3_mode1, TT_EN=1,tt_mode1, PASS). Logs and `runs.json` in `bug_fix/BUG-307/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | gate `w_rx_ref_match` and `o_tt_active_can` with `i_tt_en` (and `i_tt_mode != 0` for the receive block), and mask the TT events with `PARA_CANFD_TT_EN` in the top. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-308 Watchdog fires in tt_mode 0 with the reset value

| Field | Value |
|---|---|
| ID | BUG-308 |
| Title | Watchdog fires in tt_mode 0 with the reset value |
| Review ID | PB-49 (vlsit_impl_2026-12-21.md, local PB-G-08), severity Medium, confidence INFERENCE |
| Testcase | build TT_EN = 1, leave tt_mode 0 and wait 300 NTU; check `cfd_ttirq_raw.apw`. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the NTU generator runs (line 752 needs only `i_tt_en`), the watchdog counts 256 NTU, then raises `apw`, sets `tt_fail` and level 3, and repeats every 256 NTU; software must kick a watchdog of a mode it does not use. Tx permit is not blocked because mode 0 forces it to 1 (line 529). |
| Expected | HDS 10.13.10: the watchdog belongs to the TT operation; the limit 0 disables it for development; mode 0 is plain CAN. |
| Root-cause analysis | `m_canfd_tt.sv:1102-1119`; reset value at `csr/m_vlsit_csr_canfd.sv:5477`. Trigger: PARA_CANFD_TT_EN = 1, tt_mode = 0 (event-driven), `appwd_lim` left at its reset value 1 and software does not kick. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-308_before_1 (tt_b3_mode0_wd, TT_EN=1,tt_mode0, FAIL); BUG-308_before_v54 (tt_b3_mode0_wd, TT_EN=1,tt_mode0, FAIL). After (Verilator 5.054, 2026-12-22): BUG-308_after_1 (tt_b3_mode0_wd, TT_EN=1,tt_mode0, PASS); BUG-308_after_nb1 (tt_b3_mode1, TT_EN=1,tt_mode1, PASS); BUG-308_after_nb2 (tt_b3_tten0, TT_EN=0, PASS). Logs and `runs.json` in `bug_fix/BUG-308/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | run the NTU generator, the watchdog and the Rx reference block only when `i_tt_mode != 0`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-309 Stop-watch is not re-armed when software clears swe

| Field | Value |
|---|---|
| ID | BUG-309 |
| Title | Stop-watch is not re-armed when software clears swe |
| Review ID | PB-50 (vlsit_impl_2026-12-21.md, local PB-G-09), severity Medium, confidence FACT |
| Testcase | directed test (TEST-055): capture, clear swe, capture again. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | `reg_swatch_armed` is cleared at the capture and set again only in the `else if (!w_swatch_en)` branch, i.e. when the source field is 0. TT has no input from the swe status bit, so the second edge is ignored. |
| Expected | HDS 10.13.9 and `spec/csr/debug.json` (swt): the next capture waits until `swe` is cleared; software clearing `swe` arms the next capture. |
| Root-cause analysis | `m_canfd_tt.sv:1094-1100`. Trigger: the stop-watch captures once (swe raised), software clears `swe`, a second pin edge arrives while `swatch_src` stays non-zero. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-309_before_1 (tt_b3_swatch, TT_EN=1, FAIL); BUG-309_before_v54 (tt_b3_swatch, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-309_after_1 (tt_b3_swatch, TT_EN=1, PASS); BUG-309_after_nb1 (tt_cmd_done, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-309/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | add the `swe` raw bit (or its W1C pulse) as an input and re-arm on its clear. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv, rtl/m_canfd_top.sv (u_canfd_sync_bit_ttswe); spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-310 Sequencer skips non-matching entries one per NTU

| Field | Value |
|---|---|
| ID | BUG-310 |
| Title | Sequencer skips non-matching entries one per NTU |
| Review ID | PB-51 (vlsit_impl_2026-12-21.md, local PB-G-10), severity Medium, confidence INFERENCE |
| Testcase | model comparison (TEST-051) with random lists that have equal marks and different cycle codes; directed list: marks 100,100,100,100 with cycle codes of different cycles. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the case branch `3'b01?` advances the index by one only on an NTU tick; the next entry is looked at one NTU later. With k skipped entries the matching entry is reached k NTU late; if its mark is below the cycle time (branch `3'b001`) the sequencer raises `cfe` and `tt_fail`. |
| Expected | HDS 10.13.4: the sequencer finds the first trigger whose cycle code matches and waits for its mark; a list sorted by mark is legal. |
| Root-cause analysis | `m_canfd_tt.sv:1023-1033` (condition at `m_canfd_tt.sv:937-939`). Trigger: a list with several entries of other cycle codes that sit in front of the next matching entry and have a mark at or below the current cycle time (legal: marks may be equal). |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-310_before_1 (tt_b3_skip, TT_EN=1, FAIL); BUG-310_before_v54 (tt_b3_skip, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-310_after_1 (tt_b3_skip, TT_EN=1, PASS); BUG-310_after_nb1 (tt_b3_window, TT_EN=1, PASS); BUG-310_after_nb2 (tt_b3_refprio, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-310/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | advance over non-matching entries every CAN clock (drop `w_ntu_tick` in the skip condition) or look ahead to the next matching index. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-311 Window counter is not re-armed and loses a trigger exactly tew later

| Field | Value |
|---|---|
| ID | BUG-311 |
| Title | Window counter is not re-armed and loses a trigger exactly tew later |
| Review ID | PB-52 (vlsit_impl_2026-12-21.md, local PB-G-11), severity Medium, confidence INFERENCE |
| Testcase | directed test with two Tx triggers tew NTU apart and a pending event message (TEST-052, TEST-078). |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | trigger processing assigns `reg_tx_window_left <= tew` (line 979), but the decrement at line 1085 comes later in the same clocked block and, for a non-zero counter on the same NTU tick, overrides it. (a) The second trigger reuses the old tag and the window still closes at the first deadline. (b) At tick t0+tew the counter is 1, so the trigger gets the tag of the closing window and the counter goes to 0 in the same tick; the descriptor reaches TXH after the window has closed and becomes a miss. |
| Expected | HDS 10.13.3: a Tx_Enable window of tew NTU opens at the mark of a Tx trigger (case (b) is a new window). Case (a) is not stated in the part of the HDS that I read. |
| Root-cause analysis | `m_canfd_tt.sv:965-979` and `m_canfd_tt.sv:1085-1086`. Trigger: (a) a second Tx trigger while the window of the first is still open; (b) a trigger exactly tew NTU after the previous one. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-311_before_1 (tt_b3_window, TT_EN=1, FAIL); BUG-311_before_v54 (tt_b3_window, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-311_after_1 (tt_b3_window, TT_EN=1, PASS); BUG-311_after_nb1 (tt_b3_skip, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-311/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | let the reload win: write the decrement first and the trigger reload last, or `if (trigger accepted) left <= tew; else if (w_ntu_tick && left != 0) left <= left - 1`; when left == 1 at a trigger also create a new tag. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-312 Cycle time runs while the trigger cache is still loading

| Field | Value |
|---|---|
| ID | BUG-312 |
| Title | Cycle time runs while the trigger cache is still loading |
| Review ID | PB-53 (vlsit_impl_2026-12-21.md, local PB-G-12), severity Medium, confidence INFERENCE |
| Testcase | directed test with TRIG_NUM = 32, an NTU of 8 clocks and a first mark of 2. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the NTU generator and `reg_cycle_time` start with the INIT exit; the sequencer works only when `reg_cache_valid` is 1. When the load is done the first entry may have a mark below the running cycle time, which gives `cfe` (branch `3'b001`); a master's Tx_Ref trigger would also come late relative to the intended cycle start. |
| Expected | HDS 10.13.5: nodes start the list with cycle time 0 at the list start. |
| Root-cause analysis | `m_canfd_tt.sv:752-761` with `m_canfd_tt.sv:376` and `m_canfd_tt.sv:772-821`. Trigger: INIT falls with TT enabled; the cache load takes N CDC round trips and the first trigger marks are small (early Rx or Tx triggers) or the NTU is short. |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-312_before_1 (tt_b3_cache_ct, TT_EN=1,TRIG_NUM=32,RAM_LAT=8, FAIL); BUG-312_before_v54 (tt_b3_cache_ct, TT_EN=1,TRIG_NUM=32,RAM_LAT=8, FAIL). After (Verilator 5.054, 2026-12-22): BUG-312_after_1 (tt_b3_cache_ct, TT_EN=1,TRIG_NUM=32,RAM_LAT=8, PASS); BUG-312_after_nb1 (tt_b3_skip, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-312/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | hold `reg_cycle_time` (and `local_time`) at 0 while `reg_cache_loading`, or start them with `reg_cache_valid`. Audit correction: hold only `reg_cycle_time` (or restart it when the cache becomes valid), not `local_time`, which is free-running and feeds Sync_Mark and global time; the start-up clause is HDS 10.13.6. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-313 REQ-TT-018 (FD eligibility in TT windows) is not implemented

| Field | Value |
|---|---|
| ID | BUG-313 |
| Title | REQ-TT-018 (FD eligibility in TT windows) is not implemented |
| Review ID | F-68 (vlsit_impl_2026-12-21.md, local F-G-01), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | no output states the kind of the window, no latch of the window kind at SOF and no FD form error or Tx refusal exists, so a TT node can send and receive FD frames in strict windows. TEST-065, WF-072 and COV-013 have nothing to check. |
| Expected | no output states the kind of the window, no latch of the window kind at SOF and no FD form error or Tx refusal exists, so a TT node can send and receive FD frames in strict windows. TEST-065, WF-072 and COV-013 have nothing to check. |
| Root-cause analysis | `m_canfd_tt.sv:528-534` (only a permit), `m_canfd_bsp.sv:1383-1388`, `m_canfd_bsp.sv:1454-1461`; HDS REQ-TT-018 (line 252), 10.13.11, line 4363 (claims "RTL/lint now"); greps for strict, event-window and FD-eligibility terms in `rtl/` found nothing.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Documentation only: HDS FEAT-013, REQ-TT-001, REQ-TT-018, 10.13 intro, 10.13.11, DEC-072, TBD-017, WF-072, TEST-065, COV-013, traceability row; DV spec 9.2. |
| Classification | Specification defect |
| Proposed action | Update document: HDS states REQ-TT-018 (FD in TT windows) as not supported in this release; TT schedules Classical frames only (engineer decision 2026-12-22). |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Update document: REQ-TT-018 marked not supported, software rule "no FD frames in tt_mode 2/3"; WF-072, TEST-065, COV-013 withdrawn; DEC-072 and TBD-017 revised. Commit pending. |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-314 Several configuration errors of 10.13.4 are not detected

| Field | Value |
|---|---|
| ID | BUG-314 |
| Title | Several configuration errors of 10.13.4 are not detected |
| Review ID | F-69 (vlsit_impl_2026-12-21.md, local F-G-02), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | checked in RTL: unsorted marks, EndOfList inside trig_num, trig_num 0 or too large, matrix not a power of two, rdlc < 4 for a level-2 master, msg >= TXBUF_MAX, Tx_Ref without tm_en, runtime mark < cycle time. Not checked: a Tx_Merged not followed by a Tx_Single or Tx_Merged, an Rx trigger inside a Tx_Enable window, an Rx trigger close to a reference trigger, a trigger earlier than the end of the reference message; a level-1 `rdlc` = 0 is accepted. Also any EndOfList word within the first trig_num words is rejected, while the HDS says unused words after the Watch trigger are EndOfList. The Tx merged-chain error means a window can end without its last Single. |
| Expected | checked in RTL: unsorted marks, EndOfList inside trig_num, trig_num 0 or too large, matrix not a power of two, rdlc < 4 for a level-2 master, msg >= TXBUF_MAX, Tx_Ref without tm_en, runtime mark < cycle time. Not checked: a Tx_Merged not followed by a Tx_Single or Tx_Merged, an Rx trigger inside a Tx_Enable window, an Rx trigger close to a reference trigger, a trigger earlier than the end of the reference message; a level-1 `rdlc` = 0 is accepted. Also any EndOfList word within the first trig_num words is rejected, while the HDS says unused words after the Watch trigger are EndOfList. The Tx merged-chain error means a window can end without its last Single. |
| Root-cause analysis | HDS 10.13.4 (error list); `m_canfd_tt.sv:772-821`, `m_canfd_tt.sv:936-1035`.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-314_before_1 (tt_b3_cfgerr, TT_EN=1, FAIL); BUG-314_before_v54 (tt_b3_cfgerr, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-314_after_1 (tt_b3_cfgerr, TT_EN=1, PASS); BUG-314_after_nb1 (tt_b3_rdlc0, TT_EN=1,L1, PASS); BUG-314_after_nb2 (tt_b3_skip, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-314/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | add the missing checks at cache load (one pass over the loaded words) with `cfe`, and align the EndOfList rule with the HDS. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-315 Fatal reaction and error-level mapping are incomplete

| Field | Value |
|---|---|
| ID | BUG-315 |
| Title | Fatal reaction and error-level mapping are incomplete |
| Review ID | F-70 (vlsit_impl_2026-12-21.md, local F-G-03), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | S3 (`cfe`, `apw`, `wtr`) only latches `tt_fail`, which stops new Tx; the node does not enter bus monitoring, does not set INIT and still acknowledges frames. `gte` does not raise level 1, a CAN bus-off is not an S3 source, and the level never decreases until INIT. The HDS says S3 "enters bus monitoring and INIT". |
| Expected | S3 (`cfe`, `apw`, `wtr`) only latches `tt_fail`, which stops new Tx; the node does not enter bus monitoring, does not set INIT and still acknowledges frames. `gte` does not raise level 1, a CAN bus-off is not an S3 source, and the level never decreases until INIT. The HDS says S3 "enters bus monitoring and INIT". |
| Root-cause analysis | HDS 10.13.10 (lines 2335-2337) and 10.13.11; `m_canfd_tt.sv:1121-1127`, `m_canfd_tt.sv:1149`; `m_canfd_pwr.sv:120-185`; no bus-off input to `m_canfd_tt`.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-315_before_1 (tt_b3_gte_lvl, TT_EN=1,L2=1, FAIL); BUG-315_before_2 (struct_s3_reaction, static, FAIL); BUG-315_before_v54 (tt_b3_gte_lvl, TT_EN=1,L2=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-315_after_1 (tt_b3_gte_lvl, TT_EN=1,L2=1, PASS); BUG-315_after_nb1 (tt_b3_busoff, TT_EN=1, PASS); BUG-315_after_nb2 (tt_b3_cfgerr, TT_EN=1, PASS); BUG-315_after_struct (struct_s3_reaction, static, PASS). Logs and `runs.json` in `bug_fix/BUG-315/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | add the bus-off input, `gte` to the level 1 sources, and a hook that sets the monitor request and INIT on `tt_fail`; or relax the HDS text to what the RTL does. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv, rtl/m_canfd_top.sv (u_canfd_sync_bit_tts3, INIT hardware set), review/impl_2026-12-21/bug_fix/check_b3_structural.py; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-316 `ecs` cannot load a new NumCfg

| Field | Value |
|---|---|
| ID | BUG-316 |
| Title | `ecs` cannot load a new NumCfg |
| Review ID | F-71 (vlsit_impl_2026-12-21.md, local F-G-04), severity High, confidence INFERENCE |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the CSR description says NumCfg changes only with `ecs` after the configuration, but `cfd_tt_turn` is protected by INIT and CCE and the CAN-domain copy is refreshed only at INIT edges; ECS therefore re-applies the value that was loaded at INIT exit. The same holds for the run-time fields tmark and tm_src (DEC-142). The external clock synchronisation of the time master cannot adjust NTU at run time. |
| Expected | the CSR description says NumCfg changes only with `ecs` after the configuration, but `cfd_tt_turn` is protected by INIT and CCE and the CAN-domain copy is refreshed only at INIT edges; ECS therefore re-applies the value that was loaded at INIT exit. The same holds for the run-time fields tmark and tm_src (DEC-142). The external clock synchronisation of the time master cannot adjust NTU at run time. |
| Root-cause analysis | `m_canfd_wprot.sv:138-141`, `m_canfd_cdc.sv:362-378`, `m_canfd_tt.sv:739-743`; `spec/csr/debug.json` numcfg description.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-316_before_1 (struct_ecs_numcfg, static, FAIL). After (Verilator 5.054, 2026-12-22): BUG-316_after_nb0 (tt_b3_ecs, TT_EN=1,L2=1,EXTSYNC=1, PASS); BUG-316_after_nb1 (tt_extsync, EXTSYNC=1, PASS); BUG-316_after_struct (struct_ecs_numcfg, static, PASS). Logs and `runs.json` in `bug_fix/BUG-316/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | either exclude `cfd_tt_turn` numcfg from the INIT-edge snapshot (transfer it by handshake with the ECS command) and allow its write outside INIT, or correct the CSR text and REQ-TT-013 to the INIT-only behaviour. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv, rtl/m_canfd_cdc.sv (ECS + numcfg handshake u_canfd_sync_hsk_9), rtl/m_canfd_top.sv, rtl/m_canfd_wprot.sv (cfd_tt_turn removed from the protected list), review/impl_2026-12-21/bug_fix/check_b3_structural.py; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-317 `iwt` timing and the "message seen" rule

| Field | Value |
|---|---|
| ID | BUG-317 |
| Title | `iwt` timing and the "message seen" rule |
| Review ID | F-73 (vlsit_impl_2026-12-21.md, local F-G-06), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the RTL raises `iwt` at the first Watch trigger entry in state OUT. The HDS says the Watch trigger is ignored until some message has been seen and `iwt` fires at the maximum cycle time; there is no "message seen" tracking in the RTL. A node that starts on a busy bus raises `iwt` at its Watch mark although traffic is present. |
| Expected | the RTL raises `iwt` at the first Watch trigger entry in state OUT. The HDS says the Watch trigger is ignored until some message has been seen and `iwt` fires at the maximum cycle time; there is no "message seen" tracking in the RTL. A node that starts on a busy bus raises `iwt` at its Watch mark although traffic is present. |
| Root-cause analysis | HDS 10.13.6; `m_canfd_tt.sv:1002-1004`.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-317_before_1 (tt_b3_iwt, TT_EN=1, FAIL); BUG-317_before_v54 (tt_b3_iwt, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-317_after_1 (tt_b3_iwt, TT_EN=1, PASS); BUG-317_after_nb1 (tt_b3_gap_watch, TT_EN=1,L1,tt_mode3, PASS). Logs and `runs.json` in `bug_fix/BUG-317/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | track any valid frame since INIT and raise `iwt` only at the maximum cycle time; or update the HDS. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-318 tt_mode 1 behaves like an active TT mode

| Field | Value |
|---|---|
| ID | BUG-318 |
| Title | tt_mode 1 behaves like an active TT mode |
| Review ID | F-74 (vlsit_impl_2026-12-21.md, local F-G-07), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the CSR defines tt_mode 1 as "TT configuration", but every `tt_mode != 0` test treats it as running: it loads the cache, runs the schedule and lets masters send references, and sleep is refused for 1 as well as for 2 and 3. The HDS 10.15.6 says only modes 2 and 3 refuse sleep. |
| Expected | the CSR defines tt_mode 1 as "TT configuration", but every `tt_mode != 0` test treats it as running: it loads the cache, runs the schedule and lets masters send references, and sleep is refused for 1 as well as for 2 and 3. The HDS 10.15.6 says only modes 2 and 3 refuse sleep. |
| Root-cause analysis | `m_canfd_tt.sv:376`, `m_canfd_tt.sv:1149`, `spec/csr/debug.json:7862`; HDS 10.15.6 (sleep refusal for mode 2/3).. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-318_before_1 (tt_b3_mode1, TT_EN=1,tt_mode1, FAIL); BUG-318_before_v54 (tt_b3_mode1, TT_EN=1,tt_mode1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-318_after_1 (tt_b3_mode1, TT_EN=1,tt_mode1, PASS); BUG-318_after_nb1 (tt_b3_mode0_wd, TT_EN=1,tt_mode0, PASS); BUG-318_after_nb2 (tt_b3_tten0, TT_EN=0, PASS). Logs and `runs.json` in `bug_fix/BUG-318/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | treat tt_mode 1 as configuration only (no schedule, no references, sleep allowed) or define it in the HDS as active. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv, rtl/m_canfd_top.sv (i_tt_mode_act_bus gated by PARA_CANFD_TT_EN); spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-319 Meaning of `ssm`, `sbc` and `csm`

| Field | Value |
|---|---|
| ID | BUG-319 |
| Title | Meaning of `ssm`, `sbc` and `csm` |
| Review ID | F-75 (vlsit_impl_2026-12-21.md, local F-G-08), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | `ssm` is raised at every received reference (each basic cycle), `sbc` only for the node's own reference, and `csm` at each reference after the first although the mode did not change. A slave never raises `sbc` and no node raises `ssm` at the start of the matrix cycle only. |
| Expected | `ssm` is raised at every received reference (each basic cycle), `sbc` only for the node's own reference, and `csm` at each reference after the first although the mode did not change. A slave never raises `sbc` and no node raises `ssm` at the start of the matrix cycle only. |
| Root-cause analysis | HDS 10.13.10 (event table: ssm start of matrix cycle, sbc start of basic cycle, csm change of synchronisation mode); `m_canfd_tt.sv:883` and `m_canfd_tt.sv:889` (receive), `m_canfd_tt.sv:1061` and `m_canfd_tt.sv:1076` (own reference).. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-319_before_1 (tt_b3_events, TT_EN=1, FAIL); BUG-319_before_v54 (tt_b3_events, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-319_after_1 (tt_b3_events, TT_EN=1, PASS); BUG-319_after_nb1 (tt_b3_mcount, TT_EN=1,L1, PASS). Logs and `runs.json` in `bug_fix/BUG-319/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | raise `sbc` at every reference (own or received), `ssm` when the received or sent count is 0, and `csm` when the sync state changes. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-320 Reference message layout has no named constants

| Field | Value |
|---|---|
| ID | BUG-320 |
| Title | Reference message layout has no named constants |
| Review ID | F-76 (vlsit_impl_2026-12-21.md, local F-G-09), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the byte positions (gap bit 7, count [5:0], Disc bit 0, micro fraction [7:5], mark in bytes 2/3, offsets 128/136/144 of the frame vector) are literal bit slices in the sender and in the receiver; the requirement asks for the layout as named localparams. Sender and receiver agree today. |
| Expected | the byte positions (gap bit 7, count [5:0], Disc bit 0, micro fraction [7:5], mark in bytes 2/3, offsets 128/136/144 of the frame vector) are literal bit slices in the sender and in the receiver; the requirement asks for the layout as named localparams. Sender and receiver agree today. |
| Root-cause analysis | REQ-TT-017; `m_canfd_tt.sv:433-436`, `m_canfd_tt.sv:499-510`, `m_canfd_tt.sv:829`, `m_canfd_tt.sv:869`, `m_canfd_tt.sv:882`.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-320_before_1 (struct_ref_layout, static, FAIL). After (Verilator 5.054, 2026-12-22): BUG-320_after_nb0 (tt_b3_halfstep, TT_EN=1,L2=1, PASS); BUG-320_after_nb1 (tt_b3_sgt_keep, TT_EN=1,L2=1,EXTSYNC=1, PASS); BUG-320_after_nb2 (tt_b3_mcount, TT_EN=1,L1, PASS); BUG-320_after_struct (struct_ref_layout, static, PASS). Logs and `runs.json` in `bug_fix/BUG-320/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | define localparams for the offsets and use them in both places. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv, review/impl_2026-12-21/bug_fix/check_b3_structural.py; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-321 Reset value of cfd_tt_mtx.rdlc is outside its legal range (found by the audit of the review)

| Field | Value |
|---|---|
| ID | BUG-321 |
| Title | Reset value of cfd_tt_mtx.rdlc is outside its legal range (found by the audit of the review) |
| Review ID | F-86 (vlsit_impl_2026-12-21.md, local F-M-06), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | The register field `rdlc` (reference message data length code, legal values 1 to 8 for level 1 and 4 to 8 for level 2) resets to 0 (`m_vlsit_csr_canfd.sv:5443`). `m_canfd_tt.sv:503` copies `i_ref_dlc` into the reference frame without a clamp, and the configuration check at `m_canfd_tt.sv:773-777` tests the DLC only for level 2 (`PARA_CANFD_TT_L2_EN`). A level-1 time master that software never configured therefore sends a reference message of DLC 0 without the cycle-count byte, and no `cfe` is raised. This is the reset-value side of the level-1 `rdlc = 0` gap in the configuration-error finding of group G; it was missed by the group review and reported by the second reviewer of the audit sample (false negative). |
| Expected | The register field `rdlc` (reference message data length code, legal values 1 to 8 for level 1 and 4 to 8 for level 2) resets to 0 (`m_vlsit_csr_canfd.sv:5443`). `m_canfd_tt.sv:503` copies `i_ref_dlc` into the reference frame without a clamp, and the configuration check at `m_canfd_tt.sv:773-777` tests the DLC only for level 2 (`PARA_CANFD_TT_L2_EN`). A level-1 time master that software never configured therefore sends a reference message of DLC 0 without the cycle-count byte, and no `cfe` is raised. This is the reset-value side of the level-1 `rdlc = 0` gap in the configuration-error finding of group G; it was missed by the group review and reported by the second reviewer of the audit sample (false negative). |
| Root-cause analysis | `rtl/csr/m_vlsit_csr_canfd.sv:5443`, `m_canfd_tt.sv:503`, `m_canfd_tt.sv:773-777`. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-321_before_1 (tt_b3_rdlc0, TT_EN=1,L1, FAIL); BUG-321_before_2 (struct_rdlc_reset, static, FAIL); BUG-321_before_v54 (tt_b3_rdlc0, TT_EN=1,L1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-321_after_1 (tt_b3_rdlc0, TT_EN=1,L1, PASS); BUG-321_after_nb1 (tt_b3_cfgerr, TT_EN=1, PASS); BUG-321_after_struct_awaiting_B4 (struct_rdlc_reset, static, FAIL). Logs and `runs.json` in `bug_fix/BUG-321/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | Reset `rdlc` to a legal value (for example 4'h4 for level 2 and 4'h1 for level 1) or extend the check at `m_canfd_tt.sv:773-777` to `i_ref_dlc < 1` (and `> 8`) for every level and raise `cfe`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Range check fixed in rtl/m_canfd_tt.sv (a time master with rdlc 0, >8 or <4 in level 2 raises cfe at start). Reset value awaiting B4 CSR: spec/CAN_FD_Controller_CSR.xlsx sheet CSR cfd_tt_mtx.rdlc Reset Value 0x0 -> 0x4 (and the regenerated rtl/csr, spec/csr). spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending. |
| Status | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |

### BUG-322 A received reference does not restart the trigger index when a trigger is processed in the same clock

| Field | Value |
|---|---|
| ID | BUG-322 |
| Title | A received reference does not restart the trigger index when a trigger is processed in the same clock |
| Review ID | none - found by the similar-bug sweep of BUG-310 (phase A, 2026-12-22), confidence FACT (code order), not simulated |
| Testcase | Directed unit test to be written: a received reference whose frame-valid pulse falls on an NTU tick at which a trigger fires or a non-matching entry is skipped; check that the next trigger read is list entry 0. |
| Seed | 1 (directed) |
| Reproduction | Not run in phase A (found by reading `m_canfd_tt.sv`, RTL 1853791) |
| Symptom | The receive block sets `reg_sched_idx <= '0` and `reg_list_done <= 0` (`m_canfd_tt.sv:873-874`); the trigger case statement comes later in the same always block and assigns `reg_sched_idx <= reg_sched_idx + 1` or `reg_list_done <= 1` (`:1018-1027`) when `w_trigger_tick` or the skip term is true in that clock. The later non-blocking assignment wins, so the new basic cycle starts at entry k+1 of the old cycle instead of entry 0 (or with the list marked done). The own-reference success (`:1058-1059`) comes after the case statement and is not affected. |
| Expected | HDS 10.13.4: "At each reference message the sequencer starts at the first element". SVA-024 (triggers in list order). |
| Root-cause analysis | `m_canfd_tt.sv:873-874` versus `m_canfd_tt.sv:1018-1027`. Trigger: a reference frame-valid pulse in the clock of an NTU tick while the sequencer executes or skips an entry (today only at NTU ticks; with the fix of BUG-310 at every clock, so the fix of BUG-310 must include the priority). |
| Evidence | Phase A sweep of BUG-310 (`bug_fix/BUG-310/similar.txt`, `bug_fix/BUG-310/fix_plan.md`); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-322_before_v54 (tt_b3_refprio, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-322_after_1 (tt_b3_refprio, TT_EN=1, PASS); BUG-322_after_nb1 (tt_b3_skip, TT_EN=1, PASS). Logs and `runs.json` in `bug_fix/BUG-322/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | give the reference restart priority: gate the trigger/skip index update with `~w_rx_ref_match` (proposed inside the BUG-310 change). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-323 Tx_Ref_Trigger_Gap and Watch variants are not selected by the gap state

| Field | Value |
|---|---|
| ID | BUG-323 |
| Title | Tx_Ref_Trigger_Gap and Watch variants are not selected by the gap state |
| Review ID | none - found by the similar-bug sweep of BUG-306 (phase A, 2026-12-22), confidence INFERENCE, not simulated |
| Testcase | Directed unit test to be written: a master list Tx_Ref 40, Watch 60, Tx_Ref_Gap 100, Watch_Gap 120 in tt_mode 3; the reference at 40 is refused (BSP busy, txu) outside a gap; check that no reference is sent at 100. |
| Seed | 1 (directed) |
| Reproduction | Not run in phase A (found by reading `m_canfd_tt.sv`, RTL 1853791) |
| Symptom | `w_ref_due` (`m_canfd_tt.sv:425-427`) and the trigger case (`:942`) treat Tx_Ref_Trigger and Tx_Ref_Trigger_Gap alike in and out of a gap: outside a gap a Tx_Ref_Trigger_Gap sends a reference message (a late reference after a missed Tx_Ref_Trigger), and a Tx_Ref_Trigger reached inside a gap also sends one. The Watch part of the same rule is BUG-306. |
| Expected | HDS 10.13.7: "In the state in gap the nodes use the gap variants of the reference and watch triggers"; REQ-TT-021: a missed reference attempt is not sent late, the next attempt is at the next scheduled (non-gap) trigger. |
| Root-cause analysis | `m_canfd_tt.sv:425-427`, `m_canfd_tt.sv:942-961`. Trigger: tt_mode 3 (or a list with Tx_Ref_Trigger_Gap in mode 2) and a Tx_Ref_Trigger_Gap reached outside a gap, or a Tx_Ref_Trigger reached inside a gap. |
| Evidence | Phase A sweep of BUG-306 (`bug_fix/BUG-306/similar.txt`); Before (RTL 1853791, Verilator 5.054 unless noted): BUG-323_before_v54 (tt_b3_refgap, TT_EN=1, FAIL). After (Verilator 5.054, 2026-12-22): BUG-323_after_1 (tt_b3_refgap, TT_EN=1, PASS); BUG-323_after_nb1 (tt_b3_gap_watch, TT_EN=1,L1,tt_mode3, PASS). Logs and `runs.json` in `bug_fix/BUG-323/`; lint after logs `lint_after_*.log` and `lint_diff_*.txt` there. |
| Classification | RTL defect |
| Proposed action | qualify `w_ref_due` and the trigger case: Tx_Ref_Trigger only while `~reg_gap_active`, Tx_Ref_Trigger_Gap only while `reg_gap_active`; fix together with BUG-306. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv; spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, verification/tests/unit/tb_tt_b3.sv, verification/env/run_regression.py (B3 block). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-324 A trigger-cache load aborted by INIT leaves a stale RAM response that shifts the next load by one word

| Field | Value |
|---|---|
| ID | BUG-324 |
| Title | A trigger-cache load aborted by INIT leaves a stale RAM response that shifts the next load by one word |
| Review ID | Found 2026-12-22 by the phase-B system regression of batch B3 (tb_sys_san, SYS-C-33); not in the review |
| Testcase | tb_sys_san (TT_EN_N=1, SAF_MASK_N=10240): N2 leaves INIT, sets INIT again one CAN clock later while its first trigger-word request is in flight, then leaves INIT |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054; probe on RTL 1853791 (`BUG-324/tb_sys_sanprobe_before.sv`, `probe_before_cache_shift_1853791.log`) |
| Symptom | On 1853791 the cache of N2 is `w0=800001cc w1=800001cc` (Watch 460 twice) instead of `w0=800001cc w1=a00002f8` (Watch 460, Watch_Gap 760, as N1 loads it): the Watch_Gap is lost silently. With the B3 fixes the load check of BUG-314 (two triggers with the same mark and overlapping codes) detects the shifted list, raises `cfe`, and S3 sets INIT (BUG-315); in tb_sys_san N2 stays in INIT and phase D fails (`run_after_tb_sys_san_v5054.log`, TB FAIL 10 checks, 2 errors). |
| Expected | HDS 10.13.4 / DEC-095: each load copies the configured words in order; a load stopped by INIT leaves no state that changes the next load. |
| Root-cause analysis | `m_canfd_tt.sv` cache load: INIT clears `reg_cache_loading` and `reg_cache_wait_rsp`, but the CDC-014 response of the request already in flight stays valid in CLK-CAN (`o_tt_ram_rsp_ready_can = reg_cache_wait_rsp` is low). The next load sends its request for word 0, sets `reg_cache_wait_rsp` and accepts the stale response as word 0; the response to its own word-0 request is then stored as word 1. Trigger: INIT set again while a trigger-word request is outstanding (a quick INIT/CCE sequence of software, or S3). |
| Evidence | Probe on 1853791 above; before: BUG-324_before_1 (tb_sys_san, TT_EN_N=1,SAF_MASK_N=10240, B3 RTL without this fix, FAIL 10 checks 2 errors); after: see `BUG-324/runs.json` and `run_after_*` logs; lint `lint_diff_tt.txt`, `lint_diff_full.txt` (no new warning from this fix). |
| Classification | RTL defect (pre-existing; made visible by the BUG-314 check) |
| Proposed action | discard the outstanding response after INIT: a flag set when INIT interrupts a load with a request in flight, which keeps `o_tt_ram_rsp_ready_can` high and drops the next response, and blocks the next request until that response is consumed; or flush CDC-014 on INIT. Implemented: the flag option (smallest change). |
| Engineer Confirmation | Fix RTL (per session goal 'auto fix bugs with less RTL changes') |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files changed: rtl/m_canfd_tt.sv (new flag `reg_cache_rsp_drop`, block `p_ff_cache_rsp_drop`; request blocked and response-ready forced while it is set), spec/VLSIT_CAN_FD_CONTROLLER_HDS.md (CDC-014, TEST-118), verification/tests/system/tb_sys_san.sv (phase B, BUG-315). Commit pending (branch fix/impl-2026-12-21-B3). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

## 4. Closing rules

A `Fix RTL` bug is Closed only when its Resolution names the commit and the fail-before / pass-after run IDs of its ledger and `close-check` passes. An `Update document` bug is Closed when the HDS revision is committed.

## Integration note (2026-12-24)

All batches B1 to B6 are integrated and committed together on branch `fix/impl-2026-12-21`. The integrated regression passed: 208 of 208 unit runs and 65 of 65 system runs. Text above that says "awaiting B4", "awaiting regression" or "commit pending" describes the state before the integration. No bug is marked Closed: the commit hash and the close-check are still to be added.

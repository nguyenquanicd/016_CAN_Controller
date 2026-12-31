# CAN FD Controller - bug report of the implementation review 2026-12-21, batch B1

| Item | Value |
|---|---|
| Document | `review/impl_2026-12-21/bug_fix/B1_bug_report.md` |
| IP | 016_CAN_Controller |
| Version | 0.3 |
| Date | 2026-12-24 |
| Status | Closed |
| Author | Claude (review), decisions by Nguyen Quan |

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-101 | Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-102 | Bus-off recovery is not treated as bus integration by the BTL | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-103 | Rx timestamp is not captured for a frame received after a lost arbitration | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-104 | Stale reg_err_del_count shortens an overload delimiter | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-105 | Stale reg_interm_count after INTERM -> OVL shortens the following intermission | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-106 | SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD) | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-107 | Acknowledged remote frame gives no rx_success when PARA_CANFD_RTR_EN=0 | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-108 | Stale reg_err_passive masks the bit error of an overload flag | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-109 | Classic frame sent with DLC code 9..15 when an FD-flagged element is sent with F | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-110 | Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error in | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-111 | Counter mirror (SM-06) lacks the restricted-operation hold and raises a false sa | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-112 | Error-counter mirror lacks the restricted-operation hold of the primary counters | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-113 | cfd_sts.rbrs and cfd_sts.resi read the wrong signals | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-114 | Dominant bit after an overload flag adds REC+8 (rule 2 applies to the error flag | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-115 | Overload-flag bit errors are not counted when the previous error flag was passiv | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-116 | Pending passive-ACK decision survives an INIT and later adds TEC+8 to an unrelat | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-117 | A rejected timing tuple blocks only the transmit start; the node still receives, | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-118 | A silent node (sleep, wake pending, restart) counts REC+8 per bit of its suppres | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-119 | PARA_CANFD_RTR_EN=0 does not block remote-frame transmission | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-120 | Non-ISO FD CRC start value is the ISO value | High | Specification defect | Update document | Update document | Closed |
| BUG-121 | Stored Rx BRS flag is masked by cfd_ctrl.brse | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-122 | dom_stk is raised at the dom_lim-th dominant sample, not above it | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-123 | SM-06 mirrors only the error counters, not the bit timing | Medium | Specification defect | Update document | Update document | Closed |
| BUG-124 | Stale comment in the `m_canfd_btl` header | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-125 | Stale reg_del_dom_count after a form error in the error delimiter makes the rule-6 event one bit early | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-126 | Bus monitoring mode counts REC+8 per bit of its internally rerouted error flag | Medium | RTL defect | Fix RTL | Fix RTL | Closed |

## 2. Summary

**Status on 2026-12-24: 26 of 26 bugs Closed. Fix commit 43adf50, merged into main by 7c12957.** The paragraphs below are the earlier history.

Phase B (2026-12-22): 24 bugs fixed in the RTL (BUG-117 only its BSP part: the cfg_fix hold awaits B4) and 2 by a document change (BUG-120, BUG-123). BUG-112, BUG-115 and BUG-126 share the change of BUG-111, BUG-108 and BUG-118. Counts: 26 bugs; 25 Fixed - awaiting regression, 1 awaiting B4 (BUG-117). Commit pending.

Bugs: 26 (24 from the review, BUG-125 and BUG-126 from the fix sweep). On 2026-12-22 Nguyen Quan approved all recommendations of the phase-A fix plans ("Duyệt tất cả"): BUG-123 becomes Update document, BUG-125/126 Fix RTL. Decisions recorded by Nguyen Quan on 2026-12-22 ("fix all RTL bugs; update the HDS so that RTL and HDS agree").

## 3. Bugs

### BUG-101 Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick

| Field | Value |
|---|---|
| ID | BUG-101 |
| Title | Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick |
| Review ID | PB-01 (vlsit_impl_2026-12-21.md, local PB-A-01), severity High, confidence `INFERENCE` |
| Testcase | directed simulation with brp = 1 and 2, SJW = 1 and 2, an edge in SEG2 with error > SJW and one in SEG1, comparing the sample and `tx_point` clock with `can_bit_timing_model.py` (this is TEST-036, which has no testbench); also a formal property: the distance between two consecutive sample strobes equals the programmed bit length plus the signed correction. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-101_before_1, BUG-101_before_2 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-101/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | In the clock of such an edge `w_edge_accept && !w_edge_noop` is true, so the first branch of the if / else-if chain is taken. These two branches only update `reg_len1` or `reg_len2` and `reg_synced`; the `else if (w_tick)` body (advance of `reg_t`, sample, wrap) and the `reg_div` increment are not executed, so `reg_t` and `reg_div` hold for one CAN clock. With SEG1 lengthening, the sample point moves by sjw x m + 1 clocks (for m = 1, SJW + 1 tq). With SEG2 shortening, the next cell start comes only sjw x m - 1 clocks earlier (worked trace m = 1, len1 = 8, len2 = 3, SJW = 1, edge at t = 9: the next t = 0 comes after 3 clocks, the same as without the correction). If the edge clock is the tick where `reg_t == reg_len1`, the sample is not taken on that clock. FACT for the code structure and for the model (`can_bit_timing_model.py` advances in these cases); the clock numbers are my derivation and were not simulated. |
| Expected | HDS 10.6.4 and the model: lengthen PHASE_SEG1 or shorten PHASE_SEG2 by SJW time quanta and continue counting on the same clock (REQ-BTL-003); the oscillator-tolerance calculation of REQ-BTL-009 assumes exactly SJW. |
| Root-cause analysis | `m_canfd_btl.sv:359-436` (branch order); the affected branches are `m_canfd_btl.sv:379-382` (SEG1 lengthen) and `m_canfd_btl.sv:395-398` (SEG2 shorten).. Trigger: any accepted non-restart soft resynchronization in nominal or data phase of a receiver or a transmitter in the nominal phase: a recessive-to-dominant edge in SEG1 with phase error greater than SJW (lengthen) or in SEG2 with error greater than SJW (shorten). Any SJW and any brp are affected; the edge may also coincide with the sample tick. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-101_before_1, BUG-101_before_2; after BUG-101_after_1, BUG-101_after_2, BUG-101_after_nb1, BUG-101_after_nb2, BUG-101_after_nb3 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-101/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | let the tick processing run on non-restart soft syncs: compute the edge action as separate variables (new len1 / len2 / `reg_synced`) and execute the `w_tick` body, the `reg_div` update and the wrap check in every clock; only the restart branches (hard sync, SEG1 with t <= SJW, SEG2 with error <= SJW) keep overriding `reg_t` and `reg_div`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_btl.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-101/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-102 Bus-off recovery is not treated as bus integration by the BTL

| Field | Value |
|---|---|
| ID | BUG-102 |
| Title | Bus-off recovery is not treated as bus integration by the BTL |
| Review ID | PB-02 (vlsit_impl_2026-12-21.md, local PB-A-02), severity Medium, confidence `INFERENCE` |
| Testcase | `tb_sys_boff` extended with `efbi` = 1 and a 1-tq dominant glitch during recovery, plus a case with the bus traffic offset by half a bit at the start of recovery; assert `bus_integrating` high in BUS_OFF with INIT = 0. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-102_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-102/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | `o_bus_integrating = (state == INTEG)` only and `o_hard_sync_en` is INTEG, IDLE, INTERM with count != 0, or SUSP; BUS_OFF is in neither. In `m_canfd_btl.sv:272-279` the filtered edge needs `i_bus_integrating`, and the hard sync needs `i_hard_sync_en`; in BUS_OFF the raw edge is taken (no `efbi` filter) and it is only a soft resync, so the bit phase is not aligned to the traffic during the 128 x 11 recessive count. FACT for the signal definitions, INFERENCE for the effect (not simulated). |
| Expected | REQ-BTL-004 (filter applies during bus integration and bus-off recovery), REQ-BTL-010 (hard-synchronize on eligible edges while integrating), HDS interface table 14.2 line 2831: `i_bus_integrating` is "bus integration or bus-off recovery", DEC-129. |
| Root-cause analysis | `m_canfd_bsp.sv:773-778` (`o_bus_integrating`, `o_hard_sync_en`); also `m_canfd_bsp.sv:546` (`w_bo_recover`).. Trigger: a node in bus-off with recovery started (state `ENUM_ST_BUS_OFF`, INIT cleared) while the bus carries traffic; strongest with `efbi` = 1 and a short dominant pulse on the bus. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-102_before_1; after BUG-102_after_1, BUG-102_after_nb1, BUG-102_after_nb2, BUG-102_after_nb3 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-102/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | in `m_canfd_bsp.sv:773-778` add `/ w_bo_recover` (or `(state == ENUM_ST_BUS_OFF) & ~i_cfd_ctrl_init`) to `o_bus_integrating` and to `o_hard_sync_en`, and check that the idle counter keeps being cleared by `i_sync_edge` in BUS_OFF (`m_canfd_bsp.sv:1772`). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-102/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-103 Rx timestamp is not captured for a frame received after a lost arbitration

| Field | Value |
|---|---|
| ID | BUG-103 |
| Title | Rx timestamp is not captured for a frame received after a lost arbitration |
| Review ID | PB-03 (vlsit_impl_2026-12-21.md, local PB-A-03), severity High, confidence `INFERENCE` |
| Testcase | system test with two nodes that start simultaneously, the DUT losing, with ts_sel = 1; compare `rx.timestamp` with the Tx stamp of the same SOF (add this case to TEST-020/091); an assertion that `reg_rx_timestamp` equals the SOF stamp at `w_rx_store_end` for every frame. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-103_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-103/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | at `w_tx_start` the SOF stamp goes to `reg_tx_timestamp` only (`w_tx_sof_sample`), and `w_rx_sof_start` is false later because the state is already SOF. With `w_tx_join`, `w_rx_sof_start` is true and `reg_rx_timestamp <= i_rx_timestamp_can` (1436) loads the TS module's held value, since `o_rx_sof_sample` is masked by `~w_tx_join`, so the TS output is the old register and not the live counter. At `w_arb_loss` (1502-1506) only `reg_tx_role` and `reg_rx_store_en` change. At `w_rx_store_end` with `reg_tx_role = 0` the value `reg_rx_timestamp` is stored in the frame word (758). INFERENCE: the Rx element of that frame carries the timestamp of the previous received frame (or 0 after reset). |
| Expected | REQ-TS-002 / DEC-068: the counter is captured at the SOF sample point for received frames and stored in the Rx element. |
| Root-cause analysis | `m_canfd_bsp.sv:1502-1506` (arbitration loss), `m_canfd_bsp.sv:1436` and `m_canfd_bsp.sv:1547` (the only loads of `reg_rx_timestamp`), `m_canfd_bsp.sv:822` (`o_rx_sof_sample` excludes own start and join); `m_canfd_ts.sv:82`.. Trigger: the node starts a transmission (`w_tx_start` at the transmit point, or `w_tx_join` on another node's SOF), loses arbitration, and receives the winning frame. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-103_before_1; after BUG-103_after_1, BUG-103_after_nb1, BUG-103_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-103/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | at `w_arb_loss` (and in the `w_tx_join` path) load `reg_rx_timestamp <= i_tx_timestamp_can`, or drive the TS module's Rx capture with `w_rx_sof_start / w_tx_start / w_tx_join`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-103/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-104 Stale reg_err_del_count shortens an overload delimiter

| Field | Value |
|---|---|
| ID | BUG-104 |
| Title | Stale reg_err_del_count shortens an overload delimiter |
| Review ID | PB-04 (vlsit_impl_2026-12-21.md, local PB-B-01), severity High, confidence FACT |
| Testcase | directed test (BFM or bus injector): force an error frame, then force a dominant bit in intermission bit 1 after the error delimiter; count recessive bits after the overload flag and expect 8 before intermission starts; formal/SVA: `ERR_DEL entered from OVL /-> reg_err_del_count == 0` and 'overload delimiter length == 8 recessive'. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-104_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-104/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | at the end of the first delimiter reg_err_del_count==7 and is not changed (only incremented below 7). INTERM -> OVL does not touch it; the six overload flag bits are sent; in ERR_DEL the first sample finds count==7: if recessive, w_err_del_done is true and the FSM goes to INTERM after ONE recessive bit; if dominant (another node's flag still running) `i_sample && count==7 && !wire` starts yet another overload at once (bsp:1228). Only a frame start (1582), w_err_detect (1590) or a dominant ERR_DEL sample (1702) clears the count. |
| Expected | REQ-FUNC-014 and REQ-FUNC-018: an overload delimiter completes only after eight consecutive recessive samples; a dominant sample at the last bit starts a new overload one bit later (HDS 10.8, ISO 11898-1:2024 6.6.7). |
| Root-cause analysis | `m_canfd_bsp.sv:1681-1706` (second casez, arm `3'b01?` at 1691-1693 does not clear reg_err_del_count); read at `m_canfd_bsp.sv:984-986,1228`. Trigger: any frame ends with an error frame or overload frame (ERR_DEL completes, reg_err_del_count stays 7), then a dominant bit appears in intermission bit 1 or 2 (reactive overload) or ovl_en with a full Rx FIFO requests an LLC overload in intermission bit 1; or a second overload follows a first one. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-104_before_1; after BUG-104_after_1, BUG-104_after_nb1, BUG-104_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-104/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | clear the counter whenever a flag state completes: in the `3'b01?` arm of the second casez (bsp:1691-1693) add `reg_err_del_count <= 4'd0;` (also safe for the error-flag path, where it is already 0). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-104/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-105 Stale reg_interm_count after INTERM -> OVL shortens the following intermission

| Field | Value |
|---|---|
| ID | BUG-105 |
| Title | Stale reg_interm_count after INTERM -> OVL shortens the following intermission |
| Review ID | PB-05 (vlsit_impl_2026-12-21.md, local PB-B-02), severity High, confidence FACT |
| Testcase | directed test with a dominant injection in intermission bit 1 (and bit 2) then measure recessive bits between the overload delimiter and the next SOF (expect 3); SVA: `(state==INTERM && $past(state)==ERR_DEL) /-> reg_interm_count == 0`. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-105_before_1, BUG-105_before_2 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-105/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | at the sample of intermission bit 1 (count 0) or 2 (count 1) w_frame_step is true and the 3'b001 arm executes `reg_interm_count <= count + 1` while the FSM goes to OVL; nothing resets the counter in OVL/ERR_DEL, so the intermission after the overload starts at count 1 or 2 and ends after 2 or 1 recessive bits (exit at count==2); hard sync is enabled in its first bit (count != 0), a dominant sample at count 2 is taken as SOF (bit 1 of the new intermission), and the second LLC overload (needs count==0, bsp:1204) can never happen. |
| Expected | ISO 11898-1:2024 6.6.7 / REQ-FUNC-018: intermission is three bits; a dominant bit in intermission bit 1 or 2 is an overload condition; two LLC overloads allowed; hard sync not allowed in the first intermission bit (HDS 10.6). |
| Root-cause analysis | `m_canfd_bsp.sv:1650-1655` (INTERM branch increments in the same cycle as the exit to OVL); cleared only at `m_canfd_bsp.sv:1580` (frame start); used at `m_canfd_bsp.sv:611,778,1202-1205`. Trigger: dominant bit in intermission bit 1 or 2, or an LLC overload request (ovl_en, rx_frame_full, first intermission bit); then the overload frame completes and the FSM re-enters INTERM. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-105_before_1, BUG-105_before_2; after BUG-105_after_1, BUG-105_after_2, BUG-105_after_nb1, BUG-105_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-105/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | clear reg_interm_count to 0 whenever the FSM is not in INTERM, for example add `reg_interm_count <= 4'd0;` to the ENUM_ST_ERR_FLAG / ENUM_ST_OVL arm of the 3'b001 case (bsp:1662-1672) or, safer, clear it on `w_fsm_bsp_nxt_state == OVL`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-105/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-106 SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD)

| Field | Value |
|---|---|
| ID | BUG-106 |
| Title | SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD) |
| Review ID | PB-06 (vlsit_impl_2026-12-21.md, local PB-B-03), severity High, confidence FACT |
| Testcase | directed test: node A sends ISO FD frame, two other nodes acknowledge one bit apart so ACK slot and delimiter are dominant; the next frame starts at the first idle bit; check the DUT receives it. SVA: `state==IDLE && !sample_val && sample && count<11 /-> ##1 state==ID_A` (should fail at present). |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-106_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-106/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | reg_idle_count restarts at every dominant sample, including the dominant ACK-delimiter position: count after the ACK delimiter = 0, after 7 EOF bits 7, after 3 intermission bits 10. In IDLE the SOF term needs count >= 11, so the dominant SOF sample is not a w_rx_sof_start (FSM stays IDLE, receive registers/stuffer not initialised, no ACK, no join), and the count restarts at 0; the node ignores that frame until it sees 11 recessive bits after it. w_tx_start only needs count >= 3, so a node with a pending frame still starts normally. |
| Expected | REQ-FUNC-001/022: a dominant bit in the first bit after intermission is a SOF (bus idle starts after the intermission, ISO 11898-1:2024 6.6.7.3, 6.6.8). |
| Root-cause analysis | `m_canfd_bsp.sv:607-612` (IDLE term `reg_idle_count >= LPARA_IDLE_BITS`); counter at `m_canfd_bsp.sv:1749-1764`; same threshold in `m_canfd_bsp.sv:613-615`. Trigger: ISO FD frame whose ACK phase has two dominant bits (ACK slot and ACK-delimiter position, accepted by REQ-FUNC-013), followed by a frame whose SOF is in the first bit after the intermission (the normal back-to-back case). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-106_before_1; after BUG-106_after_1, BUG-106_after_nb1, BUG-106_after_nb2, BUG-106_after_nb3 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-106/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | use the same short threshold as w_tx_start for the IDLE SOF and for w_rx_sof_pre, e.g. `reg_idle_count >= 4'(LPARA_INTERM_BITS)`, or make the dominant ACK-delimiter position not clear the count; check INTEG and bus-off recovery paths that rely on the 11 count (they use their own comparisons at bsp:1006-1007, 1772-1774). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-106/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-107 Acknowledged remote frame gives no rx_success when PARA_CANFD_RTR_EN=0

| Field | Value |
|---|---|
| ID | BUG-107 |
| Title | Acknowledged remote frame gives no rx_success when PARA_CANFD_RTR_EN=0 |
| Review ID | PB-07 (vlsit_impl_2026-12-21.md, local PB-B-04), severity Medium, confidence FACT |
| Testcase | CFG-MIN style test: raise REC with errors, then send remote frames with another node and read cfd_ec / REC; expect decrement. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-107_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-107/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | the node ACKs the frame (ACK rule has no RTR_EN term) and processes it to the end of EOF without error, but w_rx_end_good is 0, so reg_evt_rx_success is not pulsed and EML never decrements REC for it. |
| Expected | ISO 11898-1:2024 8.1.4: every successful reception decrements REC; REQ-FUNC-002 only asks that the frame is not stored. |
| Root-cause analysis | `m_canfd_bsp.sv:993-994` (w_rx_end_good), `m_canfd_bsp.sv:1980-1983`; consumer `m_canfd_eml.sv:141`. Trigger: PARA_CANFD_RTR_EN=0 build; a Classic remote frame is on the bus; the node is error passive (REC >= 128) or REC > 0. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-107_before_1; after BUG-107_after_1, BUG-107_after_nb1, BUG-107_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-107/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | split the event: `reg_evt_rx_success <= w_tx_end_good & ~tx_role & rx_store_en` (valid reception, independent of RTR_EN) and keep the RTR_EN term only on reg_rx_frame_valid_can. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-107/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-108 Stale reg_err_passive masks the bit error of an overload flag

| Field | Value |
|---|---|
| ID | BUG-108 |
| Title | Stale reg_err_passive masks the bit error of an overload flag |
| Review ID | PB-08 (vlsit_impl_2026-12-21.md, local PB-B-05), severity Low, confidence FACT |
| Testcase | assertion `OVL && sample && wire_recessive /-> evt_*_bit_err_flag` with reg_err_passive forced 1. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-108_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-108/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | for state OVL the term `~reg_err_passive` is 0, so w_flag_bit_err is false and no bit-error-in-flag event (evt_tx/rx_bit_err_flag, +8) is produced, although an overload flag is always dominant. |
| Expected | ISO 11898-1:2024 8.1.4 (bit error while sending an active flag, including an overload flag, increments the counter by 8). |
| Root-cause analysis | `m_canfd_bsp.sv:913-916` w_flag_bit_err (`~reg_err_passive` also for state OVL); reg_err_passive written only at `m_canfd_bsp.sv:1516-1521`. Trigger: node error passive; an error frame with a passive flag was sent (reg_err_passive=1); later an overload frame is sent; a recessive bit is read while the node sends an overload flag bit (bus fault or clock mismatch). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-108_before_1; after BUG-108_after_1, BUG-108_after_nb1, BUG-108_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-108/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | make the term `~((state==ERR_FLAG) & reg_err_passive)` as already done for w_flag_done (bsp:980). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-108/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-109 Classic frame sent with DLC code 9..15 when an FD-flagged element is sent with FD disabled

| Field | Value |
|---|---|
| ID | BUG-109 |
| Title | Classic frame sent with DLC code 9..15 when an FD-flagged element is sent with FD disabled |
| Review ID | PB-10 (vlsit_impl_2026-12-21.md, local PB-B-07), severity Low, confidence FACT |
| Testcase | directed test with such an element; check the DLC bits on the wire. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-109_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-109/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | reg_tx_fd is 0 so the frame is Classic, but w_tx_dlc_cfg keeps the FD DLC code (the Classic clamp needs header1[5]==0), so the DLC field carries 9..15; the data length is corrected to 8 bytes by the rx path (bsp:1470-1471) so the frame is parsable. |
| Expected | REQ-FUNC-001: CC transmission shall use a DLC code no greater than 8. |
| Root-cause analysis | `m_canfd_bsp.sv:513-529` (clamps keyed to raw `w_tx_header1[5]`), `m_canfd_bsp.sv:1385-1389`; `m_canfd_txh.sv:769-771`. Trigger: Tx element with FDF=1 and DLC 9..15 while fdoe=0 (or PARA_CANFD_FD_EN=0). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-109_before_1; after BUG-109_after_1, BUG-109_after_nb1, BUG-109_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-109/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | key the Classic clamp to the effective format: use `w_eff_fd = w_tx_header1[5] & (PARA_CANFD_FD_EN==1) & i_cfd_ctrl_fdoe & ~w_tx_header0[29]` instead of w_tx_header1[5] in p_com_tx_len. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-109/fix_plan.md`. Note: the plan said option A was "the same rule as FDF=0 elements"; the RTL actually keeps DLC 9..15 (8 bytes) for FDF=0 elements (legal ISO). Option A was implemented as approved only for FDF=1 elements sent with FD off. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-110 Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error interrupt

| Field | Value |
|---|---|
| ID | BUG-110 |
| Title | Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error interrupt |
| Review ID | PB-11 (vlsit_impl_2026-12-21.md, local PB-C-01), severity High, confidence FACT |
| Testcase | directed test in which only the receiver sees a corrupted CRC bit (force `i_sample_val` or `i_can_rx` of one node): expect cfd_lec = 6 (CRC) and per_arb (CC) or per_arb/per_dat (FD); or an SVA `w_crc_flag_start /-> ##1 reg_err_start`. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-110_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-110/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | reg_crc_bad is set, the ACK is withheld and the error flag starts (ACK_DEL for CC, CRC_WAIT for FD), reg_evt_rx_err pulses (REC+1). Because w_crc_flag_start is mutually exclusive with w_err_detect (`~w_err_detect` in its definition), the capture `if (w_err_first // w_del_form_err)` at 1902 is never true, so reg_err_start stays 0, reg_err_code keeps its old value, o_evt_err_arb/o_evt_err_dat never pulse and cfd_lec/cfd_dlec do not change. The default branch 3'b110 of the code selector at 1905-1912 is unreachable. |
| Expected | REQ-ERR-004 and the HDS interrupt table: the protocol-error flag and the last error code are written for a CRC error too; 10.8.4 "the first error of a frame sets the error flag and the last error code". |
| Root-cause analysis | `m_canfd_bsp.sv:1902` (capture condition), `m_canfd_bsp.sv:951-954` (CRC flag start), `m_canfd_bsp.sv:1956-1957`. Trigger: any Classical CAN or ISO FD frame whose CRC (or ISO stuff count) mismatches at a receiver, with no other error in the frame (for example a bit flipped on the receiver input only). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-110_before_1; after BUG-110_after_1, BUG-110_after_nb1, BUG-110_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-110/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | in the capture block add the CRC start as a first-error source, for example `if (w_err_first // w_del_form_err // (w_crc_flag_start && !reg_err_seen))` with `reg_err_code <= 3'b110` when w_crc_flag_start, set reg_err_seen, and take the phase from the frame (an FD frame with BRS carries its CRC in the data phase; the flag itself starts after the return to nominal timing, so i_data_phase is 0 there). The designer decides the phase of an FD CRC error. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-110/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-111 Counter mirror (SM-06) lacks the restricted-operation hold and raises a false safety fault

| Field | Value |
|---|---|
| ID | BUG-111 |
| Title | Counter mirror (SM-06) lacks the restricted-operation hold and raises a false safety fault |
| Review ID | PB-12 (vlsit_impl_2026-12-21.md, local PB-C-02), severity High, confidence FACT |
| Testcase | directed test with SAF_CNT_EN=1, rest=1, one corrupted frame: o_saf_fault must stay 0; or a concurrent assertion `(reg_tec_mirror == reg_tec) && (reg_rec_mirror == reg_rec)`. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-111_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-111/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | the main counters hold (`m_canfd_eml.sv:167-169`) but the mirror counts: after the first error REC mirror = 1, main = 0; o_saf_fault = (mirror != main) is high at once and stays high until enough successful receptions realign them. The BSP produces rx_err and rx_success events in restricted operation (`m_canfd_bsp.sv:1921-1922`, `1980-1983`) because it does not gate them. |
| Expected | the mirror equals the primary counters in every mode (HDS 10.8.3: "compared with the primary counters every cycle"). |
| Root-cause analysis | `m_canfd_eml.sv:304-315`. Trigger: PARA_CANFD_SAF_CNT_EN=1, cfd_ctrl.rest=1 (restricted operation), the node receives a frame with an error (or a frame that decrements a non-zero REC). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-111_before_1; after BUG-111_after_1, BUG-111_after_nb1 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-111/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | add `else if (i_cfd_ctrl_rest) begin reg_tec_mirror <= reg_tec_mirror; reg_rec_mirror <= reg_rec_mirror; end` before the `else` in p_ff_safety_mirror (same order as the main counters). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_eml.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-111/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-112 Error-counter mirror lacks the restricted-operation hold of the primary counters

| Field | Value |
|---|---|
| ID | BUG-112 |
| Title | Error-counter mirror lacks the restricted-operation hold of the primary counters |
| Review ID | PB-39 (vlsit_impl_2026-12-21.md, local PB-F-03), severity Medium, confidence INFERENCE |
| Testcase | Directed test with CNT built and cnt_chk_en = 1, restricted mode set, an error frame injected from the bus; look at o_saf_fault of u_eml. Compare the conditions of both blocks for any other branch. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-112_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-112/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | FACT for the code difference: the primary p_ff_cnt has an `else if (i_cfd_ctrl_rest)` branch that holds TEC and REC, the mirror does not. INFERENCE for the occurrence: in the bsp the error events still set reg_evt_rx_err and similar flags while rest is 1 (only the next state is forced to INTEG by w_rest_exc), so the mirror counts and the primary does not. |
| Expected | REQ-SAFE-007: the mirror shall equal the primary state; a difference means a fault only. |
| Root-cause analysis | `m_canfd_eml.sv:304-314` (primary hold at `m_canfd_eml.sv:167`). Trigger: CNT built, cnt_chk_en = 1, cfd_ctrl restricted mode (i_cfd_ctrl_rest = 1) and a bus error event. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-112_before_1; after BUG-112_after_1, BUG-112_after_nb1 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-112/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | Add the same restricted-mode hold (and any other condition of the primary update) to the mirror, keeping it as an independent copy of the logic. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_eml.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-112/fix_plan.md`. Fixed by the same change as BUG-111. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-113 cfd_sts.rbrs and cfd_sts.resi read the wrong signals

| Field | Value |
|---|---|
| ID | BUG-113 |
| Title | cfd_sts.rbrs and cfd_sts.resi read the wrong signals |
| Review ID | PB-13 (vlsit_impl_2026-12-21.md, local PB-C-03), severity Medium, confidence FACT |
| Testcase | directed test: receive an FD frame with BRS=1, ESI=1 and read cfd_sts.rbrs/resi after the frame. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-113_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-113/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | o_sts_rbrs = i_data_phase, the live bit-rate phase of the BTL, which is 0 whenever the bus is not in a data phase (in particular after the frame); o_sts_resi = reg_rx_res, the reserved `res` bit, which is dominant in every legal FD frame. The latched values reg_rx_frame_brs and reg_rx_frame_esi (set at `m_canfd_bsp.sv:1538-1542`) are not used. |
| Expected | REQ-ERR-004: flags of a received BRS frame and ESI readable; FD-10 "last-frame format snapshot" (M_CAN PSR.RBRS/RESI). |
| Root-cause analysis | `m_canfd_bsp.sv:801-802`. Trigger: software reads cfd_sts after an FD frame with BRS and/or ESI set. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-113_before_1; after BUG-113_after_1, BUG-113_after_nb1, BUG-113_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-113/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | `o_sts_rbrs = reg_rx_frame_brs; o_sts_resi = reg_rx_frame_esi;` (the same pair that feeds the Rx element). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-113/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-114 Dominant bit after an overload flag adds REC+8 (rule 2 applies to the error flag)

| Field | Value |
|---|---|
| ID | BUG-114 |
| Title | Dominant bit after an overload flag adds REC+8 (rule 2 applies to the error flag) |
| Review ID | PB-14 (vlsit_impl_2026-12-21.md, local PB-C-04), severity Medium, confidence INFERENCE |
| Testcase | directed test: two nodes, one requests an overload (ovl_en with a full Rx FIFO) so that the other starts its overload flag one bit later; REC must not change on the first node. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-114_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-114/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | ENUM_ST_OVL and ENUM_ST_ERR_FLAG share the delimiter state ERR_DEL; leaving OVL clears reg_err_del_first_seen (`1691-1693`), so the first ERR_DEL sample being dominant sets reg_evt_rx_dom_after_flag and REC += 8 exactly as after an error flag. |
| Expected | HDS 10.8.3 rule 2: "A receiver reads a dominant bit as the first bit after sending an error flag" (REF-007 8.1.4); the overload flag is not named. |
| Root-cause analysis | `m_canfd_bsp.sv:2008-2011`, `m_canfd_bsp.sv:1691-1693`. Trigger: a receiver sends an overload flag (reactive or requested, `ENUM_ST_OVL`) and the next bit is still dominant (another node's overload flag started one bit later, or a dominant first delimiter bit). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-114_before_1; after BUG-114_after_1, BUG-114_after_nb1, BUG-114_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-114/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | qualify `reg_evt_rx_dom_after_flag` with a flag recording that the preceding flag was an error flag (for example `reg_flag_is_err` set when entering ERR_FLAG and cleared when entering OVL). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-114/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-115 Overload-flag bit errors are not counted when the previous error flag was passive

| Field | Value |
|---|---|
| ID | BUG-115 |
| Title | Overload-flag bit errors are not counted when the previous error flag was passive |
| Review ID | PB-15 (vlsit_impl_2026-12-21.md, local PB-C-05), severity Low, confidence FACT |
| Testcase | directed test: make the node error passive, send an overload flag, force the bus recessive during it, compare counters. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-115_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-115/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | w_flag_bit_err requires `~reg_err_passive` for both ERR_FLAG and OVL, but reg_err_passive is written only at error detection and CRC flag start; an overload flag is always six dominant bits (`w_tx_logic_bit` = 0 in OVL, `m_canfd_bsp.sv:735`) whatever the old value of the register, so the bit-error check is skipped. |
| Expected | rule 4/5: a bit error while sending an active error flag or an overload flag adds 8 (overload flags are never passive). |
| Root-cause analysis | `m_canfd_bsp.sv:913-916`, `m_canfd_bsp.sv:1515-1521`. Trigger: the last error of the node was handled with a passive flag (`reg_err_passive`=1), and later an overload flag is sent and a recessive bus level is read during it. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-115_before_1; after BUG-115_after_1, BUG-115_after_nb1 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-115/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | `w_flag_bit_err = i_sample & ((state==ERR_FLAG & ~reg_err_passive) / state==OVL) & w_rx_wire_bit;` |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-115/fix_plan.md`. Fixed by the same change as BUG-108. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-116 Pending passive-ACK decision survives an INIT and later adds TEC+8 to an unrelated error

| Field | Value |
|---|---|
| ID | BUG-116 |
| Title | Pending passive-ACK decision survives an INIT and later adds TEC+8 to an unrelated error |
| Review ID | PB-16 (vlsit_impl_2026-12-21.md, local PB-C-06), severity Low, confidence FACT |
| Testcase | directed test: passive transmitter ACK error, set INIT during the flag, clear INIT, create one receive error: TEC must not move. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-116_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-116/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | pending is cleared only at `reg_tx_passive_ack_pending && i_sample && ERR_FLAG && w_flag_done` (1934-1940); INIT forces the state to INTEG (`1241-1242`) without clearing it. At the next flag completion, even of a receiver error, the branch fires and pulses reg_evt_tx_err_count when a dominant bit was seen or is read at that sample (active flag: dominant). |
| Expected | exception 1 relates to one transmit error; a later error must not add TEC+8 for it. |
| Root-cause analysis | `m_canfd_bsp.sv:1926-1945`. Trigger: an error-passive transmitter gets an ACK error (reg_tx_passive_ack_pending=1) and INIT is set (or the CDC readiness drops) before its passive flag completes; later an error flag of any role completes. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-116_before_1; after BUG-116_after_1, BUG-116_after_nb1, BUG-116_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-116/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | clear reg_tx_passive_ack_pending/dom_seen when w_init_abandon, `i_cfd_ctrl_init`, `~i_cdc_ready_can` or when the state leaves ERR_FLAG without flag_done. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-116/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-117 A rejected timing tuple blocks only the transmit start; the node still receives, acknowledges and signals errors

| Field | Value |
|---|---|
| ID | BUG-117 |
| Title | A rejected timing tuple blocks only the transmit start; the node still receives, acknowledges and signals errors |
| Review ID | PB-20 (vlsit_impl_2026-12-21.md, local PB-C-10), severity Medium, confidence FACT |
| Testcase | TEST-084 extended: program the nominal total of 5 TQ, clear INIT, observe `o_can_tx` and cfd_sts.cfg_fix while another node sends. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-117_before_1, BUG-117_before_2 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-117/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | reg_timing_cfg_valid=0 and reg_cfg_fix_event=1 are computed during INIT only. After INIT is released, i_timing_cfg_valid is used only in w_tx_start, w_tx_join and o_sts_init_ack; the BTL runs with the clamped lengths loaded at the check, the BSP leaves INTEG, receives frames, acknowledges them and sends error flags with that rejected timing. reg_cfg_fix_event falls to 0 on the first clock without cfg_check, so cfd_sts.cfg_fix reads 0 while init_ack stays 1. |
| Expected | REQ-ERR-005: an illegal tuple keeps INIT asserted and cfg_fix set until software corrects it. |
| Root-cause analysis | `m_canfd_bsp.sv:586`, `m_canfd_bsp.sv:602`, `m_canfd_bsp.sv:797`, `m_canfd_btl.sv:328-330`. Trigger: software leaves INIT with a timing tuple that violates REQ-BTL (for example total below 8 TQ, data prescaler different from the nominal one). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-117_before_1, BUG-117_before_2; after BUG-117_after_1, BUG-117_after_nb1, BUG-117_after_nb2, BUG-117_after_nb3 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-117/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | add `i_timing_cfg_valid` to the integration/idle gates (hold the BSP in INTEG and `w_tx_logic_bit` recessive while it is 0) and keep reg_cfg_fix_event set while reg_timing_cfg_valid=0. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-117/fix_plan.md`. The cfg_fix hold (cfg_fix stays set until a legal tuple) is option B: CSR/wprot, batch B4 - awaiting B4. The BTL check of tb_btl_b1 was changed from "cfg_fix held" (option A) to the option-B contract (a cfg_fix pulse at the check and valid = 0); run BUG-117_before_2 used the old oracle and is kept only as history. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-118 A silent node (sleep, wake pending, restart) counts REC+8 per bit of its suppressed error flag

| Field | Value |
|---|---|
| ID | BUG-118 |
| Title | A silent node (sleep, wake pending, restart) counts REC+8 per bit of its suppressed error flag |
| Review ID | PB-21 (vlsit_impl_2026-12-21.md, local PB-C-11), severity Medium, confidence INFERENCE |
| Testcase | directed test: in sleep inject a stuff-error pattern on the bus and read cfd_ecnt after the wake-up (expect REC 1, not 49); an assertion `i_pwr_silent /-> !evt_rx_bit_err_flag`. |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-118_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-118/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | w_err_detect moves the FSM to ERR_FLAG; the logical Tx bit is forced recessive by i_pwr_silent so the pin stays recessive, and w_rx_wire_bit reads the bus. Each of the six flag samples reads recessive, so w_flag_bit_err pulses reg_evt_rx_bit_err_flag (REC+8) six times, plus REC+1 for the error: +49 per error; passive state is reached after three errors. |
| Expected | a node that sends nothing should not treat its own suppressed flag as a bit error (the restricted operation avoids the flag state, `m_canfd_bsp.sv:1245-1248`); HDS 10.15.6 says the counters count "as in a listening node". |
| Root-cause analysis | `m_canfd_bsp.sv:740-742`, `m_canfd_bsp.sv:913-916`, `m_canfd_bsp.sv:1946-1951`. Trigger: the node is in SLEEP, WAKE_PEND or RESTART (i_pwr_silent=1) with an error-active state and the frame engine detects an error (a stuff error of the wake-up pattern, a corrupt frame, a frame it cannot decode) while the bus is recessive during the flag. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-118_before_1; after BUG-118_after_1, BUG-118_after_nb1, BUG-118_after_nb2, BUG-118_after_nb3 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-118/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | gate w_flag_bit_err with `~i_pwr_silent` (and reroute or ignore the read-back for monitoring mode), or extend the restricted-operation exception handling to the silent states. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-118/fix_plan.md`. tb_sys_monitor checks only an increase of REC, so its expectation did not change; the DEC-139 explanation was corrected. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-119 PARA_CANFD_RTR_EN=0 does not block remote-frame transmission

| Field | Value |
|---|---|
| ID | BUG-119 |
| Title | PARA_CANFD_RTR_EN=0 does not block remote-frame transmission |
| Review ID | F-11 (vlsit_impl_2026-12-21.md, local F-B-01), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-119_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-119/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | REQ-FUNC-002 says that with RTR_EN=0 no remote frame shall be transmitted and HDS 1067 says the option 'adds remote frame transmit and receive'. A Tx element with RTR=1 in a CFG-MIN style build is sent as a Classic remote frame. The HDS also does not say what happens to such an element (cancelled, sent as data frame, error), so the intended behaviour is not specified. |
| Expected | REQ-FUNC-002 says that with RTR_EN=0 no remote frame shall be transmitted and HDS 1067 says the option 'adds remote frame transmit and receive'. A Tx element with RTR=1 in a CFG-MIN style build is sent as a Classic remote frame. The HDS also does not say what happens to such an element (cancelled, sent as data frame, error), so the intended behaviour is not specified. |
| Root-cause analysis | `m_canfd_bsp.sv:1384,686,692`; `m_canfd_txh.sv:773-775`; no use of PARA_CANFD_RTR_EN on the Tx path (grep: only bsp:994, rxh:640); HDS REQ-FUNC-002, line 1067. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-119_before_1; after BUG-119_after_1, BUG-119_after_nb1, BUG-119_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-119/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | decide the behaviour in the HDS (suggested: send as a data frame with length from DLC, or report the buffer as failed); implement it by gating reg_tx_rtr / w_tx_header0[29] with `(PARA_CANFD_RTR_EN == 32'd1)` at bsp:1384 and the length zeroing at bsp:524/txh:773. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`, `README.md`; plan `BUG-119/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-120 Non-ISO FD CRC start value is the ISO value

| Field | Value |
|---|---|
| ID | BUG-120 |
| Title | Non-ISO FD CRC start value is the ISO value |
| Review ID | F-12 (vlsit_impl_2026-12-21.md, local F-B-02), severity High, confidence INFERENCE |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | Not reproduced: document-only bug |
| Symptom | FACT: the same CRC17/CRC21 initial values (0x10000, 0x100000) and the same stream (with dynamic stuff bits) are used for non-ISO and ISO frames; the niso bit only changes stuffing (no fixed stuff bits, no SBC). HDS FEAT-003 (line 96) says the formats differ in 'CRC start value and fixed stuff bit count' and SYS-N (line 3939) expects 'CRC initial value 0' for non-ISO. INFERENCE: such a node does not match the HDS non-ISO model nor a Bosch non-ISO node, so the interoperability goal of FEAT-003 is not met; the real Bosch value depends on REF-002, which is not available (HDS ASM-006). |
| Expected | FACT: the same CRC17/CRC21 initial values (0x10000, 0x100000) and the same stream (with dynamic stuff bits) are used for non-ISO and ISO frames; the niso bit only changes stuffing (no fixed stuff bits, no SBC). HDS FEAT-003 (line 96) says the formats differ in 'CRC start value and fixed stuff bit count' and SYS-N (line 3939) expects 'CRC initial value 0' for non-ISO. INFERENCE: such a node does not match the HDS non-ISO model nor a Bosch non-ISO node, so the interoperability goal of FEAT-003 is not met; the real Bosch value depends on REF-002, which is not available (HDS ASM-006). |
| Root-cause analysis | `m_canfd_crc.sv:17-19,59-67`; `m_canfd_bsp.sv:2113-2124` (no niso input); HDS lines 96 and 3939, REQ-FUNC-009, TBD-001. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); document change only (HDS FEAT-003, REQ-FUNC-009, SYS-N, TBD-001; README) |
| Classification | Specification defect |
| Proposed action | Update document: HDS states that non-ISO FD uses the ISO CRC start value as a known limitation until REF-002 is available (engineer decision 2026-12-22). |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`, `README.md`; plan `BUG-120/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-121 Stored Rx BRS flag is masked by cfd_ctrl.brse

| Field | Value |
|---|---|
| ID | BUG-121 |
| Title | Stored Rx BRS flag is masked by cfd_ctrl.brse |
| Review ID | F-16 (vlsit_impl_2026-12-21.md, local F-B-06), severity Medium, confidence INFERENCE |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-121_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-121/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | the receive BRS bit is stored as `w_rx_bit & i_cfd_ctrl_brse`, but the BTL switches to the data phase on the received BRS bit regardless of brse, so with brse=0 a received BRS frame has data-phase timing and the Rx element flag BRS=0. For a transmitter the term is correct (BRS sent = element BRS & brse). The HDS statement for the Rx BRS flag was not found; software that reads the flag would be misled. |
| Expected | the receive BRS bit is stored as `w_rx_bit & i_cfd_ctrl_brse`, but the BTL switches to the data phase on the received BRS bit regardless of brse, so with brse=0 a received BRS frame has data-phase timing and the Rx element flag BRS=0. For a transmitter the term is correct (BRS sent = element BRS & brse). The HDS statement for the Rx BRS flag was not found; software that reads the flag would be misled. |
| Root-cause analysis | `m_canfd_bsp.sv:1466`; `m_canfd_btl.sv:417-418`. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-121_before_1; after BUG-121_after_1, BUG-121_after_nb1, BUG-121_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-121/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | for a receiver (not tx_role) store `w_rx_bit` unmasked. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-121/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-122 dom_stk is raised at the dom_lim-th dominant sample, not above it

| Field | Value |
|---|---|
| ID | BUG-122 |
| Title | dom_stk is raised at the dom_lim-th dominant sample, not above it |
| Review ID | F-28 (vlsit_impl_2026-12-21.md, local F-C-09), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-122_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-122/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | reg_dom_count holds the count before the current sample, `count + 1 >= limit` fires at the limit-th sample; the requirement and the test expect the (limit+1)-th. For the minimum 16 a legal frame (up to 14 consecutive dominant bits) is still safe. |
| Expected | reg_dom_count holds the count before the current sample, `count + 1 >= limit` fires at the limit-th sample; the requirement and the test expect the (limit+1)-th. For the minimum 16 a legal frame (up to 14 consecutive dominant bits) is still safe. |
| Root-cause analysis | `m_canfd_bsp.sv:1802-1805`; REQ-ERR-008 ("exceeds"); HDS 10.8.6; TEST-050 ("only above the limit"). Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-122_before_1; after BUG-122_after_1, BUG-122_after_nb1, BUG-122_after_nb2 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-122/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | use `reg_dom_count >= w_dom_limit` (the counter saturates at 255, which still allows the limit 255). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-122/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-123 SM-06 mirrors only the error counters, not the bit timing

| Field | Value |
|---|---|
| ID | BUG-123 |
| Title | SM-06 mirrors only the error counters, not the bit timing |
| Review ID | F-62 (vlsit_impl_2026-12-21.md, local F-F-05), severity Medium, confidence Spec/RTL mismatch |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-123_before_1, BUG-123_doc_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-123/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | Partial implementation of the requirement text; the HDS table is consistent with the RTL. Bit-timing faults are covered only by SM-15 when DUP is built. |
| Expected | Partial implementation of the requirement text; the HDS table is consistent with the RTL. Bit-timing faults are covered only by SM-15 when DUP is built. |
| Root-cause analysis | REQ-SAFE-007 text says bit-timing and error-counter mirror; `m_canfd_eml.sv:304-318` mirrors TEC/REC only and grep finds no mirror in `m_canfd_btl.sv`; HDS 18.3.6 says "for the error counters".. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-123_before_1, BUG-123_doc_before_1; after BUG-123_doc_after_1, BUG-123_after_nb1 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-123/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | Specification defect (reclassified by the engineer, 2026-12-22) |
| Proposed action | Update document (option A): correct REQ-SAFE-007, the SM-06 row and FM-02 to "error-counter mirror". |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`, `README.md`; plan `BUG-123/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-124 Stale comment in the `m_canfd_btl` header

| Field | Value |
|---|---|
| ID | BUG-124 |
| Title | Stale comment in the `m_canfd_btl` header |
| Review ID | F-10 (vlsit_impl_2026-12-21.md, local F-A-10), severity Low, confidence `FACT` |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | Before-fix runs BUG-124_before_1 (Verilator 5.054, WSL Ubuntu-24.04), see `BUG-124/runs.json`; the 5.020 runs of 2026-12-21 are superseded |
| Symptom | since DEC-104 the BTL exports no minimum time-quantum event to the TDC (REQ-BTL-012); the header comment still names it. |
| Expected | since DEC-104 the BTL exports no minimum time-quantum event to the TDC (REQ-BTL-012); the header comment still names it. |
| Root-cause analysis | `m_canfd_btl.sv:8` ("minimum-tq event" in the module description).. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-124_before_1; after BUG-124_after_1, BUG-124_after_nb1 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-124/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | remove "minimum-tq event" from the comment. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_btl.sv`; plan `BUG-124/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-125 Stale reg_del_dom_count after a form error in the error delimiter makes the rule-6 event one bit early

| Field | Value |
|---|---|
| ID | BUG-125 |
| Title | Stale reg_del_dom_count after a form error in the error delimiter makes the rule-6 event one bit early |
| Review ID | none (found by the similar-bug sweep of BUG-104/BUG-105, fix phase 2026-12-22) |
| Testcase | `b1_bsp_del_dom_stale` (`verification/tests/unit/tb_bsp_b1.sv`, +CASE=del_dom_stale): control case (bus dominant after the first error flag) and failing case (one dominant delimiter bit = form error, then the bus stays dominant after the new flag) |
| Seed | 1 (directed) |
| Reproduction | Run BUG-125_before_1 (WSL Ubuntu-24.04, Verilator 5.054): `FAIL BUG-125 del_dom_stale rule-6 event after 7 dominant delimiter samples (expected 8)`; control `PASS ... after 8` |
| Symptom | The dominant sample that ends the delimiter with a form error (or the 8th-bit dominant that leads to OVL) increments `reg_del_dom_count`; nothing clears it when the FSM leaves ERR_DEL, so the next delimiter raises `evt_rx_dom_seq8`/`evt_tx_dom_seq8` (REC/TEC +8) after 7 instead of 8 dominant bits. |
| Expected | HDS 10.8.3 rule 6 (REF-007 8.1.4): +8 after the 14th consecutive dominant bit from the start of an active flag (8th after a passive flag) and after each further 8. |
| Root-cause analysis | `m_canfd_bsp.sv:2008-2024` (count cleared only by a recessive sample in ERR_DEL, by a completed sequence, and by reset at 1840). Trigger: dominant bit in ERR_DEL that leaves the state (form error at delimiter bits 2..7, or OVL at bit 8) followed by a later delimiter with a dominant run. |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-125_before_1; after BUG-125_after_1, BUG-125_after_nb1 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-125/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | clear `reg_del_dom_count` whenever the FSM is not in ERR_DEL (or when ERR_DEL is entered), in the same block. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`; plan `BUG-125/fix_plan.md`. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-126 Bus monitoring mode counts REC+8 per bit of its internally rerouted error flag

| Field | Value |
|---|---|
| ID | BUG-126 |
| Title | Bus monitoring mode counts REC+8 per bit of its internally rerouted error flag |
| Review ID | none (found by the similar-bug sweep of BUG-118, fix phase 2026-12-22) |
| Testcase | `b1_bsp_mon_flag` (`tb_bsp_b1.sv`, +CASE=mon_flag): `cfd_ctrl.mon` = 1, stuff-error pattern on the bus, recessive bus afterwards |
| Seed | 1 (directed) |
| Reproduction | Run BUG-126_before_1 (WSL Ubuntu-24.04, Verilator 5.054): `FAIL BUG-126 mon_flag bit-error-in-flag events=6 (expected 0)` |
| Symptom | `i_cfd_ctrl_mon` forces the logical Tx bit recessive (bsp:740) but the bit monitor of the flag reads the bus (`w_flag_bit_err`, bsp:913-916); every flag bit is a "bit error while sending an active flag" (REC+8): +49 per error. ISO 11898-1 6.6.20 (quoted in DEC-139) says the dominant bit is rerouted internally so the MAC monitors it, i.e. no bit error. DEC-139 reports REC 0 -> 49 in `tb_sys_monitor.sv` and explains it by "8 for each of six dominant frame bits"; this number is equal to the six flag bit errors of this defect, so the DEC-139 explanation and the SYS-C-18m expectation are suspect. |
| Expected | REQ-FUNC-019, HDS 10.8.1 and DEC-139/ISO 6.6.20: the MAC reads its own rerouted dominant bit; REC + 1 for the error, + 8 only by rules 2 and 6 (dominant bus bits after the flag). |
| Root-cause analysis | `m_canfd_bsp.sv:740-742`, `m_canfd_bsp.sv:913-916`; same cause as BUG-118 (silent node). |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); before BUG-126_before_1; after BUG-126_after_1, BUG-126_after_nb1 (fixed RTL, Verilator 5.054, WSL Ubuntu-24.04); lint-diff PASS (no added warning) in `BUG-126/lint_diff_*.txt`; full unit regression 75/75 (param_elab on Windows); system neighbours 16/16 |
| Classification | RTL defect |
| Proposed action | fix together with BUG-118: in monitor mode treat the read-back of a flag bit the MAC sends as the sent value (`w_rx_wire_bit & w_tx_logic_bit_unforced`), so that `w_flag_bit_err` and rules 2/6 see the internal dominant flag; re-check the expectation of `tb_sys_monitor.sv` (B4/system owner). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Fixed on branch fix/impl-2026-12-21: `rtl/m_canfd_bsp.sv`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; plan `BUG-126/fix_plan.md`. Fixed by the same change as BUG-118. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

## 4. Closing rules

A `Fix RTL` bug is Closed only when its Resolution names the commit and the fail-before / pass-after run IDs of its ledger and `close-check` passes. An `Update document` bug is Closed when the HDS revision is committed.

## Integration note (2026-12-24)

All batches B1 to B6 are integrated and committed together on branch `fix/impl-2026-12-21`. The integrated regression passed: 208 of 208 unit runs and 65 of 65 system runs. Text above that says "awaiting B4", "awaiting regression" or "commit pending" describes the state before the integration. The fixes are commit 43adf50, merged into main by 7c12957. `Fix RTL` bugs were closed after `close-check` passed; `Update document` bugs were closed because the revised document is in that commit.

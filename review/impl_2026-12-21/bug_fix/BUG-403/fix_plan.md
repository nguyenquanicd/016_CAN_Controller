# Fix plan - BUG-403

Review ID PB-19, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced (Verilator 5.054): `pwr_b4_trcvlvl` (CASE 1) FAIL, run ID `BUG-403_before_1`; checker: "o_wake_req = 0 although i_trcv_wake is high during and after the sleep entry", wake_src_trcv = 0, node asleep. |
| Root cause | `rtl/m_canfd_wake.sv:73-74`: `reg_wake_trcv_event <= w_trcv_sync & ~reg_trcv_d` is a rising-edge detector; `rtl/m_canfd_pwr.sv:126-130`: the event is used only while listening (SLEEP_PEND/SLEEP). A wake level that rose in NORMAL (or before reset release) and stays high produces no event while listening -> no o_wake_req, the node sleeps with the transceiver asking for wake-up. No parameter branch. |
| Requirement clauses | REQ-PWR-005: (1) transceiver source `i_trcv_wake` sets o_wake_req and cfd_wksrc.trcv - covered, the defect (level not seen); (2) bus-activity source - not affected (`o_wake_bus_event` is a filtered level/duration event); (3) wake-up frame - not affected; (4) waking frame not stored - out of scope. REQ-PWR-004 "a wake event during the entry shall not be lost" - covered (same fix). REQ-PWR-003 (take the transceiver wake input as source) - covered. |
| Similar-bug sweep | `similar` on edge detectors `x_sync & ~reg_x_d` (similar.txt): wake.sv:74 (this bug); other hits are command/strobe edges (cdc and pwr done pulses) whose sources are pulses by definition - no defect. No new bug. |
| Change | Use the level while listening: in `m_canfd_pwr.sv:128` `w_wake_trcv_ev = (i_wake_trcv_event | i_wake_trcv_level) & w_wake_listen` with a new output `o_wake_trcv_level = w_trcv_sync` of m_canfd_wake (or: wake.sv keeps the edge and adds `| (w_trcv_sync & i_listen_rise)`). Recommended: level OR edge, so a level already high when listening starts wakes at once. |
| Touched signals | `reg_wake_trcv_event`, `o_wake_trcv_event` (wake.sv:73-74), `w_wake_trcv_ev`, `w_wake_listen` (pwr.sv:126-130), top port map. |
| Side effects | A transceiver that keeps its wake pin high for long after wake-up would re-wake the node at the next sleep entry until the pin falls - intended by the HDS (level semantics), but the software must clear the transceiver flag first. Risk low. |
| Behavior choices for the engineer | Level semantics (recommended, HDS 10.15.5 "i_trcv_wake high") vs edge plus "pending" latch. |
| Documents | HDS 10.15.5 (state that the source is level-sensitive while listening); bug report. |
| Stimulus / oracle / coverage | `pwr_b4_trcvlvl` (tb_pwr_b4 CASE 1): trcv_wake high in NORMAL, then sleep_req: expect o_wake_req, wake_src_trcv, no SLEEP. |
| Testcases (<= 5) | 1 `pwr_b4_trcvlvl` fail-before/pass-after; 2 existing wake system test (transceiver edge in SLEEP, regression); 3 `pwr_b4_refuse` (neighbour). |
| Lint configurations | `full`, `min`. |
| Files to change | `rtl/m_canfd_wake.sv`, `rtl/m_canfd_pwr.sv`, `rtl/m_canfd_top.sv` (port map) - all B4. |

## Decision needed

Level semantics (recommended, HDS 10.15.5 "i_trcv_wake high") vs edge plus "pending" latch.


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D3): level semantics: the transceiver wake source is the synchronized level.

# Fix plan - BUG-404

Review ID PB-22, severity Low. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced (Verilator 5.054): `pwr_b4_refuse` (CASE 2) FAIL, run ID `BUG-404_before_1`; checker: "the refused sleep request led to the sleep entry (24 clocks in SLEEP_PEND/SLEEP)" (slp_blk was set). |
| Root cause | `rtl/m_canfd_pwr.sv:132-133` refuses only in the clock where `i_sleep_req & (tt | busy)`, `:164-169` enters SLEEP_PEND when `{sleep_req, tt, busy} == 3'b100` in any later clock, and `:313` `reg_refuse_done <= w_sleep_refuse` sends the done pulse that clears sleep_req in BUS. sleep_req stays 1 in the CAN domain for the round trip (done CAN->BUS, clear, BUS->CAN sync); if the Tx request drains in that window the refused request becomes a sleep entry. No parameter branch. |
| Requirement clauses | REQ-PWR-004: (1) refuse with slp_blk when a Tx request is pending or TT active - covered, the defect (the refusal is not final); (2) finish frame, wait idle, silent sleep, trcv_en low - not affected; (3) wake event during entry not lost - see BUG-403; (4) Tx request reaching the CAN domain during entry - out of scope (unchanged). |
| Similar-bug sweep | `similar` on one-shot command decode `{req, ...} == pattern` in pwr (similar.txt): only the NORMAL decode at :164-169; the wake_ack and trcv commands use done pulses with a level that cannot re-trigger. No new bug. |
| Change | Add a "refused" latch: `reg_sleep_refused` set by `w_sleep_refuse`, cleared when `i_sleep_req` falls; NORMAL enters SLEEP_PEND only when `i_sleep_req & ~reg_sleep_refused & ~tt & ~busy`. +1 flop in m_canfd_pwr. |
| Touched signals | `w_sleep_refuse`, `reg_refuse_done`, `o_sleep_blocked`, NORMAL next-state (pwr:132-133, 164-169, 216-236, 313). |
| Side effects | A software that keeps writing sleep_req = 1 after a refusal must write 0 first (already the HDS sequence: slp_blk tells it to retry). Risk low. |
| Behavior choices for the engineer | Latch until sleep_req falls (recommended) vs compare with the done handshake. |
| Documents | HDS 10.15.3 (a refused request is final; software writes the request again); bug report. |
| Stimulus / oracle / coverage | `pwr_b4_refuse` (tb_pwr_b4 CASE 2): refused request, Tx request drains 2 clocks later, sleep_req held 8 clocks: no SLEEP_PEND/SLEEP, slp_blk = 1. |
| Testcases (<= 5) | 1 `pwr_b4_refuse` fail-before/pass-after; 2 existing sleep entry system test; 3 `pwr_b4_trcvlvl`. |
| Lint configurations | `full`, `min`. |
| Files to change | `rtl/m_canfd_pwr.sv` (B4). |

## Decision needed

Latch until sleep_req falls (recommended) vs compare with the done handshake.


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D4): a refusal latch that `sleep_req` = 0 clears.

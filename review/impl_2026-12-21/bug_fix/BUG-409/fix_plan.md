# Fix plan - BUG-409

Review ID F-26, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced (Verilator 5.054): `pwr_b4_stopack_tx` (CASE 3) FAIL, run ID `BUG-409_before_1`: "o_clk_stop_ack high for 19 clocks with a Tx request pending" (and o_clkc_stop_ack); `pwr_b4_stopack_pn` (CASE 4) FAIL, run ID `BUG-409_before_2`: "o_clkc_stop_ack high for 19 clocks with pn_on = 1". |
| Root cause | `rtl/m_canfd_pwr.sv:298-300`: `reg_clk_stop_ack <= i_clk_stop_req & i_init & ~i_frame_active` has no "no Tx request pending" term, and `reg_clkc_stop_ack` uses `~i_pn_active` (= SLEEP & pn_on, from m_canfd_pn) instead of `pn_on = 0`. With INIT = 1 a Tx request bit can be pending (`w_tx_busy = i_tx_pending | i_tx_req_pending`, :124) and both acks rise; in NORMAL with pn_on = 1 the CAN clock stop is acknowledged. No parameter branch (PN_EN = 0 -> pn_on = 0). |
| Requirement clauses | REQ-PWR-008: (1) o_clk_stop_ack after the CAN stop condition (INIT, no frame, no Tx request pending) crossed and BUS drained - covered: "no Tx request pending" missing (defect), BUS drain is done in top (unchanged); (2) o_clkc_stop_ack needs CAN idle, INIT, wake_bus = 0 and pn_on = 0 - covered: pn_on vs pn_active (defect); (3) acks fall when the request falls - already right. |
| Similar-bug sweep | `similar` `stop_ack <=` (similar.txt): only pwr:298-300 (the cdc carries the level). No new bug. |
| Change | `m_canfd_pwr.sv:298-300`: add `& ~w_tx_busy` to both acks; replace `~i_pn_active` by `~i_pn_on` (new input from top `w_pn_on_can`, top:2201-2208) in the clkc ack. Port map change in `m_canfd_top.sv:2362-2406`. |
| Touched signals | `reg_clk_stop_ack`, `reg_clkc_stop_ack`, `w_tx_busy`, new `i_pn_on` (pwr), `w_pn_on_can` (top). |
| Side effects | With pn_on = 1 the CAN clock can never be stopped (intended by REQ-PWR-008: PN needs the CAN clock). A Tx request pending with INIT = 1 blocks the stop until software cancels it - the HDS sequence. Risk low. |
| Behavior choices for the engineer | pn_on (HDS text, recommended) vs pn_active (current: allow the CAN clock stop in NORMAL with PN configured). |
| Documents | None if pn_on chosen; else REQ-PWR-008 text. Bug report. |
| Stimulus / oracle / coverage | `pwr_b4_stopack_tx` (CASE 3) and `pwr_b4_stopack_pn` (CASE 4) of tb_pwr_b4. |
| Testcases (<= 5) | 1 `pwr_b4_stopack_tx` fail-before/pass-after; 2 `pwr_b4_stopack_pn` fail-before/pass-after; 3 clock-stop system test; 4 `pwr_b4_pnstop`. |
| Lint configurations | `full`, `min`. |
| Files to change | `rtl/m_canfd_pwr.sv`, `rtl/m_canfd_top.sv` (port map) - B4. |

## Decision needed

pn_on (HDS text, recommended) vs pn_active (current: allow the CAN clock stop in NORMAL with PN configured).


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D5): `pn_on` (the HDS text) for `o_clkc_stop_ack`; no acknowledge while a Tx request is pending.

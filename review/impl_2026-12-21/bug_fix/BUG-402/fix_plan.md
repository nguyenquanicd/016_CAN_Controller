# Fix plan - BUG-402

Review ID PB-18, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054 (WSL): `pwr_b4_pnstop` (tb_pwr_b4 CASE 5, seed 1) FAIL, run ID `BUG-402_before_1`; checker: "o_init_set_clk pulsed 1 time(s) in SLEEP with partial networking active". Log fix_B4/logs/unit_before_v54.log and verification/sim/regression_pwr_b4_pnstop_*/run.log. |
| Root cause | `rtl/m_canfd_pwr.sv:155-156`: `w_stop_cond = i_clk_stop_req & i_bus_idle & ~i_frame_active & ~w_tx_busy & ~i_init`, `o_init_set_clk = w_stop_cond & ~reg_stop_cond_d` - no gate on the power state or on partial networking. In SLEEP with pn_on = 1 the SoC may stop only the BUS clock (o_clkc_stop_ack stays low with pn_on, :299-300), but the request still sets INIT through `w_init_set_clk` -> cdc -> safe (`i_init_stp_event_bus`) and INIT stops the frame decoding that the wake-up frame filter needs (`m_canfd_bsp.sv:1241-1242`, `:607-612`). No parameter branch in pwr; with PARA_CANFD_PN_EN = 0 `i_pn_active` is 0 and only the sleep-state part applies. |
| Requirement clauses | REQ-PWR-001: (1) complete pending Tx, wait idle, set INIT, acknowledge - covered (NORMAL path unchanged); (2) INIT writes ignored while requested - not affected. 10.15.4 clock stop / DEC-015, DEC-047, ASM-009: (3) in SLEEP with pn_on the CAN clock keeps running and the frame filter must keep decoding - covered, the defect; REQ-PN-001/003 wake-up frame - consequence (the WUF never matches); REQ-PWR-008 acknowledges - see BUG-409 (out of scope here). |
| Similar-bug sweep | `similar` on `i_clk_stop_req &` and stop flops: `m_canfd_pwr.sv:155` (this bug), `:298-300` (acks, BUG-409); no other producer of an INIT request from the clock-stop request. |
| Change | Gate the INIT request: `o_init_set_clk = w_stop_cond & ~reg_stop_cond_d & ~(w_slp_state & i_pn_active)` where `w_slp_state` = SLEEP_PEND/SLEEP (in m_canfd_pwr). Optionally (decision) gate it for every sleep state, because in SLEEP the silent sleep (DEC-138) already keeps the node off the bus and INIT is then set later by the wake-up restart. |
| Touched signals | `w_stop_cond`, `o_init_set_clk` (pwr:155-156), `w_init_set_clk` (top:2405, cdc `i_init_set_stop_can`). |
| Side effects | INIT is not set by a clock-stop request while asleep with PN; o_clk_stop_ack (BUS only) still needs INIT = 1 (:298) -> with the gate the BUS clock stop is never acknowledged in a PN sleep. That contradicts REQ-PWR-008 ("INIT set") unless the acknowledge rule is changed for the sleep case: behaviour choice. |
| Behavior choices for the engineer | (a) gate only with pn_active and let o_clk_stop_ack accept "SLEEP & pn_active" instead of INIT (recommended, keeps the BUS stop possible); (b) gate in every sleep state; (c) keep INIT and document that PN wake-up needs the BUS clock. |
| Documents | HDS 10.15.4 (clock stop in sleep with PN), REQ-PWR-008 text if (a); bug report. |
| Stimulus / oracle / coverage | `pwr_b4_pnstop` (unit, tb_pwr_b4 CASE 5): SLEEP with pn_on = 1, clk_stop_req: no o_init_set_clk pulse, node stays in SLEEP. |
| Testcases (<= 5) | 1 `pwr_b4_pnstop` fail-before/pass-after; 2 `pwr_b4_stopack_pn`; 3 existing PN wake-up system test (`tb_sys_pn*`); 4 clock-stop system test. |
| Lint configurations | `full`, `min` (PN_EN = 0). |
| Files to change | `rtl/m_canfd_pwr.sv` (B4). |

## Decision needed

(a) gate only with pn_active and let o_clk_stop_ack accept "SLEEP & pn_active" instead of INIT (recommended, keeps the BUS stop possible); (b) gate in every sleep state; (c) keep INIT and document that PN wake-up needs the BUS clock.


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D2): option a: no INIT request when the clock stop comes in a partial-networking sleep; `o_clk_stop_ack` accepts the partial-networking receiver instead of INIT.

# Fix plan - BUG-316

Review ID F-71, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Structural (the defect lies in the write protection and the CDC, not in m_canfd_tt alone): `check_b3_structural.py ecs_numcfg` FAIL, run ID `BUG-316_before_1`: `LPARA_ADDR_CFD_TT_TURN` is in the INIT/CCE-protected address list (`m_canfd_wprot.sv:120-147`) and the CAN copy of the configuration is captured only at an INIT edge (`m_canfd_cdc.sv:362-378`), so ECS (`m_canfd_tt.sv:739-743`) re-applies the NumCfg of the last INIT exit. A system test (write numcfg + ecs at run time, measure the NTU) is planned for phase B. |
| Root cause | `m_canfd_wprot.sv:138-141` (protects cfd_tt_turn) and `m_canfd_cdc.sv:362-378` (snapshot only at INIT edges); TT has no run-time NumCfg input. |
| Requirement clauses | REQ-TT-013 (1) the current master applies a new NumCfg on ecs - broken; (2) sgt + gt_pre atomic - right (CDC-008 handshake, template); debug.json numcfg "changes only with ecs after the configuration" - broken; HDS 10.13.8 "write numcfg, then ecs" - broken; "current time master" - ECS is not limited to `reg_master_st == 1` today: newly found clause; DEC-142 run-time fields `tmark`, `tm_src` - same mechanism (D-316-2). |
| Similar-bug sweep | `similar` `LPARA_ADDR_CFD_TT_|w_cfg_can[...]` (similar.txt): every TT configuration register is INIT-protected and snapshot-only (`cfd_tt_cfg`, `_ref`, `_turn`, `_turd`, `_mtx`, `ttb_per`); `cfd_tt_gpre` is the only run-time payload (handshake). The protection of `tmark`/`tm_src` is to be checked in phase B (DEC-142). |
| Change | Cross-batch (B4 files): (1) wprot: allow writes of `cfd_tt_turn` outside INIT; (2) cdc: carry `numcfg` with the ECS command through a handshake bundle (as `gt_pre` with SGT, `u_canfd_sync_hsk_6`), delivered as `i_numcfg_ecs_can` with one valid pulse; (3) TT (B3): ```systemverilog logic [16:0] reg_num_cfg;                   // NumCfg in use: INIT snapshot, or the ECS bundle if (i_init) reg_num_cfg <= w_num_cfg; if (EXTSYNC && w_ecs_cmd && (reg_master_st == 2'd1)) begin   reg_num_cfg <= {1'b1, i_numcfg_ecs_can}; reg_num_act <= {1'b1, i_numcfg_ecs_can}; reg_ntu_acc <= '0; reg_ecs_clear <= 1'b1; end // w_drift_delta (:452) compares with reg_num_cfg ``` |
| Touched signals | `w_num_cfg` (:367, readers :452/:662/:740), `reg_num_act`, ECS path `i_tt_ecs_cmd_can`/`w_ecs_rise`; wprot address decode; cdc bundle (xref.txt). |
| Side effects | A numcfg write outside INIT has no effect until ECS; ECS on a non-master gives the done pulse without effect. New CDC bundle width. Risk high (three modules, CDC). |
| Behavior choices for the engineer | D-316-1: confirm that ECS acts only on the current time master (REQ-TT-013 "current time master"; today any node). D-316-2: include the run-time fields `tmark`/`tm_src` (DEC-142) in the same change (recommended, same mechanism) or open a separate bug. |
| Documents | HDS 10.13.8, REQ-TT-013, CDC-008 table, software sequence for ECS, workbook/debug.json text of `cfd_tt_turn` (protection note, CSR - B4). Bug report. |
| Stimulus / oracle / coverage | Structural check now; phase B: unit case of m_canfd_tt with `i_numcfg_ecs_can` (NTU period before/after ECS) and a system test (EXTSYNC build). |
| Testcases (<= 5) | 1 structural `ecs_numcfg`; 2 new unit case `tt_b3_ecs`; 3 `tt_extsync`; 4 `wprot_init_hold`; 5 `cdc_cmd_stop`. |
| Lint configurations | `tt_extsync`, `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv` (B3), **`rtl/m_canfd_wprot.sv`, `rtl/m_canfd_cdc.sv`, `rtl/m_canfd_top.sv` (B4 modules - outside batch B3)**, HDS, CSR text (B4), bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-316-1: option A (Recommended).
- D-316-2: option A (Recommended).

## Phase B notes (2026-12-22)

TB change: new CASE 19 (tt_b3_ecs). D-316-2 (run-time tmark / tm_src) is NOT implemented: it would need a new trigger for the crossing and contradicts DEC-142/DEC-182 (they act at the next INIT); this is a new behaviour choice outside the plan and is reported as an open item. Lint: NEW UNUSEDSIGNAL `w_cmd_can[2]` (see BUG-315 note); FIXED UNUSEDSIGNAL bits of `i_rx_frame_can` in m_canfd_tt.

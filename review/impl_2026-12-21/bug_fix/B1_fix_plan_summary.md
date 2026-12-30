# B1 fix plan summary (phase A) - frame engine, bit timing, CRC, error management

| Item | Value |
|---|---|
| Batch | B1: m_canfd_bsp, m_canfd_btl, m_canfd_crc, m_canfd_eml |
| Date | 2026-12-22 |
| Simulator | Verilator 5.054 (WSL Ubuntu-24.04, tools/verilator-5.054); the 5.020 runs of 2026-12-21 are superseded |
| Evidence | `B1_repro_before_regression.log`, `B1_repro_before_caselines.txt`, per bug `runs.json`, `repro_before_*.log`, `fix_plan.md`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` |
| State | Plan only: no RTL or HDS edit, nothing committed |

Counts: 26 bugs (24 from the review + 2 new from the sweep). Reproduced by a directed simulation: 23 (21 of the review + BUG-125, BUG-126). Structural check only (not behavioural): 2 (BUG-123, BUG-124). Document only: 1 (BUG-120). Not reproduced: 0.

## 1. Bugs

| Bug | Review | Sev | Reproduced (run ID) | Root cause | Planned change | Risk | Decision | HDS |
|---|---|---|---|---|---|---|---|---|
| BUG-101 | PB-01 | High | BUG-101_before_1/2 (b1_btl_m1, b1_btl_m2) | btl.sv:359-404 (soft-resync branch excludes the tick body 405-433) | Compute adjusted len1/len2 combinationally and process the tick in the resync clock | Medium (osc tests) | N | 10.6.4, WF-031/032 |
| BUG-102 | PB-02 | Medium | BUG-102_before_1 (b1_bsp_busoff_integ) | bsp.sv:773-779 | OR w_bo_recover into o_bus_integrating and o_hard_sync_en | Low | N | none (revision) |
| BUG-103 | PB-03 | High | BUG-103_before_1 (b1_bsp_ts_arbloss) | bsp.sv:1436/1502-1507 | Copy i_tx_timestamp_can into reg_rx_timestamp at arbitration loss | Low | N | 10.14 |
| BUG-104 | PB-04 | High | BUG-104_before_1 (b1_bsp_ovl_after_err) | bsp.sv:1691-1693 | Clear reg_err_del_count when a flag ends | Low | N | none |
| BUG-105 | PB-05 | High | BUG-105_before_1/2 (interm_after_ovl, ovl_after_err) | bsp.sv:1650-1655 | Clear reg_interm_count when INTERM is left | Low | N | none |
| BUG-106 | PB-06 | High | BUG-106_before_1 (b1_bsp_sof_after_ack2) | bsp.sv:607-613 | Drop the idle-count >= 11 term of the IDLE SOF decode | Low | Y | 10.7.5 |
| BUG-107 | PB-07 | Medium | BUG-107_before_1 (b1_bsp_rtr_rx_rtr0, RTR_EN=0) | bsp.sv:993-994 | Split rx_success (unmasked) from storage (RTR_EN mask) | Low | N | REQ-FUNC-002 |
| BUG-108 | PB-08 | Low | BUG-108_before_1 (b1_bsp_ovl_bit_err) | bsp.sv:913-916 | ~reg_err_passive only for ERR_FLAG, not OVL | Low | N | none |
| BUG-109 | PB-10 | Low | BUG-109_before_1 (b1_bsp_dlc_fd_off) | bsp.sv:513-529 | Clamp DLC/length with the effective FD flag | Low | Y | 10.7.2 |
| BUG-110 | PB-11 | High | BUG-110_before_1 (b1_bsp_rx_crc_lec) | bsp.sv:1902-1913, 951-954 | Capture w_crc_flag_start as code 6 | Medium (system lec expectations) | Y | 10.8.4, lec/dlec |
| BUG-111 | PB-12 | High | BUG-111_before_1 (b1_eml_mirror, SAF_CNT_EN=1) | eml.sv:304-315 | Restricted-operation hold in the mirror | Low | N | 10.8.3 |
| BUG-112 | PB-39 | Medium | BUG-112_before_1 (b1_eml_mirror) | eml.sv:304-315 (same as 111) | same change | Low | N | 10.8.3 |
| BUG-113 | PB-13 | Medium | BUG-113_before_1 (b1_bsp_sts_rbrs_resi) | bsp.sv:801-802 | rbrs/resi from reg_rx_frame_brs/esi | Low | N | cfd_sts table |
| BUG-114 | PB-14 | Medium | BUG-114_before_1 (b1_bsp_ovl_dom_after) | bsp.sv:2008-2017 | New flop reg_del_after_ovl qualifies rule-2/6 events | Low | N | none |
| BUG-115 | PB-15 | Low | BUG-115_before_1 (b1_bsp_ovl_bit_err) | bsp.sv:913-916 (same as 108) | same change | Low | N | none |
| BUG-116 | PB-16 | Low | BUG-116_before_1 (b1_bsp_passive_ack_init) | bsp.sv:1926-1945, 1241 | Clear the passive-ACK pending pair when ERR_FLAG is abandoned | Low | N | none |
| BUG-117 | PB-20 | Medium | BUG-117_before_1/2 (b1_bsp_cfg_invalid, b1_btl_m1) | bsp.sv:586,602,797; btl.sv:326-330 | Hold INTEG and recessive Tx while timing_cfg_valid=0; cfg_fix hold per decision | Low (BSP) / B4 | Y | 10.6.1, cfg_fix |
| BUG-118 | PB-21 | Medium | BUG-118_before_1 (b1_bsp_silent_flag) | bsp.sv:740-742, 913-916 | Gate the flag bit error for silent (and monitor) nodes | Medium (tb_sys_monitor) | Y | 10.15.6, 10.8.3, DEC-139 |
| BUG-119 | F-11 | High | BUG-119_before_1 (b1_bsp_rtr_tx_rtr0, RTR_EN=0) | bsp.sv:1384,686,692,524-528 | Mask the element RTR bit by PARA_CANFD_RTR_EN (send as data frame) | Low | Y | REQ-FUNC-002, README |
| BUG-120 | F-12 | High | document only | HDS 96/176/3939/4559 vs crc.sv:17-19,59-67 | HDS text: ISO start value used for non-ISO, known limitation | none | N | FEAT-003, REQ-FUNC-009, SYS-N, TBD-001 |
| BUG-121 | F-16 | Medium | BUG-121_before_1 (b1_bsp_rx_brs_brse0) | bsp.sv:1466 | Store the received BRS bit unmasked | Low | N | brse text |
| BUG-122 | F-28 | Medium | BUG-122_before_1 (b1_bsp_dom_stk) | bsp.sv:1802-1805 | reg_dom_count >= limit | Low | N | none |
| BUG-123 | F-62 | Medium | structural (check_sm06_bit_timing.py FAIL) | HDS 294/4125/4221 vs eml.sv:298-318 | Correct REQ-SAFE-007 / SM-06 / FM-02 to "error-counter mirror" | none (A) | Y | REQ-SAFE-007, SM-06, FM-02 |
| BUG-124 | F-10 | Low | structural (check_btl_header.py FAIL) | btl.sv:8 | Remove "minimum-tq event" from the comment | none | N | none |
| BUG-125 | new | Low | BUG-125_before_1 (b1_bsp_del_dom_stale; control passes) | bsp.sv:2008-2024 | Clear reg_del_dom_count outside ERR_DEL | Low | Y (confirm) | none |
| BUG-126 | new | Medium | BUG-126_before_1 (b1_bsp_mon_flag) | bsp.sv:740-742, 913-916 | Same change as BUG-118 (mon in the gate) | Medium (tb_sys_monitor) | Y (confirm) | DEC-139, 10.8.3 |

## 2. Decisions needed (Nguyen Quan)

1. BUG-106 - IDLE SOF rule. A: remove the idle-count >= 11 term in IDLE (recommended); B: preset the idle counter to 11 when INTERM ends; C: lower the IDLE threshold to 3.
2. BUG-109 - FDF=1 element sent with FD off. A: Classical frame with DLC = min(DLC, 8) (recommended); B: keep DLC 9..15 with 8 bytes (legal ISO).
3. BUG-110 - phase of an FD CRC error. A: DLEC for frames with BRS, LEC otherwise (recommended); B: always LEC.
4. BUG-117 - who holds cfg_fix after a rejected tuple. A: BTL level output (B1 only, changes the port meaning); B: CSR/wprot sets cfg_fix while timing_cfg_valid = 0 (B4, recommended). B1 does the BSP hold in both cases.
5. BUG-118 / BUG-126 - suppressed flags. A: gate only the flag bit error for silent and monitor nodes (recommended); B: route them like restricted operation (no flag, counters frozen); C: A plus internal read for rules 2/6. The tb_sys_monitor expectation (REC 49, DEC-139) has to be re-derived in any case.
6. BUG-119 - Tx element with RTR=1 and RTR_EN=0. A: send as a data frame (recommended, B1 only); B: do not send, report failed/cancelled (TXH, B2).
7. BUG-123 - SM-06 scope. A: correct REQ-SAFE-007 / SM-06 / FM-02 to "error-counter mirror" (recommended; changes the confirmation from Fix RTL to Update document); B: add a bit-timing mirror (B1 RTL + B4 port through top/DCLS).
8. BUG-125, BUG-126 - confirm the new bugs (Engineer Confirmation = Pending in `B1_bug_report.md`).

## 3. New bugs from the sweep

- BUG-125 (Low): stale `reg_del_dom_count` after a form error in the error delimiter makes the rule-6 (+8) event one bit early. Reproduced: 7 instead of 8 dominant samples; control 8.
- BUG-126 (Medium): bus monitoring mode counts a bit error (REC+8) for every bit of its internally rerouted error flag (6 events); the REC 49 of DEC-139 equals this defect value.
- Not defects: wake.sv:81, rxh 356/740, PN rx_sof masked by tx, o_sts_pxe, reg_suspend_count, reg_crc_wait_count, m_canfd_tdc/m_canfd_tt counters.

## 4. Files the batch will touch

| File | Bugs | Owner |
|---|---|---|
| rtl/m_canfd_bsp.sv | 102-110, 113-119, 121, 122, 125, 126 | B1 |
| rtl/m_canfd_btl.sv | 101, 124 (117 option A, 123 option B) | B1 |
| rtl/m_canfd_eml.sv | 111, 112 | B1 |
| rtl/m_canfd_crc.sv | none (BUG-120 is document only) | B1 |
| rtl/m_canfd_txh.sv | 119 option B only | **B2** |
| rtl/m_canfd_csr.sv / m_canfd_wprot.sv | 117 option B | **B4** |
| rtl/m_canfd_top.sv, m_canfd_dcls.sv | 123 option B only (new port) | **B4** |
| verification/tests/system/tb_sys_monitor.sv (expectation) | 118/126 | system / **B4** |
| spec/VLSIT_CAN_FD_CONTROLLER_HDS.md | 101, 103, 106, 107, 109, 110, 111, 113, 117, 118, 119, 120, 121, 123, 126 | shared |
| README.md | 119, 120, 123 | shared |
| verification/tests/unit/tb_bsp_b1.sv, tb_btl_b1.sv, tb_eml_b1.sv (new) | all reproduced bugs | B1 |
| verification/env/run_regression.py (block `impl-2026-12-21 B1`) | 24 tests registered | B1 |

No planned B1 change alters a port of m_canfd_bsp/btl/eml (DCLS instantiates them), except BUG-123 option B and BUG-117 option A (port meaning).

## 5. Baseline notes

With Verilator 5.054 the existing unit tests pass 50/50 (coordinator ENV.md). The 5.020 failures of bsp_ack_tolerance, bsp_iso_rx and btl_range were simulator issues. A debug run had already shown this for bsp_ack_tolerance: the RTL gave res_valid=1 ok=1, and the testbench's sticky flag, written by two processes, did not latch. No existing test fails on the unmodified RTL in the B1 runs.

## 6. Phase B result (2026-12-22)

Engineer decision: all recommendations approved (Nguyen Quan, "Duyệt tất cả"). BUG-123 is now Update document (option A); BUG-117 uses option B; BUG-125 and BUG-126 are Fix RTL.

| Item | Result |
|---|---|
| RTL | `rtl/m_canfd_bsp.sv` (BUG-102 to 110, 113 to 119, 121, 122, 125, 126), `rtl/m_canfd_btl.sv` (BUG-101, 124), `rtl/m_canfd_eml.sv` (BUG-111, 112). No port change. No file outside B1 touched |
| Documents | HDS FEAT-003, REQ-FUNC-002, REQ-FUNC-009, REQ-TS-002, REQ-SAFE-007, PARA_CANFD_RTR_EN and PARA_CANFD_SAF_CNT_EN rows, 10.6.4, 10.6.6, 10.7.5 graph, Tx element row, 10.8.1, 10.8.3, 10.8.4, DEC-139 note, SYS-N text, SM-06, FM-02, REQ-SAFE-007 trace row, TBD-001; README known limitations (EN/VI); bug report v0.2 |
| Lint | Verilator 5.055 sim/syn on full, classic, min, saf2, saf2_dcls: same warning counts as the baseline, 144 lint-diffs PASS (0 added); slang syn 0 errors 0 warnings |
| Bug tests | 24 B1 tests: 22 FAIL before and 24 PASS after (Verilator 5.054); every ledger `runs check` PASS |
| Full unit regression | 74/75 in WSL; the one FAIL is param_elab (no yosys in WSL), which PASSES on Windows: 75/75 |
| System neighbours | 16/16 PASS (Verilator 5.054): tb_sys_smoke, monitor (337 checks), mode, boff, integ, ovl, delerr, err, fderr, esi, fd, arb, ts, irq, safev (SAF_MASK_N=33), initx; log `B1_system_after.log` |
| Open | BUG-117: B4 must hold `cfd_sts.cfg_fix` while `timing_cfg_valid` = 0 (CSR/wprot). The CSR descriptions of rbrs, resi, brse and dlec already match: no CSR change needed from B1 |

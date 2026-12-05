# VLSIT CAN FD Controller - RTL Bug Fix Report (confirmation and fixes)

| Item | Value |
|---|---|
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` |
| IP | VLSIT CAN FD controller (`VLSIT_OPEN_IP_CORE/016_CAN_Controller`) |
| RTL baseline | Commit `2424964` (2026-12-04): merge `bb84fff` of the VLSIT_BK protocol fixes plus DEC-173 |
| Period covered | 2026-11-09 (first RTL review) to 2026-12-04 (DEC-174) |
| Date | 2026-12-05 |
| Companion documents | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (design specification, DEC and TBD tables), `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` (verification environment and test status) |
| Status | Draft for the designer's review. Every fact is taken from a project record and carries a citation key (Appendix B of `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md`); nothing was re-simulated for this report |

This document states, for each of the 102 RTL bugs, whether it is confirmed as a bug, by which decision record
and how strongly it was reproduced, and how it was fixed. The symptom, the analysis, the basis in the standard and the
verification of each fix after the change are in `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md`.

## 1. Summary

- **102 bugs confirmed and fixed** between 2026-11-09 and 2026-12-04. Each one is named as an RTL defect by a
  decision record or review disposition, and the RTL was changed.
- **Confirmed by:** 80 by a DEC row of the OPEN HDS, 17 by a DEC row of the BK HDS only (no OPEN DEC row yet), 5 by the
  disposition of the 2026-11-11 ISO review.
- **Reproduced before the fix:** 16 by mutation or fix-undo (E3), 18 by a before/after measurement (E2), 54 by a new
  test that failed before the fix (E1); 14 were confirmed by code reading only (E0).
- **Not confirmed as RTL bugs:** the 17 system-build failures of 2026-12-04 that the triage traced to testbench or test faults (corrected by DEC-176) and the DEC and TBD rows
  that the records classify as decisions, features or testbench defects (Appendix A).

![Figure 1 - Cumulative RTL bug fixes](figures/bug_report/bug_cumulative.svg)

*Figure 1 - Cumulative number of fixed RTL bugs over the fix date.*

## 2. Confirmation rule

| Field | Meaning |
|---|---|
| Confirmed | "Yes" when a record names the item as an RTL defect and the RTL was changed (section 2.2 of `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md`) |
| Confirmed by | The decision record: OPEN DEC-nnn (OPEN HDS), BK DEC-nnn (BK HDS), or the review disposition. Qualifiers of the record (for example "Suspected") are kept |
| Reproduced before fix | From the evidence level: E3 the guard test fails with the fix removed; E2 a measurement before and after; E1 the new test failed before the fix; E0 code reading only |
| Fix | The change named by the record (text after the arrow of the record) |
| Fixed on / where | Fix date of the record; the copy and commit that hold the fix. P8 to P10 were fixed in the BK copy and reached OPEN with the merge `bb84fff` on 2026-12-03 |

## 3. Phase P1 - Leaf review of 2026-11-09 (fixed by DEC-088 the same day)

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 4. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| R1 / DEC-088 | Yes | OPEN DEC-088 | No - confirmed by code reading only | virtual dominant ACK to the transmit-side monitor in internal and external loopback (RV:492) | m_canfd_bsp | 2026-11-09 | common_rtl/012_CAN_Controller (before the move of 2026-11-16) |
| R2 / DEC-088 | Yes | OPEN DEC-088 | No - confirmed by code reading only | Was: `f_dlc_len` had no case for `{fd=0, dlc 9..15}`. Now: decode to 8 bytes (RV:493) | m_canfd_bsp | 2026-11-09 | common_rtl/012_CAN_Controller (before the move of 2026-11-16) |
| R3 / DEC-088 | Yes | OPEN DEC-088 | No - confirmed by code reading only | 8 consecutive recessive samples, dominant restarts the run (RV:494). **Later replaced** by F-8 (BK DEC-166, BH:5801) | m_canfd_bsp | 2026-11-09 | common_rtl/012_CAN_Controller (before the move of 2026-11-16) |
| R5 / DEC-088 | Yes | OPEN DEC-088 | No - confirmed by code reading only | one generic +8 event, exception-qualified events (RV:496) | m_canfd_bsp, m_canfd_eml | 2026-11-09 | common_rtl/012_CAN_Controller (before the move of 2026-11-16) |
| R7 / DEC-088 | Yes | OPEN DEC-088; the review rated it "Suspected" (RV:422); the fix was decided without a reproduction | No - confirmed by code reading only | SOF accepted directly in INTERM at the third bit (RV:498) | m_canfd_bsp | 2026-11-09 | common_rtl/012_CAN_Controller (before the move of 2026-11-16) |
| R8 / DEC-088 | Yes | OPEN DEC-088 | No - confirmed by code reading only | REC to 255, passive at 128, +8 saturates at 255, REC above 127 set to 127 after a good reception (RV:499) | m_canfd_eml | 2026-11-09 | common_rtl/012_CAN_Controller (before the move of 2026-11-16) |

## 4. Phase P2 - ISO review and first simulation of 2026-11-11 (DEC-104, DEC-106; Appendix E)

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 5. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| F1 (11-11) | Yes | ISO review 2026-11-11, disposition in RV Appendix E (RV:578-585) | Yes - measured before and after | `w_edge_noop`, normal counter update when the edge causes no synchronization (RV:603, RV:612; PP) | m_canfd_btl | 2026-11-11 | common_rtl/012_CAN_Controller |
| F2 (11-11) | Yes | ISO review 2026-11-11, disposition in RV Appendix E (RV:578-585) | No - confirmed by code reading only | Was: `w_stuff_err = i_sample && (w_rx_stuff_err \\|\\| w_rx_sbc_err)`. Now: SBC error moved to the CRC-error path (RV:618, RV:657) | m_canfd_bsp, m_canfd_stuf | 2026-11-11 | common_rtl/012_CAN_Controller |
| F3 (11-11) | Yes | ISO review 2026-11-11, disposition in RV Appendix E (RV:578-585) | Yes - the new test failed before the fix | Was: Fixed slot raised `o_rx_stuff_err`. Now: own `o_rx_form_err` output (RV:623, RV:657) | m_canfd_stuf, m_canfd_bsp | 2026-11-11 | common_rtl/012_CAN_Controller |
| F4 (11-11) | Yes | ISO review 2026-11-11, disposition in RV Appendix E (RV:578-585) | Yes - guard test fails with the fix removed | second CRC delimiter bit for the transmitter, ACK phase up to two bits, ISO FD only (RV:658) | m_canfd_bsp | 2026-11-11 | common_rtl/012_CAN_Controller |
| F8 (11-11) | Yes | ISO review 2026-11-11, disposition in RV Appendix E (RV:578-585) | Yes - the new test failed before the fix | `reg_tx_fixed` registered at the transmit point steps the field (RV:631) | m_canfd_bsp | 2026-11-11 | common_rtl/012_CAN_Controller |
| F5 (11-11) / DEC-104 | Yes | OPEN DEC-104 | Yes - measured before and after | counts tq.min (one `i_clk_can`); port `o_min_tq_tick` removed (OH:4511; RV:660) | m_canfd_tdc, m_canfd_btl, m_canfd_bsp, m_canfd_top | 2026-11-11 | common_rtl/012_CAN_Controller |
| F9 (11-11) / DEC-106 | Yes | OPEN DEC-106 | Yes - the new test failed before the fix | Was: Transmit stuffing run did not count the SOF bit (clear and SOF transmit point coincide). Now: fixed in stuf (RV:663) | m_canfd_stuf | 2026-11-11 | common_rtl/012_CAN_Controller |
| F10 (11-11) / DEC-106 | Yes | OPEN DEC-106 | Yes - the new test failed before the fix | only transmitter, ACK, error/overload flags drive the pin (RV:664) | m_canfd_bsp | 2026-11-11 | common_rtl/012_CAN_Controller |
| F11 (11-11) / DEC-106 | Yes | OPEN DEC-106 | Yes - the new test failed before the fix | Was: DLC→DATA decision used the length register one clock before it was written. Now: fixed (RV:665) | m_canfd_bsp | 2026-11-11 | common_rtl/012_CAN_Controller |
| F12 (11-11) / DEC-106 | Yes | OPEN DEC-106 | Yes - the new test failed before the fix | Was: FIX state reset the field index, CRC bit index restarted after each fixed stuff bit. Now: fixed (RV:666) | m_canfd_bsp | 2026-11-11 | common_rtl/012_CAN_Controller |
| F13 (11-11) / DEC-106 | Yes | OPEN DEC-106 | Yes - the new test failed before the fix | Was: FDF state looked at current bit instead of latched IDE. Now: fixed (RV:667) | m_canfd_bsp | 2026-11-11 | common_rtl/012_CAN_Controller |

## 5. Phase P3 - Top integration and structural lint, 2026-11-11

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 6. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| DEC-110 (1) | Yes | OPEN DEC-110 | No - confirmed by code reading only | Was: `u_bsp.i_cfd_ctrl_init` driven by BUS register. Now: `u_cdc.o_init_can` (OH:1411) | m_canfd_top | 2026-11-11 | common_rtl/012_CAN_Controller |
| DEC-110 (4) | Yes | OPEN DEC-110 | No - confirmed by code reading only | Was: Wrong bit positions. Now: moved (OH:1411) | m_canfd_irq | 2026-11-11 | common_rtl/012_CAN_Controller |
| DEC-112 (ttb_miss) | Yes | OPEN DEC-112 | No - confirmed by code reading only | Was: Wired to the local set of `u_txh`. Now: `u_cdc.o_ttb_miss_set_bus` (OH:1413) | m_canfd_top | 2026-11-11 | common_rtl/012_CAN_Controller |
| DEC-114 (1) | Yes | OPEN DEC-114 | No - confirmed by code reading only | Was: `u_csr.i_apb_*` took the APB pins directly. Now: from `u_wprot.o_apb_*` (OH:1415) | m_canfd_top | 2026-11-11 | common_rtl/012_CAN_Controller |
| DEC-114 (2) | Yes | OPEN DEC-114 | No - confirmed by code reading only | Was: `u_txh.i_tx_result_*` from `u_bsp`. Now: from `u_cdc.o_tx_result_*_bus` (CDC-013) (OH:1415) | m_canfd_top | 2026-11-11 | common_rtl/012_CAN_Controller |
| DEC-114 (3) | Yes | OPEN DEC-114 | No - confirmed by code reading only | Was: BTL took the primary receive pin. Now: `u_pwr.o_can_rx` (OH:1415) | m_canfd_top | 2026-11-11 | common_rtl/012_CAN_Controller |
| DEC-114 (4) | Yes | OPEN DEC-114 | No - confirmed by code reading only | CAN detectors `u_eml.o_saf_fault` (bit 5), `u_tt.o_evt_ram_flt_can` (bit 1), `u_cdc.o_tt_ram_err_cor_can` (bit 0); the two TT mappings are "an assumption" (OH:1415) | m_canfd_top | 2026-11-11 | common_rtl/012_CAN_Controller |

## 6. Phase P4 - System bring-up with three DUT nodes, 2026-11-11..14

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 7. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| DEC-116 | Yes | OPEN DEC-116 | Yes - the new test failed before the fix | No-match action built as `{1'b0, GFC.ANFS}`: code 0 → action 0 (drop) → `f_anf_action` maps 0→FIFO0, 1→FIFO1, 2/3→reject (OH:1417) | m_canfd_rxh | unknown(2026-11-11..12) | common_rtl/012_CAN_Controller |
| DEC-117 | Yes | OPEN DEC-117 | Yes - the new test failed before the fix | Was: POP returned to IDLE while buffer still showed valid. Now: `w_rx_frame_take` (valid, ready, no pop pulse running) (OH:1418) | m_canfd_rxh | unknown(2026-11-11..12) | common_rtl/012_CAN_Controller |
| DEC-118 (1) | Yes | OPEN DEC-118 | Yes - the new test failed before the fix | new `o_can_tx_nxt` to `i_tx_bit` (OH:1419). Unit TDC test missed it (changes bit in the point clock) | m_canfd_bsp, m_canfd_top | unknown(2026-11-11..12) | common_rtl/012_CAN_Controller |
| DEC-118 (2) | Yes | OPEN DEC-118 | Yes - the new test failed before the fix | Was: `o_tdc_frame_active`/`o_tdc_measure_start` not qualified by transmitter role. Now: require `reg_tx_role` (OH:1419) | m_canfd_bsp | unknown(2026-11-11..12) | common_rtl/012_CAN_Controller |
| DEC-118 (3) | Yes | OPEN DEC-118 | Yes - the new test failed before the fix | Was: TDC window only DATA, FIX_PRE, SBC, FIX, CRC. Now: ESI and DLC added (OH:1419) | m_canfd_bsp | unknown(2026-11-11..12) | common_rtl/012_CAN_Controller |
| TBD-034 a / DEC-119 | Yes | OPEN DEC-119 | Yes - the new test failed before the fix | skip for transmitter of dominant res (`w_hs_own`), limited to edge in SEG_1 per ISO 7.3.5.1 b) (OH:1420) | m_canfd_btl | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-034 b / DEC-119 | Yes | OPEN DEC-119 | Yes - the new test failed before the fix | Was: Destuffing/CRC used late echo at primary SP. Now: own transmitted bit while TDC active (`w_tx_own_bit`) (OH:1420) | m_canfd_bsp | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-034 c / DEC-119 | Yes | OPEN DEC-119 | Yes - the new test failed before the fix | `ENUM_ST_CRC_DEL` added to `o_tdc_frame_active` (OH:1420) | m_canfd_bsp | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-035 / DEC-120 | Yes | OPEN DEC-120 | Yes - the new test failed before the fix | `o_prev_sample_rec` / `i_prev_sample_rec`, `reg_sample_q <= w_rx_sync \\|\\| i_prev_sample_rec` (OH:1421) | m_canfd_bsp, m_canfd_btl, m_canfd_top | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-036 = R4 / DEC-122 | Yes | OPEN DEC-122 | Yes - the new test failed before the fix | `w_bo_recover`, idle11 in BUS_OFF, `reg_idle_count` cleared (OH:1423) | m_canfd_bsp | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-037 / DEC-122 | Yes | OPEN DEC-122 | Yes - the new test failed before the fix | count when CRC error starts the flag, only if no other error (OH:1423) | m_canfd_bsp | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-038 / DEC-125 | Yes | OPEN DEC-125 | Yes - the new test failed before the fix | `o_can_tx = reg_tx_bit_sent \\|\\| i_cfd_ctrl_lbk_int` (OH:1426) | m_canfd_bsp | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-039 / DEC-126 | Yes | OPEN DEC-126 | Yes - the new test failed before the fix | C1 ACK allowed, C2 `i_cfd_ctrl_rest` freezes TEC/REC, C3 protocol exception to INTEG, `reg_rest_pxe` (OH:1427) | m_canfd_bsp, m_canfd_eml, m_canfd_top | 2026-11-13 | common_rtl/012_CAN_Controller |
| TBD-040 / DEC-125 | Yes | OPEN DEC-125 | Yes - the new test failed before the fix | Was: `o_tx_ram_req` only in one-clock `*_REQ` states, arbiter keeps no request. Now: request held in `*_WAIT` until ack (OH:1426) | m_canfd_txh | 2026-11-12 | common_rtl/012_CAN_Controller |
| TBD-041 / DEC-128 | Yes | OPEN DEC-128 | Yes - measured before and after | Was: `o_hard_sync_en` in whole INTERM. Now: only when `reg_interm_count` != 0 (OH:1429) | m_canfd_bsp | 2026-11-13 | common_rtl/012_CAN_Controller |
| TBD-042 / DEC-127 | Yes | OPEN DEC-127 | Yes - the new test failed before the fix | `reg_tx_fail_pending`, `w_tx_fail_result` (OH:1428) | m_canfd_bsp | 2026-11-13 | common_rtl/012_CAN_Controller |
| DEC-129 a | Yes | OPEN DEC-129 | Yes - guard test fails with the fix removed | `o_sync_edge` / `i_sync_edge` clears `reg_idle_count` in INTEG and `w_bo_recover` (OH:1430) | m_canfd_bsp, m_canfd_btl, m_canfd_top | 2026-11-13 | common_rtl/012_CAN_Controller |
| DEC-129 b | Yes | OPEN DEC-129 | Yes - the new test failed before the fix | Was: `reg_idle_count` counted while INIT held INTEG. Now: held at 0 (OH:1430) | m_canfd_bsp | 2026-11-13 | common_rtl/012_CAN_Controller |
| TBD-043 a / DEC-131 | Yes | OPEN DEC-131 | Yes - the new test failed before the fix | Was: SOF entered CRC only when sampled in IDLE (`w_rx_protected`). Now: every sampled SOF protected (OH:1432) | m_canfd_bsp | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-043 b / DEC-131 | Yes | OPEN DEC-131 | Yes - guard test fails with the fix removed | `w_frame_gap` clears via `w_crc_init`, `i_stuf_clear` (OH:1432) | m_canfd_bsp | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-044 / DEC-133 | Yes | OPEN DEC-133 | Yes - measured before and after | Was: Codes of `ts_sel` swapped. Now: run for 1, external for 2, zero for 0/3 (OH:1434) | m_canfd_ts | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-045 / DEC-133 | Yes | OPEN DEC-133 | Yes - the new test failed before the fix | Was: Same-edge register capture. Now: live value in the SOF-sample cycle (OH:1434) | m_canfd_ts | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-046 / DEC-134 | Yes | OPEN DEC-134 | Yes - the new test failed before the fix | Was: Only Rx handler cut the word. Now: ts clears bits 31:16 of the source (OH:1435) | m_canfd_ts | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-047 / DEC-135 | Yes | OPEN DEC-135 | Yes - the new test failed before the fix | Was: `count <= 1` rule loaded period and event from 0. Now: load without event at 0 (OH:1436) | m_canfd_ts | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-048 = RV-003 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | Was: No INIT and engine ignored power state. Now: `o_silent` / `i_pwr_silent` (silent sleep; INIT not set) (OH:1439) | m_canfd_pwr, m_canfd_bsp | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-049 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | `i_tx_req_pending` via `u_canfd_sync_bit_txreq`, `w_sleep_refuse` ends request (OH:1439) | m_canfd_pwr, m_canfd_top | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-050 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | Was: Held level overwrote W1C. Now: write only on level change (`w_wksrc_we_bus`) (OH:1439) | m_canfd_pwr, m_canfd_top | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-051 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | Was: Not gated by state. Now: `w_wake_listen` (SLEEP_PEND, SLEEP) (OH:1439) | m_canfd_wake, m_canfd_pwr | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-052 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | Was: Unit 1 CAN clock (assumption of DEC-113). Now: `wup_len` x 8 (OH:1439) | m_canfd_wake | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-053 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | `i_clk_stop_req && i_init && !i_frame_active` (OH:1439) | m_canfd_pwr | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-054 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | Was: Filter only in access phase; CSR captures in setup phase. Now: both phases (`w_apb_wr_access`) (OH:1439) | m_canfd_wprot | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-055 / DEC-138 | Yes | OPEN DEC-138 | Yes - the new test failed before the fix | Was: Delay counted only with transceiver control. Now: delay taken as done (OH:1439) | m_canfd_pwr | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-056 / DEC-141 | Yes | OPEN DEC-141 | Yes - the new test failed before the fix | reset sets clear-pending bits, `reg_srst_clear`, `i_srst_busy_bus`, `reg_srst_pend`, mask `LPARA_SRST_RAW_MASK` 0x00A0FFFF (OH:1442) | m_canfd_txh, m_canfd_irq, m_canfd_top | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-057 / DEC-141 | Yes | OPEN DEC-141 | Yes - guard test fails with the fix removed | order RAM,RAM,WDT,REG,CLK,CNT,FSM,E2E,LOCK,... (OH:1442) | m_canfd_safe | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-058 / DEC-141 | Yes | OPEN DEC-141 | Yes - the new test failed before the fix | key in same write data, zero key stored when `lock_en` set (OH:1442) | m_canfd_wprot | 2026-11-14 | common_rtl/012_CAN_Controller |
| TBD-059 / DEC-142 | Yes | OPEN DEC-142 | Yes - the new test failed before the fix | Was: Protected list wrong. Now: seven registers removed (OH:1443) | m_canfd_wprot | 2026-11-14 | common_rtl/012_CAN_Controller |

## 7. Phase P5 - TT-CAN bring-up, 2026-11-16..18 (DEC-151..161)

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 8. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| TBD-061 / DEC-151 | Yes | OPEN DEC-151 | Yes - the new test failed before the fix | Was: Index wrapped to first element at once. Now: `reg_list_done` (OH:4597) | m_canfd_tt | 2026-11-16 | OPEN copy |
| TBD-062 = RV-001 / DEC-151 | Yes | OPEN DEC-151 | Yes - the new test failed before the fix | `w_bsp_tx_permit` = power AND TT (OH:4598); later AND pause-ok (OH:1472) | m_canfd_top | 2026-11-16 | OPEN copy |
| TBD-063 / DEC-151 | Yes | OPEN DEC-151 | Yes - the new test failed before the fix | Was: Permission closed outside window. Now: high at Tx_Ref_Trigger, `reg_ref_hold` (OH:4599) | m_canfd_tt | 2026-11-16 | OPEN copy |
| TBD-064 / DEC-151 | Yes | OPEN DEC-151 | Yes - the new test failed before the fix | Was: Ordinary candidate active in TT mode. Now: off with `i_tt_mode_act_bus` (OH:4600) | m_canfd_txh | 2026-11-16 | OPEN copy |
| TBD-065 / DEC-151 | Yes | OPEN DEC-151 | Yes - the new test failed before the fix | periodic counts as requested, not cleared (OH:4601) | m_canfd_txh | 2026-11-16 | OPEN copy |
| TBD-066 / DEC-151 | Yes | OPEN DEC-151 | Yes - the new test failed before the fix | Was: Count check ran in partial matrix. Now: `reg_matrix_ok` (OH:4602) | m_canfd_tt | 2026-11-16 | OPEN copy |
| TBD-068 / DEC-156 | Yes | OPEN DEC-156 | Yes - the new test failed before the fix | `reg_gap_pending`, gap at Tx_Ref_Trigger / Watch trigger, `reg_gap_end_req` (OH:1457) | m_canfd_tt | 2026-11-17 | OPEN copy |
| DEC-156 (4) | Yes | OPEN DEC-156 | Yes - the new test failed before the fix | Was: NiG taken from pin level at result time. Now: `reg_ref_nig_tx` (bit actually sent) (OH:1457) | m_canfd_tt | 2026-11-17 | OPEN copy |
| TBD-069 / DEC-155 | Yes | OPEN DEC-155 | Yes - the new test failed before the fix | Was: `reg_rx_seen` sampled only in frame-valid clock; event arrives later from BUS. Now: collected every clock (OH:4605) | m_canfd_tt | 2026-11-17 | OPEN copy |
| TBD-070 / DEC-158 | Yes | OPEN DEC-158 | Yes - the new test failed before the fix | Was: Pulse command read as level. Now: `reg_nig_req` (OH:1459) | m_canfd_tt | 2026-11-17 | OPEN copy |
| TBD-072 / DEC-161 | Yes | OPEN DEC-161 | Yes - guard test fails with the fix removed | forced recessive in INIT / CDC not ready (OH:1462) | m_canfd_bsp | 2026-11-18 | OPEN copy |

## 8. Phase P6 - Safety mechanisms, 2026-11-18 (OPEN DEC-163)

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 9. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| TBD-073 / OPEN DEC-163 | Yes | OPEN DEC-163 | Yes - the new test failed before the fix | Was: `i_level` tied to `PARA_CANFD_DMA_HS[0]`. Now: real service conditions (OH:4609) | m_canfd_top, m_canfd_dma | 2026-11-18 | OPEN copy |

## 9. Phase P7 - Integration review closure, 2026-12-01 (DEC-171; review dated 2026-11-14, leaf items of 2026-11-09)

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 10. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| RV-002 | Yes | OPEN DEC-171 | Yes - guard test fails with the fix removed | CAN-domain `w_wake_req`; BUS copy for IRQ (OH:1472) | m_canfd_top | 2026-12-01 | OPEN copy |
| RV-004 | Yes | OPEN DEC-171 | Yes - guard test fails with the fix removed | request bits crossed (`w_txreq_pend_can`) + late refusal in sleep entry (OH:1472) | m_canfd_pwr, m_canfd_top | 2026-12-01 | OPEN copy |
| RV-005 | Yes | OPEN DEC-171 | Yes - the new test failed before the fix | local retained stop `reg_local_stop`, `w_init_eff_can`; pin recessive 2 CAN clocks after event (OH:1472; RV:750) | m_canfd_top, m_canfd_safe | 2026-12-01 | OPEN copy |
| RV-008 | Yes | OPEN DEC-171 | Yes - guard test fails with the fix removed | Was: Only MRAM event fed bit 21. Now: `w_ram_fault_cause` OR (OH:1472) | m_canfd_top | 2026-12-01 | OPEN copy |
| RV-009 | Yes | OPEN DEC-171 | Yes - the new test failed before the fix | Was: No build gate in irq. Now: parameter gates the three banks (OH:1472) | m_canfd_irq, m_canfd_top | 2026-12-01 | OPEN copy |
| RV-010 | Yes | OPEN DEC-171 | Yes - the new test failed before the fix | Was: Missing synchronizer. Now: `u_canfd_sync_bit_txperm` (CDC-018) (OH:1472) | m_canfd_top | 2026-12-01 | OPEN copy |
| RV-011 | Yes | OPEN DEC-171 | Yes - guard test fails with the fix removed | Was: Ack from CAN conditions only. Now: BUS register AND `w_bus_quiet` (OH:1472) | m_canfd_top, m_canfd_pwr | 2026-12-01 | OPEN copy |
| R6 = F-3 (BK) | Yes | OPEN DEC-171 | Yes - guard test fails with the fix removed | at ACK delimiter sample (OH:1472); merged form `w_crc_flag_start` from BK incl. F-10 (MA:32) | m_canfd_bsp | 2026-12-01 | OPEN copy |
| R10 | Yes | OPEN DEC-171 | Yes - guard test fails with the fix removed | Was: No m qualification. Now: `w_tdc_ena_eff` (OH:1472) | m_canfd_top | 2026-12-01 | OPEN copy |
| R9 | Yes | OPEN DEC-171 | Yes - the new test failed before the fix | mirror has own next-state copy; no FMEDA credit claimed (OH:1472) | m_canfd_eml | 2026-12-01 | OPEN copy |
| tx_pause | Yes | OPEN DEC-171 | Yes - guard test fails with the fix removed | `m_canfd_txpause`, CDC-019, REQ-FUNC-021 (OH:1472) | m_canfd_txpause, m_canfd_top | 2026-12-01 | OPEN copy |

## 10. Phase P8 - ISO review of the BSP in BK, 2026-11-30 → 2026-12-01 (BK DEC-163)

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 11. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| S-1 | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Last EOF bit → SUSP directly → EOF → INTERM → SUSP (BR:30, BR:77) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-1 (BK) | Yes | BK DEC-163 (BH:5798); the review rated it "high if confirmed" (BR:36); confirmed by the designer's order to fix per ISO; no DEC row in the OPEN HDS | Yes - measured before and after | Was: `w_rx_sof_start` only IDLE/INTERM. Now: SOF accepted in SUSP (BR:78) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-10 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: Flag type not latched at start. Now: latched (BR:80) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-4 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: `w_rx_len_calc = reg_rx_rtr ? 0 : ...` no FD qualifier. Now: qualified (BR:42, BR:81) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-5 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: `w_tx_bit_err` excluded whole `w_arb_field`. Now: bit errors detected (BR:82) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-6 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: Recessive FDF read dominant gave bit error and retries (BR:46). Now: arbitration lost (BR:83) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-9 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: Passive flag ended after six bit times; possible REC +8 (BR:52). Now: six equal bits (BR:84) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-11 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: res read recessive treated as protocol exception by transmitter. Now: bit error (BR:85) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-12 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: Transmitter SOF bit not monitored (BH:5798). Now: monitored (BR:86) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-13 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | Was: Stuffer inactive in CRC delimiter state. Now: discarded (BR:87) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-14 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | INIT / CDC-not-ready abandons the frame, re-integration (BR:88) | m_canfd_bsp | 2026-11-30 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |
| F-15 (BK) | Yes | BK DEC-163 (BH:5798); no DEC row in the OPEN HDS | Yes - measured before and after | `w_init_abandon` issues error result, no counter change (BH:5798) | m_canfd_bsp | 2026-12-01 | BK commit 2f39b2e or e11747e, merged into OPEN by bb84fff |

## 11. Phase P9 - F-16 from random system seeds (BK), 2026-12-01 → commit 2026-12-02

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 12. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| F-16 (BK) / BK DEC-164 | Yes | BK DEC-164; no DEC row in the OPEN HDS | Yes - measured before and after | No return to nominal timing → `o_rate_err_nom` → `i_rate_err_nom` (BH:5799) | m_canfd_bsp, m_canfd_btl, m_canfd_top | 2026-12-01 | BK commit 337aa8c, merged into OPEN by bb84fff |

## 12. Phase P10 - F-7, F-8, ELAB-395, dom_stk (BK), 2026-12-02 (commit 337aa8c)

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 13. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| F-7 (BK) / BK DEC-165 | Yes | BK DEC-165; no DEC row in the OPEN HDS | Yes - the new test failed before the fix | Was: ESI bit of Tx element ignored (gateway could not forward ESI) (BH:5800). Now: `reg_tx_esi` latched at acceptance (BH:5800) | m_canfd_bsp | 2026-12-02 | BK commit 337aa8c, merged into OPEN by bb84fff |
| F-8 (BK) / BK DEC-166 | Yes | BK DEC-166; no DEC row in the OPEN HDS | Yes - guard test fails with the fix removed | Was: Replaces R3 choice. Now: form error, TEC +8 (BH:5801) | m_canfd_bsp | 2026-12-02 | BK commit 337aa8c, merged into OPEN by bb84fff |
| ELAB-395 / BK DEC-167 | Yes | BK DEC-167; no DEC row in the OPEN HDS | Yes - guard test fails with the fix removed | one-clock pulses; load paths in every build (BH:5802) | m_canfd_tt, m_canfd_txh, m_canfd_ts, m_canfd_pn | 2026-12-02 | BK commit 337aa8c, merged into OPEN by bb84fff |
| dom_stk / BK DEC-168 | Yes | BK DEC-168; no DEC row in the OPEN HDS | Yes - guard test fails with the fix removed | Was: Only set. Now: clears at first recessive sample (BH:5803) | m_canfd_bsp | 2026-12-02 | BK commit 337aa8c, merged into OPEN by bb84fff |

## 13. Phase P11 - Merge into OPEN, 2026-12-03 (commit bb84fff)

**Context.** Three-way merge of the BK fixes into OPEN on 2026-12-03 (base `e78e31a`; conflicts in bsp (2), btl (1), top (1), txh (2)). No new defect is recorded. The SM-12 key-parity check was re-applied to the rewritten BK TXH and a mutant without `!w_key_bad` is detected; `dead_reg_check` showed 24 findings in 2 configurations on the pre-merge OPEN RTL and 0 after, so the ELAB-395 class also existed in OPEN (GO). Not done at the merge: full regression, mutation runs of the BK fixes in OPEN, HDS DEC rows for the BK fixes. Section 2.1 records the completeness check of 2026-12-04.

## 14. Phase P12 - Independent bus monitor and TBD-076, 2026-12-03

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 15. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| TBD-076 / DEC-173 | Yes | OPEN DEC-173 | Yes - measured before and after | `w_tx_frame_ready_base`, `w_tx_join`, `i_tx_seed_sof` (OH:1474) | m_canfd_bsp, m_canfd_stuf | 2026-12-03 | OPEN commit 2424964 |

## 15. Phase P13 - Triage of the failing system builds, 2026-12-04

Findings and analysis: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16. Verification after the fix: `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 16.

| ID | Confirmed | Confirmed by | Reproduced before fix | Fix | Module | Fixed on | Where |
|---|---|---|---|---|---|---|---|
| TBD-077 / DEC-174 | Yes | OPEN DEC-174 | Yes - guard test fails with the fix removed | `reg_tx_point <= 1` in the edge clock of that restart; HDS 10.6.4/10.6.5 updated (OH:1475) | m_canfd_btl | 2026-12-04 | OPEN copy, `rtl/m_canfd_btl.sv` (DEC-174) |

## 15. Prevention measures per root-cause class

The classes are analysed in `VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` section 17.

| Root-cause class | Bugs (examples) | Prevention now in place |
|---|---|---|
| ISO rule implemented for one role or one case only | R7 / TBD-076, R3 / F-8, F-1, F-5, F-12, S-1 | Reference node and passive monitor written from the standard (DEC-172); ISO review with a fail-before/pass-after rule |
| One-clock-early or one-clock-late register use in the single frame sequencer | F8, F11, F12 (11-11), TBD-045, TBD-069 | Co-simulation against the frame model on every regression (`bsp_frame_tx/rx`, `bsp_rand`) |
| Transmitter echo delay not used everywhere the sent and sampled bits are compared | DEC-118 (1)-(3), TBD-034 a-c, TBD-035 | `tb_sys_fd5` with 40/60/80 ns, `tb_sys_bfm5` with per-port delay |
| Clock-domain assumption (a path that needs the clock it controls, or reads another domain directly) | DEC-110 (1), DEC-114 (2), RV-002, RV-005, RV-010, RV-011 | `cdc_direct.py` (0 direct crossings), CDC table of the HDS, tests with the BUS clock stopped (TEST-125, TEST-127) |
| Integration wiring (unconnected, bypassed or wrongly mapped ports) | DEC-114 (1)(3)(4), DEC-112, TBD-062, TBD-073, RV-008, RV-009 | slang with warnings as errors, `check_top_equiv.py`, `tools/make_dcls.py` regenerated from the ports |
| Pulse / level mismatch and set-only registers | TBD-040, TBD-070, ELAB-395, dom_stk | R-100 set-only check in `vlsit_rtl_check.py`, `dead_reg_check.py` over 35 configurations |
| Unit bench drove a neighbour signal by hand | DEC-118 (1), TBD-053, TBD-054, TBD-036 | System tests for every interface; test headers list what is not checked |
| Fix that introduced or left a defect | F-14 -> F-15, R3 -> F-8, R7 -> TBD-076, DEC-164 parity draft | Full regression after every fix; before/after comparison of the failing builds (TC) |

## 16. Items not confirmed as RTL bugs

### 16.1 Pending triage

| Item | Proposed action |
|---|---|
| 18 of 62 system builds failed (regression of 2026-12-04 after DEC-174, bus monitor and scoreboard on) | Closed by DEC-176 (2026-12-05): the changes of TR section 3 applied; 59 of 59 builds pass, `tb_sys_bfm` and `tb_sys_bfm5` pass. Open: negative qualification of the new scoreboard declarations |
| Bus-off output timing (review CANFD-RTL-001) | Designer's choice (a), 2026-12-04: done as DEC-175 (REQ-ERR-007, 10.8.1, SVA-015 clarified; no RTL change); the two proposed assertions are not written |
| VLSIT_BK fixes (S-1, F-1 to F-16, ELAB-395, dom_stk) have no DEC row in the OPEN HDS | Add DEC rows with a note of the BK number |
| Mutation runs of the BK fixes in the OPEN copy | Remove each fix once, run its guarding test |
| Join path of DEC-173 in TT builds and between two DUTs | Add a DUT-to-DUT case with different clocks; run B3/B8 with `TT_EN_N=1` |
| Old-RTL evidence for E1/E0 bugs | Extend the mutation campaign to the highest-risk E1 bugs (frame engine, TDC, error confinement) |

For the 18 failing builds the state is: observed, not confirmed, not rejected. All 18 fail with the same kinds
and numbers of FAIL lines on the RTL before DEC-173 (TC), so DEC-173 did not cause them; whether any of them is an RTL
defect is unknown until each build is triaged.

### 16.2 Records that are not RTL bugs

**OPEN DEC rows.**

- **RTL bug fix (in section 3):** DEC-088, 104, 106, 110 (items 1, 4), 112 (ttb_miss wiring only), 114, 116, 117, 118, 119, 120, 122, 125, 126, 127, 128, 129, 131, 133, 134, 135, 138, 141, 142, 151, 155, 156, 158, 161, 163 (TBD-073 part only), 171, 173, 174.
- **Design decision:** DEC-001-003, 005-007, 009-013, 015, 018, 020, 022, 024-047, 059, 060, 063-065, 068, 069, 071-087, 090-103, 107, 108, 109, 110 (rest), 111, 112 (rest), 113, 160 (backup time master built, closes the feature gap TBD-071); DEC-081 superseded by DEC-104.
- **Spec clarification / deviation:** DEC-175 (review finding CANFD-RTL-001, pin dominant for the rest of the bit in which bus-off is reached; designer's choice (a) 2026-12-04: bus-off takes effect at the next transmit point, HDS clarified, no RTL change, OH:1476 — not counted), DEC-004, 008, 014, 021, 023, 048, 061, 062, 089, 105 (bit-time totals relaxed from 80/25 to 641/385 tq; ISO allows the cap, OH:1406; RV:596; review found "5 of 8 cases failed before", RV:661, but the source does not call it a defect), 157 (accepted deviation from ISO 6.6.19), 162 (workbook descriptions).
- **Safety feature:** DEC-016, 049-058, 066, 148, 163 (SM-12/13/14/16), 164 (SM-03/07; a first in-development version of the register parity re-took parities after any write and "accepted a flipped bit as the new reference", fixed before release, OH:1465 — not counted), 165, 166, 167, 168, 169 (synchronizer moved out of the lockstep core; architecture rule, not counted), 170.
- **Verification environment (tests built, no RTL change or defects tracked in TBD rows):** DEC-017, 019, 067, 070, 115, 121, 123, 124, 130, 132, 136, 137, 139, 140, 143, 144, 145, 146, 147, 149, 150, 152, 153, 154, 159, 172. Testbench defects recorded in them: `can_bus.sv` counted the dominant level before reset as a frame (OH:1417); reference node SOF before end of intermission and two B7 test defects (OH:1473); BK `can_bus.sv` frame counter saturated at 255 (BR:102); BK S-2 "was a test artifact" (note-rel:30).

**OPEN TBD rows.** RTL bugs (section 3): TBD-034-059, 061-066, 068, 069, 070, 072, 073, 076, 077. Not RTL bugs: TBD-001-033 (decisions, verification backlog, implementation alignment), TBD-060 (safety mechanisms without detectors; built in DEC-163..168), TBD-067 (Watch-trigger semantics; spec clarification with RTL change in DEC-156 item 5), TBD-071 (backup master not implemented; feature gap, built in DEC-160; RV-006 is its status part), TBD-074 (DCLS cost option), TBD-075 (workbook text).

**Integration gaps recorded but not counted as defects:** DEC-113 "before this step `u_cdc.o_event_bus[18]` had no producer, so the bus-off INIT request of DEC-110 was dead" (OH:1414) — found while the top was still being wired with placeholder nets; RV-007 (detector traceability, = TBD-060).

**BK DEC rows:** BK DEC-163..168 all RTL bug fixes (section 3, P8-P10).

## 17. Reproduction

```
python research/doc_generators/build_bug_reports.py
```

The fix dates of P8 to P10 are the dates in the BK copy. Fixes before 2026-11-16 were made at the earlier location
`common_rtl/012_CAN_Controller`; the commit of each single fix of P1 to P7 is not resolved in this report.

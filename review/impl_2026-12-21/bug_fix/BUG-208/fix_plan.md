# Fix plan - BUG-208 (PB-29) A cancel bit written for a buffer without a pending request stays set and cancels the next request

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_txh.sv:1060-1070`: the only hardware clear of `creq` is `reg_cancel_clear_pending`, set by the cancel/late-cancel branches (`:1139,1248,1288,1348,1382,1392,1465,1480,1522`), and the clean loop clears that pending bit whenever `req` and `per` are 0 (`:1061-1066`). A `creq[n]` written while `req[n] = 0` is therefore never cleared; when software later sets `req[n]`, `f_first_pending_cancel` (`:398-409`, needs `req & creq`) wins the IDLE priority (`:1137`, above cache and selection): the request is cleared, `cdone[n]` set, `tx_can` raised, and nothing is sent. |
| Reproduction | `b2_txh_208` (CASE=208): `creq[3]` written with `req[3] = 0`, 20 clocks later `req[3]` set: no frame within 200 clocks and `cdone[3]` set. FAIL from the checker, run `BUG-208_before_1`. |
| Requirement clauses | HDS 10.12.9 "A cancellation before ... send-commit clears the request ..." - **covered** (a cancel without request has nothing to cancel). CSR note of `creq` (HDS CSR table, `creq` "cleared when the frame ended or the cancellation is done") - **covered**. Cancel written in the clock in which the frame completes (`req` falls in that clock) - **newly found**, same mechanism: `creq` stays 1 after the request was cleared by success and the next request of the buffer is cancelled; covered by the same fix. Late cancel latch (`reg_late_cancel`) - out of scope (cleared in IDLE, `:1097`). |
| Similar-bug sweep | `similar.txt` (`creq`, `cancel_clear`): `reg_confirm_clear_pending` is set from `conf` directly (`:1073-1076`) so a `conf` without request is cleared - not a defect; `per` is configuration - not a defect. |
| Change | In the clean loop (`:1060-1077`) add: `if (i_cfd_txb_cancel_creq[i] && !i_cfd_txb_req_req[i] && !i_cfd_ttb_per_per[i] && !(reg_state != IDLE && reg_active_idx == i)) reg_cancel_clear_pending[i] <= 1'b1;` placed after the existing clear so it wins; the existing `o_cancel_hw_we/wdata` (`:863-864`) clears the CSR bit next clock. |
| Side effects | (1) A cancel written before the request (a driver that writes `creq` then `req` in two APB writes) is now discarded: the later request is sent - this is the HDS rule but a behaviour change. (2) A cancel written in the same clock as the request (impossible: two registers, two APB writes) - none. (3) Active buffer excluded so a late cancel of the frame in SEND/RESULT keeps its existing path - none. |
| Behavior choices for the engineer | **Decision needed D-208:** a cancel bit written for a buffer without request: Option A (recommended, review proposal): ignored and cleared by hardware (HDS rule "a cancel of a buffer without request is ignored"). Option B: kept as a "pre-cancel" that cancels the next request (current RTL; HDS must then document it and SVA-018 must allow it). |
| Documents | HDS 10.12.9 add "A cancel bit of a buffer that has no pending request is ignored and cleared by hardware within two clocks."; CSR table note of `cfd_txb_cancel.creq`. Bug report. |
| Stimulus / oracle / coverage | `tb_b2_txh.sv` CASE 208. |
| Testcases (<= 5) | 1 `b2_txh_208` fail-before/pass-after; 2 `b2_txh_207` (cancel of a pending request still one `cdone`); 3 `txh-pipeline` case 8 (cancel clears request through CSR). |
| Files to change | `rtl/m_canfd_txh.sv`; HDS 10.12.9 + CSR note; bug report. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL; D-208 option A (cancel without request ignored and cleared).

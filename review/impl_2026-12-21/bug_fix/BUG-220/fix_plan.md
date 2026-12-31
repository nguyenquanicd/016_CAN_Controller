# Fix plan - BUG-220 A cancelled periodic Tx buffer keeps a stale request clear

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_txh.sv` clean loop: `reg_req_clear_pending[i]` is released only when `req[i]` and `per[i]` are both 0. After a cancel (or late cancel, retry limit, RAM error) of a buffer with `cfd_ttb_per` = 1 it stays 1, so `o_req_hw_we` is 1 in every clock and erases every later software request of that buffer. Present in base ed45112 (not introduced by BUG-207). |
| Reproduction | `b2_txh_220` (CASE 220 of `tb_b2_txh.sv`): FAIL on base ed45112 and on the phase-B RTL before this fix (3 of 5 checks: request erased, `req_we` stuck at 1, frame not sent after `per` is cleared). |
| Requirement clauses | HDS 10.12.9 / 10.12.5 (request cleared by hardware only for a completed, cancelled or failed transfer); REQ-TT-009 (periodic buffer keeps its request). |
| Similar-bug sweep | `reg_cancel_clear_pending` and `reg_confirm_clear_pending` already have the per-independent release (`if (creq == 0)`, `if (conf == 0)`); only the request flag lacked it. |
| Change | Clean loop: `if (i_cfd_txb_req_req[i] == 1'b0) reg_req_clear_pending[i] <= 1'b0;` (2 lines, placed before the existing cancel release; later setters in the same block still win). For `per` = 0 buffers the behaviour is unchanged (the existing branch already cleared it in the same condition). |
| Testcases (<= 5) | 1 `b2_txh_220` fail-before/pass-after; 2 `b2_txh_207`; 3 `b2_txh_208`; 4 tb_txh_pipeline PIPE 0/1/2; 5 `tb_sys_ttw`/`tb_sys_tt` (TT). |
| Files to change | `rtl/m_canfd_txh.sv`; `tb_b2_txh.sv` CASE 220, `run_regression.py` B2 block; bug report. |

## Decision

Engineer Confirmation = Fix RTL, Engineer Nguyen Quan, 2026-12-22, per session goal 'auto fix bugs with less RTL changes' (coordinator instruction).

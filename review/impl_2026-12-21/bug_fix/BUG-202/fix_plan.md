# Fix plan - BUG-202 (PB-24) Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock

Fixed by the common Rx soft-reset change of BUG-213 (`../BUG-213/fix_plan.md`, item (c)).

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_rxh.sv:604-617`: in IDLE the case `4'b1???` (`i_srst_req_bus`) runs `if (w_rx_frame_take) reg_rx_frame_pop <= 1; else <reset of gidx/pidx/fill, flt_peak, elapsed>`; when a frame head is valid in the pulse clock the reset is skipped, and the pulse is not remembered (`m_canfd_rst` gives one clock, `rst:101,140-141`; `o_soft_rst_done_bus` clears `soft_rst`). Every parameter branch (`RXFIFO_NUM` 1/2) shares the branch. |
| Reproduction | `b2_rxh_202` (`tb_b2_rxh`, CASE=202): two frames stored, pulse and a new frame head in the same clock: after the reset `gidx 0 pidx 2 fill 2` (expected 0/0/0). FAIL from the checker, run `BUG-202_before_1`. System reachability: the reset FSM issues the pulse one clock after DRAIN saw the CDC FIFO empty (`rst:136-139`); a frame written into the CDC FIFO in that clock is valid in the pulse clock (INFERENCE, timing of the CAN side). |
| Requirement clauses | HDS 10.10 "What is reset" (FIFO get/put indexes, fill levels) - **covered**. 10.11.7 - covered. The frame taken in the pulse clock: HDS step 2 says discard with `ovr` - **newly found**, handled by D-213a. `flt_peak` and `elapsed` reset - covered by the same branch. |
| Similar-bug sweep | See BUG-213 (`srst_busy`, `i_srst_req_bus` readers): `m_canfd_txh` keeps `reg_srst_pend` - not a defect; ack branches `4'b01??`, `4'b001?` are below the reset in priority - not a defect. `similar.txt` lists every `i_srst_req_bus` reader. |
| Change | Pulse branch: reset indexes, fill, peak, elapsed unconditionally; independently pop the frame when `w_rx_frame_take` (discard, `ovr` per D-213a). Code: `4'b1???: begin <resets>; if (w_rx_frame_take) begin reg_rx_frame_pop <= 1'b1; reg_drain_ovr <= 1'b1; end end`. |
| Side effects | See BUG-213. The frame in the pulse clock is discarded (before: discarded too, without `ovr`) - none new. |
| Behavior choices for the engineer | D-213a (shared). |
| Documents | HDS 10.10 step 4 sentence "a frame that reaches the handler in the clock of the pulse is discarded like a drained frame". Bug report. |
| Stimulus / oracle / coverage | `tb_b2_rxh.sv` CASE 202. |
| Testcases (<= 5) | 1 `b2_rxh_202` fail-before/pass-after (RXFIFO_NUM 2); 2 same with `-GPARA...` RXFIFO_NUM 1 is not reachable through the TB parameters: use the default only (FIFO 1 state reset is the same assignment); 3 `b2_rxh_213`. |
| Files to change | `rtl/m_canfd_rxh.sv` (with BUG-213). |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL; D-213a option A (discard + ovr).

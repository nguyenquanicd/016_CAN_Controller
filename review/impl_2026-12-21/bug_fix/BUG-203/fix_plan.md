# Fix plan - BUG-203 (PB-33) Soft-reset pulse is lost when the Rx handler is busy

Fixed by the common Rx soft-reset change of BUG-213 (`../BUG-213/fix_plan.md`, items (a) and (c)).

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_rst.sv:137` leaves DRAIN on `i_rx_fifo_empty_bus && i_tx_hsk_idle_bus`; `rtl/m_canfd_top.sv:1175` gives it the CDC FIFO empty flag only (no `w_rxh_idle_bus`, `top:1848`). `rtl/m_canfd_rxh.sv:601` reads the pulse in IDLE only; any other state ignores it and nothing latches it (unlike `txh:1031-1032`). |
| Reproduction | `b2_rxh_203` (CASE=203, W=2): pulse while the handler is in STORE_DATA_WAIT; after the store `gidx 0 pidx 2 fill 2` (expected 0). FAIL from the checker, run `BUG-203_before_1`. **Reachability note (analysis, to be confirmed by the engineer):** in the integrated top the CDC FIFO head stays occupied until the Rx handler pops it in POP, after the store (`rxh:1017-1021`, `cdc:386,448-449`), and the CDC empty flag follows the pop by at least one clock; so with the current connection the FIFO reads empty only when the handler is in IDLE, and the review's window "FIFO empty while rxh writes the element" does not occur at system level. The unit test shows the handler's own defect (the pulse is not remembered); the HDS contract (step 3: idle term in the condition) is missing structurally. Proposal: keep BUG-203 as a structural RTL/HDS-consistency defect (severity Medium instead of High) and fix it with BUG-213; the reclassification is for the engineer to decide and is not written into the bug report. |
| Requirement clauses | HDS 10.10 step 3 and the concrete example (rxh writing an element while the FIFO is empty) - **covered** structurally. Step 2 (drain while busy) - BUG-213. |
| Similar-bug sweep | `similar.txt` (`i_rx_fifo_empty_bus`, `i_tx_hsk_idle_bus`, `o_idle_bus`): the Tx side `i_tx_hsk_idle_bus = w_idle_bus` (`top:1176`) is the TXH idle; HDS asks for "Tx CDC-idle and Tx-handler-idle"; the Tx CDC handshake idle is not in the term - **checked**: `m_canfd_txh.o_idle_bus` is low in SEND and RESULT (`txh:811`), i.e. for the whole frame/result handshake, so the Tx CDC is idle when TXH is idle - not a defect (HDS wording to align: "TXH idle implies the Tx CDC handshake idle"). |
| Change | BUG-213 (a): `top:1175` `.i_rx_fifo_empty_bus (w_rx_fifo_empty_bus & w_rxh_idle_bus)`; BUG-213 (c): `reg_srst_pend` in `m_canfd_rxh`. |
| Side effects | See BUG-213. With (a) the reset waits one more clock in the rare case of a pop pulse (`o_idle_bus` excludes `reg_rx_frame_pop`) - none. |
| Behavior choices for the engineer | D-213b (keep the pend latch); reclassification proposal above (R-004: engineer decides). |
| Documents | HDS 10.10 step 3 Tx part: "the Tx CDC handshake is idle whenever `m_canfd_txh.o_idle_bus` is 1, so the top uses `o_idle_bus` alone". Bug report. |
| Stimulus / oracle / coverage | `tb_b2_rxh.sv` CASE 203. |
| Testcases (<= 5) | 1 `b2_rxh_203` fail-before/pass-after; 2 `tb_sys_srst`; 3 `tb_sys_prot`. |
| Files to change | with BUG-213. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL; D-213b keep the pend latch; severity stays High.

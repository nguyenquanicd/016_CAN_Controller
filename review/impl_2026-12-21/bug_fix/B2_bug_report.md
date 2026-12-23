# CAN FD Controller - bug report of the implementation review 2026-12-21, batch B2

| Item | Value |
|---|---|
| Document | `review/impl_2026-12-21/bug_fix/B2_bug_report.md` |
| IP | 016_CAN_Controller |
| Version | 0.2 |
| Date | 2026-12-22 |
| Status | Fixed - committed on fix/impl-2026-12-21 |
| Author | Claude (review), decisions by Nguyen Quan |

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-201 | Tx event FIFO `fill` not updated when a software acknowledge coincides with an e | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-202 | Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-203 | Soft-reset pulse is lost when the Rx handler is busy | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-204 | Overwrite mode: generation number is written after the data, so a torn read can  | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-205 | Filter walk never ends for `sf_num` above 128 | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-206 | Request/cancel bits of Tx buffers above `TXBUF_MAX` can never be cleared and blo | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-207 | Completed or cancelled buffer is read again because the CSR clears the request o | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-208 | A cancel bit written for a buffer without a pending request stays set and cancel | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-209 | Rx buffer new-data: hardware set overwrites a simultaneous software write-1-to-c | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |
| BUG-210 | Local range rejection has no bubble: the same rejected request is granted again | Low | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-211 | Tx arbitration key uses bits [17:0] of base-frame identifiers | Low | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-212 | Automatic enable of the message RAM watchdog has no effect | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-213 | Soft-reset drain, Rx-handler idle and `ovr` of HDS 10.10 are not implemented | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-214 | Soft reset does not clear the Rx buffer new-data flags | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-215 | No elaboration-time parameter check; invalid `TXH_PIPE_STAGES` silently disables | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |
| BUG-216 | Unused payload bytes in the last fetched word of a Tx element are not cleared | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-217 | A merged window does not arbitrate by priority | High | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-218 | Message RAM watchdog and ECC flags are not built for the safety-level presets | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |
| BUG-219 | Tx done/cancel-done/fail: a hardware set overwrites a simultaneous software write-1-to-clear | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |
| BUG-220 | A cancelled periodic Tx buffer keeps a stale request clear: later software requests of it are erased | Medium | RTL defect | Fix RTL | Fix RTL | Fixed - committed on fix/impl-2026-12-21 |

## 2. Summary

Bugs: 20 (BUG-201 to BUG-220). Fixed - awaiting regression: 17 (BUG-201 to 208, 210 to 214, 216 to 218, 220). Fixed in B2, awaiting batch B4: 3 (BUG-209 and BUG-219 CSR access, BUG-215 top parameter check). Open: 0. Version 0.2 (phase B, 2026-12-22). Decisions recorded by Nguyen Quan on 2026-12-22 ("fix all RTL bugs; update the HDS so that RTL and HDS agree").

Phase B verification (2026-12-22, uncommitted worktree): unit regression 65 of 67 in WSL (Verilator 5.054; FAIL param_elab = no yosys in WSL, PASS on Windows with 0 findings in 35 configurations; FAIL b2_rxh_209 = awaiting B4). System builds, all PASS: tb_sys_srst, fifo (after the BUG-204 expectation update), flt, prot, arb, fd, saf, tt, ttw, e2e, lbkfd, safev, saf_a, saf_b, saf_c, dma, ttr, ttb, ttm, ttg, tout (21). tb_txh_pipeline PIPE 0/1/2 PASS, negative 17/17, run_txh_functions 0 mismatches. Lint: 5 new PINCONNECTEMPTY only (outputs open until B4); slang 0/0.

## 3. Bugs

### BUG-201 Tx event FIFO `fill` not updated when a software acknowledge coincides with an event push

| Field | Value |
|---|---|
| ID | BUG-201 |
| Title | Tx event FIFO `fill` not updated when a software acknowledge coincides with an event push |
| Review ID | PB-23 (vlsit_impl_2026-12-21.md, local PB-D-01), severity High, confidence FACT |
| Testcase | Directed test: fill the Tx event FIFO with 3 events, send a 4th frame with EFC set while a `txe_ack` of 3 entries is written exactly in the clock of the third event-word acknowledge; compare `cfd_txe_sts.fill` with `pidx-gidx`. A formal property `fill == (pidx-gidx) mod num (+num if full)` shows it too. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_201` config `default_vl5054` seed 1, run BUG-201_before_1 FAIL (ledger `BUG-201/runs.json`) |
| Symptom | `w_event_pop_valid && w_event_push` is true. The two update branches are `if (pop && !push) fill <= fill - pop_count; else if (push && !pop) fill <= fill + 1;` so neither executes and `reg_txe_fill` keeps its old value. In the same clock `reg_txe_gidx` moves by `pop_count` (`:1080-1084`) and `reg_txe_pidx` moves by 1 (`:1580-1583`), so `fill` is larger than the real occupancy by `pop_count - 1` for the rest of the run (no self-correction). |
| Expected | `fill_new = fill + 1 - pop_count` (HDS 10.12.5: "FIFO status registers of an Rx FIFO", REQ-MSG-008; 10.11.5 index/fill semantics). |
| Root-cause analysis | `rtl/m_canfd_txh.sv:1086-1089` (inputs `:791-799`). Trigger: `PARA_CANFD_TXEVT_EN=1`; the third word of a Tx event is acknowledged by the Message RAM (`w_event_push`, state EVT_W2_WAIT, ack, no error) in the same BUS clock in which `cfd_txe_ack.ack_go` is seen with a valid index that frees `pop_count >= 2` entries (the one-clock `ack_go` pulse of a multi-entry acknowledge, or a DMA acknowledge, hits the one-clock push). |
| Evidence | before: `BUG-201_before_1` FAIL; after: `BUG-201_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Replace the two branches with one update: `if (w_event_pop_valid // w_event_push) reg_txe_fill <= reg_txe_fill + 6'(w_event_push) - (w_event_pop_valid ? w_event_pop_count : 6'd0);` |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (one fill update `fill + push - pop_count`; watermark/full events use the new value). HDS: none (RTL now matches 10.12.9/REQ-MSG-008). Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-202 Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock

| Field | Value |
|---|---|
| ID | BUG-202 |
| Title | Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock |
| Review ID | PB-24 (vlsit_impl_2026-12-21.md, local PB-D-02), severity High, confidence FACT |
| Testcase | Directed test with a frame injected so that `o_rx_frame_valid_bus` rises in the clock of `w_soft_rst_pulse_bus` with non-zero indexes; check `cfd_rxf0_sts` after the reset. SVA: `w_soft_rst_pulse_bus /=> (rxf0_gidx==0 && rxf0_pidx==0 && rxf0_fill==0)`. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_rxh_202` config `default_vl5054` seed 1, run BUG-202_before_1 FAIL (ledger `BUG-202/runs.json`) |
| Symptom | In IDLE the case `4'b1???` is taken (`i_srst_req_bus=1`); because `w_rx_frame_take` is also 1 the first `if` branch runs (`reg_rx_frame_pop <= 1`) and the `else` branch with the reset of `gidx/pidx/fill` and `flt_peak` is skipped. The pulse is not remembered (the Tx handler has `reg_srst_pend`, the Rx handler has nothing equivalent), `soft_rst` is cleared by `o_soft_rst_done_bus`, and the Rx FIFO state stays as before the reset. |
| Expected | The soft reset clears the Rx FIFO get/put indexes and fill levels (HDS 10.10 "What is reset", 10.11.7). |
| Root-cause analysis | `rtl/m_canfd_rxh.sv:601-618`; `rtl/m_canfd_rst.sv:136-142`; `rtl/m_canfd_top.sv:1175-1176,1839`. Trigger: Software sets `cfd_srst.soft_rst` while frames are arriving. The reset FSM leaves DRAIN when the CDC FIFO is empty and the Tx handler is idle, and issues a one-clock pulse; a received frame reaches the BUS side (valid) in exactly that clock. |
| Evidence | before: `BUG-202_before_1` FAIL; after: `BUG-202_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | In the `4'b1???` branch always perform the index/fill/peak reset and, independently, set `reg_rx_frame_pop` when `w_rx_frame_take` is true; or add a `reg_srst_pend` register as in `m_canfd_txh` and reset when the handler is IDLE and no store is running. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_rxh.sv (reg_srst_pend; the reset branch runs before and independent of a frame take). HDS: 10.10. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-203 Soft-reset pulse is lost when the Rx handler is busy

| Field | Value |
|---|---|
| ID | BUG-203 |
| Title | Soft-reset pulse is lost when the Rx handler is busy |
| Review ID | PB-33 (vlsit_impl_2026-12-21.md, local PB-E-01), severity High, confidence FACT |
| Testcase | simulation with a received frame in flight: set soft_rst when the CDC FIFO has just become empty and rxh is in a RAM write state; check rxf0_sts after soft_rst clears. Or add an SVA: o_soft_rst_pulse_bus -> m_canfd_rxh o_idle_bus. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_rxh_203` config `W2_vl5054` seed 1, run BUG-203_before_1 FAIL (ledger `BUG-203/runs.json`) |
| Symptom | FACT for the structure: the DRAIN to PULSE condition is i_rx_fifo_empty_bus && i_tx_hsk_idle_bus, with i_rx_fifo_empty_bus connected to the CDC FIFO-empty signal only; rxh o_idle_bus is not in the condition. rxh evaluates i_srst_req_bus only in its IDLE state (rxh.sv:601, the only place where the pulse affects the state); in any other state the one-clock pulse is ignored, and unlike m_canfd_txh (reg_srst_pend, txh.sv:1031-1032) the rxh does not remember it. The FSM still returns to IDLE and o_soft_rst_done_bus clears soft_rst. The rxh has no busy input either, so during DRAIN it keeps storing frames instead of draining and discarding them. INFERENCE for the timing: the window is the whole message RAM write time of a frame (up to many cycles for 64 byte frames) after the FIFO pop. |
| Expected | HDS 10.10 step 3 and the concrete example (line 1999): the pulse waits for the Rx FIFO empty and m_canfd_rxh o_idle_bus=1; step 2: rxh drains and discards frames while busy; the pulse resets the Rx handler. |
| Root-cause analysis | rtl/m_canfd_rst.sv:137; rtl/m_canfd_top.sv:1175-1176, 1839, 1848; rtl/m_canfd_rxh.sv:459, 601-612. Trigger: software sets soft_rst while Rx traffic is present; the last frame of the CDC FIFO is taken by m_canfd_rxh, so the FIFO reads empty while rxh is still writing the Rx element to the message RAM; txh is idle. |
| Evidence | before: `BUG-203_before_1` FAIL; after: `BUG-203_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | in the top connect `.i_rx_fifo_empty_bus (w_rx_fifo_empty_bus & w_rxh_idle_bus)` as HDS 10.10 describes; add an `i_srst_busy_bus` input to m_canfd_rxh so that while busy it takes the frame from the FIFO, pops it and sets ovr without storing it (as the HDS step 2 says); alternatively register the pulse in rxh like reg_srst_pend of txh. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_rxh.sv (pulse kept in reg_srst_pend until IDLE); rtl/m_canfd_top.sv (`i_rx_fifo_empty_bus` of m_canfd_rst = FIFO empty AND `w_rxh_idle_bus`). HDS: 10.10. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-204 Overwrite mode: generation number is written after the data, so a torn read can go unnoticed

| Field | Value |
|---|---|
| ID | BUG-204 |
| Title | Overwrite mode: generation number is written after the data, so a torn read can go unnoticed |
| Review ID | PB-25 (vlsit_impl_2026-12-21.md, local PB-D-03), severity High, confidence INFERENCE |
| Testcase | Directed test with a RAM model that lets a reader sample word 1, one data word, and word 1 again at each point of the store; or a formal property that between the first write of data word k of element e and the end of the store the generation field of element e differs from its value before the store. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_rxh_204` config `default_vl5054` seed 1, run BUG-204_before_1 FAIL (ledger `BUG-204/runs.json`) |
| Symptom | The store writes the data words (`STORE_DATA_*`), then the time stamp, then word 1 (which carries the new generation), then word 0. While the data words are being rewritten word 1 still carries the old generation. A reader that read word 1 before the first data write, and reads word 1 again before the new word 1 is written, sees the same generation and accepts mixed old/new data. The window is the time of the data and time-stamp writes (up to 17 words x (4+W) clocks). |
| Expected | HDS 10.11.5 "Overwrite hazard": software reads word 1 first and again after the data; a different generation means the element was overwritten (REQ-MSG-012: "so that software can detect an element that changed while it was read"). |
| Root-cause analysis | `rtl/m_canfd_rxh.sv:860-1015` (store order), `:776,806` (generation). Trigger: Rx FIFO in overwrite mode (`ovw=1`) full; software or DMA reads the oldest element (word 1, then the data, then word 1 again) while the hardware stores the next frame into that element. |
| Evidence | before: `BUG-204_before_1` FAIL; after: `BUG-204_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | For a store into a full overwrite FIFO use a seqlock: first write word 1 with `generation+1` (odd = "in update"), then the data words, time stamp and word 0, finally word 1 again with `generation+2`; document that software discards odd generation values. Alternative (waive): document that overwrite mode needs software to stop reading at the get index. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_rxh.sv (STORE_MARK_ISSUE/WAIT: odd generation mark before the data for overwrite FIFO and buffers; generation +2 per write). HDS: 10.11.5, section 9 Rx word 1, REQ-MSG-012. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-205 Filter walk never ends for `sf_num` above 128

| Field | Value |
|---|---|
| ID | BUG-205 |
| Title | Filter walk never ends for `sf_num` above 128 |
| Review ID | PB-26 (vlsit_impl_2026-12-21.md, local PB-D-04), severity Medium, confidence FACT |
| Testcase | Directed test with `sf_num=200`, an all-disabled list and one received frame; observe `flt_busy` stuck. A property `flt_busy` high for more than `(sf_num_limit)*(2+W)+K` clocks fails. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_rxh_205` config `default_vl5054` seed 1, run BUG-205_before_1 FAIL (ledger `BUG-205/runs.json`) |
| Symptom | `reg_filter_count` = `sf_num` (8 bits) but `reg_filter_idx` is 7 bits: `{1'b0,idx}+8'd1 >= count` is false for idx 0..127 and `reg_filter_idx + 7'd1` wraps from 127 to 0. The walk keeps reading the first 128 elements again and again (FILTER_ISSUE0 .. FILTER_EVAL loop) and never reaches SEL/POP. |
| Expected | REQ-MSG-003 allows up to 128 standard elements; an out-of-range count must not stop the receive path. |
| Root-cause analysis | `rtl/m_canfd_rxh.sv:236-237,659,740,749`; `rtl/csr/m_vlsit_csr_canfd.sv:4040`. Trigger: `cfd_sf_cfg.sf_num` written with 129..255 (the field is 8 bits, documented limit 0..128, written while INIT=1, no clamp) and a received base frame that matches no standard filter element. |
| Evidence | before: `BUG-205_before_1` FAIL; after: `BUG-205_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Clamp in `m_canfd_rxh` (`reg_filter_count <= (sf_num > 8'd128) ? 8'd128 : sf_num`) or make `reg_filter_idx` 8 bits; also clamp at the CSR with `cfg_fix` like the other scalar fields. Same for `ef_num` (limit 64) for consistency. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_rxh.sv (w_sf_num_eff = min(sf_num,128), w_ef_num_eff = min(ef_num,64)); the top clamp + cfg_fix is B4 BUG-410. HDS: 10.11.7. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-206 Request/cancel bits of Tx buffers above `TXBUF_MAX` can never be cleared and block sleep

| Field | Value |
|---|---|
| ID | BUG-206 |
| Title | Request/cancel bits of Tx buffers above `TXBUF_MAX` can never be cleared and block sleep |
| Review ID | PB-27 (vlsit_impl_2026-12-21.md, local PB-D-05), severity Medium, confidence FACT |
| Testcase | With `TXBUF_MAX=8` write bit 20 of `cfd_txb_req`; check that `reg_txreq_pend_bus` stays 1 and that a soft reset does not clear the bit. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_206` config `TXBUF_MAX8_vl5054` seed 1, run BUG-206_before_1 FAIL (ledger `BUG-206/runs.json`) |
| Symptom | The CSR registers are 32 bits wide and not masked. The Tx handler loops only to `TXBUF_MAX` for the request scan, cancel scan and soft-reset clear, so the bit is never served, cancelled or cleared. `reg_txreq_pend_bus <= /w_cfd_txb_req_req` (all 32 bits) stays 1. |
| Expected | The logic and the state of buffers above the limit shall not exist (REQ-MSG-020; HDS 10.12.1); a pending request refuses sleep only for an existing request (10.15.3). |
| Root-cause analysis | `rtl/m_canfd_top.sv:924-925,1150,3002-3005`; `rtl/m_canfd_txh.sv:398-409,426,1119-1123`. Trigger: `PARA_CANFD_TXBUF_MAX < 32` (e.g. 8); software writes `cfd_txb_req` (or `cfd_txb_cancel`/`cfd_txb_trtx`) with a bit number >= `TXBUF_MAX` (a driver using a fixed 32-buffer layout). |
| Evidence | before: `BUG-206_before_1` FAIL; after: `BUG-206_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Mask `cfd_txb_req`, `cancel`, `trtx`, `per` (inputs of `m_canfd_txh`, `reg_txreq_pend_bus`) with `{32{1'b1}} >> (32-TXBUF_MAX)` at the top or ignore the writes in the CSR from `feat1.txbuf_max`; clear all 32 bits in the soft-reset loops. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (LPARA_TXBUF_MASK, hw clear of bits above the limit, new output o_tx_req_pend_bus); rtl/m_canfd_top.sv (reg_txreq_pend_bus from o_tx_req_pend_bus). HDS: 10.12.1, 10.15.3. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-207 Completed or cancelled buffer is read again because the CSR clears the request one clock late

| Field | Value |
|---|---|
| ID | BUG-207 |
| Title | Completed or cancelled buffer is read again because the CSR clears the request one clock late |
| Review ID | PB-28 (vlsit_impl_2026-12-21.md, local PB-D-06), severity Medium, confidence FACT |
| Testcase | Directed test: send one frame without EFC and watch `o_tx_ram_req` after the result (expect no access before the next real fetch); SVA-018 extended with "no Message RAM request for a buffer whose request bit is 0 or whose clear is pending". |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_207` config `default_vl5054` seed 1, run BUG-207_before_1 FAIL (ledger `BUG-207/runs.json`) |
| Symptom | `o_req_hw_we` reaches the CSR in C1 and the register changes at the end of C1, so in C1 `i_cfd_txb_req_req[idx]` is still 1 while `reg_cache_valid[idx]` is 0. `f_first_uncached_request` returns `idx`, the IDLE case `6'b00001?` starts CACHE_W0_REQ for the buffer that was just sent, and the real next selection waits for two header reads (about 7+W clocks), ending in the `default` branch because the request has fallen (`:1313`). The cancel path behaves the same way with `req & creq` still 1: the cancel is executed twice (second `cdn` set, second `tx_can` pulse, second clear-pending). |
| Expected | After the result "scan all candidates and fetch the winner" immediately (10.12.5 table); no access for a buffer without a request. |
| Root-cause analysis | `rtl/m_canfd_txh.sv:641-642,1098-1101,1137-1169,1415-1423,1861-1863` (clear pending), `:1060-1068`; `rtl/csr/m_vlsit_csr_canfd.sv:4614-4624`. Trigger: Any frame that ends with request clear and without a Tx event (EFC=0, or a cancelled buffer): the success branch sets `reg_req_clear_pending[idx]` and `reg_cache_valid[idx] <= 0` in clock E0, state IDLE in the next clock C1. |
| Evidence | before: `BUG-207_before_1` FAIL; after: `BUG-207_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Mask the vectors given to the scans with the pending clears: `f_first_uncached_request(i_cfd_txb_req_req & ~reg_req_clear_pending, ...)` and `f_first_pending_cancel(req & ~reg_req_clear_pending, creq & ~reg_cancel_clear_pending)`; the same mask belongs into the pipeline signature. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (w_req_eff/w_creq_eff mask pending clears in every scan, cache, pipeline and TT path). HDS: 10.12.9. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-208 A cancel bit written for a buffer without a pending request stays set and cancels the next request

| Field | Value |
|---|---|
| ID | BUG-208 |
| Title | A cancel bit written for a buffer without a pending request stays set and cancels the next request |
| Review ID | PB-29 (vlsit_impl_2026-12-21.md, local PB-D-07), severity Medium, confidence FACT |
| Testcase | Directed test: write `creq[3]` with `req[3]=0`, then write the element and `req[3]`; the frame must be sent. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_208` config `default_vl5054` seed 1, run BUG-208_before_1 FAIL (ledger `BUG-208/runs.json`) |
| Symptom | `f_first_pending_cancel` needs `req & creq` and the only hardware clear of `creq` is `reg_cancel_clear_pending`, which is set from cancel/late-cancel branches only and is cleared whenever `req` and `per` are 0 (`:1065-1066`). So `creq[n]` stays 1; when `req[n]` is set the next IDLE scan takes the cancel branch (priority above the cache and selection), clears the request and sets `cdn` without any transmission. |
| Expected | HDS 10.12.9: a cancellation clears a request before the commit point; CSR note (HDS:2662) says `creq` is cleared "when the frame ended or the cancellation is done"; a cancel of a buffer with no request should not outlive the request. |
| Root-cause analysis | `rtl/m_canfd_txh.sv:398-409,1060-1070,1137-1153`; `rtl/csr/m_vlsit_csr_canfd.sv:4639-4640`. Trigger: Software writes `cfd_txb_cancel.creq[n]=1` when `req[n]=0` (the frame just completed, or no request yet), then later sets `req[n]`. |
| Evidence | before: `BUG-208_before_1` FAIL; after: `BUG-208_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Set `reg_cancel_clear_pending[n]` also when `creq[n] && !req[n] && !per[n]` and no late-cancel latch is needed, so the hardware clears a cancel bit of an idle buffer (document in HDS the rule "cancel of a buffer without request is ignored"). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (clean loop clears a cancel bit without request, period or active frame). HDS: 10.12.9. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-209 Rx buffer new-data: hardware set overwrites a simultaneous software write-1-to-clear

| Field | Value |
|---|---|
| ID | BUG-209 |
| Title | Rx buffer new-data: hardware set overwrites a simultaneous software write-1-to-clear |
| Review ID | PB-30 (vlsit_impl_2026-12-21.md, local PB-D-08), severity Medium, confidence FACT |
| Testcase | Directed test writing W1C in the clock of `o_rxb_nd0_hw_we`; the unit `tb_rxh_nd_pair` checks only the value of `hw_wdata` and not this interaction. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_rxh_209` config `default_vl5054` seed 1, run BUG-209_before_1 FAIL (ledger `BUG-209/runs.json`) |
| Symptom | `hw_wdata = newd / set` uses the register value before the software clear and the CSR gives "hardware update wins" (`w_cfd_rxb_nd0_newd_nxt = hw_we ? hw_wdata : (sw clear ...)`), so the bits cleared by software in that clock (any bit, not only the set one) come back. |
| Expected | A software clear of a read buffer is final; a set only changes the bit that the store sets (HDS 10.11.5: "Software clears the flag by writing 1 after it has read the buffer"). |
| Root-cause analysis | `rtl/m_canfd_rxh.sv:476-479`; `rtl/csr/m_vlsit_csr_canfd.sv:4521-4523`. Trigger: Software clears a new-data bit (W1C write to `cfd_rxb_nd0/nd1`) in the clock in which `reg_rxb_nd*_set` (one clock after a dedicated-buffer store) is non-zero. |
| Evidence | before: `BUG-209_before_1` FAIL; After run FAILS as expected until the B4 CSR regeneration (1/40 trials as before); no pass-after yet. Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Give the CSR a set vector and compute `next = (reg & ~(sw_w1c_mask)) / set` (set wins only for its own bits) instead of loading `newd / set`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_rxh.sv (per-bit set vectors o_cfd_rxb_nd*_set and soft-reset clear o_rxb_nd_srst_clr_bus available); CSR access "w1c with per-bit hardware set" to be generated by B4 (csr_change_for_B4.md). HDS: 10.11.5. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |

### BUG-210 Local range rejection has no bubble: the same rejected request is granted again

| Field | Value |
|---|---|
| ID | BUG-210 |
| Title | Local range rejection has no bubble: the same rejected request is granted again |
| Review ID | PB-31 (vlsit_impl_2026-12-21.md, local PB-D-09), severity Low, confidence FACT |
| Testcase | Unit test of `m_canfd_mram` with a constant `i_rx_req` and an out-of-range address held for two clocks: count `o_rx_ack` pulses and `o_ram_flt_event`. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_mram_210` config `AW10_vl5054` seed 1, run BUG-210_before_1 FAIL (ledger `BUG-210/runs.json`) |
| Symptom | The first grant rejects the request in IDLE and registers the client acknowledge with `err` for the next clock, but the state stays IDLE and the client still holds its request in that clock (it clears it when it sees the acknowledge). The arbiter grants the same client again (the pointer has only moved to the next client, no other client requests) and rejects it again: `o_ram_flt_event` pulses twice and the client receives a second acknowledge with `err` one clock later. |
| Expected | Active request stable until the client acknowledge; one completion per request (REQ-MSG-022, HDS 10.5). |
| Root-cause analysis | `rtl/m_canfd_mram.sv:354-378` (compare `:379-386`, `:470-474`). Trigger: A client (the Rx handler for a filter-list read; the TT client) presents an address above `2^AW`. |
| Evidence | before: `BUG-210_before_1` FAIL; after: `BUG-210_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | In the rejection branch go to `ENUM_STATE_BUBBLE` (as for an external completion). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_mram.sv (BUBBLE state after a local range rejection). HDS: 10.5 (internal client arbitration). Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-211 Tx arbitration key uses bits [17:0] of base-frame identifiers

| Field | Value |
|---|---|
| ID | BUG-211 |
| Title | Tx arbitration key uses bits [17:0] of base-frame identifiers |
| Review ID | PB-32 (vlsit_impl_2026-12-21.md, local PB-D-10), severity Low, confidence INFERENCE |
| Testcase | Directed test with base id `0x123` and `header0[17:0]=0x3FFFF` against extended `0x123<<18 / 0`. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_211` config `default_vl5054` seed 1, run BUG-211_before_1 FAIL (ledger `BUG-211/runs.json`) |
| Symptom | The key is `{id[28:0], xtd}` taken unmasked, so such a base frame can lose against an extended frame with the same base identifier and a smaller extension, or lose against another base frame with the same 11-bit identifier in a way that differs from the bus. |
| Expected | A base frame wins against an extended frame with the same base identifier (HDS section 9 / 10.12.3). The element rule "bits [17:0] are zero" is a software obligation (HDS section 9 Rx word 0, "As Rx word 0" for Tx). |
| Root-cause analysis | `rtl/m_canfd_txh.sv:530-531`, `:512-514`. Trigger: A buffer with XTD=0 whose `header0[17:0]` is not zero (software leaves bits in the unused field). |
| Evidence | before: `BUG-211_before_1` FAIL; after: `BUG-211_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | In `gen_hdr_flat` use `hdr0[30] ? hdr0[28:0] : {hdr0[28:18], 18'd0}`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (base-frame key uses identifier bits 28:18 only). HDS: 10.12.3, section 9 Tx word 0. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-212 Automatic enable of the message RAM watchdog has no effect

| Field | Value |
|---|---|
| ID | BUG-212 |
| Title | Automatic enable of the message RAM watchdog has no effect |
| Review ID | PB-38 (vlsit_impl_2026-12-21.md, local PB-F-02), severity Medium, confidence FACT |
| Testcase | Read `m_canfd_mram.sv:227` and the i_wdt_en connection; a directed test with AUTO_MASK=2, WDT built, a RAM that never acknowledges and no register write. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_top_212` config `WDT_EN1_LEVEL0_vl5054` seed 1, run BUG-212_before_1 FAIL (ledger `BUG-212/runs.json`) |
| Symptom | FACT. w_wdt_active = (WDT_EN == 1) & i_wdt_en and the top drives i_wdt_en from the register bit alone. m_canfd_safe enables the flag with run_en / (AUTO_MASK & ~auto_off) but the counter does not use that term, so after reset the watchdog counter does not run and ram_wdt can never rise until software writes wdt_en. The clk, txc and trg producers do apply the mask (`m_canfd_top.sv:2492`, `:2537`, `:2540`). |
| Expected | REQ-SAFE-011: a mechanism with its bit in AUTO_MASK has its run-time enable at 1 from reset release. |
| Root-cause analysis | `m_canfd_mram.sv:227`, `m_canfd_top.sv:2054`. Trigger: PARA_CANFD_SAF_AUTO_MASK[1] = 1 (WDT) with the register bit cfd_mram_wdt.wdt_en = 0, reset state. |
| Evidence | before: `BUG-212_before_1` FAIL; after: `BUG-212_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Drive i_wdt_en with `w_cfd_mram_wdt_wdt_en / (PARA_CANFD_SAF_AUTO_MASK[1] & ~w_cfd_saf_ctrl_auto_off)` in the top, as is done for the clock monitor. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_mram.sv (new input i_wdt_auto_en, w_wdt_active = build & (wdt_en | auto_en)); rtl/m_canfd_top.sv (connection AUTO_MASK[1] & ~auto_off). HDS: 18.3.3. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-213 Soft-reset drain, Rx-handler idle and `ovr` of HDS 10.10 are not implemented

| Field | Value |
|---|---|
| ID | BUG-213 |
| Title | Soft-reset drain, Rx-handler idle and `ovr` of HDS 10.10 are not implemented |
| Review ID | F-35 (vlsit_impl_2026-12-21.md, local F-D-02), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_rxh_203` config `W2_vl5054` seed 1, run BUG-213_before_1 FAIL (ledger `BUG-213/runs.json`) |
| Symptom | The HDS says that while `srst_busy` is high the Rx handler drains and discards completed frames and sets `ovr`, "Rx storage is blocked", and that the reset FSM waits for `m_canfd_rxh.o_idle_bus` (combined into `i_rx_fifo_empty_bus`). In the RTL `i_rx_fifo_empty_bus` is the CDC FIFO empty flag only, `w_rxh_idle_bus` is used only for the clock-stop quiet flag (`top:3404`), `i_tx_hsk_idle_bus` is the Tx handler idle only, the Rx handler gets no busy input, stores arriving frames normally during DRAIN (they are then lost by the reset without `ovr`) and sees only the one-clock pulse. The empty flag implies idle in practice because the FIFO entry is freed last, so the idle wait is hidden, but the discard rule, the `ovr` flag and the blocked storage are missing; PB-24 is a consequence. |
| Expected | The HDS says that while `srst_busy` is high the Rx handler drains and discards completed frames and sets `ovr`, "Rx storage is blocked", and that the reset FSM waits for `m_canfd_rxh.o_idle_bus` (combined into `i_rx_fifo_empty_bus`). In the RTL `i_rx_fifo_empty_bus` is the CDC FIFO empty flag only, `w_rxh_idle_bus` is used only for the clock-stop quiet flag (`top:3404`), `i_tx_hsk_idle_bus` is the Tx handler idle only, the Rx handler gets no busy input, stores arriving frames normally during DRAIN (they are then lost by the reset without `ovr`) and sees only the one-clock pulse. The empty flag implies idle in practice because the FIFO entry is freed last, so the idle wait is hidden, but the discard rule, the `ovr` flag and the blocked storage are missing; PB-24 is a consequence. |
| Root-cause analysis | HDS 10.10 steps 1-3 (spec lines 1989-1991, 1999); `rtl/m_canfd_top.sv:1175-1176,1244,1839`; `rtl/m_canfd_rst.sv:136-139`; `rtl/m_canfd_rxh.sv:598-618`. Trigger: - |
| Evidence | before: `BUG-213_before_1` FAIL; after: `BUG-213_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Give `m_canfd_rxh` the `srst_busy` input; while busy take frames with `ovr` pulse and no storage; connect `w_rxh_idle_bus` into the empty condition; latch the pulse (PB-24). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_rxh.sv (drain discard while i_srst_busy_bus, o_rx_drain_ovr_bus, e2e latch blocked); rtl/m_canfd_top.sv (rst `i_rx_fifo_empty_bus` AND rxh idle; connections; ovr hw_we OR drain). HDS: 10.10, 10.11.6. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-214 Soft reset does not clear the Rx buffer new-data flags

| Field | Value |
|---|---|
| ID | BUG-214 |
| Title | Soft reset does not clear the Rx buffer new-data flags |
| Review ID | F-36 (vlsit_impl_2026-12-21.md, local F-D-03), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_rxh_214` config `default_vl5054` seed 1, run BUG-214_before_1 FAIL (ledger `BUG-214/runs.json`) |
| Symptom | The reset branch of the Rx handler resets indexes, fill and peak only; the new-data bits live in the CSR and have no soft-reset input; generation memories are not reset either (harmless). |
| Expected | The reset branch of the Rx handler resets indexes, fill and peak only; the new-data bits live in the CSR and have no soft-reset input; generation memories are not reset either (harmless). |
| Root-cause analysis | HDS 10.10, 10.11.7 ("clears ... the new-data flags"); `rtl/m_canfd_rxh.sv:473-479,601-617`; `rtl/csr/m_vlsit_csr_canfd.sv:4521-4531` (only the register reset clears `newd`). Trigger: - |
| Evidence | before: `BUG-214_before_1` FAIL; after: `BUG-214_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Add a hardware clear of `cfd_rxb_nd0/nd1.newd` on the soft-reset pulse (or document in HDS that flags are kept). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_rxh.sv (one-clock clear of nd0/nd1 and hp_vld after the soft reset; new outputs o_cfd_hpm_sts_hp_vld_hw_we/_wdata); rtl/m_canfd_top.sv (hp_vld CSR connection). HDS: 10.10. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-215 No elaboration-time parameter check; invalid `TXH_PIPE_STAGES` silently disables Tx

| Field | Value |
|---|---|
| ID | BUG-215 |
| Title | No elaboration-time parameter check; invalid `TXH_PIPE_STAGES` silently disables Tx |
| Review ID | F-38 (vlsit_impl_2026-12-21.md, local F-D-05), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `elab_illegal_params` config `full_vl5054` seed 1, run BUG-215_before_1 FAIL (ledger `BUG-215/runs.json`) |
| Symptom | REQ-PARAM-002 requires illegal combinations (for example TXBUF_MAX outside 1..32, TS_W not 16/32) to stop elaboration with `$error` in a generate-if; none exists in the files of this group (and none was found in the whole `rtl/` tree). For `PARA_CANFD_TXH_PIPE_STAGES` > 2 the generate branch `gen_pipe_invalid` ties the candidate to 0, so the IP builds but never transmits; `RXFIFO_NUM`, `RXF_MAX`, `RXBUF_MAX`, `TXE_MAX`, `MRAM_AW`, `DATA_MAX` are not range-checked either. |
| Expected | REQ-PARAM-002 requires illegal combinations (for example TXBUF_MAX outside 1..32, TS_W not 16/32) to stop elaboration with `$error` in a generate-if; none exists in the files of this group (and none was found in the whole `rtl/` tree). For `PARA_CANFD_TXH_PIPE_STAGES` > 2 the generate branch `gen_pipe_invalid` ties the candidate to 0, so the IP builds but never transmits; `RXFIFO_NUM`, `RXF_MAX`, `RXBUF_MAX`, `TXE_MAX`, `MRAM_AW`, `DATA_MAX` are not range-checked either. |
| Root-cause analysis | `rtl/` has no `$error`/`$fatal` (searched); HDS REQ-PARAM-002, TEST-030; `rtl/m_canfd_txh.sv:734-737`. Trigger: - |
| Evidence | before: `BUG-215_before_1` FAIL; after: `BUG-215_after_1` PASS (same test/config/seed). elab_215_after_5054.log: 11 of 13 illegal values now rejected; TS_W=24 and SAF_LEVEL=3 need the top block of B4. Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Add generate-if `$error` checks in `m_canfd_top` for every range in HDS section 8 and for `TXH_PIPE_STAGES` in 0..2. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv, rtl/m_canfd_rxh.sv, rtl/m_canfd_mram.sv ($error generate checks of their own parameters); top cross-parameter block for B4 in BUG-215/top_param_check_for_B4.sv.txt. HDS: section 8 (illegal combinations). Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |

### BUG-216 Unused payload bytes in the last fetched word of a Tx element are not cleared

| Field | Value |
|---|---|
| ID | BUG-216 |
| Title | Unused payload bytes in the last fetched word of a Tx element are not cleared |
| Review ID | F-40 (vlsit_impl_2026-12-21.md, local F-D-07), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_216` config `default_vl5054` seed 1, run BUG-216_before_1 FAIL (ledger `BUG-216/runs.json`) |
| Symptom | Whole words are stored; for a DLC that is not a multiple of 4 (1..3, 5..7) the bytes after the last data byte keep the content of the RAM word. The frame engine sends only the DLC bytes, so the bus is not affected, but the E2E signature and TEST-069 expectations ("zero-fill") see non-zero bytes. |
| Expected | Whole words are stored; for a DLC that is not a multiple of 4 (1..3, 5..7) the bytes after the last data byte keep the content of the RAM word. The frame engine sends only the DLC bytes, so the bus is not affected, but the E2E signature and TEST-069 expectations ("zero-fill") see non-zero bytes. |
| Root-cause analysis | `rtl/m_canfd_txh.sv:1190,1359`; HDS section 9 bundle table, REQ-MSG-021 ("All unused payload bytes and words are zero"). Trigger: - |
| Evidence | before: `BUG-216_before_1` FAIL; after: `BUG-216_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | Mask the last word with `(32'hFFFF_FFFF >> (8*(4 - bytes_mod_4)))` when storing it. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (reg_payload_last_bytes, w_last_word_mask on the last fetched word). HDS: section 9 Tx element data. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-217 A merged window does not arbitrate by priority

| Field | Value |
|---|---|
| ID | BUG-217 |
| Title | A merged window does not arbitrate by priority |
| Review ID | F-72 (vlsit_impl_2026-12-21.md, local F-G-05), severity High, confidence INFERENCE |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_217` config `TT_vl5054` seed 1, run BUG-217_before_1 FAIL (ledger `BUG-217/runs.json`) |
| Symptom | each trigger pushes one descriptor and TXH serves the buffer of the descriptor in list order; a buffer that has no request gets a `ttb_miss` bit although another buffer of the same merged window is served. The HDS says the highest priority pending message of the merged window is sent. tb_sys_ttw checks the arbitration only between two nodes and the order of two buffers. |
| Expected | each trigger pushes one descriptor and TXH serves the buffer of the descriptor in list order; a buffer that has no request gets a `ttb_miss` bit although another buffer of the same merged window is served. The HDS says the highest priority pending message of the merged window is sent. tb_sys_ttw checks the arbitration only between two nodes and the order of two buffers. |
| Root-cause analysis | HDS 10.13.3 (merged arbitrating row); `m_canfd_txh.sv:1045-1057`, `m_canfd_txh.sv:918-922`, `m_canfd_tt.sv:962-987`.. Trigger: - |
| Evidence | before: `BUG-217_before_1` FAIL; after: `BUG-217_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect |
| Proposed action | in a merged window, let TXH select the highest-priority pending buffer among the buffers of the window and set a miss only when none is pending. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (reg_tt_merge_mask, f_select_tt, window tracking reg_tt_win_*; misses only when no frame of the window started). HDS: 10.13.3 (merged arbitrating row). Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-218 Message RAM watchdog and ECC flags are not built for the safety-level presets

| Field | Value |
|---|---|
| ID | BUG-218 |
| Title | Message RAM watchdog and ECC flags are not built for the safety-level presets |
| Review ID | - (found by the similar-bug sweep of BUG-212, fix phase A 2026-12-22) |
| Testcase | `b2_top_218` (`verification/tests/unit/tb_b2_top.sv`, CASE=218, `SAF_WDT_EN=0`, `SAF_LEVEL=1`, `SAF_AUTO_MASK=2`) |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_top_218` config `WDT_EN0_LEVEL1_vl5054` seed 1, run BUG-218_before_1 FAIL (ledger `BUG-212/runs.json`) |
| Symptom | With `PARA_CANFD_SAF_LEVEL` = 1 or 2 and the explicit `PARA_CANFD_SAF_WDT_EN`/`PARA_CANFD_SAF_RAM_EN` = 0, `m_canfd_safe` treats the RAM ECC and watchdog mechanisms as built (preset of section 8), but `u_mram` receives the raw explicit parameters, so its watchdog (`mram:227`) and ECC flag logic (`mram:392-401`) are removed. |
| Expected | HDS section 8 (derived `LPARA_CANFD_SAF_xx`, level 1 preset includes RAM and WDT): every consumer uses the derived build bit. |
| Root-cause analysis | `rtl/m_canfd_top.sv:2041-2042` pass `PARA_CANFD_SAF_WDT_EN` and `PARA_CANFD_SAF_RAM_EN` instead of `LPARA_CANFD_SAF_BUILD[1]` and `[0]` (`top:233`); `m_canfd_safe` computes its own build mask including the preset (`safe:111-114`). |
| Evidence | before: `BUG-218_before_1` FAIL; after: `BUG-218_after_1` PASS (same test/config/seed). Lint (Verilator 5.055 -Wall, sim+syn, run_lint_configs.py options): only new warnings are 5 PINCONNECTEMPTY of the B2 outputs kept open for B4 (lint_diff_after.txt); slang syn 0/0. Full unit regression 2026-12-22 (WSL, Verilator 5.054, log data/agents/fix_B2/logs/full_regr_after1.log): 65 of 67 PASS (51 baseline + 16 B2 tests); the 2 FAILs are param_elab (no yosys in WSL as at baseline; PASS on Windows, 0 findings in 35 configurations) and b2_rxh_209 (awaiting B4). tb_txh_pipeline PIPE 0/1/2 PASS. |
| Classification | RTL defect (top = batch B4 module) |
| Proposed action | Pass `LPARA_CANFD_SAF_BUILD[1]`/`[0]` to `u_mram` (planned with BUG-212). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_top.sv (u_mram PARA_CANFD_SAF_WDT_EN/RAM_EN from LPARA_CANFD_SAF_BUILD[1]/[0]). HDS: 18.3.3. Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

### BUG-219 Tx done/cancel-done/fail: a hardware set overwrites a simultaneous software write-1-to-clear

| Field | Value |
|---|---|
| ID | BUG-219 |
| Title | Tx done/cancel-done/fail: a hardware set overwrites a simultaneous software write-1-to-clear |
| Review ID | - (found by the similar-bug sweep of BUG-209, fix phase A 2026-12-22) |
| Testcase | Not written yet (planned: CSR-in-loop case of `tb_b2_txh.sv`, same method as `b2_rxh_209`) |
| Seed | - |
| Reproduction | Code reading of `m_canfd_txh` done/cdone/fail hw load (same mechanism as BUG-209); no run |
| Symptom | `o_done_hw_wdata = i_cfd_txb_done_done \| reg_done_set` (same for `cdone`, `fail`) is written with "hardware update wins" into w1c fields; a software clear of bit j in the clock in which the handler sets bit i ≠ j is lost. |
| Expected | A software clear of a done/cdone/fail bit is final unless the same bit is set again (HDS CSR table, w1c). |
| Root-cause analysis | `rtl/m_canfd_txh.sv:867-872`; `rtl/csr/m_vlsit_csr_canfd.sv:4660` (done), `:4682` (cdone), `:5001` (fail) "hardware update wins". |
| Evidence | No B2 test yet: the race test needs the regenerated CSR port. Lint: lint_diff_after.txt of BUG-209 |
| Classification | RTL defect |
| Proposed action | Same fix family as BUG-209 (per-bit hardware set in the CSR). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Files: rtl/m_canfd_txh.sv (new outputs o_done_hw_set, o_cdone_hw_set, o_fail_hw_set, o_txb_sts_hw_clr; open in the top); CSR access by B4 (BUG-209/csr_change_for_B4.md). HDS: 10.11.5 note (same CSR access). Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 (B4 part included) |

### BUG-220 A cancelled periodic Tx buffer keeps a stale request clear: later software requests of it are erased

| Field | Value |
|---|---|
| ID | BUG-220 |
| Title | A cancelled periodic Tx buffer keeps a stale request clear: later software requests of it are erased |
| Review ID | - (found by the similar-bug sweep of BUG-207, fix phase B 2026-12-22) |
| Testcase | `b2_txh_220` (`tb_b2_txh.sv` CASE 220): buffer 1 with `cfd_ttb_per` = 1 and a request is cancelled; software then writes its request again; then clears `per` and permits transmission. |
| Seed | 1 (directed) |
| Reproduction | WSL Ubuntu-24.04, Verilator 5.054: `b2_txh_220` config `default_vl5054` seed 1, run BUG-220_before_1 FAIL on base 1853791 (`run_before_b2_txh_220_base1853791_vl5054.log`); same FAIL on the phase-B RTL before this fix (`run_before_b2_txh_220_phaseB_rtl_vl5054.log`) |
| Symptom | After the cancel `reg_req_clear_pending[1]` stays 1 because the clean loop releases it only when `req` and `per` are both 0. `o_req_hw_we` stays 1 in every clock and `o_req_hw_wdata` clears bit 1: the new software request reads 0 one clock later (no transfer, no done/cdone), and it is not sent when `per` is cleared ("req after a new software request = 00000000, req_we = 1"). |
| Expected | A request bit is cleared by hardware only for a completed, cancelled or failed transfer (HDS 10.12.9, 10.12.5); a periodic buffer keeps its request (REQ-TT-009). |
| Root-cause analysis | `rtl/m_canfd_txh.sv` clean loop (`Clear local state after the request drops`): `reg_req_clear_pending` is cleared only inside `if (!req && !per)`, unlike `reg_cancel_clear_pending`/`reg_confirm_clear_pending`, which are released as soon as their CSR bit reads 0. Trigger: any path that sets `reg_req_clear_pending` for a buffer with `per` = 1 (cancel scan, late cancel, retry limit, RAM error). |
| Evidence | before: `BUG-220_before_1` FAIL (base 1853791); after: `BUG-220_after_1` PASS (same test/config/seed). |
| Classification | RTL defect |
| Proposed action | Release `reg_req_clear_pending[i]` in the clean loop when `req[i]` reads 0, independent of `per` (2 lines). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Note | Recorded per session goal 'auto fix bugs with less RTL changes' |
| Resolution | Files: rtl/m_canfd_txh.sv (clean loop: `if (i_cfd_txb_req_req[i] == 1'b0) reg_req_clear_pending[i] <= 1'b0;`). HDS: none (RTL now matches 10.12.9 / REQ-TT-009). Commit pending (branch fix/impl-2026-12-21-B2, not committed). |
| Status | Fixed - committed on fix/impl-2026-12-21 |

## 4. Closing rules

A `Fix RTL` bug is Closed only when its Resolution names the commit and the fail-before / pass-after run IDs of its ledger and `close-check` passes. An `Update document` bug is Closed when the HDS revision is committed.

## Integration note (2026-12-24)

All batches B1 to B6 are integrated and committed together on branch `fix/impl-2026-12-21`. The integrated regression passed: 208 of 208 unit runs and 65 of 65 system runs. Text above that says "awaiting B4", "awaiting regression" or "commit pending" describes the state before the integration. No bug is marked Closed: the commit hash and the close-check are still to be added.

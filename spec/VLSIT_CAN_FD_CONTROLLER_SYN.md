# VLSIT CAN FD Controller — Synthesis, Configuration and Resource Report

| Item | Value |
|---|---|
| IP | `m_canfd_top` (016_CAN_Controller) |
| Report date | 2026-12-05 |
| RTL baseline | `main` at `dac989e` plus the uncommitted fix DEC-177 (section 7) |
| Design specification | [VLSIT_CAN_FD_CONTROLLER_HDS.md](VLSIT_CAN_FD_CONTROLLER_HDS.md) (sections 8, 13, 14.3, 17) |
| Raw data and scripts | `research/config_area_20261205/` |
| Status | Generic (technology-independent) synthesis only. No cell library, no static timing analysis, no power analysis. Every timing statement of this report is an estimate from logic depth, not a measured slack. |

This report replaces `research/config_area_20261205/config_area_report.md`.

## 1. Summary

| Topic | Result | Section |
|---|---|---|
| Area of the delivered default (CFG-FULL) | 85 197 generic cells, 16 266 flip-flops, about 189 thousand NAND2-equivalent gates (estimate) | 4 |
| Smallest configuration (CFG-MIN, Classic CAN) | 37 004 cells, 6 484 flip-flops, about 79 thousand NAND2-eq (-58 % against CFG-FULL) | 4 |
| Largest block | `u_txh` (Tx handler): 30 % of the NAND2-eq of CFG-FULL; `u_cdc` (clock-domain crossings): 23 % | 5 |
| Timing risk | One path class is far longer than every other: the Tx-buffer FIFO-head search and arbitration in `u_txh`, CLK-BUS (10 ns). 262 generic gate levels in CFG-FULL; the next longest module path has 49 levels | 6 |
| Timing estimate | CFG-FULL meets 100 MHz only if one generic gate level costs at most about 36 ps (a fast library); with 50 ps per level the path needs about 13 ns (violation) | 6.3 |
| Pipeline option `PARA_CANFD_TXH_PIPE_STAGES` | Stage 1: 223 levels (-15 %), +207 flip-flops; stage 2: 148 levels (-44 %), +214 flip-flops, +0.9 % NAND2-eq | 6.4 |
| RTL defect found by this work | `PARA_CANFD_RXBUF_MAX` = 0 (part of CFG-MIN) failed elaboration; fixed as DEC-177 | 7 |
| Not done | Library mapping, STA, power, DFT insertion, message RAM area, simulation of CFG-MIN and the FD-lite rows | 10 |

## 2. Method and limits

### 2.1 Tool flow

| Step | Command / setting |
|---|---|
| Tools | OSS CAD Suite 2026-10-10: Yosys with the slang frontend (`yosys -m slang`) |
| Read | `read_slang -D VLSIT_SYNTHESIS <000_Common/rtl_cells/*.sv> -f rtl/filelist.f --top m_canfd_top -G PARA_CANFD_<name>=<value>` |
| Synthesis | `hierarchy -top m_canfd_top; synth -top m_canfd_top -flatten` (generic gates `$_AND_`, `$_MUX_`, `$_DFF*_` and so on, ABC mapping to the internal gate library) |
| Reports | `stat` (cells by type), `ltp -noff` (longest topological path between flip-flops, ports and flip-flops, counted in generic cells) |
| Script | `research/config_area_20261205/synth_cfg.py <name>` writes `<name>.stat`, `<name>.log`, `<name>_ltp_flat.txt` |
| Per-instance split | `syn_hier.py` (same flow without `-flatten`, keep hierarchy) and `agg_hier.py` (sum per first-level instance); writes `full_hier.json`, `full_agg.json` |
| Per-module depth | `syn_mod.py <module>` (each module as its own top, its own parameter defaults, flattened); writes `mod_<module>.txt` |
| NAND2-eq | `nand2eq.py <name>.stat` (weights of 2.3) |

### 2.2 What the numbers mean

- **Cells** are generic gates of Yosys after ABC. They compare configurations of the same RTL; they are not the cell count of a library netlist (a library has complex cells such as AOI, OAI, full adders and scan flops).
- **Flip-flops** are all `$_DFF*` cells. They do not depend on the library and are the most reliable number of this report.
- **NAND2-equivalent gates** are an estimate. Each generic cell is weighted by the usual area ratio to a two-input NAND of a standard-cell library:

| Cell | Weight (NAND2 = 1) |
|---|---|
| NOT | 0.67 |
| NAND, NOR | 1.00 |
| AND, OR, ANDNOT, ORNOT | 1.33 |
| XOR, XNOR, MUX | 2.33 |
| D flip-flop | 4.33, +1.00 with enable, +0.67 with asynchronous reset or set, +1.00 with synchronous reset |

  A library netlist after optimisation is usually smaller in combinational area than this sum (complex cells), and larger in flop area once scan flops are used. Treat the NAND2-eq as ±30 %.
- **Logic depth** is the number of generic cells on the longest topological path (`ltp -noff`). It is not a delay: a real library maps several generic cells into one complex cell, wires and fanout add delay, and the slow corner is slower. Section 6.2 turns the depth into an estimate with stated assumptions.
- The **message RAM** is outside `m_canfd_top` (ASM-001) and is not counted. The local CAN-to-BUS frame FIFO is an inferred array and is counted as flip-flops (HDS 14.3).
- The **2-flop synchronizer cells** (`VLSIT_CELL_SYNC_*`) are read from `000_Common/rtl_cells` with `VLSIT_SYNTHESIS` and counted as flip-flops.

## 3. Configurations

### 3.1 Parameter sets

All parameters not listed keep the default of `m_canfd_top` (HDS section 8). The parameter prefix `PARA_CANFD_` is left out.

| Name | Parameter overrides | Function |
|---|---|---|
| full (CFG-FULL, delivered default) | none | ISO and non-ISO CAN FD, 64-byte data, 32 Tx buffers, 64 Rx buffers, 2 Rx FIFOs, Tx event FIFO, 32-bit timestamp, timeout counter, DMA, partial networking (4 filters), bus-pair selector, interrupt injection; no TTCAN, no safety mechanisms |
| full_pipe1 | TXH_PIPE_STAGES 1 | full with one register stage after the Tx arbitration (section 6.4) |
| full_pipe2 | TXH_PIPE_STAGES 2 | full with registers after the FIFO-head search and after the arbitration |
| min (CFG-MIN) | FD_EN 0, NISO_EN 0, RTR_EN 0, TDC_EN 0, TXEVT_EN 0, TRTX_EN 0, TS_EN 0, TOUT_EN 0, DMA_EN 0, PN_EN 0, RED_EN 0, IRQ_INJ_EN 0, RXFIFO_NUM 1, RXBUF_MAX 0, TXBUF_MAX 4, MRAM_AW 10, RXHOLD_DEPTH 2, DATA_MAX 8 | Smallest Classic CAN node: 4 Tx buffers, 1 Rx FIFO, no dedicated Rx buffers |
| fdlite | NISO_EN 0, RTR_EN 0, TRTX_EN 0, TS_W 16, DMA_EN 0, PN_EN 0, RED_EN 0, IRQ_INJ_EN 0, RXFIFO_NUM 1, RXBUF_MAX 0, TXBUF_MAX 8, TXE_MAX 8, RXF_MAX 16, MRAM_AW 12 (the column TX_PREFETCH 0 of the run of 2026-12-05 is gone: the parameter was not read and was removed by DEC-180) | ISO CAN FD with 64-byte data, TDC, 16-bit timestamp, Tx event FIFO, timeout; 8 Tx buffers, 1 Rx FIFO of 16 elements |
| fdlite_d16 | fdlite and DATA_MAX 16 | As fdlite, at most 16 data bytes per frame |
| tt (CFG-TT) | TT_EN 1, TT_L2_EN 1, TRIG_NUM 32 | full plus TTCAN level 1 and 2 (ISO 11898-4) |
| saf1 | SAF_LEVEL 1 | full plus RAM, WDT, REG, LOCK, INJ mechanisms |
| saf2 | SAF_LEVEL 2 | full plus RAM, WDT, REG, LOCK, CLK, CNT, FSM, E2E, TXC, DMA, INJ, SAN (TRG only with TTCAN); no lockstep |
| saf2_noe2e | SAF_RAM_EN, SAF_WDT_EN, SAF_REG_EN, SAF_LOCK_EN, SAF_INJ_EN, SAF_CLK_EN, SAF_CNT_EN, SAF_FSM_EN, SAF_TXC_EN, SAF_DMA_EN, SAF_SAN_EN = 1 with SAF_LEVEL 0 | saf2 without the end-to-end signatures (SM-08) |
| dcls_held | SAF_DUP_EN 1, SAF_DUP_HELD_EN 1 | full plus the dual-core lockstep (SM-15) only, held input bundles |
| saf2_dcls_held | SAF_LEVEL 2, SAF_DUP_EN 1, SAF_DUP_HELD_EN 1 | saf2 plus lockstep, held bundles |
| saf2_dcls | SAF_LEVEL 2, SAF_DUP_EN 1 | saf2 plus lockstep, delayed (not held) bundles |

No preset of `SAF_LEVEL` turns the lockstep on: every configuration without `DUP` in its name has no DCLS.

### 3.2 Choosing a configuration

| Product need | Configuration to start from | Further parameters to trim |
|---|---|---|
| Classic CAN only (body electronics, sensors) | min | TXBUF_MAX, RXF_MAX to the real message count |
| CAN FD, few messages, no DMA (ECU gateway leaf node) | fdlite_d16 if the frames carry at most 16 bytes, otherwise fdlite | DATA_MAX is the largest lever (4.1) |
| CAN FD with many buffers, DMA, partial networking | full | DATA_MAX, RXBUF_MAX, TXBUF_MAX |
| Time-triggered schedule | tt | TRIG_NUM to the schedule size |
| ASIL B-type safety without lockstep | saf2, or saf2_noe2e when the end-to-end protection is done above the controller | — |
| ASIL D-type safety | saf2_dcls_held | — |

## 4. Resources per configuration

### 4.1 Flattened synthesis of `m_canfd_top`

| Name | Cells | Flip-flops | NAND2-eq combinational | NAND2-eq sequential | NAND2-eq total | Cells vs full | FF vs full | NAND2-eq vs full |
|---|---|---|---|---|---|---|---|---|
| full | 85 197 | 16 266 | 95 842 | 93 249 | 189 091 | 0 | 0 | 0 |
| full_pipe1 | 86 039 | 16 473 | 96 836 | 94 284 | 191 120 | +1.0 % | +1.3 % | +1.1 % |
| full_pipe2 | 85 558 | 16 480 | 96 433 | 94 319 | 190 753 | +0.4 % | +1.3 % | +0.9 % |
| min | 37 004 | 6 484 | 41 580 | 37 252 | 78 831 | -56.6 % | -60.1 % | -58.3 % |
| fdlite | 55 183 | 11 331 | 60 822 | 64 310 | 125 133 | -35.2 % | -30.3 % | -33.8 % |
| fdlite_d16 | 44 406 | 7 873 | 50 176 | 45 102 | 95 278 | -47.9 % | -51.6 % | -49.6 % |
| tt | 98 762 | 20 297 | 111 457 | 114 988 | 226 445 | +15.9 % | +24.8 % | +19.8 % |
| saf1 | 85 821 | 16 342 | 96 999 | 93 692 | 190 691 | +0.7 % | +0.5 % | +0.8 % |
| saf2 | 99 081 | 16 778 | 125 513 | 96 114 | 221 627 | +16.3 % | +3.1 % | +17.2 % |
| saf2_noe2e | 90 403 | 16 703 | 104 868 | 95 683 | 200 551 | +6.1 % | +2.7 % | +6.1 % |
| dcls_held | 102 277 | 19 081 | 117 088 | 108 177 | 225 265 | +20.0 % | +17.3 % | +19.1 % |
| saf2_dcls_held | 116 525 | 19 592 | 147 165 | 111 036 | 258 201 | +36.8 % | +20.4 % | +36.5 % |
| saf2_dcls | 119 446 | 21 936 | 147 720 | 122 756 | 270 476 | +40.2 % | +34.9 % | +43.0 % |

### 4.2 Cost of each feature (differences of 4.1)

| Feature | From → to | Extra cells | Extra flip-flops | Extra NAND2-eq |
|---|---|---|---|---|
| Data size 64 → 16 bytes | fdlite → fdlite_d16 | -10 777 | -3 458 | -29 855 |
| TTCAN level 1 + 2, 32 triggers | full → tt | +13 565 | +4 031 | +37 354 |
| Safety level 1 | full → saf1 | +624 | +76 | +1 600 |
| Safety level 2 | full → saf2 | +13 884 | +512 | +32 536 |
| of which E2E signatures (SM-08) | saf2_noe2e → saf2 | +8 678 | +75 | +21 076 |
| Lockstep, held bundles | full → dcls_held | +17 080 | +2 815 | +36 174 |
| Lockstep on top of level 2, held | saf2 → saf2_dcls_held | +17 444 | +2 814 | +36 574 |
| Lockstep on top of level 2, delayed | saf2 → saf2_dcls | +20 365 | +5 158 | +48 849 |
| Held instead of delayed bundles | saf2_dcls → saf2_dcls_held | -2 921 | -2 344 | -12 275 |
| TXH pipeline stage 1 | full → full_pipe1 | +842 | +207 | +2 029 |
| TXH pipeline stage 2 | full → full_pipe2 | +361 | +214 | +1 662 |

Observations:
- After the FD option itself, `DATA_MAX` is the largest single area lever: every frame-wide bundle (CDC FIFO, Tx and Rx records, Tx header cache) scales with it.
- The E2E signatures are 65 % of the combinational cost of safety level 2 but only 75 flip-flops: they are wide XOR trees over the frame bundles.
- The held-bundle lockstep variant is 12 thousand NAND2-eq smaller than the delayed variant, because it does not keep two cycles of delayed input copies.

### 4.3 Silicon area (illustration only)

No library was selected (HDS 14.3, DEC-070). To turn the NAND2-eq into an area, multiply by the NAND2 area of the target library and divide by the placement utilisation. With an assumed NAND2 area of 0.5 µm² (a 28 nm-class library) and 70 % utilisation, CFG-FULL is about 189 091 × 0.5 / 0.7 ≈ 0.135 mm² and CFG-MIN about 0.056 mm²; with 0.8 µm² (a 40 nm-class library) the values are about 0.216 mm² and 0.090 mm². These numbers are illustrations of the method, not results; the message RAM comes on top.

## 5. Resource distribution in CFG-FULL

### 5.1 Per first-level instance

Keep-hierarchy synthesis (`syn_hier.py`). The hierarchy boundaries prevent cross-boundary optimisation, so the totals (95 256 cells, 20 018 flip-flops, 219 892 NAND2-eq) are higher than the flattened run of 4.1; in particular the hierarchical `u_tt` keeps 1 018 flip-flops although TTCAN is off (they are removed in the flattened run). Use the shares, not the absolute values.

| Instance | Module | Domain | Cells | Flip-flops | NAND2-eq | Share of NAND2-eq |
|---|---|---|---|---|---|---|
| u_txh | m_canfd_txh | CLK-BUS | 36 416 | 3 643 | 66 421 | 30.2 % |
| u_cdc | m_canfd_cdc | both | 11 745 | 8 132 | 51 387 | 23.4 % |
| u_csr | m_vlsit_csr_canfd | CLK-BUS | 13 150 | 2 296 | 27 801 | 12.6 % |
| u_bsp | m_canfd_bsp | CLK-CAN | 10 774 | 1 442 | 21 987 | 10.0 % |
| u_rxh | m_canfd_rxh | CLK-BUS | 7 678 | 1 400 | 17 183 | 7.8 % |
| u_tt | m_canfd_tt | CLK-CAN | 4 359 | 1 018 | 10 535 | 4.8 % (0 when flattened) |
| u_pn | m_canfd_pn | CLK-CAN | 2 709 | 785 | 7 654 | 3.5 % |
| u_tdc | m_canfd_tdc | CLK-CAN | 2 245 | 594 | 5 580 | 2.5 % |
| u_btl | m_canfd_btl | CLK-CAN | 1 624 | 48 | 2 506 | 1.1 % |
| u_dma | m_canfd_dma | CLK-BUS | 938 | 126 | 1 855 | 0.8 % |
| u_mram | m_canfd_mram | CLK-BUS | 631 | 190 | 1 676 | 0.8 % |
| u_ts | m_canfd_ts | both | 468 | 118 | 1 214 | 0.6 % |
| u_eml | m_canfd_eml | CLK-CAN | 442 | 38 | 756 | 0.3 % |
| u_irq | m_canfd_irq | CLK-BUS | 460 | 49 | 753 | 0.3 % |
| u_wprot | m_canfd_wprot | CLK-BUS | 579 | 1 | 741 | 0.3 % |
| u_tt_miss | m_canfd_tt_miss | CLK-BUS | 387 | 32 | 569 | 0.3 % |
| u_pwr | m_canfd_pwr | CLK-CAN | 269 | 39 | 526 | 0.2 % |
| all others | rst, safe (off), glue | — | — | — | — | below 0.1 % each |

### 5.2 Inside the largest instances

| Instance | Part | Cells | Flip-flops | Content |
|---|---|---|---|---|
| u_txh | own logic (no sub-instances) | 36 416 | 3 643 | 32 Tx header caches (two header words per buffer), request/cancel scans, FIFO-head search, arbitration tree over 32 candidates, element address arithmetic |
| u_cdc | `u_canfd_sync_hsk_*` (4-phase bundle handshakes) | 3 914 | 3 743 | Configuration copy (BUS → CAN), Tx frame record, Tx result, status snapshot: source and capture registers of each bundle |
| u_cdc | `u_vlsit_afifo_top` (Rx frame FIFO) | 2 674 | 1 949 | CAN → BUS frame FIFO, `RXHOLD_DEPTH` 2 entries of one frame record, inferred as flip-flops |
| u_cdc | `u_vlsit_event_sync_*` | 2 176 | 1 088 | One request/acknowledge toggle pair per event bit |
| u_cdc | `u_vlsit_afifo_top_1` (TT trigger FIFO) | 1 535 | 716 | Counted in the hierarchical run with TT_EN 0; not checked whether the flattened run removes it |
| u_cdc | own logic | 1 434 | 624 | Readiness gating, event/command glue |
| u_csr | generated register block | 13 150 | 2 296 | Register flops, APB read multiplexer and field logic |
| u_bsp | own logic, `u_canfd_stuf`, `u_canfd_crc` | 10 504 / 139 / 131 | 1 373 / 16 / 53 | Frame shift registers (64-byte data), field counters, frame FSM |
| u_rxh | own logic, `u_canfd_flt` | 7 262 / 416 | 1 400 / 0 | Rx record staging, store-address arithmetic, filter evaluation |

Observations:
- 52 % of the area is in two places: the Tx handler (header cache and search logic) and the clock-domain crossings. Both scale with `DATA_MAX` and `TXBUF_MAX`.
- About 8 thousand flip-flops (half of all flip-flops) are in `u_cdc`; most of them hold frame-wide bundles. They have a low toggle rate and are candidates for a register-file or latch-array macro (recommendation R-04).

## 6. Timing

### 6.1 Clocks and budgets (HDS 17.1)

| Clock | Period | Setup uncertainty | Domain content | Budget for register-to-register logic (estimate) |
|---|---|---|---|---|
| CLK_CAN | 12.5 ns (80 MHz) | 0.25 ns | btl, tdc, bsp, eml, pn, tt, pwr, safe copies | about 12.0 ns |
| CLK_BUS | 10.0 ns (100 MHz) | 0.25 ns | csr, wprot, txh, rxh, mram, dma, irq, tt_miss | about 9.5 ns |

The budget subtracts the setup uncertainty and an assumed 0.25 ns for clock-to-Q and setup time of the flops. The APB, message RAM and DMA inputs have an input delay of 5 ns (half of the period), so a path from those ports to the first flop has about 4.5 ns.

### 6.2 From logic depth to an estimate

The number of generic gate levels a budget allows depends on the delay of one level in the target library and corner. Assumed delays per generic level (two-input gate with typical fanout and wire, slow corner), not measured:

| Assumed delay per generic level | Typical of | Levels allowed in CLK_BUS (9.5 ns) | Levels allowed in CLK_CAN (12.0 ns) |
|---|---|---|---|
| 35 ps | 28 nm-class, fast library | 271 | 343 |
| 50 ps | 40 nm-class | 190 | 240 |
| 80 ps | 65 nm-class | 119 | 150 |
| 150 ps | 130 nm / 180 nm-class | 63 | 80 |

A library with complex cells usually needs fewer levels than the generic count, so the estimate is pessimistic in level count and optimistic in wire delay. It ranks paths; it does not replace STA.

### 6.3 Longest path per module

`syn_mod.py`: each module synthesised alone with its own parameter defaults, which are not checked to equal the values the top passes in CFG-FULL (the standalone Tx handler has 255 levels, the same path in the flattened top 262). Start and end are the named nodes of the longest path.

| Module | Domain | Cells | Flip-flops | Levels | Start → end | Fits 9.5 / 12.0 ns at 50 ps per level | at 80 ps per level |
|---|---|---|---|---|---|---|---|
| m_canfd_txh | BUS | 36 248 | 3 643 | **255** | `i_cfd_txb_cfg_fifo_num` → `reg_req_clear_pending` | **no** (12.8 ns) | **no** (20.4 ns) |
| m_canfd_tt | CAN | 8 436 | 2 560 | 49 | `i_denom` → `reg_irq_event` | yes | yes |
| m_canfd_bsp | CAN | 10 791 | 1 442 | 47 | `reg_fsm_bsp_current_state` → `reg_idle_count` | yes | yes |
| m_canfd_tdc | CAN | 2 245 | 594 | 42 | `i_cfd_tdc_tdco` → `reg_tdc_err_pending` | yes | yes |
| m_canfd_rxh | BUS | 7 914 | 1 400 | 38 | `i_cfd_esz_rxf0_dsz` → `reg_store_base` | yes | yes |
| m_canfd_dma | BUS | 940 | 126 | 35 | `i_flush_timeout` → `reg_flush` | yes | yes |
| m_canfd_btl | CAN | 1 647 | 48 | 34 | `i_cfd_nbt_nphs2` → `reg_len1` | yes | yes |
| m_canfd_eml | CAN | 444 | 38 | 31 | `reg_tec` → `reg_tec` | yes | yes |
| m_canfd_mram | BUS | 631 | 190 | 26 | `reg_rr_ptr` → `reg_active_client` | yes | yes |
| m_canfd_pn | CAN | 2 708 | 785 | 24 | `reg_frame_rtr` → `reg_pnf_match` | yes | yes |
| m_canfd_cdc | both | 14 627 | 7 839 | 20 | Rx FIFO read Gray pointer → FIFO read-data register | yes | yes |
| m_canfd_ts | both | 442 | 118 | 20 | — | yes | yes |
| m_vlsit_csr_canfd | BUS | 13 148 | 2 296 | 17 | `reg_addr` → `reg_rdata` | yes | yes |
| m_canfd_irq | BUS | 460 | 49 | 9 | — | yes | yes |
| m_canfd_crc | CAN | 131 | 53 | 3 | — | yes | yes |

Every module except the Tx handler stays below 50 levels: it fits 100 MHz even with 150 ps per level (63 levels allowed). The Tx handler is five times deeper than the next module and is the only timing risk of the IP.

### 6.4 The critical path: Tx FIFO-head search and arbitration (`m_canfd_txh`)

Path of CFG-FULL in the flattened top (262 levels, CLK_BUS):

| Level | Node | Function |
|---|---|---|
| 0 | `u_csr.reg_cfd_txb_cfg_fifo_num[5]` | Configured number of Tx FIFO/queue buffers (quasi-static: written only in INIT) |
| 0 → 90 | `u_txh.p_com_tx_req_scan.w_fifo_head_result[3]` | `f_fifo_head`: `reg_fifo_gidx mod fifo_num` by a 6-stage restoring division, then per step a 7-bit add, compare, subtract and the `ded_num` offset, a 32:1 request-bit select, and a 5-level compare tree over 32 entries |
| 90 → 224 | `u_txh.w_selected_idx[3]` | `f_select_candidate`: eligibility of 32 buffers and a 5-level tree of 42-bit priority compares (identifier, priority, buffer index) |
| 224 → 245 | `u_txh.w_selected_base_ext[11]` | Element address: `start + index × element words` |
| 245 → 262 | `u_txh.reg_req_clear_pending[29]` (flop) | Decode of the selected buffer into the per-buffer pending bits |

Effect of the pipeline parameter `PARA_CANFD_TXH_PIPE_STAGES` (speculative stages with a signature check, `rtl/m_canfd_txh.sv` `gen_pipe`; the testbench parameter `TXH_PIPE_STAGES` of the DV spec):

| Configuration | Longest path (levels) | Start → end | Extra flip-flops | Extra NAND2-eq | Estimate at 35 / 50 / 80 ps per level |
|---|---|---|---|---|---|
| full (0 stages) | 262 | `cfg_fifo_num` → `reg_req_clear_pending` | 0 | 0 | 9.2 / 13.1 / 21.0 ns |
| full_pipe1 | 223 | `cfg_fifo_num` → `gen_pipe.reg_winner` | +207 | +2 029 | 7.8 / 11.2 / 17.8 ns |
| full_pipe2 | 148 | `cfg_fifo_num` → `w_txb_total_cfg` (level 11) → `gen_pipe.reg_winner` | +214 | +1 662 | 5.2 / 7.4 / 11.8 ns |

With two stages the FIFO-head search is no longer on the longest path; what remains is the candidate selection, which still starts at the configuration fields (`w_txb_total_cfg` = `ded_num` + `fifo_num`, then the eligibility of 32 buffers and the 5-level compare tree). Two stages bring CFG-FULL to 148 levels: inside the 100 MHz budget up to about 64 ps per generic level, at the cost of 214 flip-flops (+1.3 %) and 0.9 % NAND2-eq. Stage 1 alone is not enough for libraries slower than about 43 ps per level. The pipeline adds arbitration latency (one or two BUS clocks per new winner, HDS PERF-003 counts the scan in BUS clocks); its effect on the Tx start latency was not measured here.

Root causes and options are in section 8 (R-01 to R-03).

### 6.5 Clock-domain crossings

All crossings are in `m_canfd_cdc` and the synchronizer cells (HDS 17.1.3, EXC-001 to EXC-003). Their logic is shallow (20 levels in the CDC module, mostly the Gray-pointer logic of the Rx frame FIFO). The bundle paths are bounded by `set_max_delay -datapath_only` of 10 ns, 12.5 ns and 25 ns; at 20 levels or less they are not a timing risk. They were not analysed by a CDC tool in this work.

### 6.6 Longest path per configuration

Flattened top, `ltp -noff`, rerun on 2026-12-05 with the RTL of section 7 (cell and flip-flop counts identical to 4.1). In every configuration the longest path is in CLK_BUS and starts at `u_csr.reg_cfd_txb_cfg_fifo_num`.

| Configuration | Levels | End point | Estimate at 35 / 50 / 80 ps per level | Within 9.5 ns at 50 ps per level |
|---|---|---|---|---|
| full | 262 | `u_txh.reg_req_clear_pending[29]` | 9.2 / 13.1 / 21.0 ns | no |
| full_pipe1 | 223 | `u_txh.gen_pipe.reg_winner` | 7.8 / 11.2 / 17.8 ns | no |
| full_pipe2 | 148 | `u_txh.gen_pipe.reg_winner` | 5.2 / 7.4 / 11.8 ns | yes |
| min | 175 | `u_txh.reg_req_clear_pending[3]` | 6.1 / 8.8 / 14.0 ns | yes |
| fdlite | 193 | `u_txh.reg_req_clear_pending[7]` | 6.8 / 9.7 / 15.4 ns | no |
| fdlite_d16 | 190 | `u_txh.reg_req_clear_pending[7]` | 6.7 / 9.5 / 15.2 ns | yes |
| tt | 260 | `u_txh.reg_req_clear_pending[30]` | 9.1 / 13.0 / 20.8 ns | no |
| saf1 | 261 | `u_txh.reg_req_clear_pending[29]` | 9.1 / 13.1 / 20.9 ns | no |
| saf2 | 260 | `u_txh.reg_req_clear_pending[28]` | 9.1 / 13.0 / 20.8 ns | no |
| saf2_noe2e | 258 | `u_txh.reg_req_clear_pending[29]` | 9.0 / 12.9 / 20.6 ns | no |
| dcls_held | 260 | `u_txh.reg_req_clear_pending[29]` | 9.1 / 13.0 / 20.8 ns | no |
| saf2_dcls_held | 263 | `u_txh.reg_req_clear_pending[29]` | 9.2 / 13.2 / 21.0 ns | no |
| saf2_dcls | 267 | `u_txh.reg_req_clear_pending[29]` | 9.3 / 13.4 / 21.4 ns | no |

Observations:
- Safety, lockstep and TTCAN change the depth by at most 5 levels (258 to 267): they do not add a new critical path, the Tx handler path stays the limit.
- Fewer Tx buffers shorten the path but do not remove it: CFG-MIN (4 buffers) still has 175 levels, probably because the modulo by `fifo_num` (6-bit field) and the address arithmetic keep their width when `TXBUF_MAX` is small (not analysed further; R-02, R-03).
- At 50 ps per level only full_pipe2, min and fdlite_d16 (at the edge, 9.5 ns) fit the 100 MHz budget; at 80 ps per level no configuration fits (full_pipe2 needs 11.8 ns).

## 7. RTL fix found by this work (DEC-177)

`PARA_CANFD_RXBUF_MAX` = 0 is a legal value (HDS parameter table, 0 to 64) and part of CFG-MIN, but the build failed elaboration in slang: `m_canfd_tt` is always instantiated (TT_EN gates its logic inside) and its port `i_rx_new_data_can` and register `reg_rx_seen` were declared `[PARA_CANFD_RXBUF_MAX-1:0]`; the top connected `w_rxb_set_can[PARA_CANFD_RXBUF_MAX-1:0]` (range `[-1:0]`). Verilator accepted it with ASCRANGE/SELRANGE warnings.

Fix (designer's order 2026-12-05): `m_canfd_tt` declares the vector with `LPARA_RXB_SEEN_W` = max(1, RXBUF_MAX); the top passes 0 for that bit when RXBUF_MAX is 0 (`LPARA_CANFD_RXB_TT_W`). The bit is never read with RXBUF_MAX 0 (the Rx trigger check needs a buffer index below RXBUF_MAX). Originals in `research/config_area_20261205/rtl_orig/`.

Checks: synthesis of full and tt gives the same cell and flip-flop counts before and after the fix; RTL rule check of the two files: the same 5 findings as the originals (pre-existing COM-11 and R-019), no new finding; Verilator lint of the default build: the same 75 warnings; CFG-MIN: the ASCRANGE/SELRANGE warnings are gone, one WIDTHTRUNC warning added (6-bit index into the 1-bit vector, inside the guarded branch). All 11 TT builds pass after the fix (section 9).

### 7.1 Later change: equivalence-checking readiness of `m_canfd_txh` (DEC-178)

The numbers of sections 4 to 6 were measured before DEC-178. DEC-178 makes the selection functions of `m_canfd_txh` read only their arguments (rule R-102 / COM-06 of the RTL rules, after FMR_VLOG-091 in an equivalence-check run); the behavior is unchanged (formal equivalence of the module proven with Yosys for 1 and 4 Tx buffers and the pipeline and option builds, full regression 59 of 59). Re-synthesis on 2026-12-05 with the same script (old results kept in `research/config_area_20261205/pre178/`):

| Configuration | Flip-flops before / after | Generic cells before / after | Logic depth (levels) before / after |
|---|---|---|---|
| full | 16266 / 16266 | 85197 / 85110 (-0.10 %) | 262 / 259 |
| min | 6484 / 6484 | 37004 / 37074 (+0.19 %) | 175 / 177 |
| full_pipe2 | 16480 / 16480 | 85558 / 85637 (+0.09 %) | 148 / 147 |

The flip-flops are the same; the small cell and depth differences come from the different netlist that the synthesis heuristics (ABC) build from the restructured functions, not from a change of function. The conclusions of sections 6 and 8 do not change. The other configurations were not re-synthesized.

## 8. Recommendations

| ID | Recommendation | Expected effect | Evidence / status |
|---|---|---|---|
| R-01 | For a 100 MHz CLK_BUS in a library slower than about 35 ps per generic level, deliver the IP with `PARA_CANFD_TXH_PIPE_STAGES` = 2 | See 6.4 | Measured depth; the pipeline builds are in the regression list (`TXH_PIPE_Nk`), but were not rerun on 2026-12-05 |
| R-02 | Remove the modulo from the FIFO-head path: keep `reg_fifo_gidx mod fifo_num` as a register that is updated incrementally (wrap at `fifo_num`) whenever `reg_fifo_gidx` advances, instead of a 6-stage division every cycle | Removes the division chain from the start of the critical path (part of the first 90 levels) without a latency cost | Proposal; not implemented, needs an equivalence check against the current function (including the six-bit wrap that the code preserves on purpose) |
| R-03 | Precompute the configuration-derived masks of the Tx section (dedicated/FIFO range masks, `w_txb_total_cfg`, element words) into registers loaded when INIT is left; the configuration does not change outside INIT | Removes the `cfg_*` arithmetic from every Tx path | Proposal; not implemented. An SDC multicycle path is not recommended: HDS 17.1.3 avoids timing exceptions inside a domain |
| R-04 | Map the frame-wide bundles of `u_cdc` (Rx frame FIFO, Tx record handshake) to a two-port register file or latch array when the library offers one | Most of the 8 thousand CDC flip-flops; the FIFO alone is about 1 950 flip-flops | Proposal; needs a CDC review of the macro (read-port timing, reset) |
| R-05 | Size `DATA_MAX` to the product: 16 bytes instead of 64 saves about 30 thousand NAND2-eq (-24 % of fdlite) | Measured (4.2) | fdlite_d16 not simulated |
| R-06 | When end-to-end protection is done above the controller (AUTOSAR E2E), use saf2_noe2e: 21 thousand NAND2-eq less than saf2 | Measured (4.2) | saf2_noe2e not simulated as one build |
| R-07 | Use the held-bundle lockstep (`SAF_DUP_HELD_EN` 1) when DCLS is needed: 12 thousand NAND2-eq and 2 344 flip-flops less than the delayed variant | Measured (4.2) | Both variants are simulated in `tb_sys_dcls*` with DUP only |
| R-08 | Run a real synthesis with the target library and an STA with the SDC of HDS 17.1 before any frequency claim; include the APB input-to-flop paths (4.5 ns budget), which this report did not measure | Turns the estimates into slack | Not done: no library or STA tool available here |
| R-09 | Simulate CFG-MIN and the FD-lite rows before they are offered: expose `FD_EN`, `RXBUF_MAX`, `TXBUF_MAX` and `DATA_MAX` as testbench defines in `can_node.sv` | Closes the verification gap of section 9 | Not done |

## 9. Verification status of each configuration

| Name | Elaboration / lint | Simulation |
|---|---|---|
| full | slang (synthesis); Verilator lint 75 warnings, 0 errors | System regression 59 of 59 builds pass on 2026-12-05 (most builds use this configuration) |
| full_pipe1, full_pipe2 | slang (synthesis) | Builds with `TXH_PIPE_Nk` exist in the system list; not rerun on 2026-12-05 |
| min | Failed before DEC-177; after the fix slang (synthesis) and Verilator lint 202 warnings, 0 errors | Not simulated: `can_node` exposes no FD_EN, RXBUF_MAX or buffer-size defines |
| fdlite, fdlite_d16 | slang (synthesis) after the fix | Not simulated |
| tt | slang (synthesis) | TT builds use TT_EN 1 with TT_L2_EN 0 and TRIG_NUM 16; level 2 with 32 triggers is not simulated in the system suite. Rerun after DEC-177: all 11 TT builds pass (table below) |
| saf1 | slang (synthesis) | Not as a combined build; its mechanisms are a subset of saf2 |
| saf2 | slang (synthesis) | `SAF_MASK_N=11775` (SAF_LEVEL 2 without TT, DUP off): smoke 22, arb 360, fd 1171, err 170, fifo 1234, boff 60, irq 126, dma 10, prot 112, saf 14 checks, all pass (`nodcls_suite.log`) |
| saf2_noe2e | slang (synthesis) | Not as a combined build |
| DCLS rows | slang (synthesis) | `tb_sys_dcls`, `tb_sys_dcls_sync` (both held settings) and `tb_sys_rvstop` with DUP only (`SAF_MASK_N=4096`); saf2 + DCLS not simulated |

TT rerun after DEC-177, suite `verification/sim/system_suite_20261205T011751_530083Z` (log `tt_rerun_suite.log`): every build with monitor fail=0 and scoreboard unmatched=0.

| Test | Defines | Checks |
|---|---|---|
| tb_sys_tt | TT_EN_N=1, SAF_MASK_N=12287 (safety level 2 with TT, no DCLS) | 21 |
| tb_sys_tt | TT_EN_N=1 | 21 |
| tb_sys_ttb | TT_EN_N=1 | 9 |
| tb_sys_ttg | TT_EN_N=1 | 16 |
| tb_sys_ttm | TT_EN_N=1 | 3 |
| tb_sys_ttn | TT_EN_N=1 | 9 |
| tb_sys_ttr | TT_EN_N=1 | 8 |
| tb_sys_ttw | TT_EN_N=1 | 6 |
| tb_sys_san | TT_EN_N=1, SAF_MASK_N=10240 | 8 |
| tb_sys_trgp | TT_EN_N=1, SAF_MASK_N=2560 | 7 |
| tb_sys_txcp | TT_EN_N=1, SAF_MASK_N=2304 | 7 |

The other builds of the 59-build list were not rerun after the fix; their RTL is unchanged for RXBUF_MAX above 0 (synthesis of full identical).

## 10. Not checked

- No library mapping, no STA, no power, no DFT (scan) insertion; all timing values are depth-based estimates with the assumptions of 6.2, and all areas are generic.
- The message RAM is not counted.
- Paths from the APB, message RAM and DMA input ports to the first flop were not measured separately (only the single longest path per run).
- `ltp` counts topological paths; a path that cannot be sensitised is counted too (an STA tool would also time it unless excepted).
- The per-instance split (5.1) comes from a keep-hierarchy run whose totals differ from the flattened run.
- CFG-MIN, fdlite, fdlite_d16, saf2_noe2e, saf2 + DCLS and TTCAN level 2 with 32 triggers are not simulated.
- No CDC or RDC tool run.

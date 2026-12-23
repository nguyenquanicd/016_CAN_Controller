# CAN FD Controller - bug report of the implementation review 2026-12-21, batch B4

| Item | Value |
|---|---|
| Document | `review/impl_2026-12-21/bug_fix/B4_bug_report.md` |
| IP | 016_CAN_Controller |
| Version | 0.3 |
| Date | 2026-12-24 |
| Status | Closed |
| Author | Claude (review), decisions by Nguyen Quan |

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-401 | Hardware INIT load at bus-off is a single pulse and is lost against a coincident | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-402 | Clock stop request in a sleeping partial-networking node sets INIT and blinds th | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-403 | The transceiver wake source is edge-only; a wake level already high is lost | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-404 | A refused sleep request can turn into a sleep entry when the Tx request drains b | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-405 | DMA requests can still rise when PARA_CANFD_DMA_EN is 0 | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-406 | Illegal parameter values elaborate silently into an undefined design | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-407 | SAF_LEVEL presets do not enable the RAM ECC, memory watchdog and counter mirror  | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-408 | Illegal `PARA_CANFD_TS_W` (for example 64) is not rejected at elaboration | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-409 | Clock-stop acknowledge conditions differ from REQ-PWR-008 | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-410 | Filter list counts are not clamped to the documented limits | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-411 | No elaboration-time rejection of illegal parameter combinations (REQ-PARAM-002 n | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-412 | TDC_EN, DMA_EN and TT_EN do not remove their logic (REQ-PARAM-001) | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-413 | No elaboration-time check of illegal safety parameter combinations | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-414 | Register parity covers only the CAN-bound configuration bundle | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-415 | Interrupt raw bits saf_unc and saf_cor are never set by hardware | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-416 | Status note of the README on REQ-SAFE-010 is stale | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-417 | init_bo_en and init_stp_en are unprotected and absent from the register descript | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-418 | No elaboration check of illegal parameter combinations (REQ-PARAM-002) | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-419 | Several outputs are combinational functions of flops, not register outputs | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-420 | Crossing structure audit incomplete and SVA-006 not found | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-421 | No HDS 15.3 assertion is implemented; 17 SVA IDs are not tracked by any bug | Medium | Verification gap | Add assertions | Fix RTL | Closed |
| BUG-422 | The CAN domain runs one clock with INIT = 0 on the old configuration copy at the INIT fall | Medium | RTL defect | Fix RTL | Fix RTL | Closed |

## 2. Summary

**Status on 2026-12-24: 22 of 22 bugs Closed. Fix commit c0261b7, merged into main by b1ea66d.** The paragraphs below are the earlier history.

Bugs: 22 (BUG-401 to BUG-422). Status `Fixed - awaiting regression`: 22. Open: 0. Version 0.2 (fix phase B, 2026-12-22). Decisions recorded by Nguyen Quan on 2026-12-22: "fix all RTL bugs; update the HDS so that RTL and HDS agree". All phase-A recommendations D1 to D15 were approved ("Duyệt tất cả"). BUG-421 was confirmed as Fix RTL (add assertions). BUG-422 is new: SVA-006 found it in phase B, and it is fixed per the session goal "auto fix bugs with less RTL changes". Deviations from the phase-A plan are listed in the Resolution of BUG-401, 410, 412 and 419.

## 3. Bugs

### BUG-401 Hardware INIT load at bus-off is a single pulse and is lost against a coincident software write

| Field | Value |
|---|---|
| ID | BUG-401 |
| Title | Hardware INIT load at bus-off is a single pulse and is lost against a coincident software write |
| Review ID | PB-17 (vlsit_impl_2026-12-21.md, local PB-C-07), severity Medium, confidence INFERENCE |
| Testcase | directed test that issues an APB write to cfd_ctrl (INIT=0) in the exact clock of the event crossing, or a formal property `bus_off_event /-> ##[1:5] init`. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | w_cfd_ctrl_init_nxt takes the written bit when the write enable is set and ignores the hardware load in that clock; the event is a one-clock pulse and nothing repeats it (HDS line 2626: "the hardware repeats the load while init_ack of cfd_sts stays 0", not found in the RTL). INIT stays 0. |
| Expected | REQ-ERR-003: on bus-off the IP shall set INIT; recovery starts when software then clears INIT. |
| Root-cause analysis | `m_canfd_safe.sv:226-229`, `csr/m_vlsit_csr_canfd.sv:2628-2629`. Trigger: the bus-off event pulse reaches the BUS domain in the same clock as an APB write to cfd_ctrl whose INIT bit is 0 (any write of other cfd_ctrl fields with INIT=0). |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-401_before_1; pass-after `tb_sys_b4_cfg_20261222T191339_912581Z` (case B4-401, +define+SAF_MASK_N=1). Fail on the integrated base: `tb_sys_b4_cfg_20261222T191339_959756Z`. |
| Classification | RTL defect |
| Proposed action | make the load level-sensitive: keep a BUS-side pending bit set by the bus-off or stop event and cleared when cfd_ctrl.init reads 1, so the load repeats each clock until INIT=1 (as the HDS text describes). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (flop `reg_init_req_bus`, process `p_ff_init_req`, ORed into `i_hw_we_cfd_ctrl_init`); HDS REQ-ERR-003; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-402 Clock stop request in a sleeping partial-networking node sets INIT and blinds the wake-up frame filter

| Field | Value |
|---|---|
| ID | BUG-402 |
| Title | Clock stop request in a sleeping partial-networking node sets INIT and blinds the wake-up frame filter |
| Review ID | PB-18 (vlsit_impl_2026-12-21.md, local PB-C-08), severity Medium, confidence INFERENCE |
| Testcase | system test: sleep with a matching filter, assert i_clk_stop_req, send the matching frame: expect o_wake_req; SVA `o_pn_active && frame_active_decoding`. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | w_stop_cond = request & bus idle & no frame & no Tx & ~INIT is true in SLEEP (the sleep does not set INIT); o_init_set_clk pulses and, with init_stp_en=1 (reset value), INIT is loaded. INIT forces the BSP to INTEG, where no SOF is accepted (w_rx_sof_start only in IDLE/INTERM/SUSP), so no rx_frame_start and no bit stream reaches m_canfd_pn; o_pn_active remains 1 and keeps the CAN clock requested, but a wake-up frame can no longer wake the node. INIT remains 1 after the request is withdrawn until software clears it. |
| Expected | HDS 10.15.2/10.15.4: in SLEEP the BUS domain "may be stopped" while the CAN domain keeps the filter running; DEC-138: sleep does not set INIT because INIT stops the frame decoding that the filter needs. |
| Root-cause analysis | `m_canfd_pwr.sv:155-156`, `m_canfd_bsp.sv:1241-1242`, `m_canfd_bsp.sv:607-612`. Trigger: the node is in SLEEP with pn_on=1 and filters on, the SoC raises i_clk_stop_req to stop only the BUS clock (the case `o_clkc_stop_ack` stays low for). |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-402_before_1; pass-after `regression_pwr_b4_pnstop_20261222T185944_381121Z`. |
| Classification | RTL defect |
| Proposed action | gate w_stop_cond (or the INIT request) with `~o_pn_active` and acknowledge the BUS clock stop from the sleep state without INIT when pn is active; or let the frame engine keep decoding under the stop-INIT. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_pwr.sv` (input `i_pn_on`, stop condition and `o_clk_stop_ack` with `i_pn_active`), `rtl/m_canfd_top.sv` (`.i_pn_on`); HDS REQ-PWR-008; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-403 The transceiver wake source is edge-only; a wake level already high is lost

| Field | Value |
|---|---|
| ID | BUG-403 |
| Title | The transceiver wake source is edge-only; a wake level already high is lost |
| Review ID | PB-19 (vlsit_impl_2026-12-21.md, local PB-C-09), severity Medium, confidence INFERENCE |
| Testcase | directed test: raise i_trcv_wake in NORMAL, request sleep, observe o_wake_req (expected 1 after the entry). |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | reg_wake_trcv_event is `w_trcv_sync & ~reg_trcv_d`, a one-clock pulse, masked outside SLEEP_PEND/SLEEP; no pulse is generated while the level stays high, so the node sleeps although the wake level is present. |
| Expected | HDS 10.15.5: "i_trcv_wake high" is the condition (level); REQ-PWR-005. |
| Root-cause analysis | `m_canfd_wake.sv:73-74`, `m_canfd_pwr.sv:128-129`. Trigger: i_trcv_wake rises while the node is in NORMAL (or WAKE_PEND/RESTART), stays high and the node then enters SLEEP (or the pin is high at reset release). |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-403_before_1; pass-after `regression_pwr_b4_trcvlvl_20261222T185844_105954Z`. `tb_wake_faddr.sv` was changed from an edge count to a level check (written reason in the TB header). |
| Classification | RTL defect |
| Proposed action | in `m_canfd_pwr` convert the wake level into an event on entry (`w_wake_trcv_ev = i_wake_trcv_level & w_wake_listen & ~reg_wake_src_trcv`) or generate the pulse when listening starts. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_wake.sv` (the transceiver event is the synchronized level); HDS REQ-PWR-004; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-404 A refused sleep request can turn into a sleep entry when the Tx request drains before the done pulse arrives

| Field | Value |
|---|---|
| ID | BUG-404 |
| Title | A refused sleep request can turn into a sleep entry when the Tx request drains before the done pulse arrives |
| Review ID | PB-22 (vlsit_impl_2026-12-21.md, local PB-C-12), severity Low, confidence INFERENCE |
| Testcase | directed test with a Tx request that completes 1-5 BUS clocks after sleep_req (TEST-125 case C varies the offset only up to the entry). |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | w_sleep_refuse sets slp_blk and starts the done pulse, but i_sleep_req stays 1 in the CAN domain until the clear has returned; when w_tx_busy falls in that window the NORMAL decode `{sleep_req, tt, busy} == 3'b100` enters SLEEP_PEND, and the node sleeps with slp_blk set. |
| Expected | REQ-PWR-004: a refused request keeps the node in NORMAL, slp_blk is set; the node never sleeps because of a refused request. |
| Root-cause analysis | `m_canfd_pwr.sv:131-133`, `m_canfd_pwr.sv:164-169`, `m_canfd_pwr.sv:313`. Trigger: sleep_req is written while a Tx request is pending; the pending request completes within the round-trip latency of the done pulse (CAN -> BUS clears sleep_req -> BUS to CAN synchronizer), or the BUS clock is slow or stopped. |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-404_before_1; pass-after `regression_pwr_b4_refuse_20261222T185859_176290Z`. |
| Classification | RTL defect |
| Proposed action | add a one-bit "refused" state held until i_sleep_req falls (ignore i_sleep_req in NORMAL while reg_sleep_blocked is set and the done clear has not arrived). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_pwr.sv` (flop `reg_sleep_refused`); HDS REQ-PWR-004; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-405 DMA requests can still rise when PARA_CANFD_DMA_EN is 0

| Field | Value |
|---|---|
| ID | BUG-405 |
| Title | DMA requests can still rise when PARA_CANFD_DMA_EN is 0 |
| Review ID | PB-34 (vlsit_impl_2026-12-21.md, local PB-E-02), severity Medium, confidence FACT |
| Testcase | slang or Yosys flatten of the CFG-MIN build and check that o_dma_req_* has a driver; or a test that writes cfd_dma_cfg.tx_dma with DMA_EN=0. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | FACT. u_dma has no DMA_EN parameter and no enable gating; i_enable is the CSR bit vector (top.sv:2135) and o_req goes straight to the ports (top.sv:2153). cfd_feat0.dma_en reads 0, but the CSR write of the enable bits is not gated by i_cfd_feat0_dma_en (that input is only read into the flag). For the Tx channel the level is "free buffer != 0", so a request rises as soon as the bit is written. The m_canfd_dma flops (126 in the hierarchical synthesis run, SYN.md) remain. |
| Expected | HDS 6.2 and REQ-PARAM-001: a disabled feature has its ports tied low and its inputs ignored; no state remains. |
| Root-cause analysis | rtl/m_canfd_top.sv:2127-2158 (2135, 2153); rtl/csr/m_vlsit_csr_canfd.sv:221. Trigger: build with PARA_CANFD_DMA_EN=0; software writes a dma enable bit of cfd_dma_cfg (rx0_dma, rx1_dma, tx_dma or txe_dma). |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-405_before_1; pass-after `tb_sys_b4_cfg_20261222T191339_912581Z` (B4-405) and BUG-405_after_2 (`check_b4_structural.py feat_removal`, u_dma absent). |
| Classification | RTL defect |
| Proposed action | wrap u_dma in `if (PARA_CANFD_DMA_EN == 32'd1) begin : gen_dma ... end else begin : gen_no_dma assign {o_dma_req_txe, o_dma_req_tx, o_dma_req_rx1, o_dma_req_rx0} = 4'b0; end` (the SM-14/16 flags of the dma must also be tied to 0 in the else branch). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (generate `gen_dma`/`gen_no_dma`, `o_dma_req_*` tied to 0); committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-406 Illegal parameter values elaborate silently into an undefined design

| Field | Value |
|---|---|
| ID | BUG-406 |
| Title | Illegal parameter values elaborate silently into an undefined design |
| Review ID | PB-35 (vlsit_impl_2026-12-21.md, local PB-E-03), severity Medium, confidence INFERENCE |
| Testcase | simulate a build with RXHOLD_DEPTH=3 and check the FIFO pointer behaviour; and check by reading the afifo that depth must be a power of two. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | FACT: 34 of 39 illegal values give 0 errors and 0 warnings in slang (RI-77), so the build continues. INFERENCE for the consequences, not simulated: an RXHOLD_DEPTH that is not a power of two breaks the one-bit-change property of the Gray pointers of the asynchronous FIFO; PN_NUM=9 gives 9 PN filters in m_canfd_pn but only 8 CSR registers per group (MAX_COUNT in the generated CSR), so the ninth filter is unreachable; MRAM_AW outside 8 to 14 changes the address check width of m_canfd_mram.sv:231 against the CSR configuration; TS_W=24 or 64 is not a width the timestamp path and the CSR field were built for. The five accidental failures (TXBUF_MAX=0, PN_NUM=0, RXHOLD_DEPTH=0 and 1, RXBUF_MAX=65) give range messages that do not name the parameter. |
| Expected | HDS 8 and REQ-PARAM-002: elaboration stops with $error that names the parameter. |
| Root-cause analysis | rtl/m_canfd_top.sv:1-420 (parameter list). Trigger: an integrator sets a value outside the HDS 8 range, for example RXHOLD_DEPTH=3, MRAM_AW=7 or 15, TXBUF_MAX=33, TS_W=24 or 64, PN_NUM=9, DATA_MAX=10, SAF_LEVEL=3, or DMA_HS=2. |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-406_before_1; pass-after BUG-406_after_1 (`check_b4_structural.py elab_illegal`, 0 findings). |
| Classification | RTL defect |
| Proposed action | see F-47 (a generate-if block with one $error per illegal case of the HDS 8 paragraph, plus RXHOLD_DEPTH power of two and at least 2, TXH_PIPE_STAGES at most 2, DMA_HS 0 or 1, option parameters 0 or 1, SAF_LEVEL 0 to 2). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (REQ-PARAM-002 `$error` block), `verification/env/run_regression.py` and `run_system.py` (`-Werror-USERERROR -Werror-USERFATAL`); committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-407 SAF_LEVEL presets do not enable the RAM ECC, memory watchdog and counter mirror producers

| Field | Value |
|---|---|
| ID | BUG-407 |
| Title | SAF_LEVEL presets do not enable the RAM ECC, memory watchdog and counter mirror producers |
| Review ID | PB-37 (vlsit_impl_2026-12-21.md, local PB-F-01), severity High, confidence FACT |
| Testcase | Elaborate with `-G PARA_CANFD_SAF_LEVEL=1` and check that `u_mram` has `PARA_CANFD_SAF_RAM_EN = 0` (done with the slang AST dump; see evidence/slang_ast_L2.log); or run one directed test with SAF_LEVEL=2 and a forced i_mram_err_unc. |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | FACT. u_mram and u_eml get the raw explicit options, not LPARA_CANFD_SAF_BUILD[0], [1], [5]. The safe module, cfd_feat0 and the enable bits treat RAM, WDT and CNT as built, but m_canfd_mram.sv:227 (WDT), :392-402 (ECC) and m_canfd_eml.sv:241 (mirror) test the raw option and stay off. No ram_cor, ram_unc, ram_wdt or cnt_cmp event can occur; software reads feat0 = 1 and a quiet status. slang elaborates the case with 0 errors. |
| Expected | Level 1 = RAM, WDT, REG, LOCK, INJ; level 2 adds CLK, CNT, FSM, E2E, TXC, TRG, DMA, SAN (HDS 18.3.1): the mechanisms of the level shall work. |
| Root-cause analysis | `m_canfd_top.sv:2041-2042`, `m_canfd_top.sv:1619` (against `m_canfd_top.sv:221-233`). Trigger: SAF_LEVEL = 1 or 2 with PARA_CANFD_SAF_RAM_EN, WDT_EN and CNT_EN left at their default 0. |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-407_before_1/2; pass-after BUG-407_after_2 (`saf_level`) and `tb_sys_b4_cfg_20261222T191339_912581Z` (B4-407). |
| Classification | RTL defect |
| Proposed action | Pass `LPARA_CANFD_SAF_BUILD[0]`, `[1]` and `[5]` (as 32-bit values) to PARA_CANFD_SAF_RAM_EN, PARA_CANFD_SAF_WDT_EN of u_mram and PARA_CANFD_SAF_CNT_EN of u_eml, as the other producers do. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (`u_eml` gets `LPARA_CANFD_SAF_BUILD[5]`; the RAM/WDT part was fixed by B2 BUG-218); committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-408 Illegal `PARA_CANFD_TS_W` (for example 64) is not rejected at elaboration

| Field | Value |
|---|---|
| ID | BUG-408 |
| Title | Illegal `PARA_CANFD_TS_W` (for example 64) is not rejected at elaboration |
| Review ID | F-05 (vlsit_impl_2026-12-21.md, local F-A-05), severity Medium, confidence `FACT` |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the user's brief names a 16/32/64 timestamp width, but the HDS allows only 16 and 32. With 64 the RTL silently builds a 64-bit counter whose value is truncated to 32 bits in the frame word and the feature register reports a 16-bit timestamp (`ts_w32 = 0`). REQ-PARAM-002 elaboration checks are missing for all parameters (cross-group). |
| Expected | the user's brief names a 16/32/64 timestamp width, but the HDS allows only 16 and 32. With 64 the RTL silently builds a 64-bit counter whose value is truncated to 32 bits in the frame word and the feature register reports a 16-bit timestamp (`ts_w32 = 0`). REQ-PARAM-002 elaboration checks are missing for all parameters (cross-group). |
| Root-cause analysis | HDS line 1072 (TS_W 16 or 32) and REQ-PARAM-002 (line 285); `m_canfd_ts.sv:70, 90-101` (counter width follows the parameter, upper bits dropped); `m_canfd_top.sv:2623` (`ts_w32 = (TS_W == 32)`); a search of `rtl/` finds no `$error` or `$fatal`.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-408_before_1; pass-after BUG-408_after_1 (`elab_illegal`). |
| Classification | RTL defect |
| Proposed action | add an elaboration check (`$error` in a generate block) for `PARA_CANFD_TS_W` not in {16, 32}; if 64 is wanted, extend the spec, the frame word and the CSR. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (`$error` for TS_W other than 16 or 32); lint configuration `dmahs_tsext` uses TS_W = 32; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-409 Clock-stop acknowledge conditions differ from REQ-PWR-008

| Field | Value |
|---|---|
| ID | BUG-409 |
| Title | Clock-stop acknowledge conditions differ from REQ-PWR-008 |
| Review ID | F-26 (vlsit_impl_2026-12-21.md, local F-C-07), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the requirement lists "no Tx request pending" in the CAN stop condition and "pn_on = 0" for o_clkc_stop_ack; the RTL does not test w_tx_busy in the acknowledge (only in the INIT request) and uses pn_active = sleep & pn_on, so a node with pn_on=1 in NORMAL acknowledges the CAN clock. The BUS drain term does include Tx handler idle. |
| Expected | the requirement lists "no Tx request pending" in the CAN stop condition and "pn_on = 0" for o_clkc_stop_ack; the RTL does not test w_tx_busy in the acknowledge (only in the INIT request) and uses pn_active = sleep & pn_on, so a node with pn_on=1 in NORMAL acknowledges the CAN clock. The BUS drain term does include Tx handler idle. |
| Root-cause analysis | `m_canfd_pwr.sv:298-300` (ack = request & INIT & no frame); `m_canfd_top.sv:2371,2375-2378`; REQ-PWR-008 text. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-409_before_1/2; pass-after `regression_pwr_b4_stopack_tx_20261222T185916_560919Z`, `regression_pwr_b4_stopack_pn_20261222T185930_240639Z`. |
| Classification | RTL defect |
| Proposed action | add `~w_tx_busy` to reg_clk_stop_ack/clkc and use the pn_on configuration level (i_pn_on) in reg_clkc_stop_ack. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_pwr.sv` (both acknowledges need no pending Tx; `o_clkc_stop_ack` uses `i_pn_on`); HDS REQ-PWR-008; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-410 Filter list counts are not clamped to the documented limits

| Field | Value |
|---|---|
| ID | BUG-410 |
| Title | Filter list counts are not clamped to the documented limits |
| Review ID | F-46 (vlsit_impl_2026-12-21.md, local F-D-13), severity Low, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | `sf_num` is 8 bits (max 255) and `ef_num` 7 bits (max 127); values above 128 and 64 are accepted unchanged. Besides the hang of PB-26, `ef_num` 65..127 simply walks more elements than the documented limit. |
| Expected | `sf_num` is 8 bits (max 255) and `ef_num` 7 bits (max 127); values above 128 and 64 are accepted unchanged. Besides the hang of PB-26, `ef_num` 65..127 simply walks more elements than the documented limit. |
| Root-cause analysis | `rtl/csr/m_vlsit_csr_canfd.sv:4040`; `spec/regs_canfd.json` (sf_num limit 0..128); `rtl/m_canfd_rxh.sv:647-659`; REQ-MSG-003 (up to 128 and 64). Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-410_before_1 (RTL 1853791) and `tb_sys_b4_cfg_20261222T191339_959756Z` (cfg_fix check on the integrated base); pass-after `tb_sys_b4_cfg_20261222T191339_912581Z` (B4-410). |
| Classification | RTL defect |
| Proposed action | Clamp both values with `cfg_fix`, as done for the timing fields (HDS section 9 closing paragraph). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (`cfg_fix` ORs `sf_num > 128` and `ef_num > 64`; the clamp itself is B2 BUG-205 in `m_canfd_rxh`); workbook `cfd_sts.cfg_fix` text; HDS 10.6.1 and 9; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-411 No elaboration-time rejection of illegal parameter combinations (REQ-PARAM-002 not implemented)

| Field | Value |
|---|---|
| ID | BUG-411 |
| Title | No elaboration-time rejection of illegal parameter combinations (REQ-PARAM-002 not implemented) |
| Review ID | F-47 (vlsit_impl_2026-12-21.md, local F-E-01), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the requirement and the test TEST-030 ("illegal ones stop with an error") cannot pass. The existing lint and elaboration scripts (21 configurations) only prove that legal points build. |
| Expected | the requirement and the test TEST-030 ("illegal ones stop with an error") cannot pass. The existing lint and elaboration scripts (21 configurations) only prove that legal points build. |
| Root-cause analysis | grep of rtl/*.sv finds no $error, $fatal, $warning or $info; slang runs in work/illegal/summary.json: 34 of 39 illegal values elaborate with 0 errors and 0 warnings; 5 fail by accident (TXBUF_MAX=0, PN_NUM=0, RXHOLD_DEPTH=0 and 1, RXBUF_MAX=65); HDS section 8 (line 1112, "Illegal combinations") lists the cases that must stop with $error in a generate-if of the top.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-411_before_1; pass-after BUG-411_after_1 (`elab_illegal`, 0 findings). |
| Classification | RTL defect |
| Proposed action | add in m_canfd_top a generate block `if (cond) begin : gen_err_<name> $error("PARA_CANFD_X ..."); end` for each case of the HDS paragraph; add the cases the HDS does not list but the RTL needs (RXHOLD_DEPTH power of two and at least 2; TXH_PIPE_STAGES 0 to 2; DMA_HS 0 or 1; every option 0 or 1; SAF_LEVEL 0 to 2; TS_W 16 or 32; TXBUF_MAX 1 to 32; PN_NUM 1 to 8; MRAM_AW 8 to 14; TT_L2_EN and TT_EXTSYNC_EN only with TT_EN; TS_EXT_EN only with TS_EN). Keep the checks outside the R-027 simulation-only exclusion so that synthesis tools also see them. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (`$error` checks, 31 `_EN` parameters and CELL_TYPE plus the B2 BUG-215 block), Verilator `-Werror-USERERROR -Werror-USERFATAL` in `run_regression.py` and `run_system.py`, `verification/env/tools/dead_reg_check.py` (legal flips), lint configurations; HDS section 8; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-412 TDC_EN, DMA_EN and TT_EN do not remove their logic (REQ-PARAM-001)

| Field | Value |
|---|---|
| ID | BUG-412 |
| Title | TDC_EN, DMA_EN and TT_EN do not remove their logic (REQ-PARAM-001) |
| Review ID | F-48 (vlsit_impl_2026-12-21.md, local F-E-02), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the requirement says each option 0 removes its logic and leaves no state. Eight other options meet it. The three above leave flops in CFG-MIN; SYN.md reports a 58 percent reduction for CFG-MIN, so the saving is partial, and the unremoved TT trigger FIFO of the CDC was "not checked" (SYN.md:176). TEST-030's "disabled features leave no state" would fail for these. |
| Expected | the requirement says each option 0 removes its logic and leaves no state. Eight other options meet it. The three above leave flops in CFG-MIN; SYN.md reports a 58 percent reduction for CFG-MIN, so the saving is partial, and the unremoved TT trigger FIFO of the CDC was "not checked" (SYN.md:176). TEST-030's "disabled features leave no state" would fail for these. |
| Root-cause analysis | top.sv:1414 (u_tdc always instantiated), 1434 (w_tdc_ena_eff not gated), 2627 (TDC_EN only a flag); top.sv:2127-2158 and 2620 (u_dma without DMA_EN); top.sv:2269 and tt.sv:376, 529, 752 (u_tt always built, TT_EN gates a few signals); SYN.md:140-181 (u_tt 1018 flops hierarchically, u_tdc 594 flops, u_dma 126 flops; flattened runs may remove some of it).. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-412_before_1; pass-after BUG-412_after_1 (`feat_removal`: u_tdc, u_dma, u_tt and the five TT crossings of u_cdc absent). Yosys flatten/opt with TT_EN = 0: 1252 flops, none of u_tt or of the five crossings. |
| Classification | RTL defect |
| Proposed action | instantiate m_canfd_tdc, m_canfd_dma and m_canfd_tt (and the TT trigger FIFO of m_canfd_cdc) inside generate-if on their parameters and tie outputs low in the else branch (TDC: o_tdc_* constants; TT: marks and interrupts 0). Gate w_tdc_ena_eff with TDC_EN & FD_EN. Alternatively change the HDS to state that these three are only removed by a flattening synthesis, and record the flop counts. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (generate `gen_tdc`, `gen_dma`, `gen_tt`), `rtl/m_canfd_cdc.sv` (parameter `PARA_CANFD_TT_EN`, generate `gen_tt_trigger`, `gen_tt_irq`, `gen_tt_ram`); HDS REQ-PARAM-001; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-413 No elaboration-time check of illegal safety parameter combinations

| Field | Value |
|---|---|
| ID | BUG-413 |
| Title | No elaboration-time check of illegal safety parameter combinations |
| Review ID | F-58 (vlsit_impl_2026-12-21.md, local F-F-01), severity High, confidence Spec/RTL mismatch |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | The requirement is not implemented. The effect is an IP that builds with a mechanism that has no producer (for example TRG without TT) and a feature flag that may read 1. The same gap applies to REQ-PARAM-002 for the other review groups. |
| Expected | The requirement is not implemented. The effect is an IP that builds with a mechanism that has no producer (for example TRG without TT) and a feature flag that may read 1. The same gap applies to REQ-PARAM-002 for the other review groups. |
| Root-cause analysis | grep of `$error`, `$fatal` over rtl and rtl/csr returns none; slang builds with 0 errors for TRG_EN=1 without TT, DMA_EN=1 without DMA, SAF_LEVEL=3, AUTO_MASK=16384, AUTO_MASK=1 with RAM unbuilt, RAM_EN=2 (`evidence/slang_trg_no_tt.log`, `slang_dma_no_dma.log`, `slang_level3.log`, `slang_auto_big.log`, `slang_auto_ram_unbuilt.log`, `slang_ram_en2.log`). HDS line 1112 and REQ-SAFE-004 require an elaboration stop.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-413_before_1; pass-after BUG-413_after_1 (`elab_illegal`). |
| Classification | RTL defect |
| Proposed action | Add a generate-if with `$error` in m_canfd_top for each illegal combination (TRG without TT, DMA without DMA, LEVEL > 2, AUTO_MASK bits above 13 or of a mechanism not built, option values other than 0 or 1), or amend the HDS to say the combinations are silently accepted. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (`$error` for SAF_TRG_EN, SAF_DMA_EN, SAF_AUTO_MASK); committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-414 Register parity covers only the CAN-bound configuration bundle

| Field | Value |
|---|---|
| ID | BUG-414 |
| Title | Register parity covers only the CAN-bound configuration bundle |
| Review ID | F-59 (vlsit_impl_2026-12-21.md, local F-F-02), severity Medium, confidence Spec/RTL mismatch |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | REQ-SAFE-003 says every configuration register carries a parity bit; the implementation covers the registers that the CAN domain uses. The HDS text knows this, the requirement text does not. |
| Expected | REQ-SAFE-003 says every configuration register carries a parity bit; the implementation covers the registers that the CAN domain uses. The HDS text knows this, the requirement text does not. |
| Root-cause analysis | `m_canfd_regpar_map.svh` (20 masks, 306 bits) equals the `w_cfg_bus_vec` concatenation at `m_canfd_top.sv:2472` (checked bit by bit); BUS-only configuration registers are not covered. HDS DEC-164 records the scope.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-414_before_1; pass-after BUG-414_after_1 (`regpar_scope`: all protected registers covered). |
| Classification | RTL defect |
| Proposed action | Change the wording of REQ-SAFE-003 to the 20 registers of the CAN bundle, or extend m_canfd_regpar to the BUS-only registers. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (`w_cfg_bus_vec`, REGPAR_W = 682), `rtl/m_canfd_regpar_map.svh` (36 registers), `verification/env/tools/make_regpar_map.py`, `verification/env/tools/cdc_bundle_table.py`; HDS 18.3 SM-03; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-415 Interrupt raw bits saf_unc and saf_cor are never set by hardware

| Field | Value |
|---|---|
| ID | BUG-415 |
| Title | Interrupt raw bits saf_unc and saf_cor are never set by hardware |
| Review ID | F-61 (vlsit_impl_2026-12-21.md, local F-F-04), severity Medium, confidence Spec/RTL mismatch |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | Every safety event is delivered as saf_oth; the two raw bits can only be set by IRQ injection. Software cannot tell from the interrupt cause that an uncorrectable RAM error occurred and must read cfd_saf_sts. |
| Expected | Every safety event is delivered as saf_oth; the two raw bits can only be set by IRQ injection. Software cannot tell from the interrupt cause that an uncorrectable RAM error occurred and must read cfd_saf_sts. |
| Root-cause analysis | `m_canfd_top.sv:2194` (bits 28:25 of i_event_local_bus tied to 4'd0, bit 29 = w_saf_irq_event_bus); HDS line 1004 lists corrected, uncorrectable and other flags.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-415_before_1; pass-after `tb_sys_b4_cfg_20261222T191339_912581Z` (B4-415). |
| Classification | RTL defect |
| Proposed action | Connect the ECC corrected and uncorrectable events to bits 27 and 28, or amend HDS line 1004 and the register descriptions. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (interrupt event bits 29/28/27 = other/unc/cor from the fault set; summary event removed); committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-416 Status note of the README on REQ-SAFE-010 is stale

| Field | Value |
|---|---|
| ID | BUG-416 |
| Title | Status note of the README on REQ-SAFE-010 is stale |
| Review ID | F-64 (vlsit_impl_2026-12-21.md, local F-F-07), severity Low, confidence Documentation |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | REQ-SAFE-010 is implemented in the current RTL; an older status note or another copy of the README says otherwise. |
| Expected | REQ-SAFE-010 is implemented in the current RTL; an older status note or another copy of the README says otherwise. |
| Root-cause analysis | `m_canfd_top.sv:1657-1822` instantiates the duplicate core under LPARA_CANFD_SAF_BUILD[12]; lint configs saf2_dcls and saf2_dcls_held; `README.md` status lines 89 and 106 are dated 2026-11-11. The sentence that DUP_EN does not yet instantiate the core was not found in the current README.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-416_before_1; pass-after BUG-416_after_1 (`readme_status`). |
| Classification | RTL defect |
| Proposed action | Update the status wording where the older note remains. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `README.md` (English and Vietnamese status lines); committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-417 init_bo_en and init_stp_en are unprotected and absent from the register description

| Field | Value |
|---|---|
| ID | BUG-417 |
| Title | init_bo_en and init_stp_en are unprotected and absent from the register description |
| Review ID | F-65 (vlsit_impl_2026-12-21.md, local F-F-08), severity Low, confidence Spec/RTL mismatch |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | These bits decide whether bus-off and a stop reaction set INIT; software can clear them at any time, which weakens the stop reaction without a lock. They are also missing from the workbook that the CSR generator uses. |
| Expected | These bits decide whether bus-off and a stop reaction set INIT; software can clear them at any time, which weakens the stop reaction without a lock. They are also missing from the workbook that the CSR generator uses. |
| Root-cause analysis | `m_vlsit_csr_canfd.sv:248-249`, `m_vlsit_csr_canfd.sv:2571-2575` (cfd_ctrl bits 19 and 20, reset 1); `m_canfd_wprot.sv` mask 0x0001DFFC does not include them; `spec/regs_canfd.json` has no entry; DEC-112 mentions them.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-417_before_1; pass-after `regression_wprot_b4_initbits_20261222T190001_239865Z`. |
| Classification | RTL defect |
| Proposed action | Add both bits to regs_canfd.json and decide whether the wprot mask shall include them (in the lock window). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_wprot.sv` (`LPARA_MASK_CFD_CTRL = 32'h0019_DFFC`), workbook and `spec/regs_canfd.json` (fields `init_stp_en`, `init_bo_en`), CSR regenerated; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-418 No elaboration check of illegal parameter combinations (REQ-PARAM-002)

| Field | Value |
|---|---|
| ID | BUG-418 |
| Title | No elaboration check of illegal parameter combinations (REQ-PARAM-002) |
| Review ID | F-78 (vlsit_impl_2026-12-21.md, local F-G-11), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the HDS requires `$error` in a generate-if of the top for PARA_CANFD_TT_L2_EN = 1 with PARA_CANFD_TT_EN = 0, EXTSYNC without L2, TRIG_NUM outside 1 to 64 with TT and the other combinations; `m_canfd_top` has none. With L2 = 1 and TT_EN = 0 the L2 outputs are built and driven by an idle block. This affects every group, not only TT. |
| Expected | the HDS requires `$error` in a generate-if of the top for PARA_CANFD_TT_L2_EN = 1 with PARA_CANFD_TT_EN = 0, EXTSYNC without L2, TRIG_NUM outside 1 to 64 with TT and the other combinations; `m_canfd_top` has none. With L2 = 1 and TT_EN = 0 the L2 outputs are built and driven by an idle block. This affects every group, not only TT. |
| Root-cause analysis | HDS REQ-PARAM-002 (line 285) and the illegal-combination list (line 1112); grep of `$error`/`$fatal` in `rtl/` returns nothing.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-418_before_1; pass-after BUG-418_after_1 (`elab_illegal`). |
| Classification | RTL defect |
| Proposed action | add the generate-if `$error` checks of the list to `m_canfd_top.sv`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_top.sv` (`$error` for RXHOLD_DEPTH; TXH_PIPE_STAGES/RXFIFO_NUM checks of B2 BUG-215); committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-419 Several outputs are combinational functions of flops, not register outputs

| Field | Value |
|---|---|
| ID | BUG-419 |
| Title | Several outputs are combinational functions of flops, not register outputs |
| Review ID | F-51 (vlsit_impl_2026-12-21.md, local F-E-05), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | no input pin reaches an output through logic, so REQ-RTL-002's second half holds. The first half does not hold literally. The practical risks are a glitch on a pin that the SoC may treat as a level (interrupt, o_trcv_en) and an output path longer than a flop-to-pin path inside the 5 ns budget; both are small because the cones are shallow and in one clock domain. |
| Expected | no input pin reaches an output through logic, so REQ-RTL-002's second half holds. The first half does not hold literally. The practical risks are a glitch on a pin that the SoC may treat as a level (interrupt, o_trcv_en) and an output path longer than a flop-to-pin path inside the 5 ns budget; both are small because the cones are shallow and in one clock domain. |
| Root-cause analysis | m_canfd_irq.sv:124-125 (o_irq_0/1 = line_en & AND-OR of raw, enable and select flops; HDS port table line 953 says "Register output"); m_canfd_pwr.sv:143-149 (o_can_tx, o_can_tx_b, o_trcv_en); m_canfd_mram.sv:219-223 (o_mram_req, o_mram_be decoded from the 2-bit state); m_canfd_safe.sv:224 (o_saf_err); SDC lines 15 and 20 give output delays of half a period "for register outputs".. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-419_before_1; pass-after BUG-419_after_1 (`output_regs`; o_can_tx/o_can_tx_b, o_mram_req, o_mram_be listed as documented exceptions). |
| Classification | RTL defect |
| Proposed action | add one output flop stage for o_irq_0, o_irq_1 (one BUS clock more latency, update the HDS interrupt timing), a flop for o_trcv_en and for o_mram_req/be (use a one-hot state or a duplicate flop), and a registered o_can_tx/o_can_tx_b mux stage if the bit time budget allows (the transmit point already is registered, so the mux can be moved before the flop). Or relax REQ-RTL-002 and the port table to "driven only from flops of its clock domain, without input-to-output paths" and waive. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_irq.sv` (`reg_irq_0/1`), `rtl/m_canfd_pwr.sv` (`reg_trcv_en`), `rtl/m_canfd_top.sv` (`reg_saf_err_bus` to `o_saf_err`); HDS REQ-RTL-002 exceptions; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-420 Crossing structure audit incomplete and SVA-006 not found

| Field | Value |
|---|---|
| ID | BUG-420 |
| Title | Crossing structure audit incomplete and SVA-006 not found |
| Review ID | F-08 (vlsit_impl_2026-12-21.md, local F-A-08), severity Medium, confidence `FACT` |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | REQ-CLK-002 is traced by TEST-029 (reset skew) and SVA-006; the property is not in the repository, and TEST-029 does not test the quasi-static configuration rule. The snapshot logic in `m_canfd_cdc.sv:351-382` implements the rule, but a full per-crossing audit needs a CDC review. |
| Expected | REQ-CLK-002 is traced by TEST-029 (reset skew) and SVA-006; the property is not in the repository, and TEST-029 does not test the quasi-static configuration rule. The snapshot logic in `m_canfd_cdc.sv:351-382` implements the rule, but a full per-crossing audit needs a CDC review. |
| Root-cause analysis | HDS line 3773 (SVA-006: "A configuration register that the CAN domain uses does not change while INIT is 0"); no match for SVA-006 in `rtl/` or `verification/`; `m_canfd_cdc.sv:531-1040` only skimmed.. Trigger: - |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): fail-before BUG-420_before_1; pass-after BUG-420_after_1 (`sva006`) and `tb_sys_smoke_20261222T192157_253880Z` with the bind file (SVA-006 hits 9698/2 per node). SVA-006 found BUG-422. |
| Classification | RTL defect |
| Proposed action | add SVA-006 as a bound assertion on `reg_cfg_can`; run a CDC tool on the 306-bit bundle and the handshake crossings. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `verification/sva/canfd_sva_bind.sv` (new); HDS 15.3 status paragraph; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

### BUG-421 No HDS 15.3 assertion is implemented; 17 SVA IDs are not tracked by any bug

| Field | Value |
|---|---|
| ID | BUG-421 |
| Title | No HDS 15.3 assertion is implemented; 17 SVA IDs are not tracked by any bug |
| Review ID | none (found by the similar-bug sweep of BUG-420, fix phase A, 2026-12-22) |
| Testcase | `review/impl_2026-12-21/bug_fix/check_b4_structural.py sva006` (same search, extended to every SVA ID in phase B) |
| Seed | - (structural search) |
| Reproduction | Search of `rtl/` and `verification/` on RTL 1853791: 0 files contain `assert property` or a `bind`; SVA IDs appear only in comments. Log `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\struct_sva006_before.log`. |
| Symptom | HDS 15.3 lists 30 assertions (SVA-001 to SVA-030) as verification methods of requirements; none exists. Bugs of other batches track 13 of them (SVA-003, 007, 010, 011, 014, 015, 021, 026, 027, 028 in B6; SVA-006 BUG-420; SVA-018 B2; SVA-019 B5). The other 17 have no owner: SVA-001 (REQ-FUNC-001/005), 002 (REQ-IF-005), 004 (REQ-RESET-001), 005 (REQ-MSG-006), 008 (REQ-IF-003/008/009), 009 (REQ-SAFE-005), 012 and 013 (REQ-BTL-003), 016 (REQ-RESET-003), 017 (REQ-MSG-001/010/012), 020 (REQ-FUNC-018), 022 (REQ-TT-006), 023 (REQ-TT-005), 024 (REQ-TT-004), 025 (REQ-IF-008..010), 029 (REQ-SAFE-004/005), 030 (REQ-SAFE-006). |
| Expected | Each requirement whose verification method names an SVA has that assertion in the repository, compiled in the simulation flow (or a formal run), or the HDS verification method is changed. |
| Root-cause analysis | HDS 15.3 lines 3768-3803; no `verification/sva/` folder; `verification/env/run_system.py` and `run_regression.py` do not pass `--assert` sources. Not an RTL logic defect. |
| Evidence | Fix phase B 2026-12-22 (Verilator 5.054, WSL Ubuntu-24.04; slang/yosys of OSS CAD Suite 20261220): before BUG-421_before_1 (no `assert property` in the repository); after `tb_sys_smoke_20261222T192157_253880Z` (18 SVA rows, `SVA-COV` counters). |
| Classification | Verification gap |
| Proposed action | Add one bind file per group (or extend the BUG-420 file) with the 17 properties, or reassign them to the B6 assertion bugs; otherwise change the HDS verification method of the listed requirements. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `verification/sva/canfd_sva_bind.sv` (new); HDS 15.3; DV spec sections 2 and 7; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Decision basis: add assertions. |
| Status | Closed |


### BUG-422 The CAN domain runs one clock with INIT = 0 on the old configuration copy at the INIT fall

| Field | Value |
|---|---|
| ID | BUG-422 |
| Title | The CAN domain runs one clock with INIT = 0 on the old configuration copy at the INIT fall |
| Review ID | none (found in fix phase B, 2026-12-22, by assertion SVA-006 of BUG-420) |
| Testcase | `tb_sys_smoke` with `verification/sva/canfd_sva_bind.sv --assert` (assertion `a_sva_006_cfg_swap_in_init`) |
| Seed | 1 |
| Reproduction | Integrated base (B1/B2/B3/B5 staged, before any B4 edit): `tb_sys_smoke_20261222T184634_691917Z` simulation_failed, `[2904000] Assertion failed ... a_sva_006_cfg_swap_in_init: SVA-006: w_cfg_can replaced at a clock edge where the CAN-domain INIT was 0` (all three nodes). Ledger `BUG-422/runs.json`. |
| Symptom | At the falling edge of the synchronized INIT, `o_init_can` of `m_canfd_cdc` is 0 for one CAN clock before the hold counter is loaded. In that clock the configuration copy `reg_cfg_can` still holds the old bundle, and the new copy is visible one clock later. |
| Expected | REQ-CLK-002 / HDS CDC-003: the CAN domain uses only a configuration copied while INIT is 1. SVA-006: a configuration that the CAN domain uses does not change while INIT is 0. |
| Root-cause analysis | `rtl/m_canfd_cdc.sv` `assign o_init_can = w_init_can_sync \| (reg_init_hold_cnt != 2'd0);`. The hold count is loaded from the compare of `w_init_can_sync` with `reg_init_can_d`, one clock after the fall. |
| Evidence | Fix phase B 2026-12-22: fail-before `tb_sys_smoke_20261222T184634_691917Z`; pass-after `tb_sys_smoke_20261222T192157_253880Z` (TB PASS 25 checks; SVA-006 hits `006_init0`=9698, `006_swap`=2 on n0). |
| Classification | RTL defect |
| Proposed action | Keep `o_init_can` at 1 in the gap clock: OR `reg_init_can_d` into `o_init_can` (one term). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 (per session goal "auto fix bugs with less RTL changes") |
| Resolution | `rtl/m_canfd_cdc.sv` (`o_init_can = w_init_can_sync \| reg_init_can_d \| (reg_init_hold_cnt != 2'd0)`); HDS CDC-003; committed on fix/impl-2026-12-21. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
| Status | Closed |

## 4. Closing rules

A `Fix RTL` bug is Closed only when its Resolution names the commit and the fail-before / pass-after run IDs of its ledger and `close-check` passes. An `Update document` bug is Closed when the HDS revision is committed.

## Integration note (2026-12-24)

All batches B1 to B6 are integrated and committed together on branch `fix/impl-2026-12-21`. The integrated regression passed: 208 of 208 unit runs and 65 of 65 system runs. Text above that says "awaiting B4", "awaiting regression" or "commit pending" describes the state before the integration. The fixes are commit c0261b7, merged into main by b1ea66d. `Fix RTL` bugs were closed after `close-check` passed; `Update document` bugs were closed because the revised document is in that commit.

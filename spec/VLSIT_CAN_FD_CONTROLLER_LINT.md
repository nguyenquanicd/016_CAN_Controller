# VLSIT CAN FD Controller — Lint Report

| Item | Value |
|---|---|
| IP | `016_CAN_Controller`, top `m_canfd_top` |
| Date | 2026-12-05 |
| RTL state | sections 1 to 7: `main` 666d79e (after DEC-178); section 8: after DEC-179, plus the `001_AsyncGrayFIFO` change 5d88bbb of 2026-12-05 (`o_rd_blk` added) |
| Tools | Verilator 5.053 (devel rev v5.052-352), slang 12.0.0 (OSS CAD Suite) |
| Evidence | [`lint/lint_20261205/`](../lint/lint_20261205/) (raw outputs of every run of section 4, unique-warning table, script) |
| Scope | Lint and elaboration warnings. The VLSIT RTL rule check is a different check; its status is in Appendix A only |

## 1. Summary

**Current state: section 10 (2026-12-23): no waivers; 19 warnings remain, all in `000_Common`. The text below is the state of 2026-12-05.**

- **Errors: 0** in every run (13 configurations, simulation and synthesis branch, Verilator and slang).
- **Warnings now (CFG-FULL, `-Wall`):** 92 in the simulation branch, 77 in the synthesis branch (`VLSIT_SYNTHESIS`). slang: 2 warnings, the same two unconnected `o_rd_blk` ports.
- **Over all 13 configurations of the synthesis branch:** 288 distinct warnings in 9 categories (section 4.3). Most are structural (open output pins, unused bits of wide bundles, logic removed by a parameter); none was found to be a functional defect of the CAN protocol logic.
- **Fixed in the RTL because of lint, elaboration or equivalence-check messages so far:** 9 issues (section 3). The largest: four wrong top connections found by slang on 2026-11-11 (DEC-114).
- **Waivers:** until 2026-12-05 no waiver had been approved (HDS 14.3 said "no waivers"). Section 5 gives a disposition for every warning group: fix in the RTL, waive with a stated reason, or open for a designer decision.
- **Clean-up done on 2026-12-05 (DEC-179, section 8):** the designer approved the dispositions of section 5. Done:
  - the RTL fixes L-01 and L-09 (both proven equivalent to the old modules);
  - the HDS text of L-04;
  - the waiver file `lint/vlsit_canfd_waiver.vlt` (143 entries).

  With the waiver file, every one of the 26 lint runs left only the 4 warnings of the open items L-05 and L-07, and 0 errors.
- **Open items closed on 2026-12-05 (DEC-180, section 9):** the parameter of L-07 and the three CSR fields of L-05 were removed. With the waiver file all 26 lint runs now give 0 warnings and 0 errors.
- **Items that needed a decision (not a lint formality; all closed, sections 8 and 9):**
  1. `PARA_CANFD_TX_PREFETCH` is declared but not used by `m_canfd_txh`. The HDS (REQ-MSG-016, DEC-027) specifies two different Tx commit modes, but the RTL builds the same logic for 0 and 1 (L-07).
  2. Three CSR fields have no consumer: `cfd_tt_cfg.eecs`, `cfd_tt_cfg.l2_sel` and `cfd_pn_cfg.pn_err_ign`. They have been open since DEC-114 (L-05).
  3. HDS 3106 says the BSP error-type pulses feed `m_canfd_irq`, but they are open in the top. The IRQ uses `o_evt_err_arb` and `o_evt_err_dat` instead (DEC-113), so the HDS text is out of date (L-04).

## 2. Method

### 2.1 Commands

Run in `rtl/` (the file list is `rtl/filelist.f`):

```powershell
# Simulation branch (as the system testbench compiles it)
verilator_bin --lint-only -Wall -Wno-fatal --top-module m_canfd_top -f filelist.f <-G overrides>
# Synthesis branch (as synthesis reads it): the VLSIT_CELL models are needed
verilator_bin --lint-only -Wall -Wno-fatal +define+VLSIT_SYNTHESIS --top-module m_canfd_top ../../000_Common/rtl_cells/*.sv -f filelist.f <-G overrides>
# Elaboration with slang
slang -D VLSIT_SYNTHESIS --top m_canfd_top ../../000_Common/rtl_cells/*.sv -f filelist.f
```

- **No `-Wno-<category>` was used.** `-Wno-fatal` only makes warnings non-fatal, so every warning is reported.
- The lint of DEC-178 used `-Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM`, which hides whole categories. Its count (53) is therefore not comparable with this report.

### 2.2 Configurations

The 13 configurations of [VLSIT_CAN_FD_CONTROLLER_SYN.md](VLSIT_CAN_FD_CONTROLLER_SYN.md) section 3 (file `lint/lint_20261205/configs.txt`):

| Name | Overrides |
|---|---|
| full | defaults (CFG-FULL) |
| full_pipe1, full_pipe2 | TXH_PIPE_STAGES 1, 2 |
| min | CFG-MIN |
| fdlite, fdlite_d16 | the reduced FD sets of SYN.md 3.1 |
| tt | TT_EN 1, TT_L2_EN 1, TRIG_NUM 32 |
| saf1, saf2 | SAF_LEVEL 1, 2 |
| saf2_noe2e | level-2 mechanisms without SM-08 |
| saf2_dcls, saf2_dcls_held, dcls_held | lockstep variants |

## 3. History of lint and elaboration runs, and what they changed

The raw logs of the runs before 2026-12-05 were not kept: `*.log` is ignored by git, and the review of 2026-11-14 counted about 270 lint logs in the folder at that time. The counts below come from the documents that recorded them.

### 3.1 Runs

| Date | Run | Result | Source |
|---|---|---|---|
| 2026-11-08 to 11-10 | Rule check and Verilator lint of each leaf module while it was generated | Reports `lint/rtl_rule_report_*.md` (60 files); lint logs not kept | `lint/`, review 2026-11-14 §F |
| 2026-11-09 | Verilator `-Wall` of BSP + CRC + STUF, and of EML (leaf review) | BSP: 0 errors, 1 UNUSEDSIGNAL (`i_tx_frame_can[127:54]`, `[47:31]`); EML: 0 / 0 | review 2026-11-14 App. B/C (RV:407, RV:516-517) |
| 2026-11-11 | slang on the whole top | 0 errors, 0 warnings; the check `empty-output-connection` found 4 wrong connections → DEC-114 | HDS DEC-114, log `lint/lint_top_slang_20261111.log` (not kept) |
| 2026-11-14 | Verilator `-Wall` of the default top (integration review) | 0 errors, 74 warnings: 41 PINCONNECTEMPTY, 12 BLKSEQ, 14 UNUSEDSIGNAL, 1 UNDRIVEN (`w_open_0455`, RV-006), 6 UNUSEDPARAM | review 2026-11-14 §4 |
| 2026-11-18 | slang elaboration with each safety parameter alone (`tools/saf_param_check.py`) | 14 elaborations pass | `lint/saf_param_check_20261118.md`, TEST-122 |
| 2026-12-01 | Verilator `-Wall` of the default top (DEC-171 closure) | 0 errors, 91 warnings: 12 BLKSEQ, 42 PINCONNECTEMPTY, 6 UNUSEDPARAM, 31 UNUSEDSIGNAL | `lint/structural_checks_20261201.md` |
| 2026-12-03 | Lint and multi-configuration elaboration after the BK merge | Done; no count recorded | `research/merge_vlsit_bk_analysis_2026-12-03.md` §5 |
| 2026-12-05 | slang elaboration of CFG-MIN (synthesis for SYN.md) | Error: range `[-1:0]` with RXBUF_MAX 0 → DEC-177 | HDS DEC-177 |
| 2026-12-05 | Formality read of the RTL (legacy copy, `runtime.zip`) | FMR_VLOG-091 ×42 → FM-089, reference design not set → DEC-178 | HDS DEC-178 |
| 2026-12-05 | This report: 13 configurations × 2 branches + slang | Section 4 | `lint/lint_20261205/` |

From 2026-12-01 to today the default simulation-branch count went from 91 to 92:
- +2 PINMISSING, because `o_rd_blk` was added to the shared async FIFO on 2026-12-05;
- −1 PINCONNECTEMPTY (which connection changed was not traced).

### 3.2 Issues fixed in the RTL

| ID | Found by | Date | Module | Message | RTL fix | Decision |
|---|---|---|---|---|---|---|
| H-01 | slang `empty-output-connection` | 2026-11-11 | m_canfd_top | Output of `u_wprot` unused | `u_csr.i_apb_*` now come from `u_wprot.o_apb_*`; before this, write protection did nothing | DEC-114 (1) |
| H-02 | slang | 2026-11-11 | m_canfd_top | Tx result crossing CDC-013 not connected | `u_txh.i_tx_result_*` now come from `u_cdc.o_tx_result_*_bus`; before this, the BUS domain read a CAN-domain signal directly | DEC-114 (2) |
| H-03 | slang | 2026-11-11 | m_canfd_top | Output `u_pwr.o_can_rx` unused | Bit timing now takes the selected bus pair, not the primary pin | DEC-114 (3) |
| H-04 | slang | 2026-11-11 | m_canfd_top | `u_safe.i_fault_event_can` driven by its own output (loop) | Connected to the CAN-domain detectors (EML counter compare, TT RAM events) | DEC-114 (4) |
| H-05 | Verilator UNDRIVEN | 2026-11-14 | m_canfd_top | `w_open_0455` (time-master status) has no driver | Status exported by `m_canfd_tt` through the status bundle | RV-006, DEC-160, DEC-171 |
| H-06 | Verilator (review) | 2026-11-14 to 12-01 | top, pwr, irq, eml, bsp | Unconnected or tied stubs of the integration review | Connected; the unused set is listed again in 12-01 | DEC-171 |
| H-07 | slang error; Verilator ASCRANGE/SELRANGE | 2026-12-05 | m_canfd_tt, m_canfd_top | Range `[PARA_CANFD_RXBUF_MAX-1:0]` = `[-1:0]` with RXBUF_MAX 0 | `LPARA_RXB_SEEN_W` = max(1, RXBUF_MAX), tie-0 in the top | DEC-177 |
| H-08 | Formality FMR_VLOG-091 / FM-089 | 2026-12-05 | m_canfd_txh | 7 functions read module signals that are not their arguments | Every value is now passed as an argument, with packed header views | DEC-178 |
| H-09 | Formality (same run) | 2026-12-05 | skill rule set | No rule prevented H-08 | New RTL rules COM-06 purity, COM-12, P34–P36, skill rule R-102 | DEC-178, skill update |

Waived so far: none. Category suppressions were used in some runs: `-Wno-UNUSEDSIGNAL` and `-Wno-UNUSEDPARAM` in the DEC-178 run, and `-Wno-lint -Wno-style` in the simulation build commands. These were tool options, not reviewed waivers.

## 4. Current results (2026-12-05)

### 4.1 Count per configuration, simulation branch

| Config | BLKSEQ | PINCONNECTEMPTY | PINMISSING | UNUSEDPARAM | UNUSEDSIGNAL | WIDTHEXPAND | WIDTHTRUNC | UNSIGNED | ALWCOMBORDER | SYNCASYNCNET | Total |
|---|---|---|---|---|---|---|---|---|---|---|---|
| full, full_pipe1, full_pipe2, tt | 12 | 41 | 2 | 6 | 31 | | | | | | 92 |
| min | 12 | 41 | 2 | 6 | 83 | 69 | 4 | 2 | | | 219 |
| fdlite | 12 | 41 | 2 | 6 | 82 | 69 | 9 | 2 | | | 223 |
| fdlite_d16 | 12 | 41 | 2 | 6 | 83 | 69 | 10 | 2 | | | 225 |
| saf1 | 12 | 41 | 2 | 7 | 31 | | | | | | 93 |
| saf2 | 12 | 41 | 2 | 7 | 17 | | | | 1 | | 80 |
| saf2_noe2e | 12 | 41 | 2 | 7 | 22 | | | | 1 | | 85 |
| saf2_dcls, saf2_dcls_held | 12 | 41 | 2 | 7 | 20 | | | | 1 | 1 | 84 |
| dcls_held | 12 | 41 | 2 | 6 | 34 | | | | | 1 | 96 |

### 4.2 Count per configuration, synthesis branch (`VLSIT_SYNTHESIS`)

There is no BLKSEQ in this branch. All 12 BLKSEQ and 5 of the 6 UNUSEDPARAM of the simulation branch are in the metastability model of the shared synchronizers, which exists only outside `VLSIT_SYNTHESIS`. The reset synchronizer cell adds 2 SYNCASYNCNET.

| Config | PINCONNECTEMPTY | PINMISSING | SYNCASYNCNET | UNUSEDPARAM | UNUSEDSIGNAL | WIDTHEXPAND | WIDTHTRUNC | UNSIGNED | ALWCOMBORDER | Total |
|---|---|---|---|---|---|---|---|---|---|---|
| full, full_pipe1, full_pipe2, tt | 41 | 2 | 2 | 1 | 31 | | | | | 77 |
| min | 41 | 2 | 2 | 1 | 83 | 69 | 4 | 2 | | 204 |
| fdlite | 41 | 2 | 2 | 1 | 82 | 69 | 9 | 2 | | 208 |
| fdlite_d16 | 41 | 2 | 2 | 1 | 83 | 69 | 10 | 2 | | 210 |
| saf1 | 41 | 2 | 2 | 2 | 31 | | | | | 78 |
| saf2 | 41 | 2 | 2 | 2 | 17 | | | | 1 | 65 |
| saf2_noe2e | 41 | 2 | 2 | 2 | 22 | | | | 1 | 70 |
| saf2_dcls, saf2_dcls_held | 41 | 2 | 3 | 2 | 20 | | | | 1 | 69 |
| dcls_held | 41 | 2 | 3 | 1 | 34 | | | | | 81 |

slang (synthesis branch, defaults; and SAF_LEVEL 2 + SAF_DUP_EN 1 + TT_EN 1): 0 errors, 2 warnings `unconnected-output-port` (`o_rd_blk` at `m_canfd_cdc.sv:391` and `:464`).

### 4.3 Distinct warnings over the 13 configurations (synthesis branch)

288 distinct warnings: 136 WIDTHEXPAND, 90 UNUSEDSIGNAL, 41 PINCONNECTEMPTY, 11 WIDTHTRUNC, 3 SYNCASYNCNET, 2 PINMISSING, 2 UNUSEDPARAM, 2 UNSIGNED, 1 ALWCOMBORDER. The complete list, with the configurations of each warning, is in `lint/lint_20261205/syn_branch_unique_warnings.json`.

## 5. Analysis and disposition of every warning group

Disposition legend:
- **FIX** — change the RTL (proposed; not done in this report).
- **WAIVE** — keep the RTL; the reason is stated. Every waiver is proposed and needs the designer's approval.
- **OPEN** — the designer must first decide on the specification or the function.

| ID | Category | Where | Count | Analysis | Disposition |
|---|---|---|---|---|---|
| L-01 | PINMISSING (Verilator), unconnected-output-port (slang) | `m_canfd_cdc.sv:391`, `:464`: output `o_rd_blk` of `m_vlsit_afifo_top` | 2, all configs | `o_rd_blk` was added to the shared FIFO on 2026-12-05 (001 commit 5d88bbb). It is 1 only while the FIFO software reset blocks the read side. The CAN side ties `i_rst_n_sw` inactive, and `o_empty` already includes the same term, so the CAN logic does not need it. | **FIX**: write `.o_rd_blk ()` in both instances. The open pin is then visible and becomes a PINCONNECTEMPTY covered by L-02. No function change |
| L-02 | PINCONNECTEMPTY | `m_canfd_top` 29, `m_canfd_dcls` 8, `m_canfd_cdc` 4 | 41, all configs | Explicit empty connections `.o_x ()` of outputs that the integration does not use. **(a)** CDC FIFO status: `o_full_thr`, `o_overflow`, `o_empty_thr`, `o_underflow`, `o_rx_overflow_can`, `o_rx_near_empty_bus`, `o_rx_underflow_bus`, `o_sts_ready_can`, `o_sts_valid_bus`, `o_pnf_ready_bus`. **(b)** Message RAM per-client ECC and timeout pulses: `o_rx_err_cor/unc`, `o_tx_err_cor/unc`, `o_tx_fetch_timeout`. The safety flags use the aggregated `o_ecc_*_event`, `o_ram_*_event` instead. **(c)** BSP error-type pulses and EML recovery status: `o_evt_crc/stuff/form/ack_err`, `o_evt_pxe`, `o_recovery_count/done`, `o_tt_ref_result_timestamp`. They are open in the main core and in the lockstep shadow (8 in `m_canfd_dcls`); see L-04. **(d)** `o_saf_run_mask_bus` of `m_canfd_safe`. **(e)** CSR read-back outputs of hardware-loaded status fields (`o_cfd_hpm_sts_hp_vld`, `o_cfd_rx_sts_ovr`, `o_cfd_wksrc_*`, `o_cfd_wksrc_slp_blk`): software reads the value through APB, and no logic needs the stored value (HDS CSR connection table, lines 2676-2679: "status in, hardware load"). **(f)** CSR fields without a consumer: `o_cfd_pn_cfg_pn_err_ign`, `o_cfd_tt_cfg_eecs`, `o_cfd_tt_cfg_l2_sel`; see L-05. | **WAIVE** (a), (b), (d), (e): reason "output of a reused or generated module not needed by this integration; the open pin is written explicitly". **WAIVE** (c) after the HDS text of L-04 is corrected. **OPEN** (f) |
| L-03 | UNUSEDSIGNAL: parts of wide bundles | `w_rx_frame_bus[127:96,63:54,47:32]` (top:362); `i_tx_frame_can`, `i_tt_ref_frame_can` bits (bsp:105, :112); `i_rx_frame_can` bits (tt:153); `reg_active_header1[31:27,22]` (txh:266); `i_mram/rxh/txh_fault_addr[31:16]` (faddr); `i_ref_id[2:0]` (tt:113); `i_apb_pprot[2,0]` (csr:188); `i_apb_paddr[1:0]` (regpar); `w_flush[2]`, `i_burst[2]`, `w_flush_active[2]` (dma) | 16 | Frame and record bundles have one fixed layout (DEC-111), and each consumer reads only its own fields (first seen 2026-11-09, BSP). The fault-address inputs are 32 bits wide, but the message RAM address is at most 16 bits (`PARA_CANFD_MRAM_AW` default 14). The register block reads only `PPROT[1]` of the APB protection bits. Word-aligned registers ignore `paddr[1:0]`. In `m_canfd_dma` (4 channels), bit 2 of `i_burst` and `w_flush_active` is never read. That channel has no burst or flush path in the RTL; this was not traced to the HDS DMA section. | **WAIVE**: reason "fixed-layout bundle or bus field; the unused bits are defined by the layout, not by this consumer". For the DMA bit 2: waive only after checking against the HDS DMA channel table |
| L-04 | PINCONNECTEMPTY (c) and HDS text | BSP `o_evt_crc_err`, `o_evt_stuff_err`, `o_evt_form_err`, `o_evt_ack_err`, `o_evt_pxe` | 5 (+5 in the shadow) | HDS 3106 (BSP port table) says these pulses are "for `m_canfd_irq`". `m_canfd_irq` has no such inputs: since DEC-113 the error interrupts come from `o_evt_err_arb` and `o_evt_err_dat`, and the error type is in the LEC/DLEC fields. | **WAIVE** the RTL. **FIX the HDS text** of the BSP port table (3106) so that it matches DEC-113 |
| L-05 | PINCONNECTEMPTY (f): CSR fields without a consumer | `cfd_pn_cfg.pn_err_ign`, `cfd_tt_cfg.eecs`, `cfd_tt_cfg.l2_sel` | 3 | Software can write these fields, but the hardware ignores them. DEC-114 (2026-11-11) already listed them as "not implemented" (`pn_err_ign`: ASM-019). `refo`, `o_init_set_can`, `dma_lim` and `saf_clk` of the same list were implemented later (DEC-160, DEC-171). The other fields stay open. | **OPEN**: implement them, or remove them from the CSR and the HDS (a register-map change) |
| L-06 | UNUSEDSIGNAL: logic of a mechanism or feature turned off by a parameter | `w_clk_chk_en_bus`, `w_cfd_saf_clk_win_len`, `w_cfd_saf_clk2_*`, `w_cfg_bus_vec`, `w_wr_blocked_apb` (top:520-527); `i_txc_chk_en_bus`, `reg_key_par0/1` (txh, SM-12 off); `i_trg_chk_en_can`, `reg_trigger_par` (tt, SM-13 off); `i_rx_frame_sig`, `w_*_sig_*` (rxh, cdc, SM-08 off); `i_dma_lim` (dma, SM-14 off); `s_w_bsp_e2e_event_can`, `s_w_saf_fault`, `s_w_st_cmp_event` (dcls shadow); `w_rxb_set_can[63:1]` (top:1104, RXBUF_MAX 0); `m_canfd_pn` ports (50, PN_EN 0); `w_data_bit_pos[8:6/7]` (bsp:383, DATA_MAX 8/16) | 74 over the configs | Each warning appears only in the configurations that switch the feature off (safety level, DCLS, PN, RXBUF_MAX, DATA_MAX). The same signals are used when the feature is on. They are counted in the configs where it is on, and are absent from the lint of those configs (for example UNUSEDSIGNAL 31 → 17 at saf2). Synthesis removes the dead logic: the flip-flop counts of SYN.md 4.1 differ between the configs. | **WAIVE**: reason "parameter-disabled feature; the signal is used when the feature is built" |
| L-07 | UNUSEDPARAM | `m_canfd_txh.sv:44` `PARA_CANFD_TX_PREFETCH` | 1, all configs | The parameter goes from the top to `m_canfd_txh` (top:1926) but is never read. REQ-MSG-016, DEC-027, 10.12.5, WF-047 and SVA-019 specify two commit modes, prefetch (1) and re-scan (0). The RTL builds one behavior for both values. The DEC-178 equivalence run with TX_PREFETCH 0 agrees with this: it found no difference between the two values. Which of the two modes the RTL implements was not analysed. | **OPEN**: implement the second mode, or remove the parameter and change REQ-MSG-016/DEC-027 to the implemented mode. Not a waiver, because the HDS promises a function the RTL does not have |
| L-08 | UNUSEDPARAM | `m_canfd_regpar_map.svh:3` `LPARA_REGPAR_W` | 1 (SAF_REG_EN builds) | Generated header (`tools/make_regpar_map.py`). The width is written for reference; the logic uses the offsets and masks. | **WAIVE**: reason "generated constant, kept for documentation"; or FIX by not emitting it in the generator |
| L-09 | ALWCOMBORDER | `m_canfd_clkmon.sv:75`, `p_com_gray2bin` | 1 (saf2 family) | The Gray-to-binary loop assigns `w_bin_bus[15]`, then each lower bit from the bit above it, in the same `always_comb`. In loop order every bit is written before it is read, so the logic is combinational (XOR prefix). Verilator cannot see the loop order and flags it. The RTL rule checker also reports the same loop as COM-07 (`g_i`). | **FIX** (proposed, cosmetic): `w_bin_bus[g_i] = ^(w_gray_bus >> g_i)`, or a generate loop of assigns. This removes both messages without a function change; otherwise WAIVE with the reason above |
| L-10 | SYNCASYNCNET | `VLSIT_CELL_SYNC_2FF_RN.sv:31` `reg_chain` in `u_rst.u_vlsit_rst_sync_0/1` | 2, all configs | Reset synchronizer: the chain is reset asynchronously, its output is the synchronous de-assertion of a reset, and the same flop is the async reset of the domain. This is the intended structure of a reset synchronizer (VLSIT_CELL, rule R-032). | **WAIVE**: reason "reset synchronizer cell; asynchronous assert, synchronous de-assert by design" |
| L-11 | SYNCASYNCNET | `m_canfd_dcls.sv:203` `reg_rel` | 1 (DCLS builds) | Release delay of the shadow core reset (DEC-168/169): it is reset by `i_rst_n_can`, and after the delay its last stage releases `w_rst_n_shadow` and enables the compare (`reg_cmp_en`). The same flop is used as reset and as data on purpose. | **WAIVE**: reason "reset-release delay of the lockstep shadow; async assert, synchronous release, compare enable after release". A VLSIT_CELL reset synchronizer is an option for R-032 uniformity |
| L-12 | WIDTHEXPAND | `m_canfd_txh` 134, `m_canfd_top` 2 | 136 (min, fdlite, fdlite_d16) | With TXBUF_MAX 4 or 8 the buffer index is 2 or 3 bits wide and indexes 32-bit request vectors (`[31:0]` needs 5 bits). A narrower index is zero-extended, which is correct. In CFG-FULL (32 buffers) the widths match and there is no warning. | **WAIVE**: reason "parameter-scaled index narrower than the fixed 32-bit CSR vector; zero extension is the intended value" |
| L-13 | WIDTHTRUNC and UNSIGNED | `m_canfd_rxh.sv` 776-1000 (8), `m_canfd_tt.sv:990-991`, `m_canfd_bsp.sv:707`; UNSIGNED at rxh:830 and tt:990 | 11 + 2 (min family) | A 6-bit buffer or element index selects into an array sized by a small parameter (`[0:0]` with RXBUF_MAX 0, `[15:0]` with RXF_MAX 16, payload `[63:0]` with DATA_MAX 8). Each access is inside a guard that compares the index with the parameter (for example `7'(w_trigger_msg) < 7'(PARA_CANFD_RXBUF_MAX)`, `32'(idx) >= PARA_CANFD_RXBUF_MAX`, `reg_field_idx < len*8`). With RXBUF_MAX 0 the guard is constant false (the UNSIGNED message), and the branch is removed. The truncated bits are 0 whenever the access is enabled (COM-12, by construction; not proven formally). DEC-177 added the tt:991 warning knowingly. | **WAIVE**: reason "guarded index into a parameter-sized array; out-of-range values never reach the access"; reviewed under COM-12 |
| L-14 | BLKSEQ | `000_Common/rtl_lib/m_vlsit_rst_sync.sv` 129-149, `m_vlsit_afifo_cell_sync.sv` 181-192 | 12, simulation branch only | Blocking assignments to local variables (random generator state, counters) of the metastability model inside `ifndef VLSIT_SYNTHESIS`. They are simulation code of the shared library (R-034), not synthesized. | **WAIVE** for this IP: reason "simulation-only metastability model of the shared library; absent in the synthesis branch". Owner: `000_Common` |
| L-15 | UNUSEDPARAM | `m_vlsit_rst_sync.sv` 29-31, `m_vlsit_afifo_cell_sync.sv` 38-39 (`LPARA_TYPE_*`) | 5, simulation branch only | The type selectors are used only by the synthesis-branch generate. The simulation model does not read them. | **WAIVE**: same reason as L-14. Owner: `000_Common` |
| L-16 | UNUSEDSIGNAL | `m_vlsit_csr_canfd.sv:1180` `w_rd_ack_fall` | 1 | Generated register block (APB-CSR-Generator). REQ-RTL-001 delivers it as generated. | **WAIVE**: reason "generated by APB-CSR-Generator, delivered unchanged (REQ-RTL-001)"; report the warning to the generator owner |

### 5.1 Disposition count

| Disposition | Warning groups | Distinct warnings (13 configs, synthesis branch, + 17 of the simulation branch) |
|---|---|---|
| FIX in the RTL (proposed) | L-01, L-09 | 3 |
| FIX in the HDS | L-04 | text only; the 5 + 5 open pins are waived |
| WAIVE (proposed) | L-02 (a,b,c,d,e), L-03, L-06, L-08, L-10 to L-16 | about 283 + 17 |
| OPEN, designer decision | L-05, L-07 (closed by DEC-180: cause removed) | 4 |

Waiver file: `lint/vlsit_canfd_waiver.vlt`, created on 2026-12-05 after the designer's approval (section 8).

- Each waived warning has one `lint_off -rule <RULE> -file "*<file>" [-match "*<signal>*"]` entry, grouped under its waiver ID.
- Rules whose message names no signal are waived for the whole rule in that file: WIDTHEXPAND, WIDTHTRUNC, UNSIGNED and BLKSEQ, all in the files of L-12 to L-14.
- The waivers are kept out of the RTL.
- HDS 14.3 now allows waivers only through this file.

## 6. Recommendations (status after section 8)

1. ~~Decide L-07 (`PARA_CANFD_TX_PREFETCH`) and L-05 (three CSR fields)~~: done, both removed (DEC-180, section 9).
2. ~~Apply the two small RTL fixes L-01 and L-09~~: done (section 8). The full system regression was not rerun; only 4 tests were run.
3. ~~Correct the HDS BSP port table (L-04) and HDS 14.3~~: done (DEC-179).
4. Run future lint without `-Wno-<category>` options and compare against this baseline (`lint/lint_20261205/`). A new warning means either a new waiver ID or a fix.
5. Ask the owners of `000_Common` (L-14, L-15) and APB-CSR-Generator (L-16) to clean their warnings at the source.

## 7. Not checked

- Lint with a commercial tool (Spyglass, Ascent or similar): not available. Verilator and slang do not cover every rule of those tools (CDC, RDC, X-propagation, naming).
- The exact command of the 2026-12-05 DEC-177 lint count (75 warnings) was not recorded, so it is not compared here.
- L-13: that the out-of-range index bits are 0 is argued by construction from the guards, not proven formally.
- L-07: analysed in section 9 (one commit mode, scan after the result).
- The CDC and RDC structure was not checked by lint; see `lint/structural_checks_20261201.md` and the CDC section of the HDS.

## 8. Clean-up of 2026-12-05 (DEC-179)

The designer's order of 2026-12-05 was "clear issues based on your suggestion". The originals of the two changed modules and all evidence are in [`research/lint_fix_20261205/`](../research/lint_fix_20261205/).

### 8.1 Status per item

| ID | Disposition | Done |
|---|---|---|
| L-01 | FIX | `m_canfd_cdc`: `.o_rd_blk ()` with a comment in both FIFO instances. PINMISSING ×2 gone; the slang `unconnected-output-port` ×2 gone |
| L-09 | FIX | `m_canfd_clkmon`: `generate` with `assign w_bin_bus[g_bin] = ^w_gray_bus[15:g_bin]`. ALWCOMBORDER gone; rule COM-07 gone |
| L-04 | HDS FIX + WAIVE | BSP port table changed (the 5 pulses are not connected; error type from `o_lec`/`o_dlec`; IRQ from `o_evt_err_arb`/`o_evt_err_dat`). The pins are waived |
| L-02, L-03, L-06, L-08, L-10 to L-16 | WAIVE | Entries in `lint/vlsit_canfd_waiver.vlt`. L-03: the DMA bit 2 was checked against the HDS. Channel 2 is "a Tx buffer is free" (HDS port `o_dma_req_tx`), and REQ-IF-008, -011 and -012 define burst and flush only for the Rx and Tx-event FIFOs |
| L-05 | OPEN, then removed | Not waived: `cfd_pn_cfg.pn_err_ign`, `cfd_tt_cfg.eecs`, `cfd_tt_cfg.l2_sel`. Fields removed by DEC-180 (section 9) |
| L-07 | OPEN, then removed | Not waived: `PARA_CANFD_TX_PREFETCH`. Parameter removed by DEC-180 (section 9) |

### 8.2 Checks

| Check | Result |
|---|---|
| Formal equivalence old/new, Yosys + slang (`research/lint_fix_20261205/equiv_mod.py`) | `m_canfd_clkmon`: 515/515 `$equiv` proven. `m_canfd_cdc`: 27898/27898 proven (70 s). Sensitivity: a mutant that takes binary bit 3 from Gray bit 3 alone gives 14 unproven cells, exit 1. A first mutant (`[14:g_bin]`) only failed elaboration (reversed range) and is not counted |
| Lint matrix, 13 configurations × 2 branches, without the waiver file (`lint_after_fix/`) | 0 errors. PINMISSING and ALWCOMBORDER gone. PINCONNECTEMPTY 41 → 43 (the two explicit `o_rd_blk` pins); the other counts unchanged |
| The same with `--waiver lint/vlsit_canfd_waiver.vlt` (`lint_with_waiver/`) | 0 errors. In all 26 runs only 4 warnings remain: PINCONNECTEMPTY `o_cfd_pn_cfg_pn_err_ign`, `o_cfd_tt_cfg_eecs`, `o_cfd_tt_cfg_l2_sel` (L-05) and UNUSEDPARAM `PARA_CANFD_TX_PREFETCH` (L-07) |
| slang, defaults (synthesis branch) and SAF_LEVEL 2 + SAF_DUP_EN 1 + TT_EN 1 | 0 errors, 0 warnings |
| RTL rule check, old vs new file | `m_canfd_cdc`: same 12 findings. `m_canfd_clkmon`: COM-07 removed, no new finding (a CMT-01 of the first version was fixed with a comment) |
| System tests (suite `system_suite_20261205T155350_435366Z`) | `tb_sys_clkm` (SAF_MASK_N 2064, the clock monitor) 5 checks, `tb_sys_smoke` 22, `tb_sys_fd` 1171, `tb_sys_saf_a` (SAF_MASK_N 2056) 14: all pass. Bus monitor fail 0 and scoreboard unmatched 0 in each; 94 to 136 s each |

How to repeat:

```powershell
python lint/run_lint_matrix.py <out> --waiver lint/vlsit_canfd_waiver.vlt
```

- Exit 1 while L-05 and L-07 were open; exit 0 since DEC-180 (section 9).
- After a later RTL change, regenerate the unique-warning tables with `lint/lint_20261205/uniq.py`. Rerun `lint/make_waiver.py` only after the new warnings have been reviewed and given an ID in section 5.

### 8.3 Not checked by this clean-up

- The full 59-build regression was not rerun after DEC-179. The two changes are proven equivalent at module level, and 4 system tests were run.
- The commercial-tool lint and CDC remain open (section 7).

## 9. Removal of L-05 and L-07 (DEC-180, 2026-12-05)

The designer's order of 2026-12-05 was "1. remove the parameter, fix the HDS; 2. update the CSR, remove the unused fields". The originals and all evidence are in [`research/txprefetch_csr_20261205/`](../research/txprefetch_csr_20261205/).

### 9.1 What changed

| ID | Change |
|---|---|
| L-07 | `PARA_CANFD_TX_PREFETCH` removed from `m_canfd_txh` and `m_canfd_top` (declaration and override). The RTL has one Tx transfer register and one commit mode. After the result of a frame (sent, error, cancellation) the handler scans and fetches the next winner. After a lost arbitration it offers the same frame again (state RESULT of `m_canfd_txh`). The HDS was rewritten to this mode: REQ-MSG-016, 10.12.3, 10.12.5, WF-047 (figure redrawn), TEST-046, SVA-019, COV-010, ASM-014. The parameter-table row was deleted and DEC-027 is marked superseded |
| L-05 | `cfd_pn_cfg.pn_err_ign` [1], `cfd_tt_cfg.eecs` [7] and `cfd_tt_cfg.l2_sel` [6] are now reserved (read 0, write ignored), in the workbook and in `regs_canfd.json`. The descriptions that named them were corrected: `cfd_tt_clk.ecs`, `cfd_tt_clk.sgt`, `cfd_feat0.tt_l2_en`, and the HDS text of 10.15.6, WF-068 and ASM-019. `rtl/csr/m_vlsit_csr_canfd.sv` was regenerated with APB-CSR-Generator commit 7230ab2 (version 3.5), 769 ports instead of 772. The three open pins were removed from `m_canfd_top` |

Generator choice: the generator of today (3.7, a5ec92e) changes the APB error and strobe logic (272 lines differ from the delivered block for the same workbook). Commit 7230ab2 reproduces the delivered block exactly, apart from the date line and the stride rename already recorded in DEC-162. It was therefore used for the change (`spec/csr/CSR_GENERATED.md`).

### 9.2 Checks

| Check | Result |
|---|---|
| Regeneration of the unchanged workbook with 7230ab2 | Same as the delivered `m_vlsit_csr_canfd.sv` except the date line and 4 stride constant names (DEC-162) |
| Regeneration of the edited workbook against the delivered block (`regen_new/diff_vs_old.txt`) | Only the date line and the lines of the three removed fields differ |
| Formal equivalence old/new `m_canfd_txh` (Yosys + slang, TXBUF_MAX 4) | 3181 of 3181 `$equiv` proven (119 s) |
| Formal equivalence old/new `m_vlsit_csr_canfd` (gold without the 3 output ports) | 10973 proven, 6 unproven: `w_cfd_pn_cfg_value[1]`, `w_cfd_tt_cfg_value[7:6]` and `w_rdata_nxt[1,6,7]`, the read data of the three bits that are now reserved (expected) |
| Lint matrix, 13 configurations x 2 branches, with the waiver file (`lint_with_waiver/`) | 26 of 26 runs: 0 warnings, 0 errors |
| slang, defaults (synthesis branch) and SAF_LEVEL 2 + SAF_DUP_EN 1 + TT_EN 1 | 0 errors, 0 warnings |
| RTL rule check, old vs new `m_canfd_txh` and `m_canfd_top` | Same 29 findings (only line numbers moved), no new finding |
| System tests (`tests.txt`, `tests_run.log`) | Suite `system_suite_20261205T162056_752619Z`, 13 tests, all pass: `tb_sys_pnwake` 60 checks, `tb_sys_regp` (SAF_MASK_N 2052) 16, `tb_sys_smoke` 22, `tb_sys_fd` 1171, the TT tests `tb_sys_tt` 21, `ttb` 9, `ttg` 16, `ttm` 3, `ttn` 9, `ttr` 8, `ttw` 6 (TT_EN_N 1), `tb_sys_txcd` (SAF_MASK_N 2304) 8, `tb_sys_txcp` 7. Bus monitor fail 0 and scoreboard unmatched 0 in each; under 5 min each, 35 min in total |

### 9.3 Not checked

- The full 59-build regression was not rerun. The change of `m_canfd_txh` is proven equivalent; the CSR change is limited to three read bits. The tests of 9.2 were run.
- No test checks the error counters during sleep. HDS 10.15.6 now states the behavior from reading the RTL only.
- HDS 10.12.6 and the WF-048 note still say "a failed attempt is an error or a lost arbitration". REQ-MSG-018 and the RTL do not count a lost arbitration. This inconsistency is older than DEC-180; it was corrected on 2026-12-06 by DEC-181 (ISO 11898-1:2024 6.5.3: a lost arbitration is not counted; `dar` still stops after a lost arbitration, a design choice).

## 10. Removal of all waivers (2026-12-23, designer's order: fix the RTL first)

The order: every warning and every waiver is fixed in the RTL when possible; what cannot be fixed is reported with its reason. Sections 5 and 8 describe the state of 2026-12-05 and are kept as history.

### 10.1 Result

Verilator `-Wall` and slang, 20 configurations, simulation and synthesis branch, no waiver:

| | Before | After |
|---|---|---|
| Distinct Verilator warnings | 440 | 19, all in the shared library `000_Common` |
| slang warnings | - | 0 |
| Errors | 0 | 0 |
| Waiver entries | 168 | 0 |

### 10.2 What was changed

| Old ID | Change in the RTL |
|---|---|
| L-02, L-04 | Six status outputs of `m_canfd_cdc` without a reader were removed. The other open outputs are connected to nets named `w_unused_*` in `m_canfd_top`. **This declares them as unused; it does not remove the logic.** The ports are kept because unit benches observe them. |
| L-03 | Bits of a fixed-layout bundle or bus field without a function in the module are read by one named net `w_unused_*`, with a comment that gives the reason. This is a declaration, too. |
| L-06 | Signals of a feature that a parameter leaves out: declared inside the generate branch of the feature, or read by a named net in the "not built" branch. |
| L-08 | The generator writes the width as a comment, not as an unused constant. |
| L-11 | The reset flop of the lockstep shadow is separate from the compare delay. |
| L-12, L-13 | Explicit casts, or arrays read through a guarded index. |
| L-16 | Generator patch `spec/csr/CSR_Generation_7230ab2_w1cs.patch`; the register block was generated again. |

### 10.3 Warnings that remain, with the reason

| Rule | Where | Count | Why it is not fixed here |
|---|---|---|---|
| SYNCASYNCNET | `000_Common/rtl_cells/VLSIT_CELL_SYNC_2FF_RN.sv`, instances `u_vlsit_rst_sync_0` and `_1` | 2 | This is what a reset synchronizer does: the flop chain is cleared asynchronously, and its output is the asynchronous reset of the domain. Without this structure the reset release would not be synchronous. |
| BLKSEQ | `000_Common/rtl_lib/m_vlsit_rst_sync.sv` (5), `m_vlsit_afifo_cell_sync.sv` (7) | 12 | Variables of the metastability model (random state, counters), simulation branch only; absent with `VLSIT_SYNTHESIS`. The value is used again in the same clock, so a plain change to `<=` alters the model. The file belongs to the shared library that every IP uses. |
| UNUSEDPARAM | the same two files (`LPARA_TYPE_DFF2`, `_SYNC2`, `_SYNC3`) | 5 | The constants select the cell in the synthesis branch; the simulation branch does not read them. Same shared library. |

The last two groups can be fixed in `000_Common` itself. That changes all IPs and needs its own order.

### 10.4 RTL rule check

`vlsit_rtl_check.py` on all files of `rtl` and `rtl/csr`, run again on 2026-12-25: 67 ERROR and 8 WARN remain. The earlier count of 65 ERROR covered the `.sv` files only; the include file `m_canfd_regpar_map.svh` adds the two rows HIE-01 and SEC-8.1 (its six FIL-01 rows are fixed). The engineer (Nguyen Quan) accepted the remaining rows on 2026-12-25 (BUG-609, BUG-610).

| Rule | Where | Count | Why it is not fixed |
|---|---|---|---|
| P14 | `m_canfd_top` 47, `m_canfd_txh` 4, `m_canfd_rxh` 3, `m_canfd_mram` 1 | 55 | `$error` in a generate block is an IEEE 1800 elaboration task. It stops the build for an illegal parameter value (REQ-PARAM-002). The checker takes it for a simulation task. Placing it under `ifndef VLSIT_SYNTHESIS` would silence the checker but also remove the check from synthesis. |
| NAM-TBL | `m_vlsit_csr_canfd` | 10 | Data ports whose register or field name contains `clk` (for example `cfd_tt_clk`, `clk_err`). They are not clocks. The names come from the register map; a new name would change the software interface. |
| PAR-03 | `m_vlsit_csr_canfd` | 8 | The numbers are copy indexes of a repeated register in the read decode (`32'd2` with element `[2]`). A named constant would only repeat the number. |
| HIE-01 | `m_canfd_regpar_map.svh` | 1 | Generated include file with constants only; it holds no module by design. |
| SEC-8.1 | `m_canfd_regpar_map.svh` | 1 | The file is included inside the module `m_canfd_regpar`. IEEE 1800-2017 22.7 does not allow `` `timescale `` inside a design element. |

## Appendix A — RTL rule check (not lint)

**State of 2026-12-05; the current result is in section 10.4.**

Current run: `vlsit_rtl_check.py check rtl`, report `lint/lint_20261205/rule_check_rtl_20261205.md`.

**Result: FAIL**, with 58 ERROR and 228 WARN. Some of these findings existed before the rules were added; the rule set grew from v2 to the R-100…R-102 rules of 2026-12-05.

ERROR:

| Rule | What it checks | Count |
|---|---|---|
| CMT-05 | Comment line length | 15 |
| FIL-06 | Port groups without a group comment | 9 |
| PAR-01 | Localparam outside the parameter port list | 7 |
| FIL-01 | Header field missing (for example in the generated `.svh`) | 6 |
| COM-11 | Nesting depth | 5 |
| NAM-07 | Port name longer than 30 characters (`m_canfd_dcls`) | 3 |
| COM-07 | Same loops as L-09 and `m_canfd_e2e_sig` | 3 |
| R-019 | if / else-if chain of 3 or more conditions instead of `case` | 2 |
| FIL-05 | Port columns not aligned | 2 |
| ARI-05 | Remainder operator: bsp:705, pn:125 | 2 |
| SEC-8 | (see the report file) | 1 |
| HIE-01 | File without a module (the generated `.svh`) | 1 |

WARN:

| Rule | Count |
|---|---|
| CMT-01 | 158 |
| PAR-03 | 47 |
| HIE-02 | 12 |
| NAM-08 | 9 |
| COM-12 | 2 |

The generated register block `m_vlsit_csr_canfd.sv` is included in the count, although REQ-RTL-001 exempts it. A rule-by-rule disposition of these findings is a separate task.

# m_canfd_top: the 23 inputs that still have no driver, analysis and proposed fixes (2026-11-11)

Evidence: the leaves `rtl/m_canfd_*.sv`, the register block, the workbook descriptions and HDS 11.3, 18 and CDC-004..CDC-008.
Nothing below is applied unless it says "applied".

## 0. Applied in this step (unambiguous by name, meaning and domain)

| Connection | Reason |
|---|---|
| `u_rxh.i_rx_frame_word0/flags_dlc/timestamp/payload` = slices `[31:0]`, `[53:48]`, `[95:64]`, `[FRAME_W-1:128]` of `u_cdc.o_rx_frame_bus` | Rx bundle layout of `m_canfd_cdc` (word 0 identifier, word 1 flags and DLC, word 2 timestamp, payload from word 4) |
| `u_cdc.i_tt_trigger_*_can`, `i_tt_window_seq_can` from `u_tt.o_tx_trigger_*_can`, `o_tx_window_seq_can`; `u_tt.i_tx_trigger_ready_can` from `u_cdc.o_tt_trigger_ready_can`; `u_bsp.i_tt_window_seq_can` from `u_tt.o_tx_window_seq_can` | same names, same CAN domain |
| `u_cdc.i_wake_can` = `u_pwr.o_wake_req` | the CDC holds the wake request until the BUS acknowledge |
| `u_tt.i_matrix_cycles_last` = `cfd_tt_cfg.ccm` (cfg bundle, now 291 bits) | field text: "last basic cycle of the matrix" |
| `u_csr.i_cfd_sts_red_act` = `u_pwr.o_bus_sel` (sts bundle, now 128 bits) | field text: redundant bus pair in use |
| `u_csr.i_cfd_ecnt_rp` = bit 7 of REC in the sts bundle; `u_txh.i_cfd_sts_bus_off` = the `bo` bit of the sts bundle | REC >= 128 is the receive error passive state; no logic needed |
| `u_mram.i_tt_we`, `i_tt_wdata` = 0 | the trigger RAM is read only |
| `u_dma.i_level` = `PARA_CANFD_DMA_HS` per channel | handshake build parameter (to be confirmed) |
| `u_tdc.i_tx_bit` = `u_bsp.o_can_tx` | the transmitted bit that the loop delay is measured from |

**Correction of an earlier wiring:** `u_tt_miss.i_ttb_miss_set_bus` was connected to `u_txh` and is now `u_cdc.o_ttb_miss_set_bus` (the
CAN-side miss set that crossed by CDC-008); `u_txh.o_ttb_miss_set_bus` goes to `i_ttb_miss_local_set_bus`, which is its meaning.

## 1. Interrupt causes: `u_cdc.i_event_can`, `u_irq.i_event_local_bus` (a port with no connection yet)

Found while checking: **`u_cdc.o_event_bus[18]` has no producer**, so the bus-off INIT request of DEC-110 never fires, and no interrupt
cause reaches `m_canfd_irq`. The cause index is the bit of `cfd_irq_raw` (DEC-109). Sources by domain:

| Bit | Cause | Domain | Producer today | Missing |
|---|---|---|---|---|
| 30 | dom_to | CAN | `u_bsp.o_evt_dom_to` | none |
| 20, 19 | per_dat, per_arb | CAN | `u_bsp.o_err_start` with `o_err_phase_data` | two pulses (an AND gate): new bsp outputs `o_evt_err_dat`, `o_evt_err_arb` |
| 18, 17, 16 | bus_off, err_psv, err_wrn | CAN | `u_eml` **levels** | rising-edge pulses: new eml outputs `o_evt_bus_off`, `o_evt_err_psv`, `o_evt_err_wrn` |
| 22 | ts_wrap | CAN | `u_ts.o_ts_wrap_event` (CAN clock) | none |
| 23 | tout | BUS | `u_ts.o_tout_event` | to the local vector |
| 31, 21, 15..12, 10, 9, 8..0 | hpm, ram_flt, txe_*, tx_can, tx_done, rxb_new, rx0/1_* | BUS | `u_rxh.o_cfd_irq_*`, `o_cfd_rx_ram_flt_event`, `u_txh.o_evt_*`, `u_mram` | none; Rx buffer `rxb_new` and `tx_emp` have no producer |
| 29, 28, 27 | saf_oth, saf_unc, saf_cor | BUS | `u_safe.o_saf_irq_event_bus` (one pulse) | which of the three bits |
| 24 | wake | BUS | `u_cdc.o_wake_bus` | none |
| 26, 25 | tt_err, tt_mark | BUS | built inside `m_canfd_irq` from the TT vector | none |

**Proposal 1:** add the three pulses to `u_bsp` (two) and `u_eml` (three, edge of the level), connect the CAN vector in the top by
concatenation (unused bits 0), connect the BUS vector the same way. For `saf_*` take the one pulse of `u_safe` for `saf_oth` (bit 29) until
the designer splits the cause. For `rxb_new` and `tx_emp` decide: add a producer in `u_rxh` and `u_txh`, or declare the causes unused.

## 2. Power and wake-up: `u_pwr.i_tx_pending`, `i_tt_active`, `i_wake_bus_event`, `i_wake_trcv_event`; `u_cdc.i_tx_res_trig_*_can`

| Input | Analysis | Proposal |
|---|---|---|
| `i_tx_pending` | A Tx frame is waiting or on the bus (CAN domain) | `u_cdc.o_tx_frame_valid_can` (a frame is waiting) or a new `u_bsp` output for a frame in progress; the sleep refusal of the field text needs both |
| `i_tt_active` | TT runs: `tt_mode` not 0 and no fatal failure | new `u_tt.o_tt_active_can` |
| `i_wake_trcv_event` | pin `i_trcv_wake` (CDC-002: two-flop synchronizer, then an edge) | the synchronizer and edge detector do not exist in any leaf: a new wake-up leaf or a new `u_pwr` input |
| `i_wake_bus_event` | a dominant level of at least `wup_len` on the bus | **`cfd_wake.wup_len` is read by no module**: the wake-up detector (filter of `wup_len` plus `wake_bus` enable) is missing |
| `u_cdc.i_tx_res_trig_started/expired_can` | trigger started or expired flags of the Tx result | `u_bsp` has no such output; they come with the TT trigger result |

**Proposal 2:** one new CAN-domain leaf `m_canfd_wake` with the inputs `i_wake_bus_en`, `wup_len` (cfg bundle), the synchronized
`i_can_rx` and the pin `i_trcv_wake`, and the outputs `o_wake_bus_event`, `o_wake_trcv_event`; one new `u_tt.o_tt_active_can`; `i_tx_pending`
from `u_cdc.o_tx_frame_valid_can` OR the frame in progress (new `u_bsp` output). The unit of `wup_len` (bit times or CAN clocks) is not in the HDS:
**a question to the designer**.

## 3. TTCAN: `u_tt.i_swatch_en`, `i_event_sync_en`, `i_rx_new_data_can`; `u_csr.i_cfd_tt_sts_master_st`, `i_cfd_tt_gap_in_gap`

| Input | Analysis | Proposal |
|---|---|---|
| `i_swatch_en` | the stop watch is on when `tt_clk.sws` is not 0 | remove the port and use `|i_swatch_src` inside `u_tt` (no new register) |
| `i_event_sync_en` | `u_tt` already checks `tt_mode` = event-synchronised before it uses it; the hint `u_bsp.o_hard_sync_en` is the unrelated CAN hard synchronization | remove the port, or tie it to 1; decide |
| `i_rx_new_data_can` | Rx buffer new-data flags for the TT cycle; the flags live in BUS (`u_rxh`) | a crossing like the trigger flags, or declare the TT use of the flag unused |
| `master_st` | role of the node (0 slave, 1 current master, 2 backup master) | new `u_tt.o_tt_master_state_can` |
| `in_gap` | `reg_gap_active` exists in `u_tt` but is not an output | new `u_tt.o_tt_in_gap_can` |

## 4. Safety: `u_safe.i_fault_event_bus`, `i_fault_event_can_bus`; `cfd_saf_adr_err.addr`

`i_fault_event_bus` (14 pulses, bit order ram_cor to san_err) can be filled where a detector exists: `ram_cor`, `ram_unc`, `ram_wdt` from `u_mram`
(`o_ecc_cor_event`, `o_ecc_unc_event`, `o_ram_wdt_event`), `lk_viol` from `u_wprot.o_lock_violation`. The other flags have no detector in any leaf yet
(`reg_par`, `clk_err`, `cnt_cmp`, `st_cmp`, `e2e_err`, `txc_par`, `trg_par`, `dma_wdt`, `dup_cmp`, `san_err`). `i_fault_event_can_bus` is the crossing
of the CAN events by CDC-008, but **`m_canfd_cdc` has no such port**. `adr_err.addr` has three sources (`u_rxh`, `u_txh`, `u_mram` fault address).
**Proposal 4:** connect the four existing detectors, tie the other bits to 0 and list them as "mechanism without detector" in the HDS (the build
parameter of each stays legal but does nothing); add a 14-bit CAN-to-BUS event crossing to `u_cdc` for `o_fault_event_can`; take the address of the first
fault in the order mram, rxh, txh by a small select leaf, or decide that three registers are needed.

## 5. CSR left: `data_max`, `sts.act`, `rxb_nd0/1`, `rx_sts.ovr`

| Input | Analysis | Proposal |
|---|---|---|
| `feat0.data_max` | 3-bit code of `PARA_CANFD_DATA_MAX` (8, 12, 16, 20, 24, 32, 48, 64) | the code table is not in the HDS: the natural order 0 to 7 in that list, **confirm** |
| `sts.act` | 2 bits: 0 synchronizing, 1 idle, 2 receiving, 3 transmitting; `u_bsp.o_sts_act` is 1 bit | `u_bsp.o_sts_act` becomes 2 bits with that code |
| `rxb_nd0/1.newd` | one `hw_we` for the 32-bit field; `u_rxh` gives a set mask | `u_rxh` gives `hw_we` and `hw_wdata` = current OR set mask (as `u_txh` does) |
| `rx_sts.ovr` | sticky handoff overrun at the CDC Rx FIFO | `u_cdc.o_rx_overflow_can` is a CAN pulse: cross it as a bit of the done or sts bundle; sticky mirror load as `wksrc` |

## 6. Decisions needed

1. Interrupt causes: add the pulses to `u_bsp` and `u_eml` (Proposal 1); `saf_*` split; `rxb_new`, `tx_emp` producer or unused.
2. Wake-up: new leaf `m_canfd_wake` and the unit of `wup_len`; `i_tx_pending` and `i_tt_active` sources.
3. TT: remove `i_swatch_en` and `i_event_sync_en`; Rx new data crossing or unused; `master_st`, `in_gap` outputs.
4. Safety: detectors that do not exist, CDC-008 port in `u_cdc`, fault address source.
5. CSR: `data_max` code, 2-bit `act`, `rxb_nd` pair, `ovr` crossing.

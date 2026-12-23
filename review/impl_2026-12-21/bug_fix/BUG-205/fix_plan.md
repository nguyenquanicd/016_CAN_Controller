# Fix plan - BUG-205 (PB-26) Filter walk never ends for `sf_num` above 128

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_rxh.sv:236-237`: `reg_filter_count` is 8 bits (loaded from `sf_num`, `:659`), `reg_filter_idx` is 7 bits. The end test `{1'b0, idx} + 8'd1 >= count` (`:740`) is never true for count 129..255, and `idx + 7'd1` (`:749`) wraps 127 → 0, so FILTER_ISSUE0..FILTER_EVAL loops forever for a frame that matches no element; `flt_busy` stays 1, the CDC FIFO head is never popped and reception stops. `sf_num` is an 8-bit rw field without clamp (`csr:4040`). |
| Reproduction | `b2_rxh_205` (CASE=205): `sf_num = 200`, all elements 0 (disabled), one base frame: no pop within 3000 clocks, filter index 109 at timeout. FAIL from the checker, run `BUG-205_before_1`. |
| Requirement clauses | REQ-MSG-003 "up to 128 standard ... and up to 64 extended filter elements" - **covered** (standard). Extended list: `ef_num` 7 bits (`csr:4068`), index 7 bits: for 65..127 the walk ends but reads up to 127 elements, i.e. beyond the 64-element section into the next Message RAM section - **newly found**, same fix (clamp to 64). Rx FIFO size `cfg_num` 7 bits (`rxh:102-`, `f_index_inc :354-357`) with 6-bit indexes: for `num` 65..127 the index wraps at 64 while `fill` counts to `num` (full/overwrite wrong, elements beyond 64 never written) - **newly found** (documented limit 0..64, HDS section 7 / CSR table); same for `m_canfd_txh` Tx event FIFO `txe_num` (6-bit indexes) - **newly found**. All are "out-of-range configuration" items of the same class. |
| Similar-bug sweep | `similar.txt` (`_num` fields wider than their index): see the three items above. `m_canfd_dma` uses `rxf_num` only for a compare - not a defect. TT matrix `tm_num`: checked by `m_canfd_tt` against `TXBUF_MAX` (`cfe`) - not a defect. |
| Change | `m_canfd_rxh`: effective counts `w_sf_num_eff = (sf_num > 8'd128) ? 8'd128 : sf_num`, `w_ef_num_eff = (ef_num > 7'd64) ? 7'd64 : ef_num`, `w_rxf0_num_eff/w_rxf1_num_eff = (num > 7'd64) ? 7'd64 : num` (used in `f_index_inc`, `f_ack_count`, full/wm, overwrite) - Option A. `m_canfd_txh`: `w_txe_num_eff` same clamp for the event FIFO. |
| Side effects | (1) A driver that writes a value above the limit now gets the limit instead of a hang - intended. (2) Status `full` of a FIFO configured with 65..127 elements now compares with 64 - intended. (3) Combinational compare on a configuration value: no timing risk. |
| Behavior choices for the engineer | **Decision needed D-205:** handling of out-of-range sizes. Option A (recommended): clamp in the handlers (register reads back the written value; the HDS states the effective value). Option B: clamp in the CSR write (generated CSR, workbook "max" attribute; read-back shows the limit; owned by B4). Option C: treat as illegal and set a configuration error flag (no flag exists; new CSR bit). |
| Documents | HDS CSR table rows `cfd_sf_cfg.sf_num`, `cfd_ef_cfg.ef_num`, `cfd_rxfN_cfg.num`, `cfd_txe_cfg.num`: "values above the limit act as the limit"; 10.11.2 filter walk bound `min(sf_num,128)`. Bug report. |
| Stimulus / oracle / coverage | `tb_b2_rxh.sv` CASE 205; phase B adds CASE 2051 (rxf0 `num` = 80: after 64 stores `full` = 1, indexes 0..63). |
| Testcases (<= 5) | 1 `b2_rxh_205` fail-before/pass-after; 2 `b2_rxh_2051` (FIFO num clamp, new); 3 `b2_rxh_209` (normal filter walk, sf_num 2); 4 `tb_sys_filter` (system filter regression). |
| Files to change | `rtl/m_canfd_rxh.sv`, `rtl/m_canfd_txh.sv`; HDS CSR notes, 10.11.2; bug report. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL; D-205 option A (clamp in the handlers). B4 BUG-410 adds the top clamp + cfg_fix.

## Implementation note (phase B, 2026-12-22)

Only the filter-list clamp is needed: `w_sf_num_eff = min(sf_num, 128)` and `w_ef_num_eff = min(ef_num, 64)` in `m_canfd_rxh`. The FIFO/Tx-event size part of the phase-A sweep is not a defect: the rxh FIFO selection already rejects `num > PARA_CANFD_RXF_MAX`, and `m_canfd_txh.w_txe_cfg_valid` already checks `num <= PARA_CANFD_TXE_MAX`. No change to `m_canfd_txh` for this bug.

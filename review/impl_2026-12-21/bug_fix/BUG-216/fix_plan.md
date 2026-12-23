# Fix plan - BUG-216 (F-40) Unused payload bytes in the last fetched word of a Tx element are not cleared

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_txh.sv:1359`: FETCH_WAIT stores the whole RAM word `i_tx_ram_rdata` into `reg_tx_frame[128 + idx*32 +: 32]`; the record is cleared at selection (`:1190`) and the number of words is `ceil(bytes/4)` (`:1188`), so whole unused words are zero, but for a byte count that is not a multiple of 4 (DLC 1-3, 5-7) the bytes after the last data byte keep the RAM content. All pipeline branches share this path. |
| Reproduction | `b2_txh_216` (CASE=216): classic DLC 1, RAM word 2 = 0xAABBCCDD, record payload word 0 = 0xAABBCCDD (expected 0x000000DD). FAIL from the checker, run `BUG-216_before_1`. |
| Requirement clauses | REQ-MSG-021 "All unused payload bytes and words are zero" (Tx direction) - **covered**. HDS 10.12.1 "only the words that the DLC needs are read" - covered, no change. SM-08 E2E signature over the Tx record (DEC-166, `m_canfd_cdc`) uses payload words: unused bytes now zero - **newly found consequence** (signature value changes, check unaffected because both sides see the same record). DLC clamp to the element size (`:775-783`) gives a multiple of 4 - no partial word. RTR: no payload words - out of scope. |
| Similar-bug sweep | `similar.txt`: `m_canfd_rxh.sv:406-408` writes whole bundle words; the Rx bundle comes from `m_canfd_bsp`, which clears `reg_rx_payload` at frame start (`bsp:1425`) and shifts in only received bytes (`bsp:1475`), so unused Rx bytes are zero - not a defect. `bsp:1546` (loop-back copy of the Tx payload) inherits the fixed Tx record - part of this fix by construction. |
| Change | Add `reg_payload_last_bytes[1:0]` loaded at selection (`:1188`) with `w_selected_payload_bytes[1:0]`; in FETCH_WAIT `3'b000` store `i_tx_ram_rdata & w_last_mask` where `w_last_mask = ((reg_payload_word_idx + 1) >= reg_payload_words && reg_payload_last_bytes != 0) ? (32'hFFFF_FFFF >> (6'd8 * (3'd4 - reg_payload_last_bytes))) : 32'hFFFF_FFFF` (one new 2-bit register, reset 0, cleared in IDLE selection). |
| Side effects | (1) Frame engine sends only DLC bytes: bus unchanged - none. (2) The E2E signature (SM-08) of a frame changes value for odd DLC - none (both sides recompute). (3) One more flop pair and a 32-bit AND in the fetch path: timing of `reg_tx_frame` load adds one gate level - low. |
| Behavior choices for the engineer | None. |
| Documents | HDS section 9 Tx element row "2 to 17 data" add "bytes after the DLC in the last word are not sent and are zero in the Tx record (REQ-MSG-021)". TEST-069 expectation unchanged. Bug report. |
| Stimulus / oracle / coverage | `tb_b2_txh.sv` CASE 216. |
| Testcases (<= 5) | 1 `b2_txh_216` fail-before/pass-after; 2 `txh-pipeline` case 15 (payload fetch, DLC 1, byte 0 0xA5) stages 0/1/2; 3 `tb_sys_e2e` (system, SM-08 signature over the Tx record, build `-DSAF_MASK_N=128`). |
| Files to change | `rtl/m_canfd_txh.sv`; HDS section 9; bug report. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL as planned (no option).

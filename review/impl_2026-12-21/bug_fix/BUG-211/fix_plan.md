# Fix plan - BUG-211 (PB-32) Tx arbitration key uses bits [17:0] of base-frame identifiers

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_txh.sv:530-531` (`gen_hdr_flat`): the key `{PRIO, header0[28:0], header0[30]}` takes the 29 identifier bits unmasked; `f_win_pair` (`:512-514`) compares `{id[28:0], xtd}`. A base buffer (XTD = 0) whose `header0[17:0]` is not zero gets a larger key than an extended frame with the same 11-bit base identifier and a smaller extension, and two base frames with the same identifier are ordered by bits the bus never sends. Affects `prio_mode = 0` in every pipeline branch; `prio_mode = 1` uses PRIO only. |
| Reproduction | `b2_txh_211` (CASE=211): buffer 0 base id 0x123 with `[17:0]` = 0x3FFFF, buffer 1 extended 0x123<<18: buffer 1 is offered first. FAIL from the checker, run `BUG-211_before_1`. |
| Requirement clauses | HDS 10.12.3 row `prio_mode` = 0 "a base frame beats an extended frame with the same base identifier" - **covered**. HDS section 9 Tx word 0 "base identifier left-aligned in bits 28 to 18" (bits [17:0] a software duty, not stated as "ignored") - **newly found**: the HDS does not say what hardware does with non-zero bits; the frame engine sends only 11 bits for a base frame, so the key must ignore them too. Equal keys → lower buffer number (`:512` index tie-break) - covered, unchanged. |
| Similar-bug sweep | `similar.txt` (`hdr0`, `header0[..][28:0]`): only `gen_hdr_flat`. The Tx event word 0 (`:1447`) copies header0 unchanged - not a defect (software readback of its own element). Rx filter uses `{rdata[10:0], 18'd0}` for standard elements (`rxh:699-700`) - not a defect. |
| Change | `:530`: `assign w_txb_key_flat[g_hdr*35 +: 35] = {reg_header1[g_hdr][31:27], (reg_header0[g_hdr][30] ? reg_header0[g_hdr][28:0] : {reg_header0[g_hdr][28:18], 18'd0}), reg_header0[g_hdr][30]};` |
| Side effects | (1) Base buffers with non-zero low bits now tie on equal 11-bit identifiers and fall back to the buffer number (as the bus would) - intended. (2) `run_txh_functions.py` compares the selection functions with a frozen baseline using its own key packing (the generate is stripped) - no effect on that flow; `run_txh_pipeline` unchanged. (3) SM-12 parity covers the cached header, not the key - none. |
| Behavior choices for the engineer | None (the alternative "document that software must keep [17:0] zero, no RTL change" was rejected by the Fix RTL decision). |
| Documents | HDS 10.12.3 row 1 add "for a base frame only identifier bits 28 to 18 enter the key"; section 9 Tx word 0 add "bits 17 to 0 are ignored for XTD = 0". Bug report. |
| Stimulus / oracle / coverage | `tb_b2_txh.sv` CASE 211. |
| Testcases (<= 5) | 1 `b2_txh_211` fail-before/pass-after (stages 0); 2 `txh-pipeline` cases 3/7/16 (key order, equal keys, prio_mode 1) stages 0/1/2; 3 `tb_sys_arb` (system arbitration order). |
| Files to change | `rtl/m_canfd_txh.sv`; HDS 10.12.3, section 9; bug report. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL as planned (no option).

## Test update (phase B, R-014)

`verification/tests/txh_pipeline/tb_txh_pipeline.sv` cases C3 and C7 used base-frame word-0 values 120/110/100/10 with the identifier in bits 6:0, so their expected winner depended on bits 17:0, which HDS section 9 defines as zero and BUG-211 removes from the key. The values are now left-aligned (`<<18`, the base identifier field 28:18); the ordering the cases check is unchanged. Result after the change: after-RTL PIPE 0/1/2 PASS 186/186, frozen baseline RTL (`--baseline`) PASS, original 1853791 txh with the updated bench PASS, `--negative` 17/17 cases detected, run_txh_functions 294144 comparisons 0 mismatches (runs under verification/sim/txh_pipe_*_20261222T1315*).

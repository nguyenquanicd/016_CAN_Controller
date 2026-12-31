# Fix work of the implementation review 2026-12-21 - decisions for the engineer (phase A result)

Date 2026-12-22. Every bug of B1..B4 was reproduced on the unmodified RTL ed45112 (Verilator 5.054, WSL) or by a structural/elaboration check; none was disproved. No RTL was edited. Per-bug fix plans: `wt/Bn/.../bug_fix/BUG-*/fix_plan.md`; batch summaries are copied next to this file.

Approving 'all recommendations' means: every decision below takes its Recommended option, the new bugs (BUG-125, 126, 218, 219, 322, 323, 421) become Fix RTL, BUG-203 keeps its severity, BUG-123 becomes Update document (B1 option A).

## B1


1. BUG-106 - IDLE SOF rule. A: remove the idle-count >= 11 term in IDLE (recommended); B: preset the idle counter to 11 when INTERM ends; C: lower the IDLE threshold to 3.
2. BUG-109 - FDF=1 element sent with FD off. A: Classical frame with DLC = min(DLC, 8) (recommended); B: keep DLC 9..15 with 8 bytes (legal ISO).
3. BUG-110 - phase of an FD CRC error. A: DLEC for frames with BRS, LEC otherwise (recommended); B: always LEC.
4. BUG-117 - who holds cfg_fix after a rejected tuple. A: BTL level output (B1 only, changes the port meaning); B: CSR/wprot sets cfg_fix while timing_cfg_valid = 0 (B4, recommended). B1 does the BSP hold in both cases.
5. BUG-118 / BUG-126 - suppressed flags. A: gate only the flag bit error for silent and monitor nodes (recommended); B: route them like restricted operation (no flag, counters frozen); C: A plus internal read for rules 2/6. The tb_sys_monitor expectation (REC 49, DEC-139) has to be re-derived in any case.
6. BUG-119 - Tx element with RTR=1 and RTR_EN=0. A: send as a data frame (recommended, B1 only); B: do not send, report failed/cancelled (TXH, B2).
7. BUG-123 - SM-06 scope. A: correct REQ-SAFE-007 / SM-06 / FM-02 to "error-counter mirror" (recommended; changes the confirmation from Fix RTL to Update document); B: add a bit-timing mirror (B1 RTL + B4 port through top/DCLS).
8. BUG-125, BUG-126 - confirm the new bugs (Engineer Confirmation = Pending in `B1_bug_report.md`).


## B2


| ID | Bug | Question | Options | Recommendation |
|---|---|---|---|---|
| D-204 | 204 | Overwrite-guard protocol | A seqlock (odd mark before data, even after; 2-bit gen, +1 write per overwrite store); B mark + wider generation (layout change); C document only | A |
| D-205 | 205 | Out-of-range sf_num/ef_num/FIFO num | A clamp in the handlers; B clamp in CSR (generator, B4); C config-error flag | A |
| D-206 | 206 | Bits above TXBUF_MAX | A hardware clears them via txh hw write; B CSR parameter mask (regenerate, B4) | A |
| D-208 | 208 | Cancel without request | A ignored and cleared by hardware; B keep as pre-cancel and document | A |
| D-209 | 209, 219 | w1c vectors with hardware set | A new CSR access "w1c + per-bit hw set" (generator + regen, B4); B 32 one-bit fields; C rxh-side delay (partial) | A (B if the generator cannot be changed) |
| D-213a | 202, 213 | Frames completing during the soft-reset drain | A discard + set `ovr`; B discard, no `ovr`; C store (current), rewrite HDS | A |
| D-213b | 203, 213 | Pend latch in rxh in addition to the idle term | keep (1 flop) / rely on idle only | keep |
| D-203 | 203 | Severity: system window judged unreachable (FIFO freed after the store) | keep High / lower to Medium as structural HDS-consistency defect | engineer to decide (R-004); not written in the bug report |
| D-214 | 214 | Clear `cfd_hpm_sts.hp_vld` on soft reset | yes / no (document) | yes |
| D-215 | 215 | Add TXH_PIPE_STAGES, RXHOLD_DEPTH, RXFIFO_NUM to the HDS illegal list | A add to HDS and check; B check HDS list only | A |
| D-217a | 217 | Scope of "highest priority" in a merged window | A union of descriptors received for the current seq; A' wait for closing descriptor; B HDS-only | A |
| D-217b | 217 | `ttb_miss` in a merged window | only if no buffer of the window started / per descriptor (current) | first |


## B3


| ID | Bug | Question | Options | Recommended |
|---|---|---|---|---|
| D-302-1 | 302 | Count in the first reference of a node out of synchronisation | A 0; B count + 1 | A |
| D-305-1 | 305 | Result for a reference frame dropped before its start | A cancel (TT maps it to txu); B new "not started" flag | A |
| D-306-1 | 306 | Watch_Trigger_Gap for the current master in a gap | A ignored (the master ends the gap itself); B wtr if its gap-ending reference did not go out | A |
| D-308-1 | 308 | Alternative: reset `appwd_lim` to 0 | A gate by mode (plan); B CSR reset 0 | A |
| D-309-1 | 309 | How TT learns that software cleared `swe` | A synchronised `swe` level, re-arm at its falling edge; B W1C pulse through the CDC command word; C HDS: automatic re-arm | A |
| D-310-1 | 310 | Skip speed | A one entry per CAN clock + HDS constraint (fewer other-cycle entries between two matching triggers than clocks per NTU); B look-ahead priority encoder | A |
| D-311-1 | 311 | Tx trigger inside an open window | A extend to mark + tew, same tag (merged-window semantics); B Tx_Single always opens a new tagged window | A |
| D-314-1 | 314 | "Tx_Merged not followed by Single/Merged" | A next word in list order; B next word with an overlapping cycle code | A |
| D-314-2 | 314 | "Rx near Tx_Ref" and "trigger before the end of the reference message" (need the reference length in NTU) | A HDS: software rules, not checked by hardware; B new CSR "minimum first mark" + check | A |
| D-314-3 | 314 | Two triggers with the same mark and overlapping cycle codes (not checked today) | A check at load against the previous word; B software rule | A |
| D-315-1 | 315 | S3 reaction | A hardware INIT set (HDS drops "bus monitoring"); B TT-forced monitor mode without INIT; C silent at once + INIT after the CDC | A |
| D-315-2 | 315 | Error level decrease | A S1/S2 re-evaluated per matrix cycle, S3 until INIT; B sticky until INIT (HDS text) | A |
| D-316-1 | 316 | ECS only for the current time master | A yes (REQ-TT-013); B any node (today) | A |
| D-316-2 | 316 | Include run-time `tmark`/`tm_src` (DEC-142) | A same change; B separate bug | A |
| D-317-1 | 317 | Event when a message but no reference was seen before the Watch in state OUT | A wtr + tt_fail (S3); B iwt | A |
| D-317-2 | 317 | "Freezes" after iwt | A cycle time holds at 0xFFFF until a reference; B wraps, iwt once | A |
| D-317-3 | 317 | Level after iwt | A 3 until the first reference, then 0; B 3 until INIT | A |
| D-318-1 | 307/308/318 | tt_mode 1 with INIT = 0 | A event-driven CAN: no schedule, no reference, NTU stopped, sleep allowed; B NTU runs, no schedule | A |
| D-319-1 | 319 | csm on which state changes | A every change incl. OUT->FIRST and SCHEDULE<->GAP; B only FIRST->SCHEDULE/GAP and back to OUT | A |
| D-321-1 | 321 | rdlc reset | A 0x4 + range check; B 0x1 + check; C check only | A |


## B4


| # | Bug | Options | Recommendation |
|---|---|---|---|
| D1 | 401 | A level INIT request in m_canfd_safe (clear on INIT = 1); B hardware-over-software priority for cfd_ctrl.INIT in the CSR | A (no hand edit of generated CSR) |
| D2 | 402 | a gate with pn_active and let o_clk_stop_ack accept "SLEEP & pn_active" instead of INIT; b gate in every sleep state; c keep, document | a |
| D3 | 403 | level semantics while listening vs edge + pending latch | level |
| D4 | 404 | refused latch until sleep_req falls vs done-handshake compare | latch |
| D5 | 409 | pn_on (HDS text) vs pn_active (current) for o_clkc_stop_ack | pn_on |
| D6 | 410 | clamp in top + cfg_fix (B4) vs clamp in rxh (B2, BUG-205) vs both | top + cfg_fix; B2 may still widen the index |
| D7 | 411 | (a) TDC_EN must equal FD_EN (drops lint `no_tdc`) vs TDC_EN <= FD_EN; (b) add `-Werror-USERERROR -Werror-USERFATAL` to the Verilator flows (run_regression.py, run_system.py, lint) because Verilator 5.054 only warns on $error with -Wno-fatal; (c) add RXFIFO_NUM, CELL_TYPE, RXHOLD_DEPTH, TXH_PIPE_STAGES rows to HDS 8 | (a) HDS as written, (b) yes, (c) yes |
| D8 | 412 | generate-if removal vs rewording REQ-PARAM-001 to "no effect" | removal |
| D9 | 413 | AUTO_MASK with an unbuilt mechanism: $error (HDS) vs silent mask (current) | $error |
| D10 | 414 | extend parity to the 16 BUS-only registers vs reword REQ-SAFE-003 to the DEC-164 scope | extend (safety claim) |
| D11 | 415 | saf_oth also for RAM errors or not | not (three disjoint flags) |
| D12 | 417 | protect bits 19/20 in the window + add to workbook vs document as run-time | protect |
| D13 | 419 | per output: flop (irq, trcv_en, saf_err, mram_be) vs REQ-RTL-002 exception (o_can_tx path, o_mram_req handshake) | flops + 2 documented exceptions |
| D14 | 420 | SVA location (`verification/sva/` bind, Verilator --assert) vs formal; CDC audit inside or outside this bug | bind file; CDC audit as a separate vlsit-cdc-review task |
| D15 | 421 | Pending engineer confirmation (new bug) | add the 17 properties or reassign to B6 |

Side effects of D7 on the flow: lint configs `no_tdc` (TDC_EN=0, FD=1) and `dmahs_tsext` (TS_W=64) become illegal;
`verification/env/tools/dead_reg_check.py` flips `flip:FD_EN`, `flip:TDC_EN`, `flip:TT_L2_EN`, `flip:TT_EXTSYNC_EN`,
`flip:SAF_TRG_EN` must be paired. System tests checked: tb_sys_trgp (TT_EN_N=1, SAF_MASK_N=2560) and tb_sys_dma (3072) stay legal.


## Cross-batch coordination (from the summaries)

- One CSR workbook edit and one regeneration (APB-CSR-Generator 7230ab2): B3 rdlc reset, B4 BUG-417 fields, B2 D-209 access type if chosen, B5 BUG-514 numcfg description.
- One owner for m_canfd_top.sv edits: B4 agent applies the B2/B3/B4 top changes.
- sf_num clamp: B4 BUG-410 (top + cfg_fix) and B2 BUG-205 share a root cause; one change.
- Flow change (D7b): add -Werror-USERERROR -Werror-USERFATAL to the Verilator flows; lint configs no_tdc and dmahs_tsext become illegal.

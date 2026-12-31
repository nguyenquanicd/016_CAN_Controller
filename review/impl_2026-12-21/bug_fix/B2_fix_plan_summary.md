# B2 fix plan summary - implementation review 2026-12-21 (phase A)

| Item | Value |
|---|---|
| Batch | B2: `m_canfd_txh`, `m_canfd_rxh`, `m_canfd_mram`, `m_canfd_rst`, `m_canfd_dma` |
| RTL | ed45112 (branch `fix/impl-2026-12-21-B2`), unmodified; nothing committed |
| Simulator | WSL Ubuntu-24.04, Verilator 5.054 (`tools/verilator-5.054`). Earlier Verilator 5.020 runs are **superseded** and not in the ledgers |
| Engineer decision | "Fix RTL" for BUG-201..217, Nguyen Quan, 2026-12-22 |
| Date | 2026-12-22 |

## 1. Bugs

| BUG ID | Review ID | Severity | Reproduced (run ID) | Root cause (file:line) | Planned change | Risk | Decision needed | HDS sections |
|---|---|---|---|---|---|---|---|---|
| BUG-201 | PB-23 | High | Yes, `BUG-201_before_1` (`b2_txh_201`) | `m_canfd_txh.sv:1086-1089` | net fill update `fill + push - pop_count`; events from the net value | Low | N | 10.12.5 |
| BUG-202 | PB-24 | High | Yes, `BUG-202_before_1` (`b2_rxh_202`) | `m_canfd_rxh.sv:604-617` | reset independent of the frame take (with BUG-213) | Low | Y (D-213a) | 10.10 |
| BUG-203 | PB-33 | High | Yes (unit), `BUG-203_before_1` (`b2_rxh_203`); system window judged not reachable, reclassification proposed | `m_canfd_top.sv:1175`, `m_canfd_rxh.sv:601` | idle term at the reset FSM + `reg_srst_pend` in rxh (with BUG-213) | Low | Y (D-213b, severity) | 10.10 |
| BUG-204 | PB-25 | High | Yes, `BUG-204_before_1` (`b2_rxh_204`) | `m_canfd_rxh.sv:860-932` (store order), `:403` | seqlock: early word-1 mark (odd), final even generation | Medium | Y (D-204) | 9, 10.11.3, 10.11.5, WF-045, REQ-MSG-012 |
| BUG-205 | PB-26 | Medium | Yes, `BUG-205_before_1` (`b2_rxh_205`) | `m_canfd_rxh.sv:236-237,740,749` | clamp sf_num 128, ef_num 64, FIFO num 64 (rxh, txh) | Low | Y (D-205) | CSR notes, 10.11.2 |
| BUG-206 | PB-27 | Medium | Yes, `BUG-206_before_1` (`b2_txh_206`, TXBUF_MAX 8) | `m_canfd_txh.sv:861-866,1119-1123`; `m_canfd_top.sv:1150` | hardware clears req/creq/conf bits above the limit; masked sleep term | Low | Y (D-206) | 10.12.1, 10.15.3, CSR notes |
| BUG-207 | PB-28 | Medium | Yes, `BUG-207_before_1` (`b2_txh_207`) | `m_canfd_txh.sv:641-646` | scans use `req & ~req_clear_pending`, `creq & ~cancel_clear_pending` | Low | N | 10.12.5 |
| BUG-208 | PB-29 | Medium | Yes, `BUG-208_before_1` (`b2_txh_208`) | `m_canfd_txh.sv:1060-1070` | clear a cancel bit without request | Medium (behaviour) | Y (D-208) | 10.12.9, CSR note |
| BUG-209 | PB-30 | Medium | Yes, `BUG-209_before_1` (`b2_rxh_209`, 1/40 trials) | `m_canfd_rxh.sv:476-479`; CSR `:4521-4523` | per-bit hardware set in the CSR (regenerate) | Medium | Y (D-209) | CSR table, 10.11.5 |
| BUG-210 | PB-31 | Low | Yes, `BUG-210_before_1` (`b2_mram_210`: 2 acks, 2 flt) | `m_canfd_mram.sv:353-378` | go to BUBBLE after a rejection | Low | N | 10.5 |
| BUG-211 | PB-32 | Low | Yes, `BUG-211_before_1` (`b2_txh_211`) | `m_canfd_txh.sv:530-531` | key uses `{id[28:18],18'd0}` for base frames | Low | N | 9, 10.12.3 |
| BUG-212 | F-38 | Medium | Yes, `BUG-212_before_1` (`b2_top_212`) | `m_canfd_mram.sv:227`, `m_canfd_top.sv:2083` | apply AUTO_MASK[1] & ~auto_off at the top | Low | N | 8, 18.3.3 |
| BUG-213 | F-35 | High | Yes (consequences) `BUG-213_before_1` (`b2_rxh_203`) + structural (xref) | `m_canfd_top.sv:1175`; `m_canfd_rxh.sv` (no busy input, `:601`) | busy input, drain-discard + `ovr`, idle term, pend latch, nd clear | Medium | Y (D-213a/b) | 10.10, 10.11.6, 10.11.7, port tables |
| BUG-214 | F-36 | Medium | Yes, `BUG-214_before_1` (`b2_rxh_214`) | `m_canfd_rxh.sv:476-479,604-617` | one-clock hardware clear of nd0/nd1 (with BUG-213/209) | Medium | Y (D-214) | 10.10 |
| BUG-215 | F-39 | High | Yes, `BUG-215_before_1` (`elab_illegal_params.sh`: 13/13 illegal values elaborate) | no `$error` in `rtl/`; `m_canfd_txh.sv:734-737` | `gen_param_check` block in top + `$error` in txh | Medium (lint configs) | Y (D-215) | 8, TEST-030 |
| BUG-216 | F-40 | Medium | Yes, `BUG-216_before_1` (`b2_txh_216`) | `m_canfd_txh.sv:1359` | mask bytes after the DLC in the last word | Low | N | 9 |
| BUG-217 | F-72 | High | Yes, `BUG-217_before_1` (`b2_txh_217`) | `m_canfd_txh.sv:1044-1057,918-922` | merged-window candidate mask, key arbitration | Medium | Y (D-217a/b) | 10.13.3, CDC-016, REQ-TT-009 |

Counts: 17 reproduced by a checker FAIL (BUG-203 at unit level only; BUG-213 through its consequences plus structure), 0 not reproduced, 0 doc-only.
Each fail is a `CHECK FAIL` line of the B2 testbench (or `ELAB_CHECK FAIL` of the script), not a tool error; logs `BUG-2xx/run_before_*_vl5054.log`.

## 2. Decisions needed (recommendation first)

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

## 3. New bugs from the sweep (appended to `B2_bug_report.md`, Engineer Confirmation = Pending)

| Bug | Title | Evidence |
|---|---|---|
| BUG-218 | Message RAM watchdog and ECC flags are not built for the safety-level presets (`top:2041-2042` pass raw `PARA_CANFD_SAF_WDT_EN/RAM_EN`, not `LPARA_CANFD_SAF_BUILD[1:0]`) | `b2_top_218` FAIL, run `BUG-218_before_1` (ledger `BUG-212/runs.json`) |
| BUG-219 | Tx done/cdone/fail: hardware set overwrites a simultaneous software W1C (`txh:867-872`, CSR `:4660,4682,5001`) | inspection only, not simulated |

Other sweep items recorded inside the plans (not new bug entries): Rx FIFO / Tx event FIFO `num` 65..127 with 6-bit indexes (in BUG-205 scope); `ef_num` 65..127 reads past the extended section (BUG-205 scope); BUG-201 full/wm event from the old fill (BUG-201 scope); AUTO_MASK not applied by the consumers of bits 0, 2, 3, 5, 6, 7, 10-13 (B4 modules, flagged, to confirm); `cfd_ttb_miss` / `cfd_ttr_miss*` same w1c pattern in `m_canfd_tt_miss` (B3, mitigated by an APB-active hold, to confirm); HDS gaps: TXH_PIPE_STAGES/RXHOLD_DEPTH/RXFIFO_NUM not in the illegal list.

## 4. Files touched in phase A

- New: `verification/tests/unit/tb_b2_txh.sv`, `tb_b2_rxh.sv`, `tb_b2_mram.sv`, `tb_b2_top.sv`.
- Changed: `verification/env/run_regression.py` (block `# --- impl-2026-12-21 B2 begin/end ---`, 16 tests `b2_*`).
- New: `review/impl_2026-12-21/bug_fix/BUG-201..217/*` (intake, runs.json, xref, similar, lint_before_*, run_before_*, fix_plan.md), `BUG-215/elab_illegal_params.sh`, this summary; `B2_bug_report.md` (BUG-218, BUG-219 appended + index rows).
- Build directories `verification/sim/regression_b2_*` (untracked, include superseded 5.020 runs) and `verification/sim/{iso,rand}_vectors.txt` were created by `run_regression.py`.

## 5. Phase-B changes outside the B2 modules (owner flag)

| File | Owner | Bugs |
|---|---|---|
| `rtl/m_canfd_top.sv` | B4 | 206 (`:1150`), 212/218 (`:2041-2042,2083`), 213/203 (`:1175`, rxh ports, `:3001` ovr), 215 (check block), 209 (CSR port wiring) |
| `rtl/csr/m_vlsit_csr_canfd.sv` + CSR workbook (generated) | B4 | 209, 219 (D-209), 205 option B, 206 option B |
| `rtl/m_canfd_tt.sv` / `m_canfd_tt_miss.sv` | B3 | none under the recommended options (217 option A is txh-only); confirmation of the tt_miss w1c pattern |

## Phase B status (2026-12-22, not committed)

* Fixed, fail-before/pass-after recorded: BUG-201..208, 210..214, 216..218 (ledger `runs check` PASS for each).
* Fixed in B2, waiting for batch B4: BUG-209 and BUG-219 (CSR access "w1c with per-bit hardware set", `BUG-209/csr_change_for_B4.md`); BUG-215 (top cross-parameter block, `BUG-215/top_param_check_for_B4.sv.txt`; 11 of 13 illegal values already rejected by the B2 modules).
* Tests updated with a written reason: `tb_txh_pipeline.sv` C3/C7 (BUG-211), `tb_sys_fifo.sv` generation step (BUG-204), `elab_illegal_params.sh` without `-Wno-fatal` (BUG-215).
* Open: `check_txh_pipeline.py` mode-0 equality differs in C14/C15 by design (BUG-207); periodic-buffer pending clear (BUG-207 sweep note).

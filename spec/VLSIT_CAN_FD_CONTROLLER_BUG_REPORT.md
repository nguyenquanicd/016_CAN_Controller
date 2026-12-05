# VLSIT CAN FD Controller - RTL Bug Report (findings and verification)

| Item | Value |
|---|---|
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` |
| IP | VLSIT CAN FD controller (`VLSIT_OPEN_IP_CORE/016_CAN_Controller`) |
| RTL baseline | Commit `2424964` (2026-12-04): merge `bb84fff` of the VLSIT_BK protocol fixes plus DEC-173 |
| Period covered | 2026-11-09 (first RTL review) to 2026-12-04 (DEC-174) |
| Date | 2026-12-05 |
| Companion documents | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md`, `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (design specification, DEC and TBD tables), `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` (verification environment and test status) |
| Status | Draft for the designer's review. Every fact is taken from a project record and carries a citation key (Appendix A); test results are those of the regression of 2026-12-05 after DEC-176 (`tests_results_20261205.md`) |

This document states, for each of the 102 RTL bugs, what was observed, the analysis of the cause and the basis of
the finding (a clause of ISO 11898-1:2024 named by the record, the HDS, or an inference), and, after the fix, which
test checks it and whether that test passed. The confirmation of each bug and the fix itself (what was changed, where
and when) are in the companion document `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md`.

## 1. Summary

- **102 distinct RTL bugs** found between 2026-11-09 and 2026-12-04 in thirteen phases (P1 to P13).
- **Basis of the finding** (section 2.3): 23 cite a clause of ISO 11898-1:2024 in the record; 30 are protocol violations
  whose record names no clause; 1 rests on an HDS requirement that is not an ISO rule; 48 are inferences from the HDS
  behavior and design intent (robustness, data loss, safety, cosmetic).
- **Verification after the fix** (section 16), using the results of 2026-12-05 (after DEC-176):

| Status | Bugs |
|---|---|
| **FIXED - verified** | 34 |
| **FIXED - test passes** (old-RTL failure shown on the first run only) | 53 |
| **FIXED - test passes** (test never shown to detect this bug) | 3 |
| **PARTLY** - passes in one test, fails in another | 0 |
| **NOT CONFIRMED** - guard test fails | 0 |
| **NOT RE-RUN** - guard test not run on 2026-12-05 | 0 |
| **NO SIMULATION TEST** - static check only | 6 |
| **NO TEST** named in the records | 6 |

- All 59 system builds pass on 2026-12-05. On 2026-12-04, 18 of the then 62 builds failed; the triage of 2026-12-04
  (TR) traced 17 of them to testbench or test faults and `tb_sys_txcd` to the RTL defect TBD-077 (P13, fixed by
  DEC-174) plus two faults of the test. The testbench and test changes of TR section 3 (DEC-176) removed the three
  debug copies from the list and corrected the other 15; no RTL was changed for them.
- Before 2026-12-03 every system result was DUT-to-DUT only (OH:3613, OH:1473): a defect shared by the transmitter and
  the receiver of the DUT passes such a test.

![Figure 1 - RTL bugs per phase and category](figures/bug_report/bug_phase_category.svg)

*Figure 1 - RTL bugs found per phase, stacked by category.*

## 2. Scope, sources and method

### 2.1 Two copies of the IP and their merge
The IP existed in two copies after 2026-11-18. The **OPEN** copy (`VLSIT_OPEN_IP_CORE/016_CAN_Controller`, the copy this report describes) received the safety mechanisms, the integration-review closure and 24 more system tests. The **BK** copy (`VLSIT_BK/IP/016_CAN_Controller`) received the TXH timing restructure and the ISO review of the frame engine (S-1, F-1 to F-16), ELAB-395 and the `dom_stk` clear. The BK fixes were merged into OPEN on 2026-12-03 (commit `bb84fff`, MA, GO).

A line-by-line check made for this report (2026-12-04) confirms that the merge is complete for the RTL: every code line that BK added to `m_canfd_bsp`, `m_canfd_btl`, `m_canfd_pn`, `m_canfd_top`, `m_canfd_ts`, `m_canfd_tt` and `m_canfd_txh` between the merge base `e78e31a` and the last BK RTL commit `337aa8c` is present in OPEN, except three lines that OPEN holds in an equivalent form: the CRC-flag branch of the `ACK_DEL` state is written as a `casez` (rule R-019), and the TXH signature includes the SM-12 key-parity vector `w_key_bad` (width `168 + 3 x TXBUF` instead of `168 + 2 x TXBUF`). BK has no RTL commit after `337aa8c` (its later commit `af65954` changes only verification files and the HDS). All BK system and unit tests exist in OPEN.

**Identifier collisions.** DEC-163 to DEC-168 mean different things in the two HDS copies (OPEN: safety mechanisms; BK: the ISO fixes). BK rows are always written "BK DEC-1nn". Two unrelated "F" series exist: **F1 to F13 (11-11)** of the 2026-11-11 ISO review in OPEN, and **S-1, F-1 to F-16 (BK)** of the 2026-11-30 ISO review in BK.

### 2.2 Counting and classification rules
- One row per distinct root cause that a record names as an RTL defect and that was changed in RTL. A DEC row that lists several independent causes gives one row per cause (suffix a, b, c or the item number).
- Duplicates are counted once: RV-001 = TBD-062, RV-003 = TBD-048, R4 = TBD-036, R6 = F-3 (BK).
- Not counted: design decisions, specification clarifications, safety features added on request, testbench defects, and integration gaps found while the top was still wired with placeholder nets (Appendix A).
- **Category** (protocol violation / data loss / safety / robustness / cosmetic): where the record states a severity (High, Medium, Low, P1, P2) the table shows it; otherwise the value is the report's assessment and is marked *assessed*.
- **Dates** are the dates of the record; "unknown" where no record gives one. Five bugs of P4 (DEC-116, DEC-117, DEC-118) carry no date; their DEC rows lie between rows of 2026-11-11 and 2026-11-12.

### 2.3 Basis of a finding

| Basis | Meaning |
|---|---|
| **Standard**: ISO 11898-1:2024 clause | A cited record (OPEN HDS, review, BK HDS or BK review) names the clause next to the finding. The clause numbers were extracted from the cited lines by `research/doc_generators/extract_bug_basis.py`; the location is given as a citation key |
| **Standard, clause not cited** | The bug violates a protocol rule (category "protocol violation"), but no record names the clause. The classification is the report's assessment |
| **HDS requirement** | The record states that the behavior is not an ISO violation but contradicts a requirement of the HDS |
| **Inference** | Robustness, data-loss, safety or cosmetic defects: the expected behavior follows from the HDS and the design intent; no standard clause applies |

The standard itself was not re-read for this report: a clause is listed only where a record names it.

### 2.4 Evidence levels

| Level | Meaning | Examples |
|---|---|---|
| E3 - mutation / fix undone | The guarding test was run against the RTL with the fix removed and failed | DEC-129, TBD-043b, TBD-057, DEC-171 cases A/B/C2/E/F/G/H, F-8, dom_stk, ELAB-395, F4 (11-11) |
| E2 - before / after | A measurement on the old RTL is recorded next to the result on the new RTL | TBD-041, TBD-044, TBD-072, TBD-076, F-16, F5 (11-11), F1 (11-11), the BK `tb_bsp_iso_rx` cases |
| E1 - first-run failure | The new test failed on its first run and passed after the fix; no later run on the old RTL | most of P4 and P5 |
| E0 - static only | Fixed after code reading with rule check and lint only; no simulation on the day | P1 (2026-11-09), P3 |

### 2.5 Verification status after the fix

The guard tests of a bug are the testbenches named in the "Guard; old-RTL evidence" and "Root cause -> fix" columns of
the record, with TEST-nnn and SYS-C-nn resolved through the TEST table of the HDS and unit regression names (for example
`irq_event_map`) resolved to their testbench. A record that says "same as X" or "as above" takes the tests of that row. Each is looked up in the results of
2026-12-05 after DEC-176 (`tests_results_20261205.md`): the system suite (59 builds), `tb_sys_bfm` and `tb_sys_bfm5`,
and the 44 testbench rows of the unit regression of 2026-12-04 (51 of 51 rows pass; the RTL has not changed since).

| Status | Rule |
|---|---|
| **FIXED - verified** | Every guard test that ran on 2026-12-05 passed, and the record shows that a guard test fails on the old RTL (E3 or E2) |
| **FIXED - test passes** (old-RTL failure shown on the first run only) | Every guard test that ran passed; the only old-RTL evidence is that the new test failed on its first run (E1) |
| **FIXED - test passes** (test never shown to detect this bug) | Every guard test that ran passed; the fix was made after code reading and no test was shown to detect the bug (E0) |
| **PARTLY** - passes in one test, fails in another | At least one guard test passed and at least one failed on 2026-12-05 |
| **NOT CONFIRMED** - guard test fails | Every guard test that ran failed on 2026-12-05 (the failure is untriaged; it may be unrelated to this bug) |
| **NOT RE-RUN** - guard test not run on 2026-12-05 | The guard tests exist but were not part of the 2026-12-05 runs (for example `tb_sys_rand_big`) |
| **NO SIMULATION TEST** - static check only | The record names only a static check (lint, slang, equivalence or register-rule script) and no simulation test; whether that check was re-run on 2026-12-05 is not recorded |
| **NO TEST** named in the records | The record names no guard test |

## 3. Timeline of the findings

Sections 4 to 15 give, per phase, the context, how the bugs were found, the root-cause analysis and the findings table.

| # | Phase | Dates (found → fixed) | Method of detection | Bugs |
|---|---|---|---|---|
| P1 | Leaf review of BSP/EML | 2026-11-09 → 2026-11-09 | Reading of RTL against HDS and ISO extract; no simulation (RV:408-410, RV:486) | 6 |
| P2 | ISO review and first simulation | 2026-11-11 → 2026-11-11 | ISO 11898-1:2024 read directly, BTL unit probe `tb_btl_edge`, unit tests, BSP co-simulation against `can_frame_model.py` (RV:578-585, RV:652-667; OH:1407) | 11 |
| P3 | Top integration and structural lint | 2026-11-11 → 2026-11-11 | Top rework review, slang `empty-output-connection` warning (OH:1411, OH:1413, OH:1415) | 7 |
| P4 | System bring-up, 3 DUT nodes | 2026-11-11..14 → 2026-11-12..14 | New system tests SYS-C-xx, Verilator (OH:1417-1443) | 36 |
| P5 | TT-CAN bring-up | 2026-11-16..18 → same days | TT system tests SYS-C-21..29 (OH:1452-1462) | 11 |
| P6 | Safety mechanisms | 2026-11-18 → 2026-11-18 | Wiring of SM-14 and its test SYS-C-30 (OH:1464; OH:4611) | 1 |
| P7 | Integration review closure | review 2026-11-14 (leaf items 2026-11-09) → 2026-12-01 | Review RV-001..011 by reading; fixed with TEST-125..127 (OH:1472; RV:740-765) | 11 |
| P8 | ISO review of BSP in BK | 2026-11-30 → 2026-11-30 / 12-01 (commits 2f39b2e, e11747e) | ISO text review, 3-node probe `tb_sys_susp`, unit `tb_bsp_iso_rx`, random BSP campaign `tb_bsp_rand` (BR:7-10, BR:75-92; BH:5798) | 12 |
| P9 | F-16 from random system seeds (BK) | 2026-12-01 → 2026-12-01 (commit 337aa8c 2026-12-02) | `tb_sys_rand_big` seed 5 (BR:90, BR:100-104; BH:5799) | 1 |
| P10 | F-7, F-8, ELAB-395, dom_stk (BK) | 2026-12-02 → 2026-12-02 (commit 337aa8c) | Designer decision per ISO (F-7, F-8); Design Compiler elaboration report ELAB-395; new set-only register rule check (BH:5800-5803) | 4 |
| P11 | Merge BK → OPEN | 2026-12-03 (bb84fff) | Three-way merge, lint, slang, dead_reg_check, TXH pipeline compare (GO; MA) | 0 new |
| P12 | Independent bus monitor + reference node | 2026-12-03 → 2026-12-03 | Passive ISO bus monitor and reference node `can_bfm.sv`, test `tb_sys_bfm` (OH:1473-1474; OH:4614) | 1 |
| P13 | Triage of the failing system builds | 2026-12-04 → 2026-12-04 | Triage of the 18 builds that failed the bus monitor and scoreboard, debug trace of `tb_sys_txcd` (TR; OH:1475; OH:4615) | 1 |

Total 6+11+7+36+11+1+11+12+1+4+0+1+1 = 102 rows. The duplicate pairs RV-001/TBD-062, RV-003/TBD-048, R4/TBD-036 and R6/F-3 are each one row.

Per-phase breakdown by module and by category is in section 5; the chart table is in section 7.

### 3.1 Statistics per phase

Module counts count a bug once per module named (a bug in two modules adds to both). Categories: stated severities are mapped as follows only for counting; the per-row value above is authoritative.

| Phase | Dates fixed | Bugs | By module | By category (assessed) | Method |
|---|---|---|---|---|---|
| P1 | 2026-11-09 | 6 | bsp 5, eml 2 | protocol 5, robustness 1 | code reading |
| P2 | 2026-11-11 | 11 | bsp 9, stuf 3, btl 2, tdc 1, top 1 | protocol 10, cosmetic 1 (F3) | ISO review, unit probe, frame co-simulation |
| P3 | 2026-11-11 | 7 | top 6, irq 1 | robustness 5, safety 2 | top review, slang lint |
| P4 | 2026-11-12..14 | 36 | bsp 17, top 7, pwr 6, ts 4, btl 3, wprot 3, txh 2, rxh 2, wake 2, eml 1, irq 1, safe 1 | protocol 17, robustness 10, data loss 6, safety 3 (TBD-048 = RV-003 included here) | DUT-to-DUT system tests |
| P5 | 2026-11-16..18 | 11 | tt 7, txh 2, top 1, bsp 1 | protocol 4, robustness 6, data loss 1 | TT system tests |
| P6 | 2026-11-18 | 1 | top 1, dma 1 | robustness 1 | safety test SYS-C-30 |
| P7 | 2026-12-01 | 11 | top 9, pwr 2, irq 1, safe 1, bsp 1, eml 1, txpause 1 | protocol 2, robustness 7, safety 2 (RV P1 ×6, P2 ×1) | review by reading, closed with TEST-125..127 |
| P8 | 2026-11-30..12-01 | 12 | bsp 12 | protocol 11, robustness 1 | ISO review, `tb_bsp_iso_rx`, random `tb_bsp_rand` |
| P9 | 2026-12-01 | 1 | bsp 1, btl 1, top 1 | data loss 1 | random system seed |
| P10 | 2026-12-02 | 4 | bsp 3, tt 1, txh 1, ts 1, pn 1 | protocol 2, robustness 1, cosmetic 1 | ISO decision, DC elaboration, set-only rule check |
| P11 | 2026-12-03 | 0 | — | — | merge |
| P12 | 2026-12-03 | 1 | bsp 1, stuf 1 | protocol 1 | bus monitor + reference node |
| P13 | 2026-12-04 | 1 | btl 1 | protocol 1 | triage of the failing system builds |

| **All** | 2026-11-09..12-04 | **102** | bsp 50, top 26, pwr 8, tt 8, btl 7, txh 5, ts 5, eml 4, stuf 4, irq 3, wprot 3, rxh 2, wake 2, safe 2, tdc 1, dma 1, txpause 1, pn 1 | protocol 53, robustness 32, data loss 8, safety 7, cosmetic 2 | |

The counts were computed from the CSV of section 7. Phase P4 count check: DEC-116, DEC-117, DEC-118 (3), TBD-034 (3), TBD-035 to TBD-042 (8), DEC-129 (2), TBD-043 (2), TBD-044 to TBD-059 (16) = 36. P8: S-1, F-1, F-4, F-5, F-6, F-9, F-10, F-11, F-12, F-13, F-14, F-15 = 12. Stated severities (High/Medium/Low, P1/P2) are recorded per row in section 3; the category column is the report's classification for all rows so that the chart has one scale.

![Figure 2 - RTL bugs per module](figures/bug_report/bug_module.svg)

*Figure 2 - RTL bugs per module (a bug that spans two modules counts for both).*

![Figure 3 - RTL bugs per detection method](figures/bug_report/bug_detection.svg)

*Figure 3 - RTL bugs per main detection method of the phase.*

**Reading of the timeline.**
1. **Review before simulation (P1, 2026-11-09)** found the defects that are visible in the code: missing DLC cases, wrong counter widths, a loopback path that could never succeed. The fixes were checked by lint only.
2. **The first simulations (P2, P3, 2026-11-11)** found defects that are only visible in time: a sample point that moved by one clock per edge, a frame engine that hung in the first fixed stuff bit, a stuffer that forgot the SOF bit. Co-simulation against the independent Python frame model was the decisive tool.
3. **The three-node system (P4, P5, 2026-11-11 to 11-18)** found 47 integration and protocol defects that no unit bench could show, because the unit benches drove the neighbouring signals by hand (section 15).
4. **Reviews against the standard (P7, P8, 2026-11-30 to 12-01)** found the rules that equal DUT nodes agree on even when the rule is wrong: the suspend-transmission timing, SOF in suspend, passive flags, RRS of FD frames.
5. **Random and independent checking (P9, P12, 2026-12-01 to 12-03)** found two by construction: F-16 needed a rare error position (seed 5, iteration 85), TBD-076 needed a node whose start latency differs from the DUT's.
6. **Triage of the monitor failures (P13, 2026-12-04)** found TBD-077: a build that failed only on the bus monitor hid a bit-timing defect that appears only when a transmitter meets the edge of a faster node in its PHASE_SEG2.

## 4. Phase P1 - Leaf review of 2026-11-09 (fixed by DEC-088 the same day)

**Context.** The first leaf review read `m_canfd_bsp` (frame engine) and `m_canfd_eml` (error management) against the HDS and an extract of ISO 11898-1:2024. No simulation existed (RV:408-410).

**How found.** Code reading. Disposition and fix on the same day (DEC-088); evidence E0: rule check and lint only, "No simulation was run" (RV:486, RV:518).

**Root-cause analysis.**
- *Missing cases in decoders* (R2: `f_dlc_len` had no case for Classic DLC 9 to 15) - a decoder written from the FD table only.
- *Counters sized or thresholded by intuition, not by the standard* (R8: a 7-bit REC capped at 127 with error-passive at 127; ISO requires REC up to 255 and passive at 128).
- *Event double counting* (R5: two events raised for one bit error gave TEC +16).
- *A rule implemented for the normal case only* (R1: loopback needs a virtual dominant ACK; R7: SOF in the third intermission bit accepted for the receiver only - the transmitter side of the same rule stayed missing until TBD-076, 24 days later).
- R3 (error delimiter) was fixed with a choice that F-8 (BK, 2026-12-02) later replaced: an example of a fix that met the reviewer's reading but not the standard.

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 3. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| R1 / DEC-088 | 2026-11-09 | m_canfd_bsp | blocks SW (RV:412) | Internal loopback could not complete a transmission (ACK error); code reading (RV:416) | Node never drove a dominant ACK in loopback; `reg_ack_seen` needed a dominant ACK | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| R2 / DEC-088 | 2026-11-09 | m_canfd_bsp | blocks SW | Classic DLC 9..15 received as 0 data bytes, wrong CRC position (RV:417) | `f_dlc_len` had no case for `{fd=0, dlc 9..15}` | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| R3 / DEC-088 | 2026-11-09 | m_canfd_bsp | blocks SW | Error delimiter left after 8 samples regardless of level; overlapping flags give early exit and overloads (RV:418) | `ERR_DEL` counted 8 samples whatever the level | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| R5 / DEC-088 | 2026-11-09 | m_canfd_bsp, m_canfd_eml | blocks SW | TEC +16 instead of +8 for a first bit error; passive transmitter errors never counted; exception 2 missing (RV:420) | `evt_tx_err_count` and `evt_tx_bit_err_flag` both raised; suppression for whole passive state | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| R7 / DEC-088 | 2026-11-09 | m_canfd_bsp | blocks SW (status "Suspected", RV:422) | Dominant bit in third intermission bit not taken as SOF (RV:422) | FSM moved to IDLE whatever the level; `w_rx_sof_start` needed IDLE with idle_count >= 11 | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| R8 / DEC-088 | 2026-11-09 | m_canfd_eml | integration/safety (RV:426) | REC capped at 127 and passive declared at 127 (RV:430) | 7-bit REC, `REC >= 127` | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |

## 5. Phase P2 - ISO review and first simulation of 2026-11-11 (DEC-104, DEC-106; Appendix E)

**Context.** First unit simulations and a direct reading of ISO 11898-1:2024 (appendix E of the 2026-11-14 review). F1 to F4 and F8 were rated High, F5 and F6 Medium (RV:600, RV:633). F9 to F13 were found by the first co-simulation of the frame engine against the independent Python frame model `verification/models/can_frame_model.py` (96 frames, TEST-085).

**Root-cause analysis.**
- *Counter stall on a no-op event* (F1 (11-11)): in `p_ff_btl_state` the normal tick was the `else` branch of `w_edge_accept`, so an edge in Sync_Seg that needed no correction still froze the time-quantum counter; the sample point drifted by one clock per edge. A unit probe measuring the sample-point position (13, 13, 14, 14 clocks) showed it at once.
- *Off-by-one-clock register use* (F11: DLC to DATA decision used the length register one clock before it was written; F8: the field step depended on a flag that a fixed stuff slot cleared) - the classic hazard of a single sequencer that mixes registered and combinational views of the same field.
- *SOF not part of the stuffing run* (F9): the clear of the stuffer and the transmit point of SOF coincide; the run started after SOF. The same structural point came back in DEC-173 (the joined SOF must seed the run).
- *Pin driven outside the transmitter role* (F10) - a receiver drove stale bits; only the co-simulation with a second, independent decoder could show the collision.
- *Error classification* (F2, F3): an SBC mismatch and a wrong fixed stuff bit raised a stuff error instead of an FCRC/form error - same counters, but different reaction timing.
- *Time base of the TDC* (F5): the TDC counted prescaled quanta, so with prescaler 2 the measured delay was halved and the secondary sample point was wrong.

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 4. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| F1 (11-11) | 2026-11-11 | m_canfd_btl | High | Sample point moved by one clock on every edge in Sync_Seg: 13,13,14,14 clocks (m=1), 26/27 (m=2) instead of constant (RV:602-610); unit probe `tb_btl_edge` | In `p_ff_btl_state` the tick branch was the `else` of `w_edge_accept`, so `reg_div`/`reg_t` stalled on a no-op edge | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F2 (11-11) | 2026-11-11 | m_canfd_bsp, m_canfd_stuf | High | SBC mismatch raised an immediate stuff error from the CRC field instead of an FCRC error after the delimiter (RV:614-617); review | `w_stuff_err = i_sample && (w_rx_stuff_err \\|\\| w_rx_sbc_err)` | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F3 (11-11) | 2026-11-11 | m_canfd_stuf, m_canfd_bsp | High (counters same, LEC differs, RV:622) | Wrong fixed stuff bit reported as stuff error instead of form error | Fixed slot raised `o_rx_stuff_err` | **Inference** from the HDS behavior and design intent (cosmetic); no standard clause applies |
| F4 (11-11) | 2026-11-11 | m_canfd_bsp | High | Transmitter reported ACK error when a receiver's ACK came one bit late (two-bit CRC delimiter not accepted) (RV:625-627) | `ENUM_ST_CRC_DEL` went straight to `ENUM_ST_ACK` | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F8 (11-11) | 2026-11-11 | m_canfd_bsp | High | No ISO FD frame could be transmitted: FSM stuck at `ENUM_ST_FIX_PRE` (simulation, found while testing F4) (RV:630-631) | `w_tx_field_step = i_sample && reg_tx_adv` and `reg_tx_adv` cleared on a fixed stuff slot | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F5 (11-11) / DEC-104 | 2026-11-11 | m_canfd_tdc, m_canfd_btl, m_canfd_bsp, m_canfd_top | Medium | With m=2 `tdco` doubled and `tdcv` read half: delay 10 read 6, echo flipped at true SSP not detected (OH:4513; RV:635-637) | TDC counted prescaled quanta (`o_min_tq_tick`) | **Standard**: ISO 11898-1:2024 7.3.2, 7.3.4 (stated at OH:4513) |
| F9 (11-11) / DEC-106 | 2026-11-11 | m_canfd_stuf | [assessed: protocol violation] | Identifier with four leading zeros sent without stuff bit; BSP co-simulation (OH:1407; RV:663) | Transmit stuffing run did not count the SOF bit (clear and SOF transmit point coincide) | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F10 (11-11) / DEC-106 | 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | A receiving node drove its stale identifier and stuff bits on the bus (OH:1407; RV:664) | Pin driven outside transmitter role | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F11 (11-11) / DEC-106 | 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | Receiver skipped the data field of every frame with data (OH:1407) | DLC→DATA decision used the length register one clock before it was written | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F12 (11-11) / DEC-106 | 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | No ISO FD frame could be sent or checked (OH:1407) | FIX state reset the field index, CRC bit index restarted after each fixed stuff bit | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F13 (11-11) / DEC-106 | 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | Extended Classic frame lost its r0 bit (OH:1407) | FDF state looked at current bit instead of latched IDE | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |

## 6. Phase P3 - Top integration and structural lint, 2026-11-11

**Context.** Rework of the top level and the first structural lint with slang (`empty-output-connection`).

**Root-cause analysis.** All seven defects are *integration wiring*: a BUS-domain register read in the CAN domain without a synchronizer (DEC-110 (1), DEC-114 (2)), IRQ summary bits at the wrong positions, the write-protection block instantiated but bypassed (DEC-114 (1): the CSR took the APB pins directly), the redundant-bus selection not reaching the receiver, and a combinational loop on the safety fault input. The class shows that a hand-written top with several hundred nets needs a structural check (`tools/check_top_equiv.py`, slang warnings as errors, later `cdc_direct.py`) in addition to simulation; the write-protection bypass survived until TBD-054 (P4) at system level.

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 5. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| DEC-110 (1) | 2026-11-11 | m_canfd_top | [assessed: robustness (CDC)] | "The former direct connection of the unsynchronized BUS register to `u_bsp` was a CDC defect (REQ-CLK-002)"; top review (OH:1411) | `u_bsp.i_cfd_ctrl_init` driven by BUS register | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| DEC-110 (4) | 2026-11-11 | m_canfd_irq | [assessed: robustness] | TT summary bits at bit 5 and 6 instead of CSR positions 26 (`tt_err`) and 25 (`tt_mark`) (OH:1411) | Wrong bit positions | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| DEC-112 (ttb_miss) | 2026-11-11 | m_canfd_top | [assessed: robustness] | "earlier wiring of `u_tt_miss.i_ttb_miss_set_bus` to `u_txh` was corrected" (OH:1413) | Wired to the local set of `u_txh` | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| DEC-114 (1) | 2026-11-11 | m_canfd_top | [assessed: safety] | Write protection did nothing; slang `empty-output-connection` (OH:1415) | `u_csr.i_apb_*` took the APB pins directly | **Inference** from the HDS behavior and design intent (safety); no standard clause applies |
| DEC-114 (2) | 2026-11-11 | m_canfd_top | [assessed: robustness (CDC)] | Tx handler took CAN-domain Tx result without crossing (OH:1415) | `u_txh.i_tx_result_*` from `u_bsp` | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| DEC-114 (3) | 2026-11-11 | m_canfd_top | [assessed: robustness] | Redundant bus select did not reach the receiver (OH:1415) | BTL took the primary receive pin | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| DEC-114 (4) | 2026-11-11 | m_canfd_top | [assessed: safety] | `u_safe.i_fault_event_can` driven by its own output (loop) (OH:1415) | Loop | **Inference** from the HDS behavior and design intent (safety); no standard clause applies |

## 7. Phase P4 - System bring-up with three DUT nodes, 2026-11-11..14

**Context.** First system simulations with three DUT nodes on a bus model (`tb_sys_smoke`, `arb`, `fd5`, `boff`, `err`, `mode`, `ovl`, `integ`, `fdrep`, `ts`, `pwr`, `srst`, `lock`, `prot`). 36 bugs in four days, the largest phase.

**Root-cause analysis by class.**
- *Receive path / storage* (DEC-116, DEC-117): the no-match action decoded as "drop"; every frame stored twice because the pop returned to IDLE while the buffer still showed valid. Both are handshake defects between `m_canfd_rxh` and the FIFO that a unit bench with an ideal consumer cannot show.
- *Transmitter delay compensation at 5 Mbit/s* (DEC-118 (1)-(3), TBD-034 a-c, TBD-035): seven defects, all of the same nature - with a 40 to 80 ns loop delay the transmitter's own echo arrives after the primary sample point, and every place that compared the sampled bit with the sent bit (TDC history, own-receive destuffing and CRC, CRC delimiter, ESI/DLC window, hard synchronization on the own FDF edge, delimiter sample) had to use the delay-compensated view. The unit TDC test changed the bit in the point clock and missed DEC-118 (1).
- *Error confinement and bus-off* (TBD-036 = R4, TBD-037, DEC-129 a/b, TBD-043 a/b): bus-off recovery never ended (idle-11 counted only in INTEG); REC double count on a CRC error; the third reset condition of integration (ISO 6.6.7.5) missing; the repeat of an FD frame after a data-phase error not protected by CRC because only an SOF sampled in IDLE entered the CRC.
- *Modes* (TBD-038, TBD-039, TBD-040): an internal-loopback frame appeared on the bus; restricted operation sent no ACK and counted errors; the TXH request was a one-clock pulse that the RAM arbiter did not keep.
- *Overload and intermission* (TBD-041, TBD-042): hard synchronization allowed in the first intermission bit (ISO forbids it); a stale error result made the transmitter send a frame twice after an overload - data duplication.
- *Timestamp* (TBD-044 to TBD-047): swapped codes of `ts_sel`, a same-edge capture that stored the stamp of the previous frame, an unmasked upper half in the 16-bit build, a timeout that fired at once.
- *Power, wake and protection* (TBD-048 to TBD-059): a sleeping node acknowledged and stored frames (P1 in the integration review); sleep entered with a Tx request pending; W1C without effect; wake detector active in NORMAL; glitch filter unit wrong by x8; clock-stop acknowledge never rose; write protection filtered only the access phase while the CSR captured in the setup phase; lock bits shifted; unlock needed two writes.

**Common cause.** 4 of the 36 (TDC history, clock-stop `i_bus_idle`, write-protection phase, BSP/EML bus-off pair) passed their unit tests because the unit bench drove the neighbouring signal by hand in a way the real neighbour never does (OH:1419, OH:4591, OH:4592, OH:4574).

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 6. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| DEC-116 | unknown (11-11..12) | m_canfd_rxh | [assessed: data loss] | No node stored the frame; first run of `tb_sys_smoke` (OH:1417) | No-match action built as `{1'b0, GFC.ANFS}`: code 0 → action 0 (drop) → `f_anf_action` maps 0→FIFO0, 1→FIFO1, 2/3→reject (OH:1417) | **Inference** from the HDS behavior and design intent (data loss); no standard clause applies |
| DEC-117 | unknown (11-11..12) | m_canfd_rxh | [assessed: data loss] | Every received frame stored twice; `tb_sys_arb` (SYS-C-04..06) (OH:1418) | POP returned to IDLE while buffer still showed valid | **Inference** from the HDS behavior and design intent (data loss); no standard clause applies |
| DEC-118 (1) | unknown (11-11..12) | m_canfd_bsp, m_canfd_top | [assessed: protocol violation] | Bit error at every level change with TDC at 5 Mbit/s; `tb_sys_fd5` (OH:1419) | TDC history stored `w_can_tx` (pin register loads one clock later) | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| DEC-118 (2) | unknown | m_canfd_bsp | [assessed: protocol violation] | Receiving node's TDC destroyed other nodes' frames with error flag (OH:1419) | `o_tdc_frame_active`/`o_tdc_measure_start` not qualified by transmitter role | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| DEC-118 (3) | unknown | m_canfd_bsp | [assessed: protocol violation] | ESI/DLC checked at primary sample point; fails with late echo (OH:1419) | TDC window only DATA, FIX_PRE, SBC, FIX, CRC | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-034 a / DEC-119 | found 11-11..12 | m_canfd_btl | [assessed: protocol violation] | At 40 ns/direction receivers saw form error after ESI/DLC (OH:4572); BTL traces | Transmitter hard-synchronized on the echo of its own FDF→res edge (`i_hs_edl`) | **Standard**: ISO 11898-1:2024 7.3.5.1 (stated at inventory row) |
| TBD-034 b / DEC-119 | same | m_canfd_bsp | [assessed: protocol violation] | Stuff error in transmitter's own receive path (OH:1420) | Destuffing/CRC used late echo at primary SP | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-034 c / DEC-119 | same | m_canfd_bsp | [assessed: protocol violation] | Bit error on CRC delimiter (OH:1420) | CRC delimiter outside TDC window | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-035 / DEC-120 | 2026-11-12 | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: protocol violation] | ACK edge not a sync edge for TDC transmitter: 4 of 7 frames of N0 at 80 ns (OH:4573) | Delimiter sample read dominant from late echo | **Standard**: ISO 11898-1:2024 7.3.5.1 (stated at OH:1421; OH:4573) |
| TBD-036 = R4 / DEC-122 | R4 2026-11-09; TBD 11-11..12 | m_canfd_bsp | [assessed: protocol violation] | Bus-off recovery never ends: `sts.bo` 1, TEC 256 after 6 ms (OH:4574); `tb_sys_boff` SYS-C-13 | `idle11` only in INTEG, INTEG returns to BUS_OFF | **Standard**: ISO 11898-1:2024 8.1.4.4 (stated at OH:4574) |
| TBD-037 / DEC-122 | 11-11..12 | m_canfd_bsp | [assessed: protocol violation] | REC 0→1 instead of 0 after CRC-field damage (OH:4575); `tb_sys_err` SYS-C-09 | `w_crc_rx_mismatch` set `reg_evt_rx_err` on its own, double count | **Standard**: ISO 11898-1:2024 8.1.4.2 (stated at OH:4575) |
| TBD-038 / DEC-125 | ≤2026-11-12 (DEC-124) | m_canfd_bsp | [assessed: protocol violation] | Internal loopback frame appeared on the bus, stored by N1/N2 (OH:4576); `tb_sys_mode` | `lbk_int` only used for receive source | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-039 / DEC-126 | ≤2026-11-12 | m_canfd_bsp, m_canfd_eml, m_canfd_top | [assessed: protocol violation] | Restricted operation: no ACK, REC 0→81, normal error path (OH:4577) | ACK branch blocked for `rest`; EML had no mode input; errors went to ERR_FLAG | **Standard**: ISO 11898-1:2024 6.6.19 (stated at OH:1427; OH:4577) |
| TBD-040 / DEC-125 | ≤2026-11-12 | m_canfd_txh | [assessed: robustness] | TXH stuck in EVT_W1_WAIT, node never sends again (OH:4578) | `o_tx_ram_req` only in one-clock `*_REQ` states, arbiter keeps no request | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-041 / DEC-128 | 2026-11-13 | m_canfd_bsp | [assessed: protocol violation] | 400 ns pulse in first intermission bit moved sample point 1275 ns; no reactive overload (OH:4579) | `o_hard_sync_en` in whole INTERM | **Standard**: ISO 11898-1:2024 7.3.5.1 (stated at OH:1429; OH:4579) |
| TBD-042 / DEC-127 | 2026-11-13 | m_canfd_bsp | [assessed: data loss] | Frame sent twice after overload (OH:4580); older defect (present before DEC-125/126) | Stale error result at end of every delimiter while `reg_tx_role` set | **Inference** from the HDS behavior and design intent (data loss); no standard clause applies |
| DEC-129 a | 2026-11-13 | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: protocol violation] | Integration finished after fewer than 11 recessive bits after a glitch (OH:1430) | Third reset condition of ISO 6.6.7.5 missing | **Standard**: ISO 11898-1:2024 6.6.7.5 (stated at OH:1430; inventory row) |
| DEC-129 b | 2026-11-13 | m_canfd_bsp | [assessed: protocol violation] | Node left INTEG 1.9 us after INIT release (OH:1430) | `reg_idle_count` counted while INIT held INTEG | **Standard**: ISO 11898-1:2024 6.6.7.5 (stated at OH:1430) |
| TBD-043 a / DEC-131 | 2026-11-13 (DEC-130) | m_canfd_bsp | [assessed: protocol violation] | Repeat of FD frame after data-phase error not acknowledged; TEC 15 instead of 7 (OH:4581) | SOF entered CRC only when sampled in IDLE (`w_rx_protected`) | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-043 b / DEC-131 | same | m_canfd_bsp | [assessed: protocol violation] | SBC counter 2 instead of 1 in the repeat (OH:1432) | CRC, run counter, SBC counter cleared only by `w_tx_start`/`w_rx_sof_pre` | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-044 / DEC-133 | 2026-11-14 | m_canfd_ts | [assessed: data loss] | Timestamps constant with reset value of `ts_sel` (OH:4582) | Codes of `ts_sel` swapped | **Inference** from the HDS behavior and design intent (data loss); no standard clause applies |
| TBD-045 / DEC-133 | 2026-11-14 | m_canfd_ts | [assessed: data loss] | Rx element held stamp of the previous frame (OH:4583) | Same-edge register capture | **Inference** from the HDS behavior and design intent (data loss); no standard clause applies |
| TBD-046 / DEC-134 | 2026-11-14 | m_canfd_ts | [assessed: data loss] | 16-bit build: Tx event 32 bits (DEAD5678) vs Rx 16 (OH:4584) | Only Rx handler cut the word | **Inference** from the HDS behavior and design intent (data loss); no standard clause applies |
| TBD-047 / DEC-135 | 2026-11-14 | m_canfd_ts | [assessed: robustness] | `tout` raised at once in continuous mode (OH:4585) | `count <= 1` rule loaded period and event from 0 | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-048 = RV-003 / DEC-138 | 2026-11-14 | m_canfd_pwr, m_canfd_bsp | P1 (RV:102) | Sleeping node ACKed and stored frames (OH:4586) | No INIT and engine ignored power state | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-049 / DEC-138 | 2026-11-14 | m_canfd_pwr, m_canfd_top | [assessed: robustness] | Sleep entered with Tx request still set (OH:4587) | Refusal used `i_tx_pending` (crossed frame only); `sleep_req` not cleared | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-050 / DEC-138 | 2026-11-14 | m_canfd_pwr / top (file not stated per item) | [assessed: robustness] | W1C of `cfd_wksrc` had no effect (OH:4588) | Held level overwrote W1C | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-051 / DEC-138 | 2026-11-14 | m_canfd_wake / m_canfd_pwr (not stated per item) | [assessed: robustness] | Bus wake detector active in NORMAL (OH:4589) | Not gated by state | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-052 / DEC-138 | 2026-11-14 | m_canfd_wake | [assessed: robustness] | 3 us glitch woke node with `wup_len` 20 (OH:4590) | Unit 1 CAN clock (assumption of DEC-113) | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-053 / DEC-138 | 2026-11-14 | m_canfd_pwr | [assessed: robustness] | Clock-stop acknowledges never rose (OH:4591) | Needed `i_bus_idle` which is 0 whenever INIT is 1 | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-054 / DEC-138 | 2026-11-14 | m_canfd_wprot | [assessed: safety] | No write protection reached registers at system level (OH:4592) | Filter only in access phase; CSR captures in setup phase | **Inference** from the HDS behavior and design intent (safety); no standard clause applies |
| TBD-055 / DEC-138 | 2026-11-14 | m_canfd_pwr | [assessed: robustness] | RESTART lasted forever without `trcv_on`/`trcv_auto` (OH:4593) | Delay counted only with transceiver control | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-056 / DEC-141 | 2026-11-14 | m_canfd_txh, m_canfd_irq, m_canfd_top | [assessed: robustness] | Soft reset left Tx request, done and raw IRQ flags (OH:4594) | Clear-pending registers and raw flags not cleared | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-057 / DEC-141 | 2026-11-14 | m_canfd_safe | [assessed: safety] | `lk_viol` never set; flags 4..8 shifted (OH:4595) | Build bits expanded with a shift | **Inference** from the HDS behavior and design intent (safety); no standard clause applies |
| TBD-058 / DEC-141 | 2026-11-14 | m_canfd_wprot | [assessed: safety] | Unlock needed two writes; key stayed valid (OH:4596) | Decided with stored key | **Inference** from the HDS behavior and design intent (safety); no standard clause applies |
| TBD-059 / DEC-142 | 2026-11-14 | m_canfd_wprot | [assessed: robustness] | Seven runtime registers protected (bo_cnt recovery flow would fail) (OH:4597; OH:1443) | Protected list wrong | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |

## 8. Phase P5 - TT-CAN bring-up, 2026-11-16..18 (DEC-151..161)

**Context.** Bring-up of the time-triggered (TTCAN level 1) function with the system tests SYS-C-21 to SYS-C-29.

**Root-cause analysis.**
- *Schedule bookkeeping* (TBD-061, TBD-066, TBD-069): false `cfe` because the trigger index wrapped at once; false `txu` because the count check ran on a partly loaded matrix; `ttr_miss` set every cycle because the receive event (crossed from the BUS domain) arrived after the one clock in which it was sampled - a CDC latency not taken into account.
- *Permission chain* (TBD-062 = RV-001, TBD-063, TBD-064, TBD-065): the TT transmit permission was not connected at all; once connected, the reference message could not start; ordinary buffers were sent outside the schedule; a periodic buffer was sent once only.
- *Gap control* (TBD-068, DEC-156 (4), TBD-070): the gap started at once instead of at the next reference; the next-is-gap bit was taken from the pin level instead of the bit actually sent; a pulse command was read as a level.
- *INIT during transmission* (TBD-072): the pin stayed dominant and blocked the bus because the sent-bit register was only updated at a transmit point and INIT has none (E3: fails without the fix).

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 7. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| TBD-061 / DEC-151 | 2026-11-16 | m_canfd_tt | [assessed: robustness] | False `cfe` (severity 3) every basic cycle; first TT system test (OH:4599) | Index wrapped to first element at once | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-062 = RV-001 / DEC-151 | 2026-11-16 (RV-001 also in review of 2026-11-14) | m_canfd_top | P1 (RV:100) | Tx_Enable window never gated a start (OH:4600) | `u_tt.o_tx_permit_can` unconnected | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-063 / DEC-151 | 2026-11-16 | m_canfd_tt | [assessed: robustness] | Reference message could not start once permission connected (OH:4601) | Permission closed outside window | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-064 / DEC-151 | 2026-11-16 | m_canfd_txh | [assessed: protocol violation] | Requested buffers sent outside schedule, blocked reference (`txu`) (OH:4602) | Ordinary candidate active in TT mode | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| TBD-065 / DEC-151 | 2026-11-16 | m_canfd_txh | [assessed: data loss] | Periodic buffer sent once, then `ttb_miss` (OH:4603) | Request cleared, reload needed request | **Inference** from the HDS behavior and design intent (data loss); no standard clause applies |
| TBD-066 / DEC-151 | 2026-11-16 | m_canfd_tt | [assessed: robustness] | False `txu` at every start-up (OH:4604) | Count check ran in partial matrix | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-068 / DEC-156 | 2026-11-16 (DEC-154) | m_canfd_tt | [assessed: protocol violation (product TT profile)] | Gap started at once; message 0x100 of current and next cycle missing (OH:4606) | `reg_gap_active` set immediately | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| DEC-156 (4) | 2026-11-17 | m_canfd_tt | [assessed: robustness] | Rising pin between build and result started a gap the slaves were not told about; `wtr` on slaves (OH:1457) | NiG taken from pin level at result time | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-069 / DEC-155 | 2026-11-17 | m_canfd_tt | [assessed: robustness] | `cfd_ttr_miss0` set for every buffer every cycle (OH:4607) | `reg_rx_seen` sampled only in frame-valid clock; event arrives later from BUS | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-070 / DEC-158 | 2026-11-17 | m_canfd_tt | [assessed: robustness] | `nig` command lost, no gap (OH:4608) | Pulse command read as level | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| TBD-072 / DEC-161 | 2026-11-18 | m_canfd_bsp | [assessed: protocol violation] | INIT during transmission left pin dominant, bus blocked (OH:1462) | `reg_tx_bit_sent` updated only at `i_tx_point`, none in INIT | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |

## 9. Phase P6 - Safety mechanisms, 2026-11-18 (OPEN DEC-163)

**Context.** Safety mechanisms SM-03 to SM-16 were added on request (TBD-060, OPEN DEC-163 to DEC-170); these are features, not bugs (Appendix A). One existing defect surfaced while wiring SM-14: the DMA request level input was tied to a parameter bit, so requests never rose (HS = 0) or rose with an empty FIFO (HS = 1) (TBD-073). No DMA test existed before.

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 8. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| TBD-073 / OPEN DEC-163 | 2026-11-18 | m_canfd_top, m_canfd_dma | [assessed: robustness] | DMA requests never rose (HS 0), or rose with empty FIFO (HS 1); SYS-C-30 (OH:4611) | `i_level` tied to `PARA_CANFD_DMA_HS[0]` | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |

## 10. Phase P7 - Integration review closure, 2026-12-01 (DEC-171; review dated 2026-11-14, leaf items of 2026-11-09)

**Context.** Closure (2026-12-01, DEC-171) of the integration review of 2026-11-14 (RV-001 to RV-011) and of the leaf items R6, R9, R10 of 2026-11-09.

**Root-cause analysis.** Six of the eleven are *clock-domain assumptions in the power and safety paths*: a wake request that needed the BUS clock it was supposed to restart (RV-002); a clock-stop acknowledge given while the BUS-domain store was still busy (RV-011); a CAN-domain permission read directly by the BUS-domain handler (RV-010, missing synchronizer); a CAN-domain safety stop that depended on the BUS clock (RV-005, fixed by a local retained stop that drives the pin recessive 2 CAN clocks after the event). The others: sleep could strand pending Tx work (RV-004), handler address errors did not set `ram_flt` (RV-008), IRQ injection not gated by its build parameter (RV-009), the CC CRC error flag one bit late (R6 = F-3: 6075 ns instead of 4075 ns from the ACK slot), TDC enabled with prescaler > 2 (R10), the EML counter mirror sharing next-state logic with the main counter (R9: a common-cause fault defeats the mirror), and a CSR field `tx_pause` without a consumer.

**Evidence.** E3 for cases A, B, C2, E, F, G and H of TEST-125: run against builds with each fix undone, they failed (OH:1472, RV:763).

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 9. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| RV-002 | 2026-11-14 | m_canfd_top | P1 | External wake request needed running BUS clock (RV:124-130) | `o_wake_req` from BUS-clocked synchronizer | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| RV-004 | 2026-11-14 | m_canfd_pwr, m_canfd_top | P1 | Sleep could strand pending Tx work (RV:148-154) | `i_tx_pending` only frame-valid | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| RV-005 | 2026-11-14 | m_canfd_top, m_canfd_safe | P1 | CAN-domain safety stop could not meet one-edge bound; `o_init_set_can` unconnected (RV:160-166) | Not recorded separately; the symptom column states the defect | **Inference** from the HDS behavior and design intent (safety); no standard clause applies |
| RV-008 | 2026-11-14 | m_canfd_top | P1 | Handler address rejections did not set `ram_flt` (RV:196-202) | Only MRAM event fed bit 21 | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| RV-009 | 2026-11-14 | m_canfd_irq, m_canfd_top | P2 | Injection worked with `PARA_CANFD_IRQ_INJ_EN`=0 (RV:208-214) | No build gate in irq | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| RV-010 | 2026-11-14 | m_canfd_top | P1 | CAN-domain permission read directly by BUS-domain TXH (RV:220-226) | Missing synchronizer | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| RV-011 | 2026-11-14 | m_canfd_top, m_canfd_pwr | P1 | Clock-stop ack while BUS store still active (RV:232-238) | Ack from CAN conditions only | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| R6 = F-3 (BK) | 2026-11-09 (suspected) | m_canfd_bsp | [assessed: protocol violation] | Classic CRC error flag one bit late: 6075 ns instead of 4000 ns from ACK slot (RV:759) | Transition at first EOF sample | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| R10 | 2026-11-09 | m_canfd_top | [assessed: protocol violation] | TDC used with m > 2 (RV:432) | No m qualification | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| R9 | 2026-11-09 | m_canfd_eml | [assessed: safety] | Counter mirror shared next-state logic; FMEDA assumed 99 % (RV:431) | Not recorded separately; the symptom column states the defect | **Inference** from the HDS behavior and design intent (safety); no standard clause applies |
| tx_pause | 2026-11-14 | m_canfd_txpause (new), m_canfd_top | [assessed: robustness] | CSR field `tx_pause` had no consumer (RV:254) | Not recorded separately; the symptom column states the defect | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |

## 11. Phase P8 - ISO review of the BSP in BK, 2026-11-30 → 2026-12-01 (BK DEC-163)

**Context.** ISO review of the frame engine in the BK copy against ISO 11898-1:2024, with a three-node probe `tb_sys_susp`, the unit bench `tb_bsp_iso_rx` and the random BSP campaign `tb_bsp_rand` (924 cases). Every fix needed a test that fails on the RTL before and passes after (BR:73).

**Root-cause analysis.**
- *Suspend transmission and SOF in suspend* (S-1, F-1): an error-passive transmitter left only 16.04 bit times between frames instead of 19, and an SOF of another node during the suspend time was not accepted - a passive node could start inside another node's frame. Equal DUT nodes in the same state agree with each other, so DUT-to-DUT tests could not see it.
- *Passive flags* (F-9, F-10): the flag type was not latched at its start, so a node that became passive sent an active CRC-error flag; the passive flag ended after six bit times instead of six equal bits.
- *Field qualifiers* (F-4: RRS of FD frames treated as RTR, length 0; F-6: recessive FDF read dominant gave a bit error instead of an arbitration loss; F-5: no bit error for "dominant sent, recessive read" in the arbitration field).
- *Monitoring gaps* (F-11: res read recessive treated as a protocol exception by the transmitter, endless repetition; F-12: transmitter SOF not monitored; F-13: stuff bit after the last CRC bit gave a form error).
- *Fix that created a bug* (F-14 then F-15): abandoning a frame on INIT (F-14) left the buffer without a result; `tb_sys_boff` failed with 5 errors the next day and F-15 issued an error result.

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 10. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| S-1 | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Passive transmitter gap 16.04 bit instead of 19 (BR:20-29); measured with `tb_sys_susp` | Last EOF bit → SUSP directly → EOF → INTERM → SUSP (BR:30, BR:77) | **Standard**: ISO 11898-1:2024 6.6.7.1, 6.6.7.4 (stated at BR:20) |
| F-1 (BK) | 2026-11-30 | m_canfd_bsp | high if confirmed (BR:36) | SOF not accepted in SUSP; passive node could start inside another frame (BR:34) | `w_rx_sof_start` only IDLE/INTERM | **Standard**: ISO 11898-1:2024 6.6.7.4, 6.6.8 (stated at BR:34) |
| F-10 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Passive node sent an active CRC-error flag (BH:5798) | Flag type not latched at start | **Standard, clause not cited**: protocol rule of ISO 11898-1:2024; no record names the clause (*assessed*) |
| F-4 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | FD frame with recessive RRS received with length 0 (BR:42) | `w_rx_len_calc = reg_rx_rtr ? 0 : ...` no FD qualifier | **Standard**: ISO 11898-1:2024 6.6.11.2 (stated at BR:42) |
| F-5 (BK) | 2026-11-30 | m_canfd_bsp | Low to medium (BR:44) | No bit error for dominant sent / recessive read in arbitration field (BR:44) | `w_tx_bit_err` excluded whole `w_arb_field` | **Standard**: ISO 11898-1:2024 6.6.17.4 (stated at BR:44) |
| F-6 (BK) | 2026-11-30 | m_canfd_bsp | not an ISO violation; contradicts HDS SYS-F-05 (BR:46) | Recessive FDF read dominant gave bit error and retries (BR:46) | Not recorded separately; the symptom column states the defect | **HDS requirement** (source states: not an ISO violation; the cited line names ISO 6.6.11.2 as context) |
| F-9 (BK) | 2026-11-30 | m_canfd_bsp | Low (BR:52) | Passive flag ended after six bit times; possible REC +8 (BR:52) | Not recorded separately; the symptom column states the defect | **Standard**: ISO 11898-1:2024 6.6.5.2 (stated at BR:52) |
| F-11 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Transmitter repeated frame forever (BH:5798) | res read recessive treated as protocol exception by transmitter | **Standard**: ISO 11898-1:2024 6.6.11.3 (stated at BH:5798) |
| F-12 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Transmitter SOF bit not monitored (BH:5798) | Not recorded separately; the symptom column states the defect | **Standard**: ISO 11898-1:2024 6.6.21.2 (stated at BH:5798) |
| F-13 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Stuff bit after last CRC bit gave form error at receiver (BH:5798) | Stuffer inactive in CRC delimiter state | **Standard**: ISO 11898-1:2024 6.6.13.2 (stated at BH:5798) |
| F-14 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Rest of frame sent after INIT release (BH:5798) | Not recorded separately; the symptom column states the defect | **Standard**: ISO 11898-1:2024 6.6.7.5 (stated at BH:5798) |
| F-15 (BK) | 2026-12-01 | m_canfd_bsp (TXH offers again) | [assessed: robustness] | Introduced by F-14: abandoned frame had no result, buffer never completed; `tb_sys_boff` 5 errors (BH:5798) | Not recorded separately; the symptom column states the defect | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |

## 12. Phase P9 - F-16 from random system seeds (BK), 2026-12-01 → commit 2026-12-02

**Context.** Constrained-random system runs `tb_sys_rand_big` (8 seeds x 100 iterations) in the BK copy.

**Root-cause analysis (F-16).** An error detected in the FD data phase kept the data-phase bit timing for the error flag. ISO 11898-1:2024 6.6.21.3.1 requires the switch back to the nominal bit rate at the error. With the short data-phase bit, the error flag of one node could fall inside the transmitter's ACK slot, the transmitter saw a dominant ACK and the frame was lost although an error had been signalled - silent data loss. It needed a specific error position (seed 5, iteration 85). Fix: the frame engine raises `o_rate_err_nom` and the bit-timing logic switches to nominal timing (`i_rate_err_nom`). Guard: `tb_sys_fderr` (SYS-F-ERR, 404 checks), which fails on the old RTL (E2). The disappearance of a seed-2 hang after this fix is recorded as an inference, not as a proven same cause (BR:104).

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 11. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| F-16 (BK) / BK DEC-164 | 2026-12-01 | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: data loss] | Error flag sent at data bit rate fell in transmitter's ACK slot; frame lost; `tb_sys_rand_big` seed 5 iteration 85 (BR:90) | No return to nominal timing → `o_rate_err_nom` → `i_rate_err_nom` (BH:5799) | **Standard**: ISO 11898-1:2024 6.6.21.3.1 (stated at BH:5799; BR:90) |

## 13. Phase P10 - F-7, F-8, ELAB-395, dom_stk (BK), 2026-12-02 (commit 337aa8c)

**Context.** Designer decisions per ISO on two review findings (F-7, F-8), a Design Compiler elaboration report (ELAB-395) and a new rule check for registers that are only ever set (R-100).

**Root-cause analysis.**
- *F-7*: the ESI bit of the Tx element was ignored (the node always sent its own error state); a gateway could not forward ESI.
- *F-8*: a dominant bit in delimiter bits 2 to 7 was not a form error - the replacement of the 2026-11-09 choice R3 (E3: the mutant without F-8 fails cases A and B of `tb_sys_delerr`).
- *ELAB-395*: done pulses of the TT external synchronization (`reg_ecs_clear`, `reg_sgt_clear`) were set-only registers - stuck at 1 when the feature was built and a latch when it was not; registers in TXH, TS and PN had no load path in some builds. The new `dead_reg_check.py` went from 106 findings to 0 over 35 configurations (E3: unit `tt_extsync` fails on the old RTL).
- *dom_stk*: a status flag that was never cleared, found by the set-only rule (E3: mutant fails case D).

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 12. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| F-7 (BK) / BK DEC-165 | 2026-11-30 (BR:48, kept open by decision) | m_canfd_bsp | Low (BR:48) | ESI bit of Tx element ignored (gateway could not forward ESI) (BH:5800) | Not recorded separately; the symptom column states the defect | **Standard**: ISO 11898-1:2024 6.6.11.3 (stated at BH:5800) |
| F-8 (BK) / BK DEC-166 | 2026-11-30 (BR:50) | m_canfd_bsp | [assessed: protocol violation] | Dominant bit in delimiter bits 2..7 not a form error (BH:5801) | Replaces R3 choice | **Standard**: ISO 11898-1:2024 6.6.6, 6.6.21.2, 8.1.4 (stated at BH:5801) |
| ELAB-395 / BK DEC-167 | 2026-12-02 | m_canfd_tt, m_canfd_txh, m_canfd_ts, m_canfd_pn | [assessed: robustness] | Latch without `TT_EXTSYNC_EN`; with it ECS/SGT done stuck at 1; registers without load path in other builds (BH:5802) | `reg_ecs_clear`/`reg_sgt_clear` set-only | **Inference** from the HDS behavior and design intent (robustness); no standard clause applies |
| dom_stk / BK DEC-168 | 2026-12-02 | m_canfd_bsp | [assessed: cosmetic] | `dom_stk` never cleared; found by new set-only register rule check (BH:5803) | Only set | **Inference** from the HDS behavior and design intent (cosmetic); no standard clause applies |

## 14. Phase P11 - Merge into OPEN, 2026-12-03 (commit bb84fff)

**Context.** Three-way merge of the BK fixes into OPEN on 2026-12-03 (base `e78e31a`; conflicts in bsp (2), btl (1), top (1), txh (2)). No new defect is recorded. The SM-12 key-parity check was re-applied to the rewritten BK TXH and a mutant without `!w_key_bad` is detected; `dead_reg_check` showed 24 findings in 2 configurations on the pre-merge OPEN RTL and 0 after, so the ELAB-395 class also existed in OPEN (GO). Not done at the merge: full regression, mutation runs of the BK fixes in OPEN, HDS DEC rows for the BK fixes. Section 2.1 records the completeness check of 2026-12-04.

## 15. Phase P12 - Independent bus monitor and TBD-076, 2026-12-03

**Context.** On 2026-12-03 the designer judged the three-DUT system environment insufficient (no component checked the bus independently). A passive ISO bus monitor, an independent reference node written from ISO 11898-1:2024 (not from the RTL) and a bus scoreboard were added (DEC-172). Within the same day the reference node found TBD-076.

**Root-cause analysis (TBD-076, fixed by DEC-173).** A frame that becomes pending while another frame is on the bus did not take part in the next arbitration when another node started its SOF first.
- ISO 11898-1:2024 6.6.7.3: a frame pending during another frame shall start in the first bit after the intermission. 6.6.8: a node with a pending frame that samples a dominant bit at the third intermission bit shall take it as SOF, transmit its identifier from the next bit and take part in arbitration without becoming a receiver.
- Four RTL causes combined: (1) `m_canfd_bsp` accepted a Tx record only in IDLE or INTEG (`w_tx_frame_ready_common`), so a frame requested during another frame was not held; (2) `w_tx_start` existed only in IDLE and needed `i_tx_point`; (3) `m_canfd_btl` raises the transmit point only at the wrap of a bit cell, and a hard synchronization reloads the bit counter without one, so the bit started by the other node's SOF edge had no transmit point for this node; (4) `w_rx_sof_start` cleared `reg_tx_role` and the engine entered the identifier as a receiver.
- Impact: a node whose clock runs slightly slower than another node's never contends in the slot after a frame; its highest-priority frame waits until no faster node has a frame pending (priority inversion; breaks the response-time analysis of CAN). Measured: N0 (CAN clock 0.3 % slow) lost every round where it had the lower identifier; the reference node's SOF came 109 ns before N0's transmit point.
- Why it was missed: three equal DUTs have the same start latency and, in 43 of 61 tests, the same clock; R7 (P1) had fixed only the receiver side; REQ-FUNC-001 stated only the receiver rule.
- Fix (a)(b)(c): readiness also in INTERM and SUSP (`w_tx_frame_ready_base`; the TT reference message keeps IDLE/INTEG); `w_tx_join` takes the sampled SOF as the node's own when every start condition except the transmit point holds; the stuffer is seeded with the dominant SOF (`i_tx_seed_sof`); new REQ-FUNC-022 and TEST-128.
- Evidence (E2): `tb_sys_bfm` and `tb_sys_bfm5` B3 and B8 failed before the change and pass after (4446 checks each; N0 joined 10 times in B3 and 4 times in B8, counted by the test; monitor 0 findings; scoreboard 127/127 and 128/128). Unit regression 51/51; rule check and lint without new findings; the 18 failing system builds fail identically before and after (TC).

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 14. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| TBD-076 / DEC-173 | 2026-12-03 | m_canfd_bsp, m_canfd_stuf | [assessed: protocol violation] | Pending frame did not join the next arbitration when another node's SOF came first (cases A and B); priority inversion; N0 lost all 4 rounds of B8 (OH:4614); found by reference node of DEC-172 | Readiness only in IDLE/INTEG (`w_tx_frame_ready_common`), `w_tx_start` only in IDLE with `i_tx_point`, hard sync gives no tx point, `w_rx_sof_start` cleared `reg_tx_role` (OH:4614) | **Standard**: ISO 11898-1:2024 6.6.7.3 (stated at OH:4614) |

## 16. Phase P13 - Triage of the failing system builds, 2026-12-04

**Context.** After DEC-172 and DEC-173, 18 of the 62 system builds failed the bus monitor, the bus scoreboard or their own checks. On 2026-12-04 the designer asked for their triage (TR). Seventeen were testbench or test faults (TT reference messages not modelled by the scoreboard, undeclared intentional fault frames, an abort that the monitor cannot excuse, broken debug copies). `tb_sys_txcd` also showed a design defect.

**How found.** A debug copy of `tb_sys_txcd` printed, at every sample point and every transmit point of N0, the frame-engine state, the sent and sampled bits and the error terms (TR, `txcd_debug_trace.txt`). N0 had joined the frame of N1 through the DEC-173 path; after its stuff bit at 137.078 us the next transmit point (expected at about 139.08 us) was missing, and at the sample of 140.814 us the stale stuff-bit context (`reg_tx_adv` = 0, sent recessive, bus dominant) gave a bit error instead of an arbitration loss.

**Root-cause analysis (TBD-077, fixed by DEC-174).**
- CAN rule: a resynchronization with a phase error of magnitude <= SJW has the effect of a hard synchronization, after which the bit time restarts with SYNC_SEG; for an edge in PHASE_SEG2 this restart is the start of the next bit, whose transmission begins at SYNC_SEG. REQ-BTL-006 states the same for `tx_point` (OH:195).
- `m_canfd_btl` restarted the bit counter in that case without raising `reg_tx_point`; the transmit point existed only at the normal end of the cell. HDS 10.6.4 specified exactly this, so the RTL followed a specification error.
- Impact: a transmitter that meets the dominant edge of a faster node in its PHASE_SEG2 (in practice during arbitration, with an oscillator tolerance in the allowed range) does not present the next bit and checks the next sample against the previous one. After a logical recessive bit the stale context happens to give the right arbitration loss; after a stuff bit it gives a bit error and an error flag that destroys the winner's frame.
- Why it was missed: no test checked `tx_point` (`tb_btl_edge.sv` says so), the oscillator sweep checked only the sampled values, and the sequence needs a slow transmitter, a faster competitor and a stuff bit right before the loss.
- Fix: `reg_tx_point <= 1` in the edge clock of the PHASE_SEG2 restart; the hard synchronization and the PHASE_SEG1 restart keep no transmit point (OH:1475).
- Evidence (E3): `tb_btl_osc` now checks one `tx_point` per sample interval (TEST-129); with the fix removed the four builds with a faster transmitter fail (54, 69, 69 and 7 intervals), with the fix all eight pass.

**Findings.** Fix and confirmation: `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 15. Verification: section 16.

| ID | Found | Module | Severity / category | Symptom; detection | Analysis (root cause) | Basis |
|---|---|---|---|---|---|---|
| TBD-077 / DEC-174 | 2026-12-04 | m_canfd_btl | [assessed: protocol violation] | A transmitting node did not present the next bit after a resynchronization in PHASE_SEG2 with a phase-error magnitude <= SJW; in `tb_sys_txcd` N0 (clock 0.3 % slow) entered ERR_FLAG in the bit after a stuff bit instead of losing arbitration, and its flag broke the frame of N1 ("six equal bits at wire bit 11") (TR; OH:4615); found by the triage of the 18 failing builds | The SEG2 restart of `p_ff_btl_state` reloaded the bit counter without `reg_tx_point`; HDS 10.6.4 specified the restart without `tx_point`, in conflict with REQ-BTL-006 (OH:195; OH:4615) | **Standard**: ISO 11898-1:2024 7.3.3 (stated at OH:195) |

## 16. Verification of the fixes

One row per bug. "Result" is the result of each guard test on 2026-12-05; "Evidence" is the level of section 2.4; "Status" follows the rule of section 2.5. The old-RTL evidence of each bug is the "Guard" column of the record, repeated in the last column.

| ID | Phase | Guard tests and result on 2026-12-05 | Evidence | Status | Old-RTL evidence (record) |
|---|---|---|---|---|---|
| R1 | P1 | `tb_sys_mode`: PASS | E0 | **FIXED - test passes** (test never shown to detect this bug) | Later `tb_sys_mode` (OH:1425); old-RTL run: none (simulation not run, RV:486) |
| R2 | P1 | - | E0 | **NO TEST** named in the records | unknown dedicated test; old-RTL run: none |
| R3 | P1 | - | E0 | **NO TEST** named in the records | Overlapping-flag waveforms "still required" (RV:494) |
| R5 | P1 | - | E0 | **NO TEST** named in the records | TEST-040 named (RV:496); old-RTL run: none |
| R7 | P1 | - | E0 | **NO TEST** named in the records | unknown; old-RTL run: none. Transmitter side of the same rule remained missing until TBD-076 |
| R8 | P1 | - | E0 | **NO SIMULATION TEST** - static check only | Verilator EML lint 0/0 (RV:517); old-RTL run: none |
| F1 (11-11) | P2 | `tb_btl_edge`: PASS | E2 | **FIXED - verified** | `tb_btl_edge`; before/after shown: constant 13 and 26 after fix (RV:612, RV:656) |
| F2 (11-11) | P2 | - | E0 | **NO SIMULATION TEST** - static check only | STUF probe passes, BSP only linted (RV:657); old-RTL run: none |
| F3 (11-11) | P2 | `tb_stuf_fixed_form`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | STUF probe; unit `tb_stuf_fixed_form` named later (OH:1474) |
| F4 (11-11) | P2 | `tb_bsp_ack_tolerance`: PASS | E3 | **FIXED - verified** | `tb_bsp_ack_tolerance` 9/9, TEST-083; **with the tolerance forced off the late and two-bit cases fail** (RV:658) |
| F8 (11-11) | P2 | - | E1 | **NO TEST** named in the records | Simulation showed the hang before the fix (RV:631) |
| F5 (11-11) | P2 | `tb_tdc_unit`: PASS | E2 | **FIXED - verified** | `tb_tdc_unit`, TEST-067; **before fix m=2 read 6 and missed the echo** (RV:660) |
| F9 (11-11) | P2 | `tb_bsp_frame_cosim`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_bsp_frame_cosim` 96 frames, TEST-085 (OH:1407; RV:662); old-RTL run = first co-sim run failed |
| F10 (11-11) | P2 | (same as F9) `tb_bsp_frame_cosim`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | same as F9 |
| F11 (11-11) | P2 | (same as F9) `tb_bsp_frame_cosim`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | same as F9 |
| F12 (11-11) | P2 | (same as F9) `tb_bsp_frame_cosim`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | same as F9 |
| F13 (11-11) | P2 | (same as F9) `tb_bsp_frame_cosim`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | same as F9; example: id 0x17555ACA received with ACK (OH:1407) |
| DEC-110 (1) | P3 | - | E0 | **NO SIMULATION TEST** - static check only | TEST-086 / `tools/check_top_equiv.py`; old-RTL run: none |
| DEC-110 (4) | P3 | `tb_irq_event_map`: PASS | E0 | **FIXED - test passes** (test never shown to detect this bug) | regression test `irq_event_map` (OH:1411); old-RTL run: unknown |
| DEC-112 (ttb_miss) | P3 | - | E0 | **NO TEST** named in the records | unknown |
| DEC-114 (1) | P3 | - | E0 | **NO SIMULATION TEST** - static check only | slang log `lint/lint_top_slang_20261111.log` 0/0 (OH:1415). Note: protection still ineffective at system level until TBD-054 |
| DEC-114 (2) | P3 | - | E0 | **NO SIMULATION TEST** - static check only | slang; unknown test |
| DEC-114 (3) | P3 | - | E0 | **NO SIMULATION TEST** - static check only | slang; unknown test |
| DEC-114 (4) | P3 | `tb_sys_safev`: PASS | E0 | **FIXED - test passes** (test never shown to detect this bug) | slang; later `tb_sys_safev` (OH:1447) |
| DEC-116 | P4 | `tb_sys_smoke`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_smoke` 22 checks; old RTL failed the first run (OH:1417) |
| DEC-117 | P4 | `tb_sys_arb`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_arb` 360 checks; old RTL failed first run |
| DEC-118 (1) | P4 | `tb_sys_fd5`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_fd5` 1020 checks; old RTL failed |
| DEC-118 (2) | P4 | (as above (DEC-118 (1))) `tb_sys_fd5`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | as above |
| DEC-118 (3) | P4 | (as above (DEC-118 (2))) `tb_sys_fd5`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | as above |
| TBD-034 a | P4 | `tb_sys_fd5`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_fd5` at 40/60/80 ns (OH:1420); old RTL failed at 40 ns |
| TBD-034 b | P4 | (as above (TBD-034 a)) `tb_sys_fd5`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | as above |
| TBD-034 c | P4 | (as above (TBD-034 b)) `tb_sys_fd5`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | as above |
| TBD-035 | P4 | `tb_sys_fd5`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_fd5`; trace after fix: ACK edge sync in all frames (OH:1421) |
| TBD-036 = R4 | P4 | `tb_sys_boff`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_boff` 57 checks; recovery 2873 us (OH:1423); old RTL failed SYS-C-13 (OH:1422) |
| TBD-037 | P4 | `tb_sys_err`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_err` 170 checks |
| TBD-038 | P4 | `tb_sys_mode`: PASS<br>`tb_sys_lbkfd`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_mode`; later `tb_sys_lbkfd(5)` (OH:1446) |
| TBD-039 | P4 | `tb_sys_mode`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_mode` 168 checks, 3 errors before (OH:1426) |
| TBD-040 | P4 | `tb_sys_mode`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_mode` |
| TBD-041 | P4 | `tb_sys_ovl`: PASS | E2 | **FIXED - verified** | `tb_sys_ovl` 188; **case fails on the RTL before (N2 fell once) and passes after** (OH:1429) |
| TBD-042 | P4 | `tb_sys_ovl`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_ovl` 156; final test not rerun on old RTL, earlier reproducer showed 2 frames (OH:1428) |
| DEC-129 a | P4 | `tb_sys_integ`: PASS<br>`tb_sys_boff`: PASS | E3 | **FIXED - verified** | `tb_sys_integ`, `tb_sys_boff` SYS-C-13b; **with the condition switched off: 21.8 us, 2 failing checks; SYS-C-13b 1 failing** (OH:1430) |
| DEC-129 b | P4 | `tb_sys_integ`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_integ` 21.9 us |
| TBD-043 a | P4 | `tb_sys_fdrep`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_fdrep` 63; **failed with 2 checks before** (OH:1432) |
| TBD-043 b | P4 | (DEC-131 (OH:1432) names `tb_sys_fdrep` as the reproducer of TBD-043) `tb_sys_fdrep`: PASS | E3 | **FIXED - verified** | **checked by removal: reproducer fails again** (OH:1432) |
| TBD-044 | P4 | `tb_sys_ts`: PASS | E2 | **FIXED - verified** | `tb_sys_ts`; **15 checks, 8 failing before** (OH:1434) |
| TBD-045 | P4 | `tb_sys_ts`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_ts` 22 (as above) |
| TBD-046 | P4 | `tb_sys_tsx16`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tsx16` |
| TBD-047 | P4 | `tb_sys_tout`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tout` 23/40 |
| TBD-048 = RV-003 | P4 | `tb_sys_pwr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_pwr` 75; 20 of 77 failed before (OH:1438) |
| TBD-049 | P4 | `tb_sys_pwr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_pwr` |
| TBD-050 | P4 | `tb_sys_pwr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_pwr` |
| TBD-051 | P4 | `tb_sys_pwr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_pwr` |
| TBD-052 | P4 | `tb_wake_faddr`: PASS<br>`tb_sys_pwr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_wake_faddr`, `tb_sys_pwr` |
| TBD-053 | P4 | `tb_sys_pwr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_pwr`; unit tests had driven `i_bus_idle` by hand (OH:4591) |
| TBD-054 | P4 | `tb_wprot_init_hold`: PASS<br>`tb_sys_prot`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_wprot_init_hold` (both phases), `tb_sys_prot` |
| TBD-055 | P4 | `tb_sys_pwr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_pwr` |
| TBD-056 | P4 | `tb_sys_srst`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_srst` 11; 4 failing before (OH:1441) |
| TBD-057 | P4 | `tb_sys_lock`: PASS<br>`tb_sys_saf_a`: PASS<br>`tb_sys_saf_b`: PASS | E3 | **FIXED - verified** | `tb_sys_lock`, `tb_sys_saf_a/b/c`; **build _a fails with the old `m_canfd_safe`** (OH:1445) |
| TBD-058 | P4 | `tb_sys_lock`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_lock` 116 |
| TBD-059 | P4 | `tb_sys_prot`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_prot` 111/112 |
| TBD-061 | P5 | `tb_sys_tt`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tt` SYS-C-21, TEST-106 |
| TBD-062 = RV-001 | P5 | `tb_sys_tt`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tt` |
| TBD-063 | P5 | `tb_sys_tt`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tt` |
| TBD-064 | P5 | `tb_sys_tt`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tt` |
| TBD-065 | P5 | `tb_sys_tt`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tt` |
| TBD-066 | P5 | `tb_sys_tt`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_tt` |
| TBD-068 | P5 | `tb_sys_ttg`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_ttg` SYS-C-24, TEST-109 |
| DEC-156 (4) | P5 | `tb_sys_ttg`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_ttg` |
| TBD-069 | P5 | `tb_sys_ttr`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_ttr` SYS-C-25, TEST-110 |
| TBD-070 | P5 | `tb_sys_ttn`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_ttn` SYS-C-26, TEST-112 |
| TBD-072 | P5 | `tb_sys_initx`: PASS | E3 | **FIXED - verified** | `tb_sys_initx` SYS-C-29, TEST-115; **fails without the fix** (OH:1462) |
| TBD-073 | P6 | `tb_sys_dma`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_dma` TEST-116; no DMA test existed before (OH:4611) |
| RV-002 | P7 | `tb_sys_rv`: PASS | E3 | **FIXED - verified** | TEST-125 A; failed with fix undone |
| RV-004 | P7 | `tb_sys_rv`: PASS | E3 | **FIXED - verified** | TEST-125 C/C2 (12 offsets); C2 failed with late refusal undone |
| RV-005 | P7 | `tb_sys_rvstop`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | TEST-127 `tb_sys_rvstop`; undo run: not listed |
| RV-008 | P7 | `tb_sys_rv`: PASS | E3 | **FIXED - verified** | TEST-125 E; failed with fix undone |
| RV-009 | P7 | `tb_sys_rvinj`: PASS (2 builds) | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | TEST-126 both builds; undo run: not listed |
| RV-010 | P7 | `tb_sys_rv`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | Structural scan `lint/structural_checks_20261201.md` (RV:765); TEST-125 |
| RV-011 | P7 | `tb_sys_rv`: PASS | E3 | **FIXED - verified** | TEST-125 B; failed with fix undone |
| R6 = F-3 (BK) | P7 | `tb_sys_rv`: PASS<br>`tb_bsp_iso_rx`: PASS | E3 | **FIXED - verified** | TEST-125 G; **printed old 6075 ns with fix undone**; BK `tb_bsp_iso_rx` "RX cc_crc_active" before/after (BR:79) |
| R10 | P7 | `tb_sys_rv`: PASS | E3 | **FIXED - verified** | TEST-125 H; failed with fix undone |
| R9 | P7 | `tb_sys_safev`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_safev`, `err`, `boff`, `dcls` pass; undo run: none |
| tx_pause | P7 | `tb_sys_rv`: PASS | E3 | **FIXED - verified** | TEST-125 F (+4000 ns); failed with fix undone |
| S-1 | P8 | `tb_bsp_iso_rx`: PASS<br>`tb_sys_susp`: PASS | E2 | **FIXED - verified** | `tb_bsp_iso_rx` "SUSP gap" 5 bit before, 8 after; `tb_sys_susp` 16.04 → 19.04 (BR:77) |
| F-1 (BK) | P8 | `tb_bsp_iso_rx`: PASS | E2 | **FIXED - verified** | `tb_bsp_iso_rx` "SUSP sof": own SOF inside other frame before (BR:78) |
| F-10 (BK) | P8 | `tb_bsp_iso_rx`: PASS | E2 | **FIXED - verified** | `tb_bsp_iso_rx` "RX cc_crc_passive": dominant before, none after (BR:80) |
| F-4 (BK) | P8 | `tb_bsp_iso_rx`: PASS | E2 | **FIXED - verified** | `tb_bsp_iso_rx` "RX fd_rrs_recessive" (BR:81) |
| F-5 (BK) | P8 | `tb_bsp_iso_rx`: PASS | E2 | **FIXED - verified** | `tb_bsp_iso_rx` "TX dombit" (BR:82) |
| F-6 (BK) | P8 | `tb_bsp_iso_rx`: PASS | E2 | **FIXED - verified** | `tb_bsp_iso_rx` "TX fdf" (BR:83) |
| F-9 (BK) | P8 | `tb_bsp_iso_rx`: PASS | E2 | **FIXED - verified** | `tb_bsp_iso_rx` passive flag case (BR:84) |
| F-11 (BK) | P8 | `tb_bsp_rand`: PASS | E2 | **FIXED - verified** | `tb_bsp_rand` case t27 (BR:85) |
| F-12 (BK) | P8 | `tb_bsp_rand`: PASS | E2 | **FIXED - verified** | `tb_bsp_rand` flip at bit 0 (BR:86) |
| F-13 (BK) | P8 | `tb_bsp_rand`: PASS | E2 | **FIXED - verified** | `tb_bsp_rand` case r129 (BR:87) |
| F-14 (BK) | P8 | `tb_bsp_rand`: PASS | E2 | **FIXED - verified** | `tb_bsp_rand` stress (BR:88) |
| F-15 (BK) | P8 | `tb_sys_boff`: PASS | E2 | **FIXED - verified** | `tb_sys_boff` 60/60 after, 5 errors before (BR:89) |
| F-16 (BK) | P9 | `tb_sys_fderr`: PASS | E2 | **FIXED - verified** | `tb_sys_fderr` SYS-F-ERR 404 checks, **fails on old RTL** (BH:5799); seeds 1-8 pass; seed-2 hang attribution "an inference" (BR:104) |
| F-7 (BK) | P10 | `tb_sys_esi`: PASS | E1 | **FIXED - test passes** (old-RTL failure shown on the first run only) | `tb_sys_esi` SYS-F-ESI 159 (note-rel:34); old-RTL run: unknown |
| F-8 (BK) | P10 | `tb_sys_delerr`: PASS | E3 | **FIXED - verified** | `tb_sys_delerr` A/B/C; **mutant without F-8 fails A/B** (note-rel:32) |
| ELAB-395 | P10 | `tb_tt_extsync`: PASS | E3 | **FIXED - verified** | unit `tt_extsync` **fails on old RTL** (9 done pulses); `dead_reg_check.py` 106 → 0 findings over 35 configurations (BH:5802) |
| dom_stk | P10 | `tb_sys_delerr`: PASS | E3 | **FIXED - verified** | `tb_sys_delerr` case D; **mutant without the clear fails D** (note-rel:32) |
| TBD-076 | P12 | `tb_sys_bfm`: PASS<br>`tb_sys_bfm5`: PASS | E2 | **FIXED - verified** | TEST-128 `tb_sys_bfm`/`bfm5`; **B3 and B8 failed before the change** (OH:1474); 18 other failing builds fail identically pre/post (TC) |
| TBD-077 | P13 | `tb_btl_osc`: PASS | E3 | **FIXED - verified** | TEST-129 `tb_btl_osc` (`btl_osc_*`, one `tx_point` per sample interval); **with the fix removed the four builds with a faster transmitter fail** (54, 69, 69, 7 intervals) (OH:1475; OH:3731) |

### 16.1 Guard tests that did not pass on 2026-12-05

None: every guard test named by the records passed (system and reference-node tests on 2026-12-05, unit tests in the regression of 2026-12-04).

The system-build failures of 2026-12-04 are analysed in the triage of 2026-12-04 (TR). The triage traced one failure,
the bus-monitor failure of `tb_sys_txcd`, to TBD-077 (P13), which DEC-174 fixed. The other failures were testbench or
test faults, not one of the bugs above; DEC-176 corrected them and all 59 builds pass on 2026-12-05.

### 16.2 Limits of this verification

1. The status is derived from the test names in the records and the results of the regression of 2026-12-05, run
   after DEC-176 (not for a single bug). No test was checked to exercise the exact scenario of each bug.
2. A PASS shows the current RTL passes the test; it shows detection of the bug only where the evidence level is E3 or E2.
3. Mutation runs of the BK fixes (P8 to P10) were made in the BK copy and were not repeated in OPEN after the merge (GO).
4. The bus monitor and the reference node (DEC-172) check the bus independently only in the tests run after
   2026-12-03; earlier passes of the same tests were DUT-to-DUT only.

## 17. Cross-phase root-cause analysis

The measures taken against each class are in `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 15.

| Root-cause class | Bugs (examples) | Why it escaped earlier checks |
|---|---|---|
| ISO rule implemented for one role or one case only | R7 / TBD-076, R3 / F-8, F-1, F-5, F-12, S-1 | Equal DUTs share the same misreading; the reviewer's reading was not tested against a second implementation |
| One-clock-early or one-clock-late register use in the single frame sequencer | F8, F11, F12 (11-11), TBD-045, TBD-069 | Unit benches with ideal timing; the effect is a skipped field or a stale value |
| Transmitter echo delay not used everywhere the sent and sampled bits are compared | DEC-118 (1)-(3), TBD-034 a-c, TBD-035 | No loop delay in unit benches and in DUT-to-DUT tests at 0 ns |
| Clock-domain assumption (a path that needs the clock it controls, or reads another domain directly) | DEC-110 (1), DEC-114 (2), RV-002, RV-005, RV-010, RV-011 | Single-clock unit benches; system clocks always running |
| Integration wiring (unconnected, bypassed or wrongly mapped ports) | DEC-114 (1)(3)(4), DEC-112, TBD-062, TBD-073, RV-008, RV-009 | Each block passes its own test; the top was hand written |
| Pulse / level mismatch and set-only registers | TBD-040, TBD-070, ELAB-395, dom_stk | No rule for registers without a clear path |
| Unit bench drove a neighbour signal by hand | DEC-118 (1), TBD-053, TBD-054, TBD-036 | The hand-driven value is one the real neighbour never produces |
| Fix that introduced or left a defect | F-14 -> F-15, R3 -> F-8, R7 -> TBD-076, DEC-164 parity draft | The fix was verified against its own finding only |

## 18. Open findings at the date of this report

Findings observed but not yet confirmed or rejected as RTL bugs; their disposition is tracked in `VLSIT_CAN_FD_CONTROLLER_BUG_FIX_REPORT.md` section 16.

| Item | State |
|---|---|
| 18 of 62 system builds failed (regression of 2026-12-04 after DEC-174, bus monitor and scoreboard on) | Same 18 builds as on 2026-12-03; 17 with the same kinds and numbers of FAIL lines. Triage (TR): TT reference messages built from `R_TT_REF` are not modelled by the scoreboard (`tt`, `ttm`, `ttw`, `ttb`, `ttn`, `trgp`, `ttg`, `ttr`, `san`); intended faulty frames not declared (`e2e`, `dcls` x2); the monitor cannot excuse a declared abort (`initx`, `rvstop`); broken debug copies (`dmad`, `sand`, `ttx0`); `txcd`: RTL defect TBD-077 (fixed, DEC-174; the bus-monitor failure is gone) and two test faults (rwi write of `TXB_REQ`, parity flip after the selection) that still failed it |
| Bus-off output timing (review CANFD-RTL-001) | Dominant can last up to the rest of the bit in which bus-off is reached; HDS did not state from which point the pin is recessive |
| VLSIT_BK fixes (S-1, F-1 to F-16, ELAB-395, dom_stk) have no DEC row in the OPEN HDS | Recorded only in the BK HDS, the BK review and the merge commit |
| Mutation runs of the BK fixes in the OPEN copy | Not done (GO) |
| Join path of DEC-173 in TT builds and between two DUTs | Not tested |
| Old-RTL evidence for E1/E0 bugs | 68 bugs |

## Appendix A - Sources and citation keys

| Key | File (line numbers refer to this file as read on 2026-12-04) |
|---|---|
| OH | `C:/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/016_CAN_Controller/spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (OPEN copy). DEC-001..104 at lines 4411-4513, DEC-105..178 at lines 1406-1479, TBD rows at lines 4547-4622 |
| RV | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/CAN_Controller_review_2026-11-14.md` (RV-001..011 lines 98-242; Appendix B leaf review 2026-11-09 lines 392-436; Appendix C disposition 2026-11-09 lines 474-521; Appendix E ISO review 2026-11-11 lines 570-667; Appendix G closure 2026-12-01 lines 740-765) |
| MA | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/merge_vlsit_bk_analysis_2026-12-03.md` |
| TC | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/tbd076_pre_fix/regression_compare_20261203.md` |
| PP | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/review_probe_2026-11-11/m_canfd_btl_sync_stall_fix.patch` |
| TR | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/regression_triage_20261204/regression_triage_2026-12-04.md` (triage of the 18 failing system builds, 2026-12-04; trace `txcd_debug_trace.txt` in the same folder) |
| BH | `C:/HQuan/102_MyGithub/VLSIT_BK/IP/016_CAN_Controller/spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (BK copy; DEC-163..168 at lines 5798-5803, **BK numbering**) |
| BR | `C:/HQuan/102_MyGithub/VLSIT_BK/IP/016_CAN_Controller/review/rtl_iso_review_2026-11-30.md` (BK ISO review, S-1, F-1..F-16) |
| GB | `git -C VLSIT_BK log -- IP/016_CAN_Controller/rtl`: d504307 2026-11-16, e78e31a 2026-11-18 "Fix bugs", fd66d78 2026-11-28 "Resolve timing violations of CAN IP", 2f39b2e 2026-12-01 "Release test plan", e11747e 2026-12-01 "Fix bug", 337aa8c 2026-12-02 "Fix bugs" |
| GO | `git -C VLSIT_OPEN_IP_CORE/016_CAN_Controller show bb84fff` (2026-12-03, "Merge the VLSIT_BK protocol fixes and TXH timing change into this IP"); base import b13f5a8 2026-12-01 |
| note-rel / note-bm | memory notes (background only) `C:/Users/PC/.claude/projects/C--HQuan-102-MyGithub/memory/canfd-controller-relocation.md` and `canfd-busmon-bfm-state.md` |

**Identifier collisions (read before using the IDs):**

- DEC-163..DEC-168 mean different things in the two HDS copies. OPEN DEC-163..168 are safety mechanisms (OH:1464-1469); BK DEC-163..168 are the ISO fixes (BH:5798-5803). In this file BK rows are always written "BK DEC-1nn".
- Two unrelated "F" series exist. **F1..F13 (11-11)** are findings of the 2026-11-11 ISO review in the OPEN repository (RV:600-667). **S-1, F-1..F-16 (BK)** are findings of the 2026-11-30 ISO review in the BK repository (BR:20-52, BR:75-90). The brief named `research/iso_canfd_findings.md` as the home of F-01..F-16: that OPEN file is an archival 2015-standard research note dated 2026-11-07 and contains no F-nn identifiers (grep for `F-[0-9]` returns nothing); the F-1..F-16 series is in BR.
- The merge plan proposed to add the BK decisions to OPEN as DEC-172..178 (MA:42); this was not done: OPEN DEC-172/173 are the bus monitor and TBD-076 (OH:1473-1474), and the merge commit says "HDS decisions DEC-172 onwards" were not yet done (GO). The BK fixes therefore have **no DEC row in the OPEN HDS**; their only records are BH, BR, GB and the merge commit message.
- R6 (2026-11-09 review) and F-3 (BK) are the same defect, fixed twice (OPEN DEC-171 and BK DEC-163); the merge took the BK form, which also contains F-10 (MA:32; GO). Counted once below.
- RV-001 = TBD-062, RV-003 = TBD-048, R4 = TBD-036 (OH:1472; RV:746-758). Counted once each.

**Counting rule.** One row per distinct root cause that a source records as an RTL defect and that was changed in RTL. Where one DEC/TBD records several independent causes (e.g. DEC-106 five defects, TBD-034 three causes) each cause is one row with a suffix (a, b, c). Findings that are feature gaps, safety-mechanism additions, testbench defects or design-limit changes are not counted (section 4).

## Appendix B - Reproduction

```
python research/doc_generators/extract_bug_basis.py     # ISO clauses stated by the cited records -> bug_basis.csv
python research/doc_generators/build_bug_reports.py     # this document and the fix report
python verification/env/tools/make_bug_charts.py        # figures in spec/figures/bug_report/
```

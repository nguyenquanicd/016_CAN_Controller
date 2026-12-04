# VLSIT CAN FD Controller - RTL Bug Report

| Item | Value |
|---|---|
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` |
| IP | VLSIT CAN FD controller (`VLSIT_OPEN_IP_CORE/016_CAN_Controller`) |
| RTL baseline | Commit `bb84fff` (2026-12-03, merge of the VLSIT_BK protocol fixes) plus the uncommitted DEC-173 change of `rtl/m_canfd_bsp.sv` and `rtl/m_canfd_stuf.sv` |
| Period covered | 2026-11-09 (first RTL review) to 2026-12-03 (DEC-173) |
| Date | 2026-12-04 |
| Companion documents | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (design specification, DEC and TBD tables), `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` (verification environment and test status) |
| Status | Draft for the designer's review. Every fact is taken from a project record and carries a citation key (Appendix B); nothing is re-measured for this report unless stated |

## 1. Executive summary

- **101 distinct RTL bugs** were found and fixed between 2026-11-09 and 2026-12-03, in twelve phases (P1 to P12). A bug is one root cause that a project record names as an RTL defect and that was changed in RTL; DEC rows that list several independent causes are split (section 2.2).
- **The frame engine dominates:** `m_canfd_bsp` is involved in 50 of the 101 bugs, the top-level integration `m_canfd_top` in 26. 70 of the 101 bugs involve at least one of the two (Figure 3).
- **Most bugs are protocol violations:** 52 violate a rule of ISO 11898-1:2024; 32 are robustness defects (stuck states, lost commands, wrong status); 8 lose or duplicate data; 7 defeat a safety function; 2 are cosmetic (Figure 1).
- **The detection method decided what was found.** The largest single harvest (36 bugs, P4) came from the first multi-node system simulation; the phases driven by code, ISO-text or structural review (P1, P2, P3, P7, P8, P10, each with the simulations that confirmed the fixes) found 51; constrained-random runs and the independent bus monitor found the rare corner cases late (F-16, TBD-076) (Figure 4).
- **Every system result before 2026-12-03 was DUT-to-DUT only.** The designer's record states that those pass counts show interoperation of the DUT with copies of itself, not ISO conformance (OH:3608, OH:1473). TBD-076 (P12) is the proof: three equal DUTs cannot show it, and it was found within hours of adding an independent reference node.
- **Evidence that a guarding test fails on the old RTL** (mutation, fix-undo or before/after run) exists for 33 of the 101 bugs; for 54 the evidence is that the new test failed on its first run and passes after the fix, and 14 were fixed after code reading with static checks only (section 17).
- **Open:** 18 of the 62 system builds fail with the current RTL; all 18 fail identically with the RTL before DEC-173, and no record attributes them to an RTL defect yet (section 18). The VLSIT_BK fixes merged on 2026-12-03 have no DEC row in the OPEN HDS.

![Figure 1 - RTL bugs fixed per phase and category](figures/bug_report/bug_phase_category.svg)

*Figure 1 - RTL bugs fixed per phase, stacked by category.*

![Figure 2 - Cumulative RTL bug fixes](figures/bug_report/bug_cumulative.svg)

*Figure 2 - Cumulative number of fixed RTL bugs over the fix date. The steps of 2026-11-11, 11-14 and 12-01 are the first simulations, the system bring-up and the review closure with the ISO review of the second copy.*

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

### 2.3 Evidence levels

| Level | Meaning | Examples |
|---|---|---|
| E3 - mutation / fix undone | The guarding test was run against the RTL with the fix removed and failed | DEC-129, TBD-043b, TBD-057, DEC-171 cases A/B/C2/E/F/G/H, F-8, dom_stk, ELAB-395, F4 (11-11) |
| E2 - before / after | A measurement on the old RTL is recorded next to the result on the new RTL | TBD-041, TBD-044, TBD-072, TBD-076, F-16, F5 (11-11), F1 (11-11), the BK `tb_bsp_iso_rx` cases |
| E1 - first-run failure | The new test failed on its first run and passed after the fix; no later run on the old RTL | most of P4 and P5 |
| E0 - static only | Fixed after code reading with rule check and lint only; no simulation on the day | P1 (2026-11-09), P3 |

## 3. Timeline of the fixing process

| # | Phase | Dates (found → fixed) | Method of detection | Bugs |
|---|---|---|---|---|
| P1 | Leaf review of BSP/EML | 2026-11-09 → 2026-11-09 | Reading of RTL against HDS and ISO extract; no simulation (RV:408-410, RV:486) | 6 |
| P2 | ISO review and first simulation | 2026-11-11 → 2026-11-11 | ISO 11898-1:2024 read directly, BTL unit probe `tb_btl_edge`, unit tests, BSP co-simulation against `can_frame_model.py` (RV:578-585, RV:652-667; OH:1407) | 11 |
| P3 | Top integration and structural lint | 2026-11-11 → 2026-11-11 | Top rework review, slang `empty-output-connection` warning (OH:1411, OH:1413, OH:1415) | 7 |
| P4 | System bring-up, 3 DUT nodes | 2026-11-11..14 → 2026-11-12..14 | New system tests SYS-C-xx, Verilator (OH:1417-1443) | 36 |
| P5 | TT-CAN bring-up | 2026-11-16..18 → same days | TT system tests SYS-C-21..29 (OH:1452-1462) | 11 |
| P6 | Safety mechanisms | 2026-11-18 → 2026-11-18 | Wiring of SM-14 and its test SYS-C-30 (OH:1464; OH:4605) | 1 |
| P7 | Integration review closure | review 2026-11-14 (leaf items 2026-11-09) → 2026-12-01 | Review RV-001..011 by reading; fixed with TEST-125..127 (OH:1472; RV:740-765) | 11 |
| P8 | ISO review of BSP in BK | 2026-11-30 → 2026-11-30 / 12-01 (commits 2f39b2e, e11747e) | ISO text review, 3-node probe `tb_sys_susp`, unit `tb_bsp_iso_rx`, random BSP campaign `tb_bsp_rand` (BR:7-10, BR:75-92; BH:5798) | 12 |
| P9 | F-16 from random system seeds (BK) | 2026-12-01 → 2026-12-01 (commit 337aa8c 2026-12-02) | `tb_sys_rand_big` seed 5 (BR:90, BR:100-104; BH:5799) | 1 |
| P10 | F-7, F-8, ELAB-395, dom_stk (BK) | 2026-12-02 → 2026-12-02 (commit 337aa8c) | Designer decision per ISO (F-7, F-8); Design Compiler elaboration report ELAB-395; new set-only register rule check (BH:5800-5803) | 4 |
| P11 | Merge BK → OPEN | 2026-12-03 (bb84fff) | Three-way merge, lint, slang, dead_reg_check, TXH pipeline compare (GO; MA) | 0 new |
| P12 | Independent bus monitor + reference node | 2026-12-03 → 2026-12-03 | Passive ISO bus monitor and reference node `can_bfm.sv`, test `tb_sys_bfm` (OH:1473-1474; OH:4608) | 1 |

Total 6+11+7+36+11+1+11+12+1+4+0+1 = 101 rows. The duplicate pairs RV-001/TBD-062, RV-003/TBD-048, R4/TBD-036 and R6/F-3 are each one row.

Per-phase breakdown by module and by category is in section 5; the chart table is in section 7.

The table summarises the twelve phases. Section 4 onwards gives, per phase, the context, how the bugs were found, the root-cause analysis and the full bug table.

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

| **All** | 2026-11-09..12-03 | **101** | bsp 50, top 26, pwr 8, tt 8, btl 6, txh 5, ts 5, eml 4, stuf 4, irq 3, wprot 3, rxh 2, wake 2, safe 2, tdc 1, dma 1, txpause 1, pn 1 | protocol 52, robustness 32, data loss 8, safety 7, cosmetic 2 | |

The counts were computed from the CSV of section 7. Phase P4 count check: DEC-116, DEC-117, DEC-118 (3), TBD-034 (3), TBD-035 to TBD-042 (8), DEC-129 (2), TBD-043 (2), TBD-044 to TBD-059 (16) = 36. P8: S-1, F-1, F-4, F-5, F-6, F-9, F-10, F-11, F-12, F-13, F-14, F-15 = 12. Stated severities (High/Medium/Low, P1/P2) are recorded per row in section 3; the category column is the report's classification for all rows so that the chart has one scale.

![Figure 3 - RTL bugs per module](figures/bug_report/bug_module.svg)

*Figure 3 - RTL bugs per module (a bug that spans two modules counts for both).*

![Figure 4 - RTL bugs per detection method](figures/bug_report/bug_detection.svg)

*Figure 4 - RTL bugs per main detection method of the phase.*

**Reading of the timeline.**

1. **Review before simulation (P1, 2026-11-09)** found the defects that are visible in the code: missing DLC cases, wrong counter widths, a loopback path that could never succeed. The fixes were checked by lint only.
2. **The first simulations (P2, P3, 2026-11-11)** found defects that are only visible in time: a sample point that moved by one clock per edge, a frame engine that hung in the first fixed stuff bit, a stuffer that forgot the SOF bit. Co-simulation against the independent Python frame model was the decisive tool.
3. **The three-node system (P4, P5, 2026-11-11 to 11-18)** found 47 integration and protocol defects that no unit bench could show, because the unit benches drove the neighbouring signals by hand (section 16).
4. **Reviews against the standard (P7, P8, 2026-11-30 to 12-01)** found the rules that equal DUT nodes agree on even when the rule is wrong: the suspend-transmission timing, SOF in suspend, passive flags, RRS of FD frames.
5. **Random and independent checking (P9, P12, 2026-12-01 to 12-03)** found the last two by construction: F-16 needed a rare error position (seed 5, iteration 85), TBD-076 needed a node whose start latency differs from the DUT's.

## 4. Phase P1 - Leaf review of 2026-11-09 (fixed by DEC-088 the same day)

**Context.** The first leaf review read `m_canfd_bsp` (frame engine) and `m_canfd_eml` (error management) against the HDS and an extract of ISO 11898-1:2024. No simulation existed (RV:408-410).

**How found.** Code reading. Disposition and fix on the same day (DEC-088); evidence E0: rule check and lint only, "No simulation was run" (RV:486, RV:518).

**Root-cause analysis.**
- *Missing cases in decoders* (R2: `f_dlc_len` had no case for Classic DLC 9 to 15) - a decoder written from the FD table only.
- *Counters sized or thresholded by intuition, not by the standard* (R8: a 7-bit REC capped at 127 with error-passive at 127; ISO requires REC up to 255 and passive at 128).
- *Event double counting* (R5: two events raised for one bit error gave TEC +16).
- *A rule implemented for the normal case only* (R1: loopback needs a virtual dominant ACK; R7: SOF in the third intermission bit accepted for the receiver only - the transmitter side of the same rule stayed missing until TBD-076, 24 days later).
- R3 (error delimiter) was fixed with a choice that F-8 (BK, 2026-12-02) later replaced: an example of a fix that met the reviewer's reading but not the standard.

**Bug table.**

Source text: RV:416-422 (findings), RV:430-436, RV:492-505 (disposition), RV:509-521 (changes and static checks); OH:4491 (DEC-088). Evidence level of the fixes on that day: rule check and lint only, "No simulation was run" (RV:486, RV:518). Section of the review: R1-R7 are listed as "Findings that block software development or interoperability" (RV:412), R8-R9 as "matter for integration and safety" (RV:426).

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| R1 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW (RV:412) | Internal loopback could not complete a transmission (ACK error); code reading (RV:416) | Node never drove a dominant ACK in loopback; `reg_ack_seen` needed a dominant ACK → virtual dominant ACK to the transmit-side monitor in internal and external loopback (RV:492) | Later `tb_sys_mode` (OH:1425); old-RTL run: none (simulation not run, RV:486) |
| R2 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW | Classic DLC 9..15 received as 0 data bytes, wrong CRC position (RV:417) | `f_dlc_len` had no case for `{fd=0, dlc 9..15}` → decode to 8 bytes (RV:493) | unknown dedicated test; old-RTL run: none |
| R3 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW | Error delimiter left after 8 samples regardless of level; overlapping flags give early exit and overloads (RV:418) | `ERR_DEL` counted 8 samples whatever the level → 8 consecutive recessive samples, dominant restarts the run (RV:494). **Later replaced** by F-8 (BK DEC-166, BH:5801) | Overlapping-flag waveforms "still required" (RV:494) |
| R5 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp, m_canfd_eml | blocks SW | TEC +16 instead of +8 for a first bit error; passive transmitter errors never counted; exception 2 missing (RV:420) | `evt_tx_err_count` and `evt_tx_bit_err_flag` both raised; suppression for whole passive state → one generic +8 event, exception-qualified events (RV:496) | TEST-040 named (RV:496); old-RTL run: none |
| R7 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW (status "Suspected", RV:422) | Dominant bit in third intermission bit not taken as SOF (RV:422) | FSM moved to IDLE whatever the level; `w_rx_sof_start` needed IDLE with idle_count >= 11 → SOF accepted directly in INTERM at the third bit (RV:498) | unknown; old-RTL run: none. Transmitter side of the same rule remained missing until TBD-076 |
| R8 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_eml | integration/safety (RV:426) | REC capped at 127 and passive declared at 127 (RV:430) | 7-bit REC, `REC >= 127` → REC to 255, passive at 128, +8 saturates at 255, REC above 127 set to 127 after a good reception (RV:499) | Verilator EML lint 0/0 (RV:517); old-RTL run: none |

Deferred from this review and fixed later: R4 (→ TBD-036, P4), R6 (→ DEC-171 / F-3, P7), R9 and R10 (→ DEC-171, P7). Not RTL defects by the disposition: R11, R12, R13, R14 (RV:502-505).

## 5. Phase P2 - ISO review and first simulation of 2026-11-11 (DEC-104, DEC-106; Appendix E)

**Context.** First unit simulations and a direct reading of ISO 11898-1:2024 (appendix E of the 2026-11-14 review). F1 to F4 and F8 were rated High, F5 and F6 Medium (RV:600, RV:633). F9 to F13 were found by the first co-simulation of the frame engine against the independent Python frame model `verification/models/can_frame_model.py` (96 frames, TEST-085).

**Root-cause analysis.**
- *Counter stall on a no-op event* (F1 (11-11)): in `p_ff_btl_state` the normal tick was the `else` branch of `w_edge_accept`, so an edge in Sync_Seg that needed no correction still froze the time-quantum counter; the sample point drifted by one clock per edge. A unit probe measuring the sample-point position (13, 13, 14, 14 clocks) showed it at once.
- *Off-by-one-clock register use* (F11: DLC to DATA decision used the length register one clock before it was written; F8: the field step depended on a flag that a fixed stuff slot cleared) - the classic hazard of a single sequencer that mixes registered and combinational views of the same field.
- *SOF not part of the stuffing run* (F9): the clear of the stuffer and the transmit point of SOF coincide; the run started after SOF. The same structural point came back in DEC-173 (the joined SOF must seed the run).
- *Pin driven outside the transmitter role* (F10) - a receiver drove stale bits; only the co-simulation with a second, independent decoder could show the collision.
- *Error classification* (F2, F3): an SBC mismatch and a wrong fixed stuff bit raised a stuff error instead of an FCRC/form error - same counters, but different reaction timing.
- *Time base of the TDC* (F5): the TDC counted prescaled quanta, so with prescaler 2 the measured delay was halved and the secondary sample point was wrong.

**Bug table.**

Severity as stated in RV: F1-F4 and F8 under "High" (RV:600), F5 and F6 under "Medium" (RV:633). F9-F13 were found by the first co-simulation (RV:663-667; OH:1407).

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| F1 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_btl | High | Sample point moved by one clock on every edge in Sync_Seg: 13,13,14,14 clocks (m=1), 26/27 (m=2) instead of constant (RV:602-610); unit probe `tb_btl_edge` | In `p_ff_btl_state` the tick branch was the `else` of `w_edge_accept`, so `reg_div`/`reg_t` stalled on a no-op edge → `w_edge_noop`, normal counter update when the edge causes no synchronization (RV:603, RV:612; PP) | `tb_btl_edge`; before/after shown: constant 13 and 26 after fix (RV:612, RV:656) |
| F2 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_bsp, m_canfd_stuf | High | SBC mismatch raised an immediate stuff error from the CRC field instead of an FCRC error after the delimiter (RV:614-617); review | `w_stuff_err = i_sample && (w_rx_stuff_err \|\| w_rx_sbc_err)` → SBC error moved to the CRC-error path (RV:618, RV:657) | STUF probe passes, BSP only linted (RV:657); old-RTL run: none |
| F3 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_stuf, m_canfd_bsp | High (counters same, LEC differs, RV:622) | Wrong fixed stuff bit reported as stuff error instead of form error | Fixed slot raised `o_rx_stuff_err` → own `o_rx_form_err` output (RV:623, RV:657) | STUF probe; unit `tb_stuf_fixed_form` named later (OH:1474) |
| F4 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_bsp | High | Transmitter reported ACK error when a receiver's ACK came one bit late (two-bit CRC delimiter not accepted) (RV:625-627) | `ENUM_ST_CRC_DEL` went straight to `ENUM_ST_ACK` → second CRC delimiter bit for the transmitter, ACK phase up to two bits, ISO FD only (RV:658) | `tb_bsp_ack_tolerance` 9/9, TEST-083; **with the tolerance forced off the late and two-bit cases fail** (RV:658) |
| F8 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_bsp | High | No ISO FD frame could be transmitted: FSM stuck at `ENUM_ST_FIX_PRE` (simulation, found while testing F4) (RV:630-631) | `w_tx_field_step = i_sample && reg_tx_adv` and `reg_tx_adv` cleared on a fixed stuff slot → `reg_tx_fixed` registered at the transmit point steps the field (RV:631) | Simulation showed the hang before the fix (RV:631) |
| F5 (11-11) / DEC-104 | 2026-11-11 → 2026-11-11 | m_canfd_tdc, m_canfd_btl, m_canfd_bsp, m_canfd_top | Medium | With m=2 `tdco` doubled and `tdcv` read half: delay 10 read 6, echo flipped at true SSP not detected (OH:4507; RV:635-637) | TDC counted prescaled quanta (`o_min_tq_tick`) → counts tq.min (one `i_clk_can`); port `o_min_tq_tick` removed (OH:4507; RV:660) | `tb_tdc_unit`, TEST-067; **before fix m=2 read 6 and missed the echo** (RV:660) |
| F9 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_stuf | [assessed: protocol violation] | Identifier with four leading zeros sent without stuff bit; BSP co-simulation (OH:1407; RV:663) | Transmit stuffing run did not count the SOF bit (clear and SOF transmit point coincide) → fixed in stuf (RV:663) | `tb_bsp_frame_cosim` 96 frames, TEST-085 (OH:1407; RV:662); old-RTL run = first co-sim run failed |
| F10 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | A receiving node drove its stale identifier and stuff bits on the bus (OH:1407; RV:664) | Pin driven outside transmitter role → only transmitter, ACK, error/overload flags drive the pin (RV:664) | same as F9 |
| F11 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | Receiver skipped the data field of every frame with data (OH:1407) | DLC→DATA decision used the length register one clock before it was written → fixed (RV:665) | same as F9 |
| F12 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | No ISO FD frame could be sent or checked (OH:1407) | FIX state reset the field index, CRC bit index restarted after each fixed stuff bit → fixed (RV:666) | same as F9 |
| F13 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | Extended Classic frame lost its r0 bit (OH:1407) | FDF state looked at current bit instead of latched IDE → fixed (RV:667) | same as F9; example: id 0x17555ACA received with ACK (OH:1407) |

## 6. Phase P3 - Top integration and structural lint, 2026-11-11

**Context.** Rework of the top level and the first structural lint with slang (`empty-output-connection`).

**Root-cause analysis.** All seven defects are *integration wiring*: a BUS-domain register read in the CAN domain without a synchronizer (DEC-110 (1), DEC-114 (2)), IRQ summary bits at the wrong positions, the write-protection block instantiated but bypassed (DEC-114 (1): the CSR took the APB pins directly), the redundant-bus selection not reaching the receiver, and a combinational loop on the safety fault input. The class shows that a hand-written top with several hundred nets needs a structural check (`tools/check_top_equiv.py`, slang warnings as errors, later `cdc_direct.py`) in addition to simulation; the write-protection bypass survived until TBD-054 (P4) at system level.

**Bug table.**

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| DEC-110 (1) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness (CDC)] | "The former direct connection of the unsynchronized BUS register to `u_bsp` was a CDC defect (REQ-CLK-002)"; top review (OH:1411) | `u_bsp.i_cfd_ctrl_init` driven by BUS register → `u_cdc.o_init_can` (OH:1411) | TEST-086 / `tools/check_top_equiv.py`; old-RTL run: none |
| DEC-110 (4) | 2026-11-11 → 2026-11-11 | m_canfd_irq | [assessed: robustness] | TT summary bits at bit 5 and 6 instead of CSR positions 26 (`tt_err`) and 25 (`tt_mark`) (OH:1411) | Wrong bit positions → moved (OH:1411) | regression test `irq_event_map` (OH:1411); old-RTL run: unknown |
| DEC-112 (ttb_miss) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness] | "earlier wiring of `u_tt_miss.i_ttb_miss_set_bus` to `u_txh` was corrected" (OH:1413) | Wired to the local set of `u_txh` → `u_cdc.o_ttb_miss_set_bus` (OH:1413) | unknown |
| DEC-114 (1) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: safety] | Write protection did nothing; slang `empty-output-connection` (OH:1415) | `u_csr.i_apb_*` took the APB pins directly → from `u_wprot.o_apb_*` (OH:1415) | slang log `lint/lint_top_slang_20261111.log` 0/0 (OH:1415). Note: protection still ineffective at system level until TBD-054 |
| DEC-114 (2) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness (CDC)] | Tx handler took CAN-domain Tx result without crossing (OH:1415) | `u_txh.i_tx_result_*` from `u_bsp` → from `u_cdc.o_tx_result_*_bus` (CDC-013) (OH:1415) | slang; unknown test |
| DEC-114 (3) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness] | Redundant bus select did not reach the receiver (OH:1415) | BTL took the primary receive pin → `u_pwr.o_can_rx` (OH:1415) | slang; unknown test |
| DEC-114 (4) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: safety] | `u_safe.i_fault_event_can` driven by its own output (loop) (OH:1415) | Loop → CAN detectors `u_eml.o_saf_fault` (bit 5), `u_tt.o_evt_ram_flt_can` (bit 1), `u_cdc.o_tt_ram_err_cor_can` (bit 0); the two TT mappings are "an assumption" (OH:1415) | slang; later `tb_sys_safev` (OH:1447) |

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

**Common cause.** 4 of the 36 (TDC history, clock-stop `i_bus_idle`, write-protection phase, BSP/EML bus-off pair) passed their unit tests because the unit bench drove the neighbouring signal by hand in a way the real neighbour never does (OH:1419, OH:4585, OH:4586, OH:4568).

**Bug table.**

Dates: DEC-116, 117, 118 and 121, 124 carry no date; they lie between DEC-115 (2026-11-11, OH:1416) and DEC-119/120/122/125 (2026-11-12). Found dates for those rows are therefore "unknown (2026-11-11..12 by row order)".

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| DEC-116 | unknown (11-11..12) → same row | m_canfd_rxh | [assessed: data loss] | No node stored the frame; first run of `tb_sys_smoke` (OH:1417) | No-match action built as `{1'b0, GFC.ANFS}`: code 0 → action 0 (drop) → `f_anf_action` maps 0→FIFO0, 1→FIFO1, 2/3→reject (OH:1417) | `tb_sys_smoke` 22 checks; old RTL failed the first run (OH:1417) |
| DEC-117 | unknown (11-11..12) | m_canfd_rxh | [assessed: data loss] | Every received frame stored twice; `tb_sys_arb` (SYS-C-04..06) (OH:1418) | POP returned to IDLE while buffer still showed valid → `w_rx_frame_take` (valid, ready, no pop pulse running) (OH:1418) | `tb_sys_arb` 360 checks; old RTL failed first run |
| DEC-118 (1) | unknown (11-11..12) | m_canfd_bsp, m_canfd_top | [assessed: protocol violation] | Bit error at every level change with TDC at 5 Mbit/s; `tb_sys_fd5` (OH:1419) | TDC history stored `w_can_tx` (pin register loads one clock later) → new `o_can_tx_nxt` to `i_tx_bit` (OH:1419). Unit TDC test missed it (changes bit in the point clock) | `tb_sys_fd5` 1020 checks; old RTL failed |
| DEC-118 (2) | unknown | m_canfd_bsp | [assessed: protocol violation] | Receiving node's TDC destroyed other nodes' frames with error flag (OH:1419) | `o_tdc_frame_active`/`o_tdc_measure_start` not qualified by transmitter role → require `reg_tx_role` (OH:1419) | as above |
| DEC-118 (3) | unknown | m_canfd_bsp | [assessed: protocol violation] | ESI/DLC checked at primary sample point; fails with late echo (OH:1419) | TDC window only DATA, FIX_PRE, SBC, FIX, CRC → ESI and DLC added (OH:1419) | as above |
| TBD-034 a / DEC-119 | found 11-11..12 → 2026-11-12 (ISO check date, OH:1420) | m_canfd_btl | [assessed: protocol violation] | At 40 ns/direction receivers saw form error after ESI/DLC (OH:4566); BTL traces | Transmitter hard-synchronized on the echo of its own FDF→res edge (`i_hs_edl`) → skip for transmitter of dominant res (`w_hs_own`), limited to edge in SEG_1 per ISO 7.3.5.1 b) (OH:1420) | `tb_sys_fd5` at 40/60/80 ns (OH:1420); old RTL failed at 40 ns |
| TBD-034 b / DEC-119 | same | m_canfd_bsp | [assessed: protocol violation] | Stuff error in transmitter's own receive path (OH:1420) | Destuffing/CRC used late echo at primary SP → own transmitted bit while TDC active (`w_tx_own_bit`) (OH:1420) | as above |
| TBD-034 c / DEC-119 | same | m_canfd_bsp | [assessed: protocol violation] | Bit error on CRC delimiter (OH:1420) | CRC delimiter outside TDC window → `ENUM_ST_CRC_DEL` added to `o_tdc_frame_active` (OH:1420) | as above |
| TBD-035 / DEC-120 | 2026-11-12 → 2026-11-12 | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: protocol violation] | ACK edge not a sync edge for TDC transmitter: 4 of 7 frames of N0 at 80 ns (OH:4567) | Delimiter sample read dominant from late echo → `o_prev_sample_rec` / `i_prev_sample_rec`, `reg_sample_q <= w_rx_sync \|\| i_prev_sample_rec` (OH:1421) | `tb_sys_fd5`; trace after fix: ACK edge sync in all frames (OH:1421) |
| TBD-036 = R4 / DEC-122 | R4 2026-11-09; TBD 11-11..12 → 2026-11-12 | m_canfd_bsp | [assessed: protocol violation] | Bus-off recovery never ends: `sts.bo` 1, TEC 256 after 6 ms (OH:4568); `tb_sys_boff` SYS-C-13 | `idle11` only in INTEG, INTEG returns to BUS_OFF → `w_bo_recover`, idle11 in BUS_OFF, `reg_idle_count` cleared (OH:1423) | `tb_sys_boff` 57 checks; recovery 2873 us (OH:1423); old RTL failed SYS-C-13 (OH:1422) |
| TBD-037 / DEC-122 | 11-11..12 → 2026-11-12 | m_canfd_bsp | [assessed: protocol violation] | REC 0→1 instead of 0 after CRC-field damage (OH:4569); `tb_sys_err` SYS-C-09 | `w_crc_rx_mismatch` set `reg_evt_rx_err` on its own, double count → count when CRC error starts the flag, only if no other error (OH:1423) | `tb_sys_err` 170 checks |
| TBD-038 / DEC-125 | ≤2026-11-12 (DEC-124) → 2026-11-12 | m_canfd_bsp | [assessed: protocol violation] | Internal loopback frame appeared on the bus, stored by N1/N2 (OH:4570); `tb_sys_mode` | `lbk_int` only used for receive source → `o_can_tx = reg_tx_bit_sent \|\| i_cfd_ctrl_lbk_int` (OH:1426) | `tb_sys_mode`; later `tb_sys_lbkfd(5)` (OH:1446) |
| TBD-039 / DEC-126 | ≤2026-11-12 → 2026-11-13 | m_canfd_bsp, m_canfd_eml, m_canfd_top | [assessed: protocol violation] | Restricted operation: no ACK, REC 0→81, normal error path (OH:4571) | ACK branch blocked for `rest`; EML had no mode input; errors went to ERR_FLAG → C1 ACK allowed, C2 `i_cfd_ctrl_rest` freezes TEC/REC, C3 protocol exception to INTEG, `reg_rest_pxe` (OH:1427) | `tb_sys_mode` 168 checks, 3 errors before (OH:1426) |
| TBD-040 / DEC-125 | ≤2026-11-12 → 2026-11-12 | m_canfd_txh | [assessed: robustness] | TXH stuck in EVT_W1_WAIT, node never sends again (OH:4572) | `o_tx_ram_req` only in one-clock `*_REQ` states, arbiter keeps no request → request held in `*_WAIT` until ack (OH:1426) | `tb_sys_mode` |
| TBD-041 / DEC-128 | 2026-11-13 → 2026-11-13 | m_canfd_bsp | [assessed: protocol violation] | 400 ns pulse in first intermission bit moved sample point 1275 ns; no reactive overload (OH:4573) | `o_hard_sync_en` in whole INTERM → only when `reg_interm_count` != 0 (OH:1429) | `tb_sys_ovl` 188; **case fails on the RTL before (N2 fell once) and passes after** (OH:1429) |
| TBD-042 / DEC-127 | 2026-11-13 → 2026-11-13 | m_canfd_bsp | [assessed: data loss] | Frame sent twice after overload (OH:4574); older defect (present before DEC-125/126) | Stale error result at end of every delimiter while `reg_tx_role` set → `reg_tx_fail_pending`, `w_tx_fail_result` (OH:1428) | `tb_sys_ovl` 156; final test not rerun on old RTL, earlier reproducer showed 2 frames (OH:1428) |
| DEC-129 a | 2026-11-13 → 2026-11-13 | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: protocol violation] | Integration finished after fewer than 11 recessive bits after a glitch (OH:1430) | Third reset condition of ISO 6.6.7.5 missing → `o_sync_edge` / `i_sync_edge` clears `reg_idle_count` in INTEG and `w_bo_recover` (OH:1430) | `tb_sys_integ`, `tb_sys_boff` SYS-C-13b; **with the condition switched off: 21.8 us, 2 failing checks; SYS-C-13b 1 failing** (OH:1430) |
| DEC-129 b | 2026-11-13 → 2026-11-13 | m_canfd_bsp | [assessed: protocol violation] | Node left INTEG 1.9 us after INIT release (OH:1430) | `reg_idle_count` counted while INIT held INTEG → held at 0 (OH:1430) | `tb_sys_integ` 21.9 us |
| TBD-043 a / DEC-131 | 2026-11-13 (DEC-130) → 2026-11-14 | m_canfd_bsp | [assessed: protocol violation] | Repeat of FD frame after data-phase error not acknowledged; TEC 15 instead of 7 (OH:4575) | SOF entered CRC only when sampled in IDLE (`w_rx_protected`) → every sampled SOF protected (OH:1432) | `tb_sys_fdrep` 63; **failed with 2 checks before** (OH:1432) |
| TBD-043 b / DEC-131 | same | m_canfd_bsp | [assessed: protocol violation] | SBC counter 2 instead of 1 in the repeat (OH:1432) | CRC, run counter, SBC counter cleared only by `w_tx_start`/`w_rx_sof_pre` → `w_frame_gap` clears via `w_crc_init`, `i_stuf_clear` (OH:1432) | **checked by removal: reproducer fails again** (OH:1432) |
| TBD-044 / DEC-133 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: data loss] | Timestamps constant with reset value of `ts_sel` (OH:4576) | Codes of `ts_sel` swapped → run for 1, external for 2, zero for 0/3 (OH:1434) | `tb_sys_ts`; **15 checks, 8 failing before** (OH:1434) |
| TBD-045 / DEC-133 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: data loss] | Rx element held stamp of the previous frame (OH:4577) | Same-edge register capture → live value in the SOF-sample cycle (OH:1434) | `tb_sys_ts` 22 (as above) |
| TBD-046 / DEC-134 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: data loss] | 16-bit build: Tx event 32 bits (DEAD5678) vs Rx 16 (OH:4578) | Only Rx handler cut the word → ts clears bits 31:16 of the source (OH:1435) | `tb_sys_tsx16` |
| TBD-047 / DEC-135 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: robustness] | `tout` raised at once in continuous mode (OH:4579) | `count <= 1` rule loaded period and event from 0 → load without event at 0 (OH:1436) | `tb_sys_tout` 23/40 |
| TBD-048 = RV-003 / DEC-138 | 2026-11-14 → 2026-11-14 | m_canfd_pwr, m_canfd_bsp | P1 (RV:102) | Sleeping node ACKed and stored frames (OH:4580) | No INIT and engine ignored power state → `o_silent` / `i_pwr_silent` (silent sleep; INIT not set) (OH:1439) | `tb_sys_pwr` 75; 20 of 77 failed before (OH:1438) |
| TBD-049 / DEC-138 | 2026-11-14 | m_canfd_pwr, m_canfd_top | [assessed: robustness] | Sleep entered with Tx request still set (OH:4581) | Refusal used `i_tx_pending` (crossed frame only); `sleep_req` not cleared → `i_tx_req_pending` via `u_canfd_sync_bit_txreq`, `w_sleep_refuse` ends request (OH:1439) | `tb_sys_pwr` |
| TBD-050 / DEC-138 | 2026-11-14 | m_canfd_pwr / top (file not stated per item) | [assessed: robustness] | W1C of `cfd_wksrc` had no effect (OH:4582) | Held level overwrote W1C → write only on level change (`w_wksrc_we_bus`) (OH:1439) | `tb_sys_pwr` |
| TBD-051 / DEC-138 | 2026-11-14 | m_canfd_wake / m_canfd_pwr (not stated per item) | [assessed: robustness] | Bus wake detector active in NORMAL (OH:4583) | Not gated by state → `w_wake_listen` (SLEEP_PEND, SLEEP) (OH:1439) | `tb_sys_pwr` |
| TBD-052 / DEC-138 | 2026-11-14 | m_canfd_wake | [assessed: robustness] | 3 us glitch woke node with `wup_len` 20 (OH:4584) | Unit 1 CAN clock (assumption of DEC-113) → `wup_len` x 8 (OH:1439) | `tb_wake_faddr`, `tb_sys_pwr` |
| TBD-053 / DEC-138 | 2026-11-14 | m_canfd_pwr | [assessed: robustness] | Clock-stop acknowledges never rose (OH:4585) | Needed `i_bus_idle` which is 0 whenever INIT is 1 → `i_clk_stop_req && i_init && !i_frame_active` (OH:1439) | `tb_sys_pwr`; unit tests had driven `i_bus_idle` by hand (OH:4585) |
| TBD-054 / DEC-138 | 2026-11-14 | m_canfd_wprot | [assessed: safety] | No write protection reached registers at system level (OH:4586) | Filter only in access phase; CSR captures in setup phase → both phases (`w_apb_wr_access`) (OH:1439) | `tb_wprot_init_hold` (both phases), `tb_sys_prot` |
| TBD-055 / DEC-138 | 2026-11-14 | m_canfd_pwr | [assessed: robustness] | RESTART lasted forever without `trcv_on`/`trcv_auto` (OH:4587) | Delay counted only with transceiver control → delay taken as done (OH:1439) | `tb_sys_pwr` |
| TBD-056 / DEC-141 | 2026-11-14 | m_canfd_txh, m_canfd_irq, m_canfd_top | [assessed: robustness] | Soft reset left Tx request, done and raw IRQ flags (OH:4588) | Clear-pending registers and raw flags not cleared → reset sets clear-pending bits, `reg_srst_clear`, `i_srst_busy_bus`, `reg_srst_pend`, mask `LPARA_SRST_RAW_MASK` 0x00A0FFFF (OH:1442) | `tb_sys_srst` 11; 4 failing before (OH:1441) |
| TBD-057 / DEC-141 | 2026-11-14 | m_canfd_safe | [assessed: safety] | `lk_viol` never set; flags 4..8 shifted (OH:4589) | Build bits expanded with a shift → order RAM,RAM,WDT,REG,CLK,CNT,FSM,E2E,LOCK,... (OH:1442) | `tb_sys_lock`, `tb_sys_saf_a/b/c`; **build _a fails with the old `m_canfd_safe`** (OH:1445) |
| TBD-058 / DEC-141 | 2026-11-14 | m_canfd_wprot | [assessed: safety] | Unlock needed two writes; key stayed valid (OH:4590) | Decided with stored key → key in same write data, zero key stored when `lock_en` set (OH:1442) | `tb_sys_lock` 116 |
| TBD-059 / DEC-142 | 2026-11-14 | m_canfd_wprot | [assessed: robustness] | Seven runtime registers protected (bo_cnt recovery flow would fail) (OH:4591; OH:1443) | Protected list wrong → seven registers removed (OH:1443) | `tb_sys_prot` 111/112 |

## 8. Phase P5 - TT-CAN bring-up, 2026-11-16..18 (DEC-151..161)

**Context.** Bring-up of the time-triggered (TTCAN level 1) function with the system tests SYS-C-21 to SYS-C-29.

**Root-cause analysis.**
- *Schedule bookkeeping* (TBD-061, TBD-066, TBD-069): false `cfe` because the trigger index wrapped at once; false `txu` because the count check ran on a partly loaded matrix; `ttr_miss` set every cycle because the receive event (crossed from the BUS domain) arrived after the one clock in which it was sampled - a CDC latency not taken into account.
- *Permission chain* (TBD-062 = RV-001, TBD-063, TBD-064, TBD-065): the TT transmit permission was not connected at all; once connected, the reference message could not start; ordinary buffers were sent outside the schedule; a periodic buffer was sent once only.
- *Gap control* (TBD-068, DEC-156 (4), TBD-070): the gap started at once instead of at the next reference; the next-is-gap bit was taken from the pin level instead of the bit actually sent; a pulse command was read as a level.
- *INIT during transmission* (TBD-072): the pin stayed dominant and blocked the bus because the sent-bit register was only updated at a transmit point and INIT has none (E3: fails without the fix).

**Bug table.**

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| TBD-061 / DEC-151 | 2026-11-16 → 2026-11-16 | m_canfd_tt | [assessed: robustness] | False `cfe` (severity 3) every basic cycle; first TT system test (OH:4593) | Index wrapped to first element at once → `reg_list_done` (OH:4593) | `tb_sys_tt` SYS-C-21, TEST-106 |
| TBD-062 = RV-001 / DEC-151 | 2026-11-16 (RV-001 also in review of 2026-11-14) → 2026-11-16 | m_canfd_top | P1 (RV:100) | Tx_Enable window never gated a start (OH:4594) | `u_tt.o_tx_permit_can` unconnected → `w_bsp_tx_permit` = power AND TT (OH:4594); later AND pause-ok (OH:1472) | `tb_sys_tt` |
| TBD-063 / DEC-151 | 2026-11-16 | m_canfd_tt | [assessed: robustness] | Reference message could not start once permission connected (OH:4595) | Permission closed outside window → high at Tx_Ref_Trigger, `reg_ref_hold` (OH:4595) | `tb_sys_tt` |
| TBD-064 / DEC-151 | 2026-11-16 | m_canfd_txh | [assessed: protocol violation] | Requested buffers sent outside schedule, blocked reference (`txu`) (OH:4596) | Ordinary candidate active in TT mode → off with `i_tt_mode_act_bus` (OH:4596) | `tb_sys_tt` |
| TBD-065 / DEC-151 | 2026-11-16 | m_canfd_txh | [assessed: data loss] | Periodic buffer sent once, then `ttb_miss` (OH:4597) | Request cleared, reload needed request → periodic counts as requested, not cleared (OH:4597) | `tb_sys_tt` |
| TBD-066 / DEC-151 | 2026-11-16 | m_canfd_tt | [assessed: robustness] | False `txu` at every start-up (OH:4598) | Count check ran in partial matrix → `reg_matrix_ok` (OH:4598) | `tb_sys_tt` |
| TBD-068 / DEC-156 | 2026-11-16 (DEC-154) → 2026-11-17 | m_canfd_tt | [assessed: protocol violation (product TT profile)] | Gap started at once; message 0x100 of current and next cycle missing (OH:4600) | `reg_gap_active` set immediately → `reg_gap_pending`, gap at Tx_Ref_Trigger / Watch trigger, `reg_gap_end_req` (OH:1457) | `tb_sys_ttg` SYS-C-24, TEST-109 |
| DEC-156 (4) | 2026-11-17 → 2026-11-17 | m_canfd_tt | [assessed: robustness] | Rising pin between build and result started a gap the slaves were not told about; `wtr` on slaves (OH:1457) | NiG taken from pin level at result time → `reg_ref_nig_tx` (bit actually sent) (OH:1457) | `tb_sys_ttg` |
| TBD-069 / DEC-155 | 2026-11-17 → 2026-11-17 | m_canfd_tt | [assessed: robustness] | `cfd_ttr_miss0` set for every buffer every cycle (OH:4601) | `reg_rx_seen` sampled only in frame-valid clock; event arrives later from BUS → collected every clock (OH:4601) | `tb_sys_ttr` SYS-C-25, TEST-110 |
| TBD-070 / DEC-158 | 2026-11-17 → 2026-11-17 | m_canfd_tt | [assessed: robustness] | `nig` command lost, no gap (OH:4602) | Pulse command read as level → `reg_nig_req` (OH:1459) | `tb_sys_ttn` SYS-C-26, TEST-112 |
| TBD-072 / DEC-161 | 2026-11-18 → 2026-11-18 | m_canfd_bsp | [assessed: protocol violation] | INIT during transmission left pin dominant, bus blocked (OH:1462) | `reg_tx_bit_sent` updated only at `i_tx_point`, none in INIT → forced recessive in INIT / CDC not ready (OH:1462) | `tb_sys_initx` SYS-C-29, TEST-115; **fails without the fix** (OH:1462) |

## 9. Phase P6 - Safety mechanisms, 2026-11-18 (OPEN DEC-163)

**Context.** Safety mechanisms SM-03 to SM-16 were added on request (TBD-060, OPEN DEC-163 to DEC-170); these are features, not bugs (Appendix A). One existing defect surfaced while wiring SM-14: the DMA request level input was tied to a parameter bit, so requests never rose (HS = 0) or rose with an empty FIFO (HS = 1) (TBD-073). No DMA test existed before.

**Bug table.**

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| TBD-073 / OPEN DEC-163 | 2026-11-18 → 2026-11-18 | m_canfd_top, m_canfd_dma | [assessed: robustness] | DMA requests never rose (HS 0), or rose with empty FIFO (HS 1); SYS-C-30 (OH:4605) | `i_level` tied to `PARA_CANFD_DMA_HS[0]` → real service conditions (OH:4605) | `tb_sys_dma` TEST-116; no DMA test existed before (OH:4605) |

## 10. Phase P7 - Integration review closure, 2026-12-01 (DEC-171; review dated 2026-11-14, leaf items of 2026-11-09)

**Context.** Closure (2026-12-01, DEC-171) of the integration review of 2026-11-14 (RV-001 to RV-011) and of the leaf items R6, R9, R10 of 2026-11-09.

**Root-cause analysis.** Six of the eleven are *clock-domain assumptions in the power and safety paths*: a wake request that needed the BUS clock it was supposed to restart (RV-002); a clock-stop acknowledge given while the BUS-domain store was still busy (RV-011); a CAN-domain permission read directly by the BUS-domain handler (RV-010, missing synchronizer); a CAN-domain safety stop that depended on the BUS clock (RV-005, fixed by a local retained stop that drives the pin recessive 2 CAN clocks after the event). The others: sleep could strand pending Tx work (RV-004), handler address errors did not set `ram_flt` (RV-008), IRQ injection not gated by its build parameter (RV-009), the CC CRC error flag one bit late (R6 = F-3: 6075 ns instead of 4075 ns from the ACK slot), TDC enabled with prescaler > 2 (R10), the EML counter mirror sharing next-state logic with the main counter (R9: a common-cause fault defeats the mirror), and a CSR field `tx_pause` without a consumer.

**Evidence.** E3 for cases A, B, C2, E, F, G and H of TEST-125: run against builds with each fix undone, they failed (OH:1472, RV:763).

**Bug table.**

Found dates: RV items 2026-11-14 (RV:39); R6, R9, R10 2026-11-09 (RV:421, 431, 432). Old-RTL evidence for this phase: "the new test was also run against builds with the fixes undone: ... cases A, B, E, F, G and H failed (10 checks; case G printed the old 6075 ns); with the late refusal undone the four checks of case C2 failed" (OH:1472; RV:763).

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| RV-002 | 2026-11-14 → 2026-12-01 | m_canfd_top | P1 | External wake request needed running BUS clock (RV:124-130) | `o_wake_req` from BUS-clocked synchronizer → CAN-domain `w_wake_req`; BUS copy for IRQ (OH:1472) | TEST-125 A; failed with fix undone |
| RV-004 | 2026-11-14 → 2026-12-01 | m_canfd_pwr, m_canfd_top | P1 | Sleep could strand pending Tx work (RV:148-154) | `i_tx_pending` only frame-valid → request bits crossed (`w_txreq_pend_can`) + late refusal in sleep entry (OH:1472) | TEST-125 C/C2 (12 offsets); C2 failed with late refusal undone |
| RV-005 | 2026-11-14 → 2026-12-01 | m_canfd_top, m_canfd_safe | P1 | CAN-domain safety stop could not meet one-edge bound; `o_init_set_can` unconnected (RV:160-166) | → local retained stop `reg_local_stop`, `w_init_eff_can`; pin recessive 2 CAN clocks after event (OH:1472; RV:750) | TEST-127 `tb_sys_rvstop`; undo run: not listed |
| RV-008 | 2026-11-14 → 2026-12-01 | m_canfd_top | P1 | Handler address rejections did not set `ram_flt` (RV:196-202) | Only MRAM event fed bit 21 → `w_ram_fault_cause` OR (OH:1472) | TEST-125 E; failed with fix undone |
| RV-009 | 2026-11-14 → 2026-12-01 | m_canfd_irq, m_canfd_top | P2 | Injection worked with `PARA_CANFD_IRQ_INJ_EN`=0 (RV:208-214) | No build gate in irq → parameter gates the three banks (OH:1472) | TEST-126 both builds; undo run: not listed |
| RV-010 | 2026-11-14 → 2026-12-01 | m_canfd_top | P1 | CAN-domain permission read directly by BUS-domain TXH (RV:220-226) | Missing synchronizer → `u_canfd_sync_bit_txperm` (CDC-018) (OH:1472) | Structural scan `lint/structural_checks_20261201.md` (RV:765); TEST-125 |
| RV-011 | 2026-11-14 → 2026-12-01 | m_canfd_top, m_canfd_pwr | P1 | Clock-stop ack while BUS store still active (RV:232-238) | Ack from CAN conditions only → BUS register AND `w_bus_quiet` (OH:1472) | TEST-125 B; failed with fix undone |
| R6 = F-3 (BK) | 2026-11-09 (suspected) → 2026-12-01 (OPEN DEC-171) and 2026-11-30 (BK DEC-163) | m_canfd_bsp | [assessed: protocol violation] | Classic CRC error flag one bit late: 6075 ns instead of 4000 ns from ACK slot (RV:759) | Transition at first EOF sample → at ACK delimiter sample (OH:1472); merged form `w_crc_flag_start` from BK incl. F-10 (MA:32) | TEST-125 G; **printed old 6075 ns with fix undone**; BK `tb_bsp_iso_rx` "RX cc_crc_active" before/after (BR:79) |
| R10 | 2026-11-09 → 2026-12-01 | m_canfd_top | [assessed: protocol violation] | TDC used with m > 2 (RV:432) | No m qualification → `w_tdc_ena_eff` (OH:1472) | TEST-125 H; failed with fix undone |
| R9 | 2026-11-09 → 2026-12-01 | m_canfd_eml | [assessed: safety] | Counter mirror shared next-state logic; FMEDA assumed 99 % (RV:431) | → mirror has own next-state copy; no FMEDA credit claimed (OH:1472) | `tb_sys_safev`, `err`, `boff`, `dcls` pass; undo run: none |
| tx_pause | 2026-11-14 → 2026-12-01 | m_canfd_txpause (new), m_canfd_top | [assessed: robustness] | CSR field `tx_pause` had no consumer (RV:254) | → `m_canfd_txpause`, CDC-019, REQ-FUNC-021 (OH:1472) | TEST-125 F (+4000 ns); failed with fix undone |

## 11. Phase P8 - ISO review of the BSP in BK, 2026-11-30 → 2026-12-01 (BK DEC-163)

**Context.** ISO review of the frame engine in the BK copy against ISO 11898-1:2024, with a three-node probe `tb_sys_susp`, the unit bench `tb_bsp_iso_rx` and the random BSP campaign `tb_bsp_rand` (924 cases). Every fix needed a test that fails on the RTL before and passes after (BR:73).

**Root-cause analysis.**
- *Suspend transmission and SOF in suspend* (S-1, F-1): an error-passive transmitter left only 16.04 bit times between frames instead of 19, and an SOF of another node during the suspend time was not accepted - a passive node could start inside another node's frame. Equal DUT nodes in the same state agree with each other, so DUT-to-DUT tests could not see it.
- *Passive flags* (F-9, F-10): the flag type was not latched at its start, so a node that became passive sent an active CRC-error flag; the passive flag ended after six bit times instead of six equal bits.
- *Field qualifiers* (F-4: RRS of FD frames treated as RTR, length 0; F-6: recessive FDF read dominant gave a bit error instead of an arbitration loss; F-5: no bit error for "dominant sent, recessive read" in the arbitration field).
- *Monitoring gaps* (F-11: res read recessive treated as a protocol exception by the transmitter, endless repetition; F-12: transmitter SOF not monitored; F-13: stuff bit after the last CRC bit gave a form error).
- *Fix that created a bug* (F-14 then F-15): abandoning a frame on INIT (F-14) left the buffer without a result; `tb_sys_boff` failed with 5 errors the next day and F-15 issued an error result.

**Bug table.**

Source: BH:5798, BR:20-52 (findings), BR:75-92 (fix status). Commits 2f39b2e and e11747e, 2026-12-01 (GB; MA:23). All fixes in `m_canfd_bsp.sv` (BR:73). Evidence rule of BR: "test that fails on the RTL before the fix and passes after" (BR:73). Merged into OPEN by bb84fff 2026-12-03 (GO).

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| S-1 | 2026-11-30 → 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Passive transmitter gap 16.04 bit instead of 19 (BR:20-29); measured with `tb_sys_susp` | Last EOF bit → SUSP directly → EOF → INTERM → SUSP (BR:30, BR:77) | `tb_bsp_iso_rx` "SUSP gap" 5 bit before, 8 after; `tb_sys_susp` 16.04 → 19.04 (BR:77) |
| F-1 (BK) | 2026-11-30 → 2026-11-30 | m_canfd_bsp | high if confirmed (BR:36) | SOF not accepted in SUSP; passive node could start inside another frame (BR:34) | `w_rx_sof_start` only IDLE/INTERM → SOF accepted in SUSP (BR:78) | `tb_bsp_iso_rx` "SUSP sof": own SOF inside other frame before (BR:78) |
| F-10 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Passive node sent an active CRC-error flag (BH:5798) | Flag type not latched at start → latched (BR:80) | `tb_bsp_iso_rx` "RX cc_crc_passive": dominant before, none after (BR:80) |
| F-4 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | FD frame with recessive RRS received with length 0 (BR:42) | `w_rx_len_calc = reg_rx_rtr ? 0 : ...` no FD qualifier → qualified (BR:42, BR:81) | `tb_bsp_iso_rx` "RX fd_rrs_recessive" (BR:81) |
| F-5 (BK) | 2026-11-30 | m_canfd_bsp | Low to medium (BR:44) | No bit error for dominant sent / recessive read in arbitration field (BR:44) | `w_tx_bit_err` excluded whole `w_arb_field` → bit errors detected (BR:82) | `tb_bsp_iso_rx` "TX dombit" (BR:82) |
| F-6 (BK) | 2026-11-30 | m_canfd_bsp | not an ISO violation; contradicts HDS SYS-F-05 (BR:46) | Recessive FDF read dominant gave bit error and retries (BR:46) | → arbitration lost (BR:83) | `tb_bsp_iso_rx` "TX fdf" (BR:83) |
| F-9 (BK) | 2026-11-30 | m_canfd_bsp | Low (BR:52) | Passive flag ended after six bit times; possible REC +8 (BR:52) | → six equal bits (BR:84) | `tb_bsp_iso_rx` passive flag case (BR:84) |
| F-11 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Transmitter repeated frame forever (BH:5798) | res read recessive treated as protocol exception by transmitter → bit error (BR:85) | `tb_bsp_rand` case t27 (BR:85) |
| F-12 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Transmitter SOF bit not monitored (BH:5798) | → monitored (BR:86) | `tb_bsp_rand` flip at bit 0 (BR:86) |
| F-13 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Stuff bit after last CRC bit gave form error at receiver (BH:5798) | Stuffer inactive in CRC delimiter state → discarded (BR:87) | `tb_bsp_rand` case r129 (BR:87) |
| F-14 (BK) | 2026-11-30 | m_canfd_bsp | [assessed: protocol violation] | Rest of frame sent after INIT release (BH:5798) | → INIT / CDC-not-ready abandons the frame, re-integration (BR:88) | `tb_bsp_rand` stress (BR:88) |
| F-15 (BK) | 2026-12-01 → 2026-12-01 | m_canfd_bsp (TXH offers again) | [assessed: robustness] | Introduced by F-14: abandoned frame had no result, buffer never completed; `tb_sys_boff` 5 errors (BH:5798) | → `w_init_abandon` issues error result, no counter change (BH:5798) | `tb_sys_boff` 60/60 after, 5 errors before (BR:89) |

## 12. Phase P9 - F-16 from random system seeds (BK), 2026-12-01 → commit 2026-12-02

**Context.** Constrained-random system runs `tb_sys_rand_big` (8 seeds x 100 iterations) in the BK copy.

**Root-cause analysis (F-16).** An error detected in the FD data phase kept the data-phase bit timing for the error flag. ISO 11898-1:2024 6.6.21.3.1 requires the switch back to the nominal bit rate at the error. With the short data-phase bit, the error flag of one node could fall inside the transmitter's ACK slot, the transmitter saw a dominant ACK and the frame was lost although an error had been signalled - silent data loss. It needed a specific error position (seed 5, iteration 85). Fix: the frame engine raises `o_rate_err_nom` and the bit-timing logic switches to nominal timing (`i_rate_err_nom`). Guard: `tb_sys_fderr` (SYS-F-ERR, 404 checks), which fails on the old RTL (E2). The disappearance of a seed-2 hang after this fix is recorded as an inference, not as a proven same cause (BR:104).

**Bug table.**

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| F-16 (BK) / BK DEC-164 | 2026-12-01 → 2026-12-01 (commit 337aa8c 2026-12-02) | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: data loss] | Error flag sent at data bit rate fell in transmitter's ACK slot; frame lost; `tb_sys_rand_big` seed 5 iteration 85 (BR:90) | No return to nominal timing → `o_rate_err_nom` → `i_rate_err_nom` (BH:5799) | `tb_sys_fderr` SYS-F-ERR 404 checks, **fails on old RTL** (BH:5799); seeds 1-8 pass; seed-2 hang attribution "an inference" (BR:104) |

## 13. Phase P10 - F-7, F-8, ELAB-395, dom_stk (BK), 2026-12-02 (commit 337aa8c)

**Context.** Designer decisions per ISO on two review findings (F-7, F-8), a Design Compiler elaboration report (ELAB-395) and a new rule check for registers that are only ever set (R-100).

**Root-cause analysis.**
- *F-7*: the ESI bit of the Tx element was ignored (the node always sent its own error state); a gateway could not forward ESI.
- *F-8*: a dominant bit in delimiter bits 2 to 7 was not a form error - the replacement of the 2026-11-09 choice R3 (E3: the mutant without F-8 fails cases A and B of `tb_sys_delerr`).
- *ELAB-395*: done pulses of the TT external synchronization (`reg_ecs_clear`, `reg_sgt_clear`) were set-only registers - stuck at 1 when the feature was built and a latch when it was not; registers in TXH, TS and PN had no load path in some builds. The new `dead_reg_check.py` went from 106 findings to 0 over 35 configurations (E3: unit `tt_extsync` fails on the old RTL).
- *dom_stk*: a status flag that was never cleared, found by the set-only rule (E3: mutant fails case D).

**Bug table.**

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| F-7 (BK) / BK DEC-165 | 2026-11-30 (BR:48, kept open by decision) → 2026-12-02 | m_canfd_bsp | Low (BR:48) | ESI bit of Tx element ignored (gateway could not forward ESI) (BH:5800) | → `reg_tx_esi` latched at acceptance (BH:5800) | `tb_sys_esi` SYS-F-ESI 159 (note-rel:34); old-RTL run: unknown |
| F-8 (BK) / BK DEC-166 | 2026-11-30 (BR:50) → 2026-12-02 | m_canfd_bsp | [assessed: protocol violation] | Dominant bit in delimiter bits 2..7 not a form error (BH:5801) | Replaces R3 choice → form error, TEC +8 (BH:5801) | `tb_sys_delerr` A/B/C; **mutant without F-8 fails A/B** (note-rel:32) |
| ELAB-395 / BK DEC-167 | 2026-12-02 → 2026-12-02 | m_canfd_tt, m_canfd_txh, m_canfd_ts, m_canfd_pn | [assessed: robustness] | Latch without `TT_EXTSYNC_EN`; with it ECS/SGT done stuck at 1; registers without load path in other builds (BH:5802) | `reg_ecs_clear`/`reg_sgt_clear` set-only → one-clock pulses; load paths in every build (BH:5802) | unit `tt_extsync` **fails on old RTL** (9 done pulses); `dead_reg_check.py` 106 → 0 findings over 35 configurations (BH:5802) |
| dom_stk / BK DEC-168 | 2026-12-02 → 2026-12-02 | m_canfd_bsp | [assessed: cosmetic] | `dom_stk` never cleared; found by new set-only register rule check (BH:5803) | Only set → clears at first recessive sample (BH:5803) | `tb_sys_delerr` case D; **mutant without the clear fails D** (note-rel:32) |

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

**Bug table.**

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| TBD-076 / DEC-173 | 2026-12-03 → 2026-12-03 | m_canfd_bsp, m_canfd_stuf | [assessed: protocol violation] | Pending frame did not join the next arbitration when another node's SOF came first (cases A and B); priority inversion; N0 lost all 4 rounds of B8 (OH:4608); found by reference node of DEC-172 | Readiness only in IDLE/INTEG (`w_tx_frame_ready_common`), `w_tx_start` only in IDLE with `i_tx_point`, hard sync gives no tx point, `w_rx_sof_start` cleared `reg_tx_role` (OH:4608) → `w_tx_frame_ready_base`, `w_tx_join`, `i_tx_seed_sof` (OH:1474) | TEST-128 `tb_sys_bfm`/`bfm5`; **B3 and B8 failed before the change** (OH:1474); 18 other failing builds fail identically pre/post (TC) |

## 16. Cross-phase root-cause analysis

| Root-cause class | Bugs (examples) | Why it escaped earlier checks | Prevention now in place |
|---|---|---|---|
| ISO rule implemented for one role or one case only | R7 / TBD-076, R3 / F-8, F-1, F-5, F-12, S-1 | Equal DUTs share the same misreading; the reviewer's reading was not tested against a second implementation | Reference node and passive monitor written from the standard (DEC-172); ISO review with a fail-before/pass-after rule |
| One-clock-early or one-clock-late register use in the single frame sequencer | F8, F11, F12 (11-11), TBD-045, TBD-069 | Unit benches with ideal timing; the effect is a skipped field or a stale value | Co-simulation against the frame model on every regression (`bsp_frame_tx/rx`, `bsp_rand`) |
| Transmitter echo delay not used everywhere the sent and sampled bits are compared | DEC-118 (1)-(3), TBD-034 a-c, TBD-035 | No loop delay in unit benches and in DUT-to-DUT tests at 0 ns | `tb_sys_fd5` with 40/60/80 ns, `tb_sys_bfm5` with per-port delay |
| Clock-domain assumption (a path that needs the clock it controls, or reads another domain directly) | DEC-110 (1), DEC-114 (2), RV-002, RV-005, RV-010, RV-011 | Single-clock unit benches; system clocks always running | `cdc_direct.py` (0 direct crossings), CDC table of the HDS, tests with the BUS clock stopped (TEST-125, TEST-127) |
| Integration wiring (unconnected, bypassed or wrongly mapped ports) | DEC-114 (1)(3)(4), DEC-112, TBD-062, TBD-073, RV-008, RV-009 | Each block passes its own test; the top was hand written | slang with warnings as errors, `check_top_equiv.py`, `tools/make_dcls.py` regenerated from the ports |
| Pulse / level mismatch and set-only registers | TBD-040, TBD-070, ELAB-395, dom_stk | No rule for registers without a clear path | R-100 set-only check in `vlsit_rtl_check.py`, `dead_reg_check.py` over 35 configurations |
| Unit bench drove a neighbour signal by hand | DEC-118 (1), TBD-053, TBD-054, TBD-036 | The hand-driven value is one the real neighbour never produces | System tests for every interface; test headers list what is not checked |
| Fix that introduced or left a defect | F-14 -> F-15, R3 -> F-8, R7 -> TBD-076, DEC-164 parity draft | The fix was verified against its own finding only | Full regression after every fix; before/after comparison of the failing builds (TC) |

## 17. Quality of the evidence

| Evidence level (section 2.3) | Bugs | Share | Bug IDs |
|---|---|---|---|
| E3 - mutation / fix undone | 15 | 15 % | F4(11-11), DEC-129a, TBD-043b, TBD-057, TBD-072, RV-002, RV-004, RV-008, RV-011, R6(=F-3 BK), R10, tx_pause, F-8(BK), ELAB-395, dom_stk |
| E2 - before / after measurement | 18 | 18 % | F1(11-11), F5(11-11), TBD-041, TBD-044, S-1, F-1(BK), F-10(BK), F-4(BK), F-5(BK), F-6(BK), F-9(BK), F-11(BK), F-12(BK), F-13(BK), F-14(BK), F-15(BK), F-16(BK), TBD-076 |
| E1 - first-run failure only | 54 | 53 % | F3(11-11), F8(11-11), F9(11-11), F10(11-11), F11(11-11), F12(11-11), F13(11-11), DEC-116, DEC-117, DEC-118(1), DEC-118(2), DEC-118(3), TBD-034a, TBD-034b, TBD-034c, TBD-035, TBD-036(R4), TBD-037, TBD-038, TBD-039, TBD-040, TBD-042, DEC-129b, TBD-043a, TBD-045, TBD-046, TBD-047, TBD-048(RV-003), TBD-049, TBD-050, TBD-051, TBD-052, TBD-053, TBD-054, TBD-055, TBD-056, TBD-058, TBD-059, TBD-061, TBD-062(RV-001), TBD-063, TBD-064, TBD-065, TBD-066, TBD-068, DEC-156(4), TBD-069, TBD-070, TBD-073, RV-005, RV-009, RV-010, R9, F-7(BK) |
| E0 - static checks only on the fix day | 14 | 14 % | R1, R2, R3, R5, R7, R8, F2(11-11), DEC-110(1), DEC-110(4), DEC-112(ttb_miss), DEC-114(1), DEC-114(2), DEC-114(3), DEC-114(4) |

The level is assigned from the "Guard; old-RTL evidence" column of the phase tables. All P8 fixes are E2 because the BK review accepted a fix only with a test that fails on the RTL before the fix and passes after (BR:73). TBD-072 is E3 ("fails without the fix", OH:1462).

Two limits apply to all of them:

1. **DUT-to-DUT only before 2026-12-03.** The system results of P4 to P10 show that the DUT interoperates with copies of itself. A defect shared by the transmitter and the receiver of the DUT passes such a test (OH:3608, OH:1473). The bus monitor and the reference node of DEC-172 remove this limit for the tests that have run with them (section 18).
2. **Mutation of the BK fixes in OPEN was not repeated after the merge** (GO). The BK runs (F-8, dom_stk, ELAB-395, F-16, `tb_bsp_iso_rx`) were made in the BK copy.

## 18. Open items at the date of this report

| Item | State | Proposed action |
|---|---|---|
| 18 of 62 system builds fail (2026-12-03 regression with bus monitor and scoreboard) | All 18 fail with the same kinds and numbers of FAIL lines on the RTL before DEC-173 (TC). 14 pass every check of the test itself and fail only on the bus monitor or scoreboard (TT reference messages not modelled by the scoreboard - probable, unchecked; undeclared bus disturbance in `initx`, `rvstop`; frames matching no Tx element in `e2e`, `dcls`, whose tests flip Tx payload bits - probable, unchecked). 4 fail their own checks: `txcd`, `dmad`, `sand`, `ttx0` | Triage each build; see `VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` sections 8.3 and 11 |
| VLSIT_BK fixes (S-1, F-1 to F-16, ELAB-395, dom_stk) have no DEC row in the OPEN HDS | Recorded only in the BK HDS, the BK review and the merge commit | Add DEC rows with a note of the BK number |
| Mutation runs of the BK fixes in the OPEN copy | Not done (GO) | Remove each fix once, run its guarding test |
| Join path of DEC-173 in TT builds and between two DUTs | Not tested | Add a DUT-to-DUT case with different clocks; run B3/B8 with `TT_EN_N=1` |
| Old-RTL evidence for E1/E0 bugs | 68 bugs | Extend the mutation campaign to the highest-risk E1 bugs (frame engine, TDC, error confinement) |

## Appendix A - DEC and TBD rows that are not RTL bug fixes

**OPEN DEC rows.**

- **RTL bug fix (in section 3):** DEC-088, 104, 106, 110 (items 1, 4), 112 (ttb_miss wiring only), 114, 116, 117, 118, 119, 120, 122, 125, 126, 127, 128, 129, 131, 133, 134, 135, 138, 141, 142, 151, 155, 156, 158, 161, 163 (TBD-073 part only), 171, 173.
- **Design decision:** DEC-001-003, 005-007, 009-013, 015, 018, 020, 022, 024-047, 059, 060, 063-065, 068, 069, 071-087, 090-103, 107, 108, 109, 110 (rest), 111, 112 (rest), 113, 160 (backup time master built, closes the feature gap TBD-071); DEC-081 superseded by DEC-104.
- **Spec clarification / deviation:** DEC-004, 008, 014, 021, 023, 048, 061, 062, 089, 105 (bit-time totals relaxed from 80/25 to 641/385 tq; ISO allows the cap, OH:1406; RV:596; review found "5 of 8 cases failed before", RV:661, but the source does not call it a defect), 157 (accepted deviation from ISO 6.6.19), 162 (workbook descriptions).
- **Safety feature:** DEC-016, 049-058, 066, 148, 163 (SM-12/13/14/16), 164 (SM-03/07; a first in-development version of the register parity re-took parities after any write and "accepted a flipped bit as the new reference", fixed before release, OH:1465 — not counted), 165, 166, 167, 168, 169 (synchronizer moved out of the lockstep core; architecture rule, not counted), 170.
- **Verification environment (tests built, no RTL change or defects tracked in TBD rows):** DEC-017, 019, 067, 070, 115, 121, 123, 124, 130, 132, 136, 137, 139, 140, 143, 144, 145, 146, 147, 149, 150, 152, 153, 154, 159, 172. Testbench defects recorded in them: `can_bus.sv` counted the dominant level before reset as a frame (OH:1417); reference node SOF before end of intermission and two B7 test defects (OH:1473); BK `can_bus.sv` frame counter saturated at 255 (BR:102); BK S-2 "was a test artifact" (note-rel:30).

**OPEN TBD rows.** RTL bugs (section 3): TBD-034-059, 061-066, 068, 069, 070, 072, 073, 076. Not RTL bugs: TBD-001-033 (decisions, verification backlog, implementation alignment), TBD-060 (safety mechanisms without detectors; built in DEC-163..168), TBD-067 (Watch-trigger semantics; spec clarification with RTL change in DEC-156 item 5), TBD-071 (backup master not implemented; feature gap, built in DEC-160; RV-006 is its status part), TBD-074 (DCLS cost option), TBD-075 (workbook text).

**Integration gaps recorded but not counted as defects:** DEC-113 "before this step `u_cdc.o_event_bus[18]` had no producer, so the bus-off INIT request of DEC-110 was dead" (OH:1414) — found while the top was still being wired with placeholder nets; RV-007 (detector traceability, = TBD-060).

**BK DEC rows:** BK DEC-163..168 all RTL bug fixes (section 3, P8-P10).

## Appendix B - Sources and citation keys

| Key | File (line numbers refer to this file as read on 2026-12-04) |
|---|---|
| OH | `C:/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/016_CAN_Controller/spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (OPEN copy). DEC-001..104 at lines 4405-4508, DEC-105..173 at lines 1406-1474, TBD rows at lines 4541-4615 |
| RV | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/CAN_Controller_review_2026-11-14.md` (RV-001..011 lines 98-242; Appendix B leaf review 2026-11-09 lines 392-436; Appendix C disposition 2026-11-09 lines 474-521; Appendix E ISO review 2026-11-11 lines 570-667; Appendix G closure 2026-12-01 lines 740-765) |
| MA | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/merge_vlsit_bk_analysis_2026-12-03.md` |
| TC | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/tbd076_pre_fix/regression_compare_20261203.md` |
| PP | `.../VLSIT_OPEN_IP_CORE/016_CAN_Controller/research/review_probe_2026-11-11/m_canfd_btl_sync_stall_fix.patch` |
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

## Appendix C - Chart data and reproduction

The charts are generated from `spec/figures/bug_report/bug_fix_data.csv` (one row per bug: phase, fix date, ID, module, category) by:

```
python verification/env/tools/make_bug_charts.py
```

The script uses the Python standard library only and writes `bug_phase_category.svg`, `bug_cumulative.svg`, `bug_module.svg` and `bug_detection.svg` in `spec/figures/bug_report/`. Fix dates of P8 to P10 are the dates in the BK copy; these fixes reached the OPEN copy on 2026-12-03. Fixes before 2026-11-16 were made at the earlier location `common_rtl/012_CAN_Controller`.

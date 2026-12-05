# Narrative text of VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md (assembled by build_bug_report.py)

HEAD = r"""# VLSIT CAN FD Controller - RTL Bug Report

| Item | Value |
|---|---|
| Document | `spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md` |
| IP | VLSIT CAN FD controller (`VLSIT_OPEN_IP_CORE/016_CAN_Controller`) |
| RTL baseline | Commit `95a5664` (2026-12-04; contains the merge `bb84fff` of the VLSIT_BK protocol fixes and DEC-173) plus the DEC-174 change of `rtl/m_canfd_btl.sv` |
| Period covered | 2026-11-09 (first RTL review) to 2026-12-04 (DEC-174) |
| Date | 2026-12-05 |
| Companion documents | `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (design specification, DEC and TBD tables), `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` (verification environment and test status) |
| Status | Draft for the designer's review. Every fact is taken from a project record and carries a citation key (Appendix B); nothing is re-measured for this report unless stated |

## 1. Executive summary

- **102 distinct RTL bugs** were found and fixed between 2026-11-09 and 2026-12-04, in thirteen phases (P1 to P13). A bug is one root cause that a project record names as an RTL defect and that was changed in RTL; DEC rows that list several independent causes are split (section 2.2).
- **The frame engine dominates:** `m_canfd_bsp` is involved in 50 of the 102 bugs, the top-level integration `m_canfd_top` in 26. 70 of the 102 bugs involve at least one of the two (Figure 3).
- **Most bugs are protocol violations:** 53 violate a rule of ISO 11898-1:2024; 32 are robustness defects (stuck states, lost commands, wrong status); 8 lose or duplicate data; 7 defeat a safety function; 2 are cosmetic (Figure 1).
- **The detection method decided what was found.** The largest single harvest (36 bugs, P4) came from the first multi-node system simulation; the phases driven by code, ISO-text or structural review (P1, P2, P3, P7, P8, P10, each with the simulations that confirmed the fixes) found 51; constrained-random runs and the independent bus monitor found the rare corner cases late (F-16, TBD-076), and the triage of the builds that failed the monitor found TBD-077 (P13) (Figure 4).
- **Every system result before 2026-12-03 was DUT-to-DUT only.** The designer's record states that those pass counts show interoperation of the DUT with copies of itself, not ISO conformance (OH:3611, OH:1473). TBD-076 (P12) is the proof: three equal DUTs cannot show it, and it was found within hours of adding an independent reference node.
- **Evidence that a guarding test fails on the old RTL** (mutation, fix-undo or before/after run) exists for @@E32@@ of the 102 bugs; for @@E1@@ the evidence is that the new test failed on its first run and passes after the fix, and @@E0@@ were fixed after code reading with static checks only (section 16).
- **System regression:** all 59 system builds pass with the current RTL (regression of 2026-12-05 after DEC-176). On 2026-12-04, 18 of the then 62 builds failed; the triage (TR) traced 17 to testbench or test faults and found the RTL defect TBD-077 in `tb_sys_txcd` (fixed by DEC-174); the testbench and test changes of DEC-176 corrected the rest (section 17). The VLSIT_BK fixes merged on 2026-12-03 have no DEC row in the OPEN HDS.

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
"""

PHASE_TABLE_INTRO = r"""
The table summarises the thirteen phases. Section 4 onwards gives, per phase, the context, how the bugs were found, the root-cause analysis and the full bug table.
"""

FIG_MOD = r"""
![Figure 3 - RTL bugs per module](figures/bug_report/bug_module.svg)

*Figure 3 - RTL bugs per module (a bug that spans two modules counts for both).*

![Figure 4 - RTL bugs per detection method](figures/bug_report/bug_detection.svg)

*Figure 4 - RTL bugs per main detection method of the phase.*

**Reading of the timeline.**

1. **Review before simulation (P1, 2026-11-09)** found the defects that are visible in the code: missing DLC cases, wrong counter widths, a loopback path that could never succeed. The fixes were checked by lint only.
2. **The first simulations (P2, P3, 2026-11-11)** found defects that are only visible in time: a sample point that moved by one clock per edge, a frame engine that hung in the first fixed stuff bit, a stuffer that forgot the SOF bit. Co-simulation against the independent Python frame model was the decisive tool.
3. **The three-node system (P4, P5, 2026-11-11 to 11-18)** found 47 integration and protocol defects that no unit bench could show, because the unit benches drove the neighbouring signals by hand (section 15).
4. **Reviews against the standard (P7, P8, 2026-11-30 to 12-01)** found the rules that equal DUT nodes agree on even when the rule is wrong: the suspend-transmission timing, SOF in suspend, passive flags, RRS of FD frames.
5. **Random and independent checking (P9, P12, 2026-12-01 to 12-03)** found two by construction: F-16 needed a rare error position (seed 5, iteration 85), TBD-076 needed a node whose start latency differs from the DUT's.
6. **Triage of the monitor failures (P13, 2026-12-04)** found TBD-077: a build that failed only on the bus monitor hid a bit-timing defect that appears only when a transmitter meets the edge of a faster node in its PHASE_SEG2.
"""

PHASE = {}

PHASE['P1'] = r"""
**Context.** The first leaf review read `m_canfd_bsp` (frame engine) and `m_canfd_eml` (error management) against the HDS and an extract of ISO 11898-1:2024. No simulation existed (RV:408-410).

**How found.** Code reading. Disposition and fix on the same day (DEC-088); evidence E0: rule check and lint only, "No simulation was run" (RV:486, RV:518).

**Root-cause analysis.**
- *Missing cases in decoders* (R2: `f_dlc_len` had no case for Classic DLC 9 to 15) - a decoder written from the FD table only.
- *Counters sized or thresholded by intuition, not by the standard* (R8: a 7-bit REC capped at 127 with error-passive at 127; ISO requires REC up to 255 and passive at 128).
- *Event double counting* (R5: two events raised for one bit error gave TEC +16).
- *A rule implemented for the normal case only* (R1: loopback needs a virtual dominant ACK; R7: SOF in the third intermission bit accepted for the receiver only - the transmitter side of the same rule stayed missing until TBD-076, 24 days later).
- R3 (error delimiter) was fixed with a choice that F-8 (BK, 2026-12-02) later replaced: an example of a fix that met the reviewer's reading but not the standard.
"""

PHASE['P2'] = r"""
**Context.** First unit simulations and a direct reading of ISO 11898-1:2024 (appendix E of the 2026-11-14 review). F1 to F4 and F8 were rated High, F5 and F6 Medium (RV:600, RV:633). F9 to F13 were found by the first co-simulation of the frame engine against the independent Python frame model `verification/models/can_frame_model.py` (96 frames, TEST-085).

**Root-cause analysis.**
- *Counter stall on a no-op event* (F1 (11-11)): in `p_ff_btl_state` the normal tick was the `else` branch of `w_edge_accept`, so an edge in Sync_Seg that needed no correction still froze the time-quantum counter; the sample point drifted by one clock per edge. A unit probe measuring the sample-point position (13, 13, 14, 14 clocks) showed it at once.
- *Off-by-one-clock register use* (F11: DLC to DATA decision used the length register one clock before it was written; F8: the field step depended on a flag that a fixed stuff slot cleared) - the classic hazard of a single sequencer that mixes registered and combinational views of the same field.
- *SOF not part of the stuffing run* (F9): the clear of the stuffer and the transmit point of SOF coincide; the run started after SOF. The same structural point came back in DEC-173 (the joined SOF must seed the run).
- *Pin driven outside the transmitter role* (F10) - a receiver drove stale bits; only the co-simulation with a second, independent decoder could show the collision.
- *Error classification* (F2, F3): an SBC mismatch and a wrong fixed stuff bit raised a stuff error instead of an FCRC/form error - same counters, but different reaction timing.
- *Time base of the TDC* (F5): the TDC counted prescaled quanta, so with prescaler 2 the measured delay was halved and the secondary sample point was wrong.
"""

PHASE['P3'] = r"""
**Context.** Rework of the top level and the first structural lint with slang (`empty-output-connection`).

**Root-cause analysis.** All seven defects are *integration wiring*: a BUS-domain register read in the CAN domain without a synchronizer (DEC-110 (1), DEC-114 (2)), IRQ summary bits at the wrong positions, the write-protection block instantiated but bypassed (DEC-114 (1): the CSR took the APB pins directly), the redundant-bus selection not reaching the receiver, and a combinational loop on the safety fault input. The class shows that a hand-written top with several hundred nets needs a structural check (`tools/check_top_equiv.py`, slang warnings as errors, later `cdc_direct.py`) in addition to simulation; the write-protection bypass survived until TBD-054 (P4) at system level.
"""

PHASE['P4'] = r"""
**Context.** First system simulations with three DUT nodes on a bus model (`tb_sys_smoke`, `arb`, `fd5`, `boff`, `err`, `mode`, `ovl`, `integ`, `fdrep`, `ts`, `pwr`, `srst`, `lock`, `prot`). 36 bugs in four days, the largest phase.

**Root-cause analysis by class.**
- *Receive path / storage* (DEC-116, DEC-117): the no-match action decoded as "drop"; every frame stored twice because the pop returned to IDLE while the buffer still showed valid. Both are handshake defects between `m_canfd_rxh` and the FIFO that a unit bench with an ideal consumer cannot show.
- *Transmitter delay compensation at 5 Mbit/s* (DEC-118 (1)-(3), TBD-034 a-c, TBD-035): seven defects, all of the same nature - with a 40 to 80 ns loop delay the transmitter's own echo arrives after the primary sample point, and every place that compared the sampled bit with the sent bit (TDC history, own-receive destuffing and CRC, CRC delimiter, ESI/DLC window, hard synchronization on the own FDF edge, delimiter sample) had to use the delay-compensated view. The unit TDC test changed the bit in the point clock and missed DEC-118 (1).
- *Error confinement and bus-off* (TBD-036 = R4, TBD-037, DEC-129 a/b, TBD-043 a/b): bus-off recovery never ended (idle-11 counted only in INTEG); REC double count on a CRC error; the third reset condition of integration (ISO 6.6.7.5) missing; the repeat of an FD frame after a data-phase error not protected by CRC because only an SOF sampled in IDLE entered the CRC.
- *Modes* (TBD-038, TBD-039, TBD-040): an internal-loopback frame appeared on the bus; restricted operation sent no ACK and counted errors; the TXH request was a one-clock pulse that the RAM arbiter did not keep.
- *Overload and intermission* (TBD-041, TBD-042): hard synchronization allowed in the first intermission bit (ISO forbids it); a stale error result made the transmitter send a frame twice after an overload - data duplication.
- *Timestamp* (TBD-044 to TBD-047): swapped codes of `ts_sel`, a same-edge capture that stored the stamp of the previous frame, an unmasked upper half in the 16-bit build, a timeout that fired at once.
- *Power, wake and protection* (TBD-048 to TBD-059): a sleeping node acknowledged and stored frames (P1 in the integration review); sleep entered with a Tx request pending; W1C without effect; wake detector active in NORMAL; glitch filter unit wrong by x8; clock-stop acknowledge never rose; write protection filtered only the access phase while the CSR captured in the setup phase; lock bits shifted; unlock needed two writes.

**Common cause.** 4 of the 36 (TDC history, clock-stop `i_bus_idle`, write-protection phase, BSP/EML bus-off pair) passed their unit tests because the unit bench drove the neighbouring signal by hand in a way the real neighbour never does (OH:1419, OH:4589, OH:4590, OH:4572).
"""

PHASE['P5'] = r"""
**Context.** Bring-up of the time-triggered (TTCAN level 1) function with the system tests SYS-C-21 to SYS-C-29.

**Root-cause analysis.**
- *Schedule bookkeeping* (TBD-061, TBD-066, TBD-069): false `cfe` because the trigger index wrapped at once; false `txu` because the count check ran on a partly loaded matrix; `ttr_miss` set every cycle because the receive event (crossed from the BUS domain) arrived after the one clock in which it was sampled - a CDC latency not taken into account.
- *Permission chain* (TBD-062 = RV-001, TBD-063, TBD-064, TBD-065): the TT transmit permission was not connected at all; once connected, the reference message could not start; ordinary buffers were sent outside the schedule; a periodic buffer was sent once only.
- *Gap control* (TBD-068, DEC-156 (4), TBD-070): the gap started at once instead of at the next reference; the next-is-gap bit was taken from the pin level instead of the bit actually sent; a pulse command was read as a level.
- *INIT during transmission* (TBD-072): the pin stayed dominant and blocked the bus because the sent-bit register was only updated at a transmit point and INIT has none (E3: fails without the fix).
"""

PHASE['P6'] = r"""
**Context.** Safety mechanisms SM-03 to SM-16 were added on request (TBD-060, OPEN DEC-163 to DEC-170); these are features, not bugs (Appendix A). One existing defect surfaced while wiring SM-14: the DMA request level input was tied to a parameter bit, so requests never rose (HS = 0) or rose with an empty FIFO (HS = 1) (TBD-073). No DMA test existed before.
"""

PHASE['P7'] = r"""
**Context.** Closure (2026-12-01, DEC-171) of the integration review of 2026-11-14 (RV-001 to RV-011) and of the leaf items R6, R9, R10 of 2026-11-09.

**Root-cause analysis.** Six of the eleven are *clock-domain assumptions in the power and safety paths*: a wake request that needed the BUS clock it was supposed to restart (RV-002); a clock-stop acknowledge given while the BUS-domain store was still busy (RV-011); a CAN-domain permission read directly by the BUS-domain handler (RV-010, missing synchronizer); a CAN-domain safety stop that depended on the BUS clock (RV-005, fixed by a local retained stop that drives the pin recessive 2 CAN clocks after the event). The others: sleep could strand pending Tx work (RV-004), handler address errors did not set `ram_flt` (RV-008), IRQ injection not gated by its build parameter (RV-009), the CC CRC error flag one bit late (R6 = F-3: 6075 ns instead of 4075 ns from the ACK slot), TDC enabled with prescaler > 2 (R10), the EML counter mirror sharing next-state logic with the main counter (R9: a common-cause fault defeats the mirror), and a CSR field `tx_pause` without a consumer.

**Evidence.** E3 for cases A, B, C2, E, F, G and H of TEST-125: run against builds with each fix undone, they failed (OH:1472, RV:763).
"""

PHASE['P8'] = r"""
**Context.** ISO review of the frame engine in the BK copy against ISO 11898-1:2024, with a three-node probe `tb_sys_susp`, the unit bench `tb_bsp_iso_rx` and the random BSP campaign `tb_bsp_rand` (924 cases). Every fix needed a test that fails on the RTL before and passes after (BR:73).

**Root-cause analysis.**
- *Suspend transmission and SOF in suspend* (S-1, F-1): an error-passive transmitter left only 16.04 bit times between frames instead of 19, and an SOF of another node during the suspend time was not accepted - a passive node could start inside another node's frame. Equal DUT nodes in the same state agree with each other, so DUT-to-DUT tests could not see it.
- *Passive flags* (F-9, F-10): the flag type was not latched at its start, so a node that became passive sent an active CRC-error flag; the passive flag ended after six bit times instead of six equal bits.
- *Field qualifiers* (F-4: RRS of FD frames treated as RTR, length 0; F-6: recessive FDF read dominant gave a bit error instead of an arbitration loss; F-5: no bit error for "dominant sent, recessive read" in the arbitration field).
- *Monitoring gaps* (F-11: res read recessive treated as a protocol exception by the transmitter, endless repetition; F-12: transmitter SOF not monitored; F-13: stuff bit after the last CRC bit gave a form error).
- *Fix that created a bug* (F-14 then F-15): abandoning a frame on INIT (F-14) left the buffer without a result; `tb_sys_boff` failed with 5 errors the next day and F-15 issued an error result.
"""

PHASE['P9'] = r"""
**Context.** Constrained-random system runs `tb_sys_rand_big` (8 seeds x 100 iterations) in the BK copy.

**Root-cause analysis (F-16).** An error detected in the FD data phase kept the data-phase bit timing for the error flag. ISO 11898-1:2024 6.6.21.3.1 requires the switch back to the nominal bit rate at the error. With the short data-phase bit, the error flag of one node could fall inside the transmitter's ACK slot, the transmitter saw a dominant ACK and the frame was lost although an error had been signalled - silent data loss. It needed a specific error position (seed 5, iteration 85). Fix: the frame engine raises `o_rate_err_nom` and the bit-timing logic switches to nominal timing (`i_rate_err_nom`). Guard: `tb_sys_fderr` (SYS-F-ERR, 404 checks), which fails on the old RTL (E2). The disappearance of a seed-2 hang after this fix is recorded as an inference, not as a proven same cause (BR:104).
"""

PHASE['P10'] = r"""
**Context.** Designer decisions per ISO on two review findings (F-7, F-8), a Design Compiler elaboration report (ELAB-395) and a new rule check for registers that are only ever set (R-100).

**Root-cause analysis.**
- *F-7*: the ESI bit of the Tx element was ignored (the node always sent its own error state); a gateway could not forward ESI.
- *F-8*: a dominant bit in delimiter bits 2 to 7 was not a form error - the replacement of the 2026-11-09 choice R3 (E3: the mutant without F-8 fails cases A and B of `tb_sys_delerr`).
- *ELAB-395*: done pulses of the TT external synchronization (`reg_ecs_clear`, `reg_sgt_clear`) were set-only registers - stuck at 1 when the feature was built and a latch when it was not; registers in TXH, TS and PN had no load path in some builds. The new `dead_reg_check.py` went from 106 findings to 0 over 35 configurations (E3: unit `tt_extsync` fails on the old RTL).
- *dom_stk*: a status flag that was never cleared, found by the set-only rule (E3: mutant fails case D).
"""

PHASE['P11'] = r"""
**Context.** Three-way merge of the BK fixes into OPEN on 2026-12-03 (base `e78e31a`; conflicts in bsp (2), btl (1), top (1), txh (2)). No new defect is recorded. The SM-12 key-parity check was re-applied to the rewritten BK TXH and a mutant without `!w_key_bad` is detected; `dead_reg_check` showed 24 findings in 2 configurations on the pre-merge OPEN RTL and 0 after, so the ELAB-395 class also existed in OPEN (GO). Not done at the merge: full regression, mutation runs of the BK fixes in OPEN, HDS DEC rows for the BK fixes. Section 2.1 records the completeness check of 2026-12-04.
"""

PHASE['P12'] = r"""
**Context.** On 2026-12-03 the designer judged the three-DUT system environment insufficient (no component checked the bus independently). A passive ISO bus monitor, an independent reference node written from ISO 11898-1:2024 (not from the RTL) and a bus scoreboard were added (DEC-172). Within the same day the reference node found TBD-076.

**Root-cause analysis (TBD-076, fixed by DEC-173).** A frame that becomes pending while another frame is on the bus did not take part in the next arbitration when another node started its SOF first.
- ISO 11898-1:2024 6.6.7.3: a frame pending during another frame shall start in the first bit after the intermission. 6.6.8: a node with a pending frame that samples a dominant bit at the third intermission bit shall take it as SOF, transmit its identifier from the next bit and take part in arbitration without becoming a receiver.
- Four RTL causes combined: (1) `m_canfd_bsp` accepted a Tx record only in IDLE or INTEG (`w_tx_frame_ready_common`), so a frame requested during another frame was not held; (2) `w_tx_start` existed only in IDLE and needed `i_tx_point`; (3) `m_canfd_btl` raises the transmit point only at the wrap of a bit cell, and a hard synchronization reloads the bit counter without one, so the bit started by the other node's SOF edge had no transmit point for this node; (4) `w_rx_sof_start` cleared `reg_tx_role` and the engine entered the identifier as a receiver.
- Impact: a node whose clock runs slightly slower than another node's never contends in the slot after a frame; its highest-priority frame waits until no faster node has a frame pending (priority inversion; breaks the response-time analysis of CAN). Measured: N0 (CAN clock 0.3 % slow) lost every round where it had the lower identifier; the reference node's SOF came 109 ns before N0's transmit point.
- Why it was missed: three equal DUTs have the same start latency and, in 43 of 61 tests, the same clock; R7 (P1) had fixed only the receiver side; REQ-FUNC-001 stated only the receiver rule.
- Fix (a)(b)(c): readiness also in INTERM and SUSP (`w_tx_frame_ready_base`; the TT reference message keeps IDLE/INTEG); `w_tx_join` takes the sampled SOF as the node's own when every start condition except the transmit point holds; the stuffer is seeded with the dominant SOF (`i_tx_seed_sof`); new REQ-FUNC-022 and TEST-128.
- Evidence (E2): `tb_sys_bfm` and `tb_sys_bfm5` B3 and B8 failed before the change and pass after (4446 checks each; N0 joined 10 times in B3 and 4 times in B8, counted by the test; monitor 0 findings; scoreboard 127/127 and 128/128). Unit regression 51/51; rule check and lint without new findings; the 18 failing system builds fail identically before and after (TC).
"""

PHASE['P13'] = r"""
**Context.** After DEC-172 and DEC-173, 18 of the 62 system builds failed the bus monitor, the bus scoreboard or their own checks. On 2026-12-04 the designer asked for their triage (TR). Seventeen were testbench or test faults (TT reference messages not modelled by the scoreboard, undeclared intentional fault frames, an abort that the monitor cannot excuse, broken debug copies). `tb_sys_txcd` also showed a design defect.

**How found.** A debug copy of `tb_sys_txcd` printed, at every sample point and every transmit point of N0, the frame-engine state, the sent and sampled bits and the error terms (TR, `txcd_debug_trace.txt`). N0 had joined the frame of N1 through the DEC-173 path; after its stuff bit at 137.078 us the next transmit point (expected at about 139.08 us) was missing, and at the sample of 140.814 us the stale stuff-bit context (`reg_tx_adv` = 0, sent recessive, bus dominant) gave a bit error instead of an arbitration loss.

**Root-cause analysis (TBD-077, fixed by DEC-174).**
- CAN rule: a resynchronization with a phase error of magnitude <= SJW has the effect of a hard synchronization, after which the bit time restarts with SYNC_SEG; for an edge in PHASE_SEG2 this restart is the start of the next bit, whose transmission begins at SYNC_SEG. REQ-BTL-006 states the same for `tx_point` (OH:195).
- `m_canfd_btl` restarted the bit counter in that case without raising `reg_tx_point`; the transmit point existed only at the normal end of the cell. HDS 10.6.4 specified exactly this, so the RTL followed a specification error.
- Impact: a transmitter that meets the dominant edge of a faster node in its PHASE_SEG2 (in practice during arbitration, with an oscillator tolerance in the allowed range) does not present the next bit and checks the next sample against the previous one. After a logical recessive bit the stale context happens to give the right arbitration loss; after a stuff bit it gives a bit error and an error flag that destroys the winner's frame.
- Why it was missed: no test checked `tx_point` (`tb_btl_edge.sv` says so), the oscillator sweep checked only the sampled values, and the sequence needs a slow transmitter, a faster competitor and a stuff bit right before the loss.
- Fix: `reg_tx_point <= 1` in the edge clock of the PHASE_SEG2 restart; the hard synchronization and the PHASE_SEG1 restart keep no transmit point (OH:1475).
- Evidence (E3): `tb_btl_osc` now checks one `tx_point` per sample interval (TEST-129); with the fix removed the four builds with a faster transmitter fail (54, 69, 69 and 7 intervals), with the fix all eight pass.
"""

TAIL = r"""
## 15. Cross-phase root-cause analysis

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

## 16. Quality of the evidence

@@EVIDENCE_TABLE@@

Two limits apply to all of them:

1. **DUT-to-DUT only before 2026-12-03.** The system results of P4 to P10 show that the DUT interoperates with copies of itself. A defect shared by the transmitter and the receiver of the DUT passes such a test (OH:3611, OH:1473). The bus monitor and the reference node of DEC-172 remove this limit for the tests that have run with them (section 17).
2. **Mutation of the BK fixes in OPEN was not repeated after the merge** (GO). The BK runs (F-8, dom_stk, ELAB-395, F-16, `tb_bsp_iso_rx`) were made in the BK copy.

## 17. Open items at the date of this report

| Item | State | Proposed action |
|---|---|---|
| 18 of 62 system builds failed (regression of 2026-12-04 after DEC-174, bus monitor and scoreboard on) | Same 18 builds as on 2026-12-03; 17 with the same kinds and numbers of FAIL lines. Triage (TR): TT reference messages built from `R_TT_REF` are not modelled by the scoreboard (`tt`, `ttm`, `ttw`, `ttb`, `ttn`, `trgp`, `ttg`, `ttr`, `san`); intended faulty frames not declared (`e2e`, `dcls` x2); the monitor cannot excuse a declared abort (`initx`, `rvstop`); broken debug copies (`dmad`, `sand`, `ttx0`); `txcd`: RTL defect TBD-077 (fixed, DEC-174; the bus-monitor failure is gone) and two test faults (rwi write of `TXB_REQ`, parity flip after the selection) that still failed it | Closed by DEC-176 (2026-12-05): the changes of TR section 3 applied; 59 of 59 builds pass, `tb_sys_bfm` and `tb_sys_bfm5` pass. Open: negative qualification of the new scoreboard declarations |
| Bus-off output timing (review CANFD-RTL-001) | Dominant can last up to the rest of the bit in which bus-off is reached; HDS did not state from which point the pin is recessive | Designer's choice (a), 2026-12-04: done as DEC-175 (REQ-ERR-007, 10.8.1, SVA-015 clarified; no RTL change); the two proposed assertions are not written |
| VLSIT_BK fixes (S-1, F-1 to F-16, ELAB-395, dom_stk) have no DEC row in the OPEN HDS | Recorded only in the BK HDS, the BK review and the merge commit | Add DEC rows with a note of the BK number |
| Mutation runs of the BK fixes in the OPEN copy | Not done (GO) | Remove each fix once, run its guarding test |
| Join path of DEC-173 in TT builds and between two DUTs | Not tested | Add a DUT-to-DUT case with different clocks; run B3/B8 with `TT_EN_N=1` |
| Old-RTL evidence for E1/E0 bugs | @@E10@@ bugs | Extend the mutation campaign to the highest-risk E1 bugs (frame engine, TDC, error confinement) |
"""

APPX = r"""
## Appendix C - Chart data and reproduction

The charts are generated from `spec/figures/bug_report/bug_fix_data.csv` (one row per bug: phase, fix date, ID, module, category) by:

```
python verification/env/tools/make_bug_charts.py
```

The script uses the Python standard library only and writes `bug_phase_category.svg`, `bug_cumulative.svg`, `bug_module.svg` and `bug_detection.svg` in `spec/figures/bug_report/`. Fix dates of P8 to P10 are the dates in the BK copy; these fixes reached the OPEN copy on 2026-12-03. Fixes before 2026-11-16 were made at the earlier location `common_rtl/012_CAN_Controller`.
"""

# CAN FD Controller IP (016_CAN_Controller): RTL bug inventory

Compiled 2026-12-04 from project files only (read-only; no project file was changed). Every fact carries a source reference. "unknown" means that no source states it. A value in brackets marked *assessed* is the compiler's classification, not a statement of the source.

## 0. Sources and citation keys

| Key | File (line numbers refer to this file as read on 2026-12-04) |
|---|---|
| OH | `C:/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/016_CAN_Controller/spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (OPEN copy). DEC-001..104 at lines 4413-4515, DEC-105..181 at lines 1405-1481, TBD rows at lines 4549-4624 |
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

- DEC-163..DEC-168 mean different things in the two HDS copies. OPEN DEC-163..168 are safety mechanisms (OH:1463-1468); BK DEC-163..168 are the ISO fixes (BH:5798-5803). In this file BK rows are always written "BK DEC-1nn".
- Two unrelated "F" series exist. **F1..F13 (11-11)** are findings of the 2026-11-11 ISO review in the OPEN repository (RV:600-667). **S-1, F-1..F-16 (BK)** are findings of the 2026-11-30 ISO review in the BK repository (BR:20-52, BR:75-90). The brief named `research/iso_canfd_findings.md` as the home of F-01..F-16: that OPEN file is an archival 2015-standard research note dated 2026-11-07 and contains no F-nn identifiers (grep for `F-[0-9]` returns nothing); the F-1..F-16 series is in BR.
- The merge plan proposed to add the BK decisions to OPEN as DEC-172..178 (MA:42); this was not done: OPEN DEC-172/173 are the bus monitor and TBD-076 (OH:1472-1473), and the merge commit says "HDS decisions DEC-172 onwards" were not yet done (GO). The BK fixes therefore have **no DEC row in the OPEN HDS**; their only records are BH, BR, GB and the merge commit message.
- R6 (2026-11-09 review) and F-3 (BK) are the same defect, fixed twice (OPEN DEC-171 and BK DEC-163); the merge took the BK form, which also contains F-10 (MA:32; GO). Counted once below.
- RV-001 = TBD-062, RV-003 = TBD-048, R4 = TBD-036 (OH:1471; RV:746-758). Counted once each.

**Counting rule.** One row per distinct root cause that a source records as an RTL defect and that was changed in RTL. Where one DEC/TBD records several independent causes (e.g. DEC-106 five defects, TBD-034 three causes) each cause is one row with a suffix (a, b, c). Findings that are feature gaps, safety-mechanism additions, testbench defects or design-limit changes are not counted (section 4).

## 1. Summary

- **Distinct RTL bugs counted: 102** (one row each in section 3 and in the CSV of section 7), fixed between 2026-11-09 and 2026-12-04.
- By category (compiler's classification, section 5): protocol violation 53, robustness 32, data loss 8, safety 7, cosmetic 2.
- Most affected module: `m_canfd_bsp` (frame engine), named in 50 of 102 rows; then `m_canfd_top` 26, `m_canfd_pwr` 8, `m_canfd_tt` 8, `m_canfd_btl` 7.
- Detection methods changed over time: code reading only (2026-11-09), first unit simulation and co-simulation against an independent frame model (2026-11-11), structural lint with slang (2026-11-11), three-DUT system tests (2026-11-11..19), integration review (2026-11-14, fixed 2026-12-01), ISO review plus random BSP campaign in BK (2026-11-30..12-01), random system seeds (2026-12-01), a Design Compiler elaboration report and a set-only register check (2026-12-02), and an independent bus monitor plus reference node (2026-12-03).
- Mutation / undo evidence that the guarding test fails on the old RTL exists for a minority of bugs (column "Old-RTL evidence"); for most system-test findings the evidence is only "the new test failed on the first run and passes after the fix".
- Caveat recorded by the designer (OH:3615; OH:1472): every system result before 2026-12-03 was DUT-to-DUT only; pass counts in the DEC rows show interoperation of the DUT with itself, not ISO conformance.

## 2. Phases (chronological)

| # | Phase | Dates (found → fixed) | Method of detection | Bugs |
|---|---|---|---|---|
| P1 | Leaf review of BSP/EML | 2026-11-09 → 2026-11-09 | Reading of RTL against HDS and ISO extract; no simulation (RV:408-410, RV:486) | 6 |
| P2 | ISO review and first simulation | 2026-11-11 → 2026-11-11 | ISO 11898-1:2024 read directly, BTL unit probe `tb_btl_edge`, unit tests, BSP co-simulation against `can_frame_model.py` (RV:578-585, RV:652-667; OH:1406) | 11 |
| P3 | Top integration and structural lint | 2026-11-11 → 2026-11-11 | Top rework review, slang `empty-output-connection` warning (OH:1410, OH:1412, OH:1414) | 7 |
| P4 | System bring-up, 3 DUT nodes | 2026-11-11..14 → 2026-11-12..14 | New system tests SYS-C-xx, Verilator (OH:1416-1442) | 36 |
| P5 | TT-CAN bring-up | 2026-11-16..18 → same days | TT system tests SYS-C-21..29 (OH:1451-1461) | 11 |
| P6 | Safety mechanisms | 2026-11-18 → 2026-11-18 | Wiring of SM-14 and its test SYS-C-30 (OH:1463; OH:4613) | 1 |
| P7 | Integration review closure | review 2026-11-14 (leaf items 2026-11-09) → 2026-12-01 | Review RV-001..011 by reading; fixed with TEST-125..127 (OH:1471; RV:740-765) | 11 |
| P8 | ISO review of BSP in BK | 2026-11-30 → 2026-11-30 / 12-01 (commits 2f39b2e, e11747e) | ISO text review, 3-node probe `tb_sys_susp`, unit `tb_bsp_iso_rx`, random BSP campaign `tb_bsp_rand` (BR:7-10, BR:75-92; BH:5798) | 12 |
| P9 | F-16 from random system seeds (BK) | 2026-12-01 → 2026-12-01 (commit 337aa8c 2026-12-02) | `tb_sys_rand_big` seed 5 (BR:90, BR:100-104; BH:5799) | 1 |
| P10 | F-7, F-8, ELAB-395, dom_stk (BK) | 2026-12-02 → 2026-12-02 (commit 337aa8c) | Designer decision per ISO (F-7, F-8); Design Compiler elaboration report ELAB-395; new set-only register rule check (BH:5800-5803) | 4 |
| P11 | Merge BK → OPEN | 2026-12-03 (bb84fff) | Three-way merge, lint, slang, dead_reg_check, TXH pipeline compare (GO; MA) | 0 new |
| P12 | Independent bus monitor + reference node | 2026-12-03 → 2026-12-03 | Passive ISO bus monitor and reference node `can_bfm.sv`, test `tb_sys_bfm` (OH:1472-1473; OH:4616) | 1 |
| P13 | Triage of the failing system builds | 2026-12-04 → 2026-12-04 | Triage of the 18 builds that failed the bus monitor and scoreboard, debug trace of `tb_sys_txcd` (TR; OH:1474; OH:4617) | 1 |

Total 6+11+7+36+11+1+11+12+1+4+0+1+1 = 102 rows. The duplicate pairs RV-001/TBD-062, RV-003/TBD-048, R4/TBD-036 and R6/F-3 are each one row.

Per-phase breakdown by module and by category is in section 5; the chart table is in section 7.

## 3. Bug tables per phase

Column legend: **ID** (existing ID / fixing DEC), **Dates** (found → fixed), **Mod** (module(s) changed or named as cause), **Sev** (stated severity, else *assessed* category: protocol violation / data loss / safety / robustness / cosmetic), **Symptom; detection**, **Root cause → fix**, **Guard; old-RTL evidence**.

### P1. Leaf review of 2026-11-09 (fixed by DEC-088 the same day)

Source text: RV:416-422 (findings), RV:430-436, RV:492-505 (disposition), RV:509-521 (changes and static checks); OH:4499 (DEC-088). Evidence level of the fixes on that day: rule check and lint only, "No simulation was run" (RV:486, RV:518). Section of the review: R1-R7 are listed as "Findings that block software development or interoperability" (RV:412), R8-R9 as "matter for integration and safety" (RV:426).

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| R1 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW (RV:412) | Internal loopback could not complete a transmission (ACK error); code reading (RV:416) | Node never drove a dominant ACK in loopback; `reg_ack_seen` needed a dominant ACK → virtual dominant ACK to the transmit-side monitor in internal and external loopback (RV:492) | Later `tb_sys_mode` (OH:1424); old-RTL run: none (simulation not run, RV:486) |
| R2 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW | Classic DLC 9..15 received as 0 data bytes, wrong CRC position (RV:417) | `f_dlc_len` had no case for `{fd=0, dlc 9..15}` → decode to 8 bytes (RV:493) | unknown dedicated test; old-RTL run: none |
| R3 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW | Error delimiter left after 8 samples regardless of level; overlapping flags give early exit and overloads (RV:418) | `ERR_DEL` counted 8 samples whatever the level → 8 consecutive recessive samples, dominant restarts the run (RV:494). **Later replaced** by F-8 (BK DEC-166, BH:5801) | Overlapping-flag waveforms "still required" (RV:494) |
| R5 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp, m_canfd_eml | blocks SW | TEC +16 instead of +8 for a first bit error; passive transmitter errors never counted; exception 2 missing (RV:420) | `evt_tx_err_count` and `evt_tx_bit_err_flag` both raised; suppression for whole passive state → one generic +8 event, exception-qualified events (RV:496) | TEST-040 named (RV:496); old-RTL run: none |
| R7 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_bsp | blocks SW (status "Suspected", RV:422) | Dominant bit in third intermission bit not taken as SOF (RV:422) | FSM moved to IDLE whatever the level; `w_rx_sof_start` needed IDLE with idle_count >= 11 → SOF accepted directly in INTERM at the third bit (RV:498) | unknown; old-RTL run: none. Transmitter side of the same rule remained missing until TBD-076 |
| R8 / DEC-088 | 2026-11-09 → 2026-11-09 | m_canfd_eml | integration/safety (RV:426) | REC capped at 127 and passive declared at 127 (RV:430) | 7-bit REC, `REC >= 127` → REC to 255, passive at 128, +8 saturates at 255, REC above 127 set to 127 after a good reception (RV:499) | Verilator EML lint 0/0 (RV:517); old-RTL run: none |

Deferred from this review and fixed later: R4 (→ TBD-036, P4), R6 (→ DEC-171 / F-3, P7), R9 and R10 (→ DEC-171, P7). Not RTL defects by the disposition: R11, R12, R13, R14 (RV:502-505).

### P2. ISO review and first simulation of 2026-11-11 (DEC-104, DEC-106; Appendix E)

Severity as stated in RV: F1-F4 and F8 under "High" (RV:600), F5 and F6 under "Medium" (RV:633). F9-F13 were found by the first co-simulation (RV:663-667; OH:1406).

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| F1 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_btl | High | Sample point moved by one clock on every edge in Sync_Seg: 13,13,14,14 clocks (m=1), 26/27 (m=2) instead of constant (RV:602-610); unit probe `tb_btl_edge` | In `p_ff_btl_state` the tick branch was the `else` of `w_edge_accept`, so `reg_div`/`reg_t` stalled on a no-op edge → `w_edge_noop`, normal counter update when the edge causes no synchronization (RV:603, RV:612; PP) | `tb_btl_edge`; before/after shown: constant 13 and 26 after fix (RV:612, RV:656) |
| F2 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_bsp, m_canfd_stuf | High | SBC mismatch raised an immediate stuff error from the CRC field instead of an FCRC error after the delimiter (RV:614-617); review | `w_stuff_err = i_sample && (w_rx_stuff_err \|\| w_rx_sbc_err)` → SBC error moved to the CRC-error path (RV:618, RV:657) | STUF probe passes, BSP only linted (RV:657); old-RTL run: none |
| F3 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_stuf, m_canfd_bsp | High (counters same, LEC differs, RV:622) | Wrong fixed stuff bit reported as stuff error instead of form error | Fixed slot raised `o_rx_stuff_err` → own `o_rx_form_err` output (RV:623, RV:657) | STUF probe; unit `tb_stuf_fixed_form` named later (OH:1473) |
| F4 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_bsp | High | Transmitter reported ACK error when a receiver's ACK came one bit late (two-bit CRC delimiter not accepted) (RV:625-627) | `ENUM_ST_CRC_DEL` went straight to `ENUM_ST_ACK` → second CRC delimiter bit for the transmitter, ACK phase up to two bits, ISO FD only (RV:658) | `tb_bsp_ack_tolerance` 9/9, TEST-083; **with the tolerance forced off the late and two-bit cases fail** (RV:658) |
| F8 (11-11) | 2026-11-11 → 2026-11-11 | m_canfd_bsp | High | No ISO FD frame could be transmitted: FSM stuck at `ENUM_ST_FIX_PRE` (simulation, found while testing F4) (RV:630-631) | `w_tx_field_step = i_sample && reg_tx_adv` and `reg_tx_adv` cleared on a fixed stuff slot → `reg_tx_fixed` registered at the transmit point steps the field (RV:631) | Simulation showed the hang before the fix (RV:631) |
| F5 (11-11) / DEC-104 | 2026-11-11 → 2026-11-11 | m_canfd_tdc, m_canfd_btl, m_canfd_bsp, m_canfd_top | Medium | With m=2 `tdco` doubled and `tdcv` read half: delay 10 read 6, echo flipped at true SSP not detected (OH:4515; RV:635-637) | TDC counted prescaled quanta (`o_min_tq_tick`) → counts tq.min (one `i_clk_can`); port `o_min_tq_tick` removed (OH:4515; RV:660) | `tb_tdc_unit`, TEST-067; **before fix m=2 read 6 and missed the echo** (RV:660) |
| F9 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_stuf | [assessed: protocol violation] | Identifier with four leading zeros sent without stuff bit; BSP co-simulation (OH:1406; RV:663) | Transmit stuffing run did not count the SOF bit (clear and SOF transmit point coincide) → fixed in stuf (RV:663) | `tb_bsp_frame_cosim` 96 frames, TEST-085 (OH:1406; RV:662); old-RTL run = first co-sim run failed |
| F10 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | A receiving node drove its stale identifier and stuff bits on the bus (OH:1406; RV:664) | Pin driven outside transmitter role → only transmitter, ACK, error/overload flags drive the pin (RV:664) | same as F9 |
| F11 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | Receiver skipped the data field of every frame with data (OH:1406) | DLC→DATA decision used the length register one clock before it was written → fixed (RV:665) | same as F9 |
| F12 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | No ISO FD frame could be sent or checked (OH:1406) | FIX state reset the field index, CRC bit index restarted after each fixed stuff bit → fixed (RV:666) | same as F9 |
| F13 (11-11) / DEC-106 | 2026-11-11 → 2026-11-11 | m_canfd_bsp | [assessed: protocol violation] | Extended Classic frame lost its r0 bit (OH:1406) | FDF state looked at current bit instead of latched IDE → fixed (RV:667) | same as F9; example: id 0x17555ACA received with ACK (OH:1406) |

### P3. Top integration and structural lint, 2026-11-11

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| DEC-110 (1) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness (CDC)] | "The former direct connection of the unsynchronized BUS register to `u_bsp` was a CDC defect (REQ-CLK-002)"; top review (OH:1410) | `u_bsp.i_cfd_ctrl_init` driven by BUS register → `u_cdc.o_init_can` (OH:1410) | TEST-086 / `tools/check_top_equiv.py`; old-RTL run: none |
| DEC-110 (4) | 2026-11-11 → 2026-11-11 | m_canfd_irq | [assessed: robustness] | TT summary bits at bit 5 and 6 instead of CSR positions 26 (`tt_err`) and 25 (`tt_mark`) (OH:1410) | Wrong bit positions → moved (OH:1410) | regression test `irq_event_map` (OH:1410); old-RTL run: unknown |
| DEC-112 (ttb_miss) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness] | "earlier wiring of `u_tt_miss.i_ttb_miss_set_bus` to `u_txh` was corrected" (OH:1412) | Wired to the local set of `u_txh` → `u_cdc.o_ttb_miss_set_bus` (OH:1412) | unknown |
| DEC-114 (1) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: safety] | Write protection did nothing; slang `empty-output-connection` (OH:1414) | `u_csr.i_apb_*` took the APB pins directly → from `u_wprot.o_apb_*` (OH:1414) | slang log `lint/lint_top_slang_20261111.log` 0/0 (OH:1414). Note: protection still ineffective at system level until TBD-054 |
| DEC-114 (2) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness (CDC)] | Tx handler took CAN-domain Tx result without crossing (OH:1414) | `u_txh.i_tx_result_*` from `u_bsp` → from `u_cdc.o_tx_result_*_bus` (CDC-013) (OH:1414) | slang; unknown test |
| DEC-114 (3) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: robustness] | Redundant bus select did not reach the receiver (OH:1414) | BTL took the primary receive pin → `u_pwr.o_can_rx` (OH:1414) | slang; unknown test |
| DEC-114 (4) | 2026-11-11 → 2026-11-11 | m_canfd_top | [assessed: safety] | `u_safe.i_fault_event_can` driven by its own output (loop) (OH:1414) | Loop → CAN detectors `u_eml.o_saf_fault` (bit 5), `u_tt.o_evt_ram_flt_can` (bit 1), `u_cdc.o_tt_ram_err_cor_can` (bit 0); the two TT mappings are "an assumption" (OH:1414) | slang; later `tb_sys_safev` (OH:1446) |

### P4. System bring-up with three DUT nodes, 2026-11-11..14

Dates: DEC-116, 117, 118 and 121, 124 carry no date; they lie between DEC-115 (2026-11-11, OH:1415) and DEC-119/120/122/125 (2026-11-12). Found dates for those rows are therefore "unknown (2026-11-11..12 by row order)".

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| DEC-116 | unknown (11-11..12) → same row | m_canfd_rxh | [assessed: data loss] | No node stored the frame; first run of `tb_sys_smoke` (OH:1416) | No-match action built as `{1'b0, GFC.ANFS}`: code 0 → action 0 (drop) → `f_anf_action` maps 0→FIFO0, 1→FIFO1, 2/3→reject (OH:1416) | `tb_sys_smoke` 22 checks; old RTL failed the first run (OH:1416) |
| DEC-117 | unknown (11-11..12) | m_canfd_rxh | [assessed: data loss] | Every received frame stored twice; `tb_sys_arb` (SYS-C-04..06) (OH:1417) | POP returned to IDLE while buffer still showed valid → `w_rx_frame_take` (valid, ready, no pop pulse running) (OH:1417) | `tb_sys_arb` 360 checks; old RTL failed first run |
| DEC-118 (1) | unknown (11-11..12) | m_canfd_bsp, m_canfd_top | [assessed: protocol violation] | Bit error at every level change with TDC at 5 Mbit/s; `tb_sys_fd5` (OH:1418) | TDC history stored `w_can_tx` (pin register loads one clock later) → new `o_can_tx_nxt` to `i_tx_bit` (OH:1418). Unit TDC test missed it (changes bit in the point clock) | `tb_sys_fd5` 1020 checks; old RTL failed |
| DEC-118 (2) | unknown | m_canfd_bsp | [assessed: protocol violation] | Receiving node's TDC destroyed other nodes' frames with error flag (OH:1418) | `o_tdc_frame_active`/`o_tdc_measure_start` not qualified by transmitter role → require `reg_tx_role` (OH:1418) | as above |
| DEC-118 (3) | unknown | m_canfd_bsp | [assessed: protocol violation] | ESI/DLC checked at primary sample point; fails with late echo (OH:1418) | TDC window only DATA, FIX_PRE, SBC, FIX, CRC → ESI and DLC added (OH:1418) | as above |
| TBD-034 a / DEC-119 | found 11-11..12 → 2026-11-12 (ISO check date, OH:1419) | m_canfd_btl | [assessed: protocol violation] | At 40 ns/direction receivers saw form error after ESI/DLC (OH:4574); BTL traces | Transmitter hard-synchronized on the echo of its own FDF→res edge (`i_hs_edl`) → skip for transmitter of dominant res (`w_hs_own`), limited to edge in SEG_1 per ISO 7.3.5.1 b) (OH:1419) | `tb_sys_fd5` at 40/60/80 ns (OH:1419); old RTL failed at 40 ns |
| TBD-034 b / DEC-119 | same | m_canfd_bsp | [assessed: protocol violation] | Stuff error in transmitter's own receive path (OH:1419) | Destuffing/CRC used late echo at primary SP → own transmitted bit while TDC active (`w_tx_own_bit`) (OH:1419) | as above |
| TBD-034 c / DEC-119 | same | m_canfd_bsp | [assessed: protocol violation] | Bit error on CRC delimiter (OH:1419) | CRC delimiter outside TDC window → `ENUM_ST_CRC_DEL` added to `o_tdc_frame_active` (OH:1419) | as above |
| TBD-035 / DEC-120 | 2026-11-12 → 2026-11-12 | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: protocol violation] | ACK edge not a sync edge for TDC transmitter: 4 of 7 frames of N0 at 80 ns (OH:4575) | Delimiter sample read dominant from late echo → `o_prev_sample_rec` / `i_prev_sample_rec`, `reg_sample_q <= w_rx_sync \|\| i_prev_sample_rec` (OH:1420) | `tb_sys_fd5`; trace after fix: ACK edge sync in all frames (OH:1420) |
| TBD-036 = R4 / DEC-122 | R4 2026-11-09; TBD 11-11..12 → 2026-11-12 | m_canfd_bsp | [assessed: protocol violation] | Bus-off recovery never ends: `sts.bo` 1, TEC 256 after 6 ms (OH:4576); `tb_sys_boff` SYS-C-13 | `idle11` only in INTEG, INTEG returns to BUS_OFF → `w_bo_recover`, idle11 in BUS_OFF, `reg_idle_count` cleared (OH:1422) | `tb_sys_boff` 57 checks; recovery 2873 us (OH:1422); old RTL failed SYS-C-13 (OH:1421) |
| TBD-037 / DEC-122 | 11-11..12 → 2026-11-12 | m_canfd_bsp | [assessed: protocol violation] | REC 0→1 instead of 0 after CRC-field damage (OH:4577); `tb_sys_err` SYS-C-09 | `w_crc_rx_mismatch` set `reg_evt_rx_err` on its own, double count → count when CRC error starts the flag, only if no other error (OH:1422) | `tb_sys_err` 170 checks |
| TBD-038 / DEC-125 | ≤2026-11-12 (DEC-124) → 2026-11-12 | m_canfd_bsp | [assessed: protocol violation] | Internal loopback frame appeared on the bus, stored by N1/N2 (OH:4578); `tb_sys_mode` | `lbk_int` only used for receive source → `o_can_tx = reg_tx_bit_sent \|\| i_cfd_ctrl_lbk_int` (OH:1425) | `tb_sys_mode`; later `tb_sys_lbkfd(5)` (OH:1445) |
| TBD-039 / DEC-126 | ≤2026-11-12 → 2026-11-13 | m_canfd_bsp, m_canfd_eml, m_canfd_top | [assessed: protocol violation] | Restricted operation: no ACK, REC 0→81, normal error path (OH:4579) | ACK branch blocked for `rest`; EML had no mode input; errors went to ERR_FLAG → C1 ACK allowed, C2 `i_cfd_ctrl_rest` freezes TEC/REC, C3 protocol exception to INTEG, `reg_rest_pxe` (OH:1426) | `tb_sys_mode` 168 checks, 3 errors before (OH:1425) |
| TBD-040 / DEC-125 | ≤2026-11-12 → 2026-11-12 | m_canfd_txh | [assessed: robustness] | TXH stuck in EVT_W1_WAIT, node never sends again (OH:4580) | `o_tx_ram_req` only in one-clock `*_REQ` states, arbiter keeps no request → request held in `*_WAIT` until ack (OH:1425) | `tb_sys_mode` |
| TBD-041 / DEC-128 | 2026-11-13 → 2026-11-13 | m_canfd_bsp | [assessed: protocol violation] | 400 ns pulse in first intermission bit moved sample point 1275 ns; no reactive overload (OH:4581) | `o_hard_sync_en` in whole INTERM → only when `reg_interm_count` != 0 (OH:1428) | `tb_sys_ovl` 188; **case fails on the RTL before (N2 fell once) and passes after** (OH:1428) |
| TBD-042 / DEC-127 | 2026-11-13 → 2026-11-13 | m_canfd_bsp | [assessed: data loss] | Frame sent twice after overload (OH:4582); older defect (present before DEC-125/126) | Stale error result at end of every delimiter while `reg_tx_role` set → `reg_tx_fail_pending`, `w_tx_fail_result` (OH:1427) | `tb_sys_ovl` 156; final test not rerun on old RTL, earlier reproducer showed 2 frames (OH:1427) |
| DEC-129 a | 2026-11-13 → 2026-11-13 | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: protocol violation] | Integration finished after fewer than 11 recessive bits after a glitch (OH:1429) | Third reset condition of ISO 6.6.7.5 missing → `o_sync_edge` / `i_sync_edge` clears `reg_idle_count` in INTEG and `w_bo_recover` (OH:1429) | `tb_sys_integ`, `tb_sys_boff` SYS-C-13b; **with the condition switched off: 21.8 us, 2 failing checks; SYS-C-13b 1 failing** (OH:1429) |
| DEC-129 b | 2026-11-13 → 2026-11-13 | m_canfd_bsp | [assessed: protocol violation] | Node left INTEG 1.9 us after INIT release (OH:1429) | `reg_idle_count` counted while INIT held INTEG → held at 0 (OH:1429) | `tb_sys_integ` 21.9 us |
| TBD-043 a / DEC-131 | 2026-11-13 (DEC-130) → 2026-11-14 | m_canfd_bsp | [assessed: protocol violation] | Repeat of FD frame after data-phase error not acknowledged; TEC 15 instead of 7 (OH:4583) | SOF entered CRC only when sampled in IDLE (`w_rx_protected`) → every sampled SOF protected (OH:1431) | `tb_sys_fdrep` 63; **failed with 2 checks before** (OH:1431) |
| TBD-043 b / DEC-131 | same | m_canfd_bsp | [assessed: protocol violation] | SBC counter 2 instead of 1 in the repeat (OH:1431) | CRC, run counter, SBC counter cleared only by `w_tx_start`/`w_rx_sof_pre` → `w_frame_gap` clears via `w_crc_init`, `i_stuf_clear` (OH:1431) | **checked by removal: reproducer fails again** (OH:1431) |
| TBD-044 / DEC-133 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: data loss] | Timestamps constant with reset value of `ts_sel` (OH:4584) | Codes of `ts_sel` swapped → run for 1, external for 2, zero for 0/3 (OH:1433) | `tb_sys_ts`; **15 checks, 8 failing before** (OH:1433) |
| TBD-045 / DEC-133 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: data loss] | Rx element held stamp of the previous frame (OH:4585) | Same-edge register capture → live value in the SOF-sample cycle (OH:1433) | `tb_sys_ts` 22 (as above) |
| TBD-046 / DEC-134 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: data loss] | 16-bit build: Tx event 32 bits (DEAD5678) vs Rx 16 (OH:4586) | Only Rx handler cut the word → ts clears bits 31:16 of the source (OH:1434) | `tb_sys_tsx16` |
| TBD-047 / DEC-135 | 2026-11-14 → 2026-11-14 | m_canfd_ts | [assessed: robustness] | `tout` raised at once in continuous mode (OH:4587) | `count <= 1` rule loaded period and event from 0 → load without event at 0 (OH:1435) | `tb_sys_tout` 23/40 |
| TBD-048 = RV-003 / DEC-138 | 2026-11-14 → 2026-11-14 | m_canfd_pwr, m_canfd_bsp | P1 (RV:102) | Sleeping node ACKed and stored frames (OH:4588) | No INIT and engine ignored power state → `o_silent` / `i_pwr_silent` (silent sleep; INIT not set) (OH:1438) | `tb_sys_pwr` 75; 20 of 77 failed before (OH:1437) |
| TBD-049 / DEC-138 | 2026-11-14 | m_canfd_pwr, m_canfd_top | [assessed: robustness] | Sleep entered with Tx request still set (OH:4589) | Refusal used `i_tx_pending` (crossed frame only); `sleep_req` not cleared → `i_tx_req_pending` via `u_canfd_sync_bit_txreq`, `w_sleep_refuse` ends request (OH:1438) | `tb_sys_pwr` |
| TBD-050 / DEC-138 | 2026-11-14 | m_canfd_pwr / top (file not stated per item) | [assessed: robustness] | W1C of `cfd_wksrc` had no effect (OH:4590) | Held level overwrote W1C → write only on level change (`w_wksrc_we_bus`) (OH:1438) | `tb_sys_pwr` |
| TBD-051 / DEC-138 | 2026-11-14 | m_canfd_wake / m_canfd_pwr (not stated per item) | [assessed: robustness] | Bus wake detector active in NORMAL (OH:4591) | Not gated by state → `w_wake_listen` (SLEEP_PEND, SLEEP) (OH:1438) | `tb_sys_pwr` |
| TBD-052 / DEC-138 | 2026-11-14 | m_canfd_wake | [assessed: robustness] | 3 us glitch woke node with `wup_len` 20 (OH:4592) | Unit 1 CAN clock (assumption of DEC-113) → `wup_len` x 8 (OH:1438) | `tb_wake_faddr`, `tb_sys_pwr` |
| TBD-053 / DEC-138 | 2026-11-14 | m_canfd_pwr | [assessed: robustness] | Clock-stop acknowledges never rose (OH:4593) | Needed `i_bus_idle` which is 0 whenever INIT is 1 → `i_clk_stop_req && i_init && !i_frame_active` (OH:1438) | `tb_sys_pwr`; unit tests had driven `i_bus_idle` by hand (OH:4593) |
| TBD-054 / DEC-138 | 2026-11-14 | m_canfd_wprot | [assessed: safety] | No write protection reached registers at system level (OH:4594) | Filter only in access phase; CSR captures in setup phase → both phases (`w_apb_wr_access`) (OH:1438) | `tb_wprot_init_hold` (both phases), `tb_sys_prot` |
| TBD-055 / DEC-138 | 2026-11-14 | m_canfd_pwr | [assessed: robustness] | RESTART lasted forever without `trcv_on`/`trcv_auto` (OH:4595) | Delay counted only with transceiver control → delay taken as done (OH:1438) | `tb_sys_pwr` |
| TBD-056 / DEC-141 | 2026-11-14 | m_canfd_txh, m_canfd_irq, m_canfd_top | [assessed: robustness] | Soft reset left Tx request, done and raw IRQ flags (OH:4596) | Clear-pending registers and raw flags not cleared → reset sets clear-pending bits, `reg_srst_clear`, `i_srst_busy_bus`, `reg_srst_pend`, mask `LPARA_SRST_RAW_MASK` 0x00A0FFFF (OH:1441) | `tb_sys_srst` 11; 4 failing before (OH:1440) |
| TBD-057 / DEC-141 | 2026-11-14 | m_canfd_safe | [assessed: safety] | `lk_viol` never set; flags 4..8 shifted (OH:4597) | Build bits expanded with a shift → order RAM,RAM,WDT,REG,CLK,CNT,FSM,E2E,LOCK,... (OH:1441) | `tb_sys_lock`, `tb_sys_saf_a/b/c`; **build _a fails with the old `m_canfd_safe`** (OH:1444) |
| TBD-058 / DEC-141 | 2026-11-14 | m_canfd_wprot | [assessed: safety] | Unlock needed two writes; key stayed valid (OH:4598) | Decided with stored key → key in same write data, zero key stored when `lock_en` set (OH:1441) | `tb_sys_lock` 116 |
| TBD-059 / DEC-142 | 2026-11-14 | m_canfd_wprot | [assessed: robustness] | Seven runtime registers protected (bo_cnt recovery flow would fail) (OH:4599; OH:1442) | Protected list wrong → seven registers removed (OH:1442) | `tb_sys_prot` 111/112 |

### P5. TT-CAN bring-up, 2026-11-16..18 (DEC-151..161)

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| TBD-061 / DEC-151 | 2026-11-16 → 2026-11-16 | m_canfd_tt | [assessed: robustness] | False `cfe` (severity 3) every basic cycle; first TT system test (OH:4601) | Index wrapped to first element at once → `reg_list_done` (OH:4601) | `tb_sys_tt` SYS-C-21, TEST-106 |
| TBD-062 = RV-001 / DEC-151 | 2026-11-16 (RV-001 also in review of 2026-11-14) → 2026-11-16 | m_canfd_top | P1 (RV:100) | Tx_Enable window never gated a start (OH:4602) | `u_tt.o_tx_permit_can` unconnected → `w_bsp_tx_permit` = power AND TT (OH:4602); later AND pause-ok (OH:1471) | `tb_sys_tt` |
| TBD-063 / DEC-151 | 2026-11-16 | m_canfd_tt | [assessed: robustness] | Reference message could not start once permission connected (OH:4603) | Permission closed outside window → high at Tx_Ref_Trigger, `reg_ref_hold` (OH:4603) | `tb_sys_tt` |
| TBD-064 / DEC-151 | 2026-11-16 | m_canfd_txh | [assessed: protocol violation] | Requested buffers sent outside schedule, blocked reference (`txu`) (OH:4604) | Ordinary candidate active in TT mode → off with `i_tt_mode_act_bus` (OH:4604) | `tb_sys_tt` |
| TBD-065 / DEC-151 | 2026-11-16 | m_canfd_txh | [assessed: data loss] | Periodic buffer sent once, then `ttb_miss` (OH:4605) | Request cleared, reload needed request → periodic counts as requested, not cleared (OH:4605) | `tb_sys_tt` |
| TBD-066 / DEC-151 | 2026-11-16 | m_canfd_tt | [assessed: robustness] | False `txu` at every start-up (OH:4606) | Count check ran in partial matrix → `reg_matrix_ok` (OH:4606) | `tb_sys_tt` |
| TBD-068 / DEC-156 | 2026-11-16 (DEC-154) → 2026-11-17 | m_canfd_tt | [assessed: protocol violation (product TT profile)] | Gap started at once; message 0x100 of current and next cycle missing (OH:4608) | `reg_gap_active` set immediately → `reg_gap_pending`, gap at Tx_Ref_Trigger / Watch trigger, `reg_gap_end_req` (OH:1456) | `tb_sys_ttg` SYS-C-24, TEST-109 |
| DEC-156 (4) | 2026-11-17 → 2026-11-17 | m_canfd_tt | [assessed: robustness] | Rising pin between build and result started a gap the slaves were not told about; `wtr` on slaves (OH:1456) | NiG taken from pin level at result time → `reg_ref_nig_tx` (bit actually sent) (OH:1456) | `tb_sys_ttg` |
| TBD-069 / DEC-155 | 2026-11-17 → 2026-11-17 | m_canfd_tt | [assessed: robustness] | `cfd_ttr_miss0` set for every buffer every cycle (OH:4609) | `reg_rx_seen` sampled only in frame-valid clock; event arrives later from BUS → collected every clock (OH:4609) | `tb_sys_ttr` SYS-C-25, TEST-110 |
| TBD-070 / DEC-158 | 2026-11-17 → 2026-11-17 | m_canfd_tt | [assessed: robustness] | `nig` command lost, no gap (OH:4610) | Pulse command read as level → `reg_nig_req` (OH:1458) | `tb_sys_ttn` SYS-C-26, TEST-112 |
| TBD-072 / DEC-161 | 2026-11-18 → 2026-11-18 | m_canfd_bsp | [assessed: protocol violation] | INIT during transmission left pin dominant, bus blocked (OH:1461) | `reg_tx_bit_sent` updated only at `i_tx_point`, none in INIT → forced recessive in INIT / CDC not ready (OH:1461) | `tb_sys_initx` SYS-C-29, TEST-115; **fails without the fix** (OH:1461) |

### P6. Safety mechanisms, 2026-11-18 (OPEN DEC-163)

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| TBD-073 / OPEN DEC-163 | 2026-11-18 → 2026-11-18 | m_canfd_top, m_canfd_dma | [assessed: robustness] | DMA requests never rose (HS 0), or rose with empty FIFO (HS 1); SYS-C-30 (OH:4613) | `i_level` tied to `PARA_CANFD_DMA_HS[0]` → real service conditions (OH:4613) | `tb_sys_dma` TEST-116; no DMA test existed before (OH:4613) |

### P7. Integration review closure, 2026-12-01 (DEC-171; review dated 2026-11-14, leaf items of 2026-11-09)

Found dates: RV items 2026-11-14 (RV:39); R6, R9, R10 2026-11-09 (RV:421, 431, 432). Old-RTL evidence for this phase: "the new test was also run against builds with the fixes undone: ... cases A, B, E, F, G and H failed (10 checks; case G printed the old 6075 ns); with the late refusal undone the four checks of case C2 failed" (OH:1471; RV:763).

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| RV-002 | 2026-11-14 → 2026-12-01 | m_canfd_top | P1 | External wake request needed running BUS clock (RV:124-130) | `o_wake_req` from BUS-clocked synchronizer → CAN-domain `w_wake_req`; BUS copy for IRQ (OH:1471) | TEST-125 A; failed with fix undone |
| RV-004 | 2026-11-14 → 2026-12-01 | m_canfd_pwr, m_canfd_top | P1 | Sleep could strand pending Tx work (RV:148-154) | `i_tx_pending` only frame-valid → request bits crossed (`w_txreq_pend_can`) + late refusal in sleep entry (OH:1471) | TEST-125 C/C2 (12 offsets); C2 failed with late refusal undone |
| RV-005 | 2026-11-14 → 2026-12-01 | m_canfd_top, m_canfd_safe | P1 | CAN-domain safety stop could not meet one-edge bound; `o_init_set_can` unconnected (RV:160-166) | → local retained stop `reg_local_stop`, `w_init_eff_can`; pin recessive 2 CAN clocks after event (OH:1471; RV:750) | TEST-127 `tb_sys_rvstop`; undo run: not listed |
| RV-008 | 2026-11-14 → 2026-12-01 | m_canfd_top | P1 | Handler address rejections did not set `ram_flt` (RV:196-202) | Only MRAM event fed bit 21 → `w_ram_fault_cause` OR (OH:1471) | TEST-125 E; failed with fix undone |
| RV-009 | 2026-11-14 → 2026-12-01 | m_canfd_irq, m_canfd_top | P2 | Injection worked with `PARA_CANFD_IRQ_INJ_EN`=0 (RV:208-214) | No build gate in irq → parameter gates the three banks (OH:1471) | TEST-126 both builds; undo run: not listed |
| RV-010 | 2026-11-14 → 2026-12-01 | m_canfd_top | P1 | CAN-domain permission read directly by BUS-domain TXH (RV:220-226) | Missing synchronizer → `u_canfd_sync_bit_txperm` (CDC-018) (OH:1471) | Structural scan `lint/structural_checks_20261201.md` (RV:765); TEST-125 |
| RV-011 | 2026-11-14 → 2026-12-01 | m_canfd_top, m_canfd_pwr | P1 | Clock-stop ack while BUS store still active (RV:232-238) | Ack from CAN conditions only → BUS register AND `w_bus_quiet` (OH:1471) | TEST-125 B; failed with fix undone |
| R6 = F-3 (BK) | 2026-11-09 (suspected) → 2026-12-01 (OPEN DEC-171) and 2026-11-30 (BK DEC-163) | m_canfd_bsp | [assessed: protocol violation] | Classic CRC error flag one bit late: 6075 ns instead of 4000 ns from ACK slot (RV:759) | Transition at first EOF sample → at ACK delimiter sample (OH:1471); merged form `w_crc_flag_start` from BK incl. F-10 (MA:32) | TEST-125 G; **printed old 6075 ns with fix undone**; BK `tb_bsp_iso_rx` "RX cc_crc_active" before/after (BR:79) |
| R10 | 2026-11-09 → 2026-12-01 | m_canfd_top | [assessed: protocol violation] | TDC used with m > 2 (RV:432) | No m qualification → `w_tdc_ena_eff` (OH:1471) | TEST-125 H; failed with fix undone |
| R9 | 2026-11-09 → 2026-12-01 | m_canfd_eml | [assessed: safety] | Counter mirror shared next-state logic; FMEDA assumed 99 % (RV:431) | → mirror has own next-state copy; no FMEDA credit claimed (OH:1471) | `tb_sys_safev`, `err`, `boff`, `dcls` pass; undo run: none |
| tx_pause | 2026-11-14 → 2026-12-01 | m_canfd_txpause (new), m_canfd_top | [assessed: robustness] | CSR field `tx_pause` had no consumer (RV:254) | → `m_canfd_txpause`, CDC-019, REQ-FUNC-021 (OH:1471) | TEST-125 F (+4000 ns); failed with fix undone |

### P8. ISO review of the BSP in BK, 2026-11-30 → 2026-12-01 (BK DEC-163)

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

### P9. F-16 from random system seeds (BK), 2026-12-01 → commit 2026-12-02

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| F-16 (BK) / BK DEC-164 | 2026-12-01 → 2026-12-01 (commit 337aa8c 2026-12-02) | m_canfd_bsp, m_canfd_btl, m_canfd_top | [assessed: data loss] | Error flag sent at data bit rate fell in transmitter's ACK slot; frame lost; `tb_sys_rand_big` seed 5 iteration 85 (BR:90) | No return to nominal timing → `o_rate_err_nom` → `i_rate_err_nom` (BH:5799) | `tb_sys_fderr` SYS-F-ERR 404 checks, **fails on old RTL** (BH:5799); seeds 1-8 pass; seed-2 hang attribution "an inference" (BR:104) |

### P10. F-7, F-8, ELAB-395, dom_stk (BK), 2026-12-02 (commit 337aa8c)

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| F-7 (BK) / BK DEC-165 | 2026-11-30 (BR:48, kept open by decision) → 2026-12-02 | m_canfd_bsp | Low (BR:48) | ESI bit of Tx element ignored (gateway could not forward ESI) (BH:5800) | → `reg_tx_esi` latched at acceptance (BH:5800) | `tb_sys_esi` SYS-F-ESI 159 (note-rel:34); old-RTL run: unknown |
| F-8 (BK) / BK DEC-166 | 2026-11-30 (BR:50) → 2026-12-02 | m_canfd_bsp | [assessed: protocol violation] | Dominant bit in delimiter bits 2..7 not a form error (BH:5801) | Replaces R3 choice → form error, TEC +8 (BH:5801) | `tb_sys_delerr` A/B/C; **mutant without F-8 fails A/B** (note-rel:32) |
| ELAB-395 / BK DEC-167 | 2026-12-02 → 2026-12-02 | m_canfd_tt, m_canfd_txh, m_canfd_ts, m_canfd_pn | [assessed: robustness] | Latch without `TT_EXTSYNC_EN`; with it ECS/SGT done stuck at 1; registers without load path in other builds (BH:5802) | `reg_ecs_clear`/`reg_sgt_clear` set-only → one-clock pulses; load paths in every build (BH:5802) | unit `tt_extsync` **fails on old RTL** (9 done pulses); `dead_reg_check.py` 106 → 0 findings over 35 configurations (BH:5802) |
| dom_stk / BK DEC-168 | 2026-12-02 → 2026-12-02 | m_canfd_bsp | [assessed: cosmetic] | `dom_stk` never cleared; found by new set-only register rule check (BH:5803) | Only set → clears at first recessive sample (BH:5803) | `tb_sys_delerr` case D; **mutant without the clear fails D** (note-rel:32) |

### P11. Merge into OPEN, 2026-12-03 (commit bb84fff)

No new RTL defect is recorded. Recorded facts: base e78e31a; bsp 2 conflicts (CRC flag), btl 1, top 1, txh 2 (MA:44); SM-12 (`!w_key_bad`) added again to the BK TXH rewrite (MA:34; GO); `dead_reg_check` 36 configurations 0 findings, "the pre-merge RTL gives 24 in 2 configurations" (GO), i.e. the ELAB-395 class was also present in OPEN before the merge; a mutant without `!w_key_bad` is detected (GO). Not done at the commit: full regression, "mutation runs of the BK fixes", HDS DEC rows (GO).

### P12. Independent bus monitor and TBD-076, 2026-12-03

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| TBD-076 / DEC-173 | 2026-12-03 → 2026-12-03 | m_canfd_bsp, m_canfd_stuf | [assessed: protocol violation] | Pending frame did not join the next arbitration when another node's SOF came first (cases A and B); priority inversion; N0 lost all 4 rounds of B8 (OH:4616); found by reference node of DEC-172 | Readiness only in IDLE/INTEG (`w_tx_frame_ready_common`), `w_tx_start` only in IDLE with `i_tx_point`, hard sync gives no tx point, `w_rx_sof_start` cleared `reg_tx_role` (OH:4616) → `w_tx_frame_ready_base`, `w_tx_join`, `i_tx_seed_sof` (OH:1473) | TEST-128 `tb_sys_bfm`/`bfm5`; **B3 and B8 failed before the change** (OH:1473); 18 other failing builds fail identically pre/post (TC) |

### P13. Triage of the failing system builds, 2026-12-04

| ID | Dates | Mod | Sev | Symptom; detection | Root cause → fix | Guard; old-RTL evidence |
|---|---|---|---|---|---|---|
| TBD-077 / DEC-174 | 2026-12-04 → 2026-12-04 | m_canfd_btl | [assessed: protocol violation] | A transmitting node did not present the next bit after a resynchronization in PHASE_SEG2 with a phase-error magnitude <= SJW; in `tb_sys_txcd` N0 (clock 0.3 % slow) entered ERR_FLAG in the bit after a stuff bit instead of losing arbitration, and its flag broke the frame of N1 ("six equal bits at wire bit 11") (TR; OH:4617); found by the triage of the 18 failing builds | The SEG2 restart of `p_ff_btl_state` reloaded the bit counter without `reg_tx_point`; HDS 10.6.4 specified the restart without `tx_point`, in conflict with REQ-BTL-006 (OH:195; OH:4617) → `reg_tx_point <= 1` in the edge clock of that restart; HDS 10.6.4/10.6.5 updated (OH:1474) | TEST-129 `tb_btl_osc` (`btl_osc_*`, one `tx_point` per sample interval); **with the fix removed the four builds with a faster transmitter fail** (54, 69, 69, 7 intervals) (OH:1474; OH:3733) |

## 4. DEC and TBD rows that are not RTL bug fixes

**OPEN DEC rows.**

- **RTL bug fix (in section 3):** DEC-088, 104, 106, 110 (items 1, 4), 112 (ttb_miss wiring only), 114, 116, 117, 118, 119, 120, 122, 125, 126, 127, 128, 129, 131, 133, 134, 135, 138, 141, 142, 151, 155, 156, 158, 161, 163 (TBD-073 part only), 171, 173, 174.
- **Design decision:** DEC-001-003, 005-007, 009-013, 015, 018, 020, 022, 024-047, 059, 060, 063-065, 068, 069, 071-087, 090-103, 107, 108, 109, 110 (rest), 111, 112 (rest), 113, 160 (backup time master built, closes the feature gap TBD-071); DEC-081 superseded by DEC-104.
- **Spec clarification / deviation:** DEC-175 (review finding CANFD-RTL-001, pin dominant for the rest of the bit in which bus-off is reached; designer's choice (a) 2026-12-04: bus-off takes effect at the next transmit point, HDS clarified, no RTL change, OH:1475 — not counted), DEC-004, 008, 014, 021, 023, 048, 061, 062, 089, 105 (bit-time totals relaxed from 80/25 to 641/385 tq; ISO allows the cap, OH:1405; RV:596; review found "5 of 8 cases failed before", RV:661, but the source does not call it a defect), 157 (accepted deviation from ISO 6.6.19), 162 (workbook descriptions).
- **Safety feature:** DEC-016, 049-058, 066, 148, 163 (SM-12/13/14/16), 164 (SM-03/07; a first in-development version of the register parity re-took parities after any write and "accepted a flipped bit as the new reference", fixed before release, OH:1464 — not counted), 165, 166, 167, 168, 169 (synchronizer moved out of the lockstep core; architecture rule, not counted), 170.
- **Verification environment (tests built, no RTL change or defects tracked in TBD rows):** DEC-017, 019, 067, 070, 115, 121, 123, 124, 130, 132, 136, 137, 139, 140, 143, 144, 145, 146, 147, 149, 150, 152, 153, 154, 159, 172. Testbench defects recorded in them: `can_bus.sv` counted the dominant level before reset as a frame (OH:1416); reference node SOF before end of intermission and two B7 test defects (OH:1472); BK `can_bus.sv` frame counter saturated at 255 (BR:102); BK S-2 "was a test artifact" (note-rel:30).

**OPEN TBD rows.** RTL bugs (section 3): TBD-034-059, 061-066, 068, 069, 070, 072, 073, 076, 077. Not RTL bugs: TBD-001-033 (decisions, verification backlog, implementation alignment), TBD-060 (safety mechanisms without detectors; built in DEC-163..168), TBD-067 (Watch-trigger semantics; spec clarification with RTL change in DEC-156 item 5), TBD-071 (backup master not implemented; feature gap, built in DEC-160; RV-006 is its status part), TBD-074 (DCLS cost option), TBD-075 (workbook text).

**Integration gaps recorded but not counted as defects:** DEC-113 "before this step `u_cdc.o_event_bus[18]` had no producer, so the bus-off INIT request of DEC-110 was dead" (OH:1413) — found while the top was still being wired with placeholder nets; RV-007 (detector traceability, = TBD-060).

**BK DEC rows:** BK DEC-163..168 all RTL bug fixes (section 3, P8-P10).

## 5. Per-phase statistics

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

The counts were computed from the CSV of section 7. Phase P4 count check: DEC-116, DEC-117, DEC-118 (3), TBD-034 (3), TBD-035 to TBD-042 (8), DEC-129 (2), TBD-043 (2), TBD-044 to TBD-059 (16) = 36. P8: S-1, F-1, F-4, F-5, F-6, F-9, F-10, F-11, F-12, F-13, F-14, F-15 = 12. Stated severities (High/Medium/Low, P1/P2) are recorded per row in section 3; the category column is the compiler's classification for all rows so that the chart has one scale.

## 6. Observations from the sources (not new findings)

- Several fixes changed behavior that an earlier fix had set: R3 (2026-11-09) was replaced by F-8 (2026-12-02, BH:5801); F-14 introduced F-15 the next day (BH:5798); the R7 fix covered the receiver side only, and the transmitter side was TBD-076 (OH:4616).
- Unit tests repeatedly passed where the integrated design failed because unit benches drove a signal by hand: TDC history (OH:1418), clock-stop `i_bus_idle` (OH:4593), wprot access phase only (OH:4594), BSP/EML bus-off pair (OH:4576).
- Open at the latest source date: 18 of 62 system builds fail on 2026-12-04 after DEC-174, the same 18 as on 2026-12-03 (TC; OH:1473; TR). The triage (TR) traces 17 to testbench or test faults (TT reference messages not in the scoreboard, undeclared faulty frames, monitor without a declared-abort window, broken debug copies); these are not counted as RTL bugs. In `txcd` it found TBD-077 (counted in P13); after DEC-174 `txcd` fails only on two faults of the test (rwi write of `TXB_REQ`, parity flip after the selection; results in `tests_results_20261204.md`).

## 7. Chart data

```csv
phase,date_fixed,bug_id,module,category
P1,2026-11-09,R1,m_canfd_bsp,robustness
P1,2026-11-09,R2,m_canfd_bsp,protocol violation
P1,2026-11-09,R3,m_canfd_bsp,protocol violation
P1,2026-11-09,R5,m_canfd_bsp;m_canfd_eml,protocol violation
P1,2026-11-09,R7,m_canfd_bsp,protocol violation
P1,2026-11-09,R8,m_canfd_eml,protocol violation
P2,2026-11-11,F1(11-11),m_canfd_btl,protocol violation
P2,2026-11-11,F2(11-11),m_canfd_bsp;m_canfd_stuf,protocol violation
P2,2026-11-11,F3(11-11),m_canfd_stuf;m_canfd_bsp,cosmetic
P2,2026-11-11,F4(11-11),m_canfd_bsp,protocol violation
P2,2026-11-11,F8(11-11),m_canfd_bsp,protocol violation
P2,2026-11-11,F5(11-11)/DEC-104,m_canfd_tdc;m_canfd_btl;m_canfd_bsp;m_canfd_top,protocol violation
P2,2026-11-11,F9(11-11)/DEC-106,m_canfd_stuf,protocol violation
P2,2026-11-11,F10(11-11)/DEC-106,m_canfd_bsp,protocol violation
P2,2026-11-11,F11(11-11)/DEC-106,m_canfd_bsp,protocol violation
P2,2026-11-11,F12(11-11)/DEC-106,m_canfd_bsp,protocol violation
P2,2026-11-11,F13(11-11)/DEC-106,m_canfd_bsp,protocol violation
P3,2026-11-11,DEC-110(1),m_canfd_top,robustness
P3,2026-11-11,DEC-110(4),m_canfd_irq,robustness
P3,2026-11-11,DEC-112(ttb_miss),m_canfd_top,robustness
P3,2026-11-11,DEC-114(1),m_canfd_top,safety
P3,2026-11-11,DEC-114(2),m_canfd_top,robustness
P3,2026-11-11,DEC-114(3),m_canfd_top,robustness
P3,2026-11-11,DEC-114(4),m_canfd_top,safety
P4,unknown(2026-11-11..12),DEC-116,m_canfd_rxh,data loss
P4,unknown(2026-11-11..12),DEC-117,m_canfd_rxh,data loss
P4,unknown(2026-11-11..12),DEC-118(1),m_canfd_bsp;m_canfd_top,protocol violation
P4,unknown(2026-11-11..12),DEC-118(2),m_canfd_bsp,protocol violation
P4,unknown(2026-11-11..12),DEC-118(3),m_canfd_bsp,protocol violation
P4,2026-11-12,TBD-034a/DEC-119,m_canfd_btl,protocol violation
P4,2026-11-12,TBD-034b/DEC-119,m_canfd_bsp,protocol violation
P4,2026-11-12,TBD-034c/DEC-119,m_canfd_bsp,protocol violation
P4,2026-11-12,TBD-035/DEC-120,m_canfd_bsp;m_canfd_btl;m_canfd_top,protocol violation
P4,2026-11-12,TBD-036(R4)/DEC-122,m_canfd_bsp,protocol violation
P4,2026-11-12,TBD-037/DEC-122,m_canfd_bsp,protocol violation
P4,2026-11-12,TBD-038/DEC-125,m_canfd_bsp,protocol violation
P4,2026-11-13,TBD-039/DEC-126,m_canfd_bsp;m_canfd_eml;m_canfd_top,protocol violation
P4,2026-11-12,TBD-040/DEC-125,m_canfd_txh,robustness
P4,2026-11-13,TBD-041/DEC-128,m_canfd_bsp,protocol violation
P4,2026-11-13,TBD-042/DEC-127,m_canfd_bsp,data loss
P4,2026-11-13,DEC-129a,m_canfd_bsp;m_canfd_btl;m_canfd_top,protocol violation
P4,2026-11-13,DEC-129b,m_canfd_bsp,protocol violation
P4,2026-11-14,TBD-043a/DEC-131,m_canfd_bsp,protocol violation
P4,2026-11-14,TBD-043b/DEC-131,m_canfd_bsp,protocol violation
P4,2026-11-14,TBD-044/DEC-133,m_canfd_ts,data loss
P4,2026-11-14,TBD-045/DEC-133,m_canfd_ts,data loss
P4,2026-11-14,TBD-046/DEC-134,m_canfd_ts,data loss
P4,2026-11-14,TBD-047/DEC-135,m_canfd_ts,robustness
P4,2026-11-14,TBD-048(RV-003)/DEC-138,m_canfd_pwr;m_canfd_bsp,protocol violation
P4,2026-11-14,TBD-049/DEC-138,m_canfd_pwr;m_canfd_top,robustness
P4,2026-11-14,TBD-050/DEC-138,m_canfd_pwr;m_canfd_top,robustness
P4,2026-11-14,TBD-051/DEC-138,m_canfd_wake;m_canfd_pwr,robustness
P4,2026-11-14,TBD-052/DEC-138,m_canfd_wake,robustness
P4,2026-11-14,TBD-053/DEC-138,m_canfd_pwr,robustness
P4,2026-11-14,TBD-054/DEC-138,m_canfd_wprot,safety
P4,2026-11-14,TBD-055/DEC-138,m_canfd_pwr,robustness
P4,2026-11-14,TBD-056/DEC-141,m_canfd_txh;m_canfd_irq;m_canfd_top,robustness
P4,2026-11-14,TBD-057/DEC-141,m_canfd_safe,safety
P4,2026-11-14,TBD-058/DEC-141,m_canfd_wprot,safety
P4,2026-11-14,TBD-059/DEC-142,m_canfd_wprot,robustness
P5,2026-11-16,TBD-061/DEC-151,m_canfd_tt,robustness
P5,2026-11-16,TBD-062(RV-001)/DEC-151,m_canfd_top,protocol violation
P5,2026-11-16,TBD-063/DEC-151,m_canfd_tt,robustness
P5,2026-11-16,TBD-064/DEC-151,m_canfd_txh,protocol violation
P5,2026-11-16,TBD-065/DEC-151,m_canfd_txh,data loss
P5,2026-11-16,TBD-066/DEC-151,m_canfd_tt,robustness
P5,2026-11-17,TBD-068/DEC-156,m_canfd_tt,protocol violation
P5,2026-11-17,DEC-156(4),m_canfd_tt,robustness
P5,2026-11-17,TBD-069/DEC-155,m_canfd_tt,robustness
P5,2026-11-17,TBD-070/DEC-158,m_canfd_tt,robustness
P5,2026-11-18,TBD-072/DEC-161,m_canfd_bsp,protocol violation
P6,2026-11-18,TBD-073/DEC-163(OPEN),m_canfd_top;m_canfd_dma,robustness
P7,2026-12-01,RV-002/DEC-171,m_canfd_top,robustness
P7,2026-12-01,RV-004/DEC-171,m_canfd_pwr;m_canfd_top,robustness
P7,2026-12-01,RV-005/DEC-171,m_canfd_top;m_canfd_safe,safety
P7,2026-12-01,RV-008/DEC-171,m_canfd_top,robustness
P7,2026-12-01,RV-009/DEC-171,m_canfd_irq;m_canfd_top,robustness
P7,2026-12-01,RV-010/DEC-171,m_canfd_top,robustness
P7,2026-12-01,RV-011/DEC-171,m_canfd_top;m_canfd_pwr,robustness
P7,2026-12-01,R6(=F-3 BK)/DEC-171,m_canfd_bsp,protocol violation
P7,2026-12-01,R10/DEC-171,m_canfd_top,protocol violation
P7,2026-12-01,R9/DEC-171,m_canfd_eml,safety
P7,2026-12-01,tx_pause/DEC-171,m_canfd_txpause;m_canfd_top,robustness
P8,2026-11-30,S-1/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-1(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-10(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-4(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-5(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-6(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-9(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-11(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-12(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-13(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-11-30,F-14(BK)/BK-DEC-163,m_canfd_bsp,protocol violation
P8,2026-12-01,F-15(BK)/BK-DEC-163,m_canfd_bsp,robustness
P9,2026-12-01,F-16(BK)/BK-DEC-164,m_canfd_bsp;m_canfd_btl;m_canfd_top,data loss
P10,2026-12-02,F-7(BK)/BK-DEC-165,m_canfd_bsp,protocol violation
P10,2026-12-02,F-8(BK)/BK-DEC-166,m_canfd_bsp,protocol violation
P10,2026-12-02,ELAB-395/BK-DEC-167,m_canfd_tt;m_canfd_txh;m_canfd_ts;m_canfd_pn,robustness
P10,2026-12-02,dom_stk/BK-DEC-168,m_canfd_bsp,cosmetic
P12,2026-12-03,TBD-076/DEC-173,m_canfd_bsp;m_canfd_stuf,protocol violation
P13,2026-12-04,TBD-077/DEC-174,m_canfd_btl,protocol violation
```

Dates in the CSV are fix dates in the source copy where the fix was made; the BK fixes (P8-P10) reached the OPEN copy on 2026-12-03 with commit bb84fff (GO). Fixes before 2026-11-16 were made in the earlier location `common_rtl/012_CAN_Controller`, moved to `VLSIT_OPEN_IP_CORE/016_CAN_Controller` on 2026-11-16 (note-rel:11).

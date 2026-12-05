# Triage of the 18 failing builds of the system regression (2026-12-04)

Scope: the 18 builds of `verification/env/system_tests.txt` that failed in the regression of 2026-12-03 (suites `system_suite_20261203T150007_*`, list in `research/tbd076_pre_fix/regression_compare_20261203.md`). Pass rule of `run_system.py`: `TB PASS: N checks, 0 errors`, no `TB FAIL`, `BUSMON fail=0`, `BUSMON-SB unmatched=0`.

Nothing in the RTL, the testbench or the HDS was changed by the triage itself (sections 1 to 4). The BTL fix was applied afterwards on the designer's order (section 5). One test (txcd) was rerun with a temporary debug copy (`tb_sys_txcdx`, kept here as `tb_sys_txcdx_debug.sv.txt`; the copy and its run folders were deleted from `verification/`). The other verdicts come from the logs of 2026-12-03 and from reading the tests and the RTL.

## 1. Result

| Group | Builds | Failing check | Verdict | Fault in |
|---|---|---|---|---|
| A | tt, ttm, ttw, ttb, ttn, trgp, ttg, ttr, san (9) | BUSMON-SB unmatched: every unmatched frame has identifier 0x000 or 0x001 and DLC 1 (tt 27, ttm 8, ttw 7, ttb 13, ttn 13, trgp 10, ttg 15, ttr 12, san 5) | These are the TT reference messages that the hardware builds from `R_TT_REF` (REQ-TT-003), not from a Tx element of the message RAM, so the bus scoreboard has nothing to match them with. No test declares them (`sb_allow_unmatched` is never called). | Testbench (scoreboard) |
| B | e2e, dcls, dcls with DCLS_HELD_N=1 (3) | BUSMON-SB unmatched: identifiers 0x123 (E0), 0x130 (E1), 0x131 (E2), 0x146 (D5) | Exactly the cases in which the test flips a bit of the Tx path on purpose; the frame on the wire then matches no Tx element. "not acknowledged" in the FAIL text comes from the scoreboard running at CRC time. Payload not dumped: strong inference, not proven bit by bit. | Testbench (no per-case declaration) |
| C | initx, rvstop (2) | BUSMON: edge in the middle of a bit (phase error), stuff error | The node stops in the middle of a frame on INIT or on the safety stop reaction, as REQ-ERR-007 requires. The monitor can excuse coding violations (`allow`) but excuses structural and edge-timing checks only while the bus is forced (`can_bus_monitor.sv:143-149`); a declared abort is not excused. | Testbench (monitor mechanism) |
| D | dmad, sand, ttx0 (3) | Own TB checks (and SB for sand, ttx0) | Debug copies of dma, san and ttb with shortened or removed waits (dmad waits 10 us after INIT where bus integration needs about 22 us; its sibling waits 60 us). The siblings pass their own checks. | Test (broken debug copies) |
| E | txcd (1) | BUSMON "six equal bits at wire bit 11" and three TB checks | Three causes, one of them an RTL defect (section 2). | RTL + test |

Total 9 + 3 + 2 + 3 + 1 = 18. Only txcd shows a design defect.

## 2. txcd

The test (`verification/tests/system/tb_sys_txcd.sv`, `-DSAF_MASK_N=2304`) has three failing expectations.

1. Buffer 2 (identifier 0x050 of N0) is never sent. The test writes `TXB_REQ = 0x3` at about 145 us. `cfd_txb_req` is rwi: a software write replaces the whole value (`rtl/csr/m_vlsit_csr_canfd.sv:4622-4624`), so the write removes the request of buffer 2. Test fault.
2. Buffer 0 is sent although the test expects it to be blocked by its parity flip. TXH selected buffer 0 at 179.3 us, before the flip, and re-offers the selected frame after each arbitration loss, as DEC-091 specifies (HDS:2189, 4497). Test fault (the flip must come before the selection).
3. N0 sends an error flag in the arbitration field of a frame of N1 and the monitor reports six equal bits. **RTL defect**, described below.

### 2.1 Trace

Evidence: `txcd_debug_trace.txt` (times in ps). N0 clock half period 12.5375 ns, N1 12.5 ns (`sys_env.svh:14-18`), so N0's bit is about 0.3 % longer.

| Time (us) | Event at N0 |
|---|---|
| 126.988 | Pin edge of N1's SOF; N0 is IDLE with a held Tx record |
| 128.803 | SOF sample point, `w_tx_join` = 1 (DEC-173): N0 becomes transmitter |
| 129.054 ... 135.072 | Transmit points of ID10..ID7 (dominant), stuff run 1..4 |
| 137.078 | Transmit point: dynamic stuff bit (recessive), `ladv` = 0 |
| 138.833 | Sample: stuff bit, wire recessive, no error |
| 138.988 | N1 starts its next bit (dominant); edge reaches N0 in its PHASE_SEG2 |
| (139.08 expected) | **No transmit point** |
| 140.814 | Sample: state ID_A, `reg_tx_adv` = 0 (stale from the stuff bit), sent recessive, wire dominant: `w_tx_bit_err` = 1, `w_arb_loss` = 0 |
| 141.065 | First transmit point after the error: state ERR_FLAG |

Without the missing transmit point N0 would have sent ID6 = 1 (logical bit, `reg_tx_adv` = 1) and lost arbitration at 140.814 (`m_canfd_bsp.sv:868`).

### 2.2 Root cause

`rtl/m_canfd_btl.sv`, process `p_ff_btl_state`, case `ENUM_SEG_2`: when the phase error is negative with magnitude <= SJW (`w_seg2_err < w_sjw_plus1`), the cell restarts (`reg_t <= w_sync_t`) and `reg_tx_point` is not set. The transmit point is produced only at the normal end of the cell (`reg_t >= w_cell_end`). After such a restart the node starts a new bit without presenting it: the pin keeps the previous bit for one more bit time and `reg_tx_adv`, `reg_tx_bit_sent` stay stale for the next sample.

The RTL follows the HDS: the pseudo-code of 10.6.4 (`restart: t = 0 ...`, no `tx_point`) and the decision table ("PHASE_SEG2, magnitude <= sjw, Restart"). The HDS is in conflict with REQ-BTL-006 of the same HDS ("`tx_point` shall be a one-clock strobe at the start of SYNC_SEG of the next bit") and with the CAN specification: a resynchronization with |e| <= SJW has the effect of a hard synchronization, and after a hard synchronization the bit time restarts with SYNC_SEG (Bosch CAN 2.0, bit timing section, `reference/md_doc/vlsit_can_bosch_can_spec_2_0.md:1779, 1820-1823` of the microspec skill). For the SEG2 case the restart is the start of the next bit, so its transmit point is due. The SEG1 case (positive error) is different: the transmit point of that bit was already given at the end of the previous cell, so no second one is due.

When it happens: a node that transmits sees a recessive-to-dominant edge of another node inside its PHASE_SEG2 within SJW, i.e. a faster competitor during arbitration (or the ACK edge of a faster receiver, where the effect is masked because the ACK slot and the CRC delimiter are both recessive for the transmitter and the ACK state has no bit check). In txcd it became visible because the edge followed a stuff bit; after a logical recessive bit the stale `reg_tx_adv` = 1 would have produced the right arbitration loss by chance.

Why no other test shows it: no unit test checks `tx_point` (`tb_btl_edge.sv:9` says so); the system tests have the same clock offsets but this sequence (slow N0 transmitting, edge of a faster node in PHASE_SEG2 right after a stuff bit) appears only in txcd. The join path of DEC-173 made N0 a transmitter here; it is not the cause. The pre-DEC-173 run of txcd also failed with four FAIL lines of the same kinds; its run folder is gone, so whether the mechanism was the same is not known.

### 2.3 Fix (proposed here; applied 2026-12-04 on the designer's order as DEC-174, see section 5)

- RTL: in the `ENUM_SEG_2` restart branch of `m_canfd_btl.sv` add `reg_tx_point <= 1'b1;` (the edge clock is the first clock of SYNC_SEG, as for the normal end of the cell). The hard-synchronization branch and the SEG1 restart stay without a transmit point.
- HDS 10.6.4: pseudo-code and decision table: the SEG2 restart gives `tx_point`; a new DEC row and TBD.
- Tests: a unit case in a BTL test (edge in PHASE_SEG2 with |e| = 1 ... SJW, expect one `tx_point` in the edge clock and exactly one per bit); a system case with a slower node that loses arbitration in the bit after a stuff bit (txcd with items 1 and 2 corrected covers it).

## 3. Proposed testbench and test changes (applied 2026-12-05 on the designer's order as DEC-176, see section 6)

| Group | Change |
|---|---|
| A | Bus scoreboard: match TT reference messages by identifier and DLC against `R_TT_REF` of the time master (or a per-identifier declaration), instead of the all-or-nothing `sb_allow_unmatched` |
| B | Per-frame declaration of the intended faulty frames (identifier and test case) in e2e and dcls |
| C | Monitor: a declared abort window (node and time) that also excuses the edge-timing and structural checks of the aborted frame |
| D | Remove dmad, sand and ttx0 from `system_tests.txt` (or restore the waits of their siblings) |
| E | txcd: write `TXB_REQ = 0x7` (keep buffer 2), flip the parity of buffer 0 before TXH selects it; plus the RTL fix of 2.3 |

## 4. Not checked

- Groups A to D were not rerun; their verdicts rest on the logs of 2026-12-03 and on reading the code.
- Group B: the wire payload of the unmatched frames was not compared bit by bit with the flipped Tx data.
- The RTL fix of 2.3 was not tried at the time of sections 1 to 4; it was tried afterwards (section 5).
- Other places where a missing transmit point can matter (error and overload flags started after a SEG2 restart, FD frames) were not analysed.

## 5. Resolution and results (2026-12-04, after the triage)

Designer's order: "đồng ý, sửa BTL rồi chạy lại 62 build". Only the RTL fix of 2.3 was applied; the testbench and test changes of section 3 were not applied.

### 5.1 Change

| Item | Change |
|---|---|
| RTL | `rtl/m_canfd_btl.sv`, `p_ff_btl_state`, branch `ENUM_SEG_2`, restart with magnitude <= SJW: `reg_tx_point <= 1'b1;` (DEC-174). Hard synchronization and the PHASE_SEG1 restart unchanged |
| HDS | 10.6.4 pseudo-code and decision table, 10.6.5 text, TEST-104 expected result; new rows DEC-174, TBD-077 (closed by DEC-174), TEST-129 |
| Unit test | `verification/tests/unit/tb_btl_osc.sv`: from the SOF sample of each frame on, exactly one `tx_point` between two successive sample points (hard-synchronization intervals excluded); PASS needs 0 errors and at least one checked interval |

### 5.2 Results

| Run | Result | Evidence |
|---|---|---|
| `tb_btl_osc`, 8 builds, original RTL | The four builds with a faster transmitter fail the new check (54, 69, 69 and 7 intervals without exactly one `tx_point`); the four with a slower transmitter pass | runs of 2026-12-04 (folders deleted; numbers in DEC-174) |
| `tb_btl_osc`, 8 builds, with DEC-174 | 8 of 8 pass, 0 intervals in error | unit regression below |
| Unit regression `run_regression.py` | 51 of 51 pass | `unit_regression_postfix.log` |
| System suite, 62 builds | 44 pass, 18 fail: the same 18 builds as on 2026-12-03 | `system_suite_postfix.log`; suite `verification/sim/system_suite_20261204T142029_684148Z` |
| FAIL lines of the 18 builds compared with 2026-12-03 (numbers removed) | 17 builds: same kinds and numbers of FAIL lines. `txcd`: different (below) | `compare_20261203_20261204.txt`, script `compare_suites.py` |
| `tb_sys_bfm`, `tb_sys_bfm5` | both pass, 4446 checks each; monitor 0 findings, scoreboard all frames matched (127 and 128) | `bfm_postfix.log`, `bfm5_postfix.log` |

`tb_sys_txcd` after DEC-174 (run `tb_sys_txcd_20261204T163703_669450Z`):

| Check | 2026-12-03 | 2026-12-04 |
|---|---|---|
| Bus monitor | FAIL: six equal bits at a wire bit (N0 error flag in the arbitration field of N1) | 0 findings: 7 frames, all valid, no error frame |
| Bus scoreboard | not the failing check | 7 of 7 frames matched |
| 1 frame 0x050 of buffer 2 | FAIL (0 frames) | pass |
| Both buffers of N0 in the key cache (precondition) | pass | FAIL |
| `txc_par` set after one flipped bit | pass | FAIL (probably a consequence of the precondition: the flipped entry is not a valid cache entry; not traced) |
| 0 frames 0x100 of the buffer with the wrong key | FAIL (1 frame) | FAIL (1 frame) |

The RTL defect of 2.2 no longer shows: N0 loses the arbitration instead of sending an error flag, and the monitor finds nothing. The remaining three FAIL lines are checks of the test scenario. Inference, not traced: with the arbitration now lost correctly the frames of N1 and buffer 2 end at different times than before, so TXH moves buffer 0 to the frame engine before both entries are in the key cache; this is the selection-timing fault of item 2 in section 2 (the parity flip must be placed before TXH selects the buffer), and the rwi write of item 1 still drops a request. The test fix of section 3, group E, is still needed.

### 5.3 Not checked after the change

- The cause of the new precondition failure of `txcd` was inferred from the test and the result lines, not traced in a waveform.
- Error and overload flags that start after a PHASE_SEG2 restart, and FD frames, were not analysed separately; they are covered only by the builds of the suite that passed.
- No formal proof, synthesis or gate count of the change.
- `tb_sys_rand_big` was not run.

## 6. Resolution of section 3 (2026-12-05, DEC-176)

The designer ordered on 2026-12-05 the changes of section 3, groups A to E. No RTL was changed. Committed in `926a0c5` (merged `3bab4e9`); the results below were measured after that commit, on the same files.

### 6.1 Changes

| Group | Change | Files |
|---|---|---|
| A | Scoreboard declaration with a content rule: `sb_declare_tt_ref(ref_id, rdlc, ncycles, why)` accepts, after the declaration, a Classic base frame with identifier bits [10:3] = `ref_id[10:3]`, not RTR, DLC = rdlc, byte 0 bit 6 = 0, Cycle_Count < ncycles, other bytes 0 (REQ-TT-003). The nine TT builds declare ref_id 0, rdlc 1, 4 cycles | `sys_env.svh`; `tb_sys_{tt,ttm,ttw,ttb,ttn,trgp,ttg,ttr,san}.sv` |
| B | `sb_declare_corrupt(id, max_bits, why)` accepts a frame with that identifier whose header equals a Tx element and whose data differ in 1 to max_bits bits, until `sb_declare_close`; the test checks with `sb_decl_hits` that exactly one frame used it. `sb_allow_unmatched` is no longer used | `sys_env.svh`; `tb_sys_e2e.sv` (E0, E1, E2), `tb_sys_dcls.sv` (D5) |
| C | `bus.mon.abort(on, why)` excuses every finding of the frame in progress and of frames starting while it is on, and counts them | `can_bus_monitor.sv`; `tb_sys_initx.sv`, `tb_sys_rvstop.sv` (S1, S2) |
| D | dmad, ttx0, sand commented out of the list (files kept, header line "NOT IN THE REGRESSION"); 59 builds | `system_tests.txt`; `tb_sys_{dmad,ttx0,sand}.sv` |
| E | One `TXB_REQ` write of 0x7; identifier bit 2 of key-cache entry 0 flipped in the bus clock in which entries 0 and 1 are both valid (TXH re-offers after an arbitration loss and scans new requests only in IDLE, so the earlier "flip before selection" never met two valid entries); checks: parity event, frame of buffer 2 (0x006) sent, no frame 0x104 | `tb_sys_txcd.sv` |

### 6.2 Results

| Run | Result | Evidence |
|---|---|---|
| Builds of groups A to C and E (15 builds), first run | all pass except txcd (precondition "both entries valid" never met; analysis led to the E change above) | suites `system_suite_20261204T202256_530809Z`, `_202259_096229Z`, `_202301_127430Z` |
| Declared frames vs. unmatched frames of 2026-12-04 | equal in every build: tt 27, ttm 8, ttw 7, ttb 13, ttn 13, trgp 10, ttg 15, ttr 12, san 5, e2e 1+1+1, dcls 1 (both builds) | run.log `BUSMON-SB DECLARATION` lines |
| Abort-excused findings vs. monitor failures of 2026-12-04 | equal: initx 2, rvstop 3 | run.log `excused by the declared abort` lines |
| `tb_sys_txcd` with the E change | pass, 8 checks; frames 4 x 0x000, 0x050, 0x101; flip at 702146 ns | `tb_sys_txcd_20261204T210048_647430Z` |
| `tb_sys_txcd` against a mutant of `m_canfd_txh` (`!w_key_bad[w_idx]` replaced by 1 in the selection) | fails: 7 frames, a frame 0x104 is sent; caught by the new check and by the scoreboard (the old 0x100 check would not have caught it). RTL restored | scratch run (folder deleted) |
| Bus monitor qualification | pass: 384 rows, 77754 of 77754 flips detected | `busmon_qual_tbfix.log` |
| System suite, 59 builds | **59 pass, 0 fail**, 7844 checks; every build monitor fail=0, scoreboard unmatched=0 | `system_suite_tbfix_g{1,2,3}.log`; `research/doc_generators/tests_results_20261205.md` |
| `tb_sys_bfm`, `tb_sys_bfm5` | both pass, 4446 checks each; monitor 0 findings (129 and 130 frames, 3 excused by declared allowances each), scoreboard 127 of 127 and 128 of 128 matched | `bfm_tbfix.log`, `bfm5_tbfix.log` |

### 6.3 Not checked

- No negative qualification of the new declaration rules beyond the equal counts and the txcd mutant (for example a TT reference message with a wrong Cycle_Count, a corrupt frame with more than max_bits different bits, a finding outside the abort window).
- The level-2 TT reference message layout is not covered by `sb_declare_tt_ref` (all builds use level 1).
- The unit regression was not rerun (no RTL change since 2026-12-04).
- The DV specification still describes 62 builds (snapshot of 2026-12-04).
- `tb_sys_rand_big` was not run.

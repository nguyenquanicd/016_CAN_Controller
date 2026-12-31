# CAN FD Controller - bug report of the implementation review 2026-12-21, batch B6

| Item | Value |
|---|---|
| Document | `review/impl_2026-12-21/bug_fix/B6_bug_report.md` |
| IP | 016_CAN_Controller |
| Version | 1.2 |
| Date | 2027-01-01 |
| Status | 59 of 59 closed (2027-01-01) |
| Author | Claude (review), decisions by Nguyen Quan |

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-601 | No RTL-versus-model compare test and no assertions for the bit timing requiremen | High | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-602 | The assertions of the group (SVA-007, 015, 021, 026, 027, 028) do not exist | High | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-603 | No directed testbench carries TEST-040, TEST-050, TEST-064 and TEST-061; TEC/REC | High | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-604 | Frame-engine error counting in sleep is documented but not tested | Low | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-605 | Verification evidence for the MSG requirements is largely missing | High | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-606 | CFG-MIN and the parameter extremes are not covered by simulation (REQ-VER-002) | High | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-607 | No test selects the safety level presets | High | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-608 | Verification evidence for the TT requirements is thin | Medium | Testbench defect | Fix RTL | Fix RTL | Closed |
| BUG-609 | The RTL rule check fails on the current RTL (REQ-RTL-001) | High | Tool or flow issue | Fix RTL | Fix RTL | Closed |
| BUG-610 | RTL rule check fails with 266 errors and no waiver | High | Tool or flow issue | Fix RTL | Fix RTL | Closed |
| BUG-611 | Lint, rule-check, CDC and RDC evidence is older than the RTL | High | Tool or flow issue | Fix RTL | Fix RTL | Closed |
| BUG-612 | Bit1/bit0 error codes of LEC/DLEC are swapped against M_CAN | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-613 | A range fault at the Tx selection does not raise tx_can | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-614 | A merged TT window whose frame succeeded sets ttb_miss | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-615 | Encoding of cfd_tt_tmark.tm_src: the CSR description and the RTL (and DEC-159) disagree | Medium | Specification ambiguity | Update document | Update document | Closed |
| BUG-616 | Encoding of cfd_tt_clk.sws: the RTL does not follow the CSR description | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-617 | spec/regs_canfd.json lags the generated register block: cfd_ctrl.init_stp_en, init_bo_en, cfd_pn_cfg.pnf_upd missing, cfd_ctrl.init rw instead of rwi | Low | Specification defect | Update document | Update document | Closed |
| BUG-619 | FIFO get index stays on a buffer that left the FIFO without success, so a re-request overtakes older requests | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-620 | NumAct is limited to 17 bits: the level-2 drift compensation is rejected with gte for a fast slave with a large NumCfg | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-621 | A transmitter that loses the arbitration in the IDE bit continues with its own frame format | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-622 | A Classic transmitter that loses the arbitration to an FD frame reports a false stuff-count error | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-623 | A Classic frame received after a lost arbitration is stored with BRS = 1 | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-624 | A frame received after a lost arbitration is stored with old identifier, ESI and data bits | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-625 | cfg_fix does not show a value that software writes in the current INIT phase | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-626 | cfd_sts.pxe depends on the format of the last stored frame | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-627 | The transmitter loses its res bit when the edge from FDF to res comes early | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-628 | The interrupt causes tx_emp and rxb_new are never set | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-629 | No event when the node leaves bus-off, error passive or error warning | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-630 | A Classic-only node must program a legal data timing | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-631 | cfg_fix reads 1 after a hardware reset | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-632 | A write to one Tx request bit removes the pending requests of the other buffers | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-633 | The soft reset does not clear the interrupt flag hpm | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-634 | Software cannot wake the node up | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-635 | A software INIT cuts the frame on the bus | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-636 | cfd_ctrl.init reads 0 although the timing tuple was rejected | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-637 | An illegal data timing keeps the node in INIT although brse = 0 | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-638 | A requested overload flag starts one bit too late | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-639 | A wake acknowledge without a pending wake-up removes sleep_req and wakes the node | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-640 | An element with RTR = 1 is sent with zero data when PARA_CANFD_RTR_EN = 0 | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-641 | Rule 6 is not applied after an overload flag | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-642 | A transmitter reports a form error where it reads a wrong bit of its own | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-643 | A dominant ACK delimiter after a CRC error is counted as a form error | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-644 | A bit error in an overload flag sets no error code and no error interrupt | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-645 | A bit error in the own active error flag does not start a new flag | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-646 | Phase of an error at the CRC delimiter and at the BRS bit | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-647 | rbrs and resi change with a Classic frame | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-648 | The node integrates again after the bus-off recovery | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-649 | Overload request in the silent modes | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-650 | Wrong bit1/bit0 code of a bit error with the TDC | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-651 | REC does not fall in sleep | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-652 | No bus integration after a wake-up | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-653 | A sleep request inside a frame drops the frame with wake_bus = 1 | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-654 | cfd_ecnt.rec reads more than 127 | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-655 | Put index, free level and order of the Tx FIFO | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-656 | Indexes stay outside a smaller FIFO | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-657 | cfd_ttb_per repeats a frame without the time-triggered mode | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-658 | Busy of the soft reset falls before the requests are cleared | High | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-659 | A wake-up event in the clock of a wake_ack is lost | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-660 | Master_Ref_Mark of a level-2 reference message is older than its SOF | Medium | RTL defect | Fix RTL | Fix RTL | Closed |

## 2. Summary

**External bug report of 2026-12-30 (severity High): BUG-641 to BUG-659 are fixed (commit `bfc6e1e`) and BUG-660 is fixed (commit `651417c`); all are closed (2027-01-01).** The direct tests fail before and pass after the fix; lint shows no new message. The regression on the RTL with all these fixes passes: 232 of 232 unit tests, the elaboration of 35 parameter configurations, the clock and reset crossing check of 3 builds and 76 of 76 system runs with the assertions. After the last RTL change (BUG-660) the 110 unit tests of the frame engine, the time-triggered unit and the top and all system runs were run; the other 122 unit tests are from commit `bfc6e1e`, whose RTL is the same for their modules. `tb_sys_initovl` failed first in one check of the test: it read the full flag at the start of the overload flag, but HDS 10.7.7 tests it between the sample point and the transmit point. The check was corrected; the RTL was not changed. The rule check reports no new finding against the RTL before BUG-660; it still reports findings of the older RTL (119 errors with the present version of the checker), which are open.

| Item of the report | Bug | Result |
|---|---|---|
| CAN_11 | BUG-646 | RTL fixed |
| CAN_15, CAN_30 | BUG-647 | RTL fixed |
| CAN_40 | BUG-658 | RTL fixed |
| CAN_45 | BUG-657 | RTL fixed |
| CAN_47 | BUG-642 | RTL fixed |
| CAN_48 | BUG-643 | RTL fixed |
| CAN_50 | BUG-654 | RTL fixed |
| CAN_51 | BUG-645 | RTL fixed |
| CAN_52 | BUG-644 | RTL fixed |
| CAN_53 | BUG-651 | RTL fixed |
| CAN_55 | BUG-652 | RTL fixed |
| CAN_56 | BUG-653 | RTL fixed |
| CAN_58 | BUG-655 | RTL fixed |
| CAN_59 | BUG-656 | RTL fixed |
| CAN_67 | BUG-648 | RTL fixed |
| CAN_57, CAN_21 | - | RTL kept by decision of the engineer (2026-12-30; DEC-083, DEC-091); the HDS gives the limit of `tdcf` |
| CAN_60 | - | No RTL change: REQ-ERR-005 is kept |
| CAN_18 | - | No RTL change: the Message RAM is outside the IP by design |
| CAN_02 | - | Not treated, by decision of the engineer |

BUG-641, BUG-649, BUG-650 and BUG-659 are not in the report; they were found by the search for similar bugs.

**External bug list of 2026-12-28 (items with severity High): BUG-632 to BUG-637 (new, RTL) are fixed on the engineer's order "fix all these bugs and improve the testcases and checkers". BUG-638 (new, RTL) was found by the improved checkers and is fixed on the engineer's order of 2026-12-29. An independent review then found BUG-639, a side effect of the first fix of BUG-634, and the check of the specification found BUG-640, a rest of BUG-119; both are fixed and confirmed by the engineer on 2026-12-29.** Several of them were hidden by the verification: a test or a text of the specification had been written from the behavior of the RTL. The expected values of the new test `tb_sys_ctlbug` (SYS-C-47) come from the bug list and the register description. The RTL before the fixes fails in each of the seven bugs. The fixed RTL passes all cases. Strength of the checkers: 15 faults were put into the RTL one at a time, and the test or an assertion detects all 15; 14 of them were run before the fix of BUG-638 (see section 7 of the DV specification).

**Status on 2026-12-30: 39 of 39 bugs Closed.** BUG-632 to BUG-640: commit 5fcab1f on `main`. They are closed on their direct tests (fail before, pass after), by the order of the engineer. The full regression with coverage on this RTL finished on 2026-12-30: 212 of 212 unit tests and 71 of 71 system runs pass (Verilator 5.054), so no bug is opened again.

**Status on 2026-12-28: 30 of 30 bugs Closed.** BUG-611 and BUG-621 to BUG-631: commit 7451a30 on `main`.

**External bug list `CAN_bug_report.xlsx`, 2026-12-27.** The list was found on a derived RTL. Its items that exist here are BUG-625 to BUG-631; they are fixed on the engineer's order "fix all bugs". CAN_16 and CAN_17 are BUG-105 and BUG-101, fixed earlier. Full regression on this RTL (Verilator 5.054, SVA on), finished on 2026-12-28: 212 of 212 unit tests and 70 of 70 system runs pass. Eight system runs had stopped on a tool or build timeout before the simulation started; they pass in the second run. On Windows with Yosys and slang, on the same commit: `param_elab` and `cdc_struct` have 0 findings. CAN_02 (a valid FD frame is rejected) is not reproduced and its cause is not known; it is not analysed further, by the decision of the engineer on 2026-12-28.

**Arbitration review of 2026-12-25: BUG-621 to BUG-624 (new, RTL) are fixed and confirmed by the engineer on 2026-12-27.**

**Full regression of 2026-12-26 on the RTL with BUG-611 and BUG-621 to BUG-624: 212 of 212 unit tests and 68 of 69 system runs pass (Verilator 5.054, SVA on).** The failing run is `tb_sys_b4_cfg` (1 of 25 checks): BUG-625, an older defect that waits for the decision. Two tests were changed because they plant a fault that breaks an assertion on purpose: `tb_sys_e2e` (E5 and E6, SVA-003) and `tb_sys_san` (phase D, SVA-008) suspend the assertions during the fault.

**Status on 2026-12-25: 18 of 19 bugs Closed; not closed: BUG-611 (fixed on branch fix/bug-611, waits for the commit). Fix commit 43adf50, merged into main by 7c12957; BUG-605, BUG-608 and BUG-620: commit 55d4846 on branch test/bug-605-608, merged into main on 2026-12-25.** The paragraphs below are the earlier history.

Bugs: 17. BUG-601, BUG-603, BUG-604: Fixed - awaiting commit (testbench only). BUG-612 (new, RTL): Fixed - awaiting commit. BUG-613 and BUG-614 (new, RTL, found by the coverage closure COV-A on 2026-12-23): Fixed - awaiting commit. BUG-619 (new, RTL, found by the B6-X model compare tb_b6x_txh on 2026-12-23): Fixed - awaiting commit. BUG-615 and BUG-616 (new, found by the coverage closure COV-B on 2026-12-23): BUG-615 Update document (the RTL follows HDS DEC-159; the CSR description is corrected in the B4 workbook regeneration), BUG-616 Fix RTL (3 case labels), Fixed - awaiting commit; both decided under the standing directives of 2026-12-22 and the session goal of 2026-12-23. BUG-617 (new, found by the coverage closure COV-C on 2026-12-23, register description only, no RTL change): Open, for the B4 workbook regeneration. BUG-606 and BUG-607: Fixed - awaiting commit (2026-12-24). BUG-605 and BUG-608: partly done. Regression of 2026-12-24 on the integrated RTL: 208 of 208 unit tests and 65 of 65 system builds pass. The other rows: see the index. Decisions recorded by Nguyen Quan on 2026-12-22 ("fix all RTL bugs; update the HDS so that RTL and HDS agree").

## 3. Bugs

### BUG-601 No RTL-versus-model compare test and no assertions for the bit timing requirements

| Field | Value |
|---|---|
| ID | BUG-601 |
| Title | No RTL-versus-model compare test and no assertions for the bit timing requirements |
| Review ID | F-01 (vlsit_impl_2026-12-21.md, local F-A-01), severity High, confidence `FACT` |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | TEST-036 is the planned cycle comparison between `m_canfd_btl` and `can_bit_timing_model.py` and has no testbench; the SVA properties for one sample between tx_points, the sample position `1 + len1`, and BRS + CRC delimiter length were not found. `tb_btl_edge.sv` does not compare tx_point or the resync phase, and `tb_btl_osc.sv` keeps phase errors within SJW so the shorten branch is not driven. This is the reason why PB-01 is not detected. REQ-BTL-006, REQ-BTL-007 and REQ-BTL-009 are therefore `not verified`. |
| Expected | TEST-036 is the planned cycle comparison between `m_canfd_btl` and `can_bit_timing_model.py` and has no testbench; the SVA properties for one sample between tx_points, the sample position `1 + len1`, and BRS + CRC delimiter length were not found. `tb_btl_edge.sv` does not compare tx_point or the resync phase, and `tb_btl_osc.sv` keeps phase errors within SJW so the shorten branch is not driven. This is the reason why PB-01 is not detected. REQ-BTL-006, REQ-BTL-007 and REQ-BTL-009 are therefore `not verified`. |
| Root-cause analysis | HDS traceability (TEST-036, SVA-010, SVA-011, SVA-014; lines 3783-3787); `verification/models/README.md` mentions TEST-036; no `tb_btl_cmp` file exists in `verification/tests`; a search for `SVA-010`, `SVA-011`, `SVA-014` finds only the HDS table; `rtl/` has no `assert property`.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112). Ledger `BUG-601/runs.json` (runs check PASS): before (pre-B1 RTL ed45112, copy in the session folder) `b6_btl_cmp_fd` FAIL, 204477 mismatches, 276 SVA-010 and 326 SVA-011 failures; after `regression_b6_btl_cmp_fd_20261222T155025_060328Z` PASS (160 tuples, 472014 clocks, 0 mismatches; 7922 SVA-010, 8255 SVA-011, 279 SVA-014 checks), `regression_b6_btl_cmp_cc_20261222T155101_053538Z` PASS. Each assertion fires on a mutated RTL copy (session `logs/B6_btl_mutants.txt`: two samples, sample off tick, soft-sync SEG1 length, BRS length). Ledger pair: `preb1/regression_b6_btl_cmp_fd_20261222T154233_684069Z` FAIL, `regression_b6_btl_cmp_fd_20261222T155025_060328Z` PASS. |
| Classification | Testbench defect |
| Proposed action | write `tb_btl_cmp.sv` that drives the RTL and the model with the same random edge pattern, brp 1..4, SJW 1..4, nominal and data phase, and compares `sample`, `tx_point`, `sync_edge` every clock; add SVA-010, SVA-011 and SVA-014 as bound assertions. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Testbench added: `verification/tests/unit/tb_btl_cmp.sv` (TEST-036, every clock against `BtlCycle` of `can_bit_timing_model.py cmpvectors`), checker `verification/sva/m_canfd_btl_sva.sv` bound to `m_canfd_btl` (SVA-010, SVA-011, SVA-014), regression `b6_btl_cmp_fd`, `b6_btl_cmp_cc`. No RTL change. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-602 The assertions of the group (SVA-007, 015, 021, 026, 027, 028) do not exist

| Field | Value |
|---|---|
| ID | BUG-602 |
| Title | The assertions of the group (SVA-007, 015, 021, 026, 027, 028) do not exist |
| Review ID | F-20 (vlsit_impl_2026-12-21.md, local F-C-01), severity High, confidence FACT |
| Testcase | Existing system tests run with `verification/sva/canfd_sva_bind.sv --assert`: tb_sys_boff (SVA-007, 015), tb_sys_mode (SVA-015), tb_sys_delerr (SVA-021), tb_sys_pwr (SVA-015, 026, 027, 028); unit bench tb_pwr_b4 CASE=1 (SVA-027 wake event in SLEEP_PEND) |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py <tb> <abs path>/verification/sva/canfd_sva_bind.sv --assert` in WSL Ubuntu-24.04 with Verilator 5.054; ledger `BUG-602/runs.json` |
| Symptom | six properties named in the traceability of this group are not written; the properties describe the safety-relevant behaviour (bus-off pin recessive, o_can_tx recessive in sleep, wake request hold, clock-stop ack conditions) and their absence leaves only directed system tests as evidence. |
| Expected | six properties named in the traceability of this group are not written; the properties describe the safety-relevant behaviour (bus-off pin recessive, o_can_tx recessive in sleep, wake request hold, clock-stop ack conditions) and their absence leaves only directed system tests as evidence. |
| Root-cause analysis | `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` (feature table row "Assertions (SVA)": "Not implemented"); HDS traceability for REQ-ERR-002, 007, 008 and REQ-PWR-004, 007, 008. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112). Ledger `BUG-602/runs.json` (runs check PASS, 5 testcases, 7 pairs). After (INT RTL) PASS: `tb_sys_boff_20261222T235155_275586Z` (60 checks), `tb_sys_mode_20261223T063803_043334Z` (168 checks; SVA-015 monitor armed on N2, restricted armed on N1), `tb_sys_delerr_20261222T235936_293467Z` (113 checks; dom_stk rose and cleared once), `tb_sys_pwr_20261222T235155_650720Z` (82 checks; 3 sleep entries and 3 restart ends, 522 transmit points while silent, 3 wake requests acknowledged, o_clkc_stop_ack rose and fell once, 2401 clocks with the request held off by wake_bus/busy), unit `tb_pwr_b4` CASE=1 PASS (1 wake event in SLEEP_PEND). Before = RTL mutants in the session folder (`data/b602_mut/<name>`, never in the worktree), each FAIL by the new assertion: m007 (TEC warning `>` instead of `>=`) a_sva_007_warning at TEC 96 on N0; m015 (bus monitoring ignored by the transmit path) a_sva_015_mon on N2; m021 (dom_stk at reaching instead of exceeding dom_lim) a_sva_021_rise_when_exceeds at run 32 / dom_lim 32; m026 (silent not forcing recessive) a_sva_026_pins_recessive and a_sva_015_sleep (25 each with the error limit raised); m027 (wake request as a one-clock pulse) a_sva_027_hold_until_ack; m027b (wake event in SLEEP_PEND goes to SLEEP) a_sva_027_sleep_pend_wake in tb_pwr_b4 CASE=1; m028 (wake_bus not blocking the CAN clock stop acknowledge) a_sva_028_rise_cond. The tb_sys_mode, delerr, boff and pwr runs are the regression sample with the bind file; tb_sys_smoke, err, susp, rv and pnwake were not re-run with the new checkers (build timeout under load). 2026-12-24, integrated RTL: tb_sys_boff, mode, delerr, pwr, smoke, err, susp, rv and pnwake all PASS with the bind file, no assertion failure, SVA-HIT lines for SVA-007, 015, 021, 027 and 028. Before run IDs: `b602_mut/m007/tb_sys_boff_20261223T000358_578214Z`, `b602_mut/m015/tb_sys_mode_20261223T001033_382048Z`, `b602_mut/m021/tb_sys_delerr_20261223T000727_494925Z`, `b602_mut/m026/tb_sys_pwr_20261223T001445_694573Z`, `b602_mut/m027/tb_sys_pwr_20261223T002248_621549Z`, `b602_mut/m028/tb_sys_pwr_20261223T055915_234130Z`, `b602_mut/m027b/m027b_pwr_b4_c1`; after unit run `b602_build/int_pwr_b4_c1`. No RTL bug found. Not committed (no commit hash: commit is the coordinator's step). |
| Classification | Testbench defect |
| Proposed action | write the assertions (the HDS text of each SVA row is precise) and bind them to `m_canfd_top`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Checkers `canfd_sva_eml` (SVA-007, bound to m_canfd_eml), `canfd_sva_dom` (SVA-021, m_canfd_bsp), `canfd_sva_txpin` (SVA-015 and SVA-026 on the IP pins, m_canfd_top), `canfd_sva_pwr` (SVA-027, 028, m_canfd_pwr) added to `verification/sva/canfd_sva_bind.sv`, 25 labelled assertions a_sva_0nn_*, disabled in the CAN reset, hit counters and SVA-HIT lines. SVA-026 takes its window from REQ-PWR-007 (state SLEEP through WAKE_PEND and RESTART) because the row text "from INIT" predates DEC-138 (open question to the designer: reword the row). HDS 15.3 rows and status note, DV spec SVA row updated. No RTL change. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-603 No directed testbench carries TEST-040, TEST-050, TEST-064 and TEST-061; TEC/REC are not modelled

| Field | Value |
|---|---|
| ID | BUG-603 |
| Title | No directed testbench carries TEST-040, TEST-050, TEST-064 and TEST-061; TEC/REC are not modelled |
| Review ID | F-21 (vlsit_impl_2026-12-21.md, local F-C-02), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the table-driven test of every rule 1-12 and exceptions 1 and 2, the dom_lim boundary test, the CC/FD CRC-error timing test and the random PN-model comparison are specified but not built; PB-11, PB-14, PB-15, PB-16 and F-28 would be caught by them. Audit correction: a Classical CAN CRC-error case exists at `verification/tests/unit/tb_bsp_iso_rx.sv:6` (`rx_crc`) and `tb_sys_delerr.sv:19` checks one `dom_lim` point; the missing parts are the FD CRC timing, the LEC/DLEC check of a CRC error, the table-driven counter rules and the `dom_lim` boundary points. |
| Expected | the table-driven test of every rule 1-12 and exceptions 1 and 2, the dom_lim boundary test, the CC/FD CRC-error timing test and the random PN-model comparison are specified but not built; PB-11, PB-14, PB-15, PB-16 and F-28 would be caught by them. Audit correction: a Classical CAN CRC-error case exists at `verification/tests/unit/tb_bsp_iso_rx.sv:6` (`rx_crc`) and `tb_sys_delerr.sv:19` checks one `dom_lim` point; the missing parts are the FD CRC timing, the LEC/DLEC check of a CRC error, the table-driven counter rules and the `dom_lim` boundary points. |
| Root-cause analysis | DV spec rows for "Error detection ... fault confinement" ("TEC / REC not modelled in the reference node"); `verification/tests` has no file with those IDs; `tb_sys_boff.sv` uses the default bo_cnt only; HDS DEC-121 (a receiver-only CRC error cannot be injected). Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112). Ledger `BUG-603/runs.json` (runs check PASS): before (pre-B1 RTL) `b6_t050` FAIL (dom_lim 1 raised at 16), `b6_t064` FAIL (no CRC error start); after PASS `regression_b6_t040a_20261222T155122_258022Z`, `regression_b6_t040b_20261222T155250_382578Z`, `regression_b6_t050_20261222T155425_060288Z`, `regression_b6_t064_20261222T155607_423593Z`, `regression_b6_pn_cmp_20261222T155848_816604Z` (400 cases, 0 mismatches; FAILs on a PN mutant with the payload-length check removed). New RTL bug found: BUG-612. Ledger pair: `preb1/regression_b6_t064_20261222T154726_369610Z` FAIL, `regression_b6_t064_20261222T155607_423593Z` PASS. |
| Classification | Testbench defect |
| Proposed action | build a receiver-side error injector (force `i_sample_val` of one node) and implement TEST-040/050/064 against a reference model of the counters. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Receiver-side injector `verification/tests/unit/can_rx_err_inj.sv`; `tb_bsp_eml_err.sv` (BSP + EML with a TEC/REC reference model) cases t040a, t040b (TEST-040), t050 (TEST-050), t064 (TEST-064); `tb_bsp_pn_cmp.sv` (TEST-061, silent BSP + PN against `can_pn_model.py cmpvectors`). Note: TEST-061 text says the counters do not change, HDS 10.15.6 / DEC-180 say they count as a listening node; the bench does not check counters. No RTL change. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-604 Frame-engine error counting in sleep is documented but not tested

| Field | Value |
|---|---|
| ID | BUG-604 |
| Title | Frame-engine error counting in sleep is documented but not tested |
| Review ID | F-32 (vlsit_impl_2026-12-21.md, local F-C-13), severity Low, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the HDS itself records that the silent state counts errors; the count of +49 per error was not known to the specification. |
| Expected | the HDS itself records that the silent state counts errors; the count of +49 per error was not known to the specification. |
| Root-cause analysis | HDS 10.15.6 "no test checks this"; PB-21. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112). Ledger `BUG-604/runs.json` (runs check PASS): before (pre-B1 RTL) `b6_silent` FAIL (REC +41 per error) and `tb_sys_pwr` FAIL (REC +41 per error, PB-21); after `regression_b6_silent_20261222T155736_352796Z` PASS, `tb_sys_pwr_20261222T153442_463517Z` PASS (82 checks). Ledger pair: `preb1/tb_sys_pwr_20261222T155058_533115Z` FAIL, `tb_sys_pwr_20261222T153442_463517Z` PASS. |
| Classification | Testbench defect |
| Proposed action | add the test of PB-21 to TEST-060. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | TEST-060 case "error counting in sleep (PB-21)" added to `verification/tests/system/tb_sys_pwr.sv` (3 stuff errors while asleep: REC + 3, TEC unchanged, no dominant bit, counters kept after wake-up); unit case `b6_silent`. The RTL fix is BUG-118 of B1. No RTL change. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-605 Verification evidence for the MSG requirements is largely missing

| Field | Value |
|---|---|
| ID | BUG-605 |
| Title | Verification evidence for the MSG requirements is largely missing |
| Review ID | F-43 (vlsit_impl_2026-12-21.md, local F-D-10), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | The only executable evidence in the repo is system tests (FIFO fill/overwrite, filtering of N1, out-of-range elements, TXH pipeline compare). The TEST rows for the filter lists, Tx priority, cancellation, retry limits, Tx event, trigger transmit, the arbiter rotation (TEST-070), the budgets (TEST-043, TEST-046) and the bundle (TEST-069) have no testcase, and SVA-003/005/017/018/019 are not in the tree. Also, HDS REQ-MSG-007 and REQ-MSG-018 list "None" as HDS module and tests. Found bugs PB-23..PB-30 are in areas that no listed test reaches (simultaneous events, W1C race, stale cancel). |
| Expected | The only executable evidence in the repo is system tests (FIFO fill/overwrite, filtering of N1, out-of-range elements, TXH pipeline compare). The TEST rows for the filter lists, Tx priority, cancellation, retry limits, Tx event, trigger transmit, the arbiter rotation (TEST-070), the budgets (TEST-043, TEST-046) and the bundle (TEST-069) have no testcase, and SVA-003/005/017/018/019 are not in the tree. Also, HDS REQ-MSG-007 and REQ-MSG-018 list "None" as HDS module and tests. Found bugs PB-23..PB-30 are in areas that no listed test reaches (simultaneous events, W1C race, stale cancel). |
| Root-cause analysis | HDS 15.x (SVA acceptance "planned; not measured" at `spec/...HDS.md:3764-3770`); no file in `verification/tests`, `verification/env` or `verification/docs` carries the IDs TEST-014/015/016/017/018/019/030/033/042/043/044/046/069/070; DV_SPEC rows `tb_sys_fifo` (SYS-C-15), `tb_sys_flt` (SYS-C-14, "dedicated Rx buffers, FIFO overflow not checked"), `tb_sys_rv` (TEST-125 case E), `tb_rxh_nd_pair`, `tb_txh_pipeline`/`tb_txh_functions`. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112) |
| Classification | Testbench defect |
| Proposed action | Write the TEST rows as testbenches with the reference models of `verification/models`, add the SVA files, and map REQ-MSG-007/018 to TEST-017/045/046. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Partly done (2026-12-23). Transmit and receive handler evidence added: `b6x_txh_cmp` (TEST-044), `b6x_txh_retry` (TEST-045), `b6x_txh_budget` (TEST-046), `b6x_rxh_cmp` (TEST-042, TEST-014, TEST-019), `b6x_rxh_budget` (TEST-043) against the extended `can_tx_model.py` / `can_rx_model.py` (vectors generated at run time); all PASS (`logs/b6x_reg.txt` of the session). Fault detection: mutants of the transmit key, the Rx generator, lost arbitration and the CDC overrun are caught (session `data/b6x_build/m_*`). Found BUG-619 (fixed). Completed 2026-12-25: requirement-to-test table REQ-MSG-001 to 022 in DV spec 7.2.10; HDS traceability of REQ-MSG-007 and REQ-MSG-018 corrected; new assertions SVA-003 (memory port), SVA-018 (Tx requests, trigger-transmit confirmation, Tx event section, clear cause) and REQ-MSG-021 (unused bundle bits) in `verification/sva/canfd_sva_bind.sv`. On the RTL: 10 unit runs of the transmit handler and the memory interface and 12 system tests PASS without an assertion failure; every new assertion is caught by a mutant (9 mutants). SVA-019 is not written; the budget is measured by `b6x_txh_budget` instead. The work found BUG-619. Commit 55d4846 on branch test/bug-605-608, merged into main on 2026-12-25. Fail-before / pass-after pair: the test `b6x_txh_retry` added for this bug, ledger `BUG-619/runs.json` (`BUG-619_before_1` FAIL, `BUG-619_after_1` PASS). |
| Status | Closed |

### BUG-606 CFG-MIN and the parameter extremes are not covered by simulation (REQ-VER-002)

| Field | Value |
|---|---|
| ID | BUG-606 |
| Title | CFG-MIN and the parameter extremes are not covered by simulation (REQ-VER-002) |
| Review ID | F-53 (vlsit_impl_2026-12-21.md, local F-E-07), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the requirement is "verification shall cover CFG-FULL, CFG-MIN, CFG-TT, CFG-SAFE and the parameter extremes". Only elaboration and lint evidence exist for CFG-MIN; the combined effect of disabling FD, RXBUF, TXEVT, TS and DMA together has never run. Elaboration success also says nothing about the DMA/TDC/TT non-removal of F-48. |
| Expected | the requirement is "verification shall cover CFG-FULL, CFG-MIN, CFG-TT, CFG-SAFE and the parameter extremes". Only elaboration and lint evidence exist for CFG-MIN; the combined effect of disabling FD, RXBUF, TXEVT, TS and DMA together has never run. Elaboration success also says nothing about the DMA/TDC/TT non-removal of F-48. |
| Root-cause analysis | SYN.md:315-316, 327-329, 333 ("min ... Not simulated: can_node exposes no FD_EN, RXBUF_MAX or buffer-size defines", fdlite and fdlite_d16 not simulated, saf2 with DCLS not simulated); this review ran only elaboration (slang) at the extremes (work/legal/summary.json).. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); 2026-12-24 on the integrated RTL: b6y_cfg_min and b6y_cfg_ext PASS (both FAIL on the base RTL), sweep 17 of 17 and 33 of 33. The ledger was built on 2026-12-24 from the stored run folders. Ledger pair: `b6y_base/regression_b6y_cfg_ext_20261222T221052_554818Z` FAIL, `regression_b6y_cfg_ext_20261222T220853_079489Z` PASS. |
| Classification | Testbench defect |
| Proposed action | add the missing build defines to can_node (FD_EN, RXBUF_MAX, TXBUF_MAX, DATA_MAX, MRAM_AW) and run a smoke, a reset and a register test on min, fdlite and an extreme-size build; add the TEST-030 script that runs the slang illegal and legal sweeps of this review. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Testbench only: build defines in `can_node.sv`; tests b6y_cfg_min, b6y_cfg_ext and b6y_param_sweep (17 legal, 33 illegal configurations). fdlite and fdlite_d16 are elaborated by the sweep, not simulated. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-607 No test selects the safety level presets

| Field | Value |
|---|---|
| ID | BUG-607 |
| Title | No test selects the safety level presets |
| Review ID | F-66 (vlsit_impl_2026-12-21.md, local F-F-09), severity High, confidence Verification gap |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | PB-37 and the illegal-combination cases are not detectable by the current tests; the safety preset path is unverified. |
| Expected | PB-37 and the illegal-combination cases are not detectable by the current tests; the safety preset path is unverified. |
| Root-cause analysis | `verification/env/system/can_node.sv:85-92` (SAF_MASK_N sets explicit options); grep finds no SAF_LEVEL in the verification environment; lint only elaborates saf1 and saf2. TEST-030 and TEST-062 cases for the preset and for the elaboration stop cannot pass today.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); 2026-12-24 on the integrated RTL: b6y_saf_l1 PASS (FAIL on the base RTL), b6y_saf_l2 PASS (FAIL without the fix of BUG-407), sweep 33 of 33 illegal rejected. The ledger was built on 2026-12-24 from the stored run folders. Ledger pair: `regression_b6y_saf_l2_20261222T222146_308837Z` FAIL, `b6y_407/regression_b6y_saf_l2_20261222T222146_307328Z` PASS. |
| Classification | Testbench defect |
| Proposed action | Add system tests with SAF_LEVEL = 1 and 2 (forced ECC error, RAM no-ack, counter mismatch) and a compile-fail check for the illegal parameter set. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Testbench only: test tb_sys_saflvl with PARA_CANFD_SAF_LEVEL 1 and 2, and the illegal part of b6y_param_sweep. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-608 Verification evidence for the TT requirements is thin

| Field | Value |
|---|---|
| ID | BUG-608 |
| Title | Verification evidence for the TT requirements is thin |
| Review ID | F-81 (vlsit_impl_2026-12-21.md, local F-G-14), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | TEST-065, 072 to 081 are marked "verification backlog" in the HDS; for TEST-051 to TEST-057 no testbench that cites the ID was found (grep of `verification/`). Existing evidence is the system tests tb_sys_tt/ttw/ttr/ttg/ttn/ttm/ttb (level 1, master cycle codes all 0, master list without a Watch trigger) and a unit test of the ECS/SGT done pulses. Nothing exercises level 2 phase correction, cycle codes in a master, the miss re-set of PB-45, the stale reference of PB-46 or the FD windows; the defects PB-42 to PB-47 sit in these untested areas. |
| Expected | TEST-065, 072 to 081 are marked "verification backlog" in the HDS; for TEST-051 to TEST-057 no testbench that cites the ID was found (grep of `verification/`). Existing evidence is the system tests tb_sys_tt/ttw/ttr/ttg/ttn/ttm/ttb (level 1, master cycle codes all 0, master list without a Watch trigger) and a unit test of the ECS/SGT done pulses. Nothing exercises level 2 phase correction, cycle codes in a master, the miss re-set of PB-45, the stale reference of PB-46 or the FD windows; the defects PB-42 to PB-47 sit in these untested areas. |
| Root-cause analysis | HDS test table (lines 3676-3682, 3713-3721, 3741-3751); `verification/tests/system/tb_sys_tt*.sv`, `verification/tests/unit/tb_tt_extsync.sv`, `tb_tt_cmd_done.sv`, `verification/models/can_tt_model.py`.. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112); 2026-12-24 on the integrated RTL: the four b6x_tt tests PASS |
| Classification | Testbench defect |
| Proposed action | add directed tests for the Confirm items of PB-42 to PB-47 and PB-50 to PB-52, and a level-2 system test with a master and a slave. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Unit tests b6x_tt_seq, b6x_tt_ntu, b6x_tt_ntu_l2 and b6x_tt_drift added. Completed 2026-12-25: level-2 system test `tb_sys_ttl2` (SYS-C-43, a master and two slaves at +2000 and -2000 ppm; drift compensation, SDL limit, `gte`, Disc bit, preset, wrap), 58 checks PASS with NumCfg 96000 and 131040; it is in `system_tests.txt`. The Confirm items of PB-42 to PB-47 and PB-50 to PB-52 are tested by the `tt_b3_*` and B2/B3 tests of the closed bugs. The work found BUG-620. Every TT row TEST-051 to TEST-057 and TEST-072 to TEST-081 is mapped to its tests in DV spec 7.2.11; the missing checks were added to `tb_bsp_ttref_b3`, `tb_covb_cdc`, `tb_covb_tt` and `tb_tt_miss_b3` (all PASS; seven RTL mutants are caught). Commit 55d4846 on branch test/bug-605-608, merged into main on 2026-12-25. Fail-before / pass-after pair: the test `tb_sys_ttl2` added for this bug, ledger `BUG-620/runs.json` (`BUG-620_before_sys` FAIL, `BUG-620_after_sys` PASS). |
| Status | Closed |

### BUG-609 The RTL rule check fails on the current RTL (REQ-RTL-001)

| Field | Value |
|---|---|
| ID | BUG-609 |
| Title | The RTL rule check fails on the current RTL (REQ-RTL-001) |
| Review ID | F-52 (vlsit_impl_2026-12-21.md, local F-E-06), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | nearly all rows are structure or style rules, and some existed before the rules were added; COM-07 on e2e_sig and clkmon is the loop variable case L-09 and ARI-05 is a remainder operator in synthesizable code, which are the two with possible hardware effect. The requirement exempts only the generated CSR. There is neither a fix nor a waiver record, so TEST-034 cannot pass. |
| Expected | nearly all rows are structure or style rules, and some existed before the rules were added; COM-07 on e2e_sig and clkmon is the loop variable case L-09 and ARI-05 is a remainder operator in synthesizable code, which are the two with possible hardware effect. The requirement exempts only the generated CSR. There is neither a fix nor a waiver record, so TEST-034 cannot pass. |
| Root-cause analysis | logs/rule_check_rtl.md (this review): 266 ERROR rows, "Rules failed: ARI-05, CMT-05, COM-07, COM-11, COM-13, FIL-01, FIL-05, FIL-06, HIE-01, NAM-07, NAM-TBL, PAR-01, R-019, SEC-8.1"; examples m_canfd_bsp.sv:520 (COM-13), m_canfd_apbchk.sv:54 (NAM-TBL), m_canfd_pn.sv:125 and m_canfd_bsp.sv:705 (ARI-05), m_canfd_e2e_sig.sv:28 (COM-07); spec LINT.md Appendix A (FAIL, no disposition); lint/rtl_rule_report_all_20261110.md (no failed rule, older).. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112). After (2026-12-23, `vlsit_rtl_check.py` on all files of `rtl` and `rtl/csr`): 65 ERROR and 8 WARN, in three groups (P14 55, NAM-TBL 10, PAR-03 8); COM-13, ARI-05, COM-07, COM-11, R-019, CMT, FIL, PAR-01, NAM-07 and NAM-08: 0 |
| Classification | Tool or flow issue |
| Proposed action | merge the duplicated assignments in m_canfd_bsp.sv (COM-13) and the other rows, rename o_* state to reg_*, replace the two remainder operators by bounded equivalents, then re-run the rule check; record a waiver list for rows that stay (for example the generated .svh and the CSR). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | The RTL was changed, no waiver was written (designer's order 2026-12-23). The rows that remain are not fixed, for the reasons in `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md` section 10.4: the elaboration-time `$error` of REQ-PARAM-002, register names that contain `clk`, and copy indexes in the generated read decode. The check therefore still ends with FAIL. Equivalence of the changed modules: see the cleanup record of the session. Commit pending. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Correction 2026-12-25: the count of 65 ERROR covered the `.sv` files only; `m_canfd_regpar_map.svh` had 8 more. Its six header rows (FIL-01) are fixed in the generator `make_regpar_map.py` (comment only); HIE-01 and SEC-8.1 stay, see section 10.4. Now 67 ERROR and 8 WARN. Accepted by the engineer (Nguyen Quan) on 2026-12-25: the remaining 67 ERROR and 8 WARN rows stay, with the reasons of section 10.4. Closed on this decision; there is no fail-before / pass-after test pair because the bug is a rule-check finding. |
| Status | Closed |

### BUG-610 RTL rule check fails with 266 errors and no waiver

| Field | Value |
|---|---|
| ID | BUG-610 |
| Title | RTL rule check fails with 266 errors and no waiver |
| Review ID | F-83 (vlsit_impl_2026-12-21.md, local F-M-03), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | The VLSIT rule check of the current RTL returns FAIL: 266 ERROR rows (180 of rule COM-13, 130 of them in `m_canfd_bsp.sv`), 216 warnings, no waiver. COM-13 is the rule that finds a signal assigned by two independent statements in one process; in a state machine this can hide an unwanted priority and several potential bugs reported by the group reviews are of this kind. The other 86 errors are style and structure rules (names, comments, localparam position, nesting depth, remainder operator in synthesizable code) already present on 2026-12-05. |
| Expected | The VLSIT rule check of the current RTL returns FAIL: 266 ERROR rows (180 of rule COM-13, 130 of them in `m_canfd_bsp.sv`), 216 warnings, no waiver. COM-13 is the rule that finds a signal assigned by two independent statements in one process; in a state machine this can hide an unwanted priority and several potential bugs reported by the group reviews are of this kind. The other 86 errors are style and structure rules (names, comments, localparam position, nesting depth, remainder operator in synthesizable code) already present on 2026-12-05. |
| Root-cause analysis | `work/logs/rule_check_rtl.md`, `m_canfd_bsp.sv:636-1500`. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112). After (2026-12-23, `vlsit_rtl_check.py` on all files of `rtl` and `rtl/csr`): 65 ERROR and 8 WARN, in three groups (P14 55, NAM-TBL 10, PAR-03 8); COM-13, ARI-05, COM-07, COM-11, R-019, CMT, FIL, PAR-01, NAM-07 and NAM-08: 0 |
| Classification | Tool or flow issue |
| Proposed action | Merge the repeated assignments of COM-13 places into one if / else-if chain or case with the priority written explicitly, starting with `m_canfd_bsp.sv`; approve a waiver list for style rules the designer decides to keep; replace the two `%` operators at `m_canfd_bsp.sv:705` and `m_canfd_pn.sv:125` by a bounded counter. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Same change as BUG-609. The RTL was changed, no waiver was written (designer's order 2026-12-23). The rows that remain are not fixed, for the reasons in `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md` section 10.4: the elaboration-time `$error` of REQ-PARAM-002, register names that contain `clk`, and copy indexes in the generated read decode. The check therefore still ends with FAIL. Equivalence of the changed modules: see the cleanup record of the session. Commit pending. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Correction 2026-12-25: the count of 65 ERROR covered the `.sv` files only; `m_canfd_regpar_map.svh` had 8 more. Its six header rows (FIL-01) are fixed in the generator `make_regpar_map.py` (comment only); HIE-01 and SEC-8.1 stay, see section 10.4. Now 67 ERROR and 8 WARN. Accepted by the engineer (Nguyen Quan) on 2026-12-25: the remaining 67 ERROR and 8 WARN rows stay, with the reasons of section 10.4. Closed on this decision; there is no fail-before / pass-after test pair because the bug is a rule-check finding. |
| Status | Closed |

### BUG-611 Lint, rule-check, CDC and RDC evidence is older than the RTL

| Field | Value |
|---|---|
| ID | BUG-611 |
| Title | Lint, rule-check, CDC and RDC evidence is older than the RTL |
| Review ID | F-84 (vlsit_impl_2026-12-21.md, local F-M-04), severity High, confidence FACT |
| Testcase | `tb_sys_initgate` (SYS-C-44, TEST-134) and the structural check `cdc_struct` (TEST-135) |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_initgate verification/sva/canfd_sva_bind.sv --assert`; `python3 verification/env/run_regression.py cdc_struct` |
| Symptom | The lint evidence of 2026-12-05 predates the RTL commits of 2026-12-06 and 2026-12-09, and the CDC and RDC reports of 2026-12-08 predate commit 9d463bb (CDC/RDC fixes). None of them proves anything about the current RTL. This review re-ran lint, slang elaboration, the rule check and the dead-register check on the current RTL (results in RI-112 and RI-113), but CDC and RDC (a Spyglass, Questa or VC CDC run) were not re-run and cannot be re-run here. |
| Expected | The lint evidence of 2026-12-05 predates the RTL commits of 2026-12-06 and 2026-12-09, and the CDC and RDC reports of 2026-12-08 predate commit 9d463bb (CDC/RDC fixes). None of them proves anything about the current RTL. This review re-ran lint, slang elaboration, the rule check and the dead-register check on the current RTL (results in RI-112 and RI-113), but CDC and RDC (a Spyglass, Questa or VC CDC run) were not re-run and cannot be re-run here. |
| Root-cause analysis | git commit 9d463bb (2026-12-09), `lint/lint_20261205/`, `review/cdc_2026-12-08/vlsit_cdc_2026-12-08.md`, `review/rdc_2026-12-08/vlsit_rdc_2026-12-08.md`. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD ed45112). After (2026-12-23): Verilator `-Wall` and slang on 20 configurations, both branches, 100 runs, 0 errors, no waiver; 19 distinct warnings, all in `000_Common`. Rule check: see BUG-609. Never-loaded registers and elaboration: `param_elab` PASS, 35 configurations, 0 findings. 2026-12-26, final RTL: `cdc_struct` 0 findings in 3 builds (1 accepted item, F-07), `param_elab` 0 findings in 35 configurations. `tb_sys_initgate`: old RTL failed (run `tb_sys_initgate_20261225T080556_649887Z`), fixed RTL PASS, 6 checks (run `tb_sys_initgate_20261225T171851_461280Z`) |
| Classification | Tool or flow issue |
| Proposed action | Re-run the CDC and RDC tools on commit 9d463bb or later, with `constraints/m_canfd_top.sdc`, and store the reports and the tool version beside the RTL commit hash. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | CDC and RDC were analysed on the current RTL with a structural check on the Yosys netlist, now part of the regression. RTL changes: the write window of the protected registers opens only after the CAN domain has taken its copy (`o_init_seen_bus`, CDC-024: `m_canfd_cdc`, `m_canfd_wprot`, `m_canfd_top`), and no reset is used as data any more (`m_canfd_sync_hsk`, `m_canfd_dma`, `m_canfd_tt`). HDS and SDC text updated. No new lint warning. **Limit:** the check covers structure only (no glitch, reconvergence or protocol analysis). No Spyglass, Questa CDC or VC CDC is available here; run one of them before sign-off. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-612 Bit1/bit0 error codes of LEC/DLEC are swapped against M_CAN

| Field | Value |
|---|---|
| ID | BUG-612 |
| Title | Bit1/bit0 error codes of LEC/DLEC are swapped against M_CAN |
| Review ID | New, found by the B6 test `tb_bsp_eml_err.sv` +CASE=lec_bit (BUG-603 work, 2026-12-22) |
| Testcase | `b6_lec_bit` (`tb_bsp_eml_err` +CASE=lec_bit, B6 block of `run_regression.py`) |
| Seed | 1 (directed) |
| Reproduction | `data/agents/fix_B6/run_lec_bit.sh` of the session (Verilator 5.054, WSL Ubuntu-24.04): the DUT sends 0x123 DLC1 3C, the receiver-side injector flips its read of wire bit 22 (recessive data bit) and then of wire bit 20 (dominant data bit). Log `logs/B6_lec_bit.txt`. |
| Symptom | recessive sent and dominant read gives lec = 5; dominant sent and recessive read gives lec = 4. |
| Expected | REQ-ERR-004 cites Bosch M_CAN 3.3.1 (PSR.LEC): 4 = Bit1Error (the node wanted to send recessive and monitored dominant), 5 = Bit0Error (wanted dominant, monitored recessive). `cfd_lec`/`dlec` of `spec/regs_canfd.json` name 0x4 bit1 and 0x5 bit0 without the direction. |
| Root-cause analysis | `rtl/m_canfd_bsp.sv:1938` `4'b0001: reg_err_code <= w_rx_wire_bit ? 3'b100 : 3'b101;` uses the READ level (`w_rx_wire_bit` = 1, recessive read, means dominant sent) to select bit1. Only this line encodes the bit-error code (the DCLS shadow instantiates the same module). Not in B1 (`B1_bug_report.md` has no LEC direction item). |
| Evidence | `logs/B6_lec_bit.txt`: `FAIL lec bit1 (recessive sent, dominant read) lec=5 (4)`, `FAIL lec bit0 (dominant sent, recessive read) lec=4 (5)` |
| Classification | RTL defect (or a register-description gap if the engineer keeps the current coding) |
| Proposed action | swap the two codes: `reg_err_code <= w_rx_wire_bit ? 3'b101 : 3'b100;` and state the direction in the `lec`/`dlec` descriptions of the CSR workbook; register `b6_lec_bit` (+CASE=lec_bit) in the B6 block of `run_regression.py` after the fix. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | `rtl/m_canfd_bsp.sv:1938` codes swapped: `w_rx_wire_bit ? 3'b101 : 3'b100` (1 line). Ledger `BUG-612/runs.json` (runs check PASS): `BUG-612_before_1` FAIL (lec=5/4), `BUG-612_after_1` PASS (`b6_lec_bit`), neighbours `BUG-612_after_nb1` (`b6_t040a`) and `BUG-612_after_nb2` (`tb_sys_err`, 170 checks) PASS; `BUG-612_after_nb3` (`bsp_iso_rx`, expectation of the TX dombit probe updated from 4 to 5 in `tb_bsp_iso_rx.sv`: dominant sent, recessive read is a bit0 error) PASS; also `b6_t040b`, tb_sys_delerr 113, tb_sys_mode 168, tb_sys_lbkfd 221, tb_sys_fd 1171 PASS (`logs/B6_bug612_after.txt`). The direction text of the `lec`/`dlec` CSR descriptions is part of the B4 workbook regeneration. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
| Status | Closed |

### BUG-613 A range fault at the Tx selection does not raise tx_can

| Field | Value |
|---|---|
| ID | BUG-613 |
| Title | A range fault at the Tx selection does not raise tx_can |
| Review ID | New, found by the coverage-closure test `tb_cova_txh.sv` +CASE=4 (COV-A, 2026-12-23) |
| Testcase | `cova_txh_ramerr` (`tb_cova_txh` CASE=4, COV-A block of `run_regression.py`) |
| Seed | 1 (directed) |
| Reproduction | `python verification/env/run_regression.py cova_txh_ramerr` (Verilator 5.054, WSL Ubuntu-24.04): a requested buffer whose element span leaves the Message RAM after the header cache was filled (the section start is moved), `cfd_txb_cie.canc_ie` set. Log `logs/covA_before_txh_ramerr_run.log` of the session. |
| Symptom | the buffer completes with `cdone`, `ram_flt` and the fault address, but `tx_can` stays 0: `CHECK FAIL CASE4 range fault at the selection raises tx_can with canc_ie (HDS 10.12.5 step 3)`. |
| Expected | HDS 10.12.5 step 3: "A defensive range fault before SOF completes the buffer as cancelled-before-start (sets the selected `cfd_txb_cdone.cdn` bit, raises `cfd_irq_raw.tx_can` only when enabled in `cfd_txb_cie.canc_ie`, and sets `cfd_irq_raw.ram_flt`)". |
| Root-cause analysis | `rtl/m_canfd_txh.sv` select-time range fault branch (state FETCH, `w_selected_range_fault`): it sets `req_clear_pending`, `cdone_set`, `reg_evt_ram_flt` and the fault address, but not `reg_evt_tx_can`. The other cancel-before-start paths (cancel request, fetch RAM error) raise it. |
| Evidence | `logs/covA_before_txh_ramerr_run.log` (FAIL), `logs/covA_after_txh_ramerr_run.log` (TB PASS, 36 checks) |
| Classification | RTL defect |
| Proposed action | raise `tx_can` with `canc_ie` of the selected buffer in that branch (1 condition). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-23 |
| Resolution | `rtl/m_canfd_txh.sv`: `if (i_cfd_txb_cie_canc_ie[w_selected_idx]) reg_evt_tx_can <= 1'b1;` added in the select-time range fault branch (2 lines). Ledger `BUG-613/runs.json` (runs check PASS): `BUG-613_before_1` FAIL, `BUG-613_after_1` PASS (`cova_txh_ramerr`), neighbours `BUG-613_after_nb1` (`b2_txh_207`, one cancel gives one cdone and one tx_can) and `BUG-613_after_nb2` (`cova_txh_ramerr_ie0`: canc_ie 0 gives no tx_can) PASS. HDS unchanged (it already states the behaviour). Integration lint (2026-12-23): the index is cast `5'(w_selected_idx)` so the min / fdlite configurations get no new WIDTHEXPAND (lint of the integrated tree equal to the B4 result). Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
| Status | Closed |

### BUG-614 A merged TT window whose frame succeeded sets ttb_miss

| Field | Value |
|---|---|
| ID | BUG-614 |
| Title | A merged TT window whose frame succeeded sets ttb_miss |
| Review ID | New, found by the coverage-closure test `tb_cova_txh.sv` +CASE=8 (COV-A, 2026-12-23); follow-up of BUG-217 (decision D-217b) |
| Testcase | `cova_txh_tt` (`tb_cova_txh` CASE=8, COV-A block of `run_regression.py`) |
| Seed | 1 (directed) |
| Reproduction | `python verification/env/run_regression.py cova_txh_tt`: merged window sequence 10 with descriptors for buffer 1 (requested) and buffer 2 (no request); buffer 1 is sent and succeeds inside the window, then the window sequence moves to 11. Log `logs/covA_before_txh_tt_run.log`. |
| Symptom | `CHECK FAIL CASE8 merged window end, frame started: miss 00000004`: the buffer without request gets a `cfd_ttb_miss` bit although a frame of the window started and succeeded. The error path (retry kept) did not show it. |
| Expected | REQ-TT-009: "A trigger opportunity is served when any associated frame attempt begins SOF inside the tagged Tx_Enable window"; D-217b (engineer decision of BUG-217): in a merged window `ttb_miss` is set only if no buffer of the window started. The same must hold when the window closes while the started frame is still on the bus. |
| Root-cause analysis | `rtl/m_canfd_txh.sv`: `reg_tt_win_started` is set from `reg_active_tt_started`, but the RESULT state clears `reg_active_tt_started` in the success branch in the same clock in which the result sets it (last assignment wins), so after a success the window is never marked as started; and a window end while the frame is on the bus (state RESULT) sets the misses before the result arrives. |
| Evidence | `logs/covA_before_txh_tt_run.log` (FAIL), `logs/covA_after_txh_tt_run.log` (TB PASS, 87 checks; new sub-cases: window ends while the frame is on the bus with a started result (no miss) and with a no-start result (misses)) |
| Classification | RTL defect |
| Proposed action | mark the window as started also from the result of this clock (`w_tt_res_started`), and hold the window end while the active merged trigger of the window waits for its result. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-23 |
| Resolution | `rtl/m_canfd_txh.sv`: new `w_tt_res_started` (result valid, trigger valid, same buffer, started), used in the window-started condition; `w_tt_win_end` gated off while the active merged trigger of the window is in RESULT (12 lines incl. comments). Ledger `BUG-614/runs.json` (runs check PASS): `BUG-614_before_1` FAIL, `BUG-614_after_1` PASS (`cova_txh_tt`), neighbours `BUG-614_after_nb1` (`b2_txh_217`), `BUG-614_after_nb2` (`tb_sys_ttw`, TT_EN_N=1) and `BUG-614_after_nb3` (`tb_sys_tt`, TT_EN_N=1) PASS; also `tb_sys_ttb`, `b2_txh_220`, `cova_txh_cancel` and the 25 `cova_txh_*` builds PASS. HDS unchanged (REQ-TT-009 already states it). Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
| Status | Closed |

### BUG-615 Encoding of cfd_tt_tmark.tm_src: the CSR description and the RTL (and DEC-159) disagree

| Field | Value |
|---|---|
| ID | BUG-615 |
| Title | Encoding of cfd_tt_tmark.tm_src: the CSR description and the RTL (and DEC-159) disagree |
| Review ID | New, found by the coverage-closure test `tb_covb_tt.sv` (COV-B, 2026-12-23) |
| Testcase | `covb_tt_enc` (`tb_covb_tt` CASE=12 L2=1, in the COV-B block of the regression; its tm_src checks now expect the HDS encoding 0 local, 1 cycle) |
| Seed | 1 (directed) |
| Reproduction | session script `scripts/covB/run_csrenc.sh` (plain Verilator build of `tb_covb_tt` -GCASE=12 -GL2=1); log `output/covB_csrenc/run.log` of the session folder |
| Symptom | `FAIL tm_src 0 (CSR: cycle time): time mark met by base 1, expected 2 (cycle)` and `FAIL tm_src 1 (CSR: local time): time mark met by base 2, expected 1 (local)`: with `tm_src` 0 the time mark is compared with the local time, with 1 with the cycle time. |
| Expected | Two sources disagree. `spec/regs_canfd.json` (REF-005, field `cfd_tt_tmark.tm_src`): "0x0 cycle time; 0x1 local time; 0x2 global time; 0x3 reserved". HDS DEC-159 and `tb_sys_ttm.sv` use `tm_src` 1 for the cycle time ("`cfd_tt_tmark` = 550 on the cycle time (`tm_src` 1)"), which is what `rtl/m_canfd_tt.sv` `p_com_tt_time_src` does (0 local, 1 cycle, 2 global, 3 local). HDS 10.13.9 gives no code values. |
| Root-cause analysis | `rtl/m_canfd_tt.sv` lines 565-570 decode 2'd0 as the local time and 2'd1 as the cycle time; the CSR workbook was written with the opposite order. Code 3 (reserved in the CSR) gives the local time. |
| Evidence | `output/covB_csrenc/run.log` (session folder): 5 checks, 5 errors (2 of them this bug) |
| Classification | Specification ambiguity |
| Proposed action | Question to the engineer: which encoding is the product one? (A) keep the RTL and DEC-159 and correct the CSR description of `tm_src` (0 local, 1 cycle, 2 global, 3 reserved = local); (B) follow the CSR: swap the case items 2'd0 / 2'd1 in `p_com_tt_time_src` (2 lines) and change `tb_sys_ttm.sv` to `tm_src` 0. No change made (HDS ambiguous: brief rule). |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-23 |
| Resolution | No RTL change. The CSR description of `cfd_tt_tmark.tm_src` becomes "0x0 local time; 0x1 cycle time; 0x2 global time (level 2); 0x3 reserved (local time)"; the change is part of the B4 workbook edit and regeneration (`spec/CAN_FD_Controller_CSR.xlsx`, `spec/regs_canfd.json`, generated `spec/csr`). HDS 10.13.9 states the code values. `covb_tt_enc` checks them (PASS). Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Decision basis: standing directive 2026-12-22: the HDS rules, RTL and HDS agree; DEC-159 and `tb_sys_ttm` use `tm_src` 1 = cycle time. |
| Status | Closed |

### BUG-616 Encoding of cfd_tt_clk.sws: the RTL does not follow the CSR description

| Field | Value |
|---|---|
| ID | BUG-616 |
| Title | Encoding of cfd_tt_clk.sws: the RTL does not follow the CSR description |
| Review ID | New, found by the coverage-closure test `tb_covb_tt.sv` (COV-B, 2026-12-23) |
| Testcase | `covb_tt_enc` (`tb_covb_tt` CASE=12 L2=1, COV-B block of the regression) |
| Seed | 1 (directed) |
| Reproduction | as BUG-615 (`scripts/covB/run_csrenc.sh`, `output/covB_csrenc/run.log`) |
| Symptom | `info sws 1: stop-watch 002c, local 003a cycle 002c global 102c` (cycle time captured), `sws 2: stop-watch 1032 ... global 1032` (global), `sws 3: stop-watch 0045, local 0045` (local); FAIL lines for sws 1, 2 and 3. |
| Expected | `spec/regs_canfd.json` (REF-005, field `cfd_tt_clk.sws`): "0x0 stop-watch off; 0x1 local time; 0x2 cycle time; 0x3 global time"; HDS 10.13.9 and REQ-TT-007 name the sources in the same order ("local, cycle or global time") but give no code values. The RTL captures cycle / global / local for 1 / 2 / 3. |
| Root-cause analysis | `rtl/m_canfd_tt.sv` lines 572-577 decode `i_swatch_src` with the same table as `tm_src` (0 local, 1 cycle, 2 global, default local) while code 0 means 'off' (`w_swatch_en = |i_swatch_src`, line 1396); so the global time is selected by 2, not 3, and code 3 falls into the default. |
| Evidence | `output/covB_csrenc/run.log` (session folder): 3 of the 5 errors |
| Classification | RTL defect (the decode ignores that code 0 is 'off': the CSR, ISO 11898-4 TTOCN.SWS and the HDS order all give 1 local, 2 cycle, 3 global) |
| Proposed action | Question to the engineer: (A) follow the CSR and the HDS order: decode 1 local, 2 cycle, 3 global in `p_com_tt_time_src` (3 lines of the swatch case); (B) keep the RTL and correct the CSR description (1 cycle, 2 global, 3 local). The answer of BUG-615 should decide both fields together. No change made (code values not in the HDS, the two documents disagree: brief rule). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-23 |
| Resolution | `rtl/m_canfd_tt.sv` `p_com_tt_time_src`: the swatch case labels become 2'd1 local, 2'd2 cycle, 2'd3 global (3 labels, comment). Ledger `BUG-616/runs.json` (runs check PASS): `BUG-616_before_1` FAIL (`covb_tt_enc`, 3 sws errors), `BUG-616_after_1` PASS; neighbours `tt_b3_swatch`, `covb_tt_tsrc`, `covb_tt_tsrc_l1` PASS (`logs/BUG-616_after.txt` of the session). Lint TT_EN=1 L2=1 identical before and after (94 lines, `lint_before_tt.log` / `lint_after_tt.log`). HDS 10.13.9 states the code values. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Decision basis: per session goal 'auto fix bugs with less RTL changes'; the CSR is the only source with code values and the HDS order agrees. |
| Status | Closed |

### BUG-617 spec/regs_canfd.json lags the generated register block

| Field | Value |
|---|---|
| ID | BUG-617 |
| Title | spec/regs_canfd.json lags the generated register block: cfd_ctrl.init_stp_en, init_bo_en, cfd_pn_cfg.pnf_upd missing, cfd_ctrl.init rw instead of rwi |
| Review ID | New, found by the coverage closure COV-C (2026-12-23) while generating the register table of `tb_covc_csr` |
| Testcase | `verification/env/tools/gen_csr_table.py spec/regs_canfd.json rtl/csr/m_vlsit_csr_canfd.sv <out>` (6 description/port mismatches; `tb_covc_csr` fails on any mismatch) and `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` (4 differences) |
| Seed | - (static comparison) |
| Reproduction | the two commands above from the IP folder; outputs `output/covC_regs_canfd_vs_rtl.txt` and `output/covC_json_compare.txt` of the session folder |
| Symptom | regs_canfd.json versus debug.json: `cfd_ctrl.init` rw versus rwi; `cfd_ctrl.init_bo_en` missing versus [19] rw reset 1; `cfd_ctrl.init_stp_en` missing versus [20] rw reset 1; `cfd_pn_cfg.pnf_upd` missing versus [2] rwi reset 0; against the RTL port list: `cfd_ctrl.init is rw in the JSON but the block has the hardware load port i_hw_we_cfd_ctrl_init`, ports `o_cfd_ctrl_init_stp_en`, `o_cfd_ctrl_init_bo_en`, `o_cfd_pn_cfg_pnf_upd`, `i_hw_we_/i_hw_wdata_cfd_pn_cfg_pnf_upd` match no field. |
| Expected | `spec/regs_canfd.json` describes the same registers as the workbook that generated `rtl/csr/m_vlsit_csr_canfd.sv`. The generation record `spec/csr/debug.json` (CSR_GENERATED.md, 2026-12-09), the RTL and the HDS (DEC-110: `cfd_ctrl.init` rwi, `cfd_pn_cfg.pnf_upd` [2] rwi; DEC-112: `init_stp_en` [20], `init_bo_en` [19] rw reset 1; REQ-ERR-003, REQ-PWR-001) agree; only `regs_canfd.json` is older. |
| Root-cause analysis | The workbook changes of DEC-110 / DEC-112 (2026-11-11) were made in `CAN_FD_Controller_CSR.xlsx` and the block regenerated, but `spec/regs_canfd.json` was not exported again. The RTL behaviour is correct; the four fields are verified by `covc_csr_n1` / `_n8` from `spec/csr/debug.json` (reset values, rw / rwi rules, hardware load). Consumers of `regs_canfd.json` checked: `make_regpar_map.py` (names and offsets only) and `can_safety_model.py` (`cfd_saf_sts` / `cfd_saf_rct` only) are not affected. |
| Evidence | `output/covC_json_compare.txt`, `output/covC_regs_canfd_vs_rtl.txt` (session folder); `covc_csr_n1` / `covc_csr_n8` PASS with `spec/csr/debug.json`. 2026-12-24: `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` prints 0 differences on commit 43adf50; the engineer decision is still Pending. |
| Classification | Specification defect (register description file out of date; no RTL change) |
| Proposed action | Update document: in the B4 workbook regeneration export `spec/regs_canfd.json` from the same workbook, then `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` must print 0 differences. Not edited here (B4 owns the workbook and the JSON). |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-25 |
| Resolution | Document update only, no RTL change: `spec/regs_canfd.json` was brought in line with the workbook in commit 43adf50. `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` prints 0 differences (run again on 2026-12-25). |
| Status | Closed |

### BUG-619 FIFO get index stays on a buffer that left the FIFO without success, so a re-request overtakes older requests

| Field | Value |
|---|---|
| ID | BUG-619 |
| Title | FIFO get index stays on a buffer that left the FIFO without success, so a re-request overtakes older requests |
| Review ID | New, found by `tb_b6x_txh` MODE 1 against `can_tx_model.py` (B6-X, BUG-605 evidence work, 2026-12-23) |
| Testcase | `b6x_txh_retry` (tb_b6x_txh MODE=1, vectors `can_tx_model.py cmpvectors <out> 40 2 retry`) |
| Seed | 2 (vector generator) |
| Reproduction | `python3 verification/env/run_regression.py b6x_txh_retry` |
| Symptom | Scenario 15 (FIFO mode): after a FIFO buffer was cancelled (or hit its retry limit / dar) and software requested it again, the handler offered it before older pending FIFO requests: `buffer 10 offered (got 2 ...)`, then the order stays shifted (8 errors). |
| Expected | HDS 10.12.8: FIFO candidate is "the first buffer from the get index that has a request"; a cancelled buffer is skipped: "the get index moves over buffers without a request"; REQ-MSG-015. |
| Root-cause analysis | `rtl/m_canfd_txh.sv`: `reg_fifo_gidx` advanced only after a successful transmission of the head. When the head left without success its request fell, the head moved to the next requested buffer, but the get index stayed on the old buffer, so a new request of that buffer made it the head again ahead of older requests. |
| Evidence | Ledger `BUG-619/runs.json` (runs check PASS): `BUG-619_before_1` FAIL (RTL without the fix, 8 errors, `before_run.log`), `BUG-619_after_1` PASS (`after_run.log`); neighbours `cova_txh_fifo`, `cova_txh_cancel` PASS, `tb_sys_fifo` PASS (1234 checks); also `cova_txh_retry`, `b2_txh_208` PASS (`logs/BUG-619_after_nb.txt` of the session). Lint m_canfd_top default identical before/after (94 lines). |
| Classification | RTL defect |
| Proposed action | Move the get index to the current head when the buffer at the get index has no request (FIFO mode only). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-23 |
| Resolution | `rtl/m_canfd_txh.sv`: 3 lines plus comment in the FIFO index update: `if (!qmode && w_fifo_head_valid && !w_req_eff[ded_num + reg_fifo_gidx]) reg_fifo_gidx <= head_idx - ded_num;`. Test `b6x_txh_retry` registered in the B6-X block. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
| Status | Closed |

### BUG-620 NumAct is limited to 17 bits: the level-2 drift compensation is rejected with gte for a fast slave with a large NumCfg

| Field | Value |
|---|---|
| ID | BUG-620 |
| Title | NumAct is limited to 17 bits: the level-2 drift compensation is rejected with gte for a fast slave with a large NumCfg |
| Review ID | New, found while the level-2 system test of BUG-608 was written (2026-12-24) |
| Testcase | `b6x_tt_drift_max` (tb_b6x_tt CASE=3, L2=1, NUMCFG3=65504, DENOM3=8190) |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_regression.py b6x_tt_drift_max` |
| Symptom | With NumCfg 131040 (the example of HDS 10.13.2) a slave that is +500 ppm or faster raises `gte` and is not compensated, although the deviation is far inside SDL (31 of 115 checks fail). |
| Expected | REQ-TT-012 and HDS 10.13.8: NumAct_new is used when it is inside SDL = 2^(ldsdl + 5) of NumCfg; TEST-054 asks for slaves of -500 to +500 ppm. |
| Root-cause analysis | `rtl/m_canfd_tt.sv` kept NumAct in 17 bits and rejected each quotient above 131071 (`w_div_quotient_nxt[32:17] == 0`). NumCfg + SDL can reach 131071 + 4096. The earlier test used the smallest NumCfg (65536) only. |
| Evidence | Ledger `BUG-620/runs.json` (runs check PASS): `BUG-620_before_1` FAIL (31 errors), `BUG-620_after_1` PASS, `b6x_tt_drift` PASS. Lint m_canfd_top -Wall with TT off, level 1 and level 2: 17 warnings before and after. System test `tb_sys_ttl2` with NumCfg 131040 (NTU_NUMCFG=65504, NTU_DENOM=8190, NTU_LDSDL=4), three nodes: `BUG-620_before_sys` FAIL (8 of 58 checks: false `gte`, `qcs` 0, 7 to 9 NTU drift per 3900 NTU), `BUG-620_after_sys` PASS (58 checks); with NumCfg 96000 PASS (58). Neighbours on the fixed RTL with the assertions: tb_sys_tt, ttb, ttg, ttm, ttn, ttr, ttw, trgp, txr (189), fifo (1234), smoke (25) PASS, no assertion failure. An earlier system run with SDL 256 was discarded: its deviation (262 counts) is above that SDL, so `gte` was correct there. |
| Classification | RTL defect |
| Proposed action | Widen NumAct, the drift candidate, its distance and SDL to 18 bits and the product and divider to 34 bits. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-24 |
| Resolution | `rtl/m_canfd_tt.sv`: widths only, and one more divider step (34 CAN clocks). HDS 10.13.8 updated. Decision basis: session goal "auto fix bugs with less RTL changes"; the engineer agreed to keep the fix on 2026-12-25. Commit 55d4846 on branch test/bug-605-608, merged into main on 2026-12-25. Ledger `BUG-620/runs.json` (runs check PASS): `BUG-620_before_1` FAIL, `BUG-620_after_1` PASS. Unit regression of the commit: 216 of 216 PASS (215 in WSL; `param_elab` on Windows, because WSL has no yosys-slang). |
| Status | Closed |

### BUG-621 A transmitter that loses the arbitration in the IDE bit continues with its own frame format

| Field | Value |
|---|---|
| ID | BUG-621 |
| Title | A transmitter that loses the arbitration in the IDE bit continues with its own frame format |
| Review ID | New, found by the arbitration review of 2026-12-25 (engineer's order: review every issue of this kind), severity High |
| Testcase | `bsp_arb_sweep` (`tb_bsp_arb_sweep`), system test `tb_sys_arbmx` (SYS-C-45) |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py bsp_arb_sweep` |
| Symptom | Two nodes send the same base identifier: a base remote frame (IDE dominant) and an extended frame. The extended node loses in the IDE bit but goes on to the identifier extension instead of the control field. It decodes the rest of the frame at wrong positions, sends an error flag into the frame of the winner or loses it. |
| Expected | REQ-FUNC-004: the loser becomes a receiver of that frame. |
| Root-cause analysis | `rtl/m_canfd_bsp.sv`, `w_frame_xtd = reg_tx_role ? reg_tx_xtd : w_rx_bit`: in the clock of the loss `reg_tx_role` is still 1, so the next state follows the own format (`ENUM_ST_ID_B`) and not the received IDE bit. |
| Evidence | Sweep of 9408 cases, all ordered pairs of the six frame types at every arbitration bit. Old RTL: 2835 of 9408 cases failed; without FD frames 1005 of 4160, without remote frames 1292 of 6272. Fixed RTL: 0 failed in the three builds, every matrix point hit. System test: 66 rounds of three nodes. Old RTL: failed with 44 error frames on the bus (run `tb_sys_arbmx_20261225T170310_814132Z`). Fixed RTL: 4528 checks, 0 errors, 198 frames, no error frame (run `tb_sys_arbmx_20261225T182842_477130Z`). |
| Classification | RTL defect |
| Proposed action | Use the received bit in the clock of the loss: `(reg_tx_role & ~w_arb_loss) ? reg_tx_xtd : w_rx_bit`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_bsp.sv` changed as proposed. Verilator lint of `m_canfd_top` before and after: 17/17 warnings (default), 17/17 (TT_EN = 1), 20/20 (FD_EN = 0), no new warning. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-622 A Classic transmitter that loses the arbitration to an FD frame reports a false stuff-count error

| Field | Value |
|---|---|
| ID | BUG-622 |
| Title | A Classic transmitter that loses the arbitration to an FD frame reports a false stuff-count error |
| Review ID | New, found by the arbitration review of 2026-12-25 (engineer's order: review every issue of this kind), severity High |
| Testcase | `bsp_arb_sweep` (`tb_bsp_arb_sweep`), system test `tb_sys_arbmx` (SYS-C-45) |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py bsp_arb_sweep` |
| Symptom | A Classic node loses after at least one stuff bit was on the bus and the winner is an ISO FD frame. The loser rejects the correct frame with a CRC error, gives no ACK and sends an error flag, so the frame of the winner is destroyed for all nodes and sent again. |
| Expected | REQ-FUNC-004, REQ-FUNC-003: the loser receives the FD frame. |
| Root-cause analysis | `rtl/m_canfd_bsp.sv`, input `i_iso_fd` of `u_canfd_stuf`: a transmitter of a Classic frame did not count the stuff bits before the loss, so the count was too small when it was compared with the stuff count field of the FD frame. |
| Evidence | Sweep of 9408 cases, all ordered pairs of the six frame types at every arbitration bit. Old RTL: 2835 of 9408 cases failed; without FD frames 1005 of 4160, without remote frames 1292 of 6272. Fixed RTL: 0 failed in the three builds, every matrix point hit. System test: 66 rounds of three nodes. Old RTL: failed with 44 error frames on the bus (run `tb_sys_arbmx_20261225T170310_814132Z`). Fixed RTL: 4528 checks, 0 errors, 198 frames, no error frame (run `tb_sys_arbmx_20261225T182842_477130Z`). |
| Classification | RTL defect |
| Proposed action | Count the dynamic stuff bits of every frame up to its FDF bit (term `w_arb_bit`). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_bsp.sv` changed as proposed. Verilator lint of `m_canfd_top` before and after: 17/17 warnings (default), 17/17 (TT_EN = 1), 20/20 (FD_EN = 0), no new warning. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-623 A Classic frame received after a lost arbitration is stored with BRS = 1

| Field | Value |
|---|---|
| ID | BUG-623 |
| Title | A Classic frame received after a lost arbitration is stored with BRS = 1 |
| Review ID | New, found by the arbitration review of 2026-12-25 (engineer's order: review every issue of this kind), severity Medium |
| Testcase | `bsp_arb_sweep` (`tb_bsp_arb_sweep`), system test `tb_sys_arbmx` (SYS-C-45) |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py bsp_arb_sweep` |
| Symptom | An FD node with BRS = 1 loses to a Classic frame. The Rx element of the Classic frame has the BRS bit (word 1 bit 20) set and `cfd_sts.rbrs` shows 1. |
| Expected | The Rx element carries the flags of the received frame; a Classic frame has no BRS bit. |
| Root-cause analysis | `rtl/m_canfd_bsp.sv`, `reg_frame_brs`: loaded with the own value at the start and rewritten only in the BRS bit, which a Classic frame does not have. |
| Evidence | Sweep of 9408 cases, all ordered pairs of the six frame types at every arbitration bit. Old RTL: 2835 of 9408 cases failed; without FD frames 1005 of 4160, without remote frames 1292 of 6272. Fixed RTL: 0 failed in the three builds, every matrix point hit. System test: 66 rounds of three nodes. Old RTL: failed with 44 error frames on the bus (run `tb_sys_arbmx_20261225T170310_814132Z`). Fixed RTL: 4528 checks, 0 errors, 198 frames, no error frame (run `tb_sys_arbmx_20261225T182842_477130Z`). |
| Classification | RTL defect |
| Proposed action | Clear `reg_frame_brs` at the lost arbitration. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_bsp.sv` changed as proposed. Verilator lint of `m_canfd_top` before and after: 17/17 warnings (default), 17/17 (TT_EN = 1), 20/20 (FD_EN = 0), no new warning. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-624 A frame received after a lost arbitration is stored with old identifier, ESI and data bits

| Field | Value |
|---|---|
| ID | BUG-624 |
| Title | A frame received after a lost arbitration is stored with old identifier, ESI and data bits |
| Review ID | New, found by the arbitration review of 2026-12-25 (engineer's order: review every issue of this kind), severity Medium |
| Testcase | `bsp_arb_sweep` (`tb_bsp_arb_sweep`), system test `tb_sys_arbmx` (SYS-C-45) |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py bsp_arb_sweep` |
| Symptom | The receive registers keep the values of the previous frame. A base frame gets the old identifier bits 17 to 0, a Classic frame the old ESI bit, and the bytes after the DLC hold data of an earlier frame. |
| Expected | The same record as for a node that did not transmit: unused bits and bytes are 0. |
| Root-cause analysis | `rtl/m_canfd_bsp.sv`, `p_ff_rx_header` and `p_ff_rx_payload`: cleared only at the SOF of a received frame (`w_rx_sof_start`), not at the SOF of an own frame that can become a received frame. |
| Evidence | Sweep of 9408 cases, all ordered pairs of the six frame types at every arbitration bit. Old RTL: 2835 of 9408 cases failed; without FD frames 1005 of 4160, without remote frames 1292 of 6272. Fixed RTL: 0 failed in the three builds, every matrix point hit. System test: 66 rounds of three nodes. Old RTL: failed with 44 error frames on the bus (run `tb_sys_arbmx_20261225T170310_814132Z`). Fixed RTL: 4528 checks, 0 errors, 198 frames, no error frame (run `tb_sys_arbmx_20261225T182842_477130Z`). |
| Classification | RTL defect |
| Proposed action | Clear the registers at the start of an own frame too (`w_rx_clear`). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_bsp.sv` changed as proposed. Verilator lint of `m_canfd_top` before and after: 17/17 warnings (default), 17/17 (TT_EN = 1), 20/20 (FD_EN = 0), no new warning. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-625 cfg_fix does not show a value that software writes in the current INIT phase

| Field | Value |
|---|---|
| ID | BUG-625 |
| Title | cfg_fix does not show a value that software writes in the current INIT phase |
| Review ID | New, found by the regression of 2026-12-26 (`tb_sys_b4_cfg`, case B4-117) |
| Testcase | `tb_sys_b4_cfg` (`-DSAF_MASK_N=1`), case B4-117 |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_b4_cfg verification/sva/canfd_sva_bind.sv --assert +define+SAF_MASK_N=1` |
| Symptom | Software sets INIT, waits for `init_ack` (FD-02) and writes a wrong timing value. (1) Illegal tuple: `cfg_fix` stays 0 while INIT = 1 and rises only after INIT is cleared. (2) Single value above its limit (`nprop` code 500, clamped): `cfg_fix` is 0 while INIT = 1 and also 20 us after INIT is cleared; it is seen only when INIT is set again. |
| Expected | REQ-ERR-005 and HDS 10.6.1: a clamped value sets `cfg_fix` while INIT is set; an illegal tuple sets it and holds it. |
| Root-cause analysis | `rtl/m_canfd_cdc.sv`, `p_ff_cfg_snapshot`: the CAN domain copies the configuration only when INIT changes. A value written after the rising copy is checked only in the few clocks before INIT falls in the CAN domain. For a clamped value `o_cfg_fix_event` of `m_canfd_btl` is high only in these clocks. The case B4-117 passed earlier because its write reached the BUS registers before the rising copy was taken; this is the hazard that BUG-611 closed. |
| Evidence | Measurement with the same stimulus on both RTL versions, 2026-12-26. With the wait for `init_ack`: old RTL (855ab97) and new RTL give the same values in all steps, so the defect is older than the BUG-611 change. Without the wait: old RTL shows `cfg_fix` = 1 with INIT = 1, new RTL ignores the early write. Runs `tb_sys_cfgprobe_20261226T153548_880619Z` (old), `tb_sys_cfgprobe_20261226T154704_383369Z` (new). Failing regression run: `tb_sys_b4_cfg_20261226T145308_350709Z` (1 of 25 checks). |
| Classification | RTL defect |
| Proposed action | Keep the result of the last check for a clamped value after INIT is cleared, so that `cfg_fix` shows both cases after INIT is cleared; state in HDS 10.6.1 that the check of a new value takes place when INIT is cleared; change the check of B4-117 with INIT = 1 and add the clamped value. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_btl.sv`: new output `o_cfg_fix_hold`, which takes the result when INIT is cleared; `rtl/m_canfd_top.sv` drives `cfd_sts.cfg_fix` from it; `rtl/m_canfd_dcls.sv` generated again (one more compared bit). HDS REQ-ERR-005 and 10.6.1, test case B4-117 extended. Runs: `tb_sys_b4_cfg_20261226T215455_306539Z` FAIL on the old RTL, `tb_sys_b4_cfg_20261227T005655_862902Z` PASS (29 checks). Same defect as CAN_07 of the external list. Lint unchanged in three configurations. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-626 cfd_sts.pxe depends on the format of the last stored frame

| Field | Value |
|---|---|
| ID | BUG-626 |
| Title | cfd_sts.pxe depends on the format of the last stored frame |
| Review ID | New, external list `CAN_bug_report.xlsx`: CAN_31; REQ-FUNC-020 |
| Testcase | `tb_sys_canbug` (SYS-C-46), case P |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_canbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | A protocol exception (recessive res bit) does not show in `cfd_sts.pxe` when no FD frame was stored since the reset; after one FD frame it does. |
| Expected | `pxe` = 1 from the protocol exception to the start of the next frame. |
| Root-cause analysis | `rtl/m_canfd_bsp.sv`: `o_sts_pxe` used `reg_rx_frame_fd`, the FDF bit of the last stored frame, and not the frame in which the exception happens. |
| Evidence | Old RTL: run `tb_sys_canbug_20261227T004048_381192Z`, 11 of 39 checks fail, for this bug: "BUG-626: pxe 0 at 1 of 2 protocol exceptions". Fixed RTL: run `tb_sys_canbug_20261227T004043_872780Z`, 39 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Set one flag from the event `w_pxe_event` (or the restricted-operation exception) and clear it at the next frame start. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_bsp.sv`: `reg_sts_pxe` replaces `reg_rest_pxe` and `reg_rx_res`. Lint of `m_canfd_top` unchanged in three configurations. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-627 The transmitter loses its res bit when the edge from FDF to res comes early

| Field | Value |
|---|---|
| ID | BUG-627 |
| Title | The transmitter loses its res bit when the edge from FDF to res comes early |
| Review ID | New, external list `CAN_bug_report.xlsx`: CAN_32; REQ-BTL-006 |
| Testcase | `tb_sys_canbug` (SYS-C-46), case S |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_canbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | A dominant edge in PHASE_SEG2 of the FDF bit makes the transmitter send the res bit recessive. It then sees a bit error, sends an error flag and TEC rises by 8. |
| Expected | The hard synchronization starts the res bit, and the transmitter sends it dominant. |
| Root-cause analysis | `rtl/m_canfd_btl.sv`, `p_ff_btl_tx_point`: a hard synchronization with `i_hs_edl` gave no transmit point, although it ends the FDF bit. Same mechanism as DEC-174, which had left this case out. |
| Evidence | Old RTL: run `tb_sys_canbug_20261227T004048_381192Z`, 11 of 39 checks fail, for this bug: "BUG-627: res bit sent recessive in 1 of 2 frames". Fixed RTL: run `tb_sys_canbug_20261227T004043_872780Z`, 39 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Give the transmit point also for the synchronization from FDF to res in PHASE_SEG2. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_btl.sv`: term `~i_hs_edl` removed; bit timing model and HDS 10.6.4 changed the same way. Lint of `m_canfd_top` unchanged in three configurations. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-628 The interrupt causes tx_emp and rxb_new are never set

| Field | Value |
|---|---|
| ID | BUG-628 |
| Title | The interrupt causes tx_emp and rxb_new are never set |
| Review ID | New, external list `CAN_bug_report.xlsx`: CAN_20 (`tx_emp`); `rxb_new` found here; REQ-IF-004 |
| Testcase | `tb_sys_canbug` (SYS-C-46), case E and X |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_canbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | `cfd_irq_raw` bit 11 stays 0 when the last Tx request ends, and bit 8 stays 0 when a dedicated Rx buffer stores a frame. |
| Expected | Both causes are defined in the interrupt table of the HDS and in the register workbook. |
| Root-cause analysis | `rtl/m_canfd_top.sv`: both bits of `u_irq.i_event_local_bus` were tied to 0 (DEC-113: "have no producer"). |
| Evidence | Old RTL: run `tb_sys_canbug_20261227T004048_381192Z`, 11 of 39 checks fail, for this bug: "BUG-628: cfd_irq_raw 00001000: tx_emp 0 after the last request". Fixed RTL: run `tb_sys_canbug_20261227T004043_872780Z`, 39 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Connect the new-data set pulses to `rxb_new` and the falling edge of the pending requests to `tx_emp`; no `tx_emp` for requests that a software reset removes. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_irq.sv` (edge detect), `rtl/m_canfd_top.sv` (connections). Lint of `m_canfd_top` unchanged in three configurations. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-629 No event when the node leaves bus-off, error passive or error warning

| Field | Value |
|---|---|
| ID | BUG-629 |
| Title | No event when the node leaves bus-off, error passive or error warning |
| Review ID | New, external list `CAN_bug_report.xlsx`: CAN_08 (bus-off); the other two found here; REQ-IF-004 |
| Testcase | `tb_sys_canbug` (SYS-C-46), case B |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_canbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | After the recovery `bo` is 0 but `cfd_irq_raw.bus_off` is not set again; the same for `err_psv` and `err_wrn`. |
| Expected | Register workbook: the event is set when the controller entered or left the state. |
| Root-cause analysis | `rtl/m_canfd_eml.sv` gives an event at the rising edge only. The bus-off event also requests INIT, so the exit cannot simply use the same pulse. |
| Evidence | Old RTL: run `tb_sys_canbug_20261227T004048_381192Z`, 11 of 39 checks fail, for this bug: "BUG-629: cfd_irq_raw 00000000: bus_off 0 after the exit". Fixed RTL: run `tb_sys_canbug_20261227T004043_872780Z`, 39 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Detect the falling edges of the synchronized status levels in `m_canfd_irq`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_irq.sv` and its connection. INIT stays 0 at the exit (checked). Lint of `m_canfd_top` unchanged in three configurations. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-630 A Classic-only node must program a legal data timing

| Field | Value |
|---|---|
| ID | BUG-630 |
| Title | A Classic-only node must program a legal data timing |
| Review ID | New, external list `CAN_bug_report.xlsx`: CAN_24; REQ-ERR-005 |
| Testcase | `tb_sys_canbug` (SYS-C-46), case D |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_canbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | With `fdoe` = 0 and `cfd_dbt` = 0 the node does not leave INIT (`init_ack` stays 1). |
| Expected | The data timing is not used with `fdoe` = 0 and does not block the node. |
| Root-cause analysis | `rtl/m_canfd_btl.sv`: the check included the data tuple whenever PARA_CANFD_FD_EN = 1. This was the documented behavior (HDS 10.6.1), so it is a change of the specification. |
| Evidence | Old RTL: run `tb_sys_canbug_20261227T004048_381192Z`, 11 of 39 checks fail, for this bug: "BUG-630: cfd_sts 00002004: cfd_dbt = 0 rejected with fdoe = 0". Fixed RTL: run `tb_sys_canbug_20261227T004043_872780Z`, 39 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Check the data fields only with `fdoe` = 1. The external list also asks for it with `brse` = 0; not done, because such a node receives frames with BRS = 1 (measured) and would sample them with an illegal timing. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_btl.sv` (input `i_cfd_ctrl_fdoe`), `m_canfd_top.sv`, `m_canfd_dcls.sv` generated again; HDS REQ-ERR-005, 10.6.1. Lint of `m_canfd_top` unchanged in three configurations. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-631 cfg_fix reads 1 after a hardware reset

| Field | Value |
|---|---|
| ID | BUG-631 |
| Title | cfg_fix reads 1 after a hardware reset |
| Review ID | New, external list `CAN_bug_report.xlsx`: CAN_03; REQ-ERR-005 |
| Testcase | `tb_sys_canbug` (SYS-C-46), case R |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_canbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | `cfd_sts` reads 0x2004 after the reset. |
| Expected | Reset value 0 of the register workbook; the flag reports the attempt to leave INIT. |
| Root-cause analysis | `rtl/m_canfd_top.sv`: `cfg_fix` followed `~o_timing_cfg_valid`, and the reset values of the timing fields are not a legal tuple. |
| Evidence | Old RTL: run `tb_sys_canbug_20261227T004048_381192Z`, 11 of 39 checks fail, for this bug: "BUG-631: cfd_sts 00002004: cfg_fix 1 after the reset, expected 0". Fixed RTL: run `tb_sys_canbug_20261227T004043_872780Z`, 39 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Drive `cfg_fix` only from the result taken when INIT is cleared (BUG-625). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-27 |
| Resolution | `rtl/m_canfd_btl.sv`, `rtl/m_canfd_top.sv`; HDS REQ-ERR-005, 10.6.1. Lint of `m_canfd_top` unchanged in three configurations. Commit 7451a30 on `main` (2026-12-28). Full regression: 212 of 212 unit tests and 70 of 70 system runs pass. |
| Status | Closed |

### BUG-632 A write to one Tx request bit removes the pending requests of the other buffers

| Field | Value |
|---|---|
| ID | BUG-632 |
| Title | A write to one Tx request bit removes the pending requests of the other buffers |
| Review ID | New, external bug list of 2026-12-28: CAN_39; REQ-MSG-007 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case Q; SVA-031 |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | Software writes the bit of one buffer in `cfd_txb_req` while other requests wait: the other requests disappear and their frames are never sent. `cfd_txb_cancel` and `cfd_txb_trtx` behave the same. |
| Expected | A written 0 changes nothing (REQ-MSG-024). |
| Root-cause analysis | `rtl/csr/m_vlsit_csr_canfd.sv`: the access `rwi` loads the whole written word. It was hidden by a test change of 2026-12-05: `tb_sys_txcd` was adapted to the RTL by writing all pending bits again. |
| Evidence | RTL before the fix: 14 of 18 checks of case Q fail, SVA-031 fails. Fixed RTL: case Q, 18 checks, 0 errors. Run before the fix: `tb_sys_ctlbug_20261228T194336_797356Z` (case Q). Same case on the fixed RTL: `tb_sys_ctlbug_20261228T212810_691756Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | New access type `w1s` in the register generator and in the three fields. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-28 |
| Resolution | `spec/CAN_FD_Controller_CSR.xlsx`, `spec/regs_canfd.json`, `spec/csr/*`, `rtl/csr/m_vlsit_csr_canfd.sv`; `tb_sys_txcd` writes single bits again; HDS REQ-MSG-024, DEC-186. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-633 The soft reset does not clear the interrupt flag hpm

| Field | Value |
|---|---|
| ID | BUG-633 |
| Title | The soft reset does not clear the interrupt flag hpm |
| Review ID | New, external bug list of 2026-12-28: CAN_05; REQ-RESET-003 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case R |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | `cfd_irq_raw.hpm` stays 1 after the soft reset although it is a flag of the Rx handler, which is reset. |
| Expected | Cleared, like the other flags of the reset units. |
| Root-cause analysis | `rtl/m_canfd_irq.sv`: the clear mask was 0x00A0FFFF. The HDS text had been written from the RTL, so the review did not see it. |
| Evidence | RTL before the fix: 2 of 7 checks of case R fail. Fixed RTL: case R, 7 checks, 0 errors. Run before the fix: `tb_sys_ctlbug_20261228T205620_778242Z` (case R). Same case on the fixed RTL: `tb_sys_ctlbug_20261228T212810_691756Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Mask 0x80A0FFFF. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-28 |
| Resolution | `rtl/m_canfd_irq.sv`; `tb_sys_srst` now injects all 32 flags; HDS REQ-RESET-003 text. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-634 Software cannot wake the node up

| Field | Value |
|---|---|
| ID | BUG-634 |
| Title | Software cannot wake the node up |
| Review ID | New, external bug list of 2026-12-28: CAN_35; REQ-PWR-005 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case W; SVA-034 |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | Software clears `cfd_ctrl.sleep_req` while the node sleeps: the node stays asleep until a bus or transceiver event. |
| Expected | The node wakes up and raises the wake request. |
| Root-cause analysis | `rtl/m_canfd_pwr.sv`: the state SLEEP had no exit for `sleep_req` = 0. |
| Evidence | RTL before the fix: 3 checks of case W fail and SVA-034 stops the run. Fixed RTL: case W, 12 checks, 0 errors. Run before the fix: `tb_sys_ctlbug_20261228T194336_797356Z` (case W). Same case on the fixed RTL: `tb_sys_ctlbug_20261228T212810_691756Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | New wake-up event from `sleep_req` = 0; the sleep entry also ends when the request is withdrawn. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-28 |
| Resolution | `rtl/m_canfd_pwr.sv`; HDS REQ-PWR-005, 10.15.2, 10.15.5. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-635 A software INIT cuts the frame on the bus

| Field | Value |
|---|---|
| ID | BUG-635 |
| Title | A software INIT cuts the frame on the bus |
| Review ID | New, external bug list of 2026-12-28: CAN_37; REQ-ERR-007 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case I, J; SVA-032 |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | INIT written during a frame stops the node at once: as transmitter the frame is destroyed for every node, as receiver the acknowledge is missing. |
| Expected | The frame is completed, then INIT is entered. |
| Root-cause analysis | The INIT level acted directly on the frame engine (documented in DEC-161). `tb_sys_initx` expected the cut frame. |
| Evidence | RTL before the fix: 56 of 186 checks of case I (first frame format) and 2 of 11 of case J fail, SVA-032 fails. Fixed RTL: case I, 1876 checks in three frame formats, and case J, 11 checks, 0 errors. Run before the fix: `tb_sys_ctlbug_20261228T205620_778242Z` (case J). Same case on the fixed RTL: `tb_sys_ctlbug_20261228T212810_691756Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | A software INIT waits in the CAN domain for the end of the frame or its error flag. An INIT set by the hardware (safety stop, bus-off, clock stop, TT stop, rejected timing) acts at once as before. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-28 |
| Resolution | `rtl/m_canfd_cdc.sv`, `m_canfd_bsp.sv`, `m_canfd_top.sv`, `m_canfd_dcls.sv` generated again; `tb_sys_initx`; HDS REQ-FUNC-023. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-636 cfd_ctrl.init reads 0 although the timing tuple was rejected

| Field | Value |
|---|---|
| ID | BUG-636 |
| Title | cfd_ctrl.init reads 0 although the timing tuple was rejected |
| Review ID | New, external bug list of 2026-12-28: CAN_06; REQ-ERR-005 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case T; SVA-033 |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | After a rejected timing tuple the node stays in INIT (`init_ack` = 1), but `cfd_ctrl.init` reads 0. |
| Expected | `init` reads 1. |
| Root-cause analysis | The rejection was visible only in `cfd_sts` (documented in REQ-ERR-005). |
| Evidence | RTL before the fix: 1 of 3 checks of case T fails, SVA-033 fails. Fixed RTL: case T, 3 checks, 0 errors. Run before the fix: `tb_sys_ctlbug_20261228T194336_797356Z` (case T). Same case on the fixed RTL: `tb_sys_ctlbug_20261228T212810_691756Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | The rejection loads `cfd_ctrl.init` with 1; a level keeps loading until the CAN domain has seen it. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-28 |
| Resolution | `rtl/m_canfd_cdc.sv`, `m_canfd_top.sv`; HDS REQ-ERR-005, 10.6.1. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-637 An illegal data timing keeps the node in INIT although brse = 0

| Field | Value |
|---|---|
| ID | BUG-637 |
| Title | An illegal data timing keeps the node in INIT although brse = 0 |
| Review ID | New, external bug list of 2026-12-28: CAN_16 and CAN_24, second part; REQ-ERR-005 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case D |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | With `fdoe` = 1, `brse` = 0 and an illegal `cfd_dbt` the node does not leave INIT. |
| Expected | The node starts; `cfg_fix` = 1. |
| Root-cause analysis | `rtl/m_canfd_btl.sv`: BUG-630 removed the check only for `fdoe` = 0. The case with `brse` = 0 was left out on purpose, and `tb_sys_canbug` expected it. |
| Evidence | RTL before the fix: case D: INIT is not left with `fdoe` = 1 and `brse` = 0. Fixed RTL: case D, 5 checks, 0 errors. Run before the fix: `tb_sys_ctlbug_20261228T194336_797356Z` (case D). Same case on the fixed RTL: `tb_sys_ctlbug_20261228T212810_691756Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | The data tuple blocks only with `brse` = 1. Limit: with an illegal data tuple the node cannot receive frames with a bit rate switch correctly; `cfg_fix` reports it. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-28 |
| Resolution | `rtl/m_canfd_btl.sv`, `m_canfd_top.sv`; `tb_sys_canbug` case D; HDS REQ-ERR-005, 10.6.1. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-638 A requested overload flag starts one bit too late

| Field | Value |
|---|---|
| ID | BUG-638 |
| Title | A requested overload flag starts one bit too late |
| Review ID | New, found by the monitor in `tb_sys_ctlbug`, not in the external list; REQ-FUNC-018, WF-052 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case O; SVA-020 |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | With the Rx path full, the overload flag starts in the second intermission bit. |
| Expected | It starts in the first intermission bit (ISO 11898-1:2024 6.6.21.3.2). |
| Root-cause analysis | `rtl/m_canfd_bsp.sv`: the request was taken at the sample point of the first intermission bit, so the flag could start only with the next bit. The first version of SVA-020 accepted this. |
| Evidence | RTL before the fix: 1 of 4 checks of case O fails, SVA-020 fails: both flags start in the second bit. Fixed RTL: case O, 4 checks, 0 errors. Run before the fix: `tb_sys_ctlbug_20261228T205620_778242Z` (case O). Same case on the fixed RTL: `tb_sys_ctlbug_20261228T212810_691756Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | The request is taken before the transmit point of the first intermission bit. Limit: with a nominal PHASE_SEG2 of two CAN clocks the full flag comes too late for the frame that fills the FIFO; an overload frame is requested only when the flag was set before (measured 2026-12-30). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `rtl/m_canfd_bsp.sv`; SVA-020; HDS 10.7.7, DEC-187. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-639 A wake acknowledge without a pending wake-up removes sleep_req and wakes the node

| Field | Value |
|---|---|
| ID | BUG-639 |
| Title | A wake acknowledge without a pending wake-up removes sleep_req and wakes the node |
| Review ID | New, independent review of the fixes of 2026-12-28; REQ-PWR-005 |
| Testcase | `tb_sys_ctlbug` (SYS-C-47), case W |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ctlbug verification/sva/canfd_sva_bind.sv --assert` |
| Symptom | Software writes `wake_ack` and directly after it `sleep_req`, or writes `wake_ack` while the node sleeps: `sleep_req` is cleared and the node leaves the sleep without a wake-up source. |
| Expected | `wake_ack` acts only on a pending wake-up; the node sleeps on. |
| Root-cause analysis | `rtl/m_canfd_pwr.sv`: one done pulse cleared both `wake_ack` and `sleep_req`, in every power state. Before BUG-634 this had no effect on a sleeping node; the fix of BUG-634 reads `sleep_req` = 0 as a wake-up by software and made it visible. |
| Evidence | RTL before the fix: 3 of 17 checks of case W fail, all three are the BUG-639 checks, run `tb_sys_ctlbug_20261229T020934_160838Z`. Fixed RTL: 17 checks, 0 errors, run `tb_sys_ctlbug_20261229T015623_584364Z`. Run of all cases on the fixed RTL with the assertions: `tb_sys_ctlbug_20261229T064936_721446Z`, 1941 checks, 0 errors. |
| Classification | RTL defect |
| Proposed action | Separate done pulse for `sleep_req`, given only for the acknowledge of a pending wake-up and for a refused request. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `rtl/m_canfd_pwr.sv`, `m_canfd_top.sv`, `m_canfd_cdc.sv` (one more bit); HDS REQ-PWR-005, DEC-189. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-640 An element with RTR = 1 is sent with zero data when PARA_CANFD_RTR_EN = 0

| Field | Value |
|---|---|
| ID | BUG-640 |
| Title | An element with RTR = 1 is sent with zero data when PARA_CANFD_RTR_EN = 0 |
| Review ID | New, check of the specification for the external list; REQ-FUNC-002 |
| Testcase | `tb_sys_cfgx`, build `b6y_cfg_min`, case X9 |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_regression.py b6y_cfg_min` |
| Symptom | In a build without remote frames, a Tx element with RTR = 1 and DLC > 0 is sent as a data frame, but all data bytes are 0. |
| Expected | The RTR bit is ignored; the data of the element is sent. |
| Root-cause analysis | `rtl/m_canfd_txh.sv`: the Tx handler still used the RTR bit and did not read the data. The fix of BUG-119 changed only the frame engine, and its test looked only at the RTR bit of the frame. |
| Evidence | RTL before the fix: 8 of 156 checks fail, all in case X9 (data bytes 00 at both receivers), run `regression_b6y_cfg_min_20261229T022642_197211Z`. Fixed RTL: 156 checks, 0 errors, run `regression_b6y_cfg_min_20261229T021137_709546Z` |
| Classification | RTL defect |
| Proposed action | The Tx handler uses the RTR bit only with `PARA_CANFD_RTR_EN` = 1. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-29 |
| Resolution | `rtl/m_canfd_txh.sv`, `m_canfd_top.sv` (parameter); HDS DEC-189. Commit 5fcab1f on `main` (2026-12-30). Closed on the direct tests by the order of the engineer (2026-12-30); the full regression passed after the closing (2026-12-30). |
| Status | Closed |

### BUG-641 Rule 6 is not applied after an overload flag

| Field | Value |
|---|---|
| ID | BUG-641 |
| Title | Rule 6 is not applied after an overload flag |
| Review ID | External bug report of 2026-12-30: New, found with CAN_51/52; REQ-ERR-002; ISO 11898-1:2024 8.1.4.2 f) |
| Testcase | b6_r7_ovl |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_ovl` |
| Symptom | Dominant bits after an overload flag do not raise TEC or REC. |
| Expected | +8 after 14 consecutive dominant bits counted from the start of the overload flag, and after each further 8. |
| Root-cause analysis | m_canfd_bsp.sv: the dominant run was counted only after an error flag. |
| Evidence | RTL before the fix: the new case of `b6_r7_ovl` fails. Fixed RTL: `b6_r7_ovl` passes. |
| Classification | RTL defect |
| Proposed action | The run is counted after both flags. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The run is counted after both flags. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_ovl_20261231T140824_852028Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-642 A transmitter reports a form error where it reads a wrong bit of its own

| Field | Value |
|---|---|
| ID | BUG-642 |
| Title | A transmitter reports a form error where it reads a wrong bit of its own |
| Review ID | External bug report of 2026-12-30: CAN_47; REQ-ERR-001 |
| Testcase | b6_r7_code |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_code` |
| Symptom | lec or dlec = 2 when a transmitter reads dominant in its CRC delimiter, ACK delimiter or EOF, or a wrong fixed stuff bit. |
| Expected | A transmitter reports the bit error (4 or 5). |
| Root-cause analysis | m_canfd_bsp.sv: the form check had no role condition. |
| Evidence | RTL before the fix: the new case of `b6_r7_code` fails. Fixed RTL: `b6_r7_code` passes. |
| Classification | RTL defect |
| Proposed action | For a transmitter these positions are bit errors. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | For a transmitter these positions are bit errors. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_code_20261231T141304_821920Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-643 A dominant ACK delimiter after a CRC error is counted as a form error

| Field | Value |
|---|---|
| ID | BUG-643 |
| Title | A dominant ACK delimiter after a CRC error is counted as a form error |
| Review ID | External bug report of 2026-12-30: CAN_48; REQ-FUNC-014 |
| Testcase | b6_r7_crc |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_crc` |
| Symptom | A receiver with a CRC error that reads a dominant ACK delimiter reports the form error, one bit before the CRC error flag. |
| Expected | The CRC error is reported and its flag starts at the first EOF bit. |
| Root-cause analysis | m_canfd_bsp.sv: the form check did not look at a pending CRC error. |
| Evidence | RTL before the fix: the new case of `b6_r7_crc` fails. Fixed RTL: `b6_r7_crc` passes. |
| Classification | RTL defect |
| Proposed action | A pending CRC error masks the form check of the ACK delimiter. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | A pending CRC error masks the form check of the ACK delimiter. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_crc_20261231T141500_283014Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-644 A bit error in an overload flag sets no error code and no error interrupt

| Field | Value |
|---|---|
| ID | BUG-644 |
| Title | A bit error in an overload flag sets no error code and no error interrupt |
| Review ID | External bug report of 2026-12-30: CAN_52; REQ-ERR-001 |
| Testcase | b6_r7_ovl |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_ovl` |
| Symptom | TEC or REC + 8, but lec and per_arb do not change. |
| Expected | The first error after a good frame sets lec = 5 and per_arb. |
| Root-cause analysis | m_canfd_bsp.sv: the error capture was limited to a frame. |
| Evidence | RTL before the fix: the new case of `b6_r7_ovl` fails. Fixed RTL: `b6_r7_ovl` passes. |
| Classification | RTL defect |
| Proposed action | The capture includes the overload flag. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The capture includes the overload flag. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_ovl_20261231T140824_852028Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-645 A bit error in the own active error flag does not start a new flag

| Field | Value |
|---|---|
| ID | BUG-645 |
| Title | A bit error in the own active error flag does not start a new flag |
| Review ID | External bug report of 2026-12-30: CAN_51; ISO 11898-1:2024 6.6.13 |
| Testcase | b6_r7_flag |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_flag` |
| Symptom | The flag goes on after a wrong bit. |
| Expected | A new error flag starts at the next bit; TEC or REC + 8. |
| Root-cause analysis | m_canfd_bsp.sv: only the counter reacted to the bit error. |
| Evidence | RTL before the fix: the new case of `b6_r7_flag` fails. Fixed RTL: `b6_r7_flag` passes. One added sub-case, the failed Tx result of a waiting frame after an error in the flag of a good frame, did not fail on the RTL before the fix. |
| Classification | RTL defect |
| Proposed action | The flag starts again. The failed Tx result is given only for a frame on the bus, so that a flag after a good frame does not report the waiting frame as failed. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The flag starts again. The failed Tx result is given only for a frame on the bus, so that a flag after a good frame does not report the waiting frame as failed. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_flag_20261231T140440_999503Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-646 Phase of an error at the CRC delimiter and at the BRS bit

| Field | Value |
|---|---|
| ID | BUG-646 |
| Title | Phase of an error at the CRC delimiter and at the BRS bit |
| Review ID | External bug report of 2026-12-30: CAN_11; REQ-ERR-004; HDS 10.7.7 |
| Testcase | b6_r7_phase |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_phase` |
| Symptom | An error at the CRC delimiter of a frame with BRS = 1 is recorded in lec. |
| Expected | dlec and per_dat for the CRC delimiter; lec and per_arb for the BRS bit. |
| Root-cause analysis | m_canfd_bsp.sv: the phase was read after the bit rate switch. |
| Evidence | RTL before the fix: the new case of `b6_r7_phase` fails. Fixed RTL: `b6_r7_phase` passes. |
| Classification | RTL defect |
| Proposed action | The phase is taken from the position of the bit. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The phase is taken from the position of the bit. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_phase_20261231T141905_079085Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-647 rbrs and resi change with a Classic frame

| Field | Value |
|---|---|
| ID | BUG-647 |
| Title | rbrs and resi change with a Classic frame |
| Review ID | External bug report of 2026-12-30: CAN_15, CAN_30; Register description of cfd_sts |
| Testcase | b6_r7_sts |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_sts` |
| Symptom | rbrs and resi go to 0 after a Classic frame; a Classic loopback element shows ESI. |
| Expected | They keep the values of the last FD frame; ESI is 0 in a Classic element. |
| Root-cause analysis | m_canfd_bsp.sv: the flags were loaded at the end of each frame. |
| Evidence | RTL before the fix: the new case of `b6_r7_sts` fails. Fixed RTL: `b6_r7_sts` passes. |
| Classification | RTL defect |
| Proposed action | They are loaded for FD frames only; the loopback element masks ESI. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | They are loaded for FD frames only; the loopback element masks ESI. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_sts_20261231T142232_976413Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-648 The node integrates again after the bus-off recovery

| Field | Value |
|---|---|
| ID | BUG-648 |
| Title | The node integrates again after the bus-off recovery |
| Review ID | External bug report of 2026-12-30: CAN_67; REQ-ERR-003 |
| Testcase | b6_r7_boff |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_boff` |
| Symptom | The node waits 11 more recessive bits after the end of the recovery. |
| Expected | The node is idle at the end of the recovery sequence. |
| Root-cause analysis | m_canfd_bsp.sv: BUS_OFF went to INTEG. |
| Evidence | RTL before the fix: the new case of `b6_r7_boff` fails. Fixed RTL: `b6_r7_boff` passes. |
| Classification | RTL defect |
| Proposed action | BUS_OFF goes to IDLE. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | BUS_OFF goes to IDLE. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_boff_20261231T142718_711023Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-649 Overload request in the silent modes

| Field | Value |
|---|---|
| ID | BUG-649 |
| Title | Overload request in the silent modes |
| Review ID | External bug report of 2026-12-30: New, similar-bug search; REQ-FUNC-018; HDS 10.7.7 |
| Testcase | b6_r7_mode |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_mode` |
| Symptom | With ovl_en = 1 and a full Rx path, a node in bus monitoring or restricted operation takes a requested overload and its REC rises. |
| Expected | No requested overload in these modes. |
| Root-cause analysis | m_canfd_bsp.sv: the request had no mode condition. |
| Evidence | RTL before the fix: the new case of `b6_r7_mode` fails. Fixed RTL: `b6_r7_mode` passes. |
| Classification | RTL defect |
| Proposed action | The request is masked in bus monitoring, restricted operation and the silent power states. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The request is masked in bus monitoring, restricted operation and the silent power states. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_mode_20261231T143106_241675Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-650 Wrong bit1/bit0 code of a bit error with the TDC

| Field | Value |
|---|---|
| ID | BUG-650 |
| Title | Wrong bit1/bit0 code of a bit error with the TDC |
| Review ID | External bug report of 2026-12-30: New, similar-bug search; Register description of cfd_lec |
| Testcase | tb_sys_rptbug D, tdc_* |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_system.py tb_sys_rptbug` |
| Symptom | The code follows the level at the primary sample point, one or more bits after the disturbed bit. |
| Expected | The code follows the level read at the secondary sample point. |
| Root-cause analysis | m_canfd_tdc.sv gave no level with the error. |
| Evidence | `tb_sys_rptbug`, RTL before the fix: 7 errors carry the code of the other level. Fixed RTL: all 124 checks pass (run `tb_sys_rptbug_20261230T210404_494053Z`; before the fix 28 checks fail, run `tb_sys_rptbug_20261230T222444_557557Z`). `tdc_m1` fails before the fix (level read 1 instead of 0) and passes after it. |
| Classification | RTL defect |
| Proposed action | New output with the level at the first mismatch. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | New output with the level at the first mismatch. HDS DEC-192. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_tdc_m1_20261230T184708_808113Z`, `regression_tdc_m2_20261230T184745_565965Z`, `regression_tdc_m2_d11_20261230T184814_518410Z`, `tb_sys_rptbug_20261230T210404_494053Z` (before the fix: `tb_sys_rptbug_20261230T222444_557557Z`). Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-651 REC does not fall in sleep

| Field | Value |
|---|---|
| ID | BUG-651 |
| Title | REC does not fall in sleep |
| Review ID | External bug report of 2026-12-30: CAN_53; ISO 11898-1:2024 8.1.4.2 h); HDS 10.15.6 |
| Testcase | b6_r7_silent, tb_sys_rptbug R |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py b6_r7_silent` |
| Symptom | A good frame does not lower REC of a sleeping node. |
| Expected | REC - 1, or 127 when it was above 127. |
| Root-cause analysis | m_canfd_bsp.sv: the good-frame event was blocked together with the delivery. |
| Evidence | `tb_sys_rptbug`, RTL before the fix: REC stays 7 after two good frames in sleep, expected 2. Fixed RTL: all 124 checks pass (run `tb_sys_rptbug_20261230T210404_494053Z`; before the fix 28 checks fail, run `tb_sys_rptbug_20261230T222444_557557Z`). |
| Classification | RTL defect |
| Proposed action | Only the delivery is blocked. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | Only the delivery is blocked. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_b6_r7_silent_20261231T143330_007640Z`, `tb_sys_rptbug_20261230T210404_494053Z` (before the fix: `tb_sys_rptbug_20261230T222444_557557Z`). Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-652 No bus integration after a wake-up

| Field | Value |
|---|---|
| ID | BUG-652 |
| Title | No bus integration after a wake-up |
| Review ID | External bug report of 2026-12-30: CAN_55; REQ-PWR-006 |
| Testcase | tb_sys_rptbug W, covb_pwr |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_system.py tb_sys_rptbug` |
| Symptom | The first SOF comes directly after wake_ack, or directly after trcv_dly. |
| Expected | trcv_dly, then 11 recessive bits, then SOF. |
| Root-cause analysis | m_canfd_pwr.sv, m_canfd_bsp.sv: the engine stayed integrated in sleep. |
| Evidence | `tb_sys_rptbug`, RTL before the fix: first SOF 17.1 us after `wake_ack`, expected 16 us delay and 22 us integration; 1.1 us without transceiver control. Fixed RTL: all 124 checks pass (run `tb_sys_rptbug_20261230T210404_494053Z`; before the fix 28 checks fail, run `tb_sys_rptbug_20261230T222444_557557Z`). `covb_pwr` fails before the fix and passes after it. |
| Classification | RTL defect |
| Proposed action | The power controller holds the engine in INTEG until the delay is over. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The power controller holds the engine in INTEG until the delay is over. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_covb_pwr_20261231T045041_388936Z`, `tb_sys_rptbug_20261230T210404_494053Z` (before the fix: `tb_sys_rptbug_20261230T222444_557557Z`). Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-653 A sleep request inside a frame drops the frame with wake_bus = 1

| Field | Value |
|---|---|
| ID | BUG-653 |
| Title | A sleep request inside a frame drops the frame with wake_bus = 1 |
| Review ID | External bug report of 2026-12-30: CAN_56; REQ-PWR-004 |
| Testcase | tb_sys_rptbug F, covb_pwr |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_system.py tb_sys_rptbug` |
| Symptom | A dominant bit of the same frame is taken as a wake-up: no ACK, no storage. |
| Expected | The frame is acknowledged and stored, then the node sleeps. |
| Root-cause analysis | m_canfd_pwr.sv: the source bus activity was used in SLEEP_PEND. |
| Evidence | `tb_sys_rptbug`, RTL before the fix: no acknowledge, frame not stored, `cfd_sts` 00000801. Fixed RTL: all 124 checks pass (run `tb_sys_rptbug_20261230T210404_494053Z`; before the fix 28 checks fail, run `tb_sys_rptbug_20261230T222444_557557Z`). `covb_pwr` fails before the fix and passes after it. |
| Classification | RTL defect |
| Proposed action | It is used only in SLEEP. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | It is used only in SLEEP. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_covb_pwr_20261231T045041_388936Z`, `tb_sys_rptbug_20261230T210404_494053Z` (before the fix: `tb_sys_rptbug_20261230T222444_557557Z`). Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-654 cfd_ecnt.rec reads more than 127

| Field | Value |
|---|---|
| ID | BUG-654 |
| Title | cfd_ecnt.rec reads more than 127 |
| Review ID | External bug report of 2026-12-30: CAN_50; Register description of cfd_ecnt |
| Testcase | tb_sys_rptbug R |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_system.py tb_sys_rptbug` |
| Symptom | rec reads 128 to 255 with rp = 1. |
| Expected | rec reads at most 127. |
| Root-cause analysis | m_canfd_top.sv connected the internal counter. |
| Evidence | `tb_sys_rptbug`, RTL before the fix: `rec` reads 139, expected at most 127. Fixed RTL: all 124 checks pass (run `tb_sys_rptbug_20261230T210404_494053Z`; before the fix 28 checks fail, run `tb_sys_rptbug_20261230T222444_557557Z`). |
| Classification | RTL defect |
| Proposed action | The readback is limited to 127. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The readback is limited to 127. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `tb_sys_rptbug_20261230T210404_494053Z` (before the fix: `tb_sys_rptbug_20261230T222444_557557Z`). Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-655 Put index, free level and order of the Tx FIFO

| Field | Value |
|---|---|
| ID | BUG-655 |
| Title | Put index, free level and order of the Tx FIFO |
| Review ID | External bug report of 2026-12-30: CAN_58; HDS 10.12.8 |
| Testcase | cova_txh_ring |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py cova_txh_ring` |
| Symptom | After several requests in one write over the end of the ring the put index is wrong; after a cancel to empty the next frames leave in the wrong order. |
| Expected | Ring order, put index after the last requested buffer, free level from the put index on. |
| Root-cause analysis | m_canfd_txh.sv: the last request in buffer order was taken as the newest; the get index did not follow a cancel. |
| Evidence | `cova_txh_ring` (ring model): 159 of 651 checks fail before the fix (together with BUG-656), 0 on the fixed RTL (run `regression_cova_txh_ring_20261230T181733_504182Z`). |
| Classification | RTL defect |
| Proposed action | The scan uses the ring order from the put index. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The scan uses the ring order from the put index. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_cova_txh_ring_20261231T040032_286543Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-656 Indexes stay outside a smaller FIFO

| Field | Value |
|---|---|
| ID | BUG-656 |
| Title | Indexes stay outside a smaller FIFO |
| Review ID | External bug report of 2026-12-30: CAN_59; HDS 10.11.5, 10.12.8 |
| Testcase | cova_txh_ring, cova_rxh_full |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py cova_txh_ring` |
| Symptom | After a change from 24 to 4 buffers the indexes keep 9; elements are read and written outside the section. |
| Expected | The indexes are inside the new size. |
| Root-cause analysis | m_canfd_txh.sv, m_canfd_rxh.sv: the indexes were compared with the size only for equality. |
| Evidence | `cova_rxh_full`: 4 of 256 checks fail before the fix (put and get index stay at 9 in a FIFO of 4), 0 on the fixed RTL. `cova_txh_ring`: see BUG-655. |
| Classification | RTL defect |
| Proposed action | An index outside the size empties the FIFO (Rx FIFOs, Tx event FIFO) or restarts at 0 (Tx FIFO). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | An index outside the size empties the FIFO (Rx FIFOs, Tx event FIFO) or restarts at 0 (Tx FIFO). HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_cova_txh_ring_20261231T040032_286543Z`, `regression_cova_rxh_full_20261231T043157_066628Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-657 cfd_ttb_per repeats a frame without the time-triggered mode

| Field | Value |
|---|---|
| ID | BUG-657 |
| Title | cfd_ttb_per repeats a frame without the time-triggered mode |
| Review ID | External bug report of 2026-12-30: CAN_45; HDS 10.13.11; REQ-TT-009 |
| Testcase | tb_sys_rptbug P |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_system.py tb_sys_rptbug` |
| Symptom | A buffer marked in cfd_ttb_per is sent again and again in event mode. |
| Expected | One frame for each request. |
| Root-cause analysis | m_canfd_top.sv connected the register without a mode condition. |
| Evidence | `tb_sys_rptbug`, RTL before the fix: one request sends 12 frames. Fixed RTL: all 124 checks pass (run `tb_sys_rptbug_20261230T210404_494053Z`; before the fix 28 checks fail, run `tb_sys_rptbug_20261230T222444_557557Z`). |
| Classification | RTL defect |
| Proposed action | The register is masked when the TT function is not built or tt_mode is 0 or 1. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The register is masked when the TT function is not built or tt_mode is 0 or 1. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `tb_sys_rptbug_20261230T210404_494053Z` (before the fix: `tb_sys_rptbug_20261230T222444_557557Z`). Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-658 Busy of the soft reset falls before the requests are cleared

| Field | Value |
|---|---|
| ID | BUG-658 |
| Title | Busy of the soft reset falls before the requests are cleared |
| Review ID | External bug report of 2026-12-30: CAN_40; REQ-RESET-003; HDS 10.10 |
| Testcase | tb_sys_rptbug S |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_system.py tb_sys_rptbug` |
| Symptom | cfd_txb_req is not 0 at the first busy = 0; a Tx element is read after it. |
| Expected | busy = 0 only when the clear is complete. |
| Root-cause analysis | m_canfd_rst.sv: busy fell with the pulse, one clock before the register clear; m_canfd_txh.sv started header reads meanwhile. |
| Evidence | `tb_sys_rptbug`, RTL before the fix: `cfd_txb_req` is not 0 in 60 of 60 resets, header reads in 58 of 60. Fixed RTL: all 124 checks pass (run `tb_sys_rptbug_20261230T210404_494053Z`; before the fix 28 checks fail, run `tb_sys_rptbug_20261230T222444_557557Z`). |
| Classification | RTL defect |
| Proposed action | One more busy clock; no header read during busy. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | One more busy clock; no header read during busy. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `tb_sys_rptbug_20261230T210404_494053Z` (before the fix: `tb_sys_rptbug_20261230T222444_557557Z`). Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-659 A wake-up event in the clock of a wake_ack is lost

| Field | Value |
|---|---|
| ID | BUG-659 |
| Title | A wake-up event in the clock of a wake_ack is lost |
| Review ID | External bug report of 2026-12-30: New, similar-bug search; REQ-PWR-004 |
| Testcase | covb_pwr |
| Seed | 1 |
| Reproduction | `python3 verification/env/run_regression.py covb_pwr` |
| Symptom | The node goes to WAKE_PEND without o_wake_req and source flag. |
| Expected | The event is kept. |
| Root-cause analysis | m_canfd_pwr.sv: the acknowledge had priority over the event. |
| Evidence | Fixed RTL with only the old priority put back: `covb_pwr` fails in this one check (`o_wake_req` 0, source flag 0). Fixed RTL: passes. |
| Classification | RTL defect |
| Proposed action | The event has priority. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | The event has priority. HDS DEC-193. Commit `bfc6e1e` on `main` (2026-12-31). Runs on the fixed RTL: `regression_covb_pwr_20261231T045041_388936Z`. Closed after the full regression (2027-01-01). |
| Status | Closed |

### BUG-660 Master_Ref_Mark of a level-2 reference message is older than its SOF

| Field | Value |
|---|---|
| ID | BUG-660 |
| Title | Master_Ref_Mark of a level-2 reference message is older than its SOF |
| Review ID | New, found by the system tests of the CAN XL controller (BUG-703 there); REQ-TT-003, REQ-TT-017 |
| Testcase | `tb_sys_ttl2`, new check of the mark against the global time of the master at its SOF sample; new build with `SAF_MASK_N=128` |
| Seed | 1 (directed) |
| Reproduction | `python3 verification/env/run_system.py tb_sys_ttl2 +define+TT_EN_N=1 +define+TT_L2_EN_N=1 +define+TT_EXTSYNC_EN_N=1 +define+SAF_MASK_N=128` |
| Symptom | Master_Ref_Mark in the frame is smaller than the global time of the master at the SOF sample point; the global time of every slave is late by the same amount. |
| Expected | The mark is the global time at the SOF sample point, the event at which each slave takes its Sync_Mark (10.13.5, DEC-195). |
| Root-cause analysis | `rtl/m_canfd_tt.sv` puts the running global time into the reference record; `rtl/m_canfd_bsp.sv` stored the record when it accepted the frame, before the SOF. |
| Evidence | RTL before the fix: 4 of 4 marks are 5 to 8 NTU smaller than the global time at the SOF sample (for example 5006 against 5014), and 2 steps between marks are wrong: 6 checks fail. Fixed RTL: all checks pass in the build with the signature SM-08 (`SAF_MASK_N=128`); without the signature: 71 checks, 0 errors. With the new load but without the renewal of the signature: `e2e_err` is 1 in a clean run (1 check fails). Lockstep with held bundles, before its correction: `dup_cmp` is 1 in a clean run (1 check fails); after it: 71 checks, 0 errors. Review of the fix (2026-12-31), new case SYS-C-43C with `sgt` between the acceptance and the SOF: with only the mark taken again, the message carried the new time with Disc_Bit = 0, the compensated slave was 2565 NTU away from the master and raised `gte`; with Disc_Bit taken in the same clock the difference is 0 NTU, there is no `gte` and exactly one message has Disc = 1 |
| Classification | RTL defect |
| Proposed action | `m_canfd_bsp` takes Master_Ref_Mark, NTU_Res and Disc_Bit again at the SOF sample point and renews the signature of SM-08 in that clock; the lockstep with held bundles delays payload word 0 of the reference record. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-30 |
| Resolution | `rtl/m_canfd_bsp.sv`, `rtl/m_canfd_tt.sv`, `rtl/m_canfd_dcls.sv` (generated by `verification/env/tools/make_dcls.py`); HDS 10.13.5 and DEC-195. 52 related tests passed before Disc_Bit was added to the fix; with it, `tb_sys_ttl2` passes in all four builds (79 checks at level 2 and with the large divider, 88 checks with the signature and with the lockstep), 110 of 110 related unit tests and the full system regression pass. Commit `651417c` on `main` (2026-12-31). Closed after the full regression (2027-01-01). |
| Status | Closed |

## 4. Closing rules

A `Fix RTL` bug is Closed only when its Resolution names the commit and the fail-before / pass-after run IDs of its ledger and `close-check` passes. An `Update document` bug is Closed when the HDS revision is committed.

## Integration note (2026-12-24)

All batches B1 to B6 are integrated and committed together on branch `fix/impl-2026-12-21`. The integrated regression passed: 208 of 208 unit runs and 65 of 65 system runs. Text above that says "awaiting B4", "awaiting regression" or "commit pending" describes the state before the integration. The fixes are commit 43adf50, merged into main by 7c12957. `Fix RTL` bugs were closed after `close-check` passed; `Update document` bugs were closed because the revised document is in that commit.

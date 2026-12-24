# CAN FD Controller - bug report of the implementation review 2026-12-21, batch B6

| Item | Value |
|---|---|
| Document | `review/impl_2026-12-21/bug_fix/B6_bug_report.md` |
| IP | 016_CAN_Controller |
| Version | 0.5 |
| Date | 2026-12-24 |
| Status | 18 of 19 closed |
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
| BUG-611 | Lint, rule-check, CDC and RDC evidence is older than the RTL | High | Tool or flow issue | Fix RTL | Fix RTL | Open (CDC and RDC run missing) |
| BUG-612 | Bit1/bit0 error codes of LEC/DLEC are swapped against M_CAN | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-613 | A range fault at the Tx selection does not raise tx_can | Low | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-614 | A merged TT window whose frame succeeded sets ttb_miss | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-615 | Encoding of cfd_tt_tmark.tm_src: the CSR description and the RTL (and DEC-159) disagree | Medium | Specification ambiguity | Update document | Update document | Closed |
| BUG-616 | Encoding of cfd_tt_clk.sws: the RTL does not follow the CSR description | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-617 | spec/regs_canfd.json lags the generated register block: cfd_ctrl.init_stp_en, init_bo_en, cfd_pn_cfg.pnf_upd missing, cfd_ctrl.init rw instead of rwi | Low | Specification defect | Update document | Update document | Closed |
| BUG-619 | FIFO get index stays on a buffer that left the FIFO without success, so a re-request overtakes older requests | Medium | RTL defect | Fix RTL | Fix RTL | Closed |
| BUG-620 | NumAct is limited to 17 bits: the level-2 drift compensation is rejected with gte for a fast slave with a large NumCfg | Medium | RTL defect | Fix RTL | Fix RTL | Closed |

## 2. Summary

**Status on 2026-12-25: 18 of 19 bugs Closed; not closed: BUG-611 (needs a CDC/RDC tool). Fix commit c0261b7, merged into main by b1ea66d; BUG-605, BUG-608 and BUG-620: commit 8952a7c on branch test/bug-605-608, merged into main on 2026-12-25.** The paragraphs below are the earlier history.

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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791). Ledger `BUG-601/runs.json` (runs check PASS): before (pre-B1 RTL 1853791, copy in the session folder) `b6_btl_cmp_fd` FAIL, 204477 mismatches, 276 SVA-010 and 326 SVA-011 failures; after `regression_b6_btl_cmp_fd_20261222T155025_060328Z` PASS (160 tuples, 472014 clocks, 0 mismatches; 7922 SVA-010, 8255 SVA-011, 279 SVA-014 checks), `regression_b6_btl_cmp_cc_20261222T155101_053538Z` PASS. Each assertion fires on a mutated RTL copy (session `logs/B6_btl_mutants.txt`: two samples, sample off tick, soft-sync SEG1 length, BRS length). Ledger pair: `preb1/regression_b6_btl_cmp_fd_20261222T154233_684069Z` FAIL, `regression_b6_btl_cmp_fd_20261222T155025_060328Z` PASS. |
| Classification | Testbench defect |
| Proposed action | write `tb_btl_cmp.sv` that drives the RTL and the model with the same random edge pattern, brp 1..4, SJW 1..4, nominal and data phase, and compares `sample`, `tx_point`, `sync_edge` every clock; add SVA-010, SVA-011 and SVA-014 as bound assertions. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Testbench added: `verification/tests/unit/tb_btl_cmp.sv` (TEST-036, every clock against `BtlCycle` of `can_bit_timing_model.py cmpvectors`), checker `verification/sva/m_canfd_btl_sva.sv` bound to `m_canfd_btl` (SVA-010, SVA-011, SVA-014), regression `b6_btl_cmp_fd`, `b6_btl_cmp_cc`. No RTL change. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791). Ledger `BUG-602/runs.json` (runs check PASS, 5 testcases, 7 pairs). After (INT RTL) PASS: `tb_sys_boff_20261222T235155_275586Z` (60 checks), `tb_sys_mode_20261223T063803_043334Z` (168 checks; SVA-015 monitor armed on N2, restricted armed on N1), `tb_sys_delerr_20261222T235936_293467Z` (113 checks; dom_stk rose and cleared once), `tb_sys_pwr_20261222T235155_650720Z` (82 checks; 3 sleep entries and 3 restart ends, 522 transmit points while silent, 3 wake requests acknowledged, o_clkc_stop_ack rose and fell once, 2401 clocks with the request held off by wake_bus/busy), unit `tb_pwr_b4` CASE=1 PASS (1 wake event in SLEEP_PEND). Before = RTL mutants in the session folder (`data/b602_mut/<name>`, never in the worktree), each FAIL by the new assertion: m007 (TEC warning `>` instead of `>=`) a_sva_007_warning at TEC 96 on N0; m015 (bus monitoring ignored by the transmit path) a_sva_015_mon on N2; m021 (dom_stk at reaching instead of exceeding dom_lim) a_sva_021_rise_when_exceeds at run 32 / dom_lim 32; m026 (silent not forcing recessive) a_sva_026_pins_recessive and a_sva_015_sleep (25 each with the error limit raised); m027 (wake request as a one-clock pulse) a_sva_027_hold_until_ack; m027b (wake event in SLEEP_PEND goes to SLEEP) a_sva_027_sleep_pend_wake in tb_pwr_b4 CASE=1; m028 (wake_bus not blocking the CAN clock stop acknowledge) a_sva_028_rise_cond. The tb_sys_mode, delerr, boff and pwr runs are the regression sample with the bind file; tb_sys_smoke, err, susp, rv and pnwake were not re-run with the new checkers (build timeout under load). 2026-12-24, integrated RTL: tb_sys_boff, mode, delerr, pwr, smoke, err, susp, rv and pnwake all PASS with the bind file, no assertion failure, SVA-HIT lines for SVA-007, 015, 021, 027 and 028. Before run IDs: `b602_mut/m007/tb_sys_boff_20261223T000358_578214Z`, `b602_mut/m015/tb_sys_mode_20261223T001033_382048Z`, `b602_mut/m021/tb_sys_delerr_20261223T000727_494925Z`, `b602_mut/m026/tb_sys_pwr_20261223T001445_694573Z`, `b602_mut/m027/tb_sys_pwr_20261223T002248_621549Z`, `b602_mut/m028/tb_sys_pwr_20261223T055915_234130Z`, `b602_mut/m027b/m027b_pwr_b4_c1`; after unit run `b602_build/int_pwr_b4_c1`. No RTL bug found. Not committed (no commit hash: commit is the coordinator's step). |
| Classification | Testbench defect |
| Proposed action | write the assertions (the HDS text of each SVA row is precise) and bind them to `m_canfd_top`. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Checkers `canfd_sva_eml` (SVA-007, bound to m_canfd_eml), `canfd_sva_dom` (SVA-021, m_canfd_bsp), `canfd_sva_txpin` (SVA-015 and SVA-026 on the IP pins, m_canfd_top), `canfd_sva_pwr` (SVA-027, 028, m_canfd_pwr) added to `verification/sva/canfd_sva_bind.sv`, 25 labelled assertions a_sva_0nn_*, disabled in the CAN reset, hit counters and SVA-HIT lines. SVA-026 takes its window from REQ-PWR-007 (state SLEEP through WAKE_PEND and RESTART) because the row text "from INIT" predates DEC-138 (open question to the designer: reword the row). HDS 15.3 rows and status note, DV spec SVA row updated. No RTL change. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791). Ledger `BUG-603/runs.json` (runs check PASS): before (pre-B1 RTL) `b6_t050` FAIL (dom_lim 1 raised at 16), `b6_t064` FAIL (no CRC error start); after PASS `regression_b6_t040a_20261222T155122_258022Z`, `regression_b6_t040b_20261222T155250_382578Z`, `regression_b6_t050_20261222T155425_060288Z`, `regression_b6_t064_20261222T155607_423593Z`, `regression_b6_pn_cmp_20261222T155848_816604Z` (400 cases, 0 mismatches; FAILs on a PN mutant with the payload-length check removed). New RTL bug found: BUG-612. Ledger pair: `preb1/regression_b6_t064_20261222T154726_369610Z` FAIL, `regression_b6_t064_20261222T155607_423593Z` PASS. |
| Classification | Testbench defect |
| Proposed action | build a receiver-side error injector (force `i_sample_val` of one node) and implement TEST-040/050/064 against a reference model of the counters. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Receiver-side injector `verification/tests/unit/can_rx_err_inj.sv`; `tb_bsp_eml_err.sv` (BSP + EML with a TEC/REC reference model) cases t040a, t040b (TEST-040), t050 (TEST-050), t064 (TEST-064); `tb_bsp_pn_cmp.sv` (TEST-061, silent BSP + PN against `can_pn_model.py cmpvectors`). Note: TEST-061 text says the counters do not change, HDS 10.15.6 / DEC-180 say they count as a listening node; the bench does not check counters. No RTL change. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791). Ledger `BUG-604/runs.json` (runs check PASS): before (pre-B1 RTL) `b6_silent` FAIL (REC +41 per error) and `tb_sys_pwr` FAIL (REC +41 per error, PB-21); after `regression_b6_silent_20261222T155736_352796Z` PASS, `tb_sys_pwr_20261222T153442_463517Z` PASS (82 checks). Ledger pair: `preb1/tb_sys_pwr_20261222T155058_533115Z` FAIL, `tb_sys_pwr_20261222T153442_463517Z` PASS. |
| Classification | Testbench defect |
| Proposed action | add the test of PB-21 to TEST-060. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | TEST-060 case "error counting in sleep (PB-21)" added to `verification/tests/system/tb_sys_pwr.sv` (3 stuff errors while asleep: REC + 3, TEC unchanged, no dominant bit, counters kept after wake-up); unit case `b6_silent`. The RTL fix is BUG-118 of B1. No RTL change. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791) |
| Classification | Testbench defect |
| Proposed action | Write the TEST rows as testbenches with the reference models of `verification/models`, add the SVA files, and map REQ-MSG-007/018 to TEST-017/045/046. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Partly done (2026-12-23). Transmit and receive handler evidence added: `b6x_txh_cmp` (TEST-044), `b6x_txh_retry` (TEST-045), `b6x_txh_budget` (TEST-046), `b6x_rxh_cmp` (TEST-042, TEST-014, TEST-019), `b6x_rxh_budget` (TEST-043) against the extended `can_tx_model.py` / `can_rx_model.py` (vectors generated at run time); all PASS (`logs/b6x_reg.txt` of the session). Fault detection: mutants of the transmit key, the Rx generator, lost arbitration and the CDC overrun are caught (session `data/b6x_build/m_*`). Found BUG-619 (fixed). Completed 2026-12-25: requirement-to-test table REQ-MSG-001 to 022 in DV spec 7.2.10; HDS traceability of REQ-MSG-007 and REQ-MSG-018 corrected; new assertions SVA-003 (memory port), SVA-018 (Tx requests, trigger-transmit confirmation, Tx event section, clear cause) and REQ-MSG-021 (unused bundle bits) in `verification/sva/canfd_sva_bind.sv`. On the RTL: 10 unit runs of the transmit handler and the memory interface and 12 system tests PASS without an assertion failure; every new assertion is caught by a mutant (9 mutants). SVA-019 is not written; the budget is measured by `b6x_txh_budget` instead. The work found BUG-619. Commit 8952a7c on branch test/bug-605-608, merged into main on 2026-12-25. Fail-before / pass-after pair: the test `b6x_txh_retry` added for this bug, ledger `BUG-619/runs.json` (`BUG-619_before_1` FAIL, `BUG-619_after_1` PASS). |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); 2026-12-24 on the integrated RTL: b6y_cfg_min and b6y_cfg_ext PASS (both FAIL on the base RTL), sweep 17 of 17 and 33 of 33. The ledger was built on 2026-12-24 from the stored run folders. Ledger pair: `b6y_base/regression_b6y_cfg_ext_20261222T221052_554818Z` FAIL, `regression_b6y_cfg_ext_20261222T220853_079489Z` PASS. |
| Classification | Testbench defect |
| Proposed action | add the missing build defines to can_node (FD_EN, RXBUF_MAX, TXBUF_MAX, DATA_MAX, MRAM_AW) and run a smoke, a reset and a register test on min, fdlite and an extreme-size build; add the TEST-030 script that runs the slang illegal and legal sweeps of this review. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Testbench only: build defines in `can_node.sv`; tests b6y_cfg_min, b6y_cfg_ext and b6y_param_sweep (17 legal, 33 illegal configurations). fdlite and fdlite_d16 are elaborated by the sweep, not simulated. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); 2026-12-24 on the integrated RTL: b6y_saf_l1 PASS (FAIL on the base RTL), b6y_saf_l2 PASS (FAIL without the fix of BUG-407), sweep 33 of 33 illegal rejected. The ledger was built on 2026-12-24 from the stored run folders. Ledger pair: `regression_b6y_saf_l2_20261222T222146_308837Z` FAIL, `b6y_407/regression_b6y_saf_l2_20261222T222146_307328Z` PASS. |
| Classification | Testbench defect |
| Proposed action | Add system tests with SAF_LEVEL = 1 and 2 (forced ECC error, RAM no-ack, counter mismatch) and a compile-fail check for the illegal parameter set. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Testbench only: test tb_sys_saflvl with PARA_CANFD_SAF_LEVEL 1 and 2, and the illegal part of b6y_param_sweep. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791); 2026-12-24 on the integrated RTL: the four b6x_tt tests PASS |
| Classification | Testbench defect |
| Proposed action | add directed tests for the Confirm items of PB-42 to PB-47 and PB-50 to PB-52, and a level-2 system test with a master and a slave. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Unit tests b6x_tt_seq, b6x_tt_ntu, b6x_tt_ntu_l2 and b6x_tt_drift added. Completed 2026-12-25: level-2 system test `tb_sys_ttl2` (SYS-C-43, a master and two slaves at +2000 and -2000 ppm; drift compensation, SDL limit, `gte`, Disc bit, preset, wrap), 58 checks PASS with NumCfg 96000 and 131040; it is in `system_tests.txt`. The Confirm items of PB-42 to PB-47 and PB-50 to PB-52 are tested by the `tt_b3_*` and B2/B3 tests of the closed bugs. The work found BUG-620. Every TT row TEST-051 to TEST-057 and TEST-072 to TEST-081 is mapped to its tests in DV spec 7.2.11; the missing checks were added to `tb_bsp_ttref_b3`, `tb_covb_cdc`, `tb_covb_tt` and `tb_tt_miss_b3` (all PASS; seven RTL mutants are caught). Commit 8952a7c on branch test/bug-605-608, merged into main on 2026-12-25. Fail-before / pass-after pair: the test `tb_sys_ttl2` added for this bug, ledger `BUG-620/runs.json` (`BUG-620_before_sys` FAIL, `BUG-620_after_sys` PASS). |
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
| Evidence | Review 2026-12-21 (RTL HEAD 1853791). After (2026-12-23, `vlsit_rtl_check.py` on all files of `rtl` and `rtl/csr`): 65 ERROR and 8 WARN, in three groups (P14 55, NAM-TBL 10, PAR-03 8); COM-13, ARI-05, COM-07, COM-11, R-019, CMT, FIL, PAR-01, NAM-07 and NAM-08: 0 |
| Classification | Tool or flow issue |
| Proposed action | merge the duplicated assignments in m_canfd_bsp.sv (COM-13) and the other rows, rename o_* state to reg_*, replace the two remainder operators by bounded equivalents, then re-run the rule check; record a waiver list for rows that stay (for example the generated .svh and the CSR). |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | The RTL was changed, no waiver was written (designer's order 2026-12-23). The rows that remain are not fixed, for the reasons in `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md` section 10.4: the elaboration-time `$error` of REQ-PARAM-002, register names that contain `clk`, and copy indexes in the generated read decode. The check therefore still ends with FAIL. Equivalence of the changed modules: see the cleanup record of the session. Commit pending. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Correction 2026-12-25: the count of 65 ERROR covered the `.sv` files only; `m_canfd_regpar_map.svh` had 8 more. Its six header rows (FIL-01) are fixed in the generator `make_regpar_map.py` (comment only); HIE-01 and SEC-8.1 stay, see section 10.4. Now 67 ERROR and 8 WARN. Accepted by the engineer (Nguyen Quan) on 2026-12-25: the remaining 67 ERROR and 8 WARN rows stay, with the reasons of section 10.4. Closed on this decision; there is no fail-before / pass-after test pair because the bug is a rule-check finding. |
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
| Root-cause analysis | `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\rule_check_rtl.md`, `m_canfd_bsp.sv:636-1500`. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791). After (2026-12-23, `vlsit_rtl_check.py` on all files of `rtl` and `rtl/csr`): 65 ERROR and 8 WARN, in three groups (P14 55, NAM-TBL 10, PAR-03 8); COM-13, ARI-05, COM-07, COM-11, R-019, CMT, FIL, PAR-01, NAM-07 and NAM-08: 0 |
| Classification | Tool or flow issue |
| Proposed action | Merge the repeated assignments of COM-13 places into one if / else-if chain or case with the priority written explicitly, starting with `m_canfd_bsp.sv`; approve a waiver list for style rules the designer decides to keep; replace the two `%` operators at `m_canfd_bsp.sv:705` and `m_canfd_pn.sv:125` by a bounded counter. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Same change as BUG-609. The RTL was changed, no waiver was written (designer's order 2026-12-23). The rows that remain are not fixed, for the reasons in `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md` section 10.4: the elaboration-time `$error` of REQ-PARAM-002, register names that contain `clk`, and copy indexes in the generated read decode. The check therefore still ends with FAIL. Equivalence of the changed modules: see the cleanup record of the session. Commit pending. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Correction 2026-12-25: the count of 65 ERROR covered the `.sv` files only; `m_canfd_regpar_map.svh` had 8 more. Its six header rows (FIL-01) are fixed in the generator `make_regpar_map.py` (comment only); HIE-01 and SEC-8.1 stay, see section 10.4. Now 67 ERROR and 8 WARN. Accepted by the engineer (Nguyen Quan) on 2026-12-25: the remaining 67 ERROR and 8 WARN rows stay, with the reasons of section 10.4. Closed on this decision; there is no fail-before / pass-after test pair because the bug is a rule-check finding. |
| Status | Closed |

### BUG-611 Lint, rule-check, CDC and RDC evidence is older than the RTL

| Field | Value |
|---|---|
| ID | BUG-611 |
| Title | Lint, rule-check, CDC and RDC evidence is older than the RTL |
| Review ID | F-84 (vlsit_impl_2026-12-21.md, local F-M-04), severity High, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | The lint evidence of 2026-12-05 predates the RTL commits of 2026-12-06 and 2026-12-09, and the CDC and RDC reports of 2026-12-08 predate commit 2fed1f8 (CDC/RDC fixes). None of them proves anything about the current RTL. This review re-ran lint, slang elaboration, the rule check and the dead-register check on the current RTL (results in RI-112 and RI-113), but CDC and RDC (a Spyglass, Questa or VC CDC run) were not re-run and cannot be re-run here. |
| Expected | The lint evidence of 2026-12-05 predates the RTL commits of 2026-12-06 and 2026-12-09, and the CDC and RDC reports of 2026-12-08 predate commit 2fed1f8 (CDC/RDC fixes). None of them proves anything about the current RTL. This review re-ran lint, slang elaboration, the rule check and the dead-register check on the current RTL (results in RI-112 and RI-113), but CDC and RDC (a Spyglass, Questa or VC CDC run) were not re-run and cannot be re-run here. |
| Root-cause analysis | git commit 2fed1f8 (2026-12-09), `lint/lint_20261205/`, `review/cdc_2026-12-08/vlsit_cdc_2026-12-08.md`, `review/rdc_2026-12-08/vlsit_rdc_2026-12-08.md`. Trigger: - |
| Evidence | Review 2026-12-21 (RTL HEAD 1853791). After (2026-12-23): Verilator `-Wall` and slang on 20 configurations, both branches, 100 runs, 0 errors, no waiver; 19 distinct warnings, all in `000_Common`. Rule check: see BUG-609. Never-loaded registers and elaboration: `param_elab` PASS, 35 configurations, 0 findings |
| Classification | Tool or flow issue |
| Proposed action | Re-run the CDC and RDC tools on commit 2fed1f8 or later, with `constraints/m_canfd_top.sdc`, and store the reports and the tool version beside the RTL commit hash. |
| Engineer Confirmation | Fix RTL |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | Lint, elaboration and rule-check evidence is new. **CDC and RDC were not run again:** no Spyglass, Questa CDC or VC CDC is available on this machine. The CDC and RDC reports of 2026-12-08 are therefore older than the RTL and prove nothing about it. They must be run again before sign-off. |
| Status | Open (CDC and RDC run missing) |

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
| Resolution | `rtl/m_canfd_bsp.sv:1938` codes swapped: `w_rx_wire_bit ? 3'b101 : 3'b100` (1 line). Ledger `BUG-612/runs.json` (runs check PASS): `BUG-612_before_1` FAIL (lec=5/4), `BUG-612_after_1` PASS (`b6_lec_bit`), neighbours `BUG-612_after_nb1` (`b6_t040a`) and `BUG-612_after_nb2` (`tb_sys_err`, 170 checks) PASS; `BUG-612_after_nb3` (`bsp_iso_rx`, expectation of the TX dombit probe updated from 4 to 5 in `tb_bsp_iso_rx.sv`: dominant sent, recessive read is a bit0 error) PASS; also `b6_t040b`, tb_sys_delerr 113, tb_sys_mode 168, tb_sys_lbkfd 221, tb_sys_fd 1171 PASS (`logs/B6_bug612_after.txt`). The direction text of the `lec`/`dlec` CSR descriptions is part of the B4 workbook regeneration. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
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
| Resolution | `rtl/m_canfd_txh.sv`: `if (i_cfd_txb_cie_canc_ie[w_selected_idx]) reg_evt_tx_can <= 1'b1;` added in the select-time range fault branch (2 lines). Ledger `BUG-613/runs.json` (runs check PASS): `BUG-613_before_1` FAIL, `BUG-613_after_1` PASS (`cova_txh_ramerr`), neighbours `BUG-613_after_nb1` (`b2_txh_207`, one cancel gives one cdone and one tx_can) and `BUG-613_after_nb2` (`cova_txh_ramerr_ie0`: canc_ie 0 gives no tx_can) PASS. HDS unchanged (it already states the behaviour). Integration lint (2026-12-23): the index is cast `5'(w_selected_idx)` so the min / fdlite configurations get no new WIDTHEXPAND (lint of the integrated tree equal to the B4 result). Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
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
| Resolution | `rtl/m_canfd_txh.sv`: new `w_tt_res_started` (result valid, trigger valid, same buffer, started), used in the window-started condition; `w_tt_win_end` gated off while the active merged trigger of the window is in RESULT (12 lines incl. comments). Ledger `BUG-614/runs.json` (runs check PASS): `BUG-614_before_1` FAIL, `BUG-614_after_1` PASS (`cova_txh_tt`), neighbours `BUG-614_after_nb1` (`b2_txh_217`), `BUG-614_after_nb2` (`tb_sys_ttw`, TT_EN_N=1) and `BUG-614_after_nb3` (`tb_sys_tt`, TT_EN_N=1) PASS; also `tb_sys_ttb`, `b2_txh_220`, `cova_txh_cancel` and the 25 `cova_txh_*` builds PASS. HDS unchanged (REQ-TT-009 already states it). Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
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
| Resolution | No RTL change. The CSR description of `cfd_tt_tmark.tm_src` becomes "0x0 local time; 0x1 cycle time; 0x2 global time (level 2); 0x3 reserved (local time)"; the change is part of the B4 workbook edit and regeneration (`spec/CAN_FD_Controller_CSR.xlsx`, `spec/regs_canfd.json`, generated `spec/csr`). HDS 10.13.9 states the code values. `covb_tt_enc` checks them (PASS). Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Decision basis: standing directive 2026-12-22: the HDS rules, RTL and HDS agree; DEC-159 and `tb_sys_ttm` use `tm_src` 1 = cycle time. |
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
| Resolution | `rtl/m_canfd_tt.sv` `p_com_tt_time_src`: the swatch case labels become 2'd1 local, 2'd2 cycle, 2'd3 global (3 labels, comment). Ledger `BUG-616/runs.json` (runs check PASS): `BUG-616_before_1` FAIL (`covb_tt_enc`, 3 sws errors), `BUG-616_after_1` PASS; neighbours `tt_b3_swatch`, `covb_tt_tsrc`, `covb_tt_tsrc_l1` PASS (`logs/BUG-616_after.txt` of the session). Lint TT_EN=1 L2=1 identical before and after (94 lines, `lint_before_tt.log` / `lint_after_tt.log`). HDS 10.13.9 states the code values. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Decision basis: per session goal 'auto fix bugs with less RTL changes'; the CSR is the only source with code values and the HDS order agrees. |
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
| Evidence | `output/covC_json_compare.txt`, `output/covC_regs_canfd_vs_rtl.txt` (session folder); `covc_csr_n1` / `covc_csr_n8` PASS with `spec/csr/debug.json`. 2026-12-24: `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` prints 0 differences on commit c0261b7; the engineer decision is still Pending. |
| Classification | Specification defect (register description file out of date; no RTL change) |
| Proposed action | Update document: in the B4 workbook regeneration export `spec/regs_canfd.json` from the same workbook, then `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` must print 0 differences. Not edited here (B4 owns the workbook and the JSON). |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-25 |
| Resolution | Document update only, no RTL change: `spec/regs_canfd.json` was brought in line with the workbook in commit c0261b7. `gen_csr_table.py --compare spec/regs_canfd.json spec/csr/debug.json` prints 0 differences (run again on 2026-12-25). |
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
| Resolution | `rtl/m_canfd_txh.sv`: 3 lines plus comment in the FIFO index update: `if (!qmode && w_fifo_head_valid && !w_req_eff[ded_num + reg_fifo_gidx]) reg_fifo_gidx <= head_idx - ded_num;`. Test `b6x_txh_retry` registered in the B6-X block. Commit c0261b7 on branch fix/impl-2026-12-21, merged into main by b1ea66d. Decision basis: per session goal 'auto fix bugs with less RTL changes'. |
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
| Resolution | `rtl/m_canfd_tt.sv`: widths only, and one more divider step (34 CAN clocks). HDS 10.13.8 updated. Decision basis: session goal "auto fix bugs with less RTL changes"; the engineer agreed to keep the fix on 2026-12-25. Commit 8952a7c on branch test/bug-605-608, merged into main on 2026-12-25. Ledger `BUG-620/runs.json` (runs check PASS): `BUG-620_before_1` FAIL, `BUG-620_after_1` PASS. Unit regression of the commit: 216 of 216 PASS (215 in WSL; `param_elab` on Windows, because WSL has no yosys-slang). |
| Status | Closed |

## 4. Closing rules

A `Fix RTL` bug is Closed only when its Resolution names the commit and the fail-before / pass-after run IDs of its ledger and `close-check` passes. An `Update document` bug is Closed when the HDS revision is committed.

## Integration note (2026-12-24)

All batches B1 to B6 are integrated and committed together on branch `fix/impl-2026-12-21`. The integrated regression passed: 208 of 208 unit runs and 65 of 65 system runs. Text above that says "awaiting B4", "awaiting regression" or "commit pending" describes the state before the integration. The fixes are commit c0261b7, merged into main by b1ea66d. `Fix RTL` bugs were closed after `close-check` passed; `Update document` bugs were closed because the revised document is in that commit.

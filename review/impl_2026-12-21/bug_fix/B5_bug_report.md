# CAN FD Controller - bug report of the implementation review 2026-12-21, batch B5

| Item | Value |
|---|---|
| Document | `review/impl_2026-12-21/bug_fix/B5_bug_report.md` |
| IP | 016_CAN_Controller |
| Version | 0.2 |
| Date | 2026-12-24 |
| Status | Closed |
| Author | Claude (review), decisions by Nguyen Quan |

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-501 | Data timing tuple is validated even when FD is not used, and INIT is not held by | Medium | Specification defect | Update document | Update document | Closed |
| BUG-502 | Timeout "prescaler" in the HDS has no register or logic | Medium | Specification defect | Update document | Update document | Closed |
| BUG-503 | PERF-003 has no measured evidence and the key-cache fill is not in its budget | Medium | Specification defect | Update document | Update document | Closed |
| BUG-504 | HDS says ESI is sent only by an error-passive node; RTL also sends the Tx elemen | Medium | Specification defect | Update document | Update document | Closed |
| BUG-505 | HDS 10.7.3 example 2 contradicts the form-error treatment of fixed stuff bits | Medium | Specification defect | Update document | Update document | Closed |
| BUG-506 | cfg_fix timing differs from the wording of REQ-ERR-003 and REQ-ERR-005 | Medium | Specification defect | Update document | Update document | Closed |
| BUG-507 | INIT on bus-off and on clock stop is conditional on enable bits | Low | Specification defect | Update document | Update document | Closed |
| BUG-508 | The bus-activity wake-up is not disabled by partial networking | Medium | Specification defect | Update document | Update document | Closed |
| BUG-509 | Rx filter-walk and store clocks exceed `words x (2+W)` | High | Specification defect | Update document | Update document | Closed |
| BUG-510 | REQ-MSG-009 describes the data request differently from 10.12.7 and REQ-MSG-019 | Low | Specification defect | Update document | Update document | Closed |
| BUG-511 | The result-to-next-frame budget of 10.12.5 does not include the Tx event writes | Medium | Specification defect | Update document | Update document | Closed |
| BUG-512 | PARA_CANFD_TXH_PIPE_STAGES is missing from the HDS parameter table and has no ra | Medium | Specification defect | Update document | Update document | Closed |
| BUG-513 | REQ-PD-001 asks for clock groups; the SDC and HDS 17.1.3 deliberately use none | Medium | Specification defect | Update document | Update document | Closed |
| BUG-514 | NTU ratio limit of level 1 cannot be generated and is not checked | Medium | Specification defect | Update document | Update document | Closed |

## 2. Summary

**Status on 2026-12-24: 14 of 14 bugs Closed. Fix commit 43adf50, merged into main by 7c12957.** The paragraphs below are the earlier history.

Bugs: 14, all Fixed - awaiting regression (HDS updated 2026-12-22, commit pending). Decisions recorded by Nguyen Quan on 2026-12-22 ("fix all RTL bugs; update the HDS so that RTL and HDS agree").

## 3. Bugs

### BUG-501 Data timing tuple is validated even when FD is not used, and INIT is not held by the RTL

| Field | Value |
|---|---|
| ID | BUG-501 |
| Title | Data timing tuple is validated even when FD is not used, and INIT is not held by the RTL |
| Review ID | F-02 (vlsit_impl_2026-12-21.md, local F-A-02), severity Medium, confidence `INFERENCE` |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | in a build with FD_EN = 1 the reset values give a data total of 4 tq (< 5), so a node that uses only Classic frames must still program a legal data tuple, otherwise `i_timing_cfg_valid` stays 0, `cfd_sts.init_ack` stays 1 and no frame is started. The HDS does not say so. Also the RTL realizes "INIT remains asserted" through `init_ack` and the transmit gating, not by holding the CSR bit; the receive path is not gated by `i_timing_cfg_valid` (no use in `w_rx_sof_start`), so a node with an illegal tuple can still receive with the clamped values. |
| Expected | in a build with FD_EN = 1 the reset values give a data total of 4 tq (< 5), so a node that uses only Classic frames must still program a legal data tuple, otherwise `i_timing_cfg_valid` stays 0, `cfd_sts.init_ack` stays 1 and no frame is started. The HDS does not say so. Also the RTL realizes "INIT remains asserted" through `init_ack` and the transmit gating, not by holding the CSR bit; the receive path is not gated by `i_timing_cfg_valid` (no use in `w_rx_sof_start`), so a node with an illegal tuple can still receive with the clamped values. |
| Root-cause analysis | `m_canfd_btl.sv:227-235` (`w_cfg_tuple_valid` requires `w_data_valid` whenever FD_EN = 1); `m_canfd_bsp.sv:586-587, 601-602, 797-798` (`i_timing_cfg_valid` gates the transmit start and shows `init_ack`); `regs_canfd.json` reset values (all nbt and dbt fields reset to 0); HDS line 1630 and REQ-ERR-005 ("keeps INIT asserted").. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_btl.sv:227-235; rtl/m_canfd_btl.sv:326-330; rtl/m_canfd_bsp.sv:772; rtl/m_canfd_bsp.sv:582-588, 595-603; rtl/m_canfd_bsp.sv:797-799; rtl/m_canfd_bsp.sv:607-610; rtl/m_canfd_top.sv:3360-3364; rtl/m_canfd_cfgfix.sv (details in `BUG-501/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | state the rule in HDS 10.6.1 (or check the data tuple only when `fdoe` or `brse` is set) and describe the status meaning of "INIT remains asserted". |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-ERR-005); 9 (data representation table, nominal bit-time CSR fields); 9 (paragraph after the data representation table); 10.6.1 (timing check paragraph); 11.2 (software sequence, step S03); 12 (error table, ERR-011); record `BUG-501/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-502 Timeout "prescaler" in the HDS has no register or logic

| Field | Value |
|---|---|
| ID | BUG-502 |
| Title | Timeout "prescaler" in the HDS has no register or logic |
| Review ID | F-06 (vlsit_impl_2026-12-21.md, local F-A-06), severity Medium, confidence `FACT` |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the spec text mentions a prescaler of the timeout counter that does not exist; the RTL and CSR agree with each other, so the HDS is the stale part. |
| Expected | the spec text mentions a prescaler of the timeout counter that does not exist; the RTL and CSR agree with each other, so the HDS is the stale part. |
| Root-cause analysis | HDS data-width table (about line 2785: counter counts BUS clocks "divided by the timeout prescaler"); `regs_canfd.json` (`cfd_tout_cfg`: tout_on, tout_sel, tout_per only); `m_canfd_ts.sv:143-180` (counts BUS clocks).. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_ts.sv:143-180 (details in `BUG-502/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | remove "divided by the timeout prescaler" from the HDS or add the prescaler. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 9 (data representation table, timeout counter); record `BUG-502/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-503 PERF-003 has no measured evidence and the key-cache fill is not in its budget

| Field | Value |
|---|---|
| ID | BUG-503 |
| Title | PERF-003 has no measured evidence and the key-cache fill is not in its budget |
| Review ID | F-09 (vlsit_impl_2026-12-21.md, local F-A-09), severity Medium, confidence `INFERENCE` |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the PERF-003 formula counts a scan of 33 BUS clocks, the element words and 3 CAN clocks, but the key-cache fill (two header words per uncached request, about 5 to 6 BUS clocks each) is not in it. With many buffers requested at the same time (for example after INIT) the first frame can start later than the formula. The item is a Goal, with no wait state, verified by simulation, and no measured result was found. |
| Expected | the PERF-003 formula counts a scan of 33 BUS clocks, the element words and 3 CAN clocks, but the key-cache fill (two header words per uncached request, about 5 to 6 BUS clocks each) is not in it. With many buffers requested at the same time (for example after INIT) the first frame can start later than the formula. The item is a Goal, with no wait state, verified by simulation, and no measured result was found. |
| Root-cause analysis | HDS PERF-003 (line 2774), 10.12.2 (lines 2117-2127), 10.12.5; `m_canfd_txh.sv:600-1350` (uncached scan before candidate selection).. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_txh.sv:381-393, 641-648; rtl/m_canfd_txh.sv:1096-1101 (details in `BUG-503/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | either add the cache fill (N x 2 x (2 + W)) to PERF-003 or add a test that measures the latency for 1 and 32 simultaneous requests (TEST-016/031) and state the number. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 13 (PERF-003); 10.12.2 (step 2); record `BUG-503/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-504 HDS says ESI is sent only by an error-passive node; RTL also sends the Tx element ESI

| Field | Value |
|---|---|
| ID | BUG-504 |
| Title | HDS says ESI is sent only by an error-passive node; RTL also sends the Tx element ESI |
| Review ID | F-13 (vlsit_impl_2026-12-21.md, local F-B-03), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | RTL sends `i_err_passive / reg_tx_esi`; F-7 (designer decision per ISO 11898-1:2024 6.6.11.3, per the RTL comment) lets a gateway forward ESI. REQ-FUNC-012 and three description lines were not updated, so the HDS and the RTL disagree for an error-active node whose element has ESI=1 (RTL sends recessive). |
| Expected | RTL sends `i_err_passive / reg_tx_esi`; F-7 (designer decision per ISO 11898-1:2024 6.6.11.3, per the RTL comment) lets a gateway forward ESI. REQ-FUNC-012 and three description lines were not updated, so the HDS and the RTL disagree for an error-active node whose element has ESI=1 (RTL sends recessive). |
| Root-cause analysis | `m_canfd_bsp.sv:697-698,1542`; HDS REQ-FUNC-012, lines 1135, 1955, 2109; bug report P10 F-7. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_bsp.sv:697-698; rtl/m_canfd_bsp.sv:1542 (details in `BUG-504/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | update REQ-FUNC-012 and the register/element descriptions to 'recessive when the element ESI bit is set or the node is error passive'. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-FUNC-012); 9 (data representation table, Tx element word 0); 10.8.5; 10.12.1 (Tx element word table, word 0); record `BUG-504/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-505 HDS 10.7.3 example 2 contradicts the form-error treatment of fixed stuff bits

| Field | Value |
|---|---|
| ID | BUG-505 |
| Title | HDS 10.7.3 example 2 contradicts the form-error treatment of fixed stuff bits |
| Review ID | F-14 (vlsit_impl_2026-12-21.md, local F-B-04), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the example says a recessive sample at a fixed slot pulses o_rx_stuff_err, but the RTL (and ERR-002/ERR-003, ISO 6.6.13.3.1 as quoted in the RTL) raises o_rx_fixed_err and a form error, not a stuff error. |
| Expected | the example says a recessive sample at a fixed slot pulses o_rx_stuff_err, but the RTL (and ERR-002/ERR-003, ISO 6.6.13.3.1 as quoted in the RTL) raises o_rx_fixed_err and a form error, not a stuff error. |
| Root-cause analysis | HDS line 1824 vs lines 1917, 2746 (ERR-002/ERR-003); `m_canfd_stuf.sv:110-112`; `m_canfd_bsp.sv:941`. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_stuf.sv:109-112; rtl/m_canfd_bsp.sv:935-941 (details in `BUG-505/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | change the example text to o_rx_fixed_err / form error. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 10.7.3 (example 2); 14.2.4 (stuffing/destuffing port table); record `BUG-505/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-506 cfg_fix timing differs from the wording of REQ-ERR-003 and REQ-ERR-005

| Field | Value |
|---|---|
| ID | BUG-506 |
| Title | cfg_fix timing differs from the wording of REQ-ERR-003 and REQ-ERR-005 |
| Review ID | F-22 (vlsit_impl_2026-12-21.md, local F-C-03), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | a bo_cnt below 128 is flagged only when a bus-off restart happens, not when it is programmed; the BTL flag is shown only while INIT is set. REQ-ERR-003 says the IP shall "clamp ... and set cfd_sts.cfg_fix" and REQ-ERR-005 "until software corrects"; HDS DEC-112 describes the actual behaviour. |
| Expected | a bo_cnt below 128 is flagged only when a bus-off restart happens, not when it is programmed; the BTL flag is shown only while INIT is set. REQ-ERR-003 says the IP shall "clamp ... and set cfd_sts.cfg_fix" and REQ-ERR-005 "until software corrects"; HDS DEC-112 describes the actual behaviour. |
| Root-cause analysis | `m_canfd_eml.sv:337-340` (cfg_fix only at a bus-off restart); `m_canfd_btl.sv:326-330` (cfg_fix only while INIT). Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_eml.sv:237; rtl/m_canfd_eml.sv:337-340; rtl/m_canfd_btl.sv:326-330 (details in `BUG-506/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | align the requirement text with DEC-112 or set cfg_fix whenever bo_cnt<128 (combinational compare in the CAN domain) and hold it with the tuple flag (see PB-20). |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-ERR-003); 1.4 (application table, FEAT-005); 9 (data representation table, bus-off recovery count); 10.3 (waveform note WF-009); 10.8.3 (counter rule 12); record `BUG-506/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-507 INIT on bus-off and on clock stop is conditional on enable bits

| Field | Value |
|---|---|
| ID | BUG-507 |
| Title | INIT on bus-off and on clock stop is conditional on enable bits |
| Review ID | F-23 (vlsit_impl_2026-12-21.md, local F-C-04), severity Low, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | REQ-ERR-003 and REQ-PWR-001 say "the IP shall set INIT"; the RTL does it only if cfd_ctrl.init_bo_en / init_stp_en are 1. With init_bo_en=0 the recovery needs software to set and clear INIT; with init_stp_en=0 no clock-stop acknowledge is given unless software sets INIT. The requirement text does not mention the enables. |
| Expected | REQ-ERR-003 and REQ-PWR-001 say "the IP shall set INIT"; the RTL does it only if cfd_ctrl.init_bo_en / init_stp_en are 1. With init_bo_en=0 the recovery needs software to set and clear INIT; with init_stp_en=0 no clock-stop acknowledge is given unless software sets INIT. The requirement text does not mention the enables. |
| Root-cause analysis | `m_canfd_safe.sv:226-229`; `csr/m_vlsit_csr_canfd.sv:2635-2636` (both enables reset to 1). Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_safe.sv:226-228; rtl/csr/m_vlsit_csr_canfd.sv:2635-2636; rtl/m_canfd_pwr.sv:298-300; rtl/m_canfd_eml.sv:237; rtl/m_canfd_wprot.sv:230-235; rtl/m_canfd_top.sv:1212 (details in `BUG-507/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | add the enables to the requirement text. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-ERR-003); 3 (REQ-PWR-001); 10.1 (mode table, INIT); 10.1 (mode table, error states); 10.2 (OP-008); 10.15.4; 11.2 (software sequence, step S14); record `BUG-507/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-508 The bus-activity wake-up is not disabled by partial networking

| Field | Value |
|---|---|
| ID | BUG-508 |
| Title | The bus-activity wake-up is not disabled by partial networking |
| Review ID | F-24 (vlsit_impl_2026-12-21.md, local F-C-05), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | nothing in the RTL gates o_wake_bus_event with ~pn_on; a node with wake_bus=1 and pn_on=1 wakes on any dominant level, which defeats partial networking. REQ-PN-002 is also worded without the wake_bus enable. |
| Expected | nothing in the RTL gates o_wake_bus_event with ~pn_on; a node with wake_bus=1 and pn_on=1 wakes on any dominant level, which defeats partial networking. REQ-PN-002 is also worded without the wake_bus enable. |
| Root-cause analysis | `m_canfd_wake.sv:76-85`, `m_canfd_pwr.sv:128`; HDS 10.15.5 ("when wake_bus is set and the partial networking is not used"); REQ-PN-002. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_wake.sv:63-85; rtl/m_canfd_pwr.sv:125-128; rtl/m_canfd_top.sv:3367-3370 (details in `BUG-508/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | either gate with `~pn_on` in `m_canfd_pwr` or state the enable and the exclusion as a software rule. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-PN-002); 10.15.5 (wake-up source table, bus activity); 11.2 (software sequence, step S15); record `BUG-508/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-509 Rx filter-walk and store clocks exceed `words x (2+W)`

| Field | Value |
|---|---|
| ID | BUG-509 |
| Title | Rx filter-walk and store clocks exceed `words x (2+W)` |
| Review ID | F-34 (vlsit_impl_2026-12-21.md, local F-D-01), severity High, confidence INFERENCE |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | Per word the Rx handler needs ISSUE (request registered), the arbiter grant, W+1 clocks of the RAM, and the registered acknowledge, i.e. 4+W clocks, plus 1 clock per filter element and 1 for the store check. REQ-MSG-014 says "shall not exceed words x (2+W)". With W=3 the HDS table gives 740 clocks, the RTL needs about 1160. The HDS text of 10.11.3 itself calls the figures informative and "no minimum frequency", but TEST-043 plans to compare the measured count with the formula, so the test would fail. |
| Expected | Per word the Rx handler needs ISSUE (request registered), the arbiter grant, W+1 clocks of the RAM, and the registered acknowledge, i.e. 4+W clocks, plus 1 clock per filter element and 1 for the store check. REQ-MSG-014 says "shall not exceed words x (2+W)". With W=3 the HDS table gives 740 clocks, the RTL needs about 1160. The HDS text of 10.11.3 itself calls the figures informative and "no minimum frequency", but TEST-043 plans to compare the measured count with the formula, so the test would fail. |
| Root-cause analysis | `rtl/m_canfd_rxh.sv:678-752,860-1015`; `rtl/m_canfd_mram.sv:302-482`; HDS 10.11.3, REQ-MSG-014, TEST-043. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_rxh.sv:678-752; rtl/m_canfd_mram.sv:219, 351-384, 386-470; rtl/m_canfd_rxh.sv:754, 844; rtl/m_canfd_rxh.sv:594-595, 1010-1020 (details in `BUG-509/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | Decide whether to change REQ-MSG-014/10.11.3 to `words x (4+W)` (+ one clock per element) or remove the ISSUE state and the arbiter grant clock from the Rx path (request combinational from state as in `m_canfd_txh`). |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-MSG-014); 10.11.3; 15.2 (TEST-043); record `BUG-509/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-510 REQ-MSG-009 describes the data request differently from 10.12.7 and REQ-MSG-019

| Field | Value |
|---|---|
| ID | BUG-510 |
| Title | REQ-MSG-009 describes the data request differently from 10.12.7 and REQ-MSG-019 |
| Review ID | F-37 (vlsit_impl_2026-12-21.md, local F-D-04), severity Low, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | The RTL raises `dreq[n]` for every requested, cached, unconfirmed TRTX buffer (10.12.7) and exposes it as a status level; REQ-MSG-009 and `PARA_CANFD_TRTX_EN` ("data-request event") suggest a single event for the next candidate. |
| Expected | The RTL raises `dreq[n]` for every requested, cached, unconfirmed TRTX buffer (10.12.7) and exposes it as a status level; REQ-MSG-009 and `PARA_CANFD_TRTX_EN` ("data-request event") suggest a single event for the next candidate. |
| Root-cause analysis | HDS REQ-MSG-009 ("when it is the next valid candidate") vs 10.12.7 step 1 and REQ-MSG-019 ("requested and not confirmed"); `rtl/m_canfd_txh.sv:595-611`; `cfd_txb_dreq` is a level status bit (HDS:3495), no interrupt event. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_txh.sv:594-611; rtl/m_canfd_top.sv:2015, 3019 (details in `BUG-510/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | Make REQ-MSG-009 and the parameter text say "data-request bit" per buffer. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-MSG-009); 8 (parameter table, PARA_CANFD_TRTX_EN); record `BUG-510/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-511 The result-to-next-frame budget of 10.12.5 does not include the Tx event writes

| Field | Value |
|---|---|
| ID | BUG-511 |
| Title | The result-to-next-frame budget of 10.12.5 does not include the Tx event writes |
| Review ID | F-44 (vlsit_impl_2026-12-21.md, local F-D-11), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | After a successful frame with EFC set the handler writes three event words (about 3 x (3+W) clocks) before it returns to IDLE and scans for the next frame; the HDS budget omits them. With W=3 and 18 words the formula gives 134 clocks, the RTL needs about 108 + 18 = 126 plus the pipeline stages, close to the limit; with W>=4 the budget is exceeded, SVA-019 conditional on "budget holds" is not meaningful for EFC frames. |
| Expected | After a successful frame with EFC set the handler writes three event words (about 3 x (3+W) clocks) before it returns to IDLE and scans for the next frame; the HDS budget omits them. With W=3 and 18 words the formula gives 134 clocks, the RTL needs about 108 + 18 = 126 plus the pipeline stages, close to the limit; with W>=4 the budget is exceeded, SVA-019 conditional on "budget holds" is not meaningful for EFC frames. |
| Root-cause analysis | `rtl/m_canfd_txh.sv:1433-1459,1547-1592`; HDS 10.12.5 (formula `n_buf + words x (2+W) + 12`), REQ-MSG-016. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_txh.sv:1433-1459; rtl/m_canfd_txh.sv:1547-1592 (details in `BUG-511/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | Add the event words (or only the non-overlapped ones) to the formula, or scan during the event writes. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 10.12.5 (result-to-next-frame budget); 10.12.5 (budget example); record `BUG-511/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-512 PARA_CANFD_TXH_PIPE_STAGES is missing from the HDS parameter table and has no range check

| Field | Value |
|---|---|
| ID | BUG-512 |
| Title | PARA_CANFD_TXH_PIPE_STAGES is missing from the HDS parameter table and has no range check |
| Review ID | F-50 (vlsit_impl_2026-12-21.md, local F-E-04), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | a public parameter with three legal values is undocumented; the value 3 is accepted although the generate branches only know 0 to 2 (INFERENCE: it builds a variant that is not described anywhere). |
| Expected | a public parameter with three legal values is undocumented; the value 3 is accepted although the generate branches only know 0 to 2 (INFERENCE: it builds a variant that is not described anywhere). |
| Root-cause analysis | m_canfd_txh.sv:679, 687, 703, 730 (generate with `<= 2`); HDS section 8 table has 46 parameters and no TXH_PIPE_STAGES; slang accepts PARA_CANFD_TXH_PIPE_STAGES=3 with 0 errors; lint/lint_20261205/configs.txt builds full_pipe1 and full_pipe2.. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_top.sv:115-118; rtl/m_canfd_txh.sv:45-48; rtl/m_canfd_txh.sv:678-750 (details in `BUG-512/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | add a row to HDS section 8 (range 0 to 2, default, meaning, unit) and add the $error of F-47 for values above 2. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 8 (parameter table, new row PARA_CANFD_TXH_PIPE_STAGES); 8 (illegal combinations, REQ-PARAM-002); record `BUG-512/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-513 REQ-PD-001 asks for clock groups; the SDC and HDS 17.1.3 deliberately use none

| Field | Value |
|---|---|
| ID | BUG-513 |
| Title | REQ-PD-001 asks for clock groups; the SDC and HDS 17.1.3 deliberately use none |
| Review ID | F-55 (vlsit_impl_2026-12-21.md, local F-E-09), severity Medium, confidence FACT |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | the implementation is consistent with the HDS design decision (an asynchronous clock group acts as a false path with priority over set_max_delay in common tools). The requirement text predates DEC-182 and contradicts it. The SDC also has an unconstrained hold analysis between the clocks by design. |
| Expected | the implementation is consistent with the HDS design decision (an asynchronous clock group acts as a false path with priority over set_max_delay in common tools). The requirement text predates DEC-182 and contradicts it. The SDC also has an unconstrained hold analysis between the clocks by design. |
| Root-cause analysis | constraints/m_canfd_top.sdc:3-5 and 33-39 (no set_clock_groups; set_max_delay -datapath_only 10 ns and hold false paths); HDS 17.1.1 line 4008 and 17.1.3 line 4035 ("Clock groups are avoided on purpose"); REQ-PD-001 text "two clocks as separate asynchronous clock groups".. Trigger: - |
| Evidence | RTL ed45112: constraints/m_canfd_top.sdc:3-5; constraints/m_canfd_top.sdc:33-39 (details in `BUG-513/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | reword REQ-PD-001 to "the SDC defines the two clocks and bounds every crossing by the exceptions EXC-001 to EXC-005 of HDS 17.1.3; if a tool needs clock groups the integrator replaces EXC-001 to EXC-003 by an equivalent bound". |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 3 (REQ-PD-001); record `BUG-513/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

### BUG-514 NTU ratio limit of level 1 cannot be generated and is not checked

| Field | Value |
|---|---|
| ID | BUG-514 |
| Title | NTU ratio limit of level 1 cannot be generated and is not checked |
| Review ID | F-77 (vlsit_impl_2026-12-21.md, local F-G-10), severity Medium, confidence INFERENCE |
| Testcase | Directed test to be written by the fix (no existing test reaches it) |
| Seed | 1 (directed) |
| Reproduction | To be recorded by the fix in the run ledger (WSL Ubuntu-24.04, Verilator 5.020) |
| Symptom | one microtick per clock limits the NTU to 8 clocks, i.e. NumCfg/Denom >= 8, so the level-1 range 4 to 8 is not achievable; no check on the ratio or on Denom = 0 raises `cfe` (the generator just stays silent); a level-2 drift result below 8*Denom is not rejected. |
| Expected | one microtick per clock limits the NTU to 8 clocks, i.e. NumCfg/Denom >= 8, so the level-1 range 4 to 8 is not achievable; no check on the ratio or on Denom = 0 raises `cfe` (the generator just stays silent); a level-2 drift result below 8*Denom is not rejected. |
| Root-cause analysis | `m_canfd_tt.sv:367-375`, `m_canfd_tt.sv:751-765`; `spec/csr/debug.json` numcfg description (level 1: NumCfg >= 4 x Denom, level 2: >= 8 x Denom).. Trigger: - |
| Evidence | RTL ed45112: rtl/m_canfd_tt.sv:367-368, 375-376; rtl/m_canfd_tt.sv:751-765; spec/csr/debug.json:7967 (details in `BUG-514/doc_change.md`) |
| Classification | Specification defect |
| Proposed action | change the limit in the CSR text to 8 for both levels, or generate two microticks per clock, and add a ratio and zero check at load. |
| Engineer Confirmation | Update document |
| Engineer | Nguyen Quan |
| Date | 2026-12-22 |
| Resolution | HDS updated in sections 10.13.2 (NTU); record `BUG-514/doc_change.md`; committed on fix/impl-2026-12-21. Commit 43adf50 on branch fix/impl-2026-12-21, merged into main by 7c12957. |
| Status | Closed |

## 4. Closing rules

A `Fix RTL` bug is Closed only when its Resolution names the commit and the fail-before / pass-after run IDs of its ledger and `close-check` passes. An `Update document` bug is Closed when the HDS revision is committed.

## Integration note (2026-12-24)

All batches B1 to B6 are integrated and committed together on branch `fix/impl-2026-12-21`. The integrated regression passed: 208 of 208 unit runs and 65 of 65 system runs. Text above that says "awaiting B4", "awaiting regression" or "commit pending" describes the state before the integration. The fixes are commit 43adf50, merged into main by 7c12957. `Fix RTL` bugs were closed after `close-check` passed; `Update document` bugs were closed because the revised document is in that commit.

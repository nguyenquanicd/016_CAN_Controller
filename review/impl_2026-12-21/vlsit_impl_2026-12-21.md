# Implementation review of m_canfd_top (CAN FD Controller, 016_CAN_Controller) - 2026-12-21

## 1. Summary

| Item | Value |
|---|---|
| Design | `m_canfd_top` |
| Review | Implementation review |
| Date | 2026-12-21 |
| Review items | 114 |
| Items with issues | 65 |
| Potential bugs | 55 |
| Findings | 86 |
| Critical | 0 |
| High | 23 |
| Medium | 36 |
| Low | 27 |
| Waivable | 17 |
| Fixable | 58 |
| Engineer confirmed | 0 |
| Pending confirmation | 141 |

Counts of the table above refer to the findings `F-NN`; the potential bugs `PB-NN` have their own severity in section 3 (Critical 1, High 17, Medium 24, Low 13). Every `F` and `PB` row of the findings register is `Pending`: the verdicts are the reviewer proposal and only the named engineer decides (R-034).

### 1.1 Scope and inputs

- **FACT** Specification: `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` (4684 lines, 137 requirements `REQ-*`, 133 tests, 43 properties, 108 open items).
- **FACT** RTL: 37 files under `rtl/` including the CSR pair under `rtl/csr/` and `m_canfd_regpar_map.svh` (15 641 lines in `rtl/*.sv`, plus the generated CSR file of more than 7000 lines), top `m_canfd_top`, git commit HEAD 1853791 (merge of feature/cdc-rdc-fixes, 2026-12-09 07:27 +0700); the RTL last changed in 2fed1f8 (DEC-182/DEC-183), file list `rtl/filelist.f`.
- **FACT** Companion artefacts read: `spec/*LINT.md`, `*SYN.md`, `*DV_SPEC.md`, `*BUG_REPORT.md`, `*BUG_FIX_REPORT.md`, `lint/` (60 rule reports and `lint_20261205/`), `review/cdc_2026-12-08`, `review/rdc_2026-12-08`, `constraints/m_canfd_top.sdc`, `verification/` (228 artefacts scanned).
- **FACT** Method: seven independent reviewer groups (A timing, B frame engine, C errors/partial networking/power, D message handling, E interfaces/reset/parameters, F safety, G time-triggered CAN) each read the HDS and the RTL for their requirements and wrote matrix rows, review items, potential bugs and findings. The main reviewer ran the tools of section 1.2, merged the results, and had a second reviewer audit a deterministic 10 percent sample (section 1.5). The design under review was not modified (R-024): the RTL tree and the HDS are unchanged. No simulation of the IP was run.

### 1.2 Evidence produced in this review (tool runs on the current RTL)

| Check | Tool and version | Result |
|---|---|---|
| Static contract (R-020) | `vlsit_crosscheck.py`, run on `m_canfd_top` | 50 of 50 ports match in name, direction and width. 46 of 46 documented parameters match the default. One RTL parameter is not documented: `PARA_CANFD_TXH_PIPE_STAGES` (`m_canfd_top.sv:118`). |
| Lint, 21 parameter configurations x simulation and synthesis branch x with and without the waiver file | Verilator 5.055 `--lint-only -Wall -Wno-fatal` | 0 errors in all 84 runs. Without waiver 102 to 235 warnings. With `lint/vlsit_canfd_waiver.vlt` every configuration leaves 29 warnings (50 for `pn1_rxbuf0`). |
| Elaboration, 21 configurations | slang 12.1 (synthesis branch, `VLSIT_SYNTHESIS`) | 0 errors, 0 warnings in all 21. |
| Dead registers | yosys-slang (`verification/env/tools/dead_reg_check.py`) | 0 dead register cells in `default`, `all_off`, `all_on`; the `flip:` configurations were not run. |
| VLSIT RTL rule check | `vlsit_rtl_check.py check rtl` (rules v2) | RESULT FAIL: 266 ERROR rows (COM-13 x180, NAM-TBL x31, CMT-05 x15, FIL-06 x9, PAR-01 x7, COM-11 x5, others 19) and 216 WARN rows; no waiver exists. |
| Evidence age (R-023) | `vlsit_artifact_scan.py` plus git history | Lint of 2026-12-05 and CDC/RDC of 2026-12-08 are older than RTL commit 2fed1f8 (2026-12-09): STALE. No SDC STA report and no mapped synthesis report exist. |

Lint warnings by configuration (Verilator 5.055; `raw` = no waiver; `waived` = with the waiver file; all runs 0 errors, slang 0 warnings):

| Configuration | Overrides | sim raw | syn raw | sim waived | syn waived |
|---|---|---:|---:|---:|---:|
| full | defaults | 117 | 102 | 29 | 29 |
| full_pipe1 | TXH_PIPE_STAGES=1 | 117 | 102 | 29 | 29 |
| full_pipe2 | TXH_PIPE_STAGES=2 | 117 | 102 | 29 | 29 |
| min | FD_EN=0 NISO_EN=0 RTR_EN=0 TDC_EN=0 TXEVT_EN=0 TRTX_EN=0 TS_EN=0 TOUT_EN=0 DMA_EN=0 PN_... | 244 | 229 | 29 | 29 |
| fdlite | NISO_EN=0 RTR_EN=0 TRTX_EN=0 TS_W=16 DMA_EN=0 PN_EN=0 RED_EN=0 IRQ_INJ_EN=0 RXFIFO_NUM=... | 248 | 233 | 29 | 29 |
| fdlite_d16 | NISO_EN=0 RTR_EN=0 TRTX_EN=0 TS_W=16 DMA_EN=0 PN_EN=0 RED_EN=0 IRQ_INJ_EN=0 RXFIFO_NUM=... | 250 | 235 | 29 | 29 |
| tt | TT_EN=1 TT_L2_EN=1 TRIG_NUM=32 | 117 | 102 | 29 | 29 |
| saf1 | SAF_LEVEL=1 | 118 | 103 | 29 | 29 |
| saf2 | SAF_LEVEL=2 | 104 | 89 | 29 | 29 |
| saf2_noe2e | SAF_RAM_EN=1 SAF_WDT_EN=1 SAF_REG_EN=1 SAF_LOCK_EN=1 SAF_INJ_EN=1 SAF_CLK_EN=1 SAF_CNT_... | 109 | 94 | 29 | 29 |
| saf2_dcls_held | SAF_LEVEL=2 SAF_DUP_EN=1 SAF_DUP_HELD_EN=1 | 108 | 93 | 29 | 29 |
| saf2_dcls | SAF_LEVEL=2 SAF_DUP_EN=1 | 108 | 93 | 29 | 29 |
| dcls_held | SAF_DUP_EN=1 SAF_DUP_HELD_EN=1 | 121 | 106 | 29 | 29 |
| classic | FD_EN=0 NISO_EN=0 TDC_EN=0 | 117 | 102 | 29 | 29 |
| no_tdc | TDC_EN=0 | 117 | 102 | 29 | 29 |
| dmahs_tsext | DMA_HS=1 TS_EXT_EN=1 TS_W=64 | 117 | 102 | 29 | 29 |
| tt_extsync | TT_EN=1 TT_L2_EN=1 TT_EXTSYNC_EN=1 | 117 | 102 | 29 | 29 |
| cell1 | CELL_TYPE=1 | 117 | 102 | 29 | 29 |
| data12_rxf1 | DATA_MAX=12 RXFIFO_NUM=1 RXHOLD_DEPTH=4 | 119 | 104 | 29 | 29 |
| pn1_rxbuf0 | PN_NUM=1 RXBUF_MAX=0 | 144 | 129 | 50 | 50 |
| saf2_dcls_tt | SAF_LEVEL=2 SAF_DUP_EN=1 TT_EN=1 TT_L2_EN=1 | 106 | 91 | 29 | 29 |

The 28 remaining SELRANGE warnings (49 for `PN_NUM=1`) are in `rtl/csr/m_vlsit_csr_canfd.sv:6872-7076`; the code indexes entries 4 to 7 of the PN filter arrays inside a branch guarded by `PARA_CFD_PNF_ID_COUNT > 4`, which is constant false for four entries, so the branch is dead (finding about SELRANGE below). `LINT.md` states 0 warnings with the waiver at Verilator 5.053; Verilator 5.055 reports SELRANGE in a dead branch.

### 1.3 Consistency matrix (R-025)

`matrix.csv` has one row for each of the 137 requirements. Status: **match 52**, **mismatch 61**, **not verified 22**, **not implemented 2**. A status other than `match` is explained by a PB or F identifier in the comment column.

| Area | Requirements | match | mismatch | not verified | not implemented |
|---|---:|---:|---:|---:|---:|
| BTL | 12 | 6 | 3 | 3 | 0 |
| TS | 3 | 2 | 1 | 0 | 0 |
| CLK | 2 | 1 | 0 | 1 | 0 |
| PERF | 2 | 1 | 0 | 1 | 0 |
| FUNC | 22 | 15 | 7 | 0 | 0 |
| ERR | 8 | 1 | 4 | 3 | 0 |
| PN | 3 | 2 | 0 | 1 | 0 |
| PWR | 8 | 4 | 4 | 0 | 0 |
| MSG | 22 | 1 | 12 | 9 | 0 |
| IF | 12 | 11 | 1 | 0 | 0 |
| RESET | 3 | 2 | 1 | 0 | 0 |
| PARAM | 2 | 0 | 1 | 0 | 1 |
| RTL | 2 | 0 | 2 | 0 | 0 |
| VER | 2 | 0 | 1 | 1 | 0 |
| PD | 1 | 0 | 1 | 0 | 0 |
| SAFE | 12 | 6 | 6 | 0 | 0 |
| TT | 21 | 0 | 17 | 3 | 1 |

### 1.4 Most important results

| ID | Severity | Title | Evidence |
|---|---|---|---|
| PB-42 | Critical | Phase half-step loses its carry for error -1 | `m_canfd_tt.sv:460-461` |
| PB-01 | High | Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick | `m_canfd_btl.sv:359-436` (branch order); the affected branches are `m_canfd_btl.sv:379-382 |
| PB-03 | High | Rx timestamp is not captured for a frame received after a lost arbitration | `m_canfd_bsp.sv:1502-1506` (arbitration loss), `m_canfd_bsp.sv:1436` and `m_canfd_bsp.sv:1 |
| PB-04 | High | Stale reg_err_del_count shortens an overload delimiter | `m_canfd_bsp.sv:1681-1706` (second casez, arm `3'b01?` at 1691-1693 does not clear reg_err |
| PB-05 | High | Stale reg_interm_count after INTERM -> OVL shortens the following intermission | `m_canfd_bsp.sv:1650-1655` (INTERM branch increments in the same cycle as the exit to OVL) |
| PB-06 | High | SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD) | `m_canfd_bsp.sv:607-612` (IDLE term `reg_idle_count >= LPARA_IDLE_BITS`); counter at `m_ca |
| PB-11 | High | Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error interrupt | `m_canfd_bsp.sv:1902` (capture condition), `m_canfd_bsp.sv:951-954` (CRC flag start), `m_c |
| PB-12 | High | Counter mirror (SM-06) lacks the restricted-operation hold and raises a false safety fault | `m_canfd_eml.sv:304-315` |
| PB-23 | High | Tx event FIFO `fill` not updated when a software acknowledge coincides with an event push | `rtl/m_canfd_txh.sv:1086-1089` (inputs `:791-799`) |
| PB-24 | High | Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock | `rtl/m_canfd_rxh.sv:601-618`; `rtl/m_canfd_rst.sv:136-142`; `rtl/m_canfd_top.sv:1175-1176, |
| PB-25 | High | Overwrite mode: generation number is written after the data, so a torn read can go unnoticed | `rtl/m_canfd_rxh.sv:860-1015` (store order), `:776,806` (generation) |
| PB-33 | High | Soft-reset pulse is lost when the Rx handler is busy | rtl/m_canfd_rst.sv:137; rtl/m_canfd_top.sv:1175-1176, 1839, 1848; rtl/m_canfd_rxh.sv:459,  |
| PB-37 | High | SAF_LEVEL presets do not enable the RAM ECC, memory watchdog and counter mirror producers | `m_canfd_top.sv:2041-2042`, `m_canfd_top.sv:1619` (against `m_canfd_top.sv:221-233`) |
| PB-43 | High | Master cycle count runs one ahead of the slaves | `m_canfd_tt.sv:434` and `m_canfd_tt.sv:1041-1047` (slave side: `m_canfd_tt.sv:869`) |
| PB-44 | High | The master wipes the global-time preset at every own reference | `m_canfd_tt.sv:1051-1057` (preset at `m_canfd_tt.sv:744-749`) |
| PB-45 | High | Held CDC miss data is re-applied to the CSR | `m_canfd_tt_miss.sv:65-75` with `m_canfd_sync_hsk.sv:89-109` |
| PB-46 | High | An accepted reference frame can stay pending in BSP and leave late | `m_canfd_tt.sv:517-524`; `m_canfd_bsp.sv:553-571`, `m_canfd_bsp.sv:578-581`, `m_canfd_bsp. |
| PB-47 | High | A master's Watch trigger fires `wtr` inside a gap | `m_canfd_tt.sv:995-1011` (gap start at `m_canfd_tt.sv:944-948`) |

Findings of severity High on a missing function, missing evidence or contract (selected): REQ-TT-018 is not implemented (FD eligibility in TT windows); no elaboration-time check rejects illegal parameter values although REQ-PARAM-002 requires it (`rtl/*.sv` contains no `$error`); the VLSIT rule check fails; most message-handling and TT requirements name tests that do not exist.

### 1.5 Gate, audit sample and traced findings (R-027, R-028, R-029)

```text
gate       FAIL
Critical   1
High       40
Medium     60
Low        40
waivers   22/10, closure 83%, sampling 100%
engineer  confirmed 0, pending 141
ERROR: 1 unwaived Critical finding(s): PB-42
ERROR: 22 waiver(s) exceed the budget of 10
WARN: 141 finding(s) wait for the engineer decision (Pending)
RESULT: FAIL, 141 finding(s), written gate_metrics.json
```

- The gate result is FAIL for two reasons, both proposals for the engineer rather than edits made by the reviewer: (1) one unwaived Critical, `PB-42` (verdict `fix`); (2) the reviewer proposes 22 waivers (mostly Low and Observation items) against a budget of 10. Each proposed waiver needs its named owner, risk and invalidation condition when the engineer confirms it; the reviewer did not invent them. The engineer can lower the count by choosing `none` or `fix` for items that need no waiver.
- The potential bugs and the findings with an RTL location were traced to the RTL by the reviewer groups (141 of 141 carry a `file:line` or a requirement locator). Repetitive structures (generated CSR rows, parameter-guarded duplicates) were analysed once.

Audit of the deterministic 10 percent sample (second reviewer, independent reading of the RTL):

| ID | verdict | evidence (one sentence) | correction needed |
|---|---|---|---|
| PB-49 | tp | `m_canfd_tt.sv:752` runs the NTU generator on `i_tt_en` (= `PARA_CANFD_TT_EN`, top:2274) with denom reset 0x1000 (csr:5412) and `m_canfd_tt.sv:1106-1118` fires `apw` and level 3 every 256 NTU at `appwd_lim` reset 1 (csr:5477) in mode 0, while `tt_fail` only reaches status registers (top:2338) and `o_tx_permit_can` is forced 1 at tt.sv:529. | HDS 10.13.10/REQ-TT-008 do not say "mode 0 is plain CAN" in words; the support is DEC-113 (`o_tt_active` = mode not 0). Cite that. |
| F-46 | tp | `sf_num` is 8 bits and `ef_num` 7 bits with no clamp (csr:4040; top:886-888; `m_canfd_rxh.sv:647,659` load them into the 8-bit `reg_filter_count` unchanged), while regs_canfd.json:2039/2060 and REQ-MSG-003 limit them to 128 and 64. | none |
| F-21 | partial | No file or text under `verification/` carries TEST-040/050/064/061 and DV spec row 101 says "TEC / REC not modelled in the reference node", but a CC CRC-error case does exist (`verification/tests/unit/tb_bsp_iso_rx.sv:6` `rx_crc`, flag starts at the first EOF bit) and `tb_sys_delerr.sv:19` checks `dom_lim` at one point (40 > 32). | Say "FD CRC timing, LEC/DLEC check of a CRC error, table-driven rules 1-12 and the dom_lim boundary points are not built"; the CC CRC-flag timing is covered at unit level (not under TEST-064). Also state that `tb_sys_boff.sv` only prints `i_bo_cnt` (line 78), it never writes it. |
| F-40 | tp | `m_canfd_txh.sv:1190` clears `reg_tx_frame`, then `:1359` stores each fetched 32-bit RAM word whole, nothing in txh or cdc masks the bytes after the DLC, so REQ-MSG-021 "all unused payload bytes ... are zero" is violated for DLC 1-3 and 5-7. | Severity Medium is generous for a bus-invisible defect (Low is defensible). The E2E-signature remark is unverified. |
| F-69 | tp | `m_canfd_tt.sv:772-821` and `:936-1035` check list length, power-of-two matrix, L2 rdlc >= 4, order by mark, EndOfList, msg >= TXBUF_MAX, Tx_Ref without `tm_en` and mark < cycle time, but nothing checks Tx_Merged chain, Rx-in-Tx-window, Rx near reference, trigger before the end of the reference message, or level-1 rdlc = 0 (only the L2 test at :775). | The EndOfList sentence is debatable: the RTL only loads `trig_num` words, so it conflicts with HDS 10.13.4 only if `trig_num` spans words behind the Watch trigger; HDS does not define `trig_num` that way. Severity High is one level high (Medium). |
| F-55 | tp | `constraints/m_canfd_top.sdc:3-5,33-39` has no `set_clock_groups`, uses `set_max_delay -datapath_only 10` and `set_false_path -hold`; HDS line 4035 says "Clock groups are avoided on purpose" (DEC-182) and REQ-PD-001 (HDS line 304) still asks for "separate asynchronous clock groups". | none (severity Medium vs Minor: documentation only, acceptable) |
| PB-13 | tp | `m_canfd_bsp.sv:801-802` drive `o_sts_rbrs = i_data_phase` (live, 0 after the frame) and `o_sts_resi = reg_rx_res` (the r0 bit, dominant in legal FD frames; recessive only for PXE, see :803), while `reg_rx_frame_brs/esi` are latched at :1539-1542 and used only for the Rx element (:752-756); regs_canfd.json:646/652 define BRS/ESI of the last received frame. | none |
| F-61 | tp | `m_canfd_top.sv:2194` bit map counted from the LSB gives bits 28:25 = 4'd0 and bit 29 = `w_saf_irq_event_bus`; bits 28/27 are `saf_unc`/`saf_cor` (top:2709-2714), so only injection can set them; HDS line 1004 lists "corrected error, uncorrectable error, other fault (three flags)". | Also cite DEC-113 (HDS line 1414), which records that saf_cor/saf_unc are "not split" on purpose; the fix should say whether the HDS or the RTL moves. |
| PB-11 | tp | `m_canfd_bsp.sv:951` `w_crc_flag_start = ~w_err_detect & ...`, `w_del_form_err` needs state ERR_DEL while the flag start needs ACK_DEL/CRC_WAIT, so the capture at :1902 never fires for a receiver CRC error; the only other writers of `reg_err_start`/`reg_err_code` are the reset and clear (:1831-1867), `eml` writes LEC/DLEC only on `i_err_start` (eml:205-209) and `o_evt_crc_err` is unconnected (top:1595). | none |
| PB-44 | tp | `m_canfd_tt.sv:744-749` sets `reg_global_offset = gt_pre - local_time` and `reg_disc_nxt = 1`, but at the master's own reference success `:1051-1057` (later NBA, so also wins in the same clock) clears `reg_disc_nxt` and forces `reg_global_offset <= 0` for `i_tm_en` at level 2, so `w_global_time` (tt:437) falls back to local time; unit test `tb_tt_extsync.sv` only checks the time right after SGT. | Severity High / INFERENCE is fine (optional EXTSYNC feature, High is at the upper end). |
| F-49 | partial | `m_vlsit_csr_canfd.sv:6872-7076` guards are constant-false (`COUNT > k`), the 28 (PN_NUM 4) and 49 (PN_NUM 1) SELRANGE counts and slang 0 match `logs/lint/summary.json`, so the warnings are benign; but `lint/vlsit_canfd_waiver.vlt` has no SELRANGE entry and the waived runs still show SELRANGE 28/49. | The Fix says "keep the lint waiver entry for SELRANGE"; no such entry exists, it has to be added (the waived runs still report 28 SELRANGE + 1 UNUSEDSIGNAL). "PN_NUM extremes tested (1 and 8)" is wrong: the matrix has only PN_NUM 4 (default) and 1 (`pn1_rxbuf0`); there is no PN_NUM = 8 run. |
| PB-53 | partial | `m_canfd_tt.sv:752-761` increment `reg_cycle_time` whenever `i_tt_en` and a tick exist, independent of `reg_cache_loading/valid`, while the sequencer starts only at `reg_cache_valid` (:394,939) and a first mark below the running cycle time takes branch 3'b001 (cfe, :1029); HDS 10.13.6 requires cycle time 0 at the beginning of the list. | The clause is HDS 10.13.6 (start-up), not 10.13.5. The fix must hold only `reg_cycle_time` (or restart it at cache-valid); holding `local_time` too is wrong because local time is free-running and feeds Sync_Mark and global time. |
| F-75 | tp | `m_canfd_tt.sv:883,889` raise `ssm` and (after the first) `csm` at every received reference, and `:1061,1076` raise only `sbc` (and `csm`) at the own reference, so a slave never sets `sbc`, a master never sets `ssm`, and `csm` fires on every reference although SCHEDULE -> SCHEDULE is no change; HDS line 2346 defines ssm = start of matrix cycle, sbc = start of basic cycle. | none |
| F-83 | tp | `logs/rule_check_rtl.md` has 266 ERROR rows (COM-13 180, of which bsp 130, eml 14, txh 18, pwr 7, btl 4, rxh 3, ts 2, tt 2; other rules 86), 216 WARN, "Rules failed: ... COM-13 ...", ARI-05 at bsp:705 and pn:125, and no rule-check waiver exists in `lint/` (only the Verilator `.vlt`). | Evidence range `m_canfd_bsp.sv:636-1500` is imprecise: the bsp COM-13 rows run from line 520 to 1989. "Several potential bugs are of this kind" is unproven; COM-13 rows in an `always_ff` with a default-then-override pattern are often intentional, so High is one level generous (Medium). |

| PB-07 | tp (main reviewer) | `m_canfd_bsp.sv:993-994` adds `~(reg_rx_rtr & ~reg_frame_fd & (PARA_CANFD_RTR_EN != 32'd1))` to `w_rx_end_good`, and `reg_evt_rx_success` is pulsed only under it (`m_canfd_bsp.sv:1978-1981`), `m_canfd_eml.sv:141` decrements REC only on that event. | none |

FN: `rtl/csr/m_vlsit_csr_canfd.sv` (reset of `cfd_tt_mtx.rdlc`, about line 5433, regs_canfd.json:3361) resets `rdlc` to 0x0 although its legal values are 0x1-0x8, and `m_canfd_tt.sv:503` copies `i_ref_dlc` into the reference frame unclamped, so a level-1 time master that was never given an `rdlc` sends a DLC-0 reference message with no cycle-count byte (no `cfe`, since tt.sv:775 checks only level 2); this is the reset-value side of the "level-1 rdlc = 0" item in F-69.

**Result of the audit: 15 sampled findings (14 judged by the second reviewer, 1 added when the late finding F-86 changed the sample size and judged by the main reviewer): true positive 12, partial 3, false positive 0, false negative 1. False-positive rate 0 of 15 (0 percent); partial (core right, detail, severity or evidence range to correct) 3 of 15 (20 percent); false negative 1 (the `rdlc` reset value, now finding `F-86`). The corrections of the three partial findings and the severity remarks (F-40, F-69 and F-83 judged one level generous) were applied to the text of the findings or are stated in the table; severities in the register were left as the reviewer proposed so that the engineer decides.**

### 1.6 Tóm tắt (Tiếng Việt)

Review RTL của CAN FD Controller (`m_canfd_top`, HEAD 1853791, RTL của commit 2fed1f8) so với HDS: **114 review item** (65 có vấn đề), **55 potential bug** (Critical 1, High 17, Medium 24, Low 13) và **86 finding** (đã gộp trùng). Ma trận nhất quán có đủ 137 requirement: 52 match, 61 mismatch, 22 chưa có bằng chứng, 2 chưa implement. Lint Verilator 5.055 và slang 12.1 trên 21 cấu hình parameter: 0 lỗi, slang 0 cảnh báo; với file waiver còn 29 cảnh báo SELRANGE/UNUSEDSIGNAL lành tính. Rule check VLSIT FAIL với 266 ERROR (180 là COM-13). Gate FAIL vì còn 1 Critical chưa waive: bước half-step của đồng bộ thời gian TTCAN level 2 (`PB-42`). Mọi dòng của findings register đang `Pending`: chỉ engineer có tên mới quyết định. Chưa chạy mô phỏng nào; các potential bug có nhãn `INFERENCE` cần test định hướng để xác nhận.

## 2. Review items

Every review point is checked one by one. Each item names its scope, the behaviour analysed in detail, what is expected, the result and the related findings. Các mục review dưới đây được kiểm từng điểm; dòng `VN` tóm tắt kết quả bằng tiếng Việt.

| Item | Title | Result | Related |
|---|---|---|---|
| RI-01 | Bit-time register decode, clamps and tuple validity (REQ-BTL-001, REQ-BTL-002) | pass | F-02, F-10 |
| RI-02 | Sample point, sample strobe and tx_point (REQ-BTL-006) | pass | F-01 |
| RI-03 | Rx input synchronizer and pin-to-logic latency (REQ-BTL-007, REQ-BTL-011) | pass | F-01, F-07 |
| RI-04 | Hard and soft synchronization, one sync per bit (REQ-BTL-003, REQ-BTL-009) | issue | PB-01, F-01 |
| RI-05 | Edge filter, bus integration and bus-off recovery (REQ-BTL-004, REQ-BTL-010) | issue | PB-02 |
| RI-06 | Bit-rate switching (REQ-BTL-008) | pass | F-01 |
| RI-07 | Transmitter delay compensation (REQ-BTL-005, REQ-BTL-012) | pass | F-03, F-04 |
| RI-08 | Timestamp counter and SOF capture (REQ-TS-001, REQ-TS-002) | issue | PB-03, F-05 |
| RI-09 | Timeout counter (REQ-TS-003) | pass | F-06 |
| RI-10 | Two clock domains and no clock gating (REQ-CLK-001) | pass | none |
| RI-11 | Crossing structures and quasi-static configuration (REQ-CLK-002) | not-assessable | F-08 |
| RI-12 | Rx path in arrival order and full-FIFO drop (REQ-PERF-001) | pass | none |
| RI-13 | Tx start latency bound (REQ-PERF-002) | not-assessable | F-09 |
| RI-14 | DLC to length mapping, Rx storage and DATA_MAX handling | pass | none |
| RI-15 | Tx DLC and length clamp (COM-13 at bsp:516-528) | issue | PB-10 |
| RI-16 | FD disabled (FD_EN=0, fdoe=0) and FD enable gating | pass | F-15 |
| RI-17 | Arbitration, retransmission and single-shot | pass | F-19 |
| RI-18 | Dynamic stuffing, destuffing and stuff error | pass | F-14 |
| RI-19 | CRC15/17/21 polynomials, init and covered bit stream (ISO) | pass | none |
| RI-20 | NISO selection and non-ISO frame profile | issue | F-12 |
| RI-21 | ISO FD fixed stuff bits and stuff count | pass | F-14 |
| RI-22 | Bit-rate switching points and ESI | issue | F-13, F-18 |
| RI-23 | ACK slot, ISO FD ACK tolerances and loopback | pass | none |
| RI-24 | Error frame, overload frame, delimiters and intermission (COM-13 at bsp:1237-1247, 1394-14 | issue | PB-04, PB-05, PB-08, F-17 |
| RI-25 | Intermission, third-bit SOF, idle SOF and arbitration join (REQ-FUNC-022) | issue | PB-06, PB-09 |
| RI-26 | Protocol exception (recessive res bit) | pass | none |
| RI-27 | Restricted operation | pass | none |
| RI-28 | Remote frames and PARA_CANFD_RTR_EN | issue | F-11, PB-07 |
| RI-29 | Transmit pause (cfd_ctrl.tx_pause) | pass | none |
| RI-30 | Acceptance filter element (m_canfd_flt) | pass | none |
| RI-31 | Parameter extremes (FD_EN=0, DATA_MAX 8..64, NISO_EN, RTR_EN) and COM-13 summary | pass | none |
| RI-32 | Fault-confinement counter arithmetic (TEC, REC, thresholds, saturation) | pass | F-20, F-21 |
| RI-33 | Generation of the fault-confinement events (rules 1-6, exceptions 1 and 2) | issue | PB-14, PB-15, PB-16, PB-21, F-21 |
| RI-34 | Error detection and error-flag timing (CRC, stuff count, form, ACK, bit) | pass | PB-11, F-29, F-21 |
| RI-35 | Last error code and protocol-error interrupt capture (LEC, DLEC) | issue | PB-11, F-21 |
| RI-36 | Bus-off, INIT and recovery (128 occurrences of 11 recessive bits, bo_cnt) | issue | PB-17, F-22, F-23, F-30, F-21 |
| RI-37 | Safety mirror of the error counters (PARA_CANFD_SAF_CNT_EN=1) | issue | PB-12 |
| RI-38 | Frame status flags for software (cfd_sts rfdf / rbrs / resi, ecnt, lec) | issue | PB-13 |
| RI-39 | Timing configuration clamp and rejection (cfg_fix, INIT hold) | issue | PB-20, F-22 |
| RI-40 | Stuck-dominant detection (dom_lim, dom_stk, dom_to) | issue | F-28, F-21 |
| RI-41 | Wake-up frame filter (partial networking) | pass | F-27, F-21 |
| RI-42 | Power state machine, sleep entry, silence, restart | issue | PB-21, PB-22, F-33 |
| RI-43 | Wake-up sources and the retained wake request | issue | PB-19, F-24, F-25 |
| RI-44 | Clock-stop handshake (i_clk_stop_req, o_clk_stop_ack, o_clkc_stop_ack) | issue | PB-18, F-26, F-31, F-20 |
| RI-45 | Parameter extremes and structural elaboration of the group | pass | none |
| RI-46 | Verification evidence for the group (tests and assertions named in the traceability) | issue | F-20, F-21 |
| RI-47 | Message RAM arbiter: round robin, one request at a time, bubble | issue | PB-31 |
| RI-48 | Message RAM range checks and fault routing | issue | F-39, F-45, PB-31 |
| RI-49 | Rx acceptance filter walk | issue | PB-26, F-43 |
| RI-50 | Rx FIFO 0/1: store, indices, blocking and overwrite, acknowledge | issue | PB-25, F-41 |
| RI-51 | Dedicated Rx buffers and new-data flags | issue | PB-30, F-36, F-45 |
| RI-52 | Rx element format, write order and data consistency | pass | none |
| RI-53 | Rx hand-off overrun, high-priority match and soft reset interplay | issue | PB-24, F-35, F-36 |
| RI-54 | Rx service time budget and `flt_peak` | issue | F-34 |
| RI-55 | Tx key cache, request scan and cache invalidation | issue | PB-28 |
| RI-56 | Tx arbitration order (identifier, PRIO, express, ties) | issue | PB-32 |
| RI-57 | Tx FIFO / queue pointers and buffer-count extremes | pass | none |
| RI-58 | Tx fetch, commit point, cancellation (early and late) and its interplay with start | issue | PB-29, F-42 |
| RI-59 | Retransmission limit per buffer, arbitration loss, DAR | pass | none |
| RI-60 | Tx event FIFO (TXE) and loss when full | issue | PB-23, F-44 |
| RI-61 | Trigger-transmit buffers | pass | F-37 |
| RI-62 | Parameter extremes: TXBUF_MAX, RXBUF_MAX, RXF_MAX, TXE_MAX, RXFIFO_NUM, MRAM_AW | issue | PB-27, F-38, F-41 |
| RI-63 | Tx element format and the CDC frame bundle (Tx direction) | issue | F-40 |
| RI-64 | TXH normal-arbitration pipeline (PARA_CANFD_TXH_PIPE_STAGES 0, 1, 2) | pass | F-38 |
| RI-65 | DMA request/acknowledge, both handshake modes | pass | none |
| RI-66 | Tx pause, fault address, timestamps | pass | none |
| RI-67 | APB register interface (REQ-IF-001) | pass | F-56 |
| RI-68 | Message RAM master (REQ-IF-002) | pass | PB-36 |
| RI-69 | DMA requests (REQ-IF-003, IF-008 to IF-012) | pass | PB-34 |
| RI-70 | Interrupt lines and injection (REQ-IF-004) | pass | F-51 |
| RI-71 | CAN transmit and receive pin (REQ-IF-005) | pass | F-51 |
| RI-72 | Redundant bus pair (REQ-IF-006) | pass | none |
| RI-73 | Transceiver enable (REQ-IF-007) | issue | F-51 |
| RI-74 | Reset architecture (REQ-RESET-001, REQ-RESET-002) | pass | none |
| RI-75 | Software reset of the message handling side (REQ-RESET-003) | issue | PB-33 |
| RI-76 | Option parameters remove their logic (REQ-PARAM-001) | issue | F-48, PB-34 |
| RI-77 | Illegal parameter rejection (REQ-PARAM-002) | issue | F-47, F-50, PB-35 |
| RI-78 | SELRANGE lint warnings in the generated CSR (lint evidence) | pass | F-49 |
| RI-79 | RTL design rules (REQ-RTL-001) | issue | F-52 |
| RI-80 | Output registering (REQ-RTL-002) | issue | F-51 |
| RI-81 | Verification scope and CDC/SDC evidence (REQ-VER-001, REQ-VER-002, REQ-PD-001) | issue | F-53, F-54, F-55, F-57 |
| RI-82 | Build resolution of the safety mechanisms (BUILD = EXPLICIT / PRESET & FEATURE) | pass | RI-83, RI-84 |
| RI-83 | Build parameter passed to the producers of RAM, WDT and CNT | issue | PB-37 |
| RI-84 | Elaboration-time checks of illegal parameter combinations | issue | F-58 |
| RI-85 | Flag set, enable gating, o_saf_err and injection in m_canfd_safe | pass | - |
| RI-86 | Stop reaction and the local retained stop of the CAN domain | pass | PB-41 |
| RI-87 | Write protection, lock and key (m_canfd_wprot) | pass | F-65 |
| RI-88 | Register parity (SM-03) and APB write check (SM-16c) | issue | F-59, F-67 |
| RI-89 | CAN clock monitor (SM-05) | issue | PB-40, F-67 |
| RI-90 | Lock-step duplicate CAN core (SM-15, REQ-SAFE-010) | pass | F-63, F-64 |
| RI-91 | Message RAM ECC flags and access watchdog (SM-01, SM-02) | issue | PB-38, PB-37 |
| RI-92 | Error-counter mirror (SM-06) and FSM state compare (SM-07) | issue | PB-39, F-62, PB-37 |
| RI-93 | Tx key cache parity, trigger parity, DMA watchdog and sanity checks (SM-12, 13, 14, 16) | pass | - |
| RI-94 | Visibility of built and unbuilt mechanisms in the CSR and in the interrupt path | issue | F-60, F-61 |
| RI-95 | Verification evidence for the build presets and the elaboration stop | issue | F-66 |
| RI-96 | NTU generator, time bases and Sync_Mark | issue | F-77, PB-54, PB-43 |
| RI-97 | Trigger cache load, list order and time-mark compare | issue | PB-51, PB-53, F-69 |
| RI-98 | Tx window, trigger descriptor and cancel path | issue | PB-52, F-72, F-79 |
| RI-99 | Reference message, cycle count and direct BSP path | issue | PB-43, PB-46, PB-54, F-76 |
| RI-100 | Rx triggers and miss bitmaps | issue | PB-45, F-80 |
| RI-101 | Level 2 drift compensation and phase correction | issue | PB-42, F-70 |
| RI-102 | External synchronisation (ECS, SGT), CDC and write protection | issue | F-71, PB-44, PB-55 |
| RI-103 | Event-synchronised mode and gap control | issue | PB-47 |
| RI-104 | Synchronisation state machine, Watch triggers and events | issue | F-73, F-75 |
| RI-105 | Watchdog, error level and reaction to fatal errors | issue | F-70, PB-49 |
| RI-106 | Time mark and stop-watch | issue | PB-50 |
| RI-107 | TT_EN = 0 elaboration, CSR gating and tt_mode | issue | PB-48, PB-49, F-78, F-74 |
| RI-108 | FD frames and TT windows | issue | F-68 |
| RI-109 | Trigger-cache read errors (range and ECC) | pass | none |
| RI-110 | Dead CSR fields L2_SEL and EECS (DEC-180) | pass | none |
| RI-111 | Static contract: top ports and parameters against HDS sections 6 and 8 | issue | F-50 |
| RI-112 | Lint and elaboration over 21 parameter configurations | issue | F-82 |
| RI-113 | VLSIT RTL rule check of the current RTL | issue | F-83 |
| RI-114 | Age and completeness of the verification, lint, CDC, RDC, SDC and synthesis evidence | issue | F-84, F-85 |

### RI-01 Bit-time register decode, clamps and tuple validity (REQ-BTL-001, REQ-BTL-002)

- Scope: HDS 10.6.1, REQ-BTL-001, REQ-BTL-002, REQ-ERR-005; nominal 8..641 tq, data 5..385 tq, common prescaler m = 1..32.
- RTL: `m_canfd_btl.sv:152-236` (`p_com_btl_config`: decode, clamps, `w_nom_valid`, `w_data_valid`, `w_cfg_tuple_valid`); `m_canfd_btl.sv:328-340` (cfg_check capture and cell rebase); `m_canfd_top.sv:1377-1411` (slices of `w_cfg_can`).
- Behaviour: FACT: the register codes are value-1 for nbrp, nprop, nphs1, nphs2, nsjw, dsjw, dbrp, dphs1, dphs2 and direct for dprop. Scalar clamps: nbrp above 31 is clamped, nprop code above 383 is clamped to 384, dprop above 128 is clamped, nphs2 and dphs2 code 0 become 2. `w_nom_valid` (222-226) requires total 8..641, nphs2 >= 2, nphs2 >= nsjw, nsjw &lt;= nphs1. `w_data_valid` (227-233) requires total 5..385, dbrp == nbrp, dphs2 >= 2, dphs2 >= dsjw, dsjw <= dphs1 and data total <= nominal total. `w_cfg_tuple_valid` (234-235) is nom_valid AND (FD_EN == 0 OR data_valid). The result is registered only at `i_cfg_check`, which `m_canfd_bsp.sv:772` pulses from `i_cfd_ctrl_init`. All index widths were checked: len1 <= 640, cell_end <= 768 fits 10 bits, len2 &lt;= 128 fits 8 bits. There is no PHASE_SEG2-to-PHASE_SEG1 clamp. The config bit slices of `w_cfg_can` were verified against the concatenation order of `i_cfg_bus` with a script (306 bits = LPARA_CANFD_CFG_W).
- Expected: HDS 10.6.1 and REQ-BTL-001/002: ranges above, PS2 >= max(SJW, IPT=2), SJW <= min(PS1, PS2), one common prescaler, data rate not below nominal, no PS2 clamp; REQ-ERR-005: illegal tuple is not repaired.
- Result: `pass`
- Related: F-02, F-10
- Reqs: REQ-BTL-001, REQ-BTL-002
- VN: Việc giải mã thanh ghi, clamp scalar và kiểm tra tuple bit-time (8..641 tq, 5..385 tq, dbrp == nbrp) khớp với spec; chỉ có ghi chú về tuple data bị kiểm tra cả khi FD tắt.

### RI-02 Sample point, sample strobe and tx_point (REQ-BTL-006)

- Scope: HDS 10.6.4/10.6.5, REQ-BTL-006, DEC-174.
- RTL: `m_canfd_btl.sv:405-436` (tick branch: sample when `reg_t == reg_len1`, wrap at `reg_t >= w_cell_end` with `reg_tx_point <= 1`); `m_canfd_btl.sv:385-399` (DEC-174: `reg_tx_point &lt;= 1` on a SEG2 restart); `m_canfd_btl.sv:288-296` (restart value of `reg_t`/`reg_div`).
- Behaviour: FACT: `reg_sample`, `reg_sample_val` and `reg_tx_point` are registers, so each strobe lasts one CAN clock. The sample is taken at the prescaler tick when the quantum counter equals `reg_len1` (SYNC_SEG counted as t=0, so the sample is 1 + tseg1 quanta after the start of SYNC_SEG). After a restart the counter is loaded with 0 (brp > 1, div = 1) or 1 (brp = 1, div = 0) so the edge clock itself counts as the first clock of SYNC_SEG. `reg_tx_point` is set at the wrap of the cell and, per DEC-174, when a SEG2 restart ends the bit early. There is no triple sampling. No potential bug found in this item; the exact clock position of the sample after a correcting resynchronization is a different matter (PB-01).
- Expected: one decision per bit at the end of PHASE_SEG1, `sample_val` with a one-clock `sample`; `tx_point` one clock at the start of SYNC_SEG of the next bit (REQ-BTL-006).
- Result: `pass`
- Related: F-01
- Reqs: REQ-BTL-006
- VN: Sample strobe và tx_point là xung một clock, đặt đúng tại cuối PHASE_SEG1 và đầu SYNC_SEG (kể cả DEC-174), nhưng TEST-036 và SVA-010/011 chưa có nên chưa được kiểm chứng.

### RI-03 Rx input synchronizer and pin-to-logic latency (REQ-BTL-007, REQ-BTL-011)

- Scope: HDS 10.6.2, REQ-BTL-007, REQ-BTL-011, DEC-169.
- RTL: `m_canfd_top.sv:1366-1374` (`u_canfd_sync_bit_rx`, reset value 1); `m_canfd_sync_bit.sv` (wrapper of `m_vlsit_afifo_sync`); `..\001_AsyncGrayFIFO\rtl\m_vlsit_afifo_sync.sv`; `m_canfd_pwr.sv:143` (pin mux `o_can_rx`); `m_canfd_btl.sv:270-274, 300-305` (edge detect from `i_rx_sync` and `reg_rx_prev`).
- Behaviour: FACT: the pin goes through a two-flop synchronizer with reset value 1 (recessive) and no logic between the stages and no fan-out from the first stage; the BTL only sees the second stage `i_rx_sync`. The synchronizer sits in the top, outside the BTL, as DEC-169 requires. The edge detector uses `i_rx_sync` and a one-clock history, so for brp = 1 the SOF edge reaches the BTL 2 clocks after the pin and the sample is at c + 2 + tseg1 (INFERENCE, derived from the restart load value; not simulated). In `m_canfd_pwr.sv:143` a combinational 2:1 mux (`w_bus_sel_eff ? i_can_rx_b : i_can_rx`) sits before the first flop; the select is a quasi-static CAN-domain register (F-07). The RTL contains no claim of noise immunity other than the `efbi` filter (REQ-BTL-011), and there is no pulse-width filter outside integration.
- Expected: two-flop synchronizer, second stage only, latency 2 CAN clocks, outside `m_canfd_btl`; no general noise-immunity claim.
- Result: `pass`
- Related: F-01, F-07
- Reqs: REQ-BTL-007, REQ-BTL-011
- VN: Đường Rx đi qua synchronizer hai flop ở top đúng như DEC-169 và RTL không tuyên bố khả năng chống nhiễu ngoài bộ lọc efbi; chỉ có một mux tổ hợp trước flop đầu là điểm quan sát CDC.

### RI-04 Hard and soft synchronization, one sync per bit (REQ-BTL-003, REQ-BTL-009)

- Scope: HDS 10.6.4 (pseudocode), REQ-BTL-003, REQ-BTL-009, TEST-008, TEST-036, TEST-037, TEST-104.
- RTL: `m_canfd_btl.sv:270-286` (`w_raw_edge`, `w_edge_accept`, `w_hs_own`, `w_edge_noop`); `m_canfd_btl.sv:356-436` (the if / else-if chain of the state register); `m_canfd_btl.sv:371-399` (SEG1 lengthen, SEG2 shorten); `..\verification\models\can_bit_timing_model.py` (model).
- Behaviour: FACT: an edge is eligible only when `i_rx_sync` falls with `reg_rx_prev` high, the previous sample was recessive (`reg_sample_q`) and `reg_synced` is 0, which gives one sync per sample interval. A transmitter in the data phase is excluded (`i_no_resync`). Hard sync and a restart (SEG1 with t <= SJW, SEG2 with error <= SJW) reload `reg_t`, `reg_div` and the segment lengths; the edge clock is itself a tick. The structure is `if (w_edge_accept && !w_edge_noop) ... else if (w_tick) ... else reg_div++` (359, 405, 434). The two non-restart soft-sync branches (SEG1 lengthen at 379-382 and SEG2 shorten at 395-398) change only `reg_len1` or `reg_len2` and do not touch `reg_t` or `reg_div`; because they sit in the first branch, the tick processing and the prescaler increment of that clock are skipped. The model keeps the tick for these cases (`_finish(..., advance=True)`); only restart/hard sync returns without advance. Consequence (INFERENCE from the code, not simulated): for every correcting soft resync the bit cell is one CAN clock longer than the model and the spec: SEG1 lengthening moves the sample by sjw*m + 1 clocks (m = 1 gives SJW + 1 tq), SEG2 shortening gives only sjw*m - 1 clocks (m = 1 with SJW = 1 gives no shortening). When the edge falls on the same clock as the sample tick in SEG1 the sample is skipped on that clock and taken one clock later. The earlier fix in the bug report (stall on a no-op event) removed the stall only for `w_edge_noop`; the stall of the correcting branches remains. `tb_btl_osc.sv` keeps edge errors within SJW so the shorten branch is not exercised, and no RTL-versus-model compare test (TEST-036) exists.
- Expected: HDS 10.6.4: lengthen PHASE_SEG1 / shorten PHASE_SEG2 by at most SJW time quanta, one tick per prescaler period; ISO oscillator tolerance (REQ-BTL-009) assumes the exact SJW.
- Result: `issue`
- Related: PB-01, F-01
- Reqs: REQ-BTL-003, REQ-BTL-009
- VN: Khi soft resync chỉnh SEG1/SEG2 thì nhánh edge bỏ qua tick của clock đó nên bit cell dài hơn một CAN clock so với model và spec (xem PB-01).

### RI-05 Edge filter, bus integration and bus-off recovery (REQ-BTL-004, REQ-BTL-010)

- Scope: HDS 10.6.7 (10.6.4 for the cycle), interface table 14.2 (`i_bus_integrating` = bus integration or bus-off recovery, line 2831), DEC-129, REQ-BTL-004, REQ-BTL-010.
- RTL: `m_canfd_btl.sv:272-279, 342-354` (filter and `reg_dom_run`); `m_canfd_bsp.sv:773-778` (`o_bus_integrating`, `o_hard_sync_en`); `m_canfd_bsp.sv:546` (`w_bo_recover`); `m_canfd_bsp.sv:1004-1020, 1231-1235` (INTEG and BUS_OFF FSM); `m_canfd_bsp.sv:1740-1790` (`reg_idle_count`).
- Behaviour: FACT: the filter counts consecutive dominant nominal quanta (`w_nom_tick`, `reg_dom_run`) only while `i_bus_integrating & efbi`; an edge qualifies when `reg_dom_run >= 1` at a nominal tick with RX still dominant, i.e. at the second consecutive dominant quantum. Outside integration the raw edge is used, so the filter is inactive during frames. The recessive-sample counter `reg_idle_count` counts at sample, is cleared on a dominant sample and by `i_sync_edge` in INTEG or `w_bo_recover`, and is held at 0 while INIT is set or `i_cdc_ready_can` is low, so the 11-bit condition starts when integration starts. FACT: `o_bus_integrating` is true only in state INTEG (773) and `o_hard_sync_en` is INTEG, IDLE, INTERM (not the first bit) or SUSP (775-778); the state BUS_OFF is in neither. INFERENCE: during bus-off recovery (state BUS_OFF, `w_bo_recover`) the BTL therefore neither hard-synchronizes on an eligible edge nor applies the `efbi` filter, although the HDS and DEC-129 say both apply to bus-off recovery. The count of 128 x 11 recessive bits runs on a free-running sample phase. Not simulated.
- Expected: REQ-BTL-004: filter applies during bus integration AND bus-off recovery; REQ-BTL-010: hard-sync on eligible edges while integrating, restart the counter at every synchronizing edge.
- Result: `issue`
- Related: PB-02
- Reqs: REQ-BTL-004, REQ-BTL-010
- VN: Trong trạng thái BUS_OFF (bus-off recovery) hai tín hiệu o_bus_integrating và o_hard_sync_en đều bằng 0 nên efbi và hard sync không áp dụng như spec yêu cầu (xem PB-02).

### RI-06 Bit-rate switching (REQ-BTL-008)

- Scope: HDS 10.6.6, REQ-BTL-008, REQ-FUNC-011.
- RTL: `m_canfd_btl.sv:405-422` (rate switching at the sample), `m_canfd_btl.sv:247-253, 439-443` (`w_err_nom`, nominal fallback); `m_canfd_bsp.sv:765-822` (candidate inputs); `m_canfd_bsp.sv:806-822` (`o_hs_edl`, `o_tdc_*`).
- Behaviour: FACT: the switch is taken only at the sample strobe of the bit (`reg_t == reg_len1`): the nominal candidate reloads `reg_len2` with the nominal PHASE_SEG2 and clears `reg_phase_data`; the data candidate requires `i_rx_sync == 1` (the BRS bit recessive), is built only with FD_EN = 1 and sets `reg_phase_data`, loading the data PHASE_SEG2. The next wrap loads the data `len1`/`len2`. Because nbrp == dbrp is enforced, the quantum length is unchanged at the switch. After a detected error in the data phase `w_err_nom` selects the nominal lengths for the rest of the bit and `reg_phase_data` is cleared (439-443). A wrap or a sync in the same cycle loads the nominal lengths through `w_seg*_active`. No potential bug found in the switching itself. Non-ISO FD rules are not reviewed (REF-002 not available).
- Expected: ISO FD: BRS bit and CRC delimiter timing per REQ-FUNC-011; data timing from the sample point of BRS (SVA-014 describes one nominal plus one data bit).
- Result: `pass`
- Related: F-01
- Reqs: REQ-BTL-008
- VN: Việc chuyển tốc độ chỉ xảy ra tại sample point của bit BRS/CRC delimiter và dùng lại cùng prescaler nên khớp spec ISO FD; SVA-014 chưa tìm thấy trong repo.

### RI-07 Transmitter delay compensation (REQ-BTL-005, REQ-BTL-012)

- Scope: HDS 10.6.9, REQ-BTL-005, REQ-BTL-012, DEC-104, DEC-077 to DEC-084, R10.
- RTL: `m_canfd_tdc.sv:74-111` (validity, filter, qualification, `o_tdc_active`, ssp event); `m_canfd_tdc.sv:117-131` (287-entry history); `m_canfd_tdc.sv:134-167` (measurement counter, echo, timeout); `m_canfd_tdc.sv:170-188` (bit error pulse); `m_canfd_top.sv:1414-1434` (instance, `w_tdc_ena_eff`); `m_canfd_bsp.sv:816` (`o_tdc_measure_start`), `m_canfd_bsp.sv:909, 944` (error masking).
- Behaviour: FACT: the measurement starts at the tx_point of the res bit of a transmitted FD frame with BRS recessive and ISO mode (`m_canfd_bsp.sv:816`), counts one i_clk_can period per count (the module has no tick input from the BTL), and sets `tdcv = count + 1` at the echo. `rx_armed` is set only after a recessive level so a stuck-dominant line cannot give a short delay. The timeout occurs at the 127th count with the echo having priority; `tdcv` keeps its last value and one timeout pulse is emitted. The filter (`tdcf > tdco`) completes at the first count where `tdcv_candidate + tdco >= tdcf` with RX dominant, and does not replace `tdcv`. `w_tdc_delay_valid` (74-77) needs tdco 1..160 and sum 1..287; the sums are 9-bit with maximum 287 or 383, so no wrap. The history index is `delay - 1`, consistent with the measurement origin. `w_tdc_ena_eff` (top 1434) requires nbrp[8:1] == 0, i.e. m = 1 or 2. Primary-sample bit errors are masked by `~i_tdc_active` and the SSP error is raised at the next `i_sample`. Observations: tdco = 0 (the reset value) or above 160 disables the SSP silently with no cfg_fix (F-03); the TDC module is instantiated in every build irrespective of FD_EN / TDC_EN (F-04). No potential bug found.
- Expected: TDC counted in tq.min, 127 timeout, tdco 1..160, 287-entry history, only m = 1 or 2, one timeout event, `tdcv` retained.
- Result: `pass`
- Related: F-03, F-04
- Reqs: REQ-BTL-005, REQ-BTL-012
- VN: Khối TDC đếm theo tq.min (một chu kỳ i_clk_can), timeout 127, tdco 1..160, tổng 9 bit không tràn và chỉ bật khi m bằng 1 hoặc 2, khớp spec; chỉ có hai ghi chú nhỏ về tdco = 0 và việc không loại TDC khỏi build.

### RI-08 Timestamp counter and SOF capture (REQ-TS-001, REQ-TS-002)

- Scope: HDS timestamp section (data-width table, line 1072), REQ-TS-001, REQ-TS-002, DEC-068, TBD-045.
- RTL: `m_canfd_ts.sv:82-83, 90-101, 110-140` (outputs, source select, counter and prescaler); `m_canfd_ts.sv:113-126` (capture registers); `m_canfd_bsp.sv:573-607, 822` (`w_tx_start`, `w_tx_join`, `w_tx_sof_sample`, `w_rx_sof_start`, `o_rx_sof_sample`); `m_canfd_bsp.sv:1436, 1502-1506, 1547` (`reg_rx_timestamp`); `m_canfd_top.sv:2095-2124, 2623`.
- Behaviour: FACT: the counter is 16 or 32 bits (a 16-bit build zeroes the upper half) with a prescaler of 1 to 16 CAN clocks; `ts_sel` 1 selects the counter, 2 the external vector (needs `PARA_CANFD_TS_EXT_EN`), other codes give 0. The outputs are a combinational pass-through of the live value in the SOF sample cycle and a held register otherwise (82-83). Receive: `reg_rx_timestamp` in the BSP is loaded only at `w_rx_sof_start` (1436) and at the end of a transmitted frame, from `i_tx_timestamp_can` (1547). The BSP excludes the own-transmit start and the join case from `o_rx_sof_sample` (822), so the TS module does not capture an Rx stamp for them. At `w_arb_loss` (1502-1506) the node becomes a receiver by clearing `reg_tx_role` and setting `reg_rx_store_en`; `reg_rx_timestamp` is not loaded from the Tx stamp there. INFERENCE (grep shows only the three assignments of `reg_rx_timestamp`): a frame received after a lost arbitration (own start or tx_join) is stored with the Rx timestamp of an earlier frame instead of its own SOF time; the Tx stamp captured at that SOF is used only by the Tx event of a later successful attempt. No test of timestamp after arbitration loss was found. The `PARA_CANFD_TS_W` = 64 case (listed in the user's brief) is not a legal value of the HDS; the RTL builds a 64-bit counter truncated to 32 bits, reports `ts_w32 = 0` and has no elaboration check (F-05).
- Expected: capture at the SOF sample point for received AND transmitted frames and transfer the captured value with the completed frame (REQ-TS-002).
- Result: `issue`
- Related: PB-03, F-05
- Reqs: REQ-TS-001, REQ-TS-002
- VN: Bộ đếm timestamp và prescaler đúng spec, nhưng khi node thua arbitration thì reg_rx_timestamp không được nạp từ timestamp SOF của Tx nên frame nhận được mang timestamp cũ (xem PB-03).

### RI-09 Timeout counter (REQ-TS-003)

- Scope: HDS timeout counter, REQ-TS-003, TBD-047.
- RTL: `m_canfd_ts.sv:143-180` (BUS-domain down-counter, reload and restart); `m_canfd_top.sv:2119-2123` (rx0/rx1/txe inputs), `m_canfd_top.sv:2194` (`w_tout_event` into the interrupt vector).
- Behaviour: FACT: the counter is 16 bits in the BUS domain. In continuous mode it reloads from `i_tout_period` (period 0 is treated as 1); in the started modes (`tout_sel` = RX0, TXE, RX1) it restarts on the matching "new element" pulse from the handler (`w_tout_restart`). The event is a one-clock pulse when the count goes from 1 to 0. A period of 0 does not fire at once. The counter is cleared and the event suppressed when the feature is off. No potential bug found. The HDS data-width table says the counter counts "BUS clocks divided by the timeout prescaler", but no prescaler register exists in `regs_canfd.json` (`cfd_tout_cfg` has only tout_on, tout_sel, tout_per); the RTL counts BUS clocks directly (F-06).
- Expected: 16-bit down-counter, continuous or started by Rx FIFO / Tx event FIFO, interrupt at zero.
- Result: `pass`
- Related: F-06
- Reqs: REQ-TS-003
- VN: Bộ đếm timeout 16 bit chạy ở miền BUS, hỗ trợ chế độ liên tục và chế độ khởi động bởi Rx FIFO/Tx event, đúng spec; chỉ có chênh lệch tài liệu về timeout prescaler.

### RI-10 Two clock domains and no clock gating (REQ-CLK-001)

- Scope: HDS 7.1 (line 1010), REQ-CLK-001, DEC-006.
- RTL: `m_canfd_top.sv:2585, 2587` (CSR `i_clk_apb` and `i_clk_reg` tied to `i_clk_bus`); `m_canfd_top.sv` (port list and all `always_ff` clocks); `m_canfd_pwr.sv`.
- Behaviour: FACT: the only clock inputs are `i_clk_can` and `i_clk_bus`; the CSR block receives `i_clk_bus` for both of its clocks. A search for clock gating (`gated`, ICG cells, clock enables derived into a clock) found only signal names in the CDC module and no gate; every `always_ff` is on one of the two clocks. No potential bug found.
- Expected: exactly two asynchronous clock domains, no other clock, no clock gating inside the IP.
- Result: `pass`
- Related: none
- Reqs: REQ-CLK-001
- VN: IP chỉ dùng hai clock i_clk_can và i_clk_bus, CSR được nối vào i_clk_bus và không có clock gating nên khớp REQ-CLK-001.

### RI-11 Crossing structures and quasi-static configuration (REQ-CLK-002)

- Scope: HDS 7.2 (CDC table, lines 1017-1044), REQ-CLK-002, SVA-006, TEST-029.
- RTL: `m_canfd_cdc.sv:351-382` (configuration snapshot on INIT edges, `LPARA_INIT_HOLD_CLK`); `m_canfd_cdc.sv:388-413, 446-447` (Rx afifo); `m_canfd_sync_bit.sv`; `m_canfd_sync_hsk.sv`; `m_canfd_clkmon.sv`.
- Behaviour: FACT for the part read: the INIT level is synchronized to CAN with reset value 0 and `reg_cfg_can` takes `i_cfg_bus` when the synchronized INIT changes; INIT is held for 3 CAN clocks after its fall, so the CAN domain sees the new configuration only after the snapshot (quasi-static while INIT = 0). `m_canfd_sync_bit` is a two-flop synchronizer without logic in front; `m_canfd_sync_hsk` is a four-phase toggle handshake with a held bundle; `m_canfd_clkmon` uses a Gray counter and 16 two-stage synchronizers. Fields that take effect only at the next INIT edge (pn_on, dom_lim, bo_cnt, tmark, tm_src) are documented. NOT DONE: the instances of `m_canfd_cdc.sv:531-1040` and the other direct crossings in the top were skimmed, not traced one by one; a complete CDC crossing audit (and the existence of SVA-006) belongs to a CDC review.
- Expected: every crossing uses one of the structures of HDS 7.2; configuration changes only while INIT = 1.
- Result: `not-assessable`
- Related: F-08
- Reqs: REQ-CLK-002
- VN: Phần snapshot cấu hình và các synchronizer đã đọc đều đúng cấu trúc, nhưng các crossing còn lại chưa được lần theo từng cái và SVA-006 chưa tìm thấy nên chưa đánh giá đủ.

### RI-12 Rx path in arrival order and full-FIFO drop (REQ-PERF-001)

- Scope: HDS 13 (PERF), DEC-065, REQ-PERF-001, line 1586 (Tx/Rx buffering).
- RTL: `m_canfd_cdc.sv:388-413, 446-447` (Rx afifo, `o_rx_full_can`); `m_canfd_cdc.sv:848-871` (overflow event to BUS); `m_canfd_top.sv:1240` (`o_rx_overflow_can` open), `m_canfd_top.sv:3001` (`cfd_rx_sts.ovr` from `w_rx_overflow_bus`); `m_canfd_bsp.sv:1203, 1553-1555` (`i_rx_frame_full_can`); `..\001_AsyncGrayFIFO\rtl\m_vlsit_afifo_wr.sv:112, 161-165` (overflow).
- Behaviour: FACT: completed frames are written into one asynchronous FIFO (one write, one read, order preserved). The write side sets `o_overflow` (registered) when a write is attempted while the FIFO is full; the CAN-domain pulse is gated with `i_cdc_ready_can` and carried to the BUS domain by the event synchronizer, where it sets `ovr`. The BSP also uses the full flag for the overload frame and the IDLE acceptance condition. The CAN-domain output `o_rx_overflow_can` is left open in the top; only the BUS copy is used. The RTL makes no throughput claim, as the HDS also does not. No potential bug found. Whether `ovr` is raised exactly once per dropped frame was not traced down to the CSR.
- Expected: frames in arrival order while capacity exists; a full FIFO drops the next completed frame and sets `ovr`; no sustained-throughput guarantee.
- Result: `pass`
- Related: none
- Reqs: REQ-PERF-001
- VN: Rx frame đi qua FIFO bất đồng bộ giữ thứ tự, khi đầy thì frame mới bị bỏ và cờ ovr được đặt, không có cam kết throughput nên khớp spec.

### RI-13 Tx start latency bound (REQ-PERF-002)

- Scope: HDS 13 PERF-003 (Goal), 10.12.2, 10.12.5, REQ-PERF-002, TEST-016, TEST-031.
- RTL: `m_canfd_txh.sv:600-1350` (IDLE priority list, key cache fill, select, payload fetch); `m_canfd_txh.sv:1372-1387` (SEND); `m_canfd_sync_hsk.sv`; `m_canfd_bsp.sv:573-587` (`w_tx_start`).
- Behaviour: FACT: in IDLE the priority is software reset, trigger expiry, cancel scan, uncached request scan (`00001?`) and only then candidate selection. Each uncached requested buffer takes IDLE + header word 0 request/wait + header word 1 request/wait (INFERENCE: about 5 to 6 BUS clocks plus the RAM wait states per buffer) before any selection. Payload words cost 2 clocks each (FETCH_REQ/WAIT), then SEND and the `m_canfd_sync_hsk` crossing. INFERENCE: for a single request the path is within the PERF-003 shape (scan, words, 3 CAN clocks); when N buffers are requested together (for example 32 after INIT) the first frame is offered only after about 6 x N clocks, which exceeds "33 BUS clocks". PERF-003 is a Goal with "No RAM wait state" and measured by simulation; no measured number was found in the HDS traceability. Not simulated.
- Expected: request set to SOF on an idle bus <= 33 BUS clocks scan + element words + 3 CAN clocks + wait for the bit boundary (PERF-003).
- Result: `not-assessable`
- Related: F-09
- Reqs: REQ-PERF-002
- VN: Độ trễ từ lúc đặt request đến SOF chưa thể kết luận bằng đọc code vì thời gian cache các buffer chưa cached phụ thuộc số buffer cùng request và không có số đo trong tài liệu.

### RI-14 DLC to length mapping, Rx storage and DATA_MAX handling

- Scope: HDS 10.7.2, 10.7.6; REQ-FUNC-001, REQ-FUNC-003, REQ-FUNC-017; Classic DLC 9-15, FD DLC table, DATA_MAX 8..64
- RTL: `m_canfd_bsp.sv:447-480` f_dlc_len; `m_canfd_bsp.sv:483-496` f_max_dlc; `m_canfd_bsp.sv:534-536` w_rx_len_calc / w_crc_len; `m_canfd_bsp.sv:1468-1477` DLC/DATA step of p_ff_frame_context; `m_canfd_bsp.sv:704-708` Tx payload bit select; `m_canfd_rxh.sv:382-383`
- Behaviour: FACT: f_dlc_len maps Classic (fd=0) DLC 0..7 to 0..7 and 8..15 to 8 bytes (`5'b0_1???`), FD (fd=1) DLC 9..15 to 12,16,20,24,32,48,64. The receive length is computed at the fourth DLC bit (`w_rx_len_calc`, bsp:534) from the wire bits and stored in reg_data_len (bsp:1470-1471) for every role, so a transmitter also continues with the length that is on the wire. A Classic remote frame (reg_rx_rtr & ~reg_frame_fd) forces length 0; the RRS bit of an FD frame is ignored. The data counter runs to the true length (up to 64 B = 512 bits, fits 10 bits), so CRC, stuff count and ACK are checked for the complete frame; the payload shift register is written only while `reg_field_idx < DATA_MAX*8` (bsp:1474), so only the first DATA_MAX bytes are kept (REQ-FUNC-017); rxh clamps the DLC-derived byte count again (rxh:382-383). CRC17 is selected for reg_data_len <= 16, CRC21 above, independent of DATA_MAX. Verilator `-Wall` of bsp+stuf+crc at DATA_MAX=8/FD_EN=0, 8/1, 12/1, 64/1 elaborates; the only width warning is the 9-bit index into the 64/96-bit Tx payload (bsp:707), harmless because the Tx length is clamped to DATA_MAX. No potential bug found in this item (the Tx DLC clamp is reviewed in RI-15).
- Expected: ISO 11898-1:2024 DLC mapping (REQ-FUNC-001, REQ-FUNC-003); REQ-FUNC-017: complete check of a longer frame, only DATA_MAX bytes stored.
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-001, REQ-FUNC-003, REQ-FUNC-017
- VN: Ánh xạ DLC sang độ dài đúng cho Classic và FD, frame dài hơn DATA_MAX vẫn được kiểm tra đầy đủ và chỉ lưu DATA_MAX byte đầu.

### RI-15 Tx DLC and length clamp (COM-13 at bsp:516-528)

- Scope: HDS 10.7.6, REQ-FUNC-001 (CC Tx DLC &lt;= 8), REQ-FUNC-017 (oversized Tx DLC)
- RTL: `m_canfd_bsp.sv:513-529` p_com_tx_len (four sequential assignments to w_tx_dlc_cfg / w_tx_len_raw); `m_canfd_bsp.sv:1385-1391`; `m_canfd_txh.sv:766-783`
- Behaviour: FACT: the block is an always_comb with blocking assignments, so the later statement wins; the intent is a priority chain: (1) FD flag set and FD length > DATA_MAX: code = f_max_dlc; (2) FD flag clear and length > 8: code = 8; (3) RTR: length 0; (4) RTR and FD flag: DLC code 0. The two clamps are mutually exclusive (they test header1[5] and its inverse), so the COM-13 warning is stylistic, not a priority bug. Behaviour when the Tx element has FDF=1 while the node cannot send FD (FD_EN=0 or cfd_ctrl.fdoe=0): reg_tx_fd is gated to 0 (bsp:1385), so the frame goes out as Classic; the clamp (2) is keyed to the raw flag header1[5]=1, so it is skipped and the element DLC code (9..15) is written to reg_tx_dlc (bsp:1389) and sent in the DLC field. The data length is later corrected to 8 bytes by the rx path at the fourth DLC bit (bsp:1470-1471), so the frame is valid on the bus (receivers read DLC 9-15 as 8 bytes) but it violates 'CC transmission shall use a DLC code no greater than 8'. txh clamps only when the element FDF bit is clear (txh:769). The oversized-FD-DLC case (DLC 15 with DATA_MAX=12) sends code 9 (f_max_dlc) and 12 bytes: correct.
- Expected: REQ-FUNC-001: CC transmission uses DLC <= 8; REQ-FUNC-017: oversized Tx DLC sends the largest DLC code that fits.
- Result: `issue`
- Related: PB-10
- Reqs: REQ-FUNC-001, REQ-FUNC-017
- VN: Khối clamp Tx DLC đúng thứ tự ưu tiên, nhưng frame có cờ FDF khi FD tắt vẫn gửi DLC 9-15 trong frame Classic.

### RI-16 FD disabled (FD_EN=0, fdoe=0) and FD enable gating

- Scope: HDS 10.7, REQ-FUNC-003; PARA_CANFD_FD_EN=0
- RTL: `m_canfd_bsp.sv:938-940` w_form_err FDF term; `m_canfd_bsp.sv:1460-1464`; `m_canfd_bsp.sv:1385-1388`; `m_canfd_bsp.sv:1060-1070`
- Behaviour: FACT: in state FDF a recessive sampled bit is a form error when `PARA_CANFD_FD_EN != 1` or `cfd_ctrl.fdoe=0`; w_err_detect sends the FSM to ERR_FLAG at once, so the frame is never stored (the store needs the EOF step with ~err). reg_frame_fd is loaded with `w_rx_bit & FD_EN & fdoe` which is constant 0 when FD_EN=0. A Tx element with FDF set is sent as a Classic frame (reg_tx_fd gated by FD_EN, fdoe and ~RTR). With FD_EN=1 and fdoe=1 the RES state follows (protocol exception, RI-26). INFERENCE: with FD_EN=0 the CRC17/CRC21, stuff-count and fixed-slot logic remain in the netlist at RTL level (no generate on FD_EN in bsp, stuf, crc); the tied-off enables make them removable by synthesis, but HDS 1065 says the logic is removed with FD_EN=0. No functional bug.
- Expected: REQ-FUNC-003: with FD_EN=0 never transmit an FD frame, detect a received FD frame as a form error, do not store it.
- Result: `pass`
- Related: F-15
- Reqs: REQ-FUNC-003
- VN: Khi FD_EN=0 hoặc fdoe=0 bit FDF recessive gây form error và frame không được lưu, Tx không bao giờ phát frame FD.

### RI-17 Arbitration, retransmission and single-shot

- Scope: HDS 10.7.5, 10.8; REQ-FUNC-004, REQ-FUNC-016
- RTL: `m_canfd_bsp.sv:860-869` w_arb_field / w_arb_bit / w_arb_loss; `m_canfd_bsp.sv:1502-1507`; `m_canfd_bsp.sv:1888-1901`; `m_canfd_bsp.sv:904-910` w_tx_bit_err; `m_canfd_txh.sv:941-944,1474-1539`
- Behaviour: FACT: arbitration loss = sample point & tx_role & the logical (non-stuff) bit was sent (reg_tx_adv) & field in {ID-A, RTR1, IDE, ID-B, RTR2, FDF} & sent recessive & wire dominant. FDF is included so an FD frame loses against a Classic frame with the same identifier (ISO 6.6.11.2, 6.6.17.5). On loss: tx_role -> 0, rx_store_en -> 1, the Tx buffer is released (reg_tx_buf_valid=0) and the held result is arb_lost (or cancel when DAR). A recessive stuff bit overwritten in arbitration is not exempt from w_tx_bit_err (tx_adv=0), so it is an error, as in ISO 6.6.21.2 a). The receive fields were reset at the SOF sample (bsp:1414-1437) and are filled from the wire bits, so the node continues as a normal receiver. TXH re-offers the retained frame (5'b10001: SEND), the BSP accepts it in INTERM/SUSP/IDLE (bsp:564-568). Single-shot: a transmission error gives result_err; `w_tx_retry_limit_hit` includes i_cfd_ctrl_dar so TXH reports fail_set and does not retry; arbitration loss under DAR is reported as a cancellation (cdone + cancel interrupt), not as failed (see F-19). No potential bug found.
- Expected: REQ-FUNC-004 non-destructive bitwise arbitration and retransmission unless single-shot; REQ-FUNC-016 no repeat after loss or error, reported failed.
- Result: `pass`
- Related: F-19
- Reqs: REQ-FUNC-004, REQ-FUNC-016
- VN: Mất arbitration chuyển node thành receiver và frame được gửi lại khi bus idle; chế độ single-shot không retry và báo kết quả lỗi hoặc cancel.

### RI-18 Dynamic stuffing, destuffing and stuff error

- Scope: HDS 10.7.3; REQ-FUNC-005
- RTL: `m_canfd_stuf.sv:78-128`, `m_canfd_stuf.sv:131-215`; `m_canfd_bsp.sv:618-670` p_com_field_ctrl; `m_canfd_bsp.sv:2085-2112`
- Behaviour: FACT: the stuffer has independent TX and RX run counters. TX: at each tx_point, if the dynamic enable is on and the run counter is 5 and a previous bit exists, the complement of the last wire bit is sent as a stuff bit (o_tx_dyn_stuff, no field advance) and the run restarts at 1 (the stuff bit is the first bit of the next run). RX: with run == 5 the sampled bit must differ from the previous bit (otherwise o_rx_stuff_err, the sixth equal bit) and is then removed (o_rx_dyn_stuff, no valid destuffed bit). The BSP enables dynamic stuffing in SOF..DATA for ISO FD and SOF..CRC_DEL for Classic and non-ISO FD (the CRC_DEL state is included so the stuff bit that follows five equal CRC bits is handled, ISO 6.6.13.2, bsp:651-656). The sample-point step (w_frame_step) uses the tx path (reg_tx_adv | reg_tx_fixed) for the transmitter and the rx path for receivers, so stuff bits never advance a field. After the last ISO FD data bit no dynamic stuff slot exists; the fixed stuff bit follows (consistent with the HDS mutant 'trailing dynamic stuff bit in FD'). The stuffer is cleared between frames by w_frame_gap, except in a SOF-sample cycle, and the SOF bit enters the run via `i_dyn_stuf_en | w_rx_sof_start`. No potential bug found.
- Expected: REQ-FUNC-005: CC SOF..CRC sequence, FD SOF..data field; receivers destuff and detect violations.
- Result: `pass`
- Related: F-14
- Reqs: REQ-FUNC-005
- VN: Stuffing động đúng vùng cho Classic, non-ISO và ISO FD, lỗi stuff được phát hiện ở bit thứ sáu bằng nhau.

### RI-19 CRC15/17/21 polynomials, init and covered bit stream (ISO)

- Scope: HDS 10.7.4; REQ-FUNC-006, REQ-FUNC-009 (ISO part)
- RTL: `m_canfd_crc.sv:14-19`, `m_canfd_crc.sv:48-76`; `m_canfd_bsp.sv:535-537,876-888,1479,1484-1491`; `m_canfd_bsp.sv:2077-2082,2113-2124`
- Behaviour: FACT: polynomials are 0xC599, 0x3685B, 0x302899 including the top term and are truncated by the width casts to 0x4599 / 0x1685B / 0x102899 for the shift (correct Galois form). Init: CRC15 0, CRC17 0x10000, CRC21 0x100000 (MSB only). The CRC unit is initialised by w_tx_start, w_rx_sof_pre and w_frame_gap, never inside a frame. The input is the receive path for both roles (bus bit; reg_tx_bit_sent in loopback/TDC): Classic updates only for valid destuffed bits (cc_valid) in SOF..DATA; FD (any FD frame) updates for valid bits and dynamic stuff bits (fd_valid, `i_crc_bit = wire`) in SOF..DATA and, for ISO FD, also SBC; fixed slots are neither valid nor dynamic, so fixed stuff bits never enter the CRC. The transmitter sends w_crc15/17/21[len-1-idx] from the frozen register (CRC state not protected). The receiver shifts the CRC sequence in (20-bit shift register + new bit = 21 bits) and compares at the last CRC bit (w_crc_rx_mismatch) against the CRC of the right length (CRC17 for data <= 16 B). A mismatch sets reg_crc_bad (no ACK; flag after the ACK delimiter for Classic, three bits after the CRC delimiter for FD, RI-24). For DATA_MAX < 64 the length used is the true received length. No potential bug found for ISO.
- Expected: REQ-FUNC-006 (polynomials, selection, stream) and REQ-FUNC-009 (inits).
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-006, REQ-FUNC-009
- VN: CRC15/17/21 dùng đúng đa thức, giá trị khởi tạo ISO và đúng luồng bit (có stuff động và SBC, không có fixed stuff).

### RI-20 NISO selection and non-ISO frame profile

- Scope: HDS 1.x FEAT-003, 10.7.4, SYS-N (3937-3939); REQ-FUNC-010, REQ-FUNC-009 (non-ISO part)
- RTL: `m_canfd_bsp.sv:1388,1422,1463`; `m_canfd_bsp.sv:632-665`; `m_canfd_bsp.sv:1146-1148`; `m_canfd_crc.sv:59-67`; `m_canfd_wprot.sv:46,197`; `csr/m_vlsit_csr_canfd.sv:2604`
- Behaviour: FACT: niso reaches the BSP as a snapshot bit and is gated with PARA_CANFD_NISO_EN (so with the option off only ISO FD exists); it is latched into reg_tx_niso at Tx accept, into reg_frame_niso at SOF (Rx) and again at the FDF step. The bit lies inside the INIT&CCE protected mask (wprot:46, window wprot:197). For a non-ISO FD frame (reg_frame_fd & reg_frame_niso): dynamic stuffing runs through the CRC sequence and the CRC delimiter (Classic-like), no FIX_PRE/SBC/FIX states are entered (the FSM goes DATA -> CRC), w_fixed_slot is 0, the stuff counter is not checked. The CRC unit has no niso input: CRC17/CRC21 start at 0x10000/0x100000 and include dynamic stuff bits for non-ISO frames exactly as for ISO. INFERENCE: HDS FEAT-003 (line 96) says the two formats differ in two rules, the CRC start value and the fixed stuff bit count, and SYS-N (line 3939) expects 'CRC initial value 0' for non-ISO; the RTL implements only the second difference, so a non-ISO node would produce a CRC that differs from the model in the HDS and from a Bosch non-ISO node (REF-002 not available; HDS marks the init as source-limited).
- Expected: REQ-FUNC-010: control bit selects ISO or non-ISO FD, changeable only in INIT+CCE; HDS FEAT-003 and SYS-N: non-ISO has CRC start value 0 and no fixed stuff bits / stuff count.
- Result: `issue`
- Related: F-12
- Reqs: REQ-FUNC-010, REQ-FUNC-009
- VN: Bit niso được bảo vệ bằng INIT+CCE và đổi quy tắc stuffing, nhưng giá trị khởi tạo CRC của non-ISO vẫn là giá trị ISO nên khác mô tả trong HDS.

### RI-21 ISO FD fixed stuff bits and stuff count

- Scope: HDS 10.7.3; REQ-FUNC-007, REQ-FUNC-008
- RTL: `m_canfd_bsp.sv:1100-1154` FIX_PRE/SBC/FIX/CRC transitions; `m_canfd_bsp.sv:1574-1643` field/sequence counters; `m_canfd_stuf.sv:72-97,109-112,125-127`
- Behaviour: FACT: after the data field (or the DLC when the length is 0) the FSM goes to FIX_PRE (one fixed slot), then SBC (4 bits), FIX after every group of four SBC/CRC bits while `reg_fd_seq_count + 1 < reg_fd_seq_total` (total = 4 + 17 or 21, loaded at SOF from the Tx length and at the fourth DLC bit from the received length), then CRC bits. This gives fixed stuff bits before the SBC and before each group of four bits: 1 + 1 + 4 = 6 with CRC17 (17 = 4*4 + 1) and 1 + 1 + 5 = 7 with CRC21; no fixed bit after the last CRC bit. A fixed slot sends/expects the complement of the previous wire bit (stuf:96, 111); a receiver violation raises o_rx_fixed_err, which w_form_err turns into a form error (ISO 6.6.13.3.1) and the field step still advances (w_fixed_slot in w_rx_field_step) without producing a data bit; the run counter is cleared in fixed slots. The SBC code = {Gray(count mod 8), XOR of the Gray bits}; reflected Gray 0..7 = 000,001,011,010,110,111,101,100; the count is the number of dynamic stuff bits from SOF to the end of the data field (TX counter increments on o_tx_dyn_stuff, RX on o_rx_dyn_stuff, both only with i_iso_fd). The receiver compares at the fourth SBC bit (w_sbc_last) and a mismatch sets reg_crc_bad and the CRC-error event (FD CRC error, flag after CRC_WAIT). No potential bug found.
- Expected: REQ-FUNC-007 fixed stuff positions/polarity/count (6 or 7), violation detected, not in CRC; REQ-FUNC-008 stuff-count Gray + parity mod 8, mismatch = FD CRC error.
- Result: `pass`
- Related: F-14
- Reqs: REQ-FUNC-007, REQ-FUNC-008
- VN: Fixed stuff bit (6 hoặc 7) và trường stuff count Gray cộng parity được sinh và kiểm tra đúng, sai lệch báo FD CRC error.

### RI-22 Bit-rate switching points and ESI

- Scope: HDS 10.6.6, 10.7; REQ-FUNC-011, REQ-FUNC-012
- RTL: `m_canfd_bsp.sv:783-787,948`; `m_canfd_btl.sv:239-253,408-421,437-442`; `m_canfd_bsp.sv:697-698,1466-1467,1542`
- Behaviour: FACT: BSP raises o_rate_data_candidate in state BRS and o_rate_nom_candidate in state CRC_DEL; the BTL, at the sample point of that bit, switches to the data phase when the sampled BRS bit is recessive (independent of cfd_ctrl.brse, correct for a receiver) and back to nominal at the CRC-delimiter sample; the fixed-stuff and SBC/CRC states are in between, so ISO FD data timing runs BRS-sample .. CRC-delimiter-sample. An error detected in the data phase pulses o_rate_err_nom and the BTL returns to nominal for the rest of that bit (ISO 6.6.21.3.1). The ESI bit is sent as `i_err_passive | reg_tx_esi` (bsp:698), i.e. recessive when the node is error passive OR the Tx element has ESI=1; the stored Tx-loopback copy uses the same value. The REQ and four places in the HDS (REQ-FUNC-012, 1135, 1955, 2109) state that ESI is sent only by an error-passive node; the element-ESI term was added by F-7 (designer decision per ISO, bug report P10) and the HDS text was not updated. INFERENCE: for non-ISO FD with BRS, a dynamic stuff bit after the CRC sequence is sampled while the state is already CRC_DEL, so o_rate_nom_candidate is true on the stuff bit and nominal timing would start one bit early; non-ISO timing is source-limited.
- Expected: REQ-FUNC-011 data timing from BRS sample point to first CRC-delimiter sample point, nominal on error; REQ-FUNC-012 ESI = error state at the start of transmission.
- Result: `issue`
- Related: F-13, F-18
- Reqs: REQ-FUNC-011, REQ-FUNC-012
- VN: Điểm chuyển tốc độ BRS và CRC delimiter đúng cho ISO FD, nhưng bit ESI gửi thêm giá trị ESI của Tx element nên HDS cần cập nhật.

### RI-23 ACK slot, ISO FD ACK tolerances and loopback

- Scope: HDS 10.8; REQ-FUNC-013, REQ-FUNC-019
- RTL: `m_canfd_bsp.sv:548-550,730-733,895-910,924-941,1169-1183,1494-1500`; `m_canfd_bsp.sv:993-997,1537-1549,1980-1988`
- Behaviour: FACT: a receiver drives the ACK slot dominant only when it is not the transmitter, the frame is good (CRC and SBC ok, no earlier error) and neither `mon` nor i_pwr_silent holds (bsp:730-733; restricted operation keeps this bit, bsp:741). The transmitter's ACK error is a recessive ACK slot (w_ack_err) except for the ISO FD tolerance: the first recessive bit in the ACK-slot position is accepted once as a second CRC delimiter (w_crc_del2 keeps the state in ACK, sets reg_crc_del2_seen); a second recessive bit, or none dominant, is an ACK error. A dominant ACK-delimiter position is accepted (no form error, no bit error) once reg_ack_dom_seen is set, only for ISO FD (w_ack_tol_en); a third dominant bit (first EOF bit) is a form error. In loopback (lbk_int or lbk_ext) the receive-side wire bit is forced dominant in state ACK for the transmitter (bsp:548-549) while o_can_tx is unchanged, so no ACK error and reg_ack_seen is set. In lbk_int all other bits are read back from reg_tx_bit_sent. At the EOF step the own frame is stored only when tx_role & lbk (w_rx_store_end), with ID/DLC/payload/timestamp from the Tx registers; without loopback rx_store_en=0 for a transmitted frame so it is not stored. No potential bug found.
- Expected: REQ-FUNC-013 ACK, error and ISO FD tolerances (REF-007 6.6.11.5, 6.6.11.6); REQ-FUNC-019 own frames stored only in loopback, no ACK error in loopback.
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-013, REQ-FUNC-019
- VN: ACK, dung sai ACK 2 bit của ISO FD và chế độ loopback hoạt động đúng, frame tự gửi chỉ được lưu khi loopback.

### RI-24 Error frame, overload frame, delimiters and intermission (COM-13 at bsp:1237-1247, 1394-1453, 1650-1706)

- Scope: HDS 10.8, 10.7.5; REQ-FUNC-014, REQ-FUNC-018, REQ-FUNC-001 (third intermission bit)
- RTL: `m_canfd_bsp.sv:913-916,924-941,979-986`; `m_canfd_bsp.sv:1184-1230` EOF/INTERM/SUSP/ERR_FLAG/ERR_DEL; `m_canfd_bsp.sv:1561-1706` counters; `m_canfd_bsp.sv:1515-1525`; `m_canfd_bsp.sv:1551-1556`
- Behaviour: FACT: error flag = 6 samples counted in ERR_FLAG; an error-passive flag counts six equal bus bits (reg_flag_prev); the overload flag is always 6 dominant bits. ERR_DEL: reg_err_del_count counts consecutive recessive samples (0 on a dominant sample), done at the eighth (count==7 and recessive); a dominant sample at count 1..6 is a form error (w_del_form_err) that restarts ERR_FLAG and zeroes the count; a dominant sample at count 7 starts an overload frame from ERR_DEL; EOF bit 7 dominant (receiver) goes to OVL after the frame is stored; INTERM bit 1 or 2 dominant goes to OVL; ovl_en & rx fifo full & first intermission bit & reg_ovl_req_count&lt;2 requests an LLC overload. All start the flag at the next tx_point (one bit later). The COM-13 places in p_com_fsm_bsp are intended priority overrides (w_err_detect -> ERR_FLAG, INIT -> INTEG, restricted -> INTEG, in that order) and are correct. POTENTIAL BUGS: (1) reg_err_del_count is cleared only at a frame start, on w_err_detect and on a dominant ERR_DEL sample (bsp:1582,1590,1688,1702); after ERR_DEL completes it stays 7, and the flag-done arm (bsp:1691-1693) does not clear it. A later OVL entered from INTERM (or from a second overload) therefore enters ERR_DEL with count 7: the first recessive sample ends the delimiter (w_err_del_done) and a first dominant sample starts one more overload (bsp:1228). (2) reg_interm_count is cleared only at a frame start and by its own wrap (bsp:1580,1651-1654); when INTERM exits to OVL at the sample of bit 1 or 2 the counter has already been incremented in that cycle, so the next INTERM starts at 1 or 2 and lasts 2 or 1 bits, hard sync is enabled in its first bit (bsp:778) and a second LLC overload (needs count 0) cannot happen. (3) reg_err_passive is set only for ERR_FLAG starts (bsp:1516-1521), so in an overload frame w_flag_bit_err (bsp:913) uses a stale value and is blocked if the previous flag was passive.
- Expected: REF-007 6.6.6, 6.6.7, 6.6.15, 6.6.21 as written in REQ-FUNC-014 and REQ-FUNC-018: 8-recessive error and overload delimiters, 3-bit intermission after every error/overload frame, bit error on a dominant-flag bit read recessive.
- Result: `issue`
- Related: PB-04, PB-05, PB-08, F-17
- Reqs: REQ-FUNC-014, REQ-FUNC-018, REQ-FUNC-001
- VN: Cờ lỗi, delimiter và overload có đủ, nhưng bộ đếm reg_err_del_count và reg_interm_count không được xóa nên overload sinh ra từ intermission có delimiter 1 bit và intermission ngắn.

### RI-25 Intermission, third-bit SOF, idle SOF and arbitration join (REQ-FUNC-022)

- Scope: HDS 10.7, TBD-076, DEC-173; REQ-FUNC-001, REQ-FUNC-022
- RTL: `m_canfd_bsp.sv:564-571,582-615`; `m_canfd_bsp.sv:1014-1023,1197-1220`; `m_canfd_bsp.sv:1414-1451`; `m_canfd_bsp.sv:1749-1764`; `m_canfd_stuf.sv:137-143`
- Behaviour: FACT: w_rx_sof_start = sample & dominant & (IDLE with idle_count >= 11 | INTERM bit 3 (interm_count==2) | SUSP). The third intermission bit is accepted as SOF (REQ-FUNC-001 ok) and SOF in SUSP too. The join (w_tx_join) takes the SOF sample of another node as the own SOF in IDLE or INTERM when a record is held, permission is on, not TT reference, not rest/mon/init/bus-off, and not (error passive & tx_role): the receive-clear block runs first, then tx_role=1, rx_store_en=0, frame fields from the Tx regs (bsp:1441-1451); the stuffer is seeded with run=1 / last=dominant, the CRC takes the SOF through w_rx_protected (bsp:668-669) because w_frame_gap excludes the SOF cycle. The Tx record is accepted in INTERM/SUSP/IDLE/INTEG. POTENTIAL BUGS: (1) reg_idle_count counts consecutive recessive samples and restarts at every dominant sample, including the dominant ACK delimiter position that ISO FD allows (bsp:1757-1758). After such a frame the count is 0 after the dominant ACK-delimiter sample, 7 after the EOF bits and 10 after the three intermission bits, i.e. 10 &lt; 11 in the first IDLE bit, so a SOF in the first IDLE bit is not recognised (w_rx_sof_start false, also no join); w_tx_start needs only >= 3, so a transmitter is not affected. (2) `~(i_err_passive & reg_tx_role)` is applied also in IDLE; tx_role stays 1 after a successful own frame, so an error-passive node that already finished its suspend time cannot join in IDLE either, although ISO 6.6.7.4 restricts only the suspend time (INFERENCE from the REQ-FUNC-022 text).
- Expected: REQ-FUNC-001: receiver accepts SOF in the third intermission bit; REQ-FUNC-022: join in the first bit after intermission and at the third intermission bit unless error-passive transmitter (suspend), SOF counts in stuffing and CRC.
- Result: `issue`
- Related: PB-06, PB-09
- Reqs: REQ-FUNC-001, REQ-FUNC-022
- VN: SOF ở bit intermission thứ ba và cơ chế join đúng, nhưng SOF ở bit idle đầu bị bỏ qua khi idle_count chỉ đạt 10 sau ACK delimiter dominant của FD.

### RI-26 Protocol exception (recessive res bit)

- Scope: HDS 10.7, REQ-FUNC-015, pxd
- RTL: `m_canfd_bsp.sv:893-894,936-937,942`; `m_canfd_bsp.sv:1078-1085`; `m_canfd_bsp.sv:1775-1776`; `m_canfd_bsp.sv:803`
- Behaviour: FACT: w_pxe_event = sample & state RES & ~tx_role & valid bit & recessive & ~pxd. It masks w_err_detect (bsp:942), so there is no error event, no error code and no counter event (only reg_evt_pxe), and the FSM leaves RES for INTEG (casez 3'b1??). reg_idle_count is cleared by w_pxe_event so INTEG needs 11 new consecutive recessive sampled bits (INTEG -> IDLE at the 11th sample, bsp:1004-1012); in INTEG the pin is recessive (default branch of p_com_tx_bit), hard synchronization is enabled (o_hard_sync_en), and reg_rx_res is kept for cfd_sts.rbrs/pxe until the next SOF. With pxd=1 the same bit is a form error (bsp:936-937). A transmitter that reads recessive for its own dominant res bit has a bit error (the term is `~reg_tx_role`). No potential bug found.
- Expected: REQ-FUNC-015: pxd=0 protocol exception without counter change, hard sync on, recessive bits, 11-recessive re-integration; pxd=1 form error.
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-015
- VN: Protocol exception khi res recessive và pxd=0 đưa node vào INTEG mà không đổi bộ đếm lỗi, pxd=1 báo form error.

### RI-27 Restricted operation

- Scope: HDS 10.8, REQ-FUNC-020
- RTL: `m_canfd_bsp.sv:582-588,595-603`; `m_canfd_bsp.sv:738-742`; `m_canfd_bsp.sv:1243-1248`; `m_canfd_bsp.sv:1768-1769`; `m_canfd_bsp.sv:803`; `m_canfd_eml.sv:167-169`
- Behaviour: FACT: with rest=1 neither w_tx_start nor w_tx_join can fire; w_tx_logic_bit is forced recessive for every state except ACK, so only a valid-frame ACK is driven (bus monitoring `mon` forces recessive everywhere, including ACK). The FSM override w_rest_exc sends any next state of ERR_FLAG or OVL (from any cause: stuff/form/CRC/ACK/bit errors, reactive and LLC overload, ERR_DEL last bit) to INTEG, so no dominant flag is ever driven; reg_rest_pxe is set (cfd_sts.pxe) and cleared at the next SOF; the error is still recorded (w_err_first writes reg_err_code/err_start, event pulses unchanged); reg_idle_count is cleared so 11 recessive samples are needed. EML freezes TEC and REC when rest=1 (eml:167-169), covering also successful receptions. The frame is received and stored like a normal node. No potential bug found; the TT reference-message part is outside this module.
- Expected: REQ-FUNC-020 as written.
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-020
- VN: Chế độ restricted chỉ phát bit ACK, mọi lỗi và overload được chuyển thành protocol exception và vào lại INTEG sau 11 bit recessive.

### RI-28 Remote frames and PARA_CANFD_RTR_EN

- Scope: HDS 10.7.2, 10.11 pre-check (HDS 2014); REQ-FUNC-002
- RTL: `m_canfd_bsp.sv:534,686,692,1384-1386,1456,1459,993-994,1980-1983`; `m_canfd_rxh.sv:640`; `m_canfd_txh.sv:773-775`; `m_canfd_eml.sv:141`
- Behaviour: FACT: Tx: reg_tx_rtr = element bit 29, sent in RTR1 (base) or RTR2 (extended), the data length is 0 and the DLC is kept (FD flag + RTR gives DLC 0, FD off); nothing in bsp (or txh, which only zeroes the payload length) tests PARA_CANFD_RTR_EN, so with RTR_EN=0 an element with RTR=1 is transmitted as a remote frame. Rx: RTR is captured at RTR1/RTR2; the length is 0; the remote frame is acknowledged (ACK rule independent of RTR_EN). When RTR_EN != 1, w_rx_end_good (bsp:993-994) is false for a Classic remote frame, so nothing is delivered to rxh and no reg_evt_rx_success pulse is produced (bsp:1980-1983), and the EML only decrements REC on i_evt_rx_success (eml:141). With RTR_EN=1 the frame goes to rxh which applies rrfs/rrfe. FD frames never carry RTR (reg_tx_fd needs ~RTR; rx reg_rx_frame_rtr masks FD).
- Expected: REQ-FUNC-002: RTR_EN=0 -> a received remote frame is acknowledged, not stored; no remote frame is transmitted.
- Result: `issue`
- Related: F-11, PB-07
- Reqs: REQ-FUNC-002
- VN: Thiếu cơ chế chặn phát remote frame khi PARA_CANFD_RTR_EN=0 và remote frame nhận được không giảm REC vì không có sự kiện rx_success.

### RI-29 Transmit pause (cfd_ctrl.tx_pause)

- Scope: HDS 10.8, DEC-171; REQ-FUNC-021
- RTL: `m_canfd_txpause.sv:33-50`; `m_canfd_top.sv:1436,1465-1471`; `m_canfd_bsp.sv:582-588,595-603`
- Behaviour: FACT: reg_pause_count loads 5 on i_evt_tx_success (the pulse of an own successful frame) when i_tx_pause=1 and counts down at every bit sample (3 intermission bits + 2 pause bits); it is cleared when tx_pause=0; o_pause_ok = (count==0) is ANDed into the BSP permission, which gates only w_tx_start and w_tx_join (a frame in progress, a received frame, a failed transmission never load the counter). So the first SOF is allowed at the transmit point after the second idle bit. INFERENCE: a trigger-tagged TT frame accepted while the pause runs expires at once (w_tx_trigger_expire_pending uses i_tx_permit, bsp:578-581) and is reported as a missed trigger; this is a TT-group question. No potential bug found.
- Expected: REQ-FUNC-021: two extra bit times after the end of the intermission, only after an own successful frame, only the start permission is withheld.
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-021
- VN: Tx pause nạp bộ đếm 5 bit sau frame tự gửi thành công và chỉ chặn quyền bắt đầu SOF mới, không ảnh hưởng frame đang chạy.

### RI-30 Acceptance filter element (m_canfd_flt)

- Scope: HDS 10.11.2 (filter element types); REQ-FUNC-002 (remote frame filtering path), REQ-FUNC-001 (11/29-bit identifiers)
- RTL: `m_canfd_flt.sv:35-64`
- Behaviour: FACT: one element per instance; match = (i_xtd == elem_xtd) & elem_en & type: 0 range [id1,id2], 1 dual id, 2 classic mask ((id & id2) == (id1 & id2)), 3 disabled (no match). Standard identifiers compare bits [28:18] only. An inverted range (id1 > id2) never matches. The `default` branch assigns 1'bx but is unreachable (all four codes of a 2-bit selector are listed). Combinational, no state, no priority issue. The Rx identifier arrives left-aligned from the BSP (reg_rx_id[28:18] for base frames; the lower bits are zeroed at SOF). No potential bug found; the surrounding filter sequencing is in m_canfd_rxh (another group).
- Expected: HDS 10.11.2 element semantics.
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-001
- VN: Phần tử lọc range, dual-id và mask so sánh đúng 11 hoặc 29 bit, không có trạng thái hay lỗi ưu tiên.

### RI-31 Parameter extremes (FD_EN=0, DATA_MAX 8..64, NISO_EN, RTR_EN) and COM-13 summary

- Scope: HDS section 8, rule check COM-13 for m_canfd_bsp.sv; REQ-FUNC-003, REQ-FUNC-017
- RTL: `m_canfd_bsp.sv:21-53,42-44,513-529,636-668,740-742,1237-1248,1366-1558,1650-1706`
- Behaviour: FACT: Verilator `--lint-only -Wall -Wno-fatal` on bsp+stuf+crc+e2e_sig (run by this reviewer at DATA_MAX=8/FD_EN=0, 8/1, 12/1, 64/1; the log was read on screen, not stored) gives no error; the warnings are unused bits of the bundle and the 9-bit index into the Tx payload at DATA_MAX < 64 (bsp:707) that cannot be reached because Tx length <= DATA_MAX. LPARA_CANFD_FRAME_W = 32*(4+DATA_MAX/4) keeps the payload at bit 128 for every legal DATA_MAX (all multiples of 4). COM-13 occurrences were read: p_com_tx_len (priority intended, RI-15), p_com_field_ctrl w_rx_protected override at the SOF sample (intended), p_com_tx_bit final override (intended), p_com_fsm_bsp overrides at 1237-1248 (intended order err < INIT < restricted), and p_ff_frame_context: w_tx_accept / w_tx_start / w_rx_sof_start / w_tx_join / w_arb_loss / w_err_detect blocks overwrite each other in program order; accept and start cannot coincide (accept needs ~reg_tx_buf_valid, start needs it), w_rx_sof_start then w_tx_join is the deliberate order, w_tx_start and w_rx_sof_start cannot be in the same cycle because tx_point and sample are different BTL strobes (INFERENCE from the BTL structure, btl:405-433). The only real priority-type defects are the missing clears in the counters (RI-24), not conflicting assignments. With NISO_EN=0 every niso use is gated; with RTR_EN=0 see RI-28.
- Expected: HDS section 8 parameter ranges legal and functional.
- Result: `pass`
- Related: none
- Reqs: REQ-FUNC-003, REQ-FUNC-017
- VN: Các tham số FD_EN, DATA_MAX, NISO_EN elaboration sạch và các vị trí COM-13 trong bsp đều là ghi đè ưu tiên có chủ ý.

### RI-32 Fault-confinement counter arithmetic (TEC, REC, thresholds, saturation)

- Scope: HDS 10.8.3 rules 1-12, REQ-ERR-002, REQ-ERR-006; module `m_canfd_eml`
- RTL: `m_canfd_eml.sv:95-147` p_com_cnt_nxt; `m_canfd_eml.sv:149-152` w_tx_err_event/w_rx_err_event; `m_canfd_eml.sv:160-174` p_ff_cnt; `m_canfd_eml.sv:215-234` state decode; instance `m_canfd_top.sv:1618-1653`
- Behaviour: Reset clears TEC (9 bit) and REC (8 bit). Each clock the combinational block applies the event pulses in the HDS table order to a local copy: rx_err +1 (only while REC&lt;255), rx_dom_after_flag/rx_bit_err_flag/rx_dom_seq8 +8 (REC>247 saturates at 255), tx_err_count/tx_bit_err_flag/tx_dom_seq8 +8 each (TEC>=249 saturates at 256, so TEC never exceeds 256 and cannot wrap), then success: tx_success -1 unless TEC=0, rx_success sets REC>127 to 127, 1..127 decrements, 0 stays. A success is suppressed in the same clock as an error event of the same role. Two events in one clock add both (e.g. +16), which is the "table order" the HDS describes. Restricted operation (i_cfd_ctrl_rest) freezes both registers; bus-off recovery completion clears both and has priority over the freeze. Warning = TEC>=96 or REC>=96, passive = TEC>=128 or REC>=128, bus-off = TEC>=256 (combinational from the registers), so error-active returns when both are <=127 (rule 11). The passive flag decision is taken by the BSP from the registers before the update, so the error that causes the entry still gets an active flag (rule 9, `m_canfd_bsp.sv:1521`). No arithmetic bug found; event generation is reviewed in RI-33.
- Expected: HDS 10.8.3 rules 1-12 and REQ-ERR-006 (TEC saturates at 256, REC at 255, REC above 127 set to 127).
- Result: `pass`
- Related: F-20, F-21
- Reqs: REQ-ERR-002, REQ-ERR-006
- VN: Phần số học của bộ đếm TEC/REC, ngưỡng 96/128/256 và saturation trong `m_canfd_eml` khớp HDS, không thấy lỗi.

### RI-33 Generation of the fault-confinement events (rules 1-6, exceptions 1 and 2)

- Scope: HDS 10.8.1-10.8.3, REQ-ERR-006, REQ-ERR-007; module `m_canfd_bsp`
- RTL: `m_canfd_bsp.sv:904-957` w_tx_bit_err, w_flag_bit_err, w_tx_exception2, w_del_form_err, w_err_detect; `m_canfd_bsp.sv:1902-1951` error events and passive-ACK pending; `m_canfd_bsp.sv:2008-2024` dominant-after-flag and dominant-sequence-of-8; FSM `m_canfd_bsp.sv:1221-1230`; flag counters `m_canfd_bsp.sv:1662-1706`
- Behaviour: A detected error (stuff, form, ACK, bit, TDC) pulses reg_evt_rx_err for a non-transmitter and reg_evt_tx_err_count for the transmitter, once per error (w_err_first) or per delimiter form error. Exception 2 is `w_tx_exception2` (transmitter, stuff error in the arbitration field, recessive stuff bit sent and read dominant) and suppresses the TEC event only. Exception 1 (error-passive transmitter, ACK error) defers the TEC event until the passive flag is complete and defers it again only if no dominant bit was read during the flag (`reg_tx_passive_ack_pending/dom_seen`). Bit errors inside an active error or overload flag are `w_flag_bit_err` (recessive read during ERR_FLAG/OVL, not for a passive flag) and give tx/rx_bit_err_flag (+8). The first dominant sample of the delimiter gives rx_dom_after_flag (+8, receiver only) and each 8th consecutive dominant sample in ERR_DEL gives rx/tx_dom_seq8. Findings: the dominant-after-flag rule also fires after an overload flag (PB-14); `w_flag_bit_err` uses the stale `reg_err_passive` in the overload state (PB-15); the passive-ACK pending bit is not cleared when the flag state is left by INIT (PB-16); in the silent states (sleep, wake-up pending, restart) the suppressed active flag reads back recessive and each of its six bits counts +8 REC (PB-21). Mirror of the counters under SAF_CNT_EN ignores restricted operation (PB-12, RI-37).
- Expected: ISO 11898-1 8.1.4 as reproduced in HDS 10.8.3: rule 2 names the error flag only; rule 4/5 bit error while sending an active error or overload flag; exceptions 1 and 2.
- Result: `issue`
- Related: PB-14, PB-15, PB-16, PB-21, F-21
- Reqs: REQ-ERR-006, REQ-ERR-007, REQ-ERR-001
- VN: Sinh sự kiện lỗi trong `m_canfd_bsp` đúng cho exception 1/2 nhưng có các sai lệch ở overload flag, cờ pending bị treo và đếm REC khi node đang silent.

### RI-34 Error detection and error-flag timing (CRC, stuff count, form, ACK, bit)

- Scope: HDS 10.8.1, 10.8.2, REQ-ERR-001, REQ-ERR-007
- RTL: `m_canfd_bsp.sv:889-957` detection terms; `m_canfd_bsp.sv:1155-1183` CRC_DEL / CRC_WAIT / ACK / ACK_DEL transitions; `m_canfd_bsp.sv:1237-1248` error override and restricted-operation exception; `m_canfd_bsp.sv:673-743` Tx bit select; `m_canfd_bsp.sv:1484-1491` crc_bad
- Behaviour: Every error is evaluated at the sample point; w_err_detect forces the next state to ERR_FLAG, whose first driven bit is the next transmit point, so stuff, form, ACK and bit errors start the flag at the following bit. A receiver CRC mismatch (or ISO stuff-count mismatch via w_rx_sbc_err) sets reg_crc_bad and suppresses the ACK (`w_tx_logic_bit` in ACK needs !crc_bad). A Classic frame goes ACK_DEL -> ERR_FLAG (flag in the first EOF bit); an FD frame goes CRC_DEL -> CRC_WAIT, counts three samples (ACK slot, ACK delimiter, EOF1; no form check in CRC_WAIT, so dominant bits are ignored) and starts the flag in the next bit. The error flag type (active/passive) is captured when the flag starts. The bit-monitor exceptions match REQ-ERR-007 (recessive arbitration bit that is not a stuff bit, ACK slot, FD ACK delimiter after a dominant ACK slot with tolerance, passive flag). Non-ISO FD frames use the same 3-bit CRC rule (F-29). The CRC error itself is not captured as a first error (PB-11). Dominant stuck-in-INIT not relevant here.
- Expected: REQ-ERR-001 (CC: flag at first EOF bit; ISO FD: flag after three bit times after the CRC delimiter, dominant bits ignored); WF-071.
- Result: `pass`
- Related: PB-11, F-29, F-21
- Reqs: REQ-ERR-001, REQ-ERR-007
- VN: Phát hiện lỗi và thời điểm bắt đầu error flag (CC tại bit EOF đầu, ISO FD sau 3 bit-time) khớp spec; riêng việc ghi nhận CRC error vào LEC bị lỗi (xem RI-35).

### RI-35 Last error code and protocol-error interrupt capture (LEC, DLEC)

- Scope: REQ-ERR-004, HDS 10.8.4, interrupt table row "Protocol error: arbitration phase, data phase"
- RTL: `m_canfd_bsp.sv:1902-1913` code capture; `m_canfd_bsp.sv:942-945` w_err_detect/w_err_first; `m_canfd_bsp.sv:951-954` w_crc_flag_start; `m_canfd_bsp.sv:1956-1957`; `m_canfd_bsp.sv:2028-2033`; `m_canfd_eml.sv:205-211`; `m_canfd_top.sv:1586-1587`
- Behaviour: reg_err_start, reg_err_phase_data and reg_err_code are written only under `w_err_first || w_del_form_err`. The casez maps stuff 001, form 010, ACK 011, bit 100/101 and the default 110. w_err_detect is built from stuff, form, ACK, tx-bit and TDC errors only, so one of the four selector terms is always true and the default (110, the CRC code of the M_CAN encoding) can never be taken. A receiver CRC error does not go through w_err_detect: it takes the separate path w_crc_flag_start (`m_canfd_bsp.sv:951`), which sets only reg_err_passive and reg_evt_rx_err. Therefore reg_err_start does not pulse, o_evt_err_arb/o_evt_err_dat (the interrupt causes per_arb/per_dat) do not rise and cfd_lec/cfd_dlec keep the previous value for a pure CRC error (the only way a receiver sees a CRC error without a bit error; HDS DEC-121 notes the bus injector cannot create it). o_evt_crc_err is not connected in the top (`m_canfd_top.sv:1595`).
- Expected: REQ-ERR-004 (last error code of both phases readable); HDS interrupt table (`Last error code written for a bit, stuff, form, ACK or CRC error`); 10.8.4 (first error of a frame sets the code).
- Result: `issue`
- Related: PB-11, F-21
- Reqs: REQ-ERR-004, REQ-ERR-001
- VN: Lỗi CRC của receiver không bao giờ được ghi vào LEC/DLEC và không phát ngắt per_arb/per_dat vì nhánh w_crc_flag_start bỏ qua reg_err_start.

### RI-36 Bus-off, INIT and recovery (128 occurrences of 11 recessive bits, bo_cnt)

- Scope: REQ-ERR-003, REQ-ERR-007 (bus-off pin), OP-007, DEC-074, DEC-112, DEC-122, DEC-175
- RTL: `m_canfd_eml.sv:155-157`, `160-174`, `177-212`, `236-238`, `325-342`; `m_canfd_bsp.sv:546-547` w_bo_recover; `m_canfd_bsp.sv:1231-1234`; `m_canfd_bsp.sv:1765-1783`; `m_canfd_bsp.sv:2003-2006`; `m_canfd_safe.sv:226-229`; `m_canfd_top.sv:1449-1453`; `m_canfd_cdc.sv:362-381`; `csr/m_vlsit_csr_canfd.sv:2628-2629`, `4402` (reset 8'h81)
- Behaviour: TEC reaching 256 raises o_bus_off; the BSP forces the Tx bit recessive from that clock (the pin follows at the next tx_point), goes to BUS_OFF from IDLE/INTEG, and the edge o_evt_bus_off crosses to BUS where `m_canfd_safe` loads INIT when cfd_ctrl.init_bo_en (reset 1) is set. INIT crosses back to the CAN domain; software clears INIT: the INIT fall is delayed three clocks after the configuration snapshot (cdc 371-373) so that bo_cnt is current when the restart edge `reg_init_d & ~i_init` is seen. The restart edge with bus-off starts recovery (count 0). In BUS_OFF with INIT=0, the BSP counts 11 consecutive recessive samples (idle_count restarts after each event or sync edge) and pulses evt_idle11. The eml counts events and at the limit-th event (limit = max(bo_cnt,128)) clears TEC/REC and pulses recovery_done; TEC<256 returns the BSP to INTEG, which needs one more 11-recessive run, so the node is back after limit+1 occurrences (129 at the reset value if the clamp is taken as 128). bo_cnt<128 clamps to 128 and sets cfg_fix at the restart; the flag is cleared when INIT is set again. Risks: the hardware INIT load is a single pulse and the CSR gives a software write the same clock priority, so a coincident cfd_cfg write with INIT=0 loses it (PB-17); cfg_fix is not visible when bo_cnt is programmed (F-22); INIT is only loaded when the enable is set (F-23). No other defect found (255 and 128 extremes fit the 8-bit counters).
- Expected: REQ-ERR-003; OP-007; HDS 10.8.3 rule 12.
- Result: `issue`
- Related: PB-17, F-22, F-23, F-30, F-21
- Reqs: REQ-ERR-003, REQ-ERR-007
- VN: Recovery bus-off đếm đúng 128..255 lần 11 bit recessive, nhưng lệnh set INIT bằng phần cứng chỉ là một xung nên có thể mất khi trùng với lần ghi phần mềm.

### RI-37 Safety mirror of the error counters (PARA_CANFD_SAF_CNT_EN=1)

- Scope: HDS 10.8.3 (SM-06), REQ-ERR-006, safety interface to `m_canfd_safe`
- RTL: `m_canfd_eml.sv:160-174` main counters; `m_canfd_eml.sv:241-322` gen_safety_cnt; `m_canfd_top.sv:1648`; `m_canfd_top.sv:2452` fault vector bit
- Behaviour: The mirror has its own copy of the update logic and a separate register pair; its next-state block is a verbatim copy of the main block. The main counters hold when i_cfd_ctrl_rest is set (`m_canfd_eml.sv:167-169`) but the mirror update (`m_canfd_eml.sv:308-314`) has no such branch. In restricted operation the BSP still pulses rx_err (`m_canfd_bsp.sv:1921-1922`, ungated by rest) and rx_success, so the mirror counts while the main counters stay frozen. o_saf_fault = (mirror != main) rises at the first error and stays high until enough successful receptions bring the mirror REC back, or until a recovery clear; the top feeds it to the safety fault vector. With PARA_CANFD_SAF_CNT_EN=0 the mirror does not exist.
- Expected: mirror equals the main counters in every mode (SM-06: "compared with the primary counters every cycle").
- Result: `issue`
- Related: PB-12
- Reqs: REQ-ERR-006
- VN: Bộ đếm mirror không có nhánh giữ giá trị khi restricted operation nên so sánh SM-06 báo lỗi giả.

### RI-38 Frame status flags for software (cfd_sts rfdf / rbrs / resi, ecnt, lec)

- Scope: REQ-ERR-004
- RTL: `m_canfd_bsp.sv:797-804`; `m_canfd_bsp.sv:1537-1549`; `m_canfd_top.sv:1286`; `m_canfd_top.sv:2678-2691`; `csr/m_vlsit_csr_canfd.sv:2838-2850`
- Behaviour: The status bundle bit order was traced from the concatenation at `m_canfd_top.sv:1286` to the CSR ports at `m_canfd_top.sv:2670-2691`: tdcv[6:0], dom_stk 7, pxe 8, rfdf 9, rbrs 10, resi 11, init_ack 12, act 14:13, ew 15, ep 16, bo 17, sleep 18, wake_pend 19, tec 28:20, rec 36:29, lec 39:37, dlec 42:40, pn idx 46:43; all are consistent. Semantics: o_sts_rfdf = reg_rx_frame_fd (latched at the end of a stored frame, correct); o_sts_rbrs = i_data_phase, the live bit-rate phase of the BTL, not the BRS flag of the last frame (reg_rx_frame_brs is latched but unused for the status); o_sts_resi = reg_rx_res, the reserved `res` bit of the frame (recessive means protocol exception), not the ESI (reg_rx_frame_esi is latched but unused).
- Expected: REQ-ERR-004 (flags of a received FD frame, BRS frame and ESI readable); FD-10 "last-frame format snapshot".
- Result: `issue`
- Related: PB-13
- Reqs: REQ-ERR-004
- VN: rbrs lấy theo pha data hiện tại và resi lấy bit res thay vì ESI nên hai cờ trạng thái không phản ánh frame vừa nhận.

### RI-39 Timing configuration clamp and rejection (cfg_fix, INIT hold)

- Scope: REQ-ERR-005, DEC-014, DEC-074, TEST-084
- RTL: `m_canfd_btl.sv:152-236` p_com_btl_config; `m_canfd_btl.sv:321-340`; `m_canfd_bsp.sv:586,602,797`; `m_canfd_cfgfix.sv:23`; `csr/m_vlsit_csr_canfd.sv:2173-2178`
- Behaviour: Scalar clamps: nbrp>31 -> 31, nprop>383 -> 384 TQ, nphs2 0 -> 2 TQ, dprop>128 -> 128, dphs2 0 -> 2 TQ (the last two only if FD is built); each sets w_scalar_fix. Cross-field checks (total TQ range, ps2>=IPT and >=SJW, SJW<=ps1, data prescaler equals nominal, data total <= nominal total) set w_cfg_tuple_valid=0. Both results are sampled only while i_cfg_check (= INIT) is set: reg_timing_cfg_valid <= tuple valid and reg_cfg_fix_event <= scalar_fix | ~tuple_valid; outside INIT the event register is cleared every clock (`m_canfd_btl.sv:326`). The CSR raises pslverr only for protection/alignment/strobe, never for a value. After a rejected tuple and a release of INIT, the node's reception, ACK and error signaling are not gated by reg_timing_cfg_valid (it is used only in w_tx_start, w_tx_join and o_sts_init_ack), so the BSP and BTL run with the rejected timing, and cfg_fix reads 0 while init_ack stays 1.
- Expected: REQ-ERR-005: illegal tuples keep INIT asserted and set cfg_fix until software corrects them.
- Result: `issue`
- Related: PB-20, F-22
- Reqs: REQ-ERR-005
- VN: Clamp scalar đúng nhưng tuple timing sai chỉ chặn việc bắt đầu truyền, node vẫn nhận/ACK/gửi error flag và cfg_fix tự xóa khi thả INIT.

### RI-40 Stuck-dominant detection (dom_lim, dom_stk, dom_to)

- Scope: REQ-ERR-008, HDS 10.8.6, DEC-036, DEC-062
- RTL: `m_canfd_bsp.sv:1739-1763`, `1788-1805`, `1960-1961`, `2036`; `m_canfd_top.sv:1296` (event bit 30); `m_canfd_top.sv:1586`
- Behaviour: reg_dom_count counts consecutive dominant sample points (cleared at a recessive sample, saturating at 255). w_dom_limit raises 1..15 to 16 and passes 16..255; dom_lim=0 clears the count and the one-shot. w_dom_reached = i_sample & dominant & dom_lim!=0 & ~event_sent & (reg_dom_count+1 >= limit): reg_dom_count is the number of earlier dominant samples, so the event fires on the limit-th dominant sample, not on the (limit+1)-th. It sets reg_dom_stk (cleared at the first recessive sample) and one reg_evt_dom_to pulse per dominant run, routed through CDC bit 30 into the interrupt raw flag. Transmit behaviour is not touched. No sample points exist while INIT is set (the BTL is held by cfg_check), so the flag does not update in INIT. Parameter extremes: limit 255 uses the saturated counter without wrap because the event is fired at count 254.
- Expected: REQ-ERR-008 and HDS 10.8.6: "when the count exceeds dom_lim"; TEST-050: flag "only above the limit".
- Result: `issue`
- Related: F-28, F-21
- Reqs: REQ-ERR-008
- VN: Cờ dom_stk lên ở mẫu dominant thứ dom_lim thay vì mẫu dom_lim+1 như spec ("exceeds"), lệch một mẫu.

### RI-41 Wake-up frame filter (partial networking)

- Scope: REQ-PN-001, REQ-PN-003, HDS 10.15.6, ASM-019
- RTL: `m_canfd_pn.sv:117-142`, `145-281`; BSP observation outputs `m_canfd_bsp.sv:821-856`; instance `m_canfd_top.sv:2211-2262`
- Behaviour: The filter is active only in the SLEEP state with pn_on and PARA_CANFD_PN_EN=1. At each receiver SOF all enabled filters start as candidates. Identifier bits (11 for base, 29 for extended, left-aligned) are compared where idm=1; IDE must equal pnf_xtd; a recessive FDF clears all candidates and ends the frame handling when the bus is idle again; at the last DLC bit a candidate falls if the DLC differs (when enabled) or if the data mask has bits above the number of data bytes of the frame (so "asks for more bytes than the frame carries" never matches; for RTR frames the byte count is 0); each data bit is compared where the data mask is 1 (byte 0 at bits 7:0, MSB first); at the CRC delimiter a Classic frame with crc_ok and stuff_ok and a surviving candidate pulses o_pn_wake_frame with the first matching index (fixed-priority chain). An error of the frame engine aborts the frame. The filter bank is swapped atomically only at bus idle and not in a frame (o_pnf_cfg_ready), so data/mask registers change between frames. PARA_CANFD_PN_NUM 1 and 8 elaborate with slang; index width uses $clog2 with a floor of 1; PN_EN=0 holds every register at 0 and reports ready. Remote frames can match (F-27).
- Expected: REQ-PN-001, REQ-PN-003 (bit-serial, destuffed bits, CRC delimiter decision, FD ignored, run-time swap between frames).
- Result: `pass`
- Related: F-27, F-21
- Reqs: REQ-PN-001, REQ-PN-003
- VN: Bộ lọc wake-up frame bit-serial khớp REQ-PN-001/003, quyết định tại CRC delimiter và chỉ thay cấu hình giữa các frame.

### RI-42 Power state machine, sleep entry, silence, restart

- Scope: REQ-PWR-004, REQ-PWR-006, REQ-PWR-007, HDS 10.15.2, 10.15.3, 10.15.7
- RTL: `m_canfd_pwr.sv:117-158`, `161-205`, `208-238`, `241-288`; `m_canfd_bsp.sv:740-742`, `1980-1983`
- Behaviour: NORMAL goes to SLEEP_PEND on sleep_req with no TT mode and no Tx request; with a request or TT mode the request is refused (slp_blk set, done pulse). SLEEP_PEND returns to NORMAL when a Tx request or TT mode appears, goes to WAKE_PEND on any wake event (event accepted in SLEEP_PEND and SLEEP only) and to SLEEP at idle bus. SLEEP and WAKE_PEND and RESTART are "silent": the BSP forces the logical Tx bit recessive (no ACK, no error/overload flag) and does not deliver received frames. o_trcv_en is high in NORMAL, SLEEP_PEND, RESTART when trcv_on or trcv_auto. After wake_ack the state RESTART counts trcv_dly units of 64 CAN clocks (a counter that starts at the RESTART entry, the same clock as o_trcv_en); it exits when INIT is low, the delay is done, the frame engine is idle and sleep_req is low. Eleven recessive bits come from continuous listening, not from a counter (F-33). A refused sleep_req is only cleared after the done pulse has crossed to BUS and back, and the NORMAL decode (`3'b100`) re-reads the level every clock (PB-22). The silent node still runs the error handling and counts errors (PB-21).
- Expected: HDS 10.15.2 (state table), 10.15.3 (steps 1-4), 10.15.7; REQ-PWR-004/006/007.
- Result: `issue`
- Related: PB-21, PB-22, F-33
- Reqs: REQ-PWR-004, REQ-PWR-006, REQ-PWR-007
- VN: State machine sleep/wake/restart và việc im lặng trên bus khớp spec, trừ một race của sleep_req bị từ chối và việc đếm lỗi khi node silent.

### RI-43 Wake-up sources and the retained wake request

- Scope: REQ-PN-002, REQ-PWR-002, REQ-PWR-003 (input), REQ-PWR-005, HDS 10.15.5
- RTL: `m_canfd_wake.sv:61-87`; `m_canfd_pwr.sv:126-130`, `134-139`, `208-238`; `m_canfd_top.sv:2362-2403`, `3367-3376`, `3415`
- Behaviour: The bus detector counts consecutive dominant CAN clocks of the synchronized receive level when wake_bus_en (a snapshot taken at INIT changes) is set and pulses once per dominant run when the count reaches wup_len*8 (0 = one clock; max 0x7F8 in an 11-bit counter). The transceiver source is the rising edge of the double-synchronized i_trcv_wake. The frame source is the PN pulse. All three events are masked outside SLEEP_PEND/SLEEP, set reg_wake_req and their sticky source flag in the CAN domain, and are cleared only by i_wake_ack (acknowledge has priority over a same-clock event). o_wake_req is the register itself; the BUS-domain copy is separate, so the output works with the BUS clock stopped. The bus source is not gated by pn_on (F-24). A transceiver wake level that is already high when the node sleeps never produces an edge and is lost (PB-19). No other defect found.
- Expected: HDS 10.15.5 table; REQ-PWR-002 (retained CAN-domain level), REQ-PWR-005.
- Result: `issue`
- Related: PB-19, F-24, F-25
- Reqs: REQ-PN-002, REQ-PWR-002, REQ-PWR-003, REQ-PWR-005
- VN: Wake request giữ ở miền CAN đúng như spec, nhưng nguồn transceiver chỉ bắt cạnh lên nên mức wake đã cao từ trước khi ngủ bị bỏ sót.

### RI-44 Clock-stop handshake (i_clk_stop_req, o_clk_stop_ack, o_clkc_stop_ack)

- Scope: REQ-PWR-001, REQ-PWR-008, HDS 10.15.4, DEC-047, DEC-112, DEC-171
- RTL: `m_canfd_pwr.sv:154-156`, `290-315`; `m_canfd_top.sv:1212` (hold input), `1350-1353`, `2387-2403`, `3404-3412`; `m_canfd_wprot.sv:230-235`; `m_canfd_cdc.sv:805-806`, `820-843`; `m_canfd_safe.sv:226-229`
- Behaviour: The pin crosses to the CAN domain as a level. w_stop_cond (request, bus idle, no frame, no Tx request/pending frame, INIT low) produces one o_init_set_clk pulse on its rising edge; the pulse crosses to BUS and loads INIT when init_stp_en=1. reg_clk_stop_ack in the CAN domain rises one clock after request & INIT & no frame active; reg_clkc_stop_ack additionally needs wake_bus_en=0 and pn_active=0. The BUS-side acknowledge is a BUS register that ANDs the crossed CAN level with w_bus_quiet (Tx handler idle, Rx handler idle, Rx FIFO empty, no RAM request, no soft reset, no APB access) and holds with the BUS clock stopped; all three fall after the request falls. While the request is held the write-protect block ORs INIT=1 into any write to cfd_ctrl. Findings: (a) in a sleeping node (state SLEEP, INIT=0) the pulse is generated too, so INIT=1 puts the frame engine into INTEG and the wake-up frame filter no longer sees frames (PB-18); (b) the CAN stop condition for the acknowledge lacks "no Tx request pending" and uses pn_active (sleep & pn_on) rather than pn_on (F-26); (c) the forced INIT=1 on any cfd_ctrl write (F-31).
- Expected: REQ-PWR-001, REQ-PWR-008, HDS 10.15.4.
- Result: `issue`
- Related: PB-18, F-26, F-31, F-20
- Reqs: REQ-PWR-001, REQ-PWR-008
- VN: Handshake clock-stop có phần BUS drain và ack giữ khi tắt clock đúng spec, nhưng với node đang ngủ dùng partial networking thì INIT làm mù bộ lọc wake-up frame.

### RI-45 Parameter extremes and structural elaboration of the group

- Scope: PARA_CANFD_PN_EN, PARA_CANFD_PN_NUM (1..8), PARA_CANFD_SAF_CNT_EN, PARA_CANFD_RED_EN, bo_cnt 0..255, dom_lim 0..255, trcv_dly 0..65535, wup_len 0..255
- RTL: `m_canfd_pn.sv:17-30`, `m_canfd_eml.sv:241-322`, `m_canfd_pwr.sv:140-145`, `m_canfd_wake.sv:62`, `m_canfd_bsp.sv:1798-1805`, `m_canfd_pwr.sv:244`
- Behaviour: m_canfd_pn elaborates without error with PN_NUM=1 and 8 (slang 0 errors, run by this reviewer); m_canfd_eml with SAF_CNT_EN=1 and m_canfd_pwr plus m_canfd_wake also elaborate. PN_NUM=1 gives a 1-bit index (clog2 floored). PN_EN=0 ties the outputs and holds all registers at their reset value. bo_cnt 0..127 clamp to 128, 255 gives a limit-1 of 254 that fits the 8-bit recovery counter. wup_len*8 reaches 2040 in an 11-bit counter that saturates at 0x7FF. trcv_dly up to 65535 uses a 16-bit count with >= comparison (64 clock steps), so the maximum wait is 4.19 M CAN clocks without overflow. With RED_EN=0 bus_sel is forced low and o_can_tx_b stays recessive. No defect in the extremes.
- Expected: HDS section 8 ranges.
- Result: `pass`
- Related: none
- Reqs: REQ-PN-001, REQ-ERR-003, REQ-PWR-006, REQ-ERR-008
- VN: Các giá trị biên của tham số (PN_NUM 1/8, bo_cnt, dom_lim, wup_len, trcv_dly) đều được xử lý đúng và elaborate sạch.

### RI-46 Verification evidence for the group (tests and assertions named in the traceability)

- Scope: TEST-010, TEST-012, TEST-022, TEST-040, TEST-050, TEST-061, TEST-064, TEST-060, SVA-007, SVA-015, SVA-021, SVA-026, SVA-027, SVA-028
- RTL: `verification/tests/system/tb_sys_prot.sv:127` (the only use of dom_lim/dom_stk) - no RTL is involved in this evidence item; verification collateral: `verification/tests/system/tb_sys_err.sv`, `tb_sys_boff.sv`, `tb_sys_pwr.sv`, `tb_sys_pnwake.sv`, `tb_sys_pnwake_s15.sv`, `tb_sys_rv.sv`, `tb_sys_initx.sv`; DV spec section on assertions)
- Behaviour: The DV spec states that assertions (SVA) are "Not implemented", so SVA-007/015/021/026/027/028 have no code. No testbench is tagged TEST-040, TEST-050 or TEST-064 and a search of `verification/tests` finds no use of dom_lim/dom_stk beyond a register write (`tb_sys_prot.sv:127`); the reference node does not model TEC/REC. tb_sys_boff covers warning/passive/bus-off and one recovery with the default bo_cnt only. tb_sys_err checks LEC for stuff, bit and form errors; a receiver-only CRC error cannot be produced by the injector (DEC-121), which explains why PB-11 was not seen. TEST-099/TEST-094/TEST-125 exist with pass results quoted in the HDS.
- Expected: the HDS traceability matrix names these items as the verification of the requirements.
- Result: `issue`
- Related: F-20, F-21
- Reqs: REQ-ERR-001, REQ-ERR-002, REQ-ERR-003, REQ-ERR-006, REQ-ERR-007, REQ-ERR-008, REQ-PN-003, REQ-PWR-004, REQ-PWR-007, REQ-PWR-008
- VN: Nhiều TEST/SVA trong traceability của nhóm này chưa có testbench hay assertion tương ứng, nên các yêu cầu đó chỉ được xác nhận bằng đọc RTL.

### RI-47 Message RAM arbiter: round robin, one request at a time, bubble

- Scope: HDS 10.5, REQ-MSG-022 (WF-074, DEC-090), REQ-MSG-001 (one request at a time)
- RTL: `m_canfd_mram.sv:181` request vector (TT masked by parameter); `m_canfd_mram.sv:234-299` rotated priority select; `m_canfd_mram.sv:302-482` state machine IDLE/WAIT_ACK/BUBBLE; `m_canfd_mram.sv:219-223` registered external request
- Behaviour: Reset puts `reg_rr_ptr` on Rx (`:306`). In IDLE the vector is rotated by the pointer (`:236-240`) and the first set bit wins, so with all three clients pending the grant order is Rx, Tx, TT, Rx. On a grant the request, direction, address and write data are copied into `reg_active_*` (`:380-385`), so the external port is stable until the acknowledge even if the client changes its fields; `o_mram_req` is `state==WAIT_ACK` (`:219`) and `o_mram_be` is 1111 only in WAIT_ACK. On `i_mram_ack` the registered client acknowledge, read data and error flags are produced (`:390-423`), the pointer is set to the client after the completed one with wrap TT to Rx (`:424-427`) and the state goes to BUBBLE (`:429`), which is one idle BUS clock before IDLE (`:470-474`). A watchdog timeout (`:431-461`) completes the owner with error, sets `ram_flt` and `ram_wdt` events and also goes to BUBBLE; acknowledge has priority over timeout (`:389`, pattern `1??`). A local range rejection (`:354-378`) acknowledges the client with error without any external request and also advances the pointer, but stays in IDLE with no bubble. Read data of an ECC-uncorrectable word is still returned together with `err`; correctable errors do not set `err` (`:400-402`). A client holding its request into the next clock after a local rejection is granted again (see PB-31). With a zero-wait RAM the acknowledge may come in the first WAIT_ACK clock; the external request is high at least one clock and low at least two clocks between two requests (WAIT_ACK, BUBBLE, IDLE).
- Expected: Round robin Rx->Tx->TT->Rx starting at Rx after reset, active fields stable until acknowledge, at least one idle BUS cycle after an external completion or timeout (REQ-MSG-022, HDS 10.5 / WF-074).
- Result: `issue`
- Related: PB-31
- Reqs: REQ-MSG-022, REQ-MSG-001
- VN: Bộ phân xử Message RAM đúng round-robin Rx->Tx->TT, có bubble sau mỗi lần ack/timeout, chỉ lệch ở đường từ chối địa chỉ nội bộ (không có bubble nên bị từ chối lặp, PB-31).

### RI-48 Message RAM range checks and fault routing

- Scope: HDS 10.11.6, 10.12.2, 10.12.5, REQ-MSG-001 (DEC-060, DEC-063), REQ-MSG-018 (fault before SOF)
- RTL: `m_canfd_mram.sv:231,354-378` word-address check on 32 bits; `m_canfd_rxh.sv:844-858` Rx element span check; `m_canfd_rxh.sv:681-683,713-714` filter addresses built in 32 bits; `m_canfd_txh.sv:613-632,945-957,1154-1169,1199-1208,1440-1444` Tx element, selected element, Tx event span checks; `m_canfd_top.sv:3420-3431` fault cause OR and fault address
- Behaviour: The external address is `reg_active_addr[AW-1:0]` and the upper bits are checked first: `w_gnt_addr_valid = ~|w_gnt_addr[31:AW]` (`mram:231`), so a 32-bit generated address is never truncated before the check; a failing request issues no `o_mram_req`, returns `err` to the owner and pulses `o_ram_flt_event` with the 32-bit fault address. Rx: filter-list reads build `start + idx*(1|2) (+1)` in 32 bits (`rxh:681-683`) and are checked only by the arbiter; an error ack ends the walk in POP (`rxh:690-691,721-722`) with no FIFO lost event (destination unknown, matches HDS 10.11.6). For stores, `STORE_CHECK` tests `base[31:AW]` and the 33-bit `base + words - 1` (`rxh:845-846`) before the first request, sets `o_cfd_rx_ram_flt_event`, sets `rxN_lst` of the target FIFO and goes to POP without index advance (`rxh:847-853`); a dedicated-buffer fault only sets `ram_flt`. Tx: for the first read the base and end are computed in 33 bits and tested against `1&lt;&lt;AW` (`txh:945-947,1157-1158`), and additionally `w_cfg_span_valid` rejects the access when the whole configured section (`start + (ded+fifo)*words`) exceeds the RAM or `ded+fifo > TXBUF_MAX` (`txh:627-631`); a rejection clears the request, invalidates the cache entry, sets `cdn`, raises `tx_can` only if `canc_ie` is set, and raises `ram_flt` (`txh:1159-1165`). The fetch path re-checks the selected element (`txh:1199-1208`). The Tx event is checked against `w_event_end_ext` and the whole event section (`txh:950-956,1440-1444`), sets `txe_lst` and `ram_flt` and leaves the finished frame as it is. The top ORs the three fault pulses (`top:3420`). Errors that occur in the middle of a store (ECC-uncorrectable or watchdog) are not range faults: FIFO stores leave an uncommitted slot (put index not advanced, `rxh:872-876,899-904,922-927,945-950`), but a dedicated Rx buffer is partly overwritten and its new-data flag is not set (F-45). The Tx check of the whole section is stricter than the HDS wording (F-39). TT client not reviewed.
- Expected: Full generated address checked before truncation, complete element span checked before the first request, rejected access issues no request and sets `ram_flt`; Tx fault = cancellation before SOF, Rx store fault drops without partial write and loss reported when FIFO known, Tx event fault does not undo transmission (REQ-MSG-001, DEC-063).
- Result: `issue`
- Related: F-39, F-45, PB-31
- Reqs: REQ-MSG-001, REQ-MSG-018
- VN: Kiểm tra dải địa chỉ đầy đủ trước khi cắt bớt và kiểm tra span của element Rx/Tx/Tx-event đều có; chỉ có hai điểm lệch nhỏ (Tx kiểm tra cả section, lỗi RAM giữa chừng gây ghi dở buffer chuyên dụng).

### RI-49 Rx acceptance filter walk

- Scope: HDS 10.11.1-10.11.2, REQ-MSG-003, REQ-MSG-011 (TEST-014, TEST-042)
- RTL: `m_canfd_rxh.sv:373-409` decode, `:598-676` take of a frame, `:678-752` filter states, `:754-842` action select; `m_canfd_flt.sv:35-64` compare
- Behaviour: In IDLE the frame is copied (`rxh:634-637`). An RTR frame is dropped before the walk when RTR_EN=0 or `rrfs/rrfe` is set (`:639-643`). A base frame uses `sf_start/sf_num`, an extended frame `ef_start/ef_num` (`:645-669`); `num=0` goes directly to the global rule. Each element is one read (`ISSUE0/WAIT0`) for base and two reads for extended (`ISSUE0..WAIT1`), address `start + idx*(1|2) (+1)`; the element is decoded as in HDS section 9 (action `[31:29]`, type `[28:27]`, id2 `[26:16]`, id1 `[10:0]` for base, and word0 `[31:29]/[28:0]`, word1 `[31:30]/[28:0]` for extended; buffer number = low 6 bits of id2). Matching is in `m_canfd_flt`: range inclusive and a range with id1>id2 never matches (`flt:45,53`), dual, classic mask `(id & id2) == (id1 & id2)` (`flt:47,57`), type 3 never matches (`flt:48,59`), action 0 disables (`rxh:702,729`). Base ids are compared on bits 28:18 only; the extended id is ANDed with `xidam` before the compare (`rxh:378`) but the unmasked id is stored (`rxh:939`). The first match stops the walk (`FILTER_EVAL`, `:737-739`); end of list gives ANMF=1, filter index 0 and the action from `anfs/anfe` (code 0->FIFO0, 1->FIFO1, 2/3->reject, `:344-351`). Action 7 and action 3 are rejected (`:837-840`). Boundary: with `sf_num=128` the loop ends at idx 127 (`:740`). A frame, of which the walk finds no match, costs the whole list length. A read error ends the frame silently (`:690,721`). Defect: `reg_filter_idx` is 7 bits (`:237`) and `reg_filter_count` 8 bits (`:236`); the CSR accepts `sf_num` up to 255 without clamp (`csr:4040`), so for `sf_num > 128` the end test `idx+1 >= count` (`:740`) can never be true after the 7-bit counter wraps (`:749`) and an unmatched frame is walked forever (PB-26). `ef_num` is 7 bits (max 127) and cannot loop. Both counts exceed the limits 128 and 64 of REQ-MSG-003 without being clamped (F-43 note). Order of the filter list is the priority, as required.
- Expected: Standard list for base frames only, extended list for extended frames after `xidam`; first match decides; no match -> global rule; element semantics as in 10.11.2.
- Result: `issue`
- Related: PB-26, F-43
- Reqs: REQ-MSG-003, REQ-MSG-011
- VN: Cách đi qua danh sách filter, kiểu range/dual/mask, first-match và luật mặc định đúng spec; lỗi duy nhất là sf_num > 128 làm bộ đếm 7 bit quay vòng nên frame không khớp bị quét vô hạn (PB-26).

### RI-50 Rx FIFO 0/1: store, indices, blocking and overwrite, acknowledge

- Scope: HDS 10.11.5-10.11.6, REQ-MSG-004, REQ-MSG-012 (DEC-024, DEC-073; TEST-015, TEST-042, SVA-017)
- RTL: `m_canfd_rxh.sv:354-370` index helpers, `:619-632` acknowledge, `:758-817` target select, `:844-1015` store; `:487-498` status outputs
- Behaviour: Per FIFO the RTL keeps `gidx`, `pidx` (6 bits) and `fill` (7 bits) (`:259-264`). Select (SEL) compares `fill >= num` (`:771-772`): blocking mode drops the frame and pulses `rxN_lst` (`:779-780`); overwrite mode stores at `pidx` (which equals `gidx` when the FIFO is full), increments the 2-bit generation of that element (`:776,783`), and later moves both indexes without changing `fill` and sets `lst` (`:956-958`). A normal store raises `ful` when `fill+1==num` and `wm` when `fill` crosses `wm` (`:960-966`), `new` always. `num==0` or `num>RXF_MAX` counts as lost (`:771`). `f_index_inc` wraps at `num` (`:354-361`): num=64 wraps 63->0, num=1 stays 0. The software acknowledge is taken only in IDLE (`:619-632`): `ack_idx` must be `&lt; num`; the count is `ack_idx-gidx+1` (with wrap) and must not exceed `fill`, otherwise nothing is freed (`:620-621`), as the HDS says; `gidx` becomes `ack_idx+1` with wrap, `fill -= count`. Since a store is never interleaved with an acknowledge (different state), fill/index updates cannot collide (no simultaneous push/pop in the Rx FIFO). Writing order is data words, time stamp, header word 1, header word 0, then index/fill/events at the W0 acknowledge (`:860-1015`), which satisfies "put index after the data" (SVA-017). `sts_full = fill>=num` (`:490`). One defect: the generation guard of the overwrite mode (see PB-25): the generation number is stored in header word 1 after the data words have already been rewritten, so a software reader that reads word 1, then the data, then word 1 again can see an unchanged generation while the data are mixed. With RXFIFO_NUM=1 a filter action for FIFO 1 drops the frame without any lost flag (`:799-811`, F-41). `lost` as status is the sticky raw IRQ flag (`:491,498`).
- Expected: Blocking: new message dropped and lost set; overwrite: oldest element replaced, get and put move, lost set, generation incremented at every write so software can detect a torn read (HDS 10.11.5, REQ-MSG-012).
- Result: `issue`
- Related: PB-25, F-41
- Reqs: REQ-MSG-004, REQ-MSG-012
- VN: FIFO Rx (put/get/fill, blocking/overwrite, ack) hoạt động đúng; điểm yếu là generation chỉ được ghi sau khi data đã bị ghi đè nên cơ chế phát hiện đọc rách trong chế độ overwrite có khe hở (PB-25).

### RI-51 Dedicated Rx buffers and new-data flags

- Scope: HDS 10.11.5 (dedicated Rx buffers), REQ-MSG-005, REQ-MSG-020 (RXBUF_MAX)
- RTL: `m_canfd_rxh.sv:818-836,999-1005` buffer store, `:473-479` new-data hardware load; `m_canfd_csr_canfd.sv:4521-4523` (path `rtl/csr/m_vlsit_csr_canfd.sv`)
- Behaviour: Action 6 stores into buffer `reg_elem_buf_idx` (low 6 bits of id2). The frame is dropped silently when the index is `>= rxb_cfg_num` or `>= RXBUF_MAX` (`:829-830`), so RXBUF_MAX=0 drops everything for action 6; `LPARA_RXBUF_ARRAY_NUM` keeps the generation array at least 1 element (`:53`). The element base is `start + idx*(3+size/4)` (`:824-826`); the same four-step store runs (data, time stamp, word 1, word 0) and the new-data bit is set only after the W0 acknowledge (`:1000-1004`), in bit `idx[4:0]` of `nd0` (<32) or `nd1`; a newer message overwrites the data without any ND check (as required), and a lost flag is not raised. The set is a one-clock vector `reg_rxb_nd*_set`; `o_rxb_nd*_hw_wdata = newd | set` with `hw_we = |set` (`:476-479`). In the CSR the field is `w1c` where "hardware update wins" (`csr:4522`), i.e. in the clock in which a bit is set by the Rx handler a software write-1-to-clear of any other bit is overwritten by `newd | set` and is lost (PB-30). New-data flags are not cleared by the soft reset although HDS 10.10 / 10.11.7 requires it (F-36). On a mid-store error the buffer content is partly new and the flag stays as it was (F-45).
- Expected: Store at the buffer chosen by the filter, set new-data, newer message overwrites older (REQ-MSG-005); software reset clears the flags (10.11.7).
- Result: `issue`
- Related: PB-30, F-36, F-45
- Reqs: REQ-MSG-005, REQ-MSG-020
- VN: Rx buffer chuyên dụng ghi đúng chỗ, set new-data sau khi ghi xong header; có hai điểm yếu: lệnh W1C của phần mềm có thể bị mất khi phần cứng set bit cùng chu kỳ (PB-30) và soft reset không xóa cờ new-data (F-36).

### RI-52 Rx element format, write order and data consistency

- Scope: HDS section 9 (Rx element), 10.11.1 step 5, REQ-MSG-002, REQ-MSG-010 (Rx part), REQ-MSG-021 (Rx direction)
- RTL: `m_canfd_rxh.sv:373-409` decode, `:860-1015` store; `m_canfd_top.sv:1840-1844` frame bundle mapping
- Behaviour: Word 0 is written as received (`:938`), word 1 is `{ANMF[31], filter idx[30:24], generation[23:22], FDF/BRS/DLC[21:16]}` with other bits zero (`:400-404`), word 2 is the SOF timestamp (32 bits, 16 bits zero-extended when TS_W=16, zero when TS_EN=0, `:890-892`), and data words follow at `base+3`. The number of words is `3 + dsz/4` (8..64 bytes, `:387-388`), the data words beyond the frame payload are written as zero up to the element size (`:407-408`) so there is zero fill, and a frame longer than the element is cut (the DLC stays the received value, `:379-383` only limits the number of words). The classic DLC>8 keeps the received DLC in word 1 (`:404`) and 8 bytes of data (`:380-381`). The bundle fields are taken from the CDC record at word 0 `[31:0]`, flags/DLC `[53:48]`, timestamp `[95:64]` and payload from bit 128 (`top:1841-1844`), i.e. word 3 is not used, matching REQ-MSG-021. Order: data, time stamp, word 1, word 0, then put index or new-data flag and the events (same clock as the W0 acknowledge). A reader that polls the put index or new-data cannot see a half-written element in blocking mode; the overwrite mode has the gap of PB-25. Word 0 bit 29 RTR frames store zero data words (payload words forced to 0, `:384-385`). Base identifier bits [17:0] "zero" is a property of the bundle from the frame engine (not checked here).
- Expected: Rx element formats as in HDS section 9; all words of an element written before the put index / new-data flag (REQ-MSG-010).
- Result: `pass`
- Related: none
- Reqs: REQ-MSG-002, REQ-MSG-010, REQ-MSG-021
- VN: Định dạng element Rx (word0/1/2 + data, zero-fill, cắt theo kích thước element) và thứ tự ghi data -> timestamp -> header -> chỉ số đúng spec; khe hở overwrite xử lý ở PB-25.

### RI-53 Rx hand-off overrun, high-priority match and soft reset interplay

- Scope: HDS 10.10, 10.11.1 step 1, 10.11.4, REQ-MSG-013 (DEC-025, DEC-065)
- RTL: `m_canfd_rxh.sv:457-459` take, `:598-618` soft-reset branch, `:968-974,991-997` hpm; `m_canfd_cdc.sv:384-449` overflow; `m_canfd_top.sv:1175-1176,1244,2999-3001` soft reset inputs and `ovr`; `m_canfd_rst.sv:126-148`
- Behaviour: The CAN-to-BUS frame FIFO of depth `RXHOLD_DEPTH` is written in the CAN domain; a write into a full FIFO gives `w_afifo_overflow`, gated by `cdc_ready` (`cdc:848`), synchronised to the BUS domain and loaded in `cfd_rx_sts.ovr` (`top:3001`): the frame is dropped before the filter and `ovr` sticks, as required. The head entry of the FIFO stays occupied until the Rx handler finishes the frame (pop in POP, `rxh:1017-1021`), so the effective hold capacity equals `RXHOLD_DEPTH`. High priority actions 4/5 store like FIFO 0/1 and, after the W0 acknowledge, set `hp_vld`, `hp_fifo`, `hp_idx` (element index), `hp_fidx` (filter index) and the `hpm` event (`:968-974`); no `hpm` for a dropped frame. The soft reset: the reset FSM leaves DRAIN when the CDC FIFO is empty and the Tx handler is idle (`rst:136-139`, inputs `top:1175-1176` are `w_rx_fifo_empty_bus` and `w_idle_bus` only; the Rx-handler idle `w_rxh_idle_bus` is not connected), then generates ONE pulse. The Rx handler sees only that pulse (`i_srst_req_bus`, `top:1839`): in IDLE it resets indexes, fills and peak only if no frame is taken in that very clock; if a frame becomes valid in the pulse clock the branch pops the frame instead and skips the reset (`rxh:604-617`, PB-24). While the reset is busy (DRAIN) the Rx handler is not blocked and stores arriving frames normally; HDS 10.10 step 2 says they are drained and discarded with `ovr` set (F-35). The ND flags and generation memory are not touched by the reset (F-36).
- Expected: Overrun drops the whole frame before filtering and sets sticky `ovr`; HPM sets `hpm` and `cfd_hpm_sts`; a soft reset must reset the Rx handler state and, in the busy phase, drain with `ovr` (HDS 10.10, 10.11.4).
- Result: `issue`
- Related: PB-24, F-35, F-36
- Reqs: REQ-MSG-013
- VN: Overrun trước filter, `ovr` và HPM đúng; nhưng soft reset chỉ phát một xung nên bị bỏ qua nếu có frame đến đúng chu kỳ đó (PB-24), và phase drain mô tả trong spec không được cài đặt (F-35).

### RI-54 Rx service time budget and `flt_peak`

- Scope: HDS 10.11.3, REQ-MSG-014 (TEST-043)
- RTL: `m_canfd_rxh.sv:594-595,1010-1011,1019-1020` elapsed and peak; `:678-752,860-1015` states; `m_canfd_mram.sv:302-482`
- Behaviour: `reg_elapsed` counts every clock from the take of the frame to the end of the store (it is not counted in IDLE/POP, `:594`); at the W0 acknowledge and in POP the maximum is kept in `reg_flt_peak` (16-bit saturating counter, reset by the soft reset only, `:615`), read back as `flt_peak`. For each word the Rx handler needs: ISSUE (1 clock, request registered), WAIT (arbiter grant 1 clock, external request W+1 clocks, registered acknowledge 1 clock) and a new ISSUE, i.e. 4+W clocks per word with zero wait states (3+W for the Tx side) plus one EVAL clock per filter element and one STORE_CHECK clock per store. The HDS formula is `words x (2+W)`. At W=3 a worst-case walk of 128 base elements plus a 20-word store is about 128x8+20x7 = 1164 clocks against 740 (the same order as the HDS table), i.e. the RTL exceeds the formula by about 2 clocks per word. The measured peak itself is implemented as required, readable and saturating.
- Expected: Filter walk and store of one frame not above `words x (2+W)` clocks (REQ-MSG-014); peak readable in `flt_peak`.
- Result: `issue`
- Related: F-34
- Reqs: REQ-MSG-014
- VN: `flt_peak` đo đúng, nhưng mỗi từ Rx tốn khoảng 4+W clock (ISSUE + grant + ack đăng ký) thay vì 2+W như REQ-MSG-014 nên chỉ tiêu thời gian không đạt (F-34).

### RI-55 Tx key cache, request scan and cache invalidation

- Scope: HDS 10.12.2, REQ-MSG-006, REQ-MSG-015, REQ-MSG-016 (TEST-016, TEST-044, TEST-046)
- RTL: `m_canfd_txh.sv:382-409,635-675` scans, `:1060-1077` clean loop, `:1096-1169` IDLE, `:1220-1316` cache states; `m_canfd_csr_canfd.sv:4614-4640` request/cancel registers
- Behaviour: In IDLE the handler caches the lowest requested buffer that is not yet valid (`f_first_uncached_request`, `:641`), reading header words 0 and 1 into `reg_header0/1[idx]` and setting `reg_cache_valid` after word 1 (`:1255-1311`); a cancel arriving in a wait state clears the request instead. A buffer is a candidate only when request, valid, key parity (SM-12 option) and, for TRTX, confirmation hold (`:574-583`). The entry is invalidated when the request bit falls (`:1060-1068`) or the frame ends (`:1420,1466,1481,...`). The hardware clear of the request bit goes through `reg_req_clear_pending` and the CSR hardware-write input `o_req_hw_we`; the CSR register changes one clock later. During that clock the cache entry is already invalid but the request bit is still 1, so the request scan finds the just completed (or just cancelled) buffer as "requested but not cached" and starts a header read of it (`:1154-1169`): after every completed frame without a Tx event this adds two Message RAM reads (about 7+W clocks) before the next frame is selected, and a pending cancel is processed twice in the same way (`:1137-1153`, duplicated `cdn` set and `tx_can` pulse) (PB-28). The spurious read is harmless for data (the entry is not made valid because the request is gone when word 1 arrives, `:1263-1313` default branch), but a Message RAM error in it would set `cdn`, `ram_flt` and clear a request just set again. Header changes only happen outside IDLE, which the pipeline signature relies on (`:692-701`); the SM-12 parity covers header words only.
- Expected: A buffer becomes a candidate only after its header is cached; the entry is invalid after sent/cancel/failed; the next frame is scanned and fetched right after the result (HDS 10.12.2, 10.12.5).
- Result: `issue`
- Related: PB-28
- Reqs: REQ-MSG-006, REQ-MSG-015, REQ-MSG-016
- VN: Cache key và điều kiện candidate đúng, nhưng do CSR xóa bit request trễ 1 clock nên sau mỗi frame buffer vừa xong bị đọc lại header vô ích (PB-28), làm chậm frame kế tiếp.

### RI-56 Tx arbitration order (identifier, PRIO, express, ties)

- Scope: HDS 10.12.3-10.12.4, REQ-MSG-006, REQ-MSG-015 (SVA-005, SVA-018)
- RTL: `m_canfd_txh.sv:506-522` compare, `:524-535` key packing, `:552-592` candidate tree, `:679-686` stage 0
- Behaviour: The key of buffer n is `{PRIO[31:27], id[28:0], XTD}` taken unmasked from the cached headers (`:530-531`). `f_win_pair` ranks `{~express, key, index}` where key is the 30-bit `{id29, xtd}` for `prio_mode=0` and the 5-bit PRIO for `prio_mode=1`, and the lower value wins (`:512-514`), the lower buffer number on equal keys (the index is the last field) and express (buffer 0 with `exp_en` and `ded_num != 0`, `:585-586`) always first. A base frame (XTD=0, identifier left-aligned in `[28:18]`) is below an extended frame with the same base identifier only when bits `[17:0]` of the base word are zero; the RTL does not mask them (PB-32, relies on software keeping the "bits [17:0] are zero" rule of the element). A tree of 32 leaves is built with the loop bounded by TXBUF_MAX; unused leaves are invalid (`:571-591`). In FIFO mode (`qmode=0`) only the FIFO head can be a candidate (`:577-581`) and dedicated buffers always compete (`2'b1?`). Candidates must be requested and cached (`:574-576`). The priority order is identical for PIPE_STAGES 0, 1 and 2 because the pipeline only registers the same function results and discards them if any input of the signature changed (`:692-714`). An unconfirmed TRTX buffer is not a candidate and therefore does not block the others (FIFO mode keeps the order, as the HDS says).
- Expected: Lowest key wins, equal keys give the lower buffer index, FIFO mode oldest request, buffer 0 first when `exp_en` (10.12.3, 10.12.8).
- Result: `issue`
- Related: PB-32
- Reqs: REQ-MSG-006, REQ-MSG-015
- VN: Thứ tự ưu tiên (express > key theo ID hoặc PRIO > chỉ số buffer thấp hơn) đúng spec; chỉ có điểm nhỏ là khóa lấy cả bit [17:0] của frame base mà không che (PB-32).

### RI-57 Tx FIFO / queue pointers and buffer-count extremes

- Scope: HDS 10.12.1, 10.12.8, REQ-MSG-006, REQ-MSG-015, REQ-MSG-020 (TXBUF_MAX 1..32)
- RTL: `m_canfd_txh.sv:411-441` put index and used count, `:443-504` head function, `:1426-1432` get index update, `:875-878` status
- Behaviour: FIFO buffers are `ded_num .. ded_num+fifo_num-1`. The put index follows the highest newly set request (`:433-435`; informational only, software writes the element at `pidx`), the free count is `fifo_num - used` (`:898-899`) and `full` is `fifo_num != 0 && free == 0`. The head is the first requested buffer in ring order from `gidx` (the normalisation of a stale pointer uses six fixed subtract steps and works for `fifo_num` up to 32, `:476-482`; `{5'd0, fifo_num} &lt;&lt; 5` is 11 bits wide so 32&lt;&lt;5 fits), cancelled buffers (request 0) are skipped. `gidx` moves to the buffer after the one that completed successfully (`:1426-1432`, wrap at `fifo_num`); a cancelled or failed FIFO buffer does not move `gidx`, which is safe because the head search skips buffers without a request. With `TXBUF_MAX=1` the index width is 1 bit (`:52`) and every array has one entry; selections guard the index with `&lt; TXBUF_MAX` (`:657,748`). With `ded_num+fifo_num > TXBUF_MAX` no buffer is a candidate (`:574`) and requests are rejected as a range fault (`:630-631`). If two FIFO requests are set in the same clock, `pidx` follows the higher number (informational only). No defect found.
- Expected: FIFO sends in buffer order starting at the oldest request, queue by key; free level, put and get index in `cfd_txf_sts`.
- Result: `pass`
- Related: none
- Reqs: REQ-MSG-006, REQ-MSG-015, REQ-MSG-020
- VN: Con trỏ FIFO/queue Tx, head theo vòng từ gidx, bỏ qua buffer đã hủy, và các giới hạn TXBUF_MAX/fifo_num đúng; không thấy lỗi.

### RI-58 Tx fetch, commit point, cancellation (early and late) and its interplay with start

- Scope: HDS 10.12.5, 10.12.9, REQ-MSG-007, REQ-MSG-016 (DEC-027, DEC-091, DEC-180)
- RTL: `m_canfd_txh.sv:1096-1218` IDLE, `:1318-1370` FETCH, `:1372-1387` SEND, `:1389-1545` RESULT; `m_canfd_bsp.sv:553-571` frame ready
- Behaviour: In IDLE the cancel scan (`req & creq`) has higher priority than the request scan and the selection (`:1098-1101` pattern order), so a cancel already visible when the winner would be selected clears the request, sets `cdn` and raises `tx_can` (if `canc_ie`) and the selection waits one clock. After the selection the frame record is built (`:1190-1193`) and read word by word; a cancel in FETCH_WAIT is honoured at each acknowledge (`:1346-1357`). In SEND `o_tx_frame_valid_bus` is high and the record is not changed; a cancel there is latched in `reg_late_cancel` and the CSR cancel bit is cleared (`:1380-1383`), the request stays. After `i_tx_frame_ready_bus` the state is RESULT. Success: buffer done, request cleared (periodic TT buffers keep it), event type 10 if a late cancel was seen (`:1448-1450`). Error: late cancel -> cleared as cancelled, `cdn` set, `fail` not set, no retry; otherwise the per-buffer error-retry rule (RI-59). Arbitration loss: the same frame is offered again (state SEND, `:1536-1538`) unless a late cancel is pending or `dar` is set, when the request is cleared as cancelled. The BSP accepts a frame only when not INIT/bus-off and, for ordinary frames, in IDLE/INTEG/INTERM/SUSP (`bsp:553-568`); until then the Tx handler holds SEND with the cancel latched (F-42). A cancel arriving for a buffer other than the active one is only handled when the handler is back in IDLE (`:1137-1153`). Because the CSR cancel bit is cleared only when `req` is set (scan condition `req & creq`) a cancel written for a buffer that has no request, or whose request just ended, stays set in the CSR and cancels the next request of that buffer at once (PB-29). `reg_late_cancel` is cleared in IDLE (`:1097`).
- Expected: Cancel before the frame record is committed to `o_tx_frame_valid_bus` clears request and reports cancellation; once valid, the record is stable and cancel is late; success despite cancel writes event type 10; arbitration loss without retry decision from TXH (REQ-MSG-007, DEC-091).
- Result: `issue`
- Related: PB-29, F-42
- Reqs: REQ-MSG-007, REQ-MSG-016
- VN: Điểm commit (valid lên là hủy muộn), event type 10 và quyết định thử lại sau mất phân xử đúng DEC-091; lỗi: bit cancel gán cho buffer không có request vẫn nằm trong CSR và hủy request kế tiếp (PB-29).

### RI-59 Retransmission limit per buffer, arbitration loss, DAR

- Scope: HDS 10.12.6, REQ-MSG-018 (DEC-029, DEC-091, DEC-181)
- RTL: `m_canfd_txh.sv:923-944` limit decode, `:1474-1514` error branch, `:1516-1539` arbitration loss, `:1060-1068` counter clear
- Behaviour: The limit comes from the RTL field `header1[26:24]` of the active element: 0 = `retry_max` of `cfd_txr_cfg` (0 means unlimited, `w_retry_limit_finite`, `:927-928`), 1 = 0 retries, 2..6 = 1, 2, 3, 7, 15, 7 = unlimited (`:930-939`). The 8-bit per-buffer counter `reg_retry_count[idx]` (`:236`) increments only on a protocol-error result when no limit is hit (`:1508-1510`); the test `count+1 > limit` in 9 bits (`:941-944`) gives: limit 0 -> first error is final, limit 1 -> second error is final. `dar` sets the hit condition (`:941`) so a single error ends the request with `cdn` and `fail`, and `5'b10001` with `dar` ends it with `cdn` only (BSP delivers cancel instead of arb_lost when `dar`, `bsp:1891-1893`). Final failure clears the request, sets `cdn` and `fail`, no `done` (`:1495-1507`). The counter is cleared when the request falls, when it is cancelled or completed, and keeps its value while other buffers are sent (array per buffer). Arbitration loss does not touch the counter (`:1516-1539`). The Message RAM fault before SOF clears the request and sets `cdn` without `fail` and without TEC change (nothing is sent). INIT during a frame returns an error result (`bsp:1989`) which counts as an error attempt (not analysed further).
- Expected: Own limit and counter per buffer, `dar` priority, arbitration loss not counted, late cancel overrides retry, RAM fault = cancellation without `fail` (REQ-MSG-018).
- Result: `pass`
- Related: none
- Reqs: REQ-MSG-018, REQ-MSG-007
- VN: Giới hạn retry theo từng buffer (RTL 0..7), bộ đếm riêng, dar ưu tiên, mất phân xử không tính vào bộ đếm và lỗi RAM trước SOF chỉ set cdn đều đúng REQ-MSG-018.

### RI-60 Tx event FIFO (TXE) and loss when full

- Scope: HDS 9 (Tx event element), 10.12.5 step 6, 10.12.9, REQ-MSG-008, REQ-MSG-017 (DEC-028; TEST-017, TEST-044)
- RTL: `m_canfd_txh.sv:787-804` space and pop, `:1079-1089` fill update, `:1433-1459` event start, `:1547-1592` event writes
- Behaviour: With EFC set and `PARA_CANFD_TXEVT_EN=1` the success branch checks `w_event_space` (config valid, `fill &lt; num` or a pop in the same clock, `:802-803`); no space -> `txe_lst` (and `txe_ful` when full) and the frame stays finished (`:1434-1438`); out-of-range event address -> `txe_lst` and `ram_flt` (`:1440-1444`); otherwise three words are written in the order word 0 (identifier as Tx word 0), word 1 (event type 01/10, FDF/BRS/DLC original, marker 8 or 16 bits), word 2 (transmit timestamp) at `start + pidx*3` and only after the third acknowledge `txe_new`, `pidx` wrap at `num-1`, watermark and full events are raised (`:1572-1590`). An error in a write sets `txe_lst`/`ram_flt` and does not advance `pidx`. The software acknowledge (`ack_go/ack_idx`) frees `ack_idx-gidx+1` entries when `ack_idx<num` and the count does not exceed `fill` (`:792-799`) and moves `gidx` (`:1080-1084`). The fill update (`:1086-1089`) has two branches, "pop without push" and "push without pop"; when the third event word is acknowledged in the same clock as a multi-entry acknowledge, neither branch fires and `fill` is not updated: it keeps the old value although `pidx` and `gidx` both moved, i.e. it ends `pop_count-1` too high (PB-23), a status error that is never repaired until the soft reset. With a single-entry acknowledge the unchanged value is correct by chance. The next frame is only scanned after the three event writes (F-44).
- Expected: One Tx event element per successful frame with EFC; FIFO status like an Rx FIFO (fill, put, get, full, watermark, lost); full FIFO loses the event and sets `txe_lst`, the frame is sent anyway.
- Result: `issue`
- Related: PB-23, F-44
- Reqs: REQ-MSG-008, REQ-MSG-017
- VN: Ghi event 3 từ, type 01/10, mất event khi đầy và set txe_lst đúng; nhưng khi ack nhiều entry trùng chu kỳ push thì `fill` không được cập nhật (PB-23).

### RI-61 Trigger-transmit buffers

- Scope: HDS 10.12.7, REQ-MSG-009, REQ-MSG-019 (DEC-030, DEC-069; TEST-033, TEST-044, COV-010)
- RTL: `m_canfd_txh.sv:574-576,595-611,1073-1076,1304-1312`
- Behaviour: A TRTX buffer (header1 bit 22) with `PARA_CANFD_TRTX_EN=1` becomes cached and `reg_confirmed` is set only if the confirm bit was already 1 (`:1308-1310`); until then it is not a candidate (`:576`) and does not block other buffers (the candidate tree skips it). The data request vector is `req & cached & trtx & ~confirmed & ~conf` for every such buffer (`:605-607`, not only the "next valid candidate"). A confirm sets `reg_confirmed` and the hardware clears the CSR confirm bit through `reg_confirm_clear_pending` (`:1073-1076`), which repeats until the bit is seen low; a confirm given before the request is dropped in effect because `reg_confirmed` is cleared while the request is low and by caching (`:1060-1068`). No timeout exists. With TRTX_EN=0 all buffers count as confirmed and the data-request vector is 0. After success and cancel the confirmed flag is cleared; an error retry keeps it.
- Expected: Data request raised for a requested, unconfirmed TRTX buffer, no blocking of other buffers, sent only after confirm, no timeout.
- Result: `pass`
- Related: F-37
- Reqs: REQ-MSG-009, REQ-MSG-019
- VN: Buffer trigger-transmit chỉ được gửi sau khi confirm, không chặn buffer khác và không có timeout; câu chữ "next valid candidate" của REQ-MSG-009 khác với 10.12.7 (F-37).

### RI-62 Parameter extremes: TXBUF_MAX, RXBUF_MAX, RXF_MAX, TXE_MAX, RXFIFO_NUM, MRAM_AW

- Scope: HDS section 8, REQ-MSG-020 (DEC-032; TEST-030), REQ-PARAM-002
- RTL: `m_canfd_txh.sv:216-247,382-441,552-592`; `m_canfd_rxh.sv:51-53,271-273,572-577,799-811`; `m_canfd_top.sv:924-925,1150,2260-2261,3002-3005`; `m_canfd_mram.sv:231`
- Behaviour: Tx arrays (headers, parity, cache valid, retry counters, late cancel) are sized by `TXBUF_MAX`; all loops and the candidate tree stop at `TXBUF_MAX`; with `TXBUF_MAX=1` and `2` the index vectors are 1 bit wide. The Rx generation memories are sized `RXF_MAX` and `RXBUF_MAX` (min 1), the index/fill registers are fixed 6/7 bits whatever `RXF_MAX` is, and the FIFO 1 state (`gidx/pidx/fill`, generation array) is still declared when `RXFIFO_NUM=1` although its outputs are forced to 0 and no frame can be stored in it (synthesis may or may not remove it, F-41). Section numbers above the parameter are refused: Rx `num > RXF_MAX` counts as lost (`rxh:771`), buffer index `>= RXBUF_MAX` drops (`rxh:830`), `ded+fifo > TXBUF_MAX` rejects Tx requests (`txh:630-631`), `txe num > TXE_MAX` loses events (`txh:800-801`). `MRAM_AW` only narrows `o_mram_addr`; addresses are checked on 32 bits before truncation (RI-48). The CSR and the top do not mask the request, cancel and confirm registers (32 bits, `top:924-925,3002-3005`); a request bit above `TXBUF_MAX` is never serviced, never cleared (the scans and the soft-reset loops stop at `TXBUF_MAX`, `txh:403,426,1119`) and keeps `reg_txreq_pend_bus = |req` (`top:1150`) high, which blocks the sleep request of the power controller (PB-27). `TXH_PIPE_STAGES` other than 0..2 builds a generate branch that never selects a candidate (`txh:734-737`), and no `$error` is used anywhere in `rtl/` although REQ-PARAM-002 asks for elaboration checks (F-38).
- Expected: Logic and state of buffers above the limit shall not exist; illegal parameter values stop elaboration (REQ-MSG-020, REQ-PARAM-002).
- Result: `issue`
- Related: PB-27, F-38, F-41
- Reqs: REQ-MSG-020
- VN: Mảng Tx/Rx được co theo tham số, nhưng bit request của buffer vượt TXBUF_MAX vẫn tồn tại trong CSR và chặn sleep (PB-27), không có $error cho tham số sai (F-38) và logic FIFO 1 không bị loại khi RXFIFO_NUM=1 (F-41).

### RI-63 Tx element format and the CDC frame bundle (Tx direction)

- Scope: HDS section 9, REQ-MSG-002 (Tx), REQ-MSG-021 (Tx), REQ-MSG-010 (Tx element read before SOF)
- RTL: `m_canfd_txh.sv:762-785,1186-1193,1318-1370`
- Behaviour: Word 0 of the bundle is the Tx word 0, word 1 is the Tx word 1 with the DLC replaced by the DLC actually sent, words 2 and 3 are zero (`reg_tx_frame &lt;= '0` then words 0 and 1 are loaded, `:1190-1193`), payload words are written at internal word 4 onward from Message RAM word `base+2+n` (`:1359`, `:833`). Number of data words: the DLC bytes, limited to the element data size (`words_cfg - 2`)*4 and `PARA_CANFD_DATA_MAX`; a truncated frame is sent with the largest DLC that fits (`f_max_dlc`), the classic DLC>8 is sent as 8 (`:769-772`), RTR frames fetch no data (`:773-774`). The Tx event keeps the original DLC (word 1 uses `reg_active_header1`). The element is read completely (header words at cache time, data words in FETCH) before the frame is offered, so the first bit is only sent after the whole element was read (REQ-MSG-010). Each fetched data word is stored with all 32 bits from the RAM (`:1359`), so bytes of the last word beyond the DLC are not zero, although the HDS says all unused payload bytes are zero (F-40); the bit-level frame engine uses only the DLC bytes.
- Expected: Four metadata words (word 2, 3 zero) then payload from word 4; unused payload bytes and words zero (REQ-MSG-021).
- Result: `issue`
- Related: F-40
- Reqs: REQ-MSG-021, REQ-MSG-002, REQ-MSG-010
- VN: Bundle Tx có word 0/1 là header, word 2/3 bằng 0 và payload từ word 4 đúng; nhưng byte thừa trong word cuối của payload không bị xóa về 0 như REQ-MSG-021 yêu cầu (F-40).

### RI-64 TXH normal-arbitration pipeline (PARA_CANFD_TXH_PIPE_STAGES 0, 1, 2)

- Scope: HDS 10.12.5 / 10.12.12, REQ-MSG-006, REQ-MSG-016
- RTL: `m_canfd_txh.sv:678-738`
- Behaviour: Stage 0 uses the combinational selection of the current inputs. Stage 1 registers the winner and a signature of every input that can change the result (request, cancel, TRTX confirm, periodic, cache valid, confirmed, section numbers, `gidx`, element size, start, `qmode`, `exp_en`, `prio_mode`, key parity flags, `:692-696`; its width `168 + 3*TXBUF_MAX` matches the concatenation); the winner is accepted only when the handler is idle, the gates are open and the signature at the output equals the one captured (`:713-714`). Stage 2 also registers the FIFO head and needs two matching clocks (`:730-731`). Every non-IDLE clock clears `w_run`, so the first IDLE clock after a frame never has a valid winner (1 or 2 extra clocks of latency by design). The speculative stages do not issue a RAM request or consume a request; headers do not change in IDLE. A value above 2 builds `w_normal_candidate = 0` (no Tx at all) without a message (F-38). The cancel-versus-start order is the same as without pipeline because a changed cancel bit changes the signature.
- Expected: Same arbitration result for every stage count; no stale winner is accepted.
- Result: `pass`
- Related: F-38
- Reqs: REQ-MSG-006, REQ-MSG-016
- VN: Pipeline TXH 0/1/2 stage cho cùng kết quả vì kết quả chỉ được dùng khi chữ ký đầu vào không đổi; chỉ cần thêm kiểm tra tham số ngoài 0..2 (F-38).

### RI-65 DMA request/acknowledge, both handshake modes

- Scope: HDS 10.14.1-10.14.4, REQ-IF-008..REQ-IF-012 (DEC-041..DEC-044), PARA_CANFD_DMA_HS 0/1
- RTL: `m_canfd_dma.sv:79-103` conditions, `:148-172` flush timer, `:175-215` request FSM, `:219-294` safety options; `m_canfd_top.sv:2127-2158`
- Behaviour: Four channels (Rx0, Rx1, Tx free space, Tx event). The request (`reg_dma_req`) rises when the channel is enabled, the level condition holds (fill != 0, Tx free != 0) and, in burst mode, the fill has reached `wm` or the flush flag is set (`:88-94`); it is a register output and is held until the acknowledge. Pulse mode (HS=0): `ack` while the request is high drops it and sets `reg_wait_service`; the request stays low until the get index changes or the fill decreases (Tx: put index changes or free decreases) relative to the snapshot taken when the request rose (`:95-102,186-209`), so the same element is not served twice. Four-phase mode (HS=1): after the acknowledge `reg_wait_ack_low` is set and a new request can only rise after the acknowledge is low again (`:189-194,198`). An acknowledge while the request is low is ignored (only the request-high case is decoded), and a soft reset clears request, wait flags and flush counters (`:180-183`). The flush counter counts one step per 64 clocks while `0 < fill < wm` in burst mode and sets the flush flag at `dma_to` steps; `dma_to=0` turns it off; reaching `wm` or a service restarts it (`:153-171`). A burst channel with `wm=0` never requests (watermark disabled). RXFIFO_NUM=1 leaves channel 1 idle because its fill is forced to 0. The snapshot registers have no reset (used only while `reg_wait_service` is set after a snapshot). SM-14/SM-16 options are separate generates. No defect found.
- Expected: Level request until acknowledge, status-confirmed re-arm, four-phase rule in level mode, flush timeout, ignore acknowledge without request, soft-reset clear.
- Result: `pass`
- Related: none
- Reqs: REQ-IF-008, REQ-IF-009, REQ-IF-010, REQ-IF-011, REQ-IF-012
- VN: DMA hoạt động đúng cho cả hai chế độ ack (xung và 4-phase), có re-arm theo trạng thái và flush timeout; không thấy lỗi.

### RI-66 Tx pause, fault address, timestamps

- Scope: HDS 10.12.10 (pause), 10.11.6 (fault address), REQ-MSG-008/002 (timestamps)
- RTL: `m_canfd_txpause.sv:36-50`, `m_canfd_faddr.sv:33-44`, `m_canfd_ts.sv:80-140`
- Behaviour: The Tx pause counter loads 5 on an own successful transmission when `tx_pause` is set (`txpause:42`) and counts down once per sample point; the permission is high at 0, so the next start waits 3 intermission bits plus two bit times. The fault-address latch gives priority to the Message RAM, then Rx handler, then Tx handler and keeps the low 16 bits (`faddr:37-41`); a coincident fault of two sources keeps only the higher-priority address. The time stamp captured at the SOF sample point of a received or transmitted frame goes into word 2 of the Rx element and into word 2 of the Tx event; the stamp is 0 with `TS_EN=0` and the upper 16 bits are 0 with `TS_W=16` (`ts:92-101`). No defect found for these parts.
- Expected: Pause of two bit times after the intermission, fault address of the latest fault, SOF time stamp in Rx element and Tx event.
- Result: `pass`
- Related: none
- Reqs: REQ-MSG-002, REQ-MSG-008
- VN: Tx pause, chốt địa chỉ lỗi và timestamp SOF cho element Rx/Tx event đúng; không thấy lỗi.

### RI-67 APB register interface (REQ-IF-001)

- Scope: APB4 completer in m_vlsit_csr_canfd with the m_canfd_wprot filter in front of it
- RTL: rtl/csr/m_vlsit_csr_canfd.sv:2173-2175, 2212-2217, 2223-2338, 2453-2485, 6788-7116; rtl/m_canfd_wprot.sv:194-227
- Behaviour: FACT. PARA_ASYNCHRONOUS=0, so clk_apb = clk_reg = i_clk_bus. The SETUP cycle captures address, data and strobe; rd_en/wr_en are active one cycle later and reg_pready is a flop that rises in the third cycle. w_apb_slverr = slverr_en & (protection fail | |paddr[1:0] | (~&pstrb & pwrite)) and is loaded into the reg_slverr flop in SETUP. The write decode compares the full 16-bit address, so only exact registers are written. The read mux has default w_rdata_nxt = 0, so a reserved offset reads zero and a write to it has no decode term. PRDATA is a flop captured on rd_en. The top ties i_slverr_en=1 and i_protect_en=0, so the pprot check is inactive.
- Expected: PREADY after the generated wait states; reserved offset reads 0 and is ignored; partial or unaligned write gives PSLVERR.
- Result: pass
- Related: F-56
- Reqs: REQ-IF-001
- VN: Giao diện APB4 đúng yêu cầu: reserved offset đọc về 0, write lệch địa chỉ hoặc strobe một phần trả PSLVERR, PRDATA đi qua register.

### RI-68 Message RAM master (REQ-IF-002)

- Scope: m_canfd_mram request arbiter and external RAM port
- RTL: rtl/m_canfd_mram.sv:158-178, 181, 219-231, 302-482
- Behaviour: FACT. o_mram_req = (reg_mram_state == WAIT_ACK) and o_mram_we/addr/wdata come from reg_active_*, which are loaded only in IDLE when a client is granted, so they are stable for the whole WAIT_ACK state. o_mram_be is 4'b1111 in WAIT_ACK and 0 otherwise. i_mram_ack, rdata and the ECC flags are sampled only in the clocked block (lines 389-430) into reg_*_ack/rdata registers, so no combinational path leads from i_mram_ack to an output. After an ack the FSM goes through a BUBBLE state (line 470-474), so the port is idle for one full BUS cycle before the next request. An address above MRAM_AW is rejected in IDLE with an error ack and no RAM request (lines 354-378). With the optional watchdog the request is dropped after the limit without an ack (lines 431-461), see PB-36.
- Expected: request, address, data, byte enables stable until ack; read data valid with ack; no combinational path from ack; next request only after the previous ack.
- Result: pass
- Related: PB-36
- Reqs: REQ-IF-002
- VN: Giao diện message RAM giữ req/addr/wdata ổn định đến khi có ack, không có combinational path từ i_mram_ack ra output, và có một chu kỳ BUBBLE giữa hai request.

### RI-69 DMA requests (REQ-IF-003, IF-008 to IF-012)

- Scope: m_canfd_dma, four channels (Rx0, Rx1, Tx, Tx event) and their wiring in the top
- RTL: rtl/m_canfd_dma.sv:148-215, 221-294; rtl/m_canfd_top.sv:2127-2158
- Behaviour: FACT. Each channel has w_req_condition = enable & level & (~burst | threshold_met | flush). Single service uses fill != 0 (Tx: free != 0, top.sv:2137); burst uses wm != 0 and fill >= wm; the Tx channel has burst tied to 0 (top.sv:2138). A priority chain (lines 175-215) gives: ack while req is high drops req and sets wait_service (and wait_ack_low in HS mode); wait_service clears only when the index changed or fill decreased (the snapshots taken when req rose); a new request rises only when none of these flags is set, so req stays low at least one BUS clock after the ack. An ack while req is low changes nothing. i_soft_reset clears req, the wait flags and the flush timer. The flush timer counts steps of 64 BUS clocks, restarts after service and is off for dma_to=0. o_req is a flop. i_dma_ack_* is sampled without a synchronizer (ASM-018 says BUS-synchronous; SDC line 13 gives it a CLK_BUS input delay). Index, fill and free values come from rxh/txh and were not re-derived.
- Expected: requests rise on the service condition, stay until ack, fall for at least one clock; snapshot-based re-arm; level four-phase ack with DMA_HS=1; flush timer; Tx event channel same rules.
- Result: pass
- Related: PB-34
- Reqs: REQ-IF-003, REQ-IF-008, REQ-IF-009, REQ-IF-010, REQ-IF-011, REQ-IF-012
- VN: Logic DMA khớp mô tả: request giữ đến ack, hạ ít nhất một clock, re-arm theo snapshot index/fill, flush timer 64 clock; chỉ phần gating theo DMA_EN bị sai (PB-34).

### RI-70 Interrupt lines and injection (REQ-IF-004)

- Scope: m_canfd_irq
- RTL: rtl/m_canfd_irq.sv:105-125; rtl/m_canfd_top.sv:2161-2195
- Behaviour: FACT. The injection edge detect of the main bank, the TT bank and the TDC bit is ANDed with LPARA_INJ_ON, so with PARA_CANFD_IRQ_INJ_EN=0 the written injection bits create no event, while the hardware event inputs still set the raw flags through o_*_raw_hw_we. o_irq_sts = i_irq_raw & i_irq_en; line select splits the causes into w_irq0_causes and w_irq1_causes; o_irq_0/1 = line_en & (OR of the selected causes | TDC cause). The raw flags are CSR registers cleared by software write of one and by the soft-reset mask. Both interrupt outputs are therefore a combinational AND-OR of CSR flops (line 124-125), not flops.
- Expected: two level lines, per-flag enable and line select, set by event or injection, cleared by write one; with IRQ_INJ_EN=0 no injection event.
- Result: pass
- Related: F-51
- Reqs: REQ-IF-004
- VN: Hai đường interrupt, enable, line select và injection (bị chặn khi IRQ_INJ_EN=0) đúng yêu cầu; chỉ riêng việc o_irq_0/1 là combinational được ghi ở F-51.

### RI-71 CAN transmit and receive pin (REQ-IF-005)

- Scope: m_canfd_bsp transmit register, m_canfd_pwr pin muxes, receive synchronizer in the top
- RTL: rtl/m_canfd_bsp.sv:767, 1718-1730; rtl/m_canfd_pwr.sv:143-145; rtl/m_canfd_top.sv:1366-1374, 2370-2406
- Behaviour: FACT. reg_tx_bit_sent resets to 1, is forced to 1 when INIT is set or the CDC is not ready, and otherwise loads w_tx_bit_nxt at the transmit point. o_can_tx of bsp is reg_tx_bit_sent | lbk_int, so internal loopback keeps the pin recessive. m_canfd_pwr passes it through o_can_tx = bus_sel_eff ? 1 : i_can_tx. The receive pin goes through the pair mux of m_canfd_pwr (line 143) into u_canfd_sync_bit_rx, a two-stage synchronizer with reset value 1 (recessive). INFERENCE: recessive while the node does not transmit depends on w_tx_bit_nxt (bsp, another group); only reset, INIT and not-ready were derived here.
- Expected: o_can_tx recessive in reset, INIT and idle; i_can_rx synchronized to the CAN clock.
- Result: pass
- Related: F-51
- Reqs: REQ-IF-005
- VN: o_can_tx về recessive khi reset, INIT hoặc CDC chưa ready, và i_can_rx đi qua synchronizer hai tầng có reset value 1.

### RI-72 Redundant bus pair (REQ-IF-006)

- Scope: m_canfd_pwr
- RTL: rtl/m_canfd_pwr.sv:140-145, 283-288
- Behaviour: FACT. reg_bus_sel loads i_bus_sel_cfg only when INIT is set or (bus idle and no frame active) (line 286-287). w_bus_sel_eff = reg_bus_sel only when PARA_CANFD_RED_EN != 0, otherwise 0, so pair A is the only pair without the option. The active pair drives o_can_tx or o_can_tx_b; the other output is constant 1 (recessive); o_can_rx selects i_can_rx or i_can_rx_b, so the inactive receive input is ignored. The mux sits in front of the receive synchronizer; the CDC review of 2026-12-08 (F-07) waived the possible glitch at a bus_sel change. No automatic failover exists.
- Expected: second pair, register-selected, changed only in INIT or at idle; inactive tx recessive; inactive rx ignored.
- Result: pass
- Related: none
- Reqs: REQ-IF-006
- VN: Cặp bus dự phòng chỉ đổi trong INIT hoặc khi bus idle, đầu ra không active luôn recessive và đầu vào không active bị bỏ qua.

### RI-73 Transceiver enable (REQ-IF-007)

- Scope: m_canfd_pwr o_trcv_en
- RTL: rtl/m_canfd_pwr.sv:146-149, 200-205; rtl/m_canfd_top.sv:2397
- Behaviour: FACT. o_trcv_en = (state == NORMAL | SLEEP_PEND | RESTART) & (i_trcv_on | i_trcv_auto). The state is a 3-bit binary register (values 0 to 4, pwr.sv:19-23) in the CAN domain; i_trcv_on and i_trcv_auto come from the CAN-domain configuration snapshot. The signal is not used asynchronously by the IP and has no input pin in its cone, but it is a decode of several flops and not a flop. During the transition 3 to 4 (011 to 100) all three bits change, so a short glitch is possible in principle; the glitch value 000 or 111 maps to NORMAL (1) or undefined (0).
- Expected: o_trcv_en is a register output in the CAN domain.
- Result: issue
- Related: F-51
- Reqs: REQ-IF-007
- VN: o_trcv_en nằm trong miền CAN nhưng là combinational decode của state register chứ không phải flop, nên chưa đúng chữ của yêu cầu.

### RI-74 Reset architecture (REQ-RESET-001, REQ-RESET-002)

- Scope: m_canfd_rst, CDC readiness, reset values of the pins and INIT
- RTL: rtl/m_canfd_rst.sv:51-124; rtl/m_canfd_cdc.sv:362-378, 385-386, 447-449; rtl/m_canfd_sync_hsk.sv:67-105; rtl/m_canfd_sync_bit.sv:36-47
- Behaviour: FACT. w_rst_n_any = i_rst_n_can & i_rst_n_bus feeds two m_vlsit_rst_sync instances (type 2, asynchronous assertion and synchronous release), one per clock, so either pin resets both domains at once and no assertion-skew bound is needed (the hardening of RDC F-01 is in the RTL). Local deassertion sets a local-ready flop; the peer ready crosses through m_canfd_sync_bit; o_ready_can/bus are flops that rise only when the local release and the peer ready are both true. Handshakes (sync_hsk), the FIFO write enable and the configuration snapshot use i_cdc_ready_*; the o_rx_frame_valid_bus output is gated by ready. ctrl.init resets to 1 and reg_tx_bit_sent to 1. INFERENCE: o_trcv_en stays low until the first INIT snapshot because reg_cfg_can is only loaded when ready (cdc.sv:367-370). The event synchronizers (m_vlsit_event_sync) are not gated by ready; the RDC report accepts this because both domains reset together.
- Expected: async assertion, synchronized release per domain; either pin resets both; ready exchange; CAN stays blocked until both ready.
- Result: pass
- Related: none
- Reqs: REQ-RESET-001, REQ-RESET-002
- VN: Reset kiến trúc đúng DEC-182: AND của hai chân đi vào cả hai reset synchronizer, ready trao đổi hai chiều và CDC bị chặn đến khi cả hai miền ready.

### RI-75 Software reset of the message handling side (REQ-RESET-003)

- Scope: m_canfd_rst FSM, rxh/txh/dma/irq reaction to the pulse
- RTL: rtl/m_canfd_rst.sv:100-102, 127-148; rtl/m_canfd_top.sv:1163-1180, 1839, 1937-1938, 2115, 2134, 2166, 3404-3405; rtl/m_canfd_rxh.sv:459, 601-612; rtl/m_canfd_txh.sv:698-699, 901, 1031-1032, 1098-1118
- Behaviour: FACT. FSM IDLE to DRAIN on i_srst_req_bus; DRAIN to PULSE when i_rx_fifo_empty_bus && i_tx_hsk_idle_bus; PULSE (one clock, also the done) back to IDLE. The top connects i_rx_fifo_empty_bus to the CDC FIFO-empty only (top.sv:1175, 1244) and i_tx_hsk_idle_bus to m_canfd_txh o_idle_bus (top.sv:1176). m_canfd_rxh o_idle_bus (top.sv:1848) is used only in w_bus_quiet (top.sv:3404). The txh receives the pulse, the busy level (blocks new work) and keeps the pulse in reg_srst_pend until it is idle (DEC-141). The rxh receives only the one-clock pulse and reacts only in its IDLE state (rxh.sv:601); in any other state the pulse is ignored. The rxh has no busy input, so it keeps taking and storing frames while the FSM drains. The DMA, irq and ts blocks take the pulse directly and are reset in that clock.
- Expected: HDS 10.10: during busy the Rx handler drains and discards frames; the pulse is issued when Rx FIFO empty AND rxh idle AND Tx idle; the handlers are then reset.
- Result: issue
- Related: PB-33
- Reqs: REQ-RESET-003
- VN: Soft reset thiếu điều kiện rxh idle trong DRAIN và rxh bỏ qua xung reset khi không ở IDLE, nên có thể báo done mà Rx index/fill chưa được xóa (PB-33).

### RI-76 Option parameters remove their logic (REQ-PARAM-001)

- Scope: use of each PARA_CANFD_*_EN parameter in the hierarchy
- RTL: rtl/m_canfd_top.sv:1414, 1434, 2127-2158, 2135, 2269, 2439, 2620-2627; rtl/m_canfd_tt.sv:376, 529, 752; rtl/m_canfd_txh.sv:679-730; rtl/m_canfd_irq.sv:116-120
- Behaviour: FACT (grep and read). Removed or gated by generate: TS (+TS_W, TS_EXT), TOUT, PN (m_canfd_pn gen_pn_enabled), RED (pwr w_bus_sel_eff), TXEVT, TRTX, RTR, FD, RXBUF_MAX, RXFIFO_NUM, IRQ_INJ. Not removed: TDC_EN is used only for the read-only flag cfd_feat0.tdc_en (top.sv:2627); m_canfd_tdc is always instantiated (top.sv:1414) and w_tdc_ena_eff (top.sv:1434) does not use TDC_EN or FD_EN. DMA_EN is not passed to m_canfd_dma; it only feeds the flag (top.sv:2620), the safety feature mask (top.sv:232) and u_safe; u_dma is driven by the software enable bits (top.sv:2135), so DMA requests can still rise with DMA_EN=0. TT_EN only idles i_tt_en and a few gated signals inside m_canfd_tt (tt.sv:376, 529, 752); m_canfd_tt and the TT trigger FIFO of the CDC stay built. SYN.md:145 reports 1018 flops in u_tt when TT is off in the hierarchical run and 594 flops in u_tdc, 126 in u_dma (SYN.md:140-181). The CSR registers of disabled features stay in the map as expected.
- Expected: each option 0 removes its logic, ties its outputs low, leaves no state.
- Result: issue
- Related: F-48, PB-34
- Reqs: REQ-PARAM-001
- VN: Tám option bị loại đúng, nhưng TDC_EN, DMA_EN và TT_EN không loại logic và DMA_EN=0 vẫn cho phép o_dma_req_* lên theo bit enable của software.

### RI-77 Illegal parameter rejection (REQ-PARAM-002)

- Scope: all 47 parameters of m_canfd_top against HDS section 8
- RTL: rtl/m_canfd_top.sv:1-420 (parameters and ports); none (no check exists)
- Behaviour: FACT. grep finds no $error, $fatal, $warning or $info in rtl/*.sv. slang 12.1 with VLSIT_SYNTHESIS and -G overrides (work/illegal/summary.json): 39 illegal values were tried. 34 elaborated with 0 errors and 0 warnings, among them TT_L2_EN=1 without TT_EN, TS_W=0/24/64, TXBUF_MAX=33, PN_NUM=9, MRAM_AW=7/15, RXHOLD_DEPTH=3, DATA_MAX=10/128, SAF_LEVEL=3, RXF_MAX=1/65, TXE_MAX=0/33, TRIG_NUM=0/65, DMA_HS=2, TXH_PIPE_STAGES=3, RXFIFO_NUM=0/3, FD_EN/DMA_EN=2, CELL_TYPE=2, TDC_EN not equal to FD_EN. 5 stopped only by accident with a range error: TXBUF_MAX=0, PN_NUM=0, RXHOLD_DEPTH=1 and 0, RXBUF_MAX=65. All legal extremes tried (TXBUF_MAX 1/32, MRAM_AW 8/14, PN_NUM 1/8, RXF_MAX 2/64, TXE_MAX 1/32, TT with TRIG_NUM 1/64, RXBUF_MAX 0/1/64, RXHOLD_DEPTH 2/4/16, DATA_MAX 8/20/24/48, TS_W 16, CFG-MIN with extreme sizes) elaborate with 0 errors. The 49 and 28 SELRANGE warnings are covered in RI-78. The extra parameter PARA_CANFD_TXH_PIPE_STAGES (0 to 2) is not in the HDS table.
- Expected: every illegal combination of HDS 8 stops elaboration with $error in a generate-if.
- Result: issue
- Related: F-47, F-50, PB-35
- Reqs: REQ-PARAM-002
- VN: Không có kiểm tra $error nào trong RTL; 34 trong 39 giá trị sai vẫn elaborate im lặng, 5 giá trị dừng chỉ do lỗi range ngẫu nhiên.

### RI-78 SELRANGE lint warnings in the generated CSR (lint evidence)

- Scope: 28 Verilator SELRANGE warnings (49 when PN_NUM=1 and RXBUF_MAX=0) in m_vlsit_csr_canfd.sv lines 6872-7076
- RTL: rtl/csr/m_vlsit_csr_canfd.sv:6788-7116
- Behaviour: FACT. The read mux for each of the 7 PNF groups has terms of the form (COUNT > k) && (COUNT <= MAX_COUNT) guarding w_cfd_pnf_*_value[k], while the arrays are declared [PARA_CFD_PNF_*_COUNT-1:0]. With the default count 4, the indexes 4 to 7 of 7 groups give 28 warnings; with count 1 the indexes 1 to 7 give 49. COUNT is a parameter, so the guard is a constant false for every index above COUNT-1 and the branch is never evaluated; the read falls to the default w_rdata_nxt = 0. The write decode generate loops are bounded by COUNT. Verilator warns because it checks the select before it prunes the dead branch. INFERENCE: a synthesis tool prunes the constant-false branch; slang reports 0 warnings in all 21 configurations (logs/lint/summary.json).
- Expected: warnings are either real index errors or benign dead branches.
- Result: pass
- Related: F-49
- Reqs: REQ-RTL-001
- VN: 28 (hoặc 49) cảnh báo SELRANGE là nhánh chết dưới điều kiện hằng số sai do generator tạo ra, không phải lỗi index thật.

### RI-79 RTL design rules (REQ-RTL-001)

- Scope: all hand-written RTL under the VLSIT RTL Design Rules v2 and later rules
- RTL: rtl/m_canfd_bsp.sv:520; rtl/m_canfd_apbchk.sv:54; rtl/m_canfd_e2e_sig.sv:28; rtl/m_canfd_pn.sv:125; rtl/m_canfd_top.sv:192
- Behaviour: FACT. The rule check run on the current RTL in this review (logs/rule_check_rtl.md) ends with FAIL: 266 ERROR rows. By rule: COM-13 180 (130 of them in m_canfd_bsp.sv, two statements assigning one signal in one always_comb), NAM-TBL 31 (state named o_* instead of reg_*), CMT-05 15, FIL-06 9, PAR-01 7, FIL-01 6, COM-11 5, NAM-07 3, COM-07 3, R-019 2, FIL-05 2, ARI-05 2 (remainder operator at bsp.sv:705 and pn.sv:125), HIE-01 1, SEC-8.1 1. 10 rows are in the generated CSR and 8 in the generated .svh, which REQ-RTL-001 exempts; the rest are in hand-written files. The project LINT.md Appendix A states FAIL (58 ERROR at the 2026-12-05 run) and "a rule-by-rule disposition is a separate task". The old reports lint/rtl_rule_report_*.md of 2026-11-10 say no failed rules, but they pre-date the rules added on 2026-12-05 and the last RTL commits. Verilator and slang lint have 0 errors in all 21 configurations after the waiver file.
- Expected: all hand-written RTL complies with the rules.
- Result: issue
- Related: F-52
- Reqs: REQ-RTL-001
- VN: Rule check trên RTL hiện tại báo FAIL với 266 ERROR (phần lớn COM-13 trong m_canfd_bsp), chưa có waiver hay disposition.

### RI-80 Output registering (REQ-RTL-002)

- Scope: the output ports of the IP (ports of the 50-port table)
- RTL: rtl/m_canfd_irq.sv:124-125; rtl/m_canfd_pwr.sv:143-149; rtl/m_canfd_mram.sv:219-223; rtl/m_canfd_safe.sv:224; rtl/m_canfd_top.sv:2192-2193, 3412-3416
- Behaviour: FACT. Flops drive directly: o_apb_pready, o_apb_pslverr, o_apb_prdata (csr), o_dma_req_*, o_clk_stop_ack (top.sv:3412), o_clkc_stop_ack, o_wake_req (pwr.sv:135), o_tt_time_mark/o_tt_sync_mark (tt.sv:559-560). Combinational functions of flops only: o_irq_0/1 (AND-OR of the CSR raw, enable, select flops), o_can_tx and o_can_tx_b (bus_sel mux and the OR with lbk_int), o_trcv_en (state decode), o_mram_req and o_mram_be (decode of the 2-bit state) and o_saf_err (OR of the status flops and the set strobes). No path from an input pin to an output pin was found: the APB inputs reach the CSR only through the wprot filter and are registered; i_mram_ack is registered; i_saf_inj goes through u_canfd_sync_bit_safinj. INFERENCE: the event inputs of o_saf_err (i_fault_event_bus) were not traced to every source module.
- Expected: every output is a register output; no input reaches an output combinationally.
- Result: issue
- Related: F-51
- Reqs: REQ-RTL-002
- VN: Không thấy đường combinational từ input ra output, nhưng o_irq_0/1, o_trcv_en, o_can_tx, o_mram_req và o_saf_err là hàm tổ hợp của flop chứ chưa phải register output.

### RI-81 Verification scope and CDC/SDC evidence (REQ-VER-001, REQ-VER-002, REQ-PD-001)

- Scope: verification environment, configuration coverage, SDC and synchronizer cells
- RTL: Makefile:17; constraints/m_canfd_top.sdc:6-39; rtl/m_canfd_sync_bit.sv:36-47; rtl/m_canfd_rst.sv:54-68; ../000_Common/rtl_lib/m_vlsit_afifo_cell_sync.sv:1-20
- Behaviour: FACT. The testbenches live in verification/ and the synthesis file list is rtl/filelist.f (Makefile:17). tb_sys_rand_big reads +SEED and prints it (tb_sys_rand_big.sv:261-274) and the AFIFO synchronizer model prints its seed at start; the other random tests were not read. SYN.md:327-329 says the min build is not simulated (the testbench node has no FD_EN, RXBUF_MAX or buffer-size defines) and fdlite/fdlite_d16 are not simulated; SYN.md:333 says saf2 with DCLS is not simulated; they are covered by lint and elaboration only. The SDC defines CLK_CAN 12.5 ns and CLK_BUS 10 ns, EXC-004 (line 26), EXC-005 on the two reset ports (line 31), and EXC-001 as set_max_delay -datapath_only 10 ns both ways plus hold false paths (lines 36-39), all naming ports or clocks only, and has no set_clock_groups. The earlier reviews' SDC finding (CDC F-02, RDC F-02) is closed in the current file; their RTL findings CDC F-01 (timestamp through status snapshot, top.sv:3037), F-04 (synchronizer u_canfd_sync_bit_safinj, top.sv:2413) and F-05 (reg_tx_permit_can, top.sv:3386-3396) are also closed. The synchronizers use VLSIT_CELL_SYNC_* cells under VLSIT_SYNTHESIS (confirmed for the reset synchronizers by the Verilator log names u_dont_touch_sync2ff; the Gray FIFO wrapper was not read). The 2 SYNCASYNCNET warnings of the reset synchronizer cell model are waived in the lint summary.
- Expected: verification outside the synthesis set with seeds recorded; CFG-FULL/MIN/TT/SAFE and extremes covered; SDC with asynchronous clock groups and EXC-001..005; library synchronizer cells.
- Result: issue
- Related: F-53, F-54, F-55, F-57
- Reqs: REQ-VER-001, REQ-VER-002, REQ-PD-001
- VN: SDC và synchronizer cell đúng HDS 17.1.3 nhưng không dùng clock group như chữ của REQ-PD-001; CFG-MIN và các build nhỏ chưa được mô phỏng.

### RI-82 Build resolution of the safety mechanisms (BUILD = EXPLICIT | PRESET & FEATURE)

- Scope: m_canfd_top and m_canfd_safe, all SAF_LEVEL values and the explicit PARA_CANFD_SAF_xx_EN options.
- RTL: `m_canfd_top.sv:221-233`, `m_canfd_safe.sv:86-116`, `m_canfd_safe.sv:167-172`
- Behaviour: FACT. The build vector is the explicit option bits OR-ed with the preset (level 1 = 0x080F: RAM, WDT, REG, LOCK, INJ; level 2 = 0x2FFF: bits 0..11 and 13, no DUP), the preset masked by the features TT_EN (bit 9) and DMA_EN (bit 10). The expression is duplicated in the top and in m_canfd_safe and both give the same result. SAF_LEVEL=3 gives preset 0 without any message. The safe module expands the build bits to the 14 flag positions (RAM twice) in the order of cfd_saf_sts, matching the DEC-141 fix.
- Expected: REQ-SAFE-004: single parameters OR-ed with the level preset; a mechanism not built leaves no logic.
- Result: pass
- Related: RI-83, RI-84
- Reqs: REQ-SAFE-004, REQ-SAFE-011
- VN: Việc tính BUILD từ preset và các tham số riêng lẻ trong top và safe là đúng và nhất quán, nhưng chỉ có ý nghĩa nếu các producer dùng cùng BUILD (xem RI-83).

### RI-83 Build parameter passed to the producers of RAM, WDT and CNT

- Scope: parameter wiring of m_canfd_mram and m_canfd_eml in the top, with SAF_LEVEL = 1 or 2.
- RTL: `m_canfd_top.sv:2041-2042`, `m_canfd_top.sv:1619`, `m_canfd_mram.sv:227`, `m_canfd_mram.sv:392-402`, `m_canfd_eml.sv:241`
- Behaviour: FACT. u_mram receives the raw PARA_CANFD_SAF_WDT_EN and PARA_CANFD_SAF_RAM_EN and u_eml the raw PARA_CANFD_SAF_CNT_EN, not LPARA_CANFD_SAF_BUILD[1], [0], [5]. All other producers (bsp, cdc, txh, tt, dma, clkmon, regpar, apbchk, dcls) use LPARA_CANFD_SAF_BUILD. With SAF_LEVEL=1 or 2 and the explicit options at 0, the safe module and cfd_feat0 report RAM, WDT and CNT as built and the enables are live, but m_canfd_mram never captures ECC events, never counts the watchdog and m_canfd_eml has no mirror. slang builds both cases with 0 errors (evidence/slang_ast_L2.log).
- Expected: REQ-SAFE-004: the preset selects the mechanisms (level 1 includes RAM and WDT, level 2 adds CNT) and a mechanism built shall work.
- Result: issue
- Related: PB-37
- Reqs: REQ-SAFE-001, REQ-SAFE-002, REQ-SAFE-004, REQ-SAFE-007
- VN: Với SAF_LEVEL 1 hoặc 2 các cờ RAM, WDT và CNT được báo là đã build nhưng producer nhận tham số thô nên không bao giờ phát sinh sự kiện.

### RI-84 Elaboration-time checks of illegal parameter combinations

- Scope: all of rtl/*.sv and rtl/csr/*.sv; the options TRG/DMA without the feature, SAF_LEVEL > 2, AUTO_MASK range, option values other than 0 or 1.
- RTL: `m_canfd_top.sv:120-262`, `m_canfd_top.sv:221-233` (no check present)
- Behaviour: FACT. A grep for `$error`, `$fatal`, `$warning` and `$info` over rtl and rtl/csr finds no match. slang elaboration with 0 errors and 0 warnings was obtained for: TRG_EN=1 without TT, DMA_EN=1 without DMA, SAF_LEVEL=3, AUTO_MASK=16384 (bit 14, outside the 14 mechanisms), AUTO_MASK=1 with RAM unbuilt, RAM_EN=2 (evidence/slang_*.log). The feature mask silently removes TRG/DMA from the preset only; for explicit options the mechanism is built with no producer behind it.
- Expected: HDS section 8 (illegal combinations), REQ-SAFE-004, DEC-051, DEC-054: elaboration shall stop.
- Result: issue
- Related: F-58
- Reqs: REQ-SAFE-004, REQ-SAFE-011
- VN: RTL không có bất kỳ kiểm tra elaboration nào nên các tổ hợp tham số không hợp lệ đều được build mà không báo lỗi.

### RI-85 Flag set, enable gating, o_saf_err and injection in m_canfd_safe

- Scope: m_canfd_safe for any build and enable combination, including SAF_INJ_EN = 0 and i_saf_inj_pin.
- RTL: `m_canfd_safe.sv:175-226`, `m_canfd_top.sv:2411-2418`, `m_vlsit_csr_canfd.sv:6411-6412`
- Behaviour: FACT. flag_en = build & (run_en | (AUTO_MASK & ~auto_off)); separate copies for the BUS and CAN domain. o_saf_err = |sts | |fault_set_nxt, so the output rises in the same cycle as the flag set. In the CSR the hardware set wins over a software w1c in the same cycle. Injection = (pin & build[11]) ? (inj_field & built flags) : 0; it is not gated by run_en, uses the BUS-side synchronised pin and cannot trigger the CAN local stop. With INJ not built the term is constant 0 and the register has no effect. After reset all flags are 0 and the enable copies are 0 unless AUTO_MASK, so there is no false alarm at start.
- Expected: REQ-SAFE-005: flag and reaction at the next clock edge in the detecting domain; injection only with INJ built.
- Result: pass
- Related: -
- Reqs: REQ-SAFE-005, REQ-SAFE-004
- VN: Đường set cờ, o_saf_err và cơ chế injection trong m_canfd_safe đúng theo REQ-SAFE-005 và không ảnh hưởng hoạt động khi INJ không được build.

### RI-86 Stop reaction and the local retained stop of the CAN domain

- Scope: reaction paths for BUS-domain and CAN-domain faults, held state until software clears.
- RTL: `m_canfd_safe.sv:211-226`, `m_canfd_top.sv:1442-1453`, `m_canfd_cdc.sv:846-860`, `m_vlsit_csr_canfd.sv:2628-2630`
- Behaviour: FACT. A BUS fault sets INIT through o_init_set_bus (a level while a sticky flag with reaction 1 is set, so INIT is reloaded until the flag is cleared). A CAN fault sets reg_local_stop at the next CAN edge (casez {set, init_can}: 1? sets, 01 clears) and w_init_eff_can = w_init_can | reg_local_stop is fed to the CAN modules, without the BUS clock. The same event crosses with m_vlsit_event_sync (gated by i_cdc_ready_can) and sets the flag and INIT in the BUS domain; the local stop is released only when w_init_can is 1. INFERENCE: the local stop uses the CAN copy of enable and reaction, the BUS flag the BUS copy; if the event is dropped by the ready gate or the copies differ, w_init_can never rises and the stop stays latched without a flag (corner case).
- Expected: REQ-SAFE-006 and SVA-030: INIT locally within a few CAN clocks, release only after the BUS INIT reached the CAN domain.
- Result: pass
- Related: PB-41
- Reqs: REQ-SAFE-006
- VN: Cấu trúc local stop giữ INIT cho tới khi INIT phía BUS tới CAN là đúng, chỉ còn một corner case có thể kẹt stop khi sự kiện CAN bị gate bởi cdc_ready.

### RI-87 Write protection, lock and key (m_canfd_wprot)

- Scope: INIT and CCE window, mixed-protection words, SAF_LOCK_EN, lk_viol, key handling.
- RTL: `m_canfd_wprot.sv:114-252` (key `:204-205`, block `:209-217`, output `:227-234`)
- Behaviour: FACT. Writes to full-protected registers are removed by o_apb_pwrite & ~w_wr_blocked when ~(INIT & CCE) or when the lock blocks; mixed words (cfd_ctrl 0x0001DFFC, wake, tt_wd, tt_clk, tt_gap, saf_ctrl 0x1FFF) are filtered bit by bit to the current value. w_lock_blocks = lock_en & ~key_valid & ~key_in_data, with key_in_data = pwdata[31:16] == A5C3 on a saf_ctrl write; the stored key is cleared when a write sets lock_en. lk_viol is a registered 2-cycle pulse per write (setup and access phase), harmless because the flag is sticky. cfd_ctrl bits 19/20 (init_bo_en, init_stp_en) are outside the mask and are writable at any time; they are also missing from regs_canfd.json.
- Expected: REQ-SAFE-003: protected write only in INIT and CCE; with lock a key is needed; a refused write sets lk_viol.
- Result: pass
- Related: F-65
- Reqs: REQ-SAFE-003
- VN: Cơ chế write protection và lock key đúng theo spec, chỉ có hai bit init_bo_en và init_stp_en của cfd_ctrl nằm ngoài mask bảo vệ.

### RI-88 Register parity (SM-03) and APB write check (SM-16c)

- Scope: m_canfd_regpar, m_canfd_regpar_map.svh, m_canfd_apbchk, with and without par_chk_en.
- RTL: `m_canfd_top.sv:2472-2490`, `m_canfd_top.sv:2516`, `m_canfd_apbchk.sv:37-64`
- Behaviour: FACT. m_canfd_regpar holds one parity flop for each of 20 registers, 306 bundle bits in total; a Python check showed that the 20 masks equal the field positions of the w_cfg_bus_vec concatenation exactly, with every bit covered. Parity is re-taken for 3 clocks after a write to the register address and after reset; otherwise a mismatch raises the registered event each clock. Registers that only the BUS domain uses (GFC, XIDAM, SF/EF/RXF/RXB/ESZ/TXB/TXE cfg, mram_wdt, saf_*, dma_cfg, txr/txp/tout, PN filters) are not covered. m_canfd_apbchk keeps two 2-bit counters (input writes vs CSR strobes plus blocked) compared only when psel is low; INFERENCE: with psel never low the compare is deferred and 4 accumulated errors would wrap to equal.
- Expected: REQ-SAFE-003: a parity bit for every configuration register, checked when par_chk_en = 1, error sets reg_par.
- Result: issue
- Related: F-59, F-67
- Reqs: REQ-SAFE-003
- VN: Parity chỉ bảo vệ 20 thanh ghi (306 bit) thuộc cfg bundle của CAN, không phải mọi thanh ghi cấu hình như câu chữ của REQ-SAFE-003.

### RI-89 CAN clock monitor (SM-05)

- Scope: m_canfd_clkmon, i_chk_en, tolerance, window, INIT and clock-stop states.
- RTL: `m_canfd_clkmon.sv:81-102`, `m_canfd_top.sv:2492-2512`
- Behaviour: FACT. A 16-bit Gray counter in the CAN domain crosses bit by bit (16 m_canfd_sync_bit) and is converted to binary in the BUS domain. Per window of win_len BUS clocks, diff = bin - prev_bin and dev = |diff - exp_cnt|; the event rises if exp_cnt != 0, dev > tol and it is not the first window after enable. The first window after enable only sets the reference; while disabled prev_bin tracks. Reset values tol = 0, exp = 0, so there is no check until software programs exp. There is no gating on INIT or clock stop. INFERENCE: a legal CAN clock stop with clk_chk_en on gives clk_err; a fractional CAN/BUS ratio gives +-1 jitter and false alarms with tol = 0; the per-bit Gray crossing is safe only if the BUS clock is not much slower than the CAN clock.
- Expected: REQ-SAFE-004 (clock monitor is one of the SM-xx mechanisms of section 18.3), no requirement text beyond the build option.
- Result: issue
- Related: PB-40, F-67
- Reqs: REQ-SAFE-004
- VN: Clock monitor hoạt động đúng nguyên lý nhưng không được mask khi CAN clock bị dừng hợp lệ và tol = 0 có thể báo nhầm với tỉ lệ clock không nguyên.

### RI-90 Lock-step duplicate CAN core (SM-15, REQ-SAFE-010)

- Scope: m_canfd_dcls, m_canfd_dcls_dly, gen_dcls in the top, with DUP_EN = 1, with and without HELD.
- RTL: `m_canfd_top.sv:1657-1822`, `m_canfd_dcls.sv:203-205`, `m_canfd_dcls.sv:365-372`, `m_canfd_dcls.sv:675-677`
- Behaviour: FACT. IMPLEMENTED. gen_dcls is guarded by LPARA_CANFD_SAF_BUILD[12]; the shadow core holds u_shadow_btl, u_shadow_tdc, u_shadow_bsp (FSM_BUILD=0, E2E_BUILD=0) and u_shadow_eml (CNT_EN=0). 261 input bits and 176 output bits go through 2-flop delays (reset to 0), shadow reset released DLY=2 clocks after the main reset by the shift chain reg_rel, reg_cmp_en = 1 after the shadow first clock, first registered compare 3 clocks after release. The event is a registered level while the cores differ. The shadow shares no flop with the main core; the rx synchronizer is outside (DEC-169). HELD mode does not delay the wide frame bundles and relies on m_canfd_sync_hsk holding the data for more than 2 CAN clocks (plausible, checked in the testbench by HELD_WATCH). The compare is not masked after INIT is cleared (DEC-168).
- Expected: REQ-SAFE-010: second copy of the core, inputs and outputs delayed 2 CAN clocks, compare masked after reset (and, per the requirement text, after INIT clear).
- Result: pass
- Related: F-63, F-64
- Reqs: REQ-SAFE-010
- VN: REQ-SAFE-010 đã được hiện thực bằng lõi shadow với trễ 2 CAN clock, chỉ lệch ở chỗ không mask phép so sánh sau khi INIT được clear (DEC-168).

### RI-91 Message RAM ECC flags and access watchdog (SM-01, SM-02)

- Scope: m_canfd_mram with explicit RAM_EN and WDT_EN = 1; enable by register and by AUTO_MASK.
- RTL: `m_canfd_mram.sv:227-228`, `m_canfd_mram.sv:389-416`, `m_canfd_top.sv:2054`
- Behaviour: FACT. w_wdt_active = (WDT_EN == 1) & i_wdt_en, where the top ties i_wdt_en to the register bit cfd_mram_wdt.wdt_en. The counter starts at 0 in the first WAIT_ACK cycle and times out at count >= limit-1, i.e. limit BUS clocks (limit 0 counts as 1); it holds in IDLE and BUBBLE; at timeout the client gets an error ack and reg_ram_flt_event and reg_ram_wdt_event are set. The ECC events (ecc_cor, ecc_unc) are taken at the ack edge only when RAM_EN == 1. The module does not use AUTO_MASK[1] or auto_off, while m_canfd_safe does for its flag_en: with AUTO_MASK[1] = 1 and wdt_en = 0 the flag is enabled but the counter never runs.
- Expected: REQ-SAFE-002 and REQ-SAFE-011: the automatic enable is at 1 from reset release.
- Result: issue
- Related: PB-38, PB-37
- Reqs: REQ-SAFE-001, REQ-SAFE-002, REQ-SAFE-011
- VN: Watchdog của message RAM đếm đúng limit BUS clock nhưng chỉ bật theo bit thanh ghi wdt_en nên auto-enable trong AUTO_MASK không có tác dụng.

### RI-92 Error-counter mirror (SM-06) and FSM state compare (SM-07)

- Scope: m_canfd_eml gen_safety_cnt, m_canfd_bsp gen_fsm_dup, all CNT_EN and FSM combinations.
- RTL: `m_canfd_eml.sv:167`, `m_canfd_eml.sv:241`, `m_canfd_eml.sv:304-318`, `m_canfd_bsp.sv:1264-1271`
- Behaviour: FACT. The mirror reg_tec_mirror and reg_rec_mirror has its own next-state logic and o_saf_fault = (mirror != primary) in every CAN clock. The primary holds TEC and REC while i_cfd_ctrl_rest = 1 (line 167); the mirror update has no such branch. In bsp the error events (reg_evt_rx_err, w_err_detect) still occur in restricted mode, only the next state is forced to INTEG by w_rest_exc (INFERENCE from `m_canfd_bsp.sv:1245`, `:1920`), so the mirror can count where the primary holds, setting cnt_cmp (default reaction stop). For the FSM the complement of the next state is kept in reg_fsm_dup_n (reset ~INTEG) and o_st_cmp_event = (dup_n ^ state) != 5'h1F; the next-state logic is shared, so the check covers only the state register. No bit-timing mirror exists in m_canfd_btl.
- Expected: REQ-SAFE-007: bit-timing and error-counter mirror compared every CAN clock, a difference sets cnt_cmp.
- Result: issue
- Related: PB-39, F-62, PB-37
- Reqs: REQ-SAFE-007
- VN: Mirror của TEC/REC thiếu nhánh giữ giá trị khi restricted mode nên có thể báo cnt_cmp sai, và không có mirror của bit timing.

### RI-93 Tx key cache parity, trigger parity, DMA watchdog and sanity checks (SM-12, 13, 14, 16)

- Scope: m_canfd_txh, m_canfd_tt, m_canfd_dma with their build and chk_en gating.
- RTL: `m_canfd_txh.sv:539-545`, `m_canfd_tt.sv:388-411`, `m_canfd_dma.sv:219-259`, `m_canfd_dma.sv:268-290`, `m_canfd_top.sv:2537-2540`
- Behaviour: FACT. TXC: even parity on reg_header0 and reg_header1 per key; a bad key is excluded from f_select_candidate and the winner is discarded; the event is a level |(w_key_bad & cache_valid & req). TRG: bad = chk_en & (^word ^ parity); a bad word is not executed, o_trg_par_event_can = bad & read, and the stop reaction takes TT out of operation. DMA: a free-running 8-bit divider and a step count per channel; the event rises when count >= dma_lim (0 = off) at most once until the request drops or is acknowledged; the request is not dropped; latency dma_lim*256 plus 1..256 BUS clocks. SAN (a) in tt: idx != idx_d & cache_valid & ~list_done & (idx >= loaded_num | mark smaller than previous); SAN (b) in dma: ack without request, or a request that falls without ack, flush or srst. All are gated by LPARA build bits.
- Expected: REQ-SAFE-008, 009, 012 as written in the requirement list.
- Result: pass
- Related: -
- Reqs: REQ-SAFE-008, REQ-SAFE-009, REQ-SAFE-012
- VN: Các cơ chế TXC, TRG, DMA watchdog và SAN hoạt động đúng với mô tả của REQ-SAFE-008, 009 và 012 ở mức đọc code.

### RI-94 Visibility of built and unbuilt mechanisms in the CSR and in the interrupt path

- Scope: generated CSR, m_canfd_irq, cfd_feat0/1, enable and reaction bits of an unbuilt mechanism, IRQ cause bits.
- RTL: `m_canfd_top.sv:2590-2640` (feat flags), `m_canfd_top.sv:2194`, `m_canfd_irq.sv:107`, `m_vlsit_csr_canfd.sv:248-249`
- Behaviour: FACT. cfd_feat0 and cfd_feat1 show the build bits correctly, but the generated CSR has no build gating: enable bits of cfd_saf_ctrl and reaction bits of cfd_saf_rct for unbuilt mechanisms are plain rw and read back as written (reaction reset 1 for many); m_canfd_safe is always instantiated, with build 0 its flags are constant 0 because flag_en = 0. On the interrupt side i_event_local_bus bit 29 is w_saf_irq_event_bus (saf_oth) and bits 28:25 are tied to 4'd0, so the raw bits saf_unc and saf_cor never rise from hardware; every safety event goes to saf_oth.
- Expected: HDS 18.3.1(2)(4), 18.3.5 (enable and reaction bits of an unbuilt mechanism read as 0, module not present, o_saf_err tied 0) and HDS line 1004 (three interrupt flags: corrected, uncorrectable, other).
- Result: issue
- Related: F-60, F-61
- Reqs: REQ-SAFE-001, REQ-SAFE-004
- VN: CSR không gate theo build nên bit của cơ chế không build vẫn đọc ghi được, và hai ngắt saf_unc, saf_cor không bao giờ được hardware set.

### RI-95 Verification evidence for the build presets and the elaboration stop

- Scope: tests in `verification/env/system` and lint configs in `lint/lint_20261205/configs.txt`.
- RTL: `verification/env/system/can_node.sv:85-92` (SAF_MASK_N)
- Behaviour: FACT. Every system test selects safety through explicit options generated from SAF_MASK_N; a grep of the verification environment finds no use of SAF_LEVEL. The lint history elaborates only the configurations saf1 (SAF_LEVEL=1), saf2, saf2_dcls and saf2_dcls_held, which elaborate but do not exercise behaviour. This is why PB-37 passes unseen. The TEST-062 cases for an illegal-parameter stop cannot pass because no check exists (RI-84).
- Expected: TEST-030, TEST-062 and TEST-032 cover the presets and the stop of elaboration in CFG-SAFE.
- Result: issue
- Related: F-66
- Reqs: REQ-SAFE-004, REQ-SAFE-001, REQ-SAFE-002, REQ-SAFE-007
- VN: Không test nào dùng SAF_LEVEL nên lỗi preset của RAM, WDT và CNT không bị phát hiện.

### RI-96 NTU generator, time bases and Sync_Mark

- Scope: HDS 10.13.2 and 10.13.5; REQ-TT-001, REQ-TT-005; local time, cycle time, microtick/NTU generation.
- RTL: `m_canfd_tt.sv:367-375` (num_cfg, acc_sum, micro_tick, ntu_tick), `m_canfd_tt.sv:661-668` (INIT reset, `reg_num_act <= w_num_cfg`), `m_canfd_tt.sv:710-712` (Sync_Mark at every sampled SOF), `m_canfd_tt.sv:751-769` (accumulator, 3-bit micro counter, local_time and cycle_time increment), `m_canfd_tt.sv:868` and `m_canfd_tt.sv:1041` (cycle_time restart).
- Behaviour: FACT. NumCfg is {1, numcfg} (17 bit). Every CAN clock the accumulator adds 8*Denom; when the sum is at least NumAct it emits one microtick and subtracts NumAct, so at most one microtick per clock. Eight microticks make one NTU: `reg_local_time` and `reg_cycle_time` (both 16 bit) increment on that tick and wrap naturally. The generator runs only with `i_tt_en`, `i_cdc_ready_can`, Denom != 0 and NumAct != 0, otherwise it stays silent without any event. INIT zeroes the counters and reloads NumAct from NumCfg. Sync_Mark is a snapshot of local_time at each sampled SOF (own or received). At a valid reference `reg_cycle_time <= local_time - sync_mark` (16 bit), so the elapsed NTU since the SOF is kept but the 3-bit micro fraction of Sync_Mark and any NTU tick in the same clock are lost (PB-54). Wrap of the free-running local time is harmless because it is compared only for equality (time mark, line 1089) or subtracted modulo 2^16. The cycle-time compare uses an unsigned `&lt;` (line 939), which is safe because cycle_time restarts at each reference. INFERENCE: for a ratio NumCfg/Denom between 4 and 8 (allowed by the numcfg field description) one microtick per clock cannot keep up, so the NTU saturates at 8 clocks (F-77). Master and slave cycle counts differ by one (PB-43).
- Expected: HDS 10.13.2 and `spec/csr/debug.json` numcfg: NTU = NumCfg/Denom CAN clocks, level 1 limit NumCfg >= 4*Denom, level 2 limit 8*Denom; Sync_Mark captured at SOF; cycle time restarts at a reference message.
- Result: `issue`
- Related: F-77, PB-54, PB-43
- Reqs: REQ-TT-001, REQ-TT-005
- VN: Bộ tạo NTU và các time base hoạt động đúng với NumCfg >= 8*Denom nhưng giới hạn 4*Denom của level 1 không đạt được và việc restart cycle time làm mất phần microtick.

### RI-97 Trigger cache load, list order and time-mark compare

- Scope: HDS 10.13.4, 10.13.5 and CDC-014; REQ-TT-004, REQ-TT-005 (cycle code, wrap); trigger sequencer.
- RTL: `m_canfd_tt.sv:350-364` (f_cycle_match), `m_canfd_tt.sv:376-395` (w_cache_start, trigger word fields, parity), `m_canfd_tt.sv:416-417` (trigger tick), `m_canfd_tt.sv:772-821` (cache load and list checks), `m_canfd_tt.sv:936-1035` (sequencer), `m_canfd_cdc.sv:993-1060` (RAM request/response handshake).
- Behaviour: FACT. At the INIT falling edge with TT enabled and tt_mode != 0 the block checks trig_num (0 or above PARA_CANFD_TRIG_NUM), the matrix length (power of two) and, for a level-2 master, rdlc >= 4, then reads trig_num words one by one through the CDC handshake. A word of type 7 (EndOfList) inside trig_num, or a mark lower than the previous one, stops the load with `cfe` and `tt_fail`; an access or uncorrectable error invalidates the cache and raises only `evt_ram_flt`. After loading, `reg_sched_idx` walks the list: on an NTU tick, a word whose cycle code (f_cycle_match: prefix-coded 7-bit code against the 6-bit count) matches and whose mark equals cycle_time fires; a non-matching word is skipped at one word per NTU tick (case 3'b01?); a matching word with mark below cycle_time raises `cfe`. The index and `list_done` restart at every reference. INFERENCE: several non-matching words in front of a matching one with the same mark make the matching word late and give a false `cfe` (PB-51), and cycle time runs while the cache is still loading, so an early mark may be passed (PB-53). Some configuration errors of 10.13.4 are not checked at all (F-69). Comparisons of marks are plain unsigned 16-bit; the free-running time wrap does not matter because cycle_time restarts at each reference.
- Expected: HDS 10.13.4: sorted list, the sequencer finds the first trigger whose cycle code matches, waits for its mark, then goes to the next matching trigger; the configuration errors listed there raise `cfe`.
- Result: `issue`
- Related: PB-51, PB-53, F-69
- Reqs: REQ-TT-004, REQ-TT-005
- VN: Sequencer chạy đúng thứ tự list nhưng skip từng entry một NTU, cache load không căn thời gian và nhiều lỗi cấu hình của 10.13.4 không được kiểm tra.

### RI-98 Tx window, trigger descriptor and cancel path

- Scope: HDS 10.13.3, DEC-102/103, CDC-013/016/017; REQ-TT-006, REQ-TT-009; Tx_Enable window, descriptor, interaction with Tx cancel.
- RTL: `m_canfd_tt.sv:962-987` (Tx trigger, window sequence), `m_canfd_tt.sv:1084-1086` (window decrement), `m_canfd_cdc.sv:454-565` (ordered trigger FIFO, window-seq handshake), `m_canfd_txh.sv:897-922` and `m_canfd_txh.sv:1033-1057` (descriptor capture), `m_canfd_txh.sv:1095-1153` (expired and cancel scan), `m_canfd_txh.sv:1389-1544` (result handling), `m_canfd_bsp.sv:578-606` (no-SOF expiry and start).
- Behaviour: FACT. A Tx_Single/Merged trigger in SCHEDULE state outside a gap with msg &lt; TXBUF_MAX pushes a descriptor {buffer, merged, window tag} into the CAN->BUS FIFO; a full FIFO sets the buffer's miss bit locally. When the window counter is 0 a new 32-bit window tag is created, otherwise the open tag is reused, and the counter is reloaded with tew (line 979) but the decrement of line 1085 comes later in the same block and wins whenever the counter was non-zero (PB-52). TXH compares the tag with the current window, accepts only a candidate that has a request or a periodic bit, otherwise sets `ttb_miss` (line 1033-1057); BSP drops a tagged frame that has not started its SOF when the window closes and returns `{started=0, expired=1}`, which TXH turns into a miss and no retry; a frame already started completes and a retry is allowed only for a merged window that is still open and has no `w_tt_no_retry`. A software cancel clears a pending or active descriptor without setting a miss (cancel scan in the IDLE state). One descriptor is served per trigger in list order, so a merged window does not arbitrate between its buffers by priority and a buffer without request gets a miss bit (F-72). INFERENCE: a trigger exactly tew NTU after the previous one is tagged with the closing window and misses (PB-52). No Tx cancel race that leaves an orphan descriptor was found.
- Expected: HDS 10.13.3: a Tx_Enable window of tew NTU opens at the mark of a Tx trigger; arbitrating windows allow no retransmission in the window; in a merged window the highest priority pending message is sent and a failed one may be repeated inside the window.
- Result: `issue`
- Related: PB-52, F-72, F-79
- Reqs: REQ-TT-006, REQ-TT-009
- VN: Cơ chế window tag, expiry và cancel nhất quán, nhưng window không được gia hạn bởi trigger thứ hai, trigger cách đúng tew bị mất và merged window không arbitrate theo priority.

### RI-99 Reference message, cycle count and direct BSP path

- Scope: HDS 10.13.5 and 10.13.6, DEC-096; REQ-TT-003, REQ-TT-017, REQ-TT-019, REQ-TT-021; master reference frame, backup master, direct TT->BSP path.
- RTL: `m_canfd_tt.sv:423-436` (reference ID, byte0, byte1, refo), `m_canfd_tt.sv:499-524` (frame build, valid, hold), `m_canfd_tt.sv:528-534` (permit), `m_canfd_tt.sv:893-902` (backup delay), `m_canfd_tt.sv:942-961` (reference trigger), `m_canfd_tt.sv:1038-1082` (reference result), `m_canfd_bsp.sv:553-606` and `m_canfd_bsp.sv:1372-1380` (accept, owner, join), `m_canfd_bsp.sv:2050-2068` (result routing).
- Behaviour: FACT. At a Tx_Ref trigger a master builds a Classic frame (ID with master priority, DLC rdlc, byte0 = {gap, 0, reg_cycle_count}, level 2: byte1 = micro fraction and Disc, bytes 2/3 global time) and raises frame-valid only in that clock when BSP is ready (IDLE/INTEG) and the permit is open, otherwise it raises `txu` and does not queue (line 953). A non-master node (`reg_master_st != 1`) waits refo NTU first and a received reference cancels this offset. BSP records the owner at acceptance (`reg_tx_owner_tt`) and routes the terminal result only to TT; TXH and the CDC result path stay quiet. On success the master restarts cycle_time and increments its own cycle count (lines 1041-1047) after the frame carried the old count, while a slave takes the received count (line 869): the master is one cycle ahead of its slaves (PB-43). INFERENCE: if a foreign SOF is sampled before the accepted reference frame reaches its transmit point, the frame is neither started nor expired (join excluded for the TT owner at line 598, expiry needs `reg_tx_trigger_valid`, hold cleared at line 520), blocks all ordinary Tx acceptance and later leaves with stale content (PB-46). The byte layout is the same in sender and receiver but is written as bit slices (F-76). Master_Ref_Mark is the global time at frame build, not the SOF time (PB-54).
- Expected: HDS 10.13.5: reference message carries Next_is_Gap, cycle count (a master counts, a slave takes the received count) and, at level 2, the Master_Ref_Mark; REQ-TT-021: no frame-valid when BSP is busy and no late frame after BSP becomes idle; REQ-TT-019: one TT-owned outcome.
- Result: `issue`
- Related: PB-43, PB-46, PB-54, F-76
- Reqs: REQ-TT-003, REQ-TT-017, REQ-TT-019, REQ-TT-021
- VN: Đường reference frame trực tiếp TT->BSP và owner routing đúng, nhưng cycle count của master lệch một so với slave và frame đã accept có thể bị kẹt trong BSP khi mất cuộc đua SOF.

### RI-100 Rx triggers and miss bitmaps

- Scope: HDS 10.13.3 (Rx trigger), CDC-015, DEC-155; REQ-TT-010 and the ttb miss part of REQ-TT-009.
- RTL: `m_canfd_tt.sv:826` and `m_canfd_tt.sv:875` (reg_rx_seen), `m_canfd_tt.sv:988-994` (Rx trigger), `m_canfd_tt_miss.sv:47-75` (merge and commit), `m_canfd_cdc.sv:934-969` (miss accumulate and handshake), `m_canfd_sync_hsk.sv:89-109` (`o_data_dst = reg_data_dst`), `m_canfd_top.sv:2543-2563` (instance), `csr/m_vlsit_csr_canfd.sv:5688-5696` (hw set, W1C).
- Behaviour: FACT. At an Rx trigger in SCHEDULE state, outside a gap and with msg < RXBUF_MAX, the miss bit of the buffer is set when no new-data event of that buffer arrived since the last reference. The CAN-domain masks are accumulated, transferred through a four-phase handshake and merged in the BUS domain by `m_canfd_tt_miss`, which defers the commit while an APB access is active so that a concurrent W1C finishes first. The destination data register of the handshake is never cleared after valid drops; `m_canfd_tt_miss` ORs `i_ttb_miss_set_bus` and `i_ttr_miss_set_bus` into the CSR write data and enable on every commit, and a commit is also triggered by a local TXH miss pulse although `i_miss_valid_bus` is 0. Result: a bit that was set by an earlier transfer and cleared by software is set again at the next local miss (PB-45). The seen flags restart at every reference message, the HDS says since the last matrix cycle (F-80).
- Expected: HDS 10.13.3 and CDC-015: sticky miss bits, hardware set wins over W1C in the same cycle, no bit lost across the handshake, no bit created that was not reported.
- Result: `issue`
- Related: PB-45, F-80
- Reqs: REQ-TT-010, REQ-TT-009
- VN: Cơ chế sticky miss merge đúng về thứ tự với W1C, nhưng dữ liệu CDC được giữ lại bị áp dụng lại và làm bit miss đã xoá bị set lại.

### RI-101 Level 2 drift compensation and phase correction

- Scope: HDS 10.13.8 and DEC-099; REQ-TT-012.
- RTL: `m_canfd_tt.sv:437-461` (global time, drift and offset wires), `m_canfd_tt.sv:714-734` (restoring divider), `m_canfd_tt.sv:827-856` (reference handling at level 2).
- Behaviour: FACT. On a matching reference the slave sets or moves its global offset: first reference or Disc = 1 loads `target = master_mark - sync_mark`; later references add the half step `{err[15], err[15:1] + err[0]}` computed in 15 bits (lines 460-461). The drift path computes NumAct_new = NumAct * d_local / d_master with a 33-clock restoring divider, accepts it when the upper quotient bits are 0 and |NumAct_new - NumCfg| <= SDL = 1 &lt;&lt; (ldsdl + 5), else raises `gte` and `qcs` falls; Disc raises `dis`. FACT (iverilog width check on the same expression): for err = 0xFFFF (-1) the 15-bit sum wraps and the step is 0x8000 (-32768) instead of 0; err = -2, -3, -5 and +5 gave the expected step. A slave whose error settles at -1 therefore moves its global offset by 32768 NTU (PB-42). Other facts: `gte` is not a level-1 error source (F-70); the new NumAct is not bounded below by 8*Denom (INFERENCE).
- Expected: DEC-099 half step = asr(err, 1) + err[0] in the 16-bit modulo space; HDS 10.13.8 drift limit by `ldsdl`.
- Result: `issue`
- Related: PB-42, F-70
- Reqs: REQ-TT-012
- VN: Bộ chia drift và cửa sổ SDL đúng, nhưng phép half-step 15 bit bị tràn khi error bằng -1 nên global offset nhảy 32768 NTU.

### RI-102 External synchronisation (ECS, SGT), CDC and write protection

- Scope: HDS 10.13.8, CDC-003, CDC-008, DEC-142; REQ-TT-013.
- RTL: `m_canfd_tt.sv:661-668` and `m_canfd_tt.sv:736-749` (ECS and SGT), `m_canfd_tt.sv:1048-1057` (offset reset at own reference), `m_canfd_cdc.sv:351-382` (cfg snapshot), `m_canfd_cdc.sv:889-932` (SGT + gt_pre handshake), `m_canfd_wprot.sv:138-141` (cfd_tt_turn), `m_canfd_tt.sv:1134-1142` (done pulses).
- Behaviour: FACT. SGT and gt_pre cross as one atomic handshake (`o_tt_sgt_cmd_can` is one clock with the stable preset); the block then sets `global_offset = gt_pre - local_time`, `global_phase_valid` and Disc for the next reference. ECS reloads `reg_num_act <= w_num_cfg`, but `w_num_cfg` comes from the CAN-side configuration snapshot, which changes only at INIT edges (cdc.sv:362-378), and `cfd_tt_turn` is writable only with INIT and CCE (wprot.sv:138-141); so ECS can only re-apply the NumCfg already loaded (F-71). Commands are ignored while `i_init` is 1 and without PARA_CANFD_TT_EXTSYNC_EN no done pulse exists, so the CSR bit stays set (PB-55). On every own reference success a level-2 master sets `global_offset <= 0` and clears Disc (lines 1051-1057), which erases the preset that SGT had just applied (PB-44).
- Expected: HDS 10.13.8 and numcfg description: after configuration NumCfg changes only with `ecs`; `sgt` applies cfd_tt_gpre as the global time phase and Disc tells the slaves.
- Result: `issue`
- Related: F-71, PB-44, PB-55
- Reqs: REQ-TT-013
- VN: Lệnh SGT qua CDC an toàn nhưng ECS không thể nạp NumCfg mới và master xoá global offset ở mỗi reference nên preset của SGT bị mất.

### RI-103 Event-synchronised mode and gap control

- Scope: HDS 10.13.7, DEC-156 to DEC-160; REQ-TT-014, REQ-TT-002 (mode 3).
- RTL: `m_canfd_tt.sv:416-427` (w_gap_start_trig, w_ref_due), `m_canfd_tt.sv:904-934` (nig, gap end), `m_canfd_tt.sv:942-961` (Tx_Ref cases), `m_canfd_tt.sv:995-1011` (Watch cases), `m_canfd_tt.sv:1146` (event-sync mode).
- Behaviour: FACT. In mode 3 a reference with Next_is_Gap makes the receiving node set `gap_pending`; at its Watch (slave) or Tx_Ref (master) trigger the gap starts (state GAP, event `gap`). The master ends the gap by `fgp`, the event-pin level (`epe`), the time mark (`tmg`) or its Tx_Ref_Trigger_Gap, then sends a reference with Next_is_Gap = 0. Outside mode 3 all gap state is cleared. The system tests tb_sys_ttg/ttn/ttm use a master list with Tx_Ref and Tx_Ref_Gap only. FACT: Watch and Watch_Gap are handled by the same code and are not qualified by the gap state or the master role, so a master that has a Watch trigger after its Tx_Ref in the list and starts a gap runs into that Watch trigger with `gap_pending = 0` and state GAP, which falls to the last branch: `wtr` and `tt_fail` (PB-47). INFERENCE: this master list is the typical master list shown in the HDS.
- Expected: HDS 10.13.7: in a gap the nodes use the gap variants of the reference and watch triggers; the master is the only node that ends the gap.
- Result: `issue`
- Related: PB-47
- Reqs: REQ-TT-014, REQ-TT-002
- VN: Điều khiển gap theo nig/fgp/tmg/epe hoạt động, nhưng Watch trigger trong list của master gây wtr và tt_fail khi đang ở trong gap.

### RI-104 Synchronisation state machine, Watch triggers and events

- Scope: HDS 10.13.6 and 10.13.10; REQ-TT-015, REQ-TT-016.
- RTL: `m_canfd_tt.sv:84-99` (16 event indices), `m_canfd_tt.sv:690` (state reset), `m_canfd_tt.sv:857-891` (receive, state change, events), `m_canfd_tt.sv:995-1011` (Watch), `m_canfd_tt.sv:1061-1077` (own reference), `m_canfd_irq.sv:96-114` and `m_canfd_cdc.sv:733-762` (grouping and transport).
- Behaviour: FACT. State starts OUT; the first valid reference (received or own) moves to FIRST, the next one to SCHEDULE. A Watch trigger in OUT raises `iwt` (no `tt_fail`, restartable), in FIRST/SCHEDULE without an arrived reference it raises `wtr` and `tt_fail`. Events: `ssm` is raised at every received reference, `sbc` only at an own reference success and `csm` at every reference after the first, whether or not the mode changed. The 16 events feed a raw/enable/inject/status bank; the first ten form the error summary and the last six the schedule summary. INFERENCE: `iwt` is raised at the first Watch trigger, while the HDS says the Watch trigger is ignored until some message was seen and `iwt` fires at the maximum cycle time (F-73); the meaning of `ssm`, `sbc` and `csm` differs from 10.13.10 (F-75). No test that cites TEST-056 was found, so the wiring is not verified.
- Expected: HDS 10.13.6 (state sequence, iwt, wtr) and 10.13.10 (ssm: start of matrix cycle, sbc: start of basic cycle, csm: change of synchronisation mode).
- Result: `issue`
- Related: F-73, F-75
- Reqs: REQ-TT-015, REQ-TT-016
- VN: Trình tự OUT/FIRST/SCHEDULE đúng nhưng iwt phát sinh sớm tại Watch trigger đầu tiên và các event ssm/sbc/csm không mang đúng ý nghĩa của 10.13.10.

### RI-105 Watchdog, error level and reaction to fatal errors

- Scope: HDS 10.13.10 and 10.13.11; REQ-TT-008, REQ-TT-011.
- RTL: `m_canfd_tt.sv:1102-1127` (watchdog, level), `m_canfd_tt.sv:528-534` and `m_canfd_tt.sv:1149` (permit, active), `csr/m_vlsit_csr_canfd.sv:5470-5477` (appwd_lim reset 1), `m_canfd_pwr.sv:120-185` (sleep refusal), `m_canfd_top.sv:1436` (Tx permit).
- Behaviour: FACT. The watchdog counts NTU in 256-NTU units against appwd_lim (0 disables) and a kick clears it; at the limit it raises `apw`, sets `tt_fail` and level 3, and repeats every 256 NTU. appwd_lim resets to 1, so a TT_EN=1 build in tt_mode 0 also raises `apw` every 256 NTU (PB-49). The error level follows `tt_fail` (3), `txo` (2) and `txu` (1) only; `gte` does not give level 1, no CAN bus-off input exists, and the level never falls until the next INIT. `tt_fail` only blocks new Tx through the permit and the reference valid and clears `o_tt_active_can`; nothing switches the node to bus monitoring or sets INIT, and the node still acknowledges frames (F-70).
- Expected: HDS 10.13.10: S1 sources `txu` and `gte`, S2 `txo`, S3 `cfe`, `apw`, `wtr` and CAN bus-off; S3 sets `tt_fail`, enters bus monitoring and INIT; the watchdog must be served at least once per appwd_lim x 256 NTU.
- Result: `issue`
- Related: F-70, PB-49
- Reqs: REQ-TT-008, REQ-TT-011
- VN: Watchdog đếm đúng nhưng chạy cả khi tt_mode = 0 và phản ứng của S3 (bus monitoring, INIT, bus-off, gte) chưa được cài đặt.

### RI-106 Time mark and stop-watch

- Scope: HDS 10.13.9; REQ-TT-007.
- RTL: `m_canfd_tt.sv:470-490` (edge detect, time source mux), `m_canfd_tt.sv:1088-1100` (time mark, capture, re-arm), `m_canfd_tt.sv:1147` (w_swatch_en).
- Behaviour: FACT. The time mark event fires when the NTU tick coincides with `w_tmark_value == i_tmark`, with source local, cycle or (level 2) global time. The stop-watch captures the selected time at a rising edge of the synchronised pin when `swatch_src != 0` and `reg_swatch_armed`, clears the armed flag and raises `swe`. The armed flag returns only when the source field is 0 (line 1098-1100); there is no input from the `swe` raw status, so clearing `swe` by software does not re-arm it. The time mark compare is an equality on an NTU tick, so it is wrap safe; `cfd_tt_tmark` is unprotected but is taken from the CAN snapshot at the next INIT edge (DEC-142).
- Expected: HDS 10.13.9 and `spec/csr/debug.json`: software clears `swe` to arm the next capture.
- Result: `issue`
- Related: PB-50
- Reqs: REQ-TT-007
- VN: Time mark chạy đúng nhưng stop-watch không được arm lại khi phần mềm xoá swe mà chỉ khi nguồn bị đặt về 0.

### RI-107 TT_EN = 0 elaboration, CSR gating and tt_mode

- Scope: HDS 8 (parameters), REQ-PARAM-002, 10.13.11; REQ-TT-001, REQ-TT-002; elaboration with PARA_CANFD_TT_EN = 0 and with the lint configuration `tt` (TT_EN=1, L2=1, TRIG_NUM=32).
- RTL: `m_canfd_top.sv:2258-2359` (u_tt always instantiated, `.i_tt_en(PARA_CANFD_TT_EN[0])`), `m_canfd_top.sv:1436` and `m_canfd_top.sv:1986`, `m_canfd_tt.sv:529` and `m_canfd_tt.sv:752` and `m_canfd_tt.sv:827-891` and `m_canfd_tt.sv:1149`, `m_canfd_mram.sv:181`, `csr/m_vlsit_csr_canfd.sv:5317-5341`, `m_canfd_wprot.sv:138-213`.
- Behaviour: FACT. With TT_EN = 0 the Tx permit is forced to 1 (line 529), the NTU generator and trigger processing do not run (`i_tt_en` = 0), the cache is never loaded and the MRAM TT port is idle. FACT: the Rx reference block (lines 827-891) has no `i_tt_en` or `i_tt_mode` term: a received Classic frame whose identifier matches `ref_id` (reset 0, so standard IDs 0 to 7) sets sync state, cycle count, master state, the events `ssm`/`csm` and the `o_tt_sync_mark` pin; the events reach the TT interrupt bank because neither the top nor the CDC gates them with PARA_CANFD_TT_EN. The CSR field `tt_mode` is a plain read/write field protected only by INIT and CCE, not gated by `feat0_tt_en`, and `o_tt_active_can` (line 1149) follows it, so a write of tt_mode != 0 on a TT_EN = 0 build blocks sleep (PB-48). Tool facts: slang gives 0 errors and 0 warnings and Verilator 0 errors for the lint configuration `tt` (`logs/lint/summary.json`); the TT-related warnings are unused input bits at `m_canfd_tt.sv:113`, `135`, `153`, `208`, and `m_canfd_bsp.sv:112`. No `$error` exists anywhere in `rtl/` (F-78). DEC-180 dead fields: see RI-110.
- Expected: HDS parameter table and REQ-PARAM-002: TT_L2_EN requires TT_EN; with TT disabled the TT ports and CSRs are inert and illegal combinations stop the elaboration.
- Result: `issue`
- Related: PB-48, PB-49, F-78, F-74
- Reqs: REQ-TT-001, REQ-TT-002
- VN: Với TT_EN = 0 phần Tx permit và NTU được vô hiệu nhưng đường nhận reference, event TT và tt_mode CSR vẫn hoạt động và không có kiểm tra tham số khi elaboration.

### RI-108 FD frames and TT windows

- Scope: HDS 10.13.11 and DEC-072; REQ-TT-018 (FD eligibility, event-driven and strict windows).
- RTL: `m_canfd_tt.sv:528-534` (only a permit output), `m_canfd_bsp.sv:1383-1388` (reg_tx_fd), `m_canfd_bsp.sv:1454-1461` (reg_frame_fd), `m_canfd_txh.sv` (no FD or window term), `m_canfd_rxh.sv` (no TT hook).
- Behaviour: FACT. `m_canfd_tt` exports only `o_tx_permit_can`; no output says whether the current window is event-driven or strict, and the greps for strict, event-window and FD-eligibility terms in `rtl/` found nothing. BSP decides FD transmit from `PARA_CANFD_FD_EN`, `fdoe` and the header FDF bit and FD receive from the received FDF bit, in every TT window. No latch of the SOF window kind, no form error for an FD frame that ends after a strict window opens, and no refusal of an FD Tx start inside a strict window exist. The HDS traceability (line 4363) states that REQ-TT-018 is implemented "in RTL/lint now".
- Expected: HDS 10.13.11: with TT enabled `m_canfd_tt` identifies the event-driven and strict windows; FD SOF is eligible only in an event-driven window and an FD frame that crosses a strict boundary is a form error (TEST-065, WF-072, COV-013).
- Result: `issue`
- Related: F-68
- Reqs: REQ-TT-018
- VN: Không có logic nào nhận biết event-driven window hay strict window và frame FD được gửi hoặc nhận ở mọi window, nên REQ-TT-018 chưa được cài đặt.

### RI-109 Trigger-cache read errors (range and ECC)

- Scope: HDS 10.13.11, DEC-097, WF-077; REQ-TT-020.
- RTL: `m_canfd_tt.sv:788-821` (response handling), `m_canfd_cdc.sv:993-1060` (RAM request handshake), `m_canfd_mram.sv:354-374` (address reject, `reg_tt_err`), `m_canfd_mram.sv:411-417` (data response, `reg_tt_err_unc`), `m_canfd_mram.sv:392-395` (ECC events).
- Behaviour: FACT. A word address outside the RAM returns `tt_err` without a RAM access; a RAM acknowledge sets `reg_tt_err` only for an uncorrectable error and `reg_tt_err_cor` for a corrected one (`PARA_CANFD_SAF_RAM_EN` = 1). In the TT block, an error or uncorrectable response clears `reg_cache_loading`, `reg_cache_valid` and `reg_prev_valid` and sets only `reg_evt_ram_flt`; `tt_fail`, `cfe` and INIT are not touched, and since the cache start is a one-shot pulse at the INIT edge (line 376) TT stays inactive until the next INIT. A corrected word is stored and loading continues. No defect found; the cited TEST-073 is listed as verification backlog in the HDS table.
- Expected: REQ-TT-020 and HDS 10.13.11: failed load invalidates the partial cache, keeps TT inactive and reports the RAM fault only; corrected data is accepted.
- Result: `pass`
- Related: none
- Reqs: REQ-TT-020
- VN: Xử lý lỗi range và ECC khi nạp trigger cache đúng với spec: cache bị vô hiệu, chỉ báo RAM fault, dữ liệu corrected vẫn được chấp nhận.

### RI-110 Dead CSR fields L2_SEL and EECS (DEC-180)

- Scope: DEC-114, DEC-179, DEC-180; `spec/csr`, HDS CSR section; REQ-TT-001 (level selection by parameter).
- RTL: `csr/m_vlsit_csr_canfd.sv:828-903` (TT output ports), `csr/m_vlsit_csr_canfd.sv:5317-5350` (cfd_tt_cfg layout), `m_canfd_tt.sv:41-49` (build parameters).
- Behaviour: FACT. `cfd_tt_cfg` has refo [20:14], ccm [13:8], tm_prio [5:3], tm_en [2] and tt_mode [1:0]; bits [7:6], formerly `eecs` and `l2_sel`, are reserved and no field, port or signal named l2_sel or eecs exists in the RTL. The level is chosen only by PARA_CANFD_TT_L2_EN and PARA_CANFD_TT_EXTSYNC_EN. The HDS mentions the two fields only in the decision history rows (line 1415, DEC-179 and DEC-180 at lines 1480-1481), not in the CSR tables or in `spec/csr/debug.json`; `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md` also records the removal. No residue found.
- Expected: after DEC-180 neither the CSR map nor the specification text defines the two fields.
- Result: `pass`
- Related: none
- Reqs: REQ-TT-001
- VN: Hai field L2_SEL và EECS đã được loại bỏ khỏi RTL và khỏi bảng CSR của spec, chỉ còn trong lịch sử decision nên không có sai lệch.

### RI-111 Static contract: top ports and parameters against HDS sections 6 and 8

- Scope: HDS sections 6 and 8, requirement R-020 of the review skill; the 50 ports and 46 documented parameters of `m_canfd_top`.
- RTL: `m_canfd_top.sv:17-210` (47 parameters), `m_canfd_top.sv:264-330` (50 ports).
- Behaviour: `vlsit_crosscheck.py` was run against `m_canfd_top` only (the script otherwise selects the CSR module as top because the CSR instance is not recognised). All 50 ports match in name, direction and width. All 46 spec parameters match in name and default once `32'dN` is normalised to `N` (the script reported 46 false default mismatches for that reason). The RTL has one parameter that the HDS table does not list: `PARA_CANFD_TXH_PIPE_STAGES` (default 0, `m_canfd_top.sv:118`), used by the Tx handler pipeline. At the RTL side the parameter is a 32-bit `logic` vector for every entry, so no width mismatch exists. Legal ranges are not enforced by the RTL, see the findings of the parameter item of group E.
- Expected: every port and parameter of the HDS table exists in the RTL with the same name, direction, width and default, and the RTL has no undocumented parameter (R-020).
- Result: `issue`
- Related: F-50
- Reqs: none (static contract)
- VN: 50/50 cổng và 46 tham số khớp tên, hướng, độ rộng, default; chỉ thiếu `PARA_CANFD_TXH_PIPE_STAGES` trong bảng tham số của HDS.

### RI-112 Lint and elaboration over 21 parameter configurations

- Scope: HDS section 14 (RTL contract), the lint history `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md`; 13 configurations of `lint/lint_20261205/configs.txt` plus 8 added by this review (classic, no_tdc, dmahs_tsext, tt_extsync, cell1, data12_rxf1, pn1_rxbuf0, saf2_dcls_tt).
- RTL: `m_canfd_top.sv:17-210` (parameters overridden with `-G`), `csr/m_vlsit_csr_canfd.sv:6872-7076` (SELRANGE), `m_canfd_top.sv:360` (UNUSEDSIGNAL).
- Behaviour: each configuration was run with Verilator 5.055 `--lint-only -Wall -Wno-fatal` in the simulation and the synthesis (`VLSIT_SYNTHESIS`, cell models) branch, each with and without `lint/vlsit_canfd_waiver.vlt`, and with slang 12.1 `--top m_canfd_top` (synthesis branch): 21 x 5 = 105 runs. Result: 0 errors in every run and 0 slang warnings in every configuration. Verilator without waiver: 102 warnings (full, synthesis branch) up to 235 (fdlite_d16); with the waiver file every configuration leaves 29 warnings (28 SELRANGE in the generated CSR file plus 1 UNUSEDSIGNAL `w_cfg_can[117]`), and `pn1_rxbuf0` leaves 50 (49 SELRANGE). The SELRANGE warnings index `w_cfd_pnf_id_value[4..7]` and `w_cfd_pnf_dm1_value[4..7]` inside a branch guarded by `PARA_CFD_PNF_ID_COUNT > 4`, which is a constant false for the default four entries, so the branch never executes. The previous report states 0 warnings with the waiver at Verilator 5.053; the new Verilator 5.055 reports SELRANGE in a dead branch that 5.053 did not. The dead-register check (yosys-slang) found 0 dead registers in the default, all_off and all_on configurations.
- Expected: LINT.md section 1 states that with the waiver file every one of the 26 lint runs gives 0 warnings and 0 errors; HDS 14 expects a clean lint in every supported configuration.
- Result: `issue`
- Related: F-82
- Reqs: none (evidence item)
- VN: 105 lần chạy lint/elaboration: 0 lỗi, slang 0 cảnh báo; với file waiver còn 29 cảnh báo SELRANGE/UNUSEDSIGNAL lành tính do Verilator 5.055 mới.

### RI-113 VLSIT RTL rule check of the current RTL

- Scope: the VLSIT RTL design rules (rule checker v2 of the `vlsit-rtl-generator` skill) applied to all 37 RTL files; HDS section 14.
- RTL: `m_canfd_bsp.sv:636-1500` (COM-13 x130), `m_canfd_txh.sv`, `m_canfd_eml.sv`, `m_canfd_pwr.sv`, `m_canfd_btl.sv`, `m_canfd_rxh.sv`, `m_canfd_ts.sv`, `m_canfd_tt.sv` (COM-13 x50 in total), `m_canfd_tt.sv:908,944` (R-019), `m_canfd_regpar_map.svh:1` (HIE-01, FIL-01, SEC-8.1).
- Behaviour: `vlsit_rtl_check.py check rtl` gave RESULT FAIL with 266 ERROR rows and 216 WARN rows. By rule: COM-13 180 (several independent assignments of one signal inside one always block; 130 in `m_canfd_bsp.sv`), NAM-TBL 31, CMT-05 15, FIL-06 9, PAR-01 7 (localparams outside the parameter port list), COM-11 5 (nesting depth 5 or 6), NAM-07 3, ARI-05 2 (remainder operator at `m_canfd_bsp.sv:705`, `m_canfd_pn.sv:125`), COM-07 2, FIL-05 2, R-019 2 and one each of HIE-01 and SEC-8.1 in `m_canfd_regpar_map.svh`. Compared with `lint/lint_20261205/rule_check_rtl_20261205.md` (317 rows), 180 rows are new: the earlier report contains no COM-13 row (INFERENCE: the rule was added to the checker after 2026-12-05); the other rules have the same counts. COM-13 marks places where the last of several assignments wins; each is a candidate for a priority bug (the group B review read the `m_canfd_bsp.sv` places). No waiver for any rule exists in the repository.
- Expected: the RTL passes the VLSIT rule check, or each remaining row has an approved waiver (HDS 14.3 says no waivers were approved).
- Result: `issue`
- Related: F-83
- Reqs: none (evidence item)
- VN: rule check hiện FAIL với 266 ERROR (180 là COM-13 mới, 130 trong m_canfd_bsp.sv), chưa có waiver nào.

### RI-114 Age and completeness of the verification, lint, CDC, RDC, SDC and synthesis evidence

- Scope: R-022 and R-023 of the review skill; artefacts under `lint/`, `review/`, `constraints/`, `verification/`, `spec/`.
- RTL: `m_canfd_top.sv:1-262` (the design the evidence claims to cover), `constraints/m_canfd_top.sdc`.
- Behaviour: the artefact scanner found 228 artefacts (cdc 81, lint 30, rdc 2, timing 23, verification 57, other 35). File dates of a git checkout all equal the checkout time and carry no information, so the age was judged from the git history: the RTL last changed in commit 2fed1f8 (2026-12-09 07:27 +0700, DEC-182/183) and before that in c104ef7 (2026-12-06, DEC-179..181). The lint run, its 26 logs and the rule-check report are of 2026-12-05 and therefore older than both RTL commits: STALE. The CDC and RDC reports of 2026-12-08 precede commit 2fed1f8 of 2026-12-09, which says it contains CDC/RDC fixes: STALE (the group E review found their SDC, timestamp, `i_saf_inj` and tx_permit findings closed in the current RTL). The SDC `constraints/m_canfd_top.sdc` is a reference with informative values, with no STA report. No gate-level synthesis report with a named library exists (SYN.md is generic synthesis without a library), so R-008 numbers are proxies. The scanner reports no synthesis artefact. No simulation result newer than the RTL was re-run in this review.
- Expected: evidence is newer than the RTL it covers; an absent artefact is a gap, not a pass (R-022, R-023).
- Result: `issue`
- Related: F-84, F-85
- Reqs: none (evidence item)
- VN: lint, CDC, RDC cũ hơn commit RTL 2fed1f8 nên STALE; chưa có STA hay netlist tổng hợp với thư viện.

## 3. Potential bugs

Each potential bug found by the item analysis: the scenario that triggers it, what happens, what should happen, the consequence and how to confirm it. Confidence `FACT` means the code, a tool log or an executed width check shows it; `INFERENCE` means reasoned from the code and not yet shown by a test, which the `Confirm` field names. Các potential bug dưới đây có nhãn FACT hoặc INFERENCE; INFERENCE cần test định hướng.

### PB-01 Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick

- Location: `m_canfd_btl.sv:359-436` (branch order); the affected branches are `m_canfd_btl.sv:379-382` (SEG1 lengthen) and `m_canfd_btl.sv:395-398` (SEG2 shorten).
- Trigger: any accepted non-restart soft resynchronization in nominal or data phase of a receiver or a transmitter in the nominal phase: a recessive-to-dominant edge in SEG1 with phase error greater than SJW (lengthen) or in SEG2 with error greater than SJW (shorten). Any SJW and any brp are affected; the edge may also coincide with the sample tick.
- Behaviour: In the clock of such an edge `w_edge_accept && !w_edge_noop` is true, so the first branch of the if / else-if chain is taken. These two branches only update `reg_len1` or `reg_len2` and `reg_synced`; the `else if (w_tick)` body (advance of `reg_t`, sample, wrap) and the `reg_div` increment are not executed, so `reg_t` and `reg_div` hold for one CAN clock. With SEG1 lengthening, the sample point moves by sjw x m + 1 clocks (for m = 1, SJW + 1 tq). With SEG2 shortening, the next cell start comes only sjw x m - 1 clocks earlier (worked trace m = 1, len1 = 8, len2 = 3, SJW = 1, edge at t = 9: the next t = 0 comes after 3 clocks, the same as without the correction). If the edge clock is the tick where `reg_t == reg_len1`, the sample is not taken on that clock. FACT for the code structure and for the model (`can_bit_timing_model.py` advances in these cases); the clock numbers are my derivation and were not simulated.
- Expected: HDS 10.6.4 and the model: lengthen PHASE_SEG1 or shorten PHASE_SEG2 by SJW time quanta and continue counting on the same clock (REQ-BTL-003); the oscillator-tolerance calculation of REQ-BTL-009 assumes exactly SJW.
- Impact: protocol timing deviation of one CAN clock per correcting resync: the node over-corrects by +1 clock when lengthening and under-corrects by 1 clock when shortening (m = 1, SJW = 1: no shortening). The loss of correction capability reduces the real oscillator tolerance below the programmed one and can give a wrong sample at high bit rates with m = 1. The fix of the earlier bug F1 (stall on a no-op edge) removed the stall only for `w_edge_noop`.
- Severity: `High`
- Confidence: `INFERENCE`
- Confirm: directed simulation with brp = 1 and 2, SJW = 1 and 2, an edge in SEG2 with error > SJW and one in SEG1, comparing the sample and `tx_point` clock with `can_bit_timing_model.py` (this is TEST-036, which has no testbench); also a formal property: the distance between two consecutive sample strobes equals the programmed bit length plus the signed correction.
- Verdict: `fix`
- Fix: let the tick processing run on non-restart soft syncs: compute the edge action as separate variables (new len1 / len2 / `reg_synced`) and execute the `w_tick` body, the `reg_div` update and the wrap check in every clock; only the restart branches (hard sync, SEG1 with t <= SJW, SEG2 with error <= SJW) keep overriding `reg_t` and `reg_div`.
- Why: the lengths are changed in the same clock and the counters still advance as in the model, so the sample point moves by exactly SJW quanta and the cell shortens by exactly SJW quanta.
- Items: RI-04
- VN: Nhánh soft resync (kéo dài SEG1 hoặc rút ngắn SEG2) làm đứng reg_t và reg_div một clock nên sample point lệch +1 clock và phần rút ngắn bị thiếu 1 clock so với model.

### PB-02 Bus-off recovery is not treated as bus integration by the BTL

- Location: `m_canfd_bsp.sv:773-778` (`o_bus_integrating`, `o_hard_sync_en`); also `m_canfd_bsp.sv:546` (`w_bo_recover`).
- Trigger: a node in bus-off with recovery started (state `ENUM_ST_BUS_OFF`, INIT cleared) while the bus carries traffic; strongest with `efbi` = 1 and a short dominant pulse on the bus.
- Behaviour: `o_bus_integrating = (state == INTEG)` only and `o_hard_sync_en` is INTEG, IDLE, INTERM with count != 0, or SUSP; BUS_OFF is in neither. In `m_canfd_btl.sv:272-279` the filtered edge needs `i_bus_integrating`, and the hard sync needs `i_hard_sync_en`; in BUS_OFF the raw edge is taken (no `efbi` filter) and it is only a soft resync, so the bit phase is not aligned to the traffic during the 128 x 11 recessive count. FACT for the signal definitions, INFERENCE for the effect (not simulated).
- Expected: REQ-BTL-004 (filter applies during bus integration and bus-off recovery), REQ-BTL-010 (hard-synchronize on eligible edges while integrating), HDS interface table 14.2 line 2831: `i_bus_integrating` is "bus integration or bus-off recovery", DEC-129.
- Impact: with `efbi` = 1 a 1-quantum dominant pulse can restart the recessive count in bus-off recovery as a normal edge instead of being filtered (or, without efbi, the counter keeps running on an unsynchronized sample phase), so recovery time or the 11-bit count differs from the specification; the sample phase can be up to half a bit away from the real bit boundaries.
- Severity: `Medium`
- Confidence: `INFERENCE`
- Confirm: `tb_sys_boff` extended with `efbi` = 1 and a 1-tq dominant glitch during recovery, plus a case with the bus traffic offset by half a bit at the start of recovery; assert `bus_integrating` high in BUS_OFF with INIT = 0.
- Verdict: `fix`
- Fix: in `m_canfd_bsp.sv:773-778` add `| w_bo_recover` (or `(state == ENUM_ST_BUS_OFF) & ~i_cfd_ctrl_init`) to `o_bus_integrating` and to `o_hard_sync_en`, and check that the idle counter keeps being cleared by `i_sync_edge` in BUS_OFF (`m_canfd_bsp.sv:1772`).
- Why: the BTL then applies the same hard synchronization and edge filter in the recovery as in the integration, as the HDS requires.
- Items: RI-05
- VN: Trong BUS_OFF cờ o_bus_integrating và o_hard_sync_en bằng 0 nên recovery không hard sync và không lọc glitch bằng efbi như spec yêu cầu.

### PB-03 Rx timestamp is not captured for a frame received after a lost arbitration

- Location: `m_canfd_bsp.sv:1502-1506` (arbitration loss), `m_canfd_bsp.sv:1436` and `m_canfd_bsp.sv:1547` (the only loads of `reg_rx_timestamp`), `m_canfd_bsp.sv:822` (`o_rx_sof_sample` excludes own start and join); `m_canfd_ts.sv:82`.
- Trigger: the node starts a transmission (`w_tx_start` at the transmit point, or `w_tx_join` on another node's SOF), loses arbitration, and receives the winning frame.
- Behaviour: at `w_tx_start` the SOF stamp goes to `reg_tx_timestamp` only (`w_tx_sof_sample`), and `w_rx_sof_start` is false later because the state is already SOF. With `w_tx_join`, `w_rx_sof_start` is true and `reg_rx_timestamp <= i_rx_timestamp_can` (1436) loads the TS module's held value, since `o_rx_sof_sample` is masked by `~w_tx_join`, so the TS output is the old register and not the live counter. At `w_arb_loss` (1502-1506) only `reg_tx_role` and `reg_rx_store_en` change. At `w_rx_store_end` with `reg_tx_role = 0` the value `reg_rx_timestamp` is stored in the frame word (758). INFERENCE: the Rx element of that frame carries the timestamp of the previous received frame (or 0 after reset).
- Expected: REQ-TS-002 / DEC-068: the counter is captured at the SOF sample point for received frames and stored in the Rx element.
- Impact: wrong data in the Rx element (timestamp) for every frame received after a lost arbitration, a normal event on a multi-master bus; time-stamping applications get a stale value.
- Severity: `High`
- Confidence: `INFERENCE`
- Confirm: system test with two nodes that start simultaneously, the DUT losing, with ts_sel = 1; compare `rx.timestamp` with the Tx stamp of the same SOF (add this case to TEST-020/091); an assertion that `reg_rx_timestamp` equals the SOF stamp at `w_rx_store_end` for every frame.
- Verdict: `fix`
- Fix: at `w_arb_loss` (and in the `w_tx_join` path) load `reg_rx_timestamp <= i_tx_timestamp_can`, or drive the TS module's Rx capture with `w_rx_sof_start | w_tx_start | w_tx_join`.
- Why: the stamp of the node's own SOF is the SOF time of the received frame; once it is in `reg_rx_timestamp` the existing store path delivers it.
- Items: RI-08
- VN: Khi node thua arbitration, reg_rx_timestamp không được nạp từ timestamp SOF của Tx nên frame nhận được mang timestamp của frame trước.

### PB-04 Stale reg_err_del_count shortens an overload delimiter

- Location: `m_canfd_bsp.sv:1681-1706` (second casez, arm `3'b01?` at 1691-1693 does not clear reg_err_del_count); read at `m_canfd_bsp.sv:984-986,1228`
- Trigger: any frame ends with an error frame or overload frame (ERR_DEL completes, reg_err_del_count stays 7), then a dominant bit appears in intermission bit 1 or 2 (reactive overload) or ovl_en with a full Rx FIFO requests an LLC overload in intermission bit 1; or a second overload follows a first one.
- Behaviour: at the end of the first delimiter reg_err_del_count==7 and is not changed (only incremented below 7). INTERM -> OVL does not touch it; the six overload flag bits are sent; in ERR_DEL the first sample finds count==7: if recessive, w_err_del_done is true and the FSM goes to INTERM after ONE recessive bit; if dominant (another node's flag still running) `i_sample && count==7 && !wire` starts yet another overload at once (bsp:1228). Only a frame start (1582), w_err_detect (1590) or a dominant ERR_DEL sample (1702) clears the count.
- Expected: REQ-FUNC-014 and REQ-FUNC-018: an overload delimiter completes only after eight consecutive recessive samples; a dominant sample at the last bit starts a new overload one bit later (HDS 10.8, ISO 11898-1:2024 6.6.7).
- Impact: protocol violation on the bus: the node enters intermission and may start a SOF while other nodes are still inside their 8-bit overload delimiter, which they see as a form error (error frames) or as a new overload; throughput loss and false error counting (REC/TEC) in a network that uses overload after an error frame.
- Severity: High
- Confidence: FACT
- Confirm: directed test (BFM or bus injector): force an error frame, then force a dominant bit in intermission bit 1 after the error delimiter; count recessive bits after the overload flag and expect 8 before intermission starts; formal/SVA: `ERR_DEL entered from OVL |-> reg_err_del_count == 0` and 'overload delimiter length == 8 recessive'.
- Verdict: fix
- Fix: clear the counter whenever a flag state completes: in the `3'b01?` arm of the second casez (bsp:1691-1693) add `reg_err_del_count <= 4'd0;` (also safe for the error-flag path, where it is already 0).
- Why: ERR_DEL then always starts at 0 for error, reactive-overload and LLC-overload paths, and the dominant-at-count-7 test cannot fire before seven recessive samples were seen.
- Items: RI-24
- VN: reg_err_del_count giữ giá trị 7 sau delimiter đầu nên overload delimiter sinh ra trong intermission chỉ dài 1 bit; cần xóa bộ đếm khi kết thúc cờ.

### PB-05 Stale reg_interm_count after INTERM -> OVL shortens the following intermission

- Location: `m_canfd_bsp.sv:1650-1655` (INTERM branch increments in the same cycle as the exit to OVL); cleared only at `m_canfd_bsp.sv:1580` (frame start); used at `m_canfd_bsp.sv:611,778,1202-1205`
- Trigger: dominant bit in intermission bit 1 or 2, or an LLC overload request (ovl_en, rx_frame_full, first intermission bit); then the overload frame completes and the FSM re-enters INTERM.
- Behaviour: at the sample of intermission bit 1 (count 0) or 2 (count 1) w_frame_step is true and the 3'b001 arm executes `reg_interm_count &lt;= count + 1` while the FSM goes to OVL; nothing resets the counter in OVL/ERR_DEL, so the intermission after the overload starts at count 1 or 2 and ends after 2 or 1 recessive bits (exit at count==2); hard sync is enabled in its first bit (count != 0), a dominant sample at count 2 is taken as SOF (bit 1 of the new intermission), and the second LLC overload (needs count==0, bsp:1204) can never happen.
- Expected: ISO 11898-1:2024 6.6.7 / REQ-FUNC-018: intermission is three bits; a dominant bit in intermission bit 1 or 2 is an overload condition; two LLC overloads allowed; hard sync not allowed in the first intermission bit (HDS 10.6).
- Impact: wrong protocol timing after every overload frame that started in the intermission: the node may begin its SOF one or two bits early, which other nodes treat as an overload trigger, producing a chain of overload frames.
- Severity: High
- Confidence: FACT
- Confirm: directed test with a dominant injection in intermission bit 1 (and bit 2) then measure recessive bits between the overload delimiter and the next SOF (expect 3); SVA: `(state==INTERM && $past(state)==ERR_DEL) |-> reg_interm_count == 0`.
- Verdict: fix
- Fix: clear reg_interm_count to 0 whenever the FSM is not in INTERM, for example add `reg_interm_count <= 4'd0;` to the ENUM_ST_ERR_FLAG / ENUM_ST_OVL arm of the 3'b001 case (bsp:1662-1672) or, safer, clear it on `w_fsm_bsp_nxt_state == OVL`.
- Why: every entry of INTERM from ERR_DEL then starts at 0 and the three-bit rule and the two-LLC-overload condition work again.
- Items: RI-24
- VN: reg_interm_count không về 0 khi INTERM chuyển sang OVL nên intermission sau overload chỉ còn 1-2 bit; cần xóa bộ đếm khi vào cờ overload.

### PB-06 SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD)

- Location: `m_canfd_bsp.sv:607-612` (IDLE term `reg_idle_count >= LPARA_IDLE_BITS`); counter at `m_canfd_bsp.sv:1749-1764`; same threshold in `m_canfd_bsp.sv:613-615`
- Trigger: ISO FD frame whose ACK phase has two dominant bits (ACK slot and ACK-delimiter position, accepted by REQ-FUNC-013), followed by a frame whose SOF is in the first bit after the intermission (the normal back-to-back case).
- Behaviour: reg_idle_count restarts at every dominant sample, including the dominant ACK-delimiter position: count after the ACK delimiter = 0, after 7 EOF bits 7, after 3 intermission bits 10. In IDLE the SOF term needs count >= 11, so the dominant SOF sample is not a w_rx_sof_start (FSM stays IDLE, receive registers/stuffer not initialised, no ACK, no join), and the count restarts at 0; the node ignores that frame until it sees 11 recessive bits after it. w_tx_start only needs count >= 3, so a node with a pending frame still starts normally.
- Expected: REQ-FUNC-001/022: a dominant bit in the first bit after intermission is a SOF (bus idle starts after the intermission, ISO 11898-1:2024 6.6.7.3, 6.6.8).
- Impact: a receiver loses the first frame that follows a frame with a 2-bit dominant ACK phase (data loss at that node, no ACK from it, a pending transmitter does not join arbitration).
- Severity: High
- Confidence: FACT
- Confirm: directed test: node A sends ISO FD frame, two other nodes acknowledge one bit apart so ACK slot and delimiter are dominant; the next frame starts at the first idle bit; check the DUT receives it. SVA: `state==IDLE && !sample_val && sample && count&lt;11 |-> ##1 state==ID_A` (should fail at present).
- Verdict: fix
- Fix: use the same short threshold as w_tx_start for the IDLE SOF and for w_rx_sof_pre, e.g. `reg_idle_count >= 4'(LPARA_INTERM_BITS)`, or make the dominant ACK-delimiter position not clear the count; check INTEG and bus-off recovery paths that rely on the 11 count (they use their own comparisons at bsp:1006-1007, 1772-1774).
- Why: IDLE is only entered after INTEG (11 recessive) or the intermission, so any dominant sample in IDLE is a SOF.
- Items: RI-25
- VN: idle_count chỉ đạt 10 sau ACK delimiter dominant nên SOF ở bit idle đầu tiên bị bỏ qua; nên hạ ngưỡng ở trạng thái IDLE.

### PB-07 Acknowledged remote frame gives no rx_success when PARA_CANFD_RTR_EN=0

- Location: `m_canfd_bsp.sv:993-994` (w_rx_end_good), `m_canfd_bsp.sv:1980-1983`; consumer `m_canfd_eml.sv:141`
- Trigger: PARA_CANFD_RTR_EN=0 build; a Classic remote frame is on the bus; the node is error passive (REC >= 128) or REC > 0.
- Behaviour: the node ACKs the frame (ACK rule has no RTR_EN term) and processes it to the end of EOF without error, but w_rx_end_good is 0, so reg_evt_rx_success is not pulsed and EML never decrements REC for it.
- Expected: ISO 11898-1:2024 8.1.4: every successful reception decrements REC; REQ-FUNC-002 only asks that the frame is not stored.
- Impact: in an RTR_EN=0 build a node that only sees remote frames cannot leave error passive (REC stays), and REC is higher than in any compliant node; only visible with REC > 0 (error-passive recovery).
- Severity: Medium
- Confidence: FACT
- Confirm: CFG-MIN style test: raise REC with errors, then send remote frames with another node and read cfd_ec / REC; expect decrement.
- Verdict: fix
- Fix: split the event: `reg_evt_rx_success <= w_tx_end_good & ~tx_role & rx_store_en` (valid reception, independent of RTR_EN) and keep the RTR_EN term only on reg_rx_frame_valid_can.
- Why: the REC decrement then depends only on the protocol outcome and the stored/not-stored decision stays local.
- Items: RI-28
- VN: Khi RTR_EN=0 remote frame nhận đúng vẫn được ACK nhưng không có sự kiện rx_success nên REC không giảm.

### PB-08 Stale reg_err_passive masks the bit error of an overload flag

- Location: `m_canfd_bsp.sv:913-916` w_flag_bit_err (`~reg_err_passive` also for state OVL); reg_err_passive written only at `m_canfd_bsp.sv:1516-1521`
- Trigger: node error passive; an error frame with a passive flag was sent (reg_err_passive=1); later an overload frame is sent; a recessive bit is read while the node sends an overload flag bit (bus fault or clock mismatch).
- Behaviour: for state OVL the term `~reg_err_passive` is 0, so w_flag_bit_err is false and no bit-error-in-flag event (evt_tx/rx_bit_err_flag, +8) is produced, although an overload flag is always dominant.
- Expected: ISO 11898-1:2024 8.1.4 (bit error while sending an active flag, including an overload flag, increments the counter by 8).
- Impact: missing +8 counter step in a rare fault condition of an error-passive node; no hang.
- Severity: Low
- Confidence: FACT
- Confirm: assertion `OVL && sample && wire_recessive |-> evt_*_bit_err_flag` with reg_err_passive forced 1.
- Verdict: fix
- Fix: make the term `~((state==ERR_FLAG) & reg_err_passive)` as already done for w_flag_done (bsp:980).
- Why: the passive exemption then applies only to ERR_FLAG.
- Items: RI-24
- VN: reg_err_passive cũ làm mất phát hiện bit error trong cờ overload của node error-passive; chỉ áp dụng ngoại lệ passive cho ERR_FLAG.

### PB-09 Join blocked in IDLE for a former error-passive transmitter after its suspend time

- Location: `m_canfd_bsp.sv:595-603` (`~(i_err_passive & reg_tx_role)` for state IDLE and INTERM)
- Trigger: error-passive node sent a frame, waited the 8-bit suspend time (SUSP), has a record pending and another node's SOF arrives in the first idle bit (before the node's own start).
- Behaviour: reg_tx_role is still 1 (cleared only at a SOF), so w_tx_join is false, the node receives that frame and holds its record to the next frame.
- Expected: REQ-FUNC-022: no join when the node was an error-passive transmitter of the previous frame (suspend time); after the suspend time the node is free to transmit (ISO 6.6.7.4, 6.6.8), so it should take part in the arbitration.
- Impact: a one-frame delay of a possibly higher-priority message (priority inversion), no wrong bits on the bus.
- Severity: Low
- Confidence: INFERENCE
- Confirm: directed test with an error-passive node (TEC >= 128) sending a frame, a pending record, and a second node starting at the first idle bit after the suspend.
- Verdict: waive
- Fix: if confirmed, apply the exclusion only in INTERM: `~((state==INTERM) & i_err_passive & reg_tx_role)`.
- Why: SUSP already prevents any start in the 8 bits; IDLE is after the suspend time.
- Items: RI-25
- VN: Node error-passive đã qua thời gian suspend vẫn bị chặn join ở IDLE vì reg_tx_role còn 1; chỉ nên chặn ở INTERM.

### PB-10 Classic frame sent with DLC code 9..15 when an FD-flagged element is sent with FD disabled

- Location: `m_canfd_bsp.sv:513-529` (clamps keyed to raw `w_tx_header1[5]`), `m_canfd_bsp.sv:1385-1389`; `m_canfd_txh.sv:769-771`
- Trigger: Tx element with FDF=1 and DLC 9..15 while fdoe=0 (or PARA_CANFD_FD_EN=0).
- Behaviour: reg_tx_fd is 0 so the frame is Classic, but w_tx_dlc_cfg keeps the FD DLC code (the Classic clamp needs header1[5]==0), so the DLC field carries 9..15; the data length is corrected to 8 bytes by the rx path (bsp:1470-1471) so the frame is parsable.
- Expected: REQ-FUNC-001: CC transmission shall use a DLC code no greater than 8.
- Impact: protocol conformance deviation (DLC 9..15 in a Classic frame, legal to receive but not to send per HDS); no data corruption.
- Severity: Low
- Confidence: FACT
- Confirm: directed test with such an element; check the DLC bits on the wire.
- Verdict: fix
- Fix: key the Classic clamp to the effective format: use `w_eff_fd = w_tx_header1[5] & (PARA_CANFD_FD_EN==1) & i_cfd_ctrl_fdoe & ~w_tx_header0[29]` instead of w_tx_header1[5] in p_com_tx_len.
- Why: the DLC, length and wire format then derive from the same decision as reg_tx_fd.
- Items: RI-15
- VN: Element có cờ FDF khi FD tắt vẫn gửi mã DLC 9-15 trong frame Classic; dùng cờ FD hiệu dụng cho phần clamp.

### PB-11 Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error interrupt

- Location: `m_canfd_bsp.sv:1902` (capture condition), `m_canfd_bsp.sv:951-954` (CRC flag start), `m_canfd_bsp.sv:1956-1957`
- Trigger: any Classical CAN or ISO FD frame whose CRC (or ISO stuff count) mismatches at a receiver, with no other error in the frame (for example a bit flipped on the receiver input only).
- Behaviour: reg_crc_bad is set, the ACK is withheld and the error flag starts (ACK_DEL for CC, CRC_WAIT for FD), reg_evt_rx_err pulses (REC+1). Because w_crc_flag_start is mutually exclusive with w_err_detect (`~w_err_detect` in its definition), the capture `if (w_err_first || w_del_form_err)` at 1902 is never true, so reg_err_start stays 0, reg_err_code keeps its old value, o_evt_err_arb/o_evt_err_dat never pulse and cfd_lec/cfd_dlec do not change. The default branch 3'b110 of the code selector at 1905-1912 is unreachable.
- Expected: REQ-ERR-004 and the HDS interrupt table: the protocol-error flag and the last error code are written for a CRC error too; 10.8.4 "the first error of a frame sets the error flag and the last error code".
- Impact: software cannot see a CRC error: LEC never reports CRC, the arbitration/data protocol-error interrupt is not raised; diagnostics and the AUTOSAR error reporting that rely on them miss the most common bus error.
- Severity: High
- Confidence: FACT
- Confirm: directed test in which only the receiver sees a corrupted CRC bit (force `i_sample_val` or `i_can_rx` of one node): expect cfd_lec = 6 (CRC) and per_arb (CC) or per_arb/per_dat (FD); or an SVA `w_crc_flag_start |-> ##1 reg_err_start`.
- Verdict: fix
- Fix: in the capture block add the CRC start as a first-error source, for example `if (w_err_first || w_del_form_err || (w_crc_flag_start && !reg_err_seen))` with `reg_err_code <= 3'b110` when w_crc_flag_start, set reg_err_seen, and take the phase from the frame (an FD frame with BRS carries its CRC in the data phase; the flag itself starts after the return to nominal timing, so i_data_phase is 0 there). The designer decides the phase of an FD CRC error.
- Why: the first-error mechanism and the interrupt events (reg_err_start) then see the CRC error exactly once per frame.
- Items: RI-34, RI-35
- VN: Lỗi CRC ở receiver không được ghi vào LEC/DLEC và không phát ngắt vì w_crc_flag_start không đi qua nhánh capture first-error.

### PB-12 Counter mirror (SM-06) lacks the restricted-operation hold and raises a false safety fault

- Location: `m_canfd_eml.sv:304-315`
- Trigger: PARA_CANFD_SAF_CNT_EN=1, cfd_ctrl.rest=1 (restricted operation), the node receives a frame with an error (or a frame that decrements a non-zero REC).
- Behaviour: the main counters hold (`m_canfd_eml.sv:167-169`) but the mirror counts: after the first error REC mirror = 1, main = 0; o_saf_fault = (mirror != main) is high at once and stays high until enough successful receptions realign them. The BSP produces rx_err and rx_success events in restricted operation (`m_canfd_bsp.sv:1921-1922`, `1980-1983`) because it does not gate them.
- Expected: the mirror equals the primary counters in every mode (HDS 10.8.3: "compared with the primary counters every cycle").
- Impact: a spurious SM-06 safety fault in a supported configuration, which, with a stop reaction enabled in cfd_saf_rct, forces INIT and stops the node.
- Severity: High
- Confidence: FACT
- Confirm: directed test with SAF_CNT_EN=1, rest=1, one corrupted frame: o_saf_fault must stay 0; or a concurrent assertion `(reg_tec_mirror == reg_tec) && (reg_rec_mirror == reg_rec)`.
- Verdict: fix
- Fix: add `else if (i_cfd_ctrl_rest) begin reg_tec_mirror <= reg_tec_mirror; reg_rec_mirror <= reg_rec_mirror; end` before the `else` in p_ff_safety_mirror (same order as the main counters).
- Why: the mirror then follows the same hold as the main block, so the comparison tests the update logic instead of a mode.
- Items: RI-37
- VN: Mirror SM-06 không giữ giá trị khi restricted operation trong khi bộ đếm chính giữ, nên báo safety fault giả.

### PB-13 cfd_sts.rbrs and cfd_sts.resi read the wrong signals

- Location: `m_canfd_bsp.sv:801-802`
- Trigger: software reads cfd_sts after an FD frame with BRS and/or ESI set.
- Behaviour: o_sts_rbrs = i_data_phase, the live bit-rate phase of the BTL, which is 0 whenever the bus is not in a data phase (in particular after the frame); o_sts_resi = reg_rx_res, the reserved `res` bit, which is dominant in every legal FD frame. The latched values reg_rx_frame_brs and reg_rx_frame_esi (set at `m_canfd_bsp.sv:1538-1542`) are not used.
- Expected: REQ-ERR-004: flags of a received BRS frame and ESI readable; FD-10 "last-frame format snapshot" (M_CAN PSR.RBRS/RESI).
- Impact: RBRS reads 0 and RESI reads 0 for valid frames; software cannot rely on these two status bits (BRS and ESI are still present in the Rx element header).
- Severity: Medium
- Confidence: FACT
- Confirm: directed test: receive an FD frame with BRS=1, ESI=1 and read cfd_sts.rbrs/resi after the frame.
- Verdict: fix
- Fix: `o_sts_rbrs = reg_rx_frame_brs; o_sts_resi = reg_rx_frame_esi;` (the same pair that feeds the Rx element).
- Why: both registers are latched at the end of a stored frame together with reg_rx_frame_fd that already feeds rfdf.
- Items: RI-38
- VN: rbrs lấy pha data hiện tại, resi lấy bit res thay vì ESI nên hai cờ này không phản ánh frame vừa nhận.

### PB-14 Dominant bit after an overload flag adds REC+8 (rule 2 applies to the error flag)

- Location: `m_canfd_bsp.sv:2008-2011`, `m_canfd_bsp.sv:1691-1693`
- Trigger: a receiver sends an overload flag (reactive or requested, `ENUM_ST_OVL`) and the next bit is still dominant (another node's overload flag started one bit later, or a dominant first delimiter bit).
- Behaviour: ENUM_ST_OVL and ENUM_ST_ERR_FLAG share the delimiter state ERR_DEL; leaving OVL clears reg_err_del_first_seen (`1691-1693`), so the first ERR_DEL sample being dominant sets reg_evt_rx_dom_after_flag and REC += 8 exactly as after an error flag.
- Expected: HDS 10.8.3 rule 2: "A receiver reads a dominant bit as the first bit after sending an error flag" (REF-007 8.1.4); the overload flag is not named.
- Impact: REC can rise by 8 per overload event in a normal network with staggered overload flags; a node under repeated overloads becomes error passive without an error.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: directed test: two nodes, one requests an overload (ovl_en with a full Rx FIFO) so that the other starts its overload flag one bit later; REC must not change on the first node.
- Verdict: fix
- Fix: qualify `reg_evt_rx_dom_after_flag` with a flag recording that the preceding flag was an error flag (for example `reg_flag_is_err` set when entering ERR_FLAG and cleared when entering OVL).
- Why: it limits the +8 to the case the standard lists; dom_seq8 (rule 6) keeps counting for both flag types.
- Items: RI-33
- VN: Bit dominant đầu tiên sau overload flag cũng bị cộng REC+8 trong khi luật 2 chỉ áp dụng cho error flag.

### PB-15 Overload-flag bit errors are not counted when the previous error flag was passive

- Location: `m_canfd_bsp.sv:913-916`, `m_canfd_bsp.sv:1515-1521`
- Trigger: the last error of the node was handled with a passive flag (`reg_err_passive`=1), and later an overload flag is sent and a recessive bus level is read during it.
- Behaviour: w_flag_bit_err requires `~reg_err_passive` for both ERR_FLAG and OVL, but reg_err_passive is written only at error detection and CRC flag start; an overload flag is always six dominant bits (`w_tx_logic_bit` = 0 in OVL, `m_canfd_bsp.sv:735`) whatever the old value of the register, so the bit-error check is skipped.
- Expected: rule 4/5: a bit error while sending an active error flag or an overload flag adds 8 (overload flags are never passive).
- Impact: missing TEC/REC +8 for overload-flag bit errors after a passive error; only observable when the bus is read recessive during an own overload flag.
- Severity: Low
- Confidence: FACT
- Confirm: directed test: make the node error passive, send an overload flag, force the bus recessive during it, compare counters.
- Verdict: fix
- Fix: `w_flag_bit_err = i_sample & ((state==ERR_FLAG & ~reg_err_passive) | state==OVL) & w_rx_wire_bit;`
- Why: the overload flag is treated as active regardless of the earlier error state.
- Items: RI-33
- VN: Lỗi bit trong overload flag bị bỏ qua khi lần lỗi trước là passive vì w_flag_bit_err dùng reg_err_passive cũ.

### PB-16 Pending passive-ACK decision survives an INIT and later adds TEC+8 to an unrelated error

- Location: `m_canfd_bsp.sv:1926-1945`
- Trigger: an error-passive transmitter gets an ACK error (reg_tx_passive_ack_pending=1) and INIT is set (or the CDC readiness drops) before its passive flag completes; later an error flag of any role completes.
- Behaviour: pending is cleared only at `reg_tx_passive_ack_pending && i_sample && ERR_FLAG && w_flag_done` (1934-1940); INIT forces the state to INTEG (`1241-1242`) without clearing it. At the next flag completion, even of a receiver error, the branch fires and pulses reg_evt_tx_err_count when a dominant bit was seen or is read at that sample (active flag: dominant).
- Expected: exception 1 relates to one transmit error; a later error must not add TEC+8 for it.
- Impact: spurious TEC+8 (and possible earlier bus-off) after INIT during a passive ACK error.
- Severity: Low
- Confidence: FACT
- Confirm: directed test: passive transmitter ACK error, set INIT during the flag, clear INIT, create one receive error: TEC must not move.
- Verdict: fix
- Fix: clear reg_tx_passive_ack_pending/dom_seen when w_init_abandon, `i_cfd_ctrl_init`, `~i_cdc_ready_can` or when the state leaves ERR_FLAG without flag_done.
- Why: the deferred decision is dropped with the frame it belongs to.
- Items: RI-33
- VN: Cờ pending của exception 1 không bị xóa khi INIT cắt ngang nên có thể cộng nhầm TEC+8 cho lỗi sau.

### PB-17 Hardware INIT load at bus-off is a single pulse and is lost against a coincident software write

- Location: `m_canfd_safe.sv:226-229`, `csr/m_vlsit_csr_canfd.sv:2628-2629`
- Trigger: the bus-off event pulse reaches the BUS domain in the same clock as an APB write to cfd_ctrl whose INIT bit is 0 (any write of other cfd_ctrl fields with INIT=0).
- Behaviour: w_cfd_ctrl_init_nxt takes the written bit when the write enable is set and ignores the hardware load in that clock; the event is a one-clock pulse and nothing repeats it (HDS line 2626: "the hardware repeats the load while init_ack of cfd_sts stays 0", not found in the RTL). INIT stays 0.
- Expected: REQ-ERR-003: on bus-off the IP shall set INIT; recovery starts when software then clears INIT.
- Impact: a bus-off node whose INIT is 0 is silent (BSP in BUS_OFF), but the recovery cannot start (no restart edge) until software notices bo=1 and toggles INIT; the interrupt `bus_off` is still raised.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: directed test that issues an APB write to cfd_ctrl (INIT=0) in the exact clock of the event crossing, or a formal property `bus_off_event |-> ##[1:5] init`.
- Verdict: fix
- Fix: make the load level-sensitive: keep a BUS-side pending bit set by the bus-off or stop event and cleared when cfd_ctrl.init reads 1, so the load repeats each clock until INIT=1 (as the HDS text describes).
- Why: a pending level cannot be lost to a same-clock write.
- Items: RI-36
- VN: Lệnh set INIT khi bus-off chỉ là một xung nên có thể bị mất khi trùng lần ghi cfd_ctrl với INIT=0, spec nói phần cứng lặp lại nhưng RTL không có.

### PB-18 Clock stop request in a sleeping partial-networking node sets INIT and blinds the wake-up frame filter

- Location: `m_canfd_pwr.sv:155-156`, `m_canfd_bsp.sv:1241-1242`, `m_canfd_bsp.sv:607-612`
- Trigger: the node is in SLEEP with pn_on=1 and filters on, the SoC raises i_clk_stop_req to stop only the BUS clock (the case `o_clkc_stop_ack` stays low for).
- Behaviour: w_stop_cond = request & bus idle & no frame & no Tx & ~INIT is true in SLEEP (the sleep does not set INIT); o_init_set_clk pulses and, with init_stp_en=1 (reset value), INIT is loaded. INIT forces the BSP to INTEG, where no SOF is accepted (w_rx_sof_start only in IDLE/INTERM/SUSP), so no rx_frame_start and no bit stream reaches m_canfd_pn; o_pn_active remains 1 and keeps the CAN clock requested, but a wake-up frame can no longer wake the node. INIT remains 1 after the request is withdrawn until software clears it.
- Expected: HDS 10.15.2/10.15.4: in SLEEP the BUS domain "may be stopped" while the CAN domain keeps the filter running; DEC-138: sleep does not set INIT because INIT stops the frame decoding that the filter needs.
- Impact: the PN node does not wake on its wake-up frame after a BUS clock stop (wake only by transceiver or dominant level if wake_bus=1).
- Severity: Medium
- Confidence: INFERENCE
- Confirm: system test: sleep with a matching filter, assert i_clk_stop_req, send the matching frame: expect o_wake_req; SVA `o_pn_active && frame_active_decoding`.
- Verdict: fix
- Fix: gate w_stop_cond (or the INIT request) with `~o_pn_active` and acknowledge the BUS clock stop from the sleep state without INIT when pn is active; or let the frame engine keep decoding under the stop-INIT.
- Why: the filter keeps its bit stream while the BUS domain is stopped.
- Items: RI-44
- VN: Khi node đang ngủ với partial networking và SoC xin dừng clock BUS, INIT bị set làm bộ lọc wake-up frame không còn thấy frame.

### PB-19 The transceiver wake source is edge-only; a wake level already high is lost

- Location: `m_canfd_wake.sv:73-74`, `m_canfd_pwr.sv:128-129`
- Trigger: i_trcv_wake rises while the node is in NORMAL (or WAKE_PEND/RESTART), stays high and the node then enters SLEEP (or the pin is high at reset release).
- Behaviour: reg_wake_trcv_event is `w_trcv_sync & ~reg_trcv_d`, a one-clock pulse, masked outside SLEEP_PEND/SLEEP; no pulse is generated while the level stays high, so the node sleeps although the wake level is present.
- Expected: HDS 10.15.5: "i_trcv_wake high" is the condition (level); REQ-PWR-005.
- Impact: lost wake-up when the transceiver holds the wake indication as a level until it is read; the node stays asleep until a new edge.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: directed test: raise i_trcv_wake in NORMAL, request sleep, observe o_wake_req (expected 1 after the entry).
- Verdict: fix
- Fix: in `m_canfd_pwr` convert the wake level into an event on entry (`w_wake_trcv_ev = i_wake_trcv_level & w_wake_listen & ~reg_wake_src_trcv`) or generate the pulse when listening starts.
- Why: the level is evaluated when the listening window opens, not only on its edge.
- Items: RI-43
- VN: Nguồn wake từ transceiver chỉ bắt cạnh lên nên mức wake đã cao trước khi vào sleep bị bỏ sót.

### PB-20 A rejected timing tuple blocks only the transmit start; the node still receives, acknowledges and signals errors

- Location: `m_canfd_bsp.sv:586`, `m_canfd_bsp.sv:602`, `m_canfd_bsp.sv:797`, `m_canfd_btl.sv:328-330`
- Trigger: software leaves INIT with a timing tuple that violates REQ-BTL (for example total below 8 TQ, data prescaler different from the nominal one).
- Behaviour: reg_timing_cfg_valid=0 and reg_cfg_fix_event=1 are computed during INIT only. After INIT is released, i_timing_cfg_valid is used only in w_tx_start, w_tx_join and o_sts_init_ack; the BTL runs with the clamped lengths loaded at the check, the BSP leaves INTEG, receives frames, acknowledges them and sends error flags with that rejected timing. reg_cfg_fix_event falls to 0 on the first clock without cfg_check, so cfd_sts.cfg_fix reads 0 while init_ack stays 1.
- Expected: REQ-ERR-005: an illegal tuple keeps INIT asserted and cfg_fix set until software corrects it.
- Impact: a node with an invalid tuple can disturb a bus (wrong ACK/error flags) and its status gives no cfg_fix indication.
- Severity: Medium
- Confidence: FACT
- Confirm: TEST-084 extended: program the nominal total of 5 TQ, clear INIT, observe `o_can_tx` and cfd_sts.cfg_fix while another node sends.
- Verdict: fix
- Fix: add `i_timing_cfg_valid` to the integration/idle gates (hold the BSP in INTEG and `w_tx_logic_bit` recessive while it is 0) and keep reg_cfg_fix_event set while reg_timing_cfg_valid=0.
- Why: the rejected configuration never reaches the bus and the flag stays until the tuple is corrected.
- Items: RI-39
- VN: Tuple timing sai chỉ chặn việc bắt đầu truyền, node vẫn nhận, ACK và gửi error flag với timing bị từ chối và cfg_fix tự xóa.

### PB-21 A silent node (sleep, wake pending, restart) counts REC+8 per bit of its suppressed error flag

- Location: `m_canfd_bsp.sv:740-742`, `m_canfd_bsp.sv:913-916`, `m_canfd_bsp.sv:1946-1951`
- Trigger: the node is in SLEEP, WAKE_PEND or RESTART (i_pwr_silent=1) with an error-active state and the frame engine detects an error (a stuff error of the wake-up pattern, a corrupt frame, a frame it cannot decode) while the bus is recessive during the flag.
- Behaviour: w_err_detect moves the FSM to ERR_FLAG; the logical Tx bit is forced recessive by i_pwr_silent so the pin stays recessive, and w_rx_wire_bit reads the bus. Each of the six flag samples reads recessive, so w_flag_bit_err pulses reg_evt_rx_bit_err_flag (REC+8) six times, plus REC+1 for the error: +49 per error; passive state is reached after three errors.
- Expected: a node that sends nothing should not treat its own suppressed flag as a bit error (the restricted operation avoids the flag state, `m_canfd_bsp.sv:1245-1248`); HDS 10.15.6 says the counters count "as in a listening node".
- Impact: REC inflated during sleep/restart; after the wake-up the node may be error passive until the first successful reception sets REC to 127.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: directed test: in sleep inject a stuff-error pattern on the bus and read cfd_ecnt after the wake-up (expect REC 1, not 49); an assertion `i_pwr_silent |-> !evt_rx_bit_err_flag`.
- Verdict: fix
- Fix: gate w_flag_bit_err with `~i_pwr_silent` (and reroute or ignore the read-back for monitoring mode), or extend the restricted-operation exception handling to the silent states.
- Why: the suppressed flag is not compared with a bus level it never drives.
- Items: RI-33, RI-42
- VN: Node ở trạng thái silent vẫn đếm REC+8 cho mỗi bit của error flag bị chặn nên REC tăng vọt trong sleep/restart.

### PB-22 A refused sleep request can turn into a sleep entry when the Tx request drains before the done pulse arrives

- Location: `m_canfd_pwr.sv:131-133`, `m_canfd_pwr.sv:164-169`, `m_canfd_pwr.sv:313`
- Trigger: sleep_req is written while a Tx request is pending; the pending request completes within the round-trip latency of the done pulse (CAN -> BUS clears sleep_req -> BUS to CAN synchronizer), or the BUS clock is slow or stopped.
- Behaviour: w_sleep_refuse sets slp_blk and starts the done pulse, but i_sleep_req stays 1 in the CAN domain until the clear has returned; when w_tx_busy falls in that window the NORMAL decode `{sleep_req, tt, busy} == 3'b100` enters SLEEP_PEND, and the node sleeps with slp_blk set.
- Expected: REQ-PWR-004: a refused request keeps the node in NORMAL, slp_blk is set; the node never sleeps because of a refused request.
- Impact: software sees slp_blk=1 (refused) and sleep=1 (asleep) for the same request.
- Severity: Low
- Confidence: INFERENCE
- Confirm: directed test with a Tx request that completes 1-5 BUS clocks after sleep_req (TEST-125 case C varies the offset only up to the entry).
- Verdict: fix
- Fix: add a one-bit "refused" state held until i_sleep_req falls (ignore i_sleep_req in NORMAL while reg_sleep_blocked is set and the done clear has not arrived).
- Why: the CAN domain then needs the falling edge of sleep_req to start a new request.
- Items: RI-42
- VN: Yêu cầu sleep đã bị từ chối vẫn có thể thành vào sleep nếu Tx request hết trước khi xung done quay về miền CAN.

### PB-23 Tx event FIFO `fill` not updated when a software acknowledge coincides with an event push

- Location: `rtl/m_canfd_txh.sv:1086-1089` (inputs `:791-799`)
- Trigger: `PARA_CANFD_TXEVT_EN=1`; the third word of a Tx event is acknowledged by the Message RAM (`w_event_push`, state EVT_W2_WAIT, ack, no error) in the same BUS clock in which `cfd_txe_ack.ack_go` is seen with a valid index that frees `pop_count >= 2` entries (the one-clock `ack_go` pulse of a multi-entry acknowledge, or a DMA acknowledge, hits the one-clock push).
- Behaviour: `w_event_pop_valid && w_event_push` is true. The two update branches are `if (pop && !push) fill <= fill - pop_count; else if (push && !pop) fill <= fill + 1;` so neither executes and `reg_txe_fill` keeps its old value. In the same clock `reg_txe_gidx` moves by `pop_count` (`:1080-1084`) and `reg_txe_pidx` moves by 1 (`:1580-1583`), so `fill` is larger than the real occupancy by `pop_count - 1` for the rest of the run (no self-correction).
- Expected: `fill_new = fill + 1 - pop_count` (HDS 10.12.5: "FIFO status registers of an Rx FIFO", REQ-MSG-008; 10.11.5 index/fill semantics).
- Impact: The Tx event FIFO reports a wrong fill level, `full` and watermark, and `txe_lst` is set although entries are free; with repeated coincidences the FIFO looks full and every later event is lost (`:802-803`); the DMA request of channel 3 stays high on a wrong level. Recovery only by soft reset.
- Severity: High
- Confidence: FACT
- Confirm: Directed test: fill the Tx event FIFO with 3 events, send a 4th frame with EFC set while a `txe_ack` of 3 entries is written exactly in the clock of the third event-word acknowledge; compare `cfd_txe_sts.fill` with `pidx-gidx`. A formal property `fill == (pidx-gidx) mod num (+num if full)` shows it too.
- Verdict: fix
- Fix: Replace the two branches with one update: `if (w_event_pop_valid || w_event_push) reg_txe_fill <= reg_txe_fill + 6'(w_event_push) - (w_event_pop_valid ? w_event_pop_count : 6'd0);`
- Why: It covers push alone, pop alone and both at once with the same arithmetic as the index updates.
- Items: RI-60
- VN: Khi ack nhiều entry của Tx event trùng chu kỳ ghi xong event thì `fill` không đổi dù gidx/pidx đều đổi, làm fill lệch vĩnh viễn và có thể mất event về sau.

### PB-24 Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock

- Location: `rtl/m_canfd_rxh.sv:601-618`; `rtl/m_canfd_rst.sv:136-142`; `rtl/m_canfd_top.sv:1175-1176,1839`
- Trigger: Software sets `cfd_srst.soft_rst` while frames are arriving. The reset FSM leaves DRAIN when the CDC FIFO is empty and the Tx handler is idle, and issues a one-clock pulse; a received frame reaches the BUS side (valid) in exactly that clock.
- Behaviour: In IDLE the case `4'b1???` is taken (`i_srst_req_bus=1`); because `w_rx_frame_take` is also 1 the first `if` branch runs (`reg_rx_frame_pop &lt;= 1`) and the `else` branch with the reset of `gidx/pidx/fill` and `flt_peak` is skipped. The pulse is not remembered (the Tx handler has `reg_srst_pend`, the Rx handler has nothing equivalent), `soft_rst` is cleared by `o_soft_rst_done_bus`, and the Rx FIFO state stays as before the reset.
- Expected: The soft reset clears the Rx FIFO get/put indexes and fill levels (HDS 10.10 "What is reset", 10.11.7).
- Impact: Software believes the Rx FIFOs are empty with indexes 0 but the hardware keeps old `gidx/pidx/fill`; the driver then reads wrong elements or sees permanent full/lost.
- Severity: High
- Confidence: FACT
- Confirm: Directed test with a frame injected so that `o_rx_frame_valid_bus` rises in the clock of `w_soft_rst_pulse_bus` with non-zero indexes; check `cfd_rxf0_sts` after the reset. SVA: `w_soft_rst_pulse_bus |=> (rxf0_gidx==0 && rxf0_pidx==0 && rxf0_fill==0)`.
- Verdict: fix
- Fix: In the `4'b1???` branch always perform the index/fill/peak reset and, independently, set `reg_rx_frame_pop` when `w_rx_frame_take` is true; or add a `reg_srst_pend` register as in `m_canfd_txh` and reset when the handler is IDLE and no store is running.
- Why: The reset action no longer depends on the arrival of a frame, and a drained frame is discarded in the same clock.
- Items: RI-53
- VN: Xung soft reset dài một chu kỳ bị bỏ qua phần reset chỉ số FIFO Rx nếu đúng chu kỳ đó có frame mới đến.

### PB-25 Overwrite mode: generation number is written after the data, so a torn read can go unnoticed

- Location: `rtl/m_canfd_rxh.sv:860-1015` (store order), `:776,806` (generation)
- Trigger: Rx FIFO in overwrite mode (`ovw=1`) full; software or DMA reads the oldest element (word 1, then the data, then word 1 again) while the hardware stores the next frame into that element.
- Behaviour: The store writes the data words (`STORE_DATA_*`), then the time stamp, then word 1 (which carries the new generation), then word 0. While the data words are being rewritten word 1 still carries the old generation. A reader that read word 1 before the first data write, and reads word 1 again before the new word 1 is written, sees the same generation and accepts mixed old/new data. The window is the time of the data and time-stamp writes (up to 17 words x (4+W) clocks).
- Expected: HDS 10.11.5 "Overwrite hazard": software reads word 1 first and again after the data; a different generation means the element was overwritten (REQ-MSG-012: "so that software can detect an element that changed while it was read").
- Impact: Silent corrupted message (old header + partly new data) in overwrite mode; also for a DMA burst, which cannot re-check inside a burst.
- Severity: High
- Confidence: INFERENCE
- Confirm: Directed test with a RAM model that lets a reader sample word 1, one data word, and word 1 again at each point of the store; or a formal property that between the first write of data word k of element e and the end of the store the generation field of element e differs from its value before the store.
- Verdict: fix
- Fix: For a store into a full overwrite FIFO use a seqlock: first write word 1 with `generation+1` (odd = "in update"), then the data words, time stamp and word 0, finally word 1 again with `generation+2`; document that software discards odd generation values. Alternative (waive): document that overwrite mode needs software to stop reading at the get index.
- Why: Any reader whose two reads of word 1 bracket a data rewrite sees a changed or odd generation; a reader that starts in the update window sees an odd value and retries.
- Items: RI-50, RI-52
- VN: Ở chế độ overwrite, số generation được ghi sau khi data đã bị ghi đè nên phần mềm đọc word1 trước và sau data vẫn có thể thấy cùng generation dù data đã lẫn.

### PB-26 Filter walk never ends for `sf_num` above 128

- Location: `rtl/m_canfd_rxh.sv:236-237,659,740,749`; `rtl/csr/m_vlsit_csr_canfd.sv:4040`
- Trigger: `cfd_sf_cfg.sf_num` written with 129..255 (the field is 8 bits, documented limit 0..128, written while INIT=1, no clamp) and a received base frame that matches no standard filter element.
- Behaviour: `reg_filter_count` = `sf_num` (8 bits) but `reg_filter_idx` is 7 bits: `{1'b0,idx}+8'd1 >= count` is false for idx 0..127 and `reg_filter_idx + 7'd1` wraps from 127 to 0. The walk keeps reading the first 128 elements again and again (FILTER_ISSUE0 .. FILTER_EVAL loop) and never reaches SEL/POP.
- Expected: REQ-MSG-003 allows up to 128 standard elements; an out-of-range count must not stop the receive path.
- Impact: Rx handler stuck, frame not popped, CDC Rx FIFO fills, `ovr` set, no more message storage; a soft reset cannot complete cleanly (the Rx FIFO never empties); recovery only by hardware reset.
- Severity: Medium
- Confidence: FACT
- Confirm: Directed test with `sf_num=200`, an all-disabled list and one received frame; observe `flt_busy` stuck. A property `flt_busy` high for more than `(sf_num_limit)*(2+W)+K` clocks fails.
- Verdict: fix
- Fix: Clamp in `m_canfd_rxh` (`reg_filter_count &lt;= (sf_num > 8'd128) ? 8'd128 : sf_num`) or make `reg_filter_idx` 8 bits; also clamp at the CSR with `cfg_fix` like the other scalar fields. Same for `ef_num` (limit 64) for consistency.
- Why: The loop bound is then always reachable by the index width.
- Items: RI-49
- VN: sf_num > 128 làm bộ đếm 7 bit quay vòng và vòng quét filter không bao giờ kết thúc cho frame không khớp.

### PB-27 Request/cancel bits of Tx buffers above `TXBUF_MAX` can never be cleared and block sleep

- Location: `rtl/m_canfd_top.sv:924-925,1150,3002-3005`; `rtl/m_canfd_txh.sv:398-409,426,1119-1123`
- Trigger: `PARA_CANFD_TXBUF_MAX &lt; 32` (e.g. 8); software writes `cfd_txb_req` (or `cfd_txb_cancel`/`cfd_txb_trtx`) with a bit number >= `TXBUF_MAX` (a driver using a fixed 32-buffer layout).
- Behaviour: The CSR registers are 32 bits wide and not masked. The Tx handler loops only to `TXBUF_MAX` for the request scan, cancel scan and soft-reset clear, so the bit is never served, cancelled or cleared. `reg_txreq_pend_bus &lt;= |w_cfd_txb_req_req` (all 32 bits) stays 1.
- Expected: The logic and the state of buffers above the limit shall not exist (REQ-MSG-020; HDS 10.12.1); a pending request refuses sleep only for an existing request (10.15.3).
- Impact: Sleep requests are refused for ever (`slp_blk`), the bit survives the soft reset; cleanup needs a hardware reset.
- Severity: Medium
- Confidence: FACT
- Confirm: With `TXBUF_MAX=8` write bit 20 of `cfd_txb_req`; check that `reg_txreq_pend_bus` stays 1 and that a soft reset does not clear the bit.
- Verdict: fix
- Fix: Mask `cfd_txb_req`, `cancel`, `trtx`, `per` (inputs of `m_canfd_txh`, `reg_txreq_pend_bus`) with `{32{1'b1}} >> (32-TXBUF_MAX)` at the top or ignore the writes in the CSR from `feat1.txbuf_max`; clear all 32 bits in the soft-reset loops.
- Why: Bits of non-existent buffers then read 0 and cannot hold the request-pending flag.
- Items: RI-62
- VN: Bit request của buffer vượt TXBUF_MAX không bao giờ được xóa và giữ cờ pending nên chặn sleep.

### PB-28 Completed or cancelled buffer is read again because the CSR clears the request one clock late

- Location: `rtl/m_canfd_txh.sv:641-642,1098-1101,1137-1169,1415-1423,1861-1863` (clear pending), `:1060-1068`; `rtl/csr/m_vlsit_csr_canfd.sv:4614-4624`
- Trigger: Any frame that ends with request clear and without a Tx event (EFC=0, or a cancelled buffer): the success branch sets `reg_req_clear_pending[idx]` and `reg_cache_valid[idx] <= 0` in clock E0, state IDLE in the next clock C1.
- Behaviour: `o_req_hw_we` reaches the CSR in C1 and the register changes at the end of C1, so in C1 `i_cfd_txb_req_req[idx]` is still 1 while `reg_cache_valid[idx]` is 0. `f_first_uncached_request` returns `idx`, the IDLE case `6'b00001?` starts CACHE_W0_REQ for the buffer that was just sent, and the real next selection waits for two header reads (about 7+W clocks), ending in the `default` branch because the request has fallen (`:1313`). The cancel path behaves the same way with `req & creq` still 1: the cancel is executed twice (second `cdn` set, second `tx_can` pulse, second clear-pending).
- Expected: After the result "scan all candidates and fetch the winner" immediately (10.12.5 table); no access for a buffer without a request.
- Impact: Extra Message RAM traffic and about 7+W clocks of added latency before the next frame is offered (the budget of 10.12.5 does not contain them); a Message RAM error in the spurious read would set `cdn`/`ram_flt`/clear-pending of a buffer that completed fine (or was already requested again).
- Severity: Medium
- Confidence: FACT
- Confirm: Directed test: send one frame without EFC and watch `o_tx_ram_req` after the result (expect no access before the next real fetch); SVA-018 extended with "no Message RAM request for a buffer whose request bit is 0 or whose clear is pending".
- Verdict: fix
- Fix: Mask the vectors given to the scans with the pending clears: `f_first_uncached_request(i_cfd_txb_req_req & ~reg_req_clear_pending, ...)` and `f_first_pending_cancel(req & ~reg_req_clear_pending, creq & ~reg_cancel_clear_pending)`; the same mask belongs into the pipeline signature.
- Why: The window between the internal clear decision and the CSR update is then invisible to the scans.
- Items: RI-55, RI-58
- VN: CSR xóa bit request chậm một chu kỳ nên buffer vừa gửi xong bị đọc lại header và lệnh hủy bị xử lý hai lần, làm chậm frame kế tiếp.

### PB-29 A cancel bit written for a buffer without a pending request stays set and cancels the next request

- Location: `rtl/m_canfd_txh.sv:398-409,1060-1070,1137-1153`; `rtl/csr/m_vlsit_csr_canfd.sv:4639-4640`
- Trigger: Software writes `cfd_txb_cancel.creq[n]=1` when `req[n]=0` (the frame just completed, or no request yet), then later sets `req[n]`.
- Behaviour: `f_first_pending_cancel` needs `req & creq` and the only hardware clear of `creq` is `reg_cancel_clear_pending`, which is set from cancel/late-cancel branches only and is cleared whenever `req` and `per` are 0 (`:1065-1066`). So `creq[n]` stays 1; when `req[n]` is set the next IDLE scan takes the cancel branch (priority above the cache and selection), clears the request and sets `cdn` without any transmission.
- Expected: HDS 10.12.9: a cancellation clears a request before the commit point; CSR note (HDS:2662) says `creq` is cleared "when the frame ended or the cancellation is done"; a cancel of a buffer with no request should not outlive the request.
- Impact: A later valid request is cancelled silently (only `cdn`/`tx_can` shows it): lost message after a cancel/complete race, which is common in drivers that cancel on timeout.
- Severity: Medium
- Confidence: FACT
- Confirm: Directed test: write `creq[3]` with `req[3]=0`, then write the element and `req[3]`; the frame must be sent.
- Verdict: fix
- Fix: Set `reg_cancel_clear_pending[n]` also when `creq[n] && !req[n] && !per[n]` and no late-cancel latch is needed, so the hardware clears a cancel bit of an idle buffer (document in HDS the rule "cancel of a buffer without request is ignored").
- Why: The cancel bit only lives as long as a request exists.
- Items: RI-58
- VN: Bit cancel ghi khi buffer không có request không bao giờ được xóa và sẽ hủy luôn request kế tiếp của buffer đó.

### PB-30 Rx buffer new-data: hardware set overwrites a simultaneous software write-1-to-clear

- Location: `rtl/m_canfd_rxh.sv:476-479`; `rtl/csr/m_vlsit_csr_canfd.sv:4521-4523`
- Trigger: Software clears a new-data bit (W1C write to `cfd_rxb_nd0/nd1`) in the clock in which `reg_rxb_nd*_set` (one clock after a dedicated-buffer store) is non-zero.
- Behaviour: `hw_wdata = newd | set` uses the register value before the software clear and the CSR gives "hardware update wins" (`w_cfd_rxb_nd0_newd_nxt = hw_we ? hw_wdata : (sw clear ...)`), so the bits cleared by software in that clock (any bit, not only the set one) come back.
- Expected: A software clear of a read buffer is final; a set only changes the bit that the store sets (HDS 10.11.5: "Software clears the flag by writing 1 after it has read the buffer").
- Impact: A buffer that was read and cleared shows new data again; software processes it twice or ignores the later flag (window one clock per stored dedicated frame).
- Severity: Medium
- Confidence: FACT
- Confirm: Directed test writing W1C in the clock of `o_rxb_nd0_hw_we`; the unit `tb_rxh_nd_pair` checks only the value of `hw_wdata` and not this interaction.
- Verdict: fix
- Fix: Give the CSR a set vector and compute `next = (reg & ~(sw_w1c_mask)) | set` (set wins only for its own bits) instead of loading `newd | set`.
- Why: Both sides then act on their own bits only.
- Items: RI-51
- VN: Khi phần cứng set bit new-data đúng chu kỳ phần mềm ghi 1 để xóa, lệnh xóa bị mất cho mọi bit.

### PB-31 Local range rejection has no bubble: the same rejected request is granted again

- Location: `rtl/m_canfd_mram.sv:354-378` (compare `:379-386`, `:470-474`)
- Trigger: A client (the Rx handler for a filter-list read; the TT client) presents an address above `2^AW`.
- Behaviour: The first grant rejects the request in IDLE and registers the client acknowledge with `err` for the next clock, but the state stays IDLE and the client still holds its request in that clock (it clears it when it sees the acknowledge). The arbiter grants the same client again (the pointer has only moved to the next client, no other client requests) and rejects it again: `o_ram_flt_event` pulses twice and the client receives a second acknowledge with `err` one clock later.
- Expected: Active request stable until the client acknowledge; one completion per request (REQ-MSG-022, HDS 10.5).
- Impact: Duplicate fault event pulse and a stray acknowledge; today harmless because the Rx handler is in POP when the second acknowledge arrives, but it would complete a new request of a client that issues the next word at once. The Tx handler pre-checks and never hits it.
- Severity: Low
- Confidence: FACT
- Confirm: Unit test of `m_canfd_mram` with a constant `i_rx_req` and an out-of-range address held for two clocks: count `o_rx_ack` pulses and `o_ram_flt_event`.
- Verdict: fix
- Fix: In the rejection branch go to `ENUM_STATE_BUBBLE` (as for an external completion).
- Why: The client's request has fallen when the arbiter looks again.
- Items: RI-47, RI-48
- VN: Từ chối địa chỉ nội bộ không có bubble nên cùng yêu cầu bị từ chối lần hai và xung lỗi/ack bị lặp.

### PB-32 Tx arbitration key uses bits [17:0] of base-frame identifiers

- Location: `rtl/m_canfd_txh.sv:530-531`, `:512-514`
- Trigger: A buffer with XTD=0 whose `header0[17:0]` is not zero (software leaves bits in the unused field).
- Behaviour: The key is `{id[28:0], xtd}` taken unmasked, so such a base frame can lose against an extended frame with the same base identifier and a smaller extension, or lose against another base frame with the same 11-bit identifier in a way that differs from the bus.
- Expected: A base frame wins against an extended frame with the same base identifier (HDS section 9 / 10.12.3). The element rule "bits [17:0] are zero" is a software obligation (HDS section 9 Rx word 0, "As Rx word 0" for Tx).
- Impact: Order differs from bus arbitration only for non-compliant elements; the bus arbitration of the frame engine itself uses bits 28:18.
- Severity: Low
- Confidence: INFERENCE
- Confirm: Directed test with base id `0x123` and `header0[17:0]=0x3FFFF` against extended `0x123&lt;&lt;18 | 0`.
- Verdict: fix
- Fix: In `gen_hdr_flat` use `hdr0[30] ? hdr0[28:0] : {hdr0[28:18], 18'd0}`.
- Why: The key then matches what is sent.
- Items: RI-56
- VN: Khóa ưu tiên của frame base lấy cả bit [17:0] chưa che nên thứ tự có thể khác thứ tự phân xử trên bus nếu phần mềm không ghi 0.

### PB-33 Soft-reset pulse is lost when the Rx handler is busy

- Location: rtl/m_canfd_rst.sv:137; rtl/m_canfd_top.sv:1175-1176, 1839, 1848; rtl/m_canfd_rxh.sv:459, 601-612
- Trigger: software sets soft_rst while Rx traffic is present; the last frame of the CDC FIFO is taken by m_canfd_rxh, so the FIFO reads empty while rxh is still writing the Rx element to the message RAM; txh is idle.
- Behaviour: FACT for the structure: the DRAIN to PULSE condition is i_rx_fifo_empty_bus && i_tx_hsk_idle_bus, with i_rx_fifo_empty_bus connected to the CDC FIFO-empty signal only; rxh o_idle_bus is not in the condition. rxh evaluates i_srst_req_bus only in its IDLE state (rxh.sv:601, the only place where the pulse affects the state); in any other state the one-clock pulse is ignored, and unlike m_canfd_txh (reg_srst_pend, txh.sv:1031-1032) the rxh does not remember it. The FSM still returns to IDLE and o_soft_rst_done_bus clears soft_rst. The rxh has no busy input either, so during DRAIN it keeps storing frames instead of draining and discarding them. INFERENCE for the timing: the window is the whole message RAM write time of a frame (up to many cycles for 64 byte frames) after the FIFO pop.
- Expected: HDS 10.10 step 3 and the concrete example (line 1999): the pulse waits for the Rx FIFO empty and m_canfd_rxh o_idle_bus=1; step 2: rxh drains and discards frames while busy; the pulse resets the Rx handler.
- Impact: soft_rst reads as finished but the Rx get/put index and fill level (rxf0/rxf1) are not cleared; a half-written Rx element stays counted; software that relies on an empty Rx FIFO after the reset sees stale entries; a second soft reset is needed. INFERENCE: the existing soft-reset tests (tb_sys_srst) were not checked for a case with a busy rxh. Under continuous traffic, adding only the idle condition could starve the drain, so the busy discard is needed as well.
- Severity: High
- Confidence: FACT
- Confirm: simulation with a received frame in flight: set soft_rst when the CDC FIFO has just become empty and rxh is in a RAM write state; check rxf0_sts after soft_rst clears. Or add an SVA: o_soft_rst_pulse_bus -> m_canfd_rxh o_idle_bus.
- Verdict: fix
- Fix: in the top connect `.i_rx_fifo_empty_bus (w_rx_fifo_empty_bus & w_rxh_idle_bus)` as HDS 10.10 describes; add an `i_srst_busy_bus` input to m_canfd_rxh so that while busy it takes the frame from the FIFO, pops it and sets ovr without storing it (as the HDS step 2 says); alternatively register the pulse in rxh like reg_srst_pend of txh.
- Why: the idle term makes the pulse meet an rxh in IDLE, the only state in which the pulse is acted on; the busy discard guarantees that the FIFO and rxh can reach the idle and empty state while frames keep arriving, so the drain ends; the pend register removes the dependency on the timing altogether.
- Items: RI-75
- VN: Xung soft reset có thể trúng lúc rxh đang ghi message RAM nên bị bỏ qua, trong khi FSM vẫn báo done; cần thêm rxh idle vào điều kiện DRAIN và cho rxh biết trạng thái busy.

### PB-34 DMA requests can still rise when PARA_CANFD_DMA_EN is 0

- Location: rtl/m_canfd_top.sv:2127-2158 (2135, 2153); rtl/csr/m_vlsit_csr_canfd.sv:221
- Trigger: build with PARA_CANFD_DMA_EN=0; software writes a dma enable bit of cfd_dma_cfg (rx0_dma, rx1_dma, tx_dma or txe_dma).
- Behaviour: FACT. u_dma has no DMA_EN parameter and no enable gating; i_enable is the CSR bit vector (top.sv:2135) and o_req goes straight to the ports (top.sv:2153). cfd_feat0.dma_en reads 0, but the CSR write of the enable bits is not gated by i_cfd_feat0_dma_en (that input is only read into the flag). For the Tx channel the level is "free buffer != 0", so a request rises as soon as the bit is written. The m_canfd_dma flops (126 in the hierarchical synthesis run, SYN.md) remain.
- Expected: HDS 6.2 and REQ-PARAM-001: a disabled feature has its ports tied low and its inputs ignored; no state remains.
- Impact: a SoC that left the DMA port unconnected or tied the ack low in a no-DMA build can see a stuck o_dma_req_tx after a stray write; the area of the DMA logic is not saved in CFG-MIN. Software that checks cfd_feat0.dma_en first is not affected.
- Severity: Medium
- Confidence: FACT
- Confirm: slang or Yosys flatten of the CFG-MIN build and check that o_dma_req_* has a driver; or a test that writes cfd_dma_cfg.tx_dma with DMA_EN=0.
- Verdict: fix
- Fix: wrap u_dma in `if (PARA_CANFD_DMA_EN == 32'd1) begin : gen_dma ... end else begin : gen_no_dma assign {o_dma_req_txe, o_dma_req_tx, o_dma_req_rx1, o_dma_req_rx0} = 4'b0; end` (the SM-14/16 flags of the dma must also be tied to 0 in the else branch).
- Why: the generate removes the flops and ties the outputs low, which is what REQ-PARAM-001 and HDS 6.2 require; the CSR bits stay in the map and have no effect.
- Items: RI-76, RI-69
- VN: Khi DMA_EN=0 module DMA vẫn được build và o_dma_req_* vẫn lên khi software ghi bit enable; cần bọc u_dma bằng generate-if và nối output về 0.

### PB-35 Illegal parameter values elaborate silently into an undefined design

- Location: rtl/m_canfd_top.sv:1-420 (parameter list)
- Trigger: an integrator sets a value outside the HDS 8 range, for example RXHOLD_DEPTH=3, MRAM_AW=7 or 15, TXBUF_MAX=33, TS_W=24 or 64, PN_NUM=9, DATA_MAX=10, SAF_LEVEL=3, or DMA_HS=2.
- Behaviour: FACT: 34 of 39 illegal values give 0 errors and 0 warnings in slang (RI-77), so the build continues. INFERENCE for the consequences, not simulated: an RXHOLD_DEPTH that is not a power of two breaks the one-bit-change property of the Gray pointers of the asynchronous FIFO; PN_NUM=9 gives 9 PN filters in m_canfd_pn but only 8 CSR registers per group (MAX_COUNT in the generated CSR), so the ninth filter is unreachable; MRAM_AW outside 8 to 14 changes the address check width of m_canfd_mram.sv:231 against the CSR configuration; TS_W=24 or 64 is not a width the timestamp path and the CSR field were built for. The five accidental failures (TXBUF_MAX=0, PN_NUM=0, RXHOLD_DEPTH=0 and 1, RXBUF_MAX=65) give range messages that do not name the parameter.
- Expected: HDS 8 and REQ-PARAM-002: elaboration stops with $error that names the parameter.
- Impact: a mistaken parameter leads to a silently wrong core (data corruption in the FIFO, unreachable registers) that is found only late in simulation or silicon; CFG exploration by scripts cannot detect an illegal point.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: simulate a build with RXHOLD_DEPTH=3 and check the FIFO pointer behaviour; and check by reading the afifo that depth must be a power of two.
- Verdict: fix
- Fix: see F-47 (a generate-if block with one $error per illegal case of the HDS 8 paragraph, plus RXHOLD_DEPTH power of two and at least 2, TXH_PIPE_STAGES at most 2, DMA_HS 0 or 1, option parameters 0 or 1, SAF_LEVEL 0 to 2).
- Why: stopping at elaboration turns every silent misconfiguration into an immediate error with a message that names the parameter.
- Items: RI-77
- VN: Giá trị tham số sai vẫn elaborate không báo lỗi nên có thể tạo ra core hỏng im lặng; cần $error trong generate-if.

### PB-36 Message RAM watchdog timeout drops the request before the acknowledge

- Location: rtl/m_canfd_mram.sv:431-461, 388-389
- Trigger: PARA_CANFD_SAF_WDT_EN=1 with the watchdog enabled and an external RAM that answers later than the programmed limit.
- Behaviour: FACT. On timeout (3'b01?) the FSM completes the client with an error and goes to BUBBLE then IDLE, so o_mram_req falls without i_mram_ack. INFERENCE: a late ack that arrives after the next request has been granted is taken as the ack of that new request (ack carries no tag), so the new client gets the data of the old read.
- Expected: REQ-IF-002 says the request stays until the ack is sampled; a timeout is a declared fault.
- Impact: only after a fault that has already set ram_flt and ram_wdt events and the fetch-timeout flag; the data of one later access may be wrong. Software or the safety reaction (INIT) is expected to handle the fault.
- Severity: Low
- Confidence: INFERENCE
- Confirm: simulation with a RAM model that delays one ack beyond the limit while a second client waits.
- Verdict: waive
- Fix: none. Document in the HDS that the wdt limit must exceed the worst RAM latency and that a timeout requires a safety reaction before further RAM accesses.
- Why: the timeout is the safety mechanism SM-wdt itself and the condition is already a reported fault; a tag per request would add area for a case that the system must treat as failed anyway.
- Items: RI-68
- VN: Khi watchdog hết hạn, o_mram_req hạ mà chưa có ack; ack đến muộn có thể bị gán nhầm cho request kế tiếp, chấp nhận được vì đây đã là fault được báo cáo.

### PB-37 SAF_LEVEL presets do not enable the RAM ECC, memory watchdog and counter mirror producers

- Location: `m_canfd_top.sv:2041-2042`, `m_canfd_top.sv:1619` (against `m_canfd_top.sv:221-233`)
- Trigger: SAF_LEVEL = 1 or 2 with PARA_CANFD_SAF_RAM_EN, WDT_EN and CNT_EN left at their default 0.
- Behaviour: FACT. u_mram and u_eml get the raw explicit options, not LPARA_CANFD_SAF_BUILD[0], [1], [5]. The safe module, cfd_feat0 and the enable bits treat RAM, WDT and CNT as built, but m_canfd_mram.sv:227 (WDT), :392-402 (ECC) and m_canfd_eml.sv:241 (mirror) test the raw option and stay off. No ram_cor, ram_unc, ram_wdt or cnt_cmp event can occur; software reads feat0 = 1 and a quiet status. slang elaborates the case with 0 errors.
- Expected: Level 1 = RAM, WDT, REG, LOCK, INJ; level 2 adds CLK, CNT, FSM, E2E, TXC, TRG, DMA, SAN (HDS 18.3.1): the mechanisms of the level shall work.
- Impact: A mechanism that is reported as built does not detect faults, silent loss of coverage of the message RAM and of the error counters in the preset configurations.
- Severity: High
- Confidence: FACT
- Confirm: Elaborate with `-G PARA_CANFD_SAF_LEVEL=1` and check that `u_mram` has `PARA_CANFD_SAF_RAM_EN = 0` (done with the slang AST dump; see evidence/slang_ast_L2.log); or run one directed test with SAF_LEVEL=2 and a forced i_mram_err_unc.
- Verdict: fix
- Fix: Pass `LPARA_CANFD_SAF_BUILD[0]`, `[1]` and `[5]` (as 32-bit values) to PARA_CANFD_SAF_RAM_EN, PARA_CANFD_SAF_WDT_EN of u_mram and PARA_CANFD_SAF_CNT_EN of u_eml, as the other producers do.
- Why: The three connections are the only producers that do not use the resolved build, so the fix is local and brings the preset in line with REQ-SAFE-004.
- Items: RI-83, RI-91, RI-92, RI-95
- VN: Top truyền tham số thô thay vì BUILD đã resolve cho mram và eml nên preset SAF_LEVEL không bật RAM, WDT và CNT dù safe báo là đã build.

### PB-38 Automatic enable of the message RAM watchdog has no effect

- Location: `m_canfd_mram.sv:227`, `m_canfd_top.sv:2054`
- Trigger: PARA_CANFD_SAF_AUTO_MASK[1] = 1 (WDT) with the register bit cfd_mram_wdt.wdt_en = 0, reset state.
- Behaviour: FACT. w_wdt_active = (WDT_EN == 1) & i_wdt_en and the top drives i_wdt_en from the register bit alone. m_canfd_safe enables the flag with run_en | (AUTO_MASK & ~auto_off) but the counter does not use that term, so after reset the watchdog counter does not run and ram_wdt can never rise until software writes wdt_en. The clk, txc and trg producers do apply the mask (`m_canfd_top.sv:2492`, `:2537`, `:2540`).
- Expected: REQ-SAFE-011: a mechanism with its bit in AUTO_MASK has its run-time enable at 1 from reset release.
- Impact: A system that relies on the automatic enable gets no watchdog on the message RAM interface until software starts, which defeats the purpose of the mask (safe start without software).
- Severity: Medium
- Confidence: FACT
- Confirm: Read `m_canfd_mram.sv:227` and the i_wdt_en connection; a directed test with AUTO_MASK=2, WDT built, a RAM that never acknowledges and no register write.
- Verdict: fix
- Fix: Drive i_wdt_en with `w_cfd_mram_wdt_wdt_en | (PARA_CANFD_SAF_AUTO_MASK[1] & ~w_cfd_saf_ctrl_auto_off)` in the top, as is done for the clock monitor.
- Why: This keeps the producer in step with the effective enable of m_canfd_safe and is a one-line change.
- Items: RI-91
- VN: Bit auto-enable của WDT trong AUTO_MASK chỉ bật cờ trong safe chứ không bật bộ đếm watchdog trong mram.

### PB-39 Error-counter mirror lacks the restricted-operation hold of the primary counters

- Location: `m_canfd_eml.sv:304-314` (primary hold at `m_canfd_eml.sv:167`)
- Trigger: CNT built, cnt_chk_en = 1, cfd_ctrl restricted mode (i_cfd_ctrl_rest = 1) and a bus error event.
- Behaviour: FACT for the code difference: the primary p_ff_cnt has an `else if (i_cfd_ctrl_rest)` branch that holds TEC and REC, the mirror does not. INFERENCE for the occurrence: in the bsp the error events still set reg_evt_rx_err and similar flags while rest is 1 (only the next state is forced to INTEG by w_rest_exc), so the mirror counts and the primary does not.
- Expected: REQ-SAFE-007: the mirror shall equal the primary state; a difference means a fault only.
- Impact: False cnt_cmp, whose default reaction is stop (INIT), in a legal use of restricted operation: a spurious safe-state entry.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: Directed test with CNT built and cnt_chk_en = 1, restricted mode set, an error frame injected from the bus; look at o_saf_fault of u_eml. Compare the conditions of both blocks for any other branch.
- Verdict: fix
- Fix: Add the same restricted-mode hold (and any other condition of the primary update) to the mirror, keeping it as an independent copy of the logic.
- Why: Only a copy with the same functional behaviour can compare equal on fault-free runs.
- Items: RI-92
- VN: Mirror của TEC/REC không có nhánh giữ giá trị trong restricted mode nên có thể làm cnt_cmp báo sai và đưa IP vào trạng thái stop.

### PB-40 Clock monitor may flag a legal clock stop or a fractional clock ratio

- Location: `m_canfd_clkmon.sv:81-102`, `m_canfd_top.sv:2492`
- Trigger: clk_chk_en = 1 and exp_cnt != 0 while the CAN clock is stopped legally (clock-stop request) or the CAN/BUS ratio is not an integer with tol = 0.
- Behaviour: INFERENCE. The compare has no gating on INIT or clock-stop acknowledge. With the CAN clock stopped, diff = 0 and dev = exp > tol, so clk_err is set (default reaction stop). The window counts BUS clocks, so a fractional ratio gives a count that changes by one between windows and dev = 1 > tol = 0 (reset value of tol).
- Expected: A monitor that flags a fault only when the CAN clock is wrong, not on a legal stop; the HDS gives no explicit rule for this.
- Impact: Spurious clk_err and stop in a system that uses clock-stop with the monitor enabled; the software must disable the check before the stop or program a tolerance of at least 1.
- Severity: Low
- Confidence: INFERENCE
- Confirm: Check the HDS clock-stop sequence (section 12) for the order of clk_chk_en and the stop request; run a directed test with a stopped CAN clock.
- Verdict: waive
- Fix: If the check shall stay on in clock stop, gate the compare with the stop acknowledge and add the tolerance rule to the HDS programming sequence.
- Why: It is a usage rule that the HDS can state; a hardware change is optional.
- Items: RI-89
- VN: Clock monitor không mask khi CAN clock dừng hợp lệ và tol = 0 sau reset nên có thể báo clk_err nhầm nếu phần mềm không tắt hoặc không đặt tolerance.

### PB-41 Local stop can stay latched when the CAN fault event does not reach the BUS INIT

- Location: `m_canfd_top.sv:1442-1453`, `m_canfd_cdc.sv:846-860`, `m_canfd_safe.sv:193-212`
- Trigger: A CAN fault with a stop reaction when the BUS-domain flag enable or reaction differs from the CAN copy (copies cross with a delay) or when i_cdc_ready_can is low at the event.
- Behaviour: INFERENCE. reg_local_stop is set from o_fault_event_can (CAN enable and reaction copy) and cleared only when w_init_can = 1. The BUS side sets the flag and INIT only after the event crossing, gated by the BUS enable copy. If the crossing is dropped or the BUS copy is off, no BUS INIT occurs, w_init_can stays 0 and the local stop is never released; software sees no flag.
- Expected: REQ-SAFE-006: the local stop is released when the BUS INIT reaches the CAN domain, INIT never drops between the two.
- Impact: A stuck stop (CAN tx recessive, controller in INIT) without a cause flag, recoverable only by reset; limited to changes of the safety configuration while running or the reset sequence.
- Severity: Low
- Confidence: INFERENCE
- Confirm: Directed test: enable the CAN copy only (halt the BUS command crossing), force a dup_cmp event, observe INIT.
- Verdict: none
- Fix: Optional: release the local stop by a timeout or by an INIT write in the CAN domain, or hold the cdc_ready gating of the event path at one; no change needed if the enable copies are changed only in INIT.
- Why: The conditions require a configuration change outside the programming sequence of HDS 18.3.3; kept as a note for the owner.
- Items: RI-86
- VN: Local stop có thể bị kẹt nếu sự kiện CAN không tới được INIT phía BUS, nhưng chỉ xảy ra ngoài trình tự cấu hình chuẩn.

### PB-42 Phase half-step loses its carry for error -1

- Location: `m_canfd_tt.sv:460-461`
- Trigger: level-2 build (PARA_CANFD_TT_L2_EN = 1); a slave with a valid global phase and Disc = 0 receives a reference whose `w_offset_err = w_offset_target - reg_global_offset` is 0xFFFF (-1); the error settles at -1 whenever the master and the slave global time differ by one NTU in the negative direction.
- Behaviour: `w_offset_step = {err[15], (err[15:1] + 15'(err[0]))}`. For err = 0xFFFF, err[15:1] = 0x7FFF and the 15-bit sum with err[0] = 1 wraps to 0, so the step is {1, 0x0000} = 0x8000; line 832 adds it to `reg_global_offset`, which moves by -32768 NTU instead of 0. A 5-line iverilog check of the same expression printed err=-1: rtl_step=-32768, expected 0; err=-2, -3, -5, +5 matched the expected values. After the jump the next error is +32767 and the offset needs several references to return, while the slave global time (time mark, stop-watch and the `gte`/`dis` logic) is wrong.
- Expected: DEC-099 half step = arithmetic shift right of the error plus its low bit in the 16-bit modulo space, which is 0 for err = -1.
- Impact: wrong global time in a level-2 slave after a one-NTU negative phase error; protocol-visible because Master_Ref_Mark compare, time marks and the global-time output (`o_tt_global_time_can`) are wrong for several cycles.
- Severity: Critical
- Confidence: FACT
- Confirm: directed level-2 test (TEST-054 or a new one) with a slave that is one NTU ahead of the master global time; or the SVA `step == (signed'(err) >>> 1) + err[0]` for all 65536 err values; or the same iverilog width check with the real expression.
- Verdict: fix
- Fix: build the step in 16 bits: `w_offset_step = {w_offset_err[15], w_offset_err[15:1]} + 16'(w_offset_err[0]);`
- Why: the sign-extended 16-bit arithmetic shift keeps the carry of the +1, so err = -1 gives 0 and all other values are unchanged.
- Items: RI-101
- VN: Biểu thức half-step dùng cộng 15 bit nên khi error bằng -1 phần carry bị mất và global offset nhảy 32768 NTU, cần cộng 16 bit có sign extension.

### PB-43 Master cycle count runs one ahead of the slaves

- Location: `m_canfd_tt.sv:434` and `m_canfd_tt.sv:1041-1047` (slave side: `m_canfd_tt.sv:869`)
- Trigger: any node that is a time master (tm_en = 1) and sends a reference; visible when a master trigger has a cycle code other than 0 or the matrix has more than one basic cycle.
- Behaviour: byte0 of the reference carries `reg_cycle_count` (N). At the success of that frame the master executes `reg_cycle_count <= reg_cycle_count + 1` (or 0 after the last cycle), so during the basic cycle that this reference starts the master counts N+1 while every slave takes N from the frame (line 869). Master triggers are matched with N+1, slave triggers with N; the txu/txo matrix check at the reference with count == last (lines 1062-1070) is made at the start of the last cycle instead of its end, and a backup master that takes over repeats or skips a count. All the system tests use master cycle codes of 0, so this is not exposed.
- Expected: HDS 10.13.3 and 10.13.5: the cycle count comes from the reference message; a master counts, a slave takes the received count; all nodes share the same count in a basic cycle.
- Impact: Tx/Rx triggers of the master with a cycle code fire in the wrong basic cycle relative to the slaves; wrong txu/txo evaluation; possible wrong `cel`/error level in the master.
- Severity: High
- Confidence: INFERENCE
- Confirm: system test with a master list that has a Tx_Single of cycle code 0000110 (every fourth cycle) plus a slave checking the cycle in which the message appears; or an SVA comparing the master `cycle_count` with the count carried in its last reference.
- Verdict: fix
- Fix: build byte0 from the count of the cycle that the frame starts (next count, wrapping at `i_matrix_cycles_last`), capture it at `o_tt_ref_frame_valid_can` and load `reg_cycle_count` from the captured value at success instead of incrementing.
- Why: the master and the slave then hold the same count for the cycle that starts with the reference.
- Items: RI-99, RI-96
- VN: Master tăng cycle count sau khi gửi reference chứa giá trị cũ nên luôn lệch một so với slave, cần nạp lại giá trị đã gửi.

### PB-44 The master wipes the global-time preset at every own reference

- Location: `m_canfd_tt.sv:1051-1057` (preset at `m_canfd_tt.sv:744-749`)
- Trigger: level 2 with EXTSYNC: software writes `gt_pre` and `sgt` on the time master; the master then sends its next reference.
- Behaviour: SGT sets `reg_global_offset <= gt_pre - local_time` and `reg_disc_nxt`; the next reference carries the preset time and Disc = 1, but at its success the master executes `reg_disc_nxt <= 0` and, for `i_tm_en && L2`, `reg_global_offset <= 0` (lines 1051-1055). From then on the master global time equals its local time again while the slaves, which accepted the jump, converge back to the master local time through the half-step filter. An SGT that arrives between the frame build and the result is also cleared without having been announced.
- Expected: REQ-TT-013 and the unit-test oracle: SGT applies cfd_tt_gpre as the global time phase, with Disc announcing the discontinuity; HDS 10.13.5 says Master_Ref_Mark is the global time of the master.
- Impact: the external synchronisation (SGT) is lost after one basic cycle; global time of the network returns to the master local time.
- Severity: High
- Confidence: INFERENCE
- Confirm: level-2 system test (master + slave) that applies `sgt` and checks the slave global time two cycles later; or an SVA that `global_offset` is unchanged by a reference success without a new `sgt`.
- Verdict: fix
- Fix: reset the offset only when `reg_global_phase_valid` is 0 (first own reference); keep the offset otherwise, and clear `reg_disc_nxt` only when the Disc value sent equals the pending one (capture it at frame-valid).
- Why: the preset survives, and an SGT that arrives after the frame is built is announced in the next frame.
- Items: RI-102
- VN: Master đặt global_offset về 0 ở mỗi reference thành công nên giá trị preset của SGT chỉ tồn tại một chu kỳ.

### PB-45 Held CDC miss data is re-applied to the CSR

- Location: `m_canfd_tt_miss.sv:65-75` with `m_canfd_sync_hsk.sv:89-109`
- Trigger: a miss bit is set through the CDC (for example `cfd_ttr_miss0` bit 3), software clears it by W1C, and later any local TXH miss pulse (`i_ttb_miss_local_set_bus`) occurs.
- Behaviour: the handshake destination register `reg_data_dst` keeps its last value after `valid` drops. `m_canfd_tt_miss` forms `wdata = csr | i_ttb_miss_set_bus | local_pending` and `we = commit & (|i_ttb_miss_set_bus | |local_pending)`, with `commit = ready & (i_miss_valid_bus | |local_pending)`; the held data is not qualified by `i_miss_valid_bus`. A local miss therefore commits the old CDC mask again and sets the cleared bits. The same holds for `ttr_miss0/1` (`we = commit & |i_ttr_miss_set_bus`).
- Expected: CDC-015 and REQ-TT-009/010: a miss bit is set only for a miss that was reported; a bit cleared by W1C stays clear until a new miss.
- Impact: false `cfd_ttb_miss` / `cfd_ttr_miss0/1` flags after software has served them; the application sees a miss that did not happen.
- Severity: High
- Confidence: FACT
- Confirm: directed test: cause a miss through the CDC for buffer A, W1C it, then cause a local miss on buffer B and check that bit A stays 0; or an SVA `o_cfd_*_wdata & ~csr_value` is a subset of the currently valid set masks.
- Verdict: fix
- Fix: mask the CDC masks with the valid level: `w_set_ttb = i_miss_valid_bus ? i_ttb_miss_set_bus : '0` (same for ttr0/ttr1) and use it in both wdata and we.
- Why: the held value can then only be applied while its own handshake is in progress.
- Items: RI-100
- VN: Dữ liệu miss được handshake giữ lại không bị che bởi valid nên một miss cục bộ làm set lại các bit đã được phần mềm xoá.

### PB-46 An accepted reference frame can stay pending in BSP and leave late

- Location: `m_canfd_tt.sv:517-524`; `m_canfd_bsp.sv:553-571`, `m_canfd_bsp.sv:578-581`, `m_canfd_bsp.sv:595-603`
- Trigger: the time master's reference frame is accepted in IDLE or INTEG, and before its transmit point another node's SOF is sampled (two potential masters triggering together, or any frame that starts at that moment).
- Behaviour: BSP accepts the frame (`w_tx_accept`, owner TT) but starts it only at `i_tx_point`. The foreign SOF moves BSP out of IDLE. `reg_ref_hold` is cleared by `i_sof_sample_can`; `w_tx_join` excludes the TT owner (`~reg_tx_owner_tt`); `w_tx_trigger_expire_pending` needs `reg_tx_trigger_valid`, which is 0 for a TT-owned frame. So `reg_tx_buf_valid` stays 1 with the old frame; `w_tx_frame_ready_base` (line 553) is 0 and every ordinary Tx frame and every following reference (`o_tt_ref_frame_ready_can` = 0, only `txu`) is refused, until some permit opens (a Tx_Enable window or the clock of the next `w_ref_due`, line 533); then `w_tx_start` sends the stale frame with its old cycle count and global time.
- Expected: REQ-TT-021 / WF-078: no late frame after BSP becomes idle; the next attempt belongs to the next scheduled trigger; REQ-TT-019: exactly one TT-owned outcome.
- Impact: node transmits a stale reference (wrong count and time) at a later trigger or window; ordinary Tx is blocked meanwhile.
- Severity: High
- Confidence: INFERENCE
- Confirm: directed test: accept a reference frame and inject a foreign SOF in the same bit time; check that BSP drops the frame and TT gets `cancel`; SVA: a TT-owned `reg_tx_buf_valid` is not held while the state is not IDLE/INTEG/SOF.
- Verdict: fix
- Fix: add a TT-owner expiry in BSP: `reg_tx_buf_valid & reg_tx_owner_tt & ~reg_tx_role & (state != IDLE & state != INTEG)` releases the buffer and returns a cancel result to TT.
- Why: TT then raises `txu` (lines 1078-1081) and the next reference is built at its own trigger.
- Items: RI-99
- VN: Reference frame đã được BSP nhận có thể bị kẹt khi SOF của node khác đến trước, rồi được gửi muộn với nội dung cũ.

### PB-47 A master's Watch trigger fires `wtr` inside a gap

- Location: `m_canfd_tt.sv:995-1011` (gap start at `m_canfd_tt.sv:944-948`)
- Trigger: tt_mode 3, a node with tm_en = 1 whose trigger list contains a Watch trigger after its Tx_Ref trigger; the reference had Next_is_Gap = 1 so the master starts a gap at its Tx_Ref trigger.
- Behaviour: at the Tx_Ref trigger `gap_active` = 1, `gap_pending` = 0 and the state becomes GAP. The sequencer goes on; cycle time is not restarted, so it reaches the Watch mark. The first branch needs `gap_pending`, the second needs state OUT, so the last branch runs: `wtr`, `tt_fail`, level 3. Watch and Watch_Gap are not distinguished by the gap state or by the master role.
- Expected: HDS 10.13.7: in a gap the nodes use the gap variants of the reference and watch triggers; a master that holds the gap does not expect a reference.
- Impact: the master stops itself (fatal) at the first gap when its list has a Watch trigger; the tests use a master list without Watch.
- Severity: High
- Confidence: INFERENCE
- Confirm: system test of tb_sys_ttg with a Watch trigger added to the master list; SVA: no `wtr` while `gap_active` and `master_st == 1`.
- Verdict: fix
- Fix: qualify the Watch cases: ignore `LPARA_TRIG_WATCH` while `reg_gap_active`, and ignore `LPARA_TRIG_WATCH_GAP` for a node that is the current master.
- Why: the master no longer treats its own gap as a missing reference.
- Items: RI-103
- VN: Master có Watch trigger trong list sẽ báo wtr và tt_fail ngay khi bắt đầu gap vì Watch và Watch_Gap không được phân biệt theo trạng thái gap.

### PB-48 TT block is not inert with PARA_CANFD_TT_EN = 0

- Location: `m_canfd_tt.sv:827-891` and `m_canfd_tt.sv:1149`
- Trigger: build with PARA_CANFD_TT_EN = 0; a Classic frame whose identifier matches `ref_id` (reset 0: standard IDs 0 to 7) is received, or software writes `cfd_tt_cfg.tt_mode` != 0.
- Behaviour: `w_rx_ref_match` has no `i_tt_en`/`i_tt_mode` term, so the receive block sets sync state FIRST/SCHEDULE, cycle count, master state, restarts cycle time and raises events `ssm`/`csm`; `reg_evt_sync_mark` drives the `o_tt_sync_mark` pin; the events reach the TT interrupt bank and the summaries (no TT_EN gating in the top, the CDC or the IRQ block). `tt_mode` is not gated by the feature bit and `o_tt_active_can` follows it, which blocks sleep in `m_canfd_pwr.sv` (INFERENCE for the sleep effect).
- Expected: a build without TT has no TT behaviour: ports and CSRs inert (task request); REQ-TT-001.
- Impact: spurious TT events and sync pulse on a TT-less build, sleep blocked by a CSR write.
- Severity: Medium
- Confidence: FACT
- Confirm: directed test with TT_EN=0: send a frame with ID 0 and check `cfd_ttirq_raw` and `o_tt_sync_mark`; write tt_mode = 2 and request sleep.
- Verdict: fix
- Fix: gate `w_rx_ref_match` and `o_tt_active_can` with `i_tt_en` (and `i_tt_mode != 0` for the receive block), and mask the TT events with `PARA_CANFD_TT_EN` in the top.
- Why: all TT state stays at reset when the feature is not built or not enabled.
- Items: RI-107
- VN: Khi TT_EN = 0 các frame có ID trùng ref_id vẫn tạo event và xung sync, và tt_mode vẫn chặn sleep, nên block TT không hoàn toàn bất hoạt.

### PB-49 Watchdog fires in tt_mode 0 with the reset value

- Location: `m_canfd_tt.sv:1102-1119`; reset value at `csr/m_vlsit_csr_canfd.sv:5477`
- Trigger: PARA_CANFD_TT_EN = 1, tt_mode = 0 (event-driven), `appwd_lim` left at its reset value 1 and software does not kick.
- Behaviour: the NTU generator runs (line 752 needs only `i_tt_en`), the watchdog counts 256 NTU, then raises `apw`, sets `tt_fail` and level 3, and repeats every 256 NTU; software must kick a watchdog of a mode it does not use. Tx permit is not blocked because mode 0 forces it to 1 (line 529).
- Expected: HDS 10.13.10: the watchdog belongs to the TT operation; the limit 0 disables it for development; mode 0 is plain CAN.
- Impact: spurious `apw` interrupts and level 3 in a mode that does not use TT.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: build TT_EN = 1, leave tt_mode 0 and wait 300 NTU; check `cfd_ttirq_raw.apw`.
- Verdict: fix
- Fix: run the NTU generator, the watchdog and the Rx reference block only when `i_tt_mode != 0`.
- Why: mode 0 keeps the TT state at reset.
- Items: RI-105, RI-107
- VN: Watchdog chạy cả khi tt_mode bằng 0 với giá trị reset appwd_lim = 1 nên cứ 256 NTU lại có ngắt apw.

### PB-50 Stop-watch is not re-armed when software clears swe

- Location: `m_canfd_tt.sv:1094-1100`
- Trigger: the stop-watch captures once (swe raised), software clears `swe`, a second pin edge arrives while `swatch_src` stays non-zero.
- Behaviour: `reg_swatch_armed` is cleared at the capture and set again only in the `else if (!w_swatch_en)` branch, i.e. when the source field is 0. TT has no input from the swe status bit, so the second edge is ignored.
- Expected: HDS 10.13.9 and `spec/csr/debug.json` (swt): the next capture waits until `swe` is cleared; software clearing `swe` arms the next capture.
- Impact: only one stop-watch capture per configuration unless the source is toggled.
- Severity: Medium
- Confidence: FACT
- Confirm: directed test (TEST-055): capture, clear swe, capture again.
- Verdict: fix
- Fix: add the `swe` raw bit (or its W1C pulse) as an input and re-arm on its clear.
- Why: it reproduces the documented handshake.
- Items: RI-106
- VN: Stop-watch chỉ được arm lại khi nguồn bị đặt về 0 chứ không phải khi phần mềm xoá swe nên lần capture thứ hai bị bỏ qua.

### PB-51 Sequencer skips non-matching entries one per NTU

- Location: `m_canfd_tt.sv:1023-1033` (condition at `m_canfd_tt.sv:937-939`)
- Trigger: a list with several entries of other cycle codes that sit in front of the next matching entry and have a mark at or below the current cycle time (legal: marks may be equal).
- Behaviour: the case branch `3'b01?` advances the index by one only on an NTU tick; the next entry is looked at one NTU later. With k skipped entries the matching entry is reached k NTU late; if its mark is below the cycle time (branch `3'b001`) the sequencer raises `cfe` and `tt_fail`.
- Expected: HDS 10.13.4: the sequencer finds the first trigger whose cycle code matches and waits for its mark; a list sorted by mark is legal.
- Impact: false fatal configuration error for a legal list with many entries of other cycles at the same mark.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: model comparison (TEST-051) with random lists that have equal marks and different cycle codes; directed list: marks 100,100,100,100 with cycle codes of different cycles.
- Verdict: fix
- Fix: advance over non-matching entries every CAN clock (drop `w_ntu_tick` in the skip condition) or look ahead to the next matching index.
- Why: the matching entry is reached before its mark.
- Items: RI-97
- VN: Sequencer chỉ bỏ qua một entry không khớp cycle code cho mỗi NTU nên list hợp lệ có nhiều entry cùng mark có thể gây cfe giả.

### PB-52 Window counter is not re-armed and loses a trigger exactly tew later

- Location: `m_canfd_tt.sv:965-979` and `m_canfd_tt.sv:1085-1086`
- Trigger: (a) a second Tx trigger while the window of the first is still open; (b) a trigger exactly tew NTU after the previous one.
- Behaviour: trigger processing assigns `reg_tx_window_left <= tew` (line 979), but the decrement at line 1085 comes later in the same clocked block and, for a non-zero counter on the same NTU tick, overrides it. (a) The second trigger reuses the old tag and the window still closes at the first deadline. (b) At tick t0+tew the counter is 1, so the trigger gets the tag of the closing window and the counter goes to 0 in the same tick; the descriptor reaches TXH after the window has closed and becomes a miss.
- Expected: HDS 10.13.3: a Tx_Enable window of tew NTU opens at the mark of a Tx trigger (case (b) is a new window). Case (a) is not stated in the part of the HDS that I read.
- Impact: lost transmission opportunity and a false `ttb_miss` for the second trigger of a tight schedule; a merged window shorter than intended.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: directed test with two Tx triggers tew NTU apart and a pending event message (TEST-052, TEST-078).
- Verdict: fix
- Fix: let the reload win: write the decrement first and the trigger reload last, or `if (trigger accepted) left <= tew; else if (w_ntu_tick && left != 0) left <= left - 1`; when left == 1 at a trigger also create a new tag.
- Why: the new trigger always opens a full window and gets its own tag when the old one is closing.
- Items: RI-98
- VN: Bộ đếm window bị lệnh giảm ở dòng sau đè lên lệnh nạp lại tew nên trigger nằm trong hoặc đúng sau window cũ có thể bị mất.

### PB-53 Cycle time runs while the trigger cache is still loading

- Location: `m_canfd_tt.sv:752-761` with `m_canfd_tt.sv:376` and `m_canfd_tt.sv:772-821`
- Trigger: INIT falls with TT enabled; the cache load takes N CDC round trips and the first trigger marks are small (early Rx or Tx triggers) or the NTU is short.
- Behaviour: the NTU generator and `reg_cycle_time` start with the INIT exit; the sequencer works only when `reg_cache_valid` is 1. When the load is done the first entry may have a mark below the running cycle time, which gives `cfe` (branch `3'b001`); a master's Tx_Ref trigger would also come late relative to the intended cycle start.
- Expected: HDS 10.13.5: nodes start the list with cycle time 0 at the list start.
- Impact: start-up failure that depends on the list length and the NTU length.
- Severity: Medium
- Confidence: INFERENCE
- Confirm: directed test with TRIG_NUM = 32, an NTU of 8 clocks and a first mark of 2.
- Verdict: fix
- Fix: hold `reg_cycle_time` (and `local_time`) at 0 while `reg_cache_loading`, or start them with `reg_cache_valid`. Audit correction: hold only `reg_cycle_time` (or restart it when the cache becomes valid), not `local_time`, which is free-running and feeds Sync_Mark and global time; the start-up clause is HDS 10.13.6.
- Why: the schedule starts at the same cycle time regardless of the load time.
- Items: RI-97
- VN: Cycle time chạy trong lúc trigger cache đang nạp nên các mark nhỏ có thể đã trôi qua khi cache sẵn sàng và gây cfe.

### PB-54 Reference timing loses the micro fraction and uses the frame-build time

- Location: `m_canfd_tt.sv:438` (build time), `m_canfd_tt.sv:868` and `m_canfd_tt.sv:1041`
- Trigger: any level-2 reference; any cycle-time restart.
- Behaviour: Master_Ref_Mark is `w_global_time` at frame build (`o_tt_ref_frame_can[159:144]`), whereas the slaves compare it with their own SOF-time `sync_mark`; the wait from build to SOF (up to about one bit time) is a constant jitter in the drift and phase estimate. Cycle time is restarted as `local_time - sync_mark`, and `sync_mark` has no fraction, so up to one NTU of phase is lost at each restart.
- Expected: HDS 10.13.5: Master_Ref_Mark is the global time at which the reference is built (matches); restart of cycle time at the reference SOF.
- Impact: bounded timing jitter of at most one NTU between nodes; no functional failure.
- Severity: Low
- Confidence: INFERENCE
- Confirm: level-2 test measuring cycle-time difference between master and slave over many cycles.
- Verdict: waive
- Fix: none
- Why: within the NTU granularity that the HDS describes; document it in 10.13.5.
- Items: RI-96, RI-99
- VN: Master_Ref_Mark lấy tại thời điểm dựng frame và sync_mark không có phần micro nên sai số pha tối đa khoảng một NTU, chấp nhận được nếu được ghi vào spec.

### PB-55 ECS and SGT bits stay set when the command is dropped

- Location: `m_canfd_tt.sv:661-662` (INIT branch), `m_canfd_tt.sv:739-749`, `m_canfd_tt.sv:641-642`
- Trigger: `ecs` or `sgt` written while the node is in INIT, or in a build without PARA_CANFD_TT_EXTSYNC_EN.
- Behaviour: the commands are applied only in the non-INIT branch and only when the parameter is 1; the done pulses that clear the CSR request bits are generated only there, so a dropped command leaves its CSR bit at 1 (and a later ECS then needs a falling edge first because it is edge detected).
- Expected: `spec/csr/debug.json`: the request bit is cleared by hardware when the command is done; a command that is not executed should not leave a pending request.
- Impact: stale request bits visible to software; no data corruption.
- Severity: Low
- Confidence: INFERENCE
- Confirm: write `sgt` in INIT and read `cfd_tt_*` after INIT.
- Verdict: waive
- Fix: none
- Why: harmless once documented (the bits are a request, not a state).
- Items: RI-102
- VN: Lệnh ECS hoặc SGT bị bỏ qua trong INIT hoặc khi không có EXTSYNC vẫn để bit yêu cầu ở mức 1, ảnh hưởng nhỏ.

## 4. Findings

Each finding has an assessment, a verdict and, when it can be fixed, the RTL change and the reason it works. Reviewer severity (`Blocker`, `Major`, `Minor`, `Observation`) is mapped to Critical, High, Medium and Low. Các finding bên dưới là đề xuất của reviewer; engineer quyết định trong findings register.

**Findings register.** One row per finding and per potential bug. The AI fills the first five columns and writes `Pending` in `Engineer Confirmation`; the engineer replaces it with one of `Fix RTL`, `Update document`, `Waive`, `Need more info` and fills Engineer, Date (YYYY-MM-DD) and Resolution (commit, document revision or waiver ID).

| ID | Severity | Title | Evidence | Proposed verdict | Engineer Confirmation | Engineer | Date | Resolution |
|---|---|---|---|---|---|---|---|---|
| F-01 | High | No RTL-versus-model compare test and no assertions for the bit timing requirements | HDS traceability (TEST-036, SVA-010, SVA-011, SVA-014; lines 3783-3787); verification/models/README.md mention | fix | Pending |  |  |  |
| F-02 | Medium | Data timing tuple is validated even when FD is not used, and INIT is not held by the RTL | m_canfd_btl.sv:227-235 (w_cfg_tuple_valid requires w_data_valid whenever FD_EN = 1); m_canfd_bsp.sv:586-587, 6 | fix | Pending |  |  |  |
| F-03 | Medium | tdco = 0 or above 160 silently disables the secondary sample point | m_canfd_tdc.sv:74-77, 105 (w_tdc_delay_valid, o_tdc_active); regs_canfd.json (tdco reset value 0); REQ-BTL-005 | waive | Pending |  |  |  |
| F-04 | Low | TDC logic is built in every configuration | m_canfd_top.sv:1414-1429 (instance not generated conditionally), m_canfd_top.sv:2627 (PARA_CANFD_TDC_EN only d | waive | Pending |  |  |  |
| F-05 | Medium | Illegal `PARA_CANFD_TS_W` (for example 64) is not rejected at elaboration | HDS line 1072 (TS_W 16 or 32) and REQ-PARAM-002 (line 285); m_canfd_ts.sv:70, 90-101 (counter width follows th | fix | Pending |  |  |  |
| F-06 | Medium | Timeout "prescaler" in the HDS has no register or logic | HDS data-width table (about line 2785: counter counts BUS clocks "divided by the timeout prescaler"); regs_can | fix | Pending |  |  |  |
| F-07 | Low | Combinational mux ahead of the first Rx synchronizer flop | m_canfd_pwr.sv:143 (o_can_rx = w_bus_sel_eff ? i_can_rx_b : i_can_rx;), m_canfd_top.sv:1366-1374 (synchronizer | waive | Pending |  |  |  |
| F-08 | Medium | Crossing structure audit incomplete and SVA-006 not found | HDS line 3773 (SVA-006: "A configuration register that the CAN domain uses does not change while INIT is 0");  | fix | Pending |  |  |  |
| F-09 | Medium | PERF-003 has no measured evidence and the key-cache fill is not in its budget | HDS PERF-003 (line 2774), 10.12.2 (lines 2117-2127), 10.12.5; m_canfd_txh.sv:600-1350 (uncached scan before ca | fix | Pending |  |  |  |
| F-10 | Low | Stale comment in the `m_canfd_btl` header | m_canfd_btl.sv:8 ("minimum-tq event" in the module description). | fix | Pending |  |  |  |
| F-11 | High | PARA_CANFD_RTR_EN=0 does not block remote-frame transmission | m_canfd_bsp.sv:1384,686,692; m_canfd_txh.sv:773-775; no use of PARA_CANFD_RTR_EN on the Tx path (grep: only bs | fix | Pending |  |  |  |
| F-12 | High | Non-ISO FD CRC start value is the ISO value | m_canfd_crc.sv:17-19,59-67; m_canfd_bsp.sv:2113-2124 (no niso input); HDS lines 96 and 3939, REQ-FUNC-009, TBD | fix | Pending |  |  |  |
| F-13 | Medium | HDS says ESI is sent only by an error-passive node; RTL also sends the Tx element ESI | m_canfd_bsp.sv:697-698,1542; HDS REQ-FUNC-012, lines 1135, 1955, 2109; bug report P10 F-7 | fix | Pending |  |  |  |
| F-14 | Medium | HDS 10.7.3 example 2 contradicts the form-error treatment of fixed stuff bits | HDS line 1824 vs lines 1917, 2746 (ERR-002/ERR-003); m_canfd_stuf.sv:110-112; m_canfd_bsp.sv:941 | fix | Pending |  |  |  |
| F-15 | Low | FD logic is not removed at RTL level when PARA_CANFD_FD_EN=0 | HDS line 1065; m_canfd_crc.sv:13-76, m_canfd_stuf.sv:15-215, m_canfd_bsp.sv:1460-1464 (no generate on FD_EN) | waive | Pending |  |  |  |
| F-16 | Medium | Stored Rx BRS flag is masked by cfd_ctrl.brse | m_canfd_bsp.sv:1466; m_canfd_btl.sv:417-418 | fix | Pending |  |  |  |
| F-17 | Low | LLC overload starts in the second intermission bit | m_canfd_bsp.sv:1201-1207,1551-1556; REQ-FUNC-018 | none | Pending |  |  |  |
| F-18 | Low | Non-ISO FD: nominal timing may start on the stuff bit before the CRC delimiter | m_canfd_bsp.sv:784 (o_rate_nom_candidate = state==CRC_DEL), m_canfd_bsp.sv:651-656, m_canfd_btl.sv:414-416 | waive | Pending |  |  |  |
| F-19 | Low | Arbitration loss with DAR is reported as cancelled, not failed | m_canfd_bsp.sv:1888-1894; m_canfd_txh.sv:1516-1529,1503; REQ-FUNC-016 | waive | Pending |  |  |  |
| F-20 | High | The assertions of the group (SVA-007, 015, 021, 026, 027, 028) do not exist | spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md (feature table row "Assertions (SVA)": "Not implemented"); HDS traceab | fix | Pending |  |  |  |
| F-21 | High | No directed testbench carries TEST-040, TEST-050, TEST-064 and TEST-061; TEC/REC are not modelled | DV spec rows for "Error detection ... fault confinement" ("TEC / REC not modelled in the reference node"); ver | fix | Pending |  |  |  |
| F-22 | Medium | cfg_fix timing differs from the wording of REQ-ERR-003 and REQ-ERR-005 | m_canfd_eml.sv:337-340 (cfg_fix only at a bus-off restart); m_canfd_btl.sv:326-330 (cfg_fix only while INIT) | fix | Pending |  |  |  |
| F-23 | Low | INIT on bus-off and on clock stop is conditional on enable bits | m_canfd_safe.sv:226-229; csr/m_vlsit_csr_canfd.sv:2635-2636 (both enables reset to 1) | fix | Pending |  |  |  |
| F-24 | Medium | The bus-activity wake-up is not disabled by partial networking | m_canfd_wake.sv:76-85, m_canfd_pwr.sv:128; HDS 10.15.5 ("when wake_bus is set and the partial networking is no | fix | Pending |  |  |  |
| F-25 | Low | trcv_on and trcv_auto have the same effect | m_canfd_pwr.sv:146-149, 241-242, 253 | none | Pending |  |  |  |
| F-26 | Medium | Clock-stop acknowledge conditions differ from REQ-PWR-008 | m_canfd_pwr.sv:298-300 (ack = request & INIT & no frame); m_canfd_top.sv:2371,2375-2378; REQ-PWR-008 text | fix | Pending |  |  |  |
| F-27 | Low | Remote frames are not excluded from the wake-up frame filter | m_canfd_pn.sv:244-245, 129-135; HDS 10.15.6; REQ-PN-003 (ISO 11898-6 not available) | waive | Pending |  |  |  |
| F-28 | Medium | dom_stk is raised at the dom_lim-th dominant sample, not above it | m_canfd_bsp.sv:1802-1805; REQ-ERR-008 ("exceeds"); HDS 10.8.6; TEST-050 ("only above the limit") | fix | Pending |  |  |  |
| F-29 | Low | Non-ISO FD uses the ISO FD CRC-error timing | m_canfd_bsp.sv:1159-1160, 951-954; HDS 10.8.2 and REQ-FUNC-011 (non-ISO is "source-limited") | waive | Pending |  |  |  |
| F-30 | Low | After the 128th recovery occurrence the node needs one more 11-recessive integration | m_canfd_bsp.sv:1231-1234, 1004-1013; HDS 10.8.3 rule 12 ("reset value 129 adds one occurrence"); tb_sys_boff ( | none | Pending |  |  |  |
| F-31 | Low | While the clock-stop request is held any write to cfd_ctrl forces INIT=1 | m_canfd_wprot.sv:230-235 | none | Pending |  |  |  |
| F-32 | Low | Frame-engine error counting in sleep is documented but not tested | HDS 10.15.6 "no test checks this"; PB-21 | fix | Pending |  |  |  |
| F-33 | Low | The 11 recessive bits after the wake-up come from listening, not from a counter | m_canfd_pwr.sv:189-191; HDS 10.15.7; m_canfd_bsp.sv:1004-1013 | none | Pending |  |  |  |
| F-34 | High | Rx filter-walk and store clocks exceed `words x (2+W)` | rtl/m_canfd_rxh.sv:678-752,860-1015; rtl/m_canfd_mram.sv:302-482; HDS 10.11.3, REQ-MSG-014, TEST-043 | fix | Pending |  |  |  |
| F-35 | High | Soft-reset drain, Rx-handler idle and `ovr` of HDS 10.10 are not implemented | HDS 10.10 steps 1-3 (spec lines 1989-1991, 1999); rtl/m_canfd_top.sv:1175-1176,1244,1839; rtl/m_canfd_rst.sv:1 | fix | Pending |  |  |  |
| F-36 | Medium | Soft reset does not clear the Rx buffer new-data flags | HDS 10.10, 10.11.7 ("clears ... the new-data flags"); rtl/m_canfd_rxh.sv:473-479,601-617; rtl/csr/m_vlsit_csr_ | fix | Pending |  |  |  |
| F-37 | Low | REQ-MSG-009 describes the data request differently from 10.12.7 and REQ-MSG-019 | HDS REQ-MSG-009 ("when it is the next valid candidate") vs 10.12.7 step 1 and REQ-MSG-019 ("requested and not  | fix | Pending |  |  |  |
| F-38 | High | No elaboration-time parameter check; invalid `TXH_PIPE_STAGES` silently disables Tx | rtl/ has no $error/$fatal (searched); HDS REQ-PARAM-002, TEST-030; rtl/m_canfd_txh.sv:734-737 | fix | Pending |  |  |  |
| F-39 | Medium | The Tx range check rejects an element when the whole configured section does not fit | rtl/m_canfd_txh.sv:627-631,1157-1158; HDS 10.12.2 step 2, REQ-MSG-001 | waive | Pending |  |  |  |
| F-40 | Medium | Unused payload bytes in the last fetched word of a Tx element are not cleared | rtl/m_canfd_txh.sv:1190,1359; HDS section 9 bundle table, REQ-MSG-021 ("All unused payload bytes and words are | fix | Pending |  |  |  |
| F-41 | Medium | FIFO 1 state and index widths are not removed or sized by the parameters | rtl/m_canfd_rxh.sv:259-273,492-498,572-577,787-817; HDS section 8 (PARA_CANFD_RXFIFO_NUM "FIFO 1 logic and reg | waive | Pending |  |  |  |
| F-42 | Low | A frame held in SEND cannot be cancelled while the BSP does not accept it | rtl/m_canfd_txh.sv:1372-1387; rtl/m_canfd_bsp.sv:553-568; HDS 10.12.9, 10.12.10 | none | Pending |  |  |  |
| F-43 | High | Verification evidence for the MSG requirements is largely missing | HDS 15.x (SVA acceptance "planned; not measured" at spec/...HDS.md:3764-3770); no file in verification/tests,  | fix | Pending |  |  |  |
| F-44 | Medium | The result-to-next-frame budget of 10.12.5 does not include the Tx event writes | rtl/m_canfd_txh.sv:1433-1459,1547-1592; HDS 10.12.5 (formula n_buf + words x (2+W) + 12), REQ-MSG-016 | fix | Pending |  |  |  |
| F-45 | Medium | A Message RAM error in the middle of a store leaves a dedicated Rx buffer partly overwritten | rtl/m_canfd_rxh.sv:869-877,897-904,920-927,943-950; HDS 10.11.6 (dedicated buffer "preserve old contents") | waive | Pending |  |  |  |
| F-46 | Low | Filter list counts are not clamped to the documented limits | rtl/csr/m_vlsit_csr_canfd.sv:4040; spec/regs_canfd.json (sf_num limit 0..128); rtl/m_canfd_rxh.sv:647-659; REQ | fix | Pending |  |  |  |
| F-47 | High | No elaboration-time rejection of illegal parameter combinations (REQ-PARAM-002 not implemented) | grep of rtl/*.sv finds no $error, $fatal, $warning or $info; slang runs in work/illegal/summary.json: 34 of 39 | fix | Pending |  |  |  |
| F-48 | High | TDC_EN, DMA_EN and TT_EN do not remove their logic (REQ-PARAM-001) | top.sv:1414 (u_tdc always instantiated), 1434 (w_tdc_ena_eff not gated), 2627 (TDC_EN only a flag); top.sv:212 | fix | Pending |  |  |  |
| F-49 | Low | SELRANGE warnings are benign dead branches of the generated CSR | m_vlsit_csr_canfd.sv:6788-7116, warnings at 6872-7076; guards (PARA_CFD_PNF_*_COUNT > k) && (<= MAX_COUNT) aro | waive | Pending |  |  |  |
| F-50 | Medium | PARA_CANFD_TXH_PIPE_STAGES is missing from the HDS parameter table and has no range check | m_canfd_txh.sv:679, 687, 703, 730 (generate with <= 2); HDS section 8 table has 46 parameters and no TXH_PIPE_ | fix | Pending |  |  |  |
| F-51 | Medium | Several outputs are combinational functions of flops, not register outputs | m_canfd_irq.sv:124-125 (o_irq_0/1 = line_en & AND-OR of raw, enable and select flops; HDS port table line 953  | fix | Pending |  |  |  |
| F-52 | High | The RTL rule check fails on the current RTL (REQ-RTL-001) | logs/rule_check_rtl.md (this review): 266 ERROR rows, "Rules failed: ARI-05, CMT-05, COM-07, COM-11, COM-13, F | fix | Pending |  |  |  |
| F-53 | High | CFG-MIN and the parameter extremes are not covered by simulation (REQ-VER-002) | SYN.md:315-316, 327-329, 333 ("min ... Not simulated: can_node exposes no FD_EN, RXBUF_MAX or buffer-size defi | fix | Pending |  |  |  |
| F-54 | Low | Seed recording for every random run could not be confirmed | tb_sys_rand_big.sv:261-274 (+SEED, printed in case_begin); m_vlsit_afifo_cell_sync.sv (initial block prints th | none | Pending |  |  |  |
| F-55 | Medium | REQ-PD-001 asks for clock groups; the SDC and HDS 17.1.3 deliberately use none | constraints/m_canfd_top.sdc:3-5 and 33-39 (no set_clock_groups; set_max_delay -datapath_only 10 ns and hold fa | fix | Pending |  |  |  |
| F-56 | Low | A write blocked by m_canfd_wprot is executed as a read and gets no PSLVERR | m_canfd_wprot.sv:194, 212, 227 (o_apb_pwrite = i_apb_pwrite & ~w_wr_blocked); csr.sv:2173-2175 (PSLVERR uses t | none | Pending |  |  |  |
| F-57 | Low | Earlier CDC/RDC/SDC findings are closed in the current RTL and SDC | SDC lines 26-39 use ports and clocks only (CDC F-02, RDC F-02); top.sv:3037 (timestamp read through the status | none | Pending |  |  |  |
| F-58 | High | No elaboration-time check of illegal safety parameter combinations | grep of $error, $fatal over rtl and rtl/csr returns none; slang builds with 0 errors for TRG_EN=1 without TT,  | fix | Pending |  |  |  |
| F-59 | Medium | Register parity covers only the CAN-bound configuration bundle | m_canfd_regpar_map.svh (20 masks, 306 bits) equals the w_cfg_bus_vec concatenation at m_canfd_top.sv:2472 (che | fix | Pending |  |  |  |
| F-60 | Medium | CSR does not gate enable and reaction bits of unbuilt mechanisms; m_canfd_safe always present | m_vlsit_csr_canfd.sv (generated, no build input for cfd_saf_ctrl and cfd_saf_rct bits); m_canfd_top.sv:2440 (u | waive | Pending |  |  |  |
| F-61 | Medium | Interrupt raw bits saf_unc and saf_cor are never set by hardware | m_canfd_top.sv:2194 (bits 28:25 of i_event_local_bus tied to 4'd0, bit 29 = w_saf_irq_event_bus); HDS line 100 | fix | Pending |  |  |  |
| F-62 | Medium | SM-06 mirrors only the error counters, not the bit timing | REQ-SAFE-007 text says bit-timing and error-counter mirror; m_canfd_eml.sv:304-318 mirrors TEC/REC only and gr | fix | Pending |  |  |  |
| F-63 | Low | Lock-step compare is not masked after INIT is cleared (DEC-168) | m_canfd_dcls.sv:365-372, m_canfd_dcls.sv:675-677 (compare enable depends on reset release only); HDS DEC-168 r | waive | Pending |  |  |  |
| F-64 | Low | Status note of the README on REQ-SAFE-010 is stale | m_canfd_top.sv:1657-1822 instantiates the duplicate core under LPARA_CANFD_SAF_BUILD[12]; lint configs saf2_dc | fix | Pending |  |  |  |
| F-65 | Low | init_bo_en and init_stp_en are unprotected and absent from the register description | m_vlsit_csr_canfd.sv:248-249, m_vlsit_csr_canfd.sv:2571-2575 (cfd_ctrl bits 19 and 20, reset 1); m_canfd_wprot | fix | Pending |  |  |  |
| F-66 | High | No test selects the safety level presets | verification/env/system/can_node.sv:85-92 (SAF_MASK_N sets explicit options); grep finds no SAF_LEVEL in the v | fix | Pending |  |  |  |
| F-67 | Low | Limits of the diagnostic checkers apbchk, clkmon crossing and HELD mode | m_canfd_apbchk.sv:49-64 (2-bit counters, compare at psel low), m_canfd_clkmon.sv (16 independent Gray bit sync | none | Pending |  |  |  |
| F-68 | High | REQ-TT-018 (FD eligibility in TT windows) is not implemented | m_canfd_tt.sv:528-534 (only a permit), m_canfd_bsp.sv:1383-1388, m_canfd_bsp.sv:1454-1461; HDS REQ-TT-018 (lin | fix | Pending |  |  |  |
| F-69 | High | Several configuration errors of 10.13.4 are not detected | HDS 10.13.4 (error list); m_canfd_tt.sv:772-821, m_canfd_tt.sv:936-1035. | fix | Pending |  |  |  |
| F-70 | High | Fatal reaction and error-level mapping are incomplete | HDS 10.13.10 (lines 2335-2337) and 10.13.11; m_canfd_tt.sv:1121-1127, m_canfd_tt.sv:1149; m_canfd_pwr.sv:120-1 | fix | Pending |  |  |  |
| F-71 | High | `ecs` cannot load a new NumCfg | m_canfd_wprot.sv:138-141, m_canfd_cdc.sv:362-378, m_canfd_tt.sv:739-743; spec/csr/debug.json numcfg descriptio | fix | Pending |  |  |  |
| F-72 | High | A merged window does not arbitrate by priority | HDS 10.13.3 (merged arbitrating row); m_canfd_txh.sv:1045-1057, m_canfd_txh.sv:918-922, m_canfd_tt.sv:962-987. | fix | Pending |  |  |  |
| F-73 | Medium | `iwt` timing and the "message seen" rule | HDS 10.13.6; m_canfd_tt.sv:1002-1004. | fix | Pending |  |  |  |
| F-74 | Medium | tt_mode 1 behaves like an active TT mode | m_canfd_tt.sv:376, m_canfd_tt.sv:1149, spec/csr/debug.json:7862; HDS 10.15.6 (sleep refusal for mode 2/3). | fix | Pending |  |  |  |
| F-75 | Medium | Meaning of `ssm`, `sbc` and `csm` | HDS 10.13.10 (event table: ssm start of matrix cycle, sbc start of basic cycle, csm change of synchronisation  | fix | Pending |  |  |  |
| F-76 | Medium | Reference message layout has no named constants | REQ-TT-017; m_canfd_tt.sv:433-436, m_canfd_tt.sv:499-510, m_canfd_tt.sv:829, m_canfd_tt.sv:869, m_canfd_tt.sv: | fix | Pending |  |  |  |
| F-77 | Medium | NTU ratio limit of level 1 cannot be generated and is not checked | m_canfd_tt.sv:367-375, m_canfd_tt.sv:751-765; spec/csr/debug.json numcfg description (level 1: NumCfg >= 4 x D | fix | Pending |  |  |  |
| F-78 | High | No elaboration check of illegal parameter combinations (REQ-PARAM-002) | HDS REQ-PARAM-002 (line 285) and the illegal-combination list (line 1112); grep of $error/$fatal in rtl/ retur | fix | Pending |  |  |  |
| F-79 | Low | Tx_Enable window must cover the BUS-domain fetch latency | m_canfd_cdc.sv:454-565, m_canfd_txh.sv:1170-1313, m_canfd_bsp.sv:578-581. | waive | Pending |  |  |  |
| F-80 | Medium | Rx-miss "seen" window is one basic cycle, not one matrix cycle | HDS 10.13.3 (Rx trigger); m_canfd_tt.sv:875 and m_canfd_tt.sv:1060 (reg_rx_seen <= '0 at each reference). | waive | Pending |  |  |  |
| F-81 | Medium | Verification evidence for the TT requirements is thin | HDS test table (lines 3676-3682, 3713-3721, 3741-3751); verification/tests/system/tb_sys_tt*.sv, verification/ | fix | Pending |  |  |  |
| F-82 | Medium | Waived lint is not clean with the current Verilator | lint/vlsit_canfd_waiver.vlt, csr/m_vlsit_csr_canfd.sv:6872-7076, m_canfd_top.sv:360, logs under C:\AIUsage\ses | waive | Pending |  |  |  |
| F-83 | High | RTL rule check fails with 266 errors and no waiver | C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\rule_check_rtl.md, m_canfd_bsp.sv:636-1500 | fix | Pending |  |  |  |
| F-84 | High | Lint, rule-check, CDC and RDC evidence is older than the RTL | git commit 2fed1f8 (2026-12-09), lint/lint_20261205/, review/cdc_2026-12-08/vlsit_cdc_2026-12-08.md, review/rd | fix | Pending |  |  |  |
| F-85 | Medium | No timing or gate-level synthesis evidence | constraints/m_canfd_top.sdc, spec/VLSIT_CAN_FD_CONTROLLER_SYN.md | none | Pending |  |  |  |
| F-86 | Medium | Reset value of cfd_tt_mtx.rdlc is outside its legal range (found by the audit of the review) | rtl/csr/m_vlsit_csr_canfd.sv:5443, m_canfd_tt.sv:503, m_canfd_tt.sv:773-777 | fix | Pending |  |  |  |
| PB-01 | High | Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick | m_canfd_btl.sv:359-436 (branch order); the affected branches are m_canfd_btl.sv:379-382 (SEG1 lengthen) and m_ | fix | Pending |  |  |  |
| PB-02 | Medium | Bus-off recovery is not treated as bus integration by the BTL | m_canfd_bsp.sv:773-778 (o_bus_integrating, o_hard_sync_en); also m_canfd_bsp.sv:546 (w_bo_recover). | fix | Pending |  |  |  |
| PB-03 | High | Rx timestamp is not captured for a frame received after a lost arbitration | m_canfd_bsp.sv:1502-1506 (arbitration loss), m_canfd_bsp.sv:1436 and m_canfd_bsp.sv:1547 (the only loads of re | fix | Pending |  |  |  |
| PB-04 | High | Stale reg_err_del_count shortens an overload delimiter | m_canfd_bsp.sv:1681-1706 (second casez, arm 3'b01? at 1691-1693 does not clear reg_err_del_count); read at m_c | fix | Pending |  |  |  |
| PB-05 | High | Stale reg_interm_count after INTERM -> OVL shortens the following intermission | m_canfd_bsp.sv:1650-1655 (INTERM branch increments in the same cycle as the exit to OVL); cleared only at m_ca | fix | Pending |  |  |  |
| PB-06 | High | SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD) | m_canfd_bsp.sv:607-612 (IDLE term reg_idle_count >= LPARA_IDLE_BITS); counter at m_canfd_bsp.sv:1749-1764; sam | fix | Pending |  |  |  |
| PB-07 | Medium | Acknowledged remote frame gives no rx_success when PARA_CANFD_RTR_EN=0 | m_canfd_bsp.sv:993-994 (w_rx_end_good), m_canfd_bsp.sv:1980-1983; consumer m_canfd_eml.sv:141 | fix | Pending |  |  |  |
| PB-08 | Low | Stale reg_err_passive masks the bit error of an overload flag | m_canfd_bsp.sv:913-916 w_flag_bit_err (~reg_err_passive also for state OVL); reg_err_passive written only at m | fix | Pending |  |  |  |
| PB-09 | Low | Join blocked in IDLE for a former error-passive transmitter after its suspend time | m_canfd_bsp.sv:595-603 (~(i_err_passive & reg_tx_role) for state IDLE and INTERM) | waive | Pending |  |  |  |
| PB-10 | Low | Classic frame sent with DLC code 9..15 when an FD-flagged element is sent with FD disabled | m_canfd_bsp.sv:513-529 (clamps keyed to raw w_tx_header1[5]), m_canfd_bsp.sv:1385-1389; m_canfd_txh.sv:769-771 | fix | Pending |  |  |  |
| PB-11 | High | Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error interrupt | m_canfd_bsp.sv:1902 (capture condition), m_canfd_bsp.sv:951-954 (CRC flag start), m_canfd_bsp.sv:1956-1957 | fix | Pending |  |  |  |
| PB-12 | High | Counter mirror (SM-06) lacks the restricted-operation hold and raises a false safety fault | m_canfd_eml.sv:304-315 | fix | Pending |  |  |  |
| PB-13 | Medium | cfd_sts.rbrs and cfd_sts.resi read the wrong signals | m_canfd_bsp.sv:801-802 | fix | Pending |  |  |  |
| PB-14 | Medium | Dominant bit after an overload flag adds REC+8 (rule 2 applies to the error flag) | m_canfd_bsp.sv:2008-2011, m_canfd_bsp.sv:1691-1693 | fix | Pending |  |  |  |
| PB-15 | Low | Overload-flag bit errors are not counted when the previous error flag was passive | m_canfd_bsp.sv:913-916, m_canfd_bsp.sv:1515-1521 | fix | Pending |  |  |  |
| PB-16 | Low | Pending passive-ACK decision survives an INIT and later adds TEC+8 to an unrelated error | m_canfd_bsp.sv:1926-1945 | fix | Pending |  |  |  |
| PB-17 | Medium | Hardware INIT load at bus-off is a single pulse and is lost against a coincident software write | m_canfd_safe.sv:226-229, csr/m_vlsit_csr_canfd.sv:2628-2629 | fix | Pending |  |  |  |
| PB-18 | Medium | Clock stop request in a sleeping partial-networking node sets INIT and blinds the wake-up frame filt | m_canfd_pwr.sv:155-156, m_canfd_bsp.sv:1241-1242, m_canfd_bsp.sv:607-612 | fix | Pending |  |  |  |
| PB-19 | Medium | The transceiver wake source is edge-only; a wake level already high is lost | m_canfd_wake.sv:73-74, m_canfd_pwr.sv:128-129 | fix | Pending |  |  |  |
| PB-20 | Medium | A rejected timing tuple blocks only the transmit start; the node still receives, acknowledges and si | m_canfd_bsp.sv:586, m_canfd_bsp.sv:602, m_canfd_bsp.sv:797, m_canfd_btl.sv:328-330 | fix | Pending |  |  |  |
| PB-21 | Medium | A silent node (sleep, wake pending, restart) counts REC+8 per bit of its suppressed error flag | m_canfd_bsp.sv:740-742, m_canfd_bsp.sv:913-916, m_canfd_bsp.sv:1946-1951 | fix | Pending |  |  |  |
| PB-22 | Low | A refused sleep request can turn into a sleep entry when the Tx request drains before the done pulse | m_canfd_pwr.sv:131-133, m_canfd_pwr.sv:164-169, m_canfd_pwr.sv:313 | fix | Pending |  |  |  |
| PB-23 | High | Tx event FIFO `fill` not updated when a software acknowledge coincides with an event push | rtl/m_canfd_txh.sv:1086-1089 (inputs :791-799) | fix | Pending |  |  |  |
| PB-24 | High | Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock | rtl/m_canfd_rxh.sv:601-618; rtl/m_canfd_rst.sv:136-142; rtl/m_canfd_top.sv:1175-1176,1839 | fix | Pending |  |  |  |
| PB-25 | High | Overwrite mode: generation number is written after the data, so a torn read can go unnoticed | rtl/m_canfd_rxh.sv:860-1015 (store order), :776,806 (generation) | fix | Pending |  |  |  |
| PB-26 | Medium | Filter walk never ends for `sf_num` above 128 | rtl/m_canfd_rxh.sv:236-237,659,740,749; rtl/csr/m_vlsit_csr_canfd.sv:4040 | fix | Pending |  |  |  |
| PB-27 | Medium | Request/cancel bits of Tx buffers above `TXBUF_MAX` can never be cleared and block sleep | rtl/m_canfd_top.sv:924-925,1150,3002-3005; rtl/m_canfd_txh.sv:398-409,426,1119-1123 | fix | Pending |  |  |  |
| PB-28 | Medium | Completed or cancelled buffer is read again because the CSR clears the request one clock late | rtl/m_canfd_txh.sv:641-642,1098-1101,1137-1169,1415-1423,1861-1863 (clear pending), :1060-1068; rtl/csr/m_vlsi | fix | Pending |  |  |  |
| PB-29 | Medium | A cancel bit written for a buffer without a pending request stays set and cancels the next request | rtl/m_canfd_txh.sv:398-409,1060-1070,1137-1153; rtl/csr/m_vlsit_csr_canfd.sv:4639-4640 | fix | Pending |  |  |  |
| PB-30 | Medium | Rx buffer new-data: hardware set overwrites a simultaneous software write-1-to-clear | rtl/m_canfd_rxh.sv:476-479; rtl/csr/m_vlsit_csr_canfd.sv:4521-4523 | fix | Pending |  |  |  |
| PB-31 | Low | Local range rejection has no bubble: the same rejected request is granted again | rtl/m_canfd_mram.sv:354-378 (compare :379-386, :470-474) | fix | Pending |  |  |  |
| PB-32 | Low | Tx arbitration key uses bits [17:0] of base-frame identifiers | rtl/m_canfd_txh.sv:530-531, :512-514 | fix | Pending |  |  |  |
| PB-33 | High | Soft-reset pulse is lost when the Rx handler is busy | rtl/m_canfd_rst.sv:137; rtl/m_canfd_top.sv:1175-1176, 1839, 1848; rtl/m_canfd_rxh.sv:459, 601-612 | fix | Pending |  |  |  |
| PB-34 | Medium | DMA requests can still rise when PARA_CANFD_DMA_EN is 0 | rtl/m_canfd_top.sv:2127-2158 (2135, 2153); rtl/csr/m_vlsit_csr_canfd.sv:221 | fix | Pending |  |  |  |
| PB-35 | Medium | Illegal parameter values elaborate silently into an undefined design | rtl/m_canfd_top.sv:1-420 (parameter list) | fix | Pending |  |  |  |
| PB-36 | Low | Message RAM watchdog timeout drops the request before the acknowledge | rtl/m_canfd_mram.sv:431-461, 388-389 | waive | Pending |  |  |  |
| PB-37 | High | SAF_LEVEL presets do not enable the RAM ECC, memory watchdog and counter mirror producers | m_canfd_top.sv:2041-2042, m_canfd_top.sv:1619 (against m_canfd_top.sv:221-233) | fix | Pending |  |  |  |
| PB-38 | Medium | Automatic enable of the message RAM watchdog has no effect | m_canfd_mram.sv:227, m_canfd_top.sv:2054 | fix | Pending |  |  |  |
| PB-39 | Medium | Error-counter mirror lacks the restricted-operation hold of the primary counters | m_canfd_eml.sv:304-314 (primary hold at m_canfd_eml.sv:167) | fix | Pending |  |  |  |
| PB-40 | Low | Clock monitor may flag a legal clock stop or a fractional clock ratio | m_canfd_clkmon.sv:81-102, m_canfd_top.sv:2492 | waive | Pending |  |  |  |
| PB-41 | Low | Local stop can stay latched when the CAN fault event does not reach the BUS INIT | m_canfd_top.sv:1442-1453, m_canfd_cdc.sv:846-860, m_canfd_safe.sv:193-212 | none | Pending |  |  |  |
| PB-42 | Critical | Phase half-step loses its carry for error -1 | m_canfd_tt.sv:460-461 | fix | Pending |  |  |  |
| PB-43 | High | Master cycle count runs one ahead of the slaves | m_canfd_tt.sv:434 and m_canfd_tt.sv:1041-1047 (slave side: m_canfd_tt.sv:869) | fix | Pending |  |  |  |
| PB-44 | High | The master wipes the global-time preset at every own reference | m_canfd_tt.sv:1051-1057 (preset at m_canfd_tt.sv:744-749) | fix | Pending |  |  |  |
| PB-45 | High | Held CDC miss data is re-applied to the CSR | m_canfd_tt_miss.sv:65-75 with m_canfd_sync_hsk.sv:89-109 | fix | Pending |  |  |  |
| PB-46 | High | An accepted reference frame can stay pending in BSP and leave late | m_canfd_tt.sv:517-524; m_canfd_bsp.sv:553-571, m_canfd_bsp.sv:578-581, m_canfd_bsp.sv:595-603 | fix | Pending |  |  |  |
| PB-47 | High | A master's Watch trigger fires `wtr` inside a gap | m_canfd_tt.sv:995-1011 (gap start at m_canfd_tt.sv:944-948) | fix | Pending |  |  |  |
| PB-48 | Medium | TT block is not inert with PARA_CANFD_TT_EN = 0 | m_canfd_tt.sv:827-891 and m_canfd_tt.sv:1149 | fix | Pending |  |  |  |
| PB-49 | Medium | Watchdog fires in tt_mode 0 with the reset value | m_canfd_tt.sv:1102-1119; reset value at csr/m_vlsit_csr_canfd.sv:5477 | fix | Pending |  |  |  |
| PB-50 | Medium | Stop-watch is not re-armed when software clears swe | m_canfd_tt.sv:1094-1100 | fix | Pending |  |  |  |
| PB-51 | Medium | Sequencer skips non-matching entries one per NTU | m_canfd_tt.sv:1023-1033 (condition at m_canfd_tt.sv:937-939) | fix | Pending |  |  |  |
| PB-52 | Medium | Window counter is not re-armed and loses a trigger exactly tew later | m_canfd_tt.sv:965-979 and m_canfd_tt.sv:1085-1086 | fix | Pending |  |  |  |
| PB-53 | Medium | Cycle time runs while the trigger cache is still loading | m_canfd_tt.sv:752-761 with m_canfd_tt.sv:376 and m_canfd_tt.sv:772-821 | fix | Pending |  |  |  |
| PB-54 | Low | Reference timing loses the micro fraction and uses the frame-build time | m_canfd_tt.sv:438 (build time), m_canfd_tt.sv:868 and m_canfd_tt.sv:1041 | waive | Pending |  |  |  |
| PB-55 | Low | ECS and SGT bits stay set when the command is dropped | m_canfd_tt.sv:661-662 (INIT branch), m_canfd_tt.sv:739-749, m_canfd_tt.sv:641-642 | waive | Pending |  |  |  |

### F-01 No RTL-versus-model compare test and no assertions for the bit timing requirements

- Severity: `High` (reviewer scale Major)
- Label: `FACT`
- Evidence: HDS traceability (TEST-036, SVA-010, SVA-011, SVA-014; lines 3783-3787); `verification/models/README.md` mentions TEST-036; no `tb_btl_cmp` file exists in `verification/tests`; a search for `SVA-010`, `SVA-011`, `SVA-014` finds only the HDS table; `rtl/` has no `assert property`.
- Owner: `verification`
- Assessment: TEST-036 is the planned cycle comparison between `m_canfd_btl` and `can_bit_timing_model.py` and has no testbench; the SVA properties for one sample between tx_points, the sample position `1 + len1`, and BRS + CRC delimiter length were not found. `tb_btl_edge.sv` does not compare tx_point or the resync phase, and `tb_btl_osc.sv` keeps phase errors within SJW so the shorten branch is not driven. This is the reason why PB-01 is not detected. REQ-BTL-006, REQ-BTL-007 and REQ-BTL-009 are therefore `not verified`.
- Verdict: `fix`
- Fix: write `tb_btl_cmp.sv` that drives the RTL and the model with the same random edge pattern, brp 1..4, SJW 1..4, nominal and data phase, and compares `sample`, `tx_point`, `sync_edge` every clock; add SVA-010, SVA-011 and SVA-014 as bound assertions.
- Why: the comparison reproduces PB-01 and prevents regressions of the sample position.
- VN: Chưa có testbench so sánh RTL với model (TEST-036) và các SVA-010/011/014 nên lỗi PB-01 không bị phát hiện.

### F-02 Data timing tuple is validated even when FD is not used, and INIT is not held by the RTL

- Severity: `Medium` (reviewer scale Minor)
- Label: `INFERENCE`
- Evidence: `m_canfd_btl.sv:227-235` (`w_cfg_tuple_valid` requires `w_data_valid` whenever FD_EN = 1); `m_canfd_bsp.sv:586-587, 601-602, 797-798` (`i_timing_cfg_valid` gates the transmit start and shows `init_ack`); `regs_canfd.json` reset values (all nbt and dbt fields reset to 0); HDS line 1630 and REQ-ERR-005 ("keeps INIT asserted").
- Owner: `specification`
- Assessment: in a build with FD_EN = 1 the reset values give a data total of 4 tq (< 5), so a node that uses only Classic frames must still program a legal data tuple, otherwise `i_timing_cfg_valid` stays 0, `cfd_sts.init_ack` stays 1 and no frame is started. The HDS does not say so. Also the RTL realizes "INIT remains asserted" through `init_ack` and the transmit gating, not by holding the CSR bit; the receive path is not gated by `i_timing_cfg_valid` (no use in `w_rx_sof_start`), so a node with an illegal tuple can still receive with the clamped values.
- Verdict: `fix`
- Fix: state the rule in HDS 10.6.1 (or check the data tuple only when `fdoe` or `brse` is set) and describe the status meaning of "INIT remains asserted".
- Why: removes a configuration trap for Classic-only use and aligns the text with the implementation.
- VN: Tuple data timing bị kiểm tra cả khi chỉ dùng Classic CAN và INIT không bị giữ mà chỉ thể hiện bằng init_ack, spec cần ghi rõ điều này.

### F-03 tdco = 0 or above 160 silently disables the secondary sample point

- Severity: `Medium` (reviewer scale Minor)
- Label: `FACT`
- Evidence: `m_canfd_tdc.sv:74-77, 105` (`w_tdc_delay_valid`, `o_tdc_active`); `regs_canfd.json` (tdco reset value 0); REQ-BTL-005 ("tdco shall support 1 to 160 tq.min").
- Owner: `specification`
- Assessment: when `tdc_ena` = 1 and `tdco` is 0 or above 160, or the sum leaves 1..287, `o_tdc_active` stays 0 and the receiver falls back to the primary sample point; no `cfg_fix` is raised and the user is not told. The reset value of `tdco` is 0, so a software that only sets `tdc_ena` has no secondary sample point.
- Verdict: `waive`
- Fix: document the fallback in HDS 10.6.9 and in the CSR description of `cfd_tdc.tdco`, or raise `cfg_fix` for `tdc_ena` = 1 with an illegal tdco.
- Why: the behaviour is deliberate and safe, but invisible to software.
- VN: Khi tdco bằng 0 hoặc lớn hơn 160 thì TDC tự tắt mà không báo cfg_fix, nên cần ghi rõ trong tài liệu.

### F-04 TDC logic is built in every configuration

- Severity: `Low` (reviewer scale Observation)
- Label: `INFERENCE`
- Evidence: `m_canfd_top.sv:1414-1429` (instance not generated conditionally), `m_canfd_top.sv:2627` (`PARA_CANFD_TDC_EN` only drives the feature bit).
- Owner: `RTL`
- Assessment: the 287-entry history is present with FD_EN = 0 or TDC_EN = 0; it costs area but has no functional effect (the measurement start requires the FD frame conditions). REQ-BTL-005 only requires that FD builds contain TDC. The HDS parameter text suggests the logic disappears with the parameter.
- Verdict: `waive`
- Fix: optionally wrap the instance in a generate block on `FD_EN & TDC_EN` or correct the parameter text.
- Why: area only.
- VN: Khối TDC luôn được tạo kể cả khi FD_EN hoặc TDC_EN bằng 0, chỉ tốn diện tích và không ảnh hưởng chức năng.

### F-05 Illegal `PARA_CANFD_TS_W` (for example 64) is not rejected at elaboration

- Severity: `Medium` (reviewer scale Minor)
- Label: `FACT`
- Evidence: HDS line 1072 (TS_W 16 or 32) and REQ-PARAM-002 (line 285); `m_canfd_ts.sv:70, 90-101` (counter width follows the parameter, upper bits dropped); `m_canfd_top.sv:2623` (`ts_w32 = (TS_W == 32)`); a search of `rtl/` finds no `$error` or `$fatal`.
- Owner: `RTL`
- Assessment: the user's brief names a 16/32/64 timestamp width, but the HDS allows only 16 and 32. With 64 the RTL silently builds a 64-bit counter whose value is truncated to 32 bits in the frame word and the feature register reports a 16-bit timestamp (`ts_w32 = 0`). REQ-PARAM-002 elaboration checks are missing for all parameters (cross-group).
- Verdict: `fix`
- Fix: add an elaboration check (`$error` in a generate block) for `PARA_CANFD_TS_W` not in {16, 32}; if 64 is wanted, extend the spec, the frame word and the CSR.
- Why: a wrong parameter then fails at elaboration instead of giving a silent mis-configuration.
- VN: Giá trị PARA_CANFD_TS_W ngoài 16/32 (ví dụ 64) không bị từ chối khi elaborate mà bị cắt về 32 bit và báo ts_w32 = 0.

### F-06 Timeout "prescaler" in the HDS has no register or logic

- Severity: `Medium` (reviewer scale Minor)
- Label: `FACT`
- Evidence: HDS data-width table (about line 2785: counter counts BUS clocks "divided by the timeout prescaler"); `regs_canfd.json` (`cfd_tout_cfg`: tout_on, tout_sel, tout_per only); `m_canfd_ts.sv:143-180` (counts BUS clocks).
- Owner: `specification`
- Assessment: the spec text mentions a prescaler of the timeout counter that does not exist; the RTL and CSR agree with each other, so the HDS is the stale part.
- Verdict: `fix`
- Fix: remove "divided by the timeout prescaler" from the HDS or add the prescaler.
- Why: removes an unimplementable statement.
- VN: HDS nhắc tới timeout prescaler nhưng CSR và RTL không có, nên cần sửa tài liệu.

### F-07 Combinational mux ahead of the first Rx synchronizer flop

- Severity: `Low` (reviewer scale Observation)
- Label: `FACT`
- Evidence: `m_canfd_pwr.sv:143` (`o_can_rx = w_bus_sel_eff ? i_can_rx_b : i_can_rx;`), `m_canfd_top.sv:1366-1374` (synchronizer input).
- Owner: `RTL`
- Assessment: a CDC tool will flag logic before the first synchronizer stage; the select is a quasi-static CAN-domain register, so in operation no glitch reaches the flop, but a change of the select while a pin toggles can produce a glitch.
- Verdict: `waive`
- Fix: none required; document the select as static while the node is active, or move the mux behind two separate synchronizers.
- Why: the select changes only in a quiescent state.
- VN: Có một mux tổ hợp trước flop synchronizer đầu tiên của đường Rx; select là thanh ghi gần như tĩnh nên chấp nhận được nhưng CDC tool sẽ báo.

### F-08 Crossing structure audit incomplete and SVA-006 not found

- Severity: `Medium` (reviewer scale Minor)
- Label: `FACT`
- Evidence: HDS line 3773 (SVA-006: "A configuration register that the CAN domain uses does not change while INIT is 0"); no match for SVA-006 in `rtl/` or `verification/`; `m_canfd_cdc.sv:531-1040` only skimmed.
- Owner: `verification`
- Assessment: REQ-CLK-002 is traced by TEST-029 (reset skew) and SVA-006; the property is not in the repository, and TEST-029 does not test the quasi-static configuration rule. The snapshot logic in `m_canfd_cdc.sv:351-382` implements the rule, but a full per-crossing audit needs a CDC review.
- Verdict: `fix`
- Fix: add SVA-006 as a bound assertion on `reg_cfg_can`; run a CDC tool on the 306-bit bundle and the handshake crossings.
- Why: converts the structural argument into evidence.
- VN: SVA-006 chưa có trong repo và các crossing còn lại chưa được kiểm toàn bộ nên REQ-CLK-002 chưa có bằng chứng.

### F-09 PERF-003 has no measured evidence and the key-cache fill is not in its budget

- Severity: `Medium` (reviewer scale Minor)
- Label: `INFERENCE`
- Evidence: HDS PERF-003 (line 2774), 10.12.2 (lines 2117-2127), 10.12.5; `m_canfd_txh.sv:600-1350` (uncached scan before candidate selection).
- Owner: `specification`
- Assessment: the PERF-003 formula counts a scan of 33 BUS clocks, the element words and 3 CAN clocks, but the key-cache fill (two header words per uncached request, about 5 to 6 BUS clocks each) is not in it. With many buffers requested at the same time (for example after INIT) the first frame can start later than the formula. The item is a Goal, with no wait state, verified by simulation, and no measured result was found.
- Verdict: `fix`
- Fix: either add the cache fill (N x 2 x (2 + W)) to PERF-003 or add a test that measures the latency for 1 and 32 simultaneous requests (TEST-016/031) and state the number.
- Why: the goal becomes measurable and consistent with the implementation.
- VN: PERF-003 chưa có số đo và công thức chưa tính thời gian nạp key cache cho các buffer mới request nên khi nhiều buffer cùng request độ trễ có thể dài hơn.

### F-10 Stale comment in the `m_canfd_btl` header

- Severity: `Low` (reviewer scale Observation)
- Label: `FACT`
- Evidence: `m_canfd_btl.sv:8` ("minimum-tq event" in the module description).
- Owner: `RTL`
- Assessment: since DEC-104 the BTL exports no minimum time-quantum event to the TDC (REQ-BTL-012); the header comment still names it.
- Verdict: `fix`
- Fix: remove "minimum-tq event" from the comment.
- Why: avoids a wrong picture of the interface.
- VN: Comment đầu file m_canfd_btl vẫn nhắc minimum-tq event dù BTL không còn xuất tick cho TDC.

### F-11 PARA_CANFD_RTR_EN=0 does not block remote-frame transmission

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: `m_canfd_bsp.sv:1384,686,692`; `m_canfd_txh.sv:773-775`; no use of PARA_CANFD_RTR_EN on the Tx path (grep: only bsp:994, rxh:640); HDS REQ-FUNC-002, line 1067
- Owner: RTL
- Assessment: REQ-FUNC-002 says that with RTR_EN=0 no remote frame shall be transmitted and HDS 1067 says the option 'adds remote frame transmit and receive'. A Tx element with RTR=1 in a CFG-MIN style build is sent as a Classic remote frame. The HDS also does not say what happens to such an element (cancelled, sent as data frame, error), so the intended behaviour is not specified.
- Verdict: fix
- Fix: decide the behaviour in the HDS (suggested: send as a data frame with length from DLC, or report the buffer as failed); implement it by gating reg_tx_rtr / w_tx_header0[29] with `(PARA_CANFD_RTR_EN == 32'd1)` at bsp:1384 and the length zeroing at bsp:524/txh:773.
- Why: the gate is a constant for the build, so synthesis removes the remote-frame logic.
- VN: Chưa có cơ chế chặn phát remote frame khi RTR_EN=0 và HDS cũng chưa nói rõ phần tử Tx RTR bị xử lý thế nào.

### F-12 Non-ISO FD CRC start value is the ISO value

- Severity: `High` (reviewer scale Major)
- Label: INFERENCE
- Evidence: `m_canfd_crc.sv:17-19,59-67`; `m_canfd_bsp.sv:2113-2124` (no niso input); HDS lines 96 and 3939, REQ-FUNC-009, TBD-001
- Owner: RTL
- Assessment: FACT: the same CRC17/CRC21 initial values (0x10000, 0x100000) and the same stream (with dynamic stuff bits) are used for non-ISO and ISO frames; the niso bit only changes stuffing (no fixed stuff bits, no SBC). HDS FEAT-003 (line 96) says the formats differ in 'CRC start value and fixed stuff bit count' and SYS-N (line 3939) expects 'CRC initial value 0' for non-ISO. INFERENCE: such a node does not match the HDS non-ISO model nor a Bosch non-ISO node, so the interoperability goal of FEAT-003 is not met; the real Bosch value depends on REF-002, which is not available (HDS ASM-006).
- Verdict: fix
- Fix: add an input `i_niso` to m_canfd_crc selecting init 0 for CRC17/21 when the frame is non-ISO (and decide from REF-002 whether stuff bits belong to the non-ISO CRC), or state in the HDS that non-ISO uses the ISO init and drop the SYS-N expectation.
- Why: removes the mismatch between RTL, HDS description and the verification model.
- VN: CRC của non-ISO vẫn khởi tạo như ISO trong khi HDS nói non-ISO bắt đầu từ 0, cần thêm đầu vào niso cho m_canfd_crc hoặc sửa HDS.

### F-13 HDS says ESI is sent only by an error-passive node; RTL also sends the Tx element ESI

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `m_canfd_bsp.sv:697-698,1542`; HDS REQ-FUNC-012, lines 1135, 1955, 2109; bug report P10 F-7
- Owner: specification
- Assessment: RTL sends `i_err_passive | reg_tx_esi`; F-7 (designer decision per ISO 11898-1:2024 6.6.11.3, per the RTL comment) lets a gateway forward ESI. REQ-FUNC-012 and three description lines were not updated, so the HDS and the RTL disagree for an error-active node whose element has ESI=1 (RTL sends recessive).
- Verdict: fix
- Fix: update REQ-FUNC-012 and the register/element descriptions to 'recessive when the element ESI bit is set or the node is error passive'.
- Why: the specification then matches the decided behaviour and TEST-010/SYS-F-08 can check both.
- VN: HDS còn ghi ESI chỉ do node error-passive gửi trong khi RTL (quyết định F-7) gửi thêm ESI của Tx element, cần sửa HDS.

### F-14 HDS 10.7.3 example 2 contradicts the form-error treatment of fixed stuff bits

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: HDS line 1824 vs lines 1917, 2746 (ERR-002/ERR-003); `m_canfd_stuf.sv:110-112`; `m_canfd_bsp.sv:941`
- Owner: specification
- Assessment: the example says a recessive sample at a fixed slot pulses o_rx_stuff_err, but the RTL (and ERR-002/ERR-003, ISO 6.6.13.3.1 as quoted in the RTL) raises o_rx_fixed_err and a form error, not a stuff error.
- Verdict: fix
- Fix: change the example text to o_rx_fixed_err / form error.
- Why: avoids a wrong expectation in a protocol test or in an SVA written from the HDS.
- VN: Ví dụ 2 trong HDS 10.7.3 ghi o_rx_stuff_err cho vi phạm fixed stuff bit nhưng RTL và ERR-003 coi đó là form error.

### F-15 FD logic is not removed at RTL level when PARA_CANFD_FD_EN=0

- Severity: `Low` (reviewer scale Observation)
- Label: INFERENCE
- Evidence: HDS line 1065; `m_canfd_crc.sv:13-76`, `m_canfd_stuf.sv:15-215`, `m_canfd_bsp.sv:1460-1464` (no generate on FD_EN)
- Owner: RTL
- Assessment: HDS says the FD logic (CRC17/21, fixed stuff bits, stuff count) is removed with FD_EN=0; in bsp/stuf/crc it is only tied off by constants (reg_frame_fd is a constant 0), so a synthesis tool is expected to remove it but the RTL does not. Area only; no functional effect (RI-16).
- Verdict: waive
- Fix: none required; optionally wrap the CRC17/21 and SBC logic in a generate on PARA_CANFD_FD_EN.
- Why: constant propagation removes the cones.
- VN: Khi FD_EN=0 logic FD chỉ bị nối hằng chứ không được loại bỏ ở mức RTL, ảnh hưởng chỉ là diện tích.

### F-16 Stored Rx BRS flag is masked by cfd_ctrl.brse

- Severity: `Medium` (reviewer scale Minor)
- Label: INFERENCE
- Evidence: `m_canfd_bsp.sv:1466`; `m_canfd_btl.sv:417-418`
- Owner: RTL
- Assessment: the receive BRS bit is stored as `w_rx_bit & i_cfd_ctrl_brse`, but the BTL switches to the data phase on the received BRS bit regardless of brse, so with brse=0 a received BRS frame has data-phase timing and the Rx element flag BRS=0. For a transmitter the term is correct (BRS sent = element BRS & brse). The HDS statement for the Rx BRS flag was not found; software that reads the flag would be misled.
- Verdict: fix
- Fix: for a receiver (not tx_role) store `w_rx_bit` unmasked.
- Why: the flag then shows what was on the bus.
- VN: Cờ BRS của frame nhận bị che bởi brse dù BTL vẫn chuyển tốc độ, nên cờ lưu có thể sai khi brse=0.

### F-17 LLC overload starts in the second intermission bit

- Severity: `Low` (reviewer scale Observation)
- Label: INFERENCE
- Evidence: `m_canfd_bsp.sv:1201-1207,1551-1556`; REQ-FUNC-018
- Owner: unknown
- Assessment: the overload request is evaluated at the sample point of the first intermission bit (w_frame_step & interm_count==0), so the flag starts one bit later, at the second intermission bit. REQ-FUNC-018 says the IP 'may start' the overload at the first expected intermission bit, so this is allowed by the wording; other nodes see dominant in intermission bit 2 and treat it as an overload condition as required.
- Verdict: none
- Fix: none.
- Why: wording is permissive.
- VN: Overload do LLC bắt đầu ở bit intermission thứ hai vì quyết định tại điểm lấy mẫu bit đầu, HDS cho phép (may).

### F-18 Non-ISO FD: nominal timing may start on the stuff bit before the CRC delimiter

- Severity: `Low` (reviewer scale Observation)
- Label: INFERENCE
- Evidence: `m_canfd_bsp.sv:784` (`o_rate_nom_candidate = state==CRC_DEL`), `m_canfd_bsp.sv:651-656`, `m_canfd_btl.sv:414-416`
- Owner: RTL
- Assessment: for non-ISO FD with BRS the stuffer stays active in CRC_DEL, so when the CRC sequence ends with five equal bits the stuff bit is sampled in state CRC_DEL and the BTL returns to nominal timing at that stuff bit instead of the delimiter. ISO FD has no such bit. Non-ISO timing is source-limited (HDS 10.6.6), so no verdict possible without REF-002.
- Verdict: waive
- Fix: qualify the candidate with a valid (non-stuff) bit, `w_rx_bit_valid`, if REF-002 confirms the delimiter rule.
- Why: the switch then happens on the real delimiter sample.
- VN: Với non-ISO FD có BRS, bit stuff trước CRC delimiter có thể kích hoạt quay về tốc độ nominal sớm một bit; chưa kết luận do thiếu REF-002.

### F-19 Arbitration loss with DAR is reported as cancelled, not failed

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `m_canfd_bsp.sv:1888-1894`; `m_canfd_txh.sv:1516-1529,1503`; REQ-FUNC-016
- Owner: specification
- Assessment: REQ-FUNC-016 says a transmission that loses arbitration or is disturbed by an error shall not be repeated and shall be reported as failed. The RTL sets the buffer's cancel-finished bit (and cancel interrupt) for an arbitration loss and the fail bit (`reg_fail_set`) only for the error case. The wording of the requirement and the TXH result codes differ; the RTL behaviour is the usual controller behaviour (cancellation finished).
- Verdict: waive
- Fix: align the REQ wording with the TXH result codes (loss = cancelled, error = failed).
- Why: avoids a false verification failure.
- VN: Khi DAR bật và mất arbitration RTL báo cancel còn lỗi mới báo fail; câu chữ REQ-FUNC-016 cần chỉnh theo kết quả này.

### F-20 The assertions of the group (SVA-007, 015, 021, 026, 027, 028) do not exist

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: `spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md` (feature table row "Assertions (SVA)": "Not implemented"); HDS traceability for REQ-ERR-002, 007, 008 and REQ-PWR-004, 007, 008
- Owner: verification
- Assessment: six properties named in the traceability of this group are not written; the properties describe the safety-relevant behaviour (bus-off pin recessive, o_can_tx recessive in sleep, wake request hold, clock-stop ack conditions) and their absence leaves only directed system tests as evidence.
- Verdict: fix
- Fix: write the assertions (the HDS text of each SVA row is precise) and bind them to `m_canfd_top`.
- Why: continuous checking in every system test.
- VN: Sáu assertion SVA của nhóm này chưa được viết nên các tính chất an toàn chỉ được kiểm bằng test định hướng.

### F-21 No directed testbench carries TEST-040, TEST-050, TEST-064 and TEST-061; TEC/REC are not modelled

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: DV spec rows for "Error detection ... fault confinement" ("TEC / REC not modelled in the reference node"); `verification/tests` has no file with those IDs; `tb_sys_boff.sv` uses the default bo_cnt only; HDS DEC-121 (a receiver-only CRC error cannot be injected)
- Owner: verification
- Assessment: the table-driven test of every rule 1-12 and exceptions 1 and 2, the dom_lim boundary test, the CC/FD CRC-error timing test and the random PN-model comparison are specified but not built; PB-11, PB-14, PB-15, PB-16 and F-28 would be caught by them. Audit correction: a Classical CAN CRC-error case exists at `verification/tests/unit/tb_bsp_iso_rx.sv:6` (`rx_crc`) and `tb_sys_delerr.sv:19` checks one `dom_lim` point; the missing parts are the FD CRC timing, the LEC/DLEC check of a CRC error, the table-driven counter rules and the `dom_lim` boundary points.
- Verdict: fix
- Fix: build a receiver-side error injector (force `i_sample_val` of one node) and implement TEST-040/050/064 against a reference model of the counters.
- Why: closes the evidence gap for REQ-ERR-001/006/007/008 and REQ-PN-003.
- VN: Các test TEST-040/050/064/061 chưa có testbench và reference node không mô hình hóa TEC/REC nên nhiều lỗi nhỏ không bị bắt.

### F-22 cfg_fix timing differs from the wording of REQ-ERR-003 and REQ-ERR-005

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `m_canfd_eml.sv:337-340` (cfg_fix only at a bus-off restart); `m_canfd_btl.sv:326-330` (cfg_fix only while INIT)
- Owner: specification
- Assessment: a bo_cnt below 128 is flagged only when a bus-off restart happens, not when it is programmed; the BTL flag is shown only while INIT is set. REQ-ERR-003 says the IP shall "clamp ... and set cfd_sts.cfg_fix" and REQ-ERR-005 "until software corrects"; HDS DEC-112 describes the actual behaviour.
- Verdict: fix
- Fix: align the requirement text with DEC-112 or set cfg_fix whenever bo_cnt<128 (combinational compare in the CAN domain) and hold it with the tuple flag (see PB-20).
- Why: the status shows the correction when software reads it.
- VN: Cờ cfg_fix chỉ hiện tại lúc restart bus-off (bo_cnt) hoặc khi INIT còn set (timing) nên không khớp câu chữ REQ-ERR-003/005.

### F-23 INIT on bus-off and on clock stop is conditional on enable bits

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `m_canfd_safe.sv:226-229`; `csr/m_vlsit_csr_canfd.sv:2635-2636` (both enables reset to 1)
- Owner: specification
- Assessment: REQ-ERR-003 and REQ-PWR-001 say "the IP shall set INIT"; the RTL does it only if cfd_ctrl.init_bo_en / init_stp_en are 1. With init_bo_en=0 the recovery needs software to set and clear INIT; with init_stp_en=0 no clock-stop acknowledge is given unless software sets INIT. The requirement text does not mention the enables.
- Verdict: fix
- Fix: add the enables to the requirement text.
- Why: removes the ambiguity for integrators.
- VN: INIT khi bus-off và khi clock stop phụ thuộc bit enable init_bo_en/init_stp_en mà câu REQ không nhắc tới.

### F-24 The bus-activity wake-up is not disabled by partial networking

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `m_canfd_wake.sv:76-85`, `m_canfd_pwr.sv:128`; HDS 10.15.5 ("when wake_bus is set and the partial networking is not used"); REQ-PN-002
- Owner: specification
- Assessment: nothing in the RTL gates o_wake_bus_event with ~pn_on; a node with wake_bus=1 and pn_on=1 wakes on any dominant level, which defeats partial networking. REQ-PN-002 is also worded without the wake_bus enable.
- Verdict: fix
- Fix: either gate with `~pn_on` in `m_canfd_pwr` or state the enable and the exclusion as a software rule.
- Why: gating `o_wake_bus_event` with `~pn_on` restores the exclusion of HDS 10.15.5, so a partial-networking node wakes only on a matching wake-up frame and not on any dominant level.
- VN: Wake bằng mức dominant không bị tắt khi bật partial networking nên làm mất ý nghĩa bộ lọc, spec 10.15.5 nói chỉ khi PN không dùng.

### F-25 trcv_on and trcv_auto have the same effect

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `m_canfd_pwr.sv:146-149`, `241-242`, `253`
- Owner: specification
- Assessment: both bits enter o_trcv_en and the restart delay only as `trcv_on | trcv_auto`; the HDS table 10.15.2 speaks of "after software set trcv_on or with automatic control" but does not define a different action. The register therefore has two fields with one function.
- Verdict: none
- Fix: none
- Why: documentation only
- VN: Hai bit trcv_on và trcv_auto cho cùng một kết quả trong RTL nên spec cần định nghĩa khác biệt hoặc bỏ bớt một bit.

### F-26 Clock-stop acknowledge conditions differ from REQ-PWR-008

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `m_canfd_pwr.sv:298-300` (ack = request & INIT & no frame); `m_canfd_top.sv:2371,2375-2378`; REQ-PWR-008 text
- Owner: RTL
- Assessment: the requirement lists "no Tx request pending" in the CAN stop condition and "pn_on = 0" for o_clkc_stop_ack; the RTL does not test w_tx_busy in the acknowledge (only in the INIT request) and uses pn_active = sleep & pn_on, so a node with pn_on=1 in NORMAL acknowledges the CAN clock. The BUS drain term does include Tx handler idle.
- Verdict: fix
- Fix: add `~w_tx_busy` to reg_clk_stop_ack/clkc and use the pn_on configuration level (i_pn_on) in reg_clkc_stop_ack.
- Why: matches the text and SVA-028.
- VN: Điều kiện ack clock-stop thiếu "không có Tx request" và dùng pn_active thay cho pn_on so với REQ-PWR-008.

### F-27 Remote frames are not excluded from the wake-up frame filter

- Severity: `Low` (reviewer scale Observation)
- Label: INFERENCE
- Evidence: `m_canfd_pn.sv:244-245`, `129-135`; HDS 10.15.6; REQ-PN-003 (ISO 11898-6 not available)
- Owner: specification
- Assessment: a remote frame (RTR=1) with a matching identifier and no data mask wakes the node; the filter treats the data length as 0. A wake-up frame in ISO 11898-6 is, to the reviewer's knowledge, a data frame, but the source is not in the repository and the HDS is silent.
- Verdict: waive
- Fix: none until the source is read
- Why: cannot be settled without ISO 11898-6.
- VN: Remote frame có thể khớp bộ lọc wake-up, chưa rõ ISO 11898-6 có cho phép hay không.

### F-28 dom_stk is raised at the dom_lim-th dominant sample, not above it

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `m_canfd_bsp.sv:1802-1805`; REQ-ERR-008 ("exceeds"); HDS 10.8.6; TEST-050 ("only above the limit")
- Owner: RTL
- Assessment: reg_dom_count holds the count before the current sample, `count + 1 >= limit` fires at the limit-th sample; the requirement and the test expect the (limit+1)-th. For the minimum 16 a legal frame (up to 14 consecutive dominant bits) is still safe.
- Verdict: fix
- Fix: use `reg_dom_count >= w_dom_limit` (the counter saturates at 255, which still allows the limit 255).
- Why: the event then needs limit+1 consecutive dominant samples.
- VN: Cờ dom_stk lên ở mẫu dominant thứ dom_lim thay vì mẫu thứ dom_lim+1.

### F-29 Non-ISO FD uses the ISO FD CRC-error timing

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `m_canfd_bsp.sv:1159-1160`, `951-954`; HDS 10.8.2 and REQ-FUNC-011 (non-ISO is "source-limited")
- Owner: specification
- Assessment: a non-ISO FD frame with a CRC error also goes through CRC_WAIT (3-bit delay) because the test is on reg_frame_fd only; the HDS defines the CC and ISO FD cases and leaves non-ISO open.
- Verdict: waive
- Fix: none until REF-002 is reviewed
- Why: needs the Bosch non-ISO source.
- VN: Frame non-ISO FD cũng dùng thời điểm error flag 3 bit như ISO FD trong khi spec chưa định nghĩa trường hợp này.

### F-30 After the 128th recovery occurrence the node needs one more 11-recessive integration

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `m_canfd_bsp.sv:1231-1234`, `1004-1013`; HDS 10.8.3 rule 12 ("reset value 129 adds one occurrence"); tb_sys_boff ("128 or 129 times")
- Owner: specification
- Assessment: when recovery finishes TEC=0 and the BSP leaves BUS_OFF into INTEG, where it needs another 11 recessive samples; with bo_cnt=128 the node returns after 129 occurrences and with the reset 129 after 130. The text "adds one occurrence" does not state that the integration is an additional occurrence.
- Verdict: none
- Fix: none
- Why: ISO says the node "may" leave after 128, so the extra integration is allowed.
- VN: Sau khi đếm đủ recovery, node còn cần thêm một lần 11 bit recessive ở INTEG nên tổng số lần là bo_cnt+1.

### F-31 While the clock-stop request is held any write to cfd_ctrl forces INIT=1

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `m_canfd_wprot.sv:230-235`
- Owner: specification
- Assessment: REQ-PWR-001 says register writes to INIT have no effect until the request is withdrawn; the RTL ORs INIT=1 into every cfd_ctrl write, so a write of other fields (sleep_req, command bits) with INIT=0 sets INIT, even before the hardware load.
- Verdict: none
- Fix: none
- Why: consistent with the intent that the node must reach INIT, but the effect is more than "no effect".
- VN: Khi request clock-stop đang giữ, mọi lần ghi cfd_ctrl đều ép INIT=1 chứ không chỉ bỏ qua bit INIT.

### F-32 Frame-engine error counting in sleep is documented but not tested

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: HDS 10.15.6 "no test checks this"; PB-21
- Owner: verification
- Assessment: the HDS itself records that the silent state counts errors; the count of +49 per error was not known to the specification.
- Verdict: fix
- Fix: add the test of PB-21 to TEST-060.
- Why: closes the documented gap.
- VN: Spec đã ghi nhận việc đếm lỗi khi sleep nhưng không có test nào kiểm tra.

### F-33 The 11 recessive bits after the wake-up come from listening, not from a counter

- Severity: `Low` (reviewer scale Observation)
- Label: INFERENCE
- Evidence: `m_canfd_pwr.sv:189-191`; HDS 10.15.7; `m_canfd_bsp.sv:1004-1013`
- Owner: specification
- Assessment: RESTART exits on `i_bus_idle` (BSP state IDLE) because INIT is not set by the sleep (DEC-138); the integration counter of INTEG is used only when software sets INIT. A node that has kept decoding is synchronized so the result is equivalent, but the text "11 consecutive recessive bits" is not an explicit counter.
- Verdict: none
- Fix: none
- Why: documentation clarification.
- VN: 11 bit recessive sau wake-up được bảo đảm bởi việc node tiếp tục nghe bus chứ không phải bộ đếm riêng.

### F-34 Rx filter-walk and store clocks exceed `words x (2+W)`

- Severity: `High` (reviewer scale Major)
- Label: INFERENCE
- Evidence: `rtl/m_canfd_rxh.sv:678-752,860-1015`; `rtl/m_canfd_mram.sv:302-482`; HDS 10.11.3, REQ-MSG-014, TEST-043
- Owner: specification
- Assessment: Per word the Rx handler needs ISSUE (request registered), the arbiter grant, W+1 clocks of the RAM, and the registered acknowledge, i.e. 4+W clocks, plus 1 clock per filter element and 1 for the store check. REQ-MSG-014 says "shall not exceed words x (2+W)". With W=3 the HDS table gives 740 clocks, the RTL needs about 1160. The HDS text of 10.11.3 itself calls the figures informative and "no minimum frequency", but TEST-043 plans to compare the measured count with the formula, so the test would fail.
- Verdict: fix
- Fix: Decide whether to change REQ-MSG-014/10.11.3 to `words x (4+W)` (+ one clock per element) or remove the ISSUE state and the arbiter grant clock from the Rx path (request combinational from state as in `m_canfd_txh`).
- Why: The requirement and the RTL then describe the same cost.
- VN: Mỗi từ Rx tốn khoảng 4+W clock chứ không phải 2+W nên REQ-MSG-014/TEST-043 sẽ không đạt trừ khi sửa spec hoặc RTL.

### F-35 Soft-reset drain, Rx-handler idle and `ovr` of HDS 10.10 are not implemented

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: HDS 10.10 steps 1-3 (spec lines 1989-1991, 1999); `rtl/m_canfd_top.sv:1175-1176,1244,1839`; `rtl/m_canfd_rst.sv:136-139`; `rtl/m_canfd_rxh.sv:598-618`
- Owner: RTL
- Assessment: The HDS says that while `srst_busy` is high the Rx handler drains and discards completed frames and sets `ovr`, "Rx storage is blocked", and that the reset FSM waits for `m_canfd_rxh.o_idle_bus` (combined into `i_rx_fifo_empty_bus`). In the RTL `i_rx_fifo_empty_bus` is the CDC FIFO empty flag only, `w_rxh_idle_bus` is used only for the clock-stop quiet flag (`top:3404`), `i_tx_hsk_idle_bus` is the Tx handler idle only, the Rx handler gets no busy input, stores arriving frames normally during DRAIN (they are then lost by the reset without `ovr`) and sees only the one-clock pulse. The empty flag implies idle in practice because the FIFO entry is freed last, so the idle wait is hidden, but the discard rule, the `ovr` flag and the blocked storage are missing; PB-24 is a consequence.
- Verdict: fix
- Fix: Give `m_canfd_rxh` the `srst_busy` input; while busy take frames with `ovr` pulse and no storage; connect `w_rxh_idle_bus` into the empty condition; latch the pulse (PB-24).
- Why: Behaviour then equals HDS 10.10 and removes the race.
- VN: Spec nói Rx handler phải xả bỏ frame và set ovr trong lúc soft reset đang bận, nhưng RTL không có đường busy này và không đưa idle của rxh vào FSM reset.

### F-36 Soft reset does not clear the Rx buffer new-data flags

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: HDS 10.10, 10.11.7 ("clears ... the new-data flags"); `rtl/m_canfd_rxh.sv:473-479,601-617`; `rtl/csr/m_vlsit_csr_canfd.sv:4521-4531` (only the register reset clears `newd`)
- Owner: RTL
- Assessment: The reset branch of the Rx handler resets indexes, fill and peak only; the new-data bits live in the CSR and have no soft-reset input; generation memories are not reset either (harmless).
- Verdict: fix
- Fix: Add a hardware clear of `cfd_rxb_nd0/nd1.newd` on the soft-reset pulse (or document in HDS that flags are kept).
- Why: Software then starts from clean flags.
- VN: Soft reset không xóa các cờ new-data của Rx buffer dù spec 10.10/10.11.7 nói có xóa.

### F-37 REQ-MSG-009 describes the data request differently from 10.12.7 and REQ-MSG-019

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: HDS REQ-MSG-009 ("when it is the next valid candidate") vs 10.12.7 step 1 and REQ-MSG-019 ("requested and not confirmed"); `rtl/m_canfd_txh.sv:595-611`; `cfd_txb_dreq` is a level status bit (HDS:3495), no interrupt event
- Owner: specification
- Assessment: The RTL raises `dreq[n]` for every requested, cached, unconfirmed TRTX buffer (10.12.7) and exposes it as a status level; REQ-MSG-009 and `PARA_CANFD_TRTX_EN` ("data-request event") suggest a single event for the next candidate.
- Verdict: fix
- Fix: Make REQ-MSG-009 and the parameter text say "data-request bit" per buffer.
- Why: Requirement and implementation then agree.
- VN: REQ-MSG-009 nói "event cho candidate kế tiếp" nhưng RTL (và 10.12.7) cho bit dreq theo từng buffer ở dạng mức.

### F-38 No elaboration-time parameter check; invalid `TXH_PIPE_STAGES` silently disables Tx

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: `rtl/` has no `$error`/`$fatal` (searched); HDS REQ-PARAM-002, TEST-030; `rtl/m_canfd_txh.sv:734-737`
- Owner: RTL
- Assessment: REQ-PARAM-002 requires illegal combinations (for example TXBUF_MAX outside 1..32, TS_W not 16/32) to stop elaboration with `$error` in a generate-if; none exists in the files of this group (and none was found in the whole `rtl/` tree). For `PARA_CANFD_TXH_PIPE_STAGES` > 2 the generate branch `gen_pipe_invalid` ties the candidate to 0, so the IP builds but never transmits; `RXFIFO_NUM`, `RXF_MAX`, `RXBUF_MAX`, `TXE_MAX`, `MRAM_AW`, `DATA_MAX` are not range-checked either.
- Verdict: fix
- Fix: Add generate-if `$error` checks in `m_canfd_top` for every range in HDS section 8 and for `TXH_PIPE_STAGES` in 0..2.
- Why: Illegal builds fail at elaboration instead of misbehaving.
- VN: Không có kiểm tra tham số lúc elaboration ($error) nào trong RTL, nên tham số sai như TXH_PIPE_STAGES > 2 làm IP không bao giờ gửi frame mà không báo.

### F-39 The Tx range check rejects an element when the whole configured section does not fit

- Severity: `Medium` (reviewer scale Minor)
- Label: INFERENCE
- Evidence: `rtl/m_canfd_txh.sv:627-631,1157-1158`; HDS 10.12.2 step 2, REQ-MSG-001
- Owner: specification
- Assessment: HDS says the handler "checks the complete configured element span". The RTL rejects a request when `start + (ded+fifo)*words > 2^AW` (the whole section) even if the element itself is inside the RAM (also when `ded+fifo > TXBUF_MAX`). The Rx path and the event element check only the element. Software that configures more buffers than the RAM holds but uses only low ones gets `cdn` and `ram_flt`.
- Verdict: waive
- Fix: Clarify in HDS 10.12.2 that the whole Tx section must fit (or remove `w_cfg_span_valid` from the element check).
- Why: The behaviour is stricter and safe; the text should say so.
- VN: RTL từ chối cả khi chỉ section Tx cấu hình vượt RAM dù element nằm trong RAM; cần làm rõ trong HDS.

### F-40 Unused payload bytes in the last fetched word of a Tx element are not cleared

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `rtl/m_canfd_txh.sv:1190,1359`; HDS section 9 bundle table, REQ-MSG-021 ("All unused payload bytes and words are zero")
- Owner: RTL
- Assessment: Whole words are stored; for a DLC that is not a multiple of 4 (1..3, 5..7) the bytes after the last data byte keep the content of the RAM word. The frame engine sends only the DLC bytes, so the bus is not affected, but the E2E signature and TEST-069 expectations ("zero-fill") see non-zero bytes.
- Verdict: fix
- Fix: Mask the last word with `(32'hFFFF_FFFF >> (8*(4 - bytes_mod_4)))` when storing it.
- Why: The bundle then has zero in every unused byte.
- VN: Các byte thừa trong từ payload cuối của frame Tx không được xóa về 0 như REQ-MSG-021 yêu cầu (bus không bị ảnh hưởng).

### F-41 FIFO 1 state and index widths are not removed or sized by the parameters

- Severity: `Medium` (reviewer scale Minor)
- Label: INFERENCE
- Evidence: `rtl/m_canfd_rxh.sv:259-273,492-498,572-577,787-817`; HDS section 8 (`PARA_CANFD_RXFIFO_NUM` "FIFO 1 logic and registers are removed when 1", `PARA_CANFD_RXF_MAX` "width of the FIFO indexes")
- Owner: RTL
- Assessment: With `RXFIFO_NUM=1` the FIFO 1 registers and a `RXF_MAX`-deep generation array stay in the design (only the outputs are forced to 0; whether synthesis can prove them constant is not shown); index and fill registers are fixed 6/7 bits irrespective of `RXF_MAX`. A filter action for FIFO 1 in a one-FIFO build drops the frame without any lost flag (`rxh:799-811`).
- Verdict: waive
- Fix: Guard the FIFO 1 branches and registers with a generate on `RXFIFO_NUM`, size indexes with `$clog2(RXF_MAX)`; or document that FIFO 1 actions are dropped.
- Why: Area and behaviour then follow the parameters.
- VN: Khi RXFIFO_NUM=1 trạng thái FIFO 1 vẫn còn trong thiết kế và độ rộng chỉ số không theo RXF_MAX; frame gửi tới FIFO 1 bị bỏ không báo.

### F-42 A frame held in SEND cannot be cancelled while the BSP does not accept it

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `rtl/m_canfd_txh.sv:1372-1387`; `rtl/m_canfd_bsp.sv:553-568`; HDS 10.12.9, 10.12.10
- Owner: specification
- Assessment: The record is offered as soon as it is fetched. In INIT, bus-off or while the bus is busy the BSP does not take it; any cancel is "late" (it is only recorded, the request stays and the frame is sent after the condition with event type 10, or never in bus-off), although no attempt has started. Other buffers also cannot be cancelled until the held frame ends (their cancel is handled in IDLE only). This follows the HDS text but is stricter than the cancel semantics software usually expects.
- Verdict: none
- Fix: none (document in the driver guide, or let the handler withdraw an unaccepted record).
- Why: n/a
- VN: Frame đã nạp vào SEND mà BSP chưa nhận (INIT, bus-off, bus bận) thì chỉ ghi nhận hủy muộn chứ không hủy được; đúng theo spec nhưng cần ghi vào tài liệu driver.

### F-43 Verification evidence for the MSG requirements is largely missing

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: HDS 15.x (SVA acceptance "planned; not measured" at `spec/...HDS.md:3764-3770`); no file in `verification/tests`, `verification/env` or `verification/docs` carries the IDs TEST-014/015/016/017/018/019/030/033/042/043/044/046/069/070; DV_SPEC rows `tb_sys_fifo` (SYS-C-15), `tb_sys_flt` (SYS-C-14, "dedicated Rx buffers, FIFO overflow not checked"), `tb_sys_rv` (TEST-125 case E), `tb_rxh_nd_pair`, `tb_txh_pipeline`/`tb_txh_functions`
- Owner: verification
- Assessment: The only executable evidence in the repo is system tests (FIFO fill/overwrite, filtering of N1, out-of-range elements, TXH pipeline compare). The TEST rows for the filter lists, Tx priority, cancellation, retry limits, Tx event, trigger transmit, the arbiter rotation (TEST-070), the budgets (TEST-043, TEST-046) and the bundle (TEST-069) have no testcase, and SVA-003/005/017/018/019 are not in the tree. Also, HDS REQ-MSG-007 and REQ-MSG-018 list "None" as HDS module and tests. Found bugs PB-23..PB-30 are in areas that no listed test reaches (simultaneous events, W1C race, stale cancel).
- Verdict: fix
- Fix: Write the TEST rows as testbenches with the reference models of `verification/models`, add the SVA files, and map REQ-MSG-007/018 to TEST-017/045/046.
- Why: The listed requirements then have measurable evidence.
- VN: Các TEST/SVA cho nhóm MSG hầu như chưa có file; chỉ có test hệ thống một phần và REQ-MSG-007/018 chưa gắn module/test.

### F-44 The result-to-next-frame budget of 10.12.5 does not include the Tx event writes

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `rtl/m_canfd_txh.sv:1433-1459,1547-1592`; HDS 10.12.5 (formula `n_buf + words x (2+W) + 12`), REQ-MSG-016
- Owner: specification
- Assessment: After a successful frame with EFC set the handler writes three event words (about 3 x (3+W) clocks) before it returns to IDLE and scans for the next frame; the HDS budget omits them. With W=3 and 18 words the formula gives 134 clocks, the RTL needs about 108 + 18 = 126 plus the pipeline stages, close to the limit; with W>=4 the budget is exceeded, SVA-019 conditional on "budget holds" is not meaningful for EFC frames.
- Verdict: fix
- Fix: Add the event words (or only the non-overlapped ones) to the formula, or scan during the event writes.
- Why: Formula and RTL then agree.
- VN: Công thức ngân sách thời gian trong 10.12.5 không tính ba lần ghi Tx event xảy ra trước khi quét frame kế tiếp.

### F-45 A Message RAM error in the middle of a store leaves a dedicated Rx buffer partly overwritten

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `rtl/m_canfd_rxh.sv:869-877,897-904,920-927,943-950`; HDS 10.11.6 (dedicated buffer "preserve old contents")
- Owner: specification
- Assessment: Range faults are caught before the first write, but an uncorrectable ECC error or watchdog timeout on a later word cannot undo the words already written: for a FIFO the slot is simply not committed, for a dedicated buffer the old (maybe unread) message is partly replaced while its new-data flag stays set, so software reads a torn element. The HDS table covers this case only as "existing watchdog reaction".
- Verdict: waive
- Fix: Document the case, or write the header word 0 first with an invalid marker for buffers.
- Why: Software then knows the content is not trustworthy after a safety fault.
- VN: Lỗi RAM giữa chừng khi ghi buffer Rx chuyên dụng làm buffer bị ghi dở trong khi cờ new-data cũ vẫn còn.

### F-46 Filter list counts are not clamped to the documented limits

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: `rtl/csr/m_vlsit_csr_canfd.sv:4040`; `spec/regs_canfd.json` (sf_num limit 0..128); `rtl/m_canfd_rxh.sv:647-659`; REQ-MSG-003 (up to 128 and 64)
- Owner: RTL
- Assessment: `sf_num` is 8 bits (max 255) and `ef_num` 7 bits (max 127); values above 128 and 64 are accepted unchanged. Besides the hang of PB-26, `ef_num` 65..127 simply walks more elements than the documented limit.
- Verdict: fix
- Fix: Clamp both values with `cfg_fix`, as done for the timing fields (HDS section 9 closing paragraph).
- Why: Out-of-range values then have a defined effect.
- VN: sf_num/ef_num không bị chặn theo giới hạn 128/64 đã ghi trong tài liệu.

### F-47 No elaboration-time rejection of illegal parameter combinations (REQ-PARAM-002 not implemented)

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: grep of rtl/*.sv finds no $error, $fatal, $warning or $info; slang runs in work/illegal/summary.json: 34 of 39 illegal values elaborate with 0 errors and 0 warnings; 5 fail by accident (TXBUF_MAX=0, PN_NUM=0, RXHOLD_DEPTH=0 and 1, RXBUF_MAX=65); HDS section 8 (line 1112, "Illegal combinations") lists the cases that must stop with $error in a generate-if of the top.
- Owner: RTL
- Assessment: the requirement and the test TEST-030 ("illegal ones stop with an error") cannot pass. The existing lint and elaboration scripts (21 configurations) only prove that legal points build.
- Verdict: fix
- Fix: add in m_canfd_top a generate block `if (cond) begin : gen_err_&lt;name> $error("PARA_CANFD_X ..."); end` for each case of the HDS paragraph; add the cases the HDS does not list but the RTL needs (RXHOLD_DEPTH power of two and at least 2; TXH_PIPE_STAGES 0 to 2; DMA_HS 0 or 1; every option 0 or 1; SAF_LEVEL 0 to 2; TS_W 16 or 32; TXBUF_MAX 1 to 32; PN_NUM 1 to 8; MRAM_AW 8 to 14; TT_L2_EN and TT_EXTSYNC_EN only with TT_EN; TS_EXT_EN only with TS_EN). Keep the checks outside the R-027 simulation-only exclusion so that synthesis tools also see them.
- Why: an $error in a generate-if is evaluated at elaboration in every tool, names the parameter and costs no hardware.
- VN: RTL chưa có kiểm tra nào bằng $error nên REQ-PARAM-002 và TEST-030 không thể đạt; cần thêm các generate-if theo đoạn "Illegal combinations" của HDS.

### F-48 TDC_EN, DMA_EN and TT_EN do not remove their logic (REQ-PARAM-001)

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: top.sv:1414 (u_tdc always instantiated), 1434 (w_tdc_ena_eff not gated), 2627 (TDC_EN only a flag); top.sv:2127-2158 and 2620 (u_dma without DMA_EN); top.sv:2269 and tt.sv:376, 529, 752 (u_tt always built, TT_EN gates a few signals); SYN.md:140-181 (u_tt 1018 flops hierarchically, u_tdc 594 flops, u_dma 126 flops; flattened runs may remove some of it).
- Owner: RTL
- Assessment: the requirement says each option 0 removes its logic and leaves no state. Eight other options meet it. The three above leave flops in CFG-MIN; SYN.md reports a 58 percent reduction for CFG-MIN, so the saving is partial, and the unremoved TT trigger FIFO of the CDC was "not checked" (SYN.md:176). TEST-030's "disabled features leave no state" would fail for these.
- Verdict: fix
- Fix: instantiate m_canfd_tdc, m_canfd_dma and m_canfd_tt (and the TT trigger FIFO of m_canfd_cdc) inside generate-if on their parameters and tie outputs low in the else branch (TDC: o_tdc_* constants; TT: marks and interrupts 0). Gate w_tdc_ena_eff with TDC_EN & FD_EN. Alternatively change the HDS to state that these three are only removed by a flattening synthesis, and record the flop counts.
- Why: a generate removes the state in every flow and does not rely on constant propagation across hierarchy; the alternative makes the requirement match what is built.
- VN: TDC, DMA và TT vẫn được build khi option bằng 0, giữ lại hàng trăm flop; cần bọc bằng generate-if hoặc sửa HDS cho đúng thực tế.

### F-49 SELRANGE warnings are benign dead branches of the generated CSR

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: m_vlsit_csr_canfd.sv:6788-7116, warnings at 6872-7076; guards `(PARA_CFD_PNF_*_COUNT > k) && (&lt;= MAX_COUNT)` around w_cfd_pnf_*_value[k]; 7 groups times indexes 4..7 = 28; 7 times indexes 1..7 = 49 at count 1; logs/lint/summary.json (waived runs: 28 SELRANGE + 1 UNUSEDSIGNAL, slang 0).
- Owner: RTL
- Assessment: constant-false guards (COUNT is a parameter) so the out-of-range select is never executed; the read falls to the default 0 and the write loops are bounded by COUNT. Not a functional error. The generator emits the index in the guarded term, a cosmetic artifact of APB-CSR-Generator v3.5. Not a risk for the PN_NUM extremes tested (1 and 8), where slang has 0 errors.
- Verdict: waive
- Fix: keep the lint waiver file entry for SELRANGE in m_vlsit_csr_canfd.sv (lines 6872-7076) with the reason above; invalidation condition: any change of the guard structure on regeneration (re-run lint after each regeneration). Optionally ask the generator to emit `if (COUNT > k)` as a generate-if. Audit correction: `lint/vlsit_canfd_waiver.vlt` has no SELRANGE entry, so the entry has to be added; the lint matrix runs PN_NUM 4 and 1 only (there is no PN_NUM=8 run).
- Why: the waiver is exact (file, rule, constant guard) and hides no real index.
- VN: Các cảnh báo SELRANGE là nhánh chết dưới điều kiện hằng số sai trong code sinh tự động, an toàn để waive.

### F-50 PARA_CANFD_TXH_PIPE_STAGES is missing from the HDS parameter table and has no range check

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: m_canfd_txh.sv:679, 687, 703, 730 (generate with `<= 2`); HDS section 8 table has 46 parameters and no TXH_PIPE_STAGES; slang accepts PARA_CANFD_TXH_PIPE_STAGES=3 with 0 errors; lint/lint_20261205/configs.txt builds full_pipe1 and full_pipe2.
- Owner: specification
- Assessment: a public parameter with three legal values is undocumented; the value 3 is accepted although the generate branches only know 0 to 2 (INFERENCE: it builds a variant that is not described anywhere).
- Verdict: fix
- Fix: add a row to HDS section 8 (range 0 to 2, default, meaning, unit) and add the $error of F-47 for values above 2.
- Why: the parameter table is the integrator's contract.
- VN: Tham số PARA_CANFD_TXH_PIPE_STAGES có trong RTL nhưng thiếu trong bảng tham số HDS và không bị kiểm tra range.

### F-51 Several outputs are combinational functions of flops, not register outputs

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: m_canfd_irq.sv:124-125 (o_irq_0/1 = line_en & AND-OR of raw, enable and select flops; HDS port table line 953 says "Register output"); m_canfd_pwr.sv:143-149 (o_can_tx, o_can_tx_b, o_trcv_en); m_canfd_mram.sv:219-223 (o_mram_req, o_mram_be decoded from the 2-bit state); m_canfd_safe.sv:224 (o_saf_err); SDC lines 15 and 20 give output delays of half a period "for register outputs".
- Owner: RTL
- Assessment: no input pin reaches an output through logic, so REQ-RTL-002's second half holds. The first half does not hold literally. The practical risks are a glitch on a pin that the SoC may treat as a level (interrupt, o_trcv_en) and an output path longer than a flop-to-pin path inside the 5 ns budget; both are small because the cones are shallow and in one clock domain.
- Verdict: fix
- Fix: add one output flop stage for o_irq_0, o_irq_1 (one BUS clock more latency, update the HDS interrupt timing), a flop for o_trcv_en and for o_mram_req/be (use a one-hot state or a duplicate flop), and a registered o_can_tx/o_can_tx_b mux stage if the bit time budget allows (the transmit point already is registered, so the mux can be moved before the flop). Or relax REQ-RTL-002 and the port table to "driven only from flops of its clock domain, without input-to-output paths" and waive.
- Why: both ways make the requirement and the implementation agree; the flop option removes glitches, the wording option documents the actual and acceptable structure.
- VN: o_irq_0/1, o_trcv_en, o_can_tx, o_mram_req và o_saf_err là hàm tổ hợp của flop; không có đường từ input ra output nhưng chưa đúng chữ "register output".

### F-52 The RTL rule check fails on the current RTL (REQ-RTL-001)

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: logs/rule_check_rtl.md (this review): 266 ERROR rows, "Rules failed: ARI-05, CMT-05, COM-07, COM-11, COM-13, FIL-01, FIL-05, FIL-06, HIE-01, NAM-07, NAM-TBL, PAR-01, R-019, SEC-8.1"; examples m_canfd_bsp.sv:520 (COM-13), m_canfd_apbchk.sv:54 (NAM-TBL), m_canfd_pn.sv:125 and m_canfd_bsp.sv:705 (ARI-05), m_canfd_e2e_sig.sv:28 (COM-07); spec LINT.md Appendix A (FAIL, no disposition); lint/rtl_rule_report_all_20261110.md (no failed rule, older).
- Owner: RTL
- Assessment: nearly all rows are structure or style rules, and some existed before the rules were added; COM-07 on e2e_sig and clkmon is the loop variable case L-09 and ARI-05 is a remainder operator in synthesizable code, which are the two with possible hardware effect. The requirement exempts only the generated CSR. There is neither a fix nor a waiver record, so TEST-034 cannot pass.
- Verdict: fix
- Fix: merge the duplicated assignments in m_canfd_bsp.sv (COM-13) and the other rows, rename o_* state to reg_*, replace the two remainder operators by bounded equivalents, then re-run the rule check; record a waiver list for rows that stay (for example the generated .svh and the CSR).
- Why: closes the requirement with evidence; the waiver list makes the remaining exceptions explicit.
- VN: Rule check trên RTL hiện tại FAIL với 266 ERROR, chủ yếu COM-13 trong bsp; chưa có sửa hoặc waiver.

### F-53 CFG-MIN and the parameter extremes are not covered by simulation (REQ-VER-002)

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: SYN.md:315-316, 327-329, 333 ("min ... Not simulated: can_node exposes no FD_EN, RXBUF_MAX or buffer-size defines", fdlite and fdlite_d16 not simulated, saf2 with DCLS not simulated); this review ran only elaboration (slang) at the extremes (work/legal/summary.json).
- Owner: verification
- Assessment: the requirement is "verification shall cover CFG-FULL, CFG-MIN, CFG-TT, CFG-SAFE and the parameter extremes". Only elaboration and lint evidence exist for CFG-MIN; the combined effect of disabling FD, RXBUF, TXEVT, TS and DMA together has never run. Elaboration success also says nothing about the DMA/TDC/TT non-removal of F-48.
- Verdict: fix
- Fix: add the missing build defines to can_node (FD_EN, RXBUF_MAX, TXBUF_MAX, DATA_MAX, MRAM_AW) and run a smoke, a reset and a register test on min, fdlite and an extreme-size build; add the TEST-030 script that runs the slang illegal and legal sweeps of this review.
- Why: only a run of the reduced builds can show that the registers of removed features have no effect and that no logic of a removed block is still needed.
- VN: CFG-MIN và các build nhỏ chỉ được lint và elaborate, chưa mô phỏng; cần mở rộng can_node và chạy smoke test cho các cấu hình này.

### F-54 Seed recording for every random run could not be confirmed

- Severity: `Low` (reviewer scale Observation)
- Label: INFERENCE
- Evidence: tb_sys_rand_big.sv:261-274 (+SEED, printed in case_begin); m_vlsit_afifo_cell_sync.sv (initial block prints the AFIFO_MSYNC seed); the other tests of verification/tests/system were listed but not read.
- Owner: verification
- Assessment: two sources record their seed; the claim "every random run" needs a check of all random testbenches and of the regression log format.
- Verdict: none
- Fix: add a regression check that greps every log for a seed line.
- Why: cheap, and it turns the requirement into a checked property.
- VN: Chỉ xác nhận được hai nguồn ngẫu nhiên in seed; cần quét toàn bộ log regression để khẳng định mọi lần chạy đều ghi seed.

### F-55 REQ-PD-001 asks for clock groups; the SDC and HDS 17.1.3 deliberately use none

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: constraints/m_canfd_top.sdc:3-5 and 33-39 (no set_clock_groups; set_max_delay -datapath_only 10 ns and hold false paths); HDS 17.1.1 line 4008 and 17.1.3 line 4035 ("Clock groups are avoided on purpose"); REQ-PD-001 text "two clocks as separate asynchronous clock groups".
- Owner: specification
- Assessment: the implementation is consistent with the HDS design decision (an asynchronous clock group acts as a false path with priority over set_max_delay in common tools). The requirement text predates DEC-182 and contradicts it. The SDC also has an unconstrained hold analysis between the clocks by design.
- Verdict: fix
- Fix: reword REQ-PD-001 to "the SDC defines the two clocks and bounds every crossing by the exceptions EXC-001 to EXC-005 of HDS 17.1.3; if a tool needs clock groups the integrator replaces EXC-001 to EXC-003 by an equivalent bound".
- Why: the requirement then describes the design that is delivered and verified by TEST-035.
- VN: SDC và HDS cố ý không dùng clock group nên cần sửa lại câu chữ của REQ-PD-001 cho khớp.

### F-56 A write blocked by m_canfd_wprot is executed as a read and gets no PSLVERR

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: m_canfd_wprot.sv:194, 212, 227 (o_apb_pwrite = i_apb_pwrite & ~w_wr_blocked); csr.sv:2173-2175 (PSLVERR uses the filtered pwrite, so the partial-strobe check is skipped for a blocked write); HDS line 1319 ("Writes are ignored while INIT = 0 or CCE = 0") and DEC-140 ("no access gets PSLVERR").
- Owner: specification
- Assessment: matches the HDS decision. Software cannot see that a configuration write was refused except by reading back. REQ-IF-001 lists PSLVERR only for partial or unaligned writes, so there is no conflict.
- Verdict: none
- Fix: none; optional integrator note that a configuration write must be read back.
- Why: the behaviour is intended and documented.
- VN: Ghi bị wprot chặn được thực hiện như đọc và không có PSLVERR, đúng với HDS; chỉ cần lưu ý read-back.

### F-57 Earlier CDC/RDC/SDC findings are closed in the current RTL and SDC

- Severity: `Low` (reviewer scale Observation)
- Label: FACT
- Evidence: SDC lines 26-39 use ports and clocks only (CDC F-02, RDC F-02); top.sv:3037 (timestamp read through the status snapshot, CDC F-01); top.sv:2413 (u_canfd_sync_bit_safinj, CDC F-04); top.sv:3386-3396 (reg_tx_permit_can before the synchronizer, CDC F-05); rst.sv:51 (AND of the reset pins, RDC F-01 and F-03). CDC F-03 (run-time fields in the INIT-edge snapshot, cdc.sv:362-378) and F-06 (wake on the selected pair) were not re-checked. i_dma_ack_* has a CLK_BUS input delay and no synchronizer (ASM-018).
- Owner: unknown
- Assessment: the review of 2026-12-08 predates commit 2fed1f8 (2026-12-09, DEC-182); its High findings that belong to this group are fixed. Two Medium items were not re-derived here.
- Verdict: none
- Fix: none for this group; the CDC and RDC reports should be re-issued after the fixes.
- Why: a stale report that lists closed findings misleads a sign-off.
- VN: Các finding CDC/RDC ngày 12-08 về SDC, timestamp, i_saf_inj, tx_permit và reset AND đã được sửa trong RTL hiện tại; cần phát hành lại báo cáo.

### F-58 No elaboration-time check of illegal safety parameter combinations

- Severity: `High` (reviewer scale Major)
- Label: Spec/RTL mismatch
- Evidence: grep of `$error`, `$fatal` over rtl and rtl/csr returns none; slang builds with 0 errors for TRG_EN=1 without TT, DMA_EN=1 without DMA, SAF_LEVEL=3, AUTO_MASK=16384, AUTO_MASK=1 with RAM unbuilt, RAM_EN=2 (`evidence/slang_trg_no_tt.log`, `slang_dma_no_dma.log`, `slang_level3.log`, `slang_auto_big.log`, `slang_auto_ram_unbuilt.log`, `slang_ram_en2.log`). HDS line 1112 and REQ-SAFE-004 require an elaboration stop.
- Owner: RTL designer (top)
- Assessment: The requirement is not implemented. The effect is an IP that builds with a mechanism that has no producer (for example TRG without TT) and a feature flag that may read 1. The same gap applies to REQ-PARAM-002 for the other review groups.
- Verdict: fix
- Fix: Add a generate-if with `$error` in m_canfd_top for each illegal combination (TRG without TT, DMA without DMA, LEVEL > 2, AUTO_MASK bits above 13 or of a mechanism not built, option values other than 0 or 1), or amend the HDS to say the combinations are silently accepted.
- Why: A silent acceptance defeats REQ-SAFE-004 and TEST-062 cannot pass.
- VN: Cần thêm kiểm tra $error trong generate của top cho các tổ hợp tham số không hợp lệ hoặc sửa HDS cho khớp với hành vi hiện tại.

### F-59 Register parity covers only the CAN-bound configuration bundle

- Severity: `Medium` (reviewer scale Minor)
- Label: Spec/RTL mismatch
- Evidence: `m_canfd_regpar_map.svh` (20 masks, 306 bits) equals the `w_cfg_bus_vec` concatenation at `m_canfd_top.sv:2472` (checked bit by bit); BUS-only configuration registers are not covered. HDS DEC-164 records the scope.
- Owner: Spec owner
- Assessment: REQ-SAFE-003 says every configuration register carries a parity bit; the implementation covers the registers that the CAN domain uses. The HDS text knows this, the requirement text does not.
- Verdict: fix
- Fix: Change the wording of REQ-SAFE-003 to the 20 registers of the CAN bundle, or extend m_canfd_regpar to the BUS-only registers.
- Why: A requirement should say what is checked so that the test plan and the FMEDA agree with the RTL.
- VN: REQ-SAFE-003 nói mọi thanh ghi cấu hình có parity nhưng RTL chỉ bảo vệ 20 thanh ghi của cfg bundle CAN, cần sửa câu chữ hoặc mở rộng RTL.

### F-60 CSR does not gate enable and reaction bits of unbuilt mechanisms; m_canfd_safe always present

- Severity: `Medium` (reviewer scale Minor)
- Label: Spec/RTL mismatch
- Evidence: `m_vlsit_csr_canfd.sv` (generated, no build input for cfd_saf_ctrl and cfd_saf_rct bits); `m_canfd_top.sv:2440` (u_safe instantiated without a build condition); HDS lines 4140 and 4188.
- Owner: CSR owner and RTL designer
- Assessment: Functionally nil (flag_en = 0, no producer), but the registers read back as written and HDS 18.3.1(2) and (4) say they read as 0 and that the module does not exist. A driver that probes enable bits to find the silicon contents would get a wrong answer; cfd_feat0 is the right probe.
- Verdict: waive
- Fix: Update HDS 18.3.1 to state that the bits are plain rw and cfd_feat0/1 is the only probe, or add build gating to the CSR bits.
- Why: No behavioural effect; the correction is in the specification text.
- VN: Bit enable và reaction của cơ chế không build vẫn đọc ghi được nên cần sửa lại mô tả HDS hoặc gate bit đó trong CSR.

### F-61 Interrupt raw bits saf_unc and saf_cor are never set by hardware

- Severity: `Medium` (reviewer scale Minor)
- Label: Spec/RTL mismatch
- Evidence: `m_canfd_top.sv:2194` (bits 28:25 of i_event_local_bus tied to 4'd0, bit 29 = w_saf_irq_event_bus); HDS line 1004 lists corrected, uncorrectable and other flags.
- Owner: RTL designer
- Assessment: Every safety event is delivered as saf_oth; the two raw bits can only be set by IRQ injection. Software cannot tell from the interrupt cause that an uncorrectable RAM error occurred and must read cfd_saf_sts.
- Verdict: fix
- Fix: Connect the ECC corrected and uncorrectable events to bits 27 and 28, or amend HDS line 1004 and the register descriptions.
- Why: The interrupt table and the register descriptions currently promise a distinction that the RTL does not give.
- VN: Hai bit ngắt saf_unc và saf_cor không bao giờ được hardware set vì mọi sự kiện safety đều đi qua saf_oth.

### F-62 SM-06 mirrors only the error counters, not the bit timing

- Severity: `Medium` (reviewer scale Minor)
- Label: Spec/RTL mismatch
- Evidence: REQ-SAFE-007 text says bit-timing and error-counter mirror; `m_canfd_eml.sv:304-318` mirrors TEC/REC only and grep finds no mirror in `m_canfd_btl.sv`; HDS 18.3.6 says "for the error counters".
- Owner: Spec owner
- Assessment: Partial implementation of the requirement text; the HDS table is consistent with the RTL. Bit-timing faults are covered only by SM-15 when DUP is built.
- Verdict: fix
- Fix: Correct the REQ-SAFE-007 wording to "error-counter mirror", or add a bit-timing mirror.
- Why: The requirement and the FMEDA inputs shall name the same coverage.
- VN: REQ-SAFE-007 nhắc cả mirror bit timing nhưng RTL chỉ có mirror TEC/REC nên cần chỉnh lại câu chữ.

### F-63 Lock-step compare is not masked after INIT is cleared (DEC-168)

- Severity: `Low` (reviewer scale Observation)
- Label: Documented deviation
- Evidence: `m_canfd_dcls.sv:365-372`, `m_canfd_dcls.sv:675-677` (compare enable depends on reset release only); HDS DEC-168 records the deviation from REQ-SAFE-010 and 18.3.4(3).
- Owner: Spec owner
- Assessment: The reset alignment of both cores (shadow reset 2 clocks later, delayed inputs reset to 0) makes the compare safe after reset. After INIT clear the cores run the same inputs, so no false alarm is expected. The requirement text still says masked, which is now out of date.
- Verdict: waive
- Fix: Update REQ-SAFE-010 and 18.3.4(3) to the DEC-168 behaviour.
- Why: The decision is recorded and the behaviour follows from the shared reset sequence.
- VN: So sánh lock-step không bị mask sau khi INIT clear theo DEC-168 nên chỉ cần cập nhật lại text của REQ-SAFE-010.

### F-64 Status note of the README on REQ-SAFE-010 is stale

- Severity: `Low` (reviewer scale Observation)
- Label: Documentation
- Evidence: `m_canfd_top.sv:1657-1822` instantiates the duplicate core under LPARA_CANFD_SAF_BUILD[12]; lint configs saf2_dcls and saf2_dcls_held; `README.md` status lines 89 and 106 are dated 2026-11-11. The sentence that DUP_EN does not yet instantiate the core was not found in the current README.
- Owner: Documentation owner
- Assessment: REQ-SAFE-010 is implemented in the current RTL; an older status note or another copy of the README says otherwise.
- Verdict: fix
- Fix: Update the status wording where the older note remains.
- Why: A wrong status misleads the review and the safety manual.
- VN: README ghi chú cũ nói DUP chưa hiện thực nhưng RTL hiện tại đã có lõi shadow nên cần cập nhật tài liệu.

### F-65 init_bo_en and init_stp_en are unprotected and absent from the register description

- Severity: `Low` (reviewer scale Observation)
- Label: Spec/RTL mismatch
- Evidence: `m_vlsit_csr_canfd.sv:248-249`, `m_vlsit_csr_canfd.sv:2571-2575` (cfd_ctrl bits 19 and 20, reset 1); `m_canfd_wprot.sv` mask 0x0001DFFC does not include them; `spec/regs_canfd.json` has no entry; DEC-112 mentions them.
- Owner: CSR owner
- Assessment: These bits decide whether bus-off and a stop reaction set INIT; software can clear them at any time, which weakens the stop reaction without a lock. They are also missing from the workbook that the CSR generator uses.
- Verdict: fix
- Fix: Add both bits to regs_canfd.json and decide whether the wprot mask shall include them (in the lock window).
- Why: A register that changes a safety reaction should follow the protection rule of cfd_saf_rct.
- VN: Hai bit init_bo_en và init_stp_en của cfd_ctrl không được wprot bảo vệ và chưa có trong regs_canfd.json.

### F-66 No test selects the safety level presets

- Severity: `High` (reviewer scale Major)
- Label: Verification gap
- Evidence: `verification/env/system/can_node.sv:85-92` (SAF_MASK_N sets explicit options); grep finds no SAF_LEVEL in the verification environment; lint only elaborates saf1 and saf2. TEST-030 and TEST-062 cases for the preset and for the elaboration stop cannot pass today.
- Owner: Verification owner
- Assessment: PB-37 and the illegal-combination cases are not detectable by the current tests; the safety preset path is unverified.
- Verdict: fix
- Fix: Add system tests with SAF_LEVEL = 1 and 2 (forced ECC error, RAM no-ack, counter mismatch) and a compile-fail check for the illegal parameter set.
- Why: The presets are the intended entry point for integrators.
- VN: Chưa có test nào dùng SAF_LEVEL nên lỗi preset không bị phát hiện, cần thêm test cho level 1 và 2.

### F-67 Limits of the diagnostic checkers apbchk, clkmon crossing and HELD mode

- Severity: `Low` (reviewer scale Observation)
- Label: Design note
- Evidence: `m_canfd_apbchk.sv:49-64` (2-bit counters, compare at psel low), `m_canfd_clkmon.sv` (16 independent Gray bit synchronizers), `m_canfd_top.sv:1657-1822` HELD (bundle relies on m_canfd_sync_hsk hold of more than 2 CAN clocks).
- Owner: RTL designer
- Assessment: INFERENCE. apbchk defers the compare while psel stays high and four unseen errors wrap; the Gray crossing needs a BUS clock not slower than the CAN clock; HELD relies on the handshake hold time, which is monitored in simulation by HELD_WATCH. None is a defect for the stated configurations.
- Verdict: none
- Fix: Document the limits in the HDS integration notes.
- Why: They are assumptions the integrator must know.
- VN: Các giới hạn của apbchk, clkmon và chế độ HELD là giả định tích hợp nên chỉ cần ghi vào tài liệu.

### F-68 REQ-TT-018 (FD eligibility in TT windows) is not implemented

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Owner: RTL
- Evidence: `m_canfd_tt.sv:528-534` (only a permit), `m_canfd_bsp.sv:1383-1388`, `m_canfd_bsp.sv:1454-1461`; HDS REQ-TT-018 (line 252), 10.13.11, line 4363 (claims "RTL/lint now"); greps for strict, event-window and FD-eligibility terms in `rtl/` found nothing.
- Assessment: no output states the kind of the window, no latch of the window kind at SOF and no FD form error or Tx refusal exists, so a TT node can send and receive FD frames in strict windows. TEST-065, WF-072 and COV-013 have nothing to check.
- Verdict: fix
- Fix: export a window-kind signal from `m_canfd_tt` (event-driven or strict), latch it at the SOF sample and let BSP refuse FD Tx starts and flag FD frames that cross into a strict window as specified.
- Why: it gives the behaviour that REQ-TT-018 and TEST-065 define; or correct the HDS traceability if the designer drops the requirement.
- VN: REQ-TT-018 chưa có logic nào trong RTL dù traceability của HDS ghi là đã làm, cần cài đặt hoặc sửa spec.

### F-69 Several configuration errors of 10.13.4 are not detected

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Owner: RTL
- Evidence: HDS 10.13.4 (error list); `m_canfd_tt.sv:772-821`, `m_canfd_tt.sv:936-1035`.
- Assessment: checked in RTL: unsorted marks, EndOfList inside trig_num, trig_num 0 or too large, matrix not a power of two, rdlc &lt; 4 for a level-2 master, msg >= TXBUF_MAX, Tx_Ref without tm_en, runtime mark < cycle time. Not checked: a Tx_Merged not followed by a Tx_Single or Tx_Merged, an Rx trigger inside a Tx_Enable window, an Rx trigger close to a reference trigger, a trigger earlier than the end of the reference message; a level-1 `rdlc` = 0 is accepted. Also any EndOfList word within the first trig_num words is rejected, while the HDS says unused words after the Watch trigger are EndOfList. The Tx merged-chain error means a window can end without its last Single.
- Verdict: fix
- Fix: add the missing checks at cache load (one pass over the loaded words) with `cfe`, and align the EndOfList rule with the HDS.
- Why: the model comparison of TEST-051 expects `cfe` for each illegal list.
- VN: Nhiều lỗi cấu hình trong 10.13.4 như merged không theo sau bởi single hay Rx trigger nằm trong Tx window không được RTL phát hiện.

### F-70 Fatal reaction and error-level mapping are incomplete

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Owner: RTL
- Evidence: HDS 10.13.10 (lines 2335-2337) and 10.13.11; `m_canfd_tt.sv:1121-1127`, `m_canfd_tt.sv:1149`; `m_canfd_pwr.sv:120-185`; no bus-off input to `m_canfd_tt`.
- Assessment: S3 (`cfe`, `apw`, `wtr`) only latches `tt_fail`, which stops new Tx; the node does not enter bus monitoring, does not set INIT and still acknowledges frames. `gte` does not raise level 1, a CAN bus-off is not an S3 source, and the level never decreases until INIT. The HDS says S3 "enters bus monitoring and INIT".
- Verdict: fix
- Fix: add the bus-off input, `gte` to the level 1 sources, and a hook that sets the monitor request and INIT on `tt_fail`; or relax the HDS text to what the RTL does.
- Why: the behaviour then agrees with REQ-TT-011.
- VN: Khi S3 xảy ra RTL chỉ chặn Tx chứ không vào bus monitoring hay INIT, và gte hoặc bus-off không được ánh xạ vào error level như HDS mô tả.

### F-71 `ecs` cannot load a new NumCfg

- Severity: `High` (reviewer scale Major)
- Label: INFERENCE
- Owner: RTL
- Evidence: `m_canfd_wprot.sv:138-141`, `m_canfd_cdc.sv:362-378`, `m_canfd_tt.sv:739-743`; `spec/csr/debug.json` numcfg description.
- Assessment: the CSR description says NumCfg changes only with `ecs` after the configuration, but `cfd_tt_turn` is protected by INIT and CCE and the CAN-domain copy is refreshed only at INIT edges; ECS therefore re-applies the value that was loaded at INIT exit. The same holds for the run-time fields tmark and tm_src (DEC-142). The external clock synchronisation of the time master cannot adjust NTU at run time.
- Verdict: fix
- Fix: either exclude `cfd_tt_turn` numcfg from the INIT-edge snapshot (transfer it by handshake with the ECS command) and allow its write outside INIT, or correct the CSR text and REQ-TT-013 to the INIT-only behaviour.
- Why: the register description, protection and CDC then agree.
- VN: NumCfg chỉ được cập nhật ở cạnh INIT và bị write-protect nên lệnh ecs không thể nạp giá trị mới như mô tả của CSR.

### F-72 A merged window does not arbitrate by priority

- Severity: `High` (reviewer scale Major)
- Label: INFERENCE
- Owner: RTL
- Evidence: HDS 10.13.3 (merged arbitrating row); `m_canfd_txh.sv:1045-1057`, `m_canfd_txh.sv:918-922`, `m_canfd_tt.sv:962-987`.
- Assessment: each trigger pushes one descriptor and TXH serves the buffer of the descriptor in list order; a buffer that has no request gets a `ttb_miss` bit although another buffer of the same merged window is served. The HDS says the highest priority pending message of the merged window is sent. tb_sys_ttw checks the arbitration only between two nodes and the order of two buffers.
- Verdict: fix
- Fix: in a merged window, let TXH select the highest-priority pending buffer among the buffers of the window and set a miss only when none is pending.
- Why: it follows 10.13.3 and removes the false miss.
- VN: Trong merged window TXH phục vụ buffer theo thứ tự list thay vì chọn buffer ưu tiên cao nhất và có thể báo miss giả.

### F-73 `iwt` timing and the "message seen" rule

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Owner: RTL
- Evidence: HDS 10.13.6; `m_canfd_tt.sv:1002-1004`.
- Assessment: the RTL raises `iwt` at the first Watch trigger entry in state OUT. The HDS says the Watch trigger is ignored until some message has been seen and `iwt` fires at the maximum cycle time; there is no "message seen" tracking in the RTL. A node that starts on a busy bus raises `iwt` at its Watch mark although traffic is present.
- Verdict: fix
- Fix: track any valid frame since INIT and raise `iwt` only at the maximum cycle time; or update the HDS.
- Why: the start-up behaviour then agrees with the text.
- VN: iwt được báo ngay tại Watch trigger đầu tiên, khác với spec nói bỏ qua Watch trigger cho đến khi thấy một message và iwt tại cycle time lớn nhất.

### F-74 tt_mode 1 behaves like an active TT mode

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Owner: RTL
- Evidence: `m_canfd_tt.sv:376`, `m_canfd_tt.sv:1149`, `spec/csr/debug.json:7862`; HDS 10.15.6 (sleep refusal for mode 2/3).
- Assessment: the CSR defines tt_mode 1 as "TT configuration", but every `tt_mode != 0` test treats it as running: it loads the cache, runs the schedule and lets masters send references, and sleep is refused for 1 as well as for 2 and 3. The HDS 10.15.6 says only modes 2 and 3 refuse sleep.
- Verdict: fix
- Fix: treat tt_mode 1 as configuration only (no schedule, no references, sleep allowed) or define it in the HDS as active.
- Why: the two documents and the RTL then agree.
- VN: tt_mode 1 là chế độ cấu hình theo CSR nhưng RTL vẫn nạp cache, chạy schedule và chặn sleep như mode 2 và 3.

### F-75 Meaning of `ssm`, `sbc` and `csm`

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Owner: RTL
- Evidence: HDS 10.13.10 (event table: ssm start of matrix cycle, sbc start of basic cycle, csm change of synchronisation mode); `m_canfd_tt.sv:883` and `m_canfd_tt.sv:889` (receive), `m_canfd_tt.sv:1061` and `m_canfd_tt.sv:1076` (own reference).
- Assessment: `ssm` is raised at every received reference (each basic cycle), `sbc` only for the node's own reference, and `csm` at each reference after the first although the mode did not change. A slave never raises `sbc` and no node raises `ssm` at the start of the matrix cycle only.
- Verdict: fix
- Fix: raise `sbc` at every reference (own or received), `ssm` when the received or sent count is 0, and `csm` when the sync state changes.
- Why: the events then carry the documented meaning.
- VN: Các event ssm, sbc và csm được phát sinh ở thời điểm khác với định nghĩa của 10.13.10 nên phần mềm không phân biệt được start of matrix cycle và change of mode.

### F-76 Reference message layout has no named constants

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Owner: RTL
- Evidence: REQ-TT-017; `m_canfd_tt.sv:433-436`, `m_canfd_tt.sv:499-510`, `m_canfd_tt.sv:829`, `m_canfd_tt.sv:869`, `m_canfd_tt.sv:882`.
- Assessment: the byte positions (gap bit 7, count [5:0], Disc bit 0, micro fraction [7:5], mark in bytes 2/3, offsets 128/136/144 of the frame vector) are literal bit slices in the sender and in the receiver; the requirement asks for the layout as named localparams. Sender and receiver agree today.
- Verdict: fix
- Fix: define localparams for the offsets and use them in both places.
- Why: one definition keeps sender and receiver in step.
- VN: Bố cục byte của reference message là các lát bit viết trực tiếp ở cả bên gửi và bên nhận, REQ-TT-017 yêu cầu đặt tên bằng localparam.

### F-77 NTU ratio limit of level 1 cannot be generated and is not checked

- Severity: `Medium` (reviewer scale Minor)
- Label: INFERENCE
- Owner: specification
- Evidence: `m_canfd_tt.sv:367-375`, `m_canfd_tt.sv:751-765`; `spec/csr/debug.json` numcfg description (level 1: NumCfg >= 4 x Denom, level 2: >= 8 x Denom).
- Assessment: one microtick per clock limits the NTU to 8 clocks, i.e. NumCfg/Denom >= 8, so the level-1 range 4 to 8 is not achievable; no check on the ratio or on Denom = 0 raises `cfe` (the generator just stays silent); a level-2 drift result below 8*Denom is not rejected.
- Verdict: fix
- Fix: change the limit in the CSR text to 8 for both levels, or generate two microticks per clock, and add a ratio and zero check at load.
- Why: the documented range matches what the hardware can generate.
- VN: Giới hạn NumCfg >= 4*Denom của level 1 không đạt được vì bộ tạo chỉ có một microtick mỗi clock và RTL không kiểm tra tỉ lệ hay Denom bằng 0.

### F-78 No elaboration check of illegal parameter combinations (REQ-PARAM-002)

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Owner: RTL
- Evidence: HDS REQ-PARAM-002 (line 285) and the illegal-combination list (line 1112); grep of `$error`/`$fatal` in `rtl/` returns nothing.
- Assessment: the HDS requires `$error` in a generate-if of the top for PARA_CANFD_TT_L2_EN = 1 with PARA_CANFD_TT_EN = 0, EXTSYNC without L2, TRIG_NUM outside 1 to 64 with TT and the other combinations; `m_canfd_top` has none. With L2 = 1 and TT_EN = 0 the L2 outputs are built and driven by an idle block. This affects every group, not only TT.
- Verdict: fix
- Fix: add the generate-if `$error` checks of the list to `m_canfd_top.sv`.
- Why: it makes the illegal builds fail at elaboration as the requirement says.
- VN: RTL không có bất kỳ $error nào để từ chối tổ hợp tham số không hợp lệ như REQ-PARAM-002 yêu cầu, ảnh hưởng cả các nhóm khác.

### F-79 Tx_Enable window must cover the BUS-domain fetch latency

- Severity: `Low` (reviewer scale Observation)
- Label: INFERENCE
- Owner: specification
- Evidence: `m_canfd_cdc.sv:454-565`, `m_canfd_txh.sv:1170-1313`, `m_canfd_bsp.sv:578-581`.
- Assessment: the descriptor crosses to the BUS domain, TXH fetches the frame from the RAM and BSP must see its SOF before the window closes. A `tew` smaller than this latency in NTU makes every trigger a miss without any configuration error. The HDS does not state a minimum for `tew`.
- Verdict: waive
- Fix: none
- Why: a documented minimum `tew` in the programming guide is enough.
- VN: Nếu tew nhỏ hơn độ trễ fetch của miền BUS thì mọi trigger đều miss mà không có lỗi cấu hình, nên cần ghi giá trị tối thiểu vào hướng dẫn lập trình.

### F-80 Rx-miss "seen" window is one basic cycle, not one matrix cycle

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Owner: specification
- Evidence: HDS 10.13.3 (Rx trigger); `m_canfd_tt.sv:875` and `m_canfd_tt.sv:1060` (`reg_rx_seen <= '0` at each reference).
- Assessment: the seen flags restart at every reference message; an Rx trigger with a cycle code that is active every fourth cycle is checked against messages of the current basic cycle only, as the cycle code already selects the cycle, so the effect is small; the HDS wording "since the last matrix cycle" differs from the code.
- Verdict: waive
- Fix: none
- Why: the behaviour is the practical one; align the HDS wording with the code.
- VN: Cờ đã nhận Rx được xoá ở mỗi reference thay vì mỗi matrix cycle như HDS viết, tác động nhỏ vì cycle code đã chọn chu kỳ.

### F-81 Verification evidence for the TT requirements is thin

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Owner: verification
- Evidence: HDS test table (lines 3676-3682, 3713-3721, 3741-3751); `verification/tests/system/tb_sys_tt*.sv`, `verification/tests/unit/tb_tt_extsync.sv`, `tb_tt_cmd_done.sv`, `verification/models/can_tt_model.py`.
- Assessment: TEST-065, 072 to 081 are marked "verification backlog" in the HDS; for TEST-051 to TEST-057 no testbench that cites the ID was found (grep of `verification/`). Existing evidence is the system tests tb_sys_tt/ttw/ttr/ttg/ttn/ttm/ttb (level 1, master cycle codes all 0, master list without a Watch trigger) and a unit test of the ECS/SGT done pulses. Nothing exercises level 2 phase correction, cycle codes in a master, the miss re-set of PB-45, the stale reference of PB-46 or the FD windows; the defects PB-42 to PB-47 sit in these untested areas.
- Verdict: fix
- Fix: add directed tests for the Confirm items of PB-42 to PB-47 and PB-50 to PB-52, and a level-2 system test with a master and a slave.
- Why: the defects above would be found by these tests.
- VN: Các test cho TT còn thiếu hoặc nằm trong backlog nên các lỗi ở level 2, cycle code của master và FD window chưa có bằng chứng kiểm chứng.

### F-82 Waived lint is not clean with the current Verilator

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `lint/vlsit_canfd_waiver.vlt`, `csr/m_vlsit_csr_canfd.sv:6872-7076`, `m_canfd_top.sv:360`, logs under `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\*_waived_verilator.txt`
- Owner: RTL
- Assessment: With the waiver file the 21 configurations leave 29 warnings (50 for `pn1_rxbuf0`), while `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md` section 1 claims 0. All SELRANGE warnings come from the generated CSR read multiplexer, where entries 4 to 7 of the PN filter registers are indexed inside a branch whose guard is constant false for the default PN count; this is benign. The single UNUSEDSIGNAL (`w_cfg_can[117]`) is an unused bit of the configuration bundle. Left as is, a lint sign-off with Verilator 5.055 or newer fails, and a real new SELRANGE would hide among the 28.
- Verdict: waive
- Fix: Add SELRANGE (file `m_vlsit_csr_canfd.sv`) and the UNUSEDSIGNAL of `w_cfg_can[117]` to `lint/vlsit_canfd_waiver.vlt` with the reason "dead branch under a constant-false parameter guard" and invalidation condition "the generator changes or PARA_CFD_PNF_*_COUNT can exceed the array size"; the better long-term fix is to clamp the index in the CSR generator (`w_cfd_pnf_id_value[(i < N) ? i : 0]`).
- Why: the waiver records the reason and the condition under which it stops being valid, and the clamp removes the warning without changing behaviour.
- VN: với Verilator 5.055 còn 29 cảnh báo sau waiver (SELRANGE lành tính ở CSR sinh tự động); nên bổ sung waiver hoặc sửa generator.

### F-83 RTL rule check fails with 266 errors and no waiver

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\rule_check_rtl.md`, `m_canfd_bsp.sv:636-1500`
- Owner: RTL
- Assessment: The VLSIT rule check of the current RTL returns FAIL: 266 ERROR rows (180 of rule COM-13, 130 of them in `m_canfd_bsp.sv`), 216 warnings, no waiver. COM-13 is the rule that finds a signal assigned by two independent statements in one process; in a state machine this can hide an unwanted priority and several potential bugs reported by the group reviews are of this kind. The other 86 errors are style and structure rules (names, comments, localparam position, nesting depth, remainder operator in synthesizable code) already present on 2026-12-05.
- Verdict: fix
- Fix: Merge the repeated assignments of COM-13 places into one if / else-if chain or case with the priority written explicitly, starting with `m_canfd_bsp.sv`; approve a waiver list for style rules the designer decides to keep; replace the two `%` operators at `m_canfd_bsp.sv:705` and `m_canfd_pn.sv:125` by a bounded counter.
- Why: an explicit priority chain leaves one assignment per path, so a simulation mismatch between the last-write-wins behaviour and the intended behaviour cannot occur; the waiver list makes the remaining rows reviewable.
- VN: rule check FAIL với 266 lỗi (180 COM-13, 130 ở m_canfd_bsp.sv) và chưa có waiver; cần gộp phép gán hoặc phê duyệt waiver.

### F-84 Lint, rule-check, CDC and RDC evidence is older than the RTL

- Severity: `High` (reviewer scale Major)
- Label: FACT
- Evidence: git commit 2fed1f8 (2026-12-09), `lint/lint_20261205/`, `review/cdc_2026-12-08/vlsit_cdc_2026-12-08.md`, `review/rdc_2026-12-08/vlsit_rdc_2026-12-08.md`
- Owner: verification
- Assessment: The lint evidence of 2026-12-05 predates the RTL commits of 2026-12-06 and 2026-12-09, and the CDC and RDC reports of 2026-12-08 predate commit 2fed1f8 (CDC/RDC fixes). None of them proves anything about the current RTL. This review re-ran lint, slang elaboration, the rule check and the dead-register check on the current RTL (results in RI-112 and RI-113), but CDC and RDC (a Spyglass, Questa or VC CDC run) were not re-run and cannot be re-run here.
- Verdict: fix
- Fix: Re-run the CDC and RDC tools on commit 2fed1f8 or later, with `constraints/m_canfd_top.sdc`, and store the reports and the tool version beside the RTL commit hash.
- Why: evidence dated after the RTL change is the only evidence that covers it.
- VN: bằng chứng lint, CDC, RDC cũ hơn commit 2fed1f8; cần chạy lại CDC/RDC trên RTL hiện tại.

### F-85 No timing or gate-level synthesis evidence

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `constraints/m_canfd_top.sdc`, `spec/VLSIT_CAN_FD_CONTROLLER_SYN.md`
- Owner: SDC/timing
- Assessment: The SDC is a reference with informative values and SYN.md is a generic synthesis without a cell library or STA. The timing risk of the deep Tx handler path is estimated by logic depth only. No claim about frequency or mapped area can be checked from the repository.
- Verdict: none
- Fix: none for the RTL; run synthesis and STA with the target library when the library is chosen and keep the reports with the RTL hash.
- Why: a mapped result is the only evidence of the timing and area claims.
- VN: chưa có STA hay tổng hợp với thư viện; số liệu timing và diện tích chỉ là ước lượng.

### F-86 Reset value of cfd_tt_mtx.rdlc is outside its legal range (found by the audit of the review)

- Severity: `Medium` (reviewer scale Minor)
- Label: FACT
- Evidence: `rtl/csr/m_vlsit_csr_canfd.sv:5443`, `m_canfd_tt.sv:503`, `m_canfd_tt.sv:773-777`
- Owner: RTL
- Assessment: The register field `rdlc` (reference message data length code, legal values 1 to 8 for level 1 and 4 to 8 for level 2) resets to 0 (`m_vlsit_csr_canfd.sv:5443`). `m_canfd_tt.sv:503` copies `i_ref_dlc` into the reference frame without a clamp, and the configuration check at `m_canfd_tt.sv:773-777` tests the DLC only for level 2 (`PARA_CANFD_TT_L2_EN`). A level-1 time master that software never configured therefore sends a reference message of DLC 0 without the cycle-count byte, and no `cfe` is raised. This is the reset-value side of the level-1 `rdlc = 0` gap in the configuration-error finding of group G; it was missed by the group review and reported by the second reviewer of the audit sample (false negative).
- Verdict: fix
- Fix: Reset `rdlc` to a legal value (for example 4'h4 for level 2 and 4'h1 for level 1) or extend the check at `m_canfd_tt.sv:773-777` to `i_ref_dlc &lt; 1` (and `> 8`) for every level and raise `cfe`.
- Why: a node that is never given `rdlc` then either sends a well-formed reference message or refuses to start the schedule with a visible configuration error.
- VN: reset của rdlc là 0 nằm ngoài khoảng hợp lệ; time master level 1 chưa cấu hình sẽ gửi reference message DLC 0 mà không báo cfe.

## 5. Actions

| Action | Owner | Blocks sign-off |
|---|---|---|
| Soft resynchronization that corrects SEG1/SEG2 skips the prescaler tick (PB-01): let the tick processing run on non-restart soft syncs: compute the edge action as separate variables (new len1 / len2 / `reg_synced`) and execute the `w_tick` body, the ` | RTL | Yes |
| Rx timestamp is not captured for a frame received after a lost arbitration (PB-03): at `w_arb_loss` (and in the `w_tx_join` path) load `reg_rx_timestamp <= i_tx_timestamp_can`, or drive the TS module's Rx capture with `w_rx_sof_start / w_tx_start / w_tx_ | RTL | Yes |
| Stale reg_err_del_count shortens an overload delimiter (PB-04, PB-05): clear the counter whenever a flag state completes: in the `3'b01?` arm of the second casez (bsp:1691-1693) add `reg_err_del_count <= 4'd0;` (also safe for the error-flag  | RTL | Yes |
| SOF in the first idle bit ignored after a 2-bit dominant ACK phase (ISO FD) (PB-06): use the same short threshold as w_tx_start for the IDLE SOF and for w_rx_sof_pre, e.g. `reg_idle_count >= 4'(LPARA_INTERM_BITS)`, or make the dominant ACK-delimiter posit | RTL | Yes |
| Receiver CRC error is never captured in LEC/DLEC and raises no protocol-error in (PB-11): in the capture block add the CRC start as a first-error source, for example `if (w_err_first // w_del_form_err // (w_crc_flag_start && !reg_err_seen))` with `reg_err_code | RTL | Yes |
| Counter mirror (SM-06) lacks the restricted-operation hold and raises a false sa (PB-12, PB-39): add `else if (i_cfd_ctrl_rest) begin reg_tec_mirror <= reg_tec_mirror; reg_rec_mirror <= reg_rec_mirror; end` before the `else` in p_ff_safety_mirror (same order as the m | RTL | Yes |
| Tx event FIFO `fill` not updated when a software acknowledge coincides with an e (PB-23): Replace the two branches with one update: `if (w_event_pop_valid // w_event_push) reg_txe_fill <= reg_txe_fill + 6'(w_event_push) - (w_event_pop_valid ? w_event_pop_count | RTL | Yes |
| Rx soft-reset pulse is lost when a frame becomes valid in the pulse clock (PB-24, PB-33, F-35, F-36): In the `4'b1???` branch always perform the index/fill/peak reset and, independently, set `reg_rx_frame_pop` when `w_rx_frame_take` is true; or add a `reg_srst_pend` regis | RTL | Yes |
| Overwrite mode: generation number is written after the data, so a torn read can  (PB-25): For a store into a full overwrite FIFO use a seqlock: first write word 1 with `generation+1` (odd = "in update"), then the data words, time stamp and word 0, finally word | RTL | Yes |
| DMA requests can still rise when PARA_CANFD_DMA_EN is 0 (PB-34, PB-48, F-04, F-15, F-41, F-48): wrap u_dma in `if (PARA_CANFD_DMA_EN == 32'd1) begin : gen_dma ... end else begin : gen_no_dma assign {o_dma_req_txe, o_dma_req_tx, o_dma_req_rx1, o_dma_req_rx0} = 4'b0;  | RTL | Yes |
| Illegal parameter values elaborate silently into an undefined design (PB-35, F-05, F-38, F-47, F-50, F-58, F-78): see F-47 (a generate-if block with one $error per illegal case of the HDS 8 paragraph, plus RXHOLD_DEPTH power of two and at least 2, TXH_PIPE_STAGES at most 2, DMA_HS 0  | RTL | Yes |
| SAF_LEVEL presets do not enable the RAM ECC, memory watchdog and counter mirror  (PB-37): Pass `LPARA_CANFD_SAF_BUILD[0]`, `[1]` and `[5]` (as 32-bit values) to PARA_CANFD_SAF_RAM_EN, PARA_CANFD_SAF_WDT_EN of u_mram and PARA_CANFD_SAF_CNT_EN of u_eml, as the o | RTL | Yes |
| Phase half-step loses its carry for error -1 (PB-42): build the step in 16 bits: `w_offset_step = {w_offset_err[15], w_offset_err[15:1]} + 16'(w_offset_err[0]);` | RTL | Yes |
| Master cycle count runs one ahead of the slaves (PB-43): build byte0 from the count of the cycle that the frame starts (next count, wrapping at `i_matrix_cycles_last`), capture it at `o_tt_ref_frame_valid_can` and load `reg_cyc | RTL | Yes |
| The master wipes the global-time preset at every own reference (PB-44): reset the offset only when `reg_global_phase_valid` is 0 (first own reference); keep the offset otherwise, and clear `reg_disc_nxt` only when the Disc value sent equals t | RTL | Yes |
| Held CDC miss data is re-applied to the CSR (PB-45): mask the CDC masks with the valid level: `w_set_ttb = i_miss_valid_bus ? i_ttb_miss_set_bus : '0` (same for ttr0/ttr1) and use it in both wdata and we. | RTL | Yes |
| An accepted reference frame can stay pending in BSP and leave late (PB-46): add a TT-owner expiry in BSP: `reg_tx_buf_valid & reg_tx_owner_tt & ~reg_tx_role & (state != IDLE & state != INTEG)` releases the buffer and returns a cancel result to TT | RTL | Yes |
| A master's Watch trigger fires `wtr` inside a gap (PB-47): qualify the Watch cases: ignore `LPARA_TRIG_WATCH` while `reg_gap_active`, and ignore `LPARA_TRIG_WATCH_GAP` for a node that is the current master. | RTL | Yes |
| No RTL-versus-model compare test and no assertions for the bit timing requiremen (F-01, F-20, F-21, F-32, F-43, F-53, F-66, F-81): write `tb_btl_cmp.sv` that drives the RTL and the model with the same random edge pattern, brp 1..4, SJW 1..4, nominal and data phase, and compares `sample`, `tx_point`,  | verification | Yes |
| Crossing structure audit incomplete and SVA-006 not found (F-08, F-84, F-85): add SVA-006 as a bound assertion on `reg_cfg_can`; run a CDC tool on the 306-bit bundle and the handshake crossings. | verification | Yes |
| PARA_CANFD_RTR_EN=0 does not block remote-frame transmission (F-11): decide the behaviour in the HDS (suggested: send as a data frame with length from DLC, or report the buffer as failed); implement it by gating reg_tx_rtr / w_tx_header0[2 | RTL | Yes |
| Non-ISO FD CRC start value is the ISO value (F-12): add an input `i_niso` to m_canfd_crc selecting init 0 for CRC17/21 when the frame is non-ISO (and decide from REF-002 whether stuff bits belong to the non-ISO CRC), or st | RTL | Yes |
| Rx filter-walk and store clocks exceed `words x (2+W)` (F-34): Decide whether to change REQ-MSG-014/10.11.3 to `words x (4+W)` (+ one clock per element) or remove the ISSUE state and the arbiter grant clock from the Rx path (request  | specification | Yes |
| The RTL rule check fails on the current RTL (REQ-RTL-001) (F-52, F-83): merge the duplicated assignments in m_canfd_bsp.sv (COM-13) and the other rows, rename o_* state to reg_*, replace the two remainder operators by bounded equivalents, the | RTL | Yes |
| REQ-TT-018 (FD eligibility in TT windows) is not implemented (F-68): export a window-kind signal from `m_canfd_tt` (event-driven or strict), latch it at the SOF sample and let BSP refuse FD Tx starts and flag FD frames that cross into a st | RTL | Yes |
| Several configuration errors of 10.13.4 are not detected (F-69): add the missing checks at cache load (one pass over the loaded words) with `cfe`, and align the EndOfList rule with the HDS. | RTL | Yes |
| Fatal reaction and error-level mapping are incomplete (F-70): add the bus-off input, `gte` to the level 1 sources, and a hook that sets the monitor request and INIT on `tt_fail`; or relax the HDS text to what the RTL does. | RTL | Yes |
| `ecs` cannot load a new NumCfg (F-71): either exclude `cfd_tt_turn` numcfg from the INIT-edge snapshot (transfer it by handshake with the ECS command) and allow its write outside INIT, or correct the CSR text  | RTL | Yes |
| A merged window does not arbitrate by priority (F-72): in a merged window, let TXH select the highest-priority pending buffer among the buffers of the window and set a miss only when none is pending. | RTL | Yes |
| Decide, fix or waive every Medium and Low finding and potential bug of the register (86 rows: PB-02, PB-07, PB-08, PB-09, PB-10, PB-13, PB-14, PB-15, PB-16, PB-17, PB-18, PB-19, ...) | RTL / specification / verification | No |
| Re-run CDC, RDC, lint and the rule check after the fixes, on the new commit, and store the tool versions | verification | Yes |

Hành động: sửa các mục Critical/High trước khi sign-off (cột `Blocks sign-off`), quyết định từng dòng Medium/Low trong register, rồi chạy lại CDC, RDC, lint và rule check trên commit mới.

## 6. Limits

- No simulation, formal run or directed test was executed (R-024: tests only after approval of a plan). The potential bugs labelled `INFERENCE` and the `not verified` matrix rows need the directed tests named in their `Confirm` fields; a test plan for approval is proposed in the reply to the requester.
- No CDC or RDC tool (Spyglass, Questa, VC) is available on this machine; the CDC/RDC reports of 2026-12-08 are older than RTL commit 2fed1f8 and were read, not re-run.
- No STA and no library synthesis exist; area and timing statements are structural proxies (R-008).
- ISO 11898-1:2024 itself and the non-ISO Bosch CAN FD specification (REF-002) were not available to the reviewers; protocol clauses are quoted only as the HDS cites them, and the non-ISO behaviour could not be assessed. `research/iso_11898_1_2024_technical_extract.md` was cited by the brief but is absent in the folder.
- `vlsit_crosscheck.py` selects the CSR module as the top when the CSR instance is not recognised and compares `32'dN` against `N` as unequal; the cross-check was therefore run on `m_canfd_top` only and the 46 reported default mismatches were treated as normalisation artefacts. Fixing the script is outside this review.
- Dates of git-checkout files carry no information, so the artefact scanner `STALE` marks were replaced by git commit dates (section 1.2).
- The scorecard of the skill (`vlsit_scorecard.py`, 18 weighted areas) was not produced: the final report of R-026 is this dated file; the gate of section 1.5 is the sign-off criterion.
- The `flip:` configurations of the dead-register check and the parameter extremes beyond the 21 lint configurations were not elaborated.
- Repetitive generated structure (CSR register rows, PN filter arrays) was analysed on one instance and the rest were assumed identical (R-029).

Giới hạn: chưa chạy mô phỏng/formal; chưa có CDC/RDC tool, STA hay synthesis với thư viện; ISO 11898-1:2024 và REF-002 không có sẵn nên hành vi non-ISO chưa đánh giá được; các potential bug INFERENCE cần test định hướng đã được đề xuất.


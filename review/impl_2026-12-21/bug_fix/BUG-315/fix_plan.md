# Fix plan - BUG-315

Review ID F-70, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_gte_lvl` (TT_EN=1, L2=1, seed 1) FAIL, run ID `BUG-315_before_v54` (checker: "gte is an S1 source: error level 0, expected 1"; 5.020 run `BUG-315_before_1` superseded); structural `check_b3_structural.py s3_reaction` FAIL, run ID `BUG-315_before_2` (no bus-off input, no S3 INIT/monitor request output, `w_tt_fail_can` reaches only the status snapshot `m_canfd_top.sv:1286`). |
| Root cause | `m_canfd_tt.sv:1121-1127` level map has txu (S1) and txo (S2) only; `gte` (`:729`, `:852`) is not a source. S3 sets only `reg_tt_fail` (blocks new TT Tx); no output asks for INIT or monitoring, `m_canfd_tt` has no bus-off input, and neither `m_canfd_pwr.sv:120-185` nor the INIT-set path uses `w_tt_fail_can`. |
| Requirement clauses | HDS 10.13.10 / REQ-TT-011: (1) S1 = txu, gte - gte broken; (2) S2 = txo - covered; (3) S3 = cfe, apw, wtr, CAN bus-off - bus-off missing; (4) S3 sets tt_fail, raises tt_err - covered; (5) S3 switches off the bus output, enters bus monitoring, sets INIT - missing; (6) no automatic recovery, restart after new configuration - covered (INIT clears); (7) counts evaluated per matrix cycle, changes raise cel - the level never decreases (D-315-2). |
| Similar-bug sweep | `similar` `reg_err_level <=|reg_tt_fail <= 1` (similar.txt): every S3 site also sets `reg_tt_fail` except `iwt` (:1004: level 3 without tt_fail - "restartable" in the HDS table, see BUG-317); `m_canfd_safe.sv:226` `o_init_set_bus` is the existing hardware INIT-set path (target of the S3 request). |
| Change | m_canfd_tt (B3): ```systemverilog input  wire  i_bus_off_can,    // CAN-domain bus-off state of m_canfd_eml output logic o_tt_s3_can,      // S3 latched: request INIT (level) if (i_bus_off_can && w_tt_run) begin reg_tt_fail <= 1'b1; reg_err_level <= 2'(LPARA_TT_SEVERE); end casez ({reg_tt_fail, reg_irq_event[LPARA_EVT_TXO], reg_irq_event[LPARA_EVT_TXU] | reg_irq_event[LPARA_EVT_GTE]}) ...   // gte is S1 assign o_tt_s3_can = reg_tt_fail; ``` Top (B4 file): `i_bus_off_can` from the EML bus-off state; `o_tt_s3_can` crosses to CLK-BUS (level synchroniser) and is ORed into the hardware INIT set (`w_init_set_bus` path); for D-315-1 C also forces the transmit output recessive at once in CLK-CAN. |
| Touched signals | `reg_err_level`, `reg_tt_fail` (25 sites), new ports; top `w_tt_fail_can`, INIT set, transmit silence (xref.txt). |
| Side effects | A hardware INIT stops all CAN traffic of the node (not only TT); the restart flow (new configuration) is the one the HDS describes. Bus-off is already handled by EML; S3 adds tt_fail and INIT. Risk high (system reaction, two batches). |
| Behavior choices for the engineer | D-315-1: S3 reaction: (A) set INIT through the hardware INIT-set path; HDS drops "enters bus monitoring" (recommended); (B) a TT-forced monitor mode (receive, no ACK, no Tx) without INIT, as the 10.13.6 table says for wtr; (C) both: silent at once in CLK-CAN, INIT after the CDC. D-315-2: level decrease: (A) S1/S2 re-evaluated at each matrix-cycle end (worst of that matrix cycle), S3 only cleared by INIT (recommended, "evaluated per matrix cycle"); (B) sticky until INIT (today; then HDS text). |
| Documents | HDS 10.13.6 table (wtr row), 10.13.10, REQ-TT-011, 14.2.6 port list, CDC table (new level crossing). Bug report. |
| Stimulus / oracle / coverage | `tt_b3_gte_lvl` (CASE 12) and structural `s3_reaction`; phase B adds a unit check of `o_tt_s3_can` with bus-off and a system test of the INIT reaction. |
| Testcases (<= 5) | 1 `tt_b3_gte_lvl`; 2 structural `s3_reaction`; 3 `tt_b3_cfgerr` (S3 by cfe); 4 system test of the INIT reaction (new); 5 `init_pnf` (INIT-set path). |
| Lint configurations | `tt`, `tt_extsync`, `full`, `saf2_dcls_tt`. |
| Files to change | `rtl/m_canfd_tt.sv` (B3), **`rtl/m_canfd_top.sv`, possibly `rtl/m_canfd_safe.sv` / `rtl/m_canfd_pwr.sv` (B4 modules - outside batch B3)**, HDS, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-315-1: option A (Recommended).
- D-315-2: option A (Recommended).

## Phase B notes (2026-12-22)

TB change: CASE 12 is extended with three relative references and checks that `gte` stays 0 and the level returns to 0 at the matrix-cycle end (D-315-2); new CASE 20 (tt_b3_busoff). Structural check `s3_reaction` was rewritten: the phase-A version looked for one guessed port name; it now finds any `o_tt_*(init|mon|s3)*` output of m_canfd_tt and counts its readers in the top (still FAIL on 1853791). Design detail: the bus-off S3 is taken at the entry into bus-off (edge), so a node held in bus-off after INIT does not loop through S3 during recovery. Lint: NEW UNUSEDSIGNAL `w_cmd_can[2]` in m_canfd_top (all configs) because ECS now reaches TT through the new handshake (BUG-316); bit 2 of the command word is left for B4 (CSR owner) to remove or waive.

System test change: `verification/tests/system/tb_sys_san.sv` (SYS-C-33) phase B. The corrupted second trigger word of N0 is also a matching trigger below the cycle time (a configuration error): with the fix, cfe gives S3 and sets INIT of N0 in the middle of its frame, so the slaves lose the reference and reach their Watch_Trigger. The old test expected N0 to keep sending after cfe (old behaviour, before run on 1853791: TB PASS 8 checks; after the fix without the test change: TB FAIL, BUSMON phase error at the INIT and phase D without a frame). The test now declares the abort (`bus.mon.abort`, as SYS-C-29), checks cfe and INIT of N0, and configures the three nodes again after phase B.

Update 2026-12-22: with the fix of BUG-324 (stale trigger-RAM response after INIT), tb_sys_san with the changed phase B passes all phases (TB PASS, 10 checks, run BUG-324_after_1).

# CDC/RDC fixes of 2026-12-08 (DEC-182): before/after evidence

Branch `feature/cdc-rdc-fixes` (from `main` b409b83), uncommitted. Findings come from the CDC and RDC
reviews of 2026-12-08 (`review/` folders). The designer chose option A for every item. They were fixed in this order:
F-03, F-04, F-06, G-01, F-01, F-05, F-02.

## Changes

| Item | Problem | RTL change | HDS |
|---|---|---|---|
| F-03 | `cfd_pn_cfg.pn_on` (written with INIT = 0 in S15) crossed only with the INIT configuration snapshot, so it never reached the CAN domain | `m_canfd_top`: `u_canfd_sync_bit_pnon` (2FF) feeds `u_pn.i_pn_on` | CDC-003, new CDC-021, S15, mapping row |
| F-04 | `i_saf_inj` was not synchronized | `m_canfd_top`: `u_canfd_sync_bit_safinj` feeds `m_canfd_safe` | CDC-011 |
| F-06 | `m_canfd_wake` synchronized pair A only: with `bus_sel` = 1, pair A woke the node | `m_canfd_wake`: port `i_rx_sync`, driven by the synchronized level of the selected pair; inner synchronizer removed | CDC-001 |
| G-01 | A reset on one pin reset only its own domain | `m_canfd_rst`: the AND of both pins feeds both reset synchronizers | REQ-RESET-002, RDC-001, 7.3 |
| F-01 | `cfd_ts_cnt` read `reg_ts_count` (CAN) directly into `prdata` | Counter carried in the status snapshot (bundle 133 → 165 bits) | CDC-004, mapping row |
| F-05 | Logic in front of the first flop of the txperm and cmd synchronizers | `reg_tx_permit_can` (top), `reg_cmd_bus_gated` (`m_canfd_cdc`) | CDC-018 |
| F-02/G-02 | The SDC exceptions named instances that do not exist | `constraints/m_canfd_top.sdc`: exceptions on ports and clocks only | 17.1.3, EXC-001..005 |

The testbench changes are:
- `verification/env/system/can_node.sv`: drives `i_can_rx_b`;
- `verification/tests/unit/tb_wake_faddr.sv`: uses the renamed port;
- 4 new system tests, added to `verification/env/system_tests.txt`.

## Directed tests (logs/)

| Test (HDS) | Before fix | After fix |
|---|---|---|
| `tb_sys_pnwake_s15` (TEST-130) | FAIL, 4 errors / 44 checks | PASS, 52 checks |
| `tb_sys_wakeb` (TEST-131) | FAIL, 3 errors / 10 checks | PASS, 10 checks |
| `tb_sys_rst1` (TEST-132) | FAIL, 5 errors / 94 checks | PASS, 94 checks |
| `tb_sys_tscnt` (TEST-133) | not run (a torn read cannot occur in zero-delay RTL simulation) | PASS, 1201 checks, maximum age 9 ticks (bound 24) |
| `tb_sys_pnwake` | – | PASS, 60 checks |
| `tb_sys_saf` | – | PASS, 14 checks |
| `tb_sys_ts` | – | PASS, 22 checks |

## Structural CDC check on the netlist (netlist/, scripts/cdc_netlist_check.py)

The script reads the RTL with Yosys (slang plugin), runs `proc; flatten; opt; memory -nomap` and walks the
cone of every storage cell bit by bit. Each crossing is classified by its destination.

The table counts destination groups. A group is one destination signal (bit indices merged).

| Build | storage cells | unsync | sync_logic | sync_first | hsk_bundle | afifo | cfg_snap |
|---|---|---|---|---|---|---|---|
| before, default | 2619 | 17 | 3 | 55 | 8 | 42 | 1 |
| after, default | 2623 | 0 | 1 | 58 | 8 | 42 | 1 |
| before, max | 2906 | 17 | 3 | 58 | 9 | 40 | 1 |
| after, max | 2910 | 0 | 1 | 61 | 9 | 40 | 1 |

- **max build:** TT_EN, TT_L2_EN, TT_EXTSYNC_EN, TS_EXT_EN, SAF_LEVEL = 2 and SAF_DUP_EN.
- **unsync before the fix:** 1 group `prdata` ← `reg_ts_count` (F-01) and 16 `saf_inj` groups (F-04).
- **The `sync_logic` group left after the fix:** the pair-select mux in front of `u_canfd_sync_bit_rx`. Its select is static, so it was accepted in the review (F-07).

## Rule check and lint (lint/)

- **Rule check** (`vlsit_rtl_check.py`): 88 ERROR and 228 WARN, the same set as the baseline.
- **Verilator `--lint-only -Wall`** in 5 builds (full, tt, saf2_dcls, tsx16, min):
  - 0 errors in every build;
  - one new warning, `UNUSEDSIGNAL w_cfg_can[117]`. The `pn_on` bit is kept in the cfg bundle on purpose so that the bit map does not shift; waived in DEC-182.

## Regression

- **System regression** (`verification/env/system_tests.txt`, 64 builds, run serially by `runsys.sh`/`runall.sh` with the TMP fix):
  - 64 of 64 PASS, 9390 checks in total;
  - every build reports bus monitor `fail=0` and scoreboard `unmatched=0`;
  - longest build 288 s. Per-build results are in `logs/REG_summary.txt`, logs in `logs/REG_<test>_.log`.
- **Unit regression** (`verification/env/run_regression.py`):
  - 51 of 51 PASS;
  - `param_elab`: 35 configurations, 0 findings.
  - Log: `logs/UNIT_regression.log`.
- **Clean-up:** Verilator objects of these runs were deleted from `verification/sim` (213 MB down to 11 MB). Logs, receipts and command files are kept.

## Not checked

- **STA:** no STA tool is available, so `constraints/m_canfd_top.sdc` has not been read by a timing tool.
- **CDC/RDC tools:** no commercial tool (Spyglass, Questa CDC, VC CDC) was run. The netlist check above is structural only.
- **Gate-level:** no gate-level simulation and no metastability injection on the new synchronizers.

# DEC-178 evidence: equivalence-checking readiness of m_canfd_txh (2026-12-05)

| File | Content |
|---|---|
| `rtl_orig/` | `m_canfd_txh.sv`, `tb_txh_functions.sv`, `run_txh_functions.py` before the change |
| `equiv_txh.py` | Yosys + slang formal equivalence, old vs new module; `python equiv_txh.py NAME` |
| `equiv_<cfg>.log` | Proven: txbuf4 (3037 `$equiv`), txbuf1 (2803), pipe1 (3417), pipe2 (3604), txc (3045), pipe2_txc (3612), notrtx_noevt (2905); all with 4 buffers except txbuf1 |
| `equiv_default_timeout.log` | 32 buffers: stopped at the 30-minute limit in `equiv_simple` (not proven); 24 buffers not run (designer's agreement) |
| `mutant_txh.sv`, `equiv_txbuf4_mutant.log` | Sensitivity check: `~i_prio_mode` in `f_win_pair`; 4 unproven cells, exit 1 |
| `reg_g0/g1/g2.txt`, `reg_rerun.txt`, `regress59_*.log` | Full system regression split in three serial groups; 9 builds re-run after a disk-headroom stop of the runner |
| `regress59_summary.txt` | Bus monitor and scoreboard summary of the 59 runs (fail 0, unmatched 0) |
| `drive_rest.sh`, `drive_rest2.sh`, `drive_rest.log` | RAM-aware launcher of the runs and its log |

Suites: `verification/sim/system_suite_20261205T045405_709379Z`, `_050937_653960Z`, `_051554_503012Z`, `_062228_578357Z`.

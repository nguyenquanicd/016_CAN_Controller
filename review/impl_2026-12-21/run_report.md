# Run report - implementation review of 016_CAN_Controller, 2026-12-21

## What was reviewed
- Specification: `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md`; RTL: `rtl/` (HEAD 1853791, RTL last changed in 2fed1f8). SHA-256 over HDS + `rtl/*.sv` + `rtl/csr/*.sv` before and after the review: `6064e9cb...0c8` (unchanged, R-024).
- Tools: Python 3.11 (`C:\AIUsage\shared\python`), OSS CAD Suite 20261220: Verilator 5.055, slang 12.1, yosys-slang.
- Runs: crosscheck of ports and parameters; lint 21 configurations x 2 branches x 2 waiver modes (84 runs, 0 errors); slang x 21 (0 warnings); rule check; dead-register check (3 configurations, 0); artefact scan; seven reviewer groups; second review of a 10 percent sample.
- Result files (this folder): `vlsit_impl_2026-12-21.md` (final report), `matrix.csv`, `findings.json`, `inventory.json`, `rtl_inventory.json`, `artifacts.json`, `gate_metrics.txt`, `audit_result.md`, `lint_summary.json`, `rule_check_rtl.md`, `crosscheck.json`.

## Approved test plan
None. No additional test was run: R-024 requires the user to approve the plan first. The plan proposed to the requester:
1. Refresh the simulation evidence on this commit: `make verify`, `make system-all`, `make txh-pipeline` (Makefile paths of another machine must be overridden: `PY=`, `OSSCAD=`, `SKILL=`).
2. Directed tests for the potential bugs, one per root cause: PB-42 (L2 half-step, phase error -1), PB-01 (soft resync beyond SJW with a Python model), PB-04/05 (overload frame after error frame), PB-06 (SOF in the first idle bit after a 2-bit dominant ACK), PB-11 (receiver CRC error in LEC/DLEC), PB-24/33 (soft reset while Rx is busy), PB-37 (SAF_LEVEL 1/2 presets), PB-45 (held CDC miss data), PB-23 (Tx event FIFO fill).
3. An elaboration sweep with slang over the legal and illegal range of every parameter (REQ-PARAM-002) including PN_NUM 8, `TXH_PIPE_STAGES` 0..2 and illegal values.
4. CDC and RDC re-run with the project tool on the current commit with `constraints/m_canfd_top.sdc`.

## What could not be assessed
No CDC/RDC tool, no STA, no library synthesis, no ISO 11898-1:2024 or Bosch non-ISO text, no simulation. Details in section 6 of the final report.

## Tool notes (for the next run)
- Verilator on Windows needs `VERILATOR_ROOT` set to `<oss-cad>/share/verilator`.
- `vlsit_crosscheck.py` picks the CSR module as the top and compares `32'dN` with `N` as unequal; the review filtered the inventory to `m_canfd_top`.
- The `claude-mem` memory observer of this machine is signed out (no credentials file); nothing of this session is saved there.

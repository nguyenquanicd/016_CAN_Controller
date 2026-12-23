# Fix plan - BUG-321

Review ID F-86, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL 1853791 with Verilator 5.054: `tt_b3_rdlc0` (TT_EN=1, level 1, master, rdlc 0 = CSR reset value, seed 1) FAIL, run ID `BUG-321_before_v54` (checker: "4 reference messages of DLC 0 sent, expected 0", no cfe; 5.020 run `BUG-321_before_1` superseded); structural `check_b3_structural.py rdlc_reset` FAIL, run ID `BUG-321_before_2` (debug.json reset 0x0, generated RTL `4'h0` at `m_vlsit_csr_canfd.sv:5443`). |
| Root cause | Workbook `spec/CAN_FD_Controller_CSR.xlsx` (sheet CSR, field `cfd_tt_mtx.rdlc`) resets to 0x0, outside its range 1..8 (debug.json:8058-8067); the generated `rtl/csr/m_vlsit_csr_canfd.sv:5443` follows it. `m_canfd_tt.sv:773-777` checks rdlc only for level 2, `:503` copies it unclamped. |
| Requirement clauses | HDS 10.13.5 DLC at least 1 in level 1 and 4 in level 2 - level 1 broken; debug.json rdlc "0x1 to 0x8" - reset outside; HDS 10.13.4 configuration errors - rdlc not listed (newly found: add it, with BUG-314). |
| Similar-bug sweep | `similar` TT reset values (similar.txt): `cfd_tt_turd.denom` 0x1000 with `numcfg` 0 (NumCfg 0x10000 >= 4 x 0x1000: legal), `tew` 0 (no lower bound stated; zero window = no Tx start: not a defect), `ccm` 0, `ref_id` 0, `tt_mode` 0 (legal), `appwd_lim` 1 (BUG-308). Only rdlc is outside its stated range. |
| Change | (1) CSR source, not the generated file: workbook `spec/CAN_FD_Controller_CSR.xlsx`, sheet CSR, `cfd_tt_mtx.rdlc` Reset Value 0x0 -> 0x4 (legal in both levels, D-321-1). Regenerate with APB-CSR-Generator `CSR_Generation.py` at commit 7230ab2 (v3.5) - the local clone `C:\HQuan\012_MyGithub\VLSIT_OPEN_IP_CORE\APB-CSR-Generator` is at a5ec92e, so check 7230ab2 out in a separate worktree without changing the clone - with `--author "Nguyen Hung Quan (user)"`, then the post-processing of `spec/csr/CSR_GENERATED.md` (stride rename, CRLF, keep m_vlsit_csr_sync.sv); replace `spec/csr/debug.json`; update the hash rows of CSR_GENERATED.md. Expected RTL diff: the date line and `reg_cfd_tt_mtx_rdlc <= 4'h4` (line 5443). (2) RTL range check at the cache start (with BUG-314): cfe when `i_tm_en && (i_ref_dlc == 0 || i_ref_dlc > 8 || (L2 && i_ref_dlc < 4))`. **Coordination: batch B4 also changes CSR items - one workbook edit and ONE regeneration must carry both batches' changes.** |
| Touched signals | `reg_cfd_tt_mtx_rdlc` (generated), `i_ref_dlc` (tt :503, :776) (xref.txt). |
| Side effects | The reset value read by software changes (bits 11:8 of cfd_tt_mtx = 4): CSR documentation and any register reset-value test must expect it. The regeneration rewrites the date line of the generated file. Risk low. |
| Behavior choices for the engineer | D-321-1: (A) reset 0x4 + RTL range check (recommended); (B) reset 0x1 (legal only for level 1) + check; (C) RTL check only, reset stays 0 (cfe after reset if software forgets rdlc). |
| Documents | Workbook, debug.json, CSR_GENERATED.md, HDS 10.13.5 / 10.13.4 (rdlc check), register table if it lists resets. Bug report. |
| Stimulus / oracle / coverage | `tt_b3_rdlc0` (CASE 16) and structural `rdlc_reset`; a register reset-value test (system `tb_sys_rv`, to check in phase B) must expect the new value. |
| Testcases (<= 5) | 1 `tt_b3_rdlc0`; 2 structural `rdlc_reset`; 3 system `tb_sys_rv`; 4 `tt_b3_cfgerr`. |
| Lint configurations | `full`, `tt`. |
| Files to change | **`spec/CAN_FD_Controller_CSR.xlsx`, `rtl/csr/m_vlsit_csr_canfd.sv` (generated), `spec/csr/debug.json`, `spec/csr/CSR_GENERATED.md` (CSR - shared with batch B4)**, `rtl/m_canfd_tt.sv` (check), HDS, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).
- D-321-1: option A (Recommended).
- The reset-value part (spec/CAN_FD_Controller_CSR.xlsx sheet CSR, cfd_tt_mtx.rdlc Reset Value 0x0 -> 0x4) is done by batch B4 in the single CSR regeneration: awaiting B4 CSR.

## Phase B notes (2026-12-22)

Structural check `rdlc_reset` was changed to test only the reset values (JSON and RTL); the phase-A version ORed the range check into it, so the range check alone made it pass. The range check is printed as INFO. Result after: FAIL, reset 0x0 - awaiting B4 CSR regeneration.

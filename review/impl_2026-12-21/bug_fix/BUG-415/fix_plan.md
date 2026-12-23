# Fix plan - BUG-415

Review ID F-61, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced: `tb_sys_b4_cfg` case B4-415 FAIL, run ID `BUG-415_before_1`, run verification/sim/tb_sys_b4_cfg_20261222T120715_195960Z (Verilator 5.054, build +define+SAF_MASK_N=1, N2 DMA_EN=0 and SAF_LEVEL=2 by defparam, seed 1; logs fix_B4/logs/sys_b4_cfg_before_v54_r4.log): cfd_saf_sts ram_cor/ram_unc set (precondition passed) but cfd_irq_raw = 20000001 / 20000008 (bit 29 saf_oth only, 27/28 never). |
| Root cause | `rtl/m_canfd_top.sv:2194`: `i_event_local_bus` = `{hpm, 1'b0, w_saf_irq_event_bus, 4'd0, ...}` - bits 28:25 tied to 0, so cfd_irq_raw.saf_unc (28) and saf_cor (27) are never set; every fault sets saf_oth (29) via `o_saf_irq_event_bus = |w_fault_set_nxt_bus` (`m_canfd_safe.sv:223`). Reproduced: a corrected RAM error gives cfd_irq_raw 0x20000001, an uncorrectable one 0x20000008 (bit 29 only). |
| Requirement clauses | HDS 6.4 interrupt table (line 1004): (1) three flags corrected / uncorrectable / other - covered, the defect; (2) detail in cfd_saf_sts - already right; (3) W1C, enable and line select - already right (CSR). |
| Similar-bug sweep | `similar` `4'd0`/`1'b0,` holes in event concatenations (similar.txt): bits 28:25 (this bug for 27/28; 25/26 and 30 were not mapped to HDS events in phase A); the other 4'd0 hits are counters in bsp. No new bug filed. |
| Change | `m_canfd_safe.sv`: split `o_saf_irq_event_bus` into `o_saf_irq_cor_bus = w_fault_set_nxt_bus[RAM_COR]`, `o_saf_irq_unc_bus = w_fault_set_nxt_bus[RAM_UNC]`, `o_saf_irq_oth_bus = |(w_fault_set_nxt_bus & ~(COR|UNC))`; top:2194 bits 27/28/29. |
| Touched signals | `o_saf_irq_event_bus` (safe:223), `w_saf_irq_event_bus` and the concatenation (top:2194). |
| Side effects | Software that only enabled saf_oth for RAM errors loses those interrupts (intended by the table). Risk low. |
| Behavior choices for the engineer | Whether saf_oth still fires for RAM errors (recommended: no, the table has three disjoint flags). |
| Documents | None; bug report. |
| Stimulus / oracle / coverage | `verification/tests/system/tb_sys_b4_cfg.sv` B4-415 (RAM check enabled, `mram_err_cor`/`mram_err_unc` driven during a frame): cfd_irq_raw bit 27 / 28. |
| Testcases (<= 5) | 1 `tb_sys_b4_cfg` B4-415 fail-before/pass-after; 2 `tb_sys_safev`; 3 irq unit test. |
| Lint configurations | `full`, `saf2`. |
| Files to change | `rtl/m_canfd_safe.sv`, `rtl/m_canfd_top.sv` - B4. |

## Decision needed

Whether saf_oth still fires for RAM errors (recommended: no, the table has three disjoint flags).


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D11): not (three disjoint flags: cor, unc, other).

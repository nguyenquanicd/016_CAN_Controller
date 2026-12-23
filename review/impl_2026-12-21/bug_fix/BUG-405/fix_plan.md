# Fix plan - BUG-405

Review ID PB-34, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced: `tb_sys_b4_cfg` case B4-405 FAIL, run ID `BUG-405_before_1`, run verification/sim/tb_sys_b4_cfg_20261222T120715_195960Z (Verilator 5.054, build +define+SAF_MASK_N=1, N2 DMA_EN=0 and SAF_LEVEL=2 by defparam, seed 1; logs fix_B4/logs/sys_b4_cfg_before_v54_r4.log): "o_dma_req_rx0 of N2 high for 5897 BUS clocks although PARA_CANFD_DMA_EN = 0". |
| Root cause | `rtl/m_canfd_top.sv:2127-2158`: `u_dma` is instantiated in every configuration; `.i_enable` (:2135) takes the CSR bits cfd_dma_cfg.{txe,tx,rx1,rx0}_dma and `.o_req` (:2153) drives the ports `o_dma_req_*` directly. PARA_CANFD_DMA_EN gates nothing (only `cfd_feat0.dma_en`, :2620). The CSR field is writable in every build (`csr:221`). |
| Requirement clauses | REQ-PARAM-001: (1) logic removed - covered by BUG-412 (same instance); (2) registers stay but have no effect - covered, the defect; (3) feat flags show absence - already right; (4) ports tied low / inputs ignored - covered, the defect (`o_dma_req_*` toggle, `i_dma_ack_*` used); (5) no state left - BUG-412. HDS line 912 (ports of disabled features tied low) - covered. |
| Similar-bug sweep | `similar` `PARA_CANFD_(DMA|TT|TDC|PN|TS|TOUT|RED|IRQ_INJ)_EN` (similar.txt, 54 hits): PN_EN has a generate in pn.sv:146 and gates o_pn_active (:117); RED_EN forces the bus select to 0 in pwr.sv:140; IRQ_INJ_EN is a localparam in irq.sv:27; TS_EN and TOUT_EN are passed to u_ts (top:2097-2103) - whether the ts counter is removed was not checked (synthesis needed, open question, not filed); TDC/TT = BUG-412. Only DMA drives top-level output ports from an unconditioned instance = this bug. |
| Change | In `m_canfd_top.sv`: `if (PARA_CANFD_DMA_EN == 32'd1) begin : gen_dma  m_canfd_dma ... end else begin : gen_no_dma assign o_dma_req_* = 1'b0; assign w_dma_* = '0; end` (the same generate as BUG-412). Gating `i_enable` with DMA_EN is the minimal alternative but leaves the state (BUG-412). |
| Touched signals | `o_dma_req_rx0/rx1/tx/txe`, `u_dma` outputs used by rxh/txh (`w_dma_*`), feat flag (top:2127-2158, 2620). |
| Side effects | Any rxh/txh input from u_dma must get a constant in gen_no_dma (B2 modules unchanged). Risk low. |
| Behavior choices for the engineer | None beyond BUG-412 (generate-if). |
| Documents | README/HDS no change (already state the intent). |
| Stimulus / oracle / coverage | `verification/tests/system/tb_sys_b4_cfg.sv` B4-405: N2 built with DMA_EN = 0 (defparam), rx0_dma written to 1, one frame received: o_dma_req_rx0 must stay 0. |
| Testcases (<= 5) | 1 `tb_sys_b4_cfg` B4-405 fail-before/pass-after; 2 `tb_sys_dma` (DMA_EN = 1, regression); 3 `review/impl_2026-12-21/bug_fix/check_b4_structural.py feat_removal`. |
| Lint configurations | `full`, `min` (DMA_EN = 0), `saf2`. |
| Files to change | `rtl/m_canfd_top.sv` (B4). |


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D8): generate-if removal of `u_dma`; `o_dma_req_*` tied to 0.

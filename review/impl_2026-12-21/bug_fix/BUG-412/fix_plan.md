# Fix plan - BUG-412

Review ID F-48, severity High. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally: `check_b4_structural.py feat_removal` (slang-hier instance tree) FAIL, run ID `BUG-412_before_1`: u_tdc PRESENT with TDC_EN=0, u_dma PRESENT with DMA_EN=0, u_tt and the TT crossings u_cdc.u_vlsit_afifo_top_1, u_canfd_sync_hsk_4/5/8, u_vlsit_event_sync_3 PRESENT with TT_EN=0. |
| Root cause | `rtl/m_canfd_top.sv:1414-1429` u_tdc always instantiated and `:1434` `w_tdc_ena_eff` not gated by TDC_EN; `:2127-2158` u_dma always instantiated; `:2258-2359` u_tt always instantiated (TT_EN only gates a few signals inside, tt.sv:376, 529, 752); the TT crossings of `m_canfd_cdc.sv` (u_vlsit_afifo_top_1 :463-492, u_canfd_sync_hsk_4/5/8, u_vlsit_event_sync_3) exist in every build. slang-hier confirms all eight instances are present with the option at 0. |
| Requirement clauses | REQ-PARAM-001: (1) remove logic - covered, the defect (TDC, DMA, TT); (2) registers kept without effect - covered with the removal (constant outputs); (3) feat flags - already right; (4) ports tied low, inputs ignored - covered (BUG-405 for DMA); (5) no state remains - covered. Other options (TS, TOUT, PN, RED, IRQ_INJ, TXEVT, TRTX, RTR, NISO) checked in similar.txt: out of scope unless the sweep finds state (none found by name; a synthesis dead-flop report is the real check). |
| Similar-bug sweep | `similar` on always-built instances in top (similar.txt): u_pn has a PN_EN generate inside (pn.sv:146); u_ts gets TS_EN as a parameter and `i_ts_enable` (top:2097-2103) - removal of its state not checked (needs a synthesis dead-flop report): open question, not filed. |
| Change | Wrap u_tdc, u_dma, u_tt in `if (PARA_CANFD_<X>_EN == 32'd1) begin : gen_<x> ... end else begin : gen_no_<x> <constant outputs> end`; gate `w_tdc_ena_eff` with TDC_EN; in m_canfd_cdc add a TT_EN parameter and the same generate around the TT crossings (B3 also edits cdc for BUG-316: one combined cdc change). |
| Touched signals | u_tdc/u_dma/u_tt outputs (all `w_tdc_*`, `w_dma_*`, `w_tt_*` nets in top), cdc TT ports. |
| Side effects | Every consumer of a removed output needs the constant of the "off" behaviour (TT: tx permit 1, no trigger; TDC: offset 0, no timeout irq; DMA: no request). Large edit in top (shared with B3 for TT). Risk medium. |
| Behavior choices for the engineer | Generate-if removal (recommended, HDS text) vs rewording REQ-PARAM-001 to "no effect" (synthesis removes most of it). |
| Documents | None if removed; bug report. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py feat_removal` (slang-hier instance tree): u_tdc/u_dma/u_tt and the TT cdc instances absent with the option at 0. |
| Testcases (<= 5) | 1 `check_b4_structural.py feat_removal` fail-before/pass-after; 2 full unit regression; 3 `tb_sys_trgp`/TT system tests (TT_EN = 1); 4 `tb_sys_b4_cfg` B4-405; 5 `param_elab`. |
| Lint configurations | `full`, `classic` (TDC 0), `min` (DMA 0, TT 0). |
| Files to change | `rtl/m_canfd_top.sv` (B4, shared with B3), `rtl/m_canfd_cdc.sv` (B4, shared with B3). |

## Decision needed

Generate-if removal (recommended, HDS text) vs rewording REQ-PARAM-001 to "no effect" (synthesis removes most of it).


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D8): generate-if removal of `u_tdc`, `u_dma` and `u_tt`.
Implementation note: `m_canfd_cdc` gets the parameter `PARA_CANFD_TT_EN` (default 1). The trigger queue, the window sequence, the trigger-RAM handshake and the TT event crossing are in generate-if blocks (`gen_tt_trigger`, `gen_tt_irq`, `gen_tt_ram`); their outputs are tied to 0 when the parameter is 0.

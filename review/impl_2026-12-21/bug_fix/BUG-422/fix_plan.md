# Fix plan - BUG-422

New bug found in phase B (2026-12-22) by the assertion SVA-006 (`a_sva_006_cfg_swap_in_init` of `verification/sva/canfd_sva_bind.sv`, BUG-420). Engineer Confirmation: Fix RTL, Nguyen Quan, 2026-12-22, per session goal "auto fix bugs with less RTL changes".

| Item | Value |
|---|---|
| Reproduction | `tb_sys_smoke` with the bind file and `--assert` on the integrated base before any B4 edit: simulation_failed, `[2904000] Assertion failed ... a_sva_006_cfg_swap_in_init`, run ID `tb_sys_smoke_20261222T184634_691917Z` (ledger `BUG-422_before_1`). |
| Root cause | `rtl/m_canfd_cdc.sv` before the fix: `o_init_can = w_init_can_sync \| (reg_init_hold_cnt != 2'd0)`. When the synchronized INIT falls, the hold counter is loaded one clock later (it compares `w_init_can_sync` with `reg_init_can_d`). In the clock in between, `o_init_can` is 0 while the configuration copy `reg_cfg_can` still holds the old bundle. The copy is taken at that falling edge and is visible only in the next clock. So the CAN modules run one clock with INIT = 0 on the old configuration. |
| Requirement clauses | REQ-CLK-002 / HDS CDC-003: the CAN domain uses the configuration only from a copy taken while INIT is 1. SVA-006: a configuration that the CAN domain uses does not change while INIT is 0. |
| Change | `assign o_init_can = w_init_can_sync \| reg_init_can_d \| (reg_init_hold_cnt != 2'd0);` One term added, which covers the gap clock. |
| Side effects | INIT leaves the CAN domain one clock later than before. This is inside the existing hold window, and no timing requirement names this clock. |
| Similar-bug sweep | The other INIT consumers (`u_pwr`, `u_bsp`, `u_tt`) use `o_init_can`; none takes `w_init_can_sync` directly. |
| Testcases | 1 `tb_sys_smoke` with SVA (fail-before/pass-after); 2 the full system suite with SVA. |
| Documents | HDS CDC-003 row; bug report B4. |
| Files to change | `rtl/m_canfd_cdc.sv`. |

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option: Fix RTL (new bug, session goal "auto fix bugs with less RTL changes").

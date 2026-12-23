# Fix plan - BUG-214 (F-36) Soft reset does not clear the Rx buffer new-data flags

Fixed by the common Rx soft-reset change of BUG-213 (`../BUG-213/fix_plan.md`, item (d)).

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_rxh.sv:476-479`: the only hardware write of `cfd_rxb_nd0/nd1.newd` is `hw_we = \|reg_rxb_nd*_set`, `wdata = newd \| set`; the soft-reset branch (`:604-617`) does not touch it; the CSR register (`rtl/csr/m_vlsit_csr_canfd.sv:4521-4531`, `4543-`) is cleared only by the register reset. |
| Reproduction | `b2_rxh_214` (`tb_b2_rxh` with the generated CSR block, CASE=214): store into Rx buffer 0 sets `nd0[0]`; after the soft-reset pulse `nd0` = 00000001. FAIL from the checker (Verilator 5.054), run `BUG-214_before_1`. |
| Requirement clauses | HDS 10.10 "What is reset: ... (FIFO get and put indexes and fill levels, new-data flags)" - **covered**. 10.11.7 "clears ... the new-data flags and the events of the receive path" - covered (events: raw IRQ flags are cleared by `m_canfd_irq` on the pulse, `top:2115/2134`, not part of this bug). `cfd_hpm_sts.hp_vld` (high-priority status) - **newly found**: also a receive-path status set by `rxh` (`:969`), not cleared by the soft reset; HDS 10.10 lists "the Rx handler and the filter state" - propose to include it (Decision D-214). Generation memories - out of scope (not listed; reset value irrelevant). |
| Similar-bug sweep | `similar.txt` (`rxb_nd`, `hw_we_cfd_..nd`): Tx side `done/cdone/fail` are cleared by `reg_srst_clear` (`txh:867-872`) - reference pattern, not a defect. `hp_vld` - see D-214. |
| Change | BUG-213 (d): one-clock `reg_srst_nd_clr` (set by the pulse or the pend in IDLE) drives `o_rxb_nd0_hw_we = \|reg_rxb_nd0_set \| reg_srst_nd_clr`, `o_rxb_nd0_hw_wdata = reg_srst_nd_clr ? 32'd0 : (i_cfd_rxb_nd0_newd \| reg_rxb_nd0_set)`, same for nd1. No store can set a bit in that clock (handler in IDLE, set vectors are 0). |
| Side effects | (1) Software that relied on the flags surviving a soft reset loses them - intended by the HDS. (2) Interaction with BUG-209: if D-209 selects the CSR "set vector" access type, the clear becomes a separate hardware clear input of the same field (see BUG-209 plan) - medium, plan B must be consistent. |
| Behavior choices for the engineer | **Decision needed D-214:** also clear `cfd_hpm_sts.hp_vld` on the soft reset (recommended: yes, it is receive-path status) or leave it (HDS 10.10 list to say so). |
| Documents | HDS 10.10 "What is reset" add "(by a hardware write of 0 one clock after the pulse)"; if D-214 = yes, add `cfd_hpm_sts`. Bug report. |
| Stimulus / oracle / coverage | `tb_b2_rxh.sv` CASE 214. |
| Testcases (<= 5) | 1 `b2_rxh_214` fail-before/pass-after; 2 `b2_rxh_209` (new-data load path); 3 `rxh_nd_pair` (existing unit, hw_we/wdata pair); 4 `tb_sys_srst` extended with the Rx buffer flag (its header lists the flag as "not checked"). |
| Files to change | `rtl/m_canfd_rxh.sv` (with BUG-213); HDS 10.10; bug report. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL; D-214 yes (also clear cfd_hpm_sts.hp_vld).

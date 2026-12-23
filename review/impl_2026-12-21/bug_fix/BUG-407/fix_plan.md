# Fix plan - BUG-407

Review ID PB-37, severity High. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced twice: (1) structural `check_b4_structural.py saf_level` (slang-hier resolved parameters) FAIL, run ID `BUG-407_before_1`: SAF_LEVEL=1 -> u_mram SAF_RAM_EN 0, SAF_WDT_EN 0; SAF_LEVEL=2 -> also u_eml SAF_CNT_EN 0. (2) behavioural `tb_sys_b4_cfg` case B4-407 (N2 SAF_LEVEL=2 by defparam, Verilator 5.054) FAIL, run ID `BUG-407_before_2`: cfd_feat0 = 3bffcaff reports WDT and CNT built but cfd_saf_sts stays 00000000 for a RAM access beyond the watchdog limit and for a TEC differing from its mirror. Run verification/sim/tb_sys_b4_cfg_20261222T120715_195960Z (Verilator 5.054, build +define+SAF_MASK_N=1, N2 DMA_EN=0 and SAF_LEVEL=2 by defparam, seed 1; logs fix_B4/logs/sys_b4_cfg_before_v54_r4.log). Positive control of the oracle: the same TB built with the mechanisms explicit (+define+SAF_MASK_N=35 = RAM|WDT|CNT) passes both B4-407 checks (run tb_sys_b4_cfg_20261222T120947_533639Z, log fix_B4/logs/sys_b4_cfg_posctl_mask35.log). |
| Root cause | `rtl/m_canfd_top.sv:2041-2042` passes the raw `PARA_CANFD_SAF_WDT_EN`/`PARA_CANFD_SAF_RAM_EN` to `u_mram` and `:1618-1619` the raw `PARA_CANFD_SAF_CNT_EN` to `u_eml`, instead of the resolved build mask `LPARA_CANFD_SAF_BUILD` (:221-233, preset L1 0x080F, L2 0x2FFF OR-ed with the single parameters). So with SAF_LEVEL = 1/2 and the single parameters at 0, cfd_feat0 reports RAM/WDT/CNT as built (feat0 uses the mask) but `m_canfd_mram.sv:227, 392-416` and `m_canfd_eml.sv:241` build nothing. slang-hier: SAF_LEVEL = 1 -> u_mram RAM_EN = 0, WDT_EN = 0; SAF_LEVEL = 2 -> also u_eml CNT_EN = 0. The dcls shadow eml uses CNT_EN 0 on purpose (`m_canfd_dcls.sv:636`, unchanged). |
| Requirement clauses | REQ-SAFE-004: (1) one parameter per mechanism - already right; (2) SAF_LEVEL selects a preset OR-ed with the single parameters - covered, the defect for RAM/WDT/CNT; (3) unbuilt mechanism leaves no logic - not affected; (4) explicit parameter without its feature stops elaboration - BUG-413; (5) default level 0, CFG-SAFE level 2 - covered (level 2 must work); (6) AUTO_MASK - not affected. HDS 18.3.1 parameter resolution - covered. |
| Similar-bug sweep | `similar` `.PARA_CANFD_SAF_<X>_EN(PARA_CANFD_SAF_<X>_EN)` in top (similar.txt): 17 hits. u_eml CNT (:1619) and u_mram WDT/RAM (:2041-2042) = this bug; the 14 hits at :2423-2436 go into u_safe, which also receives PARA_CANFD_SAF_LEVEL (:2422) and resolves the preset itself (safe.sv:86-116) = not a defect. Other producers get `LPARA_CANFD_SAF_BUILD[n]` or a derived localparam. No new bug. |
| Change | Three lines in `m_canfd_top.sv`: `.PARA_CANFD_SAF_CNT_EN({31'd0, LPARA_CANFD_SAF_BUILD[5]})`, `.PARA_CANFD_SAF_WDT_EN({31'd0, LPARA_CANFD_SAF_BUILD[1]})`, `.PARA_CANFD_SAF_RAM_EN({31'd0, LPARA_CANFD_SAF_BUILD[0]})` (bit numbers of the SAF_MASK_N order: 0 RAM, 1 WDT, 5 CNT; confirm against top:221-233 when editing). |
| Touched signals | parameters of u_mram and u_eml; flops reg_wdt_*, ECC checks (mram.sv:227, 392-416), gen_safety_cnt (eml.sv:241). |
| Side effects | Area increase for every SAF_LEVEL >= 1 build (the mechanisms the HDS promises); lint configs saf1/saf2 get new logic: expect new lint lines to triage. ECC check active means `i_mram_err_*` inputs are now used at level 1/2. Risk low (connect-only). |
| Behavior choices for the engineer | None. |
| Documents | None (HDS 18.3.1 already right); bug report. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py saf_level` (resolved parameters) and `verification/tests/system/tb_sys_b4_cfg.sv` B4-407 (N2 SAF_LEVEL = 2: WDT limit 2 with a 12-clock late RAM sets ram_wdt; TEC differing from its mirror sets cnt_cmp). |
| Testcases (<= 5) | 1 `check_b4_structural.py saf_level` fail-before/pass-after; 2 `tb_sys_b4_cfg` B4-407 fail-before/pass-after; 3 `tb_sys_safev` (explicit bits, regression); 4 `param_elab`. |
| Lint configurations | `full`, `saf1`, `saf2`. |
| Files to change | `rtl/m_canfd_top.sv` (B4). |


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option: the recommended fix: the SAF_LEVEL preset reaches `u_eml` (CNT).
Implementation note: The RAM and WDT part was already fixed by B2 BUG-218 in `m_canfd_mram`.

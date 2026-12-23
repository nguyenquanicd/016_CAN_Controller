# Batch B4 - fix plan summary (phase A, analysis only)

| Item | Value |
|---|---|
| Batch | B4: m_canfd_pwr, m_canfd_wake, m_canfd_safe, m_canfd_top, rtl/csr/m_vlsit_csr_canfd.sv, m_canfd_wprot, m_canfd_regpar_map, m_canfd_ts, m_canfd_irq, m_canfd_cdc |
| RTL | 1853791, unmodified (no RTL, CSR workbook, HDS or commit change) |
| Branch / worktree | fix/impl-2026-12-21-B4, `C:\AIUsage\sessions\2026-12-21_can-impl-review\wt\B4\016_CAN_Controller` |
| Tools | Verilator 5.054 in WSL Ubuntu-24.04 (unit and system tests); OSS CAD Suite 2026-12-20 slang / slang-hier natively on Windows (elaboration checks) |
| Date | 2026-12-22 |

## 1. Bugs

Reproduced = FAIL on the unmodified RTL, recorded with `runs add` in `BUG-4xx/runs.json`. "Structural" = elaboration or source
check (allowed for non-behavioural findings). Every per-bug plan is in `BUG-4xx/fix_plan.md`.

| Bug | Review ID | Sev | Reproduced (run ID) | Root cause | Planned change | Risk | Decision | HDS sections |
|---|---|---|---|---|---|---|---|---|
| BUG-401 | PB-17 | Medium | Yes, sim `BUG-401_before_1` (tb_sys_b4_cfg B4-401, coincidence confirmed by the TB) | safe.sv:226-228 one-clock INIT pulse; csr:2628-2629 software write wins | Level INIT request in safe, cleared when INIT reads 1 (or hw-priority CSR field) | Medium | Y | 10.13, DEC-112, REQ-ERR-003 |
| BUG-402 | PB-18 | Medium | Yes, unit `BUG-402_before_1` (pwr_b4_pnstop) | pwr.sv:155-156 INIT request not gated by sleep/PN | Gate o_init_set_clk with SLEEP & pn_active | Low | Y | 10.15.4, REQ-PWR-001/008 |
| BUG-403 | PB-19 | Medium | Yes, unit `BUG-403_before_1` (pwr_b4_trcvlvl) | wake.sv:73-74 edge-only detector; pwr.sv:126-130 | Level OR edge while listening | Low | Y | 10.15.5, REQ-PWR-005 |
| BUG-404 | PB-22 | Low | Yes, unit `BUG-404_before_1` (pwr_b4_refuse) | pwr.sv:132-133, 164-169, 313 refusal not final | Refused latch until sleep_req falls | Low | Y | 10.15.3, REQ-PWR-004 |
| BUG-405 | PB-34 | Medium | Yes, sim `BUG-405_before_1` (B4-405) | top.sv:2127-2158 u_dma always built, ports driven | Generate-if on DMA_EN, ports tied 0 (with BUG-412) | Low | N | 6.2 ports, 10.14, REQ-PARAM-001 |
| BUG-406 | PB-35 | Medium | Yes, structural `BUG-406_before_1` (elab_illegal) | top.sv:13-262 no $error | Rows in the BUG-411 block | Medium | see 411 | 8, REQ-PARAM-002 |
| BUG-407 | PB-37 | High | Yes, structural `BUG-407_before_1` + sim `BUG-407_before_2` (oracle positive control passes with SAF_MASK_N=35) | top.sv:1618-1619, 2041-2042 raw SAF_*_EN instead of LPARA_CANFD_SAF_BUILD | Pass build-mask bits to u_eml/u_mram | Low | N | 18.3.1, REQ-SAFE-004 |
| BUG-408 | F-05 | Medium | Yes, structural `BUG-408_before_1` | no TS_W/TT checks in top | Rows in the BUG-411 block | Medium | see 411 | 8, REQ-PARAM-002 |
| BUG-409 | F-26 | Medium | Yes, unit `BUG-409_before_1/_2` (stopack_tx, stopack_pn) | pwr.sv:298-300 no ~tx_busy, pn_active instead of pn_on | Add ~w_tx_busy; new i_pn_on input | Low | Y | 10.15.4, REQ-PWR-008 |
| BUG-410 | F-46 | Low | Yes, sim `BUG-410_before_1` (B4-410) | csr:4040/4068 no clamp; rxh.sv:659 | Clamp sf_num/ef_num in top + cfg_fix (also ends BUG-205 hang) | Low | Y | 9, 10.11, REQ-MSG-003 |
| BUG-411 | F-47 | High | Yes, structural `BUG-411_before_1` (30/37 illegal accepted) | top.sv:13-262 no elaboration checks | One $error generate-if block (master) | Medium | Y | 8, REQ-PARAM-002 |
| BUG-412 | F-48 | High | Yes, structural `BUG-412_before_1` (feat_removal) | top.sv:1414-1434, 2127-2158, 2258-2359; cdc TT crossings | Generate-if around u_tdc/u_dma/u_tt and cdc TT part | Medium | Y | 8, REQ-PARAM-001 |
| BUG-413 | F-58 | High | Yes, structural `BUG-413_before_1` | no safety rows in top | Rows in the BUG-411 block | Medium | Y | 18.3.1, REQ-SAFE-004 |
| BUG-414 | F-59 | Medium | Yes, structural `BUG-414_before_1` (16 registers) | regpar_map.svh covers only w_cfg_bus_vec (top:2472) | Extend parity to BUS-only bundle, or reword REQ-SAFE-003 | Medium | Y | 18.3, REQ-SAFE-003, DEC-164 |
| BUG-415 | F-61 | Medium | Yes, sim `BUG-415_before_1` (B4-415) | top.sv:2194 bits 28:25 = 4'd0; safe.sv:223 one OR | Split saf events into cor/unc/oth | Low | Y | 6.4 (line 1004) |
| BUG-416 | F-64 | Low | Document-only, `BUG-416_before_1` (readme_status) | README.md:89, :106 stale | Edit the two status lines | None | N | README |
| BUG-417 | F-65 | Low | Yes, unit `BUG-417_before_1` (wprot_b4_initbits) | wprot.sv:46 mask 0x0001_DFFC excludes bits 19/20 | Mask 0x0019_DFFC + workbook fields | Low | Y | DEC-112, REQ-SAFE-003, CSR |
| BUG-418 | F-78 | High | Yes, structural `BUG-418_before_1` | no checks; cdc.sv:89-91, txh.sv:679-703 limits | Rows in the BUG-411 block (+RXHOLD, TXH_PIPE) | Medium | Y | 8, REQ-PARAM-002 |
| BUG-419 | F-51 | Medium | Yes, structural `BUG-419_before_1` (8 outputs) | irq.sv:124-125, pwr.sv:143-149, mram.sv:219-223, safe.sv:224 | Output flops; exceptions for o_can_tx / o_mram_req | Medium | Y | REQ-RTL-002, port table |
| BUG-420 | F-08 | Medium | Yes, structural `BUG-420_before_1` (sva006) | no assertion in repo | Bind file with SVA-006; CDC audit separate | Low | Y | 15.3, REQ-CLK-002 |

Counts: 20 bugs. Reproduced by simulation: 10 (401, 402, 403, 404, 405, 407, 409, 410, 415, 417; 407 also structurally).
Reproduced structurally only: 9 (406, 408, 411, 412, 413, 414, 418, 419, 420). Document-only: 1 (416). Not reproduced: 0. Reclassifications: 0.

## 2. Decision needed

| # | Bug | Options | Recommendation |
|---|---|---|---|
| D1 | 401 | A level INIT request in m_canfd_safe (clear on INIT = 1); B hardware-over-software priority for cfd_ctrl.INIT in the CSR | A (no hand edit of generated CSR) |
| D2 | 402 | a gate with pn_active and let o_clk_stop_ack accept "SLEEP & pn_active" instead of INIT; b gate in every sleep state; c keep, document | a |
| D3 | 403 | level semantics while listening vs edge + pending latch | level |
| D4 | 404 | refused latch until sleep_req falls vs done-handshake compare | latch |
| D5 | 409 | pn_on (HDS text) vs pn_active (current) for o_clkc_stop_ack | pn_on |
| D6 | 410 | clamp in top + cfg_fix (B4) vs clamp in rxh (B2, BUG-205) vs both | top + cfg_fix; B2 may still widen the index |
| D7 | 411 | (a) TDC_EN must equal FD_EN (drops lint `no_tdc`) vs TDC_EN <= FD_EN; (b) add `-Werror-USERERROR -Werror-USERFATAL` to the Verilator flows (run_regression.py, run_system.py, lint) because Verilator 5.054 only warns on $error with -Wno-fatal; (c) add RXFIFO_NUM, CELL_TYPE, RXHOLD_DEPTH, TXH_PIPE_STAGES rows to HDS 8 | (a) HDS as written, (b) yes, (c) yes |
| D8 | 412 | generate-if removal vs rewording REQ-PARAM-001 to "no effect" | removal |
| D9 | 413 | AUTO_MASK with an unbuilt mechanism: $error (HDS) vs silent mask (current) | $error |
| D10 | 414 | extend parity to the 16 BUS-only registers vs reword REQ-SAFE-003 to the DEC-164 scope | extend (safety claim) |
| D11 | 415 | saf_oth also for RAM errors or not | not (three disjoint flags) |
| D12 | 417 | protect bits 19/20 in the window + add to workbook vs document as run-time | protect |
| D13 | 419 | per output: flop (irq, trcv_en, saf_err, mram_be) vs REQ-RTL-002 exception (o_can_tx path, o_mram_req handshake) | flops + 2 documented exceptions |
| D14 | 420 | SVA location (`verification/sva/` bind, Verilator --assert) vs formal; CDC audit inside or outside this bug | bind file; CDC audit as a separate vlsit-cdc-review task |
| D15 | 421 | Pending engineer confirmation (new bug) | add the 17 properties or reassign to B6 |

Side effects of D7 on the flow: lint configs `no_tdc` (TDC_EN=0, FD=1) and `dmahs_tsext` (TS_W=64) become illegal;
`verification/env/tools/dead_reg_check.py` flips `flip:FD_EN`, `flip:TDC_EN`, `flip:TT_L2_EN`, `flip:TT_EXTSYNC_EN`,
`flip:SAF_TRG_EN` must be paired. System tests checked: tb_sys_trgp (TT_EN_N=1, SAF_MASK_N=2560) and tb_sys_dma (3072) stay legal.

## 3. New bugs (written to B4_bug_report.md, Engineer Confirmation = Pending, Status = Open)

| Bug | Title | Source |
|---|---|---|
| BUG-421 | No HDS 15.3 assertion is implemented; 17 SVA IDs (001, 002, 004, 005, 008, 009, 012, 013, 016, 017, 020, 022-025, 029, 030) are not tracked by any bug | similar sweep of BUG-420 (0 `assert property` / `bind` in rtl/ and verification/) |

Open questions not filed (no evidence yet): whether u_ts keeps its counter with TS_EN = 0 (needs a synthesis dead-flop report);
irq raw bits 25/26/30 not mapped to HDS events in phase A.

## 4. Cross-batch items and overlaps

| Item | Batches | Note |
|---|---|---|
| One combined CSR regeneration | B3 + B4 | B3: `cfd_tt_mtx.rdlc` reset 0x0 -> 0x4; B4 BUG-417: cfd_ctrl bits 19/20 into the workbook / regs_canfd.json (option A); BUG-401 option B would add a cfd_ctrl.INIT priority change. Generator commit 7230ab2 + CSR_GENERATED.md post-processing. |
| One edit plan for m_canfd_top.sv | B3 + B4 | B3 BUG-309/315/316/318 (ports near line 1986); B4: 401 (safe ports), 403/409 (pwr ports), 405/412 (generate around u_tdc/u_dma/u_tt), 407 (3 parameter lines), 410 (clamp), 411/406/408/413/418 (elaboration block after the parameter list), 414 (second parity bundle), 415 (line 2194). |
| m_canfd_cdc.sv | B3 + B4 | B3 BUG-316; B4 BUG-412 (TT_EN generate around the TT crossings). One combined change. |
| m_canfd_wprot.sv | B3 + B4 | B3 BUG-316; B4 BUG-417 (mask line 46). |
| BUG-410 vs BUG-205 | B2 + B4 | Same sf_num root; the B4 clamp in top removes the hang without touching rxh. Agree one owner. |
| BUG-418 vs BUG-512 | B4 + B5 | TXH_PIPE_STAGES range check (B5 documents it in HDS 8). |
| BUG-417/401 vs BUG-507 | B4 + B5 | INIT on bus-off / clock stop conditional on enable bits (B5 document side). |
| BUG-407 vs BUG-607 | B4 + B6 | B6: no test selects the safety presets; B4 case B4-407 is such a test. |
| BUG-420/421 vs BUG-601/602 | B4 + B6 | B6 owns the bit-timing assertions (SVA-007, 015, 021, 026-028 and others). |

## 5. Files touched in phase A

| File | Owner | Note |
|---|---|---|
| `review/impl_2026-12-21/bug_fix/BUG-401..BUG-420/*` | B4 | intake, runs.json, xref, similar, lint_before_*, run_before_*, fix_plan |
| `review/impl_2026-12-21/bug_fix/check_b4_structural.py` | B4 | 7 structural checks (slang, Windows) |
| `review/impl_2026-12-21/bug_fix/B4_bug_report.md` | B4 | BUG-421 appended (table + index row) |
| `review/impl_2026-12-21/bug_fix/B4_fix_plan_summary.md` | B4 | this file |
| `verification/tests/unit/tb_pwr_b4.sv`, `verification/tests/unit/tb_wprot_b4.sv` | B4 | new unit TBs |
| `verification/tests/system/tb_sys_b4_cfg.sv` | B4 | new system TB (build `+define+SAF_MASK_N=1`) |
| `verification/env/run_regression.py` | shared | one block `# --- impl-2026-12-21 B4 begin/end ---` at the end of TESTS: pwr_b4_trcvlvl, pwr_b4_refuse, pwr_b4_stopack_tx, pwr_b4_stopack_pn, pwr_b4_pnstop, wprot_b4_initbits |
| `verification/sim/...` | generated | run folders of the flows (untracked) |

Planned phase-B files outside B4 ownership: `rtl/m_canfd_mram.sv` (B2) only if D13 registers o_mram_req/o_mram_be;
`rtl/m_canfd_rxh.sv` (B2) only if D6 picks option b/c. Verification env (Verilator `-Werror-USERERROR`, lint configs,
dead_reg_check flips) for D7.

## 6. How to rerun

- Unit: `wsl.exe -d Ubuntu-24.04 -u root --exec sh -c 'cd /mnt/c/.../wt/B4/016_CAN_Controller && VERILATOR=/opt/verilator-5.054/bin/verilator_bin VERILATOR_ROOT=/opt/verilator-5.054/share/verilator python3 verification/env/run_regression.py pwr_b4_trcvlvl pwr_b4_refuse pwr_b4_stopack_tx pwr_b4_stopack_pn pwr_b4_pnstop wprot_b4_initbits'`
- System: same prefix, `python3 verification/env/run_system.py tb_sys_b4_cfg +define+SAF_MASK_N=1` (positive control of B4-407: `+define+SAF_MASK_N=35`).
- Structural (Windows): `OSS_CAD_SUITE=C:/AIUsage/shared/eda/oss-cad-suite-20261220/oss-cad-suite python review/impl_2026-12-21/bug_fix/check_b4_structural.py <elab_illegal|feat_removal|saf_level|regpar_scope|readme_status|output_regs|sva006>`

Not run in phase A: lint after change (no change), the full 50-test regression with the new block (only the 6 new tests were run),
a synthesis dead-flop report (BUG-412/TS question), a CDC tool (BUG-420), the yosys output-cone check (BUG-419).

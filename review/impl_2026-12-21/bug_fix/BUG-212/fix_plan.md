# Fix plan - BUG-212 (F-38) Automatic enable of the Message RAM watchdog has no effect

Planned together with the new bug BUG-218 (same instance, same lines of `m_canfd_top`).

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_mram.sv:227`: `w_wdt_active = (PARA_CANFD_SAF_WDT_EN == 1) & i_wdt_en`; `rtl/m_canfd_top.sv:2083` drives `i_wdt_en` with the register bit `w_cfd_mram_wdt_wdt_en` only. The automatic run-enable (`PARA_CANFD_SAF_AUTO_MASK[1] & ~auto_off`, HDS 18.3.3) is applied for bits 4, 8, 9 in the top (`top:2492,2537,2540`) and for the status flags inside `m_canfd_safe` (`safe:176-189`), but not for the watchdog itself: with AUTO_MASK[1] = 1 and `wdt_en` = 0 the safety block reports the mechanism as enabled while the Message RAM watchdog never runs. |
| Reproduction | `b2_top_212` (`tb_b2_top`, CASE=212, `SAF_WDT_EN=1`, `SAF_LEVEL=0`, `SAF_AUTO_MASK=2`): after reset + 60 clocks `dut.u_mram.w_wdt_active` = 0 (expected 1). Run `BUG-212_before_1` (5.054 result recorded in `runs.json`). |
| Requirement clauses | REQ-SAFE-011 "a mechanism with its bit in AUTO_MASK has its run-time enable at 1 from reset release" - **covered**. HDS 18.3.3 "effective enable = enable bit OR (mask bit AND NOT auto_off)" - **covered** (applied at the consumer). `auto_off` = 1 returns to the register bit - covered by the same expression. Other AUTO_MASK bits whose consumer ignores the mask - **newly found, to confirm**: the top applies the mask for bits 4 (clk), 8 (txc), 9 (trg); for bits 0 (RAM ECC flags), 2 (REG parity), 3 (LOCK), 5 (CNT), 6 (FSM), 7 (E2E), 10..13 the consumers take `w_cfd_saf_ctrl_*_en` directly (grep of `top:2441` run-enable vector); only the flag qualification in `m_canfd_safe` uses the mask. These consumers are in batch B4 modules (`m_canfd_regpar`, `m_canfd_wprot`, `m_canfd_cdc`, ...) - flagged, not planned here. |
| Similar-bug sweep | `similar.txt` (`AUTO_MASK`, `_chk_en`): see the item above; the mram watchdog is the only B2 consumer. |
| Change | `m_canfd_top:2083`: `.i_wdt_en (w_cfd_mram_wdt_wdt_en \| (PARA_CANFD_SAF_AUTO_MASK[1] & ~w_cfd_saf_ctrl_auto_off))` (new wire `w_mram_wdt_run_en_bus`, same form as `top:2492`). BUG-218 part: `top:2041-2042` pass `LPARA_CANFD_SAF_BUILD[1]` / `[0]` instead of the raw `PARA_CANFD_SAF_WDT_EN` / `PARA_CANFD_SAF_RAM_EN`. |
| Side effects | (1) Builds with AUTO_MASK[1] = 1 now run the watchdog from reset: a slow Message RAM with a small default limit gets a timeout/ram_flt it did not get before - intended, document. (2) BUG-218 part: SAF_LEVEL 1/2 builds gain the watchdog and ECC flag logic in `m_canfd_mram` (area +, intended by section 8). |
| Behavior choices for the engineer | None for 212 (the HDS rule is explicit). The other AUTO_MASK consumers (B4) need a separate decision by B4. |
| Documents | HDS 18.3.3 table row "Message RAM watchdog: consumer `m_canfd_mram`, run enable = `wdt_en` OR auto"; section 8 derived parameter table "u_mram uses LPARA_CANFD_SAF_BUILD[1:0]". Bug report. |
| Stimulus / oracle / coverage | `verification/tests/unit/tb_b2_top.sv` CASES 212, 218. |
| Testcases (<= 5) | 1 `b2_top_212` fail-before/pass-after; 2 `b2_top_218` (LEVEL 1 build); 3 `tb_sys_saf_*` system safety test with SAF_LEVEL 2 (`saf2` config); 4 lint `saf1`, `saf2`, `full`. |
| Files to change | `rtl/m_canfd_top.sv` (**outside B2 modules, owned by B4**: lines 2041-2042, 2083); HDS 18.3.3, section 8; bug report. No change in `m_canfd_mram.sv`. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL as planned (no option); new bug BUG-218 Fix RTL.

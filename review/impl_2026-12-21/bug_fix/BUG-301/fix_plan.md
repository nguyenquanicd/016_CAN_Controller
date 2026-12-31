# Fix plan - BUG-301

Review ID PB-42, severity Critical. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log`, `command_before_*.json`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL ed45112 with Verilator 5.054: `tt_b3_halfstep` (TT_EN=1, L2=1, seed 1) FAIL, run ID `BUG-301_before_v54` (checker: "error -1: offset 8fe8 after the reference, expected 0fe8 (step 0)"; errors +5 and -5 give the expected +3 and -2); the Verilator 5.020 run `BUG-301_before_1` (same checker messages) is superseded. |
| Root cause | `rtl/m_canfd_tt.sv:460-461`: `w_offset_step = {err[15], (err[15:1] + 15'(err[0]))}` adds the rounding bit in 15 bits; for err = 0xFFFF the sum 0x7FFF + 1 wraps to 0 and the sign bit stays 1, so the step is 0x8000 (-32768) instead of 0. Only err = 0xFFFF is affected (the only value whose 15-bit sum overflows). |
| Requirement clauses | HDS 10.13.8 / REQ-TT-012 / DEC-099: (1) signed modulo-16 error `target - offset` - covered, correct (line 458); (2) step = asr(err,1) + err[0], odd values toward +inf (+5 -> +3, -5 -> -2) - covered: -1 wrong, +5/-5 right; (3) result wraps modulo 2^16 - covered (line 832); (4) first reference and Disc reference align directly - out of scope of the fix, already right (line 829-830, checked by the test: first reference aligns); (5) half-step fixed, not a CSR - not affected; (6) qgtp - not affected. |
| Similar-bug sweep | `similar` `\[15:1\]|>>>|...` (similar.txt): m_canfd_tt.sv:461 = this bug; m_canfd_wprot.sv:234 `w_pwdata_sel[15:1]` = not a defect (a bit-field concatenation of the write data, no arithmetic). No other half-step or shift-and-round arithmetic in rtl/. |
| Change | One line, `m_canfd_tt.sv:460-461`: `assign w_offset_step = {w_offset_err[15], w_offset_err[15:1]} + 16'(w_offset_err[0]);` (16-bit sum: asr then add the low bit). Exhaustive by hand: 0xFFFF -> 0x0000, 0x0005 -> 0x0003, 0xFFFB -> 0xFFFE, 0x7FFF -> 0x4000, 0x8000 -> 0xC000: no overflow for any of the 65536 values because asr(err) is in [-16384, 16383]. |
| Touched signals | `w_offset_step` only (xref.txt: decl :311, assign :460, single reader :832). Parameter branch: used only inside `if (PARA_CANFD_TT_L2_EN == 32'd1)` (:828); in level 1 the net is unused (unchanged lint status). |
| Side effects | None on other values (identical result for every err except 0xFFFF). Risk low. |
| Behavior choices for the engineer | None. |
| Documents | HDS 10.13.8 already gives the intended formula; no text change. Bug report Evidence/Resolution. README: no TT text. |
| Stimulus / oracle / coverage | New unit test `tt_b3_halfstep` (tb_tt_b3.sv CASE 1). Suggested SVA for phase B (optional): `w_offset_step == 16'($signed(w_offset_err) >>> 1) + 16'(w_offset_err[0])`. |
| Testcases (<= 5) | 1 `tt_b3_halfstep` (L2=1) fail-before/pass-after; 2 `tt_extsync` and 3 `tt_extsync_off` (neighbour: level-2/EXTSYNC global time); 4 `tt_b3_gte_lvl` (L2 receive path). |
| Lint configurations | `tt`, `tt_extsync` (level 2 built); `full` (TT off) for no-change. |
| Files to change | `rtl/m_canfd_tt.sv` (B3), bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).

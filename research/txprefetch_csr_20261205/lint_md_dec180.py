"""DEC-180: close L-05 and L-07 in spec/VLSIT_CAN_FD_CONTROLLER_LINT.md and add section 9.
Usage: python lint_md_dec180.py spec/VLSIT_CAN_FD_CONTROLLER_LINT.md TESTS_ROW_TEXT"""
import sys

p, tests = sys.argv[1], sys.argv[2]
s = open(p, encoding='utf-8').read()


def rep(a, b):
    global s
    assert s.count(a) == 1, a[:70]
    s = s.replace(a, b)


rep("  With the waiver file, every one of the 26 lint runs leaves only the 4 warnings of the open items L-05 and L-07, and 0 errors.",
    "  With the waiver file, every one of the 26 lint runs left only the 4 warnings of the open items L-05 and L-07, and 0 errors.\n"
    "- **Open items closed on 2026-12-05 (DEC-180, section 9):** the parameter of L-07 and the three CSR fields of L-05 were removed. "
    "With the waiver file all 26 lint runs now give 0 warnings and 0 errors.")
rep("- **Items that need a decision (not a lint formality):**", "- **Items that needed a decision (not a lint formality; all closed, sections 8 and 9):**")
rep("| OPEN, designer decision | L-05, L-07 | 4 |", "| OPEN, designer decision | L-05, L-07 (closed by DEC-180: cause removed) | 4 |")
rep("1. Decide L-07 (`PARA_CANFD_TX_PREFETCH`) and L-05 (three CSR fields). Both are gaps between the specification and the function, not lint style.",
    "1. ~~Decide L-07 (`PARA_CANFD_TX_PREFETCH`) and L-05 (three CSR fields)~~: done, both removed (DEC-180, section 9).")
rep("- L-07: which commit mode the RTL implements was not analysed.",
    "- L-07: analysed in section 9 (one commit mode, scan after the result).")
rep("| L-05 | OPEN | Not waived: `cfd_pn_cfg.pn_err_ign`, `cfd_tt_cfg.eecs`, `cfd_tt_cfg.l2_sel` |",
    "| L-05 | OPEN, then removed | Not waived: `cfd_pn_cfg.pn_err_ign`, `cfd_tt_cfg.eecs`, `cfd_tt_cfg.l2_sel`. Fields removed by DEC-180 (section 9) |")
rep("| L-07 | OPEN | Not waived: `PARA_CANFD_TX_PREFETCH` |",
    "| L-07 | OPEN, then removed | Not waived: `PARA_CANFD_TX_PREFETCH`. Parameter removed by DEC-180 (section 9) |")
rep("- Exit 1 while L-05 and L-07 are open.", "- Exit 1 while L-05 and L-07 were open; exit 0 since DEC-180 (section 9).")

sec9 = """## 9. Removal of L-05 and L-07 (DEC-180, 2026-12-05)

The designer's order of 2026-12-05 was "1. remove the parameter, fix the HDS; 2. update the CSR, remove the unused fields". The originals and all evidence are in [`research/txprefetch_csr_20261205/`](../research/txprefetch_csr_20261205/).

### 9.1 What changed

| ID | Change |
|---|---|
| L-07 | `PARA_CANFD_TX_PREFETCH` removed from `m_canfd_txh` and `m_canfd_top` (declaration and override). The RTL has one Tx transfer register and one commit mode. After the result of a frame (sent, error, cancellation) the handler scans and fetches the next winner. After a lost arbitration it offers the same frame again (state RESULT of `m_canfd_txh`). The HDS was rewritten to this mode: REQ-MSG-016, 10.12.3, 10.12.5, WF-047 (figure redrawn), TEST-046, SVA-019, COV-010, ASM-014. The parameter-table row was deleted and DEC-027 is marked superseded |
| L-05 | `cfd_pn_cfg.pn_err_ign` [1], `cfd_tt_cfg.eecs` [7] and `cfd_tt_cfg.l2_sel` [6] are now reserved (read 0, write ignored), in the workbook and in `regs_canfd.json`. The descriptions that named them were corrected: `cfd_tt_clk.ecs`, `cfd_tt_clk.sgt`, `cfd_feat0.tt_l2_en`, and the HDS text of 10.15.6, WF-068 and ASM-019. `rtl/csr/m_vlsit_csr_canfd.sv` was regenerated with APB-CSR-Generator commit 7230ab2 (version 3.5), 769 ports instead of 772. The three open pins were removed from `m_canfd_top` |

Generator choice: the generator of today (3.7, a5ec92e) changes the APB error and strobe logic (272 lines differ from the delivered block for the same workbook). Commit 7230ab2 reproduces the delivered block exactly, apart from the date line and the stride rename already recorded in DEC-162. It was therefore used for the change (`spec/csr/CSR_GENERATED.md`).

### 9.2 Checks

| Check | Result |
|---|---|
| Regeneration of the unchanged workbook with 7230ab2 | Same as the delivered `m_vlsit_csr_canfd.sv` except the date line and 4 stride constant names (DEC-162) |
| Regeneration of the edited workbook against the delivered block (`regen_new/diff_vs_old.txt`) | Only the date line and the lines of the three removed fields differ |
| Formal equivalence old/new `m_canfd_txh` (Yosys + slang, TXBUF_MAX 4) | 3181 of 3181 `$equiv` proven (119 s) |
| Formal equivalence old/new `m_vlsit_csr_canfd` (gold without the 3 output ports) | 10973 proven, 6 unproven: `w_cfd_pn_cfg_value[1]`, `w_cfd_tt_cfg_value[7:6]` and `w_rdata_nxt[1,6,7]`, the read data of the three bits that are now reserved (expected) |
| Lint matrix, 13 configurations x 2 branches, with the waiver file (`lint_with_waiver/`) | 26 of 26 runs: 0 warnings, 0 errors |
| slang, defaults (synthesis branch) and SAF_LEVEL 2 + SAF_DUP_EN 1 + TT_EN 1 | 0 errors, 0 warnings |
| RTL rule check, old vs new `m_canfd_txh` and `m_canfd_top` | Same 29 findings (only line numbers moved), no new finding |
| System tests (`tests.txt`, `tests_run.log`) | TESTS_ROW |

### 9.3 Not checked

- The full 59-build regression was not rerun. The change of `m_canfd_txh` is proven equivalent; the CSR change is limited to three read bits. The tests of 9.2 were run.
- No test checks the error counters during sleep. HDS 10.15.6 now states the behavior from reading the RTL only.
- HDS 10.12.6 and the WF-048 note still say "a failed attempt is an error or a lost arbitration". REQ-MSG-018 and the RTL do not count a lost arbitration. This inconsistency is older than DEC-180 and was not changed.

## Appendix A"""
rep("## Appendix A", sec9.replace('TESTS_ROW', tests))
open(p, 'w', encoding='utf-8', newline='\n').write(s)
print('ok')

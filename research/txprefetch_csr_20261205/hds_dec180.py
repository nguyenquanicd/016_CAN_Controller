"""DEC-180: HDS edits for the removal of PARA_CANFD_TX_PREFETCH (L-07) and of the CSR fields
cfd_pn_cfg.pn_err_ign, cfd_tt_cfg.eecs, cfd_tt_cfg.l2_sel (L-05). The HDS is CRLF.
Line changes: the parameter row (old line 1089) is deleted and the DEC-180 row is inserted after DEC-179,
so old lines 1090..1480 move up by one and the lines from 1481 on keep their number.
Usage: python hds_dec180.py spec/VLSIT_CAN_FD_CONTROLLER_HDS.md"""
import sys

p = sys.argv[1]
L = open(p, 'rb').read().decode('utf-8').split('\r\n')


def line(n, start):
    assert L[n - 1].startswith(start), (n, L[n - 1][:80])
    return n - 1


def sub(n, old, new):
    i = n - 1
    assert L[i].count(old) == 1, (n, old[:60], L[i][:80])
    L[i] = L[i].replace(old, new)


L[line(225, '| REQ-MSG-016 |')] = (
    "| REQ-MSG-016 | The handler shall hold the selected frame in one Tx transfer register. After the result of a frame "
    "(sent, protocol error, cancellation or Message RAM fault) it shall scan the candidates and fetch the winner; after a "
    "lost arbitration it shall offer the same frame again without a new scan. When the budget of 10.12.5 holds, the next "
    "frame shall be offered to the frame engine before the end of the intermission. | Section 10.12.5; DEC-027; DEC-180 "
    "| CFG-FULL | Simulation, assertion SVA-019 |")
L[line(1379, '| WF-047 |')] = (
    "| WF-047 | OP-001 Transmit commit point: scan and fetch after the result of the frame | Corner | frame on the bus, "
    "result, scan and fetch, requests | figures/wf_047.svg | 2026-11-06 (user request: deeper analysis of the transmit "
    "path); redrawn 2026-12-05 for the single commit mode (DEC-180) |")
L[line(1540, '- WF-047:')] = (
    "- WF-047: One cell is a field of the bus (not to scale). The handler has one Tx transfer register. The result of the "
    "frame on the bus is known at the last bit of EOF; then the handler scans the candidates and fetches the winner in the "
    "intermission, so a request that arrives before the end of EOF still competes, also a late one. Scan, fetch and "
    "crossing must fit in the three intermission bits for the frame to start at the first possible SOF (section 10.12.5). "
    "A request that arrives after the choice waits for the frame after.")
sub(1561, "with pn_err_ign the error counters do not change in sleep.",
    "the error counters are not frozen in sleep (no register selects it, DEC-180).")
sub(2138, "Its request beats any other candidate, whatever the identifier or PRIO. The express buffer may also take over a "
    "choice that was already made: the normal choice is frozen at the start of EOF (10.12.5), the express buffer can "
    "still win until the **start of the first intermission bit**, because only its own fetch must then fit into the "
    "three intermission bits (budget in 10.12.5). A request of the express buffer that comes later waits for the next "
    "frame.",
    "Its request beats any other candidate, whatever the identifier or PRIO, in every scan of 10.12.5. It does not take "
    "over a frame that the handler has already selected: a request of the express buffer that comes after the choice "
    "waits for the next scan, which follows the result of the selected frame (DEC-180).")
sub(2147, "Lost arbitration or CAN protocol error: the request stays set, the buffer competes again, and its retry "
    "counter counts (10.12.6).",
    "CAN protocol error: the request stays set, the buffer competes again in the next scan, and its retry counter counts "
    "(10.12.6). Lost arbitration: the same frame is offered again without a new scan, and the retry counter does not "
    "count (REQ-MSG-018).")
i = line(2149, 'The **commit point** is chosen by')
assert L[i + 1] == '' and L[i + 2].startswith('| `PARA_CANFD_TX_PREFETCH`') and L[i + 3].startswith('|---')
assert L[i + 4].startswith('| 1 (default)') and L[i + 5].startswith('| 0 |') and L[i + 6] == ''
assert L[i + 7].startswith('The budget of the re-scan mode:')
L[i:i + 8] = [
    "The **commit point** (DEC-027, DEC-180): the handler has one Tx transfer register (up to 18 words) and one commit "
    "mode.",
    "",
    "| Event | What the handler does | A request that arrives later |",
    "|---|---|---|",
    "| Result: sent, protocol error, cancellation or Message RAM fault | Goes back to idle, scans all candidates (express "
    "first, then the key of 10.12.3), fetches the winner into the transfer register and offers the frame to "
    "`m_canfd_bsp` through CDC-006 | Competes if it is set before the scan has chosen the winner (WF-047) |",
    "| Lost arbitration | Offers the same frame again without a new scan | Waits until the held frame is sent, fails "
    "with an error or is cancelled |",
    "",
    "The result of a successful frame comes at the last bit of EOF (`w_tx_end_good` of `m_canfd_bsp`), so scan, fetch "
    "and crossing run in the intermission. The time `n_buf + words x (2 + W) + 12` clocks must fit in the three "
    "intermission bits for the next frame to start at the first possible SOF (`m_canfd_bsp` takes an offered frame in bus "
    "idle, integration, intermission or suspend); if it does not fit, the frame starts later "
    "(at bus idle or after the frame of another node), which costs bus access but breaks no protocol rule. With 32 "
    "buffers, 18 words and W = 3 the need is 134 BUS clocks; at 1 Mbit/s the three bits are 300 clocks at 100 MHz "
    "(margin 166), 150 at 50 MHz (margin 16), 75 at 25 MHz (not enough). The model computes these numbers.",
]
# The block above has the same number of lines as before (8), so the line numbers below are unchanged.
sub(2201, "TEST-046 checks the commit point in both modes with early, freeze and late requests and with the express "
    "buffer.",
    "TEST-046 checks the commit point with early and late requests, with requests after the choice, after a lost "
    "arbitration and with the express buffer.")
sub(2201, "SVA-019 checks that no frame starts later than the intermission when a frozen candidate exists.",
    "SVA-019 checks that the next frame is offered before the end of the intermission when a candidate exists and the "
    "budget holds.")
sub(2475, "In sleep the node does not count errors (`pn_err_ign` of `cfd_pn_cfg` set): the error counters keep their "
    "value; a frame error counter",
    "No register selects the error handling in sleep (the field `pn_err_ign` was removed, DEC-180). By reading of the "
    "RTL the error counters count as in a listening node: the silent state (`i_pwr_silent` of `m_canfd_bsp`) blocks only "
    "the bus driver and the delivery of received frames, not the error events; no test checks this. A frame error counter")
sub(2681, "| cfd_pn_cfg.pn_on, pn_err_ign | control out | m_canfd_pn global enable and error handling (CDC-003) |",
    "| cfd_pn_cfg.pn_on | control out | m_canfd_pn global enable (CDC-003) |")
L[line(3667, '| TEST-046 |')] = (
    "| TEST-046 | REQ-MSG-016 | Requests that arrive early, late in the frame and after the choice, after a sent frame "
    "and after a lost arbitration, with RAM wait states 0 to 7 and 32 buffers (WF-047) | The winner as in the table of "
    "10.12.5; the frame starts in time when the budget formula holds | Directed, random | CFG-FULL |")
L[line(3784, '| SVA-019 |')] = (
    "| SVA-019 | When a candidate exists at the result of a frame and the budget of 10.12.5 holds, the next frame is "
    "offered to the frame engine before the end of the intermission | REQ-MSG-016 | Verification | No failure |")
sub(3799, "both commit modes with early, freeze and late requests",
    "the commit point with early, late and after-choice requests and after a lost arbitration")
sub(4437, "| Section 10.12.5, section 8 | Decided |",
    "| Section 10.12.5, section 8 | Superseded by DEC-180 (2026-12-05): one mode, scan after the result; the parameter "
    "was removed |")
L[line(4529, '| ASM-014 |')] = (
    "| ASM-014 | Assumption | The PRIO field has 5 bits (32 levels) (author's detail); the express buffer does not take "
    "over a selected frame (DEC-180) | DEC-031 | Open, to be confirmed |")
sub(4534, "and does not count errors (`pn_err_ign`);",
    "and does not freeze the error counters (no register selects it, DEC-180);")

# Delete the parameter row, then insert DEC-180 after DEC-179
i = line(1089, '| PARA_CANFD_TX_PREFETCH |')
del L[i]
j = [k for k, x in enumerate(L) if x.startswith('| DEC-179 |')]
assert len(j) == 1 and j[0] == 1478 and not any(x.startswith('| DEC-180 |') for x in L)
L.insert(1479, (
    "| DEC-180 | Decision | Removal of the two open lint items of DEC-179 (designer's order 2026-12-05: \"1. remove the "
    "parameter, fix the HDS; 2. update the CSR, remove the unused fields\"). (L-07) `PARA_CANFD_TX_PREFETCH` was declared "
    "in `m_canfd_top` and `m_canfd_txh` but read nowhere. The RTL has one Tx transfer register and one commit mode: after "
    "the result of a frame the handler scans and fetches the next winner; after a lost arbitration it offers the same "
    "frame again (`m_canfd_txh` state RESULT). The parameter was removed from both modules, and the HDS describes this mode "
    "in REQ-MSG-016, 10.12.3 (express buffer), 10.12.5 (result step and commit table), WF-047, TEST-046, SVA-019, COV-010 "
    "and ASM-014; DEC-027 is superseded. The prefetch mode (second transfer register) does not exist. (L-05) The CSR "
    "fields `cfd_pn_cfg.pn_err_ign` [1], `cfd_tt_cfg.eecs` [7] and `cfd_tt_cfg.l2_sel` [6] had no consumer; they are now "
    "reserved (read 0, write ignored). Behavior kept: TTCAN level 2 is selected at build time by `PARA_CANFD_TT_L2_EN` "
    "(shown in `cfd_feat0.tt_l2_en`); the commands `cfd_tt_clk.ecs` and `.sgt` act when `PARA_CANFD_TT_EXTSYNC_EN` is "
    "built, without a role or enable check (descriptions corrected); no register freezes the error counters in sleep "
    "(10.15.6 text, WF-068 note and ASM-019 corrected). The workbook `spec/CAN_FD_Controller_CSR.xlsx` and "
    "`spec/regs_canfd.json` were edited (`research/txprefetch_csr_20261205/csr_remove_fields.py`) and "
    "`rtl/csr/m_vlsit_csr_canfd.sv` regenerated with APB-CSR-Generator commit 7230ab2 (version 3.5, the version that "
    "reproduces the block of 2026-11-11); 769 ports instead of 772; the three open pins were removed from `m_canfd_top`. "
    "Checks: see `spec/VLSIT_CAN_FD_CONTROLLER_LINT.md` section 9. | `rtl/m_canfd_txh.sv`, `rtl/m_canfd_top.sv`, "
    "`rtl/csr/m_vlsit_csr_canfd.sv`, `spec/csr/CSR_GENERATED.md` (originals in "
    "`research/txprefetch_csr_20261205/orig/`); DEC-027; DEC-114; DEC-179 | Done |"))
open(p, 'wb').write('\r\n'.join(L).encode('utf-8'))
print('ok', len(L))

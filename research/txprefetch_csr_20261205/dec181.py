"""DEC-181: a lost arbitration is re-arbitration, not a retransmission (ISO 11898-1:2024 5.14, 6.5.3);
dar keeps stopping every further attempt, also after a lost arbitration (designer's choice A, 2026-12-06).
Edits the HDS (CRLF), the CSR workbook, regs_canfd.json and the WF-048 note of can_tx_waves.py.
The DEC-181 row is inserted after DEC-180 (line 1481); HDS citations >= 1481 must then be shifted by +1.
Usage: python dec181.py   (run from the IP folder)"""
import json
import openpyxl

HDS = 'spec/VLSIT_CAN_FD_CONTROLLER_HDS.md'
L = open(HDS, 'rb').read().decode('utf-8').split('\r\n')


def sub(n, old, new):
    i = n - 1
    assert L[i].count(old) == 1, (n, old[:60], L[i][:80])
    L[i] = L[i].replace(old, new)


NOARB = ('a CAN protocol error; a lost arbitration is re-arbitration and is not counted, '
         'ISO 11898-1:2024 6.5.3')
sub(1541, "Every failed attempt (error or lost arbitration) leaves the request set;",
    "Every failed attempt (%s) leaves the request set;" % NOARB)
sub(2160, "Encodings 1–6 need at most four bits; code 0 can use the full 0–255 global limit.",
    "Encodings 1–6 need at most four bits; code 0 can use the full 0–255 global limit. `dar` = 1 stops every further "
    "attempt of the frame, also after a lost arbitration: after a lost arbitration the request is cleared and reported in "
    "`cfd_txb_cdone` only; after an error it is also reported in `cfd_txb_fail`. This is a design choice (DEC-181), the "
    "same as the single-shot mode of common CAN controllers. ISO 11898-1:2024 6.5.3 does not call the restart after a "
    "lost arbitration a retransmission, so a strict reading would let the frame re-arbitrate; the RTL field RTL = 1 "
    "(single shot per buffer) follows that reading and re-arbitrates.")
sub(2169, "A failed attempt is an error or a lost arbitration.",
    "A failed attempt is a CAN protocol error (bit, stuff, form, CRC or acknowledge error). A lost arbitration is not a "
    "failed attempt: the frame re-arbitrates and the counter of the buffer keeps its value (ISO 11898-1:2024 5.14 and "
    "6.5.3; REQ-MSG-018).")
sub(3666, "| Each buffer is cancelled and failed after its own limit; unlimited at 7; the counters survive the interleaving |",
    "| Each buffer is cancelled and failed after its own limit; unlimited at 7; the counters survive the interleaving; a "
    "lost arbitration does not change the counter; with `dar` a lost arbitration cancels the buffer (`cfd_txb_cdone`) "
    "without `cfd_txb_fail` |")
assert L[1479].startswith('| DEC-180 |') and not any(x.startswith('| DEC-181 |') for x in L)
L.insert(1480, (
    "| DEC-181 | Decision | Lost arbitration and the retransmission limit (designer's choice 2026-12-06: option A). "
    "ISO 11898-1:2024 5.14 and 6.5.3: the restart after a lost arbitration is re-arbitration, not a retransmission, and "
    "the retransmission counter counts only attempts that failed for another reason. REQ-MSG-018 and the RTL "
    "(`m_canfd_txh`, state RESULT, arbitration-loss branch) already follow this; 10.12.6, the WF-048 note, TEST-045 and "
    "the workbook description of `cfd_txr_cfg.retry_max` said that a lost arbitration counts, and were corrected. The "
    "`retry_max` description also said that its counter restarts when another buffer is selected; the RTL keeps one "
    "counter per buffer (10.12.6), corrected. `cfd_ctrl.dar` keeps stopping every further attempt, also after a lost "
    "arbitration (cancelled, `cfd_txb_cdone` only; after an error also `cfd_txb_fail`): a design choice like the "
    "single-shot mode of common controllers, written in 10.12.6 and in the `dar` description. No RTL change; the "
    "register block is unchanged (description text only). | 10.12.6; WF-048; TEST-045; REQ-MSG-018; "
    "`spec/CAN_FD_Controller_CSR.xlsx`; `spec/regs_canfd.json`; `research/txprefetch_csr_20261205/dec181.py` | Done |"))
open(HDS, 'wb').write('\r\n'.join(L).encode('utf-8'))

RETRY = ('Global retransmission limit. The number of retransmissions that are allowed after a failed attempt (a CAN protocol '
         'error; a lost arbitration is re-arbitration and is not counted) for a buffer whose element has RTL = 0; when the '
         'failed attempts exceed it, the buffer is cancelled and reported as failed.\n\n'
         'Usage: software writes it before it requests transmissions; each buffer has its own counter, which keeps its '
         'value while other buffers are sent and restarts after a success, a cancellation or the limit.\n\n'
         'Values:\n0x00 unlimited retransmissions (CAN rule, reset value);\n0x01 to 0xFF number of retransmissions.\n\n'
         'Unit: retransmissions.\n\n'
         'Limits: The global bit dar of cfd_ctrl (single shot) has priority over this value..')
DAR = ('Disable automatic retransmission. A frame that lost arbitration or failed is not sent again (single shot). After a '
       'lost arbitration the buffer is reported as cancelled (cfd_txb_cdone); after an error also as failed (cfd_txb_fail). '
       'Stopping after a lost arbitration is a design choice (DEC-181).\n\n'
       'Usage: software writes it only while INIT = 1 and CCE = 1; a write in another state is ignored.\n\n'
       'Values:\n0x0 a failed frame is sent again;\n0x1 single shot.\n\nUnit: none.\n\nLimits: none.')
wb = openpyxl.load_workbook('spec/CAN_FD_Controller_CSR.xlsx')
ws = wb['CSR']
assert ws['C443'].value == 'retry_max' and ws['C74'].value == 'dar'
ws['G443'].value, ws['G74'].value = RETRY, DAR
wb.save('spec/CAN_FD_Controller_CSR.xlsx')

JS = 'spec/regs_canfd.json'
d = json.loads(open(JS, 'rb').read().decode('utf-8'))
n = 0
for reg in d['registers']:
    for f in reg['fields']:
        if (reg['name'], f['name']) == ('cfd_txr_cfg', 'retry_max'):
            f['description'] = RETRY; n += 1
        if (reg['name'], f['name']) == ('cfd_ctrl', 'dar'):
            f['description'] = DAR; n += 1
assert n == 2, n
open(JS, 'wb').write(json.dumps(d, indent=2).replace('\n', '\r\n').encode('utf-8'))

P = 'verification/models/can_tx_waves.py'
s = open(P, 'rb').read().decode('utf-8')
a = 'Every failed attempt (error or lost arbitration) leaves the request set;'
assert s.count(a) == 1
open(P, 'wb').write(s.replace(a, 'Every failed attempt (%s) leaves the request set;' % NOARB).encode('utf-8'))
print('ok')

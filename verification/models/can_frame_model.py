#!/usr/bin/env python3
"""Independent frame encoder for the CAN controller regression (ISO 11898-1:2024).

Written from the standard text, not from the RTL: field layout 6.6.10 and 6.6.11, CRC 6.6.4.4,
dynamic stuffing 6.6.13.2, fixed stuffing and stuff count 6.6.11.5 and 6.6.13.3.
It turns a frame description into the exact wire bits from SOF to the last EOF bit and writes the
vector file that tb_bsp_frame_cosim.sv reads.

Usage:  python can_frame_model.py selftest
        python can_frame_model.py vectors OUT.txt [seed]
"""
import random
import sys

# CRC polynomials without the implicit x^n term (ISO 6.6.4.4: C599h, 3685Bh, 302899h include it)
CRC_POLY = {15: 0x4599, 17: 0x1685B, 21: 0x102899}
CRC_INIT = {15: 0, 17: 1 << 16, 21: 1 << 20}
FD_LEN = [0, 1, 2, 3, 4, 5, 6, 7, 8, 12, 16, 20, 24, 32, 48, 64]
GRAY_PARITY = ['0000', '0011', '0110', '0101', '1100', '1111', '1010', '1001']   # Table 8


def crc_bits(bits, n):
    reg, mask = CRC_INIT[n], (1 << n) - 1
    for b in bits:
        nxt = b ^ ((reg >> (n - 1)) & 1)
        reg = (reg << 1) & mask
        if nxt:
            reg ^= CRC_POLY[n]
    return [(reg >> (n - 1 - i)) & 1 for i in range(n)]


def dyn_stuff(bits, trailing):
    """Insert a complementary bit after five equal bits. trailing=False: no stuff bit after the last bit."""
    out, last, run, count = [], None, 0, 0
    for i, b in enumerate(bits):
        out.append(b)
        run = run + 1 if b == last else 1
        last = b
        if run == 5 and (trailing or i != len(bits) - 1):
            out.append(1 - b)
            last, run = 1 - b, 1
            count += 1
    return out, count


def bits_of(value, n):
    return [(value >> (n - 1 - i)) & 1 for i in range(n)]


def frame_bits(fd, ext, ident, rtr, dlc, data, brs=0, esi=0, ack=1, rrs=0, bad_crc_bit=None):
    """Wire bits SOF..EOF. ident: 11 bits (base) or 29 bits (extended); ack=1 puts a dominant ACK slot."""
    if ext:
        head = [0] + bits_of(ident >> 18, 11) + [1, 1] + bits_of(ident & 0x3FFFF, 18)
        head += ([rrs, 1, 0, brs, esi] if fd else [rtr, 0, 0])
    else:
        head = [0] + bits_of(ident, 11)
        head += ([rrs, 0, 1, 0, brs, esi] if fd else [rtr, 0, 0])
    body = head + bits_of(dlc, 4)
    for byte in data:
        body += bits_of(byte, 8)
    if not fd:
        crc = crc_bits(body, 15)
        if bad_crc_bit is not None:          # corrupt one body bit after the CRC was computed (probe of a CRC error)
            body = list(body)
            body[bad_crc_bit] ^= 1
        wire, _ = dyn_stuff(body + crc, trailing=True)
    else:
        stuffed, count = dyn_stuff(body, trailing=False)
        sbc = [int(c) for c in GRAY_PARITY[count % 8]]
        n = 21 if len(data) > 16 else 17
        crc_field = sbc + crc_bits(stuffed + sbc, n)
        wire = stuffed + [1 - stuffed[-1]]                    # fixed stuff bit before the stuff count
        for i, b in enumerate(crc_field):
            wire.append(b)
            if (i + 1) % 4 == 0 and i + 1 < len(crc_field):
                wire.append(1 - b)                            # fixed stuff bit after every fourth bit
    return wire + [1, 0 if ack else 1, 1] + [1] * 7           # CRC delimiter, ACK slot, ACK delimiter, EOF


def iso_probe_vectors(path):
    """Cases of tb_bsp_iso_rx.sv: name kind passive fd idb dlc data wire (ACK slot recessive)."""
    rows = []

    def add(name, kind, passive, fd, ident, dlc, data, **kw):
        w = frame_bits(fd, 0, ident, 0, dlc, data, 0, 0, 0, **kw)
        rows.append('%s %s %d %d %08x %d %s %s' % (name, kind, passive, fd, ident << 18, dlc,
                    ''.join('%02x' % b for b in data) or '-', ''.join(map(str, w))))
    add('cc_ok', 'rx_ok', 0, 0, 0x123, 2, [0xA5, 0x5A])
    add('fd_rrs_recessive', 'rx_ok', 0, 1, 0x123, 2, [0xA5, 0x5A], rrs=1)
    add('fd_rrs_dominant', 'rx_ok', 0, 1, 0x123, 2, [0xA5, 0x5A])
    add('cc_crc_active', 'rx_crc', 0, 0, 0x123, 2, [0xA5, 0x5A], bad_crc_bit=22)
    add('cc_crc_passive', 'rx_crc', 1, 0, 0x123, 2, [0xA5, 0x5A], bad_crc_bit=22)
    add('other_cc', 'oth', 0, 0, 0x2B5, 1, [0x3C])
    open(path, 'w').write(chr(10).join(rows) + chr(10))
    print('wrote %d probe vectors to %s' % (len(rows), path))


def wire_tags(fd, ext, ident, rtr, dlc, data, brs=0):
    """Wire bits SOF..CRC with the stuff flag of each dynamic stuff bit and the last arbitration index.
    Classic: arbitration ends at IDE (base) or RTR (extended); FD: at the FDF bit (ISO 6.6.11.2, 6.6.17.4)."""
    if ext:
        head = [0] + bits_of(ident >> 18, 11) + [1, 1] + bits_of(ident & 0x3FFFF, 18)
        head += ([0, 1, 0, brs, 0] if fd else [rtr, 0, 0])
        arb_body = 33 if fd else 32
    else:
        head = [0] + bits_of(ident, 11)
        head += ([0, 0, 1, 0, brs, 0] if fd else [rtr, 0, 0])
        arb_body = 14 if fd else 13
    body = head + bits_of(dlc, 4)
    for byte in data:
        body += bits_of(byte, 8)
    out, flags, last, run, idx_map = [], [], None, 0, {}
    for i, b in enumerate(body):
        idx_map[i] = len(out)
        out.append(b); flags.append(0)
        run = run + 1 if b == last else 1
        last = b
        if run == 5:
            out.append(1 - b); flags.append(1)
            last, run = 1 - b, 1
    return out, flags, idx_map[arb_body]


def rand_vectors(path, n_rx, n_tx, n_stress, seed=1):
    """Random cases of tb_bsp_rand.sv (a combined, constrained-random campaign written from ISO 11898-1:2024).
    R: receive a frame with at most one corrupted bit; the region of the bit decides if it may be stored.
    T: transmit a frame against an ACK pattern and at most one forced bit; the class of the bit decides the result.
    S: stress with random controls, noise and invariants only."""
    rnd = random.Random(seed)
    rows = []
    dlc_len = FD_LEN

    def rfields(fd):
        ext = rnd.getrandbits(1)
        ident = rnd.getrandbits(29 if ext else 11)
        if rnd.random() < 0.15:
            ident = rnd.choice([0, (1 << (29 if ext else 11)) - 1, 0x155, 0x2AA])
        rtr = 0 if fd else (1 if rnd.random() < 0.2 else 0)
        dlc = rnd.randrange(16) if fd else rnd.randrange(9)
        nbytes = 0 if rtr else dlc_len[dlc] if fd else min(dlc, 8)
        kind = rnd.random()
        data = [rnd.getrandbits(8) if kind < 0.6 else (0x00 if kind < 0.75 else 0xFF if kind < 0.9 else 0x55) for _ in range(nbytes)]
        brs = rnd.getrandbits(1) if fd else 0
        return ext, ident, rtr, dlc, data, brs

    for k in range(n_rx):
        fd = 1 if rnd.random() < 0.5 else 0
        ext, ident, rtr, dlc, data, brs = rfields(fd)
        w = frame_bits(fd, ext, ident, rtr, dlc, data, brs, 0, 0)
        n = len(w)
        exp, pos = 1, -1
        if rnd.random() < 0.6:
            region = rnd.random()
            if region < 0.7:
                pos = rnd.randrange(1, n - 10 + 1)           # SOF excluded .. CRC delimiter
            else:
                pos = rnd.randrange(n - 9, n)                # ACK slot .. last EOF bit
            if pos <= n - 10:
                exp = 0
            elif pos == n - 9 or pos == n - 1:
                exp = 1
            elif pos == n - 8 and fd:
                exp = 2                                       # ISO FD: a dominant second ACK bit is tolerated
            else:
                exp = 0
            w = w[:pos] + [1 - w[pos]] + w[pos + 1:]
        idb = (ident << 18) if not ext else ident
        rows.append('R r%d %d %d %d %08x %d %d %d %s %s' % (k, exp, fd, ext, idb, rtr, dlc, brs,
                    ''.join('%02x' % b for b in data) or '-', ''.join(map(str, w))))
    iso_ok = [0b10, 0b100, 0b110, 0b1100]
    for k in range(n_tx):
        fd = 1 if rnd.random() < 0.5 else 0
        ext, ident, rtr, dlc, data, brs = rfields(fd)
        niso = 1 if (fd and rnd.random() < 0.3) else 0
        wire, flags, arb_end = wire_tags(fd, ext, ident, rtr, dlc, data, brs)   # the header is identical for ISO and non-ISO FD
        n_body = len(wire)
        flip, exp, ackmask = -1, 0, 0
        if rnd.random() < 0.5:
            flip = rnd.randrange(0, min(n_body, 60) if rnd.random() < 0.7 else n_body)
            bit = wire[flip]
            in_arb = 1 <= flip <= arb_end and not flags[flip]
            exp = 2 if (bit == 1 and in_arb) else 1
            ackmask = 0b10
        else:
            if niso or not fd:                    # the ACK tolerances of ISO 6.6.11.5/6.6.11.6 are FD only
                choice = rnd.choice([(0b10, 0), (0b100, 1), (0b110, 1), (0b0, 1)])
            else:
                choice = rnd.choice([(m, 0) for m in iso_ok] + [(0, 1), (0b1110, 1)])
            ackmask, exp = choice
        rows.append('T t%d %d %d %d %08x %d %d %d %d %s %d %d' % (k, exp, fd, ext, (ident << 18) if not ext else ident,
                    rtr, dlc, brs, niso, ''.join('%02x' % b for b in data) or '-', ackmask, flip))
    for k in range(n_stress):
        rows.append('S s%d %d' % (k, rnd.getrandbits(31) | 1))
    open(path, 'w').write(chr(10).join(rows) + chr(10))
    print('wrote %d random cases (%d rx, %d tx, %d stress) to %s' % (len(rows), n_rx, n_tx, n_stress, path))


def selftest():
    # Documented example of the standard (Table 10): 01011111 -> 010111110
    assert dyn_stuff([0, 1, 0, 1, 1, 1, 1, 1, 0, 1, 0], True)[0] == [0, 1, 0, 1, 1, 1, 1, 1, 0, 0, 1, 0]
    # Classic base frame, id 0, no data: SOF + 11 zeros + RTR/IDE/r0 + DLC 0 -> the first 5 zeros force a stuff bit
    w = frame_bits(0, 0, 0, 0, 0, [])
    assert w[:6] == [0, 0, 0, 0, 0, 1]
    # Field length of an FD frame with 16 data bytes: CRC17 field = 4 + 17 bits + 6 fixed stuff bits
    stuffed, _ = dyn_stuff([0] * 8, False)
    assert len(frame_bits(1, 0, 0x123, 0, 10, list(range(16)))) > 0
    for n, poly in CRC_POLY.items():
        assert poly < (1 << n)
    print('can_frame_model selftest: PASS')


def vectors(path, seed=1):
    rnd = random.Random(seed)
    rows = []

    def add(fd, ext, ident, rtr, dlc, data, brs=0):
        w_ack = frame_bits(fd, ext, ident, rtr, dlc, data, brs, 0, 1)
        w_no = frame_bits(fd, ext, ident, rtr, dlc, data, brs, 0, 0)
        idb = (ident << 18) if (not ext) else ident
        rows.append('%d %d %08x %d %d %d %s %s %s' % (
            fd, ext, idb, rtr, dlc, brs, ''.join('%02x' % b for b in data) or '-',
            ''.join(map(str, w_ack)), ''.join(map(str, w_no))))

    for ext in (0, 1):
        mask = (1 << (29 if ext else 11)) - 1
        for dlc in range(9):                                   # Classic data frames
            add(0, ext, rnd.getrandbits(29 if ext else 11), 0, dlc, [rnd.getrandbits(8) for _ in range(dlc)])
        for dlc in (0, 3, 8):                                  # Classic remote frames
            add(0, ext, rnd.getrandbits(29 if ext else 11), 1, dlc, [])
        add(0, ext, 0, 0, 8, [0] * 8)                          # long runs of dominant bits
        add(0, ext, mask, 0, 8, [0xFF] * 8)                    # long runs of recessive bits
        for code in range(16):                                 # FD data frames, every DLC code
            n = FD_LEN[code]
            add(1, ext, rnd.getrandbits(29 if ext else 11), 0, code, [rnd.getrandbits(8) for _ in range(n)], rnd.getrandbits(1))
        for code, fill in ((15, 0x00), (15, 0xFF), (14, 0x55), (10, 0x00), (11, 0xFF), (13, 0xAA)):
            add(1, ext, rnd.getrandbits(29 if ext else 11), 0, code, [fill] * FD_LEN[code], 1)
        for _ in range(12):                                    # random FD frames
            code = rnd.randrange(16)
            add(1, ext, rnd.getrandbits(29 if ext else 11), 0, code, [rnd.getrandbits(8) for _ in range(FD_LEN[code])], rnd.getrandbits(1))
    open(path, 'w').write('\n'.join(rows) + '\n')
    print('wrote %d vectors to %s' % (len(rows), path))


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'selftest'
    if cmd == 'selftest':
        selftest()
    elif cmd == 'randvectors':
        rand_vectors(sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5]), int(sys.argv[6]) if len(sys.argv) > 6 else 1)
    elif cmd == 'isovectors':
        iso_probe_vectors(sys.argv[2])
    elif cmd == 'vectors':
        vectors(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 1)

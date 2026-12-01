#!/usr/bin/env python3
# Project  : VLSIT common RTL library
# Function : independent calculator of the oscillator tolerance of ISO 11898-1:2024 section 7.3.6 and a boundary sweep
# Source   : REF-007 section 7.3.6, formulae (3) to (7) (TBD-030)
"""Oscillator tolerance df of a bit timing configuration and a sweep against the bit timing model.

df is the tolerance of one node around the nominal frequency (1 - df) * fnom <= fosc <= (1 + df) * fnom; two nodes may differ by
2 * df. The limits, for bit times in time quanta (tbit, Phase_Seg, SJW) and the prescalers m(N) and m(D):

  (3) df < SJW(N) / (2 * 10 * tbit(N))
  (4) df < min(PS1(N), PS2(N)) / (2 * (13 * tbit(N) - PS2(N)))
  (5) df < SJW(D) / (2 * 10 * tbit(D))
  (6) df < min(PS1(D), PS2(D)) / (2 * ((6 * tbit(D) - PS2(D)) * m(D)/m(N) + 7 * tbit(N)))
  (7) df < (SJW(D) - max(0, m(N)/m(D) - 1)) / (2 * ((2 * tbit(N) - PS2(N)) * m(N)/m(D) + PS2(D) + 4 * tbit(D)))

Classical CAN frames need (3) and (4); FD frames need (3) to (7). The configured SJW must not exceed min(PS1, PS2).
The calculator does not use the bit timing model. The sweep drives the model (can_bit_timing_model.py) with a transmitter whose
clock differs from the receiver by 2 * f * df, with a worst-case stuffed pattern, and counts the wrong samples.

Usage : python can_osc_tolerance.py selftest
        python can_osc_tolerance.py table
Exit  : 0 when every check passes, 1 otherwise.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import can_bit_timing_model as btm


class Seg:
    """One phase of the bit timing: prescaler m, Prop_Seg, Phase_Seg1, Phase_Seg2 and SJW, in time quanta."""

    def __init__(self, m, prop, ps1, ps2, sjw):
        assert m >= 1 and prop >= 1 and ps1 >= 1 and ps2 >= 1 and 1 <= sjw <= min(ps1, ps2)
        self.m, self.prop, self.ps1, self.ps2, self.sjw = m, prop, ps1, ps2, sjw

    @property
    def tbit(self):
        return 1 + self.prop + self.ps1 + self.ps2

    def cfg(self):
        return btm.Cfg(self.m, self.prop + self.ps1, self.ps2, self.sjw)


def limits(n, d=None):
    """The limits of the formulae (3) to (7); (5) to (7) only when the data phase d is given (FD)."""
    lim = {}
    lim[3] = n.sjw / (2.0 * 10 * n.tbit)
    lim[4] = min(n.ps1, n.ps2) / (2.0 * (13 * n.tbit - n.ps2))
    if d is not None:
        r_dn = d.m / n.m
        lim[5] = d.sjw / (2.0 * 10 * d.tbit)
        lim[6] = min(d.ps1, d.ps2) / (2.0 * ((6 * d.tbit - d.ps2) * r_dn + 7 * n.tbit))
        lim[7] = (d.sjw - max(0.0, n.m / d.m - 1)) / (2.0 * ((2 * n.tbit - n.ps2) * (n.m / d.m) + d.ps2 + 4 * d.tbit))
    return lim


def df_max(n, d=None):
    return min(limits(n, d).values())


def worst_pattern(nbits, rng):
    """A stuffed bit stream that starts with SOF and keeps the runs at the stuff limit of five as often as possible."""
    bits, level = [0], 0
    run = 1
    while len(bits) < nbits:
        want_run = 5 if rng.random() < 0.8 else rng.randint(1, 5)
        while run < want_run and len(bits) < nbits:
            bits.append(level)
            run += 1
        level ^= 1                                  # the edge (a stuff bit or a data change)
        bits.append(level)
        run = 1
    return bits[:nbits]


def run_phase(seg, rel_dev, bits, hs_first=True):
    """Receiver model with the configuration seg; the transmitter bit is (1 + rel_dev) times longer. Returns the wrong samples."""
    btl = btm.Btl(seg.cfg(), None)
    t_tx = seg.cfg().bit_clocks * (1.0 + rel_dev)
    lead = seg.cfg().bit_clocks * 3
    total = lead + int(t_tx * len(bits)) + seg.cfg().bit_clocks * 2
    got = []
    for c in range(total):
        k = int((c - lead) // t_tx) if c >= lead else -1
        rx = 1 if k < 0 or k >= len(bits) else bits[k]
        # hard synchronization only on the first edge (idle bus); afterwards resynchronization
        r = btl.step(rx, hard_sync_en=(c < lead + 2))
        if r['sample']:
            got.append(r['sample_val'])
    got = got[3:]                                   # the idle samples before SOF
    # align: the first dominant sample is the SOF
    while got and got[0] == 1:
        got = got[1:]
    n = min(len(got), len(bits))
    return sum(1 for i in range(n) if got[i] != bits[i]) + max(0, len(bits) - len(got))


def sweep_errors(seg, factor_of_df, df, nframes=6, seed=1):
    """Wrong samples with the transmitter at +/- 2 * df * factor against the receiver, worst-case patterns."""
    rng = random.Random(seed)
    err = 0
    for i in range(nframes):
        bits = worst_pattern(110, rng)
        for sign in (1, -1):
            err += run_phase(seg, sign * 2.0 * df * factor_of_df, bits)
    return err


def fd_frame(nseg, dseg, rng, ndata=64):
    """The bits of an FD frame with BRS: arbitration bits, FDF, res, BRS, the data phase, the CRC delimiter and a nominal tail.
    Returns the bits and the indexes of the BRS bit and of the CRC delimiter (the bits where the rate switches)."""
    arb = worst_pattern(20, rng)
    bits = arb + [1, 0]                              # FDF recessive, res dominant (an edge before the BRS bit)
    i_brs = len(bits)
    bits.append(1)                                   # BRS recessive: the rate switches at its sample point
    data = worst_pattern(ndata, rng)
    data[0] = 0                                      # ESI dominant: an edge at the end of the BRS bit
    bits += data
    i_crcdel = len(bits)
    bits.append(1)                                   # CRC delimiter: the rate switches back at its sample point
    bits += [0, 1, 0, 1, 0, 1, 0, 1]                 # ACK slot and the bits after it, alternating
    return bits, i_brs, i_crcdel


def run_fd(nseg, dseg, rel_dev, bits, i_brs, i_crcdel):
    """The receiver model with the nominal and data configuration; the transmitter clock differs by rel_dev. The bit time of the
    BRS bit is the nominal bit up to its sample point and the data Phase_Seg2 after it, that of the CRC delimiter the data bit up to its
    sample point and the nominal Phase_Seg2 after it. Returns the number of wrong samples."""
    ncfg, dcfg = nseg.cfg(), dseg.cfg()
    f = 1.0 + rel_dev
    dur = []
    for i in range(len(bits)):
        if i == i_brs:
            d = (1 + ncfg.tseg1) * ncfg.brp + dcfg.tseg2 * dcfg.brp
        elif i == i_crcdel:
            d = (1 + dcfg.tseg1) * dcfg.brp + ncfg.tseg2 * ncfg.brp
        elif i_brs < i < i_crcdel:
            d = dcfg.bit_clocks
        else:
            d = ncfg.bit_clocks
        dur.append(d * f)
    edge_t = [0.0]
    for d in dur:
        edge_t.append(edge_t[-1] + d)
    lead = ncfg.bit_clocks * 3
    total = lead + int(edge_t[-1]) + ncfg.bit_clocks * 3
    btl = btm.Btl(nseg.cfg(), dseg.cfg())
    got, started = [], False
    k = 0
    idx = 0
    for c in range(total):
        tt = c - lead
        while idx < len(bits) and tt >= edge_t[idx + 1]:
            idx += 1
        rx = 1 if tt < 0 or idx >= len(bits) else bits[idx]
        r = btl.step(rx, hard_sync_en=(c < lead + 2))
        if r['sample']:
            if not started and r['sample_val'] == 0:
                started = True
            if started:
                got.append(r['sample_val'])
                n = len(got) - 1
                if n == i_brs:
                    btl.apply_switch('D')
                elif n == i_crcdel:
                    btl.apply_switch('N')
    n = min(len(got), len(bits))
    return sum(1 for i in range(n) if got[i] != bits[i]) + max(0, len(bits) - len(got))


def sweep_fd(nseg, dseg, factor, df, nframes=8, seed=3):
    rng = random.Random(seed)
    err = 0
    for _ in range(nframes):
        bits, ib, ic = fd_frame(nseg, dseg, rng)
        for sign in (1, -1):
            err += run_fd(nseg, dseg, sign * 2.0 * df * factor, bits, ib, ic)
    return err


CONFIGS_N = [
    ('N1', Seg(1, 8, 4, 4, 1)),
    ('N2', Seg(2, 7, 5, 5, 2)),
    ('N3', Seg(1, 4, 8, 7, 4)),
    ('N4', Seg(4, 10, 6, 3, 3)),
    ('N5', Seg(1, 16, 8, 8, 8)),
]
CONFIGS_FD = [
    ('F1', Seg(1, 8, 8, 8, 4), Seg(1, 2, 3, 2, 2)),
    ('F2', Seg(2, 7, 5, 5, 2), Seg(1, 3, 4, 3, 3)),
    ('F3', Seg(2, 12, 8, 7, 7), Seg(2, 2, 3, 2, 2)),
]


def selftest():
    ok = True

    def check(c, msg):
        nonlocal ok
        print('PASS' if c else 'FAIL', msg)
        ok = ok and bool(c)

    # the formulae, by hand: nominal 1 + 8 + 4 + 4 = 17 tq, SJW 1
    n = CONFIGS_N[0][1]
    lim = limits(n)
    check(abs(lim[3] - 1 / 340.0) < 1e-12, 'formula (3) for N1 is 1/340')
    check(abs(lim[4] - 4 / (2.0 * (13 * 17 - 4))) < 1e-12, 'formula (4) for N1 is 4/434')
    # a data phase with m(D) = m(N) = 1, tbit(D) = 8, PS2(D) = 2, SJW(D) = 2, tbit(N) = 17
    d = Seg(1, 2, 3, 2, 2)
    lm = limits(n, d)
    check(abs(lm[5] - 2 / (2.0 * 10 * d.tbit)) < 1e-12, 'formula (5)')
    check(abs(lm[6] - 2 / (2.0 * ((6 * d.tbit - 2) + 7 * n.tbit))) < 1e-12, 'formula (6) with equal prescalers')
    check(abs(lm[7] - 2 / (2.0 * ((2 * n.tbit - 4) + 2 + 4 * d.tbit))) < 1e-12, 'formula (7) with equal prescalers')
    # prescaler ratio: m(N) = 2, m(D) = 1: SJW(D) - max(0, 2 - 1) = SJW(D) - 1
    n2, d2 = Seg(2, 7, 5, 5, 2), Seg(1, 3, 4, 3, 3)
    l2 = limits(n2, d2)
    check(abs(l2[7] - (3 - 1) / (2.0 * ((2 * n2.tbit - 5) * 2 + 3 + 4 * d2.tbit))) < 1e-12, 'formula (7) with m(N)/m(D) = 2')
    check(abs(l2[6] - 3 / (2.0 * ((6 * d2.tbit - 3) * 0.5 + 7 * n2.tbit))) < 1e-12, 'formula (6) with m(D)/m(N) = 1/2')

    # the sweep: below the limit no wrong sample, well above it the worst-case pattern fails (the sweep can see an error)
    for name, seg in CONFIGS_N:
        df = df_max(seg)
        e_in = sweep_errors(seg, 0.9, df)
        e_out = sweep_errors(seg, 4.0, df)
        check(e_in == 0, 'classical %s: df max %.4f, no wrong sample at 0.9 x the limit (%d)' % (name, df, e_in))
        check(e_out > 0, 'classical %s: wrong samples at 4 x the limit (%d), so the sweep detects errors' % (name, e_out))
    for name, nseg, dseg in CONFIGS_FD:
        df = df_max(nseg, dseg)
        e_in_n = sweep_errors(nseg, 0.9, df)
        e_in_d = sweep_errors(dseg, 0.9, df)
        check(e_in_n == 0 and e_in_d == 0, 'FD %s: df max %.4f, no wrong sample at 0.9 x the limit in the nominal (%d) and the data phase (%d)' % (name, df, e_in_n, e_in_d))
    # the whole FD frame with the rate switches: the formulae (6) and (7) cover the transitions
    for name, nseg, dseg in CONFIGS_FD:
        df = df_max(nseg, dseg)
        e_in = sweep_fd(nseg, dseg, 0.9, df)
        e_out = sweep_fd(nseg, dseg, 6.0, df)
        check(e_in == 0, 'FD frame %s with BRS: no wrong sample at 0.9 x df max %.4f over the rate switches (%d)' % (name, df, e_in))
        check(e_out > 0, 'FD frame %s: wrong samples at 6 x df max (%d), so the frame sweep detects errors' % (name, e_out))
    # the SJW rule
    try:
        Seg(1, 8, 4, 4, 5)
        check(False, 'SJW above the smaller phase segment is refused')
    except AssertionError:
        check(True, 'SJW above the smaller phase segment is refused')

    print('SELFTEST', 'PASS' if ok else 'FAIL')
    return 0 if ok else 1


def table():
    print('%-4s %-26s %s' % ('cfg', 'configuration', 'limits (3)..(7), df max'))
    for name, seg in CONFIGS_N:
        lm = limits(seg)
        print('%-4s m=%d tbit=%d SJW=%d %-8s (3) %.4f (4) %.4f  df max %.4f' % (name, seg.m, seg.tbit, seg.sjw, '', lm[3], lm[4], df_max(seg)))
    for name, nseg, dseg in CONFIGS_FD:
        lm = limits(nseg, dseg)
        print('%-4s FD N: m=%d tbit=%d, D: m=%d tbit=%d  ' % (name, nseg.m, nseg.tbit, dseg.m, dseg.tbit) +
              ' '.join('(%d) %.4f' % (k, lm[k]) for k in sorted(lm)) + '  df max %.4f' % df_max(nseg, dseg))


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'selftest'
    if cmd == 'selftest':
        sys.exit(selftest())
    if cmd == 'table':
        table()
        sys.exit(0)
    print(__doc__)
    sys.exit(1)

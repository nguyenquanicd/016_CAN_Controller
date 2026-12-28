#!/usr/bin/env python3
# Project  : VLSIT common RTL library
# Function : cycle-accurate reference model of the bit timing and sampling unit (m_canfd_btl) of the CAN FD controller
# Source   : REF-001 (CAN 2.0 part A, bit timing), REF-002 (CAN FD 1.0, bit timing requirements, section 8)
"""Reference model of m_canfd_btl, one call of step() per CAN clock.

It models the receive input synchronizer, the prescaler, the time segment counter, the hard and the soft
synchronization with the five synchronization rules of REF-002 section 8, the sample point, the bit rate
switch at the sample point of the BRS bit and of the CRC delimiter, and the secondary sample point.
It is the executable form of section 10.6 of the specification: the waveforms WF-029 to WF-040 are produced
from its traces and `selftest` checks the sampling against the rules and against the oscillator tolerance.

Usage : python can_bit_timing_model.py selftest
        python can_bit_timing_model.py waves OUT_DIR
Exit  : 0 when every check passes, 1 otherwise.
"""
import json
import os
import random
import sys

SYNC, SEG1, SEG2 = 'SYNC', 'SEG1', 'SEG2'


class Cfg:
    """One bit timing configuration; tseg1 = PROP_SEG + PHASE_SEG1, all in time quanta."""

    def __init__(self, brp, tseg1, tseg2, sjw):
        assert brp >= 1 and tseg1 >= 1 and tseg2 >= 1 and 1 <= sjw <= tseg2
        self.brp, self.tseg1, self.tseg2, self.sjw = brp, tseg1, tseg2, sjw

    @property
    def bit_clocks(self):
        return (1 + self.tseg1 + self.tseg2) * self.brp


class Btl:
    """State of m_canfd_btl. Inputs of step(): raw receive level and the control inputs of the frame engine."""

    def __init__(self, nom, dat=None, edge_filter=False):
        self.nom, self.dat, self.edge_filter = nom, dat, edge_filter
        self.reset()

    def reset(self):
        self.rx_s1 = self.rx_s = 1       # two-flop synchronizer
        self.rx_cur = self.rx_prev = 1   # value of the second flop in this clock and in the previous clock
        self.smp_q = 1                   # value at the previous sample point
        self.ph = 'N'                    # phase of the present cell: N nominal, D data
        self.cfg = self.nom
        self.div = 0                     # clock count inside a time quantum
        self.t = 0                       # time quantum index inside the cell, 0 is SYNC_SEG
        self.len1 = self.cfg.tseg1       # SEG1 length of this cell (grows by the resync)
        self.len2 = self.cfg.tseg2       # SEG2 length of this cell (shrinks by the resync)
        self.synced = False              # rule 1: one synchronization between two sample points
        self.dom_run = 0                 # consecutive dominant time quanta (edge filter)
        self.last_event = ''

    # ---- helpers
    def seg(self):
        if self.t == 0:
            return SYNC
        return SEG1 if self.t <= self.len1 else SEG2

    def _restart(self):
        """Hard synchronization: the edge clock becomes the first clock of SYNC_SEG."""
        self.t = 0 if self.cfg.brp > 1 else 1      # the edge clock is clock 0 of SYNC_SEG (tq 0 with brp 1 is already over)
        self.div = 1 % self.cfg.brp
        self.len1, self.len2 = self.cfg.tseg1, self.cfg.tseg2
        self.synced = True

    def step(self, rx_raw, hard_sync_en=False, hs_edl=False, tx_dom=False, no_resync=False, switch=None):
        """One CAN clock. Returns a dict of the strobes of this clock.

        hard_sync_en: bus idle, suspend transmission, intermission bits 2 and 3 (REF-002 rule 3)
        hs_edl      : edge from the FDF bit to the res bit of an FD frame (REF-002 rule 3)
        tx_dom      : this node transmits a dominant bit now (rule 4)
        no_resync   : transmitter in the data phase (rule 5)
        switch      : 'D' or 'N', requested by the frame engine, takes effect after the sample point
        """
        out = {'sample': False, 'sample_val': None, 'tx_point': False, 'edge': False, 'sync': ''}
        prev_s = self.rx_prev
        self.rx_prev = self.rx_cur
        self.rx_cur = self.rx_s            # output of the second flop, seen by the logic in this clock
        self.rx_s = self.rx_s1
        self.rx_s1 = rx_raw
        edge = (self.rx_cur == 0 and self.smp_q == 1 and prev_s == 1)  # recessive to dominant edge seen now
        dom_run_ok = True
        if self.edge_filter and hard_sync_en:
            # REQ-BTL-004: the edge counts only after two consecutive NOMINAL time quanta of dominant level. The run is
            # counted at the quantum boundary (the clock where the prescaler wraps, as w_nom_tick of the RTL), not per
            # clock; the edge is taken at a boundary with one dominant quantum already counted (TBD-031).
            nom_tick = (self.div == self.cfg.brp - 1)
            dom_run_ok = nom_tick and self.dom_run >= 1
            edge = (self.rx_cur == 0 and self.smp_q == 1 and dom_run_ok and not self.synced)
            if nom_tick:
                self.dom_run = min(self.dom_run + 1, 2) if self.rx_cur == 0 else 0
        out['edge'] = edge
        pos = self.seg()
        t_now = self.t
        if edge and not self.synced and not no_resync:
            if hard_sync_en or hs_edl:
                self._restart()
                out['sync'] = 'hard'
            elif pos == SEG1:
                if tx_dom:
                    pass                                   # rule 4: no resync on a positive phase error while sending dominant
                elif t_now <= self.cfg.sjw:
                    self._restart()
                    out['sync'] = 'resync_hard'            # |e| <= SJW acts like a hard synchronization
                else:
                    self.len1 += self.cfg.sjw
                    self.synced = True
                    out['sync'] = 'seg1+sjw'
            elif pos == SEG2:
                e_abs = 1 + self.len1 + self.len2 - t_now  # tq left in the cell, counting this one
                if e_abs <= self.cfg.sjw:
                    self._restart()
                    out['sync'] = 'resync_hard'
                else:
                    self.len2 -= self.cfg.sjw
                    self.synced = True
                    out['sync'] = 'seg2-sjw'
            else:
                self.synced = True
            if out['sync'] in ('hard', 'resync_hard'):
                return self._finish(out, switch, advance=False)
        elif edge and self.edge_filter and hard_sync_en and not self.synced:
            pass
        return self._finish(out, switch, advance=True)

    def apply_switch(self, ph):
        """Bit rate switch right after a sample point: the rest of the cell (SEG2) runs in the new configuration."""
        if ph != self.ph:
            self.ph = ph
            self.cfg = self.dat if ph == 'D' else self.nom
            self.len2 = self.cfg.tseg2
            self.div = 0

    def _finish(self, out, switch, advance):
        if not advance:
            return out
        tick = (self.div == self.cfg.brp - 1)
        if tick:
            if self.t == self.len1:                        # last quantum of SEG1: sample point
                out['sample'] = True
                out['sample_val'] = self.rx_cur
                self.smp_q = self.rx_cur
                self.synced = False
            if self.t == self.len1 + self.len2:            # end of the cell
                self.t = 0
                self.len1, self.len2 = self.cfg.tseg1, self.cfg.tseg2
                out['tx_point'] = True
            else:
                self.t += 1
            self.div = 0
        else:
            self.div += 1
        return out


class BtlCycle:
    """Cycle-level model of the m_canfd_btl interface (TEST-036, BUG-601 of the review 2026-12-21).

    Btl above starts from the pin (two-flop synchronizer) and models the rules of REF-002 section 8. BtlCycle starts from
    i_rx_sync (the synchronizer is in m_canfd_top, DEC-169) and adds the product decisions of the HDS that the RTL must
    follow, so that the RTL can be compared with it in every clock:
      - the edge is a recessive-to-dominant change between two successive clocks, at most one synchronization between two
        sample points; an edge that needs no correction (SYNC_SEG, or a positive phase error of a node sending dominant,
        rule 4) also counts as the synchronization of the bit (10.6.4);
      - a resynchronization with |e| <= SJW restarts the bit like a hard synchronization; from PHASE_SEG2 the restart also
        gives the transmit point of the next bit (DEC-174); otherwise SEG1 grows or PHASE_SEG2 shrinks by SJW in the edge
        clock, whose quantum is still counted (BUG-101);
      - hs_edl is the hard synchronization at the FDF/res edge; a node that sends dominant in SEG1 ignores it (rule 4);
      - the edge filter of bus integration counts dominant NOMINAL quanta (REQ-BTL-004, TBD-031);
      - the rate switch: at the sample point of a bit with rate_nom the nominal phase, with rate_data and a recessive sample
        the data phase, both for PHASE_SEG2 of that bit (REQ-BTL-008); rate_err_nom in the data phase ends the data phase
        at once with the nominal PHASE_SEG2 (ISO 11898-1:2024 6.6.21.3.1, Figure 31);
      - prev_sample_rec makes the stored sample recessive (TDC transmitter at the CRC delimiter, ISO 7.3.5.1).
    One call of cycle() is one CAN clock; outputs are the strobes registered in that clock and the state after it.
    """

    def __init__(self, nom, dat=None, fd=True):
        self.nom, self.dat, self.fd = nom, (dat or nom), fd
        self.rx_prev = 1
        self.check()

    def check(self):
        """i_cfg_check: rebase the cell to the nominal configuration (the core is in INIT)."""
        self.smp_q, self.synced, self.div, self.t = 1, False, 0, 0
        self.len1, self.len2, self.ph, self.dom_run, self.sample_val = self.nom.tseg1, self.nom.tseg2, 'N', 0, 1

    def seg(self):
        return SYNC if self.t == 0 else (SEG1 if self.t <= self.len1 else SEG2)

    def cycle(self, rx, hse=0, hs_edl=0, tx_dom=0, no_resync=0, dcand=0, ncand=0, err_nom=0, psr=0, integ=0, efbi=0):
        out = {'sample': 0, 'tx_point': 0, 'sync_edge': 0, 'kind': ''}
        errsw = self.fd and self.ph == 'D' and bool(err_nom)
        act = self.dat if (self.fd and self.ph == 'D' and not errsw) else self.nom
        len2c = self.nom.tseg2 if errsw else self.len2
        tick = self.div == act.brp - 1
        nom_tick = self.div == self.nom.brp - 1
        pos = self.seg()
        if integ and efbi:
            edge = hse and nom_tick and self.dom_run >= 1 and rx == 0 and self.smp_q == 1 and not self.synced
        else:
            edge = rx == 0 and self.rx_prev == 1 and self.smp_q == 1 and not self.synced
        acc = bool(edge) and not no_resync
        hs = bool(hse or hs_edl)
        noop = acc and ((not hs and (pos == SYNC or (pos == SEG1 and tx_dom))) or
                        (hs_edl and not hse and tx_dom and pos == SEG1))
        kind = ''
        if acc and not noop:
            if hs:
                kind = 'hard'
            elif pos == SEG1:
                kind = 'restart1' if self.t <= act.sjw else 'soft1'
            elif pos == SEG2:
                kind = 'restart2' if (1 + self.len1 + len2c - self.t) <= act.sjw else 'soft2'
        out['sync_edge'] = int(acc and not noop)
        out['kind'] = kind or ('noop' if noop else '')
        if not (integ and efbi):
            self.dom_run = 0
        elif nom_tick:
            self.dom_run = min(self.dom_run + 1, 2) if rx == 0 else 0
        len1u = self.len1 + (act.sjw if kind == 'soft1' else 0)
        len2u = len2c - (act.sjw if kind == 'soft2' else 0)
        n_len1, n_len2, n_t, n_div, n_ph, synced = self.len1, self.len2, self.t, self.div, self.ph, self.synced
        if noop:
            synced = True
        if kind in ('soft1', 'soft2'):
            n_len1, n_len2, synced = len1u, len2u, True
        wrap = False
        if kind in ('hard', 'restart1', 'restart2'):
            n_t, n_div = (0, 1) if act.brp > 1 else (1, 0)
            n_len1, n_len2, synced = act.tseg1, act.tseg2, True
            # also the hard synchronization from FDF to res in PHASE_SEG2 starts a bit that is sent (BUG-627)
            out['tx_point'] = int(kind == 'restart2' or (kind == 'hard' and not hse and pos == SEG2))
        elif tick:
            n_div = 0
            if self.t == len1u:
                out['sample'] = 1
                self.sample_val = rx
                self.smp_q = int(rx or psr)
                synced = False
                if ncand:
                    n_ph, n_len2 = 'N', self.nom.tseg2
                elif self.fd and dcand and rx == 1:
                    n_ph, n_len2 = 'D', self.dat.tseg2
            if self.t >= len1u + len2u:
                wrap = True
                n_t, n_len1, n_len2 = 0, act.tseg1, act.tseg2
                out['tx_point'] = 1
            else:
                n_t = self.t + 1
        else:
            n_div = self.div + 1
        if errsw:
            n_ph = 'N'
            if not (acc and not noop) and not wrap:
                n_len2 = self.nom.tseg2
        self.t, self.div, self.len1, self.len2, self.ph, self.synced = n_t, n_div, n_len1, n_len2, n_ph, synced
        self.rx_prev = rx
        return out


def rtl_cfg(c):
    """Effective tuples of the m_canfd_btl register codes (10.6.1): nominal codes are value - 1, dprop is the value."""
    brp = c['nbrp'] + 1
    nom = Cfg(brp, (c['nprop'] + 1) + (c['nphs1'] + 1), c['nphs2'] + 1, c['nsjw'] + 1)
    dat = Cfg(c['dbrp'] + 1, c['dprop'] + (c['dphs1'] + 1), c['dphs2'] + 1, c['dsjw'] + 1)
    return nom, dat


def rand_rtl_cfg(rng, big=False):
    """A legal timing tuple of REQ-BTL-001 to REQ-BTL-005, register codes; big selects the range extremes."""
    while True:
        if big:
            brp = rng.choice((1, 1, 2, 32))
            prop = rng.choice((1, rng.randint(1, 384), 384))
            ph1 = rng.choice((1, rng.randint(1, 128), 128))
            ph2 = rng.choice((2, rng.randint(2, 128), 128))
        else:
            brp = rng.choice((1, 1, 2, 2, 3, 4, 5, 8))
            prop = rng.randint(1, 12)
            ph1 = rng.randint(1, 10)
            ph2 = rng.randint(2, 10)
        tot = 1 + prop + ph1 + ph2
        if not (8 <= tot <= 641) or tot * brp > (6000 if big else 600):
            continue
        sjw = rng.choice((1, min(ph1, ph2), rng.randint(1, min(ph1, ph2))))
        for _ in range(50):
            dprop = rng.choice((0, rng.randint(0, 6), rng.randint(0, 128) if big else 0))
            dph1 = rng.choice((1, rng.randint(1, 6), 128 if big else 1))
            dph2 = rng.choice((2, rng.randint(2, 6), 128 if big else 2))
            dtot = 1 + dprop + dph1 + dph2
            if 5 <= dtot <= 385 and dtot <= tot:
                break
        else:
            continue
        dsjw = rng.choice((1, min(dph1, dph2), rng.randint(1, min(dph1, dph2))))
        return {'nbrp': brp - 1, 'nprop': prop - 1, 'nphs1': ph1 - 1, 'nphs2': ph2 - 1, 'nsjw': sjw - 1,
                'dbrp': brp - 1, 'dprop': dprop, 'dphs1': dph1 - 1, 'dphs2': dph2 - 1, 'dsjw': dsjw - 1}


def cmp_vectors(path, n_scen=160, seed=1, fd=True):
    """Vectors of TEST-036 for tb_btl_cmp.sv: random i_rx_sync edges at every phase, glitches, random frame-engine
    controls that change at the bit boundaries, and the expected outputs and state of BtlCycle in every clock.
    Line per clock: 'IIII T L1 L2' (hex): bits 0..9 rx, hse, hs_edl, tx_dom, no_resync, rate_data, rate_nom, rate_err_nom,
    prev_sample_rec, bus_integrating; bits 10..14 the expected sample, sample_val, tx_point, sync_edge, data_phase."""
    rng = random.Random(seed)
    kinds = {}
    n_clk = 0
    with open(path, 'w') as f:
        for s in range(n_scen):
            big = (s % 16 == 15)
            c = rand_rtl_cfg(rng, big)
            efbi = int(s % 5 == 3)
            nom, dat = rtl_cfg(c)
            m = BtlCycle(nom, dat, fd)
            nbits = 8 if big else rng.randint(30, 70)
            clocks = nbits * nom.bit_clocks
            f.write('S %d %d %d %d %d %d %d %d %d %d %d %d\n' % (c['nbrp'], c['nprop'], c['nphs1'], c['nphs2'], c['nsjw'],
                                                               c['dsjw'], c['dbrp'], c['dprop'], c['dphs1'], c['dphs2'],
                                                               efbi, clocks))
            lvl, left = 1, rng.randint(nom.bit_clocks, 3 * nom.bit_clocks)
            hse, synced_once, hse_left = 1, False, 0
            ctl = dict(hs_edl=0, tx_dom=0, no_resync=0, dcand=0, ncand=0, err_nom=0, psr=0, integ=0)
            prev = {'sample': 0, 'tx_point': 0, 'kind': ''}
            for k in range(clocks):
                # receive level: runs of a few bit times with an offset (edges at every phase) and short glitches
                left -= 1
                if left <= 0:
                    lvl ^= 1
                    blen = (dat if m.ph == 'D' else nom).bit_clocks
                    if rng.random() < 0.08:
                        left = rng.randint(1, 2 * nom.brp)
                    else:
                        left = max(1, rng.randint(1, 4) * blen + rng.randint(-blen // 2, blen // 2))
                boundary = prev['tx_point'] or prev['kind'] in ('hard', 'restart1')
                if boundary:
                    if hse_left > 0:
                        hse_left -= 1
                    if synced_once:
                        hse = int(hse_left > 0)
                        if hse == 0 and rng.random() < 0.04:
                            hse, hse_left = 1, rng.randint(1, 3)
                    ctl['hs_edl'] = int(rng.random() < 0.05)
                    ctl['tx_dom'] = int(rng.random() < 0.3)
                    ctl['no_resync'] = int(rng.random() < 0.1)
                    ctl['dcand'] = int(m.ph == 'N' and rng.random() < 0.2)
                    ctl['ncand'] = int(rng.random() < (0.25 if m.ph == 'D' else 0.03))
                    ctl['err_nom'] = 0
                    ctl['psr'] = int(rng.random() < 0.04)
                if prev['sample'] and m.ph == 'D' and rng.random() < 0.1:
                    ctl['err_nom'] = 1
                integ = hse if efbi else int(rng.random() < 0.02)
                o = m.cycle(lvl, hse, ctl['hs_edl'], ctl['tx_dom'], ctl['no_resync'], ctl['dcand'], ctl['ncand'],
                            ctl['err_nom'], ctl['psr'], integ, efbi)
                if o['kind'] == 'hard' and hse:
                    synced_once = True
                kinds[o['kind']] = kinds.get(o['kind'], 0) + 1
                if ctl['err_nom'] and m.ph == 'N':
                    kinds['err_switch'] = kinds.get('err_switch', 0) + 1
                ins = (lvl | hse << 1 | ctl['hs_edl'] << 2 | ctl['tx_dom'] << 3 | ctl['no_resync'] << 4 | ctl['dcand'] << 5 |
                       ctl['ncand'] << 6 | ctl['err_nom'] << 7 | ctl['psr'] << 8 | integ << 9 | o['sample'] << 10 |
                       m.sample_val << 11 | o['tx_point'] << 12 | o['sync_edge'] << 13 | (m.ph == 'D') << 14)
                f.write('%04x %03x %03x %02x\n' % (ins, m.t, m.len1, m.len2))
                if ctl['err_nom'] and m.ph == 'N':
                    ctl['err_nom'] = 0
                prev = o
                n_clk += 1
        f.write('E\n')
    return n_clk, kinds


# ---------------------------------------------------------------- bus models used by the tests
def stuffed(bits):
    """Dynamic bit stuffing of a bit list (a stuff bit after five equal bits)."""
    out, run, last = [], 0, None
    for b in bits:
        out.append(b)
        run = run + 1 if b == last else 1
        last = b
        if run == 5:
            out.append(1 - b)
            last, run = 1 - b, 1
    return out


def bus_level(bits, t0, bit_len, delay, c):
    """Level of the bus at clock c; recessive (1) before t0 and after the last bit."""
    x = c - delay - t0
    if x < 0:
        return 1
    k = int(x // bit_len)
    return bits[k] if k < len(bits) else 1


def receive(nom, bits, df, delay=0, jitter=0, rng=None, idle=40):
    """Receive a bit list sent by a node whose bit length differs by df (relative); returns the sampled bits."""
    btl = Btl(nom)
    bit_len = nom.bit_clocks * (1.0 + df)
    t0 = idle
    stream = [0] + list(bits)                                   # SOF then the bits
    samples, n_clk = [], int(t0 + (len(stream) + 2) * bit_len + 40)
    started = False
    for c in range(n_clk):
        lv = bus_level(stream, t0, bit_len, delay, c)
        r = btl.step(lv, hard_sync_en=not started)
        if r['sync'] == 'hard':
            started = True
        if started and r['sample']:
            samples.append(r['sample_val'])
    return samples[:len(stream)], stream


def selftest():
    ok = True

    def check(cond, msg):
        nonlocal ok
        print(('PASS ' if cond else 'FAIL ') + msg)
        ok = ok and cond

    # 1. sample point position and bit length without error
    nom = Cfg(2, 8, 3, 2)           # 1 + 8 + 3 = 12 tq of 2 clocks
    btl = Btl(nom)
    sp, tp, c = [], [], 0
    for c in range(400):
        r = btl.step(1)
        if r['sample']:
            sp.append(c)
        if r['tx_point']:
            tp.append(c)
    d = [b - a for a, b in zip(sp, sp[1:])]
    check(all(x == nom.bit_clocks for x in d), 'free running bit length is %d clocks' % nom.bit_clocks)
    check(len(sp) > 5 and (sp[0] + 1) % 2 == 0, 'sample point lies on a time quantum boundary')

    # 2. hard synchronization on SOF: sample point is (1 + tseg1) tq after the edge
    nom = Cfg(1, 8, 3, 2)
    btl = Btl(nom)
    got = None
    for c in range(60):
        r = btl.step(1 if c < 20 else 0, hard_sync_en=(c < 24))
        if r['sample'] and got is None and c > 20:
            got = c
    # rx_s lags rx_raw by 2 clocks: the edge is seen at clock 22, SYNC clock 22, sample at the end of tq 1 + 8 = 9
    check(got - 20 == 2 + 8, 'sample point %d clocks after the pin edge (2 synchronizer clocks + tseg1 + 0)' % (got - 20))

    # 3. sampling correct for random stuffed frames within the tolerance, wrong far outside
    for name, nom, lim in (('nominal 20 tq', Cfg(1, 11, 7, 4), None), ('nominal 16 tq, sjw 2', Cfg(1, 9, 6, 2), None)):
        N = 1 + nom.tseg1 + nom.tseg2
        prop = 4
        ps1 = nom.tseg1 - prop
        dfI = nom.sjw / (20.0 * N)
        dfII = min(ps1, nom.tseg2) / (2.0 * (13 * N - nom.tseg2))
        dfmax = min(dfI, dfII)
        rng = random.Random(7)
        bad_in = bad_out = 0
        for trial in range(300):
            if trial % 2:
                bits = ([0] * 5 + [1] * 5) * rng.randint(4, 12)      # worst case: a recessive to dominant edge every 10 bits
            else:
                bits = stuffed([rng.randint(0, 1) for _ in range(rng.randint(20, 100))])
            sgn = rng.choice((-1, 1))
            s, ref = receive(nom, bits, sgn * 0.9 * dfmax, delay=rng.randint(0, 3))
            bad_in += (s != ref)
            s, ref = receive(nom, bits, sgn * 3.0 * dfmax, delay=rng.randint(0, 3))
            bad_out += (s != ref)
        check(bad_in == 0, '%s: df = 0.9 x %.2f %% (limit of conditions I and II): 0 of 300 frames wrong' % (name, 100 * dfmax))
        check(bad_out > 0, '%s: df = 3 x limit: %d of 300 frames sampled wrong (the limit is meaningful)' % (name, bad_out))

    # 4. rule 4: dominant transmitter does not resync on a positive phase error
    nom = Cfg(1, 8, 3, 2)
    btl = Btl(nom)
    for c in range(30):
        btl.step(1, hard_sync_en=True)
    btl.step(0, hard_sync_en=True)
    btl.step(0, hard_sync_en=True)
    btl.step(0, hard_sync_en=True)       # edge reaches rx_s: hard sync
    seg_before = None
    for c in range(40):
        btl.step(0)
    # a later late edge while sending dominant: feed recessive for several bits, then a dominant edge in SEG1 with tx_dom
    b1, b2 = Btl(nom), Btl(nom)
    for b in (b1, b2):
        for c in range(30):
            b.step(1, hard_sync_en=True)
        for c in range(14):
            b.step(0, hard_sync_en=True)
    # now both are synchronized and bit 1 (dominant) has been sampled; send recessive 2 bits then a late dominant edge
    for c in range(24):
        b1.step(1)
        b2.step(1)
    for c in range(5):
        r1 = b1.step(0, tx_dom=True)
        r2 = b2.step(0, tx_dom=False)
    check((b1.len1 == b1.cfg.tseg1) and (b2.len1 != b2.cfg.tseg1 or b2.t == 0 or b2.synced), 'rule 4: a node sending dominant ignores a positive phase error')

    # 5. rule 5: no resynchronization of a transmitter in the data phase
    b = Btl(nom)
    for c in range(30):
        b.step(1, hard_sync_en=True)
    for c in range(14):
        b.step(0, hard_sync_en=True)
    for c in range(24):
        b.step(1, no_resync=True)
    for c in range(5):
        b.step(0, no_resync=True)
    check(b.len1 == nom.tseg1 and b.len2 == nom.tseg2, 'rule 5: no resynchronization in the data phase of a transmitter')

    # 5b. edge filter in time quanta for several prescalers (REQ-BTL-004): a dominant pulse of one quantum is ignored, three quanta
    # synchronize, whatever the prescaler (an earlier version counted clocks)
    for brp in (1, 2, 4, 8):
        nom = Cfg(brp, 11, 4, 1)
        for width_tq, want in ((1, False), (3, True)):
            b = Btl(nom, edge_filter=True)
            for c in range(nom.bit_clocks * 3):
                b.step(1, hard_sync_en=True)
            syn = False
            for c in range(width_tq * brp):
                r = b.step(0, hard_sync_en=True)
                syn = syn or r['sync'] == 'hard'
            for c in range(nom.bit_clocks):
                r = b.step(1, hard_sync_en=True)
                syn = syn or r['sync'] == 'hard'
            check(syn == want, 'edge filter, m = %d: a dominant pulse of %d quantum/quanta %s' % (brp, width_tq, 'synchronizes' if want else 'is ignored'))

    # 6. bit rate switching: BRS and CRC delimiter bits have an intermediate length, the sum is one nominal + one data bit
    nom, dat = Cfg(2, 6, 3, 2), Cfg(1, 3, 2, 1)
    btl = Btl(nom, dat)
    tp_t, n_sample = [], 0
    for c in range(1500):
        r = btl.step(1)
        if r['tx_point']:
            tp_t.append(c)
        if r['sample']:
            n_sample += 1
            if n_sample == 3:
                btl.apply_switch('D')      # BRS bit sampled recessive
            elif n_sample == 7:
                btl.apply_switch('N')      # CRC delimiter sampled
    cell = [b - a for a, b in zip(tp_t, tp_t[1:])]
    nominal_bit, data_bit = nom.bit_clocks, dat.bit_clocks
    check(cell[0] == nominal_bit, 'bits before the BRS bit have the nominal length %d' % nominal_bit)
    mid = [cell[1], cell[5]]
    check(len(mid) == 2 and sum(mid) == nominal_bit + data_bit, 'BRS and CRC delimiter bits: %s clocks, sum equals nominal %d + data %d' % (mid, nominal_bit, data_bit))
    check(cell[2:5] == [data_bit] * 3, 'bits inside the data phase have the data length %d' % data_bit)

    print('SELFTEST', 'PASS' if ok else 'FAIL')
    return 0 if ok else 1


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'selftest'
    if cmd == 'selftest':
        sys.exit(selftest())
    if cmd == 'cmpvectors':
        # python can_bit_timing_model.py cmpvectors OUT [N_SCENARIOS] [SEED] [FD 0/1]
        a = sys.argv[2:]
        n, kinds = cmp_vectors(a[0], int(a[1]) if len(a) > 1 else 160, int(a[2]) if len(a) > 2 else 1,
                               (a[3] != '0') if len(a) > 3 else True)
        print('wrote %d clocks to %s; events %s' % (n, a[0], ' '.join('%s=%d' % kv for kv in sorted(kinds.items()) if kv[0])))
        sys.exit(0)
    print(__doc__)
    sys.exit(1)

#!/usr/bin/env python3
# Project  : VLSIT common RTL library
# Function : reference model of the transmit scheduler of the CAN FD controller (section 10.12)
"""Tx buffers: dedicated buffers 0 .. ded-1, then fifo_num buffers used as a FIFO or as a queue.

A buffer is a candidate only when its request is set, its header has been cached (valid) and, for a trigger-transmit buffer,
the software has confirmed the data. Priority (the lowest key wins, equal keys give the lower buffer number):
  express buffer: buffer 0 (when exp_en and ded >= 1) beats everything
  prio_mode 0: key = (identifier 29 bits, extension bit)      a base frame beats an extended frame with the same base identifier
  prio_mode 1: key = PRIO field of the element (0 is the highest)
FIFO part: only the head competes; the head is the first buffer from the get index that has a request (cancelled holes are skipped).
Retry limit per buffer: code RTL of the element, counter per buffer; 0 = global retry_max, 1 = single shot, 2..6 = 1, 2, 3, 7, 15 retries, 7 = unlimited.
Usage: python can_tx_model.py   (self test)
"""
import sys

RTL_LIMIT = {1: 0, 2: 1, 3: 2, 4: 3, 5: 7, 6: 15}      # code -> number of retransmissions; 7 unlimited; 0 global


class Tx:
    def __init__(self, ded, fifo, queue_mode, retry_max=0, prio_mode=0, exp_en=True):
        self.ded, self.fifo, self.q, self.retry_max = ded, fifo, queue_mode, retry_max
        self.prio_mode, self.exp_en = prio_mode, exp_en
        self.n = ded + fifo
        self.el = [None] * self.n            # cached header: dict(id, xtd, prio, rtl, trtx)
        self.req = [False] * self.n
        self.cached = [False] * self.n
        self.conf = [False] * self.n
        self.done = [False] * self.n
        self.canc = [False] * self.n
        self.fail = [False] * self.n
        self.tries = [0] * self.n            # a counter per buffer
        self.get = 0
        self.cur = None

    def write(self, b, ident, xtd=0, prio=0, rtl=0, trtx=False):
        assert not self.req[b], 'software must not change a pending buffer'
        self.el[b] = dict(id=ident, xtd=xtd, prio=prio, rtl=rtl, trtx=trtx)

    def request(self, b):
        """The request bit is set; the handler reads the header words into the cache (valid after that)."""
        if self.el[b] is not None and not self.req[b]:
            self.req[b] = True
            self.cached[b] = True
            self.conf[b] = not self.el[b]['trtx']          # an ordinary buffer needs no confirm

    def confirm(self, b):
        if self.req[b] and self.el[b]['trtx']:
            self.conf[b] = True

    def data_request(self, b):
        return self.req[b] and self.cached[b] and self.el[b]['trtx'] and not self.conf[b]

    def cancel(self, b):
        if self.req[b] and b != self.cur:
            self.req[b] = False
            self.cached[b] = False
            self.canc[b] = True

    def _ok(self, b):
        return self.req[b] and self.cached[b] and self.conf[b]

    def _fifo_head(self):
        for k in range(self.fifo):
            b = self.ded + (self.get + k) % self.fifo
            if self.req[b]:
                return b if self._ok(b) else None       # a head that waits for its data blocks only the FIFO, not the others
        return None

    def key(self, b):
        e = self.el[b]
        exp = 0 if (self.exp_en and self.ded >= 1 and b == 0) else 1
        k = (e['id'], e['xtd']) if self.prio_mode == 0 else (e['prio'],)
        return (exp,) + k + (b,)

    def select(self):
        cand = [b for b in range(self.ded) if self._ok(b)]
        if self.fifo:
            if self.q:
                cand += [b for b in range(self.ded, self.n) if self._ok(b)]
            else:
                h = self._fifo_head()
                if h is not None:
                    cand.append(h)
        return min(cand, key=self.key) if cand else None

    def start(self):
        self.cur = self.select()
        return self.cur

    def _limit(self, b):
        code = self.el[b]['rtl']
        if code == 0:
            return self.retry_max if self.retry_max else None       # None: unlimited
        if code == 7:
            return None
        return RTL_LIMIT[code]

    def result(self, ok):
        b = self.cur
        self.cur = None
        if ok:
            self.req[b] = False
            self.cached[b] = False
            self.done[b] = True
            self.tries[b] = 0
            self._advance(b)
            return 'sent'
        self.tries[b] += 1
        lim = self._limit(b)
        if lim is not None and self.tries[b] > lim:
            self.req[b] = False
            self.cached[b] = False
            self.canc[b] = True
            self.fail[b] = True
            self.tries[b] = 0
            self._advance(b)
            return 'failed'
        return 'retry'

    def _advance(self, b):
        if self.fifo and not self.q and b >= self.ded:
            # the get index moves past the buffer that left the FIFO (10.12.8), then over buffers without a request
            self.get = (b - self.ded + 1) % self.fifo
            while not self.req[self.ded + self.get % self.fifo] and any(self.req[self.ded:]):
                self.get = (self.get + 1) % self.fifo


def commit_margin(bit_clocks, n_buf, words, wait, cdc=12):
    need = n_buf + words * (2 + wait) + cdc
    return 3 * bit_clocks - need, need


def express_margin(bit_clocks, words, wait, cdc=12):
    """The express buffer may take over until the start of INT1: only its own fetch must fit in the three intermission bits."""
    need = words * (2 + wait) + cdc
    return 3 * bit_clocks - need, need


def selftest():
    ok = True

    def check(c, m):
        nonlocal ok
        print(('PASS ' if c else 'FAIL ') + m)
        ok = ok and c

    I = lambda x: x << 18
    t = Tx(4, 4, True, exp_en=False)
    t.write(0, I(0x200)); t.write(1, I(0x100)); t.write(2, I(0x100))
    for b in (0, 1, 2):
        t.request(b)
    check(t.select() == 1, 'identifier mode: lowest identifier wins; equal identifiers give the lower buffer number')
    t = Tx(2, 0, False, exp_en=False)
    t.write(0, I(0x100), 1); t.write(1, I(0x100), 0)
    t.request(0); t.request(1)
    check(t.select() == 1, 'a base frame wins against an extended frame with the same base identifier')
    t = Tx(0, 4, False)
    for b, i in enumerate((0x300, 0x100, 0x200, 0x050)):
        t.write(b, I(i)); t.request(b)
    order = []
    for _ in range(4):
        order.append(t.start()); t.result(True)
    check(order == [0, 1, 2, 3], 'FIFO mode sends in buffer order whatever the identifiers')
    t = Tx(0, 4, True)
    for b, i in enumerate((0x300, 0x100, 0x200, 0x050)):
        t.write(b, I(i)); t.request(b)
    order = []
    for _ in range(4):
        order.append(t.start()); t.result(True)
    check(order == [3, 1, 2, 0], 'queue mode sends the lowest identifier first')
    t = Tx(0, 4, False)
    for b in range(4):
        t.write(b, I(0x100 + b)); t.request(b)
    t.cancel(0); t.cancel(1)
    check(t.start() == 2 and t.canc[0] and t.canc[1], 'cancelled FIFO buffers are skipped, the next pending one is the head')
    t = Tx(2, 0, False)
    t.write(0, 5); t.request(0)
    t.start(); t.cancel(0)
    check(t.req[0] and not t.canc[0], 'a cancellation after the start does not stop the frame')
    # fixed priority by software
    t = Tx(4, 0, False, prio_mode=1, exp_en=False)
    for b, (i, p) in enumerate(((0x001, 9), (0x7FF, 2), (0x100, 5), (0x050, 2))):
        t.write(b, I(i), prio=p); t.request(b)
    order = []
    for _ in range(4):
        order.append(t.start()); t.result(True)
    check(order == [1, 3, 2, 0], 'fixed priority mode: the PRIO field decides, the identifier is ignored, equal PRIO gives the lower buffer number')
    # express buffer
    t = Tx(4, 0, False, exp_en=True)
    t.write(0, I(0x7FF)); t.write(1, I(0x001)); t.write(2, I(0x002))
    for b in (1, 2, 0):
        t.request(b)
    check(t.select() == 0, 'express buffer 0 wins against a lower identifier')
    t.exp_en = False
    check(t.select() == 1, 'without the express function buffer 0 is an ordinary buffer')
    # trigger transmit: only valid (confirmed) buffers are sent, the others are not blocked
    t = Tx(3, 0, False, exp_en=False)
    t.write(0, I(0x010), trtx=True); t.write(1, I(0x200));
    t.request(0); t.request(1)
    check(t.data_request(0) and t.select() == 1, 'trigger-transmit buffer without confirm is not sent and does not block the others')
    t.start(); t.result(True)
    check(t.select() is None and t.req[0], 'the unconfirmed buffer waits, nothing else is sent')
    t.confirm(0)
    check(t.select() == 0 and not t.data_request(0), 'after the confirm the buffer is a normal candidate')
    t = Tx(0, 2, False)
    t.write(0, I(0x010), trtx=True); t.write(1, I(0x020))
    t.request(0); t.request(1)
    check(t.select() is None, 'a FIFO head that waits for its data blocks the FIFO (order is kept), not the dedicated buffers')
    # per-buffer retry limit and counters
    t = Tx(2, 0, False, retry_max=5, exp_en=False)
    t.write(0, 5, rtl=3); t.write(1, 6, rtl=1)          # buffer 0: 2 retries, buffer 1: single shot
    t.request(0); t.request(1)
    r0, r1 = [], []
    for b in (0, 1, 0, 0):                            # arbitration decides which buffer is on the bus: the attempts interleave
        t.cur = b
        (r0 if b == 0 else r1).append(t.result(False))
    check(r0 == ['retry', 'retry', 'failed'] and r1 == ['failed'] and t.fail[0] and t.fail[1], 'per-buffer retry limit: 2 retries for buffer 0, single shot for buffer 1; counters keep their value while other buffers are sent')
    t = Tx(1, 0, False, retry_max=2)
    t.write(0, 5, rtl=0); t.request(0)
    r = []
    for _ in range(3):
        t.start(); r.append(t.result(False))
    check(r == ['retry', 'retry', 'failed'], 'code 0 uses the global retry_max')
    t = Tx(1, 0, False, retry_max=0)
    t.write(0, 5, rtl=7); t.request(0)
    r = []
    for _ in range(20):
        t.start(); r.append(t.result(False))
    check(set(r) == {'retry'}, 'code 7 is unlimited')
    for f_bus in (100.0, 50.0, 25.0):
        bc = f_bus
        m, need = commit_margin(bc, 32, 18, 3)
        me, needx = express_margin(bc, 18, 3)
        print('INFO 1 Mbit/s, BUS %g MHz: re-scan needs %d of %d clocks (margin %d); express fetch needs %d (margin %d)' % (f_bus, need, 3 * bc, m, needx, me))
    check(commit_margin(100.0, 32, 18, 3)[0] > 0 and commit_margin(25.0, 32, 18, 3)[0] < 0 and express_margin(50.0, 18, 3)[0] > 0, 're-scan fits at 100 MHz, not at 25 MHz; the express fetch alone fits at 50 MHz')
    print('SELFTEST', 'PASS' if ok else 'FAIL')
    return 0 if ok else 1


def cmp_vectors(path, n_scen=40, seed=1, profile='cmp'):
    """Vectors of TEST-044 (profile 'cmp') and TEST-045 (profile 'retry') for tb_b6x_txh.sv MODE 1 (BUG-605 of the
    review 2026-12-21). The buffer chosen for every frame comes from Tx.start(), the request, done, cancelled and failed
    flags from the Tx class; on top of the class: lost arbitration (the held frame is offered again, the counter keeps
    its value, REQ-MSG-018), dar (an error or a lost arbitration ends the attempt: cdone, with fail after an error,
    DEC-181) and the Tx event FIFO without acknowledge (a full FIFO loses the event, the frame is sent, REQ-MSG-017).
    'retry' toggles prio_mode between attempts so that the attempts of different buffers interleave, with retry_max
    0, 1, 2 or 255 and every RTL code.
    Lines: 'S k W ded fifo qmode prio_mode exp_en retry_max dar esz txe_num', 'B b w0 w1' (hex), 'Q mask', 'C mask',
    'K mask' (confirm), 'P prio_mode', 'D dreq', 'T kind buf' (kind 0 sent, 2 error, 3 lost arbitration; buf -1: no
    frame), 'Z req done cdone fail txe_fill txe_lost' (hex masks, decimal counts), 'E'."""
    import random
    rng = random.Random(seed)
    stats = {}
    nb_max = 32
    with open(path, 'w') as f:
        for k in range(n_scen):
            w = rng.randint(0, 7)
            ded = rng.randint(1, nb_max) if rng.random() < 0.6 else rng.randint(0, 8)
            fifo = rng.randint(0, nb_max - ded) if ded < nb_max else 0
            if ded + fifo == 0:
                ded = 1
            qmode = rng.randint(0, 1)
            pm = rng.randint(0, 1)
            exp_en = int(rng.random() < 0.4)
            retry = rng.choice([0, 1, 2, 255]) if profile == 'retry' else rng.choice([0, 0, 1, 2, 3])
            dar = int(rng.random() < (0.25 if profile == 'retry' else 0.1))
            esz = rng.randint(0, 7)
            txe_num = rng.randint(1, 4)
            f.write('S %d %d %d %d %d %d %d %d %d %d %d\n' % (k, w, ded, fifo, qmode, pm, exp_en, retry, dar, esz, txe_num))
            m = Tx(ded, fifo, bool(qmode), retry_max=retry, prio_mode=pm, exp_en=bool(exp_en))
            n = ded + fifo
            efc = [0] * n
            put = 0
            txe_fill = txe_lost = 0
            held = False

            def mask(v):
                return sum(1 << i for i in range(n) if v[i])

            def write(b):
                xtd = int(rng.random() < 0.3)
                if xtd:
                    ident = rng.getrandbits(29)
                    w0 = (1 << 30) | ident
                else:
                    base = rng.choice([rng.getrandbits(11), 0x100, 0x101, 0x7FF])
                    ident = base << 18
                    w0 = ident | rng.getrandbits(18)                 # bits 17:0 are not part of the key (BUG-211)
                prio = rng.randint(0, 31) if rng.random() < 0.7 else rng.choice([0, 1])
                rtl = rng.randint(0, 7)
                trtx = rng.random() < 0.15
                efc[b] = int(rng.random() < 0.4)
                dlc = rng.randint(0, 15)
                w1 = (prio << 27) | (rtl << 24) | (efc[b] << 23) | (int(trtx) << 22) | (dlc << 16) | rng.getrandbits(16)
                m.write(b, ident, xtd, prio, rtl, trtx)
                f.write('B %d %08x %08x\n' % (b, w0, w1))

            for b in range(n):
                write(b)
            for step in range(rng.randint(25, 45)):
                r = rng.random()
                if not held and r < 0.30:
                    sel = []
                    for _ in range(rng.randint(1, 4)):
                        if fifo and not qmode and rng.random() < 0.4:
                            b = ded + put
                            if not m.req[b] and b not in sel:
                                put = (put + 1) % fifo
                                sel.append(b)
                        else:
                            b = rng.randrange(n)
                            if not m.req[b] and (b < ded or qmode) and b not in sel:
                                sel.append(b)
                    for b in sel:
                        if rng.random() < 0.3:
                            write(b)
                        m.request(b)
                    if sel:
                        f.write('Q %x\n' % sum(1 << b for b in sel))
                elif not held and r < 0.36:
                    pend = [b for b in range(n) if m.req[b]]
                    if pend:
                        b = rng.choice(pend)
                        m.cancel(b)
                        f.write('C %x\n' % (1 << b))
                elif not held and r < 0.42:
                    pend = [b for b in range(n) if m.data_request(b)]
                    if pend:
                        b = rng.choice(pend)
                        m.confirm(b)
                        f.write('K %x\n' % (1 << b))
                elif not held and r < (0.55 if profile == 'retry' else 0.45):
                    m.prio_mode = 1 - m.prio_mode
                    f.write('P %d\n' % m.prio_mode)
                else:
                    f.write('D %x\n' % mask([m.data_request(b) for b in range(n)]))
                    b = m.cur if held else m.start()
                    if b is None:
                        f.write('T 9 -1\n')
                        stats['none'] = stats.get('none', 0) + 1
                    else:
                        p = (0.25, 0.60, 0.15) if profile == 'retry' else (0.55, 0.30, 0.15)
                        kind = rng.choices((0, 2, 3), p)[0]
                        f.write('T %d %d\n' % (kind, b))
                        stats['kind%d' % kind] = stats.get('kind%d' % kind, 0) + 1
                        held = False
                        if kind == 3 and not dar:
                            held = True                                 # offered again without a new scan
                        elif kind == 3 or (kind == 2 and dar):
                            m.req[b] = False; m.cached[b] = False; m.canc[b] = True
                            m.fail[b] = m.fail[b] or kind == 2
                            m.tries[b] = 0; m.cur = None; m._advance(b)
                            stats['dar'] = stats.get('dar', 0) + 1
                        else:
                            res = m.result(kind == 0)
                            stats[res] = stats.get(res, 0) + 1
                            if res == 'sent' and efc[b]:
                                if txe_fill < txe_num:
                                    txe_fill += 1
                                else:
                                    txe_lost += 1
                    if not held:
                        f.write('Z %x %x %x %x %d %d\n' % (mask(m.req), mask(m.done), mask(m.canc), mask(m.fail),
                                                            txe_fill, txe_lost))
            if held:                                       # end the held attempt with a success
                b = m.cur
                f.write('D %x\nT 0 %d\n' % (mask([m.data_request(x) for x in range(n)]), b))
                m.result(True)
                if efc[b]:
                    if txe_fill < txe_num:
                        txe_fill += 1
                    else:
                        txe_lost += 1
                f.write('Z %x %x %x %x %d %d\n' % (mask(m.req), mask(m.done), mask(m.canc), mask(m.fail), txe_fill, txe_lost))
        f.write('E\n')
    return stats


if __name__ == '__main__':
    if len(sys.argv) > 2 and sys.argv[1] == 'cmpvectors':
        # python can_tx_model.py cmpvectors OUT [N_SCENARIOS] [SEED] [cmp|retry]
        a = sys.argv[2:]
        st = cmp_vectors(a[0], int(a[1]) if len(a) > 1 else 40, int(a[2]) if len(a) > 2 else 1, a[3] if len(a) > 3 else 'cmp')
        print('wrote %s: %s' % (a[0], ' '.join('%s=%s' % kv for kv in sorted(st.items()))))
        sys.exit(0)
    sys.exit(selftest())

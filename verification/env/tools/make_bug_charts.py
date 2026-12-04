#!/usr/bin/env python3
"""Draw the bug charts of spec/VLSIT_CAN_FD_CONTROLLER_BUG_REPORT.md and _BUG_FIX_REPORT.md from spec/figures/bug_report/bug_fix_data.csv.

Usage: python make_bug_charts.py            (standard library only; writes four SVG files next to the CSV)
  bug_phase_category.svg  bugs fixed per phase, stacked by category
  bug_cumulative.svg      cumulative number of fixed bugs over the fix date, with the phases marked
  bug_module.svg          bugs per RTL module (a bug that names two modules counts for both)
  bug_detection.svg       bugs per detection method
CSV columns: phase,date_fixed,bug_id,module,category (module may hold several names separated by ';').
"""
import csv
import datetime
import os
import xml.sax.saxutils as sx

HERE = os.path.dirname(os.path.abspath(__file__))
DIR = os.path.normpath(os.path.join(HERE, '..', '..', '..', 'spec', 'figures', 'bug_report'))
CSV = os.path.join(DIR, 'bug_fix_data.csv')

PHASES = [('P1', 'Leaf review'), ('P2', 'ISO review +\nfirst sim'), ('P3', 'Top integration\n+ lint'),
          ('P4', '3-DUT system\nbring-up'), ('P5', 'TT-CAN\nbring-up'), ('P6', 'Safety\nmechanisms'),
          ('P7', 'Integration\nreview closure'), ('P8', 'ISO review\n(BK)'), ('P9', 'Random seeds\n(F-16)'),
          ('P10', 'F-7/F-8/\nELAB-395'), ('P11', 'Merge\nBK->OPEN'), ('P12', 'Bus monitor +\nref. node'), ('P13', 'Regression\ntriage')]
METHOD = {'P1': 'Code review', 'P2': 'ISO review + unit / co-simulation', 'P3': 'Code review + structural lint',
          'P4': 'DUT-to-DUT system tests', 'P5': 'DUT-to-DUT system tests', 'P6': 'DUT-to-DUT system tests',
          'P7': 'Code review', 'P8': 'ISO review + unit / co-simulation', 'P9': 'Constrained-random system seeds',
          'P10': 'Code review + structural lint', 'P11': 'Merge', 'P12': 'Independent bus monitor + reference node', 'P13': 'Triage of failing system builds'}
CATS = [('protocol violation', '#C0392B'), ('data loss', '#E67E22'), ('safety', '#8E44AD'),
        ('robustness', '#2E86C1'), ('cosmetic', '#95A5A6')]
FONT = 'font-family="Arial, Helvetica, sans-serif"'


def esc(t):
    return sx.escape(str(t))


def svg(w, h, body, title):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n'
            '<rect width="100%%" height="100%%" fill="#FFFFFF"/>\n'
            '<text x="%d" y="28" %s font-size="18" font-weight="bold" text-anchor="middle">%s</text>\n%s</svg>\n'
            % (w, h, w, h, w // 2, FONT, esc(title), body))


def text(x, y, t, size=12, anchor='middle', weight='normal', color='#000000', rot=None):
    out = []
    for i, line in enumerate(str(t).split('\n')):
        tr = ' transform="rotate(%d %d %d)"' % (rot, x, y) if rot else ''
        out.append('<text x="%d" y="%d" %s font-size="%d" text-anchor="%s" font-weight="%s" fill="%s"%s>%s</text>'
                   % (x, y + i * (size + 2), FONT, size, anchor, weight, color, tr, esc(line)))
    return '\n'.join(out)


def legend(x, y):
    out = []
    for i, (c, col) in enumerate(CATS):
        out.append('<rect x="%d" y="%d" width="14" height="14" fill="%s"/>' % (x + i * 150, y, col))
        out.append(text(x + i * 150 + 20, y + 12, c, 12, 'start'))
    return '\n'.join(out)


def axis_y(x0, y0, h, vmax, step):
    out = ['<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#000"/>' % (x0, y0, x0, y0 - h)]
    v = 0
    while v <= vmax:
        y = y0 - h * v / vmax
        out.append('<line x1="%d" y1="%.1f" x2="%d" y2="%.1f" stroke="#DDDDDD"/>' % (x0, y, x0 + 2000, y))
        out.append(text(x0 - 6, y + 4, v, 11, 'end'))
        v += step
    return '\n'.join(out)


def main():
    rows = list(csv.DictReader(open(CSV, encoding='utf-8')))
    # 1. per phase, stacked by category
    W, H, x0, y0, ph = 1300, 560, 70, 430, 330
    vmax = 40
    body = [axis_y(x0, y0, ph, vmax, 5), '<rect x="%d" y="0" width="2000" height="%d" fill="#FFFFFF"/>' % (x0 + 1 + 12 * 98, H)]
    bw, gap = 62, 36
    for i, (p, label) in enumerate(PHASES):
        x = x0 + 20 + i * (bw + gap)
        y = y0
        n = 0
        for c, col in CATS:
            k = sum(1 for r in rows if r['phase'] == p and r['category'] == c)
            if k:
                hh = ph * k / vmax
                y -= hh
                body.append('<rect x="%d" y="%.1f" width="%d" height="%.1f" fill="%s" stroke="#FFFFFF"/>' % (x, y, bw, hh, col))
                if hh >= 14:
                    body.append(text(x + bw // 2, int(y + hh / 2 + 4), k, 11, color='#FFFFFF', weight='bold'))
                n += k
        body.append(text(x + bw // 2, int(y - 6), n, 13, weight='bold'))
        body.append(text(x + bw // 2, y0 + 18, p, 12, weight='bold'))
        body.append(text(x + bw // 2, y0 + 34, label, 10))
    body.append('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#000"/>' % (x0, y0, x0 + 12 * (bw + gap) + 20, y0))
    body.append(text(24, y0 - ph // 2, 'RTL bugs fixed', 12, rot=-90))
    body.append(legend(x0 + 180, 50))
    body.append(text(W // 2, H - 14, 'Total %d distinct RTL bugs, 2026-11-09 to 2026-12-04. Phases P8-P10 were fixed in the VLSIT_BK copy and merged on 2026-12-03 (P11).' % len(rows), 11))
    open(os.path.join(DIR, 'bug_phase_category.svg'), 'w', encoding='utf-8', newline='\n').write(
        svg(W, H, '\n'.join(body), 'CAN FD controller - RTL bugs fixed per phase and category'))

    # 2. cumulative over date
    def d(s):
        # 'unknown(2026-11-11..12)' (no fix date in the source, order of the DEC rows only): plotted at the upper bound
        if s.startswith('unknown('):
            a, b = s[8:].rstrip(')').split('..')
            return datetime.date.fromisoformat(a[:8] + b)
        return datetime.date.fromisoformat(s.split('..')[0])
    n_unknown = sum(1 for r in rows if r['date_fixed'].startswith('unknown'))
    dates = sorted(d(r['date_fixed']) for r in rows)
    first, last = dates[0], dates[-1]
    span = (last - first).days or 1
    W, H, x0, y0, pw, ph = 1300, 560, 80, 470, 1150, 400
    vmax = 110
    body = [axis_y(x0, y0, ph, vmax, 10), '<rect x="%d" y="0" width="200" height="%d" fill="#FFFFFF"/>' % (x0 + pw + 1, H)]
    for k in range(span + 1):
        day = first + datetime.timedelta(days=k)
        x = x0 + pw * k / span
        body.append('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="#000"/>' % (x, y0, x, y0 + 5))
        if k % 2 == 0 or k == span:
            body.append(text(int(x), y0 + 20, day.strftime('%m-%d'), 10))
    pts, cnt = [], 0
    for k in range(span + 1):
        day = first + datetime.timedelta(days=k)
        cnt += sum(1 for t in dates if t == day)
        pts.append((x0 + pw * k / span, y0 - ph * cnt / vmax, cnt, sum(1 for t in dates if t == day)))
    path = 'M %.1f %d ' % (x0, y0) + ' '.join('L %.1f %.1f' % (p[0], p[1]) for p in pts)
    body.append('<path d="%s" fill="none" stroke="#C0392B" stroke-width="3"/>' % path)
    for x, y, c, n in pts:
        if n:
            body.append('<circle cx="%.1f" cy="%.1f" r="5" fill="#C0392B"/>' % (x, y))
            body.append(text(int(x), int(y - 10), '%d (+%d)' % (c, n), 10))
    marks = [('2026-11-09', 'P1 code review'), ('2026-11-11', 'P2/P3 ISO review, first sim, lint'),
             ('2026-11-14', 'P4 3-DUT system tests'), ('2026-11-18', 'P5/P6 TT, safety'),
             ('2026-11-30', 'P8 ISO review (BK)'), ('2026-12-01', 'P7 review closure, P9 F-16'),
             ('2026-12-03', 'P11 merge, P12 bus monitor'), ('2026-12-04', 'P13 triage')]
    for i, (s, lab) in enumerate(marks):
        x = x0 + pw * (datetime.date.fromisoformat(s) - first).days / span
        body.append('<line x1="%.1f" y1="%d" x2="%.1f" y2="%d" stroke="#7F8C8D" stroke-dasharray="4 3"/>' % (x, y0, x, y0 - ph))
        body.append(text(int(x) + 4, y0 - ph + 14 + (i % 4) * 16, lab, 10, 'start', color='#34495E'))
    body.append('<line x1="%d" y1="%d" x2="%d" y2="%d" stroke="#000"/>' % (x0, y0, x0 + pw, y0))
    body.append(text(26, y0 - ph // 2, 'Cumulative RTL bugs fixed', 12, rot=-90))
    body.append(text(x0 + pw // 2, H - 30, 'Fix date (2026); P8-P10 dates are the fix dates in the VLSIT_BK copy; %d bugs without a fix date in the source are plotted at their latest possible date (11-12)' % n_unknown, 11))
    open(os.path.join(DIR, 'bug_cumulative.svg'), 'w', encoding='utf-8', newline='\n').write(
        svg(W, H, '\n'.join(body), 'CAN FD controller - cumulative RTL bug fixes'))

    # 3. per module
    mods = {}
    for r in rows:
        for m in r['module'].split(';'):
            m = m.strip().replace('m_canfd_', '')
            mods[m] = mods.get(m, 0) + 1
    items = sorted(mods.items(), key=lambda kv: -kv[1])
    W, H = 900, 80 + 26 * len(items) + 40
    x0, bwmax = 140, 680
    body = []
    for i, (m, n) in enumerate(items):
        y = 60 + i * 26
        body.append(text(x0 - 8, y + 14, m, 12, 'end'))
        body.append('<rect x="%d" y="%d" width="%.1f" height="18" fill="#2E86C1"/>' % (x0, y, bwmax * n / items[0][1]))
        body.append(text(int(x0 + bwmax * n / items[0][1] + 6), y + 14, n, 12, 'start', 'bold'))
    body.append(text(W // 2, H - 14, 'A bug whose cause or fix spans two modules counts once for each module.', 11))
    open(os.path.join(DIR, 'bug_module.svg'), 'w', encoding='utf-8', newline='\n').write(
        svg(W, H, '\n'.join(body), 'CAN FD controller - RTL bugs per module'))

    # 4. per detection method
    meth = {}
    for r in rows:
        meth[METHOD[r['phase']]] = meth.get(METHOD[r['phase']], 0) + 1
    items = sorted(meth.items(), key=lambda kv: -kv[1])
    W, H = 1000, 80 + 30 * len(items) + 40
    x0, bwmax = 330, 600
    body = []
    for i, (m, n) in enumerate(items):
        y = 60 + i * 30
        body.append(text(x0 - 8, y + 15, m, 12, 'end'))
        body.append('<rect x="%d" y="%d" width="%.1f" height="20" fill="#16A085"/>' % (x0, y, bwmax * n / items[0][1]))
        body.append(text(int(x0 + bwmax * n / items[0][1] + 6), y + 15, '%d (%.0f %%)' % (n, 100.0 * n / len(rows)), 12, 'start', 'bold'))
    body.append(text(W // 2, H - 14, 'Method = the main detection method of the phase in which the bug was found.', 11))
    open(os.path.join(DIR, 'bug_detection.svg'), 'w', encoding='utf-8', newline='\n').write(
        svg(W, H, '\n'.join(body), 'CAN FD controller - RTL bugs per detection method'))
    print('%d bugs; charts written to %s' % (len(rows), DIR))


if __name__ == '__main__':
    main()

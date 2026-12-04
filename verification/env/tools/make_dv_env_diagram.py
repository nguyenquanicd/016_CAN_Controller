#!/usr/bin/env python3
"""Write the block diagrams of the DV specification (spec/VLSIT_CAN_FD_CONTROLLER_DV_SPEC.md).

Output, all in spec/figures/dv_env/:
  dv_env_diagram.drawio      one draw.io file, three pages (editable source)
  dv_env_p1_system.svg       page 1: system simulation environment with the internals of every component
  dv_env_p2_levels.svg       page 2: verification levels, the oracle of each level and how each oracle is qualified
  dv_env_p3_verdict.svg      page 3: how a run gets its verdict (pass rule of run_system.py)

The draw.io pages and the SVG files are written from the same geometry, so they show the same drawing.
Every block names a file that exists in verification/ (checked by the DV specification, section 3).
Straight edges only; the SVG renderer is part of this script. Standard library only.

Usage: python make_dv_env_diagram.py
"""
import os
import xml.sax.saxutils as sx

HERE = os.path.dirname(os.path.abspath(__file__))
OUTDIR = os.path.normpath(os.path.join(HERE, '..', '..', '..', 'spec', 'figures', 'dv_env'))

C_TEST = '#DAE8FC'    # test layer, sequences
C_DUT = '#FFE6CC'     # design under test
C_REF = '#D5E8D4'     # independent reference (BFM, models)
C_CHK = '#F8CECC'     # checker / oracle
C_ENV = '#F5F5F5'     # frames
C_TOOL = '#E1D5E7'    # runner, evidence
C_QUAL = '#FFF2CC'    # qualification
C_NONE = '#EEEEEE'    # not run / no result
C_WHITE = '#FFFFFF'

FONT = 11
LINE = 13.5
CHAR_W = 6.0


class Page:
    def __init__(self, name, width, height):
        self.name = name
        self.w = width
        self.h = height
        self.boxes = {}
        self.order = []
        self.edges = []

    def box(self, key, x, y, w, h, text, fill=C_WHITE, frame=False, bold=False, align='center'):
        self.boxes[key] = dict(x=x, y=y, w=w, h=h, text=text, fill=fill, frame=frame, bold=bold, align=align)
        self.order.append(key)
        return key

    def edge(self, a, b, label='', dashed=False, both=False, color='#000000'):
        self.edges.append(dict(a=a, b=b, label=label, dashed=dashed, both=both, color=color))


def wrap(text, width_px):
    """Wrap each explicit line to the box width (same estimate for draw.io and SVG)."""
    maxc = max(8, int((width_px - 10) / CHAR_W))
    out = []
    for raw in text.split('\n'):
        words = raw.split(' ')
        cur = ''
        for wd in words:
            if not cur:
                cur = wd
            elif len(cur) + 1 + len(wd) <= maxc:
                cur += ' ' + wd
            else:
                out.append(cur)
                cur = wd
        out.append(cur)
    return out


def ports(pa, pb):
    """Connection points on the facing sides of two boxes: (x1, y1, x2, y2, exit, entry)."""
    ax0, ax1, ay0, ay1 = pa['x'], pa['x'] + pa['w'], pa['y'], pa['y'] + pa['h']
    bx0, bx1, by0, by1 = pb['x'], pb['x'] + pb['w'], pb['y'], pb['y'] + pb['h']
    ox0, ox1 = max(ax0, bx0), min(ax1, bx1)
    oy0, oy1 = max(ay0, by0), min(ay1, by1)
    if ox1 - ox0 >= 20:                       # horizontal overlap: vertical edge
        x = (ox0 + ox1) / 2.0
        if ay1 <= by0:
            return x, ay1, x, by0, ((x - ax0) / pa['w'], 1.0), ((x - bx0) / pb['w'], 0.0)
        return x, ay0, x, by1, ((x - ax0) / pa['w'], 0.0), ((x - bx0) / pb['w'], 1.0)
    if oy1 - oy0 >= 16:                       # vertical overlap: horizontal edge
        y = (oy0 + oy1) / 2.0
        if ax1 <= bx0:
            return ax1, y, bx0, y, (1.0, (y - ay0) / pa['h']), (0.0, (y - by0) / pb['h'])
        return ax0, y, bx1, y, (0.0, (y - ay0) / pa['h']), (1.0, (y - by0) / pb['h'])
    # no overlap: bottom/top centres
    if ay1 <= by0:
        return (ax0 + ax1) / 2, ay1, (bx0 + bx1) / 2, by0, (0.5, 1.0), (0.5, 0.0)
    return (ax0 + ax1) / 2, ay0, (bx0 + bx1) / 2, by1, (0.5, 0.0), (0.5, 1.0)


# ---------------------------------------------------------------- draw.io writer
def drawio_page(pg, pid):
    cells = ['<mxCell id="0"/>', '<mxCell id="1" parent="0"/>']
    for k in pg.order:
        b = pg.boxes[k]
        style = ('rounded=0;whiteSpace=wrap;html=1;fontSize=%d;strokeWidth=%d;strokeColor=#000000;fillColor=%s;align=%s;'
                 'verticalAlign=%s;spacing=4;%s' % (FONT + (1 if b['frame'] else 0), 2 if b['frame'] else 1, b['fill'],
                                                    'left' if b['align'] == 'left' else 'center',
                                                    'top' if b['frame'] else 'middle',
                                                    'fontStyle=1;' if (b['frame'] or b['bold']) else ''))
        val = '&lt;br&gt;'.join(sx.escape(s, {'"': '&quot;'}) for s in wrap(b['text'], b['w']))
        cells.append('<mxCell id="%s_%s" value="%s" style="%s" vertex="1" parent="1"><mxGeometry x="%d" y="%d" width="%d" '
                     'height="%d" as="geometry"/></mxCell>' % (pid, k, val, style, b['x'], b['y'], b['w'], b['h']))
    for i, e in enumerate(pg.edges):
        pa, pb = pg.boxes[e['a']], pg.boxes[e['b']]
        _, _, _, _, ex, en = ports(pa, pb)
        style = ('endArrow=classic;html=1;strokeWidth=1.5;strokeColor=%s;fontSize=10;labelBackgroundColor=#FFFFFF;'
                 'exitX=%.3f;exitY=%.3f;exitDx=0;exitDy=0;entryX=%.3f;entryY=%.3f;entryDx=0;entryDy=0;%s%s'
                 % (e['color'], ex[0], ex[1], en[0], en[1], 'dashed=1;' if e['dashed'] else '',
                    'startArrow=classic;' if e['both'] else ''))
        cells.append('<mxCell id="%s_e%d" value="%s" style="%s" edge="1" parent="1" source="%s_%s" target="%s_%s">'
                     '<mxGeometry relative="1" as="geometry"/></mxCell>'
                     % (pid, i, sx.escape(e['label'], {'"': '&quot;'}), style, pid, e['a'], pid, e['b']))
    return ('<diagram name="%s" id="%s"><mxGraphModel dx="1400" dy="900" grid="1" gridSize="10" guides="1" tooltips="1" '
            'connect="1" arrows="1" fold="1" page="1" pageScale="1" pageWidth="%d" pageHeight="%d" math="0" shadow="0">'
            '<root>%s</root></mxGraphModel></diagram>' % (sx.escape(pg.name), pid, pg.w, pg.h, ''.join(cells)))


# ---------------------------------------------------------------- SVG writer
def svg_page(pg):
    o = ['<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d" '
         'font-family="Helvetica, Arial, sans-serif" font-size="%d">' % (pg.w, pg.h, pg.w, pg.h, FONT),
         '<defs><marker id="arr" viewBox="0 0 10 10" refX="10" refY="5" markerWidth="7" markerHeight="7" '
         'orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#000"/></marker></defs>',
         '<rect x="0" y="0" width="%d" height="%d" fill="#FFFFFF"/>' % (pg.w, pg.h)]
    for k in pg.order:
        b = pg.boxes[k]
        o.append('<rect x="%d" y="%d" width="%d" height="%d" fill="%s" stroke="#000" stroke-width="%d"/>'
                 % (b['x'], b['y'], b['w'], b['h'], b['fill'], 2 if b['frame'] else 1))
        lines = wrap(b['text'], b['w'])
        bold = b['frame'] or b['bold']
        if b['frame']:
            y0 = b['y'] + 16
        else:
            y0 = b['y'] + b['h'] / 2.0 - (len(lines) - 1) * LINE / 2.0 + 4
        for j, s in enumerate(lines):
            if b['align'] == 'left':
                x, anchor = b['x'] + 6, 'start'
            else:
                x, anchor = b['x'] + b['w'] / 2.0, 'middle'
            o.append('<text x="%.1f" y="%.1f" text-anchor="%s"%s>%s</text>'
                     % (x, y0 + j * LINE, anchor, ' font-weight="bold"' if bold else '', sx.escape(s)))
    for e in pg.edges:
        x1, y1, x2, y2, _, _ = ports(pg.boxes[e['a']], pg.boxes[e['b']])
        o.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.5"%s marker-end="url(#arr)"%s/>'
                 % (x1, y1, x2, y2, e['color'], ' stroke-dasharray="6,4"' if e['dashed'] else '',
                    ' marker-start="url(#arr)"' if e['both'] else ''))
        if e['label']:
            mx, my = (x1 + x2) / 2.0, (y1 + y2) / 2.0
            tw = len(e['label']) * 5.6 + 6
            o.append('<rect x="%.1f" y="%.1f" width="%.1f" height="14" fill="#FFFFFF"/>' % (mx - tw / 2, my - 10, tw))
            o.append('<text x="%.1f" y="%.1f" text-anchor="middle" font-size="10">%s</text>'
                     % (mx, my + 1, sx.escape(e['label'])))
    o.append('</svg>')
    return '\n'.join(o)


# ---------------------------------------------------------------- page 1: system environment
def page_system():
    p = Page('1 System environment', 1920, 1390)
    p.box('title', 40, 10, 1840, 30, 'System simulation environment (verification/env/system, verification/tests/system) - '
          'one Verilator build per test; colours: blue test layer, orange DUT, green independent reference, red checker',
          C_WHITE, bold=True)
    # test layer
    p.box('tb', 40, 60, 600, 95, 'Test layer: tests/system/tb_sys_NAME.sv\n62 sources; 62 builds in env/system_tests.txt '
          '(+ tb_sys_bfm, tb_sys_bfm5, tb_sys_rand_big outside the list)\nheader: purpose, checks, requirements; '
          'case_begin / chk / case_end; prints TB PASS|TB FAIL: N checks, E errors', C_TEST)
    p.box('err', 40, 190, 290, 80, 'sys_err_env.svh\nSOF-counted injector: kind 1 force recessive, 2 force dominant, '
          '3 flip; inj_left, inj_off, inj_len 400 ns; reopen, pat', C_TEST)
    p.box('rx', 350, 190, 290, 80, 'sys_rx_env.svh\nput_sf, put_ef, cfg_rx, pop_fifo; RAM map SF 0x0, EF 0x10, FIFO0 0x40, '
          'FIFO1 0x400', C_TEST)
    p.box('env', 670, 60, 1210, 210, 'sys_env.svh (included in every test)\n\ninstances: n0, n1, n2 (can_node, CAN_RST_DLY '
          '0 / 37 / 81), bfm (can_bfm, DEV = BFM_DEV), bus (can_bus, D0..D3)\nverdict: case_begin(id, title), chk(cond, what), '
          'case_end()\nnode wrappers: n_configure (also bus.mon.cfg_node), n_put_tx, n_tx_request, n_apb_write / read, '
          'n_rx0_pop, n_wait_tx_done, n_ecnt\nframe helpers: frame_t, mk_std, mk_ext, mk_fd, rand_data, dlc_bytes, check_rx, '
          'send_frame (put, request, wait 3 ms, chk), expect_rx, expect_rx_empty, frames_on_bus\nmonitor set-up: cfg_clock '
          '(largest node deviation); scoreboard sb_process, sb_allow_unmatched(why)', C_TEST, align='left')
    p.edge('tb', 'env', 'include')
    p.edge('tb', 'err', 'include')
    p.edge('tb', 'rx', 'include')
    # three DUT nodes
    halfs = ['12.5375', '12.5', '12.4625']
    rst = [0, 37, 81]
    y = 310
    for k in range(3):
        x = 40 + k * 460
        p.box('n%d' % k, x, y, 440, 420, 'can_node N%d (env/system/can_node.sv)' % k, C_ENV, frame=True)
        p.box('apb%d' % k, x + 12, y + 32, 160, 92, 'APB driver tasks\napb_write / apb_read (wait pready)\nconfigure, poll_sts,\n'
              'tx_request, rx0_pop,\nwait_tx_done, read_ecnt', C_TEST)
        p.box('ram%d' % k, x + 12, y + 136, 160, 78, 'Message RAM model\n16K x 32, byte enable\nack after random 0..3\n'
              '+ ram_extra clocks', C_REF)
        p.box('clk%d' % k, x + 12, y + 226, 160, 78, 'clk_bus 10 ns (bus_clk_en)\nclk_can half %s ns\nbus reset 100 ns,\n'
              'CAN reset +%d ns' % (halfs[k], rst[k]), C_WHITE)
        p.box('dut%d' % k, x + 196, y + 50, 130, 254, 'DUT\nm_canfd_top\n\nparameters from build defines: TS_W_N, TS_EXT_N, '
              'TT_EN_N, SAF_LOCK_N, SAF_MASK_N, IRQ_INJ_N, DCLS_HELD_N, TXH_PIPE_N%d' % k, C_DUT)
        p.box('pin%d' % k, x + 344, y + 130, 84, 90, 'o_can_tx\ni_can_rx\no_irq_0/1\nclk stop,\nwake', C_WHITE)
        p.box('knob%d' % k, x + 12, y + 316, 314, 92, 'Test knobs: ts_ext, tt_evt, saf_inj, dma_ack_rx0, mram_err_cor / unc, '
              'stop_req, trcv_wake. Ties: i_can_rx_b 1, DMA acks rx1 / tx / txe 0.\nWatches (printed, not judged): '
              'DCLS_WATCH, HELD_WATCH', C_WHITE, align='left')
        p.edge('apb%d' % k, 'dut%d' % k, 'APB4', both=True)
        p.edge('ram%d' % k, 'dut%d' % k, 'mram', both=True)
        p.edge('clk%d' % k, 'dut%d' % k, 'clk, rst')
        p.edge('dut%d' % k, 'pin%d' % k, '')
    p.edge('env', 'n1', 'hierarchical task calls n0 / n1 / n2', dashed=True, color='#6C8EBF')
    # reference node
    x = 1420
    p.box('bfm', x, y, 460, 420, 'Reference node can_bfm (env/system/can_bfm.sv), bus port 3\n'
          'written from ISO 11898-1:2024, shares only can_iso_pkg with the monitor', C_REF, frame=True)
    p.box('bfm_bt', x + 12, y + 50, 210, 96, 'Bit timing: TQ_NS 25, DEV\nnominal 80 tq, SP 70, SJW 10\ndata 20/16/4 (2 Mbit/s)\n'
          'or 8/6/2 (5 Mbit/s)', C_WHITE)
    p.box('bfm_eng', x + 238, y + 50, 210, 96, 'Engine: arbitration, bit error, ACK as receiver, ACK error + retry, error and '
          'overload flags, F-16 nominal flag, resync', C_WHITE)
    p.box('bfm_api', x + 12, y + 160, 210, 110, 'API: configure(data_mbit), send(fd, ext, id, rtr, dlc, data, brs, esi, flip), '
          'wait_done, pop_rx; tx_log for the scoreboard', C_TEST)
    p.box('bfm_knob', x + 238, y + 160, 210, 110, 'Knobs: ack_en, err_en, err_passive, max_tx_tries 16, early_sof\n'
          'qualification only: fault_flag_data_rate, force_bit_error_at', C_WHITE)
    p.box('bfm_nm', x + 12, y + 284, 436, 124, 'Not modelled: transmitter delay compensation (loop delay must stay below the '
          'data sample point), TEC / REC, error-passive state (test sets err_passive), bus-off, overload requests.\n'
          'Final line: BFM SUMMARY tx_ok tx_err arb_lost rx_ok rx_err flags ack_errors overloads', C_NONE, align='left')
    p.edge('env', 'bfm', 'send / pop_rx / knobs', dashed=True, color='#6C8EBF')
    # bus
    yb = 780
    p.box('bus', 40, yb, 1840, 170, 'Bus model can_bus (env/system/can_bus.sv)', C_ENV, frame=True)
    p.box('bus_and', 60, yb + 35, 420, 120, 'Wired AND with forcing\nbus = ((tx0_d & tx1_d & tx2_d & tx3_d) | inj_rec) & '
          '~inj_dom', C_WHITE)
    p.box('bus_dly', 500, yb + 35, 420, 120, 'Per-port one-way delay D0..D3 (BUS_D0..3 macros)\nrxN = bus & ~rxdN, delayed '
          'per port\n(rx3 of the reference node has no rxd input)', C_WHITE)
    p.box('bus_inj', 940, yb + 35, 420, 120, 'Disturbance inputs, driven by the tests and by the sys_err_env injector\n'
          'inj_dom, inj_rec (whole bus)\nrxd0..rxd2 (receive pin of one node)', C_TEST)
    p.box('bus_rec', 1380, yb + 35, 480, 120, 'Edge recorder\nframe closes after 18 us recessive; frame_count unbounded;\n'
          'edges of the last 256 frames x 4096 kept; frames_on_bus()', C_WHITE)
    for k in range(3):
        p.edge('pin%d' % k, 'bus', 'tx%d / rx%d' % (k, k), both=True)
    p.edge('bfm_nm', 'bus', 'tx3 / rx3', both=True)
    # monitor
    ym = 1000
    p.box('mon', 40, ym, 1100, 300, 'Passive monitor can_bus_monitor (env/system/can_bus_monitor.sv, instance bus.mon) - '
          'reads only bus, inj_dom, inj_rec, rxd0..2', C_CHK, frame=True)
    p.box('mon_s', 60, ym + 35, 250, 120, 'Sampler\ntq 25 ns; nominal tn 2000, SP 1750, SJW 250 ns; data 2 / 5 Mbit/s\nhard '
          'sync at SOF and in IFS; SJW resync; clk_dev from cfg_clock', C_WHITE)
    p.box('mon_d', 325, ym + 35, 250, 120, 'Decoders (can_iso_pkg)\niso_rx: ISO\nrxn: non-ISO (not qualified)\nthe decoder '
          'without violations is kept', C_WHITE)
    p.box('mon_c', 590, ym + 35, 530, 120, 'Checks 1..15: edge phase, data-phase off-grid edge, F-16 flag position, frame '
          'coding (stuff, fixed stuff, form, CRC, stuff count), transmitter conformance, error flag length, dominant run '
          'length, late flag, delimiter bits, overload in intermission / after a valid frame, bit rate switch', C_WHITE)
    p.box('mon_x', 60, ym + 170, 515, 115, 'Excuse rule\nstructural finding excused only while forced (inj_dom / inj_rec '
          'active or released < 2 tn ago);\ncoding finding excused during an injection episode or a test allowance '
          'bus.mon.allow()', C_WHITE, align='left')
    p.box('mon_o', 590, ym + 170, 530, 115, 'Outputs\nrecords rec_t (id, xtd, rtr, fdf, brs, esi, dlc, data, valid, acked, '
          't_sof, t_end) pushed when the CRC matches\nfindings: n_fail lines "TB FAIL [BUSMON] ..."\n'
          'BUSMON SUMMARY: frames valid fd brs ack_errors error_frames ... excused fail', C_WHITE, align='left')
    p.edge('bus', 'mon', 'bus level, injector controls')
    # scoreboard: flow upward, 2 columns x 3 rows
    p.box('sb', 1170, ym, 710, 300, 'Bus scoreboard (sys_env.svh sb_process)', C_CHK, frame=True)
    p.box('sb5', 1190, ym + 35, 670, 70, 'BUSMON-SB SUMMARY: frames matched declared unmatched.\nThe RAM is the testbench '
          'model: the scoreboard never reads a DUT register.', C_WHITE, align='left')
    p.box('sb4', 1190, ym + 125, 320, 70, '4. matched / declared (sb_allow_unmatched) / unmatched -> TB FAIL [BUSMON-SB]',
          C_WHITE)
    p.box('sb3', 1540, ym + 125, 320, 70, '3. if none: search bfm.tx_log with the same field rules', C_WHITE)
    p.box('sb1', 1190, ym + 215, 320, 70, '1. new monitor record\n(on every rec_n change, and once in final)', C_WHITE)
    p.box('sb2', 1540, ym + 215, 320, 70, '2. search every RAM word of N0..N2 for an element with the same id, xtd, rtr, '
          'fdf, brs, dlc, data', C_WHITE)
    p.edge('mon_o', 'sb1', 'rec_t')
    p.edge('sb1', 'sb2', '')
    p.edge('sb2', 'sb3', 'no match')
    p.edge('sb3', 'sb4', '')
    p.edge('sb4', 'sb5', '')
    # bottom row
    yr = 1320
    p.box('pkg', 40, yr, 420, 60, 'can_iso_pkg.sv: encode, CRC15/17/21, dynamic + fixed stuffing, stuff count, iso_rx '
          'streaming decoder', C_REF)
    p.box('qual', 490, yr, 470, 60, 'tests/env_qual: tb_iso_pkg_qual (384 rows, 77754 single-bit flips), tb_busmon_qual '
          '(9 scenarios), 10 package mutants; reference models/can_frame_model.py', C_QUAL)
    p.box('run', 990, yr, 470, 60, 'env/run_system.py: Verilator build + run; PASS = exit 0, TB PASS with N > 0, no TB FAIL, '
          'BUSMON fail=0, BUSMON-SB unmatched=0', C_TOOL)
    p.box('evi', 1490, yr, 390, 60, 'sim/RUN_ID/: run.log, build.log, receipt.json, command.json, input_hashes.json, '
          'tool_versions.json; suite summary.json', C_TOOL)
    p.edge('qual', 'pkg', 'qualifies')
    p.edge('run', 'evi', '')
    return p


# ---------------------------------------------------------------- page 2: verification levels
def page_levels():
    p = Page('2 Verification levels and oracles', 1920, 900)
    p.box('title', 40, 10, 1840, 30, 'Verification levels, the oracle of each level and how each oracle is qualified - '
          'status of 2026-12-03 in brackets; grey = no measured result', C_WHITE, bold=True)
    cols = [40, 410, 780, 1150, 1520]
    w = 360
    p.box('L0', cols[0], 60, w, 40, 'Level 0 - independent models', C_ENV, frame=True)
    p.box('L1', cols[1], 60, w, 40, 'Oracle qualification (no DUT)', C_ENV, frame=True)
    p.box('L2', cols[2], 60, w, 40, 'Level 1 - unit (module) tests', C_ENV, frame=True)
    p.box('L3', cols[3], 60, w, 40, 'Level 2 - block integration', C_ENV, frame=True)
    p.box('L4', cols[4], 60, w, 40, 'Level 3 - system (3 DUT nodes)', C_ENV, frame=True)
    p.box('m_frame', cols[0], 120, w, 120, 'models/can_frame_model.py\nISO 11898-1:2024 frame encoder written from the '
          'standard: layout, CRC, dynamic and fixed stuffing, stuff count\nmodes: vectors, isovectors, randvectors, selftest',
          C_REF)
    p.box('m_bt', cols[0], 260, w, 100, 'models/can_bit_timing_model.py, can_osc_tolerance.py\ncycle model of the bit timing '
          'logic; oscillator tolerance formulas of ISO 7.3.6', C_REF)
    p.box('m_other', cols[0], 380, w, 130, 'models/can_rx, can_tx, can_tt, can_dma, can_pn, can_safety\nself-checks only '
          '(15 / 17 / 22 / 17 / 16 checks); used for specification figures, NOT used by any test', C_NONE)
    p.box('m_self', cols[0], 530, w, 80, 'run_regression.py rows 1-6: model self-tests and vectors\n(no stored log; '
          'result not retained)', C_NONE)
    p.box('q_pkg', cols[1], 120, w, 120, 'tb_iso_pkg_qual.sv\nSV encoder = model wire bits (E1); decoder reads back (D1); '
          'missing ACK = V_ACK (D2); every single-bit flip is a violation (D3)\n[PASS: 384 rows, 77754 of 77754 flips]', C_QUAL)
    p.box('q_mut', cols[1], 260, w, 100, 'Package mutants (run_busmon_qual.py)\n10 mutants of can_iso_pkg.sv: CRC init / '
          'poly, SBC parity, stuffing, decoder checks\n[10 of 10 killed, per-mutant folders]', C_QUAL)
    p.box('q_mon', cols[1], 380, w, 130, 'tb_busmon_qual.sv (4 BFMs, no DUT)\npositive: clean, clean5, arb, noack -> fail=0\n'
          'negative: flip, clkdev, rate, dlate -> findings; dok = control of dlate\n[PASS: all 9 scenarios]', C_QUAL)
    p.box('q_txh', cols[1], 530, w, 80, 'run_txh_functions.py\n294144 function comparisons vs frozen baseline Tx handler '
          '[0 mismatches; 1 mutant detected]', C_QUAL)
    p.box('u_reg', cols[2], 120, w, 120, 'run_regression.py, 21 unit testbenches, 44 TESTS rows + 7 model / elaboration rows\n'
          'oracle per row: pass pattern + no "FAIL"; btl_sample rows: check_offset()\n[44 of 44 rows PASS with logs; 7 rows '
          'no stored evidence]', C_TEST)
    p.box('u_bsp', cols[2], 260, w, 100, 'm_canfd_bsp co-simulation with vectors of can_frame_model.py\nbsp_frame_tx / '
          'bsp_frame_rx [96 frames, 0 failures each]; bsp_rand [924 cases]', C_TEST)
    p.box('u_btl', cols[2], 380, w, 130, 'Bit timing sweeps\nbtl_osc / btl_oscfd at 0.9 x the ISO tolerance limit: 0 wrong '
          'samples; *_out rows at 4 x / 6 x the limit must give wrong samples (oracle sensitivity)', C_TEST)
    p.box('u_elab', cols[2], 530, w, 80, 'param_elab: yosys-slang elaboration of 35 parameter configurations\n'
          '(36 log files of 0 bytes; result not retained)', C_NONE)
    p.box('b_txh', cols[3], 120, w, 160, 'tests/txh_pipeline/tb_txh_pipeline.sv (iverilog)\n17 cases: port-driven Tx '
          'arbitration, flush, RAM / CDC integration; PIPE 0 / 1 / 2\n[186 checks each, 0 errors]\nchecker qualification: '
          'known-bad observation per case [17 of 17 detected]', C_TEST)
    p.box('b_chk', cols[3], 300, w, 100, 'check_txh_pipeline.py (waveform audit, 21-build matrix)\ncannot run: '
          'txh_pipe_before_* runs and review/ folder absent', C_NONE)
    p.box('s_reg', cols[4], 120, w, 120, 'system_tests.txt: 62 builds, 3 DUT nodes + reference node + monitor + scoreboard\n'
          'oracle: test checks + monitor + scoreboard\n[44 PASS, 18 FAIL]', C_TEST)
    p.box('s_bfm', cols[4], 260, w, 100, 'tb_sys_bfm, tb_sys_bfm5 (DUT against the reference node)\ncases B1-B8 '
          '[TB PASS 4446 checks; BUSMON fail=0; SB 127 / 128 matched]', C_TEST)
    p.box('s_rand', cols[4], 380, w, 130, 'tb_sys_rand_big (constrained random)\nsingle 40 %, contend 20 %, burst 20 %, '
          'fault 20 %; +SEED, +ITER\n[no retained run]', C_NONE)
    p.box('s_cov', cols[4], 530, w, 80, 'run_sys_coverage.py, run_bsp_coverage.py\nline + toggle coverage scripts '
          '[no coverage result exists]', C_NONE)
    p.box('ind', 40, 640, 1840, 240, 'Oracle independence (who checks what, and from which source)', C_ENV, frame=True)
    p.box('i1', 60, 675, 430, 190, 'Test checks (chk)\nsource: the specification (HDS register map, software flows) and the '
          'test author\nreads: DUT registers through APB, RAM model\nrisk: written by the same team as the RTL; a check '
          'missing from the test is invisible', C_TEST, align='left')
    p.box('i2', 510, 675, 430, 190, 'Bus monitor\nsource: ISO 11898-1:2024 only (can_iso_pkg)\nreads: the wire and the '
          'injector controls, never a DUT signal\nqualified: 384 vectors, 77754 flips, 10 mutants, 9 scenarios\nlimit: does '
          'not judge which node must flag; non-ISO decoder not qualified', C_CHK, align='left')
    p.box('i3', 960, 675, 430, 190, 'Bus scoreboard\nsource: what software asked for (Tx elements in the testbench RAM, '
          'bfm.tx_log)\nreads: monitor records + testbench RAM\nlimit: searches every RAM word (not only Tx buffers); no '
          'check that every requested frame appeared; hardware-built frames (TT reference message) need '
          'sb_allow_unmatched, which no test calls', C_CHK, align='left')
    p.box('i4', 1410, 675, 450, 190, 'Reference node\nsource: ISO 11898-1:2024 only; no DUT code\nrole: transmitter and '
          'receiver that the DUT must interoperate with (tb_sys_bfm)\nqualified: tb_busmon_qual scenarios with 4 BFMs\n'
          'limit: no TDC, TEC / REC, bus-off; active only in tb_sys_bfm / bfm5 (idle recessive tx3 in the other tests)',
          C_REF, align='left')
    p.edge('m_frame', 'q_pkg', 'vectors')
    return p


# ---------------------------------------------------------------- page 3: verdict flow
def page_verdict():
    p = Page('3 Verdict of a run', 1920, 700)
    p.box('title', 40, 10, 1840, 30, 'How one system run gets its verdict (env/run_system.py) and how a suite is summarised '
          '(env/run_system_suite.py)', C_WHITE, bold=True)
    p.box('src5', 520, 60, 520, 60, 'Build: verilator --binary --timing; timeout 1200 s; needs >= 2 GiB free disk', C_WHITE)
    p.box('src1', 40, 150, 400, 80, 'Test checks: chk(cond, what)\nprints FAIL [case] what; final line\nTB PASS|TB FAIL: N '
          'checks, E errors', C_TEST)
    p.box('src2', 40, 250, 400, 80, 'Bus monitor (final)\nTB FAIL [BUSMON] ... per finding\nBUSMON SUMMARY ... fail=K', C_CHK)
    p.box('src3', 40, 350, 400, 80, 'Bus scoreboard\nTB FAIL [BUSMON-SB] per unmatched frame\nBUSMON-SB SUMMARY ... '
          'unmatched=U', C_CHK)
    p.box('src4', 40, 450, 400, 80, 'Simulator process\nexit code; timeout VLSIT_SIM_TIMEOUT_S (1800 s)', C_WHITE)
    p.box('rule', 520, 140, 520, 400, 'Pass rule (run_system.py) - all must hold', C_TOOL, frame=True)
    p.box('r1', 540, 180, 480, 56, '1. simulator exit code 0', C_WHITE)
    p.box('r2', 540, 250, 480, 56, '2. "TB PASS: N checks, 0 errors" with N > 0', C_WHITE)
    p.box('r3', 540, 320, 480, 56, '3. no "TB FAIL" anywhere in run.log', C_WHITE)
    p.box('r4', 540, 390, 480, 56, '4. a "BUSMON SUMMARY: ... fail=0" line', C_WHITE)
    p.box('r5', 540, 460, 480, 56, '5. a "BUSMON-SB SUMMARY: ... unmatched=0" line', C_WHITE)
    p.box('st', 1120, 60, 360, 480, 'status in receipt.json\n\npass\nsimulation_failed\nbuild_failed\nbuild_timeout\n'
          'simulation_timeout\n\nconsole: RESULT: top status checks= n run= id', C_TOOL)
    p.box('rc', 1560, 60, 320, 220, 'receipt.json\nrun_id, build / run argv, environment, test and filelist SHA-256, '
          'timeouts, exit codes, elapsed, busmon, busmon_sb, checks, resource_usage (its waveform field is a constant '
          '"not_captured")', C_TOOL, align='left')
    p.box('suite', 1560, 320, 320, 220, 'run_system_suite.py @system_tests.txt\nserial; per build: log, receipt; deletes '
          'build intermediates; summary.json row per build; exit 0 only if every row is pass\n(make system-all)', C_TOOL,
          align='left')
    p.box('note', 40, 580, 1840, 90, 'What the rule does not catch: a test whose checks are too weak still passes (N > 0 is '
          'the only strength requirement); the scoreboard does not report requested frames that never appeared; the watches '
          'DCLS_WATCH / HELD_WATCH are printed but not judged; the monitor excuses coding findings during an injection episode '
          'or an allowance. Section 9 of the DV specification lists these limits.', C_NONE, align='left')
    for s in ('src1', 'src2', 'src3', 'src4'):
        p.edge(s, 'rule', '')
    p.edge('src5', 'st', 'error', dashed=True)
    p.edge('rule', 'st', 'verdict')
    p.edge('st', 'rc', '')
    p.edge('st', 'suite', '')
    return p


def main():
    os.makedirs(OUTDIR, exist_ok=True)
    pages = [page_system(), page_levels(), page_verdict()]
    names = ['dv_env_p1_system.svg', 'dv_env_p2_levels.svg', 'dv_env_p3_verdict.svg']
    xml = ['<mxfile host="make_dv_env_diagram.py" version="1">']
    for i, pg in enumerate(pages):
        xml.append(drawio_page(pg, 'p%d' % (i + 1)))
        with open(os.path.join(OUTDIR, names[i]), 'w', encoding='utf-8', newline='\n') as f:
            f.write(svg_page(pg))
    xml.append('</mxfile>')
    out = os.path.join(OUTDIR, 'dv_env_diagram.drawio')
    with open(out, 'w', encoding='utf-8', newline='\n') as f:
        f.write('\n'.join(xml))
    nb = sum(len(p.boxes) for p in pages)
    ne = sum(len(p.edges) for p in pages)
    print('written %s (%d pages, %d blocks, %d edges) and %s' % (out, len(pages), nb, ne, ', '.join(names)))


if __name__ == '__main__':
    main()

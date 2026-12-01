#!/usr/bin/env python3
"""Write figures/sys_tb_block_diagram.drawio: the block diagram of the multi-node simulation environment (section 15.5).

The diagram has three CAN nodes (each a m_canfd_top with its APB driver, message RAM model, clock and reset generator,
interrupt monitor and node scoreboard), the CAN bus model (wired AND, per-node delay, error and ACK injector, bit monitor),
the test sequencer and the checker side (reference model vectors, scoreboard, waveform and log). Plain draw.io XML.
"""
import os
import xml.sax.saxutils as sx

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'figures', 'sys_tb_block_diagram.drawio')

cells = []
_id = [1]


def nid():
    _id[0] += 1
    return 'c%d' % _id[0]


BOX = 'rounded=0;whiteSpace=wrap;html=1;fontSize=13;strokeWidth=2;strokeColor=#000000;fillColor=%s;align=center;verticalAlign=middle;'
FRAME = 'rounded=0;whiteSpace=wrap;html=1;fontSize=15;fontStyle=1;strokeWidth=2;strokeColor=#000000;fillColor=%s;align=center;verticalAlign=top;'
EDGE = 'endArrow=classic;html=1;strokeWidth=2;strokeColor=#000000;fontSize=11;%s'


def box(x, y, w, h, text, fill='#FFFFFF', frame=False):
    i = nid()
    style = (FRAME if frame else BOX) % fill
    cells.append('<mxCell id="%s" value="%s" style="%s" vertex="1" parent="1"><mxGeometry x="%d" y="%d" width="%d" height="%d" as="geometry"/></mxCell>'
                 % (i, sx.escape(text, {'"': '&quot;'}).replace('\n', '&lt;br&gt;'), style, x, y, w, h))
    return i


def edge(a, b, label='', dashed=False, both=False, color='#000000'):
    i = nid()
    extra = ('dashed=1;' if dashed else '') + ('startArrow=classic;' if both else '')
    style = (EDGE % extra).replace('#000000', color, 1)
    cells.append('<mxCell id="%s" value="%s" style="%s" edge="1" parent="1" source="%s" target="%s"><mxGeometry relative="1" as="geometry"/></mxCell>'
                 % (i, sx.escape(label), style, a, b))


# ---- test side
seq = box(40, 20, 430, 80, 'Test sequencer (SystemVerilog program)\ntest_classic, test_fd, test_noniso\nscenario steps SYS-x-nn, software model of the driver flows', '#DAE8FC')
ref = box(520, 20, 330, 80, 'Reference model\ncan_frame_model.py golden wire bits\nClassic, ISO FD, non-ISO FD', '#FFF2CC')
chk = box(900, 20, 330, 80, 'Checker and scoreboard\nframe compare, Rx element compare,\ncounter and flag rules, assertions', '#F8CECC')
log = box(1280, 20, 330, 80, 'Evidence\nFST waveforms per test, bus log,\nmessage RAM dumps, coverage', '#E1D5E7')
edge(ref, chk, 'expected bits')

# ---- three nodes
nodes = []
for k in range(3):
    x = 40 + k * 600
    frame = box(x, 150, 540, 420, 'CAN node N%d' % k, '#F5F5F5', frame=True)
    apb = box(x + 15, 205, 140, 65, 'APB driver\nCSR read and write,\nsoftware flows', '#DAE8FC')
    ram = box(x + 15, 305, 140, 65, 'Message RAM model\nwait states, ECC error\ninjection, dump', '#D5E8D4')
    clk = box(x + 15, 405, 140, 65, 'Clock and reset\nCLK_BUS, CLK_CAN\n(own ppm offset)', '#FFFFFF')
    dut = box(x + 195, 255, 150, 150, 'DUT\nm_canfd_top\nN%d' % k, '#FFE6CC')
    irq = box(x + 385, 205, 140, 65, 'Interrupt and event\nmonitor\no_irq_0, o_irq_1', '#F8CECC')
    sb = box(x + 385, 305, 140, 65, 'Node scoreboard\nTx expect queue,\nRx element reader', '#F8CECC')
    trx = box(x + 195, 450, 150, 50, 'Transceiver pins\no_can_tx, i_can_rx', '#FFFFFF')
    edge(apb, dut, 'APB4', both=True)
    edge(ram, dut, 'o_mram_*, i_mram_*', both=True)
    edge(clk, dut, 'clk, rst_n')
    edge(dut, irq, 'irq, wake, ack')
    edge(sb, ram, 'read elements', dashed=True)
    edge(dut, trx, '')
    edge(seq, apb, '', dashed=True, color='#6C8EBF')
    nodes.append((dut, trx, sb, irq))
    edge(sb, chk, '', dashed=True, color='#B85450')

# ---- bus model
bus = box(40, 620, 1740, 250, 'CAN bus model (wired AND)', '#F5F5F5', frame=True)
wand = box(740, 690, 340, 70, 'Wired AND\ncan_bus = tx0 & tx1 & tx2 (dominant 0)', '#FFFFFF')
delays = []
for k in range(3):
    d = box(80 + k * 100 + (0 if k == 0 else 0), 690, 90, 60, 'delay N%d' % k, '#FFFFFF')
    delays.append(d)
inj = box(1140, 680, 300, 90, 'Error and ACK injector,\nscripted frame driver\n(forced bits, ACK slot, glitch,\nvirtual fourth node)', '#FFE6CC')
mon = box(1480, 690, 270, 70, 'Bit monitor and decoder\nsamples every phase,\nrecords frame fields', '#F8CECC')
edge(delays[0], wand, '')
edge(delays[1], wand, '')
edge(delays[2], wand, '')
edge(wand, inj, 'bus level')
edge(inj, mon, 'bus level seen')
edge(inj, delays[1], 'rx to nodes', dashed=True)
for dut, trx, sb, irq in nodes:
    edge(trx, delays[nodes.index((dut, trx, sb, irq))], 'tx', color='#0000CC')
edge(mon, chk, 'captured frames', dashed=True, color='#B85450')
edge(seq, inj, 'inject plan', dashed=True, color='#6C8EBF')
edge(chk, log, 'verdict, logs')

xml = ('<?xml version="1.0" encoding="utf-8"?>\n<mxfile host="app.diagrams.net" agent="VLSIT sys tb diagram" version="24.7.17" compressed="false">\n'
       '  <diagram id="SYS_TB" name="SYS_TB_BLOCK_DIAGRAM">\n'
       '    <mxGraphModel dx="1200" dy="800" grid="0" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" '
       'pageScale="1" pageWidth="1900" pageHeight="950" math="0" shadow="0" background="#FFFFFF">\n      <root>\n'
       '        <mxCell id="0"/>\n        <mxCell id="1" parent="0"/>\n        ' + '\n        '.join(cells) +
       '\n      </root>\n    </mxGraphModel>\n  </diagram>\n</mxfile>\n')
open(OUT, 'w', encoding='utf-8', newline='\n').write(xml)
print('%d cells written to %s' % (len(cells), OUT))

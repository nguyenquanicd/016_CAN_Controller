#!/usr/bin/env python3
"""Write spec/figures/sys_tb_block_diagram.drawio: the block diagram of the system simulation environment as it is
built (HDS section 15.5.1), not as it was first proposed.

Blocks drawn (each one exists as a file in verification/):
  tests/system/tb_sys_<case>.sv          test sequencer (one module per case, includes env/system/sys_env.svh)
  env/system/can_node.sv  x3             DUT m_canfd_top + clocks/reset + APB driver tasks + message RAM model
  env/system/can_bfm.sv                  reference node (independent ISO encoder/decoder, no DUT code), bus port 3
  env/system/can_bus.sv                  wired AND of 4 transmitters, per-port delay, forcing inj_dom / inj_rec,
                                         per-node receive-pin disturbance rxd0..rxd2
  env/system/can_bus_monitor.sv          passive ISO monitor (decoder from env/system/can_iso_pkg.sv), always on
  env/system/sys_env.svh                 bus scoreboard: every frame on the wire against the Tx elements of the nodes
                                         and the reference node log
  model/can_frame_model.py               golden vectors, used to qualify can_iso_pkg (tests/env_qual)
Plain draw.io XML, standard library only.
"""
import os
import xml.sax.saxutils as sx

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '..', '..', '..', 'spec', 'figures', 'sys_tb_block_diagram.drawio'))

cells = []
_id = [1]


def nid():
    _id[0] += 1
    return 'c%d' % _id[0]


BOX = 'rounded=0;whiteSpace=wrap;html=1;fontSize=12;strokeWidth=2;strokeColor=#000000;fillColor=%s;align=center;verticalAlign=middle;'
FRAME = 'rounded=0;whiteSpace=wrap;html=1;fontSize=14;fontStyle=1;strokeWidth=2;strokeColor=#000000;fillColor=%s;align=center;verticalAlign=top;'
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
seq = box(40, 20, 520, 80, 'Test sequencer: tests/system/tb_sys_<case>.sv\n(one module per case; sys_env.svh: node tasks, checks, pass line)', '#DAE8FC')
qual = box(600, 20, 420, 80, 'Qualification (no DUT): tests/env_qual\ncan_iso_pkg vs model/can_frame_model.py vectors,\nmonitor and reference node scenarios, mutants', '#FFF2CC')
run = box(1060, 20, 420, 80, 'Runner: env/run_system.py\nPASS = TB PASS N>0 checks, no TB FAIL,\nBUSMON fail=0, BUSMON-SB unmatched=0', '#E1D5E7')
ev = box(1520, 20, 300, 80, 'Evidence: sim/<test>_<time>/\nrun.log, build.log, receipt.json,\ninput hashes, tool versions', '#E1D5E7')
edge(run, ev, 'logs, receipt')

# ---- three DUT nodes
nodes = []
for k in range(3):
    x = 40 + k * 470
    box(x, 140, 440, 330, 'can_node N%d (env/system/can_node.sv)' % k, '#F5F5F5', frame=True)
    apb = box(x + 15, 190, 130, 70, 'APB driver tasks\nsoftware flows of\nsection 11', '#DAE8FC')
    ram = box(x + 15, 280, 130, 70, 'Message RAM model\nrandom wait 0..3\nclocks', '#D5E8D4')
    clk = box(x + 15, 370, 130, 70, 'CLK_BUS 100 MHz\nCLK_CAN 40 MHz\n%s, own reset' % ['+0.3 % period', 'nominal', '-0.3 % period'][k], '#FFFFFF')
    dut = box(x + 175, 230, 140, 140, 'DUT\nm_canfd_top\nN%d' % k, '#FFE6CC')
    pins = box(x + 330, 270, 100, 60, 'o_can_tx\ni_can_rx', '#FFFFFF')
    edge(apb, dut, 'APB4', both=True)
    edge(ram, dut, 'mram', both=True)
    edge(clk, dut, 'clk, rst')
    edge(dut, pins, '')
    edge(seq, apb, '', dashed=True, color='#6C8EBF')
    nodes.append((dut, pins, ram))

# ---- reference node
bfm = box(1470, 140, 350, 330, 'Reference node (env/system/can_bfm.sv)\nnot DUT code, written from ISO 11898-1:2024\n\nown tq clock (DEV ppm), bit timing, SJW resync,\nhard sync, arbitration, bit and ACK errors,\nerror and overload flags, ACK as receiver\nencoder/decoder = can_iso_pkg\n\nnot modelled: TEC/REC, error passive,\nbus-off, TDC', '#D5E8D4')
edge(seq, bfm, 'send / pop_rx / knobs', dashed=True, color='#6C8EBF')

# ---- bus model
box(40, 520, 1780, 300, 'CAN bus model (env/system/can_bus.sv)', '#F5F5F5', frame=True)
wand = box(560, 590, 470, 80, 'bus = ((tx0_d & tx1_d & tx2_d & tx3_d) | inj_rec) & ~inj_dom\nper-port delay D0..D3 (ns), rx_k = delayed bus (rxd_k forces node k only)', '#FFFFFF')
dl = []
for k in range(4):
    dl.append(box(80 + k * 115, 600, 100, 60, 'delay D%d\n%s' % (k, ['N0', 'N1', 'N2', 'ref'][k]), '#FFFFFF'))
inj = box(1080, 585, 300, 90, 'Fault forcing (test only)\ninj_dom / inj_rec: whole bus\nrxd0..rxd2: one receive pin', '#FFE6CC')
mon = box(560, 710, 470, 90, 'Passive bus monitor (can_bus_monitor.sv), always on\nISO decode (can_iso_pkg), edge phase vs SJW grid, stuff/CRC/form,\nerror flag 6..12 + delimiter 8, F-16 flag rate, IFS, overload', '#F8CECC')
sb = box(1080, 710, 300, 90, 'Bus scoreboard (sys_env.svh)\nevery decoded frame = a Tx element\nof a node RAM or the reference log', '#F8CECC')
for d in dl:
    edge(d, wand, '')
for k, (dut, pins, ram) in enumerate(nodes):
    edge(pins, dl[k], 'tx%d' % k, color='#0000CC')
edge(bfm, dl[3], 'tx3', color='#0000CC')
edge(inj, wand, 'force')
edge(wand, mon, 'bus level')
edge(mon, sb, 'frame records')
for dut, pins, ram in nodes:
    edge(sb, ram, '', dashed=True, color='#B85450')
edge(mon, run, 'BUSMON SUMMARY', dashed=True, color='#B85450')
edge(sb, run, 'BUSMON-SB SUMMARY', dashed=True, color='#B85450')
edge(seq, inj, 'forcing plan', dashed=True, color='#6C8EBF')

xml = ('<?xml version="1.0" encoding="utf-8"?>\n<mxfile host="app.diagrams.net" agent="VLSIT sys tb diagram" version="24.7.17" compressed="false">\n'
       '  <diagram id="SYS_TB" name="SYS_TB_BLOCK_DIAGRAM">\n'
       '    <mxGraphModel dx="1200" dy="800" grid="0" gridSize="10" guides="1" tooltips="1" connect="1" arrows="1" fold="1" page="1" '
       'pageScale="1" pageWidth="1900" pageHeight="860" math="0" shadow="0" background="#FFFFFF">\n      <root>\n'
       '        <mxCell id="0"/>\n        <mxCell id="1" parent="0"/>\n        ' + '\n        '.join(cells) +
       '\n      </root>\n    </mxGraphModel>\n  </diagram>\n</mxfile>\n')
open(OUT, 'w', encoding='utf-8', newline='\n').write(xml)
print('%d cells written to %s' % (len(cells), OUT))

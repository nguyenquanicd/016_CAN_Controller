#!/usr/bin/env python3
"""Structural CDC check of m_canfd_top on the flat Yosys netlist (DEC-182 evidence, CDC review 2026-12-08).

For every storage cell the script finds its clock (i_clk_can or i_clk_bus) and walks the combinational cone of every
data input (D, EN, synchronous reset, memory write/read data) back to storage outputs and input ports. A crossing is a
destination cell whose cone holds a source of the other clock or an asynchronous input pin. Each crossing is
classified by the destination:
  sync_first  first flop of a two-flop synchronizer cell (m_vlsit_afifo_cell_sync): accepted when the cone has no gate
  sync_logic  first flop of a synchronizer with combinational logic in its cone (glitch hazard)
  hsk_bundle  bundle capture register of m_canfd_sync_hsk (data held stable by the four-phase handshake)
  afifo       storage or read path of m_vlsit_afifo_top (Gray-pointer FIFO)
  cfg_snap    configuration snapshot reg_cfg_can of m_canfd_cdc (taken on a synchronized INIT edge)
  unsync      anything else: a direct crossing without a synchronization mechanism
Usage: cdc_netlist_check.py --rtl <rtl dir> --tag <name> --out <dir> [--work <dir>] [-G NAME=VALUE ...]
"""
import argparse, collections, json, os, re, subprocess, sys
from pathlib import Path

CELLS_DIR = Path('C:/HQuan/102_MyGithub/VLSIT_OPEN_IP_CORE/000_Common/rtl_cells')
YOSYS = 'C:/Tools/oss-cad-suite/bin/yosys.exe'
COMB_SKIP = set()
CLOCK_PORTS = ('CLK', 'WR_CLK', 'RD_CLK')   # ordered: a memory belongs to its write clock
ASYNC_PORTS = {'ARST', 'SET', 'CLR', 'AD', 'ALOAD'}
ASYNC_PINS = {'i_can_rx', 'i_can_rx_b', 'i_trcv_wake', 'i_tt_evt_trig', 'i_tt_swatch_trig', 'i_saf_inj'}
CLOCKS = {'i_clk_can': 'CAN', 'i_clk_bus': 'BUS'}


def run_yosys(rtl, work, tag, gparams):
    js = (work / (tag + '.json')).as_posix()
    cells = ' '.join(p.as_posix() for p in sorted(CELLS_DIR.glob('VLSIT_CELL_*.sv')))
    g = ' '.join('-G ' + p for p in gparams)
    script = ('read_slang -D VLSIT_SYNTHESIS %s -f filelist.f --top m_canfd_top %s; hierarchy -top m_canfd_top; '
              'proc; flatten; opt_expr; opt_clean; memory -nomap; opt_clean; write_json %s' % (cells, g, js))
    env = dict(os.environ)
    env['PATH'] = os.pathsep.join([r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib', env.get('PATH', '')])
    log = work / (tag + '_yosys.log')
    with log.open('w', encoding='utf-8') as f:
        r = subprocess.run([YOSYS, '-m', 'slang', '-p', script], cwd=rtl, env=env, stdout=f, stderr=subprocess.STDOUT)
    if r.returncode != 0:
        raise SystemExit('yosys failed, see ' + str(log))
    return json.load(open(js, encoding='utf-8'))


def is_storage(c):
    t = c['type']
    if t == '$mem_v2':
        return int(c['parameters'].get('WR_PORTS', '0'), 2) > 0 if isinstance(c['parameters'].get('WR_PORTS'), str) else c['parameters'].get('WR_PORTS', 0) > 0
    return t.startswith('$') and ('dff' in t or 'dlatch' in t or t in ('$sr',))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--rtl', required=True)
    ap.add_argument('--tag', required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--work', default=None)
    ap.add_argument('-G', action='append', default=[])
    a = ap.parse_args()
    out = Path(a.out); out.mkdir(parents=True, exist_ok=True)
    work = Path(a.work) if a.work else out
    work.mkdir(parents=True, exist_ok=True)
    nl = run_yosys(Path(a.rtl), work, a.tag, a.G)
    mod = nl['modules']['m_canfd_top']
    # names of the bits
    bitname = {}
    for n, d in mod['netnames'].items():
        for i, b in enumerate(d['bits']):
            if isinstance(b, int):
                nm = n if len(d['bits']) == 1 else '%s[%d]' % (n, i)
                if b not in bitname or (bitname[b].startswith('$') and not n.startswith('$')):
                    bitname[b] = nm
    portbit = {}
    for p, d in mod['ports'].items():
        if d['direction'] == 'input':
            for b in d['bits']:
                if isinstance(b, int):
                    portbit[b] = p
    # drivers of every bit
    driver = {}
    for cn, c in mod['cells'].items():
        dirs = c.get('port_directions', {})
        for p, bits in c['connections'].items():
            if dirs.get(p) == 'output':
                for b in bits:
                    if isinstance(b, int):
                        driver[b] = (cn, p)
    cells = mod['cells']
    storage = {cn for cn, c in cells.items() if is_storage(c)}

    def clock_of(cn):
        c = cells[cn]
        for p in CLOCK_PORTS:
            for b in c['connections'].get(p, []):
                if isinstance(b, int):
                    seen = set(); stack = [b]
                    while stack:
                        x = stack.pop()
                        if x in seen: continue
                        seen.add(x)
                        if x in portbit and portbit[x] in CLOCKS:
                            return CLOCKS[portbit[x]]
                        if x in driver:
                            dc, dp = driver[x]
                            if dc in storage: continue
                            for q, bb in cells[dc]['connections'].items():
                                if cells[dc]['port_directions'].get(q) == 'input':
                                    stack += [y for y in bb if isinstance(y, int)]
        return None

    dom = {cn: clock_of(cn) for cn in storage}
    BITWISE = {'$and', '$or', '$xor', '$xnor', '$not', '$buf', '$pos', '$_AND_', '$_OR_', '$_XOR_', '$_NOT_', '$_BUF_'}
    memo = {}

    def in_bits(dc, dp, idx):
        """input bits of comb cell dc that drive bit idx of its output dp"""
        c = cells[dc]; con = c['connections']; t = c['type']
        if t in BITWISE:
            r = []
            for q in ('A', 'B'):
                bb = con.get(q, [])
                if idx < len(bb): r.append(bb[idx])
                elif bb: r.append(bb[-1])
            return r
        if t in ('$mux', '$_MUX_'):
            return [con['A'][idx] if idx < len(con['A']) else None, con['B'][idx] if idx < len(con['B']) else None] + con['S']
        if t == '$pmux':
            w = len(con['A']); n = len(con['S'])
            return [con['A'][idx]] + [con['B'][k * w + idx] for k in range(n)] + con['S']
        r = []
        for q, bb in con.items():
            if c['port_directions'].get(q) == 'input':
                r += bb
        return r

    def cone(bit):
        """sources (storage cell or input port) of one bit and whether a gate lies on the way (memoized)"""
        if bit in memo: return memo[bit]
        stack = [(bit, False)]
        while stack:
            x, expanded = stack.pop()
            if x in memo: continue
            if x in portbit:
                memo[x] = (frozenset([('port', portbit[x])]), False); continue
            if x not in driver:
                memo[x] = (frozenset(), False); continue
            dc, dp = driver[x]
            if dc in storage:
                memo[x] = (frozenset([('cell', dc)]), False); continue
            idx = cells[dc]['connections'][dp].index(x)
            ins = [y for y in in_bits(dc, dp, idx) if isinstance(y, int)]
            if not expanded:
                memo_pending = [y for y in ins if y not in memo]
                if memo_pending:
                    stack.append((x, True))
                    stack += [(y, False) for y in memo_pending]
                    continue
            srcs = set()
            for y in ins:
                srcs |= memo.get(y, (frozenset(), False))[0]
            memo[x] = (frozenset(srcs), True)
        return memo[bit]

    def qname(cn):
        c = cells[cn]
        for p in ('Q', 'RD_DATA'):
            for b in c['connections'].get(p, []):
                if isinstance(b, int) and b in bitname:
                    return re.sub(r'\[\d+\]$', '', bitname[b])
        return cn

    def classify(cn, gate, src_cells):
        n = qname(cn) + ' ' + cn
        # data read from the storage array of an asynchronous FIFO (written in the other clock, read under the
        # protection of the Gray pointers)
        if src_cells and all(cells[x]['type'] == '$mem_v2' for x in src_cells):
            return 'afifo'
        if 'afifo_cell_sync' in n or 'u_dont_touch' in n or 'sync2ff' in n:
            return 'sync_logic' if gate else 'sync_first'
        if 'sync_hsk' in n and 'reg_data_dst' in n:
            return 'hsk_bundle'
        if 'afifo' in n and ('mem' in n or 'rd' in n or cells[cn]['type'] == '$mem_v2'):
            return 'afifo'
        if 'u_cdc.reg_cfg_can' in n:
            return 'cfg_snap'
        return 'unsync'

    rows = collections.defaultdict(lambda: {'cells': 0, 'sources': set(), 'class': None})
    for cn in sorted(storage):
        d = dom[cn]
        if d is None: continue
        c = cells[cn]
        dirs = c.get('port_directions', {})
        src_all = set(); gate_any = False; src_cells = set()
        for p, bits in c['connections'].items():
            if dirs.get(p) != 'input' or p in CLOCK_PORTS or p in ASYNC_PORTS: continue
            for b in bits:
                if not isinstance(b, int): continue
                s, g = cone(b)
                for k in s:
                    if k[0] == 'cell':
                        sd = dom.get(k[1])
                        if sd and sd != d:
                            src_all.add((sd, qname(k[1]))); gate_any = gate_any or g; src_cells.add(k[1])
                    elif k[1] in ASYNC_PINS:
                        src_all.add(('PIN', k[1])); gate_any = gate_any or g; src_cells.add('PIN')
        if not src_all: continue
        cls = classify(cn, gate_any, {x for x in src_cells if x != 'PIN'} if 'PIN' not in src_cells else set())
        key = (d, re.sub(r'\[\d+\]', '[*]', qname(cn)), cls)
        r = rows[key]; r['cells'] += 1; r['class'] = cls
        r['sources'] |= {'%s:%s' % (sd, re.sub(r'\[\d+\]', '[*]', sn)) for sd, sn in src_all}
    summary = collections.Counter(r['class'] for r in rows.values())
    rep = {'tag': a.tag, 'G': a.G, 'storage_cells': len(storage),
           'domains': dict(collections.Counter(v for v in dom.values())),
           'destination_groups': len(rows), 'by_class': dict(summary),
           'groups': [{'domain': k[0], 'destination': k[1], 'class': k[2], 'cells': v['cells'],
                       'sources': sorted(v['sources'])[:12], 'source_count': len(v['sources'])}
                      for k, v in sorted(rows.items())]}
    (out / (a.tag + '_cdc.json')).write_text(json.dumps(rep, indent=1), encoding='utf-8')
    print('%s: storage %d %s, crossing destination groups %d, by class %s' % (
        a.tag, len(storage), rep['domains'], len(rows), dict(summary)))
    for g in rep['groups']:
        if g['class'] in ('unsync', 'sync_logic'):
            print('  %-10s %s <- %s (%d cells, %d sources)' % (g['class'], g['destination'], ', '.join(g['sources'][:4]),
                                                               g['cells'], g['source_count']))
    return 0


if __name__ == '__main__':
    sys.exit(main())

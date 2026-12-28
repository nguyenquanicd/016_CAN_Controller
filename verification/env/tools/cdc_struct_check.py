#!/usr/bin/env python3
"""Structural CDC and RDC gate of m_canfd_top on the flat Yosys netlist (BUG-611; first version: DEC-182, 2026-12-08).

For every storage cell the script finds its clock (i_clk_can or i_clk_bus) and walks the combinational cone of every
data input (D, EN, synchronous reset, memory write/read data) back to storage outputs and input ports. A crossing is a
destination cell whose cone holds a source of the other clock or an asynchronous input pin. Classes:
  sync_first  first flop of a two-flop synchronizer cell without a gate in its cone
  sync_logic  first flop of a synchronizer with combinational logic in its cone (glitch hazard)
  hsk_bundle  bundle capture register of m_canfd_sync_hsk (data held stable by the four-phase handshake)
  afifo       storage or read path of m_vlsit_afifo_top (Gray-pointer FIFO)
  cfg_snap    configuration snapshot reg_cfg_can of m_canfd_cdc (taken on a synchronized INIT edge)
  unsync      anything else: a direct crossing without a synchronization mechanism
Reset checks:
  rst_none    storage cell (not a memory) without an asynchronous reset, except the names of NO_RESET_OK
  rst_domain  asynchronous reset that is not the synchronized reset of the own clock domain; a flop of the own domain
              that this reset clears may drive a local reset (asynchronous assertion, synchronous release: m_canfd_dcls)
  rst_gate    combinational logic between the reset synchronizer and the asynchronous reset input
  rst_data    a reset pin or a synchronized reset used as data
Failures: every unsync, rst_* and sync_logic group that is not in WAIVED, a cell without one of the two clocks, and a
missing expected class (the check did not see the design).
Limits: no glitch, reconvergence or protocol check; it does not replace a sign-off CDC/RDC tool.

Usage: cdc_struct_check.py --out <dir> [--rtl <rtl dir>] [--cells <rtl_cells dir>] [--configs default,max,...] [--jobs 2]
Exit code: 0 no finding, 1 findings, 2 tool error. <out>/cdc_struct.json keeps the crossings, the RTL commit and the
SHA-256 of every RTL file of the run.
"""
import argparse, collections, concurrent.futures, hashlib, json, os, re, shutil, subprocess, sys
from pathlib import Path

IP = Path(__file__).resolve().parents[3]
SUITE = os.environ.get('OSS_CAD_SUITE', 'C:/Tools/oss-cad-suite')
YOSYS = shutil.which('yosys') or os.path.join(SUITE, 'bin', 'yosys.exe' if os.name == 'nt' else 'yosys')
P = 'PARA_CANFD_'
CONFIGS = {
    'default': [],
    'max': None,     # every enable parameter at 1, set in main()
    'cell1': [P + 'CELL_TYPE=1', P + 'TT_EN=1'],
}
# Accepted groups (regular expression of 'class destination'): reason
WAIVED = {
    r'sync_logic u_canfd_sync_bit_rx\.': 'receive pin selection in front of the synchronizer: the select is static '
                                         'while the node runs (F-07, DEC-182)',
}
NO_RESET_OK = ()
CLOCK_PORTS = ('CLK', 'WR_CLK', 'RD_CLK')   # ordered: a memory belongs to its write clock
ASYNC_PORTS = {'ARST', 'SET', 'CLR', 'AD', 'ALOAD'}
ASYNC_PINS = {'i_can_rx', 'i_can_rx_b', 'i_trcv_wake', 'i_tt_evt_trig', 'i_tt_swatch_trig', 'i_saf_inj'}
CLOCKS = {'i_clk_can': 'CAN', 'i_clk_bus': 'BUS'}


def run_yosys(rtl, cells_dir, work, tag, gparams):
    js = (work / (tag + '.json')).as_posix()
    cells = ' '.join(p.as_posix() for p in sorted(cells_dir.glob('VLSIT_CELL_*.sv')))
    g = ' '.join('-G ' + p for p in gparams)
    script = ('read_slang -D VLSIT_SYNTHESIS %s -F filelist.f --top m_canfd_top %s; hierarchy -top m_canfd_top; '
              'proc; flatten; opt_expr; opt_clean; memory -nomap; opt_clean; write_json %s' % (cells, g, js))
    env = dict(os.environ)
    env['PATH'] = os.pathsep.join([os.path.join(SUITE, 'bin'), os.path.join(SUITE, 'lib'), env.get('PATH', '')])
    log = work / (tag + '_yosys.log')
    with log.open('w', encoding='utf-8') as f:
        r = subprocess.run([YOSYS, '-m', 'slang', '-p', script], cwd=rtl, env=env, stdout=f, stderr=subprocess.STDOUT)
    if r.returncode != 0:
        raise RuntimeError('yosys failed, see ' + str(log))
    with open(js, encoding='utf-8') as f:
        data = json.load(f)
    os.remove(js)   # written by this run, about 100 MB
    return data


def is_storage(c):
    t = c['type']
    if t == '$mem_v2':
        return int(c['parameters'].get('WR_PORTS', '0'), 2) > 0 if isinstance(c['parameters'].get('WR_PORTS'), str) else c['parameters'].get('WR_PORTS', 0) > 0
    return t.startswith('$') and ('dff' in t or 'dlatch' in t or t in ('$sr',))


def check(rtl, cells_dir, out, tag, gparams):
    nl = run_yosys(rtl, cells_dir, out, tag, gparams)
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
    # reset checks: trace every asynchronous reset to its driver
    def reset_root(b):
        """(root, gate) of a reset bit: a storage cell, an input port or a constant"""
        gate = False
        while True:
            if not isinstance(b, int):
                return ('const', b), gate
            if b in portbit:
                return ('port', portbit[b]), gate
            if b not in driver:
                return ('undriven', b), gate
            dc, dp = driver[b]
            if dc in storage:
                return ('cell', dc), gate
            ins = [y for y in in_bits(dc, dp, cells[dc]['connections'][dp].index(b)) if y is not None]
            if cells[dc]['type'] not in ('$not', '$buf', '$pos', '$_NOT_', '$_BUF_') or len(ins) != 1:
                gate = True
                return ('logic', dc), gate
            b = ins[0]

    rst_pins = {'i_rst_n_can', 'i_rst_n_bus'}
    resets = collections.Counter(); bad = collections.defaultdict(int); sync_rst = {}
    roots = {}
    for cn in sorted(storage):
        if cells[cn]['type'].startswith('$mem') or dom[cn] is None:
            continue
        bits = [b for p in ('ARST', 'CLR', 'SET', 'ALOAD') for b in cells[cn]['connections'].get(p, [])]
        if not bits:
            if not re.search('|'.join(NO_RESET_OK) or '$^', qname(cn)):
                bad[('rst_none', re.sub(r'\[\d+\]', '[*]', qname(cn)))] += 1
            continue
        roots[cn] = {reset_root(b) for b in bits}
    # the reset synchronizers of m_canfd_rst are the only cells that may see the reset pins
    for cn, rs in roots.items():
        for (kind, who), gate in rs:
            if kind == 'cell':
                sync_rst[who] = dom[who]
    for cn, rs in roots.items():
        name = re.sub(r'\[\d+\]', '[*]', qname(cn))
        for (kind, who), gate in rs:
            if kind == 'cell':
                resets['%s reset of %s' % (dom[who], dom[cn])] += 1
                parent = {k[1] for k, g in roots.get(who, ()) if k[0] == 'cell'}
                local = bool(parent) and all(dom[x] == dom[cn] and qname(x).startswith('u_rst.') for x in parent)
                if dom[who] != dom[cn] or not (qname(who).startswith('u_rst.') or local):
                    bad[('rst_domain', name)] += 1
            elif name.startswith('u_rst.') and 'rst_sync' in name + cn:
                resets['pins to reset synchronizer'] += 1   # AND of the two reset pins (DEC-182)
            else:
                bad[('rst_gate', name)] += 1
    for cn in storage:
        if dom[cn] is None:
            bad[('no_clock', qname(cn))] += 1
            continue
        for p, bits in cells[cn]['connections'].items():
            if cells[cn]['port_directions'].get(p) != 'input' or p in CLOCK_PORTS or p in ASYNC_PORTS:
                continue
            for b in bits:
                for kind, who in (cone(b)[0] if isinstance(b, int) else ()):
                    if (kind == 'port' and who in rst_pins) or (kind == 'cell' and who in sync_rst
                                                                and qname(cn) != qname(who)):
                        src = cells[cn].get('attributes', {}).get('src', '?').split('|')[0].replace(chr(92), '/').split('/')[-1]
                        nm = cn if cells[cn]['type'].startswith('$mem') else qname(cn)
                        bad[('rst_data', nm.split('[')[0] + ' ' + src)] += 1
    summary = collections.Counter(r['class'] for r in rows.values())
    groups = [{'domain': k[0], 'destination': k[1], 'class': k[2], 'cells': v['cells'],
               'sources': sorted(v['sources'])[:12], 'source_count': len(v['sources'])}
              for k, v in sorted(rows.items())]
    findings, waived = [], []
    items = [(g['class'], g['destination'], ', '.join(g['sources'][:4])) for g in groups
             if g['class'] in ('unsync', 'sync_logic')] + [(k[0], k[1], '%d bits' % n) for k, n in sorted(bad.items())]
    for cls, dst, info in items:
        why = next((w for p, w in WAIVED.items() if re.match(p, cls + ' ' + dst)), None)
        (waived if why else findings).append({'class': cls, 'destination': dst, 'info': info, 'reason': why})
    for cls in ('sync_first', 'hsk_bundle', 'afifo', 'cfg_snap'):
        if not summary.get(cls):
            findings.append({'class': 'missing', 'destination': cls, 'info': 'expected crossing class not found', 'reason': None})
    return {'config': tag, 'G': gparams, 'storage_cells': len(storage),
            'domains': dict(collections.Counter(str(v) for v in dom.values())), 'by_class': dict(summary),
            'resets': dict(resets), 'findings': findings, 'waived': waived, 'groups': groups}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    ap.add_argument('--rtl', default=str(IP / 'rtl'))
    ap.add_argument('--cells', default=str(IP.parent / '000_Common/rtl_cells'))
    ap.add_argument('--configs', default=','.join(CONFIGS))
    ap.add_argument('--jobs', type=int, default=2)
    a = ap.parse_args()
    out = Path(a.out).resolve(); out.mkdir(parents=True, exist_ok=True)
    rtl = Path(a.rtl).resolve(); cells = Path(a.cells).resolve()
    if not list(cells.glob('VLSIT_CELL_*.sv')):
        print('RESULT: ERROR no VLSIT_CELL_*.sv in %s' % cells); return 2
    git = lambda *x: subprocess.run(['git', '-C', str(rtl)] + list(x), capture_output=True, text=True).stdout.strip()
    rep = {'commit': git('rev-parse', 'HEAD'), 'rtl_modified': bool(git('status', '--porcelain', '--', '.')),
           'sha256': {p.relative_to(rtl).as_posix(): hashlib.sha256(p.read_bytes().replace(b'\r\n', b'\n')).hexdigest()
                      for p in sorted(rtl.rglob('*.sv*'))}, 'configs': []}
    CONFIGS['max'] = [m + '=1' for m in re.findall(r'parameter logic \[31:0\] (PARA_CANFD_\w+_EN) = ',
                                                   (rtl / 'm_canfd_top.sv').read_text(encoding='utf-8'))]
    names = a.configs.split(',')
    err = 0
    with concurrent.futures.ProcessPoolExecutor(a.jobs) as ex:
        jobs = [(n, ex.submit(check, rtl, cells, out, n, CONFIGS[n])) for n in names]
        for n, j in jobs:
            try:
                r = j.result()
            except Exception as e:
                print('CONFIG %s: ERROR %s' % (n, e)); err += 1; continue
            rep['configs'].append(r)
            print('CONFIG %s: storage %d %s, crossings %s, resets %s, %d waived' % (
                n, r['storage_cells'], r['domains'], r['by_class'], r['resets'], len(r['waived'])))
            for f in r['findings']:
                print('  FINDING %-10s %s <- %s' % (f['class'], f['destination'], f['info']))
    (out / 'cdc_struct.json').write_text(json.dumps(rep, indent=1), encoding='utf-8')
    total = sum(len(r['findings']) for r in rep['configs'])
    print('RESULT: %d findings in %d configurations, %d errors, RTL commit %s%s' % (
        total, len(names), err, rep['commit'][:7], ' with local changes' if rep['rtl_modified'] else ''))
    return 2 if err else (1 if total else 0)


if __name__ == '__main__':
    sys.exit(main())

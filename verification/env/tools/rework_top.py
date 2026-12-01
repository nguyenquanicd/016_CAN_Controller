#!/usr/bin/env python3
"""Rework rtl/m_canfd_top.sv to the VLSIT RTL Design Rule v2 without changing a single connection.

Reads the previous top (argument 1), writes the new top (argument 2) and a connection report.
What it does (rule IDs of vlsit_rtl_check.py):
  FIL-05, FIL-06  ports in functional groups, aligned columns
  CMT-05          comment lines of at most 100 characters
  R-072           no declaration that nothing uses; no localparam that nothing uses
  HIE-02          no assign: an output port that mirrors a wire is connected to the child directly
  NAM            wires named after the signal they carry (w_<signal>), at most 30 characters
  CMT-01          one comment before every instance
Connections to nets that have no driver in the design keep their placeholder name w_open_NNNN: they are
unresolved integration points and are listed in the report, never tied to an invented value (R-005).
An optional overrides file connects a consumer port to a producer (see --overrides).

Usage: python rework_top.py OLD_TOP.sv NEW_TOP.sv [--report REPORT.md] [--overrides FILE]
"""
import argparse
import collections
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.abspath(os.path.join(HERE, '..', 'rtl'))
MAXNAME = 30

GROUPS = [
    ('Clock and reset', r'^(i_clk_can|i_clk_bus|i_rst_n_can|i_rst_n_bus)$'),
    ('APB4 programming interface', r'^[io]_apb_'),
    ('Message RAM interface', r'^[io]_mram_'),
    ('DMA request and acknowledge interface', r'^[io]_dma_'),
    ('CAN bus and transceiver interface', r'^([io]_can_|[io]_trcv_)'),
    ('Interrupt outputs', r'^o_irq_'),
    ('Clock stop and wake-up', r'^[io]_(clk_stop|clkc_stop|wake)'),
    ('Timestamp and time-trigger interface', r'^[io]_(ts_|tt_)'),
    ('Safety interface', r'^[io]_saf_'),
]


WIDTHS = {}


def read_modules():
    mods = {}
    desc = {}
    files = (glob.glob(os.path.join(RTL, 'm_canfd_*.sv')) + glob.glob(os.path.join(RTL, 'csr', '*.sv')) +
             glob.glob(os.path.join(RTL, '..', '..', '000_Common', 'rtl_lib', '*.sv')) +
             glob.glob(os.path.join(RTL, '..', '..', '001_AsyncGrayFIFO', 'rtl', '*.sv')))
    for f in files:
        text = open(f, encoding='utf-8', errors='ignore').read().replace('\r\n', '\n')
        m = re.search(r'\bmodule\s+(\w+)', text)
        if not m:
            continue
        hdr = text[m.end():]
        i = hdr.find('\n) (')
        seg = hdr[i + 4:] if i >= 0 else hdr
        seg = seg[:seg.find('\n);')]
        ports = {}
        for pm in re.finditer(r'^\s*(input|output)\s+(?:wire|logic)\s*((?:\[[^\]]*\]\s*)*)(\w+)', seg, re.M):
            ports[pm.group(3)] = pm.group(1)
            WIDTHS[(m.group(1), pm.group(3))] = (pm.group(2) or '').strip()
        mods[m.group(1)] = ports
        d = re.search(r'Description\s*:\s*(.*?)(?:\n \*\s*\n| \*/)', text, re.S)
        if d:
            line = re.sub(r'\s*\n \*\s+', ' ', d.group(1)).strip()
            desc[m.group(1)] = line.split('. ')[0].rstrip('.')
    return mods, desc


def split_top(src):
    m = re.search(r'module m_canfd_top #\(\n', src)
    head = src[:m.start()]
    pe = src.index('\n) (\n', m.end())
    params = src[m.end():pe]
    ps = pe + len('\n) (\n')
    pend = src.index('\n);\n', ps)
    ports = src[ps:pend]
    body = src[pend + len('\n);\n'):]
    return head, params, ports, body


def parse_ports(text):
    out = []
    for l in text.split('\n'):
        m = re.match(r'\s*(input|output)\s+(wire|logic)\s*(\[[^\]]*\])?\s*(\w+)\s*,?\s*$', l)
        if m:
            out.append((m.group(1), m.group(2), m.group(3) or '', m.group(4)))
    return out


def group_ports(ports):
    groups = collections.OrderedDict((g, []) for g, _ in GROUPS)
    groups['Other'] = []
    for p in ports:
        for g, rx in GROUPS:
            if re.search(rx, p[3]):
                groups[g].append(p)
                break
        else:
            groups['Other'].append(p)
    return [(g, v) for g, v in groups.items() if v]


def format_ports(ports):
    dw, tw = 7, 6
    ww = max([len(p[2]) for p in ports] + [0]) + 1
    lines = ['  // ' + g for g in []]
    out = []
    groups = group_ports(ports)
    total = sum(len(v) for _, v in groups)
    n = 0
    for gi, (g, v) in enumerate(groups):
        out.append('  // ' + g)
        for d, ty, w, name in v:
            n += 1
            comma = ',' if n < total else ''
            out.append('  %-*s%-*s%-*s%s%s' % (dw, d, tw, ty, ww, w, name, comma))
        if gi < len(groups) - 1:
            out.append('')
    return '\n'.join(out)


def fix_params(text):
    t = text
    t = t.replace('// Parameter values: 0 two discrete DFF stages, 1 VLSIT 2-FF synchronizer cell; synthesis cell mapping is selected by `VLSIT_SYNTHESIS`; default is 0.',
                  '// Parameter values: 0 two DFF stages, 1 VLSIT 2-FF cell (see VLSIT_SYNTHESIS); default is 0.')
    t = t.replace('\n//   the order RAM, WDT, REG, LOCK, CLK, CNT, FSM, E2E, TXC, TRG, DMA, INJ, DUP, SAN\n//   (bit 0 to 13) (DEC-054)',
                  '\n  //   the order RAM, WDT, REG, LOCK, CLK, CNT, FSM, E2E, TXC, TRG, DMA, INJ, DUP, SAN\n  //   (bit 0 to 13) (DEC-054)')
    t = t.replace('// Parameter Description: Safety: full duplication of the CAN protocol core with output compare (SM-15)',
                  '// Parameter Description: Safety: duplicated CAN protocol core with output compare (SM-15)')
    out = []
    for l in t.split('\n'):
        if l.strip().startswith('//') and len(l) > 100:
            raise SystemExit('comment line over 100 characters: ' + l[:80])
        out.append(l)
    return '\n'.join(out)


def drop_unused_localparams(params, body_text):
    lines = params.split('\n')
    keep = []
    names = [re.match(r'\s*localparam logic \[31:0\] (\w+)', l) for l in lines]
    alltext = params + '\n' + body_text
    for l, m in zip(lines, names):
        if m and len(re.findall(r'\b' + m.group(1) + r'\b', alltext)) <= 1:
            continue
        keep.append(l)
    # the last parameter-list entry must not end with a comma
    for i in range(len(keep) - 1, -1, -1):
        if keep[i].strip() and not keep[i].strip().startswith('//'):
            keep[i] = keep[i].rstrip().rstrip(',')
            break
    return '\n'.join(keep)


def parse_body(body):
    decls = collections.OrderedDict()
    for m in re.finditer(r'^  logic\s*((?:\[[^\]]*\]\s*)*)(\w+)\s*;', body, re.M):
        decls[m.group(2)] = (m.group(1) or '').strip()
    assigns = [(m.group(1), m.group(2), m.group(3)) for m in
               re.finditer(r'^\s*assign\s+(\w+)\s*=\s*(\w+)(?:\[(\d+)\])?\s*;', body, re.M)]
    insts = []
    for m in re.finditer(r'\n  (m_\w+)\s*(#\((?:.|\n)*?\)\s*)?(u_\w+)\s*\(((?:.|\n)*?)\n  \);', body):
        conns = [(c.group(1), c.group(2).strip()) for c in re.finditer(r'\.(\w+)\s*\(\s*([^\n]*?)\s*\)\s*,?\s*(?:\n|$)', m.group(4))]
        pm = []
        if m.group(2):
            for c in re.finditer(r'\.(\w+)\s*\(\s*([^()]*?)\s*\)', m.group(2)):
                pm.append((c.group(1), c.group(2)))
        insts.append({'mod': m.group(1), 'u': m.group(3), 'params': pm, 'conns': conns})
    return decls, assigns, insts


def short(u):
    return u[2:] if u.startswith('u_') else u


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('old')
    ap.add_argument('new')
    ap.add_argument('--report')
    ap.add_argument('--overrides', action='append', default=[])
    ap.add_argument('--localparams', action='append', default=[])
    ap.add_argument('--instances', action='append', default=[])
    a = ap.parse_args()
    mods, desc = read_modules()
    src = open(a.old, encoding='utf-8').read().replace('\r\n', '\n')
    head, params, portstext, body = split_top(src)
    ports = parse_ports(portstext)
    decls, assigns, insts = parse_body(body)
    topout = {p[3] for p in ports if p[0] == 'output'}
    # new instances of the top: one line per instance, "module_name instance_name"
    for ifile in a.instances:
        for line in open(ifile, encoding='utf-8'):
            line = line.split('//')[0].strip()
            if line:
                mname, uname = line.split()
                if not any(it['u'] == uname for it in insts):
                    insts.append({'mod': mname, 'u': uname, 'params': [], 'conns': []})
    # a connection to a port that the module no longer has is dropped
    for it in insts:
        keep = [(p, e) for p, e in it['conns'] if p in mods.get(it['mod'], {})]
        for p, e in it['conns']:
            if p not in mods.get(it['mod'], {}):
                print('dropped stale port', it['u'] + '.' + p)
        it['conns'] = keep
    # a port that the module has but the old top does not connect (a port added later) is appended unconnected,
    # so an override can drive it
    for it in insts:
        have = {p for p, _ in it['conns']}
        for p in mods.get(it['mod'], {}):
            if p not in have:
                wd = WIDTHS.get((it['mod'], p), '')
                wd = wd.replace('LPARA_CMD_DONE_W', 'LPARA_CANFD_CMD_DONE_W').replace('LPARA_FAULT_W', 'LPARA_CANFD_FAULT_W').replace('LPARA_RXB_W', 'LPARA_CANFD_RXB_W')
                if mods[it['mod']][p] == 'output' and not re.search(r'(?!PARA_|LPARA_)[A-Za-z_]\w*', wd):
                    # a one-bit output that an override may read gets a wire of its own
                    wname = 'w_out_n%03d' % len(decls)
                    decls[wname] = wd
                    it['conns'].append((p, wname))
                else:
                    it['conns'].append((p, ''))
                print('added missing port', it['u'] + '.' + p)

    # overrides: "u_consumer.i_port = u_producer.o_port"  or  "u_consumer.i_port = <top input or expression>"
    over = {}
    for ofile in a.overrides:
        for line in open(ofile, encoding='utf-8'):
            line = line.split('#')[0].strip()
            if '=' in line:
                k, v = [x.strip() for x in line.split('=', 1)]
                over[k] = v

    # apply the overrides: the consumer takes the net of the producer (or a top input)
    by_ep = {(it['u'], p): (it, i) for it in insts for i, (p, _) in enumerate(it['conns'])}
    applied = []
    for k, v in over.items():
        cu, cp = k.split('.', 1)
        if cu == 'TOP':
            # a top output is driven by a child output instead of the child it had: TOP.o_name = u_x.o_port
            pu, pp = v.split('.', 1)
            assigns[:] = [a for a in assigns if a[0] != cp]
            for it in insts:
                if it['u'] == pu:
                    it['conns'] = [(q, cp if q == pp else e) for q, e in it['conns']]
            applied.append((k, v))
            continue
        if cp.startswith('@'):
            # an instance parameter: u_x.@PARA_NAME = expression
            inst = next(it for it in insts if it['u'] == cu)
            inst['params'] = [(n, v2) for n, v2 in inst['params'] if n != cp[1:]] + [(cp[1:], v)]
            applied.append((k, v))
            continue
        if (cu, cp) not in by_ep:
            raise SystemExit('override consumer not found: ' + k)
        cit, ci = by_ep[(cu, cp)]
        def net_of(ref):
            m = re.match(r'^(u_\w+)\.(\w+)(\[[^\]]*\])?$', ref)
            if not m or (m.group(1), m.group(2)) not in by_ep:
                raise SystemExit('override producer not found: ' + ref)
            pit, pi = by_ep[(m.group(1), m.group(2))]
            n = pit['conns'][pi][1]
            if n not in decls:
                raise SystemExit('producer net is not a declared wire: ' + ref)
            return n + (m.group(3) or ''), n
        if v.startswith('TOP.'):
            net = v[4:]
        elif v.startswith('EXPR:'):
            net = re.sub(r'\bu_\w+\.\w+(?:\[[^\]]*\])?', lambda m: net_of(m.group(0))[0], v[5:].strip())
        else:
            net, base = net_of(v)
            if '[' not in net and decls.get(cit['conns'][ci][1], '') != decls[base]:
                print('WARNING width differs: %s (%s) <- %s (%s)' % (k, decls.get(cit['conns'][ci][1], ''), v, decls[base]))
        cit['conns'][ci] = (cp, net)
        applied.append((k, v))

    # a wire that a child output drives takes the width of that output when the child changed its width
    for it in insts:
        for p_, e_ in it['conns']:
            wd_ = WIDTHS.get((it['mod'], p_), '')
            if (e_ in decls and mods.get(it['mod'], {}).get(p_) == 'output' and wd_ and
                    not re.search(r'[A-Za-z_]', wd_) and decls[e_] != wd_):
                print('wire width follows the child output:', e_, decls[e_], '->', wd_)
                decls[e_] = wd_
    # direction of every connection
    for it in insts:
        it['dir'] = {p: mods.get(it['mod'], {}).get(p, '?') for p, _ in it['conns']}
    used = collections.Counter()
    for it in insts:
        for p, e in it['conns']:
            used[e] += 1
    producers = collections.defaultdict(list)
    consumers = collections.defaultdict(list)
    for it in insts:
        for p, e in it['conns']:
            if e in decls:
                (producers if it['dir'][p] == 'output' else consumers)[e].append((it['u'], p))
            elif it['dir'][p] != 'output':
                for n in re.findall(r'\bw_\w+', e):
                    if n in decls:
                        consumers[n].append((it['u'], p))
    assign_of = collections.defaultdict(list)
    for o, w, sel in assigns:
        assign_of[w].append((o, sel))

    rename = {}
    newconn = {}          # (u, port) -> expression override
    kept_assigns = []
    taken = set(p[3] for p in ports)
    # 1. wires mirrored by an output port
    for w, lst in assign_of.items():
        prod = producers.get(w, [])
        cons = consumers.get(w, [])
        if len(prod) != 1:
            kept_assigns += [(o, w, s) for o, s in lst]
            continue
        bare = [o for o, s in lst if s is None]
        if len(lst) == 1 and bare and not cons:
            rename[w] = bare[0]
        elif len(lst) == 1 and bare:
            rename[w] = bare[0]
        elif all(s is not None for o, s in lst) and not cons:
            width = decls[w]
            nb = len(lst)
            sels = sorted(int(s) for o, s in lst)
            if sels == list(range(nb)):
                order = {int(s): o for o, s in lst}
                newconn[prod[0]] = '{' + ', '.join(order[i] for i in reversed(range(nb))) + '}'
                rename[w] = None
            else:
                kept_assigns += [(o, w, s) for o, s in lst]
        else:
            kept_assigns += [(o, w, s) for o, s in lst]
    # 2. meaningful names for the remaining driven wires
    for w in decls:
        if w in rename or not w.startswith('w_out_'):
            continue
        prod = producers.get(w, [])
        cons = consumers.get(w, [])
        if len(prod) == 1 and not cons and w not in assign_of:
            rename[w] = None                      # output nobody reads: left unconnected
            continue
        if len(prod) != 1:
            continue
        u, p = prod[0]
        base = re.sub(r'^o_', '', p)
        cand = 'w_' + base
        if cand in taken or len(cand) > MAXNAME:
            cand = 'w_' + short(u) + '_' + base
        if cand in taken or len(cand) > MAXNAME:
            continue
        taken.add(cand)
        rename[w] = cand
    for w in decls:
        if w.startswith('w_open_') and not producers.get(w) and not consumers.get(w):
            rename[w] = ''                         # declared but connected to nothing
        elif w.startswith('w_out_') and w not in rename and not (producers.get(w) or consumers.get(w)):
            rename[w] = ''

    def conv(expr, key):
        if key in newconn:
            return newconn[key]
        if expr not in decls and re.search(r'\bw_\w+', expr):
            return re.sub(r'\bw_\w+', lambda m: (rename.get(m.group(0), m.group(0)) or m.group(0)), expr)
        if expr in rename:
            r = rename[expr]
            return '' if r is None else r
        return expr

    # ---- emit
    out = []
    head = re.sub(r'(Date\s*:\s*)\d{4}-\d{2}-\d{2}', r'\g<1>2026-11-11', head)
    out.append(head.rstrip('\n') + '\n')
    new_params = fix_params(params)
    for lfile in a.localparams:
        for line in open(lfile, encoding='utf-8'):
            line = line.split('//')[0].strip()
            if '=' not in line:
                continue
            name, val = [x.strip() for x in line.split('=', 1)]
            rx = r'(localparam logic \[31:0\] ' + name + r' = )[^,\n]*'
            if re.search(rx, new_params):
                new_params = re.sub(rx, lambda m: m.group(1) + val, new_params, count=1)
            else:
                anchor = re.search(r'^  localparam logic \[31:0\] LPARA_CANFD_PNF_W = [^\n]*\n', new_params, re.M)
                new_params = (new_params[:anchor.end()] + '  localparam logic [31:0] %s = %s,\n' % (name, val) +
                              new_params[anchor.end():])
    body_probe = '\n'.join('%s %s' % (p, e) for it in insts for p, e in it['conns'])
    new_params = drop_unused_localparams(new_params, body_probe + '\n' + ' '.join(decls.values()))
    out.append('module m_canfd_top #(\n' + new_params + '\n) (\n' + format_ports(ports) + '\n);\n')
    # declarations
    keep_decls = []
    for w, width in decls.items():
        if w in rename:
            if rename[w] and rename[w] not in topout:
                keep_decls.append((rename[w], width))
        else:
            if producers.get(w) or consumers.get(w):
                keep_decls.append((w, width))
    wide = lambda s: s.replace('*32-1', '*LPARA_CANFD_DATA_W-1')
    out.append('\n  // Interconnect between the functional modules; w_open_* nets have no driver yet.')
    for w, width in keep_decls:
        out.append('  logic %s%s;' % ((wide(width) + ' ') if width else '', w))
    out.append('')
    for o, w, s in kept_assigns:
        out.append('  assign %s = %s%s;' % (o, rename.get(w) or w, '[%s]' % s if s is not None else ''))
    # instances
    for it in insts:
        d = desc.get(it['mod'], it['mod'])
        out.append('')
        out.append('  // %s' % (d[:90] if len(d) > 90 else d))
        if it['params']:
            out.append('  %s #(' % it['mod'])
            for i, (p, v) in enumerate(it['params']):
                out.append('    .%s (%s)%s' % (p, v, ',' if i < len(it['params']) - 1 else ''))
            out.append('  ) %s (' % it['u'])
        else:
            out.append('  %s %s (' % (it['mod'], it['u']))
        pw = max(len(p) for p, _ in it['conns']) + 1
        for i, (p, e) in enumerate(it['conns']):
            key = (it['u'], p)
            x = conv(e, key)
            out.append('    .%-*s(%s)%s' % (pw, p, x, ',' if i < len(it['conns']) - 1 else ''))
        out.append('  );')
    out.append('')
    out.append('endmodule')
    text = '\n'.join(out) + '\n'
    # a localparam whose only users were removed declarations is dropped too (R-072)
    lp_rx = r'^  localparam logic \[31:0\] (\w+)'
    while True:
        dead = [m.group(1) for m in re.finditer(lp_rx, text, re.M)
                if len(re.findall(r'\b' + m.group(1) + r'\b', text)) <= 1]
        if not dead:
            break
        for name in dead:
            text = re.sub(r'^  localparam logic \[31:0\] ' + name + r' = [^\n]*\n', '', text, flags=re.M)
        text = re.sub(r',\n\) \(\n', '\n) (\n', text)
    open(a.new, 'w', encoding='utf-8', newline='\n').write(text)

    # ---- report
    und = []
    for w in decls:
        if w.startswith('w_open_') and consumers.get(w) and not producers.get(w):
            und.append((w, consumers[w][0], decls[w]))
    stats = {
        'old_wires': len(decls), 'new_wires': len(keep_decls), 'renamed': sum(1 for v in rename.values() if v),
        'unread_outputs_unconnected': sum(1 for v in rename.values() if v is None),
        'assigns_removed': len(assigns) - len(kept_assigns), 'assigns_kept': len(kept_assigns),
        'undriven_inputs': len(und),
        'fallback_names': sum(1 for w in decls if w.startswith('w_out_') and w not in rename and (producers.get(w) or consumers.get(w))),
    }
    print(stats)
    if a.report:
        with open(a.report, 'w', encoding='utf-8') as f:
            f.write('# m_canfd_top: inputs of child modules that no module drives\n\n')
            f.write('Left as the placeholder nets w_open_NNNN, not tied to invented values (R-005). Count: %d.\n\n' % len(und))
            f.write('| Placeholder | Instance | Input port | Width |\n|---|---|---|---|\n')
            for w, (u, p), wd in und:
                f.write('| `%s` | `%s` | `%s` | `%s` |\n' % (w, u, p, wd or '1'))


if __name__ == '__main__':
    main()

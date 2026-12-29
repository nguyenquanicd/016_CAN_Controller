#!/usr/bin/env python3
"""Register table of the generated CSR block for tb_covc_csr (COV-C), standard library only.

Usage: python gen_csr_table.py <register json> <csr rtl> <out svh>
       python gen_csr_table.py --compare <json a> <json b>      (differences of two register descriptions)

Reads the register description (offset, repeat, field bits, access type and reset value) and
the port list of the generated register block, and writes an include file for verification/tests/unit/tb_covc_csr.sv:
  - one signal declaration per port of the block (same packed dimensions) and the block instance with .*,
  - one table entry per register offset (a repeated register gives one entry per index up to its maximum count),
  - per entry: offset, repeat group and index, the masks of the rw, rwi, w1c and ro bits and the reset value,
  - functions that build the read value of the ro bits from the input ports and the value of the output ports,
  - tasks that drive the ro inputs (reset value or random) and the hardware loads of the rwi and w1c fields.
The register json is either the generator record spec/csr/debug.json (written by APB-CSR-Generator with the block,
'Table - Register Definition') or the hand-kept spec/regs_canfd.json ('registers'); both are read the same way.
The regression uses spec/csr/debug.json because it is written by the same generation as the RTL.
Nothing is hard-coded: when the workbook is regenerated the file is written again from the new JSON and RTL.
The access rules (JSON type -> behaviour checked by the testbench):
  rw  : software write of the selected byte lanes, read back, value on the output port;
  rwi : as rw, plus a hardware load (i_hw_we_/i_hw_wdata_) in the clocks without a software write of the lane;
  w1c : a written 1 of a selected lane clears the bit, the hardware load sets the value and wins over the write;
  w1cs: a written 1 of a selected lane clears the bit, i_hw_clr_ clears every bit of the field, i_hw_set_ sets single
        bits and wins over both (B4 generator extension, spec/csr/CSR_Generation_7230ab2_w1cs.patch);
  w1s : a written 1 of a selected lane sets the bit, a written 0 changes nothing; the hardware load of the other bits
        in the same clock is kept (generator extension of 2026-12-28, the same patch);
  ro  : read value from the input port i_<reg>_<field>; without a port the bit reads as its reset value.
A JSON field whose expected port is missing, or a port that matches no field, is printed as a WARNING line and
listed in the include file; the testbench then fails (the description and the block do not agree).
"""
import json
import re
import sys

PORT = re.compile(r'^\s*(input|output)\s+(wire|logic)\s*((?:\[[^\]]*\]\s*)*)(\w+)\s*,?\s*(//.*)?$')
LPARAM = re.compile(r'^\s*localparam\s+logic\s*\[31:0\]\s*(LPARA_\w+)\s*=\s*([^,]+),?\s*$')
COMMON = {'i_clk_apb', 'i_rst_n_apb', 'i_clk_reg', 'i_rst_n_reg', 'i_apb_psel', 'i_apb_penable', 'i_apb_pwrite',
          'i_apb_paddr', 'i_apb_pwdata', 'i_apb_pstrb', 'i_apb_pprot', 'o_apb_pready', 'o_apb_pslverr',
          'o_apb_prdata', 'i_protect_en', 'i_slverr_en'}


def bits(text):
    m = re.match(r'\[(\d+)(?::(\d+))?\]', text.strip())
    hi = int(m.group(1))
    lo = int(m.group(2)) if m.group(2) is not None else hi
    return hi, lo


def load(path):
    """Normalized register list: name, offset, repeat (None or dict mode/count/stride/max), fields (name, bits,
    type, reset)."""
    d = json.loads(open(path, encoding='utf-8').read(), strict=False)
    if 'registers' in d:
        return d.get('module', 'm_vlsit_csr_canfd'), d['registers']
    regs = []
    for r in d['Table - Register Definition']:
        rep = None
        if r.get('Repeat Mode', 'NONE') != 'NONE':
            rep = {'mode': r['Repeat Mode'], 'count': int(r['Count or Default']), 'stride': hex(int(r['Offset Stride'], 0)),
                   'max': int(r['Maximum Count'])}
        regs.append({'name': r['Register Name'], 'offset': r['Offset'], 'repeat': rep,
                     'fields': [{'name': b['Bit Name'], 'bits': b['Bit Field'], 'type': b['Bit Type'],
                                 'reset': b['Reset Value']} for b in r['Bits']]})
    module = d.get('Table - Configuration', [{}])[0].get('Module Name', 'm_vlsit_csr_canfd')
    return module, regs


def compare(a, b):
    """Print the field differences of two register descriptions (reserved fields ignored)."""
    def table(path):
        out = {}
        for r in load(path)[1]:
            out[(r['name'], '@')] = (int(r['offset'], 16), str((r.get('repeat') or {}).get('max', 1)))
            for f in r['fields']:
                if f['name'] != 'reserved':
                    out[(r['name'], f['name'])] = (bits(f['bits']), f['type'], int(str(f['reset']), 0))
        return out
    ta, tb = table(a), table(b)
    n = 0
    for k in sorted(set(ta) | set(tb)):
        if ta.get(k) != tb.get(k):
            n += 1
            print('DIFF %s.%s: %s | %s' % (k[0], k[1], ta.get(k, 'missing'), tb.get(k, 'missing')))
    print('compare: %d differences' % n)
    return 0


def main():
    if sys.argv[1] == '--compare':
        return compare(sys.argv[2], sys.argv[3])
    regs_path, rtl_path, out_path = sys.argv[1:4]
    module, reglist = load(regs_path)
    regs = {'registers': reglist}
    rtl = open(rtl_path, encoding='utf-8').read().splitlines()
    ports, lparams, params = {}, {}, []
    for line in rtl:
        m = PORT.match(line)
        if m:
            ports[m.group(4)] = (m.group(1), m.group(3).strip())
        m = LPARAM.match(line)
        if m:
            lparams[m.group(1)] = m.group(2).strip()
        m = re.match(r'^\s*parameter\s+logic\s*\[31:0\]\s*(PARA_\w+)\s*=', line)
        if m:
            params.append(m.group(1))
    warn = []
    used = set(COMMON)
    entries = []      # dicts: name, off, grp, idx, masks, rst, ro fields, hw fields, out fields
    groups = []       # (count parameter, max)
    for r in regs['registers']:
        base = int(r['offset'], 16)
        rep = r.get('repeat')
        if rep and rep.get('mode') == 'PARAMETERIZED':
            cpar = 'PARA_%s_COUNT' % r['name'].upper()
            if cpar not in params:
                warn.append('repeat register %s: parameter %s not in the RTL' % (r['name'], cpar))
            groups.append((cpar, int(rep['max'])))
            grp, n, stride = len(groups), int(rep['max']), int(str(rep['stride']), 0)
        else:
            grp, n, stride = 0, 1, 4
        for k in range(n):
            e = {'name': r['name'] + ('[%d]' % k if grp else ''), 'off': base + k * stride, 'grp': grp, 'idx': k,
                 'rw': 0, 'rwi': 0, 'w1c': 0, 'w1cs': 0, 'w1s': 0, 'ro': 0, 'konst': 0, 'rst': 0, 'roin': [], 'hw': [], 'hs': [], 'out': [],
                 'rofields': []}
            for f in r['fields']:
                hi, lo = bits(f['bits'])
                mask = ((1 << (hi - lo + 1)) - 1) << lo
                rst = (int(str(f['reset']), 0) << lo) & mask
                e['rst'] |= rst
                typ = f['type']
                base_name = '%s_%s' % (r['name'], f['name'])
                sel = '[k]' if grp else ''
                if typ == 'ro':
                    p = 'i_' + base_name
                    if p in ports:
                        e['ro'] |= mask
                        e['roin'].append((hi, lo, p, sel))
                        e['rofields'].append((p, hi - lo + 1, rst >> lo))
                        used.add(p)
                    else:
                        e['konst'] |= mask
                    continue
                if typ not in ('rw', 'rwi', 'w1c', 'w1cs', 'w1s'):
                    warn.append('%s.%s: access type %s not handled' % (r['name'], f['name'], typ))
                    continue
                e[typ] |= mask
                po = 'o_' + base_name
                if po in ports:
                    e['out'].append((hi, lo, po, sel))
                    used.add(po)
                else:
                    warn.append('%s.%s (%s): output port %s missing' % (r['name'], f['name'], typ, po))
                we, wd = 'i_hw_we_' + base_name, 'i_hw_wdata_' + base_name
                if typ == 'w1cs':
                    hs, hc = 'i_hw_set_' + base_name, 'i_hw_clr_' + base_name
                    if hs in ports and hc in ports:
                        e['hs'].append((hi, lo, hs, hc, sel))
                        used.update((hs, hc))
                    else:
                        warn.append('%s.%s (w1cs): hardware ports %s/%s missing' % (r['name'], f['name'], hs, hc))
                elif typ in ('rwi', 'w1c', 'w1s'):
                    if we in ports and wd in ports:
                        e['hw'].append((hi, lo, we, wd, sel))
                        used.update((we, wd))
                    else:
                        warn.append('%s.%s (%s): hardware load ports %s/%s missing' % (r['name'], f['name'], typ, we, wd))
                elif we in ports or wd in ports:
                    warn.append('%s.%s is rw in the JSON but the block has the hardware load port %s'
                                % (r['name'], f['name'], we))
                    used.update((we, wd))
            entries.append(e)
    for p in ports:
        if p not in used:
            warn.append('port %s matches no field of the JSON' % p)
    offs = [e['off'] for e in entries]
    if len(set(offs)) != len(offs):
        warn.append('duplicate offsets in the JSON')

    o = []
    w = o.append
    w('// Generated by verification/env/tools/gen_csr_table.py from %s and %s; do not edit.' % (
        regs_path.replace('\\', '/').split('/')[-1], rtl_path.replace('\\', '/').split('/')[-1]))
    w('// %d table entries, %d repeat groups, %d ports, %d warnings.' % (len(entries), len(groups), len(ports), len(warn)))
    for x in warn:
        w('// WARNING: ' + x)
    w('localparam int CSR_N = %d;' % len(entries))
    w('localparam int CSR_WARN = %d;' % len(warn))
    used_lp = set(re.findall(r'LPARA_\w+', ' '.join(d for _, d in ports.values())))
    for lp in sorted(used_lp):
        w('localparam logic [31:0] %s = %s;' % (lp, lparams[lp]))
    w('// Built count of every repeat group: the testbench parameter CSR_PNF_N (one value for all groups).')
    for g, _ in groups:
        w('localparam logic [31:0] %s = CSR_PNF_N;' % g)
    w('')
    for name, (d, dims) in ports.items():
        w('logic %-40s %s;' % (dims, name))
    w('')
    w('%s #(' % module)
    w('  .PARA_ASYNCHRONOUS(32\'d0)' + ''.join(',\n  .%s(%s)' % (g, g) for g, _ in groups))
    w(') u_dut (.*);')
    w('')

    def table(fn, key, fmt):
        w('function automatic logic [31:0] %s(int i);' % fn)
        w('  case (i)')
        for i, e in enumerate(entries):
            w('    %d: return %s;' % (i, fmt(e[key])))
        w('    default: return \'0;')
        w('  endcase')
        w('endfunction')

    hx = lambda v: "32'h%08x" % v
    table('csr_off', 'off', hx)
    table('csr_grp', 'grp', lambda v: "32'd%d" % v)
    table('csr_idx', 'idx', lambda v: "32'd%d" % v)
    table('csr_rw', 'rw', hx)
    table('csr_rwi', 'rwi', hx)
    table('csr_w1c', 'w1c', hx)
    table('csr_w1cs', 'w1cs', hx)
    table('csr_w1s', 'w1s', hx)
    table('csr_ro', 'ro', hx)
    table('csr_konst', 'konst', hx)
    table('csr_rst', 'rst', hx)
    w('function automatic string csr_name(int i);')
    w('  case (i)')
    for i, e in enumerate(entries):
        w('    %d: return "%s";' % (i, e['name']))
    w('    default: return "?";')
    w('  endcase')
    w('endfunction')
    w('// Number of built registers of a repeat group (0 = single register).')
    w('function automatic int csr_count(int g);')
    w('  case (g)')
    for gi, (g, mx) in enumerate(groups):
        w('    %d: return (%s <= %d) ? int\'(%s) : %d;' % (gi + 1, g, mx, g, mx))
    w('    default: return 1;')
    w('  endcase')
    w('endfunction')
    w('function automatic bit csr_exists(int i);')
    w('  return int\'(csr_idx(i)) < csr_count(int\'(csr_grp(i)));')
    w('endfunction')
    w('// Read value of the ro bits that come from input ports.')
    w('function automatic logic [31:0] csr_ro_value(int i);')
    w('  logic [31:0] v; int k;')
    w('  v = \'0; k = int\'(csr_idx(i));')
    w('  case (i)')
    for i, e in enumerate(entries):
        if e['roin']:
            w('    %d: begin' % i)
            for hi, lo, p, sel in e['roin']:
                w('      v[%d:%d] = %s%s;' % (hi, lo, p, sel))
            w('    end')
    w('    default: ;')
    w('  endcase')
    w('  return v;')
    w('endfunction')
    w('// Value of the output ports of the rw, rwi and w1c fields, at their bit positions.')
    w('function automatic logic [31:0] csr_out_value(int i);')
    w('  logic [31:0] v; int k;')
    w('  v = \'0; k = int\'(csr_idx(i));')
    w('  case (i)')
    for i, e in enumerate(entries):
        if e['out']:
            w('    %d: begin' % i)
            for hi, lo, p, sel in e['out']:
                w('      v[%d:%d] = %s%s;' % (hi, lo, p, sel))
            w('    end')
    w('    default: ;')
    w('  endcase')
    w('  return v;')
    w('endfunction')
    w('// Bits of the w1cs fields cleared by the hardware clear that csr_hw_drive applies for the same we and d.')
    w('function automatic logic [31:0] csr_hwclr(int i, logic [31:0] we, logic [31:0] d);')
    w('  logic [31:0] v;')
    w("  v = '0;")
    w('  case (i)')
    for i, e in enumerate(entries):
        if e['hs']:
            w('    %d: begin' % i)
            for hi, lo, _, _, _ in e['hs']:
                w('      if ((|we[%d:%d]) && !d[%d]) v[%d:%d] = \'1;' % (hi, lo, lo, hi, lo))
            w('    end')
    w('    default: ;')
    w('  endcase')
    w('  return v;')
    w('endfunction')
    w('// Bits that have a hardware load (rwi and w1c fields) or a hardware set (w1cs fields).')
    w('function automatic logic [31:0] csr_hwmask(int i);')
    w('  case (i)')
    for i, e in enumerate(entries):
        m = 0
        for hi, lo, _, _, _ in e['hw'] + e['hs']:
            m |= ((1 << (hi - lo + 1)) - 1) << lo
        if m:
            w('    %d: return %s;' % (i, hx(m)))
    w('    default: return \'0;')
    w('  endcase')
    w('endfunction')
    w('// Drive the hardware load of every rwi / w1c field of entry i: a field loads when any bit of it is in we.')
    w('// w1cs fields: set the bits of we & d; the hardware clear is given when the lowest data bit of the field is 0.')
    w('task automatic csr_hw_drive(int i, logic [31:0] we, logic [31:0] d);')
    w('  int k;')
    w('  k = int\'(csr_idx(i));')
    w('  case (i)')
    for i, e in enumerate(entries):
        if e['hw'] or e['hs']:
            w('    %d: begin' % i)
            for hi, lo, we, wd, sel in e['hw']:
                w('      %s%s = |we[%d:%d]; %s%s = d[%d:%d];' % (we, sel, hi, lo, wd, sel, hi, lo))
            for hi, lo, hs, hc, sel in e['hs']:
                w('      %s%s = we[%d:%d] & d[%d:%d]; %s%s = (|we[%d:%d]) & ~d[%d];' % (
                    hs, sel, hi, lo, hi, lo, hc, sel, hi, lo, lo))
            w('    end')
    w('    default: ;')
    w('  endcase')
    w('endtask')
    w('// Clear every hardware load enable.')
    w('task automatic csr_hw_clear();')
    for name in ports:
        if name.startswith(('i_hw_we_', 'i_hw_set_', 'i_hw_clr_')):
            w('  %s = \'0;' % name)
    for name in ports:
        if name.startswith('i_hw_wdata_'):
            w('  %s = \'0;' % name)
    w('endtask')
    w('// Drive every ro input: rnd = 0 -> the JSON reset value of the field, 1 -> a random value.')
    w('task automatic csr_ro_drive(bit rnd);')
    done = set()
    for e in entries:
        for p, width, rst in e['rofields']:
            if p in done:
                continue
            done.add(p)
            if e['grp']:
                g = groups[e['grp'] - 1][0]
                w('  for (int k = 0; k < %s; k++) %s[k] = rnd ? %d\'($urandom) : %d\'(%d);' % (g, p, width, width, rst))
            else:
                w('  %s = rnd ? %d\'($urandom) : %d\'(%d);' % (p, width, width, rst))
    w('endtask')
    open(out_path, 'w', encoding='utf-8', newline='\n').write('\n'.join(o) + '\n')
    for x in warn:
        print('WARNING: ' + x)
    print('gen_csr_table: %d entries (%d repeat groups), %d ports, %d warnings -> %s' % (
        len(entries), len(groups), len(ports), len(warn), out_path))
    return 0


if __name__ == '__main__':
    sys.exit(main())

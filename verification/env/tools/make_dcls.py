#!/usr/bin/env python3
"""Generate rtl/m_canfd_dcls.sv (SM-15, dual-core lockstep) and the instance text for m_canfd_top.sv.

The core of the lockstep check is the four CAN-domain blocks m_canfd_btl, m_canfd_tdc, m_canfd_bsp and m_canfd_eml. The script reads their
port lists and the way m_canfd_top.sv connects them, then writes a module that holds a second copy (the shadow core) of the four blocks:
  - every input of the core that does not come from another block of the core is delayed by PARA_CANFD_DCLS_DLY clocks and drives the shadow;
  - the reset of the shadow is released PARA_CANFD_DCLS_DLY clocks after the reset of the main core;
  - every output of the main core that is connected to a net is delayed by the same number of clocks and compared with the output of the shadow;
  - the four blocks hold no synchronizer between asynchronous clock domains (rule of DCLS, DEC-169): the synchronized receive level is an input like the
    others, made once outside the core, and the shadow gets it delayed; the script stops with an error if one of the four blocks instantiates a
    synchronizer module;
  - the shadow is built without its own safety checks, so those outputs are not compared.
Run it again after a change of a port of the four blocks or of their connection in m_canfd_top.sv; it rewrites the text between the markers
'BEGIN GENERATED DCLS' and 'END GENERATED DCLS' in m_canfd_top.sv.
Usage: python make_dcls.py            (from any folder)   Exit status 0 on success.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.abspath(os.path.join(HERE, '..', '..', '..', 'rtl'))   # the tools moved to verification/env/tools
CORE = ['btl', 'tdc', 'bsp', 'eml']
CORE_FILES = ['m_canfd_%s' % m for m in CORE]
NOT_COMPARED = {'o_st_cmp_event', 'o_e2e_event_can', 'o_saf_fault'}
WIDE_VALID = {'w_rx_frame_can': 'w_rx_frame_valid_can'}   # wide output -> its valid net (compared when the shadow valid is 1)
SYNC_MODULES = ('m_canfd_sync_bit', 'm_canfd_sync_hsk', 'm_vlsit_afifo_sync', 'm_vlsit_afifo_cell_sync', 'm_vlsit_rst_sync')
BEGIN = '  // BEGIN GENERATED DCLS (verification/env/tools/make_dcls.py)'
END = '  // END GENERATED DCLS'


def read(p):
    return open(p, encoding='utf-8', newline='').read().replace('\r\n', '\n')


def module_ports(name):
    """Return {port: (direction, width_text or None)} and the ordered list of port names."""
    t = read(os.path.join(RTL, 'm_canfd_%s.sv' % name))
    i = t.index('\n) (\n')
    j = t.index('\n);', i)
    ports = {}
    order = []
    for ln in t[i:j].split('\n'):
        m = re.match(r'^\s*(input|output)\s+(?:wire|logic)\s*(\[[^\]]+\])?\s*(\w+)\s*,?\s*(//.*)?$', ln)
        if m:
            ports[m.group(3)] = (m.group(1), m.group(2))
            order.append(m.group(3))
    return ports, order


def instance_block(top, mod):
    m = re.search(r'^ *m_canfd_%s\s*(#\(.*?\))?\s*u_%s \(\n(.*?)^ *\);' % (mod, mod), top, re.S | re.M)
    if not m:
        raise SystemExit('instance of m_canfd_%s not found in m_canfd_top.sv' % mod)
    return m.group(1) or '', m.group(2)


def connections(body):
    out = []
    for ln in body.split('\n'):
        m = re.match(r'^\s*\.(\w+)\s*\((.*)\)\s*,?\s*$', ln)
        if m:
            e = m.group(2).strip()
            out.append((m.group(1), '' if e.startswith('w_unused_') else e))   # named open output
    return out


def width_of(wt):
    """Return (numeric part, number of LPARA_CANFD_FRAME_W)."""
    if wt is None:
        return 1, 0
    m = re.match(r'^\[(\d+):0\]$', wt)
    if m:
        return int(m.group(1)) + 1, 0
    if wt == '[LPARA_CANFD_FRAME_W-1:0]':
        return 0, 1
    raise SystemExit('unsupported width ' + wt)


def wtxt(n, k):
    if k == 0:
        return str(n)
    return 'LPARA_CANFD_FRAME_W' if n == 0 and k == 1 else '%d + %d * LPARA_CANFD_FRAME_W' % (n, k)


def decl(wt):
    return '' if wt is None else wt + ' '


def bare(net):
    return re.sub(r'^w_', '', net)


def shadow(net):
    return 'w_s_' + bare(net)


def main_port(net):
    return 'i_m_' + bare(net)


def concat(indent, head, items, tail):
    """Concatenation broken into lines of at most 100 characters."""
    out = []
    line = indent + head
    for k, it in enumerate(items):
        piece = it + (', ' if k < len(items) - 1 else tail)
        if len(line) + len(piece.rstrip()) > 100:
            out.append(line.rstrip())
            line = indent + '  ' + piece
        else:
            line += piece
    return out + [line.rstrip()]


def port_lines(groups):
    """Port declarations in groups with aligned columns (FIL-05, FIL-06)."""
    rows = [r for _, g in groups for r in g]
    wmax = max(len(r[2] or '') for r in rows)
    out = []
    for k, (title, g) in enumerate(groups):
        if k:
            out.append('')
        out.append('  // ' + title)
        out += [('  %-6s %-5s %-*s %s' % (d, t, wmax, w or '', n)) + ',' for d, t, w, n in g]
    out[-1] = out[-1][:-1]
    return out


def check_no_sync():
    """DEC-169: a block that is duplicated must not contain a synchronizer between asynchronous clock domains."""
    bad = []
    pending = list(CORE_FILES)
    seen = set()
    while pending:
        name = pending.pop()
        if name in seen:
            continue
        seen.add(name)
        path = os.path.join(RTL, name + '.sv')
        if not os.path.exists(path):
            continue
        txt = re.sub(r'//[^\n]*', '', read(path))
        for m in re.finditer(r'^\s*(m_canfd_\w+|m_vlsit_\w+)\s*(?:#\s*\(|\w+\s*\()', txt, re.M):
            if m.group(1) in SYNC_MODULES:
                bad.append((name, m.group(1)))
            else:
                pending.append(m.group(1))
    return bad


def main():
    bad = check_no_sync()
    if bad:
        raise SystemExit('DCLS rule violated: a duplicated block instantiates a synchronizer: %s' % bad)
    top = read(os.path.join(RTL, 'm_canfd_top.sv'))
    info = {}
    for mod in CORE:
        ports, order = module_ports(mod)
        params, body = instance_block(top, mod)
        info[mod] = (ports, order, params, connections(body))

    # nets driven by an output of the core
    int_nets = {}
    for mod in CORE:
        ports, order, params, conns = info[mod]
        for p, e in conns:
            if p in ports and ports[p][0] == 'output' and re.match(r'^\w+$', e):
                int_nets[e] = ports[p][1]

    ext = {}            # expression -> (port name in the dcls, width text)
    ext_order = []
    shadow_conn = {mod: [] for mod in CORE}
    outs = []           # (net, width text)
    open_outs = []      # outputs of the shadow without a reader
    for mod in CORE:
        ports, order, params, conns = info[mod]
        for p, e in conns:
            d, wt = ports[p]
            if p in ('i_clk_can',):
                shadow_conn[mod].append((p, 'i_clk_can'))
            elif p in ('i_rst_n_can',):
                shadow_conn[mod].append((p, 'w_rst_n_shadow'))
            elif d == 'input':
                if e in int_nets:
                    shadow_conn[mod].append((p, shadow(e)))
                elif re.match(r"^\d+'[bdh]\w+$", e):
                    shadow_conn[mod].append((p, e))
                else:
                    if e not in ext:
                        ext[e] = ('i_x_' + re.sub(r'^w_', '', re.sub(r'\W+', '_', e).strip('_')), wt)
                        ext_order.append(e)
                    shadow_conn[mod].append((p, 'w_d_' + ext[e][0][4:]))
            else:
                if e and re.match(r'^\w+$', e):
                    shadow_conn[mod].append((p, shadow(e)))
                    if p not in NOT_COMPARED:
                        outs.append((e, wt))
                else:
                    shadow_conn[mod].append((p, 'w_unused_s_' + p[2:].replace('timestamp', 'ts')))
                    open_outs.append((p, wt))
    # the wide frame bundles (LPARA_CANFD_FRAME_W bits) are handled apart from the narrow nets: they are held by their producer, so the parameter
    # PARA_CANFD_DCLS_HELD can leave them without the delay line (DEC-170)
    is_wide = lambda wt: width_of(wt)[1] > 0
    ext_wide = [e for e in ext_order if is_wide(ext[e][1])]
    ext_narrow = [e for e in ext_order if not is_wide(ext[e][1])]
    outs_all = list(dict.fromkeys(outs))
    outs_wide = [(e, wt) for e, wt in outs_all if is_wide(wt)]
    outs_narrow = [(e, wt) for e, wt in outs_all if not is_wide(wt)]
    for e, wt in outs_wide:
        if e not in WIDE_VALID:
            raise SystemExit('wide output %s has no valid net in WIDE_VALID' % e)
    in_w = [0, 0]
    for e in ext_narrow:
        n, k = width_of(ext[e][1])
        in_w[0] += n
        in_w[1] += k
    out_w = [0, 0]
    for e, wt in outs_narrow:
        n, k = width_of(wt)
        out_w[0] += n
        out_w[1] += k

    # dcls parameters: pass-through of the simple PARA_ names; the safety build parameters are 0 in the shadow
    pnames = []
    shadow_params = {}
    for mod in CORE:
        ps = []
        for ln in info[mod][2].split(chr(10)):
            m = re.match(r'^\s*\.(\w+)\s*\((.*)\)\s*,?\s*$', ln)
            if not m:
                continue
            n, e = m.group(1), m.group(2).strip()
            if re.match(r'^PARA_\w+$', e) and 'SAF' not in e:
                if e not in pnames:
                    pnames.append(e)
                ps.append((n, e))
            elif 'SAF' in n or 'SAF' in e:
                ps.append((n, "32'd0"))
            else:
                raise SystemExit('parameter expression not handled: %s %s' % (n, e))
        shadow_params[mod] = ps

    L = []
    a = L.append
    a('/*')
    a(' * Project      : CAN FD Controller')
    a(' * Author       : Nguyen Hung Quan (user)')
    a(' * AI Flow      : VLSIT RTL Generator AI Automation Flow')
    a(' * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model')
    a(' * Date         : 2026-11-18')
    a(' * Description  : Safety mechanism SM-15: dual-core lockstep. A shadow copy of the CAN core')
    a(' *                (m_canfd_btl, m_canfd_tdc, m_canfd_bsp, m_canfd_eml) gets the inputs of the')
    a(' *                main core delayed by PARA_CANFD_DCLS_DLY clocks and its reset released that')
    a(' *                many clocks later. The outputs of the main core, delayed by the same number of')
    a(' *                clocks, are compared with the outputs of the shadow in every clock; a')
    a(' *                difference raises the event o_dcls_event_can.')
    a(' *                GENERATED by verification/env/tools/make_dcls.py from the ports of the four')
    a(' *                blocks and their connection in m_canfd_top.sv: do not edit.')
    a(' * Decision     : TBD-060, REQ-SAFE-007')
    a(' */')
    a('`timescale 1ns/1ps')
    a('')
    a('module m_canfd_dcls #(')
    for n in pnames:
        a('  // Parameter Description: the same parameter of the main core blocks.')
        a('  // Parameter values: as in m_canfd_top.')
        a('  // Parameter unit: as in m_canfd_top.')
        a("  parameter logic [31:0] %s = 32'd%d," % (n, {'PARA_CANFD_DATA_MAX': 64, 'PARA_CANFD_FD_EN': 1, 'PARA_CANFD_NISO_EN': 1, 'PARA_CANFD_RTR_EN': 1}.get(n, 0)))
    a('  // Parameter Description: the wide frame bundles (the Tx frame and the TT reference frame in, the')
    a('  // Rx frame out) are held by their producer for more clocks than the delay. 1 = they get no delay')
    a('  // line: the shadow reads the same held bundle DLY clocks later and the Rx frame is compared when')
    a('  // the valid of the shadow is 1 (about 2300 flip-flops fewer at 64 data bytes, measured by')
    a('  // generic synthesis); 0 = they are delayed and compared in every clock.')
    a('  // Parameter values: 0, 1; default is 0.')
    a('  // Parameter unit: none')
    a("  parameter logic [31:0] PARA_CANFD_DCLS_HELD = 32'd0,")
    a('  // Parameter Description: delay of the shadow core against the main core (common-cause')
    a('  // protection: a transient on a shared input or a shared clock edge hits the two cores in')
    a('  // different clocks).')
    a('  // Parameter values: 2 to 4; default is 2.')
    a('  // Parameter unit: clock')
    a("  parameter logic [31:0] PARA_CANFD_DCLS_DLY = 32'd2,")
    a("  localparam logic [31:0] LPARA_CANFD_FRAME_W = 32'd32 * (32'd4 + PARA_CANFD_DATA_MAX / 32'd4),")
    a("  localparam logic [31:0] LPARA_DCLS_REL_W = PARA_CANFD_DCLS_DLY - 32'd1,")
    a("  localparam logic [31:0] LPARA_DCLS_WIDE_IN_W = 32'd%d * LPARA_CANFD_FRAME_W," % len(ext_wide))
    a("  localparam logic [31:0] LPARA_DCLS_RUN_LSB = 32'd128,")
    a("  localparam logic [31:0] LPARA_DCLS_RUN_W = 32'd32,")
    a("  localparam logic [31:0] LPARA_DCLS_WIDE_OUT_W = 32'd%d * LPARA_CANFD_FRAME_W," % len(outs_wide))
    a('  localparam logic [31:0] LPARA_DCLS_IN_W = %s,' % wtxt(*in_w).replace('LPARA_CANFD_FRAME_W', 'LPARA_CANFD_FRAME_W'))
    a('  localparam logic [31:0] LPARA_DCLS_OUT_W = %s' % wtxt(*out_w))
    a(') (')
    PORTS = [('input', 'wire', ext[e][1], ext[e][0]) for e in ext_order]
    n_in = len(PORTS)
    seen = set()
    for e, wt in outs:
        if e in seen:
            continue
        seen.add(e)
        PORTS.append(('input', 'wire', wt, main_port(e)))
    for ln in port_lines([
            ('CAN clock and reset', [('input', 'wire', None, 'i_clk_can'), ('input', 'wire', None, 'i_rst_n_can')]),
            ('Inputs of the core that do not come from the core itself (the nets of the main core)', PORTS[:n_in]),
            ('Outputs of the main core', PORTS[n_in:]),
            ('Result: level while the outputs of the two cores differ',
             [('output', 'logic', None, 'o_dcls_event_can')])]):
        a(ln)
    a(');')
    a('')
    a('  logic [LPARA_DCLS_REL_W-1:0] reg_rel;')
    a('  logic reg_rst_n_shadow;')
    a('  logic w_rst_n_shadow;')
    a('  logic [PARA_CANFD_DCLS_DLY-1:0] reg_cmp_dly;')
    a('  logic reg_cmp_en;')
    a('  logic reg_dcls_event_can;')
    a('  logic w_wide_diff;')
    a('  logic w_unused_shadow_chk;')
    a('  logic [LPARA_DCLS_IN_W-1:0] w_in_vec;')
    a('  logic [LPARA_DCLS_IN_W-1:0] w_in_dly;')
    a('  logic [LPARA_DCLS_OUT_W-1:0] w_out_vec;')
    a('  logic [LPARA_DCLS_OUT_W-1:0] w_out_dly;')
    a('  logic [LPARA_DCLS_OUT_W-1:0] w_sh_vec;')
    for e in ext_order:
        a('  logic %sw_d_%s;' % (decl(ext[e][1]), ext[e][0][4:]))
    for n, wt in sorted(int_nets.items()):
        a('  logic %s%s;' % (decl(wt), shadow(n)))
    for p, wt in open_outs:
        a('  logic %sw_unused_s_%s;' % (decl(wt), p[2:].replace('timestamp', 'ts')))
    a('')
    a('  // The reset of the shadow is released DLY clocks after the reset of the main core, so that it')
    a('  // starts with the delayed inputs. The compare enable has its own delay line: the flops that')
    a('  // drive the drive the reset are not used as data..')
    a('  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_dcls_rel')
    a('    if (!i_rst_n_can) begin')
    a('      reg_rel <= \'0;')
    a('      reg_rst_n_shadow <= 1\'b0;')
    a('      reg_cmp_dly <= {PARA_CANFD_DCLS_DLY{1\'b0}};')
    a('      reg_cmp_en <= 1\'b0;')
    a('    end else begin')
    a('      reg_rel <= LPARA_DCLS_REL_W\'({reg_rel, 1\'b1});')
    a('      reg_rst_n_shadow <= reg_rel[LPARA_DCLS_REL_W-1];')
    a('      reg_cmp_dly <= {reg_cmp_dly[PARA_CANFD_DCLS_DLY-2:0], 1\'b1};')
    a('      reg_cmp_en <= reg_cmp_dly[PARA_CANFD_DCLS_DLY-1];')
    a('    end')
    a('  end')
    a('')
    a('  // Reset of the shadow core: asynchronous assertion, delayed synchronous release.')
    a('  assign w_rst_n_shadow = reg_rst_n_shadow;')
    a('')
    a('  // Narrow inputs of the core through one delay line.')
    L += concat('  ', 'assign w_in_vec = {', [ext[e][0] for e in ext_narrow], '};')
    a('  m_canfd_dcls_dly #(')
    a('    .PARA_CANFD_DCLS_W   (LPARA_DCLS_IN_W),')
    a('    .PARA_CANFD_DCLS_DLY (PARA_CANFD_DCLS_DLY)')
    a('  ) u_dly_in (')
    a('    .i_clk_can   (i_clk_can),')
    a('    .i_rst_n_can (i_rst_n_can),')
    a('    .i_data      (w_in_vec),')
    a('    .o_data      (w_in_dly)')
    a('  );')
    a('  // Delayed inputs of the shadow core.')
    L += concat('  ', 'assign {', ['w_d_' + ext[e][0][4:] for e in ext_narrow], '} = w_in_dly;')
    a('')
    a('  // Wide frame bundles in: delayed like the other inputs, or (PARA_CANFD_DCLS_HELD = 1) read')
    a('  // directly: they are held by their producer until at least DLY clocks after the main core took')
    a('  // them, so the shadow takes the same value DLY clocks later. Payload word 0 of the TT record')
    a('  // holds the running global time, which is not held, so it is always delayed.')
    a('  generate')
    a("    if (PARA_CANFD_DCLS_HELD == 32'd1) begin : gen_in_held")
    tt_in = [ext[e][0] for e in ext_wide if 'tt_ref_frame' in ext[e][0]]
    if len(tt_in) != 1:
        raise SystemExit('one TT reference record is expected among the wide inputs: %s' % tt_in)
    a('      logic [LPARA_DCLS_RUN_W-1:0] w_run_dly;')
    a('      // Payload word 0 of the TT record carries the running global time: delayed in every build.')
    a('      m_canfd_dcls_dly #(')
    a('        .PARA_CANFD_DCLS_W   (LPARA_DCLS_RUN_W),')
    a('        .PARA_CANFD_DCLS_DLY (PARA_CANFD_DCLS_DLY)')
    a('      ) u_dly_in_run (')
    a('        .i_clk_can   (i_clk_can),')
    a('        .i_rst_n_can (i_rst_n_can),')
    a('        .i_data      (%s[LPARA_DCLS_RUN_LSB +: LPARA_DCLS_RUN_W]),' % tt_in[0])
    a('        .o_data      (w_run_dly)')
    a('      );')
    for e in ext_wide:
        n = ext[e][0]
        if n == tt_in[0]:
            a('')
            a('      // Held TT record: the shadow reads the nets of the main core, except the running time.')
            a('      assign w_d_%s = {' % n[4:])
            a('        %s[LPARA_CANFD_FRAME_W-1:LPARA_DCLS_RUN_LSB+LPARA_DCLS_RUN_W],' % n)
            a('        w_run_dly, %s[LPARA_DCLS_RUN_LSB-1:0]};' % n)
        else:
            a('')
            a('      // Held bundle: the shadow reads the nets of the main core.')
            a('      assign w_d_%s = %s;' % (n[4:], n))
    a('    end else begin : gen_in_wide_dly')
    a('      logic [%s-1:0] w_wide_in_vec;' % 'LPARA_DCLS_WIDE_IN_W')
    a('      logic [%s-1:0] w_wide_in_dly;' % 'LPARA_DCLS_WIDE_IN_W')
    a('      // Wide inputs through their own delay line.')
    a('      assign w_wide_in_vec = {' + ', '.join(ext[e][0] for e in ext_wide) + '};')
    a('      m_canfd_dcls_dly #(')
    a('        .PARA_CANFD_DCLS_W   (%s),' % 'LPARA_DCLS_WIDE_IN_W')
    a('        .PARA_CANFD_DCLS_DLY (PARA_CANFD_DCLS_DLY)')
    a('      ) u_dly_in_wide (')
    a('        .i_clk_can   (i_clk_can),')
    a('        .i_rst_n_can (i_rst_n_can),')
    a('        .i_data      (w_wide_in_vec),')
    a('        .o_data      (w_wide_in_dly)')
    a('      );')
    a('')
    a('      // Delayed wide inputs of the shadow core.')
    a('      assign {' + ', '.join('w_d_' + ext[e][0][4:] for e in ext_wide) + '} = w_wide_in_dly;')
    a('    end')
    a('  endgenerate')
    a('')
    a('  // Outputs of the main core through the same delay.')
    L += concat('  ', 'assign w_out_vec = {', [main_port(e) for e, _ in outs_narrow], '};')
    a('  m_canfd_dcls_dly #(')
    a('    .PARA_CANFD_DCLS_W   (LPARA_DCLS_OUT_W),')
    a('    .PARA_CANFD_DCLS_DLY (PARA_CANFD_DCLS_DLY)')
    a('  ) u_dly_out (')
    a('    .i_clk_can   (i_clk_can),')
    a('    .i_rst_n_can (i_rst_n_can),')
    a('    .i_data      (w_out_vec),')
    a('    .o_data      (w_out_dly)')
    a('  );')
    a('  // Outputs of the shadow core in the order of the main core.')
    L += concat('  ', 'assign w_sh_vec = {', [shadow(e) for e, _ in outs_narrow], '};')
    a('')
    # wide outputs: compared with the delayed bundle in every clock, or (HELD) with the held bundle when the valid of the shadow is 1
    a('  // Wide outputs: compared with the delayed bundle in every clock, or (HELD) with the held bundle')
    a('  // when the valid of the shadow is 1.')
    a('  generate')
    a("    if (PARA_CANFD_DCLS_HELD == 32'd1) begin : gen_out_held")
    a('      // Held bundle: compared while the shadow marks its own bundle valid.')
    a('      assign w_wide_diff = ' + ' | '.join('(%s & (%s != %s))' % (shadow(WIDE_VALID[e]), main_port(e), shadow(e)) for e, _ in outs_wide) + ';')
    a('    end else begin : gen_out_wide_dly')
    a('      logic [%s-1:0] w_wide_out_dly;' % 'LPARA_DCLS_WIDE_OUT_W')
    a('      m_canfd_dcls_dly #(')
    a('        .PARA_CANFD_DCLS_W   (%s),' % 'LPARA_DCLS_WIDE_OUT_W')
    a('        .PARA_CANFD_DCLS_DLY (PARA_CANFD_DCLS_DLY)')
    a('      ) u_dly_out_wide (')
    a('        .i_clk_can   (i_clk_can),')
    a('        .i_rst_n_can (i_rst_n_can),')
    a('        .i_data      ({' + ', '.join(main_port(e) for e, _ in outs_wide) + '}),')
    a('        .o_data      (w_wide_out_dly)')
    a('      );')
    a('')
    a('      // Delayed bundle: compared in every clock.')
    a('      assign w_wide_diff = (w_wide_out_dly != {' + ', '.join(shadow(e) for e, _ in outs_wide) + '});')
    a('    end')
    a('  endgenerate')
    a('')
    for mod in CORE:
        params = shadow_params[mod]
        if params:
            a('  m_canfd_%s #(' % mod)
            for k, (n, e) in enumerate(params):
                a('    .%s (%s)%s' % (n, e, ',' if k < len(params) - 1 else ''))
            a('  ) u_shadow_%s (' % mod)
        else:
            a('  m_canfd_%s u_shadow_%s (' % (mod, mod))
        conns = shadow_conn[mod]
        for k, (n, e) in enumerate(conns):
            a('    .%s (%s)%s' % (n, e, ',' if k < len(conns) - 1 else ''))
        a('  );')
        a('')
    nc = [shadow(e) for mod in CORE for p, e in info[mod][3] if p in NOT_COMPARED and e]
    if nc:
        a('  // The shadow is built without its own safety checks: these outputs are constant and not compared.')
        L += concat('  ', 'assign w_unused_shadow_chk = ^{', nc, '};')
        a('')
    a('  // Compare the delayed outputs of the main core with the outputs of the shadow; the first clock')
    a('  // after the release is skipped.')
    a('  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_dcls_cmp')
    a('    if (!i_rst_n_can)')
    a('      reg_dcls_event_can <= 1\'b0;')
    a('    else')
    a('      reg_dcls_event_can <= reg_cmp_en & ((w_out_dly != w_sh_vec) | w_wide_diff);')
    a('  end')
    a('')
    a('  // Event level to the interrupt logic.')
    a('  assign o_dcls_event_can = reg_dcls_event_can;')
    a('')
    a('endmodule')
    open(os.path.join(RTL, 'm_canfd_dcls.sv'), 'w', encoding='utf-8', newline='\n').write('\n'.join(L) + '\n')

    # instance text for the top
    T = []
    t = T.append
    t(BEGIN)
    t('  generate')
    t('    if (LPARA_CANFD_SAF_BUILD[12]) begin : gen_dcls')
    t('      m_canfd_dcls #(')
    for n in pnames:
        t('        .%s (%s),' % (n, n))
    t('        .PARA_CANFD_DCLS_HELD (PARA_CANFD_SAF_DUP_HELD_EN),')
    t('        .PARA_CANFD_DCLS_DLY (LPARA_CANFD_DCLS_DLY)')
    t('      ) u_dcls (')
    t('        .i_clk_can           (i_clk_can),')
    t('        .i_rst_n_can         (w_rst_n_can),')
    for e in ext_order:
        t('        .%s (%s),' % (ext[e][0], e))
    seen = set()
    for e, wt in outs:
        if e in seen:
            continue
        seen.add(e)
        t('        .%s (%s),' % (main_port(e), e))
    t('        .o_dcls_event_can    (w_dcls_event_can)')
    t('      );')
    t('    end else begin : gen_no_dcls')
    t('      // Without SM-15 there is no lockstep fault.')
    t('      assign w_dcls_event_can = 1\'b0;')
    t('    end')
    t('  endgenerate')
    t(END)
    snippet = '\n'.join(T) + '\n'
    if BEGIN in top:
        i = top.index(BEGIN)
        j = top.index(END) + len(END) + 1
        top = top[:i] + snippet + top[j:]
        crlf = '\r\n' in open(os.path.join(RTL, 'm_canfd_top.sv'), encoding='utf-8', newline='').read()
        open(os.path.join(RTL, 'm_canfd_top.sv'), 'w', encoding='utf-8', newline='').write(top.replace('\n', '\r\n') if crlf else top)
        print('top updated')
    else:
        open(os.path.join(HERE, 'dcls_top_snippet.txt'), 'w', encoding='utf-8').write(snippet)
        print('markers not in top: snippet written to tmp/dcls_top_snippet.txt')
    print('inputs: %d ports (%d wide), %s bits narrow; outputs: %d nets (%d wide), %s bits narrow' % (len(ext_order), len(ext_wide), wtxt(*in_w), len(outs_all), len(outs_wide), wtxt(*out_w)))
    return 0


if __name__ == '__main__':
    sys.exit(main())

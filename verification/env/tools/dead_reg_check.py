#!/usr/bin/env python3
"""Find registers that are never loaded in a parameter configuration.

A flip-flop whose D input is its own Q (or whose enable is constant 0) after `proc` holds its reset value for ever.
Synopsys DC reports such an always_ff register as a latch (ELAB-395 with hdlin_check_no_latch) or removes it
(ELAB-976); simulation and Verilator lint do not see it. The check elaborates the design with yosys-slang for each
configuration and lists every such register bit with its source line.

Usage (from the rtl folder):
  python ../verification/env/tools/dead_reg_check.py --out <dir> [--configs default,all_on,...]
Configurations: default, all_off, all_on and flip:<PARA> (the binary enable inverted from its default). Since BUG-411
(2026-12-22) an illegal combination stops the elaboration, so each configuration is made legal by legalize():
the flipped enable keeps its value and its prerequisites or dependents follow (for example flip:FD_EN also clears
NISO_EN and TDC_EN and sets DATA_MAX = 8).
Exit code: 0 no dead register in any configuration, 1 findings, 2 tool error.
"""
import argparse, json, os, re, shutil, subprocess, sys
from pathlib import Path

RTL = Path.cwd()
CELLS = next((p / '000_Common/rtl_cells' for p in RTL.resolve().parents if (p / '000_Common/rtl_cells').is_dir()), RTL)
FF_TYPES = {'$dff', '$adff', '$dffe', '$adffe', '$sdff', '$sdffe', '$sdffce', '$aldff', '$aldffe', '$dffsr', '$dffsre'}
# Binary enables of m_canfd_top (default value); width and count parameters are left at their default.
ENABLES = {}
for m in re.finditer(r"parameter logic \[31:0\] (PARA_CANFD_[A-Z0-9_]+) = 32'd(\d+)",
                     (RTL / 'm_canfd_top.sv').read_text(encoding='utf-8')):
    name, val = m.group(1), int(m.group(2))
    if (name.endswith('_EN') or name in ('PARA_CANFD_DMA_HS',)) and val in (0, 1):
        ENABLES[name] = val


# Prerequisites of the HDS section 8 illegal-combination list (REQ-PARAM-002, elaboration $error since BUG-411,
# 2026-12-22): an enable at 1 needs its prerequisite at 1; TDC_EN equals FD_EN; DATA_MAX above 8 needs FD_EN.
P = 'PARA_CANFD_'
NEEDS = {P + 'NISO_EN': P + 'FD_EN', P + 'TS_EXT_EN': P + 'TS_EN', P + 'TT_L2_EN': P + 'TT_EN',
         P + 'TT_EXTSYNC_EN': P + 'TT_L2_EN', P + 'SAF_TRG_EN': P + 'TT_EN', P + 'SAF_DMA_EN': P + 'DMA_EN'}


def legalize(params, lead=None):
    # Make an enable vector legal: the flipped (lead) parameter keeps its value, the others follow it.
    v = dict(ENABLES)
    v.update(params)
    forced = {lead}
    if lead == P + 'TDC_EN':
        v[P + 'FD_EN'] = v[lead]
    for _ in range(4):
        for k, need in NEEDS.items():
            if k in v and need in v and v[k] == 1 and v[need] == 0:
                if k in forced:
                    v[need] = 1
                    forced.add(need)
                else:
                    v[k] = 0
        if P + 'TDC_EN' in v and P + 'FD_EN' in v:
            v[P + 'TDC_EN'] = v[P + 'FD_EN']
    out = {k: x for k, x in v.items() if k in params or x != ENABLES.get(k)}
    if v.get(P + 'FD_EN') == 0:
        out[P + 'DATA_MAX'] = 8
    return out


def config_params(cfg):
    if cfg == 'default':
        return {}
    if cfg == 'all_off':
        return legalize({k: 0 for k in ENABLES})
    if cfg == 'all_on':
        return legalize({k: 1 for k in ENABLES})
    if cfg.startswith('flip:'):
        k = cfg[5:]
        return legalize({k: 1 - ENABLES[k]}, lead=k)
    raise SystemExit(f'unknown configuration {cfg}')


def run(cfg, out):
    params = config_params(cfg)
    tag = cfg.replace(':', '_')
    js = Path(str(out / f'{tag}.json').replace(chr(92), '/'))
    gopts = ' '.join(f'-G {k}={v}' for k, v in params.items())
    cells = ' '.join(str(p).replace('\\', '/') for p in sorted(CELLS.glob('VLSIT_CELL_*.sv')))
    script = (f'read_slang -D VLSIT_SYNTHESIS {cells} -F filelist.f --top m_canfd_top {gopts}; '
              f'proc; opt_expr; opt_clean; write_json {str(js).replace(chr(92), "/")}')
    log = out / f'{tag}.log'
    env = dict(os.environ)
    suite = os.environ.get('OSS_CAD_SUITE', r'C:/Tools/oss-cad-suite')
    env['PATH'] = os.pathsep.join([os.path.join(suite, 'bin'), os.path.join(suite, 'lib'), env.get('PATH', '')])
    with open(log, 'w') as fh:
        yosys = shutil.which('yosys') or os.path.join(suite, 'bin', 'yosys.exe' if os.name == 'nt' else 'yosys')
        rc = subprocess.run([yosys, '-q', '-m', 'slang', '-p', script], stdout=fh, stderr=subprocess.STDOUT,
                            env=env).returncode
    if rc != 0:
        return None, f'yosys rc={rc}, see {log}'
    return analyse(js), None


def analyse(js):
    data = json.loads(js.read_text())
    found = []
    for mname, mod in data['modules'].items():
        names = {}
        for nname, n in mod.get('netnames', {}).items():
            for i, b in enumerate(n['bits']):
                if isinstance(b, int) and (b not in names or nname.startswith('reg_')):
                    names[b] = f'{nname}[{i}]' if len(n['bits']) > 1 else nname
        for cname, c in mod.get('cells', {}).items():
            if c['type'] not in FF_TYPES:
                continue
            con = c['connections']
            q, d = con.get('Q', []), con.get('D', [])
            en = con.get('EN')
            en_pol = c.get('parameters', {}).get('EN_POLARITY', '1')
            en_dead = en is not None and len(en) == 1 and isinstance(en[0], str) and \
                int(en[0]) != int(str(en_pol), 2 if set(str(en_pol)) <= {'0', '1'} else 10) % 2
            dead = [i for i, (qb, db) in enumerate(zip(q, d)) if qb == db] if not en_dead else list(range(len(q)))
            if dead:
                src = c.get('attributes', {}).get('src', '?')
                src = re.sub(r'.*[\\/]', '', src.split('|')[0])
                regs = sorted({re.sub(r'\[\d+\]$', '', names.get(q[i], '?')) for i in dead})
                found.append((mname, ','.join(regs), len(dead), len(q), src, 'EN=0' if en_dead else 'D=Q'))
        # yosys-slang replaces a register that is assigned only in its reset branch by an undriven (x) constant
        # instead of a flip-flop: a named reg_* net with x bits is that register (DC: latch, ELAB-395/978).
        for nname, n in mod.get('netnames', {}).items():
            leaf = nname.split('.')[-1]
            if not leaf.startswith('reg_'):
                continue
            xb = [i for i, b in enumerate(n['bits']) if b == 'x']
            if xb:
                src = re.sub(r'.*[\\/]', '', n.get('attributes', {}).get('src', '?').split('|')[0])
                found.append((mname, nname, len(xb), len(n['bits']), src, 'never loaded (x)'))
    return found


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    ap.add_argument('--configs', default='')
    a = ap.parse_args()
    out = Path(a.out); out.mkdir(parents=True, exist_ok=True)
    cfgs = a.configs.split(',') if a.configs else (['default', 'all_off', 'all_on'] + [f'flip:{k}' for k in ENABLES])
    total = 0; err = 0
    for cfg in cfgs:
        found, e = run(cfg, out)
        if e:
            print(f'CONFIG {cfg}: ERROR {e}'); err += 1; continue
        print(f'CONFIG {cfg}: {len(found)} dead register cells')
        for f in sorted(found):
            print(f'  {f[0][:60]:60s} {f[1]:40s} {f[2]}/{f[3]} bits {f[5]} {f[4]}')
        total += len(found)
        (out / f"{cfg.replace(':', '_')}.json").unlink()
    print(f'RESULT: {total} findings in {len(cfgs)} configurations, {err} errors')
    sys.exit(2 if err else (1 if total else 0))


if __name__ == '__main__':
    main()

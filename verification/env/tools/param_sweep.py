#!/usr/bin/env python3
"""TEST-030 / TEST-062 elaboration sweep of m_canfd_top (impl-2026-12-21 B6-Y, BUG-606, BUG-607).

Legal configurations (HDS section 8: CFG-MIN, fdlite, fdlite_d16, every size parameter at its lower and upper limit, the
safety levels 0, 1, 2, level 2 with TT and with DUP) must elaborate with no %Error. Illegal ones (the list "Illegal
combinations (REQ-PARAM-002)" of HDS section 8) must stop the elaboration with an error whose text names REQ-PARAM-002.

Elaborator: Verilator --lint-only (the $error of a generate-if is %Warning-USERERROR in 5.054; -Wno-fatal is not given, so
it makes the exit code non-zero). Run from any folder:
  python param_sweep.py [--jobs 2] [--only legal|illegal]
Environment: VERILATOR (default verilator_bin), VERILATOR_ROOT.
Output: one line per case, LEGAL-OK / LEGAL-FAIL / REJECTED / ACCEPTED, then
  "SWEEP RESULT: <n> legal ok of <n>, <n> illegal rejected of <n>"; exit 0 only when every case gives the expected verdict.
"""
import argparse
import concurrent.futures
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
RTL = os.path.abspath(os.path.join(HERE, '..', '..', '..', 'rtl'))
V = os.environ.get('VERILATOR', 'verilator_bin')

MIN = dict(FD_EN=0, NISO_EN=0, RTR_EN=0, TDC_EN=0, TXEVT_EN=0, TRTX_EN=0, TS_EN=0, TOUT_EN=0, DMA_EN=0, PN_EN=0, RED_EN=0,
           IRQ_INJ_EN=0, RXFIFO_NUM=1, RXBUF_MAX=0, TXBUF_MAX=4, MRAM_AW=10, RXHOLD_DEPTH=2, DATA_MAX=8)
FDLITE = dict(NISO_EN=0, RTR_EN=0, TRTX_EN=0, TS_W=16, DMA_EN=0, PN_EN=0, RED_EN=0, IRQ_INJ_EN=0, RXFIFO_NUM=1, RXBUF_MAX=0,
              TXBUF_MAX=8, TXE_MAX=8, RXF_MAX=16, MRAM_AW=12)
LEGAL = [
    ('default', {}),
    ('cfg_min', MIN),
    ('fdlite', FDLITE),
    ('fdlite_d16', dict(FDLITE, DATA_MAX=16)),
    ('min_sizes', dict(MRAM_AW=8, TXBUF_MAX=1, RXF_MAX=2, TXE_MAX=1, RXBUF_MAX=0, RXFIFO_NUM=1, PN_NUM=1, DATA_MAX=8, FD_EN=0,
                       NISO_EN=0, TDC_EN=0)),
    ('max_sizes', dict(MRAM_AW=14, TXBUF_MAX=32, RXF_MAX=64, TXE_MAX=32, RXBUF_MAX=64, PN_NUM=8, DATA_MAX=64, RXHOLD_DEPTH=16,
                       TXH_PIPE_STAGES=2)),
    ('tt_trig1', dict(TT_EN=1, TRIG_NUM=1)),
    ('tt_trig64_l2_ext', dict(TT_EN=1, TT_L2_EN=1, TT_EXTSYNC_EN=1, TRIG_NUM=64)),
    ('ts16_ext', dict(TS_W=16, TS_EXT_EN=1)),
    ('dma_hs1', dict(DMA_HS=1)),
    ('saf_l1', dict(SAF_LEVEL=1)),
    ('saf_l2', dict(SAF_LEVEL=2)),
    ('saf_l2_tt', dict(SAF_LEVEL=2, TT_EN=1)),
    ('saf_l2_nodma', dict(SAF_LEVEL=2, DMA_EN=0)),
    ('saf_l2_dup', dict(SAF_LEVEL=2, SAF_DUP_EN=1)),
    ('saf_l2_auto_all', dict(SAF_LEVEL=2, SAF_AUTO_MASK=0x2DFF)),
    ('saf_trg_tt', dict(SAF_TRG_EN=1, TT_EN=1)),
]
ILLEGAL = [
    ('niso_without_fd', dict(FD_EN=0, TDC_EN=0, NISO_EN=1)),
    ('tdc_ne_fd', dict(TDC_EN=0)),
    ('ts_ext_without_ts', dict(TS_EN=0, TS_EXT_EN=1)),
    ('tt_l2_without_tt', dict(TT_L2_EN=1)),
    ('tt_extsync_without_l2', dict(TT_EN=1, TT_EXTSYNC_EN=1)),
    ('ts_w_24', dict(TS_W=24)),
    ('pn_num_0', dict(PN_NUM=0)),
    ('pn_num_9', dict(PN_NUM=9)),
    ('trig_num_0_tt', dict(TT_EN=1, TRIG_NUM=0)),
    ('trig_num_65_tt', dict(TT_EN=1, TRIG_NUM=65)),
    ('mram_aw_7', dict(MRAM_AW=7)),
    ('mram_aw_15', dict(MRAM_AW=15)),
    ('txbuf_max_0', dict(TXBUF_MAX=0)),
    ('txbuf_max_33', dict(TXBUF_MAX=33)),
    ('rxbuf_max_65', dict(RXBUF_MAX=65)),
    ('rxf_max_1', dict(RXF_MAX=1)),
    ('rxf_max_65', dict(RXF_MAX=65)),
    ('dma_hs_2', dict(DMA_HS=2)),
    ('data_max_40', dict(DATA_MAX=40)),
    ('data_max_12_without_fd', dict(FD_EN=0, NISO_EN=0, TDC_EN=0, DATA_MAX=12)),
    ('txe_max_0', dict(TXE_MAX=0)),
    ('txe_max_33', dict(TXE_MAX=33)),
    ('saf_level_3', dict(SAF_LEVEL=3)),
    ('txh_pipe_3', dict(TXH_PIPE_STAGES=3)),
    ('rxhold_depth_3', dict(RXHOLD_DEPTH=3)),
    ('rxhold_depth_1', dict(RXHOLD_DEPTH=1)),
    ('rxfifo_num_3', dict(RXFIFO_NUM=3)),
    ('saf_trg_without_tt', dict(SAF_TRG_EN=1)),
    ('saf_dma_without_dma', dict(SAF_DMA_EN=1, DMA_EN=0)),
    ('saf_auto_mask_16384', dict(SAF_AUTO_MASK=16384)),
    ('saf_auto_mask_unbuilt', dict(SAF_AUTO_MASK=1)),
    ('fd_en_2', dict(FD_EN=2)),
    ('saf_ram_en_2', dict(SAF_RAM_EN=2)),
]


def elaborate(params):
    cmd = [V, '--lint-only', '--timing', '-Wno-lint', '-Wno-style', '--top-module', 'm_canfd_top', '-f', 'filelist.f']
    cmd += ['-GPARA_CANFD_%s=%d' % (k, v) for k, v in params.items()]
    r = subprocess.run(cmd, cwd=RTL, capture_output=True, text=True)
    return r.returncode, r.stdout + r.stderr


def judge(kind, name, params):
    rc, out = elaborate(params)
    has_err = rc != 0 or '%Error' in out
    if kind == 'legal':
        ok = not has_err
        first = next((l for l in out.splitlines() if l.startswith('%Error') or 'USERERROR' in l), '')
        return ok, '%-10s %-26s %s %s' % ('LEGAL-OK' if ok else 'LEGAL-FAIL', name, params, first[:160])
    ok = has_err and 'REQ-PARAM-002' in out
    return ok, '%-10s %-26s %s%s' % ('REJECTED' if ok else 'ACCEPTED', name, params,
                                     '' if ok else '  (exit %d) <- illegal value elaborates' % rc)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--jobs', type=int, default=2)
    ap.add_argument('--only', choices=('legal', 'illegal'))
    a = ap.parse_args()
    cases = []
    if a.only != 'illegal':
        cases += [('legal', n, p) for n, p in LEGAL]
    if a.only != 'legal':
        cases += [('illegal', n, p) for n, p in ILLEGAL]
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1, min(a.jobs, 2))) as ex:
        res = list(ex.map(lambda c: (c[0],) + judge(*c), cases))
    for _, _, line in res:
        print(line)
    nl = sum(1 for k, _, _ in res if k == 'legal')
    nlok = sum(1 for k, ok, _ in res if k == 'legal' and ok)
    ni = sum(1 for k, _, _ in res if k == 'illegal')
    niok = sum(1 for k, ok, _ in res if k == 'illegal' and ok)
    print('SWEEP RESULT: %d legal ok of %d, %d illegal rejected of %d' % (nlok, nl, niok, ni))
    return 0 if (nlok == nl and niok == ni) else 1


if __name__ == '__main__':
    sys.exit(main())

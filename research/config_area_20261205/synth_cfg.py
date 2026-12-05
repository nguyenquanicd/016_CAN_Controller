#!/usr/bin/env python3
"""Generic synthesis (Yosys + slang, synth -flatten, no library) of m_canfd_top for one named configuration.
Usage: python synth_cfg.py NAME   (configurations in CFGS below); writes NAME.stat and NAME.log next to this file.
Numbers are generic gates: order of magnitude and differences only, not implementation area."""
import os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__))
IP = os.path.normpath(os.path.join(HERE, '..', '..'))
RTL = os.path.join(IP, 'rtl')
CDIR = os.path.normpath(os.path.join(IP, '..', '000_Common', 'rtl_cells'))
YOSYS = os.environ.get('YOSYS', r'C:/Tools/oss-cad-suite/bin/yosys.exe')
MIN = dict(FD_EN=0, NISO_EN=0, RTR_EN=0, TDC_EN=0, TXEVT_EN=0, TRTX_EN=0, TS_EN=0, TOUT_EN=0, DMA_EN=0, PN_EN=0, RED_EN=0,
           IRQ_INJ_EN=0, RXFIFO_NUM=1, RXBUF_MAX=0, TXBUF_MAX=4, MRAM_AW=10, RXHOLD_DEPTH=2, DATA_MAX=8)
FDLITE = dict(NISO_EN=0, RTR_EN=0, TRTX_EN=0, TS_W=16, DMA_EN=0, PN_EN=0, RED_EN=0, IRQ_INJ_EN=0, RXFIFO_NUM=1, RXBUF_MAX=0,
              TXBUF_MAX=8, TXE_MAX=8, RXF_MAX=16, MRAM_AW=12, TX_PREFETCH=0)
CFGS = {
    'full': {},
    'full_pipe1': dict(TXH_PIPE_STAGES=1),
    'full_pipe2': dict(TXH_PIPE_STAGES=2),
    'min': MIN,
    'fdlite': FDLITE,
    'fdlite_d16': dict(FDLITE, DATA_MAX=16),
    'tt': dict(TT_EN=1, TT_L2_EN=1, TRIG_NUM=32),
    'saf1': dict(SAF_LEVEL=1),
    'saf2': dict(SAF_LEVEL=2),
    'saf2_noe2e': dict(SAF_RAM_EN=1, SAF_WDT_EN=1, SAF_REG_EN=1, SAF_LOCK_EN=1, SAF_INJ_EN=1, SAF_CLK_EN=1, SAF_CNT_EN=1, SAF_FSM_EN=1,
                       SAF_TXC_EN=1, SAF_DMA_EN=1, SAF_SAN_EN=1),
    'saf2_dcls_held': dict(SAF_LEVEL=2, SAF_DUP_EN=1, SAF_DUP_HELD_EN=1),
    'saf2_dcls': dict(SAF_LEVEL=2, SAF_DUP_EN=1),
    'dcls_held': dict(SAF_DUP_EN=1, SAF_DUP_HELD_EN=1),
}
def main():
    name = sys.argv[1]
    g = ' '.join('-G PARA_CANFD_%s=%d' % kv for kv in CFGS[name].items())
    cells = ' '.join(os.path.join(CDIR, f).replace(chr(92), "/") for f in sorted(os.listdir(CDIR)) if f.endswith('.sv'))
    stat = os.path.join(HERE, name + '.stat').replace(chr(92), "/")
    script = ('read_slang -D VLSIT_SYNTHESIS %s -f filelist.f --top m_canfd_top %s; hierarchy -top m_canfd_top; '
              'synth -top m_canfd_top -flatten; tee -o %s stat; tee -q -o %s ltp -noff' % (cells, g, stat, stat.replace('.stat', '_ltp_flat.txt')))
    e = dict(os.environ); e['PATH'] = os.pathsep.join([r'C:\Tools\oss-cad-suite\bin', r'C:\Tools\oss-cad-suite\lib', e.get('PATH', '')])
    t0 = time.time()
    r = subprocess.run([YOSYS, '-m', 'slang', '-q', '-p', script], cwd=RTL, env=e, capture_output=True, text=True)
    open(os.path.join(HERE, name + '.log'), 'w').write('params: %s\nexit %d, %.0f s\n%s%s' % (g or 'defaults', r.returncode, time.time() - t0, r.stdout[-4000:], r.stderr[-4000:]))
    print(name, 'exit', r.returncode, '%.0f s' % (time.time() - t0))
main()

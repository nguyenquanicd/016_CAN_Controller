#!/usr/bin/env python3
"""Write tools/top_conn_misc2.txt (DEC-112): connections built from the generated register block.

1. u_wprot gets the current value of six mixed words: every CSR output in its bit position, 1'b0 where the bit is
   reserved or only an input of the register.
2. u_safe (BUS domain): run enables, reactions, injection field and sticky status in the order of the safety flags.
3. u_dma and u_ts: enables, burst flags and timeout configuration from the CSR; the DMA acknowledges are top pins.
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cdc_bundle_table as t  # noqa: E402

csr = open(os.path.join(HERE, '..', 'rtl', 'csr', 'm_vlsit_csr_canfd.sv'), encoding='utf-8').read()
outputs = set(re.findall(r'output\s+logic\s*(?:\[[^\]]*\])?\s*(o_\w+)', csr))


def word(reg):
    """Return the 32-bit concatenation text of the register value, MSB first."""
    bits = {}
    for m in re.finditer(r'w_%s_value\[(\d+)(?::(\d+))?\]\s*=\s*reg_(\w+);' % reg, csr):
        hi = int(m.group(1))
        lo = int(m.group(2)) if m.group(2) else hi
        port = 'o_' + m.group(3)
        bits[(hi, lo)] = port
    parts = []
    pos = 31
    for (hi, lo) in sorted(bits, reverse=True):
        if hi < pos:
            parts.append("%d'd0" % (pos - hi))
        parts.append('u_csr.%s' % bits[(hi, lo)] if bits[(hi, lo)] in outputs else "%d'd0" % (hi - lo + 1))
        pos = lo - 1
    if pos >= 0:
        parts.append("%d'd0" % (pos + 1))
    return '{%s}' % ', '.join(parts)


L = ['# Connections built from the register block. Written by make_misc_overrides.py.']
for port, reg in [('i_cfg_word_ctrl_current', 'cfd_ctrl'), ('i_cfg_word_wake_current', 'cfd_wake'),
                  ('i_cfg_word_tt_wd_current', 'cfd_tt_wd'), ('i_cfg_word_ttclk_current', 'cfd_tt_clk'),
                  ('i_cfg_word_tt_gap_current', 'cfd_tt_gap'), ('i_cfg_word_saf_ctrl_current', 'cfd_saf_ctrl')]:
    L.append('u_wprot.%s = EXPR:%s' % (port, word(reg)))

run = ['o_cfd_mram_wdt_wdt_en' if n == 'wdt_en' else 'o_cfd_saf_ctrl_' + n for n in t.SAF_RUN]
L.append('u_safe.i_saf_run_en_bus = EXPR:{%s}' % ', '.join('u_csr.%s' % p for p in reversed(run)))
L.append('u_safe.i_saf_auto_off_bus = u_csr.o_cfd_saf_ctrl_auto_off')
L.append('u_safe.i_saf_unlock_key = u_csr.o_cfd_saf_ctrl_unlock_key')
L.append('u_safe.i_saf_reaction_bus = EXPR:{%s}' % ', '.join('u_csr.o_cfd_saf_rct_r_' + f for f in reversed(t.SAF_FLAGS)))
L.append('u_safe.i_saf_inj_field = EXPR:{%s}' % ', '.join('u_csr.o_cfd_saf_inj_inj_' + f for f in reversed(t.SAF_FLAGS)))
L.append('u_safe.i_saf_inj_pin = EXPR:i_saf_inj')
L.append('u_safe.i_saf_sts_bus = EXPR:{%s}' % ', '.join('u_csr.o_cfd_saf_sts_' + f for f in reversed(t.SAF_FLAGS)))

L.append('u_dma.i_enable = EXPR:{u_csr.o_cfd_dma_cfg_txe_dma, u_csr.o_cfd_dma_cfg_tx_dma, '
         'u_csr.o_cfd_dma_cfg_rx1_dma, u_csr.o_cfd_dma_cfg_rx0_dma}')
L.append("u_dma.i_burst = EXPR:{u_csr.o_cfd_dma_cfg_txe_burst, 1'b0, u_csr.o_cfd_dma_cfg_rx1_burst, "
         "u_csr.o_cfd_dma_cfg_rx0_burst}")
L.append('u_dma.i_ack = EXPR:{i_dma_ack_txe, i_dma_ack_tx, i_dma_ack_rx1, i_dma_ack_rx0}')
L.append('u_ts.i_tout_on = u_csr.o_cfd_tout_cfg_tout_on')
L.append('u_ts.i_tout_sel = u_csr.o_cfd_tout_cfg_tout_sel')
L.append('u_ts.i_tout_period = u_csr.o_cfd_tout_cfg_tout_per')
L.append('u_ts.i_ts_enable = EXPR:PARA_CANFD_TS_EN[0]')
open(os.path.join(HERE, 'top_conn_misc2.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(L) + '\n')
print(len(L), 'lines')

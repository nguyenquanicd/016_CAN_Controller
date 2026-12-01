#!/usr/bin/env python3
"""Write tools/top_conn_irq.txt: the interrupt connections of m_canfd_top (decision DEC-109).

Rule (designer 2026-11-11): bit i of an interrupt vector of m_canfd_irq is bit i of the CSR register, in the bit
order of the generated register block. The bit of each CSR field is read from the generated file, so the table is
never typed by hand. Usage: python make_irq_overrides.py [OUT]
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CSR = os.path.join(HERE, '..', 'rtl', 'csr', 'm_vlsit_csr_canfd.sv')

# register of the CSR -> (vector input of u_irq, hardware data output, hardware write-enable output, status input)
GROUPS = [
    # (value wire, field prefix, u_irq vector input or None, width)
    ('cfd_irq_raw', 'o_cfd_irq_raw_', 'i_irq_raw', 32),
    ('cfd_irq_en', 'o_cfd_irq_en_', 'i_irq_en', 32),
    ('cfd_irq_inj', 'o_cfd_irq_inj_', 'i_irq_inj', 32),
    ('cfd_irq_line', 'o_cfd_irq_line_', 'i_irq_line_sel', 32),
    ('cfd_ttirq_raw', 'o_cfd_ttirq_raw_', 'i_tt_irq_raw', 16),
    ('cfd_ttirq_en', 'o_cfd_ttirq_en_', 'i_tt_irq_en', 16),
    ('cfd_ttirq_inj', 'o_cfd_ttirq_inj_', 'i_tt_irq_inj', 16),
]


def fields(text, reg, src_prefix):
    """Return {bit: field name} of the register value wire."""
    out = {}
    for m in re.finditer(r'w_%s_value\[(\d+)\]\s*=\s*(?:reg|i)_%s_(\w+);' % (reg, reg), text):
        out[int(m.group(1))] = m.group(2)
    return out


def main():
    text = open(CSR, encoding='utf-8').read()
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'top_conn_irq.txt')
    lines = ['# Interrupt family (DEC-109): bit i of a u_irq vector = bit i of the CSR register (generated bit order).',
             '# Written by make_irq_overrides.py from rtl/csr/m_vlsit_csr_canfd.sv.']
    for reg, pref, vec, width in GROUPS:
        f = fields(text, reg, pref)
        assert sorted(f) == list(range(width)), (reg, sorted(f))
        cat = ', '.join('u_csr.%s%s' % (pref, f[b]) for b in reversed(range(width)))
        lines.append('u_irq.%s = EXPR:{%s}' % (vec, cat))
    # the hardware raw-bit write-back and the status of the main, TT and TDC registers
    for reg, hwreg, sts, hwd, hwe, stsp, width in [
        ('cfd_irq_raw', 'cfd_irq_raw', 'cfd_irq_sts', 'o_irq_raw_hw_data', 'o_irq_raw_hw_we', 'o_irq_sts', 32),
        ('cfd_ttirq_raw', 'cfd_ttirq_raw', 'cfd_ttirq_sts', 'o_tt_irq_raw_hw_data', 'o_tt_irq_raw_hw_we', 'o_tt_irq_sts', 16)]:
        f = fields(text, reg, '')
        s = fields(text, sts, '')
        assert sorted(s) == list(range(width)) and sorted(f) == list(range(width))
        for b in range(width):
            lines.append('u_csr.i_hw_wdata_%s_%s = u_irq.%s[%d]' % (hwreg, f[b], hwd, b))
            lines.append('u_csr.i_hw_we_%s_%s = u_irq.%s[%d]' % (hwreg, f[b], hwe, b))
            lines.append('u_csr.i_%s_%s = u_irq.%s[%d]' % (sts, s[b], stsp, b))
    lines += ['# TDC time-out interrupt: one bit in each of the registers cfd_tirq_*',
              'u_irq.i_tdc_irq_raw = u_csr.o_cfd_tirq_raw_tdc_to',
              'u_irq.i_tdc_irq_en = u_csr.o_cfd_tirq_en_tdc_to',
              'u_irq.i_tdc_irq_line = u_csr.o_cfd_tirq_en_tdc_to_line',
              'u_irq.i_tdc_irq_inj = u_csr.o_cfd_tirq_inj_tdc_to',
              'u_csr.i_hw_wdata_cfd_tirq_raw_tdc_to = u_irq.o_tdc_irq_raw_hw_data',
              'u_csr.i_hw_we_cfd_tirq_raw_tdc_to = u_irq.o_tdc_irq_raw_hw_we',
              'u_csr.i_cfd_tirq_sts_tdc_to = u_irq.o_tdc_irq_sts',
              'u_irq.i_irq_line0_en = u_csr.o_cfd_irq_gen_line0_en',
              'u_irq.i_irq_line1_en = u_csr.o_cfd_irq_gen_line1_en']
    open(out, 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')
    print('%d lines written to %s' % (len(lines), out))


if __name__ == '__main__':
    main()

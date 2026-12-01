#!/usr/bin/env python3
"""Write tools/top_conn_hw.txt: hardware-load pairs and statuses wired by name (DEC-112, proposal section 4)."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
L = ['# Hardware load pairs and statuses of the BUS-domain modules. Written by make_hw_overrides.py.']
for f, p in [('txb_req_req', 'req'), ('txb_cancel_creq', 'cancel'), ('txb_trtx_conf', 'confirm'),
             ('txb_done_done', 'done'), ('txb_cdone_cdn', 'cdone'), ('txb_fail_fail', 'fail'),
             ('txe_ack_ack_go', 'txe_ack')]:
    L.append('u_csr.i_hw_we_cfd_%s = u_txh.o_%s_hw_we' % (f, p))
    L.append('u_csr.i_hw_wdata_cfd_%s = u_txh.o_%s_hw_wdata' % (f, p))
for n in (0, 1):
    L.append('u_csr.i_hw_we_cfd_rxf%d_ack_ack_go = u_rxh.o_cfd_rxf%d_ack_clear' % (n, n))
    L.append("u_csr.i_hw_wdata_cfd_rxf%d_ack_ack_go = EXPR:1'b0" % n)
    # rxb_nd: the CSR load is one hw_we for the whole 32-bit field; the set mask of u_rxh needs a merge with the current value
L.append('u_csr.i_hw_we_cfd_hpm_sts_hp_vld = u_rxh.o_cfd_hpm_sts_hp_vld_set')
L.append("u_csr.i_hw_wdata_cfd_hpm_sts_hp_vld = EXPR:1'b1")
L.append('u_csr.i_cfd_ts_cnt_ts_val = u_ts.o_ts_count')
L.append('u_csr.i_cfd_tout_cnt_tout_val = u_ts.o_tout_count')
for k, ch in enumerate(('rx0', 'rx1', 'tx', 'txe')):
    if ch != 'tx':
        L.append('u_csr.i_cfd_dma_sts_%s_fl = EXPR:u_dma.o_flush[%d]' % (ch, k))
    L.append('u_csr.i_cfd_dma_sts_%s_req = EXPR:u_dma.o_req_status[%d]' % (ch, k))
for f in ('ttb_miss', 'ttr_miss0', 'ttr_miss1'):
    L.append('u_csr.i_hw_we_cfd_%s_miss = u_tt_miss.o_cfd_%s_we' % (f, f))
    L.append('u_csr.i_hw_wdata_cfd_%s_miss = u_tt_miss.o_cfd_%s_wdata' % (f, f))
L += ['u_rst.i_srst_req_bus = u_csr.o_cfd_srst_soft_rst', 'u_rst.i_tx_hsk_idle_bus = u_txh.o_idle_bus',
      'u_csr.i_cfd_srst_srst_busy = u_rst.o_soft_rst_busy_bus',
      'u_csr.i_hw_we_cfd_srst_soft_rst = u_rst.o_soft_rst_done_bus', "u_csr.i_hw_wdata_cfd_srst_soft_rst = EXPR:1'b0"]
for u in ('u_rxh', 'u_txh', 'u_irq'):
    L.append('%s.i_srst_req_bus = u_rst.o_soft_rst_pulse_bus' % u)
flags = ['ram_cor', 'ram_unc', 'ram_wdt', 'reg_par', 'clk_err', 'cnt_cmp', 'st_cmp', 'e2e_err', 'lk_viol', 'txc_par',
         'trg_par', 'dma_wdt', 'dup_cmp', 'san_err']
for k, f in enumerate(flags):
    L.append('u_csr.i_hw_we_cfd_saf_sts_%s = EXPR:u_safe.o_fault_set_bus[%d]' % (f, k))
    L.append("u_csr.i_hw_wdata_cfd_saf_sts_%s = EXPR:1'b1" % f)
open(os.path.join(HERE, 'top_conn_hw.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(L) + '\n')
print(len(L), 'lines')

# RTL rule check

Files: m_vlsit_csr_canfd.sv, m_vlsit_csr_sync.sv, m_canfd_apbchk.sv, m_canfd_bsp.sv, m_canfd_btl.sv, m_canfd_cdc.sv, m_canfd_cfgfix.sv, m_canfd_clkmon.sv, m_canfd_crc.sv, m_canfd_dcls.sv, m_canfd_dcls_dly.sv, m_canfd_dma.sv, m_canfd_e2e_sig.sv, m_canfd_eml.sv, m_canfd_faddr.sv, m_canfd_flt.sv, m_canfd_irq.sv, m_canfd_mram.sv, m_canfd_pn.sv, m_canfd_pwr.sv, m_canfd_regpar.sv, m_canfd_regpar_map.svh, m_canfd_rst.sv, m_canfd_rxh.sv, m_canfd_safe.sv, m_canfd_stuf.sv, m_canfd_sync_bit.sv, m_canfd_sync_hsk.sv, m_canfd_tdc.sv, m_canfd_top.sv, m_canfd_ts.sv, m_canfd_tt.sv, m_canfd_tt_miss.sv, m_canfd_txh.sv, m_canfd_txpause.sv, m_canfd_wake.sv, m_canfd_wprot.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| ERROR | ARI-05 | m_canfd_bsp.sv:705 | remainder operator in synthesizable RTL; use a bounded equivalent implementation |
| ERROR | ARI-05 | m_canfd_pn.sv:125 | remainder operator in synthesizable RTL; use a bounded equivalent implementation |
| ERROR | CMT-05 | m_canfd_apbchk.sv:7 | line with a comment is 114 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_bsp.sv:22 | line with a comment is 133 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_btl.sv:10 | line with a comment is 135 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_cdc.sv:66 | line with a comment is 125 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_clkmon.sv:7 | line with a comment is 130 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_dcls.sv:7 | line with a comment is 131 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_dcls_dly.sv:7 | line with a comment is 122 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_dma.sv:18 | line with a comment is 105 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_e2e_sig.sv:7 | line with a comment is 124 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_mram.sv:183 | line with a comment is 133 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_regpar.sv:7 | line with a comment is 127 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_rxh.sv:426 | line with a comment is 129 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_top.sv:192 | line with a comment is 140 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_tt.sv:30 | line with a comment is 124 characters; the limit is 100 |
| ERROR | CMT-05 | m_canfd_txh.sv:41 | line with a comment is 120 characters; the limit is 100 |
| ERROR | COM-07 | m_canfd_e2e_sig.sv:28 | 'g_i' is assigned only inside if / case of an always_comb: assign a default at the top of the process or a latch is inferred (COM-07, COM-02, P7) |
| ERROR | COM-07 | m_canfd_e2e_sig.sv:28 | 'v_fb' is assigned only inside if / case of an always_comb: assign a default at the top of the process or a latch is inferred (COM-07, COM-02, P7) |
| ERROR | COM-11 | m_canfd_btl.sv:373 | selection nesting depth 6: keep case / if nesting at four levels or less and restructure with a case, a helper function or a submodule (COM-11, P33) |
| ERROR | COM-11 | m_canfd_pn.sv:254 | selection nesting depth 6: keep case / if nesting at four levels or less and restructure with a case, a helper function or a submodule (COM-11, P33) |
| ERROR | COM-11 | m_canfd_rxh.sv:961 | selection nesting depth 6: keep case / if nesting at four levels or less and restructure with a case, a helper function or a submodule (COM-11, P33) |
| ERROR | COM-11 | m_canfd_tt.sv:811 | selection nesting depth 5: keep case / if nesting at four levels or less and restructure with a case, a helper function or a submodule (COM-11, P33) |
| ERROR | COM-11 | m_canfd_txh.sv:1436 | selection nesting depth 6: keep case / if nesting at four levels or less and restructure with a case, a helper function or a submodule (COM-11, P33) |
| ERROR | COM-13 | m_canfd_bsp.sv:520 | `w_tx_dlc_cfg` is assigned by two independent statements of one always_comb (first at line 516): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:520 | `w_tx_len_raw` is assigned by two independent statements of one always_comb (first at line 516): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:525 | `w_tx_dlc_cfg` is assigned by two independent statements of one always_comb (first at line 520): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:668 | `w_rx_protected` is assigned by two independent statements of one always_comb (first at line 636): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:740 | `w_tx_logic_bit` is assigned by two independent statements of one always_comb (first at line 676): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1237 | `w_fsm_bsp_nxt_state` is assigned by two independent statements of one always_comb (first at line 1003): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1241 | `w_fsm_bsp_nxt_state` is assigned by two independent statements of one always_comb (first at line 1237): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1247 | `w_fsm_bsp_nxt_state` is assigned by two independent statements of one always_comb (first at line 1241): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1372 | `reg_tx_trigger_started` is assigned by two independent statements of one always_ff (first at line 1366): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1372 | `reg_tx_trigger_valid` is assigned by two independent statements of one always_ff (first at line 1366): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1372 | `reg_tx_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1366): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1394 | `reg_tx_trigger_started` is assigned by two independent statements of one always_ff (first at line 1372): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1394 | `reg_tx_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1372): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_data_len` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_rx_crc_shift` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_tx_role` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_frame_brs` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_crc_del2_seen` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_crc_bad` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_frame_niso` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_rx_sbc` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_frame_fd` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_ack_seen` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_err_seen` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_ack_dom_seen` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_rx_store_en` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1414 | `reg_frame_good` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_frame_niso` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_data_len` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_tx_trigger_started` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_frame_fd` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_frame_brs` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_tx_role` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_rx_store_en` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_tx_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1441 | `reg_tx_fail_pending` is assigned by two independent statements of one always_ff (first at line 1394): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_frame_niso` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_data_len` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_xtd` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_sbc` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_crc_shift` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_id` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_frame_fd` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_res` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_frame_brs` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_dlc` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_payload` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_esi` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1453 | `reg_rx_rtr` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1484 | `reg_crc_bad` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1484 | `reg_frame_good` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1488 | `reg_frame_good` is assigned by two independent statements of one always_ff (first at line 1484): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1492 | `reg_err_seen` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1494 | `reg_ack_seen` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1497 | `reg_ack_dom_seen` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1499 | `reg_crc_del2_seen` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1502 | `reg_rx_store_en` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1502 | `reg_tx_role` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1502 | `reg_tx_buf_valid` is assigned by two independent statements of one always_ff (first at line 1372): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1508 | `reg_tx_fail_pending` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1510 | `reg_tx_fail_pending` is assigned by two independent statements of one always_ff (first at line 1508): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1510 | `reg_tx_buf_valid` is assigned by two independent statements of one always_ff (first at line 1502): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1510 | `reg_tx_role` is assigned by two independent statements of one always_ff (first at line 1502): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1518 | `reg_err_passive` is assigned by two independent statements of one always_ff (first at line 1516): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1518 | `reg_tx_fail_pending` is assigned by two independent statements of one always_ff (first at line 1510): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1518 | `reg_tx_buf_valid` is assigned by two independent statements of one always_ff (first at line 1510): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1518 | `reg_frame_good` is assigned by two independent statements of one always_ff (first at line 1488): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1526 | `reg_tx_buf_valid` is assigned by two independent statements of one always_ff (first at line 1518): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1529 | `reg_tx_role` is assigned by two independent statements of one always_ff (first at line 1510): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1529 | `reg_tx_buf_valid` is assigned by two independent statements of one always_ff (first at line 1526): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1533 | `reg_tx_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1441): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1537 | `reg_rx_id` is assigned by two independent statements of one always_ff (first at line 1453): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1537 | `reg_rx_dlc` is assigned by two independent statements of one always_ff (first at line 1453): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1537 | `reg_rx_payload` is assigned by two independent statements of one always_ff (first at line 1453): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1537 | `reg_rx_timestamp` is assigned by two independent statements of one always_ff (first at line 1414): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1555 | `reg_ovl_req_count` is assigned by two independent statements of one always_ff (first at line 1551): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1682 | `reg_err_del_first_seen` is assigned by two independent statements of one always_ff (first at line 1574): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1682 | `reg_err_del_count` is assigned by two independent statements of one always_ff (first at line 1574): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1772 | `reg_idle_count` is assigned by two independent statements of one always_ff (first at line 1749): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1775 | `reg_idle_count` is assigned by two independent statements of one always_ff (first at line 1772): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1779 | `reg_idle_count` is assigned by two independent statements of one always_ff (first at line 1775): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1782 | `reg_idle_count` is assigned by two independent statements of one always_ff (first at line 1779): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1788 | `reg_dom_event_sent` is assigned by two independent statements of one always_ff (first at line 1749): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1790 | `reg_dom_count` is assigned by two independent statements of one always_ff (first at line 1749): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1790 | `reg_dom_event_sent` is assigned by two independent statements of one always_ff (first at line 1788): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_trigger_started` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_err` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_cancel` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_arb_lost` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_success` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_valid` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_trigger_buf` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1876 | `reg_tx_result_trigger_valid` is assigned by two independent statements of one always_ff (first at line 1845): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_trigger_started` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_err` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_cancel` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_arb_lost` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_success` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_valid` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_timestamp` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_trigger_buf` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1888 | `reg_tx_result_trigger_valid` is assigned by two independent statements of one always_ff (first at line 1876): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1934 | `reg_tx_passive_ack_pending` is assigned by two independent statements of one always_ff (first at line 1926): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1934 | `reg_evt_tx_err_count` is assigned by two independent statements of one always_ff (first at line 1926): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1934 | `reg_tx_passive_ack_dom_seen` is assigned by two independent statements of one always_ff (first at line 1926): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1956 | `reg_evt_rx_err` is assigned by two independent statements of one always_ff (first at line 1914): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_trigger_started` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_err` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_cancel` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_arb_lost` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_success` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_valid` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_timestamp` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_trigger_buf` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1963 | `reg_tx_result_trigger_valid` is assigned by two independent statements of one always_ff (first at line 1888): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1984 | `reg_evt_rx_success` is assigned by two independent statements of one always_ff (first at line 1980): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1984 | `reg_rx_frame_valid_can` is assigned by two independent statements of one always_ff (first at line 1980): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_trigger_started` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_err` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_cancel` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_arb_lost` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_success` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_valid` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_timestamp` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_trigger_buf` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_trigger_expired` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_bsp.sv:1989 | `reg_tx_result_trigger_valid` is assigned by two independent statements of one always_ff (first at line 1963): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_btl.sv:183 | `w_scalar_fix` is assigned by two independent statements of one always_comb (first at line 174): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_btl.sv:190 | `w_scalar_fix` is assigned by two independent statements of one always_comb (first at line 183): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_btl.sv:198 | `w_scalar_fix` is assigned by two independent statements of one always_comb (first at line 190): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_btl.sv:206 | `w_scalar_fix` is assigned by two independent statements of one always_comb (first at line 198): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:101 | `w_rec_nxt` is assigned by two independent statements of one always_comb (first at line 99): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:114 | `w_tec_nxt` is assigned by two independent statements of one always_comb (first at line 108): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:120 | `w_rec_nxt` is assigned by two independent statements of one always_comb (first at line 101): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:126 | `w_tec_nxt` is assigned by two independent statements of one always_comb (first at line 114): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:132 | `w_rec_nxt` is assigned by two independent statements of one always_comb (first at line 120): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:139 | `w_tec_nxt` is assigned by two independent statements of one always_comb (first at line 126): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:141 | `w_rec_nxt` is assigned by two independent statements of one always_comb (first at line 132): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:255 | `w_rec_nxt_m` is assigned by two independent statements of one always_comb (first at line 253): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:268 | `w_tec_nxt_m` is assigned by two independent statements of one always_comb (first at line 262): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:274 | `w_rec_nxt_m` is assigned by two independent statements of one always_comb (first at line 255): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:280 | `w_tec_nxt_m` is assigned by two independent statements of one always_comb (first at line 268): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:286 | `w_rec_nxt_m` is assigned by two independent statements of one always_comb (first at line 274): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:293 | `w_tec_nxt_m` is assigned by two independent statements of one always_comb (first at line 280): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_eml.sv:295 | `w_rec_nxt_m` is assigned by two independent statements of one always_comb (first at line 286): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_pwr.sv:222 | `reg_wake_req` is assigned by two independent statements of one always_ff (first at line 218): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_pwr.sv:226 | `reg_wake_req` is assigned by two independent statements of one always_ff (first at line 222): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_pwr.sv:230 | `reg_wake_req` is assigned by two independent statements of one always_ff (first at line 226): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_pwr.sv:230 | `reg_sleep_blocked` is assigned by two independent statements of one always_ff (first at line 216): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_pwr.sv:230 | `reg_wake_src_trcv` is assigned by two independent statements of one always_ff (first at line 222): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_pwr.sv:230 | `reg_wake_src_bus` is assigned by two independent statements of one always_ff (first at line 218): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_pwr.sv:230 | `reg_wake_src_wuf` is assigned by two independent statements of one always_ff (first at line 226): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_rxh.sv:382 | `w_frame_payload_bytes` is assigned by two independent statements of one always_comb (first at line 380): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_rxh.sv:384 | `w_frame_payload_bytes` is assigned by two independent statements of one always_comb (first at line 382): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_rxh.sv:597 | `reg_elapsed` is assigned by two independent statements of one always_ff (first at line 594): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_ts.sv:99 | `w_ts_selected` is assigned by two independent statements of one always_comb (first at line 92): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_ts.sv:127 | `reg_ts_count` is assigned by two independent statements of one always_ff (first at line 121): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_tt.sv:661 | `reg_tx_window_seq` is assigned by two independent statements of one always_ff (first at line 653): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_tt.sv:661 | `reg_irq_event` is assigned by two independent statements of one always_ff (first at line 658): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:673 | `w_req_scan_valid` is assigned by two independent statements of one always_comb (first at line 657): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:760 | `w_selected_valid` is assigned by two independent statements of one always_comb (first at line 748): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_tt_trigger_pending` is assigned by two independent statements of one always_ff (first at line 1045): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_event_word2` is assigned by two independent statements of one always_ff (first at line 1037): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_cancel_clear_pending` is assigned by two independent statements of one always_ff (first at line 1060): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_confirmed` is assigned by two independent statements of one always_ff (first at line 1060): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_cache_valid` is assigned by two independent statements of one always_ff (first at line 1060): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_txe_gidx` is assigned by two independent statements of one always_ff (first at line 1080): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_txe_fill` is assigned by two independent statements of one always_ff (first at line 1086): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_confirm_clear_pending` is assigned by two independent statements of one always_ff (first at line 1060): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_fifo_pidx` is assigned by two independent statements of one always_ff (first at line 1092): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_req_clear_pending` is assigned by two independent statements of one always_ff (first at line 1060): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_event_word1` is assigned by two independent statements of one always_ff (first at line 1037): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_srst_pend` is assigned by two independent statements of one always_ff (first at line 1031): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_ttb_miss_set` is assigned by two independent statements of one always_ff (first at line 1045): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_event_word0` is assigned by two independent statements of one always_ff (first at line 1037): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_retry_count` is assigned by two independent statements of one always_ff (first at line 1060): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | COM-13 | m_canfd_txh.sv:1095 | `reg_event_base` is assigned by two independent statements of one always_ff (first at line 1037): merge them into one if / else-if chain or one case / casez with the priority written explicitly (COM-13, P37) |
| ERROR | FIL-01 | m_canfd_regpar_map.svh:1 | header field 'Project:' is missing or empty |
| ERROR | FIL-01 | m_canfd_regpar_map.svh:1 | header field 'Author:' is missing or empty |
| ERROR | FIL-01 | m_canfd_regpar_map.svh:1 | header field 'AI Flow:' is missing or empty |
| ERROR | FIL-01 | m_canfd_regpar_map.svh:1 | header field 'AI Flow Page:' is missing or empty |
| ERROR | FIL-01 | m_canfd_regpar_map.svh:1 | header field 'Date:' is missing or empty |
| ERROR | FIL-01 | m_canfd_regpar_map.svh:1 | header field 'Description:' is missing or empty |
| ERROR | FIL-05 | m_canfd_dcls.sv:48 | port 'i_clk_can' is not aligned: keyword, type, width and name start in the same columns for every port, each column as narrow as its longest entry (FIL-05) |
| ERROR | FIL-05 | m_canfd_dcls_dly.sv:23 | port 'i_clk_can' is not aligned: keyword, type, width and name start in the same columns for every port, each column as narrow as its longest entry (FIL-05) |
| ERROR | FIL-06 | m_canfd_apbchk.sv:15 | the port list starts without a group comment line; declare the ports in functional groups, each with a comment (FIL-06) |
| ERROR | FIL-06 | m_canfd_apbchk.sv:34 | a group of ports starts without a comment line (FIL-06) |
| ERROR | FIL-06 | m_canfd_clkmon.sv:24 | separate the port groups with one blank line (FIL-06) |
| ERROR | FIL-06 | m_canfd_dcls.sv:48 | the port list starts without a group comment line; declare the ports in functional groups, each with a comment (FIL-06) |
| ERROR | FIL-06 | m_canfd_dcls.sv:50 | separate the port groups with one blank line (FIL-06) |
| ERROR | FIL-06 | m_canfd_dcls_dly.sv:23 | the port list starts without a group comment line; declare the ports in functional groups, each with a comment (FIL-06) |
| ERROR | FIL-06 | m_canfd_e2e_sig.sv:21 | the port list starts without a group comment line; declare the ports in functional groups, each with a comment (FIL-06) |
| ERROR | FIL-06 | m_canfd_regpar.sv:21 | the port list starts without a group comment line; declare the ports in functional groups, each with a comment (FIL-06) |
| ERROR | FIL-06 | m_canfd_regpar.sv:23 | separate the port groups with one blank line (FIL-06) |
| ERROR | HIE-01 | m_canfd_regpar_map.svh:1 | the file holds 0 modules; one module per file is required |
| ERROR | NAM-07 | m_canfd_dcls.sv:90 | port 'i_x_w_tx_trigger_window_seq_can' is 31 characters; the limit is 30 |
| ERROR | NAM-07 | m_canfd_dcls.sv:146 | port 'i_m_w_tx_result_trigger_started' is 31 characters; the limit is 30 |
| ERROR | NAM-07 | m_canfd_dcls.sv:147 | port 'i_m_w_tx_result_trigger_expired' is 31 characters; the limit is 30 |
| ERROR | NAM-TBL | m_canfd_apbchk.sv:54 | sequential state 'o_san_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_apbchk.sv:56 | sequential state 'o_san_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_bsp.sv:1303 | sequential state 'o_e2e_event_can' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_bsp.sv:1307 | sequential state 'o_e2e_event_can' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_cdc.sv:624 | sequential state 'o_tx_e2e_event_can' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_cdc.sv:626 | sequential state 'o_tx_e2e_event_can' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_clkmon.sv:89 | sequential state 'o_clk_err_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_clkmon.sv:94 | sequential state 'o_clk_err_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_clkmon.sv:96 | sequential state 'o_clk_err_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_clkmon.sv:103 | sequential state 'o_clk_err_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_dcls.sv:390 | assigned signal 'd_w_tx_frame_can' must be named w_<name> (or be an o_ port) |
| ERROR | NAM-TBL | m_canfd_dcls.sv:391 | assigned signal 'd_w_tt_ref_frame_can' must be named w_<name> (or be an o_ port) |
| ERROR | NAM-TBL | m_canfd_dcls.sv:674 | sequential state 'o_dcls_event_can' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_dcls.sv:676 | sequential state 'o_dcls_event_can' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_e2e_sig.sv:30 | combinational signal 'v_crc' must be named w_<name> (or be an o_ port) |
| ERROR | NAM-TBL | m_canfd_mram.sv:206 | sequential state 'o_e2e_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_mram.sv:210 | sequential state 'o_e2e_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_regpar.sv:64 | sequential state 'o_par_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_regpar.sv:66 | sequential state 'o_par_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_rxh.sv:446 | sequential state 'o_e2e_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_canfd_rxh.sv:450 | sequential state 'o_e2e_event_bus' must be named reg_<name> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:211 | clock input 'i_cfd_feat0_saf_clk' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:881 | clock input 'i_cfd_tt_clk_qgtp' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:882 | clock input 'i_cfd_tt_clk_qcs' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:884 | clock input 'i_hw_wdata_cfd_tt_clk_sgt' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:885 | clock input 'i_hw_we_cfd_tt_clk_sgt' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:887 | clock input 'i_hw_wdata_cfd_tt_clk_ecs' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:888 | clock input 'i_hw_we_cfd_tt_clk_ecs' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:1094 | clock input 'i_hw_wdata_cfd_saf_sts_clk_err' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:1095 | clock input 'i_hw_we_cfd_saf_sts_clk_err' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_vlsit_csr_canfd.sv:1154 | clock input 'i_cfd_saf_auto_auto_clk' must be named i_clk_<domain> |
| ERROR | PAR-01 | m_canfd_bsp.sv:1283 | localparam 'LPARA_E2E_HOLD_W' must be in the parameter port list, directly after the parameters |
| ERROR | PAR-01 | m_canfd_e2e_sig.sv:25 | localparam 'LPARA_E2E_POLY' must be declared 'localparam logic [31:0] LPARA_<NAME>' |
| ERROR | PAR-01 | m_canfd_e2e_sig.sv:25 | localparam 'LPARA_E2E_POLY' must be in the parameter port list, directly after the parameters |
| ERROR | PAR-01 | m_canfd_e2e_sig.sv:26 | localparam 'LPARA_E2E_INIT' must be declared 'localparam logic [31:0] LPARA_<NAME>' |
| ERROR | PAR-01 | m_canfd_e2e_sig.sv:26 | localparam 'LPARA_E2E_INIT' must be in the parameter port list, directly after the parameters |
| ERROR | PAR-01 | m_canfd_mram.sv:188 | localparam 'LPARA_E2E_REQ_W' must be in the parameter port list, directly after the parameters |
| ERROR | PAR-01 | m_canfd_rxh.sv:431 | localparam 'LPARA_E2E_RX_W' must be in the parameter port list, directly after the parameters |
| ERROR | R-019 | m_canfd_tt.sv:908 | if / else-if chain with 3 conditions: write it as case or casez (R-019) |
| ERROR | R-019 | m_canfd_tt.sv:944 | if / else-if chain with 3 conditions: write it as case or casez (R-019) |
| ERROR | SEC-8.1 | m_canfd_regpar_map.svh:1 | `timescale 1ns/1ps is missing (section 8.1) |
| WARN | CMT-01 | m_canfd_apbchk.sv:51 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_bsp.sv:537 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:548 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:569 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:582 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:607 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:613 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:870 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:876 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:878 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:900 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:942 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:945 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:972 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:974 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:993 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:995 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1265 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_bsp.sv:1271 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1273 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1289 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1292 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1300 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_bsp.sv:1311 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1802 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:2028 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:2082 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:424 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:428 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:577 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:583 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:610 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:629 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:633 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_clkmon.sv:79 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:372 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:374 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:384 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:390 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:395 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:405 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:409 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:419 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:424 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls.sv:436 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dcls_dly.sv:31 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_dcls_dly.sv:42 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:81 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:83 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:87 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:90 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:92 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:95 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:97 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:99 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:101 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:103 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:119 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:123 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:127 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:132 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:137 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:142 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:229 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:230 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_dma.sv:243 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_dma.sv:259 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:261 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:275 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:277 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_dma.sv:290 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:292 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_e2e_sig.sv:28 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_irq.sv:109 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_mram.sv:193 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_mram.sv:203 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_mram.sv:214 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_pwr.sv:128 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_pwr.sv:134 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_regpar.sv:42 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_regpar.sv:59 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_regpar.sv:63 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_rxh.sv:435 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_rxh.sv:443 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_rxh.sv:454 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_rxh.sv:462 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_rxh.sv:465 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_rxh.sv:498 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_safe.sv:229 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_top.sv:1137 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_top.sv:1436 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_top.sv:1453 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_top.sv:1819 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_top.sv:2487 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_top.sv:2509 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_top.sv:2532 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_top.sv:3406 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_top.sv:3412 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_ts.sv:103 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:388 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:390 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:393 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:402 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:411 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:413 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:416 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:1144 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt_miss.sv:54 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_tt_miss.sv:72 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_txh.sv:541 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_txh.sv:544 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_txh.sv:546 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_wprot.sv:233 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_wprot.sv:236 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2207 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2274 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2280 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2286 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2292 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2298 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2304 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2310 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2313 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2376 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2395 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2397 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2416 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2422 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2434 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2440 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2445 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2451 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2471 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2477 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:2483 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5152 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5155 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5175 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5182 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5183 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5197 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5202 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5204 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5221 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5227 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5228 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5242 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5247 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5248 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5262 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5267 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5268 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5282 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5287 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5288 | no functional comment before this process |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:5302 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:7138 | no functional comment before this assign group |
| WARN | CMT-01 | m_vlsit_csr_canfd.sv:7147 | no functional comment before this assign group |
| WARN | COM-12 | m_canfd_tdc.sv:108 | index of 'reg_tx_point_hist' (9 bits) can exceed its 287 entries: guard it or size the vector to the full index range (COM-12, P35) |
| WARN | COM-12 | m_canfd_tdc.sv:111 | index of 'reg_tx_bit_hist' (9 bits) can exceed its 287 entries: guard it or size the vector to the full index range (COM-12, P35) |
| WARN | NAM-08 | m_canfd_dma.sv:32 | port 'i_soft_reset' spells out 'reset'; NAM-08 writes 'rst' |
| WARN | NAM-08 | m_canfd_dma.sv:35 | port 'i_enable' spells out 'enable'; NAM-08 writes 'en' |
| WARN | NAM-08 | m_canfd_dma.sv:60 | port 'o_req_status' spells out 'status'; NAM-08 writes 'sts' |
| WARN | NAM-08 | m_canfd_dma.sv:64 | signal 'w_threshold_met' spells out 'threshold'; NAM-08 writes 'thr' |
| WARN | NAM-08 | m_canfd_top.sv:638 | signal 'w_req_status' spells out 'status'; NAM-08 writes 'sts' |
| WARN | NAM-08 | m_canfd_ts.sv:42 | port 'i_ts_enable' spells out 'enable'; NAM-08 writes 'en' |
| WARN | NAM-08 | m_canfd_ts.sv:56 | port 'i_soft_reset' spells out 'reset'; NAM-08 writes 'rst' |
| WARN | NAM-08 | m_canfd_ts.sv:90 | process label 'p_com_timestamp_source' spells out 'source'; NAM-08 writes 'src' |
| WARN | NAM-08 | m_canfd_tt.sv:210 | signal 'w_trg_read' spells out 'read'; NAM-08 writes 'rd' |
| WARN | PAR-03 | m_canfd_bsp.sv:43 | literal 32'd32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:455 | literal 7'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:456 | literal 7'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:457 | literal 7'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:458 | literal 7'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:459 | literal 7'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:460 | literal 7'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:461 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_cdc.sv:426 | literal 16 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_dcls.sv:397 | literal 2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:47 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:48 | literal 2'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:57 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:59 | literal 2'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_regpar.sv:49 | literal 2'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_regpar.sv:52 | literal 2'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:209 | literal 32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:297 | literal 32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:305 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:306 | literal 7'd12 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:307 | literal 3'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:308 | literal 3'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:309 | literal 3'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:310 | literal 3'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_top.sv:231 | literal 32'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_top.sv:1665 | literal 32'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_top.sv:2540 | literal 9 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_top.sv:2623 | literal 32'd32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_ts.sv:95 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_ts.sv:99 | literal 32'd16 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_tt.sv:879 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:223 | literal 35 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:332 | literal 4'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:333 | literal 4'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:334 | literal 4'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:335 | literal 4'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:336 | literal 4'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:337 | literal 4'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:338 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:2207 | literal 8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:6862 | literal 32'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:6863 | literal 32'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:6866 | literal 32'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:6867 | literal 32'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:6870 | literal 32'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:6871 | literal 32'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_vlsit_csr_canfd.sv:6874 | literal 32'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: ARI-05, CMT-05, COM-07, COM-11, COM-13, FIL-01, FIL-05, FIL-06, HIE-01, NAM-07, NAM-TBL, PAR-01, R-019, SEC-8.1
Rules warned: CMT-01, COM-12, NAM-08, PAR-03
Rules clean: ARI-04, COM-02, COM-03, COM-04, COM-06, COM-09, COM-10, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-02, FIL-03, FIL-04, HIE-03, HIE-05, NAM-09, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P31, P32, P33, P34, P35, P36, P37, P4, P6, P7, PAR-02, R-027, R-032, R-035, R-036, R-038, R-071, R-072, R-100, R-103, SCP-01, SEQ-01, TYP-02, TYP-06, TYP-07

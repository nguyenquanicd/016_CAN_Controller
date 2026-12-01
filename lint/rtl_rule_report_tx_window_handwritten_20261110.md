# RTL rule check

Files: m_canfd_bsp.sv, m_canfd_btl.sv, m_canfd_cdc.sv, m_canfd_crc.sv, m_canfd_dma.sv, m_canfd_eml.sv, m_canfd_flt.sv, m_canfd_irq.sv, m_canfd_mram.sv, m_canfd_pn.sv, m_canfd_pwr.sv, m_canfd_rst.sv, m_canfd_rxh.sv, m_canfd_safe.sv, m_canfd_stuf.sv, m_canfd_sync_bit.sv, m_canfd_sync_hsk.sv, m_canfd_tdc.sv, m_canfd_ts.sv, m_canfd_tt_miss.sv, m_canfd_tt.sv, m_canfd_txh.sv, m_canfd_wprot.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| ERROR | CMT-05 | m_canfd_bsp.sv:11 | line with a comment is 115 characters; the limit is 100 |
| ERROR | FIL-04 | m_canfd_txh.sv:1200 | statement on the line of else; put the branch statement on its own line, indented two more spaces (FIL-04) |
| ERROR | FIL-06 | m_canfd_tt_miss.sv:14 | the port list starts without a group comment line; declare the ports in functional groups, each with a comment (FIL-06) |
| ERROR | NAM-07 | m_canfd_cdc.sv:138 | port 'i_tx_result_trigger_started_can' is 31 characters; the limit is 30 |
| ERROR | NAM-07 | m_canfd_cdc.sv:139 | port 'i_tx_result_trigger_expired_can' is 31 characters; the limit is 30 |
| ERROR | NAM-07 | m_canfd_cdc.sv:149 | port 'o_tx_result_trigger_started_bus' is 31 characters; the limit is 30 |
| ERROR | NAM-07 | m_canfd_cdc.sv:150 | port 'o_tx_result_trigger_expired_bus' is 31 characters; the limit is 30 |
| ERROR | R-019 | m_canfd_txh.sv:1117 | if / else-if chain with 3 conditions: write it as case or casez (R-019) |
| ERROR | R-019 | m_canfd_txh.sv:1261 | if / else-if chain with 3 conditions: write it as case or casez (R-019) |
| WARN | CMT-01 | m_canfd_bsp.sv:485 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:514 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:521 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:523 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:528 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:752 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:754 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:756 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:759 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:761 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:772 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:775 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:777 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:792 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:803 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:806 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:818 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:820 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1471 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1694 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:363 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:403 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:448 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_cdc.sv:461 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:486 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:55 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:57 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:61 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:64 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:66 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:69 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:84 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:90 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:95 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:100 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_dma.sv:105 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_pwr.sv:186 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_rxh.sv:400 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_rxh.sv:403 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_rxh.sv:431 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_ts.sv:80 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_ts.sv:97 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt_miss.sv:53 | no functional comment before this process |
| WARN | CMT-01 | m_canfd_tt_miss.sv:71 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_wprot.sv:56 | no functional comment before this assign group |
| WARN | HIE-02 | m_canfd_bsp.sv:14 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | HIE-02 | m_canfd_btl.sv:12 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | HIE-02 | m_canfd_cdc.sv:14 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | HIE-02 | m_canfd_rst.sv:11 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | HIE-02 | m_canfd_rxh.sv:12 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | HIE-02 | m_canfd_sync_hsk.sv:12 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | NAM-08 | m_canfd_dma.sv:24 | port 'i_soft_reset' spells out 'reset'; NAM-08 writes 'rst' |
| WARN | NAM-08 | m_canfd_dma.sv:27 | port 'i_enable' spells out 'enable'; NAM-08 writes 'en' |
| WARN | NAM-08 | m_canfd_dma.sv:45 | port 'o_req_status' spells out 'status'; NAM-08 writes 'sts' |
| WARN | NAM-08 | m_canfd_dma.sv:47 | signal 'w_threshold_met' spells out 'threshold'; NAM-08 writes 'thr' |
| WARN | NAM-08 | m_canfd_ts.sv:42 | port 'i_ts_enable' spells out 'enable'; NAM-08 writes 'en' |
| WARN | NAM-08 | m_canfd_ts.sv:56 | port 'i_soft_reset' spells out 'reset'; NAM-08 writes 'rst' |
| WARN | NAM-08 | m_canfd_ts.sv:87 | process label 'p_com_timestamp_source' spells out 'source'; NAM-08 writes 'src' |
| WARN | NAM-08 | m_canfd_wprot.sv:28 | port 'i_cfg_write_protected' spells out 'write'; NAM-08 writes 'wr' |
| WARN | NAM-08 | m_canfd_wprot.sv:48 | signal 'w_write_blocked' spells out 'write'; NAM-08 writes 'wr' |
| WARN | PAR-03 | m_canfd_bsp.sv:33 | literal 32'd32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:407 | literal 7'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:408 | literal 7'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:409 | literal 7'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:410 | literal 7'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:411 | literal 7'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:412 | literal 7'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:413 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:47 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:48 | literal 2'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:57 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_flt.sv:59 | literal 2'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:195 | literal 32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:282 | literal 32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:290 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:291 | literal 7'd12 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:292 | literal 3'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:293 | literal 3'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:294 | literal 3'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_rxh.sv:295 | literal 3'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:308 | literal 4'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:309 | literal 4'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:310 | literal 4'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:311 | literal 4'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:312 | literal 4'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:313 | literal 4'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:314 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:321 | literal 4'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: CMT-05, FIL-04, FIL-06, NAM-07, R-019
Rules warned: CMT-01, HIE-02, NAM-08, PAR-03
Rules clean: ARI-04, COM-02, COM-03, COM-04, COM-06, COM-07, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-05, HIE-01, HIE-03, HIE-05, NAM-09, NAM-TBL, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06

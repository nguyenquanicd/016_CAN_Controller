# RTL rule check

Files: m_canfd_bsp.sv, m_canfd_btl.sv, m_canfd_cdc.sv, m_canfd_crc.sv, m_canfd_dma.sv, m_canfd_eml.sv, m_canfd_flt.sv, m_canfd_irq.sv, m_canfd_mram.sv, m_canfd_pn.sv, m_canfd_pwr.sv, m_canfd_rst.sv, m_canfd_rxh.sv, m_canfd_safe.sv, m_canfd_stuf.sv, m_canfd_sync_bit.sv, m_canfd_sync_hsk.sv, m_canfd_tdc.sv, m_canfd_ts.sv, m_canfd_tt_miss.sv, m_canfd_tt.sv, m_canfd_txh.sv, m_canfd_wprot.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| WARN | CMT-01 | m_canfd_bsp.sv:467 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:490 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:496 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:498 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:503 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:727 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:729 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:731 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:734 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:736 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:747 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:750 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:752 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:767 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:778 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:781 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:793 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:795 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1419 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1603 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:365 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_cdc.sv:367 | no functional comment before this assign group |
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
| WARN | PAR-03 | m_canfd_bsp.sv:389 | literal 7'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:390 | literal 7'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:391 | literal 7'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:392 | literal 7'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:393 | literal 7'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:394 | literal 7'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:395 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_cdc.sv:67 | literal 32'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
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
| WARN | PAR-03 | m_canfd_txh.sv:266 | literal 4'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:267 | literal 4'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:268 | literal 4'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:269 | literal 4'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:270 | literal 4'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:271 | literal 4'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:272 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:279 | literal 4'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: none
Rules warned: CMT-01, HIE-02, NAM-08, PAR-03
Rules clean: ARI-04, CMT-05, COM-02, COM-03, COM-04, COM-06, COM-07, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, FIL-05, FIL-06, HIE-01, HIE-03, HIE-05, NAM-07, NAM-09, NAM-TBL, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, R-019, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06

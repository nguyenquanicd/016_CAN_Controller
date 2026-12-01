# RTL rule check

Files: m_canfd_bsp.sv, m_canfd_txh.sv, m_canfd_cdc.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| WARN | CMT-01 | m_canfd_bsp.sv:421 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:434 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:441 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:443 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:448 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:635 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:637 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:639 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:642 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:644 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:655 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:658 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:660 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:675 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:686 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:689 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:701 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:703 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1322 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1506 | no functional comment before this assign group |
| WARN | HIE-02 | m_canfd_bsp.sv:14 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | HIE-02 | m_canfd_cdc.sv:12 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | PAR-03 | m_canfd_bsp.sv:33 | literal 32'd32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:349 | literal 7'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:350 | literal 7'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:351 | literal 7'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:352 | literal 7'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:353 | literal 7'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:354 | literal 7'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:355 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:266 | literal 4'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:267 | literal 4'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:268 | literal 4'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:269 | literal 4'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:270 | literal 4'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:271 | literal 4'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:272 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_txh.sv:279 | literal 4'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: none
Rules warned: CMT-01, HIE-02, PAR-03
Rules clean: ARI-04, CMT-05, COM-02, COM-03, COM-04, COM-06, COM-07, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, FIL-05, FIL-06, HIE-01, HIE-03, HIE-05, NAM-07, NAM-08, NAM-09, NAM-TBL, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, R-019, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06

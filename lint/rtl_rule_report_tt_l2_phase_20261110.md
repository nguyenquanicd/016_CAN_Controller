# RTL rule check

Files: m_canfd_tt.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| ERROR | COM-07 | m_canfd_tt.sv:313 | 'w_swatch_value' is assigned only inside if / case of an always_comb: assign a default at the top of the process or a latch is inferred (COM-07, COM-02, P7) |
| ERROR | COM-07 | m_canfd_tt.sv:313 | 'w_tmark_value' is assigned only inside if / case of an always_comb: assign a default at the top of the process or a latch is inferred (COM-07, COM-02, P7) |
| ERROR | NAM-TBL | m_canfd_tt.sv:94 | clock input 'i_tt_clk_ecs' must be named i_clk_<domain> |
| ERROR | NAM-TBL | m_canfd_tt.sv:95 | clock input 'i_tt_clk_sgt' must be named i_clk_<domain> |
| WARN | CMT-01 | m_canfd_tt.sv:313 | no functional comment before this process |
| WARN | NAM-08 | m_canfd_tt.sv:193 | signal 'reg_disc_next' spells out 'next'; NAM-08 writes 'nxt' |
| WARN | NAM-08 | m_canfd_tt.sv:240 | signal 'w_offset_error' spells out 'error'; NAM-08 writes 'err' |
| WARN | NAM-08 | m_canfd_tt.sv:313 | process label 'p_com_tt_time_source' spells out 'source'; NAM-08 writes 'src' |
| WARN | PAR-03 | m_canfd_tt.sv:307 | literal 4'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_tt.sv:317 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_tt.sv:323 | literal 2'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_tt.sv:523 | literal 4'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: COM-07, NAM-TBL
Rules warned: CMT-01, NAM-08, PAR-03
Rules clean: ARI-04, CMT-05, COM-02, COM-03, COM-04, COM-06, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, FIL-05, FIL-06, HIE-01, HIE-02, HIE-03, HIE-05, NAM-07, NAM-09, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, R-019, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06

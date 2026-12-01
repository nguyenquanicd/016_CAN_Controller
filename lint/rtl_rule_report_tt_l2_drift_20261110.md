# RTL rule check

Files: m_canfd_tt.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| ERROR | NAM-TBL | m_canfd_tt.sv:551 | sequential state 'w_drift_delta' must be named reg_<name> |
| ERROR | R-019 | m_canfd_tt.sv:664 | if / else-if chain with 4 conditions: write it as case or casez (R-019) |
| WARN | CMT-01 | m_canfd_tt.sv:329 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:333 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_tt.sv:349 | no functional comment before this process |
| WARN | NAM-08 | m_canfd_tt.sv:349 | process label 'p_com_tt_time_source' spells out 'source'; NAM-08 writes 'src' |
| WARN | PAR-03 | m_canfd_tt.sv:333 | literal 3'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_tt.sv:343 | literal 4'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_tt.sv:673 | literal 6'd33 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: NAM-TBL, R-019
Rules warned: CMT-01, NAM-08, PAR-03
Rules clean: ARI-04, CMT-05, COM-02, COM-03, COM-04, COM-06, COM-07, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, FIL-05, FIL-06, HIE-01, HIE-02, HIE-03, HIE-05, NAM-07, NAM-09, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06

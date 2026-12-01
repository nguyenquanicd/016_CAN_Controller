# RTL rule check

Files: m_canfd_top.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| ERROR | CMT-05 | m_canfd_top.sv:132 | line with a comment is 152 characters; the limit is 100 |
| ERROR | FIL-05 | m_canfd_top.sv:211 | port 'i_clk_can' is not aligned: keyword, type, width and name start in the same columns for every port, each column as narrow as its longest entry (FIL-05) |
| ERROR | FIL-06 | m_canfd_top.sv:211 | the port list starts without a group comment line; declare the ports in functional groups, each with a comment (FIL-06) |
| ERROR | R-072 | m_canfd_top.sv:203 | 'LPARA_CANFD_FRAME_W' is declared but nothing uses it: remove the declaration (R-072) |
| ERROR | R-072 | m_canfd_top.sv:204 | 'LPARA_CANFD_PN_NUM_EFF' is declared but nothing uses it: remove the declaration (R-072) |
| ERROR | R-072 | m_canfd_top.sv:205 | 'LPARA_CANFD_TRIG_NUM_EFF' is declared but nothing uses it: remove the declaration (R-072) |
| ERROR | R-072 | m_canfd_top.sv:206 | 'LPARA_CANFD_TT_EVENT_W' is declared but nothing uses it: remove the declaration (R-072) |
| ERROR | R-072 | m_canfd_top.sv:207 | 'LPARA_CANFD_EVENT_W' is declared but nothing uses it: remove the declaration (R-072) |
| ERROR | R-072 | m_canfd_top.sv:208 | 'LPARA_CANFD_CMD_W' is declared but nothing uses it: remove the declaration (R-072) |
| ERROR | R-072 | m_canfd_top.sv:209 | 'LPARA_CANFD_MRAM_ADDR_W' is declared but nothing uses it: remove the declaration (R-072) |

Rules failed: CMT-05, FIL-05, FIL-06, R-072
Rules warned: none
Rules clean: ARI-04, CMT-01, COM-02, COM-03, COM-04, COM-06, COM-07, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, HIE-01, HIE-02, HIE-03, HIE-05, NAM-07, NAM-08, NAM-09, NAM-TBL, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, PAR-03, R-019, R-027, R-032, R-035, R-036, R-038, R-071, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06

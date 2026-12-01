# RTL rule check

Files: m_canfd_bsp.sv

| Level | Rule | File:line | Finding |
|---|---|---|---|
| WARN | CMT-01 | m_canfd_bsp.sv:441 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:464 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:470 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:472 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:477 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:664 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:666 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:668 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:671 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:673 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:684 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:687 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:689 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:704 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:715 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:718 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:730 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:732 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1353 | no functional comment before this assign group |
| WARN | CMT-01 | m_canfd_bsp.sv:1537 | no functional comment before this assign group |
| WARN | HIE-02 | m_canfd_bsp.sv:14 | module has instances and also logic; a structural top should contain instances only (HIE-02) |
| WARN | PAR-03 | m_canfd_bsp.sv:33 | literal 32'd32 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:363 | literal 7'd2 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:364 | literal 7'd3 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:365 | literal 7'd4 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:366 | literal 7'd5 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:367 | literal 7'd6 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:368 | literal 7'd7 may be a magic number (P10); name it with a parameter, localparam or enum member |
| WARN | PAR-03 | m_canfd_bsp.sv:369 | literal 7'd8 may be a magic number (P10); name it with a parameter, localparam or enum member |

Rules failed: none
Rules warned: CMT-01, HIE-02, PAR-03
Rules clean: ARI-04, CMT-05, COM-02, COM-03, COM-04, COM-06, COM-07, ENM-01, ENM-03, ENM-04, ENM-05, ENM-06, FIL-01, FIL-02, FIL-03, FIL-04, FIL-05, FIL-06, HIE-01, HIE-03, HIE-05, NAM-07, NAM-08, NAM-09, NAM-TBL, P1, P11, P12, P13, P14, P17, P18, P19, P2, P20, P21, P22, P24, P25, P26, P27, P29, P3, P30, P4, P6, P7, PAR-01, PAR-02, R-019, R-027, R-032, R-035, R-036, R-038, R-071, R-072, SCP-01, SEC-8.1, SEQ-01, TYP-02, TYP-06

## Validation notes (2026-11-10)

- `vlsit_rtl_check.py check rtl/m_canfd_bsp.sv`: PASS, 0 errors and 29 warnings. Remaining warnings are CMT-01, HIE-02 and PAR-03; HIE-02 is expected because BSP is a functional frame engine with CRC/stuffing child instances, not a structural top.
- Verilator 5.053 `--lint-only -Wall -Wno-UNUSEDSIGNAL --top-module m_canfd_bsp m_canfd_crc.sv m_canfd_stuf.sv m_canfd_bsp.sv`: PASS. The unfiltered invocation reports only two intentional partial-bundle unused-signal warnings. REQ-MSG-021 reserves Tx metadata words 2/3 and unused header bits as zero; BSP consumes only the Tx headers and payload. The warning class is suppressed on the command line for this isolated lint run; no RTL pragma was added.
- This is a leaf-level lint result only. `m_canfd_tt.sv` and `m_canfd_top.sv` do not exist yet, so it is not full-hierarchy lint or functional verification. Simulation remains deferred by DEC-067.

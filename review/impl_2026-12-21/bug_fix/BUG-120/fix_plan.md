# Fix plan - BUG-120 (Update document)

| Item | Value |
|---|---|
| Decision | Update document (Nguyen Quan, 2026-12-22): no RTL change, no reproduction |
| Root cause | HDS FEAT-003 (line 96) and SYS-N (line 3939, "CRC initial value 0") describe a non-ISO CRC start value that the RTL does not implement (`rtl/m_canfd_crc.sv:17-19,59-67`, same start value for both profiles); the Bosch value is not verified (REF-002 missing, ASM-006, TBD-001). |
| Requirement clauses | FEAT-003 - text corrected; REQ-FUNC-009 - made explicit; SYS-N - model text corrected; TBD-001 - stays open. |
| Testcases | none (document change); B1 does not change the SYS-N model. |
| Files to change | spec/VLSIT_CAN_FD_CONTROLLER_HDS.md (lines 96, 176, 3939, 4559), README.md; bug report. |

## Proposed HDS text

1. FEAT-003 (line 96), CRC part: "The non-ISO profile (`niso` = 1, PARA_CANFD_NISO_EN = 1) differs from ISO CAN FD in the stuff count field and the fixed stuff bits only. Known limitation: it uses the ISO CRC17/CRC21 start values (0x10000 / 0x100000) because the Bosch CAN FD 1.0 start value (REF-002) is not available; interoperability with Bosch non-ISO nodes is not claimed until REF-002 is reviewed (TBD-001)."
2. REQ-FUNC-009 (line 176), append: "In the non-ISO profile the CRC start value is the ISO value (known limitation, TBD-001)."
3. SYS-N paragraph (line 3939): replace "CRC initial value 0" with "CRC initial value as in ISO (limitation of FEAT-003)"; SYS-N checks self-consistency only.
4. TBD-001 (line 4559): add "the RTL uses the ISO start value in both profiles (BUG-120, 2026-12-22)".
5. README (English and Vietnamese status): "Non-ISO CAN FD (Bosch 1.0) CRC start value is not implemented; the ISO value is used."

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: the plan as written (no behaviour choice).

## Result (phase B)

- Status: Fixed (document) - awaiting regression.
- Files: spec/VLSIT_CAN_FD_CONTROLLER_HDS.md, README.md.
- Runs: before -; after - (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).

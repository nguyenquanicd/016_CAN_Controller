# Fix plan - BUG-313

Review ID F-68, severity High. Decision `Update document` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Gate | `intake` exit 4: decision `Update document`; no RTL change, no reproduction (FIX_BRIEF step 1). |
| Finding confirmed by reading | No window-kind output, SOF latch, FD form error or Tx refusal exists: `m_canfd_tt.sv:528-534` gives only a permit; `m_canfd_bsp.sv:1383-1388` and `:1454-1461` have no TT term (RTL 1853791). |
| Engineer decision | Nguyen Quan, 2026-12-22: REQ-TT-018 (FD frames in TT windows) is not supported in this release; TT schedules Classical frames only. |
| HDS clauses to change | line 83 FEAT-013; line 235 REQ-TT-001 (last sentence); line 252 REQ-TT-018; line 1404 WF-072; line 2209 (10.13 intro); line 2352 (10.13.11 Frame formats); line 3741 TEST-065; line 3805 COV-013; line 4363 traceability; line 4493 DEC-072; line 4565 TBD-017; DV spec lines 1460-1462 (COV-013 criteria). |
| Similar sweep | Not applicable (document-only). |
| Files to change | HDS, DV spec, bug report (Closed when the HDS revision is committed). |

## Proposed HDS text

- **FEAT-013 (line 83):** "TTCAN-like level 1 and level 2 product profile: Classical frames in TT windows. FD frames are not
  supported in a time-triggered mode in this release (REQ-TT-018)."
- **REQ-TT-001 (line 235), last two sentences:** "Classic transmissions may use their configured TT windows. FD frames are not
  supported in a time-triggered mode in this release (REQ-TT-018)."
- **REQ-TT-018 (line 252), new text:** "Not supported in this release (DEC-072 revised 2026-12-22): `m_canfd_tt` does not
  identify event-driven and strict windows and the frame engine has no FD eligibility check in a time-triggered mode.
  Software shall not request FD frames (FDF = 1) from any Tx buffer while `tt_mode` is 2 or 3, and the system design shall
  not send FD frames on a TTCAN network; an FD frame on the bus is received and transmitted as in event-driven mode and is
  not checked against the schedule." Verification column: "Not applicable (not supported)".
- **10.13 intro (line 2209):** "The profile supports Classical CAN frames only; FD frames are not supported in a
  time-triggered mode (section 10.13.11, REQ-TT-018)."
- **10.13.11 Frame formats (line 2352):** "TTCAN scheduling is a product profile ... (DEC-064). FD frames are not supported in
  a time-triggered mode in this release: the IP does not classify windows and does not check the FDF bit against the
  schedule; software must use Classical frames only (REQ-TT-018). An active frame is never cut off at a window boundary; a TT
  transmission that misses its configured window follows the existing miss reporting."
- **WF-072 (line 1404), TEST-065 (line 3741), COV-013 (line 3805), traceability (line 4363):** "Withdrawn (REQ-TT-018 not
  supported, 2026-12-22)"; DV spec COV list: COV-013 withdrawn.
- **DEC-072 (line 4493), TBD-017 (line 4565):** append "Revised 2026-12-22 (Nguyen Quan): not implemented in this release;
  TT schedules Classical frames only."

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Update document, the recommended fix of this plan (option A).

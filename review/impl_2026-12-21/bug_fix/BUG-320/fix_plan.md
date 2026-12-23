# Fix plan - BUG-320

Review ID F-76, severity Medium. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log` / `structural_before_*.log`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Structural: `check_b3_structural.py ref_layout` FAIL, run ID `BUG-320_before_1` (no layout localparam; 9 literal slices 133:128, 135, 135:128, 136, 143:136, 159:144 in m_canfd_tt.sv). |
| Root cause | `m_canfd_tt.sv:433-436`, `:438`, `:505-508`, `:829`, `:838`, `:869`, `:871`, `:882` use literal bit positions of the frame record. |
| Requirement clauses | REQ-TT-017 (1) byte 0 layout - values right, names missing; (2) level-2 byte 1 NTU_Res/Disc - same; (3) bytes 2/3 Master_Ref_Mark - same; (4) "use named localparams in m_canfd_tt" - broken. Sender and receiver agree (`tt_b3_mcount`, `tt_b3_halfstep` exercise both). |
| Similar-bug sweep | `similar` `frame_can\[1[2-5][0-9]` (similar.txt): 9 hits in m_canfd_tt (this bug); m_canfd_bsp.sv:759 `o_rx_frame_can[127:96] = 0` - record word 3, not the reference layout (not a defect). Header slices [29]/[30]/[53]/[51:48] belong to the record layout of 14.2.5, not REQ-TT-017 - optional in the same change. |
| Change | ```systemverilog localparam logic [31:0] LPARA_REF_DATA_LSB  = 32'd128,                       // data byte 0 in the frame record localparam logic [31:0] LPARA_REF_COUNT_LSB = LPARA_REF_DATA_LSB,            // byte 0 [5:0] Cycle_Count localparam logic [31:0] LPARA_REF_NIG_BIT   = LPARA_REF_DATA_LSB + 32'd7,    // byte 0 [7] Next_is_Gap localparam logic [31:0] LPARA_REF_B1_LSB    = LPARA_REF_DATA_LSB + 32'd8,    // byte 1: NTU_Res [7:5], Disc [0] localparam logic [31:0] LPARA_REF_DISC_BIT  = LPARA_REF_B1_LSB, localparam logic [31:0] LPARA_REF_MARK_LSB  = LPARA_REF_DATA_LSB + 32'd16,   // bytes 2/3 Master_Ref_Mark // uses: [LPARA_REF_COUNT_LSB +: 6], [LPARA_REF_NIG_BIT], [LPARA_REF_DISC_BIT], [LPARA_REF_MARK_LSB +: 16], builder alike; // LPARA_REF_FRAME_MIN_W = LPARA_REF_MARK_LSB + 16 ``` |
| Touched signals | `w_ref_byte0/1`, `w_ref_master_mark`, `o_tt_ref_frame_can`, receive reads (xref.txt). No functional change. |
| Side effects | None (naming only). Risk low. |
| Behavior choices for the engineer | None. |
| Documents | HDS 10.13.5 (name the localparams), REQ-TT-017 verification column. Bug report. |
| Stimulus / oracle / coverage | Structural `ref_layout` (pass-after) and unchanged results of `tt_b3_mcount`, `tt_b3_halfstep`, `tt_b3_sgt_keep`. |
| Testcases (<= 5) | 1 structural `ref_layout`; 2 `tt_b3_halfstep`; 3 `tt_b3_sgt_keep`; 4 `tt_b3_mcount`. |
| Lint configurations | `tt`, `tt_extsync`, `full`. |
| Files to change | `rtl/m_canfd_tt.sv`, HDS 10.13.5, bug report. Do with 301/302/303 (same lines). |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).

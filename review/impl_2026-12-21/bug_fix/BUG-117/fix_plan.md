# Fix plan - BUG-117

A rejected timing tuple blocks only the transmit start; the node still receives, acknowledges and signals errors

| Item | Value |
|---|---|
| Reproduction | BUG-117_before_1 (b1_bsp_cfg_invalid: 1 dominant bit driven, 73 samples outside INTEG with valid=0), BUG-117_before_2 (b1_btl_m1: cfg_fix 0 twenty clocks after an illegal-tuple check, expected 1), Verilator 5.054, WSL Ubuntu-24.04. |
| Root cause | `rtl/m_canfd_bsp.sv:586,602,797`: i_timing_cfg_valid gates only Tx start/join and init_ack; `rtl/m_canfd_btl.sv:326-330`: reg_cfg_fix_event is a one-clock pulse, so "cfg_fix stays set" relies on a sticky bit outside B1. |
| Requirement clauses | REQ-ERR-005 / HDS line 1162 and 10.6.1 line 1630 ("INIT remains asserted and cfg_fix remains set") - covered; REQ-ERR-007 do-not-transmit (configuration locked) - covered; m_canfd_pwr refuses the INIT clear while valid=0 (B4) - newly found: primary guard at system level, the BSP fix is defence in depth; check with B4. |
| Similar-bug sweep | btl_range passes with 5.054 (it checks the pulse at the check, not the hold) - not a defect; no other hit. |
| Change | BSP: keep the FSM in INTEG and the Tx bit recessive while ~i_timing_cfg_valid. cfg_fix hold: see Decision needed. |
| Touched signals | w_fsm_bsp_nxt_state, w_tx_logic_bit; cfg_fix holder per decision |
| Side effects | valid=0 between reset and the first check: node already in INTEG with INIT=1 - none; DCLS same input. |
| Behavior choices for the engineer | see Decision needed |
| Documents | HDS 10.6.1: "the frame engine stays in integration and drives no bit while o_timing_cfg_valid = 0"; cfg_fix register text: name the holder. |
| Stimulus / oracle / coverage | tb_bsp_b1 case cfg_invalid; tb_btl_b1 cfg_fix cases. |
| Testcases (<= 5) | b1_bsp_cfg_invalid - fail/pass; b1_btl_m1/m2 (cfg_fix cases, depend on the decision); btl_range; wprot_init_hold (B4). |
| Files to change | rtl/m_canfd_bsp.sv; option A rtl/m_canfd_btl.sv, option B m_canfd_csr.sv / m_canfd_wprot.sv [B4]; HDS 10.6.1; bug report. |
| Lint baseline | lint_before_full.log, lint_before_classic.log, lint_before_saf2_dcls.log |

## Intended code

```systemverilog
if ((i_cfd_ctrl_init | ~i_cdc_ready_can | ~i_timing_cfg_valid) &
    (reg_fsm_bsp_current_state != ENUM_ST_BUS_OFF) & ~w_abandon_wait)
  w_fsm_bsp_nxt_state = ENUM_ST_INTEG;
if (i_cfd_ctrl_init || !i_timing_cfg_valid || ...) w_tx_logic_bit = 1'b1;
```

## Decision needed

Who holds cfg_fix? Option A: BTL keeps a level reg_cfg_bad after a failed check and ORs it into o_cfg_fix_event (port meaning becomes level) - B1 only. Option B: m_canfd_csr/wprot (B4) set cfg_fix while timing_cfg_valid=0 - B4. Recommendation: B (keeps the BTL pulse contract); B1 does the BSP part only.

## Notes

Reproduction runs with Verilator 5.020 are superseded by the 5.054 runs in runs.json (the 5.054 baseline of the existing tests is 50/50 PASS). No RTL or HDS file was changed in phase A.

## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả", DECISIONS_phaseA.md). Chosen: option B (BSP hold in B1; the cfg_fix hold in CSR/wprot belongs to B4: awaiting B4).

## Result (phase B)

- Status: Fixed (BSP part) - awaiting B4 (cfg_fix hold).
- Files: rtl/m_canfd_bsp.sv, spec/VLSIT_CAN_FD_CONTROLLER_HDS.md.
- Runs: before BUG-117_before_1, BUG-117_before_2; after BUG-117_after_1, BUG-117_after_nb1, BUG-117_after_nb2, BUG-117_after_nb3 (Verilator 5.054, WSL Ubuntu-24.04).
- Lint: lint_after_*.log against lint_before_*.log, lint-diff PASS (no added warning); slang syn 0 errors 0 warnings (full, classic, min, saf2, saf2_dcls).
- Regression: B1 tests 24/24 PASS; full unit regression 74/75 in WSL + param_elab PASS on Windows = 75/75.
- System neighbours: 16/16 PASS (B1_system_after.log).
- Note: The cfg_fix hold (cfg_fix stays set until a legal tuple) is option B: CSR/wprot, batch B4 - awaiting B4. The BTL check of tb_btl_b1 was changed from "cfg_fix held" (option A) to the option-B contract (a cfg_fix pulse at the check and valid = 0); run BUG-117_before_2 used the old oracle and is kept only as history.

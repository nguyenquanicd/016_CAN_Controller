# Fix plan - BUG-419

Review ID F-51, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced structurally: `check_b4_structural.py output_regs` FAIL (8 findings), run ID `BUG-419_before_1`: o_irq_0/1, o_trcv_en, o_can_tx, o_can_tx_b, o_mram_req, o_mram_be, o_saf_err_bus are assigned from logic, not from a reg_*. |
| Root cause | Outputs driven by logic, not by a flop: `m_canfd_irq.sv:124-125` (o_irq_0/1 = line_en & OR of raw & enable & select), `m_canfd_pwr.sv:143-149` (o_can_tx, o_can_tx_b = mux of i_can_tx by w_bus_sel_eff; o_trcv_en = state decode), `m_canfd_mram.sv:219-223` (o_mram_req, o_mram_be = state decode), `m_canfd_safe.sv:224` (o_saf_err_bus). o_can_tx is a combinational path from an internal flop through a mux (no input-to-output path at top level). |
| Requirement clauses | REQ-RTL-002: (1) every output a register output - covered, the defect for 7 IP-level outputs; (2) no input reaches an output combinationally - to be confirmed per output (none of the 7 takes a top-level input in the cone except o_can_tx via i_can_tx of pwr, which is the BSP flop output inside the IP - not a top input). HDS port table line 953 "Register output". |
| Similar-bug sweep | `review/impl_2026-12-21/bug_fix/check_b4_structural.py output_regs` lists the 8 assigns; a full sweep of every top-level output cone needs a synthesis/structural tool (yosys `check -assert` + `select -list o:* %ci*`) - not run in phase A, listed as a phase-B action. |
| Change | Add an output flop per output: o_irq_0/1 (1 BUS clock later - acceptable for a level interrupt); o_trcv_en, o_mram_be (registered decode of the next state); o_saf_err_bus. o_can_tx/o_can_tx_b and o_mram_req: a flop adds one clock of latency on the bus Tx path / RAM handshake - decision: register at the source (BSP Tx flop is already the source; move the bus-select mux before the BSP flop) or relax REQ-RTL-002 for these. |
| Touched signals | o_irq_0/1, o_trcv_en, o_can_tx, o_can_tx_b, o_mram_req, o_mram_be, o_saf_err_bus. |
| Side effects | One-clock latency on irq (harmless), on the RAM request (changes the RAM handshake timing: mram is B2 - coordinate) and on CAN Tx (affects TDC/loop delay: must not be added on o_can_tx). Risk medium. |
| Behavior choices for the engineer | Per output: flop (irq, trcv_en, saf_err, mram_be) vs exception in REQ-RTL-002 (o_can_tx path, o_mram_req handshake). |
| Documents | REQ-RTL-002 exception list or port table; bug report. |
| Stimulus / oracle / coverage | `review/impl_2026-12-21/bug_fix/check_b4_structural.py output_regs` (each listed output driven by a `reg_*`); phase B: yosys structural output-cone check. |
| Testcases (<= 5) | 1 `check_b4_structural.py output_regs` fail-before/pass-after; 2 irq unit tests; 3 full system regression (latency). |
| Lint configurations | `full`. |
| Files to change | `rtl/m_canfd_irq.sv`, `rtl/m_canfd_pwr.sv`, `rtl/m_canfd_safe.sv` (B4); `rtl/m_canfd_mram.sv` (B2 - outside B4, flag). |

## Decision needed

Per output: flop (irq, trcv_en, saf_err, mram_be) vs exception in REQ-RTL-002 (o_can_tx path, o_mram_req handshake).


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D13): flops for irq, trcv_en and saf_err; documented REQ-RTL-002 exceptions for o_can_tx/o_can_tx_b and o_mram_req.
Implementation note: `o_mram_be` was not registered: it is the same decode as `o_mram_req` and is listed as a third documented exception. This deviates from D13.

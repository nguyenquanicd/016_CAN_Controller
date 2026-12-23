# Fix plan - BUG-210 (PB-31) Local range rejection has no bubble: the same rejected request is granted again

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_mram.sv:353-378`: in IDLE a granted request with an out-of-range address registers ack/err/flt and the round-robin pointer but stays in IDLE. In the next clock the client sees the acknowledge, but its request (registered in the client) is still high, so the arbiter grants it again and produces a second ack/err and a second `ram_flt` event; a client that holds the request one clock after the ack (every handler: `rxh`, `txh`, `tt` drop it on the ack edge) receives two acknowledges for one request. The external path goes through BUBBLE (`:470-474`) which hides the same effect. |
| Reproduction | `b2_mram_210` (CASE=210, AW=10, address 0x400 out of range, request held until ack): acks/err/flt counted over 20 clocks expected 1/1/1/0. Run `BUG-210_before_1` (5.054 result recorded in `runs.json`). |
| Requirement clauses | REQ-MSG-022 "after each client completion (external acknowledge, local range rejection, or watchdog termination) the next search begins at the following client"; "active request fields remain stable until the client acknowledge" - **covered**. REQ-IF-002 "a request shall be issued only after the previous acknowledge" (client side) - covered, no change. Fault counter / `ram_flt` raw flag counted twice - **covered** (same fix). Watchdog termination path (`WAIT_ACK` timeout → BUBBLE) - checked, not affected. |
| Similar-bug sweep | `similar.txt` (`ENUM_STATE_BUBBLE`, `reg_*_ack <=`): `m_canfd_dma` read port has its own bubble - not a defect. `m_canfd_tt` single-word client drops its request on ack - not a defect. No other local completion without bubble. |
| Change | `:377-378` add `reg_mram_state <= ENUM_STATE_BUBBLE;` in the rejection branch (the client's request is low again when BUBBLE returns to IDLE). |
| Side effects | (1) One more idle clock after a rejection - none (error path). (2) Arbitration fairness unchanged (pointer already advanced). |
| Behavior choices for the engineer | None. |
| Documents | HDS 10.5 arbiter paragraph: "a local range rejection, like an external completion, is followed by one idle BUS cycle". Bug report. |
| Stimulus / oracle / coverage | `verification/tests/unit/tb_b2_mram.sv` CASE 210. |
| Testcases (<= 5) | 1 `b2_mram_210` fail-before/pass-after; 2 `tb_sys_mram_flt` / system Message RAM fault test if present (else `tb_sys_srst`); 3 lint `full`, `saf2`. |
| Files to change | `rtl/m_canfd_mram.sv`; HDS 10.5; bug report. |

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL as planned (no option).

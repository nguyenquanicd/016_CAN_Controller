# Fix plan - BUG-201 (PB-23) Tx event FIFO `fill` not updated when a software acknowledge coincides with an event push

| Item | Value |
|---|---|
| Root cause | `rtl/m_canfd_txh.sv:1086-1089`: the fill update has two exclusive branches `pop && !push` and `push && !pop`; when both are true in one clock (`w_event_push` = EVT_W2_WAIT acknowledge, `:791`; `w_event_pop_valid` = `ack_go` with a valid index, `:792-798`) neither runs, while `reg_txe_gidx` (`:1080-1085`) and `reg_txe_pidx` (`:1580-1583`) both move. `fill` stays too large by `pop_count - 1` for the rest of the run. Only the `PARA_CANFD_TXEVT_EN = 1` build has the push; the pipeline parameter does not touch this logic. |
| Reproduction | `b2_txh_201` (`tb_b2_txh`, CASE=201), RTL before: FAIL from the checker: after 3 events and an acknowledge of entries 0..2 in the clock of the 4th push, `pidx=4 gidx=3 fill=3` (expected fill 1). Run `BUG-201_before_1`. |
| Requirement clauses | REQ-MSG-008 "Tx event FIFO ... with the FIFO status registers of an Rx FIFO": fill = number of stored elements - **covered** (case). HDS 10.11.5 index/fill semantics (fill = put - get, full when fill = num) - **covered**. Watermark/full events of the push (`:1584-1588`) use the old fill: with a simultaneous pop the `full` event `(fill+1) >= num` can fire although entries were freed - **newly found** (same clock, same fix: use the net fill). `w_event_space` (`:802-803`) already counts a same-clock pop - covered, no change. Lost/ram_flt paths - out of scope. |
| Similar-bug sweep | `similar.txt` (`_fill <=`): `m_canfd_rxh.sv:623,630,960,983` - not a defect: the Rx acknowledge is taken only in IDLE and the store completes in W0_WAIT, so push and pop of an Rx FIFO never share a clock (`rxh:619-632`). `m_canfd_dma.sv` has no fill counter. No other hit. |
| Change | `m_canfd_txh.sv:1086-1089` replace the two branches by one net update: `if (w_event_pop_valid \|\| w_event_push) reg_txe_fill <= reg_txe_fill + {5'd0, w_event_push} - (w_event_pop_valid ? w_event_pop_count : 6'd0);` and in EVT_W2_WAIT (`:1584-1588`) compute the watermark/full events from the same net value `w_txe_fill_nxt` (new combinational signal in `p_com_tx_event_sts`). |
| Side effects | (1) `full`/`wm` event in the clock of a coincident pop is now computed from the net fill: fewer false `txe_full` pulses - low risk, intended. (2) No change when push and pop are in different clocks (identical arithmetic) - none. |
| Behavior choices for the engineer | None. |
| Documents | HDS 10.12.5 (Result row "the Tx event is written ...") add one sentence: "A software acknowledge in the clock of an event write gives fill = fill + 1 - freed entries." Bug report Evidence/Resolution. README: no text on this. |
| Stimulus / oracle / coverage | New `verification/tests/unit/tb_b2_txh.sv` CASE 201 (checker: fill = pidx - gidx mod num and = 1). |
| Testcases (<= 5) | 1 `b2_txh_201` (default build, TXEVT_EN = 1) fail-before/pass-after; 2 `b2_txh_207` (neighbour: result path, no EFC); 3 `tb_sys_srst` (system, Tx event FIFO cleared by soft reset, fill path) ; configurations: default, `PARA_CANFD_TXH_PIPE_STAGES` 0 (logic is outside the pipeline). |
| Files to change | `rtl/m_canfd_txh.sv`; `spec/VLSIT_CAN_FD_CONTROLLER_HDS.md` 10.12.5; bug report. |

## Intended code

```systemverilog
// p_com_tx_event_sts
w_txe_fill_nxt = reg_txe_fill + {5'd0, w_event_push} - (w_event_pop_valid ? w_event_pop_count : 6'd0);
// p_ff_canfd_txh, replacing :1086-1089
if (w_event_pop_valid || w_event_push)
  reg_txe_fill <= w_txe_fill_nxt;
// EVT_W2_WAIT events, replacing (reg_txe_fill + 6'd1) by w_txe_fill_nxt
```

## Decision

Engineer Nguyen Quan approved all recommendations on 2026-12-22 ("Duyệt tất cả", DECISIONS_phaseA.md). Chosen: Fix RTL as planned (no option).

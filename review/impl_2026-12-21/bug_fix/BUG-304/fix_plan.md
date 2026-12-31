# Fix plan - BUG-304

Review ID PB-45, severity High. Decision `Fix RTL` (Nguyen Quan, 2026-12-22). Phase A (analysis only): no RTL, HDS or
commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `run_before_*.log`, `command_before_*.json`,
`xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21, Verilator 5.055).

| Item | Value |
|---|---|
| Reproduction | Reproduced on RTL ed45112 with Verilator 5.054: `tt_miss_b3` (default, seed 1) FAIL, run ID `BUG-304_before_v54` (checker: "C2 ... ttb 00000208, expected 00000200" and "C3 ttr0 00000020 ttr1 00000080 after W1C, expected 0"); the Verilator 5.020 run `BUG-304_before_1` (same checker messages) is superseded. |
| Root cause | `rtl/m_canfd_tt_miss.sv:65-75`: `wdata = csr | i_ttb_miss_set_bus | local` and `we = commit & (|set | |local)` use the CDC masks without `i_miss_valid_bus`; `commit` is also true for a local miss alone (`:51-52`). The CDC destination register keeps its last data after valid falls (`m_canfd_sync_hsk.sv:89-109` `reg_data_dst`), so a later local miss re-applies the old CDC masks to ttb and, through `we_ttr0/1 = commit & |ttr`, to ttr0/ttr1. |
| Requirement clauses | CDC-015 / REQ-TT-009 / REQ-TT-010 / DEC-093: (1) miss bit set only for a reported miss - newly broken (this bug); (2) sticky until W1C - covered; (3) repeated misses coalesce - unaffected; (4) a new hardware miss wins over a simultaneous W1C (`o_miss_ready_bus` defers the commit during an APB access) - unaffected, the defer path is unchanged; (5) local TXH miss retained across an APB access (`reg_ttb_miss_pending_local`) - unaffected. |
| Similar-bug sweep | `similar` `m_canfd_sync_hsk|_set_bus` (similar.txt, 42 hits). Other handshake consumers: `u_canfd_sync_hsk_0` Tx frame (valid/ready qualified - not a defect), `_3` Tx result (qualified), `_1` status snapshot (data used as a level without valid, `o_sts_valid_bus` open in the top: a level snapshot re-applied is idempotent - not a defect), `_2` PN filter (qualified), `_6` SGT preset (used only with its valid pulse), `_8` window sequence (registered on valid, m_canfd_cdc.sv:557). `m_canfd_safe.sv` fault/INIT set vectors are combinational pulses - not this pattern. Only m_canfd_tt_miss merges held data with a second commit source. |
| Change | ```systemverilog logic [31:0] w_ttb_cdc_set; logic [63:0] w_ttr_cdc_set; // The CDC destination keeps its last bundle after valid falls: use the masks only with their valid level. assign w_ttb_cdc_set = i_miss_valid_bus ? i_ttb_miss_set_bus : 32'd0; assign w_ttr_cdc_set = i_miss_valid_bus ? i_ttr_miss_set_bus : 64'd0; // replace i_ttb_miss_set_bus / i_ttr_miss_set_bus by w_ttb_cdc_set / w_ttr_cdc_set in the four wdata/we assigns ``` |
| Touched signals | outputs `o_cfd_ttb_miss_wdata/we`, `o_cfd_ttr_miss0/1_wdata/we` (xref.txt), new nets `w_ttb_cdc_set`, `w_ttr_cdc_set`. No parameter branch (module has no parameter). |
| Side effects | When valid and a local miss come together the merged write still contains both (unchanged). Risk low. |
| Behavior choices for the engineer | None. |
| Documents | HDS 14.2.6 "m_canfd_cdc TTCAN miss-mask ports (CDC-015)": add "the BUS-side merge uses the masks only while `valid` is 1". Bug report. |
| Stimulus / oracle / coverage | `tt_miss_b3` (new unit TB of m_canfd_tt_miss; the held CDC data is modelled by holding the mask inputs, as m_canfd_sync_hsk does). |
| Testcases (<= 5) | 1 `tt_miss_b3`; 2 system `tb_sys_ttr` (SYS-C-25, TEST-110, Rx miss flags) as neighbour. |
| Lint configurations | `tt`, `full`. |
| Files to change | `rtl/m_canfd_tt_miss.sv` (B3), HDS 14.2.6, bug report. |

## Decision

"engineer approved all recommendations on 2026-12-22" (Nguyen Quan, "Duyệt tất cả" on DECISIONS_phaseA.md, relayed in FIX_BRIEF_PHASE_B.md).

- Action: Fix RTL, the recommended fix of this plan (option A).

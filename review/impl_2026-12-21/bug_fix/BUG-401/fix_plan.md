# Fix plan - BUG-401

Review ID PB-17, severity Medium. Decision `Fix RTL` (bug report B4, engineer decision recorded there). Phase A (analysis only): no RTL, CSR workbook, HDS or commit change was made. Evidence files in this folder: `intake.txt`, `runs.json`, `xref.txt`, `similar.txt`, `lint_before_<config>.log` (baseline 2026-12-21 from `C:\AIUsage\sessions\2026-12-21_can-impl-review\logs\lint\<cfg>_sim_verilator.txt`). Run logs: `C:\AIUsage\sessions\2026-12-21_can-impl-review\data\agents\fix_B4\logs\`.

| Item | Value |
|---|---|
| Reproduction | Reproduced: `tb_sys_b4_cfg` case B4-401 FAIL, run ID `BUG-401_before_1`, run verification/sim/tb_sys_b4_cfg_20261222T120715_195960Z (Verilator 5.054, build +define+SAF_MASK_N=1, N2 DMA_EN=0 and SAF_LEVEL=2 by defparam, seed 1; logs fix_B4/logs/sys_b4_cfg_before_v54_r4.log): the TB confirmed that the registered cfd_ctrl write enable (INIT = 0) and `w_init_set_bus` were high in the same BUS clock; checker "cfd_ctrl 00080000: INIT not set after bus-off". In an earlier run (r2) where the write missed the pulse clock INIT was set - the loss needs the coincidence, as analysed. |
| Root cause | `rtl/m_canfd_safe.sv:226-228`: `o_init_set_bus` is a one-clock pulse `(i_init_bo_event_bus & i_init_bo_en_bus) | ...` (the bus-off event `w_event_bus[18]` is the one-clock output pulse of `m_vlsit_event_sync`, `m_canfd_top.sv:2465`). `rtl/csr/m_vlsit_csr_canfd.sv:2628-2629`: when `w_we_cfd_ctrl & (|w_wmask[0])` the software data wins over the hardware load for the bits of the write mask (`(reg_wdata & wmask) | ((hw_we ? hw : reg) & ~wmask)`), so an APB write of cfd_ctrl with INIT = 0 in the pulse clock drops the INIT load for ever (no retry). The same pulse path carries the clock-stop INIT event (`i_init_stp_event_bus`) and the safety stop reaction when its source is a one-clock `w_fault_set_nxt_bus` with a status bit that is not kept (the sticky `i_saf_sts_bus` term keeps the safety case level-like while the status flag is set). No parameter branch: `m_canfd_safe` is always built (the safety terms are masked by the build mask; the bus-off/stop terms exist in every configuration). |
| Requirement clauses | REQ-ERR-003 (HDS line 204): (1) on bus-off set INIT - covered, the defect; (2) stop bus activity - not affected (CAN side goes to BUS_OFF independently); (3) recovery only after software request and 128 x 11 recessive - out of scope; (4) bo_cnt clamp / cfg_fix - out of scope; (5) counters zero at recovery end - out of scope. DEC-112 (init_bo_en/init_stp_en select the INIT load) - covered. REQ-PWR-001 "register writes to INIT shall have no effect until the request is withdrawn" - covered by the existing `wprot` hold (`i_init_hold_bus = clk_stop_req`), but the clock-stop INIT pulse itself has the same lost-load hole: newly found as part of this bug (same fix). |
| Similar-bug sweep | `similar` on hardware-load-versus-software-write priority (similar.txt): every `*_nxt = (w_we_x & |wmask) ? ... : (i_hw_we ? ...)` field of the generated CSR has software-over-hardware priority by construction (generator pattern, CSR_GENERATED.md). Fields whose hardware source is a one-clock pulse and whose loss matters: cfd_ctrl.INIT (this bug). The W1C raw/status registers were not re-checked field by field in phase A (their set/clear priority is a generator property, CSR_GENERATED.md). No new bug filed. |
| Change | Option A (recommended): make the INIT request a level in `m_canfd_safe` - a sticky flop `reg_init_req_bus` set by `o_init_set_bus` terms and cleared when cfd_ctrl.INIT is read back as 1 (new input `i_init_bus` from the CSR value, already available in top as `w_cfd_ctrl_init`), and drive the CSR hw write enable from `reg_init_req_bus | pulse`. Touches `m_canfd_safe.sv` (+1 flop, +1 input) and the port map in `m_canfd_top.sv:2421-2469`. Option B: regenerate the CSR with hardware-over-software priority for cfd_ctrl.INIT only (generator post-processing, CSR_GENERATED.md) - smaller logic but a hand change of generated code. |
| Touched signals | `o_init_set_bus` (safe.sv:226, top `w_init_set_bus` -> CSR `i_hw_we_cfd_ctrl`/hw data), `w_cfd_ctrl_init_nxt` (csr:2628-2629). |
| Side effects | Option A: INIT is set one clock later in the coincident case only; a software write that sets INIT = 0 after the hold is cleared behaves as today. The level must clear on INIT = 1, otherwise a software clear of INIT right after a bus-off is refused for ever. Risk medium (INIT is the central mode bit). |
| Behavior choices for the engineer | Option A (level request in safe, recommended) vs B (hardware-priority CSR field). |
| Documents | HDS 10.13 / DEC-112 text: "the hardware load is kept until INIT reads 1"; bug report Resolution. |
| Stimulus / oracle / coverage | `verification/tests/system/tb_sys_b4_cfg.sv` case B4-401: a cfd_ctrl write with INIT = 0 whose registered write enable is in the clock of the bus-off pulse (the TB checks the coincidence itself); oracle cfd_ctrl.INIT = 1. Suggested SVA: `w_event_bus[18] & init_bo_en |-> ##[1:4] cfd_ctrl.INIT`. |
| Testcases (<= 5) | 1 `tb_sys_b4_cfg` B4-401 (fail-before/pass-after); 2 `tb_sys_boff` (bus-off recovery, neighbour); 3 `tb_sys_safev` (stop reaction); 4 `tb_sys_clkstop` or the existing clock-stop test (clock-stop INIT path). |
| Lint configurations | `full`, `saf2`. |
| Files to change | `rtl/m_canfd_safe.sv` (B4), `rtl/m_canfd_top.sv` (B4, port map), or the CSR (option B, B4, combined regeneration). |

## Decision needed

Option A (level request in safe, recommended) vs B (hardware-priority CSR field).


## Decision

The engineer approved all recommendations on 2026-12-22 (Nguyen Quan, "Duyệt tất cả").
Chosen option (D1): option A, a level INIT request kept until `cfd_ctrl.init` reads 1.
Implementation note: The flop `reg_init_req_bus` is in `m_canfd_top` (process `p_ff_init_req`), not in `m_canfd_safe`: `m_canfd_safe` has no clock. The effect is the same.

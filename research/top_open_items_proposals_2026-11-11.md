# m_canfd_top: analysis of the open points and proposed fixes (2026-11-11, nothing applied)

Evidence: `rtl/m_canfd_pwr.sv`, `m_canfd_eml.sv`, `m_canfd_tt.sv`, `m_canfd_cdc.sv`, `m_canfd_rst.sv`, the top ports, REQ-PWR-001,
REQ-PWR-008, REQ-ERR-003, OP-007, IF-008 and the register block `rtl/csr/m_vlsit_csr_canfd.sv`.

## 0. Correction of two decisions of this session

DEC-110 added the CSR fields `cfd_ctrl.clk_stop_req` [18] and `cfd_ctrl.restart_req` [17]. Both were **not needed**:

| Field | Why it is redundant |
|---|---|
| `clk_stop_req` | The clock stop request is the **input pin `i_clk_stop_req` of the top** (IF-008, CLK-BUS, level, "held until `o_clk_stop_ack`"). The acknowledges are the top outputs `o_clk_stop_ack` (CLK-BUS) and `o_clkc_stop_ack` (CLK-CAN). A register field would add a second, software-driven request that the SoC power controller does not control. |
| `restart_req` | REQ-ERR-003 and OP-007: "recovery shall start only after software requests normal operation", i.e. after software **clears INIT** following a bus-off. So `u_eml.i_restart_req` = INIT cleared; there is no separate bit. |

**Proposal 0:** remove both fields from the workbook (`tools/workbook_cdc_fields.py`), generate the register block again (771 ports),
and drop them from the CMD word. `cfd_ctrl.init_bo_en` [19] stays. `cfd_pn_cfg.pnf_upd` stays.

## 1. Restart after bus-off (`u_eml.i_restart_req`)

`m_canfd_eml` uses `i_restart_req && o_bus_off` (a level) to start the recovery count, and `o_cfg_fix_event` when `bo_cnt` is below 128.
**Proposal 1:** change the leaf so that its input is the INIT level of the CAN domain (`i_init`, from `u_cdc.o_init_can`) and the
restart condition is `!i_init` inside the leaf. The top then needs no inverter (HIE-02). Test: bus-off with INIT = 1 does not start the count;
clearing INIT starts it. The rule `bo_cnt` clamp is unchanged.

## 2. Clock stop (REQ-PWR-001, REQ-PWR-008)

Required behavior: on the request the IP completes pending transmissions, waits for bus idle, **sets INIT**, then acknowledges. Today
`m_canfd_pwr` acknowledges only when INIT is already 1 and has no output that sets INIT, so a request on a running node is never granted.

**Proposal 2 (pin to leaf):**

1. `i_clk_stop_req` (CLK-BUS pin) is brought to CLK-CAN by a level synchronizer inside `m_canfd_cdc` (new port pair, not a CMD bit).
2. `m_canfd_pwr` gets a new output `o_init_set_clk` = request and bus idle and no frame active and no Tx pending (one pulse on the rising
   edge of that condition). The acknowledge logic stays.
3. The pulse crosses CAN to BUS as a new bit of the crossed event vector (or a dedicated event port) and enters `m_canfd_safe` next to the
   bus-off event, with its **own enable bit** `cfd_ctrl.init_clk_en` (reset 1), as the designer asked.
4. `o_clk_stop_ack` is CLK-BUS in the HDS: the CAN-domain acknowledge reaches the pin through a level synchronizer in `m_canfd_cdc`
   (a new port, because a top output cannot be driven from a bit of a vector without an assign). `o_clkc_stop_ack` stays direct.
5. "Register writes to INIT have no effect until the request is withdrawn" (REQ-PWR-001): `m_canfd_wprot` gets the synchronized request
   as an input and blocks a write that clears INIT while it is 1.

Cost: 3 leaves (`pwr`, `cdc`, `wprot`) plus `safe`, one workbook field. Alternative **2b**: keep the HDS text but state that INIT must be
set by software before the request (then the current `pwr` is correct); this removes REQ-PWR-001 "sets INIT" and the clock-stop source.

## 3. Commands that arrive as a pulse (sleep_req, wd_kick, gap_nig, gap_fgp)

| Command | Consumer behavior | Pulse is enough? |
|---|---|---|
| `sleep_req` | `u_pwr` goes to SLEEP_PEND only in NORMAL with no Tx pending and no TT active; otherwise the request is kept as a level and tried again | **No**: a pulse in another state is lost |
| `gap_nig`, `gap_fgp` | `u_tt` evaluates them only in the mode `tt_mode` = 3 and some states | **No** |
| `wd_kick` | restarts the watchdog counters in any state | Yes |

Also, for `rwi` fields the **hardware clear is missing** for `sleep_req`, `wd_kick`, `gap_nig`, `gap_fgp`, `wake_ack`, `sgt`, `ecs`: the bit stays 1,
so software cannot create a new rising edge.

**Proposal 3 (level plus acknowledge, one mechanism for all):** the command crosses as a **level** (two-flop synchronizer per bit, CSR keeps
the level), the consumer works on the level as it was written, and each consumer gives a one-clock `o_<cmd>_done` pulse when it has applied
the command. The done pulses cross CAN to BUS as one event word (`o_cmd_done_bus`) and become the `hw_we` of the CSR with `hw_wdata` = 0.

| Command | Consumer | Done condition | Leaf change |
|---|---|---|---|
| `sleep_req` | `u_pwr` | wake acknowledge consumed (text of the field) | new output |
| `wake_ack` | `u_pwr` | `i_wake_ack` consumed | new output (or reuse) |
| `wd_kick` | `u_tt` | kick applied | new output |
| `gap_nig`, `gap_fgp` | `u_tt` | gap entered or left | new outputs |
| `sgt`, `ecs` | `u_tt` | `o_tt_sgt_clear_can`, `o_tt_ecs_clear_can` exist | none (cross them back) |

Alternative **3b**: keep the pulse crossing and add an internal "pending" latch in `u_pwr` and `u_tt` (set by the pulse, cleared when applied);
the hardware clear then comes from a short pulse of the CSR side (`hw_we` one clock after the write). Smaller crossing, same leaf changes,
but the CSR bit clears before the command is applied, so `cfd_sts`/`slp_blk` is the only evidence of the result.

## 4. Hardware-load pairs and statuses of the remaining 102 CSR inputs

The name-similarity hints of the open-items report are wrong for several rows (for example `wake_ack` and `sleep_req` point at `u_txh.o_txe_ack_*`). The table is from the module outputs.

| Group | CSR inputs | Producer | Rule | Count |
|---|---|---|---|---|
| Tx buffers and Tx event | `txb_req`, `txb_cancel`, `txb_done`, `txb_cdone`, `txb_fail`, `txb_trtx.conf`, `txe_ack.ack_go` (`hw_we`, `hw_wdata`) | `u_txh.o_req_hw_*`, `o_cancel_hw_*`, `o_done_hw_*`, `o_cdone_hw_*`, `o_fail_hw_*`, `o_confirm_hw_*`, `o_txe_ack_hw_*` | same name, direct | 14 |
| Rx FIFO acknowledge | `rxf0_ack.ack_go`, `rxf1_ack.ack_go` | `u_rxh.o_cfd_rxf0_ack_clear`, `rxf1_ack_clear` | `hw_we` = clear, `hw_wdata` = 0 | 4 |
| Rx buffer new data | `rxb_nd0.newd`, `rxb_nd1.newd` | `u_rxh.o_cfd_rxb_nd0_set`, `nd1_set` (32 bits) | `hw_we` = set mask, `hw_wdata` = all ones | 4 |
| High-priority message | `hpm_sts.hp_vld` | `u_rxh.o_cfd_hpm_sts_hp_vld_set` | `hw_we` = set, `hw_wdata` = 1 | 2 |
| Time stamp and timeout counters | `ts_cnt.ts_val`, `tout_cnt.tout_val` | `u_ts.o_ts_count`, `o_tout_count` | same name | 2 |
| DMA status | `dma_sts.rx0/rx1/tx/txe` `_req` and `_fl` | `u_dma.o_req_status` and `o_flush` (4 bits, channel order rx0, rx1, tx, txe of the top DMA ports) | bit k per channel; `_req` from `o_req_status` or `o_req` to decide | 8 |
| TT miss maps | `ttb_miss`, `ttr_miss0`, `ttr_miss1` | `u_tt_miss.o_cfd_ttb_miss_*`, `o_cfd_ttr_miss0_*`, `o_cfd_ttr_miss1_*` | same name | 6 |
| Software reset | `srst.srst_busy`, `srst.soft_rst` | `u_rst.o_soft_rst_busy_bus`; clear = `o_soft_rst_done_bus`; also `u_rst.i_srst_req_bus` = `o_cfd_srst_soft_rst`, `i_tx_hsk_idle_bus` = `u_txh.o_idle_bus`, and the `i_srst_req_bus` of `u_rxh`, `u_txh`, `u_dma`, `u_irq` = `u_rst.o_soft_rst_pulse_bus` (the hint says `u_dma.o_req`) | by function | 3 + 7 |
| Safety flags | `saf_sts` 14 flags | `u_safe.o_fault_set_bus[13:0]`: `hw_we` = bit, `hw_wdata` = 1; bit order = CSR order (bit 0 `ram_cor` to bit 13 `san_err`), **to check against HDS 14.2.6** | per bit | 28 |
| Wake-up sources | `wksrc.slp_blk`, `src_wuf`, `src_trcv`, `src_bus` | `u_pwr.o_sleep_blocked`, `o_wake_src_*` (sticky levels, CAN) | needs a CAN to BUS level (sts bundle) and a mirror load: `hw_wdata` = level, `hw_we` = 1, so the flag follows the CAN flag and software W1C has no effect until the CAN flag clears at the wake acknowledge | 8 |
| `sts.cfg_fix` | `cfd_sts.cfg_fix` | event of `u_btl` (timing clamp) **and** of `u_eml` (`bo_cnt` clamp) | two events set one flag: needs an OR leaf or two flags | 1 |
| `ecnt.rp`, `sts.red_act`, `tt_sts.master_st`, `tt_gap.in_gap`, `sts.act` (2 bits), `rx_sts.ovr`, `srst` none, `feat0.data_max`, `saf_adr_err.addr` | | no producer or ambiguous (three fault-address sources) | decide | 9 |

Resolved by proposal without a design change: about 70 of 102 inputs. The rest need the decisions in section 5.

## 5. Decisions needed

1. Proposal 0 (remove `clk_stop_req` and `restart_req`): yes or no.
2. Proposal 1 (INIT level into `u_eml`): yes or no.
3. Clock stop: Proposal 2 (full REQ-PWR-001) or 2b (text change, INIT set by software first).
4. Commands: Proposal 3 (level plus done) or 3b (pending latch in the consumer).
5. `wksrc` flags: mirror load of the CAN level, or a set pulse per flag (new event crossing).
6. `cfd_sts.cfg_fix`: OR leaf, or two separate sticky flags.

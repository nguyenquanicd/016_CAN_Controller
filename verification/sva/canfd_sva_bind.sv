/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-23
 * Description  : Simulation checkers of HDS section 15.3 (BUG-420: SVA-006; BUG-421: SVA-001, 002, 004, 005, 008,
 *                009, 012, 013, 016, 017, 020, 022, 023, 024, 025, 029, 030; BUG-602, 2026-12-23: SVA-007, 015, 021,
 *                026, 027, 028; BUG-632 to BUG-637, 2026-12-28: SVA-031 to SVA-035), bound to the RTL with `bind`.
 *                Verification only: not in rtl/filelist.f, never synthesized. Every concurrent assertion is clocked
 *                by the clock of its domain and disabled during the reset of that domain, except the in-reset part
 *                of SVA-002 and the reset-release check of SVA-004, which are about the reset itself.
 *                Each assertion label holds its ID (a_sva_0nn_...) and its message starts with the ID. Each checker
 *                prints its hit counters at the end of the simulation ("SVA-COV <instance> <counter>=<n>") as the
 *                non-vacuity evidence.
 * Use          : append this file and --assert to the Verilator command of the system flow, for example
 *                python3 verification/env/run_system.py tb_sys_smoke <abs path>/verification/sva/canfd_sva_bind.sv --assert
 *                Optional: +define+CANFD_SVA_DMA_ENV=1 turns the DMA acknowledge-width check of SVA-025 (an
 *                obligation of the DMA controller, i.e. of the testbench) from a counter into an assertion.
 * Bind targets : m_canfd_top (SVA-002, 004, 006, 009, 016, 029, 030; top-level wires and the ports of u_safe and
 *                u_cdc only, no path into u_tt, u_tdc or u_dma), m_canfd_bsp (SVA-001/COV-001, 020, 022),
 *                m_canfd_btl (SVA-012, 013), m_canfd_rxh (SVA-017), m_canfd_txh (SVA-005), m_canfd_dma (SVA-008,
 *                025), m_canfd_tt (SVA-023, 024); BUG-602: m_canfd_eml (SVA-007), m_canfd_bsp (SVA-021),
 *                m_canfd_top (SVA-015, 026 on the pins o_can_tx / o_can_tx_b, with the state registers of u_bsp and
 *                u_pwr), m_canfd_pwr (SVA-027, 028); BUG-605: m_canfd_mram (SVA-003), m_canfd_txh (SVA-018 and the Tx
 *                words of REQ-MSG-021), m_canfd_bsp (Rx words of REQ-MSG-021).
 *                Internal (non-port) signals the BUG-602 checkers depend on: m_canfd_top w_rst_n_can, w_tx_point,
 *                w_init_eff_can, w_ready_can, w_bus_off, w_cfg_can[6] (mon), w_cfg_can[10] (rest), w_pwr_silent,
 *                w_frame_active, u_bsp.reg_fsm_bsp_current_state, u_pwr.reg_fsm_pwr_current_state; m_canfd_bsp
 *                w_rx_wire_bit, reg_dom_count; m_canfd_pwr reg_fsm_pwr_current_state (m_canfd_eml: ports only).
 *                Verilator runs the final block of only one instance of a bound checker, so the BUG-602 checkers
 *                also print one "SVA-HIT <instance> <event>" line for each rare antecedent event (per node evidence).
 * Not covered, or only partly covered (simulation cannot express the full HDS row):
 *  - SVA-001: checked on the bit stream that the frame engine sends to the pin (o_can_tx_nxt of m_canfd_bsp, the
 *    pin before the internal-loopback OR), from the own SOF to the last CRC bit (Classic: including the stuff bit
 *    after the CRC), only while the node is the transmitter. A receiver does not drive the stuffed stream.
 *    COV-001 counts the transmitted frame types; it is a counter, not a closed coverage model.
 *  - SVA-002: in reset: from the second CAN clock edge (a two-state simulator applies the asynchronous reset of the
 *    flip-flops only at the first edge). "INIT" is the CAN-domain INIT (w_init_eff_can), checked from the clock after it is sampled (the pin
 *    flop needs one clock); the BUS-domain register cfd_ctrl.init reaches the CAN domain through the INIT crossing.
 *  - SVA-004: "no output is X" cannot be checked with Verilator (two-state); it needs a four-state simulator.
 *    Checked: INIT = 1, pins recessive, DMA/RAM/wake/interrupt/safety outputs low and TEC = REC = 0 at the reset
 *    release of each domain.
 *  - SVA-005: no reference model of the full Tx handler; checked at each normal selection with ID priority
 *    (prio_mode = 0), outside TT, against the cached and requested dedicated or queue buffers without
 *    trigger-transmit bit: no eligible buffer has a lower arbitration key, equal keys pick the lower index; with
 *    cfd_txp_cfg.exp_en = 1 (reset value) and dedicated buffers, an eligible buffer 0 is selected first. FIFO order (oldest request), the priority-field mode and the 10.12.5 commit timing are not checked.
 *  - SVA-006: the BUS-to-CAN configuration copy w_cfg_can of m_canfd_top. Other quasi-static configuration that
 *    crosses through other structures (command bundle, CSR synchronizers) is not covered.
 *  - SVA-008/025: checked at the m_canfd_dma ports with an independent snapshot of the request-time status. The
 *    four-phase level mode (PARA_CANFD_DMA_HS = 1) is not built by any system test (can_node keeps the default 0).
 *    The one-clock acknowledge of the pulse mode is an obligation of the DMA controller; the system tests drive a
 *    10- to 20-clock acknowledge, so it is counted (cnt_025_ack_wide) and asserted only with CANFD_SVA_DMA_ENV.
 *    "No fall without acknowledge" accepts the acknowledge in the clock after the fall as well, because a testbench
 *    that drives i_ack exactly at a BUS clock edge is seen by the RTL one clock before the sampled assertion values.
 *  - SVA-009: checked from the fault event (o_fault_set_bus of m_canfd_safe) and from the synchronized injection pin
 *    to the flag of cfd_saf_sts (one BUS clock), and no flag without an event. The detection of each mechanism (fault
 *    to event) has no generic oracle; the CAN-domain local reaction is checked by SVA-030.
 *  - SVA-012: checked at the end of every bit cell that stays in one phase (no BRS / CRC-delimiter / error switch
 *    inside it) and only for a configuration inside the documented ranges (no clamp, cfg_valid).
 *  - SVA-013: checked on the BTL lengths and position counter (no SEG1 lengthening while tx_dom, no change of the
 *    cell timing while no_resync).
 *  - SVA-016: cfd_srst busy lasts about three BUS clocks (shorter than one CAN clock), so the check uses a BUS-domain
 *    window from the clock before busy rises to 8 BUS clocks after it falls. TEC, REC and o_can_tx/o_can_tx_b must
 *    be equal at both ends when the frame engine was idle during the whole window; with a frame on the bus they may
 *    legally change by protocol, then only "no counter cleared to 0 inside the window (bus-off excepted)" is
 *    checked. Configuration: the BUS-domain bundle into the CDC (u_cdc.i_cfg_bus) and cfd_ctrl.init, when no APB
 *    write other than cfd_srst falls in the window. The soft reset reaches only BUS-domain blocks in this RTL.
 *  - SVA-017: the generation number is checked as "even (complete) in the final word 1 of a committed element";
 *    the RAM content itself is not modelled.
 *  - SVA-020: the causes are classified on the sampled bus bits of m_canfd_bsp; restricted operation and INIT are
 *    excluded; the overload of a transmitter at the last EOF bit is not required by REQ-FUNC-018.
 *  - SVA-022: the Tx_Enable window is taken from the TT interface of the frame engine (TT start permission and the
 *    32-bit window sequence tag of CDC-013/016); there is no independent TT reference model.
 *  - SVA-023/024: checked inside m_canfd_tt on its schedule state; the reference message is recognised by the
 *    identifier without the three priority bits (a superset), so the "valid" qualification is not re-checked.
 *  - SVA-029: build from the PARA_CANFD_SAF_* parameters of m_canfd_top (explicit OR level preset AND feature),
 *    run-time enable from the cfd_saf_ctrl enables / auto mask; injection may set any built flag (REQ-SAFE-005).
 *    o_saf_err is the OR of the flags and the new BUS events (HDS 18, line "o_saf_err_bus is the OR ..."), registered
 *    since BUG-419 (one BUS clock later), so it is checked low only when no flag is set and no event is pending in
 *    this and the previous clock, and high in the clock after a flag is set.
 *  - SVA-030: "also with the BUS clock stopped" is not distinguished (no test signal for it in the CAN domain).
 *  - SVA-007: checked on the outputs of m_canfd_eml (warning 96, passive 128, bus-off 256 written here, not taken
 *    from the RTL constants); the error-passive flag stays 1 in bus-off (the REQ-ERR-002 text allows both). The
 *    counter increments themselves (rules 1-12) are TEST-040, not this row.
 *  - SVA-015: INIT (and a CAN domain that is not ready) is checked from the next clock (DEC-161); bus integration
 *    (state INTEG), bus-off (o_bus_off), bus monitoring, sleep/wake-up (silent power state), the suspend
 *    transmission (state SUSP) and restricted operation (outside the ACK slot) from the first transmit point after
 *    the condition became true (DEC-175: the bit already on the pin is completed). The other "do not transmit" cases
 *    of HDS 10.8.1 (lost arbitration, no request, TT window, locked configuration, rejected timing) are not in the row.
 *  - SVA-021: checked inside m_canfd_bsp against an independent run counter of dominant sample points; when dom_lim
 *    changes inside a run the count of that run is kept (as the RTL does), dom_lim = 0 clears it.
 *  - SVA-026: the HDS row says "from INIT"; since DEC-138 the sleep does not set INIT, so the window is taken from
 *    REQ-PWR-007: from the entry of the state SLEEP through WAKE_PEND and RESTART until NORMAL (RESTART ends only on
 *    bus idle, i.e. after the bus integration). A wake-up in SLEEP_PEND (no sleep entry) is not in the window; it is
 *    counted (026_wake_from_sleep_pend). The "no store" part of REQ-PWR-007 is checked on the Rx valid of the frame
 *    engine; "no error flag / no ACK" follows from the recessive pins.
 *  - SVA-027/028: checked at the m_canfd_pwr ports in the CAN domain (i_wake_ack is the acknowledge after its crossing,
 *    i_clk_stop_req the synchronized request, i_pn_on already gated with PARA_CANFD_PN_EN). "o_clkc_stop_ack holds
 *    while i_clk_can is stopped" cannot be observed in simulation with a running checker clock.
 *  - SVA-031: a rise is accepted up to eight BUS clocks after the write; the hardware clear itself is not judged.
 *  - SVA-032: only an INIT that software wrote; the end of the wait is checked by tb_sys_ctlbug, not by the rule. The
 *    counter 032_init_in_frame_states tells in how many frame fields an INIT was requested.
 *  - SVA-035: counts the overload frames that start from a recessive bit in the intermission (own request).
 */
`timescale 1ns/1ps

// =====================================================================================================================
// m_canfd_top: SVA-002, 004, 006, 009, 016, 029, 030
// =====================================================================================================================
module canfd_sva_top #(
  parameter int CFG_W = 306,
  parameter logic [31:0] SAF_LEVEL = 0, SAF_RAM_EN = 0, SAF_WDT_EN = 0, SAF_REG_EN = 0, SAF_LOCK_EN = 0,
  parameter logic [31:0] SAF_CLK_EN = 0, SAF_CNT_EN = 0, SAF_FSM_EN = 0, SAF_E2E_EN = 0, SAF_TXC_EN = 0,
  parameter logic [31:0] SAF_TRG_EN = 0, SAF_DMA_EN = 0, SAF_INJ_EN = 0, SAF_DUP_EN = 0, SAF_SAN_EN = 0,
  parameter logic [31:0] SAF_AUTO_MASK = 0, TT_EN = 0, DMA_EN = 0
) (
  input logic             clk_can, clk_bus,
  input logic             rst_n_can_pin, rst_n_bus_pin,   // reset inputs of the IP
  input logic             rst_n_can, rst_n_bus,           // synchronized domain resets
  input logic             ready_can,
  input logic             init_can, init_eff_can, local_stop, init_set_can,
  input logic [CFG_W-1:0] cfg_can,
  input logic [CFG_W-1:0] cfg_bus,
  input logic             ctrl_init_bus,
  input logic             can_tx, can_tx_b,
  input logic             dma_req_rx0, dma_req_rx1, dma_req_tx, dma_req_txe, mram_req, wake_req, saf_err,
  input logic             irq_0, irq_1,
  input logic [8:0]       tec,
  input logic [7:0]       rec,
  input logic             bus_off, bus_idle,
  input logic             srst_busy,
  input logic             apb_psel, apb_penable, apb_pwrite,
  input logic [15:0]      apb_paddr,
  input logic [13:0]      saf_sts, fault_set, inj_field,
  input logic             inj_pin,
  input logic [12:0]      run_en_bus,
  input logic             auto_off_bus
);
  // ---- build mask of the safety mechanisms (REQ-SAFE-004): explicit OR (level preset AND feature)
  localparam logic [13:0] EXPLICIT = {SAF_SAN_EN[0], SAF_DUP_EN[0], SAF_INJ_EN[0], SAF_DMA_EN[0], SAF_TRG_EN[0],
                                      SAF_TXC_EN[0], SAF_E2E_EN[0], SAF_FSM_EN[0], SAF_CNT_EN[0], SAF_CLK_EN[0],
                                      SAF_LOCK_EN[0], SAF_REG_EN[0], SAF_WDT_EN[0], SAF_RAM_EN[0]};
  localparam logic [13:0] PRESET   = (SAF_LEVEL == 1) ? 14'h080F : ((SAF_LEVEL == 2) ? 14'h2FFF : 14'h0000);
  localparam logic [13:0] FEATURE  = {3'b111, DMA_EN[0], TT_EN[0], 9'h1FF};
  localparam logic [13:0] BUILD    = EXPLICIT | (PRESET & FEATURE);     // mechanism order RAM..SAN (bit 0..13)
  // mechanism of each flag of cfd_saf_sts (bit 0 ram_cor .. 13 san_err)
  localparam int FLAG_MECH [14] = '{0, 0, 1, 2, 4, 5, 6, 7, 3, 8, 9, 10, 12, 13};
  // run-time enable bit of cfd_saf_ctrl (port order of i_saf_run_en_bus) of each flag
  localparam int FLAG_RUN  [14] = '{0, 0, 1, 2, 4, 5, 6, 7, 3, 8, 9, 10, 11, 12};

  logic [13:0] flag_built, flag_en;
  always_comb begin
    for (int b = 0; b < 14; b++) begin
      flag_built[b] = BUILD[FLAG_MECH[b]];
      flag_en[b]    = BUILD[FLAG_MECH[b]] & (run_en_bus[FLAG_RUN[b]] | (SAF_AUTO_MASK[FLAG_MECH[b]] & ~auto_off_bus));
    end
  end
  wire [13:0] inj_set = (inj_pin & BUILD[11]) ? (inj_field & flag_built) : 14'd0;

  // ---- APB write history (BUS clocks since the last write, saturating)
  logic [3:0] wr_age, ctrl_wr_age, cfg_wr_age;
  wire apb_wr = apb_psel & apb_pwrite;
  wire apb_wr_cfg = apb_wr && (apb_paddr != 16'h007C);   // any write except cfd_srst
  always_ff @(posedge clk_bus or negedge rst_n_bus) begin
    if (!rst_n_bus) begin wr_age <= 4'hF; ctrl_wr_age <= 4'hF; cfg_wr_age <= 4'hF; end
    else begin
      wr_age      <= apb_wr ? 4'd0 : ((wr_age == 4'hF) ? wr_age : wr_age + 4'd1);
      cfg_wr_age  <= apb_wr_cfg ? 4'd0 : ((cfg_wr_age == 4'hF) ? cfg_wr_age : cfg_wr_age + 4'd1);
      ctrl_wr_age <= (apb_wr && (apb_paddr == 16'h0010)) ? 4'd0 :
                     ((ctrl_wr_age == 4'hF) ? ctrl_wr_age : ctrl_wr_age + 4'd1);
    end
  end

  // ---- SVA-030 event window: CAN clocks since the last CAN-domain stop reaction (0 = none, saturates at 7)
  logic [2:0] ev_cnt;
  logic       ev_init_seen;
  always_ff @(posedge clk_can or negedge rst_n_can) begin
    if (!rst_n_can) begin ev_cnt <= 3'd0; ev_init_seen <= 1'b0; end
    else if (init_set_can) begin ev_cnt <= 3'd1; ev_init_seen <= 1'b0; end
    else if (ev_cnt != 3'd0) begin
      ev_cnt <= (ev_cnt == 3'd7) ? ev_cnt : ev_cnt + 3'd1;
      if (init_eff_can) ev_init_seen <= 1'b1;
    end
  end

  // ===================================================================================================================
  // SVA-002 (REQ-IF-005): o_can_tx and o_can_tx_b recessive in reset and while INIT = 1
  // A two-state simulator starts with the reset already low, so the asynchronous reset branch of the flip-flops runs
  // only at the first CAN clock edge; the check starts at the second edge (clk_can_seen).
  logic clk_can_seen = 1'b0;
  always_ff @(posedge clk_can) clk_can_seen <= 1'b1;
  a_sva_002_rec_in_reset: assert property (@(posedge clk_can) (clk_can_seen && (!rst_n_can_pin || !rst_n_can))
      |-> (can_tx && can_tx_b))
    else $error("SVA-002: o_can_tx/o_can_tx_b dominant during the CAN reset");
  a_sva_002_rec_in_init: assert property (@(posedge clk_can) disable iff (!rst_n_can)
      $past(init_eff_can) |-> (can_tx && can_tx_b))
    else $error("SVA-002: o_can_tx/o_can_tx_b dominant while the CAN-domain INIT is 1");

  // SVA-004 (REQ-RESET-001): after the reset release INIT is 1 and the outputs are inactive (X check: see header)
  a_sva_004_bus_release: assert property (@(posedge clk_bus) (rst_n_bus && !$past(rst_n_bus)) |->
      (ctrl_init_bus && !dma_req_rx0 && !dma_req_rx1 && !dma_req_tx && !dma_req_txe && !mram_req && !wake_req &&
       !saf_err && !irq_0 && !irq_1))
    else $error("SVA-004: BUS-domain reset release with INIT=%0b or an active output", ctrl_init_bus);
  a_sva_004_can_release: assert property (@(posedge clk_can) disable iff (!rst_n_can)
      (ready_can && !$past(ready_can)) |-> (init_eff_can && can_tx && can_tx_b && (tec == 9'd0) && (rec == 8'd0)))
    else $error("SVA-004: CAN domain ready with INIT=%0b tx=%0b%0b TEC=%0d REC=%0d", init_eff_can, can_tx, can_tx_b, tec, rec);

  // SVA-006 (REQ-CLK-002, BUG-420): the configuration copy of the CAN domain does not change while INIT is 0.
  // Sampled form: at every CAN clock where INIT is 0 the copy equals the copy of the previous clock.
  a_sva_006_cfg_stable: assert property (@(posedge clk_can) disable iff (!rst_n_can) !init_can |-> $stable(cfg_can))
    else $error("SVA-006: w_cfg_can changed while the CAN-domain INIT is 0");
  // Clock where INIT changes: the copy is replaced only while the CAN domain was already in INIT in the previous
  // clock, so that no CAN clock sees INIT = 0 with the old copy right before a new copy is taken.
  a_sva_006_cfg_swap_in_init: assert property (@(posedge clk_can) disable iff (!rst_n_can)
      $changed(cfg_can) |-> ($past(init_can) && init_can))
    else $error("SVA-006: w_cfg_can replaced at a clock edge where the CAN-domain INIT was 0 before or after");

  // SVA-009 (REQ-SAFE-005): a fault event or an injection sets its flag at the next BUS clock; no flag without one
  for (genvar b = 0; b < 14; b++) begin : g_flag
    a_sva_009_event_to_flag: assert property (@(posedge clk_bus) disable iff (!rst_n_bus) fault_set[b] |=> saf_sts[b])
      else $error("SVA-009: fault event of flag %0d not latched in cfd_saf_sts at the next BUS clock", b);
    a_sva_009_inj_to_flag: assert property (@(posedge clk_bus) disable iff (!rst_n_bus) inj_set[b] |=> saf_sts[b])
      else $error("SVA-009: injection of built flag %0d not latched at the next BUS clock", b);
    a_sva_009_no_flag_wo_fault: assert property (@(posedge clk_bus) disable iff (!rst_n_bus)
        $rose(saf_sts[b]) |-> $past(fault_set[b]))
      else $error("SVA-009: flag %0d of cfd_saf_sts rose without a fault event", b);
    // SVA-029 (REQ-SAFE-004/005): a flag of a mechanism that is not built, or not enabled and not injected, never rises
    a_sva_029_flag_built: assert property (@(posedge clk_bus) disable iff (!rst_n_bus) $rose(saf_sts[b]) |-> flag_built[b])
      else $error("SVA-029: flag %0d rose but its mechanism is not built", b);
    a_sva_029_flag_enabled: assert property (@(posedge clk_bus) disable iff (!rst_n_bus)
        $rose(saf_sts[b]) |-> $past(flag_en[b] | inj_set[b]))
      else $error("SVA-029: flag %0d rose while its mechanism is not enabled and not injected", b);
  end
  // o_saf_err is a register output since BUG-419 (2026-12-22): it shows the flags and events of the previous BUS clock
  a_sva_029_saf_err_low: assert property (@(posedge clk_bus) disable iff (!rst_n_bus)
      ((saf_sts == 14'd0) && (fault_set == 14'd0) && ($past(saf_sts) == 14'd0) && ($past(fault_set) == 14'd0)) |-> !saf_err)
    else $error("SVA-029: o_saf_err high with no flag set and no fault event");
  a_sva_029_saf_err_high: assert property (@(posedge clk_bus) disable iff (!rst_n_bus) ($past(saf_sts) != 14'd0) |-> saf_err)
    else $error("SVA-029: o_saf_err low while a flag of cfd_saf_sts was set in the previous BUS clock");

  // SVA-016 (REQ-RESET-003): the soft reset keeps the configuration, the error counters and o_can_tx.
  // cfd_srst busy is short (three BUS clocks on an idle node), so the check works on a window in the BUS domain: the
  // state of the BUS clock before busy rises is kept and compared 8 BUS clocks (3 CAN clocks) after busy falls.
  logic [CFG_W-1:0] s16_cfg, p16_cfg;
  logic [8:0]       s16_tec, p16_tec;
  logic [7:0]       s16_rec, p16_rec;
  logic             s16_init, p16_init, s16_tx, p16_tx, s16_txb, p16_txb, p16_idle, p16_boff;
  logic             w16_act, w16_idle, w16_wr, w16_boff;
  logic [3:0]       w16_after;
  always_ff @(posedge clk_bus or negedge rst_n_bus) begin
    if (!rst_n_bus) begin
      w16_act <= 1'b0; w16_after <= '0; w16_idle <= 1'b0; w16_wr <= 1'b0; w16_boff <= 1'b0;
      p16_cfg <= '0; p16_tec <= '0; p16_rec <= '0; p16_init <= 1'b0; p16_tx <= 1'b1; p16_txb <= 1'b1;
      p16_idle <= 1'b0; p16_boff <= 1'b0;
      s16_cfg <= '0; s16_tec <= '0; s16_rec <= '0; s16_init <= 1'b0; s16_tx <= 1'b1; s16_txb <= 1'b1;
    end else begin
      p16_cfg <= cfg_bus; p16_tec <= tec; p16_rec <= rec; p16_init <= ctrl_init_bus; p16_tx <= can_tx;
      p16_txb <= can_tx_b; p16_idle <= bus_idle; p16_boff <= bus_off;
      if (srst_busy && !w16_act) begin
        w16_act <= 1'b1; w16_after <= '0;
        s16_cfg <= p16_cfg; s16_tec <= p16_tec; s16_rec <= p16_rec; s16_init <= p16_init; s16_tx <= p16_tx;
        s16_txb <= p16_txb;
        w16_idle <= p16_idle && bus_idle; w16_wr <= (cfg_wr_age <= 4'd4); w16_boff <= p16_boff || bus_off;
      end else if (w16_act) begin
        w16_idle <= w16_idle && bus_idle; w16_wr <= w16_wr || apb_wr_cfg; w16_boff <= w16_boff || bus_off;
        if (w16_after == 4'd8) w16_act <= 1'b0;
        else if (!srst_busy) w16_after <= w16_after + 4'd1;
      end
    end
  end
  wire chk16 = w16_act && (w16_after == 4'd8);
  a_sva_016_cfg_kept: assert property (@(posedge clk_bus) disable iff (!rst_n_bus)
      (chk16 && !w16_wr) |-> ((cfg_bus == s16_cfg) && (ctrl_init_bus == s16_init)))
    else $error("SVA-016: configuration bundle or cfd_ctrl.init changed across the soft reset without an APB write");
  a_sva_016_idle_stable: assert property (@(posedge clk_bus) disable iff (!rst_n_bus)
      (chk16 && w16_idle) |-> ((tec == s16_tec) && (rec == s16_rec) && (can_tx == s16_tx) && (can_tx_b == s16_txb)))
    else $error("SVA-016: TEC/REC or the pins changed across the soft reset on an idle bus (TEC %0d->%0d REC %0d->%0d)",
                s16_tec, tec, s16_rec, rec);
  a_sva_016_cnt_not_cleared: assert property (@(posedge clk_bus) disable iff (!rst_n_bus)
      (w16_act && !bus_off && !p16_boff) |-> !(((tec == 9'd0) && (p16_tec > 9'd1)) || ((rec == 8'd0) && (p16_rec > 8'd1))))
    else $error("SVA-016: an error counter was cleared inside the soft-reset window (TEC %0d->%0d REC %0d->%0d)",
                p16_tec, tec, p16_rec, rec);

  // SVA-030 (REQ-SAFE-006): CAN-domain stop reaction
  a_sva_030_init_3clk: assert property (@(posedge clk_can) disable iff (!rst_n_can)
      (ev_cnt == 3'd3) |-> (ev_init_seen || init_eff_can))
    else $error("SVA-030: w_init_eff_can not high within 3 CAN clocks of the stop reaction");
  a_sva_030_pins_4clk: assert property (@(posedge clk_can) disable iff (!rst_n_can)
      ((ev_cnt >= 3'd4) && (ev_cnt <= 3'd6) && init_eff_can && $past(init_eff_can)) |-> (can_tx && can_tx_b))
    else $error("SVA-030: pins not recessive 4 CAN clocks after the stop reaction");
  a_sva_030_release: assert property (@(posedge clk_can) disable iff (!rst_n_can)
      $fell(local_stop) |-> (init_can && init_eff_can))
    else $error("SVA-030: local stop released before the BUS-domain INIT reached the CAN domain");
  a_sva_030_init_sw_clear: assert property (@(posedge clk_bus) disable iff (!rst_n_bus)
      $fell(ctrl_init_bus) |-> (ctrl_wr_age <= 4'd8))
    else $error("SVA-030: cfd_ctrl.init fell without a software write of cfd_ctrl");

  // ---- non-vacuity counters
  int unsigned cnt_002_init = 0, cnt_004_bus = 0, cnt_004_can = 0, cnt_006_init0 = 0, cnt_006_swap = 0, cnt_006_pulse = 0,
               cnt_009_ev = 0, cnt_009_inj = 0, cnt_029_rise = 0, cnt_016_busy = 0, cnt_016_idle = 0, cnt_016_win = 0, cnt_016_cnt = 0,
               cnt_030_ev = 0, cnt_030_rel = 0, cnt_030_swclr = 0;
  logic             init_can_q = 1'b0, init_can_qq = 1'b0, init_eff_q = 1'b0, ready_q = 1'b0, local_stop_q = 1'b0, rst_bus_q = 1'b0, ctrl_init_q = 1'b0;
  logic [CFG_W-1:0] cfg_can_q = '0;
  logic [13:0]      saf_sts_q = '0;
  always_ff @(posedge clk_can) begin
    init_can_q <= init_can; init_can_qq <= init_can_q; init_eff_q <= init_eff_can; ready_q <= ready_can; local_stop_q <= local_stop; cfg_can_q <= cfg_can;
    if (rst_n_can) begin
      if (init_eff_q) cnt_002_init <= cnt_002_init + 1;
      if (ready_can && !ready_q) cnt_004_can <= cnt_004_can + 1;
      if (!init_can) cnt_006_init0 <= cnt_006_init0 + 1;
      if (cfg_can != cfg_can_q) cnt_006_swap <= cnt_006_swap + 1;
      // CAN-domain INIT low for exactly one clock between two INIT = 1 clocks (glitch at the INIT fall)
      if (init_can && !init_can_q && init_can_qq) cnt_006_pulse <= cnt_006_pulse + 1;
      if (init_set_can) cnt_030_ev <= cnt_030_ev + 1;
      if (local_stop_q && !local_stop) cnt_030_rel <= cnt_030_rel + 1;
    end
  end
  always_ff @(posedge clk_bus) begin
    rst_bus_q <= rst_n_bus; saf_sts_q <= saf_sts; ctrl_init_q <= ctrl_init_bus;
    if (rst_n_bus) begin
      if (!rst_bus_q) cnt_004_bus <= cnt_004_bus + 1;
      if (|fault_set) cnt_009_ev <= cnt_009_ev + 1;
      if (|inj_set) cnt_009_inj <= cnt_009_inj + 1;
      if (|(saf_sts & ~saf_sts_q)) cnt_029_rise <= cnt_029_rise + 1;
      if (srst_busy) cnt_016_busy <= cnt_016_busy + 1;
      if (chk16) cnt_016_win <= cnt_016_win + 1;
      if (chk16 && w16_idle) cnt_016_idle <= cnt_016_idle + 1;
      if (chk16 && ((s16_tec != 9'd0) || (s16_rec != 8'd0))) cnt_016_cnt <= cnt_016_cnt + 1;
      if (ctrl_init_q && !ctrl_init_bus) cnt_030_swclr <= cnt_030_swclr + 1;
    end
  end
  final $display("SVA-COV %m 002_init=%0d 004_bus=%0d 004_can=%0d 006_init0=%0d 006_swap=%0d 006_init0_1clk_pulse=%0d 009_ev=%0d 009_inj=%0d 029_rise=%0d 016_busy_clk=%0d 016_windows=%0d 016_idle_windows=%0d 016_windows_cnt_nonzero=%0d 030_ev=%0d 030_rel=%0d 030_swclr=%0d",
                 cnt_002_init, cnt_004_bus, cnt_004_can, cnt_006_init0, cnt_006_swap, cnt_006_pulse, cnt_009_ev, cnt_009_inj,
                 cnt_029_rise, cnt_016_busy, cnt_016_win, cnt_016_idle, cnt_016_cnt, cnt_030_ev, cnt_030_rel, cnt_030_swclr);
endmodule

// =====================================================================================================================
// m_canfd_bsp: SVA-001 / COV-001, SVA-020, SVA-022
// =====================================================================================================================
module canfd_sva_bsp (
  input logic        clk, rst_n,
  input logic        tx_point, sample, init, ready, rest, timing_valid, ovl_en, rx_full, tx_permit,
  input logic [4:0]  st, st_nxt,
  input logic        tx_role, tx_start, tx_join, tx_bit_nxt, tx_dyn_stuff, frame_fd, frame_niso,
  input logic        tx_xtd, tx_rtr, tx_fd, tx_brs,
  input logic        frame_step, wire_bit, err_detect,
  input logic [3:0]  interm_count, err_del_count,
  input logic [9:0]  field_idx,
  input logic        trig_valid, owner_tt,
  input logic [31:0] trig_seq, tt_seq
);
  localparam logic [4:0] S_IDLE = 5'd1, S_SOF = 5'd2, S_DATA = 5'd14, S_CRC = 5'd18, S_CRC_DEL = 5'd19,
                         S_ACK = 5'd21, S_EOF = 5'd23, S_INTERM = 5'd24, S_ERR_DEL = 5'd27, S_OVL = 5'd28;

  // ---- SVA-001: run length of the transmitted stuffed stream
  logic       act, last, crcdel_done;
  logic [2:0] run;
  wire in_region = (st >= S_SOF) && (st <= S_CRC);
  wire classic_crcdel = (st == S_CRC_DEL) && !(frame_fd && !frame_niso) && !crcdel_done;
  wire six = act && tx_point && !init && ready && tx_role && (in_region || classic_crcdel) &&
             (tx_bit_nxt == last) && (run == 3'd5);
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin act <= 1'b0; last <= 1'b1; run <= 3'd0; crcdel_done <= 1'b0; end
    else if (init || !ready) begin act <= 1'b0; end
    else if (tx_join) begin act <= 1'b1; last <= 1'b0; run <= 3'd1; crcdel_done <= 1'b0; end
    else if (tx_point) begin
      if (tx_start) begin act <= 1'b1; last <= 1'b0; run <= 3'd1; crcdel_done <= 1'b0; end
      else if (act && tx_role && (in_region || classic_crcdel)) begin
        last <= tx_bit_nxt;
        run  <= (tx_bit_nxt == last) ? ((run == 3'd7) ? run : run + 3'd1) : 3'd1;
        if (st == S_CRC_DEL) crcdel_done <= 1'b1;
      end else act <= 1'b0;
    end
  end
  a_sva_001_no_six_equal: assert property (@(posedge clk) disable iff (!rst_n) !six)
    else $error("SVA-001: sixth consecutive equal bit %0b sent in the stuffed region (state %0d)", tx_bit_nxt, st);

  // ---- SVA-020: overload causes (REQ-FUNC-018)
  wire c_interm = (st == S_INTERM) && sample && !wire_bit && (interm_count < 4'd2);
  wire c_eof    = (st == S_EOF) && sample && !wire_bit && (field_idx == 10'd6) && !tx_role;
  wire c_errdel = (st == S_ERR_DEL) && sample && !wire_bit && (err_del_count == 4'd7);
  // BUG-638: the flag of a requested overload is the first intermission bit, so the state changes before its transmit point
  logic pre_tx = 0;
  always_ff @(posedge clk) pre_tx <= (st != S_INTERM) || (pre_tx && !tx_point && !sample);
  wire c_llc    = (st == S_INTERM) && pre_tx && !tx_point && ovl_en && rx_full;
  wire ovl_entry = (st != S_OVL) && (st_nxt == S_OVL);
  wire normal = !init && ready && timing_valid && !rest && !err_detect;
  logic [2:0] llc_cnt;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) llc_cnt <= 3'd0;
    else if ((st == S_SOF) || ((st == S_IDLE) && !rx_full)) llc_cnt <= 3'd0;
    else if (ovl_entry && c_llc && !(c_interm || c_eof || c_errdel)) llc_cnt <= llc_cnt + 3'd1;
  end
  a_sva_020_cause: assert property (@(posedge clk) disable iff (!rst_n) ovl_entry |-> (c_interm || c_eof || c_errdel || c_llc))
    else $error("SVA-020: overload frame started without a reactive or LLC cause (state %0d)", st);
  a_sva_020_llc_max2: assert property (@(posedge clk) disable iff (!rst_n)
      (ovl_entry && c_llc && !(c_interm || c_eof || c_errdel)) |-> (llc_cnt < 3'd2))
    else $error("SVA-020: more than two consecutive LLC-requested overload frames");
  a_sva_020_reactive_interm: assert property (@(posedge clk) disable iff (!rst_n)
      (c_interm && frame_step && normal) |=> (st == S_OVL))
    else $error("SVA-020: no overload after a dominant bit in the first two intermission bits");
  a_sva_020_reactive_errdel: assert property (@(posedge clk) disable iff (!rst_n)
      (c_errdel && normal) |=> (st == S_OVL))
    else $error("SVA-020: no overload after a dominant bit at the last delimiter bit");
  a_sva_020_reactive_eof: assert property (@(posedge clk) disable iff (!rst_n)
      (c_eof && frame_step && normal) |=> (st == S_OVL))
    else $error("SVA-020: no overload after a receiver sampled dominant at the last EOF bit");

  // ---- SVA-022: a trigger-tagged frame starts only in the Tx_Enable window of its trigger (reference excepted)
  a_sva_022_tt_window: assert property (@(posedge clk) disable iff (!rst_n)
      ((tx_start || tx_join) && trig_valid && !owner_tt) |-> (tx_permit && (tt_seq == trig_seq)))
    else $error("SVA-022: tagged frame started outside its Tx_Enable window (seq %0d, open %0d, permit %0b)", trig_seq, tt_seq, tx_permit);

  // ---- counters (COV-001 frame types, SVA-020 causes, SVA-022 tagged starts)
  int unsigned cnt_001_bits = 0, cnt_001_run5 = 0, cnt_020_interm = 0, cnt_020_errdel = 0, cnt_020_eof = 0,
               cnt_020_llc = 0, cnt_022_tagged = 0;
  int unsigned cnt_cov001 [16] = '{default: 0};
  always_ff @(posedge clk) if (rst_n) begin
    if (act && tx_point && tx_role && in_region) cnt_001_bits <= cnt_001_bits + 1;
    if (act && tx_point && tx_role && in_region && (run == 3'd5)) cnt_001_run5 <= cnt_001_run5 + 1;
    if (tx_point && tx_start) cnt_cov001[{tx_xtd, tx_rtr, tx_fd, tx_brs}] <= cnt_cov001[{tx_xtd, tx_rtr, tx_fd, tx_brs}] + 1;
    if (ovl_entry && c_interm) cnt_020_interm <= cnt_020_interm + 1;
    if (ovl_entry && c_errdel) cnt_020_errdel <= cnt_020_errdel + 1;
    if (ovl_entry && c_eof) cnt_020_eof <= cnt_020_eof + 1;
    if (ovl_entry && c_llc && !(c_interm || c_eof || c_errdel)) cnt_020_llc <= cnt_020_llc + 1;
    if ((tx_start || tx_join) && trig_valid && !owner_tt) cnt_022_tagged <= cnt_022_tagged + 1;
  end
  final $display("SVA-COV %m 001_bits=%0d 001_run5=%0d COV-001[base/ext,rtr,fd,brs] std=%0d stdrtr=%0d fd=%0d fdbrs=%0d ext=%0d extrtr=%0d extfd=%0d extfdbrs=%0d 020_interm=%0d 020_errdel=%0d 020_eof=%0d 020_llc=%0d 022_tagged=%0d",
                 cnt_001_bits, cnt_001_run5, cnt_cov001[0], cnt_cov001[4], cnt_cov001[2], cnt_cov001[3], cnt_cov001[8],
                 cnt_cov001[12], cnt_cov001[10], cnt_cov001[11], cnt_020_interm, cnt_020_errdel, cnt_020_eof,
                 cnt_020_llc, cnt_022_tagged);
endmodule

// =====================================================================================================================
// m_canfd_btl: SVA-012, SVA-013
// =====================================================================================================================
module canfd_sva_btl #(parameter logic [31:0] FD_EN = 32'd1) (
  input logic       clk, rst_n, cfg_check, cfg_valid,
  input logic [8:0] nbrp, nprop,
  input logic [6:0] nphs1, nphs2, nsjw, dsjw,
  input logic [4:0] dbrp,
  input logic [7:0] dprop,
  input logic [6:0] dphs1, dphs2,
  input logic       tx_dom, no_resync, sync_edge_out, sync_edge_raw,
  input logic       tick, phase_data, err_nom, edge_accept, edge_noop, soft1, soft2,
  input logic [9:0] t, cell_end, len1, len1_use,
  input logic [7:0] len2_use
);
  // effective lengths in time quanta (HDS 10.4: field + 1, data propagation segment without offset)
  wire [10:0] n_seg1 = 11'(nprop) + 11'd1 + 11'(nphs1) + 11'd1;
  wire [10:0] n_seg2 = 11'(nphs2) + 11'd1;
  wire [10:0] n_sjw  = 11'(nsjw) + 11'd1;
  wire [10:0] d_seg1 = 11'(dprop) + 11'(dphs1) + 11'd1;
  wire [10:0] d_seg2 = 11'(dphs2) + 11'd1;
  wire [10:0] d_sjw  = 11'(dsjw) + 11'd1;
  wire in_range = cfg_valid && (nbrp <= 9'd31) && (nprop <= 9'd383) && (nphs2 != 7'd0) &&
                  ((FD_EN != 32'd1) || ((dprop <= 8'd128) && (dphs2 != 7'd0)));
  wire restart = edge_accept && !edge_noop && !soft1 && !soft2;
  wire wrap    = !cfg_check && !restart && tick && (t >= cell_end);
  wire nxt_phase = (FD_EN == 32'd1) && phase_data && !err_nom;
  logic cell_ok, cell_phase;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin cell_ok <= 1'b0; cell_phase <= 1'b0; end
    else if (cfg_check) begin cell_ok <= 1'b0; end
    else if (wrap || (restart)) begin cell_ok <= 1'b1; cell_phase <= nxt_phase; end
    else if (err_nom || (phase_data != cell_phase)) cell_ok <= 1'b0;
  end
  wire [10:0] seg1 = cell_phase ? d_seg1 : n_seg1;
  wire [10:0] seg2 = cell_phase ? d_seg2 : n_seg2;
  wire [10:0] sjw  = cell_phase ? d_sjw  : n_sjw;
  wire chk012 = wrap && cell_ok && in_range && (phase_data == cell_phase) && !err_nom;

  a_sva_012_len1_max: assert property (@(posedge clk) disable iff (!rst_n) chk012 |-> (11'(len1_use) <= seg1 + sjw))
    else $error("SVA-012: len1 %0d above tseg1 %0d + SJW %0d", len1_use, seg1, sjw);
  a_sva_012_len2_min: assert property (@(posedge clk) disable iff (!rst_n) chk012 |-> (11'(len2_use) + sjw >= seg2))
    else $error("SVA-012: len2 %0d below tseg2 %0d - SJW %0d", len2_use, seg2, sjw);
  a_sva_012_cell_min: assert property (@(posedge clk) disable iff (!rst_n)
      chk012 |-> (12'd1 + 12'(len1_use) + 12'(len2_use) + 12'(sjw) >= 12'd1 + 12'(seg1) + 12'(seg2)))
    else $error("SVA-012: bit cell %0d shorter than 1 + tseg1 + tseg2 - SJW", 1 + len1_use + len2_use);

  // SVA-013: no lengthening of SEG1 while tx_dom; no synchronization while no_resync
  a_sva_013_no_len1_tx_dom: assert property (@(posedge clk) disable iff (!rst_n)
      (tx_dom && !cfg_check && !wrap && !restart) |=> (len1 <= $past(len1)))
    else $error("SVA-013: SEG1 lengthened while the node sends a dominant bit");
  a_sva_013_no_sync_edge: assert property (@(posedge clk) disable iff (!rst_n) (no_resync && !cfg_check) |-> !sync_edge_out)
    else $error("SVA-013: synchronization edge accepted while no_resync");
  a_sva_013_no_timing_change: assert property (@(posedge clk) disable iff (!rst_n)
      (no_resync && !cfg_check && !wrap) |=> ((len1 == $past(len1)) && ((t == $past(t)) || (t == $past(t) + 10'd1))))
    else $error("SVA-013: bit timing changed while no_resync");

  int unsigned cnt_012_nom = 0, cnt_012_data = 0, cnt_013_txdom_edge = 0, cnt_013_nores = 0, cnt_013_soft1 = 0;
  always_ff @(posedge clk) if (rst_n) begin
    if (chk012 && !cell_phase) cnt_012_nom <= cnt_012_nom + 1;
    if (chk012 && cell_phase) cnt_012_data <= cnt_012_data + 1;
    if (tx_dom && edge_accept && !cfg_check) cnt_013_txdom_edge <= cnt_013_txdom_edge + 1;
    if (no_resync && !cfg_check && sync_edge_raw) cnt_013_nores <= cnt_013_nores + 1;
    if (soft1 || soft2) cnt_013_soft1 <= cnt_013_soft1 + 1;
  end
  final $display("SVA-COV %m 012_cells_nom=%0d 012_cells_data=%0d 013_txdom_edges=%0d 013_noresync_edges=%0d soft_resync=%0d",
                 cnt_012_nom, cnt_012_data, cnt_013_txdom_edge, cnt_013_nores, cnt_013_soft1);
endmodule

// =====================================================================================================================
// m_canfd_rxh: SVA-017
// =====================================================================================================================
module canfd_sva_rxh (
  input logic        clk, rst_n, srst_req, srst_busy,
  input logic        ram_req, ram_we, ram_ack, ram_err,
  input logic [31:0] ram_addr, ram_wdata,
  input logic [5:0]  pidx0, pidx1,
  input logic [31:0] nd0_set, nd1_set,
  input logic        flt_event, frame_pop,
  input logic [2:0]  dsz0, dsz1, dszb,
  input logic        bad0, bad1        // index outside a smaller size: the FIFO is emptied (BUG-656), no element is stored
);
  function automatic int unsigned words(input logic [2:0] c);
    case (c)
      3'd0: return 2; 3'd1: return 3; 3'd2: return 4; 3'd3: return 5;
      3'd4: return 6; 3'd5: return 8; 3'd6: return 12; default: return 16;
    endcase
  endfunction
  wire wr_ok = ram_req && ram_we && ram_ack && !ram_err;
  logic [31:0] a_last, a_prev, a_prev2, a_min, a_max, d_prev, d_last;
  int unsigned n_wr;
  logic flt_pend, srst_q, bad0_q, bad1_q;
  logic [5:0] pidx0_q, pidx1_q;
  wire srst = srst_req || srst_busy;
  wire c0 = (pidx0 != pidx0_q) && !srst_q && !bad0_q;
  wire c1 = (pidx1 != pidx1_q) && !srst_q && !bad1_q;
  wire cb = (|nd0_set) || (|nd1_set);
  wire commit = c0 || c1 || cb;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin pidx0_q <= '0; pidx1_q <= '0; srst_q <= 1'b0; bad0_q <= 1'b0; bad1_q <= 1'b0; end
    else begin pidx0_q <= pidx0; pidx1_q <= pidx1; srst_q <= srst; bad0_q <= bad0; bad1_q <= bad1; end
  end
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      n_wr <= 0; flt_pend <= 1'b0; a_min <= '1; a_max <= '0; a_last <= '0; a_prev <= '0; a_prev2 <= '0;
      d_prev <= '0; d_last <= '0;
    end else if (commit || frame_pop || srst) begin
      n_wr <= 0; a_min <= '1; a_max <= '0;
      if (frame_pop || srst) flt_pend <= 1'b0;
    end else begin
      if (flt_event) flt_pend <= 1'b1;
      if (wr_ok) begin
        n_wr <= n_wr + 1;
        a_prev2 <= a_prev; a_prev <= a_last; a_last <= ram_addr; d_prev <= d_last; d_last <= ram_wdata;
        if (ram_addr < a_min) a_min <= ram_addr;
        if (ram_addr > a_max) a_max <= ram_addr;
      end
    end
  end
  int unsigned w_tgt;
  always_comb w_tgt = c0 ? words(dsz0) : (c1 ? words(dsz1) : words(dszb));

  a_sva_017_commit_after_last_word: assert property (@(posedge clk) disable iff (!rst_n)
      commit |-> ((n_wr >= 3 + w_tgt) && (a_last == a_min) && (a_prev == a_last + 32'd1) && (a_prev2 == a_last + 32'd2) &&
                  (a_max == a_last + 32'(2 + w_tgt))))
    else $error("SVA-017: put index / new-data flag changed before the complete element (n_wr %0d, last %0h, min %0h, max %0h)",
                n_wr, a_last, a_min, a_max);
  a_sva_017_commit_gen_even: assert property (@(posedge clk) disable iff (!rst_n) commit |-> (d_prev[22] == 1'b0))
    else $error("SVA-017: element committed with an odd (in-progress) generation in word 1");
  a_sva_017_precheck_no_write: assert property (@(posedge clk) disable iff (!rst_n) flt_event |-> (n_wr == 0))
    else $error("SVA-017: out-of-range precheck after a partial element write");
  a_sva_017_precheck_no_update: assert property (@(posedge clk) disable iff (!rst_n)
      flt_pend |-> (!commit && !(ram_req && ram_we)))
    else $error("SVA-017: index/flag update or RAM write after an out-of-range precheck");

  int unsigned cnt_017_f0 = 0, cnt_017_f1 = 0, cnt_017_buf = 0, cnt_017_flt = 0;
  always_ff @(posedge clk) if (rst_n) begin
    if (c0) cnt_017_f0 <= cnt_017_f0 + 1;
    if (c1) cnt_017_f1 <= cnt_017_f1 + 1;
    if (cb) cnt_017_buf <= cnt_017_buf + 1;
    if (flt_event) cnt_017_flt <= cnt_017_flt + 1;
  end
  final $display("SVA-COV %m 017_commit_f0=%0d 017_commit_f1=%0d 017_commit_buf=%0d 017_precheck_flt=%0d",
                 cnt_017_f0, cnt_017_f1, cnt_017_buf, cnt_017_flt);
endmodule

// =====================================================================================================================
// m_canfd_txh: SVA-005
// =====================================================================================================================
module canfd_sva_txh #(parameter int N = 32, parameter int IW = 5) (
  input logic          clk, rst_n,
  input logic [3:0]    state,
  input logic [IW-1:0] active_idx,
  input logic [31:0]   req,
  input logic [N-1:0]  cache_valid, key_bad,
  input logic [31:0]   hdr0 [N-1:0],
  input logic [31:0]   hdr1 [N-1:0],
  input logic          qmode, exp_en, prio_mode, tt_mode_act, active_tt, tt_pending,
  input logic [5:0]    ded_num,
  input logic [6:0]    total_cfg
);
  localparam logic [3:0] ST_IDLE = 4'd0, ST_FETCH_REQ = 4'd5, ST_SEND = 4'd7;
  // arbitration key of REQ-MSG-006 / ISO 11898-1: base identifier, then the extension (0 for a base frame), then IDE
  function automatic logic [29:0] key(input logic [31:0] h0);
    return {h0[28:18], (h0[30] ? h0[17:0] : 18'd0), h0[30]};
  endfunction
  logic [N-1:0] elig_q;
  logic         scope_q, exp_q;
  logic [3:0]   state_q;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin elig_q <= '0; scope_q <= 1'b0; exp_q <= 1'b0; state_q <= ST_IDLE; end
    else begin
      state_q <= state;
      for (int j = 0; j < N; j++)
        elig_q[j] <= req[j] && cache_valid[j] && !key_bad[j] && !hdr1[j][22] && (j < int'(total_cfg)) &&
                     ((j < int'(ded_num)) || qmode);
      scope_q <= (state == ST_IDLE) && !prio_mode && !tt_mode_act && !active_tt && !tt_pending;
      // cfd_txp_cfg.exp_en (reset 1): dedicated buffer 0 is sent before the identifier order
      exp_q   <= exp_en && (ded_num != 6'd0);
    end
  end
  wire sel_ev = scope_q && ((state == ST_FETCH_REQ) || (state == ST_SEND)) && (state_q == ST_IDLE);
  logic lower_found;
  always_comb begin
    lower_found = 1'b0;
    for (int j = 0; j < N; j++)
      if (elig_q[j] && (j != int'(active_idx)) &&
          ((key(hdr0[j]) < key(hdr0[active_idx])) || ((key(hdr0[j]) == key(hdr0[active_idx])) && (j < int'(active_idx)))))
        lower_found = 1'b1;
  end
  wire exp_win = exp_q && elig_q[0];
  a_sva_005_lowest_key: assert property (@(posedge clk) disable iff (!rst_n)
      (sel_ev && elig_q[active_idx]) |-> (exp_win ? (active_idx == '0) : !lower_found))
    else $error("SVA-005: buffer %0d selected while an eligible buffer has a lower key or equal key and lower index (exp %0b)",
                active_idx, exp_win);
  int unsigned cnt_005_sel = 0, cnt_005_multi = 0, cnt_005_start = 0, cnt_005_scope = 0;
  always_ff @(posedge clk) if (rst_n) begin
    if (((state == ST_FETCH_REQ) || (state == ST_SEND)) && (state_q == ST_IDLE)) cnt_005_start <= cnt_005_start + 1;
    if (sel_ev) cnt_005_scope <= cnt_005_scope + 1;
    if (sel_ev && elig_q[active_idx]) cnt_005_sel <= cnt_005_sel + 1;
    if (sel_ev && elig_q[active_idx] && !exp_win && ($countones(elig_q) > 1)) cnt_005_multi <= cnt_005_multi + 1;
  end
  final $display("SVA-COV %m 005_tx_starts=%0d 005_in_scope=%0d 005_selections=%0d 005_with_competitors=%0d",
                 cnt_005_start, cnt_005_scope, cnt_005_sel, cnt_005_multi);
endmodule

// =====================================================================================================================
// m_canfd_dma: SVA-008, SVA-025
// =====================================================================================================================
module canfd_sva_dma #(parameter logic [31:0] HS = 32'd0) (
  input logic       clk, rst_n, soft_reset,
  input logic [3:0] req, ack,
  input logic [5:0] rx0_gidx, rx1_gidx, txe_gidx, txf_free,
  input logic [4:0] txf_pidx,
  input logic [6:0] rx0_fill, rx1_fill,
  input logic [5:0] txe_fill
);
  // request-time status of each channel {index, count}; service effect = index change or count decrease
  logic [6:0] idx_now [4], cnt_now [4];
  always_comb begin
    idx_now[0] = {1'b0, rx0_gidx}; cnt_now[0] = rx0_fill;
    idx_now[1] = {1'b0, rx1_gidx}; cnt_now[1] = rx1_fill;
    idx_now[2] = {2'b0, txf_pidx}; cnt_now[2] = {1'b0, txf_free};
    idx_now[3] = {1'b0, txe_gidx}; cnt_now[3] = {1'b0, txe_fill};
  end
  for (genvar c = 0; c < 4; c++) begin : g_ch
    int unsigned cnt_008_rise = 0, cnt_008_ack = 0, cnt_008_rearm = 0, cnt_025_ack_wide = 0;
    logic       ack_q = 1'b0;
    logic [6:0] idx_q, cnt_q, idx_snap, cnt_snap;
    logic       req_q, wait_svc, svc_seen, ack_low_seen;
    always_ff @(posedge clk or negedge rst_n) begin
      if (!rst_n) begin
        idx_q <= '0; cnt_q <= '0; idx_snap <= '0; cnt_snap <= '0; req_q <= 1'b0;
        wait_svc <= 1'b0; svc_seen <= 1'b0; ack_low_seen <= 1'b1;
      end else begin
        idx_q <= idx_now[c]; cnt_q <= cnt_now[c]; req_q <= req[c];
        if (soft_reset) begin wait_svc <= 1'b0; svc_seen <= 1'b0; ack_low_seen <= 1'b1; end
        else begin
          if (req[c] && !req_q) begin idx_snap <= idx_q; cnt_snap <= cnt_q; svc_seen <= 1'b0; end
          else if ((idx_now[c] != idx_snap) || (cnt_now[c] < cnt_snap)) svc_seen <= 1'b1;
          // re-arm window: from the fall of the request (normally on its acknowledge)
          if ((req[c] && ack[c]) || (req_q && !req[c])) begin wait_svc <= 1'b1; ack_low_seen <= !ack[c]; end
          else if (!ack[c]) ack_low_seen <= 1'b1;
          if (req[c] && !req_q) wait_svc <= 1'b0;
        end
      end
    end
    // SVA-008: the request stays high until its acknowledge. The acknowledge is accepted in the clock of the fall or the
    // clock after it: a testbench that changes i_ack exactly at the clock edge is seen by the RTL one clock earlier
    // than by the sampled assertion values (tb_sys_san phase A drives the acknowledge 200 ns after the request).
    a_sva_008_hold_until_ack: assert property (@(posedge clk) disable iff (!rst_n)
        (req[c] && !ack[c] && !soft_reset) |=> (req[c] || ack[c]))
      else $error("SVA-008: DMA request %0d fell without acknowledge", c);
    // SVA-008/025: after the acknowledge the request re-arms only after a request-time status change
    a_sva_008_rearm_after_service: assert property (@(posedge clk) disable iff (!rst_n)
        (req[c] && !req_q && !$past(soft_reset)) |-> (!wait_svc || svc_seen))
      else $error("SVA-008: DMA request %0d re-armed before the status proved the service effect", c);
    // SVA-025: the request falls the clock after the acknowledge
    a_sva_025_fall_on_ack: assert property (@(posedge clk) disable iff (!rst_n) (req[c] && ack[c]) |=> !req[c])
      else $error("SVA-025: DMA request %0d did not fall after the acknowledge", c);
    // SVA-025: level mode re-arms only after the acknowledge was seen low
    if (HS == 32'd1) begin : g_level
      a_sva_025_level_ack_low: assert property (@(posedge clk) disable iff (!rst_n)
          (req[c] && !req_q && !$past(soft_reset)) |-> ack_low_seen)
        else $error("SVA-025: DMA request %0d re-armed before the four-phase acknowledge went low", c);
    end else begin : g_pulse
`ifdef CANFD_SVA_DMA_ENV
      a_sva_025_ack_one_clock: assert property (@(posedge clk) disable iff (!rst_n) ack[c] |=> !ack[c])
        else $error("SVA-025: pulse-mode acknowledge %0d wider than one clock", c);
`endif
    end
    always_ff @(posedge clk) begin
      ack_q <= ack[c];
      if (rst_n) begin
        if (req[c] && !req_q) cnt_008_rise <= cnt_008_rise + 1;
        if (req[c] && ack[c]) cnt_008_ack <= cnt_008_ack + 1;
        if (req[c] && !req_q && wait_svc) cnt_008_rearm <= cnt_008_rearm + 1;
        if ((HS == 32'd0) && ack[c] && ack_q) cnt_025_ack_wide <= cnt_025_ack_wide + 1;
      end
    end
    final $display("SVA-COV %m ch%0d 008_req_rise=%0d 008_acks=%0d 008_rearm_after_ack=%0d 025_ack_wide_clks=%0d",
                   c, cnt_008_rise, cnt_008_ack, cnt_008_rearm, cnt_025_ack_wide);
  end
endmodule

// =====================================================================================================================
// m_canfd_tt: SVA-023, SVA-024
// =====================================================================================================================
module canfd_sva_tt #(parameter int IW = 6, parameter logic [31:0] TT_EN = 0) (
  input logic          clk, rst_n, init, tt_run,
  input logic          cache_valid, trig_tick, ntu_tick,
  input logic [IW-1:0] sched_idx,
  input logic [15:0]   trig_mark, cycle_time,
  input logic [5:0]    cycle_count,
  input logic [1:0]    sync_state,
  input logic          rx_valid,
  input logic [31:0]   rx_word0,
  input logic          ref_xtd,
  input logic [28:0]   ref_id,
  input logic          ref_res_valid, ref_res_ready, ref_res_success
);
  // reference message by identifier, the three priority bits ignored (superset of the valid reference message)
  wire ref_rx = rx_valid && (rx_word0[30] == ref_xtd) &&
                (ref_xtd ? (rx_word0[28:3] == ref_id[28:3]) : (rx_word0[28:21] == ref_id[28:21]));
  wire ref_tx = ref_res_valid && ref_res_ready && ref_res_success;
  logic cache_valid_q;
  always_ff @(posedge clk or negedge rst_n) if (!rst_n) cache_valid_q <= 1'b0; else cache_valid_q <= cache_valid;
  wire cause  = init || ref_rx || ref_tx || !cache_valid || (cache_valid != cache_valid_q);
  // SVA-023: the cycle time only counts, holds or restarts at a reference message / list start
  a_sva_023_restart_cause: assert property (@(posedge clk) disable iff (!rst_n)
      !((cycle_time == $past(cycle_time)) || (cycle_time == $past(cycle_time) + 16'd1)) |-> $past(cause))
    else $error("SVA-023: cycle time jumped %0d -> %0d without a reference message", $past(cycle_time), cycle_time);
  a_sva_023_zero_until_cache: assert property (@(posedge clk) disable iff (!rst_n)
      (!init && !$past(init) && !cache_valid && !$past(cache_valid)) |-> (cycle_time == 16'd0))
    else $error("SVA-023: cycle time %0d while the trigger cache is not valid", cycle_time);
  a_sva_023_stop_ffff: assert property (@(posedge clk) disable iff (!rst_n)
      ($past(cycle_time == 16'hFFFF && sync_state == 2'd0 && cache_valid) && !$past(cause)) |-> (cycle_time == 16'hFFFF))
    else $error("SVA-023: cycle time left 0xFFFF out of synchronisation without a reference message");

  // SVA-024: triggers become active in list order, never two at the same cycle time and cycle count
  logic          v;
  logic [IW-1:0] l_idx;
  logic [15:0]   l_mark, l_time;
  logic [5:0]    l_cnt;
  // list restart: INIT, reference message (received or own), list start after the cache load
  wire restart24 = cause && !(!cache_valid && !cache_valid_q);
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) v <= 1'b0;
    else if (restart24 || !cache_valid) v <= 1'b0;
    else if (trig_tick) v <= 1'b1;
  end
  always_ff @(posedge clk) if (trig_tick) begin l_idx <= sched_idx; l_mark <= trig_mark; l_time <= cycle_time; l_cnt <= cycle_count; end
  a_sva_024_list_order: assert property (@(posedge clk) disable iff (!rst_n)
      (trig_tick && v && !restart24) |-> ((sched_idx > l_idx) && (trig_mark >= l_mark)))
    else $error("SVA-024: trigger %0d (mark %0d) active after trigger %0d (mark %0d)", sched_idx, trig_mark, l_idx, l_mark);
  a_sva_024_not_same_time: assert property (@(posedge clk) disable iff (!rst_n)
      (trig_tick && v && !restart24) |-> !((cycle_time == l_time) && (cycle_count == l_cnt)))
    else $error("SVA-024: two triggers active at cycle time %0d, cycle count %0d", cycle_time, cycle_count);

  int unsigned cnt_023_tick = 0, cnt_023_restart = 0, cnt_024_trig = 0, cnt_024_pairs = 0;
  always_ff @(posedge clk) if (rst_n) begin
    if (ntu_tick && cache_valid) cnt_023_tick <= cnt_023_tick + 1;
    if ((ref_rx || ref_tx) && cache_valid) cnt_023_restart <= cnt_023_restart + 1;
    if (trig_tick) cnt_024_trig <= cnt_024_trig + 1;
    if (trig_tick && v && !restart24) cnt_024_pairs <= cnt_024_pairs + 1;
  end
  final if (TT_EN == 1) $display("SVA-COV %m 023_ntu_ticks=%0d 023_ref_restarts=%0d 024_triggers=%0d 024_checked_pairs=%0d",
                                 cnt_023_tick, cnt_023_restart, cnt_024_trig, cnt_024_pairs);
endmodule

// =====================================================================================================================
// m_canfd_eml: SVA-007 (BUG-602)
// =====================================================================================================================
module canfd_sva_eml (
  input logic       clk, rst_n,
  input logic [8:0] tec,
  input logic [7:0] rec,
  input logic       warning, passive, bus_off
);
  // REQ-ERR-002: thresholds of the product profile, written here independently of the RTL constants
  localparam int WARN = 96, PASSIVE = 128, BUS_OFF = 256;
  a_sva_007_warning: assert property (@(posedge clk) disable iff (!rst_n)
      warning == ((int'(tec) >= WARN) || (int'(rec) >= WARN)))
    else $error("SVA-007: warning %0b with TEC %0d REC %0d (threshold 96)", warning, tec, rec);
  a_sva_007_passive: assert property (@(posedge clk) disable iff (!rst_n)
      passive == ((int'(tec) >= PASSIVE) || (int'(rec) >= PASSIVE)))
    else $error("SVA-007: error passive %0b with TEC %0d REC %0d (threshold 128)", passive, tec, rec);
  a_sva_007_bus_off: assert property (@(posedge clk) disable iff (!rst_n) bus_off == (int'(tec) >= BUS_OFF))
    else $error("SVA-007: bus-off %0b with TEC %0d (threshold 256)", bus_off, tec);
  // TEC saturates at the bus-off value; bus-off is left only by the recovery, which clears both counters
  a_sva_007_tec_max: assert property (@(posedge clk) disable iff (!rst_n) int'(tec) <= BUS_OFF)
    else $error("SVA-007: TEC %0d above 256", tec);
  a_sva_007_bus_off_kept: assert property (@(posedge clk) disable iff (!rst_n)
      $past(bus_off) |-> (bus_off || ((tec == 9'd0) && (rec == 8'd0))))
    else $error("SVA-007: bus-off left without the recovery clear (TEC %0d REC %0d)", tec, rec);

  int unsigned cnt_007_wrn = 0, cnt_007_psv = 0, cnt_007_rec_psv = 0, cnt_007_boff = 0, cnt_007_rcv = 0, cnt_007_down = 0;
  logic wrn_q = 1'b0, psv_q = 1'b0, boff_q = 1'b0;
  always_ff @(posedge clk) begin
    wrn_q <= warning; psv_q <= passive; boff_q <= bus_off;
    if (rst_n) begin
      if (warning && !wrn_q) begin cnt_007_wrn <= cnt_007_wrn + 1; $display("SVA-HIT %m 007_warn_rise TEC=%0d REC=%0d t=%0t", tec, rec, $time); end
      if (passive && !psv_q) begin cnt_007_psv <= cnt_007_psv + 1; $display("SVA-HIT %m 007_passive_rise TEC=%0d REC=%0d t=%0t", tec, rec, $time); end
      if (passive && !psv_q && (int'(tec) < PASSIVE)) cnt_007_rec_psv <= cnt_007_rec_psv + 1;
      if (bus_off && !boff_q) begin cnt_007_boff <= cnt_007_boff + 1; $display("SVA-HIT %m 007_busoff_rise TEC=%0d t=%0t", tec, $time); end
      if (!bus_off && boff_q) begin cnt_007_rcv <= cnt_007_rcv + 1; $display("SVA-HIT %m 007_busoff_recovered TEC=%0d REC=%0d t=%0t", tec, rec, $time); end
      if ((!passive && psv_q) || (!warning && wrn_q)) begin cnt_007_down <= cnt_007_down + 1; $display("SVA-HIT %m 007_state_down TEC=%0d REC=%0d t=%0t", tec, rec, $time); end
    end
  end
  final $display("SVA-COV %m 007_warn_rise=%0d 007_passive_rise=%0d 007_passive_by_rec=%0d 007_busoff_rise=%0d 007_busoff_recovered=%0d 007_state_down=%0d",
                 cnt_007_wrn, cnt_007_psv, cnt_007_rec_psv, cnt_007_boff, cnt_007_rcv, cnt_007_down);
endmodule

// =====================================================================================================================
// m_canfd_bsp: SVA-021 (BUG-602)
// =====================================================================================================================
module canfd_sva_dom (
  input logic       clk, rst_n,
  input logic       sample, wire_bit,
  input logic [7:0] dom_lim, dom_count,
  input logic       dom_stk, evt_dom_to
);
  // Independent run length: dominant sample points since the last recessive one (dom_lim = 0 switches the
  // counter off and clears it, REQ-ERR-008 "0 off"); the limit of 1 to 15 is raised to 16
  logic [7:0] m_cnt;
  wire  [7:0] lim = (dom_lim < 8'd16) ? 8'd16 : dom_lim;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) m_cnt <= 8'd0;
    else if (dom_lim == 8'd0) m_cnt <= 8'd0;
    else if (sample) m_cnt <= wire_bit ? 8'd0 : ((m_cnt == 8'hFF) ? m_cnt : m_cnt + 8'd1);
  end
  wire dom_sp = sample && !wire_bit;
  // the count of this run, the present sample included, exceeds the limit: m_cnt + 1 > lim
  wire exceeds = dom_sp && (dom_lim != 8'd0) && (m_cnt >= lim);
  a_sva_021_clear_on_rec: assert property (@(posedge clk) disable iff (!rst_n)
      (sample && wire_bit) |=> ((dom_count == 8'd0) && !dom_stk))
    else $error("SVA-021: dominant counter %0d / dom_stk %0b not cleared by a recessive sample point", dom_count, dom_stk);
  a_sva_021_rise_when_exceeds: assert property (@(posedge clk) disable iff (!rst_n) $rose(dom_stk) |-> $past(exceeds))
    else $error("SVA-021: dom_stk rose while the run (%0d) did not exceed dom_lim %0d", $past(m_cnt) + 1, $past(dom_lim));
  a_sva_021_rise_on_exceed: assert property (@(posedge clk) disable iff (!rst_n) (exceeds && !dom_stk) |=> dom_stk)
    else $error("SVA-021: run of %0d dominant samples exceeds dom_lim %0d but dom_stk stays 0", $past(m_cnt) + 1, $past(dom_lim));
  a_sva_021_never_off: assert property (@(posedge clk) disable iff (!rst_n) $rose(dom_stk) |-> $past(dom_lim != 8'd0))
    else $error("SVA-021: dom_stk rose with dom_lim = 0");
  a_sva_021_event: assert property (@(posedge clk) disable iff (!rst_n) $rose(dom_stk) |-> evt_dom_to)
    else $error("SVA-021: dom_stk rose without the dom_to event");

  int unsigned cnt_021_rec = 0, cnt_021_rise = 0, cnt_021_clr = 0, cnt_021_lim0_long = 0;
  logic stk_q = 1'b0;
  logic [7:0] run0 = 8'd0;
  always_ff @(posedge clk) begin
    stk_q <= dom_stk;
    if (rst_n) begin
      if (sample && wire_bit && (dom_count != 8'd0)) cnt_021_rec <= cnt_021_rec + 1;
      if (dom_stk && !stk_q) begin cnt_021_rise <= cnt_021_rise + 1; $display("SVA-HIT %m 021_stk_rise lim=%0d run=%0d t=%0t", dom_lim, m_cnt, $time); end
      if (!dom_stk && stk_q) begin cnt_021_clr <= cnt_021_clr + 1; $display("SVA-HIT %m 021_stk_clear t=%0t", $time); end
      if (sample) run0 <= wire_bit ? 8'd0 : ((run0 == 8'hFF) ? run0 : run0 + 8'd1);
      if (dom_sp && (dom_lim == 8'd0) && (run0 == 8'd16)) cnt_021_lim0_long <= cnt_021_lim0_long + 1;
    end
  end
  final $display("SVA-COV %m 021_rec_clears=%0d 021_stk_rise=%0d 021_stk_clear=%0d 021_lim0_runs_over16=%0d",
                 cnt_021_rec, cnt_021_rise, cnt_021_clr, cnt_021_lim0_long);
endmodule

// =====================================================================================================================
// m_canfd_top: SVA-015, SVA-026 (BUG-602), on the pins o_can_tx and o_can_tx_b of the IP
// =====================================================================================================================
module canfd_sva_txpin (
  input logic       clk, rst_n,
  input logic       can_tx, can_tx_b,
  input logic       tx_point, init_eff, ready, bus_off, mon, rest, silent,
  input logic [4:0] bsp_st,
  input logic [2:0] pwr_st,
  input logic       rx_valid, frame_active
);
  localparam logic [4:0] S_INTEG = 5'd0, S_ACK = 5'd21, S_SUSP = 5'd25, S_BUS_OFF = 5'd29;
  localparam logic [2:0] P_NORMAL = 3'd0, P_SLEEP_PEND = 3'd1, P_SLEEP = 3'd2, P_WAKE_PEND = 3'd3, P_RESTART = 3'd4;
  wire rec_pins = can_tx && can_tx_b;

  // ---- SVA-015 (REQ-ERR-007): the node does not transmit
  // INIT (and a CAN domain that is not ready) clears the transmit flop at once (DEC-161): checked from the next clock.
  a_sva_015_init: assert property (@(posedge clk) disable iff (!rst_n) $past(init_eff || !ready) |-> rec_pins)
    else $error("SVA-015: o_can_tx/o_can_tx_b dominant in INIT");
  // The other conditions take effect at the next transmit point: the bit already on the pin is completed and no new
  // bit is started (DEC-175). armed_x = a transmit point has loaded the pin flop while condition x was true, and x has
  // been true since.
  wire c_integ = (bsp_st == S_INTEG);
  wire c_boff  = bus_off;
  wire c_mon   = mon;
  wire c_silent = silent;
  wire c_susp  = (bsp_st == S_SUSP);
  wire c_rest  = rest;
  logic arm_integ, arm_boff, arm_mon, arm_silent, arm_susp, arm_rest, ack_slot;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      arm_integ <= 1'b0; arm_boff <= 1'b0; arm_mon <= 1'b0; arm_silent <= 1'b0; arm_susp <= 1'b0; arm_rest <= 1'b0;
      ack_slot <= 1'b0;
    end else begin
      arm_integ  <= c_integ  && (arm_integ  || tx_point);
      arm_boff   <= c_boff   && (arm_boff   || tx_point);
      arm_mon    <= c_mon    && (arm_mon    || tx_point);
      arm_silent <= c_silent && (arm_silent || tx_point);
      arm_susp   <= c_susp   && (arm_susp   || tx_point);
      arm_rest   <= c_rest   && (arm_rest   || tx_point);
      if (tx_point) ack_slot <= (bsp_st == S_ACK);   // the bit loaded at this transmit point is the ACK slot
    end
  end
  a_sva_015_integ: assert property (@(posedge clk) disable iff (!rst_n) (c_integ && arm_integ) |-> rec_pins)
    else $error("SVA-015: o_can_tx dominant during the bus integration");
  a_sva_015_bus_off: assert property (@(posedge clk) disable iff (!rst_n) (c_boff && arm_boff) |-> rec_pins)
    else $error("SVA-015: o_can_tx dominant in bus-off after the first transmit point (DEC-175)");
  a_sva_015_bus_off_no_dom_load: assert property (@(posedge clk) disable iff (!rst_n)
      (tx_point && c_boff) |=> rec_pins)
    else $error("SVA-015: a transmit point in bus-off loaded a dominant bit (DEC-175)");
  a_sva_015_mon: assert property (@(posedge clk) disable iff (!rst_n) (c_mon && arm_mon) |-> rec_pins)
    else $error("SVA-015: o_can_tx dominant in bus monitoring mode");
  a_sva_015_sleep: assert property (@(posedge clk) disable iff (!rst_n) (c_silent && arm_silent) |-> rec_pins)
    else $error("SVA-015: o_can_tx dominant in sleep / wake-up (silent)");
  a_sva_015_susp: assert property (@(posedge clk) disable iff (!rst_n) (c_susp && arm_susp) |-> rec_pins)
    else $error("SVA-015: o_can_tx dominant in the suspend transmission");
  a_sva_015_rest: assert property (@(posedge clk) disable iff (!rst_n) (c_rest && arm_rest && !ack_slot) |-> rec_pins)
    else $error("SVA-015: o_can_tx dominant in restricted operation outside the ACK slot");

  // ---- SVA-026 (REQ-PWR-007): recessive from the sleep entry until the end of the restart after the wake-up
  // (state SLEEP, then WAKE_PEND and RESTART; RESTART ends after the bus integration: bus idle). The frame engine
  // delivers no received frame in the same window.
  logic w26;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) w26 <= 1'b0;
    else w26 <= (pwr_st == P_SLEEP) || (w26 && (pwr_st != P_NORMAL) && (pwr_st != P_SLEEP_PEND));
  end
  wire win26 = (pwr_st == P_SLEEP) || (w26 && (pwr_st != P_NORMAL) && (pwr_st != P_SLEEP_PEND));
  a_sva_026_pins_recessive: assert property (@(posedge clk) disable iff (!rst_n) win26 |-> rec_pins)
    else $error("SVA-026: o_can_tx/o_can_tx_b dominant between the sleep entry and the end of the restart (power state %0d)", pwr_st);
  a_sva_026_no_store: assert property (@(posedge clk) disable iff (!rst_n) $rose(rx_valid) |-> !$past(win26))
    else $error("SVA-026: a received frame delivered between the sleep entry and the end of the restart");

  int unsigned cnt_015_tp_integ = 0, cnt_015_tp_boff = 0, cnt_015_tp_mon = 0, cnt_015_tp_silent = 0, cnt_015_tp_susp = 0,
               cnt_015_tp_rest = 0, cnt_015_rest_ack = 0, cnt_015_init = 0,
               cnt_026_sleep = 0, cnt_026_restart_end = 0, cnt_026_clk = 0, cnt_026_rx_frames = 0,
               cnt_026_wake_from_pend = 0, cnt_026_wake_from_pend_frame = 0;
  logic [2:0] pwr_q = 3'd0;
  logic rxv_q = 1'b0, frame_q = 1'b0;
  always_ff @(posedge clk) begin
    pwr_q <= pwr_st; rxv_q <= rx_valid; frame_q <= frame_active;
    if (rst_n) begin
      if (tx_point && c_integ) cnt_015_tp_integ <= cnt_015_tp_integ + 1;
      if (tx_point && c_boff) cnt_015_tp_boff <= cnt_015_tp_boff + 1;
      if (tx_point && c_boff && !arm_boff) $display("SVA-HIT %m 015_busoff_first_tp pins=%0b t=%0t", rec_pins, $time);
      if (tx_point && c_mon && !arm_mon) $display("SVA-HIT %m 015_mon_first_tp t=%0t", $time);
      if (tx_point && c_silent && !arm_silent) $display("SVA-HIT %m 015_silent_first_tp t=%0t", $time);
      if (tx_point && c_susp && !arm_susp) $display("SVA-HIT %m 015_susp_first_tp t=%0t", $time);
      if (tx_point && c_rest && !arm_rest) $display("SVA-HIT %m 015_rest_first_tp t=%0t", $time);
      if (tx_point && c_mon) cnt_015_tp_mon <= cnt_015_tp_mon + 1;
      if (tx_point && c_silent) cnt_015_tp_silent <= cnt_015_tp_silent + 1;
      if (tx_point && c_susp) cnt_015_tp_susp <= cnt_015_tp_susp + 1;
      if (tx_point && c_rest) cnt_015_tp_rest <= cnt_015_tp_rest + 1;
      if (c_rest && ack_slot && !rec_pins) cnt_015_rest_ack <= cnt_015_rest_ack + 1;
      if (init_eff) cnt_015_init <= cnt_015_init + 1;
      if ((pwr_st == P_SLEEP) && (pwr_q != P_SLEEP)) begin cnt_026_sleep <= cnt_026_sleep + 1; $display("SVA-HIT %m 026_sleep_entry t=%0t", $time); end
      if ((pwr_st == P_NORMAL) && (pwr_q == P_RESTART)) begin cnt_026_restart_end <= cnt_026_restart_end + 1; $display("SVA-HIT %m 026_restart_end t=%0t", $time); end
      if (win26) cnt_026_clk <= cnt_026_clk + 1;
      if (win26 && frame_active && !frame_q) begin cnt_026_rx_frames <= cnt_026_rx_frames + 1; $display("SVA-HIT %m 026_frame_in_window t=%0t", $time); end
      if ((pwr_st == P_WAKE_PEND) && (pwr_q == P_SLEEP_PEND)) begin cnt_026_wake_from_pend <= cnt_026_wake_from_pend + 1; $display("SVA-HIT %m 026_wake_from_sleep_pend frame=%0b t=%0t", frame_active, $time); end
      if ((pwr_st == P_WAKE_PEND) && (pwr_q == P_SLEEP_PEND) && frame_active) cnt_026_wake_from_pend_frame <= cnt_026_wake_from_pend_frame + 1;
    end
  end
  final $display("SVA-COV %m 015_init_clk=%0d 015_tp_integ=%0d 015_tp_busoff=%0d 015_tp_mon=%0d 015_tp_silent=%0d 015_tp_susp=%0d 015_tp_rest=%0d 015_rest_ack_dom_clk=%0d 026_sleep_entries=%0d 026_restart_ends=%0d 026_window_clk=%0d 026_frames_in_window=%0d 026_wake_from_sleep_pend=%0d 026_wake_from_sleep_pend_in_frame=%0d",
                 cnt_015_init, cnt_015_tp_integ, cnt_015_tp_boff, cnt_015_tp_mon, cnt_015_tp_silent, cnt_015_tp_susp,
                 cnt_015_tp_rest, cnt_015_rest_ack, cnt_026_sleep, cnt_026_restart_end, cnt_026_clk, cnt_026_rx_frames,
                 cnt_026_wake_from_pend, cnt_026_wake_from_pend_frame);
endmodule

// =====================================================================================================================
// m_canfd_pwr: SVA-027, SVA-028 (BUG-602)
// =====================================================================================================================
module canfd_sva_pwr (
  input logic       clk, rst_n,
  input logic [2:0] st,
  input logic       wake_req, wake_ack, ev_bus, ev_trcv, ev_frame,
  input logic       clk_stop_req, init, frame_active, tx_pending, tx_req_pending, wake_bus_en, pn_on,
  input logic       clkc_stop_ack
);
  localparam logic [2:0] P_SLEEP_PEND = 3'd1, P_SLEEP = 3'd2, P_WAKE_PEND = 3'd3;
  wire wake_ev = ev_bus || ev_trcv || ev_frame;

  // ---- SVA-027 (REQ-PWR-002, REQ-PWR-004): o_wake_req holds until the acknowledge has crossed back (i_wake_ack is the
  // acknowledge in the CAN domain); a wake event in SLEEP_PEND (and in SLEEP) leads to WAKE_PEND with the request set
  a_sva_027_hold_until_ack: assert property (@(posedge clk) disable iff (!rst_n) (wake_req && !wake_ack) |=> wake_req)
    else $error("SVA-027: o_wake_req fell before the wake acknowledge crossed back");
  a_sva_027_sleep_pend_wake: assert property (@(posedge clk) disable iff (!rst_n)
      ((st == P_SLEEP_PEND) && (ev_trcv || ev_frame)) |=> ((st == P_WAKE_PEND) && wake_req))
    else $error("SVA-027: wake event in SLEEP_PEND lost (state %0d, wake_req %0b)", st, wake_req);
  // bus activity in SLEEP_PEND is the frame that the node still finishes (BUG-653)
  a_sva_027_sleep_pend_bus: assert property (@(posedge clk) disable iff (!rst_n)
      ((st == P_SLEEP_PEND) && ev_bus && !ev_trcv && !ev_frame) |=> (st != P_WAKE_PEND))
    else $error("SVA-027: bus activity in SLEEP_PEND taken as a wake-up");
  a_sva_027_sleep_wake: assert property (@(posedge clk) disable iff (!rst_n)
      ((st == P_SLEEP) && wake_ev) |=> ((st == P_WAKE_PEND) && wake_req))
    else $error("SVA-027: wake event in SLEEP lost (state %0d, wake_req %0b)", st, wake_req);

  // ---- SVA-028 (REQ-PWR-008): o_clkc_stop_ack rises only with the request, INIT, an idle CAN domain (no frame, no
  // Tx request pending), wake_bus = 0 and pn_on = 0 (pn_on as built: 0 without PARA_CANFD_PN_EN); it falls in the
  // clock after the synchronized i_clk_stop_req is low
  wire ok28 = clk_stop_req && init && !frame_active && !tx_pending && !tx_req_pending && !wake_bus_en && !pn_on;
  a_sva_028_rise_cond: assert property (@(posedge clk) disable iff (!rst_n) $rose(clkc_stop_ack) |-> $past(ok28))
    else $error("SVA-028: o_clkc_stop_ack rose with req %0b init %0b frame %0b txp %0b txr %0b wake_bus %0b pn_on %0b",
                $past(clk_stop_req), $past(init), $past(frame_active), $past(tx_pending), $past(tx_req_pending),
                $past(wake_bus_en), $past(pn_on));
  a_sva_028_fall_after_req: assert property (@(posedge clk) disable iff (!rst_n) !clk_stop_req |=> !clkc_stop_ack)
    else $error("SVA-028: o_clkc_stop_ack still high after i_clk_stop_req fell");

  int unsigned cnt_027_req = 0, cnt_027_ack = 0, cnt_027_pend_ev = 0, cnt_027_sleep_ev = 0,
               cnt_028_rise = 0, cnt_028_fall = 0, cnt_028_req_blocked = 0;
  logic wreq_q = 1'b0, ack_q = 1'b0;
  always_ff @(posedge clk) begin
    wreq_q <= wake_req; ack_q <= clkc_stop_ack;
    if (rst_n) begin
      if (wake_req && !wreq_q) begin cnt_027_req <= cnt_027_req + 1; $display("SVA-HIT %m 027_wake_req_rise t=%0t", $time); end
      if (wake_req && wake_ack) begin cnt_027_ack <= cnt_027_ack + 1; $display("SVA-HIT %m 027_ack_while_req t=%0t", $time); end
      if ((st == P_SLEEP_PEND) && (ev_trcv || ev_frame)) begin cnt_027_pend_ev <= cnt_027_pend_ev + 1; $display("SVA-HIT %m 027_ev_in_sleep_pend t=%0t", $time); end
      if ((st == P_SLEEP) && wake_ev) begin cnt_027_sleep_ev <= cnt_027_sleep_ev + 1; $display("SVA-HIT %m 027_ev_in_sleep t=%0t", $time); end
      if (clkc_stop_ack && !ack_q) begin cnt_028_rise <= cnt_028_rise + 1; $display("SVA-HIT %m 028_clkc_ack_rise t=%0t", $time); end
      if (!clkc_stop_ack && ack_q) begin cnt_028_fall <= cnt_028_fall + 1; $display("SVA-HIT %m 028_clkc_ack_fall req=%0b t=%0t", clk_stop_req, $time); end
      if (clk_stop_req && init && (wake_bus_en || pn_on || frame_active || tx_pending || tx_req_pending))
        cnt_028_req_blocked <= cnt_028_req_blocked + 1;
    end
  end
  final $display("SVA-COV %m 027_wake_req_rise=%0d 027_ack_while_req=%0d 027_ev_in_sleep_pend=%0d 027_ev_in_sleep=%0d 028_clkc_ack_rise=%0d 028_clkc_ack_fall=%0d 028_req_init_blocked_clk=%0d",
                 cnt_027_req, cnt_027_ack, cnt_027_pend_ev, cnt_027_sleep_ev, cnt_028_rise, cnt_028_fall, cnt_028_req_blocked);
endmodule

// =====================================================================================================================
// bind statements
// =====================================================================================================================
bind m_canfd_top canfd_sva_top #(
  .CFG_W(LPARA_CANFD_CFG_W), .SAF_LEVEL(PARA_CANFD_SAF_LEVEL), .SAF_RAM_EN(PARA_CANFD_SAF_RAM_EN),
  .SAF_WDT_EN(PARA_CANFD_SAF_WDT_EN), .SAF_REG_EN(PARA_CANFD_SAF_REG_EN), .SAF_LOCK_EN(PARA_CANFD_SAF_LOCK_EN),
  .SAF_CLK_EN(PARA_CANFD_SAF_CLK_EN), .SAF_CNT_EN(PARA_CANFD_SAF_CNT_EN), .SAF_FSM_EN(PARA_CANFD_SAF_FSM_EN),
  .SAF_E2E_EN(PARA_CANFD_SAF_E2E_EN), .SAF_TXC_EN(PARA_CANFD_SAF_TXC_EN), .SAF_TRG_EN(PARA_CANFD_SAF_TRG_EN),
  .SAF_DMA_EN(PARA_CANFD_SAF_DMA_EN), .SAF_INJ_EN(PARA_CANFD_SAF_INJ_EN), .SAF_DUP_EN(PARA_CANFD_SAF_DUP_EN),
  .SAF_SAN_EN(PARA_CANFD_SAF_SAN_EN), .SAF_AUTO_MASK(PARA_CANFD_SAF_AUTO_MASK), .TT_EN(PARA_CANFD_TT_EN),
  .DMA_EN(PARA_CANFD_DMA_EN)
) u_sva_top (
  .clk_can(i_clk_can), .clk_bus(i_clk_bus), .rst_n_can_pin(i_rst_n_can), .rst_n_bus_pin(i_rst_n_bus),
  .rst_n_can(w_rst_n_can), .rst_n_bus(w_rst_n_bus), .ready_can(w_ready_can),
  .init_can(w_init_can), .init_eff_can(w_init_eff_can), .local_stop(reg_local_stop), .init_set_can(w_init_set_can),
  .cfg_can(w_cfg_can), .cfg_bus(u_cdc.i_cfg_bus), .ctrl_init_bus(w_cfd_ctrl_init),
  .can_tx(o_can_tx), .can_tx_b(o_can_tx_b),
  .dma_req_rx0(o_dma_req_rx0), .dma_req_rx1(o_dma_req_rx1), .dma_req_tx(o_dma_req_tx), .dma_req_txe(o_dma_req_txe),
  .mram_req(o_mram_req), .wake_req(o_wake_req), .saf_err(o_saf_err), .irq_0(o_irq_0), .irq_1(o_irq_1),
  .tec(w_tec), .rec(w_rec), .bus_off(w_bus_off), .bus_idle(w_bus_idle), .srst_busy(w_soft_rst_busy_bus),
  .apb_psel(i_apb_psel), .apb_penable(i_apb_penable), .apb_pwrite(i_apb_pwrite), .apb_paddr(i_apb_paddr),
  .saf_sts(u_safe.i_saf_sts_bus), .fault_set(u_safe.o_fault_set_bus), .inj_field(u_safe.i_saf_inj_field),
  .inj_pin(u_safe.i_saf_inj_pin), .run_en_bus(u_safe.i_saf_run_en_bus), .auto_off_bus(u_safe.i_saf_auto_off_bus)
);

bind m_canfd_bsp canfd_sva_bsp u_sva_bsp (
  .clk(i_clk_can), .rst_n(i_rst_n_can), .tx_point(i_tx_point), .sample(i_sample), .init(i_cfd_ctrl_init),
  .ready(i_cdc_ready_can), .rest(i_cfd_ctrl_rest), .timing_valid(i_timing_cfg_valid), .ovl_en(i_cfd_ctrl_ovl_en),
  .rx_full(i_rx_frame_full_can), .tx_permit(i_tx_permit),
  .st(reg_fsm_bsp_current_state), .st_nxt(w_fsm_bsp_nxt_state), .tx_role(reg_tx_role), .tx_start(w_tx_start),
  .tx_join(w_tx_join), .tx_bit_nxt(o_can_tx_nxt), .tx_dyn_stuff(w_tx_dyn_stuff), .frame_fd(reg_frame_fd),
  .frame_niso(reg_frame_niso), .tx_xtd(reg_tx_xtd), .tx_rtr(reg_tx_rtr), .tx_fd(reg_tx_fd), .tx_brs(reg_tx_brs),
  .frame_step(w_frame_step), .wire_bit(w_rx_wire_bit), .err_detect(w_err_detect),
  .interm_count(reg_interm_count), .err_del_count(reg_err_del_count), .field_idx(reg_field_idx),
  .trig_valid(reg_tx_trigger_valid), .owner_tt(reg_tx_owner_tt), .trig_seq(reg_tx_trigger_window_seq),
  .tt_seq(i_tt_window_seq_can)
);

bind m_canfd_btl canfd_sva_btl #(.FD_EN(PARA_CANFD_FD_EN)) u_sva_btl (
  .clk(i_clk_can), .rst_n(i_rst_n_can), .cfg_check(i_cfg_check), .cfg_valid(reg_timing_cfg_valid),
  .nbrp(i_cfd_nbt_nbrp), .nprop(i_cfd_nbt_nprop), .nphs1(i_cfd_nbt_nphs1), .nphs2(i_cfd_nbt_nphs2),
  .nsjw(i_cfd_nbt2_nsjw), .dsjw(i_cfd_nbt2_dsjw), .dbrp(i_cfd_dbt_dbrp), .dprop(i_cfd_dbt_dprop),
  .dphs1(i_cfd_dbt_dphs1), .dphs2(i_cfd_dbt_dphs2), .tx_dom(i_tx_dom), .no_resync(i_no_resync),
  .sync_edge_out(o_sync_edge), .sync_edge_raw(w_sync_edge), .tick(w_tick), .phase_data(reg_phase_data), .err_nom(w_err_nom),
  .edge_accept(w_edge_accept), .edge_noop(w_edge_noop), .soft1(w_soft_seg1), .soft2(w_soft_seg2),
  .t(reg_t), .cell_end(w_cell_end), .len1(reg_len1), .len1_use(w_len1_use), .len2_use(w_len2_use)
);

bind m_canfd_rxh canfd_sva_rxh u_sva_rxh (
  .clk(i_clk_bus), .rst_n(i_rst_n_bus), .srst_req(i_srst_req_bus), .srst_busy(i_srst_busy_bus),
  .ram_req(o_rx_ram_req), .ram_we(o_rx_ram_we), .ram_ack(i_rx_ram_ack), .ram_err(i_rx_ram_err),
  .ram_addr(o_rx_ram_addr), .ram_wdata(o_rx_ram_wdata), .pidx0(o_cfd_rxf0_sts_pidx), .pidx1(o_cfd_rxf1_sts_pidx),
  .nd0_set(o_cfd_rxb_nd0_set), .nd1_set(o_cfd_rxb_nd1_set), .flt_event(o_cfd_rx_ram_flt_event),
  .frame_pop(o_rx_frame_pop), .dsz0(i_cfd_esz_rxf0_dsz), .dsz1(i_cfd_esz_rxf1_dsz), .dszb(i_cfd_esz_rxb_dsz),
  .bad0(w_rxf0_idx_bad), .bad1(w_rxf1_idx_bad)
);

bind m_canfd_txh canfd_sva_txh #(.N(PARA_CANFD_TXBUF_MAX), .IW(LPARA_TXBUF_IDX_W)) u_sva_txh (
  .clk(i_clk_bus), .rst_n(i_rst_n_bus), .state(reg_state), .active_idx(reg_active_idx), .req(w_req_eff),
  .cache_valid(reg_cache_valid), .key_bad(w_key_bad), .hdr0(reg_header0), .hdr1(reg_header1),
  .qmode(i_cfd_txb_cfg_qmode), .exp_en(i_cfd_txp_cfg_exp_en), .prio_mode(i_cfd_txp_cfg_prio_mode),
  .tt_mode_act(i_tt_mode_act_bus), .active_tt(reg_active_tt_trigger), .tt_pending(w_tt_trigger_pending),
  .ded_num(i_cfd_txb_cfg_ded_num), .total_cfg(w_txb_total_cfg)
);

bind m_canfd_dma canfd_sva_dma #(.HS(PARA_CANFD_DMA_HS)) u_sva_dma (
  .clk(i_clk_bus), .rst_n(i_rst_n_bus), .soft_reset(i_soft_rst), .req(o_req), .ack(i_ack),
  .rx0_gidx(i_rx0_gidx), .rx1_gidx(i_rx1_gidx), .txe_gidx(i_txe_gidx), .txf_free(i_txf_free), .txf_pidx(i_txf_pidx),
  .rx0_fill(i_rx0_fill), .rx1_fill(i_rx1_fill), .txe_fill(i_txe_fill)
);

bind m_canfd_tt canfd_sva_tt #(.IW(LPARA_TRIG_IDX_W), .TT_EN(PARA_CANFD_TT_EN)) u_sva_tt (
  .clk(i_clk_can), .rst_n(i_rst_n_can), .init(i_init), .tt_run(w_tt_run), .cache_valid(reg_cache_valid),
  .trig_tick(w_trigger_tick), .ntu_tick(w_ntu_tick), .sched_idx(reg_sched_idx), .trig_mark(w_trigger_mark),
  .cycle_time(reg_cycle_time), .cycle_count(reg_cycle_count), .sync_state(reg_sync_state),
  .rx_valid(i_rx_frame_valid_can), .rx_word0(i_rx_frame_can[31:0]), .ref_xtd(i_ref_xtd), .ref_id(i_ref_id),
  .ref_res_valid(i_tt_ref_result_valid_can), .ref_res_ready(o_tt_ref_result_ready_can),
  .ref_res_success(i_tt_ref_result_success_can)
);

// BUG-602: SVA-007, 015, 021, 026, 027, 028
bind m_canfd_eml canfd_sva_eml u_sva_eml (
  .clk(i_clk_can), .rst_n(i_rst_n_can), .tec(o_tec), .rec(o_rec), .warning(o_err_warning), .passive(o_err_passive),
  .bus_off(o_bus_off)
);

bind m_canfd_bsp canfd_sva_dom u_sva_dom (
  .clk(i_clk_can), .rst_n(i_rst_n_can), .sample(i_sample), .wire_bit(w_rx_wire_bit), .dom_lim(i_cfd_dom_cfg_dom_lim),
  .dom_count(reg_dom_count), .dom_stk(o_sts_dom_stk), .evt_dom_to(o_evt_dom_to)
);

bind m_canfd_top canfd_sva_txpin u_sva_txpin (
  .clk(i_clk_can), .rst_n(w_rst_n_can), .can_tx(o_can_tx), .can_tx_b(o_can_tx_b), .tx_point(w_tx_point),
  .init_eff(w_init_eff_can), .ready(w_ready_can), .bus_off(w_bus_off), .mon(w_cfg_can[6]), .rest(w_cfg_can[10]),
  .silent(w_pwr_silent), .bsp_st(u_bsp.reg_fsm_bsp_current_state), .pwr_st(u_pwr.reg_fsm_pwr_current_state),
  .rx_valid(u_bsp.o_rx_frame_valid_can), .frame_active(w_frame_active)
);

bind m_canfd_pwr canfd_sva_pwr u_sva_pwr (
  .clk(i_clk_can), .rst_n(i_rst_n_can), .st(reg_fsm_pwr_current_state), .wake_req(o_wake_req), .wake_ack(i_wake_ack),
  .ev_bus(i_wake_bus_event), .ev_trcv(i_wake_trcv_event), .ev_frame(i_wake_frame_event),
  .clk_stop_req(i_clk_stop_req), .init(i_init), .frame_active(i_frame_active), .tx_pending(i_tx_pending),
  .tx_req_pending(i_tx_req_pending), .wake_bus_en(i_wake_bus_en), .pn_on(i_pn_on), .clkc_stop_ack(o_clkc_stop_ack)
);

// ---------------------------------------------------------------------------------------------------------------------
// SVA-003 (BUG-605, REQ-MSG-001, REQ-MSG-022, REQ-IF-002): external message RAM port. The range checks of the row are
// covered by a_sva_017_precheck_* and by the unit tests cova_mram_*, cova_txh_ramerr and cova_rxh_*.
module canfd_sva_mram_port #(parameter int AW = 14) (
  input logic          clk, rst_n, wdt_en,
  input logic          req, we, ack,
  input logic [AW-1:0] addr,
  input logic [31:0]   wdata,
  input logic [3:0]    be
);
  // the access watchdog may end a request without an acknowledge, so the hold rule applies while it is off
  a_sva_003_hold_until_ack: assert property (@(posedge clk) disable iff (!rst_n)
      (req && !ack && !wdt_en) |=> (req && $stable({we, addr, be}) && (!we || $stable(wdata))))
    else $error("SVA-003: message RAM request changed before its acknowledge");
  a_sva_003_idle_after_ack: assert property (@(posedge clk) disable iff (!rst_n) (req && ack) |=> !req)
    else $error("SVA-003: no idle clock after an acknowledged message RAM access");
  int unsigned cnt_003_acc = 0, cnt_003_wait = 0;
  always_ff @(posedge clk) if (rst_n) begin
    if (req && ack) cnt_003_acc <= cnt_003_acc + 1;
    if (req && !ack && !wdt_en) cnt_003_wait <= cnt_003_wait + 1;
  end
  final $display("SVA-COV %m 003_accesses=%0d 003_wait_clocks=%0d", cnt_003_acc, cnt_003_wait);
endmodule
bind m_canfd_mram canfd_sva_mram_port #(.AW(PARA_CANFD_MRAM_AW)) u_sva_mram_port (
  .clk(i_clk_bus), .rst_n(i_rst_n_bus), .wdt_en(i_wdt_en), .req(o_mram_req), .we(o_mram_we), .ack(i_mram_ack),
  .addr(o_mram_addr), .wdata(o_mram_wdata), .be(o_mram_be)
);

// ---------------------------------------------------------------------------------------------------------------------
// SVA-018 (BUG-605, REQ-MSG-015) and the Tx words of REQ-MSG-021 (TEST-069)
module canfd_sva_txh_req #(parameter int N = 32, parameter int IW = 5, parameter int FW = 640) (
  input logic          clk, rst_n,
  input logic [3:0]    state,
  input logic [IW-1:0] active_idx,
  input logic [31:0]   req_csr, creq, conf, per, clr_pend,
  input logic          srst_clear,
  input logic          ram_req, ram_we,
  input logic [31:0]   ram_addr,
  input logic [15:0]   txe_start,
  input logic [5:0]    txe_num,
  input logic [31:0]   hdr1 [N-1:0],
  input logic          evt_flt,
  input logic          frame_valid,
  input logic [FW-1:0] frame
);
  localparam logic [3:0] ST_IDLE = 4'd0, ST_FETCH_REQ = 4'd5, ST_SEND = 4'd7;
  logic [3:0]  state_q;
  logic [31:0] req_q, creq_q, conf_q, per_q, pend_q;
  logic [31:0] conf_seen;   // the hardware clears the confirm bit when it takes it; a retry of the same request needs no new one
  logic [IW-1:0] idx_q;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q <= ST_IDLE; req_q <= '0; creq_q <= '0; conf_q <= '0; per_q <= '0; pend_q <= '0; idx_q <= '0;
      conf_seen <= '0;
    end else begin
      state_q <= state; req_q <= req_csr; creq_q <= creq; conf_q <= conf; per_q <= per; pend_q <= clr_pend; idx_q <= active_idx;
      conf_seen <= (conf_seen | conf) & (req_csr | per);
    end
  end
  // the only writes of the Tx handler go to the Tx event section (at most 3 words per element), never to a Tx buffer
  a_sva_018_write_in_txe: assert property (@(posedge clk) disable iff (!rst_n)
      (ram_req && ram_we) |-> ((ram_addr >= 32'(txe_start)) && (ram_addr < (32'(txe_start) + 32'd3 * 32'(txe_num)))))
    else $error("SVA-018: Tx handler writes address %h outside the Tx event section", ram_addr);
  // a frame without data goes from IDLE to SEND without a data fetch
  wire fetch_start = ((state == ST_FETCH_REQ) || (state == ST_SEND)) && (state_q == ST_IDLE);
  a_sva_018_fetch_requested: assert property (@(posedge clk) disable iff (!rst_n)
      fetch_start |-> (req_q[5'(active_idx)] || per_q[5'(active_idx)]))
    else $error("SVA-018: buffer %0d fetched without a request", active_idx);
  a_sva_018_fetch_confirmed: assert property (@(posedge clk) disable iff (!rst_n)
      (fetch_start && hdr1[active_idx][22]) |-> (conf_q[5'(active_idx)] || conf_seen[5'(active_idx)]))
    else $error("SVA-018: trigger-transmit buffer %0d fetched without the data confirmation", active_idx);
  // a request clear starts only for the active buffer (result, or cancellation), a cancelled buffer, a range fault
  // or the software reset
  wire [31:0] clr_rise = clr_pend & ~pend_q;
  wire [31:0] idx_bit  = (state_q != ST_IDLE) ? (32'd1 << idx_q) : 32'd0;
  a_sva_018_clear_cause: assert property (@(posedge clk) disable iff (!rst_n)
      (clr_rise != 32'd0) |-> (srst_clear || evt_flt || ((clr_rise & ~(idx_bit | creq_q)) == 32'd0)))
    else $error("SVA-018: request clear %h without a result, a cancellation or a fault", clr_rise);
  // REQ-MSG-021: words 2 and 3 of a Tx frame record are zero
  a_txw23_zero: assert property (@(posedge clk) disable iff (!rst_n) frame_valid |-> (frame[127:64] == 64'd0))
    else $error("REQ-MSG-021: words 2-3 of the Tx frame record are %h", frame[127:64]);
  int unsigned cnt_018_fetch = 0, cnt_018_trtx = 0, cnt_018_clr = 0, cnt_018_wr = 0, cnt_021_tx = 0;
  always_ff @(posedge clk) if (rst_n) begin
    if (fetch_start) cnt_018_fetch <= cnt_018_fetch + 1;
    if (fetch_start && hdr1[active_idx][22]) cnt_018_trtx <= cnt_018_trtx + 1;
    if (clr_rise != 32'd0) cnt_018_clr <= cnt_018_clr + 1;
    if (ram_req && ram_we) cnt_018_wr <= cnt_018_wr + 1;
    if (frame_valid) cnt_021_tx <= cnt_021_tx + 1;
  end
  final $display("SVA-COV %m 018_fetches=%0d 018_trtx=%0d 018_clears=%0d 018_event_write_clocks=%0d 021_tx_valid_clocks=%0d",
                 cnt_018_fetch, cnt_018_trtx, cnt_018_clr, cnt_018_wr, cnt_021_tx);
endmodule
bind m_canfd_txh canfd_sva_txh_req #(.N(PARA_CANFD_TXBUF_MAX), .IW(LPARA_TXBUF_IDX_W), .FW(LPARA_FRAME_W)) u_sva_txh_req (
  .clk(i_clk_bus), .rst_n(i_rst_n_bus), .state(reg_state), .active_idx(reg_active_idx), .req_csr(i_cfd_txb_req_req),
  .creq(i_cfd_txb_cancel_creq), .conf(i_cfd_txb_trtx_conf), .per(i_cfd_ttb_per_per), .clr_pend(reg_req_clear_pending),
  .srst_clear(reg_srst_clear), .ram_req(o_tx_ram_req), .ram_we(o_tx_ram_we), .ram_addr(o_tx_ram_addr),
  .txe_start(i_cfd_txe_cfg_start), .txe_num(i_cfd_txe_cfg_num), .hdr1(reg_header1), .evt_flt(o_evt_ram_flt),
  .frame_valid(o_tx_frame_valid_bus), .frame(o_tx_frame_bus)
);

// REQ-MSG-021 (TEST-069), Rx direction: word 3 and the BUS-only fields of word 1 (ANMF, filter index, generation) are
// zero in the record that the frame engine gives to the CDC; the Rx handler inserts them before the message RAM store.
module canfd_sva_rx_bundle #(parameter int FW = 640) (
  input logic clk, rst_n, valid,
  input logic [FW-1:0] frame
);
  a_rxw3_zero: assert property (@(posedge clk) disable iff (!rst_n) valid |-> (frame[127:96] == 32'd0))
    else $error("REQ-MSG-021: word 3 of the Rx frame record is %h", frame[127:96]);
  a_rxw1_bus_fields_zero: assert property (@(posedge clk) disable iff (!rst_n)
      valid |-> ((frame[63:54] == 10'd0) && (frame[47:32] == 16'd0)))
    else $error("REQ-MSG-021: BUS-only fields of word 1 of the Rx frame record are %h", frame[63:32]);
  int unsigned cnt_021_rx = 0;
  always_ff @(posedge clk) if (rst_n && valid) cnt_021_rx <= cnt_021_rx + 1;
  final $display("SVA-COV %m 021_rx_frames=%0d", cnt_021_rx);
endmodule
bind m_canfd_bsp canfd_sva_rx_bundle #(.FW(LPARA_CANFD_FRAME_W)) u_sva_rx_bundle (
  .clk(i_clk_can), .rst_n(i_rst_n_can), .valid(o_rx_frame_valid_can), .frame(o_rx_frame_can)
);

// =====================================================================================================================
// Control and command rules (BUG-632 to BUG-637, 2026-12-28), checked in every system test
// =====================================================================================================================
// SVA-031: a bit of a Tx command register changes only for its two causes: a written 1 sets it, the hardware clears it.
module canfd_sva_cmdreg (
  input logic        clk, rst_n, psel, penable, pwrite,
  input logic [15:0] paddr,
  input logic [31:0] pwdata, req, creq, conf, req_clr, creq_clr, conf_clr
);
  logic [31:0] s_req = 0, s_creq = 0, s_conf = 0, req_q = 0, creq_q = 0, conf_q = 0, rc_q = 0, cc_q = 0, fc_q = 0;
  int age_r = 0, age_c = 0, age_f = 0;
  int unsigned cnt_031_part = 0, cnt_031_set = 0, cnt_031_clr = 0;
  wire wr = psel & penable & pwrite;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      s_req <= 0; s_creq <= 0; s_conf <= 0; req_q <= 0; creq_q <= 0; conf_q <= 0; rc_q <= 0; cc_q <= 0; fc_q <= 0;
    end else begin
      req_q <= req; creq_q <= creq; conf_q <= conf; rc_q <= req_clr; cc_q <= creq_clr; fc_q <= conf_clr;
      // the ones written in the last clocks
      if (wr && paddr == 16'h00A0) begin s_req <= pwdata; age_r <= 0; if ((req & ~pwdata) != 0) cnt_031_part <= cnt_031_part + 1; end
      else if (age_r < 8) age_r <= age_r + 1; else s_req <= 0;
      if (wr && paddr == 16'h00A4) begin s_creq <= pwdata; age_c <= 0; end
      else if (age_c < 8) age_c <= age_c + 1; else s_creq <= 0;
      if (wr && paddr == 16'h00B8) begin s_conf <= pwdata; age_f <= 0; end
      else if (age_f < 8) age_f <= age_f + 1; else s_conf <= 0;
      if ((req & ~req_q) != 0) cnt_031_set <= cnt_031_set + 1;
      if ((~req & req_q) != 0) cnt_031_clr <= cnt_031_clr + 1;
    end
  end
  a_sva_031_req_fall: assert property (@(posedge clk) disable iff (!rst_n) (req_q & ~req & ~rc_q) == 32'd0)
    else $error("SVA-031: cfd_txb_req %h -> %h without a hardware clear", req_q, req);
  a_sva_031_creq_fall: assert property (@(posedge clk) disable iff (!rst_n) (creq_q & ~creq & ~cc_q) == 32'd0)
    else $error("SVA-031: cfd_txb_cancel %h -> %h without a hardware clear", creq_q, creq);
  a_sva_031_conf_fall: assert property (@(posedge clk) disable iff (!rst_n) (conf_q & ~conf & ~fc_q) == 32'd0)
    else $error("SVA-031: cfd_txb_trtx %h -> %h without a hardware clear", conf_q, conf);
  a_sva_031_req_rise: assert property (@(posedge clk) disable iff (!rst_n) (req & ~req_q & ~s_req) == 32'd0)
    else $error("SVA-031: cfd_txb_req %h -> %h without a written 1", req_q, req);
  a_sva_031_creq_rise: assert property (@(posedge clk) disable iff (!rst_n) (creq & ~creq_q & ~s_creq) == 32'd0)
    else $error("SVA-031: cfd_txb_cancel %h -> %h without a written 1", creq_q, creq);
  a_sva_031_conf_rise: assert property (@(posedge clk) disable iff (!rst_n) (conf & ~conf_q & ~s_conf) == 32'd0)
    else $error("SVA-031: cfd_txb_trtx %h -> %h without a written 1", conf_q, conf);
  final $display("SVA-COV %m 031_partial_writes=%0d 031_sets=%0d 031_clears=%0d", cnt_031_part, cnt_031_set, cnt_031_clr);
endmodule
bind m_canfd_top canfd_sva_cmdreg u_sva_cmdreg (
  .clk(i_clk_bus), .rst_n(w_rst_n_bus), .psel(i_apb_psel), .penable(i_apb_penable), .pwrite(i_apb_pwrite),
  .paddr(16'(i_apb_paddr)), .pwdata(i_apb_pwdata), .req(w_cfd_txb_req_req), .creq(w_cfd_txb_cancel_creq),
  .conf(w_cfd_txb_trtx_conf), .req_clr({32{w_req_hw_we}} & ~w_req_hw_wdata),
  .creq_clr({32{w_cancel_hw_we}} & ~w_cancel_hw_wdata), .conf_clr({32{w_confirm_hw_we}} & ~w_confirm_hw_wdata)
);

// SVA-032: an INIT written by software takes effect in the CAN domain only outside a frame, an error flag (26) and an
//          overload flag (28); the state in which it was
//          requested is a coverage bin. The source of INIT is taken with the BUS clock, in which cfd_ctrl.init is
//          loaded: the hardware load pulse is too short for the CAN clock. SVA-033: a node with a rejected timing tuple shows init = 1.
module canfd_sva_initfrm (
  input logic       clk, rst_n, clk_bus, rst_n_bus, init_bus, hw_set_bus, local_stop, init_eff, timing_ok,
  input logic [4:0] state
);
  logic init_q = 0, eff_q = 0, sw = 0, sw_q = 0;
  int rej = 0;
  int unsigned cov_state [32];
  int unsigned hit;
  initial for (int i = 0; i < 32; i++) cov_state[i] = 0;
  // sw: INIT rose without a hardware request; a later hardware request ends the waiting time too
  always_ff @(posedge clk_bus) begin
    if (!rst_n_bus) begin init_q <= 1; sw <= 0; end
    else begin
      init_q <= init_bus;
      if (hw_set_bus || !init_bus) sw <= 0;
      else if (!init_q) sw <= 1;
    end
  end
  always_ff @(posedge clk) begin
    if (!rst_n) begin eff_q <= 1; sw_q <= 0; rej <= 0; end
    else begin
      eff_q <= init_eff; sw_q <= sw;
      if (sw && !sw_q) cov_state[state] <= cov_state[state] + 1;
      rej <= (!timing_ok && !init_bus && !init_eff) ? rej + 1 : 0;
    end
  end
  a_sva_032_frame_completed: assert property (@(posedge clk) disable iff (!rst_n)
      (init_eff && !eff_q && sw && !local_stop) |-> !(((state >= 5'd2) && (state <= 5'd23)) || state == 5'd26 || state == 5'd28))
    else $error("SVA-032: a software INIT cuts the frame in state %0d", state);
  a_sva_033_rejected_init: assert property (@(posedge clk) disable iff (!rst_n) rej < 64)
    else $error("SVA-033: rejected timing tuple with cfd_ctrl.init = 0");
  final begin
    hit = 0;
    for (int i = 2; i <= 24; i++) if (cov_state[i] != 0) hit++;
    $display("SVA-COV %m 032_init_in_frame_states=%0d_of_23", hit);
  end
endmodule
bind m_canfd_top canfd_sva_initfrm u_sva_initfrm (
  .clk(i_clk_can), .rst_n(w_rst_n_can), .clk_bus(i_clk_bus), .rst_n_bus(w_rst_n_bus), .init_bus(w_cfd_ctrl_init),
  .hw_set_bus(w_init_set_bus | reg_init_req_bus | w_tt_s3_bus | w_timing_rej_bus), .local_stop(reg_local_stop),
  .init_eff(w_init_eff_can), .timing_ok(w_timing_cfg_valid),
  .state(u_bsp.reg_fsm_bsp_current_state)
);

// SVA-034: a sleeping node leaves the sleep when software clears sleep_req.
module canfd_sva_slpreq (input logic clk, rst_n, sleep, sleep_req);
  int n = 0;
  always_ff @(posedge clk) n <= (rst_n && sleep && !sleep_req) ? n + 1 : 0;
  a_sva_034_sleep_exit: assert property (@(posedge clk) disable iff (!rst_n) n < 8)
    else $error("SVA-034: the node stays asleep with sleep_req = 0");
endmodule
bind m_canfd_pwr canfd_sva_slpreq u_sva_slpreq (.clk(i_clk_can), .rst_n(i_rst_n_can), .sleep(o_sleep), .sleep_req(i_sleep_req));

// SVA-035: at most two overload frames that the node starts by itself follow each other (ISO 11898-1). A reactive overload
//          flag, after a dominant bit in the intermission or the delimiter, does not count.
module canfd_sva_ovlrow (input logic clk, rst_n, sample, wire_bit, input logic [4:0] state);
  logic [4:0] q = 0;
  logic last = 1;
  int row = 0;
  always_ff @(posedge clk) begin
    q <= state;
    if (sample) last <= wire_bit;
    if (!rst_n || (state == 5'd3 && q != 5'd3)) row <= 0;
    else if (state == 5'd28 && q == 5'd24 && last) row <= row + 1;
  end
  a_sva_035_two_overloads: assert property (@(posedge clk) disable iff (!rst_n) row <= 2)
    else $error("SVA-035: %0d own overload frames in a row", row);
endmodule
bind m_canfd_bsp canfd_sva_ovlrow u_sva_ovlrow (.clk(i_clk_can), .rst_n(i_rst_n_can), .sample(i_sample),
  .wire_bit(w_rx_wire_bit), .state(reg_fsm_bsp_current_state));

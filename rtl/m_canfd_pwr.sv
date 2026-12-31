/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Controls normal, sleep-pending, sleep, wake-pending and restart states;
 *                gates transmission, selects one CAN pin pair, and keeps the inactive
 *                transmit output recessive.
 * DEC IDs      : DEC-013, DEC-015, DEC-045, DEC-046, DEC-047, DEC-089, DEC-112, DEC-138, DEC-171
 */
`timescale 1ns/1ps

module m_canfd_pwr #(
  // Parameter Description: enable the selectable secondary CAN pin pair.
  // Parameter values: 0 = primary pair only, 1 = primary or secondary pair; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_RED_EN = 32'd1,
  localparam logic [31:0] LPARA_PWR_NORMAL = 32'd0,
  localparam logic [31:0] LPARA_PWR_SLEEP_PEND = 32'd1,
  localparam logic [31:0] LPARA_PWR_SLEEP = 32'd2,
  localparam logic [31:0] LPARA_PWR_WAKE_PEND = 32'd3,
  localparam logic [31:0] LPARA_PWR_RESTART = 32'd4,
  localparam logic [31:0] LPARA_TRCV_DIV = 32'd63
) (
  // Clock and reset
  input  wire         i_clk_can,
  input  wire         i_rst_n_can,

  // Controller and bus activity
  input  wire         i_init,
  input  wire         i_bus_idle,
  input  wire         i_frame_active,
  input  wire         i_tx_pending,
  input  wire         i_tx_req_pending,
  input  wire         i_tt_active,
  input  wire         i_bus_sel_cfg,
  input  wire         i_can_rx,
  input  wire         i_can_rx_b,
  input  wire         i_can_tx,

  // Sleep, wake-up and transceiver controls
  input  wire         i_sleep_req,
  input  wire         i_wake_bus_en,
  input  wire         i_pn_active,
  input  wire         i_pn_on,
  input  wire         i_wake_bus_event,
  input  wire         i_wake_trcv_event,
  input  wire         i_wake_frame_event,
  input  wire         i_wake_ack,
  input  wire         i_trcv_on,
  input  wire         i_trcv_auto,
  input  wire  [15:0] i_trcv_delay,

  // Clock-stop request already synchronized to CLK-CAN
  input  wire         i_clk_stop_req,

  // CAN start permission and power status
  output logic        o_tx_permit,
  output logic        o_sleep,
  output logic        o_silent,
  output logic        o_reinteg,
  output logic        o_wake_req,
  output logic        o_wake_pend,
  output logic        o_wake_src_bus,
  output logic        o_wake_src_trcv,
  output logic        o_wake_src_wuf,
  output logic        o_sleep_blocked,
  output logic        o_trcv_en,
  output logic        o_bus_sel,
  output logic        o_can_rx,
  output logic        o_can_tx,
  output logic        o_can_tx_b,
  output logic        o_clk_stop_ack,
  output logic        o_clkc_stop_ack,

  // One-clock pulses: INIT request of the clock stop, end of wake_ack, end of sleep_req
  output logic        o_init_set_clk,
  output logic        o_wake_ack_done,
  output logic        o_sleep_req_done
);

  typedef enum logic [2:0] {
    ENUM_ST_NORMAL     = LPARA_PWR_NORMAL[2:0],
    ENUM_ST_SLEEP_PEND = LPARA_PWR_SLEEP_PEND[2:0],
    ENUM_ST_SLEEP      = LPARA_PWR_SLEEP[2:0],
    ENUM_ST_WAKE_PEND  = LPARA_PWR_WAKE_PEND[2:0],
    ENUM_ST_RESTART    = LPARA_PWR_RESTART[2:0]
  } pwr_state_type_def;

  pwr_state_type_def reg_fsm_pwr_current_state;
  pwr_state_type_def w_fsm_pwr_nxt_state;
  logic [5:0] reg_trcv_div;
  logic [15:0] reg_trcv_count;
  logic reg_trcv_delay_done;
  logic reg_bus_sel;
  logic reg_wake_req;
  logic reg_wake_src_bus;
  logic reg_wake_src_trcv;
  logic reg_wake_src_wuf;
  logic reg_sleep_blocked;
  logic reg_clk_stop_ack;
  logic reg_trcv_en;
  logic reg_clkc_stop_ack;
  logic reg_stop_cond_d;
  logic reg_wake_ack_done;
  logic reg_sleep_req_done;
  logic w_stop_cond;
  logic w_tx_busy;
  logic w_wake_listen;
  logic w_sleep_refuse;
  logic w_wake_bus_ev;
  logic w_wake_trcv_ev;
  logic w_wake_frame_ev;
  logic w_wake_sw_ev;
  logic reg_refuse_done;
  logic reg_sleep_refused;
  logic w_bus_sel_eff;
  logic w_restart_active;
  logic w_trcv_delay_complete;
  logic w_trcv_div_terminal;

  // Decode the registered power state and expose retained wake/control status.
  assign o_sleep = (reg_fsm_pwr_current_state == ENUM_ST_SLEEP);
  // The frame engine listens without driving, acknowledging or storing from the sleep entry until
  // the restart is over; INIT is not used so that the wake-up frame filter keeps its bit stream
  assign o_silent = (reg_fsm_pwr_current_state == ENUM_ST_SLEEP) |
                    (reg_fsm_pwr_current_state == ENUM_ST_WAKE_PEND) |
                    (reg_fsm_pwr_current_state == ENUM_ST_RESTART);
  // REQ-PWR-006 (BUG-652): the bus integration starts again after the transceiver start-up time; the
  // recessive bits seen before the acknowledge do not count
  assign o_reinteg = (reg_fsm_pwr_current_state == ENUM_ST_RESTART) & ~reg_trcv_delay_done;
  // A Tx request counts as pending from its request bit on, not only after its frame crossed
  assign w_tx_busy = i_tx_pending | i_tx_req_pending;
  // The wake detector works only while the node sleeps or is about to (10.15.5)
  assign w_wake_listen = (reg_fsm_pwr_current_state == ENUM_ST_SLEEP_PEND) |
                         (reg_fsm_pwr_current_state == ENUM_ST_SLEEP);
  // Gate the three wake events with the detector enable. Bus activity counts only in SLEEP: in
  // SLEEP_PEND it belongs to the frame that the node still finishes (REQ-PWR-004, BUG-653)
  assign w_wake_bus_ev = i_wake_bus_event & (reg_fsm_pwr_current_state == ENUM_ST_SLEEP);
  assign w_wake_trcv_ev = i_wake_trcv_event & w_wake_listen;
  assign w_wake_frame_ev = i_wake_frame_event & w_wake_listen;
  // BUG-634: software that clears sleep_req wakes the sleeping node; no source flag is set
  assign w_wake_sw_ev = (reg_fsm_pwr_current_state == ENUM_ST_SLEEP) & ~i_sleep_req;
  // A sleep request is refused in the normal state with a Tx request pending or a TT mode active
  assign w_sleep_refuse = (reg_fsm_pwr_current_state == ENUM_ST_NORMAL) & i_sleep_req &
                          (i_tt_active | w_tx_busy);
  // Show the wake status, retained until the software acknowledge
  assign o_wake_pend = (reg_fsm_pwr_current_state == ENUM_ST_WAKE_PEND);
  assign o_wake_req = reg_wake_req;
  assign o_wake_src_bus = reg_wake_src_bus;
  assign o_wake_src_trcv = reg_wake_src_trcv;
  assign o_wake_src_wuf = reg_wake_src_wuf;
  assign o_sleep_blocked = reg_sleep_blocked;

  // Without the redundant bus pair the selection stays at the primary pair
  assign w_bus_sel_eff = (PARA_CANFD_RED_EN != 32'd0) ? reg_bus_sel : 1'b0;
  // Route the protocol bit and receive pin only through the selected bus pair.
  assign o_bus_sel = w_bus_sel_eff;
  assign o_can_rx = w_bus_sel_eff ? i_can_rx_b : i_can_rx;
  assign o_can_tx = w_bus_sel_eff ? 1'b1 : i_can_tx;
  assign o_can_tx_b = w_bus_sel_eff ? i_can_tx : 1'b1;
  // BUG-419: registered output (REQ-RTL-002): decode of the next power state, so it follows the
  // state register
  assign o_trcv_en = reg_trcv_en;

  // Power logic permits transmission in normal mode; TTCAN applies its separate window gate.
  assign o_tx_permit = (reg_fsm_pwr_current_state == ENUM_ST_NORMAL) & ~i_init;
  // Show the registered clock-stop acknowledges of the BUS clock and the CAN clock
  assign o_clk_stop_ack = reg_clk_stop_ack;
  assign o_clkc_stop_ack = reg_clkc_stop_ack;
  // A clock stop request needs INIT: ask for it once, when idle with nothing pending.
  // BUG-402: not while the partial-network filter listens (sleep-pending or sleep with pn_on):
  // INIT would stop it
  assign w_stop_cond = i_clk_stop_req & i_bus_idle & ~i_frame_active & ~w_tx_busy & ~i_init &
                       ~(w_wake_listen & i_pn_on);
  // Pulse the INIT request in the first clock of the stop condition
  assign o_init_set_clk = w_stop_cond & ~reg_stop_cond_d;
  // The done pulse ends wake_ack
  assign o_wake_ack_done = reg_wake_ack_done | reg_refuse_done;
  // BUG-639: sleep_req ends at the acknowledge of a wake-up and when the request was refused; an
  // acknowledge in another state keeps it, because sleep_req = 0 wakes the node
  assign o_sleep_req_done = reg_sleep_req_done | reg_refuse_done;

  // Select power-state transitions while preserving the wake source for software.
  always_comb begin : p_com_pwr_nxt_state
    w_fsm_pwr_nxt_state = reg_fsm_pwr_current_state;
    casez (reg_fsm_pwr_current_state)
      ENUM_ST_NORMAL: begin
        // BUG-404: a refused request does not enter the sleep later while sleep_req is still high
        casez ({i_sleep_req & ~reg_sleep_refused, i_tt_active, w_tx_busy})
          3'b100: w_fsm_pwr_nxt_state = ENUM_ST_SLEEP_PEND;
          default: w_fsm_pwr_nxt_state = ENUM_ST_NORMAL;
        endcase
      end
      ENUM_ST_SLEEP_PEND: begin
        // A Tx request that crossed after the sleep decision (RV-004) refuses the sleep late:
        // NORMAL then raises the refusal flag and ends sleep_req (DEC-171).
        // BUG-634: software that clears sleep_req before the sleep withdraws the request
        casez ({(w_wake_bus_ev | w_wake_trcv_ev | w_wake_frame_ev),
                (i_tt_active | w_tx_busy | ~i_sleep_req),
                (~i_frame_active & i_bus_idle)})
          3'b1??: w_fsm_pwr_nxt_state = ENUM_ST_WAKE_PEND;
          3'b01?: w_fsm_pwr_nxt_state = ENUM_ST_NORMAL;
          3'b001: w_fsm_pwr_nxt_state = ENUM_ST_SLEEP;
          default: begin end
        endcase
      end
      ENUM_ST_SLEEP: begin
        if (w_wake_bus_ev || w_wake_trcv_ev || w_wake_frame_ev || w_wake_sw_ev)
          w_fsm_pwr_nxt_state = ENUM_ST_WAKE_PEND;
      end
      ENUM_ST_WAKE_PEND: begin
        if (i_wake_ack)
          w_fsm_pwr_nxt_state = ENUM_ST_RESTART;
      end
      ENUM_ST_RESTART: begin
        if (!i_init && reg_trcv_delay_done && i_bus_idle && !i_sleep_req)
          w_fsm_pwr_nxt_state = ENUM_ST_NORMAL;
      end
      default: begin   // COV: unused state codes 5..7
        w_fsm_pwr_nxt_state = ENUM_ST_NORMAL;
      end
    endcase
  end

  // Keep the FSM state in its own sequential process for synthesis extraction.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_pwr_state
    if (!i_rst_n_can)
      reg_fsm_pwr_current_state <= ENUM_ST_NORMAL;
    else
      reg_fsm_pwr_current_state <= w_fsm_pwr_nxt_state;
  end

  // Retain wake causes until software acknowledges the wake request; the acknowledge wins over a
  // new event of the same clock.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_wake_sts
    if (!i_rst_n_can) begin
      reg_wake_req <= 1'b0;
      reg_wake_src_bus <= 1'b0;
      reg_wake_src_trcv <= 1'b0;
      reg_wake_src_wuf <= 1'b0;
      reg_sleep_blocked <= 1'b0;
    end else begin
      if (i_wake_ack)
        reg_sleep_blocked <= 1'b0;
      else if (w_sleep_refuse)
        reg_sleep_blocked <= 1'b1;
      // BUG-659: a new wake event has priority over an acknowledge that has nothing to acknowledge
      if (w_wake_bus_ev)
        reg_wake_src_bus <= 1'b1;
      else if (i_wake_ack)
        reg_wake_src_bus <= 1'b0;
      if (w_wake_trcv_ev)
        reg_wake_src_trcv <= 1'b1;
      else if (i_wake_ack)
        reg_wake_src_trcv <= 1'b0;
      if (w_wake_frame_ev)
        reg_wake_src_wuf <= 1'b1;
      else if (i_wake_ack)
        reg_wake_src_wuf <= 1'b0;
      if (w_wake_bus_ev || w_wake_trcv_ev || w_wake_frame_ev || w_wake_sw_ev)
        reg_wake_req <= 1'b1;
      else if (i_wake_ack)
        reg_wake_req <= 1'b0;
    end
  end

  // Qualify the transceiver delay counter and its terminal conditions.
  assign w_restart_active = (reg_fsm_pwr_current_state == ENUM_ST_RESTART) &
                            (i_trcv_on | i_trcv_auto);
  // Compare the counter with the configured delay and identify its prescale boundary.
  assign w_trcv_delay_complete = (reg_trcv_count >= i_trcv_delay);
  assign w_trcv_div_terminal = (reg_trcv_div == LPARA_TRCV_DIV[5:0]);

  // Wait the programmed transceiver startup delay in units of 64 CAN clocks.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_trcv_delay
    if (!i_rst_n_can) begin
      reg_trcv_div <= '0;
      reg_trcv_count <= '0;
      reg_trcv_delay_done <= 1'b0;
    end else if ((reg_fsm_pwr_current_state == ENUM_ST_RESTART) && !(i_trcv_on || i_trcv_auto)) begin
      // No transceiver control: there is no start-up time to wait for
      reg_trcv_delay_done <= 1'b1;
    end else begin
      casez ({w_restart_active, w_trcv_delay_complete, w_trcv_div_terminal})
        3'b0??: begin
          reg_trcv_div <= '0;
          reg_trcv_count <= '0;
          reg_trcv_delay_done <= 1'b0;
        end
        3'b11?: begin
          reg_trcv_delay_done <= 1'b1;
        end
        3'b101: begin
          reg_trcv_div <= '0;
          reg_trcv_count <= reg_trcv_count + 16'd1;
        end
        3'b100: begin
          reg_trcv_div <= reg_trcv_div + 6'd1;
        end
        default: begin   // COV: casez patterns 0??, 11?, 101, 100 cover all 8 values
          reg_trcv_div <= reg_trcv_div;
          reg_trcv_count <= reg_trcv_count;
          reg_trcv_delay_done <= reg_trcv_delay_done;
        end
      endcase
    end
  end

  // Enable the transceiver in the states that use the bus, when it is switched on (BUG-419)
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_trcv_en
    if (!i_rst_n_can)
      reg_trcv_en <= 1'b0;
    else
      reg_trcv_en <= ((w_fsm_pwr_nxt_state == ENUM_ST_NORMAL) |
                      (w_fsm_pwr_nxt_state == ENUM_ST_SLEEP_PEND) |
                      (w_fsm_pwr_nxt_state == ENUM_ST_RESTART)) &
                     (i_trcv_on | i_trcv_auto);
  end

  // Change the active bus pair only while the bus is idle or INIT is asserted.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_bus_sel
    if (!i_rst_n_can)
      reg_bus_sel <= 1'b0;
    else if (i_init || (i_bus_idle && !i_frame_active))
      reg_bus_sel <= i_bus_sel_cfg;
  end

  // Hold acknowledgements; CAN stop is disallowed when a clocked wake source is active.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_clk_stop
    if (!i_rst_n_can) begin
      reg_clk_stop_ack <= 1'b0;
      reg_clkc_stop_ack <= 1'b0;
    end else begin
      // With INIT set the frame engine is in the integration state, not the idle state: only a
      // frame in progress keeps the acknowledges down
      // BUG-402: the sleep state with the partial-network filter active replaces INIT for the BUS
      // clock stop;
      // BUG-409: no acknowledge with a Tx request pending; the CAN clock stop needs pn_on = 0
      reg_clk_stop_ack <= i_clk_stop_req & (i_init | i_pn_active) & ~i_frame_active & ~w_tx_busy;
      reg_clkc_stop_ack <= i_clk_stop_req & i_init & ~i_frame_active & ~w_tx_busy &
                           ~i_wake_bus_en & ~i_pn_on;
    end
  end

  // Remember the stop condition; build the done pulses of wake_ack and sleep_req.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_pwr_done
    if (!i_rst_n_can) begin
      reg_stop_cond_d <= 1'b0;
      reg_wake_ack_done <= 1'b0;
      reg_sleep_req_done <= 1'b0;
      reg_refuse_done <= 1'b0;
    end else begin
      reg_stop_cond_d <= w_stop_cond;
      reg_wake_ack_done <= i_wake_ack;
      reg_sleep_req_done <= i_wake_ack & (reg_fsm_pwr_current_state == ENUM_ST_WAKE_PEND);
      reg_refuse_done <= w_sleep_refuse;
    end
  end

  // BUG-404: remember a refused sleep request until sleep_req falls (the done pulse clears it in
  // BUS)
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_sleep_refused
    if (!i_rst_n_can)
      reg_sleep_refused <= 1'b0;
    else if (!i_sleep_req)
      reg_sleep_refused <= 1'b0;
    else if (w_sleep_refuse)
      reg_sleep_refused <= 1'b1;
  end

endmodule

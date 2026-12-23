`timescale 1ns/1ps
// Testcase  : tb_pwr_b4 (impl review 2026-12-21, batch B4), one scenario per CASE parameter
// Purpose   : power controller m_canfd_pwr with the wake detector m_canfd_wake, against the HDS text:
//   CASE 1 (BUG-403, PB-19): i_trcv_wake is already high (a level, HDS 10.15.5 "i_trcv_wake high") when the node
//          enters SLEEP_PEND/SLEEP: o_wake_req and wake_src_trcv shall be set, the node shall not stay asleep (REQ-PWR-005).
//   CASE 2 (BUG-404, PB-22): a sleep request refused because a Tx request is pending; the Tx request drains while
//          sleep_req is still 1 in the CAN domain (before the done clear has come back): the node shall stay in NORMAL
//          and never enter SLEEP_PEND/SLEEP for this refused request (REQ-PWR-004).
//   CASE 3 (BUG-409, F-26): clock stop request with INIT = 1, bus idle, no frame, but a Tx request pending: neither
//          o_clk_stop_ack nor o_clkc_stop_ack shall rise (REQ-PWR-008 "no Tx request pending").
//   CASE 4 (BUG-409, F-26): clock stop request in NORMAL with INIT = 1 and pn_on = 1: o_clkc_stop_ack shall stay low
//          (REQ-PWR-008 "pn_on = 0"). The TB drives i_pn_active as m_canfd_pn does (sleep & pn_on); the new pn_on input
//          of m_canfd_pwr (fix phase B) is connected to pn_on.
//   CASE 5 (BUG-402, PB-18): node in SLEEP with partial networking active (pn_on = 1); the SoC raises the clock stop
//          request: no INIT request pulse (o_init_set_clk) shall be generated, because INIT stops the frame decoding that
//          the wake-up frame filter needs (HDS 10.15.2/10.15.4, DEC-138).
// Checker   : each CASE prints "TB PASS CASE=n" or "TB FAIL CASE=n: <reason>".
// Not checked: the CDC of the done pulse (the TB models the round trip as a fixed delay), the BUS domain.
module tb_pwr_b4 #(parameter int CASE = 1);
  logic clk = 0, rst_n = 0;
  always #12.5 clk = ~clk;

  logic init = 0, bus_idle = 1, frame_active = 0, tx_pending = 0, tx_req_pending = 0, tt_active = 0;
  logic sleep_req = 0, wake_bus_en = 0, pn_on = 0, wake_ack = 0, trcv_on = 1, trcv_auto = 0;
  logic clk_stop_req = 0, trcv_wake = 0, pn_wake_frame = 0;
  logic w_wake_bus_event, w_wake_trcv_event;
  logic tx_permit, sleep, silent, wake_req, wake_pend, src_bus, src_trcv, src_wuf, sleep_blocked, trcv_en, bus_sel;
  logic can_rx, can_tx, can_tx_b, clk_stop_ack, clkc_stop_ack, init_set_clk, wake_ack_done;
  wire  pn_active = sleep & pn_on;      // m_canfd_pn: o_pn_active = sleep active & pn_on

  m_canfd_wake u_wake (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_wake_bus_en(wake_bus_en), .i_wup_len(8'd1), .i_rx_sync(1'b1),
    .i_trcv_wake(trcv_wake), .o_wake_bus_event(w_wake_bus_event), .o_wake_trcv_event(w_wake_trcv_event));

  m_canfd_pwr u_pwr (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_init(init), .i_bus_idle(bus_idle), .i_frame_active(frame_active),
    .i_tx_pending(tx_pending), .i_tx_req_pending(tx_req_pending), .i_tt_active(tt_active), .i_bus_sel_cfg(1'b0),
    .i_can_rx(1'b1), .i_can_rx_b(1'b1), .i_can_tx(1'b1), .i_sleep_req(sleep_req), .i_wake_bus_en(wake_bus_en),
    .i_pn_active(pn_active), .i_pn_on(pn_on), .i_wake_bus_event(w_wake_bus_event), .i_wake_trcv_event(w_wake_trcv_event),
    .i_wake_frame_event(pn_wake_frame), .i_wake_ack(wake_ack), .i_trcv_on(trcv_on), .i_trcv_auto(trcv_auto),
    .i_trcv_delay(16'd0), .i_clk_stop_req(clk_stop_req),
    .o_tx_permit(tx_permit), .o_sleep(sleep), .o_silent(silent), .o_wake_req(wake_req), .o_wake_pend(wake_pend),
    .o_wake_src_bus(src_bus), .o_wake_src_trcv(src_trcv), .o_wake_src_wuf(src_wuf), .o_sleep_blocked(sleep_blocked),
    .o_trcv_en(trcv_en), .o_bus_sel(bus_sel), .o_can_rx(can_rx), .o_can_tx(can_tx), .o_can_tx_b(can_tx_b),
    .o_clk_stop_ack(clk_stop_ack), .o_clkc_stop_ack(clkc_stop_ack), .o_init_set_clk(init_set_clk),
    .o_wake_ack_done(wake_ack_done));

  int errors = 0;
  string why = "";
  task automatic fail(input string s);
    errors++;
    if (why == "") why = s;
    $display("  check failed: %s (t=%0t)", s, $time);
  endtask
  task automatic clks(input int n);
    repeat (n) @(posedge clk);
    #1;
  endtask

  int slp_states = 0, init_pulses = 0, clk_ack_hi = 0, clkc_ack_hi = 0;
  bit mon_on = 0;
  always @(posedge clk) if (mon_on) begin
    if (silent || sleep) slp_states++;
    if (init_set_clk) init_pulses++;
    if (clk_stop_ack) clk_ack_hi++;
    if (clkc_stop_ack) clkc_ack_hi++;
  end

  initial begin
    clks(3);
    rst_n = 1;
    clks(5);
    case (CASE)
      1: begin
        trcv_wake = 1;                       // the transceiver raises its wake level in NORMAL and keeps it
        clks(10);
        sleep_req = 1;                       // idle bus, nothing pending: the sleep entry starts
        clks(40);
        if (!wake_req) fail("o_wake_req = 0 although i_trcv_wake is high during and after the sleep entry");
        if (!src_trcv) fail("o_wake_src_trcv = 0 although i_trcv_wake is high");
        if (sleep) fail("the node is asleep (o_sleep = 1) with the transceiver wake level present");
      end
      2: begin
        tx_req_pending = 1;
        clks(5);
        mon_on = 1;
        sleep_req = 1;                       // refused: slp_blk and the done pulse
        clks(2);
        tx_req_pending = 0;                  // the request drains before the done clear comes back
        clks(6);                             // round trip of the done pulse (CAN -> BUS clear -> BUS to CAN sync)
        sleep_req = 0;
        clks(20);
        mon_on = 0;
        if (!sleep_blocked) fail("slp_blk (o_sleep_blocked) not set by the refused request");
        if (slp_states != 0)
          fail($sformatf("the refused sleep request led to the sleep entry (%0d clocks in SLEEP_PEND/SLEEP)", slp_states));
      end
      3: begin
        init = 1;
        tx_req_pending = 1;
        clks(4);
        mon_on = 1;
        clk_stop_req = 1;
        clks(20);
        mon_on = 0;
        if (clk_ack_hi != 0) fail($sformatf("o_clk_stop_ack high for %0d clocks with a Tx request pending", clk_ack_hi));
        if (clkc_ack_hi != 0) fail($sformatf("o_clkc_stop_ack high for %0d clocks with a Tx request pending", clkc_ack_hi));
        tx_req_pending = 0;
        clks(5);
        if (!clk_stop_ack) fail("o_clk_stop_ack not raised after the Tx request drained");
      end
      4: begin
        init = 1;
        pn_on = 1;                           // partial networking configured, node in NORMAL
        clks(4);
        mon_on = 1;
        clk_stop_req = 1;
        clks(20);
        mon_on = 0;
        if (clkc_ack_hi != 0) fail($sformatf("o_clkc_stop_ack high for %0d clocks with pn_on = 1", clkc_ack_hi));
        if (!clk_stop_ack) fail("o_clk_stop_ack (BUS stop) not raised with INIT = 1 and an idle CAN domain");
      end
      5: begin
        pn_on = 1;
        sleep_req = 1;                       // silent sleep entry (INIT stays 0, DEC-138)
        clks(10);
        if (!sleep) fail("precondition: the node did not reach SLEEP");
        mon_on = 1;
        clk_stop_req = 1;                    // the SoC stops the BUS clock only
        clks(20);
        mon_on = 0;
        if (init_pulses != 0)
          fail($sformatf("o_init_set_clk pulsed %0d time(s) in SLEEP with partial networking active", init_pulses));
        if (!sleep) fail("the node left SLEEP on the clock stop request");
      end
      default: fail("unknown CASE");
    endcase
    if (errors == 0) $display("TB PASS CASE=%0d", CASE);
    else $display("TB FAIL CASE=%0d: %s", CASE, why);
    $finish;
  end
  initial begin #200000; $display("TB FAIL CASE=%0d: watchdog", CASE); $finish; end
endmodule

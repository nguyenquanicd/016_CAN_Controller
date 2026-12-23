`timescale 1ns/1ps
// Testcase  : tb_covb_wake (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_wake against HDS 10.15.5 (DEC-046, TBD-052): with wake_bus set a dominant level of at least
//             wup_len x 8 CAN clocks (0 = one clock) gives one bus wake-up event per dominant run; a shorter run gives
//             none; wake_bus = 0 gives none; a run far longer than the largest limit (wup_len 255 = 2040 clocks, run of
//             5000 clocks) still gives exactly one event (the run counter must not wrap and re-arm); the transceiver
//             pin is passed on as a level after its two-flop synchronizer: one high phase per pin pulse, as long as the
//             pulse (BUG-403: a request that rose before the listening states must still wake the node).
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_wake
module tb_covb_wake;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic       en = 0, rx = 1, trcv = 0;
  logic [7:0] len = 0;
  logic       ev_bus, ev_trcv;
  logic trcv_d = 0;
  int n_bus = 0, n_trcv = 0, n_trcv_rise = 0, dom_clk = 0, first_at = -1;
  int errors = 0, checks = 0;

  m_canfd_wake dut (.i_clk_can(clk), .i_rst_n_can(rst_n), .i_wake_bus_en(en), .i_wup_len(len), .i_rx_sync(rx),
                    .i_trcv_wake(trcv), .o_wake_bus_event(ev_bus), .o_wake_trcv_event(ev_trcv));

  // dominant clocks of the current run and the dominant clock count at which the first event appeared
  always @(posedge clk) dom_clk <= rx ? 0 : dom_clk + 1;
  always @(negedge clk) begin
    if (ev_bus) begin n_bus++; if (first_at < 0) first_at = dom_clk; end
    if (ev_trcv) n_trcv++;
    if (ev_trcv && !trcv_d) n_trcv_rise++;
    trcv_d = ev_trcv;
  end

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s t=%0t", label, $time); end
    else $display("ok   %s", label);
  endtask

  // one dominant run of n clocks, then 20 recessive clocks; returns the events and the run length at the first one
  task automatic run(input int n, output int nev, output int at);
    int n0;
    @(negedge clk); n0 = n_bus; first_at = -1;
    rx = 0; repeat (n) @(negedge clk);
    rx = 1; repeat (20) @(negedge clk);
    nev = n_bus - n0; at = first_at;
  endtask

  initial begin
    int nev, at, lim;
    repeat (3) @(negedge clk); rst_n = 1; repeat (3) @(negedge clk);
    en = 1;
    // limit = wup_len x 8, 0 = 1 clock: a run of exactly the limit gives one event, one clock less gives none
    for (int i = 0; i < 5; i++) begin
      len = (i == 0) ? 8'd0 : (i == 1) ? 8'd1 : (i == 2) ? 8'd2 : (i == 3) ? 8'd17 : 8'd255;
      lim = (len == 0) ? 1 : len * 8;
      if (lim > 1) begin
        run(lim - 1, nev, at);
        chk(nev == 0, $sformatf("wup_len %0d: dominant run of %0d clocks (limit - 1): %0d events (0)", len, lim - 1, nev));
      end
      run(lim, nev, at);
      chk(nev == 1 && at == lim, $sformatf("wup_len %0d: run of %0d clocks: %0d events (1) after %0d dominant clocks (%0d)",
                                           len, lim, nev, at, lim));
    end
    // a run of 5000 clocks with the largest limit: one event only, at 2040 clocks
    len = 8'd255;
    run(5000, nev, at);
    chk(nev == 1 && at == 2040, $sformatf("wup_len 255, run of 5000 clocks: %0d events (1), first after %0d (2040)", nev, at));
    // the next run after a recessive bit re-arms
    run(2040, nev, at);
    chk(nev == 1, $sformatf("next run of 2040 clocks after the recessive gap: %0d events (1)", nev));
    // wake_bus = 0: no event
    en = 0; len = 8'd0;
    run(100, nev, at);
    chk(nev == 0, $sformatf("wake_bus 0: %0d events (0)", nev));
    // transceiver pin: high for 4, 14 and 24 clocks; the output is the same level, delayed by the synchronizer
    for (int k = 0; k < 3; k++) begin
      @(negedge clk); trcv = 1; repeat (k * 10 + 4) @(negedge clk); trcv = 0; repeat (6) @(negedge clk);
    end
    chk(n_trcv_rise == 3 && n_trcv == 4 + 14 + 24,
        $sformatf("transceiver pin, three pulses: %0d high phases (3), %0d high clocks (42)", n_trcv_rise, n_trcv));
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

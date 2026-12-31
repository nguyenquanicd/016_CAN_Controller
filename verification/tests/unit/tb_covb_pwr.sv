`timescale 1ns/1ps
// Testcase  : tb_covb_pwr (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_pwr power states against HDS 10.15.2 to 10.15.7 (DEC-045, DEC-046, DEC-138/TBD-055):
//   a wake event of the transceiver or the wake-up frame filter in SLEEP_PEND (the frame still on the bus) goes to
//   WAKE_PEND without passing SLEEP, sets o_wake_req and only its own source flag (the event is not lost, SVA-027);
//   bus activity in SLEEP_PEND is the frame that the node still finishes: the node enters SLEEP (BUG-653);
//   an acknowledge in the clock of a wake event does not hide the event (BUG-659);
//   o_reinteg holds the bus integration in RESTART until the transceiver start-up time is over (BUG-652);
//   the wake acknowledge goes to RESTART and clears the request and the flags;
//   RESTART without trcv_on and trcv_auto has no transceiver start-up time: it ends at the first clock with INIT
//   clear, the bus idle and sleep_req low; with trcv_on it waits trcv_dly x 64 CAN clocks (control case);
//   NORMAL with INIT clear permits transmission, SLEEP_PEND, SLEEP, WAKE_PEND and RESTART do not; o_trcv_en is low in
//   SLEEP and WAKE_PEND; the engine is silent from SLEEP to the end of RESTART.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_pwr
module tb_covb_pwr;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;
  logic init = 0, idle = 1, factive = 0, sleep_req = 0, ev_bus = 0, ev_trcv = 0, ev_wuf = 0, wake_ack = 0;
  logic trcv_on = 0, trcv_auto = 0;
  logic [15:0] trcv_dly = 0;
  logic permit, sleep, silent, wreq, wpend, s_bus, s_trcv, s_wuf, blk, trcv_en, reinteg;

  m_canfd_pwr dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_init(init), .i_bus_idle(idle), .i_frame_active(factive),
    .i_tx_pending(1'b0), .i_tx_req_pending(1'b0), .i_tt_active(1'b0), .i_bus_sel_cfg(1'b0), .i_can_rx(1'b1),
    .i_can_rx_b(1'b1), .i_can_tx(1'b1), .i_sleep_req(sleep_req), .i_wake_bus_en(1'b1), .i_pn_active(1'b0),
    .i_wake_bus_event(ev_bus), .i_wake_trcv_event(ev_trcv), .i_wake_frame_event(ev_wuf), .i_wake_ack(wake_ack),
    .i_trcv_on(trcv_on), .i_trcv_auto(trcv_auto), .i_trcv_delay(trcv_dly), .i_clk_stop_req(1'b0),
    .o_tx_permit(permit), .o_sleep(sleep), .o_silent(silent), .o_wake_req(wreq), .o_wake_pend(wpend),
    .o_wake_src_bus(s_bus), .o_wake_src_trcv(s_trcv), .o_wake_src_wuf(s_wuf), .o_sleep_blocked(blk),
    .o_trcv_en(trcv_en), .o_reinteg(reinteg));

  int n_sleep = 0, n_reinteg = 0;
  always @(negedge clk) begin if (sleep) n_sleep++; if (reinteg) n_reinteg++; end

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s t=%0t", label, $time); end
    else $display("ok   %s", label);
  endtask
  task automatic tick; @(negedge clk); endtask
  task automatic ticks(input int n); repeat (n) tick(); endtask
  // NORMAL: not silent, permit with INIT clear; RESTART: silent, not SLEEP, not WAKE_PEND
  function automatic bit st_normal(); return !silent && !sleep && !wpend; endfunction
  function automatic bit st_restart(); return silent && !sleep && !wpend; endfunction

  // NORMAL -> SLEEP_PEND with a frame on the bus, wake event k (0 bus, 1 transceiver, 2 frame) -> WAKE_PEND
  task automatic wake_in_pend(input int k, input bit hold_init);
    int s0;
    s0 = n_sleep;
    trcv_on = 1;
    factive = 1; idle = 0; sleep_req = 1; ticks(3);
    chk(!sleep && !silent && !wpend && !permit && trcv_en,
        $sformatf("src %0d: SLEEP_PEND: no permit, not silent, transceiver on (permit=%b silent=%b trcv_en=%b)", k, permit, silent, trcv_en));
    if (k == 0) ev_bus = 1; else if (k == 1) ev_trcv = 1; else ev_wuf = 1;
    tick(); ev_bus = 0; ev_trcv = 0; ev_wuf = 0;
    factive = 0; idle = 1; ticks(3);
    chk(wpend && wreq && (n_sleep == s0), $sformatf("src %0d: WAKE_PEND from SLEEP_PEND, wake_req=%b, SLEEP visited %0d clocks (0)",
                                                     k, wreq, n_sleep - s0));
    chk({s_bus, s_trcv, s_wuf} == (3'b100 >> k), $sformatf("src %0d: source flags bus/trcv/wuf = %b%b%b", k, s_bus, s_trcv, s_wuf));
    chk(silent && !trcv_en && !permit, "WAKE_PEND: silent, transceiver off, no permit");
    init = hold_init;
    wake_ack = 1; tick(); wake_ack = 0; sleep_req = 0;
    chk(!wreq && !s_bus && !s_trcv && !s_wuf, "wake acknowledge clears the request and the source flags");
  endtask

  initial begin
    int n;
    ticks(3); rst_n = 1; ticks(3);
    chk(st_normal() && permit, "after reset: NORMAL, transmission permitted");
    // BUG-653: bus activity in SLEEP_PEND, then SLEEP at bus idle, then the same event wakes the node
    trcv_on = 1; factive = 1; idle = 0; sleep_req = 1; ticks(3);
    repeat (3) begin ev_bus = 1; tick(); ev_bus = 0; ticks(3); end
    chk(!wpend && !wreq && !s_bus && !silent && !sleep, "bus activity in SLEEP_PEND: the node stays awake in its frame");
    factive = 0; idle = 1; ticks(3);
    chk(sleep && !wpend && !wreq, "SLEEP at bus idle after bus activity in SLEEP_PEND");
    ev_bus = 1; wake_ack = 1; tick(); ev_bus = 0; wake_ack = 0; tick();
    chk(wpend && wreq && s_bus, $sformatf("BUG-659 event and stray acknowledge in one clock: wake_pend=%b wake_req=%b src_bus=%b (1)", wpend, wreq, s_bus));
    wake_ack = 1; tick(); wake_ack = 0; sleep_req = 0; ticks(5);
    chk(st_normal() && !wreq, "acknowledge and restart after the wake-up");
    for (int k = 1; k < 3; k++) begin
      wake_in_pend(k, 1);
      // RESTART without transceiver control: no start-up time; INIT still set keeps it
      trcv_on = 0; trcv_auto = 0; ticks(2);
      chk(st_restart() && !permit, "RESTART while INIT is set");
      init = 0; n = 0;
      while (!st_normal() && n < 100) begin tick(); n++; end
      chk(st_normal() && n <= 2, $sformatf("RESTART without trcv_on/trcv_auto ends %0d clocks after INIT clear (<= 2)", n));
      chk(permit, "NORMAL again: transmission permitted");
    end
    // control: with trcv_on the restart waits trcv_dly x 64 clocks
    trcv_dly = 16'd3;
    n_reinteg = 0;
    wake_in_pend(1, 0);
    n = 1;
    while (!st_normal() && n < 1000) begin tick(); n++; end
    chk(st_normal() && n >= 3 * 64 && n <= 3 * 64 + 4, $sformatf("RESTART with trcv_on, trcv_dly 3: NORMAL %0d clocks after the acknowledge (192..196)", n));
    chk(n_reinteg >= 3 * 64 && n_reinteg <= 3 * 64 + 4, $sformatf("integration held for %0d clocks (192..196)", n_reinteg));
    // a wake event in NORMAL is not listened to (10.15.5)
    ev_bus = 1; tick(); ev_bus = 0; ticks(2);
    chk(st_normal() && !wreq, "bus wake event in NORMAL: ignored");
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

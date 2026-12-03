`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of the frame count after an overload condition (TBD-042, DEC-127). An overload in the intermission,
// made by a dominant pulse of 6 bit times from the first intermission bit on, must not change what N0 sends next:
// every request gives exactly one frame on the bus, one copy in each receiver, and one result of the Tx handler.
// Three cases: an overload after a good frame, two overloads one after the other, and an overload after a frame
// that had a real error (the error result is still issued once and the frame is repeated once).
module tb_sys_ovl;
`include "sys_env.svh"
`include "sys_err_env.svh"

  frame_t fa, fb;
  logic ok;
  int fr0, ncopy, tec0, tec1, tmp;
  real ref_off;
  int tx2_falls = 0, fc0;
  always @(negedge tx2) tx2_falls++;

  // Send one frame of N0 and wait long enough for a wrong second transmission to show
  task automatic send_one(input frame_t fr, input logic [15:0] m);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #400000;
  endtask

  // The frames on the bus since f0 and the copies stored by N1 must be as expected
  task automatic check_once(input string tag, input int f0, input frame_t fr, input int exp_frames, input int exp_copies);
    logic got;
    logic [31:0] a, b, c;
    logic [511:0] d;
    ncopy = 0;
    do begin
      n_rx0_pop(1, got, a, b, c, d);
      if (got) begin
        ncopy++;
        check_rx(tag, fr, a, b, c, d);
      end
    end while (got);
    chk(frames_on_bus() - f0 == exp_frames, $sformatf("%s: %0d frames on the bus, expected %0d", tag, frames_on_bus() - f0, exp_frames));
    chk(ncopy == exp_copies, $sformatf("%s: N1 stored %0d copies, expected %0d", tag, ncopy, exp_copies));
    do n_rx0_pop(2, got, a, b, c, d); while (got);
  endtask

  // An overload after the frame fr of N0: a pulse of 6 bit times from the first intermission bit on
  task automatic overload_after(input string tag, input frame_t fr, input logic [15:0] m);
    fr0 = frames_on_bus();
    send_one(fr, m);
    check_once({tag, " reference"}, fr0, fr, 1, 1);
    ref_off = bus.edge_t[fr0][bus.edge_n[fr0] - 2] - bus.frame_start[fr0];      // fall of the ACK slot
    inj_off = ref_off + 18500.0; inj_len = 12000.0; inj_kind = 2; inj_left = 1; inj_done = 0;
    fr0 = frames_on_bus();
    send_one(fr, m + 16'd1);
    inj_kind = 0; inj_len = 400.0;
    chk(inj_done == 1, {tag, ": the overload was not injected"});
    check_once({tag, " frame with the overload"}, fr0, fr, 1, 1);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    // ---- an overload after a good frame; the next frames are sent once each
    case_begin("SYS-C-ovl", "overload after a good frame");
    overload_after("overload 1", pat(11'h203, 4'd3), 16'h2000);
    n_ecnt(0, tec0, tmp);
    for (int k = 0; k < 3; k++) begin
      fa = pat(11'h210 + 11'(k), 4'd3);
      fr0 = frames_on_bus();
      send_one(fa, 16'h2010 + 16'(k));
      check_once($sformatf("after overload 1, frame %0d", k), fr0, fa, 1, 1);
    end
    n_ecnt(0, tec1, tmp);
    chk(tec1 == (tec0 >= 3 ? tec0 - 3 : 0), $sformatf("TEC of N0 %0d -> %0d, expected -1 for each of the three good frames", tec0, tec1));
    case_end();

    // ---- two overloads one after the other
    case_begin("SYS-C-ovl", "two overloads in a row");
    overload_after("overload 2", pat(11'h220, 4'd3), 16'h2100);
    overload_after("overload 3", pat(11'h221, 4'd3), 16'h2110);
    fa = pat(11'h222, 4'd3);
    fr0 = frames_on_bus();
    send_one(fa, 16'h2120);
    check_once("after two overloads", fr0, fa, 1, 1);
    case_end();

    // ---- an overload after a frame that had a real error: the error is reported once and the frame repeated once
    case_begin("SYS-C-ovl", "overload after a frame with an error");
    fa = pat(11'h230, 4'd3);
    fr0 = frames_on_bus();
    inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = 1; inj_done = 0;      // a bit error in the data field
    n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h2200);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    inj_kind = 0;
    #400000;
    chk(ok && inj_done == 1, $sformatf("frame with an error: done %b, injections %0d", ok, inj_done));
    check_once("frame with an error", fr0, fa, 2, 1);   // the damaged frame and the repeat; N1 stores the repeat
    // that frame counted one repeat: the next frames are sent once each
    fb = pat(11'h231, 4'd3);
    fr0 = frames_on_bus();
    send_one(fb, 16'h2210);
    check_once("after the error", fr0, fb, 1, 1);
    overload_after("overload after the error", pat(11'h232, 4'd3), 16'h2220);
    fa = pat(11'h233, 4'd3);
    fr0 = frames_on_bus();
    send_one(fa, 16'h2230);
    check_once("after the overload that follows the error", fr0, fa, 1, 1);
    case_end();

    // ---- a short dominant pulse in the first intermission bit (TBD-041, DEC-128): it must not hard-synchronize
    // the receivers, so that they see the dominant bit at their sample point and send an overload flag
    case_begin("SYS-C-ovl", "short pulse in the first intermission bit");
    fa = pat(11'h240, 4'd3);
    fr0 = frames_on_bus();
    send_one(fa, 16'h2300);
    check_once("short pulse reference", fr0, fa, 1, 1);
    ref_off = bus.edge_t[fr0][bus.edge_n[fr0] - 2] - bus.frame_start[fr0];
    // pulse from 19300 to 20000 ns after the fall of the ACK slot: it covers the sample point of the first
    // intermission bit (about 19750 ns) and its fall is the edge that must not hard-synchronize
    inj_off = ref_off + 18800.0; inj_len = 700.0; inj_kind = 2; inj_left = 1; inj_done = 0;
    fc0 = tx2_falls;
    fr0 = frames_on_bus();
    send_one(fa, 16'h2301);
    inj_kind = 0;
    chk(inj_done == 1, "short pulse: not injected");
    chk(tx2_falls - fc0 >= 2, $sformatf("short pulse: o_can_tx of N2 fell %0d times, expected its ACK and an overload flag", tx2_falls - fc0));
    check_once("short pulse frame", fr0, fa, 1, 1);
    fa = pat(11'h241, 4'd3);
    fr0 = frames_on_bus();
    send_one(fa, 16'h2310);
    check_once("after the short pulse", fr0, fa, 1, 1);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

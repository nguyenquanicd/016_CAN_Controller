`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of the bus monitoring mode (ISO 11898-1:2024 6.6.20): the node receives valid data and remote frames,
// sends only recessive bits and does not start a transmission; a dominant bit that the MAC sub-layer would send (ACK
// bit, overload flag, active error flag) is rerouted internally, so the node goes through the error and overload
// sequences as a normal node although the bus stays recessive. N2 is the monitor, N0 sends, N1 is a normal node.
module tb_sys_monitor;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [31:0] M_MON = 32'h4, FD_OPTS = 32'hC0;

  int tx2_falls = 0;
  always @(negedge tx2) tx2_falls++;

  frame_t f, g;
  logic ok, got;
  logic [31:0] v, a, b, c;
  logic [511:0] d;
  int fr0, fb0, tec_a, tec_b, rec_a, rec_b, tmp;
  real ref_off;

  // N2 does not see the bit that N1 or N0 see: a dominant pulse of len ns on the receive pin of N2 only
  task automatic local_fault(input real off, input real len);
    @(negedge bus_level);
    #(off);
    rxd2 = 1'b1;
    #(len);
    rxd2 = 1'b0;
  endtask

  task automatic send_check(input frame_t fr, input logic [15:0] m, input string tag);
    fb0 = tx2_falls;
    send_frame(0, 0, fr, m);
    #30000;
    chk(tx2_falls == fb0, $sformatf("%s: o_can_tx of the monitor fell %0d times", tag, tx2_falls - fb0));
    expect_rx(2, {tag, " monitor"}, fr);
    expect_rx(1, {tag, " N1"}, fr);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS | FD_OPTS, 2, 8'd0);
      n_configure(1, OPTS | FD_OPTS, 2, 8'd0);
      n_configure(2, OPTS | FD_OPTS, 2, 8'd0);
    join
    #40000;
    reopen(2, OPTS | FD_OPTS, OPTS | FD_OPTS | M_MON);

    case_begin("SYS-C-18m", "the monitor receives valid frames and sends only recessive bits");
    send_check(pat(11'h2A0, 4'd8), 16'hA000, "standard data frame");
    f = mk_ext(29'h0ABCDE01, 4'd5, 1'b0); f.data = {64{8'hA7}};
    send_check(f, 16'hA001, "extended data frame");
    send_check(mk_std(11'h2A1, 4'd4, 1'b1), 16'hA002, "standard remote frame");
    send_check(mk_ext(29'h0123ABCD, 4'd2, 1'b1), 16'hA003, "extended remote frame");
    f = mk_fd(11'h2A2, 4'd9, 1'b1); f.data = {64{8'h5A}};
    send_check(f, 16'hA004, "FD frame with BRS");
    f = mk_fd(11'h2A3, 4'd13, 1'b0); f.data = {64{8'hC3}};
    send_check(f, 16'hA005, "FD frame without BRS");
    case_end();

    case_begin("SYS-C-18m", "no transmission is started in the monitoring mode");
    g = pat(11'h2B0, 4'd3);
    fb0 = tx2_falls; fr0 = frames_on_bus();
    n_put_tx(2, 0, g.id29, g.xtd, g.rtr, g.fdf, g.brs, g.dlc, g.data, 16'hA100);
    n_tx_request(2, 32'd1);
    #600000;
    n_apb_read(2, 16'hA0, v);
    chk(tx2_falls == fb0, $sformatf("the monitor drove the bus (%0d falls) with a Tx request pending", tx2_falls - fb0));
    chk(frames_on_bus() == fr0, $sformatf("%0d frames appeared on the bus although only the monitor had a request", frames_on_bus() - fr0));
    chk(v[0] === 1'b1, $sformatf("txb_req %h: the request of the monitor was dropped", v));
    case_end();

    case_begin("SYS-C-18m", "an error seen by the monitor only: internal error flag, recovery");
    // the receive pin of the monitor is forced dominant for 3 us in the data field: it sees a wrong bit and goes
    // through the error sequence with a rerouted flag; the bus stays as it was, N0 and N1 see a good frame
    n_ecnt(0, tec_a, tmp);
    n_ecnt(2, tmp, rec_a);
    f = pat(11'h2C0, 4'd4);
    fb0 = tx2_falls; fr0 = frames_on_bus();
    fork local_fault(45000.0, 3000.0); join_none
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'hA200);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #200000;
    n_ecnt(0, tec_b, tmp);
    n_ecnt(2, tmp, rec_b);
    rd(2, R_LEC, v);
    $display("  monitor-only error: lec %0d, REC %0d -> %0d, N0 TEC %0d -> %0d, frames on the bus %0d",
             v[2:0], rec_a, rec_b, tec_a, tec_b, frames_on_bus() - fr0);
    chk(ok, "N0 did not complete its frame (the monitor's error must not disturb the bus)");
    chk(frames_on_bus() - fr0 == 1, $sformatf("%0d frames on the bus, expected 1 (no error frame, no repeat)", frames_on_bus() - fr0));
    chk(tec_b == tec_a, $sformatf("TEC of N0 %0d -> %0d, expected unchanged", tec_a, tec_b));
    chk(tx2_falls == fb0, $sformatf("the monitor drove the bus around its own error (%0d falls)", tx2_falls - fb0));
    chk(v[2:0] != 3'd0 && v[2:0] != 3'd7, $sformatf("lec %0d of the monitor: its error was not recorded", v[2:0]));
    chk(rec_b > rec_a, $sformatf("REC of the monitor %0d -> %0d, expected an increase", rec_a, rec_b));
    expect_rx(1, "N1 stores the frame the monitor rejected", f);
    expect_rx_empty(2, "the monitor does not store a frame that it saw with an error");
    // after the error sequence the monitor takes part again
    send_check(pat(11'h2C1, 4'd2), 16'hA201, "frame after the monitor-only error");
    case_end();

    case_begin("SYS-C-18m", "an overload condition made by others: no flag from the monitor, next frame received");
    f = pat(11'h2D0, 4'd3);
    fr0 = frames_on_bus();
    send_frame(0, 0, f, 16'hA300);
    #30000;
    expect_rx(2, "overload reference monitor", f);
    expect_rx(1, "overload reference N1", f);
    ref_off = bus.edge_t[fr0][bus.edge_n[fr0] - 2] - bus.frame_start[fr0];        // fall of the ACK slot
    inj_off = ref_off + 18500.0; inj_len = 12000.0; inj_kind = 2; inj_left = 1; inj_done = 0;
    fb0 = tx2_falls;
    send_frame(0, 0, f, 16'hA301);
    inj_kind = 0; inj_len = 400.0;
    #60000;
    chk(inj_done == 1, "the overload pulse was not injected");
    chk(tx2_falls == fb0, $sformatf("the monitor drove the bus around an overload (%0d falls)", tx2_falls - fb0));
    expect_rx(2, "frame before the overload monitor", f);
    expect_rx(1, "frame before the overload N1", f);
    send_check(pat(11'h2D1, 4'd2), 16'hA302, "frame after the overload");
    case_end();

    case_begin("SYS-C-18m", "leaving the monitoring mode");
    // the request that waited in the monitoring mode (case two) is sent as soon as the mode is left
    reopen(2, OPTS | FD_OPTS | M_MON, OPTS | FD_OPTS);
    #300000;
    n_apb_read(2, 16'hA0, v);
    chk(v[0] === 1'b0, $sformatf("txb_req %h: the request that waited in the monitoring mode was not sent", v));
    expect_rx(0, "frame of N2 after the monitoring mode N0", g);
    expect_rx(1, "frame of N2 after the monitoring mode N1", g);
    f = pat(11'h2E0, 4'd3);
    fb0 = tx2_falls;
    send_frame(0, 0, f, 16'hA400);
    #30000;
    chk(tx2_falls > fb0, "N2 does not acknowledge after it left the monitoring mode");
    expect_rx(2, "after the monitoring mode N2", f);
    expect_rx(1, "after the monitoring mode N1", f);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #80000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

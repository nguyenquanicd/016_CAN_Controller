`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// equal CAN clocks: with the default offsets of +-0.3 % the node phases drift apart by up to 0.6 tq over the ten
// recessive bits after a frame and the first node to start wins the bus without an arbitration
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-04, SYS-C-05 and SYS-C-06 of section 15.5: arbitration between two and three nodes.
// The contenders request while a blocker frame is on the bus, so that all of them start in the same SOF
// after the intermission (the APB request of each node reaches its CAN clock domain at a different time).
module tb_sys_arb;
`include "sys_env.svh"

  task automatic no_errors(input int n, input string who);
    int tec, rec;
    n_ecnt(n, tec, rec);
    chk(tec == 0 && rec == 0, $sformatf("%s: TEC=%0d REC=%0d, expected 0/0", who, tec, rec));
  endtask

  task automatic wait_done(input int n, input int b, input string who);
    logic ok;
    n_wait_tx_done(n, b, 3000000, ok);
    chk(ok, $sformatf("%s: buffer %0d did not complete", who, b));
  endtask

  // first falling edge of tx0 and tx1 after the start flag is set: both contenders must start in the same SOF
  real t_f0, t_f1;
  logic watch = 0;
  always @(negedge tx0) if (watch && t_f0 == 0.0 && bus.frame_end[frames0] > 0.0 && $realtime > bus.frame_end[frames0]) t_f0 = $realtime;
  always @(negedge tx1) if (watch && t_f1 == 0.0 && bus.frame_end[frames0] > 0.0 && $realtime > bus.frame_end[frames0]) t_f1 = $realtime;

  frame_t blk, fa, fb, fr[3];
  int base, frames0, k, rnd;
  logic [10:0] ids[3];

  initial begin
    #2000;
    fork
      n_configure(0, 32'd0, 2, 8'd0);
      n_configure(1, 32'd0, 2, 8'd0);
      n_configure(2, 32'd0, 2, 8'd0);
    join
    #40000;

    // ---- SYS-C-04 and SYS-C-05: N0 (0x123) and N1 (0x124) start together; N1 loses and retransmits by itself
    case_begin("SYS-C-04/05", "arbitration of two nodes and automatic retransmission");
    blk = mk_std(11'h7F0, 4'd8, 1'b0);
    fa  = mk_std(11'h123, 4'd4, 1'b0);
    fb  = mk_std(11'h124, 4'd5, 1'b0);
    frames0 = frames_on_bus();
    n_put_tx(2, 0, blk.id29, blk.xtd, blk.rtr, blk.fdf, blk.brs, blk.dlc, blk.data, 16'h0A00);
    n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h0A01);
    n_put_tx(1, 0, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h0A02);
    n_tx_request(2, 32'd1);
    #40000;                       // the blocker is on the bus
    t_f0 = 0.0; t_f1 = 0.0; watch = 1;
    fork
      n_tx_request(0, 32'd1);
      n_tx_request(1, 32'd1);
    join
    wait_done(2, 0, "N2 blocker");
    wait_done(0, 0, "N0");
    wait_done(1, 0, "N1");
    chk(t_f0 > 0.0 && t_f1 > 0.0 && (t_f0 > t_f1 ? t_f0 - t_f1 : t_f1 - t_f0) < 100.0,
        $sformatf("N0 and N1 did not start in the same SOF (tx0 %0t, tx1 %0t)", t_f0, t_f1));
    #30000;
    chk(frames_on_bus() - frames0 == 3, $sformatf("frames on bus %0d, expected 3", frames_on_bus() - frames0));
    // bus order: blocker, N0 (wins), N1 (retransmits after losing)
    expect_rx(0, "N0 gets the blocker", blk);
    expect_rx(0, "N0 gets the N1 frame", fb);
    expect_rx(1, "N1 gets the blocker", blk);
    expect_rx(1, "N1 (loser) gets the N0 frame", fa);
    expect_rx(2, "N2 first (N0 frame)", fa);
    expect_rx(2, "N2 second (N1 frame)", fb);
    for (k = 0; k < 3; k++) begin
      expect_rx_empty(k, $sformatf("N%0d after", k));
      no_errors(k, $sformatf("N%0d", k));
    end
    case_end();

    // ---- SYS-C-06: three nodes together, the lowest identifier moves from node to node
    // N0 sends the blocker on buffer 0 and its contender on buffer 1; N1 and N2 send their contender on buffer 0.
    case_begin("SYS-C-06", "arbitration of three nodes, lowest identifier moving");
    ids[0] = 11'h0FF; ids[1] = 11'h100; ids[2] = 11'h101;
    for (rnd = 0; rnd < 3; rnd++) begin
      blk = mk_std(11'h7F0, 4'd8, 1'b0);
      for (k = 0; k < 3; k++)
        fr[k] = mk_std(ids[(k + rnd) % 3], 4'd2 + 4'(k), 1'b0);
      n_put_tx(0, 0, blk.id29, blk.xtd, blk.rtr, blk.fdf, blk.brs, blk.dlc, blk.data, 16'h0B10);
      n_put_tx(0, 1, fr[0].id29, fr[0].xtd, fr[0].rtr, fr[0].fdf, fr[0].brs, fr[0].dlc, fr[0].data, 16'h0B00);
      n_put_tx(1, 0, fr[1].id29, fr[1].xtd, fr[1].rtr, fr[1].fdf, fr[1].brs, fr[1].dlc, fr[1].data, 16'h0B01);
      n_put_tx(2, 0, fr[2].id29, fr[2].xtd, fr[2].rtr, fr[2].fdf, fr[2].brs, fr[2].dlc, fr[2].data, 16'h0B02);
      frames0 = frames_on_bus();
      n_tx_request(0, 32'd1);
      #40000;
      fork
        n_tx_request(0, 32'd2);
        n_tx_request(1, 32'd1);
        n_tx_request(2, 32'd1);
      join
      wait_done(0, 0, "N0 blocker");
      wait_done(0, 1, "N0");
      wait_done(1, 0, "N1");
      wait_done(2, 0, "N2");
      #30000;
      chk(frames_on_bus() - frames0 == 4, $sformatf("round %0d: frames on bus %0d, expected 4", rnd, frames_on_bus() - frames0));
      // Receive order of every node: the blocker (not at N0), then the other contenders by identifier 0x0FF, 0x100, 0x101
      for (k = 0; k < 3; k++) begin
        if (k != 0) expect_rx(k, $sformatf("round %0d N%0d blocker", rnd, k), blk);
        for (base = 0; base < 3; base++)
          if (((base + 3 - rnd) % 3) != k)
            expect_rx(k, $sformatf("round %0d N%0d id idx %0d", rnd, k, base), fr[(base + 3 - rnd) % 3]);
      end
      for (k = 0; k < 3; k++) begin
        expect_rx_empty(k, $sformatf("round %0d N%0d after", rnd, k));
        no_errors(k, $sformatf("round %0d N%0d", rnd, k));
      end
    end
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #30000000; $display("TB FAIL watchdog"); $finish; end
endmodule

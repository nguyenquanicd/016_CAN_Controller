`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Review probe (2026-11-30), not part of the retained regression. ISO 11898-1:2024 6.6.7.1, 6.6.7.4 and 6.6.8:
// an error-passive node that sent the previous frame waits intermission (3 bits) plus suspend transmission (8 bits),
// and a dominant bit seen in the suspend time is a SOF: the node then receives that frame.
//  A: the interval between two frames of N0 when N0 is error active and when it is error passive
//     (ISO: the second interval is 8 bit times = 16000 ns longer)
//  B: N0 is error passive and has a second frame pending, N1 (error active) starts a frame right after the
//     intermission; ISO: three frames on the bus, none repeated, N0 and N2 both receive the frame of N1
module tb_sys_susp;
`include "sys_env.svh"
`include "sys_err_env.svh"

  logic ok1, ok2, got;
  logic [31:0] a, b, c;
  logic [511:0] d;
  int fr0, tec, rec, nrx0, nrx2;
  real d_act, d_psv, g_act, g_psv;
  frame_t f1, f2, f3;

  task automatic make_passive();
    n0.dut.u_eml.reg_tec = 9'd140;
    #4000;
    n_ecnt(0, tec, rec);
    $display("  N0 TEC now %0d", tec);
  endtask

  task automatic drain(input int n, output int cnt);
    cnt = 0;
    do begin
      n_rx0_pop(n, got, a, b, c, d);
      if (got) cnt++;
    end while (got);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    case_begin("SUSP", "A: interval between two frames of N0, active and passive");
    f1 = pat(11'h100, 4'd2); f3 = pat(11'h101, 4'd2);
    fr0 = frames_on_bus();
    n_put_tx(0, 0, f1.id29, f1.xtd, f1.rtr, f1.fdf, f1.brs, f1.dlc, f1.data, 16'h0001);
    n_put_tx(0, 1, f3.id29, f3.xtd, f3.rtr, f3.fdf, f3.brs, f3.dlc, f3.data, 16'h0002);
    n_tx_request(0, 32'd3);
    n_wait_tx_done(0, 0, 1500000, ok1);
    n_wait_tx_done(0, 1, 1500000, ok2);
    #100000;
    chk(frames_on_bus() - fr0 == 2, $sformatf("active: %0d frames", frames_on_bus() - fr0));
    d_act = bus.frame_start[fr0 + 1] - bus.frame_start[fr0];
    g_act = (bus.frame_start[fr0 + 1] - bus.frame_end[fr0]) / 2000.0;
    $display("  active   gap end->start %0.2f bit", g_act);
    $display("  active   start-to-start %0.0f ns", d_act);
    drain(1, nrx0); drain(2, nrx2);

    make_passive();
    f1 = pat(11'h102, 4'd2); f3 = pat(11'h103, 4'd2);
    fr0 = frames_on_bus();
    n_put_tx(0, 0, f1.id29, f1.xtd, f1.rtr, f1.fdf, f1.brs, f1.dlc, f1.data, 16'h0003);
    n_put_tx(0, 1, f3.id29, f3.xtd, f3.rtr, f3.fdf, f3.brs, f3.dlc, f3.data, 16'h0004);
    n_tx_request(0, 32'd3);
    n_wait_tx_done(0, 0, 1500000, ok1);
    n_wait_tx_done(0, 1, 1500000, ok2);
    #100000;
    chk(frames_on_bus() - fr0 == 2, $sformatf("passive: %0d frames", frames_on_bus() - fr0));
    d_psv = bus.frame_start[fr0 + 1] - bus.frame_start[fr0];
    g_psv = (bus.frame_start[fr0 + 1] - bus.frame_end[fr0]) / 2000.0;
    $display("  passive  gap end->start %0.2f bit", g_psv);
    $display("  passive  start-to-start %0.0f ns (frame sent while TEC may fall under 128)", d_psv);
    chk((g_psv - g_act) > 7.9 && (g_psv - g_act) < 8.1,
        $sformatf("passive minus active gap %0.2f bit, ISO expects 8 (suspend transmission)", g_psv - g_act));
    drain(1, nrx0); drain(2, nrx2);
    case_end();

    case_begin("SUSP", "B: N1 starts a frame during the suspend time of passive N0, N0 has a frame pending");
    #200000;
    make_passive();
    f1 = pat(11'h110, 4'd3);   // N0, first
    f3 = pat(11'h130, 4'd3);   // N0, pending behind f1
    f2 = pat(11'h120, 4'd3);   // N1, pending behind f1
    fr0 = frames_on_bus();
    n_put_tx(0, 0, f1.id29, f1.xtd, f1.rtr, f1.fdf, f1.brs, f1.dlc, f1.data, 16'h0011);
    n_tx_request(0, 32'd1);
    // Both requests are made while f1 is on the bus (20 bits after its SOF), so f2 and f3 are pending frames
    // (ISO 11898-1:2024 6.6.7.3). Before 2026-12-02 the requests were made about 19 bits after the ACK slot of f1
    // (bus model end detection 9 bits + 10 bits wait), which produced the late start recorded as S-2.
    wait (bus.in_frame);
    #40000;
    fork
      begin
        n_put_tx(0, 1, f3.id29, f3.xtd, f3.rtr, f3.fdf, f3.brs, f3.dlc, f3.data, 16'h0013);
        n_tx_request(0, 32'd2);
      end
      begin
        n_put_tx(1, 0, f2.id29, f2.xtd, f2.rtr, f2.fdf, f2.brs, f2.dlc, f2.data, 16'h0012);
        n_tx_request(1, 32'd1);
      end
    join
    $display("  requests of f2 and f3 done at %0.0f ns, f1 started at %0.0f ns", $realtime, bus.frame_start[fr0 % 256]);
    chk(bus.in_frame && frames_on_bus() == fr0, "the requests of f2 and f3 were not made while f1 was on the bus");
    #600000;
    $display("  frames on the bus %0d", frames_on_bus() - fr0);
    $display("  gap f1->f2 %0.2f bit, gap f2->f3 %0.2f bit", (bus.frame_start[(fr0+1)%256]-bus.frame_end[fr0%256])/2000.0, (bus.frame_start[fr0+2]-bus.frame_end[fr0+1])/2000.0);
    $display("  start times: %0.0f %0.0f %0.0f ; f1 request seen at %0.0f", bus.frame_start[fr0], bus.frame_start[fr0+1], bus.frame_start[fr0+2], bus.frame_end[fr0]);
    n_ecnt(0, tec, rec);
    $display("  N0 TEC %0d REC %0d", tec, rec);
    drain(0, nrx0); drain(2, nrx2);
    $display("  N0 stored %0d frames, N2 stored %0d frames", nrx0, nrx2);
    chk(frames_on_bus() - fr0 == 3, $sformatf("expected 3 frames, got %0d", frames_on_bus() - fr0));
    // ISO 6.6.7.3: the pending frame of the error-active N1 starts in the first bit after the intermission:
    // ACK delimiter 1 + EOF 7 + intermission 3 = 11 bit times after the end of the ACK slot of f1
    chk((bus.frame_start[(fr0 + 1) % 256] - bus.frame_end[fr0 % 256]) / 2000.0 > 10.9 &&
        (bus.frame_start[(fr0 + 1) % 256] - bus.frame_end[fr0 % 256]) / 2000.0 < 11.2,
        $sformatf("f2 of N1 started %0.2f bit after the ACK slot of f1, ISO 6.6.7.3 expects 11",
                  (bus.frame_start[(fr0 + 1) % 256] - bus.frame_end[fr0 % 256]) / 2000.0));
    chk(nrx2 == 3, $sformatf("N2 stored %0d frames, expected 3", nrx2));
    chk(nrx0 == 1, $sformatf("N0 stored %0d frames, expected 1 (the frame of N1; own frames are not stored)", nrx0));
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #80000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

`timescale 1ns/1ps
// CAN bus model of the system testbench (section 15.5): wired AND of the three transmit pins (dominant 0 wins), a
// delay per node in each direction, a fault injector (force dominant, force recessive), and a bit monitor that
// records the edges of every frame so that the test can check frame order, bit timing and the speed switch.
// The independent passive monitor can_bus_monitor (instance mon) checks every bit on the wire against ISO 11898-1.
module can_bus #(
  parameter int D0 = 0,         // one-way delay of node 0 in ns (each direction)
  parameter int D1 = 0,
  parameter int D2 = 0,
  parameter int D3 = 0          // one-way delay of the reference node (can_bfm) on the fourth port
) (
  input  wire tx0, tx1, tx2,
  output wire rx0, rx1, rx2,
  input  wire tx3,              // reference node (can_bfm); recessive when the model is not used
  output wire rx3,
  input  logic inj_dom,         // force the bus dominant
  input  logic inj_rec,         // force the bus recessive (masks the ACK slot, hides a dominant node)
  input  logic rxd0, rxd1, rxd2, // force the receive pin of one node dominant (a fault seen by that node only)
  output logic bus_level
);
  // +BUS_D<n>=<ns> replaces the parameter D<n> at run time, so that tests with other line delays share one build
  function automatic int rt_delay(input int n, input int def);
    int d;
    if (!$value$plusargs($sformatf("BUS_D%0d=%%d", n), d)) d = def;
    return d;
  endfunction
  int d0 = rt_delay(0, D0), d1 = rt_delay(1, D1), d2 = rt_delay(2, D2), d3 = rt_delay(3, D3);
  wire tx0_d, tx1_d, tx2_d;
  assign #(d0) tx0_d = tx0;
  assign #(d1) tx1_d = tx1;
  assign #(d2) tx2_d = tx2;
  wire tx3_d;
  assign #(d3) tx3_d = tx3;
  wire bus = ((tx0_d & tx1_d & tx2_d & tx3_d) | inj_rec) & ~inj_dom;
  assign bus_level = bus;
  assign #(d0) rx0 = bus & ~rxd0;
  assign #(d1) rx1 = bus & ~rxd1;
  assign #(d2) rx2 = bus & ~rxd2;
  assign #(d3) rx3 = bus;

  // Passive ISO bus monitor (always on): timing, frame coding, error and overload frames; see can_bus_monitor.sv
  can_bus_monitor mon (.bus(bus), .inj_dom(inj_dom), .inj_rec(inj_rec), .rxd0(rxd0), .rxd1(rxd1), .rxd2(rxd2));

  initial begin                      // the largest line delay is part of the edge tolerance of the monitor
    if (d0 > mon.d_max) mon.d_max = d0;
    if (d1 > mon.d_max) mon.d_max = d1;
    if (d2 > mon.d_max) mon.d_max = d2;
    if (d3 > mon.d_max) mon.d_max = d3;
  end

  // ---- edge recorder: frames are separated by at least 9 recessive nominal bits (18 us at 500 kbit/s)
  // frame_count counts every frame of the run without limit; the edge arrays keep the last MAX_FRAMES frames and are
  // indexed by frame_count % MAX_FRAMES (identical to the frame number while fewer than MAX_FRAMES frames were seen).
  // A count that stopped at MAX_FRAMES - 1 made every later "frames on the bus" difference 0 in long random runs.
  localparam real FRAME_GAP_NS = 18000.0;
  localparam int  MAX_EDGES = 4096, MAX_FRAMES = 256;
  real  edge_t [0:MAX_FRAMES-1][0:MAX_EDGES-1];
  logic edge_v [0:MAX_FRAMES-1][0:MAX_EDGES-1];     // level after the edge
  int   edge_n [0:MAX_FRAMES-1];
  real  frame_start [0:MAX_FRAMES-1];
  real  frame_end [0:MAX_FRAMES-1];
  int   frame_count = 0;
  real  last_edge = -1.0e9;
  logic prev_bus = 1'b1;
  logic in_frame = 1'b0;

  always @(bus) begin
    real now;
    now = $realtime;
    // Ignore the time-zero dominant level before the nodes leave reset (now < 1 ns after start is not a frame).
    if (prev_bus === 1'b1 && bus === 1'b0 && !in_frame && now > 1000.0) begin
      // SOF of a new frame (or the first dominant edge after a long recessive gap)
      in_frame = 1'b1;
      frame_start[frame_count % MAX_FRAMES] = now;
      frame_end[frame_count % MAX_FRAMES] = 0.0;
      edge_n[frame_count % MAX_FRAMES] = 0;
    end
    if (in_frame) begin
      if (edge_n[frame_count % MAX_FRAMES] < MAX_EDGES) begin
        edge_t[frame_count % MAX_FRAMES][edge_n[frame_count % MAX_FRAMES]] = now;
        edge_v[frame_count % MAX_FRAMES][edge_n[frame_count % MAX_FRAMES]] = bus;
        edge_n[frame_count % MAX_FRAMES] = edge_n[frame_count % MAX_FRAMES] + 1;
      end
    end
    last_edge = now;
    prev_bus = bus;
  end

  // close the frame when the bus has been recessive for the gap time
  always @(posedge bus) begin
    fork
      begin
        real t0;
        t0 = $realtime;
        #(FRAME_GAP_NS);
        if (in_frame && bus === 1'b1 && ($realtime - last_edge) >= FRAME_GAP_NS - 1.0) begin
          frame_end[frame_count % MAX_FRAMES] = last_edge;
          in_frame = 1'b0;
          frame_count = frame_count + 1;
        end
      end
    join_none
  end
endmodule

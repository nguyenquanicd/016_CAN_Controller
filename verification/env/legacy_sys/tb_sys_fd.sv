`timescale 1ns/1ps
// System test SYS-C-03 (extended identifier and remote frames) and SYS-F-01 to SYS-F-03 (FD frames of every DLC code,
// with and without bit rate switch) of section 15.5. The macros below select the data rate, the loop delay and the
// TDC: tb_sys_fd runs 2 Mbit/s without TDC, tb_sys_fd5 runs 5 Mbit/s with TDC and a loop delay.
`ifndef TB_NAME
`define TB_NAME tb_sys_fd
`endif
`ifndef BUS_D0
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`endif
`ifndef DATA_MBIT
`define DATA_MBIT 2
`endif
`ifndef FD_OPTS
`define FD_OPTS 32'h000000C0      // fdoe (bit 6) and brse (bit 7)
`endif
`ifndef FD_TDCO
`define FD_TDCO 8'd0
`endif
`ifndef CAN_HALF_N0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
`endif
module `TB_NAME;
`include "sys_env.svh"

  localparam real DATA_BIT_NS = (`DATA_MBIT == 5) ? 200.0 : 500.0;
  int nframes = 0;

  // Smallest spacing of two consecutive bus edges inside the frame f of the bit monitor.
  function automatic real min_edge_gap(input int f);
    real m, d;
    m = 1.0e9;
    for (int j = 1; j < bus.edge_n[f]; j++) begin
      d = bus.edge_t[f][j] - bus.edge_t[f][j-1];
      if (d < m) m = d;
    end
    return m;
  endfunction

  // Send f from node s, let the other two nodes pop it, check the bit rate of the frame on the wire.
  task automatic one_frame(input int s, input frame_t f, input string tag);
    int fr0;
    real g;
    fr0 = frames_on_bus();
    send_frame(s, 0, f, 16'(nframes));
    #25000;
    chk(frames_on_bus() - fr0 == 1, $sformatf("%s: frames on bus %0d, expected 1", tag, frames_on_bus() - fr0));
    for (int r = 0; r < 3; r++)
      if (r != s) expect_rx(r, $sformatf("%s N%0d", tag, r), f);
    if (frames_on_bus() - fr0 == 1) begin
      g = min_edge_gap(fr0);
      $display("  %s: smallest edge gap %0.0f ns, %0d edges", tag, g, bus.edge_n[fr0]);
      if (f.fdf && f.brs)
        chk(g > DATA_BIT_NS - 40.0 && g < DATA_BIT_NS + 40.0,
            $sformatf("%s: smallest edge gap %0.0f ns, expected about %0.0f ns", tag, g, DATA_BIT_NS));
      else
        chk(g > 1900.0, $sformatf("%s: smallest edge gap %0.0f ns, expected at least 1900 ns (nominal rate)", tag, g));
    end
    nframes++;
  endtask

  frame_t f;
  int dlc;
  int tdco_v;
  logic [10:0] sid;

  initial begin
    #2000;
    if (!$value$plusargs("TDCO=%d", tdco_v)) tdco_v = int'(`FD_TDCO);
    fork
      n_configure(0, `FD_OPTS, `DATA_MBIT, 8'(tdco_v));
      n_configure(1, `FD_OPTS, `DATA_MBIT, 8'(tdco_v));
      n_configure(2, `FD_OPTS, `DATA_MBIT, 8'(tdco_v));
    join
    #40000;

    if (`DATA_MBIT == 2) begin
      // ---- SYS-C-03: extended identifiers and remote frames (Classic frames, FD enabled in the nodes)
      case_begin("SYS-C-03", "extended identifier data frames and remote frames");
      one_frame(1, mk_ext(29'h1ABCDEF5, 4'd0, 1'b0), "ext dlc0");
      one_frame(1, mk_ext(29'h0000_0001, 4'd1, 1'b0), "ext id1 dlc1");
      one_frame(1, mk_ext(29'h1FFF_FFFF, 4'd5, 1'b0), "ext id max dlc5");
      one_frame(0, mk_ext(29'h15555555, 4'd8, 1'b0), "ext 0x15555555 dlc8");
      one_frame(2, mk_std(11'h555, 4'd0, 1'b1), "remote std dlc0");
      one_frame(2, mk_std(11'h2AA, 4'd3, 1'b1), "remote std dlc3");
      one_frame(2, mk_std(11'h7FF, 4'd8, 1'b1), "remote std dlc8");
      one_frame(2, mk_ext(29'h0A5A5A5A, 4'd4, 1'b1), "remote ext dlc4");
      for (int k = 0; k < 3; k++) begin
        int tec, rec;
        n_ecnt(k, tec, rec);
        chk(tec == 0 && rec == 0, $sformatf("N%0d TEC=%0d REC=%0d, expected 0/0", k, tec, rec));
      end
      case_end();
    end

    // ---- SYS-F-02 and SYS-F-03: FD frames of every DLC code; the data phase runs at the programmed rate
    case_begin("SYS-F-02/03", $sformatf("FD frames, DLC 0 to 15, data rate %0d Mbit/s", `DATA_MBIT));
    for (dlc = 0; dlc < 16; dlc++) begin
      sid = 11'h100 + 11'(dlc);
      f = mk_fd(sid, 4'(dlc), 1'b1);
      if (dlc[0]) begin
        f.id29 = 29'h0C000000 + 29'(dlc);       // extended identifier on the odd codes
        f.xtd = 1;
      end
      one_frame(dlc % 3, f, $sformatf("FD brs dlc%0d", dlc));
    end
    // without bit rate switch: the whole frame stays at the nominal rate
    for (dlc = 0; dlc < 16; dlc += 5) begin
      f = mk_fd(11'h200 + 11'(dlc), 4'(dlc), 1'b0);
      one_frame((dlc + 1) % 3, f, $sformatf("FD nobrs dlc%0d", dlc));
    end
    for (int k = 0; k < 3; k++) begin
      int tec, rec;
      n_ecnt(k, tec, rec);
      chk(tec == 0 && rec == 0, $sformatf("N%0d TEC=%0d REC=%0d, expected 0/0", k, tec, rec));
      expect_rx_empty(k, $sformatf("N%0d after", k));
    end
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog"); $finish; end
endmodule

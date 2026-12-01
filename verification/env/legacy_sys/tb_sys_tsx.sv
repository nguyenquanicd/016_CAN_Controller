`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-17 (second part): the external timestamp vector (ts_sel 2, needs PARA_CANFD_TS_EXT_EN) and the
// counter width. Build with -DTS_EXT_N=1 and, for the 16-bit counter, -DTS_W_N=16 (the default width is 32).
// The stamp of a frame is the vector at its SOF, also when the vector changes during the frame, for the Rx element
// and for the Tx event element; a 16-bit build stores 16 bits (the upper half of the element word is zero), counts
// 16 bits and wraps there. tb_sys_tsx16.sv is the wrapper of the 16-bit build.
`ifndef TSX_NAME
`define TSX_NAME tb_sys_tsx
`endif
module `TSX_NAME;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TS_CFG = 16'hD0, R_TS_CNT = 16'hD4;
  localparam int W = `TS_W_N;
  localparam logic [31:0] MASK = (W == 16) ? 32'h0000FFFF : 32'hFFFFFFFF;

  frame_t fa;
  logic ok, got;
  logic [31:0] v, v2, w0, w1, w2, ts_rx, ts_tx;
  logic [511:0] d;
  int fr0, pidx;
  real sof;

  task automatic set_ts(input int n, input logic [1:0] sel, input logic [3:0] pres);
    set_ctrl(n, OPTS | 32'h3);
    n_apb_write(n, R_TS_CFG, {26'd0, pres, sel});
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);
    #30000;
  endtask

  // N0 sends fa; the vector of both nodes is x1 at the SOF and x2 from 10 us after it
  task automatic send_ext(input logic [31:0] x1, input logic [31:0] x2, input logic [15:0] m);
    n0.ts_ext = x1; n1.ts_ext = x1;
    fork
      begin
        @(negedge bus_level);
        #10000;
        n0.ts_ext = x2; n1.ts_ext = x2;
      end
    join_none
    n_apb_read(0, 16'hC4, v);
    pidx = int'(v[17:12]);
    fr0 = frames_on_bus();
    n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #20000;
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(got, "no Rx element in N1");
    ts_rx = w2;
    ts_tx = n0.mem[16'h300 + 3 * pidx + 2];
    n_apb_read(0, 16'hC4, v);
    n_apb_write(0, 16'hC8, (32'd1 << 8) | 32'(v[11:6]));
    do n_rx0_pop(2, got, v, v2, w1, d); while (got);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    fa = pat(11'h260, 4'd2);

    case_begin("SYS-C-17", "external timestamp vector");
    set_ts(0, 2'd2, 4'd0);
    set_ts(1, 2'd2, 4'd0);
    n0.ts_ext = 32'hDEAD5678; n1.ts_ext = 32'hDEAD5678;
    #2000;
    rd(1, R_TS_CNT, v);
    chk(v === (32'hDEAD5678 & MASK), $sformatf("cfd_ts_cnt %h with ts_sel 2, expected the vector %h", v, 32'hDEAD5678 & MASK));
    send_ext(32'hDEAD5678, 32'h13572468, 16'h6000);
    $display("  vector DEAD5678 then 13572468: Rx stamp %h, Tx stamp %h", ts_rx, ts_tx);
    chk(ts_rx === (32'hDEAD5678 & MASK), $sformatf("Rx stamp %h, expected %h (the vector at the SOF)", ts_rx, 32'hDEAD5678 & MASK));
    chk(ts_tx === (32'hDEAD5678 & MASK), $sformatf("Tx stamp %h, expected %h", ts_tx, 32'hDEAD5678 & MASK));
    send_ext(32'h0000ABCD, 32'hFFFFFFFF, 16'h6001);
    chk(ts_rx === (32'h0000ABCD & MASK), $sformatf("second frame: Rx stamp %h, expected %h", ts_rx, 32'h0000ABCD & MASK));
    chk(ts_tx === (32'h0000ABCD & MASK), $sformatf("second frame: Tx stamp %h, expected %h", ts_tx, 32'h0000ABCD & MASK));
    // back to the internal counter: the vector is not used
    set_ts(0, 2'd1, 4'd0);
    set_ts(1, 2'd1, 4'd0);
    n0.ts_ext = 32'hDEAD5678; n1.ts_ext = 32'hDEAD5678;
    send_ext(32'hDEAD5678, 32'hDEAD5678, 16'h6002);
    chk(ts_rx !== (32'hDEAD5678 & MASK), $sformatf("ts_sel 1: Rx stamp %h is the vector", ts_rx));
    chk(ts_tx !== (32'hDEAD5678 & MASK), $sformatf("ts_sel 1: Tx stamp %h is the vector", ts_tx));
    // reserved code 3: zero stamps
    set_ts(0, 2'd3, 4'd0);
    set_ts(1, 2'd3, 4'd0);
    send_ext(32'hDEAD5678, 32'hDEAD5678, 16'h6003);
    chk(ts_rx === 32'd0 && ts_tx === 32'd0, $sformatf("ts_sel 3: stamps %h and %h, expected 0", ts_rx, ts_tx));
    case_end();

    case_begin("SYS-C-17", W == 16 ? "16-bit counter" : "32-bit counter");
    set_ts(1, 2'd1, 4'd0);
    n_apb_write(1, R_IRQ, 32'h00400000);
    n1.dut.u_ts.reg_ts_count = (W == 16) ? 32'h0000FFF0 : 32'hFFFFFFF0;
    #100;
    rd(1, R_IRQ, v);
    chk(v[22] === 1'b0, "ts_wrap raised before the wrap");
    #2000;
    rd(1, R_IRQ, v);
    rd(1, R_TS_CNT, v2);
    $display("  after the wrap: raw %h, counter %0d", v, v2);
    chk(v[22] === 1'b1, "ts_wrap not raised at the wrap");
    chk(v2 < 32'd1000, $sformatf("counter %h after the wrap, expected a small value", v2));
    if (W == 16) begin
      // the 16-bit counter wraps at 65536 ticks: force it a few ticks below and read the stamps around the wrap
      n_apb_write(1, R_IRQ, 32'h00400000);
      n1.dut.u_ts.reg_ts_count = 32'h0000FFFF;
      #200;
      rd(1, R_TS_CNT, v);
      chk(v[31:16] === 16'd0, $sformatf("cfd_ts_cnt %h has bits above 15 in the 16-bit build", v));
    end
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

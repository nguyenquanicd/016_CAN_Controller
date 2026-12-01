`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-17 of section 15.5 (timestamps, REQ-TS-001, REQ-TS-002): the counter runs with the source
// ts_sel = 1 (reset value) and the prescaler ts_pres (one tick per ts_pres + 1 CAN clock periods of 25 ns), is
// stopped with ts_sel = 0, and the Rx timestamp of a frame is the counter at its SOF. Not covered: the external
// vector and the 16-bit counter. The Tx event timestamp and the wrap event are checked; DEC-132, DEC-133.
module tb_sys_ts;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TS_CFG = 16'hD0, R_TS_CNT = 16'hD4;
  localparam real TICK_NS = 25.0;
  // cfd_ts_cnt is a snapshot of the CAN domain; a read shows the counter 1825 ns old (measured, constant)
  localparam real READ_LAG_NS = 1825.0;

  frame_t fa;
  logic ok, got;
  logic [31:0] v, v2, w0, w1, w2;
  logic [511:0] d;
  int fr0, fr1;
  real t0, t1, sof0, sof1, exp_ticks;

  // Write cfd_ts_cfg of node n (needs INIT and CCE)
  task automatic set_ts(input int n, input logic [1:0] sel, input logic [3:0] pres);
    set_ctrl(n, OPTS | 32'h3);
    n_apb_write(n, R_TS_CFG, {26'd0, pres, sel});
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);
    #30000;
  endtask

  // Read the counter twice, dt ns apart; the difference in ticks
  task automatic cnt_delta(input int n, input real dt, output int ticks);
    rd(n, R_TS_CNT, v);
    t0 = $realtime;
    #(dt);
    rd(n, R_TS_CNT, v2);
    t1 = $realtime;
    ticks = int'(v2) - int'(v);
  endtask

  // Send fa from N0 and return the Rx element of N1 (timestamp word) and the SOF time on the bus
  task automatic send_get(input logic [15:0] m, output logic [31:0] ts, output real sof);
    fr0 = frames_on_bus();
    n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #20000;
    sof = bus.frame_start[fr0];
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(got, "no Rx element in N1");
    ts = w2;
    do n_rx0_pop(2, got, v, v2, w1, d); while (got);
  endtask

  int tk, tk2;
  logic [31:0] cref;
  int pidx;
  logic [31:0] tsa, tsb;
  real sa, sb, dt_ns;
  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    fa = pat(11'h250, 4'd2);

    case_begin("SYS-C-17", "counter source and prescaler");
    rd(1, R_TS_CFG, v);
    chk(v[1:0] == 2'd1 && v[5:2] == 4'd0, $sformatf("reset value of cfd_ts_cfg %h, expected ts_sel 1, ts_pres 0", v));
    cnt_delta(1, 20000.0, tk);
    $display("  ts_sel 1, ts_pres 0: %0d ticks in %0.0f ns", tk, t1 - t0);
    exp_ticks = (t1 - t0) / TICK_NS;
    chk(tk > exp_ticks * 0.95 && tk < exp_ticks * 1.05, $sformatf("ts_sel 1 pres 0: %0d ticks, expected about %0.0f", tk, exp_ticks));
    set_ts(1, 2'd1, 4'd3);
    cnt_delta(1, 20000.0, tk);
    $display("  ts_sel 1, ts_pres 3: %0d ticks in %0.0f ns", tk, t1 - t0);
    exp_ticks = (t1 - t0) / (TICK_NS * 4.0);
    chk(tk > exp_ticks * 0.95 && tk < exp_ticks * 1.05, $sformatf("ts_sel 1 pres 3: %0d ticks, expected about %0.0f", tk, exp_ticks));
    set_ts(1, 2'd0, 4'd0);
    cnt_delta(1, 20000.0, tk);
    $display("  ts_sel 0: %0d ticks in %0.0f ns", tk, t1 - t0);
    chk(tk == 0, $sformatf("ts_sel 0: the counter changed by %0d, expected stopped", tk));
    case_end();

    case_begin("SYS-C-17", "Rx timestamp is the counter at the SOF");
    // the counter value read before a frame plus the ticks up to its SOF (and the age of the snapshot) is the
    // value expected in the element
    for (int k = 0; k < 3; k++) begin
      set_ts(1, 2'd1, k == 2 ? 4'd3 : 4'd0);
      #(20000 * k);
      rd(1, R_TS_CNT, cref);
      t0 = $realtime;
      send_get(16'h4000 + 16'(k), tsa, sa);
      exp_ticks = real'(cref) + (sa - t0 + READ_LAG_NS) / (TICK_NS * (k == 2 ? 4.0 : 1.0));
      $display("  frame %0d, pres %0d: SOF %0.0f ns, counter %0d at %0.0f ns, expected %0.0f, element %0d",
               k, k == 2 ? 3 : 0, sa, cref, t0, exp_ticks, tsa);
      chk(real'(tsa) > exp_ticks - 8.0 && real'(tsa) < exp_ticks + 8.0,
          $sformatf("frame %0d: Rx timestamp %0d, expected about %0.0f", k, tsa, exp_ticks));
    end
    // two frames: the difference of the stamps is the SOF spacing in ticks
    set_ts(1, 2'd1, 4'd0);
    send_get(16'h4010, tsa, sa);
    #50000;
    send_get(16'h4011, tsb, sb);
    exp_ticks = (sb - sa) / TICK_NS;
    $display("  SOF %0.0f and %0.0f ns, stamps %0d and %0d, expected difference %0.0f", sa, sb, tsa, tsb, exp_ticks);
    chk(int'(tsb) - int'(tsa) > exp_ticks - 3 && int'(tsb) - int'(tsa) < exp_ticks + 3,
        $sformatf("timestamp difference %0d ticks, expected %0.0f (SOF spacing %0.0f ns)", int'(tsb) - int'(tsa), exp_ticks, sb - sa));
    set_ts(1, 2'd0, 4'd0);
    send_get(16'h4020, tsa, sa);
    chk(tsa == 32'd0, $sformatf("ts_sel 0: Rx timestamp %0d, expected 0", tsa));
    set_ts(1, 2'd1, 4'd0);
    case_end();

    case_begin("SYS-C-17", "Tx event timestamp");
    // N0 transmits; its event element (3 words, the stamp is word 2) holds the counter at the SOF of its own frame
    set_ts(0, 2'd1, 4'd0);
    for (int k = 0; k < 3; k++) begin
      n_apb_read(0, 16'hC4, v);                            // cfd_txe_sts: pidx
      pidx = int'(v[17:12]);
      rd(0, R_TS_CNT, cref);
      t0 = $realtime;
      fr0 = frames_on_bus();
      n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h5000 + 16'(k));
      n_tx_request(0, 32'd1);
      n_wait_tx_done(0, 0, 1500000, ok);
      #20000;
      sa = bus.frame_start[fr0];
      tsa = n0.mem[16'h300 + 3 * pidx + 2];
      exp_ticks = real'(cref) + (sa - t0 + READ_LAG_NS) / TICK_NS;
      $display("  Tx frame %0d: SOF %0.0f ns, counter %0d at %0.0f ns, expected %0.0f, event %0d (element %0d)",
               k, sa, cref, t0, exp_ticks, tsa, pidx);
      chk(real'(tsa) > exp_ticks - 8.0 && real'(tsa) < exp_ticks + 8.0,
          $sformatf("Tx frame %0d: event timestamp %0d, expected about %0.0f", k, tsa, exp_ticks));
      n_apb_read(0, 16'hC4, v);
      n_apb_write(0, 16'hC8, (32'd1 << 8) | 32'(v[11:6]));      // acknowledge the event
      do n_rx0_pop(1, got, v, v2, w1, d); while (got);
      do n_rx0_pop(2, got, v, v2, w1, d); while (got);
      #(30000 * k);
    end
    case_end();

    case_begin("SYS-C-17", "wrap of the counter");
    // the counter is forced to 16 ticks below the wrap; the event ts_wrap (bit 22 of cfd_irq_raw) must come once
    n_apb_write(1, R_IRQ, 32'h00400000);
    n1.dut.u_ts.reg_ts_count = 32'hFFFFFFF0;
    #100;
    rd(1, R_IRQ, v);
    chk(v[22] === 1'b0, "ts_wrap raised before the wrap");
    #1000;
    rd(1, R_IRQ, v);
    rd(1, R_TS_CNT, v2);
    $display("  after the wrap: raw %h, counter %0d", v, v2);
    chk(v[22] === 1'b1, "ts_wrap not raised at the wrap");
    chk(v2 < 32'd1000, $sformatf("counter %h after the wrap, expected a small value", v2));
    n_apb_write(1, R_IRQ, 32'h00400000);
    #10000;
    rd(1, R_IRQ, v);
    chk(v[22] === 1'b0, "ts_wrap raised again without a second wrap");
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

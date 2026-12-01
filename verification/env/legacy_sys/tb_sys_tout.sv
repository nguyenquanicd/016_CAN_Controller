`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of the timeout counter (REQ-TS-003): a 16-bit down-counter in the BUS clock domain (10 ns per tick),
// continuous or restarted by Rx FIFO 0, Rx FIFO 1 or the Tx event FIFO, that raises the interrupt flag tout (bit 23
// of cfd_irq_raw) when it reaches zero and stops at zero in the restart modes. The flag goes to o_irq_0 or o_irq_1
// through the enable, the line select and the line enables like every other flag.
module tb_sys_tout;
`include "sys_env.svh"
`include "sys_err_env.svh"
`include "sys_rx_env.svh"

  localparam logic [15:0] R_TOUT_CFG = 16'hD8, R_TOUT_CNT = 16'hDC;
  localparam int B_TOUT = 23;
  localparam real TICK_NS = 10.0;
  localparam logic [15:0] R_LINE = 16'h40;

  function automatic bit irq_level(input int n, input int line);
    case (n)
      0: return line == 0 ? irq0_0 : irq1_0;
      1: return line == 0 ? irq0_1 : irq1_1;
      default: return line == 0 ? irq0_2 : irq1_2;
    endcase
  endfunction

  frame_t fa;
  logic ok, got;
  logic [31:0] v, v2, w0, w1, w2;
  logic [511:0] d;
  int tk, n_ev;

  // cfd_tout_cfg is written at any time (DEC-142); the counter is written off first, then on
  task automatic tout_start(input int n, input logic [1:0] sel, input logic [15:0] per);
    n_apb_write(n, R_TOUT_CFG, {13'd0, per, sel, 1'b0});
    n_apb_write(n, R_TOUT_CFG, {13'd0, per, sel, 1'b1});
  endtask
  task automatic tout_stop(input int n);
    n_apb_write(n, R_TOUT_CFG, 32'd0);
    n_apb_write(n, R_IRQ, 32'd1 << B_TOUT);
  endtask

  // check the flag tout of cfd_irq_raw of node n
  task automatic chk_tout(input int n, input bit expected, input string what);
    logic [31:0] r;
    n_apb_read(n, 16'h30, r);
    chk(r[B_TOUT] === expected, what);
  endtask

  task automatic send_one(input int s, input frame_t fr, input logic [15:0] m);
    n_put_tx(s, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(s, 32'd1);
    n_wait_tx_done(s, 0, 1500000, ok);
  endtask

  // drain Rx FIFO 0 of the nodes and acknowledge the Tx events of N0
  task automatic drain();
    logic [31:0] st;
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
    n_apb_read(0, 16'hC4, st);
    while (st[5:0] != 0) begin
      n_apb_write(0, 16'hC8, (32'd1 << 8) | 32'(st[11:6]));
      n_apb_read(0, 16'hC4, st);
    end
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    fa = pat(11'h270, 4'd1);

    case_begin("SYS-C-tout", "counter off, continuous mode, period 0");
    n_apb_write(1, R_IRQ, 32'hFFFFFFFF);
    rd(1, R_TOUT_CNT, v);
    chk(v[15:0] == 16'd0, $sformatf("counter %0d while off, expected 0", v[15:0]));
    #20000;
    chk_tout(1, 1'b0, "tout raised while the counter is off");
    // continuous, period 1000 ticks = 10 us: no event at once, then one about every 10 us
    tout_start(1, 2'd0, 16'd1000);
    #2000;
    chk_tout(1, 1'b0, "tout raised 2 us after the start of a 10 us period (the counter must run down first)");
    rd(1, R_TOUT_CNT, v);
    #1000;
    rd(1, R_TOUT_CNT, v2);
    $display("  continuous: counter %0d then %0d 1 us later", v[15:0], v2[15:0]);
    chk(int'(v[15:0]) - int'(v2[15:0]) > 70 && int'(v[15:0]) - int'(v2[15:0]) < 130,
        $sformatf("counter fell by %0d in 1 us, expected about 100", int'(v[15:0]) - int'(v2[15:0])));
    #12000;
    chk_tout(1, 1'b1, "tout not raised after more than one period");
    n_apb_write(1, R_IRQ, 32'd1 << B_TOUT);
    #2000;
    chk_tout(1, 1'b0, "tout raised again 2 us after it was cleared");
    #10000;
    chk_tout(1, 1'b1, "tout not raised for the second period");
    // switching off clears the counter
    tout_stop(1);
    #2000;
    rd(1, R_TOUT_CNT, v);
    chk(v[15:0] == 16'd0, $sformatf("counter %0d after the switch-off, expected 0", v[15:0]));
    #30000;
    chk_tout(1, 1'b0, "tout raised after the switch-off");
    // period 0 is treated as 1: an event on every tick
    tout_start(1, 2'd0, 16'd0);
    #1000;
    chk_tout(1, 1'b1, "period 0: no event");
    tout_stop(1);
    case_end();

    case_begin("SYS-C-tout", "restart by Rx FIFO 0");
    // period 30000 ticks = 300 us; the counter waits for the first frame, a frame restarts it
    tout_start(1, 2'd1, 16'd30000);
    #400000;
    chk_tout(1, 1'b0, "tout raised before the first frame (the counter must wait for a restart)");
    send_one(0, fa, 16'h7000);
    #20000;
    rd(1, R_TOUT_CNT, v);
    $display("  after a frame: counter %0d", v[15:0]);
    chk(v[15:0] > 16'd25000 && v[15:0] < 16'd30000, $sformatf("counter %0d after a frame, expected a little below 30000", v[15:0]));
    for (int k = 0; k < 3; k++) begin
      #150000;                                   // half a period: the next frame restarts the counter
      send_one(0, fa, 16'h7001 + 16'(k));
      #20000;
      chk_tout(1, 1'b0, $sformatf("tout raised although frame %0d came in time", k));
    end
    #250000;
    chk_tout(1, 1'b0, "tout raised before the period ended");
    #100000;
    chk_tout(1, 1'b1, "tout not raised after 300 us without a frame");
    rd(1, R_TOUT_CNT, v);
    chk(v[15:0] == 16'd0, $sformatf("counter %0d after the timeout, expected it to stop at 0", v[15:0]));
    n_apb_write(1, R_IRQ, 32'd1 << B_TOUT);
    #400000;
    chk_tout(1, 1'b0, "tout raised again without a restart");
    drain();
    tout_stop(1);
    case_end();

    case_begin("SYS-C-tout", "restart by the Tx event FIFO (N0)");
    drain();
    tout_start(0, 2'd2, 16'd30000);
    #400000;
    chk_tout(0, 1'b0, "N0: tout raised before the first Tx event");
    send_one(0, fa, 16'h7100);
    #20000;
    rd(0, R_TOUT_CNT, v);
    $display("  after a Tx event: counter %0d", v[15:0]);
    chk(v[15:0] > 16'd25000 && v[15:0] < 16'd30000, $sformatf("N0: counter %0d after a Tx event, expected a little below 30000", v[15:0]));
    #150000;
    send_one(0, fa, 16'h7101);
    #20000;
    chk_tout(0, 1'b0, "N0: tout raised although the second event came in time");
    #400000;
    chk_tout(0, 1'b1, "N0: tout not raised after the period without a Tx event");
    drain();
    tout_stop(0);
    case_end();

    case_begin("SYS-C-tout", "restart by Rx FIFO 1");
    // non-matching frames go to Rx FIFO 1 (anfs = 1); FIFO 0 stays empty
    cfg_rx(1, OPTS, 0, 0, 2'd1, 2'd1, 16, 8, 1'b0, 8, 4, 1'b0);
    tout_start(1, 2'd1, 16'd30000);                       // restart by FIFO 0: frames in FIFO 1 must not restart it
    send_one(0, fa, 16'h7200);
    #20000;
    rd(1, R_TOUT_CNT, v);
    chk(v[15:0] == 16'd0, $sformatf("sel 1: counter %0d after a frame in Rx FIFO 1, expected 0 (no restart)", v[15:0]));
    #400000;
    chk_tout(1, 1'b0, "sel 1: tout raised although only Rx FIFO 1 received a frame");
    pop_fifo(1, 1, got, w0, w1, w2, d);
    chk(got, "the frame is not in Rx FIFO 1");
    tout_stop(1);
    tout_start(1, 2'd3, 16'd30000);                       // restart by FIFO 1
    #400000;
    chk_tout(1, 1'b0, "sel 3: tout raised before the first frame");
    send_one(0, fa, 16'h7201);
    #20000;
    rd(1, R_TOUT_CNT, v);
    $display("  after a frame in FIFO 1: counter %0d", v[15:0]);
    chk(v[15:0] > 16'd25000 && v[15:0] < 16'd30000, $sformatf("sel 3: counter %0d after a frame, expected a little below 30000", v[15:0]));
    #150000;
    send_one(0, fa, 16'h7202);
    #20000;
    chk_tout(1, 1'b0, "sel 3: tout raised although the second frame came in time");
    #250000;
    chk_tout(1, 1'b0, "sel 3: tout raised before the period ended");
    #100000;
    chk_tout(1, 1'b1, "sel 3: tout not raised after 300 us without a frame in Rx FIFO 1");
    rd(1, R_TOUT_CNT, v);
    chk(v[15:0] == 16'd0, $sformatf("sel 3: counter %0d after the timeout, expected 0", v[15:0]));
    pop_fifo(1, 1, got, w0, w1, w2, d);
    pop_fifo(1, 1, got, w0, w1, w2, d);
    tout_stop(1);
    case_end();

    case_begin("SYS-C-tout", "interrupt lines");
    // continuous mode with period 5000 ticks = 50 us on N1; the flag is bit 23 of the interrupt registers
    n_apb_write(1, R_IRQ, 32'hFFFFFFFF);
    n_apb_write(1, RX_IRQ_EN, 32'd0);
    n_apb_write(1, R_LINE, 32'd0);
    n_apb_write(1, RX_IRQ_GEN, 32'd3);
    tout_start(1, 2'd0, 16'd5000);
    #60000;
    chk_tout(1, 1'b1, "tout not raised after one period");
    chk(!irq_level(1, 0) && !irq_level(1, 1), "an interrupt line is high although the flag is masked");
    n_apb_write(1, RX_IRQ_EN, 32'd1 << B_TOUT);
    #1000;
    chk(irq_level(1, 0) && !irq_level(1, 1), $sformatf("enabled, line 0: o_irq_0 %b o_irq_1 %b, expected 1 0", irq_level(1, 0), irq_level(1, 1)));
    n_apb_write(1, R_LINE, 32'd1 << B_TOUT);
    #1000;
    chk(!irq_level(1, 0) && irq_level(1, 1), $sformatf("line select 1: o_irq_0 %b o_irq_1 %b, expected 0 1", irq_level(1, 0), irq_level(1, 1)));
    n_apb_write(1, RX_IRQ_GEN, 32'd1);                    // line 1 off
    #1000;
    chk(!irq_level(1, 0) && !irq_level(1, 1), "line 1 switched off: a line is still high");
    n_apb_write(1, RX_IRQ_GEN, 32'd3);
    n_apb_write(1, R_LINE, 32'd0);
    // W1C: the line falls, and comes again with the next period
    n_apb_write(1, R_IRQ, 32'd1 << B_TOUT);
    #2000;
    chk(!irq_level(1, 0), "o_irq_0 still high after W1C");
    #55000;
    chk(irq_level(1, 0) && !irq_level(1, 1), "o_irq_0 did not rise again with the next period");
    tout_stop(1);
    #2000;
    chk(!irq_level(1, 0) && !irq_level(1, 1), "a line is high after the counter was switched off and the flag cleared");
    n_apb_write(1, RX_IRQ_EN, 32'd0);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

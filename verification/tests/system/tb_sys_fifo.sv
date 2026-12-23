`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-15 of section 15.5: the states of the two Rx FIFOs. N1 holds a FIFO of `num` elements with
// watermark `wm` and receives `nfr` frames from N0 without acknowledging any, first in blocking mode (the frames
// beyond `num` are lost) and then in overwrite mode (the oldest are replaced). FIFO 0 (16 elements, watermark 8, 18
// frames) is reached by the rule for frames without a match = FIFO 0, FIFO 1 (8 elements, watermark 4, 10 frames)
// by the rule = FIFO 1. Fill, full, lost, the interrupt flags, the output o_irq_0, the put and get index and the
// generation field of the elements are checked at every step.
module tb_sys_fifo;
`include "sys_env.svh"
`include "sys_rx_env.svh"

  frame_t fr[18];
  logic [31:0] r, rq, w0, w1, w2;
  logic [511:0] d;
  logic got;
  int k, gen_base, gen;

  task automatic make_frames(input logic [10:0] id0, input int n);
    for (int i = 0; i < n; i++)
      fr[i] = mk_std(id0 + 11'(i), 4'(2 + i % 7), 1'b0);
  endtask

  // One pass: fifo 0 or 1, size num, watermark wm, nfr frames, blocking (ovw 0) or overwrite (ovw 1)
  task automatic run_fifo(input int fifo, input int num, input int wm, input int nfr, input bit ovw, input logic [10:0] id0);
    string nm;
    logic [15:0] sts_a;
    int sh, repl, other;
    nm = $sformatf("FIFO %0d %s", fifo, ovw ? "overwrite" : "blocking");
    sh = 4 * fifo;                                    // interrupt flags: rx0 at bits 3:0, rx1 at bits 7:4
    sts_a = fifo == 0 ? RX_F0_STS : RX_F1_STS;
    other = 1 - fifo;
    repl = nfr - num;                                 // frames beyond the size: lost or replacing the oldest
    cfg_rx(1, 32'd0, 0, 0, 2'(fifo), 2'(fifo), 16, 8, fifo == 0 ? ovw : 0, 8, 4, fifo == 1 ? ovw : 0);
    n_apb_write(1, RX_IRQ_EN, 32'hFF);
    n_apb_write(1, RX_IRQ_GEN, 32'h1);               // line 0 on; the flags use line 0 (cfd_irq_line = 0)
    n_apb_write(1, RX_IRQ, 32'hFFFFFFFF);
    #2000;
    case_begin("SYS-C-15", $sformatf("%s: %0d frames into %0d places, watermark %0d", nm, nfr, num, wm));
    make_frames(id0, nfr);
    n_apb_read(1, RX_IRQ, rq);
    chk(rq[7:0] == 8'd0 && irq0_1 === 1'b0, $sformatf("%s: flags %h or o_irq_0 %b not clear before the test", nm, rq[7:0], irq0_1));
    for (k = 1; k <= nfr; k++) begin
      send_frame(0, 0, fr[k-1], 16'(k));
      #30000;
      n_apb_read(1, sts_a, r);
      n_apb_read(1, RX_IRQ, rq);
      chk(r[18:12] == 7'(k > num ? num : k), $sformatf("%s frame %0d: fill %0d, expected %0d", nm, k, r[18:12], k > num ? num : k));
      chk(r[19] === (k >= num), $sformatf("%s frame %0d: full %b, expected %b", nm, k, r[19], k >= num));
      if (!ovw) begin
        chk(r[20] === (k > num), $sformatf("%s frame %0d: lost %b, expected %b", nm, k, r[20], k > num));
        chk(r[11:6] == 6'((k > num ? num : k) % num), $sformatf("%s frame %0d: put index %0d, expected %0d", nm, k, r[11:6], (k > num ? num : k) % num));
        chk(r[5:0] == 6'd0, $sformatf("%s frame %0d: get index %0d moved without acknowledge", nm, k, r[5:0]));
      end else if (k > num) begin
        chk(r[5:0] == 6'((k - num) % num), $sformatf("%s frame %0d: get index %0d, expected %0d (oldest replaced)", nm, k, r[5:0], (k - num) % num));
      end
      chk(rq[sh]     === 1'b1,      $sformatf("%s frame %0d: new flag not raised", nm, k));
      chk(rq[sh + 1] === (k >= wm),  $sformatf("%s frame %0d: watermark flag %b, expected %b (watermark %0d)", nm, k, rq[sh + 1], k >= wm, wm));
      chk(rq[sh + 2] === (k >= num), $sformatf("%s frame %0d: full flag %b, expected %b", nm, k, rq[sh + 2], k >= num));
      chk(rq[sh + 3] === (k > num),  $sformatf("%s frame %0d: lost flag %b, expected %b", nm, k, rq[sh + 3], k > num));
      chk(rq[4 * other + 3 -: 4] == 4'd0, $sformatf("%s frame %0d: flags of the other FIFO %h set", nm, k, rq[4 * other + 3 -: 4]));
      chk(irq0_1 === 1'b1, $sformatf("%s frame %0d: o_irq_0 low although flags are enabled", nm, k));
      chk(irq1_1 === 1'b0, $sformatf("%s frame %0d: o_irq_1 high although the flags use line 0", nm, k));
    end
    // read the stored frames in order; the get index follows the acknowledge
    gen_base = -1;
    for (k = 0; k < num; k++) begin
      n_apb_read(1, sts_a, r);
      if (!ovw) chk(r[5:0] == 6'(k), $sformatf("%s read %0d: get index %0d, expected %0d", nm, k, r[5:0], k));
      pop_fifo(1, fifo, got, w0, w1, w2, d);
      chk(got, $sformatf("%s read %0d: no element", nm, k));
      if (got) begin
        check_rx($sformatf("%s element %0d (frame %0d)", nm, k, (ovw ? repl : 0) + k + 1), fr[(ovw ? repl : 0) + k], w0, w1, w2, d);
        gen = w1[23:22];
        if (ovw) begin
          if (k == 0) gen_base = gen;
          if (k < num - repl) chk(gen == gen_base, $sformatf("%s element %0d: generation %0d, expected %0d", nm, k, gen, gen_base));
          // BUG-204 (HDS 10.11.5): the generation is even at rest and steps by 2 per write (odd while a write is in progress)
          else                chk(gen == (gen_base + 2) % 4, $sformatf("%s element %0d: generation %0d, expected %0d (written twice)", nm, k, gen, (gen_base + 2) % 4));
        end
      end
      if (k == 0) begin
        n_apb_read(1, sts_a, r);
        chk(r[19] === 1'b0 && r[18:12] == 7'(num - 1), $sformatf("%s after the first acknowledge: full %b fill %0d, expected 0 and %0d", nm, r[19], r[18:12], num - 1));
      end
    end
    n_apb_read(1, sts_a, r);
    chk(r[18:12] == 7'd0, $sformatf("%s after the reads: fill %0d, expected 0", nm, r[18:12]));
    chk(r[5:0] == 6'((ovw ? repl + num : num) % num), $sformatf("%s after the reads: get index %0d, expected %0d", nm, r[5:0], (ovw ? repl + num : num) % num));
    if (!ovw) $display("  %s: lost flag after the drain = %b", nm, r[20]);
    n_apb_write(1, RX_IRQ, 32'hFF);
    #2000;
    n_apb_read(1, RX_IRQ, rq);
    chk(rq[7:0] == 8'd0 && irq0_1 === 1'b0, $sformatf("%s after the write of 1: flags %h, o_irq_0 %b, expected clear", nm, rq[7:0], irq0_1));
    case_end();
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, 32'd0, 2, 8'd0);
      n_configure(1, 32'd0, 2, 8'd0);
      n_configure(2, 32'd0, 2, 8'd0);
    join
    #40000;

    run_fifo(0, 16, 8, 18, 0, 11'h100);
    run_fifo(0, 16, 8, 18, 1, 11'h300);
    run_fifo(1, 8, 4, 10, 0, 11'h400);
    run_fifo(1, 8, 4, 10, 1, 11'h500);

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #100000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

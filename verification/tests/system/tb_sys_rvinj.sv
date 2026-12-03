`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-41 of section 15.5 (RV-009, REQ-IF-004, DEC-171): the build option PARA_CANFD_IRQ_INJ_EN.
// Build with -DIRQ_INJ_N=0: a written injection bit of the main bank (cfd_irq_inj), the TTCAN bank (cfd_ttirq_inj) and the delay
// compensation bank (cfd_tirq_inj) creates no raw event; a hardware event (a received frame) still sets cfd_irq_raw.rx0_new.
// Build with -DIRQ_INJ_N=1 (default): the same writes create the events (the three banks work).
module tb_sys_rvinj;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_INJ = 16'h38, R_TTRAW = 16'h250, R_TTINJ = 16'h258, R_TDRAW = 16'h260, R_TDINJ = 16'h268;
  frame_t fa;
  logic [31:0] v;
  logic got;
  logic [31:0] w0, w1, w2;
  logic [511:0] d;

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    n_apb_write(2, R_IRQ, 32'hFFFFFFFF);
    n_apb_write(2, R_TTRAW, 32'hFFFFFFFF);
    n_apb_write(2, R_TDRAW, 32'hFFFFFFFF);
    case_begin("SYS-C-41", "interrupt injection build option");
    n_apb_write(2, R_INJ, 32'h00000402);       // rx0_wm and tx_can
    n_apb_write(2, R_TTINJ, 32'h00000001);     // cfe
    n_apb_write(2, R_TDINJ, 32'h00000001);     // tdc_to
    #4000;
    rd(2, R_IRQ, v);
    chk(v[1] === (`IRQ_INJ_N == 1), $sformatf("main bank: raw %h, rx0_wm = %b with injection %0d", v, v[1], `IRQ_INJ_N));
    chk(v[10] === (`IRQ_INJ_N == 1), $sformatf("main bank: raw %h, tx_can = %b with injection %0d", v, v[10], `IRQ_INJ_N));
    rd(2, R_TTRAW, v);
    chk(v[0] === (`IRQ_INJ_N == 1), $sformatf("TTCAN bank: raw %h, cfe = %b with injection %0d", v, v[0], `IRQ_INJ_N));
    rd(2, R_TDRAW, v);
    chk(v[0] === (`IRQ_INJ_N == 1), $sformatf("delay compensation bank: raw %h, tdc_to = %b with injection %0d", v, v[0], `IRQ_INJ_N));
    // a hardware event is not affected by the option
    n_apb_write(2, R_INJ, 32'd0);
    n_apb_write(2, R_TTINJ, 32'd0);
    n_apb_write(2, R_TDINJ, 32'd0);
    n_apb_write(2, R_IRQ, 32'hFFFFFFFF);
    fa = pat(11'h222, 4'd4);
    send_frame(0, 0, fa, 16'h4100);
    #40000;
    rd(2, R_IRQ, v);
    chk(v[0] === 1'b1, $sformatf("hardware event: raw %h, rx0_new not set by a received frame", v));
    expect_rx(2, "received frame", fa);
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

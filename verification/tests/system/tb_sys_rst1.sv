`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of a reset of one domain only (REQ-RESET-002 as changed by DEC-182; RDC review 2026-12-08 G-01): a low level on
// i_rst_n_can alone, or on i_rst_n_bus alone, resets both domains of N2, so that no CDC primitive keeps one half running
// against a reset other half (no spurious event, no false FIFO level, no torn bundle). After each reset N2 reads back the
// same register and interrupt state as after a reset of both pins together (the reference case), and works again after a
// new configuration.
// Before the fix only the domain of the asserted pin was reset and the BUS registers kept their programmed values.
module tb_sys_rst1;
`include "sys_env.svh"
`include "sys_err_env.svh"

  frame_t f;
  logic ok;
  logic [31:0] v, w0, w1, w2, ctrl_rst, ctrl_ref, irq_ref;
  logic [511:0] d;
  logic got;
  bit saw_can_low, saw_bus_low;

  // Watch both synchronized reset outputs of N2 while one pin is pulsed
  always @(negedge n2.dut.w_rst_n_can) saw_can_low = 1'b1;
  always @(negedge n2.dut.w_rst_n_bus) saw_bus_low = 1'b1;

  task automatic exchange(input string tag, input logic [10:0] id, input logic [15:0] m);
    f = mk_std(id, 4'd4, 1'b0);
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    chk(ok, {tag, ": N0 did not complete"});
    #60000;
    expect_rx(2, tag, f);
    expect_rx(1, {tag, " N1"}, f);
  endtask

  task automatic check_reset_state(input string tag);
    rd(2, R_CTRL, v);
    chk(v === ctrl_ref, $sformatf("%s: cfd_ctrl %h, expected %h as after a reset of both pins", tag, v, ctrl_ref));
    rd(2, R_IRQ, v);
    chk(v === irq_ref, $sformatf("%s: cfd_irq %h, expected %h as after a reset of both pins", tag, v, irq_ref));
  endtask

  // Start a frame of N0, pulse the selected reset pins of N2 in its reception, wait for the end of the frame
  task automatic reset_in_frame(input logic [10:0] id, input logic [15:0] m, input bit can_pin, input bit bus_pin);
    saw_can_low = 0; saw_bus_low = 0;
    f = mk_std(id, 4'd8, 1'b0);
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, m);
    n_tx_request(0, 32'd1);
    #60000;
    if (can_pin) n2.rst_n_can = 1'b0;
    if (bus_pin) n2.rst_n_bus = 1'b0;
    #1000;
    n2.rst_n_can = 1'b1; n2.rst_n_bus = 1'b1;
    n_wait_tx_done(0, 0, 1500000, ok);
    #60000;
  endtask

  // Reconfigure N2 and empty the receive FIFOs of N1 and N2 (N1 stored the frame of the reset)
  task automatic restart_n2();
    n_configure(2, OPTS, 2, 8'd0);
    #40000;
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
  endtask

  initial begin
    #1000;
    rd(2, R_CTRL, ctrl_rst);
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    exchange("before any reset", 11'h123, 16'hE000);

    case_begin("SYS-RST-1", "reference: both pins together during a frame");
    reset_in_frame(11'h120, 16'hE00A, 1'b1, 1'b1);
    chk(saw_can_low && saw_bus_low, "both resets expected with both pins low");
    rd(2, R_CTRL, ctrl_ref);
    rd(2, R_IRQ, irq_ref);
    chk(ctrl_ref === ctrl_rst, $sformatf("cfd_ctrl %h after the reset of both pins, power-up value %h", ctrl_ref, ctrl_rst));
    $display("  reference after a reset of both pins: cfd_ctrl %h, cfd_irq %h", ctrl_ref, irq_ref);
    restart_n2();
    exchange("after the reset of both pins", 11'h121, 16'hE00B);
    case_end();

    case_begin("SYS-RST-1", "a low level on i_rst_n_can alone resets both domains");
    reset_in_frame(11'h124, 16'hE001, 1'b1, 1'b0);
    chk(saw_can_low, "the CAN-domain reset did not assert");
    chk(saw_bus_low, "the BUS-domain reset did not assert with i_rst_n_can alone");
    check_reset_state("after i_rst_n_can alone");
    restart_n2();
    exchange("after the CAN-only reset", 11'h125, 16'hE002);
    case_end();

    case_begin("SYS-RST-1", "a low level on i_rst_n_bus alone resets both domains");
    reset_in_frame(11'h126, 16'hE003, 1'b0, 1'b1);
    chk(saw_bus_low, "the BUS-domain reset did not assert");
    chk(saw_can_low, "the CAN-domain reset did not assert with i_rst_n_bus alone");
    check_reset_state("after i_rst_n_bus alone");
    restart_n2();
    exchange("after the BUS-only reset", 11'h127, 16'hE004);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

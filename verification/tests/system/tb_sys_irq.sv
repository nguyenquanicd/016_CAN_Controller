`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-16 of section 15.5 (interrupts, REQ-IF-004): o_irq_0 and o_irq_1 follow raw, enable, line
// select and the line enables; every flag is set by its event or by the injection bit (one event per rising edge),
// cleared by writing one, and independent of the other flags. Real causes: tx_done, rx0_new, per_arb, per_dat.
module tb_sys_irq;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_EN = 16'h34, R_INJ = 16'h38, R_STSI = 16'h3C, R_TXB_IE = 16'hB0, R_LINE = 16'h40, R_GEN = 16'h44;
  localparam int B_RX0_NEW = 0, B_TX_DONE = 9, B_TX_CAN = 10, B_PER_ARB = 19, B_PER_DAT = 20, B_TS_WRAP = 22, B_HPM = 31;

  frame_t fa;
  logic ok;
  logic [31:0] v;
  int fr0;
  real ref_off;

  function automatic bit irq_level(input int n, input int line);
    case (n)
      0: return line == 0 ? irq0_0 : irq1_0;
      1: return line == 0 ? irq0_1 : irq1_1;
      default: return line == 0 ? irq0_2 : irq1_2;
    endcase
  endfunction

  task automatic clear_all(input int n);
    n_apb_write(n, R_INJ, 32'd0);
    n_apb_write(n, R_EN, 32'd0);
    n_apb_write(n, R_LINE, 32'd0);
    n_apb_write(n, R_GEN, 32'd0);
    n_apb_write(n, R_IRQ, 32'hFFFFFFFF);
    #1000;
  endtask

  // The raw, status flags of one bit and the two lines of a node
  task automatic expect_irq(input int n, input string tag, input int bit_i, input bit raw, input bit sts,
                            input bit l0, input bit l1);
    logic [31:0] r_raw, r_sts;
    #1000;
    rd(n, R_IRQ, r_raw);
    rd(n, R_STSI, r_sts);
    chk(r_raw[bit_i] === raw, $sformatf("%s: N%0d raw[%0d] = %b, expected %b", tag, n, bit_i, r_raw[bit_i], raw));
    chk(r_sts[bit_i] === sts, $sformatf("%s: N%0d sts[%0d] = %b, expected %b", tag, n, bit_i, r_sts[bit_i], sts));
    chk(irq_level(n, 0) === l0, $sformatf("%s: N%0d o_irq_0 = %b, expected %b", tag, n, irq_level(n, 0), l0));
    chk(irq_level(n, 1) === l1, $sformatf("%s: N%0d o_irq_1 = %b, expected %b", tag, n, irq_level(n, 1), l1));
  endtask

  task automatic send_one(input frame_t fr, input logic [15:0] m);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #60000;
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS | 32'hC0, 2, 8'd0);   // fdoe and brse
      n_configure(1, OPTS | 32'hC0, 2, 8'd0);   // fdoe and brse
      n_configure(2, OPTS | 32'hC0, 2, 8'd0);   // fdoe and brse
    join
    #40000;
    clear_all(0); clear_all(1); clear_all(2);

    // ---- injection, enable, line select, line enables (N2 is idle)
    case_begin("SYS-C-16", "enable, line select, injection, W1C");
    expect_irq(2, "reset state", B_TX_CAN, 1'b0, 1'b0, 1'b0, 1'b0);
    n_apb_write(2, R_INJ, 32'd1 << B_TX_CAN);
    expect_irq(2, "injected, not enabled", B_TX_CAN, 1'b1, 1'b0, 1'b0, 1'b0);
    n_apb_write(2, R_GEN, 32'd3);                                  // both lines on; the flag is still masked
    expect_irq(2, "injected, lines on, not enabled", B_TX_CAN, 1'b1, 1'b0, 1'b0, 1'b0);
    n_apb_write(2, R_EN, 32'd1 << B_TX_CAN);
    expect_irq(2, "enabled, line 0", B_TX_CAN, 1'b1, 1'b1, 1'b1, 1'b0);
    n_apb_write(2, R_LINE, 32'd1 << B_TX_CAN);
    expect_irq(2, "enabled, line 1", B_TX_CAN, 1'b1, 1'b1, 1'b0, 1'b1);
    n_apb_write(2, R_GEN, 32'd1);                                  // line 1 off
    expect_irq(2, "line 1 switched off", B_TX_CAN, 1'b1, 1'b1, 1'b0, 1'b0);
    n_apb_write(2, R_GEN, 32'd2);
    expect_irq(2, "line 1 on again", B_TX_CAN, 1'b1, 1'b1, 1'b0, 1'b1);
    // W1C while the injection bit is still set: one injection gives one event
    n_apb_write(2, R_IRQ, 32'd1 << B_TX_CAN);
    expect_irq(2, "cleared, injection bit still 1", B_TX_CAN, 1'b0, 1'b0, 1'b0, 1'b0);
    n_apb_write(2, R_INJ, 32'd0);
    expect_irq(2, "injection bit 0", B_TX_CAN, 1'b0, 1'b0, 1'b0, 1'b0);
    n_apb_write(2, R_INJ, 32'd1 << B_TX_CAN);                       // a new rising edge is a new event
    expect_irq(2, "second injection", B_TX_CAN, 1'b1, 1'b1, 1'b0, 1'b1);
    n_apb_write(2, R_IRQ, 32'd1 << B_TX_CAN);
    n_apb_write(2, R_INJ, 32'd0);
    // two flags on line 0: clearing one leaves the other
    n_apb_write(2, R_LINE, 32'd0);
    n_apb_write(2, R_GEN, 32'd1);
    n_apb_write(2, R_EN, (32'd1 << B_TX_CAN) | (32'd1 << B_TS_WRAP));
    n_apb_write(2, R_INJ, (32'd1 << B_TX_CAN) | (32'd1 << B_TS_WRAP));
    expect_irq(2, "two flags, bit 10", B_TX_CAN, 1'b1, 1'b1, 1'b1, 1'b0);
    expect_irq(2, "two flags, bit 22", B_TS_WRAP, 1'b1, 1'b1, 1'b1, 1'b0);
    n_apb_write(2, R_IRQ, 32'd1 << B_TX_CAN);
    expect_irq(2, "bit 10 cleared", B_TX_CAN, 1'b0, 1'b0, 1'b1, 1'b0);
    expect_irq(2, "bit 22 stays", B_TS_WRAP, 1'b1, 1'b1, 1'b1, 1'b0);
    n_apb_write(2, R_IRQ, 32'd1 << B_TS_WRAP);
    expect_irq(2, "both cleared", B_TS_WRAP, 1'b0, 1'b0, 1'b0, 1'b0);
    n_apb_write(2, R_INJ, 32'd0);
    // a flag set while masked is kept and shows when it is enabled
    n_apb_write(2, R_EN, 32'd0);
    n_apb_write(2, R_INJ, 32'd1 << B_HPM);
    n_apb_write(2, R_INJ, 32'd0);
    expect_irq(2, "set while masked", B_HPM, 1'b1, 1'b0, 1'b0, 1'b0);
    n_apb_write(2, R_EN, 32'd1 << B_HPM);
    expect_irq(2, "enabled afterwards", B_HPM, 1'b1, 1'b1, 1'b1, 1'b0);
    n_apb_write(2, R_IRQ, 32'd1 << B_HPM);
    expect_irq(2, "cleared", B_HPM, 1'b0, 1'b0, 1'b0, 1'b0);
    clear_all(2);
    case_end();

    // ---- real causes: tx_done of N0 on line 1, rx0_new of N1 on line 0, N2 masked
    case_begin("SYS-C-16", "real causes tx_done and rx0_new");
    n_apb_write(0, R_EN, 32'd1 << B_TX_DONE);
    n_apb_write(0, R_LINE, 32'd1 << B_TX_DONE);
    n_apb_write(0, R_GEN, 32'd3);
    n_apb_write(0, R_TXB_IE, 32'd1);                               // tx_done needs the Tx buffer enable
    n_apb_write(1, R_EN, 32'd1 << B_RX0_NEW);
    n_apb_write(1, R_GEN, 32'd3);
    fa = pat(11'h410, 4'd3);
    send_one(fa, 16'h3000);
    expect_irq(0, "tx_done", B_TX_DONE, 1'b1, 1'b1, 1'b0, 1'b1);
    expect_irq(1, "rx0_new", B_RX0_NEW, 1'b1, 1'b1, 1'b1, 1'b0);
    expect_irq(2, "rx0_new masked", B_RX0_NEW, 1'b1, 1'b0, 1'b0, 1'b0);
    n_apb_write(0, R_IRQ, 32'd1 << B_TX_DONE);
    n_apb_write(1, R_IRQ, 32'd1 << B_RX0_NEW);
    expect_irq(0, "tx_done cleared", B_TX_DONE, 1'b0, 1'b0, 1'b0, 1'b0);
    expect_irq(1, "rx0_new cleared", B_RX0_NEW, 1'b0, 1'b0, 1'b0, 1'b0);
    // a second frame sets them again
    fa = pat(11'h411, 4'd3);
    send_one(fa, 16'h3001);
    expect_irq(0, "tx_done again", B_TX_DONE, 1'b1, 1'b1, 1'b0, 1'b1);
    expect_irq(1, "rx0_new again", B_RX0_NEW, 1'b1, 1'b1, 1'b1, 1'b0);
    clear_all(0); clear_all(1); clear_all(2);
    case_end();

    // ---- real causes: a bit error in the arbitration phase and one in the data phase (N0 transmits)
    case_begin("SYS-C-16", "real causes per_arb and per_dat");
    n_apb_write(0, R_EN, (32'd1 << B_PER_ARB) | (32'd1 << B_PER_DAT));
    n_apb_write(0, R_LINE, 32'd1 << B_PER_DAT);
    n_apb_write(0, R_GEN, 32'd3);
    // a Classic frame has no data phase: an error anywhere in it is a per_arb event (nominal bit rate)
    fa = pat(11'h000, 4'd3);
    inj_off = 3 * 2000.0 + 1000.0; inj_kind = 3; inj_left = 1; inj_done = 0;      // a dominant bit of the identifier
    send_one(fa, 16'h3010);
    inj_kind = 0;
    chk(inj_done == 1, "per_arb: the error was not injected");
    expect_irq(0, "per_arb set", B_PER_ARB, 1'b1, 1'b1, 1'b1, 1'b0);
    expect_irq(0, "per_dat not set by an arbitration error", B_PER_DAT, 1'b0, 1'b0, 1'b1, 1'b0);
    n_apb_write(0, R_IRQ, 32'd1 << B_PER_ARB);
    expect_irq(0, "per_arb cleared", B_PER_ARB, 1'b0, 1'b0, 1'b0, 1'b0);
    // an FD frame with BRS: after a reference frame the bus is forced for 1.5 us 5 us before the ACK slot, in
    // the CRC field, which is sent with the fast bit rate. N0 is in single shot (dar) so that exactly one error event
    // is counted: a repeat would be a second frame on the bus. (The comment until 2026-12-03 said that the repeat is
    // not accepted by the receivers (TBD-043); DEC-131 fixed that, and tb_sys_fdrep checks the accepted repeat.)
    fa = mk_fd(11'h413, 4'd8, 1'b1);
    fa.data = {64{8'h55}};
    reopen(0, OPTS | 32'hC0, OPTS | 32'hC0 | 32'h400);                 // dar
    n_apb_write(0, R_EN, (32'd1 << B_PER_ARB) | (32'd1 << B_PER_DAT));
    n_apb_write(0, R_LINE, 32'd1 << B_PER_DAT);
    n_apb_write(0, R_GEN, 32'd3);
    fr0 = frames_on_bus();
    send_one(fa, 16'h3012);
    ref_off = bus.edge_t[fr0][bus.edge_n[fr0] - 2] - bus.frame_start[fr0];        // fall of the ACK slot
    n_apb_write(0, R_IRQ, 32'hFFFFFFFF);
    inj_off = ref_off - 5500.0; inj_len = 1500.0; inj_kind = 3; inj_left = 1; inj_done = 0;
    send_one(fa, 16'h3011);
    inj_kind = 0; inj_len = 400.0;
    chk(inj_done == 1, "per_dat: the error was not injected");
    expect_irq(0, "per_dat set", B_PER_DAT, 1'b1, 1'b1, 1'b0, 1'b1);
    expect_irq(0, "per_arb not set by a data phase error", B_PER_ARB, 1'b0, 1'b0, 1'b0, 1'b1);
    n_apb_write(0, R_IRQ, 32'd1 << B_PER_DAT);
    expect_irq(0, "per_dat cleared", B_PER_DAT, 1'b0, 1'b0, 1'b0, 1'b0);
    clear_all(0); clear_all(1); clear_all(2);
    reopen(0, OPTS | 32'hC0 | 32'h400, OPTS | 32'hC0);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

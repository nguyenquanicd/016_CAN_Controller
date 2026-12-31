`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Testcase  : tb_sys_srst (SYS-C-20, TEST-097)
// Purpose   : flags that the software reset of the message handling side clears (REQ-RESET-003, section 10.10).
// Checks    : C1 cfd_txb_done of N0 is 0 after the reset (it was set by a sent frame)
//             C2 cfd_irq_raw.tx_done (bit 9) of N0 and cfd_irq_raw.rx0_new (bit 0) of N1 are 0 (both set before)
//             C3 the Tx event FIFO of N0 and Rx FIFO 0 of N1 are empty (fill 0)
//             C4 cfd_txb_req is 0 after a reset with two pending requests, and the second frame is never sent
//             C5 every raw flag of cfd_irq_raw, set by injection: the 19 flags of REQ-RESET-003 are 0, the others stay
// Not checked: the new-data flags of the dedicated Rx buffers, the cancel flags, the DMA logic, the timestamp capture
//             registers and the timeout counter (REQ-RESET-003 lists them; no check here).
//             The reset during a frame is in tb_sys_prot.
// History   : the request, done and raw flags were not cleared before DEC-141 (TBD-056); the test passes since then.
// Replay    : python verification/env/run_system.py tb_sys_srst
module tb_sys_srst;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_SRST = 16'h7C, R_TXB_REQ = 16'hA0, R_TXB_IE = 16'hB0, R_RXF0_STS = 16'h80, R_TXE_STS = 16'hC4;
  frame_t f, g;
  logic ok, got;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;

  task automatic soft_reset(input int n);
    logic [31:0] r;
    n_apb_write(n, R_SRST, 32'h1);
    for (int k = 0; k < 400; k++) begin
      n_apb_read(n, R_SRST, r);
      if (!r[1] && !r[0]) break;
      #1000;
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

    case_begin("SYS-C-20", "flags after the software reset");
    n_apb_write(0, R_TXB_IE, 32'h1);                    // tx_done of buffer 0
    f = pat(11'h330, 4'd3);
    send_frame(0, 0, f, 16'hC000);                       // tx_done raw (bit 9), txb_done 1, an event, rx0_new at N1
    #30000;
    rd(0, R_IRQ, v);
    chk(v[9] === 1'b1, "tx_done raw flag not set before the reset (set-up)");
    rd(1, R_IRQ, v);
    chk(v[0] === 1'b1, "rx0_new raw flag not set before the reset (set-up)");
    soft_reset(0);
    soft_reset(1);
    rd(0, R_TXB_DONE, v);
    chk(v === 32'd0, $sformatf("cfd_txb_done %h after the reset of N0, expected the done flags cleared", v));
    rd(0, R_IRQ, v);
    chk(v[9] === 1'b0, $sformatf("cfd_irq_raw %h after the reset of N0: tx_done not cleared", v));
    rd(0, R_TXE_STS, v);
    chk(v[5:0] === 6'd0, $sformatf("cfd_txe_sts %h after the reset: the event FIFO is not empty", v));
    rd(1, R_RXF0_STS, v);
    chk(v[18:12] === 7'd0, $sformatf("cfd_rxf0_sts %h after the reset of N1: the FIFO is not empty", v));
    rd(1, R_IRQ, v);
    chk(v[0] === 1'b0, $sformatf("cfd_irq_raw %h after the reset of N1: rx0_new not cleared", v));
    case_end();

    case_begin("SYS-C-20", "all raw flags after the software reset (BUG-633)");
    n_apb_write(1, 16'h38, 32'hFFFF_FFFF); #2000; n_apb_write(1, 16'h38, 32'h0); #2000;
    rd(1, R_IRQ, v); chk(v === (`IRQ_INJ_N ? 32'hFFFF_FFFF : 32'h0), $sformatf("cfd_irq_raw %h after the injection of all flags (no effect when PARA_CANFD_IRQ_INJ_EN = 0)", v));
    soft_reset(1); #2000;
    rd(1, R_IRQ, v); chk(v === (`IRQ_INJ_N ? 32'h7F5F_0000 : 32'h0), $sformatf("cfd_irq_raw %h after the reset, expected 7F5F0000, or 0 without injection", v));
    n_apb_write(1, R_IRQ, 32'hFFFF_FFFF);
    case_end();

    case_begin("SYS-C-20", "request flags after the software reset");
    f = pat(11'h340, 4'd8);
    g = pat(11'h341, 4'd2);
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'hC100);
    n_put_tx(0, 1, g.id29, g.xtd, g.rtr, g.fdf, g.brs, g.dlc, g.data, 16'hC101);
    n_tx_request(0, 32'd3);                              // two requests: the first is sent, the second waits behind it
    #40000;
    soft_reset(0);
    n_apb_read(0, R_TXB_REQ, v);
    chk(v[1:0] === 2'b00, $sformatf("cfd_txb_req %h after the reset, expected the requests cleared", v));
    #400000;
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(got, "N1 received nothing");
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(!got, "N1 received the second request, which the reset should have removed");
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-29 of section 15.5 (INIT asserted in the middle of a transmission, TBD-072).
// N0 starts a Classic frame (identifier 0, 8 data bytes of 0: mostly dominant bits); about 40 us after its SOF software sets INIT. The node shall release the bus at once
// (the pin of N0 recessive within 30 us); the bus shall return to idle without help and the other nodes shall go on communicating:
// N1 sends a frame that N2 receives. Before the fix the output flop of the frame engine updated only at a bit transmit point, which stops
// in INIT, so the pin of N0 stayed dominant and the bus was stuck.
module tb_sys_initx;
`include "sys_env.svh"
  frame_t f1;
  initial begin
    #2000;
    case_begin("SYS-C-29", "INIT in the middle of a transmission");
    fork
      n_configure(0, 32'd0, 2, 8'd0);
      n_configure(1, 32'd0, 2, 8'd0);
      n_configure(2, 32'd0, 2, 8'd0);
    join
    #40000;
    n0.put_tx(0, {11'h000, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd8, 512'h0, 16'h0001);
    n0.tx_request(32'h1);
    @(negedge tx0);                                  // SOF of N0
    #41000;                                          // inside the frame (identifier 0 and zero data: dominant bits, so a pin that does not follow is seen)
    chk(tx0 !== 1'bx, "N0 transmits");
    // the frame of N0 is cut on purpose: the bus monitor excuses the violations of that frame only; the error frame of
    // N1 and N2 that follows is checked (DEC-176)
    bus.mon.abort(1'b1, "SYS-C-29: INIT of N0 in the middle of its frame");
    n_apb_write(0, 16'h10, 32'h1);                   // cfd_ctrl.init = 1
    #30000;
    bus.mon.abort(1'b0, "SYS-C-29");
    chk(tx0 === 1'b1, $sformatf("N0 pin %b 30 us after INIT, expected recessive", tx0));
    #200000;
    chk(bus_level === 1'b1, $sformatf("bus level %b 230 us after INIT, expected recessive (idle)", bus_level));
    f1 = mk_std(11'h200, 4'd2, 1'b0);
    send_frame(1, 0, f1, 16'h0002);
    #20000;
    expect_rx(2, "N2", f1);
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #6000000; $display("TB FAIL watchdog"); $finish; end
endmodule

`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
module tb_sys_smoke;
`include "sys_env.svh"
  initial begin
    frame_t f;
    #2000;
    case_begin("SMOKE", "bring-up and one Classic frame");
    fork
      n_configure(0, 32'd0, 2, 8'd0);
      n_configure(1, 32'd0, 2, 8'd0);
      n_configure(2, 32'd0, 2, 8'd0);
    join
    #40000;
    f = mk_std(11'h123, 4'd4, 1'b0);
    send_frame(0, 0, f, 16'h0001);
    #20000;
    expect_rx(1, "N1", f);
    expect_rx(2, "N2", f);
    chk(frames_on_bus() == 1, $sformatf("frames on bus %0d", frames_on_bus()));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #4000000; $display("TB FAIL watchdog"); $finish; end
endmodule

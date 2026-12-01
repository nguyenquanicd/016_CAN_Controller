`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-36 of section 15.5 (clock monitor, SM-05 in one direction, REQ-SAFE-004, TBD-060).
// Build with -DSAF_MASK_N=2064 (bit 4 clock monitor, bit 11 injection). The BUS clock is 100 MHz and the CAN clock 40 MHz, so a window of
// win_len = 1000 BUS clocks (10 us) holds 400 CAN clocks: exp_cnt = 400, tol = 8. N0 has clk_chk_en set and the reaction of clk_err on report
// only. Checks: no flag in a clean run with traffic; with the CAN clock stopped (forced low) the flag clk_err (bit 4 of cfd_saf_sts) is set
// within two windows; after the clock runs again and the flag is cleared it stays clear; the flag does not rise while the check is off.
module tb_sys_clkm;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_CLK = 16'h304, R_SAF_CLK2 = 16'h308, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318;
  logic [31:0] v;
  frame_t f;
  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-36", "clock monitor");
    // the check is off: a stopped CAN clock is not reported
    force n0.clk_can = 1'b0;
    #50000;
    release n0.clk_can;
    #20000;
    rd(0, R_SAF_STS, v);
    chk(v[4] === 1'b0, $sformatf("clk_err %b with the check off, expected 0", v[4]));
    set_ctrl(0, OPTS | 32'h3);
    n_apb_write(0, R_SAF_RCT, 32'd0);
    n_apb_write(0, R_SAF_CLK, 32'd1000);
    n_apb_write(0, R_SAF_CLK2, (32'd8 << 16) | 32'd400);
    n_apb_write(0, R_SAF_CTRL, 32'h4);                       // clk_chk_en (bit 2)
    set_ctrl(0, OPTS | 32'h1);
    set_ctrl(0, OPTS);
    #100000;
    f = mk_std(11'h123, 4'd4, 1'b0);
    send_frame(0, 0, f, 16'h0001);
    #100000;
    rd(0, R_SAF_STS, v);
    chk(v[4] === 1'b0, $sformatf("clk_err %b in a clean run, expected 0", v[4]));
    force n0.clk_can = 1'b0;                                  // the CAN clock stops
    #40000;
    rd(0, R_SAF_STS, v);
    chk(v[4] === 1'b1, $sformatf("clk_err %b after the CAN clock stopped for 40 us, expected 1", v[4]));
    release n0.clk_can;
    #30000;
    n_apb_write(0, R_SAF_STS, 32'h10);
    #60000;
    rd(0, R_SAF_STS, v);
    chk(v[4] === 1'b0, $sformatf("clk_err %b after the clock runs again and the clear, expected 0", v[4]));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #3000000; $display("TB FAIL watchdog"); $finish; end
endmodule

`timescale 1ns/1ps
// Testcase  : tb_b2_top (implementation review 2026-12-21, batch B2, bug-fix reproduction)
// Purpose   : run-time enable of the Message RAM access watchdog in the integrated top (no register write).
//   CASE 212  BUG-212 (PB-38)  PARA_CANFD_SAF_WDT_EN = 1, PARA_CANFD_SAF_AUTO_MASK = 2 (WDT): the watchdog of m_canfd_mram
//                              is active from the reset release (REQ-SAFE-011, HDS 18.3.3)
//   CASE 218  BUG-218 (sweep)  PARA_CANFD_SAF_LEVEL = 1 (preset RAM, WDT, REG, LOCK, INJ), AUTO_MASK = 2: the watchdog
//                              of m_canfd_mram is built by the level preset and active from the reset release
//                              (HDS section 8 LPARA_CANFD_SAF_xx, REQ-SAFE-004, REQ-SAFE-011)
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py b2_top_<case>
module tb_b2_top;
  parameter integer CASE = 212;
  parameter integer WDT_EN = 1;
  parameter integer LEVEL = 0;
  logic clk_can = 0, clk_bus = 0, rst_n = 0;
  always #12.5 clk_can = ~clk_can;
  always #5 clk_bus = ~clk_bus;
  int errors = 0;

  m_canfd_top #(
    .PARA_CANFD_SAF_WDT_EN (32'(WDT_EN)),
    .PARA_CANFD_SAF_LEVEL (32'(LEVEL)),
    .PARA_CANFD_SAF_AUTO_MASK (32'd2)
  ) dut (
    .i_clk_can(clk_can), .i_clk_bus(clk_bus), .i_rst_n_can(rst_n), .i_rst_n_bus(rst_n),
    .i_apb_psel(1'b0), .i_apb_penable(1'b0), .i_apb_pwrite(1'b0), .i_apb_paddr(16'd0), .i_apb_pwdata(32'd0),
    .i_apb_pstrb(4'd0), .i_apb_pprot(3'd0), .i_mram_ack(1'b0), .i_mram_rdata(32'd0), .i_mram_err_cor(1'b0),
    .i_mram_err_unc(1'b0));

  initial begin
    repeat (5) @(posedge clk_bus); rst_n = 1;
    repeat (60) @(posedge clk_bus); #1;
    $display("INFO CASE %0d: u_mram.w_wdt_active = %b", CASE, dut.u_mram.w_wdt_active);
    if (dut.u_mram.w_wdt_active !== 1'b1) begin
      errors++;
      $display("CHECK FAIL CASE%0d watchdog run-time enable is 1 from the reset release (AUTO_MASK bit 1)", CASE);
    end else $display("CHECK ok   CASE%0d watchdog run-time enable is 1 from the reset release", CASE);
    $display("%s: CASE %0d, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, errors);
    $finish;
  end
endmodule

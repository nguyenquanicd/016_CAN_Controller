`timescale 1ns/1ps
// m_canfd_rxh (DEC-113): the hardware load pair of the Rx buffer new-data registers. The set mask is forced on the
// internal register (the store path of a frame is not exercised here): hw_we is high when a bit is set, hw_wdata is
// the current CSR value OR the new bits, and without a set bit hw_we is low.
module tb_rxh_nd_pair;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;
  logic [31:0] cur0 = 32'h0000_0001, cur1 = 32'h8000_0000;
  logic we0, we1;
  logic [31:0] wd0, wd1;

  m_canfd_rxh dut (.i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1),
    .i_cfd_rxb_nd0_newd(cur0), .i_cfd_rxb_nd1_newd(cur1),
    .o_rxb_nd0_hw_we(we0), .o_rxb_nd0_hw_wdata(wd0), .o_rxb_nd1_hw_we(we1), .o_rxb_nd1_hw_wdata(wd1));

  task automatic check(input string what, input logic e0, input logic [31:0] d0, input logic e1, input logic [31:0] d1);
    #1;
    if (we0 !== e0 || wd0 !== d0 || we1 !== e1 || wd1 !== d1) begin
      errors++;
      $display("FAIL %s: nd0 we=%b wdata=%h (expected %b %h), nd1 we=%b wdata=%h (expected %b %h)",
               what, we0, wd0, e0, d0, we1, wd1, e1, d1);
    end
  endtask

  initial begin
    repeat (3) @(posedge clk);
    rst_n = 1;
    @(negedge clk);
    check("no set bit", 1'b0, 32'h0000_0001, 1'b0, 32'h8000_0000);
    dut.reg_rxb_nd0_set = 32'h0000_0010;
    check("set in nd0", 1'b1, 32'h0000_0011, 1'b0, 32'h8000_0000);
    dut.reg_rxb_nd0_set = 32'd0;
    dut.reg_rxb_nd1_set = 32'h0000_0004;
    check("set in nd1", 1'b0, 32'h0000_0001, 1'b1, 32'h8000_0004);
    dut.reg_rxb_nd0_set = 32'h4000_0000;
    check("set in both", 1'b1, 32'h4000_0001, 1'b1, 32'h8000_0004);
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

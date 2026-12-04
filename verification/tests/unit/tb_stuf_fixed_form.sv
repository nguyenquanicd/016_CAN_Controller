`timescale 1ns/1ps
// Probe for review findings 2/3: a violated fixed stuff bit is reported on o_rx_fixed_err only,
// a sixth equal dynamic bit on o_rx_stuff_err only.
module tb_stuf_fixed_form;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic clear = 0, dyn_en = 0, iso_fd = 1, rx_fixed = 0, rx_sample = 0, rx_wire = 1;
  logic tx_pt = 0, tx_bit = 0, tx_adv, tx_dyn, tx_fix, rx_bit, rx_valid, rx_dyn, rx_stuff_err, rx_fixed_err, sbc_err;
  logic [3:0] tx_code;
  m_canfd_stuf dut (.i_clk_can(clk), .i_rst_n_can(rst_n), .i_stuf_clear(clear), .i_tx_seed_sof(1'b0), .i_dyn_stuf_en(dyn_en),
    .i_iso_fd(iso_fd), .i_tx_fixed_slot(1'b0), .i_rx_fixed_slot(rx_fixed), .i_tx_point(tx_pt),
    .i_tx_logical_bit(tx_bit), .o_tx_bit(), .o_tx_logical_adv(tx_adv), .o_tx_dyn_stuff(tx_dyn),
    .o_tx_fixed_stuff(tx_fix), .o_tx_sbc_code(tx_code), .i_rx_sample(rx_sample), .i_rx_wire_bit(rx_wire),
    .o_rx_bit(rx_bit), .o_rx_bit_valid(rx_valid), .o_rx_dyn_stuff(rx_dyn), .o_rx_stuff_err(rx_stuff_err),
    .o_rx_fixed_err(rx_fixed_err), .i_rx_sbc_valid(1'b0), .i_rx_sbc_code(4'd0), .o_rx_sbc_err(sbc_err));
  int errors = 0;
  task automatic bitin(input logic b, input logic fixed, output logic se, output logic fe);
    rx_wire = b; rx_fixed = fixed; rx_sample = 1; #1; se = rx_stuff_err; fe = rx_fixed_err;
    @(posedge clk); #1; rx_sample = 0;
  endtask
  task automatic check(input string n, input logic ok);
    if (!ok) begin errors++; $display("FAIL %s", n); end else $display("PASS %s", n);
  endtask
  logic se, fe;
  initial begin
    repeat (3) @(posedge clk); rst_n = 1; @(posedge clk); #1;
    dyn_en = 1;
    for (int i = 0; i < 5; i++) bitin(1'b1, 1'b0, se, fe);   // five recessive bits
    bitin(1'b1, 1'b0, se, fe);                               // sixth equal bit
    check("sixth equal dynamic bit: stuff error, no fixed error", se && !fe);
    clear = 1; @(posedge clk); #1; clear = 0; dyn_en = 0;
    bitin(1'b1, 1'b0, se, fe);
    bitin(1'b1, 1'b1, se, fe);                               // fixed stuff bit equal to its predecessor
    check("fixed stuff bit equal to predecessor: fixed error, no stuff error", fe && !se);
    clear = 1; @(posedge clk); #1; clear = 0;
    bitin(1'b1, 1'b0, se, fe);
    bitin(1'b0, 1'b1, se, fe);                               // correct fixed stuff bit
    check("correct fixed stuff bit: no error", !fe && !se);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

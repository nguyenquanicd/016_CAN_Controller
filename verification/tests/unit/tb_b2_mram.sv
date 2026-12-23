`timescale 1ns/1ps
// Testcase  : tb_b2_mram (implementation review 2026-12-21, batch B2, bug-fix reproduction)
// Purpose   : CASE 210, BUG-210 (PB-31): a client request whose address is above 2^AW is rejected once. The Rx client
//             holds its request until it sees its acknowledge (REQ-IF-002 client rule, as m_canfd_rxh does); the
//             arbiter must give exactly one acknowledge with err and one ram_flt event per request (REQ-MSG-022,
//             HDS 10.5), and no external RAM request.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py b2_mram_210
module tb_b2_mram;
  parameter integer CASE = 210;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, n_ack = 0, n_err = 0, n_flt = 0, n_ext = 0;
  logic rx_req = 0, rx_ack, rx_err, flt, mram_req;

  m_canfd_mram #(.PARA_CANFD_MRAM_AW(32'd10)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n),
    .i_rx_req(rx_req), .i_rx_we(1'b0), .i_rx_addr(32'h0000_0400), .i_rx_wdata(32'd0),
    .o_rx_ack(rx_ack), .o_rx_rdata(), .o_rx_err(rx_err), .o_rx_err_cor(), .o_rx_err_unc(),
    .i_tx_req(1'b0), .i_tx_we(1'b0), .i_tx_addr(32'd0), .i_tx_wdata(32'd0),
    .o_tx_ack(), .o_tx_rdata(), .o_tx_err(), .o_tx_err_cor(), .o_tx_err_unc(),
    .i_tt_req(1'b0), .i_tt_we(1'b0), .i_tt_addr(32'd0), .i_tt_wdata(32'd0),
    .o_tt_ack(), .o_tt_rdata(), .o_tt_err(), .o_tt_err_cor(), .o_tt_err_unc(),
    .o_mram_req(mram_req), .o_mram_we(), .o_mram_addr(), .o_mram_wdata(), .o_mram_be(),
    .i_mram_ack(1'b0), .i_mram_rdata(32'd0), .i_mram_err_cor(1'b0), .i_mram_err_unc(1'b0),
    .i_wdt_en(1'b0), .i_wdt_limit(16'd0),
    .o_ram_flt_event(flt), .o_ram_wdt_event(), .o_ecc_cor_event(), .o_ecc_unc_event(), .o_tx_fetch_timeout(),
    .o_e2e_event_bus(), .o_fault_addr());

  // Client: request held until the acknowledge is seen (the request falls in the clock after the acknowledge).
  always @(posedge clk) if (rx_req && rx_ack) rx_req <= 1'b0;
  always @(posedge clk) begin
    if (rx_ack) n_ack++;
    if (rx_ack && rx_err) n_err++;
    if (flt) n_flt++;
    if (mram_req) n_ext++;
  end

  initial begin
    repeat (3) @(posedge clk); rst_n = 1;
    repeat (2) @(posedge clk);
    @(negedge clk); rx_req = 1'b1;
    repeat (20) @(posedge clk); #1;
    $display("INFO acknowledges %0d (with err %0d), ram_flt events %0d, external requests %0d", n_ack, n_err, n_flt, n_ext);
    if (n_ack != 1 || n_err != 1) begin errors++; $display("CHECK FAIL CASE210 one acknowledge with err per request"); end
    else $display("CHECK ok   CASE210 one acknowledge with err per request");
    if (n_flt != 1) begin errors++; $display("CHECK FAIL CASE210 one ram_flt event per rejected request"); end
    else $display("CHECK ok   CASE210 one ram_flt event per rejected request");
    if (n_ext != 0) begin errors++; $display("CHECK FAIL CASE210 rejected address never reaches the RAM port"); end
    else $display("CHECK ok   CASE210 rejected address never reaches the RAM port");
    $display("%s: CASE %0d, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, errors);
    $finish;
  end
endmodule

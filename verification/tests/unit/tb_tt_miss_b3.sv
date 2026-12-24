`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_tt_miss_b3 (implementation review 2026-12-21, BUG-304 / PB-45)
// Purpose   : a miss bit that was set through the CDC (CDC-015) and cleared by software (W1C) stays clear when a later
//             local TXH miss of another buffer is committed: the CDC data register of m_canfd_sync_hsk keeps its last
//             value after valid drops (m_canfd_sync_hsk.sv reg_data_dst), which the TB reproduces by holding the masks.
// Oracle    : REQ-TT-009/010, CDC-015: a miss bit is set only for a reported miss; a W1C clear stays until a new miss.
// Checks    : C1 the CDC miss sets ttb bit 3, ttr0 bit 5, ttr1 bit 7; C2 after W1C clear and a local ttb miss of
//             buffer 9 only bit 9 is set; C3 ttr0/ttr1 stay 0.
//             TEST-076 (BUG-608): C4 a W1C access of a bit in the clock of a new CDC miss of the same bit: the bit is set
//             after the access; C5 the same with other bits and a local miss: the cleared bit stays 0, no miss is lost.
// Replay    : python verification/env/run_regression.py tt_miss_b3
// ---------------------------------------------------------------------------------------------------------------
module tb_tt_miss_b3;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;

  logic psel = 0, penable = 0, valid = 0, ready;
  logic [31:0] ttb_set = '0, ttb_local = '0;
  logic [63:0] ttr_set = '0;
  logic [31:0] csr_ttb = '0, csr_ttr0 = '0, csr_ttr1 = '0;
  logic [31:0] wd_ttb, wd_ttr0, wd_ttr1;
  logic we_ttb, we_ttr0, we_ttr1;

  m_canfd_tt_miss dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_apb_psel(psel), .i_apb_penable(penable),
    .i_miss_valid_bus(valid), .i_ttb_miss_set_bus(ttb_set), .i_ttb_miss_local_set_bus(ttb_local),
    .i_ttr_miss_set_bus(ttr_set), .o_miss_ready_bus(ready),
    .i_cfd_ttb_miss_csr(csr_ttb), .i_cfd_ttr_miss0_csr(csr_ttr0), .i_cfd_ttr_miss1_csr(csr_ttr1),
    .o_cfd_ttb_miss_wdata(wd_ttb), .o_cfd_ttb_miss_we(we_ttb),
    .o_cfd_ttr_miss0_wdata(wd_ttr0), .o_cfd_ttr_miss0_we(we_ttr0),
    .o_cfd_ttr_miss1_wdata(wd_ttr1), .o_cfd_ttr_miss1_we(we_ttr1));

  // CSR model: hardware load; a software W1C in the access phase has priority over it, as in the generated CSR block
  logic [31:0] w1c = '0;
  always @(posedge clk) begin
    if (psel && penable && (w1c != 32'd0)) csr_ttb <= csr_ttb & ~w1c;
    else if (we_ttb) csr_ttb <= wd_ttb;
    if (we_ttr0) csr_ttr0 <= wd_ttr0;
    if (we_ttr1) csr_ttr1 <= wd_ttr1;
  end

  task automatic chk(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end else $display("ok   %s", what);
  endtask

  // one APB access that clears mask clr; in its access phase a CDC miss cdc is offered and a local miss loc pulses
  task automatic race(input logic [31:0] clr, input logic [31:0] cdc, input logic [31:0] loc);
    int guard;
    @(negedge clk) begin psel = 1; penable = 0; end
    @(negedge clk) begin penable = 1; w1c = clr; ttb_set = cdc; ttr_set = '0; valid = 1; ttb_local = loc; end
    @(posedge clk);
    @(negedge clk) begin psel = 0; penable = 0; w1c = '0; ttb_local = '0; end
    guard = 0;
    while (!ready && guard < 10) begin @(negedge clk); guard++; end
    @(negedge clk) valid = 0;
    repeat (3) @(posedge clk);
  endtask

  initial begin
    repeat (3) @(posedge clk);
    rst_n = 1;
    repeat (2) @(posedge clk);
    // CDC delivers one miss bundle; the destination data register keeps the value after valid falls
    @(negedge clk);
    ttb_set = 32'h0000_0008; ttr_set = {32'h0000_0080, 32'h0000_0020}; valid = 1;
    @(negedge clk) valid = 0;
    repeat (2) @(posedge clk);
    chk(csr_ttb == 32'h8 && csr_ttr0 == 32'h20 && csr_ttr1 == 32'h80,
        $sformatf("C1 CDC miss committed: ttb %h ttr0 %h ttr1 %h", csr_ttb, csr_ttr0, csr_ttr1));
    // software W1C clears all bits (modelled directly on the CSR value)
    @(negedge clk);
    csr_ttb = '0; csr_ttr0 = '0; csr_ttr1 = '0;
    repeat (3) @(posedge clk);
    // a local TXH miss of buffer 9 (one-clock pulse); the CDC masks are still held
    @(negedge clk) ttb_local = 32'h0000_0200;
    @(negedge clk) ttb_local = '0;
    repeat (3) @(posedge clk);
    chk(csr_ttb == 32'h200, $sformatf("C2 after W1C and a local miss of buffer 9: ttb %h, expected 00000200", csr_ttb));
    chk(csr_ttr0 == 32'h0 && csr_ttr1 == 32'h0,
        $sformatf("C3 ttr0 %h ttr1 %h after W1C, expected 0 (no new Rx miss)", csr_ttr0, csr_ttr1));
    // TEST-076: W1C of bit 3 in the same clock as a new CDC miss of bit 3; the CDC holds valid until ready
    @(negedge clk) csr_ttb = 32'h8;
    race(32'h8, 32'h8, 32'h0);
    chk(csr_ttb == 32'h8, $sformatf("C4 W1C and a new miss of bit 3 in one clock: ttb %h, expected 00000008", csr_ttb));
    @(negedge clk) csr_ttb = 32'h8;
    race(32'h8, 32'h20, 32'h200);
    chk(csr_ttb == 32'h220, $sformatf("C5 W1C of bit 3, CDC miss of bit 5, local miss of bit 9: ttb %h, expected 00000220", csr_ttb));
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
endmodule

`timescale 1ns/1ps
// m_canfd_wprot (DEC-112): while i_init_hold_bus is high an APB write to cfd_ctrl cannot clear INIT; the other
// bits of the word and writes to other registers are unchanged, and without the hold INIT can be cleared.
module tb_wprot_init_hold;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;
  logic psel = 0, penable = 0, pwrite = 0, hold = 0, init = 1, cce = 1;
  logic [15:0] paddr = '0;
  logic [31:0] pwdata = '0;
  logic [31:0] o_wdata;
  logic o_write;
  m_canfd_wprot dut (.i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_apb_psel(psel), .i_apb_penable(penable),
    .i_apb_pwrite(pwrite), .i_apb_paddr(paddr), .i_apb_pwdata(pwdata), .i_apb_pstrb(4'hF), .i_apb_pprot(3'd0),
    .i_cfg_word_ctrl_current(32'd1), .i_init(init), .i_cce(cce), .i_init_seen_bus(1'b1), .i_lock_en(1'b0), .i_key_valid(1'b1),
    .i_init_hold_bus(hold), .o_apb_pwdata(o_wdata), .o_apb_pwrite(o_write));

  // The register block takes the write data in the setup phase: the filter is checked in both phases
  task automatic write(input logic [15:0] a, input logic [31:0] d, input logic h, input logic [31:0] exp);
    @(negedge clk);
    paddr = a; pwdata = d; pwrite = 1; psel = 1; penable = 0; hold = h;
    #1;
    if (o_wdata !== exp) begin
      errors++;
      $display("FAIL setup write %h data %h hold %b: out %h expected %h", a, d, h, o_wdata, exp);
    end
    @(negedge clk);
    penable = 1;
    #1;
    if (o_wdata !== exp) begin
      errors++;
      $display("FAIL access write %h data %h hold %b: out %h expected %h", a, d, h, o_wdata, exp);
    end
    @(negedge clk);
    psel = 0; penable = 0; pwrite = 0; hold = 0;
  endtask

  initial begin
    repeat (3) @(posedge clk);
    rst_n = 1;
    // cfd_ctrl is at 0x10; bit 15 is written, bit 0 (INIT) is 0
    write(16'h0010, 32'h0000_8000, 1'b0, 32'h0000_8000);   // no hold: INIT can be cleared
    write(16'h0010, 32'h0000_8000, 1'b1, 32'h0000_8001);   // hold: INIT stays 1, other bits unchanged
    write(16'h0010, 32'h0000_8001, 1'b1, 32'h0000_8001);   // hold with INIT = 1 in the data
    write(16'h0014, 32'h1234_5670, 1'b1, 32'h1234_5670);   // another register is not touched
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

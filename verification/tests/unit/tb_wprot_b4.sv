`timescale 1ns/1ps
// Testcase  : tb_wprot_b4 (impl review 2026-12-21, batch B4, BUG-417 / F-65)
// Purpose   : cfd_ctrl.init_bo_en (bit 19) and cfd_ctrl.init_stp_en (bit 20) decide whether a bus-off and a clock-stop
//             reaction set INIT (DEC-112); they are safety reaction configuration like cfd_saf_rct, which is a protected
//             register. Expected (plan option A of BUG-417): with the configuration window closed (INIT = 0 or CCE = 0) or
//             the safety lock closed, a write to cfd_ctrl keeps bits 20:19 at their current value; in the window
//             (INIT = CCE = 1, no lock) they are writable. The run-time bit 13 (sleep_req) stays writable.
// Checker   : "TB PASS" / "TB FAIL: n errors".
module tb_wprot_b4;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;
  logic psel = 0, penable = 0, pwrite = 0, init = 0, cce = 0, lock_en = 0;
  logic [15:0] paddr = '0;
  logic [31:0] pwdata = '0;
  logic [31:0] o_wdata;
  logic o_write;
  // current cfd_ctrl: init_stp_en = 1, init_bo_en = 1 (reset values), INIT and CCE as driven
  wire [31:0] cur = {11'd0, 1'b1, 1'b1, 17'd0, cce, init};
  m_canfd_wprot dut (.i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_apb_psel(psel), .i_apb_penable(penable),
    .i_apb_pwrite(pwrite), .i_apb_paddr(paddr), .i_apb_pwdata(pwdata), .i_apb_pstrb(4'hF), .i_apb_pprot(3'd0),
    .i_cfg_word_ctrl_current(cur), .i_init(init), .i_cce(cce), .i_init_seen_bus(1'b1), .i_lock_en(lock_en), .i_key_valid(1'b0),
    .i_init_hold_bus(1'b0), .o_apb_pwdata(o_wdata), .o_apb_pwrite(o_write));

  task automatic write_ctrl(input logic [31:0] d, input logic [1:0] exp_2019, input logic exp_b13, input string what);
    @(negedge clk);
    paddr = 16'h0010; pwdata = d; pwrite = 1; psel = 1; penable = 0;
    #1;
    if (o_wdata[20:19] !== exp_2019) begin
      errors++;
      $display("FAIL %s: written bits 20:19 = %b, passed to the CSR %b, expected %b", what, d[20:19], o_wdata[20:19], exp_2019);
    end
    if (o_wdata[13] !== exp_b13) begin
      errors++;
      $display("FAIL %s: run-time bit 13 (sleep_req) passed as %b, expected %b", what, o_wdata[13], exp_b13);
    end
    @(negedge clk);
    penable = 1;
    @(negedge clk);
    psel = 0; penable = 0; pwrite = 0;
  endtask

  initial begin
    repeat (3) @(posedge clk);
    rst_n = 1;
    init = 0; cce = 0;
    write_ctrl(32'h0000_2000, 2'b11, 1'b1, "INIT = 0: clear init_bo_en/init_stp_en");
    init = 1; cce = 0;
    write_ctrl(32'h0000_2001, 2'b11, 1'b1, "INIT = 1, CCE = 0: clear init_bo_en/init_stp_en");
    init = 1; cce = 1;
    write_ctrl(32'h0000_2003, 2'b00, 1'b1, "configuration window open: clear init_bo_en/init_stp_en");
    lock_en = 1;
    write_ctrl(32'h0000_2003, 2'b11, 1'b1, "window open, safety lock closed: clear init_bo_en/init_stp_en");
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

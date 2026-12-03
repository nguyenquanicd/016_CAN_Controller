`timescale 1ns/1ps
// DEC-110: (1) m_canfd_safe loads INIT from an enabled bus-off event and from a stop reaction, and not from a
// disabled bus-off event; (2) m_canfd_cdc gives one o_pnf_done_bus pulse when a filter bundle has crossed, and does
// not take a held request twice.
module tb_init_pnf;
  logic clk_b = 0, clk_c = 0, rst_n = 0;
  always #5 clk_b = ~clk_b;
  always #7 clk_c = ~clk_c;
  int errors = 0;

  // ---- safety leaf
  logic bo_ev = 0, bo_en = 0, init_set;
  logic [13:0] react = '0, sts = '0, fault = '0;
  m_canfd_safe s_dut (
    .i_saf_run_en_bus('0), .i_saf_run_en_can('0), .i_saf_auto_off_bus(1'b0), .i_saf_auto_off_can(1'b0),
    .i_saf_reaction_bus(react), .i_saf_reaction_can('0), .i_saf_inj_field('0), .i_saf_inj_pin(1'b0),
    .i_saf_unlock_key('0), .i_saf_sts_bus(sts), .i_fault_event_bus(fault), .i_fault_event_can('0),
    .i_fault_event_can_bus('0), .i_init_bo_event_bus(bo_ev), .i_init_bo_en_bus(bo_en), .o_init_set_bus(init_set));

  // ---- CDC filter handshake
  logic pnf_valid = 0, pnf_ready, pnf_done, pnf_valid_can, pnf_ready_can = 0;
  logic [7:0] pnf_bus = 8'h5A, pnf_can;
  m_canfd_cdc #(.PARA_CANFD_PNF_W(8)) c_dut (
    .i_clk_can(clk_c), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_clk_bus(clk_b), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1),
    .i_pnf_valid_bus(pnf_valid), .o_pnf_ready_bus(pnf_ready), .o_pnf_done_bus(pnf_done), .i_pnf_bus(pnf_bus),
    .o_pnf_valid_can(pnf_valid_can), .i_pnf_ready_can(pnf_ready_can), .o_pnf_can(pnf_can));

  int done_cnt = 0, take_cnt = 0;
  always @(posedge clk_b) if (pnf_done) done_cnt <= done_cnt + 1;
  always @(posedge clk_c) if (pnf_valid_can && pnf_ready_can) take_cnt <= take_cnt + 1;

  initial begin
    // safety INIT set
    #1;
    bo_ev = 1; bo_en = 0; #1; if (init_set !== 1'b0) begin errors++; $display("FAIL bus-off disabled sets INIT"); end
    bo_en = 1; #1; if (init_set !== 1'b1) begin errors++; $display("FAIL bus-off enabled does not set INIT"); end
    bo_ev = 0; #1; if (init_set !== 1'b0) begin errors++; $display("FAIL INIT set without a cause"); end
    react[3] = 1; sts[3] = 1; #1; if (init_set !== 1'b1) begin errors++; $display("FAIL stop reaction does not set INIT"); end
    react = '0; sts = '0; #1;
    // PNF handshake with a request that stays high until the done pulse (pnf_upd cleared by hardware)
    repeat (4) @(posedge clk_b);
    rst_n = 1;
    repeat (6) @(posedge clk_b);
    pnf_valid = 1;
    pnf_ready_can = 1;
    begin
      int guard = 0;
      while (!pnf_done && guard < 200) begin @(posedge clk_b); guard++; end
      if (guard >= 200) begin errors++; $display("FAIL no done pulse"); end
      @(posedge clk_b); pnf_valid = 0;     // software sees the bit cleared after the pulse
    end
    repeat (40) @(posedge clk_b);
    if (done_cnt !== 1) begin errors++; $display("FAIL done pulses = %0d", done_cnt); end
    if (take_cnt !== 1) begin errors++; $display("FAIL bundle taken %0d times", take_cnt); end
    if (pnf_can !== 8'h5A) begin errors++; $display("FAIL data %h", pnf_can); end
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

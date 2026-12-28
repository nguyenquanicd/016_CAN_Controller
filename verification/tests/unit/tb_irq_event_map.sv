`timescale 1ns/1ps
// m_canfd_irq: the TT summary bits sit at the CSR positions (tt_err = 26, tt_mark = 25, DEC-110) and a BUS-domain
// event (i_event_local_bus) reaches the hardware-set vector at its own cause index.
module tb_irq_event_map;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic [31:0] ev_bus = '0, ev_loc = '0, inj = '0, raw = '0, en = '0, sel = '0;
  logic [15:0] tt_ev = '0, tt_inj = '0, tt_raw = '0, tt_en = '0;
  logic [31:0] hw_data, hw_we, sts;
  logic [15:0] tt_hw_data, tt_hw_we, tt_sts;
  logic tdc_hw_data, tdc_hw_we, tdc_sts, irq0, irq1;
  logic [2:0] fc = '0;
  logic txp = 0, srst = 0;
  int errors = 0;

  m_canfd_irq dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_srst_req_bus(srst), .i_fc_level_bus(fc), .i_tx_req_pend_bus(txp),
    .i_event_bus(ev_bus), .i_event_local_bus(ev_loc), .i_irq_inj(inj),
    .i_tt_event_bus(tt_ev), .i_tt_irq_inj(tt_inj), .i_tt_irq_raw(tt_raw), .i_tt_irq_en(tt_en),
    .i_tdc_timeout_event_bus(1'b0), .i_tdc_irq_inj(1'b0), .i_tdc_irq_raw(1'b0), .i_tdc_irq_en(1'b0),
    .i_tdc_irq_line(1'b0), .i_irq_raw(raw), .i_irq_en(en), .i_irq_line_sel(sel),
    .i_irq_line0_en(1'b1), .i_irq_line1_en(1'b1),
    .o_irq_raw_hw_data(hw_data), .o_irq_raw_hw_we(hw_we), .o_irq_sts(sts),
    .o_tt_irq_raw_hw_data(tt_hw_data), .o_tt_irq_raw_hw_we(tt_hw_we), .o_tt_irq_sts(tt_sts),
    .o_tdc_irq_raw_hw_data(tdc_hw_data), .o_tdc_irq_raw_hw_we(tdc_hw_we), .o_tdc_irq_sts(tdc_sts),
    .o_irq_0(irq0), .o_irq_1(irq1));

  task automatic expect_we(input string what, input logic [31:0] exp);
    #1;
    if (hw_we !== exp) begin errors++; $display("FAIL %s: hw_we=%h expected %h", what, hw_we, exp); end
  endtask

  initial begin
    repeat (3) @(posedge clk);
    rst_n = 1;
    @(posedge clk);
    // TT error-group event (cfe, bit 0) enabled: tt_err of the main vector (bit 26)
    tt_en = 16'h0001; tt_ev = 16'h0001;
    expect_we("tt error summary", 32'h0400_0000);
    // TT schedule-group event (tmi, bit 11) enabled: tt_mark (bit 25)
    tt_ev = 16'h0800; tt_en = 16'h0800;
    expect_we("tt mark summary", 32'h0200_0000);
    // not enabled: no summary
    tt_en = 16'h0000;
    expect_we("tt disabled", 32'h0000_0000);
    tt_ev = '0; tt_en = '0;
    // BUS-domain event, rx0_new (bit 0) and txe_new (bit 12), is passed through
    ev_loc = 32'h0000_1001;
    expect_we("local event", 32'h0000_1001);
    ev_loc = '0;
    // crossed CAN event err_wrn (bit 16)
    ev_bus = 32'h0001_0000;
    expect_we("crossed event", 32'h0001_0000);
    ev_bus = '0;
    // BUG-629: each fault confinement state gives its event in the clock after it is left, for one clock; no event at the entry
    for (int i = 0; i < 3; i++) begin
      @(negedge clk) fc[i] = 1; expect_we("state entered", 32'd0);
      @(negedge clk) fc[i] = 0; expect_we("state left", 32'h0001_0000 << i);
      @(negedge clk) expect_we("one clock only", 32'd0);
    end
    // BUG-628: tx_emp (bit 11) when the last request ends
    @(negedge clk) txp = 1; expect_we("request pending", 32'd0);
    @(negedge clk) txp = 0; expect_we("tx_emp", 32'h0000_0800);
    @(negedge clk) expect_we("tx_emp one clock", 32'd0);
    // requests cleared by a software reset give no tx_emp; the next request does
    @(negedge clk) txp = 1;
    @(negedge clk) srst = 1; expect_we("software reset", 32'h00A0_FFFF);
    @(negedge clk) srst = 0;
    @(negedge clk) txp = 0; expect_we("no tx_emp from the reset", 32'd0);
    @(negedge clk) txp = 1;
    @(negedge clk) txp = 0; expect_we("tx_emp after the reset", 32'h0000_0800);
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

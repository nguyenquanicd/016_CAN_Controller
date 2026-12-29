`timescale 1ns/1ps
// REQ-BTL-004 (TBD-031): the edge filter (efbi) qualifies a recessive-to-dominant edge only after the synchronized bus has
// stayed dominant for two consecutive NOMINAL time quanta, measured in quanta and not in CAN clocks, so the glitch width
// that is ignored grows with the prescaler m = NBRP + 1. A dominant pulse of one quantum (m clocks) must not synchronize the
// bit timing and a pulse of three quanta must; with the filter off, or outside the bus integration, even the short pulse does.
// The effect is read on the sample pulse after the pulse: free running at the grid of the bit, or restarted by the edge.
module tb_btl_efbi;
  parameter int NBRP = 0;     // prescaler code (m = NBRP+1)
  parameter int NPROP = 7;
  parameter int NPHS1 = 3;
  parameter int NPHS2 = 3;
  localparam int M = NBRP + 1;
  localparam int TQ_TOTAL = 1 + (NPROP + 1) + (NPHS1 + 1) + (NPHS2 + 1);
  localparam int BIT_CLKS = TQ_TOTAL * M;
  localparam int SAMPLE_OFF = (1 + (NPROP + 1) + (NPHS1 + 1)) * M;       // clocks from the synchronizing edge to the sample point

  logic clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  logic rx = 1;
  logic cfg_check = 0;
  logic efbi = 1, integrating = 1;
  logic sample, sample_val, tx_point, rx_sync, data_phase, cfg_valid, cfg_fix;

  // The synchronizer is outside the bit-timing block (DEC-169): the testbench places it as the top level does.
  m_canfd_sync_bit #(.PARA_CANFD_CELL_TYPE(32'd0), .PARA_CANFD_SYNC_RST_VAL(32'd1)) u_rx_sync (
    .i_clk_dst(clk), .i_rst_n_dst(rst_n), .i_data(rx), .o_data(rx_sync));

  m_canfd_btl dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_rx_sync(rx_sync),
    .i_cfd_nbt_nbrp(9'(NBRP)), .i_cfd_nbt_nprop(9'(NPROP)),
    .i_cfd_nbt_nphs1(7'(NPHS1)), .i_cfd_nbt_nphs2(7'(NPHS2)),
    .i_cfd_nbt2_nsjw(7'd1), .i_cfd_nbt2_dsjw(7'd0),
    .i_cfd_dbt_dbrp(5'(NBRP)), .i_cfd_dbt_dprop(8'd1),
    .i_cfd_dbt_dphs1(7'd3), .i_cfd_dbt_dphs2(7'd3),
    .i_cfd_ctrl_efbi(efbi), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(integrating), .i_hard_sync_en(1'b1), .i_hs_edl(1'b0),
    .i_tx_dom(1'b0), .i_no_resync(1'b0),
    .i_rate_data_candidate(1'b0), .i_rate_nom_candidate(1'b0), .i_prev_sample_rec(1'b0),
    .o_sample(sample), .o_sample_val(sample_val), .o_tx_point(tx_point),
    .o_data_phase(data_phase),
    .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  int cyc = 0, last_sample = 0, prev_sample = 0, nsamp = 0;
  int errors = 0, checks = 0;
  always @(posedge clk) begin
    cyc <= cyc + 1;
    if (sample) begin
      prev_sample <= last_sample;
      last_sample <= cyc;
      nsamp <= nsamp + 1;
    end
  end

  // A dominant pulse of len clocks half a bit after a sample point; returns the clocks from the sample before the pulse to the
  // first sample after it: the grid (BIT_CLKS) when the bit timing was not synchronized, about 1.5 bits when it was
  task automatic pulse(input int len, output int delta);
    int ls, n0;
    @(posedge sample);
    ls = cyc;
    n0 = nsamp;
    repeat (BIT_CLKS / 2) @(posedge clk);
    rx = 1'b0;
    repeat (len) @(posedge clk);
    rx = 1'b1;
    @(posedge sample);
    delta = cyc - ls;
    repeat (BIT_CLKS * 3) @(posedge clk);          // let the grid settle again
  endtask

  task automatic expect_sync(input string tag, input int len, input bit want_sync);
    int d;
    pulse(len, d);
    checks++;
    if (want_sync) begin
      if (d < BIT_CLKS + BIT_CLKS / 4) begin errors++; $display("FAIL %s: pulse of %0d clocks (%0d quanta) gave a sample after %0d clocks (grid %0d): not synchronized", tag, len, len / M, d, BIT_CLKS); end
    end else begin
      if (d > BIT_CLKS + 3) begin errors++; $display("FAIL %s: pulse of %0d clocks (%0d quanta) gave a sample after %0d clocks (grid %0d): synchronized", tag, len, len / M, d, BIT_CLKS); end
    end
  endtask

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    cfg_check = 1; repeat (3) @(posedge clk); cfg_check = 0;
    repeat (BIT_CLKS * 4) @(posedge clk);
    // the filter on, during the bus integration
    expect_sync("integration, one quantum", M, 1'b0);
    expect_sync("integration, three quanta", 3 * M, 1'b1);
    expect_sync("integration, one quantum again", M, 1'b0);
    // the filter off: the short pulse synchronizes
    efbi = 1'b0;
    expect_sync("filter off, one quantum", M, 1'b1);
    // the filter on but no bus integration (normal operation): inactive
    efbi = 1'b1; integrating = 1'b0;
    expect_sync("no integration, one quantum", M, 1'b1);
    $display("%s: m = %0d, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", M, checks, errors);
    $finish;
  end
  initial begin #(10 * BIT_CLKS * 400); $display("TB FAIL watchdog"); $finish; end
endmodule

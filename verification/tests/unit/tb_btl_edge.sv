`timescale 1ns/1ps
// Testcase  : tb_btl_edge (unit, btl_sample_m1 / btl_sample_m2 / btl_sample_641 of run_regression.py)
// Purpose   : with an ideal transmitter of exactly one bit time per bit and alternating bits, the sample point of
//             m_canfd_btl stays a constant number of clocks after each synchronized edge (findings F1, F6).
// Checks    : the testbench has no self-check and prints no PASS or FAIL. It prints, for every bit after bit 3,
//             "sample N clocks after the last synchronized edge". The verdict comes only from check_offset() in
//             run_regression.py: PASS when every printed N equals the expected value (13 for m = 1, 26 for m = 2,
//             513 for the 641-tq bit) and at least one line was printed. Run alone, the simulation gives no verdict.
// Not checked: resynchronization with a phase error (the transmitter is ideal), the data phase, the tx_point.
module tb_btl_edge;
  parameter int NBRP = 0;     // prescaler code (m = NBRP+1)
  parameter int NPROP = 7;
  parameter int NPHS1 = 3;
  parameter int NPHS2 = 3;
  localparam int M = NBRP + 1;
  localparam int TQ_TOTAL = 1 + (NPROP + 1) + (NPHS1 + 1) + (NPHS2 + 1);
  localparam int BIT_CLKS = TQ_TOTAL * M;

  logic clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  logic rx = 1;
  logic cfg_check = 0;
  logic hard_sync_en = 1;
  logic sample, sample_val, tx_point, min_tq, rx_sync, data_phase, cfg_valid, cfg_fix;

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
    .i_cfd_ctrl_efbi(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(1'b0), .i_hard_sync_en(hard_sync_en), .i_hs_edl(1'b0),
    .i_tx_dom(1'b0), .i_no_resync(1'b0),
    .i_rate_data_candidate(1'b0), .i_rate_nom_candidate(1'b0), .i_prev_sample_rec(1'b0),
    .o_sample(sample), .o_sample_val(sample_val), .o_tx_point(tx_point),
    .o_data_phase(data_phase),
    .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  int cyc = 0;
  int last_edge = -1;
  int bitn = 0;
  always @(posedge clk) cyc <= cyc + 1;

  // Offsets between the synchronized edge (rx_sync) and the sample pulse.
  logic rx_sync_d = 1;
  int edge_cyc = -1;
  always @(posedge clk) begin
    rx_sync_d <= rx_sync;
    if (rx_sync_d != rx_sync) edge_cyc <= cyc;
    if (sample && edge_cyc >= 0 && bitn > 3)
      $display("bit %0d: sample %0d clocks after the last synchronized edge", bitn, cyc - edge_cyc);
  end

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    cfg_check = 1; repeat (3) @(posedge clk); cfg_check = 0;
    repeat (BIT_CLKS * 3) @(posedge clk);
    // dominant start of frame, then hard sync off like a receiver inside a frame
    for (bitn = 0; bitn < 14; bitn = bitn + 1) begin
      rx = (bitn % 2 == 0) ? 1'b0 : 1'b1;
      if (bitn == 1) hard_sync_en = 0;
      repeat (BIT_CLKS) @(posedge clk);
    end
    $display("N clocks per bit = %0d (tq total %0d, m %0d)", BIT_CLKS, TQ_TOTAL, M);
    $finish;
  end
endmodule

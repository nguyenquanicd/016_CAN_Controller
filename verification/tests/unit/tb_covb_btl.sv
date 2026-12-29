`timescale 1ns/1ps
// Testcase  : tb_covb_btl (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_btl configuration check against HDS 10.6.1: "out-of-range scalar fields use their nearest legal
//             effective value and set cfd_sts.cfg_fix"; nominal PROP_SEG is 1..384 tq, so the 9-bit nprop codes 384..511
//             clamp to 384 tq: the bit time measured between two sample points equals the one of code 383 and
//             o_cfg_fix_event is raised; with PARA_CANFD_FD_EN = 1 the data tuple is always part of the check (dprop
//             above 128 and dphs2 = 0 are clamped and reported); with PARA_CANFD_FD_EN = 0 only the nominal tuple is
//             checked: data fields out of range or a data prescaler different from the nominal one neither reject the
//             tuple nor raise cfg_fix, while a nominal clamp (nphs2 = 0) still does.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_btl_fd / covb_btl_cc
module tb_covb_btl;
  parameter integer FD = 1;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic [8:0] nbrp = 0, nprop = 0;
  logic [6:0] nphs1 = 7'd3, nphs2 = 7'd3, nsjw = 0, dsjw = 0, dphs1 = 7'd3, dphs2 = 7'd3;
  logic [4:0] dbrp = 0;
  logic [7:0] dprop = 8'd2;
  logic cfg_check = 0, cfg_valid, cfg_fix, sample;
  int errors = 0, checks = 0;
  logic fix_seen = 0;
  int last_s = -1, period = -1, clk_n = 0;

  m_canfd_btl #(.PARA_CANFD_FD_EN(FD)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_rx_sync(1'b1),
    .i_cfd_nbt_nbrp(nbrp), .i_cfd_nbt_nprop(nprop), .i_cfd_nbt_nphs1(nphs1), .i_cfd_nbt_nphs2(nphs2),
    .i_cfd_nbt2_nsjw(nsjw), .i_cfd_nbt2_dsjw(dsjw),
    .i_cfd_dbt_dbrp(dbrp), .i_cfd_dbt_dprop(dprop), .i_cfd_dbt_dphs1(dphs1), .i_cfd_dbt_dphs2(dphs2),
    .i_cfd_ctrl_efbi(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(1'b0), .i_hard_sync_en(1'b0), .i_hs_edl(1'b0), .i_tx_dom(1'b0), .i_no_resync(1'b0),
    .i_rate_data_candidate(1'b0), .i_rate_nom_candidate(1'b1), .i_prev_sample_rec(1'b0),
    .o_sample(sample), .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  always @(posedge clk) begin
    clk_n++;
    if (cfg_fix) fix_seen <= 1;
    if (sample) begin if (last_s >= 0) period <= clk_n - last_s; last_s <= clk_n; end
  end

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("FAIL FD=%0d %s", FD, label); end
    else $display("ok   FD=%0d %s", FD, label);
  endtask

  // check phase (INIT), then run: the result of the check and the bit time between two sample points in clocks
  task automatic run(output logic v, output logic f, output int p);
    fix_seen = 0;
    @(negedge clk); cfg_check = 1; repeat (3) @(negedge clk); cfg_check = 0;
    last_s = -1; period = -1;
    repeat (3000) @(negedge clk);
    v = cfg_valid; f = fix_seen; p = period;
  endtask

  initial begin
    logic v, f;
    int p, p383;
    repeat (3) @(posedge clk); rst_n = 1; repeat (2) @(posedge clk);
    // nominal tuple 1 + 384 + 4 + 4 = 393 tq at m = 1 (one clock per quantum)
    nprop = 9'd383;
    run(v, f, p383);
    chk(v == 1 && f == 0 && p383 == 393, $sformatf("nprop code 383 (384 tq): valid %b fix %b, bit time %0d clocks (393)", v, f, p383));
    for (int c = 384; c < 512; c += 127) begin
      nprop = 9'(c);
      run(v, f, p);
      chk(v == 1 && f == 1 && p == 393, $sformatf("nprop code %0d clamps to 384 tq: valid %b fix %b, bit time %0d (393)", c, v, f, p));
    end
    nprop = 9'd383;
    // data fields out of range: dprop 200, dphs2 code 0
    dprop = 8'd200; dphs2 = 7'd0;
    run(v, f, p);
    if (FD == 1) chk(v == 1 && f == 1, $sformatf("FD build, dprop 200 and dphs2 0 clamp: valid %b fix %b (1, 1)", v, f));
    else chk(v == 1 && f == 0 && p == 393,
             $sformatf("Classic build, dprop 200 and dphs2 0 not checked: valid %b fix %b (1, 0), bit time %0d (393)", v, f, p));
    // data prescaler different from the nominal one
    dprop = 8'd2; dphs2 = 7'd3; dbrp = 5'd3;
    run(v, f, p);
    if (FD == 1) chk(v == 0 && f == 1, $sformatf("FD build, dbrp != nbrp: valid %b fix %b (0, 1)", v, f));
    else chk(v == 1 && f == 0, $sformatf("Classic build, dbrp != nbrp ignored: valid %b fix %b (1, 0)", v, f));
    dbrp = 5'd0;
    // nominal clamp in both builds: nphs2 code 0 is PHASE_SEG2 2 tq (nsjw 0 = 1 tq keeps the tuple legal)
    nphs2 = 7'd0;
    run(v, f, p);
    chk(v == 1 && f == 1 && p == 391, $sformatf("nphs2 code 0 clamps to 2 tq: valid %b fix %b, bit time %0d (391)", v, f, p));
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

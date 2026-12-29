`timescale 1ns/1ps
// o_cfg_fix_event is raised for a clamped scalar and for any illegal tuple.
// Probe of review finding F6: the CSR field maxima (nprop 384, nphs1 128, nphs2 128, dprop 128, dphs 128)
// must all be usable. Applies i_cfg_check and reads o_timing_cfg_valid and o_cfg_fix_event.
module tb_btl_range;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic [8:0] nbrp = 0, nprop = 0;
  logic [6:0] nphs1 = 0, nphs2 = 1, nsjw = 0, dsjw = 0, dphs1 = 0, dphs2 = 1;
  logic [4:0] dbrp = 0;
  logic [7:0] dprop = 0;
  logic cfg_check = 0, cfg_valid, cfg_fix;
  logic fix_seen;

  m_canfd_btl dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_rx_sync(1'b1),
    .i_cfd_nbt_nbrp(nbrp), .i_cfd_nbt_nprop(nprop), .i_cfd_nbt_nphs1(nphs1), .i_cfd_nbt_nphs2(nphs2),
    .i_cfd_nbt2_nsjw(nsjw), .i_cfd_nbt2_dsjw(dsjw),
    .i_cfd_dbt_dbrp(dbrp), .i_cfd_dbt_dprop(dprop), .i_cfd_dbt_dphs1(dphs1), .i_cfd_dbt_dphs2(dphs2),
    .i_cfd_ctrl_efbi(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(1'b0), .i_hard_sync_en(1'b0), .i_hs_edl(1'b0), .i_tx_dom(1'b0), .i_no_resync(1'b0),
    .i_rate_data_candidate(1'b0), .i_rate_nom_candidate(1'b0), .i_prev_sample_rec(1'b0),
    .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  int errors = 0;
  always @(posedge clk) if (cfg_fix) fix_seen <= 1;

  task automatic run(input string name, input logic exp_valid, input logic exp_fix);
    fix_seen = 0;
    cfg_check = 1; repeat (3) @(posedge clk); cfg_check = 0; repeat (2) @(posedge clk);
    if (cfg_valid === exp_valid && fix_seen === exp_fix) $display("PASS %s: valid=%0d fix=%0d", name, cfg_valid, fix_seen);
    else begin errors++; $display("FAIL %s: valid=%0d fix=%0d (expected %0d %0d)", name, cfg_valid, fix_seen, exp_valid, exp_fix); end
  endtask

  initial begin
    repeat (3) @(posedge clk); rst_n = 1; repeat (2) @(posedge clk);
    // nominal 1+384+128+128 = 641 tq, data 1+128+128+128 = 385 tq (all CSR field maxima)
    nbrp = 0; nprop = 9'd383; nphs1 = 7'd127; nphs2 = 7'd127; nsjw = 7'd0;
    dbrp = 0; dprop = 8'd128; dphs1 = 7'd127; dphs2 = 7'd127; dsjw = 7'd0;
    run("all CSR field maxima (641 / 385 tq)", 1, 0);
    // PROP_SEG 100 tq: total 1+100+8+8 = 117 tq nominal, above the old 80 tq ceiling
    nprop = 9'd99; nphs1 = 7'd7; nphs2 = 7'd7; dprop = 8'd1; dphs1 = 7'd3; dphs2 = 7'd3;
    run("nominal total 117 tq", 1, 0);
    // data PROP_SEG 40 tq: total 1+40+8+8 = 57 tq data, above the old 25 tq ceiling, below the nominal 117
    dprop = 8'd40; dphs1 = 7'd7; dphs2 = 7'd7;
    run("data total 57 tq", 1, 0);
    // data total above the nominal total stays illegal (product rule)
    nprop = 9'd9; nphs1 = 7'd7; nphs2 = 7'd7; dprop = 8'd40; dphs1 = 7'd7; dphs2 = 7'd7;
    run("data total above nominal total", 0, 1);
    // totals below the minimum stay illegal
    nprop = 9'd0; nphs1 = 7'd0; nphs2 = 7'd1; dprop = 8'd0; dphs1 = 7'd0; dphs2 = 7'd1;
    run("nominal total 5 tq (below 8)", 0, 1);
    // codes beyond the field's meaning clamp and report cfg_fix
    nprop = 9'd199; nphs1 = 7'd7; nphs2 = 7'd7; dprop = 8'd200; dphs1 = 7'd7; dphs2 = 7'd7;
    run("dprop code 200 clamps to 128", 1, 1);
    dprop = 8'd1; nbrp = 9'd40; dbrp = 5'd31;
    run("nbrp code 40 clamps to 31", 1, 1);
    nbrp = 9'd1; dbrp = 5'd0;
    run("nbrp and dbrp differ", 0, 1);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

`timescale 1ns/1ps
// Directed probes of m_canfd_btl for batch B1 of the implementation review 2026-12-21.
//  BUG-101 (REQ-BTL-003, HDS 10.6.4, ISO 11898-1:2024 7.3.5.3): a soft resynchronization lengthens
//          Phase_Seg1 or shortens Phase_Seg2 by exactly SJW time quanta. Nominal bit: SYNC 1 + PROP 4 + PHS1 4
//          + PHS2 4 = 13 tq, m = NBRP + 1 clocks per tq, SJW = NSJW + 1. The receiver sees one recessive-to-
//          dominant edge placed at a chosen quantum / clock of the bit (the testbench reads the bit counter
//          of the DUT only to place the edge). Expected distances between two sample strobes (and two transmit
//          points) are computed from the standard: N + SJW (edge in SEG1 with phase error > SJW, also on the
//          sample clock) and N - SJW (edge in SEG2 with phase error > SJW), in clocks of the CAN clock.
//  BUG-117 (REQ-ERR-005, decision option B 2026-12-22): the BTL pulses cfg_fix at the check of an illegal tuple
//  and keeps the tuple invalid; holding cfg_fix set is done by the CSR (batch B4), not checked here
//          ends, until software writes a legal tuple.
// The receive level is driven directly as the synchronized level (DEC-169).
module tb_btl_b1 #(parameter int NBRP = 0, parameter int NSJW = 0);
  localparam int M = NBRP + 1;
  localparam int SJW = NSJW + 1;
  localparam int LEN1 = 8, LEN2 = 4;
  localparam int N = (1 + LEN1 + LEN2) * M;

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic rx = 1, cfg_check = 0;
  logic [8:0] nprop = 9'd3;
  logic [6:0] nphs1 = 7'd3, nphs2 = 7'd3;
  logic sample, sample_val, tx_point, sync_edge, data_phase, cfg_valid, cfg_fix;

  m_canfd_btl dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_rx_sync(rx),
    .i_cfd_nbt_nbrp(9'(NBRP)), .i_cfd_nbt_nprop(nprop), .i_cfd_nbt_nphs1(nphs1), .i_cfd_nbt_nphs2(nphs2),
    .i_cfd_nbt2_nsjw(7'(NSJW)), .i_cfd_nbt2_dsjw(7'd0),
    .i_cfd_dbt_dbrp(5'(NBRP)), .i_cfd_dbt_dprop(8'd1), .i_cfd_dbt_dphs1(7'd3), .i_cfd_dbt_dphs2(7'd3),
    .i_cfd_ctrl_efbi(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(1'b0), .i_hard_sync_en(1'b0), .i_hs_edl(1'b0), .i_tx_dom(1'b0), .i_no_resync(1'b0),
    .i_rate_data_candidate(1'b0), .i_rate_nom_candidate(1'b0), .i_rate_err_nom(1'b0), .i_prev_sample_rec(1'b0),
    .o_sample(sample), .o_sample_val(sample_val), .o_tx_point(tx_point), .o_sync_edge(sync_edge),
    .o_data_phase(data_phase), .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  // monitor: the only writer of the observations
  int cyc = 0, ns = 0, ntp = 0, last_s = 0, prev_s = 0, last_tp = 0, prev_tp = 0;
  always @(posedge clk) begin
    cyc <= cyc + 1;
    if (sample) begin ns <= ns + 1; prev_s <= last_s; last_s <= cyc; end
    if (tx_point) begin ntp <= ntp + 1; prev_tp <= last_tp; last_tp <= cyc; end
  end

  int errors = 0;
  int n_fix = 0;                     // cfg_fix pulses, written only here
  always @(posedge clk) if (cfg_fix) n_fix <= n_fix + 1;

  task automatic report(input string name, input logic pass, input string detail);
    $display("%s %s %s", pass ? "PASS" : "FAIL", name, detail);
    if (!pass) errors++;
  endtask

  task automatic wait_samples(input int k);
    int s0;
    s0 = ns;
    while (ns < s0 + k) @(posedge clk);
  endtask
  task automatic wait_tps(input int k);
    int t0;
    t0 = ntp;
    while (ntp < t0 + k) @(posedge clk);
  endtask

  // place a falling edge so that the DUT processes it with bit counter t and prescaler count d
  task automatic edge_at(input int t, input int d);
    @(negedge clk);
    while (!(int'(dut.reg_t) == t && int'(dut.reg_div) == d)) @(negedge clk);
    rx = 1'b0;
  endtask

  // edge in SEG1 (positive phase error t > SJW): the sample after the edge comes N + SJW tq after the previous one
  task automatic c_seg1(input string name, input int t, input int d);
    int s_prev, ns0, got, exp;
    wait_tps(1);
    edge_at(t, d);
    @(posedge clk); #1;                   // observations of the edge clock are taken
    s_prev = last_s; ns0 = ns;
    while (ns == ns0) @(posedge clk);
    @(posedge clk);
    got = last_s - s_prev; exp = N + SJW * M;
    report(name, got == exp, $sformatf("m=%0d SJW=%0d edge at tq %0d clock %0d: sample distance %0d clocks (expected %0d = N %0d + SJW x m)",
                                        M, SJW, t, d, got, exp, N));
    wait_tps(1); rx = 1'b1; wait_tps(3);
  endtask

  // edge in SEG2 (negative phase error > SJW): the next sample and the next bit start come N - SJW tq after
  // the previous ones
  task automatic c_seg2(input string name, input int t, input int d);
    int s_prev, tp_prev, ns0, ntp0, got_s, got_tp, exp;
    wait_tps(1);
    edge_at(t, d);
    @(posedge clk); #1;                   // the sample of this bit (just before the edge) is counted
    s_prev = last_s; tp_prev = last_tp; ns0 = ns; ntp0 = ntp;
    while (ns == ns0) @(posedge clk);
    @(posedge clk);
    got_s = last_s - s_prev;
    exp = N - SJW * M;
    // the transmit point of the shortened bit is the first one after the edge
    got_tp = (ntp == ntp0 + 1) ? (last_tp - tp_prev) : -1;
    report(name, (got_s == exp) && (got_tp == exp),
           $sformatf("m=%0d SJW=%0d edge at tq %0d clock %0d: sample distance %0d, bit start distance %0d (expected %0d = N %0d - SJW x m)",
                     M, SJW, t, d, got_s, got_tp, exp, N));
    wait_tps(1); rx = 1'b1; wait_tps(3);
  endtask

  task automatic cfg(input logic [8:0] p, input logic [6:0] a, input logic [6:0] b);
    nprop = p; nphs1 = a; nphs2 = b;
    cfg_check = 1; repeat (3) @(posedge clk); cfg_check = 0;
  endtask

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    cfg(9'd3, 7'd3, 7'd3);
    repeat (N * 4) @(posedge clk);
    c_seg1("BUG-101 seg1_lengthen", 6, 0);
    c_seg1("BUG-101 seg1_lengthen_mid_tq", 6, M - 1);
    c_seg1("BUG-101 seg1_on_sample_clock", LEN1, M - 1);
    c_seg2("BUG-101 seg2_shorten", LEN1 + 1, 0);
    c_seg2("BUG-101 seg2_shorten_late_clock", LEN1 + 1, M - 1);
    // BUG-117: nominal total 5 tq is illegal (REQ-BTL-002): cfg_fix pulses at the check, the tuple stays invalid
    begin
      int f0;
      f0 = n_fix;
      cfg(9'd0, 7'd0, 7'd1);
      repeat (20) @(posedge clk);
      report("BUG-117 cfg_invalid_after_check", (cfg_valid == 1'b0) && (n_fix > f0),
             $sformatf("20 clocks after the check of an illegal tuple: valid=%0d cfg_fix pulses=%0d (expected 0, >= 1)", cfg_valid, n_fix - f0));
    end
    cfg(9'd3, 7'd3, 7'd3);
    repeat (20) @(posedge clk);
    report("BUG-117 cfg_fix_cleared_by_legal_tuple", (cfg_valid == 1'b1) && (cfg_fix == 1'b0),
           $sformatf("after a legal tuple: valid=%0d cfg_fix=%0d (expected 1 0)", cfg_valid, cfg_fix));
    $display("TB %s NBRP=%0d NSJW=%0d (%0d failures)", errors == 0 ? "PASS" : "FAIL", NBRP, NSJW, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL watchdog"); $finish; end
endmodule

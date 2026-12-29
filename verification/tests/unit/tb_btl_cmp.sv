`timescale 1ns/1ps
// TEST-036 (BUG-601 of the implementation review 2026-12-21): cycle comparison of m_canfd_btl with the reference model
// BtlCycle of verification/models/can_bit_timing_model.py (REQ-BTL-006, REQ-BTL-007, REQ-BTL-008).
// The model writes the vectors (cmpvectors): per scenario a legal timing tuple (brp 1..32, SJW 1..phase, all segment
// ranges, edge filter on or off) and per clock the i_rx_sync level with edges at every phase, the frame-engine controls
// and the expected o_sample, o_sample_val, o_tx_point, o_sync_edge, o_data_phase and the state t, len1, len2.
// The inputs change at the falling clock edge; o_sync_edge (combinational) is compared before the rising edge, the
// registered outputs and the state after it. Parameter FD = PARA_CANFD_FD_EN. Pass: "TB PASS".
// The checker verification/sva/m_canfd_btl_sva.sv (SVA-010, SVA-011, SVA-014) is bound to the DUT by the test entry.
module tb_btl_cmp #(parameter int FD = 1);
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic [8:0] nbrp = 0, nprop = 0;
  logic [6:0] nphs1 = 0, nphs2 = 1, nsjw = 0, dsjw = 0, dphs1 = 0, dphs2 = 1;
  logic [4:0] dbrp = 0;
  logic [7:0] dprop = 0;
  logic efbi = 0, cfg_check = 0;
  logic rx = 1, hse = 0, hs_edl = 0, tx_dom = 0, no_resync = 0, dcand = 0, ncand = 0, err_nom = 0, psr = 0, integ = 0;
  logic sample, sample_val, tx_point, sync_edge, data_phase, cfg_valid, cfg_fix;

  m_canfd_btl #(.PARA_CANFD_FD_EN(32'(FD))) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_rx_sync(rx),
    .i_cfd_nbt_nbrp(nbrp), .i_cfd_nbt_nprop(nprop), .i_cfd_nbt_nphs1(nphs1), .i_cfd_nbt_nphs2(nphs2),
    .i_cfd_nbt2_nsjw(nsjw), .i_cfd_nbt2_dsjw(dsjw), .i_cfd_dbt_dbrp(dbrp), .i_cfd_dbt_dprop(dprop),
    .i_cfd_dbt_dphs1(dphs1), .i_cfd_dbt_dphs2(dphs2), .i_cfd_ctrl_efbi(efbi), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(integ), .i_hard_sync_en(hse), .i_hs_edl(hs_edl), .i_tx_dom(tx_dom), .i_no_resync(no_resync),
    .i_rate_data_candidate(dcand), .i_rate_nom_candidate(ncand), .i_rate_err_nom(err_nom), .i_prev_sample_rec(psr),
    .o_sample(sample), .o_sample_val(sample_val), .o_tx_point(tx_point), .o_sync_edge(sync_edge),
    .o_data_phase(data_phase), .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  int errors = 0, n_scen = 0, n_clk = 0, n_bad_cfg = 0;
  int n_sample = 0, n_txp = 0, n_sync = 0, n_soft1 = 0, n_soft2 = 0, n_rs1 = 0, n_rs2 = 0, n_hard = 0, n_noop = 0;
  int n_dsw = 0, n_nsw = 0, n_esw = 0, n_filt = 0;

  task automatic mism(input string what, input int got, input int exp, input int k);
    errors++;
    if (errors <= 12)
      $display("FAIL scenario %0d clock %0d: %s = %0d, model %0d (brp=%0d nseg1=%0d nphs2=%0d nsjw=%0d dseg1=%0d dphs2=%0d dsjw=%0d efbi=%0d)",
               n_scen, k, what, got, exp, nbrp + 1, dut.w_nseg1, dut.w_nphs2_eff, dut.w_nsjw_eff, dut.w_dseg1,
               dut.w_dphs2_eff, dut.w_dsjw_eff, efbi);
  endtask

  initial begin
    string path, tag;
    int fd, rc, a[12], clocks, w, et, el1, el2;
    logic prev_dp;
    if (!$value$plusargs("VECTORS=%s", path)) begin $display("TB FAIL no +VECTORS"); $finish; end
    fd = $fopen(path, "r");
    if (fd == 0) begin $display("TB FAIL cannot open %s", path); $finish; end
    repeat (3) @(posedge clk);
    rst_n = 1;
    forever begin
      rc = $fscanf(fd, "%s", tag);
      if (rc != 1 || tag == "E") break;
      rc = $fscanf(fd, "%d %d %d %d %d %d %d %d %d %d %d %d", a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8],
                   a[9], a[10], a[11]);
      @(negedge clk);
      nbrp = 9'(a[0]); nprop = 9'(a[1]); nphs1 = 7'(a[2]); nphs2 = 7'(a[3]); nsjw = 7'(a[4]); dsjw = 7'(a[5]);
      dbrp = 5'(a[6]); dprop = 8'(a[7]); dphs1 = 7'(a[8]); dphs2 = 7'(a[9]); efbi = a[10][0]; clocks = a[11];
      {rx, hse, hs_edl, tx_dom, no_resync, dcand, ncand, err_nom, psr, integ} = '0;
      rx = 1; cfg_check = 1;
      @(posedge clk); #1;
      if (!cfg_valid) begin n_bad_cfg++; mism("o_timing_cfg_valid", 0, 1, -1); end
      n_scen++;
      prev_dp = 0;
      for (int k = 0; k < clocks; k++) begin
        rc = $fscanf(fd, "%h %h %h %h", w, et, el1, el2);
        @(negedge clk);
        cfg_check = 0;
        {integ, psr, err_nom, ncand, dcand, no_resync, tx_dom, hs_edl, hse, rx} = w[9:0];
        #1;
        if (sync_edge !== w[13]) mism("o_sync_edge", sync_edge, w[13], k);
        if (sync_edge) n_sync++;
        if (dut.w_soft_seg1) n_soft1++;
        if (dut.w_soft_seg2) n_soft2++;
        if (dut.w_edge_noop) n_noop++;
        if (dut.w_sync_edge && dut.i_bus_integrating && efbi) n_filt++;
        if (dut.w_edge_accept && !dut.w_edge_noop && !dut.w_soft_seg1 && !dut.w_soft_seg2) begin
          if (hse || hs_edl) n_hard++;
          else if (dut.w_seg == 2'b01) n_rs1++;
          else n_rs2++;
        end
        if (dut.w_err_nom) n_esw++;
        @(posedge clk); #1;
        n_clk++;
        if (sample !== w[10]) mism("o_sample", sample, w[10], k);
        if (sample && (sample_val !== w[11])) mism("o_sample_val", sample_val, w[11], k);
        if (tx_point !== w[12]) mism("o_tx_point", tx_point, w[12], k);
        if (data_phase !== w[14]) mism("o_data_phase", data_phase, w[14], k);
        if (dut.reg_t !== 10'(et)) mism("t", dut.reg_t, et, k);
        if (dut.reg_len1 !== 10'(el1)) mism("len1", dut.reg_len1, el1, k);
        if (dut.reg_len2 !== 8'(el2)) mism("len2", dut.reg_len2, el2, k);
        if (sample) n_sample++;
        if (tx_point) n_txp++;
        if (data_phase && !prev_dp) n_dsw++;
        if (!data_phase && prev_dp && !err_nom) n_nsw++;
        prev_dp = data_phase;
      end
    end
    $fclose(fd);
    $display("scenarios %0d, clocks %0d: samples %0d, tx points %0d, synchronizations %0d (hard %0d, restart in SEG1 %0d, restart in SEG2 %0d, SEG1+SJW %0d, SEG2-SJW %0d, no-op edges %0d, filtered %0d), switches to data %0d / nominal %0d / error %0d",
             n_scen, n_clk, n_sample, n_txp, n_sync, n_hard, n_rs1, n_rs2, n_soft1, n_soft2, n_noop, n_filt, n_dsw, n_nsw, n_esw);
    // every branch of the synchronization must be driven (the shorten branch was missing in tb_btl_osc, BUG-601)
    if (n_scen < 10 || n_hard == 0 || n_rs1 == 0 || n_rs2 == 0 || n_soft1 == 0 || n_soft2 == 0 || n_noop == 0 ||
        (FD == 1 && (n_dsw == 0 || n_nsw == 0 || n_esw == 0)) || n_filt == 0) begin
      $display("FAIL coverage of the synchronization branches is incomplete");
      errors++;
    end
    $display("TB %s FD=%0d (%0d mismatches)", errors == 0 ? "PASS" : "FAIL", FD, errors);
    $finish;
  end
endmodule

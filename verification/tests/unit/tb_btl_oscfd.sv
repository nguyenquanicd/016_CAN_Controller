`timescale 1ns/1ps
// TBD-030, FD part: a whole FD frame with bit rate switch against a transmitter whose clock differs from the receiver (DEV_PPM).
// The frame engine is replaced by the sample count: i_rate_data_candidate is high in the BRS bit cell and i_rate_nom_candidate in
// the CRC delimiter cell, so the bit timing switches at their sample points as in the controller. The transmitter bit times are
// the nominal bit, the BRS bit (nominal up to its sample point, then the data Phase_Seg2), the data bits, the CRC delimiter (data up to
// its sample point, then the nominal Phase_Seg2) and a nominal tail. Within the limit df of the formulae (3) to (7) (model/can_osc_tolerance.py)
// no sample may be wrong; WANT_ERR = 1 expects errors beyond it.
module tb_btl_oscfd;
  parameter int NBRP = 0, NPROP = 7, NPHS1 = 7, NPHS2 = 7, NSJW = 3;          // nominal: m = NBRP+1, Prop = NPROP+1, PS1 = NPHS1+1, PS2 = NPHS2+1, SJW = NSJW+1
  parameter int DBRP = 0, DPROP = 2, DPHS1 = 2, DPHS2 = 1, DSJW = 1;          // data: m = DBRP+1, Prop = DPROP (literal), PS1 = DPHS1+1, PS2 = DPHS2+1, SJW = DSJW+1
  parameter int DEV_PPM = 5000;
  parameter int WANT_ERR = 0;
  localparam int MN = NBRP + 1, MD = DBRP + 1;
  localparam int TSEG1_N = (NPROP + 1) + (NPHS1 + 1), TSEG2_N = NPHS2 + 1;
  localparam int TSEG1_D = DPROP + (DPHS1 + 1), TSEG2_D = DPHS2 + 1;
  localparam int BIT_N = (1 + TSEG1_N + TSEG2_N) * MN;
  localparam int BIT_D = (1 + TSEG1_D + TSEG2_D) * MD;
  localparam int NARB = 20, NDATA = 64;
  localparam int NB = NARB + 2 + 1 + NDATA + 1 + 8;
  localparam int I_BRS = NARB + 2, I_CRCDEL = NARB + 2 + 1 + NDATA;
  localparam int NFRAMES = 8;

  logic clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  logic rx = 1;
  logic cfg_check = 0;
  logic hs_en = 1;
  logic cand_d, cand_n;
  logic sample, sample_val, tx_point, rx_sync, data_phase, cfg_valid, cfg_fix;

  // The synchronizer is outside the bit-timing block (DEC-169): the testbench places it as the top level does.
  m_canfd_sync_bit #(.PARA_CANFD_CELL_TYPE(32'd0), .PARA_CANFD_SYNC_RST_VAL(32'd1)) u_rx_sync (
    .i_clk_dst(clk), .i_rst_n_dst(rst_n), .i_data(rx), .o_data(rx_sync));

  m_canfd_btl dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_rx_sync(rx_sync),
    .i_cfd_nbt_nbrp(9'(NBRP)), .i_cfd_nbt_nprop(9'(NPROP)),
    .i_cfd_nbt_nphs1(7'(NPHS1)), .i_cfd_nbt_nphs2(7'(NPHS2)),
    .i_cfd_nbt2_nsjw(7'(NSJW)), .i_cfd_nbt2_dsjw(7'(DSJW)),
    .i_cfd_dbt_dbrp(5'(DBRP)), .i_cfd_dbt_dprop(8'(DPROP)),
    .i_cfd_dbt_dphs1(7'(DPHS1)), .i_cfd_dbt_dphs2(7'(DPHS2)),
    .i_cfd_ctrl_efbi(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(1'b0), .i_hard_sync_en(hs_en), .i_hs_edl(1'b0),
    .i_tx_dom(1'b0), .i_no_resync(1'b0),
    .i_rate_data_candidate(cand_d), .i_rate_nom_candidate(cand_n), .i_prev_sample_rec(1'b0),
    .o_sample(sample), .o_sample_val(sample_val), .o_tx_point(tx_point),
    .o_data_phase(data_phase),
    .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  bit bits [NB];
  bit got [4 * NB];
  int ngot = 0;
  bit collecting = 0, started = 0;
  int errors = 0, total = 0;
  assign cand_d = collecting && started && (ngot == I_BRS);
  assign cand_n = collecting && started && (ngot == I_CRCDEL);

  always @(posedge clk) if (sample && collecting && ngot < 4 * NB) begin
    if (!started && sample_val == 1'b0) started <= 1'b1;
    if (started || sample_val == 1'b0) begin
      got[ngot] <= sample_val;
      ngot <= ngot + 1;
    end
  end

  task automatic worst(input int from, input int n);
    int run, want;
    bit level;
    level = bits[from]; run = 1;
    for (int i = from + 1; i < from + n; ) begin
      want = ($urandom_range(0, 9) < 8) ? 5 : $urandom_range(1, 5);
      while (run < want && i < from + n) begin bits[i] = level; i++; run++; end
      if (i < from + n) begin level = ~level; bits[i] = level; i++; run = 1; end
    end
  endtask

  task automatic make_bits();
    bits[0] = 0;
    worst(0, NARB);
    bits[NARB] = 1;          // FDF
    bits[NARB + 1] = 0;      // res
    bits[I_BRS] = 1;         // BRS
    bits[I_BRS + 1] = 0;     // ESI
    worst(I_BRS + 1, NDATA);
    bits[I_CRCDEL] = 1;
    for (int i = 0; i < 8; i++) bits[I_CRCDEL + 1 + i] = (i % 2 == 0) ? 1'b0 : 1'b1;
  endtask

  task automatic one_frame();
    real f, d;
    int errs;
    f = 1.0 + DEV_PPM / 1.0e6;
    make_bits();
    hs_en = 1; ngot = 0; started = 0; collecting = 1;
    repeat (BIT_N * 3) @(posedge clk);
    for (int i = 0; i < NB; i++) begin
      rx = bits[i];
      if (i == 0) begin
        fork begin repeat (3) @(posedge clk); hs_en = 0; end join_none
      end
      if (i == I_BRS)         d = (1 + TSEG1_N) * MN + TSEG2_D * MD;
      else if (i == I_CRCDEL) d = (1 + TSEG1_D) * MD + TSEG2_N * MN;
      else if (i > I_BRS && i < I_CRCDEL) d = BIT_D;
      else d = BIT_N;
      #(d * 10.0 * f);
    end
    rx = 1;
    repeat (BIT_N * 3) @(posedge clk);
    collecting = 0;
    errs = 0;
    for (int i = 0; i < NB; i++) begin
      total++;
      if (i >= ngot || got[i] !== bits[i]) errs++;
    end
    errors += errs;
  endtask

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    cfg_check = 1; repeat (3) @(posedge clk); cfg_check = 0;
    repeat (BIT_N * 4) @(posedge clk);
    for (int fr = 0; fr < NFRAMES; fr++) one_frame();
    if (WANT_ERR == 0)
      $display("%s: m(N) %0d m(D) %0d, deviation %0d ppm, %0d wrong of %0d samples", errors == 0 ? "TB PASS" : "TB FAIL", MN, MD, DEV_PPM, errors, total);
    else
      $display("%s: m(N) %0d m(D) %0d, deviation %0d ppm, %0d wrong of %0d samples (errors expected)", errors > 0 ? "TB PASS" : "TB FAIL", MN, MD, DEV_PPM, errors, total);
    $finish;
  end
  initial begin #(10 * BIT_N * NB * (NFRAMES + 4) * 3); $display("TB FAIL watchdog"); $finish; end
endmodule

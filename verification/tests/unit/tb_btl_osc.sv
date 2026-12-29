`timescale 1ns/1ps
// TBD-030: boundary sweep of the oscillator tolerance of m_canfd_btl (ISO 11898-1:2024 7.3.6). A transmitter whose bit time
// differs from the receiver by DEV_PPM sends a worst-case stuffed pattern (runs of five, the stuff limit, as often as
// possible); the bit timing resynchronizes on the edges only. Below the limit df of the formulae (3) and (4) (model/can_osc_tolerance.py
// gives the limit; the relative deviation of two nodes is 2 * df) no sample may be wrong; WANT_ERR = 1 expects errors beyond it.
// DEC-174 (REQ-BTL-006): from the SOF sample on, every interval between two sample points holds exactly one tx_point, also
// when a resynchronization in PHASE_SEG2 restarts the cell (transmitter faster, DEV_PPM < 0); checked in every mode.
module tb_btl_osc;
  parameter int NBRP = 0;
  parameter int NPROP = 7;
  parameter int NPHS1 = 3;
  parameter int NPHS2 = 3;
  parameter int NSJW = 0;           // the code: SJW = NSJW + 1
  parameter int DEV_PPM = 5000;     // transmitter bit time = receiver bit time * (1 + DEV_PPM / 1e6)
  parameter int WANT_ERR = 0;
  localparam int M = NBRP + 1;
  localparam int TQ_TOTAL = 1 + (NPROP + 1) + (NPHS1 + 1) + (NPHS2 + 1);
  localparam int BIT_CLKS = TQ_TOTAL * M;
  localparam int NB = 110;
  localparam int NFRAMES = 6;

  logic clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;

  logic rx = 1;
  logic cfg_check = 0;
  logic hs_en = 1;
  logic sample, sample_val, tx_point, rx_sync, data_phase, cfg_valid, cfg_fix;

  // The synchronizer is outside the bit-timing block (DEC-169): the testbench places it as the top level does.
  m_canfd_sync_bit #(.PARA_CANFD_CELL_TYPE(32'd0), .PARA_CANFD_SYNC_RST_VAL(32'd1)) u_rx_sync (
    .i_clk_dst(clk), .i_rst_n_dst(rst_n), .i_data(rx), .o_data(rx_sync));

  m_canfd_btl dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_rx_sync(rx_sync),
    .i_cfd_nbt_nbrp(9'(NBRP)), .i_cfd_nbt_nprop(9'(NPROP)),
    .i_cfd_nbt_nphs1(7'(NPHS1)), .i_cfd_nbt_nphs2(7'(NPHS2)),
    .i_cfd_nbt2_nsjw(7'(NSJW)), .i_cfd_nbt2_dsjw(7'd0),
    .i_cfd_dbt_dbrp(5'(NBRP)), .i_cfd_dbt_dprop(8'd1),
    .i_cfd_dbt_dphs1(7'd3), .i_cfd_dbt_dphs2(7'd3),
    .i_cfd_ctrl_efbi(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfg_check(cfg_check),
    .i_bus_integrating(1'b0), .i_hard_sync_en(hs_en), .i_hs_edl(1'b0),
    .i_tx_dom(1'b0), .i_no_resync(1'b0),
    .i_rate_data_candidate(1'b0), .i_rate_nom_candidate(1'b0), .i_prev_sample_rec(1'b0),
    .o_sample(sample), .o_sample_val(sample_val), .o_tx_point(tx_point),
    .o_data_phase(data_phase),
    .o_timing_cfg_valid(cfg_valid), .o_cfg_fix_event(cfg_fix));

  bit bits [NB];
  bit got [4 * NB];
  int ngot = 0;
  bit collecting = 0;
  int errors = 0, total = 0;

  always @(posedge clk) if (sample && collecting && ngot < 4 * NB) begin
    got[ngot] <= sample_val;
    ngot <= ngot + 1;
  end

  // the pattern: SOF, then runs of five (80 %) or shorter, an edge after each run
  // tx_point count per sample interval; armed at the first dominant sample (SOF) of a frame
  int txp_cnt = 0, txp_err = 0, txp_intervals = 0;
  bit txp_armed = 0;
  always @(posedge clk) begin
    if (sample) begin
      // hs_en is 1 in the idle time before each SOF: the hard synchronization at SOF restarts the cell without a
      // tx_point (HDS 10.6.5), so that interval is not checked
      if (txp_armed && !hs_en) begin
        txp_intervals <= txp_intervals + 1;
        if (txp_cnt + (tx_point ? 1 : 0) != 1) begin
          txp_err <= txp_err + 1;
          $display("TXPOINT-ERR t=%0t count %0d hs_en %b collecting %b", $time, txp_cnt + (tx_point ? 1 : 0), hs_en, collecting);
        end
      end
      if (collecting && !sample_val && !hs_en) txp_armed <= 1'b1;
      if (!collecting || hs_en) txp_armed <= 1'b0;
      txp_cnt <= 0;
    end else if (tx_point) begin
      txp_cnt <= txp_cnt + 1;
    end
    if (!collecting || hs_en) txp_armed <= 1'b0;
  end

  task automatic make_bits();
    int run, want;
    bit level;
    bits[0] = 0; level = 0; run = 1;
    for (int i = 1; i < NB; ) begin
      want = ($urandom_range(0, 9) < 8) ? 5 : $urandom_range(1, 5);
      while (run < want && i < NB) begin bits[i] = level; i++; run++; end
      if (i < NB) begin level = ~level; bits[i] = level; i++; run = 1; end
    end
  endtask

  task automatic one_frame();
    real tbit_ns;
    int errs;
    tbit_ns = BIT_CLKS * 10.0 * (1.0 + DEV_PPM / 1.0e6);
    make_bits();
    hs_en = 1; ngot = 0; collecting = 1;
    repeat (BIT_CLKS * 3) @(posedge clk);
    for (int i = 0; i < NB; i++) begin
      rx = bits[i];
      if (i == 0) begin
        fork begin repeat (3) @(posedge clk); hs_en = 0; end join_none
      end
      #(tbit_ns);
    end
    rx = 1;
    repeat (BIT_CLKS * 2) @(posedge clk);
    collecting = 0;
    // the first dominant sample is the SOF
    errs = 0;
    begin
      int k0;
      k0 = 0;
      while (k0 < ngot && got[k0] == 1) k0++;
      for (int i = 0; i < NB; i++) begin
        total++;
        if (k0 + i >= ngot || got[k0 + i] !== bits[i]) errs++;
      end
    end
    errors += errs;
  endtask

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    cfg_check = 1; repeat (3) @(posedge clk); cfg_check = 0;
    repeat (BIT_CLKS * 4) @(posedge clk);
    for (int f = 0; f < NFRAMES; f++) one_frame();
    $display("TXPOINT: %0d of %0d sample intervals without exactly one tx_point", txp_err, txp_intervals);
    if (WANT_ERR == 0)
      $display("%s: m = %0d, deviation %0d ppm, %0d wrong of %0d samples, tx_point errors %0d", (errors == 0 && txp_err == 0 && txp_intervals > 0) ? "TB PASS" : "TB FAIL", M, DEV_PPM, errors, total, txp_err);
    else
      $display("%s: m = %0d, deviation %0d ppm, %0d wrong of %0d samples (errors expected), tx_point errors %0d", (errors > 0 && txp_err == 0 && txp_intervals > 0) ? "TB PASS" : "TB FAIL", M, DEV_PPM, errors, total, txp_err);
    $finish;
  end
  initial begin #(10 * BIT_CLKS * (NB + 20) * (NFRAMES + 4) * 2); $display("TB FAIL watchdog"); $finish; end
endmodule

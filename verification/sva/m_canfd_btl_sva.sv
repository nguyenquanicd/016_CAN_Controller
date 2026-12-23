`timescale 1ns/1ps
// Bit-timing assertions of m_canfd_btl (HDS section 15, SVA-010, SVA-011, SVA-014; BUG-601 of the review 2026-12-21).
// Verification only: the checker is bound to every m_canfd_btl instance by the bind at the end of this file and is
// compiled only by the tests that name this file (it is not in rtl/filelist.f). Build with --assert.
// A cell (bit) starts at a tx_point strobe or at the edge clock of a restart (hard synchronization, or a
// resynchronization with |e| <= SJW); the restart from PHASE_SEG2 gives its tx_point one clock later (DEC-174).
// Every failure prints "SVA FAIL SVA-0nn" so that the regression check (no "FAIL" in the log) sees it.
module m_canfd_btl_sva (
  input logic       i_clk_can,
  input logic       i_rst_n_can,
  input logic       i_cfg_check,
  input logic       o_sample,
  input logic       o_tx_point,
  input logic       o_sync_edge,
  input logic       w_tick,
  input logic       w_edge_accept,
  input logic       w_edge_noop,
  input logic       w_soft_seg1,
  input logic       w_soft_seg2,
  input logic       w_err_nom,
  input logic       reg_phase_data,
  input logic       i_rate_nom_candidate,
  input logic [5:0] w_nbrp_eff,
  input logic [5:0] w_dbrp_eff,
  input logic [9:0] w_nseg1,
  input logic [9:0] w_dseg1,
  input logic [7:0] w_nphs2_eff,
  input logic [7:0] w_dphs2_eff,
  input logic [7:0] w_nsjw_eff,
  input logic [7:0] w_dsjw_eff
);
  int unsigned cyc = 0;
  logic restart_now, restart_d = 1'b0, valid = 1'b0, cell_data = 1'b0, soft1 = 1'b0;
  int unsigned start = 0, n_samp = 0;
  // SVA-014 bookkeeping: length of the last BRS-type cell (switch to data at its sample point) and its cleanliness
  logic cell_clean = 1'b0, cell_brs = 1'b0, cell_crcd = 1'b0, brs_valid = 1'b0;
  int unsigned brs_len = 0;
  logic [5:0] brp;
  int unsigned len1_exp, nbit, dbit;

  assign restart_now = w_edge_accept & ~w_edge_noop & ~w_soft_seg1 & ~w_soft_seg2;
  assign brp = cell_data ? w_dbrp_eff : w_nbrp_eff;
  assign len1_exp = (cell_data ? 32'(w_dseg1) : 32'(w_nseg1)) +
                    (soft1 ? (cell_data ? 32'(w_dsjw_eff) : 32'(w_nsjw_eff)) : 32'd0);
  assign nbit = (32'd1 + 32'(w_nseg1) + 32'(w_nphs2_eff)) * 32'(brp);
  assign dbit = (32'd1 + 32'(w_dseg1) + 32'(w_dphs2_eff)) * 32'(brp);

  wire tx_start = o_tx_point & ~restart_d;          // a tx_point that is not the late strobe of a restart

  int unsigned n_chk010 = 0, n_chk011 = 0, n_chk014 = 0;
  always_ff @(posedge i_clk_can) begin
    cyc <= cyc + 1;
    restart_d <= restart_now;
    if (!i_rst_n_can || i_cfg_check) begin
      valid <= 1'b0; n_samp <= 0; soft1 <= 1'b0; brs_valid <= 1'b0; cell_clean <= 1'b0; cell_brs <= 1'b0;
      cell_crcd <= 1'b0;
    end else begin
      if (o_sample) n_samp <= n_samp + 1;
      if (w_soft_seg1) soft1 <= 1'b1;
      if (o_sync_edge || w_err_nom) cell_clean <= 1'b0;
      if (o_sample && reg_phase_data && !cell_data) cell_brs <= 1'b1;     // switched to the data phase at this sample
      if (o_sample && !reg_phase_data && cell_data && !w_err_nom) cell_crcd <= 1'b1;
      if (tx_start && valid) begin
        n_chk010 <= n_chk010 + 1;
        if (cell_brs) begin brs_valid <= cell_clean; brs_len <= cyc - start; end   // the BRS-type bit ends
        else if (cell_crcd || !cell_data) brs_valid <= 1'b0;                        // CRC delimiter or nominal bit
        if (cell_clean && cell_crcd && brs_valid && (w_nbrp_eff == w_dbrp_eff)) n_chk014 <= n_chk014 + 1;
      end
      if (o_sample && valid && !restart_d) n_chk011 <= n_chk011 + 1;
      if (restart_now || tx_start) begin
        valid <= 1'b1; start <= cyc; n_samp <= 0; soft1 <= 1'b0;
        cell_data <= reg_phase_data & ~w_err_nom;
        cell_clean <= ~restart_now; cell_brs <= 1'b0; cell_crcd <= 1'b0;
      end
      if (restart_now) brs_valid <= 1'b0;
    end
  end
  final $display("SVA m_canfd_btl_sva: SVA-010 %0d bits, SVA-011 %0d samples, SVA-014 %0d BRS/CRC-delimiter pairs checked",
                 n_chk010, n_chk011, n_chk014);

  // SVA-010 (REQ-BTL-006, REQ-BTL-007): exactly one sample strobe in a cell, and the sample only after a quantum tick
  a_sva010_one_sample: assert property (@(posedge i_clk_can) disable iff (!i_rst_n_can || i_cfg_check)
                                        (tx_start && valid) |-> (n_samp == 1))
    else $display("SVA FAIL SVA-010 at %0t: %0d sample strobes in the bit before this tx_point", $time, n_samp);
  a_sva010_no_second: assert property (@(posedge i_clk_can) disable iff (!i_rst_n_can || i_cfg_check)
                                       (o_sample && valid && !restart_d) |-> (n_samp == 0))
    else $display("SVA FAIL SVA-010 at %0t: second sample strobe in one bit", $time);
  a_sva010_on_tick: assert property (@(posedge i_clk_can) disable iff (!i_rst_n_can || i_cfg_check)
                                     o_sample |-> $past(w_tick))
    else $display("SVA FAIL SVA-010 at %0t: sample strobe without a time-quantum tick", $time);

  // SVA-011 (REQ-BTL-006): the sample point is 1 + len1 quanta after the start of SYNC_SEG (len1 grows by SJW with a
  // SEG1 resynchronization of this bit)
  a_sva011_position: assert property (@(posedge i_clk_can) disable iff (!i_rst_n_can || i_cfg_check)
                                      (o_sample && valid && !restart_d) |-> ((cyc - start) == (1 + len1_exp) * 32'(brp)))
    else $display("SVA FAIL SVA-011 at %0t: sample %0d clocks after the start of SYNC_SEG, expected (1 + %0d) x %0d",
                  $time, cyc - start, len1_exp, brp);

  // SVA-014 (REQ-BTL-008): without synchronization in them, the BRS bit (switch at its sample point) and the CRC
  // delimiter (switch back at its sample point) last together one nominal plus one data bit
  a_sva014_brs_crcd: assert property (@(posedge i_clk_can) disable iff (!i_rst_n_can || i_cfg_check)
                                      (tx_start && valid && cell_clean && cell_crcd && brs_valid &&
                                       (w_nbrp_eff == w_dbrp_eff)) |-> ((brs_len + (cyc - start)) == nbit + dbit))
    else $display("SVA FAIL SVA-014 at %0t: BRS bit %0d + CRC delimiter %0d clocks, expected nominal %0d + data %0d",
                  $time, brs_len, cyc - start, nbit, dbit);
endmodule

bind m_canfd_btl m_canfd_btl_sva u_btl_sva (
  .i_clk_can(i_clk_can), .i_rst_n_can(i_rst_n_can), .i_cfg_check(i_cfg_check), .o_sample(o_sample),
  .o_tx_point(o_tx_point), .o_sync_edge(o_sync_edge), .w_tick(w_tick), .w_edge_accept(w_edge_accept),
  .w_edge_noop(w_edge_noop), .w_soft_seg1(w_soft_seg1), .w_soft_seg2(w_soft_seg2), .w_err_nom(w_err_nom),
  .reg_phase_data(reg_phase_data), .i_rate_nom_candidate(i_rate_nom_candidate), .w_nbrp_eff(w_nbrp_eff),
  .w_dbrp_eff(w_dbrp_eff), .w_nseg1(w_nseg1), .w_dseg1(w_dseg1), .w_nphs2_eff(w_nphs2_eff),
  .w_dphs2_eff(w_dphs2_eff), .w_nsjw_eff(w_nsjw_eff), .w_dsjw_eff(w_dsjw_eff));

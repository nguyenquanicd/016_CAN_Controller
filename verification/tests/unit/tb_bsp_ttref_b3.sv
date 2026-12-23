`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_bsp_ttref_b3 (implementation review 2026-12-21, BUG-305 / PB-46)
// Purpose   : m_canfd_bsp accepts a TT reference frame in bus idle; before its transmit point the SOF of another node
//             is sampled, so the frame cannot start at its trigger. The permit of TT (reg_ref_hold) ends at that SOF.
// Oracle    : REQ-TT-021 / WF-078 (no late reference frame, the next attempt belongs to the next trigger),
//             REQ-TT-019 (exactly one TT-owned terminal result).
// Checks    : C1 BSP returns one TT-owned terminal result that is not success (cancel expected);
//             C2 after the foreign frame BSP accepts an ordinary Tx frame again (o_tx_frame_ready_can = 1);
//             C3 when a Tx permission opens later the stale reference frame is not transmitted.
// Replay    : python verification/env/run_regression.py bsp_ttref_b3
// ---------------------------------------------------------------------------------------------------------------
module tb_bsp_ttref_b3;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;

  logic init = 1, drive_dom = 0, permit = 1;
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic ref_valid = 0;
  logic [W-1:0] ref_frame = '0;
  logic can_tx, frame_ready, ref_ready;
  logic res_valid, res_success, res_cancel, res_err, res_arb;

  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(init), .i_cfd_ctrl_fdoe(1'b0), .i_cfd_ctrl_brse(1'b0), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_cfd_ctrl_rest(1'b0), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b1), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(1'b0),
    .i_cfd_dom_cfg_dom_lim(8'hFF), .i_tx_permit(permit), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(32'd0), .i_rx_timestamp_can(32'd0), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(1'b0), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_pwr_silent(1'b0),
    .i_tx_point(tx_point), .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(1'b0), .i_tx_frame_can('0),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(ref_valid), .i_tt_ref_frame_can(ref_frame),
    .o_tt_ref_frame_ready_can(ref_ready),
    .o_tt_ref_result_valid(res_valid), .o_tt_ref_result_success(res_success), .o_tt_ref_result_cancel(res_cancel),
    .o_tt_ref_result_err(res_err), .o_tt_ref_result_arb_lost(res_arb),
    .o_can_tx(can_tx));

  // Bit clock: transmit point at clock 7, sample point at clock 4; the bus is our own bit AND the other node.
  int c = 0;
  logic bus;
  assign bus = can_tx & ~drive_dom;
  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) c <= 0;
    else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) tx_point <= 1'b1;
      if (c == 4) begin sample <= 1'b1; sample_val <= bus; end
    end
  end

  int n_res = 0, n_succ = 0, n_dom_late = 0;
  logic watch_late = 0;
  always @(posedge clk) begin
    if (res_valid) begin n_res <= n_res + 1; if (res_success) n_succ <= n_succ + 1; end
    if (watch_late && !can_tx) n_dom_late <= n_dom_late + 1;
  end

  task automatic chk(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end else $display("ok   %s", what);
  endtask

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (4) @(posedge clk);
    init = 0;
    repeat (BIT_CLKS * 14) @(posedge clk);
    // offer the reference frame just after a transmit point (clock 1 of a bit)
    @(negedge clk); while (c != 1) @(negedge clk);
    ref_frame = '0;
    ref_frame[28:18] = 11'h2D0;
    ref_frame[51:48] = 4'd1;
    ref_valid = 1;
    #1 chk(ref_ready == 1'b1, "reference frame accepted in bus idle (valid and ready in the same clock)");
    @(negedge clk);
    ref_valid = 0;
    // another node's SOF: dominant from clock 2, sampled at clock 4, before this node's transmit point at clock 7
    drive_dom = 1;
    @(negedge clk); permit = 0;           // TT's reference hold ends at the sampled SOF
    repeat (BIT_CLKS) @(negedge clk);
    drive_dom = 0;                        // the foreign frame breaks off: stuff error, error frame, then idle
    repeat (BIT_CLKS * 80) @(posedge clk);
    chk(n_res == 1 && n_succ == 0, $sformatf("C1 TT-owned terminal results %0d (success %0d), expected 1 non-success", n_res, n_succ));
    chk(frame_ready == 1'b1, $sformatf("C2 ordinary Tx frame ready after the foreign frame: %b, expected 1", frame_ready));
    // a Tx_Enable window of an ordinary trigger opens later
    permit = 1; watch_late = 1;
    repeat (BIT_CLKS * 30) @(posedge clk);
    chk(n_dom_late == 0, $sformatf("C3 stale reference frame transmitted later: %0d dominant clocks, expected 0", n_dom_late));
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
endmodule

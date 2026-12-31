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
//             BUG-608: TEST-072 D1/D2 a successful and an arbitration-losing reference frame give one TT-owned result
//             each and no ordinary Tx result; TEST-080 E1/E2 a tagged frame whose window ends before its SOF is returned as
//             started 0, expired 1 and is not sent in a later window; TEST-078 F1/F2 a frame that started in its window
//             runs to its end after the expiry: started 1, expired 1, no second start.
// Replay    : python verification/env/run_regression.py bsp_ttref_b3
// ---------------------------------------------------------------------------------------------------------------
module tb_bsp_ttref_b3;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;

  logic dar = 1;   // 1: a lost arbitration is reported as cancel
  logic init = 1, drive_dom = 0, permit = 1;
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic ref_valid = 0;
  logic [W-1:0] ref_frame = '0;
  logic can_tx, frame_ready, ref_ready;
  logic res_valid, res_success, res_cancel, res_err, res_arb;
  logic ord_valid = 0, or_valid, or_succ, or_tv, or_started, or_expired;
  logic [5:0] or_buf;
  logic [31:0] win_seq = 32'd4;
  logic ack_en = 0, arb_en = 0;
  localparam logic [4:0] ST_SOF = 5'd2, ST_ID_A = 5'd3, ST_ACK = 5'd21;

  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(init), .i_cfd_ctrl_fdoe(1'b0), .i_cfd_ctrl_brse(1'b0), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_cfd_ctrl_rest(1'b0), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(dar), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(1'b0),
    .i_cfd_dom_cfg_dom_lim(8'hFF), .i_tx_permit(permit), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(32'd0), .i_rx_timestamp_can(32'd0), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(1'b0), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_pwr_silent(1'b0), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1),
    .i_tx_point(tx_point), .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(ord_valid), .i_tx_frame_can(ref_frame),
    .i_tx_trigger_tag_valid_can(ord_valid), .i_tx_trigger_buf_can(6'd7),
    .i_tx_trigger_window_seq_can(32'd4), .i_tt_window_seq_can(win_seq),
    .o_tx_result_valid(or_valid), .o_tx_result_success(or_succ), .o_tx_result_trigger_valid(or_tv),
    .o_tx_result_trigger_buf(or_buf), .o_tx_result_trigger_started(or_started), .o_tx_result_trigger_expired(or_expired),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(ref_valid), .i_tt_ref_frame_can(ref_frame),
    .o_tt_ref_frame_ready_can(ref_ready),
    .o_tt_ref_result_valid(res_valid), .o_tt_ref_result_success(res_success), .o_tt_ref_result_cancel(res_cancel),
    .o_tt_ref_result_err(res_err), .o_tt_ref_result_arb_lost(res_arb),
    .o_can_tx(can_tx));

  // Bit clock: transmit point at clock 7, sample point at clock 4; the bus is our own bit AND the other node.
  int c = 0;
  logic bus;
  // another node: acknowledges when ack_en is set, sends a dominant identifier bit against our recessive one when arb_en is set
  assign bus = can_tx & ~drive_dom & ~(ack_en && dut.reg_fsm_bsp_current_state == ST_ACK) &
               ~(arb_en && dut.reg_fsm_bsp_current_state == ST_ID_A);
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

  int n_res = 0, n_succ = 0, n_dom_late = 0, n_arb = 0, n_or = 0, n_or_succ = 0, n_sof = 0;
  logic l_tv, l_started, l_expired;
  logic [5:0] l_buf;
  logic [4:0] st_q = 5'd0;
  always @(posedge clk) begin
    st_q <= dut.reg_fsm_bsp_current_state;
    if (st_q != ST_SOF && dut.reg_fsm_bsp_current_state == ST_SOF && dut.reg_tx_role) n_sof <= n_sof + 1;
    if (res_valid && res_arb) n_arb <= n_arb + 1;
    if (or_valid) begin
      n_or <= n_or + 1; n_or_succ <= n_or_succ + int'(or_succ);
      l_tv <= or_tv; l_buf <= or_buf; l_started <= or_started; l_expired <= or_expired;
    end
  end
  logic watch_late = 0;
  always @(posedge clk) begin
    if (res_valid) begin n_res <= n_res + 1; if (res_success) n_succ <= n_succ + 1; end
    if (watch_late && !can_tx) n_dom_late <= n_dom_late + 1;
  end

  task automatic chk(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end else $display("ok   %s", what);
  endtask

  // offer one frame just after a transmit point: the TT reference (r = 1) or an ordinary frame with the trigger tag 4/7
  task automatic offer(input logic r);
    int g;
    @(negedge clk); while (c != 1) @(negedge clk);
    if (r) ref_valid = 1; else ord_valid = 1;
    g = 0;
    #1;
    while (!(r ? ref_ready : frame_ready) && g < 400) begin @(negedge clk); #1; g++; end
    @(negedge clk) begin ref_valid = 0; ord_valid = 0; end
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
    watch_late = 0;
    // TEST-072: successful reference frame, then one that loses arbitration
    n_res = 0; n_succ = 0; n_arb = 0; ack_en = 1;
    offer(1'b1);
    repeat (BIT_CLKS * 90) @(posedge clk);
    chk(n_res == 1 && n_succ == 1 && n_or == 0,
        $sformatf("D1 acknowledged reference: %0d TT results (%0d success), %0d ordinary results, expected 1 (1), 0", n_res, n_succ, n_or));
    n_res = 0; n_succ = 0; arb_en = 1; dar = 0;
    offer(1'b1);
    repeat (BIT_CLKS * 14) @(posedge clk);
    arb_en = 0;
    repeat (BIT_CLKS * 90) @(posedge clk);
    chk(n_res == 1 && n_arb == 1 && n_succ == 0 && n_or == 0,
        $sformatf("D2 lost arbitration: %0d TT results (%0d lost arbitration, %0d success), %0d ordinary, expected 1 (1, 0), 0",
                  n_res, n_arb, n_succ, n_or));
    dar = 1;
    // TEST-080: tagged ordinary frame accepted, its window ends before the transmit point
    n_res = 0; n_sof = 0;
    offer(1'b0);
    permit = 0; win_seq = 32'd5;
    repeat (BIT_CLKS * 4) @(posedge clk);
    chk(n_or == 1 && l_tv === 1'b1 && l_buf == 6'd7 && l_started === 1'b0 && l_expired === 1'b1 && n_res == 0,
        $sformatf("E1 window ended before SOF: %0d results, trigger %b buffer %0d started %b expired %b, expected 1, 1 7 0 1",
                  n_or, l_tv, l_buf, l_started, l_expired));
    permit = 1;
    repeat (BIT_CLKS * 40) @(posedge clk);
    chk(n_sof == 0 && n_or == 1, $sformatf("E2 later window: %0d starts of the stale frame, %0d results, expected 0 and 1", n_sof, n_or));
    // TEST-078: the frame starts in its window, the window ends during the frame, no acknowledge follows (dar set here)
    n_or = 0; n_or_succ = 0; ack_en = 0; win_seq = 32'd4;
    offer(1'b0);
    repeat (BIT_CLKS * 12) @(posedge clk);
    chk(n_sof == 1 && n_or == 0, $sformatf("F1 frame on the bus: %0d starts, %0d results", n_sof, n_or));
    permit = 0; win_seq = 32'd5;
    repeat (BIT_CLKS * 90) @(posedge clk);
    permit = 1;
    repeat (BIT_CLKS * 40) @(posedge clk);
    chk(n_or == 1 && n_or_succ == 0 && l_started === 1'b1 && l_expired === 1'b1 && n_sof == 1,
        $sformatf("F2 error after the expiry: %0d results (%0d success), started %b expired %b, %0d starts, expected 1 (0), 1 1, 1",
                  n_or, n_or_succ, l_started, l_expired, n_sof));
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
endmodule

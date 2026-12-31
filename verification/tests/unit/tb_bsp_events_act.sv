`timescale 1ns/1ps
// m_canfd_bsp (DEC-113): the 2-bit activity code o_sts_act (0 synchronizing, 1 idle, 2 receiving, 3 transmitting)
// and the error pulses o_evt_err_arb / o_evt_err_dat, which follow the phase flag i_data_phase at the start of an
// error. One node transmits a Classic frame on a bus with no acknowledge (ACK error), a second part of the test
// plays a frame start from another node. DATA_PH = 0 expects arbitration pulses only, DATA_PH = 1 data pulses only.
module tb_bsp_events_act;
  parameter int DATA_PH = 0;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;

  logic init = 1, drive_dom = 0;
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic tx_frame_valid = 0;
  logic [W-1:0] tx_frame = '0;
  logic can_tx, frame_ready, err_start, ev_arb, ev_dat;
  logic [1:0] act;

  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(init), .i_cfd_ctrl_fdoe(1'b0), .i_cfd_ctrl_brse(1'b0), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_cfd_ctrl_rest(1'b0), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b1), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(1'b0),
    .i_cfd_dom_cfg_dom_lim(8'hFF), .i_tx_permit(1'b1), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(32'd0), .i_rx_timestamp_can(32'd0), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(1'b0), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_pwr_silent(1'b0), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1), .i_tx_point(tx_point),
    .i_data_phase(DATA_PH != 0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(tx_frame_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(1'b0), .i_tt_ref_frame_can('0),
    .o_can_tx(can_tx), .o_err_start(err_start), .o_evt_err_arb(ev_arb), .o_evt_err_dat(ev_dat), .o_sts_act(act));

  // Bit clock: transmit point at clock 7, sample point at clock 4; the bus is our own bit AND the other node.
  int c = 0;
  logic bus;
  assign bus = can_tx & ~drive_dom;
  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) begin
      c <= 0;
    end else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) tx_point <= 1'b1;
      if (c == 4) begin sample <= 1'b1; sample_val <= bus; end
    end
  end

  int arb_cnt = 0, dat_cnt = 0, start_cnt = 0;
  always @(posedge clk) begin
    if (ev_arb) arb_cnt <= arb_cnt + 1;
    if (ev_dat) dat_cnt <= dat_cnt + 1;
    if (err_start) start_cnt <= start_cnt + 1;
  end

  task automatic reset_node();
    rst_n = 0; init = 1; drive_dom = 0; tx_frame_valid = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (4) @(posedge clk);
  endtask

  initial begin
    // INIT = 1: synchronizing, code 0
    reset_node();
    if (act !== 2'd0) begin errors++; $display("FAIL act in INIT = %0d", act); end
    // INIT cleared and 14 recessive bits: idle, code 1
    init = 0;
    repeat (BIT_CLKS * 14) @(posedge clk);
    if (act !== 2'd1) begin errors++; $display("FAIL act idle = %0d", act); end
    // another node starts a frame: one dominant bit (SOF), then the receiver is active, code 2
    @(negedge clk); while (c != 6) @(negedge clk);
    drive_dom = 1;
    repeat (BIT_CLKS) @(posedge clk);
    drive_dom = 0;
    repeat (3) @(posedge clk);
    if (act !== 2'd2) begin errors++; $display("FAIL act receiving = %0d", act); end

    // transmitter: Classic frame, no acknowledge on the bus
    reset_node();
    init = 0;
    repeat (BIT_CLKS * 14) @(posedge clk);
    tx_frame = '0;
    tx_frame[28:18] = 11'h123;
    tx_frame_valid = 1;
    begin
      int guard = 0;
      while (!frame_ready && guard < 1000) begin @(posedge clk); guard++; end
    end
    @(posedge clk); tx_frame_valid = 0;
    repeat (BIT_CLKS * 6) @(posedge clk);
    if (act !== 2'd3) begin errors++; $display("FAIL act transmitting = %0d", act); end
    repeat (BIT_CLKS * 120) @(posedge clk);
    if (start_cnt < 1) begin errors++; $display("FAIL no error started"); end
    if (DATA_PH == 0) begin
      if (arb_cnt < 1 || dat_cnt != 0) begin errors++; $display("FAIL arb %0d dat %0d (arbitration phase)", arb_cnt, dat_cnt); end
    end else begin
      if (dat_cnt < 1 || arb_cnt != 0) begin errors++; $display("FAIL arb %0d dat %0d (data phase)", arb_cnt, dat_cnt); end
    end
    if (arb_cnt + dat_cnt != start_cnt) begin errors++; $display("FAIL pulses %0d differ from starts %0d", arb_cnt + dat_cnt, start_cnt); end
    $display("%s DATA_PH=%0d: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", DATA_PH, errors);
    $finish;
  end
endmodule

`timescale 1ns/1ps
// Frame-level probe of the ISO FD ACK tolerances (ISO 11898-1 6.6.11.5 and 6.6.11.6) in m_canfd_bsp.
// One node transmits an FD frame; the testbench plays the bus (own bit AND ACK pattern). Bit k is the
// bit time counted from the CRC delimiter: k = 0 CRC delimiter, k = 1 nominal ACK slot, k = 2 ACK delimiter.
`ifndef DBG
`define DBG 0
`endif
module tb_bsp_ack_tolerance;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic niso = 0;
  logic [7:0] ack_mask = 8'h00;     // bit k set: a dominant ACK is driven during bit k
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic tx_frame_valid = 0;
  logic [W-1:0] tx_frame = '0;
  logic can_tx;
  logic res_valid, res_ok, res_err, ack_err_ev, form_err_ev, stuff_err_ev, tx_bit_err_ev, tx_err_cnt_ev, err_start;
  logic frame_ready;

  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b0), .i_cfd_ctrl_niso(niso),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_cfd_ctrl_rest(1'b0), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b0), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(1'b0),
    .i_cfd_dom_cfg_dom_lim(8'hFF), .i_tx_permit(1'b1), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(32'd0), .i_rx_timestamp_can(32'd0), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(1'b0), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_pwr_silent(1'b0), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1), .i_tx_point(tx_point),
    .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(tx_frame_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(1'b0), .i_tt_ref_frame_can('0),
    .o_can_tx(can_tx), .o_tx_result_valid(res_valid), .o_tx_result_success(res_ok),
    .o_tx_result_err(res_err), .o_evt_ack_err(ack_err_ev), .o_evt_form_err(form_err_ev),
    .o_evt_stuff_err(stuff_err_ev), .o_evt_tx_bit_err_flag(tx_bit_err_ev),
    .o_evt_tx_err_count(tx_err_cnt_ev), .o_err_start(err_start));

  // Bit clock: transmit point at clock 0 of each bit, sample point at clock 5.
  int c = 0;
  int k = -1;
  logic ackdrive;
  logic bus;
  assign ackdrive = (k >= 0 && k < 8) ? ack_mask[k] : 1'b0;
  assign bus = can_tx & ~ackdrive;
  localparam logic [4:0] ST_CRC_DEL = 5'd19;
  localparam logic [4:0] ST_SOF = 5'd2;

  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) begin
      c <= 0; k <= -1;
    end else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) begin
        tx_point <= 1'b1;
        if (dut.reg_fsm_bsp_current_state == ST_CRC_DEL) k <= 0;
        else if (dut.reg_fsm_bsp_current_state == ST_SOF) k <= -1;
        else if (k >= 0) k <= k + 1;
      end
      if (c == 4) begin sample <= 1'b1; sample_val <= bus; end
    end
  end


  logic [4:0] st_prev = '0;
  always @(posedge clk) if (dut.reg_fsm_bsp_current_state !== st_prev) begin
    st_prev <= dut.reg_fsm_bsp_current_state;
    if (`DBG) $display("t=%0t state %0d idx=%0d can_tx=%b", $time, dut.reg_fsm_bsp_current_state, dut.reg_field_idx, can_tx);
  end

  // sticky observations
  logic s_ok, s_err, s_ack, s_form, s_stuff, s_txbit, s_errcnt, s_start;
  always @(posedge clk) begin
    if (res_valid && res_ok) s_ok <= 1;
    if (res_valid && res_err) s_err <= 1;
    if (ack_err_ev) s_ack <= 1;
    if (form_err_ev) s_form <= 1;
    if (stuff_err_ev) s_stuff <= 1;
    if (tx_bit_err_ev) s_txbit <= 1;
    if (tx_err_cnt_ev) s_errcnt <= 1;
    if (err_start) s_start <= 1;
  end

  int errors = 0;
  task automatic run(input string name, input logic [7:0] mask, input logic is_niso,
                     input logic exp_ok, input logic exp_ack, input logic exp_form);
    int guard = 0;
    rst_n = 0; ack_mask = mask; niso = is_niso; tx_frame_valid = 0;
    s_ok = 0; s_err = 0; s_ack = 0; s_form = 0; s_stuff = 0; s_txbit = 0; s_errcnt = 0; s_start = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (BIT_CLKS * 14) @(posedge clk);          // bus integration: more than 11 recessive bits
    // FD base frame, id 0x123, FDF=1, BRS=0, DLC=2, data A5 5A
    tx_frame = '0;
    tx_frame[28:18] = 11'h123;
    tx_frame[53] = 1'b1;
    tx_frame[51:48] = 4'd2;
    tx_frame[135:128] = 8'hA5;
    tx_frame[143:136] = 8'h5A;
    tx_frame_valid = 1;
    while (!frame_ready && guard < 1000) begin @(posedge clk); guard++; end
    @(posedge clk); tx_frame_valid = 0;
    guard = 0;
    while (!(s_ok || s_err) && guard < 20000) begin @(posedge clk); guard++; end
    repeat (BIT_CLKS * 4) @(posedge clk);
    begin
      logic pass;
      pass = (s_ok === exp_ok) && (s_ack === exp_ack) && (s_form === exp_form);
      if (exp_ok) pass = pass && !s_start && !s_errcnt && !s_stuff && !s_txbit;
      $display("%s %s: success=%0d ack_err=%0d form_err=%0d tx_bit_err=%0d err_start=%0d guard=%0d",
               pass ? "PASS" : "FAIL", name, s_ok, s_ack, s_form, s_txbit, s_start, guard);
      if (!pass) errors++;
    end
  endtask

  initial begin
    //  name                               mask   niso ok ack form
    run("ISO ACK on time (k=1)           ", 8'b0000_0010, 0, 1, 0, 0);
    `ifdef ONLY_FIRST
    $finish;
    `endif
    run("ISO ACK late by one bit (k=2)   ", 8'b0000_0100, 0, 1, 0, 0);
    run("ISO ACK two bits long (k=1,2)   ", 8'b0000_0110, 0, 1, 0, 0);
    run("ISO ACK late and two bits (k=2,3)", 8'b0000_1100, 0, 1, 0, 0);
    run("ISO no ACK                      ", 8'b0000_0000, 0, 0, 1, 0);
    run("ISO ACK three bits (k=1,2,3)    ", 8'b0000_1110, 0, 0, 0, 1);
    run("non-ISO ACK on time (k=1)       ", 8'b0000_0010, 1, 1, 0, 0);
    run("non-ISO ACK late (k=2)          ", 8'b0000_0100, 1, 0, 1, 0);
    run("non-ISO ACK two bits (k=1,2)    ", 8'b0000_0110, 1, 0, 0, 1);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

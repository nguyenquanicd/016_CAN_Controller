`timescale 1ns/1ps
// Frame co-simulation of m_canfd_bsp against the independent model verification/model/can_frame_model.py.
// MODE 0: the BSP transmits each vector; the bus bits (own bit AND a dominant ACK) must equal the model.
// MODE 1: the testbench drives each vector as a bus and the BSP receives it; the bus (including the ACK the
//         BSP sends) must equal the model and the received frame must equal the vector.
// One bit lasts BIT_CLKS clocks; the sample point is at clock 4. +VECTORS=<file> selects the vector file.
module tb_bsp_frame_cosim;
  parameter int MODE = 0;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic tx_frame_valid = 0;
  logic [W-1:0] tx_frame = '0;
  logic can_tx, frame_ready, res_valid, res_ok;
  logic rx_valid;
  logic [W-1:0] rx_frame;
  logic ack_err_ev, form_err_ev, stuff_err_ev, tx_bit_err_ev, err_start, crc_err_ev;

  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfd_ctrl_niso(1'b0),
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
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame),
    .o_can_tx(can_tx), .o_tx_result_valid(res_valid), .o_tx_result_success(res_ok),
    .o_evt_ack_err(ack_err_ev), .o_evt_form_err(form_err_ev), .o_evt_stuff_err(stuff_err_ev),
    .o_evt_crc_err(crc_err_ev), .o_evt_tx_bit_err_flag(tx_bit_err_ev), .o_err_start(err_start));

  // ---- bit clock ----
  int c = 0;
  logic [7:0] bitbuf [0:2047];      // expected wire bits with the ACK, one per entry
  logic [7:0] drvbuf [0:2047];      // bits the testbench drives in MODE 1 (ACK slot recessive)
  int nbits = 0, ack_pos = 0;
  int cap_idx = 0;                  // index of the bit being captured
  logic cap_on = 0;
  logic [7:0] got [0:2047];
  int drv_idx = -1;                 // MODE 1: index of the bit being driven, -1 = idle
  logic drive_bit, bus;

  assign drive_bit = (MODE == 1 && drv_idx >= 0 && drv_idx < nbits) ? drvbuf[drv_idx][0] : 1'b1;
  logic ackdrive;
  assign ackdrive = (MODE == 0 && cap_on && cap_idx == ack_pos);
  assign bus = can_tx & ~ackdrive & drive_bit;

  localparam logic [4:0] ST_SOF = 5'd2;
  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) begin
      c <= 0;
    end else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) begin
        tx_point <= 1'b1;
        if (drv_idx >= 0) drv_idx <= drv_idx + 1;
      end
      if (c == 4) begin
        sample <= 1'b1; sample_val <= bus;
        if (!cap_on && ((MODE == 0 && dut.reg_fsm_bsp_current_state == ST_SOF) || (MODE == 1 && !bus && drv_idx >= 0))) begin
          cap_on <= 1; got[0] <= {7'd0, bus}; cap_idx <= 1;
        end else if (cap_on && cap_idx < nbits) begin
          got[cap_idx] <= {7'd0, bus}; cap_idx <= cap_idx + 1;
        end
      end
    end
  end

  int trace_n = 0, trace_from = 0;
  int trace_frame = 0;
  initial begin
    if (!$value$plusargs("TRACEFROM=%d", trace_from)) trace_from = 0;
    if (!$value$plusargs("TRACEFRAME=%d", trace_frame)) trace_frame = 0;
  end
  int errors = 0, frames = 0;
  always @(posedge clk) if (sample && $test$plusargs("TRACE") && trace_n < 16 && (trace_frame == 0 || frames == trace_frame) && (drv_idx >= trace_from || (cap_on && cap_idx >= trace_from))) begin
    trace_n <= trace_n + 1;
    $display("  t=%0t drv=%0d cap=%0d state=%0d idx=%0d bus=%b can_tx=%b stuff=%b form=%b crc=%b dlc=%0d len=%0d rtr=%bbitv=%b rxbit=%b crc17=%b good=%b bad=%b", $time, drv_idx, cap_idx, dut.reg_fsm_bsp_current_state, dut.reg_field_idx, bus, can_tx, stuff_err_ev, form_err_ev, crc_err_ev, dut.reg_rx_dlc, dut.reg_data_len, dut.reg_rx_rtr, dut.w_rx_bit_valid, dut.w_rx_bit, dut.w_crc17, dut.reg_frame_good, dut.reg_crc_bad);
  end

  // sticky observations
  logic s_ok, s_rx, s_err;
  logic [W-1:0] rx_snap;
  always @(posedge clk) begin
    if (res_valid && res_ok) s_ok <= 1;
    if (rx_valid) begin s_rx <= 1; rx_snap <= rx_frame; end
    if (ack_err_ev || form_err_ev || stuff_err_ev || crc_err_ev || tx_bit_err_ev || err_start) s_err <= 1;
  end

  function automatic logic [7:0] hexbyte(input string s, input int k);
    logic [7:0] v; byte ch; v = 0;
    for (int j = 0; j < 2; j++) begin
      ch = s.getc(2 * k + j);
      v = v << 4;
      if (ch >= "0" && ch <= "9") v = v | (ch - "0");
      else v = v | (ch - "a" + 10);
    end
    return v;
  endfunction

  initial begin
    string vecfile;
    int fd, n;
    int fmt_fd, ext, rtr, dlc, brs, guard;
    logic [31:0] idb;
    string data, w_ack, w_no;
    logic [W-1:0] exp_payload;
    int nbytes;
    if (!$value$plusargs("VECTORS=%s", vecfile)) vecfile = "vectors.txt";
    fd = $fopen(vecfile, "r");
    if (fd == 0) begin $display("FAIL cannot open %s", vecfile); $finish; end
    while (!$feof(fd)) begin
      n = $fscanf(fd, "%d %d %h %d %d %d %s %s %s\n", fmt_fd, ext, idb, rtr, dlc, brs, data, w_ack, w_no);
      if (n != 9) break;
      frames++;
      nbits = w_ack.len();
      ack_pos = nbits - 9;
      for (int i = 0; i < nbits; i++) begin
        bitbuf[i] = (w_ack.getc(i) == "1") ? 8'd1 : 8'd0;
        drvbuf[i] = (w_no.getc(i) == "1") ? 8'd1 : 8'd0;
      end
      nbytes = (data == "-") ? 0 : data.len() / 2;
      exp_payload = '0;
      for (int k = 0; k < nbytes; k++) exp_payload[8*k +: 8] = hexbyte(data, k);
      // reset, bus integration
      rst_n = 0; cap_on = 0; cap_idx = 0; drv_idx = -1; tx_frame_valid = 0;
      s_ok = 0; s_rx = 0; s_err = 0;
      repeat (4) @(posedge clk);
      rst_n = 1;
      repeat (BIT_CLKS * 14) @(posedge clk);
      if (MODE == 0) begin
        tx_frame = '0;
        tx_frame[30:0] = {ext[0], rtr[0], idb[28:0]};
        tx_frame[53] = fmt_fd[0]; tx_frame[52] = brs[0]; tx_frame[51:48] = dlc[3:0];
        tx_frame[W-1:128] = exp_payload[W-129:0];
        tx_frame_valid = 1;
        guard = 0;
        while (!frame_ready && guard < 1000) begin @(posedge clk); guard++; end
        @(posedge clk); tx_frame_valid = 0;
        guard = 0;
        while (!(s_ok || s_err) && guard < 40000) begin @(posedge clk); guard++; end
      end else begin
        while (c != BIT_CLKS - 1) @(posedge clk);
        @(posedge clk); drv_idx = 0;
        guard = 0;
        while (!(s_rx || s_err) && guard < 40000) begin @(posedge clk); guard++; end
      end
      repeat (BIT_CLKS * 4) @(posedge clk);
      begin
        int first_diff = -1;
        logic ok;
        ok = 1;
        for (int i = 0; i < nbits; i++)
          if (got[i][0] !== bitbuf[i][0] && first_diff < 0) first_diff = i;
        if (first_diff >= 0 || cap_idx != nbits) ok = 0;
        if (MODE == 0 && !s_ok) ok = 0;
        if (MODE == 1) begin
          if (!s_rx) ok = 0;
          else begin
            if (rx_snap[28:0] !== idb[28:0] || rx_snap[30] !== ext[0] || rx_snap[29] !== rtr[0]) ok = 0;
            if (rx_snap[32+21] !== fmt_fd[0] || rx_snap[32+19:32+16] !== dlc[3:0]) ok = 0;
            if (fmt_fd != 0 && rx_snap[32+20] !== brs[0]) ok = 0;
            for (int k = 0; k < nbytes; k++)
              if (rx_snap[128 + 8*k +: 8] !== exp_payload[8*k +: 8]) ok = 0;
          end
        end
        if (s_err) ok = 0;
        if (!ok) begin
          errors++;
          if ($test$plusargs("DBG") && errors <= 2) begin
            string se, sg;
            se = ""; sg = "";
            for (int i = 0; i < nbits && i < 60; i++) begin
              se = {se, bitbuf[i][0] ? "1" : "0"};
              sg = {sg, (i < cap_idx) ? (got[i][0] ? "1" : "0") : "-"};
            end
            $display("  expected %s", se);
            $display("  got      %s", sg);
          end
          $display("FAIL frame %0d (fd=%0d ext=%0d id=%h dlc=%0d): %0d of %0d bits captured, first mismatch at bit %0d, ok=%0d rx=%0d err=%0d",
                   frames, fmt_fd, ext, idb, dlc, cap_idx, nbits, first_diff, s_ok, s_rx, s_err);
        end
      end
    end
    $display("%s MODE=%0d: %0d frames, %0d failures", errors == 0 ? "PASS" : "FAIL", MODE, frames, errors);
    $finish;
  end
endmodule

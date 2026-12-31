`timescale 1ns/1ps
// TEST-061 (BUG-603 of the implementation review 2026-12-21): the wake-up frame filter m_canfd_pn, fed by the silent
// frame engine m_canfd_bsp of a sleeping node (i_pwr_silent = 1, DEC-138), against the model can_pn_model.py
// (cmpvectors): random filters (1 to 8 on), base and extended frames, DLC 0 to 15, data masks longer than the frame,
// CRC errors, stuff errors and frames with a recessive FDF/r0 bit. Expected: the same first matching filter index or no
// wake-up. Cases marked swap offer the next case's filters while the frame is on the bus: they must not be taken before
// the bus is idle (REQ-PN-003, 10.15.6 "run-time change"). Bus model as tb_bsp_b1.sv (8 clocks per bit).
module tb_bsp_pn_cmp;
  localparam int BIT_CLKS = 8;
  localparam int NF = 8;
  localparam int W = 32 * (4 + 64 / 4);

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  int sbase = 1 << 30, snb = 0;
  logic sbuf [0:4095];
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  int c = 0, bitno = 0;
  logic stim, bus;
  assign stim = (bitno >= sbase && bitno < sbase + snb) ? sbuf[bitno - sbase] : 1'b1;

  // ---- frame engine (silent) ----
  logic can_tx, rx_valid, bus_idle, frame_active;
  logic [W-1:0] rx_frame;
  logic f_start, f_abort, id_v, id_b, ide_v, ide_b, rtr_v, rtr_b, fdf_v, fdf_b, dlc_v, dlc_b, dat_v, dat_b;
  logic crc_delim, crc_ok, stuff_ok;
  logic [4:0] id_i;
  logic [1:0] dlc_i;
  logic [5:0] dat_i;
  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_pwr_silent(1'b1), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1), .i_cfd_ctrl_rest(1'b0),
    .i_cfd_ctrl_lbk_int(1'b0), .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b0), .i_cfd_ctrl_tdc_ena(1'b0),
    .i_cfd_ctrl_ovl_en(1'b0), .i_cfd_dom_cfg_dom_lim(8'd0), .i_tx_permit(1'b1), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(32'd0), .i_rx_timestamp_can(32'd0), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(1'b0), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0),
    .i_tx_point(tx_point), .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(1'b0), .i_tx_frame_can('0),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(), .i_tt_ref_frame_valid_can(1'b0), .i_tt_ref_frame_can('0),
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame),
    .o_rx_frame_start(f_start), .o_rx_frame_abort(f_abort), .o_rx_id_bit_valid(id_v), .o_rx_id_bit(id_b),
    .o_rx_id_bit_idx(id_i), .o_rx_ide_valid(ide_v), .o_rx_ide(ide_b), .o_rx_rtr_valid(rtr_v), .o_rx_rtr(rtr_b),
    .o_rx_fdf_valid(fdf_v), .o_rx_fdf(fdf_b), .o_rx_dlc_bit_valid(dlc_v), .o_rx_dlc_bit(dlc_b),
    .o_rx_dlc_bit_idx(dlc_i), .o_rx_data_bit_valid(dat_v), .o_rx_data_bit(dat_b), .o_rx_data_bit_idx(dat_i),
    .o_rx_crc_delim(crc_delim), .o_rx_crc_ok(crc_ok), .o_rx_stuff_ok(stuff_ok),
    .o_can_tx(can_tx), .o_frame_active(frame_active), .o_bus_idle(bus_idle));

  // ---- wake-up frame filter ----
  logic cfg_valid = 0, cfg_ready, pn_active, wake;
  logic [3:0] wake_idx;
  logic [NF-1:0] f_on = '0, f_xtd = '0, f_dlc_en = '0;
  logic [NF-1:0][28:0] f_id = '0, f_idm = '0;
  logic [NF-1:0][3:0] f_dlc = '0;
  logic [NF-1:0][31:0] f_d0 = '0, f_d1 = '0, f_dm0 = '0, f_dm1 = '0;
  m_canfd_pn #(.PARA_CANFD_PN_NUM(32'(NF))) pn (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_sleep_active(1'b1), .i_pn_on(1'b1), .i_bus_idle(bus_idle),
    .o_pn_active(pn_active), .i_pnf_cfg_valid(cfg_valid), .o_pnf_cfg_ready(cfg_ready),
    .i_pnf_cfg_on(f_on), .i_pnf_cfg_xtd(f_xtd), .i_pnf_cfg_id(f_id), .i_pnf_cfg_idm(f_idm),
    .i_pnf_cfg_dlc_en(f_dlc_en), .i_pnf_cfg_dlc(f_dlc), .i_pnf_cfg_d0(f_d0), .i_pnf_cfg_d1(f_d1),
    .i_pnf_cfg_dm0(f_dm0), .i_pnf_cfg_dm1(f_dm1),
    .i_rx_frame_start(f_start), .i_rx_abort(f_abort), .i_rx_id_bit_valid(id_v), .i_rx_id_bit(id_b),
    .i_rx_id_bit_idx(id_i), .i_rx_ide_valid(ide_v), .i_rx_ide(ide_b), .i_rx_rtr_valid(rtr_v), .i_rx_rtr(rtr_b),
    .i_rx_fdf_valid(fdf_v), .i_rx_fdf(fdf_b), .i_rx_dlc_bit_valid(dlc_v), .i_rx_dlc_bit(dlc_b),
    .i_rx_dlc_bit_idx(dlc_i), .i_rx_data_bit_valid(dat_v), .i_rx_data_bit(dat_b), .i_rx_data_bit_idx(dat_i),
    .i_rx_crc_delim(crc_delim), .i_rx_crc_ok(crc_ok), .i_rx_stuff_ok(stuff_ok),
    .o_pn_wake_frame(wake), .o_pn_wake_idx(wake_idx));

  assign bus = can_tx & stim;
  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) begin
      c <= 0; bitno <= 0;
    end else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) begin tx_point <= 1'b1; bitno <= bitno + 1; end
      if (c == 4) begin sample <= 1'b1; sample_val <= bus; end
    end
  end

  int n_wake = 0, n_dom = 0, n_acc_busy = 0;
  logic [3:0] last_idx = 0;
  logic clr = 0;
  always @(posedge clk) begin
    if (wake) begin n_wake <= n_wake + 1; last_idx <= wake_idx; end
    if (sample && !can_tx) n_dom <= n_dom + 1;
    if (cfg_valid && cfg_ready && (frame_active || !bus_idle)) n_acc_busy <= n_acc_busy + 1;
    if (clr) n_wake <= 0;
  end

  // filters read from the vectors: [0] current case, [1] next case (swap)
  typedef struct packed {
    logic on, xtd, dlc_en; logic [28:0] id, idm; logic [3:0] dlc; logic [31:0] d0, d1, dm0, dm1;
  } filt_t;
  filt_t cur [NF], nxt [NF];

  task automatic apply(input filt_t fs [NF]);
    for (int i = 0; i < NF; i++) begin
      f_on[i] = fs[i].on; f_xtd[i] = fs[i].xtd; f_dlc_en[i] = fs[i].dlc_en; f_id[i] = fs[i].id; f_idm[i] = fs[i].idm;
      f_dlc[i] = fs[i].dlc; f_d0[i] = fs[i].d0; f_d1[i] = fs[i].d1; f_dm0[i] = fs[i].dm0; f_dm1[i] = fs[i].dm1;
    end
  endtask

  int errors = 0, n_cases = 0, n_match = 0, n_swap = 0;

  initial begin
    string path, tag, wbits, why;
    int fd, rc, k, swap, exp_idx, v[10];
    if (!$value$plusargs("VECTORS=%s", path)) begin $display("TB FAIL no +VECTORS"); $finish; end
    fd = $fopen(path, "r");
    if (fd == 0) begin $display("TB FAIL cannot open %s", path); $finish; end
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (BIT_CLKS * 14) @(posedge clk);
    forever begin
      rc = $fscanf(fd, "%s", tag);
      if (rc != 1 || tag == "E") break;
      rc = $fscanf(fd, "%d %d", k, swap);
      for (int i = 0; i < NF; i++) begin
        rc = $fscanf(fd, "%s %h %h %h %h %h %h %h %h %h %h", tag, v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9]);
        cur[i] = {v[0][0], v[1][0], v[4][0], 29'(v[2]), 29'(v[3]), 4'(v[5]), 32'(v[6]), 32'(v[7]), 32'(v[8]), 32'(v[9])};
      end
      rc = $fscanf(fd, "%s %s", tag, wbits);
      rc = $fscanf(fd, "%s %d %s", tag, exp_idx, why);
      // load the filters of this case at bus idle (a swap case of the previous frame may have done it already)
      while (!(bus_idle && !frame_active)) @(posedge clk);
      apply(cur);
      cfg_valid = 1;
      do @(posedge clk); while (!cfg_ready);
      @(negedge clk); cfg_valid = 0;
      clr = 1; @(negedge clk); clr = 0;
      while (c != 0) @(posedge clk);
      snb = wbits.len();
      for (int i = 0; i < snb; i++) sbuf[i] = (wbits.getc(i) == "1");
      sbase = bitno + 1;
      if (swap) begin
        // offer other filters while the frame is on the bus: all off (they must wait for the bus idle)
        n_swap++;
        while (bitno < sbase + 3) @(posedge clk);
        for (int i = 0; i < NF; i++) nxt[i] = '0;
        apply(nxt);
        cfg_valid = 1;
        while (bitno < sbase + snb) @(posedge clk);
        while (!cfg_ready) @(posedge clk);
        @(negedge clk); cfg_valid = 0;
      end
      while (bitno < sbase + snb + 6) @(posedge clk);
      n_cases++;
      if (exp_idx >= 0) n_match++;
      if ((n_wake != ((exp_idx >= 0) ? 1 : 0)) || ((exp_idx >= 0) && (int'(last_idx) != exp_idx))) begin
        errors++;
        if (errors <= 10)
          $display("FAIL case %0d (%s, swap %0d): wake-ups %0d idx %0d, model idx %0d", k, why, swap, n_wake, last_idx, exp_idx);
      end
    end
    $fclose(fd);
    if (n_dom != 0) begin errors++; $display("FAIL the silent engine drove %0d dominant bits", n_dom); end
    if (n_acc_busy != 0) begin errors++; $display("FAIL %0d filter updates were taken while a frame was on the bus", n_acc_busy); end
    $display("cases %0d (model matches %0d, swaps during a frame %0d)", n_cases, n_match, n_swap);
    $display("TB %s (%0d mismatches)", (errors == 0 && n_cases > 100) ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

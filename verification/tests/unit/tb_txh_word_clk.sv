`timescale 1ns/1ps
// Unit test TEST-141: BUS clocks for one message RAM word of the Tx handler (m_canfd_txh + m_canfd_mram).
// Expected values, only from HDS 10.12.2, 10.12.5, PERF-003 and DEC-191 (1):
//   C1  one word costs 3 + W clocks: header words of the cache fill, start of word to start of word
//   C2  the cache fill of one buffer takes 2 x (3 + W) clocks, then the entry is valid
//   C3  one data word of the element fetch costs 3 + W clocks; 16 words take 16 x (3 + W) up to the offer of the frame
//   C4  N uncached buffers that are requested together take N x 2 x (3 + W) + N - 1 clocks (N = 8 and 24): the handler passes its
//       idle state for one clock between two buffers (formula corrected 2026-12-30; before: N x 2 x (3 + W))
//   C5  the three Tx event words add 3 x (3 + W) clocks between the result and the next offer
//   C6  32 buffers, 18 words: result to next offer <= 32 + 18 x (3 + W) + 12
//   C7  the data of the frame is right, so the counted words are the words of the element
// W is the number of wait states: the RAM acknowledges in clock W + 1 of its request (10.12.5: "the RAM access (W + 1 clocks)").
// +K=<n> replaces the constant 3 in the expected values (proof that the checks can fail).
module tb_txh_word_clk;
  parameter integer PIPE = 0;
  localparam integer LPARA_FRAME_W = 640;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, K = 3, W = 0;
  longint cyc = 0;
  logic        cdc_ready, srst_req, srst_busy;
  logic [2:0]  esz;
  logic [5:0]  ded_num, txe_num;
  logic [15:0] txb_start, txe_start;
  logic [31:0] req, done_r;
  logic        permit, frame_ready, res_valid, res_success;
  logic        ram_req, ram_we, ram_ack;
  logic [31:0] ram_addr, ram_wdata, ram_rdata;
  logic        frame_valid, result_ready, idle, req_we, done_we, evt_lost;
  logic [LPARA_FRAME_W-1:0] frame;
  logic [31:0] req_wd, done_wd;
  logic        x_req, x_we, x_ack;
  logic [13:0] x_addr;
  logic [31:0] x_wdata, x_rdata;
  logic [31:0] mem [0:16383];

  // RAM model: acknowledge in clock W + 1 of the request
  int wcnt = 0;
  assign x_ack = x_req && (wcnt == W);
  assign x_rdata = x_ack ? mem[x_addr] : 32'hDEAD_BEEF;
  always @(posedge clk) begin
    wcnt <= (x_req && !x_ack) ? wcnt + 1 : 0;
    if (x_ack && x_we) mem[x_addr] <= x_wdata;
    if (rst_n && req_we) req <= req_wd;
    if (rst_n && done_we) done_r <= done_wd;
  end

  m_canfd_mram #(.PARA_CANFD_MRAM_AW(14)) u_mram (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n),
    .i_rx_req(1'b0), .i_rx_we(1'b0), .i_rx_addr(32'd0), .i_rx_wdata(32'd0),
    .o_rx_ack(), .o_rx_rdata(), .o_rx_err(), .o_rx_err_cor(), .o_rx_err_unc(),
    .i_tx_req(ram_req), .i_tx_we(ram_we), .i_tx_addr(ram_addr), .i_tx_wdata(ram_wdata),
    .o_tx_ack(ram_ack), .o_tx_rdata(ram_rdata), .o_tx_err(), .o_tx_err_cor(), .o_tx_err_unc(),
    .i_tt_req(1'b0), .i_tt_we(1'b0), .i_tt_addr(32'd0), .i_tt_wdata(32'd0),
    .o_tt_ack(), .o_tt_rdata(), .o_tt_err(), .o_tt_err_cor(), .o_tt_err_unc(),
    .o_mram_req(x_req), .o_mram_we(x_we), .o_mram_addr(x_addr), .o_mram_wdata(x_wdata), .o_mram_be(),
    .i_mram_ack(x_ack), .i_mram_rdata(x_rdata), .i_mram_err_cor(1'b0), .i_mram_err_unc(1'b0),
    .i_wdt_en(1'b0), .i_wdt_auto_en(1'b0), .i_wdt_limit(16'd0),
    .o_ram_flt_event(), .o_ram_wdt_event(), .o_ecc_cor_event(), .o_ecc_unc_event(), .o_tx_fetch_timeout(),
    .o_e2e_event_bus(), .o_fault_addr());

  m_canfd_txh #(.PARA_CANFD_TXBUF_MAX(32), .PARA_CANFD_TXH_PIPE_STAGES(PIPE)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(cdc_ready), .i_srst_req_bus(srst_req),
    .i_srst_busy_bus(srst_busy), .i_cfd_esz_txb_dsz(esz), .i_cfd_txb_cfg_qmode(1'b0),
    .i_cfd_txb_cfg_fifo_num(6'd0), .i_cfd_txb_cfg_ded_num(ded_num), .i_cfd_txb_cfg_start(txb_start),
    .i_cfd_txe_cfg_mm16(1'b0), .i_cfd_txe_cfg_wm(6'd0), .i_cfd_txe_cfg_num(txe_num),
    .i_cfd_txe_cfg_start(txe_start), .i_cfd_txb_req_req(req), .i_cfd_ttb_per_per(32'd0),
    .i_cfd_txb_cancel_creq(32'd0), .i_cfd_txb_trtx_conf(32'd0), .i_cfd_txb_done_done(done_r),
    .i_cfd_txb_cdone_cdn(32'd0), .i_cfd_txb_fail_fail(32'd0), .i_cfd_txb_ie_done_ie(32'd0),
    .i_cfd_txb_cie_canc_ie(32'd0), .i_cfd_txr_cfg_retry_max(8'd0), .i_cfd_txp_cfg_exp_en(1'b0),
    .i_cfd_txp_cfg_prio_mode(1'b0), .i_cfd_ctrl_dar(1'b0), .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_mon(1'b0),
    .i_cfd_ctrl_rest(1'b0), .i_cfd_sts_bus_off(1'b0), .i_tx_permit(permit),
    .i_tx_frame_ready_bus(frame_ready), .i_tx_result_valid(res_valid), .i_tx_result_success(res_success),
    .i_tx_result_cancel(1'b0), .i_tx_result_err(1'b0), .i_tx_result_arb_lost(1'b0),
    .i_tx_result_timestamp(32'h1234_5678), .i_tx_result_trigger_valid(1'b0), .i_tx_result_trigger_buf(6'd0),
    .i_tx_result_trigger_started(1'b0), .i_tx_result_trigger_expired(1'b0),
    .i_tt_trigger_valid_bus(1'b0), .o_tt_trigger_ready_bus(), .i_tt_trigger_buf_bus(6'd0),
    .i_tt_trigger_merged_bus(1'b0), .i_tt_trigger_window_seq_bus(32'd0), .i_tt_window_seq_bus(32'd0),
    .i_tt_window_seq_valid_bus(1'b0), .i_tt_mode_act_bus(1'b0),
    .i_cfd_txe_ack_ack_go(1'b0), .i_cfd_txe_ack_ack_idx(6'd0),
    .i_tx_ram_ack(ram_ack), .i_tx_ram_rdata(ram_rdata), .i_tx_ram_err(1'b0),
    .o_tx_frame_valid_bus(frame_valid), .o_tx_frame_bus(frame), .o_tx_result_ready_bus(result_ready),
    .o_idle_bus(idle), .o_tx_trigger_tag_valid_bus(), .o_tx_trigger_buf_bus(), .o_tx_trigger_window_seq_bus(),
    .o_tx_ram_req(ram_req), .o_tx_ram_we(ram_we), .o_tx_ram_addr(ram_addr), .o_tx_ram_wdata(ram_wdata),
    .o_req_hw_we(req_we), .o_req_hw_wdata(req_wd), .o_cancel_hw_we(), .o_cancel_hw_wdata(),
    .o_confirm_hw_we(), .o_confirm_hw_wdata(), .o_done_hw_we(done_we),
    .o_done_hw_wdata(done_wd), .o_cdone_hw_we(), .o_cdone_hw_wdata(), .o_fail_hw_we(),
    .o_fail_hw_wdata(), .o_cfd_txb_dreq_data_req(), .o_cfd_txf_sts_full(), .o_cfd_txf_sts_pidx(),
    .o_cfd_txf_sts_gidx(), .o_cfd_txf_sts_free(), .o_cfd_txe_sts_full(), .o_cfd_txe_sts_pidx(),
    .o_cfd_txe_sts_gidx(), .o_cfd_txe_sts_fill(), .o_txe_ack_hw_we(),
    .o_txe_ack_hw_wdata(), .o_evt_tx_done(), .o_evt_tx_can(), .o_evt_txe_new(),
    .o_evt_txe_watermark(), .o_evt_txe_full(), .o_evt_txe_lost(evt_lost), .o_evt_ram_flt(),
    .o_tx_fault_addr(), .o_ttb_miss_set_bus());

  // ---- observer: clock number of the start of every word at the client port and at the RAM port
  longint ws[$], xs[$];
  logic [31:0] wa[$];
  logic pr = 0, xpr = 0;
  logic [31:0] pa = 0;
  longint t_idle_rise = 0, t_fv_rise = 0;
  logic pi = 0, pf = 0;
  always @(posedge clk) begin
    cyc <= cyc + 1;
    pr <= ram_req; pa <= ram_addr; xpr <= x_req; pi <= idle; pf <= frame_valid;
    if (ram_req && (!pr || pa != ram_addr)) begin ws.push_back(cyc); wa.push_back(ram_addr); end
    if (x_req && !xpr) xs.push_back(cyc);
    if (idle && !pi) t_idle_rise = cyc;
    if (frame_valid && !pf) t_fv_rise = cyc;
  end
  task automatic chk(input bit ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL [W=%0d] %s", W, what); end
  endtask
  task automatic eq(input longint got, input longint exp, input string what);
    chk(got == exp, $sformatf("%s: %0d clocks, expected %0d", what, got, exp));
  endtask
  task automatic tick(input int n = 1); repeat (n) @(posedge clk); #1; endtask
  task automatic flush; ws.delete(); wa.delete(); xs.delete(); endtask
  // idle for 6 clocks: the handler passes its idle state for one clock between two cache fills
  task automatic wait_idle(input int max); int n, q; n = 0; q = 0; while (q < 6 && n < max) begin tick(); n++; q = idle ? q + 1 : 0; end chk(n < max, "handler does not return to idle"); endtask
  task automatic wait_fv; int n; n = 0; while (!frame_valid && n < 2000) begin tick(); n++; end chk(n < 2000, "no frame offered"); tick(); endtask
  task automatic result_ok(output longint t);
    frame_ready = 1; tick(); frame_ready = 0;
    while (!result_ready) tick();
    res_valid = 1; res_success = 1; t = cyc; tick(); res_valid = 0; res_success = 0;
  endtask
  task automatic elem(input int b, input bit efc);
    mem[256 + 18*b] = 32'(16 + b) << 18;
    mem[257 + 18*b] = {8'd0, efc, 1'b0, 1'b1, 1'b0, 4'd15, 16'(b)};       // FD frame, DLC 15 = 64 bytes
    for (int i = 0; i < 16; i++) mem[258 + 18*b + i] = 32'hA500_0000 + 32'(b * 256 + i);
  endtask
  longint t0, tr, dref, n;
  int cache_raw[8], fetch_raw[8], n8_raw[8], n32_raw[8], nxt_raw[8], evt_raw[8];

  initial begin
    void'($value$plusargs("K=%d", K));
    cdc_ready = 1; srst_req = 0; srst_busy = 0; esz = 3'd7; ded_num = 6'd32; txe_num = 0; txb_start = 16'd256; txe_start = 16'd4000;
    req = 0; done_r = 0; permit = 0; frame_ready = 0; res_valid = 0; res_success = 0;
    for (int j = 0; j < 16384; j++) mem[j] = 0;
    for (int b = 0; b < 32; b++) elem(b, 0);
    tick(3); rst_n = 1; tick(3);
    for (W = 0; W < 8; W++) begin
      // C1, C2: one buffer
      flush(); req = 32'h1; wait_idle(200);
      chk(ws.size() == 2 && wa[0] == 256 && wa[1] == 257, $sformatf("C1: %0d words read for one cache entry, expected header words 0 and 1", ws.size()));
      eq(ws[1] - ws[0], K + W, "C1 cache word");
      eq(xs[1] - xs[0], K + W, "C1 cache word at the RAM port");
      eq(t_idle_rise - ws[0], 2 * (K + W), "C2 cache fill of one buffer");
      cache_raw[W] = int'(t_idle_rise - ws[0]);
      // C3: fetch of 16 data words
      flush(); permit = 1; wait_fv(); permit = 0;
      chk(ws.size() == 16, $sformatf("C3: %0d words fetched, expected 16", ws.size()));
      for (int i = 1; i < ws.size(); i++) begin
        eq(ws[i] - ws[i-1], K + W, $sformatf("C3 fetch word %0d", i));
        eq(xs[i] - xs[i-1], K + W, $sformatf("C3 fetch word %0d at the RAM port", i));
      end
      eq(t_fv_rise - ws[0], 16 * (K + W), "C3 fetch of 16 words");
      fetch_raw[W] = int'(t_fv_rise - ws[0]);
      for (int i = 0; i < 16; i++) chk(frame[128 + 32*i +: 32] == mem[258 + i], $sformatf("C7 data word %0d %h", i, frame[128 + 32*i +: 32]));
      result_ok(tr); wait_idle(200);
      // C4: N buffers requested together
      flush(); req = 32'h0000_00FF; wait_idle(2000);
      chk(ws.size() == 16, $sformatf("C4: %0d words read for 8 entries", ws.size()));
      n = t_idle_rise - ws[0]; n8_raw[W] = int'(n);
      eq(n, 8 * 2 * (K + W) + 7, "C4 cache fill of 8 buffers");
      flush(); req = 32'hFFFF_FFFF; wait_idle(4000);                       // 24 more buffers
      chk(ws.size() == 48, $sformatf("C4: %0d words read for 24 entries", ws.size()));
      n = t_idle_rise - ws[0]; n32_raw[W] = int'(n);
      eq(n, 24 * 2 * (K + W) + 23, "C4 cache fill of 24 buffers");
      // C6: all entries cached; result of buffer 0 to the offer of buffer 1
      permit = 1; wait_fv(); flush(); result_ok(tr); wait_fv(); permit = 0;
      dref = t_fv_rise - tr; nxt_raw[W] = int'(dref);
      chk(frame[31:0] == mem[256 + 18], $sformatf("C7 next frame word 0 %h", frame[31:0]));
      chk(dref <= 32 + 18 * (K + W) + 12, $sformatf("C6 result to next offer %0d clocks, limit %0d", dref, 32 + 18 * (K + W) + 12));
      chk(dref >= 16 * (3 + W), "C6 set-up: the next frame was not fetched after the result");
      // drop the rest, then C5: the same step with one Tx event
      result_ok(tr); wait_idle(4000);
      req = 0; tick(2); srst_req = 1; srst_busy = 1; tick(); srst_req = 0; tick(8); srst_busy = 0; tick(4);
      elem(0, 1); txe_num = 6'd8;
      flush(); req = 32'hFFFF_FFFF; wait_idle(4000);
      permit = 1; wait_fv(); flush(); result_ok(tr); wait_fv(); permit = 0;
      chk(ws.size() == 19 && wa[0] == 4000 && wa[1] == 4001 && wa[2] == 4002, $sformatf("C5: %0d words, first %0d: expected 3 event words and 16 data words", ws.size(), wa[0]));
      evt_raw[W] = int'(t_fv_rise - tr) - int'(dref);
      eq(t_fv_rise - tr - dref, 3 * (K + W), "C5 three event words");
      result_ok(tr); wait_idle(4000);
      elem(0, 0); txe_num = 0;
      req = 0; tick(2); srst_req = 1; srst_busy = 1; tick(); srst_req = 0; tick(8); srst_busy = 0; tick(4);
      $display("MEASURED W=%0d: cache of 1 buffer %0d, 16 data words %0d, 8 buffers %0d, 24 buffers %0d, event words +%0d, result to next offer %0d (limit %0d)",
               W, cache_raw[W], fetch_raw[W], n8_raw[W], n32_raw[W], evt_raw[W], nxt_raw[W], 32 + 18 * (3 + W) + 12);
    end
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL watchdog"); $finish; end
endmodule

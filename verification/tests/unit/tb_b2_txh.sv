`timescale 1ns/1ps
// Testcase  : tb_b2_txh (implementation review 2026-12-21, batch B2, bug-fix reproduction)
// Purpose   : directed checks of m_canfd_txh against HDS 10.12 / 10.13.3 / 10.10; one case per build (parameter CASE).
//   CASE 201  BUG-201 (PB-23)  Tx event FIFO fill = pidx - gidx when a software acknowledge of 3 entries coincides
//                              with the event push (HDS 10.12.5, REQ-MSG-008)
//   CASE 206  BUG-206 (PB-27)  TXBUF_MAX = 8: a request bit above the limit is cleared by the soft reset (HDS 10.10,
//                              REQ-MSG-020); run with TXBUF_MAX=8
//   CASE 207  BUG-207 (PB-28)  no Message RAM access for a buffer after its frame was sent; one cancel = one cdone and
//                              one tx_can (HDS 10.12.5 table, 10.12.9, SVA-018)
//   CASE 208  BUG-208 (PB-29)  a cancel written while the buffer has no request does not cancel a later request
//                              (HDS 10.12.9, CSR note on creq)
//   CASE 211  BUG-211 (PB-32)  base frame beats an extended frame with the same base identifier although bits [17:0]
//                              of its word 0 are not zero (HDS 10.12.3)
//   CASE 216  BUG-216 (F-40)   unused payload bytes of the last fetched word are zero in the frame record
//                              (REQ-MSG-021, section 9)
//   CASE 220  BUG-220          a periodic buffer (cfd_ttb_per) that was cancelled keeps no stale request clear: a later
//                              software request of it is kept and sent once after per is cleared (HDS 10.12.9, REQ-TT-009)
//   CASE 217  BUG-217 (F-72)   merged arbitrating window: the highest-priority pending buffer of the window is sent
//                              first (HDS 10.13.3)
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py b2_txh_<case>
module tb_b2_txh;
  parameter integer CASE = 201;
  parameter integer TXBUF_MAX = 32;
  localparam integer LPARA_FRAME_W = 640;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, cycles = 0;

  logic        cdc_ready, srst_req, srst_busy;
  logic [2:0]  esz_txb_dsz;
  logic        qmode;
  logic [5:0]  fifo_num, ded_num;
  logic [15:0] txb_start;
  logic        txe_mm16;
  logic [5:0]  txe_wm, txe_num;
  logic [15:0] txe_start;
  logic [31:0] req, per, creq, conf, done_r, cdn_r, fail_r, done_ie, canc_ie;
  logic [7:0]  retry_max;
  logic        exp_en, prio_mode, dar, init, mon, rest, bus_off, permit;
  logic        frame_ready;
  logic        res_valid, res_success, res_cancel, res_err, res_arb_lost;
  logic        tt_valid, tt_ready, tt_merged, tt_seq_valid, tt_mode;
  logic [5:0]  tt_buf;
  logic [31:0] tt_tseq, tt_seq;
  logic        txe_ack_go;
  logic [5:0]  txe_ack_idx;
  logic        ram_req, ram_we, ram_ack;
  logic [31:0] ram_addr, ram_wdata, ram_rdata;
  logic        frame_valid, result_ready, idle;
  logic [LPARA_FRAME_W-1:0] frame;
  logic        req_we, cancel_we, confirm_we, done_we, cdone_we, fail_we, txe_ack_we;
  logic [31:0] req_wd, cancel_wd, confirm_wd, done_wd, cdone_wd, fail_wd, dreq;
  logic        evt_done, evt_can, evt_new, evt_wm, evt_full, evt_lost, evt_flt;
  logic [5:0]  txe_pidx, txe_gidx, txe_fill;
  logic        txe_full;
  logic [31:0] miss_set, miss_acc;
  logic [31:0] mem [0:16383];

  assign ram_ack = ram_req;
  assign ram_rdata = mem[ram_addr[13:0]];
  always @(posedge clk) begin
    if (ram_req && ram_we) mem[ram_addr[13:0]] <= ram_wdata;
    // CSR model: the rwi fields take the hardware value when it is written (as m_vlsit_csr_canfd without a software write)
    if (rst_n && req_we) req <= req_wd;
    if (rst_n && cancel_we) creq <= cancel_wd;
    if (rst_n && confirm_we) conf <= confirm_wd;
    if (rst_n && done_we) done_r <= done_wd;
    if (rst_n && cdone_we) cdn_r <= cdone_wd;
    if (rst_n && fail_we) fail_r <= fail_wd;
    if (rst_n && txe_ack_we) txe_ack_go <= 1'b0;
    miss_acc <= miss_acc | miss_set;
  end

  m_canfd_txh #(.PARA_CANFD_TXBUF_MAX(TXBUF_MAX)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(cdc_ready), .i_srst_req_bus(srst_req),
    .i_srst_busy_bus(srst_busy), .i_cfd_esz_txb_dsz(esz_txb_dsz), .i_cfd_txb_cfg_qmode(qmode),
    .i_cfd_txb_cfg_fifo_num(fifo_num), .i_cfd_txb_cfg_ded_num(ded_num), .i_cfd_txb_cfg_start(txb_start),
    .i_cfd_txe_cfg_mm16(txe_mm16), .i_cfd_txe_cfg_wm(txe_wm), .i_cfd_txe_cfg_num(txe_num),
    .i_cfd_txe_cfg_start(txe_start), .i_cfd_txb_req_req(req), .i_cfd_ttb_per_per(per),
    .i_cfd_txb_cancel_creq(creq), .i_cfd_txb_trtx_conf(conf), .i_cfd_txb_done_done(done_r),
    .i_cfd_txb_cdone_cdn(cdn_r), .i_cfd_txb_fail_fail(fail_r), .i_cfd_txb_ie_done_ie(done_ie),
    .i_cfd_txb_cie_canc_ie(canc_ie), .i_cfd_txr_cfg_retry_max(retry_max), .i_cfd_txp_cfg_exp_en(exp_en),
    .i_cfd_txp_cfg_prio_mode(prio_mode), .i_cfd_ctrl_dar(dar), .i_cfd_ctrl_init(init), .i_cfd_ctrl_mon(mon),
    .i_cfd_ctrl_rest(rest), .i_cfd_sts_bus_off(bus_off), .i_tx_permit(permit),
    .i_tx_frame_ready_bus(frame_ready), .i_tx_result_valid(res_valid), .i_tx_result_success(res_success),
    .i_tx_result_cancel(res_cancel), .i_tx_result_err(res_err), .i_tx_result_arb_lost(res_arb_lost),
    .i_tx_result_timestamp(32'h1234_5678), .i_tx_result_trigger_valid(1'b0), .i_tx_result_trigger_buf(6'd0),
    .i_tx_result_trigger_started(1'b0), .i_tx_result_trigger_expired(1'b0),
    .i_tt_trigger_valid_bus(tt_valid), .o_tt_trigger_ready_bus(tt_ready), .i_tt_trigger_buf_bus(tt_buf),
    .i_tt_trigger_merged_bus(tt_merged), .i_tt_trigger_window_seq_bus(tt_tseq), .i_tt_window_seq_bus(tt_seq),
    .i_tt_window_seq_valid_bus(tt_seq_valid), .i_tt_mode_act_bus(tt_mode),
    .i_cfd_txe_ack_ack_go(txe_ack_go), .i_cfd_txe_ack_ack_idx(txe_ack_idx),
    .i_tx_ram_ack(ram_ack), .i_tx_ram_rdata(ram_rdata), .i_tx_ram_err(1'b0),
    .o_tx_frame_valid_bus(frame_valid), .o_tx_frame_bus(frame), .o_tx_result_ready_bus(result_ready),
    .o_idle_bus(idle), .o_tx_trigger_tag_valid_bus(), .o_tx_trigger_buf_bus(), .o_tx_trigger_window_seq_bus(),
    .o_tx_ram_req(ram_req), .o_tx_ram_we(ram_we), .o_tx_ram_addr(ram_addr), .o_tx_ram_wdata(ram_wdata),
    .o_req_hw_we(req_we), .o_req_hw_wdata(req_wd), .o_cancel_hw_we(cancel_we), .o_cancel_hw_wdata(cancel_wd),
    .o_confirm_hw_we(confirm_we), .o_confirm_hw_wdata(confirm_wd), .o_done_hw_we(done_we),
    .o_done_hw_wdata(done_wd), .o_cdone_hw_we(cdone_we), .o_cdone_hw_wdata(cdone_wd), .o_fail_hw_we(fail_we),
    .o_fail_hw_wdata(fail_wd), .o_cfd_txb_dreq_data_req(dreq), .o_cfd_txf_sts_full(), .o_cfd_txf_sts_pidx(),
    .o_cfd_txf_sts_gidx(), .o_cfd_txf_sts_free(), .o_cfd_txe_sts_full(txe_full), .o_cfd_txe_sts_pidx(txe_pidx),
    .o_cfd_txe_sts_gidx(txe_gidx), .o_cfd_txe_sts_fill(txe_fill), .o_txe_ack_hw_we(txe_ack_we),
    .o_txe_ack_hw_wdata(), .o_evt_tx_done(evt_done), .o_evt_tx_can(evt_can), .o_evt_txe_new(evt_new),
    .o_evt_txe_watermark(evt_wm), .o_evt_txe_full(evt_full), .o_evt_txe_lost(evt_lost), .o_evt_ram_flt(evt_flt),
    .o_tx_fault_addr(), .o_ttb_miss_set_bus(miss_set));

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL CASE%0d %s t=%0t", CASE, label, $time); end
    else $display("CHECK ok   CASE%0d %s", CASE, label);
  endtask
  task automatic tick; @(posedge clk); #1; endtask
  task automatic setup;
    cdc_ready = 1; srst_req = 0; srst_busy = 0; esz_txb_dsz = 0; qmode = 0; fifo_num = 0; ded_num = 8;
    txb_start = 32; txe_mm16 = 0; txe_wm = 0; txe_num = 0; txe_start = 16'd2000;
    req = 0; per = 0; creq = 0; conf = 0; done_r = 0; cdn_r = 0; fail_r = 0; done_ie = '1; canc_ie = '1;
    retry_max = 0; exp_en = 0; prio_mode = 0; dar = 0; init = 0; mon = 0; rest = 0; bus_off = 0; permit = 0;
    frame_ready = 0; res_valid = 0; res_success = 0; res_cancel = 0; res_err = 0; res_arb_lost = 0;
    tt_valid = 0; tt_merged = 0; tt_seq_valid = 0; tt_mode = 0; tt_buf = 0; tt_tseq = 0; tt_seq = 0;
    txe_ack_go = 0; txe_ack_idx = 0; miss_acc = 0;
    for (int j = 0; j < 16384; j++) mem[j] = 0;
    for (int j = 0; j < 32; j++) mem[32 + j*4] = 32'(100 + j) << 18;   // base identifiers 100+j
    repeat (3) tick(); rst_n = 1; repeat (2) tick();
  endtask
  // Wait until the requested headers are cached and the handler is idle.
  task automatic wait_cached(input logic [31:0] m);
    cycles = 0;
    while ((((32'(dut.reg_cache_valid)) & m) != m || !idle) && cycles < 400) begin tick(); cycles++; end
    chk(cycles < 400, "headers cached");
  endtask
  task automatic wait_frame;
    cycles = 0;
    while (!frame_valid && cycles < 200) begin tick(); cycles++; end
  endtask
  // Accept the offered frame and return a successful result.
  task automatic complete_ok;
    frame_ready = 1; tick(); frame_ready = 0;
    while (!result_ready) tick();
    res_valid = 1; res_success = 1; tick(); res_valid = 0; res_success = 0;
  endtask

  int n_req_access, n_can, n_cdone, k;
  logic [31:0] exp_w;

  initial begin
    setup();
    case (CASE)
      201: begin
        txe_num = 8; mem[33] = 32'h0080_0000;               // buffer 0: EFC = 1, DLC 0
        for (int f = 0; f < 3; f++) begin
          req = 32'h1; wait_cached(32'h1); permit = 1; wait_frame(); complete_ok(); permit = 0;
          cycles = 0; while ((req != 0 || !idle) && cycles < 100) begin tick(); cycles++; end
        end
        chk(txe_fill == 6'd3 && txe_pidx == 6'd3 && txe_gidx == 6'd0, "three events stored, fill 3");
        req = 32'h1; wait_cached(32'h1); permit = 1; wait_frame(); complete_ok(); permit = 0;
        // Software acknowledges entries 0..2 exactly in the clock of the acknowledge of the third event word.
        cycles = 0;
        while (!(dut.reg_state == 4'd14 && ram_ack) && cycles < 100) begin
          @(negedge clk); if (dut.reg_state == 4'd14 && ram_ack) break; cycles++;
        end
        txe_ack_idx = 6'd2; txe_ack_go = 1'b1;
        @(posedge clk); #1;
        repeat (3) tick();
        $display("INFO txe pidx=%0d gidx=%0d fill=%0d", txe_pidx, txe_gidx, txe_fill);
        chk(txe_pidx == 6'd4 && txe_gidx == 6'd3, "indexes after push and pop of 3");
        chk(txe_fill == 6'd1, "fill = 3 + 1 - 3 = 1 (pidx - gidx)");
      end
      206: begin
        // TXBUF_MAX = 8; a driver with a 32-buffer layout writes bit 20.
        req = 32'h0010_0001; wait_cached(32'h1);
        srst_busy = 1; srst_req = 1; tick(); srst_req = 0; repeat (6) tick(); srst_busy = 0; repeat (3) tick();
        $display("INFO req after soft reset = %h", req);
        chk(req == 32'h0, "soft reset leaves no request bit set (bit 20 above TXBUF_MAX included)");
      end
      207: begin
        // a) a sent buffer is not read again
        req = 32'h1; wait_cached(32'h1); permit = 1; wait_frame(); complete_ok(); permit = 0;
        n_req_access = 0;
        repeat (25) begin if (ram_req && (ram_addr == 32 || ram_addr == 33)) n_req_access++; tick(); end
        $display("INFO header reads of buffer 0 after its result: %0d", n_req_access);
        chk(n_req_access == 0, "no Message RAM access for the sent buffer after the result");
        // b) one cancel gives one cancel-done update and one tx_can event
        req = 32'h2; wait_cached(32'h2); n_can = 0; n_cdone = 0;
        creq = 32'h2;
        repeat (25) begin @(negedge clk); if (evt_can) n_can++; if (cdone_we) n_cdone++; end
        $display("INFO tx_can pulses %0d, cdone writes %0d, req %h creq %h", n_can, n_cdone, req, creq);
        chk(req == 0 && creq == 0, "cancel clears request and cancel bits");
        chk(n_can == 1 && n_cdone == 1, "one cancel: one tx_can event and one cdone update");
      end
      208: begin
        creq = 32'h8;                                        // cancel of buffer 3 without a request
        repeat (20) tick();
        req = 32'h8; permit = 1; wait_frame();
        chk(frame_valid && frame[31:0] == mem[44], "later request of buffer 3 is sent, not cancelled");
        chk(cdn_r[3] == 1'b0, "no cancel-done for buffer 3");
      end
      211: begin
        mem[32] = (32'h123 << 18) | 32'h3_FFFF;              // buffer 0: base id 0x123, bits [17:0] not zero
        mem[36] = (32'h1 << 30) | (32'h123 << 18);           // buffer 1: extended id 0x123 << 18, XTD = 1
        req = 32'h3; wait_cached(32'h3); permit = 1; wait_frame();
        $display("INFO offered word0 %h", frame[31:0]);
        chk(frame_valid && frame[31:0] == mem[32], "base frame wins against extended frame with the same base id");
      end
      216: begin
        mem[33] = 32'h0001_0000;                              // classic, DLC 1
        mem[34] = 32'hAABB_CCDD;
        req = 32'h1; wait_cached(32'h1); permit = 1; wait_frame();
        $display("INFO payload word0 %h", frame[159:128]);
        chk(frame_valid && frame[159:128] == 32'h0000_00DD, "bytes 1..3 of the last word are zero (DLC 1)");
      end
      217: begin
        mem[36] = 32'h300 << 18;                              // buffer 1: id 0x300 (lower priority)
        mem[40] = 32'h100 << 18;                              // buffer 2: id 0x100 (higher priority)
        req = 32'h6; wait_cached(32'h6);
        tt_mode = 1; permit = 1; tt_seq_valid = 1; tt_seq = 5; tt_tseq = 5;
        // Merged window: Tx_Trigger_Merged(buffer 1) then Tx_Trigger_Single(buffer 2), same window sequence.
        @(negedge clk); tt_buf = 1; tt_merged = 1; tt_valid = 1;
        @(posedge clk); while (!tt_ready) @(posedge clk); #1;
        @(negedge clk); tt_buf = 2; tt_merged = 0; tt_valid = 1;
        cycles = 0;
        while (!frame_valid && cycles < 200) begin
          @(posedge clk); if (tt_valid && tt_ready) begin #1; tt_valid = 0; end else #1; cycles++;
        end
        $display("INFO first offered word0 %h", frame[31:0]);
        chk(frame_valid && frame[31:0] == mem[40], "highest-priority buffer of the merged window is sent first");
      end
      220: begin
        per = 32'h2; req = 32'h2; wait_cached(32'h2);       // periodic buffer 1 with a request, not permitted
        creq = 32'h2; repeat (10) tick();
        chk(req == 0 && creq == 0 && cdn_r[1], "cancel of the periodic buffer done");
        req = 32'h2; repeat (10) tick();
        $display("INFO req after a new software request = %h, req_we = %b", req, req_we);
        chk(req[1] == 1'b1, "later software request of the periodic buffer is kept");
        chk(!req_we, "no stuck hardware write of the request register");
        per = 32'h0; permit = 1; wait_frame();
        chk(frame_valid && frame[31:0] == mem[36], "the request is sent after per is cleared");
      end
      default: chk(0, "unknown CASE");
    endcase
    $display("%s: CASE %0d, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, checks, errors);
    $finish;
  end
  initial begin #2000000; $display("TB FAIL: global timeout CASE %0d", CASE); $finish; end
endmodule

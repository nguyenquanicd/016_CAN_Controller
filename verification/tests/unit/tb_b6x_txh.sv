`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_b6x_txh (implementation review 2026-12-21, batch B6, BUG-605: verification evidence of REQ-MSG)
// Purpose   : the transmit path m_canfd_txh + m_canfd_mram + a Message RAM with wait states, against the HDS:
//   MODE 1  TEST-044 / TEST-045 (REQ-MSG-015, -017, -018, -019): random requests, cancellations, confirms, buffer
//           splits (dedicated 0..32, FIFO or queue), identifiers (base frames with bits 17:0 not zero), PRIO values,
//           both priority modes (toggled between attempts so that the attempts of different buffers interleave),
//           the express buffer, trigger-transmit buffers, retransmission codes 0..7 with retry_max 0/1/2/3/255,
//           dar, frame results sent / error / lost arbitration and a Tx event FIFO that becomes full, from
//           can_tx_model.py cmpvectors. Per attempt: the buffer offered (identifier word and handler index), the data
//           request bits, and after the result the request, done, cdone and fail bits, the event fill level and the
//           number of lost events. SVA-018 as monitors: the IP never writes the Tx buffer section, a data word is
//           read only for a requested, confirmed buffer, a request bit falls only after a result or a cancellation.
//   MODE 2  TEST-046 (REQ-MSG-016, SVA-019): 32 dedicated buffers with 64-byte FD elements (18 words), fixed wait
//           states W = 0..7. The clocks from the result of a sent frame to the offer of the next frame are measured
//           and must stay within the TXH part of the budget of 10.12.5, n_buf + words x (2 + W) (the 12 clocks of
//           the formula are the CDC crossings, not in this bench), plus the three event writes 3 x (3 + W) after a
//           frame with EFC. A request set together with the result also needs its header cache (printed as a NOTE). Commit point (10.12.5 table, DEC-180): a request set after the result and before the
//           scan competes; a request set after the choice (during the fetch) waits for the next scan; after a lost
//           arbitration the same frame is offered again without a new scan, also when the express buffer or a
//           higher-priority buffer was requested meanwhile.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py b6x_txh_cmp / _retry / _budget
// ---------------------------------------------------------------------------------------------------------------
module tb_b6x_txh;
  parameter integer MODE = 1;
  parameter integer SEED = 1;
  localparam integer TXBUF_MAX = 32;
  localparam integer DATA_MAX = 64;
  localparam integer AW = 14;
  localparam integer FW = (4 + DATA_MAX / 4) * 32;
  localparam integer TXB_START = 32;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, cycles = 0;
  int unsigned rs = SEED;

  logic        srst_req = 0;
  logic [2:0]  esz;
  logic        qmode;
  logic [5:0]  fifo_num, ded_num;
  logic [5:0]  txe_num;
  logic [31:0] req, creq, conf, done_r, cdn_r, fail_r;
  logic [7:0]  retry_max;
  logic        exp_en, prio_mode, dar, permit;
  logic        frame_ready;
  logic        res_valid, res_success, res_cancel, res_err, res_arb_lost;
  logic        frame_valid, result_ready, idle;
  logic [FW-1:0] frame;
  logic        req_we, cancel_we, confirm_we, done_we, cdone_we, fail_we;
  logic [31:0] req_wd, cancel_wd, confirm_wd, done_wd, cdone_wd, fail_wd, dreq;
  logic        evt_done, evt_can, evt_new, evt_wm, evt_full, evt_lost, evt_flt;
  logic [5:0]  txe_pidx, txe_gidx, txe_fill;

  // ---------------------------------------------------------------- Message RAM behind m_canfd_mram
  logic        c_req, c_we, c_ack, c_err;
  logic [31:0] c_addr, c_wdata, c_rdata;
  logic        m_req, m_we, m_ack = 0;
  logic [AW-1:0] m_addr;
  logic [31:0] m_wdata, m_rdata;
  logic [31:0] mem [0:(1 << AW) - 1];
  int          wmax = 0, lat = 0, lcnt = 0;
  bit          wfix = 0;
  assign m_rdata = mem[m_addr];
  always @(posedge clk) begin
    if (m_req && !m_ack) begin
      if (lcnt >= lat) begin
        m_ack <= 1; lcnt <= 0;
        if (m_we) mem[m_addr] = m_wdata;
        lat <= wfix ? wmax : (wmax == 0 ? 0 : int'($urandom(rs) % (wmax + 1)));
      end else lcnt <= lcnt + 1;
    end else m_ack <= 0;
  end

  m_canfd_mram #(.PARA_CANFD_MRAM_AW(AW), .PARA_CANFD_TT_EN(0)) u_mram (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n),
    .i_rx_req(1'b0), .i_rx_we(1'b0), .i_rx_addr(32'd0), .i_rx_wdata(32'd0),
    .o_rx_ack(), .o_rx_rdata(), .o_rx_err(), .o_rx_err_cor(), .o_rx_err_unc(),
    .i_tx_req(c_req), .i_tx_we(c_we), .i_tx_addr(c_addr), .i_tx_wdata(c_wdata),
    .o_tx_ack(c_ack), .o_tx_rdata(c_rdata), .o_tx_err(c_err), .o_tx_err_cor(), .o_tx_err_unc(),
    .i_tt_req(1'b0), .i_tt_we(1'b0), .i_tt_addr(32'd0), .i_tt_wdata(32'd0),
    .o_tt_ack(), .o_tt_rdata(), .o_tt_err(), .o_tt_err_cor(), .o_tt_err_unc(),
    .o_mram_req(m_req), .o_mram_we(m_we), .o_mram_addr(m_addr), .o_mram_wdata(m_wdata), .o_mram_be(),
    .i_mram_ack(m_ack), .i_mram_rdata(m_rdata), .i_mram_err_cor(1'b0), .i_mram_err_unc(1'b0),
    .i_wdt_en(1'b0), .i_wdt_auto_en(1'b0), .i_wdt_limit(16'd0),
    .o_ram_flt_event(), .o_ram_wdt_event(), .o_ecc_cor_event(), .o_ecc_unc_event(),
    .o_tx_fetch_timeout(), .o_e2e_event_bus(), .o_fault_addr());

  m_canfd_txh #(.PARA_CANFD_DATA_MAX(DATA_MAX), .PARA_CANFD_TXBUF_MAX(TXBUF_MAX), .PARA_CANFD_TXE_MAX(32),
                .PARA_CANFD_MRAM_AW(AW), .PARA_CANFD_TXEVT_EN(1), .PARA_CANFD_TRTX_EN(1)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1), .i_srst_req_bus(srst_req),
    .i_srst_busy_bus(1'b0), .i_cfd_esz_txb_dsz(esz), .i_cfd_txb_cfg_qmode(qmode),
    .i_cfd_txb_cfg_fifo_num(fifo_num), .i_cfd_txb_cfg_ded_num(ded_num), .i_cfd_txb_cfg_start(16'(TXB_START)),
    .i_cfd_txe_cfg_mm16(1'b1), .i_cfd_txe_cfg_wm(6'd0), .i_cfd_txe_cfg_num(txe_num),
    .i_cfd_txe_cfg_start(16'd2000), .i_cfd_txb_req_req(req), .i_cfd_ttb_per_per(32'd0),
    .i_cfd_txb_cancel_creq(creq), .i_cfd_txb_trtx_conf(conf), .i_cfd_txb_done_done(done_r),
    .i_cfd_txb_cdone_cdn(cdn_r), .i_cfd_txb_fail_fail(fail_r), .i_cfd_txb_ie_done_ie('1),
    .i_cfd_txb_cie_canc_ie('1), .i_cfd_txr_cfg_retry_max(retry_max), .i_cfd_txp_cfg_exp_en(exp_en),
    .i_cfd_txp_cfg_prio_mode(prio_mode), .i_cfd_ctrl_dar(dar), .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_mon(1'b0),
    .i_cfd_ctrl_rest(1'b0), .i_cfd_sts_bus_off(1'b0), .i_tx_permit(permit),
    .i_tx_frame_ready_bus(frame_ready), .i_tx_result_valid(res_valid), .i_tx_result_success(res_success),
    .i_tx_result_cancel(res_cancel), .i_tx_result_err(res_err), .i_tx_result_arb_lost(res_arb_lost),
    .i_tx_result_timestamp(32'h1234_5678), .i_tx_result_trigger_valid(1'b0), .i_tx_result_trigger_buf(6'd0),
    .i_tx_result_trigger_started(1'b0), .i_tx_result_trigger_expired(1'b0),
    .i_tt_trigger_valid_bus(1'b0), .o_tt_trigger_ready_bus(), .i_tt_trigger_buf_bus(6'd0),
    .i_tt_trigger_merged_bus(1'b0), .i_tt_trigger_window_seq_bus(32'd0), .i_tt_window_seq_bus(32'd0),
    .i_tt_window_seq_valid_bus(1'b0), .i_tt_mode_act_bus(1'b0), .i_txc_chk_en_bus(1'b0),
    .o_txc_par_event_bus(),
    .i_cfd_txe_ack_ack_go(1'b0), .i_cfd_txe_ack_ack_idx(6'd0),
    .i_tx_ram_ack(c_ack), .i_tx_ram_rdata(c_rdata), .i_tx_ram_err(c_err),
    .o_tx_frame_valid_bus(frame_valid), .o_tx_frame_bus(frame), .o_tx_result_ready_bus(result_ready),
    .o_idle_bus(idle), .o_tx_trigger_tag_valid_bus(), .o_tx_trigger_buf_bus(),
    .o_tx_trigger_window_seq_bus(),
    .o_tx_ram_req(c_req), .o_tx_ram_we(c_we), .o_tx_ram_addr(c_addr), .o_tx_ram_wdata(c_wdata),
    .o_tx_req_pend_bus(),
    .o_req_hw_we(req_we), .o_req_hw_wdata(req_wd), .o_cancel_hw_we(cancel_we), .o_cancel_hw_wdata(cancel_wd),
    .o_confirm_hw_we(confirm_we), .o_confirm_hw_wdata(confirm_wd), .o_done_hw_we(done_we),
    .o_done_hw_wdata(done_wd), .o_cdone_hw_we(cdone_we), .o_cdone_hw_wdata(cdone_wd), .o_fail_hw_we(fail_we),
    .o_fail_hw_wdata(fail_wd), .o_done_hw_set(), .o_cdone_hw_set(), .o_fail_hw_set(), .o_txb_sts_hw_clr(),
    .o_cfd_txb_dreq_data_req(dreq), .o_cfd_txf_sts_full(), .o_cfd_txf_sts_pidx(),
    .o_cfd_txf_sts_gidx(), .o_cfd_txf_sts_free(), .o_cfd_txe_sts_full(),
    .o_cfd_txe_sts_pidx(txe_pidx), .o_cfd_txe_sts_gidx(txe_gidx), .o_cfd_txe_sts_fill(txe_fill),
    .o_txe_ack_hw_we(), .o_txe_ack_hw_wdata(), .o_evt_tx_done(evt_done), .o_evt_tx_can(evt_can),
    .o_evt_txe_new(evt_new), .o_evt_txe_watermark(evt_wm), .o_evt_txe_full(evt_full), .o_evt_txe_lost(evt_lost),
    .o_evt_ram_flt(evt_flt), .o_tx_fault_addr(), .o_ttb_miss_set_bus());

  // ---------------------------------------------------------------- CSR model and monitors (SVA-018)
  int n_lost = 0, n_new = 0, n_flt = 0, n_sec_wr = 0, n_bad_fetch = 0, n_bad_clr = 0, n_fetch = 0, clr_ok = 0;
  logic [31:0] p_req = 0;
  function automatic int words(input int d);
    case (d) 0: return 4; 1: return 5; 2: return 6; 3: return 7; 4: return 8; 5: return 10; 6: return 14;
      default: return 18; endcase
  endfunction
  always @(posedge clk) begin
    if (rst_n && req_we) req <= req_wd;
    if ($test$plusargs("TRACE") && (req_we || cancel_we || frame_valid && !p_fv || res_valid))
      $display("TRACE t=%0t st %0d req_we %0d wd %h req %h cancel_we %0d fv %0d act %0d res %0d", $time, dut.reg_state, req_we,
               req_wd, req, cancel_we, frame_valid, dut.reg_active_idx, res_valid);
    if (rst_n && cancel_we) creq <= cancel_wd;
    if (rst_n && confirm_we) conf <= confirm_wd;
    if (rst_n && done_we) done_r <= done_wd;
    if (rst_n && cdone_we) cdn_r <= cdone_wd;
    if (rst_n && fail_we) fail_r <= fail_wd;
    if (evt_lost) n_lost++;
    if (evt_new) n_new++;
    if (evt_flt) n_flt++;
    if (res_valid || creq != 0) clr_ok = 40; else if (clr_ok > 0) clr_ok--;
  end
  // checked at the negedge on the stable values of the previous rising edge
  always @(negedge clk) if (rst_n) begin
    int a, b, off;
    if (c_req && c_ack) begin
      a = int'(c_addr) - TXB_START;
      if (a >= 0 && a < TXBUF_MAX * 18) begin
        b = a / words(int'(esz)); off = a % words(int'(esz));
        if (c_we) n_sec_wr++;                                       // the IP never writes a Tx buffer
        else if (off >= 2) begin
          n_fetch++;
          if (!req[b] || dreq[b]) begin
            n_bad_fetch++;
            $display("SVA-018 FAIL data word of buffer %0d read while req %0d dreq %0d", b, req[b], dreq[b]);
          end
        end
      end
    end
    if ((p_req & ~req) != 0 && clr_ok == 0) begin
      n_bad_clr++;
      $display("SVA-018 FAIL request bits %h cleared without a result or a cancellation", p_req & ~req);
    end
  end
  always @(negedge clk) p_req = rst_n ? req : 32'd0;

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL MODE%0d %s t=%0t", MODE, label, $time); end
    else if (MODE == 2) $display("CHECK ok   MODE%0d %s", MODE, label);
  endtask
  task automatic tick; @(posedge clk); #1; endtask
  task automatic ticks(input int n); repeat (n) tick(); endtask
  function automatic int eb(input int n); return TXB_START + n * words(int'(esz)); endfunction
  task automatic settle;      // every request cached, handler idle, no pending clear
    cycles = 0;
    while ((((32'(dut.reg_cache_valid)) & req) != req || dut.reg_state != 4'd0 || req_we || cancel_we || creq != 0 ||
            c_req) && cycles < 3000) begin tick(); cycles++; end
    chk(cycles < 3000, "handler settles (requests cached, idle)");
    ticks(3);
  endtask
  task automatic wait_frame(output bit got);
    cycles = 0;
    while (!frame_valid && cycles < 3000) begin @(negedge clk); cycles++; end
    got = frame_valid;
    #1;   // let the falling-edge probe record t_fv first
  endtask
  task automatic accept;
    @(negedge clk); frame_ready = 1; @(posedge clk); #1; frame_ready = 0;
  endtask
  // kind: 0 success, 2 error, 3 lost arbitration
  task automatic result(input int kind);
    cycles = 0;
    @(negedge clk);
    while (!result_ready && cycles < 3000) begin @(negedge clk); cycles++; end
    chk(result_ready, "result accepted by the handler");
    res_valid = 1; res_success = (kind == 0); res_cancel = 0; res_err = (kind == 2); res_arb_lost = (kind == 3);
    @(posedge clk); #1;
    res_valid = 0; res_success = 0; res_err = 0; res_arb_lost = 0;
  endtask
  task automatic do_reset;
    @(negedge clk); rst_n = 0;
    esz = 0; qmode = 0; fifo_num = 0; ded_num = 8; txe_num = 4;
    req = 0; creq = 0; conf = 0; done_r = 0; cdn_r = 0; fail_r = 0;
    retry_max = 0; exp_en = 0; prio_mode = 0; dar = 0; permit = 0;
    frame_ready = 0; res_valid = 0; res_success = 0; res_cancel = 0; res_err = 0; res_arb_lost = 0;
    for (int j = 0; j < (1 << AW); j++) mem[j] = 0;
    repeat (3) @(negedge clk); rst_n = 1; repeat (2) @(negedge clk);
    n_lost = 0; n_new = 0; p_req = 0;
  endtask
  task automatic put(input int b, input logic [31:0] w0, input logic [31:0] w1);
    mem[eb(b)] = w0; mem[eb(b) + 1] = w1;
    for (int k = 0; k < words(int'(esz)) - 2; k++) mem[eb(b) + 2 + k] = {8'(b), 8'(k), 16'hD0D0};
  endtask

  // ---------------------------------------------------------------- MODE 2 timing probes
  int t_res = 0, t_fv = 0, cyc = 0;
  logic p_fv = 0;
  // cyc counts rising edges; the result (TB-driven) is taken at a rising edge, frame_valid (DUT-driven) is sampled at
  // the falling edge: d = t_fv - t_res is the number of rising edges from the result to the offer of the next frame
  always @(posedge clk) begin
    cyc++;
    if (res_valid) t_res = cyc;
  end
  always @(negedge clk) begin
    if (frame_valid && !p_fv) t_fv = cyc;
    p_fv = frame_valid;
  end

  initial begin
    if (MODE == 1) begin
      string fn, tag;
      int fh, k_s, w_s, dn, fn_, qm, pm, ex, rm, da, es, tn, n_buf;
      int n_att = 0, n_none = 0, n_lostarb = 0, n_err = 0, n_scen = 0;
      logic [31:0] mk, w0, w1, nmask;
      if (!$value$plusargs("VECTORS=%s", fn)) fn = "tx_cmp_vectors.txt";
      fh = $fopen(fn, "r");
      chk(fh != 0, $sformatf("vector file %s opened", fn));
      while (fh != 0 && $fscanf(fh, "%s", tag) == 1) begin
        if (tag == "E") break;
        case (tag)
          "S": begin
            void'($fscanf(fh, "%d %d %d %d %d %d %d %d %d %d %d", k_s, w_s, dn, fn_, qm, pm, ex, rm, da, es, tn));
            do_reset();
            wmax = w_s; ded_num = 6'(dn); fifo_num = 6'(fn_); qmode = 1'(qm); prio_mode = 1'(pm); exp_en = 1'(ex);
            retry_max = 8'(rm); dar = 1'(da); esz = 3'(es); txe_num = 6'(tn);
            n_buf = dn + fn_; nmask = (n_buf >= 32) ? 32'hFFFF_FFFF : ((32'd1 << n_buf) - 1); n_scen++;
            ticks(3);
          end
          "B": begin int b; void'($fscanf(fh, "%d %h %h", b, w0, w1)); put(b, w0, w1); end
          "Q": begin void'($fscanf(fh, "%h", mk)); @(negedge clk); req = req | mk; settle(); end
          "C": begin void'($fscanf(fh, "%h", mk)); @(negedge clk); creq = creq | mk; settle(); end
          "K": begin void'($fscanf(fh, "%h", mk)); @(negedge clk); conf = conf | mk; settle(); end
          "P": begin int v; void'($fscanf(fh, "%d", v)); @(negedge clk); prio_mode = 1'(v); ticks(2); end
          "D": begin
            void'($fscanf(fh, "%h", mk));
            if (!frame_valid) settle();
            chk((dreq & nmask) == mk, $sformatf("scenario %0d: data request bits %h, model %h", k_s, dreq & nmask, mk));
          end
          "T": begin
            int kind, b;
            bit got;
            void'($fscanf(fh, "%d %d", kind, b));
            @(negedge clk); permit = 1;
            if (b < 0) begin
              ticks(400);
              chk(!frame_valid, $sformatf("scenario %0d: no candidate, no frame offered", k_s));
              @(negedge clk); permit = 0; n_none++;
            end else begin
              wait_frame(got);
              chk(got && frame[31:0] == mem[eb(b)] && int'(dut.reg_active_idx) == b,
                  $sformatf("scenario %0d attempt %0d: buffer %0d offered (got %0d, word 0 %h, model %h)", k_s, n_att, b,
                            int'(dut.reg_active_idx), frame[31:0], mem[eb(b)]));
              accept();
              @(negedge clk); permit = 0;
              result(kind);
              n_att++; if (kind == 3) n_lostarb++; if (kind == 2) n_err++;
              if (!(kind == 3 && !dar)) settle();
            end
          end
          "Z": begin
            logic [31:0] zr, zd, zc, zf;
            int zfill, zlost;
            void'($fscanf(fh, "%h %h %h %h %d %d", zr, zd, zc, zf, zfill, zlost));
            chk((req & nmask) == zr && (done_r & nmask) == zd && (cdn_r & nmask) == zc && (fail_r & nmask) == zf &&
                int'(txe_fill) == zfill && n_lost == zlost && n_flt == 0,
                $sformatf("scenario %0d after attempt %0d: req %h done %h cdone %h fail %h events %0d lost %0d, model %h %h %h %h %0d %0d",
                          k_s, n_att, req & nmask, done_r & nmask, cdn_r & nmask, fail_r & nmask, txe_fill, n_lost,
                          zr, zd, zc, zf, zfill, zlost));
          end
          default: chk(0, {"unknown vector tag ", tag});
        endcase
      end
      chk(n_sec_wr == 0 && n_bad_fetch == 0 && n_bad_clr == 0 && n_fetch > 0,
          $sformatf("SVA-018 monitors: %0d Tx-buffer writes, %0d data reads (%0d of a non-candidate), %0d unexplained request clears",
                    n_sec_wr, n_fetch, n_bad_fetch, n_bad_clr));
      chk(n_att > 200 && n_none > 0 && n_lostarb > 0 && n_err > 0,
          $sformatf("stimulus reached: %0d scenarios, %0d attempts (%0d errors, %0d lost arbitrations), %0d without candidate",
                    n_scen, n_att, n_err, n_lostarb, n_none));
      $display("%s MODE=1: %0d attempts, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", n_att, checks, errors);
    end else begin
      // ------------------------------------------------------------ MODE 2: TEST-046 commit point and budget
      bit got;
      int d, lim_hds, d_evt;
      wfix = 1;
      for (int w = 0; w < 8; w++) begin
        do_reset(); wmax = w; lat = w; ded_num = 6'd32; fifo_num = 0; esz = 3'd7; exp_en = 1; txe_num = 6'd8;
        // buffer n: identifier 0x400 - n (buffer 31 has the lowest key), FD DLC 15 (64 bytes, 16 data words), EFC on odd buffers
        for (int b = 0; b < 32; b++)
          put(b, {3'b000, 11'(11'h400 - 11'(b)), 18'd0}, {5'd0, 3'd0, 1'(b % 2), 1'b0, 1'b1, 1'b1, 4'd15, 16'(b)});
        @(negedge clk); req = 32'hFFFF_FFFE; settle();          // 31 requests, the express buffer 0 idle
        @(negedge clk); permit = 1;
        wait_frame(got);
        chk(got && dut.reg_active_idx == 5'd31, $sformatf("W %0d: first frame is buffer 31 (lowest identifier)", w));
        // sent, no EFC (buffer 31 is odd: EFC 1) -> with event words
        accept(); result(0);
        wait_frame(got);
        d = t_fv - t_res;
        lim_hds = 32 + 18 * (2 + w);
        d_evt = 3 * (3 + w);
        chk(got && dut.reg_active_idx == 5'd30, $sformatf("W %0d: after a sent frame the scan picks buffer 30", w));
        $display("NOTE W %0d: result of a sent EFC frame to the next offer %0d clocks; HDS TXH part n_buf + words x (2 + W) + 3 x (3 + W) = %0d",
                 w, d, lim_hds + d_evt);
        chk(d <= lim_hds + d_evt, $sformatf("W %0d: sent EFC frame: %0d clocks to the next offer within n_buf + words x (2 + W) + 3 x (3 + W) = %0d",
                                            w, d, lim_hds + d_evt));
        // buffer 30 (EFC 0): request of the express buffer after the result, before the choice: competes and wins
        accept();
        @(negedge clk); res_valid = 1; res_success = 1; req[0] = 1'b1; mem[eb(0)] = mem[eb(0)];
        @(posedge clk); #1; res_valid = 0; res_success = 0;
        wait_frame(got);
        d = t_fv - t_res;
        if (dut.reg_active_idx == 5'd0) begin
          chk(1, $sformatf("W %0d: express request set with the result: chosen by the scan", w));
          $display("NOTE W %0d: result of a sent frame (no EFC) to the next offer %0d clocks (incl. header cache of buffer 0); HDS TXH part %0d",
                   w, d, lim_hds);
          accept(); result(0); wait_frame(got);
        end else chk(0, $sformatf("W %0d: express request set with the result competes (got buffer %0d)", w, dut.reg_active_idx));
        // a sent frame without EFC and no new request: pure scan + fetch
        chk(got && dut.reg_active_idx == 5'd29, $sformatf("W %0d: next is buffer 29", w));
        accept(); @(negedge clk); permit = 1; result(0);    // buffer 29 has EFC 1
        wait_frame(got);
        chk(got && dut.reg_active_idx == 5'd28, $sformatf("W %0d: next is buffer 28", w));
        accept(); result(0);                                 // buffer 28: EFC 0
        wait_frame(got);
        d = t_fv - t_res;
        chk(got && dut.reg_active_idx == 5'd27, $sformatf("W %0d: next is buffer 27", w));
        $display("NOTE W %0d: result of a sent frame (no EFC) to the next offer %0d clocks; HDS TXH part n_buf + words x (2 + W) = %0d (margin %0d)",
                 w, d, lim_hds, lim_hds - d);
        chk(d <= lim_hds, $sformatf("W %0d: sent frame: %0d clocks to the next offer within n_buf + words x (2 + W) = %0d", w, d, lim_hds));
        // request after the choice: buffer 0 requested while 26 is fetched -> waits for the next scan
        accept(); result(0);
        cycles = 0; while (dut.reg_state != 4'd5 && dut.reg_state != 4'd6 && cycles < 3000) begin @(negedge clk); cycles++; end
        req[0] = 1'b1;
        wait_frame(got);
        chk(got && dut.reg_active_idx == 5'd26, $sformatf("W %0d: express request after the choice waits; buffer 26 is offered", w));
        // lost arbitration: the same frame again without a new scan although buffer 0 (express) is now pending
        accept(); result(3);
        wait_frame(got);
        chk(got && dut.reg_active_idx == 5'd26, $sformatf("W %0d: after a lost arbitration buffer 26 is offered again", w));
        d = t_fv - t_res;
        chk(d <= 4, $sformatf("W %0d: re-offer %0d clocks after the lost arbitration (no scan, no fetch)", w, d));
        accept(); result(0);
        wait_frame(got);
        chk(got && dut.reg_active_idx == 5'd0, $sformatf("W %0d: after the result the express buffer wins the scan", w));
        accept(); result(0);
        @(negedge clk); permit = 0; settle();
      end
      chk(n_sec_wr == 0 && n_bad_fetch == 0 && n_bad_clr == 0, $sformatf("SVA-018 monitors: %0d writes, %0d bad reads, %0d bad clears",
                                                                         n_sec_wr, n_bad_fetch, n_bad_clr));
      $display("%s MODE=2: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    end
    $finish;
  end
  initial begin #400000000; $display("TB FAIL: global timeout"); $finish; end
endmodule

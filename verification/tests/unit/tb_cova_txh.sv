`timescale 1ns/1ps
// Testcase  : tb_cova_txh (implementation review 2026-12-21, coverage closure COV-A)
// Purpose   : directed checks of m_canfd_txh against HDS 10.12 (Tx path) and 10.13.5 (TT trigger handling) that close
//             the code-coverage gaps of the Tx handler. One group of scenarios per build (parameter CASE); each scenario
//             starts from a reset. The Message RAM is a word array with RAM_W wait states and an injectable error on one
//             address; the CSR model loads the hardware write of the rwi/sticky fields (as m_vlsit_csr_canfd).
//   CASE 1  element sizes 8..64 bytes (txb_dsz 0..7) with DLC 15: DLC and payload cut to the element size and to
//           PARA_CANFD_DATA_MAX, only the needed words read; Classic DLC > 8 sends 8 bytes; a remote frame reads no data
//   CASE 2  FIFO order and indexes, FIFO head from a moved get index, queue order by key, cancel in the FIFO, fixed
//           priority mode (prio_mode = 1), express buffer (HDS 10.12.3, 10.12.4, 10.12.8)
//   CASE 3  cancellation in every handler state: header read, data fetch, send commit (late), result, cancel result,
//           late cancel with error and with lost arbitration, tx_can only with canc_ie (HDS 10.12.9)
//   CASE 4  Message RAM errors on each header, data and event word; section span fault before the header read; range
//           fault at selection; event span fault, event FIFO full and invalid event configuration (HDS 10.12.2, 10.12.5,
//           10.11.6/DEC-063, DEC-028)
//   CASE 5  retransmission limit codes 0..7 with retry_max, unlimited, lost arbitration not counted and the same frame
//           re-offered without a new scan, dar with an error and with a lost arbitration (HDS 10.12.5, 10.12.6)
//   CASE 6  Tx event FIFO: element words, mm16, watermark, full, lost, acknowledge with wrap and rejected acknowledges
//           (HDS 10.12.5, 10.12.9, 10.14.2)
//   CASE 7  trigger transmit: data request, confirm, the frame only after the confirm (HDS 10.12.7)
//   CASE 8  TTCAN trigger descriptors: current, stale, missing request, no buffer, window expiry in every handler state,
//           merged windows, retries inside a merged window, periodic buffers (HDS 10.13.5, REQ-TT-006/009)
//   CASE 9  small builds: TXBUF_MAX = 1 and MRAM_AW = 8 (request bits above the limit, FIFO of one buffer, range fault)
//   CASE 11 Tx FIFO and queue indexes, free level and order against a ring model of the software view: several requests in
//           one write across the end, cancels, a smaller size, and the Tx event FIFO after a smaller size (BUG-655, BUG-656)
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py cova_txh_<name>
module tb_cova_txh;
  parameter integer CASE = 1;
  parameter integer TXBUF_MAX = 32;
  parameter integer TXE_MAX = 32;
  parameter integer DATA_MAX = 64;
  parameter integer PIPE = 0;
  parameter integer TXEVT_EN = 1;
  parameter integer TRTX_EN = 1;
  parameter integer MRAM_AW = 14;
  parameter integer IE = 1;        // 0: every done_ie / canc_ie bit 0 (no tx_done / tx_can events)
  parameter integer RAMW = 0;      // Message RAM wait clocks used by the cases that do not set their own
  localparam integer FW = (4 + DATA_MAX / 4) * 32;
  localparam integer MLIM = 1 << MRAM_AW;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, cycles = 0;

  logic        cdc_ready, srst_req, srst_busy;
  logic [2:0]  esz;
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
  logic        res_tv, res_ts, res_te;
  logic [5:0]  res_tb;
  logic        tt_valid, tt_ready, tt_merged, tt_seq_valid, tt_mode;
  logic [5:0]  tt_buf;
  logic [31:0] tt_tseq, tt_seq;
  logic        txe_ack_go;
  logic [5:0]  txe_ack_idx;
  logic        ram_req, ram_we, ram_ack, ram_err;
  logic [31:0] ram_addr, ram_wdata, ram_rdata;
  logic        frame_valid, result_ready, idle, tag_valid;
  logic [5:0]  tag_buf;
  logic [31:0] tag_seq;
  logic [FW-1:0] frame;
  logic        req_we, cancel_we, confirm_we, done_we, cdone_we, fail_we, txe_ack_we;
  logic [31:0] req_wd, cancel_wd, confirm_wd, done_wd, cdone_wd, fail_wd, dreq;
  logic        evt_done, evt_can, evt_new, evt_wm, evt_full, evt_lost, evt_flt;
  logic [31:0] fault_addr;
  logic [5:0]  txe_pidx, txe_gidx, txe_fill, txf_free;
  logic [4:0]  txf_pidx, txf_gidx;
  logic        txe_full, txf_full;
  logic [31:0] miss_set, miss_acc;
  logic [31:0] mem [0:16383];
  // RAM model: acknowledge after RAM_W wait clocks; error on err_addr while err_on
  int          ram_w = 0, wc = 0;
  logic        err_on = 0;
  logic [31:0] err_addr = 0;
  // monitors
  int n_done_tot = 0, n_can_tot = 0;
  int n_done, n_can, n_new, n_wm, n_full, n_lost, n_flt, n_rd, n_wr, n_fv, n_cdone_we;
  logic [31:0] last_fault;
  logic [31:0] sent_w0 [$];
  logic        p_req = 0;
  logic [31:0] p_addr = 0;
  logic        p_we = 0;

  assign ram_ack = ram_req && (wc >= ram_w);
  assign ram_err = ram_req && err_on && (ram_addr == err_addr);
  assign ram_rdata = mem[ram_addr[13:0]];
  always @(posedge clk) begin
    if (!ram_req || ram_ack) wc <= 0; else wc <= wc + 1;
    if (ram_req && ram_we && ram_ack && !ram_err) mem[ram_addr[13:0]] <= ram_wdata;
    // CSR model: the rwi and sticky fields take the hardware value when it is written
    if (rst_n && req_we) req <= req_wd;
    if (rst_n && cancel_we) creq <= cancel_wd;
    if (rst_n && confirm_we) conf <= confirm_wd;
    if (rst_n && done_we) done_r <= done_wd;
    if (rst_n && cdone_we) cdn_r <= cdone_wd;
    if (rst_n && fail_we) fail_r <= fail_wd;
    if (rst_n && txe_ack_we) txe_ack_go <= 1'b0;
    miss_acc <= miss_acc | miss_set;
    if (evt_done) begin n_done++; n_done_tot++; end
    if (evt_can) n_can++;
    if (evt_new) n_new++;
    if (evt_wm) n_wm++;
    if (evt_full) n_full++;
    if (evt_lost) n_lost++;
    if (evt_flt) begin n_flt++; last_fault = fault_addr; end
    if (cdone_we) n_cdone_we++;
    if (frame_valid) n_fv++;
    // one count per new access (address, direction or request edge)
    if (ram_req && (!p_req || ram_addr != p_addr || ram_we != p_we)) begin
      if (ram_we) n_wr++; else n_rd++;
    end
    p_req <= ram_req; p_addr <= ram_addr; p_we <= ram_we;
    if (frame_valid && frame_ready) sent_w0.push_back(frame[31:0]);
  end

  m_canfd_txh #(.PARA_CANFD_DATA_MAX(DATA_MAX), .PARA_CANFD_TXBUF_MAX(TXBUF_MAX), .PARA_CANFD_TXE_MAX(TXE_MAX),
                .PARA_CANFD_MRAM_AW(MRAM_AW), .PARA_CANFD_TXEVT_EN(TXEVT_EN), .PARA_CANFD_TRTX_EN(TRTX_EN),
                .PARA_CANFD_TXH_PIPE_STAGES(PIPE)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(cdc_ready), .i_srst_req_bus(srst_req),
    .i_srst_busy_bus(srst_busy), .i_cfd_esz_txb_dsz(esz), .i_cfd_txb_cfg_qmode(qmode),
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
    .i_tx_result_timestamp(32'h1234_5678), .i_tx_result_trigger_valid(res_tv), .i_tx_result_trigger_buf(res_tb),
    .i_tx_result_trigger_started(res_ts), .i_tx_result_trigger_expired(res_te),
    .i_tt_trigger_valid_bus(tt_valid), .o_tt_trigger_ready_bus(tt_ready), .i_tt_trigger_buf_bus(tt_buf),
    .i_tt_trigger_merged_bus(tt_merged), .i_tt_trigger_window_seq_bus(tt_tseq), .i_tt_window_seq_bus(tt_seq),
    .i_tt_window_seq_valid_bus(tt_seq_valid), .i_tt_mode_act_bus(tt_mode), .i_txc_chk_en_bus(1'b0),
    .o_txc_par_event_bus(),
    .i_cfd_txe_ack_ack_go(txe_ack_go), .i_cfd_txe_ack_ack_idx(txe_ack_idx),
    .i_tx_ram_ack(ram_ack), .i_tx_ram_rdata(ram_rdata), .i_tx_ram_err(ram_err),
    .o_tx_frame_valid_bus(frame_valid), .o_tx_frame_bus(frame), .o_tx_result_ready_bus(result_ready),
    .o_idle_bus(idle), .o_tx_trigger_tag_valid_bus(tag_valid), .o_tx_trigger_buf_bus(tag_buf),
    .o_tx_trigger_window_seq_bus(tag_seq),
    .o_tx_ram_req(ram_req), .o_tx_ram_we(ram_we), .o_tx_ram_addr(ram_addr), .o_tx_ram_wdata(ram_wdata),
    .o_tx_req_pend_bus(),
    .o_req_hw_we(req_we), .o_req_hw_wdata(req_wd), .o_cancel_hw_we(cancel_we), .o_cancel_hw_wdata(cancel_wd),
    .o_confirm_hw_we(confirm_we), .o_confirm_hw_wdata(confirm_wd), .o_done_hw_we(done_we),
    .o_done_hw_wdata(done_wd), .o_cdone_hw_we(cdone_we), .o_cdone_hw_wdata(cdone_wd), .o_fail_hw_we(fail_we),
    .o_fail_hw_wdata(fail_wd), .o_done_hw_set(), .o_cdone_hw_set(), .o_fail_hw_set(), .o_txb_sts_hw_clr(),
    .o_cfd_txb_dreq_data_req(dreq), .o_cfd_txf_sts_full(txf_full), .o_cfd_txf_sts_pidx(txf_pidx),
    .o_cfd_txf_sts_gidx(txf_gidx), .o_cfd_txf_sts_free(txf_free), .o_cfd_txe_sts_full(txe_full),
    .o_cfd_txe_sts_pidx(txe_pidx), .o_cfd_txe_sts_gidx(txe_gidx), .o_cfd_txe_sts_fill(txe_fill),
    .o_txe_ack_hw_we(txe_ack_we), .o_txe_ack_hw_wdata(), .o_evt_tx_done(evt_done), .o_evt_tx_can(evt_can),
    .o_evt_txe_new(evt_new), .o_evt_txe_watermark(evt_wm), .o_evt_txe_full(evt_full), .o_evt_txe_lost(evt_lost),
    .o_evt_ram_flt(evt_flt), .o_tx_fault_addr(fault_addr), .o_ttb_miss_set_bus(miss_set));

  // ------------------------------------------------------------------ helpers
  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL CASE%0d %s t=%0t", CASE, label, $time); end
    else $display("CHECK ok   CASE%0d %s", CASE, label);
  endtask
  task automatic tick; @(posedge clk); #1; endtask
  task automatic ticks(input int n); repeat (n) tick(); endtask
  task automatic clr_cnt;
    n_done = 0; n_can = 0; n_new = 0; n_wm = 0; n_full = 0; n_lost = 0; n_flt = 0; n_rd = 0; n_wr = 0; n_fv = 0;
    n_cdone_we = 0; last_fault = 32'hFFFF_FFFF; sent_w0.delete();
  endtask
  function automatic int words(input int d);
    case (d) 0: return 4; 1: return 5; 2: return 6; 3: return 7; 4: return 8; 5: return 10; 6: return 14;
      default: return 18; endcase
  endfunction
  function automatic int ebytes(input int d); return (words(d) - 2) * 4; endfunction
  function automatic logic [3:0] dlc_of(input int b);
    case (b) 8: return 4'd8; 12: return 4'd9; 16: return 4'd10; 20: return 4'd11; 24: return 4'd12;
      32: return 4'd13; 48: return 4'd14; 64: return 4'd15; default: return (b < 8) ? 4'(b) : 4'd0; endcase
  endfunction
  function automatic int eb(input int n); return int'(txb_start) + n * words(int'(esz)); endfunction
  function automatic logic [31:0] h0(input logic [10:0] id); return {3'b000, id, 18'd0}; endfunction
  // word 1: [31:27] PRIO [26:24] RTL [23] EFC [22] TRTX [21] FDF [20] BRS [19:16] DLC [15:0] marker
  function automatic logic [31:0] h1(input int prio, input int rtl, input bit efc, input bit trtx, input bit fdf,
                                     input int dlc, input logic [15:0] mk);
    return {5'(prio), 3'(rtl), efc, trtx, fdf, 1'b0, 4'(dlc), mk};
  endfunction
  task automatic put(input int n, input logic [31:0] w0, input logic [31:0] w1);
    mem[eb(n)] = w0; mem[eb(n) + 1] = w1;
    for (int k = 0; k < 16; k++) mem[eb(n) + 2 + k] = {8'(n), 8'(k), 16'hD0D0};
  endtask
  task automatic set_req(input logic [31:0] m); @(negedge clk); req = req | m; endtask
  task automatic set_creq(input logic [31:0] m); @(negedge clk); creq = creq | m; endtask
  task automatic wait_cached(input logic [31:0] m);
    cycles = 0;
    while ((((32'(dut.reg_cache_valid)) & m) != m || dut.reg_state != 4'd0) && cycles < 600) begin tick(); cycles++; end
    chk(cycles < 600, $sformatf("headers %h cached", m));
  endtask
  task automatic wait_state(input int s);
    cycles = 0;
    while (dut.reg_state != 4'(s) && cycles < 600) begin @(negedge clk); cycles++; end
    chk(cycles < 600, $sformatf("handler reaches state %0d", s));
  endtask
  task automatic wait_idle;
    cycles = 0;
    while ((dut.reg_state != 4'd0 || req_we || cancel_we) && cycles < 600) begin tick(); cycles++; end
    tick(); tick();
  endtask
  task automatic wait_frame(output bit got);
    cycles = 0;
    while (!frame_valid && cycles < 600) begin @(negedge clk); cycles++; end
    got = frame_valid;
  endtask
  task automatic accept;
    @(negedge clk); frame_ready = 1; @(posedge clk); #1; frame_ready = 0;
  endtask
  // kind: 0 success, 1 cancel, 2 error, 3 lost arbitration, 4 no outcome (trigger expired only)
  task automatic result(input int kind, input bit tv = 0, input int tb = 0, input bit ts = 0, input bit te = 0);
    cycles = 0;
    @(negedge clk);
    while (!result_ready && cycles < 600) begin @(negedge clk); cycles++; end
    chk(result_ready, "result accepted by the handler");
    res_valid = 1; res_success = (kind == 0); res_cancel = (kind == 1); res_err = (kind == 2);
    res_arb_lost = (kind == 3); res_tv = tv; res_tb = 6'(tb); res_ts = ts; res_te = te;
    @(posedge clk); #1;
    res_valid = 0; res_success = 0; res_cancel = 0; res_err = 0; res_arb_lost = 0; res_tv = 0; res_ts = 0; res_te = 0;
  endtask
  task automatic attempt(input int kind);
    bit got;
    wait_frame(got); chk(got, "frame offered"); accept(); result(kind);
  endtask
  task automatic tt_send(input int b, input bit merged, input logic [31:0] s);
    @(negedge clk); tt_buf = 6'(b); tt_merged = merged; tt_tseq = s; tt_valid = 1;
    cycles = 0;
    while (!tt_ready && cycles < 300) begin @(negedge clk); cycles++; end
    chk(tt_ready, $sformatf("trigger descriptor of buffer %0d taken", b));
    @(posedge clk); #1; tt_valid = 0;
  endtask
  task automatic do_reset;
    @(negedge clk); rst_n = 0;
    cdc_ready = 1; srst_req = 0; srst_busy = 0; esz = 0; qmode = 0; fifo_num = 0; ded_num = 8;
    txb_start = 32; txe_mm16 = 1; txe_wm = 0; txe_num = 0; txe_start = 16'd2000;
    req = 0; per = 0; creq = 0; conf = 0; done_r = 0; cdn_r = 0; fail_r = 0; done_ie = IE ? '1 : '0; canc_ie = IE ? '1 : '0;
    retry_max = 0; exp_en = 0; prio_mode = 0; dar = 0; init = 0; mon = 0; rest = 0; bus_off = 0; permit = 0;
    frame_ready = 0; res_valid = 0; res_success = 0; res_cancel = 0; res_err = 0; res_arb_lost = 0;
    res_tv = 0; res_tb = 0; res_ts = 0; res_te = 0;
    tt_valid = 0; tt_merged = 0; tt_seq_valid = 0; tt_mode = 0; tt_buf = 0; tt_tseq = 0; tt_seq = 0;
    txe_ack_go = 0; txe_ack_idx = 0; miss_acc = 0; ram_w = RAMW; err_on = 0; err_addr = 0;
    for (int j = 0; j < 16384; j++) mem[j] = 0;
    repeat (3) @(negedge clk); rst_n = 1; repeat (2) @(negedge clk);
    clr_cnt();
  endtask
  task automatic ack_txe(input int idx);
    @(negedge clk); txe_ack_idx = 6'(idx); txe_ack_go = 1; ticks(3);
  endtask

  // ring model of CASE 11: positions in request order, next position that software fills
  int m_q [$];
  int m_put = 0;
  logic [31:0] m_w0 [0:31];
  int m_seq = 0;
  function automatic int m_free();
    int f = 0;
    while (f < int'(fifo_num)) begin
      foreach (m_q[i]) if (m_q[i] == (m_put + f) % int'(fifo_num)) return f;
      f++;
    end
    return f;
  endfunction
  task automatic chk_fifo(input string s);
    ticks(3);
    chk(int'(txf_pidx) == m_put && int'(txf_free) == m_free() && txf_full == (m_free() == 0),
        $sformatf("%s: put index %0d (%0d) free %0d (%0d) full %b", s, txf_pidx, m_put, txf_free, m_free(), txf_full));
  endtask
  task automatic fifo_req(input int n);
    logic [31:0] m = 0;
    for (int k = 0; k < n; k++) begin
      // header only: put() writes 16 data words, which would cover the headers of the next elements
      mem[eb(int'(ded_num) + m_put)] = h0(11'(m_seq)); mem[eb(int'(ded_num) + m_put) + 1] = 32'd0;
      m_w0[m_put] = h0(11'(m_seq)); m_seq++;
      m[int'(ded_num) + m_put] = 1; m_q.push_back(m_put);
      m_put = (m_put + 1) % int'(fifo_num);
    end
    set_req(m);
  endtask
  task automatic fifo_send(input string s);
    int p;
    p = m_q.pop_front();
    clr_cnt(); permit = 1; wait_frame(got);
    chk(got && frame[31:0] == m_w0[p], $sformatf("%s: buffer at position %0d sent, id %0h (%0h)", s, p, frame[28:18], m_w0[p][28:18]));
    accept(); permit = 0; result(0); wait_idle();
  endtask

  bit got;
  int lim, exp_b;
  logic [31:0] w;
  int lims [7] = '{0, 0, 1, 2, 3, 7, 15};

  initial begin
    clr_cnt();
    do_reset();
    case (CASE)
      // ---------------------------------------------------------------- CASE 1 element sizes
      1: begin
        for (int d = 0; d < 8; d++) begin
          do_reset(); esz = 3'(d); ded_num = 4;
          put(1, h0(11'h101 + 11'(d)), h1(0, 0, 0, 0, 1, 15, 16'h1234));
          set_req(32'h2); wait_cached(32'h2); clr_cnt();
          permit = 1; wait_frame(got);
          exp_b = (ebytes(d) < DATA_MAX) ? ebytes(d) : DATA_MAX;
          chk(got && frame[31:0] == mem[eb(1)], $sformatf("dsz %0d: buffer 1 at start + %0d words", d, words(d)));
          chk(frame[51:48] == dlc_of(exp_b), $sformatf("dsz %0d: DLC 15 cut to %0d bytes (DLC %0d), got %0d", d, exp_b,
              dlc_of(exp_b), frame[51:48]));
          chk(n_rd == exp_b / 4, $sformatf("dsz %0d: %0d data words read, got %0d", d, exp_b / 4, n_rd));
          w = 0;
          for (int k = 0; k < DATA_MAX / 4; k++)
            if (frame[128 + 32*k +: 32] != ((k < exp_b / 4) ? mem[eb(1) + 2 + k] : 32'd0)) w++;
          chk(w == 0, $sformatf("dsz %0d: payload words equal to the element, rest zero", d));
          accept(); result(0); wait_idle();
          chk(done_r[1] && req[1] == 0, $sformatf("dsz %0d: done set and request cleared", d));
        end
        // Classic frame with DLC 12 in a 64-byte element: 8 bytes (ISO 11898-1 DLC 9..15 = 8 bytes in Classic)
        do_reset(); esz = 3'd7; ded_num = 4;
        put(0, h0(11'h055), h1(0, 0, 0, 0, 0, 12, 16'h0));
        set_req(32'h1); wait_cached(32'h1); clr_cnt(); permit = 1; wait_frame(got);
        chk(got && frame[51:48] == 4'd8 && n_rd == 2, "Classic DLC 12: DLC 8 sent, 2 data words read");
        // remote frame: no data word is read, DLC kept
        do_reset(); ded_num = 4;
        put(2, h0(11'h066) | 32'h2000_0000, h1(0, 0, 0, 0, 0, 4, 16'h0));
        set_req(32'h4); wait_cached(32'h4); clr_cnt(); permit = 1; wait_frame(got);
        chk(got && frame[51:48] == 4'd4 && n_rd == 0 && frame[29], "remote frame: no data read, DLC 4 kept");
        // DLC sweep 0..15, Classic and FD, 64-byte element (ISO 11898-1 DLC coding, HDS 10.12.1)
        for (int fd = 0; fd < 2; fd++) begin
          for (int dlc = 0; dlc < 16; dlc++) begin
            int nb, xd;
            do_reset(); esz = 3'd7; ded_num = 4;
            put(1, h0(11'h200 + 11'(dlc)), h1(0, 0, 0, 0, fd, dlc, 16'h0));
            set_req(32'h2); wait_cached(32'h2); clr_cnt(); permit = 1; wait_frame(got);
            nb = (dlc <= 8) ? dlc : (fd == 0) ? 8 : (dlc == 9) ? 12 : (dlc == 10) ? 16 : (dlc == 11) ? 20 :
                 (dlc == 12) ? 24 : (dlc == 13) ? 32 : (dlc == 14) ? 48 : 64;
            xd = (fd == 0 && dlc > 8) ? 8 : dlc;
            if (nb > DATA_MAX) begin nb = DATA_MAX; xd = dlc_of(DATA_MAX); end
            chk(got && frame[51:48] == 4'(xd) && n_rd == (nb + 3) / 4,
                $sformatf("%s DLC %0d: DLC %0d sent, %0d data words read (got DLC %0d, %0d reads)", fd ? "FD" : "Classic",
                          dlc, xd, (nb + 3) / 4, frame[51:48], n_rd));
            accept(); result(0); wait_idle();
          end
        end
      end
      // ---------------------------------------------------------------- CASE 2 FIFO, queue, priority
      2: begin
        do_reset(); ded_num = 2; fifo_num = 4; ticks(2);
        chk(txf_free == 6'd4 && !txf_full && txf_pidx == 0 && txf_gidx == 0, "empty Tx FIFO: free 4, not full");
        put(2, h0(11'h300), h1(0, 0, 0, 0, 0, 0, 0)); put(3, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0));
        put(4, h0(11'h200), h1(0, 0, 0, 0, 0, 0, 0)); put(5, h0(11'h050), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h3C); wait_cached(32'h3C);
        chk(txf_free == 0 && txf_full && txf_pidx == 0, "four FIFO requests: full, free 0, put index wrapped to 0");
        permit = 1;
        for (int k = 0; k < 4; k++) begin
          wait_frame(got);
          chk(got && frame[31:0] == mem[eb(2 + k)], $sformatf("FIFO sends buffer %0d (buffer order, not identifier)", 2 + k));
          accept(); result(0); wait_idle();
          chk(txf_gidx == 5'((k + 1) % 4), $sformatf("get index %0d after buffer %0d", (k + 1) % 4, 2 + k));
        end
        chk(txf_free == 4 && !txf_full, "FIFO empty again");
        // head from a moved get index: buffer 3 (get index 1) before buffer 2
        do_reset(); ded_num = 2; fifo_num = 4;
        put(2, h0(11'h300), h1(0, 0, 0, 0, 0, 0, 0)); put(3, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h4); permit = 1; attempt(0); wait_idle();
        chk(txf_gidx == 1, "get index 1 after buffer 2");
        permit = 0; set_req(32'hC); wait_cached(32'hC); clr_cnt(); permit = 1;
        attempt(0); wait_idle(); attempt(0); wait_idle();
        chk(sent_w0.size() == 2 && sent_w0[0] == mem[eb(3)] && sent_w0[1] == mem[eb(2)],
            "FIFO head starts at the get index: buffer 3 then buffer 2");
        // cancel inside the FIFO: the head moves over a buffer without request
        do_reset(); ded_num = 2; fifo_num = 4;
        put(2, h0(11'h300), h1(0, 0, 0, 0, 0, 0, 0)); put(3, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'hC); wait_cached(32'hC); set_creq(32'h4); wait_idle();
        chk(cdn_r[2] && !req[2], "FIFO buffer 2 cancelled");
        permit = 1; wait_frame(got);
        chk(got && frame[31:0] == mem[eb(3)], "the FIFO head skips the cancelled buffer");
        accept(); result(0); wait_idle();
        chk(txf_gidx == 2, "get index after buffer 3 is 2");
        // stale get index: the FIFO is made smaller while the get index is above the new size
        do_reset(); ded_num = 2; fifo_num = 4;
        for (int k = 0; k < 3; k++) put(2 + k, h0(11'h300 + 11'(k)), h1(0, 0, 0, 0, 0, 0, 0));
        permit = 1;
        for (int k = 0; k < 3; k++) begin set_req(32'h4 << k); attempt(0); wait_idle(); end
        chk(txf_gidx == 3, "get index 3 after three FIFO frames");
        permit = 0; fifo_num = 2; clr_cnt(); set_req(32'hC); wait_cached(32'hC); permit = 1;
        attempt(0); wait_idle(); attempt(0); wait_idle(); ticks(10);
        chk(sent_w0.size() == 2 && ((sent_w0[0] == mem[eb(2)] && sent_w0[1] == mem[eb(3)]) ||
                                    (sent_w0[0] == mem[eb(3)] && sent_w0[1] == mem[eb(2)])) && !frame_valid && req == 0,
            "FIFO size 2 with a stale get index 3: both FIFO buffers sent once, nothing else");
        // queue: order by identifier
        do_reset(); ded_num = 2; fifo_num = 4; qmode = 1;
        put(2, h0(11'h300), h1(0, 0, 0, 0, 0, 0, 0)); put(3, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0));
        put(4, h0(11'h200), h1(0, 0, 0, 0, 0, 0, 0)); put(5, h0(11'h050), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h3C); wait_cached(32'h3C); clr_cnt(); permit = 1;
        for (int k = 0; k < 4; k++) begin attempt(0); wait_idle(); end
        chk(sent_w0.size() == 4 && sent_w0[0] == mem[eb(5)] && sent_w0[1] == mem[eb(3)] && sent_w0[2] == mem[eb(4)] &&
            sent_w0[3] == mem[eb(2)], "queue sends by identifier: 0x050, 0x100, 0x200, 0x300");
        chk(txf_gidx == 0, "queue mode leaves the get index");
        // fixed priority set by software (prio_mode = 1): PRIO decides, identifier ignored
        do_reset(); ded_num = 4; prio_mode = 1;
        put(0, h0(11'h010), h1(3, 0, 0, 0, 0, 0, 0)); put(1, h0(11'h020), h1(1, 0, 0, 0, 0, 0, 0));
        put(2, h0(11'h030), h1(2, 0, 0, 0, 0, 0, 0)); put(3, h0(11'h040), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'hF); wait_cached(32'hF); clr_cnt(); permit = 1;
        for (int k = 0; k < 4; k++) begin attempt(0); wait_idle(); end
        chk(sent_w0.size() == 4 && sent_w0[0] == mem[eb(3)] && sent_w0[1] == mem[eb(1)] && sent_w0[2] == mem[eb(2)] &&
            sent_w0[3] == mem[eb(0)], "prio_mode 1: order PRIO 0, 1, 2, 3");
        // express buffer: buffer 0 first whatever its identifier
        do_reset(); ded_num = 4; exp_en = 1;
        put(0, h0(11'h7FF), h1(0, 0, 0, 0, 0, 0, 0)); put(1, h0(11'h001), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h3); wait_cached(32'h3); clr_cnt(); permit = 1;
        attempt(0); wait_idle(); attempt(0); wait_idle();
        chk(sent_w0.size() == 2 && sent_w0[0] == mem[eb(0)] && sent_w0[1] == mem[eb(1)],
            "express buffer 0 (id 0x7FF) before buffer 1 (id 0x001)");
      end
      // ---------------------------------------------------------------- CASE 3 cancellation
      3: begin
        // a) during the read of header word 0, canc_ie = 1
        do_reset(); ram_w = 2; put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0));
        set_req(32'h2); wait_state(2); creq = creq | 32'h2; wait_idle();
        permit = 1; ticks(40);
        chk(cdn_r[1] && !req[1] && !creq[1] && n_can == IE && n_fv == 0,
            "cancel during header word 0: cdone, tx_can, request and cancel cleared, nothing sent");
        // b) during the read of header word 1, canc_ie = 0
        do_reset(); ram_w = 2; canc_ie = 0; put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0));
        set_req(32'h2); wait_state(4); creq = creq | 32'h2; wait_idle();
        permit = 1; ticks(40);
        chk(cdn_r[1] && !req[1] && n_can == 0 && n_fv == 0 && !dut.reg_cache_valid[1],
            "cancel during header word 1: cdone, no tx_can (canc_ie 0), entry not valid, nothing sent");
        // b2) during the read of header word 1, canc_ie = 1
        do_reset(); ram_w = 2; canc_ie = 32'h2; put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0));
        set_req(32'h2); wait_state(4); creq = creq | 32'h2; wait_idle(); ticks(10);
        chk(cdn_r[1] && !req[1] && n_can == 1 && n_fv == 0, "cancel during header word 1 with canc_ie 1: cdone and tx_can");
        // b3) a cancel bit without request is cleared by hardware and does not cancel a later request (BUG-208)
        do_reset(); put(3, h0(11'h133), h1(0, 0, 0, 0, 0, 0, 0)); set_creq(32'h8); ticks(6);
        chk(!creq[3] && !cdn_r[3] && n_can == 0, "cancel without request: cancel bit cleared, no cdone, no tx_can");
        set_req(32'h8); permit = 1; attempt(0); wait_idle();
        chk(done_r[3] && !cdn_r[3], "a later request of the same buffer is sent");
        // c) during the data fetch
        do_reset(); ram_w = 2; put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0));
        set_req(32'h2); wait_cached(32'h2); permit = 1; wait_state(6); creq = creq | 32'h2; wait_idle(); ticks(20);
        chk(cdn_r[1] && !req[1] && n_can == IE && n_fv == 0, "cancel during the data fetch: cdone, tx_can, nothing sent");
        // d) late cancel in the send-commit state, then success: done, event type 10
        do_reset(); txe_num = 4; put(1, h0(11'h111), h1(0, 0, 1, 0, 0, 1, 16'h00AB));
        set_req(32'h2); wait_cached(32'h2); permit = 1; wait_frame(got);
        set_creq(32'h2); ticks(5);
        chk(frame_valid && frame[31:0] == mem[eb(1)], "late cancel does not withdraw the offered frame");
        accept(); result(0); wait_idle(); ticks(5);
        chk(done_r[1] && !cdn_r[1] && !req[1] && !creq[1], "late cancel then success: done, no cdone, request and cancel cleared");
        chk(mem[2001][23:22] == 2'b10, $sformatf("Tx event of a late-cancelled sent frame has type 10 (word1 %h)", mem[2001]));
        // e) cancel in the result state, then an error: cdone, no fail, no retry
        do_reset(); put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h2); wait_cached(32'h2); permit = 1; wait_frame(got); accept(); clr_cnt();
        set_creq(32'h2); result(2); wait_idle(); ticks(20);
        chk(cdn_r[1] && !fail_r[1] && !req[1] && n_can == IE && n_fv == 0,
            "late cancel then error: cdone and tx_can, no fail, no retry");
        // f) late cancel then lost arbitration: cancelled, not offered again
        do_reset(); put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h2); wait_cached(32'h2); permit = 1; wait_frame(got); set_creq(32'h2); accept(); clr_cnt();
        result(3); wait_idle(); ticks(20);
        chk(cdn_r[1] && !req[1] && n_fv == 0 && !fail_r[1], "late cancel then lost arbitration: cdone, request cleared, no re-offer");
        // g) cancel result from the frame engine
        do_reset(); put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h2); wait_cached(32'h2); permit = 1; wait_frame(got); accept(); result(1); wait_idle();
        chk(cdn_r[1] && !req[1] && n_can == IE && !done_r[1], "cancel result: cdone, tx_can, no done");
        // h) cancel of a cached request in idle, canc_ie 0 then 1
        do_reset(); canc_ie = 32'h1; put(0, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0)); put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h3); wait_cached(32'h3); set_creq(32'h2); wait_idle();
        chk(cdn_r[1] && !req[1] && n_can == 0, "idle cancel with canc_ie 0: cdone, no tx_can");
        set_creq(32'h1); wait_idle();
        chk(cdn_r[0] && !req[0] && n_can == 1, "idle cancel with canc_ie 1: cdone and tx_can");
      end
      // ---------------------------------------------------------------- CASE 4 RAM errors and range faults
      4: begin
        // a) header word 0
        do_reset(); put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0)); err_on = 1; err_addr = eb(1);
        set_req(32'h2); wait_idle(); permit = 1; ticks(30);
        chk(n_flt == 1 && last_fault == eb(1) && cdn_r[1] && !req[1] && n_can == IE && n_fv == 0,
            "RAM error on header word 0: ram_flt at the word, cdone, tx_can, request cleared, nothing sent");
        // b) header word 1, canc_ie 0
        do_reset(); canc_ie = 0; put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0)); err_on = 1; err_addr = eb(1) + 1;
        set_req(32'h2); wait_idle(); permit = 1; ticks(30);
        chk(n_flt == 1 && last_fault == eb(1) + 1 && cdn_r[1] && !req[1] && n_can == 0 && n_fv == 0,
            "RAM error on header word 1: ram_flt, cdone, no tx_can (canc_ie 0), nothing sent");
        // c) second data word
        do_reset(); put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0));
        set_req(32'h2); wait_cached(32'h2); err_on = 1; err_addr = eb(1) + 3; permit = 1; wait_idle(); ticks(20);
        chk(n_flt == 1 && last_fault == eb(1) + 3 && cdn_r[1] && !req[1] && n_can == IE && n_fv == 0 && !fail_r[1],
            "RAM error on a data word: ram_flt, cdone, tx_can, no fail, nothing sent");
        // d) each Tx event word: the frame stays done, the event is lost
        for (int k = 0; k < 3; k++) begin
          do_reset(); txe_num = 4; put(0, h0(11'h100), h1(0, 0, 1, 0, 0, 0, 16'h0011));
          set_req(32'h1); wait_cached(32'h1); err_on = 1; err_addr = 2000 + k; permit = 1; attempt(0); wait_idle();
          chk(done_r[0] && !req[0] && n_lost == 1 && n_flt == 1 && last_fault == 2000 + k && n_new == 0 &&
              txe_pidx == 0 && txe_fill == 0, $sformatf("RAM error on Tx event word %0d: done kept, txe_lst, ram_flt, no push", k));
        end
        // e) section span above the RAM: no RAM access, cancelled before start
        do_reset(); ded_num = 4; txb_start = 16'(MLIM - 10);
        set_req(32'h1); wait_idle(); permit = 1; ticks(20);
        chk(n_flt == 1 && last_fault == MLIM - 10 && cdn_r[0] && !req[0] && n_can == IE && n_rd == 0 && n_fv == 0,
            "Tx section beyond the RAM: ram_flt at the buffer base, cdone, tx_can, no RAM read");
        // f) buffer outside the configured split and beyond the RAM
        do_reset(); ded_num = 2; txb_start = 16'(MLIM - 8);
        set_req(32'h20); wait_idle(); ticks(5);
        chk(n_flt == 1 && last_fault == MLIM - 8 + 5 * 4 && cdn_r[5] && !req[5] && n_rd == 0,
            "buffer 5 beyond the RAM: ram_flt at its base, cdone, no RAM read");
        // g) the section moved after the header was cached: range fault at the selection (HDS 10.12.5 step 3)
        do_reset(); ded_num = 4; put(3, h0(11'h103), h1(0, 0, 0, 0, 0, 8, 0));
        set_req(32'h8); wait_cached(32'h8); txb_start = 16'(MLIM - 8); clr_cnt(); permit = 1; wait_idle(); ticks(20);
        chk(n_flt == 1 && last_fault == MLIM - 8 + 3 * 4 && cdn_r[3] && !req[3] && n_fv == 0 && n_rd == 0,
            "range fault at the selection: ram_flt, cdone, request cleared, nothing fetched or sent");
        chk(n_can == IE, "range fault at the selection raises tx_can with canc_ie (HDS 10.12.5 step 3)");
        // h) event section beyond the RAM: the frame is done, the event is lost with ram_flt
        do_reset(); txe_num = 1; txe_start = 16'(MLIM - 1); put(0, h0(11'h100), h1(0, 0, 1, 0, 0, 0, 0));
        set_req(32'h1); permit = 1; attempt(0); wait_idle();
        chk(done_r[0] && n_lost == 1 && n_flt == 1 && last_fault == MLIM - 1 && n_wr == 0,
            "Tx event section beyond the RAM: done kept, txe_lst and ram_flt, no write");
        // i) event FIFO full: the second event is lost and full is reported
        do_reset(); txe_num = 1; put(0, h0(11'h100), h1(0, 0, 1, 0, 0, 0, 0));
        set_req(32'h1); permit = 1; attempt(0); wait_idle();
        chk(n_new == 1 && n_full == 1 && txe_full && n_lost == 0, "one-element event FIFO: first event stored, full");
        set_req(32'h1); attempt(0); wait_idle();
        chk(done_r[0] && n_new == 1 && n_lost == 1 && n_full == 2, "event FIFO full: event lost, txe_lst and txe_full");
        // j) event FIFO size above PARA_CANFD_TXE_MAX or 0: the event is lost, no full event
        do_reset(); txe_num = 6'(TXE_MAX + 1); put(0, h0(11'h100), h1(0, 0, 1, 0, 0, 0, 0));
        set_req(32'h1); permit = 1; attempt(0); wait_idle();
        chk(done_r[0] && n_lost == 1 && n_full == 0 && n_wr == 0, "event FIFO size above TXE_MAX: event lost, no full, no write");
        do_reset(); txe_num = 0; put(0, h0(11'h100), h1(0, 0, 1, 0, 0, 0, 0));
        set_req(32'h1); permit = 1; attempt(0); wait_idle();
        chk(done_r[0] && n_lost == 1 && n_full == 0 && n_wr == 0, "event FIFO size 0: event lost, no full, no write");
      end
      // ---------------------------------------------------------------- CASE 5 retransmission limit
      5: begin
        for (int c = 1; c < 7; c++) begin
          do_reset(); put(0, h0(11'h100), h1(0, c, 0, 0, 0, 0, 0));
          set_req(32'h1); permit = 1;
          for (int a = 0; a <= lims[c]; a++) begin
            attempt(2); wait_idle();
            if (a < lims[c]) begin
              if (!req[0] || fail_r[0]) chk(0, $sformatf("RTL %0d: request kept after error %0d", c, a + 1));
            end
          end
          chk(!req[0] && fail_r[0] && cdn_r[0] && n_can == IE && !done_r[0],
              $sformatf("RTL %0d: %0d retransmissions, then fail, cdone and tx_can", c, lims[c]));
        end
        // RTL 0 takes retry_max
        do_reset(); retry_max = 2; put(0, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0)); set_req(32'h1); permit = 1;
        attempt(2); wait_idle(); attempt(2); wait_idle();
        chk(req[0] && !fail_r[0], "RTL 0, retry_max 2: request kept after 2 errors");
        attempt(2); wait_idle();
        chk(!req[0] && fail_r[0] && cdn_r[0], "RTL 0, retry_max 2: fail after the third error");
        // RTL 0 with retry_max 0 and RTL 7: unlimited
        for (int c = 0; c < 8; c += 7) begin
          do_reset(); put(0, h0(11'h100), h1(0, c, 0, 0, 0, 0, 0)); set_req(32'h1); permit = 1;
          for (int a = 0; a < 20; a++) begin attempt(2); wait_idle(); end
          chk(req[0] && !fail_r[0], $sformatf("RTL %0d: unlimited retransmission, request kept after 20 errors", c));
          attempt(0); wait_idle();
          chk(!req[0] && done_r[0] && !fail_r[0], $sformatf("RTL %0d: success after the errors", c));
        end
        // lost arbitration does not count, the same frame is offered again without a new scan
        do_reset(); put(0, h0(11'h200), h1(0, 2, 0, 0, 0, 0, 0)); put(1, h0(11'h001), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h1); permit = 1; attempt(2); wait_idle();
        wait_frame(got); accept();
        set_req(32'h2);                                   // higher-priority request after the choice
        result(3); wait_frame(got);
        chk(got && frame[31:0] == mem[eb(0)] && dut.reg_state == 4'd7, "lost arbitration: the held frame is offered again");
        accept(); result(3); attempt(3);
        chk(req[0] && !fail_r[0], "RTL 2 (limit 1): one error and lost arbitrations, request kept");
        wait_frame(got); chk(got && frame[31:0] == mem[eb(0)], "still the held frame after three lost arbitrations");
        accept(); result(2); wait_idle();
        chk(!req[0] && fail_r[0] && cdn_r[0], "second error exceeds limit 1: fail");
        // dar: error -> fail and cdone; lost arbitration -> cdone only
        do_reset(); dar = 1; put(0, h0(11'h100), h1(0, 7, 0, 0, 0, 0, 0)); set_req(32'h1); permit = 1;
        attempt(2); wait_idle();
        chk(!req[0] && fail_r[0] && cdn_r[0], "dar: one error gives fail and cdone");
        do_reset(); dar = 1; put(0, h0(11'h100), h1(0, 7, 0, 0, 0, 0, 0)); set_req(32'h1); permit = 1;
        attempt(3); wait_idle();
        chk(!req[0] && !fail_r[0] && cdn_r[0], "dar: lost arbitration gives cdone only");
      end
      // ---------------------------------------------------------------- CASE 6 Tx event FIFO
      6: begin
        do_reset(); txe_num = 4; txe_wm = 2; txe_mm16 = 1; ded_num = 4;
        for (int k = 0; k < 4; k++) begin
          put(0, h0(11'h100 + 11'(k)), h1(0, 0, 1, 0, 0, 3, 16'hBE00 + 16'(k)));
          set_req(32'h1); permit = 1; attempt(0); wait_idle(); permit = 0;
        end
        if (TXEVT_EN == 1) begin
          chk(n_new == 4 && n_wm == 1 && n_full == 1 && txe_fill == 4 && txe_pidx == 0 && txe_full,
              $sformatf("4 events: new 4, wm once, full once, fill 4, put index wrapped (new %0d wm %0d full %0d fill %0d pidx %0d)",
                        n_new, n_wm, n_full, txe_fill, txe_pidx));
          w = 0;
          for (int k = 0; k < 4; k++)
            if (mem[2000 + 3*k] != h0(11'h100 + 11'(k)) || mem[2001 + 3*k] != {8'd0, 2'b01, 2'b00, 4'd3, 16'hBE00 + 16'(k)} ||
                mem[2002 + 3*k] != 32'h1234_5678) w++;
          chk(w == 0, "event elements: word 0, type 01 with DLC and 16-bit marker, time stamp");
          put(0, h0(11'h120), h1(0, 0, 1, 0, 0, 0, 0)); set_req(32'h1); permit = 1; attempt(0); wait_idle(); permit = 0;
          chk(done_r[0] && n_lost == 1 && txe_fill == 4, "fifth event lost, frame done");
          ack_txe(1);
          chk(txe_fill == 2 && txe_gidx == 2, "acknowledge index 1: fill 2, get index 2");
          ack_txe(0);
          chk(txe_fill == 2 && txe_gidx == 2, "acknowledge of 3 entries with fill 2 is ignored");
          ack_txe(5);
          chk(txe_fill == 2 && txe_gidx == 2, "acknowledge index 5 >= num is ignored");
          ack_txe(3);
          chk(txe_fill == 0 && txe_gidx == 0, "acknowledge of the last index wraps the get index to 0");
          txe_mm16 = 0;
          for (int k = 0; k < 3; k++) begin
            put(0, h0(11'h130), h1(0, 0, 1, 0, 0, 0, 16'hCAFE)); set_req(32'h1); permit = 1; attempt(0); wait_idle(); permit = 0;
          end
          chk(mem[2001][15:0] == 16'h00FE, "mm16 = 0: only the low marker byte in the event");
          ack_txe(0);
          chk(txe_fill == 2 && txe_gidx == 1, "acknowledge index 0: fill 2, get index 1");
          for (int k = 0; k < 2; k++) begin
            set_req(32'h1); permit = 1; attempt(0); wait_idle(); permit = 0;
          end
          ack_txe(0);
          chk(txe_fill == 0 && txe_gidx == 1, "acknowledge across the wrap (get 1, index 0) frees 4 entries");
        end else begin
          chk(n_new == 0 && n_lost == 0 && n_wr == 0 && done_r[0], "PARA_CANFD_TXEVT_EN = 0: no event write, frames done");
        end
      end
      // ---------------------------------------------------------------- CASE 7 trigger transmit
      7: begin
        do_reset(); ded_num = 4; put(1, h0(11'h121), h1(0, 0, 0, 1, 0, 2, 0));
        set_req(32'h2); wait_cached(32'h2); permit = 1; ticks(40);
        if (TRTX_EN == 1) begin
          chk(dreq[1] && n_fv == 0, "TRTX buffer cached: data request set, not a candidate");
          @(negedge clk); conf = conf | 32'h2; ticks(3);
          chk(!dreq[1], "confirm: data request cleared");
          wait_frame(got);
          chk(got && frame[31:0] == mem[eb(1)], "confirmed TRTX buffer sent");
          ticks(3); chk(!conf[1], "confirm bit cleared by hardware when taken");
          accept(); result(0); wait_idle();
          chk(done_r[1] && !req[1], "TRTX buffer done");
          // the unconfirmed buffer does not block the others
          put(2, h0(11'h122), h1(0, 0, 0, 0, 0, 0, 0)); put(1, h0(11'h001), h1(0, 0, 0, 1, 0, 0, 0));
          clr_cnt(); set_req(32'h6); wait_cached(32'h6); wait_frame(got);
          chk(got && frame[31:0] == mem[eb(2)] && dreq == 32'h2, "unconfirmed TRTX buffer 1 does not block buffer 2");
        end else begin
          chk(dreq == 0 && n_fv > 0, "PARA_CANFD_TRTX_EN = 0: no data request, the buffer is sent");
        end
      end
      // ---------------------------------------------------------------- CASE 8 TTCAN triggers
      8: begin
        // a) current single trigger
        do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h2); wait_cached(32'h2); permit = 1; ticks(20);
        chk(n_fv == 0, "TT mode: no frame without a trigger");
        tt_send(1, 0, 10); wait_frame(got);
        chk(got && tag_valid && tag_buf == 1 && tag_seq == 10, "trigger of buffer 1: frame with the trigger tag");
        accept(); result(0, 1, 1, 1, 0); wait_idle();
        chk(done_r[1] && !req[1] && miss_acc == 0, "triggered frame done, no miss");
        // b) stale descriptor -> miss; c) buffer 40 -> no miss; d) no request -> miss
        set_req(32'h2); wait_cached(32'h2); clr_cnt();
        tt_send(1, 0, 9); ticks(10);
        chk(miss_acc == 32'h2 && n_fv == 0, "stale descriptor: miss of buffer 1, nothing sent");
        miss_acc = 0; tt_send(40, 0, 10); ticks(10);
        chk(miss_acc == 0 && n_fv == 0, "descriptor of a buffer number above 31: no miss bit, nothing sent");
        tt_send(2, 0, 10); ticks(10);
        chk(miss_acc == 32'h4 && n_fv == 0, "descriptor of buffer 2 without request: miss");
        // e) pending trigger expires in idle (Tx_Enable closes before the selection)
        miss_acc = 0; tt_send(1, 0, 10); permit = 0; ticks(10);
        chk(miss_acc == 32'h2 && req[1] && n_fv == 0, "pending trigger expired in idle: miss, request kept");
        // f) pending trigger expires while the header is read (word 0 and word 1), and with a RAM error
        for (int st = 2; st <= 4; st += 2) begin
          for (int e = 0; e < 2; e++) begin
            do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; ram_w = 3;
            put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
            if (e) begin err_on = 1; err_addr = eb(1) + (st == 4 ? 1 : 0); end
            @(negedge clk); req = 32'h2; tt_buf = 1; tt_merged = 0; tt_tseq = 10; tt_valid = 1;
            @(posedge clk); #1; tt_valid = 0;
            wait_state(st); permit = 0; wait_idle();
            chk(miss_acc == 32'h2 && n_fv == 0 && (e ? (n_flt == 1 && cdn_r[1]) : (req[1] && n_flt == 0)),
                $sformatf("pending trigger expired in state %0d%s: miss%s", st, e ? " with RAM error" : "",
                          e ? ", ram_flt and cdone" : ", request kept"));
          end
        end
        // g) active trigger expires during the data fetch; h) in the send state; i) by the result
        for (int st = 6; st <= 8; st++) begin
          do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; ram_w = (st == 6) ? 3 : 0;
          put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 8, 0));
          set_req(32'h2); wait_cached(32'h2); tt_send(1, 0, 10);
          if (st == 6) begin wait_state(6); tt_seq = 11; end
          if (st == 7) begin wait_frame(got); tt_seq = 11; end
          if (st == 8) begin wait_frame(got); accept(); result(4, 1, 1, 0, 1); end
          wait_idle(); ticks(5);
          chk(miss_acc == 32'h2 && req[1] && !done_r[1] && !fail_r[1] && !frame_valid,
              $sformatf("active trigger expired in state %0d: miss, request kept, nothing completed", st));
        end
        // j) merged window, error after the start: retry kept in the window; expiry in idle; started -> no miss
        for (int s = 0; s < 2; s++) begin
          do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
          set_req(32'h2); wait_cached(32'h2); tt_send(1, 1, 10); wait_frame(got); accept();
          init = 1;                                         // gate closed: the retry waits in idle
          result(2, 1, 1, s, 0); ticks(5);
          chk(req[1] && dut.reg_active_tt_trigger, $sformatf("merged window, error (started %0d): trigger kept for a retry", s));
          init = 0; permit = 0; ticks(5);
          chk(!dut.reg_active_tt_trigger && (miss_acc == (s ? 32'h0 : 32'h2)) && req[1],
              $sformatf("retry window closed in idle: %s", s ? "started, no miss" : "miss"));
        end
        // j2) merged window, started, the retry expires in the data fetch (0), in the send state (1), by a no-start result (2)
        for (int t = 0; t < 3; t++) begin
          do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 8, 0));
          set_req(32'h2); wait_cached(32'h2); tt_send(1, 1, 10); wait_frame(got); accept();
          init = 1; result(2, 1, 1, 1, 0); ticks(5);
          if (t == 0) ram_w = 3;
          clr_cnt(); init = 0;
          if (t == 0) begin wait_state(6); tt_seq = 11; end
          if (t == 1) begin wait_frame(got); tt_seq = 11; end
          if (t == 2) begin wait_frame(got); accept(); result(4, 1, 1, 0, 1); end
          wait_idle(); ticks(5);
          chk(miss_acc == 0 && !dut.reg_active_tt_trigger && !frame_valid && req[1] && !done_r[1],
              $sformatf("started merged trigger, retry expired %s: no miss, trigger dropped, request kept",
                        t == 0 ? "in the data fetch" : t == 1 ? "in the send state" : "by a no-start result"));
        end
        // j3) RAM error in the data fetch of an expired single trigger that never started: miss and cancelled-before-start
        do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 8, 0));
        set_req(32'h2); wait_cached(32'h2); ram_w = 3; err_on = 1; err_addr = eb(1) + 2; tt_send(1, 0, 10);
        wait_state(6); tt_seq = 11; wait_idle(); ticks(3);
        chk(miss_acc == 32'h2 && cdn_r[1] && !req[1] && n_flt == 1 && n_fv == 0,
            "RAM error of an expired trigger fetch: miss, cdone, ram_flt, nothing sent");
        // j4) periodic buffer without request and without a cached header: the trigger fetches the header first
        // (the periodic bit and the descriptor arrive in the same clock, so the trigger is active before the header is cached)
        do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1;
        put(1, h0(11'h121), h1(0, 0, 0, 0, 0, 1, 0));
        @(negedge clk); per = 32'h2; tt_buf = 6'd1; tt_merged = 0; tt_tseq = 10; tt_valid = 1;
        cycles = 0;
        while (!tt_ready && cycles < 300) begin @(negedge clk); cycles++; end
        @(posedge clk); #1; tt_valid = 0;
        chk(cycles == 0, "descriptor taken in the clock in which the periodic bit is set");
        wait_frame(got);
        chk(got && frame[31:0] == mem[eb(1)], "periodic trigger with an empty header cache: header fetched, frame sent");
        accept(); result(0, 1, 1, 1, 0); wait_idle();
        chk(miss_acc == 0 && !dut.reg_active_tt_trigger, "periodic trigger served, no miss");
        // j5) the periodic mark is removed while a started merged trigger waits for its retry: no frame without a
        //     request or a periodic mark; the window end drops the trigger without a miss (it started)
        do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; per = 32'h2;
        put(1, h0(11'h131), h1(0, 0, 0, 0, 0, 0, 0)); ticks(10);
        tt_send(1, 1, 10); wait_frame(got); accept();
        init = 1; result(2, 1, 1, 1, 0); ticks(5);
        chk(dut.reg_active_tt_trigger, "periodic merged trigger kept for a retry after an error");
        per = 0; ticks(5); clr_cnt(); init = 0; ticks(40);
        chk(n_fv == 0, "periodic mark removed: no frame offered for the retry");
        permit = 0; ticks(5);
        chk(!dut.reg_active_tt_trigger && miss_acc == 0 && dut.reg_state == 4'd0, "window end: trigger dropped, no miss, handler idle");
        // k) cancel of the active trigger buffer while it waits in idle
        do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h2); wait_cached(32'h2); tt_send(1, 1, 10); wait_frame(got); accept();
        init = 1; result(2, 1, 1, 1, 0); ticks(3); set_creq(32'h2); wait_idle();
        chk(cdn_r[1] && !req[1] && !dut.reg_active_tt_trigger && miss_acc == 0, "cancel of the waiting trigger buffer");
        // l) single trigger: error and lost arbitration are not retried in the window
        for (int k = 2; k <= 3; k++) begin
          do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
          set_req(32'h2); wait_cached(32'h2); tt_send(1, 0, 10); wait_frame(got); accept(); result(k, 1, 1, 1, 0);
          clr_cnt(); ticks(30);
          chk(req[1] && !fail_r[1] && !cdn_r[1] && n_fv == 0, $sformatf("single trigger, %s: no retry, request kept",
              k == 2 ? "error" : "lost arbitration"));
        end
        // m) merged window with a buffer without request: miss at the window end unless a frame started
        // s 0: not offered to the bus before the end; s 1: done inside the window; s 2: window ends while the frame is on
        // the bus, the result reports a started frame; s 3: same, the result is a no-start expiry
        for (int s = 0; s < 4; s++) begin
          do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
          set_req(32'h2); wait_cached(32'h2); frame_ready = 0;
          tt_send(1, 1, 10); tt_send(2, 0, 10);
          wait_frame(got);
          if (s == 1) begin accept(); result(0, 1, 1, 1, 0); wait_idle(); end
          if (s >= 2) begin accept(); ticks(3); tt_seq = 11; ticks(5); end
          if (s == 2) begin result(0, 1, 1, 1, 0); wait_idle(); end
          if (s == 3) begin result(4, 1, 1, 0, 1); wait_idle(); end
          tt_seq = 11; ticks(10);
          chk(miss_acc == ((s == 1 || s == 2) ? 32'h0 : 32'h6), $sformatf("merged window end (%s): miss %h",
              s == 0 ? "frame not offered" : s == 1 ? "frame done in the window" :
              s == 2 ? "frame on the bus, started" : "frame on the bus, no start", miss_acc));
          chk(s != 2 || (done_r[1] && !req[1]), "started frame of the expired window completes as done");
        end
        // o) periodic buffer: sent, keeps its request; per cleared during the header read
        do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; per = 32'h2;
        put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
        tt_send(1, 0, 10); wait_frame(got); chk(got && frame[31:0] == mem[eb(1)], "periodic buffer sent on its trigger");
        accept(); result(0, 1, 1, 1, 0); wait_idle();
        chk(done_r[1] && per[1] && !req[1] && !dut.reg_cache_valid[1], "periodic buffer done, entry released, per kept");
        do_reset(); tt_mode = 1; tt_seq_valid = 1; tt_seq = 10; permit = 1; per = 32'h2; ram_w = 3;
        put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 0, 0));
        tt_send(1, 0, 10); wait_state(4); per = 0; wait_idle(); ticks(10);
        chk(n_fv == 0 && !dut.reg_cache_valid[1], "per cleared during the header read: entry not valid, nothing sent");
        tt_seq = 11; ticks(5);
        chk(miss_acc == 32'h2, "the trigger of the dropped periodic buffer ends as a miss");
      end
      // ---------------------------------------------------------------- CASE 9 small builds
      9: begin
        if (TXBUF_MAX == 1) begin
          do_reset(); ded_num = 1; put(0, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0));
          set_req(32'h3); ticks(5);
          chk(req == 32'h1, "TXBUF_MAX = 1: request bit 1 cleared by hardware");
          permit = 1; attempt(0); wait_idle();
          chk(done_r[0] && sent_w0.size() == 1, "buffer 0 sent once");
          do_reset(); ded_num = 0; fifo_num = 1; put(0, h0(11'h100), h1(0, 0, 0, 0, 0, 0, 0));
          set_req(32'h1); wait_cached(32'h1);
          chk(txf_full && txf_free == 0 && txf_pidx == 0, "FIFO of one buffer: full, put index 0");
          permit = 1; attempt(0); wait_idle();
          chk(done_r[0] && txf_gidx == 0 && txf_free == 1, "FIFO of one buffer: get index stays 0");
          permit = 0; set_req(32'h1); wait_cached(32'h1); set_creq(32'h1); wait_idle();
          chk(!req[0] && cdn_r[0], "cancel of the single buffer");
        end
        if (MRAM_AW == 8) begin
          do_reset(); ded_num = 8; txb_start = 200; put(1, h0(11'h101), h1(0, 0, 0, 0, 0, 8, 0));
          set_req(32'h2); permit = 1; attempt(0); wait_idle();
          chk(done_r[1], "MRAM_AW = 8: section 200..231 inside the 256-word RAM, frame done");
          do_reset(); ded_num = 8; txb_start = 250; set_req(32'h1); wait_idle();
          chk(n_flt == 1 && cdn_r[0] && n_rd == 0, "MRAM_AW = 8: section 250..281 beyond the RAM, range fault");
        end
      end
      // ---------------------------------------------------------------- CASE 10 soft reset (HDS 10.10)
      10: begin
        // a) idle, headers cached, FIFO and event FIFO in use
        do_reset(); ded_num = 2; fifo_num = 4; txe_num = 4;
        put(0, h0(11'h100), h1(0, 0, 1, 0, 0, 0, 0)); put(2, h0(11'h300), h1(0, 0, 0, 0, 0, 0, 0));
        put(3, h0(11'h301), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h1); permit = 1; attempt(0); wait_idle();
        chk(txe_fill == 1 && done_r[0], "before the reset: one event, done set");
        permit = 0; set_req(32'hC); wait_cached(32'hC);
        chk(txf_pidx == 2 && txf_full == 0 && txf_free == 2, "before the reset: two FIFO requests");
        @(negedge clk); srst_req = 1; @(negedge clk); srst_req = 0; ticks(4);
        chk(req == 0 && done_r == 0 && cdn_r == 0 && dut.reg_cache_valid == 0 && txe_fill == 0 && txe_pidx == 0 &&
            txe_gidx == 0 && txf_pidx == 0 && txf_gidx == 0, "soft reset in idle: requests, flags, cache, FIFO and event indexes cleared");
        set_req(32'h4); permit = 1; wait_frame(got);
        chk(got && frame[31:0] == mem[eb(2)], "after the reset: a new request is sent");
        accept(); result(0); wait_idle();
        // b) reset while a frame is on the bus: the frame ends, then the reset is applied
        do_reset(); put(1, h0(11'h111), h1(0, 0, 0, 0, 0, 8, 0)); put(4, h0(11'h114), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h12); permit = 1; wait_frame(got); accept();
        @(negedge clk); srst_req = 1; @(negedge clk); srst_req = 0; ticks(5);
        chk(dut.reg_state == 4'd8 && req[4], "reset during a frame: kept pending while the frame is on the bus");
        result(0); wait_idle(); ticks(3);
        chk(req == 0 && dut.reg_cache_valid == 0 && done_r == 0 && sent_w0.size() == 1,
            "reset applied at the end of the frame: requests and flags cleared, no further frame");
        // c) reset while the header cache fills, with Message RAM wait states
        do_reset(); ram_w = 3; put(5, h0(11'h115), h1(0, 0, 0, 0, 0, 0, 0)); put(6, h0(11'h116), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h60); wait_state(2); @(negedge clk); srst_req = 1; @(negedge clk); srst_req = 0; wait_idle(); ticks(3);
        chk(req == 0 && dut.reg_cache_valid == 0, "reset during the header cache fill: applied after the RAM word, cache empty");
      end
      // ---------------------------------------------------------------- CASE 11 FIFO indexes against a ring model
      11: begin
        int n, r, k;
        do_reset(); ded_num = 2; fifo_num = 4; m_q.delete(); m_put = 0;
        // the reported case: put index 2, four requests in one write
        fifo_req(2); fifo_send("start"); fifo_send("start"); chk_fifo("two frames sent");
        fifo_req(4); chk_fifo("CAN_58 four requests in one write");
        fifo_send("CAN_58"); chk_fifo("CAN_58 one frame sent");
        chk(txf_gidx == 3, $sformatf("CAN_58 get index %0d (3)", txf_gidx));
        while (m_q.size() != 0) fifo_send("CAN_58 drain");
        // an empty FIFO after a cancel: the next two requests leave in ring order
        fifo_req(1); wait_idle(); set_creq(32'h1 << (2 + m_q.pop_front())); wait_idle(); chk_fifo("cancelled to empty");
        fifo_req(2); fifo_send("after a cancel"); fifo_send("after a cancel");
        // random traffic
        for (int it = 0; it < 400; it++) begin
          r = $urandom_range(0, 9);
          if (r < 4) begin
            n = m_free();
            if (n > 0) begin fifo_req($urandom_range(1, n)); wait_idle(); chk_fifo($sformatf("random %0d request", it)); end
          end else if (r < 8) begin
            if (m_q.size() != 0) begin fifo_send($sformatf("random %0d send", it)); chk_fifo($sformatf("random %0d sent", it)); end
          end else if (r == 8) begin
            if (m_q.size() != 0) begin
              k = $urandom_range(0, m_q.size() - 1);
              set_creq(32'h1 << (int'(ded_num) + m_q[k])); m_q.delete(k); wait_idle();
              chk_fifo($sformatf("random %0d cancel", it));
            end
          end else if (m_q.size() == 0) begin
            fifo_num = 6'($urandom_range(1, 30)); init = 1; ticks(3); init = 0;
            if (m_put >= int'(fifo_num)) m_put = 0;
            chk_fifo($sformatf("random %0d size %0d", it, fifo_num));
            chk(txf_gidx < fifo_num, $sformatf("get index %0d below the size %0d", txf_gidx, fifo_num));
          end
        end
        // the reported case: 24 buffers, 9 frames, then 4 buffers
        do_reset(); ded_num = 0; fifo_num = 24; m_q.delete(); m_put = 0;
        repeat (9) begin fifo_req(1); fifo_send("CAN_59"); end
        chk(txf_pidx == 9 && txf_gidx == 9, "CAN_59 both indexes 9");
        fifo_num = 4; m_put = 0; chk_fifo("CAN_59 size 4");
        chk(txf_gidx == 0, $sformatf("CAN_59 get index %0d (0)", txf_gidx));
        fifo_req(1); fifo_send("CAN_59 next frame");
        // queue: the put index is a free buffer whatever the order in which the frames leave
        do_reset(); ded_num = 2; fifo_num = 4; qmode = 1;
        for (int b = 0; b < 4; b++) put(2 + b, h0(b == 2 ? 11'h010 : b == 0 ? 11'h020 : 11'h300 + 11'(b)), h1(0, 0, 0, 0, 0, 0, 0));
        set_req(32'h3C); wait_cached(32'h3C);
        chk(txf_free == 0 && txf_full, "queue full");
        permit = 1; attempt(0); permit = 0; wait_idle(); ticks(2);
        chk(txf_pidx == 2 && txf_free == 1, $sformatf("queue: position 2 left: put index %0d (2) free %0d (1)", txf_pidx, txf_free));
        permit = 1; attempt(0); permit = 0; wait_idle(); ticks(2);
        chk(txf_pidx == 2 && txf_free == 2, $sformatf("queue: position 0 left: put index %0d stays (2) free %0d (2)", txf_pidx, txf_free));
        set_req(32'h10); wait_idle(); ticks(2);
        chk(txf_pidx == 0 && txf_free == 1, $sformatf("queue: position 2 requested: put index %0d (0) free %0d (1)", txf_pidx, txf_free));
        // Tx event FIFO: 9 events of 16, all acknowledged, then size 4
        if (TXEVT_EN == 1) begin
          do_reset(); ded_num = 4; txe_num = 16;
          for (int e = 0; e < 9; e++) begin
            put(1, h0(11'h400 + 11'(e)), h1(0, 0, 1, 0, 0, 0, 16'(e)));
            set_req(32'h2); wait_cached(32'h2); permit = 1; attempt(0); permit = 0; wait_idle();
          end
          ack_txe(8);
          chk(txe_pidx == 9 && txe_gidx == 9 && txe_fill == 0, "nine events written and acknowledged");
          txe_num = 4; ticks(3);
          chk(txe_pidx == 0 && txe_gidx == 0 && txe_fill == 0, $sformatf("event FIFO of 4: put %0d get %0d fill %0d (0)", txe_pidx, txe_gidx, txe_fill));
          for (int a = 0; a < 200; a++) mem[int'(txe_start) + a] = 32'hDEAD_BEEF;
          set_req(32'h2); wait_cached(32'h2); permit = 1; attempt(0); permit = 0; wait_idle();
          n = 0;
          for (int a = 12; a < 200; a++) if (mem[int'(txe_start) + a] != 32'hDEAD_BEEF) n++;
          chk(mem[int'(txe_start)] != 32'hDEAD_BEEF && n == 0 && txe_fill == 1,
              $sformatf("next event in the first element, %0d words outside the section (0), fill %0d (1)", n, txe_fill));
        end
      end
      default: chk(0, "unknown CASE");
    endcase
    if (IE == 0) chk(n_done_tot == 0, "build with every done_ie bit 0: no tx_done event");
    $display("%s: CASE %0d, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, checks, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL: global timeout CASE %0d", CASE); $finish; end
endmodule

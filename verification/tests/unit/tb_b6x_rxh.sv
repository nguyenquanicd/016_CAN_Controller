`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_b6x_rxh (implementation review 2026-12-21, batch B6, BUG-605: verification evidence of REQ-MSG)
// Purpose   : the receive path m_canfd_rxh + m_canfd_mram + a Message RAM with wait states, against the HDS:
//   MODE 1  TEST-042 (and TEST-014 at the handler level, TEST-019 / SVA-017 for the Rx side): random frames and random
//           filter lists from can_rx_model.py cmpvectors (every type and action, standard lists 0/1/127/128 and above
//           128, extended lists 0/1/63/64, FIFO sizes 1 to 64 in blocking and overwrite mode, Rx buffers, global
//           rules, remote-frame rules, the extended AND mask, acknowledges, random RAM wait states 0..W per word).
//           Per frame: destination, element index, ANMF, filter index, generation, the whole element in the RAM
//           (word 0, word 1, time stamp, data and zero fill), no write outside the element, the number of written
//           words, the events new / lost / hpm and cfd_hpm_sts, the new-data flag, the FIFO fill, put and get indexes.
//           SVA-017 as a monitor: when a put index moves or a new-data flag is set, the whole element is already in
//           the RAM (REQ-MSG-010), and a generation changes only with a completed write (REQ-MSG-012).
//   MODE 2  TEST-043 (REQ-MSG-014) and REQ-MSG-013 (WF-046): frames enter through m_canfd_cdc (CAN clock 25 ns, BUS
//           clock 10 ns, Rx hold FIFO depth 2). Worst-case lists (128 standard elements, 64 extended elements, no
//           match) and the largest element (64 bytes, overwrite FIFO: 20 words) with fixed wait states W = 0..7. The
//           clocks from the take of a frame to its release are counted and compared with
//           words x (4 + W) + elements + 2 (10.11.3, plus the release clock); cfd_rx_sts.flt_peak must equal the
//           measured peak. Then three frames are pushed while the handler walks a worst-case list: the hold FIFO
//           (depth 2) takes two, the third is dropped whole before the filter and ovr is reported once (10.11.1 step 1,
//           10.11.6); the two kept frames are stored in order.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py b6x_rxh_cmp / b6x_rxh_budget
// ---------------------------------------------------------------------------------------------------------------
module tb_b6x_rxh;
  parameter integer MODE = 1;
  parameter integer SEED = 1;
  parameter integer BUDGET_HDS = 0;   // MODE 2: 1 = also check the REQ-MSG-014 limit words x (4 + W) + elements + 2 (BUG-618)
  localparam integer DATA_MAX = 64;
  localparam integer DW = DATA_MAX / 4;
  localparam integer AW = 14;
  localparam integer FW = (4 + DW) * 32;
  logic clk = 0, clk_can = 0, rst_n = 0;
  always #5 clk = ~clk;
  always #12.5 clk_can = ~clk_can;
  int errors = 0, checks = 0, cycles = 0;
  int unsigned rs = SEED;

  // ---------------------------------------------------------------- handler inputs
  logic        srst = 0, fvalid_tb = 0;
  logic [31:0] fword0, fts;
  logic [5:0]  fflags;
  logic [DW*32-1:0] fpay;
  logic        fvalid, pop, idle, drain_ovr;
  logic [31:0] h_word0, h_ts;
  logic [5:0]  h_flags;
  logic [DW*32-1:0] h_pay;
  logic [1:0]  anfs, anfe;
  logic        rrfs, rrfe;
  logic [28:0] xidam;
  logic [7:0]  sf_num;
  logic [6:0]  ef_num;
  logic [6:0]  f0_num, f1_num, b_num;
  logic        f0_ovw, f1_ovw;
  logic [2:0]  dsz0, dsz1, dszb;
  logic [5:0]  ack0_idx, ack1_idx;
  logic        ack0_go, ack1_go, ack0_clr, ack1_clr;
  logic [5:0]  gidx0, pidx0, gidx1, pidx1;
  logic [6:0]  fill0, fill1;
  logic        i0_new, i0_wm, i0_ful, i0_lst, i1_new, i1_wm, i1_ful, i1_lst, ihpm, flt_ev;
  logic [31:0] nd0_set, nd1_set, nd0, nd1;
  logic        hp_fifo;
  logic [5:0]  hp_idx;
  logic [6:0]  hp_fidx;
  logic [15:0] flt_peak;
  localparam logic [15:0] SF_START = 16, EF_START = 200, F0_START = 400, F1_START = 1700, B_START = 3000;

  // ---------------------------------------------------------------- Message RAM behind m_canfd_mram
  logic        c_req, c_we, c_ack, c_err;
  logic [31:0] c_addr, c_wdata, c_rdata;
  logic        m_req, m_we, m_ack = 0;
  logic [AW-1:0] m_addr;
  logic [31:0] m_wdata, m_rdata;
  logic [3:0]  m_be;
  logic [31:0] mem [0:(1 << AW) - 1];
  int          wmax = 0, lat = 0, lcnt = 0;
  bit          wfix = 0;          // MODE 2: exactly wmax wait clocks on every word
  int          n_wr = 0, n_out = 0;
  int          lo_addr = 0, hi_addr = -1;   // allowed write window of the current frame
  assign m_rdata = mem[m_addr];
  always @(posedge clk) begin
    if (m_req && !m_ack) begin
      if (lcnt >= lat) begin
        m_ack <= 1; lcnt <= 0;
        if (m_we) begin
          mem[m_addr] = m_wdata; n_wr++;
          if (int'(m_addr) < lo_addr || int'(m_addr) > hi_addr) n_out++;
        end
        lat <= wfix ? wmax : (wmax == 0 ? 0 : int'($urandom(rs) % (wmax + 1)));
      end else lcnt <= lcnt + 1;
    end else m_ack <= 0;
  end

  m_canfd_mram #(.PARA_CANFD_MRAM_AW(AW), .PARA_CANFD_TT_EN(0)) u_mram (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n),
    .i_rx_req(c_req), .i_rx_we(c_we), .i_rx_addr(c_addr), .i_rx_wdata(c_wdata),
    .o_rx_ack(c_ack), .o_rx_rdata(c_rdata), .o_rx_err(c_err), .o_rx_err_cor(), .o_rx_err_unc(),
    .i_tx_req(1'b0), .i_tx_we(1'b0), .i_tx_addr(32'd0), .i_tx_wdata(32'd0),
    .o_tx_ack(), .o_tx_rdata(), .o_tx_err(), .o_tx_err_cor(), .o_tx_err_unc(),
    .i_tt_req(1'b0), .i_tt_we(1'b0), .i_tt_addr(32'd0), .i_tt_wdata(32'd0),
    .o_tt_ack(), .o_tt_rdata(), .o_tt_err(), .o_tt_err_cor(), .o_tt_err_unc(),
    .o_mram_req(m_req), .o_mram_we(m_we), .o_mram_addr(m_addr), .o_mram_wdata(m_wdata), .o_mram_be(m_be),
    .i_mram_ack(m_ack), .i_mram_rdata(m_rdata), .i_mram_err_cor(1'b0), .i_mram_err_unc(1'b0),
    .i_wdt_en(1'b0), .i_wdt_auto_en(1'b0), .i_wdt_limit(16'd0),
    .o_ram_flt_event(), .o_ram_wdt_event(), .o_ecc_cor_event(), .o_ecc_unc_event(),
    .o_tx_fetch_timeout(), .o_e2e_event_bus(), .o_fault_addr());

  // ---------------------------------------------------------------- frame source: testbench (MODE 1) or CDC (MODE 2)
  logic          c_fvalid = 0;
  logic [FW-1:0] c_frame;
  logic          ovr_can, ovr_bus;
  logic [FW-1:0] b_frame;
  generate
    if (MODE == 2) begin : gen_cdc
      m_canfd_cdc #(.PARA_CANFD_DATA_MAX(DATA_MAX), .PARA_CANFD_RXHOLD_DEPTH(2)) u_cdc (
        .i_clk_can(clk_can), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
        .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1),
        .i_rx_frame_valid_can(c_fvalid), .i_rx_frame_can(c_frame), .o_rx_full_can(),
        .i_rx_frame_pop_bus(pop), .o_rx_frame_valid_bus(fvalid), .o_rx_fifo_empty_bus(), .o_rx_frame_bus(b_frame),
        .o_rx_sig_bus(), .o_rx_overflow_bus(ovr_bus));
      assign ovr_can = u_cdc.w_afifo_overflow;   // write into the full hold FIFO
      assign h_word0 = b_frame[31:0];
      assign h_flags = b_frame[53:48];
      assign h_ts = b_frame[95:64];
      assign h_pay = b_frame[FW-1:128];
    end else begin : gen_tb
      assign fvalid = fvalid_tb;
      assign h_word0 = fword0;
      assign h_flags = fflags;
      assign h_ts = fts;
      assign h_pay = fpay;
      assign ovr_bus = 1'b0;
      assign ovr_can = 1'b0;
    end
  endgenerate

  m_canfd_rxh #(.PARA_CANFD_DATA_MAX(DATA_MAX), .PARA_CANFD_RXFIFO_NUM(2), .PARA_CANFD_RXF_MAX(64),
                .PARA_CANFD_RXBUF_MAX(64), .PARA_CANFD_RTR_EN(1), .PARA_CANFD_TS_EN(1), .PARA_CANFD_TS_W(32)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1), .i_srst_req_bus(srst), .i_srst_busy_bus(1'b0),
    .o_rx_drain_ovr_bus(drain_ovr),
    .i_rx_frame_valid_bus(fvalid), .i_rx_frame_word0(h_word0), .i_rx_frame_flags_dlc(h_flags),
    .i_rx_frame_timestamp(h_ts), .i_rx_frame_payload(h_pay), .i_rx_frame_sig(16'd0), .o_rx_frame_pop(pop),
    .o_e2e_event_bus(), .o_idle_bus(idle),
    .i_cfd_gfc_anfs(anfs), .i_cfd_gfc_anfe(anfe), .i_cfd_gfc_rrfs(rrfs), .i_cfd_gfc_rrfe(rrfe),
    .i_cfd_xidam_xidam(xidam), .i_cfd_sf_cfg_sf_start(SF_START), .i_cfd_sf_cfg_sf_num(sf_num),
    .i_cfd_ef_cfg_ef_start(EF_START), .i_cfd_ef_cfg_ef_num(ef_num),
    .i_cfd_rxf0_cfg_start(F0_START), .i_cfd_rxf0_cfg_num(f0_num), .i_cfd_rxf0_cfg_wm(7'd0), .i_cfd_rxf0_cfg_ovw(f0_ovw),
    .i_cfd_rxf1_cfg_start(F1_START), .i_cfd_rxf1_cfg_num(f1_num), .i_cfd_rxf1_cfg_wm(7'd0), .i_cfd_rxf1_cfg_ovw(f1_ovw),
    .i_cfd_rxb_cfg_start(B_START), .i_cfd_rxb_cfg_num(b_num),
    .i_cfd_esz_rxf0_dsz(dsz0), .i_cfd_esz_rxf1_dsz(dsz1), .i_cfd_esz_rxb_dsz(dszb),
    .i_cfd_rxb_nd0_newd(nd0), .i_cfd_rxb_nd1_newd(nd1),
    .i_cfd_rxf0_ack_ack_idx(ack0_idx), .i_cfd_rxf0_ack_ack_go(ack0_go), .i_cfd_rxf1_ack_ack_idx(ack1_idx),
    .i_cfd_rxf1_ack_ack_go(ack1_go), .o_cfd_rxf0_ack_clear(ack0_clr), .o_cfd_rxf1_ack_clear(ack1_clr),
    .o_cfd_rxf0_sts_gidx(gidx0), .o_cfd_rxf0_sts_pidx(pidx0), .o_cfd_rxf0_sts_fill(fill0), .o_cfd_rxf0_sts_full(),
    .o_cfd_rxf0_sts_lost(), .o_cfd_rxf1_sts_gidx(gidx1), .o_cfd_rxf1_sts_pidx(pidx1), .o_cfd_rxf1_sts_fill(fill1),
    .o_cfd_rxf1_sts_full(), .o_cfd_rxf1_sts_lost(), .i_cfd_irq_raw_rx0_lst(1'b0), .i_cfd_irq_raw_rx1_lst(1'b0),
    .o_cfd_irq_rx0_new(i0_new), .o_cfd_irq_rx0_wm(i0_wm), .o_cfd_irq_rx0_ful(i0_ful), .o_cfd_irq_rx0_lst(i0_lst),
    .o_cfd_irq_rx1_new(i1_new), .o_cfd_irq_rx1_wm(i1_wm), .o_cfd_irq_rx1_ful(i1_ful), .o_cfd_irq_rx1_lst(i1_lst),
    .o_cfd_rxb_nd0_set(nd0_set), .o_cfd_rxb_nd1_set(nd1_set), .o_rxb_nd0_hw_we(), .o_rxb_nd0_hw_wdata(),
    .o_rxb_nd1_hw_we(), .o_rxb_nd1_hw_wdata(), .o_cfd_hpm_sts_hp_vld_hw_we(), .o_cfd_hpm_sts_hp_vld_hw_wdata(),
    .o_rxb_nd_srst_clr_bus(), .o_cfd_hpm_sts_hp_fifo(hp_fifo), .o_cfd_hpm_sts_hp_idx(hp_idx),
    .o_cfd_hpm_sts_hp_fidx(hp_fidx), .o_cfd_irq_hpm(ihpm), .o_cfd_rx_ram_flt_event(flt_ev), .o_cfd_rx_fault_addr(),
    .o_cfd_rx_sts_flt_busy(), .o_cfd_rx_sts_flt_peak(flt_peak),
    .o_rx_ram_req(c_req), .o_rx_ram_we(c_we), .o_rx_ram_addr(c_addr), .o_rx_ram_wdata(c_wdata),
    .i_rx_ram_ack(c_ack), .i_rx_ram_rdata(c_rdata), .i_rx_ram_err(c_err));

  // ---------------------------------------------------------------- event counters
  int n0_new, n0_lst, n1_new, n1_lst, n_hpm, n_flt, n_ovr, n_ovr_can, n_pop;
  always @(posedge clk) begin
    if (!rst_n) begin nd0 <= 0; nd1 <= 0; end
    else begin nd0 <= nd0 | nd0_set; nd1 <= nd1 | nd1_set; end
    if (i0_new) n0_new++; if (i0_lst) n0_lst++; if (i1_new) n1_new++; if (i1_lst) n1_lst++;
    if (ihpm) n_hpm++; if (flt_ev) n_flt++; if (ovr_bus) n_ovr++; if (pop) n_pop++;
  end
  always @(posedge clk_can) if (ovr_can) n_ovr_can++;
  task automatic clr_cnt;
    n0_new = 0; n0_lst = 0; n1_new = 0; n1_lst = 0; n_hpm = 0; n_flt = 0; n_wr = 0; n_out = 0; n_pop = 0;
  endtask

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL MODE%0d %s t=%0t", MODE, label, $time); end
    else if (MODE == 2) $display("CHECK ok   MODE%0d %s", MODE, label);
  endtask
  task automatic tick; @(posedge clk); #1; endtask
  task automatic ticks(input int n); repeat (n) tick(); endtask
  function automatic int dszw(input int d);
    case (d) 0: return 2; 1: return 3; 2: return 4; 3: return 5; 4: return 6; 5: return 8; 6: return 12; default: return 16; endcase
  endfunction
  function automatic int dlc_bytes(input int dlc, input bit fdf);
    if (dlc <= 8) return dlc;
    if (!fdf) return 8;
    case (dlc) 9: return 12; 10: return 16; 11: return 20; 12: return 24; 13: return 32; 14: return 48; default: return 64; endcase
  endfunction
  function automatic logic [7:0] pbyte(input int fr, input int j); return 8'(((fr * 7 + j * 13) % 255) + 1); endfunction

  // ---------------------------------------------------------------- expectation of the current frame
  int          fr = 0;                 // frame number (payload pattern)
  int          e_dest, e_eidx, e_anmf, e_fidx, e_gen, e_hpm, e_lst0, e_lst1;
  int          e_fill0, e_pidx0, e_gidx0, e_fill1, e_pidx1, e_gidx1;
  logic [31:0] e_elem [0:18];
  int          e_words, e_base;
  int          n_mon = 0, n_mon_bad = 0;
  bit          mon_on = 0;
  logic [5:0]  p_pidx0, p_pidx1;
  // SVA-017 (monitor): a put index that moves or a new-data flag that is set finds the whole element in the RAM
  always @(negedge clk) if (mon_on && rst_n) begin
    if (pidx0 != p_pidx0 || pidx1 != p_pidx1 || nd0_set != 0 || nd1_set != 0) begin
      int bad;
      bad = 0;
      n_mon++;
      if (e_dest == 0) bad = 1;
      else for (int k = 0; k < e_words; k++) if (mem[e_base + k] !== e_elem[k]) bad++;
      if (bad) begin
        n_mon_bad++;
        $display("SVA-017 FAIL frame %0d: index or new-data flag before the element was complete (%0d words differ)", fr, bad);
      end
    end
    p_pidx0 = pidx0; p_pidx1 = pidx1;
  end

  // ---------------------------------------------------------------- MODE 1 helpers
  int fh;
  int k_s, w_s, sfn, efn, anfs_v, anfe_v, rrfs_v, rrfe_v, f0n, f0o, f1n, f1o, bn, d0, d1, db;
  logic [31:0] xid_v, ma, md, rid;
  int r_esi, r_xtd, r_rtr, r_fdf, r_brs, r_dlc;
  int n_frames = 0, n_acks = 0, n_dest [4] = '{0, 0, 0, 0}, n_anmf = 0, n_hp = 0, n_lstx = 0, n_ovw = 0;

  task automatic do_reset;
    @(negedge clk); rst_n = 0; mon_on = 0;
    fvalid_tb = 0; fword0 = 0; fflags = 0; fts = 0; fpay = '0; srst = 0; c_fvalid = 0; c_frame = '0;
    ack0_idx = 0; ack1_idx = 0; ack0_go = 0; ack1_go = 0;
    repeat (3) @(negedge clk); rst_n = 1; repeat (3) @(negedge clk);
    p_pidx0 = 0; p_pidx1 = 0;
    clr_cnt();
  endtask

  task automatic build_frame(input int esi, input int xtd, input int rtr, input int fdf, input int brs, input int dlc,
                             input logic [31:0] id, output logic [31:0] w0, output logic [5:0] fl, output logic [DW*32-1:0] pay);
    int nb;
    w0 = {1'(esi), 1'(xtd), 1'(rtr), xtd ? id[28:0] : {id[10:0], 18'd0}};
    fl = {1'(fdf), 1'(brs), 4'(dlc)};
    nb = rtr ? 0 : dlc_bytes(dlc, fdf);
    pay = '0;
    for (int j = 0; j < nb && j < DATA_MAX; j++) pay[j*8 +: 8] = pbyte(fr, j);
  endtask

  // expected element words of the current frame (section 9)
  task automatic expect_elem(input logic [31:0] w0, input logic [5:0] fl, input logic [DW*32-1:0] pay);
    int d, nb;
    d = (e_dest == 1) ? int'(dsz0) : (e_dest == 2) ? int'(dsz1) : int'(dszb);
    e_words = 3 + dszw(d);
    e_base = (e_dest == 1) ? int'(F0_START) : (e_dest == 2) ? int'(F1_START) : int'(B_START);
    e_base = e_base + e_eidx * e_words;
    e_elem[0] = w0;
    e_elem[1] = {1'(e_anmf), 7'(e_fidx), 2'(e_gen), fl, 16'd0};
    e_elem[2] = 32'h5000_0000 + 32'(fr);       // time stamp of send_tb
    for (int k = 0; k < dszw(d); k++) e_elem[3 + k] = pay[k*32 +: 32];   // pay is zero beyond the frame length
    lo_addr = (e_dest == 0) ? 0 : e_base; hi_addr = (e_dest == 0) ? -1 : e_base + e_words - 1;
  endtask

  task automatic send_tb(input logic [31:0] w0, input logic [5:0] fl, input logic [DW*32-1:0] pay);
    @(negedge clk);
    fword0 = w0; fflags = fl; fts = 32'h5000_0000 + 32'(fr); fpay = pay; fvalid_tb = 1;
    cycles = 0;
    while (!pop && cycles < 20000) begin tick(); cycles++; end
    fvalid_tb = 0;
    while (!idle && cycles < 20000) begin tick(); cycles++; end
    chk(cycles < 20000, $sformatf("frame %0d released by the handler", fr));
    ticks(2);
  endtask

  // ---------------------------------------------------------------- MODE 2 helpers
  int t_take, t_pop, meas, peak_meas;
  // frame of the CAN side for the hold FIFO (one CAN clock valid pulse)
  task automatic push_can(input logic [31:0] w0, input logic [5:0] fl, input logic [DW*32-1:0] pay, input logic [31:0] ts);
    @(negedge clk_can);
    c_frame = '0; c_frame[31:0] = w0; c_frame[53:48] = fl; c_frame[95:64] = ts; c_frame[FW-1:128] = pay;
    c_fvalid = 1; @(negedge clk_can); c_fvalid = 0;
  endtask
  // clock of the take: the handler is idle and a frame is valid; clock of the release: the pop pulse
  int cycles_abs = 0;
  always @(posedge clk) begin
    if (MODE == 2 && rst_n) begin
      if (dut.reg_state == 5'd0 && fvalid && !pop) t_take = cycles_abs;
      if (pop) t_pop = cycles_abs;
    end
    cycles_abs++;
  end

  initial begin
    for (int j = 0; j < (1 << AW); j++) mem[j] = 32'hDEAD_BEEF;
    sf_num = 0; ef_num = 0; anfs = 0; anfe = 0; rrfs = 0; rrfe = 0; xidam = '1; f0_num = 4; f1_num = 4; b_num = 0;
    f0_ovw = 0; f1_ovw = 0; dsz0 = 0; dsz1 = 0; dszb = 0;
    if (MODE == 1) begin
      string fn, tag;
      if (!$value$plusargs("VECTORS=%s", fn)) fn = "rx_cmp_vectors.txt";
      fh = $fopen(fn, "r");
      chk(fh != 0, $sformatf("vector file %s opened", fn));
      while (fh != 0 && $fscanf(fh, "%s", tag) == 1) begin
        if (tag == "E") break;
        if (tag == "S") begin
          void'($fscanf(fh, "%d %d %d %d %d %d %d %d %h %d %d %d %d %d %d %d %d", k_s, w_s, sfn, efn, anfs_v, anfe_v,
                        rrfs_v, rrfe_v, xid_v, f0n, f0o, f1n, f1o, bn, d0, d1, db));
          do_reset();
          for (int j = 0; j < (1 << AW); j++) mem[j] = 32'hDEAD_BEEF;
          wmax = w_s; sf_num = 8'(sfn); ef_num = 7'(efn); anfs = 2'(anfs_v); anfe = 2'(anfe_v); rrfs = 1'(rrfs_v);
          rrfe = 1'(rrfe_v); xidam = xid_v[28:0]; f0_num = 7'(f0n); f0_ovw = 1'(f0o); f1_num = 7'(f1n); f1_ovw = 1'(f1o);
          b_num = 7'(bn); dsz0 = 3'(d0); dsz1 = 3'(d1); dszb = 3'(db);
          if (f0o || f1o) n_ovw++;
        end else if (tag == "M") begin
          void'($fscanf(fh, "%h %h", ma, md)); mem[ma] = md;
        end else if (tag == "A") begin
          int q, idx, y [6];
          void'($fscanf(fh, "%d %d", q, idx)); void'($fscanf(fh, "%s", tag));
          void'($fscanf(fh, "%d %d %d %d %d %d", y[0], y[1], y[2], y[3], y[4], y[5]));
          @(negedge clk);
          if (q == 0) begin ack0_idx = 6'(idx); ack0_go = 1; end else begin ack1_idx = 6'(idx); ack1_go = 1; end
          for (int c = 0; c < 10 && !(q == 0 ? ack0_clr : ack1_clr); c++) tick();
          @(negedge clk); ack0_go = 0; ack1_go = 0; ticks(2);
          n_acks++;
          chk(fill0 == 7'(y[0]) && pidx0 == 6'(y[1]) && gidx0 == 6'(y[2]) && fill1 == 7'(y[3]) && pidx1 == 6'(y[4]) &&
              gidx1 == 6'(y[5]), $sformatf("scenario %0d acknowledge FIFO %0d index %0d: fill/put/get %0d/%0d/%0d %0d/%0d/%0d, model %0d/%0d/%0d %0d/%0d/%0d",
              k_s, q, idx, fill0, pidx0, gidx0, fill1, pidx1, gidx1, y[0], y[1], y[2], y[3], y[4], y[5]));
        end else if (tag == "R") begin
          logic [31:0] w0;
          logic [5:0] fl;
          logic [DW*32-1:0] pay;
          int x [14];
          void'($fscanf(fh, "%d %d %d %d %d %d %h", r_esi, r_xtd, r_rtr, r_fdf, r_brs, r_dlc, rid));
          void'($fscanf(fh, "%s", tag));
          void'($fscanf(fh, "%d %d %d %d %d %d %d %d %d %d %d %d %d %d", x[0], x[1], x[2], x[3], x[4], x[5], x[6], x[7],
                        x[8], x[9], x[10], x[11], x[12], x[13]));
          e_dest = x[0]; e_eidx = x[1]; e_anmf = x[2]; e_fidx = x[3]; e_gen = x[4]; e_hpm = x[5]; e_lst0 = x[6];
          e_lst1 = x[7]; e_fill0 = x[8]; e_pidx0 = x[9]; e_gidx0 = x[10]; e_fill1 = x[11]; e_pidx1 = x[12]; e_gidx1 = x[13];
          fr++; n_frames++; n_dest[e_dest]++; if (e_anmf) n_anmf++; if (e_hpm) n_hp++; if (e_lst0 || e_lst1) n_lstx++;
          build_frame(r_esi, r_xtd, r_rtr, r_fdf, r_brs, r_dlc, rid, w0, fl, pay);
          expect_elem(w0, fl, pay);
          clr_cnt(); mon_on = 1;
          send_tb(w0, fl, pay);
          mon_on = 0;
          begin
            int bad;
            bad = 0;
            if (e_dest != 0) for (int k = 0; k < e_words; k++) if (mem[e_base + k] !== e_elem[k]) begin
              if (bad < 3) $display("  frame %0d word %0d at %0d: RAM %h expected %h", fr, k, e_base + k, mem[e_base + k], e_elem[k]);
              bad++;
            end
            chk(bad == 0 && n_out == 0 && n_wr == ((e_dest == 0) ? 0 : e_words + ((e_dest == 3 || (e_dest == 1 && f0_ovw) ||
                (e_dest == 2 && f1_ovw)) ? 1 : 0)),
                $sformatf("scenario %0d frame %0d (xtd %0d rtr %0d id %h dlc %0d fdf %0d): dest %0d element %0d stored (%0d words differ, %0d writes, %0d outside)",
                          k_s, fr, r_xtd, r_rtr, rid, r_dlc, r_fdf, e_dest, e_eidx, bad, n_wr, n_out));
          end
          chk(n0_new == (e_dest == 1) && n1_new == (e_dest == 2) && n0_lst == e_lst0 && n1_lst == e_lst1 &&
              n_hpm == e_hpm && n_flt == 0 &&
              (!e_hpm || (hp_fifo == 1'(e_dest == 2) && hp_idx == 6'(e_eidx) && hp_fidx == 7'(e_fidx))),
              $sformatf("scenario %0d frame %0d: events new %0d/%0d lst %0d/%0d hpm %0d (model dest %0d lst %0d/%0d hpm %0d)",
                        k_s, fr, n0_new, n1_new, n0_lst, n1_lst, n_hpm, e_dest, e_lst0, e_lst1, e_hpm));
          chk(fill0 == 7'(e_fill0) && pidx0 == 6'(e_pidx0) && gidx0 == 6'(e_gidx0) && fill1 == 7'(e_fill1) &&
              pidx1 == 6'(e_pidx1) && gidx1 == 6'(e_gidx1),
              $sformatf("scenario %0d frame %0d: FIFO fill/put/get %0d/%0d/%0d %0d/%0d/%0d, model %0d/%0d/%0d %0d/%0d/%0d",
                        k_s, fr, fill0, pidx0, gidx0, fill1, pidx1, gidx1, e_fill0, e_pidx0, e_gidx0, e_fill1, e_pidx1, e_gidx1));
          if (e_dest == 3) chk((e_eidx < 32 ? nd0[e_eidx % 32] : nd1[e_eidx % 32]) == 1'b1,
                               $sformatf("frame %0d: new-data flag of buffer %0d set", fr, e_eidx));
        end
      end
      chk(n_mon_bad == 0 && n_mon > 0, $sformatf("SVA-017 monitor: %0d index / new-data updates, %0d before the element was complete", n_mon, n_mon_bad));
      chk(n_frames > 300 && n_dest[1] > 0 && n_dest[2] > 0 && n_dest[3] > 0 && n_dest[0] > 0 && n_anmf > 0 && n_hp > 0 &&
          n_lstx > 0 && n_acks > 0 && n_ovw > 0,
          $sformatf("stimulus reached: %0d frames, FIFO0 %0d FIFO1 %0d buffer %0d none %0d, ANMF %0d, hpm %0d, lost %0d, acknowledges %0d",
                    n_frames, n_dest[1], n_dest[2], n_dest[3], n_dest[0], n_anmf, n_hp, n_lstx, n_acks));
      $display("%s MODE=1: %0d frames, %0d acknowledges, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL",
               n_frames, n_acks, checks, errors);
    end else begin
      // ------------------------------------------------------------ MODE 2: TEST-043 and the hold-FIFO overrun
      logic [31:0] w0;
      logic [5:0] fl;
      logic [DW*32-1:0] pay;
      int formula, words, elems;
      wfix = 1;
      for (int w = 0; w < 8; w++) begin
        for (int xt = 0; xt < 2; xt++) begin
          do_reset();
          for (int j = 0; j < (1 << AW); j++) mem[j] = 32'hDEAD_BEEF;
          wmax = w; lat = w;
          // 128 standard / 64 extended range elements that never match (id1 > id2 never matches, 10.11.2)
          for (int i = 0; i < 128; i++) mem[SF_START + i] = {3'd1, 2'd0, 11'h010, 5'd0, 11'h7F0};
          for (int i = 0; i < 64; i++) begin mem[EF_START + 2*i] = {3'd1, 29'h1FFF_FFF0}; mem[EF_START + 2*i + 1] = {2'd0, 1'b0, 29'h10}; end
          sf_num = 8'd128; ef_num = 7'd64; anfs = 0; anfe = 0; f0_num = 7'd4; f0_ovw = 1; dsz0 = 3'd7;
          peak_meas = 0;
          for (int n = 0; n < 6; n++) begin      // overwrite FIFO: word-1 mark + 19 words (largest store); 5th and 6th replace
            fr++;
            build_frame(0, xt, 0, 1, 1, 15, xt ? 32'h0ABC_DEF0 + 32'(n) : 32'h100 + 32'(n), w0, fl, pay);
            clr_cnt();
            push_can(w0, fl, pay, 32'h7000_0000 + 32'(fr));
            cycles = 0;
            while (n_pop == 0 && cycles < 20000) begin tick(); cycles++; end
            while (!idle && cycles < 20000) begin tick(); cycles++; end
            ticks(2);
            words = 128 + 20;
            elems = xt ? 64 : 128;
            formula = words * (4 + w) + elems + 2;        // REQ-MSG-014, 10.11.3
            // take clock E0 to the clock that enters the release (POP) state; the pop pulse is seen 2 clocks later
            meas = t_pop - t_take - 2;
            if (meas > peak_meas) peak_meas = meas;
            // cost of the RTL: one word = handler ISSUE + Message RAM grant + W + 1 + acknowledge + WAIT = 5 + W clocks
            chk(n_wr == 20 && meas == words * (5 + w) + elems + 2,
                $sformatf("W %0d %s frame %0d: walk + store %0d clocks = words %0d x (5 + W) + %0d + 2 (%0d writes)",
                          w, xt ? "extended" : "base", n, meas, words, elems, n_wr));
            if (BUDGET_HDS == 1)
              chk(meas <= formula, $sformatf("W %0d %s frame %0d: walk + store %0d clocks within the REQ-MSG-014 limit words %0d x (4 + W) + %0d + 2 = %0d (BUG-618)",
                                             w, xt ? "extended" : "base", n, meas, words, elems, formula));
            else if (n == 0)
              $display("NOTE BUG-618 W %0d %s: %0d clocks, REQ-MSG-014 limit words x (4 + W) + elements + 2 = %0d (exceeded by %0d)",
                       w, xt ? "extended" : "base", meas, formula, meas - formula);
          end
          chk(flt_peak == 16'(peak_meas), $sformatf("W %0d %s: flt_peak %0d equal to the measured peak %0d", w, xt ? "extended" : "base",
                                                    flt_peak, peak_meas));
        end
      end
      // hold FIFO overrun: frame A (held at the FIFO head until its release) starts a worst-case walk, B fills the
      // hold FIFO (depth 2), C is dropped
      do_reset(); wmax = 3; lat = 3;
      for (int j = 0; j < (1 << AW); j++) mem[j] = 32'hDEAD_BEEF;
      for (int i = 0; i < 128; i++) mem[SF_START + i] = {3'd1, 2'd0, 11'h010, 5'd0, 11'h7F0};
      sf_num = 8'd128; f0_num = 7'd8; f0_ovw = 0; dsz0 = 3'd0;
      for (int n = 0; n < 3; n++) begin
        fr++;
        build_frame(0, 0, 0, 0, 0, 1, 32'h300 + 32'(n), w0, fl, pay);
        push_can(w0, fl, pay, 32'h8000_0000 + 32'(n));
        repeat (2) @(negedge clk_can);
      end
      cycles = 0;
      while ((n_pop < 2 || !idle) && cycles < 40000) begin tick(); cycles++; end
      ticks(200);
      chk(n_ovr == 1 && n_ovr_can == 1, $sformatf("hold FIFO full: the third frame is dropped, ovr reported once (BUS %0d, CAN %0d)",
                                                  n_ovr, n_ovr_can));
      chk(n_pop == 2 && fill0 == 2 && mem[F0_START][28:18] == 11'h300 && mem[F0_START + 5][28:18] == 11'h301 &&
          mem[F0_START + 10] == 32'hDEAD_BEEF,
          $sformatf("frames 0x300, 0x301 stored in order, the dropped 0x302 never filtered or stored (pops %0d, fill %0d)",
                    n_pop, fill0));
      $display("%s MODE=2: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    end
    $finish;
  end
  initial begin #400000000; $display("TB FAIL: global timeout"); $finish; end
endmodule

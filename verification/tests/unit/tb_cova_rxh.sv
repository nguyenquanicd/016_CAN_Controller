`timescale 1ns/1ps
// Testcase  : tb_cova_rxh (implementation review 2026-12-21, coverage closure COV-A)
// Purpose   : directed checks of m_canfd_rxh against HDS 10.11 (receive path) and section 9 (Rx element layout) that
//             close the code-coverage gaps of the Rx handler. The Message RAM is a word array with a registered
//             acknowledge and an injectable error on one address; the CDC frame FIFO head is driven by the testbench.
//   S1  element sizes 8..64 bytes (dsz 0..7): stride 3 + dsz words, header words, time stamp, data words; Classic DLC > 8
//       stores 8 bytes; PARA_CANFD_DATA_MAX cuts the payload (rest of the element zero)
//   S2  remote frames: rrfs / rrfe reject without filter read, stored otherwise; PARA_CANFD_RTR_EN = 0 never stores
//   S3  Message RAM error on a standard filter word and on both words of an extended filter element: frame dropped,
//       nothing stored, no lost event
//   S4  FIFO 1 through the global rule, acknowledge of FIFO 0 and FIFO 1 (valid, index >= num, count > fill), watermark
//       and full events; FIFO 1 full in blocking mode (rx1_lst), FIFO 1 size 0 and above RXF_MAX (rx1_lst)
//   S5  high priority actions 4 and 5 (hpm event and cfd_hpm_sts), buffer action with an index above rxb num, buffers
//       0..31 and 32..63 (nd0 / nd1)
//   S6  element span beyond the RAM for FIFO 0, FIFO 1 and a buffer: ram_flt with the span end, rxN_lst, nothing written
//   S7  Message RAM error on the mark, a data word, the time stamp, word 1 and word 0 of the store: rxN_lst, no index
//       or fill change, no new-data flag
//   S8  soft reset while a frame waits: the frame is drained (pop) and reported (o_rx_drain_ovr)
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py cova_rxh_<name>
module tb_cova_rxh;
  parameter integer RXFIFO_NUM = 2;
  parameter integer RXF_MAX = 64;
  parameter integer RXBUF_MAX = 64;
  parameter integer DATA_MAX = 64;
  parameter integer RTR_EN = 1;
  parameter integer TS_EN = 1;
  parameter integer TS_W = 32;
  parameter integer E2E = 0;       // PARA_CANFD_SAF_E2E_BUILD (SM-08 frame signature)
  localparam integer DW = DATA_MAX / 4;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, cycles = 0;

  logic        srst, srst_busy, fvalid;
  logic [31:0] fword0, fts;
  logic [5:0]  fflags;
  logic [DW*32-1:0] fpay;
  logic [15:0] fsig;
  logic        e2e_ev;
  int          n_e2e = 0;
  // signature of the frame as the CDC frame FIFO writes it (same function as the RTL)
  m_canfd_e2e_sig #(.PARA_CANFD_E2E_W(32 + 6 + 32 + DW * 32)) u_src_sig (.i_data({fpay, fts, fflags, fword0}), .o_sig(fsig));
  always @(posedge clk) if (e2e_ev) n_e2e++;
  logic        pop, idle, drain_ovr;
  logic [1:0]  anfs, anfe;
  logic        rrfs, rrfe;
  logic [7:0]  sf_num;
  logic [6:0]  ef_num;
  logic [15:0] sf_start, ef_start, f0_start, f1_start, b_start;
  logic [6:0]  f0_num, f1_num, f0_wm, f1_wm, b_num;
  logic        f0_ovw, f1_ovw;
  logic [2:0]  dsz0, dsz1, dszb;
  logic [5:0]  ack0_idx, ack1_idx;
  logic        ack0_go, ack1_go, ack0_clr, ack1_clr;
  logic [5:0]  gidx0, pidx0, gidx1, pidx1;
  logic [6:0]  fill0, fill1;
  logic        full0, full1;
  logic        i0_new, i0_wm, i0_ful, i0_lst, i1_new, i1_wm, i1_ful, i1_lst, ihpm, flt_ev;
  logic [31:0] nd0_set, nd1_set, nd0, nd1, fault;
  logic        hp_we, hp_wd, hp_fifo;
  logic [5:0]  hp_idx;
  logic [6:0]  hp_fidx;
  logic        ram_req, ram_we, ram_ack, ram_err;
  logic [31:0] ram_addr, ram_wdata, ram_rdata;
  logic [31:0] mem [0:16383];
  logic        err_on = 0;
  bit          ram_slow = 0;   // hold each RAM word 4 clocks (S10)
  int          slow_cnt = 0;
  logic [31:0] err_addr = 0;
  int n0_new, n0_wm, n0_ful, n0_lst, n1_new, n1_wm, n1_ful, n1_lst, n_hpm, n_flt, n_drain, n_wr, n_rd;
  logic [31:0] last_fault;

  always @(posedge clk) begin
    ram_ack <= 1'b0; ram_err <= 1'b0;
    if (ram_req && !ram_ack && ram_slow && slow_cnt < 4) slow_cnt++;
    else if (ram_req && !ram_ack) begin
      slow_cnt = 0;
      ram_ack <= 1'b1;
      ram_err <= err_on && (ram_addr == err_addr);
      if (ram_we) begin n_wr++; if (!(err_on && ram_addr == err_addr)) mem[ram_addr[13:0]] = ram_wdata; end
      else begin n_rd++; ram_rdata <= mem[ram_addr[13:0]]; end
    end
    if (!rst_n) begin nd0 <= 0; nd1 <= 0; end
    else begin nd0 <= nd0 | nd0_set; nd1 <= nd1 | nd1_set; end
    if (i0_new) n0_new++; if (i0_wm) n0_wm++; if (i0_ful) n0_ful++; if (i0_lst) n0_lst++;
    if (i1_new) n1_new++; if (i1_wm) n1_wm++; if (i1_ful) n1_ful++; if (i1_lst) n1_lst++;
    if (ihpm) n_hpm++; if (drain_ovr) n_drain++;
    if (flt_ev) begin n_flt++; last_fault = fault; end
  end

  m_canfd_rxh #(.PARA_CANFD_DATA_MAX(DATA_MAX), .PARA_CANFD_RXFIFO_NUM(RXFIFO_NUM), .PARA_CANFD_RXF_MAX(RXF_MAX),
                .PARA_CANFD_RXBUF_MAX(RXBUF_MAX), .PARA_CANFD_RTR_EN(RTR_EN), .PARA_CANFD_TS_EN(TS_EN),
                .PARA_CANFD_TS_W(TS_W), .PARA_CANFD_SAF_E2E_BUILD(E2E)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1), .i_srst_req_bus(srst), .i_srst_busy_bus(srst_busy),
    .o_rx_drain_ovr_bus(drain_ovr),
    .i_rx_frame_valid_bus(fvalid), .i_rx_frame_word0(fword0), .i_rx_frame_flags_dlc(fflags),
    .i_rx_frame_timestamp(fts), .i_rx_frame_payload(fpay), .i_rx_frame_sig(fsig), .o_rx_frame_pop(pop),
    .o_e2e_event_bus(e2e_ev), .o_idle_bus(idle),
    .i_cfd_gfc_anfs(anfs), .i_cfd_gfc_anfe(anfe), .i_cfd_gfc_rrfs(rrfs), .i_cfd_gfc_rrfe(rrfe),
    .i_cfd_xidam_xidam(29'h1FFF_FFFF), .i_cfd_sf_cfg_sf_start(sf_start), .i_cfd_sf_cfg_sf_num(sf_num),
    .i_cfd_ef_cfg_ef_start(ef_start), .i_cfd_ef_cfg_ef_num(ef_num),
    .i_cfd_rxf0_cfg_start(f0_start), .i_cfd_rxf0_cfg_num(f0_num), .i_cfd_rxf0_cfg_wm(f0_wm), .i_cfd_rxf0_cfg_ovw(f0_ovw),
    .i_cfd_rxf1_cfg_start(f1_start), .i_cfd_rxf1_cfg_num(f1_num), .i_cfd_rxf1_cfg_wm(f1_wm), .i_cfd_rxf1_cfg_ovw(f1_ovw),
    .i_cfd_rxb_cfg_start(b_start), .i_cfd_rxb_cfg_num(b_num),
    .i_cfd_esz_rxf0_dsz(dsz0), .i_cfd_esz_rxf1_dsz(dsz1), .i_cfd_esz_rxb_dsz(dszb),
    .i_cfd_rxb_nd0_newd(nd0), .i_cfd_rxb_nd1_newd(nd1),
    .i_cfd_rxf0_ack_ack_idx(ack0_idx), .i_cfd_rxf0_ack_ack_go(ack0_go), .i_cfd_rxf1_ack_ack_idx(ack1_idx),
    .i_cfd_rxf1_ack_ack_go(ack1_go), .o_cfd_rxf0_ack_clear(ack0_clr), .o_cfd_rxf1_ack_clear(ack1_clr),
    .o_cfd_rxf0_sts_gidx(gidx0), .o_cfd_rxf0_sts_pidx(pidx0), .o_cfd_rxf0_sts_fill(fill0), .o_cfd_rxf0_sts_full(full0),
    .o_cfd_rxf0_sts_lost(), .o_cfd_rxf1_sts_gidx(gidx1), .o_cfd_rxf1_sts_pidx(pidx1), .o_cfd_rxf1_sts_fill(fill1),
    .o_cfd_rxf1_sts_full(full1), .o_cfd_rxf1_sts_lost(), .i_cfd_irq_raw_rx0_lst(1'b0), .i_cfd_irq_raw_rx1_lst(1'b0),
    .o_cfd_irq_rx0_new(i0_new), .o_cfd_irq_rx0_wm(i0_wm), .o_cfd_irq_rx0_ful(i0_ful), .o_cfd_irq_rx0_lst(i0_lst),
    .o_cfd_irq_rx1_new(i1_new), .o_cfd_irq_rx1_wm(i1_wm), .o_cfd_irq_rx1_ful(i1_ful), .o_cfd_irq_rx1_lst(i1_lst),
    .o_cfd_rxb_nd0_set(nd0_set), .o_cfd_rxb_nd1_set(nd1_set), .o_rxb_nd0_hw_we(), .o_rxb_nd0_hw_wdata(),
    .o_rxb_nd1_hw_we(), .o_rxb_nd1_hw_wdata(), .o_cfd_hpm_sts_hp_vld_hw_we(hp_we), .o_cfd_hpm_sts_hp_vld_hw_wdata(hp_wd),
    .o_rxb_nd_srst_clr_bus(), .o_cfd_hpm_sts_hp_fifo(hp_fifo), .o_cfd_hpm_sts_hp_idx(hp_idx),
    .o_cfd_hpm_sts_hp_fidx(hp_fidx), .o_cfd_irq_hpm(ihpm), .o_cfd_rx_ram_flt_event(flt_ev), .o_cfd_rx_fault_addr(fault),
    .o_cfd_rx_sts_flt_busy(), .o_cfd_rx_sts_flt_peak(),
    .o_rx_ram_req(ram_req), .o_rx_ram_we(ram_we), .o_rx_ram_addr(ram_addr), .o_rx_ram_wdata(ram_wdata),
    .i_rx_ram_ack(ram_ack), .i_rx_ram_rdata(ram_rdata), .i_rx_ram_err(ram_err));

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL %s t=%0t", label, $time); end
    else $display("CHECK ok   %s", label);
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
  function automatic logic [31:0] pw(input int k); return 32'hC0DE_0000 | 32'(k); endfunction
  // standard filter element: [31:29] action [28:27] type [26:16] id2 [10:0] id1
  function automatic logic [31:0] sfe(input int act, input int typ, input logic [10:0] id1, input logic [10:0] id2);
    return {3'(act), 2'(typ), id2, 5'd0, id1};
  endfunction
  task automatic clr_cnt;
    n0_new = 0; n0_wm = 0; n0_ful = 0; n0_lst = 0; n1_new = 0; n1_wm = 0; n1_ful = 0; n1_lst = 0; n_hpm = 0; n_flt = 0;
    n_drain = 0; n_wr = 0; n_rd = 0; last_fault = 32'hFFFF_FFFF;
  endtask
  // present one frame (base when xtd = 0: id is the 11-bit identifier) at the head of the frame FIFO and wait for its pop
  task automatic rx(input logic [28:0] id, input bit xtd, input bit rtr, input bit fdf, input int dlc);
    @(negedge clk);
    fword0 = {1'b0, xtd, rtr, xtd ? id : {id[10:0], 18'd0}}; fflags = {fdf, 1'b0, 4'(dlc)}; fts = 32'hABCD_1234;
    for (int k = 0; k < DW; k++) fpay[k*32 +: 32] = pw(k);
    fvalid = 1;
    cycles = 0;
    while (!pop && cycles < 4000) begin tick(); cycles++; end
    fvalid = 0;
    while (!idle && cycles < 4000) begin tick(); cycles++; end
    chk(cycles < 4000, "frame released by the handler");
    ticks(2);
  endtask
  task automatic do_reset;
    @(negedge clk); rst_n = 0;
    srst = 0; srst_busy = 0; fvalid = 0; fword0 = 0; fflags = 0; fts = 0; fpay = '0;
    anfs = 0; anfe = 0; rrfs = 0; rrfe = 0; sf_num = 0; ef_num = 0; sf_start = 16'd10; ef_start = 16'd60;
    f0_start = 16'd1000; f1_start = 16'd3000; b_start = 16'd6000; f0_num = 4; f1_num = 4; f0_wm = 0; f1_wm = 0;
    b_num = 64; f0_ovw = 0; f1_ovw = 0; dsz0 = 0; dsz1 = 0; dszb = 0; ack0_idx = 0; ack1_idx = 0; ack0_go = 0; ack1_go = 0;
    err_on = 0; err_addr = 0;
    for (int j = 0; j < 16384; j++) mem[j] = 32'hDEAD_BEEF;
    repeat (3) @(negedge clk); rst_n = 1; repeat (2) @(negedge clk);
    clr_cnt();
  endtask
  task automatic ack0(input int idx);
    @(negedge clk); ack0_idx = 6'(idx); ack0_go = 1;
    for (int k = 0; k < 10 && !ack0_clr; k++) tick();
    chk(ack0_clr, "FIFO 0 acknowledge consumed (ack_go cleared)"); ack0_go = 0; ticks(2);
  endtask
  task automatic ack1(input int idx);
    @(negedge clk); ack1_idx = 6'(idx); ack1_go = 1;
    for (int k = 0; k < 10 && !ack1_clr; k++) tick();
    chk(ack1_clr, "FIFO 1 acknowledge consumed (ack_go cleared)"); ack1_go = 0; ticks(2);
  endtask

  int base, nb, ts_exp;
  logic [31:0] w;
  initial begin
    ts_exp = (TS_EN == 0) ? 0 : (TS_W == 16) ? 32'h0000_1234 : 32'hABCD_1234;
    // ------------------------------------------------------------ S1 element sizes
    for (int d = 0; d < 8; d++) begin
      do_reset(); dsz0 = 3'(d);
      rx(29'h123, 0, 0, 1, 15); rx(29'h124, 0, 0, 1, 15);
      base = 1000 + (3 + dszw(d));                          // element 1
      nb = (64 < DATA_MAX ? 64 : DATA_MAX);
      w = 0;
      for (int k = 0; k < dszw(d); k++) if (mem[base + 3 + k] != ((k < nb / 4) ? pw(k) : 32'd0)) w++;
      chk(fill0 == 2 && pidx0 == 2 && mem[base] == {3'b000, 11'h124, 18'd0} && mem[base + 2] == ts_exp && w == 0 &&
          mem[base + 1][21:16] == 6'h2F && mem[base + 1][31] == 1'b1 && mem[base + 3 + dszw(d)] == 32'hDEAD_BEEF,
          $sformatf("dsz %0d: element stride %0d words, header, ANMF, time stamp, %0d data words", d, 3 + dszw(d), dszw(d)));
    end
    // Classic DLC 12 = 8 bytes; FD DLC 12 = 24 bytes cut by DATA_MAX
    do_reset(); dsz0 = 3'd7; rx(29'h125, 0, 0, 0, 12);
    w = 0; for (int k = 0; k < 16; k++) if (mem[1003 + k] != ((k < 2) ? pw(k) : 32'd0)) w++;
    chk(w == 0 && mem[1001][19:16] == 4'd12, "Classic DLC 12: 8 data bytes stored, DLC field kept");
    rx(29'h126, 0, 0, 1, 12);
    nb = (24 < DATA_MAX) ? 24 : DATA_MAX;
    w = 0; for (int k = 0; k < 16; k++) if (mem[1019 + 3 + k] != ((k < nb / 4) ? pw(k) : 32'd0)) w++;
    chk(w == 0, $sformatf("FD DLC 12: %0d data bytes stored (PARA_CANFD_DATA_MAX %0d), rest of the element zero", nb, DATA_MAX));
    // ------------------------------------------------------------ S2 remote frames
    do_reset(); sf_num = 1; mem[10] = sfe(1, 1, 11'h130, 11'h131); rrfs = 1; rx(29'h130, 0, 1, 0, 4);
    chk(fill0 == 0 && n_rd == 0, "remote base frame with rrfs: rejected without a filter read");
    rrfs = 0; rrfe = 1; rx(29'h1ABCDEF, 1, 1, 0, 4);
    chk(fill0 == 0 && n_rd == 0, "remote extended frame with rrfe: rejected");
    rrfe = 0; rx(29'h131, 0, 1, 0, 4);
    if (RTR_EN == 1) chk(fill0 == 1 && mem[1000][29] && mem[1000][28:18] == 11'h131 && mem[1003] == 32'd0 && mem[1004] == 32'd0,
                         "remote frame accepted: stored, RTR bit set, data words zero");
    else chk(fill0 == 0, "PARA_CANFD_RTR_EN = 0: a remote frame is never stored");
    // ------------------------------------------------------------ S3 RAM error on a filter word
    do_reset(); sf_num = 1; mem[10] = sfe(1, 1, 11'h140, 11'h141); err_on = 1; err_addr = 10;
    rx(29'h140, 0, 0, 0, 1);
    chk(fill0 == 0 && n0_lst == 0 && n_wr == 0, "RAM error on the standard filter word: frame dropped, no store, no lost");
    for (int k = 0; k < 2; k++) begin
      do_reset(); ef_num = 1; mem[60] = {3'd1, 29'h0000_0100}; mem[61] = {2'd1, 1'b0, 29'h0000_0101};
      err_on = 1; err_addr = 60 + k; rx(29'h100, 1, 0, 0, 1);
      chk(fill0 == 0 && n0_lst == 0 && n_wr == 0, $sformatf("RAM error on extended filter word %0d: frame dropped", k));
    end
    do_reset(); ef_num = 1; mem[60] = {3'd1, 29'h0000_0100}; mem[61] = {2'd1, 1'b0, 29'h0000_0101}; rx(29'h101, 1, 0, 0, 1);
    chk(fill0 == 1 && mem[1001][31] == 0 && mem[1001][30:24] == 0, "extended dual filter match: FIFO 0, ANMF 0, filter index 0");
    // ------------------------------------------------------------ S4 FIFO 1, acknowledges, events
    do_reset(); anfs = 2'd1; f1_wm = 2; f1_num = 3;
    rx(29'h150, 0, 0, 0, 1); rx(29'h151, 0, 0, 0, 1); rx(29'h152, 0, 0, 0, 1);
    if (RXFIFO_NUM == 2) begin
      chk(fill1 == 3 && full1 && n1_new == 3 && n1_wm == 1 && n1_ful == 1 && fill0 == 0,
          "global rule anfs 1: FIFO 1, new 3, watermark once, full once");
      rx(29'h153, 0, 0, 0, 1);
      chk(fill1 == 3 && n1_lst == 1, "FIFO 1 full in blocking mode: dropped, rx1_lst");
      ack1(3); chk(fill1 == 3 && gidx1 == 0, "FIFO 1 acknowledge index 3 >= num: ignored");
      ack1(1); chk(fill1 == 1 && gidx1 == 2, "FIFO 1 acknowledge index 1: fill 1, get index 2");
      ack1(0); chk(fill1 == 1 && gidx1 == 2, "FIFO 1 acknowledge of 2 entries with fill 1: ignored");
      ack1(2); chk(fill1 == 0 && gidx1 == 0, "FIFO 1 acknowledge of the last index: get index wraps to 0");
      clr_cnt(); f1_num = 0; rx(29'h154, 0, 0, 0, 1);
      chk(n1_lst == 1 && fill1 == 0, "FIFO 1 size 0: dropped, rx1_lst");
      clr_cnt(); f1_num = 7'(RXF_MAX + 1); rx(29'h155, 0, 0, 0, 1);
      chk(n1_lst == 1 && fill1 == 0, "FIFO 1 size above RXF_MAX: dropped, rx1_lst");
      clr_cnt(); f1_num = 2; f1_ovw = 1; rx(29'h156, 0, 0, 0, 1); rx(29'h157, 0, 0, 0, 1); rx(29'h158, 0, 0, 0, 1);
      chk(fill1 == 2 && n1_lst == 1 && gidx1 == 1 && mem[3000 + 5 * 0] == {3'b000, 11'h158, 18'd0},
          "FIFO 1 overwrite: oldest element replaced, get index moved, rx1_lst");
    end else begin
      chk(fill0 == 0 && fill1 == 0 && n1_lst == 0 && gidx1 == 0 && pidx1 == 0 && !full1,
          "PARA_CANFD_RXFIFO_NUM = 1: FIFO 1 action drops the frame, FIFO 1 status reads 0, no rx1_lst");
    end
    do_reset(); f0_num = 3; rx(29'h160, 0, 0, 0, 1); rx(29'h161, 0, 0, 0, 1);
    ack0(5); chk(fill0 == 2 && gidx0 == 0, "FIFO 0 acknowledge index above num: ignored");
    ack0(0); chk(fill0 == 1 && gidx0 == 1, "FIFO 0 acknowledge index 0: fill 1, get index 1");
    ack0(0); chk(fill0 == 1 && gidx0 == 1, "FIFO 0 acknowledge across the wrap with count above fill: ignored");
    // ------------------------------------------------------------ S5 high priority and buffers
    do_reset(); sf_num = 4; f0_num = 4;
    mem[10] = sfe(4, 1, 11'h170, 11'h170);                // hp -> FIFO 0
    mem[11] = sfe(5, 1, 11'h171, 11'h171);                // hp -> FIFO 1
    mem[12] = sfe(6, 1, 11'h172, {5'd0, 6'd5});           // id 0x172 -> buffer 5 (id2 field carries the index)
    mem[13] = sfe(6, 1, 11'h173, {5'd0, 6'd33});          // id 0x173 -> buffer 33
    rx(29'h170, 0, 0, 0, 1);
    chk(fill0 == 1 && n_hpm == 1 && hp_fifo == 0 && hp_idx == 0 && hp_fidx == 0 && n0_new == 1,
        "action 4: stored in FIFO 0, hpm event, cfd_hpm_sts fifo 0 index 0 filter 0");
    rx(29'h171, 0, 0, 0, 1);
    if (RXFIFO_NUM == 2) chk(fill1 == 1 && n_hpm == 2 && hp_fifo == 1 && hp_idx == 0 && hp_fidx == 1,
                            "action 5: stored in FIFO 1, hpm event, cfd_hpm_sts fifo 1 filter 1");
    else chk(fill1 == 0 && n_hpm == 1, "action 5 without FIFO 1: dropped, no hpm");
    b_num = 4; rx(29'h172, 0, 0, 0, 1);
    chk(nd0 == 0 && nd1 == 0, "buffer action with index 5 >= rxb num 4: dropped, no new-data flag");
    b_num = 64; rx(29'h172, 0, 0, 0, 1);
    if (RXBUF_MAX > 5) chk(nd0 == 32'h20 && mem[6000 + 5 * 5][31:0] == {3'b000, 11'h172, 18'd0}, "buffer 5 stored, nd0 bit 5");
    else chk(nd0 == 0, "buffer 5 >= PARA_CANFD_RXBUF_MAX: dropped");
    rx(29'h173, 0, 0, 0, 1);
    if (RXBUF_MAX > 33) chk(nd1 == 32'h2, "buffer 33 stored, nd1 bit 1");
    else chk(nd1 == 0, "buffer 33 >= PARA_CANFD_RXBUF_MAX: dropped");
    // ------------------------------------------------------------ S6 span beyond the RAM
    for (int t = 0; t < 3; t++) begin
      do_reset(); sf_num = 1; mem[10] = sfe(t == 0 ? 1 : t == 1 ? 2 : 6, 1, 11'h180, t == 2 ? 11'd2 : 11'h180);
      f0_start = 16'd16382; f1_start = 16'd16382; b_start = 16'd16376;   // buffer 2: 16376 + 2 x 5 = 16386
      rx(29'h180, 0, 0, 0, 1);
      if (t == 1 && RXFIFO_NUM == 1) chk(n_flt == 0 && n_wr == 0, "no FIFO 1: no store check");
      else if (t == 2 && RXBUF_MAX <= 2) chk(n_flt == 0 && n_wr == 0, "buffer 2 not built: dropped");
      else chk(n_flt == 1 && n_wr == 0 && last_fault == (t == 2 ? 16386 + 4 : 16382 + 4) &&
               n0_lst == (t == 0) && n1_lst == (t == 1) && nd0 == 0,
               $sformatf("%s span beyond the RAM: ram_flt at the span end, %s, nothing written",
                         t == 0 ? "FIFO 0" : t == 1 ? "FIFO 1" : "buffer", t == 2 ? "no new-data flag" : "lost event"));
    end
    // ------------------------------------------------------------ S7 RAM error on each store word
    // element 0 of FIFO 0/1 at 1000/3000 (dsz 0: 5 words): mark = base + 1 (overwrite), data base + 3, ts + 2, w1 + 1, w0 + 0
    for (int t = 0; t < 3; t++) begin
      for (int k = 0; k < 5; k++) begin
        if (t == 1 && RXFIFO_NUM == 1) continue;
        if (t == 2 && RXBUF_MAX <= 1) continue;
        do_reset(); sf_num = 1; mem[10] = sfe(t == 0 ? 1 : t == 1 ? 2 : 6, 1, 11'h190, t == 2 ? 11'd1 : 11'h190);
        f0_ovw = (k == 0); f1_ovw = (k == 0);
        base = (t == 0) ? 1000 : (t == 1) ? 3000 : 6005;
        err_on = 1; err_addr = base + ((k == 0) ? 1 : (k == 1) ? 3 : (k == 2) ? 2 : (k == 3) ? 1 : 0);
        if (k == 3 && t == 2) err_on = 0;                      // the buffer always marks word 1 first: case k 0
        rx(29'h190, 0, 0, 0, 1);
        if (err_on) chk((t == 0 ? (n0_lst == 1 && fill0 == 0 && pidx0 == 0) : t == 1 ? (n1_lst == 1 && fill1 == 0 && pidx1 == 0)
                        : (nd0 == 0)) && n0_new == 0 && n1_new == 0,
                        $sformatf("RAM error on store step %0d of %s: %s", k, t == 0 ? "FIFO 0" : t == 1 ? "FIFO 1" : "buffer 1",
                                  t == 2 ? "no new-data flag" : "lost event, index and fill unchanged"));
      end
    end
    // ------------------------------------------------------------ S8 soft reset while a frame waits
    do_reset(); rx(29'h1A0, 0, 0, 0, 1); chk(fill0 == 1, "frame stored before the soft reset"); clr_cnt();
    @(negedge clk); fword0 = {3'b000, 11'h1A1, 18'd0}; fflags = 6'd1; fvalid = 1; srst = 1;
    @(negedge clk); srst = 0;
    for (int k = 0; k < 10 && !pop; k++) tick();
    fvalid = 0; ticks(5);
    chk(n_drain == 1 && fill0 == 0 && pidx0 == 0 && n_wr == 0, "soft reset with a waiting frame: drained, ovr reported, FIFO cleared");
    clr_cnt(); @(negedge clk); srst_busy = 1; fword0 = {3'b000, 11'h1A2, 18'd0}; fvalid = 1;
    for (int k = 0; k < 10 && !pop; k++) tick();
    fvalid = 0; ticks(3); srst_busy = 0; ticks(3);
    chk(n_drain == 1 && n_wr == 0 && n_rd == 0 && fill0 == 0, "soft reset busy: a completed frame is drained with ovr (BUG-213)");
    // ------------------------------------------------------------ S9 DLC sweep, FIFO 0 limits, non-matching filters
    do_reset(); dsz0 = 3'd7; f0_num = 2; f0_ovw = 1;
    for (int dlc = 0; dlc < 16; dlc++) begin
      for (int fd = 0; fd < 2; fd++) begin
        int ix, nbytes, nz;
        ix = pidx0; rx(29'h1B0 + dlc, 0, 0, fd, dlc);
        nbytes = dlc_bytes(dlc, fd); if (nbytes > DATA_MAX) nbytes = DATA_MAX;
        base = 1000 + ix * 19; nz = 0;
        for (int k = 0; k < 16; k++) if ((mem[base + 3 + k] != 0) != (k < (nbytes + 3) / 4)) nz++;
        chk(nz == 0 && mem[base + 1][19:16] == 4'(dlc) && mem[base + 1][21] == 1'(fd),
            $sformatf("DLC %0d %s: %0d payload bytes stored, rest zero, DLC and FDF kept", dlc, fd ? "FD" : "Classic", nbytes));
      end
    end
    do_reset(); f0_num = 3; f0_wm = 2;
    rx(29'h1C0, 0, 0, 0, 1); rx(29'h1C1, 0, 0, 0, 1);
    chk(n0_wm == 1 && n0_ful == 0 && fill0 == 2, "FIFO 0 watermark 2 reached once");
    rx(29'h1C2, 0, 0, 0, 1);
    chk(n0_ful == 1 && full0 && fill0 == 3, "FIFO 0 full event at fill = num");
    rx(29'h1C3, 0, 0, 0, 1);
    chk(n0_lst == 1 && fill0 == 3 && pidx0 == 0, "FIFO 0 full, blocking: dropped, rx0_lst");
    f0_ovw = 1; clr_cnt(); rx(29'h1C4, 0, 0, 0, 1);
    chk(n0_lst == 1 && fill0 == 3 && gidx0 == 1 && pidx0 == 1 && mem[1000] == {3'b000, 11'h1C4, 18'd0},
        "FIFO 0 full, overwrite: oldest element replaced, get index moved, rx0_lst");
    clr_cnt(); f0_num = 0; f0_ovw = 0; rx(29'h1C5, 0, 0, 0, 1);
    chk(n0_lst == 1, "FIFO 0 size 0: dropped, rx0_lst");
    do_reset(); anfe = 2'd0; rx(29'h1ABCDE, 1, 0, 0, 1);
    chk(fill0 == 1 && mem[1001][31] && n_rd == 0, "extended frame, no extended filter: global rule anfe 0, FIFO 0, ANMF");
    anfe = 2'd2; rx(29'h1ABCDF, 1, 0, 0, 1);
    chk(fill0 == 1 && n0_lst == 0 && n_wr == 5, "global rule anfe 2: rejected, nothing stored");
    anfs = 2'd3; rx(29'h1D0, 0, 0, 0, 1);
    chk(fill0 == 1 && n_wr == 5, "global rule anfs 3: rejected");
    do_reset(); sf_num = 2; mem[10] = sfe(1, 1, 11'h1E0, 11'h1E1); mem[11] = sfe(1, 1, 11'h1E2, 11'h1E3);
    rx(29'h1E4, 0, 0, 0, 1);
    chk(fill0 == 1 && n_rd == 2 && mem[1001][31] && mem[1001][30:24] == 0, "no standard filter matches: both read, ANMF, FIFO 0");
    ef_num = 1; mem[60] = {3'd1, 29'h100}; mem[61] = {2'd1, 1'b0, 29'h101}; anfe = 2'd1; rx(29'h102, 1, 0, 0, 1);
    if (RXFIFO_NUM == 2) chk(fill1 == 1 && mem[3001][31], "no extended filter matches: anfe 1, FIFO 1, ANMF");
    else chk(fill1 == 0, "no extended filter matches, anfe 1 without FIFO 1: dropped");
    clr_cnt(); @(negedge clk); srst = 1; @(negedge clk); srst = 0; ticks(4);
    chk(fill0 == 0 && pidx0 == 0 && gidx0 == 0 && fill1 == 0 && n_drain == 0, "soft reset without a frame: indexes and fill cleared, no ovr");
    // ------------------------------------------------------------ S11 a smaller FIFO after traffic (BUG-656)
    if (RXF_MAX >= 16) for (int e = 0; e < 2; e++) begin
      // e = 0: empty FIFO with indexes 9; e = 1: nine elements still stored
      do_reset(); f0_num = 16; f1_num = 16; sf_num = 1; mem[10] = sfe(1, 1, 11'h1F1, 11'h1F1); anfs = 2'd1;
      for (int k = 0; k < 9; k++) begin rx(29'h1F1, 0, 0, 0, 1); if (RXFIFO_NUM == 2) rx(29'h1F2, 0, 0, 0, 1); end
      if (e == 0) begin ack0(8); if (RXFIFO_NUM == 2) ack1(8); end
      chk(pidx0 == 9 && gidx0 == (e ? 0 : 9) && fill0 == (e ? 9 : 0), "FIFO 0 of 16 after nine frames");
      f0_num = 4; f1_num = 4; ticks(3);
      chk(pidx0 == 0 && gidx0 == 0 && fill0 == 0 && pidx1 == 0 && gidx1 == 0 && fill1 == 0,
          $sformatf("size 4: FIFO 0 put %0d get %0d fill %0d, FIFO 1 put %0d get %0d fill %0d (all 0)", pidx0, gidx0, fill0, pidx1, gidx1, fill1));
      for (int a = 1000; a < 5000; a++) mem[a] = 32'hDEAD_BEEF;
      rx(29'h1F1, 0, 0, 0, 1); rx(29'h1F2, 0, 0, 0, 1);
      w = 0;
      for (int a = 1000 + 20; a < 3000; a++) if (mem[a] != 32'hDEAD_BEEF) w++;
      for (int a = 3000 + 20; a < 5000; a++) if (mem[a] != 32'hDEAD_BEEF) w++;
      chk(w == 0 && mem[1000] == {3'b000, 11'h1F1, 18'd0} && fill0 == 1 && (RXFIFO_NUM == 1 || (mem[3000] == {3'b000, 11'h1F2, 18'd0} && fill1 == 1)),
          $sformatf("next frames in the first elements, %0d words outside the sections (0)", w));
    end
    // ------------------------------------------------------------ S10 frame signature (SM-08)
    chk(n_e2e == 0, $sformatf("no E2E event in the fault-free cases (%0d)", n_e2e));
    if (E2E == 1) begin
      do_reset(); sf_num = 1; mem[10] = sfe(1, 1, 11'h1F0, 11'h1F0); ram_slow = 1;
      @(negedge clk); fword0 = {3'b000, 11'h1F0, 18'd0}; fflags = 6'd1; fts = 32'h1234_5678;
      for (int k = 0; k < DW; k++) fpay[k*32 +: 32] = pw(k);
      fvalid = 1;
      cycles = 0; while (dut.reg_state == 5'd0 && cycles < 50) begin tick(); cycles++; end
      @(negedge clk); force dut.reg_frame_timestamp = 32'h0BAD_0BAD; ticks(2); release dut.reg_frame_timestamp;
      cycles = 0; while (!pop && cycles < 400) begin tick(); cycles++; end
      fvalid = 0; ticks(5); ram_slow = 0;
      chk(n_e2e > 0, "a frame register changed while the frame is held raises the E2E event");
    end
    $display("%s: RXFIFO_NUM %0d RXBUF_MAX %0d DATA_MAX %0d RTR_EN %0d TS_EN %0d TS_W %0d, %0d checks, %0d errors",
             errors == 0 ? "TB PASS" : "TB FAIL", RXFIFO_NUM, RXBUF_MAX, DATA_MAX, RTR_EN, TS_EN, TS_W, checks, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL: global timeout"); $finish; end
endmodule

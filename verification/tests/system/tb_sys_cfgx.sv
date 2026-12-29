`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_sys_cfgx (impl-2026-12-21 B6-Y, BUG-606, review F-53)
// Purpose   : smoke, reset and register test of the reduced and extreme builds that were only elaborated before
//             (REQ-VER-002: CFG-MIN and the parameter extremes of HDS section 8). The same testbench runs on every build;
//             every expectation is computed from the build defines of can_node.sv, so a build is checked against the
//             HDS and not against itself.
// Builds    : b6y_cfg_min  CFG-MIN of HDS section 8 (FD_EN 0, NISO_EN 0, RTR_EN 0, TDC_EN 0, TXEVT_EN 0, TRTX_EN 0, TS_EN 0,
//                          TOUT_EN 0, DMA_EN 0, PN_EN 0, RED_EN 0, IRQ_INJ_EN 0, RXFIFO_NUM 1, RXBUF_MAX 0, TXBUF_MAX 4,
//                          MRAM_AW 10, RXHOLD_DEPTH 2, DATA_MAX 8)
//             b6y_cfg_ext  low size extremes with FD (FD_EN 1, NISO_EN 0, TRTX_EN 0, TS_W 16, TOUT_EN 0, DMA_EN 0,
//                          RED_EN 0, IRQ_INJ_EN 0, RXFIFO_NUM 1, MRAM_AW 8, RXBUF_MAX 1, TXBUF_MAX 1, RXF_MAX 2, TXE_MAX 1,
//                          DATA_MAX 12) plus the high extremes PN_NUM 8, RXHOLD_DEPTH 8, TXH_PIPE_STAGES 2
// Checks    : X1 register: cfd_version; cfd_feat0 bits 16:0, data_max and cfd_feat1 equal the build (REQ-PARAM-001: the
//                option flags show the absence); a configuration register reads back what was written
//             X2 smoke: a Classic frame of node 0 is stored by nodes 1 and 2 (fields and data); Rx word 2 (timestamp) is
//                zero and cfd_ts_cnt is 0 when TS_EN is 0, non-zero and below 2^TS_W otherwise (HDS 9, Rx word 2)
//             X3 FD: FD_EN 1: an FD frame with BRS and DATA_MAX bytes is stored; FD_EN 0: an element with FDF = 1 is sent
//                as a Classical frame with DLC min(DLC, 8) (HDS 9, BUG-109; REQ-FUNC-003 "shall not transmit an FD
//                frame") and no FD frame is seen on the bus
//             X4 Tx event FIFO: TXEVT_EN 0: no Tx event is written (fill 0) although EFC is set; TXEVT_EN 1: one event
//                with the marker of the first frame, and with TXE_MAX 1 the FIFO is full
//             X5 build limits: a request bit at index TXBUF_MAX is ignored (no frame); with RXF_MAX 2 a third frame is
//                lost in blocking mode (fill 2, full, lost) (REQ-MSG-004, REQ-MSG-006)
//             X6 reference node (can_bfm): FD_EN 0: an FD frame is rejected (no element, LEC form error, REQ-FUNC-003);
//                RTR_EN 0: a remote frame is acknowledged and not stored (REQ-FUNC-002); RTR_EN 1: it is stored with RTR
//             X7 DMA_EN 0: no DMA request output rises during the whole run (REQ-PARAM-001, outputs tied low)
//             X8 reset: node 2 is reset (both domains); the registers read their reset values (cfd_ctrl INIT 1, cfd_nbt,
//                cfd_ecnt, cfd_rxf0_sts, cfd_txe_sts 0); after a new configuration node 2 sends and receives again
// Not checked: TOUT, PN wake-up, RED and TRTX features (their absence is shown only by cfd_feat0); Rx FIFO 1 and the
//             dedicated Rx buffers; area (synthesis report SYN.md).
// Replay    : python verification/env/run_regression.py b6y_cfg_min b6y_cfg_ext
// ---------------------------------------------------------------------------------------------------------------
module tb_sys_cfgx;
`include "sys_env.svh"
  localparam bit FD = `FD_EN_N;
  localparam logic [31:0] OPTS = FD ? 32'h000000C0 : 32'h0;     // fdoe, brse when FD is built
  localparam logic [15:0] R_FEAT1 = 16'h004, R_FEAT0 = 16'h008, R_CTRL = 16'h010, R_NBT = 16'h014, R_ECNT = 16'h024,
                          R_LEC = 16'h028, R_RXF0_STS = 16'h080, R_TXB_REQ = 16'h0A0, R_TXE_STS = 16'h0C4,
                          R_TS_CNT = 16'h0D4;
  localparam logic [31:0] NBT_CFG = (32'd9 << 25) | (32'd29 << 18) | (32'd38 << 9) | 32'd0;
`ifndef TT_EN_N
  localparam bit TT = 0;
`else
  localparam bit TT = `TT_EN_N;
`endif
  localparam int DCODE = (`DATA_MAX_N == 8) ? 0 : (`DATA_MAX_N == 12) ? 1 : (`DATA_MAX_N == 16) ? 2 : (`DATA_MAX_N == 20) ? 3 :
                         (`DATA_MAX_N == 24) ? 4 : (`DATA_MAX_N == 32) ? 5 : (`DATA_MAX_N == 48) ? 6 : 7;
  // the expected option flags of cfd_feat0 bits 16:0 (field order of the register map)
  localparam logic [16:0] FEAT0_EXP = {(`RXFIFO_NUM_N > 1) ? 1'b1 : 1'b0, 1'(`IRQ_INJ_N), 1'(`RED_EN_N), 1'b0, 1'(TT),
                                       1'(`PN_EN_N), 1'(`DMA_EN_N), 1'(`TOUT_EN_N), 1'(`TS_EXT_N), (`TS_W_N == 32) ? 1'b1 : 1'b0,
                                       1'(`TS_EN_N), 1'(`TRTX_EN_N), 1'(`TXEVT_EN_N), 1'(`TDC_EN_N), 1'(`RTR_EN_N),
                                       1'(`NISO_EN_N), 1'(`FD_EN_N)};
  // cfd_feat1 without the safety bits: mram_aw, pn_num, trig_num (default 16), rxbuf_max, txbuf_max
  localparam logic [27:0] FEAT1_EXP = {4'(`MRAM_AW_N), 4'(`PN_NUM_N), 7'd16, 7'(`RXBUF_MAX_N), 6'(`TXBUF_MAX_N)};
  // the Message RAM map of can_node.sv (same expressions; hierarchical parameter references are avoided)
  localparam int TXB_BASE = (`MRAM_AW_N < 10) ? 16'h080 : 16'h200, TXE_BASE = (`MRAM_AW_N < 10) ? 16'h0C0 : 16'h300;
  localparam int TX_WORDS = 2 + `DATA_MAX_N / 4, RXF0_NUM = (`RXF_MAX_N < 16) ? `RXF_MAX_N : 16;
  localparam int SHADOW = 16'h3000;    // testbench-only copy of an expected wire frame, outside every Message RAM map

  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got, ok;
  frame_t f, g, h;
  int nfr, dma_rises = 0;
  bit bok;

  // X7: the DMA request outputs of every node
  always @(posedge n0.o_dma_req_rx0 or posedge n0.o_dma_req_rx1 or posedge n0.o_dma_req_tx or posedge n0.o_dma_req_txe or
           posedge n1.o_dma_req_rx0 or posedge n1.o_dma_req_rx1 or posedge n1.o_dma_req_tx or posedge n1.o_dma_req_txe or
           posedge n2.o_dma_req_rx0 or posedge n2.o_dma_req_rx1 or posedge n2.o_dma_req_tx or posedge n2.o_dma_req_txe)
    dma_rises++;

  // a frame limited to the bytes that the build can carry (DATA_MAX) and to the bytes of its DLC
  function automatic logic [511:0] cut(input logic [511:0] x, input int nb);
    logic [511:0] r;
    r = '0;
    for (int i = 0; i < nb; i++) r[8*i +: 8] = x[8*i +: 8];
    return r;
  endfunction

  task automatic drain(input int n);
    do n_rx0_pop(n, got, w0, w1, w2, d); while (got);
  endtask

  initial begin
    $display("INFO build: FD_EN %0d RTR_EN %0d TXEVT_EN %0d TS_EN %0d TS_W %0d DMA_EN %0d PN_NUM %0d MRAM_AW %0d RXFIFO_NUM %0d RXBUF_MAX %0d TXBUF_MAX %0d RXF_MAX %0d TXE_MAX %0d DATA_MAX %0d RXHOLD_DEPTH %0d",
             `FD_EN_N, `RTR_EN_N, `TXEVT_EN_N, `TS_EN_N, `TS_W_N, `DMA_EN_N, `PN_NUM_N, `MRAM_AW_N, `RXFIFO_NUM_N,
             `RXBUF_MAX_N, `TXBUF_MAX_N, `RXF_MAX_N, `TXE_MAX_N, `DATA_MAX_N, `RXHOLD_DEPTH_N);
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    case_begin("X1", "register test: version, option flags of the build, read-back");
    for (int n = 0; n < 3; n++) begin
      n_apb_read(n, 16'h0000, v);
      chk(v === 32'h0001_0000, $sformatf("N%0d cfd_version %h, expected 00010000", n, v));
      n_apb_read(n, R_FEAT0, v);
      chk(v[16:0] === FEAT0_EXP, $sformatf("N%0d cfd_feat0[16:0] %h, expected %h (build options)", n, v[16:0], FEAT0_EXP));
      chk(v[25:23] === 3'(DCODE), $sformatf("N%0d cfd_feat0.data_max %0d, expected %0d", n, v[25:23], DCODE));
      n_apb_read(n, R_FEAT1, v);
      chk(v[27:0] === FEAT1_EXP, $sformatf("N%0d cfd_feat1[27:0] %h, expected %h", n, v[27:0], FEAT1_EXP));
      n_apb_read(n, R_NBT, v);
      chk(v === NBT_CFG, $sformatf("N%0d cfd_nbt reads %h, written %h", n, v, NBT_CFG));
    end
    case_end();

    case_begin("X2", "smoke: one Classic frame, timestamp of the build");
    f = mk_std(11'h123, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'hA001);
    #20000;
    for (int n = 1; n < 3; n++) begin
      n_rx0_pop(n, got, w0, w1, w2, d);
      chk(got, $sformatf("N%0d: no element in Rx FIFO 0", n));
      if (got) begin
        check_rx($sformatf("N%0d", n), f, w0, w1, w2, d);
        if (`TS_EN_N == 0) chk(w2 === 32'd0, $sformatf("N%0d Rx word 2 (timestamp) %h with TS_EN 0, expected 0", n, w2));
        else chk(w2 !== 32'd0 && (`TS_W_N == 32 || w2 < 32'h10000),
                 $sformatf("N%0d Rx word 2 (timestamp) %h, expected non-zero and below 2^%0d", n, w2, `TS_W_N));
      end
    end
    n_apb_read(1, R_TS_CNT, v);
    if (`TS_EN_N == 0) chk(v === 32'd0, $sformatf("cfd_ts_cnt %h with TS_EN 0, expected 0", v));
    else chk(v !== 32'd0 && (`TS_W_N == 32 || v < 32'h10000), $sformatf("cfd_ts_cnt %h, expected non-zero below 2^%0d", v, `TS_W_N));
    case_end();

    case_begin("X4", "Tx event FIFO of the build (EFC set in every Tx element)");
    n_apb_read(0, R_TXE_STS, v);
    if (`TXEVT_EN_N == 0) chk(v[5:0] === 6'd0, $sformatf("cfd_txe_sts %h: a Tx event was stored with TXEVT_EN 0", v));
    else begin
      chk(v[5:0] === 6'd1, $sformatf("cfd_txe_sts.fill %0d after one frame with EFC, expected 1", v[5:0]));
      if (`TXE_MAX_N == 1) chk(v[18] === 1'b1, $sformatf("cfd_txe_sts %h: TXE_MAX 1 and one event, expected full", v));
      w1 = node_word(0, TXE_BASE + 3 * int'(v[11:6]) + 1);
      // can_node leaves cfd_txe_cfg.mm16 at 0: the event keeps the low marker byte only (HDS cfd_txe_cfg.mm16)
      chk(w1[15:0] === 16'h0001, $sformatf("Tx event word 1 marker %h, expected 0001 (low byte of A001, mm16 0)", w1[15:0]));
    end
    case_end();

    case_begin("X3", FD ? "FD frame with BRS and DATA_MAX bytes" : "FDF element sent as Classical frame (FD_EN 0)");
    nfr = frames_on_bus();
    if (FD) begin
      f = mk_fd(11'h2A5, 4'(dlc_of(`DATA_MAX_N)), 1'b1);
      send_frame(0, 0, f, 16'hA002);
      #20000;
      expect_rx(1, "N1 FD", f);
      expect_rx(2, "N2 FD", f);
    end else begin
      f = mk_fd(11'h2A5, 4'd12, 1'b0);                         // FDF = 1, DLC 12 (24 bytes) in the element
      g = f; g.fdf = 1'b0; g.brs = 1'b0; g.dlc = 4'd8; g.data = cut(f.data, 8);
      // the expected wire frame for the scoreboard of the bus monitor (it searches the RAM models for the Tx element)
      n0.mem[SHADOW]     = {1'b0, g.xtd, g.rtr, g.id29};
      n0.mem[SHADOW + 1] = {8'd0, 1'b1, 1'b0, 1'b0, 1'b0, g.dlc, 16'hA002};
      n0.mem[SHADOW + 2] = g.data[31:0];
      n0.mem[SHADOW + 3] = g.data[63:32];
      send_frame(0, 0, f, 16'hA002);
      #20000;
      expect_rx(1, "N1 FDF element", g);
      expect_rx(2, "N2 FDF element", g);
      chk(bus.mon.n_fd == 0, $sformatf("%0d FD frames on the bus of an FD_EN 0 build", bus.mon.n_fd));
    end
    chk(frames_on_bus() == nfr + 1, $sformatf("frames on bus %0d, expected %0d", frames_on_bus(), nfr + 1));
    case_end();

    if (`RTR_EN_N == 0) begin
      case_begin("X9", "element with RTR = 1 and RTR_EN 0: sent as a data frame with its data (REQ-FUNC-002, BUG-640)");
      f = mk_std(11'h2D3, 4'd4, 1'b1);
      g = f; g.rtr = 1'b0; g.data = cut(f.data, 4);
      n0.mem[SHADOW]     = {1'b0, g.xtd, g.rtr, g.id29};
      n0.mem[SHADOW + 1] = {8'd0, 1'b1, 1'b0, 1'b0, 1'b0, g.dlc, 16'hA004};
      n0.mem[SHADOW + 2] = g.data[31:0];
      n0.mem[SHADOW + 3] = 32'd0;
      send_frame(0, 0, f, 16'hA004);
      #20000;
      expect_rx(1, "N1 RTR element", g);
      expect_rx(2, "N2 RTR element", g);
      case_end();
    end

    case_begin("X5", "build limits: Tx request above TXBUF_MAX, Rx FIFO size");
    if (`TXBUF_MAX_N < 32) begin
      nfr = frames_on_bus();
      f = mk_std(11'h0F0, 4'd2, 1'b0);
      n_put_tx(0, `TXBUF_MAX_N, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'hA0FF);
      n_apb_write(0, R_TXB_REQ, 32'd1 << `TXBUF_MAX_N);
      #2000;
      n_apb_read(0, R_TXB_REQ, v);
      chk(v === 32'd0, $sformatf("cfd_txb_req %h after a request of buffer %0d (TXBUF_MAX %0d), expected 0", v, `TXBUF_MAX_N, `TXBUF_MAX_N));
      #400000;
      chk(frames_on_bus() == nfr, $sformatf("a request above TXBUF_MAX sent %0d frames", frames_on_bus() - nfr));
      n0.mem[TXB_BASE + `TXBUF_MAX_N * TX_WORDS] = 32'd0;        // not a Tx element any more (scoreboard)
    end
    if (RXF0_NUM <= 4) begin
      drain(1);
      drain(2);
      for (int k = 0; k <= RXF0_NUM; k++) begin
        h = mk_std(11'h300 + 11'(k), 4'd1, 1'b0);
        send_frame(0, 0, h, 16'hB000 + 16'(k));
      end
      #20000;
      n_apb_read(1, R_RXF0_STS, v);
      chk(v[18:12] == RXF0_NUM && v[19] === 1'b1 && v[20] === 1'b1,
          $sformatf("cfd_rxf0_sts %h after %0d frames into %0d elements: expected fill %0d, full, lost", v, RXF0_NUM + 1,
                    RXF0_NUM, RXF0_NUM));
      drain(1);
      drain(2);
    end
    case_end();

    case_begin("X6", "reference node: FD frame and remote frame of the build");
    drain(0); drain(1); drain(2);
    bfm.configure(2);
    #60000;
    if (!FD) begin
      bus.mon.allow(1, "an FD frame of the reference node is destroyed by FD_EN 0 receivers (REQ-FUNC-003)");
      bfm.max_tx_tries = 2;
      bfm.send(1'b1, 1'b0, {11'h155, 18'd0}, 1'b0, 4'd4, rand_data(), 1'b0, 1'b0, -1);
      bfm.wait_done(4000000, bok);
      #60000;
      bus.mon.allow(0, "");
      chk(!bok, "the FD frame of the reference node completed although no node is FD capable");
      for (int n = 0; n < 3; n++) begin
        n_rx0_pop(n, got, w0, w1, w2, d);
        chk(!got, $sformatf("N%0d stored a frame of an FD frame with FD_EN 0", n));
        n_apb_read(n, R_LEC, v);
        chk(v[2:0] === 3'd2, $sformatf("N%0d cfd_lec.lec %0d after an FD frame with FD_EN 0, expected 2 (form error)", n, v[2:0]));
      end
      bfm.max_tx_tries = 16;
    end
    nfr = frames_on_bus();
    bfm.send(1'b0, 1'b0, {11'h1C7, 18'd0}, 1'b1, 4'd3, '0, 1'b0, 1'b0, -1);
    bfm.wait_done(3000000, bok);
    #40000;
    chk(bok, "the remote frame of the reference node was not acknowledged");
    for (int n = 0; n < 3; n++) begin
      n_rx0_pop(n, got, w0, w1, w2, d);
      if (`RTR_EN_N == 0) chk(!got, $sformatf("N%0d stored a remote frame with RTR_EN 0", n));
      else begin
        chk(got && w0[29] === 1'b1 && w0[28:18] === 11'h1C7 && w1[19:16] === 4'd3,
            $sformatf("N%0d remote frame: got %b w0 %h w1 %h, expected RTR 1, id 1C7, DLC 3", n, got, w0, w1));
      end
    end
    case_end();

    case_begin("X8", "reset of node 2, reset values, communication after the new configuration");
    n2.rst_n_bus = 1'b0;
    n2.rst_n_can = 1'b0;
    #2000;
    n2.rst_n_bus = 1'b1;
    #200;
    n2.rst_n_can = 1'b1;
    #4000;
    n_apb_read(2, R_CTRL, v);
    chk(v[1:0] === 2'b01, $sformatf("N2 cfd_ctrl %h after reset, expected INIT 1, CCE 0", v));
    n_apb_read(2, R_NBT, v);
    chk(v === 32'd0, $sformatf("N2 cfd_nbt %h after reset, expected 0", v));
    n_apb_read(2, R_ECNT, v);
    chk(v[16:0] === 17'd0, $sformatf("N2 cfd_ecnt %h after reset, expected 0", v));
    n_apb_read(2, R_RXF0_STS, v);
    chk(v[20:0] === 21'd0, $sformatf("N2 cfd_rxf0_sts %h after reset, expected 0", v));
    n_apb_read(2, R_TXE_STS, v);
    chk(v[18:0] === 19'd0, $sformatf("N2 cfd_txe_sts %h after reset, expected 0", v));
    n_configure(2, OPTS, 2, 8'd0);
    #40000;
    drain(0); drain(1);
    f = mk_std(11'h0AB, 4'd5, 1'b0);
    send_frame(2, 0, f, 16'hA003);
    #20000;
    expect_rx(0, "N0 from N2 after reset", f);
    expect_rx(1, "N1 from N2 after reset", f);
    f = mk_ext(29'h1ABCDE5, 4'd7, 1'b0);
    send_frame(1, 0, f, 16'hA004);
    #20000;
    expect_rx(2, "N2 after reset", f);
    case_end();

    case_begin("X7", "DMA request outputs of the build");
    if (`DMA_EN_N == 0) chk(dma_rises == 0, $sformatf("%0d rising edges of a DMA request output with DMA_EN 0", dma_rises));
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end

  function automatic int dlc_of(input int nb);
    case (nb)
      8: return 8; 12: return 9; 16: return 10; 20: return 11; 24: return 12; 32: return 13; 48: return 14;
      default: return 15;
    endcase
  endfunction
endmodule

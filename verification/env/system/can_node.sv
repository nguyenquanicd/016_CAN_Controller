`timescale 1ns/1ps
// Build options of the timestamp variants: -DTS_W_N=16 selects the 16-bit counter, -DTS_EXT_N=1 builds the external vector
`ifndef TS_W_N
`define TS_W_N 32
`endif
`ifndef TS_EXT_N
`define TS_EXT_N 0
`endif
// -DTT_EN_N=1 builds the time-triggered scheduler (PARA_CANFD_TT_EN, level 1)
`ifndef TT_EN_N
`define TT_EN_N 0
`endif
// BUG-608: -DTT_L2_EN_N=1 adds the global time and drift compensation (level 2), -DTT_EXTSYNC_EN_N=1 the ecs/sgt commands
`ifndef TT_L2_EN_N
`define TT_L2_EN_N 0
`endif
`ifndef TT_EXTSYNC_EN_N
`define TT_EXTSYNC_EN_N 0
`endif
// -DSAF_LOCK_N=1 builds the configuration lock of the safety block (PARA_CANFD_SAF_LOCK_EN)
`ifndef SAF_LOCK_N
`define SAF_LOCK_N 0
`endif
// -DSAF_MASK_N=<mask> builds safety mechanisms: bit 0 RAM, 1 WDT, 2 REG, 3 LOCK, 4 CLK, 5 CNT, 6 FSM, 7 E2E, 8 TXC, 9 TRG,
// 10 DMA, 11 INJ, 12 DUP, 13 SAN (the order of the build mask of m_canfd_safe)
`ifndef SAF_MASK_N
`define SAF_MASK_N 0
`endif
// -DIRQ_INJ_N=0 removes the software interrupt injection path (PARA_CANFD_IRQ_INJ_EN, RV-009); default 1
`ifndef IRQ_INJ_N
`define IRQ_INJ_N 1
`endif
// -DDCLS_HELD_N=1 builds the lockstep with the wide frame bundles held, not delayed (PARA_CANFD_SAF_DUP_HELD_EN, DEC-170); default 0
`ifndef DCLS_HELD_N
`define DCLS_HELD_N 0
`endif
// impl-2026-12-21 B6-Y (BUG-606, BUG-607): build options of the reduced and extreme builds (CFG-MIN, parameter extremes of HDS
// section 8) and of the safety level preset. The defaults are the defaults of m_canfd_top, so a build without these defines
// is unchanged. -DSAF_LEVEL_N=<0..2> selects PARA_CANFD_SAF_LEVEL (OR-ed with SAF_MASK_N by the RTL, HDS 18.3.1).
`ifndef FD_EN_N
`define FD_EN_N 1
`endif
`ifndef NISO_EN_N
`define NISO_EN_N 1
`endif
`ifndef RTR_EN_N
`define RTR_EN_N 1
`endif
`ifndef TDC_EN_N
`define TDC_EN_N 1
`endif
`ifndef TXEVT_EN_N
`define TXEVT_EN_N 1
`endif
`ifndef TRTX_EN_N
`define TRTX_EN_N 1
`endif
`ifndef TS_EN_N
`define TS_EN_N 1
`endif
`ifndef TOUT_EN_N
`define TOUT_EN_N 1
`endif
`ifndef DMA_EN_N
`define DMA_EN_N 1
`endif
`ifndef PN_EN_N
`define PN_EN_N 1
`endif
`ifndef PN_NUM_N
`define PN_NUM_N 4
`endif
`ifndef RED_EN_N
`define RED_EN_N 1
`endif
`ifndef MRAM_AW_N
`define MRAM_AW_N 14
`endif
`ifndef RXFIFO_NUM_N
`define RXFIFO_NUM_N 2
`endif
`ifndef RXBUF_MAX_N
`define RXBUF_MAX_N 64
`endif
`ifndef TXBUF_MAX_N
`define TXBUF_MAX_N 32
`endif
`ifndef RXHOLD_DEPTH_N
`define RXHOLD_DEPTH_N 2
`endif
`ifndef RXF_MAX_N
`define RXF_MAX_N 64
`endif
`ifndef TXE_MAX_N
`define TXE_MAX_N 32
`endif
`ifndef DATA_MAX_N
`define DATA_MAX_N 64
`endif
`ifndef SAF_LEVEL_N
`define SAF_LEVEL_N 0
`endif
`ifndef SAF_AUTO_N
`define SAF_AUTO_N 0
`endif
`ifndef DMA_HS_N
`define DMA_HS_N 0
`endif
`ifndef TRIG_NUM_N
`define TRIG_NUM_N 16
`endif
`ifndef CELL_TYPE_N
`define CELL_TYPE_N 0
`endif
// One CAN node of the system testbench (section 15.5): the DUT m_canfd_top, its own clocks and reset, an APB driver
// with the software flows of section 11.2, and a message RAM model. A test calls the tasks of the node by hierarchical
// name. All times are in ns.
module can_node #(
  parameter int  NODE_ID      = 0,
  parameter int  TXH_PIPE_STAGES = 0,     // pipeline stages of the Tx arbitration (PARA_CANFD_TXH_PIPE_STAGES)
  parameter real CAN_HALF_NS  = 12.5,    // half period of CLK_CAN (40 MHz nominal)
  parameter int  CAN_RST_DLY  = 0,       // CLK_CAN reset release delay in ns after the bus reset
  parameter int  MAX_WAIT     = 3,       // random wait states of the message RAM: 0 to MAX_WAIT clocks
  parameter int  DMA_EN       = `DMA_EN_N,    // PARA_CANFD_DMA_EN of this node; a test may set it for one node by defparam
  parameter int  SAF_LEVEL    = `SAF_LEVEL_N  // PARA_CANFD_SAF_LEVEL of this node; a test may set it for one node by defparam
) (
  output logic o_can_tx,
  input  wire  i_can_rx,
  output logic o_irq_0,
  output logic o_irq_1,
  input  wire  i_clk_stop_req,
  output logic o_clk_stop_ack,
  input  wire  i_trcv_wake
);
  // ---- clocks and resets
  logic clk_bus = 0, clk_can = 0, rst_n_bus = 0, rst_n_can = 0;
  logic bus_clk_en = 1'b1;           // a test clears it to stop the BUS clock (the clock stops at a low level)
  always #5 if (bus_clk_en | clk_bus) clk_bus = ~clk_bus;
  // +CAN_HALF_N<node>=<ns> replaces the parameter at run time, so that tests with other clock offsets share one build
  real can_half = rt_half();
  function automatic real rt_half();
    real r;
    if (!$value$plusargs($sformatf("CAN_HALF_N%0d=%%f", NODE_ID), r)) r = CAN_HALF_NS;
    return r;
  endfunction
  always #(can_half) clk_can = ~clk_can;

  // ---- APB
  logic        psel = 0, penable = 0, pwrite = 0;
  logic [15:0] paddr = '0;
  logic [31:0] pwdata = '0;
  logic [31:0] prdata;
  logic        pready, pslverr;

  // ---- message RAM
  logic        mram_req, mram_we;
  logic [13:0] mram_addr;
  logic [31:0] mram_wdata;
  logic [3:0]  mram_be;
  logic        mram_ack = 0;
  logic [31:0] mram_rdata = '0;
  logic [31:0] mem [0:(1 << 14) - 1];
  int          ram_wait = 0;
  int          ram_extra = 0;        // extra wait clocks per message RAM access, set by a test (a slow RAM)
  logic        ram_busy = 0;
  int          ram_reads = 0, ram_writes = 0;

  logic        o_clkc_stop_ack, o_wake_req, o_trcv_en, o_can_tx_b, o_saf_err, o_tt_time_mark, o_tt_sync_mark;
  logic        o_dma_req_rx0, o_dma_req_rx1, o_dma_req_tx, o_dma_req_txe;

  logic [31:0] ts_ext = 32'd0;       // the external timestamp vector, driven by a test
  logic        tt_evt = 1'b0;        // the event pin i_tt_evt_trig of the time-triggered unit, driven by a test
  logic        saf_inj = 1'b0;       // the fault injection pin of the safety block, driven by a test
  logic        dma_ack_rx0 = 1'b0;   // the acknowledge of the DMA request of Rx FIFO 0, driven by a test
  logic        mram_err_cor = 1'b0, mram_err_unc = 1'b0;   // the error inputs of the message RAM, driven by a test
  logic        can_rx_b = 1'b1;     // the receive pin of the redundant bus pair B, recessive unless a test drives it

  m_canfd_top #(.PARA_CANFD_TXH_PIPE_STAGES(TXH_PIPE_STAGES), .PARA_CANFD_IRQ_INJ_EN(`IRQ_INJ_N), .PARA_CANFD_TT_EN(`TT_EN_N), .PARA_CANFD_TT_L2_EN(`TT_L2_EN_N), .PARA_CANFD_TT_EXTSYNC_EN(`TT_EXTSYNC_EN_N), .PARA_CANFD_TS_W(`TS_W_N), .PARA_CANFD_TS_EXT_EN(`TS_EXT_N),
                  .PARA_CANFD_SAF_LOCK_EN(`SAF_LOCK_N | ((`SAF_MASK_N >> 3) & 1)),
                  .PARA_CANFD_SAF_RAM_EN((`SAF_MASK_N >> 0) & 1), .PARA_CANFD_SAF_WDT_EN((`SAF_MASK_N >> 1) & 1),
                  .PARA_CANFD_SAF_REG_EN((`SAF_MASK_N >> 2) & 1), .PARA_CANFD_SAF_CLK_EN((`SAF_MASK_N >> 4) & 1),
                  .PARA_CANFD_SAF_CNT_EN((`SAF_MASK_N >> 5) & 1), .PARA_CANFD_SAF_FSM_EN((`SAF_MASK_N >> 6) & 1),
                  .PARA_CANFD_SAF_E2E_EN((`SAF_MASK_N >> 7) & 1), .PARA_CANFD_SAF_TXC_EN((`SAF_MASK_N >> 8) & 1),
                  .PARA_CANFD_SAF_TRG_EN((`SAF_MASK_N >> 9) & 1), .PARA_CANFD_SAF_DMA_EN((`SAF_MASK_N >> 10) & 1),
                  .PARA_CANFD_SAF_INJ_EN((`SAF_MASK_N >> 11) & 1), .PARA_CANFD_SAF_DUP_EN((`SAF_MASK_N >> 12) & 1), .PARA_CANFD_SAF_DUP_HELD_EN(`DCLS_HELD_N),
                  .PARA_CANFD_SAF_SAN_EN((`SAF_MASK_N >> 13) & 1),
                  // impl-2026-12-21 B6-Y: reduced/extreme builds and the safety level preset (defaults = m_canfd_top defaults)
                  .PARA_CANFD_FD_EN(`FD_EN_N), .PARA_CANFD_NISO_EN(`NISO_EN_N), .PARA_CANFD_RTR_EN(`RTR_EN_N),
                  .PARA_CANFD_TDC_EN(`TDC_EN_N), .PARA_CANFD_TXEVT_EN(`TXEVT_EN_N), .PARA_CANFD_TRTX_EN(`TRTX_EN_N),
                  .PARA_CANFD_TS_EN(`TS_EN_N), .PARA_CANFD_TOUT_EN(`TOUT_EN_N), .PARA_CANFD_DMA_EN(DMA_EN),
                  .PARA_CANFD_PN_EN(`PN_EN_N), .PARA_CANFD_PN_NUM(`PN_NUM_N), .PARA_CANFD_RED_EN(`RED_EN_N),
                  .PARA_CANFD_MRAM_AW(`MRAM_AW_N), .PARA_CANFD_RXFIFO_NUM(`RXFIFO_NUM_N), .PARA_CANFD_RXBUF_MAX(`RXBUF_MAX_N),
                  .PARA_CANFD_TXBUF_MAX(`TXBUF_MAX_N), .PARA_CANFD_RXHOLD_DEPTH(`RXHOLD_DEPTH_N), .PARA_CANFD_RXF_MAX(`RXF_MAX_N),
                  .PARA_CANFD_TXE_MAX(`TXE_MAX_N), .PARA_CANFD_DATA_MAX(`DATA_MAX_N), .PARA_CANFD_SAF_LEVEL(SAF_LEVEL),
                  .PARA_CANFD_SAF_AUTO_MASK(`SAF_AUTO_N), .PARA_CANFD_DMA_HS(`DMA_HS_N), .PARA_CANFD_TRIG_NUM(`TRIG_NUM_N),
                  .PARA_CANFD_CELL_TYPE(`CELL_TYPE_N)) dut (
    .i_clk_can(clk_can), .i_clk_bus(clk_bus), .i_rst_n_can(rst_n_can), .i_rst_n_bus(rst_n_bus),
    .i_apb_psel(psel), .i_apb_penable(penable), .i_apb_pwrite(pwrite), .i_apb_paddr(paddr),
    .i_apb_pwdata(pwdata), .i_apb_pstrb(4'hF), .i_apb_pprot(3'd0),
    .o_apb_prdata(prdata), .o_apb_pready(pready), .o_apb_pslverr(pslverr),
    .o_mram_req(mram_req), .o_mram_we(mram_we), .o_mram_addr(mram_addr), .o_mram_wdata(mram_wdata),
    .o_mram_be(mram_be), .i_mram_ack(mram_ack), .i_mram_rdata(mram_rdata),
    .i_mram_err_cor(mram_err_cor), .i_mram_err_unc(mram_err_unc),
    .o_dma_req_rx0(o_dma_req_rx0), .o_dma_req_rx1(o_dma_req_rx1), .o_dma_req_tx(o_dma_req_tx),
    .o_dma_req_txe(o_dma_req_txe), .i_dma_ack_rx0(dma_ack_rx0), .i_dma_ack_rx1(1'b0), .i_dma_ack_tx(1'b0),
    .i_dma_ack_txe(1'b0),
    .o_can_tx(o_can_tx), .i_can_rx(i_can_rx), .o_can_tx_b(o_can_tx_b), .i_can_rx_b(can_rx_b),
    .o_trcv_en(o_trcv_en), .i_trcv_wake(i_trcv_wake),
    .o_irq_0(o_irq_0), .o_irq_1(o_irq_1),
    .i_clk_stop_req(i_clk_stop_req), .o_clk_stop_ack(o_clk_stop_ack), .o_clkc_stop_ack(o_clkc_stop_ack),
    .o_wake_req(o_wake_req),
    .i_ts_ext(ts_ext), .i_tt_evt_trig(tt_evt), .i_tt_swatch_trig(1'b0),
    .o_tt_time_mark(o_tt_time_mark), .o_tt_sync_mark(o_tt_sync_mark),
    .o_saf_err(o_saf_err), .i_saf_inj(saf_inj));

  // ---- message RAM model: request, random wait states, one acknowledge clock
  always @(posedge clk_bus) begin
    mram_ack <= 1'b0;
    if (!mram_ack && mram_req) begin
      if (!ram_busy) begin
        ram_busy <= 1'b1;
        ram_wait <= ((MAX_WAIT == 0) ? 0 : ($urandom % (MAX_WAIT + 1))) + ram_extra;
      end else if (ram_wait > 0) begin
        ram_wait <= ram_wait - 1;
      end else begin
        ram_busy <= 1'b0;
        mram_ack <= 1'b1;
        if (mram_we) begin
          for (int b = 0; b < 4; b++) if (mram_be[b]) mem[mram_addr][8*b +: 8] <= mram_wdata[8*b +: 8];
          ram_writes <= ram_writes + 1;
        end else begin
          mram_rdata <= mem[mram_addr];
          ram_reads <= ram_reads + 1;
        end
      end
    end
  end

  initial for (int i = 0; i < (1 << 14); i++) mem[i] = 32'd0;

  // ---- reset sequence
  initial begin
    rst_n_bus = 0; rst_n_can = 0;
    #100;
    rst_n_bus = 1;
    #(CAN_RST_DLY);
    rst_n_can = 1;
  end

  // ---- APB driver
  // One process of the node drives the bus. apb_write and apb_read only hand over a request and wait for its end: a simulator that
  // copies a task into every call would otherwise repeat the whole bus sequence, for three nodes, at each access of a test.
  // Requests of parallel processes of a test are served one after the other.
  int          rq_n = 0, dn_n = 0;      // number of requests and of finished accesses
  logic        rq_we;
  logic [15:0] rq_addr;
  logic [31:0] rq_wdata, rq_rdata;
  initial forever begin
    while (rq_n == dn_n) @(rq_n);
    @(posedge clk_bus);
    #1 psel = 1; pwrite = rq_we; paddr = rq_addr; penable = 0;
    if (rq_we) pwdata = rq_wdata;
    @(posedge clk_bus);
    #1 penable = 1;
    @(posedge clk_bus);
    while (!pready) @(posedge clk_bus);
    rq_rdata = prdata;
    #1 psel = 0; penable = 0; pwrite = 0;
    dn_n++;
  end

  task automatic apb_write(input logic [15:0] addr, input logic [31:0] data);
    while (rq_n != dn_n) @(dn_n);
    rq_we = 1; rq_addr = addr; rq_wdata = data;
    rq_n++;
    while (rq_n != dn_n) @(dn_n);
  endtask

  task automatic apb_read(input logic [15:0] addr, output logic [31:0] data);
    while (rq_n != dn_n) @(dn_n);
    rq_we = 0; rq_addr = addr;
    rq_n++;
    while (rq_n != dn_n) @(dn_n);
    data = rq_rdata;
  endtask

  // ---- register addresses (byte) and fields
  localparam logic [15:0] A_VER = 16'h08, A_NBT2 = 16'h0C, A_CTRL = 16'h10, A_NBT = 16'h14, A_DBT = 16'h18,
                          A_TDC = 16'h1C, A_STS = 16'h20, A_ECNT = 16'h24, A_LEC = 16'h28, A_IRQ_RAW = 16'h30,
                          A_IRQ_EN = 16'h34, A_IRQ_LINE = 16'h40, A_IRQ_GEN = 16'h44, A_GFC = 16'h48,
                          A_SF_CFG = 16'h50, A_EF_CFG = 16'h54, A_RXF0_CFG = 16'h58, A_RXF1_CFG = 16'h5C,
                          A_RXB_CFG = 16'h60, A_ESZ = 16'h64, A_TXB_CFG = 16'h68, A_TXE_CFG = 16'h6C,
                          A_RXF0_STS = 16'h80, A_RXF0_ACK = 16'h84, A_TXB_REQ = 16'hA0, A_TXB_CANCEL = 16'hA4,
                          A_TXB_DONE = 16'hA8, A_TXB_CDONE = 16'hAC, A_TXB_FAIL = 16'hE8, A_TXE_STS = 16'hC4,
                          A_TXE_ACK = 16'hC8, A_TS_CFG = 16'hD0, A_BO_CFG = 16'h78, A_SRST = 16'h7C,
                          A_WAKE = 16'h2C;

  // RAM map in words (every element uses the 64-byte data size): Tx buffers 18 words, Rx FIFO elements 19 words
  // impl-2026-12-21 B6-Y: the element size follows DATA_MAX_N (ESZ code of cfd_esz), the numbers are cut to the build limits
  // and a Message RAM below 1024 words (MRAM_AW_N 8, 9) gets a compact map; the defaults give the original map unchanged.
  localparam int ESZ_CODE = (`DATA_MAX_N == 8) ? 0 : (`DATA_MAX_N == 12) ? 1 : (`DATA_MAX_N == 16) ? 2 : (`DATA_MAX_N == 20) ? 3 :
                            (`DATA_MAX_N == 24) ? 4 : (`DATA_MAX_N == 32) ? 5 : (`DATA_MAX_N == 48) ? 6 : 7;
  localparam bit COMPACT = (`MRAM_AW_N < 10);
  localparam int SF_BASE = 16'h000, RXF0_BASE = COMPACT ? 16'h010 : 16'h040, TXB_BASE = COMPACT ? 16'h080 : 16'h200,
                 TXE_BASE = COMPACT ? 16'h0C0 : 16'h300;
  localparam int TX_WORDS = 2 + `DATA_MAX_N / 4, RX_WORDS = 3 + `DATA_MAX_N / 4;
  localparam int TXB_NUM = (`TXBUF_MAX_N < 8) ? `TXBUF_MAX_N : 8, RXF0_NUM = (`RXF_MAX_N < 16) ? `RXF_MAX_N : 16,
                 TXE_NUM = (`TXE_MAX_N < 16) ? `TXE_MAX_N : 16;
  localparam int RXF0_WM = (RXF0_NUM < 8) ? RXF0_NUM : 8, TXE_WM = (TXE_NUM < 8) ? TXE_NUM : 8;

  // configuration kept by the node for later control writes
  logic [31:0] ctrl_opts = 32'd0;      // the option bits of cfd_ctrl without init and cce
  int          cnt_tx_req = 0;

  task automatic poll_sts(input int bit_idx, input logic val, input int max_polls);
    logic [31:0] r;
    int n;
    n = 0;
    r = 32'd0;
    apb_read(A_STS, r);
    while (r[bit_idx] !== val && n < max_polls) begin
      #500;
      apb_read(A_STS, r);
      n++;
    end
    if (r[bit_idx] !== val) $display("[N%0d] TIMEOUT polling cfd_sts bit %0d (want %b), cfd_sts = %h at %0t", NODE_ID, bit_idx, val, r, $time);
  endtask

  // Nominal timing of 500 kbit/s on a 40 MHz CAN clock: m = 1, 80 tq of 25 ns, sample point 87.5 %.
  // Data timing 2 Mbit/s (20 tq, sample point 80 %) or 5 Mbit/s (8 tq, sample point 75 %).
  // opts: bit 6 fdoe, 7 brse, 8 niso, 9 pxd, 10 dar, 11 tdc_ena, 2 mon, 3 rest, 4 lbk_int, 5 lbk_ext, 12 efbi
  // configure hands over to one process of the node, for the same reason as the bus access
  int          cf_n = 0, cf_dn = 0, cf_mbit;
  logic [31:0] cf_opts;
  logic [7:0]  cf_tdco;
  initial forever begin
    while (cf_n == cf_dn) @(cf_n);
    configure_seq(cf_opts, cf_mbit, cf_tdco);
    cf_dn++;
  end
  task automatic configure(input logic [31:0] opts, input int data_mbit, input logic [7:0] tdco);
    while (cf_n != cf_dn) @(cf_dn);
    cf_opts = opts; cf_mbit = data_mbit; cf_tdco = tdco;
    cf_n++;
    while (cf_n != cf_dn) @(cf_dn);
  endtask
  task automatic configure_seq(input logic [31:0] opts, input int data_mbit, input logic [7:0] tdco);
    logic [31:0] r;
    ctrl_opts = opts;
    apb_read(A_VER, r);
    poll_sts(2, 1'b1, 400);                                  // init_ack
    apb_write(A_CTRL, opts | 32'h3);                         // init = 1, cce = 1
    poll_sts(2, 1'b1, 400);                                  // FD-02: the window opens after init_ack (BUG-611)
    // nbt: nbrp [8:0] = 0, nprop [17:9] = 38, nphs1 [24:18] = 29, nphs2 [31:25] = 9
    apb_write(A_NBT, (32'd9 << 25) | (32'd29 << 18) | (32'd38 << 9) | 32'd0);
    // dsjw: code 3 (4 tq) at 2 Mbit/s; code 1 (2 tq) at 5 Mbit/s, where it must not exceed dphs2 (2 tq); nsjw = 9
    apb_write(A_NBT2, ((data_mbit == 5 ? 32'd1 : 32'd3) << 7) | 32'd9);
    if (data_mbit == 5)
      // dbrp 0, dprop (literal) 2, dphs1 enc 2 (3 tq), dphs2 enc 1 (2 tq): N = 1 + 2 + 3 + 2 = 8
      apb_write(A_DBT, (32'd1 << 20) | (32'd2 << 13) | (32'd2 << 5) | 32'd0);
    else
      // dbrp 0, dprop 7, dphs1 enc 7 (8 tq), dphs2 enc 3 (4 tq): N = 1 + 7 + 8 + 4 = 20
      apb_write(A_DBT, (32'd3 << 20) | (32'd7 << 13) | (32'd7 << 5) | 32'd0);
    apb_write(A_TDC, (32'd0 << 8) | {24'd0, tdco});          // tdcf 0, tdco
    apb_write(A_ESZ, (32'(ESZ_CODE) << 9) | (32'(ESZ_CODE) << 6) | (32'(ESZ_CODE) << 3) | 32'(ESZ_CODE));   // 64-byte elements (default)
    apb_write(A_SF_CFG, (32'd0 << 16) | SF_BASE);            // no standard filter
    apb_write(A_EF_CFG, 32'd0);
    apb_write(A_RXF0_CFG, (32'(RXF0_WM) << 23) | (RXF0_NUM << 16) | RXF0_BASE);    // watermark 8 (default)
    apb_write(A_RXF1_CFG, 32'd0);
    apb_write(A_RXB_CFG, 32'd0);
    apb_write(A_TXB_CFG, (32'd0 << 28) | (32'd0 << 22) | (TXB_NUM << 16) | TXB_BASE);   // 8 dedicated (default)
    apb_write(A_TXE_CFG, (32'(TXE_WM) << 22) | (TXE_NUM << 16) | TXE_BASE);
    apb_write(A_GFC, 32'd0);                                 // accept non-matching into FIFO 0
    apb_write(A_IRQ_LINE, 32'd0);
    apb_write(A_IRQ_EN, 32'd0);
    apb_write(A_CTRL, opts | 32'h1);                         // cce = 0, init = 1
    apb_write(A_WAKE, 32'h0);
    apb_write(A_CTRL, opts);                                 // init = 0
    poll_sts(2, 1'b0, 400);                                  // init_ack falls
  endtask

  // Write a Tx element. id29: the 29-bit identifier field (a base identifier is left-aligned in [28:18]).
  task automatic put_tx(input int buf_idx, input logic [28:0] id29, input logic xtd, input logic rtr,
                        input logic fdf, input logic brs, input logic [3:0] dlc, input logic [511:0] data,
                        input logic [15:0] marker);
    int base;
    base = TXB_BASE + buf_idx * TX_WORDS;
    mem[base]     = {1'b0, xtd, rtr, id29};
    mem[base + 1] = {5'd0, 3'd0, 1'b1, 1'b0, fdf, brs, dlc, marker};
    for (int w = 0; w < TX_WORDS - 2; w++) mem[base + 2 + w] = data[32*w +: 32];
  endtask

  task automatic tx_request(input logic [31:0] mask);
    apb_write(A_TXB_REQ, mask);
    cnt_tx_req += 1;
  endtask

  // Rx FIFO 0 access: fill level, one element (words and data), acknowledge
  task automatic rx0_fill(output int fill);
    logic [31:0] r;
    apb_read(A_RXF0_STS, r);
    fill = r[18:12];
  endtask

  task automatic rx0_pop(output logic got, output logic [31:0] w0, output logic [31:0] w1,
                         output logic [31:0] w2, output logic [511:0] data);
    logic [31:0] r;
    int gidx, base;
    apb_read(A_RXF0_STS, r);
    got = (r[18:12] != 0);
    gidx = r[5:0];
    w0 = 0; w1 = 0; w2 = 0; data = '0;
    if (got) begin
      base = RXF0_BASE + gidx * RX_WORDS;
      w0 = mem[base]; w1 = mem[base + 1]; w2 = mem[base + 2];
      for (int w = 0; w < RX_WORDS - 3; w++) data[32*w +: 32] = mem[base + 3 + w];
      apb_write(A_RXF0_ACK, (32'd1 << 8) | gidx);
    end
  endtask

  task automatic wait_tx_done(input int buf_idx, input int timeout_ns, output logic ok);
    logic [31:0] r;
    int t;
    t = 0;
    ok = 0;
    while (!ok && t < timeout_ns) begin
      apb_read(A_TXB_DONE, r);
      ok = r[buf_idx];
      if (!ok) begin #1000; t += 1000; end
    end
    if (ok) apb_write(A_TXB_DONE, 32'd1 << buf_idx);
  endtask

  task automatic read_ecnt(output int tec, output int rec);
    logic [31:0] r;
    apb_read(A_ECNT, r);
    tec = r[16:8];
    rec = r[7:0];
  endtask
  // Watch of the lockstep event (SM-15): counts the clocks in which the compare of the two cores reports a difference and prints the
  // count at the end of the run; 0 events is the pass state of every test that does not inject a fault into a core.
  int dcls_events = 0;
  always @(posedge dut.i_clk_can) if (dut.w_dcls_event_can === 1'b1) dcls_events++;
  final if (dcls_events != 0) $display("DCLS_WATCH node %0d: %0d clocks with a difference", NODE_ID, dcls_events);
  // HELD_WATCH (DEC-170): the wide frame bundles that the lockstep does not delay (PARA_CANFD_SAF_DUP_HELD_EN) must keep their value for the shift
  // of the shadow core (2 CAN clocks) after the main core took them: the Tx frame and the TT reference frame after the accept, the Rx frame after its valid.
  // The watch counts the takes and the clocks where the bundle at +1 or +2 clocks differs from the bundle at the take. Not written to a file; prints at the end.
  localparam int HW_FW = $bits(dut.w_tx_frame_can);
  // Payload word 0 of the TT record holds the running global time and is delayed in every build (BUG-660), so it is left out here.
  wire [HW_FW-1:0] hw_tt_held = dut.w_tt_ref_frame_can & ~(HW_FW'(32'hFFFF_FFFF) << 128);
  int hw_tx_n = 0, hw_tt_n = 0, hw_rx_n = 0, hw_viol = 0;
  logic [HW_FW-1:0] hw_tx_b1, hw_tx_b2, hw_tt_b1, hw_tt_b2, hw_rx_b1, hw_rx_b2;
  logic hw_tx_a1, hw_tx_a2, hw_tt_a1, hw_tt_a2, hw_rx_a1, hw_rx_a2;
  always @(posedge dut.i_clk_can) begin
    hw_tx_b1 <= dut.w_tx_frame_can; hw_tx_b2 <= hw_tx_b1;
    hw_tt_b1 <= hw_tt_held; hw_tt_b2 <= hw_tt_b1;
    hw_rx_b1 <= dut.w_rx_frame_can; hw_rx_b2 <= hw_rx_b1;
    hw_tx_a1 <= dut.w_tx_frame_valid_can & dut.w_tx_frame_ready_can; hw_tx_a2 <= hw_tx_a1;
    hw_tt_a1 <= dut.w_tt_ref_frame_valid_can & dut.w_tt_ref_frame_ready_can; hw_tt_a2 <= hw_tt_a1;
    hw_rx_a1 <= dut.w_rx_frame_valid_can; hw_rx_a2 <= hw_rx_a1;
    if (dut.w_tx_frame_valid_can & dut.w_tx_frame_ready_can) hw_tx_n++;
    if (dut.w_tt_ref_frame_valid_can & dut.w_tt_ref_frame_ready_can) hw_tt_n++;
    if (dut.w_rx_frame_valid_can) hw_rx_n++;
    if (hw_tx_a1 && dut.w_tx_frame_can !== hw_tx_b1) hw_viol++;
    if (hw_tx_a2 && dut.w_tx_frame_can !== hw_tx_b2) hw_viol++;
    if (hw_tt_a1 && hw_tt_held !== hw_tt_b1) hw_viol++;
    if (hw_tt_a2 && hw_tt_held !== hw_tt_b2) hw_viol++;
    if (hw_rx_a1 && dut.w_rx_frame_can !== hw_rx_b1) hw_viol++;
    if (hw_rx_a2 && dut.w_rx_frame_can !== hw_rx_b2) hw_viol++;
  end
  final if (hw_tx_n + hw_tt_n + hw_rx_n != 0) $display("HELD_WATCH node %0d: takes tx %0d tt %0d rx %0d, bundle changed inside the shift window %0d times", NODE_ID, hw_tx_n, hw_tt_n, hw_rx_n, hw_viol);

endmodule

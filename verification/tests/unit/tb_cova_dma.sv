`timescale 1ns/1ps
// Testcase  : tb_cova_dma (implementation review 2026-12-21, coverage closure COV-A)
// Purpose   : directed checks of m_canfd_dma against HDS 10.14.1..10.14.4 (REQ-IF-008, DEC-041..044) and SM-14/SM-16(b)
//             (REQ-SAFE-009/012) for both handshake types. The testbench models the four FIFO status views and a DMA
//             engine that serves a request by updating the status (its APB write) and then acknowledging.
//   single service, status-confirmed re-arm (an acknowledge without status change keeps the request low), burst at the
//   watermark, flush timeout (dma_to x 64 clocks, flush flag), watermark reached while the timer runs, dma_to = 0,
//   Tx free-space channel, Tx event channel, soft reset (request low, re-arm cleared), four-phase acknowledge (HS = 1),
//   request watchdog (SAF_DMA = 1, dma_lim x 256 clocks, one event, none with an acknowledge or dma_lim = 0),
//   handshake sanity (SAF_SAN = 1, acknowledge without request).
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py cova_dma_<name>
module tb_cova_dma;
  parameter integer HS = 0;
  parameter integer SAF_DMA = 0;
  parameter integer SAF_SAN = 0;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, cycles = 0;

  logic        srst = 0;
  logic [3:0]  en = 0, burst = 0, ack = 0;
  logic [6:0]  rx0_fill = 0, rx1_fill = 0, rx0_wm = 0, rx1_wm = 0;
  logic [5:0]  txe_fill = 0, txe_wm = 0, rx0_gidx = 0, rx1_gidx = 0, txe_gidx = 0, txf_free = 0;
  logic [4:0]  txf_pidx = 0;
  logic [15:0] dma_to = 0;
  logic [14:0] dma_lim = 0;
  logic [3:0]  req, flush, req_sts;
  logic        wdt_evt, san_evt;
  int          n_wdt = 0, n_san = 0;
  logic [3:0]  level;

  assign level = {(txe_fill != 0), (txf_free != 0), (rx1_fill != 0), (rx0_fill != 0)};
  always @(posedge clk) begin if (wdt_evt) n_wdt++; if (san_evt) n_san++; end

  m_canfd_dma #(.PARA_CANFD_DMA_HS(HS), .PARA_CANFD_SAF_DMA_BUILD(SAF_DMA), .PARA_CANFD_SAF_SAN_BUILD(SAF_SAN)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_soft_rst(srst), .i_en(en), .i_level(level), .i_burst(burst),
    .i_rx0_fill(rx0_fill), .i_rx1_fill(rx1_fill), .i_txe_fill(txe_fill), .i_rx0_watermark(rx0_wm),
    .i_rx1_watermark(rx1_wm), .i_txe_watermark(txe_wm), .i_flush_timeout(dma_to), .i_dma_lim(dma_lim),
    .i_rx0_gidx(rx0_gidx), .i_rx1_gidx(rx1_gidx), .i_txf_pidx(txf_pidx), .i_txe_gidx(txe_gidx), .i_txf_free(txf_free),
    .i_ack(ack), .o_req(req), .o_flush(flush), .o_req_sts(req_sts), .o_dma_wdt_event(wdt_evt),
    .o_dma_san_event(san_evt));

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL HS%0d %s t=%0t", HS, label, $time); end
    else $display("CHECK ok   HS%0d %s", HS, label);
  endtask
  task automatic tick; @(negedge clk); endtask
  task automatic ticks(input int n); repeat (n) tick(); endtask
  // wait for the request of channel c to rise, at most n clocks; returns the clocks waited
  task automatic wait_req(input int c, input int n, output int waited);
    waited = 0;
    while (!req[c] && waited < n) begin tick(); waited++; end
  endtask
  // engine acknowledge after its service: pulse (HS 0) or four-phase level (HS 1)
  task automatic do_ack(input int c);
    ack[c] = 1; tick();
    if (HS == 0) ack[c] = 0;
    else begin
      cycles = 0;
      while (req[c] && cycles < 10) begin tick(); cycles++; end
      chk(!req[c], $sformatf("ch%0d: request falls on the level acknowledge", c));
      ticks(3); chk(!req[c], $sformatf("ch%0d: request stays low while the acknowledge is high", c));
      ack[c] = 0;
    end
  endtask
  task automatic hard_reset;
    @(negedge clk); rst_n = 0; en = 0; burst = 0; ack = 0; rx0_fill = 0; rx1_fill = 0; txe_fill = 0; txf_free = 0;
    rx0_wm = 0; rx1_wm = 0; txe_wm = 0; rx0_gidx = 0; rx1_gidx = 0; txe_gidx = 0; txf_pidx = 0; dma_to = 0; dma_lim = 0;
    srst = 0; ticks(2); rst_n = 1; ticks(2); n_wdt = 0; n_san = 0;
  endtask

  int w;
  initial begin
    hard_reset();
    // ---- single service of Rx FIFO 0, status-confirmed re-arm
    en = 4'b0001; ticks(5);
    chk(req == 0, "no request with an empty FIFO");
    rx0_fill = 2; wait_req(0, 5, w);
    chk(req[0] && w <= 2, "single service: request with a message in Rx FIFO 0");
    ticks(4);
    do_ack(0); ticks(1);
    chk(!req[0], "request low after the acknowledge");
    ticks(30);
    chk(!req[0], "acknowledge without a status change: request held low although the FIFO holds messages (DEC-041)");
    rx0_gidx = 1; rx0_fill = 1; wait_req(0, 5, w);
    chk(req[0], "status changed (get index moved): request rises again for the remaining message");
    rx0_gidx = 2; rx0_fill = 0; do_ack(0); ticks(20);
    chk(!req[0], "FIFO empty after the service: no request");
    // ---- burst service at the watermark, no flush with dma_to = 0
    hard_reset(); en = 4'b0001; burst = 4'b0001; rx0_wm = 3; rx0_fill = 2; ticks(300);
    chk(!req[0] && !flush[0], "burst, fill below wm, dma_to 0: no request, no flush");
    rx0_fill = 3; wait_req(0, 5, w);
    chk(req[0] && !flush[0], "burst: request at the watermark, without flush flag");
    rx0_fill = 0; rx0_gidx = 3; do_ack(0); ticks(5);
    // ---- flush timeout: dma_to = 2 -> 128 clocks
    rx0_fill = 1; dma_to = 2; wait_req(0, 200, w);
    chk(req[0] && flush[0] && w >= 127 && w <= 131, $sformatf("flush: request with flush flag after dma_to x 64 clocks (%0d)", w));
    rx0_fill = 0; rx0_gidx = 4; do_ack(0); ticks(3);
    chk(!req[0] && !flush[0], "after the flush service: request and flush flag low");
    // watermark reached while the timer runs: normal burst request
    rx0_fill = 1; ticks(60); rx0_fill = 3; wait_req(0, 5, w);
    chk(req[0] && !flush[0], "watermark reached while the flush timer runs: burst request without flush");
    rx0_fill = 0; rx0_gidx = 7; do_ack(0); ticks(5);
    // ---- Rx FIFO 1 and Tx event channels with flush
    en = 4'b1010; burst = 4'b1010; rx1_wm = 4; txe_wm = 2; dma_to = 1;
    rx1_fill = 1; txe_fill = 1; wait_req(1, 80, w); ticks(2);
    chk(req[1] && flush[1] && req[3] && flush[3], "Rx FIFO 1 and Tx event: flush requests after 64 clocks");
    rx1_fill = 0; rx1_gidx = 1; txe_fill = 0; txe_gidx = 1; ack[1] = 1; ack[3] = 1; tick();
    if (HS == 1) begin while (req[1] || req[3]) tick(); ticks(2); end
    ack[1] = 0; ack[3] = 0; ticks(3);
    chk(!req[1] && !req[3] && !flush[1] && !flush[3], "Rx FIFO 1 and Tx event served");
    txe_fill = 2; wait_req(3, 5, w);
    chk(req[3] && !flush[3], "Tx event burst at its watermark");
    txe_fill = 0; txe_gidx = 3; do_ack(3);
    // ---- Tx free-space channel: re-arm on the put index or the free count
    hard_reset(); en = 4'b0100; txf_free = 2; wait_req(2, 5, w);
    chk(req[2], "Tx channel: request while a FIFO buffer is free");
    txf_pidx = 1; txf_free = 1; do_ack(2); wait_req(2, 5, w);
    chk(req[2], "Tx channel: put index moved, request again for the remaining free buffer");
    do_ack(2); ticks(20);
    chk(!req[2], "Tx channel: acknowledge without put-index or free change keeps the request low");
    txf_pidx = 2; txf_free = 0; ticks(10);
    chk(!req[2], "Tx channel: no free buffer, no request");
    // ---- soft reset: request low, re-arm state cleared
    hard_reset(); en = 4'b0001; rx0_fill = 1; wait_req(0, 5, w);
    @(negedge clk); srst = 1; tick(); srst = 0;
    chk(!req[0], "soft reset drops the request");
    wait_req(0, 5, w);
    chk(req[0], "after the soft reset the request is evaluated again from the level (no re-arm wait)");
    ack[0] = 1; tick(); ack[0] = 0;
    @(negedge clk); srst = 1; tick(); srst = 0; wait_req(0, 5, w);
    chk(req[0], "soft reset in the re-arm window clears the wait for a status change");
    // ---- SM-14 request watchdog
    if (SAF_DMA == 1) begin
      hard_reset(); en = 4'b0001; dma_lim = 1; rx0_fill = 1; ticks(600);
      chk(n_wdt == 1 && req[0], $sformatf("watchdog: one event after dma_lim x 256 clocks without acknowledge (%0d), request kept", n_wdt));
      @(negedge clk); srst = 1; tick(); srst = 0; ticks(200);
      chk(n_wdt == 1, "soft reset restarts the watchdog: no event before the limit");
      hard_reset(); en = 4'b0001; dma_lim = 0; rx0_fill = 1; ticks(900);
      chk(n_wdt == 0, "dma_lim 0: no watchdog event");
      hard_reset(); en = 4'b0001; dma_lim = 2; rx0_fill = 1;
      for (int k = 0; k < 6; k++) begin
        wait_req(0, 300, w); ticks(100); rx0_gidx = 6'(k + 1); do_ack(0);
      end
      chk(n_wdt == 0, "acknowledges within the limit: no watchdog event");
    end
    // ---- SM-16 (b) handshake sanity
    if (SAF_SAN == 1) begin
      hard_reset(); en = 4'b0001; ticks(3);
      if (HS == 0) begin
        ack[0] = 1; tick(); ack[0] = 0; ticks(3);
        chk(n_san == 1, "sanity: an acknowledge without a request gives one event");
      end
      rx0_fill = 1; wait_req(0, 5, w); ticks(3); rx0_gidx = 1; rx0_fill = 0; do_ack(0); ticks(5);
      chk(n_san == ((HS == 0) ? 1 : 0), "sanity: a correct handshake gives no event");
    end
    $display("%s: HS %0d SAF_DMA %0d SAF_SAN %0d, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", HS, SAF_DMA,
             SAF_SAN, checks, errors);
    $finish;
  end
  initial begin #3000000; $display("TB FAIL: global timeout"); $finish; end
endmodule

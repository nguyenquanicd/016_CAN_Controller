`timescale 1ns/1ps
// NOT IN THE REGRESSION (removed from verification/env/system_tests.txt on 2026-12-05): debug copy of tb_sys_dma.sv with
// shortened waits and debug displays; its checks are not valid (triage 2026-12-04, group D). Run tb_sys_dma instead.
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-30 of section 15.5 (DMA request of Rx FIFO 0 and the DMA request watchdog SM-14, REQ-IF-008, REQ-SAFE-009, TBD-060, TBD-073).
// Build with -DSAF_MASK_N=3072 (bit 10 DMA watchdog, bit 11 injection). N2 has the DMA request of Rx FIFO 0 enabled (single service: the request
// rises when the FIFO holds a message) and the watchdog limit dma_lim = 2 (2 x 256 BUS clocks = 5.12 us at 100 MHz). The acknowledge of N2 is
// driven by the test. Checks: (1) the request rises when a frame is stored; (2) with an acknowledge before the limit the request falls and no flag
// is set; (3) without an acknowledge the flag dma_wdt (bit 11 of cfd_saf_sts) is set after the limit and the request stays high;
// (4) the flag does not rise while dma_chk_en is 0.
module tb_sys_dmad;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318, R_MRAM_WDT = 16'h74, R_DMA_CFG = 16'hE0;
  logic [31:0] v;
  frame_t f;
  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-30", "DMA request and its watchdog");
    // dma_lim = 2, report-only reaction for dma_wdt; dma_chk_en stays 0 for the first case
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_MRAM_WDT, 32'd2 << 17);
    n_apb_write(2, R_SAF_RCT, 32'd0);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    n_apb_write(2, R_DMA_CFG, 32'h1);                       // rx0_dma
    #10000;
    chk(n2.o_dma_req_rx0 === 1'b0, "no request while the FIFO is empty");
    f = mk_std(11'h123, 4'd2, 1'b0);
    send_frame(0, 0, f, 16'h0001);
    #20000;
    rd(2, 16'h80, v); $display("  RXF0_STS %h fill %0d, cfd_dma_cfg ?", v, v[18:12]); rd(2, 16'hE0, v); $display("  dma_cfg %h", v); $display("  fill sig %0d lvl %b", n2.dut.w_cfd_rxf0_sts_fill, n2.dut.gen_dma.u_dma.i_level);
    chk(n2.o_dma_req_rx0 === 1'b1, "the request of Rx FIFO 0 rises when a frame is stored");
    // case (4): no enable, no flag, the request is kept
    #30000;
    rd(2, R_SAF_STS, v);
    chk(v[11] === 1'b0, $sformatf("dma_wdt %b while dma_chk_en is 0, expected 0", v[11]));
    chk(n2.o_dma_req_rx0 === 1'b1, "the request is kept without acknowledge");
    // case (2): acknowledge before the limit
    n2.dma_ack_rx0 = 1'b1;
    #200;
    n2.dma_ack_rx0 = 1'b0;
    #2000;
    chk(n2.o_dma_req_rx0 === 1'b0, "the request falls after the acknowledge");
    // enable the watchdog (dma_chk_en, bit 9), then pop the element and send two frames: request, no acknowledge
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_SAF_CTRL, 32'h200);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    f = mk_std(11'h124, 4'd2, 1'b0);
    send_frame(0, 0, f, 16'h0002);
    #3000;
    rd(2, R_SAF_STS, v);
    chk(v[11] === 1'b0, $sformatf("dma_wdt %b before the limit, expected 0", v[11]));
    #12000;
    rd(2, R_SAF_STS, v);
    chk(v[11] === 1'b1, $sformatf("dma_wdt %b after the limit without acknowledge, expected 1", v[11]));
    chk(n2.o_dma_req_rx0 === 1'b1, "the request is kept after the watchdog flag");
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #3000000; $display("TB FAIL watchdog"); $finish; end
endmodule

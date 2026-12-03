`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Testcase  : tb_sys_prot (SYS-C-20 of section 15.5, TEST-096); wrapper tb_sys_lock.sv builds -DSAF_LOCK_N=1.
// Purpose   : protected writes (REQ-SAFE-003) and the software reset of the message handling side during traffic
//             (REQ-RESET-003).
// Checks    : C1 protected registers keep their value with INIT = 0, and with INIT = 1 and CCE = 0; accepted in the
//                configuration window; the mixed word cfd_ctrl takes INIT but not fdoe; no PSLVERR
//             C2 registers writable at any time accept the write with INIT = 0
//             C3 reset of the receiver N1 inside a frame: the frame completes, 1 frame on the bus, error counters of N1
//                unchanged, N1 still acknowledges, configuration kept, timestamp counter keeps running, the next frame
//                is stored and no element of the frame before the reset remains
//             C4 reset of the transmitter N0 inside its own frame: one frame on the bus (no error, no repeat), counters
//                unchanged, N1 receives one copy, and N0 sends and N1 receives a new frame after the reset
//             C5 (lock build) the lock refuses writes and sets lk_viol, W1C clears it, a wrong key does not unlock,
//                the key unlocks in one write, the lock can be set again
// Not checked: a request that was pending at the reset (cleared or restarted): only a new request after the reset
//             is sent (the clearing of pending requests is in tb_sys_srst); whether the frame on the bus during the
//             receiver reset is stored is only printed; the parity mechanism of REQ-SAFE-003.
// Replay    : python verification/env/run_system.py tb_sys_prot (tb_sys_lock)
`ifndef PROT_NAME
`define PROT_NAME tb_sys_prot
`endif
module `PROT_NAME;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_NBT = 16'h14, R_DBT = 16'h18, R_GFC = 16'h48, R_TS_CFG = 16'hD0, R_TOUT_CFG = 16'hD8,
                          R_SRST = 16'h7C, R_TS_CNT = 16'hD4, R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C,
                          R_TXB_REQ = 16'hA0, R_RXF0_STS = 16'h80, R_RXF0_CFG = 16'h58, R_ESZ = 16'h64;
  localparam logic [31:0] M_FDOE = 32'h40, M_CCE = 32'h2, M_INIT = 32'h1;

  int tx1_falls = 0, pslverr_cnt = 0;
  always @(negedge tx1) tx1_falls++;
  always @(posedge n2.clk_bus) if (n2.psel && n2.penable && n2.pslverr) pslverr_cnt++;
  always @(posedge n1.clk_bus) if (n1.psel && n1.penable && n1.pslverr) pslverr_cnt++;

  frame_t f, g;
  logic ok, got;
  logic [31:0] v, v0, v1, w0, w1, w2;
  logic [511:0] d;
  int fr0, tec_a, tec_b, rec_a, rec_b, tmp, tick_a;
  real t_a;

  // a write to a register and the read back
  task automatic wr_rd(input int n, input logic [15:0] a, input logic [31:0] data, output logic [31:0] back);
    n_apb_write(n, a, data);
    #200;
    n_apb_read(n, a, back);
  endtask

  task automatic soft_reset(input int n);
    logic [31:0] r;
    n_apb_write(n, R_SRST, 32'h1);
    for (int k = 0; k < 400; k++) begin
      n_apb_read(n, R_SRST, r);
      if (!r[1] && !r[0]) break;
      #1000;
    end
    n_apb_read(n, R_SRST, r);
    chk(r[1:0] === 2'b00, $sformatf("the soft reset of N%0d did not finish (cfd_srst %h)", n, r));
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    // ---- write protection: a full protected register (NBT) and the mixed word cfd_ctrl on the idle node N2
    case_begin("SYS-C-20", "protected registers: INIT = 0 and CCE = 0");
    rd(2, R_NBT, v0);
    rd(2, R_DBT, v1);
    wr_rd(2, R_NBT, v0 ^ 32'h0000_0600, v);
    chk(v === v0, $sformatf("NBT %h after a write with INIT = 0, expected the old %h", v, v0));
    wr_rd(2, R_DBT, v1 ^ 32'h0000_0020, v);
    chk(v === v1, $sformatf("DBT %h after a write with INIT = 0, expected the old %h", v, v1));
    rd(2, R_GFC, v0);
    wr_rd(2, R_GFC, 32'h5, v);
    chk(v === v0, $sformatf("GFC %h after a write with INIT = 0, expected the old %h", v, v0));
    rd(2, R_TS_CFG, v0);
    wr_rd(2, R_TS_CFG, 32'h3C, v);
    chk(v === v0, $sformatf("cfd_ts_cfg %h after a write with INIT = 0, expected the old %h", v, v0));
    // the mixed word cfd_ctrl: the protected field fdoe keeps its value, the control field (sleep_req is not tried) accepts
    rd(2, R_CTRL, v0);
    wr_rd(2, R_CTRL, v0 | M_FDOE, v);
    chk(v[6] === v0[6], $sformatf("cfd_ctrl %h: fdoe changed with INIT = 0", v));
    wr_rd(2, R_CTRL, v0 | M_INIT, v);
    chk(v[0] === 1'b1, $sformatf("cfd_ctrl %h: INIT, a control field, was not accepted", v));
    // INIT = 1, CCE = 0: still protected
    rd(2, R_NBT, v0);
    wr_rd(2, R_NBT, v0 ^ 32'h0000_0600, v);
    chk(v === v0, $sformatf("NBT %h after a write with INIT = 1 and CCE = 0, expected the old %h", v, v0));
    wr_rd(2, R_CTRL, v0 | M_INIT | M_FDOE, v);
    chk(v[6] === v0[6], $sformatf("cfd_ctrl %h: fdoe changed with CCE = 0", v));
    // INIT = 1, CCE = 1: open
    n_apb_write(2, R_CTRL, OPTS | M_INIT | M_CCE);
    rd(2, R_NBT, v0);
    wr_rd(2, R_NBT, v0 ^ 32'h0000_0600, v);
    chk(v === (v0 ^ 32'h0000_0600), $sformatf("NBT %h after a write in the configuration window, expected %h", v, v0 ^ 32'h0000_0600));
    wr_rd(2, R_NBT, v0, v);
    chk(v === v0, "NBT could not be restored in the configuration window");
    wr_rd(2, R_CTRL, OPTS | M_INIT | M_CCE | M_FDOE, v);
    chk(v[6] === 1'b1, $sformatf("cfd_ctrl %h: fdoe not accepted in the configuration window", v));
    n_apb_write(2, R_CTRL, OPTS | M_INIT | M_CCE);
    set_ctrl(2, OPTS | M_INIT);
    set_ctrl(2, OPTS);
    #60000;
    chk(pslverr_cnt == 0, $sformatf("%0d accesses answered with PSLVERR, expected none (REQ-SAFE-003)", pslverr_cnt));
    // a running node is not disturbed by the refused writes: N0 sends, N2 receives
    f = pat(11'h300, 4'd3);
    send_frame(0, 0, f, 16'hB000);
    #30000;
    expect_rx(2, "after the refused writes N2", f);
    expect_rx(1, "after the refused writes N1", f);
    case_end();

    // ---- registers that the descriptions give as writable at any time are not protected (DEC-142)
    case_begin("SYS-C-20", "registers writable at any time");
    wr_rd(2, 16'hF4, 32'h30, v);                              // cfd_dom_cfg.dom_lim
    chk(v === 32'h30, $sformatf("cfd_dom_cfg %h: not writable with INIT = 0", v));
    wr_rd(2, 16'hCC, 32'h3, v);                               // cfd_txr_cfg.retry_max
    chk(v === 32'h3, $sformatf("cfd_txr_cfg %h: not writable with INIT = 0", v));
    wr_rd(2, 16'hEC, 32'h0, v);                               // cfd_txp_cfg: exp_en 0
    chk(v === 32'h0, $sformatf("cfd_txp_cfg %h: not writable with INIT = 0", v));
    wr_rd(2, 16'hEC, 32'h2, v);
    chk(v === 32'h2, "cfd_txp_cfg could not be restored");
    wr_rd(2, 16'h22C, 32'h0001_0005, v);                      // cfd_tt_tmark
    chk(v === 32'h0001_0005, $sformatf("cfd_tt_tmark %h: not writable with INIT = 0", v));
    wr_rd(2, 16'hD8, 32'h1234 << 3, v);                       // cfd_tout_cfg: period, counter off
    chk(v === (32'h1234 << 3), $sformatf("cfd_tout_cfg %h: not writable with INIT = 0", v));
    wr_rd(2, 16'hE0, 32'h0012_3400, v);                       // cfd_dma_cfg: dma_to only, no DMA enable (no request starts)
    chk(v === 32'h0012_3400, $sformatf("cfd_dma_cfg %h: not writable with INIT = 0", v));
    n_apb_write(2, 16'hE0, 32'h0);
    // the bus-off recovery of 11.2 sets bo_cnt while INIT is set by the hardware and CCE is 0
    set_ctrl(2, OPTS | M_INIT);
    wr_rd(2, 16'h78, 32'h90, v);                              // cfd_bo_cfg.bo_cnt
    chk(v === 32'h90, $sformatf("cfd_bo_cfg %h: not writable with INIT = 1 and CCE = 0", v));
    n_apb_write(2, 16'h78, 32'h81);
    set_ctrl(2, OPTS);
    n_apb_write(2, 16'hD8, 32'h0000_FFF8);                     // back to the reset values
    n_apb_write(2, 16'hF4, 32'h20);
    n_apb_write(2, 16'hCC, 32'h0);
    #60000;
    case_end();

    // ---- software reset of the receiving side during a frame
    case_begin("SYS-C-20", "software reset of the receiver during traffic");
    f = pat(11'h310, 4'd8);
    send_frame(0, 0, f, 16'hB100);                      // a stored frame that the reset must remove
    #30000;
    rd(1, R_RXF0_STS, v);
    chk(v[18:12] != 7'd0, "N1 holds no frame before the reset");
    rd(1, R_NBT, v0); rd(1, R_RXF0_CFG, v1); rd(1, R_ESZ, w0);
    n_ecnt(1, tec_a, rec_a);
    rd(1, R_TS_CNT, w1);
    fr0 = frames_on_bus();
    g = pat(11'h311, 4'd8);
    n_put_tx(0, 0, g.id29, g.xtd, g.rtr, g.fdf, g.brs, g.dlc, g.data, 16'hB101);
    n_tx_request(0, 32'd1);
    #40000;                                              // N0 is in the middle of the frame
    tick_a = tx1_falls;
    soft_reset(1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #40000;
    chk(ok, "N0 did not complete its frame when the receiver was reset in the middle");
    chk(frames_on_bus() - fr0 == 1, $sformatf("%0d frames on the bus, expected 1 (a reset of N1 must not give a bus error)", frames_on_bus() - fr0));
    n_ecnt(1, tec_b, rec_b);
    chk(tec_a == tec_b && rec_a == rec_b, $sformatf("error counters of N1 changed by the reset: TEC %0d -> %0d, REC %0d -> %0d", tec_a, tec_b, rec_a, rec_b));
    chk(tx1_falls > tick_a, "N1 did not acknowledge the frame during whose transfer it was reset");
    rd(1, R_NBT, w2);
    chk(w2 === v0, $sformatf("NBT %h after the reset, expected the kept %h", w2, v0));
    rd(1, R_RXF0_CFG, w2);
    chk(w2 === v1, $sformatf("cfd_rxf0_cfg %h after the reset, expected the kept %h", w2, v1));
    rd(1, R_ESZ, w2);
    chk(w2 === w0, $sformatf("cfd_esz %h after the reset, expected the kept %h", w2, w0));
    // the free-running timestamp counter is in the CAN domain and is not reset (10.10); only the capture registers are
    rd(1, R_TS_CNT, w2);
    chk(w2 > w1, $sformatf("timestamp counter %0d after the reset, expected it to keep running above %0d", w2, w1));
    // the old frame is gone; the next one is received normally
    n_rx0_pop(1, got, w0, w1, w2, d);
    $display("  N1 stored the frame that was on the bus during the reset: %b", got);
    if (got) check_rx("frame during the reset N1", g, w0, w1, w2, d);
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    f = pat(11'h312, 4'd4);
    send_frame(0, 0, f, 16'hB102);
    #30000;
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(got, "N1 stored nothing after the reset");
    if (got) check_rx("after the reset N1", f, w0, w1, w2, d);
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(!got, "N1 holds an element of the frame before the reset");
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
    case_end();

    // ---- software reset of the transmitting side during its own frame
    case_begin("SYS-C-20", "software reset of the transmitter during traffic");
    f = pat(11'h320, 4'd8);
    n_ecnt(0, tec_a, rec_a);
    fr0 = frames_on_bus();
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'hB200);
    n_tx_request(0, 32'd1);
    #40000;                                              // the frame of N0 is on the bus
    soft_reset(0);
    #400000;
    n_ecnt(0, tec_b, rec_b);
    chk(frames_on_bus() - fr0 == 1, $sformatf("%0d frames on the bus, expected the one that was running (no error frame, no repeat)", frames_on_bus() - fr0));
    chk(tec_a == tec_b && rec_a == rec_b, $sformatf("error counters of N0 changed by the reset: TEC %0d -> %0d, REC %0d -> %0d", tec_a, tec_b, rec_a, rec_b));
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(got, "N1 did not receive the frame that N0 was sending during its reset");
    if (got) check_rx("frame of the resetting transmitter N1", f, w0, w1, w2, d);
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(!got, "N1 received a second copy of the frame");
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
    // N0 works again
    n_apb_write(0, R_TXB_DONE, 32'd1);
    f = pat(11'h322, 4'd3);
    send_frame(0, 0, f, 16'hB202);
    #30000;
    expect_rx(1, "after the reset of the transmitter N1", f);
    expect_rx(2, "after the reset of the transmitter N2", f);
    case_end();

    // ---- configuration lock (only where built)
    if (`SAF_LOCK_N == 1) begin
      case_begin("SYS-C-20", "configuration lock with the key");
      set_ctrl(2, OPTS | M_INIT | M_CCE);
      rd(2, R_NBT, v0);
      n_apb_write(2, R_SAF_CTRL, 32'h1);                         // lock_en
      rd(2, R_SAF_CTRL, v);
      chk(v[0] === 1'b1, $sformatf("cfd_saf_ctrl %h: lock_en not set", v));
      wr_rd(2, R_NBT, v0 ^ 32'h0000_0600, v);
      chk(v === v0, $sformatf("NBT %h written in the window with the lock on, expected the old %h", v, v0));
      rd(2, R_SAF_STS, v);
      chk(v[8] === 1'b1, $sformatf("cfd_saf_sts %h: lk_viol not set by the refused write", v));
      n_apb_write(2, R_SAF_STS, 32'h100);
      rd(2, R_SAF_STS, v);
      chk(v[8] === 1'b0, "lk_viol not cleared by W1C");
      n_apb_write(2, R_SAF_CTRL, 32'h1234_0000);                  // a wrong key
      rd(2, R_SAF_CTRL, v);
      chk(v[0] === 1'b1, $sformatf("cfd_saf_ctrl %h: a wrong key unlocked the configuration", v));
      wr_rd(2, R_NBT, v0 ^ 32'h0000_0600, v);
      chk(v === v0, "NBT written after a wrong key");
      n_apb_write(2, R_SAF_STS, 32'h100);
      n_apb_write(2, R_SAF_CTRL, 32'hA5C3_0000);                  // the key with lock_en 0
      rd(2, R_SAF_CTRL, v);
      chk(v[0] === 1'b0, $sformatf("cfd_saf_ctrl %h: the key did not unlock in one write", v));
      wr_rd(2, R_NBT, v0 ^ 32'h0000_0600, v);
      chk(v === (v0 ^ 32'h0000_0600), "NBT not writable after the unlock");
      wr_rd(2, R_NBT, v0, v);
      chk(v === v0, "NBT not restored after the unlock");
      // the lock set again is effective (the key of the unlock is not kept) and opens again with the key
      n_apb_write(2, R_SAF_CTRL, 32'h1);
      rd(2, R_SAF_CTRL, v);
      chk(v[0] === 1'b1 && v[31:16] === 16'd0, $sformatf("cfd_saf_ctrl %h: the lock was not set again with the key cleared", v));
      wr_rd(2, R_NBT, v0 ^ 32'h0000_0600, v);
      chk(v === v0, "NBT written although the lock was set again");
      n_apb_write(2, R_SAF_STS, 32'h100);
      n_apb_write(2, R_SAF_CTRL, 32'hA5C3_0000);
      rd(2, R_SAF_CTRL, v);
      chk(v[0] === 1'b0, "the key did not open the lock the second time");
      set_ctrl(2, OPTS | M_INIT);
      set_ctrl(2, OPTS);
      #60000;
      case_end();
    end else begin
      $display("  the configuration lock is not built in this variant (-DSAF_LOCK_N=1 builds it)");
    end

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #80000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// Equal CAN clocks: the contenders start in the same SOF after the intermission (as tb_sys_arb), and the
// injection times are counted from the SOF of the frame (as tb_sys_err).
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// ---------------------------------------------------------------------------------------------------------------
// Test      : TEST-045 (part), retransmission limit against lost arbitration and errors (DEC-181)
// Purpose   : a lost arbitration is re-arbitration and does not change the retry counter of the buffer
//             (ISO 11898-1:2024 5.14, 6.5.3; REQ-MSG-018); a CAN protocol error counts; dar = 1 stops the frame
//             after a lost arbitration and reports it in cfd_txb_cdone only (HDS 10.12.6, design choice DEC-181).
// Priority  : high (retry limit is a safety function, FEAT-009)
// Config    : default build; three DUT nodes N0, N1, N2 at 1 Mbit/s, 2 Mbit/s data; N0 transmits.
// Flow      : TXR-A  N0 buffer 0 (id 0x124, RTL = 2: one retransmission) loses arbitration three times in a row
//                    against N1 buffers 0x120, 0x121, 0x122 after a blocker of N2.
//             TXR-B  N0 buffer 1 (id 0x300, RTL = 3: two retransmissions), one bit error in the data field.
//             TXR-C  N0 buffer 2 (id 0x301, RTL = 2: one retransmission), two bit errors: limit exceeded.
//             TXR-D  N0 with dar = 1, buffer 3 (id 0x124, RTL = 0) loses arbitration once against N1 0x120.
// Checks    : bus order and frame count; TEC/REC; txb_done, txb_cdone, txb_fail of the buffer; the largest value
//             of the retry counter u_txh.reg_retry_count[b] seen during the case; the number of arbitration-loss
//             results that N0's Tx handler accepted (white box, n0.dut.u_txh).
// Defects   : arbitration loss counted as a failed attempt (A cancels the buffer); counter not counting errors
//             (B, C); dar ignored on arbitration loss (D sends the frame) or reported as failed (D sets txb_fail).
// Replay    : python verification/env/run_system_suite.py tb_sys_txr
// ---------------------------------------------------------------------------------------------------------------
module tb_sys_txr;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TXB_CDONE = 16'hAC;

  // ---- white-box monitors of N0's Tx handler
  logic watch = 0;
  int   mon_buf = 0;
  int   max_cnt = 0;
  int   arb_lost = 0;      // arbitration-loss results accepted by the Tx handler (BUS domain)
  int   bsp_loss = 0;      // arbitration losses of the frame engine (CAN domain); with dar BSP reports them as cancel
  always @(posedge n0.dut.u_txh.i_clk_bus) if (watch) begin
    if (int'(n0.dut.u_txh.reg_retry_count[mon_buf]) > max_cnt) max_cnt = int'(n0.dut.u_txh.reg_retry_count[mon_buf]);
    if (n0.dut.u_txh.i_tx_result_valid && n0.dut.u_txh.i_tx_result_arb_lost && n0.dut.u_txh.o_tx_result_ready_bus)
      arb_lost++;
  end
  always @(posedge n0.dut.u_bsp.i_clk_can) if (watch && n0.dut.u_bsp.w_arb_loss) bsp_loss++;

  task automatic mon_start(input int b);
    mon_buf = b; max_cnt = 0; arb_lost = 0; bsp_loss = 0; watch = 1;
  endtask

  // N0 element with the retransmission-limit code RTL in bits 26:24 of header word 1
  task automatic put_rtl(input int b, input frame_t f, input logic [2:0] rtl, input logic [15:0] marker);
    n_put_tx(0, b, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, marker);
    n0.mem[n0.TXB_BASE + b * n0.TX_WORDS + 1][26:24] = rtl;
  endtask

  // txb_done is read by n_wait_tx_done, which clears the bit after it has seen it; here it must be 0
  task automatic flags(input int b, output logic done, output logic cdone, output logic fail);
    logic [31:0] r;
    rd(0, R_TXB_DONE, r);  done  = r[b];
    rd(0, R_TXB_CDONE, r); cdone = r[b];
    rd(0, R_TXB_FAIL, r);  fail  = r[b];
  endtask

  task automatic no_errors(input int n, input string who);
    int tec, rec;
    n_ecnt(n, tec, rec);
    chk(tec == 0 && rec == 0, $sformatf("%s: TEC=%0d REC=%0d, expected 0/0", who, tec, rec));
  endtask

  frame_t blk, fa, fb[3], fe, fe2, fd;
  int fr0, k, tec0, tec1, tmp;
  logic d, c, f, ok;

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    // ---- TXR-A: three lost arbitrations with RTL = 2 (one retransmission allowed)
    case_begin("TXR-A", "lost arbitration does not count against the retransmission limit");
    blk = mk_std(11'h7F0, 4'd8, 1'b0);
    fa  = mk_std(11'h124, 4'd4, 1'b0);
    for (k = 0; k < 3; k++) fb[k] = mk_std(11'h120 + 11'(k), 4'd2, 1'b0);
    n_put_tx(2, 0, blk.id29, blk.xtd, blk.rtr, blk.fdf, blk.brs, blk.dlc, blk.data, 16'hA000);
    for (k = 0; k < 3; k++)
      n_put_tx(1, k, fb[k].id29, fb[k].xtd, fb[k].rtr, fb[k].fdf, fb[k].brs, fb[k].dlc, fb[k].data, 16'hA010 + 16'(k));
    put_rtl(0, fa, 3'd2, 16'hA001);
    fr0 = frames_on_bus();
    n_tx_request(2, 32'd1);
    #40000;                                  // the blocker is on the bus
    mon_start(0);
    fork
      n_tx_request(0, 32'd1);
      n_tx_request(1, 32'd7);
    join
    n_wait_tx_done(0, 0, 3000000, ok);
    #30000;
    watch = 0;
    flags(0, d, c, f);
    $display("  TXR-A: frames %0d, arbitration losses %0d, max retry counter %0d, done %b cdone %b fail %b",
             frames_on_bus() - fr0, arb_lost, max_cnt, ok, c, f);
    chk(arb_lost >= 3 && bsp_loss == arb_lost,
        $sformatf("N0 lost arbitration %0d times (frame engine %0d), expected at least 3 (setup of the case)", arb_lost, bsp_loss));
    chk(max_cnt == 0, $sformatf("retry counter of buffer 0 reached %0d, expected 0 (lost arbitration must not count)", max_cnt));
    chk(ok === 1'b1 && c === 1'b0 && f === 1'b0, $sformatf("buffer 0 done %b cdone %b fail %b, expected 1 0 0", ok, c, f));
    chk(frames_on_bus() - fr0 == 5, $sformatf("frames on bus %0d, expected 5", frames_on_bus() - fr0));
    expect_rx(2, "N2: N1 frame 0x120", fb[0]);
    expect_rx(2, "N2: N1 frame 0x121", fb[1]);
    expect_rx(2, "N2: N1 frame 0x122", fb[2]);
    expect_rx(2, "N2: N0 frame 0x124 last", fa);
    expect_rx(1, "N1: blocker", blk);
    expect_rx(1, "N1: N0 frame", fa);
    expect_rx(0, "N0: blocker", blk);
    for (k = 0; k < 3; k++) expect_rx(0, $sformatf("N0: N1 frame %0d", k), fb[k]);
    for (k = 0; k < 3; k++) begin
      expect_rx_empty(k, $sformatf("N%0d after TXR-A", k));
      no_errors(k, $sformatf("N%0d after TXR-A", k));
    end
    n_apb_write(0, R_TXB_DONE, 32'h1);
    case_end();

    // ---- TXR-B: one bit error with RTL = 3 (two retransmissions): the counter counts the error
    case_begin("TXR-B", "a protocol error counts; the frame is repeated within the limit");
    fe = pat(11'h300, 4'd2);
    put_rtl(1, fe, 3'd3, 16'hB001);
    fr0 = frames_on_bus();
    n_ecnt(0, tec0, tmp);
    mon_start(1);
    inj_done = 0; inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = 1;
    n_tx_request(0, 32'h2);
    n_wait_tx_done(0, 1, 3000000, ok);
    #30000;
    inj_kind = 0; watch = 0;
    n_ecnt(0, tec1, tmp);
    flags(1, d, c, f);
    $display("  TXR-B: frames %0d, injections %0d, max retry counter %0d, TEC %0d -> %0d, done %b cdone %b fail %b",
             frames_on_bus() - fr0, inj_done, max_cnt, tec0, tec1, ok, c, f);
    chk(inj_done == 1, $sformatf("%0d injections, expected 1", inj_done));
    chk(max_cnt == 1, $sformatf("retry counter of buffer 1 reached %0d, expected 1", max_cnt));
    chk(int'(n0.dut.u_txh.reg_retry_count[1]) == 0, "retry counter of buffer 1 not reset after the success");
    chk(ok === 1'b1 && c === 1'b0 && f === 1'b0, $sformatf("buffer 1 done %b cdone %b fail %b, expected 1 0 0", ok, c, f));
    chk(frames_on_bus() - fr0 == 2, $sformatf("frames on bus %0d, expected the damaged one and the repeat", frames_on_bus() - fr0));
    chk(tec1 - tec0 == 7, $sformatf("TEC changed by %0d, expected 8 - 1 = 7", tec1 - tec0));
    expect_rx(1, "N1: repeated frame", fe);
    expect_rx(2, "N2: repeated frame", fe);
    expect_rx_empty(1, "N1 after TXR-B");
    expect_rx_empty(2, "N2 after TXR-B");
    n_apb_write(0, R_TXB_DONE, 32'h2);
    case_end();

    // ---- TXR-C: two bit errors with RTL = 2 (one retransmission): the limit is exceeded
    case_begin("TXR-C", "the second failed attempt exceeds RTL = 2: cancelled and failed");
    fe2 = pat(11'h301, 4'd2);
    put_rtl(2, fe2, 3'd2, 16'hC001);
    fr0 = frames_on_bus();
    mon_start(2);
    inj_done = 0; inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = 2;
    n_tx_request(0, 32'h4);
    #600000;
    inj_kind = 0; watch = 0;
    flags(2, d, c, f);
    $display("  TXR-C: frames %0d, injections %0d, max retry counter %0d, done %b cdone %b fail %b",
             frames_on_bus() - fr0, inj_done, max_cnt, d, c, f);
    chk(inj_done == 2, $sformatf("%0d injections, expected 2", inj_done));
    chk(max_cnt == 1, $sformatf("retry counter of buffer 2 reached %0d, expected 1", max_cnt));
    chk(d === 1'b0 && c === 1'b1 && f === 1'b1, $sformatf("buffer 2 done %b cdone %b fail %b, expected 0 1 1", d, c, f));
    chk(frames_on_bus() - fr0 == 2, $sformatf("frames on bus %0d, expected the two damaged ones", frames_on_bus() - fr0));
    expect_rx_empty(1, "N1 after TXR-C");
    expect_rx_empty(2, "N2 after TXR-C");
    n_apb_write(0, R_TXB_CDONE, 32'h4);
    n_apb_write(0, R_TXB_FAIL, 32'h4);
    case_end();

    // ---- TXR-D: dar = 1 and one lost arbitration: cancelled, cdone only (design choice DEC-181)
    case_begin("TXR-D", "dar = 1: a lost arbitration stops the frame, cdone without fail");
    reopen(0, OPTS, OPTS | 32'h400);         // dar
    fd = mk_std(11'h124, 4'd4, 1'b0);
    put_rtl(3, fd, 3'd0, 16'hD001);
    n_put_tx(2, 0, blk.id29, blk.xtd, blk.rtr, blk.fdf, blk.brs, blk.dlc, blk.data, 16'hD000);
    n_put_tx(1, 0, fb[0].id29, fb[0].xtd, fb[0].rtr, fb[0].fdf, fb[0].brs, fb[0].dlc, fb[0].data, 16'hD010);
    n_ecnt(0, tec0, tmp);
    fr0 = frames_on_bus();
    n_tx_request(2, 32'd1);
    #40000;
    mon_start(3);
    fork
      n_tx_request(0, 32'h8);
      n_tx_request(1, 32'd1);
    join
    #600000;
    watch = 0;
    n_ecnt(0, tec1, tmp);
    flags(3, d, c, f);
    $display("  TXR-D: frames %0d, arbitration losses frame engine %0d / Tx handler %0d, max retry counter %0d, done %b cdone %b fail %b",
             frames_on_bus() - fr0, bsp_loss, arb_lost, max_cnt, d, c, f);
    chk(bsp_loss == 1, $sformatf("N0 frame engine lost arbitration %0d times, expected 1", bsp_loss));
    chk(arb_lost == 0, $sformatf("%0d arbitration-loss results reached the Tx handler; with dar the frame engine reports a cancellation", arb_lost));
    chk(d === 1'b0 && c === 1'b1 && f === 1'b0, $sformatf("buffer 3 done %b cdone %b fail %b, expected 0 1 0", d, c, f));
    chk(max_cnt == 0, $sformatf("retry counter of buffer 3 reached %0d, expected 0", max_cnt));
    chk(frames_on_bus() - fr0 == 2, $sformatf("frames on bus %0d, expected the blocker and 0x120 only", frames_on_bus() - fr0));
    chk(tec1 == tec0, $sformatf("TEC of N0 %0d -> %0d, a lost arbitration is no error", tec0, tec1));
    expect_rx(2, "N2: N1 frame 0x120", fb[0]);
    expect_rx(1, "N1: blocker", blk);
    expect_rx(0, "N0: blocker", blk);
    expect_rx(0, "N0: N1 frame", fb[0]);
    for (k = 0; k < 3; k++) expect_rx_empty(k, $sformatf("N%0d after TXR-D", k));
    n_apb_write(0, R_TXB_CDONE, 32'h8);
    reopen(0, OPTS | 32'h400, OPTS);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #30000000; $display("TB FAIL watchdog"); $finish; end
endmodule

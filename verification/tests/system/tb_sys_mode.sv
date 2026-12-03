`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Testcase  : tb_sys_mode (SYS-C-18 of section 15.5, TEST-087): bus monitoring on N2, restricted operation on N1,
//             internal and external loopback on N0. Oracle: REF-007 6.6.19, 6.6.20; HDS 10.1, SVA-015; REQ-FUNC-019.
// Checks    : C1 monitoring: with only the monitor present N0 gets an ACK error (lec 3) and retransmits; o_can_tx of
//                N2 never falls (not for an ACK, not for an error flag); a good frame and a repeated frame after an
//                injected error are received by N2 and N1
//             C2 restricted: N1 acknowledges (N0 completes, o_can_tx falls), its counters do not change, it stores the
//                frame; a request of N1 is never sent; around an error frame it falls at most once (the ACK), counters
//                unchanged, lec, per_arb/per_dat and sts.pxe report the error; around an overload condition it sends
//                no overload flag while N2 does; it acknowledges and stores again after the re-integration
//             C3 internal loopback: completes without ACK, no frame on the bus, pins recessive, N0 stores its frame,
//                N1 and N2 store nothing, TEC - 1, no ACK error; external loopback: the same with the frame on the bus
//             C4 after each loopback N0 sends a normal frame that N1 and N2 store and N0 does not
// Not checked: the number of copies N2 stores in the first monitoring case without any ACK (only printed; the
//             expected value is 0) and the number of copies of the repeated frame in the restricted error case (only
//             printed; each stored copy is checked for content).
// Replay    : python verification/env/run_system.py tb_sys_mode (+LBK=int or +LBK=ext for one loopback case)
module tb_sys_mode;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [31:0] M_MON = 32'h04, M_REST = 32'h08, M_LBK_INT = 32'h10, M_LBK_EXT = 32'h20;

  int tx1_falls = 0, tx2_falls = 0, pxe_rises = 0;
  always @(posedge n1.dut.u_bsp.o_sts_pxe) pxe_rises++;
  always @(negedge tx1) tx1_falls++;
  always @(negedge tx2) tx2_falls++;

  frame_t f, f2;
  real ref_off;
  string lbk_sel;
  logic [31:0] r;
  int fr0, fa0, fb0, fc0, tec0, rec0, tec1, rec1, tmp;
  logic ok;

  // Send without a check of the result: the sender may never complete in a mode under test
  task automatic try_send(input int n, input frame_t fr, input int timeout_ns, input logic [15:0] marker, output logic done);
    n_put_tx(n, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, marker);
    n_tx_request(n, 32'd1);
    n_wait_tx_done(n, 0, timeout_ns, done);
  endtask

  task automatic cancel_tx(input int n);
    n_apb_write(n, R_TXB_CANCEL, 32'd1);
    #200000;
  endtask

  task automatic drain_all(input int n);
    logic got;
    logic [31:0] a, b, c;
    logic [511:0] d;
    do n_rx0_pop(n, got, a, b, c, d); while (got);
  endtask

  // Pop every element of Rx FIFO 0 of node n; all must equal fr (a frame that was repeated); cnt is the number of copies
  task automatic drain_same(input int n, input string tag, input frame_t fr, output int cnt);
    logic got;
    logic [31:0] a, b, c;
    logic [511:0] d;
    cnt = 0;
    do begin
      n_rx0_pop(n, got, a, b, c, d);
      if (got) begin
        cnt++;
        check_rx(tag, fr, a, b, c, d);
      end
    end while (got);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    // ---- bus monitoring on N2; N1 in INIT so that nobody else can acknowledge
    case_begin("SYS-C-18", "bus monitoring on N2");
    reopen(2, OPTS, OPTS | M_MON);
    set_ctrl(1, OPTS | 32'h1);
    #20000;
    f = pat(11'h200, 4'd3);
    fb0 = tx2_falls; fr0 = frames_on_bus();
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h1803);
    n_tx_request(0, 32'd1);
    #700000;
    rd(0, R_LEC, r);
    chk(r[2:0] == 3'd3, $sformatf("monitor: lec of N0 %0d, expected 3 (ACK error: the monitor must not acknowledge)", r[2:0]));
    chk(tx2_falls == fb0, $sformatf("monitor: o_can_tx of N2 fell %0d times, expected 0 (no ACK, no flag)", tx2_falls - fb0));
    chk(frames_on_bus() - fr0 >= 2, $sformatf("monitor: %0d attempts of N0, expected a continuing retransmission", frames_on_bus() - fr0));
    cancel_tx(0);
    drain_same(2, "monitor N2 receives the repeated frame", f, tmp);
    // Nobody acknowledged: N0 sends its error flag from the ACK delimiter on, so every receiver, the monitor too, sees
    // a form error and stores nothing (informative)
    $display("  monitor: %0d attempts of N0, %0d copies stored by N2 (none expected without an ACK)", frames_on_bus() - fr0, tmp);
    set_ctrl(1, OPTS);                                // N1 returns and acknowledges
    #100000;
    f2 = pat(11'h201, 4'd3);
    fb0 = tx2_falls;
    try_send(0, f2, 1500000, 16'h1804, ok);
    #40000;
    chk(ok, "monitor: the frame was not sent after the return of N1");
    chk(tx2_falls == fb0, $sformatf("monitor: o_can_tx of N2 fell %0d times during a good frame", tx2_falls - fb0));
    expect_rx(2, "monitor N2 receives a good frame", f2);
    expect_rx(1, "monitor N1 receives the good frame", f2);
    // an error in a frame: the monitor sends no error flag either
    f2 = pat(11'h202, 4'd3);
    fb0 = tx2_falls;
    inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = 1; inj_done = 0;
    try_send(0, f2, 1500000, 16'h1805, ok);
    inj_kind = 0;
    #40000;
    chk(ok && inj_done == 1, $sformatf("monitor: frame with an injected error: done %b, injections %0d", ok, inj_done));
    chk(tx2_falls == fb0, $sformatf("monitor: o_can_tx of N2 fell %0d times around an error frame (no dominant error flag)", tx2_falls - fb0));
    expect_rx(2, "monitor N2 receives the repeated frame", f2);
    expect_rx(1, "monitor N1 receives the repeated frame", f2);
    reopen(2, OPTS | M_MON, OPTS);
    case_end();

    // ---- restricted operation on N1; N2 in INIT so that only N1 can acknowledge
    case_begin("SYS-C-18", "restricted operation on N1");
    reopen(1, OPTS, OPTS | M_REST);
    set_ctrl(2, OPTS | 32'h1);
    #20000;
    n_ecnt(1, tec0, rec0);
    f = pat(11'h300, 4'd3);
    fa0 = tx1_falls;
    try_send(0, f, 1200000, 16'h1806, ok);
    #40000;
    $display("  restricted: frame of N0 completed = %b, falls of o_can_tx of N1 = %0d", ok, tx1_falls - fa0);
    chk(ok, "restricted: N0 did not get an ACK (ISO 6.6.19: a node in restricted operation acknowledges valid frames)");
    chk(tx1_falls - fa0 >= 1, $sformatf("restricted: o_can_tx of N1 fell %0d times, expected the dominant ACK bit", tx1_falls - fa0));
    if (!ok) cancel_tx(0);
    n_ecnt(1, tec1, rec1);
    $display("  restricted: counters of N1 after the frames of N0, TEC %0d -> %0d, REC %0d -> %0d", tec0, tec1, rec0, rec1);
    chk(tec1 == tec0 && rec1 == rec0, $sformatf("restricted: counters changed TEC %0d -> %0d REC %0d -> %0d (ISO 6.6.19: neither incremented nor decremented)", tec0, tec1, rec0, rec1));
    drain_same(1, "restricted N1 receives the frame", f, tmp);
    if (ok) chk(tmp >= 1, $sformatf("restricted: N1 stored %0d copies of the acknowledged frame, expected at least one", tmp));
    // N1 must not transmit a frame
    set_ctrl(2, OPTS);
    #100000;
    f2 = pat(11'h301, 4'd3);
    fr0 = frames_on_bus(); fa0 = tx1_falls;
    try_send(1, f2, 600000, 16'h1807, ok);
    chk(!ok, "restricted: N1 sent a frame");
    chk(frames_on_bus() == fr0 && tx1_falls == fa0, $sformatf("restricted: %0d frames on the bus, o_can_tx fell %0d times, expected none", frames_on_bus() - fr0, tx1_falls - fa0));
    cancel_tx(1);
    // an error in a frame of N0: N1 sends no dominant error flag (its only dominant bit is the ACK of the repeated
    // frame), its error counters stay unchanged, the error is still reported (lec, interrupt flags, status pxe) and
    // N1 goes through the bus re-integration
    n_ecnt(1, tec0, rec0);
    n_apb_write(1, 16'h30, 32'hFFFFFFFF);
    f2 = pat(11'h302, 4'd3);
    fa0 = tx1_falls; fb0 = pxe_rises;
    inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = 1; inj_done = 0;
    try_send(0, f2, 1500000, 16'h1808, ok);
    inj_kind = 0;
    #40000;
    n_ecnt(1, tec1, rec1);
    rd(1, R_LEC, r); fc0 = r[2:0];
    n_apb_read(1, 16'h30, r);
    $display("  restricted: error frame, N0 done %b, injections %0d, o_can_tx of N1 fell %0d times, TEC %0d -> %0d, REC %0d -> %0d, lec %0d, flags %h, pxe rises %0d",
             ok, inj_done, tx1_falls - fa0, tec0, tec1, rec0, rec1, fc0, r[20:19], pxe_rises - fb0);
    chk(inj_done == 1, "restricted: the error was not injected");
    chk(tx1_falls - fa0 <= 1, $sformatf("restricted: o_can_tx of N1 fell %0d times around an error frame, expected at most the ACK of the repeated frame (no dominant error flag)", tx1_falls - fa0));
    chk(tec1 == tec0 && rec1 == rec0, $sformatf("restricted: counters changed TEC %0d -> %0d REC %0d -> %0d (ISO 6.6.19: neither incremented nor decremented)", tec0, tec1, rec0, rec1));
    chk(fc0 != 0, "restricted: lec of N1 shows no error code (the error is still reported)");
    chk(r[20:19] != 2'b00, "restricted: neither per_arb nor per_dat of N1 is set (the error is still reported)");
    chk(pxe_rises - fb0 >= 1, $sformatf("restricted: status pxe of N1 rose %0d times, expected the protocol exception of the error", pxe_rises - fb0));
    drain_same(1, "restricted N1 after the error frame", f2, tmp);
    $display("  restricted: N1 stored %0d copies of the repeated frame", tmp);
    reopen(1, OPTS | M_REST, OPTS);
    case_end();

    // The loopback cases are last; +LBK=int or +LBK=ext selects one of them (default: both)
    #300000;
    drain_all(0); drain_all(1); drain_all(2);          // frames left by the earlier cases
    if (!$value$plusargs("LBK=%s", lbk_sel)) lbk_sel = "both";
    if (lbk_sel == "int" || lbk_sel == "both") begin
    // ---- internal loopback on N0, N1 and N2 present
    case_begin("SYS-C-18", "internal loopback on N0");
    reopen(0, OPTS, OPTS | M_LBK_INT);
    f = pat(11'h123, 4'd3);
    n_ecnt(0, tec0, rec0); rd(0, R_LEC, r); fc0 = r[2:0];
    fr0 = frames_on_bus(); fa0 = tx0_falls;
    try_send(0, f, 1500000, 16'h1801, ok);
    #40000;
    chk(ok, "internal loopback: the transmission did not complete without an ACK");
    chk(frames_on_bus() == fr0, $sformatf("internal loopback: %0d frames on the bus, expected none", frames_on_bus() - fr0));
    chk(tx0_falls == fa0, $sformatf("internal loopback: o_can_tx fell %0d times, expected 0 (pins stay recessive)", tx0_falls - fa0));
    expect_rx(0, "internal loopback N0 stores its own frame", f);
    expect_rx_empty(1, "internal loopback N1"); expect_rx_empty(2, "internal loopback N2");
    n_ecnt(0, tec1, rec1);
    rd(0, R_LEC, r);
    chk(tec1 == (tec0 > 0 ? tec0 - 1 : 0) && rec1 == rec0 && r[2:0] == fc0, $sformatf("internal loopback: TEC %0d -> %0d REC %0d -> %0d lec %0d -> %0d, expected TEC - 1 (a successful transmission), REC and lec unchanged (no ACK error)", tec0, tec1, rec0, rec1, fc0, r[2:0]));
    reopen(0, OPTS | M_LBK_INT, OPTS);
    // after the loopback frame N0 must still be able to send (TBD-040: the Tx handler used to stop)
    f2 = pat(11'h125, 4'd3);
    try_send(0, f2, 1500000, 16'h1809, ok);
    #40000;
    chk(ok, "after the internal loopback frame N0 could not send a normal frame");
    expect_rx(1, "after the internal loopback N1", f2); expect_rx(2, "after the internal loopback N2", f2);
    expect_rx_empty(0, "after the internal loopback N0 (a frame of its own is not stored in normal mode)");
    case_end();

    end
    if (lbk_sel == "ext" || lbk_sel == "both") begin
    drain_all(0); drain_all(1); drain_all(2);
    drain_all(0); drain_all(1); drain_all(2);
    // ---- external loopback on N0, alone on the bus (N1 and N2 in INIT)
    case_begin("SYS-C-18", "external loopback on N0, alone on the bus");
    set_ctrl(1, OPTS | 32'h1); set_ctrl(2, OPTS | 32'h1);
    reopen(0, OPTS, OPTS | M_LBK_EXT);
    f = pat(11'h124, 4'd3);
    n_ecnt(0, tec0, rec0); rd(0, R_LEC, r); fc0 = r[2:0];
    fr0 = frames_on_bus(); fa0 = tx0_falls;
    try_send(0, f, 1500000, 16'h1802, ok);
    #40000;
    chk(ok, "external loopback: the transmission did not complete without an external ACK");
    chk(frames_on_bus() - fr0 == 1 && tx0_falls > fa0, $sformatf("external loopback: %0d frames on the bus, expected the frame itself", frames_on_bus() - fr0));
    expect_rx(0, "external loopback N0 stores its own frame", f);
    n_ecnt(0, tec1, rec1);
    rd(0, R_LEC, r);
    chk(tec1 == (tec0 > 0 ? tec0 - 1 : 0) && rec1 == rec0 && r[2:0] == fc0, $sformatf("external loopback: TEC %0d -> %0d REC %0d -> %0d lec %0d -> %0d, expected TEC - 1 (a successful transmission), REC and lec unchanged (no ACK error)", tec0, tec1, rec0, rec1, fc0, r[2:0]));
    reopen(0, OPTS | M_LBK_EXT, OPTS);
    set_ctrl(1, OPTS); set_ctrl(2, OPTS);
    #60000;
    // after the loopback frame N0 must still be able to send (TBD-040: the Tx handler used to stop)
    f2 = pat(11'h126, 4'd3);
    try_send(0, f2, 1500000, 16'h180A, ok);
    #40000;
    chk(ok, "after the external loopback frame N0 could not send a normal frame");
    expect_rx(1, "after the external loopback N1", f2); expect_rx(2, "after the external loopback N2", f2);
    expect_rx_empty(0, "after the external loopback N0 (a frame of its own is not stored in normal mode)");
    case_end();

    end

    // ---- restricted operation and an overload condition (the repeat of the next frame was TBD-042, fixed by DEC-127)
    drain_all(0); drain_all(1); drain_all(2);
    case_begin("SYS-C-18", "restricted operation: overload condition");
    reopen(1, OPTS, OPTS | M_REST);
    #20000;
    // an overload condition: a dominant bit in the first intermission bit makes the other nodes send an overload flag;
    // N1 must send none; the length of the frame comes from a clean reference frame
    f2 = pat(11'h303, 4'd3);
    fr0 = frames_on_bus();
    try_send(0, f2, 1500000, 16'h1809, ok);
    #40000;
    drain_same(1, "restricted N1 reference frame", f2, tmp);
    ref_off = bus.edge_t[fr0][bus.edge_n[fr0] - 2] - bus.frame_start[fr0];      // fall of the ACK slot
    n_ecnt(1, tec0, rec0);
    fa0 = tx1_falls; fc0 = tx2_falls;
    // A pulse of 6 bit times (12 us) from the first intermission bit on stands for the overload flag of another node.
    // (The short pulse is tested in tb_sys_ovl, TBD-041 and DEC-128.)
    inj_off = ref_off + 18500.0; inj_len = 12000.0; inj_kind = 2; inj_left = 1; inj_done = 0;
    try_send(0, f2, 1500000, 16'h180B, ok);   // returns at the end of the EOF, before the pulse of the intermission
    #60000;
    inj_kind = 0; inj_len = 400.0;
    n_ecnt(1, tec1, rec1);
    $display("  restricted: overload, injections %0d, o_can_tx of N1 fell %0d times and of N2 %0d times, TEC %0d -> %0d, REC %0d -> %0d", inj_done, tx1_falls - fa0, tx2_falls - fc0, tec0, tec1, rec0, rec1);
    chk(inj_done == 1, "restricted: the dominant bit of the intermission was not injected");
    chk(tx2_falls - fc0 >= 2, $sformatf("restricted: o_can_tx of N2 fell %0d times, expected its ACK and an overload flag (the overload condition did not occur)", tx2_falls - fc0));
    chk(tx1_falls - fa0 <= 1, $sformatf("restricted: o_can_tx of N1 fell %0d times around an overload, expected at most the ACK (no dominant overload flag)", tx1_falls - fa0));
    chk(tec1 == tec0 && rec1 == rec0, $sformatf("restricted: counters changed around an overload TEC %0d -> %0d REC %0d -> %0d", tec0, tec1, rec0, rec1));
    // N1 is back on the bus after the re-integration: it acknowledges and stores the next frame
    drain_same(1, "restricted N1 after the overload", f2, tmp);
    f2 = pat(11'h304, 4'd3);
    set_ctrl(2, OPTS | 32'h1);                       // only N1 can acknowledge
    #20000;
    try_send(0, f2, 1200000, 16'h180C, ok);
    #40000;
    chk(ok, "restricted: N1 did not acknowledge after the re-integration");
    drain_same(1, "restricted N1 after the re-integration", f2, tmp);
    chk(tmp >= 1, "restricted: N1 stored nothing after the re-integration");
    set_ctrl(2, OPTS);
    #60000;
    reopen(1, OPTS | M_REST, OPTS);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

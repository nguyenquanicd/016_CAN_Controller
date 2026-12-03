`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Large combined random system test t_sys_rand_big of the verification plan (three nodes, whole IP).
// Constrained-random scenarios drawn from a seed (+SEED=n, +ITER=n) with an independent expectation from ISO 11898-1:
//   single   one node sends a random frame (Classic or FD, base or extended, remote, DLC, BRS); every other node
//            stores exactly one identical copy, the sender none, one frame on the bus, no error count change
//   contend  two nodes start in the same SOF behind a blocker frame; the frame with the higher priority is on the bus
//            first (6.6.17.4, 6.6.17.5, same identifier Classic against FD included), both arrive once at the others
//   burst    one node requests several buffers at once; every receiver stores all frames, in priority order
//   fault    a bit fault (force dominant, force recessive, flip) in the arbitration or control field of a frame: the
//            frame is repeated and every receiver stores exactly one copy (6.6.21.3)
module tb_sys_rand_big;
`include "sys_env.svh"
`include "sys_err_env.svh"

  int unsigned rs = 32'h2545F491;
  function automatic int unsigned rnd();
    rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5;
    return rs;
  endfunction

  int iter = 40, seed = 1;
  // debug controls: +STOPERR ends the run after the first scenario with an error; +DUMPFROM=<ns> +DUMPLEN=<ns> write
  // a VCD window (build with --trace); every scenario prints one line with its parameters and start time
  int stoperr = 0;
  real dump_from = -1.0, dump_len = 2000000.0;
  string scen_tag = "";
  int n_single = 0, n_contend = 0, n_burst = 0, n_fault = 0;
  logic [31:0] my_opts;

  // random frame: cls 0 any, 1 Classic base, 2 Classic extended, 3 FD base, 4 FD extended
  function automatic frame_t rfr(input int cls, input logic [10:0] sid);
    frame_t f;
    int c;
    logic [3:0] dlc;
    c = (cls == 0) ? (rnd() % 4) + 1 : cls;
    f.data = rand_data();
    f.rtr = 0; f.brs = 0; f.xtd = 0; f.fdf = 0;
    case (c)
      1: begin f.id29 = {sid, 18'd0}; dlc = rnd() % 9; f.rtr = ((rnd() % 100) < 15); end
      2: begin f.id29 = rnd(); f.id29[28:11] = f.id29[28:11]; f.xtd = 1; dlc = rnd() % 9; f.rtr = ((rnd() % 100) < 15); end
      3: begin f.id29 = {sid, 18'd0}; f.fdf = 1; dlc = rnd() % 16; f.brs = rnd() % 2; end
      default: begin f.id29 = rnd(); f.xtd = 1; f.fdf = 1; dlc = rnd() % 16; f.brs = rnd() % 2; end
    endcase
    f.dlc = dlc;
    if (f.fdf && !my_opts[7]) f.brs = 0;
    if (!f.xtd) f.id29[17:0] = 18'd0;
    return f;
  endfunction

  function automatic logic [10:0] rid();
    return 11'(rnd() % 11'h7F0 + 1);
  endfunction

  int ncopy;
  frame_t exp_f;
  // pop everything from the Rx FIFO of node r and count the elements
  task automatic drain_count(input int r, output int cnt);
    logic got;
    logic [31:0] a, b, c;
    logic [511:0] d;
    cnt = 0;
    do begin
      n_rx0_pop(r, got, a, b, c, d);
      if (got) cnt++;
    end while (got);
  endtask

  task automatic no_error_growth(input int n, input string who);
    int tec, rec;
    n_ecnt(n, tec, rec);
    chk(tec < 200 && rec < 120, $sformatf("%s: TEC=%0d REC=%0d", who, tec, rec));
  endtask

  // send clean frames from node n until its error counters are small again
  task automatic heal(input int n);
    int tec, rec, k;
    frame_t h;
    n_ecnt(n, tec, rec);
    k = 0;
    while ((tec > 40 || rec > 40) && k < 60) begin
      h = mk_std(11'h7F7, 4'd1, 1'b0);
      send_frame(n, 7, h, 16'hFFFF);
      #30000;
      drain_count((n + 1) % 3, ncopy);
      drain_count((n + 2) % 3, ncopy);
      n_ecnt(n, tec, rec);
      k++;
    end
  endtask

  function automatic string fstr(input frame_t f);
    return $sformatf("%s%s%s%s id=%h dlc=%0d", f.fdf ? "FD" : "CC", f.xtd ? "x" : "b", f.rtr ? "r" : "", f.brs ? "+brs" : "",
                     f.xtd ? f.id29 : f.id29[28:18], f.dlc);
  endfunction

  // state of every node after a scenario with an error
  task automatic dump_state();
    int tec, rec;
    for (int n = 0; n < 3; n++) begin
      n_ecnt(n, tec, rec);
      case (n)
        0: $display("  N0 bsp=%0d tx_role=%b fail_pend=%b buf_valid=%b res_valid=%b TEC=%0d REC=%0d", n0.dut.u_bsp.reg_fsm_bsp_current_state,
                    n0.dut.u_bsp.reg_tx_role, n0.dut.u_bsp.reg_tx_fail_pending, n0.dut.u_bsp.reg_tx_buf_valid, n0.dut.u_bsp.reg_tx_result_valid, tec, rec);
        1: $display("  N1 bsp=%0d tx_role=%b fail_pend=%b buf_valid=%b res_valid=%b TEC=%0d REC=%0d", n1.dut.u_bsp.reg_fsm_bsp_current_state,
                    n1.dut.u_bsp.reg_tx_role, n1.dut.u_bsp.reg_tx_fail_pending, n1.dut.u_bsp.reg_tx_buf_valid, n1.dut.u_bsp.reg_tx_result_valid, tec, rec);
        default: $display("  N2 bsp=%0d tx_role=%b fail_pend=%b buf_valid=%b res_valid=%b TEC=%0d REC=%0d", n2.dut.u_bsp.reg_fsm_bsp_current_state,
                    n2.dut.u_bsp.reg_tx_role, n2.dut.u_bsp.reg_tx_fail_pending, n2.dut.u_bsp.reg_tx_buf_valid, n2.dut.u_bsp.reg_tx_result_valid, tec, rec);
      endcase
    end
  endtask

  task automatic scen_single();
    int s, fr0, r;
    frame_t f;
    s = rnd() % 3;
    f = rfr(0, rid());
    fr0 = frames_on_bus();
    scen_tag = $sformatf("single s=%0d %s", s, fstr(f));
    send_frame(s, rnd() % 8, f, 16'(rnd()));
    #20000;
    chk(frames_on_bus() - fr0 == 1, $sformatf("single: %0d frames on the bus", frames_on_bus() - fr0));
    for (r = 0; r < 3; r++) begin
      if (r == s) begin
        drain_count(r, ncopy);
        chk(ncopy == 0, $sformatf("single: sender N%0d stored %0d copies", r, ncopy));
      end else begin
        expect_rx(r, $sformatf("single N%0d", r), f);
        drain_count(r, ncopy);
        chk(ncopy == 0, $sformatf("single: N%0d stored more than one copy", r));
      end
    end
    n_single++;
  endtask

  // N2 blocks; N0 and N1 start together behind it
  task automatic scen_contend();
    frame_t blk, fa, fb, win, los;
    int fr0, ok_a, ok_b, same;
    logic ok;
    logic [10:0] ia, ib;
    blk = mk_std(11'h7F0, 4'd2 + rnd() % 6, 1'b0);
    ia = rid(); ib = rid();
    same = (rnd() % 4 == 0);
    if (same) begin
      // same identifier: the Classic frame has the higher priority than the FD frame (6.6.11.2)
      fa = mk_std(ia, 4'd1 + rnd() % 8, 1'b0);
      fb = mk_fd(ia, 4'd1 + rnd() % 15, rnd() % 2);
      if (!my_opts[7]) fb.brs = 0;
      win = fa; los = fb;
    end else begin
      if (ia == ib) ib = ib + 1;
      fa = rfr(1 + (rnd() % 2) * 2, ia);
      fb = rfr(1 + (rnd() % 2) * 2, ib);
      fa.id29[28:18] = ia; fb.id29[28:18] = ib;
      if (fa.xtd) fa.id29[17:0] = rnd(); if (fb.xtd) fb.id29[17:0] = rnd();
      if (fa.id29 === fb.id29 && fa.xtd === fb.xtd) fb.id29 = fb.id29 ^ 29'd1;
      // priority: base frame against extended frame with the same base identifier: base wins; else lower id29 wins
      if (!fa.xtd && !fb.xtd) begin win = (ia < ib) ? fa : fb; los = (ia < ib) ? fb : fa; end
      else if (fa.xtd && fb.xtd) begin win = (fa.id29 < fb.id29) ? fa : fb; los = (fa.id29 < fb.id29) ? fb : fa; end
      else if (fa.xtd) begin win = (ib <= ia) ? fb : fa; los = (ib <= ia) ? fa : fb; end
      else begin win = (ia <= ib) ? fa : fb; los = (ia <= ib) ? fb : fa; end
    end
    fr0 = frames_on_bus();
    scen_tag = $sformatf("contend same=%0d blk %s | a %s | b %s", same, fstr(blk), fstr(fa), fstr(fb));
    n_put_tx(2, 0, blk.id29, blk.xtd, blk.rtr, blk.fdf, blk.brs, blk.dlc, blk.data, 16'h0A00);
    n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h0A01);
    n_put_tx(1, 0, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h0A02);
    n_tx_request(2, 32'd1);
    #40000;
    fork
      n_tx_request(0, 32'd1);
      n_tx_request(1, 32'd1);
    join
    n_wait_tx_done(2, 0, 3000000, ok); chk(ok, "contend: blocker did not complete");
    n_wait_tx_done(0, 0, 3000000, ok); chk(ok, "contend: N0 did not complete");
    n_wait_tx_done(1, 0, 3000000, ok); chk(ok, "contend: N1 did not complete");
    #40000;
    chk(frames_on_bus() - fr0 == 3, $sformatf("contend: %0d frames on the bus, expected 3", frames_on_bus() - fr0));
    // N2 receives the winner first, then the loser
    expect_rx(2, "contend N2 first", win);
    expect_rx(2, "contend N2 second", los);
    drain_count(2, ncopy); chk(ncopy == 0, "contend: N2 has extra copies");
    // N0 receives the blocker and the frame of N1; N1 the blocker and the frame of N0
    expect_rx(0, "contend N0 blocker", blk); expect_rx(0, "contend N0 from N1", fb);
    drain_count(0, ncopy); chk(ncopy == 0, "contend: N0 has extra copies");
    expect_rx(1, "contend N1 blocker", blk); expect_rx(1, "contend N1 from N0", fa);
    drain_count(1, ncopy); chk(ncopy == 0, "contend: N1 has extra copies");
    n_contend++;
  endtask

  // one node, several buffers requested together: ascending priority on the bus
  task automatic scen_burst();
    int s, k, i, j, r, fr0, cnt;
    frame_t fl[8];
    logic ok;
    logic [10:0] idv[8];
    s = rnd() % 3;
    k = 3 + rnd() % 5;
    for (i = 0; i < k; i++) begin
      idv[i] = 11'(i * 11'h0E0 + 1 + rnd() % 11'h0D0);
      fl[i] = rfr((rnd() % 2) ? 1 : 3, idv[i]);
      fl[i].id29[28:18] = idv[i];
      n_put_tx(s, i, fl[i].id29, fl[i].xtd, fl[i].rtr, fl[i].fdf, fl[i].brs, fl[i].dlc, fl[i].data, 16'(16'h0B00 + i));
    end
    fr0 = frames_on_bus();
    scen_tag = $sformatf("burst s=%0d k=%0d first %s", s, k, fstr(fl[0]));
    n_tx_request(s, 32'((1 << k) - 1));
    for (i = 0; i < k; i++) begin n_wait_tx_done(s, i, 6000000, ok); chk(ok, $sformatf("burst: buffer %0d did not complete", i)); end
    #40000;
    chk(frames_on_bus() - fr0 == k, $sformatf("burst: %0d frames on the bus, expected %0d", frames_on_bus() - fr0, k));
    for (r = 0; r < 3; r++) begin
      if (r == s) begin drain_count(r, cnt); chk(cnt == 0, "burst: sender stored copies"); end
      else begin
        for (i = 0; i < k; i++) expect_rx(r, $sformatf("burst N%0d #%0d", r, i), fl[i]);   // ascending identifiers
        drain_count(r, cnt); chk(cnt == 0, "burst: extra copies");
      end
    end
    n_burst++;
  endtask

  // a bit fault in the arbitration or control field (nominal bit rate) of one frame
  task automatic scen_fault();
    int s, fr0, r, kind, bits;
    frame_t f;
    logic ok;
    s = rnd() % 3;
    f = rfr(0, rid());
    kind = 1 + rnd() % 3;
    bits = 1 + rnd() % ((f.xtd ? 33 : 15));
    fr0 = frames_on_bus();
    inj_off = bits * 2000.0 + 1000.0; inj_kind = kind; inj_len = 400.0 + (rnd() % 8) * 500.0; inj_left = 1; inj_done = 0;
    scen_tag = $sformatf("fault s=%0d kind=%0d bit=%0d len=%0.0f %s", s, kind, bits, inj_len, fstr(f));
    n_put_tx(s, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h0C00);
    n_tx_request(s, 32'd1);
    n_wait_tx_done(s, 0, 6000000, ok);
    inj_kind = 0; inj_len = 400.0;
    chk(ok, "fault: frame did not complete");
    #60000;
    for (r = 0; r < 3; r++) begin
      if (r != s) begin
        expect_rx(r, $sformatf("fault N%0d", r), f);
        drain_count(r, ncopy);
        chk(ncopy == 0, $sformatf("fault: N%0d stored more than one copy", r));
      end else begin
        drain_count(r, ncopy); chk(ncopy == 0, "fault: sender stored a copy");
      end
    end
    no_error_growth(s, "fault sender");
    heal(s);
    n_fault++;
  endtask

  initial begin
    int i, sc;
    if ($value$plusargs("SEED=%d", seed)) rs = 32'h2545F491 ^ (32'(seed) * 32'h9E3779B1);
    if (!$value$plusargs("ITER=%d", iter)) iter = 40;
    if (rs == 0) rs = 1;
    stoperr = $test$plusargs("STOPERR");
    if ($value$plusargs("DUMPFROM=%f", dump_from)) void'($value$plusargs("DUMPLEN=%f", dump_len));
    my_opts = 32'h000000C0 | ((rnd() % 4 == 0) ? 32'h100 : 32'h0);
    #2000;
    fork
      n_configure(0, my_opts, 2, 8'd0);
      n_configure(1, my_opts, 2, 8'd0);
      n_configure(2, my_opts, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-RAND-BIG", $sformatf("seed %0d, %0d iterations, options %h", seed, iter, my_opts));
    for (i = 0; i < iter; i++) begin
      int e0, fb0;
      real t0;
      e0 = errors; t0 = $realtime; fb0 = frames_on_bus();
      sc = rnd() % 10;
      $display("BEGIN %0d t=%0.0f", i, $realtime); $fflush();
      if (sc < 4) scen_single();
      else if (sc < 6) scen_contend();
      else if (sc < 8) scen_burst();
      else scen_fault();
      $display("ITER %0d t=%0.0f..%0.0f frames=%0d+%0d errors=%0d %s", i, t0, $realtime, fb0, frames_on_bus() - fb0, errors - e0, scen_tag); $fflush();
      if (errors != e0) begin
        dump_state();
        if (stoperr) break;
      end
    end
    no_error_growth(0, "N0"); no_error_growth(1, "N1"); no_error_growth(2, "N2");
    case_end();
    $display("scenarios: single %0d contend %0d burst %0d fault %0d", n_single, n_contend, n_burst, n_fault);
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
`ifdef RB_TRACE
  initial begin
    #1;
    if (dump_from >= 0.0) begin
      #(dump_from);
      $dumpfile("rand_big_window.vcd");
      $dumpvars(1, tb_sys_rand_big);
      $dumpvars(1, tb_sys_rand_big.n0.dut.u_bsp); $dumpvars(1, tb_sys_rand_big.n1.dut.u_bsp); $dumpvars(1, tb_sys_rand_big.n2.dut.u_bsp);
      #(dump_len);
      $dumpflush;
      $display("VCD window %0.0f..%0.0f ns written", dump_from, dump_from + dump_len);
      $finish;
    end
  end
`endif
  initial begin #1000000000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

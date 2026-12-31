`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-48 (TEST-140): INIT around the SOF bit, and overload frames with a short PHASE_SEG2. Expected values from the HDS and ISO 11898-1, not from the RTL. N2 is the node under test.
//   R  receiver: INIT reaches the CAN domain of N2 around the SOF bit of a frame of another node (REQ-FUNC-023, DEC-191 (2)):
//      before the sample point of SOF: INIT acts at once, no ACK, no flag, nothing driven, nothing stored; after it: the frame
//      is acknowledged and stored, INIT is entered after it. The write time is swept from before the SOF edge to 3 us after it.
//   Q  as R before the sample point, but INIT is cleared again inside the same frame: N2 still takes no part in this frame
//   T  transmitter: INIT around the start of an own frame. The frame is not started (then nothing is driven, the request stays
//      and is sent after INIT), or its SOF is on the bus and the frame is completed (SVA-032 text: not inside SOF to EOF)
//   P  N2 has a pending frame while the SOF of N0 is on the bus: INIT before the sample point: N2 drives nothing; after it:
//      N2, which took the SOF as its own (ISO 6.6.8), completes its frame
//   L  requested overload frames for a nominal PHASE_SEG2 of 2, 3, 4 and 10 CAN clocks, and of 2 tq with prescaler 2.
//      Start in intermission bit 1 = 8 bits after the last dominant bit (delimiter + 7 bits), 6 dominant bits, then 8 delimiter
//      and 3 intermission bits, all frames received. HDS 10.7.7 (corrected 2026-12-30): with 2 CAN clocks the frame that has just
//      ended is not counted yet: a flag needs a path that was full before the end of this frame; a lost frame is reported in ovr
//   V  required (reactive) overload of N2 with PHASE_SEG2 = 2 CAN clocks (and 10 as reference): dominant intermission bit 1
//      or 2, flag of 6 bits one bit later, delimiter, next frame received
// +ONLY=<letters>. The time at which INIT arrives is counted in CAN clocks of N2 from the first clock that sees the bus
// dominant; the number of the sample point is measured in frames without INIT and compared with the programmed 70 tq.
module tb_sys_initovl;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_REQ = 16'hA0, R_RXSTS = 16'h9C;
  localparam logic [31:0] OP = OPTS | 32'hC0;
  logic [31:0] v, c, w0, w1, w2;
  logic [511:0] d;
  logic ok, got;
  frame_t f, g, h;
  string only = "";
  int cnt, tec, rec, n_early = 0, n_late = 0, n_tie = 0, n_sent = 0, n_not = 0;

  // ---- observers
  int falls2 = 0;
  real t2f = 0, w2last = 0, gap2 = 0, t_rise = 0, t_first2 = 0;
  typedef struct { real t, gap, width, nxt, full; } fl_t;      // full: time since the Rx path of N2 became full, or minus the time since it became free
  real t_full = 0, t_free = 0, full2 = 0; int n_full = 0;
  always @(posedge n2.dut.w_rx_full_can) begin t_full = $realtime; n_full++; end
  always @(negedge n2.dut.w_rx_full_can) t_free = $realtime;
  fl_t fl[$];
  bit fp = 0;
  always @(negedge tx2) begin falls2++; t2f = $realtime; gap2 = $realtime - t_rise; full2 = n2.dut.w_rx_full_can ? $realtime - t_full : t_free - $realtime; if (falls2 == 1) t_first2 = $realtime; end
  always @(posedge tx2) begin
    w2last = $realtime - t2f;
    if (w2last > 3000.0) begin fl.push_back('{t: t2f, gap: gap2, width: w2last, nxt: 0.0, full: full2}); fp = 1; end
  end
  always @(posedge bus_level) t_rise = $realtime;
  always @(negedge bus_level)
    if (fp && fl.size() > 0) begin fl[fl.size()-1].nxt = $realtime - t_rise; fp = 0; end
  // clock counter of N2 from the first CAN clock that samples the bus dominant
  bit  arm = 0, arrived = 0, syq = 0;
  int  cc = 0, c_arr = -1, c_smp = 0, C_SMP = 0;
  real t_arr = 0;
  always @(posedge n2.clk_can) begin
    if (arm && (cc > 0 || !bus_level)) cc = cc + 1;
    if (n2.dut.u_cdc.w_init_can_sync && !syq) begin c_arr = cc; arrived = 1; t_arr = $realtime; end
    syq = n2.dut.u_cdc.w_init_can_sync;
    if (arm && c_smp == 0 && cc > 20 && n2.dut.u_bsp.i_sample) c_smp = cc;
  end
  task automatic arm_now; arm = 0; cc = 0; c_arr = -1; c_smp = 0; arrived = 0; falls2 = 0; w2last = 0; fl.delete(); fp = 0; arm = 1; endtask
  function automatic bit near(input real a, input real b, input real tol); return (a > b - tol) && (a < b + tol); endfunction
  function automatic bit sel(input string id);
    if (only == "") return 1;
    for (int i = 0; i < only.len(); i++) if (only.substr(i, i) == id) return 1;
    return 0;
  endfunction
  task automatic put(input int nd, input int b, input frame_t fr);
    n_put_tx(nd, b, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, 16'hB000 + 16'(b));
  endtask
  task automatic drain(input int nd, output int k);
    k = 0; do begin n_rx0_pop(nd, got, w0, w1, w2, d); if (got) k++; end while (got);
  endtask
  task automatic drain_all; drain(0, cnt); drain(1, cnt); drain(2, cnt); endtask
  task automatic bsend(input frame_t fr); bfm.send(fr.fdf, fr.xtd, fr.id29, fr.rtr, fr.dlc, fr.data, fr.brs, 1'b0, -1); endtask
  task automatic no_err(input string tag);
    for (int n = 0; n < 3; n++) begin n_ecnt(n, tec, rec); chk(tec == 0 && rec == 0, $sformatf("%s: N%0d TEC %0d REC %0d", tag, n, tec, rec)); end
  endtask
  task automatic leave_init(input string tag);
    n2.apb_write(R_CTRL, OP); #60000;
    rd(2, R_STS, v); chk(v[2] === 1'b0, $sformatf("%s: init_ack stays 1 after INIT is cleared", tag));
  endtask
  task automatic next_frame(input string tag);
    g = mk_std(11'h3A5, 4'd1, 1'b0); n_apb_write(0, R_TXB_DONE, 32'hFF); send_frame(0, 1, g, 16'h1); #20000;
    expect_rx(2, {tag, ": next frame, N2"}, g); expect_rx(1, {tag, ": next frame, N1"}, g);
  endtask

  // ---- R and Q
  task automatic rx_point(input int kind, input int off, input bit quick, input int phase);
    string tag; bit early, late, bok; int te0;
    case (kind)
      0:       f = pat(11'h155, 4'd2);
      1:       begin f = mk_fd(11'h155, 4'd9, 1'b1); f.id29 = 29'h0AAA_5555; f.xtd = 1; end
      default: f = mk_std(11'h2A5, 4'd1, 1'b0);
    endcase
    tag = $sformatf("R kind %0d off %0d%s", kind, off, quick ? " quick" : "");
    drain_all(); #(1000 + phase); arm_now(); te0 = bfm.n_tx_err + bfm.n_ack_err;
    if (kind == 2) begin n_apb_write(0, R_TXB_DONE, 32'h1); put(0, 0, f); end
    fork
      begin if (off < 0) #(-off); if (kind == 2) n_tx_request(0, 32'h1); else bsend(f); end
      begin if (off >= 0) begin @(negedge bus_level); #(off); end n2.apb_write(R_CTRL, OP | 32'h1); end
    join
    #1000; rd(2, R_STS, v);
    early = arrived && (c_arr < C_SMP); late = arrived && (c_arr > C_SMP);
    chk(arrived, {tag, ": set-up: INIT did not reach the CAN domain"});
    if (!early && !late) begin n_tie++; early = (v[2] === 1'b1); late = !early; $display("     %s: INIT in the clock of the sample point, taken as %s", tag, early ? "before" : "after"); end
    else if (early) n_early++; else n_late++;
    chk(v[2] === early, $sformatf("%s (clock %0d, sample %0d): init_ack %b 1 us after the write, expected %b", tag, c_arr, C_SMP, v[2], early));
    if (quick) begin #20000; n2.apb_write(R_CTRL, OP); end
    if (late) begin
      do begin #400; rd(2, R_STS, v); end while (!v[2] && cc < 40000);
      chk(near($realtime - t_rise, 16500.0, 1500.0), $sformatf("%s: init_ack rises %0.0f ns after the ACK slot, expected 7 EOF bits after the delimiter (16 us)", tag, $realtime - t_rise));
    end
    if (kind == 2) begin n_wait_tx_done(0, 0, 1000000, ok); chk(ok, {tag, ": N0 did not complete its frame"}); end
    else begin bfm.wait_done(1000000, bok); chk(bok && bfm.n_tx_err + bfm.n_ack_err == te0, {tag, ": the transmitter saw an error"}); end
    #30000;
    chk(falls2 == (early ? 0 : 1), $sformatf("%s (clock %0d, sample %0d): N2 drove the bus dominant %0d times, expected %0d", tag, c_arr, C_SMP, falls2, early ? 0 : 1));
    if (late) chk(near(w2last, 2000.0, 60.0), $sformatf("%s: ACK of N2 is %0.0f ns long", tag, w2last));
    chk(fl.size() == 0, {tag, ": N2 sent a flag"});
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got == late, $sformatf("%s (clock %0d, sample %0d): frame stored in N2 %b, expected %b", tag, c_arr, C_SMP, got, late));
    if (got) check_rx({tag, " N2"}, f, w0, w1, w2, d);
    expect_rx(1, {tag, ": N1"}, f); if (kind != 2) expect_rx(0, {tag, ": N0"}, f);
    no_err(tag);
    leave_init(tag); next_frame(tag);
  endtask

  // ---- T
  task automatic tx_case(input bit pre, input int off);
    string tag; bit sent;
    tag = $sformatf("T %s off %0d", pre ? "after the request" : "after SOF", off);
    drain_all(); f = pat(11'h155, 4'd2); put(2, 0, f); n_apb_write(2, R_TXB_DONE, 32'hFF); #(1000 + off % 7); arm_now();
    n2.apb_write(R_REQ, 32'h1);
    if (!pre) @(negedge tx2);
    #(off); n2.apb_write(R_CTRL, OP | 32'h1); #1000; rd(2, R_STS, v);
    chk(arrived, {tag, ": set-up: INIT did not reach the CAN domain"});
    sent = falls2 > 0;
    if (sent) begin
      n_sent++;
      chk(t_first2 < t_arr + 60.0, $sformatf("%s: the frame starts %0.0f ns after INIT", tag, t_first2 - t_arr));
      chk(v[2] === 1'b0, {tag, ": init_ack 1 in the own frame"});
      do begin #400; rd(2, R_STS, v); end while (!v[2] && cc < 40000);
      chk(near($realtime - t_rise, 16500.0, 1500.0), $sformatf("%s: init_ack rises %0.0f ns after the ACK slot, expected 16 us", tag, $realtime - t_rise));
      #30000; rd(2, R_TXB_DONE, v); chk(v[0] === 1'b1, {tag, ": the started frame is not completed (done 0)"});
      expect_rx(0, {tag, ": N0"}, f); expect_rx(1, {tag, ": N1"}, f);
      falls2 = 0; #100000; chk(falls2 == 0, {tag, ": N2 drives the bus in INIT"});
      leave_init(tag);
    end else begin
      n_not++; chk(pre, {tag, ": set-up"}); chk(v[2] === 1'b1, {tag, ": init_ack 0 although no frame was started"});
      #300000; chk(falls2 == 0, {tag, ": N2 drives the bus in INIT"});
      expect_rx_empty(0, {tag, ": N0"});
      rd(2, R_REQ, v); rd(2, R_TXB_DONE, c); chk(v[0] === 1'b1 && c[0] === 1'b0, $sformatf("%s: req %b done %b, expected the request pending", tag, v[0], c[0]));
      leave_init(tag); n_wait_tx_done(2, 0, 1000000, ok); chk(ok, {tag, ": the request is not sent after INIT"}); #20000;
      expect_rx(0, {tag, ": N0 after INIT"}, f); expect_rx(1, {tag, ": N1 after INIT"}, f);
    end
    no_err(tag); next_frame(tag);
  endtask

  // ---- P
  task automatic join_point(input int off);
    string tag; bit early, late; real ts;
    tag = $sformatf("P off %0d", off);
    drain_all(); f = pat(11'h155, 4'd2); h = pat(11'h0AA, 4'd1); put(0, 0, f); put(2, 0, h);
    n_apb_write(0, R_TXB_DONE, 32'hFF); n_apb_write(2, R_TXB_DONE, 32'hFF); #1000; arm_now();
    n_tx_request(0, 32'h1); if (bus_level) @(negedge bus_level); ts = $realtime;
    n2.apb_write(R_REQ, 32'h1); #(ts + off - $realtime); n2.apb_write(R_CTRL, OP | 32'h1); #1000; rd(2, R_STS, v);
    early = arrived && (c_arr < C_SMP); late = arrived && (c_arr > C_SMP);
    if (!early && !late) begin n_tie++; early = (v[2] === 1'b1); late = !early; end else if (early) n_early++; else n_late++;
    chk(v[2] === early, $sformatf("%s (clock %0d, sample %0d): init_ack %b, expected %b", tag, c_arr, C_SMP, v[2], early));
    n_wait_tx_done(0, 0, 2000000, ok); chk(ok, {tag, ": N0 did not complete its frame"}); #30000;
    rd(2, R_REQ, v); rd(2, R_TXB_DONE, c);
    if (early) begin
      chk(falls2 == 0, $sformatf("%s (clock %0d, sample %0d): N2 drove the bus %0d times", tag, c_arr, C_SMP, falls2));
      chk(v[0] === 1'b1 && c[0] === 1'b0, $sformatf("%s: req %b done %b, expected the request pending", tag, v[0], c[0]));
      expect_rx(1, {tag, ": N1"}, f); expect_rx_empty(1, {tag, ": N1"}); expect_rx_empty(0, {tag, ": N0"});
    end else begin
      chk(v[0] === 1'b0 && c[0] === 1'b1, $sformatf("%s: req %b done %b, expected the frame of N2 sent", tag, v[0], c[0]));
      expect_rx(1, {tag, ": N1, first"}, h); expect_rx(1, {tag, ": N1, second"}, f); expect_rx(0, {tag, ": N0"}, h);
    end
    expect_rx_empty(2, {tag, ": N2"});
    leave_init(tag);
    if (early) begin n_wait_tx_done(2, 0, 1000000, ok); chk(ok, {tag, ": the request is not sent after INIT"}); #20000; expect_rx(0, {tag, ": N0 after INIT"}, h); expect_rx(1, {tag, ": N1 after INIT"}, h); end
    no_err(tag); next_frame(tag);
  endtask

  // ---- L and V: nominal timing of one node, always 2 us per bit
  task automatic set_ps2(input int n, input int ps2, input int m, input logic [31:0] opts);
    int tot; tot = 80 / m;
    n_apb_write(n, R_CTRL, opts | 32'h3); #4000;
    // 1 + PROP + PHASE_SEG1 + PHASE_SEG2 = tot, PROP = tot/2 - 1, SJW = PHASE_SEG2
    n_apb_write(n, 16'h14, (32'(ps2 - 1) << 25) | (32'(tot - tot/2 - ps2 - 1) << 18) | (32'(tot/2 - 2) << 9) | 32'(m - 1));
    n_apb_write(n, 16'h0C, (32'd3 << 7) | 32'(ps2 - 1));
    n_apb_write(n, 16'h18, (32'd3 << 20) | (32'd7 << 13) | (32'd7 << 5) | 32'(m - 1));
    n_apb_write(n, R_CTRL, opts | 32'h1); n_apb_write(n, R_CTRL, opts); #60000;
    rd(n, R_STS, v); chk(v[2] === 1'b0 && v[13] === 1'b0, $sformatf("set-up: N%0d cfd_sts %h with PHASE_SEG2 = %0d, m = %0d", n, v, ps2, m));
  endtask
  task automatic check_flags(input string tag, input real gap);
    int row; row = 1;
    foreach (fl[i]) begin
      chk(near(fl[i].gap, gap, 200.0), $sformatf("%s flag %0d at %0.0f: starts %0.0f ns after the last dominant bit, expected %0.0f", tag, i, fl[i].t, fl[i].gap, gap));
      chk(near(fl[i].width, 12000.0, 60.0), $sformatf("%s flag %0d: %0.0f ns dominant, expected 6 bits = 12000", tag, i, fl[i].width));
      if (fl[i].nxt != 0.0) begin
        if (i + 1 < fl.size() && fl[i].nxt == fl[i+1].gap) begin row++; chk(row <= 2, $sformatf("%s: %0d requested overload frames in a row", tag, row)); end
        else begin row = 1; chk(near(fl[i].nxt, 22000.0, 200.0), $sformatf("%s flag %0d: next SOF %0.0f ns after the flags, expected 8 + 3 bits = 22000", tag, i, fl[i].nxt)); end
      end
    end
  endtask
  task automatic ovl_case(input int ps2, input int m, input bit exp_ovl, input int ram);
    string tag; frame_t fr[16]; int k, n1, n2b, lost;
    tag = $sformatf("L ps2 %0d m %0d ram %0d", ps2, m, ram); n_full = 0;
    drain_all(); set_ps2(2, ps2, m, OPTS | 32'h1_0000); n_apb_write(2, R_RXSTS, 32'h1);
    for (int b = 0; b < 8; b++) begin fr[b] = mk_std(11'h100 + 11'(b), 4'd1, 1'b0); fr[8+b] = mk_std(11'h200 + 11'(b), 4'd1, 1'b0); put(0, b, fr[b]); put(1, b, fr[8+b]); end
    n_apb_write(0, R_TXB_DONE, 32'hFF); n_apb_write(1, R_TXB_DONE, 32'hFF);
    bus.mon.allow(1, "requested overload flags of N2"); n1 = bus.mon.n_ovl_bit[1]; n2b = bus.mon.n_ovl_bit[2];
    n2.ram_extra = ram; arm_now(); n_apb_write(0, R_REQ, 32'hFF); #20000; n_apb_write(1, R_REQ, 32'hFF);
    #4500000; n2.ram_extra = 0; #1000000; bus.mon.allow(0, "");
    rd(0, R_TXB_DONE, v); rd(1, R_TXB_DONE, c); chk(v[7:0] === 8'hFF && c[7:0] === 8'hFF, $sformatf("%s: frames not sent: done %h %h", tag, v, c));
    rd(2, R_RXSTS, c); k = 0; lost = 0;
    n_rx0_pop(2, got, w0, w1, w2, d);
    while (got) begin
      while (k < 16 && w0[28:0] !== fr[k].id29) begin k++; lost++; end
      chk(k < 16, $sformatf("%s: stored frame %h is not the next one", tag, w0));
      if (k < 16) check_rx(tag, fr[k], w0, w1, w2, d);
      k++; n_rx0_pop(2, got, w0, w1, w2, d);
    end
    lost += 16 - k;
    n1 = bus.mon.n_ovl_bit[1] - n1; n2b = bus.mon.n_ovl_bit[2] - n2b;
    $display("MEASURED %s: %0d overload flags of N2, %0d frames of 16 lost, ovr %b; monitor: %0d start in bit 1, %0d in bit 2", tag, fl.size(), lost, c[0], n1, n2b);
    foreach (fl[i]) if (i < 3) $display("     flag %0d: start %0.0f ns after the last dominant bit, width %0.0f, next edge %0.0f after the flags; Rx path full for %0.0f ns", i, fl[i].gap, fl[i].width, fl[i].nxt, fl[i].full);
    check_flags(tag, 16000.0);
    chk(n1 == fl.size() && n2b == 0, $sformatf("%s: the bus monitor sees %0d flags in intermission bit 1 and %0d in bit 2, N2 sent %0d", tag, n1, n2b, fl.size()));
    if (exp_ovl) begin
      chk(fl.size() >= (ram < 2000 ? 3 : 1), $sformatf("%s: only %0d overload flags with a full Rx path", tag, fl.size()));
      if (ram < 2000) chk(lost == 0 && c[0] === 1'b0, $sformatf("%s: %0d frames lost, ovr %b", tag, lost, c[0]));
    end else begin
      chk(fl.size() >= 1, {tag, ": no overload flag although the Rx path stays full"});
      foreach (fl[i]) chk(fl[i].full > 2000.0, $sformatf("%s flag %0d: the Rx path is full for %0.0f ns, expected more than one bit before the end of the frame", tag, i, fl[i].full));
      chk(lost > 0, {tag, ": set-up: no frame lost, the filling frame should cause no request"});
    end
    // HDS 10.7.7: the full flag is tested between the sample point and the transmit point, so the path may become free in the
    // PHASE_SEG2 before the flag; two CLK_CAN periods more for the output register and the pin
    foreach (fl[i]) begin
      if (fl[i].full < 0.0) $display("MEASURED %s flag %0d: the Rx path became free %0.0f ns before the flag", tag, i, -fl[i].full);
      chk(fl[i].full >= -25.0 * (ps2 * m + 2), $sformatf("%s flag %0d: overload requested with a Rx path that is free since %0.0f ns", tag, i, -fl[i].full));
    end
    chk(n_full > 0, {tag, ": set-up: the Rx path was not full"});
    chk(c[0] === (lost > 0), $sformatf("%s: %0d frames lost but ovr %b", tag, lost, c[0]));
    no_err(tag); drain_all(); next_frame(tag);
  endtask
  task automatic react(input int ps2, input bit all, input int k, input bit en);
    string tag; real tr;
    tag = $sformatf("V ps2 %0d%s bit %0d ovl_en %b", ps2, all ? " all nodes" : "", k, en);
    drain_all(); f = mk_std(11'h123, 4'd1, 1'b0); g = mk_std(11'h124, 4'd1, 1'b0); put(0, 0, f); put(0, 1, g);
    n_apb_write(0, R_TXB_DONE, 32'hFF); bus.mon.allow(1, "injected overload condition"); arm_now(); n_apb_write(0, R_REQ, 32'h3);
    @(posedge tx2); #500; tr = t_rise; #(tr + 14000.0 + 2000.0 * k - $realtime); inj_dom = 1; #2060; inj_dom = 0;
    #400000; bus.mon.allow(0, "");
    chk(fl.size() == 1, $sformatf("%s: %0d overload flags of N2, expected 1", tag, fl.size()));
    if (fl.size() > 0) $display("MEASURED %s: start %0.0f, width %0.0f, next SOF %0.0f", tag, fl[0].gap, fl[0].width, fl[0].nxt);
    check_flags(tag, 16000.0 + 2000.0 * k);
    chk(fl.size() > 0 && fl[0].nxt != 0.0, {tag, ": no frame after the overload frame"});
    rd(0, R_TXB_DONE, v); chk(v[1:0] === 2'b11, $sformatf("%s: done %h", tag, v));
    expect_rx(2, {tag, ": N2, first"}, f); expect_rx(2, {tag, ": N2, second"}, g); expect_rx_empty(2, tag);
    expect_rx(1, {tag, ": N1, first"}, f); expect_rx(1, {tag, ": N1, second"}, g); no_err(tag);
  endtask

  int offs[$];
  initial begin
    void'($value$plusargs("ONLY=%s", only));
    #3000;
    fork n_configure(0, OP, 2, 8'd0); n_configure(1, OP, 2, 8'd0); n_configure(2, OP, 2, 8'd0); bfm.configure(2); join
    #60000;
    case_begin("SET-UP", "position of the sample point of SOF");
    for (int i = 0; i < 6; i++) begin
      f = mk_std(11'h300 + 11'(i), 4'd1, 1'b0); #(1000 + 7*i); arm_now();
      if (i[0]) send_frame(0, 0, f, 16'h1); else begin bit bok; bsend(f); bfm.wait_done(1000000, bok); end
      #30000; if (i == 0) C_SMP = c_smp;
      chk(c_smp == C_SMP, $sformatf("sample point of SOF at clock %0d, before %0d", c_smp, C_SMP)); drain_all();
    end
    chk(C_SMP >= 70 && C_SMP <= 76, $sformatf("sample point at clock %0d: 70 tq + input synchronizer expected", C_SMP));
    $display("MEASURED sample point of SOF: clock %0d of N2 after the first clock with a dominant bus", C_SMP);
    case_end();

    if (sel("R")) begin
      case_begin("R", "INIT of a receiver around the SOF bit");
      for (int kind = 0; kind < 3; kind++) begin
        offs.delete();
        if (kind < 2) begin offs.push_back(-400); offs.push_back(-150); offs.push_back(-100); offs.push_back(-50); offs.push_back(-20); end
        for (int o = 0; o < 1600; o += (kind == 0 ? 100 : 400)) offs.push_back(o);
        for (int o = 1600; o < 1900; o += (kind == 0 ? 10 : 25)) offs.push_back(o);
        for (int o = 1900; o <= 3000; o += (kind == 0 ? 100 : 400)) offs.push_back(o);
        n_early = 0; n_late = 0; n_tie = 0;
        foreach (offs[i]) rx_point(kind, offs[i], 1'b0, (i * 11) % 25);
        $display("MEASURED R kind %0d: %0d points before the sample point, %0d after it, %0d in its clock", kind, n_early, n_late, n_tie);
        chk(n_early >= 8 && n_late >= 4, "coverage of both sides of the sample point");
      end
      case_end();
    end
    if (sel("Q")) begin
      case_begin("Q", "short INIT before the sample point of SOF");
      for (int o = 100; o <= 1600; o += 500) rx_point(0, o, 1'b1, o % 23);
      rx_point(1, 900, 1'b1, 3); case_end();
    end
    if (sel("T")) begin
      case_begin("T", "INIT of a transmitter around its SOF bit");
      for (int o = 0; o <= 3600; o += 60) tx_case(1'b1, o);
      $display("MEASURED T after the request: %0d points without a start, %0d with a started frame", n_not, n_sent);
      chk(n_not >= 5 && n_sent >= 5, $sformatf("coverage: %0d not started, %0d started", n_not, n_sent));
      for (int o = 0; o <= 2600; o += 100) tx_case(1'b0, o);
      case_end();
    end
    if (sel("P")) begin
      case_begin("P", "INIT with a pending frame in the SOF bit of another node");
      n_early = 0; n_late = 0; n_tie = 0;
      for (int o = 800; o < 1600; o += 100) join_point(o);
      for (int o = 1600; o < 1900; o += 20) join_point(o);
      for (int o = 1900; o <= 2600; o += 100) join_point(o);
      $display("MEASURED P: %0d points before the sample point, %0d after it, %0d in its clock", n_early, n_late, n_tie);
      chk(n_early >= 8 && n_late >= 8, "coverage of both sides of the sample point"); case_end();
    end
    if (sel("L")) begin
      case_begin("L", "requested overload frames and PHASE_SEG2");
      // ram 880: about 170 us for one element (19 words), so the delay of one or two overload frames saves every frame;
      // ram 4200: about 800 us, the path stays full and frames are lost also with overload frames
      for (int k = 0; k < 2; k++) begin
        int ram; ram = k ? 4200 : 880;
        ovl_case(10, 1, 1'b1, ram); ovl_case(4, 1, 1'b1, ram); ovl_case(3, 1, 1'b1, ram); ovl_case(2, 2, 1'b1, ram); ovl_case(2, 1, 1'b0, ram);
      end
      case_end();
    end
    if (sel("V")) begin
      case_begin("V", "required overload frames with PHASE_SEG2 = 2 CAN clocks");
      for (int a = 0; a < 3; a++) begin
        set_ps2(2, a == 0 ? 10 : 2, 1, OPTS);
        if (a == 2) begin set_ps2(0, 2, 1, OPTS); set_ps2(1, 2, 1, OPTS); end
        for (int k = 1; k <= 2; k++) react(a == 0 ? 10 : 2, a == 2, k, 1'b0);
        set_ps2(2, a == 0 ? 10 : 2, 1, OPTS | 32'h1_0000);
        for (int k = 1; k <= 2; k++) react(a == 0 ? 10 : 2, a == 2, k, 1'b1);
      end
      case_end();
    end
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #400000000; $display("TB FAIL watchdog in case %s", cur_case); $finish; end
endmodule

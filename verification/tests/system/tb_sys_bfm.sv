`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_sys_bfm (variants tb_sys_bfm5)
// Purpose   : check the controller against an independent reference node (can_bfm, ISO 11898-1:2024 model that is
//             not the DUT) instead of another copy of the same RTL, with the passive bus monitor always on.
// Priority  : high (closes the common-mode gap of the DUT-to-DUT system tests)
// Requirements: ISO 11898-1:2024 6.6.10 to 6.6.13 (frame coding), 6.6.17 (arbitration), 6.6.21 (error signalling,
//             F-16), 7.3 (bit timing and the bit rate switch)
// Configuration: three DUT nodes (fdoe, brse, nominal 500 kbit/s, data DATA_MBIT Mbit/s), the reference node on the
//             fourth bus port, bus delays BUS_D0..2 (0 ns here), node clocks +0.3 %, 0, -0.3 %.
// Flow and checks (each case names its checks):
//  B1 reference -> DUT: 40 random Classic/FD frames (base, extended, remote, every DLC, BRS 0/1) from the reference
//     encoder; every DUT stores each frame (identifier, XTD, RTR, FDF, BRS, DLC, data compared); the reference node
//     reports success; the monitor decodes each frame.
//  B2 DUT -> reference: node 0 sends 40 random frames; the reference receiver decodes each one and its fields equal
//     the request (an independent receiver of the DUT transmitter); nodes 1 and 2 store each frame.
//  B3 arbitration: node 1 occupies the bus; during its frame the reference node and node 0 request with different
//     identifiers (10 rounds); after the intermission the lower identifier is the next frame on the wire, both
//     frames complete, the reference node loses when its identifier is higher, every receiver stores both in order.
//  B4 an inverted data bit made by the reference transmitter (CRC error, or stuff error if the bit makes a run): every DUT
//     rejects the frame (no Rx element), increments REC, the monitor sees an error frame whose flag is at least 6
//     nominal bits and is not excused (only the coding violation of the reference frame is declared).
//  B5 stuff error in the FD data phase made by the reference transmitter: the DUTs flag at the nominal bit rate after
//     the sample point of the error (F-16, checked by the monitor), no Rx element.
//  B6 form error (dominant CRC delimiter) made by the reference transmitter: no Rx element, error frame.
//  B8 SOF in the third intermission bit by the reference node (early_sof) while node 0 has a frame pending: node 0
//     must take it as SOF, send its identifier from the next bit and win with the lower identifier (ISO 11898-1:2024
//     6.6.8; B3 checks 6.6.7.3). Runs after B3. Debug: +FROM_CASE=3 skips B1, B2;
//     +FROM_CASE=4 also skips B3.
//  B7 missing ACK: nodes 1 and 2 in bus monitoring mode and the reference node silent; node 0 sends: ACK error, TEC
//     of node 0 rises by 8 per attempt; then the reference node acknowledges and the frame completes.
// Oracle    : can_bfm (independent encoder/decoder), can_bus_monitor (passive), expected values from the test.
// Targeted defects: wrong CRC/stuff count/fixed stuff bits that a DUT receiver accepts symmetrically, error flags
//             at the data rate, missing ACK handling, arbitration on the wrong bits.
// Replay    : make system TB=tb_sys_bfm  (5 Mbit/s: TB=tb_sys_bfm5)
// Waveform  : not captured by this testcase (no dump instrumentation); the monitor log gives the decoded frames.
// ---------------------------------------------------------------------------------------------------------------
`ifndef TB_NAME
`define TB_NAME tb_sys_bfm
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define DATA_MBIT 2
`endif
module `TB_NAME;
  `include "sys_env.svh"
  localparam logic [31:0] OPTS = 32'h000000C0;      // fdoe, brse
  import can_iso_pkg::*;

  function automatic frame_t rnd_frame(input int k);
    frame_t f;
    int kind;
    kind = k % 5;
    f.xtd = (kind == 1 || kind == 3);
    f.fdf = (kind >= 2);
    f.id29 = f.xtd ? 29'($urandom) : {11'($urandom), 18'd0};
    f.rtr = (kind == 4 && !f.fdf) ? 1'b1 : 1'b0;
    if (kind == 0 && (k % 10 == 5)) f.rtr = 1'b1;
    f.brs = f.fdf ? 1'($urandom_range(0, 1)) : 1'b0;
    f.dlc = f.fdf ? 4'(k % 16) : 4'(k % 9);
    f.data = rand_data();
    if (k % 11 == 7) f.data = '0;
    if (k % 13 == 9) f.data = '1;
    return f;
  endfunction

  // change the operating mode of a running node: init, configuration change enable, new mode, leave init, then wait
  // for the bus integration (11 recessive bits, ISO 11898-1:2024 6.6.7.5)
  task automatic reopen(input int n, input logic [31:0] old_o, input logic [31:0] new_o);
    n_apb_write(n, 16'h10, old_o | 32'h3);
    n_apb_write(n, 16'h10, new_o | 32'h3);
    n_apb_write(n, 16'h10, new_o | 32'h1);
    n_apb_write(n, 16'h10, new_o);
    #30000;
  endtask

  // B3 diagnostics: falling edges of node 0 and of the reference node while the monitor is in IDLE, SOF or the
  // inter-frame space (the start of a frame); they show which contender started its SOF and when
  bit b3_dbg = 0;
  always @(negedge bus.tx0) if (b3_dbg && int'(bus.mon.mst) inside {1, 2, 5})
    $display("B3DBG node 0 falls at %0.1f ns, monitor state %0d", $realtime, int'(bus.mon.mst));
  always @(negedge bus.tx3) if (b3_dbg && int'(bus.mon.mst) inside {1, 2, 5})
    $display("B3DBG reference node falls at %0.1f ns, monitor state %0d", $realtime, int'(bus.mon.mst));

  // B3 diagnostics inside node 0: when its frame engine enters IDLE, when the Tx record is offered and accepted, and
  // when it starts a transmission (hierarchical probes, read only)
  logic b3_valid_d = 0, b3_idle_d = 0;
  always @(posedge n0.dut.u_bsp.i_clk_can) if (b3_dbg) begin
    if (n0.dut.u_bsp.i_tx_frame_valid_can && !b3_valid_d) $display("B3DBG node 0 Tx record offered at %0.1f ns", $realtime);
    if ((n0.dut.u_bsp.reg_fsm_bsp_current_state == 5'd1) && !b3_idle_d) $display("B3DBG node 0 frame engine enters IDLE at %0.1f ns", $realtime);
    if (n0.dut.u_bsp.w_tx_accept) $display("B3DBG node 0 Tx record accepted at %0.1f ns (state %0d)", $realtime, n0.dut.u_bsp.reg_fsm_bsp_current_state);
    if (n0.dut.u_bsp.w_tx_start) $display("B3DBG node 0 starts SOF at %0.1f ns", $realtime);
    if (n0.dut.u_bsp.w_tx_join) $display("B3DBG node 0 joins the SOF of another node at %0.1f ns (state %0d)", $realtime,
                                         n0.dut.u_bsp.reg_fsm_bsp_current_state);
    b3_valid_d <= n0.dut.u_bsp.i_tx_frame_valid_can;
    b3_idle_d <= (n0.dut.u_bsp.reg_fsm_bsp_current_state == 5'd1);
  end

  // Coverage of the join path (TBD-076, DEC-173): number of times node 0 took the SOF of another node as its own
  // (state INTERM = third intermission bit, ISO 6.6.8; state IDLE = first bit after a hard synchronization, 6.6.7.3).
  // B3 and B8 require that the path was used, so a pass cannot come from a timing where it never happens.
  int n_join0 = 0, n_join0_interm = 0, n_join0_idle = 0;
  always @(posedge n0.dut.u_bsp.i_clk_can) if (n0.dut.u_bsp.w_tx_join) begin
    n_join0++;
    if (n0.dut.u_bsp.reg_fsm_bsp_current_state == 5'd1) n_join0_idle++; else n_join0_interm++;
  end

  task automatic bfm_send(input frame_t f, input int flip, output bit ok);
    bfm.send(f.fdf, f.xtd, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, flip);
    bfm.wait_done(4000000, ok);
  endtask

  function automatic bit bfm_same(input frame_t f, input frame_rec_t r);
    int nb;
    if (r.xtd != f.xtd || r.id29 !== f.id29 || r.fdf != f.fdf || r.dlc !== f.dlc) return 0;
    if (!f.fdf && r.rtr != f.rtr) return 0;
    if (f.fdf && r.brs != f.brs) return 0;
    nb = (f.rtr && !f.fdf) ? 0 : dlc_bytes(f.dlc, f.fdf);
    for (int i = 0; i < nb; i++) if (r.data[8*i +: 8] !== f.data[8*i +: 8]) return 0;
    return 1;
  endfunction

  task automatic drain_bfm();
    bit got;
    frame_rec_t r;
    do bfm.pop_rx(got, r); while (got);
  endtask

  initial begin
    frame_t f, g;
    bit ok, ok2, got;
    int j0, j0i, j0m;
    frame_rec_t r;
    int tec, rec, rec0 [3], ef0, base;
    int from_case;
    void'($urandom(32'h0B0F));
    if (!$value$plusargs("FROM_CASE=%d", from_case)) from_case = 1;   // debug replay: +FROM_CASE=3 skips B1 and B2
    #2000;
    n_configure(0, OPTS, `DATA_MBIT, 8'd0);
    n_configure(1, OPTS, `DATA_MBIT, 8'd0);
    n_configure(2, OPTS, `DATA_MBIT, 8'd0);
    bfm.configure(`DATA_MBIT);
    #60000;

    if (from_case <= 1) begin
    case_begin("B1", "reference node -> DUTs, 40 random frames");
    for (int k = 0; k < 40; k++) begin
      f = rnd_frame(k);
      bfm_send(f, -1, ok);
      chk(ok, $sformatf("reference frame %0d not completed", k));
      #10000;
      for (int n = 0; n < 3; n++) expect_rx(n, $sformatf("B1 frame %0d node %0d", k, n), f);
    end
    case_end();
    end

    if (from_case <= 2) begin
    case_begin("B2", "DUT node 0 -> reference receiver, 40 random frames");
    drain_bfm();
    for (int k = 0; k < 40; k++) begin
      f = rnd_frame(k + 40);
      send_frame(0, k % 8, f, 16'(k));
      #10000;
      bfm.pop_rx(got, r);
      chk(got, $sformatf("B2 frame %0d: the reference node received nothing", k));
      if (got) chk(bfm_same(f, r), $sformatf("B2 frame %0d: reference decode id %h xtd %b rtr %b fdf %b brs %b dlc %0d differs from the request id %h",
                                             k, r.id29, r.xtd, r.rtr, r.fdf, r.brs, r.dlc, f.id29));
      expect_rx(1, $sformatf("B2 frame %0d node 1", k), f);
      expect_rx(2, $sformatf("B2 frame %0d node 2", k), f);
    end
    case_end();
    end

    if (from_case <= 3) begin
    case_begin("B3", "arbitration between the reference node and node 0");
    b3_dbg = 1;
    drain_bfm();
    j0 = n_join0; j0i = n_join0_idle; j0m = n_join0_interm;
    for (int k = 0; k < 10; k++) begin
      int nb0, lost0;
      frame_t h, w, l;
      f = rnd_frame(k); g = rnd_frame(k + 1); h = rnd_frame(k + 2);
      f.xtd = 0; g.xtd = 0; f.rtr = 0; g.rtr = 0;
      h.xtd = 0; h.rtr = 0; h.fdf = 0; h.dlc = 8; h.id29 = {11'h700, 18'd0};
      f.id29 = {11'h200 + 11'(k * 3), 18'd0};                 // reference node
      g.id29 = (k % 2) ? {11'h100 + 11'(k), 18'd0} : {11'h300 + 11'(k), 18'd0};   // node 0: lower in odd rounds
      w = (k % 2) ? g : f;
      l = (k % 2) ? f : g;
      // node 1 occupies the bus; both contenders request during its frame and start after its intermission
      n_put_tx(1, 2, h.id29, h.xtd, h.rtr, h.fdf, h.brs, h.dlc, h.data, 16'h0);
      n_tx_request(1, 32'd4);
      #60000;
      nb0 = bus.mon.rec_n;
      lost0 = bfm.n_arb_lost;
      n_put_tx(0, 0, g.id29, g.xtd, g.rtr, g.fdf, g.brs, g.dlc, g.data, 16'h0);
      fork
        begin n_tx_request(0, 32'd1); n_wait_tx_done(0, 0, 4000000, ok2); end
        bfm_send(f, -1, ok);
      join
      n_wait_tx_done(1, 2, 4000000, ok);
      chk(ok && ok2, $sformatf("B3 round %0d: reference/node 1 %b node 0 %b", k, ok, ok2));
      bus.mon.advance($realtime);
      if (bus.mon.rec_n >= nb0 + 3) begin
        chk(bus.mon.rec_q[nb0].id29 === h.id29, $sformatf("B3 round %0d: the frame of node 1 is not first", k));
        chk(bus.mon.rec_q[nb0 + 1].id29 === w.id29,
            $sformatf("B3 round %0d: second frame on the wire has id %h, the arbitration winner is %h", k, bus.mon.rec_q[nb0 + 1].id29, w.id29));
        chk(bus.mon.rec_q[nb0 + 2].id29 === l.id29, $sformatf("B3 round %0d: third frame is not the loser", k));
      end else chk(0, $sformatf("B3 round %0d: %0d frames on the wire", k, bus.mon.rec_n - nb0));
      if (k % 2) chk(bfm.n_arb_lost > lost0, $sformatf("B3 round %0d: the reference node did not lose arbitration", k));
      #10000;
      expect_rx(0, $sformatf("B3 round %0d node 0 frame of node 1", k), h);
      expect_rx(0, $sformatf("B3 round %0d node 0 reference frame", k), f);
      expect_rx_empty(0, $sformatf("B3 round %0d node 0", k));
      expect_rx(1, $sformatf("B3 round %0d node 1 winner", k), w);
      expect_rx(1, $sformatf("B3 round %0d node 1 loser", k), l);
      expect_rx(2, $sformatf("B3 round %0d node 2 frame of node 1", k), h);
      expect_rx(2, $sformatf("B3 round %0d node 2 winner", k), w);
      expect_rx(2, $sformatf("B3 round %0d node 2 loser", k), l);
      bfm.pop_rx(got, r);
      chk(got && bfm_same(h, r), $sformatf("B3 round %0d: the reference node did not receive the frame of node 1", k));
      bfm.pop_rx(got, r);
      chk(got && bfm_same(g, r), $sformatf("B3 round %0d: the reference node did not receive the frame of node 0", k));
    end
    $display("     B3 join path: node 0 joined %0d times (IDLE %0d, INTERM %0d) in 10 rounds",
             n_join0 - j0, n_join0_idle - j0i, n_join0_interm - j0m);
    chk(n_join0 > j0, "B3: node 0 never took the SOF of the reference node as its own; the join path was not exercised");
    b3_dbg = 0;
    case_end();
    end

    case_begin("B8", "SOF in the third intermission bit by the reference node while node 0 has a frame pending");
    // ISO 11898-1:2024 6.6.8: a node with a pending frame that samples a dominant bit at the third intermission bit
    // takes it as SOF and transmits its identifier from the next bit without becoming a receiver; node 0 has the lower
    // identifier and must win the arbitration
    drain_bfm();
    b3_dbg = 1;
    for (int k = 0; k < 4; k++) begin
      int nb0, lost0;
      frame_t h;
      f = rnd_frame(k + 20); g = rnd_frame(k + 21); h = rnd_frame(k + 22);
      f.xtd = 0; g.xtd = 0; f.rtr = 0; g.rtr = 0; h.xtd = 0; h.rtr = 0; h.fdf = 0; h.dlc = 8; h.id29 = {11'h700, 18'd0};
      f.id29 = {11'h280 + 11'(k), 18'd0};                     // reference node: higher identifier
      g.id29 = {11'h180 + 11'(k), 18'd0};                     // node 0: lower identifier, must win
      n_put_tx(1, 2, h.id29, h.xtd, h.rtr, h.fdf, h.brs, h.dlc, h.data, 16'h0);
      n_tx_request(1, 32'd4);
      #60000;
      nb0 = bus.mon.rec_n;
      lost0 = bfm.n_arb_lost;
      j0 = n_join0; j0m = n_join0_interm;
      bfm.early_sof = 1;
      n_put_tx(0, 0, g.id29, g.xtd, g.rtr, g.fdf, g.brs, g.dlc, g.data, 16'h0);
      fork
        begin n_tx_request(0, 32'd1); n_wait_tx_done(0, 0, 4000000, ok2); end
        bfm_send(f, -1, ok);
      join
      bfm.early_sof = 0;
      n_wait_tx_done(1, 2, 4000000, ok);
      bus.mon.advance($realtime);
      if (bus.mon.rec_n >= nb0 + 3)
        chk(bus.mon.rec_q[nb0 + 1].id29 === g.id29,
            $sformatf("B8 round %0d: second frame on the wire has id %h, node 0 (id %h) must win after an SOF in the third intermission bit",
                      k, bus.mon.rec_q[nb0 + 1].id29, g.id29));
      else chk(0, $sformatf("B8 round %0d: %0d frames on the wire", k, bus.mon.rec_n - nb0));
      chk(bfm.n_arb_lost > lost0, $sformatf("B8 round %0d: the reference node did not lose arbitration", k));
      chk(n_join0 == j0 + 1 && n_join0_interm == j0m + 1,
          $sformatf("B8 round %0d: node 0 joined %0d times (%0d at the third intermission bit), expected exactly 1 there",
                    k, n_join0 - j0, n_join0_interm - j0m));
      #10000;
      drain_bfm();
      for (int n = 0; n < 3; n++) begin                       // empty the Rx FIFOs for the next round
        logic gotn;
        logic [31:0] w0, w1, w2;
        logic [511:0] dd;
        do n_rx0_pop(n, gotn, w0, w1, w2, dd); while (gotn);
      end
    end
    b3_dbg = 0;
    case_end();

    case_begin("B4", "corrupted data bit (CRC or stuff error) made by the reference transmitter");
    for (int n = 0; n < 3; n++) begin n_ecnt(n, tec, rec); rec0[n] = rec; end
    ef0 = bus.mon.n_ef;
    bus.mon.allow(1, "B4: the reference node sends a frame with a wrong CRC on purpose");
    f = rnd_frame(2); f.fdf = 0; f.xtd = 0; f.rtr = 0; f.dlc = 8;
    bfm.max_tx_tries = 1;
    bfm.send(f.fdf, f.xtd, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, -1);
    begin
      // invert a data bit of the body and keep the CRC field of the original: a pure CRC error. The data bit is
      // replaced by a stuff-neutral pattern: invert bit 30 of the wire only when its neighbours differ from it.
      int p;
      p = 30;
      while (bfm.tw_stuff[p] || bfm.tw_stuff[p + 1] || bfm.tw[p - 1] == bfm.tw[p] || bfm.tw[p + 1] == bfm.tw[p]) p++;
      bfm.tw[p] = ~bfm.tw[p];
    end
    bfm.wait_done(4000000, ok);
    #60000;
    bus.mon.advance($realtime);
    bus.mon.allow(0, "end of B4");
    chk(!ok, "B4: the corrupted frame was reported as sent");
    chk(bus.mon.n_ef > ef0, "B4: no error frame on the wire");
    for (int n = 0; n < 3; n++) begin
      n_ecnt(n, tec, rec);
      chk(rec > rec0[n], $sformatf("B4: node %0d REC %0d did not rise from %0d", n, rec, rec0[n]));
      expect_rx_empty(n, $sformatf("B4 node %0d", n));
    end
    bfm.max_tx_tries = 16;
    case_end();

    case_begin("B5", "stuff error in the FD data phase made by the reference transmitter (F-16)");
    ef0 = bus.mon.n_ef;
    base = bus.mon.n_fail_flag;
    bus.mon.allow(1, "B5: the reference node inverts a stuff bit of the data field on purpose");
    f = rnd_frame(3); f.fdf = 1; f.brs = 1; f.xtd = 0; f.dlc = 15; f.data = '0;   // many stuff bits in the data field
    bfm.max_tx_tries = 1;
    bfm.send(f.fdf, f.xtd, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, -1);
    begin
      int p;
      p = bfm.stuff_index(60);
      chk(p > 0, "B5: no stuff bit in the data field");
      if (p > 0) bfm.tw[p] = ~bfm.tw[p];
    end
    bfm.wait_done(4000000, ok);
    #60000;
    bus.mon.advance($realtime);
    bus.mon.allow(0, "end of B5");
    chk(!ok, "B5: the corrupted frame was reported as sent");
    chk(bus.mon.n_ef > ef0, "B5: no error frame on the wire");
    chk(bus.mon.n_fail_flag == base, "B5: the monitor reported an error flag that is not 6 nominal bits");
    for (int n = 0; n < 3; n++) expect_rx_empty(n, $sformatf("B5 node %0d", n));
    bfm.max_tx_tries = 16;
    case_end();

    case_begin("B6", "form error (dominant CRC delimiter) made by the reference transmitter");
    ef0 = bus.mon.n_ef;
    bus.mon.allow(1, "B6: the reference node sends a dominant CRC delimiter on purpose");
    f = rnd_frame(4); f.fdf = 1; f.brs = 0; f.xtd = 1; f.dlc = 9;
    bfm.max_tx_tries = 1;
    bfm.send(f.fdf, f.xtd, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, -1);
    bfm.tw[bfm.tw.size() - 10] = 1'b0;
    bfm.wait_done(4000000, ok);
    #60000;
    bus.mon.advance($realtime);
    bus.mon.allow(0, "end of B6");
    chk(bus.mon.n_ef > ef0, "B6: no error frame on the wire");
    for (int n = 0; n < 3; n++) expect_rx_empty(n, $sformatf("B6 node %0d", n));
    bfm.max_tx_tries = 16;
    case_end();

    case_begin("B7", "missing ACK: only the reference node could acknowledge, and it is silent first");
    reopen(1, OPTS, OPTS | 32'h4);                           // bus monitoring mode: no ACK, no error flags
    reopen(2, OPTS, OPTS | 32'h4);
    bfm.ack_en = 0;
    n_ecnt(0, tec, rec);
    base = tec;
    ef0 = bus.mon.n_ackerr;
    f = rnd_frame(5); f.fdf = 1; f.brs = 1; f.xtd = 0; f.rtr = 0; f.dlc = 4;   // FD: no remote frame
    n_put_tx(0, 1, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h77);
    n_tx_request(0, 32'd2);
    #400000;                                                // a few attempts with ACK errors
    bus.mon.advance($realtime);
    n_ecnt(0, tec, rec);
    chk(bus.mon.n_ackerr >= ef0 + 2, $sformatf("B7: %0d ACK errors on the wire", bus.mon.n_ackerr - ef0));
    chk(tec >= base + 16, $sformatf("B7: node 0 TEC %0d did not rise by 8 per ACK error from %0d", tec, base));
    bfm.ack_en = 1;
    drain_bfm();
    n_wait_tx_done(0, 1, 4000000, ok);
    chk(ok, "B7: the frame did not complete after the reference node acknowledged");
    #10000;
    bfm.pop_rx(got, r);
    chk(got && bfm_same(f, r), "B7: the reference node did not receive the frame");
    case_end();

    #50000;
    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
endmodule

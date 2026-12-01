`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// Equal CAN clocks: the injection times are counted from the SOF of the frame.
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-09, SYS-C-11 and SYS-C-10 of section 15.5: errors with automatic retransmission, single shot and
// the ACK error. The bus-off tests (SYS-C-12, SYS-C-13) are in tb_sys_boff.
module tb_sys_err;
`include "sys_env.svh"
`include "sys_err_env.svh"

  frame_t f, f2;
  int tec0, tec1, rec10, rec11, rec20, rec21, tmp, fr0;
  logic [31:0] r;

  // One frame of N0 with one injected error and the automatic retransmission (SYS-C-09)
  task automatic case09(input string tag, input frame_t fr, input int kind, input real off, input bit with_ref,
                        input int lec_lo, input int lec_hi, input int tec_delta);
    real o;
    o = off;
    if (with_ref) begin      // a clean frame first: the position of the CRC delimiter comes from its ACK edge
      inj_kind = 0;
      fr0 = frames_on_bus();
      send_frame(0, 0, fr, 16'h0900);
      #40000;
      expect_rx(1, {tag, " ref N1"}, fr);
      expect_rx(2, {tag, " ref N2"}, fr);
      o = bus.edge_t[fr0][bus.edge_n[fr0] - 2] - bus.frame_start[fr0] - 1000.0 + off;
    end
    n_ecnt(0, tec0, tmp);
    n_ecnt(1, tmp, rec10);
    n_ecnt(2, tmp, rec20);
    fr0 = frames_on_bus();
    inj_done = 0;
    inj_off = o; inj_kind = kind; inj_left = 1;
    send_frame(0, 0, fr, 16'h0901);
    inj_kind = 0;
    #40000;
    n_ecnt(0, tec1, tmp);
    n_ecnt(1, tmp, rec11);
    n_ecnt(2, tmp, rec21);
    rd(0, R_LEC, r);
    $display("  %s: offset %0.0f ns, frames on bus %0d, injections %0d, TEC %0d -> %0d, REC N1 %0d -> %0d, REC N2 %0d -> %0d, lec %0d",
             tag, o, frames_on_bus() - fr0, inj_done, tec0, tec1, rec10, rec11, rec20, rec21, r[2:0]);
    chk(inj_done == 1, $sformatf("%s: %0d injections, expected 1", tag, inj_done));
    chk(frames_on_bus() - fr0 == 2, $sformatf("%s: %0d frames on the bus, expected the damaged one and the repeat", tag, frames_on_bus() - fr0));
    chk(tec1 - tec0 == tec_delta, $sformatf("%s: TEC changed by %0d, expected %0d", tag, tec1 - tec0, tec_delta));
    chk(rec11 == rec10, $sformatf("%s: REC of N1 %0d -> %0d, expected unchanged after +1 -1", tag, rec10, rec11));
    chk(rec21 == rec20, $sformatf("%s: REC of N2 %0d -> %0d, expected unchanged after +1 -1", tag, rec20, rec21));
    chk(r[2:0] >= lec_lo && r[2:0] <= lec_hi, $sformatf("%s: lec %0d, expected %0d to %0d", tag, r[2:0], lec_lo, lec_hi));
    expect_rx(1, {tag, " N1"}, fr);
    expect_rx(2, {tag, " N2"}, fr);
    expect_rx_empty(1, {tag, " N1 after"});
    expect_rx_empty(2, {tag, " N2 after"});
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    f = pat(11'h555, 4'd2);

    // ---- SYS-C-09: stuff error, bit error in the data field, CRC field and form error (delimiter)
    case_begin("SYS-C-09", "errors and automatic retransmission");
    case09("stuff error (stuff bit forced dominant)", pat(11'h000, 4'd1), 2, 5 * 2000.0 + 1000.0, 0, 1, 1, 0);   // ISO 8.1.4.2 c) exception 2: TEC unchanged
    case09("bit error in the data field", f, 3, 21 * 2000.0 + 1000.0, 0, 4, 5, 7);
    case09("error in the CRC field", f, 3, -6000.0, 1, 1, 6, 7);
    case09("form error (CRC delimiter forced dominant)", f, 2, 0.0, 1, 2, 5, 7);
    case_end();

    // ---- SYS-C-11: single shot
    case_begin("SYS-C-11", "single shot");
    reopen(0, OPTS, OPTS | 32'h400);                 // dar
    f2 = pat(11'h2AA, 4'd2);
    fr0 = frames_on_bus();
    inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = 1; inj_done = 0;
    n_put_tx(0, 0, f2.id29, f2.xtd, f2.rtr, f2.fdf, f2.brs, f2.dlc, f2.data, 16'h0B00);
    n_tx_request(0, 32'd1);
    #600000;
    inj_kind = 0;
    rd(0, R_TXB_FAIL, r);  chk(r[0] === 1'b1, $sformatf("txb_fail bit 0 = %b, expected 1", r[0]));
    rd(0, R_TXB_DONE, r);  chk(r[0] === 1'b0, "txb_done set although the frame was destroyed");
    chk(frames_on_bus() - fr0 == 1, $sformatf("%0d frames on the bus, expected only the destroyed one", frames_on_bus() - fr0));
    expect_rx_empty(1, "N1 after the destroyed frame"); expect_rx_empty(2, "N2 after the destroyed frame");
    n_apb_write(0, R_TXB_FAIL, 32'd1);
    rd(0, R_TXB_FAIL, r);  chk(r[0] === 1'b0, "txb_fail did not clear with a write of 1");
    f2 = pat(11'h2AB, 4'd2);
    send_frame(0, 0, f2, 16'h0B01);
    #30000;
    expect_rx(1, "next frame N1", f2); expect_rx(2, "next frame N2", f2);
    reopen(0, OPTS | 32'h400, OPTS);
    case_end();

    // ---- SYS-C-10: ACK error, N0 alone, then N1 returns
    case_begin("SYS-C-10", "ACK error and return of a second node");
    set_ctrl(1, OPTS | 32'h1);
    set_ctrl(2, OPTS | 32'h1);
    #20000;
    f2 = pat(11'h111, 4'd2);
    n_ecnt(0, tec0, tmp);
    fr0 = frames_on_bus();
    n_put_tx(0, 0, f2.id29, f2.xtd, f2.rtr, f2.fdf, f2.brs, f2.dlc, f2.data, 16'h0A00);
    n_tx_request(0, 32'd1);
    #1500000;
    n_ecnt(0, tec1, tmp);
    rd(0, R_LEC, r);
    $display("  alone: %0d frames, TEC %0d, lec %0d", frames_on_bus() - fr0, tec1, r[2:0]);
    chk(frames_on_bus() - fr0 >= 4, $sformatf("%0d attempts while alone, expected a continuing retransmission", frames_on_bus() - fr0));
    chk(tec1 - tec0 >= 32 && (tec1 - tec0) % 8 == 0, $sformatf("TEC %0d -> %0d after the ACK errors, expected +8 for each", tec0, tec1));
    chk(r[2:0] === 3'd3, $sformatf("lec %0d, expected 3 (ACK error)", r[2:0]));
    rd(0, R_TXB_DONE, r); chk(r[0] === 1'b0, "frame reported done without any acknowledge");
    set_ctrl(1, OPTS);                                // N1 returns
    begin
      logic ok;
      n_wait_tx_done(0, 0, 3000000, ok);
      chk(ok, "frame not sent after the return of N1");
    end
    #40000;
    n_ecnt(0, tec1, tmp);
    chk((tec1 - tec0) % 8 == 7, $sformatf("TEC %0d -> %0d after the success, expected +8k -1", tec0, tec1));
    expect_rx(1, "returned N1", f2);
    expect_rx_empty(1, "N1 after (frame delivered once)");
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #30000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

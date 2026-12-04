`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-23 of section 15.5 (arbitrating and merged windows of the time-triggered mode, REQ-TT-006, REQ-TT-009).
// Build with -DTT_EN_N=1. Same time base as tb_sys_tt (NTU = 2 us, reference identifier 0x001 from N0, basic cycle 402 NTU, 4 cycles).
//   N1 list: Tx_Trigger_Single buffer 0 at 100 (arbitrating window, event message 0x102), Tx_Trigger_Merged buffer 1 at 250 (0x104)
//            and Tx_Trigger_Single buffer 2 at 255 (0x105) form one merged window; Watch at 460.
//   N2 list: Tx_Trigger_Single buffer 0 at 100 (the same arbitrating window, event message 0x103); Watch at 460.
// Software requests the four event messages once, about 150 NTU after a reference message, that is after the arbitrating window of that
// cycle. Expected: cycle 1: only the merged window is left and carries the highest priority pending message 0x104; cycle 2: N1 wins the
// arbitrating window with 0x102 and N2 loses and does not retry in the same window, the merged window carries 0x105; cycle 3: N2 sends
// 0x103 alone. So the order is 0x104, 0x102, 0x105, 0x103; each message goes out once (a request is served once). A retry of 0x103 in
// the window of cycle 2 would put it before 0x105.
module tb_sys_ttw;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TRIG = 16'h70, R_TT_CFG = 16'h200, R_TT_REF = 16'h204, R_TT_TURN = 16'h208, R_TT_TURD = 16'h20C,
                          R_TT_MTX = 16'h210, R_TT_WD = 16'h214, R_TT_STS = 16'h218, R_TTB_PER = 16'h23C, R_TTB_MISS = 16'h240,
                          R_TTIRQ_RAW = 16'h250, R_TXB_REQ = 16'hA0;
  localparam int TRIG_BASE = 16'h380;
  localparam real NTU_NS = 2000.0;

  function automatic logic [31:0] trig(input int typ, input int msg, input int code, input int mark);
    return {3'(typ), 6'(msg), 7'(code), 16'(mark)};
  endfunction

  task automatic put_trig(input int n, input int idx, input logic [31:0] v);
    case (n)
      0: n0.mem[TRIG_BASE + idx] = v;
      1: n1.mem[TRIG_BASE + idx] = v;
      default: n2.mem[TRIG_BASE + idx] = v;
    endcase
  endtask

  task automatic start_tt(input int n, input bit master, input int ett, input int num);
    set_ctrl(n, OPTS | 32'h3);
    n_apb_write(n, R_TRIG, (32'(num) << 16) | TRIG_BASE);
    n_apb_write(n, R_TT_REF, 32'h0);
    n_apb_write(n, R_TT_TURN, 32'h0000FFE0);
    n_apb_write(n, R_TT_TURD, 32'd1638);
    n_apb_write(n, R_TT_MTX, (32'd20 << 12) | (32'd1 << 8) | ett);
    n_apb_write(n, R_TT_WD, 32'd0);
    n_apb_write(n, R_TTB_PER, 32'd0);
    n_apb_write(n, R_TT_CFG, (32'd4 << 14) | (32'd3 << 8) | (32'd1 << 3) | (master ? 32'd4 : 32'd0) | 32'd2);
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);
  endtask

  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got;
  int ids [0:63];
  int nid;
  real ref_t, off;
  int cyc;                  // basic cycles since the last reference message

  // Drain the Rx FIFO of N0 into ids[] (the order of the frames on the bus)
  task automatic drain0();
    nid = 0;
    do begin
      n_rx0_pop(0, got, w0, w1, w2, d);
      if (got && nid < 64) begin ids[nid] = int'(w0[28:18]); nid++; end
    end while (got);
  endtask

  initial begin
    #2000;
    // the reference messages are built by the time master from cfd_tt_ref / cfd_tt_mtx, not from a Tx element (REQ-TT-003):
    // ref_id 0 (cfd_tt_ref = 0), rdlc 1, 4 basic cycles (ccm 3); the scoreboard checks identifier, DLC and byte 0 (DEC-176)
    sb_declare_tt_ref(11'h000, 4'd1, 4, "TT reference messages of the time master");
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    case_begin("SYS-C-23", "arbitrating and merged windows");
    put_trig(0, 0, trig(0, 0, 0, 400));
    put_trig(1, 0, trig(2, 0, 0, 100));
    put_trig(1, 1, trig(3, 1, 0, 250));
    put_trig(1, 2, trig(2, 2, 0, 255));
    put_trig(1, 3, trig(4, 0, 0, 460));
    put_trig(2, 0, trig(2, 0, 0, 100));
    put_trig(2, 1, trig(4, 0, 0, 460));
    n1.put_tx(0, {11'h102, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h11, 16'h0102);
    n1.put_tx(1, {11'h104, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h44, 16'h0104);
    n1.put_tx(2, {11'h105, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h55, 16'h0105);
    n2.put_tx(0, {11'h103, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h33, 16'h0103);
    start_tt(0, 1'b1, 0, 1);
    start_tt(1, 1'b0, 12, 4);
    start_tt(2, 1'b0, 4, 2);
    // the third reference message puts the slaves in schedule; request the event messages after it
    #(3 * 402 * NTU_NS + 300000);
    n_apb_write(1, R_TXB_REQ, 32'h7);
    n_apb_write(2, R_TXB_REQ, 32'h1);
    #(6 * 402 * NTU_NS);

    drain0();
    $display("  frames seen by N0 (identifiers):");
    for (int i = 0; i < nid; i++) $display("    %0d: %h", i, ids[i]);
    begin
      int pos [4];
      int k;
      int seq [4];
      k = 0;
      for (int i = 0; i < nid; i++) if (ids[i] != 11'h001) begin if (k < 4) seq[k] = ids[i]; k++; end
      chk(k == 4, $sformatf("%0d event messages seen, expected 4 (each request is served once)", k));
      chk(k >= 4 && seq[0] == 11'h104 && seq[1] == 11'h102 && seq[2] == 11'h105 && seq[3] == 11'h103,
          $sformatf("order of the event messages %h %h %h %h, expected 104 102 105 103", seq[0], seq[1], seq[2], seq[3]));
    end
    rd(1, R_TXB_REQ, v); chk(v[2:0] == 3'd0, $sformatf("N1 request flags %h after the transmissions, expected 0", v));
    rd(2, R_TXB_REQ, v); chk(v[0] == 1'b0, $sformatf("N2 request flag %h after the transmission, expected 0", v));
    rd(1, R_TT_STS, v); $display("  N1 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N1 tt state %h", v));
    rd(2, R_TT_STS, v); $display("  N2 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N2 tt state %h", v));
    rd(1, R_TTIRQ_RAW, v); $display("  N1 ttirq_raw %h", v);
    rd(2, R_TTIRQ_RAW, v); $display("  N2 ttirq_raw %h", v);
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(40 * 402 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

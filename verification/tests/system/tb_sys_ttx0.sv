`timescale 1ns/1ps
// NOT IN THE REGRESSION (removed from verification/env/system_tests.txt on 2026-12-05): debug copy of tb_sys_ttb.sv with
// shortened waits and debug displays; its checks are not valid (triage 2026-12-04, group D). Run tb_sys_ttb instead.
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-28 of section 15.5 (backup time master, TBD-071, REQ-TT-003, section 10.13.6, WF-056).
// Build with -DTT_EN_N=1. Strictly time-triggered mode (tt_mode 2), NTU = 2 us, basic cycle 402 NTU.
//   N0: time master with master priority 0 (reference identifier 0x000), Tx_Ref_Trigger at 400, periodic message 0x100 at 100.
//   N1: backup master with master priority 1 (reference identifier 0x001, `refo` 0 = priority x 4 = 4 NTU), Tx_Ref_Trigger at 400, message 0x101 at 150.
//   N2: slave, Watch trigger at 480.
// Phase A: N0 is the current master (master_st 1), N1 is a backup (master_st 2) and sends no reference message while N0 does.
// Phase B: N0 stops (software puts it in INIT). N1 sends the reference message about `refo` NTU after its Tx_Ref_Trigger, becomes the current
//          master, the schedule goes on (messages 0x101), N2 stays in schedule and raises no `wtr`.
module tb_sys_ttx0;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TRIG = 16'h70, R_TT_CFG = 16'h200, R_TT_REF = 16'h204, R_TT_TURN = 16'h208, R_TT_TURD = 16'h20C,
                          R_TT_MTX = 16'h210, R_TT_WD = 16'h214, R_TT_STS = 16'h218, R_TTB_PER = 16'h23C, R_TT_GAP = 16'h238,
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

  task automatic start_tt(input int n, input bit master, input int prio, input int ett, input int num, input logic [31:0] per);
    set_ctrl(n, OPTS | 32'h3);
    n_apb_write(n, R_TRIG, (32'(num) << 16) | TRIG_BASE);
    n_apb_write(n, R_TT_REF, 32'h0);
    n_apb_write(n, R_TT_TURN, 32'h0000FFE0);
    n_apb_write(n, R_TT_TURD, 32'd1638);
    n_apb_write(n, R_TT_MTX, (32'd20 << 12) | (32'd1 << 8) | ett);
    n_apb_write(n, R_TT_WD, 32'd0);
    n_apb_write(n, R_TTB_PER, per);
    n_apb_write(n, R_TT_CFG, (32'd0 << 14) | (32'd3 << 8) | (32'(prio) << 3) | (master ? 32'd4 : 32'd0) | 32'd2);   // tt_mode 2, refo 0
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);
  endtask

  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got;
  int ids [0:63];
  int nig [0:63];
  int cc [0:63];
  int nid;
  int base = 0;            // bus frames drained so far (frame k of the bus is element k of the Rx FIFO of N2)
  real t_ref0, t_gap0, t_gap1;
  int gtimeout;

  // Drain N2 into ids[], nig[] (bit 7 of byte 0 of a reference), cc[] (cycle count of a reference)
  task automatic drain2(input string tag);
    nid = 0;
    do begin
      n_rx0_pop(2, got, w0, w1, w2, d);
      if (got && nid < 64) begin
        ids[nid] = int'(w0[28:18]);
        nig[nid] = d[7];
        cc[nid] = int'(d[5:0]);
        if (ids[nid] == 11'h001)
          $display("  %s %0d: reference, Next_is_Gap %0d, cycle count %0d, t = %0.1f NTU", tag, nid, d[7], d[5:0], (bus.frame_start[base + nid] - bus.frame_start[0]) / NTU_NS);
        else
          $display("  %s %0d: id %h, t = %0.1f NTU", tag, nid, ids[nid], (bus.frame_start[base + nid] - bus.frame_start[0]) / NTU_NS);
        nid++;
      end
    end while (got);
    base += nid;
  endtask

  int nref, np0, nnig;

  always @(n0.dut.w_init_can) $display("DBG3 %0t N0 init_can %b", $time, n0.dut.w_init_can);
  always @(n0.dut.u_bsp.reg_fsm_bsp_current_state) $display("DBG2 %0t N0 bsp state %0d tx0 %b bus %b", $time, n0.dut.u_bsp.reg_fsm_bsp_current_state, tx0, bus_level);
  always @(tx0) if ($time > 5600000000) $display("DBG4 %0t tx0 %b bus %b n0state %0d n1state %0d", $time, tx0, bus_level, n0.dut.u_bsp.reg_fsm_bsp_current_state, n1.dut.u_bsp.reg_fsm_bsp_current_state);
  initial begin #6000000000; $display("DBG5 %0t at 6 ms: tx0 %b bus %b n0state %0d n1state %0d n0init %b", $time, tx0, bus_level, n0.dut.u_bsp.reg_fsm_bsp_current_state, n1.dut.u_bsp.reg_fsm_bsp_current_state, n0.dut.w_init_can); end
  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    case_begin("SYS-C-28", "backup time master");
    put_trig(0, 0, trig(2, 0, 0, 100));
    put_trig(0, 1, trig(0, 0, 0, 400));
    put_trig(1, 0, trig(2, 0, 0, 150));
    put_trig(1, 1, trig(0, 0, 0, 400));
    put_trig(2, 0, trig(4, 0, 0, 480));
    n0.put_tx(0, {11'h100, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h11, 16'h0100);
    n1.put_tx(0, {11'h101, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h22, 16'h0101);
    start_tt(0, 1'b1, 0, 4, 2, 32'h1);
    start_tt(1, 1'b1, 1, 4, 2, 32'h1);
    start_tt(2, 1'b0, 0, 0, 1, 32'h0);
    n_apb_write(0, R_TXB_REQ, 32'h1);
    n_apb_write(1, R_TXB_REQ, 32'h1);

    // Phase A
    #(7 * 402 * NTU_NS);
    rd(0, R_TT_STS, v); $display("  N0 cfd_tt_sts %h", v);
    chk(v[3:2] == 2'd1, $sformatf("phase A: N0 master_st %0d, expected 1 (current time master)", v[3:2]));
    rd(1, R_TT_STS, v); $display("  N1 cfd_tt_sts %h", v);
    chk(v[3:2] == 2'd2, $sformatf("phase A: N1 master_st %0d, expected 2 (backup time master)", v[3:2]));
    drain2("A");
    begin
      int n0ref, n1ref;
      n0ref = 0; n1ref = 0;
      for (int i = 0; i < nid; i++) begin
        if (ids[i] == 11'h000) n0ref++;
        if (ids[i] == 11'h001) n1ref++;
      end
      chk(n0ref >= 5 && n1ref == 0, $sformatf("phase A: %0d reference messages of N0 and %0d of N1, expected at least 5 and 0", n0ref, n1ref));
    end
    rd(1, R_TTIRQ_RAW, v); $display("  N1 ttirq_raw %h", v);
    chk(v[6] == 1'b0, $sformatf("phase A: N1 ttirq_raw %h: no txu (the backup does not send)", v));
    rd(2, R_TT_STS, v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("phase A: N2 tt state %h in schedule", v));

    // Phase B: N0 stops
    #(5 * NTU_NS);
    set_ctrl(0, OPTS | 32'h1);
    #(6 * 402 * NTU_NS);
    drain2("B");
    begin
      int n1ref, n1msg;
      real tfirst, tprev1;
      n1ref = 0; n1msg = 0; tfirst = 0; tprev1 = 0;
      for (int i = 0; i < nid; i++) begin
        if (ids[i] == 11'h001) begin
          real tc;
          tc = (bus.frame_start[base - nid + i] - bus.frame_start[0]) / NTU_NS;
          if (n1ref == 0) tfirst = tc;
          if (n1ref == 1) $display("  first period of the new master %0.1f NTU", tc - tfirst);
          n1ref++;
        end
        if (ids[i] == 11'h101) n1msg++;
      end
      chk(n1ref >= 4, $sformatf("phase B: %0d reference messages of N1 after the stop of N0, expected at least 4", n1ref));
      chk(n1msg >= 3, $sformatf("phase B: %0d messages 0x101 after the takeover, expected at least 3", n1msg));
    end
    rd(1, R_TT_STS, v); $display("  N1 cfd_tt_sts %h", v);
    chk(v[3:2] == 2'd1, $sformatf("phase B: N1 master_st %0d, expected 1 (current master after the takeover)", v[3:2]));
    rd(2, R_TT_STS, v); $display("  N2 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("phase B: N2 tt state %h in schedule, no wtr", v));
    rd(2, R_TTIRQ_RAW, v); $display("  N2 ttirq_raw %h", v);
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(40 * 402 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

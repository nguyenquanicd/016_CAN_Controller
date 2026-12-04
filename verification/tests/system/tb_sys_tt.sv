`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-21 of section 15.5 (time-triggered operation, REQ-TT-002 to REQ-TT-006, TBD-033). Build with -DTT_EN_N=1
// (level 1, no global time). The NTU is the nominal bit time of 2 us (80 CAN clocks of 25 ns: numcfg 0xFFE0, denom 1638).
// N0 is the potential time master (tm_prio 1, reference identifier 0x001, DLC 1); basic cycle length = 400 + 1 NTU + 1 bit.
//   N0 list: Tx_Trigger_Single buffer 0 at 100, cycle code 0 (every cycle, periodic message 0x100); Tx_Ref_Trigger at 400.
//   N1 list: Tx_Trigger_Single buffer 1 at 200, cycle code 0000110 (every fourth cycle, count mod 4 = 2, periodic 0x101); Watch at 460.
//   N2 list: Watch at 460 (receiver only).
// The matrix has 4 basic cycles (ccm 3). N1 and N2 are time slaves: their first Watch trigger finds no message (iwt), they wait for
// the first reference message of N0.
module tb_sys_tt;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TRIG = 16'h70, R_TT_CFG = 16'h200, R_TT_REF = 16'h204, R_TT_TURN = 16'h208, R_TT_TURD = 16'h20C,
                          R_TT_MTX = 16'h210, R_TT_WD = 16'h214, R_TT_STS = 16'h218, R_TTB_PER = 16'h23C,
                          R_TTB_MISS = 16'h240, R_TTIRQ_RAW = 16'h250;
  localparam int TRIG_BASE = 16'h380;
  localparam real NTU_NS = 2000.0;

  // Element of the trigger list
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

  // Switch node n to the strictly time-triggered mode with its trigger list (number of elements num)
  task automatic start_tt(input int n, input bit master, input int ett, input int num, input logic [31:0] per);
    set_ctrl(n, OPTS | 32'h3);
    n_apb_write(n, R_TRIG, (32'(num) << 16) | TRIG_BASE);
    n_apb_write(n, R_TT_REF, 32'h0);                               // reference identifier 0x001 (prio in the low bits)
    n_apb_write(n, R_TT_TURN, 32'h0000FFE0);
    n_apb_write(n, R_TT_TURD, 32'd1638);
    n_apb_write(n, R_TT_MTX, (32'd20 << 12) | (32'd1 << 8) | ett);  // tew 20, rdlc 1
    n_apb_write(n, R_TT_WD, 32'd0);
    n_apb_write(n, R_TTB_PER, per);                                 // periodic buffers (protected: INIT and CCE)
    n_apb_write(n, R_TT_CFG, (32'd4 << 14) | (32'd3 << 8) | (32'd1 << 3) | (master ? 32'd4 : 32'd0) | 32'd2);
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);                                              // INIT falls: the trigger cache is loaded
  endtask

  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got;
  int ids [0:63];
  real tms [0:63];
  int nid;
  int cnt_ref, cnt_p0, cnt_p1;
  real ref_sof [0:15];
  int nref;


  localparam logic [15:0] R_SRST = 16'h7C;
  real per_ntu;            // measured reference period in NTU
  real last_ref_t;         // SOF time of the last reference message seen in case 1

  task automatic soft_reset(input int n);
    logic [31:0] r;
    n_apb_write(n, R_SRST, 32'h1);
    for (int k = 0; k < 400; k++) begin
      n_apb_read(n, R_SRST, r);
      if (!r[1] && !r[0]) break;
      #1000;
    end
  endtask

  // Wait until offset NTU after a future reference SOF (predicted from the measured period), then reset node n
  task automatic srst_at(input int n, input real offset_ntu, input bit in_frame_exp);
    real t_target;
    t_target = last_ref_t;
    while (t_target + offset_ntu * NTU_NS < $realtime + 20000.0) t_target += per_ntu * NTU_NS;
    #(t_target + offset_ntu * NTU_NS - $realtime);
    // bus.frame_start[bus.frame_count] is the start of the frame in flight while bus.in_frame is 1
    if (bus.in_frame)
      $display("  reset of N%0d: a frame is on the bus, %0.1f NTU after its SOF", n, ($realtime - bus.frame_start[bus.frame_count]) / NTU_NS);
    else
      $display("  reset of N%0d: the bus is idle, %0.1f NTU after the SOF of the last frame", n, ($realtime - bus.frame_start[bus.frame_count - 1]) / NTU_NS);
    chk(bus.in_frame == in_frame_exp, $sformatf("bus state at the reset: in frame %b, expected %b", bus.in_frame, in_frame_exp));
    soft_reset(n);
    last_ref_t = t_target;
  endtask

  // Drain N2 and count the frames: references, 0x100 and 0x101
  task automatic count_n2(output int nr, output int n0, output int n1);
    nr = 0; n0 = 0; n1 = 0;
    do begin
      n_rx0_pop(2, got, w0, w1, w2, d);
      if (got) begin
        if (w0[28:18] == 11'h001) nr++;
        if (w0[28:18] == 11'h100) n0++;
        if (w0[28:18] == 11'h101) n1++;
      end
    end while (got);
  endtask

  int r_a, r_b, r_c;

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

    case_begin("SYS-C-21", "strictly time-triggered start-up and schedule");
    // trigger lists
    put_trig(0, 0, trig(2, 0, 0, 100));
    put_trig(0, 1, trig(0, 0, 0, 400));
    put_trig(1, 0, trig(2, 1, 6, 200));
    put_trig(1, 1, trig(4, 0, 0, 460));
    put_trig(2, 0, trig(4, 0, 0, 460));
    // messages: periodic buffers and their data
    n0.put_tx(0, {11'h100, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd2, 512'h5AA5, 16'h0100);
    n1.put_tx(1, {11'h101, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd2, 512'h3CC3, 16'h0101);
    start_tt(0, 1'b1, 4, 2, 32'h1);
    start_tt(1, 1'b0, 1, 2, 32'h2);
    start_tt(2, 1'b0, 0, 1, 32'h0);
    n_apb_write(0, 16'hA0, 32'h1);                                  // request buffer 0 (periodic: stays set)
    n_apb_write(1, 16'hA0, 32'h2);
    // two matrix cycles: 8 basic cycles of 804 us after the first reference message
    #(10 * 402 * NTU_NS);

    rd(0, R_TT_STS, v); $display("  N0 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2, $sformatf("N0 sync_st %0d, expected 2 (in schedule)", v[1:0]));
    chk(v[10] == 1'b0 && v[12:11] == 2'd0, $sformatf("N0 tt_fail %b ttel %0d", v[10], v[12:11]));
    rd(1, R_TT_STS, v); $display("  N1 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2, $sformatf("N1 sync_st %0d, expected 2 (in schedule)", v[1:0]));
    chk(v[10] == 1'b0 && v[12:11] == 2'd0, $sformatf("N1 tt_fail %b ttel %0d", v[10], v[12:11]));
    rd(2, R_TT_STS, v); $display("  N2 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2, $sformatf("N2 sync_st %0d, expected 2 (in schedule)", v[1:0]));
    chk(v[10] == 1'b0 && v[12:11] == 2'd0, $sformatf("N2 tt_fail %b ttel %0d", v[10], v[12:11]));
    rd(0, R_TTB_MISS, v); $display("  N0 ttb_miss %h", v);
    rd(0, R_TTIRQ_RAW, v); $display("  N0 ttirq_raw %h", v);
    rd(1, R_TTIRQ_RAW, v); $display("  N1 ttirq_raw %h", v);
    rd(2, R_TTIRQ_RAW, v); $display("  N2 ttirq_raw %h", v);

    // frames seen by N2 in order
    nid = 0;
    do begin
      n_rx0_pop(2, got, w0, w1, w2, d);
      if (got && nid < 64) begin ids[nid] = int'(w0[28:18]); nid++; end
    end while (got);
    cnt_ref = 0; cnt_p0 = 0; cnt_p1 = 0;
    for (int i = 0; i < nid; i++) begin
      $display("  N2 rx %0d: id %h", i, ids[i]);
      if (ids[i] == 11'h001) cnt_ref++;
      if (ids[i] == 11'h100) cnt_p0++;
      if (ids[i] == 11'h101) cnt_p1++;
    end
    $display("  frames on the bus %0d: reference %0d, 0x100 %0d, 0x101 %0d", frames_on_bus(), cnt_ref, cnt_p0, cnt_p1);
    // timing against the bus monitor (frame k of the bus is element k of the Rx FIFO of N2)
    begin
      real last_ref, d, per_min, per_max, p0_min, p0_max, p1_min, p1_max;
      bit have_ref;
      have_ref = 0; per_min = 1.0e9; per_max = 0.0; p0_min = 1.0e9; p0_max = 0.0; p1_min = 1.0e9; p1_max = 0.0;
      for (int i = 0; i < nid; i++) begin
        if (ids[i] == 11'h001) begin
          if (have_ref) begin
            d = (bus.frame_start[i] - last_ref) / NTU_NS;
            if (d < per_min) per_min = d;
            if (d > per_max) per_max = d;
          end
          have_ref = 1; last_ref = bus.frame_start[i];
        end else if (have_ref) begin
          d = (bus.frame_start[i] - last_ref) / NTU_NS;
          if (ids[i] == 11'h100) begin if (d < p0_min) p0_min = d; if (d > p0_max) p0_max = d; end
          if (ids[i] == 11'h101) begin if (d < p1_min) p1_min = d; if (d > p1_max) p1_max = d; end
        end
      end
      per_ntu = 402.0;
      last_ref_t = last_ref;
      $display("  reference period %0.1f to %0.1f NTU; 0x100 at %0.1f to %0.1f NTU; 0x101 at %0.1f to %0.1f NTU after its reference", per_min, per_max, p0_min, p0_max, p1_min, p1_max);
      chk(per_min >= 401.0 && per_max <= 403.0, $sformatf("reference period %0.1f to %0.1f NTU, expected 402 (mark 400 + 1 NTU + 1 bit)", per_min, per_max));
      chk(p0_min >= 98.0 && p0_max <= 104.0, $sformatf("0x100 starts %0.1f to %0.1f NTU after the reference, expected its mark 100", p0_min, p0_max));
      chk(p1_min >= 198.0 && p1_max <= 204.0, $sformatf("0x101 starts %0.1f to %0.1f NTU after the reference, expected its mark 200", p1_min, p1_max));
    end
    chk(cnt_ref >= 8, $sformatf("reference messages %0d, expected at least 8", cnt_ref));
    chk(cnt_p0 == cnt_ref - 2, $sformatf("0x100 count %0d, expected the reference count %0d minus 2 (start-up cycles)", cnt_p0, cnt_ref));
    chk(cnt_p1 >= 1 && cnt_p1 * 4 <= cnt_ref + 4, $sformatf("0x101 count %0d (every fourth cycle) against %0d reference messages", cnt_p1, cnt_ref));
    case_end();

    case_begin("SYS-C-22", "soft reset of the time master while the schedule runs");
    count_n2(r_a, r_b, r_c);                                        // drain
    // (a) at 115 NTU after a reference (13 NTU after the SOF of 0x100): the message 0x100 is on the bus
    srst_at(0, 115.0, 1'b1);
    #(8 * 402 * NTU_NS);
    count_n2(r_a, r_b, r_c);
    $display("  after the reset inside 0x100: %0d reference, %0d 0x100, %0d 0x101", r_a, r_b, r_c);
    chk(r_a >= 7, $sformatf("reference messages after the reset %0d, expected at least 7", r_a));
    chk(r_b >= r_a - 1 && r_b <= r_a, $sformatf("0x100 count %0d against %0d reference messages: the periodic message continues", r_b, r_a));
    rd(0, R_TT_STS, v); $display("  N0 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0 && v[12:11] == 2'd0, $sformatf("N0 tt state after the reset %h: in schedule, no failure", v));
    rd(1, R_TT_STS, v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N1 tt state %h", v));
    // (b) at 99 NTU after a reference: the trigger descriptor is on its way to the Tx handler
    srst_at(0, 99.0, 1'b0);
    #(8 * 402 * NTU_NS);
    count_n2(r_a, r_b, r_c);
    $display("  after the reset before the trigger: %0d reference, %0d 0x100, %0d 0x101", r_a, r_b, r_c);
    chk(r_a >= 7, $sformatf("reference messages after the second reset %0d, expected at least 7", r_a));
    chk(r_b >= r_a - 2 && r_b <= r_a, $sformatf("0x100 count %0d against %0d reference messages", r_b, r_a));
    rd(0, R_TT_STS, v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0 && v[12:11] == 2'd0, $sformatf("N0 tt state after the second reset %h", v));
    rd(0, R_TTB_MISS, v); $display("  N0 ttb_miss %h", v);
    rd(0, R_TTIRQ_RAW, v); $display("  N0 ttirq_raw %h", v);
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(60 * 402 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

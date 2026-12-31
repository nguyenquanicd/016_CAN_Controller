`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.475
`define CAN_HALF_N2 12.525
`ifndef NTU_NUMCFG
`define NTU_NUMCFG 30464
`endif
`ifndef NTU_DENOM
`define NTU_DENOM 6000
`endif
`ifndef NTU_LDSDL
`define NTU_LDSDL 3
`endif
// System test SYS-C-43 (BUG-608, TEST-054; REQ-TT-005, REQ-TT-012, REQ-TT-013, REQ-TT-017): level 2 with a time master and
// two time slaves. Build with -DTT_EN_N=1 -DTT_L2_EN_N=1 -DTT_EXTSYNC_EN_N=1.
// NTU = 16 CAN clocks = 400 ns (NumCfg 96000 / DenomCfg 6000), one bit = 5 NTU, 4 basic cycles of 5000 NTU (2 ms).
//   N0 time master, exact clock:  buffer 0 (0x100) at 1000, Tx_Ref_Trigger at 5000.
//   N1 slave, CLK_CAN +2000 ppm:  buffer 1 (0x101) at 2500, Watch at 5500; SDL 256: the drift (192 counts) is compensated.
//   N2 slave, CLK_CAN -2000 ppm:  Watch at 5500; SDL 32: the drift is above the limit, so N2 raises gte and is not compensated.
// Large divider (BUG-620): -DNTU_NUMCFG=65504 -DNTU_DENOM=8190 -DNTU_LDSDL=4, NumCfg 131040: the N1 drift is 262 counts, SDL 512.
// N2 is the control of the measurement: it shows the 10 NTU per basic cycle that N1 must remove.
// Phase A: schedule, reference data, drift of the global time inside a basic cycle. Phase B: sgt at the master: one reference
// message with Disc = 1, dis and direct phase alignment in the slaves, gtw at the wrap, compensation of N1 active again.
// Phase C: sgt while the accepted reference message waits for its SOF: mark and Disc bit change together (BUG-660).
module tb_sys_ttl2;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TRIG = 16'h70, R_TT_CFG = 16'h200, R_TT_REF = 16'h204, R_TT_TURN = 16'h208, R_TT_TURD = 16'h20C,
                          R_TT_MTX = 16'h210, R_TT_WD = 16'h214, R_TT_STS = 16'h218, R_TT_GTIME = 16'h220, R_TT_CLK = 16'h230,
                          R_TT_GPRE = 16'h234, R_TTB_PER = 16'h23C, R_TTB_MISS = 16'h240, R_TTIRQ_RAW = 16'h250;
  localparam int  TRIG_BASE = 16'h380;
  localparam real NTU_NS    = 400.0;
  localparam int  EV_GTE = 7, EV_DIS = 8, EV_GTW = 9;

  function automatic logic [31:0] trig(input int typ, input int msg, input int code, input int mark);
    return {3'(typ), 6'(msg), 7'(code), 16'(mark)};
  endfunction

  task automatic start_tt(input int n, input bit master, input int ett, input int num, input logic [31:0] per, input int ldsdl);
    set_ctrl(n, OPTS | 32'h3);
`ifdef SAF_MASK_N
    // Build with -DSAF_MASK_N=128: the signature of the frame data is checked during the whole test (BUG-660), report only.
    // The enable can be written only while the configuration is open.
    // Bit 7 of the mask: signature check, bit 12: lockstep.
    n_apb_write(n, 16'h318, 32'h0);
    n_apb_write(n, 16'h300, (((`SAF_MASK_N >> 7) & 1) << 4) | (((`SAF_MASK_N >> 12) & 1) << 10));
`endif
    n_apb_write(n, R_TRIG, (32'(num) << 16) | TRIG_BASE);
    n_apb_write(n, R_TT_REF, 32'h0);
    n_apb_write(n, R_TT_TURN, 32'(`NTU_NUMCFG));
    n_apb_write(n, R_TT_TURD, (32'(ldsdl) << 14) | 32'(`NTU_DENOM));
    n_apb_write(n, R_TT_MTX, (32'd100 << 12) | (32'd4 << 8) | ett);  // tew 100, rdlc 4 (minimum of level 2)
    n_apb_write(n, R_TT_WD, 32'd0);
    n_apb_write(n, R_TTB_PER, per);
    n_apb_write(n, R_TT_CFG, (32'd4 << 14) | (32'd3 << 8) | (32'd1 << 3) | (master ? 32'd4 : 32'd0) | 32'd2);
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);
  endtask

  // Global time of N1 and N2 relative to N0, read through the APB of the three nodes at the same moment
  task automatic gt_diff(output int d1, output int d2, output logic [15:0] g0);
    logic [31:0] a, b, c;
    fork
      n_apb_read(0, R_TT_GTIME, a);
      n_apb_read(1, R_TT_GTIME, b);
      n_apb_read(2, R_TT_GTIME, c);
    join
    g0 = a[15:0];
    d1 = int'($signed(16'(b[15:0] - a[15:0])));
    d2 = int'($signed(16'(c[15:0] - a[15:0])));
  endtask

  int e1, e2, l1, l2, c1, c2;                     // early and late difference, change inside the cycle
  logic [15:0] g_early, g_late;
  logic [31:0] clk1, clk2;
  // One basic cycle: difference 600 NTU after the end of the reference message and 3900 NTU later; qcs/qgtp in the middle
  task automatic measure_cycle(input string what);
    @(posedge n0.o_tt_sync_mark);
    #(600 * NTU_NS);
    gt_diff(e1, e2, g_early);
    rd(1, R_TT_CLK, clk1);
    rd(2, R_TT_CLK, clk2);
    #(3900 * NTU_NS);
    gt_diff(l1, l2, g_late);
    c1 = l1 - e1; c2 = l2 - e2;
    $display("  %s: N1-N0 %0d to %0d NTU, N2-N0 %0d to %0d NTU, qcs N1 %b N2 %b, qgtp N1 %b N2 %b",
             what, e1, l1, e2, l2, clk1[4], clk2[4], clk1[5], clk2[5]);
  endtask

  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got;
  // reference messages seen by N2: Master_Ref_Mark, Disc, count and SOF time
  int nref = 0, nrx = 0, n100 = 0, n101 = 0, ndisc = 0, nframe = 0;
  logic [15:0] r_mark [0:63];
  logic [5:0]  r_cnt [0:63];
  logic        r_disc [0:63];
  real         r_sof [0:63];
  task automatic drain_n2();
    do begin
      n_rx0_pop(2, got, w0, w1, w2, d);
      if (got) begin
        if (w0[28:18] == 11'h001 && nref < 64) begin
          r_mark[nref] = d[31:16]; r_cnt[nref] = d[5:0]; r_disc[nref] = d[8]; r_sof[nref] = bus.frame_start[nframe];
          if (d[8]) ndisc++;
          nref++;
        end
        if (w0[28:18] == 11'h100) n100++;
        if (w0[28:18] == 11'h101) n101++;
        nframe++;
      end
    end while (got);
    // N2 has 16 FIFO elements: a lost frame would shift the SOF time of every later frame
    chk(nframe == bus.frame_count, $sformatf("N2 delivered %0d frames, the bus carried %0d", nframe, bus.frame_count));
  endtask

  int nref_a;
  logic sgt_before_sof;
  real per, dm;

  initial begin
    #2000;
    sb_declare_tt_ref_l2(11'h000, 4'd4, 4, "level-2 TT reference messages of the time master");
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    case_begin("SYS-C-43A", "level 2: global time and drift compensation of a master and two slaves");
    n0.mem[TRIG_BASE]     = trig(2, 0, 0, 1000);
    n0.mem[TRIG_BASE + 1] = trig(0, 0, 0, 5000);
    n1.mem[TRIG_BASE]     = trig(2, 1, 0, 2500);
    n1.mem[TRIG_BASE + 1] = trig(4, 0, 0, 5500);
    n2.mem[TRIG_BASE]     = trig(4, 0, 0, 5500);
    n0.put_tx(0, {11'h100, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd2, 512'h5AA5, 16'h0100);
    n1.put_tx(1, {11'h101, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd2, 512'h3CC3, 16'h0101);
    start_tt(1, 1'b0, 4, 2, 32'h2, `NTU_LDSDL);
    start_tt(2, 1'b0, 0, 1, 32'h0, 0);
    start_tt(0, 1'b1, 4, 2, 32'h1, 0);
    n_apb_write(0, 16'hA0, 32'h1);
    n_apb_write(1, 16'hA0, 32'h2);

    // BUG-660: the mark in every reference message is the global time of the master at the SOF sample of that message
    fork
      repeat (4) begin
        @(posedge n1.o_tt_sync_mark);
        #1000;
        chk(n1.dut.gen_tt.u_tt.reg_prev_master_mark ===
            16'(n0.dut.gen_tt.u_tt.reg_sync_mark + n0.dut.gen_tt.u_tt.reg_global_offset),
            $sformatf("Master_Ref_Mark %0d, global time of N0 at its SOF sample %0d", n1.dut.gen_tt.u_tt.reg_prev_master_mark,
                      16'(n0.dut.gen_tt.u_tt.reg_sync_mark + n0.dut.gen_tt.u_tt.reg_global_offset)));
      end
    join_none
    repeat (4) @(posedge n0.o_tt_sync_mark);                         // start-up and two compensated reference messages
    for (int k = 0; k < 2; k++) begin
      measure_cycle($sformatf("cycle %0d", k));
      chk(clk1[4] === 1'b1, "N1: qcs = 1 (drift compensation active)");
      chk(clk1[5] === 1'b1 && clk2[5] === 1'b1, "N1 and N2: qgtp = 1 (global time phase valid)");
      chk(c1 >= -3 && c1 <= 3, $sformatf("N1 (compensated) drifts %0d NTU in 3900 NTU, limit 3", c1));
      chk(l1 >= -12 && l1 <= 12, $sformatf("N1 global time differs %0d NTU from the master, limit 12", l1));
      chk(clk2[4] === 1'b0, "N2: qcs = 0 (drift above SDL)");
      chk(c2 <= -5 && c2 >= -11, $sformatf("N2 (not compensated) drifts %0d NTU in 3900 NTU, expected about -8", c2));
    end
    for (int n = 0; n < 3; n++) begin
      rd(n, R_TT_STS, v);
      chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N%0d cfd_tt_sts %h: in schedule, no tt_fail", n, v));
      chk(v[3:2] == ((n == 0) ? 2'd1 : v[3:2]) && (n == 0 || v[3:2] != 2'd1), $sformatf("N%0d master_st %0d", n, v[3:2]));
      rd(n, R_TTB_MISS, v);
      chk(v == 32'd0, $sformatf("N%0d cfd_ttb_miss %h", n, v));
    end
    rd(1, R_TTIRQ_RAW, v);
    chk(v[EV_GTE] == 1'b0 && v[EV_DIS] == 1'b0, $sformatf("N1 ttirq_raw %h: no gte, no dis", v));
    rd(2, R_TTIRQ_RAW, v);
    chk(v[EV_GTE] == 1'b1 && v[EV_DIS] == 1'b0, $sformatf("N2 ttirq_raw %h: gte, no dis", v));
    drain_n2();
    chk(nref >= 5 && ndisc == 0, $sformatf("%0d reference messages, %0d with Disc before sgt", nref, ndisc));
    for (int i = 1; i < nref; i++) begin
      per = (r_sof[i] - r_sof[i-1]) / NTU_NS;
      dm  = real'(16'(r_mark[i] - r_mark[i-1]));
      chk(per >= 4999.0 && per <= 5011.0, $sformatf("reference %0d period %0.1f NTU, expected 5000 to 5011", i, per));
      // the mark is the global time at the SOF sample (HDS 10.13.5): only the rounding of the two marks is left
      chk(dm - per <= 2.0 && per - dm <= 2.0, $sformatf("reference %0d: Master_Ref_Mark step %0.0f, bus period %0.1f NTU", i, dm, per));
      chk(r_cnt[i] == ((r_cnt[i-1] + 6'd1) & 6'd3), $sformatf("reference %0d: Cycle_Count %0d after %0d", i, r_cnt[i], r_cnt[i-1]));
    end
    chk(n100 >= nref - 2 && n101 >= nref - 3, $sformatf("0x100 %0d and 0x101 %0d frames in %0d basic cycles", n100, n101, nref));
    case_end();

    case_begin("SYS-C-43B", "level 2: global time preset (sgt), Disc bit, wrap");
    for (int n = 0; n < 3; n++) n_apb_write(n, R_TTIRQ_RAW, 32'hFFFF);
    nref_a = nref;
    @(posedge n0.o_tt_sync_mark);
    #(2000 * NTU_NS);
    n_apb_write(0, R_TT_GPRE, 32'hC000);
    n_apb_write(0, R_TT_CLK, 32'h8);
    #(20 * NTU_NS);
    gt_diff(e1, e2, g_early);
    chk(g_early >= 16'hC000 && g_early <= 16'hC040, $sformatf("N0 global time %h after sgt with gt_pre C000", g_early));
    chk(e1 < -1000 || e1 > 1000, $sformatf("N1 keeps its global time until the next reference (difference %0d)", e1));
    rd(0, R_TT_CLK, v);
    chk(v[3] == 1'b0, "sgt cleared by hardware");
    measure_cycle("cycle after Disc");
    chk(e1 >= -12 && e1 <= 12, $sformatf("N1 aligned directly by the Disc reference (difference %0d)", e1));
    chk(e2 >= -12 && e2 <= 12, $sformatf("N2 aligned directly by the Disc reference (difference %0d)", e2));
    for (int n = 1; n < 3; n++) begin
      rd(n, R_TTIRQ_RAW, v);
      chk(v[EV_DIS] == 1'b1, $sformatf("N%0d ttirq_raw %h: dis", n, v));
    end
    drain_n2();
    repeat (3) @(posedge n0.o_tt_sync_mark);
    measure_cycle("after the wrap");
    chk(clk1[4] === 1'b1, "N1: qcs = 1 again");
    chk(c1 >= -3 && c1 <= 3, $sformatf("N1 drifts %0d NTU in 3900 NTU, limit 3", c1));
    chk(l1 >= -12 && l1 <= 12, $sformatf("N1 global time differs %0d NTU from the master, limit 12", l1));
    for (int n = 0; n < 3; n++) begin
      rd(n, R_TTIRQ_RAW, v);
      chk(v[EV_GTW] == 1'b1, $sformatf("N%0d ttirq_raw %h: gtw", n, v));
      rd(n, R_TT_STS, v);
      chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N%0d cfd_tt_sts %h: in schedule, no tt_fail", n, v));
    end
    drain_n2();
    chk(ndisc == 1, $sformatf("%0d reference messages with Disc = 1, expected exactly 1", ndisc));
`ifdef SAF_MASK_N
    for (int n = 0; n < 3; n++) begin
      rd(n, 16'h300, v);
      chk({v[10], v[4]} === {1'((`SAF_MASK_N >> 12) & 1), 1'((`SAF_MASK_N >> 7) & 1)},
          $sformatf("N%0d check enables read %h, not as written", n, v));
      rd(n, 16'h30C, v);
      chk(v[7] === 1'b0, $sformatf("N%0d e2e_err is %b in a clean run, expected 0", n, v[7]));
      chk(v[12] === 1'b0, $sformatf("N%0d dup_cmp is %b in a clean run, expected 0", n, v[12]));
    end
`endif
    chk(nref - nref_a >= 5, $sformatf("%0d reference messages in phase B", nref - nref_a));
    case_end();

    // The offset of the global time may change between the acceptance of the reference message and its SOF. Master_Ref_Mark and
    // Disc_Bit describe the same moment: a mark with the new offset has Disc = 1, otherwise the slaves take the step for a drift.
    case_begin("SYS-C-43C", "level 2: sgt between the acceptance of a reference message and its SOF (BUG-660)");
    for (int n = 0; n < 3; n++) n_apb_write(n, R_TTIRQ_RAW, 32'hFFFF);
    nref_a = nref;
    ndisc = 0;
    n_apb_write(0, R_TT_GPRE, 32'h4000);
    @(posedge n0.dut.w_tt_ref_frame_valid_can);
    sgt_before_sof = 1'b0;
    fork
      n_apb_write(0, R_TT_CLK, 32'h8);
      begin : see_order
        @(posedge n0.dut.gen_tt.u_tt.i_tt_sgt_cmd_can or posedge n0.dut.gen_tt.u_tt.i_sof_sample_can);
        sgt_before_sof = n0.dut.gen_tt.u_tt.i_tt_sgt_cmd_can & ~n0.dut.gen_tt.u_tt.i_sof_sample_can;
      end
    join
    chk(sgt_before_sof, "sgt reached the time unit between the acceptance and the SOF");
    measure_cycle("cycle after the late sgt");
    chk(e1 >= -12 && e1 <= 12, $sformatf("N1 aligned by the reference message with the new time (difference %0d)", e1));
    chk(e2 >= -12 && e2 <= 12, $sformatf("N2 aligned by the reference message with the new time (difference %0d)", e2));
    chk(clk1[4] === 1'b0, "N1: qcs = 0 in the cycle after a discontinuity");
    rd(1, R_TTIRQ_RAW, v);
    chk(v[EV_DIS] == 1'b1 && v[EV_GTE] == 1'b0, $sformatf("N1 ttirq_raw %h: dis, no gte", v));
    drain_n2();
    repeat (3) @(posedge n0.o_tt_sync_mark);
    #(600 * NTU_NS);
    rd(1, R_TTIRQ_RAW, v);
    chk(v[EV_GTE] == 1'b0, $sformatf("N1 ttirq_raw %h: no gte after three more reference messages", v));
    drain_n2();
    chk(nref - nref_a >= 4, $sformatf("%0d reference messages in phase C", nref - nref_a));
    chk(ndisc == 1, $sformatf("%0d reference messages with Disc = 1 after one sgt, expected exactly 1", ndisc));
    for (int i = nref_a; i < nref; i++) begin
      per = (r_sof[i] - r_sof[i-1]) / NTU_NS;
      dm  = real'(16'(r_mark[i] - r_mark[i-1]));
      chk((dm - per <= 2.0 && per - dm <= 2.0) == (r_disc[i] === 1'b0),
          $sformatf("reference %0d: mark step %0.0f, bus period %0.1f NTU, Disc %b", i, dm, per, r_disc[i]));
    end
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(40 * 5010 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

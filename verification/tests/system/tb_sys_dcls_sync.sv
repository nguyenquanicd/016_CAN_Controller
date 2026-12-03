`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// Equal CAN clocks: the error injection times are counted from the SOF of the frame.
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-39 of section 15.5 (dual-core lockstep and the receive level synchronizer, DEC-169, TBD-060).
// Build with -DSAF_MASK_N=4096 (bit 12: DUP).
// Basic rule of the lockstep: the duplicated blocks hold no synchronizer; the synchronizer of the receive level (u_canfd_sync_bit_rx in
// m_canfd_top) is outside, and its one synchronized level feeds the main core and, delayed, the shadow core.
//   C1  classic and FD frames in both directions: no flag, no clock with a difference (the compare sees no false difference)
//   D6  the second flop of that synchronizer flips for one clock: NO flag. The fault is a wrong input of both cores, not a difference between
//       them (a limit of the lockstep that is recorded in DEC-169); the cores stay equal, so a later clean frame also gives no flag.
//   C2  a clean frame after D6: received correctly or the error counters equal; no flag, no clock with a difference.
module tb_sys_dcls_sync;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318;
  localparam int FLG = 12;
  localparam logic [31:0] FO = OPTS | 32'h000000C0;   // fdoe and brse
  logic [31:0] v0, v1;
  frame_t f;
  logic got;
  logic [31:0] pw0, pw1, pw2;
  logic [511:0] pd;
  int lat;

  task automatic flags(output logic [31:0] a, output logic [31:0] b);
    rd(0, R_SAF_STS, a);
    rd(1, R_SAF_STS, b);
  endtask
  task automatic clear_flags();
    n_apb_write(0, R_SAF_STS, 32'h1000);
    n_apb_write(1, R_SAF_STS, 32'h1000);
    #2000;
  endtask
  task automatic flush_rx(input int n);
    n_rx0_pop(n, got, pw0, pw1, pw2, pd);
    n_rx0_pop(n, got, pw0, pw1, pw2, pd);
  endtask
  task automatic wait_flag0(output int clocks);
    clocks = 0;
    while (clocks < 40 && n0.dut.w_cfd_saf_sts_dup_cmp !== 1'b1) begin
      @(posedge n0.dut.i_clk_can);
      clocks++;
    end
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, FO, 2, 8'd0);
      n_configure(1, FO, 2, 8'd0);
      n_configure(2, FO, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-39", "dual-core lockstep, receive pin synchronizer");

    // ---- enable the check in N0 and N1, reaction on report only
    set_ctrl(0, FO | 32'h3);
    set_ctrl(1, FO | 32'h3);
    n_apb_write(0, R_SAF_RCT, 32'd0);
    n_apb_write(1, R_SAF_RCT, 32'd0);
    n_apb_write(0, R_SAF_CTRL, 32'h400);
    n_apb_write(1, R_SAF_CTRL, 32'h400);
    set_ctrl(0, FO | 32'h1);
    set_ctrl(1, FO | 32'h1);
    set_ctrl(0, FO);
    set_ctrl(1, FO);
    #60000;

    // ---- C1: clean runs in both directions (classic and FD)
    f = mk_std(11'h140, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0001);
    #20000;
    expect_rx(1, "N1 (classic)", f);
    f = mk_fd(11'h141, 4'd15, 1'b1);
    send_frame(0, 1, f, 16'h0002);
    #20000;
    expect_rx(1, "N1 (FD 64 bytes)", f);
    f = mk_std(11'h142, 4'd6, 1'b0);
    send_frame(1, 0, f, 16'h0003);
    #20000;
    expect_rx(0, "N0 (classic from N1)", f);
    f = mk_fd(11'h143, 4'd12, 1'b1);
    send_frame(1, 1, f, 16'h0004);
    #20000;
    expect_rx(0, "N0 (FD from N1)", f);
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("C1: dup_cmp of N0 is %b in clean runs, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("C1: dup_cmp of N1 is %b in clean runs, expected 0", v1[FLG]));
    chk(n0.dcls_events == 0, $sformatf("C1: %0d clocks with a difference in N0, expected 0", n0.dcls_events));
    chk(n1.dcls_events == 0, $sformatf("C1: %0d clocks with a difference in N1, expected 0", n1.dcls_events));

    // ---- D6: the second flop of the receive level synchronizer flips for one clock (it is overwritten at the next edge)
    @(posedge n0.dut.i_clk_can);
    #3 n0.dut.u_canfd_sync_bit_rx.u_vlsit_afifo_sync.gen_bit_cell[0].u_vlsit_afifo_cell_sync.gen_sim_msync.sim_ch[1] =
       ~n0.dut.u_canfd_sync_bit_rx.u_vlsit_afifo_sync.gen_bit_cell[0].u_vlsit_afifo_cell_sync.gen_sim_msync.sim_ch[1];
    wait_flag0(lat);
    #5000;
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("D6: dup_cmp of N0 is %b, expected 0 (the synchronizer is outside the lockstep)", v0[FLG]));
    chk(n0.dcls_events == 0, $sformatf("D6: %0d clocks with a difference in N0, expected 0", n0.dcls_events));

    // ---- C2: a clean frame after the fault of the synchronizer
    f = mk_std(11'h144, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0005);
    #20000;
    flush_rx(1);
    flush_rx(2);
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("C2: dup_cmp of N0 is %b after the frame, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("C2: dup_cmp of N1 is %b after the frame, expected 0", v1[FLG]));
    chk(n0.dcls_events == 0, $sformatf("C2: %0d clocks with a difference in N0, expected 0", n0.dcls_events));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #8000000; $display("TB FAIL watchdog"); $finish; end
endmodule

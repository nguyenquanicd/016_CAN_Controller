`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 13.7
`define CAN_HALF_N2 12.5
// System test of the software read of cfd_ts_cnt (CDC-004 as changed by DEC-182; CDC review 2026-12-08 F-01): the CAN-domain
// counter reaches the register through the status snapshot, so every read is a coherent value that the counter really had
// a short time before the read. N1 runs its CAN clock at 36.5 MHz against the BUS clock so that the two clocks drift.
// 400 reads at pseudo-random intervals check: (1) the values never decrease (no wrap in the test time); (2) each value lies
// between the live counter a bounded time before the read and the live counter at the end of the read. The bound
// (LAG_MAX_TICKS) is the snapshot refresh period plus the crossing latency; the measured maximum lag is printed.
// A torn value (bits of two counter states) cannot be produced by a zero-delay RTL simulation; the absence of a direct
// crossing is checked on the netlist (review/fix_2026-12-08), this test checks the function of the new path.
module tb_sys_tscnt;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TS_CFG = 16'hD0, R_TS_CNT = 16'hD4;
  localparam int LAG_MAX_TICKS = 24;     // 24 x 27.4 ns = 658 ns: the refresh period and latency of the 4-phase snapshot

  logic [31:0] v, prev, live_start, live_end;
  int lag, lag_max, n_reads;
  int unsigned seed = 32'h2026_1208;

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    // ts_sel 1 (internal counter), prescaler 0: one tick per CAN clock, the fastest change of the source
    set_ctrl(1, OPTS | 32'h3);
    n_apb_write(1, R_TS_CFG, {26'd0, 4'd0, 2'd1});
    set_ctrl(1, OPTS | 32'h1);
    set_ctrl(1, OPTS);
    #30000;

    case_begin("SYS-TS-CNT", "coherent, monotonic and bounded-age reads of cfd_ts_cnt");
    prev = 32'd0; lag_max = 0; n_reads = 0;
    for (int k = 0; k < 400; k++) begin
      #($urandom(seed) % 997);
      seed = seed + 32'd1;
      live_start = 32'(n1.dut.u_ts.reg_ts_count);
      rd(1, R_TS_CNT, v);
      live_end = 32'(n1.dut.u_ts.reg_ts_count);
      n_reads++;
      chk(v >= prev, $sformatf("read %0d: cfd_ts_cnt %0d below the previous read %0d", k, v, prev));
      chk(v <= live_end, $sformatf("read %0d: cfd_ts_cnt %0d above the live counter %0d at the end of the read", k, v, live_end));
      lag = int'(live_start) - int'(v);
      if (lag > lag_max) lag_max = lag;
      chk(lag <= LAG_MAX_TICKS, $sformatf("read %0d: cfd_ts_cnt %0d is %0d ticks older than the counter %0d at the read start",
                                          k, v, lag, live_start));
      prev = v;
    end
    $display("  %0d reads, maximum age at the read start %0d ticks (bound %0d)", n_reads, lag_max, LAG_MAX_TICKS);
    chk(prev != 32'd0, "the counter did not advance");
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

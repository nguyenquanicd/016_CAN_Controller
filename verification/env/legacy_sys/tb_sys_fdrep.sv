`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of TBD-043 (DEC-131): an FD frame with BRS is damaged in the CRC field (fast bit rate); the first
// repeat must be acknowledged by N1 and N2 and stored. Before the fix the receivers computed the CRC of the
// repeat without its SOF bit and with the values of the aborted frame, did not acknowledge it, and N0 got an
// ACK error (lec 3, TEC 15 instead of 7); only the third transmission succeeded. The bus monitor does not count
// frames that follow an error frame (gap under 15 us), so the number of frames on the bus is not checked.
module tb_sys_fdrep;
`include "sys_env.svh"
`include "sys_err_env.svh"

  frame_t fa;
  logic ok;
  logic [31:0] v;
  int fr0, tmpa, tmpb;
  real ref_off;

  task automatic send_one(input frame_t fr, input logic [15:0] m);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #60000;
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS | 32'hC0, 2, 8'd0);
      n_configure(1, OPTS | 32'hC0, 2, 8'd0);
      n_configure(2, OPTS | 32'hC0, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-fdrep", "repeat of an FD frame after an error in the data phase");
    fa = mk_fd(11'h413, 4'd8, 1'b1);
    fa.data = {64{8'h55}};
    fr0 = frames_on_bus();
    send_one(fa, 16'h3012);
    expect_rx(1, "reference N1", fa);
    expect_rx(2, "reference N2", fa);
    ref_off = bus.edge_t[fr0][bus.edge_n[fr0] - 2] - bus.frame_start[fr0];        // fall of the ACK slot
    fr0 = frames_on_bus();
    inj_off = ref_off - 5500.0; inj_len = 1500.0; inj_kind = 3; inj_left = 1; inj_done = 0;
    send_one(fa, 16'h3011);
    inj_kind = 0; inj_len = 400.0;
    chk(inj_done == 1, "the error was not injected");
    rd(0, R_LEC, v);
    $display("  N0 lec %0d, frames on the bus %0d, N0 tx falls %0d", v[2:0], frames_on_bus() - fr0, tx0_falls);
    chk(v[2:0] != 3'd3, "N0 lec 3: the first repeat of the frame got an ACK error (nobody acknowledged it)");
    rd(1, R_LEC, v); $display("  N1 lec reg %h", v);
    rd(2, R_LEC, v); $display("  N2 lec reg %h", v);
    rd(0, R_LEC, v); $display("  N0 lec reg %h", v);
    for (int q = 0; q < 3; q++) begin n_ecnt(q, tmpa, tmpb); $display("  N%0d TEC %0d REC %0d", q, tmpa, tmpb); end
    n_ecnt(0, tmpa, tmpb);
    chk(tmpa == 7, $sformatf("TEC of N0 is %0d, expected 7 (+8 for the error, -1 for the repeat); 15 means a second error", tmpa));
    expect_rx(1, "repeat N1", fa);
    expect_rx(2, "repeat N2", fa);
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// Equal CAN clocks: the error injection times are counted from the SOF of the frame.
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-38 of section 15.5 (dual-core lockstep, SM-15, REQ-SAFE-007, TBD-060).
// Build with -DSAF_MASK_N=4096 (bit 12: DUP). Add -DVCD_N=1 to write dcls.vcd (windows around the faults, dcls_wave.svh).
// N0 and N1 have dup_chk_en (bit 10 of cfd_saf_ctrl) set and the reaction of dup_cmp on report only. The flag dup_cmp is bit 12 of cfd_saf_sts.
// Clean runs (no flag expected): classic and FD frames in both directions, an injected bit error with the retransmission, INIT cycles.
// Faults (a bit written into a flop by the testbench; the first four are undone after a few clocks, so that the two cores are equal again):
//   D1  main core, error counter bit (m_canfd_eml)                  expected: flag in N0
//   D2  main core, one-clock glitch of a bit-timing output flop (m_canfd_btl)  expected: flag in N0
//   D3  shadow core, error counter bit                              expected: flag in N0 (a fault of the checker is reported as well)
//   D4  delay line of the compared outputs                          expected: flag in N0
//   D8  main core, a bit of the Rx payload register after the CRC delimiter of a received frame (only the wide Rx bundle differs) expected: flag in N0
//   D5  main core, a bit of the Tx payload register of m_canfd_bsp while it sends (not undone) expected: flag in N0, and the flag comes back after a clear
//       because the cores differ for good (the shadow counts a bit error); only a reset of the cores makes them equal again
// Also: the check is off (run-time enable 0): the same fault gives no flag.
module tb_sys_dcls;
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
  int di;                                             // scoreboard declaration of the frame corrupted on purpose (DEC-176)

`ifdef VCD_N
`include "dcls_wave.svh"
`else
  task automatic vcd_on(input string name); endtask
  task automatic vcd_off(); endtask
`endif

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
  // wait for the flag of N0 and return the number of CAN clocks from now (at most 40)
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
    case_begin("SYS-C-38", "dual-core lockstep");

    // ---- D0: the check is off: a fault in the main core is not reported
    @(posedge n0.dut.i_clk_can);
    #3 n0.dut.u_eml.reg_tec[3] = ~n0.dut.u_eml.reg_tec[3];
    @(posedge n0.dut.i_clk_can); @(posedge n0.dut.i_clk_can); @(posedge n0.dut.i_clk_can);
    #3 n0.dut.u_eml.reg_tec[3] = ~n0.dut.u_eml.reg_tec[3];
    #2000;
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("D0: dup_cmp of N0 is %b with the check off, expected 0", v0[FLG]));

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

    // ---- C2: one injected bit error and the automatic retransmission, no flag
    f = mk_std(11'h144, 4'd8, 1'b0);
    inj_done = 0; inj_off = 60000.0; inj_kind = 2; inj_left = 1;
    send_frame(0, 0, f, 16'h0005);
    inj_kind = 0;
    #40000;
    flush_rx(1);
    flush_rx(2);
    flags(v0, v1);
    chk(inj_done == 1, $sformatf("C2: %0d errors injected, expected 1", inj_done));
    chk(v0[FLG] === 1'b0, $sformatf("C2: dup_cmp of N0 is %b after an error frame, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("C2: dup_cmp of N1 is %b after an error frame, expected 0", v1[FLG]));

    // ---- C3: INIT cycles of both nodes in the middle of the run, no flag
    reopen(0, FO, FO);
    reopen(1, FO, FO);
    f = mk_std(11'h145, 4'd4, 1'b0);
    send_frame(0, 0, f, 16'h0006);
    #20000;
    expect_rx(1, "N1 (after INIT)", f);
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("C3: dup_cmp of N0 is %b after INIT cycles, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("C3: dup_cmp of N1 is %b after INIT cycles, expected 0", v1[FLG]));

    // ---- D1: error counter bit of the main core flipped for 3 clocks
    vcd_on("D1");
    @(posedge n0.dut.i_clk_can);
    #3 n0.dut.u_eml.reg_tec[3] = ~n0.dut.u_eml.reg_tec[3];
    wait_flag0(lat);
    chk(lat <= 8, $sformatf("D1: the flag came after %0d clocks, expected within 8", lat));
    chk(n0.dut.w_cfd_saf_sts_dup_cmp === 1'b1, "D1: dup_cmp of N0 not set");
    #3 n0.dut.u_eml.reg_tec[3] = ~n0.dut.u_eml.reg_tec[3];
    #400 vcd_off();
    #2000;
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("D1: dup_cmp of N0 is %b, expected 1", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("D1: dup_cmp of N1 is %b, expected 0", v1[FLG]));
    clear_flags();
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("D1: dup_cmp of N0 is %b after the clear with equal cores, expected 0", v0[FLG]));

    // ---- D2: one-clock glitch of the Tx point output flop of the bit-timing block of the main core
    vcd_on("D2");
    @(posedge n0.dut.i_clk_can);
    #3 n0.dut.u_btl.reg_tx_point = ~n0.dut.u_btl.reg_tx_point;
    wait_flag0(lat);
    chk(lat <= 8, $sformatf("D2: the flag came after %0d clocks, expected within 8", lat));
    #400 vcd_off();
    #2000;
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("D2: dup_cmp of N0 is %b, expected 1", v0[FLG]));
    clear_flags();
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("D2: dup_cmp of N0 is %b after the clear, expected 0", v0[FLG]));

    // ---- D3: error counter bit of the shadow core flipped for 3 clocks (a fault of the checker)
    vcd_on("D3");
    @(posedge n0.dut.i_clk_can);
    #3 n0.dut.gen_dcls.u_dcls.u_shadow_eml.reg_tec[2] = ~n0.dut.gen_dcls.u_dcls.u_shadow_eml.reg_tec[2];
    wait_flag0(lat);
    chk(lat <= 8, $sformatf("D3: the flag came after %0d clocks, expected within 8", lat));
    #3 n0.dut.gen_dcls.u_dcls.u_shadow_eml.reg_tec[2] = ~n0.dut.gen_dcls.u_dcls.u_shadow_eml.reg_tec[2];
    #400 vcd_off();
    #2000;
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("D3: dup_cmp of N0 is %b, expected 1", v0[FLG]));
    clear_flags();
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("D3: dup_cmp of N0 is %b after the clear, expected 0", v0[FLG]));

    // ---- D4: one bit of the delay line of the compared outputs flipped for one clock
    vcd_on("D4");
    @(posedge n0.dut.i_clk_can);
    #3 n0.dut.gen_dcls.u_dcls.u_dly_out.reg_pipe[1][5] = ~n0.dut.gen_dcls.u_dcls.u_dly_out.reg_pipe[1][5];
    wait_flag0(lat);
    chk(lat <= 8, $sformatf("D4: the flag came after %0d clocks, expected within 8", lat));
    #400 vcd_off();
    #2000;
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("D4: dup_cmp of N0 is %b, expected 1", v0[FLG]));
    clear_flags();

    // ---- C4: clean run after the faults that were undone (the two cores are equal again), no flag
    f = mk_std(11'h147, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0008);
    #20000;
    flush_rx(1);
    flush_rx(2);
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("C4: dup_cmp of N0 is %b in a clean run after the faults, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("C4: dup_cmp of N1 is %b in a clean run after the faults, expected 0", v1[FLG]));
    // ---- D8: a bit of the Rx payload register of the main core flips after the CRC delimiter of a frame that N0 receives, before the frame is
    // delivered: only the wide Rx frame bundle differs (the narrow outputs are equal); it is compared with the delayed bundle in every clock
    // or, with PARA_CANFD_SAF_DUP_HELD_EN = 1, with the held bundle when the valid of the shadow is 1 (DEC-170). The register is cleared by the next frame.
    fork
      begin
        @(posedge n0.dut.w_rx_crc_delim);
        #3 n0.dut.u_bsp.reg_rx_payload[3] = ~n0.dut.u_bsp.reg_rx_payload[3];
      end
    join_none
    f = mk_std(11'h148, 4'd8, 1'b0);
    send_frame(1, 0, f, 16'h0009);
    #30000;
    flush_rx(0);
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("D8: dup_cmp of N0 is %b after a fault in the Rx payload register, expected 1", v0[FLG]));
    clear_flags();
    // C5: the next frame clears the register in the main core and in the shadow: clean again
    f = mk_std(11'h149, 4'd8, 1'b0);
    send_frame(1, 0, f, 16'h000A);
    #30000;
    flush_rx(0);
    clear_flags();
    f = mk_std(11'h14A, 4'd8, 1'b0);
    send_frame(1, 0, f, 16'h000B);
    #30000;
    flush_rx(0);
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("C5: dup_cmp of N0 is %b in a clean run after D8, expected 0", v0[FLG]));
    // ---- D5: a bit of the Tx payload register of the frame engine of the main core flips while N0 sends (not undone)
    di = sb_declare_corrupt(11'h146, 1, "D5: one flipped bit of the Tx payload register of the main core while N0 sends");
    fork
      begin
        @(posedge n0.dut.u_bsp.reg_tx_buf_valid);
        #8000;
        vcd_on("D5");
        @(posedge n0.dut.i_clk_can);
        #3 n0.dut.u_bsp.reg_tx_payload[2] = ~n0.dut.u_bsp.reg_tx_payload[2];
        #60000 vcd_off();
      end
    join_none
    f = mk_std(11'h146, 4'd8, 1'b0);
    f.data = {64{8'h00}};
    send_frame(0, 0, f, 16'h0007);
    #40000;
    chk(sb_decl_hits(di) == 1, $sformatf("D5: %0d frames on the wire with one flipped data bit, expected 1", sb_decl_hits(di)));
    sb_declare_close(di);
    flush_rx(1);
    flush_rx(2);
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("D5: dup_cmp of N0 is %b after a fault in the Tx payload, expected 1", v0[FLG]));
    // the shadow saw a bit error that the main core did not (it sent the original bit, the bus carried the flipped one): its error counter
    // differs, and a difference of state does not go away, so the flag is set again after the clear
    chk(n0.dut.u_eml.reg_tec !== n0.dut.gen_dcls.u_dcls.u_shadow_eml.reg_tec,
        "D5: the error counters of the two cores should differ after the fault");
    clear_flags();
    #2000;
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("D5: dup_cmp of N0 is %b after the clear while the two cores differ, expected 1", v0[FLG]));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #8000000; $display("TB FAIL watchdog"); $finish; end
endmodule

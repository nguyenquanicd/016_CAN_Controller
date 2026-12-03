`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_sys_delerr (SYS-F-DEL, review finding F-8)
// Purpose   : a dominant bit inside the error delimiter (not its last bit) is a form error: every node starts a new
//             error flag, the transmitter counts it, and the frame is repeated once after a complete delimiter.
// Priority  : high - ISO 16845-1 conformance; before the fix the node restarted the count of recessive bits and
//             sent no new error flag, so it did not take part in the error signalling of the other nodes.
// Config    : three nodes, Classic CAN, nominal 500 kbit/s (2000 ns), equal clocks, no TDC.
// Flow      : N1 sends a Classic frame (DLC 8). The bus is forced dominant for 4 us in its data field (bit error of
//             N1, stuff error of N0 and N2): error flags. One bit after the end of the superposed flags the bus is
//             forced dominant for one bit time in delimiter bit 3 (case A) or bit 7 (case B); case C forces the
//             last (8th) delimiter bit, which must give an overload frame and no error.
// Checks    : C1 A, B: the bus stays dominant at least 1 + 6 bits from the forced bit (new error flag)
//             C2 A, B: N1 TEC is 8 + 8 - 1 = 15 after the repeat (two error flags of the transmitter, ISO 8.1.4)
//             C3 A, B: LEC of N0 shows a form error (code 2) after the forced bit
//             C4 every case: N1 completes, two frames on the bus, N0 and N2 store exactly one copy
//             C5 C: the bus stays dominant 1 + 6 bits (overload flag) and N1 TEC is 8 - 1 = 7 (no new error)
//             C6 the recessive time after the last dominant run is at least 10 nominal bits before the repeat
//             C7 D: with the bus held dominant for 40 bits (more than dom_lim = 32) cfd_sts.dom_stk of every node is 1,
//                and it is 0 again after the bus returned recessive (REQ-ERR-008: cleared at the first recessive
//                sample; before 2026-12-02 the RTL never cleared it)
// Oracle    : ISO 11898-1:2024 6.6.6 (error delimiter), 6.6.21.2 d) (form error, exception for the last bit),
//             6.6.15 b) (reactive overload at the last delimiter bit), 8.1.4 (TEC +8 for an error flag of a
//             transmitter, -1 for a successful frame).
// Defect    : F-8, dominant bit in the delimiter restarted the recessive count without an error.
// Replay    : python verification/env/run_system.py tb_sys_delerr
// Waveform  : not captured (bus edge record in the log)
// ---------------------------------------------------------------------------------------------------------------
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
module tb_sys_delerr;
`include "sys_env.svh"

  localparam real NOM_NS = 2000.0;

  // Wait for the end of the superposed error flags after the fault: a rising bus edge followed by one bit time of
  // recessive level. Returns the time of that rising edge (start of delimiter bit 1).
  task automatic wait_flags_end(output real t_rise);
    bit quiet;
    forever begin
      wait (bus_level === 1'b0);
      wait (bus_level === 1'b1);
      t_rise = $realtime;
      // the flags are over when no falling edge comes within 1.5 bit times (a race of the two branches)
      quiet = 1'b0;
      fork : f_quiet
        begin wait (bus_level === 1'b0); end
        begin #(NOM_NS * 1.5); quiet = 1'b1; end
      join_any
      disable f_quiet;
      if (quiet) break;
    end
  endtask

  // Length of the dominant run that starts at t0 (the bus is dominant at t0)
  // Length of the dominant run that starts at t0 (the bus is dominant at t0). A recessive gap shorter than 500 ns is
  // not an end: the flags of the nodes start at their own bit boundary, a fraction of a bit after the forced bit.
  task automatic dom_run(input real t0, output real len);
    bit quiet;
    if ((t0 + 1.0) > $realtime) #((t0 + 1.0) - $realtime);
    forever begin
      wait (bus_level === 1'b1);
      len = $realtime - t0;
      quiet = 1'b0;
      fork : f_gap
        begin wait (bus_level === 1'b0); end
        begin #(500.0); quiet = 1'b1; end
      join_any
      disable f_gap;
      if (quiet) break;
    end
  endtask

  task automatic one_case(input string tag, input int del_bit, input int exp_tec, input bit exp_err);
    frame_t f;
    int fr0, tec, rec;
    logic ok;
    logic [31:0] lec;
    real t_sof, t_rise, t_force, len, gap;
    f = mk_std(11'h2C3, 4'd8, 1'b0);
    $display("  %s: start at %0t", tag, $time); $fflush();
    fr0 = frames_on_bus();
    n_put_tx(1, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h0DE1);
    n_tx_request(1, 32'd1);
    wait (bus.in_frame);
    t_sof = bus.frame_start[fr0 % 256];
    // data field of the Classic frame: SOF + 11 id + RTR + IDE + r0 + 4 DLC = 19 bits, then 10 data bits
    if ((t_sof + 29.0 * NOM_NS) > $realtime) #((t_sof + 29.0 * NOM_NS) - $realtime);
    inj_dom = 1'b1;
    #4000;
    inj_dom = 1'b0;
    $display("  %s: fault done at %0t, waiting for the end of the flags", tag, $time); $fflush();
    wait_flags_end(t_rise);
    // force delimiter bit del_bit (1-based) dominant for one bit time
    // Align the forced bit with the bit timing of the nodes: the recessive edge at the end of the flags does not
    // resynchronize (ISO 7.3.5.1), so the delimiter bits of the nodes are not at t_rise + k bit times. Wait until N0
    // has counted del_bit - 1 recessive delimiter samples: its next sample point is delimiter bit del_bit.
    wait (n0.dut.u_bsp.reg_fsm_bsp_current_state == 5'd27 && n0.dut.u_bsp.reg_err_del_count == 4'(del_bit - 1));
    #(NOM_NS * 0.25);
    t_force = $realtime;
    inj_dom = 1'b1;
    #(NOM_NS);
    inj_dom = 1'b0;
    dom_run(t_force, len);
    // recessive time until the next dominant edge (SOF of the repeat)
    begin
      real t_end;
      t_end = t_force + len;   // the end of the dominant run (dom_run returns 500 ns later)
      wait (bus_level === 1'b0);
      gap = $realtime - t_end;
    end
    $fflush(); $display("  %s: SOF %0.0f, flags end %0.0f, forced delimiter bit %0d at %0.0f, dominant run %0.0f ns, gap %0.0f ns",
             tag, t_sof, t_rise, del_bit, t_force, len, gap);
    chk(len >= 7.0 * NOM_NS - 600.0 && len <= 13.0 * NOM_NS + 600.0,
        $sformatf("%s: dominant run %0.0f ns from the forced delimiter bit, expected 1 + 6..12 bits (%s flag)",
                  tag, len, exp_err ? "error" : "overload"));
    chk(gap >= 10.0 * NOM_NS, $sformatf("%s: recessive %0.0f ns before the repeat, expected >= 10 bits", tag, gap));
    if (exp_err) begin
      n_apb_read(0, 16'h28, lec);
      chk(lec[2:0] == 3'd2, $sformatf("%s: N0 LEC %0d after the forced bit, expected 2 (form error)", tag, lec[2:0]));
    end
    n_wait_tx_done(1, 0, 3000000, ok);
    chk(ok, $sformatf("%s: N1 buffer 0 did not complete", tag));
    #40000;
    chk(frames_on_bus() - fr0 == 2, $sformatf("%s: %0d frames on the bus, expected 2", tag, frames_on_bus() - fr0));
    expect_rx(0, $sformatf("%s N0", tag), f); expect_rx_empty(0, $sformatf("%s N0 single copy", tag));
    expect_rx(2, $sformatf("%s N2", tag), f); expect_rx_empty(2, $sformatf("%s N2 single copy", tag));
    n_ecnt(1, tec, rec);
    chk(tec == exp_tec, $sformatf("%s: N1 TEC %0d, expected %0d (ISO 8.1.4)", tag, tec, exp_tec));
  endtask

  // Return the error counters of every node to 0 between the cases (the counters were checked in the case; sending
  // 15 frames to heal them takes too long at the simulation speed), and wait one bit time.
  task automatic heal();
    n0.dut.u_eml.reg_tec = 9'd0; n0.dut.u_eml.reg_rec = 8'd0;
    n1.dut.u_eml.reg_tec = 9'd0; n1.dut.u_eml.reg_rec = 8'd0;
    n2.dut.u_eml.reg_tec = 9'd0; n2.dut.u_eml.reg_rec = 8'd0;
    #(4.0 * NOM_NS);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, 32'h00000000, 2, 8'd0);
      n_configure(1, 32'h00000000, 2, 8'd0);
      n_configure(2, 32'h00000000, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-F-DEL", "dominant bit in the error delimiter: form error, except the last bit");
    one_case("A delimiter bit 3", 3, 15, 1'b1);
    heal();
    one_case("B delimiter bit 7", 7, 15, 1'b1);
    heal();
    one_case("C delimiter bit 8", 8, 7, 1'b0);
    heal();
    // D: stuck-dominant status (REQ-ERR-008)
    begin
      logic [31:0] sts;
      #20000;
      inj_dom = 1'b1;
      #(40.0 * NOM_NS);
      for (int n = 0; n < 3; n++) begin
        n_apb_read(n, 16'h20, sts);
        chk(sts[14] === 1'b1, $sformatf("D: N%0d dom_stk %b while the bus is dominant for 40 bits, expected 1", n, sts[14]));
      end
      inj_dom = 1'b0;
      #(30.0 * NOM_NS);
      for (int n = 0; n < 3; n++) begin
        n_apb_read(n, 16'h20, sts);
        chk(sts[14] === 1'b0, $sformatf("D: N%0d dom_stk %b after the bus returned recessive, expected 0", n, sts[14]));
      end
    end
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  // Expected run: about 2 ms of simulated time; a hang ends here instead of using the wall-clock time-out.
  initial begin #20000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

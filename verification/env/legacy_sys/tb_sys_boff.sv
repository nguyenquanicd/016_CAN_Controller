`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// Equal CAN clocks: the injection times are counted from the SOF of the frame.
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-12 (error states up to bus-off) and SYS-C-13 (recovery from bus-off) of section 15.5.
module tb_sys_boff;
`include "sys_env.svh"
`include "sys_err_env.svh"

  frame_t f, f2;
  int tec_s, rec_s, tmp, k, n_fall_bo, rec11;
  logic [31:0] r;
  bit seen_wrn, seen_psv, seen_bo;
  real t_clear, t_back, t_back0, t_back1;
  int g;

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    f = pat(11'h555, 4'd2);

    // ---- SYS-C-12: every frame of N0 is damaged until bus-off; the other nodes stay error active
    case_begin("SYS-C-12", "error states up to bus-off");
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h0C00);
    inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = -1; inj_done = 0;
    n_tx_request(0, 32'd1);
    seen_wrn = 0; seen_psv = 0; seen_bo = 0;
    for (k = 0; k < 2000 && !seen_bo; k++) begin
      #10000;
      n_ecnt(0, tec_s, rec_s);
      rd(0, R_STS, r);
      if (!seen_wrn && tec_s >= 96) begin
        seen_wrn = 1;
        chk(r[4] === 1'b1, $sformatf("warning: sts.ew = %b at TEC %0d", r[4], tec_s));
        chk(r[3] === 1'b0, $sformatf("warning: sts.ep = %b at TEC %0d, expected 0", r[3], tec_s));
        rd(0, R_IRQ, r); chk(r[16] === 1'b1, $sformatf("irq err_wrn not raised at TEC %0d", tec_s));
        $display("  warning level reached at t=%0t, TEC %0d, %0d injections", $time, tec_s, inj_done);
      end
      if (!seen_psv && tec_s >= 128) begin
        seen_psv = 1;
        chk(r[3] === 1'b1, $sformatf("passive: sts.ep = %b at TEC %0d", r[3], tec_s));
        rd(0, R_IRQ, r); chk(r[17] === 1'b1, $sformatf("irq err_psv not raised at TEC %0d", tec_s));
        $display("  error passive reached at t=%0t, TEC %0d, %0d injections", $time, tec_s, inj_done);
        n_ecnt(1, tmp, rec11); rd(1, R_STS, r);
        chk(r[3] === 1'b0, $sformatf("N1 must stay error active, sts.ep = %b (REC %0d)", r[3], rec11));
      end
      rd(0, R_STS, r);
      if (r[5]) seen_bo = 1;
    end
    chk(seen_bo, "bus-off was not reached");
    inj_kind = 0; inj_left = 0;
    $display("  bus-off at t=%0t after %0d injections", $time, inj_done);
    chk(inj_done >= 30 && inj_done <= 34, $sformatf("%0d damaged frames up to bus-off, expected about 32", inj_done));
    rd(0, R_IRQ, r); chk(r[18] === 1'b1, "irq bus_off not raised");
    rd(0, R_CTRL, r); chk(r[0] === 1'b1, "INIT not set by hardware at bus-off");
    rd(0, R_STS, r); chk(r[2] === 1'b1, "init_ack not set at bus-off");
    n_apb_write(0, R_TXB_CANCEL, 32'd1);          // drop the pending frame
    n_fall_bo = tx0_falls;
    #3500000;                                      // INIT still set: recovery must not start
    rd(0, R_STS, r); chk(r[5] === 1'b1, "bus-off ended although INIT was not cleared");
    chk(tx0_falls == n_fall_bo, $sformatf("N0 drove the bus during bus-off (%0d falling edges)", tx0_falls - n_fall_bo));
    case_end();

    // ---- SYS-C-13: software clears INIT; the node returns after 128 or 129 times 11 recessive bits
    case_begin("SYS-C-13", "recovery from bus-off");
    rd(0, R_CTRL, r);
    $display("  before the clear: ctrl %h, bsp state %0d, recovery active %b count %0d, bo_cnt %0d, tec %0d",
             r, n0.dut.u_bsp.reg_fsm_bsp_current_state, n0.dut.u_eml.reg_recovery_active,
             n0.dut.u_eml.reg_recovery_count, n0.dut.u_eml.i_bo_cnt, n0.dut.u_eml.reg_tec);
    set_ctrl(0, OPTS);
    t_clear = $realtime;
    #2000;
    rd(0, R_CTRL, r);
    $display("  after the clear:  ctrl %h, bsp state %0d, recovery active %b count %0d, init %b, init_can %b",
             r, n0.dut.u_bsp.reg_fsm_bsp_current_state, n0.dut.u_eml.reg_recovery_active,
             n0.dut.u_eml.reg_recovery_count, n0.dut.w_cfd_ctrl_init, n0.dut.w_init_can);
    seen_bo = 1;
    for (k = 0; k < 600 && seen_bo; k++) begin
      #10000;
      rd(0, R_STS, r);
      if (!r[5]) seen_bo = 0;
      if (k % 100 == 99)
        $display("  +%0d us: sts %h, bsp state %0d, recovery active %b count %0d, tec %0d, idle count %0d",
                 (k + 1) * 10, r, n0.dut.u_bsp.reg_fsm_bsp_current_state, n0.dut.u_eml.reg_recovery_active,
                 n0.dut.u_eml.reg_recovery_count, n0.dut.u_eml.reg_tec, n0.dut.u_bsp.reg_idle_count);
    end
    t_back = $realtime - t_clear;
    t_back0 = t_back;
    $display("  recovery took %0.0f us", t_back / 1000.0);
    chk(!seen_bo, "bus-off did not end");
    chk(t_back > 2.70e6 && t_back < 3.20e6, $sformatf("recovery took %0.0f us, expected 128 to 129 times 22 us", t_back / 1000.0));
    n_ecnt(0, tec_s, rec_s);
    chk(tec_s == 0 && rec_s == 0, $sformatf("counters after recovery: TEC %0d REC %0d, expected 0/0", tec_s, rec_s));
    f2 = pat(11'h123, 4'd3);
    send_frame(0, 0, f2, 16'h0D00);
    #30000;
    expect_rx(1, "after recovery N1", f2);
    expect_rx(2, "after recovery N2", f2);
    f2 = pat(11'h321, 4'd3);
    send_frame(1, 0, f2, 16'h0D01);
    #30000;
    expect_rx(0, "after recovery N0 receives", f2);
    expect_rx(2, "after recovery N2", f2);
    expect_rx_empty(0, "N0 after"); expect_rx_empty(1, "N1 after"); expect_rx_empty(2, "N2 after");
    case_end();

    // ---- SYS-C-13b: dominant glitches during the recovery (ISO 11898-1:2024 6.6.7.5, DEC-129). A glitch of
    // 400 ns is too short to be sampled but its edge synchronizes the node and restarts the count of 11 recessive
    // bits; 20 glitches 10 us apart keep the node from counting any occurrence for about 210 us
    case_begin("SYS-C-13b", "recovery from bus-off with glitches");
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h0E00);
    inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = -1; inj_done = 0;
    n_tx_request(0, 32'd1);
    seen_bo = 0;
    for (k = 0; k < 2000 && !seen_bo; k++) begin
      #10000;
      rd(0, R_STS, r);
      if (r[5]) seen_bo = 1;
    end
    chk(seen_bo, "second bus-off was not reached");
    inj_kind = 0; inj_left = 0;
    n_apb_write(0, R_TXB_CANCEL, 32'd1);
    #100000;
    set_ctrl(0, OPTS);
    t_clear = $realtime;
    fork
      begin
        for (g = 0; g < 20; g++) begin
          #10000;
          inj_dom = 1'b1;
          #400;
          inj_dom = 1'b0;
        end
      end
    join_none
    seen_bo = 1;
    for (k = 0; k < 800 && seen_bo; k++) begin
      #10000;
      rd(0, R_STS, r);
      if (!r[5]) seen_bo = 0;
    end
    t_back1 = $realtime - t_clear;
    $display("  recovery with glitches took %0.0f us (without: %0.0f us)", t_back1 / 1000.0, t_back0 / 1000.0);
    chk(!seen_bo, "bus-off with glitches did not end");
    chk(t_back1 - t_back0 > 150000.0, $sformatf("the glitches delayed the recovery by %0.0f us, expected about 210 us", (t_back1 - t_back0) / 1000.0));
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #80000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

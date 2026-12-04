`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-42 of section 15.5 (RV-005, REQ-SAFE-006, SVA-030, DEC-171): the stop reaction of a fault that starts in
// the CAN domain: the local retained stop forces INIT for the CAN domain at once; the BUS-domain INIT follows through the event crossing. The fault is the one of the lockstep (SM-15, flag dup_cmp, reaction stop by reset): a bit of the error counter of the main
// core of N0 is flipped for three clocks in the middle of a long FD frame.
// Build with -DSAF_MASK_N=4096. Measured: CAN clocks from the event of the compare (w_dcls_event_can) to the local stop (w_init_eff_can),
// to the recessive pin and to the BUS-domain INIT (w_init_can); with the BUS clock stopped the pin is recessive at once and the register
// INIT is set only after the BUS clock restarts; clearing the report flag does not release the INIT, the software clears the flag first
// and INIT afterwards.
module tb_sys_rvstop;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C;
  localparam int FLG = 12;
  localparam logic [31:0] FO = OPTS | 32'h000000C0;   // fdoe and brse
  frame_t f;
  logic [31:0] v;
  real t_ev = -1.0, t_init = -1.0, t_pin = -1.0, t_rst = 0.0, t_eff = -1.0;
  logic pin_at_ev;
  int  pin_after;
  logic pin_at_init;

  always @(posedge n0.dut.i_clk_can) begin
    if (t_ev < 0.0 && n0.dut.w_dcls_event_can === 1'b1) begin t_ev = $realtime; pin_at_ev = tx0; end
    if (t_ev >= 0.0 && t_eff < 0.0 && n0.dut.w_init_eff_can === 1'b1) t_eff = $realtime;
    if (t_ev >= 0.0 && t_init < 0.0 && n0.dut.w_init_can === 1'b1) begin
      t_init = $realtime;
      pin_at_init = tx0;
    end
    if (t_ev >= 0.0 && t_pin < 0.0 && tx0 === 1'b1) t_pin = $realtime;
  end

  task automatic flip_fault();
    @(posedge n0.dut.i_clk_can);
    #3 n0.dut.u_eml.reg_tec[3] = ~n0.dut.u_eml.reg_tec[3];
    repeat (3) @(posedge n0.dut.i_clk_can);
    #3 n0.dut.u_eml.reg_tec[3] = ~n0.dut.u_eml.reg_tec[3];
  endtask

  task automatic start_long(input logic [15:0] m);
    f = mk_fd(11'h140, 4'd15, 1'b1);
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, m);
    n_tx_request(0, 32'd1);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, FO, 2, 8'd0);
      n_configure(1, FO, 2, 8'd0);
      n_configure(2, FO, 2, 8'd0);
    join
    #40000;
    set_ctrl(0, FO | 32'h3);
    n_apb_write(0, R_SAF_CTRL, 32'h400);                // dup_chk_en; the reaction of dup_cmp is the reset value (stop)
    set_ctrl(0, FO | 32'h1);
    set_ctrl(0, FO);
    #60000;
    case_begin("SYS-C-42", "stop reaction of a CAN-domain fault");

    // ---- S1: BUS clock running
    start_long(16'h4200);
    #100000;                                            // in the middle of the frame (about 350 us long)
    bus.mon.abort(1'b1, "SYS-C-42 S1: stop reaction of N0 in the middle of its frame");   // DEC-176
    flip_fault();
    #20000;
    bus.mon.abort(1'b0, "SYS-C-42 S1");
    $display("  S1: event at %0.0f ns, local stop at %0.0f ns (%0.1f CAN clocks), pin recessive at %0.0f ns (pin was %b at the event), BUS-domain INIT at %0.0f ns (%0.1f CAN clocks)", t_ev, t_eff, (t_eff - t_ev) / 25.0, t_pin, pin_at_ev, t_init, (t_init - t_ev) / 25.0);
    chk(t_ev > 0.0, "S1: the lockstep event did not appear");
    chk(t_eff > 0.0 && t_eff - t_ev <= 75.0, $sformatf("S1: the local stop came %0.0f ns after the event, expected within 3 CAN clocks", t_eff - t_ev));
    chk(t_pin > 0.0 && t_pin - t_ev <= 100.0, $sformatf("S1: the pin became recessive %0.0f ns after the event, expected within 4 CAN clocks", t_pin - t_ev));
    chk(t_init > 0.0 && t_init - t_ev < 1000.0, $sformatf("S1: the BUS-domain INIT %0.0f ns after the event, expected within 40 CAN clocks", t_init - t_ev));
    chk(tx0 === 1'b1, "S1: o_can_tx not recessive after the stop reaction");
    chk(n0.dut.reg_local_stop === 1'b0, "S1: the local stop was not released when the BUS-domain INIT arrived");
    rd(0, R_SAF_STS, v);
    chk(v[FLG] === 1'b1, "S1: flag dup_cmp not set");
    rd(0, R_CTRL, v);
    chk(v[0] === 1'b1, "S1: INIT not set in cfd_ctrl");
    // the report flag is cleared first, INIT afterwards
    n_apb_write(0, R_SAF_STS, 32'd1 << FLG);
    #4000;
    rd(0, R_CTRL, v);
    chk(v[0] === 1'b1, "S1: INIT released by clearing the report flag");
    set_ctrl(0, FO | 32'h1);
    set_ctrl(0, FO);
    #4000;
    rd(0, R_CTRL, v);
    chk(v[0] === 1'b0, "S1: INIT not cleared by software after the flag");
    #60000;
    n_apb_write(0, R_TXB_DONE, 32'd1);
    n_apb_write(0, R_TXB_FAIL, 32'hFFFFFFFF);
    n_apb_write(0, R_TXB_CANCEL, 32'd0);
    case_end();

    // ---- S2: BUS clock stopped at the fault: the reaction waits for the BUS clock
    case_begin("SYS-C-42", "stop reaction with the BUS clock stopped");
    t_ev = -1.0; t_init = -1.0; t_pin = -1.0; t_eff = -1.0;
    #100000;
    start_long(16'h4201);
    #100000;
    n0.bus_clk_en = 1'b0;
    #2000;
    bus.mon.abort(1'b1, "SYS-C-42 S2: stop reaction of N0 in the middle of its frame");   // DEC-176
    flip_fault();
    #30000;
    bus.mon.abort(1'b0, "SYS-C-42 S2");
    chk(t_ev > 0.0, "S2: the lockstep event did not appear");
    chk(t_eff > 0.0 && t_eff - t_ev <= 75.0, "S2: the local stop did not act with the BUS clock stopped");
    chk(t_pin > 0.0 && t_pin - t_ev <= 100.0, "S2: the pin did not become recessive with the BUS clock stopped");
    chk(tx0 === 1'b1, "S2: o_can_tx not recessive with the BUS clock stopped");
    chk(t_init < 0.0, "S2: the register INIT reached the CAN domain although the BUS clock is stopped");
    chk(n0.dut.reg_local_stop === 1'b1, "S2: the local stop was not retained while the BUS clock is stopped");
    t_rst = $realtime;
    n0.bus_clk_en = 1'b1;
    #20000;
    chk(t_init > 0.0, "S2: INIT not set after the BUS clock restarted");
    chk(n0.dut.reg_local_stop === 1'b0, "S2: the local stop was not released after the BUS-domain INIT arrived");
    $display("  S2: pin recessive %0.0f ns after the event with the BUS clock stopped; BUS-domain INIT %0.0f ns after the restart of the BUS clock", t_pin - t_ev, t_init - t_rst);
    n_apb_write(0, R_SAF_STS, 32'd1 << FLG);
    #4000;
    set_ctrl(0, FO | 32'h1);
    set_ctrl(0, FO);
    #100000;
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

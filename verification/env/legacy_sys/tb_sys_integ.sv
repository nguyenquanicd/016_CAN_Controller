`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of the bus integration (ISO 11898-1:2024 6.6.7.5, DEC-129). A node that starts the protocol
// operation leaves the state INTEG after 11 consecutive recessive samples. A dominant pulse that is too short to
// be seen at a sample point, but whose falling edge synchronizes the node, must restart the count (third reset
// condition of the bit counter). The time from the release of the node to the end of INTEG is measured without
// and with such a pulse after 7 bit times.
module tb_sys_integ;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [4:0] ST_INTEG = 5'd0;
  real t_leave;
  real t_rel, l_base, l_pulse, l_two;

  // Release N1 from INIT and measure the time until it leaves INTEG; the pulses are given as the times (ns) from
  // the release at which a pulse of `plen` ns is forced on the bus
  task automatic integrate(input real p1, input real p2, input real plen, output real lat);
    set_ctrl(1, OPTS | 32'h3);
    set_ctrl(1, OPTS | 32'h1);
    #20000;
    t_leave = 0.0;
    t_rel = $realtime;
    set_ctrl(1, OPTS);
    t_rel = $realtime;
    fork
      begin
        if (p1 > 0.0) begin #(p1); inj_dom = 1'b1; #(plen); inj_dom = 1'b0; end
      end
      begin
        if (p2 > 0.0) begin #(p2); inj_dom = 1'b1; #(plen); inj_dom = 1'b0; end
      end
    join_none
    // poll the state of the frame engine until it leaves INTEG
    t_leave = t_rel + 80000.0;
    for (int k = 0; k < 800; k++) begin
      #100;
      if (n1.dut.u_bsp.reg_fsm_bsp_current_state != ST_INTEG && t_leave > $realtime) t_leave = $realtime;
    end
    lat = t_leave - t_rel;
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    case_begin("SYS-C-integ", "restart of the count of 11 recessive bits by a synchronizing edge");
    integrate(0.0, 0.0, 0.0, l_base);
    $display("  integration without a pulse: %0.0f ns", l_base);
    chk(l_base > 18000.0 && l_base < 40000.0, $sformatf("integration took %0.0f ns, expected about 11 bit times", l_base));

    // pulse of 400 ns, shorter than the time to the sample point of a hard-synchronized node, after 7 bit times
    integrate(14000.0, 0.0, 400.0, l_pulse);
    $display("  integration with a short pulse after 14 us: %0.0f ns", l_pulse);
    chk(l_pulse - l_base > 10000.0, $sformatf("a synchronizing edge after 7 bits did not restart the count: %0.0f ns instead of about %0.0f ns", l_pulse, l_base + 14000.0));

    // two pulses: the count restarts twice
    integrate(14000.0, 34000.0, 400.0, l_two);
    $display("  integration with two short pulses: %0.0f ns", l_two);
    chk(l_two - l_pulse > 10000.0, $sformatf("the second edge did not restart the count: %0.0f ns after %0.0f ns", l_two, l_pulse));
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

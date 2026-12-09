`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of the wake-up by a dominant level on the redundant bus pair (section 10.15, REQ-PWR-005, cfd_ctrl.bus_sel;
// CDC review 2026-12-08 F-06, DEC-182). N2 selects pair B (bus_sel = 1) and sleeps with wake_bus = 1. A dominant level of
// 6 us on pair A (not selected) must leave it asleep; the same level on pair B (selected) must wake it with src_bus.
// Before the fix the wake-up detector sampled i_can_rx (pair A) whatever bus_sel was.
module tb_sys_wakeb;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_WAKE = 16'h2C, R_WKSRC = 16'hF8;
  localparam logic [31:0] SLEEP_REQ = 32'h00002000, BUS_SEL = 32'h00004000;
  localparam logic [31:0] WAKE_BUS = 32'h2, TRCV_ON = 32'h4, WAKE_ACK = 32'h1;
  localparam int WUP = 20, DLY = 10;                 // wup_len 20: 20 x 8 x 25 ns = 4 us

  logic [31:0] v;

  task automatic sleep_b(input string tag);
    set_ctrl(2, OPTS | BUS_SEL | SLEEP_REQ);
    #100000;
    rd(2, R_STS, v);
    chk(v[6] === 1'b1, $sformatf("%s: cfd_sts %h, N2 is not asleep", tag, v));
    rd(2, R_WKSRC, v);
    chk(v[2:0] === 3'd0 && n2.o_wake_req === 1'b0, $sformatf("%s: a wake-up source is set before any pulse (%h)", tag, v));
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    // N0 and N1 stay in INIT so that they do not answer the dominant pulses on pair A with error flags
    set_ctrl(0, OPTS | 32'h1); set_ctrl(1, OPTS | 32'h1);
    // configuration window of N2: pair B selected, transceiver on, wake-up by a dominant level on
    set_ctrl(2, OPTS | BUS_SEL | 32'h3);
    n_apb_write(2, R_WAKE, TRCV_ON | WAKE_BUS | (32'(WUP) << 4) | (32'(DLY) << 12));
    set_ctrl(2, OPTS | BUS_SEL | 32'h1);
    set_ctrl(2, OPTS | BUS_SEL);
    #100000;
    rd(2, R_CTRL, v);
    chk(v[14] === 1'b1, $sformatf("cfd_ctrl %h: bus_sel not set", v));
    chk(n2.dut.w_bus_sel === 1'b1, "the power controller does not select pair B");

    case_begin("SYS-C-19b", "a dominant level on the pair that is not selected does not wake the node");
    sleep_b("pair A pulse");
    inj_dom = 1'b1; #6000; inj_dom = 1'b0;
    #20000;
    chk(n2.o_wake_req === 1'b0, "o_wake_req raised by a 6 us dominant level on pair A while pair B is selected");
    rd(2, R_WKSRC, v);
    chk(v[0] === 1'b0, $sformatf("cfd_wksrc %h: src_bus set by pair A while pair B is selected", v));
    case_end();

    case_begin("SYS-C-19b", "a dominant level on the selected pair wakes the node");
    // a glitch shorter than wup_len first
    n2.can_rx_b = 1'b0; #3000; n2.can_rx_b = 1'b1;
    #20000;
    chk(n2.o_wake_req === 1'b0, "o_wake_req raised by a 3 us dominant pulse on pair B (wup_len 4 us)");
    n2.can_rx_b = 1'b0; #6000; n2.can_rx_b = 1'b1;
    #20000;
    chk(n2.o_wake_req === 1'b1, "o_wake_req not raised by a 6 us dominant level on the selected pair B");
    rd(2, R_WKSRC, v);
    chk(v[0] === 1'b1 && v[1] === 1'b0, $sformatf("cfd_wksrc %h, expected src_bus only", v));
    n_apb_write(2, R_WAKE, TRCV_ON | WAKE_BUS | WAKE_ACK | (32'(WUP) << 4) | (32'(DLY) << 12));
    #4000;
    chk(n2.o_wake_req === 1'b0, "o_wake_req still high after the acknowledge");
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

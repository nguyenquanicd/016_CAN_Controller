`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_sys_esi (SYS-F-ESI, review finding F-7)
// Purpose   : the ESI bit of an FD frame is sent recessive when the ESI bit of the Tx element (the LLC frame) is set,
//             also by an error-active node; otherwise it shows the error state of the transmitter.
// Priority  : medium - a gateway that forwards a frame of an error-passive node must repeat its ESI; before the
//             fix the ESI of the Tx element was ignored and an error-active node always sent it dominant.
// Config    : three nodes, fdoe+brse, nominal 500 kbit/s, data 2 Mbit/s, no TDC, equal clocks.
// Flow      : A N1 (error active) sends an FD frame with element ESI = 1; B the same frame with element ESI = 0;
//             C N1 made error passive (TEC 140) sends it with element ESI = 0; D a Classic frame with element ESI = 1.
// Checks    : C1 N0 and N2 receive A with ESI = 1 and the right content
//             C2 N0 and N2 receive B with ESI = 0
//             C3 N0 and N2 receive C with ESI = 1 (error-passive transmitter)
//             C4 the frame D is received intact (a Classic frame has no ESI bit: element ESI ignored, Rx ESI = 0)
//             C5 each frame is sent once and stored once (no error on the bus), N1 TEC 0 after A and B
// Oracle    : ISO 11898-1:2024 6.6.11.3 (ESI of the LLC frame, error state), HDS Tx and Rx element word 0 bit 31.
// Defect    : element ESI ignored (only the error state sent).
// Replay    : python verification/env/run_system.py tb_sys_esi
// Waveform  : not captured (received elements in the log)
// ---------------------------------------------------------------------------------------------------------------
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
module tb_sys_esi;
`include "sys_env.svh"

  task automatic rx_esi(input int r, input string who, input frame_t f, input logic esi);
    logic got;
    logic [31:0] w0, w1, w2;
    logic [511:0] d;
    n_rx0_pop(r, got, w0, w1, w2, d);
    chk(got, $sformatf("%s: no element in Rx FIFO 0", who));
    if (got) begin
      check_rx(who, f, w0, w1, w2, d);
      chk(w0[31] === esi, $sformatf("%s: received ESI %b, expected %b (ISO 6.6.11.3)", who, w0[31], esi));
    end
  endtask

  task automatic one(input string tag, input frame_t f, input logic elem_esi, input logic exp_esi);
    logic ok;
    int fr0;
    fr0 = frames_on_bus();
    n_put_tx(1, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h0E50);
    n1.mem[n1.TXB_BASE][31] = elem_esi;
    n_tx_request(1, 32'd1);
    n_wait_tx_done(1, 0, 2000000, ok);
    chk(ok, $sformatf("%s: N1 buffer 0 did not complete", tag));
    #40000;
    chk(frames_on_bus() - fr0 == 1, $sformatf("%s: %0d frames on the bus, expected 1", tag, frames_on_bus() - fr0));
    rx_esi(0, $sformatf("%s N0", tag), f, exp_esi);
    rx_esi(2, $sformatf("%s N2", tag), f, exp_esi);
    expect_rx_empty(0, $sformatf("%s N0 single copy", tag));
    expect_rx_empty(2, $sformatf("%s N2 single copy", tag));
  endtask

  initial begin
    int tec, rec;
    frame_t f;
    #2000;
    fork
      n_configure(0, 32'h000000C0, 2, 8'd0);
      n_configure(1, 32'h000000C0, 2, 8'd0);
      n_configure(2, 32'h000000C0, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-F-ESI", "ESI of the Tx element and of the error state (ISO 6.6.11.3)");
    f = mk_fd(11'h3A1, 4'd9, 1'b1);
    one("A active, element ESI 1", f, 1'b1, 1'b1);
    one("B active, element ESI 0", f, 1'b0, 1'b0);
    n_ecnt(1, tec, rec);
    chk(tec == 0, $sformatf("N1 TEC %0d after A and B, expected 0 (no error on the bus)", tec));
    n1.dut.u_eml.reg_tec = 9'd140;
    #4000;
    one("C passive, element ESI 0", f, 1'b0, 1'b1);
    n1.dut.u_eml.reg_tec = 9'd0;
    #4000;
    f = mk_std(11'h3A2, 4'd4, 1'b0);
    one("D Classic, element ESI 1", f, 1'b1, 1'b0);
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #100000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

`timescale 1ns/1ps
`ifndef LBK_NAME
`define LBK_NAME tb_sys_lbkfd
`endif
`ifndef DATA_MBIT
`define DATA_MBIT 2
`endif
`ifndef FD_OPTS
`define FD_OPTS 32'h000000C0      // fdoe (bit 6) and brse (bit 7); tdc_ena is bit 11
`endif
`ifndef FD_TDCO
`define FD_TDCO 8'd0
`endif
`ifndef BUS_D0
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`endif
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Loopback of FD frames with bit rate switch (DEC-125, DEC-145): internal loopback (the pins stay recessive, the node reads
// its own bits) and external loopback (the frame goes on the bus and is also stored by the sender), with the transmitter delay
// compensation on or off depending on the build (the wrapper tb_sys_lbkfd5.sv: 5 Mbit/s, TDC on, bus delay of 60 ns).
module `LBK_NAME;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [31:0] M_LBK_INT = 32'h10, M_LBK_EXT = 32'h20, FDO = `FD_OPTS;

  frame_t f, g;
  logic ok;
  int fr0, fa0, tec0, tec1, rec0, rec1, tmp;
  logic [31:0] r;
  logic [2:0] lec0;

  task automatic send0(input frame_t fr, input logic [15:0] m, output logic done);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 3000000, done);
    #60000;
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, FDO, `DATA_MBIT, `FD_TDCO);
      n_configure(1, FDO, `DATA_MBIT, `FD_TDCO);
      n_configure(2, FDO, `DATA_MBIT, `FD_TDCO);
    join
    #40000;
    f = mk_fd(11'h3A0, 4'd10, 1'b1); f.data = {64{8'h96}};     // 16 bytes with BRS
    g = mk_fd(11'h3A1, 4'd13, 1'b1); g.data = {64{8'h6B}};     // 32 bytes with BRS

    case_begin("SYS-C-18l", "internal loopback of an FD frame with BRS");
    reopen(0, FDO, FDO | M_LBK_INT);
    n_ecnt(0, tec0, rec0); rd(0, R_LEC, r); lec0 = r[2:0];
    fr0 = frames_on_bus(); fa0 = tx0_falls;
    send0(f, 16'hE000, ok);
    chk(ok, "internal loopback: the transmission did not complete without an ACK");
    chk(frames_on_bus() == fr0, $sformatf("internal loopback: %0d frames on the bus, expected none", frames_on_bus() - fr0));
    chk(tx0_falls == fa0, $sformatf("internal loopback: o_can_tx fell %0d times, expected 0", tx0_falls - fa0));
    expect_rx(0, "internal loopback FD N0 stores its own frame", f);
    expect_rx_empty(1, "internal loopback FD N1"); expect_rx_empty(2, "internal loopback FD N2");
    n_ecnt(0, tec1, rec1); rd(0, R_LEC, r);
    chk(tec1 == (tec0 > 0 ? tec0 - 1 : 0) && rec1 == rec0 && r[2:0] == lec0,
        $sformatf("internal loopback FD: TEC %0d -> %0d, REC %0d -> %0d, lec %0d -> %0d (a bit error of the TDC would show here)", tec0, tec1, rec0, rec1, lec0, r[2:0]));
    send0(g, 16'hE001, ok);                                    // a second frame in a row
    chk(ok, "internal loopback: the second FD frame did not complete");
    expect_rx(0, "internal loopback FD N0 stores the second frame", g);
    reopen(0, FDO | M_LBK_INT, FDO);
    case_end();

    case_begin("SYS-C-18l", "external loopback of an FD frame with BRS");
    reopen(0, FDO, FDO | M_LBK_EXT);
    n_ecnt(0, tec0, rec0); rd(0, R_LEC, r); lec0 = r[2:0];
    fr0 = frames_on_bus();
    send0(f, 16'hE010, ok);
    chk(ok, "external loopback: the transmission did not complete");
    chk(frames_on_bus() - fr0 == 1, $sformatf("external loopback: %0d frames on the bus, expected 1", frames_on_bus() - fr0));
    expect_rx(0, "external loopback FD N0 stores its own frame", f);
    expect_rx(1, "external loopback FD N1", f); expect_rx(2, "external loopback FD N2", f);
    n_ecnt(0, tec1, rec1); rd(0, R_LEC, r);
    chk(tec1 == (tec0 > 0 ? tec0 - 1 : 0) && rec1 == rec0 && r[2:0] == lec0, $sformatf("external loopback FD: TEC %0d -> %0d, REC %0d -> %0d, lec %0d -> %0d", tec0, tec1, rec0, rec1, lec0, r[2:0]));
    reopen(0, FDO | M_LBK_EXT, FDO);
    case_end();

    case_begin("SYS-C-18l", "a normal FD frame after the loopbacks");
    send0(g, 16'hE020, ok);
    chk(ok, "after the loopbacks N0 could not send a normal FD frame");
    expect_rx(1, "after the loopbacks FD N1", g); expect_rx(2, "after the loopbacks FD N2", g);
    expect_rx_empty(0, "after the loopbacks FD N0 (the own frame is not stored in the normal mode)");
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-49 (TEST-142): functions that every build must have and that the other tests check only in the default
// build. The test runs in every configuration of config_sweep.txt; the expected values follow the build defines.
//   Q1  a rejected nominal timing tuple (7 tq, HDS 10.6.4 and cfd_sts.cfg_fix): the node stays in INIT, cfd_ctrl.init reads 1,
//       the bus is not driven; with the corrected tuple the node starts and takes part in the traffic
//   Q2  FD builds: an FD frame with bit rate switch in internal loopback with the delay compensation on: the receive pin gives
//       no edge, so the measurement ends at the 127th count (HDS section 7, TDC measurement timeout): tdc_to is set, tdcv is
//       not loaded, the frame is completed and stored, nothing on the bus, no error counted
//   Q3  the frame after both cases is sent and received by all nodes, all error counters 0
module tb_sys_cfgq;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam bit FD = `FD_EN_N;
  localparam logic [31:0] OP = OPTS | (FD ? 32'hC0 : 32'h0);
  localparam logic [31:0] TDC_LBK = 32'h810;                    // tdc_ena (bit 11), internal loopback (bit 4)
  localparam logic [15:0] R_NBT = 16'h14, R_TDC = 16'h1C, R_TIRQ_RAW = 16'h260;
  localparam int NB = (`DATA_MAX_N < 16) ? `DATA_MAX_N : 16;
  logic [31:0] v, c, nbt0, tdc0;
  logic ok;
  frame_t f;
  int tec, rec, fr0, fa2, falls2 = 0;
  always @(negedge tx2) falls2++;

  initial begin
    #2000;
    fork n_configure(0, OP, 2, 8'd0); n_configure(1, OP, 2, 8'd0); n_configure(2, OP, 2, 8'd0); join
    #60000;

    case_begin("SYS-C-49 Q1", "rejected timing tuple");
    rd(2, R_NBT, nbt0);
    set_ctrl(2, OP | 32'h3); #4000; n_apb_write(2, R_NBT, {7'd1, 7'd0, 9'd2, 9'd0});
    n_apb_write(2, R_CTRL, OP); #60000;
    rd(2, R_CTRL, c); rd(2, R_STS, v);
    chk(c[0] === 1'b1, $sformatf("cfd_ctrl %h: init reads 0 after a rejected tuple", c));
    chk(v[2] === 1'b1 && v[13] === 1'b1, $sformatf("cfd_sts %h: expected init_ack 1 and cfg_fix 1", v));
    fa2 = falls2; f = mk_std(11'h1A1, 4'd3, 1'b0); send_frame(0, 0, f, 16'h1); #20000;
    expect_rx(1, "Q1: N1", f); expect_rx_empty(2, "Q1: N2 in INIT");
    chk(falls2 == fa2, $sformatf("Q1: N2 drove the bus %0d times in INIT", falls2 - fa2));
    n_apb_write(2, R_CTRL, OP | 32'h3); #4000; n_apb_write(2, R_NBT, nbt0); n_apb_write(2, R_CTRL, OP); #100000;
    rd(2, R_CTRL, c); rd(2, R_STS, v);
    chk(c[0] === 1'b0 && v[2] === 1'b0 && v[13] === 1'b0, $sformatf("cfd_ctrl %h, cfd_sts %h: no start with the corrected tuple", c, v));
    case_end();

    if (FD) begin
      case_begin("SYS-C-49 Q2", "delay compensation without an edge on the receive pin");
      reopen(0, OP, OP | TDC_LBK);
      n_apb_write(0, R_TIRQ_RAW, 32'h1); rd(0, R_TIRQ_RAW, v); chk(v[0] === 1'b0, $sformatf("set-up: tdc_to %h not cleared", v));
      rd(0, R_TDC, tdc0);
      fr0 = frames_on_bus(); fa2 = tx0_falls;
      f = mk_fd(11'h3A0, 4'(dlc_of(NB)), 1'b1);
      send_frame(0, 0, f, 16'h2); #60000;
      chk(frames_on_bus() == fr0 && tx0_falls == fa2, "Q2: the internal loopback frame is on the bus");
      expect_rx(0, "Q2: N0 stores its own frame", f);
      rd(0, R_TIRQ_RAW, v); chk(v[0] === 1'b1, $sformatf("Q2: tdc_to %h, expected 1 (no edge within 127 counts)", v));
      rd(0, R_TDC, v); chk(v[21:15] === tdc0[21:15], $sformatf("Q2: tdcv %0d after a measurement timeout, before %0d", v[21:15], tdc0[21:15]));
      n_ecnt(0, tec, rec); chk(tec == 0 && rec == 0, $sformatf("Q2: TEC %0d REC %0d", tec, rec));
      reopen(0, OP | TDC_LBK, OP);
      case_end();
    end

    case_begin("SYS-C-49 Q3", "traffic after the cases");
    f = FD ? mk_fd(11'h2B4, 4'(dlc_of(NB)), 1'b1) : mk_std(11'h2B4, 4'd8, 1'b0);
    send_frame(2, 0, f, 16'h3); #20000;
    expect_rx(0, "Q3: N0", f); expect_rx(1, "Q3: N1", f);
    for (int n = 0; n < 3; n++) begin n_ecnt(n, tec, rec); chk(tec == 0 && rec == 0, $sformatf("Q3: N%0d TEC %0d REC %0d", n, tec, rec)); end
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL watchdog"); $finish; end
  function automatic int dlc_of(input int nb);
    return (nb == 12) ? 9 : (nb == 16) ? 10 : nb;
  endfunction
endmodule

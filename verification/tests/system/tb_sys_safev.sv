`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Testcase  : tb_sys_safev (SYS-C-20v). Build with -DSAF_MASK_N=33 (RAM and counter compare).
// Purpose   : real safety events, not the injection path: the counter compare (TEC of N2 forced so that it differs
//             from its mirror) and the message RAM error inputs (corrected, uncorrectable). REQ-SAFE-001, REQ-SAFE-007,
//             reactions of REQ-SAFE-006, WF-070.
// Checks    : C1 reset values of cfd_saf_rct: ram_cor report, ram_unc stop, cnt_cmp stop
//             C2 counter compare: no flag with cnt_chk_en = 0; with it, cnt_cmp, o_saf_err and INIT set (stop reaction)
//             C3 corrected RAM error: no flag with ram_chk_en = 0; with it, ram_cor only, o_saf_err, INIT not set, and
//                the frame is stored and correct
//             C4 uncorrectable RAM error: ram_unc and INIT set (stop reaction)
// Not checked: o_saf_err for the uncorrectable error; the interrupt of any safety flag; the timing of the stop
//             (REQ-SAFE-006: within one CLK-CAN edge). The check "o_can_tx recessive after the stop" is made on an
//             idle bus, where o_can_tx is recessive anyway, so it cannot fail; a stop during a frame is not tested.
//             The state compare (st_cmp) and the other mechanisms are not built here.
// Replay    : python verification/env/run_system.py tb_sys_safev
module tb_sys_safev;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318;
  localparam logic [31:0] CNT_CHK_EN = 32'h8, RAM_CHK_EN = 32'h20;

  frame_t f;
  logic ok, got;
  logic [31:0] v, rct, w0, w1, w2;
  logic [511:0] d;

  // the enables of cfd_saf_ctrl are written in the configuration window
  task automatic saf_enable(input logic [31:0] bits);
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_SAF_CTRL, bits);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
  endtask
  task automatic clear_all();
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(0, got, w0, w1, w2, d); while (got);
  endtask
  task automatic send0(input frame_t fr, input logic [15:0] m);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #60000;
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    f = pat(11'h3B0, 4'd4);
    rd(2, R_SAF_RCT, rct);

    case_begin("SYS-C-20v", "reset values of the reactions");
    $display("  cfd_saf_rct %h", rct);
    chk(rct[0] === 1'b0, $sformatf("r_ram_cor %b, expected report only", rct[0]));
    chk(rct[1] === 1'b1, $sformatf("r_ram_unc %b, expected stop", rct[1]));
    chk(rct[5] === 1'b1, $sformatf("r_cnt_cmp %b, expected stop (WF-070)", rct[5]));
    case_end();

    case_begin("SYS-C-20v", "counter compare");
    // a difference between the main counter and its mirror, with the mechanism not enabled: no flag
    n2.dut.u_eml.reg_tec = 9'd7;
    #4000;
    rd(2, R_SAF_STS, v);
    chk(v[5] === 1'b0, $sformatf("cnt_cmp set (%h) although cnt_chk_en is 0", v));
    saf_enable(CNT_CHK_EN);
    n2.dut.u_eml.reg_tec = 9'd11;
    #6000;
    rd(2, R_SAF_STS, v);
    chk(v[5] === 1'b1, $sformatf("cfd_saf_sts %h: cnt_cmp not set by a counter difference", v));
    chk(n2.o_saf_err === 1'b1, "o_saf_err not raised by the counter compare");
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b1, $sformatf("cfd_ctrl %h: INIT not set although r_cnt_cmp is stop", v));
    chk(n2.o_can_tx === 1'b1, "o_can_tx not recessive after the stop reaction");
    clear_all();
    saf_enable(32'd0);
    case_end();

    case_begin("SYS-C-20v", "message RAM errors");
    // corrected error, mechanism off: no flag
    n2.mram_err_cor = 1'b1;
    send0(f, 16'hF000);
    n2.mram_err_cor = 1'b0;
    rd(2, R_SAF_STS, v);
    chk(v[1:0] === 2'b00, $sformatf("ram flag set (%h) although ram_chk_en is 0", v));
    clear_all();
    saf_enable(RAM_CHK_EN);
    // corrected error, mechanism on: flag and o_saf_err, no stop, the frame is stored
    n2.mram_err_cor = 1'b1;
    send0(f, 16'hF001);
    n2.mram_err_cor = 1'b0;
    rd(2, R_SAF_STS, v);
    chk(v[0] === 1'b1 && v[1] === 1'b0, $sformatf("cfd_saf_sts %h: expected ram_cor only", v));
    chk(n2.o_saf_err === 1'b1, "o_saf_err not raised by the corrected error");
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b0, $sformatf("cfd_ctrl %h: INIT set by a report-only fault", v));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got, "the frame was not stored after a corrected RAM error");
    if (got) check_rx("corrected RAM error N2", f, w0, w1, w2, d);
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    // uncorrectable error: flag and stop
    n2.mram_err_unc = 1'b1;
    send0(f, 16'hF002);
    n2.mram_err_unc = 1'b0;
    rd(2, R_SAF_STS, v);
    chk(v[1] === 1'b1, $sformatf("cfd_saf_sts %h: ram_unc not set", v));
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b1, $sformatf("cfd_ctrl %h: INIT not set although r_ram_unc is stop", v));
    clear_all();
    saf_enable(32'd0);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #40000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

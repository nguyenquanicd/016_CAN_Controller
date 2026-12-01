`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-34 of section 15.5 (duplicate frame state with compare, SM-07, REQ-SAFE-007, TBD-060).
// Build with -DSAF_MASK_N=2112 (bit 6 frame state compare, bit 11 injection). N0 has fsm_chk_en set (in a second configuration window) and the
// reaction of st_cmp on report only. A flip of one bit of the duplicate register sets st_cmp (bit 6 of cfd_saf_sts) only while the check is on;
// a clean run with traffic gives no flag.
module tb_sys_fsmc;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318;
  logic [31:0] v;
  frame_t f;
  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-34", "duplicate frame state");
    // check off: a flip of the duplicate is not reported
    n0.dut.u_bsp.gen_fsm_dup.reg_fsm_dup_n[0] = ~n0.dut.u_bsp.gen_fsm_dup.reg_fsm_dup_n[0];
    #200;
    rd(0, R_SAF_STS, v);
    chk(v[6] === 1'b0, $sformatf("st_cmp %b with the check off, expected 0", v[6]));
    set_ctrl(0, OPTS | 32'h3);
    n_apb_write(0, R_SAF_RCT, 32'd0);
    n_apb_write(0, R_SAF_CTRL, 32'h40);                      // fsm_chk_en (bit 6)
    set_ctrl(0, OPTS | 32'h1);
    set_ctrl(0, OPTS);
    #60000;
    f = mk_std(11'h123, 4'd4, 1'b0);
    send_frame(0, 0, f, 16'h0001);
    #20000;
    expect_rx(1, "N1", f);
    rd(0, R_SAF_STS, v);
    chk(v[6] === 1'b0, $sformatf("st_cmp %b after a clean frame, expected 0", v[6]));
    n0.dut.u_bsp.gen_fsm_dup.reg_fsm_dup_n[2] = ~n0.dut.u_bsp.gen_fsm_dup.reg_fsm_dup_n[2];
    #2000;
    rd(0, R_SAF_STS, v);
    chk(v[6] === 1'b1, $sformatf("st_cmp %b after a flipped bit of the duplicate, expected 1", v[6]));
    n_apb_write(0, R_SAF_STS, 32'h40);
    #2000;
    rd(0, R_SAF_STS, v);
    chk(v[6] === 1'b0, $sformatf("st_cmp %b after the clear, expected 0 (the duplicate follows the state again)", v[6]));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #3000000; $display("TB FAIL watchdog"); $finish; end
endmodule

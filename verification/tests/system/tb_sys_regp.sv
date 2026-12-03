`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-35 of section 15.5 (parity of the configuration registers, SM-03, REQ-SAFE-003, TBD-060).
// Build with -DSAF_MASK_N=2052 (bit 2 register parity, bit 11 injection). N0 has par_chk_en set (in a configuration window) and the reaction
// of reg_par on report only. Checks: normal register writes and traffic give no flag; one flipped bit of a configuration register
// (cfd_nbt.nprop) sets reg_par (bit 3 of cfd_saf_sts) while the check is on and the register is not rewritten; the flag is set again after
// a clear while the bit is wrong; a rewrite of the register in a new window stores the new parity and the flag stays clear.
module tb_sys_regp;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318, R_NBT = 16'h14;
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
    case_begin("SYS-C-35", "parity of the configuration registers");
    set_ctrl(0, OPTS | 32'h3);
    n_apb_write(0, R_SAF_RCT, 32'd0);
    n_apb_write(0, R_SAF_CTRL, 32'h2);                       // par_chk_en (bit 1)
    set_ctrl(0, OPTS | 32'h1);
    set_ctrl(0, OPTS);
    #60000;
    f = mk_std(11'h123, 4'd4, 1'b0);
    send_frame(0, 0, f, 16'h0001);
    #20000;
    expect_rx(1, "N1", f);
    rd(0, R_SAF_STS, v);
    chk(v[3] === 1'b0, $sformatf("reg_par %b after normal writes and a frame, expected 0", v[3]));
    n0.dut.u_csr.reg_cfd_nbt_nprop[3] = ~n0.dut.u_csr.reg_cfd_nbt_nprop[3];
    #2000;
    rd(0, R_SAF_STS, v);
    chk(v[3] === 1'b1, $sformatf("reg_par %b after a flipped register bit, expected 1", v[3]));
    n_apb_write(0, R_SAF_STS, 32'h8);
    #2000;
    rd(0, R_SAF_STS, v);
    chk(v[3] === 1'b1, $sformatf("reg_par %b after the clear while the bit is still wrong, expected 1", v[3]));
    n0.dut.u_csr.reg_cfd_nbt_nprop[3] = ~n0.dut.u_csr.reg_cfd_nbt_nprop[3];
    n_apb_write(0, R_SAF_STS, 32'h8);
    #2000;
    rd(0, R_SAF_STS, v);
    chk(v[3] === 1'b0, $sformatf("reg_par %b after the bit is right again and the clear, expected 0", v[3]));
    set_ctrl(0, OPTS | 32'h3);
    n_apb_write(0, R_NBT, (32'd9 << 25) | (32'd29 << 18) | (32'd38 << 9) | 32'd0);
    set_ctrl(0, OPTS | 32'h1);
    set_ctrl(0, OPTS);
    #60000;
    rd(0, R_SAF_STS, v);
    chk(v[3] === 1'b0, $sformatf("reg_par %b after a rewrite of a configuration register, expected 0", v[3]));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #3000000; $display("TB FAIL watchdog"); $finish; end
endmodule

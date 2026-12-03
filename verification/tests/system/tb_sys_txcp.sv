`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-32 of section 15.5 (parity of the Tx key cache, SM-12, REQ-SAFE-008, TBD-060).
// Build with -DTT_EN_N=1 -DSAF_MASK_N=2304 (bit 8 Tx key cache parity, bit 11 injection). N0 has txc_chk_en set, the reaction of txc_par on report
// only and tt_mode 1 (TT configuration): no ordinary buffer is a candidate, so the requested buffers stay in the key cache, which a message
// buffer does not do in the normal mode (it is selected at once). Buffers 0 and 1 are requested and load into the key cache; a clean cache
// gives no flag; one bit of the key word of buffer 0 is flipped: the flag txc_par (bit 9 of cfd_saf_sts) is set and stays set while the entry
// is wrong (a write of 1 clears it and it is set again by the next scan); the entry takes no part in the arbitration (w_key_bad).
module tb_sys_txcp;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318, R_TXB_REQ = 16'hA0;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got;
  int ids [0:31];
  int nid;
  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-32", "Tx key cache parity");
    set_ctrl(0, OPTS | 32'h3);
    n_apb_write(0, R_SAF_RCT, 32'd0);                       // report only
    n_apb_write(0, R_SAF_CTRL, 32'h80);                     // txc_chk_en (bit 7), protected: INIT and CCE
    n_apb_write(0, 16'h70, (32'd0 << 16) | 32'h380);        // cfd_trig_cfg: no trigger
    n_apb_write(0, 16'h200, 32'd1);                         // cfd_tt_cfg: tt_mode 1 (TT configuration)
    set_ctrl(0, OPTS | 32'h1);
    set_ctrl(0, OPTS);
    #60000;
    n0.put_tx(0, {11'h100, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'hA0, 16'h0100);
    n0.put_tx(1, {11'h101, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'hA1, 16'h0101);
    n_apb_write(0, R_TXB_REQ, 32'h3);
    begin
      int k;
      k = 0;
      while (!(n0.dut.u_txh.reg_cache_valid[0] && n0.dut.u_txh.reg_cache_valid[1]) && k < 200) begin #1000; k++; end
      chk(n0.dut.u_txh.reg_cache_valid[0] && n0.dut.u_txh.reg_cache_valid[1], "both buffers of N0 are in the key cache");
    end
    rd(0, R_SAF_STS, v);
    chk(v[9] == 1'b0, $sformatf("txc_par %b with a clean cache, expected 0", v[9]));
    chk(n0.dut.u_txh.w_key_bad == '0, "no entry is bad before the corruption");
    n0.dut.u_txh.reg_header0[0][20] = ~n0.dut.u_txh.reg_header0[0][20];     // one flipped bit in the key of buffer 0
    #5000;
    rd(0, R_SAF_STS, v);
    chk(v[9] == 1'b1, $sformatf("txc_par %b after one flipped bit, expected 1", v[9]));
    chk(n0.dut.u_txh.w_key_bad[0] === 1'b1 && n0.dut.u_txh.w_key_bad[1] === 1'b0, $sformatf("bad entries %b, expected only buffer 0", n0.dut.u_txh.w_key_bad[1:0]));
    n_apb_write(0, R_SAF_STS, 32'h200);                      // clear the flag (write 1 to bit 9)
    #5000;
    rd(0, R_SAF_STS, v);
    chk(v[9] == 1'b1, $sformatf("txc_par %b after the clear while the entry is still wrong, expected 1 (set again by the next scan)", v[9]));
    n0.dut.u_txh.reg_header0[0][20] = ~n0.dut.u_txh.reg_header0[0][20];     // the entry is right again
    n_apb_write(0, R_SAF_STS, 32'h200);
    #5000;
    rd(0, R_SAF_STS, v);
    chk(v[9] == 1'b0 && n0.dut.u_txh.w_key_bad == '0, $sformatf("txc_par %b after the entry is right again and the clear, expected 0", v[9]));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #6000000; $display("TB FAIL watchdog"); $finish; end
endmodule

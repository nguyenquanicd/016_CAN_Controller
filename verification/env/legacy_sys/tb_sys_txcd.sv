`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-32 of section 15.5 (parity of the Tx key cache, SM-12, REQ-SAFE-008, TBD-060).
// Build with -DSAF_MASK_N=2304 (bit 8 Tx key cache parity, bit 11 injection). N0 has txc_chk_en set and the reaction of txc_par on report only.
// N1 holds the bus with four frames of identifier 0 sent back to back; N0 requests its buffer 2 (identifier 0x050), which goes to the frame
// engine and loses every arbitration, and then its buffers 0 (identifier 0x100) and 1 (0x101), which wait in the key cache. One bit of the key word of buffer 0 is flipped there. Expected: the flag
// txc_par (bit 9 of cfd_saf_sts) is set, the buffer 0 is never sent (it takes no part in the arbitration), the buffer 1 is sent after the frames
// of N1 and of buffer 2. A clean run before the corruption has no flag.
module tb_sys_txcd;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318, R_TXB_REQ = 16'hA0;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got;
  int ids [0:31];
  int nid;
  always @(n0.dut.u_txh.reg_cache_valid or n0.dut.u_txh.reg_state) $display("DBG %0t valid %b state %0d", $time, n0.dut.u_txh.reg_cache_valid[3:0], n0.dut.u_txh.reg_state);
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
    set_ctrl(0, OPTS | 32'h1);
    set_ctrl(0, OPTS);
    #60000;
    for (int b = 0; b < 4; b++) n1.put_tx(b, {11'h000, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h11, 16'h0100 + b);
    n0.put_tx(0, {11'h100, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'hA0, 16'h0100);
    n0.put_tx(1, {11'h101, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'hA1, 16'h0101);
    n0.put_tx(2, {11'h050, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'hA2, 16'h0050);
    n_apb_write(1, R_TXB_REQ, 32'hF);
    n_apb_write(0, R_TXB_REQ, 32'h4);                        // buffer 2 (the lowest identifier) goes to the frame engine and waits there
    #20000;
    n_apb_write(0, R_TXB_REQ, 32'h3);                        // buffers 0 and 1 stay in the key cache
    // wait until both entries are in the key cache, then check the clean state
    begin
      int k;
      k = 0;
      while (!(n0.dut.u_txh.reg_cache_valid[0] && n0.dut.u_txh.reg_cache_valid[1]) && k < 200) begin #1000; k++; end
      chk(n0.dut.u_txh.reg_cache_valid[0] && n0.dut.u_txh.reg_cache_valid[1], "both buffers of N0 are in the key cache");
    end
    rd(0, R_SAF_STS, v);
    chk(v[9] == 1'b0, $sformatf("txc_par %b with a clean cache, expected 0", v[9]));
    n0.dut.u_txh.reg_header0[0][20] = ~n0.dut.u_txh.reg_header0[0][20];     // one flipped bit in the key of buffer 0
    #5000;
    rd(0, R_SAF_STS, v);
    chk(v[9] == 1'b1, $sformatf("txc_par %b after one flipped bit, expected 1", v[9]));
    // all frames done
    #800000;
    nid = 0;
    do begin
      n_rx0_pop(2, got, w0, w1, w2, d);
      if (got && nid < 32) begin ids[nid] = int'(w0[28:18]); $display("  frame %0d: id %h", nid, ids[nid]); nid++; end
    end while (got);
    begin
      int n0id, n101, n100, n050;
      n0id = 0; n101 = 0; n100 = 0; n050 = 0;
      for (int i = 0; i < nid; i++) begin
        if (ids[i] == 11'h000) n0id++;
        if (ids[i] == 11'h101) n101++;
        if (ids[i] == 11'h100) n100++;
        if (ids[i] == 11'h050) n050++;
      end
      chk(n0id == 4, $sformatf("%0d frames of N1, expected 4", n0id));
      chk(n050 == 1, $sformatf("%0d frames 0x050 of buffer 2, expected 1", n050));
      chk(n101 == 1, $sformatf("%0d frames 0x101 of buffer 1, expected 1", n101));
      chk(n100 == 0, $sformatf("%0d frames 0x100 of the buffer with the wrong key, expected 0 (it takes no part in the arbitration)", n100));
    end
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #6000000; $display("TB FAIL watchdog"); $finish; end
endmodule

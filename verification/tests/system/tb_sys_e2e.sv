`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-37 of section 15.5 (end-to-end signature of the frame data, SM-08, REQ-SAFE-004, TBD-060).
// Build with -DSAF_MASK_N=128 (bit 7: E2E). Add -DVCD_N=1 to write e2e.vcd (short windows around each fault, e2e_wave.svh).
// N0 transmits, N1 receives; both have e2e_chk_en (bit 4 of cfd_saf_ctrl) set and the reaction of e2e_err on report only. The flag e2e_err is bit 7 of cfd_saf_sts.
// A fault is a flipped bit written into a flop of the DUT by the testbench, at a fixed point of the data path:
//   E1  Tx bundle in the CDC destination register (BUS to CAN)        expected: flag in N0 (the CDC check), not in N1
//   E2  Tx buffer of the frame engine while it holds the frame        expected: flag in N0 (the hold check)
//   E3  memory of the Rx FIFO (CAN to BUS)                            expected: flag in N1 (the Rx handler check)
//   E4  frame register of the Rx handler                              expected: flag in N1
//   E5  write data register of the Message RAM arbiter                expected: flag in N1
//   E6  address register of the Message RAM arbiter                   expected: flag in N1
// Also: no flag in clean runs (8-byte classic frame and 64-byte FD frame), no flag while the run-time enable is off, flags clear and stay clear.
module tb_sys_e2e;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_RCT = 16'h318;
  localparam int FLG = 7;
  localparam logic [31:0] FO = OPTS | 32'h000000C0;   // fdoe and brse
  logic [31:0] v0, v1;
  frame_t f;
  logic got;
  logic [31:0] pw0, pw1, pw2;
  logic [511:0] pd;
  int di;                                             // scoreboard declaration of the frame corrupted on purpose (DEC-176)

`ifdef VCD_N
`include "e2e_wave.svh"
`else
  task automatic vcd_on(input string name); endtask
  task automatic vcd_off(); endtask
`endif

  task automatic flags(output logic [31:0] a, output logic [31:0] b);
    rd(0, R_SAF_STS, a);
    rd(1, R_SAF_STS, b);
  endtask
  task automatic clear_flags();
    n_apb_write(0, R_SAF_STS, 32'h80);
    n_apb_write(1, R_SAF_STS, 32'h80);
    #2000;
  endtask
  task automatic flush_rx();
    n_rx0_pop(1, got, pw0, pw1, pw2, pd);
    n_rx0_pop(1, got, pw0, pw1, pw2, pd);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, FO, 2, 8'd0);
      n_configure(1, FO, 2, 8'd0);
      n_configure(2, FO, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-37", "end-to-end signature of the frame data");

    // ---- E0: the check is off (run-time enable 0): a fault in the Tx bundle is not reported
    di = sb_declare_corrupt(11'h123, 1, "E0: one flipped bit of the Tx bundle in the CDC destination register");
    fork
      begin
        @(posedge n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_valid_dst);
        #3 n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_data_dst[133] = ~n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_data_dst[133];
      end
    join_none
    f = mk_std(11'h123, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0001);
    #20000;
    chk(sb_decl_hits(di) == 1, $sformatf("E0: %0d frames on the wire with one flipped data bit, expected 1", sb_decl_hits(di)));
    sb_declare_close(di);
    flush_rx();
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("E0: e2e_err of N0 is %b with the check off, expected 0", v0[FLG]));

    // ---- enable the check in N0 and N1, reaction on report only
    set_ctrl(0, FO | 32'h3);
    set_ctrl(1, FO | 32'h3);
    n_apb_write(0, R_SAF_RCT, 32'd0);
    n_apb_write(1, R_SAF_RCT, 32'd0);
    n_apb_write(0, R_SAF_CTRL, 32'h10);
    n_apb_write(1, R_SAF_CTRL, 32'h10);
    set_ctrl(0, FO | 32'h1);
    set_ctrl(1, FO | 32'h1);
    set_ctrl(0, FO);
    set_ctrl(1, FO);
    #60000;

    // ---- C1: clean runs, no flag (8-byte classic frame, 64-byte FD frame)
    f = mk_std(11'h124, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0002);
    #20000;
    expect_rx(1, "N1 (classic)", f);
    f = mk_fd(11'h125, 4'd15, 1'b1);
    send_frame(0, 1, f, 16'h0003);
    #20000;
    expect_rx(1, "N1 (FD 64 bytes)", f);
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("C1: e2e_err of N0 is %b in clean runs, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("C1: e2e_err of N1 is %b in clean runs, expected 0", v1[FLG]));

    // ---- E1: Tx bundle in the CDC destination register
    di = sb_declare_corrupt(11'h130, 1, "E1: one flipped bit of the Tx bundle in the CDC destination register");
    fork
      begin
        @(posedge n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_req_tgl);
        vcd_on("E1");
        @(posedge n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_valid_dst);
        #3 n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_data_dst[133] = ~n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_data_dst[133];
        #300 vcd_off();
      end
    join_none
    f = mk_std(11'h130, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0004);
    #20000;
    chk(sb_decl_hits(di) == 1, $sformatf("E1: %0d frames on the wire with one flipped data bit, expected 1", sb_decl_hits(di)));
    sb_declare_close(di);
    n_rx0_pop(1, got, pw0, pw1, pw2, pd);
    chk(got && (pd[63:0] !== f.data[63:0]), "E1: N1 should receive the corrupted payload (the fault is detected, not corrected)");
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("E1: e2e_err of N0 is %b after a fault in the CDC bundle, expected 1", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("E1: e2e_err of N1 is %b, expected 0 (the receiver data is consistent)", v1[FLG]));
    clear_flags();
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("E1: e2e_err of N0 is %b after the clear, expected 0", v0[FLG]));

    // ---- E2: Tx buffer of the frame engine
    di = sb_declare_corrupt(11'h131, 1, "E2: one flipped bit of the Tx buffer of the frame engine");
    fork
      begin
        @(posedge n0.dut.u_bsp.w_tx_accept);
        vcd_on("E2");
        @(posedge n0.dut.u_bsp.reg_tx_buf_valid);
        #3 n0.dut.u_bsp.reg_tx_payload[9] = ~n0.dut.u_bsp.reg_tx_payload[9];
        #300 vcd_off();
      end
    join_none
    f = mk_std(11'h131, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0005);
    #20000;
    chk(sb_decl_hits(di) == 1, $sformatf("E2: %0d frames on the wire with one flipped data bit, expected 1", sb_decl_hits(di)));
    sb_declare_close(di);
    flush_rx();
    flags(v0, v1);
    chk(v0[FLG] === 1'b1, $sformatf("E2: e2e_err of N0 is %b after a fault in the Tx buffer, expected 1", v0[FLG]));
    clear_flags();

    // ---- E3: memory of the Rx FIFO of N1
    fork
      begin
        @(posedge n1.dut.u_cdc.w_rx_frame_wr_en);
        vcd_on("E3");
        @(posedge n1.dut.u_cdc.i_clk_can);
        #3;
        for (int i = 0; i < 2; i++)
          n1.dut.u_cdc.u_vlsit_afifo_top.u_vlsit_afifo_mem.gen_array.reg_mem[i][200] =
            ~n1.dut.u_cdc.u_vlsit_afifo_top.u_vlsit_afifo_mem.gen_array.reg_mem[i][200];
        #300 vcd_off();
      end
    join_none
    f = mk_std(11'h132, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0006);
    #20000;
    flush_rx();
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("E3: e2e_err of N0 is %b, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b1, $sformatf("E3: e2e_err of N1 is %b after a fault in the Rx FIFO, expected 1", v1[FLG]));
    clear_flags();

    // ---- E4: frame register of the Rx handler of N1
    fork
      begin
        @(posedge n1.dut.u_cdc.o_rx_frame_valid_bus);
        vcd_on("E4");
        do @(posedge n1.dut.i_clk_bus); while (n1.dut.u_rxh.reg_state == 5'd0);
        #3 n1.dut.u_rxh.reg_frame_payload[9] = ~n1.dut.u_rxh.reg_frame_payload[9];
        #300 vcd_off();
      end
    join_none
    f = mk_std(11'h133, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0007);
    #20000;
    flush_rx();
    flags(v0, v1);
    chk(v1[FLG] === 1'b1, $sformatf("E4: e2e_err of N1 is %b after a fault in the Rx frame register, expected 1", v1[FLG]));
    clear_flags();

    // ---- E5: write data register of the Message RAM arbiter of N1
    fork
      begin
        do @(posedge n1.dut.i_clk_bus); while (!(n1.dut.u_mram.w_gnt_valid && n1.dut.u_mram.w_gnt_we && n1.dut.u_mram.reg_mram_state == 2'd0));
        vcd_on("E5");
        $assertoff;                                    // the fault breaks SVA-003 on purpose
        do @(posedge n1.dut.i_clk_bus); while (!(n1.dut.u_mram.o_mram_req && n1.dut.u_mram.o_mram_we));
        #3 n1.dut.u_mram.reg_active_wdata[3] = ~n1.dut.u_mram.reg_active_wdata[3];
        do @(posedge n1.dut.i_clk_bus); while (n1.dut.u_mram.o_mram_req);
        @(posedge n1.dut.i_clk_bus) $asserton;
        #300 vcd_off();
      end
    join_none
    f = mk_std(11'h134, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0008);
    #20000;
    flush_rx();
    flags(v0, v1);
    chk(v1[FLG] === 1'b1, $sformatf("E5: e2e_err of N1 is %b after a fault in the RAM write data, expected 1", v1[FLG]));
    clear_flags();

    // ---- E6: address register of the Message RAM arbiter of N1
    fork
      begin
        do @(posedge n1.dut.i_clk_bus); while (!(n1.dut.u_mram.w_gnt_valid && n1.dut.u_mram.w_gnt_we && n1.dut.u_mram.reg_mram_state == 2'd0));
        vcd_on("E6");
        $assertoff;                                    // the fault breaks SVA-003 on purpose
        do @(posedge n1.dut.i_clk_bus); while (!(n1.dut.u_mram.o_mram_req && n1.dut.u_mram.o_mram_we));
        #3 n1.dut.u_mram.reg_active_addr[2] = ~n1.dut.u_mram.reg_active_addr[2];
        do @(posedge n1.dut.i_clk_bus); while (n1.dut.u_mram.o_mram_req);
        @(posedge n1.dut.i_clk_bus) $asserton;
        #300 vcd_off();
      end
    join_none
    f = mk_std(11'h135, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h0009);
    #20000;
    flags(v0, v1);
    chk(v1[FLG] === 1'b1, $sformatf("E6: e2e_err of N1 is %b after a fault in the RAM address, expected 1", v1[FLG]));
    clear_flags();

    // ---- C2: clean run after the faults, no flag
    f = mk_std(11'h136, 4'd8, 1'b0);
    send_frame(0, 0, f, 16'h000A);
    #20000;
    flush_rx();
    flags(v0, v1);
    chk(v0[FLG] === 1'b0, $sformatf("C2: e2e_err of N0 is %b in a clean run after the faults, expected 0", v0[FLG]));
    chk(v1[FLG] === 1'b0, $sformatf("C2: e2e_err of N1 is %b in a clean run after the faults, expected 0", v1[FLG]));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #6000000; $display("TB FAIL watchdog"); $finish; end
endmodule

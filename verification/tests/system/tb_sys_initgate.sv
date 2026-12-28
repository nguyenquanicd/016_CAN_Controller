`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
// System test SYS-C-44 of BUG-611 (CDC-003, CDC-024): the write window of the protected registers and the configuration copy.
//   A  a write directly after INIT = CCE = 1, without the init_ack poll of FD-02, is refused
//   B  after init_ack = 1 the same write is accepted and reaches the CAN domain when INIT is cleared
//   C  INIT set again during the bus integration (init_ack was already 1): the first init_ack = 1 that software reads
//      means that the window is open
//   M  at every BUS clock: the bundle does not change while INIT = 1 is not yet copied by the CAN domain
// Checks A and M fail on the RTL before the fix.
module tb_sys_initgate;
`include "sys_env.svh"
  localparam logic [15:0] R_CTRL = 16'h0010, R_NBT = 16'h0014, R_STS = 16'h0020;
  localparam logic [31:0] FLIP = 32'h0000_0600;
  logic [31:0] v, nbt0;
  int early = 0;
  logic [$bits(n0.dut.u_cdc.i_cfg_bus)-1:0] cfg_q;
  logic arm = 0;
  always @(posedge n0.dut.i_clk_bus) begin
    if (arm && n0.dut.u_cdc.i_init_bus && !n0.dut.u_cdc.reg_init_can_d && n0.dut.u_cdc.i_cfg_bus !== cfg_q) early++;
    cfg_q <= n0.dut.u_cdc.i_cfg_bus;
  end

  initial begin
    #2000;
    case_begin("SYS-C-44", "write window and configuration copy");
    fork
      n_configure(0, 32'd0, 2, 8'd0);
      n_configure(1, 32'd0, 2, 8'd0);
      n_configure(2, 32'd0, 2, 8'd0);
    join
    #40000;
    arm = 1;
    n0.apb_read(R_NBT, nbt0);
    // A: n0.apb_write goes directly to the bus, without the poll of n_apb_write
    n0.apb_write(R_CTRL, 32'h3);
    n0.apb_write(R_NBT, nbt0 ^ FLIP);
    n0.apb_read(R_NBT, v);
    chk(v === nbt0, $sformatf("A: NBT %h changed by a write before the configuration copy, expected %h", v, nbt0));
    // B
    n0.poll_sts(2, 1'b1, 400);
    n0.apb_write(R_NBT, nbt0 ^ FLIP);
    n0.apb_read(R_NBT, v);
    chk(v === (nbt0 ^ FLIP), $sformatf("B: NBT %h after init_ack = 1, expected %h", v, nbt0 ^ FLIP));
    n0.apb_write(R_NBT, nbt0);
    n0.apb_write(R_CTRL, 32'h1);
    n0.apb_write(R_CTRL, 32'h0);
    #2000;
    chk(n0.dut.u_cdc.reg_cfg_can === n0.dut.u_cdc.i_cfg_bus, "B: the CAN copy differs from the registers after INIT = 0");
    // C: still integrating (11 recessive bits need 22 us)
    n0.apb_read(R_STS, v);
    chk(v[2] === 1'b1, "C: init_ack is expected to be 1 during the bus integration");
    n0.apb_write(R_CTRL, 32'h3);
    n0.poll_sts(2, 1'b1, 400);
    n0.apb_write(R_NBT, nbt0 ^ FLIP);
    n0.apb_read(R_NBT, v);
    chk(v === (nbt0 ^ FLIP), $sformatf("C: NBT %h, the write after init_ack = 1 was lost, expected %h", v, nbt0 ^ FLIP));
    n0.apb_write(R_NBT, nbt0);
    n0.apb_write(R_CTRL, 32'h1);
    n0.apb_write(R_CTRL, 32'h0);
    #40000;
    chk(early == 0, $sformatf("M: the bundle changed %0d times before the copy", early));
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #6000000; $display("TB FAIL watchdog"); $finish; end
endmodule

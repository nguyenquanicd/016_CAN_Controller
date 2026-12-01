`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of the order of the safety flags (REQ-SAFE-003 to REQ-SAFE-005, DEC-141): every flag of cfd_saf_sts is forced
// through cfd_saf_inj, one at a time, and must be set exactly when the mechanism that belongs to it is built. The build is
// chosen with -DSAF_MASK_N (bits of the build mask of m_canfd_safe, bit 11 = injection must be on); a flag that follows
// another mechanism (the shift that TBD-057 removed) shows up as a flag set for a mechanism that is not built, or as a
// missing flag for one that is built. The wrappers tb_sys_saf_a.sv, _b.sv and _c.sv give three builds.
`ifndef SAF_NAME
`define SAF_NAME tb_sys_saf
`endif
module `SAF_NAME;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_SAF_INJ = 16'h310, R_SAF_RCT = 16'h318;
  localparam int MASK = `SAF_MASK_N;
  // the build bit of the mechanism that owns flag f of cfd_saf_sts: RAM, RAM, WDT, REG, CLK, CNT, FSM, E2E, LOCK, TXC, TRG, DMA, DUP, SAN
  localparam int OWNER [14] = '{0, 0, 1, 2, 4, 5, 6, 7, 3, 8, 9, 10, 12, 13};
  localparam string NAME [14] = '{"ram_cor", "ram_unc", "ram_wdt", "reg_par", "clk_err", "cnt_cmp", "st_cmp", "e2e_err",
                                   "lk_viol", "txc_par", "trg_par", "dma_wdt", "dup_cmp", "san_err"};

  logic [31:0] v;

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    // report-only reactions: no flag stops the node
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_SAF_RCT, 32'd0);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;

    case_begin("SYS-C-20s", "each flag is forced only when its own mechanism is built");
    n2.saf_inj = 1'b1;                                          // the injection pin: injection needs the pin and the field
    for (int f = 0; f < 14; f++) begin
      n_apb_write(2, R_SAF_STS, 32'h3FFF);
      n_apb_write(2, R_SAF_INJ, 32'd1 << f);
      #4000;
      n_apb_write(2, R_SAF_INJ, 32'd0);
      #2000;
      rd(2, R_SAF_STS, v);
      if ((MASK >> OWNER[f]) & 1) begin
        chk(v[13:0] === (14'd1 << f), $sformatf("%s: cfd_saf_sts %h, expected only this flag (built)", NAME[f], v[13:0]));
      end else begin
        chk(v[13:0] === 14'd0, $sformatf("%s: cfd_saf_sts %h, expected no flag (mechanism not built)", NAME[f], v[13:0]));
      end
    end
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    n2.saf_inj = 1'b0;
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #20000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-25 of section 15.5 (Rx trigger and the Rx miss flags `cfd_ttr_miss0`, REQ-TT-010).
// Build with -DTT_EN_N=1. Same time base as tb_sys_tt (NTU = 2 us, reference identifier 0x001 from N0, basic cycle 402 NTU, 4 cycles).
//   N0 (time master, tt_mode 2): Tx_Ref_Trigger at 400 only.
//   N1 (slave): Tx_Trigger_Single buffer 0 at 200 (0x101, every cycle), buffer 1 at 280 (0x107, cycle code 6: every fourth cycle), Watch at 460.
//   N2 (slave, receiver): standard filters (action 6 = dedicated Rx buffer, type dual, buffer number in id2): 0x101 to buffer 0, 0x106 to
//                         buffer 2, 0x107 to buffer 3, 0x107 to buffer 4. Buffer 1 is not used: a dual element also matches the identifier
//                         equal to its id2, and the reference identifier is 0x001.
//                         Rx triggers at 360 (buffer 0, every cycle), 361 (buffer 2, every cycle), 362 (buffer 3, cycle code 6),
//                         363 (buffer 4, every cycle), Watch at 460.
// Expected `cfd_ttr_miss0` of N2: bit 0 = 0 (0x101 arrives every cycle), bit 2 = 1 (0x106 is never sent), bit 3 = 0 (0x107 arrives in
// exactly the cycles of its Rx trigger), bit 4 = 1 (the second 0x107 element is never reached: the first match wins).
// The new-data flags `cfd_rxb_nd0` show the arrival: bits 0 and 3 set.
module tb_sys_ttr;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TRIG = 16'h70, R_TT_CFG = 16'h200, R_TT_REF = 16'h204, R_TT_TURN = 16'h208, R_TT_TURD = 16'h20C,
                          R_TT_MTX = 16'h210, R_TT_WD = 16'h214, R_TT_STS = 16'h218, R_TTB_PER = 16'h23C, R_TTB_MISS = 16'h240,
                          R_TTIRQ_RAW = 16'h250, R_TXB_REQ = 16'hA0, R_TTR_MISS0 = 16'h244, R_RXB_ND0 = 16'h90;
  localparam int TRIG_BASE = 16'h380;
  localparam int RXB_BASE = 16'h180;
  localparam real NTU_NS = 2000.0;

  function automatic logic [31:0] trig(input int typ, input int msg, input int code, input int mark);
    return {3'(typ), 6'(msg), 7'(code), 16'(mark)};
  endfunction

  task automatic put_trig(input int n, input int idx, input logic [31:0] v);
    case (n)
      0: n0.mem[TRIG_BASE + idx] = v;
      1: n1.mem[TRIG_BASE + idx] = v;
      default: n2.mem[TRIG_BASE + idx] = v;
    endcase
  endtask

  task automatic start_tt(input int n, input bit master, input int ett, input int num, input logic [31:0] per);
    set_ctrl(n, OPTS | 32'h3);
    n_apb_write(n, R_TRIG, (32'(num) << 16) | TRIG_BASE);
    n_apb_write(n, R_TT_REF, 32'h0);
    n_apb_write(n, R_TT_TURN, 32'h0000FFE0);
    n_apb_write(n, R_TT_TURD, 32'd1638);
    n_apb_write(n, R_TT_MTX, (32'd20 << 12) | (32'd1 << 8) | ett);
    n_apb_write(n, R_TT_WD, 32'd0);
    n_apb_write(n, R_TTB_PER, per);
    n_apb_write(n, R_TT_CFG, (32'd4 << 14) | (32'd3 << 8) | (32'd1 << 3) | (master ? 32'd4 : 32'd0) | 32'd2);
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);
  endtask

  // N2: four standard filter elements (action 6 = dedicated Rx buffer; type 1 dual; id1 = identifier, id2 = buffer number) and the section
  task automatic cfg_rxb2();
    set_ctrl(2, OPTS | 32'h3);
    n2.mem[0] = {3'd6, 2'd1, 11'd0, 5'd0, 11'h101};
    n2.mem[1] = {3'd6, 2'd1, 11'd2, 5'd0, 11'h106};
    n2.mem[2] = {3'd6, 2'd1, 11'd3, 5'd0, 11'h107};
    n2.mem[3] = {3'd6, 2'd1, 11'd4, 5'd0, 11'h107};
    n_apb_write(2, 16'h50, (32'd4 << 16) | 32'd0);               // cfd_sf_cfg: 4 elements at word 0
    n_apb_write(2, 16'h60, (32'd5 << 16) | RXB_BASE);            // cfd_rxb_cfg: 5 buffers
  endtask

  logic [31:0] v;
  int cyc_before;

  initial begin
    #2000;
    // the reference messages are built by the time master from cfd_tt_ref / cfd_tt_mtx, not from a Tx element (REQ-TT-003):
    // ref_id 0 (cfd_tt_ref = 0), rdlc 1, 4 basic cycles (ccm 3); the scoreboard checks identifier, DLC and byte 0 (DEC-176)
    sb_declare_tt_ref(11'h000, 4'd1, 4, "TT reference messages of the time master");
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;

    case_begin("SYS-C-25", "Rx trigger and Rx miss flags");
    put_trig(0, 0, trig(0, 0, 0, 400));
    put_trig(1, 0, trig(2, 0, 0, 200));
    put_trig(1, 1, trig(2, 1, 6, 280));
    put_trig(1, 2, trig(4, 0, 0, 460));
    put_trig(2, 0, trig(6, 0, 0, 360));
    put_trig(2, 1, trig(6, 2, 0, 361));
    put_trig(2, 2, trig(6, 3, 6, 362));
    put_trig(2, 3, trig(6, 4, 0, 363));
    put_trig(2, 4, trig(4, 0, 0, 460));
    n1.put_tx(0, {11'h101, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h11, 16'h0101);
    n1.put_tx(1, {11'h107, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd1, 512'h77, 16'h0107);
    cfg_rxb2();
    start_tt(0, 1'b1, 0, 1, 32'h0);
    start_tt(1, 1'b0, 5, 3, 32'h3);
    start_tt(2, 1'b0, 0, 5, 32'h0);
    n_apb_write(1, R_TXB_REQ, 32'h3);

    // wait for the synchronisation and two complete matrices, then read the flags
    #(11 * 402 * NTU_NS);
    rd(2, R_TT_STS, v); $display("  N2 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N2 tt state %h in schedule", v));
    rd(2, R_TTR_MISS0, v); $display("  N2 cfd_ttr_miss0 %h", v);
    chk(v[0] == 1'b0, $sformatf("buffer 0 (0x101 every cycle): miss flag %b, expected 0", v[0]));
    chk(v[2] == 1'b1, $sformatf("buffer 2 (0x106 never sent): miss flag %b, expected 1", v[2]));
    chk(v[3] == 1'b0, $sformatf("buffer 3 (0x107, Rx trigger code 6): miss flag %b, expected 0", v[3]));
    chk(v[4] == 1'b1, $sformatf("buffer 4 (second 0x107 element never reached): miss flag %b, expected 1", v[4]));
    chk(v[1] == 1'b0 && v[31:5] == 27'd0, $sformatf("other miss flags %h, expected 0", v));
    rd(2, R_RXB_ND0, v); $display("  N2 cfd_rxb_nd0 %h", v);
    chk(v[4:0] == 5'b01001, $sformatf("new-data flags %h, expected buffers 0 and 3 set, buffers 1, 2 and 4 clear", v));
    rd(2, R_TTIRQ_RAW, v); $display("  N2 ttirq_raw %h", v);
    rd(2, R_TTB_MISS, v); $display("  N2 cfd_ttb_miss %h", v);
    // W1C: clear the miss flags; the flags of buffers 2 and 4 come back, those of buffers 0 and 3 do not
    n_apb_write(2, R_TTR_MISS0, 32'h1F);
    #(2 * 402 * NTU_NS);
    rd(2, R_TTR_MISS0, v); $display("  N2 cfd_ttr_miss0 after the clear and two cycles %h", v);
    chk(v[4:0] == 5'b10100, $sformatf("miss flags %h after the clear: expected bits 2 and 4 back, bits 0 and 3 clear", v));
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(40 * 402 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

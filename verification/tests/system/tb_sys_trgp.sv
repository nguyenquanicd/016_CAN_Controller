`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-31 of section 15.5 (parity of the trigger cache, SM-13, REQ-SAFE-008, TBD-060).
// Build with -DTT_EN_N=1 -DSAF_MASK_N=2560 (bit 9 trigger cache parity, bit 11 injection). N0 (strictly time-triggered, time master) has
// trg_chk_en set and the reaction of trg_par on report only; its list: Tx_Trigger_Single buffer 0 at 100 (periodic 0x100), Tx_Ref_Trigger at 400.
// N1 is a slave with a Watch trigger at 460. Phase A: clean cache, no flag, the message 0x100 every cycle. Phase B: one bit of the cache word of
// the Tx trigger of N0 is flipped; the parity check sets trg_par (bit 10 of cfd_saf_sts) when the word is read, the trigger is not executed
// (no message 0x100 any more) and the reference messages go on, so N1 stays in schedule.
module tb_sys_trgp;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_TRIG = 16'h70, R_TT_CFG = 16'h200, R_TT_REF = 16'h204, R_TT_TURN = 16'h208, R_TT_TURD = 16'h20C,
                          R_TT_MTX = 16'h210, R_TT_WD = 16'h214, R_TT_STS = 16'h218, R_TTB_PER = 16'h23C, R_TT_GAP = 16'h238,
                          R_TTIRQ_RAW = 16'h250, R_TXB_REQ = 16'hA0;
  localparam int TRIG_BASE = 16'h380;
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
    n_apb_write(n, R_TT_GAP, 32'h0);                               // epe clear: only the software commands start and end a gap
    n_apb_write(n, R_TT_CFG, (32'd4 << 14) | (32'd3 << 8) | (32'd1 << 3) | (master ? 32'd4 : 32'd0) | 32'd2);   // tt_mode 2
    if (master) begin
      n_apb_write(n, 16'h318, 32'd0);                              // cfd_saf_rct: report only
      n_apb_write(n, 16'h300, 32'h100);                            // cfd_saf_ctrl: trg_chk_en (protected: INIT and CCE)
    end
    set_ctrl(n, OPTS | 32'h1);
    set_ctrl(n, OPTS);
  endtask

  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic got;
  int ids [0:63];
  int nig [0:63];
  int cc [0:63];
  int nid;
  int base = 0;            // bus frames drained so far (frame k of the bus is element k of the Rx FIFO of N2)
  real t_ref0, t_gap0, t_gap1;
  int gtimeout;

  // Drain N2 into ids[], nig[] (bit 7 of byte 0 of a reference), cc[] (cycle count of a reference)
  task automatic drain2(input string tag);
    nid = 0;
    do begin
      n_rx0_pop(2, got, w0, w1, w2, d);
      if (got && nid < 64) begin
        ids[nid] = int'(w0[28:18]);
        nig[nid] = d[7];
        cc[nid] = int'(d[5:0]);
        if (ids[nid] == 11'h001)
          $display("  %s %0d: reference, Next_is_Gap %0d, cycle count %0d, t = %0.1f NTU", tag, nid, d[7], d[5:0], (bus.frame_start[base + nid] - bus.frame_start[0]) / NTU_NS);
        else
          $display("  %s %0d: id %h, t = %0.1f NTU", tag, nid, ids[nid], (bus.frame_start[base + nid] - bus.frame_start[0]) / NTU_NS);
        nid++;
      end
    end while (got);
    base += nid;
  endtask

  int nref, np0, nnig;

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

    case_begin("SYS-C-31", "trigger cache parity");
    put_trig(0, 0, trig(2, 0, 0, 100));
    put_trig(0, 1, trig(0, 0, 0, 400));
    put_trig(0, 2, trig(1, 0, 0, 700));
    put_trig(1, 0, trig(4, 0, 0, 460));
    put_trig(1, 1, trig(5, 0, 0, 760));
    put_trig(2, 0, trig(4, 0, 0, 460));
    put_trig(2, 1, trig(5, 0, 0, 760));
    n0.put_tx(0, {11'h100, 18'd0}, 1'b0, 1'b0, 1'b0, 1'b0, 4'd2, 512'h5AA5, 16'h0100);
    start_tt(0, 1'b1, 4, 3, 32'h1);
    start_tt(1, 1'b0, 0, 2, 32'h0);
    start_tt(2, 1'b0, 0, 2, 32'h0);
    n_apb_write(0, R_TXB_REQ, 32'h1);

    // Phase A: clean cache
    #(6 * 402 * NTU_NS);
    drain2("A");
    begin
      int n100a;
      n100a = 0;
      for (int i = 0; i < nid; i++) if (ids[i] == 11'h100) n100a++;
      chk(n100a >= 3, $sformatf("phase A: %0d messages 0x100, expected at least 3", n100a));
    end
    rd(0, 16'h30C, v); $display("  N0 cfd_saf_sts %h", v);
    chk(v[10] == 1'b0, $sformatf("phase A: trg_par %b with a clean cache, expected 0", v[10]));
    // Phase B: flip one bit of the cache word of the Tx trigger (the mark)
    n0.dut.gen_tt.u_tt.reg_trigger_cache[0][3] = ~n0.dut.gen_tt.u_tt.reg_trigger_cache[0][3];
    #(2 * 402 * NTU_NS);
    rd(0, 16'h30C, v); $display("  N0 cfd_saf_sts %h", v);
    chk(v[10] == 1'b1, $sformatf("phase B: trg_par %b after one flipped bit, expected 1", v[10]));
    n_apb_write(0, 16'h30C, 32'h400);                                // clear the flag (write 1)
    drain2("B0");
    #(3 * 402 * NTU_NS);
    drain2("B");
    begin
      int n100b, nrefb;
      n100b = 0; nrefb = 0;
      for (int i = 0; i < nid; i++) begin
        if (ids[i] == 11'h100) n100b++;
        if (ids[i] == 11'h001) nrefb++;
      end
      chk(n100b == 0, $sformatf("phase B: %0d messages 0x100 after the corruption, expected 0 (the trigger is skipped)", n100b));
      chk(nrefb >= 2, $sformatf("phase B: %0d reference messages, expected the schedule to go on", nrefb));
    end
    rd(1, R_TT_STS, v); $display("  N1 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("phase B: N1 tt state %h in schedule", v));
    rd(0, 16'h30C, v);
    chk(v[10] == 1'b1, $sformatf("phase B: trg_par %b set again by the next read of the bad word, expected 1", v[10]));
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(40 * 402 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

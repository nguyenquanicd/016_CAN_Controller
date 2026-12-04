`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-24 of section 15.5 (event-synchronised time-triggered mode and gap control, REQ-TT-002, section 10.13.7).
// Build with -DTT_EN_N=1. Time base as in tb_sys_tt (NTU = 2 us, basic cycle 402 NTU, reference identifier 0x001 from N0).
//   N0 (time master, tt_mode 3): Tx_Trigger_Single buffer 0 at 100 (periodic 0x100), Tx_Ref_Trigger at 400, Tx_Ref_Trigger_Gap at 700.
//   N1, N2 (slaves, tt_mode 3): Watch at 460, Watch_Trigger_Gap at 760 (receivers only).
// Phase A: no gap: the mode 3 behaves like the mode 2 (references and periodic messages every cycle, Next_is_Gap = 0 in the data).
// Phase B/C: with `epe` set the level of the event pin sets Next_is_Gap; the gap follows the cycle of that reference message (TBD-068).
// The bus is recorded and the cycle structure is printed.
module tb_sys_ttg;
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
    n_apb_write(n, R_TT_GAP, master ? 32'h8 : 32'h0);                // epe of the master (protected: INIT and CCE)
    n_apb_write(n, R_TT_CFG, (32'd4 << 14) | (32'd3 << 8) | (32'd1 << 3) | (master ? 32'd4 : 32'd0) | 32'd3);   // tt_mode 3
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

    case_begin("SYS-C-24", "event-synchronised mode and gap");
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

    // Phase A: seven cycles without a gap
    #(6 * 402 * NTU_NS);
    drain2("A");
    nref = 0; np0 = 0; nnig = 0;
    for (int i = 0; i < nid; i++) begin
      if (ids[i] == 11'h001) begin nref++; if (nig[i]) nnig++; end
      if (ids[i] == 11'h100) np0++;
    end
    chk(nref >= 4, $sformatf("phase A: %0d reference messages, expected at least 4", nref));
    chk(nnig == 0, $sformatf("phase A: %0d reference messages with Next_is_Gap, expected 0", nnig));
    chk(np0 >= nref - 2, $sformatf("phase A: %0d messages 0x100 for %0d reference messages", np0, nref));
    begin
      int prev;
      bit okc;
      prev = -1; okc = 1;
      for (int i = 0; i < nid; i++) if (ids[i] == 11'h001) begin
        if (prev >= 0 && cc[i] != (prev + 1) % 4) okc = 0;
        prev = cc[i];
      end
      chk(okc, "phase A: the cycle count of the reference messages counts 0 to 3 and wraps (ccm 3)");
    end
    rd(2, R_TT_STS, v); $display("  N2 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N2 tt state %h in schedule", v));

    // Phase B: the event pin stays high. Every reference message that starts while it is high carries Next_is_Gap = 1 (epe). That cycle
    // runs to its end (the message 0x100 is sent), then the master sends no reference message at Tx_Ref_Trigger: a gap follows, which
    // ends at the Tx_Ref_Trigger_Gap (mark 700) because the pin stays high; the reference message that ends a gap carries Next_is_Gap = 0.
    n0.tt_evt = 1'b1;
    #(4 * 402 * NTU_NS);
    n0.tt_evt = 1'b0;
    #(3 * 402 * NTU_NS);
    drain2("B");
    begin
      int nnig_b, ngood, nbad, nrefs, tprev_i, nlong;
      real tprev, tcur;
      nlong = 0; nnig_b = 0; ngood = 0; nbad = 0; nrefs = 0; tprev_i = -1; tprev = 0;
      for (int i = 0; i < nid; i++) if (ids[i] == 11'h001) begin
        tcur = (bus.frame_start[base - nid + i] - bus.frame_start[0]) / NTU_NS;
        if (tprev_i >= 0 && nig[tprev_i]) begin
          int n100;
          n100 = 0;
          for (int k = tprev_i + 1; k < i; k++) if (ids[k] == 11'h100) n100++;
          nnig_b++;
          // a gap is as long as the pin stays high (up to the Tx_Ref_Trigger_Gap): from the cycle alone (402) to about 702 NTU
          if (tcur - tprev >= 395.0 && tcur - tprev <= 720.0 && n100 == 1) ngood++; else nbad++;
          if (tcur - tprev >= 650.0) nlong++;
          $display("  gap check: NiG reference at %0.1f, next reference at %0.1f, %0d messages 0x100 between", tprev, tcur, n100);
        end
        tprev_i = i; tprev = tcur; nrefs++;
      end
      chk(nnig_b >= 1, $sformatf("phase B: %0d gaps seen, expected at least 1", nnig_b));
      chk(nlong >= 1, $sformatf("phase B: %0d long gaps (about 700 NTU), expected at least 1", nlong));
      chk(nbad == 0, $sformatf("phase B: %0d of %0d gaps are not (cycle of the NiG reference completed with its message 0x100, then a gap of at most the Tx_Ref_Trigger_Gap at 700)", nbad, nnig_b));
      // after the pin fell the references are 402 apart again and carry Next_is_Gap = 0
      begin
        int lastnig;
        real d1;
        lastnig = 0; d1 = 0;
        tprev_i = -1;
        for (int i = nid - 1; i >= 0; i--) if (ids[i] == 11'h001) begin
          tcur = (bus.frame_start[base - nid + i] - bus.frame_start[0]) / NTU_NS;
          if (tprev_i >= 0) begin d1 = tprev - tcur; break; end
          lastnig = nig[i]; tprev_i = i; tprev = tcur;
        end
        chk(lastnig == 0 && d1 > 395.0 && d1 < 410.0, $sformatf("phase B: last reference Next_is_Gap %0d, period %0.1f NTU, expected 0 and 402", lastnig, d1));
      end
    end
    rd(0, R_TT_STS, v); $display("  N0 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N0 tt state %h in schedule after the gaps", v));
    rd(2, R_TT_STS, v); $display("  N2 cfd_tt_sts %h", v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N2 tt state %h in schedule after the gaps (no wtr)", v));
    rd(0, R_TT_GAP, v); $display("  N0 cfd_tt_gap %h", v);
    rd(2, R_TTIRQ_RAW, v); $display("  N2 ttirq_raw %h", v);
    chk(v[2] == 1'b0 && v[12] == 1'b1, $sformatf("N2 ttirq_raw %h: gap interrupt expected, wtr not", v));

    // Phase C: the low level of the event pin ends a gap early. Raise the pin, wait until N0 is in a gap, wait 60 NTU, lower the pin.
    n0.tt_evt = 1'b1;
    gtimeout = 0;
    do begin #(10 * NTU_NS); rd(0, R_TT_GAP, v); gtimeout++; end while (v[4] == 1'b0 && gtimeout < 200);
    chk(v[4] == 1'b1, "phase C: N0 reached the in-gap state");
    t_gap0 = $realtime;
    #(60 * NTU_NS);
    n0.tt_evt = 1'b0;
    gtimeout = 0;
    do begin #(10 * NTU_NS); rd(0, R_TT_GAP, v); gtimeout++; end while (v[4] == 1'b1 && gtimeout < 200);
    t_gap1 = $realtime;
    chk(v[4] == 1'b0, "phase C: N0 left the gap");
    $display("  phase C: from the first in-gap reading to the end of the gap %0.1f NTU", (t_gap1 - t_gap0) / NTU_NS);
    chk((t_gap1 - t_gap0) / NTU_NS < 250.0, "phase C: the gap ended well before the Tx_Ref_Trigger_Gap (300 NTU after the end of the cycle)");
    #(2 * 402 * NTU_NS);
    rd(2, R_TT_STS, v);
    chk(v[1:0] == 2'd2 && v[10] == 1'b0, $sformatf("N2 tt state %h in schedule after the early end", v));
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(40 * 402 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

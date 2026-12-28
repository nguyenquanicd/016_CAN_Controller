`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-33 of section 15.5 (sanity checks, SM-16, REQ-SAFE-012, TBD-060).
// Build with -DTT_EN_N=1 -DSAF_MASK_N=10240 (bit 13 sanity checks, bit 11 injection). N0 (strictly time-triggered master) and N2 (a plain node with
// the DMA request of Rx FIFO 0) have san_chk_en set and the reaction of san_err on report only. Phase A: clean run, no flag in N0 or N2.
// Phase B (a): the time mark of the second trigger word of N0 is made smaller than that of the first: the read of it sets san_err in N0.
// The same word is a matching trigger below the cycle time, a configuration error: cfe gives S3, which sets INIT of N0 in the middle of
// its frame (HDS 10.13.10, BUG-315 of the review 2026-12-21, declared abort as SYS-C-29); the slaves then miss the reference and reach
// their Watch_Trigger (wtr, S3, INIT). After phase B the three nodes are configured again.
// Phase C (b): an acknowledge of the DMA request of N2 while the request is low sets san_err in N2; Phase D (b): a request that falls without
// acknowledge (the flop is forced low) sets san_err. Phase E (c): a write that the write protection drops (its pwrite is forced low) sets
// san_err because the count of write transfers differs from the count of write strobes at the register block.
module tb_sys_san;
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
      n_apb_write(n, 16'h300, 32'h1000);                           // cfd_saf_ctrl: san_chk_en (protected: INIT and CCE)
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

  // acknowledge of the DMA request of Rx FIFO 0 of N2, 200 ns after it rose, as long as `dma_auto` is set
  logic dma_auto = 1'b1;
  always @(posedge n2.o_dma_req_rx0) if (dma_auto) begin #200; n2.dma_ack_rx0 = 1'b1; #100; n2.dma_ack_rx0 = 1'b0; end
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

    case_begin("SYS-C-33", "sanity checks");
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

    // N2: san_chk_en, DMA request of Rx FIFO 0 enabled, an acknowledge process that answers the request
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, 16'h318, 32'd0);
    n_apb_write(2, 16'h300, 32'h1000);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    n_apb_write(2, 16'hE0, 32'h1);
    // Phase A: clean run: refs, messages 0x100 and one DMA request that is acknowledged
    #(5 * 402 * NTU_NS);
    rd(0, 16'h30C, v); chk(v[13] == 1'b0, $sformatf("phase A: N0 san_err %b, expected 0", v[13]));
    rd(2, 16'h30C, v); chk(v[13] == 1'b0, $sformatf("phase A: N2 san_err %b, expected 0", v[13]));
    // Phase B (a): the second trigger word gets a mark below the first one
    bus.mon.abort(1'b1, "SYS-C-33 phase B: cfe of N0 (S3) sets INIT of N0 in the middle of its frame (BUG-315)");
    while (n0.dut.gen_tt.u_tt.reg_sched_idx !== 0) #1000;                 // the list is at its first element: the next read is the second one
    n0.dut.gen_tt.u_tt.reg_trigger_cache[1][15:0] = 16'd5;
    #(2 * 402 * NTU_NS);
    rd(0, 16'h30C, v); $display("  N0 cfd_saf_sts %h", v);
    chk(v[13] == 1'b1, $sformatf("phase B: N0 san_err %b after the trigger order was broken, expected 1", v[13]));
    rd(0, R_TTIRQ_RAW, v);
    chk(v[0] == 1'b1, $sformatf("phase B: N0 cfe %b after the late trigger word, expected 1", v[0]));
    rd(0, R_CTRL, v);
    chk(v[0] == 1'b1, $sformatf("phase B: N0 INIT %b after S3, expected 1 (BUG-315)", v[0]));
    n0.dut.gen_tt.u_tt.reg_trigger_cache[1][15:0] = 16'd400;
    n_apb_write(0, 16'h30C, 32'h3FFF);
    bus.mon.abort(1'b0, "SYS-C-33 phase B");
    // configure the three nodes again (the cache of N0 is loaded again from the message RAM); N2 keeps its DMA and sanity settings
    for (int n = 0; n < 3; n++) n_apb_write(n, R_TTIRQ_RAW, 32'hFFFF);
    start_tt(0, 1'b1, 4, 3, 32'h1);
    start_tt(1, 1'b0, 0, 2, 32'h0);
    start_tt(2, 1'b0, 0, 2, 32'h0);
    n_apb_write(0, R_TXB_REQ, 32'h1);
    n_apb_write(0, 16'h30C, 32'h3FFF);
    // Phase C (b): an acknowledge while the request is low
    #(2 * 402 * NTU_NS);
    n_apb_write(2, 16'h30C, 32'h3FFF);
    chk(n2.o_dma_req_rx0 === 1'b0, "phase C: the request of N2 is low before the stray acknowledge");
    n2.dma_ack_rx0 = 1'b1;
    #200;
    n2.dma_ack_rx0 = 1'b0;
    #5000;
    rd(2, 16'h30C, v); $display("  N2 cfd_saf_sts %h", v);
    chk(v[13] == 1'b1, $sformatf("phase C: N2 san_err %b after an acknowledge without request, expected 1", v[13]));
    n_apb_write(2, 16'h30C, 32'h3FFF);
    // Phase D (b): a request that falls without an acknowledge
    begin
      int k;
      dma_auto = 1'b0;                                         // no automatic acknowledge
      do n_rx0_pop(2, got, w0, w1, w2, d); while (got);        // serve the FIFO so that the request re-arms
      k = 0;
      while (n2.o_dma_req_rx0 !== 1'b1 && k < 1200) begin #1000; k++; end
      chk(n2.o_dma_req_rx0 === 1'b1, "phase D: the request of N2 rises for the next stored frame");
      $assertoff;                                              // the fault breaks SVA-008 on purpose
      repeat (2) @(posedge n2.dut.i_clk_bus);                  // the attempts already started have ended
      #3;
      force n2.dut.gen_dma.u_dma.gen_dma_ch[0].reg_dma_req = 1'b0;
      #200;
      release n2.dut.gen_dma.u_dma.gen_dma_ch[0].reg_dma_req;
      repeat (2) @(posedge n2.dut.i_clk_bus);
      $asserton;
      #5000;
      dma_auto = 1'b1;
    end
    rd(2, 16'h30C, v); $display("  N2 cfd_saf_sts %h", v);
    chk(v[13] == 1'b1, $sformatf("phase D: N2 san_err %b after a request fell without acknowledge, expected 1", v[13]));
    n_apb_write(2, 16'h30C, 32'h3FFF);
    // Phase E (c): the write protection drops a write
    force n2.dut.u_wprot.o_apb_pwrite = 1'b0;
    n_apb_write(2, 16'h34, 32'h1);                              // a write to cfd_irq_en that never reaches the register block
    release n2.dut.u_wprot.o_apb_pwrite;
    #5000;
    rd(2, 16'h30C, v); $display("  N2 cfd_saf_sts %h", v);
    chk(v[13] == 1'b1, $sformatf("phase E: N2 san_err %b after a dropped write, expected 1", v[13]));
    case_end();

    if (errors == 0) $display("TB PASS: %0d checks, 0 errors", checks);
    else $display("TB FAIL: %0d checks, %0d errors", checks, errors);
    $finish;
  end
  initial begin #(40 * 402 * NTU_NS); $display("TB FAIL watchdog"); $finish; end
endmodule

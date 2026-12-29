`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-46: the defects of the external bug list CAN_bug_report.xlsx (2026-12-27) that exist in this RTL.
//   R   BUG-631 (CAN_03)  cfd_sts.cfg_fix is 0 after a hardware reset, before software cleared INIT
//   P   BUG-626 (CAN_31)  cfd_sts.pxe shows a protocol exception also when no FD frame was received before it
//   E   BUG-628 (CAN_20)  tx_emp is set when the last pending Tx request ends, not before it and not by a soft reset
//   S   BUG-627 (CAN_32)  a dominant edge in PHASE_SEG2 of FDF does not make the transmitter lose its res bit
//   C   (CAN_04)          a Classic frame whose CRC sequence completes five equal bits has the stuff bit after it
//   T   BUG-625 (CAN_07)  a clamped nbrp sets cfg_fix after INIT is cleared; (CAN_06) so does a nominal bit of 7 tq
//   D   BUG-630 (CAN_24)  the data timing is not checked with fdoe = 0; BUG-637 (2026-12-28): with fdoe = 1 and brse = 0
//                         an illegal data tuple sets cfg_fix and does not keep the node in INIT
//   B   BUG-629 (CAN_08)  bus_off, err_psv and err_wrn are raised when the node leaves the state; INIT stays 0
//   X   BUG-628           rxb_new is set when a dedicated Rx buffer stores a frame
// Not checked: the interrupt pins (tb_sys_irq), err_wrn and err_psv alone (unit test tb_irq_event_map).
module tb_sys_canbug;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [31:0] FD = OPTS | 32'hC0;              // fdoe, brse
  logic [31:0] v, c, w0, w1, w2, nbt0, dbt0;
  logic [511:0] d;
  logic ok, got;
  frame_t f;
  int tec, rec;

  // P: res bit of a frame of N0 forced recessive while N2 is in the res bit; status pxe with the event
  int pxe_n = 0, pxe_bad = 0;
  logic force_res = 0;
  always @(posedge n2.dut.i_clk_can) begin
    if (n2.dut.u_bsp.o_evt_pxe) begin pxe_n++; if (n2.dut.u_bsp.o_sts_pxe !== 1'b1) pxe_bad++; end
    if (force_res) inj_rec <= n2.dut.u_bsp.o_hs_edl;
  end

  // S: bus dominant from 50 ns after the FDF sample point of N0 to shortly before the next sample point
  logic arm_s = 0, hs_q = 0;
  int s_bits = 0, s_bad = 0, s_inj = 0;
  always @(posedge n0.dut.i_clk_can) begin
    hs_q <= n0.dut.u_bsp.o_hs_edl;
    if (arm_s && n0.dut.u_bsp.o_hs_edl && !hs_q) begin
      arm_s <= 0; s_inj++;
      fork begin #50; inj_dom = 1; #1600; inj_dom = 0; end join_none
    end
    if (n0.dut.u_bsp.o_hs_edl && n0.dut.u_bsp.i_sample && n0.dut.u_bsp.reg_tx_role) begin
      s_bits++; if (n0.dut.u_bsp.reg_tx_bit_sent !== 1'b0) s_bad++;
    end
  end

  // C: samples of N0 between the CRC sequence and the ACK slot
  int del_n = 0;
  always @(posedge n0.dut.i_clk_can) if (n0.dut.u_bsp.o_rate_nom_candidate && n0.dut.u_bsp.i_sample) del_n++;
  function automatic logic [14:0] crc15(input logic [18:0] b);
    logic [14:0] r; logic x;
    r = 0;
    for (int i = 18; i >= 0; i--) begin x = b[i] ^ r[14]; r = {r[13:0], 1'b0}; if (x) r = r ^ 15'h4599; end
    return r;
  endfunction
  // 1 when the stuffed stream of the 34 bits ends with a stuff bit
  function automatic bit ends_stuffed(input logic [33:0] s);
    int run; logic last;
    run = 0; last = 1'bx;
    for (int i = 33; i >= 0; i--) begin
      if (s[i] === last) run++; else begin run = 1; last = s[i]; end
      if (run == 5) begin if (i == 0) return 1; last = ~s[i]; run = 1; end
    end
    return 0;
  endfunction

  task automatic send(input int n, input int b, input frame_t fr, output logic o);
    n_put_tx(n, b, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, 16'hE000 + 16'(b));
    n_tx_request(n, 32'h1 << b);
    n_wait_tx_done(n, b, 3000000, o);
    #60000;
  endtask
  task automatic set_t(input logic [15:0] a, input logic [31:0] x, input logic [31:0] o);
    n_apb_write(2, R_CTRL, o | 32'h3);
    n_apb_write(2, a, x);
    n_apb_write(2, R_CTRL, o);
    #60000;
  endtask

  initial begin
    #3000;
    case_begin("R", "cfg_fix after a hardware reset");
    rd(2, R_STS, v);
    chk(v[13] === 1'b0, $sformatf("BUG-631: cfd_sts %h: cfg_fix 1 after the reset, expected 0", v));
    chk(v[2] === 1'b1, "init_ack 0 after the reset");
    fork n_configure(0, FD, 2, 8'd0); n_configure(1, FD, 2, 8'd0); n_configure(2, FD, 2, 8'd0); join
    #60000;
    rd(2, R_STS, v); chk(v[13] === 1'b0, "cfg_fix 1 after a legal configuration");
    n_apb_read(2, n2.A_NBT, nbt0); rd(2, 16'h18, dbt0);
    case_end();

    case_begin("P", "status pxe of the first protocol exception");
    bus.mon.allow(1, "P: the res bit is forced recessive on purpose");
    f = mk_fd(11'h123, 4'd2, 1'b1);
    for (int i = 1; i <= 2; i++) begin
      force_res = 1;
      fork
        send(0, 0, f, ok);
        begin wait (pxe_n >= i); force_res = 0; @(posedge n0.dut.i_clk_can); inj_rec = 0; end
      join
      chk(ok, "the frame was not repeated");
    end
    chk(pxe_n >= 2 && pxe_bad == 0, $sformatf("BUG-626: pxe 0 at %0d of %0d protocol exceptions", pxe_bad, pxe_n));
    rd(2, R_STS, v); chk(v[10] === 1'b0, "pxe still 1 after a good frame");
    bus.mon.allow(0, "end of P");
    case_end();

    case_begin("E", "tx_emp at the end of the last Tx request");
    f = mk_std(11'h155, 4'd8, 1'b0);
    n_put_tx(0, 1, f.id29, 0, 0, 0, 0, f.dlc, f.data, 16'hE101);
    n_put_tx(0, 2, f.id29 + 29'h40000, 0, 0, 0, 0, f.dlc, f.data, 16'hE102);
    n_apb_write(0, R_IRQ, 32'hFFFF_FFFF);
    n_tx_request(0, 32'h6);
    n_wait_tx_done(0, 1, 3000000, ok); chk(ok, "buffer 1 not sent");
    #20000; rd(0, R_IRQ, v); chk(v[11] === 1'b0, "tx_emp set with a request pending");
    n_wait_tx_done(0, 2, 3000000, ok); chk(ok, "buffer 2 not sent");
    #20000; rd(0, R_IRQ, v);
    chk(v[11] === 1'b1, $sformatf("BUG-628: cfd_irq_raw %h: tx_emp 0 after the last request", v));
    n_apb_write(0, R_IRQ, 32'hFFFF_FFFF);
    #20000; rd(0, R_IRQ, v); chk(v[11] === 1'b0, "tx_emp comes again without a request");
    n_tx_request(0, 32'h6); #30000;
    n_apb_write(0, n0.A_SRST, 32'h1);
    #1000000; rd(0, n0.A_SRST, v); chk(v[1:0] === 2'b00, "the soft reset did not end");
    rd(0, R_IRQ, v); chk(v[15:0] === 16'd0, $sformatf("cfd_irq_raw %h: flags of the message side after the soft reset", v));
    case_end();

    case_begin("S", "early dominant edge at the end of the FDF bit");
    bus.mon.allow(1, "S: the bus is forced dominant from the end of the FDF bit on purpose");
    f = mk_fd(11'h124, 4'd3, 1'b0);
    n_ecnt(0, tec, rec); s_bits = 0; s_bad = 0;
    arm_s = 1; send(0, 3, f, ok);
    n_ecnt(0, rec, c);
    chk(ok && s_inj == 1, "the frame or the disturbance is missing");
    chk(s_bad == 0, $sformatf("BUG-627: res bit sent recessive in %0d of %0d frames", s_bad, s_bits));
    chk(s_bits == 1 && rec <= tec, $sformatf("BUG-627: %0d attempts, TEC %0d -> %0d, expected 1 attempt", s_bits, tec, rec));
    bus.mon.allow(0, "end of S");
    case_end();

    case_begin("C", "stuff bit after the CRC sequence of a Classic frame");
    begin
      int n_st; n_st = 0;
      for (int id = 1; id < 2047 && n_st < 4; id++)
        if (ends_stuffed({1'b0, 11'(id), 3'b000, 4'd0, crc15({1'b0, 11'(id), 3'b000, 4'd0})})) begin
          n_st++; f = mk_std(11'(id), 4'd0, 1'b0); del_n = 0; send(0, 4, f, ok);
          chk(ok && del_n == 2, $sformatf("id %h: %0d bits between the CRC sequence and the ACK slot, expected 2", id, del_n));
        end
      chk(n_st == 4, "too few frames with this property");
    end
    case_end();

    case_begin("T", "clamped nbrp and nominal bit of 7 tq");
    n_apb_write(2, R_CTRL, FD | 32'h3);
    n_apb_write(2, 16'h18, {dbt0[31:5], 5'd31});
    n_apb_write(2, n2.A_NBT, {nbt0[31:9], 9'd40});
    n_apb_write(2, R_CTRL, FD); #3000000;
    rd(2, R_STS, v);
    chk(v[13] === 1'b1, $sformatf("BUG-625: cfd_sts %h: cfg_fix 0 with nbrp = 40", v));
    chk(v[2] === 1'b0, "init_ack 1 with a clamped, legal tuple");
    n_apb_write(2, R_CTRL, FD | 32'h3); n_apb_write(2, 16'h18, dbt0); n_apb_write(2, n2.A_NBT, {7'd1, 7'd0, 9'd2, 9'd0});
    n_apb_write(2, R_CTRL, FD); #60000;
    rd(2, R_STS, v); chk(v[13] === 1'b1 && v[2] === 1'b1, $sformatf("cfd_sts %h: 7 tq, expected cfg_fix 1 and init_ack 1", v));
    set_t(n2.A_NBT, nbt0, FD);
    rd(2, R_STS, v); chk(v[13] === 1'b0 && v[2] === 1'b0, $sformatf("cfd_sts %h after the legal values", v));
    case_end();

    case_begin("D", "data timing with FD operation off");
    set_t(16'h18, 32'd0, OPTS); rd(2, R_STS, v);
    chk(v[2] === 1'b0 && v[13] === 1'b0, $sformatf("BUG-630: cfd_sts %h: cfd_dbt = 0 rejected with fdoe = 0", v));
    f = mk_std(11'h2AA, 4'd4, 1'b0); send(2, 0, f, ok); chk(ok, "Classic frame not sent with fdoe = 0 and cfd_dbt = 0");
    set_t(16'h18, 32'd0, OPTS | 32'h40); rd(2, R_STS, v);
    chk(v[2] === 1'b0 && v[13] === 1'b1, $sformatf("BUG-637: cfd_sts %h: cfd_dbt = 0 with fdoe = 1, brse = 0: expected init_ack 0, cfg_fix 1", v));
    set_t(16'h18, dbt0, OPTS | 32'h40);
    n_rx0_pop(2, got, w0, w1, w2, d);
    while (got) n_rx0_pop(2, got, w0, w1, w2, d);
    f = mk_fd(11'h321, 4'd4, 1'b1); send(0, 5, f, ok);
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got && w1[20] && d[31:0] == f.data[31:0], "a receiver with brse = 0 did not store the frame with BRS = 1");
    set_t(16'h18, dbt0, FD);
    case_end();

    case_begin("X", "interrupt of a dedicated Rx buffer");
    n_apb_write(2, R_CTRL, FD | 32'h3);
    n2.mem[0] = {3'd6, 2'd1, 11'd0, 5'd0, 11'h101};
    n_apb_write(2, 16'h50, 32'd1 << 16);
    n_apb_write(2, 16'h60, (32'd5 << 16) | 32'h180);
    n_apb_write(2, R_CTRL, FD); #60000;
    n_apb_write(2, R_IRQ, 32'hFFFF_FFFF);
    f = mk_std(11'h102, 4'd1, 1'b0); send(0, 5, f, ok);
    rd(2, R_IRQ, v); chk(v[8] === 1'b0 && v[0] === 1'b1, $sformatf("cfd_irq_raw %h: frame of FIFO 0, expected rx0_new only", v));
    f = mk_std(11'h101, 4'd1, 1'b0); send(0, 6, f, ok);
    rd(2, R_IRQ, v); chk(v[8] === 1'b1, $sformatf("BUG-628: cfd_irq_raw %h: rxb_new 0 after a frame for Rx buffer 0", v));
    case_end();

    case_begin("B", "events when the node leaves bus-off");
    n_apb_write(0, R_IRQ, 32'hFFFF_FFFF);
    f = pat(11'h555, 4'd2);
    n_put_tx(0, 7, f.id29, 0, 0, 0, 0, f.dlc, f.data, 16'hE107);
    inj_off = 21 * 2000.0 + 1000.0; inj_kind = 3; inj_left = -1;
    n_tx_request(0, 32'h80);
    for (int i = 0; i < 2000 && !n0.dut.w_bus_off; i++) #10000;
    inj_kind = 0; inj_left = 0; #20000;
    rd(0, R_IRQ, v); rd(0, R_CTRL, c);
    chk(n0.dut.w_bus_off && v[18:16] === 3'b111 && c[0], $sformatf("entry: bus-off %b irq %h ctrl %h", n0.dut.w_bus_off, v, c));
    n_apb_write(0, R_TXB_CANCEL, 32'h80); #20000;
    n_apb_write(0, R_IRQ, 32'hFFFF_FFFF); rd(0, R_IRQ, v); chk(v[18:16] === 3'b000, "events not cleared");
    n_apb_write(0, R_CTRL, FD);
    for (int i = 0; i < 500 && n0.dut.w_bus_off; i++) #10000;
    #60000; rd(0, R_IRQ, v); rd(0, R_CTRL, c);
    chk(!n0.dut.w_bus_off, "the node did not leave bus-off");
    chk(v[18] === 1'b1, $sformatf("BUG-629: cfd_irq_raw %h: bus_off 0 after the exit", v));
    chk(v[17:16] === 2'b11, $sformatf("BUG-629: cfd_irq_raw %h: err_psv, err_wrn after the exit, expected 1 1", v));
    chk(c[0] === 1'b0, "INIT was set by the exit event");
    f = mk_std(11'h102, 4'd1, 1'b0); send(0, 0, f, ok); chk(ok, "no transmission after the recovery");
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors); $finish;
  end
  initial begin #90000000; $display("TB FAIL watchdog"); $finish; end
endmodule

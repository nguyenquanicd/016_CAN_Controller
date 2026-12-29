`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-47: control and command behaviour (external bug list of 2026-12-28, BUG-632 to BUG-637). The expected
// values come from the bug list and the register description, not from the RTL.
//   Q   BUG-632 (CAN_39)  a written 0 of cfd_txb_req, cfd_txb_cancel and cfd_txb_trtx changes nothing: the requests of
//                         the other buffers stay and every requested frame is sent once
//   R   BUG-633 (CAN_05)  the soft reset clears all 19 flags that REQ-RESET-003 lists, hpm included, and no other flag
//                         and, during a frame of the node, lets this frame end and removes the waiting request
//   T   BUG-636 (CAN_06)  a rejected timing tuple: cfd_ctrl.init reads 1 again; software can correct it and start
//   D   BUG-637 (CAN_16)  an illegal data tuple with brse = 0 does not stop the node, it does with brse = 1
//   W   BUG-634 (CAN_35)  wake-up by a frame of another node, and by software that clears sleep_req
//       BUG-639           wake_ack written directly before sleep_req, and wake_ack in sleep, do not wake the node
//   I   BUG-635 (CAN_37)  INIT in every field of a frame (I0 Classic base, I1 Classic extended, I2 FD extended with
//                         bit rate switch), as receiver and as transmitter: the frame is completed
//                         (acknowledged and stored, or sent), init_ack rises after it, nothing new is started
//   J   BUG-635           INIT in a frame that ends with an error, in the wait after a CRC error of an FD frame (the
//                         one field that no good frame has), and on a bus that is stuck dominant: bounded
//   O   (CAN_33)          at most two overload frames in a row while the Rx path is blocked
//       BUG-638           each of these flags starts in the first intermission bit (counted by the bus monitor)
// +ONLY=<cases>, for example +ONLY=W or +ONLY=I0J, runs these cases only; without it all of them run.
// Not checked: the INIT of a safety stop (tb_sys_saf, SVA-030) and of the bus-off (tb_sys_canbug).
module tb_sys_ctlbug;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_REQ = 16'hA0, R_TRTX = 16'hB8, R_CDONE = 16'hAC, R_WAKE = 16'h2C, R_WKSRC = 16'hF8;
  localparam logic [15:0] R_INJ = 16'h38, R_SRST = 16'h7C;
  localparam logic [31:0] SLP = 32'h2000, WK = 32'd20 << 4;
  localparam int IDLE = 1, INTEG = 0;
  logic [31:0] v, c, w0, w1, w2, nbt0, dbt0;
  logic [511:0] d;
  logic ok, got;
  frame_t f, g;
  logic [31:0] seen;
  // frame fields (states 2 to 23 of the bit stream processor) that the frame formats of ISO 11898-1 have
  localparam logic [31:0] FLD [3] = '{32'h00EC_613C, 32'h00EC_63FC, 32'h00EF_FDFC};
  string only = "";
  int tec, rec, tec0, rec0, falls2 = 0, cnt, bad_ack;
  always @(negedge tx2) falls2++;

  // overload frames of N2 since the last start of frame
  int ovl_row = 0, ovl_max = 0, ovl_tot = 0;
  logic [4:0] st_q = 0;
  wire [4:0] st2 = n2.dut.u_bsp.reg_fsm_bsp_current_state;
  always @(posedge n2.dut.i_clk_can) begin
    st_q <= st2;
    if (st2 != st_q) begin
      if (st2 == 5'd28) begin ovl_row++; ovl_tot++; if (ovl_row > ovl_max) ovl_max = ovl_row; end
      if (st2 == 5'd3) ovl_row = 0;
    end
  end

  task automatic put(input int nd, input int b, input frame_t fr);
    n_put_tx(nd, b, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, 16'hB000 + 16'(b));
  endtask
  task automatic drain(input int nd, output int k);
    k = 0;
    do begin n_rx0_pop(nd, got, w0, w1, w2, d); if (got) k++; end while (got);
  endtask
  task automatic wait_ack(input int max_us, output int us);
    us = 0;
    do begin #1000; us++; rd(2, R_STS, v); end while (!v[2] && us < max_us);
  endtask

  function automatic bit sel(input string id);             // id: one letter, or I and the frame kind
    if (only == "") return 1;
    for (int i = 0; i <= only.len() - id.len(); i++) if (only.substr(i, i + id.len() - 1) == id) return 1;
    return 0;
  endfunction

  initial begin
    void'($value$plusargs("ONLY=%s", only));
    #3000;
    fork n_configure(0, OPTS, 2, 8'd0); n_configure(1, OPTS, 2, 8'd0); n_configure(2, OPTS, 2, 8'd0); join
    #60000;

    if (sel("Q")) begin
    case_begin("SYS-C-47 Q", "written zeros of the Tx commands");
    put(1, 0, mk_std(11'h001, 4'd8, 1'b0)); put(1, 1, mk_std(11'h002, 4'd8, 1'b0));
    for (int b = 0; b < 8; b++) put(0, b, mk_std(11'h100 + 11'(b), 4'd1, 1'b0));
    n_apb_write(1, R_REQ, 32'h3); #60000;                    // N1 keeps the bus busy
    for (int b = 0; b < 8; b++) begin
      n_apb_write(0, R_REQ, 32'd1 << b); #1000; rd(0, R_REQ, v);
      chk(v === (32'd2 << b) - 32'd1, $sformatf("BUG-632: cfd_txb_req %h after the write of bit %0d, expected %h", v, b, (32'd2 << b) - 32'd1));
    end
    n_apb_write(0, R_REQ, 32'h0); #1000; rd(0, R_REQ, v);
    chk(v === 32'hFF, $sformatf("BUG-632: cfd_txb_req %h after a write of 0, expected FF", v));
    #3500000; rd(0, R_TXB_DONE, v);
    chk(v === 32'hFF, $sformatf("BUG-632: cfd_txb_done %h, expected all 8 frames sent", v));
    rd(0, R_REQ, v); chk(v === 32'd0, $sformatf("cfd_txb_req %h after the frames, expected 0 (cleared by the hardware)", v));
    drain(2, cnt); chk(cnt == 10, $sformatf("N2 received %0d frames, expected 10 (each one once)", cnt));
    drain(0, cnt); drain(1, cnt);
    // cancel: buffer 0 is on the bus; the cancellation of a waiting buffer stays pending until its frame ends (10.12.9)
    n_apb_write(0, R_TXB_DONE, 32'hFF); n_apb_write(0, R_CDONE, 32'hFF);
    for (int b = 0; b < 4; b++) put(0, b, mk_std(11'h110 + 11'(b), 4'd8, 1'b0));
    n_apb_write(0, R_REQ, 32'h1); #60000; n_apb_write(0, R_REQ, 32'hE); #2000;
    n_apb_write(0, R_TXB_CANCEL, 32'h2); #1000; rd(0, R_TXB_CANCEL, c);
    n_apb_write(0, R_TXB_CANCEL, 32'h4); #1000; rd(0, R_TXB_CANCEL, v);
    chk(c === 32'h2, $sformatf("set-up: cfd_txb_cancel %h, the cancellation of buffer 1 is not pending", c));
    chk(v === 32'h6, $sformatf("BUG-632: cfd_txb_cancel %h then %h: a write for buffer 2 removed bit 1", c, v));
    #900000; drain(2, cnt); chk(cnt == 2, $sformatf("BUG-632: N2 received %0d frames, expected 2 (buffers 1 and 2 were cancelled)", cnt));
    rd(0, R_CDONE, v); chk(v === 32'h6, $sformatf("BUG-632: cfd_txb_cdone %h, expected 6", v));
    rd(0, R_TXB_DONE, v); chk(v === 32'h9, $sformatf("BUG-632: cfd_txb_done %h, expected 9", v));
    rd(0, R_TXB_CANCEL, v); chk(v === 32'h0, $sformatf("cfd_txb_cancel %h after the frames, expected 0", v));
    drain(1, cnt);
    case_end();
    end

    if (sel("R")) begin
    case_begin("SYS-C-47 R", "flags after the soft reset");
    n_apb_write(2, R_IRQ, 32'hFFFF_FFFF); #1000;
    n_apb_write(2, R_INJ, 32'hFFFF_FFFF); #2000; n_apb_write(2, R_INJ, 32'h0); #2000;
    rd(2, R_IRQ, c); chk(c === 32'hFFFF_FFFF, $sformatf("set-up: cfd_irq_raw %h after the injection of all flags", c));
    n_apb_write(2, 16'h34, 32'h8000_0000); n_apb_write(2, 16'h44, 32'h3); #1000;
    chk(irq0_2 || irq1_2, "set-up: no interrupt with hpm set and enabled");
    n_apb_write(2, R_SRST, 32'h1); #20000; rd(2, R_IRQ, v);
    chk(v === 32'h7F5F_0000, $sformatf("BUG-633: cfd_irq_raw %h after the soft reset, expected 7F5F0000 (REQ-RESET-003)", v));
    chk(!irq0_2 && !irq1_2, "BUG-633: the interrupt of hpm is still active after the soft reset");
    n_apb_write(2, 16'h34, 32'h0); n_apb_write(2, R_IRQ, 32'hFFFF_FFFF);
    // while N2 sends a frame: the reset waits, the frame is completed, the waiting request is removed (HDS 10.10)
    put(2, 0, mk_std(11'h120, 4'd8, 1'b0)); put(2, 1, mk_std(11'h121, 4'd8, 1'b0)); n_tx_request(2, 32'h3); @(negedge tx2); #60000;
    n_apb_write(2, R_SRST, 32'h1); #1000; rd(2, R_SRST, v);
    chk(v[1] === 1'b1, $sformatf("cfd_srst %h: srst_busy 0 while a frame is sent", v));
    #900000; rd(2, R_SRST, v); rd(2, R_REQ, c);
    chk(v[1:0] === 2'b00 && c === 32'h0, $sformatf("cfd_srst %h, cfd_txb_req %h after the frame, expected 0", v, c));
    drain(0, cnt); chk(cnt == 1, $sformatf("N0 received %0d frames of N2, expected 1 (soft reset during the first of two)", cnt));
    drain(1, cnt);
    case_end();
    end

    if (sel("T")) begin
    case_begin("SYS-C-47 T", "rejected timing tuple");
    rd(2, n2.A_NBT, nbt0); rd(2, n2.A_DBT, dbt0);
    set_ctrl(2, OPTS | 32'h3); #4000;
    n_apb_write(2, n2.A_NBT, {7'd1, 7'd0, 9'd2, 9'd0});      // 7 tq
    n_apb_write(2, R_CTRL, OPTS); #100; n_apb_write(2, R_CTRL, OPTS);   // the second write must not hide the rejection
    #60000; rd(2, R_CTRL, c); rd(2, R_STS, v);
    chk(c[0] === 1'b1, $sformatf("BUG-636: cfd_ctrl %h: init reads 0 although the node stays in INIT", c));
    chk(v[2] === 1'b1 && v[13] === 1'b1, $sformatf("cfd_sts %h: expected cfg_fix 1 and init_ack 1", v));
    n_apb_write(2, R_CTRL, OPTS | 32'h3); #4000; n_apb_write(2, n2.A_NBT, nbt0);
    n_apb_write(2, R_CTRL, OPTS); #100000; rd(2, R_CTRL, c); rd(2, R_STS, v);
    chk(c[0] === 1'b0 && v[2] === 1'b0 && v[13] === 1'b0, $sformatf("cfd_ctrl %h, cfd_sts %h: the node does not start with the corrected tuple", c, v));
    case_end();
    end

    if (sel("D")) begin
    case_begin("SYS-C-47 D", "illegal data tuple with and without bit rate switch");
    set_ctrl(2, OPTS | 32'h43); #4000; n_apb_write(2, n2.A_DBT, 32'd0);
    n_apb_write(2, R_CTRL, OPTS | 32'h40); #100000; rd(2, R_STS, v); rd(2, R_CTRL, c);
    chk(v[2] === 1'b0 && c[0] === 1'b0, $sformatf("BUG-637: cfd_sts %h, cfd_ctrl %h: INIT not left with fdoe = 1, brse = 0", v, c));
    chk(v[13] === 1'b1, $sformatf("cfd_sts %h: cfg_fix 0 with an illegal data tuple and fdoe = 1", v));
    put(2, 0, mk_std(11'h2AA, 4'd4, 1'b0)); n_tx_request(2, 32'h1); n_wait_tx_done(2, 0, 2000000, ok);
    chk(ok, "BUG-637: no Classic frame sent with fdoe = 1, brse = 0");
    set_ctrl(2, OPTS | 32'h43); #4000; n_apb_write(2, R_CTRL, OPTS | 32'hC3); #1000;   // brse is a protected field: first the window
    n_apb_write(2, R_CTRL, OPTS | 32'hC0); #60000;
    rd(2, R_STS, v); rd(2, R_CTRL, c);
    chk(c[7] === 1'b1, "set-up: brse not written");
    chk(v[2] === 1'b1 && v[13] === 1'b1 && c[0] === 1'b1, $sformatf("cfd_sts %h, cfd_ctrl %h: illegal data tuple accepted with brse = 1", v, c));
    n_apb_write(2, R_CTRL, OPTS | 32'h3); #4000; n_apb_write(2, n2.A_DBT, dbt0); n_apb_write(2, R_CTRL, OPTS); #100000;
    n_apb_write(2, R_TXB_CANCEL, 32'h1); #400000;           // a request left by a failed check must not disturb the next case
    drain(0, cnt); drain(1, cnt);
    case_end();
    end

    if (sel("W")) begin
    case_begin("SYS-C-47 W", "wake-up by a frame and by software");
    for (int k = 0; k < 2; k++) begin
      set_ctrl(2, OPTS | 32'h3); #4000; n_apb_write(2, R_WAKE, WK | (k == 0 ? 32'h2 : 32'h0)); set_ctrl(2, OPTS); #60000;
      n_apb_write(2, R_WKSRC, 32'hFF); n_apb_write(2, R_CTRL, OPTS | SLP); #60000;
      rd(2, R_STS, v); chk(v[6] === 1'b1, $sformatf("set-up: cfd_sts %h: not asleep", v));
      if (k == 0) begin put(0, 0, mk_std(11'h000, 4'd1, 1'b0)); n_tx_request(0, 32'h1); #300000; end
      else begin n_apb_write(2, R_CTRL, OPTS); #10000; end
      rd(2, R_STS, v); rd(2, R_WKSRC, c);
      chk(v[11] === 1'b1 && v[6] === 1'b0, $sformatf("BUG-634: cfd_sts %h after wake-up %0d (0 frame, 1 software): expected wake_pend 1, sleep 0", v, k));
      chk(n2.o_wake_req === 1'b1, "o_wake_req 0 after the wake-up");
      chk(c[2:0] === (k == 0 ? 3'b001 : 3'b000), $sformatf("cfd_wksrc %h after wake-up %0d", c, k));
      n_apb_write(2, R_WAKE, WK | (k == 0 ? 32'h3 : 32'h1)); #200000;
      rd(2, R_STS, v); chk(v[11] === 1'b0 && v[6] === 1'b0, $sformatf("cfd_sts %h after the acknowledge", v));
      put(2, 0, mk_std(11'h222, 4'd1, 1'b0)); n_apb_write(2, R_TXB_DONE, 32'hFF); n_tx_request(2, 32'h1); n_wait_tx_done(2, 0, 2000000, ok);
      chk(ok, "BUG-634: the node sends nothing after the wake-up");
    end
    #60000; n_apb_write(2, R_WAKE, WK | 32'h1); n_apb_write(2, R_CTRL, OPTS | SLP); #60000;   // N2 is awake: nothing to acknowledge
    rd(2, R_STS, v); chk(v[11] === 1'b0 && v[6] === 1'b1, $sformatf("BUG-639: cfd_sts %h: wake_ack before sleep_req: expected sleep 1, wake_pend 0", v));
    rd(2, R_CTRL, v); chk(v[13] === 1'b1, $sformatf("BUG-639: cfd_ctrl %h: wake_ack removed sleep_req", v));
    n_apb_write(2, R_CTRL, OPTS | SLP); #60000; n_apb_write(2, R_WAKE, WK | 32'h1); #60000;
    rd(2, R_STS, v); chk(v[11] === 1'b0 && v[6] === 1'b1, $sformatf("BUG-639: cfd_sts %h: wake_ack in sleep: expected sleep 1, wake_pend 0", v));
    rd(2, R_WAKE, v); chk(v[0] === 1'b0, "wake_ack is not cleared in sleep");
    n_apb_write(2, R_CTRL, OPTS); #10000; n_apb_write(2, R_WAKE, WK | 32'h1); #200000;
    rd(2, R_STS, v); chk(v[11] === 1'b0 && v[6] === 1'b0, $sformatf("cfd_sts %h: not awake at the end", v));
    drain(0, cnt); drain(1, cnt); drain(2, cnt);
    case_end();
    end

    if (sel("I")) begin
    case_begin("SYS-C-47 I", "INIT inside a frame");
    n_configure(0, OPTS | 32'hC0, 2, 8'd0); n_configure(1, OPTS | 32'hC0, 2, 8'd0); n_configure(2, OPTS | 32'hC0, 2, 8'd0); #60000;
    for (int kind = 0; kind < 3; kind++) if (sel($sformatf("I%0d", kind))) for (int tx = 0; tx < 2; tx++) begin seen = 0; for (int s = 2; s <= 23; s++) if (FLD[kind][s]) begin
      case (kind)
        0:       f = pat(11'h155, 4'd8);
        1:       begin f = pat(11'h155, 4'd4); f.id29 = 29'h0AAA_5555; f.xtd = 1; end
        default: begin f = mk_fd(11'h155, 4'd9, 1'b1); f.id29 = 29'h0AAA_5555; f.xtd = 1; end
      endcase
      g = mk_std(11'h7F0, 4'd1, 1'b0);
      n_apb_write(2, R_TXB_DONE, 32'h3); n_apb_write(0, R_TXB_DONE, 32'h3);
      n_ecnt(0, tec0, rec0); put(tx ? 2 : 0, 0, f); if (tx) put(2, 1, g);
      falls2 = 0; n_tx_request(tx ? 2 : 0, 32'h1);
      if (tx) begin @(negedge tx2); n_tx_request(2, 32'h2); end   // the second request must wait for the end of INIT
      got = 0;                                              // INIT is written when N2 is in the frame field s
      if (!tx && s == 2) begin @(negedge bus_level); #500; got = 1; end   // a receiver has no SOF state before its sample
      for (int w = 0; w < 14000 && !got; w++) begin @(posedge n2.dut.i_clk_can); got = (st2 == 5'(s)); end
      if (!got) begin #60000; if (tx) n_wait_tx_done(2, 1, 1000000, ok); #60000; drain(0, cnt); drain(1, cnt); drain(2, cnt); continue; end
      seen[s] = 1;
      n_apb_write(2, R_CTRL, OPTS | 32'hC1); #200; rd(2, R_STS, v);
      if (tx || s != 2) chk(v[2] === 1'b0, $sformatf("BUG-635: init_ack 1 inside the frame (kind %0d, tx %0d, field %0d)", kind, tx, s));
      wait_ack(400, cnt); chk(v[2] === 1'b1, $sformatf("init_ack still 0 %0d us after INIT (kind %0d, tx %0d, field %0d)", cnt, kind, tx, s));
      if (!tx && s == 2) begin n_wait_tx_done(0, 0, 1000000, ok); chk(ok, $sformatf("INIT in the SOF bit: N0 did not complete its frame (kind %0d)", kind)); end
      #40000;
      if (tx) begin
        rd(2, R_TXB_DONE, v); chk(v[1:0] === 2'b01, $sformatf("BUG-635: cfd_txb_done %h: expected the frame on the bus sent and no other (kind %0d, field %0d)", v, kind, s));
        n_rx0_pop(0, got, w0, w1, w2, d); chk(got, $sformatf("BUG-635: N0 did not receive the frame (kind %0d, field %0d)", kind, s));
        if (got) check_rx("INIT of the transmitter, N0", f, w0, w1, w2, d);
      end else begin
        if (s == 2) begin                                    // the SOF bit is not sampled yet: the whole frame or nothing of it
          cnt = falls2; n_rx0_pop(2, got, w0, w1, w2, d);
          chk(got == (cnt > 0), $sformatf("INIT in the SOF bit: frame stored %b, N2 drove the bus %0d times (kind %0d)", got, cnt, kind));
        end else begin
        chk(falls2 > 0, $sformatf("BUG-635: no acknowledge of the frame on the bus (kind %0d, field %0d)", kind, s));
        n_rx0_pop(2, got, w0, w1, w2, d); chk(got, $sformatf("BUG-635: the frame on the bus is not stored (kind %0d, field %0d)", kind, s));
        if (got) check_rx("INIT of the receiver, N2", f, w0, w1, w2, d);
        end
      end
      n_ecnt(0, tec, rec); chk(rec <= rec0 && tec <= tec0, $sformatf("BUG-635: N0 counted an error, TEC %0d REC %0d (kind %0d, field %0d)", tec, rec, kind, s));
      falls2 = 0; #30000; chk(falls2 == 0, $sformatf("N2 drives the bus in INIT (kind %0d, tx %0d, field %0d)", kind, tx, s));
      n_apb_write(2, R_CTRL, OPTS | 32'hC0); #30000;
      if (tx) begin n_wait_tx_done(2, 1, 1000000, ok); chk(ok, $sformatf("the waiting request is not sent after INIT (kind %0d, field %0d)", kind, s)); #30000; end
      drain(0, cnt); drain(1, cnt); drain(2, cnt);
      end
      $display("     kind %0d, tx %0d: INIT requested in the frame fields %b (field 23 to 2)", kind, tx, seen[23:2]);
      chk(seen === FLD[kind], $sformatf("coverage: kind %0d, tx %0d: INIT requested in the frame fields %b, expected %b", kind, tx, seen[23:2], FLD[kind][23:2]));
    end
    n_configure(0, OPTS, 2, 8'd0); n_configure(1, OPTS, 2, 8'd0); n_configure(2, OPTS, 2, 8'd0); #60000;
    case_end();
    end

    if (sel("J")) begin
    case_begin("SYS-C-47 J", "INIT and a frame that cannot be completed");
    bus.mon.allow(1, "SYS-C-47 J: injected errors");
    n_apb_write(2, R_TXB_DONE, 32'h3); put(2, 0, pat(11'h155, 4'd8)); n_tx_request(2, 32'h1); @(negedge tx2);
    #60000; n_apb_write(2, R_CTRL, OPTS | 32'h1); #3000;
    inj_dom = 1; #14000; inj_dom = 0;                       // the frame is destroyed after the INIT
    wait_ack(100, cnt); chk(v[2] === 1'b1, "init_ack 0 after an error in the frame");
    falls2 = 0; #300000; chk(falls2 == 0, "the destroyed frame is sent again in INIT");
    rd(2, R_TXB_DONE, v); chk(v[0] === 1'b0, "the destroyed frame is reported as sent");
    n_apb_write(2, R_CTRL, OPTS); n_wait_tx_done(2, 0, 2000000, ok); chk(ok, "the destroyed frame is not sent after INIT");
    // N2 alone sees one inverted CRC bit of an FD frame: it waits, sends its error flag, and only then acts on INIT
    drain(0, cnt); drain(1, cnt); drain(2, cnt);
    n_configure(0, OPTS | 32'h40, 2, 8'd0); n_configure(1, OPTS | 32'h40, 2, 8'd0); n_configure(2, OPTS | 32'h40, 2, 8'd0); #60000;
    n_apb_write(0, R_TXB_DONE, 32'h1); put(0, 0, mk_fd(11'h157, 4'd9, 1'b0)); n_tx_request(0, 32'h1); got = 0;
    for (int w = 0; w < 40000 && !got; w++) begin @(posedge n2.dut.i_clk_can); got = (st2 == 5'd18); end
    #200; flip2 = 1; #2000; flip2 = 0; got = 0;             // the first CRC bit, nominal bit time 2 us
    for (int w = 0; w < 8000 && !got; w++) begin @(posedge n2.dut.i_clk_can); got = (st2 == 5'd20); end
    chk(got, "set-up: N2 does not see the CRC error");
    falls2 = 0; n_apb_write(2, R_CTRL, OPTS | 32'h41); #200; rd(2, R_STS, v);
    chk(v[2] === 1'b0, "BUG-635: init_ack 1 before the error flag of a CRC error");
    wait_ack(100, cnt); chk(v[2] === 1'b1, "init_ack 0 after a CRC error");
    chk(falls2 == 1, $sformatf("BUG-635: %0d error flags of N2 after the CRC error, expected 1", falls2));
    n_wait_tx_done(0, 0, 2000000, ok); chk(ok, "the frame is not repeated for N1");
    n_rx0_pop(2, got, w0, w1, w2, d); chk(!got, "N2 stored the frame with the CRC error or a frame in INIT");
    n_configure(0, OPTS, 2, 8'd0); n_configure(1, OPTS, 2, 8'd0); n_configure(2, OPTS, 2, 8'd0);
    #60000; put(0, 0, pat(11'h156, 4'd8)); n_tx_request(0, 32'h1); @(negedge tx0); #60000;
    n_apb_write(2, R_CTRL, OPTS | 32'h1); inj_dom = 1; wait_ack(200, cnt);
    chk(v[2] === 1'b1 && cnt < 60, $sformatf("init_ack %b after %0d us on a bus that is stuck dominant", v[2], cnt));
    inj_dom = 0; #400000; n_apb_write(2, R_CTRL, OPTS); #200000;
    bus.mon.allow(0, "");
    drain(0, cnt); drain(1, cnt); drain(2, cnt);
    case_end();
    end

    if (sel("O")) begin
    case_begin("SYS-C-47 O", "overload frames in a row");
    set_ctrl(2, OPTS | 32'h1_0003); #4000; set_ctrl(2, OPTS | 32'h1_0000); #60000;
    for (int b = 0; b < 8; b++) begin put(0, b, mk_std(11'h100 + 11'(b), 4'd1, 1'b0)); put(1, b, mk_std(11'h200 + 11'(b), 4'd1, 1'b0)); end
    n_apb_write(0, R_TXB_DONE, 32'hFF); n_apb_write(1, R_TXB_DONE, 32'hFF);
    bus.mon.allow(1, "SYS-C-47 O: overload flags that N2 requests");   // the monitor reports every overload flag
    n2.ram_extra = 60000; ovl_max = 0; ovl_tot = 0; tec0 = bus.mon.n_ovl_bit[1]; rec0 = bus.mon.n_ovl_bit[2];         // the message RAM of N2 answers too late
    n_apb_write(0, R_REQ, 32'hFF); n_apb_write(1, R_REQ, 32'hFF); #6000000;
    $display("     overload frames of N2: %0d, at most %0d in a row", ovl_tot, ovl_max);
    chk(ovl_tot > 0, "set-up: no overload frame");
    tec = bus.mon.n_ovl_bit[1] - tec0; rec = bus.mon.n_ovl_bit[2] - rec0;
    chk(tec == ovl_tot && rec == 0, $sformatf("BUG-638: %0d overload flags start in intermission bit 1 and %0d in bit 2, expected %0d and 0", tec, rec, ovl_tot));
    chk(ovl_max <= 2, $sformatf("CAN_33: %0d overload frames in a row, expected at most 2", ovl_max));
    n2.ram_extra = 0; #2000000; bus.mon.allow(0, "");
    rd(0, R_TXB_DONE, v); rd(1, R_TXB_DONE, c); chk(v[7:0] === 8'hFF && c[7:0] === 8'hFF, $sformatf("frames not sent: done %h %h", v, c));
    case_end();
    end

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #250000000; $display("TB FAIL watchdog in case %s", cur_case); $finish; end
endmodule

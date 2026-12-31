`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-50: behaviour of the external bug report of 2026-12-30. The expected values come from that report,
// ISO 11898-1 and the register description, not from the RTL.
//   S   BUG-658 (CAN_40)  busy of the soft reset falls only when the Tx requests are cleared and no header read follows;
//                         the reset is swept over the request writes and the header scan
//   P   BUG-657 (CAN_45)  cfd_ttb_per has no effect while the time-triggered mode is off: one request, one frame
//   W   BUG-652 (CAN_55)  after a wake-up the node waits the transceiver delay and then 11 recessive bits before its SOF;
//                         a dominant pulse in the 11 bits restarts them; no delay without transceiver control
//   F   BUG-653 (CAN_56)  sleep_req inside a frame with wake_bus = 1: the frame is acknowledged and stored, the node
//                         sleeps, and the next frame wakes it
//   R   BUG-651, BUG-654 (CAN_53, CAN_50)  a good frame lowers REC of a sleeping node; cfd_ecnt.rec reads 127 at most
//   D   BUG-650           bit error of the data phase with the TDC: the code follows the level that disturbed the bit
// +ONLY=<letters> runs these cases only.
module tb_sys_rptbug;
`include "sys_env.svh"
`include "sys_err_env.svh"
  localparam logic [15:0] R_REQ = 16'hA0, R_PER = 16'h23C, R_WAKE = 16'h2C, R_WKSRC = 16'hF8, R_SRST = 16'h7C, R_ECNT = 16'h24;
  localparam logic [31:0] SLP = 32'h2000, WAKE_BUS = 32'h2, TRCV_ON = 32'h4, WAKE_ACK = 32'h1;
  localparam logic [31:0] FD5 = OPTS | 32'h8C0;            // fdoe, brse, tdc_ena
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic ok, got;
  string only = "";
  frame_t f;
  int cnt, n_rd0 = 0, falls2 = 0, bad_rd, bad_req, t_us;
  real t_a, t_b;
  always @(negedge tx2) falls2++;
  always @(posedge n0.dut.i_clk_bus) if (n0.dut.u_txh.o_tx_ram_req) n_rd0++;

  function automatic bit sel(input string id);
    if (only == "") return 1;
    for (int i = 0; i < only.len(); i++) if (only.substr(i, i) == id) return 1;
    return 0;
  endfunction
  task automatic drain(input int nd, output int k);
    k = 0;
    do begin n_rx0_pop(nd, got, w0, w1, w2, d); if (got) k++; end while (got);
  endtask
  task automatic wake2(input logic [31:0] bits, input int wup, input int dly);
    set_ctrl(2, OPTS | 32'h3); n_apb_write(2, R_WAKE, bits | (32'(wup) << 4) | (32'(dly) << 12)); set_ctrl(2, OPTS); #60000;
    n_apb_write(2, R_WKSRC, 32'hFF);
  endtask
  task automatic sleep2;
    set_ctrl(2, OPTS | SLP); #60000;
    rd(2, R_STS, v); chk(v[6] === 1'b1, $sformatf("cfd_sts %h: N2 is not asleep", v));
  endtask

  initial begin
    void'($value$plusargs("ONLY=%s", only));
    #3000;
    fork n_configure(0, OPTS, 2, 8'd0); n_configure(1, OPTS, 2, 8'd0); n_configure(2, OPTS, 2, 8'd0); join
    #60000;

    if (sel("S")) begin
      case_begin("SYS-C-50 S", "busy of the soft reset covers the clear of the requests");
      set_ctrl(0, OPTS | 32'h1); #30000;
      for (int b = 0; b < 8; b++) begin f = mk_std(11'h300 + 11'(b), 4'd1, 1'b0); n_put_tx(0, b, f.id29, 0, 0, 0, 0, f.dlc, f.data, 16'h0); end
      bad_rd = 0; bad_req = 0;
      for (int dly = 0; dly < 60; dly++) begin
        n_apb_write(0, R_REQ, 32'hFF);
        repeat (dly) @(posedge n0.dut.i_clk_bus);
        n_apb_write(0, R_SRST, 32'h1);
        cnt = 0;
        do begin rd(0, R_SRST, v); cnt++; end while (v[1:0] != 0 && cnt < 200);
        rd(0, R_REQ, v);
        if (v != 0) bad_req++;
        cnt = n_rd0; #1000;
        if (n_rd0 != cnt) bad_rd++;
        rd(0, R_REQ, v); if (v != 0) bad_req++;
      end
      chk(bad_req == 0, $sformatf("BUG-658: cfd_txb_req is not 0 after busy fell in %0d of 60 resets", bad_req));
      chk(bad_rd == 0, $sformatf("BUG-658: Tx element reads after busy fell in %0d of 60 resets", bad_rd));
      set_ctrl(0, OPTS); #60000;
      drain(1, cnt); chk(cnt == 0, $sformatf("%0d frames of the removed requests were sent", cnt));
      f = pat(11'h310, 4'd2); send_frame(0, 1, f, 16'h1); #20000; expect_rx(1, "after the resets N1", f); drain(2, cnt);
      case_end();
    end

    if (sel("P")) begin
      case_begin("SYS-C-50 P", "periodic Tx buffers without the time-triggered mode");
      set_ctrl(0, OPTS | 32'h3); n_apb_write(0, R_PER, 32'hFFFF_FFFF); set_ctrl(0, OPTS); #60000;
      drain(1, cnt); drain(2, cnt);
      f = pat(11'h320, 4'd2); send_frame(0, 2, f, 16'h2); #1500000;
      drain(1, cnt); chk(cnt == 1, $sformatf("BUG-657: one request sent %0d frames", cnt));
      rd(0, R_REQ, v); chk(v === 32'd0, $sformatf("BUG-657: cfd_txb_req %h after the frame", v));
      set_ctrl(0, OPTS | 32'h3); n_apb_write(0, R_PER, 32'h0); set_ctrl(0, OPTS); #60000;
      drain(2, cnt);
      case_end();
    end

    if (sel("W")) begin
      case_begin("SYS-C-50 W", "bus integration after a wake-up");
      // k: 0 transceiver delay 16 us, 1 no transceiver control, 2 as 0 with a dominant pulse after the delay
      for (int k = 0; k < 3; k++) begin
        wake2(k == 1 ? WAKE_BUS : (WAKE_BUS | TRCV_ON), 2, 10); sleep2();
        f = pat(11'h330, 4'd2); n_put_tx(2, 0, f.id29, 0, 0, 0, 0, f.dlc, f.data, 16'h3);
        inj_dom = 1; #3000; inj_dom = 0; #60000;
        chk(n2.o_wake_req === 1'b1, "set-up: no wake-up by the dominant level");
        falls2 = 0; n_apb_write(2, R_TXB_DONE, 32'hFF);
        n_apb_write(2, R_WAKE, (k == 1 ? WAKE_BUS : (WAKE_BUS | TRCV_ON)) | WAKE_ACK | (32'd2 << 4) | (32'd10 << 12));
        t_a = $realtime; n_tx_request(2, 32'h1);
        t_b = 0;
        if (k == 2) begin #(28000); chk(falls2 == 0, "SOF before the pulse"); inj_dom = 1; #1000; inj_dom = 0; t_b = $realtime - t_a; end
        while (falls2 == 0 && $realtime - t_a < 200000) #100;
        t_b = (k == 2) ? $realtime - t_a - t_b : $realtime - t_a;
        if (k == 0) chk(t_b > 36000 && t_b < 44000, $sformatf("BUG-652: first SOF %0.1f us after wake_ack, expected 16 us delay and 22 us integration", t_b / 1000));
        if (k == 1) chk(t_b > 20000 && t_b < 28000, $sformatf("BUG-652: first SOF %0.1f us after wake_ack without transceiver control, expected 22 us", t_b / 1000));
        if (k == 2) chk(t_b > 19000 && t_b < 28000, $sformatf("BUG-652: first SOF %0.1f us after the end of a dominant pulse, expected 22 us", t_b / 1000));
        n_wait_tx_done(2, 0, 1000000, ok); chk(ok, "no frame after the wake-up");
        #60000; drain(0, cnt); chk(cnt == 1, $sformatf("N0 received %0d frames, expected 1", cnt)); drain(1, cnt);
      end
      wake2(0, 2, 0);
      case_end();
    end

    if (sel("F")) begin
      case_begin("SYS-C-50 F", "sleep request inside a frame with wake-up by the bus");
      for (int k = 0; k < 3; k++) begin                      // wake-up filter length 0, 1 and 20
        wake2(WAKE_BUS, k == 2 ? 20 : k, 0);
        f = pat(11'h55B, 4'd4); n_put_tx(0, 0, f.id29, 0, 0, 0, 0, f.dlc, f.data, 16'h4);
        falls2 = 0; n_apb_write(0, R_TXB_DONE, 32'hFF); n_tx_request(0, 32'h1); #20000;
        set_ctrl(2, OPTS | SLP);
        n_wait_tx_done(0, 0, 2000000, ok); chk(ok, "N0 did not complete");
        #60000;
        chk(falls2 == 1, $sformatf("BUG-653 wup_len %0d: %0d dominant pulses of N2, expected its acknowledge", k, falls2));
        rd(2, R_STS, v); chk(v[6] === 1'b1 && v[11] === 1'b0, $sformatf("BUG-653 wup_len %0d: cfd_sts %h, expected sleep 1 and wake_pend 0", k, v));
        expect_rx(2, "BUG-653 frame at the sleep request N2", f); expect_rx_empty(2, "BUG-653 second copy");
        rd(2, R_WKSRC, v); chk(v[2:0] === 3'd0, $sformatf("cfd_wksrc %h before the next frame", v));
        f = pat(11'h000, 4'd1); send_frame(0, 0, f, 16'h5); #60000;
        rd(2, R_STS, v); rd(2, R_WKSRC, w0);
        chk(v[11] === 1'b1 && w0[2:0] === 3'b001, $sformatf("wup_len %0d: the next frame does not wake the node: cfd_sts %h cfd_wksrc %h", k, v, w0));
        n_apb_write(2, R_WAKE, WAKE_BUS | WAKE_ACK | (32'(k == 2 ? 20 : k) << 4)); #200000;
        rd(2, R_STS, v); chk(v[11] === 1'b0 && v[6] === 1'b0, "awake after the acknowledge");
        drain(1, cnt); drain(2, cnt);
      end
      wake2(0, 2, 0);
      case_end();
    end

    if (sel("R")) begin
      case_begin("SYS-C-50 R", "REC in sleep and its readback");
      sleep2(); set_ctrl(0, OPTS | 32'h1); set_ctrl(1, OPTS | 32'h1); #60000;
      repeat (4) begin inj_dom = 1; #14000; inj_dom = 0; #80000; end
      rd(2, R_ECNT, v); chk(v[7:0] === 8'd4, $sformatf("set-up: cfd_ecnt %h, REC 4", v));
      set_ctrl(0, OPTS); set_ctrl(1, OPTS); #60000;
      f = pat(11'h340, 4'd1); send_frame(0, 0, f, 16'h6); send_frame(0, 0, f, 16'h6); #40000;
      rd(2, R_ECNT, v); chk(v === 32'h2, $sformatf("BUG-651: cfd_ecnt %h after two good frames in sleep, expected 00000002", v));
      set_ctrl(0, OPTS | 32'h1); set_ctrl(1, OPTS | 32'h1); #60000;
      repeat (132) begin inj_dom = 1; #14000; inj_dom = 0; #50000; end
      rd(2, R_ECNT, v); chk(v === 32'h0002_007F, $sformatf("BUG-654: cfd_ecnt %h with REC 134, expected 0002007F", v));
      set_ctrl(0, OPTS); set_ctrl(1, OPTS); #60000;
      send_frame(0, 0, f, 16'h6); #40000;
      rd(2, R_ECNT, v); chk(v === 32'h0000_007F, $sformatf("BUG-651: cfd_ecnt %h after a good frame, expected 0000007F", v));
      drain(1, cnt); chk(cnt == 3, $sformatf("N1 received %0d of 3 frames", cnt)); drain(2, cnt);
      set_ctrl(2, OPTS); #20000; n_apb_write(2, R_WAKE, WAKE_ACK); #100000;
      case_end();
    end

    if (sel("D")) begin
      int n_dom, n_rec, bad;
      case_begin("SYS-C-50 D", "code of a data-phase bit error with the TDC");
      fork n_configure(0, FD5, 5, 8'd6); n_configure(1, FD5, 5, 8'd6); n_configure(2, FD5, 5, 8'd6); join
      #60000;
      inj_len = 200; n_dom = 0; n_rec = 0; bad = 0;
      // The data bits start at multiples of 200 ns after the SOF edge. The pulse covers one bit, moved by up to 12 ns, so that
      // no edge falls on a sample point; 28 bits in a row. Each error adds 8 to TEC of its transmitter, so N0 and N1 take
      // turns with 14 frames each and stay error active (TEC below 128). A bit that already has the forced level gives no
      // error: the code is read only when the error flag of the data phase (per_dat) of the transmitter is set.
      for (int k = 0; k < 28; k++) begin
        int nd;
        nd = k & 1;
        f.id29 = {11'h2AA, 18'd0}; f.xtd = 0; f.rtr = 0; f.fdf = 1; f.brs = 1; f.dlc = 4'd8; f.data = {64{8'hCA}};
        inj_off = 36100.0 + 200.0 * k + 12.0 * ((k % 3) - 1); inj_kind = 1 + ((k >> 1) & 1); inj_left = 1;
        cnt = inj_done; n_apb_write(nd, R_TXB_DONE, 32'h1); n_apb_write(nd, R_IRQ, 32'hFFFF_FFFF);
        n_put_tx(nd, 0, f.id29, 0, 0, 1, 1, f.dlc, f.data, 16'h7); n_tx_request(nd, 32'h1);
        t_us = 0; while (inj_done == cnt && t_us < 2000) begin #100; t_us++; end
        #(inj_off + 5000); rd(nd, R_IRQ, w0); rd(nd, R_LEC, v);
        if (w0[20]) case (v[5:3])
          3'd4: begin n_dom++; if (inj_kind != 2) bad++; end  // sent recessive, read dominant
          3'd5: begin n_rec++; if (inj_kind != 1) bad++; end  // sent dominant, read recessive
          default: ;
        endcase
        n_wait_tx_done(nd, 0, 1000000, ok); chk(ok, $sformatf("disturbed frame %0d of N%0d is not repeated", k, nd));
        #30000;
      end
      inj_left = 0; inj_kind = 0;
      chk(n_dom > 3 && n_rec > 3, $sformatf("set-up: %0d bit1 and %0d bit0 errors of the data phase", n_dom, n_rec));
      chk(bad == 0, $sformatf("BUG-650: %0d errors carry the code of the other level", bad));
      drain(1, cnt); drain(2, cnt);
      case_end();
    end

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #120000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

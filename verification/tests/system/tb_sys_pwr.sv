`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-19 of section 15.5 (power, sleep, wake-up, clock stop; REQ-PWR-001 to REQ-PWR-008): N2 is the
// node under test, N0 sends, N1 is a second receiver. Every case starts from the normal state of N2 (the helper
// recover). The expectations follow section 10.15 with the silent sleep of DEC-138 (TBD-048 to TBD-053).
module tb_sys_pwr;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_WAKE = 16'h2C, R_WKSRC = 16'hF8;
  localparam logic [31:0] SLEEP_REQ = 32'h00002000;
  localparam logic [31:0] OPTS_STOP = OPTS | 32'h00100000;       // init_stp_en (bit 20): INIT is set by a clock stop
  localparam logic [31:0] WAKE_BUS = 32'h2, TRCV_ON = 32'h4, WAKE_ACK = 32'h1;

  int tx2_falls = 0;
  always @(negedge tx2) tx2_falls++;

  frame_t fa, fb;
  logic ok, got;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic [31:0] wake_bits = TRCV_ON;
  int wup = 20, dly = 10;

  // The wake-up configuration crosses to the CAN domain with the INIT and CCE sequence of the configuration
  task automatic cfg_wake(input logic [31:0] bits);
    wake_bits = bits;
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_WAKE, bits | (32'(wup) << 4) | (32'(dly) << 12));
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #30000;
  endtask

  // init_stp_en is protected (BUG-417, 2026-12-22): it is written only while INIT = 1 and CCE = 1, so the case
  // enables it with an INIT and CCE sequence (before BUG-417 a write with INIT = 0 was taken)
  task automatic stp_on();
    set_ctrl(2, OPTS_STOP | 32'h3);
    set_ctrl(2, OPTS_STOP | 32'h1);
    set_ctrl(2, OPTS_STOP);
    #30000;
  endtask

  // Back to the normal state: acknowledge a wake-up, clear the flags, INIT cycle
  task automatic recover();
    n_apb_write(2, R_WAKE, wake_bits | WAKE_ACK | (32'(wup) << 4) | (32'(dly) << 12));
    #4000;
    n_apb_write(2, R_WKSRC, 32'hFF);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #100000;
    n_apb_write(2, R_TXB_DONE, 32'd1);
    do n_rx0_pop(0, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
  endtask

  task automatic start_frame(input frame_t fr, input logic [15:0] m);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
  endtask
  task automatic wait_n0(input string tag);
    n_wait_tx_done(0, 0, 1500000, ok);
    chk(ok, {tag, ": N0 did not complete"});
    #20000;
  endtask

  task automatic sts_bits(input string tag, input bit sleep, input bit pend, input bit init_ack);
    rd(2, R_STS, v);
    chk(v[6] === sleep, $sformatf("%s: sts.sleep = %b, expected %b", tag, v[6], sleep));
    chk(v[11] === pend, $sformatf("%s: sts.wake_pend = %b, expected %b", tag, v[11], pend));
    chk(v[2] === init_ack, $sformatf("%s: sts.init_ack = %b, expected %b", tag, v[2], init_ack));
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    cfg_wake(TRCV_ON | WAKE_BUS);
    fa = pat(11'h280, 4'd2);
    fb = pat(11'h281, 4'd2);

    case_begin("SYS-C-19", "no wake-up in the normal state");
    chk(n2.o_trcv_en === 1'b1, "o_trcv_en is low in normal mode with trcv_on");
    start_frame(fa, 16'h8000);
    wait_n0("normal state");
    rd(2, R_WKSRC, v);
    chk(v[2:0] === 3'd0, $sformatf("cfd_wksrc %h: a wake-up source is set in the normal state (the detector works only in sleep)", v));
    chk(n2.o_wake_req === 1'b0, "o_wake_req raised in the normal state");
    recover();
    case_end();
    cfg_wake(TRCV_ON);                                // from here on no wake-up by a dominant level

    case_begin("SYS-C-19", "sleep refused while a Tx request is pending");
    start_frame(fa, 16'h8100);
    #20000;                                           // N0 is in the middle of its frame
    n_put_tx(2, 0, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h8200);
    n_tx_request(2, 32'd1);                           // pending: the bus is busy
    #10000;
    set_ctrl(2, OPTS | SLEEP_REQ);
    #2000;
    rd(2, R_WKSRC, v);
    chk(v[7] === 1'b1, "slp_blk not set although a Tx request is pending");
    wait_n0("refusal");
    n_wait_tx_done(2, 0, 1500000, ok);
    chk(ok, "the pending frame of N2 was not sent: N2 went to sleep with a request pending");
    #100000;
    sts_bits("after the refusal", 1'b0, 1'b0, 1'b0);
    rd(2, R_CTRL, v);
    chk(v[13] === 1'b0, "sleep_req still set after the refusal");
    n_apb_write(2, R_WKSRC, 32'h80);                  // W1C slp_blk
    #4000;
    rd(2, R_WKSRC, v);
    chk(v[7] === 1'b0, "slp_blk not cleared by W1C");
    recover();
    case_end();

    case_begin("SYS-C-19", "sleep entry with a frame in progress");
    tx2_falls = 0;
    start_frame(fa, 16'h8300);
    #20000;
    set_ctrl(2, OPTS | SLEEP_REQ);
    wait_n0("entry");
    chk(tx2_falls >= 1, "N2 did not acknowledge the frame that was on the bus when it was asked to sleep");
    #100000;
    // INIT is not used for the sleep: the engine keeps listening, silently, for the wake-up frame filter (DEC-138)
    sts_bits("asleep", 1'b1, 1'b0, 1'b0);
    chk(n2.o_trcv_en === 1'b0, "o_trcv_en not low in sleep");
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got, "the frame that was on the bus at the sleep request was not stored");
    if (got) check_rx("sleep entry N2", fa, w0, w1, w2, d);
    case_end();

    case_begin("SYS-C-19", "a sleeping node drives nothing and stores nothing");
    tx2_falls = 0;
    start_frame(fb, 16'h8400);
    wait_n0("asleep");
    chk(tx2_falls == 0, $sformatf("a sleeping N2 drove the bus (%0d falls: the acknowledge)", tx2_falls));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(!got, "a sleeping N2 stored a frame");
    rd(2, R_WKSRC, v);
    chk(v[2:0] === 3'd0 && n2.o_wake_req === 1'b0, "a frame woke the node although wake_bus = 0 and pn_on = 0");
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    case_end();

    case_begin("SYS-C-19", "wake-up by the transceiver: flag, W1C, acknowledge");
    trcv_wake2 = 1'b1;
    #2000;
    trcv_wake2 = 1'b0;
    #6000;
    chk(n2.o_wake_req === 1'b1, "o_wake_req not high after the transceiver wake-up");
    rd(2, R_STS, v);
    chk(v[11] === 1'b1, "sts.wake_pend not set after the wake-up");
    rd(2, R_WKSRC, v);
    chk(v[1] === 1'b1 && v[0] === 1'b0, $sformatf("cfd_wksrc %h, expected src_trcv only", v));
    #50000;
    chk(n2.o_wake_req === 1'b1, "o_wake_req fell before the acknowledge");
    n_apb_write(2, R_WKSRC, 32'h2);                   // W1C src_trcv before the acknowledge
    #4000;
    rd(2, R_WKSRC, v);
    chk(v[1] === 1'b0, "src_trcv not cleared by W1C");
    chk(n2.o_wake_req === 1'b1, "o_wake_req fell with the W1C of the source flag (only the acknowledge may drop it)");
    n_apb_write(2, R_WAKE, TRCV_ON | WAKE_ACK | (32'(wup) << 4) | (32'(dly) << 12));
    #4000;
    chk(n2.o_wake_req === 1'b0, "o_wake_req still high after wake_ack");
    rd(2, R_STS, v);
    chk(v[11] === 1'b0, "wake_pend still set after wake_ack");
    rd(2, R_CTRL, v);
    chk(v[13] === 1'b0, "sleep_req not cleared by the acknowledge");
    case_end();

    case_begin("SYS-C-19", "restart after the wake-up");
    chk(n2.o_trcv_en === 1'b1, "o_trcv_en not high after the acknowledge with trcv_on");
    tx2_falls = 0;
    set_ctrl(2, OPTS);                                // INIT cleared: delay 10 x 64 x 25 ns = 16 us, then 11 bits = 22 us
    start_frame(fa, 16'h8500);                        // starts during the integration
    wait_n0("integration");
    chk(tx2_falls == 0, $sformatf("N2 drove the bus during its restart (%0d falls)", tx2_falls));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(!got, "N2 stored a frame that was on the bus during its restart");
    #100000;
    sts_bits("restarted", 1'b0, 1'b0, 1'b0);
    start_frame(fb, 16'h8600);
    wait_n0("after the restart");
    chk(tx2_falls >= 1, "N2 did not take part (no ACK) after the restart");
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got, "N2 stored nothing after the restart");
    if (got) check_rx("after the restart N2", fb, w0, w1, w2, d);
    recover();
    case_end();

    case_begin("SYS-C-19", "wake-up by bus activity and the glitch filter");
    cfg_wake(TRCV_ON | WAKE_BUS);
    // N0 and N1 are stopped (INIT) so that they do not answer the pulses with error flags
    set_ctrl(0, OPTS | 32'h1); set_ctrl(1, OPTS | 32'h1);
    #100000;
    set_ctrl(2, OPTS | SLEEP_REQ);
    #100000;
    sts_bits("asleep for the glitch test", 1'b1, 1'b0, 1'b0);
    rd(2, R_WKSRC, v);
    chk(v[2:0] === 3'd0 && n2.o_wake_req === 1'b0, "a wake-up source is set before any pulse");
    // wup_len 20: 20 x 8 x 25 ns = 4 us; a dominant pulse of 3 us is a glitch
    inj_dom = 1'b1; #3000; inj_dom = 1'b0;
    #20000;
    chk(n2.o_wake_req === 1'b0, "o_wake_req raised by a 3 us dominant pulse (wup_len 4 us)");
    rd(2, R_WKSRC, v);
    chk(v[0] === 1'b0, "src_bus set by a 3 us dominant pulse");
    inj_dom = 1'b1; #6000; inj_dom = 1'b0;
    #20000;
    chk(n2.o_wake_req === 1'b1, "o_wake_req not raised by a 6 us dominant pulse");
    rd(2, R_WKSRC, v);
    chk(v[0] === 1'b1 && v[1] === 1'b0, $sformatf("cfd_wksrc %h, expected src_bus only", v));
    recover();
    set_ctrl(0, OPTS); set_ctrl(1, OPTS);
    #100000;
    case_end();

    // PB-21 (BUG-604 of the review 2026-12-21, HDS 10.15.6): the silent frame engine of a sleeping node counts errors
    // as a listening node: a stuff error is REC + 1 (rule 1); the flag that it does not send is no bit error (BUG-118)
    case_begin("SYS-C-19", "error counting in sleep (PB-21)");
    begin
      int t0, r0, t1, r1;
      cfg_wake(TRCV_ON);                              // no wake-up by the bus
      set_ctrl(0, OPTS | 32'h1); set_ctrl(1, OPTS | 32'h1);
      #100000;
      n_ecnt(2, t0, r0);
      set_ctrl(2, OPTS | SLEEP_REQ);
      #100000;
      sts_bits("asleep for the error count", 1'b1, 1'b0, 1'b0);
      tx2_falls = 0;
      repeat (3) begin
        inj_dom = 1'b1; #14000; inj_dom = 1'b0;      // SOF and six dominant bits: a stuff error at the 7th bit
        #80000;                                       // flag time, delimiter and idle (40 bits)
      end
      n_ecnt(2, t1, r1);
      chk(r1 == r0 + 3 && t1 == t0, $sformatf("sleeping N2 after 3 stuff errors: TEC %0d -> %0d, REC %0d -> %0d (expected REC + 3, TEC unchanged; +49 per error is PB-21)",
                                              t0, t1, r0, r1));
      chk(tx2_falls == 0, $sformatf("a sleeping N2 drove the bus during the errors (%0d falls)", tx2_falls));
      chk(n2.o_wake_req === 1'b0, "an error frame woke the node although wake_bus = 0 and pn_on = 0");
      trcv_wake2 = 1'b1; #2000; trcv_wake2 = 1'b0;
      #6000;
      recover();
      n_ecnt(2, t1, r1);
      chk(r1 == r0 + 3, $sformatf("REC after the wake-up %0d, expected %0d (the counters are kept through the sleep)", r1, r0 + 3));
      set_ctrl(0, OPTS); set_ctrl(1, OPTS);
      #100000;
      cfg_wake(TRCV_ON | WAKE_BUS);                   // the configuration that the next case expects
    end
    case_end();

    case_begin("SYS-C-19", "clock stop handshake");
    // with wake_bus = 1 the CAN clock may not stop: only the BUS acknowledge comes
    stp_on();
    sts_bits("running", 1'b0, 1'b0, 1'b0);
    stop_req2 = 1'b1;
    #60000;
    chk(stop_ack2 === 1'b1, "o_clk_stop_ack not raised for the idle node");
    chk(n2.o_clkc_stop_ack === 1'b0, "o_clkc_stop_ack raised although wake_bus = 1");
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b1, "INIT not set by the clock stop request");
    set_ctrl(2, OPTS_STOP);                           // a write to INIT has no effect while the request is up
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b1, "INIT cleared by software while the clock stop request is up");
    stop_req2 = 1'b0;
    #20000;
    chk(stop_ack2 === 1'b0, "o_clk_stop_ack still high after the request fell");
    set_ctrl(2, OPTS_STOP);
    #60000;
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b0, "INIT cannot be cleared after the clock stop request fell");
    // wake_bus = 0 and pn_on = 0: both acknowledges
    cfg_wake(TRCV_ON);
    stp_on();
    #60000;
    stop_req2 = 1'b1;
    #60000;
    chk(stop_ack2 === 1'b1 && n2.o_clkc_stop_ack === 1'b1, "both clock stop acknowledges expected with wake_bus = 0 and pn_on = 0");
    stop_req2 = 1'b0;
    #20000;
    chk(stop_ack2 === 1'b0 && n2.o_clkc_stop_ack === 1'b0, "the acknowledges did not fall with the request");
    set_ctrl(2, OPTS);
    #60000;
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #80000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

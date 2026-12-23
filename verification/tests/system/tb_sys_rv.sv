`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test SYS-C-40 of section 15.5: the closure checks of the integration review RV-001 to RV-011 and R6/R10 (DEC-171).
//   A  RV-002  the external wake request rises and holds while the BUS clock is stopped
//   B  RV-011  the BUS clock stop acknowledge waits for the BUS domain to drain (a slow message RAM, a frame being stored)
//   C  RV-004  a Tx request and a sleep request close together: the node never sleeps with a request pending
//   E  RV-008  an out-of-range Rx or Tx element sets cfd_irq_raw.ram_flt without an external RAM request
//   F  REQ-FUNC-021  cfd_ctrl.tx_pause: two extra bit times after an own successful transmission
//   G  R6      Classical CAN CRC error seen by one receiver: its error flag starts at the first EOF bit
//   H  R10     the TDC is enabled only with the common prescaler m = 1 or 2
// N0 sends, N1 is a second receiver, N2 is the node under test. Needs the build options of can_node: bus_clk_en, ram_extra.
module tb_sys_rv;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_WAKE = 16'h2C, R_WKSRC = 16'hF8, R_INJ = 16'h38, R_EN = 16'h34, R_RXF0_CFG = 16'h58,
                          R_TXB_CFG = 16'h68, R_NBT = 16'h14, R_DBT = 16'h18;
  localparam logic [31:0] SLEEP_REQ = 32'h00002000, TX_PAUSE = 32'h00008000, TDC_ENA = 32'h00000800;
  localparam logic [31:0] OPTS_STOP = OPTS | 32'h00100000;
  localparam logic [31:0] TRCV_ON = 32'h4, WAKE_ACK = 32'h1;

  frame_t fa, fb;
  logic ok, got;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  int wup = 20, dly = 10;
  real t_flag, t_ack;
  int fr0, viol;

  task automatic cfg_wake(input logic [31:0] bits);
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_WAKE, bits | (32'(wup) << 4) | (32'(dly) << 12));
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #30000;
  endtask

  task automatic recover();
    n_apb_write(2, R_WAKE, TRCV_ON | WAKE_ACK | (32'(wup) << 4) | (32'(dly) << 12));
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

  task automatic start_frame(input int n, input int b, input frame_t fr, input logic [15:0] m);
    n_put_tx(n, b, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(n, 32'd1 << b);
  endtask

  // bus monitor of the stop acknowledge: it may be high only while the BUS domain of N2 is drained
  int ack_viol = 0;
  always @(posedge n2.clk_bus) if (stop_ack2 === 1'b1 && n2.dut.reg_clk_stop_ack_bus === 1'b1 &&
                                   (n2.mram_req === 1'b1 || n2.dut.w_rxh_idle_bus !== 1'b1 || n2.dut.w_idle_bus !== 1'b1))
    ack_viol++;

  // SOF list: a falling edge of the bus after at least 15 us without an edge (the gap between two frames is at least 22 us)
  real sofs [0:63];
  int  sof_n = 0;
  real t_prev_edge = 0.0;
  always @(bus_level) begin
    if (!bus_level && ($realtime - t_prev_edge > 15000.0) && $realtime > 5000.0 && sof_n < 64) begin
      sofs[sof_n] = $realtime;
      sof_n++;
    end
    t_prev_edge = $realtime;
  end

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    fa = pat(11'h555, 4'd8);
    fb = pat(11'h556, 4'd8);

    // ---- A: wake-up request without the BUS clock (RV-002, REQ-PWR-002)
    case_begin("SYS-C-40", "A: o_wake_req holds with the BUS clock stopped");
    cfg_wake(TRCV_ON);
    set_ctrl(2, OPTS | SLEEP_REQ);
    #100000;
    rd(2, R_STS, v);
    chk(v[6] === 1'b1, "A: the node did not reach sleep");
    n2.bus_clk_en = 1'b0;
    #3000;
    trcv_wake2 = 1'b1; #2000; trcv_wake2 = 1'b0;
    #6000;
    chk(n2.o_wake_req === 1'b1, "A: o_wake_req not high after the transceiver wake-up with the BUS clock stopped");
    #60000;
    chk(n2.o_wake_req === 1'b1, "A: o_wake_req fell while the BUS clock was stopped");
    n2.bus_clk_en = 1'b1;
    #4000;
    chk(n2.o_wake_req === 1'b1, "A: o_wake_req fell when the BUS clock restarted (only the acknowledge may drop it)");
    rd(2, R_WKSRC, v);
    chk(v[1] === 1'b1, $sformatf("A: cfd_wksrc %h, expected src_trcv", v));
    rd(2, R_STS, v);
    chk(v[11] === 1'b1, "A: sts.wake_pend not set after the BUS clock restart");
    recover();
    case_end();

    // ---- B: BUS clock stop acknowledge and the drain of the BUS domain (RV-011, REQ-PWR-008)
    case_begin("SYS-C-40", "B: o_clk_stop_ack waits for the BUS domain");
    // init_stp_en is protected (BUG-417, 2026-12-22): written in an INIT and CCE sequence, not with INIT = 0
    set_ctrl(2, OPTS_STOP | 32'h3);
    set_ctrl(2, OPTS_STOP | 32'h1);
    set_ctrl(2, OPTS_STOP);
    #30000;
    n2.ram_extra = 400;                               // 4 us per message RAM access: the store of a frame takes about 80 us
    start_frame(0, 0, fa, 16'h4000);
    n_wait_tx_done(0, 0, 1500000, ok);
    chk(ok, "B: N0 did not complete");
    stop_req2 = 1'b1;
    #20000;
    chk(stop_ack2 === 1'b0, "B: o_clk_stop_ack raised while the received frame is still being stored");
    #20000;
    chk(stop_ack2 === 1'b0, "B: o_clk_stop_ack raised 40 us after the frame, the store is not finished");
    #400000;
    n2.ram_extra = 0;
    chk(stop_ack2 === 1'b1, "B: o_clk_stop_ack not raised after the drain");
    chk(ack_viol == 0, $sformatf("B: %0d BUS clocks with the acknowledge high and the BUS domain busy", ack_viol));
    stop_req2 = 1'b0;
    #20000;
    chk(stop_ack2 === 1'b0, "B: o_clk_stop_ack still high after the request fell");
    set_ctrl(2, OPTS_STOP);
    #60000;
    expect_rx(2, "B: the stored frame", fa);
    set_ctrl(2, OPTS);
    #60000;
    case_end();

    // ---- C: a Tx request and a sleep request close together (RV-004, REQ-PWR-004)
    case_begin("SYS-C-40", "C: no sleep with a pending Tx request");
    cfg_wake(TRCV_ON);
    viol = 0;
    for (int k = 0; k < 12; k++) begin
      n_put_tx(2, 0, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h5000 + k);
      n_tx_request(2, 32'd1);
      repeat (k) @(posedge n2.clk_bus);
      set_ctrl(2, OPTS | SLEEP_REQ);
      n_wait_tx_done(2, 0, 1500000, ok);
      if (!ok) begin
        viol++;
        $display("  C offset %0d BUS clocks: the request of N2 was not sent", k);
      end
      #60000;
      rd(2, R_STS, v);
      if (v[6] === 1'b1) begin
        $display("  C offset %0d BUS clocks: N2 sleeps after its request (sleep taken after the frame)", k);
      end
      recover();
    end
    chk(viol == 0, $sformatf("C: %0d of 12 requests were stranded by the sleep request", viol));
    case_end();

    case_begin("SYS-C-40", "C2: Tx request during the sleep entry");
    cfg_wake(TRCV_ON);
    start_frame(0, 0, fa, 16'h5100);                  // a frame of N0 is on the bus: N2 is a receiver
    #20000;
    set_ctrl(2, OPTS | SLEEP_REQ);                    // the sleep entry starts (no request yet), it waits for the end of the frame
    #10000;
    n_put_tx(2, 0, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h5200);
    n_tx_request(2, 32'd1);                           // the request becomes visible in the CAN domain during the entry
    n_wait_tx_done(0, 0, 1500000, ok);
    n_wait_tx_done(2, 0, 1500000, got);
    chk(got, "C2: the request made during the sleep entry was stranded (the node went to sleep with it pending)");
    #100000;
    rd(2, R_STS, v);
    chk(v[6] === 1'b0, "C2: N2 sleeps although a Tx request was made during the entry");
    rd(2, R_WKSRC, v);
    chk(v[7] === 1'b1, "C2: slp_blk not set by the late refusal");
    rd(2, R_CTRL, v);
    chk(v[13] === 1'b0, "C2: sleep_req still set after the late refusal");
    recover();
    case_end();

    // ---- E: handler rejection of an out-of-range element sets the memory fault interrupt (RV-008, DEC-063)
    case_begin("SYS-C-40", "E: ram_flt from the Rx and Tx handlers");
    n_apb_write(2, R_IRQ, 32'hFFFFFFFF);
    rd(2, R_IRQ, v);
    chk(v[21] === 1'b0, "E: ram_flt set before the test");
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_RXF0_CFG, (32'd8 << 23) | (32'd16 << 16) | 32'h3FF0);   // 16 elements of 19 words from 0x3FF0: beyond 0x4000
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    start_frame(0, 0, fa, 16'h6000);
    n_wait_tx_done(0, 0, 1500000, ok);
    #40000;
    rd(2, R_IRQ, v);
    chk(v[21] === 1'b1, "E: the Rx handler rejection did not set cfd_irq_raw.ram_flt (enable is 0)");
    n_apb_write(2, R_IRQ, 32'h00200000);
    rd(2, R_IRQ, v);
    chk(v[21] === 1'b0, "E: ram_flt not cleared by W1C");
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_RXF0_CFG, (32'd8 << 23) | (32'd16 << 16) | 32'h040);   // back to the normal map
    n_apb_write(2, R_TXB_CFG, (32'd0 << 28) | (32'd0 << 22) | (32'd8 << 16) | 32'h3FFE);  // 8 dedicated buffers from 0x3FFE
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    n_tx_request(2, 32'd1);
    #40000;
    rd(2, R_IRQ, v);
    chk(v[21] === 1'b1, "E: the Tx handler rejection did not set cfd_irq_raw.ram_flt");
    n_apb_write(2, R_IRQ, 32'h00200000);
    n_apb_write(2, R_TXB_CANCEL, 32'd1);
    #20000;
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_TXB_CFG, (32'd0 << 28) | (32'd0 << 22) | (32'd8 << 16) | 32'h200);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #60000;
    n_apb_write(2, R_TXB_DONE, 32'hFFFFFFFF);
    n_apb_write(2, 16'hAC, 32'hFFFFFFFF);
    n_apb_write(2, R_IRQ, 32'hFFFFFFFF);
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
    case_end();

    // ---- F: transmit pause (REQ-FUNC-021): two extra bit times after an own successful frame
    case_begin("SYS-C-40", "F: tx_pause");
    begin
      real p0, p1;
      // two frames of N0 back to back, the second starts after the intermission
      fr0 = sof_n;
      n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h7000);
      n_put_tx(0, 1, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h7001);
      n_tx_request(0, 32'd3);
      #600000;
      chk(sof_n - fr0 == 2, $sformatf("F: %0d frames on the bus without pause, expected 2", sof_n - fr0));
      p0 = sofs[fr0 + 1] - sofs[fr0];
      n_apb_write(0, R_TXB_DONE, 32'h3);
      do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
      do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
      do n_rx0_pop(0, got, w0, w1, w2, d); while (got);
      // pause on in N0 (cfd_ctrl.tx_pause, written in INIT with CCE)
      set_ctrl(0, OPTS | TX_PAUSE | 32'h3);
      set_ctrl(0, OPTS | TX_PAUSE | 32'h1);
      set_ctrl(0, OPTS | TX_PAUSE);
      #60000;
      fr0 = sof_n;
      n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h7002);
      n_put_tx(0, 1, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h7003);
      n_tx_request(0, 32'd3);
      #600000;
      chk(sof_n - fr0 == 2, $sformatf("F: %0d frames on the bus with pause, expected 2", sof_n - fr0));
      p1 = sofs[fr0 + 1] - sofs[fr0];
      $display("  F: SOF to SOF without pause %0.0f ns, with pause %0.0f ns, difference %0.0f ns (two bit times = 4000 ns)", p0, p1, p1 - p0);
      chk((p1 - p0) > 3700.0 && (p1 - p0) < 4300.0, $sformatf("F: the pause added %0.0f ns, expected 4000 ns", p1 - p0));
      n_apb_write(0, R_TXB_DONE, 32'h3);
      do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
      do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
      do n_rx0_pop(0, got, w0, w1, w2, d); while (got);
      set_ctrl(0, OPTS | TX_PAUSE | 32'h3);
      set_ctrl(0, OPTS | 32'h3);
      set_ctrl(0, OPTS | 32'h1);
      set_ctrl(0, OPTS);
      #60000;
    end
    case_end();

    // ---- G: Classical CAN CRC error at one receiver: the error flag starts at the first EOF bit (R6, REQ-ERR-001)
    case_begin("SYS-C-40", "G: CRC error flag of a Classical CAN receiver");
    begin
      int n_fall;
      real tsof, pulse_at;
      real fall_t [0:63];
      n_fall = 0;
      fork
        begin : mon
          forever begin
            @(negedge bus_level);
            if (n_fall < 64) begin fall_t[n_fall] = $realtime; n_fall++; end
          end
        end
      join_none
      t_flag = 0.0;
      fork
        begin : flagmon
          @(negedge tx2);
          t_flag = $realtime;
        end
      join_none
      fa = pat(11'h555, 4'd8);
      n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h8000);
      n_tx_request(0, 32'd1);
      @(negedge bus_level);              // SOF
      tsof = $realtime;
      // bit k (0 = SOF) spans [2000 k, 2000 (k + 1)] from the SOF and is sampled at 87.5 %; data bit 3 of the first byte (0x55: a
      // recessive bit between two dominant ones, 3 dominant bits in a row after the change, no stuff error) is bit 19 + 3 = 22
      pulse_at = 2000.0 * 22.0 + 1300.0;
      #(pulse_at);
      rxd2 = 1'b1; #650; rxd2 = 1'b0;
      n_wait_tx_done(0, 0, 1500000, ok);
      #100000;
      // the last falling edge of the bus before the flag of N2 is the start of the ACK slot (N1 acknowledges)
      t_ack = 0.0;
      for (int i = 0; i < n_fall; i++) if (fall_t[i] < t_flag - 100.0) t_ack = fall_t[i];
      $display("  G: flag of N2 at %0.0f ns, ACK slot start %0.0f ns, distance %0.0f ns (4000 ns = first EOF bit)", t_flag, t_ack, t_flag - t_ack);
      chk(t_flag > 0.0 && t_ack > 0.0, "G: no error flag or no ACK slot found");
      chk((t_flag - t_ack) > 3700.0 && (t_flag - t_ack) < 4300.0,
          $sformatf("G: the error flag starts %0.0f ns after the ACK slot, expected 4000 ns (first EOF bit)", t_flag - t_ack));
      disable mon;
      disable flagmon;
      #200000;
      do n_rx0_pop(0, got, w0, w1, w2, d); while (got);
      do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
      do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
      n_apb_write(0, R_TXB_DONE, 32'h1);
    end
    case_end();

    // ---- H: TDC enable only with m = 1 or 2 (R10, REQ-BTL-005)
    case_begin("SYS-C-40", "H: tdc_ena qualified by the prescaler");
    for (int m = 1; m <= 4; m++) begin
      set_ctrl(2, OPTS | TDC_ENA | 32'h3);
      n_apb_write(2, R_NBT, (32'd9 << 25) | (32'd29 << 18) | (32'd38 << 9) | 32'(m - 1));
      n_apb_write(2, R_DBT, (32'd1 << 20) | (32'd2 << 13) | (32'd2 << 5) | 32'(m - 1));
      set_ctrl(2, OPTS | TDC_ENA | 32'h1);
      #2000;
      set_ctrl(2, OPTS | TDC_ENA);
      #4000;
      chk(n2.dut.w_tdc_ena_eff === ((m <= 2) ? 1'b1 : 1'b0), $sformatf("H: m = %0d: tdc_ena_eff = %b", m, n2.dut.w_tdc_ena_eff));
    end
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_NBT, (32'd9 << 25) | (32'd29 << 18) | (32'd38 << 9) | 32'd0);
    n_apb_write(2, R_DBT, (32'd1 << 20) | (32'd2 << 13) | (32'd2 << 5) | 32'd0);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #60000;
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #150000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

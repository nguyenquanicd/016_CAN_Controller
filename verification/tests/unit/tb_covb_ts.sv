`timescale 1ns/1ps
// Testcase  : tb_covb_ts (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_ts timestamp source against REQ-TS-001/002, HDS 9 (Rx element word 2), the parameter table of
//             section 8 (PARA_CANFD_TS_EN 0: the timestamp words read as zero; TS_W 16: upper half zero) and DEC-133
//             (ts_sel 1 counter, 2 external vector only with PARA_CANFD_TS_EXT_EN, 0 and 3 zero; the counter runs only
//             for ts_sel 1; the stamp of a SOF sample is the live source value of that clock).
//   TS_EN = 1: counter rate with ts_pres 0 and 3 (one tick every ts_pres + 1 clocks), the counter holds with ts_sel 0,
//   SOF capture equals the counter in the SOF clock and holds afterwards, ts_sel 2 without the external option and
//   ts_sel 3 give zero.
//   TS_EN = 0: whatever the controls, counter output, Rx and Tx stamps stay zero and no wrap event occurs.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_ts / covb_ts_off
module tb_covb_ts;
  parameter integer TS_EN = 1;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic        ts_en = 0, rx_sof = 0, tx_sof = 0;
  logic [3:0]  pres = 0;
  logic [1:0]  sel = 0;
  logic [31:0] ext = 32'hCAFE_0001;
  logic [31:0] cnt, rx_ts, tx_ts;
  logic        wrap;
  int          n_wrap = 0;
  int errors = 0, checks = 0;

  m_canfd_ts #(.PARA_CANFD_TS_EN(TS_EN), .PARA_CANFD_TS_EXT_EN(0)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_ts_en(ts_en), .i_ts_pres(pres), .i_ts_sel(sel), .i_ts_ext(ext),
    .i_rx_sof_sample(rx_sof), .i_tx_sof_sample(tx_sof), .o_ts_count(cnt), .o_rx_timestamp(rx_ts),
    .o_tx_timestamp(tx_ts), .o_ts_wrap_event(wrap),
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_soft_rst(1'b0), .i_tout_on(1'b0), .i_tout_sel(2'd0),
    .i_tout_period(16'd0), .i_rx0_new(1'b0), .i_rx1_new(1'b0), .i_txe_new(1'b0));
  always @(posedge clk) if (wrap) n_wrap++;

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("FAIL TS_EN=%0d %s t=%0t", TS_EN, label, $time); end
    else $display("ok   TS_EN=%0d %s", TS_EN, label);
  endtask
  task automatic ticks(input int n); repeat (n) @(negedge clk); endtask

  // counter advance over n clocks
  task automatic rate(input int n, output int d);
    logic [31:0] c0;
    @(negedge clk); c0 = cnt; ticks(n); d = cnt - c0;
  endtask

  // one-clock SOF pulse: the stamp in that clock and the held stamp afterwards
  task automatic sof(input bit rx, output logic [31:0] live, output logic [31:0] src, output logic [31:0] held);
    @(negedge clk);
    if (rx) rx_sof = 1; else tx_sof = 1;
    #1 live = rx ? rx_ts : tx_ts; src = cnt;
    @(negedge clk); rx_sof = 0; tx_sof = 0;
    ticks(7);
    held = rx ? rx_ts : tx_ts;
  endtask

  initial begin
    int d;
    logic [31:0] live, src, held;
    ticks(3); rst_n = 1; ticks(2);
    ts_en = 1; sel = 2'd1; pres = 4'd0;
    ticks(5);
    if (TS_EN == 1) begin
      rate(100, d); chk(d == 100, $sformatf("ts_sel 1, ts_pres 0: %0d ticks in 100 clocks (100)", d));
      pres = 4'd3; ticks(4);
      rate(100, d); chk(d == 25, $sformatf("ts_sel 1, ts_pres 3: %0d ticks in 100 clocks (25)", d));
      pres = 4'd0;
      sof(1, live, src, held);
      chk(live == src && held == src, $sformatf("Rx SOF stamp %0d, counter %0d, held %0d", live, src, held));
      sof(0, live, src, held);
      chk(live == src && held == src && cnt > held, $sformatf("Tx SOF stamp %0d, counter %0d, held %0d", live, src, held));
      sel = 2'd0; ticks(2);
      rate(50, d); chk(d == 0 && cnt == 0, $sformatf("ts_sel 0: counter output %0d, advance %0d (0, 0)", cnt, d));
      sof(1, live, src, held); chk(live == 0 && held == 0, "ts_sel 0: Rx stamp 0");
      sel = 2'd2; ticks(2);
      chk(cnt == 0, "ts_sel 2 without PARA_CANFD_TS_EXT_EN: source 0");
      sof(0, live, src, held); chk(live == 0 && held == 0, "ts_sel 2 without the option: Tx stamp 0");
      sel = 2'd3; ticks(2);
      chk(cnt == 0, "ts_sel 3 (reserved): source 0");
      sel = 2'd1; ticks(2);
      chk(cnt != 0, "ts_sel 1 again: the counter value shows");
    end else begin
      for (int s = 0; s < 4; s++) begin
        sel = s[1:0];
        for (int p = 0; p < 2; p++) begin
          pres = p ? 4'd3 : 4'd0;
          rate(40, d);
          chk(d == 0 && cnt == 0, $sformatf("TS_EN 0, ts_sel %0d, ts_pres %0d: counter %0d, advance %0d", s, pres, cnt, d));
          sof(1, live, src, held); chk(live == 0 && held == 0, $sformatf("TS_EN 0, ts_sel %0d: Rx stamp 0", s));
          sof(0, live, src, held); chk(live == 0 && held == 0, $sformatf("TS_EN 0, ts_sel %0d: Tx stamp 0", s));
        end
      end
      chk(n_wrap == 0, "TS_EN 0: no wrap event");
    end
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

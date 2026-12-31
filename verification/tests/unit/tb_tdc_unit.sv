`timescale 1ns/1ps
// Probe of the TDC unit (ISO 11898-1 7.3.2 and 7.3.4: tq.min = one node clock period).
// A transmitter sends the dominant res bit and then data bits; the loop returns each bit DELAY clocks later.
// Expected: tdcv equals DELAY in clock periods, the SSP lies DELAY + TDCO clock periods after each bit start,
// so a flipped echo bit inside that window is reported and an undisturbed stream is not.
// Compile with -DOLD for the pre-fix port list (tq-rate tick, M clocks per tq).
module tb_tdc_unit;
  parameter int M = 2;           // prescaler of the data phase (clocks per tq)
  parameter int DELAY = 10;      // loop delay in clock periods
  parameter int TDCO = 5;        // SSP offset in clock periods
  localparam int BIT = 16;       // data bit length in clocks

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic tx_point = 0, tx_bit = 1, frame_active = 0, meas_start = 0, sample = 0;
  logic wire_tx = 1;
  logic rx_sync;
  logic active, bit_err, timeout;
  logic [6:0] tdcv;
  logic [6:0] tdcf = 0;
  logic err_rx, err_lvl = 0;
  logic min_tq_tick = 0;
  int ph = 0;
  always @(posedge clk) begin ph <= (ph == M - 1) ? 0 : ph + 1; min_tq_tick <= (ph == M - 2) || (M == 1); end

  // Loop: rx_sync is the transmit wire delayed by DELAY clocks, optionally with one echo bit flipped.
  logic [255:0] dly = '1;
  logic flip = 0;
  always @(posedge clk) dly <= {dly[254:0], wire_tx};
  assign rx_sync = (flip ? ~dly[DELAY-1] : dly[DELAY-1]);

  m_canfd_tdc dut (.i_clk_can(clk), .i_rst_n_can(rst_n),
`ifdef OLD
    .i_min_tq_tick(min_tq_tick),
`endif
    .i_sample(sample), .i_rx_sync(rx_sync), .i_tx_point(tx_point), .i_tx_bit(tx_bit),
    .i_tdc_frame_active(frame_active), .i_tdc_measure_start(meas_start),
    .i_cfd_tdc_tdco(8'(TDCO)), .i_cfd_tdc_tdcf(tdcf),
    .o_tdc_active(active), .o_tdc_bit_err(bit_err), .o_tdc_err_rx(err_rx), .o_tdc_timeout(timeout), .o_tdcv(tdcv));

  int errors = 0, n_err = 0;
  always @(posedge clk) if (bit_err) begin n_err <= n_err + 1; if (n_err == 0) err_lvl <= err_rx; end

  task automatic check(input string n, input logic ok);
    if (!ok) begin errors++; $display("FAIL %s", n); end else $display("PASS %s", n);
  endtask

  // one data bit: tx point at the start, sample pulse near the end of the bit
  task automatic send(input logic b, input logic flip_echo_now);
    tx_bit = b; tx_point = 1; wire_tx = b; @(posedge clk); tx_point = 0;
    repeat (BIT - 2) @(posedge clk);
    sample = 1; @(posedge clk); sample = 0;
  endtask

  initial begin
    repeat (3) @(posedge clk); rst_n = 1; repeat (4) @(posedge clk);
    // dominant res bit starts: measurement begins when the wire goes dominant
    wire_tx = 0; meas_start = 1; @(posedge clk); meas_start = 0;
    repeat (60) @(posedge clk);
    check($sformatf("tdcv = %0d clock periods (M=%0d, DELAY=%0d)", tdcv, M, DELAY), tdcv == DELAY || tdcv == DELAY + 1);
    wire_tx = 1; repeat (20) @(posedge clk);
    frame_active = 1;
    n_err = 0;
    for (int i = 0; i < 12; i++) send(i[0] ^ i[1], 0);
    repeat (40) @(posedge clk);
    check($sformatf("undisturbed stream: %0d bit errors", n_err), n_err == 0);
    // flip the echo for the bit window that contains the SSP of one bit, for a recessive and a dominant bit; the level
    // read there is reported (BUG-650)
    for (int q = 0; q < 2; q++) begin
      logic b; b = (q == 0);
      n_err = 0;
      for (int i = 0; i < 4; i++) send(i[0] ^ ~b, 0);
      tx_bit = b; tx_point = 1; wire_tx = b; @(posedge clk); tx_point = 0;
      repeat (DELAY + TDCO - 2) @(posedge clk);
      flip = 1; repeat (3) @(posedge clk); flip = 0;        // three clocks around the SSP
      sample = 1; @(posedge clk); sample = 0;
      repeat (BIT) @(posedge clk);
      for (int i = 0; i < 6; i++) send(i[0], 0);
      repeat (60) @(posedge clk);
      check($sformatf("echo of a %0d bit flipped at the SSP: %0d bit errors, level read %0d", b, n_err, err_lvl), n_err >= 1 && err_lvl == ~b);
    end
    // filter window of DEC-083 (kept 2026-12-30): a level held through the threshold completes the measurement there,
    // a pulse that ends before it does not
    frame_active = 0; wire_tx = 1; repeat (300) @(posedge clk);
    tdcf = 7'(DELAY + TDCO + 30);
    wire_tx = 0; meas_start = 1; @(posedge clk); meas_start = 0;
    repeat (140) @(posedge clk);
    check($sformatf("tdcf %0d, level held: tdcv = %0d (%0d)", tdcf, tdcv, DELAY + 30), tdcv >= DELAY + 29 && tdcv <= DELAY + 31);
    wire_tx = 1; repeat (300) @(posedge clk);
    wire_tx = 0; meas_start = 1; @(posedge clk); meas_start = 0;
    repeat (10) @(posedge clk); wire_tx = 1; repeat (40) @(posedge clk); wire_tx = 0;
    repeat (100) @(posedge clk);
    check($sformatf("tdcf %0d, early pulse: tdcv = %0d (%0d)", tdcf, tdcv, DELAY + 51), tdcv >= DELAY + 50 && tdcv <= DELAY + 52);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

`timescale 1ns/1ps
// DEC-113, DEC-138: m_canfd_wake gives one bus event after wup_len x 8 dominant clocks when enabled (none for a shorter pulse or
// when disabled) and the synchronized level of the transceiver pin (BUG-403, 2026-12-22: a level, no longer a rising-edge
// event, so that a request already high at the sleep entry wakes the node); m_canfd_faddr keeps the address of the
// latest fault with the message RAM first; m_canfd_eml gives one pulse when it enters bus-off.
module tb_wake_faddr;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;

  logic en = 0, rx = 1, trcv = 0;
  logic [7:0] len = 8'd6;
  logic bus_ev, trcv_ev;
  m_canfd_wake w_dut (.i_clk_can(clk), .i_rst_n_can(rst_n), .i_wake_bus_en(en), .i_wup_len(len), .i_rx_sync(rx),
                      .i_trcv_wake(trcv), .o_wake_bus_event(bus_ev), .o_wake_trcv_event(trcv_ev));
  int bus_cnt = 0, trcv_cnt = 0;
  always @(posedge clk) begin
    if (bus_ev) bus_cnt <= bus_cnt + 1;
    if (trcv_ev) trcv_cnt <= trcv_cnt + 1;
  end

  logic m_ev = 0, r_ev = 0, t_ev = 0;
  logic [31:0] m_a = 32'h1111, r_a = 32'h2222, t_a = 32'h3333;
  logic [15:0] faddr;
  m_canfd_faddr f_dut (.i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_mram_fault_event(m_ev), .i_mram_fault_addr(m_a),
    .i_rxh_fault_event(r_ev), .i_rxh_fault_addr(r_a), .i_txh_fault_event(t_ev), .i_txh_fault_addr(t_a),
    .o_fault_addr(faddr));

  logic tx_err = 0;
  logic bo_pulse;
  m_canfd_eml e_dut (.i_clk_can(clk), .i_rst_n_can(rst_n), .i_cfd_ctrl_rest(1'b0), .i_evt_tx_err_count(tx_err), .i_bo_cnt(8'd129),
                     .i_init(1'b0), .o_evt_bus_off(bo_pulse));
  int bo_cnt = 0;
  always @(posedge clk) if (bo_pulse) bo_cnt <= bo_cnt + 1;

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (4) @(posedge clk);
    // dominant for 40 clocks with the enable: shorter than wup_len x 8 = 48 clocks, no event
    @(negedge clk); en = 1; rx = 0;
    repeat (40) @(negedge clk);
    rx = 1;
    repeat (10) @(posedge clk);
    if (bus_cnt !== 0) begin errors++; $display("FAIL short dominant woke (%0d)", bus_cnt); end
    // dominant for 60 clocks: one event
    @(negedge clk); rx = 0;
    repeat (60) @(negedge clk);
    rx = 1;
    repeat (6) @(posedge clk);
    if (bus_cnt !== 1) begin errors++; $display("FAIL long dominant events = %0d", bus_cnt); end
    // disabled: no event
    en = 0;
    @(negedge clk); rx = 0;
    repeat (60) @(negedge clk);
    rx = 1;
    repeat (6) @(posedge clk);
    if (bus_cnt !== 1) begin errors++; $display("FAIL disabled wake events = %0d", bus_cnt); end
    // transceiver pin
    @(negedge clk); trcv = 1;
    repeat (8) @(posedge clk);
    // BUG-403: the output follows the synchronized pin as a level (old check: exactly one event per rising edge)
    if (trcv_ev !== 1'b1 || trcv_cnt < 1) begin errors++; $display("FAIL transceiver level %b after 8 clocks high", trcv_ev); end
    @(negedge clk); trcv = 0;
    repeat (5) @(posedge clk);
    #1 if (trcv_ev !== 1'b0) begin errors++; $display("FAIL transceiver level %b 5 clocks after the pin fell", trcv_ev); end

    // fault address: Tx handler, then Rx handler, then all three together (message RAM wins)
    @(negedge clk); t_ev = 1; @(negedge clk); t_ev = 0;
    @(posedge clk);
    if (faddr !== 16'h3333) begin errors++; $display("FAIL tx address %h", faddr); end
    @(negedge clk); r_ev = 1; @(negedge clk); r_ev = 0;
    @(posedge clk);
    if (faddr !== 16'h2222) begin errors++; $display("FAIL rx address %h", faddr); end
    @(negedge clk); m_ev = 1; r_ev = 1; t_ev = 1; @(negedge clk); m_ev = 0; r_ev = 0; t_ev = 0;
    @(posedge clk);
    if (faddr !== 16'h1111) begin errors++; $display("FAIL priority address %h", faddr); end

    // bus-off pulse: 40 transmit errors reach TEC 256, one pulse at the entry
    for (int i = 0; i < 40; i++) begin @(negedge clk); tx_err = 1; @(negedge clk); tx_err = 0; end
    repeat (6) @(posedge clk);
    if (bo_cnt !== 1) begin errors++; $display("FAIL bus-off pulses = %0d", bo_cnt); end
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

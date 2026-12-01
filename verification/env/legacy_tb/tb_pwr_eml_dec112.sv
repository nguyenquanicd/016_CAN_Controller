`timescale 1ns/1ps
// DEC-112: (1) m_canfd_pwr asks for INIT once when a clock stop request meets an idle controller, not while a Tx
// is pending, and gives the wake acknowledge back as one done pulse; (2) m_canfd_eml starts the bus-off restart on
// the falling edge of INIT, not when bus-off is reached, and keeps cfg_fix until INIT rises again.
module tb_pwr_eml_dec112;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;

  logic init = 0, idle = 1, frame = 0, txp = 0, stop_req = 0, wake_ack = 0;
  logic init_set, ack_done, clk_ack, clkc_ack;
  m_canfd_pwr p_dut (.i_clk_can(clk), .i_rst_n_can(rst_n), .i_init(init), .i_bus_idle(idle),
    .i_frame_active(frame), .i_tx_pending(txp), .i_clk_stop_req(stop_req), .i_wake_ack(wake_ack),
    .i_tx_req_pending(1'b0), .o_init_set_clk(init_set), .o_wake_ack_done(ack_done), .o_clk_stop_ack(clk_ack), .o_clkc_stop_ack(clkc_ack));

  int set_cnt = 0, done_cnt = 0;
  always @(posedge clk) begin
    if (init_set) set_cnt <= set_cnt + 1;
    if (ack_done) done_cnt <= done_cnt + 1;
  end

  logic tx_err = 0, e_init = 1;
  logic [7:0] bo_cnt = 8'd100;
  logic bus_off, cfg_fix;
  m_canfd_eml e_dut (.i_clk_can(clk), .i_rst_n_can(rst_n), .i_cfd_ctrl_rest(1'b0), .i_evt_tx_err_count(tx_err), .i_bo_cnt(bo_cnt),
    .i_init(e_init), .o_bus_off(bus_off), .o_cfg_fix_event(cfg_fix));

  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (3) @(posedge clk);
    // clock stop with a Tx pending: no INIT request
    txp = 1; stop_req = 1;
    repeat (5) @(posedge clk);
    if (set_cnt !== 0) begin errors++; $display("FAIL INIT requested with a Tx pending"); end
    txp = 0;
    repeat (5) @(posedge clk);
    if (set_cnt !== 1) begin errors++; $display("FAIL INIT requests = %0d", set_cnt); end
    // wake acknowledge gives one done pulse
    wake_ack = 1; @(posedge clk); wake_ack = 0;
    repeat (4) @(posedge clk);
    if (done_cnt !== 1) begin errors++; $display("FAIL done pulses = %0d", done_cnt); end

    // bus-off: 32 transmit errors of +8 reach TEC 256 while INIT = 0
    e_init = 0;
    repeat (3) @(posedge clk);
    for (int i = 0; i < 40; i++) begin tx_err = 1; @(posedge clk); tx_err = 0; @(posedge clk); end
    if (bus_off !== 1'b1) begin errors++; $display("FAIL no bus-off"); end
    repeat (4) @(posedge clk);
    if (cfg_fix !== 1'b0) begin errors++; $display("FAIL cfg_fix before the restart"); end
    // hardware sets INIT, software clears it: restart with bo_cnt < 128 flags cfg_fix
    e_init = 1; repeat (3) @(posedge clk);
    if (cfg_fix !== 1'b0) begin errors++; $display("FAIL cfg_fix while INIT = 1"); end
    e_init = 0; repeat (4) @(posedge clk);
    if (cfg_fix !== 1'b1) begin errors++; $display("FAIL cfg_fix after the restart"); end
    e_init = 1; repeat (3) @(posedge clk);
    if (cfg_fix !== 1'b0) begin errors++; $display("FAIL cfg_fix kept after INIT"); end
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

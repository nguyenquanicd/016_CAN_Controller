`timescale 1ns/1ps
// m_canfd_cdc (DEC-112): command bits cross as levels, the done word crosses CAN to BUS as one pulse per bit,
// the clock stop request and acknowledge cross as levels, and the INIT request of the clock stop crosses as a pulse.
module tb_cdc_cmd_stop;
  logic clk_b = 0, clk_c = 0, rst_n = 0;
  always #5 clk_b = ~clk_b;
  always #7 clk_c = ~clk_c;
  int errors = 0;
  logic [7:0] cmd_bus = '0, cmd_can;
  logic [6:0] done_can = '0, done_bus;
  logic [63:0] rxb_set_bus = '0, rxb_set_can;
  logic [13:0] fault_can = '0, fault_bus;
  logic ovf_bus;
  logic stop_req = 0, stop_req_can, stop_ack_can = 0, stop_ack_bus, set_stop_can = 0, set_stop_bus;
  m_canfd_cdc #(.PARA_CANFD_CMD_W(8)) dut (
    .i_clk_can(clk_c), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_clk_bus(clk_b), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1),
    .i_cmd_bus(cmd_bus), .o_cmd_can(cmd_can), .i_cmd_done_can(done_can), .o_cmd_done_bus(done_bus),
    .i_clk_stop_req_bus(stop_req), .o_clk_stop_req_can(stop_req_can),
    .i_clk_stop_ack_can(stop_ack_can), .o_clk_stop_ack_bus(stop_ack_bus),
    .i_init_set_stop_can(set_stop_can), .o_init_set_stop_bus(set_stop_bus),
    .i_rxb_set_bus(rxb_set_bus), .o_rxb_set_can(rxb_set_can), .i_fault_event_can(fault_can),
    .o_fault_event_can_bus(fault_bus), .o_rx_overflow_bus(ovf_bus));

  int done_cnt [6];
  int set_cnt = 0, rxb_cnt = 0, fault_cnt = 0;
  always @(posedge clk_c) if (rxb_set_can[5]) rxb_cnt <= rxb_cnt + 1;
  always @(posedge clk_b) if (fault_bus[3]) fault_cnt <= fault_cnt + 1;
  always @(posedge clk_b) begin
    for (int i = 0; i < 6; i++) if (done_bus[i]) done_cnt[i] <= done_cnt[i] + 1;
    if (set_stop_bus) set_cnt <= set_cnt + 1;
  end

  initial begin
    for (int i = 0; i < 6; i++) done_cnt[i] = 0;
    repeat (4) @(posedge clk_b);
    rst_n = 1;
    repeat (6) @(posedge clk_b);
    // levels: a held bit stays at the CAN side for as long as it is held, then falls
    cmd_bus = 8'b0010_0101;
    repeat (12) @(posedge clk_c);
    if (cmd_can !== 8'b0010_0101) begin errors++; $display("FAIL command levels %b", cmd_can); end
    repeat (40) @(posedge clk_c);
    if (cmd_can !== 8'b0010_0101) begin errors++; $display("FAIL held level lost %b", cmd_can); end
    cmd_bus = '0;
    repeat (12) @(posedge clk_c);
    if (cmd_can !== 8'b0) begin errors++; $display("FAIL level not dropped %b", cmd_can); end
    // done word: one pulse per bit
    @(negedge clk_c); done_can = 7'b0000010; @(negedge clk_c); done_can = '0;
    repeat (4) @(posedge clk_c);
    @(negedge clk_c); done_can = 7'b0100001; @(negedge clk_c); done_can = '0;
    repeat (30) @(posedge clk_b);
    if (done_cnt[0] !== 1 || done_cnt[1] !== 1 || done_cnt[5] !== 1 || done_cnt[2] !== 0 ||
        done_cnt[3] !== 0 || done_cnt[4] !== 0) begin
      errors++;
      $display("FAIL done counts %0d %0d %0d %0d %0d %0d", done_cnt[0], done_cnt[1], done_cnt[2],
               done_cnt[3], done_cnt[4], done_cnt[5]);
    end
    // clock stop request and acknowledge are levels
    stop_req = 1;
    repeat (12) @(posedge clk_c);
    if (stop_req_can !== 1'b1) begin errors++; $display("FAIL stop request not at CAN"); end
    stop_ack_can = 1;
    repeat (12) @(posedge clk_b);
    if (stop_ack_bus !== 1'b1) begin errors++; $display("FAIL stop acknowledge not at BUS"); end
    stop_req = 0; stop_ack_can = 0;
    repeat (12) @(posedge clk_b);
    if (stop_req_can !== 1'b0 || stop_ack_bus !== 1'b0) begin errors++; $display("FAIL stop levels not dropped"); end
    // INIT request of the clock stop: one pulse
    @(negedge clk_c); set_stop_can = 1; @(negedge clk_c); set_stop_can = 0;
    repeat (30) @(posedge clk_b);
    if (set_cnt !== 1) begin errors++; $display("FAIL INIT request pulses = %0d", set_cnt); end
    // Rx buffer new-data pulse (BUS to CAN) and a safety fault pulse (CAN to BUS): one pulse each, on its own bit
    @(negedge clk_b); rxb_set_bus[5] = 1; @(negedge clk_b); rxb_set_bus[5] = 0;
    @(negedge clk_c); fault_can[3] = 1; @(negedge clk_c); fault_can[3] = 0;
    repeat (40) @(posedge clk_b);
    if (rxb_cnt !== 1) begin errors++; $display("FAIL Rx buffer pulses = %0d", rxb_cnt); end
    if (fault_cnt !== 1) begin errors++; $display("FAIL fault pulses = %0d", fault_cnt); end
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

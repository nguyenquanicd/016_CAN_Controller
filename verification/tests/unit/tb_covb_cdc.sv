`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_covb_cdc (implementation review 2026-12-21, coverage closure COV-B of m_canfd_cdc)
// Purpose   : the TTCAN commands sgt and ecs cross BUS to CAN with their payload (HDS CDC-008, BUG-316): the payload
//             is captured on the command edge, held through the four-phase handshake and the CAN side gets one
//             command pulse with the captured payload; the CSR command stays set (a held level) until TT clears it,
//             so a held command is one transfer; a new rising edge is a new command.
// Config    : BUS clock 10 ns, CAN clock 14 ns (asynchronous ratio), CDC ready from reset.
// Checks    : per command: number of CAN pulses, payload at the pulse equal to the value at the edge (not the value
//             written later while the command is held), second command after a falling and a rising edge.
// Replay    : python verification/env/run_regression.py covb_cdc
// ---------------------------------------------------------------------------------------------------------------
module tb_covb_cdc;
  logic clk_b = 0, clk_c = 0, rst_n = 0;
  always #5 clk_b = ~clk_b;
  always #7 clk_c = ~clk_c;
  int errors = 0, checks = 0;

  logic sgt_bus = 0, ecs_bus = 0;
  logic [15:0] gpre_bus = '0, numcfg_bus = '0;
  logic sgt_can, ecs_can;
  logic [15:0] gpre_can, numcfg_can;

  m_canfd_cdc #(.PARA_CANFD_CMD_W(8)) dut (
    .i_clk_can(clk_c), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_clk_bus(clk_b), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1),
    .i_tt_sgt_cmd_bus(sgt_bus), .i_tt_gpre_bus(gpre_bus), .o_tt_sgt_cmd_can(sgt_can), .o_tt_gpre_can(gpre_can),
    .i_tt_ecs_cmd_bus(ecs_bus), .i_tt_numcfg_bus(numcfg_bus), .o_tt_ecs_cmd_can(ecs_can), .o_tt_numcfg_can(numcfg_can));

  // CAN-side pulses and the payload seen with each pulse
  int n_sgt = 0, n_ecs = 0;
  logic [15:0] last_gpre, last_numcfg;
  always @(posedge clk_c) begin
    if (rst_n && sgt_can === 1'b1) begin n_sgt <= n_sgt + 1; last_gpre <= gpre_can; end
    if (rst_n && ecs_can === 1'b1) begin n_ecs <= n_ecs + 1; last_numcfg <= numcfg_can; end
  end

  task automatic chk(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end
    else $display("ok   %s", what);
  endtask

  initial begin
    repeat (4) @(posedge clk_b);
    rst_n = 1;
    repeat (6) @(posedge clk_b);
    // SGT: edge with preset 0x1234; the preset changes while the command is still held
    @(negedge clk_b) begin gpre_bus = 16'h1234; sgt_bus = 1; end
    repeat (3) @(negedge clk_b);
    gpre_bus = 16'h5555;
    repeat (60) @(posedge clk_c);
    chk(n_sgt == 1 && last_gpre == 16'h1234,
        $sformatf("held sgt: %0d CAN commands, preset %h (expected 1, 1234 captured at the edge)", n_sgt, last_gpre));
    @(negedge clk_b) sgt_bus = 0;
    repeat (10) @(posedge clk_b);
    @(negedge clk_b) begin gpre_bus = 16'hBEEF; sgt_bus = 1; end
    repeat (60) @(posedge clk_c);
    @(negedge clk_b) sgt_bus = 0;
    chk(n_sgt == 2 && last_gpre == 16'hBEEF,
        $sformatf("new sgt edge: %0d CAN commands, preset %h (expected 2, beef)", n_sgt, last_gpre));
    // ECS: the same with NumCfg
    @(negedge clk_b) begin numcfg_bus = 16'h0040; ecs_bus = 1; end
    repeat (3) @(negedge clk_b);
    numcfg_bus = 16'h0F0F;
    repeat (60) @(posedge clk_c);
    chk(n_ecs == 1 && last_numcfg == 16'h0040,
        $sformatf("held ecs: %0d CAN commands, NumCfg %h (expected 1, 0040 captured at the edge)", n_ecs, last_numcfg));
    @(negedge clk_b) ecs_bus = 0;
    repeat (10) @(posedge clk_b);
    @(negedge clk_b) begin numcfg_bus = 16'h8001; ecs_bus = 1; end
    repeat (60) @(posedge clk_c);
    @(negedge clk_b) ecs_bus = 0;
    chk(n_ecs == 2 && last_numcfg == 16'h8001,
        $sformatf("new ecs edge: %0d CAN commands, NumCfg %h (expected 2, 8001)", n_ecs, last_numcfg));
    chk(n_sgt == 2, $sformatf("ecs gives no sgt command: %0d", n_sgt));
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
endmodule

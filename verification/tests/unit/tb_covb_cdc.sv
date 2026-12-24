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
//             TEST-077 (BUG-608): the trigger descriptor FIFO (4 entries here) with a stalled BUS side takes 4 descriptors
//             and refuses the 5th; the BUS side gets the first four in order with their tags (the TT side of a refused
//             descriptor is covb_tt_trig). TEST-073: a corrected trigger read crosses as good data without an error.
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
  logic tv = 0, trdy, tmrg = 0, bv, brdy = 0, bmrg;
  logic [5:0] tbuf = '0, bbuf;
  logic [31:0] tseq = '0, bseq;
  logic rreq = 0, rreq_rdy, rreq_b, rack = 0, rerr = 0, rcor = 0, runc = 0, rsp_v, rsp_err, rsp_unc;
  logic [31:0] raddr_b, rdat = '0, rsp_d, got_d;
  logic got_err, got_unc;
  int n_rsp = 0, n_acc = 0, n_out = 0;
  logic [38:0] out [0:15];
  always @(posedge clk_c) begin
    if (rst_n && rsp_v === 1'b1) begin n_rsp <= n_rsp + 1; got_d <= rsp_d; got_err <= rsp_err; got_unc <= rsp_unc; end
    if (rst_n && tv && trdy === 1'b1) n_acc <= n_acc + 1;
  end
  always @(posedge clk_b)
    if (rst_n && brdy && bv === 1'b1 && n_out < 16) begin out[n_out] <= {bseq, bmrg, bbuf}; n_out <= n_out + 1; end

  // one trigger-list read; the BUS side answers with data d and the error flags
  task automatic ram_read(input logic [31:0] d, input logic e, input logic co, input logic u);
    int g;
    g = n_rsp;
    @(negedge clk_c) rreq = 1;
    while (rreq_rdy !== 1'b1) @(negedge clk_c);
    @(negedge clk_c) rreq = 0;
    while (rreq_b !== 1'b1) @(negedge clk_b);
    repeat (3) @(negedge clk_b);
    rdat = d; rerr = e; rcor = co; runc = u; rack = 1;
    @(negedge clk_b) begin rack = 0; rdat = '0; rerr = 0; rcor = 0; runc = 0; end
    for (int i = 0; i < 60 && n_rsp == g; i++) @(posedge clk_c);
    repeat (4) @(posedge clk_c);
  endtask
  logic [15:0] gpre_can, numcfg_can;

  m_canfd_cdc #(.PARA_CANFD_CMD_W(8), .PARA_CANFD_TRIG_NUM(32'd4)) dut (
    .i_tt_trigger_valid_can(tv), .o_tt_trigger_ready_can(trdy), .i_tt_trigger_buf_can(tbuf), .i_tt_trigger_merged_can(tmrg),
    .i_tt_trigger_window_seq_can(tseq), .o_tt_trigger_valid_bus(bv), .i_tt_trigger_ready_bus(brdy),
    .o_tt_trigger_buf_bus(bbuf), .o_tt_trigger_merged_bus(bmrg), .o_tt_trigger_window_seq_bus(bseq),
    .i_tt_ram_req_can(rreq), .o_tt_ram_req_ready_can(rreq_rdy), .i_tt_ram_addr_can(32'h0000_0010), .o_tt_ram_req_bus(rreq_b),
    .o_tt_ram_addr_bus(raddr_b), .i_tt_ram_ack_bus(rack), .i_tt_ram_rdata_bus(rdat), .i_tt_ram_err_bus(rerr),
    .i_tt_ram_err_cor_bus(rcor), .i_tt_ram_err_unc_bus(runc), .o_tt_ram_rsp_valid_can(rsp_v), .i_tt_ram_rsp_ready_can(1'b1),
    .o_tt_ram_rdata_can(rsp_d), .o_tt_ram_err_can(rsp_err), .o_tt_ram_err_cor_can(), .o_tt_ram_err_unc_can(rsp_unc),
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
    // TEST-077: BUS side stalled, five descriptors with sequence numbers 4 to 8
    for (int k = 0; k < 5; k++) begin
      @(negedge clk_c) begin tv = 1; tbuf = 6'(10 + k); tmrg = k[0]; tseq = 32'(4 + k); end
      @(posedge clk_c);
    end
    @(negedge clk_c) tv = 0;
    repeat (20) @(posedge clk_b);
    chk(n_acc == 4 && trdy === 1'b0, $sformatf("trigger FIFO of 4: %0d of 5 descriptors taken, ready %b (expected 4, 0)", n_acc, trdy));
    chk(bv === 1'b1 && bbuf == 6'd10 && bseq == 32'd4, $sformatf("stalled BUS side sees the oldest: buffer %0d seq %0d", bbuf, bseq));
    @(negedge clk_b) brdy = 1;
    repeat (30) @(posedge clk_b);
    @(negedge clk_b) brdy = 0;
    chk(n_out == 4 && out[0] == {32'd4, 1'b0, 6'd10} && out[1] == {32'd5, 1'b1, 6'd11} && out[2] == {32'd6, 1'b0, 6'd12} &&
        out[3] == {32'd7, 1'b1, 6'd13}, $sformatf("BUS side got %0d descriptors, expected the four accepted ones in order", n_out));
    repeat (10) @(posedge clk_c);
    chk(trdy === 1'b1, "FIFO ready again after the drain");
    // TEST-073: corrected and uncorrectable trigger reads
    ram_read(32'hA5C3_0F1E, 1'b0, 1'b1, 1'b0);
    chk(n_rsp == 1 && got_d == 32'hA5C3_0F1E && got_err === 1'b0 && got_unc === 1'b0,
        $sformatf("corrected read: %0d response, data %h, err %b unc %b (expected good data, no error)", n_rsp, got_d, got_err, got_unc));
    ram_read(32'h1111_2222, 1'b0, 1'b0, 1'b1);
    chk(n_rsp == 2 && got_unc === 1'b1, $sformatf("uncorrectable read: %0d responses, unc %b (expected 2, 1)", n_rsp, got_unc));
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
endmodule

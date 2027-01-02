// Issue #6, CDC-003 / DEC-142 / REQ-CLK-002. Directed, seed 1.
// Run from rtl/ with TT level 2 and the project assertions:
// $ verilator --binary --timing --assert -Wno-fatal -DTT_EN_N=1 -DTT_L2_EN_N=1 -f filelist.f
//   ../verification/env/system/can_node.sv ../verification/sva/canfd_sva_bind.sv
//   ../verification/tests/issue6/tb_init_snapshot.sv --top-module tb_init_snapshot
// Run Vtb_init_snapshot +CASE=N for N=1..5. Check APB errors, readback,
// INIT acknowledgement, stable consumer inputs and both snapshot edges.
`timescale 1ns/1ps
module tb_init_snapshot;
  can_node n (.i_can_rx(1'b1), .i_clk_stop_req(1'b0), .i_trcv_wake(1'b0),
              .o_can_tx(), .o_irq_0(), .o_irq_1(), .o_clk_stop_ack());
  localparam logic [15:0] DOM = 'h0f4, MARK = 'h22c;
  localparam logic [31:0] RUN = 32'h0018_0000;
  localparam logic [25:0] BASE = {2'd1, 16'd550, 8'd32};
  wire [25:0] active = {n.dut.gen_tt.u_tt.i_tmark_src, n.dut.gen_tt.u_tt.i_tmark,
                        n.dut.u_bsp.i_cfd_dom_cfg_dom_lim};
  int tc, checks = 0;
  logic [25:0] staged;
  always @(posedge n.clk_bus)
    if (n.psel && n.penable && n.pready && n.pslverr !== 1'b0)
      $fatal(1, "APB error at %h", n.paddr);

  task automatic read_check(input logic [15:0] addr, input logic [31:0] exp);
    logic [31:0] v;
    n.apb_read(addr, v);
    if (v !== exp) $fatal(1, "APB %h got %h expected %h", addr, v, exp);
    checks++;
  endtask

  task automatic hold_check(input logic [25:0] exp, input int cycles);
    repeat (cycles) begin
      @(negedge n.clk_can);
      if (active !== exp) $fatal(1, "case %0d CAN got %h expected %h", tc, active, exp);
      checks++;
    end
  endtask

  task automatic wait_init(input bit level);
    logic [31:0] v;
    n.poll_sts(2, level, 200);
    n.apb_read(n.A_STS, v);
    if (v[2] !== level) $fatal(1, "INIT acknowledgement expected %b", level);
    n.apb_read(n.A_CTRL, v);
    if (v[0] !== level) $fatal(1, "INIT readback expected %b", level);
    checks += 2;
  endtask

  initial begin
    if (!$value$plusargs("CASE=%d", tc) || tc < 1 || tc > 5) $fatal(1, "Use +CASE=1..5");
    #2us;
    wait_init(1);
    n.apb_write(n.A_CTRL, RUN | 3);
    n.apb_write(n.A_NBT, (9 << 25) | (29 << 18) | (38 << 9));
    n.apb_write(n.A_CTRL, RUN | 1);
    n.apb_write(MARK, {14'd0, BASE[25:8]});
    n.apb_write(DOM, 32);
    n.apb_write(n.A_CTRL, RUN);
    wait_init(0);
    hold_check(BASE, 10);
    staged = BASE;
    case (tc)
      1: staged[7:0] = 0;             // disable dominant timeout
      2: staged[23:8] = 16'hffff;     // mark only
      3: staged[25:24] = 2;           // cycle to global time
      4: staged = {2'd2, 16'd9000, 8'd200}; // issue vector
      5: begin                         // last write wins
        n.apb_write(MARK, 32'h2_1234);
        n.apb_write(DOM, 100);
        staged = {2'd0, 16'd0, 8'd255};
      end
    endcase
    if (tc != 1) n.apb_write(MARK, {14'd0, staged[25:8]});
    if (tc != 2 && tc != 3) n.apb_write(DOM, {24'd0, staged[7:0]});
    read_check(MARK, {14'd0, staged[25:8]});
    read_check(DOM, {24'd0, staged[7:0]});
    hold_check(BASE, 1000);
    n.apb_write(n.A_CTRL, RUN | 1);
    wait_init(1);
    hold_check(staged, 10);
    // Write again with CCE low. Only the falling edge can install BASE.
    n.apb_write(MARK, {14'd0, BASE[25:8]});
    n.apb_write(DOM, 32);
    read_check(MARK, {14'd0, BASE[25:8]});
    read_check(DOM, 32);
    hold_check(staged, 50);
    n.apb_write(n.A_CTRL, RUN);
    wait_init(0);
    hold_check(BASE, 10);
    $display("CASE=%0d TB PASS: %0d checks, 0 errors", tc, checks);
    $finish;
  end
  initial #1ms $fatal(1, "Timeout");
endmodule

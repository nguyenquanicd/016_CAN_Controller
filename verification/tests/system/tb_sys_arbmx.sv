`timescale 1ns/1ps
`define BUS_D0 60
`define BUS_D1 40
`define BUS_D2 20
// System test SYS-C-45 (REQ-FUNC-004, REQ-FUNC-022): arbitration between all frame formats, in both directions.
// N0 and N1 request while a blocker frame of N2 is on the bus, so that they start in the same SOF (clock offsets and
// line delays of the default environment). Every ordered pair of the six frame types competes
//   I  with equal identifiers: the decision falls in RTR/SRR/RRS, IDE, the RTR of extended frames or FDF
//   S  with an identifier that differs after a stuff bit (long dominant run)
// The expected winner comes from the wire bits of the independent encoder can_iso_pkg. The loser must store the frame
// of the winner, send its own frame afterwards, and no node may count an error. The arbitration sweep of every single
// bit is the unit test tb_bsp_arb_sweep.
module tb_sys_arbmx;
`include "sys_env.svh"
  import can_iso_pkg::*;

  // where the arbitration was lost (state of the frame engine), per node
  int lost0 [32], lost1 [32];
  initial foreach (lost0[i]) begin lost0[i] = 0; lost1[i] = 0; end
  always @(posedge n0.dut.u_bsp.i_clk_can) if (n0.dut.u_bsp.w_arb_loss) lost0[int'(n0.dut.u_bsp.reg_fsm_bsp_current_state)]++;
  always @(posedge n1.dut.u_bsp.i_clk_can) if (n1.dut.u_bsp.w_arb_loss) lost1[int'(n1.dut.u_bsp.reg_fsm_bsp_current_state)]++;

  function automatic frame_t mk(input int t, input logic [28:0] id);
    frame_t f;
    f.xtd = (t == 2 || t == 3 || t == 5); f.rtr = (t == 1 || t == 3); f.fdf = (t >= 4);
    f.brs = f.fdf; f.id29 = f.xtd ? id : {id[28:18], 18'd0};
    f.dlc = 4'($urandom_range(1, 7)); f.data = rand_data();
    return f;
  endfunction
  function automatic bitq_t wire_of(input frame_t f);
    return encode(f.fdf, f.xtd, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, 1'b0, 1'b0);
  endfunction

  // one element of Rx FIFO 0 with the flags that expect_rx does not compare
  task automatic get_rx(input int n, input string who, input frame_t f);
    logic got;
    logic [31:0] w0, w1, w2;
    logic [511:0] d;
    n_rx0_pop(n, got, w0, w1, w2, d);
    chk(got, $sformatf("%s: no element in Rx FIFO 0", who));
    if (got) begin
      check_rx(who, f, w0, w1, w2, d);
      chk(w0[31] === 1'b0, $sformatf("%s: ESI set", who));
      chk(w1[20] === f.brs, $sformatf("%s: BRS %b expected %b", who, w1[20], f.brs));
    end
  endtask

  string tn [6] = '{"CBFF-D", "CBFF-R", "CEFF-D", "CEFF-R", "FBFF", "FEFF"};
  int rounds = 0;
  task automatic round_of(input int a, input int b, input logic [28:0] ida, input logic [28:0] idb);
    frame_t fa, fb, blk;
    bitq_t wa, wb;
    int win, frames0, tec, rec;
    logic ok0, ok1, ok2;
    string s;
    fa = mk(a, ida); fb = mk(b, idb); blk = mk_std(11'h7F0, 4'd0, 1'b0);
    wa = wire_of(fa); wb = wire_of(fb);
    win = -1;
    for (int i = 0; i < wa.size() && i < wb.size() && win < 0; i++) if (wa[i] != wb[i]) win = wa[i] ? 1 : 0;
    s = $sformatf("%s/%s id %h/%h", tn[a], tn[b], fa.id29, fb.id29);
    frames0 = frames_on_bus();
    n_put_tx(2, 0, blk.id29, 0, 0, 0, 0, 4'd0, blk.data, 16'h0C00);
    n_put_tx(0, 0, fa.id29, fa.xtd, fa.rtr, fa.fdf, fa.brs, fa.dlc, fa.data, 16'h0C01);
    n_put_tx(1, 0, fb.id29, fb.xtd, fb.rtr, fb.fdf, fb.brs, fb.dlc, fb.data, 16'h0C02);
    n_tx_request(2, 32'd1);
    #30000;
    fork n_tx_request(0, 32'd1); n_tx_request(1, 32'd1); join
    fork
      n_wait_tx_done(0, 0, 3000000, ok0);
      n_wait_tx_done(1, 0, 3000000, ok1);
      n_wait_tx_done(2, 0, 3000000, ok2);
    join
    chk(ok0 && ok1 && ok2, $sformatf("%s: not all frames completed", s));
    #20000;
    chk(frames_on_bus() - frames0 == 3, $sformatf("%s: %0d frames on the bus, expected 3", s, frames_on_bus() - frames0));
    get_rx(0, {s, " N0 blocker"}, blk);
    get_rx(0, {s, " N0"}, fb);
    get_rx(1, {s, " N1 blocker"}, blk);
    get_rx(1, {s, " N1"}, fa);
    get_rx(2, {s, " N2 first"}, win == 0 ? fa : fb);
    get_rx(2, {s, " N2 second"}, win == 0 ? fb : fa);
    for (int n = 0; n < 3; n++) begin
      expect_rx_empty(n, $sformatf("%s N%0d after", s, n));
      n_ecnt(n, tec, rec);
      chk(tec == 0 && rec == 0, $sformatf("%s N%0d: TEC %0d REC %0d", s, n, tec, rec));
    end
    rounds++;
  endtask

  initial begin
    logic [28:0] id;
    #2000;
    fork
      n_configure(0, 32'h000000C0, 2, 8'd0);
      n_configure(1, 32'h000000C0, 2, 8'd0);
      n_configure(2, 32'h000000C0, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-C-45 I", "equal identifiers, all pairs of frame types");
    for (int a = 0; a < 6; a++)
      for (int b = 0; b < 6; b++)
        if (a != b) begin
          id = 29'($urandom);
          round_of(a, b, id, id);
        end
    case_end();
    case_begin("SYS-C-45 S", "loss after a stuff bit, all pairs of frame types");
    for (int a = 0; a < 6; a++)
      for (int b = 0; b < 6; b++) begin
        id = {11'h001, 18'($urandom)};               // SOF and ten dominant bits: two stuff bits before the last bit
        round_of(a, b, id, {11'h000, id[17:0]});     // N1 wins; the ordered pairs change the types
      end
    case_end();
    // the situations were reached: 3 ID_A, 4 RTR1, 5 IDE, 7 RTR2, 8 FDF
    foreach (lost0[i]) if (i == 3 || i == 4 || i == 5 || i == 7 || i == 8)
      chk(lost1[i] + lost0[i] > 0, $sformatf("no arbitration loss in state %0d", i));
    chk(lost0[5] > 0 && lost1[5] > 0, "no loss in the IDE bit at both nodes");
    $display("ARB LOSSES N0: ID_A %0d RTR1 %0d IDE %0d RTR2 %0d FDF %0d; N1: ID_A %0d RTR1 %0d IDE %0d RTR2 %0d FDF %0d; %0d rounds",
             lost0[3], lost0[4], lost0[5], lost0[7], lost0[8], lost1[3], lost1[4], lost1[5], lost1[7], lost1[8], rounds);
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #200000000; $display("TB FAIL watchdog"); $finish; end
endmodule

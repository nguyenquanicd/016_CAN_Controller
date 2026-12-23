`timescale 1ns/1ps
// Directed probe of m_canfd_eml (PARA_CANFD_SAF_CNT_EN = 1) for BUG-111 / BUG-112 of the implementation review
// 2026-12-21: the counter mirror of SM-06 equals the primary TEC/REC in every mode (HDS 10.8.3, REQ-SAFE-007),
// so o_saf_fault stays 0 without a fault, also in restricted operation (cfd_ctrl.rest = 1), where the primary
// counters hold (ISO 11898-1:2024 6.6.19). Control: with rest = 0 the counters move and the fault stays 0.
module tb_eml_b1;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic rx_err = 0, tx_err = 0, rx_ok = 0, tx_ok = 0, daf = 0, rest = 0;
  logic [8:0] tec;
  logic [7:0] rec;
  logic fault;

  m_canfd_eml #(.PARA_CANFD_SAF_CNT_EN(32'd1)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n),
    .i_evt_rx_err(rx_err), .i_evt_rx_dom_after_flag(daf), .i_evt_tx_err_count(tx_err),
    .i_evt_tx_bit_err_flag(1'b0), .i_evt_rx_bit_err_flag(1'b0), .i_evt_tx_dom_seq8(1'b0), .i_evt_rx_dom_seq8(1'b0),
    .i_evt_tx_success(tx_ok), .i_evt_rx_success(rx_ok), .i_cfd_ctrl_rest(rest),
    .i_bo_cnt(8'd128), .i_init(1'b0), .i_evt_idle11(1'b0),
    .i_err_start(1'b0), .i_err_phase_data(1'b0), .i_err_code(3'd0),
    .o_tec(tec), .o_rec(rec), .o_saf_fault(fault));

  int nfault = 0;
  always @(posedge clk) if (rst_n && fault) nfault <= nfault + 1;

  int errors = 0;
  task automatic report(input string name, input logic pass, input string detail);
    $display("%s %s %s", pass ? "PASS" : "FAIL", name, detail);
    if (!pass) errors++;
  endtask

  task automatic pulse(input int which);
    @(negedge clk);
    case (which)
      0: rx_err = 1; 1: tx_err = 1; 2: rx_ok = 1; 3: tx_ok = 1; 4: daf = 1;
      default: ;
    endcase
    @(negedge clk);
    rx_err = 0; tx_err = 0; rx_ok = 0; tx_ok = 0; daf = 0;
    repeat (3) @(posedge clk);
  endtask

  initial begin
    int f0;
    logic [8:0] t0;
    logic [7:0] r0;
    repeat (3) @(posedge clk); rst_n = 1; repeat (2) @(posedge clk);
    // control, normal operation: the counters move, the mirror follows
    f0 = nfault;
    pulse(0); pulse(1); pulse(4); pulse(2); pulse(3);
    report("control rest=0", (nfault - f0 == 0) && (tec == 9'd7) && (rec == 8'd8),
           $sformatf("TEC=%0d (7) REC=%0d (8) fault cycles=%0d (expected 0)", tec, rec, nfault - f0));
    // restricted operation: the primary counters hold, the mirror must hold too
    rest = 1; f0 = nfault; t0 = tec; r0 = rec;
    pulse(0); pulse(1); pulse(4); pulse(2); pulse(3);
    report("BUG-111/BUG-112 mirror_rest", (nfault - f0 == 0) && (tec == t0) && (rec == r0),
           $sformatf("TEC %0d->%0d REC %0d->%0d (held) o_saf_fault cycles=%0d (expected 0)", t0, tec, r0, rec, nfault - f0));
    rest = 0;
    repeat (5) @(posedge clk);
    $display("TB %s (%0d failures)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

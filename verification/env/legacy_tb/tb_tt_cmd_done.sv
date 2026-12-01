`timescale 1ns/1ps
// m_canfd_tt (DEC-112): each command level (appwd_kick, gap_nig, gap_fgp) gives exactly one done pulse at its
// rising edge, none while the level stays high, and a new pulse for a new rising edge.
module tb_tt_cmd_done;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0;
  logic kick = 0, nig = 0, fgp = 0;
  logic [2:0] done;
  m_canfd_tt dut (.i_clk_can(clk), .i_rst_n_can(rst_n), .i_appwd_kick(kick), .i_gap_nig(nig), .i_gap_fgp(fgp),
                  .o_tt_cmd_done_can(done));

  int cnt [3];
  always @(posedge clk) for (int i = 0; i < 3; i++) if (done[i]) cnt[i] <= cnt[i] + 1;

  task automatic expect_cnt(input string what, input int i, input int exp);
    if (cnt[i] !== exp) begin errors++; $display("FAIL %s: done[%0d] pulses = %0d, expected %0d", what, i, cnt[i], exp); end
  endtask

  initial begin
    for (int i = 0; i < 3; i++) cnt[i] = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (3) @(posedge clk);
    // level held for ten clocks: one pulse per command
    kick = 1; nig = 1; fgp = 1;
    repeat (10) @(posedge clk);
    for (int i = 0; i < 3; i++) expect_cnt("held level", i, 1);
    // level falls (cleared by hardware) and is written again: a second pulse
    kick = 0; nig = 0; fgp = 0;
    repeat (3) @(posedge clk);
    kick = 1; nig = 1; fgp = 1;
    repeat (6) @(posedge clk);
    for (int i = 0; i < 3; i++) expect_cnt("second write", i, 2);
    // one command alone does not make the others pulse
    kick = 0; nig = 0; fgp = 0;
    repeat (3) @(posedge clk);
    nig = 1;
    repeat (4) @(posedge clk);
    expect_cnt("kick untouched", 0, 2);
    expect_cnt("nig third", 1, 3);
    expect_cnt("fgp untouched", 2, 2);
    $display("%s: %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", errors);
    $finish;
  end
endmodule

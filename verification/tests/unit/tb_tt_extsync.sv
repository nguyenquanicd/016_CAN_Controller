`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_tt_extsync (UNIT-TT-EXTSYNC, review of the DC elaboration report 2026-12-02)
// Purpose   : the level-2 time-master commands ECS and SGT of m_canfd_tt give exactly one done pulse per command,
//             also for a second command, and their done outputs return to 0; without PARA_CANFD_TT_EXTSYNC_EN the
//             commands have no effect and no done pulse.
// Priority  : high - before the fix reg_ecs_clear / reg_sgt_clear were set-only registers: a latch in every build
//             without EXTSYNC (DC ELAB-395 in the default configuration) and, with EXTSYNC, a done level stuck at 1
//             after the first command (the CSR bit is then cleared again and again, a later command can be lost).
// Config    : EXT=1: PARA_CANFD_TT_EN = PARA_CANFD_TT_L2_EN = PARA_CANFD_TT_EXTSYNC_EN = 1; EXT=0: TT_EN = 1 only.
// Flow      : 1 ECS level held 10 clocks; 2 ECS level falls and rises again; 3 one-clock SGT pulse with a global
//             time preset; 4 a second SGT pulse with another preset; 5 idle 20 clocks.
// Checks    : C1 one ECS done pulse for a held level (EXT=1) or none (EXT=0)
//             C2 a second ECS done pulse for the second rising edge (EXT=1) or none
//             C3 one SGT done pulse per SGT command (EXT=1) or none
//             C4 the global time equals the preset after each SGT (EXT=1, local time stopped at 0)
//             C5 both done outputs are 0 after the commands (no stuck level), counted over 20 idle clocks
//             C6 the done outputs never carry X or Z (a register without a load path would)
// Oracle    : HDS REQ-TT-013 (SGT applies cfd_tt_gpre as the global time phase), DEC-112 (one done pulse per
//             command edge), section 10.13 (done pulse clears the CSR request bit).
// Not checked: the NumCfg value applied by ECS (no port exposes NumAct) and the Disc bit after SGT.
// Replay    : python verification/env/run_regression.py tt_extsync tt_extsync_off
// Waveform  : not captured (pulse counts in the log)
// ---------------------------------------------------------------------------------------------------------------
module tb_tt_extsync #(parameter int EXT = 1);
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;
  logic ecs = 0, sgt = 0;
  logic [15:0] gpre = 16'h0000;
  logic ecs_done, sgt_done;
  logic [15:0] gtime;

  m_canfd_tt #(
    .PARA_CANFD_TT_EN         (32'd1),
    .PARA_CANFD_TT_L2_EN      (32'(EXT)),
    .PARA_CANFD_TT_EXTSYNC_EN (32'(EXT))
  ) dut (
    .i_clk_can          (clk),
    .i_rst_n_can        (rst_n),
    .i_tt_ecs_cmd_can   (ecs),
    .i_tt_sgt_cmd_can   (sgt),
    .i_gt_pre           (gpre),
    .o_tt_ecs_clear_can (ecs_done),
    .o_tt_sgt_clear_can (sgt_done),
    .o_tt_global_time_can (gtime)
  );

  int n_ecs = 0, n_sgt = 0, n_xz = 0;
  always @(posedge clk) begin
    if (ecs_done === 1'b1) n_ecs <= n_ecs + 1;
    if (sgt_done === 1'b1) n_sgt <= n_sgt + 1;
    if (rst_n && ($isunknown(ecs_done) || $isunknown(sgt_done))) n_xz <= n_xz + 1;
  end

  task automatic chk(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end
  endtask

  initial begin
    int e1, s1;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (3) @(posedge clk);
    // 1 ECS level held for ten clocks
    ecs = 1;
    repeat (10) @(posedge clk);
    chk(n_ecs == EXT, $sformatf("C1 held ECS level: %0d done pulses, expected %0d", n_ecs, EXT));
    // 2 the level falls (cleared through the CSR) and is written again
    ecs = 0;
    repeat (3) @(posedge clk);
    ecs = 1;
    repeat (6) @(posedge clk);
    ecs = 0;
    repeat (2) @(posedge clk);
    chk(n_ecs == 2 * EXT, $sformatf("C2 second ECS: %0d done pulses, expected %0d", n_ecs, 2 * EXT));
    // 3 SGT: one-clock pulse of the handshake with the preset
    gpre = 16'h1234;
    @(negedge clk) sgt = 1;
    @(negedge clk) sgt = 0;
    repeat (3) @(posedge clk);
    chk(n_sgt == EXT, $sformatf("C3 first SGT: %0d done pulses, expected %0d", n_sgt, EXT));
    if (EXT == 1)
      chk(gtime == 16'h1234, $sformatf("C4 global time after the first SGT %h, expected 1234", gtime));
    // 4 a second SGT with another preset
    gpre = 16'hBEEF;
    @(negedge clk) sgt = 1;
    @(negedge clk) sgt = 0;
    repeat (3) @(posedge clk);
    chk(n_sgt == 2 * EXT, $sformatf("C3 second SGT: %0d done pulses, expected %0d", n_sgt, 2 * EXT));
    if (EXT == 1)
      chk(gtime == 16'hBEEF, $sformatf("C4 global time after the second SGT %h, expected BEEF", gtime));
    // 5 idle: no further done pulse (a stuck done level would count every clock)
    e1 = n_ecs; s1 = n_sgt;
    repeat (20) @(posedge clk);
    chk(n_ecs == e1 && n_sgt == s1, $sformatf("C5 done pulses while idle: ECS %0d SGT %0d", n_ecs - e1, n_sgt - s1));
    chk(ecs_done === 1'b0 && sgt_done === 1'b0, "C5 done outputs are not 0 at the end");
    chk(n_xz == 0, $sformatf("C6 done outputs were X or Z in %0d clocks", n_xz));
    $display("%s EXT=%0d: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", EXT, checks, errors);
    $finish;
  end
endmodule

`timescale 1ns/1ps
// Testcase  : tb_covb_wprot (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_wprot field filter of the TTCAN mixed words against HDS 11.4 (protected configuration field
//             written while INIT = 0 or CCE = 0, or with the safety lock closed: the protected field keeps its current
//             value, the control and command fields take the write, no PSLVERR; with INIT = 1, CCE = 1 and the lock
//             open the write passes unchanged; a lock refusal of a changed protected field raises the lock violation
//             event) and DEC-142 (cfd_tt_wd, cfd_tt_clk and cfd_tt_gap are mixed words). The protected fields are the
//             ones whose register description says 'software writes it only while INIT = 1 and CCE = 1'
//             (regs_canfd.json): cfd_tt_wd.appwd_lim [7:0] (kick [8] is a command), cfd_tt_clk.sws [1:0] (ecs, sgt
//             are commands), cfd_tt_gap.tmg [2] and epe [3] (nig, fgp are commands). Every write is checked in the
//             APB setup and access phases (DEC-138), random data and current values, all gate combinations.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_wprot
module tb_covb_wprot;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, n_viol = 0;
  logic psel = 0, penable = 0, pwrite = 0, init = 0, cce = 0, lock_en = 0, key_valid = 0;
  logic [15:0] paddr = 0;
  logic [31:0] pwdata = 0, cur_wd = 0, cur_clk = 0, cur_gap = 0;
  logic [31:0] o_wdata;
  logic o_write, viol, blocked;

  m_canfd_wprot dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_apb_psel(psel), .i_apb_penable(penable), .i_apb_pwrite(pwrite),
    .i_apb_paddr(paddr), .i_apb_pwdata(pwdata), .i_apb_pstrb(4'hF), .i_apb_pprot(3'd0),
    .i_cfg_word_ctrl_current(32'd0), .i_cfg_word_wake_current(32'd0), .i_cfg_word_tt_wd_current(cur_wd),
    .i_cfg_word_ttclk_current(cur_clk), .i_cfg_word_tt_gap_current(cur_gap), .i_cfg_word_saf_ctrl_current(32'd0),
    .i_init(init), .i_cce(cce), .i_init_seen_bus(1'b1), .i_lock_en(lock_en), .i_key_valid(key_valid), .i_init_hold_bus(1'b0),
    .o_apb_pwrite(o_write), .o_apb_pwdata(o_wdata), .o_lock_violation(viol), .o_wr_blocked(blocked));
  always @(negedge clk) if (viol) n_viol++;

  // register offset and protected mask from the register descriptions
  function automatic logic [31:0] pmask(input logic [15:0] a);
    case (a)
      16'h0214: return 32'h0000_00FF;
      16'h0230: return 32'h0000_0003;
      16'h0238: return 32'h0000_000C;
      default:  return 32'h0;
    endcase
  endfunction
  function automatic logic [31:0] cur(input logic [15:0] a);
    case (a) 16'h0214: return cur_wd; 16'h0230: return cur_clk; default: return cur_gap; endcase
  endfunction

  task automatic write_chk(input logic [15:0] a, input logic [31:0] d);
    logic open_gate;
    logic [31:0] m, exp;
    int v0;
    open_gate = init && cce && (!lock_en || key_valid);
    m = pmask(a);
    exp = open_gate ? d : ((d & ~m) | (cur(a) & m));
    v0 = n_viol;
    @(negedge clk); paddr = a; pwdata = d; pwrite = 1; psel = 1; penable = 0;
    #1;
    checks++;
    if (o_wdata !== exp || o_write !== 1'b1 || blocked !== 1'b0) begin
      errors++;
      $display("FAIL setup  %h data %h cur %h init %b cce %b lock %b key %b: out %h write %b blocked %b expected %h",
               a, d, cur(a), init, cce, lock_en, key_valid, o_wdata, o_write, blocked, exp);
    end
    @(negedge clk); penable = 1;
    #1;
    checks++;
    if (o_wdata !== exp || o_write !== 1'b1) begin
      errors++; $display("FAIL access %h data %h: out %h expected %h", a, d, o_wdata, exp);
    end
    @(negedge clk); psel = 0; penable = 0; pwrite = 0;
    @(negedge clk); @(negedge clk);
    // violation: the configuration window is open, the lock blocks, a protected bit would change
    checks++;
    if ((n_viol - v0 != 0) != (init && cce && lock_en && !key_valid && (((d ^ cur(a)) & m) != 0))) begin
      errors++; $display("FAIL violation %h data %h cur %h init %b cce %b lock %b key %b: events %0d", a, d, cur(a), init, cce,
                         lock_en, key_valid, n_viol - v0);
    end
  endtask

  initial begin
    logic [15:0] addrs [3] = '{16'h0214, 16'h0230, 16'h0238};
    repeat (3) @(negedge clk); rst_n = 1; repeat (2) @(negedge clk);
    // all gate combinations with directed data (all protected bits flipped, command bits set)
    for (int g = 0; g < 32; g++) begin
      {init, cce, lock_en, key_valid} = g[3:0];
      cur_wd = 32'h0000_00A5; cur_clk = 32'h0000_0002; cur_gap = 32'h0000_0008;
      write_chk(16'h0214, 32'h0000_015A);   // appwd_lim 5A, kick 1
      write_chk(16'h0230, 32'h0000_000D);   // sws 1, sgt 1
      write_chk(16'h0238, 32'h0000_0007);   // nig, fgp, tmg; epe 0
      write_chk(16'h0238, 32'h0000_0008);   // epe only: equal to the current value, no violation
    end
    // random data and current values
    for (int k = 0; k < 600; k++) begin
      {init, cce, lock_en, key_valid} = 4'($urandom);
      cur_wd = $urandom & 32'h1FF; cur_clk = $urandom & 32'h3F; cur_gap = $urandom & 32'h1F;
      write_chk(addrs[k % 3], $urandom);
    end
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

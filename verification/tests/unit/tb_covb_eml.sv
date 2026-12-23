`timescale 1ns/1ps
// Testcase  : tb_covb_eml (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_eml fault confinement against HDS 10.8.3 (ISO 11898-1 8.1.4), with an independent counter model
//             in this file (saturating sums, not the RTL comparisons): rule 1 REC + 1 (saturates at 255), rules 2, 5
//             and 6 (receiver) REC + 8, rules 3, 4 and 6 (transmitter) TEC + 8, simultaneous increments in the table
//             order, rule 7 TEC - 1 unless 0, rule 8 REC - 1 from 1..127 and 127 from above, TEC saturates at 256,
//             REC at 255; warning at 96, passive at 128, bus-off at TEC 256, one event pulse at each entry; restricted
//             operation holds both counters; rule 12 recovery: a restart (INIT falling) while bus-off, then
//             max(bo_cnt, 128) idle-11 occurrences clear both counters with one recovery_done pulse; bo_cnt below 128
//             sets cfg_fix from the restart until INIT is set again; idle-11 occurrences without a restart do nothing.
//             The counters are driven to their limits (TEC 249..256, REC 247..255) by a biased random event stream.
//             SAF_CNT = 1 (PARA_CANFD_SAF_CNT_EN): the mirror of SM-06 follows, o_saf_fault stays 0, also through the
//             recovery clear and restricted operation.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_eml / covb_eml_saf
module tb_covb_eml;
  parameter integer SAF_CNT = 0;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;
  logic e_rx = 0, e_daf = 0, e_tx = 0, e_tbf = 0, e_rbf = 0, e_t8 = 0, e_r8 = 0, s_tx = 0, s_rx = 0, rest = 0;
  logic init = 0, idle11 = 0;
  logic [7:0] bo_cnt = 8'd129;
  logic [8:0] tec;
  logic [7:0] rec;
  logic warn, psv, boff, ev_w, ev_p, ev_b, rdone, cfix, saf;
  logic [7:0] rcount;

  m_canfd_eml #(.PARA_CANFD_SAF_CNT_EN(SAF_CNT)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_evt_rx_err(e_rx), .i_evt_rx_dom_after_flag(e_daf),
    .i_evt_tx_err_count(e_tx), .i_evt_tx_bit_err_flag(e_tbf), .i_evt_rx_bit_err_flag(e_rbf),
    .i_evt_tx_dom_seq8(e_t8), .i_evt_rx_dom_seq8(e_r8), .i_evt_tx_success(s_tx), .i_evt_rx_success(s_rx),
    .i_cfd_ctrl_rest(rest), .i_bo_cnt(bo_cnt), .i_init(init), .i_evt_idle11(idle11),
    .i_err_start(1'b0), .i_err_phase_data(1'b0), .i_err_code(3'd0),
    .o_tec(tec), .o_rec(rec), .o_err_warning(warn), .o_err_passive(psv), .o_bus_off(boff), .o_evt_err_wrn(ev_w),
    .o_evt_err_psv(ev_p), .o_evt_bus_off(ev_b), .o_recovery_count(rcount), .o_recovery_done(rdone),
    .o_cfg_fix_event(cfix), .o_saf_fault(saf));

  // ---- reference model ----
  int m_tec = 0, m_rec = 0;
  int n_saf = 0, n_ev_w = 0, n_ev_p = 0, n_ev_b = 0, n_done = 0;
  int hit_t249 = 0, hit_r248 = 0;
  always @(negedge clk) begin
    if (rst_n && saf) n_saf++;
    if (ev_w) n_ev_w++;
    if (ev_p) n_ev_p++;
    if (ev_b) n_ev_b++;
    if (rdone) n_done++;
  end
  function automatic int sat(input int v, input int mx); return (v > mx) ? mx : v; endfunction

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("FAIL SAF_CNT=%0d %s t=%0t", SAF_CNT, label, $time); end
  endtask
  task automatic tick; @(negedge clk); endtask

  // compare the DUT with the model and the derived states
  task automatic compare(input string tag);
    chk(tec == 9'(m_tec) && rec == 8'(m_rec), $sformatf("%s: TEC %0d REC %0d, model %0d %0d", tag, tec, rec, m_tec, m_rec));
    chk(warn == (m_tec >= 96 || m_rec >= 96) && psv == (m_tec >= 128 || m_rec >= 128) && boff == (m_tec >= 256),
        $sformatf("%s: warning %b passive %b bus-off %b for TEC %0d REC %0d", tag, warn, psv, boff, m_tec, m_rec));
    chk(n_saf == 0, $sformatf("%s: o_saf_fault cycles %0d (0)", tag, n_saf));
  endtask

  // one event clock: the events given, the model updated in the table order
  task automatic step(input logic [8:0] ev);
    {e_rx, e_daf, e_tx, e_tbf, e_rbf, e_t8, e_r8, s_tx, s_rx} = ev;
    if (!rest) begin
      if (m_tec >= 249 && (e_tx || e_tbf || e_t8)) hit_t249++;
      if (m_rec >= 248 && (e_daf || e_rbf || e_r8)) hit_r248++;
      if (e_rx) m_rec = sat(m_rec + 1, 255);
      if (e_daf) m_rec = sat(m_rec + 8, 255);
      if (e_tx) m_tec = sat(m_tec + 8, 256);
      if (e_tbf) m_tec = sat(m_tec + 8, 256);
      if (e_rbf) m_rec = sat(m_rec + 8, 255);
      if (e_t8) m_tec = sat(m_tec + 8, 256);
      if (e_r8) m_rec = sat(m_rec + 8, 255);
      if (s_tx && m_tec > 0) m_tec--;
      if (s_rx) m_rec = (m_rec > 127) ? 127 : ((m_rec > 0) ? m_rec - 1 : 0);
    end
    tick();
    {e_rx, e_daf, e_tx, e_tbf, e_rbf, e_t8, e_r8, s_tx, s_rx} = '0;
    tick();
    compare("step");
  endtask

  // random event: increments of either role, success only for a role without an error event in the same clock
  function automatic logic [8:0] rand_ev(input int bias);
    logic [8:0] v;
    v = 0;
    v[8] = ($urandom_range(0, 99) < 20);                                     // rx_err
    v[7] = ($urandom_range(0, 99) < 10);                                     // rx dominant after flag
    v[6] = ($urandom_range(0, 99) < bias);                                   // tx error
    v[5] = ($urandom_range(0, 99) < bias / 2);                               // tx bit error in a flag
    v[4] = ($urandom_range(0, 99) < 10);                                     // rx bit error in a flag
    v[3] = ($urandom_range(0, 99) < bias / 2);                               // tx dominant sequence of 8
    v[2] = ($urandom_range(0, 99) < 10);                                     // rx dominant sequence of 8
    v[1] = (v[6:3] == 0) && ($urandom_range(0, 99) < 30);                    // tx success
    v[0] = (v[8:7] == 0) && (v[4] == 0) && (v[2] == 0) && ($urandom_range(0, 99) < 25);  // rx success
    return v;
  endfunction

  // restart and recovery with the given bo_cnt; returns the number of idle-11 occurrences until the clear
  task automatic recover(input logic [7:0] bc, output int occ, output bit fix_seen, output bit fix_after_init);
    int need;
    bo_cnt = bc;
    // occurrences before the restart request do not count
    repeat (5) begin idle11 = 1; tick(); idle11 = 0; tick(); end
    init = 1; tick(); tick(); init = 0; tick(); tick();
    fix_seen = cfix;
    need = (bc < 128) ? 128 : bc;
    occ = 0;
    while (tec != 0 && occ < 300) begin idle11 = 1; tick(); idle11 = 0; tick(); occ++; end
    m_tec = 0; m_rec = 0;
    compare("after recovery");
    init = 1; tick(); tick();
    fix_after_init = cfix;
    init = 0; tick();
  endtask

  initial begin
    int occ, d0;
    bit fs, fa;
    tick(); tick(); rst_n = 1; tick(); tick();
    compare("reset");
    for (int round = 0; round < 6; round++) begin
      int guard;
      guard = 0;
      // biased towards transmitter errors until bus-off, with receiver errors near the REC limit
      while (m_tec < 256 && guard < 2000) begin step(rand_ev(40)); guard++; end
      chk(boff == 1, $sformatf("round %0d: bus-off reached (TEC %0d)", round, tec));
      // receiver events keep counting in the model while bus-off, the counters saturate
      repeat (20) step(rand_ev(30) & 9'h1FD);
      // restricted operation: nothing moves
      rest = 1;
      begin int t0, r0; t0 = tec; r0 = rec; repeat (30) step(rand_ev(50)); chk(tec == t0 && rec == r0, "restricted operation holds TEC and REC"); end
      rest = 0;
      d0 = n_done;
      recover((round % 2) ? 8'd5 : 8'(128 + round), occ, fs, fa);
      chk(occ == ((round % 2) ? 128 : 128 + round) && (n_done - d0 == 1),
          $sformatf("round %0d: recovery after %0d idle-11 occurrences (%0d), recovery_done pulses %0d (1)", round, occ,
                    (round % 2) ? 128 : 128 + round, n_done - d0));
      chk(fs == ((round % 2) == 1) && fa == 0, $sformatf("round %0d: cfg_fix after the restart %b (bo_cnt < 128), after INIT %b (0)", round, fs, fa));
      // success-heavy phase back towards error active
      repeat (200) step(rand_ev(5));
    end
    chk(hit_t249 > 0 && hit_r248 > 0, $sformatf("limits reached: TEC >= 249 with +8 %0d times, REC >= 248 with +8 %0d times", hit_t249, hit_r248));
    chk(n_ev_b == 6 && n_ev_p >= 6 && n_ev_w >= 6, $sformatf("entry events: bus-off %0d (6), passive %0d, warning %0d", n_ev_b, n_ev_p, n_ev_w));
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

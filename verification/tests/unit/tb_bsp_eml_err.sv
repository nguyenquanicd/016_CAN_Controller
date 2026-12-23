`timescale 1ns/1ps
// Error detection and fault confinement of m_canfd_bsp + m_canfd_eml (BUG-603 / BUG-604 of the implementation review
// 2026-12-21): TEST-040 (every rule 1 to 12 and exceptions 1 and 2 of HDS 10.8.3), TEST-050 (dom_lim boundaries),
// TEST-064 (CC and ISO FD CRC-error timing) and the error counting of a silent (sleeping) node (PB-21, TEST-060 part).
// The testbench plays the bus as tb_bsp_b1.sv: one bit = BIT_CLKS clocks, transmit point at clock 7, sample at clock 4;
// the other node's wire bits are frame-model strings (1 = recessive). The receiver-side injector can_rx_err_inj changes
// only the level that the DUT reads. The expected TEC/REC come from a reference model of the counter rules (m_* tasks
// below, ISO 11898-1:2024 8.1.4 and HDS 10.8.3), driven by the events the testbench caused, not by DUT signals.
// +CASE=<group>: t040a (rules 1-8, flag bit errors, exception 2, codes), t040b (passive, exception 1, REC 127/128/255,
// rules 9-12, bus-off recovery), t050 (dom_lim), t064 (CRC timing), silent (sleep counting), lec_bit (bit1/bit0 codes).
module tb_bsp_eml_err;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);
  localparam logic [4:0] ST_INTEG = 5'd0, ST_IDLE = 5'd1, ST_SOF = 5'd2, ST_ACK = 5'd21, ST_INTERM = 5'd24,
                         ST_ERR_FLAG = 5'd26, ST_ERR_DEL = 5'd27, ST_BUS_OFF = 5'd29;
  localparam string W_CC    = "00010010001100000101001111000111010000101101111111111";              // CC 0x123 DLC1 3C
  localparam string W_FD    = "0001001000110010000011010100101010110101001100111000001100101010111111111111"; // FD 0x123 DLC2 A55A
  localparam string W_FDBE  = "000100100011001011001010100101010110101000011010100110100100011011111111111";  // FD BRS ESI

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  // ---- configuration (written by the case tasks only) ----
  logic init = 0, silent = 0, rest = 0;
  logic [7:0] dom_lim = 8'd0, bo_cnt = 8'd128;
  int   acc_target = 0;
  logic [W-1:0] tx_frame = '0;
  logic ack_en = 0;                  // another node acknowledges a frame of the DUT
  int   sbase = 1 << 30, snb = 0;
  logic sbuf [0:4095];
  int   f_dom_del = 0;               // dominant bits forced from the first bit after the DUT's error flag
  int   f_rec_flag = -1;             // index of the DUT's active flag bit read recessive (flag bit error)
  int   f_dom_flag = -1;             // index of the DUT's passive flag bit read dominant
  int   f_dom_run = 0;               // bus forced dominant for this many bits from bit f_dom_at (TEST-050)
  int   f_dom_at = 1 << 30;
  // injector control
  logic inj_arm_tb = 0, inj_on_txsof = 0;
  int   inj_at = 0, inj_len = 0;
  logic [1:0] inj_mode = 2'd0;

  // ---- bit clock (written by this block only) ----
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  int c = 0, bitno = 0;

  // ---- DUT: frame engine and fault confinement ----
  logic tx_frame_valid, frame_ready, can_tx, rx_valid, rx_sof_s, tx_sof_s;
  logic [W-1:0] rx_frame;
  logic e_rx_err, e_daf, e_tec, e_tbef, e_rbef, e_tseq, e_rseq, e_tok, e_rok, e_idle11, err_start, err_ph;
  logic [2:0] err_code;
  logic sts_dom_stk, evt_dom_to, bus_integ, hs_en;
  logic [8:0] tec;
  logic [7:0] rec, rcv_cnt;
  logic warn, passive, bus_off, ev_wrn, ev_psv, ev_bo, rcv_done, eml_cfg_fix, saf;
  logic [2:0] lec, dlec;
  logic [31:0] ts = 0;

  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(init), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_cfd_ctrl_rest(rest), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b1), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(1'b0),
    .i_cfd_dom_cfg_dom_lim(dom_lim), .i_tx_permit(1'b1), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(ts), .i_rx_timestamp_can(ts), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(passive), .i_bus_off(bus_off),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_pwr_silent(silent),
    .i_tx_point(tx_point), .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(tx_frame_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(1'b0), .i_tt_ref_frame_can('0),
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame), .o_rx_sof_sample(rx_sof_s),
    .o_can_tx(can_tx), .o_tx_sof_sample(tx_sof_s),
    .o_evt_rx_err(e_rx_err), .o_evt_rx_dom_after_flag(e_daf), .o_evt_tx_err_count(e_tec),
    .o_evt_tx_bit_err_flag(e_tbef), .o_evt_rx_bit_err_flag(e_rbef), .o_evt_tx_dom_seq8(e_tseq),
    .o_evt_rx_dom_seq8(e_rseq), .o_evt_tx_success(e_tok), .o_evt_rx_success(e_rok), .o_evt_idle11(e_idle11),
    .o_err_start(err_start), .o_err_phase_data(err_ph), .o_err_code(err_code),
    .o_sts_dom_stk(sts_dom_stk), .o_evt_dom_to(evt_dom_to),
    .o_bus_integrating(bus_integ), .o_hard_sync_en(hs_en));

  m_canfd_eml eml (
    .i_clk_can(clk), .i_rst_n_can(rst_n),
    .i_evt_rx_err(e_rx_err), .i_evt_rx_dom_after_flag(e_daf), .i_evt_tx_err_count(e_tec),
    .i_evt_tx_bit_err_flag(e_tbef), .i_evt_rx_bit_err_flag(e_rbef), .i_evt_tx_dom_seq8(e_tseq),
    .i_evt_rx_dom_seq8(e_rseq), .i_evt_tx_success(e_tok), .i_evt_rx_success(e_rok),
    .i_cfd_ctrl_rest(rest), .i_bo_cnt(bo_cnt), .i_init(init), .i_evt_idle11(e_idle11),
    .i_err_start(err_start), .i_err_phase_data(err_ph), .i_err_code(err_code),
    .o_tec(tec), .o_rec(rec), .o_err_warning(warn), .o_err_passive(passive), .o_bus_off(bus_off),
    .o_evt_err_wrn(ev_wrn), .o_evt_err_psv(ev_psv), .o_evt_bus_off(ev_bo), .o_recovery_count(rcv_cnt),
    .o_recovery_done(rcv_done), .o_cfg_fix_event(eml_cfg_fix), .o_lec(lec), .o_dlec(dlec), .o_saf_fault(saf));

  // ---- bus, injector, monitors ----
  int acc_cnt = 0;
  assign tx_frame_valid = (acc_cnt < acc_target);
  logic stim, force_dom, force_rec, bus, inj_val, inj_hit;
  int flag_idx = 0, del_idx = 0;     // bits sampled in the current ERR_FLAG / ERR_DEL visit
  assign stim = (bitno >= sbase && bitno < sbase + snb) ? sbuf[bitno - sbase] : 1'b1;
  assign force_dom = (ack_en && dut.reg_fsm_bsp_current_state == ST_ACK && dut.reg_tx_role) ||
                     (dut.reg_fsm_bsp_current_state == ST_ERR_DEL && del_idx < f_dom_del) ||
                     (dut.reg_fsm_bsp_current_state == ST_ERR_FLAG && flag_idx == f_dom_flag) ||
                     (bitno >= f_dom_at && bitno < f_dom_at + f_dom_run);
  assign force_rec = (dut.reg_fsm_bsp_current_state == ST_ERR_FLAG && flag_idx == f_rec_flag);
  assign bus = ((can_tx & stim) | force_rec) & ~force_dom;

  can_rx_err_inj u_inj (.i_clk(clk), .i_rst_n(rst_n), .i_sample(c == 4), .i_val(bus),
                        .i_arm(inj_arm_tb | (inj_on_txsof & tx_sof_s)), .i_at(inj_at), .i_len(inj_len),
                        .i_mode(inj_mode), .o_val(inj_val), .o_hit(inj_hit));

  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) begin
      c <= 0; bitno <= 0;
    end else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) begin tx_point <= 1'b1; bitno <= bitno + 1; end
      if (c == 4) begin sample <= 1'b1; sample_val <= inj_val; end
    end
  end

  // observation (the only writer of these variables)
  logic dtx_at [0:65535];            // DUT's own o_can_tx at the sample of each bit
  logic bus_at [0:65535];
  logic [4:0] st_at [0:65535];
  int n_errs = 0, n_idle11 = 0, n_domto = 0, stk_fall_bit = -1, stk_rise_run = -1, dom_run = 0, first_rec_bit = -1;
  int n_rbef = 0, n_tbef = 0, n_rxs = 0, n_txs = 0, n_hits = 0;
  logic [2:0] first_code = 0, last_code = 0;
  logic first_ph = 0, stk_q = 0;
  int err_bit = -1;                  // bit of the first error start since the case began
  logic case_clr = 0;                // written by the tasks: one-clock clear of the case observations
  always @(posedge clk) begin
    if (tx_frame_valid && frame_ready) acc_cnt <= acc_cnt + 1;
    if (inj_hit) n_hits <= n_hits + 1;
    if (e_idle11) n_idle11 <= n_idle11 + 1;
    if (evt_dom_to) n_domto <= n_domto + 1;
    if (e_rbef) n_rbef <= n_rbef + 1;
    if (e_tbef) n_tbef <= n_tbef + 1;
    if (e_rok) n_rxs <= n_rxs + 1;
    if (e_tok) n_txs <= n_txs + 1;
    if (err_start) begin
      n_errs <= n_errs + 1; last_code <= err_code;
      if (n_errs == 0) begin first_code <= err_code; first_ph <= err_ph; err_bit <= bitno; end
    end
    stk_q <= sts_dom_stk;
    if (stk_q && !sts_dom_stk && stk_fall_bit < 0) stk_fall_bit <= bitno;
    if (!stk_q && sts_dom_stk && stk_rise_run < 0) stk_rise_run <= dom_run;
    if (sample && rst_n) begin
      dtx_at[bitno[15:0]] <= can_tx;
      bus_at[bitno[15:0]] <= sample_val;
      st_at[bitno[15:0]] <= dut.reg_fsm_bsp_current_state;
      dom_run <= sample_val ? 0 : dom_run + 1;
      if (sample_val && first_rec_bit < 0 && dom_run >= 8) first_rec_bit <= bitno;   // end of a stuck run
      flag_idx <= (dut.reg_fsm_bsp_current_state == ST_ERR_FLAG) ? flag_idx + 1 : 0;
      del_idx <= (dut.reg_fsm_bsp_current_state == ST_ERR_DEL) ? del_idx + 1 : 0;
    end
    if (case_clr) begin
      n_errs <= 0; n_idle11 <= 0; n_domto <= 0; stk_fall_bit <= -1; stk_rise_run <= -1; first_rec_bit <= -1;
      n_rbef <= 0; n_tbef <= 0; n_rxs <= 0; n_txs <= 0; n_hits <= 0; err_bit <= -1;
    end
  end

  // ---- reference model of the fault-confinement counters (ISO 11898-1:2024 8.1.4, HDS 10.8.3) ----
  int m_tec = 0, m_rec = 0;
  task automatic m_rec_add(input int v); m_rec = (m_rec + v > 255) ? 255 : m_rec + v; endtask
  task automatic m_tec_add(input int v); m_tec = (m_tec + v > 256) ? 256 : m_tec + v; endtask
  task automatic m_rx_ok(); if (m_rec > 127) m_rec = 127; else if (m_rec > 0) m_rec--; endtask
  task automatic m_tx_ok(); if (m_tec > 0) m_tec--; endtask
  function automatic logic m_passive(); return (m_tec >= 128) || (m_rec >= 128); endfunction
  function automatic logic m_busoff(); return m_tec >= 256; endfunction
  function automatic logic m_warn(); return (m_tec >= 96) || (m_rec >= 96); endfunction

  // ---- helpers ----
  int errors = 0, checks = 0;
  task automatic report(input string name, input logic pass, input string detail);
    $display("%s %s %s", pass ? "PASS" : "FAIL", name, detail);
    checks++;
    if (!pass) errors++;
  endtask
  task automatic chk_cnt(input string name);
    report(name, (int'(tec) == m_tec) && (int'(rec) == m_rec) && (warn == m_warn()) && (passive == m_passive()) &&
           (bus_off == m_busoff()),
           $sformatf("TEC=%0d REC=%0d warn=%0d passive=%0d bus_off=%0d, model TEC=%0d REC=%0d warn=%0d passive=%0d bus_off=%0d",
                     tec, rec, warn, passive, bus_off, m_tec, m_rec, m_warn(), m_passive(), m_busoff()));
  endtask

  task automatic clr();
    @(negedge clk); case_clr = 1; @(negedge clk); case_clr = 0;
  endtask

  task automatic restart();
    rst_n = 0;
    init = 0; silent = 0; rest = 0; dom_lim = 8'd0; bo_cnt = 8'd128; ack_en = 0; sbase = 1 << 30; snb = 0;
    f_dom_del = 0; f_rec_flag = -1; f_dom_flag = -1; f_dom_run = 0; f_dom_at = 1 << 30;
    inj_on_txsof = 0; inj_len = 0; inj_at = 0; inj_mode = 0;
    acc_target = acc_cnt;
    m_tec = 0; m_rec = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (BIT_CLKS * 14) @(posedge clk);
    while (c != BIT_CLKS - 1) @(posedge clk);
    @(posedge clk);
    clr();
  endtask

  task automatic wait_bits(input int n);
    int b0;
    b0 = bitno;
    while (bitno < b0 + n) @(posedge clk);
  endtask

  // wait for the start of a bit (clock 0), then load the other node's wire bits from the next bit on
  task automatic load(input string w);
    while (c != 0) @(posedge clk);
    snb = w.len();
    for (int i = 0; i < snb; i++) sbuf[i] = (w.getc(i) == "1");
    sbase = bitno + 1;
  endtask
  // receiver-side injection of wire bit k of the frame loaded by load() (sample 0 after the arm is the current bit)
  task automatic inj_rx(input int k, input int len, input logic [1:0] mode);
    inj_at = k + 1; inj_len = len; inj_mode = mode; inj_on_txsof = 0;
    inj_arm_tb = 1; @(posedge clk); inj_arm_tb = 0;
  endtask
  // injection of wire bit k (k >= 1) of the DUT's own frame, counted from its SOF sample
  task automatic inj_tx(input int k, input int len, input logic [1:0] mode);
    inj_at = k - 1; inj_len = len; inj_mode = mode; inj_on_txsof = 1;
  endtask
  task automatic inj_off();
    inj_len = 0; inj_on_txsof = 0;
  endtask

  task automatic frame_cc(input logic [10:0] id);
    tx_frame = '0;
    tx_frame[28:18] = id; tx_frame[51:48] = 4'd1; tx_frame[135:128] = 8'h3C;
  endtask
  task automatic offer();
    acc_target = acc_cnt + 1;
  endtask
  function automatic string ones(input int n);
    string s = "";
    for (int i = 0; i < n; i++) s = {s, "1"};
    return s;
  endfunction
  function automatic string zeros(input int n);
    string s = "";
    for (int i = 0; i < n; i++) s = {s, "0"};
    return s;
  endfunction
  // a receiver stuff error at wire bit 6 (SOF and five dominant bits are followed by a dominant bit)
  localparam string W_STUFF = "0000000";

  // one receiver error with optional events after it: rule 1 (+1), rule 2 (first bit after the flag dominant, +8),
  // rule 5 (bit error in the active flag, +8), rule 6 (dominant sequences)
  task automatic rx_err(input int dom_after = 0, input int rec_flag_bit = -1);
    f_dom_del = dom_after; f_rec_flag = rec_flag_bit;
    load({W_STUFF, ones(60)});
    wait_bits(40 + dom_after);
    f_dom_del = 0; f_rec_flag = -1;
    wait_bits(4);
  endtask
  task automatic rx_ok();
    load({W_CC, ones(6)});
    wait_bits(W_CC.len() + 8);
  endtask
  // DUT transmits 0x123; bit error injected at wire bit k (0: no injection); ack: another node acknowledges
  task automatic tx_frame_run(input int k, input logic ack, input int dom_after = 0, input int rec_flag_bit = -1,
                              input int dom_flag_bit = -1);
    ack_en = ack; f_dom_del = dom_after; f_rec_flag = rec_flag_bit; f_dom_flag = dom_flag_bit;
    if (k > 0) inj_tx(k, 1, 2'd0);
    frame_cc(11'h123); offer();
    wait_bits(W_CC.len() + 30 + dom_after);
    inj_off(); ack_en = 0; f_dom_del = 0; f_rec_flag = -1; f_dom_flag = -1;
    wait_bits(4);
  endtask

  // ================================================================ TEST-040, part a
  task automatic c_t040a();
    restart();
    rx_err();                         m_rec_add(1);              chk_cnt("TEST-040 rule1 rx stuff error REC+1");
    report("TEST-040 lec stuff", lec == 3'd1, $sformatf("lec=%0d (1 = stuff)", lec));
    rx_err(1);                        m_rec_add(1); m_rec_add(8); chk_cnt("TEST-040 rule2 dominant first bit after the flag REC+8");
    rx_err(0, 2);                     m_rec_add(1); m_rec_add(8); chk_cnt("TEST-040 rule5 rx bit error in the active flag REC+8");
    report("TEST-040 rule5 event", n_rbef >= 1, $sformatf("rx flag bit error events=%0d", n_rbef));
    // rule 6: 6 flag bits + 8 dominant after the flag = 14th dominant bit (+8), then each 8 more (+8); rule 2 also applies
    rx_err(8);                        m_rec_add(1); m_rec_add(8); m_rec_add(8); chk_cnt("TEST-040 rule6 rx 14th dominant bit REC+8");
    rx_err(24);                       m_rec_add(1); m_rec_add(8); m_rec_add(24); chk_cnt("TEST-040 rule6 rx 14th, 22nd, 30th dominant bit");
    rx_err(7);                        m_rec_add(1); m_rec_add(8); chk_cnt("TEST-040 rule6 rx 13 dominant bits: no sequence event");
    // rule 8: successful reception decrements REC
    rx_ok();                          m_rx_ok();                 chk_cnt("TEST-040 rule8 rx success REC-1");
    // form error (CRC delimiter dominant) at a receiver
    begin
      string w;
      w = W_CC; w.putc(w.len() - 10, "0");
      load({w, ones(30)}); wait_bits(w.len() + 30); m_rec_add(1); chk_cnt("TEST-040 rule1 rx form error REC+1");
      report("TEST-040 lec form", lec == 3'd2, $sformatf("lec=%0d (2 = form)", lec));
    end
    // rule 3: transmitter bit error (+8) ; rule 7: successful transmission (-1)
    clr();
    tx_frame_run(22, 1'b1);           m_tec_add(8);              chk_cnt("TEST-040 rule3 tx bit error TEC+8");
    tx_frame_run(0, 1'b1);            m_tx_ok();                 chk_cnt("TEST-040 rule7 tx success TEC-1");
    tx_frame_run(0, 1'b0);            m_tec_add(8);              chk_cnt("TEST-040 rule3 active tx ACK error TEC+8");
    report("TEST-040 lec ack", lec == 3'd3, $sformatf("lec=%0d (3 = ack)", lec));
    // rule 4: transmitter bit error in its active error flag (+8 more)
    clr();
    tx_frame_run(22, 1'b1, 0, 3);     m_tec_add(8); m_tec_add(8); chk_cnt("TEST-040 rule4 tx bit error in the active flag TEC+8");
    report("TEST-040 rule4 event", n_tbef >= 1, $sformatf("tx flag bit error events=%0d", n_tbef));
    // rule 6 at a transmitter: 14th dominant bit after the start of its active flag
    tx_frame_run(22, 1'b1, 16);       m_tec_add(8); m_tec_add(16); chk_cnt("TEST-040 rule6 tx 14th and 22nd dominant bit TEC+8 each");
    // exception 2: stuff error in arbitration, recessive stuff bit sent and dominant read: TEC unchanged
    begin
      clr();
      ack_en = 1; inj_tx(5, 1, 2'd1);
      tx_frame = '0; tx_frame[51:48] = 4'd1; tx_frame[135:128] = 8'h3C; offer();   // id 0x000: stuff bit at wire 5
      wait_bits(W_CC.len() + 40);
      inj_off(); ack_en = 0;
      report("TEST-040 exception2 stuff error", (n_hits == 1) && (n_errs >= 1) && (first_code == 3'd1),
             $sformatf("injected samples=%0d (1), error starts=%0d, first code=%0d (1 = stuff)", n_hits, n_errs, first_code));
      chk_cnt("TEST-040 exception2 tx stuff error in arbitration TEC unchanged");
    end
  endtask

  // ================================================================ TEST-040, part b
  task automatic c_t040b();
    restart();
    // REC to the error-passive limit with rule 1 + 2 (+9 each): 14 errors = 126, then +1 = 127 (active), +1 = 128
    repeat (14) begin rx_err(1); m_rec_add(9); end
    chk_cnt("TEST-040 REC 126 after 14 errors");
    rx_err();                         m_rec_add(1);              chk_cnt("TEST-040 REC 127 still active (rule 9 limit)");
    // the error that makes REC 128 still gets an ACTIVE flag (rule 9): the DUT drives its flag dominant
    clr();
    rx_err();                         m_rec_add(1);              chk_cnt("TEST-040 rule9 REC 128 error passive");
    begin
      int d = 0;
      for (int b = bitno - 50; b < bitno; b++) if (st_at[b[15:0]] == ST_ERR_FLAG && !dtx_at[b[15:0]]) d++;
      report("TEST-040 rule9 entry error gets an active flag", d == 6, $sformatf("dominant flag bits driven=%0d (6)", d));
    end
    // a passive receiver: its flag is passive (no dominant bit driven)
    clr();
    rx_err();                         m_rec_add(1);              chk_cnt("TEST-040 passive rx error REC+1");
    begin
      int d = 0;
      for (int b = bitno - 50; b < bitno; b++) if (st_at[b[15:0]] == ST_ERR_FLAG && !dtx_at[b[15:0]]) d++;
      report("TEST-040 passive flag drives nothing", d == 0, $sformatf("dominant flag bits driven=%0d (0)", d));
    end
    // rule 8: successful reception above 127 sets 127; rule 11: back to error active
    rx_ok();                          m_rx_ok();                 chk_cnt("TEST-040 rule8 rx success REC>127 -> 127, rule11 active");
    // exception 1: passive transmitter (REC >= 128), ACK error, no dominant bit in its passive flag: TEC unchanged
    repeat (2) begin rx_err(); m_rec_add(1); end
    chk_cnt("TEST-040 REC 129 passive again");
    tx_frame_run(0, 1'b0);                                       chk_cnt("TEST-040 exception1 passive ACK error, flag recessive: TEC unchanged");
    // the same with a dominant bit read during the passive flag: TEC+8
    tx_frame_run(0, 1'b0, 0, -1, 2);  m_tec_add(8);              chk_cnt("TEST-040 exception1 not applied: dominant in the passive flag TEC+8");
    // REC saturation at 255 (rule 1 + 2 repeated)
    repeat (16) begin rx_err(1); m_rec_add(9); end
    chk_cnt("TEST-040 REC saturates at 255");
    rx_ok();                          m_rx_ok();                 chk_cnt("TEST-040 rule8 rx success from 255 -> 127");
    // TEC to bus-off: transmitter bit errors (+8 each); warning at 96, passive at 128, bus-off at 256 (rules 9, 10)
    while (m_tec < 256) begin
      tx_frame_run(22, 1'b1); m_tec_add(8);
      if (m_tec == 96 || m_tec == 128 || m_tec >= 248) chk_cnt($sformatf("TEST-040 TEC %0d", m_tec));
    end
    chk_cnt("TEST-040 rule10 bus-off at TEC 256");
    begin
      int d = 0;
      wait_bits(20);
      for (int b = bitno - 15; b < bitno; b++) if (!dtx_at[b[15:0]]) d++;
      report("TEST-040 rule10 bus-off node drives nothing", (d == 0) && (st_at[(bitno - 1) & 16'hFFFF] == ST_BUS_OFF),
             $sformatf("dominant bits=%0d state=%0d (29 = BUS_OFF)", d, st_at[(bitno - 1) & 16'hFFFF]));
    end
    // rule 12: INIT set by the bus-off, software clears it; 128 occurrences of 11 recessive bits, then active, 0/0
    init = 1; wait_bits(4); clr(); init = 0;
    while (n_idle11 < 127) @(posedge clk);
    wait_bits(2);
    report("TEST-040 rule12 still bus-off after 127 occurrences", bus_off && (tec == 9'd256),
           $sformatf("bus_off=%0d TEC=%0d after %0d occurrences", bus_off, tec, n_idle11));
    while (n_idle11 < 128) @(posedge clk);
    wait_bits(2);
    m_tec = 0; m_rec = 0;             chk_cnt("TEST-040 rule12 recovery after 128 occurrences: TEC=REC=0, active");
  endtask

  // ================================================================ TEST-050 dom_lim boundaries
  task automatic c_t050();
    int lims [5] = '{0, 1, 16, 32, 255};
    foreach (lims[i]) begin
      int eff;
      eff = (lims[i] == 0) ? 0 : (lims[i] < 16) ? 16 : lims[i];
      for (int ph = 0; ph < 2; ph++) begin
        for (int dn = -1; dn <= 1; dn++) begin
          int n, at;
          logic want;
          n = (eff == 0) ? 40 + 20 * dn + 20 : eff + dn;
          restart();
          dom_lim = 8'(lims[i]);
          wait_bits(2);
          if (ph == 0) begin load(ones(n + 40)); at = sbase; end                  // arbitration phase: bus idle, then stuck
          else begin load({W_FDBE.substr(0, 33), ones(n + 40)}); at = sbase + 34; end   // data phase of an FD frame with BRS; the sender stops at the stuck bus
          f_dom_at = at; f_dom_run = n;
          wait_bits(n + 50);
          f_dom_run = 0; f_dom_at = 1 << 30;
          want = (eff != 0) && (n > eff);
          if (n_domto != (want ? 1 : 0)) begin
            string sb = "", sd = "";
            for (int b = at - 8; b < at + n + 12; b++) begin
              sb = {sb, bus_at[b[15:0]] ? "1" : "0"}; sd = {sd, dtx_at[b[15:0]] ? "1" : "0"};
            end
            $display("  bus from bit %0d: %s\n  DUT tx          : %s", at - 8, sb, sd);
          end
          report($sformatf("TEST-050 dom_lim=%0d %s run=%0d", lims[i], ph ? "data" : "arb", n),
                 (n_domto == (want ? 1 : 0)) && (want ? (stk_rise_run == eff + 1 && stk_fall_bit == first_rec_bit) : 1'b1),
                 $sformatf("dom_to events=%0d (expected %0d), dom_stk raised at dominant sample %0d (expected %0d), fell in bit %0d, first recessive sample in bit %0d",
                           n_domto, want ? 1 : 0, stk_rise_run, want ? eff + 1 : -1, stk_fall_bit, first_rec_bit));
        end
      end
    end
  endtask

  // ================================================================ TEST-064 CRC-error timing
  task automatic c_crc(input string name, input string w0, input int flip, input int dom_iv, input logic fd, input logic brs);
    string w;
    int n, crcd, fl;
    logic ack_dut;
    restart();
    w = w0; n = w.len(); crcd = n - 10;
    w.putc(n - 9, "0");                                   // another receiver acknowledges
    if (dom_iv) begin w.putc(n - 8, "0"); w.putc(n - 7, "0"); end   // dominant samples in the FD interval
    load({w, ones(30)});
    inj_rx(flip, 1, 2'd0);                                 // this receiver reads one data bit wrong: CRC error
    wait_bits(n + 30);
    ack_dut = !dtx_at[(sbase + n - 9) & 16'hFFFF];
    fl = -1;
    for (int b = sbase + crcd; b < sbase + n + 10; b++) if (!dtx_at[b[15:0]]) begin fl = b - sbase - crcd; break; end
    report($sformatf("TEST-064 %s", name),
           !ack_dut && (fl == (fd ? 4 : 3)) && (n_errs == 1) && (first_code == 3'd6) && (first_ph == (fd && brs)) &&
           (fd && brs ? dlec == 3'd6 : lec == 3'd6),
           $sformatf("ACK driven=%0d (0), flag starts %0d bits after the CRC delimiter (expected %0d), error starts=%0d (1), code=%0d (6) data phase=%0d (%0d) lec=%0d dlec=%0d",
                     ack_dut, fl, fd ? 4 : 3, n_errs, first_code, first_ph, fd && brs, lec, dlec));
  endtask
  task automatic c_t064();
    c_crc("CC CRC error", W_CC, 22, 0, 1'b0, 1'b0);
    c_crc("FD CRC error (no BRS)", W_FD, 30, 0, 1'b1, 1'b0);
    c_crc("FD CRC error with dominant samples in the delay", W_FD, 30, 1, 1'b1, 1'b0);
    c_crc("FD BRS CRC error", W_FDBE, 30, 0, 1'b1, 1'b1);
  endtask

  // ================================================================ PB-21 / BUG-604: error counting of a silent node
  task automatic c_silent();
    restart();
    silent = 1;
    wait_bits(2);
    for (int k = 1; k <= 3; k++) begin
      rx_err();                       m_rec_add(1);
      chk_cnt($sformatf("BUG-604 silent node stuff error %0d: REC+1 (no +8 for the flag it does not send)", k));
    end
    rx_err(1);                        m_rec_add(1); m_rec_add(8); chk_cnt("BUG-604 silent node rule 2: dominant after its flag REC+8");
    begin
      int d = 0;
      for (int b = 0; b < bitno; b++) if (!dtx_at[b[15:0]]) d++;
      report("BUG-604 silent node never drives dominant", d == 0, $sformatf("dominant bits driven=%0d", d));
    end
  endtask

  // bit1/bit0 error codes (M_CAN 3.3.1, REQ-ERR-004): 4 = recessive sent, dominant read; 5 = dominant sent, recessive read
  task automatic c_lec_bit();
    restart();
    tx_frame_run(22, 1'b1);           // wire 22 is a recessive data bit, read dominant
    report("lec bit1 (recessive sent, dominant read)", lec == 3'd4, $sformatf("lec=%0d (4)", lec));
    tx_frame_run(20, 1'b1);           // wire 20 is a dominant data bit, read recessive
    report("lec bit0 (dominant sent, recessive read)", lec == 3'd5, $sformatf("lec=%0d (5)", lec));
  endtask

  initial begin
    string cs;
    if (!$value$plusargs("CASE=%s", cs)) cs = "all";
    if (cs == "all" || cs == "t040a")   c_t040a();
    if (cs == "all" || cs == "t040b")   c_t040b();
    if (cs == "all" || cs == "t050")    c_t050();
    if (cs == "all" || cs == "t064")    c_t064();
    if (cs == "all" || cs == "silent")  c_silent();
    if (cs == "lec_bit")                c_lec_bit();
    $display("TB %s CASE=%s (%0d checks, %0d failures)", errors == 0 ? "PASS" : "FAIL", cs, checks, errors);
    $finish;
  end
  initial begin #2000000000; $display("TB FAIL watchdog"); $finish; end
endmodule

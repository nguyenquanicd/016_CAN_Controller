`timescale 1ns/1ps
// Directed probes of m_canfd_bsp for the bugs of batch B1 of the implementation review 2026-12-21
// (BUG-102 .. BUG-122). The checkers encode ISO 11898-1:2024 and the HDS, not the RTL.
// The testbench plays the bus as in tb_bsp_iso_rx.sv: one bit = BIT_CLKS clocks, transmit point at clock 0,
// sample at clock 4; the other node's wire bits come from can_frame_model.py (1 = recessive).
// Note for the simulator Verilator 5.020: every variable is written by one process only (the case task writes the
// configuration, the monitor block writes every observation counter); the tasks compare snapshots.
// +CASE=<name> runs one case (default: all). Parameter RTR_EN selects PARA_CANFD_RTR_EN.
module tb_bsp_b1 #(parameter int RTR_EN = 1);
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);
  localparam logic [4:0] ST_INTEG = 5'd0, ST_IDLE = 5'd1, ST_SOF = 5'd2, ST_RTR1 = 5'd4, ST_IDE = 5'd5,
                         ST_DLC = 5'd13, ST_ACK = 5'd21, ST_INTERM = 5'd24, ST_ERR_FLAG = 5'd26,
                         ST_ERR_DEL = 5'd27, ST_OVL = 5'd28, ST_BUS_OFF = 5'd29;
  // frame model output (scripts gen_wires.py of the B1 fix work, can_frame_model.frame_bits), ACK slot recessive
  localparam string W_CC    = "00010010001100000101001111000111010000101101111111111";              // CC 0x123 DLC1 3C
  localparam string W_CC2   = "00101011010100000101001111000101010110101001111111111";              // CC 0x2B5 DLC1 3C
  localparam string W_FD    = "0001001000110010000011010100101010110101001100111000001100101010111111111111"; // FD 0x123 DLC2 A55A
  localparam string W_FDBE  = "000100100011001011001010100101010110101000011010100110100100011011111111111";  // FD BRS ESI
  localparam string W_RTR   = "0001001000111000001110111100000101001111111111";                       // CC remote 0x123 DLC1
  localparam string W_CCCRC = "0001001000110000011010110101010110101001001010111001111111111";        // CC 0x123 CRC error

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  // ---- configuration (written by the case tasks only) ----
  logic passive = 0, init = 0, fdoe = 1, brse = 0, ovl_en = 0, rx_full = 0, silent = 0, mon = 0, tvalid = 1, bus_off = 0;
  logic [7:0] dom_lim = 8'hFF;
  int   acc_target = 0;
  logic [W-1:0] tx_frame = '0;
  logic txsync = 0;                  // the other node's frame starts at the DUT's own SOF bit
  int   inj_mode = 0;                // 1: dominant at intermission bit 1, 2: at intermission bit 2 (once)
  logic inj_ovlrec = 0;              // the bus reads recessive while the DUT is in OVL
  logic ack_en = 0;                  // another node acknowledges a frame of the DUT
  int   sbase = 1 << 30, snb = 0;
  logic sbuf [0:4095];

  // ---- bit clock (written by this block only) ----
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  int c = 0, bitno = 0;

  // ---- DUT ----
  logic tx_frame_valid, frame_ready, can_tx, rx_valid, rx_sof_s, tx_sof_s;
  logic [W-1:0] rx_frame;
  logic err_start, daf, rbef, tbef, tec_ev, rx_succ;
  logic [2:0] err_code;
  logic sts_rbrs, sts_resi, sts_dom_stk, bus_integ, hs_en;
  logic [31:0] rx_ts, tx_ts;
  m_canfd_bsp #(.PARA_CANFD_RTR_EN(32'(RTR_EN))) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(init), .i_cfd_ctrl_fdoe(fdoe), .i_cfd_ctrl_brse(brse), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(mon), .i_cfd_ctrl_rest(1'b0), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b0), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(ovl_en),
    .i_cfd_dom_cfg_dom_lim(dom_lim), .i_tx_permit(1'b1), .i_rx_frame_full_can(rx_full),
    .i_tx_timestamp_can(tx_ts), .i_rx_timestamp_can(rx_ts), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(passive), .i_bus_off(bus_off),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_pwr_silent(silent), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1),
    .i_tx_point(tx_point), .i_data_phase(1'b0), .i_timing_cfg_valid(tvalid), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(tx_frame_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(1'b0), .i_tt_ref_frame_can('0),
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame), .o_rx_sof_sample(rx_sof_s),
    .o_can_tx(can_tx), .o_tx_sof_sample(tx_sof_s),
    .o_evt_rx_dom_after_flag(daf), .o_evt_tx_err_count(tec_ev), .o_evt_tx_bit_err_flag(tbef),
    .o_evt_rx_bit_err_flag(rbef), .o_evt_rx_success(rx_succ),
    .o_err_start(err_start), .o_err_code(err_code),
    .o_sts_rbrs(sts_rbrs), .o_sts_resi(sts_resi), .o_sts_dom_stk(sts_dom_stk),
    .o_bus_integrating(bus_integ), .o_hard_sync_en(hs_en));

  // ---- monitor and models (the only writer of every observation) ----
  int unsigned cnt = 1000;           // free-running timestamp counter (m_canfd_ts with ts_sel = 1)
  logic [31:0] rx_ts_reg = 0, tx_ts_reg = 0;
  assign rx_ts = rx_sof_s ? cnt : rx_ts_reg;
  assign tx_ts = tx_sof_s ? cnt : tx_ts_reg;
  int acc_cnt = 0;
  assign tx_frame_valid = (acc_cnt < acc_target);
  int sbase_tx = 1 << 30;
  int sb;
  assign sb = txsync ? sbase_tx : sbase;
  logic stim, force_dom, force_rec, bus;
  int n_inj = 0;
  logic inj_now;
  assign stim = (bitno >= sb && bitno < sb + snb) ? sbuf[bitno - sb] : 1'b1;
  assign inj_now = (n_inj == 0) && (dut.reg_fsm_bsp_current_state == ST_INTERM) &&
                   (((inj_mode == 1) && (dut.reg_interm_count == 4'd0)) ||
                    ((inj_mode == 2) && (dut.reg_interm_count == 4'd1)));
  logic del_force = 0;               // written only by the case task
  assign force_dom = inj_now || del_force || (ack_en && dut.reg_fsm_bsp_current_state == ST_ACK && dut.reg_tx_role);
  assign force_rec = inj_ovlrec && (dut.reg_fsm_bsp_current_state == ST_OVL);
  assign bus = (can_tx & stim & ~force_dom) | force_rec;

  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) begin
      c <= 0; bitno <= 0;
    end else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) begin tx_point <= 1'b1; bitno <= bitno + 1; end
      if (c == 4) begin sample <= 1'b1; sample_val <= bus; end
    end
  end

  logic [4:0] st_at [0:65535];       // DUT state during the sample of each bit
  int n_rxv = 0, n_rxs = 0, n_errs = 0, n_daf = 0, n_rbef = 0, n_tbef = 0, n_tec = 0, n_dutdom = 0;
  int del_dom = 0, seq_at = -1;     // dominant samples in the current ERR_DEL visit; value at the rule-6 event
  int n_notinteg = 0, n_remote_tx = 0, n_bo = 0, n_bo_bad = 0, dom_run = 0, dom_stk_at = -1;
  logic [2:0] last_code = 0;
  logic [W-1:0] rx_snap = '0;
  logic [31:0] ts_sof = 0;
  logic rtr_tmp = 0, stk_prev = 0;
  logic [3:0] dlc_sh = 0;
  always @(posedge clk) begin
    cnt <= cnt + 1;
    if (rx_sof_s) rx_ts_reg <= cnt;
    if (tx_sof_s) tx_ts_reg <= cnt;
    if (tx_frame_valid && frame_ready) acc_cnt <= acc_cnt + 1;
    if (!txsync) sbase_tx <= 1 << 30;
    else if (dut.w_tx_start && sbase_tx == (1 << 30)) sbase_tx <= bitno;
    if (rx_valid) begin n_rxv <= n_rxv + 1; rx_snap <= rx_frame; end
    if (rx_succ) n_rxs <= n_rxs + 1;
    if (err_start) begin n_errs <= n_errs + 1; last_code <= err_code; end
    if (daf) n_daf <= n_daf + 1;
    if (rbef) n_rbef <= n_rbef + 1;
    if (tbef) n_tbef <= n_tbef + 1;
    if (tec_ev) n_tec <= n_tec + 1;
    stk_prev <= sts_dom_stk;
    if (sts_dom_stk && !stk_prev && dom_stk_at < 0) dom_stk_at <= dom_run;
    if (!rst_n) dom_stk_at <= -1;
    if (!rst_n) seq_at <= -1;
    else if (dut.reg_evt_rx_dom_seq8 && seq_at < 0) seq_at <= del_dom;
    if (sample && rst_n) begin
      st_at[bitno[15:0]] <= dut.reg_fsm_bsp_current_state;
      if (inj_now) n_inj <= n_inj + 1;
      if (!can_tx) n_dutdom <= n_dutdom + 1;
      if (dut.reg_fsm_bsp_current_state != ST_INTEG) n_notinteg <= n_notinteg + 1;
      if (bitno == sb) ts_sof <= cnt;
      dom_run <= sample_val ? 0 : dom_run + 1;
      del_dom <= (dut.reg_fsm_bsp_current_state != ST_ERR_DEL || sample_val) ? 0 : del_dom + 1;
      if (dut.reg_fsm_bsp_current_state == ST_BUS_OFF && !init) begin
        n_bo <= n_bo + 1;
        if (!bus_integ || !hs_en) n_bo_bad <= n_bo_bad + 1;
      end
      if (dut.w_frame_step && dut.reg_tx_role) begin
        if (dut.reg_fsm_bsp_current_state == ST_RTR1) rtr_tmp <= dut.w_rx_bit;
        if (dut.reg_fsm_bsp_current_state == ST_IDE && !dut.w_rx_bit && rtr_tmp) n_remote_tx <= n_remote_tx + 1;
        if (dut.reg_fsm_bsp_current_state == ST_DLC) dlc_sh <= {dlc_sh[2:0], dut.w_rx_bit};
      end
    end
    if (inj_mode == 0) n_inj <= 0;
  end

  // ---- helpers ----
  int errors = 0;
  task automatic report(input string name, input logic pass, input string detail);
    $display("%s %s %s", pass ? "PASS" : "FAIL", name, detail);
    if (!pass) errors++;
  endtask

  task automatic restart(input logic tv = 1'b1);
    rst_n = 0;
    passive = 0; init = 0; fdoe = 1; brse = 0; ovl_en = 0; rx_full = 0; silent = 0; mon = 0; tvalid = tv; bus_off = 0;
    dom_lim = 8'hFF; txsync = 0; inj_mode = 0; inj_ovlrec = 0; ack_en = 0; sbase = 1 << 30; snb = 0;
    acc_target = acc_cnt;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (BIT_CLKS * 14) @(posedge clk);
    while (c != BIT_CLKS - 1) @(posedge clk);
    @(posedge clk);
  endtask

  task automatic wait_bits(input int n);
    int b0;
    b0 = bitno;
    while (bitno < b0 + n) @(posedge clk);
  endtask

  task automatic load(input string w);
    snb = w.len();
    for (int i = 0; i < snb; i++) sbuf[i] = (w.getc(i) == "1");
  endtask

  task automatic frame_cc(input logic [10:0] id, input logic rtr);
    tx_frame = '0;
    tx_frame[28:18] = id; tx_frame[29] = rtr; tx_frame[51:48] = 4'd1; tx_frame[135:128] = 8'h3C;
  endtask

  task automatic offer();
    acc_target = acc_cnt + 1;
  endtask

  // length of the run of state st that starts at bit b (st_at), and the bit after it
  task automatic run_len(input int b, input logic [4:0] st, output int len, output int nb);
    len = 0; nb = b;
    while (nb < b + 200 && st_at[nb[15:0]] == st) begin len++; nb++; end
  endtask
  function automatic int find_state(input int b0, input int b1, input logic [4:0] st);
    for (int b = b0; b < b1; b++) if (st_at[b[15:0]] == st) return b;
    return -1;
  endfunction

  // ---- cases ----
  // BUG-103 (REQ-TS-002, DEC-068): the Rx element of a frame received after a lost arbitration carries the
  // counter value of that frame's SOF sample
  task automatic c_ts_arbloss();
    int rx0;
    restart();
    txsync = 1; load(W_CC); frame_cc(11'h124, 1'b0); offer();
    rx0 = n_rxv;
    wait_bits(W_CC.len() + 30);
    report("BUG-103 ts_arbloss", (n_rxv - rx0 == 1) && (rx_snap[28:18] == 11'h123) && (rx_snap[95:64] == ts_sof),
           $sformatf("stored=%0d id=%03h rx timestamp=%0d, counter at the SOF sample=%0d", n_rxv - rx0, rx_snap[28:18],
                     rx_snap[95:64], ts_sof));
  endtask

  // error frame, then a dominant bit in intermission bit 1: overload flag 6, overload delimiter 8 recessive
  // (BUG-104, ISO 6.6.6/6.6.7), then an intermission of 3 bits (BUG-105)
  task automatic c_ovl_after_err();
    int b0, bo, l_ovl, l_del, l_int, nb;
    restart();
    b0 = bitno;
    load({"0000000000000", "11111111111111111111111111111111111111111111111111"}); sbase = bitno + 1;
    inj_mode = 1;
    wait_bits(70);
    bo = find_state(b0, b0 + 70, ST_OVL);
    run_len(bo, ST_OVL, l_ovl, nb);
    run_len(nb, ST_ERR_DEL, l_del, nb);
    run_len(nb, ST_INTERM, l_int, nb);
    report("BUG-104 ovl_delim_after_err", (bo > 0) && (l_ovl == 6) && (l_del == 8),
           $sformatf("overload flag %0d bits (6), overload delimiter %0d bits (expected 8)", l_ovl, l_del));
    report("BUG-105 interm_after_ovl_err", (bo > 0) && (l_int == 3) && (st_at[nb[15:0]] == ST_IDLE),
           $sformatf("intermission after the overload frame %0d bits (expected 3), then state %0d (1 = IDLE)", l_int, st_at[nb[15:0]]));
  endtask

  // good frame, then a dominant bit in intermission bit 1 (mode 1) or bit 2 (mode 2): the following
  // intermission has 3 bits (BUG-105, ISO 6.6.7 / REQ-FUNC-018)
  task automatic c_interm_after_ovl(input int mode);
    int b0, bo, l_ovl, l_del, l_int, nb, rx0;
    restart();
    b0 = bitno; rx0 = n_rxv;
    load(W_CC); sbase = bitno + 1;
    inj_mode = mode;
    wait_bits(W_CC.len() + 40);
    bo = find_state(b0, b0 + W_CC.len() + 40, ST_OVL);
    run_len(bo, ST_OVL, l_ovl, nb);
    run_len(nb, ST_ERR_DEL, l_del, nb);
    run_len(nb, ST_INTERM, l_int, nb);
    report($sformatf("BUG-105 interm_after_ovl_bit%0d", mode), (n_rxv - rx0 == 1) && (bo > 0) && (l_del == 8) && (l_int == 3),
           $sformatf("stored=%0d overload delimiter %0d bits (8), intermission after it %0d bits (expected 3)", n_rxv - rx0, l_del, l_int));
  endtask

  // ISO FD frame with a dominant ACK slot and ACK delimiter, then a frame whose SOF is the first bit after
  // the intermission (BUG-106, REQ-FUNC-001/013/022, ISO 6.6.7.3, 6.6.8)
  task automatic c_sof_after_ack2();
    string w;
    int n, rx0;
    restart();
    w = W_FD; n = w.len();
    w.putc(n - 9, "0"); w.putc(n - 8, "0");
    w = {w, "111", W_CC2};
    load(w); sbase = bitno + 1; rx0 = n_rxv;
    wait_bits(w.len() + 30);
    report("BUG-106 sof_after_ack2", (n_rxv - rx0 == 2) && (rx_snap[28:18] == 11'h2B5),
           $sformatf("frames stored=%0d (expected 2), last id=%03h (expected 2B5)", n_rxv - rx0, rx_snap[28:18]));
  endtask

  // Classic remote frame received: successful reception decrements REC whatever PARA_CANFD_RTR_EN is
  // (BUG-107, ISO 8.1.4 rule 7); stored only when RTR_EN = 1 (REQ-FUNC-002)
  task automatic c_rtr_rx();
    int rx0, rs0;
    restart();
    load(W_RTR); sbase = bitno + 1; rx0 = n_rxv; rs0 = n_rxs;
    wait_bits(W_RTR.len() + 30);
    report($sformatf("BUG-107 rtr_rx_success RTR_EN=%0d", RTR_EN), (n_rxs - rs0 == 1) && (n_rxv - rx0 == ((RTR_EN == 1) ? 1 : 0)),
           $sformatf("rx_success=%0d (expected 1) stored=%0d (expected %0d)", n_rxs - rs0, n_rxv - rx0, (RTR_EN == 1) ? 1 : 0));
  endtask

  // error-passive receiver: passive error flag, then an overload flag (always dominant) during which the
  // bus reads recessive: bit errors of the overload flag are counted (BUG-108, BUG-115, ISO 8.1.4)
  task automatic c_ovl_bit_err_passive();
    int r0;
    restart();
    passive = 1;
    load({"0000000000000", "11111111111111111111111111111111111111111111111111"}); sbase = bitno + 1;
    inj_mode = 1; inj_ovlrec = 1; r0 = n_rbef;
    wait_bits(60);
    report("BUG-108/BUG-115 ovl_bit_err_passive", (n_rbef - r0 >= 1),
           $sformatf("bit-error-in-flag events during the overload flag=%0d (expected >= 1), overload entered=%0d", n_rbef - r0, n_inj));
  endtask

  // FD-flagged element with fdoe = 0 is sent as a Classic frame with a DLC code <= 8 (BUG-109, REQ-FUNC-001)
  task automatic c_dlc_fd_off();
    restart();
    fdoe = 0; ack_en = 1;
    tx_frame = '0; tx_frame[28:18] = 11'h123; tx_frame[53] = 1'b1; tx_frame[51:48] = 4'd12;
    for (int k = 0; k < 12; k++) tx_frame[128 + 8 * k +: 8] = 8'(8'h11 * k);
    offer();
    wait_bits(160);
    report("BUG-109 dlc_fd_off", (dlc_sh <= 4'd8), $sformatf("DLC on the wire=%0d (expected <= 8)", dlc_sh));
  endtask

  // receiver CRC error: the first error of the frame sets the error start with code 6 (BUG-110, REQ-ERR-004)
  task automatic c_rx_crc_lec();
    int e0;
    restart();
    load(W_CCCRC); sbase = bitno + 1; e0 = n_errs;
    wait_bits(W_CCCRC.len() + 30);
    report("BUG-110 rx_crc_lec", (n_errs - e0 >= 1) && (last_code == 3'd6),
           $sformatf("error starts=%0d (expected >= 1) last code=%0d (expected 6 = CRC)", n_errs - e0, last_code));
  endtask

  // FD frame with BRS = 1 and ESI = 1: cfd_sts.rbrs / resi show the received frame (BUG-113), and the stored
  // BRS flag is the received bit whatever cfd_ctrl.brse is (BUG-121)
  task automatic c_brs_esi(input logic b);
    int rx0;
    restart();
    brse = b;
    load(W_FDBE); sbase = bitno + 1; rx0 = n_rxv;
    wait_bits(W_FDBE.len() + 20);
    if (b)
      report("BUG-113 sts_rbrs_resi", (n_rxv - rx0 == 1) && sts_rbrs && sts_resi,
             $sformatf("stored=%0d cfd_sts.rbrs=%0d resi=%0d (expected 1 1)", n_rxv - rx0, sts_rbrs, sts_resi));
    else
      report("BUG-121 rx_brs_brse0", (n_rxv - rx0 == 1) && rx_snap[32+20],
             $sformatf("stored=%0d stored BRS=%0d (expected 1, the received bit)", n_rxv - rx0, rx_snap[32+20]));
  endtask

  // a receiver requests an overload; another node's overload flag starts one bit later, so the first
  // delimiter bit is dominant: rule 2 of ISO 8.1.4 names the error flag only, REC does not change (BUG-114)
  task automatic c_ovl_dom_after();
    int d0, rx0;
    restart();
    ovl_en = 1; rx_full = 1;
    load({W_CC, "1000000", "111111111111111111111"}); sbase = bitno + 1; d0 = n_daf; rx0 = n_rxv;
    wait_bits(W_CC.len() + 40);
    report("BUG-114 ovl_dom_after", (n_daf - d0 == 0) && (n_rxv - rx0 == 1),
           $sformatf("dominant-after-flag events=%0d (expected 0), stored=%0d", n_daf - d0, n_rxv - rx0));
  endtask

  // passive transmitter ACK error, INIT set during the flag: the pending exception decision is dropped; a
  // later receive error adds nothing to TEC (BUG-116)
  task automatic c_passive_ack_init();
    int t0, g;
    restart();
    passive = 1;
    frame_cc(11'h123, 1'b0); offer();
    g = 0;
    while (dut.reg_fsm_bsp_current_state != ST_ERR_FLAG && g < 200 * BIT_CLKS) begin @(posedge clk); g++; end
    wait_bits(2);
    init = 1; wait_bits(3); init = 0;
    wait_bits(16);                                   // re-integration (11 recessive bits)
    t0 = n_tec;
    load({"0000000000000", "11111111111111111111111111111111111111111111111111"}); sbase = bitno + 1;
    wait_bits(50);
    report("BUG-116 passive_ack_init", (g < 200 * BIT_CLKS) && (n_tec - t0 == 0),
           $sformatf("ACK-error flag reached=%0d, TEC events after INIT release=%0d (expected 0)", g < 200 * BIT_CLKS, n_tec - t0));
  endtask

  // rejected timing tuple after INIT: the node stays off the bus (no ACK, no flag) (BUG-117, REQ-ERR-005)
  task automatic c_cfg_invalid();
    int d0, s0;
    restart(1'b0);
    wait_bits(4);
    load(W_CC); sbase = bitno + 1; d0 = n_dutdom; s0 = n_notinteg;
    wait_bits(W_CC.len() + 20);
    report("BUG-117 cfg_invalid_silent", (n_dutdom - d0 == 0) && (n_notinteg - s0 == 0),
           $sformatf("dominant bits driven=%0d (expected 0), samples outside INTEG=%0d (expected 0)", n_dutdom - d0, n_notinteg - s0));
  endtask

  // silent node (sleep, wake pending, restart) does not count bit errors of its suppressed flag (BUG-118)
  task automatic c_silent_flag();
    int r0;
    restart();
    silent = 1;
    load({"0000001", "11111111111111111111111111111111111111111111111111"}); sbase = bitno + 1; r0 = n_rbef;
    wait_bits(40);
    report("BUG-118 silent_flag", (n_rbef - r0 == 0),
           $sformatf("bit-error-in-flag events=%0d (expected 0)", n_rbef - r0));
  endtask

  // Bus monitoring mode: the flag is rerouted internally (ISO 11898-1 6.6.20, DEC-139), so the MAC reads its
  // own dominant flag bits and the recessive bus is no bit error of the flag (new BUG-126, REQ-FUNC-019)
  task automatic c_mon_flag();
    int r0;
    restart();
    mon = 1;
    load({"0000001", "11111111111111111111111111111111111111111111111111"}); sbase = bitno + 1; r0 = n_rbef;
    wait_bits(40);
    report("BUG-126 mon_flag", (n_rbef - r0 == 0),
           $sformatf("bit-error-in-flag events=%0d (expected 0)", n_rbef - r0));
  endtask

  // Rule 6 (REF-007 8.1.4, HDS 10.8.3): the dominant-sequence event of an error delimiter comes after the 8th
  // dominant bit of that delimiter. A form error in an earlier delimiter must not shorten it (new BUG-125).
  task automatic c_del_dom_stale();
    restart();
    load({"0000001", "11111111111111111111111111111111111111111111111111"}); sbase = bitno + 1;
    while (dut.reg_fsm_bsp_current_state != ST_ERR_DEL) @(posedge clk);
    wait_bits(1);                        // first delimiter bit sampled recessive
    @(posedge clk iff c == 5); del_force = 1;   // a dominant delimiter bit: form error
    while (dut.reg_fsm_bsp_current_state != ST_ERR_FLAG) @(posedge clk);
    wait_bits(30);                       // the bus stays dominant after the new error flag
    del_force = 0;
    wait_bits(30);
    report("BUG-125 del_dom_stale", (seq_at == 8),
           $sformatf("rule-6 event after %0d dominant delimiter samples (expected 8)", seq_at));
  endtask

  // Control of BUG-125: the bus stays dominant after the first error flag, no earlier form error
  task automatic c_del_dom_control();
    restart();
    load({"0000001", "11111111111111111111111111111111111111111111111111"}); sbase = bitno + 1;
    while (dut.reg_fsm_bsp_current_state != ST_ERR_FLAG) @(posedge clk);
    del_force = 1;
    wait_bits(30);
    del_force = 0;
    wait_bits(30);
    report("BUG-125 del_dom_control", (seq_at == 8),
           $sformatf("rule-6 event after %0d dominant delimiter samples (expected 8)", seq_at));
  endtask

  // PARA_CANFD_RTR_EN = 0: no remote frame is transmitted (BUG-119, REQ-FUNC-002); RTR_EN = 1 control
  task automatic c_rtr_tx();
    int r0;
    restart();
    ack_en = 1; r0 = n_remote_tx;
    frame_cc(11'h123, 1'b1); offer();
    wait_bits(120);
    report($sformatf("BUG-119 rtr_tx RTR_EN=%0d", RTR_EN), (n_remote_tx - r0 == ((RTR_EN == 1) ? 1 : 0)),
           $sformatf("remote frames sent=%0d (expected %0d)", n_remote_tx - r0, (RTR_EN == 1) ? 1 : 0));
  endtask

  // dom_stk is raised when the dominant run exceeds dom_lim, at the (dom_lim + 1)-th dominant sample
  // (BUG-122, REQ-ERR-008, HDS 10.8.6)
  task automatic c_dom_stk(input logic [7:0] lim);
    string w;
    restart();
    dom_lim = lim;
    w = "";
    for (int i = 0; i < 40; i++) w = {w, "0"};
    load(w); sbase = bitno + 1;
    wait_bits(50);
    report($sformatf("BUG-122 dom_stk lim=%0d", lim), (dom_stk_at == int'(lim) + 1),
           $sformatf("dom_stk raised at dominant sample %0d (expected %0d)", dom_stk_at, int'(lim) + 1));
  endtask

  // bus-off recovery (BUS_OFF, INIT = 0) is bus integration for the BTL: filter and hard sync (BUG-102,
  // REQ-BTL-004, REQ-BTL-010, HDS 14.2 i_bus_integrating)
  task automatic c_busoff_integ();
    int n0, b0;
    restart();
    bus_off = 1;
    n0 = n_bo; b0 = n_bo_bad;
    wait_bits(20);
    report("BUG-102 busoff_integ", (n_bo - n0 > 0) && (n_bo_bad - b0 == 0),
           $sformatf("recovery samples=%0d, samples with bus_integrating or hard_sync_en low=%0d (expected 0)", n_bo - n0, n_bo_bad - b0));
  endtask

  initial begin
    string cs;
    if (!$value$plusargs("CASE=%s", cs)) cs = "all";
    if (cs == "all" || cs == "ts_arbloss")      c_ts_arbloss();
    if (cs == "all" || cs == "ovl_after_err")   c_ovl_after_err();
    if (cs == "all" || cs == "interm_after_ovl") begin c_interm_after_ovl(1); c_interm_after_ovl(2); end
    if (cs == "all" || cs == "sof_after_ack2")  c_sof_after_ack2();
    if (cs == "all" || cs == "rtr_rx")          c_rtr_rx();
    if (cs == "all" || cs == "ovl_bit_err")     c_ovl_bit_err_passive();
    if (cs == "all" || cs == "dlc_fd_off")      c_dlc_fd_off();
    if (cs == "all" || cs == "rx_crc_lec")      c_rx_crc_lec();
    if (cs == "all" || cs == "sts_rbrs_resi")   c_brs_esi(1'b1);
    if (cs == "all" || cs == "rx_brs_brse0")    c_brs_esi(1'b0);
    if (cs == "all" || cs == "ovl_dom_after")   c_ovl_dom_after();
    if (cs == "all" || cs == "passive_ack_init") c_passive_ack_init();
    if (cs == "all" || cs == "cfg_invalid")     c_cfg_invalid();
    if (cs == "all" || cs == "silent_flag")     c_silent_flag();
    if (cs == "all" || cs == "mon_flag")        c_mon_flag();
    if (cs == "all" || cs == "del_dom_stale")   begin c_del_dom_control(); c_del_dom_stale(); end
    if (cs == "all" || cs == "rtr_tx")          c_rtr_tx();
    if (cs == "all" || cs == "dom_stk")         begin c_dom_stk(8'd16); c_dom_stk(8'd20); end
    if (cs == "all" || cs == "busoff_integ")    c_busoff_integ();
    $display("TB %s RTR_EN=%0d CASE=%s (%0d failures)", errors == 0 ? "PASS" : "FAIL", RTR_EN, cs, errors);
    $finish;
  end
  initial begin #400000000; $display("TB FAIL watchdog"); $finish; end
endmodule

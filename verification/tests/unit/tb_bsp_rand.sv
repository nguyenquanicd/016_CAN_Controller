`timescale 1ns/1ps
// Combined constrained-random campaign of m_canfd_bsp (verification plan: t_bsp_rand_rx, t_bsp_rand_tx, t_bsp_stress).
// Cases come from can_frame_model.py randvectors (+VECTORS=<file>), written from ISO 11898-1:2024:
//   R  a frame is played on the bus with at most one corrupted bit. The region of the bit decides if the frame may
//      be stored: 0 = must not be stored, 1 = must be stored with the fields of the vector, 2 = either (ISO FD
//      second ACK bit). ISO 6.6.21.2, 6.6.11.5, 6.6.11.6.
//   T  the DUT sends a frame against an ACK pattern and at most one forced bit. Result class: 0 = success,
//      1 = error, 2 = arbitration lost (ISO 6.6.17.4, 6.6.21.2 a, 6.6.11.6).
//   S  stress: random control inputs, random frames and noise; the checks are the drive invariants of ISO 6.6.19
//      (restricted operation), 6.6.20 (bus monitoring), 8.1.4.4 (bus-off) and the return to idle.
module tb_bsp_rand;
  parameter int DATA_MAX = 64;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + DATA_MAX / 4);
  localparam logic [4:0] ST_IDLE = 5'd1, ST_SOF = 5'd2, ST_CRC_DEL = 5'd19, ST_ACK = 5'd21;
  localparam int MAXW = 4000;

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  // controls and strobes
  logic c_init = 0, c_fdoe = 1, c_brse = 1, c_niso = 0, c_pxd = 0, c_mon = 0, c_rest = 0, c_lbki = 0, c_lbke = 0, c_dar = 0;
  logic c_tdc = 0, c_ovl = 0, c_silent = 0, c_busoff = 0, c_full = 0, c_permit = 1, c_passive = 0, c_dphase = 0;
  logic c_tdcact = 0, c_tdcerr = 0, c_syncedge = 0, c_tcfg = 1, c_fix = 0, c_cdc = 1;
  logic [7:0] c_domlim = 8'hFF;
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic tx_frame_valid = 0;
  logic [W-1:0] tx_frame = '0;
  logic tt_valid = 0, trig_valid = 0;
  logic [W-1:0] tt_frame = '0;
  logic [5:0] trig_buf = 0;
  logic [31:0] trig_seq = 0, win_seq = 0;
  logic can_tx, frame_ready, res_valid, res_ok, res_err, res_arb, res_cancel, rx_valid, err_start;
  logic [W-1:0] rx_frame;
  logic [2:0] err_code;

  m_canfd_bsp #(.PARA_CANFD_DATA_MAX(DATA_MAX)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(c_cdc),
    .i_cfd_ctrl_init(c_init), .i_cfd_ctrl_fdoe(c_fdoe), .i_cfd_ctrl_brse(c_brse), .i_cfd_ctrl_niso(c_niso),
    .i_cfd_ctrl_pxd(c_pxd), .i_cfd_ctrl_mon(c_mon), .i_pwr_silent(c_silent), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1), .i_cfd_ctrl_rest(c_rest),
    .i_cfd_ctrl_lbk_int(c_lbki), .i_cfd_ctrl_lbk_ext(c_lbke), .i_cfd_ctrl_dar(c_dar), .i_cfd_ctrl_tdc_ena(c_tdc),
    .i_cfd_ctrl_ovl_en(c_ovl), .i_cfd_dom_cfg_dom_lim(c_domlim), .i_tx_permit(c_permit), .i_rx_frame_full_can(c_full),
    .i_tx_timestamp_can(32'h1234_5678), .i_rx_timestamp_can(32'h8765_4321), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(c_passive), .i_bus_off(c_busoff),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(c_syncedge), .i_tx_point(tx_point),
    .i_data_phase(c_dphase), .i_timing_cfg_valid(c_tcfg), .i_btl_cfg_fix_event(c_fix),
    .i_tdc_active(c_tdcact), .i_tdc_bit_err(c_tdcerr),
    .i_tx_frame_valid_can(tx_frame_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(trig_valid), .i_tx_trigger_buf_can(trig_buf),
    .i_tx_trigger_window_seq_can(trig_seq), .i_tt_window_seq_can(win_seq),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(tt_valid), .i_tt_ref_frame_can(tt_frame),
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame),
    .o_can_tx(can_tx), .o_tx_result_valid(res_valid), .o_tx_result_success(res_ok), .o_tx_result_err(res_err),
    .o_tx_result_arb_lost(res_arb), .o_tx_result_cancel(res_cancel), .o_err_start(err_start), .o_err_code(err_code));

  // ---- bit clock and bus ----
  int c = 0, bitno = 0;
  logic sbuf [0:MAXW-1];
  int sbase = 1 << 30, snb = 0;
  logic stim, bus, noise_dom;
  int flip_rel = -1;                   // bit of the frame (SOF = 0) at which the bus level is inverted
  int sof_bit = -1;
  int k = -1;                          // bit counted from the CRC delimiter, for the ACK pattern
  logic [7:0] ack_mask = 8'h02;
  logic ack_en = 0;
  logic ackdrive, flipnow;
  int noise_from = -1, noise_to = -1;
  assign stim = (bitno >= sbase && bitno < sbase + snb) ? sbuf[bitno - sbase] : 1'b1;
  assign ackdrive = ack_en && (k >= 0 && k < 8) ? ack_mask[k] : 1'b0;
  assign flipnow = (flip_rel >= 0) && (sof_bit >= 0) && (bitno == sof_bit + flip_rel);
  assign noise_dom = (bitno >= noise_from && bitno < noise_to);
  assign bus = ((can_tx ^ flipnow) & stim & ~ackdrive & ~noise_dom);

  always @(posedge clk) begin
    tx_point <= 1'b0; sample <= 1'b0;
    rx_sync <= bus;
    if (!rst_n) begin
      c <= 0; bitno <= 0; k <= -1;
    end else begin
      c <= (c == BIT_CLKS - 1) ? 0 : c + 1;
      if (c == BIT_CLKS - 1) begin
        tx_point <= 1'b1; bitno <= bitno + 1;
        if (dut.reg_fsm_bsp_current_state == ST_CRC_DEL) k <= 0;
        else if (dut.reg_fsm_bsp_current_state == ST_SOF) k <= -1;
        else if (k >= 0) k <= k + 1;
      end
      if (c == 4) begin sample <= 1'b1; sample_val <= bus; end
    end
  end

  // ---- observations ----
  int nrx, nok, nerr, narb, first_res, n_err_start;
  logic [W-1:0] rx_snap;
  logic [4:0] st_prev = '0;
  always @(posedge clk) if ($test$plusargs("DBG") && rst_n && dut.reg_fsm_bsp_current_state !== st_prev)
    $display("  t=%0t bit=%0d state %0d -> %0d idx=%0d can_tx=%b bus=%b", $time, bitno, st_prev, dut.reg_fsm_bsp_current_state, dut.reg_field_idx, can_tx, bus);
  always @(posedge clk) if ($test$plusargs("DBG2") && sample && rst_n)
    $display("  smp bit=%0d bus=%b state=%0d idx=%0d rxbit=%b valid=%b dynstuff=%b stuferr=%b form=%b crcbad=%b", bitno, sample_val, dut.reg_fsm_bsp_current_state, dut.reg_field_idx, dut.w_rx_bit, dut.w_rx_bit_valid, dut.w_rx_dyn_stuff, dut.w_rx_stuff_err, dut.w_form_err, dut.reg_crc_bad);
  always @(posedge clk) begin
    st_prev <= dut.reg_fsm_bsp_current_state;
    if (rx_valid) begin nrx <= nrx + 1; rx_snap <= rx_frame; end
    if (res_valid && res_ok) begin nok <= nok + 1; if (first_res == 0) first_res <= 1; end
    if (res_valid && res_err) begin nerr <= nerr + 1; if (first_res == 0) first_res <= 2; end
    if (res_valid && res_arb) begin narb <= narb + 1; if (first_res == 0) first_res <= 3; end
    if (err_start) n_err_start <= n_err_start + 1;
    if (rst_n && dut.reg_fsm_bsp_current_state == ST_SOF && st_prev != ST_SOF) sof_bit <= bitno;
  end

  // ---- drive invariants (stress) ----
  int stable = 0, viol = 0;
  logic [15:0] ctl_prev = '0;
  logic [15:0] ctl_now;
  assign ctl_now = {c_init, c_mon, c_rest, c_silent, c_busoff, c_cdc, c_lbki, c_lbke, 8'd0};
  always @(posedge clk) if (rst_n && c == 4) begin
    if (ctl_now != ctl_prev) stable <= 0; else stable <= stable + 1;
    ctl_prev <= ctl_now;
    if (stable >= 4) begin
      if ((c_init || c_mon || c_silent || c_busoff || !c_cdc) && !can_tx && !c_lbki) begin
        viol <= viol + 1;
        if (viol < 6) $display("  viol drive init=%b mon=%b silent=%b busoff=%b cdc=%b state=%0d stable=%0d t=%0t", c_init, c_mon, c_silent, c_busoff, c_cdc, dut.reg_fsm_bsp_current_state, stable, $time);
      end
      if (c_rest && !can_tx && dut.reg_fsm_bsp_current_state != ST_ACK) begin
        viol <= viol + 1;
        if (viol < 6) $display("  viol rest state=%0d t=%0t", dut.reg_fsm_bsp_current_state, $time);
      end
    end
  end

  // ---- random numbers ----
  int unsigned rs = 32'h1;
  function automatic int unsigned rnd();
    rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5;
    return rs;
  endfunction
  function automatic logic pct(input int p);
    return (rnd() % 100) < p;
  endfunction

  // ---- helpers ----
  int errors = 0, ncase = 0;
  task automatic report(input string name, input logic pass, input string detail);
    ncase++;
    if (!pass && !$test$plusargs("COVONLY")) begin errors++; $display("FAIL %s %s", name, detail); end
  endtask

  function automatic logic [7:0] hexbyte(input string s, input int kk);
    logic [7:0] v; byte ch; v = 0;
    for (int j = 0; j < 2; j++) begin
      ch = s.getc(2 * kk + j);
      v = v << 4;
      if (ch >= "0" && ch <= "9") v = v | (ch - "0");
      else v = v | (ch - "a" + 10);
    end
    return v;
  endfunction

  task automatic defaults();
    c_init = 0; c_fdoe = 1; c_brse = 1; c_niso = 0; c_pxd = 0; c_mon = 0; c_rest = 0; c_lbki = 0; c_lbke = 0; c_dar = 0;
    c_tdc = 0; c_ovl = 0; c_silent = 0; c_busoff = 0; c_full = 0; c_permit = 1; c_passive = 0; c_dphase = 0;
    c_tdcact = 0; c_tdcerr = 0; c_syncedge = 0; c_tcfg = 1; c_fix = 0; c_cdc = 1; c_domlim = 8'hFF;
    tt_valid = 0; trig_valid = 0; ack_en = 0; ack_mask = 8'h02; flip_rel = -1; noise_from = -1; noise_to = -1;
  endtask

  task automatic restart();
    rst_n = 0; defaults(); tx_frame_valid = 0; sbase = 1 << 30; snb = 0;
    nrx = 0; nok = 0; nerr = 0; narb = 0; first_res = 0; n_err_start = 0; sof_bit = -1; viol = 0;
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

  task automatic load_frame(input int fd_f, input int ext, input logic [31:0] idb, input int rtr, input int dlc,
                            input int brs, input string data);
    int nb;
    tx_frame = '0;
    tx_frame[30:0] = {ext[0], rtr[0], idb[28:0]};
    tx_frame[53] = fd_f[0]; tx_frame[52] = brs[0]; tx_frame[51:48] = dlc[3:0];
    nb = (data == "-") ? 0 : data.len() / 2;
    for (int b = 0; b < nb && b < DATA_MAX; b++) tx_frame[128 + 8*b +: 8] = hexbyte(data, b);
  endtask

  // ---- R case ----
  task automatic run_r(input string name, input int expv, input int fd_f, input int ext, input logic [31:0] idb,
                       input int rtr, input int dlc, input int brs, input string data, input string w);
    logic ok;
    int nbytes;
    restart();
    snb = w.len();
    for (int i = 0; i < snb && i < MAXW; i++) sbuf[i] = (w.getc(i) == "1");
    sbase = bitno + 1;
    wait_bits(snb + 30);
    ok = 1;
    if (expv == 1) begin
      nbytes = (data == "-") ? 0 : data.len() / 2;
      ok = (nrx == 1) && (rx_snap[28:0] === idb[28:0]) && (rx_snap[30] === ext[0]) && (rx_snap[32+21] === fd_f[0]) &&
           (rx_snap[32+19:32+16] === dlc[3:0]);
      if (!fd_f) ok = ok && (rx_snap[29] === rtr[0]);
      for (int b = 0; b < nbytes; b++) if (rx_snap[128 + 8*b +: 8] !== hexbyte(data, b)) ok = 0;
    end else if (expv == 0) begin
      ok = (nrx == 0);
    end
    report({"R ", name}, ok, $sformatf("expect=%0d stored=%0d fd=%0d ext=%0d dlc=%0d err_start=%0d", expv, nrx, fd_f, ext, dlc, n_err_start));
  endtask

  // ---- T case ----
  task automatic run_t(input string name, input int expv, input int fd_f, input int ext, input logic [31:0] idb,
                       input int rtr, input int dlc, input int brs, input int niso, input string data,
                       input int amask, input int flip);
    int waited, want;
    restart();
    c_niso = niso[0];
    ack_en = 1; ack_mask = amask[7:0];
    load_frame(fd_f, ext, idb, rtr, dlc, brs, data);
    tx_frame_valid = 1;
    while (!frame_ready) @(posedge clk);
    @(posedge clk);
    tx_frame_valid = 0;
    flip_rel = flip;
    waited = 0;
    while (first_res == 0 && waited < 1400) begin wait_bits(1); waited++; end
    wait_bits(30);
    want = expv;
    report({"T ", name}, (first_res == want + 1), $sformatf("expect=%0d (0 ok,1 err,2 arb) got first_res=%0d fd=%0d ext=%0d niso=%0d rtr=%0d dlc=%0d ack=%b flip=%0d",
           expv, first_res, fd_f, ext, niso, rtr, dlc, amask[7:0], flip));
  endtask

  // ---- S case ----
  string rxw [0:63];
  int nrxw = 0;
  // Input legality (specification): the protocol configuration (REQ-SAFE-003) and the mode and readiness inputs
  // (monitor, restricted, loop-back, sleep with Tx permission removed (REQ-PWR-001), bus-off, clock readiness)
  // change only while INIT is set; the other run-time inputs change at any time.
  task automatic randomize_controls();
    if (pct(35)) begin
      c_init = 1;
      wait_bits(3);
      c_fdoe = pct(90); c_brse = pct(70); c_niso = pct(20); c_pxd = pct(10); c_tdc = pct(50);
      c_lbki = pct(8); c_lbke = pct(6); c_mon = pct(8); c_rest = pct(8);
      c_silent = pct(5); c_busoff = pct(5); c_cdc = pct(95);
      c_permit = c_silent ? 1'b0 : pct(90);
      wait_bits(2);
    end
    c_dar = pct(10); c_ovl = pct(20); c_init = pct(3); c_full = pct(15); c_passive = pct(25);
    c_dphase = pct(5); c_tdcact = pct(5); c_tdcerr = pct(3); c_syncedge = pct(10); c_tcfg = pct(95); c_fix = pct(3);
    case (rnd() % 4) 0: c_domlim = 8'd0; 1: c_domlim = 8'd16; 2: c_domlim = 8'd20; default: c_domlim = 8'hFF; endcase
    tt_valid = pct(5); trig_valid = pct(15); trig_buf = rnd() % 64; trig_seq = rnd() % 3; win_seq = rnd() % 3;
  endtask

  task automatic run_s(input string name, input int unsigned seed);
    int it, a, nn, i, b;
    logic [31:0] r1, r2, r3, r4;
    string ww;
    rs = seed;
    restart();
    for (it = 0; it < 40; it++) begin
      randomize_controls();
      // frames to send: normal or time-triggered reference
      tx_frame = '0;
      r1 = rnd(); r2 = rnd(); r3 = rnd(); r4 = rnd();
      tx_frame[30:0] = {r1[0], r1[1], r2[28:0]};
      tx_frame[53] = r3[0]; tx_frame[52] = r3[1]; tx_frame[51:48] = r3[7:4];
      for (b = 0; b < 8 && b < DATA_MAX / 4; b++) tx_frame[128 + 32*b +: 32] = rnd();
      tt_frame = tx_frame; tt_frame[28:18] = r4[10:0];
      ack_en = pct(70); ack_mask = pct(80) ? 8'h02 : r4[23:16];
      a = rnd() % 10;
      if (a < 4 && nrxw > 0) begin                       // play a stored frame with random corruption
        ww = rxw[rnd() % nrxw];
        nn = ww.len();
        snb = nn;
        for (i = 0; i < nn && i < MAXW; i++) sbuf[i] = (ww.getc(i) == "1");
        if (pct(50)) sbuf[rnd() % nn] = pct(50);
        if (pct(25)) sbuf[rnd() % nn] = pct(50);
        sbase = bitno + 1 + (rnd() % 4);
        if (pct(20)) begin noise_from = sbase + (rnd() % nn); noise_to = noise_from + 1 + (rnd() % 14); end
        tx_frame_valid = pct(30);
        wait_bits(nn + 20 + (rnd() % 30));
      end else if (a < 8) begin                           // send a frame
        tx_frame_valid = 1;
        if (pct(20)) flip_rel = 3 + (rnd() % 60);
        wait_bits(60 + (rnd() % 260));
      end else begin                                      // idle or dominant bursts
        tx_frame_valid = pct(50);
        if (pct(50)) begin noise_from = bitno + 2; noise_to = noise_from + 1 + (rnd() % 30); end
        wait_bits(20 + (rnd() % 120));
      end
      tx_frame_valid = 0; flip_rel = -1; noise_from = -1; noise_to = -1; snb = 0; sbase = 1 << 30;
      if (pct(8)) begin rst_n = 0; repeat (3) @(posedge clk); rst_n = 1; end
    end
    // return to idle: controls normal, bus recessive
    c_init = 1; tx_frame_valid = 0; tt_valid = 0;
    wait_bits(3);
    defaults();
    tx_frame_valid = 0;
    // a frame that was accepted before the INIT window is sent once more (ACK pattern off: it ends with an error and
    // the buffer is released); the node must then settle in idle
    ack_en = 0;
    wait_bits(60);
    for (i = 0; i < 400 && dut.reg_fsm_bsp_current_state != ST_IDLE; i++) wait_bits(10);
    wait_bits(20);
    report({"S ", name}, (viol == 0) && (dut.reg_fsm_bsp_current_state == ST_IDLE),
           $sformatf("drive violations=%0d final state=%0d", viol, dut.reg_fsm_bsp_current_state));
  endtask

  initial begin
    string vecfile, kind, name, data, w, only;
    int f, n, expv, fd_f, ext, rtr, dlc, brs, niso, amask, flip;
    int unsigned seed;
    logic [31:0] idb;
    if (!$value$plusargs("VECTORS=%s", vecfile)) vecfile = "rand_vectors.txt";
    f = $fopen(vecfile, "r");
    if (f == 0) begin $display("FAIL cannot open %s", vecfile); $finish; end
    // pass 1: collect receive wires for the stress frames
    while (!$feof(f)) begin
      n = $fscanf(f, "%s", kind);
      if (n != 1) break;
      if (kind == "R") begin
        n = $fscanf(f, "%s %d %d %d %h %d %d %d %s %s\n", name, expv, fd_f, ext, idb, rtr, dlc, brs, data, w);
        if (nrxw < 64 && expv == 1) begin rxw[nrxw] = w; nrxw++; end
      end else if (kind == "T") n = $fscanf(f, "%s %d %d %d %h %d %d %d %d %s %d %d\n", name, expv, fd_f, ext, idb, rtr, dlc, brs, niso, data, amask, flip);
      else n = $fscanf(f, "%s %d\n", name, seed);
    end
    $fclose(f);
    f = $fopen(vecfile, "r");
    while (!$feof(f)) begin
      n = $fscanf(f, "%s", kind);
      if (n != 1) break;
      if (kind == "R") begin
        n = $fscanf(f, "%s %d %d %d %h %d %d %d %s %s\n", name, expv, fd_f, ext, idb, rtr, dlc, brs, data, w);
        if (!$value$plusargs("ONLY=%s", only) || only == name) run_r(name, expv, fd_f, ext, idb, rtr, dlc, brs, data, w);
      end else if (kind == "T") begin
        n = $fscanf(f, "%s %d %d %d %h %d %d %d %d %s %d %d\n", name, expv, fd_f, ext, idb, rtr, dlc, brs, niso, data, amask, flip);
        if (!$value$plusargs("ONLY=%s", only) || only == name) run_t(name, expv, fd_f, ext, idb, rtr, dlc, brs, niso, data, amask, flip);
      end else begin
        n = $fscanf(f, "%s %d\n", name, seed);
        if (!$value$plusargs("ONLY=%s", only) || only == name) run_s(name, seed);
      end
    end
    $display("%s: %0d cases, %0d failures", errors == 0 ? "TB PASS" : "TB FAIL", ncase, errors);
    $finish;
  end
  initial begin #4000000000; $display("TB FAIL watchdog"); $finish; end
endmodule

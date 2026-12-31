`timescale 1ns/1ps
// Frame-level probes of m_canfd_bsp against ISO 11898-1:2024, written from the standard (review 2026-11-30).
// The testbench plays the bus; one bit lasts BIT_CLKS clocks, the sample point is at clock 4. +VECTORS=<file>
// holds the received frames (can_frame_model.py isovectors). Cases:
//   RX  rx_ok     a frame is received and stored without an error (6.6.11.2: a recessive RRS bit is accepted)
//   RX  rx_crc    CRC error of a Classic frame: an active node starts its error flag in the first EOF bit
//                 (6.6.21.3.1), an error-passive node sends no dominant bit (6.6.5.2)
//   TX  fdf       recessive FDF sent, dominant read: arbitration lost, no error (6.6.11.2 and HDS SYS-F-05)
//   TX  dombit    dominant bit sent in the identifier, recessive read: bit error (6.6.17.4)
//   SUSP gap      passive transmitter waits 8 bits more than an active one (6.6.7.1, 6.6.7.4)
//   SUSP sof      a dominant bit at bit 4 of the inter-frame space is a SOF for a passive transmitter (6.6.8)
//   BSP pend      a frame that waits at the BSP starts right after the intermission (6.6.7.3); the path through
//                 the Tx handler and the clock crossing is a system-level question (review S-2)
module tb_bsp_iso_rx;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + 64 / 4);
  localparam logic [4:0] ST_SOF = 5'd2, ST_ID_A = 5'd3, ST_FDF = 5'd8, ST_ACK = 5'd21, ST_EOF = 5'd23;

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic passive = 0;
  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic tx_frame_valid = 0;
  logic [W-1:0] tx_frame = '0;
  logic can_tx, frame_ready;
  logic res_valid, res_ok, res_err, res_arb;
  logic rx_valid;
  logic [W-1:0] rx_frame;
  logic err_start, dom_after_flag;
  logic [2:0] err_code;

  m_canfd_bsp dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b0), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_cfd_ctrl_rest(1'b0), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b0), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(1'b0),
    .i_cfd_dom_cfg_dom_lim(8'hFF), .i_tx_permit(1'b1), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(32'd0), .i_rx_timestamp_can(32'd0), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(passive), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_pwr_silent(1'b0), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1),
    .i_tx_point(tx_point), .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(tx_frame_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(1'b0), .i_tt_ref_frame_can('0),
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame),
    .o_can_tx(can_tx), .o_tx_result_valid(res_valid), .o_tx_result_success(res_ok),
    .o_tx_result_err(res_err), .o_tx_result_arb_lost(res_arb),
    .o_err_start(err_start), .o_err_code(err_code), .o_evt_rx_dom_after_flag(dom_after_flag));

  // ---- bit clock and bus ----
  int c = 0;
  int bitno = 0;
  int mode = 0;                       // 0 none, 1 FDF dominant, 2 identifier bit forced recessive, 3 ACK slot driven
  logic ack_en = 0;
  logic sbuf [0:4095];
  int sbase = 1 << 30, snb = 0;       // the other node's bits: bit k is on the bus at bit number sbase + k
  logic stim, force_dom, force_rec, bus;
  assign stim = (bitno >= sbase && bitno < sbase + snb) ? sbuf[bitno - sbase] : 1'b1;
  assign force_dom = (mode == 1 && dut.reg_fsm_bsp_current_state == ST_FDF) ||
                     (ack_en && dut.reg_fsm_bsp_current_state == ST_ACK && dut.reg_tx_role);
  assign force_rec = (mode == 2 && dut.reg_fsm_bsp_current_state == ST_ID_A && dut.reg_field_idx == 10'd1);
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

  // what the DUT drives in each bit (1 = dominant), recorded at the sample point
  logic dut_dom [0:4095];
  always @(posedge clk) if (rst_n && c == 4 && bitno < 4096) dut_dom[bitno] <= ~can_tx;

  // ---- sticky observations ----
  logic s_err;
  int nrx, nok, narb;
  int first_ev;                      // 1 arbitration lost first, 2 error first
  logic [2:0] s_code;
  logic [W-1:0] rx_snap;
  int n_daf;
  always @(posedge clk) begin
    if (rx_valid) begin nrx <= nrx + 1; rx_snap <= rx_frame; end
    if (dom_after_flag) n_daf <= n_daf + 1;
    if (res_valid && res_ok) nok <= nok + 1;
    if (res_valid && res_arb) begin narb <= narb + 1; if (first_ev == 0) first_ev <= 1; end
    if (err_start) begin s_err <= 1; s_code <= err_code; if (first_ev == 0) first_ev <= 2; end
  end

  // SOF of the own frame, end of the first frame (EOF left)
  logic [4:0] st_prev = '0;
  int sof_n, sof_bit [0:3];
  int ifs_bit;
  logic ifs_seen;
  int inj_oth;                       // 1: start the other node's frame at bit 4 of the inter-frame space
  always @(posedge clk) begin
    st_prev <= dut.reg_fsm_bsp_current_state;
    if (rst_n && dut.reg_fsm_bsp_current_state == ST_SOF && st_prev != ST_SOF) begin
      if (sof_n < 4) sof_bit[sof_n] <= bitno;
      sof_n <= sof_n + 1;
    end
    if (rst_n && st_prev == ST_EOF && dut.reg_fsm_bsp_current_state != ST_EOF && !ifs_seen) begin
      ifs_seen <= 1; ifs_bit <= bitno + 1;
      if (inj_oth != 0) sbase <= bitno + 1 + 3;
    end
  end

  // offer one or two frames; the second is offered at once and taken when the first is done
  int nacc, want_acc;
  logic [W-1:0] tx_frame2;
  always @(posedge clk) begin
    if (tx_frame_valid && frame_ready) begin
      nacc <= nacc + 1;
      if (nacc + 1 >= want_acc) tx_frame_valid <= 1'b0;
      else tx_frame <= tx_frame2;
    end
  end

  function automatic logic [7:0] hexbyte(input string s, input int k);
    logic [7:0] v; byte ch; v = 0;
    for (int j = 0; j < 2; j++) begin
      ch = s.getc(2 * k + j);
      v = v << 4;
      if (ch >= "0" && ch <= "9") v = v | (ch - "0");
      else v = v | (ch - "a" + 10);
    end
    return v;
  endfunction

  int errors = 0;
  task automatic report(input string name, input logic pass, input string detail);
    $display("%s %s %s", pass ? "PASS" : "FAIL", name, detail);
    if (!pass) errors++;
  endtask

  task automatic restart(input logic is_passive);
    rst_n = 0; passive = is_passive; mode = 0; ack_en = 0; tx_frame_valid = 0;
    sbase = 1 << 30; snb = 0; inj_oth = 0;
    s_err = 0; n_daf = 0; nrx = 0; nok = 0; narb = 0; first_ev = 0; s_code = '0; sof_n = 0; ifs_seen = 0; ifs_bit = 0;
    nacc = 0; want_acc = 0;
    for (int i = 0; i < 4096; i++) dut_dom[i] = 0;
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

  task automatic load_other(input string w);
    snb = w.len();
    for (int i = 0; i < snb; i++) sbuf[i] = (w.getc(i) == "1");
  endtask

  // ---- receive cases ----
  task automatic run_rx(input string name, input string kind, input logic is_passive, input int fd_f,
                        input logic [31:0] idb, input int dlc, input string data, input string w);
    int n, ack_pos, first_flag, nbytes;
    logic ok;
    string d;
    restart(is_passive);
    n = w.len();
    ack_pos = n - 9;
    load_other(w);
    sbase = bitno + 1;
    wait_bits(n + 30);
    ok = 1;
    d = "";
    first_flag = 99;
    for (int i = ack_pos + 1; i < n + 20; i++)
      if (dut_dom[sbase + i] && first_flag == 99) first_flag = i - n;
    if (kind == "rx_ok") begin
      nbytes = (data == "-") ? 0 : data.len() / 2;
      ok = (nrx == 1) && !s_err && (rx_snap[28:0] === idb[28:0]) && (rx_snap[32+19:32+16] === dlc[3:0]) &&
           (rx_snap[29] === 1'b0) && (rx_snap[32+21] === fd_f[0]);
      for (int k = 0; k < nbytes; k++) if (rx_snap[128 + 8*k +: 8] !== hexbyte(data, k)) ok = 0;
      d = $sformatf("stored=%0d err=%0d dlc=%0d rtr=%b", nrx, s_err, rx_snap[32+19:32+16], rx_snap[29]);
    end else begin
      // first dominant bit of the DUT after the ACK slot, counted from the end of the wire (EOF bit 1 = -7)
      if (is_passive) ok = (nrx == 0) && (first_flag == 99);
      else ok = (nrx == 0) && (first_flag == -7);
      d = $sformatf("first dominant bit after the ACK slot at %0d (99 = none; end of wire = 0, EOF bit 1 = -7), stored=%0d", first_flag, nrx);
    end
    report({"RX ", name}, ok, d);
  endtask

  // an error-passive receiver with a CRC error: another node's active error flag starts two bits later
  // and its six dominant bits are the six equal bits that complete the passive flag (ISO 6.6.5.2),
  // so the dominant bit after the flag must not be counted (8.1.4.2 b)
  task automatic run_flag6(input string w);
    int n;
    string w2;
    restart(1);
    n = w.len();
    w2 = {w.substr(0, n - 6), "000000", "11111111111111111111"};
    load_other(w2);
    sbase = bitno + 1;
    wait_bits(n + 40);
    report("RX passive flag of six equal bits", (n_daf == 0) && (nrx == 0),
           $sformatf("dominant-after-flag events=%0d (expected 0), stored=%0d", n_daf, nrx));
  endtask

  // ---- transmit cases ----
  task automatic frame_fd(input logic [10:0] id);
    tx_frame = '0;
    tx_frame[28:18] = id; tx_frame[53] = 1'b1; tx_frame[51:48] = 4'd1; tx_frame[135:128] = 8'h3C;
  endtask
  task automatic frame_cc(input logic [10:0] id);
    tx_frame = '0;
    tx_frame[28:18] = id; tx_frame[51:48] = 4'd1; tx_frame[135:128] = 8'h3C;
  endtask

  task automatic run_fdf();
    restart(0);
    mode = 1; frame_fd(11'h555); want_acc = 1; tx_frame_valid = 1;
    wait_bits(60);
    report("TX fdf", (narb == 1) && (first_ev == 1), $sformatf("arb_lost=%0d first_event=%0d (1 = arbitration lost, 2 = error) err_code=%0d", narb, first_ev, s_code));
  endtask

  task automatic run_dombit();
    restart(0);
    mode = 2; frame_fd(11'h555); want_acc = 1; tx_frame_valid = 1;
    wait_bits(60);
    report("TX dombit", s_err && (first_ev == 2) && (s_code == 3'b101),   // BUG-612: dominant sent, recessive read = bit0 error (5)
           $sformatf("err_start=%0d first_event=%0d first error code=%0d (5 = bit0 error, recessive read)", s_err, first_ev, s_code));
  endtask

  // ---- suspend cases ----
  int gap_act, gap_psv;
  task automatic run_gap(input logic is_passive, output int gap);
    restart(is_passive);
    ack_en = 1; frame_cc(11'h123); tx_frame2 = tx_frame; frame_cc(11'h124); tx_frame2 = tx_frame; frame_cc(11'h123);
    want_acc = 2; tx_frame_valid = 1;
    wait_bits(220);
    gap = (sof_n >= 2) ? sof_bit[1] - sof_bit[0] : -1;
  endtask

  task automatic run_sof(input string wother);
    int need;
    restart(1);
    ack_en = 1; inj_oth = 1;
    load_other(wother);
    frame_cc(11'h123); tx_frame2 = tx_frame; frame_cc(11'h124); tx_frame2 = tx_frame; frame_cc(11'h123);
    want_acc = 2; tx_frame_valid = 1;
    wait_bits(320);
    need = sbase + snb;
    report("SUSP sof", (nrx == 1) && !s_err && (nok == 2) && (sof_n == 2) && (sof_bit[1] >= need) &&
                      (rx_snap[28:0] === 29'h0AD40000),
           $sformatf("other frame stored=%0d err=%0d own frames done=%0d own SOF count=%0d second own SOF at bit %0d, other frame ends at bit %0d",
                     nrx, s_err, nok, sof_n, sof_bit[1], need));
  endtask

  // a frame offered while the bus is busy starts right after the intermission
  task automatic run_pend();
    int g;
    restart(0);
    ack_en = 1; frame_cc(11'h123); tx_frame2 = tx_frame; frame_cc(11'h124); tx_frame2 = tx_frame; frame_cc(11'h123);
    want_acc = 2; tx_frame_valid = 1;
    wait_bits(220);
    g = (sof_n >= 2) ? sof_bit[1] - ifs_bit : -99;
    // SOF of the second frame is the first bit after the 3 intermission bits: bit 4 of the inter-frame space
    report("BSP pend", g == 3, $sformatf("second SOF %0d bits after the first inter-frame space bit (expected 3)", g));
  endtask

  initial begin
    string vecfile, name, kind, data, w, wother;
    int fdv, n, pas, fd_f, dlc;
    logic [31:0] idb;
    if (!$value$plusargs("VECTORS=%s", vecfile)) vecfile = "iso_vectors.txt";
    fdv = $fopen(vecfile, "r");
    if (fdv == 0) begin $display("FAIL cannot open %s", vecfile); $finish; end
    wother = "";
    while (!$feof(fdv)) begin
      n = $fscanf(fdv, "%s %s %d %d %h %d %s %s\n", name, kind, pas, fd_f, idb, dlc, data, w);
      if (n != 8) break;
      if (kind == "oth") wother = w;
      else if (kind == "rx_crc" && pas == 1) begin
        run_rx(name, kind, pas[0], fd_f, idb, dlc, data, w);
        run_flag6(w);
      end
      else run_rx(name, kind, pas[0], fd_f, idb, dlc, data, w);
    end
    run_fdf();
    run_dombit();
    run_gap(0, gap_act);
    run_gap(1, gap_psv);
    report("SUSP gap", (gap_act > 0) && (gap_psv - gap_act == 8),
           $sformatf("SOF to SOF: active %0d bits, passive %0d bits, difference %0d (expected 8)", gap_act, gap_psv, gap_psv - gap_act));
    run_sof(wother);
    run_pend();
    $display("TB %s (%0d failures)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
  initial begin #200000000; $display("TB FAIL watchdog"); $finish; end
endmodule

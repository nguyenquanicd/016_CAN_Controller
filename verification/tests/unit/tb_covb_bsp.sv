`timescale 1ns/1ps
// Testcase  : tb_covb_bsp (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_bsp against HDS 10.7.6 (REQ-FUNC-017, DEC-033: payload size parameter) and 10.8.1/10.8.4:
//   tx_clamp  an FD Tx element with DLC 15 in a build with PARA_CANFD_DATA_MAX below 64 sends the largest DLC code that
//             fits (DLC 8, 9, 10, 11, 12, 13, 14 for 8, 12, 16, 20, 24, 32, 48 bytes) with the first DATA_MAX bytes:
//             the bus bits from SOF to the last EOF bit equal can_frame_model.frame_bits of that frame;
//   rx_long   an FD frame of 64 bytes (DLC 15) received by any build is checked completely, acknowledged and delivered
//             with its DLC 15 and the first DATA_MAX bytes, no error;
//   err_r0    the transmitter of an extended Classic frame reads its dominant r0 bit recessive: bit error (code 5,
//             sent dominant read recessive, M_CAN coding BUG-612), error flag, Tx result error;
//   err_sbc   the transmitter of an FD frame reads its first stuff-count bit inverted: bit error with the code of the
//             sent level (4: sent recessive, 5: sent dominant), Tx result error.
//   Expected wire bits: scripts gen_bsp_wires.py of the COV-B work from verification/models/can_frame_model.py
//   (data byte k = (37 k + 11) mod 256). Bus played as in tb_bsp_rand.sv: one bit = 8 clocks, transmit point at clock 0,
//   sample at clock 4, wired-AND of the DUT, the stimulus, the ACK of another node and a one-bit inversion.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_bsp_d<DATA_MAX>
module tb_covb_bsp;
  parameter int DATA_MAX = 64;
  localparam int BIT_CLKS = 8;
  localparam int W = 32 * (4 + DATA_MAX / 4);
  localparam logic [4:0] ST_SOF = 5'd2, ST_CRC_DEL = 5'd19, ST_ERR_FLAG = 5'd26;
  localparam int MAXW = 1200;
  localparam string W_TX8 = "001010100101001000100000100101100110000011010101011110101001111101100010011101001000011101010101100100101110010111011011111111";  // FD 0x2A5 DLC 8, 8 bytes, ACK dominant
  localparam string W_TX12 = "00101010010100100010010000101100110000011010101011110101001111101100010011101001000011100011001101011000011111001101000101010100100100010010101111011011111111";  // FD 0x2A5 DLC 9, 12 bytes, ACK dominant
  localparam string W_TX16 = "0010101001010010001010000011011001100000110101010111101010011111011000100111010010000111000110011010110000111110011010001011000111110101100000110001001101101101010101000001111100100101011111111";  // FD 0x2A5 DLC 10, 16 bytes, ACK dominant
  localparam string W_TX20 = "00101010010100100010110000101100110000011010101011110101001111101100010011101001000011100011001101011000011111001101000101100011111010110000011000100110110010110111000001001010010111001010110101010011001000010010101111001011111111";  // FD 0x2A5 DLC 11, 20 bytes, ACK dominant
  localparam string W_TX24 = "00101010010100100011000001010110011000001101010101111010100111110110001001110100100001110001100110101100001111100110100010110001111101011000001100010011011001011011100000100101001011100101011101111000101000011100101011110110010111011010101101110101110111011111111";  // FD 0x2A5 DLC 12, 24 bytes, ACK dominant
  localparam string W_TX32 = "0010101001010010001101000010110011000001101010101111010100111110110001001110100100001110001100110101100001111100110100010110001111101011000001100010011011001011011100000100101001011100101011101111000101000011100101011110100000111101010001100110111110001000010111001111000110000110000110100001100011101011101111010010101011111111";  // FD 0x2A5 DLC 13, 32 bytes, ACK dominant
  localparam string W_TX48 = "0010101001010010001110000011011001100000110101010111101010011111011000100111010010000111000110011010110000111110011010001011000111110101100000110001001101100101101110000010010100101110010101110111100010100001110010101111010000011110101000110011011111000100001011100111100011000011000011010101011110100001111010100011010001111101011001001000100110101110110100111110110000010111010100001001100111100011001011000111010110111001011101011000110011100001001011111111";  // FD 0x2A5 DLC 14, 48 bytes, ACK dominant
  localparam string W_TX64 = "00101010010100100011110000101100110000011010101011110101001111101100010011101001000011100011001101011000011111001101000101100011111010110000011000100110110010110111000001001010010111001010111011110001010000111001010111101000001111010100011001101111100010000101110011110001100001100001101010101111010000111101010001101000111110101100100100010011010111011010011111011000001011101010000100110011110001100101100011101011011111001100100000101000101011010101000111110011010011011001111101110001000110100100001101101100100101011011111001110000010000100100110100110010100110100001000010001011011111111";  // FD 0x2A5 DLC 15, 64 bytes, ACK dominant
  localparam string W_RX64 = "00101010010100100011110000101100110000011010101011110101001111101100010011101001000011100011001101011000011111001101000101100011111010110000011000100110110010110111000001001010010111001010111011110001010000111001010111101000001111010100011001101111100010000101110011110001100001100001101010101111010000111101010001101000111110101100100100010011010111011010011111011000001011101010000100110011110001100101100011101011011111001100100000101000101011010101000111110011010011011001111101110001000110100100001101101100100101011011111001110000010000100100110100110010100110100001000010001011111111111";  // FD 0x2A5 DLC 15, 64 bytes, ACK slot recessive
  localparam int R0_IDX = 35;  // wire index of r0 of the extended Classic frame 0x1ABCDE12 DLC 1 (sent dominant)
  localparam int SBC_IDX = 41;  // wire index of the first stuff-count bit of FD 0x2A5 DLC 2
  localparam logic SBC_BIT = 1'b0;

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;

  logic sample = 0, tx_point = 0, sample_val = 1, rx_sync = 1;
  logic tx_frame_valid = 0;
  logic [W-1:0] tx_frame = '0;
  logic can_tx, frame_ready, res_valid, res_ok, res_err, res_arb, res_cancel, rx_valid, err_start;
  logic [W-1:0] rx_frame;
  logic [2:0] err_code;

  m_canfd_bsp #(.PARA_CANFD_DATA_MAX(DATA_MAX)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b0), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_pwr_silent(1'b0), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1), .i_cfd_ctrl_rest(1'b0),
    .i_cfd_ctrl_lbk_int(1'b0), .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(1'b1), .i_cfd_ctrl_tdc_ena(1'b0),
    .i_cfd_ctrl_ovl_en(1'b0), .i_cfd_dom_cfg_dom_lim(8'hFF), .i_tx_permit(1'b1), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(32'h1234_5678), .i_rx_timestamp_can(32'h8765_4321), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(1'b0), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(rx_sync), .i_sync_edge(1'b0), .i_tx_point(tx_point),
    .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1), .i_btl_cfg_fix_event(1'b0),
    .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(tx_frame_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(frame_ready), .i_tt_ref_frame_valid_can(1'b0), .i_tt_ref_frame_can('0),
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame),
    .o_can_tx(can_tx), .o_tx_result_valid(res_valid), .o_tx_result_success(res_ok), .o_tx_result_err(res_err),
    .o_tx_result_arb_lost(res_arb), .o_tx_result_cancel(res_cancel), .o_err_start(err_start), .o_err_code(err_code));

  // ---- bit clock and bus ----
  int c = 0, bitno = 0;
  logic sbuf [0:MAXW-1];
  int sbase = 1 << 30, snb = 0;
  logic stim, bus, ackdrive, flipnow;
  int flip_rel = -1, sof_bit = -1, k = -1;
  logic ack_en = 0;
  assign stim = (bitno >= sbase && bitno < sbase + snb) ? sbuf[bitno - sbase] : 1'b1;
  assign ackdrive = ack_en && (k == 1);
  assign flipnow = (flip_rel >= 0) && (sof_bit >= 0) && (bitno == sof_bit + flip_rel);
  assign bus = (can_tx ^ flipnow) & stim & ~ackdrive;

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
  int nrx = 0, nok = 0, nerr = 0, n_err_start = 0, err_state = -1, ack_dut = 0, rx_sof_bit = -1;
  logic [2:0] first_code = 0;
  logic [W-1:0] rx_snap = '0;
  logic [4:0] st_prev = '0;
  logic seen [0:MAXW-1];
  int nseen = 0;
  always @(posedge clk) begin
    st_prev <= dut.reg_fsm_bsp_current_state;
    if (rx_valid) begin nrx <= nrx + 1; rx_snap <= rx_frame; end
    if (res_valid && res_ok) nok <= nok + 1;
    if (res_valid && res_err) nerr <= nerr + 1;
    if (err_start) begin
      if (n_err_start == 0) first_code <= err_code;
      n_err_start <= n_err_start + 1;
    end
    if (rst_n && dut.reg_fsm_bsp_current_state == ST_SOF && st_prev != ST_SOF) sof_bit <= bitno;
    // state in which the first error is detected (the next state is the error flag)
    if (rst_n && err_state < 0 && dut.w_fsm_bsp_nxt_state == ST_ERR_FLAG && dut.reg_fsm_bsp_current_state != ST_ERR_FLAG)
      err_state <= dut.reg_fsm_bsp_current_state;
    // bus level at each sample from the DUT's own SOF on
    if (sample && sof_bit >= 0 && bitno >= sof_bit && bitno - sof_bit < MAXW) begin
      seen[bitno - sof_bit] <= sample_val; nseen <= bitno - sof_bit + 1;
    end
    // the DUT drives the ACK slot of a received frame (k counts from the CRC delimiter)
    if (sample && k == 1 && !can_tx) ack_dut <= ack_dut + 1;
  end

  int errors = 0, checks = 0;
  task automatic report(input string name, input bit pass, input string detail);
    checks++;
    $display("%s DATA_MAX=%0d %s %s", pass ? "ok  " : "FAIL", DATA_MAX, name, detail);
    if (!pass) errors++;
  endtask

  task automatic restart();
    rst_n = 0; tx_frame_valid = 0; sbase = 1 << 30; snb = 0; flip_rel = -1; ack_en = 0;
    nrx = 0; nok = 0; nerr = 0; n_err_start = 0; sof_bit = -1; err_state = -1; ack_dut = 0; nseen = 0;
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
  function automatic logic [7:0] dbyte(input int kk); return 8'((kk * 37 + 11) & 255); endfunction

  task automatic send(input logic fd, input logic xtd, input logic [28:0] idb, input logic [3:0] dlc, input int nbytes);
    tx_frame = '0;
    tx_frame[30:0] = {xtd, 1'b0, idb};
    tx_frame[53] = fd; tx_frame[52] = 1'b0; tx_frame[51:48] = dlc;
    for (int b = 0; b < nbytes && b < DATA_MAX; b++) tx_frame[128 + 8 * b +: 8] = dbyte(b);
    tx_frame_valid = 1;
    while (!frame_ready) @(posedge clk);
    @(posedge clk);
    tx_frame_valid = 0;
  endtask

  // tx_clamp: the bus from SOF to the end of EOF equals the model frame of the largest fitting DLC
  task automatic c_tx_clamp();
    string w;
    int mism, first;
    case (DATA_MAX)
      8: w = W_TX8; 12: w = W_TX12; 16: w = W_TX16; 20: w = W_TX20; 24: w = W_TX24; 32: w = W_TX32; 48: w = W_TX48;
      default: w = W_TX64;
    endcase
    restart();
    ack_en = 1;
    send(1'b1, 1'b0, {11'h2A5, 18'd0}, 4'd15, 64);
    wait_bits(w.len() + 20);
    mism = 0; first = -1;
    for (int i = 0; i < w.len(); i++)
      if (seen[i] !== (w.getc(i) == "1")) begin mism++; if (first < 0) first = i; end
    report("tx_clamp", (nseen >= w.len()) && (mism == 0) && (nok == 1) && (nerr == 0) && (n_err_start == 0),
           $sformatf("FD DLC 15 element: %0d wire bits compared, %0d differ (first %0d), success %0d (1), error flags %0d (0)",
                     w.len(), mism, first, nok, n_err_start));
  endtask

  // rx_long: a 64-byte frame is checked, acknowledged and delivered with its first DATA_MAX bytes
  task automatic c_rx_long();
    int bad;
    restart();
    snb = W_RX64.len();
    for (int i = 0; i < snb; i++) sbuf[i] = (W_RX64.getc(i) == "1");
    sbase = bitno + 1;
    wait_bits(snb + 20);
    bad = 0;
    for (int b = 0; b < DATA_MAX; b++) if (rx_snap[128 + 8 * b +: 8] !== dbyte(b)) bad++;
    report("rx_long", (nrx == 1) && (rx_snap[28:18] == 11'h2A5) && (rx_snap[32+21] == 1'b1) &&
           (rx_snap[32+19:32+16] == 4'd15) && (bad == 0) && (ack_dut == 1) && (n_err_start == 0),
           $sformatf("64-byte FD frame: delivered %0d (1), id %03h, FDF %b, DLC %0d (15), bytes wrong %0d of %0d, ACK driven %0d (1), errors %0d (0)",
                     nrx, rx_snap[28:18], rx_snap[32+21], rx_snap[32+19:32+16], bad, DATA_MAX, ack_dut, n_err_start));
  endtask

  // err_r0 / err_sbc: one inverted bit of the own frame
  task automatic c_flip(input string name, input logic fd, input logic xtd, input logic [28:0] idb, input logic [3:0] dlc,
                        input int nb, input int idx, input logic [2:0] code, input logic [4:0] st_exp);
    restart();
    ack_en = 1;
    send(fd, xtd, idb, dlc, nb);
    flip_rel = idx;
    wait_bits(140);
    report(name, (nerr == 1) && (nok == 0) && (n_err_start >= 1) && (first_code == code) && (err_state == st_exp),
           $sformatf("bit %0d inverted: Tx result error %0d (1), success %0d (0), first error code %0d (%0d), in state %0d (%0d)",
                     idx, nerr, nok, first_code, code, err_state, st_exp));
  endtask

  initial begin
    c_tx_clamp();
    c_rx_long();
    // extended Classic 0x1ABCDE12 DLC 1 (byte 0 = 0x0B): r0 sent dominant, read recessive -> code 5 in state R0 (9)
    c_flip("err_r0", 1'b0, 1'b1, 29'h1ABCDE12, 4'd1, 1, R0_IDX, 3'd5, 5'd9);
    // FD 0x2A5 DLC 2: first stuff-count bit inverted -> code 4 (sent 1) or 5 (sent 0) in state SBC (16)
    c_flip("err_sbc", 1'b1, 1'b0, {11'h2A5, 18'd0}, 4'd2, 2, SBC_IDX, SBC_BIT ? 3'd4 : 3'd5, 5'd16);
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

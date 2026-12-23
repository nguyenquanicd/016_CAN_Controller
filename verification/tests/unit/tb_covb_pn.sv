`timescale 1ns/1ps
// Testcase  : tb_covb_pn (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_pn wake-up frame filter against HDS 10.15.6 (REQ-PN-001, REQ-PN-003) with remote frames, which
//             the random comparison TEST-061 (b6_pn_cmp, can_pn_model.py) does not generate. A remote frame has no data
//             field (ISO 11898-1 6.6.10), so its payload length is 0 whatever its DLC: "a filter that asks for data bytes
//             (mask bits set above the DLC of the frame) never matches a shorter frame".
//   remote frame, identifier and DLC filter without data mask: wake, wuf_idx of the filter;
//   remote frame, filter with a data mask on byte 0: no wake;
//   data frame with the same header and the data byte matching: wake (control);
//   data frame with DLC 12 (Classic: 8 bytes) and a mask on byte 7: wake when byte 7 matches, none when it differs;
//   remote extended frame against a base filter: no wake (format bit);
//   four filters, the first matching one (index 2) is reported; a CRC error at the delimiter: no wake.
//   The field strobes are driven as the frame engine gives them (identifier MSB first, DLC MSB first, data byte 0
//   first, MSB first) one clock apart; nothing is read from the RTL inside.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_pn
module tb_covb_pn;
  localparam int N = 4;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;

  logic cfg_valid = 0, cfg_ready, sleep = 1, pn_on = 1, idle = 1;
  logic [N-1:0] on = 0, xtd = 0, dlc_en = 0;
  logic [N-1:0][28:0] fid = '0, fidm = '0;
  logic [N-1:0][3:0] fdlc = '0;
  logic [N-1:0][31:0] d0 = '0, d1 = '0, dm0 = '0, dm1 = '0;
  logic start = 0, abort = 0, idv = 0, idb = 0, idev = 0, ide = 0, rtrv = 0, rtr = 0, fdfv = 0, fdf = 0;
  logic dlcv = 0, dlcb = 0, dv = 0, db = 0, crcd = 0, crc_ok = 1, stf_ok = 1;
  logic [4:0] idi = 0;
  logic [1:0] dlci = 0;
  logic [5:0] di = 0;
  logic active, wake;
  logic [3:0] widx;
  int n_wake = 0;
  logic [3:0] last_idx = 4'hF;

  m_canfd_pn #(.PARA_CANFD_PN_NUM(N)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_sleep_active(sleep), .i_pn_on(pn_on), .i_bus_idle(idle),
    .o_pn_active(active), .i_pnf_cfg_valid(cfg_valid), .o_pnf_cfg_ready(cfg_ready), .i_pnf_cfg_on(on),
    .i_pnf_cfg_xtd(xtd), .i_pnf_cfg_id(fid), .i_pnf_cfg_idm(fidm), .i_pnf_cfg_dlc_en(dlc_en), .i_pnf_cfg_dlc(fdlc),
    .i_pnf_cfg_d0(d0), .i_pnf_cfg_d1(d1), .i_pnf_cfg_dm0(dm0), .i_pnf_cfg_dm1(dm1),
    .i_rx_frame_start(start), .i_rx_abort(abort), .i_rx_id_bit_valid(idv), .i_rx_id_bit(idb), .i_rx_id_bit_idx(idi),
    .i_rx_ide_valid(idev), .i_rx_ide(ide), .i_rx_rtr_valid(rtrv), .i_rx_rtr(rtr), .i_rx_fdf_valid(fdfv), .i_rx_fdf(fdf),
    .i_rx_dlc_bit_valid(dlcv), .i_rx_dlc_bit(dlcb), .i_rx_dlc_bit_idx(dlci), .i_rx_data_bit_valid(dv),
    .i_rx_data_bit(db), .i_rx_data_bit_idx(di), .i_rx_crc_delim(crcd), .i_rx_crc_ok(crc_ok), .i_rx_stuff_ok(stf_ok),
    .o_pn_wake_frame(wake), .o_pn_wake_idx(widx));
  always @(negedge clk) if (wake) begin n_wake++; last_idx = widx; end

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s t=%0t", label, $time); end
    else $display("ok   %s", label);
  endtask
  task automatic tick; @(negedge clk); endtask

  // load the filter bank at an idle bus (handshake of CDC-012)
  task automatic load_bank();
    tick(); cfg_valid = 1;
    while (!cfg_ready) tick();
    tick(); cfg_valid = 0; tick();
  endtask

  // one filter: identifier with full mask in its format, optional DLC and data byte/mask
  task automatic set_filter(input int k, input logic x, input logic [28:0] ident, input logic de, input logic [3:0] dl,
                            input logic [63:0] dat, input logic [63:0] msk);
    on[k] = 1; xtd[k] = x; fid[k] = x ? ident : {ident[10:0], 18'd0}; fidm[k] = x ? 29'h1FFF_FFFF : {11'h7FF, 18'd0};
    dlc_en[k] = de; fdlc[k] = dl; d0[k] = dat[31:0]; d1[k] = dat[63:32]; dm0[k] = msk[31:0]; dm1[k] = msk[63:32];
  endtask

  // a Classic frame through the field strobes; returns the wake events and the reported index
  task automatic frame(input logic x, input logic [28:0] ident, input logic r, input logic [3:0] dl,
                       input logic [63:0] dat, input logic crc_good, output int nw, output logic [3:0] wi);
    int n0, nbytes;
    n0 = n_wake; last_idx = 4'hF;
    idle = 0; tick(); start = 1; tick(); start = 0;
    for (int i = 0; i < (x ? 29 : 11); i++) begin
      idv = 1; idi = 5'(i); idb = x ? ident[28 - i] : ident[10 - i]; tick();
      if (!x && i == 10) begin idv = 0; rtrv = 1; rtr = r; tick(); rtrv = 0; end
      if (x && i == 10) begin idv = 0; idev = 1; ide = 1; tick(); idev = 0; end
    end
    idv = 0;
    if (!x) begin idev = 1; ide = 0; tick(); idev = 0; end
    else begin rtrv = 1; rtr = r; tick(); rtrv = 0; end
    fdfv = 1; fdf = 0; tick(); fdfv = 0;
    for (int i = 0; i < 4; i++) begin dlcv = 1; dlci = 2'(i); dlcb = dl[3 - i]; tick(); end
    dlcv = 0;
    nbytes = r ? 0 : (dl > 8 ? 8 : dl);
    for (int i = 0; i < nbytes * 8; i++) begin dv = 1; di = 6'(i); db = dat[(i / 8) * 8 + 7 - (i % 8)]; tick(); end
    dv = 0;
    crc_ok = crc_good; crcd = 1; tick(); crcd = 0; crc_ok = 1;
    tick(); tick(); idle = 1; tick(); tick();
    nw = n_wake - n0; wi = last_idx;
  endtask

  initial begin
    int nw;
    logic [3:0] wi;
    repeat (3) tick(); rst_n = 1; repeat (2) tick();
    // filter 0: base 0x123, DLC 4, no data mask
    set_filter(0, 0, 29'h123, 1, 4'd4, 64'h0, 64'h0); load_bank();
    frame(0, 29'h123, 1, 4'd4, 64'h0, 1, nw, wi);
    chk(nw == 1 && wi == 0, $sformatf("remote 0x123 DLC 4, filter id+DLC: wake %0d idx %0d (1, 0)", nw, wi));
    // filter 0 asks for data byte 0 = 0x5A: a remote frame has no data byte
    set_filter(0, 0, 29'h123, 1, 4'd4, 64'h5A, 64'hFF); load_bank();
    frame(0, 29'h123, 1, 4'd4, 64'h0, 1, nw, wi);
    chk(nw == 0, $sformatf("remote 0x123 DLC 4, filter with a data mask on byte 0: wake %0d (0)", nw));
    frame(0, 29'h123, 0, 4'd4, 64'hDDCCBB5A, 1, nw, wi);
    chk(nw == 1 && wi == 0, $sformatf("data frame 0x123 DLC 4 byte 0 = 5A: wake %0d idx %0d (1, 0)", nw, wi));
    // DLC 12 of a Classic frame means 8 bytes: a mask on byte 7
    set_filter(0, 0, 29'h123, 0, 4'd0, 64'hA5 << 56, 64'hFF << 56); load_bank();
    frame(0, 29'h123, 0, 4'd12, 64'hA5000000_00000000, 1, nw, wi);
    chk(nw == 1, $sformatf("data frame DLC 12 (8 bytes), byte 7 = A5: wake %0d (1)", nw));
    frame(0, 29'h123, 0, 4'd12, 64'hA4000000_00000000, 1, nw, wi);
    chk(nw == 0, $sformatf("data frame DLC 12, byte 7 = A4: wake %0d (0)", nw));
    // a remote frame with DLC 12 still has no data field
    frame(0, 29'h123, 1, 4'd12, 64'h0, 1, nw, wi);
    chk(nw == 0, $sformatf("remote frame DLC 12, filter on byte 7: wake %0d (0)", nw));
    // remote extended frame: the base filter does not match, an extended filter does
    on = 0; set_filter(1, 0, 29'h123, 0, 4'd0, 64'h0, 64'h0); set_filter(3, 1, 29'h0ABC_1234, 1, 4'd8, 64'h0, 64'h0);
    load_bank();
    frame(1, 29'h0ABC_1234, 1, 4'd8, 64'h0, 1, nw, wi);
    chk(nw == 1 && wi == 3, $sformatf("remote extended 0x0ABC1234 DLC 8: wake %0d idx %0d (1, 3: the base filter 1 does not match)", nw, wi));
    // first matching filter: 0 off, 1 other identifier, 2 and 3 match
    on = 0; set_filter(1, 0, 29'h124, 0, 4'd0, 64'h0, 64'h0); set_filter(2, 0, 29'h123, 0, 4'd0, 64'h0, 64'h0);
    set_filter(3, 0, 29'h123, 1, 4'd2, 64'h0, 64'h0); load_bank();
    frame(0, 29'h123, 1, 4'd2, 64'h0, 1, nw, wi);
    chk(nw == 1 && wi == 2, $sformatf("filters 2 and 3 match a remote frame: wake %0d idx %0d (1, 2)", nw, wi));
    frame(0, 29'h123, 1, 4'd2, 64'h0, 0, nw, wi);
    chk(nw == 0, $sformatf("same frame with a CRC error: wake %0d (0)", nw));
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

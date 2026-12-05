`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// System test of the wake-up by a frame (partial networking, section 10.15.6, REQ-PN-001, REQ-PWR-005): N2 sleeps with the
// filters on (`pn_on`) and the wake-up by a dominant level off. Frames that do not match a filter leave it asleep and silent;
// a matching frame (identifier, DLC, data with mask) wakes it after the CRC, sets src_wuf and the filter index, and is not
// stored; N2 never drives the bus (no acknowledge) while it sleeps and listens. N0 sends, N1 is a normal node.
module tb_sys_pnwake;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam logic [15:0] R_WAKE = 16'h2C, R_WKSRC = 16'hF8, R_PN_CFG = 16'hF0,
                          R_PNF_ID = 16'h100, R_PNF_IDM = 16'h120, R_PNF_DLC = 16'h140, R_PNF_D0 = 16'h160,
                          R_PNF_D1 = 16'h180, R_PNF_DM0 = 16'h1A0, R_PNF_DM1 = 16'h1C0;
  localparam logic [31:0] SLEEP_REQ = 32'h00002000, TRCV_ON = 32'h4, WAKE_ACK = 32'h1;

  int tx2_falls = 0;
  always @(negedge tx2) tx2_falls++;

  frame_t f;
  logic ok, got;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;

  // a filter: identifier (11 bits, base format) with a full mask, DLC enabled, data byte 0 with its mask
  task automatic set_filter(input int idx, input logic [10:0] id, input logic [3:0] dlc, input logic [7:0] b0);
    n_apb_write(2, R_PNF_ID + 16'(4 * idx), {1'b0, 1'b1, 1'b0, id, 18'd0});          // pnf_on, base format
    n_apb_write(2, R_PNF_IDM + 16'(4 * idx), {11'h7FF, 18'd0});
    n_apb_write(2, R_PNF_DLC + 16'(4 * idx), {27'd0, 1'b1, dlc});
    n_apb_write(2, R_PNF_D0 + 16'(4 * idx), {24'd0, b0});
    n_apb_write(2, R_PNF_D1 + 16'(4 * idx), 32'd0);
    n_apb_write(2, R_PNF_DM0 + 16'(4 * idx), 32'h0000_00FF);
    n_apb_write(2, R_PNF_DM1 + 16'(4 * idx), 32'd0);
  endtask

  function automatic frame_t mkf(input logic [10:0] id, input logic [3:0] dlc, input logic [7:0] b0);
    frame_t r;
    r = mk_std(id, dlc, 1'b0);
    r.data = {64{8'h3C}};
    r.data[7:0] = b0;
    return r;
  endfunction

  task automatic send_frame0(input frame_t fr, input logic [15:0] m);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    chk(ok, "N0 did not complete");
    #60000;
  endtask

  task automatic expect_asleep(input string tag);
    rd(2, R_WKSRC, v);
    chk(v[2] === 1'b0 && n2.o_wake_req === 1'b0, $sformatf("%s: the node woke (cfd_wksrc %h)", tag, v));
    chk(tx2_falls == 0, $sformatf("%s: the sleeping node drove the bus (%0d falls)", tag, tx2_falls));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(!got, {tag, ": the sleeping node stored a frame"});
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, OPTS | 32'hC0, 2, 8'd0);
      n_configure(1, OPTS | 32'hC0, 2, 8'd0);
      n_configure(2, OPTS | 32'hC0, 2, 8'd0);
    join
    #40000;
    // configuration window: transceiver on, no wake by a dominant level, partial networking on (pn_on; bit 1 is reserved since DEC-180, the write of 1 is ignored)
    set_ctrl(2, OPTS | 32'hC0 | 32'h3);
    n_apb_write(2, R_WAKE, TRCV_ON | (32'd10 << 12));
    n_apb_write(2, R_PN_CFG, 32'h3);
    set_ctrl(2, OPTS | 32'hC0 | 32'h1);
    set_ctrl(2, OPTS | 32'hC0);
    #40000;
    set_filter(0, 11'h155, 4'd2, 8'hA5);
    set_filter(1, 11'h156, 4'd3, 8'h5A);
    // filter 2: no DLC condition, data bytes 0 and 1 compared (mask above the DLC of a short frame)
    n_apb_write(2, R_PNF_ID + 16'd8, {1'b0, 1'b1, 1'b0, 11'h157, 18'd0});
    n_apb_write(2, R_PNF_IDM + 16'd8, {11'h7FF, 18'd0});
    n_apb_write(2, R_PNF_DLC + 16'd8, 32'd0);
    n_apb_write(2, R_PNF_D0 + 16'd8, 32'h0000_5AA5);
    n_apb_write(2, R_PNF_D1 + 16'd8, 32'd0);
    n_apb_write(2, R_PNF_DM0 + 16'd8, 32'h0000_FFFF);
    n_apb_write(2, R_PNF_DM1 + 16'd8, 32'd0);
    n_apb_write(2, R_PN_CFG, 32'h7);                          // pnf_upd (bit 2): copy the filters to the CAN domain
    #20000;
    rd(2, R_PN_CFG, v);
    chk(v[2] === 1'b0, $sformatf("cfd_pn_cfg %h: pnf_upd not cleared by the hardware after the copy", v));
    set_ctrl(2, OPTS | 32'hC0 | SLEEP_REQ);
    #100000;
    rd(2, R_STS, v);

    case_begin("SYS-C-19p", "frames that do not match leave the node asleep and silent");
    chk(v[6] === 1'b1, $sformatf("cfd_sts %h: the node is not asleep", v));
    tx2_falls = 0;
    send_frame0(mkf(11'h2AA, 4'd2, 8'hA5), 16'hD000);      // other identifier
    expect_asleep("other identifier");
    send_frame0(mkf(11'h155, 4'd4, 8'hA5), 16'hD001);      // right identifier, other DLC
    expect_asleep("other DLC");
    send_frame0(mkf(11'h155, 4'd2, 8'h5A), 16'hD002);      // right identifier and DLC, other data
    expect_asleep("other data");
    f = mk_ext(29'h0155_0000, 4'd2, 1'b0); f.data = {64{8'hA5}};
    send_frame0(f, 16'hD003);                              // extended frame for a base filter
    expect_asleep("extended frame");
    f = mk_fd(11'h155, 4'd2, 1'b0); f.data = {64{8'hA5}};
    send_frame0(f, 16'hD004);                              // an FD frame: the filter stops until the bus is idle
    expect_asleep("FD frame");
    case_end();

    case_begin("SYS-C-19p", "a matching frame wakes the node without being stored");
    tx2_falls = 0;
    send_frame0(mkf(11'h155, 4'd2, 8'hA5), 16'hD010);
    rd(2, R_WKSRC, v);
    $display("  after the matching frame: cfd_wksrc %h, wake_req %b, tx2 falls %0d", v, n2.o_wake_req, tx2_falls);
    chk(n2.o_wake_req === 1'b1, "o_wake_req not raised by the matching frame");
    chk(v[2] === 1'b1 && v[1:0] === 2'b00, $sformatf("cfd_wksrc %h, expected src_wuf only", v));
    chk(v[6:3] === 4'd0, $sformatf("wuf_idx %0d, expected the filter 0", v[6:3]));
    chk(tx2_falls == 0, $sformatf("the node drove the bus while it woke (%0d falls)", tx2_falls));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(!got, "the frame that woke the node was stored");
    n_rx0_pop(1, got, w0, w1, w2, d);
    chk(got, "N1 did not receive the frame");
    // acknowledge, flags, back to normal
    n_apb_write(2, R_WAKE, TRCV_ON | WAKE_ACK | (32'd10 << 12));
    #4000;
    chk(n2.o_wake_req === 1'b0, "o_wake_req still high after the acknowledge");
    n_apb_write(2, R_WKSRC, 32'hFF);
    #100000;
    // the node takes part again: the next frame is acknowledged and stored
    f = mkf(11'h2B0, 4'd3, 8'h11);
    send_frame0(f, 16'hD011);
    chk(tx2_falls >= 1, "N2 does not acknowledge after the wake-up");
    expect_rx(2, "after the wake-up N2", f);
    expect_rx(1, "after the wake-up N1", f);
    case_end();

    case_begin("SYS-C-19p", "the second filter and the filter index");
    set_ctrl(2, OPTS | 32'hC0 | SLEEP_REQ);
    #100000;
    tx2_falls = 0;
    send_frame0(mkf(11'h156, 4'd3, 8'h5A), 16'hD020);
    rd(2, R_WKSRC, v);
    chk(n2.o_wake_req === 1'b1 && v[2] === 1'b1, $sformatf("the second filter did not wake the node (cfd_wksrc %h)", v));
    chk(v[6:3] === 4'd1, $sformatf("wuf_idx %0d, expected the filter 1", v[6:3]));
    n_apb_write(2, R_WAKE, TRCV_ON | WAKE_ACK | (32'd10 << 12));
    n_apb_write(2, R_WKSRC, 32'hFF);
    #100000;
    case_end();

    case_begin("SYS-C-19p", "a filter that compares data above the DLC of a short frame");
    set_ctrl(2, OPTS | 32'hC0 | SLEEP_REQ);
    #100000;
    tx2_falls = 0;
    f = mk_std(11'h157, 4'd1, 1'b0); f.data = {64{8'h00}}; f.data[7:0] = 8'hA5;
    send_frame0(f, 16'hD030);                              // one data byte: the filter asks for two
    expect_asleep("short frame");
    f = mk_std(11'h157, 4'd2, 1'b0); f.data = {64{8'h00}}; f.data[7:0] = 8'hA5; f.data[15:8] = 8'h5A;
    send_frame0(f, 16'hD031);                              // two bytes, both match
    rd(2, R_WKSRC, v);
    chk(n2.o_wake_req === 1'b1 && v[2] === 1'b1, $sformatf("the filter with the data mask did not wake the node (cfd_wksrc %h)", v));
    chk(v[6:3] === 4'd2, $sformatf("wuf_idx %0d, expected the filter 2", v[6:3]));
    n_apb_write(2, R_WAKE, TRCV_ON | WAKE_ACK | (32'd10 << 12));
    n_apb_write(2, R_WKSRC, 32'hFF);
    #100000;
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #80000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

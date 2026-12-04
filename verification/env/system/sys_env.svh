`ifndef TXH_PIPE_N0
`define TXH_PIPE_N0 0
`endif
`ifndef TXH_PIPE_N1
`define TXH_PIPE_N1 0
`endif
`ifndef TXH_PIPE_N2
`define TXH_PIPE_N2 0
`endif
// Common environment of the three system tests (section 15.5): three nodes, the bus model, the checks and the
// node-indexed wrappers. Included inside the module of each test.
// Half period of the CAN clock of each node in ns; the default offsets are +0.3 %, 0 and -0.3 % (section 15.5.1).
// A test that needs a simultaneous start of several nodes defines the three macros before the include.
`ifndef CAN_HALF_N0
`define CAN_HALF_N0 12.5375
`endif
`ifndef CAN_HALF_N1
`define CAN_HALF_N1 12.5
`endif
`ifndef CAN_HALF_N2
`define CAN_HALF_N2 12.4625
`endif
  logic tx0, tx1, tx2, rx0, rx1, rx2, bus_level;
  logic inj_dom = 0, inj_rec = 0;
  logic rxd0 = 0, rxd1 = 0, rxd2 = 0;                       // receive pin of one node forced dominant
  logic irq0_0, irq1_0, irq0_1, irq1_1, irq0_2, irq1_2;
  logic stop_ack0, stop_ack1, stop_ack2;
  logic stop_req0 = 0, stop_req1 = 0, stop_req2 = 0;        // clock stop requests, driven by a test
  logic trcv_wake0 = 0, trcv_wake1 = 0, trcv_wake2 = 0;     // transceiver wake-up inputs, driven by a test

  can_node #(.NODE_ID(0), .TXH_PIPE_STAGES(`TXH_PIPE_N0), .CAN_HALF_NS(`CAN_HALF_N0), .CAN_RST_DLY(0))  n0 (
    .o_can_tx(tx0), .i_can_rx(rx0), .o_irq_0(irq0_0), .o_irq_1(irq1_0), .i_clk_stop_req(stop_req0),
    .o_clk_stop_ack(stop_ack0), .i_trcv_wake(trcv_wake0));
  can_node #(.NODE_ID(1), .TXH_PIPE_STAGES(`TXH_PIPE_N1), .CAN_HALF_NS(`CAN_HALF_N1),    .CAN_RST_DLY(37)) n1 (
    .o_can_tx(tx1), .i_can_rx(rx1), .o_irq_0(irq0_1), .o_irq_1(irq1_1), .i_clk_stop_req(stop_req1),
    .o_clk_stop_ack(stop_ack1), .i_trcv_wake(trcv_wake1));
  can_node #(.NODE_ID(2), .TXH_PIPE_STAGES(`TXH_PIPE_N2), .CAN_HALF_NS(`CAN_HALF_N2), .CAN_RST_DLY(81)) n2 (
    .o_can_tx(tx2), .i_can_rx(rx2), .o_irq_0(irq0_2), .o_irq_1(irq1_2), .i_clk_stop_req(stop_req2),
    .o_clk_stop_ack(stop_ack2), .i_trcv_wake(trcv_wake2));

  // Reference node (not a DUT, can_bfm.sv): idle and recessive until a test calls bfm.configure.
`ifndef BUS_D3
`define BUS_D3 0
`endif
`ifndef BFM_DEV
`define BFM_DEV 0.0
`endif
  wire tx3, rx3;
  can_bfm #(.DEV(`BFM_DEV)) bfm (.tx(tx3), .rx(rx3));

  can_bus #(.D0(`BUS_D0), .D1(`BUS_D1), .D2(`BUS_D2), .D3(`BUS_D3)) bus (
    .tx0(tx0), .tx1(tx1), .tx2(tx2), .rx0(rx0), .rx1(rx1), .rx2(rx2), .tx3(tx3), .rx3(rx3),
    .inj_dom(inj_dom), .inj_rec(inj_rec), .rxd0(rxd0), .rxd1(rxd1), .rxd2(rxd2), .bus_level(bus_level));

  // ---- verdict bookkeeping
  int errors = 0, checks = 0;
  string cur_case = "";
  task automatic case_begin(input string id, input string title);
    cur_case = id;
    $display("---- %s: %s (t=%0t)", id, title, $time);
  endtask
  task automatic chk(input bit cond, input string what);
    checks++;
    if (!cond) begin
      errors++;
      $display("FAIL [%s] %s", cur_case, what);
    end
  endtask
  task automatic case_end();
    $display("     %s done: %0d errors so far", cur_case, errors);
  endtask

  // ---- passive bus monitor (bus.mon) configuration: clock deviation of the nodes and the data bit rate per node
  function automatic real abs_dev(input real half);
    return (half > 12.5) ? (half / 12.5 - 1.0) : (1.0 - half / 12.5);
  endfunction
  initial begin
    real dmax;
    dmax = abs_dev(`CAN_HALF_N0);
    if (abs_dev(`CAN_HALF_N1) > dmax) dmax = abs_dev(`CAN_HALF_N1);
    if (abs_dev(`CAN_HALF_N2) > dmax) dmax = abs_dev(`CAN_HALF_N2);
    bus.mon.cfg_clock(dmax);
  end

  // ---- scoreboard of the bus monitor: every frame on the wire whose CRC field matched must be the content of a Tx
  // element in the message RAM of a node (written by put_tx or directly by the test). The RAM is the testbench model,
  // so the check does not read the controller. A test with frames built by hardware (TT reference message) declares
  // it with sb_allow_unmatched.
  int    sb_n = 0, sb_matched = 0, sb_unmatched = 0, sb_declared = 0;
  string sb_allow = "";
  function automatic void sb_allow_unmatched(input string why);
    sb_allow = why;
    $display("BUSMON-SB NOTE: unmatched frames allowed: %s", why);
  endfunction
  function automatic logic [31:0] node_word(input int n, input int a);
    case (n)
      0: return n0.mem[a];
      1: return n1.mem[a];
      default: return n2.mem[a];
    endcase
  endfunction
  function automatic bit sb_elem_at(input int n, input int a, input logic [28:0] id29, input bit xtd, input bit rtr,
                                    input bit fdf, input bit brs, input logic [3:0] dlc, input logic [511:0] data);
    logic [31:0] w0, w1, wd;
    int nb;
    w0 = node_word(n, a);
    if (w0[28:0] !== id29 || w0[30] !== xtd || (!fdf && w0[29] !== rtr)) return 0;
    w1 = node_word(n, a + 1);
    if (w1[21] !== fdf || w1[19:16] !== dlc || (fdf && w1[20] !== brs)) return 0;
    nb = (rtr && !fdf) ? 0 : dlc_bytes(dlc, fdf);
    for (int i = 0; i < nb; i++) begin
      wd = node_word(n, a + 2 + i / 4);
      if (wd[8 * (i % 4) +: 8] !== data[8 * i +: 8]) return 0;
    end
    return 1;
  endfunction
  function automatic void sb_process();
    while (sb_n < bus.mon.rec_n) begin
      logic [28:0] id29;
      logic [3:0] dlc;
      logic [511:0] data;
      bit xtd, rtr, fdf, brs, valid, excused, found;
      real t_sof;
      bus.mon.get_rec(sb_n, id29, xtd, rtr, fdf, brs, dlc, data, valid, excused, t_sof);
      found = 0;
      for (int n = 0; n < 3 && !found; n++)
        for (int a = 0; a < (1 << 14) - 18 && !found; a++)
          if (sb_elem_at(n, a, id29, xtd, rtr, fdf, brs, dlc, data)) found = 1;
      for (int i = 0; i < bfm.tx_log.size() && !found; i++)             // frames of the reference node
        if (bfm.tx_log[i].id29 === id29 && bfm.tx_log[i].xtd == xtd && bfm.tx_log[i].fdf == fdf && bfm.tx_log[i].dlc === dlc &&
            (fdf || bfm.tx_log[i].rtr == rtr) && (!fdf || bfm.tx_log[i].brs == brs)) begin
          found = 1;
          for (int k = 0; k < ((rtr && !fdf) ? 0 : dlc_bytes(dlc, fdf)); k++)
            if (bfm.tx_log[i].data[8 * k +: 8] !== data[8 * k +: 8]) found = 0;
        end
      if (found) sb_matched++;
      else if (sb_allow != "") sb_declared++;
      else begin
        sb_unmatched++;
        $display("TB FAIL [BUSMON-SB] frame on the wire (SOF %0.1f ns, id %h xtd %b rtr %b fdf %b brs %b dlc %0d, %s) is not a Tx element of any node",
                 t_sof, id29, xtd, rtr, fdf, brs, dlc, valid ? "valid" : "not acknowledged");
      end
      sb_n++;
    end
  endfunction
  always @(bus.mon.rec_n) sb_process();
  final begin
    bus.mon.advance($realtime);                    // frames that end at $finish
    sb_process();
    $display("BUSMON-SB SUMMARY: frames=%0d matched=%0d declared=%0d unmatched=%0d", sb_n, sb_matched, sb_declared, sb_unmatched);
  end

  // ---- node-indexed wrappers
  task automatic n_configure(input int n, input logic [31:0] opts, input int data_mbit, input logic [7:0] tdco);
    case (n)
      0: n0.configure(opts, data_mbit, tdco);
      1: n1.configure(opts, data_mbit, tdco);
      default: n2.configure(opts, data_mbit, tdco);
    endcase
    bus.mon.cfg_node(n, opts, data_mbit);
  endtask
  task automatic n_put_tx(input int n, input int b, input logic [28:0] id29, input logic xtd, input logic rtr,
                          input logic fdf, input logic brs, input logic [3:0] dlc, input logic [511:0] data,
                          input logic [15:0] marker);
    case (n)
      0: n0.put_tx(b, id29, xtd, rtr, fdf, brs, dlc, data, marker);
      1: n1.put_tx(b, id29, xtd, rtr, fdf, brs, dlc, data, marker);
      default: n2.put_tx(b, id29, xtd, rtr, fdf, brs, dlc, data, marker);
    endcase
  endtask
  task automatic n_tx_request(input int n, input logic [31:0] mask);
    case (n)
      0: n0.tx_request(mask);
      1: n1.tx_request(mask);
      default: n2.tx_request(mask);
    endcase
  endtask
  task automatic n_apb_write(input int n, input logic [15:0] a, input logic [31:0] d);
    case (n)
      0: n0.apb_write(a, d);
      1: n1.apb_write(a, d);
      default: n2.apb_write(a, d);
    endcase
  endtask
  task automatic n_apb_read(input int n, input logic [15:0] a, output logic [31:0] d);
    case (n)
      0: n0.apb_read(a, d);
      1: n1.apb_read(a, d);
      default: n2.apb_read(a, d);
    endcase
  endtask
  task automatic n_rx0_pop(input int n, output logic got, output logic [31:0] w0, output logic [31:0] w1,
                           output logic [31:0] w2, output logic [511:0] data);
    case (n)
      0: n0.rx0_pop(got, w0, w1, w2, data);
      1: n1.rx0_pop(got, w0, w1, w2, data);
      default: n2.rx0_pop(got, w0, w1, w2, data);
    endcase
  endtask
  task automatic n_wait_tx_done(input int n, input int b, input int timeout_ns, output logic ok);
    case (n)
      0: n0.wait_tx_done(b, timeout_ns, ok);
      1: n1.wait_tx_done(b, timeout_ns, ok);
      default: n2.wait_tx_done(b, timeout_ns, ok);
    endcase
  endtask
  task automatic n_ecnt(input int n, output int tec, output int rec);
    case (n)
      0: n0.read_ecnt(tec, rec);
      1: n1.read_ecnt(tec, rec);
      default: n2.read_ecnt(tec, rec);
    endcase
  endtask

  // ---- a frame record and the comparison of a received element with it
  typedef struct {
    logic [28:0]  id29;      // identifier field of the element (base identifier left-aligned)
    logic         xtd, rtr, fdf, brs;
    logic [3:0]   dlc;
    logic [511:0] data;
  } frame_t;

  function automatic int dlc_bytes(input logic [3:0] dlc, input logic fdf);
    if (!fdf && dlc > 8) return 8;
    case (dlc)
      4'd9:  return 12;
      4'd10: return 16;
      4'd11: return 20;
      4'd12: return 24;
      4'd13: return 32;
      4'd14: return 48;
      4'd15: return 64;
      default: return int'(dlc);
    endcase
  endfunction

  function automatic logic [511:0] rand_data();
    logic [511:0] d;
    for (int i = 0; i < 16; i++) d[32*i +: 32] = $urandom;
    return d;
  endfunction

  // Compare an Rx element with a frame; the data bytes beyond the DLC are not compared.
  task automatic check_rx(input string who, input frame_t f, input logic [31:0] w0, input logic [31:0] w1,
                          input logic [31:0] w2, input logic [511:0] data);
    int nb;
    chk(w0[28:0] === f.id29, $sformatf("%s identifier %h expected %h", who, w0[28:0], f.id29));
    chk(w0[30] === f.xtd, $sformatf("%s XTD %b expected %b", who, w0[30], f.xtd));
    chk(w0[29] === f.rtr, $sformatf("%s RTR %b expected %b", who, w0[29], f.rtr));
    chk(w1[21] === f.fdf, $sformatf("%s FDF %b expected %b", who, w1[21], f.fdf));
    if (f.fdf) chk(w1[20] === f.brs, $sformatf("%s BRS %b expected %b", who, w1[20], f.brs));
    chk(w1[19:16] === f.dlc, $sformatf("%s DLC %0d expected %0d", who, w1[19:16], f.dlc));
    nb = f.rtr ? 0 : dlc_bytes(f.dlc, f.fdf);
    for (int i = 0; i < nb; i++)
      chk(data[8*i +: 8] === f.data[8*i +: 8], $sformatf("%s data byte %0d is %h expected %h", who, i, data[8*i +: 8], f.data[8*i +: 8]));
  endtask

  // Send a frame from node s on buffer b and wait until the buffer is done (or the time-out).
  task automatic send_frame(input int s, input int b, input frame_t f, input logic [15:0] marker);
    logic ok;
    n_put_tx(s, b, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, marker);
    n_tx_request(s, 32'd1 << b);
    n_wait_tx_done(s, b, 3000000, ok);
    chk(ok, $sformatf("node %0d buffer %0d did not complete", s, b));
  endtask

  // Pop one element of node r and compare it with a frame
  task automatic expect_rx(input int r, input string who, input frame_t f);
    logic got;
    logic [31:0] w0, w1, w2;
    logic [511:0] d;
    n_rx0_pop(r, got, w0, w1, w2, d);
    chk(got, $sformatf("%s: no element in Rx FIFO 0", who));
    if (got) check_rx(who, f, w0, w1, w2, d);
  endtask

  task automatic expect_rx_empty(input int r, input string who);
    logic got;
    logic [31:0] w0, w1, w2;
    logic [511:0] d;
    n_rx0_pop(r, got, w0, w1, w2, d);
    chk(!got, $sformatf("%s: Rx FIFO 0 is not empty", who));
  endtask

  // Frame constructors
  function automatic frame_t mk_std(input logic [10:0] id, input logic [3:0] dlc, input logic rtr);
    frame_t f;
    f.id29 = {id, 18'd0}; f.xtd = 0; f.rtr = rtr; f.fdf = 0; f.brs = 0; f.dlc = dlc; f.data = rand_data();
    return f;
  endfunction
  function automatic frame_t mk_ext(input logic [28:0] id, input logic [3:0] dlc, input logic rtr);
    frame_t f;
    f.id29 = id; f.xtd = 1; f.rtr = rtr; f.fdf = 0; f.brs = 0; f.dlc = dlc; f.data = rand_data();
    return f;
  endfunction
  function automatic frame_t mk_fd(input logic [10:0] id, input logic [3:0] dlc, input logic brs);
    frame_t f;
    f.id29 = {id, 18'd0}; f.xtd = 0; f.rtr = 0; f.fdf = 1; f.brs = brs; f.dlc = dlc; f.data = rand_data();
    return f;
  endfunction

  // ---- bus monitor results used by the tests
  function automatic int frames_on_bus();
    return bus.frame_count;
  endfunction

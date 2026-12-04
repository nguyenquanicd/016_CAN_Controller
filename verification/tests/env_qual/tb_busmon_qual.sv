`timescale 1ns/1ps
// Qualification of the passive bus monitor (can_bus_monitor) and of the reference node (can_bfm) without any DUT:
// two or three reference nodes on the bus model of the system testbench. +SCEN selects the scenario:
//  clean   A sends random Classic and FD frames (2 Mbit/s), B receives and acknowledges: the monitor must pass, the
//          frames decoded by B and by the monitor must equal the frames sent (positive check of both models)
//  clean5  the same at 5 Mbit/s
//  arb     A and B start at the same time with different identifiers: arbitration, both frames succeed, monitor passes
//  noack   B does not acknowledge: A detects ACK errors and sends error flags; legal on the wire, the monitor passes
//  flip    A inverts one bit of every frame (data, CRC or stuff bit): the monitor must report a coding violation per frame
//  clkdev  A runs 2 % slow: the monitor must report edge phase errors
//  rate    A sends at 5 Mbit/s while the monitor expects 2 Mbit/s: the monitor must report violations
//  dlate   E (a faulty clone of the reference node) sends its error flag at the data bit rate: the F-16 check must fail
//  dok     control of dlate: the same forced bit error with the flag at the nominal rate: no flag-length violation
// In dlate and dok no injection signal is asserted, so the forced bit is an unexcused coding error on the wire.
// The bench prints "QUAL PASS <scen>" or "QUAL FAIL <scen>: <reason>".
module tb_busmon_qual;
  import can_iso_pkg::*;
  wire  txa, txb, txc, txd, rxa, rxb, rxc, rxd_, bus_level;
  logic inj_dom = 0, inj_rec = 0, rxd0 = 0, rxd1 = 0, rxd2 = 0;
  string scen;
  int errors = 0;

  can_bus #(.D0(0), .D1(0), .D2(0)) bus (
    .tx0(txa), .tx1(txb), .tx2(txc), .rx0(rxa), .rx1(rxb), .rx2(rxc), .tx3(txd), .rx3(rxd_),
    .inj_dom(inj_dom), .inj_rec(inj_rec), .rxd0(rxd0), .rxd1(rxd1), .rxd2(rxd2), .bus_level(bus_level));
  can_bfm #(.DEV(0.0))    a (.tx(txa), .rx(rxa));
  can_bfm #(.DEV(0.0003)) b (.tx(txb), .rx(rxb));
  can_bfm #(.DEV(0.02))   c (.tx(txc), .rx(rxc));     // only used by clkdev (2 % slow)
  can_bfm #(.DEV(0.0))    e (.tx(txd), .rx(rxd_));    // only used by dlate and dok

  typedef struct {
    bit fd, ext, rtr, brs;
    logic [28:0] id29;
    logic [3:0] dlc;
    logic [511:0] data;
  } fr_t;

  function automatic fr_t rnd_frame(input int k);
    fr_t f;
    f.fd = $urandom_range(0, 1);
    f.ext = $urandom_range(0, 1);
    f.id29 = f.ext ? 29'($urandom) : {11'($urandom), 18'd0};
    f.rtr = f.fd ? 0 : ($urandom_range(0, 4) == 0);
    f.brs = f.fd ? $urandom_range(0, 1) : 0;
    f.dlc = f.fd ? 4'($urandom_range(0, 15)) : 4'($urandom_range(0, 8));
    for (int i = 0; i < 16; i++) f.data[32*i +: 32] = $urandom;
    if (k % 7 == 3) f.data = '0;                    // long dominant runs
    if (k % 7 == 5) f.data = '1;
    return f;
  endfunction

  function automatic bit same(input fr_t f, input bit xtd, input logic [28:0] id29, input bit rtr, input bit fdf,
                              input bit brs, input logic [3:0] dlc, input logic [511:0] data);
    int nb;
    if (xtd != f.ext || id29 !== f.id29 || fdf != f.fd || dlc !== f.dlc || (!f.fd && rtr != f.rtr) || (f.fd && brs != f.brs)) return 0;
    nb = dlc_len(f.fd, f.rtr, f.dlc);
    for (int i = 0; i < nb; i++) if (data[8*i +: 8] !== f.data[8*i +: 8]) return 0;
    return 1;
  endfunction

  task automatic fail(input string why);
    errors++;
    $display("QUAL FAIL %s: %s", scen, why);
  endtask

  task automatic send_wait(input int who, input fr_t f, input int flip, output bit ok);
    case (who)
      0: begin a.send(f.fd, f.ext, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, flip); a.wait_done(4000000, ok); end
      1: begin b.send(f.fd, f.ext, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, flip); b.wait_done(4000000, ok); end
      default: begin c.send(f.fd, f.ext, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, flip); c.wait_done(4000000, ok); end
    endcase
  endtask

  initial begin
    int nfr, mbit;
    bit ok, got;
    fr_t f, sent[$];
    frame_rec_t r;
    if (!$value$plusargs("SCEN=%s", scen)) scen = "clean";
    void'($urandom(32'h5EED));
    mbit = (scen == "clean5") ? 5 : 2;
    nfr = (scen == "clean" || scen == "clean5") ? 60 : 12;
    bus.mon.cfg_clock(0.0003);
    bus.mon.cfg_node(0, 32'hC0, mbit);
    if (scen inside {"flip", "clkdev", "rate", "dlate", "dok"}) bus.mon.fail_tag = "QUALNEG [BUSMON]";
    a.configure(scen == "rate" ? 5 : mbit);
    b.configure(mbit);
    if (scen == "clkdev") c.configure(mbit);
    if (scen inside {"dlate", "dok"}) e.configure(mbit);
    if (scen == "noack") begin b.ack_en = 0; a.max_tx_tries = 3; end
    if (scen == "flip") begin a.max_tx_tries = 1; end
    if (scen == "rate") begin a.max_tx_tries = 1; b.err_en = 0; end
    if (scen == "dlate") begin e.max_tx_tries = 1; e.fault_flag_data_rate = 1; b.err_en = 0; end
    if (scen == "dok") begin e.max_tx_tries = 1; b.err_en = 0; end
    #30000;
    case (scen)
      "clean", "clean5": begin
        for (int k = 0; k < nfr; k++) begin
          f = rnd_frame(k);
          send_wait(0, f, -1, ok);
          if (!ok) fail($sformatf("frame %0d not sent", k));
          sent.push_back(f);
        end
        #50000;
        bus.mon.advance($realtime);                  // the monitor samples on edges; bring it up to now
        for (int k = 0; k < nfr; k++) begin
          b.pop_rx(got, r);
          if (!got) begin fail($sformatf("B did not receive frame %0d", k)); break; end
          if (!same(sent[k], r.xtd, r.id29, r.rtr, r.fdf, r.brs, r.dlc, r.data)) fail($sformatf("B frame %0d differs", k));
          if (!same(sent[k], bus.mon.rec_q[k].xtd, bus.mon.rec_q[k].id29, bus.mon.rec_q[k].rtr, bus.mon.rec_q[k].fdf,
                    bus.mon.rec_q[k].brs, bus.mon.rec_q[k].dlc, bus.mon.rec_q[k].data)) fail($sformatf("monitor frame %0d differs", k));
        end
        if (bus.mon.n_valid != nfr) fail($sformatf("monitor valid frames %0d, expected %0d", bus.mon.n_valid, nfr));
        if (bus.mon.n_fail != 0) fail("monitor reported violations on clean traffic");
        if (bus.mon.n_brs == 0 || bus.mon.n_edges_chk < 1000) fail("too little traffic was checked");
      end
      "arb": begin
        for (int k = 0; k < nfr; k++) begin
          fr_t f2;
          bit ok2;
          f = rnd_frame(k); f2 = rnd_frame(k + 100);
          f.ext = 0; f2.ext = 0;
          f.id29 = {11'h100 + 11'(k), 18'd0}; f2.id29 = {11'h0F0 + 11'(k), 18'd0};
          fork
            send_wait(0, f, -1, ok);
            send_wait(1, f2, -1, ok2);
          join
          if (!ok || !ok2) fail($sformatf("arbitration round %0d: A %b B %b", k, ok, ok2));
        end
        bus.mon.advance($realtime);
        if (a.n_arb_lost < nfr) fail($sformatf("A lost arbitration %0d times, expected at least %0d", a.n_arb_lost, nfr));
        if (bus.mon.n_fail != 0) fail("monitor reported violations during arbitration");
        if (bus.mon.n_valid != 2 * nfr) fail($sformatf("monitor valid frames %0d", bus.mon.n_valid));
      end
      "noack": begin
        f = rnd_frame(1);
        send_wait(0, f, -1, ok);
        bus.mon.advance($realtime);
        if (ok) fail("A succeeded without ACK");
        if (bus.mon.n_ackerr < 3 || bus.mon.n_ef < 3) fail($sformatf("monitor ack errors %0d, error frames %0d", bus.mon.n_ackerr, bus.mon.n_ef));
        if (bus.mon.n_fail != 0) fail("monitor failed a legal ACK error");
      end
      "flip": begin
        int base;
        for (int k = 0; k < nfr; k++) begin
          bitq_t w;
          f = rnd_frame(k);
          w = encode(f.fd, f.ext, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, 1'b0, 1'b0);
          base = bus.mon.n_fail;
          send_wait(0, f, 5 + (k * 7) % (w.size() - 20), ok);
          #60000;
          bus.mon.advance($realtime);
          if (bus.mon.n_fail == base) fail($sformatf("frame %0d with an inverted bit gave no monitor violation", k));
        end
      end
      "clkdev": begin
        for (int k = 0; k < nfr; k++) begin
          f = rnd_frame(k); f.data = '0;
          send_wait(2, f, -1, ok);
        end
        bus.mon.advance($realtime);
        if (bus.mon.n_fail == 0) fail("2 % clock deviation gave no monitor violation");
      end
      "rate": begin
        f = rnd_frame(1); f.fd = 1; f.brs = 1; f.dlc = 8;
        send_wait(0, f, -1, ok);
        #100000;
        bus.mon.advance($realtime);
        if (bus.mon.n_fail == 0) fail("a frame at the wrong data bit rate gave no monitor violation");
      end
      "dlate": begin
        // C sends an FD frame with an inverted data bit; C itself detects the bit error and flags at the data rate
        f = rnd_frame(2); f.fd = 1; f.brs = 1; f.dlc = 8; f.ext = 0;
        e.send(f.fd, f.ext, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, -1);
        e.force_bit_error_at = 40;
        e.wait_done(4000000, ok);
        #100000;
        bus.mon.advance($realtime);
        if (bus.mon.n_fail_flag == 0) fail("an error flag at the data bit rate gave no flag-length violation");
        if (bus.mon.n_fail < 2) fail("expected the coding error and the flag-length violation");
      end
      "dok": begin                                   // control of dlate: the same bit error with a nominal-rate flag
        f = rnd_frame(2); f.fd = 1; f.brs = 1; f.dlc = 8; f.ext = 0;
        e.send(f.fd, f.ext, f.id29, f.rtr, f.dlc, f.data, f.brs, 1'b0, -1);
        e.force_bit_error_at = 40;
        e.wait_done(4000000, ok);
        #100000;
        bus.mon.advance($realtime);
        if (bus.mon.n_fail_flag != 0) fail("a nominal-rate error flag was reported as a flag-length violation");
        if (bus.mon.n_ef == 0) fail("no error frame seen");
        // the only expected violation is the coding error of the forced bit; an edge or flag finding is a false alarm
        if (bus.mon.n_fail != 1) fail($sformatf("monitor violations %0d, expected exactly 1 (the coding error)", bus.mon.n_fail));
      end
      default: fail("unknown scenario");
    endcase
    #20000;
    bus.mon.advance($realtime);
    if (errors == 0) $display("QUAL PASS %s", scen);
    $finish;
  end
endmodule

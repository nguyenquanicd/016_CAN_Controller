`timescale 1ns/1ps
// Passive bus monitor of the system testbench, always instantiated in can_bus. It reads only the bus line and the
// injector controls of the testbench, never a signal of the controller. Written from ISO 11898-1:2024:
//  - bit timing: edge-driven sampling at the configured sample point, hard synchronization at SOF, re-anchoring at every
//    recessive-to-dominant edge after a recessive sample (7.3.5); the phase error of every edge (both directions) is
//    checked against a tolerance made of the node clock deviation, the bus delays and the time quantum;
//  - the bit rate switch at the sample point of a recessive BRS bit and back at the sample point of the CRC delimiter,
//    and the switch to nominal after the sample point of an error in the data phase (6.6.21.3.1, F-16);
//  - frame coding through can_iso_pkg::iso_rx: stuffing, fixed form, CRC_15/17/21, stuff count, fixed stuff bits, ACK
//    field (FD tolerances), EOF; transmitter conformance of SRR, r1, r0, res and RRS;
//  - error and overload frames: flag of 6 to 12 nominal bits (a total dominant run of at most 17 bits), delimiter of 8
//    recessive bits, intermission of 3 bits, overload only after a dominant bit in a place that allows it (6.6.5 to 6.6.7).
// Verdict: every non-excused violation prints "TB FAIL [BUSMON] ..." (run_system.py fails on it) and the final block
// prints "BUSMON SUMMARY: ... fail=<n>". A coding violation is excused (counted, not failed) while an injection
// episode is open (any injector control asserted, until the bus is idle again with the injectors released) or while
// the test declared an allowance with allow() (a reference node that corrupts its own frame on purpose). Error-frame
// structure and edge timing are excused only while the bus itself is forced (inj_dom or inj_rec); a local injection
// (rxd0..2) or an allowance leaves those checks active.
// Declared abort (DEC-176): a test that stops a transmitting node in the middle of a frame on purpose (INIT, safety stop)
// opens abort(1, why) before the stop and closes it with abort(0, ...) when the bus is idle again. While it is open, every
// violation found in the frame itself (states SOF and FRAME: the cut bit, the stuff or form error it makes) is excused
// and printed as a NOTE; the error frame of the other nodes that follows is checked as usual.
// Timing of the system environment (can_node.configure): nominal 80 tq of 25 ns, sample point 70 tq; data 2 Mbit/s
// (20 tq, sample point 16 tq) or 5 Mbit/s (8 tq, sample point 6 tq). The test configures the data rate through cfg_node.
module can_bus_monitor #(
  parameter int D_MAX = 0                  // largest one-way node delay of the bus model in ns
) (
  input wire bus,
  input wire inj_dom, inj_rec, rxd0, rxd1, rxd2
);
  int d_max = D_MAX;                       // the bus model raises it to its largest run-time delay
  import can_iso_pkg::*;

  // ---- timing configuration
  real tq_ns   = 25.0;
  real tn      = 2000.0, spn = 1750.0;             // nominal bit time and sample point
  real td      = 500.0,  spd = 400.0;              // data bit time and sample point
  real sjwn    = 250.0,  sjwd = 100.0;             // synchronization jump widths (nominal 10 tq, data 4 or 2 tq)
  real clk_dev = 0.0035;                           // largest node clock deviation (set by sys_env)
  int  data_mbit_n [3] = '{0, 0, 0};
  bit  niso_n [3] = '{0, 0, 0};
  bit  quiet = 0;                                  // a test may silence the per-violation lines (counts stay)
  string fail_tag = "TB FAIL [BUSMON]";            // the qualification bench renames it in its negative scenarios

  // ---- verdict counters
  int n_frames = 0, n_valid = 0, n_fd = 0, n_brs = 0, n_ackerr = 0, n_ef = 0, n_ovl = 0, n_glitch = 0;
  int n_ovl_bit [1:2] = '{0, 0};                // overload flags by the intermission bit in which they start
  int n_fail = 0, n_excused = 0, n_edges = 0, n_edges_chk = 0;
  real max_e_nom = 0.0, max_e_dat = 0.0;
  string allow_why = "";                           // non-empty: violations are excused with this reason
  string abort_why = "";                           // non-empty: a declared abort (see the header)
  int    n_abort = 0;                              // violations excused by a declared abort (also counted in n_excused)
  bit    allow_txconf = 0;

  // ---- decoded frames for the scoreboard of sys_env
  typedef struct {
    logic [28:0]  id29;
    bit           xtd, rtr, fdf, brs, esi;
    logic [3:0]   dlc;
    logic [511:0] data;
    bit           crc_ok, valid, acked, excused;
    real          t_sof, t_end;
  } rec_t;
  rec_t rec_q[$];
  int   rec_n = 0;

  // field access for the scoreboard of sys_env (hierarchical call)
  function automatic void get_rec(input int i, output logic [28:0] id29, output bit xtd, output bit rtr, output bit fdf,
                                  output bit brs, output logic [3:0] dlc, output logic [511:0] data, output bit valid,
                                  output bit excused, output real t_sof);
    id29 = rec_q[i].id29; xtd = rec_q[i].xtd; rtr = rec_q[i].rtr; fdf = rec_q[i].fdf; brs = rec_q[i].brs;
    dlc = rec_q[i].dlc; data = rec_q[i].data; valid = rec_q[i].valid; excused = rec_q[i].excused; t_sof = rec_q[i].t_sof;
  endfunction

  // ---- configuration tasks (called by sys_env)
  function automatic void cfg_node(input int n, input logic [31:0] opts, input int data_mbit);
    data_mbit_n[n] = data_mbit;
    niso_n[n] = opts[8];
    if (data_mbit == 5) begin td = 200.0; spd = 150.0; sjwd = 50.0; end
    else begin td = 500.0; spd = 400.0; sjwd = 100.0; end
    for (int i = 0; i < 3; i++)
      if (data_mbit_n[i] != 0 && data_mbit_n[i] != data_mbit)
        $display("BUSMON NOTE: nodes configured with different data bit rates (%0d and %0d Mbit/s); the monitor uses %0d",
                 data_mbit_n[i], data_mbit, data_mbit);
  endfunction
  function automatic void cfg_clock(input real dev);
    clk_dev = dev + 0.0005;
  endfunction
  function automatic void allow(input bit on, input string why);
    allow_why = on ? why : "";
    $display("BUSMON NOTE: allowance %s at %0.1f ns: %s", on ? "on" : "off", $realtime, why);
  endfunction
  function automatic void abort(input bit on, input string why);
    abort_why = on ? why : "";
    $display("BUSMON NOTE: declared abort %s at %0.1f ns: %s (excused so far %0d)", on ? "on" : "off", $realtime, why, n_abort);
  endfunction

  // ---- injection episodes
  wire inj_any   = inj_dom | inj_rec | rxd0 | rxd1 | rxd2;
  wire inj_force = inj_dom | inj_rec;
  bit  episode = 0;
  real t_force_end = -1.0e12;
  always @(posedge inj_any) episode = 1;
  always @(negedge inj_force) t_force_end = $realtime;

  // ---- state
  typedef enum int {M_INTEG, M_IDLE, M_SOF, M_FRAME, M_EF, M_IFS} mst_t;
  mst_t  mst = M_INTEG;
  iso_rx rx = new();                              // ISO decoder
  iso_rx rxn = new();                             // non-ISO decoder, used only while a node is configured non-ISO
  iso_rx d;                                       // the decoder that describes the frame
  bit    rx_alive = 0, rxn_alive = 0;
  real   bs = 0.0, tbit = 2000.0, tsp = 1750.0, anchor = 0.0, t_last_change = 0.0, t_sof = 0.0;
  bit    lvl = 1'b1, last_sample = 1'b1, synced = 0, dphase = 0, in_ackf = 0;
  int    dom_run = 0;                             // consecutive dominant samples up to the last sample
  int    n_niso_frames = 0;
  // error / overload frame
  int    ef_pre = 0, ef_post = 0, ef_rec = 0, ef_need = 6;
  bit    ef_dom_seen = 0, ef_force = 0, ef_from_data = 0;
  int    ifs_i = 0;
  rec_t  cur;

  initial begin
    rxn.niso_mode = 1;
    d = rx;
  end
  // debug trace of samples and edges inside a time window: +BUSMON_TRACE_T0=<ns> +BUSMON_TRACE_T1=<ns>
  real tr_t0 = -1.0, tr_t1 = -1.0;
  initial begin
    if ($value$plusargs("BUSMON_TRACE_T0=%f", tr_t0)) void'($value$plusargs("BUSMON_TRACE_T1=%f", tr_t1));
  end
  function automatic bit tr_on();
    return tr_t0 >= 0.0 && $realtime >= tr_t0 && $realtime <= tr_t1;
  endfunction
  // the monitor samples on edges; a periodic call keeps its records in time for the scoreboard
  initial forever begin
    #1000;
    advance($realtime);
  end
  real t_fall = 0.0;                              // time of the last recessive-to-dominant edge
  bit  pend = 0;                                  // a data-phase edge waiting for its verdict (see edge_check)
  real pend_t = 0.0, pend_e = 0.0, pend_tol = 0.0, pend_bs = 0.0;
  int  pend_samples = 0;
  function automatic void pend_fail();
    pend = 0;
    report($sformatf("edge recessive-to-dominant at %0.1f ns has phase error %0.1f ns in the data phase (tolerance %0.1f ns) and no error follows",
                     pend_t, pend_e, pend_tol), 1);
  endfunction
  bit  ef_dom_tv = 0, ef_dur_done = 0;

  function automatic bit forced_now();
    return inj_force || ($realtime - t_force_end) < 2.0 * tn;
  endfunction

  // structural = 1: error-frame structure or edge timing (excused only while the bus is forced)
  int n_fail_flag = 0;                            // failures of the flag length (qualification of the F-16 check)
  function automatic void report(input string what, input bit structural, input bit is_flag = 0);
    bit excuse;
    // a declared abort excuses the violations of the frame that is cut (not those of the error frame that follows)
    if (abort_why != "" && (mst == M_SOF || mst == M_FRAME)) begin
      n_excused++;
      n_abort++;
      $display("BUSMON NOTE: excused by the declared abort (%s): %s (t=%0.1f ns)", abort_why, what, $realtime);
      return;
    end
    // allow() and injection episodes excuse coding violations; structure and timing only a forced bus excuses
    excuse = structural ? (forced_now() || (mst == M_EF && ef_force)) : (episode || allow_why != "");
    if (excuse) n_excused++;
    else begin
      n_fail++;
      if (is_flag) n_fail_flag++;
      if (!quiet || n_fail <= 5) $display("%s %s (t=%0.1f ns)", fail_tag, what, $realtime);
    end
  endfunction

  function automatic void set_nominal();
    tbit = tn; tsp = spn; dphase = 0;
  endfunction

  function automatic void start_frame(input real te);
    bs = te; anchor = te; synced = 1;
    set_nominal();
    mst = M_SOF;
  endfunction

  // ts: sample time of the bit with the error; bs still the start of that bit. flag_at_tv: that dominant bit is the
  // first bit of the flag (EOF, delimiter, intermission) so 5 more flag bits are due, else 6 from the next bit.
  function automatic void start_ef(input real ts, input bit flag_at_tv, input bit is_ovl);
    mst = M_EF;
    ef_pre = dom_run; ef_post = 0; ef_rec = 0; ef_dom_seen = 0;
    ef_need = flag_at_tv ? 5 : 6;
    ef_dom_tv = (dom_run > 0) && !flag_at_tv; ef_dur_done = 0;
    ef_force = forced_now(); ef_from_data = dphase;
    if (pend) begin
      // F-16 position: the flag starts Phase_Seg2(N) after a data sample point (switch shift up to 2 tq, 6.6.21.3.1 and 7.3)
      real x, r;
      pend = 0;
      if (dphase) begin
        x = pend_t - (tn - spn);
        r = x - (pend_bs + spd);
        r = r - td * $floor(r / td + 0.5);
        if (r > 3.0 * tq_ns + 2.0 || r < -(1.0 * tq_ns + 2.0))
          report($sformatf("error flag edge at %0.1f ns is %0.1f ns away from Phase_Seg2(N) after a data sample point (F-16)", pend_t, r), 1, 1);
      end else pend_fail();
    end
    if (is_ovl) n_ovl++; else n_ef++;
    if (dphase) bs = ts + (tn - spn);             // F-16: nominal bit time after the sample point of the error
    else bs = bs + tbit;
    set_nominal();
  endfunction

  // completes the record pushed at the CRC field (valid: the seventh EOF bit was reached)
  function automatic void finish_rec(input bit valid);
    if (rec_q.size() == 0) return;
    rec_q[rec_q.size() - 1].valid = valid;
    rec_q[rec_q.size() - 1].acked = cur.acked;
    rec_q[rec_q.size() - 1].t_end = $realtime;
    rec_q[rec_q.size() - 1].excused = episode | (allow_why != "") | (abort_why != "");
  endfunction

  function automatic void begin_frame_bits();
    int ev;
    rx.reset(); rxn.reset();
    rx_alive = 1;
    rxn_alive = niso_n[0] | niso_n[1] | niso_n[2];
    d = rx;
    cur = '{default: 0};
    cur.t_sof = t_sof;
    n_frames++;
    mst = M_FRAME;
    ev = rx.push(1'b0);                           // the SOF bit
    if (rxn_alive) ev = rxn.push(1'b0);
  endfunction

  function automatic void frame_sample(input real ts, input bit b);
    int ev, evn;
    ev = rx_alive ? rx.push(b) : 0;
    evn = rxn_alive ? rxn.push(b) : 0;
    // keep the decoder that still accepts the bit stream (ISO and non-ISO differ only from the CRC field on)
    if (rx_alive && rxn_alive) begin
      if ((ev & EV_VIOL) && !(evn & EV_VIOL)) rx_alive = 0;
      else if ((evn & EV_VIOL) && !(ev & EV_VIOL)) rxn_alive = 0;
    end
    if (!rx_alive) begin d = rxn; ev = evn; end else d = rx;
    in_ackf = (ev & EV_ACKF) != 0;
    if (ev & EV_CRCOK) begin
      cur.id29 = d.id29; cur.xtd = d.ext; cur.rtr = d.rtr; cur.fdf = d.fd; cur.brs = d.brs; cur.esi = d.esi;
      cur.dlc = d.dlc; cur.data = d.data; cur.crc_ok = 1; cur.t_sof = t_sof;
      if (!rx_alive) n_niso_frames++;
      cur.t_end = $realtime;
      rec_q.push_back(cur);                       // the scoreboard checks the content as soon as the CRC field matched
      rec_n++;
      if (d.txconf != "" && !allow_txconf) report({"transmitter conformance:", d.txconf}, 0);
    end
    if (ev & EV_VIOL) begin
      if (d.viol_kind == V_ACK) n_ackerr++;
      else report($sformatf("frame coding: %s (frame from SOF at %0.1f ns)", d.viol_msg, t_sof), 0);
      if (cur.crc_ok) finish_rec(0);
      // the flags start at the following bit; a dominant EOF bit is the first bit of the flag itself
      start_ef(ts, b == 0 && d.eof_i > 0, 0);
      return;
    end
    if (ev & EV_BRS) begin bs = ts + (td - spd); tbit = td; tsp = spd; dphase = 1; n_brs++; end
    else if (ev & EV_NOM) begin bs = ts + (tn - spn); set_nominal(); end
    else bs = bs + tbit;
    if (ev & EV_DONE) begin
      n_valid++;
      if (d.fd) n_fd++;
      cur.acked = 1;
      finish_rec(1);
      if (ev & EV_OVL) begin
        report("overload flag after a valid frame (dominant seventh EOF bit)", 0);
        bs = bs - tbit;
        start_ef(ts, 1, 1);
      end else begin
        mst = M_IFS; ifs_i = 0;
      end
    end
  endfunction

  function automatic void ef_sample(input real ts, input bit b);
    if (forced_now()) ef_force = 1;
    if (!b) begin
      if (ef_dom_seen && ef_rec > 0) begin
        // a dominant bit inside the delimiter: the eighth bit gives a reactive overload, others a form error
        if (ef_rec == 7) begin
          report("overload flag at the last delimiter bit", 0);
          start_ef(ts, 1, 1);
        end else begin
          report($sformatf("dominant bit %0d of the error or overload delimiter", ef_rec + 1), 0);
          start_ef(ts, 1, 0);
        end
        return;
      end
      if (!ef_dom_seen && ef_rec > 0) begin       // the flag starts after recessive bits (CRC error, passive flag seen late)
        if (ef_rec > 6) report($sformatf("error flag starts %0d bits after the error", ef_rec), 1);
        ef_pre = 0; ef_need = 6;
      end
      ef_dom_seen = 1; ef_post++; ef_rec = 0;
    end else begin
      if (ef_dom_seen && ef_rec == 0) begin       // end of the dominant run: the flag length
        if (ef_post < ef_need && !ef_dom_tv)
          report($sformatf("dominant flag of %0d nominal bits after the error (at least %0d expected: 6-bit flag at the nominal rate)",
                           ef_post, ef_need), 1, 1);
        if (ef_post > 12 || ef_pre + ef_post > 17)
          report($sformatf("dominant run too long: %0d bits before and %0d after the error", ef_pre, ef_post), 1);
      end
      ef_rec++;
      if (ef_rec == 8) begin mst = M_IFS; ifs_i = 0; end
    end
    bs = bs + tbit;
  endfunction

  function automatic void ifs_sample(input real ts, input bit b);
    ifs_i++;
    if (!b && ifs_i < 3) begin
      n_ovl_bit[ifs_i]++;
      report($sformatf("overload flag in intermission bit %0d", ifs_i), 0);
      start_ef(ts, 1, 1);
      return;
    end
    if (!b) begin                                 // dominant third intermission bit: SOF
      t_sof = bs;
      bs = bs + tbit;
      begin_frame_bits();
      return;
    end
    bs = bs + tbit;
    if (ifs_i == 3) begin
      mst = M_IDLE;
      if (!inj_any) episode = 0;
    end
  endfunction

  function automatic void do_sample(input real ts);
    bit b;
    b = lvl;
    if (tr_on()) $display("BUSMON TRACE sample t=%0.1f bit=%b st=%s dphase=%b bs=%0.1f ph=%s k=%0d", ts, b, mst.name(), dphase, bs, d.ph.name(), d.k);
    dom_run = b ? 0 : dom_run + 1;
    case (mst)
      M_SOF: begin
        if (b) begin n_glitch++; mst = M_IDLE; end    // dominant shorter than the sample point: not an SOF
        else begin
          t_sof = bs;
          bs = bs + tbit;
          begin_frame_bits();
        end
      end
      M_FRAME: begin
        if (pend) begin
          pend_samples++;
          if (pend_samples > 7 || !dphase) pend_fail();
        end
        frame_sample(ts, b);
      end
      M_EF:    ef_sample(ts, b);
      M_IFS:   ifs_sample(ts, b);
      default: ;
    endcase
    last_sample = b;
    synced = 0;
  endfunction

  function automatic void advance(input real t);
    int guard;
    guard = 0;
    while ((mst == M_SOF || mst == M_FRAME || mst == M_EF || mst == M_IFS) && bs + tsp < t && guard < 100000) begin
      do_sample(bs + tsp);
      guard++;
    end
  endfunction

  function automatic void edge_check(input real te, input real e);
    real tol, ae;
    tol = (dphase ? (1.0 * tq_ns) : (3.0 * tq_ns + 2.0 * d_max)) + 2.0 + clk_dev * (te - anchor);
    ae = (e < 0.0) ? -e : e;
    n_edges_chk++;
    if (dphase) begin if (ae > max_e_dat) max_e_dat = ae; end
    else if (ae > max_e_nom) max_e_nom = ae;
    // a recessive-to-dominant edge far from the data bit grid may be the start of an error flag at the nominal rate by a
    // node that saw an error the wire does not show yet (F-16): the verdict waits for the violation that the flag makes
    if (ae > tol && dphase && !lvl && mst == M_FRAME && !pend) begin
      pend = 1; pend_t = te; pend_e = e; pend_tol = tol; pend_bs = bs; pend_samples = 0;
      return;
    end
    if (ae > tol)
      report($sformatf("edge %s at %0.1f ns has phase error %0.1f ns in the %s phase (tolerance %0.1f ns, state %s)",
                       lvl ? "dominant-to-recessive" : "recessive-to-dominant", te, e, dphase ? "data" : "nominal", tol,
                       mst.name()), 1);
  endfunction

  function automatic void on_edge(input real te, input bit nl);
    real e, sjw;
    advance(te);
    lvl = nl;
    if (!nl) t_fall = te;
    n_edges++;
    case (mst)
      M_INTEG: begin
        if (!nl && te - t_last_change >= 11.0 * tn && te > 1000.0) start_frame(te);
        t_last_change = te;
      end
      M_IDLE: if (!nl) start_frame(te);           // hard synchronization at SOF
      M_IFS: begin                                // hard synchronization on edges in the inter-frame space (7.3.5.1 c)
        if (!nl) begin bs = te; anchor = te; synced = 1; end
      end
      default: begin
        e = te - bs;
        // e is at most tsp (the samples before te were processed): an edge between the bit start and the sample point has a
        // positive phase error also behind the middle of the bit (7.3.5.2), an edge after the sample point a negative one
        if (tr_on()) $display("BUSMON TRACE edge t=%0.1f level=%b e=%0.1f st=%s last_sample=%b synced=%b", te, nl, e, mst.name(), last_sample, synced);
        // a dominant run that contains a detected violation holds an error or overload flag: at least 6 nominal bits
        if (nl && mst == M_EF && ef_dom_tv && !ef_dur_done) begin
          ef_dur_done = 1;
          if (te - t_fall < 6.0 * tn - (3.0 * tq_ns + 2.0 * d_max + 2.0 + clk_dev * 6.0 * tn))
            report($sformatf("dominant run of %0.1f ns holds the error (at least a 6-bit flag of %0.1f ns at the nominal rate expected)",
                             te - t_fall, 6.0 * tn), 1, 1);
        end
        if (!nl) begin
          if (last_sample && !synced) begin
            if (!(in_ackf && d.fd) && !(mst == M_EF && ef_from_data)) edge_check(te, e);
            // resynchronization limited by the SJW as in the nodes (7.3.5.4), so that an excused edge (forced bus)
            // moves the monitor as far as it moves a node
            sjw = dphase ? sjwd : sjwn;
            if (e >= -sjw && e <= sjw) bs = te;
            else if (e > 0.0) bs = bs + sjw;
            else bs = bs - sjw;
            anchor = te; synced = 1;
          end else if (mst != M_EF) edge_check(te, e);
        end else if (!(in_ackf && d.fd) && !(mst == M_EF && ef_from_data)) edge_check(te, e);
      end
    endcase
    t_last_change = te;
  endfunction

  always @(bus) begin
    if (bus === 1'b0 || bus === 1'b1) begin
      if (bus !== lvl) on_edge($realtime, bus);
    end
  end

  final begin
    advance($realtime);
    $display("BUSMON SUMMARY: frames=%0d valid=%0d fd=%0d brs=%0d ack_errors=%0d error_frames=%0d overloads=%0d glitches=%0d edges=%0d checked=%0d max_phase_nom=%0.1fns max_phase_data=%0.1fns niso_decoded=%0d excused=%0d fail=%0d",
             n_frames, n_valid, n_fd, n_brs, n_ackerr, n_ef, n_ovl, n_glitch, n_edges, n_edges_chk, max_e_nom, max_e_dat,
             n_niso_frames, n_excused, n_fail);
  end
endmodule

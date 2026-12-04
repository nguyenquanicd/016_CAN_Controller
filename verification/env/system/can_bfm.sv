`timescale 1ns/1ps
// Reference CAN FD node of the system testbench (not the DUT): a bus functional model written from ISO 11898-1:2024
// that shares only the coding package can_iso_pkg (qualified against verification/models/can_frame_model.py) with
// the bus monitor. It lets a test check a DUT against an independent transmitter and receiver instead of another
// copy of the same RTL.
// Bit timing (7.3): an own time-quantum clock (25 ns x (1 + DEV)), nominal 80 tq with the sample point at 70 tq and
// SJW 10 tq; data 20 tq / sample 16 tq / SJW 4 tq (2 Mbit/s) or 8 tq / 6 tq / 2 tq (5 Mbit/s); hard synchronization at
// SOF, resynchronization at recessive-to-dominant edges after a recessive sample, at most once per bit, never with a
// positive phase error while sending dominant, never as the transmitter of the data phase (7.3.5). The bit rate
// switches at the sample point of BRS and of the CRC delimiter, and after the sample point of an error in the data phase.
// Transmitter: arbitration on the non-stuff bits of the arbitration field (lost when it sends recessive and samples
// dominant), bit error elsewhere, ACK slot sent recessive and accepted dominant (FD: also one bit later), ACK error,
// automatic retransmission. No transmitter delay compensation: the loop delay must stay below the data sample point.
// Receiver: the streaming decoder of can_iso_pkg, ACK in the ACK slot when the CRC field matched, active error flag at
// the following bit (CRC error: first EOF bit for Classic frames, the fourth bit after the CRC delimiter for FD frames).
// Error and overload frames: 6-bit flag, wait for recessive, 7 more recessive bits, 3-bit intermission.
// Not modelled: error counters and the error-passive state (a test chooses err_passive), bus-off, overload requests.
module can_bfm #(
  parameter real TQ_NS = 25.0,
  parameter real DEV   = 0.0           // relative clock deviation of the model (0.001 = +0.1 %, slower clock)
) (
  output logic tx,
  input  wire  rx
);
  import can_iso_pkg::*;

  // ---- clock (runs only after configure)
  logic clk = 1'b0;
  bit   en = 0;
  initial forever begin
    wait (en);
    #(TQ_NS * (1.0 + DEV) / 2.0) clk = ~clk;
  end
  initial tx = 1'b1;

  // ---- configuration and test controls
  int  n_nom = 80, sp_nom = 70, sjw_nom = 10;
  int  n_dat = 20, sp_dat = 16, sjw_dat = 4;
  bit  ack_en = 1;                     // send ACK for frames with a matching CRC field
  bit  err_en = 1;                     // send error flags (0: a silent receiver)
  bit  err_passive = 0;                // 1: passive error flags (recessive)
  int  max_tx_tries = 16;
  // fault knobs, used only by the qualification of the bus monitor (tests/env_qual/tb_busmon_qual.sv)
  bit  fault_flag_data_rate = 0;      // send the error flag at the data bit rate (violates F-16)
  int  force_bit_error_at = -1;       // drive the inverse of this wire bit but compare with the right value

  // ---- statistics
  int  n_tx_ok = 0, n_tx_err = 0, n_arb_lost = 0, n_rx_ok = 0, n_rx_err = 0, n_flags = 0, n_ack_err = 0, n_ovl = 0;

  // ---- received frames
  typedef frame_rec_t bfm_rec_t;
  bfm_rec_t rxq[$];
  bfm_rec_t tx_log[$];                 // every frame queued by send (scoreboard of sys_env)

  // ---- frame to transmit
  bitq_t tw;                           // wire bits SOF..EOF (ACK slot recessive)
  bit    tw_stuff[$];                  // 1: the wire bit is a dynamic stuff bit
  int    tw_arb_end = 0;               // last wire index of the arbitration field
  bit    tx_pending = 0, tx_done = 0, tx_ok = 0;
  int    tx_tries = 0;

  // ---- protocol state
  typedef enum int {B_OFF, B_INTEG, B_IDLE, B_FRAME, B_CRCWAIT, B_FLAG, B_DELIM, B_IFS} bst_t;
  bst_t  st = B_OFF;
  iso_rx r = new();
  int    nb = 80, spb = 70, sjw = 10, tq = 0;
  bit    prev_rx = 1'b1, last_sample = 1'b1, synced = 0, dphase = 0, drive = 1'b1;
  bit    txing = 0;                    // transmitter of the current frame (arbitration not lost)
  int    ti = 0;                       // wire index of the bit being sent
  int    integ_cnt = 0, flag_cnt = 0, delim_cnt = 0, ifs_cnt = 0, crc_wait = 0;
  bit    ack_next = 0, flag_is_ovl = 0, sw_pending = 0;
  bit    idle_at_end = 0;     // the bus becomes idle at the end of the current bit (after its Phase_Seg2)
  // test stimulus: with a frame pending, start the SOF at the beginning of the third intermission bit (as a node with
  // a fast clock would appear); a pending receiver that samples it dominant must transmit its identifier from the next
  // bit without becoming a receiver (ISO 11898-1:2024 6.6.8)
  bit    early_sof = 0;
  real   t_sof = 0.0;

  // configure: data bit rate 2 or 5 Mbit/s; starts the clock and the bus integration (11 recessive bits)
  task automatic configure(input int data_mbit);
    if (data_mbit == 5) begin n_dat = 8; sp_dat = 6; sjw_dat = 2; end
    else begin n_dat = 20; sp_dat = 16; sjw_dat = 4; end
    nb = n_nom; spb = sp_nom; sjw = sjw_nom; tq = 0;
    st = B_INTEG; integ_cnt = 0;
    en = 1;
  endtask

  // mark the dynamic stuff bits of a wire sequence and find the end of the arbitration field (ISO 6.6.13.2; the
  // arbitration field ends with RTR/RRS for Classic and FD frames; IDE and FDF are compared as in can_frame_model.py)
  function automatic void analyse(input bit fd, input bit ext);
    int run, body, arb_body;
    bit last;
    tw_stuff.delete();
    run = 0; body = 0; last = 1'b1;
    arb_body = ext ? (fd ? 33 : 32) : (fd ? 14 : 13);
    tw_arb_end = 0;
    for (int i = 0; i < tw.size(); i++) begin
      if (run == 5) begin tw_stuff.push_back(1'b1); last = tw[i]; run = 1; continue; end
      tw_stuff.push_back(1'b0);
      run = (i > 0 && tw[i] == last) ? run + 1 : 1;
      last = tw[i];
      if (body == arb_body) tw_arb_end = i;
      body++;
    end
  endfunction

  // queue one frame; flip >= 0 inverts that wire bit before sending (an error made by the transmitter itself)
  task automatic send(input bit fd, input bit ext, input logic [28:0] id29, input bit rtr, input logic [3:0] dlc,
                      input logic [511:0] data, input bit brs, input bit esi, input int flip);
    tw = encode(fd, ext, id29, rtr, dlc, data, brs, esi, 1'b0, 1'b0);
    begin
      bfm_rec_t lg;
      lg = '{default: 0};
      lg.id29 = id29; lg.xtd = ext; lg.rtr = rtr; lg.fdf = fd; lg.brs = brs; lg.esi = esi; lg.dlc = dlc; lg.data = data;
      tx_log.push_back(lg);
    end
    analyse(fd, ext);
    if (flip >= 0 && flip < tw.size()) tw[flip] = ~tw[flip];
    tx_pending = 1; tx_done = 0; tx_ok = 0; tx_tries = 0;
  endtask

  // wire index of the first dynamic stuff bit at or after wire index idx of the queued frame (-1: none)
  function automatic int stuff_index(input int idx);
    for (int i = idx; i < tw_stuff.size(); i++) if (tw_stuff[i] && i <= tw.size() - 30) return i;
    return -1;
  endfunction

  task automatic wait_done(input int timeout_ns, output bit ok);
    int t;
    t = 0;
    while (!tx_done && t < timeout_ns) begin #1000; t += 1000; end
    ok = tx_done && tx_ok;
  endtask

  task automatic pop_rx(output bit got, output bfm_rec_t f);
    got = rxq.size() != 0;
    if (got) f = rxq.pop_front(); else f = '{default: 0};
  endtask

  // ---- bit-level engine
  function automatic void set_nominal_at_sp();
    nb = n_nom; spb = sp_nom; sjw = sjw_nom; dphase = 0;
    tq = sp_nom;                                   // the rest of this bit is nominal Phase_Seg2
  endfunction

  function automatic void start_flag(input bit is_ovl);
    if (dphase && !fault_flag_data_rate) set_nominal_at_sp();   // nominal after the sample point of the error (F-16)
    st = B_FLAG; flag_cnt = 0; flag_is_ovl = is_ovl; txing = 0; ack_next = 0;
    if (is_ovl) n_ovl++; else n_flags++;
  endfunction

  function automatic void tx_failed();
    n_tx_err++;
    tx_tries++;
    if (tx_tries >= max_tx_tries) begin tx_pending = 0; tx_done = 1; tx_ok = 0; end
  endfunction

  // decide the level for the bit that starts now
  function automatic void bit_start();
    drive = 1'b1;
    case (st)
      B_FRAME: begin
        if (txing && ti < tw.size()) drive = (ti == force_bit_error_at) ? ~tw[ti] : tw[ti];
        if (ack_next) begin drive = 1'b0; end
      end
      B_FLAG: drive = (err_passive && !flag_is_ovl) ? 1'b1 : 1'b0;
      default: drive = 1'b1;
    endcase
    tx = drive;
    synced = 0;
  endfunction

  function automatic void begin_frame(input bit as_tx);
    r.reset();
    st = B_FRAME; txing = as_tx; ti = 0; ack_next = 0;
    nb = n_nom; spb = sp_nom; sjw = sjw_nom; dphase = 0;
    t_sof = $realtime;
    if (as_tx) tx_tries = tx_tries;
  endfunction

  function automatic void frame_sample(input bit b);
    int ev;
    bit sent;
    // transmitter: arbitration and bit monitoring up to the CRC delimiter, ACK slot handled by the decoder
    if (txing && ti < tw.size() - 9) begin
      sent = tw[ti];
      if (sent != b) begin
        if (sent && !b && ti >= 1 && ti <= tw_arb_end && !tw_stuff[ti]) begin
          txing = 0; n_arb_lost++;                 // lost arbitration: continue as a receiver
        end else begin
          n_tx_err++; tx_tries++;
          if (tx_tries >= max_tx_tries) begin tx_pending = 0; tx_done = 1; tx_ok = 0; end
          start_flag(0);
          return;
        end
      end
    end
    if (txing) ti++;
    if (ack_next) ack_next = 0;
    ev = r.push(b);
    if (ev & EV_BRS) begin
      nb = n_dat; spb = sp_dat; sjw = sjw_dat; dphase = 1; tq = sp_dat;
    end
    if (ev & EV_NOM) set_nominal_at_sp();
    if (ev & EV_VIOL) begin
      if (r.viol_kind == V_ACK) begin
        if (txing) begin n_ack_err++; tx_failed(); start_flag(0); end
        else begin st = B_CRCWAIT; crc_wait = 0; end   // a receiver that saw no ACK: wait for the flags of others
        return;
      end
      if (!txing) n_rx_err++; else tx_failed();
      if (r.viol_kind == V_CRC || r.viol_kind == V_SBC) begin
        // CRC error: no ACK; flag from the first EOF bit (Classic) or the fourth bit after the CRC delimiter (FD)
        // (the flag starts at bit crc_wait + 1 after the CRC sequence; the CRC delimiter keeps the data bit time
        // up to its sample point)
        st = B_CRCWAIT; crc_wait = err_en ? (r.fd ? 4 : 3) : 0; sw_pending = dphase;
        return;
      end
      if (err_en) start_flag(0);
      else begin st = B_CRCWAIT; crc_wait = 0; end
      return;
    end
    // receiver ACK: the CRC delimiter was sampled and the CRC field matched
    if (!txing && ack_en && r.crc_ok && r.ph == r.P_ACK1 && r.ack_bits == 0) ack_next = 1;
    if (ev & EV_DONE) begin
      if (txing) begin
        n_tx_ok++; tx_pending = 0; tx_done = 1; tx_ok = 1;
      end else begin
        bfm_rec_t f;
        f.id29 = r.id29; f.xtd = r.ext; f.rtr = r.rtr; f.fdf = r.fd; f.brs = r.brs; f.esi = r.esi;
        f.dlc = r.dlc; f.data = r.data; f.t_sof = t_sof;
        rxq.push_back(f);
        n_rx_ok++;
      end
      txing = 0;
      if (ev & EV_OVL) start_flag(1);
      else begin st = B_IFS; ifs_cnt = 0; end
    end
  endfunction

  function automatic void sample(input bit b);
    case (st)
      B_INTEG: begin
        integ_cnt = b ? integ_cnt + 1 : 0;
        if (integ_cnt >= 11) idle_at_end = 1;
      end
      B_FRAME: frame_sample(b);
      B_CRCWAIT: begin
        // after a CRC error (or a silent receiver): wait, then flag; a silent receiver waits for bus idle
        if (sw_pending) begin set_nominal_at_sp(); sw_pending = 0; end
        if (crc_wait > 0) begin
          crc_wait--;
          if (crc_wait == 0) start_flag(0);
        end else begin
          integ_cnt = b ? integ_cnt + 1 : 0;
          if (integ_cnt >= 11) begin idle_at_end = 1; integ_cnt = 0; end
        end
      end
      B_FLAG: begin
        flag_cnt++;
        if (flag_cnt >= 6) begin st = B_DELIM; delim_cnt = 0; end
      end
      B_DELIM: begin
        // wait for the first recessive bit, then 7 more recessive bits
        if (b) begin
          delim_cnt++;
          if (delim_cnt == 8) begin st = B_IFS; ifs_cnt = 0; end
        end else if (delim_cnt == 7) start_flag(1);    // dominant at the last delimiter bit: overload
        else if (delim_cnt > 0) start_flag(0);         // form error in the delimiter
      end
      B_IFS: begin
        ifs_cnt++;
        if (!b && ifs_cnt < 3) start_flag(1);           // overload condition
        else if (!b) begin                             // dominant third intermission bit: SOF
          begin_frame(0);
          void'(r.push(1'b0));
          if (tx_pending) begin txing = 1; ti = 1; end   // send the identifier from the next bit, without SOF
        end else if (ifs_cnt == 2 && early_sof && tx_pending) begin
          idle_at_end = 1;                             // stimulus: SOF in the third intermission bit
        end else if (ifs_cnt == 3) begin
          idle_at_end = 1;                             // SOF may start only after the third intermission bit
        end
      end
      default: ;
    endcase
    last_sample = b;
  endfunction

  always @(posedge clk) begin
    bit edge_f, run_bit;
    int e;
    edge_f = prev_rx && !rx;
    prev_rx = rx;
    run_bit = 1;
    // hard synchronization (SOF) or start of an own transmission from idle
    if (idle_at_end && edge_f) begin
      // a falling edge in Phase_Seg2 of the last idle-condition bit: another node starts its SOF (hard sync)
      idle_at_end = 0; st = B_IDLE;
    end
    if (st == B_IDLE) begin
      if (edge_f) begin
        begin_frame(0); tq = 0; bit_start();
        if (tx_pending) begin txing = 1; ti = 0; bit_start(); end
      end else if (tx_pending) begin
        begin_frame(1); tq = 0; bit_start();
      end else begin
        run_bit = 0;
      end
    end else if (edge_f && last_sample && !synced && st != B_OFF && st != B_INTEG &&
                 !(txing && dphase)) begin
      // resynchronization (7.3.5.4); e in tq, positive: late edge, negative: early edge
      e = (tq < spb) ? tq : tq - nb;
      synced = 1;
      if (e > 0 && !(drive == 1'b0)) begin
        if (e <= sjw) tq = 0; else tq = tq - sjw;
      end else if (e < 0) begin
        if (-e <= sjw) begin tq = 0; bit_start(); synced = 1; end
        else tq = tq + sjw;
      end
    end
    if (st != B_OFF && run_bit) begin
      tq++;
      if (tq == spb) sample(rx);
      if (tq >= nb) begin
        tq = 0; synced = 0;
        if (idle_at_end) begin idle_at_end = 0; st = B_IDLE; run_bit = 0; drive = 1'b1; tx = 1'b1; end
        else bit_start();
      end
    end
  end

  final if (en)
    $display("BFM SUMMARY: tx_ok=%0d tx_err=%0d arb_lost=%0d rx_ok=%0d rx_err=%0d flags=%0d ack_errors=%0d overloads=%0d",
             n_tx_ok, n_tx_err, n_arb_lost, n_rx_ok, n_rx_err, n_flags, n_ack_err, n_ovl);
endmodule

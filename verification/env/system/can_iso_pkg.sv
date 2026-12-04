`timescale 1ns/1ps
// ISO 11898-1:2024 frame coding for the verification environment: CRC (6.6.4.4 and 6.6.11.5), frame layout of CBFF,
// CEFF, FBFF and FEFF (6.6.10, 6.6.11), dynamic stuffing (6.6.13.2), fixed stuffing and the stuff count (6.6.11.5,
// 6.6.13.3), ACK field and EOF (6.6.11.6, 6.6.11.7).
// Written from the standard text, not from the RTL of the controller. The encoder and the streaming decoder are
// qualified bit for bit against verification/models/can_frame_model.py (tests/unit/tb_iso_pkg_qual.sv).
// Users: the passive bus monitor (can_bus_monitor.sv) and the reference node (can_bfm.sv).
package can_iso_pkg;

  typedef bit bitq_t[$];

  // a received frame (reference node)
  typedef struct {
    logic [28:0]  id29;
    bit           xtd, rtr, fdf, brs, esi;
    logic [3:0]   dlc;
    logic [511:0] data;
    real          t_sof;
  } frame_rec_t;

  // Data length code to bytes (Table 4 and 6.6.10.4): Classic frames carry at most 8 bytes, remote frames none.
  function automatic int dlc_len(input bit fd, input bit rtr, input logic [3:0] dlc);
    if (!fd) return rtr ? 0 : ((dlc > 8) ? 8 : int'(dlc));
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

  // Stuff count: number of dynamic stuff bits modulo 8 in Gray code, followed by the even parity bit (Table 8)
  function automatic bit [3:0] sbc_code(input int count);
    case (count % 8)
      0: return 4'b0000;
      1: return 4'b0011;
      2: return 4'b0110;
      3: return 4'b0101;
      4: return 4'b1100;
      5: return 4'b1111;
      6: return 4'b1010;
      default: return 4'b1001;
    endcase
  endfunction

  // CRC generator polynomials without the x^n term (6.6.4.4: C599h, 3685Bh, 302899h) and the initial values
  // (CRC_15 zero; CRC_17 and CRC_21 a one in the most significant bit).
  function automatic bit [20:0] crc_poly(input int n);
    return (n == 15) ? 21'h4599 : (n == 17) ? 21'h1685B : 21'h102899;
  endfunction
  function automatic bit [20:0] crc_init(input int n);
    return (n == 15) ? 21'h0 : (n == 17) ? 21'h10000 : 21'h100000;
  endfunction
  function automatic bit [20:0] crc_step(input bit [20:0] r, input int n, input bit b);
    bit nxt;
    bit [20:0] mask;
    mask = (21'h1 << n) - 21'h1;
    nxt = b ^ r[n-1];
    r = (r << 1) & mask;
    if (nxt) r = r ^ crc_poly(n);
    return r;
  endfunction

  function automatic void push_val(ref bitq_t q, input logic [31:0] v, input int n);
    for (int i = n - 1; i >= 0; i--) q.push_back(v[i]);
  endfunction

  // Wire bits from SOF to the last EOF bit. id29: a base identifier in [28:18]. data byte i in data[8*i +: 8], sent
  // most significant bit first. ack = 1 puts a dominant ACK slot (a receiver acknowledged). esi, rrs: the bit values
  // as transmitted. The transmitter sends dominant r1, r0 and res (6.6.10.2, 6.6.11.3).
  function automatic bitq_t encode(input bit fd, input bit ext, input logic [28:0] id29, input bit rtr,
                                   input logic [3:0] dlc, input logic [511:0] data, input bit brs, input bit esi,
                                   input bit ack, input bit rrs);
    bitq_t body, wire_q, crcf;
    bit [20:0] r;
    int nb, n, run, cnt;
    bit last;
    body.push_back(1'b0);                                         // SOF
    push_val(body, id29[28:18], 11);
    if (ext) begin
      body.push_back(1'b1); body.push_back(1'b1);                // SRR, IDE
      push_val(body, id29[17:0], 18);
      if (fd) begin body.push_back(rrs); body.push_back(1'b1); body.push_back(1'b0); body.push_back(brs); body.push_back(esi); end
      else    begin body.push_back(rtr); body.push_back(1'b0); body.push_back(1'b0); end      // RTR, r1, r0
    end else begin
      if (fd) begin body.push_back(rrs); body.push_back(1'b0); body.push_back(1'b1); body.push_back(1'b0); body.push_back(brs); body.push_back(esi); end
      else    begin body.push_back(rtr); body.push_back(1'b0); body.push_back(1'b0); end      // RTR, IDE, r0
    end
    push_val(body, dlc, 4);
    nb = dlc_len(fd, rtr, dlc);
    for (int i = 0; i < nb; i++) push_val(body, data[8*i +: 8], 8);
    // dynamic stuffing; Classic: SOF to the end of the CRC sequence, a stuff bit may follow its last bit;
    // FD: SOF to the end of the data field, no dynamic stuff bit after its last bit (the fixed stuff bit follows)
    if (!fd) begin
      r = crc_init(15);
      foreach (body[i]) r = crc_step(r, 15, body[i]);
      push_val(body, r[14:0], 15);
    end
    run = 0; cnt = 0; last = 1'b1;
    foreach (body[i]) begin
      wire_q.push_back(body[i]);
      run = (i > 0 && body[i] == last) ? run + 1 : 1;
      last = body[i];
      if (run == 5 && (!fd || i != body.size() - 1)) begin
        wire_q.push_back(~last);
        last = ~last; run = 1; cnt++;
      end
    end
    if (fd) begin
      bit [3:0] sbc;
      sbc = sbc_code(cnt);
      n = (nb > 16) ? 21 : 17;
      r = crc_init(n);
      foreach (wire_q[i]) r = crc_step(r, n, wire_q[i]);         // the stuffed bit stream, dynamic stuff bits included
      for (int i = 3; i >= 0; i--) r = crc_step(r, n, sbc[i]);
      for (int i = 3; i >= 0; i--) crcf.push_back(sbc[i]);
      for (int i = n - 1; i >= 0; i--) crcf.push_back(r[i]);
      wire_q.push_back(~wire_q[wire_q.size() - 1]);               // fixed stuff bit before the stuff count
      foreach (crcf[i]) begin
        wire_q.push_back(crcf[i]);
        if ((i + 1) % 4 == 0 && i + 1 < crcf.size()) wire_q.push_back(~crcf[i]);
      end
    end
    wire_q.push_back(1'b1);                                       // CRC delimiter
    wire_q.push_back(ack ? 1'b0 : 1'b1);                          // ACK slot
    wire_q.push_back(1'b1);                                       // ACK delimiter
    for (int i = 0; i < 7; i++) wire_q.push_back(1'b1);           // EOF
    return wire_q;
  endfunction

  // Decoder events (a bit mask returned by push)
  localparam int EV_BRS   = 1;     // the bit was a recessive BRS bit: the data bit time starts after its sample point
  localparam int EV_NOM   = 2;     // the bit was the first CRC delimiter bit of a switched frame: nominal after its sample point
  localparam int EV_VIOL  = 4;     // a coding violation (kind in viol_kind); the decoder stops
  localparam int EV_DONE  = 8;     // the seventh EOF bit was recessive: the frame is complete
  localparam int EV_OVL   = 16;    // the seventh EOF bit was dominant: the frame is valid, a reactive overload follows
  localparam int EV_CRCOK = 32;    // the CRC field matched (identifier, control and data fields are trustworthy)
  localparam int EV_ACKF  = 64;    // the bit lies in the ACK field (ACK slot, second CRC delimiter or second ACK bit)
  localparam int EV_DATA  = 128;   // the bit was sampled with the data bit time

  typedef enum int {V_NONE = 0, V_STUFF, V_FORM, V_CRC, V_SBC, V_ACK} viol_t;

  // Streaming receiver of one frame: push one sampled bus bit per bit time, starting with the SOF bit.
  class iso_rx;
    // decoded fields
    bit           fd, ext, rtr, rrs, srr, r0, r1, res, brs, esi;
    logic [28:0]  id29;
    logic [3:0]   dlc;
    logic [511:0] data;
    int           nbytes, crc_n, dyn_cnt, ack_bits;
    bit [20:0]    crc_rx, crc_calc;
    bit [3:0]     sbc_rx;
    bit           crc_ok;
    // transmitter conformance (not an error for a receiver): SRR recessive, r1, r0, res and RRS dominant
    string        txconf;
    // non-ISO FD mode (Bosch CAN FD 1.0 as recalled, NOT from ISO 11898-1:2024 and not qualified against the Python
    // model): no stuff count, CRC_17/21 initial value zero over the stuffed stream, a fixed stuff bit before the CRC
    // sequence and after every fourth CRC bit.
    bit           niso_mode = 0;
    // status
    viol_t        viol_kind;
    string        viol_msg;
    int           wbit;            // wire bit index of the next bit (0 = SOF)
    bit           in_data_phase;
    // internal state
    typedef enum int {P_FIELD, P_CRCF, P_CRCDEL, P_ACK1, P_ACK1B, P_ACK2, P_ACKDEL, P_EOF, P_END} ph_t;
    ph_t          ph;
    int           k, data_start, data_end, run, j, eof_i;
    bit           last, stuff_due, fsb_due, in_dyn, x12, x32, dlc_known;
    bit [20:0]    crc15, crcfd;
    bit           crc_bits_q[$];

    function new();
      reset();
    endfunction

    function void reset();
      fd = 0; ext = 0; rtr = 0; rrs = 0; srr = 0; r0 = 0; r1 = 0; res = 0; brs = 0; esi = 0;
      id29 = '0; dlc = '0; data = '0; nbytes = 0; crc_n = 15; dyn_cnt = 0; ack_bits = 0;
      crc_rx = '0; crc_calc = '0; sbc_rx = '0; crc_ok = 0; txconf = "";
      viol_kind = V_NONE; viol_msg = ""; wbit = 0; in_data_phase = 0;
      ph = P_FIELD; k = 0; data_start = 1 << 20; data_end = 1 << 20; run = 0; j = 0; eof_i = 0;
      last = 1'b1; stuff_due = 0; fsb_due = 0; in_dyn = 1; x12 = 0; x32 = 0; dlc_known = 0;
      crc15 = crc_init(15); crcfd = '0;
      crc_bits_q.delete();
    endfunction

    function int nsbc();
      return niso_mode ? 0 : 4;
    endfunction

    function int violate(input viol_t kind, input string msg);
      viol_kind = kind;
      viol_msg = $sformatf("%s at wire bit %0d", msg, wbit);
      ph = P_END;
      return EV_VIOL;
    endfunction

    // one destuffed bit of the arbitration, control or data field (or of the Classic CRC sequence)
    function int field_bit(input bit b);
      int ev;
      ev = 0;
      if (k == 0) begin
        if (b) ev = violate(V_FORM, "recessive SOF");
      end else if (k <= 11) id29[28 - (k - 1)] = b;
      else if (k == 12) x12 = b;
      else if (k == 13) ext = b;
      else if (!ext) begin
        if (k == 14) begin
          fd = b;
          if (fd) rrs = x12; else begin rtr = x12; r0 = b; end
        end else if (fd) begin
          if (k == 15) res = b;
          else if (k == 16) begin brs = b; if (b) ev |= EV_BRS; end
          else if (k == 17) esi = b;
          else if (k <= 21) begin dlc[3 - (k - 18)] = b; if (k == 21) begin dlc_known = 1; data_start = 22; end end
        end else begin
          if (k <= 18) begin dlc[3 - (k - 15)] = b; if (k == 18) begin dlc_known = 1; data_start = 19; end end
        end
      end else begin
        if (k <= 31) id29[17 - (k - 14)] = b;
        else if (k == 32) x32 = b;
        else if (k == 33) begin
          fd = b; srr = x12;
          if (fd) rrs = x32; else begin rtr = x32; r1 = b; end
        end else if (fd) begin
          if (k == 34) res = b;
          else if (k == 35) begin brs = b; if (b) ev |= EV_BRS; end
          else if (k == 36) esi = b;
          else if (k <= 40) begin dlc[3 - (k - 37)] = b; if (k == 40) begin dlc_known = 1; data_start = 41; end end
        end else begin
          if (k == 34) r0 = b;
          else if (k <= 38) begin dlc[3 - (k - 35)] = b; if (k == 38) begin dlc_known = 1; data_start = 39; end end
        end
      end
      if (dlc_known && k == data_start - 1) begin
        nbytes = dlc_len(fd, rtr, dlc);
        data_end = data_start + 8 * nbytes;                           // first bit index after the data field
        crc_n = !fd ? 15 : (nbytes > 16) ? 21 : 17;
        if (ext && !srr) txconf = {txconf, " SRR dominant;"};
        if (!fd && (r0 || (ext && r1))) txconf = {txconf, " r1/r0 recessive;"};
        if (fd && res) txconf = {txconf, " res recessive;"};
        if (fd && rrs) txconf = {txconf, " RRS recessive;"};
      end
      if (k >= data_start && k < data_end) begin
        int bi;
        bi = k - data_start;
        data[8 * (bi / 8) + 7 - (bi % 8)] = b;
      end
      if (!fd && k >= data_end && k < data_end + 15) crc_rx[14 - (k - data_end)] = b;
      if (!fd && k < data_end) crc15 = crc_step(crc15, 15, b);
      k++;
      return ev;
    endfunction

    function int push(input bit b);
      int ev;
      ev = in_data_phase ? EV_DATA : 0;
      case (ph)
        P_FIELD: begin
          if (stuff_due) begin                                       // a dynamic stuff bit is due
            stuff_due = 0;
            if (b == last) begin ev |= violate(V_STUFF, "six equal bits"); wbit++; return ev; end
            dyn_cnt++;
            crc_bits_q.push_back(b);                                   // the FD CRC includes dynamic stuff bits
            last = b; run = 1;
            if (!in_dyn) ph = P_CRCDEL;                                // Classic: stuff bit after the last CRC bit
            wbit++;
            return ev;
          end
          run = (wbit > 0 && b == last) ? run + 1 : 1;
          last = b;
          crc_bits_q.push_back(b);                                   // the stuffed bit stream (used for FD frames)
          ev |= field_bit(b);
          if (ph == P_END) begin wbit++; return ev; end
          // end of the dynamically stuffed region
          if (fd && dlc_known && k == data_end) begin
            in_dyn = 0; ph = P_CRCF; fsb_due = 1; j = 0;
            crcfd = niso_mode ? 21'h0 : crc_init(crc_n);
            // the format is known only after FDF: the CRC of the stuffed stream is computed here from the kept bits
            foreach (crc_bits_q[i]) crcfd = crc_step(crcfd, crc_n, crc_bits_q[i]);
          end else if (!fd && dlc_known && k == data_end + 15) begin
            in_dyn = 0;
            if (run == 5) stuff_due = 1; else ph = P_CRCDEL;
            crc_calc = crc15;
            crc_ok = (crc_rx[14:0] == crc15[14:0]);
            if (!crc_ok) begin ev |= violate(V_CRC, $sformatf("CRC_15 %h expected %h", crc_rx[14:0], crc15[14:0])); wbit++; return ev; end
            ev |= EV_CRCOK;
          end else if (run == 5) stuff_due = 1;
        end
        P_CRCF: begin
          if (fsb_due) begin
            fsb_due = 0;
            if (b == last) begin ev |= violate(V_FORM, "fixed stuff bit equal to the preceding bit"); wbit++; return ev; end
            last = b;
          end else begin
            if (j < nsbc()) begin
              sbc_rx[3 - j] = b;
              crcfd = crc_step(crcfd, crc_n, b);
            end else crc_rx[crc_n - 1 - (j - nsbc())] = b;
            last = b;
            j++;
            if (j % 4 == 0 && j < nsbc() + crc_n) fsb_due = 1;
            if (j == nsbc() + crc_n) begin
              crc_calc = crcfd;
              if (!niso_mode && sbc_rx != sbc_code(dyn_cnt)) begin
                ev |= violate(V_SBC, $sformatf("stuff count %b expected %b (%0d dynamic stuff bits)", sbc_rx, sbc_code(dyn_cnt), dyn_cnt));
                wbit++; return ev;
              end
              crc_ok = ((crc_rx ^ crcfd) & ((21'h1 << crc_n) - 1)) == 0;
              if (!crc_ok) begin
                ev |= violate(V_CRC, $sformatf("CRC_%0d %h expected %h", crc_n, crc_rx, crcfd));
                wbit++; return ev;
              end
              ev |= EV_CRCOK;
              ph = P_CRCDEL;
            end
          end
        end
        P_CRCDEL: begin
          if (!b) ev |= violate(V_FORM, "dominant CRC delimiter");
          else begin
            if (fd && brs) ev |= EV_NOM;
            ph = P_ACK1;
          end
        end
        P_ACK1: begin
          ev |= EV_ACKF;
          if (!b) begin ack_bits = 1; ph = fd ? P_ACK2 : P_ACKDEL; end
          else if (fd) ph = P_ACK1B;                                 // FD: a second CRC delimiter bit is accepted
          else ev |= violate(V_ACK, "recessive ACK slot");
        end
        P_ACK1B: begin
          ev |= EV_ACKF;
          if (!b) begin ack_bits = 1; ph = P_ACK2; end
          else ev |= violate(V_ACK, "recessive ACK slot (two recessive bits after the CRC delimiter)");
        end
        P_ACK2: begin                                                // FD: up to two dominant ACK bits
          if (!b) begin ev |= EV_ACKF; ack_bits = 2; ph = P_ACKDEL; end
          else ph = P_EOF;                                           // this bit was the ACK delimiter
        end
        P_ACKDEL: begin
          if (!b) ev |= violate(V_FORM, "dominant ACK delimiter");
          else ph = P_EOF;
        end
        P_EOF: begin
          eof_i++;
          if (!b && eof_i < 7) ev |= violate(V_FORM, $sformatf("dominant EOF bit %0d", eof_i));
          else if (!b) begin ev |= EV_OVL | EV_DONE; ph = P_END; end
          else if (eof_i == 7) begin ev |= EV_DONE; ph = P_END; end
        end
        default: ;
      endcase
      if (ev & EV_BRS) in_data_phase = 1;
      if (ev & EV_NOM) in_data_phase = 0;
      wbit++;
      return ev;
    endfunction
  endclass

endpackage

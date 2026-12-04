`timescale 1ns/1ps
// Qualification of can_iso_pkg (the coding package of the bus monitor and of the reference node) against the
// independent Python frame model verification/models/can_frame_model.py (rows of its "vectors" command).
// For every row:
//  E1 the SV encoder gives the wire bits of the model, with and without a dominant ACK slot;
//  D1 the streaming decoder reads the acknowledged wire bits back: fields equal, CRC accepted, frame complete, no violation;
//  D2 the decoder reports a missing ACK (V_ACK) on the unacknowledged wire bits;
//  D3 every single bit flip from the bit after SOF to the ACK delimiter is reported as a violation; a flip in EOF bits 1..6
//     is a form violation and a flip in EOF bit 7 an overload (the frame stays valid).
// The run prints "QUAL PASS" with the counts, or "QUAL FAIL" lines.
module tb_iso_pkg_qual;
  import can_iso_pkg::*;
  int errors = 0, rows = 0, flips = 0, flip_det = 0;
  int kinds [6];

  function automatic bitq_t str2bits(input string s);
    bitq_t q;
    for (int i = 0; i < s.len(); i++) q.push_back(s[i] == "1");
    return q;
  endfunction

  function automatic string bits2str(input bitq_t q);
    string s;
    s = "";
    foreach (q[i]) s = {s, q[i] ? "1" : "0"};
    return s;
  endfunction

  // run the decoder over a wire bit sequence; returns the last event mask and the index of the bit with the event
  function automatic int decode(input iso_rx d, input bitq_t w, output int at, output int evall);
    int ev;
    d.reset();
    ev = 0; at = -1; evall = 0;
    foreach (w[i]) begin
      ev = d.push(w[i]);
      evall |= ev;
      if (ev & (EV_VIOL | EV_DONE)) begin at = i; return ev; end
    end
    return ev;
  endfunction

  initial begin
    string path, sdata, swa, swn;
    int fh, fd, ext, rtr, dlc, brs, n;
    logic [31:0] idb;
    logic [511:0] data;
    bitq_t wa, wn, ea, en;
    iso_rx d;
    int ev, at, evall;
    d = new();
    if (!$value$plusargs("VECTORS=%s", path)) begin $display("QUAL FAIL: no +VECTORS"); $finish; end
    fh = $fopen(path, "r");
    if (fh == 0) begin $display("QUAL FAIL: cannot open %s", path); $finish; end
    while (!$feof(fh)) begin
      n = $fscanf(fh, "%d %d %h %d %d %d %s %s %s\n", fd, ext, idb, rtr, dlc, brs, sdata, swa, swn);
      if (n != 9) break;
      rows++;
      data = '0;
      if (sdata != "-")
        for (int i = 0; i < sdata.len() / 2; i++) begin
          logic [7:0] b8;
          void'($sscanf(sdata.substr(2 * i, 2 * i + 1), "%h", b8));
          data[8 * i +: 8] = b8;
        end
      wa = str2bits(swa); wn = str2bits(swn);
      // E1
      ea = encode(fd, ext, idb[28:0], rtr, dlc[3:0], data, brs, 1'b0, 1'b1, 1'b0);
      en = encode(fd, ext, idb[28:0], rtr, dlc[3:0], data, brs, 1'b0, 1'b0, 1'b0);
      if (bits2str(ea) != swa) begin errors++; $display("QUAL FAIL E1 row %0d ack: SV %s model %s", rows, bits2str(ea), swa); end
      if (bits2str(en) != swn) begin errors++; $display("QUAL FAIL E1 row %0d noack", rows); end
      // D1
      ev = decode(d, wa, at, evall);
      if (!(ev & EV_DONE) || (ev & EV_VIOL) || at != wa.size() - 1 || !(evall & EV_CRCOK) || d.crc_ok !== 1'b1) begin
        errors++; $display("QUAL FAIL D1 row %0d: ev %h at %0d of %0d viol %s", rows, ev, at, wa.size(), d.viol_msg);
      end
      if (d.fd !== fd[0] || d.ext !== ext[0] || d.id29 !== idb[28:0] || (!fd && d.rtr !== rtr[0]) || d.dlc !== dlc[3:0] ||
          (fd && d.brs !== brs[0]) || d.txconf != "") begin
        errors++; $display("QUAL FAIL D1 row %0d fields: fd %b ext %b id %h rtr %b dlc %0d brs %b txconf '%s'", rows, d.fd, d.ext, d.id29, d.rtr, d.dlc, d.brs, d.txconf);
      end
      for (int i = 0; i < d.nbytes; i++)
        if (d.data[8 * i +: 8] !== data[8 * i +: 8]) begin errors++; $display("QUAL FAIL D1 row %0d byte %0d", rows, i); break; end
      if (fd && brs && !(evall & EV_BRS)) begin errors++; $display("QUAL FAIL D1 row %0d: no EV_BRS", rows); end
      if (fd && brs && !(evall & EV_NOM)) begin errors++; $display("QUAL FAIL D1 row %0d: no EV_NOM", rows); end
      if (!(fd && brs) && (evall & (EV_BRS | EV_NOM))) begin errors++; $display("QUAL FAIL D1 row %0d: rate switch without BRS", rows); end
      // D2
      ev = decode(d, wn, at, evall);
      if (!(ev & EV_VIOL) || d.viol_kind != V_ACK) begin errors++; $display("QUAL FAIL D2 row %0d: ev %h kind %0d", rows, ev, d.viol_kind); end
      // D3: single bit flips
      for (int p = 1; p < wa.size(); p++) begin
        bitq_t wf;
        wf = wa;
        wf[p] = ~wf[p];
        ev = decode(d, wf, at, evall);
        flips++;
        if (fd && p == wa.size() - 8) begin                          // FD ACK delimiter dominant: a two-bit ACK (6.6.11.6)
          if (ev & EV_VIOL) begin errors++; $display("QUAL FAIL D3 row %0d: FD two-bit ACK rejected (%s)", rows, d.viol_msg); end
          else flip_det++;
        end else if (p >= wa.size() - 7) begin                       // EOF bits
          if (p == wa.size() - 1) begin
            if (!(ev & EV_OVL) || (ev & EV_VIOL)) begin errors++; $display("QUAL FAIL D3 row %0d EOF7 flip: ev %h", rows, ev); end
            else flip_det++;
          end else if (!(ev & EV_VIOL) || d.viol_kind != V_FORM) begin errors++; $display("QUAL FAIL D3 row %0d EOF flip at %0d: ev %h", rows, p, ev); end
          else flip_det++;
        end else if (!(ev & EV_VIOL)) begin
          errors++; $display("QUAL FAIL D3 row %0d: flip at wire bit %0d of %0d not detected (ev %h)", rows, p, wa.size(), ev);
        end else begin
          flip_det++;
          kinds[d.viol_kind]++;
        end
      end
    end
    $fclose(fh);
    $display("QUAL SUMMARY: rows %0d, flips %0d detected %0d (stuff %0d form %0d crc %0d sbc %0d ack %0d)", rows, flips, flip_det,
             kinds[V_STUFF], kinds[V_FORM], kinds[V_CRC], kinds[V_SBC], kinds[V_ACK]);
    if (errors == 0 && rows > 0) $display("QUAL PASS: %0d rows", rows);
    else $display("QUAL FAIL: %0d errors", errors);
    $finish;
  end
endmodule

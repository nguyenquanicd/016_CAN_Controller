`timescale 1ns/1ps
// Testcase  : tb_covb_flt (implementation review 2026-12-21, coverage closure COV-B)
// Purpose   : m_canfd_flt against the element table of HDS 10.11.2 for both formats: type 0 inclusive range (never
//             matches with id1 > id2), type 1 dual identifier, type 2 classic mask (id2 is the mask), type 3 disabled
//             (never matches), element disabled, format mismatch (a base frame never matches an extended element and
//             the reverse), base identifiers compared on their 11 bits (the upper bits [28:18] of the 29-bit view).
//             Reference: the table rows written in this file, not the RTL. 4000 random and 40 directed cases.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py covb_flt
module tb_covb_flt;
  logic [28:0] id, id1, id2;
  logic        xtd, en, exml;
  logic [1:0]  typ;
  logic        match;
  int errors = 0, checks = 0;
  int n_type [0:3][0:1][0:1];          // cases per type, format and expected result

  m_canfd_flt dut (.i_id(id), .i_xtd(xtd), .i_elem_en(en), .i_elem_type(typ), .i_elem_id1(id1), .i_elem_id2(id2),
                   .i_elem_xtd(exml), .o_match(match));

  // HDS 10.11.2: the compared identifier is 29 bits (extended) or the 11 bits of a base frame
  function automatic logic expect_match();
    logic [28:0] a, b, m;
    if (!en || (xtd != exml)) return 1'b0;
    a = xtd ? id : {18'd0, id[28:18]};
    b = xtd ? id1 : {18'd0, id1[28:18]};
    m = xtd ? id2 : {18'd0, id2[28:18]};
    case (typ)
      2'd0: return (a >= b) && (a <= m);
      2'd1: return (a == b) || (a == m);
      2'd2: begin
        for (int i = 0; i < 29; i++) if (m[i] && (a[i] != b[i])) return 1'b0;
        return 1'b1;
      end
      default: return 1'b0;
    endcase
  endfunction

  task automatic check(input string tag);
    logic e;
    #1;
    e = expect_match();
    checks++;
    n_type[typ][xtd][e]++;
    if (match !== e) begin
      errors++;
      $display("FAIL %s type=%0d xtd=%b/%b en=%b id=%h id1=%h id2=%h match=%b expected %b", tag, typ, xtd, exml, en,
               id, id1, id2, match, e);
    end
  endtask

  initial begin
    // directed: every type in both formats, matching and not matching
    for (int f = 0; f < 2; f++) begin
      xtd = f[0]; exml = f[0]; en = 1;
      for (int t = 0; t < 4; t++) begin
        typ = t[1:0];
        // id inside [id1, id2], equal to id1, equal to id2, outside, id1 > id2
        id1 = f ? 29'h0123_4560 : {11'h120, 18'h0}; id2 = f ? 29'h0123_4570 : {11'h130, 18'h0};
        id = f ? 29'h0123_4568 : {11'h128, 18'h3FFFF}; check("inside");
        id = id1; check("eq_id1");
        id = id2; check("eq_id2");
        id = f ? 29'h0123_4571 : {11'h131, 18'h0}; check("above");
        id1 = f ? 29'h0123_4580 : {11'h140, 18'h0}; id = f ? 29'h0123_4575 : {11'h135, 18'h0}; check("id1_gt_id2");
      end
      // classic mask: masked bits differ (match), unmasked bit differs (no match)
      typ = 2'd2; id1 = f ? 29'h1555_5555 : {11'h555, 18'h0}; id2 = f ? 29'h1FFF_FF00 : {11'h7F0, 18'h0};
      id = f ? 29'h1555_55AA : {11'h55A, 18'h0}; check("mask_free_bits");
      id = f ? 29'h1555_5455 : {11'h545, 18'h0}; check("mask_bit_differs");
      // type 3 with an identifier equal to both identifiers of the element
      typ = 2'd3; id1 = 29'h0ABC_DEF0; id2 = id1; id = id1; check("type3_never");
      // disabled element and format mismatch with otherwise matching fields
      typ = 2'd1; en = 0; check("disabled");
      en = 1; exml = ~xtd; check("format_mismatch");
    end
    // random: types, formats, enables; identifiers drawn close together so that every outcome occurs
    for (int k = 0; k < 4000; k++) begin
      typ = $urandom_range(0, 3);
      xtd = $urandom_range(0, 1);
      exml = ($urandom_range(0, 9) == 0) ? ~xtd : xtd;
      en = ($urandom_range(0, 15) != 0);
      id1 = $urandom; id2 = $urandom; id = $urandom;
      if ($urandom_range(0, 1)) begin id2 = id1 + $urandom_range(0, 64) * (xtd ? 1 : (1 << 18)); id = id1 + $urandom_range(0, 80) * (xtd ? 1 : (1 << 18)); end
      if (typ == 2'd1 && $urandom_range(0, 1)) id = $urandom_range(0, 1) ? id1 : id2;
      if (typ == 2'd2 && $urandom_range(0, 1)) id = (id1 & id2) | ($urandom & ~id2);
      check("random");
    end
    for (int t = 0; t < 4; t++)
      for (int f = 0; f < 2; f++)
        if (t < 3 && (n_type[t][f][0] == 0 || n_type[t][f][1] == 0)) begin
          errors++; $display("FAIL coverage of the outcomes: type %0d format %0d match/no match %0d/%0d", t, f,
                             n_type[t][f][1], n_type[t][f][0]);
        end
    $display("CHECKS %0d", checks);
    $display("TB %s (%0d errors)", errors == 0 ? "PASS" : "FAIL", errors);
    $finish;
  end
endmodule

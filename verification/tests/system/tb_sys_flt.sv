`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Testcase  : tb_sys_flt (SYS-C-14 of section 15.5): receive filtering of N1.
// Config    : N1 holds a standard list (range, dual, mask, a rejecting element, a disabled element, a range with the
//             first identifier above the second) and an extended list; N0 and N2 send frames in turn that match, miss
//             or match two elements; then the no-match rule is changed to accept (ANMF).
// Checks    : C1 fill of Rx FIFO 0 and FIFO 1 of N1 after each frame (1 in the expected FIFO, 0 in the other, 0 and 0 for
//                a rejected frame)
//             C2 content of the stored element (check_rx), filter index and ANMF flag
// Not checked: that N1 acknowledges a frame it rejects. The other receiving node also acknowledges every frame, so the
//             completion of the sender does not show the ACK of N1. Dedicated Rx buffers and FIFO overflow are not
//             used.
// Replay    : python verification/env/run_system.py tb_sys_flt
module tb_sys_flt;
`include "sys_env.svh"
`include "sys_rx_env.svh"

  frame_t fr;
  int nfr = 0;
  int s;

  // Send fr and check where N1 stored it: exp_fifo 0, 1 or -1 (not stored)
  task automatic flt_case(input string tag, input frame_t f, input int exp_fifo, input int exp_idx, input bit exp_anmf);
    logic [31:0] r0, r1, w0, w1, w2;
    logic [511:0] d;
    logic got;
    s = (nfr % 2 == 0) ? 0 : 2;
    send_frame(s, 0, f, 16'(nfr));
    nfr++;
    #30000;
    n_apb_read(1, RX_F0_STS, r0);
    n_apb_read(1, RX_F1_STS, r1);
    chk(r0[18:12] == (exp_fifo == 0 ? 7'd1 : 7'd0), $sformatf("%s: FIFO 0 fill %0d, expected %0d", tag, r0[18:12], exp_fifo == 0 ? 1 : 0));
    chk(r1[18:12] == (exp_fifo == 1 ? 7'd1 : 7'd0), $sformatf("%s: FIFO 1 fill %0d, expected %0d", tag, r1[18:12], exp_fifo == 1 ? 1 : 0));
    if (exp_fifo >= 0) begin
      pop_fifo(1, exp_fifo, got, w0, w1, w2, d);
      chk(got, {tag, ": no element"});
      if (got) begin
        check_rx(tag, f, w0, w1, w2, d);
        chk(w1[30:24] == 7'(exp_idx), $sformatf("%s: filter index %0d, expected %0d", tag, w1[30:24], exp_idx));
        chk(w1[31] === exp_anmf, $sformatf("%s: ANMF %b, expected %b", tag, w1[31], exp_anmf));
      end
    end
  endtask

  initial begin
    #2000;
    fork
      n_configure(0, 32'd0, 2, 8'd0);
      n_configure(1, 32'd0, 2, 8'd0);
      n_configure(2, 32'd0, 2, 8'd0);
    join
    #40000;

    // N1: standard list of 7 elements, extended list of 3, no match = reject
    put_sf(1, 0, 1, 0, 11'h100, 11'h10F);        // 0 range, FIFO 0
    put_sf(1, 1, 2, 1, 11'h200, 11'h205);        // 1 dual, FIFO 1
    put_sf(1, 2, 1, 2, 11'h300, 11'h7F0);        // 2 mask (0x300 to 0x30F), FIFO 0
    put_sf(1, 3, 2, 0, 11'h108, 11'h118);        // 3 range, FIFO 1, overlaps element 0 in 0x108 to 0x10F
    put_sf(1, 4, 3, 1, 11'h400, 11'h401);        // 4 dual, reject
    put_sf(1, 5, 1, 3, 11'h500, 11'h5FF);        // 5 disabled type: never matches
    put_sf(1, 6, 1, 0, 11'h620, 11'h610);        // 6 range with the first identifier above the second: never matches
    put_ef(1, 0, 1, 0, 29'h00100000, 29'h001FFFFF);   // 0 range, FIFO 0
    put_ef(1, 1, 2, 2, 29'h1ABC0000, 29'h1FFF0000);   // 1 mask, FIFO 1
    put_ef(1, 2, 1, 1, 29'h0F000001, 29'h0F000002);   // 2 dual, FIFO 0
    cfg_rx(1, 32'd0, 7, 3, 2'd2, 2'd2, 16, 8, 0, 8, 4, 0);

    case_begin("SYS-C-14", "standard list: range, dual, mask, two matches, no match");
    flt_case("std range low edge 0x100", mk_std(11'h100, 4'd2, 1'b0), 0, 0, 0);
    flt_case("std range high edge 0x10F", mk_std(11'h10F, 4'd3, 1'b0), 0, 0, 0);
    flt_case("std two matches 0x10A (range 0 and range 3, first wins)", mk_std(11'h10A, 4'd2, 1'b0), 0, 0, 0);
    flt_case("std range 3 only 0x112", mk_std(11'h112, 4'd4, 1'b0), 1, 3, 0);
    flt_case("std above the range 0x119 rejected", mk_std(11'h119, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std below the range 0x0FF rejected", mk_std(11'h0FF, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std dual first 0x200", mk_std(11'h200, 4'd1, 1'b0), 1, 1, 0);
    flt_case("std dual second 0x205", mk_std(11'h205, 4'd2, 1'b0), 1, 1, 0);
    flt_case("std dual miss 0x201 rejected", mk_std(11'h201, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std mask match 0x304", mk_std(11'h304, 4'd2, 1'b0), 0, 2, 0);
    flt_case("std mask miss 0x31F rejected", mk_std(11'h31F, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std reject element 0x400", mk_std(11'h400, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std reject element 0x401", mk_std(11'h401, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std disabled element 0x500 does not match", mk_std(11'h500, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std range with first above second 0x615 does not match", mk_std(11'h615, 4'd2, 1'b0), -1, 0, 0);
    case_end();

    case_begin("SYS-C-14", "extended list and the separation of the two lists");
    flt_case("ext range low edge", mk_ext(29'h00100000, 4'd2, 1'b0), 0, 0, 0);
    flt_case("ext range high edge", mk_ext(29'h001FFFFF, 4'd3, 1'b0), 0, 0, 0);
    flt_case("ext above the range rejected", mk_ext(29'h00200000, 4'd2, 1'b0), -1, 0, 0);
    flt_case("ext mask match", mk_ext(29'h1ABC1234, 4'd2, 1'b0), 1, 1, 0);
    flt_case("ext mask miss rejected", mk_ext(29'h1ABD0000, 4'd2, 1'b0), -1, 0, 0);
    flt_case("ext dual second", mk_ext(29'h0F000002, 4'd2, 1'b0), 0, 2, 0);
    flt_case("ext dual miss rejected", mk_ext(29'h0F000003, 4'd2, 1'b0), -1, 0, 0);
    flt_case("ext frame with the identifier of a standard match 0x00000100 rejected", mk_ext(29'h00000100, 4'd2, 1'b0), -1, 0, 0);
    flt_case("std frame with an identifier of the extended list 0x100 still matches the standard list", mk_std(11'h100, 4'd2, 1'b0), 0, 0, 0);
    case_end();

    // No match accepted: standard into FIFO 1, extended into FIFO 0; the element carries ANMF and filter index 0
    cfg_rx(1, 32'd0, 7, 3, 2'd1, 2'd0, 16, 8, 0, 8, 4, 0);
    case_begin("SYS-C-14", "frames without a match accepted (ANMF)");
    flt_case("std without match into FIFO 1", mk_std(11'h700, 4'd2, 1'b0), 1, 0, 1);
    flt_case("ext without match into FIFO 0", mk_ext(29'h05000000, 4'd2, 1'b0), 0, 0, 1);
    flt_case("std match is unchanged by the rule, 0x100", mk_std(11'h100, 4'd2, 1'b0), 0, 0, 0);
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

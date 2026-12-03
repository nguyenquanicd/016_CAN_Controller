`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_sys_fderr (SYS-F-ERR, review finding F-16)
// Purpose   : an error detected in the FD data phase returns every node to the nominal bit time before its error
//             flag (ISO 11898-1:2024 6.6.21.3.1, Figures 30 and 31); the frame is repeated and stored once.
// Priority  : high - a node that signals its error flag at the data bit rate can hide the flag inside the ACK
//             field of the transmitter (found by tb_sys_rand_big seed 5, iteration 85): the transmitter reports
//             success while the receivers discard the frame (lost frame, data consistency violation).
// Config    : three nodes, fdoe+brse, nominal 500 kbit/s (2000 ns), data 2 Mbit/s (500 ns), no TDC, equal clocks.
// Flow      : N1 sends an FD frame with BRS and DLC 15. Starting in its data phase,
//             case A forces the receive pin of N0 dominant for 4 us (only N0 sees the fault, a receiver error);
//             case B forces the whole bus dominant for 4 us (bit error of the transmitter, stuff error of all).
// Checks    : C1 the longest dominant run after the fault (the error frame, with the 4 us fault in case B) lasts
//             6..12 nominal bits (11.5 us .. 28.5 us), not 6 data bits
//             C2 the error frame is followed by delimiter + intermission (8 + 3 bits, the first one can be partial,
//                so at least 10 whole nominal bits) before the repeat
//             C3 exactly two frames on the bus (the destroyed one and the repeat)
//             C4 N1 completes the buffer; C5 N0 and N2 store exactly one identical copy; C6 N1 TEC is 8 - 1 = 7
// Oracle    : ISO 11898-1:2024 6.6.21.3.1 (switch to nominal before the error flag), 6.6.5 (error flag of 6 bits,
//             superposition up to 12), 6.6.6 (delimiter 8 recessive bits), 6.6.7 (intermission 3 bits), 8.1.4.
// Defect    : data-phase timing kept for the error flag (before the F-16 fix the flag lasted 6 x 500 ns).
// Replay    : python verification/env/run_system.py tb_sys_fderr
// Waveform  : not captured (bus edge record in the log)
// ---------------------------------------------------------------------------------------------------------------
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
module tb_sys_fderr;
`include "sys_env.svh"

  localparam real NOM_NS = 2000.0;

  // Bus edges in a window after the fault: the longest dominant run (the error frame) and the recessive time from
  // its end to the next dominant edge (error delimiter + intermission before the repeated frame).
  real t_fall, t_rise, t_next;
  real  e_t [0:1023];
  logic e_v [0:1023];
  int   e_n = 0;
  real  w_from = -1.0, w_to = -1.0;
  // edge recorder of the window [w_from, w_to)
  always @(bus_level) if (w_from >= 0.0 && $realtime >= w_from && $realtime < w_to && e_n < 1024) begin
    e_t[e_n] = $realtime; e_v[e_n] = bus_level; e_n = e_n + 1;
  end
  task automatic watch_run(input real t_from, input real t_len);
    real best;
    e_n = 0; w_from = t_from; w_to = t_from + t_len;
    if ((t_from) > $realtime) #((t_from) - $realtime);
    e_t[0] = $realtime; e_v[0] = bus_level; e_n = 1;
    #(t_len);
    w_from = -1.0;
    e_t[e_n] = $realtime; e_v[e_n] = bus_level;
    best = 0.0; t_fall = -1.0; t_rise = -1.0; t_next = -1.0;
    for (int i = 0; i < e_n; i++)
      if (e_v[i] == 1'b0 && e_t[i+1] - e_t[i] > best) begin
        best = e_t[i+1] - e_t[i]; t_fall = e_t[i]; t_rise = e_t[i+1];
        t_next = -1.0;
        for (int j = i + 1; j < e_n; j++) if (e_v[j] == 1'b0) begin t_next = e_t[j]; break; end
      end
  endtask

  task automatic one_case(input string tag, input int kind);
    frame_t f;
    int fr0, tec, rec;
    real t_sof, t_inj;
    logic ok;
    f = mk_fd(11'h245, 4'd15, 1'b1);
    fr0 = frames_on_bus();
    n_put_tx(1, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'h0E00);
    n_tx_request(1, 32'd1);
    wait (bus.in_frame);
    t_sof = bus.frame_start[fr0 % 256];
    t_inj = t_sof + 25.0 * NOM_NS + 30.0 * 500.0;   // arbitration and control field, then 30 data bits
    fork
      watch_run(t_inj, 150000.0);
      begin
        if ((t_inj) > $realtime) #((t_inj) - $realtime);
        if (kind == 0) rxd0 = 1'b1; else inj_dom = 1'b1;
        #4000;
        rxd0 = 1'b0; inj_dom = 1'b0;
      end
    join
    $display("  %s: SOF %0.0f, fault %0.0f, error-frame dominant %0.0f..%0.0f (%0.0f ns), next SOF %0.0f (gap %0.0f ns)",
             tag, t_sof, t_inj, t_fall, t_rise, t_rise - t_fall, t_next, t_next - t_rise);
    chk(t_rise - t_fall >= 6.0 * NOM_NS - 500.0 && t_rise - t_fall <= 12.0 * NOM_NS + 4500.0,
        $sformatf("%s: error-frame dominant run %0.0f ns, expected 6..12 nominal bits (ISO 6.6.21.3.1, 6.6.5)", tag, t_rise - t_fall));
    // 8 delimiter + 3 intermission bits; the recessive edge does not resynchronize (ISO 7.3.5.1), so the first
    // recessive bit can be partial: at least 10 whole nominal bits follow the end of the flags
    chk(t_next > 0.0 && t_next - t_rise >= 10.0 * NOM_NS,
        $sformatf("%s: recessive %0.0f ns after the error flag, expected delimiter + intermission (>= 10 nominal bits)", tag, t_next - t_rise));
    n_wait_tx_done(1, 0, 3000000, ok);
    chk(ok, $sformatf("%s: N1 buffer 0 did not complete", tag));
    #40000;
    chk(frames_on_bus() - fr0 == 2, $sformatf("%s: %0d frames on the bus, expected the destroyed one and the repeat", tag, frames_on_bus() - fr0));
    expect_rx(0, $sformatf("%s N0", tag), f); expect_rx_empty(0, $sformatf("%s N0 single copy", tag));
    expect_rx(2, $sformatf("%s N2", tag), f); expect_rx_empty(2, $sformatf("%s N2 single copy", tag));
    n_ecnt(1, tec, rec);
    chk(tec == 7, $sformatf("%s: N1 TEC %0d, expected 8 - 1 = 7 (ISO 8.1.4)", tag, tec));
  endtask

  initial begin
    int tec, rec;
    #2000;
    fork
      n_configure(0, 32'h000000C0, 2, 8'd0);
      n_configure(1, 32'h000000C0, 2, 8'd0);
      n_configure(2, 32'h000000C0, 2, 8'd0);
    join
    #40000;
    case_begin("SYS-F-ERR", "error in the FD data phase: nominal error flag, repeat, single copy");
    one_case("A rx-only", 0);
    // let the counters return: 7 successful frames from N1
    for (int i = 0; i < 7; i++) begin
      frame_t h;
      h = mk_std(11'h7F7, 4'd1, 1'b0);
      send_frame(1, 7, h, 16'hFFFF);
      #30000;
      expect_rx(0, "heal N0", h); expect_rx(2, "heal N2", h);
    end
    n_ecnt(1, tec, rec);
    chk(tec == 0, $sformatf("N1 TEC %0d after 7 frames, expected 0", tec));
    one_case("B bus", 1);
    case_end();
    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #200000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

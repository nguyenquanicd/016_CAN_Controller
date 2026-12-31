`timescale 1ns/1ps
// Arbitration sweep of m_canfd_bsp (REQ-FUNC-004, REQ-FUNC-016, REQ-FUNC-022, REQ-TS-002; review 2026-12-25).
// The frame engine competes with a second transmitter that this testbench plays from the independent encoder
// can_iso_pkg. The sweep covers every ordered pair of the six frame types (Classic base/extended data and remote
// frames, FD base/extended frames) at every bit at which the two frames can differ in the arbitration:
//   identifier bits 28..18, RTR/SRR/RRS, IDE, identifier bits 17..0, RTR/RRS of extended frames, FDF.
// Each point runs with four identifier patterns (long dominant run, long recessive run, alternating, random), with a
// common SOF and with the SOF of the other node joined in the third intermission bit.
// Sequence of a case: a "dirty" frame (extended FD, ESI = BRS = 1, or Classic without FD; random data) fills the receive registers; the own
// frame waits; both frames start together; the loser of the own side offers its frame again and it must be sent.
// Checks, all from the standard and the encoder:
//   wire    every bit that the DUT drives (own bits up to the loss, then recessive, dominant ACK)
//   result  exactly one result: arbitration lost, cancel with dar, success for the winner
//   err     no error event and no error counter event of either role
//   rx      the loser stores the frame of the winner: the complete record, unused bits and bytes are zero
//   ts      the received frame carries the time of the SOF that the node sent
//   retry   the frame is sent again after the lost arbitration, bit by bit
// Builds without FD frames or without remote frames (parameters FD_EN, RTR_EN): the own frame types are those of the
// build; a remote frame that wins against a node without remote frames is acknowledged but not stored (REQ-FUNC-002).
module tb_bsp_arb_sweep #(parameter int FD_EN = 1, parameter int RTR_EN = 1);
  import can_iso_pkg::*;
  localparam int W = 32 * (4 + 64 / 4);
  localparam int NT = 6;

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  logic sample = 0, tx_point = 0, sample_val = 1, stim = 1;
  logic tx_valid = 0, tt_valid = 0, dar = 0, passive = 0;
  logic [W-1:0] tx_frame = '0;
  logic [31:0] ts_tx = 0, ts_rx = 0;
  logic can_tx, ready, tt_ready;
  logic r_v, r_ok, r_can, r_err, r_arb, t_v, t_ok, t_can, t_err, t_arb;
  logic [31:0] r_ts;
  logic rx_valid, e_start, e_rx, e_tx, ok_rx, ok_tx;
  logic [W-1:0] rx_frame;
  logic [2:0] e_code;

  m_canfd_bsp #(.PARA_CANFD_FD_EN(FD_EN), .PARA_CANFD_RTR_EN(RTR_EN)) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1),
    .i_cfd_ctrl_init(1'b0), .i_cfd_ctrl_fdoe(1'b1), .i_cfd_ctrl_brse(1'b1), .i_cfd_ctrl_niso(1'b0),
    .i_cfd_ctrl_pxd(1'b0), .i_cfd_ctrl_mon(1'b0), .i_cfd_ctrl_rest(1'b0), .i_cfd_ctrl_lbk_int(1'b0),
    .i_cfd_ctrl_lbk_ext(1'b0), .i_cfd_ctrl_dar(dar), .i_cfd_ctrl_tdc_ena(1'b0), .i_cfd_ctrl_ovl_en(1'b0),
    .i_cfd_dom_cfg_dom_lim(8'hFF), .i_tx_permit(1'b1), .i_rx_frame_full_can(1'b0),
    .i_tx_timestamp_can(ts_tx), .i_rx_timestamp_can(ts_rx), .i_tx_result_ready_can(1'b1),
    .i_tt_ref_result_ready_can(1'b1), .i_err_passive(passive), .i_bus_off(1'b0),
    .i_sample(sample), .i_sample_val(sample_val), .i_rx_sync(stim & can_tx), .i_sync_edge(1'b0),
    .i_pwr_silent(1'b0), .i_pwr_reinteg(1'b0), .i_tdc_err_rx(1'b1), .i_tx_point(tx_point), .i_data_phase(1'b0), .i_timing_cfg_valid(1'b1),
    .i_btl_cfg_fix_event(1'b0), .i_tdc_active(1'b0), .i_tdc_bit_err(1'b0),
    .i_tx_frame_valid_can(tx_valid), .i_tx_frame_can(tx_frame),
    .i_tx_trigger_tag_valid_can(1'b0), .i_tx_trigger_buf_can(6'd0),
    .i_tx_trigger_window_seq_can(32'd0), .i_tt_window_seq_can(32'd0),
    .o_tx_frame_ready_can(ready), .i_tt_ref_frame_valid_can(tt_valid), .i_tt_ref_frame_can(tx_frame),
    .o_tt_ref_frame_ready_can(tt_ready),
    .o_rx_frame_valid_can(rx_valid), .o_rx_frame_can(rx_frame), .o_can_tx(can_tx),
    .o_tx_result_valid(r_v), .o_tx_result_success(r_ok), .o_tx_result_cancel(r_can),
    .o_tx_result_err(r_err), .o_tx_result_arb_lost(r_arb), .o_tx_result_timestamp(r_ts),
    .o_tt_ref_result_valid(t_v), .o_tt_ref_result_success(t_ok), .o_tt_ref_result_cancel(t_can),
    .o_tt_ref_result_err(t_err), .o_tt_ref_result_arb_lost(t_arb),
    .o_evt_rx_err(e_rx), .o_evt_tx_err_count(e_tx), .o_evt_rx_success(ok_rx), .o_evt_tx_success(ok_tx),
    .o_err_start(e_start), .o_err_code(e_code));

  // ---- observations of the current phase
  int n_res, n_rx, n_err, n_okrx, n_oktx;
  logic [3:0] res;                     // {success, cancel, err, arbitration lost}
  logic res_tt;
  logic [2:0] code;
  logic [W-1:0] rx_rec;
  logic clr = 0;
  always @(posedge clk) begin
    if (clr) begin n_res <= 0; n_rx <= 0; n_err <= 0; n_okrx <= 0; n_oktx <= 0; res <= 0; res_tt <= 0; code <= 0; end
    else begin
      if (r_v) begin n_res <= n_res + 1; res <= {r_ok, r_can, r_err, r_arb}; res_tt <= 0; end
      if (t_v) begin n_res <= n_res + 1; res <= {t_ok, t_can, t_err, t_arb}; res_tt <= 1; end
      if (rx_valid) begin n_rx <= n_rx + 1; rx_rec <= rx_frame; end
      if (e_start || e_rx || e_tx) n_err <= n_err + 1;
      if (e_start) code <= e_code;
      if (ok_rx) n_okrx <= n_okrx + 1;
      if (ok_tx) n_oktx <= n_oktx + 1;
    end
    if (tx_valid && ready) tx_valid <= 1'b0;
    if (tt_valid && tt_ready) tt_valid <= 1'b0;
  end

  // ---- one nominal bit: transmit point, bus settles, sample point
  task automatic cell_bit(input bit s, output bit d);
    @(negedge clk) tx_point = 1;
    @(negedge clk) begin tx_point = 0; stim = s; d = can_tx; end
    @(negedge clk) begin sample = 1; sample_val = s & can_tx; end
    @(negedge clk) sample = 0;
    @(negedge clk) ;
  endtask
  task automatic idle_bits(input int n);
    bit d;
    repeat (n) cell_bit(1'b1, d);
  endtask
  task automatic clear_obs();
    @(negedge clk) clr = 1;
    @(negedge clk) clr = 0;
  endtask
  task automatic do_reset();
    tx_valid = 0; tt_valid = 0; stim = 1; rst_n = 0;
    repeat (4) @(negedge clk);
    rst_n = 1;
    idle_bits(14);
  endtask

  // ---- frames
  typedef struct { int t; bit fd, ext, rtr, brs, esi; logic [28:0] id; logic [3:0] dlc; logic [511:0] data; } frm_t;
  string tname [NT] = '{"CBFF-D", "CBFF-R", "CEFF-D", "CEFF-R", "FBFF", "FEFF"};
  function automatic frm_t mk(input int t, input logic [28:0] id);
    frm_t f;
    f.t = t;
    f.fd = (t >= 4); f.ext = (t == 2 || t == 3 || t == 5); f.rtr = (t == 1 || t == 3);
    f.id = f.ext ? id : {id[28:18], 18'd0};
    f.dlc = 4'($urandom_range(0, ($urandom_range(0, 9) == 0) ? 15 : 8));
    f.brs = f.fd & 1'($urandom); f.esi = f.fd & 1'($urandom);
    for (int i = 0; i < 16; i++) f.data[32*i +: 32] = $urandom;
    return f;
  endfunction
  function automatic bitq_t wire_of(input frm_t f);
    return encode(f.fd, f.ext, f.id, f.rtr, f.dlc, f.data, f.brs, f.esi, 1'b0, 1'b0);
  endfunction
  // Tx element or complete Rx record; a Tx element of a data frame keeps the bytes beyond the DLC
  function automatic logic [W-1:0] rec_of(input frm_t f, input logic [31:0] ts, input bit is_rx);
    logic [W-1:0] r;
    r = '0;
    r[28:0] = f.id; r[29] = f.rtr; r[30] = f.ext; r[31] = f.esi;
    r[32+16 +: 4] = f.dlc; r[32+20] = f.brs; r[32+21] = f.fd;
    r[64 +: 32] = ts;
    for (int i = 0; i < 64; i++)
      if (!is_rx || i < dlc_len(f.fd, f.rtr, f.dlc)) r[128 + 8*i +: 8] = f.data[8*i +: 8];
    return r;
  endfunction
  // arbitration position of a wire index: 0..10 identifier 28..18, 11 RTR/SRR/RRS, 12 IDE, 13..30 identifier 17..0,
  // 31 RTR/RRS of an extended frame, 32 FDF, -1 outside the arbitration
  function automatic int pos_of(input frm_t f, input bitq_t w, input int idx);
    int run, b; bit last;
    run = 0; b = 0; last = 1;
    for (int i = 0; i < idx; i++) begin
      if (run == 5) begin run = 1; last = w[i]; continue; end
      run = (i > 0 && w[i] == last) ? run + 1 : 1; last = w[i]; b++;
    end
    if (run == 5) return -1;
    b = b - 1;                                      // without SOF
    if (b < 0) return -1;
    if (b <= 12) return b;
    if (!f.ext) return (b == 13) ? 32 : -1;
    return (b <= 32) ? b : -1;
  endfunction

  // ---- result bookkeeping
  int fails [string], kinds [string];
  int hit_lose [NT][NT][33], hit_win [NT][NT][33];
  int cases = 0, bad = 0, shown = 0;
  string where;
  bit case_bad;
  task automatic flag(input string kind, input string detail);
    string k;
    k = {kind, "  ", where};
    if (fails.exists(k)) fails[k]++; else fails[k] = 1;
    case_bad = 1;
    if (shown < 40 || kind == "result" || (kind == "retry")) begin shown++; $display("FAIL %s: %s", k, detail); end
  endtask

  // send the own frame on a free bus and compare the wire
  task automatic run_retry(input bitq_t own, input bit tt, input string kind);
    bit d;
    int wrong;
    wrong = -1;
    clear_obs();
    foreach (own[i]) begin
      cell_bit(i != own.size() - 9, d);
      if (d != own[i] && wrong < 0) wrong = i;
    end
    if (wrong >= 0) flag(kind, $sformatf("wire bit %0d differs", wrong));
    else if (n_res != 1 || res != 4'b1000 || res_tt != tt || n_err != 0 || n_rx != 0)
      flag(kind, $sformatf("results %0d %b, errors %0d, rx %0d", n_res, res, n_err, n_rx));
  endtask

  task automatic run_case(input frm_t foi, input frm_t fw, input bit join_sof, input bit tt);
    bitq_t own, oth, dirty;
    frm_t fd, fo;
    int n, dif, p, wrong, len;
    bit d, lose, c_lost, e, s;
    logic [W-1:0] exp_rec;
    fo = foi;
    if (tt) fo.esi = fo.fd & passive;               // a TT reference message has no ESI request
    own = wire_of(fo); oth = wire_of(fw);
    dif = -1;
    for (int i = 0; i < own.size() && i < oth.size() && dif < 0; i++) if (own[i] != oth[i]) dif = i;
    if (dif < 0) return;
    p = pos_of(fo, own, dif);
    if (p < 0 || p > 32) return;                    // same header: both transmitters go on, not an arbitration
    lose = own[dif];
    where = $sformatf("own %s other %s", tname[fo.t], tname[fw.t]);
    where = {where, p <= 10 ? " at ID_A" : p == 11 ? " at RTR/SRR" : p == 12 ? " at IDE" : p <= 30 ? " at ID_B" :
             p == 31 ? " at RTR2" : " at FDF"};
    if (lose) hit_lose[fo.t][fw.t][p]++; else hit_win[fo.t][fw.t][p]++;
    cases++;
    case_bad = 0;
    // dirty frame, the own frame is offered while it is on the bus
    fd = mk((FD_EN == 1) ? 5 : 2, 29'($urandom)); fd.dlc = 4'd8; fd.brs = fd.fd; fd.esi = fd.fd;
    dirty = wire_of(fd);
    ts_rx = $urandom; ts_tx = $urandom;
    foreach (dirty[i]) begin
      cell_bit(dirty[i], d);
      if (i == 1) begin tx_frame = rec_of(fo, 32'd0, 1'b0); if (tt) tt_valid = 1; else tx_valid = 1; end
    end
    clear_obs();
    idle_bits(join_sof ? 2 : 3);
    ts_rx = $urandom;
    // contention
    c_lost = 0; wrong = -1;
    len = lose ? oth.size() : own.size();
    for (int i = 0; i < len; i++) begin
      s = c_lost ? 1'b1 : oth[i];
      if (!lose && i == own.size() - 9) s = 1'b0;   // acknowledge of the winner
      cell_bit(s, d);
      if (!c_lost && s && !d) c_lost = 1;
      if (i == 0 && join_sof) e = 1'b1;
      else if (!lose || i <= dif) e = own[i];
      else e = (i != oth.size() - 9);
      if (d != e && wrong < 0) wrong = i;
      // offer the frame again as the Tx handler does
      if (lose && !dar && !tt && i == dif + 2) tx_valid = 1;
    end
    if (wrong >= 0) flag("wire", $sformatf("bit %0d (arbitration ends at %0d of %0d), id %h/%h", wrong, dif, len, fo.id, fw.id));
    if (n_err != 0) flag("err", $sformatf("%0d error events, code %0d", n_err, code));
    if (n_res != 1 || res_tt != tt || res != (lose ? (dar ? 4'b0100 : 4'b0001) : 4'b1000))
      flag("result", $sformatf("%0d results, last %b", n_res, res));
    if (lose) begin
      if (n_rx != ((fw.rtr && RTR_EN == 0) ? 0 : 1) || n_okrx != 1)
        flag("rx-count", $sformatf("%0d frames, %0d success events", n_rx, n_okrx));
      else if (n_rx == 1) begin
        exp_rec = rec_of(fw, ts_tx, 1'b1);
        if (rx_rec[28:0] !== exp_rec[28:0]) flag("rx-id", $sformatf("%h expected %h", rx_rec[28:0], exp_rec[28:0]));
        if (rx_rec[30:29] !== exp_rec[30:29]) flag("rx-xtd-rtr", $sformatf("%b expected %b", rx_rec[30:29], exp_rec[30:29]));
        if (rx_rec[31] !== exp_rec[31]) flag("rx-esi", $sformatf("%b expected %b", rx_rec[31], exp_rec[31]));
        if (rx_rec[53] !== exp_rec[53]) flag("rx-fdf", $sformatf("%b expected %b", rx_rec[53], exp_rec[53]));
        if (rx_rec[52] !== exp_rec[52]) flag("rx-brs", $sformatf("%b expected %b", rx_rec[52], exp_rec[52]));
        if (rx_rec[51:48] !== exp_rec[51:48]) flag("rx-dlc", $sformatf("%h expected %h", rx_rec[51:48], exp_rec[51:48]));
        if (rx_rec[95:64] !== exp_rec[95:64]) flag("rx-ts", $sformatf("%h expected %h", rx_rec[95:64], exp_rec[95:64]));
        n = dlc_len(fw.fd, fw.rtr, fw.dlc);
        for (int i = 0; i < 64; i++)
          if (rx_rec[128 + 8*i +: 8] !== exp_rec[128 + 8*i +: 8]) begin
            flag(i < n ? "rx-data" : "rx-tail", $sformatf("byte %0d of %0d is %h", i, n, rx_rec[128 + 8*i +: 8]));
            break;
          end
      end
      if (!dar && !tt && !case_bad) begin
        idle_bits(3);
        run_retry(own, 1'b0, "retry");
      end
    end else if (n_rx != 0) flag("rx-count", "the winner stored a frame");
    if (case_bad) begin bad++; do_reset(); end
    else idle_bits(passive ? 12 : 4);
  endtask

  function automatic logic [28:0] pattern(input int k);
    case (k)
      0: return 29'h0000_0000 | (29'($urandom) & 29'h0040_1000);
      1: return 29'h1FFF_FFFF & ~(29'($urandom) & 29'h0080_0100);
      2: return 29'h1555_5555 ^ (29'($urandom) & 29'h0F03_C0F0);
      default: return 29'($urandom);
    endcase
  endfunction

  // frame types that the build sends (own) and that may be on its bus (other)
  function automatic bit own_ok(input int t);
    return (t < 4 || FD_EN == 1) && (!(t == 1 || t == 3) || RTR_EN == 1);
  endfunction
  function automatic bit oth_ok(input int t);
    return t < 4 || FD_EN == 1;
  endfunction
  int part, parts, seedv, miss;
  int cnt = 0;
  initial begin
    logic [28:0] ida, idb, msk;
    frm_t fo, fw;
    if (!$value$plusargs("PART=%d", part)) part = 0;
    if (!$value$plusargs("PARTS=%d", parts)) parts = 1;
    if (!$value$plusargs("SEED=%d", seedv)) seedv = 1;
    void'($urandom(seedv * 1000 + part));
    do_reset();
    // k = 0..28: the identifiers differ first at identifier bit 28-k; k = 29: equal identifiers
    for (int k = 0; k < 30; k++)
      for (int a = 0; a < NT; a++)
        for (int b = 0; b < NT; b++)
          for (int pat = 0; pat < 4; pat++)
            for (int dir = 0; dir < 2; dir++)
              for (int jn = 0; jn < 2; jn++) begin
                if (!own_ok(a) || !oth_ok(b)) continue;
                cnt++;
                if (cnt % parts != part) continue;
                ida = pattern(pat);
                if (k < 29) begin
                  msk = (29'd1 << (28 - k)) - 29'd1;
                  ida[28-k] = dir[0];
                  idb = (ida & ~msk) | (29'($urandom) & msk);
                  idb[28-k] = ~dir[0];
                end else idb = ida;
                fo = mk(a, ida); fw = mk(b, idb);
                if (k >= 11 && k < 29 && !(fo.ext && fw.ext)) continue;
                dar = ($urandom_range(0, 7) == 0);
                passive = ($urandom_range(0, 7) == 0);
                if (passive && fo.fd) fo.esi = 1;    // an error-passive transmitter sends ESI recessive
                run_case(fo, fw, jn[0], (jn == 0) && ($urandom_range(0, 7) == 0));
              end
    // completeness of the matrix (only of an unsplit run)
    miss = 0;
    if (parts == 1)
      for (int a = 0; a < NT; a++)
        for (int b = 0; b < NT; b++)
          for (int p = 0; p < 33 && own_ok(a) && oth_ok(b); p++) begin
            bit ea, eb, ra, rb, da, db;           // level of both frames at p with the same identifier
            ea = (a == 2 || a == 3 || a == 5); eb = (b == 2 || b == 3 || b == 5);
            ra = (a == 1 || a == 3); rb = (b == 1 || b == 3);
            if (p <= 10 || (p >= 13 && p <= 30)) begin
              if (p > 10 && !(ea && eb)) continue;
              if (hit_lose[a][b][p] == 0 || hit_win[a][b][p] == 0) begin miss++; $display("NOT HIT %s %s pos %0d", tname[a], tname[b], p); end
            end else begin
              da = 0; db = 0;
              case (p)
                11: begin da = ea | ra; db = eb | rb; end
                12: if ((ea | ra) == (eb | rb)) begin da = ea; db = eb; end
                31: if (ea && eb) begin da = ra; db = rb; end
                default: if (ea == eb && ra == rb) begin da = (a >= 4); db = (b >= 4); end
              endcase
              if (da && !db && hit_lose[a][b][p] == 0) begin miss++; $display("NOT HIT lose %s %s pos %0d", tname[a], tname[b], p); end
              if (!da && db && hit_win[a][b][p] == 0) begin miss++; $display("NOT HIT win %s %s pos %0d", tname[a], tname[b], p); end
            end
          end
    foreach (fails[k]) begin                        // totals per kind of failure
      string kd; kd = "";
      for (int i = 0; i < k.len() && k.getc(i) != " "; i++) kd = {kd, string'(k.getc(i))};
      if (kinds.exists(kd)) kinds[kd] += fails[k]; else kinds[kd] = fails[k];
    end
    foreach (kinds[k]) $display("KIND %6d x %s", kinds[k], k);
    foreach (fails[k]) $display("SUMMARY %5d x %s", fails[k], k);
    if (bad == 0 && miss == 0 && cases > 0) $display("TB PASS: %0d cases, matrix complete", cases);
    else $display("TB FAIL: %0d cases, %0d failed, %0d matrix points not hit", cases, bad, miss);
    $finish;
  end
endmodule

`timescale 1ns/1ps
// Testcase  : tb_cova_mram (implementation review 2026-12-21, coverage closure COV-A)
// Purpose   : m_canfd_mram against HDS "Internal client arbitration" (DEC-090, REQ-MSG-022), BUG-210 (range rejection),
//             DEC-063 (ram_flt and fault address), the Message RAM ECC flags (SM-07, PARA_CANFD_SAF_RAM_EN) and the access
//             watchdog (PARA_CANFD_SAF_WDT_EN, cfd_mram_wdt).
//   Phase 1  constrained-random traffic of the Rx, Tx and TT clients (random addresses, some above 2^AW, reads and
//            writes, random RAM latency 0..3, random request gaps), checked every clock against a reference model:
//            the grant is the first pending client from the round-robin pointer (reset Rx, after each acknowledged or
//            rejected word the client after the owner, TT wraps to Rx); the external port carries the owner's address,
//            direction and data and is low for at least one clock between two words; each request gets exactly one
//            acknowledge, only to its owner; a rejected address gives err, ram_flt with the address and no external
//            request; read data come from the RAM; without PARA_CANFD_TT_EN a TT request is never served.
//   Phase 2  ECC flags (RAM_EN = 1: cor -> client err_cor and ecc_cor event, unc -> client err/err_unc and ecc_unc
//            event; RAM_EN = 0: ignored).
//   Phase 3  access watchdog (WDT_EN = 1): an access without acknowledge completes after the limit with err, ram_wdt,
//            ram_flt and the fault address (Tx read: tx_fetch_timeout); limit 0 acts as 1; auto enable; disabled ->
//            the access waits for the RAM.
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py cova_mram_<name>
module tb_cova_mram;
  parameter integer TT_EN = 1;
  parameter integer WDT_EN = 0;
  parameter integer RAM_EN = 0;
  parameter integer AW = 10;
  parameter integer SEED = 1;
  parameter integer E2E = 0;       // PARA_CANFD_SAF_E2E_BUILD (SM-08 request signature)
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;

  // random clients (r_*, phase 1) and directed clients (d_*, other phases) share the ports through dir_mode
  logic [2:0]  r_req = 0, r_we = 0, d_req = 0, d_we = 0;
  logic [31:0] r_addr [3], r_wdata [3], d_addr [3], d_wdata [3];
  bit          dir_mode = 1;
  logic [2:0]  c_req, c_we;
  logic [31:0] c_addr [3], c_wdata [3];
  always_comb begin
    c_req = dir_mode ? d_req : r_req; c_we = dir_mode ? d_we : r_we;
    for (int c = 0; c < 3; c++) begin
      c_addr[c] = dir_mode ? d_addr[c] : r_addr[c]; c_wdata[c] = dir_mode ? d_wdata[c] : r_wdata[c];
    end
  end
  logic [2:0]  c_ack, c_err, c_cor, c_unc;
  logic [31:0] c_rdata [3];
  logic        m_req, m_we, m_ack, m_ack_auto = 0, m_ack_man = 0, m_cor = 0, m_unc = 0;
  logic [AW-1:0] m_addr;
  logic [31:0] m_wdata, m_rdata;
  logic [3:0]  m_be;
  logic        wdt_en = 0, wdt_auto = 0;
  logic [15:0] wdt_lim = 0;
  logic        ev_flt, ev_wdt, ev_cor, ev_unc, ev_fto, ev_e2e;
  int          n_e2e = 0;
  always @(posedge clk) if (ev_e2e) n_e2e++;
  logic [31:0] fault_addr;
  logic [31:0] ram [0:(1 << AW) - 1];

  m_canfd_mram #(.PARA_CANFD_MRAM_AW(AW), .PARA_CANFD_TT_EN(TT_EN), .PARA_CANFD_SAF_WDT_EN(WDT_EN),
                 .PARA_CANFD_SAF_RAM_EN(RAM_EN), .PARA_CANFD_SAF_E2E_BUILD(E2E)) dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n),
    .i_rx_req(c_req[0]), .i_rx_we(c_we[0]), .i_rx_addr(c_addr[0]), .i_rx_wdata(c_wdata[0]),
    .o_rx_ack(c_ack[0]), .o_rx_rdata(c_rdata[0]), .o_rx_err(c_err[0]), .o_rx_err_cor(c_cor[0]), .o_rx_err_unc(c_unc[0]),
    .i_tx_req(c_req[1]), .i_tx_we(c_we[1]), .i_tx_addr(c_addr[1]), .i_tx_wdata(c_wdata[1]),
    .o_tx_ack(c_ack[1]), .o_tx_rdata(c_rdata[1]), .o_tx_err(c_err[1]), .o_tx_err_cor(c_cor[1]), .o_tx_err_unc(c_unc[1]),
    .i_tt_req(c_req[2]), .i_tt_we(c_we[2]), .i_tt_addr(c_addr[2]), .i_tt_wdata(c_wdata[2]),
    .o_tt_ack(c_ack[2]), .o_tt_rdata(c_rdata[2]), .o_tt_err(c_err[2]), .o_tt_err_cor(c_cor[2]), .o_tt_err_unc(c_unc[2]),
    .o_mram_req(m_req), .o_mram_we(m_we), .o_mram_addr(m_addr), .o_mram_wdata(m_wdata), .o_mram_be(m_be),
    .i_mram_ack(m_ack), .i_mram_rdata(m_rdata), .i_mram_err_cor(m_cor), .i_mram_err_unc(m_unc),
    .i_wdt_en(wdt_en), .i_wdt_auto_en(wdt_auto), .i_wdt_limit(wdt_lim),
    .o_ram_flt_event(ev_flt), .o_ram_wdt_event(ev_wdt), .o_ecc_cor_event(ev_cor), .o_ecc_unc_event(ev_unc),
    .o_tx_fetch_timeout(ev_fto), .o_e2e_event_bus(ev_e2e), .o_fault_addr(fault_addr));

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL %s t=%0t", label, $time); end
    else $display("CHECK ok   %s", label);
  endtask

  // ------------------------------------------------------------ RAM model (phase 1): ack after lat clocks
  int lat = 0, lcnt = 0;
  bit ram_auto = 1;           // phase 1/2: the model acknowledges; phase 3: held by the test
  assign m_rdata = ram[m_addr];
  assign m_ack = ram_auto ? m_ack_auto : m_ack_man;
  always @(posedge clk) begin
    if (ram_auto && m_req && !m_ack_auto) begin
      if (lcnt >= lat) begin m_ack_auto <= 1; lcnt <= 0; if (m_we) ram[m_addr] = m_wdata; end
      else lcnt <= lcnt + 1;
    end else m_ack_auto <= 0;
  end

  // ------------------------------------------------------------ reference model and scoreboard
  int ptr_m = 0, owner = -1, n_grant [3] = '{0, 0, 0}, n_rej [3] = '{0, 0, 0};
  int n_ack_c [3] = '{0, 0, 0}, n_req_c [3] = '{0, 0, 0}, bad_ack = 0, bad_port = 0, bad_data = 0;
  int bad_rej = 0, bad_bubble = 0, rot_seen [3][3];
  bit owner_rej = 0;
  logic [31:0] exp_rd [3];
  logic [2:0] pend;
  function automatic int first_from(input int p, input logic [2:0] v);
    for (int k = 0; k < 3; k++) if (v[(p + k) % 3]) return (p + k) % 3;
    return -1;
  endfunction
  // checked at the negedge: the state of the previous rising edge is stable
  bit model_on = 0;
  always @(negedge clk) if (model_on && rst_n) begin
    pend = c_req & {(TT_EN == 1), 2'b11};
    // acknowledges: one per request, only to the owner, the clock after the RAM acknowledge or the rejection
    for (int c = 0; c < 3; c++) if (c_ack[c]) begin
      n_ack_c[c]++;
      if (c != owner) bad_ack++;
      if (c_err[c] != owner_rej || (owner_rej && (!ev_flt || fault_addr != c_addr[c]))) bad_rej++;
      if (!c_err[c] && !c_we[c] && c_rdata[c] != exp_rd[c]) bad_data++;
    end
    if (|c_ack) begin
      if (m_req) bad_bubble++;
      ptr_m = (owner + 1) % 3; owner = -1;
    end
  end
  // grant decision: sampled just before the rising edge
  always @(posedge clk) if (model_on && rst_n) begin
    if (dut.reg_mram_state == 2'd0 && owner < 0) begin
      int g;
      g = first_from(ptr_m, c_req & {(TT_EN == 1), 2'b11});
      if (g >= 0) begin
        owner = g; n_grant[g]++;
        rot_seen[ptr_m][g]++;
        owner_rej = (c_addr[g][31:AW] != 0);
        if (owner_rej) n_rej[g]++;
        else exp_rd[g] = c_we[g] ? 32'h0 : ram[c_addr[g][AW-1:0]];
      end
    end
  end
  // the external port carries the owner's request while it is up
  always @(negedge clk) if (model_on && m_req) begin
    if (owner < 0 || owner_rej || m_addr != c_addr[owner][AW-1:0] || m_we != c_we[owner] || (m_we && m_wdata != c_wdata[owner]) ||
        m_be != 4'hF) bad_port++;
  end

  // ------------------------------------------------------------ clients: hold the request until the acknowledge
  int gap [3] = '{0, 0, 0};
  bit traffic = 0;
  always @(posedge clk) begin
    for (int c = 0; c < 3; c++) begin
      if (r_req[c] && c_ack[c]) begin
        r_req[c] <= 1'b0; gap[c] <= ($urandom_range(0, 3) == 0) ? $urandom_range(4, 24) : $urandom_range(0, 2);
      end else if (traffic && !r_req[c]) begin
        if (gap[c] > 0) gap[c] <= gap[c] - 1;
        else if ($urandom_range(0, 3) != 0) begin
          r_req[c] <= 1'b1; n_req_c[c]++;
          r_we[c] <= 1'($urandom_range(0, 1));
          r_addr[c] <= ($urandom_range(0, 15) == 0) ? (32'(1 << AW) + $urandom_range(0, 255)) : $urandom_range(0, (1 << AW) - 1);
          r_wdata[c] <= $urandom;
        end
      end
    end
    if (traffic && $urandom_range(0, 15) == 0) lat = $urandom_range(0, 3);
  end

  // ------------------------------------------------------------ directed helpers (phases 2 and 3)
  task automatic one_access(input int c, input bit we, input logic [31:0] a, output bit got_ack, output bit got_err,
                            output bit got_cor, output bit got_unc, output logic [31:0] rd, input int maxw);
    @(negedge clk); d_we[c] = we; d_addr[c] = a; d_wdata[c] = 32'hA5A5_0000 | a; d_req[c] = 1;
    got_ack = 0; got_err = 0; got_cor = 0; got_unc = 0; rd = 0;
    for (int k = 0; k < maxw && !got_ack; k++) begin
      @(negedge clk);
      if (c_ack[c]) begin got_ack = 1; got_err = c_err[c]; got_cor = c_cor[c]; got_unc = c_unc[c]; rd = c_rdata[c]; end
    end
    d_req[c] = 0; @(negedge clk);
  endtask
  int n_flt = 0, n_wdt = 0, n_cor = 0, n_unc = 0, n_fto = 0;
  logic [31:0] last_fault;
  always @(posedge clk) begin
    if (ev_flt) begin n_flt++; last_fault = fault_addr; end
    if (ev_wdt) n_wdt++; if (ev_cor) n_cor++; if (ev_unc) n_unc++; if (ev_fto) n_fto++;
  end
  task automatic clr_ev; n_flt = 0; n_wdt = 0; n_cor = 0; n_unc = 0; n_fto = 0; last_fault = 32'hFFFF_FFFF; endtask

  bit a, e, co, un;
  logic [31:0] rd;
  int t0;
  initial begin
    void'($urandom(SEED));
    for (int k = 0; k < (1 << AW); k++) ram[k] = 32'h5000_0000 | k;
    for (int c = 0; c < 3; c++) begin r_addr[c] = 0; r_wdata[c] = 0; d_addr[c] = 0; d_wdata[c] = 0; end
    for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) rot_seen[i][j] = 0;
    repeat (3) @(negedge clk); rst_n = 1;
    // ---- HDS example 1: all three requests at reset release
    @(negedge clk); d_req = 3'b111; d_we = 0; d_addr[0] = 1; d_addr[1] = 2; d_addr[2] = 3;
    begin
      int order [$];
      for (int k = 0; k < 60 && order.size() < (TT_EN ? 3 : 2); k++) begin
        @(negedge clk);
        for (int c = 0; c < 3; c++) if (c_ack[c]) begin order.push_back(c); d_req[c] = 0; end
      end
      chk(TT_EN ? (order.size() == 3 && order[0] == 0 && order[1] == 1 && order[2] == 2) :
                  (order.size() == 2 && order[0] == 0 && order[1] == 1), "example 1: grants Rx, Tx, TT in turn from reset");
    end
    d_req = 0; repeat (5) @(negedge clk);
    // ---- phase 1: random traffic against the model
    rst_n = 0; repeat (2) @(negedge clk); rst_n = 1; ptr_m = 0; owner = -1; @(negedge clk);
    dir_mode = 0; model_on = 1; traffic = 1;
    repeat (6000) @(negedge clk);
    traffic = 0;
    repeat (40) @(negedge clk);
    model_on = 0; dir_mode = 1;
    $display("INFO grants rx %0d tx %0d tt %0d, rejections %0d/%0d/%0d", n_grant[0], n_grant[1], n_grant[2], n_rej[0],
             n_rej[1], n_rej[2]);
    chk(bad_ack == 0 && bad_port == 0 && bad_data == 0, $sformatf("random traffic: grant order, owner-only acknowledge, port fields and read data (%0d/%0d/%0d)",
        bad_ack, bad_port, bad_data));
    chk(bad_bubble == 0, "external request low in the clock of each client acknowledge (one idle clock, REQ-MSG-022)");
    chk(bad_rej == 0, "err only for an address above 2^AW, with ram_flt and the full address as fault address");
    chk(n_ack_c[0] == n_grant[0] && n_ack_c[1] == n_grant[1] && n_ack_c[2] == n_grant[2],
        "one acknowledge per granted request");
    chk(n_rej[0] > 0 && n_rej[1] > 0 && (TT_EN == 0 || n_rej[2] > 0), "range rejections seen for every client");
    begin
      int miss = 0;
      // without TT the pointer is Rx only at reset (it moves to Rx after a TT completion only)
      for (int p = 0; p < 3; p++) for (int g = 0; g < 3; g++)
        if ((TT_EN == 1 || (g != 2 && p != 0)) && rot_seen[p][g] == 0) miss++;
      chk(miss == 0, "every reachable (pointer, granted client) pair seen");
    end
    if (TT_EN == 0) chk(n_grant[2] == 0 && n_ack_c[2] == 0, "PARA_CANFD_TT_EN = 0: TT requests never served");
    // ---- phase 2: ECC flags
    repeat (5) @(negedge clk); clr_ev(); lat = 0;
    m_cor = 1; one_access(0, 0, 32'h10, a, e, co, un, rd, 20); m_cor = 0;
    chk(a && !e && co == (RAM_EN == 1) && n_cor == (RAM_EN == 1 ? 1 : 0), "correctable ECC flag on a read");
    m_unc = 1; one_access(1, 0, 32'h11, a, e, co, un, rd, 20); m_unc = 0;
    chk(a && e == (RAM_EN == 1) && un == (RAM_EN == 1) && n_unc == (RAM_EN == 1 ? 1 : 0), "uncorrectable ECC flag: client err");
    if (TT_EN == 1) begin
      m_cor = 1; m_unc = 1; one_access(2, 1, 32'h12, a, e, co, un, rd, 20); m_cor = 0; m_unc = 0;
      chk(a && e == (RAM_EN == 1) && co == (RAM_EN == 1), "TT client ECC flags");
    end
    // ---- phase 3: access watchdog
    if (WDT_EN == 1) begin
      ram_auto = 0; m_ack_man = 0;
      for (int c = 0; c < (TT_EN ? 3 : 2); c++) begin
        clr_ev(); wdt_en = 1; wdt_lim = 16'd8; t0 = $time;
        one_access(c, 0, 32'h20 + c, a, e, co, un, rd, 40);
        chk(a && e && rd == 0 && n_wdt == 1 && n_flt == 1 && last_fault == 32'h20 + c && n_fto == (c == 1 ? 1 : 0),
            $sformatf("watchdog: client %0d read without RAM acknowledge completes with err, ram_wdt, ram_flt%s", c,
                      c == 1 ? ", tx_fetch_timeout" : ""));
      end
      clr_ev(); one_access(1, 1, 32'h30, a, e, co, un, rd, 40);
      chk(a && e && n_wdt == 1 && n_fto == 0, "watchdog: Tx write timeout is not a fetch timeout");
      clr_ev(); wdt_lim = 0; wdt_en = 0; wdt_auto = 1; one_access(0, 0, 32'h31, a, e, co, un, rd, 10);
      chk(a && e && n_wdt == 1, "watchdog: auto enable, limit 0 acts as 1");
      clr_ev(); wdt_auto = 0; wdt_lim = 16'd4;
      fork
        one_access(0, 0, 32'h32, a, e, co, un, rd, 60);
        begin repeat (30) @(negedge clk); m_ack_man = 1; @(negedge clk); m_ack_man = 0; end
      join
      chk(a && !e && n_wdt == 0 && rd == ram[32'h32], "watchdog disabled: the access waits for the RAM");
      ram_auto = 1;
    end
    // ---- phase 4: request signature (SM-08)
    chk(n_e2e == 0, $sformatf("no E2E event in the fault-free phases (%0d)", n_e2e));
    if (E2E == 1) begin
      ram_auto = 0; m_ack_man = 0; wdt_en = 0; wdt_auto = 0;
      fork
        one_access(1, 1, 32'h40, a, e, co, un, rd, 60);
        begin
          while (!m_req) @(negedge clk);
          @(negedge clk); force dut.reg_active_addr = 32'h41; repeat (3) @(negedge clk); release dut.reg_active_addr;
          force dut.reg_active_addr = 32'h40; @(negedge clk); release dut.reg_active_addr;
          repeat (3) @(negedge clk); m_ack_man = 1; @(negedge clk); m_ack_man = 0;
        end
      join
      ram_auto = 1;
      chk(a && n_e2e > 0, "a request register changed while the request waits raises the E2E event");
    end
    $display("%s: TT_EN %0d WDT_EN %0d RAM_EN %0d AW %0d, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL",
             TT_EN, WDT_EN, RAM_EN, AW, checks, errors);
    $finish;
  end
  initial begin #3000000; $display("TB FAIL: global timeout"); $finish; end
endmodule

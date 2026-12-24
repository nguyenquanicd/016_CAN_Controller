`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_b6x_tt (implementation review 2026-12-21, batch B6, BUG-608: verification evidence of REQ-TT)
// Purpose   : m_canfd_tt against can_tt_model.py and the HDS (section 10.13):
//   CASE 1  TEST-051 (REQ-TT-001, REQ-TT-004, REQ-TT-008): a level-1 time slave runs the random trigger lists of
//           `can_tt_model.py cmpvectors` (Tx_Trigger_Single, Tx_Trigger_Merged chains, Rx_Trigger, a closing
//           Watch_Trigger, random cycle codes, matrix cycles of 1 to 64 basic cycles, 1 to 16 words). Per basic cycle:
//           the Tx descriptors (buffer, merged flag) and the Rx miss bits equal the model, each at its time mark
//           (cycle time = mark, 1 NTU tolerance), the node stays in schedule with the cycle count of the reference.
//           ett is set to the model's count of Tx activations per matrix cycle: no txu / txo after the first complete
//           matrix cycle. A list with a configuration error of 10.13.4 (unsorted, merged last or before an Rx trigger,
//           Rx in a Tx_Enable window, equal marks in a common cycle, EndOfList before Watch, Tx_Ref_Trigger in a slave)
//           raises cfe and tt_fail; a legal list raises neither.
//   CASE 2  TEST-054 (REQ-TT-005, REQ-TT-012): the NTU generator for the HDS example and the ratios of the model self
//           test (ticks within one of the exact value K x DenomCfg / NumCfg) - needs L2 = 0 or 1.
//   CASE 3  TEST-054 (REQ-TT-012, level 2, L2 = 1): a time slave against a master whose NTU differs by -5000 ... +5000
//           ppm: after two basic cycles the cycle length error (local NTU between two Sync_Marks minus the master's
//           NTU between the Master_Ref_Marks) is at most 1 NTU, qcs = 1, the global time at the SOF of a reference is
//           within 1 NTU of its Master_Ref_Mark; a deviation above SDL raises gte and keeps qcs = 0.
// Harness   : the harness of tb_covb_tt / tb_tt_b3 (NTU = 8 CAN clocks by default; trigger RAM model; received
//             reference frames as an SOF sample pulse and a frame valid pulse REF_CLKS clocks later).
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py b6x_tt_seq / b6x_tt_ntu / b6x_tt_drift
// ---------------------------------------------------------------------------------------------------------------
module tb_b6x_tt #(
  parameter int CASE    = 1,
  parameter int L2      = 0,
  parameter int RAM_LAT = 2,
  // CASE 3: numcfg / denom of the NTU ratio (16 clocks per NTU). NUMCFG3 = 65504 with DENOM3 = 8190 is NumCfg 131040,
  // where a fast slave needs NumAct above 131071 (BUG-620)
  parameter int NUMCFG3 = 0,
  parameter int DENOM3  = 4096
);
  localparam int W = 32 * (4 + 64 / 4);
  localparam int NTU = 8;
  localparam int REF_CLKS = 5 * NTU;
  localparam int TRIG = 16;
  localparam logic [28:0] REF_ID = {8'h5A, 21'd0};

  // trigger types
  localparam logic [2:0] T_REF = 3'd0, T_REFG = 3'd1, T_SGL = 3'd2, T_MRG = 3'd3, T_WATCH = 3'd4,
                         T_WATCHG = 3'd5, T_RX = 3'd6, T_END = 3'd7;
  // event bits
  localparam int E_CFE = 0, E_APW = 1, E_WTR = 2, E_IWT = 3, E_CEL = 4, E_TXO = 5, E_TXU = 6, E_GTE = 7,
                 E_DIS = 8, E_GTW = 9, E_SWE = 10, E_TMI = 11, E_GAP = 12, E_CSM = 13, E_SSM = 14, E_SBC = 15;

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0;
  longint cyc = 0;
  always @(posedge clk) cyc <= cyc + 1;

  // configuration
  logic init = 1;
  logic [1:0] tt_mode = 2'd2;
  logic tm_en = 0;
  logic [7:0] ett = 8'd0;
  logic [6:0] refo = 7'd0;
  logic [15:0] numcfg = 16'h0000;   // B6-X: NTU ratio and SDL under test control (TEST-054)
  logic [13:0] denom = 14'h2000;
  logic [2:0] ldsdl = 3'd7;
  logic [7:0] tew = 8'd4;
  logic [3:0] rdlc = 4'd4;
  logic [5:0] ccm = 6'd0;
  logic [7:0] appwd_lim = 8'd0;
  logic appwd_kick = 0;
  logic [15:0] tmark = 16'hFFFF;
  logic [1:0] tmark_src = 2'd0, swatch_src = 2'd0;
  logic gap_nig = 0, gap_fgp = 0;
  logic [6:0] trig_num = 7'd1;
  logic swatch_pin = 0;
  logic swe_raw = 0, swe_clr = 0;   // model of cfd_ttirq_raw.swe: set by the swe event, cleared by software
  logic trg_ready = 1;              // CDC-016 FIFO not full
  int res_kind = 0;                 // own reference result: 0 success, 1 cancel, 2 error, 3 lost arbitration

  // trigger RAM model
  logic [31:0] mem [0:63];
  logic ram_req, ram_rsp_valid = 0, ram_rsp_ready, ram_err = 0;
  logic [31:0] ram_addr, ram_rdata = '0;
  int lat_cnt = -1;
  logic [31:0] lat_addr;
  int ram_reads = 0;
  int ram_err_addr = -1;
  always @(posedge clk) begin
    ram_rsp_valid <= 1'b0;
    ram_err <= 1'b0;
    if (lat_cnt > 0) lat_cnt <= lat_cnt - 1;
    else if (lat_cnt == 0) begin
      ram_rsp_valid <= 1'b1; ram_rdata <= mem[lat_addr[5:0]]; lat_cnt <= -1;
      ram_err <= (int'(lat_addr) == ram_err_addr);
    end else if (rst_n && ram_req) begin
      lat_addr <= ram_addr; lat_cnt <= RAM_LAT; ram_reads <= ram_reads + 1;
    end
  end

  // received frames (played by the TB) and the BSP model of the own reference frame
  logic sof_tb = 0, sof_bsp = 0;
  logic rx_valid = 0;
  logic [W-1:0] rx_frame = '0;
  logic ref_valid, ref_res_ready;
  logic [W-1:0] ref_frame;
  logic res_valid = 0;
  logic [W-1:0] sent [0:15];
  int n_sent = 0, bsp_cnt = -1;
  always @(posedge clk) begin
    sof_bsp <= 1'b0; res_valid <= 1'b0;
    if (bsp_cnt > 0) begin
      bsp_cnt <= bsp_cnt - 1;
      if (bsp_cnt == REF_CLKS - 2) sof_bsp <= 1'b1;
    end else if (bsp_cnt == 0) begin
      res_valid <= 1'b1; bsp_cnt <= -1;
    end else if (ref_valid) begin
      if (n_sent < 16) sent[n_sent] <= ref_frame;
      n_sent <= n_sent + 1;
      bsp_cnt <= REF_CLKS;
    end
  end

  // outputs
  logic [15:0] irq_ev, ctime, ltime, gtime, swt;
  logic tt_fail, permit, trg_valid, active, tm_out, sm_out, ecs_done, sgt_done, qgtp, qcs, ram_flt, s3;
  logic [5:0] trg_buf, ccount;
  logic trg_merged;
  logic [31:0] trg_wseq, wseq;
  logic [1:0] elev, sstate, mst;
  logic [31:0] ttb_miss;
  logic [63:0] ttr_miss;
  logic in_gap;
  logic [2:0] cmd_done;

  m_canfd_tt #(
    .PARA_CANFD_TRIG_NUM      (32'(TRIG)),
    .PARA_CANFD_TT_EN         (32'd1),
    .PARA_CANFD_TT_L2_EN      (32'(L2)),
    .PARA_CANFD_TT_EXTSYNC_EN (32'd0)
  ) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1), .i_init(init),
    .i_tt_en(1'b1), .i_tt_mode(tt_mode), .i_tm_en(tm_en), .i_tm_prio(3'd0), .i_ref_xtd(1'b0), .i_ref_id(REF_ID),
    .i_numcfg(numcfg), .i_denom(denom), .i_ldsdl(ldsdl), .i_tt_ecs_cmd_can(1'b0), .i_numcfg_ecs_can(16'h0),
    .i_tt_sgt_cmd_can(1'b0),
    .i_gt_pre(16'h0), .i_tx_en_window(tew), .i_ref_dlc(rdlc), .i_matrix_cycles_last(ccm),
    .i_expected_tx_triggers(ett), .i_appwd_lim(appwd_lim), .i_appwd_kick(appwd_kick), .i_tmark(tmark),
    .i_tmark_src(tmark_src), .i_swatch_src(swatch_src), .i_gap_nig(gap_nig), .i_gap_epe(1'b0),
    .i_gap_fgp(gap_fgp), .i_gap_tmg(1'b0), .i_refo(refo), .i_bus_idle_can(1'b1), .i_trg_chk_en_can(1'b0),
    .o_trg_par_event_can(), .o_san_event_can(),
    .i_trig_start(16'd0), .i_trig_num(trig_num), .o_tt_ram_req_can(ram_req),
    .i_tt_ram_req_ready_can(lat_cnt == -1), .o_tt_ram_addr_can(ram_addr), .i_tt_ram_rsp_valid_can(ram_rsp_valid),
    .o_tt_ram_rsp_ready_can(ram_rsp_ready), .i_tt_ram_rdata_can(ram_rdata), .i_tt_ram_err_can(ram_err),
    .i_tt_ram_err_unc_can(1'b0),
    .i_rx_frame_valid_can(rx_valid), .i_rx_frame_can(rx_frame), .i_rx_new_data_can('0),
    .i_sof_sample_can(sof_tb | sof_bsp),
    .i_tt_evt_trig(1'b0), .i_tt_swatch_trig(swatch_pin), .i_swe_raw_can(swe_raw), .i_bus_off_can(1'b0),
    .i_tx_permit_power_can(1'b1),
    .i_tx_trigger_ready_can(trg_ready), .o_tx_permit_can(permit), .o_tx_trigger_valid_can(trg_valid),
    .o_tx_trigger_buf_can(trg_buf), .o_tx_trigger_merged_can(trg_merged),
    .o_tx_trigger_window_seq_can(trg_wseq), .o_tx_window_seq_can(wseq),
    .o_tt_ref_frame_valid_can(ref_valid), .o_tt_ref_frame_can(ref_frame), .i_tt_ref_frame_ready_can(bsp_cnt == -1),
    .i_tt_ref_result_valid_can(res_valid), .o_tt_ref_result_ready_can(ref_res_ready),
    .i_tt_ref_result_success_can(res_kind == 0), .i_tt_ref_result_cancel_can(res_kind == 1),
    .i_tt_ref_result_err_can(res_kind == 2), .i_tt_ref_result_arb_lost_can(res_kind == 3),
    .o_tt_irq_event_can(irq_ev), .o_tt_fail_can(tt_fail), .o_tt_s3_can(s3), .o_tt_err_level_can(elev),
    .o_tt_cycle_count_can(ccount),
    .o_tt_sync_state_can(sstate), .o_tt_cycle_time_can(ctime), .o_tt_local_time_can(ltime),
    .o_tt_global_time_can(gtime), .o_tt_qgtp_can(qgtp), .o_tt_qcs_can(qcs), .o_tt_ecs_clear_can(ecs_done),
    .o_tt_sgt_clear_can(sgt_done), .o_tt_stopwatch_can(swt), .o_ttb_miss_set_can(ttb_miss),
    .o_ttr_miss_set_can(ttr_miss), .o_evt_ram_flt_can(ram_flt), .o_tt_time_mark_can(tm_out), .o_tt_sync_mark_can(sm_out),
    .o_tt_cmd_done_can(cmd_done), .o_tt_active_can(active), .o_tt_master_st_can(mst), .o_tt_in_gap_can(in_gap)
  );

  int last_ref_c = -1;   // cycle time at the last reference offered to the BSP model
  always @(posedge clk)
    if (rst_n && ref_valid === 1'b1 && bsp_cnt == -1) begin
      last_ref_c <= int'(ctime);
      $display("info reference offered at cycle time %0d (local %h), master state %0d", ctime, ltime, mst);
    end

  always @(posedge clk) begin
    if (swe_clr) swe_raw <= 1'b0;
    else if (rst_n && irq_ev[E_SWE] === 1'b1) swe_raw <= 1'b1;
  end

  // event counters
  int ev [16];
  int n_ramflt = 0;
  always @(posedge clk) begin
    for (int i = 0; i < 16; i++)
      if (rst_n && irq_ev[i] === 1'b1) ev[i] <= ev[i] + 1;
    if (rst_n && ram_flt === 1'b1) n_ramflt <= n_ramflt + 1;
  end
  task automatic clr_ev();
    for (int i = 0; i < 16; i++) ev[i] = 0;
    n_ramflt = 0;
  endtask

  task automatic chk(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end
    else $display("ok   %s", what);
  endtask
  // quiet variant for long tables: prints only failures
  task automatic chkq(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end
  endtask

  function automatic logic [31:0] trig(input logic [2:0] ty, input logic [5:0] msg, input logic [6:0] code,
                                       input logic [15:0] mark);
    return {ty, msg, code, mark};
  endfunction

  // model of the cycle-code table of HDS 10.13.3: the highest set bit of code[6:1] gives the period 2^n, the n low
  // bits the phase; code[6:1] = 0 means every cycle
  function automatic int model_match(input logic [6:0] c, input int k);
    int p;
    if (c[6]) p = 64; else if (c[5]) p = 32; else if (c[4]) p = 16; else if (c[3]) p = 8;
    else if (c[2]) p = 4; else if (c[1]) p = 2; else p = 1;
    return ((k % p) == (int'(c) % p)) ? 1 : 0;
  endfunction

  task automatic ntu(input int n);
    repeat (n * NTU) @(posedge clk);
  endtask

  // INIT exit and wait until the cache load has finished (no more RAM request for 4 NTU)
  task automatic leave_init();
    @(negedge clk) init = 0;
    repeat (2) @(posedge clk);
    begin
      int idle = 0, guard = 0;
      while (idle < 4 * NTU && guard < 100000) begin
        @(posedge clk); guard++;
        if (ram_req || lat_cnt != -1 || ram_rsp_valid) idle = 0; else idle++;
      end
    end
  endtask

  task automatic enter_init();
    @(negedge clk) init = 1;
    repeat (4) @(posedge clk);
  endtask

  // a received reference message: SOF sample now, frame valid REF_CLKS later; returns the Sync_Mark (local time at SOF)
  task automatic rx_ref(input logic [5:0] count, input logic nig, input logic disc, input logic [15:0] mmark,
                        output logic [15:0] smark);
    @(negedge clk);
    smark = ltime;
    sof_tb = 1;
    @(negedge clk) sof_tb = 0;
    repeat (REF_CLKS - 1) @(negedge clk);
    rx_frame = '0;
    rx_frame[28:0] = {REF_ID[28:21], 3'd0, 18'd0};
    rx_frame[51:48] = (L2 != 0) ? 4'd4 : 4'd1;
    rx_frame[135:128] = {nig, 1'b0, count};
    rx_frame[143:136] = {7'd0, disc};
    rx_frame[159:144] = mmark;
    rx_valid = 1;
    @(negedge clk) rx_valid = 0;
  endtask

  // a received ordinary frame (not a reference message)
  task automatic rx_other();
    @(negedge clk) sof_tb = 1;
    @(negedge clk) sof_tb = 0;
    repeat (REF_CLKS - 1) @(negedge clk);
    rx_frame = '0;
    rx_frame[28:0] = {11'h7F0, 18'd0};
    rx_frame[51:48] = 4'd8;
    rx_valid = 1;
    @(negedge clk) rx_valid = 0;
  endtask

  task automatic wait_sent(input int n, input int max_ntu);
    int g = 0;
    while (n_sent < n && g < max_ntu * NTU) begin @(posedge clk); g++; end
  endtask

  task automatic wait_result();
    int g = 0;
    repeat (2) @(posedge clk);             // the BSP model takes the frame at the clock edge of ref_valid
    while (bsp_cnt != -1 && g < 10 * REF_CLKS) begin @(posedge clk); g++; end
    repeat (2) @(posedge clk);
  endtask

  task automatic wait_ctime(input logic [15:0] v, input int max_ntu);
    int g = 0;
    while (ctime != v && g < max_ntu * NTU) begin @(posedge clk); g++; end
  endtask

  // wait for the cycle time at which the next own reference message is offered; returns it (-1 if none)
  task automatic ref_ctime(input int max_ntu, output int c);
    int g = 0;
    c = -1;
    while (g < max_ntu * NTU) begin
      @(posedge clk); g++;
      if (ref_valid === 1'b1) begin c = int'(ctime); break; end
    end
  endtask

  // which time base equals v (difference 0 or 1 NTU, the base may have advanced by one at the sample): 1 local,
  // 2 cycle, 3 global, 0 none; local first, then cycle, then global
  function automatic int base_of(input logic [15:0] v, input logic [15:0] l, input logic [15:0] c,
                                 input logic [15:0] g);
    if (16'(l - v) <= 16'd1) return 1;
    if (16'(c - v) <= 16'd1) return 2;
    if (16'(g - v) <= 16'd1) return 3;
    return 0;
  endfunction

  // wait for the time-mark pulse; returns the base that equals tmark at the pulse
  task automatic tm_base(input int max_ntu, output int b);
    int g = 0;
    b = -1;
    while (g < max_ntu * NTU) begin
      @(posedge clk); g++;
      if (tm_out === 1'b1) begin b = base_of(tmark, ltime, ctime, gtime); break; end
    end
  endtask

  // one stop-watch capture with source s; returns the base that equals the captured value
  task automatic swatch_base(input logic [1:0] s, output int b);
    logic [15:0] l, c, g;
    int k = 0;
    swatch_src = s;
    ntu(2);
    @(negedge clk) swatch_pin = 1;
    while (!(irq_ev[E_SWE] === 1'b1) && k < 10 * NTU) begin @(posedge clk); k++; end
    l = ltime; c = ctime; g = gtime;
    ntu(1);
    @(negedge clk) swatch_pin = 0;
    ntu(1);
    b = (k < 10 * NTU) ? base_of(swt, l, c, g) : -1;
    $display("info sws %0d: stop-watch %h, local %h cycle %h global %h at the swe event -> base %0d", s, swt, l, c, g, b);
    @(negedge clk) swe_clr = 1;            // software clears swe: the next capture is armed
    @(negedge clk) swe_clr = 0;
    ntu(1);
  endtask


  // Tx descriptor and Rx miss monitors of one basic cycle (B6-X)
  logic [15:0] tx_seen = 0, mg_seen = 0, rx_seen = 0;
  int mark_of [16];
  int n_bad_time = 0, n_desc = 0;
  always @(posedge clk) if (rst_n) begin
    if (trg_valid === 1'b1) begin
      n_desc++;
      if (trg_buf < 16) begin
        tx_seen[trg_buf[3:0]] <= 1'b1;
        if (trg_merged) mg_seen[trg_buf[3:0]] <= 1'b1;
        if (int'(ctime) < mark_of[trg_buf[3:0]] || int'(ctime) > mark_of[trg_buf[3:0]] + 1) begin
          n_bad_time++;
          $display("FAIL Tx descriptor of buffer %0d at cycle time %0d, mark %0d", trg_buf, ctime, mark_of[trg_buf[3:0]]);
        end
      end
    end
    for (int i = 0; i < 16; i++) if (ttr_miss[i] === 1'b1) rx_seen[i] <= 1'b1;
  end

  initial begin
    logic [15:0] s1, s2, o1;
    for (int i = 0; i < 64; i++) mem[i] = trig(T_END, 6'd0, 7'd0, 16'hFFFF);
    for (int i = 0; i < 16; i++) ev[i] = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (4) @(posedge clk);
    case (CASE)
      // ---------------------------------------------------------------- TEST-051 random lists against the model
      1: begin
        string fn, tag;
        int fh, k, lccm, nt, per, ncyc, lett, lcfe, ty, msg, code, mark, cnt;
        int n_lists = 0, n_cfe_lists = 0, n_cyc = 0, n_tx = 0, n_rx = 0, txu0, txo0;
        logic [15:0] etx, emg, erx;
        if (!$value$plusargs("VECTORS=%s", fn)) fn = "tt_cmp_vectors.txt";
        fh = $fopen(fn, "r");
        chk(fh != 0, $sformatf("vector file %s opened", fn));
        tt_mode = 2;
        while (fh != 0 && $fscanf(fh, "%s", tag) == 1 && tag != "E") begin
          if (tag != "L") begin chk(0, {"unexpected vector tag ", tag}); break; end
          void'($fscanf(fh, "%d %d %d %d %d %d %d", k, lccm, nt, per, ncyc, lett, lcfe));
          enter_init();
          for (int i = 0; i < 64; i++) mem[i] = trig(T_END, 6'd0, 7'd0, 16'hFFFF);
          for (int i = 0; i < 16; i++) mark_of[i] = 0;
          for (int i = 0; i < nt; i++) begin
            void'($fscanf(fh, "%s %d %d %d %d", tag, ty, msg, code, mark));
            mem[i] = trig(3'(ty), 6'(msg), 7'(code), 16'(mark));
            if (msg < 16 && (ty == 2 || ty == 3 || ty == 6)) mark_of[msg] = mark;
          end
          trig_num = 7'(nt); ccm = 6'(lccm); ett = 8'(lett);
          clr_ev();
          leave_init();
          n_lists++;
          rx_ref(6'(lccm), 1'b0, 1'b0, 16'h0, s1);              // first reference: synchronising
          repeat (per * NTU - REF_CLKS - 2) @(posedge clk);
          txu0 = 0; txo0 = 0;
          for (int j = 0; j < ncyc; j++) begin
            void'($fscanf(fh, "%s %d %h %h %h", tag, cnt, etx, emg, erx));
            if (j == lccm + 1) begin txu0 = ev[E_TXU]; txo0 = ev[E_TXO]; end
            rx_ref(6'(cnt), 1'b0, 1'b0, 16'h0, s1);
            @(negedge clk); tx_seen = 0; mg_seen = 0; rx_seen = 0;
            repeat (per * NTU - REF_CLKS - 3) @(posedge clk);
            if (lcfe == 0) begin
              n_cyc++;
              chkq(sstate == 2'd2 && ccount == 6'(cnt),
                   $sformatf("list %0d cycle %0d: sync state %0d count %0d, expected 2 / %0d", k, j, sstate, ccount, cnt));
              chkq(tx_seen == etx && mg_seen == emg && rx_seen == erx,
                   $sformatf("list %0d cycle %0d (count %0d): Tx %h merged %h Rx-miss %h, model %h %h %h", k, j, cnt,
                             tx_seen, mg_seen, rx_seen, etx, emg, erx));
              n_tx += $countones(tx_seen); n_rx += $countones(rx_seen);
            end
          end
          if (lcfe == 0) begin
            chkq(ev[E_CFE] == 0 && !tt_fail, $sformatf("list %0d legal: no cfe (%0d), tt_fail %b", k, ev[E_CFE], tt_fail));
            if (ncyc > lccm + 1)
              chkq(ev[E_TXU] == txu0 && ev[E_TXO] == txo0,
                   $sformatf("list %0d: ett %0d equals the Tx activations of a matrix cycle: txu %0d txo %0d after the first matrix cycle",
                             k, lett, ev[E_TXU] - txu0, ev[E_TXO] - txo0));
          end else begin
            n_cfe_lists++;
            chkq(ev[E_CFE] > 0 && tt_fail === 1'b1, $sformatf("list %0d with a configuration error: cfe %0d tt_fail %b", k, ev[E_CFE], tt_fail));
          end
        end
        chk(n_bad_time == 0, $sformatf("every Tx descriptor at its time mark (%0d descriptors, %0d late or early)", n_desc, n_bad_time));
        chk(n_lists >= 20 && n_cfe_lists >= 5 && n_tx > 100 && n_rx > 100,
            $sformatf("stimulus: %0d lists (%0d with a configuration error), %0d basic cycles, %0d Tx and %0d Rx activations",
                      n_lists, n_cfe_lists, n_cyc, n_tx, n_rx));
      end
      // ---------------------------------------------------------------- TEST-054 NTU generator ratios
      2: begin
        logic [15:0] nc [5];
        logic [13:0] dn [5];
        int l0, l1;
        real exact;
        nc = '{16'hFFE0, 16'h0000, 16'hFFF8, 16'h0880, 16'h9000};
        dn = '{14'h0666, 14'h2000, 14'h3FFF, 14'h0880, 14'h3000};
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd4000); trig_num = 1;
        for (int r = 0; r < 5; r++) begin
          enter_init();
          numcfg = nc[r]; denom = dn[r];
          leave_init();
          ntu(4);
          @(negedge clk); l0 = int'(ltime);
          repeat (100000) @(negedge clk);
          l1 = int'(ltime);
          exact = 100000.0 * real'(dn[r]) / real'(32'h10000 + nc[r]);
          chk((real'(16'(l1 - l0)) - exact) <= 1.0 && (exact - real'(16'(l1 - l0))) <= 1.0,
              $sformatf("NumCfg %h / DenomCfg %h: %0d NTU in 100000 clocks, exact %.2f (REQ-TT-005: within one tick)",
                        32'h10000 + nc[r], dn[r], 16'(l1 - l0), exact));
        end
      end
      // ---------------------------------------------------------------- TEST-054 level-2 drift compensation
      3: begin
        int ppm [7];
        int P, nref, mm, sm, prev_sm, prev_mm, dl, gerr, gte0, nconv;
        real mper, tnow;
        longint c0;
        ppm = '{-5000, -2000, -500, 500, 2000, 5000, 12000};
        tt_mode = 2; ldsdl = 3'd3;                            // SDL = 2^8 = 256 of NumCfg 0x10000: 3906 ppm ... see below
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd200); trig_num = 1;
        // NTU = 16 clocks: the generator gives at most one micro tick per clock (HDS 10.13.2: NumCfg >= 8 x DenomCfg), so a
        // slave that must speed up needs NumAct above 8 x DenomCfg; NumCfg = 8 x DenomCfg leaves no room.
        numcfg = 16'(NUMCFG3); denom = 14'(DENOM3);
        P = 400;                                               // basic cycle of the master in master NTU
        for (int r = 0; r < 7; r++) begin
          ldsdl = (ppm[r] > 8000 || ppm[r] < -8000) ? 3'd3 : 3'd5;   // SDL 256 (3906 ppm) for the last, 1024 (15625 ppm) else
          enter_init();
          leave_init();
          clr_ev();
          mper = 16.0 * (1.0 + real'(ppm[r]) * 1.0e-6);       // clocks per master NTU
          c0 = cyc;
          nconv = 0;
          for (int k = 0; k < 10; k++) begin
            // wait until the master's time reaches k x P + 0x100, then play its reference message
            while (real'(cyc - c0) < (real'(k * P) + 1.0) * mper) @(posedge clk);
            mm = (k * P + 16'h0100) & 16'hFFFF;
            gerr = int'(16'(gtime - 16'(mm)));
            if (gerr > 32767) gerr -= 65536;
            rx_ref(6'(k % 64), 1'b0, 1'b0, 16'(mm), s1);
            sm = int'(s1);
            // qcs is cleared by the reference message and set again when the sequential NumAct division ends (33 clocks)
            repeat (64) @(posedge clk);
            if (k >= 1) begin
              dl = int'(16'(sm - prev_sm)) - P;
              $display("info ppm %0d cycle %0d: local cycle length - master length = %0d NTU, global time - Master_Ref_Mark at SOF = %0d, qcs %b",
                       ppm[r], k, dl, gerr, qcs);
              if (k >= 4 && ppm[r] <= 8000 && ppm[r] >= -8000) begin
                chkq(dl >= -1 && dl <= 1, $sformatf("ppm %0d cycle %0d: cycle length error %0d NTU (at most 1 after two cycles)", ppm[r], k, dl));
                chkq(gerr >= -1 && gerr <= 1, $sformatf("ppm %0d cycle %0d: global time at the SOF %0d NTU from the Master_Ref_Mark", ppm[r], k, gerr));
                chkq(qcs === 1'b1, $sformatf("ppm %0d cycle %0d: qcs = 1 (compensation active)", ppm[r], k));
                nconv++;
              end
            end
            prev_sm = sm; prev_mm = mm;
          end
          if (ppm[r] > 8000 || ppm[r] < -8000)
            chk(ev[E_GTE] > 0 && qcs !== 1'b1, $sformatf("ppm %0d above SDL: gte %0d, qcs %b (compensation suspended)", ppm[r], ev[E_GTE], qcs));
          else
            chk(nconv == 6 && ev[E_GTE] == 0, $sformatf("ppm %0d: converged within two cycles, 6 cycles checked, gte %0d", ppm[r], ev[E_GTE]));
        end
      end
      default: chk(0, "unknown CASE");
    endcase
    $display("%s CASE=%0d L2=%0d: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, L2, checks, errors);
    $finish;
  end
  initial begin #2000000000; $display("TB FAIL: global timeout"); $finish; end
endmodule

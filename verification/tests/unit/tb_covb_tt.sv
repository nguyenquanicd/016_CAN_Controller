`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_covb_tt (implementation review 2026-12-21, coverage closure COV-B of m_canfd_tt)
// Purpose   : directed unit scenarios of m_canfd_tt that reach the code not reached by the other unit and system
//             tests. Every check encodes the HDS behaviour (section 10.13 and REQ-TT-0xx) given at the case.
// Config    : parameters CASE (scenario), L2 (PARA_CANFD_TT_L2_EN), RAM_LAT (clocks of one trigger read).
// Harness   : the harness of tb_tt_b3: NTU = 8 CAN clocks (numcfg 0, denom 0x2000); trigger RAM model with RAM_LAT
//             clocks per word and an optional range/ECC error on one address; BSP model of the direct reference path
//             (accept, SOF sample 2 clocks later, result after REF_CLKS clocks, result kind selectable); received
//             reference frames are an SOF sample pulse followed by a frame valid pulse REF_CLKS clocks later.
// Cases     : 1  cycle codes of every period (1..64) against a model of the table of 10.13.3, 66 basic cycles
//             2  time-mark source and stop-watch source (10.13.9, REQ-TT-007)
//             3  INIT during a trigger read (the response is taken and dropped, BUG-324) and a RAM error during the
//                cache load (DEC-097: no partial schedule, no cfe, no tt_fail) (10.13.4)
//             4  level 2: global time wrap raises gtw; a Disc reference raises dis and aligns the offset (10.13.8)
//             5  time slave: txo / txu / none at the matrix-cycle end against ett (10.13.3, 10.13.10)
//             6  time master: the same with its own reference messages; reference results cancel / error / lost
//                arbitration raise txu and start no basic cycle (10.13.5, 10.13.10, REQ-TT-021)
//             7  Tx triggers: a trigger inside a running window keeps its tag; full descriptor FIFO drops the trigger
//                and sets ttb_miss; Tx buffer beyond the build; Tx_Ref_Trigger without tm_en (cfe); a matching
//                trigger whose mark lies below the cycle time (cfe) (10.13.3, 10.13.4, 10.13.5)
//             8  backup master: reference after refo NTU, current master at its mark, cancelled by a received
//                reference (REQ-TT-003, 10.13.6 WF-056, DEC-160)
//             9  time master in a gap: Watch / Watch_Trigger_Gap ignored, end at Tx_Ref_Trigger_Gap and by fgp
//                (10.13.7, REQ-TT-014)
//             10 time slave: Watch trigger out of synchronisation without and with a seen message, gap start at
//                the Watch trigger, wtr at the Watch_Trigger_Gap (10.13.6, 10.13.7, D-317-1)
//             11 application watchdog appwd_lim x 256 NTU after the last kick (REQ-TT-008, 10.13.10)
// Replay    : python verification/env/run_regression.py covb_tt_<case name>
// ---------------------------------------------------------------------------------------------------------------
module tb_covb_tt #(
  parameter int CASE    = 1,
  parameter int L2      = 0,
  parameter int RAM_LAT = 2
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
  int ram_unc_addr = -1;            // uncorrectable ECC error on this word
  logic ram_unc = 0;
  always @(posedge clk) begin
    ram_rsp_valid <= 1'b0;
    ram_err <= 1'b0;
    ram_unc <= 1'b0;
    if (lat_cnt > 0) lat_cnt <= lat_cnt - 1;
    else if (lat_cnt == 0) begin
      ram_rsp_valid <= 1'b1; ram_rdata <= mem[lat_addr[5:0]]; lat_cnt <= -1;
      ram_err <= (int'(lat_addr) == ram_err_addr);
      ram_unc <= (int'(lat_addr) == ram_unc_addr);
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
    .i_numcfg(16'h0000), .i_denom(14'h2000), .i_ldsdl(3'd7), .i_tt_ecs_cmd_can(1'b0), .i_numcfg_ecs_can(16'h0),
    .i_tt_sgt_cmd_can(1'b0),
    .i_gt_pre(16'h0), .i_tx_en_window(tew), .i_ref_dlc(rdlc), .i_matrix_cycles_last(ccm),
    .i_expected_tx_triggers(ett), .i_appwd_lim(appwd_lim), .i_appwd_kick(appwd_kick), .i_tmark(tmark),
    .i_tmark_src(tmark_src), .i_swatch_src(swatch_src), .i_gap_nig(gap_nig), .i_gap_epe(1'b0),
    .i_gap_fgp(gap_fgp), .i_gap_tmg(1'b0), .i_refo(refo), .i_bus_idle_can(1'b1), .i_trg_chk_en_can(1'b0),
    .o_trg_par_event_can(), .o_san_event_can(),
    .i_trig_start(16'd0), .i_trig_num(trig_num), .o_tt_ram_req_can(ram_req),
    .i_tt_ram_req_ready_can(lat_cnt == -1), .o_tt_ram_addr_can(ram_addr), .i_tt_ram_rsp_valid_can(ram_rsp_valid),
    .o_tt_ram_rsp_ready_can(ram_rsp_ready), .i_tt_ram_rdata_can(ram_rdata), .i_tt_ram_err_can(ram_err),
    .i_tt_ram_err_unc_can(ram_unc),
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

  initial begin
    logic [15:0] s1, s2, o1;
    int c0, c1, idx, t0, dt;
    for (int i = 0; i < 64; i++) mem[i] = trig(T_END, 6'd0, 7'd0, 16'hFFFF);
    for (int i = 0; i < 16; i++) ev[i] = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (4) @(posedge clk);
    case (CASE)
      // ---------------------------------------------------------------- cycle codes (10.13.3)
      1: begin
        logic [6:0] codes [8];
        int hits [8];
        int cnt, ex;
        codes = '{7'b0000000, 7'b0000011, 7'b0000110, 7'b0001101, 7'b0010110, 7'b0110011, 7'b1101001, 7'b0000010};
        tt_mode = 2; ccm = 6'd63;
        for (int i = 0; i < 8; i++) mem[i] = trig(T_RX, 6'(i), codes[i], 16'(10 + i));
        trig_num = 8;
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);            // FIRST
        ntu(20);
        c0 = 0;
        for (int j = 1; j <= 66; j++) begin
          cnt = j % 64;
          rx_ref(6'(cnt), 1'b0, 1'b0, 16'h0, s1);
          for (int i = 0; i < 8; i++) hits[i] = 0;
          for (int k = 0; k < 20 * NTU; k++) begin
            @(posedge clk);
            for (int i = 0; i < 8; i++) if (ttr_miss[i] === 1'b1) hits[i]++;
          end
          chkq(sstate == 2'd2 && ccount == 6'(cnt), $sformatf("cycle %0d: sync state %0d count %0d", cnt, sstate, ccount));
          for (int i = 0; i < 8; i++) begin
            ex = model_match(codes[i], cnt);
            c0 += hits[i];
            chkq(hits[i] == ex, $sformatf("cycle count %0d: Rx trigger %0d (code %b) activated %0d times, model %0d",
                                          cnt, i, codes[i], hits[i], ex));
          end
        end
        chk(errors == 0, $sformatf("66 basic cycles x 8 cycle codes against the table: %0d activations, %0d checks",
                                   c0, checks));
        chk(ev[E_CFE] == 0 && tt_fail == 1'b0, $sformatf("no configuration error: cfe %0d tt_fail %b", ev[E_CFE], tt_fail));
      end
      // ---------------------------------------------------------------- time sources (10.13.9)
      2: begin
        int b0, b1, b2, b3;
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd4000); trig_num = 1;
        leave_init();
        ntu(10);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h1000, s1);        // level 2: global offset 0x1000 - Sync_Mark
        ntu(5);
        $display("info local %h cycle %h global %h", ltime, ctime, gtime);
        // tm_src 2: the global time (level 2); without level 2 there is no global time and the local time applies
        tmark_src = 2'd2;
        tmark = ((L2 != 0) ? gtime : ltime) + 16'd15;
        tm_base(60, b2);
        chk(b2 == ((L2 != 0) ? 3 : 1), $sformatf("tm_src 2: time mark %h met by base %0d, expected %0d (%s)", tmark, b2,
                                               (L2 != 0) ? 3 : 1, (L2 != 0) ? "global" : "local, no level 2"));
        // tm_src 0 and 1: the cycle time and the local time, one each
        tmark_src = 2'd0; tmark = ltime + 16'd15;
        tm_base(60, b0);
        if (b0 != 1) begin tmark = ctime + 16'd15; tm_base(60, b0); end
        tmark_src = 2'd1; tmark = ltime + 16'd15;
        tm_base(60, b1);
        if (b1 != 1) begin tmark = ctime + 16'd15; tm_base(60, b1); end
        chk((b0 == 1 && b1 == 2) || (b0 == 2 && b1 == 1),
            $sformatf("tm_src 0 / 1 select the cycle and the local time: bases %0d / %0d (1 local, 2 cycle)", b0, b1));
        // tm_src 3 (reserved): exercised, no expectation
        tmark_src = 2'd3; tmark = ltime + 16'd15;
        tm_base(60, b3);
        $display("info tm_src 3 (reserved): time mark met by base %0d", b3);
        tmark_src = 2'd0;
        // sws 1, 2, 3 select three different time bases (local, cycle and global, HDS 10.13.9); sws 0 is off
        swatch_base(2'd1, b1);
        swatch_base(2'd2, b2);
        swatch_base(2'd3, b3);
        chk(b1 > 0 && b2 > 0 && b3 > 0, $sformatf("each stop-watch capture equals a time base: %0d %0d %0d", b1, b2, b3));
        if (L2 != 0)
          chk(b1 != b2 && b1 != b3 && b2 != b3,
              $sformatf("sws 1 / 2 / 3 capture three different bases: %0d %0d %0d", b1, b2, b3));
      end
      // ---------------------------------------------------------------- trigger cache load (10.13.4)
      3: begin
        int rsp_ready_seen, req_in_init;
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd30);
        mem[1] = trig(T_RX, 6'd1, 7'd0, 16'd40);
        trig_num = 2;
        // INIT while the first read is in flight
        @(negedge clk) init = 0;
        idx = 0;
        while (lat_cnt == -1 && idx < 100) begin @(negedge clk); idx++; end
        chk(lat_cnt != -1, "first trigger read accepted by the RAM");
        init = 1;
        rsp_ready_seen = -1; idx = 0;
        while (idx < 4 * RAM_LAT + 8) begin
          @(posedge clk); idx++;
          if (ram_rsp_valid === 1'b1) rsp_ready_seen = ram_rsp_ready;
        end
        chk(rsp_ready_seen == 1, $sformatf("response of the read in flight at INIT taken (ready %0d) and dropped (BUG-324)",
                                           rsp_ready_seen));
        req_in_init = 0;
        for (int k = 0; k < 20; k++) begin @(posedge clk); if (ram_req === 1'b1) req_in_init++; end
        chk(req_in_init == 0, $sformatf("no trigger read while INIT: %0d requests", req_in_init));
        c0 = ram_reads;
        clr_ev();
        leave_init();
        chk(ram_reads - c0 == 2, $sformatf("complete reload at the next INIT exit: %0d reads", ram_reads - c0));
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(50);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        c0 = 0; c1 = 0;
        for (int k = 0; k < 50 * NTU; k++) begin
          @(posedge clk);
          if (ttr_miss[0] === 1'b1) c0++;
          if (ttr_miss[1] === 1'b1) c1++;
        end
        chk(c0 == 1 && c1 == 1, $sformatf("schedule from the reloaded cache: Rx triggers activated %0d / %0d times", c0, c1));
        // RAM error on word 1 of the load (DEC-097); TEST-073: also on word 0, and an uncorrectable ECC error on each
        for (int v = 0; v < 4; v++) begin
        enter_init();
        if (v < 2) ram_err_addr = 1 - v; else ram_unc_addr = 3 - v;
        clr_ev();
        leave_init();
        ram_err_addr = -1; ram_unc_addr = -1;
        chk(n_ramflt == 1, $sformatf("RAM error during the cache load: %0d RAM fault events", n_ramflt));
        chk(ev[E_CFE] == 0 && tt_fail == 1'b0, $sformatf("no cfe and no tt_fail: cfe %0d tt_fail %b", ev[E_CFE], tt_fail));
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(50);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        c0 = 0;
        for (int k = 0; k < 50 * NTU; k++) begin
          @(posedge clk);
          if (ttr_miss[1:0] !== 2'b00) c0++;
        end
        chk(c0 == 0, $sformatf("no partial schedule after the RAM error: %0d Rx trigger activations", c0));
        end
      end
      // ---------------------------------------------------------------- level 2 global time (10.13.8)
      4: begin
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd4000); trig_num = 1;
        leave_init();
        ntu(10);
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b0, 16'hFFE0, s1);
        repeat (4) @(posedge clk);
        o1 = gtime - ltime;
        chk(o1 == 16'(16'hFFE0 - s1), $sformatf("first reference aligns the offset: %h, expected %h", o1, 16'(16'hFFE0 - s1)));
        chk(ev[E_GTW] == 0, "no gtw before the wrap");
        ntu(40);
        chk(ev[E_GTW] == 1 && gtime < 16'h0040,
            $sformatf("global time wrap 0xFFFF -> 0: %0d gtw events, global time now %h", ev[E_GTW], gtime));
        ntu(20);
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b1, 16'h8000, s2);        // Disc = 1
        repeat (4) @(posedge clk);
        o1 = gtime - ltime;
        chk(ev[E_DIS] == 1, $sformatf("reference with Disc: %0d dis events", ev[E_DIS]));
        chk(o1 == 16'(16'h8000 - s2), $sformatf("Disc reference aligns the offset directly: %h, expected %h", o1,
                                                16'(16'h8000 - s2)));
      end
      // ---------------------------------------------------------------- matrix end, time slave (10.13.3, 10.13.10)
      5: begin
        tt_mode = 2; ccm = 6'd1; tew = 8'd4; ett = 8'd1;
        mem[0] = trig(T_SGL, 6'd1, 7'd0, 16'd20); trig_num = 1;
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1); ntu(25);   // FIRST
        rx_ref(6'd1, 1'b0, 1'b0, 16'h0, s1); ntu(25);   // schedule, one Tx trigger
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1); ntu(25);   // first matrix end, matrix not complete
        rx_ref(6'd1, 1'b0, 1'b0, 16'h0, s1); ntu(25);
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1); repeat (4) @(posedge clk);
        chk(ev[E_TXO] == 1 && ev[E_TXU] == 0, $sformatf("2 Tx triggers in the matrix, ett 1: txo %0d txu %0d (expected 1 0)",
                                                        ev[E_TXO], ev[E_TXU]));
        chk(elev == 2'd2, $sformatf("txo is S2: error level %0d", elev));
        ett = 8'd3; ntu(25);
        rx_ref(6'd1, 1'b0, 1'b0, 16'h0, s1); ntu(25);
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1); repeat (4) @(posedge clk);
        chk(ev[E_TXO] == 0 && ev[E_TXU] == 1, $sformatf("2 Tx triggers, ett 3: txo %0d txu %0d (expected 0 1)",
                                                        ev[E_TXO], ev[E_TXU]));
        ett = 8'd2; ntu(25);
        rx_ref(6'd1, 1'b0, 1'b0, 16'h0, s1); ntu(25);
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1); repeat (4) @(posedge clk);
        chk(ev[E_TXO] == 0 && ev[E_TXU] == 0, $sformatf("2 Tx triggers, ett 2: txo %0d txu %0d (expected 0 0)",
                                                        ev[E_TXO], ev[E_TXU]));
        chk(tt_fail == 1'b0, "no tt_fail");
      end
      // ---------------------------------------------------------------- matrix end, time master; results (10.13.5)
      6: begin
        tt_mode = 2; tm_en = 1; ccm = 6'd1; rdlc = 4'd1; tew = 8'd4; ett = 8'd1;
        mem[0] = trig(T_SGL, 6'd1, 7'd0, 16'd20);
        mem[1] = trig(T_REF, 6'd0, 7'd0, 16'd40);
        trig_num = 2;
        leave_init();
        for (int k = 1; k <= 4; k++) begin wait_sent(k, 200); wait_result(); end
        clr_ev();
        wait_sent(5, 200); wait_result();
        chk(ev[E_TXO] == 1 && ev[E_TXU] == 0, $sformatf("master, 2 Tx triggers, ett 1: txo %0d txu %0d (expected 1 0)",
                                                        ev[E_TXO], ev[E_TXU]));
        ett = 8'd3;
        wait_sent(6, 200); wait_result();
        clr_ev();
        wait_sent(7, 200); wait_result();
        chk(ev[E_TXO] == 0 && ev[E_TXU] == 1, $sformatf("master, ett 3: txo %0d txu %0d (expected 0 1)", ev[E_TXO], ev[E_TXU]));
        ett = 8'd2;
        wait_sent(8, 200); wait_result();
        clr_ev();
        wait_sent(9, 200); wait_result();
        chk(ev[E_TXO] == 0 && ev[E_TXU] == 0, $sformatf("master, ett 2: txo %0d txu %0d (expected 0 0)", ev[E_TXO], ev[E_TXU]));
        // reference results without success: txu, no new basic cycle (REQ-TT-021: the attempt is dropped)
        for (int r = 1; r <= 3; r++) begin
          res_kind = r;
          c0 = n_sent;
          wait_sent(c0 + 1, 200);
          clr_ev();
          wait_result();
          chk(ev[E_TXU] == 1 && ev[E_SBC] == 0,
              $sformatf("reference result %s: txu %0d sbc %0d (expected 1 0)", r == 1 ? "cancel" : (r == 2 ? "error" : "lost arbitration"),
                        ev[E_TXU], ev[E_SBC]));
          res_kind = 0;
          ntu(5);
          rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);         // a received reference starts the next cycle
        end
        chk(tt_fail == 1'b0, "no tt_fail");
      end
      // ---------------------------------------------------------------- Tx triggers and run-time checks
      7: begin
        int seq1, seq2, n3, n_miss3, n_big;
        tt_mode = 2; tew = 8'd5;
        mem[0] = trig(T_SGL, 6'd1, 7'd0, 16'd20);
        mem[1] = trig(T_SGL, 6'd2, 7'd0, 16'd22);
        mem[2] = trig(T_SGL, 6'd3, 7'd0, 16'd40);
        trig_num = 3;
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(50);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);           // schedule
        seq1 = -1; seq2 = -1; n3 = 0; n_miss3 = 0;
        for (int k = 0; k < 50 * NTU; k++) begin
          @(posedge clk);
          if (ctime == 16'd30) trg_ready = 1'b0;         // descriptor FIFO full from cycle time 30
          if (trg_valid === 1'b1 && trg_buf == 6'd1) seq1 = int'(trg_wseq);
          if (trg_valid === 1'b1 && trg_buf == 6'd2) seq2 = int'(trg_wseq);
          if (trg_valid === 1'b1 && trg_buf == 6'd3) n3++;
          if (ttb_miss[3] === 1'b1) n_miss3++;
        end
        trg_ready = 1'b1;
        chk(seq1 >= 0 && seq1 == seq2,
            $sformatf("Tx trigger 2 NTU after the previous one (tew 5) keeps the window tag: %0d %0d", seq1, seq2));
        chk(n3 == 0 && n_miss3 == 1,
            $sformatf("FIFO full at the trigger mark: %0d descriptors, %0d ttb_miss set for buffer 3 (expected 0 1)", n3, n_miss3));
        // Tx buffer number beyond the build (32): no descriptor
        enter_init(); clr_ev();
        mem[0] = trig(T_SGL, 6'd40, 7'd0, 16'd20); trig_num = 1;
        leave_init();
        n_big = 0;
        for (int k = 0; k < 30 * NTU; k++) begin @(posedge clk); if (trg_valid === 1'b1) n_big++; end
        chk(n_big == 0, $sformatf("Tx trigger of buffer 40 (build 32 buffers): %0d descriptors", n_big));
        $display("info Tx buffer beyond the build: cfe %0d tt_fail %b level %0d", ev[E_CFE], tt_fail, elev);
        // Tx_Ref_Trigger in a node that is not a potential master: cfe at run time (10.13.4)
        enter_init(); clr_ev();
        chk(tt_fail == 1'b0, "INIT clears tt_fail");
        tm_en = 0;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd20); trig_num = 1;
        leave_init();
        ntu(30);
        chk(ev[E_CFE] == 1 && tt_fail == 1'b1 && elev == 2'd3 && n_sent == 0,
            $sformatf("Tx_Ref_Trigger without tm_en: cfe %0d tt_fail %b level %0d sent %0d (expected 1 1 3 0)", ev[E_CFE],
                      tt_fail, elev, n_sent));
        // a matching trigger whose mark lies below the cycle time: cfe at run time (10.13.4)
        enter_init(); clr_ev();
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd2); trig_num = 1;
        leave_init();
        ntu(10);
        chk(ev[E_CFE] == 0, "mark 2 reached after the list start: no cfe");
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);           // the cycle restarts at cycle time 5 (Sync_Mark at the SOF)
        ntu(5);
        chk(ev[E_CFE] >= 1 && tt_fail == 1'b1 && elev == 2'd3,
            $sformatf("trigger mark 2 below the cycle time: cfe %0d tt_fail %b level %0d (expected >= 1, 1, 3)", ev[E_CFE], tt_fail,
                      elev));
      end
      // ---------------------------------------------------------------- backup master (REQ-TT-003, DEC-160)
      8: begin
        tt_mode = 2; tm_en = 1; rdlc = 4'd1; refo = 7'd3;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40); trig_num = 1;
        leave_init();
        ref_ctime(100, c0);
        chk(c0 == 43 || c0 == 44, $sformatf("backup master (refo 3): reference offered at cycle time %0d, expected 43", c0));
        wait_result();
        chk(mst == 2'd1, $sformatf("master state %0d after its reference, expected 1 (current time master)", mst));
        ref_ctime(100, c1);
        chk(c1 == 40 || c1 == 41, $sformatf("current time master: reference offered at cycle time %0d, expected 40", c1));
        wait_result();
        // a reference of another master during the offset cancels the own one
        enter_init();
        refo = 7'd20;
        leave_init();
        c0 = n_sent;
        wait_ctime(16'd45, 100);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);           // arrives at cycle time 50, before 40 + 20
        wait_ctime(16'd35, 100);
        chk(n_sent == c0, $sformatf("reference of another master during the offset: %0d own references sent, expected 0",
                                    n_sent - c0));
      end
      // ---------------------------------------------------------------- time master in a gap (10.13.7)
      9: begin
        tt_mode = 3; tm_en = 1; rdlc = 4'd1;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40);
        mem[1] = trig(T_WATCH, 6'd0, 7'd0, 16'd60);
        mem[2] = trig(T_WATCHG, 6'd0, 7'd0, 16'd70);
        mem[3] = trig(T_REFG, 6'd0, 7'd0, 16'd80);
        trig_num = 4;
        leave_init();
        wait_sent(2, 200); wait_result();
        @(negedge clk) gap_nig = 1;
        repeat (4) @(negedge clk);
        gap_nig = 0;
        wait_sent(3, 200);
        chk(sent[2][135] == 1'b1, "reference after nig carries Next_is_Gap");
        wait_result();
        clr_ev();
        wait_ctime(16'd75, 200);
        chk(in_gap == 1'b1 && ev[E_GAP] == 1, $sformatf("gap started at the Tx_Ref_Trigger: in_gap %b, %0d gap events", in_gap,
                                                       ev[E_GAP]));
        chk(ev[E_WTR] == 0 && tt_fail == 1'b0,
            $sformatf("master in the gap ignores Watch and Watch_Trigger_Gap: wtr %0d tt_fail %b", ev[E_WTR], tt_fail));
        ref_ctime(20, c0);
        chk(c0 == 80 || c0 == 81, $sformatf("gap ended at the Tx_Ref_Trigger_Gap: reference at cycle time %0d", c0));
        wait_result();
        chk(in_gap == 1'b0 && sent[3][135] == 1'b0, $sformatf("gap over: in_gap %b, Next_is_Gap %b", in_gap, sent[3][135]));
        // fgp ends the gap at once
        @(negedge clk) gap_nig = 1;
        repeat (4) @(negedge clk);
        gap_nig = 0;
        c1 = n_sent;
        wait_sent(c1 + 1, 200); wait_result();
        idx = 0;
        while (in_gap !== 1'b1 && idx < 200 * NTU) begin @(posedge clk); idx++; end
        wait_ctime(16'd50, 50);
        c1 = n_sent;
        @(negedge clk) gap_fgp = 1;
        repeat (4) @(negedge clk);
        gap_fgp = 0;
        wait_sent(c1 + 1, 20);
        c0 = (n_sent == c1 + 1) ? last_ref_c : -1;
        chk(c0 >= 50 && c0 <= 53, $sformatf("fgp at cycle time 50: reference at %0d (before the Tx_Ref_Trigger_Gap at 80)", c0));
        wait_result();
        chk(in_gap == 1'b0 && ev[E_WTR] == 0 && tt_fail == 1'b0,
            $sformatf("gap ended by fgp: in_gap %b wtr %0d tt_fail %b", in_gap, ev[E_WTR], tt_fail));
      end
      // ---------------------------------------------------------------- time slave, Watch triggers (10.13.6/7)
      10: begin
        tt_mode = 3; tm_en = 0;
        mem[0] = trig(T_WATCH, 6'd0, 7'd0, 16'd60);
        mem[1] = trig(T_WATCHG, 6'd0, 7'd0, 16'd70);
        trig_num = 2;
        clr_ev();
        leave_init();
        ntu(85);
        chk(ev[E_WTR] == 0 && tt_fail == 1'b0,
            $sformatf("out of synchronisation, no message seen: wtr %0d tt_fail %b (expected 0 0)", ev[E_WTR], tt_fail));
        enter_init(); clr_ev();
        leave_init();
        rx_other();
        wait_ctime(16'd65, 100);
        chk(ev[E_WTR] == 1 && tt_fail == 1'b1 && elev == 2'd3,
            $sformatf("a message but no reference by the Watch trigger: wtr %0d tt_fail %b level %0d (D-317-1)", ev[E_WTR],
                      tt_fail, elev));
        enter_init(); clr_ev();
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(20);
        rx_ref(6'd0, 1'b1, 1'b0, 16'h0, s1);           // Next_is_Gap
        wait_ctime(16'd65, 100);
        chk(in_gap == 1'b1 && ev[E_GAP] == 1 && ev[E_WTR] == 0,
            $sformatf("slave starts the gap at its Watch trigger: in_gap %b gap %0d wtr %0d", in_gap, ev[E_GAP], ev[E_WTR]));
        wait_ctime(16'd75, 100);
        chk(ev[E_WTR] == 1 && tt_fail == 1'b1 && elev == 2'd3,
            $sformatf("no reference by the Watch_Trigger_Gap: wtr %0d tt_fail %b level %0d", ev[E_WTR], tt_fail, elev));
        // TEST-055: the strict mode (tt_mode 2) ignores Next_is_Gap in a slave and does not send it as master (REQ-TT-014)
        enter_init(); clr_ev();
        tt_mode = 2;
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(20);
        rx_ref(6'd0, 1'b1, 1'b0, 16'h0, s1);
        wait_ctime(16'd65, 100);
        chk(in_gap == 1'b0 && ev[E_GAP] == 0 && ev[E_WTR] == 1,
            $sformatf("strict mode slave, Next_is_Gap = 1: in_gap %b gap %0d wtr %0d, expected 0 0 1", in_gap, ev[E_GAP], ev[E_WTR]));
        enter_init(); clr_ev();
        tm_en = 1; rdlc = 4'd1;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40); mem[1] = trig(T_WATCH, 6'd0, 7'd0, 16'd60); trig_num = 2;
        leave_init();
        c0 = n_sent;
        wait_sent(c0 + 2, 200); wait_result();
        @(negedge clk) gap_nig = 1;
        repeat (4) @(negedge clk);
        gap_nig = 0;
        wait_sent(c0 + 4, 200); wait_result();
        chk(sent[c0 + 2][135] == 1'b0 && sent[c0 + 3][135] == 1'b0 && ev[E_GAP] == 0 && in_gap == 1'b0,
            $sformatf("strict mode master, nig written: Next_is_Gap %b %b, %0d gap events, expected 0 0 0", sent[c0 + 2][135],
                      sent[c0 + 3][135], ev[E_GAP]));
      end
      // ---------------------------------------------------------------- application watchdog (REQ-TT-008)
      11: begin
        tt_mode = 2; appwd_lim = 8'd2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd4000); trig_num = 1;
        leave_init();
        clr_ev();
        @(negedge clk) appwd_kick = 1;
        @(negedge clk) appwd_kick = 0;
        t0 = int'(cyc);
        idx = 0;
        while (!(irq_ev[E_APW] === 1'b1) && idx < 700 * NTU) begin @(posedge clk); idx++; end
        dt = int'(cyc) - t0;
        chk(dt >= 512 * NTU - 2 * NTU && dt <= 512 * NTU + 2 * NTU,
            $sformatf("apw %0d clocks (%0d NTU) after the kick, expected 2 x 256 NTU", dt, dt / NTU));
        repeat (2) @(posedge clk);
        chk(tt_fail == 1'b1 && elev == 2'd3, $sformatf("apw is S3: tt_fail %b level %0d", tt_fail, elev));
        enter_init(); clr_ev();
        leave_init();
        @(negedge clk) appwd_kick = 1;
        @(negedge clk) appwd_kick = 0;
        ntu(300);
        chk(ev[E_APW] == 0, "no apw 300 NTU after the kick");
        @(negedge clk) appwd_kick = 1;
        @(negedge clk) appwd_kick = 0;
        t0 = int'(cyc);
        idx = 0;
        while (!(irq_ev[E_APW] === 1'b1) && idx < 700 * NTU) begin @(posedge clk); idx++; end
        dt = int'(cyc) - t0;
        chk(dt >= 512 * NTU - 2 * NTU && dt <= 512 * NTU + 2 * NTU,
            $sformatf("kick restarts the watchdog: apw %0d NTU after the second kick", dt / NTU));
      end
      // ---------------------------------------------------------------- encodings of tm_src and sws (BUG-615, BUG-616)
      // tm_src: 0 local, 1 cycle, 2 global (HDS DEC-159, tb_sys_ttm; BUG-615 corrects the CSR description).
      // sws: 0 off, 1 local, 2 cycle, 3 global (CSR description, ISO 11898-4 TTOCN.SWS order; BUG-616 RTL fix).
      12: begin
        int b0, b1, b2, b3;
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd4000); trig_num = 1;
        leave_init();
        ntu(10);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h1000, s1);
        ntu(5);
        tmark_src = 2'd0; tmark = ltime + 16'd15;
        tm_base(60, b0);
        chk(b0 == 1, $sformatf("tm_src 0 (HDS: local time): time mark met by base %0d, expected 1 (local)", b0));
        tmark_src = 2'd1; tmark = ctime + 16'd15;
        tm_base(60, b1);
        chk(b1 == 2, $sformatf("tm_src 1 (HDS: cycle time): time mark met by base %0d, expected 2 (cycle)", b1));
        tmark_src = 2'd0;
        swatch_base(2'd1, b1);
        swatch_base(2'd2, b2);
        swatch_base(2'd3, b3);
        chk(b1 == 1, $sformatf("sws 1 (CSR: local time): captured base %0d, expected 1", b1));
        chk(b2 == 2, $sformatf("sws 2 (CSR: cycle time): captured base %0d, expected 2", b2));
        chk(b3 == 3, $sformatf("sws 3 (CSR: global time): captured base %0d, expected 3", b3));
      end
      default: chk(1'b0, "unknown CASE");
    endcase
    $display("%s CASE=%0d: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, checks, errors);
    $finish;
  end
endmodule

`timescale 1ns/1ps
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_tt_b3 (implementation review 2026-12-21, batch B3: bugs BUG-301 to BUG-321 of m_canfd_tt)
// Purpose   : directed unit scenarios of m_canfd_tt whose checkers encode the HDS behaviour (section 10.13 and
//             REQ-TT-0xx). Each CASE value is one scenario; the test fails on the RTL that has the bug.
// Config    : parameters CASE (scenario), L2 (PARA_CANFD_TT_L2_EN), EXT (PARA_CANFD_TT_EXTSYNC_EN), TTEN
//             (PARA_CANFD_TT_EN and i_tt_en), TRIG (PARA_CANFD_TRIG_NUM), RAM_LAT (clocks of one trigger read).
// Harness   : NTU = 8 CAN clocks (numcfg 0, denom 0x2000); trigger RAM model with RAM_LAT clocks per word;
//             BSP model of the direct reference path (accept, SOF sample 2 clocks later, success after
//             REF_CLKS clocks); received reference frames are played as an SOF sample pulse followed by a frame
//             valid pulse REF_CLKS clocks later.
// Cases     : 1  BUG-301 level-2 phase half-step for error -1, +5, -5 (HDS 10.13.8, DEC-099)
//             2  BUG-302 master cycle count equals the count of its last reference message (HDS 10.13.3)
//             3  BUG-303 SGT preset survives the master's own reference message (REQ-TT-013, HDS 10.13.5/8)
//             4  BUG-306 a master in a gap does not raise wtr at its Watch trigger (HDS 10.13.7)
//             5  BUG-307 TT_EN = 0: a frame with the reference identifier has no TT effect (REQ-TT-001)
//             6  BUG-308 tt_mode 0: the watchdog does not fire (HDS 10.13.10, mode 0 is plain CAN)
//             7  BUG-309 stop-watch: after software clears swe the next edge is captured (HDS 10.13.9)
//             8  BUG-310 skipped entries of other cycles do not delay a matching trigger (HDS 10.13.4)
//             9  BUG-311 a Tx trigger tew NTU after the previous one opens a new window (HDS 10.13.3)
//             10 BUG-312 cycle time starts at 0 at the list start after the cache load (HDS 10.13.6)
//             11 BUG-314 configuration errors of 10.13.4 (merged chain, Rx in Tx window, EndOfList after Watch)
//             12 BUG-315 gte is an S1 source: error level 1 (HDS 10.13.10)
//             13 BUG-317 no iwt at the Watch mark before a message was seen (HDS 10.13.6)
//             14 BUG-318 tt_mode 1 (configuration) runs no schedule and is not active (CSR tt_mode, HDS 10.15)
//             15 BUG-319 sbc at every reference, ssm only at count 0, csm only on a state change (HDS 10.13.10)
//             16 BUG-321 a level-1 master never sends a reference message with DLC 0 (HDS 10.13.5)
//             17 BUG-322 a reference received in the clock of a trigger restarts the list at entry 0 (HDS 10.13.4)
//             18 BUG-323 a Tx_Ref_Trigger_Gap outside a gap sends no reference message (HDS 10.13.7, REQ-TT-021)
//             19 BUG-316 ECS applies the NumCfg carried with it in the current time master only (REQ-TT-013)
//             20 BUG-315 CAN bus-off in a time-triggered mode is S3: tt_fail, level 3, S3 output until INIT
// Phase B   : CASE 7 drives i_swe_raw_can (model of cfd_ttirq_raw.swe, set by the swe event, cleared by software);
//             CASE 12 also checks that the level returns to 0 after a matrix cycle without S1/S2 event (D-315-2).
// Replay    : python verification/env/run_regression.py tt_b3_<case name>
// ---------------------------------------------------------------------------------------------------------------
module tb_tt_b3 #(
  parameter int CASE    = 1,
  parameter int L2      = 0,
  parameter int EXT     = 0,
  parameter int TTEN    = 1,
  parameter int TRIG    = 16,
  parameter int RAM_LAT = 2
);
  localparam int W = 32 * (4 + 64 / 4);
  localparam int NTU = 8;
  localparam int REF_CLKS = 5 * NTU;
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

  // configuration
  logic init = 1;
  logic [1:0] tt_mode = 2'd2;
  logic tm_en = 0;
  logic [15:0] numcfg = 16'h0000;
  logic [13:0] denom = 14'h2000;
  logic [7:0] tew = 8'd4;
  logic [3:0] rdlc = 4'd4;
  logic [5:0] ccm = 6'd0;
  logic [7:0] ett = 8'd0;
  logic [7:0] appwd_lim = 8'd0;
  logic appwd_kick = 0;
  logic [15:0] tmark = 16'hFFFF;
  logic [1:0] tmark_src = 2'd0, swatch_src = 2'd0;
  logic gap_nig = 0, gap_epe = 0, gap_fgp = 0, gap_tmg = 0;
  logic sgt = 0, ecs = 0;
  logic [15:0] gpre = 16'h0;
  logic [6:0] trig_num = 7'd1;
  logic swatch_pin = 0, evt_pin = 0;
  logic [15:0] numcfg_ecs = 16'h0000;
  logic bus_off = 0, s3;
  logic swe_raw = 0, swe_clr = 0;   // model of cfd_ttirq_raw.swe: set by the swe event, cleared by software

  // trigger RAM model
  logic [31:0] mem [0:63];
  logic ram_req, ram_rsp_valid = 0, ram_rsp_ready;
  logic [31:0] ram_addr, ram_rdata = '0;
  int lat_cnt = -1;
  logic [31:0] lat_addr;
  int ram_reads = 0;
  always @(posedge clk) begin
    ram_rsp_valid <= 1'b0;
    if (lat_cnt > 0) lat_cnt <= lat_cnt - 1;
    else if (lat_cnt == 0) begin
      ram_rsp_valid <= 1'b1; ram_rdata <= mem[lat_addr[5:0]]; lat_cnt <= -1;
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
  logic bsp_block = 0;   // the BSP model refuses the reference frame (busy)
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
  logic tt_fail, permit, trg_valid, active, tm_out, sm_out, ecs_done, sgt_done, qgtp, qcs;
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
    .PARA_CANFD_TT_EN         (32'(TTEN)),
    .PARA_CANFD_TT_L2_EN      (32'(L2)),
    .PARA_CANFD_TT_EXTSYNC_EN (32'(EXT))
  ) dut (
    .i_clk_can(clk), .i_rst_n_can(rst_n), .i_cdc_ready_can(1'b1), .i_init(init),
    .i_tt_en(TTEN != 0), .i_tt_mode(tt_mode), .i_tm_en(tm_en), .i_tm_prio(3'd0), .i_ref_xtd(1'b0), .i_ref_id(REF_ID),
    .i_numcfg(numcfg), .i_denom(denom), .i_ldsdl(3'd7), .i_tt_ecs_cmd_can(ecs), .i_numcfg_ecs_can(numcfg_ecs),
    .i_tt_sgt_cmd_can(sgt),
    .i_gt_pre(gpre), .i_tx_en_window(tew), .i_ref_dlc(rdlc), .i_matrix_cycles_last(ccm),
    .i_expected_tx_triggers(ett), .i_appwd_lim(appwd_lim), .i_appwd_kick(appwd_kick), .i_tmark(tmark),
    .i_tmark_src(tmark_src), .i_swatch_src(swatch_src), .i_gap_nig(gap_nig), .i_gap_epe(gap_epe),
    .i_gap_fgp(gap_fgp), .i_gap_tmg(gap_tmg), .i_refo(7'd0), .i_bus_idle_can(1'b1), .i_trg_chk_en_can(1'b0),
    .o_trg_par_event_can(), .o_san_event_can(),
    .i_trig_start(16'd0), .i_trig_num(trig_num), .o_tt_ram_req_can(ram_req),
    .i_tt_ram_req_ready_can(lat_cnt == -1), .o_tt_ram_addr_can(ram_addr), .i_tt_ram_rsp_valid_can(ram_rsp_valid),
    .o_tt_ram_rsp_ready_can(ram_rsp_ready), .i_tt_ram_rdata_can(ram_rdata), .i_tt_ram_err_can(1'b0),
    .i_tt_ram_err_unc_can(1'b0),
    .i_rx_frame_valid_can(rx_valid), .i_rx_frame_can(rx_frame), .i_rx_new_data_can('0),
    .i_sof_sample_can(sof_tb | sof_bsp),
    .i_tt_evt_trig(evt_pin), .i_tt_swatch_trig(swatch_pin), .i_swe_raw_can(swe_raw), .i_bus_off_can(bus_off),
    .i_tx_permit_power_can(1'b1),
    .i_tx_trigger_ready_can(1'b1), .o_tx_permit_can(permit), .o_tx_trigger_valid_can(trg_valid),
    .o_tx_trigger_buf_can(trg_buf), .o_tx_trigger_merged_can(trg_merged),
    .o_tx_trigger_window_seq_can(trg_wseq), .o_tx_window_seq_can(wseq),
    .o_tt_ref_frame_valid_can(ref_valid), .o_tt_ref_frame_can(ref_frame), .i_tt_ref_frame_ready_can(bsp_cnt == -1 && !bsp_block),
    .i_tt_ref_result_valid_can(res_valid), .o_tt_ref_result_ready_can(ref_res_ready),
    .i_tt_ref_result_success_can(1'b1), .i_tt_ref_result_cancel_can(1'b0), .i_tt_ref_result_err_can(1'b0),
    .i_tt_ref_result_arb_lost_can(1'b0),
    .o_tt_irq_event_can(irq_ev), .o_tt_fail_can(tt_fail), .o_tt_s3_can(s3), .o_tt_err_level_can(elev), .o_tt_cycle_count_can(ccount),
    .o_tt_sync_state_can(sstate), .o_tt_cycle_time_can(ctime), .o_tt_local_time_can(ltime),
    .o_tt_global_time_can(gtime), .o_tt_qgtp_can(qgtp), .o_tt_qcs_can(qcs), .o_tt_ecs_clear_can(ecs_done),
    .o_tt_sgt_clear_can(sgt_done), .o_tt_stopwatch_can(swt), .o_ttb_miss_set_can(ttb_miss),
    .o_ttr_miss_set_can(ttr_miss), .o_evt_ram_flt_can(), .o_tt_time_mark_can(tm_out), .o_tt_sync_mark_can(sm_out),
    .o_tt_cmd_done_can(cmd_done), .o_tt_active_can(active), .o_tt_master_st_can(mst), .o_tt_in_gap_can(in_gap)
  );

  always @(posedge clk) begin
    if (swe_clr) swe_raw <= 1'b0;
    else if (rst_n && irq_ev[E_SWE] === 1'b1) swe_raw <= 1'b1;
  end

  // event counters
  int ev [16];
  int ev_ctime [16];
  int n_sm = 0, n_trg = 0;
  always @(posedge clk) begin
    for (int i = 0; i < 16; i++)
      if (rst_n && irq_ev[i] === 1'b1) begin ev[i] <= ev[i] + 1; ev_ctime[i] <= int'(ctime); end
    if (rst_n && sm_out === 1'b1) n_sm <= n_sm + 1;
  end
  task automatic clr_ev();
    for (int i = 0; i < 16; i++) ev[i] = 0;
    n_sm = 0;
  endtask

  task automatic chk(input logic ok, input string what);
    checks++;
    if (!ok) begin errors++; $display("FAIL %s", what); end
    else $display("ok   %s", what);
  endtask

  function automatic logic [31:0] trig(input logic [2:0] ty, input logic [5:0] msg, input logic [6:0] code,
                                       input logic [15:0] mark);
    return {ty, msg, code, mark};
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
                        output logic [15:0] smark, input logic rel = 1'b0);
    @(negedge clk);
    smark = ltime;
    if (rel) mmark = 16'(smark + mmark);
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
    while (bsp_cnt != -1 && g < 10 * REF_CLKS) begin @(posedge clk); g++; end
    repeat (2) @(posedge clk);
  endtask

  initial begin
    logic [15:0] s1, s2, o0, o1;
    int c0, c1, idx;
    for (int i = 0; i < 64; i++) mem[i] = trig(T_END, 6'd0, 7'd0, 16'hFFFF);
    for (int i = 0; i < 16; i++) begin ev[i] = 0; ev_ctime[i] = 0; end
    repeat (4) @(posedge clk);
    rst_n = 1;
    repeat (4) @(posedge clk);
    case (CASE)
      // ---------------------------------------------------------------- BUG-301
      1: begin
        tt_mode = 2; tm_en = 0;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd2000); trig_num = 1;
        leave_init();
        ntu(20);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h1000, s1);
        repeat (4) @(posedge clk);
        o0 = gtime - ltime;
        chk(o0 == 16'(16'h1000 - s1), $sformatf("first reference aligns the offset: %h, expected %h", o0, 16'(16'h1000 - s1)));
        // error -1: expected step 0 (asr(-1) + 1)
        ntu(30);
        rx_ref(6'd0, 1'b0, 1'b0, 16'(o0 - 16'd1), s2, 1'b1);
        repeat (4) @(posedge clk);
        o1 = gtime - ltime;
        chk(o1 == o0, $sformatf("error -1: offset %h after the reference, expected %h (step 0)", o1, o0));
        // error +5: expected step +3
        o0 = o1; ntu(30);
        rx_ref(6'd0, 1'b0, 1'b0, 16'(o0 + 16'd5), s2, 1'b1);
        repeat (4) @(posedge clk);
        o1 = gtime - ltime;
        chk(o1 == 16'(o0 + 16'd3), $sformatf("error +5: offset %h, expected %h (step +3)", o1, 16'(o0 + 16'd3)));
        // error -5: expected step -2
        o0 = o1; ntu(30);
        rx_ref(6'd0, 1'b0, 1'b0, 16'(o0 - 16'd5), s2, 1'b1);
        repeat (4) @(posedge clk);
        o1 = gtime - ltime;
        chk(o1 == 16'(o0 - 16'd2), $sformatf("error -5: offset %h, expected %h (step -2)", o1, 16'(o0 - 16'd2)));
      end
      // ---------------------------------------------------------------- BUG-302
      2: begin
        tt_mode = 2; tm_en = 1; ccm = 6'd3; rdlc = 4'd1;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40); trig_num = 1;
        leave_init();
        for (int k = 0; k < 6; k++) begin
          wait_sent(k + 1, 200);
          wait_result();
          chk(n_sent == k + 1, $sformatf("reference %0d sent", k + 1));
          chk(ccount == sent[k][133:128],
              $sformatf("reference %0d carried count %0d; master count in the cycle it starts %0d (expected equal)",
                        k + 1, sent[k][133:128], ccount));
        end
      end
      // ---------------------------------------------------------------- BUG-303
      3: begin
        tt_mode = 2; tm_en = 1; rdlc = 4'd4;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40); trig_num = 1;
        leave_init();
        wait_sent(1, 200); wait_result();
        ntu(5);
        gpre = 16'h4000;
        @(negedge clk) sgt = 1;
        @(negedge clk) sgt = 0;
        repeat (3) @(posedge clk);
        o0 = gtime - ltime;
        $display("info offset after SGT %h (global %h local %h)", o0, gtime, ltime);
        wait_sent(2, 200);
        chk(sent[1][136] == 1'b1, $sformatf("reference after SGT carries Disc = %b, expected 1", sent[1][136]));
        wait_result();
        o1 = gtime - ltime;
        chk(o1 == o0, $sformatf("global offset after the own reference %h, expected the preset offset %h", o1, o0));
        wait_sent(3, 200); wait_result();
        chk(sent[2][136] == 1'b0, $sformatf("second reference after SGT carries Disc = %b, expected 0", sent[2][136]));
        o1 = gtime - ltime;
        chk(o1 == o0, $sformatf("global offset after the second reference %h, expected %h", o1, o0));
      end
      // ---------------------------------------------------------------- BUG-306
      4: begin
        tt_mode = 3; tm_en = 1; rdlc = 4'd1;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40);
        mem[1] = trig(T_WATCH, 6'd0, 7'd0, 16'd60);
        trig_num = 2;
        leave_init();
        wait_sent(2, 200); wait_result();
        @(negedge clk) gap_nig = 1;
        repeat (4) @(negedge clk);
        gap_nig = 0;
        wait_sent(3, 200);
        chk(sent[2][135] == 1'b1, $sformatf("reference after nig carries Next_is_Gap = %b", sent[2][135]));
        wait_result();
        clr_ev();
        ntu(100);
        chk(ev[E_GAP] == 1, $sformatf("gap started at the Tx_Ref trigger: %0d gap events", ev[E_GAP]));
        chk(ev[E_WTR] == 0 && tt_fail == 1'b0,
            $sformatf("master in the gap: %0d wtr events, tt_fail %b (expected 0, 0)", ev[E_WTR], tt_fail));
      end
      // ---------------------------------------------------------------- BUG-307
      5: begin
        tt_mode = 2; tm_en = 0;
        mem[0] = trig(T_WATCH, 6'd0, 7'd0, 16'd1000); trig_num = 1;
        leave_init();
        ntu(10);
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(5);
        rx_ref(6'd1, 1'b0, 1'b0, 16'h0, s1);
        ntu(5);
        for (int i = 0; i < 16; i++)
          chk(ev[i] == 0, $sformatf("TT_EN=0: event %0d raised %0d times, expected 0", i, ev[i]));
        chk(n_sm == 0, $sformatf("TT_EN=0: o_tt_sync_mark pulsed %0d times, expected 0", n_sm));
        chk(sstate == 2'd0 && ccount == 6'd0, $sformatf("TT_EN=0: sync state %0d count %0d, expected 0 0", sstate, ccount));
        chk(active == 1'b0, $sformatf("TT_EN=0 with tt_mode 2: o_tt_active_can %b, expected 0", active));
      end
      // ---------------------------------------------------------------- BUG-308
      6: begin
        tt_mode = 0; appwd_lim = 8'd1;
        leave_init();
        clr_ev();
        ntu(300);
        chk(ev[E_APW] == 0 && tt_fail == 0 && elev == 0,
            $sformatf("tt_mode 0: apw %0d tt_fail %b level %0d, expected 0 0 0", ev[E_APW], tt_fail, elev));
      end
      // ---------------------------------------------------------------- BUG-309
      7: begin
        logic swe_sw;
        tt_mode = 2; swatch_src = 2'd0;  // local time
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd2000); trig_num = 1;
        swatch_src = 2'd1;
        leave_init();
        clr_ev();
        ntu(10);
        @(negedge clk) swatch_pin = 1; ntu(2); @(negedge clk) swatch_pin = 0;
        ntu(2);
        chk(ev[E_SWE] == 1, $sformatf("first edge captured: %0d swe events", ev[E_SWE]));
        o0 = swt;
        // software clears swe (W1C of cfd_ttirq_raw.swe): the next capture is armed (HDS 10.13.9)
        chk(swe_raw == 1'b1, "swe raw bit set by the capture");
        @(negedge clk) swe_clr = 1;
        @(negedge clk) swe_clr = 0;
        swe_sw = 0;
        ntu(10);
        @(negedge clk) swatch_pin = 1; ntu(2); @(negedge clk) swatch_pin = 0;
        ntu(2);
        chk(ev[E_SWE] == 2 && swt != o0,
            $sformatf("edge after the swe clear: %0d swe events, stop-watch %h (first %h), expected a second capture",
                      ev[E_SWE], swt, o0));
      end
      // ---------------------------------------------------------------- BUG-310
      8: begin
        tt_mode = 2; ccm = 6'd3;
        mem[0] = trig(T_RX, 6'd0, 7'b0000100, 16'd100);
        mem[1] = trig(T_RX, 6'd1, 7'b0000101, 16'd100);
        mem[2] = trig(T_RX, 6'd2, 7'b0000110, 16'd100);
        mem[3] = trig(T_RX, 6'd3, 7'b0000111, 16'd100);
        mem[4] = trig(T_RX, 6'd4, 7'b0000000, 16'd101);
        trig_num = 5;
        leave_init();
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(150);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        c0 = 0;
        for (int k = 0; k < 150 * NTU; k++) begin
          @(posedge clk);
          if (ttr_miss[4]) begin c0++; c1 = int'(ctime); end
        end
        chk(ev[E_CFE] == 0, $sformatf("no cfe for a sorted list with equal marks of other cycles: %0d cfe", ev[E_CFE]));
        chk(c0 == 1, $sformatf("Rx trigger at mark 101 activated %0d times (expected 1)", c0));
      end
      // ---------------------------------------------------------------- BUG-311
      9: begin
        int seq1, seq2, permit_lo;
        tt_mode = 2; tew = 8'd5;
        mem[0] = trig(T_SGL, 6'd1, 7'd0, 16'd100);
        mem[1] = trig(T_SGL, 6'd2, 7'd0, 16'd105);
        trig_num = 2;
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(150);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        seq1 = -1; seq2 = -1; permit_lo = 0;
        for (int k = 0; k < 120 * NTU; k++) begin
          @(posedge clk);
          if (trg_valid && trg_buf == 6'd1) seq1 = int'(trg_wseq);
          if (trg_valid && trg_buf == 6'd2) seq2 = int'(trg_wseq);
          if (ctime >= 16'd106 && ctime <= 16'd109 && !permit) permit_lo++;
        end
        chk(seq1 >= 0 && seq2 >= 0, $sformatf("both triggers issued (tags %0d %0d)", seq1, seq2));
        chk(seq2 != seq1, $sformatf("trigger at 105 = 100 + tew opens a new window: tag %0d, first %0d", seq2, seq1));
        chk(permit_lo == 0, $sformatf("Tx_Enable open for tew NTU after the second trigger: closed in %0d clocks", permit_lo));
      end
      // ---------------------------------------------------------------- BUG-312
      10: begin
        tt_mode = 2;
        for (int i = 0; i < TRIG; i++) mem[i] = trig(T_RX, 6'(i), 7'd0, 16'(2 + i));
        trig_num = 7'(TRIG);
        clr_ev();
        @(negedge clk) init = 0;
        ntu(150);
        chk(ram_reads == TRIG, $sformatf("cache loaded %0d words", ram_reads));
        chk(ev[E_CFE] == 0, $sformatf("first trigger at mark 2 after a %0d-word load: %0d cfe (expected 0)", TRIG, ev[E_CFE]));
      end
      // ---------------------------------------------------------------- BUG-314
      11: begin
        tt_mode = 2; tew = 8'd10;
        // a) Tx_Merged followed by a Watch trigger
        mem[0] = trig(T_MRG, 6'd1, 7'd0, 16'd100);
        mem[1] = trig(T_WATCH, 6'd0, 7'd0, 16'd200);
        trig_num = 2; clr_ev();
        leave_init(); ntu(10);
        chk(ev[E_CFE] == 1, $sformatf("a) Tx_Merged not followed by Single/Merged: %0d cfe, expected 1", ev[E_CFE]));
        enter_init();
        // b) Rx trigger inside the Tx_Enable window of a matching Tx trigger
        mem[0] = trig(T_SGL, 6'd1, 7'd0, 16'd100);
        mem[1] = trig(T_RX, 6'd0, 7'd0, 16'd105);
        mem[2] = trig(T_WATCH, 6'd0, 7'd0, 16'd200);
        trig_num = 3; clr_ev();
        leave_init(); ntu(10);
        chk(ev[E_CFE] == 1, $sformatf("b) Rx trigger inside a Tx_Enable window: %0d cfe, expected 1", ev[E_CFE]));
        enter_init();
        // c) EndOfList words after the Watch trigger inside trig_num are legal
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd100);
        mem[1] = trig(T_WATCH, 6'd0, 7'd0, 16'd200);
        mem[2] = trig(T_END, 6'd0, 7'd0, 16'hFFFF);
        mem[3] = trig(T_END, 6'd0, 7'd0, 16'hFFFF);
        trig_num = 4; clr_ev();
        leave_init(); ntu(10);
        chk(ev[E_CFE] == 0, $sformatf("c) EndOfList after the Watch trigger: %0d cfe, expected 0", ev[E_CFE]));
      end
      // ---------------------------------------------------------------- BUG-315
      12: begin
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd2000); trig_num = 1;
        leave_init();
        ntu(10);
        rx_ref(6'd0, 1'b0, 1'b0, 16'h1000, s1);
        ntu(40);
        clr_ev();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h1000, s1);  // d_master = 0: compensation suspended, gte
        ntu(5);
        chk(ev[E_GTE] == 1, $sformatf("gte raised %0d times", ev[E_GTE]));
        chk(elev == 2'd1, $sformatf("gte is an S1 source: error level %0d, expected 1", elev));
        // D-315-2: S1/S2 are re-evaluated per matrix cycle (ccm 0: each reference starts a matrix cycle). With master
        // marks that follow the local time (d_master = d_local) the drift correction is exact and raises no gte.
        ntu(40); rx_ref(6'd0, 1'b0, 1'b0, 16'h3000, s1, 1'b1);
        ntu(40); rx_ref(6'd0, 1'b0, 1'b0, 16'h3000, s1, 1'b1);
        ntu(40); clr_ev(); rx_ref(6'd0, 1'b0, 1'b0, 16'h3000, s1, 1'b1);
        ntu(10);
        chk(ev[E_GTE] == 0, $sformatf("exact drift: %0d gte", ev[E_GTE]));
        chk(elev == 2'd0, $sformatf("after a matrix cycle without S1/S2 event: error level %0d, expected 0", elev));
      end
      // ---------------------------------------------------------------- BUG-317
      13: begin
        tt_mode = 2;
        mem[0] = trig(T_WATCH, 6'd0, 7'd0, 16'd50); trig_num = 1;
        clr_ev();
        leave_init();
        ntu(100);
        chk(ev[E_IWT] == 0, $sformatf("no message seen: iwt raised %0d times at cycle time %0d before the maximum cycle time",
                                      ev[E_IWT], ev_ctime[E_IWT]));
        while (ctime != 16'hFFFF) @(posedge clk);
        ntu(3);
        chk(ev[E_IWT] == 1, $sformatf("iwt at the Initial_Watch_Trigger (maximum cycle time): %0d events", ev[E_IWT]));
      end
      // ---------------------------------------------------------------- BUG-318
      14: begin
        tt_mode = 1; tm_en = 1; rdlc = 4'd1;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40); trig_num = 1;
        clr_ev();
        @(negedge clk) init = 0;
        ntu(100);
        chk(ram_reads == 0, $sformatf("tt_mode 1: %0d trigger words loaded, expected 0", ram_reads));
        chk(n_sent == 0, $sformatf("tt_mode 1: %0d reference messages sent, expected 0", n_sent));
        chk(active == 1'b0, $sformatf("tt_mode 1: o_tt_active_can %b, expected 0 (sleep allowed)", active));
      end
      // ---------------------------------------------------------------- BUG-319
      15: begin
        int sbc_k [5], ssm_k [5], csm_k [5];
        tt_mode = 2; ccm = 6'd3;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd2000); trig_num = 1;
        leave_init();
        for (int k = 0; k < 5; k++) begin
          clr_ev();
          rx_ref(6'((k + 1) % 4), 1'b0, 1'b0, 16'h0, s1);
          ntu(5);
          sbc_k[k] = ev[E_SBC]; ssm_k[k] = ev[E_SSM]; csm_k[k] = ev[E_CSM];
          $display("info reference %0d count %0d: sbc %0d ssm %0d csm %0d state %0d", k + 1, (k + 1) % 4,
                   sbc_k[k], ssm_k[k], csm_k[k], sstate);
        end
        for (int k = 0; k < 5; k++)
          chk(sbc_k[k] == 1, $sformatf("reference %0d: sbc %0d, expected 1 (start of basic cycle)", k + 1, sbc_k[k]));
        for (int k = 0; k < 5; k++)
          chk(ssm_k[k] == (((k + 1) % 4 == 0) ? 1 : 0),
              $sformatf("reference %0d (count %0d): ssm %0d, expected %0d (start of matrix cycle)", k + 1, (k + 1) % 4,
                        ssm_k[k], ((k + 1) % 4 == 0) ? 1 : 0));
        for (int k = 2; k < 5; k++)
          chk(csm_k[k] == 0, $sformatf("reference %0d in schedule: csm %0d, expected 0 (no change of mode)", k + 1, csm_k[k]));
      end
      // ---------------------------------------------------------------- BUG-321
      16: begin
        int dlc0;
        tt_mode = 2; tm_en = 1; rdlc = 4'd0;   // the CSR reset value
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40); trig_num = 1;
        clr_ev();
        leave_init();
        ntu(200);
        dlc0 = 0;
        for (int k = 0; k < n_sent && k < 16; k++) if (sent[k][51:48] == 4'd0) dlc0++;
        $display("info rdlc 0: %0d references sent, cfe %0d", n_sent, ev[E_CFE]);
        chk(dlc0 == 0, $sformatf("level-1 master with rdlc 0: %0d reference messages of DLC 0 sent, expected 0", dlc0));
      end
      // ---------------------------------------------------------------- BUG-322
      17: begin
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd30);
        mem[1] = trig(T_RX, 6'd1, 7'd0, 16'd60);
        trig_num = 2;
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);              // state FIRST
        while (ctime != 16'd24) @(negedge clk);
        @(negedge clk) sof_tb = 1;
        @(negedge clk) sof_tb = 0;
        // the frame-valid pulse of the next reference falls in the clock of the trigger at mark 30
        idx = 0;
        while (!(dut.w_trigger_tick === 1'b1) && idx < 20 * NTU) begin @(negedge clk); idx++; end
        chk(idx < 20 * NTU, "trigger at mark 30 reached");
        rx_frame = '0;
        rx_frame[28:0] = {REF_ID[28:21], 3'd0, 18'd0};
        rx_frame[51:48] = 4'd1;
        rx_valid = 1;
        @(negedge clk) rx_valid = 0;                       // state SCHEDULE: Rx triggers now check reception
        c0 = 0; c1 = 0;
        for (int k = 0; k < 80 * NTU; k++) begin
          @(posedge clk);
          if (ttr_miss[0]) c0++;
          if (ttr_miss[1]) c1++;
        end
        chk(sstate == 2'd2, $sformatf("sync state %0d, expected 2 (in schedule)", sstate));
        chk(c0 == 1, $sformatf("new basic cycle starts at entry 0: Rx trigger at 30 activated %0d times, expected 1", c0));
        chk(c1 == 1, $sformatf("Rx trigger at 60 activated %0d times, expected 1", c1));
      end
      // ---------------------------------------------------------------- BUG-323
      18: begin
        tt_mode = 3; tm_en = 1; rdlc = 4'd1;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40);
        mem[1] = trig(T_REFG, 6'd0, 7'd0, 16'd100);
        trig_num = 2;
        bsp_block = 1;                                     // the attempt at 40 is refused
        clr_ev();
        leave_init();
        idx = 0;
        while (ctime < 16'd50 && idx < 200 * NTU) begin @(negedge clk); idx++; end
        chk(ev[E_TXU] >= 1, $sformatf("refused reference attempt at 40: %0d txu", ev[E_TXU]));
        bsp_block = 0;
        ntu(100);                                          // past the Tx_Ref_Trigger_Gap at 100
        chk(in_gap == 1'b0, "no gap");
        chk(n_sent == 0, $sformatf("Tx_Ref_Trigger_Gap outside a gap: %0d reference messages sent, expected 0", n_sent));
      end
      // ---------------------------------------------------------------- BUG-316
      19: begin
        tt_mode = 2; tm_en = 1; rdlc = 4'd4; numcfg = 16'h0000;
        mem[0] = trig(T_REF, 6'd0, 7'd0, 16'd40); trig_num = 1;
        leave_init();
        // ECS before the node is the current time master: done pulse, no effect
        numcfg_ecs = 16'h0100;
        @(negedge clk) ecs = 1;
        repeat (4) @(negedge clk);
        ecs = 0;
        chk(dut.reg_num_cfg == 17'h10000 && dut.reg_num_act == 17'h10000,
            $sformatf("ECS on a node that is not the current master: NumCfg %h NumAct %h, expected 10000", dut.reg_num_cfg,
                      dut.reg_num_act));
        wait_sent(1, 200); wait_result();
        chk(mst == 2'd1, $sformatf("master state %0d, expected 1 (current time master)", mst));
        numcfg_ecs = 16'h0040;
        @(negedge clk) ecs = 1;
        repeat (4) @(negedge clk);
        ecs = 0;
        chk(dut.reg_num_cfg == 17'h10040 && dut.reg_num_act == 17'h10040,
            $sformatf("ECS on the current master: NumCfg %h NumAct %h, expected 10040", dut.reg_num_cfg, dut.reg_num_act));
        chk(ev[E_CFE] == 0 && tt_fail == 0, "no error");
      end
      // ---------------------------------------------------------------- BUG-315
      20: begin
        tt_mode = 2;
        mem[0] = trig(T_RX, 6'd0, 7'd0, 16'd2000); trig_num = 1;
        leave_init();
        rx_ref(6'd0, 1'b0, 1'b0, 16'h0, s1);
        ntu(5);
        chk(s3 == 1'b0 && elev == 2'd0, $sformatf("before bus-off: S3 %b level %0d", s3, elev));
        @(negedge clk) bus_off = 1;
        ntu(5);
        chk(tt_fail == 1'b1 && s3 == 1'b1 && elev == 2'd3,
            $sformatf("CAN bus-off in tt_mode 2: tt_fail %b S3 %b level %0d, expected 1 1 3", tt_fail, s3, elev));
        enter_init();
        chk(tt_fail == 1'b0 && s3 == 1'b0, $sformatf("INIT clears S3: tt_fail %b S3 %b", tt_fail, s3));
        // bus-off still present after INIT (recovery runs after INIT is cleared): no new S3 without a new entry
        @(negedge clk) init = 0;
        ntu(10);
        chk(s3 == 1'b0, $sformatf("bus-off level held over INIT: S3 %b, expected 0 (S3 at bus-off entry)", s3));
        @(negedge clk) bus_off = 0;
      end
      default: chk(1'b0, "unknown CASE");
    endcase
    $display("%s CASE=%0d: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, checks, errors);
    $finish;
  end
endmodule

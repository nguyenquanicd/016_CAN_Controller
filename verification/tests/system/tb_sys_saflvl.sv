`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// ---------------------------------------------------------------------------------------------------------------
// Testcase  : tb_sys_saflvl (impl-2026-12-21 B6-Y, BUG-607, review F-66 / RI-95, PB-37)
// Purpose   : the safety level presets, the integrator's entry point (HDS 18.3.1, REQ-SAFE-004): every mechanism of
//             the level is built from PARA_CANFD_SAF_LEVEL alone (all single PARA_CANFD_SAF_xx_EN left at 0) and works.
//             Build with -DSAF_LEVEL_N=1 (b6y_saf_l1) or -DSAF_LEVEL_N=2 (b6y_saf_l2, CFG-SAFE without DUP); SAF_MASK_N 0.
// Expected build (HDS section 8, LPARA_CANFD_SAF_xx): level 1 = RAM, WDT, REG, LOCK, INJ; level 2 adds CLK, CNT, FSM,
//             E2E, TXC, SAN, TRG when PARA_CANFD_TT_EN is 1 and DMA when PARA_CANFD_DMA_EN is 1; DUP from no level.
// Checks    : S1 cfd_feat0 safety bits and cfd_feat1 saf_level / saf_inj / saf_dup equal the expected build
//             S2 counter compare SM-06 (forced TEC difference, cnt_chk_en 1): level 2 sets cnt_cmp, o_saf_err and INIT
//                (reaction stop, reset value); level 1 sets nothing (CNT not built)
//             S3 Message RAM errors SM-01 (i_mram_err_cor / _unc during a reception, ram_chk_en 1): ram_cor only and
//                the frame stored; ram_unc and INIT (stop) - in both levels
//             S4 Message RAM access watchdog SM-02 (a RAM that does not acknowledge within cfd_mram_wdt.limit, wdt_en 1):
//                ram_wdt and o_saf_err - in both levels
//             S5 clean traffic with the run-time checks of the level enabled (ram, par, and on level 2 cnt, fsm, e2e,
//                txc): no flag in either direction of traffic (no false alarm of a preset mechanism)
//             S6 every flag of cfd_saf_sts forced through cfd_saf_inj (INJ is in both presets): set exactly when its
//                owner is in the expected build (reactions report only)
// Not checked: the detection of CLK, FSM, E2E, TXC, SAN, DMA by a real fault in the preset build (TEST-032 in the
//             explicit-option builds tb_sys_clkm, tb_sys_fsmc, tb_sys_e2e, tb_sys_txcd, tb_sys_san, tb_sys_dma); the
//             elaboration stop of an illegal single parameter (owned by the top-level checks of batch B4).
// Replay    : python verification/env/run_regression.py b6y_saf_l1 b6y_saf_l2
// ---------------------------------------------------------------------------------------------------------------
module tb_sys_saflvl;
`include "sys_env.svh"
`include "sys_err_env.svh"

  localparam int LEVEL = `SAF_LEVEL_N;
  localparam logic [15:0] R_FEAT1 = 16'h004, R_FEAT0 = 16'h008, R_MRAM_WDT = 16'h074, R_SAF_CTRL = 16'h300,
                          R_SAF_STS = 16'h30C, R_SAF_INJ = 16'h310, R_SAF_RCT = 16'h318;
  localparam logic [31:0] PAR_CHK_EN = 32'h2, CNT_CHK_EN = 32'h8, E2E_CHK_EN = 32'h10, RAM_CHK_EN = 32'h20,
                          FSM_CHK_EN = 32'h40, TXC_CHK_EN = 32'h80;
  // the preset of HDS 18.3.1 and the features it needs (bit order RAM, WDT, REG, LOCK, CLK, CNT, FSM, E2E, TXC, TRG, DMA,
  // INJ, DUP, SAN), written here from the HDS, not copied from the RTL
  localparam logic [13:0] PRESET = (LEVEL == 1) ? 14'b00_1000_0000_1111 : (LEVEL == 2) ? 14'b10_1111_1111_1111 : 14'd0;
  localparam logic [13:0] FEATOK = {3'b111, 1'(`DMA_EN_N), 1'(`TT_EN_N), 9'h1FF};
  localparam logic [13:0] BUILD  = 14'(`SAF_MASK_N) | (PRESET & FEATOK);
  // flag f of cfd_saf_sts and the build bit of its owner
  localparam int OWNER [14] = '{0, 0, 1, 2, 4, 5, 6, 7, 3, 8, 9, 10, 12, 13};
  localparam string NAME [14] = '{"ram_cor", "ram_unc", "ram_wdt", "reg_par", "clk_err", "cnt_cmp", "st_cmp", "e2e_err",
                                   "lk_viol", "txc_par", "trg_par", "dma_wdt", "dup_cmp", "san_err"};

  frame_t f;
  logic ok, got;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;
  logic [8:0] tec0;

  task automatic saf_enable(input logic [31:0] bits);
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_SAF_CTRL, bits);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
  endtask
  task automatic clear_all();
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    do n_rx0_pop(0, got, w0, w1, w2, d); while (got);
  endtask
  task automatic send0(input frame_t fr, input logic [15:0] m);
    n_put_tx(0, 0, fr.id29, fr.xtd, fr.rtr, fr.fdf, fr.brs, fr.dlc, fr.data, m);
    n_tx_request(0, 32'd1);
    n_wait_tx_done(0, 0, 1500000, ok);
    #60000;
  endtask

  initial begin
    $display("INFO SAF_LEVEL %0d SAF_MASK_N %0d TT_EN %0d DMA_EN %0d: expected build %b", LEVEL, `SAF_MASK_N, `TT_EN_N,
             `DMA_EN_N, BUILD);
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    f = pat(11'h3B0, 4'd4);

    case_begin("S1", "option flags of the preset build");
    rd(2, R_FEAT0, v);
    chk({v[31:27], v[22:17]} === {BUILD[10], BUILD[9], BUILD[8], BUILD[6], BUILD[1], BUILD[7], BUILD[5], BUILD[4], BUILD[3],
                                  BUILD[2], BUILD[0]},
        $sformatf("cfd_feat0 safety bits: dma %b trg %b txc %b fsm %b wdt %b e2e %b cnt %b clk %b lock %b reg %b ram %b, expected build %b",
                  v[31], v[30], v[29], v[28], v[27], v[22], v[21], v[20], v[19], v[18], v[17], BUILD));
    rd(2, R_FEAT1, v);
    chk(v[29:28] === 2'(LEVEL), $sformatf("cfd_feat1.saf_level %0d, expected %0d", v[29:28], LEVEL));
    chk(v[30] === BUILD[11] && v[31] === BUILD[12], $sformatf("cfd_feat1 saf_inj %b saf_dup %b, expected %b %b", v[30], v[31],
                                                              BUILD[11], BUILD[12]));
    case_end();

    case_begin("S2", "counter compare SM-06 of the preset");
    tec0 = n2.dut.u_eml.reg_tec;                               // the mirror holds the same value: restored after the case
    n2.dut.u_eml.reg_tec = 9'd7;
    #4000;
    rd(2, R_SAF_STS, v);
    chk(v[5] === 1'b0, $sformatf("cnt_cmp set (%h) although cnt_chk_en is 0", v));
    saf_enable(CNT_CHK_EN);
    n2.dut.u_eml.reg_tec = 9'd11;
    #6000;
    rd(2, R_SAF_STS, v);
    if (BUILD[5]) begin
      chk(v[5] === 1'b1, $sformatf("level %0d: cfd_saf_sts %h, cnt_cmp not set by a counter difference (CNT is in the preset)", LEVEL, v));
      chk(n2.o_saf_err === 1'b1, "o_saf_err not raised by the counter compare");
      rd(2, R_CTRL, v);
      chk(v[0] === 1'b1, $sformatf("cfd_ctrl %h: INIT not set although r_cnt_cmp is stop", v));
    end else begin
      chk(v[13:0] === 14'd0, $sformatf("level %0d: cfd_saf_sts %h after a counter difference, CNT is not built", LEVEL, v));
    end
    n2.dut.u_eml.reg_tec = tec0;                               // remove the injected fault before the clear
    #4000;
    saf_enable(32'd0);
    clear_all();
    case_end();

    case_begin("S3", "Message RAM errors SM-01 of the preset");
    saf_enable(RAM_CHK_EN);
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    #4000;
    n2.mram_err_cor = 1'b1;
    send0(f, 16'hF001);
    n2.mram_err_cor = 1'b0;
    rd(2, R_SAF_STS, v);
    chk(v[0] === 1'b1 && v[1] === 1'b0, $sformatf("level %0d: cfd_saf_sts %h, expected ram_cor only (RAM is in the preset)", LEVEL, v));
    chk(n2.o_saf_err === 1'b1, "o_saf_err not raised by the corrected error");
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b0, $sformatf("cfd_ctrl %h: INIT set by a report-only fault", v));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got, "the frame was not stored after a corrected RAM error");
    if (got) check_rx("corrected RAM error N2", f, w0, w1, w2, d);
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    n2.mram_err_unc = 1'b1;
    send0(f, 16'hF002);
    n2.mram_err_unc = 1'b0;
    rd(2, R_SAF_STS, v);
    chk(v[1] === 1'b1, $sformatf("level %0d: cfd_saf_sts %h, ram_unc not set", LEVEL, v));
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b1, $sformatf("cfd_ctrl %h: INIT not set although r_ram_unc is stop", v));
    clear_all();
    saf_enable(32'd0);
    case_end();

    case_begin("S5", "clean traffic with the run-time checks of the preset enabled: no flag");
    saf_enable(BUILD[5] ? (RAM_CHK_EN | PAR_CHK_EN | CNT_CHK_EN | FSM_CHK_EN | E2E_CHK_EN | TXC_CHK_EN)
                        : (RAM_CHK_EN | PAR_CHK_EN));
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    #4000;
    for (int k = 0; k < 3; k++) begin
      f = mk_std(11'h200 + 11'(k), 4'(k + 3), 1'b0);
      send_frame(0, 0, f, 16'hC000 + 16'(k));
      #20000;
      expect_rx(2, "N2 clean traffic", f);
      expect_rx(1, "N1 clean traffic", f);
      f = mk_ext(29'h0ABCD00 + 29'(k), 4'd8, 1'b0);
      send_frame(2, 1, f, 16'hC100 + 16'(k));
      #20000;
      expect_rx(0, "N0 from N2 clean traffic", f);
      expect_rx(1, "N1 from N2 clean traffic", f);
    end
    rd(2, R_SAF_STS, v);
    chk(v[13:0] === 14'd0, $sformatf("level %0d: cfd_saf_sts %h after clean traffic with the checks on, expected 0", LEVEL, v));
    chk(n2.o_saf_err === 1'b0, "o_saf_err high after clean traffic");
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b0, $sformatf("cfd_ctrl %h: INIT set during clean traffic", v));
    saf_enable(32'd0);
    case_end();

    case_begin("S4", "Message RAM access watchdog SM-02 of the preset");
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_MRAM_WDT, (32'd1 << 16) | 32'd8);          // wdt_en 1, limit 8 BUS clocks
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    n2.ram_extra = 40;                                         // the RAM of node 2 answers after more than 40 clocks
    f = pat(11'h3B1, 4'd4);
    send0(f, 16'hF003);
    rd(2, R_SAF_STS, v);
    chk(v[2] === 1'b1, $sformatf("level %0d: cfd_saf_sts %h, ram_wdt not set by a RAM without acknowledge (WDT is in the preset)", LEVEL, v));
    chk(n2.o_saf_err === 1'b1, "o_saf_err not raised by the RAM access watchdog");
    n2.ram_extra = 0;
    #20000;
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_MRAM_WDT, 32'h0000_FFFF);                 // reset value: wdt_en 0
    clear_all();
    case_end();

    case_begin("S6", "each flag forced through cfd_saf_inj is set exactly when its owner is in the preset");
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_SAF_RCT, 32'd0);                          // report only
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    n2.saf_inj = 1'b1;
    for (int k = 0; k < 14; k++) begin
      n_apb_write(2, R_SAF_STS, 32'h3FFF);
      n_apb_write(2, R_SAF_INJ, 32'd1 << k);
      #4000;
      n_apb_write(2, R_SAF_INJ, 32'd0);
      #2000;
      rd(2, R_SAF_STS, v);
      if (BUILD[OWNER[k]])
        chk(v[13:0] === (14'd1 << k), $sformatf("%s: cfd_saf_sts %h, expected only this flag (in the level %0d preset)", NAME[k], v[13:0], LEVEL));
      else
        chk(v[13:0] === 14'd0, $sformatf("%s: cfd_saf_sts %h, expected no flag (not in the level %0d preset)", NAME[k], v[13:0], LEVEL));
    end
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    n2.saf_inj = 1'b0;
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

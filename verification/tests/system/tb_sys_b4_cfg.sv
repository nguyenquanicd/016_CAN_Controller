`timescale 1ns/1ps
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define CAN_HALF_N0 12.5
`define CAN_HALF_N1 12.5
`define CAN_HALF_N2 12.5
// Testcase  : tb_sys_b4_cfg (impl review 2026-12-21, batch B4). Build: run_system.py tb_sys_b4_cfg +define+SAF_MASK_N=1
//             N2 is built with PARA_CANFD_DMA_EN = 0 and PARA_CANFD_SAF_LEVEL = 2 (defparam below) and the explicit
//             PARA_CANFD_SAF_RAM_EN = 1 (SAF_MASK_N = 1); N0 and N1 are default builds with the RAM mechanism.
// Cases (each FAIL line is tagged with the bug it belongs to):
//   B4-405 (BUG-405, PB-34): DMA_EN = 0: a write of cfd_dma_cfg.rx0_dma = 1 and a received frame shall not raise
//          o_dma_req_rx0 (REQ-PARAM-001, HDS 6.2: outputs of a disabled feature tied low).
//   B4-415 (BUG-415, F-61): a corrected / an uncorrectable message RAM error (real ECC inputs) shall set the interrupt raw
//          bit saf_cor (bit 27) / saf_unc (bit 28) of cfd_irq_raw (HDS interrupt table, line 1004).
//   B4-407 (BUG-407, PB-37): SAF_LEVEL = 2 (HDS 18.3.1): the memory watchdog (WDT) and the counter mirror (CNT) of the
//          preset shall detect: a RAM access longer than the limit sets ram_wdt, a TEC differing from its mirror sets
//          cnt_cmp (cfd_feat0 already reports both as built).
//   B4-410 (BUG-410, F-46): ef_num = 100 (limit 64): cfd_sts.cfg_fix shall be 1 (phase B, 2026-12-22) and the extended
//          filter walk shall read at most 64 elements (128 words);
//          then sf_num = 200 (limit 128): the standard walk shall end after at most 128 elements and the frame shall be
//          stored (REQ-MSG-003 limits; out-of-range values clamped). The standard case also shows the hang of BUG-205 (B2).
//   B4-401 (BUG-401, PB-17): the bus-off event reaches the BUS domain in the same clock as an APB write of cfd_ctrl with
//          INIT = 0: INIT shall still be set (REQ-ERR-003; HDS: "the hardware repeats the load while init_ack stays 0").
//   B4-117 (BUG-117, phase B): an invalid timing tuple (dbrp different from nbrp) written in INIT shall keep
//          cfd_sts.cfg_fix at 1 while the tuple stays invalid (HDS 10.6.1 "cfg_fix remains set"), and 0 again after the
//          valid tuple is restored. BUG-625: the check takes place when INIT is cleared; a clamped value (nprop code 500)
//          also keeps cfg_fix at 1 after INIT is cleared, with init_ack = 0, until a legal value is written.
//   B4-219 (BUG-219 of batch B2, phase B): N0: a software write-1-to-clear of cfd_txb_done bit 0 whose register write
//          is in the clock of the hardware set of bit 1 (frame of buffer 1 sent) shall clear bit 0 and keep bit 1.
// Not checked: the reactions other than the flags, the timing of the INIT set, o_irq pins.
module tb_sys_b4_cfg;
`include "sys_env.svh"
`include "sys_err_env.svh"
  defparam n2.DMA_EN = 0;
  defparam n2.SAF_LEVEL = 2;

  localparam logic [15:0] R_SAF_CTRL = 16'h300, R_SAF_STS = 16'h30C, R_FEAT0 = 16'h08, R_DMA_CFG = 16'hE0,
                          R_MRAM_WDT = 16'h74, R_SF_CFG = 16'h50, R_EF_CFG = 16'h54, R_IRQ_RAW = 16'h30;
  localparam logic [31:0] CNT_CHK_EN = 32'h8, RAM_CHK_EN = 32'h20;
  localparam int SF2 = 16'h1000, EF2 = 16'h1400;

  frame_t f;
  logic ok, got;
  logic [31:0] v, w0, w1, w2;
  logic [511:0] d;

  task automatic saf_enable(input logic [31:0] bits);
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_SAF_CTRL, bits);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
  endtask
  task automatic clear_all();
    n_apb_write(2, R_SAF_STS, 32'h3FFF);
    n_apb_write(2, R_IRQ_RAW, 32'hFFFF_FFFF);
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

  // ---- monitors
  int dma_req_hi = 0;
  always @(posedge n2.clk_bus) if (n2.o_dma_req_rx0) dma_req_hi++;
  int sf_reads = 0, sf_max = -1, ef_reads = 0, ef_max = -1;
  always @(posedge n2.clk_bus) if (n2.mram_req && !n2.mram_we && n2.mram_ack) begin
    if (n2.mram_addr >= SF2 && n2.mram_addr < SF2 + 256) begin sf_reads++; if (int'(n2.mram_addr) - SF2 > sf_max) sf_max = int'(n2.mram_addr) - SF2; end
    if (n2.mram_addr >= EF2 && n2.mram_addr < EF2 + 256) begin ef_reads++; if (int'(n2.mram_addr) - EF2 > ef_max) ef_max = int'(n2.mram_addr) - EF2; end
  end
  // BUG-401: an APB write of cfd_ctrl (INIT = 0) whose registered write enable is in the clock of the bus-off pulse. The
  // register block captures a write in the setup phase (w_apb_complete = setup) and raises w_we one clock later; the
  // event synchronizer raises its pulse one clock after its second flop toggles. The TB therefore starts the setup phase
  // in the clock where the second flop of the bus-off synchronizer is about to toggle (first flop != second flop).
  bit arm_401 = 0, wr_401_done = 0, coincide_401 = 0;
  // separate process: the writer below is suspended in its own clock waits while the write is in flight
  always @(posedge n2.clk_bus) if (n2.dut.u_csr.w_we_cfd_ctrl && n2.dut.w_init_set_bus) coincide_401 = 1;
  always @(posedge n2.clk_bus) begin
    if (arm_401 && !wr_401_done &&
        (n2.dut.u_cdc.u_vlsit_event_sync_0.gen_event[18].u_vlsit_afifo_cell_sync_1.gen_sim_msync.sim_ch[0] !=
         n2.dut.u_cdc.u_vlsit_event_sync_0.gen_event[18].u_vlsit_afifo_cell_sync_1.gen_sim_msync.sim_ch[1])) begin
      wr_401_done = 1;
      #1 n2.psel = 1; n2.pwrite = 1; n2.paddr = R_CTRL; n2.pwdata = OPTS; n2.penable = 0;
      @(posedge n2.clk_bus);
      #1 n2.penable = 1;
      @(posedge n2.clk_bus);
      #1 n2.psel = 0; n2.penable = 0; n2.pwrite = 0;
    end
  end

  // BUG-219: the TB drives the setup phase of the cfd_txb_done write in the BUS clock where the Tx result of buffer 1 is
  // at the input of m_canfd_txh: the register block captures the write and txh registers the done set at the same edge,
  // so the write enable and the hardware set of the register block are in the same clock.
  localparam logic [15:0] R_TXB_DONE_B4 = 16'hA8;
  bit arm_219 = 0, wr_219_done = 0, coincide_219 = 0;
  always @(posedge n0.clk_bus) if (n0.dut.u_csr.w_we_cfd_txb_done && (|n0.dut.u_txh.o_done_hw_set)) coincide_219 = 1;
  always @(negedge n0.clk_bus) begin
    if (arm_219 && !wr_219_done && n0.dut.u_txh.i_tx_result_valid && n0.dut.u_txh.i_tx_result_success) begin
      wr_219_done = 1;
      n0.psel = 1; n0.pwrite = 1; n0.paddr = R_TXB_DONE_B4; n0.pwdata = 32'h1; n0.penable = 0;
      @(posedge n0.clk_bus);
      #1 n0.penable = 1;
      @(posedge n0.clk_bus);
      #1 n0.psel = 0; n0.penable = 0; n0.pwrite = 0;
    end
  end

  initial begin
    #2000;
    fork
      n_configure(0, OPTS, 2, 8'd0);
      n_configure(1, OPTS, 2, 8'd0);
      n_configure(2, OPTS, 2, 8'd0);
    join
    #40000;
    f = pat(11'h3B0, 4'd4);

    case_begin("B4-405", "DMA_EN = 0: no DMA request after a write of rx0_dma and a received frame");
    n_apb_write(2, R_DMA_CFG, 32'h1);
    dma_req_hi = 0;
    send0(f, 16'hD000);
    chk(dma_req_hi == 0, $sformatf("BUG-405: o_dma_req_rx0 of N2 high for %0d BUS clocks although PARA_CANFD_DMA_EN = 0", dma_req_hi));
    n_apb_write(2, R_DMA_CFG, 32'h0);
    clear_all();
    case_end();

    case_begin("B4-415", "interrupt raw bits saf_cor / saf_unc from real RAM errors");
    saf_enable(RAM_CHK_EN);
    n_apb_write(2, R_IRQ_RAW, 32'hFFFF_FFFF);
    n2.mram_err_cor = 1'b1;
    send0(f, 16'hD001);
    n2.mram_err_cor = 1'b0;
    rd(2, R_SAF_STS, v);
    chk(v[0] === 1'b1, $sformatf("precondition: cfd_saf_sts %h, ram_cor not set by the corrected error", v));
    rd(2, R_IRQ_RAW, v);
    chk(v[27] === 1'b1, $sformatf("BUG-415: cfd_irq_raw %h: saf_cor (bit 27) not set by a corrected RAM error", v));
    clear_all();
    n_apb_write(2, R_IRQ_RAW, 32'hFFFF_FFFF);
    n2.mram_err_unc = 1'b1;
    send0(f, 16'hD002);
    n2.mram_err_unc = 1'b0;
    rd(2, R_SAF_STS, v);
    chk(v[1] === 1'b1, $sformatf("precondition: cfd_saf_sts %h, ram_unc not set by the uncorrectable error", v));
    rd(2, R_IRQ_RAW, v);
    chk(v[28] === 1'b1, $sformatf("BUG-415: cfd_irq_raw %h: saf_unc (bit 28) not set by an uncorrectable RAM error", v));
    clear_all();
    saf_enable(32'd0);
    case_end();

    case_begin("B4-407", "SAF_LEVEL = 2: memory watchdog and counter mirror of the preset detect");
    rd(2, R_FEAT0, v);
    $display("  cfd_feat0 of N2 = %h (saf_wdt bit 27, saf_cnt bit 21)", v);
    chk(v[27] === 1'b1 && v[21] === 1'b1, $sformatf("precondition: cfd_feat0 %h does not report WDT and CNT built", v));
    // watchdog: limit 2 clocks, the RAM model of N2 answers 12 clocks late
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_MRAM_WDT, (32'd1 << 16) | 32'd2);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    n2.ram_extra = 12;
    send0(f, 16'hD003);
    n2.ram_extra = 0;
    rd(2, R_SAF_STS, v);
    chk(v[2] === 1'b1, $sformatf("BUG-407: cfd_saf_sts %h: ram_wdt not set by a RAM access beyond the watchdog limit (SAF_LEVEL = 2)", v));
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_MRAM_WDT, 32'd0);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    clear_all();
    // counter mirror
    saf_enable(CNT_CHK_EN);
    n2.dut.u_eml.reg_tec = 9'd11;
    #6000;
    rd(2, R_SAF_STS, v);
    chk(v[5] === 1'b1, $sformatf("BUG-407: cfd_saf_sts %h: cnt_cmp not set by a TEC differing from its mirror (SAF_LEVEL = 2)", v));
    n2.dut.u_eml.reg_tec = 9'd0;
    saf_enable(32'd0);
    clear_all();
    case_end();

    case_begin("B4-410", "filter list counts above 64 / 128 are clamped");
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_EF_CFG, (32'd100 << 16) | EF2);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    rd(2, R_STS, v);
    chk(v[13] === 1'b1, $sformatf("BUG-410: cfd_sts %h: cfg_fix 0 with ef_num = 100 above the limit 64 (HDS 9: a clamped value sets cfg_fix)", v));
    ef_reads = 0; ef_max = -1;
    send0(mk_ext(29'h0ABC_DEF0, 4'd2, 1'b0), 16'hD005);
    $display("  extended list (ef_num = 100): %0d word reads, highest word offset %0d", ef_reads, ef_max);
    chk(ef_reads > 0, "precondition: no read of the extended filter list seen");
    chk(ef_max < 128, $sformatf("BUG-410: ef_num = 100 walks extended word offset %0d (limit 64 elements = 128 words)", ef_max));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got, "BUG-410: the extended frame was not stored after the walk of ef_num = 100");
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_EF_CFG, 32'd0);
    n_apb_write(2, R_SF_CFG, (32'd200 << 16) | SF2);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    sf_reads = 0; sf_max = -1;
    send0(f, 16'hD004);
    $display("  standard list (sf_num = 200): %0d element reads, highest offset %0d", sf_reads, sf_max);
    chk(sf_reads > 0, "precondition: no read of the standard filter list seen");
    chk(sf_reads <= 128, $sformatf("BUG-410/BUG-205: sf_num = 200: %0d standard element reads for one frame (limit 128, walk must end)", sf_reads));
    n_rx0_pop(2, got, w0, w1, w2, d);
    chk(got, "BUG-410/BUG-205: the standard frame was not stored after the walk of sf_num = 200");
    set_ctrl(2, OPTS | 32'h3);
    n_apb_write(2, R_SF_CFG, 32'd0);
    set_ctrl(2, OPTS | 32'h1);
    set_ctrl(2, OPTS);
    #40000;
    case_end();

    case_begin("B4-117", "cfg_fix stays 1 while the timing tuple is invalid");
    begin
      logic [31:0] dbt0;
      rd(2, 16'h18, dbt0);
      set_ctrl(2, (OPTS | 32'h40) | 32'h3);
      n_apb_write(2, 16'h18, {dbt0[31:5], dbt0[4:0] + 5'd1});
      #20000;
      rd(2, R_STS, v);
      // The CAN domain checks the new value when INIT is cleared (HDS 10.6.1, BUG-625): with INIT = 1 the flag still
      // belongs to the last checked, legal tuple.
      chk(v[13] === 1'b0, $sformatf("BUG-625: cfd_sts %h: cfg_fix 1 before the new tuple was checked", v));
      set_ctrl(2, (OPTS | 32'h40));
      #20000;
      rd(2, R_STS, v);
      chk(v[13] === 1'b1, $sformatf("BUG-117: cfd_sts %h: cfg_fix 0 after the INIT clear with the tuple still invalid", v));
      set_ctrl(2, (OPTS | 32'h40) | 32'h3);
      n_apb_write(2, 16'h18, dbt0);
      set_ctrl(2, (OPTS | 32'h40) | 32'h1);
      set_ctrl(2, (OPTS | 32'h40));
      #40000;
      rd(2, R_STS, v);
      chk(v[13] === 1'b0, $sformatf("BUG-117: cfd_sts %h: cfg_fix still 1 after the valid tuple was restored", v));
      // BUG-625: a clamped value (nprop code 500, limit 383) keeps cfg_fix at 1 after INIT is cleared; the node runs
      // with the clamped value, so init_ack falls
      begin
        logic [31:0] nbt0;
        rd(2, n2.A_NBT, nbt0);
        set_ctrl(2, OPTS | 32'h3);
        n_apb_write(2, n2.A_NBT, {nbt0[31:18], 9'd500, nbt0[8:0]});
        set_ctrl(2, OPTS);
        #400000;
        rd(2, R_STS, v);
        chk(v[13] === 1'b1, $sformatf("BUG-625: cfd_sts %h: cfg_fix 0 after the INIT clear with a clamped nprop", v));
        chk(v[2] === 1'b0, $sformatf("BUG-625: cfd_sts %h: init_ack 1 with a clamped, legal tuple", v));
        set_ctrl(2, OPTS | 32'h3);
        #20000;
        rd(2, R_STS, v);
        chk(v[13] === 1'b1, $sformatf("BUG-625: cfd_sts %h: cfg_fix 0 with INIT set again and the value unchanged", v));
        n_apb_write(2, n2.A_NBT, nbt0);
        set_ctrl(2, OPTS | 32'h1);
        set_ctrl(2, OPTS);
        #40000;
        rd(2, R_STS, v);
        chk(v[13] === 1'b0, $sformatf("BUG-625: cfd_sts %h: cfg_fix still 1 after the legal value was restored", v));
      end
    end
    clear_all();
    case_end();

    case_begin("B4-219", "cfd_txb_done: software clear and hardware set in the same clock");
    n_put_tx(0, 0, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'hD219);
    n_tx_request(0, 32'h1);
    begin
      int t;
      t = 0; v = 0;
      while (!v[0] && t < 1500) begin rd(0, R_TXB_DONE_B4, v); if (!v[0]) begin #1000; t++; end end
      chk(v[0] === 1'b1, "precondition: buffer 0 of N0 not sent");
      #60000;
      n_put_tx(0, 1, f.id29, f.xtd, f.rtr, f.fdf, f.brs, f.dlc, f.data, 16'hD21A);
      arm_219 = 1;
      n_tx_request(0, 32'h2);
      t = 0;
      while (!wr_219_done && t < 1500) begin #1000; t++; end
      #10000;
      arm_219 = 0;
      chk(coincide_219, "stimulus: the cfd_txb_done write did not coincide with the hardware done set");
      rd(0, R_TXB_DONE_B4, v);
      chk(v[1:0] === 2'b10, $sformatf("BUG-219: cfd_txb_done %h after a write 1 to bit 0 in the clock of the bit-1 set, expected bits 1:0 = 10", v));
      n_apb_write(0, R_TXB_DONE_B4, 32'h3);
      #60000;
      do n_rx0_pop(2, got, w0, w1, w2, d); while (got);
      do n_rx0_pop(1, got, w0, w1, w2, d); while (got);
    end
    case_end();

    case_begin("B4-401", "bus-off INIT load against a coincident cfd_ctrl write with INIT = 0");
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b0 && v[19] === 1'b1, $sformatf("precondition: cfd_ctrl %h (INIT 0, init_bo_en 1 expected)", v));
    arm_401 = 1;
    n2.dut.u_eml.reg_tec = 9'd256;                  // TEC above 255: bus-off
    #20000;
    chk(wr_401_done, "stimulus: the cfd_ctrl write was not issued");
    chk(coincide_401, "stimulus: the write enable of cfd_ctrl did not coincide with the hardware INIT load (w_init_set_bus)");
    rd(2, R_CTRL, v);
    chk(v[0] === 1'b1, $sformatf("BUG-401: cfd_ctrl %h: INIT not set after bus-off (the load was lost to the same-clock write)", v));
    case_end();

    $display("%s: %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", checks, errors);
    $finish;
  end
  initial begin #60000000; $display("TB FAIL watchdog at %0t", $time); $finish; end
endmodule

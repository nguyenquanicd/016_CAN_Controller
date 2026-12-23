`timescale 1ns/1ps
// Testcase  : tb_b2_rxh (implementation review 2026-12-21, batch B2, bug-fix reproduction)
// Purpose   : directed checks of m_canfd_rxh (with the generated CSR block for the new-data fields) against HDS 10.10 and
//             10.11; one case per build (parameter CASE). The Message RAM is a word array with W wait states and a
//             registered acknowledge; the CDC frame FIFO head is driven by the testbench (valid until the pop pulse).
//   CASE 202  BUG-202 (PB-24)  soft-reset pulse in the clock in which a frame becomes valid: indexes and fill are 0 after
//   CASE 203  BUG-203 (PB-33)  soft-reset pulse while the handler stores a frame: indexes and fill are 0 after the store
//   CASE 204  BUG-204 (PB-25)  overwrite mode: the generation of word 1 of the overwritten element changes before the
//                              first data word is rewritten (HDS 10.11.5 overwrite hazard, REQ-MSG-012)
//   CASE 205  BUG-205 (PB-26)  sf_num = 200 (above the limit 128) with a list that never matches: the frame is released
//   CASE 209  BUG-209 (PB-30)  a software write-1-to-clear of a new-data bit is not undone by a hardware set of another
//                              bit in the same clock (HDS 10.11.5 dedicated Rx buffers)
//   CASE 214  BUG-214 (F-36)   the soft reset clears the new-data flags (HDS 10.10, 10.11.7)
// Pass      : "TB PASS" and no "FAIL" line. Replay: python verification/env/run_regression.py b2_rxh_<case>
module tb_b2_rxh;
  parameter integer CASE = 202;
  parameter integer W = 0;                     // Message RAM wait states
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  int errors = 0, checks = 0, cycles = 0;

  logic        srst;
  logic        fvalid;
  logic [31:0] fword0, fts;
  logic [5:0]  fflags;
  logic [511:0] fpay;
  logic        pop, idle;
  logic [7:0]  sf_num;
  logic [15:0] sf_start;
  logic [6:0]  rxf0_num;
  logic        rxf0_ovw;
  logic [5:0]  gidx0, pidx0;
  logic [6:0]  fill0;
  logic        ram_req, ram_we, ram_ack;
  logic [31:0] ram_addr, ram_wdata, ram_rdata;
  logic        nd_clr;
  logic [31:0] nd0_set, nd1_set, nd0, nd1;
  logic [31:0] mem [0:16383];
  int          wcnt = 0;
  // APB
  logic        psel = 0, penable = 0, pwrite = 0;
  logic [15:0] paddr = 0;
  logic [31:0] pwdata = 0;
  logic        pready;

  // Message RAM: acknowledge W clocks after the request is seen, registered, with one idle clock after it.
  always @(posedge clk) begin
    ram_ack <= 1'b0;
    if (ram_req && !ram_ack) begin
      if (wcnt >= W) begin
        ram_ack <= 1'b1; wcnt <= 0;
        if (ram_we) mem[ram_addr[13:0]] <= ram_wdata; else ram_rdata <= mem[ram_addr[13:0]];
      end else wcnt <= wcnt + 1;
    end
    if (pop) fvalid <= 1'b0;                   // the CDC FIFO head drops one clock after the pop
  end

  m_canfd_rxh dut (
    .i_clk_bus(clk), .i_rst_n_bus(rst_n), .i_cdc_ready_bus(1'b1), .i_srst_req_bus(srst),
    .i_rx_frame_valid_bus(fvalid), .i_rx_frame_word0(fword0), .i_rx_frame_flags_dlc(fflags),
    .i_rx_frame_timestamp(fts), .i_rx_frame_payload(fpay), .i_rx_frame_sig(16'd0), .o_rx_frame_pop(pop),
    .o_idle_bus(idle),
    .i_cfd_gfc_anfs(2'd0), .i_cfd_gfc_anfe(2'd0), .i_cfd_gfc_rrfs(1'b0), .i_cfd_gfc_rrfe(1'b0),
    .i_cfd_xidam_xidam(29'h1FFF_FFFF), .i_cfd_sf_cfg_sf_start(sf_start), .i_cfd_sf_cfg_sf_num(sf_num),
    .i_cfd_ef_cfg_ef_start(16'd0), .i_cfd_ef_cfg_ef_num(7'd0),
    .i_cfd_rxf0_cfg_start(16'd100), .i_cfd_rxf0_cfg_num(rxf0_num), .i_cfd_rxf0_cfg_wm(7'd0),
    .i_cfd_rxf0_cfg_ovw(rxf0_ovw), .i_cfd_rxf1_cfg_start(16'd200), .i_cfd_rxf1_cfg_num(7'd0),
    .i_cfd_rxf1_cfg_wm(7'd0), .i_cfd_rxf1_cfg_ovw(1'b0), .i_cfd_rxb_cfg_start(16'd300), .i_cfd_rxb_cfg_num(7'd4),
    .i_cfd_esz_rxf0_dsz(3'd0), .i_cfd_esz_rxf1_dsz(3'd0), .i_cfd_esz_rxb_dsz(3'd0),
    .i_cfd_rxb_nd0_newd(nd0), .i_cfd_rxb_nd1_newd(nd1),
    .i_cfd_rxf0_ack_ack_idx(6'd0), .i_cfd_rxf0_ack_ack_go(1'b0), .i_cfd_rxf1_ack_ack_idx(6'd0),
    .i_cfd_rxf1_ack_ack_go(1'b0),
    .o_cfd_rxf0_sts_gidx(gidx0), .o_cfd_rxf0_sts_pidx(pidx0), .o_cfd_rxf0_sts_fill(fill0),
    .i_cfd_irq_raw_rx0_lst(1'b0), .i_cfd_irq_raw_rx1_lst(1'b0),
    // B4 (BUG-209): the per-bit sets and the soft-reset clear drive the w1cs CSR fields; the full-word loads are unused
    .o_rxb_nd0_hw_we(), .o_rxb_nd0_hw_wdata(), .o_rxb_nd1_hw_we(), .o_rxb_nd1_hw_wdata(),
    .o_cfd_rxb_nd0_set(nd0_set), .o_cfd_rxb_nd1_set(nd1_set), .o_rxb_nd_srst_clr_bus(nd_clr),
    .o_rx_ram_req(ram_req), .o_rx_ram_we(ram_we), .o_rx_ram_addr(ram_addr), .o_rx_ram_wdata(ram_wdata),
    .i_rx_ram_ack(ram_ack), .i_rx_ram_rdata(ram_rdata), .i_rx_ram_err(1'b0));

  // The generated register block holds cfd_rxb_nd0/nd1 (w1c, hardware load); only those ports and the APB are used.
  m_vlsit_csr_canfd u_csr (
    .i_clk_apb(clk), .i_rst_n_apb(rst_n), .i_clk_reg(clk), .i_rst_n_reg(rst_n),
    .i_apb_psel(psel), .i_apb_penable(penable), .i_apb_pwrite(pwrite), .i_apb_paddr(paddr),
    .i_apb_pwdata(pwdata), .i_apb_pstrb(4'hF), .i_apb_pprot(3'd0), .o_apb_pready(pready), .o_apb_pslverr(),
    .o_apb_prdata(), .i_protect_en(1'b0), .i_slverr_en(1'b0),
    .o_cfd_rxb_nd0_newd(nd0), .i_hw_set_cfd_rxb_nd0_newd(nd0_set), .i_hw_clr_cfd_rxb_nd0_newd(nd_clr),
    .o_cfd_rxb_nd1_newd(nd1), .i_hw_set_cfd_rxb_nd1_newd(nd1_set), .i_hw_clr_cfd_rxb_nd1_newd(nd_clr));

  task automatic chk(input bit ok, input string label);
    checks++;
    if (!ok) begin errors++; $display("CHECK FAIL CASE%0d %s t=%0t", CASE, label, $time); end
    else $display("CHECK ok   CASE%0d %s", CASE, label);
  endtask
  task automatic tick; @(posedge clk); #1; endtask
  task automatic apb_write(input logic [15:0] a, input logic [31:0] d);
    @(negedge clk); psel = 1; penable = 0; pwrite = 1; paddr = a; pwdata = d;
    @(negedge clk); penable = 1;
    cycles = 0;
    while (cycles < 20) begin @(posedge clk); cycles++; if (pready) break; end
    @(negedge clk); psel = 0; penable = 0; pwrite = 0;
  endtask
  // Present one base frame (classic, DLC 8) at the head of the frame FIFO.
  task automatic present(input logic [10:0] id, input logic [31:0] d0);
    @(negedge clk); fword0 = {3'b000, id, 18'd0}; fflags = 6'h08; fts = 32'h0000_1000; fpay = '0;
    fpay[31:0] = d0; fpay[63:32] = ~d0; fvalid = 1;
  endtask
  task automatic wait_released;
    cycles = 0;
    while ((fvalid || !idle) && cycles < 5000) begin tick(); cycles++; end
    chk(cycles < 5000, "frame released by the handler");
  endtask
  task automatic setup;
    srst = 0; fvalid = 0; fword0 = 0; fflags = 0; fts = 0; fpay = '0;
    sf_num = 0; sf_start = 16'd10; rxf0_num = 7'd4; rxf0_ovw = 0;
    for (int j = 0; j < 16384; j++) mem[j] = 0;
    repeat (3) tick(); rst_n = 1; repeat (3) tick();
  endtask

  logic [1:0] gen_old;
  logic       gen_changed_before_data;
  bit         first_data_seen;
  int         bad_trials;

  initial begin
    setup();
    case (CASE)
      202: begin
        present(11'h0A0, 32'h11); wait_released();
        present(11'h0A1, 32'h22); wait_released();
        chk(fill0 == 7'd2 && pidx0 == 6'd2, "two frames stored");
        // pulse and a new frame head in the same clock
        @(negedge clk); srst = 1; fword0 = {3'b000, 11'h0A2, 18'd0}; fflags = 6'h08; fvalid = 1;
        @(negedge clk); srst = 0;
        repeat (20) tick();
        $display("INFO after reset: gidx %0d pidx %0d fill %0d", gidx0, pidx0, fill0);
        chk(gidx0 == 0 && pidx0 == 0 && fill0 == 0, "soft reset clears get/put index and fill");
      end
      203: begin
        present(11'h0A0, 32'h11); wait_released();
        present(11'h0A1, 32'h22);
        cycles = 0;
        while (dut.reg_state != 5'd9 && cycles < 200) begin tick(); cycles++; end
        chk(dut.reg_state == 5'd9, "handler is writing the Rx element (STORE_DATA_WAIT)");
        @(negedge clk); srst = 1; @(negedge clk); srst = 0;
        wait_released(); repeat (5) tick();
        $display("INFO after reset: gidx %0d pidx %0d fill %0d", gidx0, pidx0, fill0);
        chk(gidx0 == 0 && pidx0 == 0 && fill0 == 0, "soft reset during a store leaves indexes and fill at 0");
      end
      204: begin
        rxf0_num = 7'd2; rxf0_ovw = 1;
        present(11'h0A0, 32'h11); wait_released();
        present(11'h0A1, 32'h22); wait_released();
        chk(fill0 == 7'd2 && gidx0 == 0 && pidx0 == 0, "FIFO 0 full, oldest element 0");
        gen_old = mem[101][23:22];
        first_data_seen = 0; gen_changed_before_data = 0;
        present(11'h0A2, 32'h33);
        cycles = 0;
        while ((fvalid || !idle) && cycles < 400) begin
          @(posedge clk);
          if (!first_data_seen && ram_ack && ram_we && (ram_addr == 103 || ram_addr == 104)) begin
            first_data_seen = 1;
            gen_changed_before_data = (mem[101][23:22] != gen_old);
          end
          #1; cycles++;
        end
        $display("INFO generation before %0d, at the first data write %0d, after %0d", gen_old,
                 gen_changed_before_data ? 1 : 0, mem[101][23:22]);
        chk(first_data_seen, "element 0 data rewritten");
        chk(gen_changed_before_data, "word 1 generation changes before the first data word of the element is rewritten");
        chk(mem[101][23:22] != gen_old, "word 1 generation differs after the store");
      end
      205: begin
        sf_num = 8'd200;                               // list of disabled elements (all zero)
        present(11'h0A0, 32'h11);
        cycles = 0;
        while (!pop && cycles < 3000) begin tick(); cycles++; end
        $display("INFO pop after %0d clocks, filter index %0d", cycles, dut.reg_filter_idx);
        chk(pop, "frame released within 3000 clocks with sf_num = 200");
      end
      209: begin
        sf_num = 8'd2;
        // standard element: [31:29] action 6 (Rx buffer), [28:27] type 1 (dual id), [26:16] id2 with the
        // buffer index in [21:16], [10:0] id1
        mem[10] = {3'd6, 2'd1, 5'd0, 6'd1, 5'd0, 11'h0A1};    // id 0x0A1 -> Rx buffer 1
        mem[11] = {3'd6, 2'd1, 5'd0, 6'd0, 5'd0, 11'h0A0};    // id 0x0A0 -> Rx buffer 0
        bad_trials = 0;
        for (int k = 0; k < 40; k++) begin
          present(11'h0A1, 32'h11); wait_released(); repeat (3) tick();
          if (nd0[1] !== 1'b1) begin chk(0, "buffer 1 new-data set"); break; end
          present(11'h0A0, 32'h22);
          repeat (k) tick();
          apb_write(16'h0090, 32'h0000_0002);              // software clears bit 1 (buffer 1 was read)
          wait_released(); repeat (3) tick();
          if (nd0[1] !== 1'b0 || nd0[0] !== 1'b1) begin
            bad_trials++;
            $display("INFO trial %0d: nd0 = %h (expected bit1 = 0, bit0 = 1)", k, nd0);
          end
          apb_write(16'h0090, 32'h0000_0003); repeat (2) tick();
        end
        chk(bad_trials == 0, "software clear of bit 1 is never undone by the hardware set of bit 0");
      end
      214: begin
        sf_num = 8'd1;
        mem[10] = {3'd6, 2'd1, 5'd0, 6'd0, 5'd0, 11'h0A0};    // id 0x0A0 -> Rx buffer 0
        present(11'h0A0, 32'h11); wait_released(); repeat (3) tick();
        chk(nd0[0] == 1'b1, "buffer 0 new-data set by the store");
        @(negedge clk); srst = 1; @(negedge clk); srst = 0;
        repeat (10) tick();
        $display("INFO nd0 after soft reset = %h", nd0);
        chk(nd0 == 32'h0 && nd1 == 32'h0, "soft reset clears the new-data flags");
      end
      default: chk(0, "unknown CASE");
    endcase
    $display("%s: CASE %0d, %0d checks, %0d errors", errors == 0 ? "TB PASS" : "TB FAIL", CASE, checks, errors);
    $finish;
  end
  initial begin #5000000; $display("TB FAIL: global timeout CASE %0d", CASE); $finish; end
endmodule

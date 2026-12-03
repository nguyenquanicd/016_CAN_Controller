// Small VCD writer of the SM-08 test (tb_sys_e2e): only the probes below are written, and only while a window is open.
// The dump tasks $dumpon and $dumpoff do not limit the file in this simulator (a full dump is several GB), so the file is written here.
// Included inside the module tb_sys_e2e when -DVCD_N=1. Output: e2e.vcd in the working folder, time unit 1 ps.
`define E2E_PROBES \
  `P("a0", "n0_clk_bus", 1, n0.dut.i_clk_bus) \
  `P("a1", "n0_clk_can", 1, n0.dut.i_clk_can) \
  `P("a2", "n1_clk_bus", 1, n1.dut.i_clk_bus) \
  `P("a3", "n1_clk_can", 1, n1.dut.i_clk_can) \
  `P("b0", "n0_tx_req_tgl", 1, n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_req_tgl) \
  `P("b1", "n0_tx_valid_dst", 1, n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_valid_dst) \
  `P("b2", "n0_tx_ready_can", 1, n0.dut.u_cdc.i_tx_frame_ready_can) \
  `P("b3", "n0_tx_payload_bit5", 1, n0.dut.u_cdc.u_canfd_sync_hsk_0.reg_data_dst[133]) \
  `P("b4", "n0_tx_sig_src_bus", 16, n0.dut.u_cdc.w_tx_sig_src_bus) \
  `P("b5", "n0_tx_sig_carried", 16, n0.dut.u_cdc.w_tx_sig_carried_can) \
  `P("b6", "n0_tx_sig_dst", 16, n0.dut.u_cdc.w_tx_sig_dst_can) \
  `P("b7", "n0_tx_cdc_event", 1, n0.dut.u_cdc.o_tx_e2e_event_can) \
  `P("c0", "n0_bsp_accept", 1, n0.dut.u_bsp.w_tx_accept) \
  `P("c1", "n0_bsp_buf_valid", 1, n0.dut.u_bsp.reg_tx_buf_valid) \
  `P("c2", "n0_bsp_payload_bit9", 1, n0.dut.u_bsp.reg_tx_payload[9]) \
  `P("c3", "n0_bsp_sig_now", 16, n0.dut.u_bsp.gen_e2e_hold.w_e2e_sig) \
  `P("c4", "n0_bsp_sig_ref", 16, n0.dut.u_bsp.gen_e2e_hold.reg_e2e_ref) \
  `P("c5", "n0_bsp_event", 1, n0.dut.u_bsp.o_e2e_event_can) \
  `P("c6", "n0_flag_e2e_err", 1, n0.dut.w_cfd_saf_sts_e2e_err) \
  `P("d0", "n1_fifo_wr_en", 1, n1.dut.u_cdc.w_rx_frame_wr_en) \
  `P("d1", "n1_fifo_mem0_bit200", 1, n1.dut.u_cdc.u_vlsit_afifo_top.u_vlsit_afifo_mem.gen_array.reg_mem[0][200]) \
  `P("d2", "n1_fifo_mem1_bit200", 1, n1.dut.u_cdc.u_vlsit_afifo_top.u_vlsit_afifo_mem.gen_array.reg_mem[1][200]) \
  `P("d3", "n1_rx_valid_bus", 1, n1.dut.u_cdc.o_rx_frame_valid_bus) \
  `P("d4", "n1_rx_sig_from_fifo", 16, n1.dut.w_rx_sig_bus) \
  `P("e0", "n1_rxh_latch", 1, n1.dut.u_rxh.gen_e2e_rx.w_e2e_latch) \
  `P("e1", "n1_rxh_state", 5, n1.dut.u_rxh.reg_state) \
  `P("e2", "n1_rxh_payload_bit9", 1, n1.dut.u_rxh.reg_frame_payload[9]) \
  `P("e3", "n1_rxh_sig_now", 16, n1.dut.u_rxh.gen_e2e_rx.w_e2e_sig) \
  `P("e4", "n1_rxh_sig_ref", 16, n1.dut.u_rxh.gen_e2e_rx.reg_e2e_ref) \
  `P("e5", "n1_rxh_event", 1, n1.dut.u_rxh.o_e2e_event_bus) \
  `P("f0", "n1_mram_req", 1, n1.dut.u_mram.o_mram_req) \
  `P("f1", "n1_mram_we", 1, n1.dut.u_mram.o_mram_we) \
  `P("f2", "n1_mram_state", 2, n1.dut.u_mram.reg_mram_state) \
  `P("f3", "n1_mram_wdata_bit3", 1, n1.dut.u_mram.reg_active_wdata[3]) \
  `P("f4", "n1_mram_addr_bit2", 1, n1.dut.u_mram.reg_active_addr[2]) \
  `P("f5", "n1_mram_sig_now", 16, n1.dut.u_mram.gen_e2e_req.w_e2e_sig) \
  `P("f6", "n1_mram_sig_ref", 16, n1.dut.u_mram.gen_e2e_req.reg_e2e_ref) \
  `P("f7", "n1_mram_event", 1, n1.dut.u_mram.o_e2e_event_bus) \
  `P("f8", "n1_flag_e2e_err", 1, n1.dut.w_cfd_saf_sts_e2e_err)

  integer wv_f;
  logic wv_win = 1'b0;
  longint wv_last = -1;
  string wv_case = "";

  task automatic wv_stamp();
    longint t;
    t = longint'($realtime * 1000.0);
    if (t != wv_last) begin
      $fwrite(wv_f, "#%0d\n", t);
      wv_last = t;
    end
  endtask
  task automatic wv_all();
`define P(id, nm, w, e) \
    if (w == 1) $fwrite(wv_f, "%b%s\n", e, id); else $fwrite(wv_f, "b%b %s\n", e, id);
    `E2E_PROBES
`undef P
  endtask
  initial begin
    wv_f = $fopen("e2e.vcd", "w");
    $fwrite(wv_f, "$timescale 1ps $end\n$scope module e2e $end\n");
`define P(id, nm, w, e) \
    $fwrite(wv_f, "$var wire %0d %s %s $end\n", w, id, nm);
    `E2E_PROBES
`undef P
    $fwrite(wv_f, "$upscope $end\n$enddefinitions $end\n");
  end
`define P(id, nm, w, e) \
  always @(e) if (wv_win) begin wv_stamp(); \
    if (w == 1) $fwrite(wv_f, "%b%s\n", e, id); else $fwrite(wv_f, "b%b %s\n", e, id); end
  `E2E_PROBES
`undef P
  task automatic vcd_on(input string name);
    wv_case = name;
    wv_stamp();
    $fwrite(wv_f, "$comment window %s starts $end\n", name);
    wv_all();
    wv_win = 1'b1;
  endtask
  task automatic vcd_off();
    wv_win = 1'b0;
    wv_stamp();
    $fwrite(wv_f, "$comment window %s ends $end\n", wv_case);
  endtask

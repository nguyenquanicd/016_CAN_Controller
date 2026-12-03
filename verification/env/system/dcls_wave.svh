// Small VCD writer of the SM-15 test (tb_sys_dcls): only the probes below are written, and only while a window is open.
// The dump tasks $dumpon and $dumpoff do not limit the file in this simulator (a full dump is several GB), so the file is written here.
// Included inside the module tb_sys_dcls when -DVCD_N=1. Output: dcls.vcd in the working folder, time unit 1 ps.
`define E2E_PROBES   `P("a0", "n0_clk_can", 1, n0.dut.i_clk_can)   `P("a1", "dcls_rst_n_shadow", 1, n0.dut.gen_dcls.u_dcls.w_rst_n_shadow)   `P("a2", "dcls_cmp_en", 1, n0.dut.gen_dcls.u_dcls.reg_cmp_en)   `P("b0", "main_eml_tec", 9, n0.dut.u_eml.reg_tec)   `P("b1", "shadow_eml_tec", 9, n0.dut.gen_dcls.u_dcls.u_shadow_eml.reg_tec)   `P("b2", "main_btl_tx_point", 1, n0.dut.u_btl.reg_tx_point)   `P("b3", "shadow_btl_tx_point", 1, n0.dut.gen_dcls.u_dcls.u_shadow_btl.reg_tx_point)   `P("b4", "main_bsp_payload_bit2", 1, n0.dut.u_bsp.reg_tx_payload[2])   `P("b5", "shadow_bsp_payload_bit2", 1, n0.dut.gen_dcls.u_dcls.u_shadow_bsp.reg_tx_payload[2])   `P("b6", "main_can_tx", 1, n0.dut.w_can_tx)   `P("b7", "shadow_can_tx", 1, n0.dut.gen_dcls.u_dcls.s_w_can_tx)   `P("b9", "main_can_tx_nxt", 1, n0.dut.w_can_tx_nxt)   `P("ba", "shadow_can_tx_nxt", 1, n0.dut.gen_dcls.u_dcls.s_w_can_tx_nxt)   `P("b8", "dly_out_pipe1_bit5", 1, n0.dut.gen_dcls.u_dcls.u_dly_out.reg_pipe[1][5])   `P("c0", "outputs_differ", 1, (n0.dut.gen_dcls.u_dcls.w_out_dly != n0.dut.gen_dcls.u_dcls.w_sh_vec))   `P("c1", "dcls_event_can", 1, n0.dut.gen_dcls.u_dcls.o_dcls_event_can)   `P("c2", "n0_flag_dup_cmp", 1, n0.dut.w_cfd_saf_sts_dup_cmp)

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
    wv_f = $fopen("dcls.vcd", "w");
    $fwrite(wv_f, "$timescale 1ps $end\n$scope module dcls $end\n");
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

`timescale 1ns/1ps
// Approved HDS 10.12.12: port-driven TXH arbitration, flush and RAM/CDC integration.
// Each case resets state; expected headers/latency come from software configuration.
// Internal cache-valid is observed only to establish preconditions, never an expected winner.
module tb_txh_pipeline;
  parameter integer PIPE=0;
  localparam integer LPARA_FRAME_W=640;
  logic  i_clk_bus;
  logic  i_rst_n_bus;
  logic  i_cdc_ready_bus;
  logic  i_srst_req_bus;
  logic  i_srst_busy_bus;
  logic [2:0] i_cfd_esz_txb_dsz;
  logic  i_cfd_txb_cfg_qmode;
  logic [5:0] i_cfd_txb_cfg_fifo_num;
  logic [5:0] i_cfd_txb_cfg_ded_num;
  logic [15:0] i_cfd_txb_cfg_start;
  logic  i_cfd_txe_cfg_mm16;
  logic [5:0] i_cfd_txe_cfg_wm;
  logic [5:0] i_cfd_txe_cfg_num;
  logic [15:0] i_cfd_txe_cfg_start;
  logic [31:0] i_cfd_txb_req_req;
  logic [31:0] i_cfd_ttb_per_per;
  logic [31:0] i_cfd_txb_cancel_creq;
  logic [31:0] i_cfd_txb_trtx_conf;
  logic [31:0] i_cfd_txb_done_done;
  logic [31:0] i_cfd_txb_cdone_cdn;
  logic [31:0] i_cfd_txb_fail_fail;
  logic [31:0] i_cfd_txb_ie_done_ie;
  logic [31:0] i_cfd_txb_cie_canc_ie;
  logic [7:0] i_cfd_txr_cfg_retry_max;
  logic  i_cfd_txp_cfg_exp_en;
  logic  i_cfd_txp_cfg_prio_mode;
  logic  i_cfd_ctrl_dar;
  logic  i_cfd_ctrl_init;
  logic  i_cfd_ctrl_mon;
  logic  i_cfd_ctrl_rest;
  logic  i_cfd_sts_bus_off;
  logic  i_tx_permit;
  logic  i_tx_frame_ready_bus;
  logic  i_tx_result_valid;
  logic  i_tx_result_success;
  logic  i_tx_result_cancel;
  logic  i_tx_result_err;
  logic  i_tx_result_arb_lost;
  logic [31:0] i_tx_result_timestamp;
  logic  i_tx_result_trigger_valid;
  logic [5:0] i_tx_result_trigger_buf;
  logic  i_tx_result_trigger_started;
  logic  i_tx_result_trigger_expired;
  logic  i_tt_trigger_valid_bus;
  logic  o_tt_trigger_ready_bus;
  logic [5:0] i_tt_trigger_buf_bus;
  logic  i_tt_trigger_merged_bus;
  logic [31:0] i_tt_trigger_window_seq_bus;
  logic [31:0] i_tt_window_seq_bus;
  logic  i_tt_window_seq_valid_bus;
  logic  i_tt_mode_act_bus;
  logic  i_cfd_txe_ack_ack_go;
  logic [5:0] i_cfd_txe_ack_ack_idx;
  logic  i_tx_ram_ack;
  logic [31:0] i_tx_ram_rdata;
  logic  i_tx_ram_err;
  logic  o_tx_frame_valid_bus;
  logic [LPARA_FRAME_W-1:0] o_tx_frame_bus;
  logic  o_tx_result_ready_bus;
  logic  o_idle_bus;
  logic  o_tx_trigger_tag_valid_bus;
  logic [5:0] o_tx_trigger_buf_bus;
  logic [31:0] o_tx_trigger_window_seq_bus;
  logic  o_tx_ram_req;
  logic  o_tx_ram_we;
  logic [31:0] o_tx_ram_addr;
  logic [31:0] o_tx_ram_wdata;
  logic  o_req_hw_we;
  logic [31:0] o_req_hw_wdata;
  logic  o_cancel_hw_we;
  logic [31:0] o_cancel_hw_wdata;
  logic  o_confirm_hw_we;
  logic [31:0] o_confirm_hw_wdata;
  logic  o_done_hw_we;
  logic [31:0] o_done_hw_wdata;
  logic  o_cdone_hw_we;
  logic [31:0] o_cdone_hw_wdata;
  logic  o_fail_hw_we;
  logic [31:0] o_fail_hw_wdata;
  logic [31:0] o_cfd_txb_dreq_data_req;
  logic  o_cfd_txf_sts_full;
  logic [4:0] o_cfd_txf_sts_pidx;
  logic [4:0] o_cfd_txf_sts_gidx;
  logic [5:0] o_cfd_txf_sts_free;
  logic  o_cfd_txe_sts_full;
  logic [5:0] o_cfd_txe_sts_pidx;
  logic [5:0] o_cfd_txe_sts_gidx;
  logic [5:0] o_cfd_txe_sts_fill;
  logic  o_txe_ack_hw_we;
  logic  o_txe_ack_hw_wdata;
  logic  o_evt_tx_done;
  logic  o_evt_tx_can;
  logic  o_evt_txe_new;
  logic  o_evt_txe_watermark;
  logic  o_evt_txe_full;
  logic  o_evt_txe_lost;
  logic  o_evt_ram_flt;
  logic [31:0] o_tx_fault_addr;
  logic [31:0] o_ttb_miss_set_bus;
  logic ram_enable=1, ram_error=0;
  logic [31:0] mem[0:16383];
  integer checks=0, errors=0, case_id=0, cycles=0;
  bit [31:0] fault_seen=0;
  logic auto_csr=1;
  always #5 i_clk_bus=~i_clk_bus;
  assign i_tx_ram_ack=o_tx_ram_req & ram_enable;
  assign i_tx_ram_err=ram_error;
  assign i_tx_ram_rdata=mem[o_tx_ram_addr[13:0]];
  always @(posedge i_clk_bus) if(i_rst_n_bus && auto_csr) begin
    if(o_req_hw_we) i_cfd_txb_req_req <= o_req_hw_wdata;
    if(o_cancel_hw_we) i_cfd_txb_cancel_creq <= o_cancel_hw_wdata;
    if(o_confirm_hw_we) i_cfd_txb_trtx_conf <= o_confirm_hw_wdata;
  end
`ifdef BASELINE
  m_canfd_txh dut (
`else
  m_canfd_txh #(.PARA_CANFD_TXH_PIPE_STAGES(PIPE)) dut (
`endif
    .i_clk_bus(i_clk_bus),
    .i_rst_n_bus(i_rst_n_bus),
    .i_cdc_ready_bus(i_cdc_ready_bus),
    .i_srst_req_bus(i_srst_req_bus),
    .i_srst_busy_bus(i_srst_busy_bus),
    .i_cfd_esz_txb_dsz(i_cfd_esz_txb_dsz),
    .i_cfd_txb_cfg_qmode(i_cfd_txb_cfg_qmode),
    .i_cfd_txb_cfg_fifo_num(i_cfd_txb_cfg_fifo_num),
    .i_cfd_txb_cfg_ded_num(i_cfd_txb_cfg_ded_num),
    .i_cfd_txb_cfg_start(i_cfd_txb_cfg_start),
    .i_cfd_txe_cfg_mm16(i_cfd_txe_cfg_mm16),
    .i_cfd_txe_cfg_wm(i_cfd_txe_cfg_wm),
    .i_cfd_txe_cfg_num(i_cfd_txe_cfg_num),
    .i_cfd_txe_cfg_start(i_cfd_txe_cfg_start),
    .i_cfd_txb_req_req(i_cfd_txb_req_req),
    .i_cfd_ttb_per_per(i_cfd_ttb_per_per),
    .i_cfd_txb_cancel_creq(i_cfd_txb_cancel_creq),
    .i_cfd_txb_trtx_conf(i_cfd_txb_trtx_conf),
    .i_cfd_txb_done_done(i_cfd_txb_done_done),
    .i_cfd_txb_cdone_cdn(i_cfd_txb_cdone_cdn),
    .i_cfd_txb_fail_fail(i_cfd_txb_fail_fail),
    .i_cfd_txb_ie_done_ie(i_cfd_txb_ie_done_ie),
    .i_cfd_txb_cie_canc_ie(i_cfd_txb_cie_canc_ie),
    .i_cfd_txr_cfg_retry_max(i_cfd_txr_cfg_retry_max),
    .i_cfd_txp_cfg_exp_en(i_cfd_txp_cfg_exp_en),
    .i_cfd_txp_cfg_prio_mode(i_cfd_txp_cfg_prio_mode),
    .i_cfd_ctrl_dar(i_cfd_ctrl_dar),
    .i_cfd_ctrl_init(i_cfd_ctrl_init),
    .i_cfd_ctrl_mon(i_cfd_ctrl_mon),
    .i_cfd_ctrl_rest(i_cfd_ctrl_rest),
    .i_cfd_sts_bus_off(i_cfd_sts_bus_off),
    .i_tx_permit(i_tx_permit),
    .i_tx_frame_ready_bus(i_tx_frame_ready_bus),
    .i_tx_result_valid(i_tx_result_valid),
    .i_tx_result_success(i_tx_result_success),
    .i_tx_result_cancel(i_tx_result_cancel),
    .i_tx_result_err(i_tx_result_err),
    .i_tx_result_arb_lost(i_tx_result_arb_lost),
    .i_tx_result_timestamp(i_tx_result_timestamp),
    .i_tx_result_trigger_valid(i_tx_result_trigger_valid),
    .i_tx_result_trigger_buf(i_tx_result_trigger_buf),
    .i_tx_result_trigger_started(i_tx_result_trigger_started),
    .i_tx_result_trigger_expired(i_tx_result_trigger_expired),
    .i_tt_trigger_valid_bus(i_tt_trigger_valid_bus),
    .o_tt_trigger_ready_bus(o_tt_trigger_ready_bus),
    .i_tt_trigger_buf_bus(i_tt_trigger_buf_bus),
    .i_tt_trigger_merged_bus(i_tt_trigger_merged_bus),
    .i_tt_trigger_window_seq_bus(i_tt_trigger_window_seq_bus),
    .i_tt_window_seq_bus(i_tt_window_seq_bus),
    .i_tt_window_seq_valid_bus(i_tt_window_seq_valid_bus),
    .i_tt_mode_act_bus(i_tt_mode_act_bus),
    .i_cfd_txe_ack_ack_go(i_cfd_txe_ack_ack_go),
    .i_cfd_txe_ack_ack_idx(i_cfd_txe_ack_ack_idx),
    .i_tx_ram_ack(i_tx_ram_ack),
    .i_tx_ram_rdata(i_tx_ram_rdata),
    .i_tx_ram_err(i_tx_ram_err),
    .o_tx_frame_valid_bus(o_tx_frame_valid_bus),
    .o_tx_frame_bus(o_tx_frame_bus),
    .o_tx_result_ready_bus(o_tx_result_ready_bus),
    .o_idle_bus(o_idle_bus),
    .o_tx_trigger_tag_valid_bus(o_tx_trigger_tag_valid_bus),
    .o_tx_trigger_buf_bus(o_tx_trigger_buf_bus),
    .o_tx_trigger_window_seq_bus(o_tx_trigger_window_seq_bus),
    .o_tx_ram_req(o_tx_ram_req),
    .o_tx_ram_we(o_tx_ram_we),
    .o_tx_ram_addr(o_tx_ram_addr),
    .o_tx_ram_wdata(o_tx_ram_wdata),
    .o_req_hw_we(o_req_hw_we),
    .o_req_hw_wdata(o_req_hw_wdata),
    .o_cancel_hw_we(o_cancel_hw_we),
    .o_cancel_hw_wdata(o_cancel_hw_wdata),
    .o_confirm_hw_we(o_confirm_hw_we),
    .o_confirm_hw_wdata(o_confirm_hw_wdata),
    .o_done_hw_we(o_done_hw_we),
    .o_done_hw_wdata(o_done_hw_wdata),
    .o_cdone_hw_we(o_cdone_hw_we),
    .o_cdone_hw_wdata(o_cdone_hw_wdata),
    .o_fail_hw_we(o_fail_hw_we),
    .o_fail_hw_wdata(o_fail_hw_wdata),
    .o_cfd_txb_dreq_data_req(o_cfd_txb_dreq_data_req),
    .o_cfd_txf_sts_full(o_cfd_txf_sts_full),
    .o_cfd_txf_sts_pidx(o_cfd_txf_sts_pidx),
    .o_cfd_txf_sts_gidx(o_cfd_txf_sts_gidx),
    .o_cfd_txf_sts_free(o_cfd_txf_sts_free),
    .o_cfd_txe_sts_full(o_cfd_txe_sts_full),
    .o_cfd_txe_sts_pidx(o_cfd_txe_sts_pidx),
    .o_cfd_txe_sts_gidx(o_cfd_txe_sts_gidx),
    .o_cfd_txe_sts_fill(o_cfd_txe_sts_fill),
    .o_txe_ack_hw_we(o_txe_ack_hw_we),
    .o_txe_ack_hw_wdata(o_txe_ack_hw_wdata),
    .o_evt_tx_done(o_evt_tx_done),
    .o_evt_tx_can(o_evt_tx_can),
    .o_evt_txe_new(o_evt_txe_new),
    .o_evt_txe_watermark(o_evt_txe_watermark),
    .o_evt_txe_full(o_evt_txe_full),
    .o_evt_txe_lost(o_evt_txe_lost),
    .o_evt_ram_flt(o_evt_ram_flt),
    .o_tx_fault_addr(o_tx_fault_addr),
    .o_ttb_miss_set_bus(o_ttb_miss_set_bus)
  );
  task automatic chk(input bit ok,input string label);
    checks++;
`ifdef NEGATIVE
    // Checker qualification only: substitute a known-bad observation once per case.
    // This is not a claim of RTL mutation coverage.
    if(!fault_seen[case_id])begin ok=0;fault_seen[case_id]=1;end
`endif
    if(!ok) begin errors++; $display("TB_RESULT: FAIL C%0d %s t=%0t",case_id,label,$time); end
    else $display("TB_RESULT: PASS C%0d %s",case_id,label);
  endtask
  task automatic tick; @(posedge i_clk_bus); #1; endtask
  task automatic edge_in; @(negedge i_clk_bus); endtask
  task automatic reset_case(input integer id);
    edge_in(); case_id=id;
    i_rst_n_bus='0;
    i_cdc_ready_bus='0;
    i_srst_req_bus='0;
    i_srst_busy_bus='0;
    i_cfd_esz_txb_dsz='0;
    i_cfd_txb_cfg_qmode='0;
    i_cfd_txb_cfg_fifo_num='0;
    i_cfd_txb_cfg_ded_num='0;
    i_cfd_txb_cfg_start='0;
    i_cfd_txe_cfg_mm16='0;
    i_cfd_txe_cfg_wm='0;
    i_cfd_txe_cfg_num='0;
    i_cfd_txe_cfg_start='0;
    i_cfd_txb_req_req='0;
    i_cfd_ttb_per_per='0;
    i_cfd_txb_cancel_creq='0;
    i_cfd_txb_trtx_conf='0;
    i_cfd_txb_done_done='0;
    i_cfd_txb_cdone_cdn='0;
    i_cfd_txb_fail_fail='0;
    i_cfd_txb_ie_done_ie='0;
    i_cfd_txb_cie_canc_ie='0;
    i_cfd_txr_cfg_retry_max='0;
    i_cfd_txp_cfg_exp_en='0;
    i_cfd_txp_cfg_prio_mode='0;
    i_cfd_ctrl_dar='0;
    i_cfd_ctrl_init='0;
    i_cfd_ctrl_mon='0;
    i_cfd_ctrl_rest='0;
    i_cfd_sts_bus_off='0;
    i_tx_permit='0;
    i_tx_frame_ready_bus='0;
    i_tx_result_valid='0;
    i_tx_result_success='0;
    i_tx_result_cancel='0;
    i_tx_result_err='0;
    i_tx_result_arb_lost='0;
    i_tx_result_timestamp='0;
    i_tx_result_trigger_valid='0;
    i_tx_result_trigger_buf='0;
    i_tx_result_trigger_started='0;
    i_tx_result_trigger_expired='0;
    i_tt_trigger_valid_bus='0;
    i_tt_trigger_buf_bus='0;
    i_tt_trigger_merged_bus='0;
    i_tt_trigger_window_seq_bus='0;
    i_tt_window_seq_bus='0;
    i_tt_window_seq_valid_bus='0;
    i_tt_mode_act_bus='0;
    i_cfd_txe_ack_ack_go='0;
    i_cfd_txe_ack_ack_idx='0;
    ram_enable=1;ram_error=0;auto_csr=1;
    i_cfd_ctrl_init=1;i_cdc_ready_bus=1;i_tx_permit=0;
    i_cfd_txb_cfg_ded_num=4;i_cfd_txb_cfg_start=32;
    i_cfd_txb_ie_done_ie='1;i_cfd_txb_cie_canc_ie='1;
    for(integer j=0;j<16384;j++)mem[j]=0;
    for(integer j=0;j<32;j++)mem[32+j*4]=32'(100+j);
    repeat(3)tick();edge_in();i_rst_n_bus=1;repeat(2)tick();
  endtask
  task automatic cache(input logic[31:0] req);
    edge_in();i_cfd_txb_req_req=req;i_cfd_ctrl_init=0;
    cycles=0;
    while(((dut.reg_cache_valid & req)!=req || !o_idle_bus) && cycles<300)begin tick();cycles++;end
    chk(cycles<300,"requested headers cached with bounded RAM completion");
    chk(!o_tx_frame_valid_bus,"permit low prevents premature frame");
  endtask
  task automatic start;
    edge_in();i_tx_permit=1;
  endtask
  task automatic frame(input logic[31:0] expected);
    cycles=0;while(!o_tx_frame_valid_bus && cycles<100)begin tick();cycles++;end
    chk(cycles<100,"frame reaches CDC before deadline");
    chk(o_tx_frame_bus[31:0]===expected,"selected header matches independent software expectation");
    chk(o_tx_frame_bus[127:64]===64'd0,"reserved frame metadata remains zero");
    chk(!o_tx_ram_req,"SEND phase releases RAM request");
    repeat(2)begin tick();chk(o_tx_frame_valid_bus && o_tx_frame_bus[31:0]===expected,"CDC backpressure holds frame");end
  endtask
  task automatic held(input integer n);
    repeat(n)begin tick();chk(!o_tx_frame_valid_bus,"discarded/gated evaluation cannot launch");end
  endtask
  initial begin
    i_clk_bus=0;
    $dumpfile("txh_pipeline.vcd");
    $dumpvars(0,i_clk_bus,i_rst_n_bus,i_cfd_txb_req_req,i_cfd_txb_cancel_creq,
      i_tx_permit,i_cfd_ctrl_init,i_cdc_ready_bus,i_srst_req_bus,
      o_tx_frame_valid_bus,o_tx_frame_bus,o_tx_ram_req,o_tx_ram_addr,
      dut.reg_state,dut.w_selected_valid,dut.w_selected_idx,case_id);
    reset_case(1);held(6);chk(o_idle_bus,"reset leaves handler idle");
    chk(!o_tx_ram_req,"empty requests do not access RAM");
    reset_case(2);cache(1);start();cycles=0;
    while(!o_tx_frame_valid_bus && cycles<20)begin tick();cycles++;end
    chk(cycles==PIPE+1,"exact stable-admission latency 0/1/2");frame(100);
    // BUG-211: base identifiers are left-aligned in word 0 bits 28:18 (HDS section 9); bits 17:0 are not part of the key.
    reset_case(3);mem[32]=120<<18;mem[36]=110<<18;mem[40]=110<<18;cache(7);start();frame(110<<18);
    chk(dut.reg_active_idx==1,"equal keys choose lower buffer index");
    reset_case(4);mem[32]=120;mem[36]=1;i_cfd_txp_cfg_exp_en=1;cache(3);start();frame(120);
    chk(dut.reg_active_idx==0,"express buffer overrides lower CAN key");
    reset_case(5);i_cfd_txb_cfg_ded_num=0;i_cfd_txb_cfg_fifo_num=3;
    mem[32]=120;mem[36]=1;cache(3);start();frame(120);
    chk(o_cfd_txf_sts_free==1,"FIFO occupancy reflects two requests in depth three");
    reset_case(6);cache(1);if(PIPE>0)begin start();tick();end
    edge_in();i_cfd_txb_req_req=0;i_tx_permit=1;held(8);
    chk(!o_tx_ram_req,"withdrawn cached request does not launch RAM");
    reset_case(7);mem[32]=100<<18;mem[36]=10<<18;cache(3);
    edge_in();i_cfd_txb_req_req=1;if(PIPE>0)begin start();tick();end
    edge_in();i_cfd_txb_req_req=3;i_tx_permit=1;frame(10<<18);
    chk(dut.reg_active_idx==1,"new higher-priority request restarts selection");
    reset_case(8);cache(1);if(PIPE>0)begin start();tick();end
    edge_in();i_cfd_txb_cancel_creq=1;i_tx_permit=1;held(10);
    chk(i_cfd_txb_req_req==0,"cancel clears request through CSR hardware update");
    chk(!dut.reg_cache_valid[0],"cancel invalidates cached header");
    reset_case(9);cache(1);if(PIPE>0)begin start();tick();end
    edge_in();i_cfd_ctrl_init=1;i_tx_permit=1;held(6);
    edge_in();i_cfd_ctrl_init=0;i_cdc_ready_bus=0;held(6);
    edge_in();i_cdc_ready_bus=1;frame(100);
    reset_case(10);cache(1);if(PIPE>0)begin start();tick();end
    edge_in();i_srst_req_bus=1;i_tx_permit=1;held(4);
    edge_in();i_srst_req_bus=0;held(6);chk(i_cfd_txb_req_req==0,"software reset clears pending requests");
    reset_case(11);mem[33]=32'h00400000;cache(1);start();held(5);
    chk(o_cfd_txb_dreq_data_req[0],"trigger transmit requests software confirmation");
    edge_in();i_cfd_txb_trtx_conf=1;frame(100);
    reset_case(12);cache(1);start();i_tt_mode_act_bus=1;held(6);
    edge_in();i_tt_trigger_buf_bus=0;i_tt_trigger_window_seq_bus=5;
    i_tt_window_seq_bus=5;i_tt_window_seq_valid_bus=1;i_tt_trigger_valid_bus=1;
    tick();edge_in();i_tt_trigger_valid_bus=0;frame(100);
    chk(o_tx_trigger_tag_valid_bus && o_tx_trigger_window_seq_bus==5,"TT bypass preserves descriptor tag");
    reset_case(13);ram_enable=0;edge_in();i_cfd_txb_req_req=1;i_cfd_ctrl_init=0;
    repeat(5)tick();chk(o_tx_ram_req && o_tx_ram_addr==32,"delayed RAM acknowledgement holds address");
    chk(!o_tx_frame_valid_bus,"incomplete cache cannot transmit");
    edge_in();ram_enable=1;cache(1);start();frame(100);
    reset_case(14);ram_error=1;edge_in();i_cfd_txb_req_req=1;i_cfd_ctrl_init=0;
    cycles=0;while(!o_evt_ram_flt && cycles<50)begin tick();cycles++;end
    chk(cycles<50,"RAM error reports fault event");chk(o_tx_fault_addr==32,"RAM error captures failing address");
    chk(!o_tx_frame_valid_bus,"failed header read never submits frame");held(4);
    reset_case(15);mem[33]=32'h00010000;mem[34]=32'h000000a5;
    cache(1);start();frame(100);
    chk(o_tx_frame_bus[135:128]==8'ha5,"payload fetch preserves software data");
    edge_in();i_tx_frame_ready_bus=1;tick();
    chk(o_tx_result_ready_bus,"accepted frame waits for coherent result");
    edge_in();i_tx_result_valid=1;i_tx_result_success=1;tick();
    chk(o_done_hw_we && o_done_hw_wdata[0],"successful result updates done bit");
    chk(o_evt_tx_done,"enabled success interrupt is emitted");
    edge_in();i_tx_result_valid=0;i_tx_result_success=0;i_tx_permit=0;cycles=0;
    while((i_cfd_txb_req_req!=0 || !o_idle_bus) && cycles<20)begin tick();cycles++;end
    chk(i_cfd_txb_req_req==0 && o_idle_bus,"completion clears request and releases handler");
    reset_case(16);mem[32]=1;mem[33]=32'h38000000;mem[36]=500;
    i_cfd_txp_cfg_prio_mode=1;cache(3);start();frame(500);
    chk(dut.reg_active_idx==1,"configured priority overrides identifier key");
    reset_case(17);i_cfd_txb_cfg_start=16380;
    edge_in();i_cfd_txb_req_req=1;i_cfd_ctrl_init=0;i_tx_permit=1;
    cycles=0;while(!o_evt_ram_flt && cycles<40)begin tick();cycles++;end
    chk(cycles<40,"invalid section span reports fault");
    chk(!o_tx_ram_req,"invalid range never reaches external RAM");
    chk(!o_tx_frame_valid_bus,"invalid range never reaches CDC");
    chk(o_tx_fault_addr==16380,"invalid section records original base");
    held(3);
    $display("TB %s: %0d checks, %0d errors PIPE=%0d",errors ? "FAIL" : "PASS",checks,errors,PIPE);
    if(errors) $fatal(1,"TXH regression failed");
    $finish;
  end
  initial begin #100000; $fatal(1,"global bounded timeout"); end
endmodule

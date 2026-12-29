/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Converts event pulses and software-injection edges into CSR hardware-set
 *                strobes and routes enabled sticky interrupt status to the two IRQ lines.
 * DEC IDs      : DEC-071, DEC-089, DEC-110, DEC-141, DEC-171
 */
`timescale 1ns/1ps

module m_canfd_irq #(
  // Parameter Description: number of interrupt causes in the workbook event map.
  // Parameter values: 32 for the fixed CSR map; default is 32.
  // Parameter unit: cause
  parameter logic [31:0] PARA_CANFD_EVENT_W = 32'd32,
  // Parameter Description: number of detailed TTCAN interrupt causes in the workbook event map.
  // Parameter values: 16; default is 16.
  // Parameter unit: cause
  parameter logic [31:0] PARA_CANFD_TT_EVENT_W = 32'd16,
  // Parameter Description: build the software interrupt-injection path of all three raw banks.
  // Parameter values: 0 = an injection bit creates no event, 1 = injection active; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_IRQ_INJ_EN = 32'd1,
  localparam logic [31:0] LPARA_CANFD_EVENT_W = PARA_CANFD_EVENT_W,
  localparam logic [31:0] LPARA_INJ_ON = (PARA_CANFD_IRQ_INJ_EN == 32'd1) ? 32'd1 : 32'd0,
  localparam logic [31:0] LPARA_SRST_RAW_MASK = 32'h80A0_FFFF,
  localparam logic [31:0] LPARA_TX_EMP_BIT = 32'd11,
  localparam logic [31:0] LPARA_FC_EVENT_LSB = 32'd16,
  localparam logic [31:0] LPARA_FC_EVENT_W = 32'd3,
  localparam logic [31:0] LPARA_TT_ERR_GROUP_W = 32'd10,
  localparam logic [31:0] LPARA_TT_ERR_SUMMARY_BIT = 32'd26,
  localparam logic [31:0] LPARA_TT_MARK_SUMMARY_BIT = 32'd25
) (
  // Clock and reset
  input  wire                              i_clk_bus,
  input  wire                              i_rst_n_bus,
  input  wire                              i_srst_req_bus,

  // Synchronized event and software-injection vectors
  input  wire  [PARA_CANFD_EVENT_W-1:0]    i_event_bus,
  input  wire  [PARA_CANFD_EVENT_W-1:0]    i_event_local_bus,
  input  wire  [PARA_CANFD_EVENT_W-1:0]    i_irq_inj,
  input  wire  [PARA_CANFD_TT_EVENT_W-1:0] i_tt_event_bus,
  input  wire  [PARA_CANFD_TT_EVENT_W-1:0] i_tt_irq_inj,
  input  wire  [PARA_CANFD_TT_EVENT_W-1:0] i_tt_irq_raw,
  input  wire  [PARA_CANFD_TT_EVENT_W-1:0] i_tt_irq_en,
  input  wire                              i_tdc_timeout_event_bus,
  input  wire                              i_tdc_irq_inj,
  input  wire                              i_tdc_irq_raw,
  input  wire                              i_tdc_irq_en,
  input  wire                              i_tdc_irq_line,

  // Levels whose falling edge is an interrupt cause: {bus-off, error passive, error warning} of the
  // status snapshot, and a Tx request pending
  input  wire  [LPARA_FC_EVENT_W-1:0]      i_fc_level_bus,
  input  wire                              i_tx_req_pend_bus,

  // CSR raw and enable fields
  input  wire  [PARA_CANFD_EVENT_W-1:0]    i_irq_raw,
  input  wire  [PARA_CANFD_EVENT_W-1:0]    i_irq_en,
  input  wire  [PARA_CANFD_EVENT_W-1:0]    i_irq_line_sel,
  input  wire                              i_irq_line0_en,
  input  wire                              i_irq_line1_en,

  // Hardware-set interface to the generated CSR block
  output logic [PARA_CANFD_EVENT_W-1:0]    o_irq_raw_hw_data,
  output logic [PARA_CANFD_EVENT_W-1:0]    o_irq_raw_hw_we,
  output logic [PARA_CANFD_EVENT_W-1:0]    o_irq_sts,
  output logic [PARA_CANFD_TT_EVENT_W-1:0] o_tt_irq_raw_hw_data,
  output logic [PARA_CANFD_TT_EVENT_W-1:0] o_tt_irq_raw_hw_we,
  output logic [PARA_CANFD_TT_EVENT_W-1:0] o_tt_irq_sts,
  output logic                             o_tdc_irq_raw_hw_data,
  output logic                             o_tdc_irq_raw_hw_we,
  output logic                             o_tdc_irq_sts,

  // Interrupt outputs
  output logic                             o_irq_0,
  output logic                             o_irq_1
);

  logic [PARA_CANFD_EVENT_W-1:0] reg_irq_inj_d;
  logic [LPARA_FC_EVENT_W-1:0] reg_fc_level_d;
  logic reg_tx_req_pend_d;
  logic reg_srst_hold;
  logic [PARA_CANFD_EVENT_W-1:0] w_level_event;
  logic [PARA_CANFD_EVENT_W-1:0] w_srst_clr;
  logic [PARA_CANFD_EVENT_W-1:0] w_irq_inj_edge;
  logic [PARA_CANFD_EVENT_W-1:0] w_irq0_causes;
  logic [PARA_CANFD_EVENT_W-1:0] w_irq1_causes;
  logic [PARA_CANFD_TT_EVENT_W-1:0] reg_tt_irq_inj_d;
  logic reg_tdc_irq_inj_d;
  logic reg_irq_0;
  logic reg_irq_1;
  logic [PARA_CANFD_TT_EVENT_W-1:0] w_tt_irq_inj_edge;
  logic [PARA_CANFD_TT_EVENT_W-1:0] w_tt_event_effective;
  logic [PARA_CANFD_EVENT_W-1:0] w_irq_event_effective;
  logic [PARA_CANFD_EVENT_W-1:0] w_tt_summary_event;
  logic w_tt_err_summary;
  logic w_tt_mark_summary;
  logic w_tdc_irq_inj_edge;
  logic w_tdc_irq_event;

  // A rising injection bit has the same sticky-raw effect as its hardware event.
  assign w_irq_inj_edge = (i_irq_inj & ~reg_irq_inj_d) & {LPARA_CANFD_EVENT_W{LPARA_INJ_ON[0]}};
  // The software reset clears the raw flags of the message side (Rx, Tx, Tx event, RAM
  // fault, timeout, high priority message: BUG-633); those of the protocol engine, safety and TT
  // are not touched (10.10)
  assign w_srst_clr = {LPARA_CANFD_EVENT_W{i_srst_req_bus}} & LPARA_SRST_RAW_MASK[PARA_CANFD_EVENT_W-1:0];
  assign o_irq_raw_hw_data = ~w_srst_clr;

  // Detect TTCAN injection edges and qualify the two enabled summary groups.
  assign w_tt_irq_inj_edge = (i_tt_irq_inj & ~reg_tt_irq_inj_d) & {PARA_CANFD_TT_EVENT_W{LPARA_INJ_ON[0]}};
  assign w_tt_event_effective = i_tt_event_bus | w_tt_irq_inj_edge;
  assign w_tt_err_summary = |(w_tt_event_effective[LPARA_TT_ERR_GROUP_W-1:0] &
                              i_tt_irq_en[LPARA_TT_ERR_GROUP_W-1:0]);
  // Qualify the six TTCAN schedule and time-mark causes independently.
  assign w_tt_mark_summary = |(w_tt_event_effective[PARA_CANFD_TT_EVENT_W-1:LPARA_TT_ERR_GROUP_W] &
                               i_tt_irq_en[PARA_CANFD_TT_EVENT_W-1:LPARA_TT_ERR_GROUP_W]);
  // Combine crossed CAN events, BUS events, injection edges and TTCAN summaries for the main bank.
  assign w_irq_event_effective = i_event_bus | i_event_local_bus | w_irq_inj_edge |
                                 w_tt_summary_event | w_level_event;
  // Load a raw flag when its event occurs or when the software reset clears it.
  assign o_irq_raw_hw_we = w_irq_event_effective | w_srst_clr;
  assign o_irq_sts = i_irq_raw & i_irq_en;
  // Keep all detailed TTCAN causes in their independent CSR bank.
  assign o_tt_irq_raw_hw_data = {PARA_CANFD_TT_EVENT_W{1'b1}};
  assign o_tt_irq_raw_hw_we = w_tt_event_effective;
  assign o_tt_irq_sts = i_tt_irq_en & i_tt_irq_raw;
  // Route the dedicated TDC timeout cause through its own enable and line-select fields.
  assign w_tdc_irq_inj_edge = i_tdc_irq_inj & ~reg_tdc_irq_inj_d & LPARA_INJ_ON[0];
  assign w_tdc_irq_event = i_tdc_timeout_event_bus | w_tdc_irq_inj_edge;
  assign o_tdc_irq_raw_hw_data = 1'b1;
  assign o_tdc_irq_raw_hw_we = w_tdc_irq_event;
  assign o_tdc_irq_sts = i_tdc_irq_raw & i_tdc_irq_en;
  // Route the enabled main causes and the TDC cause to their selected IRQ outputs.
  assign w_irq0_causes = o_irq_sts & ~i_irq_line_sel;
  assign w_irq1_causes = o_irq_sts & i_irq_line_sel;
  // BUG-419: the interrupt lines leave the IP from flops (REQ-RTL-002), one BUS clock after the
  // status
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_irq_line
    if (!i_rst_n_bus) begin
      reg_irq_0 <= 1'b0;
      reg_irq_1 <= 1'b0;
    end else begin
      reg_irq_0 <= i_irq_line0_en & ((|w_irq0_causes) | (o_tdc_irq_sts & ~i_tdc_irq_line));
      reg_irq_1 <= i_irq_line1_en & ((|w_irq1_causes) | (o_tdc_irq_sts & i_tdc_irq_line));
    end
  end
  // Drive the interrupt pins from the flops.
  assign o_irq_0 = reg_irq_0;
  assign o_irq_1 = reg_irq_1;

  // Summarize enabled TTCAN error and schedule groups into the main IRQ causes.
  always_comb begin : p_com_tt_summary
    w_tt_summary_event = '0;
    w_tt_summary_event[LPARA_TT_ERR_SUMMARY_BIT] = w_tt_err_summary;
    w_tt_summary_event[LPARA_TT_MARK_SUMMARY_BIT] = w_tt_mark_summary;
  end

  // The node left the warning, passive or bus-off state (BUG-629), or the last pending Tx request
  // ended (BUG-628). The entry events come from the CAN domain; the bus-off entry event also
  // requests INIT, so the exit is detected here and does not use that path. Requests removed by a
  // software reset give no event.
  always_comb begin : p_com_level_event
    w_level_event = '0;
    w_level_event[LPARA_FC_EVENT_LSB+:LPARA_FC_EVENT_W] = reg_fc_level_d & ~i_fc_level_bus;
    w_level_event[LPARA_TX_EMP_BIT] = reg_tx_req_pend_d & ~i_tx_req_pend_bus & ~reg_srst_hold;
  end

  // Keep the levels of the last clock; the hold flag covers the requests that a software reset
  // clears.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_level_edge
    if (!i_rst_n_bus) begin
      reg_fc_level_d <= '0;
      reg_tx_req_pend_d <= 1'b0;
      reg_srst_hold <= 1'b0;
    end else begin
      reg_fc_level_d <= i_fc_level_bus;
      reg_tx_req_pend_d <= i_tx_req_pend_bus;
      reg_srst_hold <= i_srst_req_bus | (reg_srst_hold & i_tx_req_pend_bus);
    end
  end

  // Retain the injection level to avoid repeatedly injecting a held software bit.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_irq_inj_edge
    if (!i_rst_n_bus) begin
      reg_irq_inj_d <= '0;
    end else if (i_srst_req_bus) begin
      reg_irq_inj_d <= '0;
    end else begin
      reg_irq_inj_d <= i_irq_inj;
    end
  end

  // Retain TTCAN injection levels so each rising software request creates one event.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_tt_irq_inj_edge
    if (!i_rst_n_bus) begin
      reg_tt_irq_inj_d <= '0;
    end else if (i_srst_req_bus) begin
      reg_tt_irq_inj_d <= '0;
    end else begin
      reg_tt_irq_inj_d <= i_tt_irq_inj;
    end
  end

  // Retain the TDC injection level so each rising software request creates one event.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_tdc_irq_inj_edge
    if (!i_rst_n_bus) begin
      reg_tdc_irq_inj_d <= 1'b0;
    end else if (i_srst_req_bus) begin
      reg_tdc_irq_inj_d <= 1'b0;
    end else begin
      reg_tdc_irq_inj_d <= i_tdc_irq_inj;
    end
  end

endmodule

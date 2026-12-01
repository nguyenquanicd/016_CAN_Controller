/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Detects the wake-up causes of the power controller in the CAN domain: a dominant
 *                level on the bus of at least wup_len x 8 CAN clocks when the bus wake-up is on,
 *                and a rising edge of the transceiver wake pin; both pins use two-flop sync.
 * DEC IDs      : DEC-113, DEC-138
 * Unit         : wup_len counts 8 CAN clock periods (REQ-PWR-005); 0 is one clock.
 */
`timescale 1ns/1ps

module m_canfd_wake #(
  // Parameter Description: synchronizer structure selection for the pins.
  // Parameter values: 0 = two discrete DFF stages, 1 = VLSIT 2-FF synchronizer cell; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_CELL_TYPE = 32'd0
) (
  // CAN clock and reset
  input  wire        i_clk_can,
  input  wire        i_rst_n_can,

  // Configuration and pins
  input  wire        i_wake_bus_en,
  input  wire  [7:0] i_wup_len,
  input  wire        i_can_rx,
  input  wire        i_trcv_wake,

  // One-clock wake-up events
  output logic       o_wake_bus_event,
  output logic       o_wake_trcv_event
);

  logic       w_rx_sync;
  logic       w_trcv_sync;
  logic       reg_trcv_d;
  logic [10:0] reg_dom_count;
  logic       reg_dom_seen;
  logic       reg_wake_bus_event;
  logic       reg_wake_trcv_event;
  logic [10:0] w_wup_limit;

  // Bring both pins to the CAN clock.
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_rx (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (i_rst_n_can),
    .i_data      (i_can_rx),
    .o_data      (w_rx_sync)
  );

  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_trcv (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (i_rst_n_can),
    .i_data      (i_trcv_wake),
    .o_data      (w_trcv_sync)
  );

  // A limit of 0 is taken as 1 clock; otherwise wup_len x 8 clocks (0x8 to 0x7F8).
  assign w_wup_limit = (i_wup_len == 8'd0) ? 11'd1 : {i_wup_len, 3'b000};

  // Count the consecutive dominant clocks; one event per dominant run when the limit is reached.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_wake
    if (!i_rst_n_can) begin
      reg_dom_count <= 11'd0;
      reg_dom_seen <= 1'b0;
      reg_trcv_d <= 1'b0;
      reg_wake_bus_event <= 1'b0;
      reg_wake_trcv_event <= 1'b0;
    end else begin
      reg_trcv_d <= w_trcv_sync;
      reg_wake_trcv_event <= w_trcv_sync & ~reg_trcv_d;
      reg_wake_bus_event <= 1'b0;
      if (!i_wake_bus_en || w_rx_sync) begin
        reg_dom_count <= 11'd0;
        reg_dom_seen <= 1'b0;
      end else if (reg_dom_count != 11'h7FF) begin
        reg_dom_count <= reg_dom_count + 11'd1;
        if (!reg_dom_seen && (reg_dom_count + 11'd1 >= w_wup_limit)) begin
          reg_dom_seen <= 1'b1;
          reg_wake_bus_event <= 1'b1;
        end
      end
    end
  end

  // Drive the registered events to the power controller.
  assign o_wake_bus_event = reg_wake_bus_event;
  assign o_wake_trcv_event = reg_wake_trcv_event;

endmodule

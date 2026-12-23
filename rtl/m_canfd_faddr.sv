/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Keeps the low 16 address bits of the latest message RAM fault for cfd_saf_adr_err.
 *                When sources fault together the message RAM wins over the Rx and Tx handlers.
 * DEC IDs      : DEC-113
 */
`timescale 1ns/1ps

module m_canfd_faddr (
  // BUS clock and reset
  input  wire         i_clk_bus,
  input  wire         i_rst_n_bus,

  // Fault pulses and addresses of the three sources
  input  wire         i_mram_fault_event,
  input  wire  [31:0] i_mram_fault_addr,
  input  wire         i_rxh_fault_event,
  input  wire  [31:0] i_rxh_fault_addr,
  input  wire         i_txh_fault_event,
  input  wire  [31:0] i_txh_fault_addr,

  // Address of the latest fault
  output logic [15:0] o_fault_addr
);

  logic [15:0] reg_fault_addr;
  logic w_unused_addr_msb;

  // The status register holds a 16-bit word address (the RAM address has at most 14 bits), so the
  // upper address bits of the three sources are not kept.
  assign w_unused_addr_msb = ^{i_mram_fault_addr[31:16], i_rxh_fault_addr[31:16],
                               i_txh_fault_addr[31:16]};

  // Latch the address of the source with the highest priority that has a fault pulse.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_fault_addr
    if (!i_rst_n_bus) begin
      reg_fault_addr <= 16'd0;
    end else begin
      casez ({i_mram_fault_event, i_rxh_fault_event, i_txh_fault_event})
        3'b1??: reg_fault_addr <= i_mram_fault_addr[15:0];
        3'b01?: reg_fault_addr <= i_rxh_fault_addr[15:0];
        3'b001: reg_fault_addr <= i_txh_fault_addr[15:0];
        default: reg_fault_addr <= reg_fault_addr;
      endcase
    end
  end

  // Show the latched address.
  assign o_fault_addr = reg_fault_addr;

endmodule

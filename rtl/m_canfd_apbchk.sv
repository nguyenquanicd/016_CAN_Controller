/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-18
 * Description  : Safety mechanism SM-16 (c): compares the number of APB write transfers at the
 *                input of the write protection with the number of write strobes at the register
 *                block plus the writes that the protection refused, in two-bit counters, after
 *                every transfer.
 * Decision     : TBD-060, REQ-SAFE-012
 */
`timescale 1ns/1ps

module m_canfd_apbchk (
  // Clock and reset
  input  wire        i_clk_bus,
  input  wire        i_rst_n_bus,

  // APB request at the input of the write protection
  input  wire        i_apb_psel,
  input  wire        i_apb_penable,
  input  wire        i_apb_pwrite,
  input  wire  [3:0] i_apb_pstrb,
  input  wire        i_apb_pready,

  // APB request at the register block (after the write protection)
  input  wire        i_csr_psel,
  input  wire        i_csr_penable,
  input  wire        i_csr_pwrite,
  input  wire  [3:0] i_csr_pstrb,

  // Write that the protection refused
  input  wire        i_wr_blocked,

  // Mismatch event of the two counters
  output logic       o_san_event_bus
);

  logic [1:0] reg_cnt_in;
  logic [1:0] reg_cnt_csr;
  logic w_in_wr;
  logic w_csr_wr;
  logic w_blk_wr;
  logic w_mismatch;
  logic reg_san_event_bus;

  // A completed write transfer: access phase with PREADY; a write without any strobe is no write
  assign w_in_wr  = i_apb_psel & i_apb_penable & i_apb_pwrite & (|i_apb_pstrb) & i_apb_pready;
  assign w_csr_wr = i_csr_psel & i_csr_penable & i_csr_pwrite & (|i_csr_pstrb) & i_apb_pready;
  assign w_blk_wr = w_in_wr & i_wr_blocked;
  // Compare while the bus is idle, that is after the last transfer
  assign w_mismatch = ~i_apb_psel & (reg_cnt_in != reg_cnt_csr);

  // Count the transfers at both sides; after a mismatch the register-block counter is realigned.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_apbchk
    if (!i_rst_n_bus) begin
      reg_cnt_in <= 2'd0;
      reg_cnt_csr <= 2'd0;
      reg_san_event_bus <= 1'b0;
    end else begin
      reg_san_event_bus <= w_mismatch;
      if (w_mismatch) begin
        reg_cnt_csr <= reg_cnt_in;       // realign after the report
      end else begin
        if (w_in_wr)
          reg_cnt_in <= reg_cnt_in + 2'd1;
        if (w_csr_wr || w_blk_wr)
          reg_cnt_csr <= reg_cnt_csr + 2'd1;
      end
    end
  end

  // The event leaves the module from its flop.
  assign o_san_event_bus = reg_san_event_bus;

endmodule

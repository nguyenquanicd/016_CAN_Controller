/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-18
 * Description  : Safety mechanism SM-08: 16-bit signature of a data vector (CRC-16, polynomial
 *                0x1021, start value 0xFFFF). The polynomial differs from the three CAN
 *                polynomials, so a fault in the CRC logic of the bus does not hide here. The module
 *                is combinational; the start value is not zero, so an all-zero vector (a stuck data
 *                path) has a signature other than zero. Bit 0 of i_data is fed last.
 * Decision     : TBD-060, REQ-SAFE-004
 */
`timescale 1ns/1ps

module m_canfd_e2e_sig #(
  // Parameter Description: width of the data vector.
  // Parameter values: 1 or more; default is 64.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CANFD_E2E_W = 32'd64,
  localparam logic [31:0] LPARA_E2E_POLY = 32'h0000_1021,
  localparam logic [31:0] LPARA_E2E_INIT = 32'h0000_FFFF
) (
  // Data vector and its signature
  input  wire  [PARA_CANFD_E2E_W-1:0] i_data,
  output logic [15:0]                 o_sig
);

  logic [15:0] w_sig_zero;

  // The CRC is linear: data bit n is followed by n shifts of the CRC register, so it adds the
  // polynomial shifted n times to the signature. These weights are constants. The start value with
  // the same shifts is the signature of an all-zero vector.
  generate
    for (genvar g_bit = 0; g_bit < PARA_CANFD_E2E_W; g_bit = g_bit + 1) begin : gen_weight
      logic [15:0] w_weight;
      logic [15:0] w_zero;
      if (g_bit == 0) begin : gen_first
        // Weight of the bit that is fed last, and the start value after one shift.
        assign w_weight = LPARA_E2E_POLY[15:0];
        assign w_zero = {LPARA_E2E_INIT[14:0], 1'b0} ^
                        (LPARA_E2E_INIT[15] ? LPARA_E2E_POLY[15:0] : 16'h0000);
      end else begin : gen_nxt
        // One more shift than the bit below.
        assign w_weight = {gen_weight[g_bit-1].w_weight[14:0], 1'b0} ^
                          (gen_weight[g_bit-1].w_weight[15] ? LPARA_E2E_POLY[15:0] : 16'h0000);
        // The start value after one more shift.
        assign w_zero = {gen_weight[g_bit-1].w_zero[14:0], 1'b0} ^
                        (gen_weight[g_bit-1].w_zero[15] ? LPARA_E2E_POLY[15:0] : 16'h0000);
      end
    end
  endgenerate

  // All data bits have been shifted in.
  assign w_sig_zero = gen_weight[PARA_CANFD_E2E_W-1].w_zero;

  // Each signature bit is the parity of its own data bits. The bits are separate equations, so a
  // simulator sees no loop when the signature travels in one bundle with the data.
  generate
    for (genvar g_sig = 0; g_sig < 16; g_sig = g_sig + 1) begin : gen_sig
      logic [PARA_CANFD_E2E_W-1:0] w_row;
      for (genvar g_col = 0; g_col < PARA_CANFD_E2E_W; g_col = g_col + 1) begin : gen_col
        // Data bit g_col toggles this signature bit when its weight has the bit set.
        assign w_row[g_col] = gen_weight[g_col].w_weight[g_sig];
      end
      // Parity of the data bits of this row and the constant part.
      assign o_sig[g_sig] = (^(i_data & w_row)) ^ w_sig_zero[g_sig];
    end
  endgenerate

endmodule

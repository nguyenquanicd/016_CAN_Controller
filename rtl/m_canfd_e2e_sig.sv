/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-18
 * Description  : Safety mechanism SM-08: 16-bit signature of a data vector (CRC-16, polynomial 0x1021, start value 0xFFFF).
 *                The polynomial differs from the three CAN polynomials, so a fault in the CRC logic of the bus does not hide here.
 *                The module is combinational; the start value is not zero, so an all-zero vector (a stuck data path) has a signature
 *                other than zero. Bit 0 of i_data is fed last.
 * Decision     : TBD-060, REQ-SAFE-004
 */
`timescale 1ns/1ps

module m_canfd_e2e_sig #(
  // Parameter Description: width of the data vector.
  // Parameter values: 1 or more; default is 64.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CANFD_E2E_W = 32'd64
) (
  input  wire  [PARA_CANFD_E2E_W-1:0] i_data,
  output logic [15:0]                 o_sig
);

  localparam logic [15:0] LPARA_E2E_POLY = 16'h1021;
  localparam logic [15:0] LPARA_E2E_INIT = 16'hFFFF;

  always_comb begin : p_com_e2e_sig
    logic [15:0] v_crc;
    logic        v_fb;
    v_crc = LPARA_E2E_INIT;
    for (int unsigned g_i = PARA_CANFD_E2E_W; g_i > 0; g_i--) begin
      v_fb = v_crc[15] ^ i_data[g_i-1];
      v_crc = {v_crc[14:0], 1'b0} ^ (v_fb ? LPARA_E2E_POLY : 16'h0000);
    end
    o_sig = v_crc;
  end

endmodule

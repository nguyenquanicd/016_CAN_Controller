/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-18
 * Description  : Delay line of the lockstep check (SM-15): the output is the input of
 *                PARA_CANFD_DCLS_DLY clocks earlier. The flops are reset to 0; the shadow core is
 *                still in reset while the reset value is at the output.
 * Decision     : TBD-060, REQ-SAFE-007
 */
`timescale 1ns/1ps

module m_canfd_dcls_dly #(
  // Parameter Description: width of the delayed vector.
  // Parameter values: 1 or more; default is 1.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CANFD_DCLS_W = 32'd1,
  // Parameter Description: number of clocks of the delay.
  // Parameter values: 1 to 4; default is 2.
  // Parameter unit: clock
  parameter logic [31:0] PARA_CANFD_DCLS_DLY = 32'd2
) (
  // CAN clock and reset
  input  wire                          i_clk_can,
  input  wire                          i_rst_n_can,

  // Data in and the same data PARA_CANFD_DCLS_DLY clocks later
  input  wire  [PARA_CANFD_DCLS_W-1:0] i_data,
  output logic [PARA_CANFD_DCLS_W-1:0] o_data
);

  logic [PARA_CANFD_DCLS_W-1:0] reg_pipe [PARA_CANFD_DCLS_DLY-1:0];

  // Delay line: stage 0 takes the input, every other stage the stage before it.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_dcls_dly
    if (!i_rst_n_can) begin
      for (int unsigned g_i = 0; g_i < PARA_CANFD_DCLS_DLY; g_i++)
        reg_pipe[g_i] <= '0;
    end else begin
      reg_pipe[0] <= i_data;
      for (int unsigned g_i = 1; g_i < PARA_CANFD_DCLS_DLY; g_i++)
        reg_pipe[g_i] <= reg_pipe[g_i-1];
    end
  end

  // The last stage is the output.
  assign o_data = reg_pipe[PARA_CANFD_DCLS_DLY-1];

endmodule

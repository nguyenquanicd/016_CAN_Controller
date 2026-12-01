/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-01
 * Description  : Transmit pause of cfd_ctrl.tx_pause: after the node has itself sent a frame
 *                successfully it waits two bit times after the end of the intermission before it
 *                starts the next transmission, so that other nodes can start first. This block only
 *                withholds the start permission of the frame engine; a frame in progress is never
 *                touched.
 * DEC IDs      : DEC-171
 * Unit         : one count is one bit time (one primary sample point of the bit timing logic).
 */
`timescale 1ns/1ps

module m_canfd_txpause #(
  localparam logic [31:0] LPARA_PAUSE_BITS = 32'd5
) (
  // CAN clock and reset
  input  wire  i_clk_can,
  input  wire  i_rst_n_can,

  // Pause enable already synchronized to CLK-CAN, successful own transmission, bit sample strobe
  input  wire  i_tx_pause,
  input  wire  i_evt_tx_success,
  input  wire  i_sample,

  // Start permission (high when no pause is running)
  output logic o_pause_ok
);

  logic [2:0] reg_pause_count;

  // Count three intermission bits plus the two pause bits after the end of the own frame.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_pause
    if (!i_rst_n_can) begin
      reg_pause_count <= 3'd0;
    end else begin
      casez ({i_tx_pause, i_evt_tx_success, i_sample, (reg_pause_count != 3'd0)})
        4'b0???: reg_pause_count <= 3'd0;
        4'b11??: reg_pause_count <= 3'(LPARA_PAUSE_BITS);
        4'b1011: reg_pause_count <= 3'(reg_pause_count - 3'd1);
        default: reg_pause_count <= reg_pause_count;
      endcase
    end
  end

  // The start permission is high when no pause counts
  assign o_pause_ok = (reg_pause_count == 3'd0);

endmodule

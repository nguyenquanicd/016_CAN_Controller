/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-18
 * Description  : Safety mechanism SM-05 (one direction): the BUS domain watches the CAN clock. A
 *                free-running CAN counter is sent to the BUS domain in Gray code; every window of
 *                win_len BUS clocks the BUS domain takes the difference of the counter and compares
 *                it with the expected count exp_cnt; a difference larger than tol raises the fault
 *                event. The BUS clock is not watched from the CAN domain (the window registers are
 *                BUS registers).
 * Decision     : TBD-060, REQ-SAFE-004
 */
`timescale 1ns/1ps

module m_canfd_clkmon #(
  // Parameter Description: synchronizer cell type of the Gray counter crossing.
  // Parameter values: 0 = generic DFFs; 1 = VLSIT 2-FF cell; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_CELL_TYPE = 32'd0
) (
  // CAN domain
  input  wire         i_clk_can,
  input  wire         i_rst_n_can,

  // BUS domain: clock, reset, window configuration and fault event
  input  wire         i_clk_bus,
  input  wire         i_rst_n_bus,
  input  wire         i_chk_en_bus,      // effective run-time enable
  input  wire  [15:0] i_win_len_bus,     // BUS clocks per window (0 is treated as 1)
  input  wire  [15:0] i_exp_cnt_bus,     // expected CAN clocks per window (0: no check)
  input  wire  [15:0] i_tol_bus,         // allowed difference
  output logic        o_clk_err_event_bus
);

  logic [15:0] reg_can_cnt;
  logic [15:0] reg_can_gray;
  logic [15:0] w_gray_bus;
  logic [15:0] w_bin_bus;
  logic [15:0] reg_prev_bin;
  logic [15:0] reg_win_cnt;
  logic reg_first;
  logic reg_clk_err_event_bus;
  logic w_win_end;
  logic [15:0] w_diff;
  logic [15:0] w_dev;
  logic [15:0] w_win_len;

  // CAN domain: free-running counter in Gray code (one bit changes per clock, so the bus domain
  // never reads a torn value)
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_can_cnt
    if (!i_rst_n_can) begin
      reg_can_cnt <= '0;
      reg_can_gray <= '0;
    end else begin
      reg_can_cnt <= reg_can_cnt + 16'd1;
      reg_can_gray <= (reg_can_cnt + 16'd1) ^ ((reg_can_cnt + 16'd1) >> 1);
    end
  end

  generate
    for (genvar g_b = 0; g_b < 16; g_b = g_b + 1) begin : gen_sync
      m_canfd_sync_bit #(
        .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE),
        .PARA_CANFD_SYNC_RST_VAL (32'd0)
      ) u_sync_gray (
        .i_clk_dst   (i_clk_bus),
        .i_rst_n_dst (i_rst_n_bus),
        .i_data      (reg_can_gray[g_b]),
        .o_data      (w_gray_bus[g_b])
      );
    end
  endgenerate

  // Gray to binary: binary bit g_bin is the XOR of the Gray bits g_bin to 15
  generate
    for (genvar g_bin = 0; g_bin < 16; g_bin = g_bin + 1) begin : gen_gray2bin
      // Prefix XOR from the most significant Gray bit down to bit g_bin
      assign w_bin_bus[g_bin] = ^w_gray_bus[15:g_bin];
    end
  endgenerate

  // End of the window and distance of the measured CAN clock count from the expected count.
  assign w_win_len = (i_win_len_bus == 16'd0) ? 16'd1 : i_win_len_bus;
  assign w_win_end = (reg_win_cnt >= (w_win_len - 16'd1));
  assign w_diff = w_bin_bus - reg_prev_bin;
  assign w_dev = (w_diff >= i_exp_cnt_bus) ? (w_diff - i_exp_cnt_bus) : (i_exp_cnt_bus - w_diff);

  // BUS domain: windows of win_len BUS clocks; the first window after the enable only sets the
  // reference
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_clkmon
    if (!i_rst_n_bus) begin
      reg_win_cnt <= '0;
      reg_prev_bin <= '0;
      reg_first <= 1'b1;
      reg_clk_err_event_bus <= 1'b0;
    end else if (!i_chk_en_bus) begin
      reg_win_cnt <= '0;
      reg_prev_bin <= w_bin_bus;
      reg_first <= 1'b1;
      reg_clk_err_event_bus <= 1'b0;
    end else begin
      reg_clk_err_event_bus <= 1'b0;
      if (w_win_end) begin
        reg_win_cnt <= '0;
        reg_prev_bin <= w_bin_bus;
        reg_first <= 1'b0;
        if (!reg_first && (i_exp_cnt_bus != 16'd0) && (w_dev > i_tol_bus))
          reg_clk_err_event_bus <= 1'b1;
      end else begin
        reg_win_cnt <= reg_win_cnt + 16'd1;
      end
    end
  end

  // The event leaves the module from its flop.
  assign o_clk_err_event_bus = reg_clk_err_event_bus;

endmodule

/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-10
 * Description  : Merges accumulated TTCAN miss-set masks into the sticky BUS-domain CSR fields.
 *                It holds CDC consumption during an APB access, then ORs new events with the
 *                post-access register values so earlier status bits and software clears survive.
 */
`timescale 1ns/1ps

module m_canfd_tt_miss (
  // BUS clock and reset for the retained local-miss bitmap.
  input  wire         i_clk_bus,
  input  wire         i_rst_n_bus,

  // APB access activity; pause mask acceptance until the current access has completed.
  input  wire         i_apb_psel,
  input  wire         i_apb_penable,

  // CDC-delivered per-buffer event masks and matching valid level.
  input  wire         i_miss_valid_bus,
  input  wire  [31:0] i_ttb_miss_set_bus,
  input  wire  [31:0] i_ttb_miss_local_set_bus,
  input  wire  [63:0] i_ttr_miss_set_bus,
  output logic        o_miss_ready_bus,

  // Current sticky status values read from the generated CSR.
  input  wire  [31:0] i_cfd_ttb_miss_csr,
  input  wire  [31:0] i_cfd_ttr_miss0_csr,
  input  wire  [31:0] i_cfd_ttr_miss1_csr,

  // Full next values and hardware-load enables for the generated CSR.
  output logic [31:0] o_cfd_ttb_miss_wdata,
  output logic        o_cfd_ttb_miss_we,
  output logic [31:0] o_cfd_ttr_miss0_wdata,
  output logic        o_cfd_ttr_miss0_we,
  output logic [31:0] o_cfd_ttr_miss1_wdata,
  output logic        o_cfd_ttr_miss1_we
);

  logic w_miss_commit;
  logic [31:0] reg_ttb_miss_pending_local;
  logic [31:0] w_ttb_miss_local_pending;
  logic [31:0] w_ttb_cdc_set;
  logic [63:0] w_ttr_cdc_set;

  // Defer the CDC handshake during APB access so a concurrent W1C completes first.
  assign o_miss_ready_bus = ~(i_apb_psel & i_apb_penable);
  // Retain the local TXH pulse across APB access; merge CDC and local events atomically.
  assign w_ttb_miss_local_pending = reg_ttb_miss_pending_local | i_ttb_miss_local_set_bus;
  assign w_miss_commit = o_miss_ready_bus &
                         (i_miss_valid_bus | (|w_ttb_miss_local_pending));

  // The CDC destination keeps its last bundle after valid falls: use the masks only with their
  // valid level.
  assign w_ttb_cdc_set = i_miss_valid_bus ? i_ttb_miss_set_bus : 32'd0;
  assign w_ttr_cdc_set = i_miss_valid_bus ? i_ttr_miss_set_bus : 64'd0;

  // Hold the local miss events until they are written to the CSR.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_local_miss_pending
    if (!i_rst_n_bus) begin
      reg_ttb_miss_pending_local <= '0;
    end else if (w_miss_commit) begin
      reg_ttb_miss_pending_local <= '0;
    end else begin
      reg_ttb_miss_pending_local <= w_ttb_miss_local_pending;
    end
  end

  // Preserve existing sticky bits while setting each newly reported buffer miss.
  assign o_cfd_ttb_miss_wdata = $bits(o_cfd_ttb_miss_wdata)'(
                                  i_cfd_ttb_miss_csr | w_ttb_cdc_set |
                                  w_ttb_miss_local_pending);
  // Keep the hardware update lower priority than the software clear only for ordering;
  // the CDC valid is held until the APB access ends, then this field gets the merged result.
  assign o_cfd_ttb_miss_we = w_miss_commit &
                             (|w_ttb_cdc_set | |w_ttb_miss_local_pending);
  // Merge the Rx trigger misses of the CDC into both sticky status words.
  assign o_cfd_ttr_miss0_wdata = i_cfd_ttr_miss0_csr | w_ttr_cdc_set[31:0];
  assign o_cfd_ttr_miss0_we = w_miss_commit & (|w_ttr_cdc_set[31:0]);
  assign o_cfd_ttr_miss1_wdata = i_cfd_ttr_miss1_csr | w_ttr_cdc_set[63:32];
  assign o_cfd_ttr_miss1_we = w_miss_commit & (|w_ttr_cdc_set[63:32]);

endmodule

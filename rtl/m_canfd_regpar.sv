/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-18
 * Description  : Safety mechanism SM-03: one parity flop per configuration register that has a
 *                field in the bundle sent to the CAN domain. The parity of a register is taken
 *                again only after a write to that register (and after the reset); in between, a
 *                difference between the stored and the actual parity (a flipped register bit)
 *                raises the fault event every clock.
 * Decision     : TBD-060, REQ-SAFE-003
 */
`timescale 1ns/1ps

module m_canfd_regpar #(
  // Parameter Description: width of the configuration vector; shall equal LPARA_CANFD_REGPAR_W of
  // m_canfd_regpar_map.svh.
  // Parameter values: see the map file; default is 306.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CANFD_CFG_W = 32'd306,
  localparam logic [31:0] LPARA_REGPAR_UPD = 32'd3
) (
  // BUS clock and reset
  input  wire                         i_clk_bus,
  input  wire                         i_rst_n_bus,

  // APB request at the register block
  input  wire                         i_apb_psel,
  input  wire                         i_apb_pwrite,
  input  wire  [15:0]                 i_apb_paddr,

  // Configuration vector of the register block
  input  wire  [PARA_CANFD_CFG_W-1:0] i_cfg_vec,

  // Fault event: 1 while a stored parity differs from the actual one
  output logic                        o_par_event_bus
);

`include "m_canfd_regpar_map.svh"

  logic [LPARA_REGPAR_NUM-1:0] w_wr_hit;
  logic [LPARA_REGPAR_NUM-1:0] w_par_now;
  logic [LPARA_REGPAR_NUM-1:0] reg_par;
  logic [1:0] reg_upd_cnt [LPARA_REGPAR_NUM-1:0];
  logic [LPARA_REGPAR_NUM-1:0] w_bad;
  logic reg_par_event_bus;
  logic w_unused_paddr;

  // The registers are word aligned: the byte address bits are not decoded.
  assign w_unused_paddr = ^i_apb_paddr[1:0];

  generate
    for (genvar g_r = 0; g_r < LPARA_REGPAR_NUM; g_r = g_r + 1) begin : gen_reg
      // Write access to this register and the parity of its bits.
      assign w_wr_hit[g_r] = i_apb_psel & i_apb_pwrite & (i_apb_paddr[15:2] == LPARA_REGPAR_OFF[g_r][15:2]);
      assign w_par_now[g_r] = ^(i_cfg_vec & LPARA_REGPAR_MASK[g_r]);

      // The register changes one clock after the access phase of a write: the parity is taken
      // again for LPARA_REGPAR_UPD clocks after it, and after the reset release (the reset value).
      always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_regpar
        if (!i_rst_n_bus) begin
          reg_par[g_r] <= 1'b0;
          reg_upd_cnt[g_r] <= 2'(LPARA_REGPAR_UPD);
        end else begin
          if (w_wr_hit[g_r])
            reg_upd_cnt[g_r] <= 2'(LPARA_REGPAR_UPD);
          else if (reg_upd_cnt[g_r] != 2'd0)
            reg_upd_cnt[g_r] <= reg_upd_cnt[g_r] - 2'd1;
          if (reg_upd_cnt[g_r] != 2'd0)
            reg_par[g_r] <= w_par_now[g_r];
        end
      end

      // Outside the update window a difference is a flipped register bit.
      assign w_bad[g_r] = (reg_upd_cnt[g_r] == 2'd0) & (w_par_now[g_r] != reg_par[g_r]);
    end
  endgenerate

  // Registered fault event of all registers.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_event
    if (!i_rst_n_bus)
      reg_par_event_bus <= 1'b0;
    else
      reg_par_event_bus <= |w_bad;
  end

  // Event level to the interrupt logic.
  assign o_par_event_bus = reg_par_event_bus;

endmodule

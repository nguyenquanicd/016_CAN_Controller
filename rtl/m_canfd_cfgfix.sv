/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Merges the timing correction flag of the bit-timing leaf and the bus-off recovery
 *                correction flag of the fault-confinement leaf into the one cfd_sts.cfg_fix level.
 * DEC IDs      : DEC-112
 */
`timescale 1ns/1ps

module m_canfd_cfgfix (
  // Correction flags of the CAN-domain leaves
  input  wire  i_btl_cfg_fix,
  input  wire  i_eml_cfg_fix,

  // Merged level for the status snapshot
  output logic o_cfg_fix
);

  // Either correction sets the status flag.
  assign o_cfg_fix = i_btl_cfg_fix | i_eml_cfg_fix;

endmodule

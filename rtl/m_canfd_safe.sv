/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Resolves safety feature masks, qualifies fault and injection events,
 *                and generates CSR flag-set pulses and local stop requests.
 * HDS           : REQ-SAFE-001..012, DEC-021, DEC-049..057, DEC-066, DEC-110, DEC-112, DEC-141
 */
`timescale 1ns/1ps

module m_canfd_safe #(
  // Parameter Description: select a safety-feature preset; individual enables add mechanisms.
  // Parameter values: 0 = none, 1 = basic, 2 = extended; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_LEVEL = 32'd0,
  // Parameter Description: build the message-RAM ECC monitor event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_RAM_EN = 32'd0,
  // Parameter Description: build the message-RAM watchdog event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_WDT_EN = 32'd0,
  // Parameter Description: build the configuration parity event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_REG_EN = 32'd0,
  // Parameter Description: build the protected configuration write lock.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_LOCK_EN = 32'd0,
  // Parameter Description: build the clock-monitor event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_CLK_EN = 32'd0,
  // Parameter Description: build the counter-compare event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_CNT_EN = 32'd0,
  // Parameter Description: build the frame-state comparison event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_FSM_EN = 32'd0,
  // Parameter Description: build the end-to-end payload-check event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_E2E_EN = 32'd0,
  // Parameter Description: build the Tx key-cache parity event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_TXC_EN = 32'd0,
  // Parameter Description: build trigger-cache parity; requires TT when explicitly selected.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_TRG_EN = 32'd0,
  // Parameter Description: build the DMA watchdog event path; requires DMA when selected.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_DMA_EN = 32'd0,
  // Parameter Description: build software fault injection support.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_INJ_EN = 32'd0,
  // Parameter Description: build the delayed duplicate-core comparison event path.
  // Parameter values: 0 or 1; not included in a level preset; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_DUP_EN = 32'd0,
  // Parameter Description: build the lightweight sanity-check event path.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_SAN_EN = 32'd0,
  // Parameter Description: chooses which built mechanism run enables start high after reset.
  // Parameter values: 14-bit cfd_saf_auto mask; default is 0.
  // Parameter unit: bit mask
  parameter logic [31:0] PARA_CANFD_SAF_AUTO_MASK = 32'd0,
  // Parameter Description: indicates whether the trigger-list feature is built.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TT_EN = 32'd0,
  // Parameter Description: indicates whether the DMA feature is built.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_DMA_EN = 32'd0,
  localparam logic [31:0] LPARA_CANFD_SAF_LEVEL1_MASK = 32'h0000_080F,
  localparam logic [31:0] LPARA_CANFD_SAF_LEVEL2_MASK = 32'h0000_2FFF,
  localparam logic [31:0] LPARA_CANFD_SAF_LEVEL_EXT = 32'd2,
  localparam logic [31:0] LPARA_CANFD_SAF_PRESET_MASK =
      (PARA_CANFD_SAF_LEVEL == 32'd1) ? LPARA_CANFD_SAF_LEVEL1_MASK :
      ((PARA_CANFD_SAF_LEVEL == LPARA_CANFD_SAF_LEVEL_EXT) ?
       LPARA_CANFD_SAF_LEVEL2_MASK : 32'd0),
  localparam logic [31:0] LPARA_CANFD_SAF_FEATURE_MASK = {
    18'd0, 3'b111, (PARA_CANFD_DMA_EN == 32'd1),
    (PARA_CANFD_TT_EN == 32'd1), 9'h1FF
  },
  localparam logic [31:0] LPARA_CANFD_SAF_EXPLICIT_MASK = {
    18'd0,
    (PARA_CANFD_SAF_SAN_EN  == 32'd1),
    (PARA_CANFD_SAF_DUP_EN  == 32'd1),
    (PARA_CANFD_SAF_INJ_EN  == 32'd1),
    (PARA_CANFD_SAF_DMA_EN  == 32'd1),
    (PARA_CANFD_SAF_TRG_EN  == 32'd1),
    (PARA_CANFD_SAF_TXC_EN  == 32'd1),
    (PARA_CANFD_SAF_E2E_EN  == 32'd1),
    (PARA_CANFD_SAF_FSM_EN  == 32'd1),
    (PARA_CANFD_SAF_CNT_EN  == 32'd1),
    (PARA_CANFD_SAF_CLK_EN  == 32'd1),
    (PARA_CANFD_SAF_LOCK_EN == 32'd1),
    (PARA_CANFD_SAF_REG_EN  == 32'd1),
    (PARA_CANFD_SAF_WDT_EN  == 32'd1),
    (PARA_CANFD_SAF_RAM_EN  == 32'd1)
  },
  localparam logic [31:0] LPARA_CANFD_SAF_BUILD_MASK =
      LPARA_CANFD_SAF_EXPLICIT_MASK |
      (LPARA_CANFD_SAF_PRESET_MASK & LPARA_CANFD_SAF_FEATURE_MASK)
) (
  // Safety controls and sticky CSR state; field order is defined in HDS section 14.2.6
  input  wire  [12:0] i_saf_run_en_bus,
  input  wire  [12:0] i_saf_run_en_can,
  input  wire         i_saf_auto_off_bus,
  input  wire         i_saf_auto_off_can,
  input  wire  [13:0] i_saf_reaction_bus,
  input  wire  [13:0] i_saf_reaction_can,
  input  wire  [13:0] i_saf_inj_field,
  input  wire         i_saf_inj_pin,
  input  wire  [15:0] i_saf_unlock_key,
  input  wire  [13:0] i_saf_sts_bus,

  // Local fault pulses and the CAN event bundle already accepted by CDC-008
  input  wire  [13:0] i_fault_event_bus,
  input  wire  [13:0] i_fault_event_can,
  input  wire  [13:0] i_fault_event_can_bus,

  // Bus-off event pulse after the crossing and its enable (cfd_ctrl.init_bo_en)
  input  wire         i_init_bo_event_bus,
  input  wire         i_init_bo_en_bus,

  // Clock-stop INIT request pulse after the crossing and its enable (cfd_ctrl.init_stp_en)
  input  wire         i_init_stp_event_bus,
  input  wire         i_init_stp_en_bus,

  // Build, runtime-control, CSR-event and local stop outputs
  output logic [13:0] o_saf_build_mask_bus,
  output logic [13:0] o_saf_auto_mask_bus,
  output logic [13:0] o_saf_run_mask_bus,
  output logic        o_saf_lock_en,
  output logic        o_saf_key_valid,
  output logic [13:0] o_fault_set_bus,
  output logic [13:0] o_fault_event_can,
  output logic        o_saf_irq_event_bus,
  output logic        o_saf_err_bus,
  output logic        o_init_set_bus,
  output logic        o_init_set_can
);

  logic [13:0] w_saf_build;
  logic [13:0] w_flag_build;
  logic [13:0] w_flag_en_bus;
  logic [13:0] w_flag_en_can;
  logic [13:0] w_fault_event_bus_gated;
  logic [13:0] w_fault_injection_bus;
  logic [13:0] w_fault_set_nxt_bus;

  // Expand feature bits into the cfd_saf_sts flag ordering; RAM uses two flags.
  assign w_saf_build = LPARA_CANFD_SAF_BUILD_MASK[13:0];
  assign w_flag_build = {
    w_saf_build[13], w_saf_build[12], w_saf_build[10], w_saf_build[9],
    w_saf_build[8], w_saf_build[3], w_saf_build[7], w_saf_build[6],
    w_saf_build[5], w_saf_build[4], w_saf_build[2], w_saf_build[1],
    w_saf_build[0], w_saf_build[0]
  };

  // Map each flag to its mechanism enable and automatic run-enable bit.
  assign w_flag_en_bus = {
    w_saf_build[13] & (i_saf_run_en_bus[12] | (PARA_CANFD_SAF_AUTO_MASK[13] & ~i_saf_auto_off_bus)),
    w_saf_build[12] & (i_saf_run_en_bus[11] | (PARA_CANFD_SAF_AUTO_MASK[12] & ~i_saf_auto_off_bus)),
    w_saf_build[10] & (i_saf_run_en_bus[10] | (PARA_CANFD_SAF_AUTO_MASK[10] & ~i_saf_auto_off_bus)),
    w_saf_build[9]  & (i_saf_run_en_bus[9]  | (PARA_CANFD_SAF_AUTO_MASK[9]  & ~i_saf_auto_off_bus)),
    w_saf_build[8]  & (i_saf_run_en_bus[8]  | (PARA_CANFD_SAF_AUTO_MASK[8]  & ~i_saf_auto_off_bus)),
    w_saf_build[3]  & (i_saf_run_en_bus[3]  | (PARA_CANFD_SAF_AUTO_MASK[3]  & ~i_saf_auto_off_bus)),
    w_saf_build[7]  & (i_saf_run_en_bus[7]  | (PARA_CANFD_SAF_AUTO_MASK[7]  & ~i_saf_auto_off_bus)),
    w_saf_build[6]  & (i_saf_run_en_bus[6]  | (PARA_CANFD_SAF_AUTO_MASK[6]  & ~i_saf_auto_off_bus)),
    w_saf_build[5]  & (i_saf_run_en_bus[5]  | (PARA_CANFD_SAF_AUTO_MASK[5]  & ~i_saf_auto_off_bus)),
    w_saf_build[4]  & (i_saf_run_en_bus[4]  | (PARA_CANFD_SAF_AUTO_MASK[4]  & ~i_saf_auto_off_bus)),
    w_saf_build[2]  & (i_saf_run_en_bus[2]  | (PARA_CANFD_SAF_AUTO_MASK[2]  & ~i_saf_auto_off_bus)),
    w_saf_build[1]  & (i_saf_run_en_bus[1]  | (PARA_CANFD_SAF_AUTO_MASK[1]  & ~i_saf_auto_off_bus)),
    w_saf_build[0]  & (i_saf_run_en_bus[0]  | (PARA_CANFD_SAF_AUTO_MASK[0]  & ~i_saf_auto_off_bus)),
    w_saf_build[0]  & (i_saf_run_en_bus[0]  | (PARA_CANFD_SAF_AUTO_MASK[0]  & ~i_saf_auto_off_bus))
  };

  // Apply the matching automatic and software run-enable bits in CLK-CAN.
  assign w_flag_en_can = {
    w_saf_build[13] & (i_saf_run_en_can[12] | (PARA_CANFD_SAF_AUTO_MASK[13] & ~i_saf_auto_off_can)),
    w_saf_build[12] & (i_saf_run_en_can[11] | (PARA_CANFD_SAF_AUTO_MASK[12] & ~i_saf_auto_off_can)),
    w_saf_build[10] & (i_saf_run_en_can[10] | (PARA_CANFD_SAF_AUTO_MASK[10] & ~i_saf_auto_off_can)),
    w_saf_build[9]  & (i_saf_run_en_can[9]  | (PARA_CANFD_SAF_AUTO_MASK[9]  & ~i_saf_auto_off_can)),
    w_saf_build[8]  & (i_saf_run_en_can[8]  | (PARA_CANFD_SAF_AUTO_MASK[8]  & ~i_saf_auto_off_can)),
    w_saf_build[3]  & (i_saf_run_en_can[3]  | (PARA_CANFD_SAF_AUTO_MASK[3]  & ~i_saf_auto_off_can)),
    w_saf_build[7]  & (i_saf_run_en_can[7]  | (PARA_CANFD_SAF_AUTO_MASK[7]  & ~i_saf_auto_off_can)),
    w_saf_build[6]  & (i_saf_run_en_can[6]  | (PARA_CANFD_SAF_AUTO_MASK[6]  & ~i_saf_auto_off_can)),
    w_saf_build[5]  & (i_saf_run_en_can[5]  | (PARA_CANFD_SAF_AUTO_MASK[5]  & ~i_saf_auto_off_can)),
    w_saf_build[4]  & (i_saf_run_en_can[4]  | (PARA_CANFD_SAF_AUTO_MASK[4]  & ~i_saf_auto_off_can)),
    w_saf_build[2]  & (i_saf_run_en_can[2]  | (PARA_CANFD_SAF_AUTO_MASK[2]  & ~i_saf_auto_off_can)),
    w_saf_build[1]  & (i_saf_run_en_can[1]  | (PARA_CANFD_SAF_AUTO_MASK[1]  & ~i_saf_auto_off_can)),
    w_saf_build[0]  & (i_saf_run_en_can[0]  | (PARA_CANFD_SAF_AUTO_MASK[0]  & ~i_saf_auto_off_can)),
    w_saf_build[0]  & (i_saf_run_en_can[0]  | (PARA_CANFD_SAF_AUTO_MASK[0]  & ~i_saf_auto_off_can))
  };

  // Qualify source-domain faults and software-injected fault events.
  assign o_fault_event_can = i_fault_event_can & w_flag_en_can;
  assign w_fault_event_bus_gated = (i_fault_event_can_bus | i_fault_event_bus) & w_flag_en_bus;
  assign w_fault_injection_bus = (i_saf_inj_pin && w_saf_build[11]) ?
                                 (i_saf_inj_field & w_flag_build) : 14'd0;
  // Combine newly detected BUS events and the qualified injection events.
  assign w_fault_set_nxt_bus = w_fault_event_bus_gated | w_fault_injection_bus;

  // Drive generated CSR set strobes and aggregate stop/report behavior.
  assign o_saf_build_mask_bus = w_saf_build;
  assign o_saf_auto_mask_bus = w_saf_build & PARA_CANFD_SAF_AUTO_MASK[13:0];
  assign o_saf_run_mask_bus = w_flag_en_bus;
  assign o_fault_set_bus = w_fault_set_nxt_bus;
  assign o_saf_irq_event_bus = |w_fault_set_nxt_bus;
  assign o_saf_err_bus = (|i_saf_sts_bus) | (|w_fault_set_nxt_bus);
  // A stop reaction, an enabled bus-off or an enabled clock stop event loads INIT (CSR hw port).
  assign o_init_set_bus = |((i_saf_sts_bus | w_fault_set_nxt_bus) & i_saf_reaction_bus) |
                          (i_init_bo_event_bus & i_init_bo_en_bus) |
                          (i_init_stp_event_bus & i_init_stp_en_bus);
  // Request INIT for stop reactions of the CAN domain and give the lock state to the write filter.
  assign o_init_set_can = |(o_fault_event_can & i_saf_reaction_can);
  assign o_saf_lock_en = w_flag_en_bus[8];
  assign o_saf_key_valid = ~w_saf_build[3] | (i_saf_unlock_key == 16'hA5C3);

endmodule

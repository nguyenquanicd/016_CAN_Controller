/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Sequences CAN frame fields, performs arbitration and frame checks, and connects
 *                the BTL, stuffing, CRC and TDC functions.
 *                This functional block is not the design top; its CRC and stuffing instances are
 *                implementation leaves beneath the structural top module.
 * DEC IDs      : DEC-033, DEC-034, DEC-035, DEC-069, DEC-072, DEC-086, DEC-087,
 *                DEC-091, DEC-096, DEC-102, DEC-103, DEC-113, DEC-118, DEC-119, DEC-120,
 *                DEC-122, DEC-125, DEC-126, DEC-127, DEC-128, DEC-129, DEC-131, DEC-138, DEC-173
 */
`timescale 1ns/1ps

module m_canfd_bsp #(
  // Parameter Description: enable Classical CAN and ISO FD frame sequencing.
  // Parameter values: 0 = Classic only, 1 = Classic and FD; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_FD_EN = 32'd1,
  // Parameter Description: build the duplicate frame-state register (SM-07, TBD-060, REQ-SAFE-007).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_FSM_BUILD = 32'd0,
  // Parameter Description: build the signature check of the held Tx frame (SM-08).
  // Parameter values: 0 = not built; 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_E2E_BUILD = 32'd0,
  // Parameter Description: enable the source-limited Bosch non-ISO FD profile.
  // Parameter values: 0 = disabled, 1 = enabled; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_NISO_EN = 32'd1,
  // Parameter Description: enable Classical CAN remote frames.
  // Parameter values: 0 = disabled, 1 = enabled; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_RTR_EN = 32'd1,
  // Parameter Description: maximum payload bytes in the internal frame bundle.
  // Parameter values: 8, 12, 16, 20, 24, 32, 48 or 64; default is 64.
  // Parameter unit: byte
  parameter logic [31:0] PARA_CANFD_DATA_MAX = 32'd64,
  localparam logic [31:0] LPARA_CANFD_FRAME_W = 32'd32 * (32'd4 + PARA_CANFD_DATA_MAX / 32'd4),
  localparam logic [31:0] LPARA_PAYLOAD_W = PARA_CANFD_DATA_MAX * 32'd8,
  localparam logic [31:0] LPARA_IDLE_BITS = 32'd11,
  localparam logic [31:0] LPARA_INTERM_BITS = 32'd3,
  localparam logic [31:0] LPARA_DLC_FD_9 = 32'd12,
  localparam logic [31:0] LPARA_DLC_FD_10 = 32'd16,
  localparam logic [31:0] LPARA_DLC_FD_11 = 32'd20,
  localparam logic [31:0] LPARA_DLC_FD_12 = 32'd24,
  localparam logic [31:0] LPARA_DLC_FD_13 = 32'd32,
  localparam logic [31:0] LPARA_DLC_FD_14 = 32'd48,
  localparam logic [31:0] LPARA_DLC_FD_15 = 32'd64,
  localparam logic [31:0] LPARA_CC_MAX_LEN = 32'd8,
  localparam logic [31:0] LPARA_DLC_MAX = LPARA_CC_MAX_LEN +
    32'(PARA_CANFD_DATA_MAX >= LPARA_DLC_FD_9) + 32'(PARA_CANFD_DATA_MAX >= LPARA_DLC_FD_10) +
    32'(PARA_CANFD_DATA_MAX >= LPARA_DLC_FD_11) + 32'(PARA_CANFD_DATA_MAX >= LPARA_DLC_FD_12) +
    32'(PARA_CANFD_DATA_MAX >= LPARA_DLC_FD_13) + 32'(PARA_CANFD_DATA_MAX >= LPARA_DLC_FD_14) +
    32'(PARA_CANFD_DATA_MAX >= LPARA_DLC_FD_15),
  localparam logic [31:0] LPARA_BYTE_BITS = 32'd8,
  localparam logic [31:0] LPARA_PAYLOAD_ALL = 32'd512,
  localparam logic [31:0] LPARA_ID_A_BITS = 32'd11,
  localparam logic [31:0] LPARA_ID_B_BITS = 32'd18,
  localparam logic [31:0] LPARA_DLC_BITS = 32'd4,
  localparam logic [31:0] LPARA_SBC_BITS = 32'd4,
  localparam logic [31:0] LPARA_CRC15_BITS = 32'd15,
  localparam logic [31:0] LPARA_CRC17_BITS = 32'd17,
  localparam logic [31:0] LPARA_CRC21_BITS = 32'd21,
  localparam logic [31:0] LPARA_CRC17_MAX_LEN = 32'd16,
  localparam logic [31:0] LPARA_ID_A_LAST = LPARA_ID_A_BITS - 32'd1,
  localparam logic [31:0] LPARA_ID_B_LAST = LPARA_ID_B_BITS - 32'd1,
  localparam logic [31:0] LPARA_DLC_LAST = LPARA_DLC_BITS - 32'd1,
  localparam logic [31:0] LPARA_SBC_LAST = LPARA_SBC_BITS - 32'd1,
  localparam logic [31:0] LPARA_EOF_LAST = 32'd6,
  localparam logic [31:0] LPARA_INTERM_LAST = LPARA_INTERM_BITS - 32'd1,
  localparam logic [31:0] LPARA_SUSP_LAST = 32'd7,
  localparam logic [31:0] LPARA_FLAG_LAST = 32'd5,
  localparam logic [31:0] LPARA_ERR_DEL_LAST = 32'd7,
  localparam logic [31:0] LPARA_CRC_WAIT_LAST = 32'd2,
  localparam logic [31:0] LPARA_DOM_SEQ_LAST = 32'd7,
  localparam logic [31:0] LPARA_OVL_REQ_MAX = 32'd2,
  localparam logic [31:0] LPARA_DOM_LIM_MIN = 32'd16,
  localparam logic [31:0] LPARA_ACT_RX = 32'd2,
  localparam logic [31:0] LPARA_ACT_TX = 32'd3,
  // Disc_Bit, NTU_Res and Master_Ref_Mark of a level-2 reference message: payload bits 8 to 31
  localparam logic [31:0] LPARA_TT_MARK_LSB = 32'd8,
  localparam logic [31:0] LPARA_TT_MARK_W = 32'd24,
  localparam logic [31:0] LPARA_E2E_HOLD_W = LPARA_PAYLOAD_W + 32'd4 + 32'd7 + 32'd29 + 32'd4
) (
  // Clock and reset
  input  wire                            i_clk_can,
  input  wire                            i_rst_n_can,

  // Clock-domain readiness
  input  wire                            i_cdc_ready_can,

  // Controller mode and frame-format controls
  input  wire                            i_cfd_ctrl_init,
  input  wire                            i_cfd_ctrl_fdoe,
  input  wire                            i_cfd_ctrl_brse,
  input  wire                            i_cfd_ctrl_niso,
  input  wire                            i_cfd_ctrl_pxd,
  input  wire                            i_cfd_ctrl_mon,
  input  wire                            i_pwr_silent,
  input  wire                            i_pwr_reinteg,
  input  wire                            i_cfd_ctrl_rest,
  input  wire                            i_cfd_ctrl_lbk_int,
  input  wire                            i_cfd_ctrl_lbk_ext,
  input  wire                            i_cfd_ctrl_dar,
  input  wire                            i_cfd_ctrl_tdc_ena,
  input  wire                            i_cfd_ctrl_ovl_en,
  input  wire  [7:0]                     i_cfd_dom_cfg_dom_lim,
  input  wire                            i_tx_permit,
  input  wire                            i_rx_frame_full_can,
  input  wire  [31:0]                    i_tx_timestamp_can,
  input  wire  [31:0]                    i_rx_timestamp_can,
  input  wire                            i_tx_result_ready_can,
  input  wire                            i_tt_ref_result_ready_can,

  // Error-management state
  input  wire                            i_err_passive,
  input  wire                            i_bus_off,

  // BTL sample and transmit timing
  input  wire                            i_sample,
  input  wire                            i_sample_val,
  input  wire                            i_rx_sync,
  input  wire                            i_sync_edge,
  input  wire                            i_tx_point,
  input  wire                            i_data_phase,
  input  wire                            i_timing_cfg_valid,
  input  wire                            i_btl_cfg_fix_event,

  // TDC feedback
  input  wire                            i_tdc_active,
  input  wire                            i_tdc_bit_err,
  input  wire                            i_tdc_err_rx,

  // Tx frame bundle
  // Per REQ-MSG-021, BSP ignores reserved metadata words 2/3 and header bits.
  input  wire                            i_tx_frame_valid_can,
  input  wire  [LPARA_CANFD_FRAME_W-1:0] i_tx_frame_can,
  input  wire                            i_tx_trigger_tag_valid_can,
  input  wire  [5:0]                     i_tx_trigger_buf_can,
  input  wire  [31:0]                    i_tx_trigger_window_seq_can,
  input  wire  [31:0]                    i_tt_window_seq_can,
  output logic                           o_tx_frame_ready_can,
  input  wire                            i_tt_ref_frame_valid_can,
  input  wire  [LPARA_CANFD_FRAME_W-1:0] i_tt_ref_frame_can,
  output logic                           o_tt_ref_frame_ready_can,

  // Rx frame bundle
  output logic                           o_rx_frame_valid_can,
  output logic [LPARA_CANFD_FRAME_W-1:0] o_rx_frame_can,

  // Partial-networking receive observations at the sampled, destuffed field stream
  output logic                           o_rx_sof_sample,
  output logic                           o_rx_frame_start,
  output logic                           o_rx_frame_abort,
  output logic                           o_rx_id_bit_valid,
  output logic                           o_rx_id_bit,
  output logic [4:0]                     o_rx_id_bit_idx,
  output logic                           o_rx_ide_valid,
  output logic                           o_rx_ide,
  output logic                           o_rx_rtr_valid,
  output logic                           o_rx_rtr,
  output logic                           o_rx_fdf_valid,
  output logic                           o_rx_fdf,
  output logic                           o_rx_dlc_bit_valid,
  output logic                           o_rx_dlc_bit,
  output logic [1:0]                     o_rx_dlc_bit_idx,
  output logic                           o_rx_data_bit_valid,
  output logic                           o_rx_data_bit,
  output logic [5:0]                     o_rx_data_bit_idx,
  output logic                           o_rx_crc_delim,
  output logic                           o_rx_crc_ok,
  output logic                           o_rx_stuff_ok,

  // CAN transmit pin value
  output logic                           o_can_tx,
  output logic                           o_can_tx_nxt,
  output logic                           o_frame_active,
  output logic                           o_frame_busy,   // a software INIT waits for its end
  output logic                           o_bus_idle,

  // Tx SOF capture pulse and atomic terminal result
  output logic                           o_tx_sof_sample,
  output logic                           o_sof_sample_can,

  // Tx terminal result
  output logic                           o_tx_result_valid,
  output logic                           o_tx_result_success,
  output logic                           o_tx_result_cancel,
  output logic                           o_tx_result_err,
  output logic                           o_tx_result_arb_lost,
  output logic [31:0]                    o_tx_result_timestamp,
  output logic                           o_tx_result_trigger_valid,
  output logic [5:0]                     o_tx_result_trigger_buf,
  output logic                           o_tx_result_trigger_started,
  output logic                           o_tx_result_trigger_expired,
  output logic                           o_tt_ref_result_valid,
  output logic                           o_tt_ref_result_success,
  output logic                           o_tt_ref_result_cancel,
  output logic                           o_tt_ref_result_err,
  output logic                           o_tt_ref_result_arb_lost,
  output logic [31:0]                    o_tt_ref_result_timestamp,

  // Fault-confinement events
  output logic                           o_evt_rx_err,
  output logic                           o_evt_rx_dom_after_flag,
  output logic                           o_evt_tx_err_count,
  output logic                           o_evt_tx_bit_err_flag,
  output logic                           o_evt_rx_bit_err_flag,
  output logic                           o_evt_tx_dom_seq8,
  output logic                           o_evt_rx_dom_seq8,
  output logic                           o_evt_tx_success,
  output logic                           o_evt_rx_success,
  output logic                           o_evt_idle11,
  output logic                           o_st_cmp_event,
  output logic                           o_e2e_event_can,

  // First-error capture
  output logic                           o_err_start,
  output logic                           o_err_phase_data,
  output logic [2:0]                     o_err_code,

  // Frame-engine status
  output logic [1:0]                     o_sts_act,
  output logic                           o_evt_err_arb,
  output logic                           o_evt_err_dat,
  output logic                           o_sts_init_ack,
  output logic                           o_sts_rfdf,
  output logic                           o_sts_rbrs,
  output logic                           o_sts_resi,
  output logic                           o_sts_pxe,
  output logic                           o_sts_dom_stk,

  // Protocol and stuck-dominant events
  output logic                           o_evt_crc_err,
  output logic                           o_evt_stuff_err,
  output logic                           o_evt_form_err,
  output logic                           o_evt_ack_err,
  output logic                           o_evt_pxe,
  output logic                           o_evt_dom_to,

  // BTL control outputs
  output logic                           o_cfg_check,
  output logic                           o_bus_integrating,
  output logic                           o_hard_sync_en,
  output logic                           o_hs_edl,
  output logic                           o_tx_dom,
  output logic                           o_no_resync,
  output logic                           o_rate_data_candidate,
  output logic                           o_rate_nom_candidate,
  output logic                           o_rate_err_nom,
  output logic                           o_prev_sample_rec,

  // TDC qualification outputs
  output logic                           o_tdc_frame_active,
  output logic                           o_tdc_measure_start
);

  // State encodings follow the frame-field order in HDS section 10.7.
  typedef enum logic [4:0] {
    ENUM_ST_INTEG    = 5'd0,
    ENUM_ST_IDLE     = 5'd1,
    ENUM_ST_SOF      = 5'd2,
    ENUM_ST_ID_A     = 5'd3,
    ENUM_ST_RTR1     = 5'd4,
    ENUM_ST_IDE      = 5'd5,
    ENUM_ST_ID_B     = 5'd6,
    ENUM_ST_RTR2     = 5'd7,
    ENUM_ST_FDF      = 5'd8,
    ENUM_ST_R0       = 5'd9,
    ENUM_ST_RES      = 5'd10,
    ENUM_ST_BRS      = 5'd11,
    ENUM_ST_ESI      = 5'd12,
    ENUM_ST_DLC      = 5'd13,
    ENUM_ST_DATA     = 5'd14,
    ENUM_ST_FIX_PRE  = 5'd15,
    ENUM_ST_SBC      = 5'd16,
    ENUM_ST_FIX      = 5'd17,
    ENUM_ST_CRC      = 5'd18,
    ENUM_ST_CRC_DEL  = 5'd19,
    ENUM_ST_CRC_WAIT = 5'd20,
    ENUM_ST_ACK      = 5'd21,
    ENUM_ST_ACK_DEL  = 5'd22,
    ENUM_ST_EOF      = 5'd23,
    ENUM_ST_INTERM   = 5'd24,
    ENUM_ST_SUSP     = 5'd25,
    ENUM_ST_ERR_FLAG = 5'd26,
    ENUM_ST_ERR_DEL  = 5'd27,
    ENUM_ST_OVL      = 5'd28,
    ENUM_ST_BUS_OFF  = 5'd29
  } bsp_state_type_def;

  // Internal signal declarations
  bsp_state_type_def reg_fsm_bsp_current_state;
  bsp_state_type_def w_fsm_bsp_nxt_state;
  bsp_state_type_def w_bsp_field_nxt;
  logic [3:0] reg_idle_count;
  logic [3:0] reg_interm_count;
  logic [3:0] reg_err_count;
  logic [3:0] reg_err_del_count;
  logic       reg_err_del_first_seen;
  logic [3:0] reg_crc_wait_count;
  logic [3:0] reg_suspend_count;
  logic [3:0] reg_ovl_req_count;
  logic [2:0] reg_del_dom_count;
  logic [9:0] reg_field_idx;
  logic [5:0] reg_fd_seq_count;
  logic [5:0] reg_fd_seq_total;
  logic [6:0] reg_data_len;
  logic [3:0] reg_tx_dlc;
  logic [3:0] reg_rx_dlc;
  logic [28:0] reg_tx_id;
  logic [28:0] reg_rx_id;
  logic reg_tx_xtd;
  logic reg_tx_esi;
  logic reg_rx_xtd;
  logic reg_tx_rtr;
  logic w_frame_xtd;
  logic reg_rx_rtr;
  logic reg_frame_fd;
  logic reg_frame_brs;
  logic reg_frame_niso;
  logic reg_rx_esi;
  logic reg_tx_buf_valid;
  logic reg_tx_owner_tt;
  logic reg_tx_trigger_valid;
  logic [5:0] reg_tx_trigger_buf;
  logic [31:0] reg_tx_trigger_window_seq;
  logic reg_tx_trigger_started;
  logic reg_tx_trigger_expired;
  logic reg_tx_fd;
  logic reg_tx_brs;
  logic reg_tx_niso;
  logic [6:0] reg_tx_data_len;
  logic [2:0] reg_err_code;
  logic reg_err_phase_data;
  logic reg_err_start;
  logic reg_evt_ack_err;
  logic reg_evt_crc_err;
  logic reg_evt_dom_to;
  logic reg_evt_form_err;
  logic reg_evt_idle11;
  logic reg_evt_pxe;
  logic reg_evt_rx_bit_err_flag;
  logic reg_evt_rx_dom_after_flag;
  logic reg_evt_rx_dom_seq8;
  logic reg_evt_rx_err;
  logic reg_evt_rx_success;
  logic reg_evt_stuff_err;
  logic reg_evt_tx_bit_err_flag;
  logic reg_evt_tx_dom_seq8;
  logic reg_evt_tx_err_count;
  logic reg_evt_tx_success;
  logic reg_rx_frame_valid_can;
  logic reg_tx_result_cancel;
  logic reg_tx_result_err;
  logic reg_tx_result_arb_lost;
  logic reg_tx_result_success;
  logic reg_tx_result_valid;
  logic [31:0] reg_tx_result_timestamp;
  logic reg_tx_result_trigger_valid;
  logic [5:0] reg_tx_result_trigger_buf;
  logic reg_tx_result_trigger_started;
  logic reg_tx_result_trigger_expired;
  logic reg_tx_role;
  logic w_act_run;
  logic reg_rx_store_en;
  logic reg_frame_good;
  logic reg_crc_bad;
  logic reg_ack_seen;
  logic reg_crc_del2_seen;
  logic reg_ack_dom_seen;
  logic w_ack_tol_en;
  logic w_crc_del2;
  logic reg_err_seen;
  logic reg_err_passive;
  logic reg_rx_start_seen;
  logic reg_rx_frame_fd;
  logic reg_rx_frame_brs;
  logic reg_rx_frame_xtd;
  logic reg_rx_frame_rtr;
  logic reg_rx_frame_esi;
  logic [31:0] reg_rx_timestamp;
  logic reg_dom_stk;
  logic reg_dom_event_sent;
  logic [7:0] reg_dom_count;
  logic reg_tx_passive_ack_pending;
  logic reg_tx_passive_ack_dom_seen;
  logic reg_tx_adv;
  logic reg_tx_fixed;
  logic reg_tx_bit_sent;
  logic w_tx_bit_nxt;
  logic w_tx_own_bit;
  logic w_bo_recover;
  logic w_rest_exc;
  logic reg_sts_pxe;
  logic reg_tx_fail_pending;
  logic w_tx_fail_result;
  logic w_tx_inflight;
  logic w_init_abandon;
  logic w_abandon_wait;
  logic reg_bo_recover_d;
  logic reg_tx_cmp_en;
  logic [LPARA_PAYLOAD_W-1:0] reg_tx_payload;
  logic [LPARA_PAYLOAD_W-1:0] reg_rx_payload;
  logic [19:0] reg_rx_crc_shift;
  logic [2:0] reg_rx_sbc;
  logic w_unused_frame_rsv;
  logic [30:0] w_tx_header0;
  logic w_tx_esi;
  logic [5:0] w_tx_header1;
  logic [LPARA_PAYLOAD_W-1:0] w_tx_payload;
  logic [3:0] w_tx_dlc_elem;
  logic [6:0] w_tx_len_elem;
  logic w_tx_over_fd;
  logic w_tx_over_cc;
  logic [6:0] w_tx_len_cfg;
  logic [3:0] w_tx_dlc_cfg;
  logic w_tx_rtr_eff;          // element RTR bit, ignored without remote frames (BUG-119)
  logic w_tx_fd_eff;           // the frame is sent in FD format (BUG-109)
  logic w_flag_internal;       // flag not on the bus: the MAC reads its own bits (BUG-118, BUG-126)
  logic w_rx_ok_good;          // valid received frame, stored or not (BUG-107)
  logic reg_del_after_ovl;     // the delimiter follows an overload flag (BUG-114)
  logic [6:0] w_rx_len_calc;
  logic [6:0] w_crc_len;
  logic [8:0] w_tx_data_pos;
  logic [LPARA_PAYLOAD_ALL-1:0] w_tx_payload_all;
  logic [20:0] w_tx_crc_vec;
  logic w_tx_mute;
  logic w_iso_fd;
  logic w_field_crc_end;
  logic w_flag_end;
  logic w_del_sample;
  logic w_del_dom;
  logic w_ack_dom;
  logic w_ovl_req;
  logic reg_ovl_win;
  logic w_hold_integ;
  logic w_idle_restart;
  logic w_window_lost;
  logic w_res_free;
  logic w_res_release;
  logic w_res_good;
  logic w_res_trig_expired;
  logic w_store_own;
  logic w_rx_clear;
  logic w_lbk_store;
  logic w_psv_ack_set;
  logic w_psv_ack_flag;
  logic w_tx_err_cnt_ev;
  logic       w_tx_dyn_stuff;
  logic       w_tx_fixed_stuff;
  logic [7:0] w_dom_limit;
  logic w_rx_wire_bit;
  logic w_rx_sof_start;
  logic w_rx_sof_pre;
  logic w_tx_accept;
  logic w_tx_frame_ready_common;
  logic w_tx_result_ready;
  logic w_tx_start;
  logic w_tx_join;
  logic w_tx_frame_ready_base;
  logic w_tx_trigger_expire_pending;
  logic w_tt_ref_expire;
  logic w_tx_sof_sample;
  logic w_tt_mark_take;
  logic [LPARA_PAYLOAD_W-1:0] w_tx_payload_mark;
  logic w_tx_field_step;
  logic w_rx_field_step;
  logic w_frame_step;
  logic w_fixed_slot;
  logic w_dyn_stuf_en;
  logic w_crc_init;
  logic w_frame_gap;
  logic w_crc_rx_mismatch;
  logic w_sbc_last;
  logic w_arb_field;
  logic w_arb_bit;
  logic w_arb_loss;
  logic w_tx_bit_err;
  logic w_flag_bit_err;
  logic w_ovl_bit_err;
  logic w_err_phase_data;
  logic w_err_rx_level;
  logic w_tx_exception2;
  logic w_form_err;
  logic w_del_form_err;
  logic w_stuff_err;
  logic w_ack_err;
  logic w_err_detect;
  logic w_err_del_done;
  logic w_pxe_event;
  logic w_err_first;
  logic w_tx_logic_bit;
  logic w_tx_wire_bit;
  logic w_tx_logical_adv;
  logic w_rx_bit;
  logic w_rx_bit_valid;
  logic w_rx_dyn_stuff;
  logic w_rx_stuff_err;
  logic w_rx_fixed_err;
  logic w_rx_sbc_err;
  logic [3:0] w_tx_sbc_code;
  logic [14:0] w_crc15;
  logic [16:0] w_crc17;
  logic [20:0] w_crc21;
  logic [20:0] w_crc_rx_shift_nxt;
  logic [3:0] w_rx_dlc_nxt;
  logic w_frame_active;
  logic w_rx_protected;
  logic w_tx_end_good;
  logic w_rx_end_good;
  logic w_rx_store_end;
  logic w_dom_reached;
  logic w_crc_flag_start;
  logic w_flag_done;
  logic reg_flag_prev;

  // Convert a DLC to the payload length in bytes for Classic and FD frames.
  function automatic logic [6:0] f_dlc_len(
    input logic [3:0] i_dlc,
    input logic i_fd
  );
    f_dlc_len = 7'd0;
    casez ({i_fd, i_dlc})
      5'b?_0???: f_dlc_len = {4'd0, i_dlc[2:0]};
      5'b0_1???: f_dlc_len = 7'(LPARA_CC_MAX_LEN);
      5'b1_1000: f_dlc_len = 7'(LPARA_CC_MAX_LEN);
      5'b1_1001: f_dlc_len = 7'(LPARA_DLC_FD_9);
      5'b1_1010: f_dlc_len = 7'(LPARA_DLC_FD_10);
      5'b1_1011: f_dlc_len = 7'(LPARA_DLC_FD_11);
      5'b1_1100: f_dlc_len = 7'(LPARA_DLC_FD_12);
      5'b1_1101: f_dlc_len = 7'(LPARA_DLC_FD_13);
      5'b1_1110: f_dlc_len = 7'(LPARA_DLC_FD_14);
      5'b1_1111: f_dlc_len = 7'(LPARA_DLC_FD_15);
      default:   f_dlc_len = 7'd0;
    endcase
  endfunction

  // Length of the FD stuff-bit count and CRC sequence that the fixed stuff bits divide, in bits.
  function automatic logic [5:0] f_fd_seq_len(
    input logic [6:0] i_len
  );
    f_fd_seq_len = (i_len > 7'(LPARA_CRC17_MAX_LEN)) ? 6'(LPARA_SBC_BITS + LPARA_CRC21_BITS) :
                                                       6'(LPARA_SBC_BITS + LPARA_CRC17_BITS);
  endfunction

  // REQ-MSG-021: words 2 and 3 and the reserved bits of header word 1 have no function in this
  // module; bit 31 of the reference frame header is not used either.
  assign w_unused_frame_rsv = ^{i_tx_frame_can[127:54], i_tx_frame_can[47:32],
                                i_tt_ref_frame_can[127:54], i_tt_ref_frame_can[47:31]};

  // Map the bundle's fixed word positions to the Tx element headers and payload.
  assign w_tx_header0 = i_tt_ref_frame_valid_can ? i_tt_ref_frame_can[30:0] :
                                                     i_tx_frame_can[30:0];
  // ESI bit of the Tx element (word 0 bit 31, the ESI of the LLC frame); the TT reference message
  // has none.
  assign w_tx_esi = ~i_tt_ref_frame_valid_can & i_tx_frame_can[31];
  // REQ-FUNC-002 (BUG-119): with PARA_CANFD_RTR_EN = 0 the RTR bit of an element is ignored, the
  // element is sent as a data frame
  assign w_tx_rtr_eff = w_tx_header0[29] & (PARA_CANFD_RTR_EN == 32'd1);
  // An FD element is sent in FD format only when the build and the software enable FD
  assign w_tx_fd_eff = w_tx_header1[5] & (PARA_CANFD_FD_EN == 32'd1) & i_cfd_ctrl_fdoe & ~w_tx_rtr_eff;
  // Select the common flags/DLC word; reserved bits in this word are not consumed by BSP.
  assign w_tx_header1 = i_tt_ref_frame_valid_can ? i_tt_ref_frame_can[53:48] :
                                                     i_tx_frame_can[53:48];
  // The fixed word-4 payload offset leaves metadata words 2/3 unused in this frame engine.
  assign w_tx_payload = i_tt_ref_frame_valid_can ?
                        i_tt_ref_frame_can[LPARA_CANFD_FRAME_W-1:128] :
                        i_tx_frame_can[LPARA_CANFD_FRAME_W-1:128];

  // Find an element whose DLC does not fit: more bytes than this build stores, or an FD element
  // that is sent as a Classical frame while FD is disabled (at most DLC 8, BUG-109).
  assign w_tx_dlc_elem = w_tx_header1[3:0];
  assign w_tx_len_elem = f_dlc_len(w_tx_dlc_elem, w_tx_fd_eff);
  assign w_tx_over_fd = w_tx_fd_eff & (w_tx_len_elem > 7'(PARA_CANFD_DATA_MAX));
  assign w_tx_over_cc = w_tx_header1[5] & ~w_tx_fd_eff & (w_tx_dlc_elem > 4'(LPARA_CC_MAX_LEN));

  // Clamp Tx DLC and length to this build's payload capacity; a remote frame has no payload, and a
  // remote frame of an FD element is sent with DLC 0.
  always_comb begin : p_com_tx_len
    w_tx_dlc_cfg = w_tx_dlc_elem;
    w_tx_len_cfg = w_tx_len_elem;
    casez ({(w_tx_rtr_eff & w_tx_header1[5]), w_tx_over_fd, w_tx_over_cc})
      3'b1??:  w_tx_dlc_cfg = 4'd0;
      3'b01?:  w_tx_dlc_cfg = 4'(LPARA_DLC_MAX);
      3'b001:  w_tx_dlc_cfg = 4'(LPARA_CC_MAX_LEN);
      default: w_tx_dlc_cfg = w_tx_dlc_elem;
    endcase
    casez ({w_tx_rtr_eff, w_tx_over_fd, w_tx_over_cc})
      3'b1??:  w_tx_len_cfg = 7'd0;
      3'b01?:  w_tx_len_cfg = 7'(PARA_CANFD_DATA_MAX);
      3'b001:  w_tx_len_cfg = 7'(LPARA_CC_MAX_LEN);
      default: w_tx_len_cfg = w_tx_len_elem;
    endcase
  end

  // Decode received DLC size and derive the active CRC sequence length.
  assign w_rx_dlc_nxt = {reg_rx_dlc[2:0], w_rx_bit};
  // ISO 6.6.11.2: a receiver accepts a recessive RRS bit, so only a Classic frame can be a remote
  // frame
  assign w_rx_len_calc = (reg_rx_rtr & ~reg_frame_fd) ? 7'd0 : f_dlc_len(w_rx_dlc_nxt, reg_frame_fd);
  // CRC length of the current frame: 15 Classic, 17 FD up to 16 bytes, 21 above
  assign w_crc_len = reg_frame_fd ? ((reg_data_len > 7'(LPARA_CRC17_MAX_LEN)) ?
                                     7'(LPARA_CRC21_BITS) : 7'(LPARA_CRC17_BITS)) :
                                    7'(LPARA_CRC15_BITS);
  // Next receive CRC shift value, and the format bit that selects the extended identifier
  assign w_crc_rx_shift_nxt = {reg_rx_crc_shift[19:0], w_rx_bit};
  // A transmitter that loses the arbitration in the IDE bit goes on with the format of the winner
  assign w_frame_xtd = (reg_tx_role & ~w_arb_loss) ? reg_tx_xtd : w_rx_bit;

  // Qualify handshakes, frame starts and the bus sample source.
  // While the TDC checks the echo at the secondary sample point (ESI to CRC of a sent FD frame),
  // the transmitter destuffs and checks the CRC on its own bit; a different level is a TDC error.
  assign w_tx_own_bit = reg_tx_role & i_tdc_active;
  // Bus-off recovery runs after the restart request: the state BUS_OFF counts the occurrences of 11
  // recessive samples for m_canfd_eml (ISO 11898-1 8.1.4.4)
  assign w_bo_recover = (reg_fsm_bsp_current_state == ENUM_ST_BUS_OFF) & ~i_cfd_ctrl_init &
                        i_cdc_ready_can;
  // Bus bit of this sample: loopback reads the own bit with a dominant ACK, TDC the own bit
  assign w_rx_wire_bit = ((i_cfd_ctrl_lbk_int || i_cfd_ctrl_lbk_ext) && reg_tx_role &&
                          (reg_fsm_bsp_current_state == ENUM_ST_ACK)) ? 1'b0 :
                         ((i_cfd_ctrl_lbk_int || w_tx_own_bit) ? reg_tx_bit_sent : i_sample_val);

  // Accept new Tx frames only when the frame engine and downstream CDC can hold one.
  assign w_tx_frame_ready_base = ~reg_tx_buf_valid & ~reg_tx_result_valid &
                                 i_cdc_ready_can & ~i_cfd_ctrl_init & ~i_bus_off;
  // The TT reference message keeps its acceptance at bus idle or integration.
  assign w_tx_frame_ready_common = w_tx_frame_ready_base &
                                   ((reg_fsm_bsp_current_state == ENUM_ST_IDLE) |
                                    (reg_fsm_bsp_current_state == ENUM_ST_INTEG));
  // TT can see this shared-slot readiness only while the common Tx-permission gate is active.
  assign o_tt_ref_frame_ready_can = w_tx_frame_ready_common & i_tx_permit;
  // Give an accepted-at-trigger TT reference frame priority over a simultaneous ordinary CDC frame.
  // TBD-076: an ordinary frame is also taken in the intermission and the suspend time, so that a
  // frame requested during another frame is held when that frame ends (ISO 11898-1:2024 6.6.7.3,
  // 6.6.8).
  assign o_tx_frame_ready_can = w_tx_frame_ready_base & ~i_tt_ref_frame_valid_can &
                                ((reg_fsm_bsp_current_state == ENUM_ST_IDLE) |
                                 (reg_fsm_bsp_current_state == ENUM_ST_INTEG) |
                                 (reg_fsm_bsp_current_state == ENUM_ST_INTERM) |
                                 (reg_fsm_bsp_current_state == ENUM_ST_SUSP));
  // A frame is accepted from the TT reference path or, without one, from the ordinary Tx path
  assign w_tx_accept = (i_tt_ref_frame_valid_can & o_tt_ref_frame_ready_can) |
                       (~i_tt_ref_frame_valid_can & i_tx_frame_valid_can &
                        o_tx_frame_ready_can);
  // Route the single held result to the owner recorded at frame acceptance.
  assign w_tx_result_ready = reg_tx_owner_tt ? i_tt_ref_result_ready_can :
                                                i_tx_result_ready_can;
  // DEC-102: Tx permission gates only a new SOF; the active-frame FSM runs to its terminal result.
  // A stale tagged frame waiting in IDLE yields a no-SOF miss.
  // It cannot start in a later window.
  assign w_window_lost = ~i_tx_permit | (i_tt_window_seq_can != reg_tx_trigger_window_seq);
  assign w_tx_trigger_expire_pending = reg_tx_buf_valid & reg_tx_trigger_valid &
                                       ~reg_tx_role & w_window_lost;
  // A TT reference frame that did not start before the bus left idle (another node's SOF) is
  // dropped with one cancel result to TT; it is not sent late (REQ-TT-021, BUG-305)
  assign w_tt_ref_expire = reg_tx_buf_valid & reg_tx_owner_tt & ~reg_tx_role & ~reg_tx_result_valid &
                           (reg_fsm_bsp_current_state != ENUM_ST_IDLE) &
                           (reg_fsm_bsp_current_state != ENUM_ST_INTEG);
  // Start the held frame at a transmit point of the idle bus when nothing forbids it
  assign w_tx_start = (reg_fsm_bsp_current_state == ENUM_ST_IDLE) &
                      i_tx_point & reg_tx_buf_valid & i_tx_permit &
                      ~w_tx_trigger_expire_pending &
                      (reg_idle_count >= 4'(LPARA_INTERM_BITS)) &
                      ~i_cfd_ctrl_init & i_cdc_ready_can & ~i_bus_off &
                      ~i_cfd_ctrl_mon & ~i_cfd_ctrl_rest & i_timing_cfg_valid &
                      ~reg_tx_result_valid;
  // TBD-076, ISO 11898-1:2024 6.6.7.3 and 6.6.8: a node with a pending frame that samples the SOF
  // of another node at the third intermission bit, or in the first bit of bus idle (the other SOF
  // edge came first and hard-synchronized this node), takes that SOF as its own and transmits its
  // identifier from the next bit, without becoming a receiver. Same start conditions as w_tx_start
  // except the transmit point; not for an error-passive transmitter of the previous frame
  // (6.6.7.4), not for the TT reference message (its start belongs to the TT schedule).
  assign w_tx_join = w_rx_sof_start &
                     ((reg_fsm_bsp_current_state == ENUM_ST_IDLE) |
                      (reg_fsm_bsp_current_state == ENUM_ST_INTERM)) &
                     reg_tx_buf_valid & ~reg_tx_owner_tt & i_tx_permit &
                     ~w_tx_trigger_expire_pending &
                     ~(i_err_passive & reg_tx_role) &
                     ~i_cfd_ctrl_init & i_cdc_ready_can & ~i_bus_off &
                     ~i_cfd_ctrl_mon & ~i_cfd_ctrl_rest & i_timing_cfg_valid &
                     ~reg_tx_result_valid & ~w_tx_start;
  // The transmitted SOF is sampled at its own sample point, or is the joined SOF of another node.
  assign w_tx_sof_sample = (i_sample & reg_tx_role &
                            (reg_fsm_bsp_current_state == ENUM_ST_SOF)) | w_tx_join;
  // BUG-660: Master_Ref_Mark and NTU_Res are the global time at the SOF sample of the reference
  // message (Sync_Mark). The record of m_canfd_tt carries the running time, so the two fields of
  // the held frame are taken again there, with the Disc_Bit that belongs to this time; the other
  // bits keep the values of the accept clock.
  assign w_tt_mark_take = reg_tx_owner_tt & w_tx_sof_sample;
  assign w_tx_payload_mark = {reg_tx_payload[LPARA_PAYLOAD_W-1:LPARA_TT_MARK_LSB + LPARA_TT_MARK_W],
                              i_tt_ref_frame_can[(32'd128 + LPARA_TT_MARK_LSB) +: LPARA_TT_MARK_W],
                              reg_tx_payload[LPARA_TT_MARK_LSB-1:0]};
  // A dominant sample is a SOF in bus idle, in the third intermission bit and in the suspend time
  assign w_rx_sof_start = i_sample & ~w_rx_wire_bit &
                          ((reg_fsm_bsp_current_state == ENUM_ST_IDLE) |
                           ((reg_fsm_bsp_current_state == ENUM_ST_INTERM) &
                            (reg_interm_count == 4'(LPARA_INTERM_LAST))) |
                           (reg_fsm_bsp_current_state == ENUM_ST_SUSP));
  // IDLE is entered only after integration or a complete intermission/suspend: any dominant bit is
  // a SOF (BUG-106), also after an ISO FD frame with a two-bit dominant ACK
  assign w_rx_sof_pre = (reg_fsm_bsp_current_state == ENUM_ST_IDLE) &
                        ~i_rx_sync & ~reg_rx_start_seen;

  // An ISO FD frame uses the stuff-bit count and the fixed stuff bits of the CRC field.
  assign w_iso_fd = reg_frame_fd & ~reg_frame_niso;
  assign w_fixed_slot = w_iso_fd & ((reg_fsm_bsp_current_state == ENUM_ST_FIX_PRE) |
                                    (reg_fsm_bsp_current_state == ENUM_ST_FIX));

  // Mark the states of a frame in which the transmitter compares its bit with the bus.
  always_comb begin : p_com_frame_active
    w_frame_active = 1'b0;
    case (reg_fsm_bsp_current_state)
      ENUM_ST_SOF, ENUM_ST_ID_A, ENUM_ST_RTR1, ENUM_ST_IDE, ENUM_ST_ID_B,
      ENUM_ST_RTR2, ENUM_ST_FDF, ENUM_ST_R0, ENUM_ST_RES, ENUM_ST_BRS,
      ENUM_ST_ESI, ENUM_ST_DLC, ENUM_ST_DATA, ENUM_ST_FIX_PRE, ENUM_ST_SBC, ENUM_ST_FIX,
      ENUM_ST_CRC, ENUM_ST_CRC_DEL, ENUM_ST_ACK, ENUM_ST_ACK_DEL, ENUM_ST_EOF:
        w_frame_active = 1'b1;
      default: w_frame_active = 1'b0;
    endcase
  end

  // Define the dynamic stuffing region of the current format.
  always_comb begin : p_com_dyn_stuf
    w_dyn_stuf_en = 1'b0;
    if (w_iso_fd) begin
      case (reg_fsm_bsp_current_state)
        ENUM_ST_SOF, ENUM_ST_ID_A, ENUM_ST_RTR1, ENUM_ST_IDE, ENUM_ST_ID_B,
        ENUM_ST_RTR2, ENUM_ST_FDF, ENUM_ST_RES, ENUM_ST_BRS, ENUM_ST_ESI,
        ENUM_ST_DLC, ENUM_ST_DATA: w_dyn_stuf_en = 1'b1;
        default: w_dyn_stuf_en = 1'b0;
      endcase
    end else begin
      case (reg_fsm_bsp_current_state)
        // ISO 6.6.13.2: the stuff bit that follows five equal bits at the end of the CRC sequence
        // is part of the stuffed stream, so the stuffer is still active in the first bit after the
        // CRC sequence
        ENUM_ST_SOF, ENUM_ST_ID_A, ENUM_ST_RTR1, ENUM_ST_IDE, ENUM_ST_ID_B,
        ENUM_ST_RTR2, ENUM_ST_FDF, ENUM_ST_R0, ENUM_ST_RES, ENUM_ST_BRS,
        ENUM_ST_ESI, ENUM_ST_DLC, ENUM_ST_DATA, ENUM_ST_CRC, ENUM_ST_CRC_DEL:
          w_dyn_stuf_en = 1'b1;
        default: w_dyn_stuf_en = 1'b0;
      endcase
    end
  end

  // Define the bits that the CRC covers in the current format.
  // The SOF bit is part of the CRC also when it is sampled in the third intermission bit (the
  // repeat of a frame after an error or an overload starts there, TBD-043)
  always_comb begin : p_com_rx_protected
    w_rx_protected = 1'b0;
    if (w_rx_sof_start) begin
      w_rx_protected = 1'b1;
    end else if (w_iso_fd) begin
      case (reg_fsm_bsp_current_state)
        ENUM_ST_SOF, ENUM_ST_ID_A, ENUM_ST_RTR1, ENUM_ST_IDE, ENUM_ST_ID_B,
        ENUM_ST_RTR2, ENUM_ST_FDF, ENUM_ST_RES, ENUM_ST_BRS, ENUM_ST_ESI,
        ENUM_ST_DLC, ENUM_ST_DATA, ENUM_ST_SBC: w_rx_protected = 1'b1;
        default: w_rx_protected = 1'b0;
      endcase
    end else begin
      case (reg_fsm_bsp_current_state)
        ENUM_ST_SOF, ENUM_ST_ID_A, ENUM_ST_RTR1, ENUM_ST_IDE, ENUM_ST_ID_B,
        ENUM_ST_RTR2, ENUM_ST_FDF, ENUM_ST_R0, ENUM_ST_RES, ENUM_ST_BRS,
        ENUM_ST_ESI, ENUM_ST_DLC, ENUM_ST_DATA: w_rx_protected = 1'b1;
        default: w_rx_protected = 1'b0;
      endcase
    end
  end

  // Payload bit position: byte order of the frame, most significant bit of each byte first. The
  // payload is extended to the full range of the position, so that no build indexes outside it.
  assign w_tx_data_pos = {reg_field_idx[8:3], ~reg_field_idx[2:0]};
  assign w_tx_payload_all = LPARA_PAYLOAD_ALL'(reg_tx_payload);

  // Align the CRC of the frame format to the first transmitted bit; bits after it are recessive.
  assign w_tx_crc_vec = !reg_frame_fd ? {w_crc15, 6'h3F} :
                        ((reg_data_len > 7'(LPARA_CRC17_MAX_LEN)) ? w_crc21 : {w_crc17, 4'hF});

  // Restricted operation drives only the ACK bit dominant (ISO 11898-1 6.6.19), monitor mode none
  // A sleeping or restarting node (i_pwr_silent) listens without driving the bus (REQ-PWR-007)
  assign w_tx_mute = i_cfd_ctrl_init | ~i_cdc_ready_can | i_bus_off | i_cfd_ctrl_mon |
                     i_pwr_silent | ~i_timing_cfg_valid |
                     (i_cfd_ctrl_rest & (reg_fsm_bsp_current_state != ENUM_ST_ACK));

  // Select the logical output bit for the current field; a muted node sends recessive bits.
  always_comb begin : p_com_tx_bit
    w_tx_logic_bit = 1'b1;
    if (!w_tx_mute) begin
      case (reg_fsm_bsp_current_state)
        ENUM_ST_IDLE: w_tx_logic_bit = ~w_tx_start;
        ENUM_ST_SOF:  w_tx_logic_bit = 1'b0;
        ENUM_ST_ID_A: begin
          if (reg_field_idx < 10'(LPARA_ID_A_BITS))
            w_tx_logic_bit = reg_tx_id[28 - reg_field_idx];
        end
        ENUM_ST_RTR1: w_tx_logic_bit = reg_tx_xtd ? 1'b1 : reg_tx_rtr;
        ENUM_ST_IDE:  w_tx_logic_bit = reg_tx_xtd;
        ENUM_ST_ID_B: begin
          if (reg_field_idx < 10'(LPARA_ID_B_BITS))
            w_tx_logic_bit = reg_tx_id[17 - reg_field_idx];
        end
        ENUM_ST_RTR2: w_tx_logic_bit = reg_frame_fd ? 1'b0 : reg_tx_rtr;
        ENUM_ST_FDF:  w_tx_logic_bit = reg_frame_fd;
        ENUM_ST_R0:   w_tx_logic_bit = 1'b0;
        ENUM_ST_RES:  w_tx_logic_bit = 1'b0;
        ENUM_ST_BRS:  w_tx_logic_bit = reg_frame_brs;
        // ISO 11898-1:2024 6.6.11.3: recessive when the ESI of the LLC frame is set, else the error
        // state (F-7)
        ENUM_ST_ESI:  w_tx_logic_bit = i_err_passive | reg_tx_esi;
        ENUM_ST_DLC: begin
          if (reg_field_idx < 10'(LPARA_DLC_BITS))
            w_tx_logic_bit = reg_tx_dlc[3 - reg_field_idx];
        end
        ENUM_ST_DATA: begin
          if (reg_field_idx < {reg_data_len, 3'd0})
            w_tx_logic_bit = w_tx_payload_all[w_tx_data_pos];
        end
        ENUM_ST_SBC: begin
          if (reg_field_idx < 10'(LPARA_SBC_BITS))
            w_tx_logic_bit = w_tx_sbc_code[3 - reg_field_idx];
        end
        ENUM_ST_CRC: begin
          if (reg_field_idx < 10'(LPARA_CRC21_BITS))
            w_tx_logic_bit = w_tx_crc_vec[20 - reg_field_idx];
        end
        ENUM_ST_ACK: begin
          if (!reg_tx_role && reg_frame_good && !reg_crc_bad && !i_cfd_ctrl_mon)
            w_tx_logic_bit = 1'b0;
        end
        ENUM_ST_ERR_FLAG: w_tx_logic_bit = reg_err_passive;
        ENUM_ST_OVL:      w_tx_logic_bit = 1'b0;
        default:          w_tx_logic_bit = 1'b1;
      endcase
    end
  end

  // Pack Rx metadata words and the fixed word-4 payload offset. Word 0: ESI, XTD, RTR, identifier.
  // Word 1: FDF bit 21, BRS bit 20, DLC bits 19..16. Word 2: timestamp. Word 3: zero.
  // A Classic frame has no BRS and no ESI; the registers then keep the bits of the last FD frame.
  assign o_rx_frame_can = {reg_rx_payload, 32'd0, reg_rx_timestamp,
                           10'd0, reg_rx_frame_fd, (reg_rx_frame_brs & reg_rx_frame_fd),
                           reg_rx_dlc, 16'd0,
                           (reg_rx_frame_esi & reg_rx_frame_fd), reg_rx_frame_xtd, reg_rx_frame_rtr,
                           reg_rx_id};

  // Drive timing, status, CAN pin and TDC qualification outputs.
  always_comb begin : p_com_outputs
    o_sts_act = 2'd0;
    // Internal loopback keeps the pin recessive; reg_tx_bit_sent is the internal receive source
    o_can_tx = reg_tx_bit_sent | i_cfd_ctrl_lbk_int;
    o_can_tx_nxt = w_tx_bit_nxt;
    o_frame_active = (reg_fsm_bsp_current_state != ENUM_ST_INTEG) &
                     (reg_fsm_bsp_current_state != ENUM_ST_IDLE);
    // BUG-635: the delimiter and the bus-off are not included, they have no upper time limit
    o_frame_busy = ((reg_fsm_bsp_current_state >= ENUM_ST_SOF) &
                    (reg_fsm_bsp_current_state <= ENUM_ST_EOF)) |
                   (reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) |
                   (reg_fsm_bsp_current_state == ENUM_ST_OVL);
    o_bus_idle = (reg_fsm_bsp_current_state == ENUM_ST_IDLE);
    o_cfg_check = i_cfd_ctrl_init;
    // Bus-off recovery is a bus integration period for the BTL (REQ-BTL-010, BUG-102)
    o_bus_integrating = (reg_fsm_bsp_current_state == ENUM_ST_INTEG) | w_bo_recover;
    // ISO 11898-1:2024 7.3.5.1 c): no hard synchronization in the first bit of the intermission
    o_hard_sync_en = (reg_fsm_bsp_current_state == ENUM_ST_INTEG) | w_bo_recover |
                     (reg_fsm_bsp_current_state == ENUM_ST_IDLE) |
                     ((reg_fsm_bsp_current_state == ENUM_ST_INTERM) &
                      (reg_interm_count != 4'd0)) |
                     (reg_fsm_bsp_current_state == ENUM_ST_SUSP);
    o_hs_edl = reg_frame_fd & (reg_fsm_bsp_current_state == ENUM_ST_RES);
    o_tx_dom = ~reg_tx_bit_sent;
    o_no_resync = reg_tx_role & i_data_phase;
    o_rate_data_candidate = (reg_fsm_bsp_current_state == ENUM_ST_BRS);
    o_rate_nom_candidate = (reg_fsm_bsp_current_state == ENUM_ST_CRC_DEL);
    // The CRC delimiter that a TDC transmitter sent is recessive whatever its late echo shows
    o_prev_sample_rec = reg_tx_role & reg_frame_fd & reg_frame_brs & ~reg_frame_niso &
                        i_cfd_ctrl_tdc_ena & (reg_fsm_bsp_current_state == ENUM_ST_CRC_DEL);
    // Activity code of cfd_sts.act: 0 synchronizing, 1 idle, 2 receiving, 3 transmitting.
    w_act_run = ~i_cfd_ctrl_init & i_cdc_ready_can & ~i_bus_off &
                (reg_fsm_bsp_current_state != ENUM_ST_INTEG);
    if (!w_act_run)
      o_sts_act = 2'd0;
    else if (reg_fsm_bsp_current_state == ENUM_ST_IDLE)
      o_sts_act = 2'd1;
    else
      o_sts_act = reg_tx_role ? 2'(LPARA_ACT_TX) : 2'(LPARA_ACT_RX);
    o_sts_init_ack = i_cfd_ctrl_init | ~i_cdc_ready_can |
                     ~i_timing_cfg_valid | i_btl_cfg_fix_event |
                     (reg_fsm_bsp_current_state == ENUM_ST_INTEG);
    o_sts_rfdf = reg_rx_frame_fd;
    // BRS and ESI of the last received FD frame (BUG-113, BUG-647)
    o_sts_rbrs = reg_rx_frame_brs;
    o_sts_resi = reg_rx_frame_esi;
    o_sts_pxe = reg_sts_pxe;
    o_sts_dom_stk = reg_dom_stk;
    // TDC runs only in the transmitter: a receiver does not drive the bus, it has no echo to check
    o_tdc_frame_active = reg_tx_role & reg_frame_fd & reg_frame_brs & ~reg_frame_niso &
                         i_cfd_ctrl_tdc_ena &
                         ((reg_fsm_bsp_current_state == ENUM_ST_ESI) |
                          (reg_fsm_bsp_current_state == ENUM_ST_DLC) |
                          (reg_fsm_bsp_current_state == ENUM_ST_DATA) |
                          (reg_fsm_bsp_current_state == ENUM_ST_FIX_PRE) |
                          (reg_fsm_bsp_current_state == ENUM_ST_SBC) |
                          (reg_fsm_bsp_current_state == ENUM_ST_FIX) |
                          (reg_fsm_bsp_current_state == ENUM_ST_CRC) |
                          (reg_fsm_bsp_current_state == ENUM_ST_CRC_DEL));
    o_tdc_measure_start = i_tx_point &
                         (reg_fsm_bsp_current_state == ENUM_ST_RES) &
                         reg_tx_role & reg_frame_fd & reg_frame_brs & ~reg_frame_niso &
                         i_cfd_ctrl_tdc_ena;

    // Expose only received, destuffed Classical CAN fields to the wake filter.
    o_rx_sof_sample = w_rx_sof_start & ~w_tx_start & ~w_tx_join;
    o_rx_frame_start = o_rx_sof_sample;
    o_rx_frame_abort = ~reg_tx_role & reg_rx_store_en & w_frame_active &
                       w_err_detect;
    o_rx_id_bit_valid = i_sample & w_rx_bit_valid & ~reg_tx_role &
                        ((reg_fsm_bsp_current_state == ENUM_ST_ID_A) |
                         (reg_fsm_bsp_current_state == ENUM_ST_ID_B));
    o_rx_id_bit = w_rx_bit;
    o_rx_id_bit_idx = (reg_fsm_bsp_current_state == ENUM_ST_ID_B) ?
                      5'(10'(LPARA_ID_A_BITS) + reg_field_idx) : 5'(reg_field_idx);
    o_rx_ide_valid = i_sample & w_rx_bit_valid & ~reg_tx_role &
                     (reg_fsm_bsp_current_state == ENUM_ST_IDE);
    o_rx_ide = w_rx_bit;
    // RTR1 is reported only after IDE proves a base frame; RTR2 is the extended-frame RTR.
    o_rx_rtr_valid = i_sample & w_rx_bit_valid & ~reg_tx_role &
                     (((reg_fsm_bsp_current_state == ENUM_ST_IDE) & ~w_rx_bit) |
                      (reg_fsm_bsp_current_state == ENUM_ST_RTR2));
    o_rx_rtr = (reg_fsm_bsp_current_state == ENUM_ST_IDE) ? reg_rx_rtr : w_rx_bit;
    o_rx_fdf_valid = i_sample & w_rx_bit_valid & ~reg_tx_role &
                     (reg_fsm_bsp_current_state == ENUM_ST_FDF);
    o_rx_fdf = w_rx_bit;
    o_rx_dlc_bit_valid = i_sample & w_rx_bit_valid & ~reg_tx_role &
                         (reg_fsm_bsp_current_state == ENUM_ST_DLC);
    o_rx_dlc_bit = w_rx_bit;
    o_rx_dlc_bit_idx = 2'(reg_field_idx);
    o_rx_data_bit_valid = i_sample & w_rx_bit_valid & ~reg_tx_role &
                          ~reg_frame_fd &
                          (reg_fsm_bsp_current_state == ENUM_ST_DATA);
    o_rx_data_bit = w_rx_bit;
    o_rx_data_bit_idx = 6'(reg_field_idx);
    o_rx_crc_delim = i_sample & ~reg_tx_role &
                     (reg_fsm_bsp_current_state == ENUM_ST_CRC_DEL);
    o_rx_crc_ok = reg_frame_good & ~reg_crc_bad & ~reg_err_seen &
                  ~w_err_detect;
    o_rx_stuff_ok = ~reg_err_seen & ~w_rx_stuff_err & ~w_rx_sbc_err;
  end

  // Classify arbitration loss and errors using the current field and sampled bus bit.
  assign w_arb_field = (reg_fsm_bsp_current_state == ENUM_ST_ID_A) |
                       (reg_fsm_bsp_current_state == ENUM_ST_RTR1) |
                       (reg_fsm_bsp_current_state == ENUM_ST_IDE) |
                       (reg_fsm_bsp_current_state == ENUM_ST_ID_B) |
                       (reg_fsm_bsp_current_state == ENUM_ST_RTR2);
  // ISO 6.6.11.2 and 6.6.17.5: the recessive FDF bit of an FD frame loses against the dominant FDF
  // (r0 or r1) bit of a Classic frame with the same identifier
  assign w_arb_bit = w_arb_field | (reg_fsm_bsp_current_state == ENUM_ST_FDF);
  // A recessive arbitration bit that reads dominant loses the arbitration
  assign w_arb_loss = i_sample & reg_tx_role & reg_tx_adv & w_arb_bit &
                      reg_tx_bit_sent & ~w_rx_wire_bit;
  // A received bit or a fixed stuff slot is a field step of the receiver
  assign w_rx_field_step = i_sample &
                           (w_rx_bit_valid | w_fixed_slot);
  // A fixed stuff slot (ISO FD CRC field) is a field step of its own, with no logical bit.
  assign w_tx_field_step = i_sample & (reg_tx_adv | reg_tx_fixed);
  // The node steps as the transmitter until it loses the arbitration
  assign w_frame_step = reg_tx_role && !w_arb_loss ?
                        w_tx_field_step : w_rx_field_step;
  // The last bit of the stuff-bit count starts its check
  assign w_sbc_last = i_sample & (reg_fsm_bsp_current_state == ENUM_ST_SBC) &
                      (reg_field_idx == 10'(LPARA_SBC_LAST)) & w_rx_bit_valid;
  // Last bit of the CRC sequence
  assign w_field_crc_end = (reg_fsm_bsp_current_state == ENUM_ST_CRC) & w_frame_step &
                           (reg_field_idx + 10'd1 == 10'(w_crc_len));
  // A receiver compares the complete sequence with the CRC of the frame format
  assign w_crc_rx_mismatch = i_sample & w_field_crc_end & ~reg_tx_role &
                             ((reg_frame_fd & (reg_data_len > 7'(LPARA_CRC17_MAX_LEN)) &
                               (w_crc_rx_shift_nxt != w_crc21)) |
                              (reg_frame_fd & (reg_data_len <= 7'(LPARA_CRC17_MAX_LEN)) &
                               (w_crc_rx_shift_nxt[16:0] != w_crc17)) |
                              (~reg_frame_fd &
                               (w_crc_rx_shift_nxt[14:0] != w_crc15)));
  // A stuff-count mismatch is an FCRC error (ISO 6.6.21.2 c), handled by the CRC path.
  assign w_stuff_err = i_sample & w_rx_stuff_err;
  // ISO 6.6.11.3: only a receiver treats a recessive res bit as a protocol exception; a transmitter
  // that sent the dominant res bit and reads recessive has a bit error
  assign w_pxe_event = i_sample & (reg_fsm_bsp_current_state == ENUM_ST_RES) & ~reg_tx_role &
                       w_rx_bit_valid & w_rx_bit & ~i_cfd_ctrl_pxd;
  // ISO FD ACK tolerances (ISO 6.6.11.5, 6.6.11.6); not applied to Bosch non-ISO FD.
  assign w_ack_tol_en = reg_frame_fd & ~reg_frame_niso;
  // A transmitter accepts one extra recessive bit (second CRC delimiter) before the ACK slot.
  assign w_crc_del2 = i_sample & reg_tx_role & w_ack_tol_en & ~reg_crc_del2_seen &
                      (reg_fsm_bsp_current_state == ENUM_ST_ACK) & w_rx_wire_bit;
  // A recessive ACK slot is an ACK error of the transmitter
  assign w_ack_err = i_sample & reg_tx_role &
                       (reg_fsm_bsp_current_state == ENUM_ST_ACK) & w_rx_wire_bit &
                       ~w_crc_del2;
  // ISO 6.6.21.2 a): only a recessive bit that is not a stuff bit may be overwritten in the
  // arbitration
  assign w_tx_bit_err = i_sample & reg_tx_role & reg_tx_cmp_en &
                          ~(w_arb_bit & reg_tx_bit_sent & reg_tx_adv) &
                          (reg_fsm_bsp_current_state != ENUM_ST_ACK) &
                          ~((reg_fsm_bsp_current_state == ENUM_ST_ACK_DEL) &
                            w_ack_tol_en & reg_ack_dom_seen) &
                          ~i_tdc_active &
                          (reg_tx_bit_sent != w_rx_wire_bit);

  // Detect recessive bus samples that contradict an active error/overload flag.
  // An overload flag is always dominant (BUG-108, BUG-115). A flag that is not on the bus (sleep,
  // restart, bus monitoring mode) is read internally as sent, ISO 11898-1 6.6.20 (BUG-118, BUG-126).
  // A bus-off node sends nothing either.
  assign w_flag_internal = i_pwr_silent | i_cfd_ctrl_mon | i_bus_off;
  assign w_flag_bit_err = i_sample & ~w_flag_internal &
                          (((reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) & ~reg_err_passive) |
                           (reg_fsm_bsp_current_state == ENUM_ST_OVL)) &
                          w_rx_wire_bit;
  // A bit error of the overload flag is a new error, also after a frame with an error (BUG-644)
  assign w_ovl_bit_err = w_flag_bit_err & (reg_fsm_bsp_current_state == ENUM_ST_OVL);

  // Apply the arbitration stuff-error exception only to its specified wire condition.
  assign w_tx_exception2 = reg_tx_role & w_stuff_err & w_arb_field &
                           reg_tx_bit_sent & ~w_rx_wire_bit;
  // ISO 11898-1:2024 6.6.6, 6.6.21.2 d) (F-8): the error and overload delimiter is a fixed-form
  // field. After the first recessive bit (the end of the superposed flags) the next six bits must
  // be recessive; a dominant one is a form error. Only the last delimiter bit is excepted (dominant
  // there starts an overload frame).
  assign w_del_form_err = i_sample & (reg_fsm_bsp_current_state == ENUM_ST_ERR_DEL) & ~w_rx_wire_bit &
                          (reg_err_del_count != 4'd0) &
                          (reg_err_del_count < 4'(LPARA_ERR_DEL_LAST));
  // A violated fixed stuff bit is a form error (ISO 6.6.13.3.1); it carries no valid destuffed bit.
  // After a CRC error the bits between the CRC delimiter and the error flag are not checked
  // (ISO 11898-1:2024 6.6.21.3.1, BUG-643).
  assign w_form_err = w_del_form_err |
                      (i_sample &
                      ((w_rx_bit_valid &
                        ((((reg_fsm_bsp_current_state == ENUM_ST_CRC_DEL) |
                           ((reg_fsm_bsp_current_state == ENUM_ST_ACK_DEL) & ~reg_crc_bad &
                            ~(w_ack_tol_en & reg_ack_dom_seen))) &
                          ~w_rx_bit) |
                         ((reg_fsm_bsp_current_state == ENUM_ST_EOF) &
                          (reg_field_idx < 10'(LPARA_EOF_LAST)) & ~w_rx_bit) |
                         ((reg_fsm_bsp_current_state == ENUM_ST_RES) &
                          w_rx_bit & i_cfd_ctrl_pxd) |
                         ((reg_fsm_bsp_current_state == ENUM_ST_FDF) &
                          w_rx_bit & ((PARA_CANFD_FD_EN != 32'd1) |
                                       ~i_cfd_ctrl_fdoe)))) |
                       w_rx_fixed_err));
  // Any error starts an error flag at the next bit, also a bit error in the own active error or
  // overload flag (ISO 11898-1:2024 6.6.21.3.1, BUG-645); a protocol exception is not an error
  assign w_err_detect = ~w_pxe_event &
                          (w_stuff_err | w_form_err | w_ack_err |
                           w_tx_bit_err | i_tdc_bit_err | w_flag_bit_err);
  // Only the first error of a frame is captured
  assign w_err_first = w_err_detect & ~reg_err_seen;
  // ISO 11898-1:2024 6.6.21.3.1: an error detected in the data phase returns the bit time to
  // nominal before the error flag; m_canfd_btl applies it to the rest of the bit (F-16)
  // The restart after a wake-up also leaves the data phase of a frame that was only listened to.
  assign o_rate_err_nom = (w_err_detect | i_pwr_reinteg) & i_data_phase;
  // Phase of the bit in which an error is found (BUG-646). m_canfd_btl changes the rate at the sample
  // point itself: the CRC delimiter still belongs to the data phase and the BRS bit to the
  // arbitration phase; a TDC error always belongs to the data phase. The CRC error of a receiver
  // belongs to the phase of its frame (BUG-110).
  assign w_err_phase_data = i_tdc_bit_err |
                            ((w_crc_flag_start |
                              (reg_fsm_bsp_current_state == ENUM_ST_CRC_DEL)) ?
                             (reg_frame_fd & reg_frame_brs) :
                             (i_data_phase & (reg_fsm_bsp_current_state != ENUM_ST_BRS)));
  // The CRC error of a receiver starts its error flag without an error event of the frame engine:
  // Classic after the ACK delimiter (first EOF bit), FD three bit times after the CRC delimiter.
  assign w_crc_flag_start = ~w_err_detect & reg_crc_bad & w_frame_step &
                            (((reg_fsm_bsp_current_state == ENUM_ST_ACK_DEL) & ~reg_frame_fd) |
                             ((reg_fsm_bsp_current_state == ENUM_ST_CRC_WAIT) &
                              (reg_crc_wait_count == 4'(LPARA_CRC_WAIT_LAST))));

  // The error result of a transmission is issued once, after the error delimiter of an error of
  // the frame of this node. The transmitter role stays set after a good frame, so an overload
  // alone must not issue it: the Tx handler would take it for the result of the next frame
  // and send that frame twice.
  assign w_tx_fail_result = w_err_del_done & reg_tx_role & reg_tx_fail_pending &
                            (~reg_tx_result_valid | w_tx_result_ready);

  // INIT (or a clock domain that is not ready) abandons a frame of this node that is on the bus.
  // The Tx handler waits for the result of that frame, so the abandoned frame is reported as an
  // error result (the Tx handler offers the frame again after INIT); without it the buffer would
  // never complete. The abandon waits one cycle while the result register is still held by the CDC
  // endpoint.
  assign w_tx_inflight = reg_tx_role &
                         (((reg_fsm_bsp_current_state >= ENUM_ST_SOF) &
                           (reg_fsm_bsp_current_state <= ENUM_ST_EOF)) |
                          (((reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) |
                            (reg_fsm_bsp_current_state == ENUM_ST_ERR_DEL)) & reg_tx_fail_pending));
  // Wait while the result register is held, then abandon the frame with an error result
  assign w_abandon_wait = (i_cfd_ctrl_init | ~i_cdc_ready_can) & w_tx_inflight & ~w_tx_fail_result &
                          reg_tx_result_valid & ~w_tx_result_ready;
  // The result register is free: report the abandoned frame
  assign w_init_abandon = (i_cfd_ctrl_init | ~i_cdc_ready_can) & w_tx_inflight & ~w_tx_fail_result &
                          (~reg_tx_result_valid | w_tx_result_ready);

  // The six bits of an active error flag or overload flag are counted by time; a passive error flag
  // is complete after six equal bus bits (ISO 6.6.5.2), so a later dominant flag of another node
  // extends it.
  assign w_flag_done = (reg_err_count == 4'(LPARA_FLAG_LAST)) &
                       (~((reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) & reg_err_passive) |
                        (w_rx_wire_bit == reg_flag_prev));

  // Finish the error delimiter after eight consecutive recessive bus samples.
  assign w_err_del_done = (reg_fsm_bsp_current_state == ENUM_ST_ERR_DEL) &
                          i_sample &
                          w_rx_wire_bit & (reg_err_del_count == 4'(LPARA_ERR_DEL_LAST));

  // Accept or store a frame only after its final EOF bit and all checks pass.
  assign w_tx_end_good = (reg_fsm_bsp_current_state == ENUM_ST_EOF) &
                         w_frame_step & (reg_field_idx == 10'(LPARA_EOF_LAST)) &
                         reg_frame_good & ~reg_crc_bad & ~w_err_detect &
                         (~reg_tx_role | reg_ack_seen);
  // A remote frame of a build without remote frames is acknowledged and counted as a successful
  // reception, but not stored (REQ-FUNC-002, BUG-107)
  assign w_rx_ok_good = w_tx_end_good & ~reg_tx_role & reg_rx_store_en;
  // Store a good received frame, except a remote frame of a build without remote frames
  assign w_rx_end_good = w_rx_ok_good &
                         ~(reg_rx_rtr & ~reg_frame_fd & (PARA_CANFD_RTR_EN != 32'd1));
  // Keep the format flags of a received frame, or of the own frame in a loopback mode
  assign w_rx_store_end = w_tx_end_good &
                          ((reg_tx_role & (i_cfd_ctrl_lbk_int | i_cfd_ctrl_lbk_ext)) |
                           (~reg_tx_role & reg_rx_store_en));

  // Request an overload frame while the Rx path is full, at most twice in a row. The request is
  // taken before the transmit point of the first intermission bit, so that the flag starts with
  // this bit (ISO 6.6.21.3.2, BUG-638); the full flag then counts the frame that has just ended.
  // A node whose flag is not on the bus cannot delay the next frame: it makes no request (BUG-649).
  assign w_ovl_req = (reg_fsm_bsp_current_state == ENUM_ST_INTERM) & reg_ovl_win & ~i_tx_point &
                     i_cfd_ctrl_ovl_en & i_rx_frame_full_can & ~w_flag_internal &
                     ~i_cfd_ctrl_rest &
                     (reg_ovl_req_count < 4'(LPARA_OVL_REQ_MAX));

  // Advance the frame engine through fields, intermission and error signaling.
  always_comb begin : p_com_field_nxt
    w_bsp_field_nxt = reg_fsm_bsp_current_state;
    case (reg_fsm_bsp_current_state)
      ENUM_ST_INTEG: begin
        casez ({(i_cfd_ctrl_init | ~i_cdc_ready_can), i_bus_off,
                (i_sample & i_sample_val &
                 (reg_idle_count >= 4'(LPARA_IDLE_BITS - 32'd1)))})
          3'b1??: w_bsp_field_nxt = ENUM_ST_INTEG;
          3'b01?: w_bsp_field_nxt = ENUM_ST_BUS_OFF;
          3'b001: w_bsp_field_nxt = ENUM_ST_IDLE;
          default: begin end
        endcase
      end
      ENUM_ST_IDLE: begin
        casez ({(i_cfd_ctrl_init | ~i_cdc_ready_can), i_bus_off,
                w_tx_start, w_rx_sof_start})
          4'b1???: w_bsp_field_nxt = ENUM_ST_INTEG;
          4'b01??: w_bsp_field_nxt = ENUM_ST_BUS_OFF;
          4'b001?: w_bsp_field_nxt = ENUM_ST_SOF;
          4'b0001: w_bsp_field_nxt = ENUM_ST_ID_A;
          default: begin end
        endcase
      end
      ENUM_ST_SOF: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = ENUM_ST_ID_A;
      end
      ENUM_ST_ID_A: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step && (reg_field_idx == 10'(LPARA_ID_A_LAST)))
          w_bsp_field_nxt = ENUM_ST_RTR1;
      end
      ENUM_ST_RTR1: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = ENUM_ST_IDE;
      end
      ENUM_ST_IDE: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = w_frame_xtd ? ENUM_ST_ID_B : ENUM_ST_FDF;
      end
      ENUM_ST_ID_B: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step && (reg_field_idx == 10'(LPARA_ID_B_LAST)))
          w_bsp_field_nxt = ENUM_ST_RTR2;
      end
      ENUM_ST_RTR2: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = ENUM_ST_FDF;
      end
      ENUM_ST_FDF: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step) begin
          if (w_rx_bit)
            w_bsp_field_nxt = ENUM_ST_RES;
          else if (reg_tx_role ? reg_tx_xtd : reg_rx_xtd)
            w_bsp_field_nxt = ENUM_ST_R0;
          else
            w_bsp_field_nxt = ENUM_ST_DLC;
        end
      end
      ENUM_ST_R0: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = ENUM_ST_DLC;
      end
      ENUM_ST_RES: begin
        casez ({w_pxe_event, w_err_detect, w_frame_step})
          3'b1??: w_bsp_field_nxt = ENUM_ST_INTEG;
          3'b01?: w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
          3'b001: w_bsp_field_nxt = ENUM_ST_BRS;
          default: begin end
        endcase
      end
      ENUM_ST_BRS: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = ENUM_ST_ESI;
      end
      ENUM_ST_ESI: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = ENUM_ST_DLC;
      end
      ENUM_ST_DLC: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step && (reg_field_idx == 10'(LPARA_DLC_LAST))) begin
          // A receiver latches the length at this same step, so it must use the decoded value.
          if ((reg_tx_role ? reg_data_len : w_rx_len_calc) == 7'd0)
            w_bsp_field_nxt = (reg_frame_fd && !reg_frame_niso) ?
                                  ENUM_ST_FIX_PRE : ENUM_ST_CRC;
          else
            w_bsp_field_nxt = ENUM_ST_DATA;
        end
      end
      ENUM_ST_DATA: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step &&
                 (reg_field_idx + 10'd1 == {reg_data_len, 3'd0}))
          w_bsp_field_nxt = (reg_frame_fd && !reg_frame_niso) ?
                                ENUM_ST_FIX_PRE : ENUM_ST_CRC;
      end
      ENUM_ST_FIX_PRE: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = ENUM_ST_SBC;
      end
      ENUM_ST_SBC: begin
        casez ({w_err_detect,
                (w_frame_step & (reg_fd_seq_count[1:0] == 2'b11) &
                 (reg_fd_seq_count + 6'd1 < reg_fd_seq_total)),
                (w_frame_step & (reg_field_idx == 10'(LPARA_SBC_LAST)))})
          3'b1??: w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
          3'b01?: w_bsp_field_nxt = ENUM_ST_FIX;
          3'b001: w_bsp_field_nxt = ENUM_ST_CRC;
          default: begin end
        endcase
      end
      ENUM_ST_FIX: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step)
          w_bsp_field_nxt = (reg_fd_seq_count < 6'(LPARA_SBC_BITS)) ?
                                ENUM_ST_SBC : ENUM_ST_CRC;
      end
      ENUM_ST_CRC: begin
        casez ({w_err_detect,
                (w_frame_step &
                 (reg_field_idx + 10'd1 == 10'(w_crc_len))),
                (w_frame_step & reg_frame_fd & ~reg_frame_niso &
                 (reg_fd_seq_count[1:0] == 2'b11) &
                 (reg_fd_seq_count + 6'd1 < reg_fd_seq_total))})
          3'b1??: w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
          3'b01?: w_bsp_field_nxt = ENUM_ST_CRC_DEL;
          3'b001: w_bsp_field_nxt = ENUM_ST_FIX;
          default: begin end
        endcase
      end
      ENUM_ST_CRC_DEL: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step) begin
          if (reg_crc_bad && reg_frame_fd)
            w_bsp_field_nxt = ENUM_ST_CRC_WAIT;
          else
            w_bsp_field_nxt = ENUM_ST_ACK;
        end
      end
      ENUM_ST_CRC_WAIT: begin
        if (w_frame_step && (reg_crc_wait_count == 4'(LPARA_CRC_WAIT_LAST)))
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
      end
      ENUM_ST_ACK: begin
        if (w_err_detect)
          w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
        else if (w_frame_step && !w_crc_del2)
          w_bsp_field_nxt = ENUM_ST_ACK_DEL;
      end
      ENUM_ST_ACK_DEL: begin
        // ISO 6.6.21.3.1: a Classic frame with a CRC error gets its flag in the first EOF bit
        casez ({w_err_detect, (w_crc_flag_start & ~reg_frame_fd), w_frame_step})
          3'b1??,
          3'b01?: w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
          3'b001: w_bsp_field_nxt = ENUM_ST_EOF;
          default: begin end
        endcase
      end
      ENUM_ST_EOF: begin
        casez ({w_err_detect,
                (w_frame_step & (reg_field_idx == 10'(LPARA_EOF_LAST)))})
          2'b1?: w_bsp_field_nxt = ENUM_ST_ERR_FLAG;
          2'b01: begin
            if (!w_rx_wire_bit)
              w_bsp_field_nxt = ENUM_ST_OVL;
            else
              w_bsp_field_nxt = ENUM_ST_INTERM;
          end
          default: begin end
        endcase
      end
      ENUM_ST_INTERM: begin
        if (w_rx_sof_start) begin
          w_bsp_field_nxt = ENUM_ST_ID_A;
        end else begin
          casez ({(w_frame_step & ~w_rx_wire_bit &
                   (reg_interm_count < 4'(LPARA_INTERM_LAST))),
                  w_ovl_req,
                  (w_frame_step & (reg_interm_count == 4'(LPARA_INTERM_LAST)))})
            3'b1??: w_bsp_field_nxt = ENUM_ST_OVL;
            3'b01?: w_bsp_field_nxt = ENUM_ST_OVL;
            3'b001: w_bsp_field_nxt = (i_err_passive && reg_tx_role) ?
                                          ENUM_ST_SUSP : ENUM_ST_IDLE;
            default: begin end
          endcase
        end
      end
      // ISO 6.6.7.4 and 6.6.8: a dominant bit in the suspend time is a SOF of another node's frame
      ENUM_ST_SUSP: begin
        if (w_rx_sof_start)
          w_bsp_field_nxt = ENUM_ST_ID_A;
        else if (w_frame_step && (reg_suspend_count == 4'(LPARA_SUSP_LAST)))
          w_bsp_field_nxt = ENUM_ST_IDLE;
      end
      ENUM_ST_ERR_FLAG, ENUM_ST_OVL: begin
        if (w_frame_step && w_flag_done)
          w_bsp_field_nxt = ENUM_ST_ERR_DEL;
      end
      ENUM_ST_ERR_DEL: begin
        if (w_err_del_done)
          w_bsp_field_nxt = ENUM_ST_INTERM;
        else if (i_sample && (reg_err_del_count == 4'(LPARA_ERR_DEL_LAST)) && !w_rx_wire_bit)
          w_bsp_field_nxt = ENUM_ST_OVL;
      end
      ENUM_ST_BUS_OFF: begin
        // ISO 11898-1:2024 6.6.7.5: the last occurrence of 11 recessive bits is also the idle
        // condition, so the bus is idle (BUG-648). INIT that comes at the end of the recovery starts
        // a new integration.
        casez ({i_bus_off, (i_cfd_ctrl_init | ~i_cdc_ready_can)})
          2'b1?:   w_bsp_field_nxt = ENUM_ST_BUS_OFF;
          2'b01:   w_bsp_field_nxt = ENUM_ST_INTEG;
          default: w_bsp_field_nxt = ENUM_ST_IDLE;
        endcase
      end
      default: w_bsp_field_nxt = ENUM_ST_INTEG;
    endcase
  end

  // INIT (or a clock domain that is not ready) abandons the frame in progress (a software INIT
  // arrives here only after the frame, BUG-635; a safety stop arrives at once): the node
  // re-integrates after INIT (ISO 6.6.7.5) and must not resume the rest of the frame when INIT is
  // released.
  // A rejected timing tuple keeps the node in integration like INIT (REQ-ERR-005, BUG-117), and the
  // transceiver start-up time after a wake-up does the same (REQ-PWR-006, BUG-652)
  assign w_hold_integ = (i_cfd_ctrl_init | ~i_cdc_ready_can | ~i_timing_cfg_valid | i_pwr_reinteg) &
                        (reg_fsm_bsp_current_state != ENUM_ST_BUS_OFF) & ~w_abandon_wait;
  // Restricted operation sends no error and no overload flag: the condition is a protocol
  // exception, the node sends recessive bits and re-integrates (ISO 11898-1 6.6.17.2, 6.6.19)
  assign w_rest_exc = i_cfd_ctrl_rest & ~w_hold_integ &
                      (w_err_detect | (w_bsp_field_nxt == ENUM_ST_ERR_FLAG) |
                       (w_bsp_field_nxt == ENUM_ST_OVL));

  // Select the next state: the integration conditions first, then an error, then the field order.
  always_comb begin : p_com_fsm_bsp
    w_fsm_bsp_nxt_state = w_bsp_field_nxt;
    if (w_hold_integ || w_rest_exc)
      w_fsm_bsp_nxt_state = ENUM_ST_INTEG;
    else if (w_err_detect)
      w_fsm_bsp_nxt_state = ENUM_ST_ERR_FLAG;
  end

  // Keep the FSM state register isolated for synthesis state extraction.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_fsm_bsp
    if (!i_rst_n_can)
      reg_fsm_bsp_current_state <= ENUM_ST_INTEG;
    else
      reg_fsm_bsp_current_state <= w_fsm_bsp_nxt_state;
  end

  // SM-07: a second state register holds the complement of the next state; every clock the two must
  // be complements of each other. It detects a flip or a stuck bit of either register; it shares
  // the next-state logic with the primary, so a fault in that logic is not detected (as for SM-06).
  generate
    if (PARA_CANFD_SAF_FSM_BUILD == 32'd1) begin : gen_fsm_dup
      logic [4:0] reg_fsm_dup_n;
      // Load the complement of the next state together with the primary register
      always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_fsm_dup
        if (!i_rst_n_can)
          reg_fsm_dup_n <= ~5'(ENUM_ST_INTEG);
        else
          reg_fsm_dup_n <= ~5'(w_fsm_bsp_nxt_state);
      end
      // Report a pair that is not complementary
      assign o_st_cmp_event = ((reg_fsm_dup_n ^ 5'(reg_fsm_bsp_current_state)) != 5'h1F);
    end else begin : gen_no_fsm_dup
      // No duplicate register in this build
      assign o_st_cmp_event = 1'b0;
    end
  endgenerate

  // SM-08: signature of the Tx buffer. In the clock in which a frame is accepted the signature of
  // the values about to be stored is kept; while the buffer holds the frame (from the next clock
  // until it is released) the signature of the stored registers must equal it. One signature unit
  // serves both (its input is switched in the accept clock). A fault in a stored bit between the
  // accept and the release (the whole arbitration and the transmission) is detected. The frame bits
  // are not checked against the bus data (that is the CDC check).
  generate
    if (PARA_CANFD_SAF_E2E_BUILD == 32'd1) begin : gen_e2e_hold
      logic [LPARA_E2E_HOLD_W-1:0] w_e2e_vec_new;
      logic [LPARA_E2E_HOLD_W-1:0] w_e2e_vec_reg;
      logic [LPARA_E2E_HOLD_W-1:0] w_e2e_vec;
      logic [15:0] w_e2e_sig;
      logic [15:0] reg_e2e_ref;
      logic reg_e2e_event;
      // Values that the accept clock stores, in the bit order of the stored vector
      assign w_e2e_vec_new = {w_tx_payload, w_tx_dlc_cfg, w_tx_len_cfg, w_tx_header0[28:0],
                              w_tx_header0[30], w_tx_rtr_eff, w_tx_fd_eff,
                              (w_tx_header1[4] & i_cfd_ctrl_brse)};
      // Stored values of the held frame; in the SOF sample of a reference message with its new mark
      assign w_e2e_vec_reg = {(w_tt_mark_take ? w_tx_payload_mark : reg_tx_payload),
                              reg_tx_dlc, reg_tx_data_len, reg_tx_id,
                              reg_tx_xtd, reg_tx_rtr, reg_tx_fd, reg_tx_brs};
      // The accept clock signs the new values, every other clock the stored ones
      assign w_e2e_vec = w_tx_accept ? w_e2e_vec_new : w_e2e_vec_reg;
      m_canfd_e2e_sig #(
        .PARA_CANFD_E2E_W (LPARA_E2E_HOLD_W)
      ) u_e2e_sig_hold (
        .i_data (w_e2e_vec),
        .o_sig  (w_e2e_sig)
      );
      // Keep the signature of the accepted frame and compare it while the buffer is held
      always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_e2e_hold
        if (!i_rst_n_can) begin
          reg_e2e_ref <= 16'd0;
          reg_e2e_event <= 1'b0;
        end else begin
          if (w_tx_accept | w_tt_mark_take)
            reg_e2e_ref <= w_e2e_sig;
          reg_e2e_event <= reg_tx_buf_valid & ~w_tx_accept & ~w_tt_mark_take &
                           (w_e2e_sig != reg_e2e_ref);
        end
      end
      // Report a changed bit of the held frame
      assign o_e2e_event_can = reg_e2e_event;
    end else begin : gen_no_e2e_hold
      // No signature check in this build
      assign o_e2e_event_can = 1'b0;
    end
  endgenerate

  // A dominant bit in the ACK slot, and the end of an own frame that a loopback mode stores.
  assign w_ack_dom = (reg_fsm_bsp_current_state == ENUM_ST_ACK) & i_sample & ~w_rx_wire_bit;
  assign w_store_own = w_rx_store_end & reg_tx_role;
  // The receive fields start empty at the SOF of every frame, received or own
  assign w_rx_clear = w_rx_sof_start | w_tx_start;

  // Hold the accepted Tx frame, its owner and its trigger tag until the next accept.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_tx_buf
    if (!i_rst_n_can) begin
      reg_tx_owner_tt <= 1'b0;
      reg_tx_trigger_buf <= '0;
      reg_tx_trigger_window_seq <= '0;
      reg_tx_id <= 29'd0;
      reg_tx_xtd <= 1'b0;
      reg_tx_esi <= 1'b0;
      reg_tx_rtr <= 1'b0;
      reg_tx_fd <= 1'b0;
      reg_tx_brs <= 1'b0;
      reg_tx_niso <= 1'b0;
      reg_tx_dlc <= 4'd0;
      reg_tx_data_len <= 7'd0;
      reg_tx_payload <= '0;
    end else begin
      if (w_tx_accept) begin
        reg_tx_owner_tt <= i_tt_ref_frame_valid_can;
        reg_tx_trigger_buf <= i_tx_trigger_tag_valid_can ? i_tx_trigger_buf_can : 6'd0;
        reg_tx_trigger_window_seq <= i_tx_trigger_tag_valid_can ?
                                     i_tx_trigger_window_seq_can : 32'd0;
        reg_tx_id <= w_tx_header0[28:0];
        reg_tx_xtd <= w_tx_header0[30];
        reg_tx_esi <= w_tx_esi;
        reg_tx_rtr <= w_tx_rtr_eff;
        reg_tx_fd <= w_tx_fd_eff;
        reg_tx_brs <= w_tx_header1[4] & i_cfd_ctrl_brse;
        reg_tx_niso <= i_cfd_ctrl_niso & (PARA_CANFD_NISO_EN == 32'd1);
        reg_tx_dlc <= w_tx_dlc_cfg;
        reg_tx_data_len <= w_tx_len_cfg;
        reg_tx_payload <= w_tx_payload;
      end else if (w_tt_mark_take) begin
        reg_tx_payload <= w_tx_payload_mark;
      end
    end
  end

  // Occupy the Tx buffer from the accept to the end of the frame. A lost arbitration, an error,
  // INIT and an expired trigger or TT reference release it too: TXH owns retry arbitration and must
  // explicitly reoffer the retained frame.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_tx_buf_valid
    if (!i_rst_n_can) begin
      reg_tx_buf_valid <= 1'b0;
    end else begin
      if (w_arb_loss || w_init_abandon ||
          (reg_tx_role && ((w_err_detect && w_frame_active) || w_tx_end_good)) ||
          w_tx_trigger_expire_pending || w_tt_ref_expire)
        reg_tx_buf_valid <= 1'b0;
      else if (w_tx_accept)
        reg_tx_buf_valid <= 1'b1;
    end
  end

  // Follow the trigger of the held frame: valid from the accept until the result is taken, started
  // with the SOF, expired when its window ends before the result.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_tx_trigger
    if (!i_rst_n_can) begin
      reg_tx_trigger_valid <= 1'b0;
      reg_tx_trigger_started <= 1'b0;
      reg_tx_trigger_expired <= 1'b0;
    end else begin
      if (w_tx_accept)
        reg_tx_trigger_valid <= i_tx_trigger_tag_valid_can & ~i_tt_ref_frame_valid_can;
      else if (w_res_release)
        reg_tx_trigger_valid <= 1'b0;
      if (w_tx_start || w_tx_join)
        reg_tx_trigger_started <= reg_tx_trigger_valid;
      else if (w_tx_accept || w_res_release)
        reg_tx_trigger_started <= 1'b0;
      if (reg_tx_trigger_valid && reg_tx_trigger_started && w_window_lost)
        reg_tx_trigger_expired <= 1'b1;
      else if (w_tx_start || w_tx_join || w_tx_accept || w_res_release)
        reg_tx_trigger_expired <= 1'b0;
    end
  end

  // Select the role of the node. TBD-076: a node that joins a sampled SOF takes it as its own and
  // becomes the transmitter, so the join wins over the receiver start of the same sample.
  // An error result stays pending from an error of the own frame until it is issued.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_role
    if (!i_rst_n_can) begin
      reg_tx_role <= 1'b0;
      reg_rx_store_en <= 1'b0;
      reg_tx_fail_pending <= 1'b0;
    end else begin
      casez ({(w_tx_trigger_expire_pending | w_init_abandon | w_arb_loss), w_tx_join,
              w_rx_sof_start, w_tx_start})
        4'b1???: reg_tx_role <= 1'b0;
        4'b01??: reg_tx_role <= 1'b1;
        4'b001?: reg_tx_role <= 1'b0;
        4'b0001: reg_tx_role <= 1'b1;
        default: reg_tx_role <= reg_tx_role;
      endcase
      casez ({w_arb_loss, w_tx_join, w_rx_sof_start, w_tx_start})
        4'b1???: reg_rx_store_en <= 1'b1;
        4'b01??: reg_rx_store_en <= 1'b0;
        4'b001?: reg_rx_store_en <= 1'b1;
        4'b0001: reg_rx_store_en <= 1'b0;
        default: reg_rx_store_en <= reg_rx_store_en;
      endcase
      // Only an error inside the own frame fails it: an error in a later overload frame does not
      if (w_err_detect && reg_tx_role && w_frame_active)
        reg_tx_fail_pending <= 1'b1;
      else if (w_init_abandon || w_tx_fail_result || w_tx_join || w_tx_start)
        reg_tx_fail_pending <= 1'b0;
    end
  end

  // Hold the format and length of the current frame: the values of the Tx buffer for a transmitter,
  // the received bits otherwise. The receiver start clears them; a join loads the Tx values.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_frame_format
    if (!i_rst_n_can) begin
      reg_frame_fd <= 1'b0;
      reg_frame_brs <= 1'b0;
      reg_frame_niso <= 1'b0;
      reg_data_len <= 7'd0;
    end else begin
      casez ({(w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_FDF)), w_tx_join,
              w_rx_sof_start, w_tx_start})
        4'b1???: reg_frame_fd <= w_rx_bit & (PARA_CANFD_FD_EN == 32'd1) & i_cfd_ctrl_fdoe;
        4'b01??: reg_frame_fd <= reg_tx_fd;
        4'b001?: reg_frame_fd <= 1'b0;
        4'b0001: reg_frame_fd <= reg_tx_fd;
        default: reg_frame_fd <= reg_frame_fd;
      endcase
      // brse controls only the BRS bit the node sends; a receiver keeps the received bit (BUG-121).
      // A lost arbitration drops the BRS value of the own frame: the winner may be a Classic frame
      casez ({(w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_BRS)), w_tx_join,
              (w_rx_sof_start | w_arb_loss), w_tx_start})
        4'b1???: reg_frame_brs <= reg_tx_role ? reg_tx_brs : w_rx_bit;
        4'b01??: reg_frame_brs <= reg_tx_brs;
        4'b001?: reg_frame_brs <= 1'b0;
        4'b0001: reg_frame_brs <= reg_tx_brs;
        default: reg_frame_brs <= reg_frame_brs;
      endcase
      casez ({(w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_FDF)), w_tx_join,
              w_rx_sof_start, w_tx_start})
        4'b1???: reg_frame_niso <= i_cfd_ctrl_niso & (PARA_CANFD_NISO_EN == 32'd1);
        4'b01??: reg_frame_niso <= reg_tx_niso;
        4'b001?: reg_frame_niso <= i_cfd_ctrl_niso & (PARA_CANFD_NISO_EN == 32'd1);
        4'b0001: reg_frame_niso <= reg_tx_niso;
        default: reg_frame_niso <= reg_frame_niso;
      endcase
      casez ({(w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_DLC) &
               (reg_field_idx == 10'(LPARA_DLC_LAST))), w_tx_join, w_rx_sof_start, w_tx_start})
        4'b1???: reg_data_len <= w_rx_len_calc;
        4'b01??: reg_data_len <= reg_tx_data_len;
        4'b001?: reg_data_len <= 7'd0;
        4'b0001: reg_data_len <= reg_tx_data_len;
        default: reg_data_len <= reg_data_len;
      endcase
    end
  end

  // Parse the received identifier, flags and DLC. In a loopback mode the own frame replaces them at
  // its end, so that the Rx path stores the transmitted values. The start of an own frame clears
  // the fields too: the node can lose the arbitration and store the frame of the winner.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_rx_header
    if (!i_rst_n_can) begin
      reg_rx_id <= 29'd0;
      reg_rx_dlc <= 4'd0;
      reg_rx_xtd <= 1'b0;
      reg_rx_rtr <= 1'b0;
      reg_rx_esi <= 1'b0;
    end else begin
      casez ({w_store_own, (w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_ID_A)),
              (w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_ID_B)), w_rx_clear})
        4'b1???: reg_rx_id <= reg_tx_id;
        4'b01??: reg_rx_id <= {reg_rx_id[27:18], w_rx_bit, reg_rx_id[17:0]};
        4'b001?: reg_rx_id <= {reg_rx_id[28:18], reg_rx_id[16:0], w_rx_bit};
        4'b0001: reg_rx_id <= 29'd0;
        default: reg_rx_id <= reg_rx_id;
      endcase
      casez ({w_store_own, (w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_DLC)),
              w_rx_clear})
        3'b1??:  reg_rx_dlc <= reg_tx_dlc;
        3'b01?:  reg_rx_dlc <= w_rx_dlc_nxt;
        3'b001:  reg_rx_dlc <= 4'd0;
        default: reg_rx_dlc <= reg_rx_dlc;
      endcase
      if (w_frame_step && (reg_fsm_bsp_current_state == ENUM_ST_IDE))
        reg_rx_xtd <= w_rx_bit;
      else if (w_rx_clear)
        reg_rx_xtd <= 1'b0;
      if (w_frame_step && ((reg_fsm_bsp_current_state == ENUM_ST_RTR1) ||
                           (reg_fsm_bsp_current_state == ENUM_ST_RTR2)))
        reg_rx_rtr <= w_rx_bit;
      else if (w_rx_clear)
        reg_rx_rtr <= 1'b0;
      if (w_frame_step && (reg_fsm_bsp_current_state == ENUM_ST_ESI))
        reg_rx_esi <= w_rx_bit;
      else if (w_rx_clear)
        reg_rx_esi <= 1'b0;
    end
  end

  // Shift the received payload into the byte that the field index selects; bytes beyond the payload
  // of this build are not stored. A loopback mode takes the own payload at the end of the frame.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_rx_payload
    if (!i_rst_n_can) begin
      reg_rx_payload <= '0;
    end else begin
      casez ({w_store_own, (w_frame_step & (reg_fsm_bsp_current_state == ENUM_ST_DATA)),
              w_rx_clear})
        3'b1??: reg_rx_payload <= reg_tx_payload;
        3'b01?: begin
          for (int byte_idx = 0; byte_idx < PARA_CANFD_DATA_MAX; byte_idx++) begin
            if (reg_field_idx[9:3] == 7'(byte_idx))
              reg_rx_payload[byte_idx * LPARA_BYTE_BITS +: LPARA_BYTE_BITS] <=
                {reg_rx_payload[byte_idx * LPARA_BYTE_BITS +: LPARA_BYTE_BITS - 32'd1], w_rx_bit};
          end
        end
        3'b001:  reg_rx_payload <= '0;
        default: reg_rx_payload <= reg_rx_payload;
      endcase
    end
  end

  // Take the SOF timestamp of the frame. The SOF of a frame that lost the arbitration was latched
  // as the transmit SOF (REQ-TS-002, BUG-103), as was the SOF of an own frame in a loopback mode.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_rx_timestamp
    if (!i_rst_n_can) begin
      reg_rx_timestamp <= 32'd0;
    end else begin
      if (w_store_own || w_arb_loss)
        reg_rx_timestamp <= i_tx_timestamp_can;
      else if (w_rx_sof_start)
        reg_rx_timestamp <= i_rx_timestamp_can;
    end
  end

  // Shift the received stuff-bit count and CRC sequence; a new frame clears both.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_rx_check
    if (!i_rst_n_can) begin
      reg_rx_sbc <= 3'd0;
      reg_rx_crc_shift <= 20'd0;
    end else begin
      if (w_frame_step && (reg_fsm_bsp_current_state == ENUM_ST_SBC))
        reg_rx_sbc <= {reg_rx_sbc[1:0], w_rx_bit};
      else if (w_rx_sof_start || w_tx_start)
        reg_rx_sbc <= 3'd0;
      if (w_frame_step && (reg_fsm_bsp_current_state == ENUM_ST_CRC))
        reg_rx_crc_shift <= w_crc_rx_shift_nxt[19:0];
      else if (w_rx_sof_start || w_tx_start)
        reg_rx_crc_shift <= 20'd0;
    end
  end

  // Collect the check results of the frame; a new frame clears them. The frame is good from its
  // last CRC bit on, until an error; a CRC or stuff-bit count mismatch marks it bad.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_frame_sts
    if (!i_rst_n_can) begin
      reg_frame_good <= 1'b0;
      reg_crc_bad <= 1'b0;
      reg_err_seen <= 1'b0;
      reg_ack_seen <= 1'b0;
      reg_ack_dom_seen <= 1'b0;
      reg_crc_del2_seen <= 1'b0;
    end else begin
      casez ({(w_err_detect | w_crc_rx_mismatch | w_rx_sbc_err), w_field_crc_end,
              (w_rx_sof_start | w_tx_start)})
        3'b1??:  reg_frame_good <= 1'b0;
        3'b01?:  reg_frame_good <= 1'b1;
        3'b001:  reg_frame_good <= 1'b0;
        default: reg_frame_good <= reg_frame_good;
      endcase
      if (w_crc_rx_mismatch || w_rx_sbc_err)
        reg_crc_bad <= 1'b1;
      else if (w_rx_sof_start || w_tx_start)
        reg_crc_bad <= 1'b0;
      if (w_err_detect || w_crc_flag_start)
        reg_err_seen <= 1'b1;
      else if (w_rx_sof_start || w_tx_start)
        reg_err_seen <= 1'b0;
      if (w_ack_dom && reg_tx_role)
        reg_ack_seen <= 1'b1;
      else if (w_rx_sof_start || w_tx_start)
        reg_ack_seen <= 1'b0;
      if (w_ack_dom)
        reg_ack_dom_seen <= 1'b1;
      else if (w_rx_sof_start || w_tx_start)
        reg_ack_dom_seen <= 1'b0;
      if (w_crc_del2)
        reg_crc_del2_seen <= 1'b1;
      else if (w_rx_sof_start || w_tx_start)
        reg_crc_del2_seen <= 1'b0;
    end
  end

  // The flag type is fixed when the flag starts, also for a CRC error (ISO 8.1.4.3, 6.6.5.2)
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_flag_type
    if (!i_rst_n_can) begin
      reg_err_passive <= 1'b0;
    end else begin
      if (w_err_detect || w_crc_flag_start)
        reg_err_passive <= i_err_passive;
    end
  end

  // Keep the format flags of the last stored frame; reg_rx_frame_esi is the ESI value sent for an
  // own frame (F-7).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_rx_frame_flags
    if (!i_rst_n_can) begin
      reg_rx_frame_fd <= 1'b0;
      reg_rx_frame_brs <= 1'b0;
      reg_rx_frame_xtd <= 1'b0;
      reg_rx_frame_rtr <= 1'b0;
      reg_rx_frame_esi <= 1'b0;
    end else begin
      if (w_rx_store_end) begin
        reg_rx_frame_fd <= reg_frame_fd;
        reg_rx_frame_xtd <= reg_tx_role ? reg_tx_xtd : reg_rx_xtd;
        reg_rx_frame_rtr <= reg_tx_role ? reg_tx_rtr : (reg_rx_rtr & ~reg_frame_fd);
        // Only an FD frame has BRS and ESI: a Classic frame keeps the last values (BUG-647)
        if (reg_frame_fd) begin
          reg_rx_frame_brs <= reg_frame_brs;
          reg_rx_frame_esi <= reg_tx_role ? (i_err_passive | reg_tx_esi) : reg_rx_esi;
        end
      end
    end
  end

  // The window of the overload request closes at the first transmit point of the intermission.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_ovl_win
    if (!i_rst_n_can)
      reg_ovl_win <= 1'b0;
    else if (reg_fsm_bsp_current_state != ENUM_ST_INTERM)
      reg_ovl_win <= 1'b1;
    else if (i_tx_point)
      reg_ovl_win <= 1'b0;
  end

  // Count the overload frames in a row; the count clears in bus idle with room in the Rx path.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_ovl_req
    if (!i_rst_n_can) begin
      reg_ovl_req_count <= 4'd0;
    end else begin
      if ((reg_fsm_bsp_current_state == ENUM_ST_IDLE) && !i_rx_frame_full_can)
        reg_ovl_req_count <= 4'd0;
      else if (w_ovl_req)
        reg_ovl_req_count <= $bits(reg_ovl_req_count)'(reg_ovl_req_count + 4'd1);
    end
  end

  // Count field bits, FD fixed-stuff positions, intermission and error sequence lengths.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_field_count
    if (!i_rst_n_can) begin
      reg_field_idx <= 10'd0;
      reg_fd_seq_count <= 6'd0;
      reg_fd_seq_total <= 6'd0;
      reg_interm_count <= 4'd0;
      reg_err_count <= 4'd0;
      reg_flag_prev <= 1'b1;
      reg_crc_wait_count <= 4'd0;
      reg_suspend_count <= 4'd0;
    end else begin
      casez ({(w_tx_start | w_rx_sof_start), w_err_detect, w_frame_step})
        3'b1??: begin
          reg_field_idx <= 10'd0;
          reg_fd_seq_count <= 6'd0;
          reg_fd_seq_total <= reg_tx_fd ? f_fd_seq_len(reg_tx_data_len) : 6'd0;
          reg_interm_count <= 4'd0;
          reg_err_count <= 4'd0;
          reg_crc_wait_count <= 4'd0;
          reg_suspend_count <= 4'd0;
        end
        3'b01?: begin
          reg_field_idx <= 10'd0;
          reg_err_count <= 4'd0;
        end
        3'b001: begin
          case (reg_fsm_bsp_current_state)
            ENUM_ST_SOF, ENUM_ST_RTR1, ENUM_ST_IDE, ENUM_ST_RTR2, ENUM_ST_FDF,
            ENUM_ST_R0, ENUM_ST_RES, ENUM_ST_BRS, ENUM_ST_ESI, ENUM_ST_FIX_PRE,
            ENUM_ST_CRC_DEL, ENUM_ST_ACK, ENUM_ST_ACK_DEL:
              reg_field_idx <= 10'd0;
            ENUM_ST_FIX: begin
              // A fixed stuff bit inside the CRC field keeps the index of the next CRC bit.
            end
            ENUM_ST_ID_A: begin
              if (reg_field_idx == 10'(LPARA_ID_A_LAST))
                reg_field_idx <= 10'd0;
              else
                reg_field_idx <= $bits(reg_field_idx)'(reg_field_idx + 10'd1);
            end
            ENUM_ST_ID_B: begin
              if (reg_field_idx == 10'(LPARA_ID_B_LAST))
                reg_field_idx <= 10'd0;
              else
                reg_field_idx <= $bits(reg_field_idx)'(reg_field_idx + 10'd1);
            end
            ENUM_ST_DLC: begin
              if (reg_field_idx == 10'(LPARA_DLC_LAST))
                reg_field_idx <= 10'd0;
              else
                reg_field_idx <= $bits(reg_field_idx)'(reg_field_idx + 10'd1);
              if ((reg_field_idx == 10'(LPARA_DLC_LAST)) && w_iso_fd)
                reg_fd_seq_total <= f_fd_seq_len(w_rx_len_calc);
            end
            ENUM_ST_DATA: begin
              if (reg_field_idx + 10'd1 == {reg_data_len, 3'd0})
                reg_field_idx <= 10'd0;
              else
                reg_field_idx <= $bits(reg_field_idx)'(reg_field_idx + 10'd1);
            end
            ENUM_ST_SBC: begin
              if (reg_field_idx == 10'(LPARA_SBC_LAST))
                reg_field_idx <= 10'd0;
              else
                reg_field_idx <= $bits(reg_field_idx)'(reg_field_idx + 10'd1);
              reg_fd_seq_count <= $bits(reg_fd_seq_count)'(reg_fd_seq_count + 6'd1);
            end
            ENUM_ST_CRC: begin
              if (reg_field_idx + 10'd1 == 10'(w_crc_len))
                reg_field_idx <= 10'd0;
              else
                reg_field_idx <= $bits(reg_field_idx)'(reg_field_idx + 10'd1);
              if (w_iso_fd)
                reg_fd_seq_count <= $bits(reg_fd_seq_count)'(reg_fd_seq_count + 6'd1);
            end
            ENUM_ST_EOF: begin
              if (reg_field_idx == 10'(LPARA_EOF_LAST))
                reg_field_idx <= 10'd0;
              else
                reg_field_idx <= $bits(reg_field_idx)'(reg_field_idx + 10'd1);
            end
            ENUM_ST_INTERM: begin
              // An overload frame leaves INTERM: the next intermission counts from 0 (BUG-105)
              if ((reg_interm_count == 4'(LPARA_INTERM_LAST)) || (w_fsm_bsp_nxt_state != ENUM_ST_INTERM))
                reg_interm_count <= 4'd0;
              else
                reg_interm_count <= $bits(reg_interm_count)'(reg_interm_count + 4'd1);
            end
            ENUM_ST_SUSP: begin
              if (reg_suspend_count == 4'(LPARA_SUSP_LAST))
                reg_suspend_count <= 4'd0;
              else
                reg_suspend_count <= $bits(reg_suspend_count)'(reg_suspend_count + 4'd1);
            end
            ENUM_ST_ERR_FLAG, ENUM_ST_OVL: begin
              reg_flag_prev <= w_rx_wire_bit;
              if (w_flag_done)
                reg_err_count <= 4'd0;
              else if ((reg_err_count == 4'(LPARA_FLAG_LAST)) ||
                       ((reg_err_count != 4'd0) && (w_rx_wire_bit != reg_flag_prev) &&
                        (reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) && reg_err_passive))
                // a passive flag restarts its run of equal bits with this bit
                reg_err_count <= 4'd1;
              else
                reg_err_count <= $bits(reg_err_count)'(reg_err_count + 4'd1);
            end
            ENUM_ST_CRC_WAIT:
              reg_crc_wait_count <= $bits(reg_crc_wait_count)'(reg_crc_wait_count + 4'd1);
            default: reg_field_idx <= 10'd0;
          endcase
        end
        default: begin end
      endcase
    end
  end

  // The last flag bit: the delimiter follows.
  assign w_flag_end = ((reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) |
                       (reg_fsm_bsp_current_state == ENUM_ST_OVL)) & w_frame_step & w_flag_done;
  // Sample inside the error or overload delimiter
  assign w_del_sample = (reg_fsm_bsp_current_state == ENUM_ST_ERR_DEL) & i_sample;

  // Count only consecutive recessive samples in the error delimiter. A new delimiter counts from 0
  // (BUG-104); rule 2 follows only an error flag (BUG-114).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_err_del
    if (!i_rst_n_can) begin
      reg_err_del_count <= 4'd0;
      reg_err_del_first_seen <= 1'b0;
      reg_del_after_ovl <= 1'b0;
    end else begin
      if (w_err_detect || w_flag_end || w_tx_start || w_rx_sof_start) begin
        reg_err_del_count <= 4'd0;
        reg_err_del_first_seen <= 1'b0;
      end else if (w_del_sample) begin
        reg_err_del_first_seen <= 1'b1;
        if (!w_rx_wire_bit)
          reg_err_del_count <= 4'd0;
        else if (reg_err_del_count < 4'(LPARA_ERR_DEL_LAST))
          reg_err_del_count <= $bits(reg_err_del_count)'(reg_err_del_count + 4'd1);
      end
      if (w_flag_end && !w_err_detect)
        reg_del_after_ovl <= (reg_fsm_bsp_current_state == ENUM_ST_OVL);
    end
  end

  // Wire bit that the next transmit point puts on the pin; the TDC stores it with the point.
  // A node that is not the transmitter drives only its ACK bit and its error/overload flags.
  assign w_tx_bit_nxt = (reg_tx_role || w_tx_start ||
                          (reg_fsm_bsp_current_state == ENUM_ST_ACK) ||
                          (reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) ||
                          (reg_fsm_bsp_current_state == ENUM_ST_OVL)) ? w_tx_wire_bit : 1'b1;

  // Register the wire bit and comparison context at every BTL transmit point.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_tx_pin
    if (!i_rst_n_can) begin
      reg_tx_bit_sent <= 1'b1;
      reg_tx_adv <= 1'b0;
      reg_tx_fixed <= 1'b0;
      reg_tx_cmp_en <= 1'b0;
    end else if (i_cfd_ctrl_init || !i_cdc_ready_can) begin
      // The transmit point stops in INIT: without this branch a dominant bit that was being sent
      // stays on the pin (TBD-072)
      reg_tx_bit_sent <= 1'b1;
      reg_tx_cmp_en <= 1'b0;
    end else if (i_tx_point) begin
      reg_tx_bit_sent <= w_tx_bit_nxt;
      reg_tx_adv <= w_tx_logical_adv & ~w_tx_dyn_stuff & ~w_tx_fixed_stuff;
      reg_tx_fixed <= w_tx_fixed_stuff;
      // the SOF bit is monitored too (ISO 6.6.21.2 a): the role and the frame activity
      // start with it
      reg_tx_cmp_en <= (reg_tx_role | w_tx_start) & (w_frame_active | w_tx_start) &
                       (reg_fsm_bsp_current_state != ENUM_ST_ACK);
    end
  end

  // Restart the count of 11 recessive samples:
  // Recovery counts from its start; every occurrence of 11 recessive samples starts a new count.
  // A protocol exception restarts the integration.
  // ISO 11898-1:2024 6.6.7.5: the count starts when the bus re-integration starts, so it stays
  // cleared while INIT or the clock domain crossing holds the state INTEG.
  // ISO 11898-1:2024 6.6.7.5, third reset condition: a synchronizing edge restarts the count.
  // The restart after a wake-up clears the count too: its hold can be one clock long (BUG-652).
  assign w_idle_restart = i_pwr_reinteg |
                          (w_bo_recover &
                           (~reg_bo_recover_d |
                            (i_sample & w_rx_wire_bit &
                             (reg_idle_count == 4'(LPARA_IDLE_BITS - 32'd1))))) |
                          w_rest_exc | w_pxe_event |
                          ((reg_fsm_bsp_current_state == ENUM_ST_INTEG) &
                           (i_cfd_ctrl_init | ~i_cdc_ready_can)) |
                          (((reg_fsm_bsp_current_state == ENUM_ST_INTEG) | w_bo_recover) &
                           i_sync_edge);

  // Track integration-idle history and the pre-start synchronizer clear. Status pxe shows a
  // protocol exception (recessive res bit, or an error in restricted operation) until the next
  // frame; it comes from the event itself, not from the format of an earlier frame (BUG-626).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_bus_observe
    if (!i_rst_n_can) begin
      reg_idle_count <= 4'd0;
      reg_bo_recover_d <= 1'b0;
      reg_sts_pxe <= 1'b0;
      reg_rx_start_seen <= 1'b0;
    end else begin
      if (w_idle_restart || (i_sample && !w_rx_wire_bit))
        reg_idle_count <= 4'd0;
      else if ((reg_fsm_bsp_current_state == ENUM_ST_BUS_OFF) &&
               (w_fsm_bsp_nxt_state == ENUM_ST_IDLE))
        // The recovery ends with 11 recessive bits: a transmission may start at once
        reg_idle_count <= 4'(LPARA_IDLE_BITS);
      else if (i_sample && (reg_idle_count < 4'(LPARA_IDLE_BITS)))
        reg_idle_count <= $bits(reg_idle_count)'(reg_idle_count + 4'd1);
      reg_bo_recover_d <= w_bo_recover;
      if (w_rest_exc || w_pxe_event)
        reg_sts_pxe <= 1'b1;
      else if (w_rx_sof_start || w_tx_start)
        reg_sts_pxe <= 1'b0;
      if ((reg_fsm_bsp_current_state == ENUM_ST_IDLE) && !i_rx_sync)
        reg_rx_start_seen <= 1'b1;
      else if (i_rx_sync)
        reg_rx_start_seen <= 1'b0;
    end
  end

  // Count the dominant samples in a row and report a stuck-dominant bus once per run. A limit of 0
  // switches the check off. REQ-ERR-008, HDS 10.8.6: dom_stk clears at the first recessive sample.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_dom_stuck
    if (!i_rst_n_can) begin
      reg_dom_count <= 8'd0;
      reg_dom_event_sent <= 1'b0;
      reg_dom_stk <= 1'b0;
    end else begin
      if ((i_cfd_dom_cfg_dom_lim == 8'd0) || (i_sample && w_rx_wire_bit))
        reg_dom_count <= 8'd0;
      else if (i_sample && (reg_dom_count != 8'hff))
        reg_dom_count <= $bits(reg_dom_count)'(reg_dom_count + 8'd1);
      if ((i_cfd_dom_cfg_dom_lim == 8'd0) || (i_sample && w_rx_wire_bit))
        reg_dom_event_sent <= 1'b0;
      else if (w_dom_reached)
        reg_dom_event_sent <= 1'b1;
      if (i_sample && w_rx_wire_bit)
        reg_dom_stk <= 1'b0;
      else if (w_dom_reached)
        reg_dom_stk <= 1'b1;
    end
  end

  // Clamp the stuck-dominant alert threshold and identify its one-shot event condition.
  // The run exceeds dom_lim (REQ-ERR-008, BUG-122).
  assign w_dom_limit = (i_cfd_dom_cfg_dom_lim < 8'(LPARA_DOM_LIM_MIN)) ?
                       8'(LPARA_DOM_LIM_MIN) : i_cfd_dom_cfg_dom_lim;
  // Report the run once, at the sample that exceeds the limit
  assign w_dom_reached = i_sample & ~w_rx_wire_bit &
                         (i_cfd_dom_cfg_dom_lim != 8'd0) &
                         ~reg_dom_event_sent &
                         (reg_dom_count >= w_dom_limit);

  // The held result is taken in this clock, and the result register can load a new one.
  assign w_res_release = reg_tx_result_valid & w_tx_result_ready;
  assign w_res_free = ~reg_tx_result_valid | w_tx_result_ready;
  assign w_res_good = w_tx_end_good & reg_tx_role & w_res_free;
  // The trigger window ended before the result
  assign w_res_trig_expired = reg_tx_trigger_valid & (reg_tx_trigger_expired | w_window_lost);

  // Hold each terminal result until CDC source acceptance; the last frame event has the priority.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_tx_result
    if (!i_rst_n_can) begin
      reg_tx_result_valid <= 1'b0;
      reg_tx_result_success <= 1'b0;
      reg_tx_result_cancel <= 1'b0;
      reg_tx_result_err <= 1'b0;
      reg_tx_result_arb_lost <= 1'b0;
      reg_tx_result_timestamp <= '0;
      reg_tx_result_trigger_valid <= 1'b0;
      reg_tx_result_trigger_buf <= '0;
      reg_tx_result_trigger_started <= 1'b0;
      reg_tx_result_trigger_expired <= 1'b0;
    end else begin
      casez ({(w_tx_fail_result | w_init_abandon), w_res_good, (w_arb_loss & w_res_free),
              (w_tx_trigger_expire_pending & w_res_free), w_tt_ref_expire, w_res_release})
        6'b1?????: begin
          // Failed or abandoned transmission
          reg_tx_result_valid <= 1'b1;
          reg_tx_result_success <= 1'b0;
          reg_tx_result_cancel <= 1'b0;
          reg_tx_result_err <= 1'b1;
          reg_tx_result_arb_lost <= 1'b0;
          reg_tx_result_timestamp <= i_tx_timestamp_can;
          reg_tx_result_trigger_valid <= reg_tx_trigger_valid & ~reg_tx_owner_tt;
          reg_tx_result_trigger_buf <= reg_tx_trigger_buf;
          reg_tx_result_trigger_started <= reg_tx_trigger_started;
          reg_tx_result_trigger_expired <= w_res_trig_expired;
        end
        6'b01????: begin
          // Successful transmission
          reg_tx_result_valid <= 1'b1;
          reg_tx_result_success <= 1'b1;
          reg_tx_result_cancel <= 1'b0;
          reg_tx_result_err <= 1'b0;
          reg_tx_result_arb_lost <= 1'b0;
          reg_tx_result_timestamp <= i_tx_timestamp_can;
          reg_tx_result_trigger_valid <= reg_tx_trigger_valid & ~reg_tx_owner_tt;
          reg_tx_result_trigger_buf <= reg_tx_trigger_buf;
          reg_tx_result_trigger_started <= reg_tx_trigger_started;
          reg_tx_result_trigger_expired <= w_res_trig_expired;
        end
        6'b001???: begin
          // Lost arbitration; without automatic retransmission it is a cancel
          reg_tx_result_valid <= 1'b1;
          reg_tx_result_success <= 1'b0;
          reg_tx_result_cancel <= i_cfd_ctrl_dar;
          reg_tx_result_err <= 1'b0;
          reg_tx_result_arb_lost <= ~i_cfd_ctrl_dar;
          reg_tx_result_timestamp <= i_tx_timestamp_can;
          reg_tx_result_trigger_valid <= reg_tx_trigger_valid & ~reg_tx_owner_tt;
          reg_tx_result_trigger_buf <= reg_tx_trigger_buf;
          reg_tx_result_trigger_started <= reg_tx_trigger_started;
          reg_tx_result_trigger_expired <= w_res_trig_expired;
        end
        6'b0001??: begin
          // Return a no-start expiry as a trigger result so BUS can set the buffer miss bit.
          reg_tx_result_valid <= 1'b1;
          reg_tx_result_success <= 1'b0;
          reg_tx_result_cancel <= 1'b0;
          reg_tx_result_err <= 1'b0;
          reg_tx_result_arb_lost <= 1'b0;
          reg_tx_result_timestamp <= '0;
          reg_tx_result_trigger_valid <= 1'b1;
          reg_tx_result_trigger_buf <= reg_tx_trigger_buf;
          reg_tx_result_trigger_started <= 1'b0;
          reg_tx_result_trigger_expired <= 1'b1;
        end
        6'b00001?: begin
          // TT reference frame that did not start: one cancel result
          reg_tx_result_valid <= 1'b1;
          reg_tx_result_success <= 1'b0;
          reg_tx_result_cancel <= 1'b1;
          reg_tx_result_err <= 1'b0;
          reg_tx_result_arb_lost <= 1'b0;
          reg_tx_result_timestamp <= '0;
          reg_tx_result_trigger_valid <= 1'b0;
        end
        6'b000001: begin
          // Release the held result only after the CDC source endpoint captures it.
          reg_tx_result_valid <= 1'b0;
          reg_tx_result_success <= 1'b0;
          reg_tx_result_cancel <= 1'b0;
          reg_tx_result_err <= 1'b0;
          reg_tx_result_arb_lost <= 1'b0;
          reg_tx_result_trigger_valid <= 1'b0;
          reg_tx_result_trigger_buf <= '0;
          reg_tx_result_trigger_started <= 1'b0;
          reg_tx_result_trigger_expired <= 1'b0;
        end
        default: reg_tx_result_valid <= reg_tx_result_valid;
      endcase
    end
  end

  // Level read in the wrong bit: with the TDC the level at the secondary sample point (BUG-650)
  assign w_err_rx_level = i_tdc_bit_err ? i_tdc_err_rx : w_rx_wire_bit;

  // Capture the first error of a frame with its phase and code.
  // The CRC error flag of a receiver is captured as code 6, in dlec for an FD frame with BRS
  // (BUG-110)
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_err_capture
    if (!i_rst_n_can) begin
      reg_err_start <= 1'b0;
      reg_err_phase_data <= 1'b0;
      reg_err_code <= 3'd0;
    end else begin
      reg_err_start <= w_err_first | w_del_form_err | w_ovl_bit_err |
                       (w_crc_flag_start & ~reg_err_seen);
      if (w_err_first || w_del_form_err || w_ovl_bit_err ||
          (w_crc_flag_start && !reg_err_seen)) begin
        reg_err_phase_data <= w_err_phase_data;
        // A node that reads back another level than it sent reports the bit error, not the form error
        // of the same bit (BUG-642). Read recessive = bit0 error (5), read dominant = bit1 error (4)
        casez ({w_stuff_err, (w_tx_bit_err | i_tdc_bit_err | w_flag_bit_err), w_form_err, w_ack_err})
          4'b1???: reg_err_code <= 3'b001;
          4'b01??: reg_err_code <= w_err_rx_level ? 3'b101 : 3'b100;
          4'b001?: reg_err_code <= 3'b010;
          4'b0001: reg_err_code <= 3'b011;
          default: reg_err_code <= 3'b110;
        endcase
      end
    end
  end

  // A form error in the delimiter starts a new error flag: a transmitter counts it (ISO 8.1.4 b))
  // although an error of this frame was already seen. An error-passive transmitter counts an ACK
  // error only after its flag, when it saw a dominant bit during the flag.
  assign w_psv_ack_set = (w_err_first | w_del_form_err) & reg_tx_role & i_err_passive & w_ack_err;
  assign w_psv_ack_flag = reg_tx_passive_ack_pending & i_sample &
                          (reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG);
  // Count a transmit error at once, or at the end of the passive flag of an ACK error
  assign w_tx_err_cnt_ev = ((w_err_first | w_del_form_err) & reg_tx_role & ~w_flag_bit_err &
                            ~(i_err_passive & w_ack_err) & ~w_tx_exception2) |
                           (w_psv_ack_flag & w_flag_done &
                            (reg_tx_passive_ack_dom_seen | ~w_rx_wire_bit));

  // Keep the ACK error of an error-passive transmitter until the end of its error flag. When the
  // flag was abandoned (INIT, restricted operation) there is no decision (BUG-116).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_passive_ack
    if (!i_rst_n_can) begin
      reg_tx_passive_ack_pending <= 1'b0;
      reg_tx_passive_ack_dom_seen <= 1'b0;
    end else begin
      casez ({(w_psv_ack_flag & w_flag_done), (w_psv_ack_flag & ~w_rx_wire_bit),
              (reg_tx_passive_ack_pending & (w_fsm_bsp_nxt_state != ENUM_ST_ERR_FLAG) &
               (w_fsm_bsp_nxt_state != ENUM_ST_ERR_DEL)), w_psv_ack_set})
        4'b1???: begin
          reg_tx_passive_ack_pending <= 1'b0;
          reg_tx_passive_ack_dom_seen <= 1'b0;
        end
        4'b01??: begin
          reg_tx_passive_ack_dom_seen <= 1'b1;
        end
        4'b001?: begin
          reg_tx_passive_ack_pending <= 1'b0;
          reg_tx_passive_ack_dom_seen <= 1'b0;
        end
        4'b0001: begin
          reg_tx_passive_ack_pending <= 1'b1;
          reg_tx_passive_ack_dom_seen <= 1'b0;
        end
        default: begin
          reg_tx_passive_ack_pending <= reg_tx_passive_ack_pending;
          reg_tx_passive_ack_dom_seen <= reg_tx_passive_ack_dom_seen;
        end
      endcase
    end
  end

  // The own frame is delivered to the Rx path in the loopback modes.
  assign w_lbk_store = w_tx_end_good & reg_tx_role & (i_cfd_ctrl_lbk_int | i_cfd_ctrl_lbk_ext);
  // Dominant sample in the delimiter (HDS 10.8.3): rule 6 applies after every active flag
  // (BUG-641), rule 2 only after an error flag (BUG-114).
  assign w_del_dom = w_del_sample & ~w_rx_wire_bit;

  // Emit one-cycle EML/IRQ events.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_events
    if (!i_rst_n_can) begin
      reg_rx_frame_valid_can <= 1'b0;
      reg_evt_rx_success <= 1'b0;
      reg_evt_tx_success <= 1'b0;
      reg_evt_rx_err <= 1'b0;
      reg_evt_tx_err_count <= 1'b0;
      reg_evt_rx_dom_after_flag <= 1'b0;
      reg_evt_tx_bit_err_flag <= 1'b0;
      reg_evt_rx_bit_err_flag <= 1'b0;
      reg_evt_tx_dom_seq8 <= 1'b0;
      reg_evt_rx_dom_seq8 <= 1'b0;
      reg_evt_idle11 <= 1'b0;
      reg_evt_crc_err <= 1'b0;
      reg_evt_stuff_err <= 1'b0;
      reg_evt_form_err <= 1'b0;
      reg_evt_ack_err <= 1'b0;
      reg_evt_pxe <= 1'b0;
      reg_evt_dom_to <= 1'b0;
    end else begin
      // A silent node (sleep, restart) delivers no frame to the Rx path; its error counter still
      // follows the good frames (HDS 10.8.3 rule 8, BUG-651)
      reg_rx_frame_valid_can <= (w_rx_end_good & ~i_pwr_silent) | w_lbk_store;
      reg_evt_rx_success <= w_rx_ok_good | w_lbk_store;
      reg_evt_tx_success <= w_res_good;
      // The CRC error counts once, when it starts the error flag; an error that comes first counts
      // by itself (ISO 11898-1 8.1.4.2 a). A bit error in the own flag counts only by rule 5.
      reg_evt_rx_err <= ~reg_tx_role & ((w_err_detect & ~w_flag_bit_err) | w_crc_flag_start);
      reg_evt_tx_err_count <= w_tx_err_cnt_ev;
      reg_evt_rx_dom_after_flag <= w_del_dom & ~reg_del_after_ovl & ~reg_err_del_first_seen &
                                   ~reg_tx_role;
      reg_evt_tx_bit_err_flag <= w_flag_bit_err & reg_tx_role;
      reg_evt_rx_bit_err_flag <= w_flag_bit_err & ~reg_tx_role;
      reg_evt_tx_dom_seq8 <= w_del_dom & (reg_del_dom_count == 3'(LPARA_DOM_SEQ_LAST)) &
                             reg_tx_role;
      reg_evt_rx_dom_seq8 <= w_del_dom & (reg_del_dom_count == 3'(LPARA_DOM_SEQ_LAST)) &
                             ~reg_tx_role;
      reg_evt_idle11 <= ((reg_fsm_bsp_current_state == ENUM_ST_INTEG) | w_bo_recover) &
                        i_sample & i_sample_val &
                        (reg_idle_count == 4'(LPARA_IDLE_BITS - 32'd1));
      reg_evt_crc_err <= w_crc_rx_mismatch | w_rx_sbc_err;
      reg_evt_stuff_err <= w_err_detect & w_stuff_err;
      reg_evt_form_err <= w_err_detect & w_form_err;
      reg_evt_ack_err <= w_err_detect & w_ack_err;
      reg_evt_pxe <= w_pxe_event;
      reg_evt_dom_to <= w_dom_reached;
    end
  end

  // Count the dominant samples in a row after an active flag, modulo 8; the count restarts in every
  // delimiter (BUG-125).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_del_dom
    if (!i_rst_n_can) begin
      reg_del_dom_count <= 3'd0;
    end else begin
      if ((reg_fsm_bsp_current_state != ENUM_ST_ERR_DEL) ||
          (i_sample && w_rx_wire_bit))
        reg_del_dom_count <= 3'd0;
      else if (w_del_dom)
        reg_del_dom_count <= $bits(reg_del_dom_count)'(reg_del_dom_count + 3'd1);
    end
  end

  // Drive the registered error capture and events to the outputs.
  assign o_err_code = reg_err_code;
  assign o_err_phase_data = reg_err_phase_data;
  assign o_err_start = reg_err_start;
  // One interrupt pulse per error, in the phase where it started.
  assign o_evt_err_arb = reg_err_start & ~reg_err_phase_data;
  assign o_evt_err_dat = reg_err_start & reg_err_phase_data;
  assign o_evt_ack_err = reg_evt_ack_err;
  assign o_evt_crc_err = reg_evt_crc_err;
  assign o_evt_dom_to = reg_evt_dom_to;
  assign o_evt_form_err = reg_evt_form_err;
  assign o_evt_idle11 = reg_evt_idle11;
  assign o_evt_pxe = reg_evt_pxe;
  assign o_evt_rx_bit_err_flag = reg_evt_rx_bit_err_flag;
  assign o_evt_rx_dom_after_flag = reg_evt_rx_dom_after_flag;
  assign o_evt_rx_dom_seq8 = reg_evt_rx_dom_seq8;
  assign o_evt_rx_err = reg_evt_rx_err;
  assign o_evt_rx_success = reg_evt_rx_success;
  assign o_evt_stuff_err = reg_evt_stuff_err;
  assign o_evt_tx_bit_err_flag = reg_evt_tx_bit_err_flag;
  assign o_evt_tx_dom_seq8 = reg_evt_tx_dom_seq8;
  assign o_evt_tx_err_count = reg_evt_tx_err_count;
  assign o_evt_tx_success = reg_evt_tx_success;
  assign o_rx_frame_valid_can = reg_rx_frame_valid_can;
  // Route each held result only to the owner that supplied the accepted frame.
  assign o_tx_result_cancel = reg_tx_result_cancel & ~reg_tx_owner_tt;
  assign o_tx_result_err = reg_tx_result_err & ~reg_tx_owner_tt;
  assign o_tx_result_arb_lost = reg_tx_result_arb_lost & ~reg_tx_owner_tt;
  assign o_tx_result_success = reg_tx_result_success & ~reg_tx_owner_tt;
  assign o_tx_result_valid = reg_tx_result_valid & ~reg_tx_owner_tt;
  assign o_tx_result_timestamp = reg_tx_result_timestamp;
  assign o_tx_result_trigger_valid = reg_tx_result_trigger_valid & ~reg_tx_owner_tt;
  assign o_tx_result_trigger_buf = reg_tx_result_trigger_buf;
  assign o_tx_result_trigger_started = reg_tx_result_trigger_started & ~reg_tx_owner_tt;
  assign o_tx_result_trigger_expired = reg_tx_result_trigger_expired & ~reg_tx_owner_tt;
  assign o_tt_ref_result_cancel = reg_tx_result_cancel & reg_tx_owner_tt;
  assign o_tt_ref_result_err = reg_tx_result_err & reg_tx_owner_tt;
  assign o_tt_ref_result_arb_lost = reg_tx_result_arb_lost & reg_tx_owner_tt;
  assign o_tt_ref_result_success = reg_tx_result_success & reg_tx_owner_tt;
  assign o_tt_ref_result_valid = reg_tx_result_valid & reg_tx_owner_tt;
  assign o_tt_ref_result_timestamp = reg_tx_result_timestamp;
  // Report the SOF sample of the own frame
  assign o_tx_sof_sample = w_tx_sof_sample;
  // TTCAN captures one common Sync_Mark for locally transmitted and received SOFs.
  assign o_sof_sample_can = w_tx_sof_sample | w_rx_sof_start;

  // Seed CRC and stuffer state before a new Tx frame or synchronized receive SOF.
  // Between frames (error flag, delimiter, overload, intermission) no frame is decoded: the CRC,
  // the run counter and the FD stuff-bit counter are cleared, except in the cycle of a SOF sample,
  // whose bit must reach them. The SOF of a frame after an error or an overload arrives without
  // w_rx_sof_pre, and the receiver would keep the values of the aborted frame (TBD-043).
  assign w_frame_gap = ((reg_fsm_bsp_current_state == ENUM_ST_INTERM) |
                        (reg_fsm_bsp_current_state == ENUM_ST_SUSP) |
                        (reg_fsm_bsp_current_state == ENUM_ST_ERR_FLAG) |
                        (reg_fsm_bsp_current_state == ENUM_ST_ERR_DEL) |
                        (reg_fsm_bsp_current_state == ENUM_ST_OVL)) & ~w_rx_sof_start;
  // The CRC starts from its seed at each of these conditions
  assign w_crc_init = w_tx_start | w_rx_sof_pre | w_frame_gap;

  // Submodule instances
  m_canfd_stuf u_canfd_stuf (
    .i_clk_can        (i_clk_can),
    .i_rst_n_can      (i_rst_n_can),
    .i_stuf_clear     (w_tx_start | (w_rx_sof_pre & ~reg_rx_start_seen) | w_frame_gap),
    .i_tx_seed_sof    (w_tx_join),
    .i_dyn_stuf_en    (w_dyn_stuf_en | w_rx_sof_start),
    // The format of the frame is known only at its FDF bit: up to there the stuff bits are counted
    // for every frame, because a Classic transmitter can lose the arbitration to an FD frame
    .i_iso_fd         ((reg_frame_fd & ~reg_frame_niso) | w_arb_bit |
                       (~reg_tx_role & reg_rx_store_en) | w_rx_sof_start),
    .i_tx_fixed_slot  (w_fixed_slot),
    .i_rx_fixed_slot  (w_fixed_slot),
    .i_tx_point       (i_tx_point),
    .i_tx_logical_bit (w_tx_logic_bit),
    .o_tx_bit         (w_tx_wire_bit),
    .o_tx_logical_adv (w_tx_logical_adv),
    .o_tx_dyn_stuff   (w_tx_dyn_stuff),
    .o_tx_fixed_stuff (w_tx_fixed_stuff),
    .o_tx_sbc_code    (w_tx_sbc_code),
    .i_rx_sample      (i_sample),
    .i_rx_wire_bit    (w_rx_wire_bit),
    .o_rx_bit         (w_rx_bit),
    .o_rx_bit_valid   (w_rx_bit_valid),
    .o_rx_dyn_stuff   (w_rx_dyn_stuff),
    .o_rx_stuff_err   (w_rx_stuff_err),
    .o_rx_fixed_err   (w_rx_fixed_err),
    .i_rx_sbc_valid   (w_sbc_last),
    .i_rx_sbc_code    ({reg_rx_sbc[2:0], w_rx_bit}),
    .o_rx_sbc_err     (w_rx_sbc_err)
  );
  m_canfd_crc u_canfd_crc (
    .i_clk_can      (i_clk_can),
    .i_rst_n_can    (i_rst_n_can),
    .i_crc_init     (w_crc_init),
    .i_crc_cc_valid (i_sample & w_rx_protected & w_rx_bit_valid),
    .i_crc_fd_valid (i_sample & w_rx_protected &
                     (w_rx_bit_valid | w_rx_dyn_stuff)),
    .i_crc_bit      (w_rx_dyn_stuff ? w_rx_wire_bit : w_rx_bit),
    .o_crc15        (w_crc15),
    .o_crc17        (w_crc17),
    .o_crc21        (w_crc21)
  );

endmodule


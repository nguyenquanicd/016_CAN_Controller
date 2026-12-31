/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-10
 * Description  : Services Tx-buffer requests, fetches valid elements from Message RAM,
 *                submits frame records to the CAN-domain CDC, and records terminal results.
 * HDS           : REQ-MSG-001, REQ-MSG-006..010, REQ-MSG-016, REQ-MSG-020..021,
 *                 REQ-TT-006/009; CDC-006/013/016/017, DEC-027..030, DEC-063, DEC-069,
 *                 DEC-022, DEC-073, DEC-086, DEC-089, DEC-091, DEC-101..103, DEC-125, DEC-141
 *                 DEC-162
 */
`timescale 1ns/1ps

module m_canfd_txh #(
  // Parameter Description: maximum payload size carried by the Tx frame bundle.
  // Parameter values: 8, 12, 16, 20, 24, 32, 48, or 64; default is 64.
  // Parameter unit: byte
  parameter logic [31:0] PARA_CANFD_DATA_MAX = 32'd64,
  // Parameter Description: maximum number of Tx buffers implemented in this build.
  // Parameter values: 1 through 32; default is 32.
  // Parameter unit: buffer
  parameter logic [31:0] PARA_CANFD_TXBUF_MAX = 32'd32,
  // Parameter Description: maximum number of Tx event FIFO elements implemented.
  // Parameter values: 1 through 32; default is 32.
  // Parameter unit: element
  parameter logic [31:0] PARA_CANFD_TXE_MAX = 32'd32,
  // Parameter Description: external Message-RAM word-address width.
  // Parameter values: 8 through 14; default is 14.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CANFD_MRAM_AW = 32'd14,
  // Parameter Description: include Tx-event element writes.
  // Parameter values: 0 = disabled, 1 = enabled; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TXEVT_EN = 32'd1,
  // Parameter Description: include trigger-transmit confirmation handling.
  // Parameter values: 0 = disabled, 1 = enabled; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TRTX_EN = 32'd1,
  // Parameter Description: transmit a remote frame for an element with RTR = 1; without it the RTR
  // bit is ignored and the data of the element is sent (REQ-FUNC-002).
  // Parameter values: 0 = disabled, 1 = enabled; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_RTR_EN = 32'd1,
  // Parameter Description: build the parity of each Tx key cache entry (SM-12, TBD-060,
  // REQ-SAFE-008).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_TXC_BUILD = 32'd0,
  // Parameter Description: normal arbitration pipeline boundaries before address checks.
  // Parameter values: 0, 1, 2; default is 0; changes restart speculative selection.
  // Parameter unit: BUS clock cycle
  parameter logic [31:0] PARA_CANFD_TXH_PIPE_STAGES = 32'd0,
  localparam logic [31:0] LPARA_WORD_W = 32'd32,
  localparam logic [31:0] LPARA_BYTES_8 = 32'd8,
  localparam logic [31:0] LPARA_BYTES_12 = 32'd12,
  localparam logic [31:0] LPARA_BYTES_16 = 32'd16,
  localparam logic [31:0] LPARA_BYTES_20 = 32'd20,
  localparam logic [31:0] LPARA_BYTES_24 = 32'd24,
  localparam logic [31:0] LPARA_BYTES_32 = 32'd32,
  localparam logic [31:0] LPARA_BYTES_48 = 32'd48,
  localparam logic [31:0] LPARA_BYTES_64 = 32'd64,
  localparam logic [31:0] LPARA_BYTE_SHIFT = 32'd2,
  localparam logic [31:0] LPARA_BYTE_ROUND = 32'd3,
  localparam logic [31:0] LPARA_TXB_HDR_WORDS = 32'd2,
  localparam logic [31:0] LPARA_TXB_WORDS_8 = 32'd4,
  localparam logic [31:0] LPARA_TXB_WORDS_12 = 32'd5,
  localparam logic [31:0] LPARA_TXB_WORDS_16 = 32'd6,
  localparam logic [31:0] LPARA_TXB_WORDS_20 = 32'd7,
  localparam logic [31:0] LPARA_TXB_WORDS_24 = 32'd8,
  localparam logic [31:0] LPARA_TXB_WORDS_32 = 32'd10,
  localparam logic [31:0] LPARA_TXB_WORDS_48 = 32'd14,
  localparam logic [31:0] LPARA_TXB_WORDS_64 = 32'd18,
  localparam logic [31:0] LPARA_EVT_WORDS = 32'd3,
  localparam logic [31:0] LPARA_EVT_TS_OFFSET = 32'd2,
  localparam logic [31:0] LPARA_RETRY_CODE3 = 32'd2,
  localparam logic [31:0] LPARA_RETRY_CODE4 = 32'd3,
  localparam logic [31:0] LPARA_RETRY_CODE5 = 32'd7,
  localparam logic [31:0] LPARA_RETRY_CODE6 = 32'd15,
  localparam logic [31:0] LPARA_KEY_W = 32'd35,
  localparam logic [31:0] LPARA_TTB_NUM = 32'd32,
  localparam logic [31:0] LPARA_TXBUF_LIMIT = 32'd32,
  localparam logic [31:0] LPARA_TXE_LIMIT = 32'd32,
  localparam logic [31:0] LPARA_PIPE_LIMIT = 32'd2,
  localparam logic [31:0] LPARA_DIV_STEP_MSB = 32'd5,
  localparam logic [31:0] LPARA_FRAME_DATA_LSB = 32'd128,
  localparam logic [31:0] LPARA_SIG_W = 32'd168 + 32'd3 * PARA_CANFD_TXBUF_MAX,
  localparam logic [31:0] LPARA_FRAME_WORDS = 32'd4 + PARA_CANFD_DATA_MAX / 32'd4,
  localparam logic [31:0] LPARA_FRAME_W = LPARA_FRAME_WORDS * 32'd32,
  // BUG-206: request bits of the existing buffers
  localparam logic [31:0] LPARA_TXBUF_MASK = (PARA_CANFD_TXBUF_MAX >= 32'd32) ? 32'hFFFF_FFFF :
                                             ((32'd1 << PARA_CANFD_TXBUF_MAX) - 32'd1),
  localparam logic [31:0] LPARA_TXBUF_IDX_W = (PARA_CANFD_TXBUF_MAX <= 32'd2) ?
                                              32'd1 : $clog2(PARA_CANFD_TXBUF_MAX),
  localparam logic [31:0] LPARA_STATE_IDLE = 32'd0,
  localparam logic [31:0] LPARA_STATE_CACHE_W0_REQ = 32'd1,
  localparam logic [31:0] LPARA_STATE_CACHE_W0_WAIT = 32'd2,
  localparam logic [31:0] LPARA_STATE_CACHE_W1_REQ = 32'd3,
  localparam logic [31:0] LPARA_STATE_CACHE_W1_WAIT = 32'd4,
  localparam logic [31:0] LPARA_STATE_FETCH_REQ = 32'd5,
  localparam logic [31:0] LPARA_STATE_FETCH_WAIT = 32'd6,
  localparam logic [31:0] LPARA_STATE_SEND = 32'd7,
  localparam logic [31:0] LPARA_STATE_RESULT = 32'd8,
  localparam logic [31:0] LPARA_STATE_EVT_W0_REQ = 32'd9,
  localparam logic [31:0] LPARA_STATE_EVT_W0_WAIT = 32'd10,
  localparam logic [31:0] LPARA_STATE_EVT_W1_REQ = 32'd11,
  localparam logic [31:0] LPARA_STATE_EVT_W1_WAIT = 32'd12,
  localparam logic [31:0] LPARA_STATE_EVT_W2_REQ = 32'd13,
  localparam logic [31:0] LPARA_STATE_EVT_W2_WAIT = 32'd14
) (
  // BUS clock, reset, readiness and coordinated soft reset
  input  wire                      i_clk_bus,
  input  wire                      i_rst_n_bus,
  input  wire                      i_cdc_ready_bus,
  input  wire                      i_srst_req_bus,
  input  wire                      i_srst_busy_bus,

  // Tx element and event FIFO section configuration
  input  wire  [2:0]               i_cfd_esz_txb_dsz,
  input  wire                      i_cfd_txb_cfg_qmode,
  input  wire  [5:0]               i_cfd_txb_cfg_fifo_num,
  input  wire  [5:0]               i_cfd_txb_cfg_ded_num,
  input  wire  [15:0]              i_cfd_txb_cfg_start,
  input  wire                      i_cfd_txe_cfg_mm16,
  input  wire  [5:0]               i_cfd_txe_cfg_wm,
  input  wire  [5:0]               i_cfd_txe_cfg_num,
  input  wire  [15:0]              i_cfd_txe_cfg_start,

  // Software Tx commands, current status and interrupt enables
  input  wire  [31:0]              i_cfd_txb_req_req,
  input  wire  [31:0]              i_cfd_ttb_per_per,
  input  wire  [31:0]              i_cfd_txb_cancel_creq,
  input  wire  [31:0]              i_cfd_txb_trtx_conf,
  input  wire  [31:0]              i_cfd_txb_done_done,
  input  wire  [31:0]              i_cfd_txb_cdone_cdn,
  input  wire  [31:0]              i_cfd_txb_fail_fail,
  input  wire  [31:0]              i_cfd_txb_ie_done_ie,
  input  wire  [31:0]              i_cfd_txb_cie_canc_ie,
  input  wire  [7:0]               i_cfd_txr_cfg_retry_max,
  input  wire                      i_cfd_txp_cfg_exp_en,
  input  wire                      i_cfd_txp_cfg_prio_mode,
  input  wire                      i_cfd_ctrl_dar,

  // Controller-state gates for starting a new frame
  input  wire                      i_cfd_ctrl_init,
  input  wire                      i_cfd_ctrl_mon,
  input  wire                      i_cfd_ctrl_rest,
  input  wire                      i_cfd_sts_bus_off,
  input  wire                      i_tx_permit,

  // Tx frame CDC handshake and coherent result record
  input  wire                      i_tx_frame_ready_bus,
  input  wire                      i_tx_result_valid,
  input  wire                      i_tx_result_success,
  input  wire                      i_tx_result_cancel,
  input  wire                      i_tx_result_err,
  input  wire                      i_tx_result_arb_lost,
  input  wire  [31:0]              i_tx_result_timestamp,
  input  wire                      i_tx_result_trigger_valid,
  input  wire  [5:0]               i_tx_result_trigger_buf,
  input  wire                      i_tx_result_trigger_started,
  input  wire                      i_tx_result_trigger_expired,

  // Ordered TTCAN trigger descriptor and current coherent window sequence.
  input  wire                      i_tt_trigger_valid_bus,
  output logic                     o_tt_trigger_ready_bus,
  input  wire  [5:0]               i_tt_trigger_buf_bus,
  input  wire                      i_tt_trigger_merged_bus,
  input  wire  [31:0]              i_tt_trigger_window_seq_bus,
  input  wire  [31:0]              i_tt_window_seq_bus,
  input  wire                      i_tt_window_seq_valid_bus,
  input  wire                      i_tt_mode_act_bus,
  input  wire                      i_txc_chk_en_bus,    // run-time enable of SM-12
  output logic                     o_txc_par_event_bus,

  // Tx-event FIFO acknowledgement from software
  input  wire                      i_cfd_txe_ack_ack_go,
  input  wire  [5:0]               i_cfd_txe_ack_ack_idx,

  // Tx-client response from the shared Message-RAM arbiter
  input  wire                      i_tx_ram_ack,
  input  wire  [31:0]              i_tx_ram_rdata,
  input  wire                      i_tx_ram_err,

  // Tx frame record to the CAN-domain CDC
  output logic                     o_tx_frame_valid_bus,
  output logic [LPARA_FRAME_W-1:0] o_tx_frame_bus,
  output logic                     o_tx_result_ready_bus,
  output logic                     o_idle_bus,
  output logic                     o_tx_trigger_tag_valid_bus,
  output logic [5:0]               o_tx_trigger_buf_bus,
  output logic [31:0]              o_tx_trigger_window_seq_bus,

  // Single-word Message-RAM Tx client
  output logic                     o_tx_ram_req,
  output logic                     o_tx_ram_we,
  output logic [31:0]              o_tx_ram_addr,
  output logic [31:0]              o_tx_ram_wdata,

  // CSR command and sticky-status hardware updates
  output logic                     o_tx_req_pend_bus,   // BUG-206: a request is pending
  output logic                     o_req_hw_we,
  output logic [31:0]              o_req_hw_wdata,
  output logic                     o_cancel_hw_we,
  output logic [31:0]              o_cancel_hw_wdata,
  output logic                     o_confirm_hw_we,
  output logic [31:0]              o_confirm_hw_wdata,
  output logic                     o_done_hw_we,
  output logic [31:0]              o_done_hw_wdata,
  output logic                     o_cdone_hw_we,
  output logic [31:0]              o_cdone_hw_wdata,
  output logic                     o_fail_hw_we,
  output logic [31:0]              o_fail_hw_wdata,

  // BUG-219: per-bit set/clear of done/cdone/fail for the CSR access "w1c with hardware set"
  output logic [31:0]              o_done_hw_set,
  output logic [31:0]              o_cdone_hw_set,
  output logic [31:0]              o_fail_hw_set,
  output logic                     o_txb_sts_hw_clr,
  output logic [31:0]              o_cfd_txb_dreq_data_req,

  // Tx FIFO and Tx-event FIFO status inputs to the CSR register file
  output logic                     o_cfd_txf_sts_full,
  output logic [4:0]               o_cfd_txf_sts_pidx,
  output logic [4:0]               o_cfd_txf_sts_gidx,
  output logic [5:0]               o_cfd_txf_sts_free,
  output logic                     o_cfd_txe_sts_full,
  output logic [5:0]               o_cfd_txe_sts_pidx,
  output logic [5:0]               o_cfd_txe_sts_gidx,
  output logic [5:0]               o_cfd_txe_sts_fill,
  output logic                     o_txe_ack_hw_we,
  output logic                     o_txe_ack_hw_wdata,

  // Interrupt and Message-RAM fault events
  output logic                     o_evt_tx_done,
  output logic                     o_evt_tx_can,
  output logic                     o_evt_txe_new,
  output logic                     o_evt_txe_watermark,
  output logic                     o_evt_txe_full,
  output logic                     o_evt_txe_lost,
  output logic                     o_evt_ram_flt,
  output logic [31:0]              o_tx_fault_addr,
  output logic [31:0]              o_ttb_miss_set_bus
);

  typedef enum logic [3:0] {
    ENUM_STATE_IDLE         = LPARA_STATE_IDLE[3:0],
    ENUM_STATE_CACHE_W0_REQ = LPARA_STATE_CACHE_W0_REQ[3:0],
    ENUM_STATE_CACHE_W0_WAIT= LPARA_STATE_CACHE_W0_WAIT[3:0],
    ENUM_STATE_CACHE_W1_REQ = LPARA_STATE_CACHE_W1_REQ[3:0],
    ENUM_STATE_CACHE_W1_WAIT= LPARA_STATE_CACHE_W1_WAIT[3:0],
    ENUM_STATE_FETCH_REQ    = LPARA_STATE_FETCH_REQ[3:0],
    ENUM_STATE_FETCH_WAIT   = LPARA_STATE_FETCH_WAIT[3:0],
    ENUM_STATE_SEND         = LPARA_STATE_SEND[3:0],
    ENUM_STATE_RESULT       = LPARA_STATE_RESULT[3:0],
    ENUM_STATE_EVT_W0_REQ   = LPARA_STATE_EVT_W0_REQ[3:0],
    ENUM_STATE_EVT_W0_WAIT  = LPARA_STATE_EVT_W0_WAIT[3:0],
    ENUM_STATE_EVT_W1_REQ   = LPARA_STATE_EVT_W1_REQ[3:0],
    ENUM_STATE_EVT_W1_WAIT  = LPARA_STATE_EVT_W1_WAIT[3:0],
    ENUM_STATE_EVT_W2_REQ   = LPARA_STATE_EVT_W2_REQ[3:0],
    ENUM_STATE_EVT_W2_WAIT  = LPARA_STATE_EVT_W2_WAIT[3:0]
  } txh_state_type_def;

  txh_state_type_def reg_state;
  logic [31:0] reg_header0 [PARA_CANFD_TXBUF_MAX-1:0];
  logic [31:0] reg_header1 [PARA_CANFD_TXBUF_MAX-1:0];
  // SM-12: even parity of each header word of the key cache, written with the word; an entry that
  // fails takes no part in the arbitration
  logic [PARA_CANFD_TXBUF_MAX-1:0] reg_key_par0;
  logic [PARA_CANFD_TXBUF_MAX-1:0] reg_key_par1;
  logic [PARA_CANFD_TXBUF_MAX-1:0] w_key_bad;
  logic w_txc_chk_en;
  // R-102: packed per-buffer views of the cached headers, passed to the selection functions.
  logic [PARA_CANFD_TXBUF_MAX*LPARA_KEY_W-1:0] w_txb_key_flat;
  logic [PARA_CANFD_TXBUF_MAX-1:0] w_txb_hdr_trtx;
  logic [PARA_CANFD_TXBUF_MAX-1:0] reg_cache_valid;
  logic [PARA_CANFD_TXBUF_MAX-1:0] reg_confirmed;
  logic [PARA_CANFD_TXBUF_MAX-1:0] reg_late_cancel;
  // BUG-217: buffers of the pending trigger window (union of the descriptors of a merged window)
  logic [31:0] reg_tt_merge_mask;
  logic w_tt_trigger_pending;
  logic reg_tt_trigger_merged;
  // BUG-217: tracked merged window: sequence, a frame started, buffers without request (REQ-TT-009)
  logic reg_tt_win_valid;
  logic [31:0] reg_tt_win_seq;
  logic reg_tt_win_started;
  logic [31:0] reg_tt_win_nreq_mask;
  logic w_tt_win_end;
  logic w_tt_res_started;   // BUG-614
  logic w_tt_desc_in_win;
  logic [31:0] w_tt_pend_miss_vec;
  logic [31:0] reg_tt_trigger_seq;
  logic reg_active_tt_trigger;
  logic reg_active_tt_merged;
  logic [31:0] reg_active_tt_seq;
  logic reg_active_tt_started;
  logic [7:0] reg_retry_count [PARA_CANFD_TXBUF_MAX-1:0];
  logic [31:0] reg_req_clear_pending;
  logic [31:0] reg_cancel_clear_pending;
  logic [31:0] reg_confirm_clear_pending;
  logic [31:0] reg_done_set;
  logic reg_srst_clear;
  logic reg_srst_pend;
  logic [31:0] reg_cdone_set;
  logic [31:0] reg_fail_set;
  logic [31:0] reg_req_prev;
  logic [LPARA_FRAME_W-1:0] reg_tx_frame;
  logic [LPARA_TXBUF_IDX_W-1:0] reg_active_idx;
  logic [LPARA_TXBUF_IDX_W-1:0] reg_cache_idx;
  logic [5:0] reg_fifo_pidx;
  logic [5:0] reg_fifo_gidx;
  logic [5:0] reg_txe_pidx;
  logic [5:0] reg_txe_gidx;
  logic [5:0] reg_txe_fill;
  logic [31:0] reg_element_base;
  logic [31:0] reg_event_base;
  logic [5:0] reg_payload_words;
  logic [5:0] reg_payload_word_idx;
  // BUG-216: payload bytes used in the last fetched word (0 = all four)
  logic [1:0] reg_payload_last_bytes;
  logic [31:0] reg_event_word0;
  logic [31:0] reg_event_word1;
  logic [31:0] reg_event_word2;
  logic [31:0] reg_active_header0;
  logic [2:0] reg_active_retry_code;    // header word 1 [26:24]
  logic reg_active_efc;                 // header word 1 [23]
  logic [5:0] reg_active_fmt_dlc;       // header word 1 [21:16]
  logic [15:0] reg_active_mm;           // header word 1 [15:0]
  logic [6:0] w_txb_total_cfg;
  logic [5:0] w_element_words_cfg;
  logic [32:0] w_element_end_ext;
  logic [32:0] w_req_base_ext;
  logic [32:0] w_req_end_ext;
  logic [32:0] w_selected_base_ext;
  logic [32:0] w_event_base_ext;
  logic [32:0] w_event_end_ext;
  logic [32:0] w_event_cfg_end_ext;
  logic [6:0] w_selected_payload_bytes;
  logic w_selected_rtr;
  logic [3:0] w_selected_payload_dlc;
  logic w_req_scan_valid;
  logic [LPARA_TXBUF_IDX_W-1:0] w_req_scan_idx;
  logic w_cancel_scan_valid;
  logic [LPARA_TXBUF_IDX_W-1:0] w_cancel_scan_idx;
  logic w_fifo_head_valid;
  logic [LPARA_TXBUF_IDX_W-1:0] w_fifo_head_idx;
  logic w_selected_valid;
  logic [LPARA_TXBUF_IDX_W-1:0] w_selected_idx;
  logic [5:0] w_fifo_used_count;
  logic [5:0] w_fifo_free_count;
  logic [5:0] w_fifo_nxt_pidx;
  // An index at or above the size (the size was made smaller) restarts at 0 (BUG-656)
  logic [5:0] w_fifo_pidx_norm;
  logic [5:0] w_fifo_gidx_norm;
  logic w_txe_idx_bad;
  logic w_event_pop_valid;
  logic [5:0] w_event_pop_count;
  logic w_event_push;
  logic w_event_space;
  // BUG-201: fill after the push and the software acknowledge of this clock
  logic [5:0] w_txe_fill_nxt;
  logic w_txe_cfg_valid;
  // BUG-207: request and cancel vectors without the bits whose hardware clear is already pending
  logic [31:0] w_req_eff;
  logic [31:0] w_creq_eff;
  logic [31:0] w_last_word_mask;   // BUG-216
  logic [5:0] w_normal_candidate;
  logic w_tx_gate;
  logic w_tt_desc_stale;
  logic w_tt_desc_current;
  logic w_tt_active_expired;
  logic w_tt_pending_expired;
  logic w_tx_late_cancel;
  logic w_tt_no_retry;
  logic w_tx_retry_limit_hit;
  logic [31:0] reg_ttb_miss_set;
  logic w_cfg_span_valid;
  logic w_event_span_valid;
  logic [7:0] w_retry_limit;
  logic w_retry_limit_finite;
  logic reg_evt_tx_done;
  logic reg_evt_tx_can;
  logic reg_evt_txe_new;
  logic reg_evt_txe_watermark;
  logic reg_evt_txe_full;
  logic reg_evt_txe_lost;
  logic reg_evt_ram_flt;
  logic [31:0] reg_fault_addr;
  logic w_srst_apply;
  logic w_tt_accept;
  logic w_tt_active_hold;
  logic w_tt_win_open;
  logic w_tt_desc_buf_ok;
  logic w_tt_desc_join;
  logic w_tt_desc_nreq;
  logic w_tt_desc_miss;
  logic [31:0] w_tt_desc_bit;
  logic [31:0] w_tt_nreq_bit;
  logic [31:0] w_tt_merge_base;
  logic [31:0] w_ttb_miss_base;
  logic [31:0] w_buf_drop;
  logic [31:0] w_active_bit;
  logic [31:0] w_req_clear_base;
  logic [31:0] w_cancel_clear_base;
  logic [31:0] w_confirm_clear_base;
  logic [PARA_CANFD_TXBUF_MAX-1:0] w_cache_valid_base;
  logic [PARA_CANFD_TXBUF_MAX-1:0] w_confirmed_base;
  logic [7:0] w_retry_count_base [PARA_CANFD_TXBUF_MAX-1:0];
  logic [5:0] w_txe_gidx_base;
  logic [5:0] w_fifo_pidx_base;
  logic [5:0] w_fifo_gidx_base;
  logic [6:0] w_elem_payload_bytes;
  logic w_res_expired;
  logic w_evt_wr_en;
  logic w_evt_ram_ok;

  // A trigger window is pending while a buffer of it waits for its selection.
  assign w_tt_trigger_pending = |reg_tt_merge_mask;

  // Sequence ordering is modulo 2^32; fewer than 2^31 windows can be outstanding.
  function automatic logic f_seq_after(input logic [31:0] i_current_seq,
                                       input logic [31:0] i_tagged_seq);
    logic [31:0] w_seq_diff;
    begin
      w_seq_diff = i_current_seq - i_tagged_seq;
      f_seq_after = (w_seq_diff != 32'd0) & ~w_seq_diff[31];
    end
  endfunction

  function automatic logic [6:0] f_dlc_bytes(input logic [3:0] i_dlc, input logic i_fdf);
    begin
      f_dlc_bytes = 7'd0;
      casez (i_fdf)
        1'b0: begin
          casez (i_dlc)
            4'b0???: f_dlc_bytes = {3'b000, i_dlc};
            default: f_dlc_bytes = LPARA_BYTES_8[6:0];
          endcase
        end
        1'b1: begin
          casez (i_dlc)
            4'b0???: f_dlc_bytes = {3'b000, i_dlc};
            4'b1000: f_dlc_bytes = LPARA_BYTES_8[6:0];
            4'b1001: f_dlc_bytes = LPARA_BYTES_12[6:0];
            4'b1010: f_dlc_bytes = LPARA_BYTES_16[6:0];
            4'b1011: f_dlc_bytes = LPARA_BYTES_20[6:0];
            4'b1100: f_dlc_bytes = LPARA_BYTES_24[6:0];
            4'b1101: f_dlc_bytes = LPARA_BYTES_32[6:0];
            4'b1110: f_dlc_bytes = LPARA_BYTES_48[6:0];
            default: f_dlc_bytes = LPARA_BYTES_64[6:0];
          endcase
        end
        default: f_dlc_bytes = 7'd0;
      endcase
    end
  endfunction

  function automatic logic [3:0] f_max_dlc(input logic [31:0] i_max_bytes);
    begin
      casez (i_max_bytes)
        LPARA_BYTES_8: f_max_dlc = 4'b1000;
        LPARA_BYTES_12: f_max_dlc = 4'b1001;
        LPARA_BYTES_16: f_max_dlc = 4'b1010;
        LPARA_BYTES_20: f_max_dlc = 4'b1011;
        LPARA_BYTES_24: f_max_dlc = 4'b1100;
        LPARA_BYTES_32: f_max_dlc = 4'b1101;
        LPARA_BYTES_48: f_max_dlc = 4'b1110;
        default: f_max_dlc = 4'b1111;
      endcase
    end
  endfunction

  // Return the lowest-numbered request whose two-word header is not cached.
  function automatic logic [5:0] f_first_uncached_request(
    input logic [31:0]                   i_req_vec,
    input logic [PARA_CANFD_TXBUF_MAX-1:0] i_cache_vld);
    logic [5:0] w_result;
    begin
      w_result = '0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        if (i_req_vec[w_idx] && !i_cache_vld[w_idx] && !w_result[5]) begin
          w_result = {1'b1, 5'(w_idx)};
        end
      end
      f_first_uncached_request = w_result;
    end
  endfunction

  // Return the lowest-numbered pending cancellation when the handler is idle.
  function automatic logic [5:0] f_first_pending_cancel(input logic [31:0] i_req_vec,
                                                        input logic [31:0] i_creq_vec);
    logic [5:0] w_result;
    begin
      w_result = '0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        if (i_req_vec[w_idx] && i_creq_vec[w_idx] && !w_result[5])
          w_result = {1'b1, 5'(w_idx)};
      end
      f_first_pending_cancel = w_result;
    end
  endfunction

  // Return the Tx FIFO free level, the occupancy and the next put index (BUG-655).
  // FIFO: the put index follows the last new request in ring order, the free level counts the
  // buffers without a request from the put index on. Queue: the put index stays while its buffer is
  // free, then it moves to the lowest free buffer; every buffer without a request is free.
  function automatic logic [17:0] f_fifo_request_stats(
    input logic        i_qmode,
    input logic [5:0]  i_pidx,
    input logic [5:0]  i_ded_num,
    input logic [5:0]  i_fifo_num,
    input logic [6:0]  i_total_cfg,
    input logic [31:0] i_req_vec,
    input logic [31:0] i_req_prev);
    logic [5:0] w_used;
    logic [5:0] w_nxt_put;
    logic [5:0] w_free;
    logic [5:0] w_pos;
    logic [5:0] w_gap_pos;
    logic [5:0] w_up_pos;
    logic [5:0] w_lo_pos;
    logic w_wrap;
    logic w_put_busy;
    logic w_gap_valid;
    logic w_up_valid;
    logic w_lo_valid;
    begin
      w_used = '0;
      w_nxt_put = i_pidx;
      w_free = i_fifo_num;
      w_pos = '0;
      w_gap_pos = '0;
      w_up_pos = '0;
      w_lo_pos = '0;
      w_wrap = 1'b0;
      w_put_busy = 1'b0;
      w_gap_valid = 1'b0;
      w_up_valid = 1'b0;
      w_lo_valid = 1'b0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        if ((w_idx >= 32'(i_ded_num)) && (w_idx < 32'(i_total_cfg))) begin
          w_pos = 6'(w_idx - 32'(i_ded_num));
          if (i_req_vec[w_idx]) begin
            w_used = w_used + 6'd1;
            if (w_pos == i_pidx)
              w_put_busy = 1'b1;
            // A new request below the old put index is later in the ring than one above it
            if (!i_qmode && !i_req_prev[w_idx] && ((w_pos < i_pidx) || !w_wrap)) begin
              w_nxt_put = ((w_pos + 6'd1) == i_fifo_num) ? 6'd0 : (w_pos + 6'd1);
              w_wrap = (w_pos < i_pidx);
            end
          end else if (!w_gap_valid) begin
            w_gap_valid = 1'b1;
            w_gap_pos = w_pos;
          end
        end
      end
      if (i_qmode && w_put_busy && w_gap_valid)
        w_nxt_put = w_gap_pos;
      // First waiting buffer at or above the next put index, and the first one below it
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        if ((w_idx >= 32'(i_ded_num)) && (w_idx < 32'(i_total_cfg)) && i_req_vec[w_idx]) begin
          w_pos = 6'(w_idx - 32'(i_ded_num));
          if ((w_pos >= w_nxt_put) && !w_up_valid) begin
            w_up_valid = 1'b1;
            w_up_pos = w_pos;
          end
          if ((w_pos < w_nxt_put) && !w_lo_valid) begin
            w_lo_valid = 1'b1;
            w_lo_pos = w_pos;
          end
        end
      end
      casez ({i_qmode, w_up_valid, w_lo_valid})
        3'b1??:  w_free = i_fifo_num - w_used;
        3'b01?:  w_free = w_up_pos - w_nxt_put;
        3'b001:  w_free = i_fifo_num - w_nxt_put + w_lo_pos;
        default: w_free = i_fifo_num;
      endcase
      f_fifo_request_stats = {w_free, w_used, w_nxt_put};
    end
  endfunction

  // Choose the earlier valid scan position; nodes carry valid/rank/buffer index.
  function automatic logic [10:0] f_head_pair(input logic [10:0] i_a, i_b);
    begin
      casez ({i_a[10], i_b[10], (i_a[9:5] < i_b[9:5])})
        3'b0??: f_head_pair = i_b;
        3'b10?: f_head_pair = i_a;
        3'b111: f_head_pair = i_a;
        3'b110: f_head_pair = i_b;
        default: f_head_pair = '0;
      endcase
    end
  endfunction

  // Normalize the possibly stale pointer once, then merge head candidates in five tiers.
  // Six fixed subtract steps cover every six-bit pointer; no replicated variable divider.
  function automatic logic [5:0] f_fifo_head(input logic [5:0]  i_gidx,
                                             input logic [5:0]  i_fifo_num,
                                             input logic [5:0]  i_ded_num,
                                             input logic [31:0] i_req_vec);
    logic [10:0] w_rem, w_limit;
    logic [5:0] w_base, w_residue;
    logic [6:0] w_gstep, w_rstep;
    logic [4:0] w_idx;
    logic [10:0] w_node [62:0];
    begin
      w_rem = {5'd0, i_gidx};
      w_limit = '0;
      w_base = '0;
      w_residue = '0;
      w_gstep = '0;
      w_rstep = '0;
      w_idx = '0;
      for (int unsigned w_i = 0; w_i < 63; w_i++) w_node[w_i] = '0;
      if (i_fifo_num != 6'd0) begin
        for (int unsigned w_bit = 0; w_bit < 6; w_bit++) begin
          w_limit = 11'({5'd0, i_fifo_num} << (LPARA_DIV_STEP_MSB - w_bit));
          if (w_rem >= w_limit)
            w_rem = 11'(w_rem - w_limit);
        end
        w_base = 6'(w_rem);
        for (int unsigned w_step = 0; w_step < PARA_CANFD_TXBUF_MAX; w_step++) begin
          if (w_step < 32'(i_fifo_num)) begin
            w_gstep = 7'({1'b0, i_gidx} + 7'(w_step));
            w_rstep = 7'({1'b0, w_base} + 7'(w_step));
            // Preserve the original six-bit sum wrap, even after FIFO depth changes.
            casez ({w_gstep[6], (w_rstep >= {1'b0, i_fifo_num})})
              2'b1?: w_residue = w_gstep[5:0];
              2'b01: w_residue = 6'(w_rstep - {1'b0, i_fifo_num});
              2'b00: w_residue = 6'(w_rstep);
              default: w_residue = '0;
            endcase
            w_idx = 5'(i_ded_num + w_residue);
            if (i_req_vec[5'(LPARA_TXBUF_IDX_W'(w_idx))])
              w_node[31 + w_step] = {1'b1, 5'(w_step), w_idx};
          end
        end
      end
      for (int unsigned w_i = 31; w_i > 0; w_i--)
        w_node[w_i - 1] = f_head_pair(w_node[2*w_i - 1], w_node[2*w_i]);
      f_fifo_head = {w_node[0][10], w_node[0][4:0]};
    end
  endfunction

  // Compare local metadata, avoiding a header-array lookup through the previous winner.
  // Ascending rank is express first, then configured priority or CAN key, then index.
  function automatic logic [41:0] f_win_pair(input logic [41:0] i_a, i_b,
                                             input logic        i_prio_mode);
    logic [35:0] w_rank_a, w_rank_b;
    begin
      w_rank_a = {~i_a[40], (i_prio_mode ? {25'd0, i_a[39:35]} : i_a[34:5]), i_a[4:0]};
      w_rank_b = {~i_b[40], (i_prio_mode ? {25'd0, i_b[39:35]} : i_b[34:5]), i_b[4:0]};
      casez ({i_a[41], i_b[41], (w_rank_a < w_rank_b)})
        3'b0??: f_win_pair = i_b;
        3'b10?: f_win_pair = i_a;
        3'b111: f_win_pair = i_a;
        3'b110: f_win_pair = i_b;
        default: f_win_pair = '0;
      endcase
    end
  endfunction

  // Pack each cached key {header1[31:27], header0[28:0], header0[30]} and the
  // trigger-transmit bit (header1[22]) so that the selection functions read only
  // their arguments (R-102, COM-06).
  generate
    for (genvar g_hdr = 0; g_hdr < PARA_CANFD_TXBUF_MAX; g_hdr = g_hdr + 1) begin : gen_hdr_flat
      // Arbitration key of buffer g_hdr: priority field, identifier and IDE bit (BUG-211: base id
      // 28:18 only).
      assign w_txb_key_flat[g_hdr*LPARA_KEY_W +: LPARA_KEY_W] =
                                              {reg_header1[g_hdr][31:27],
                                               (reg_header0[g_hdr][30] ? reg_header0[g_hdr][28:0] :
                                                {reg_header0[g_hdr][28:18], 18'd0}),
                                               reg_header0[g_hdr][30]};
      // Trigger-transmit flag of buffer g_hdr.
      assign w_txb_hdr_trtx[g_hdr] = reg_header1[g_hdr][22];
    end
  endgenerate

  // SM-12: the check runs at every scan of the cache; the event stays high while a requested entry
  // is wrong. A build without the mechanism never enables the check.
  assign w_txc_chk_en = i_txc_chk_en_bus & (PARA_CANFD_SAF_TXC_BUILD == 32'd1);
  // Report a bad entry that is valid and requested.
  assign o_txc_par_event_bus = |(w_key_bad & reg_cache_valid &
                                 i_cfd_txb_req_req[PARA_CANFD_TXBUF_MAX-1:0]);
  generate
    for (genvar g_key = 0; g_key < PARA_CANFD_TXBUF_MAX; g_key = g_key + 1) begin : gen_key
      // An entry is bad when one of its two header words fails the parity.
      assign w_key_bad[g_key] = w_txc_chk_en & ((^reg_header0[g_key] ^ reg_key_par0[g_key]) |
                                                (^reg_header1[g_key] ^ reg_key_par1[g_key]));
    end
  endgenerate

  // Thirty-two leaves preserve all legal builds; unused leaves are invalid, never winners.
  function automatic logic [5:0] f_select_candidate(
    input logic                         i_head_valid,
    input logic [4:0]                   i_head_idx,
    input logic [6:0]                   i_total_cfg,
    input logic [5:0]                   i_ded_num,
    input logic                         i_qmode,
    input logic                         i_exp_en,
    input logic                         i_prio_mode,
    input logic [31:0]                  i_req_vec,
    input logic [31:0]                  i_trtx_conf,
    input logic [PARA_CANFD_TXBUF_MAX-1:0]    i_cache_vld,
    input logic [PARA_CANFD_TXBUF_MAX-1:0]    i_key_bad,
    input logic [PARA_CANFD_TXBUF_MAX-1:0]    i_confirmed,
    input logic [PARA_CANFD_TXBUF_MAX-1:0]    i_hdr_trtx,
    input logic [PARA_CANFD_TXBUF_MAX*LPARA_KEY_W-1:0] i_key_flat);
    logic [41:0] w_node [62:0];
    logic w_candidate;
    begin
      w_candidate = 1'b0;
      for (int unsigned w_i = 0; w_i < 63; w_i++) w_node[w_i] = '0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        w_candidate = 1'b0;
        if ((w_idx < 32'(i_total_cfg)) && (i_total_cfg <= 7'(PARA_CANFD_TXBUF_MAX)) &&
            i_req_vec[w_idx] && i_cache_vld[w_idx] && !i_key_bad[w_idx] &&
            (!i_hdr_trtx[w_idx] || i_confirmed[w_idx] || i_trtx_conf[w_idx])) begin
          casez ({(w_idx < 32'(i_ded_num)), i_qmode})
            2'b1?: w_candidate = 1'b1;
            2'b01: w_candidate = 1'b1;
            2'b00: w_candidate = i_head_valid & (i_head_idx == 5'(w_idx));
            default: w_candidate = 1'b0;
          endcase
        end
        if (w_candidate)
          w_node[31 + w_idx] = {1'b1, (i_exp_en &
            (i_ded_num != 6'd0) & (w_idx == 0)), i_key_flat[w_idx*LPARA_KEY_W +: LPARA_KEY_W], 5'(w_idx)};
      end
      for (int unsigned w_i = 31; w_i > 0; w_i--)
        w_node[w_i - 1] = f_win_pair(w_node[2*w_i - 1], w_node[2*w_i], i_prio_mode);
      f_select_candidate = {w_node[0][41], w_node[0][4:0]};
    end
  endfunction

  // BUG-217: lowest arbitration key among the requested, cached buffers of the pending trigger
  // window.
  function automatic logic [5:0] f_select_tt(
    input logic [31:0]                        i_win_mask,
    input logic [31:0]                        i_req_vec,
    input logic [PARA_CANFD_TXBUF_MAX-1:0]    i_cache_vld,
    input logic                               i_prio_mode,
    input logic [PARA_CANFD_TXBUF_MAX*LPARA_KEY_W-1:0] i_key_flat);
    logic [41:0] w_node [62:0];
    begin
      for (int unsigned w_i = 0; w_i < 63; w_i++) w_node[w_i] = '0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        if (i_win_mask[w_idx] && i_req_vec[w_idx] && i_cache_vld[w_idx])
          w_node[31 + w_idx] = {1'b1, 1'b0, i_key_flat[w_idx*LPARA_KEY_W +: LPARA_KEY_W], 5'(w_idx)};
      end
      for (int unsigned w_i = 31; w_i > 0; w_i--)
        w_node[w_i - 1] = f_win_pair(w_node[2*w_i - 1], w_node[2*w_i], i_prio_mode);
      f_select_tt = {w_node[0][41], w_node[0][4:0]};
    end
  endfunction

  // Build the software-visible data-request vector for pending trigger-transmit buffers.
  function automatic logic [31:0] f_data_request_vector(
    input logic [31:0]                   i_req_vec,
    input logic [31:0]                   i_trtx_conf,
    input logic [PARA_CANFD_TXBUF_MAX-1:0] i_cache_vld,
    input logic [PARA_CANFD_TXBUF_MAX-1:0] i_confirmed,
    input logic [PARA_CANFD_TXBUF_MAX-1:0] i_hdr_trtx);
    logic [31:0] w_result;
    begin
      w_result = '0;
      for (int unsigned w_idx = 0; w_idx < PARA_CANFD_TXBUF_MAX; w_idx++) begin
        w_result[w_idx] = i_req_vec[w_idx] & i_cache_vld[w_idx] &
                          i_hdr_trtx[w_idx] & ~i_confirmed[w_idx] &
                          ~i_trtx_conf[w_idx] & (PARA_CANFD_TRTX_EN == 32'd1);
      end
      f_data_request_vector = w_result;
    end
  endfunction

  // Derive the configured element size and guard the complete Tx section before any RAM request.
  always_comb begin : p_com_tx_element_size
    w_txb_total_cfg = {1'b0, i_cfd_txb_cfg_ded_num} + {1'b0, i_cfd_txb_cfg_fifo_num};
    w_element_words_cfg = LPARA_TXB_WORDS_8[5:0];
    casez (i_cfd_esz_txb_dsz)
      3'b000: w_element_words_cfg = LPARA_TXB_WORDS_8[5:0];
      3'b001: w_element_words_cfg = LPARA_TXB_WORDS_12[5:0];
      3'b010: w_element_words_cfg = LPARA_TXB_WORDS_16[5:0];
      3'b011: w_element_words_cfg = LPARA_TXB_WORDS_20[5:0];
      3'b100: w_element_words_cfg = LPARA_TXB_WORDS_24[5:0];
      3'b101: w_element_words_cfg = LPARA_TXB_WORDS_32[5:0];
      3'b110: w_element_words_cfg = LPARA_TXB_WORDS_48[5:0];
      default: w_element_words_cfg = LPARA_TXB_WORDS_64[5:0];
    endcase
    // Payload capacity of the element: 8 to 64 bytes in whole words
    w_elem_payload_bytes = {5'(w_element_words_cfg - LPARA_TXB_HDR_WORDS[5:0]), 2'b00};
    w_element_end_ext = {16'd0, i_cfd_txb_cfg_start} +
                        (33'(w_txb_total_cfg) * 33'(w_element_words_cfg));
    w_cfg_span_valid = (w_element_end_ext <= (33'd1 << PARA_CANFD_MRAM_AW)) &
                       (w_txb_total_cfg <= 7'(PARA_CANFD_TXBUF_MAX));
  end

  // Find un-cached requests and pending cancels, and derive the oldest FIFO head.
  always_comb begin : p_com_tx_req_scan
    logic [5:0] w_req_scan_result;
    logic [5:0] w_cancel_scan_result;
    logic [17:0] w_fifo_stats_result;
    logic [5:0] w_fifo_head_result;
    logic [5:0] w_tt_scan_result;

    // BUG-207: a bit whose hardware clear is pending (CSR one clock later) is no longer a request
    w_req_eff = i_cfd_txb_req_req & ~reg_req_clear_pending;
    w_creq_eff = i_cfd_txb_cancel_creq & ~reg_cancel_clear_pending;
    w_req_scan_result = f_first_uncached_request(w_req_eff, reg_cache_valid);
    w_cancel_scan_result = f_first_pending_cancel(w_req_eff, w_creq_eff);
    w_tt_scan_result = f_first_uncached_request(reg_tt_merge_mask & (w_req_eff | i_cfd_ttb_per_per),
                                                reg_cache_valid);
    w_fifo_stats_result = f_fifo_request_stats(i_cfd_txb_cfg_qmode, w_fifo_pidx_norm,
      i_cfd_txb_cfg_ded_num, i_cfd_txb_cfg_fifo_num, w_txb_total_cfg, i_cfd_txb_req_req, reg_req_prev);
    w_fifo_head_result = f_fifo_head(w_fifo_gidx_norm, i_cfd_txb_cfg_fifo_num, i_cfd_txb_cfg_ded_num,
      w_req_eff);
    w_cancel_scan_valid = w_cancel_scan_result[5];
    w_cancel_scan_idx = LPARA_TXBUF_IDX_W'(w_cancel_scan_result[4:0]);
    w_fifo_free_count = w_fifo_stats_result[17:12];
    w_fifo_used_count = w_fifo_stats_result[11:6];
    w_fifo_nxt_pidx = w_fifo_stats_result[5:0];
    w_fifo_head_valid = w_fifo_head_result[5];
    w_fifo_head_idx = LPARA_TXBUF_IDX_W'(w_fifo_head_result[4:0]);

    // The active trigger comes first, then the pending trigger window, then the normal requests; no
    // scan starts in the clock in which a trigger descriptor is accepted.
    w_req_scan_valid = w_req_scan_result[5] & ~w_tt_accept;
    w_req_scan_idx = LPARA_TXBUF_IDX_W'(w_req_scan_result[4:0]);
    if (w_tt_active_hold) begin
      w_req_scan_valid = ~reg_cache_valid[reg_active_idx] & ~w_tt_accept;
      w_req_scan_idx = reg_cache_valid[reg_active_idx] ?
                       LPARA_TXBUF_IDX_W'(w_req_scan_result[4:0]) : reg_active_idx;
    end else if (w_tt_trigger_pending) begin
      w_req_scan_valid = w_tt_scan_result[5] & ~w_tt_accept;
      w_req_scan_idx = LPARA_TXBUF_IDX_W'(w_tt_scan_result[4:0]);
    end
  end

  // Optional speculative boundaries; unchanged TT overrides remain after normal admission.
  generate
    if (PARA_CANFD_TXH_PIPE_STAGES == 32'd0) begin : gen_pipe_none
      // Derive this stage from the current coherent arbitration generation.
      always_comb begin : p_com_normal_candidate
        w_normal_candidate = f_select_candidate(w_fifo_head_valid, 5'(w_fifo_head_idx),
          w_txb_total_cfg, i_cfd_txb_cfg_ded_num, i_cfd_txb_cfg_qmode, i_cfd_txp_cfg_exp_en,
          i_cfd_txp_cfg_prio_mode, w_req_eff, i_cfd_txb_trtx_conf,
          reg_cache_valid, w_key_bad, reg_confirmed, w_txb_hdr_trtx, w_txb_key_flat);
      end
    end else if (PARA_CANFD_TXH_PIPE_STAGES <= LPARA_PIPE_LIMIT) begin : gen_pipe
      logic [LPARA_SIG_W-1:0] w_signature, reg_head_sig, reg_win_sig;
      logic [5:0] reg_head, reg_winner, w_head, w_winner;
      logic reg_head_valid, reg_win_valid, w_run;
      // Headers only change outside IDLE, which flushes both validity bits. SM-12: a parity error
      // found after the selection also discards the selected winner.
      assign w_signature = {w_req_eff, w_creq_eff, i_cfd_txb_trtx_conf,
        i_cfd_ttb_per_per, reg_cache_valid, reg_confirmed, i_cfd_txb_cfg_ded_num,
        i_cfd_txb_cfg_fifo_num, reg_fifo_gidx, i_cfd_esz_txb_dsz, i_cfd_txb_cfg_start,
        i_cfd_txb_cfg_qmode, i_cfd_txp_cfg_exp_en, i_cfd_txp_cfg_prio_mode,
        w_key_bad};
      // Derive this stage from the current coherent arbitration generation.
      assign w_run = (reg_state == ENUM_STATE_IDLE) & i_cdc_ready_bus & ~i_srst_req_bus &
        ~i_srst_busy_bus & ~reg_srst_pend & ~i_cfd_ctrl_init & ~i_cfd_ctrl_mon &
        ~i_cfd_ctrl_rest & ~i_cfd_sts_bus_off & i_tx_permit & ~reg_active_tt_trigger &
        ~w_tt_trigger_pending & ~i_tt_mode_act_bus & ~i_tt_trigger_valid_bus;
      // Derive this stage from the current coherent arbitration generation.
      assign w_head = (PARA_CANFD_TXH_PIPE_STAGES == LPARA_PIPE_LIMIT) ? reg_head :
                     {w_fifo_head_valid, 5'(w_fifo_head_idx)};
      // Derive this stage from the current coherent arbitration generation.
      always_comb begin : p_com_pipeline_candidate
        w_winner = f_select_candidate(w_head[5], w_head[4:0], w_txb_total_cfg,
          i_cfd_txb_cfg_ded_num, i_cfd_txb_cfg_qmode, i_cfd_txp_cfg_exp_en,
          i_cfd_txp_cfg_prio_mode, w_req_eff, i_cfd_txb_trtx_conf,
          reg_cache_valid, w_key_bad, reg_confirmed, w_txb_hdr_trtx, w_txb_key_flat);
      end
      // Admit a result only while its captured generation still matches.
      assign w_normal_candidate = (w_run & reg_win_valid & (reg_win_sig == w_signature)) ?
                                  reg_winner : 6'd0;
      // No speculative stage can issue a RAM request or consume a software request.
      always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_normal_pipeline
        if (!i_rst_n_bus) begin
          reg_head <= '0;
          reg_winner <= '0;
          reg_head_sig <= '0;
          reg_win_sig <= '0;
          reg_head_valid <= 1'b0;
          reg_win_valid <= 1'b0;
        end else begin
          reg_head <= {w_fifo_head_valid, 5'(w_fifo_head_idx)};
          reg_head_sig <= w_signature;
          reg_head_valid <= w_run;
          reg_winner <= w_winner;
          reg_win_sig <= w_signature;
          reg_win_valid <= w_run & ((PARA_CANFD_TXH_PIPE_STAGES == 32'd1) |
                           (reg_head_valid & (reg_head_sig == w_signature)));
        end
      end
    end else begin : gen_pipe_invalid
      // An illegal number of stages stops the elaboration.
      $error("REQ-PARAM-002: PARA_CANFD_TXH_PIPE_STAGES must be 0, 1 or 2");
      // No candidate in the illegal build.
      assign w_normal_candidate = '0;
    end
  endgenerate

  // BUG-215 (REQ-PARAM-002): illegal values of the parameters of this module stop the elaboration.
  generate
    if ((PARA_CANFD_TXBUF_MAX < 32'd1) ||
        (PARA_CANFD_TXBUF_MAX > LPARA_TXBUF_LIMIT)) begin : gen_err_txbuf_max
      $error("REQ-PARAM-002: PARA_CANFD_TXBUF_MAX must be 1 to 32");
    end
    if ((PARA_CANFD_TXE_MAX < 32'd1) ||
        (PARA_CANFD_TXE_MAX > LPARA_TXE_LIMIT)) begin : gen_err_txe_max
      $error("REQ-PARAM-002: PARA_CANFD_TXE_MAX must be 1 to 32");
    end
    if ((PARA_CANFD_DATA_MAX != LPARA_BYTES_8) && (PARA_CANFD_DATA_MAX != LPARA_BYTES_12) &&
        (PARA_CANFD_DATA_MAX != LPARA_BYTES_16) && (PARA_CANFD_DATA_MAX != LPARA_BYTES_20) &&
        (PARA_CANFD_DATA_MAX != LPARA_BYTES_24) && (PARA_CANFD_DATA_MAX != LPARA_BYTES_32) &&
        (PARA_CANFD_DATA_MAX != LPARA_BYTES_48) && (PARA_CANFD_DATA_MAX != LPARA_BYTES_64)) begin : gen_err_data_max
      $error("REQ-PARAM-002: PARA_CANFD_DATA_MAX must be 8, 12, 16, 20, 24, 32, 48 or 64");
    end
  endgenerate

  // Select the lowest arbitration key among eligible buffers.
  always_comb begin : p_com_tx_candidate_sel
    logic [5:0] w_candidate_result;
    logic [5:0] w_tt_sel_result;

    w_candidate_result = w_normal_candidate;
    w_tt_sel_result = f_select_tt(reg_tt_merge_mask, w_req_eff | i_cfd_ttb_per_per,
                                     reg_cache_valid, i_cfd_txp_cfg_prio_mode, w_txb_key_flat);
    // In TT mode only a trigger descriptor makes a buffer a candidate (section 10.13.5). Priority:
    // active trigger, pending trigger window, normal candidate; nothing is selected in the clock in
    // which a trigger descriptor is accepted.
    w_selected_valid = w_candidate_result[5] & ~i_tt_mode_act_bus & ~w_tt_accept;
    w_selected_idx = LPARA_TXBUF_IDX_W'(w_candidate_result[4:0]);
    if (w_tt_active_hold) begin
      w_selected_idx = reg_active_idx;
      w_selected_valid = reg_cache_valid[reg_active_idx] & ~w_tt_accept &
                         (w_req_eff[5'(reg_active_idx)] | i_cfd_ttb_per_per[5'(reg_active_idx)]);
    end else if (w_tt_trigger_pending) begin
      w_selected_idx = LPARA_TXBUF_IDX_W'(w_tt_sel_result[4:0]);
      w_selected_valid = w_tt_sel_result[5] & ~w_tt_accept;
    end
    w_selected_payload_bytes = 7'd0;
    w_selected_payload_dlc = 4'd0;
    // BUG-640: the same rule as in the frame engine, else the data of the frame is not read
    w_selected_rtr = reg_header0[w_selected_idx][29] & (PARA_CANFD_RTR_EN == 32'd1);

    if (w_selected_valid) begin
      w_selected_payload_bytes = f_dlc_bytes(reg_header1[w_selected_idx][19:16],
                                              reg_header1[w_selected_idx][21]);
      w_selected_payload_dlc = reg_header1[w_selected_idx][19:16];
      if (!reg_header1[w_selected_idx][21] && (w_selected_payload_dlc > 4'b1000)) begin
        w_selected_payload_dlc = 4'b1000;
        w_selected_payload_bytes = LPARA_BYTES_8[6:0];
      end
      if (w_selected_rtr)
        w_selected_payload_bytes = 7'd0;
      if (!w_selected_rtr &&
          (w_selected_payload_bytes > w_elem_payload_bytes)) begin
        w_selected_payload_bytes = w_elem_payload_bytes;
        w_selected_payload_dlc = f_max_dlc(32'(w_selected_payload_bytes));
      end
      if (w_selected_payload_bytes > 7'(PARA_CANFD_DATA_MAX)) begin
        w_selected_payload_bytes = 7'(PARA_CANFD_DATA_MAX);
        w_selected_payload_dlc = f_max_dlc(PARA_CANFD_DATA_MAX);
      end
    end
  end

  // Validate event FIFO consumption and compute its current storage availability.
  always_comb begin : p_com_tx_event_sts
    w_event_pop_valid = 1'b0;
    w_event_pop_count = 6'd0;
    w_event_push = (reg_state == ENUM_STATE_EVT_W2_WAIT) & i_tx_ram_ack & ~i_tx_ram_err;
    if (i_cfd_txe_ack_ack_go && (reg_txe_fill != 6'd0) && (i_cfd_txe_cfg_num != 6'd0)) begin
      if (i_cfd_txe_ack_ack_idx >= reg_txe_gidx)
        w_event_pop_count = i_cfd_txe_ack_ack_idx - reg_txe_gidx + 6'd1;
      else
        w_event_pop_count = i_cfd_txe_cfg_num - reg_txe_gidx + i_cfd_txe_ack_ack_idx + 6'd1;
      w_event_pop_valid = (w_event_pop_count <= reg_txe_fill) &
                          (i_cfd_txe_ack_ack_idx < i_cfd_txe_cfg_num);
    end
    // BUG-201: a push and a software acknowledge in the same clock both change the fill
    w_txe_fill_nxt = reg_txe_fill + {5'd0, w_event_push} -
                     (w_event_pop_valid ? w_event_pop_count : 6'd0);
    w_txe_cfg_valid = (i_cfd_txe_cfg_num != 6'd0) &
                      (i_cfd_txe_cfg_num <= 6'(PARA_CANFD_TXE_MAX));
    w_event_space = (PARA_CANFD_TXEVT_EN == 32'd1) & w_txe_cfg_valid &
                    ((reg_txe_fill < i_cfd_txe_cfg_num) | w_event_pop_valid);
  end

  // Drive RAM and CSR interfaces from the FSM and retained state.
  always_comb begin : p_com_tx_outputs
    o_tx_frame_valid_bus = (reg_state == ENUM_STATE_SEND) & ~w_tt_active_expired;
    o_tx_frame_bus = reg_tx_frame;
    o_tx_result_ready_bus = (reg_state == ENUM_STATE_RESULT) & i_cdc_ready_bus;
    o_idle_bus = (reg_state == ENUM_STATE_IDLE) & ~w_tt_trigger_pending &
                 ~reg_active_tt_trigger;
    o_tx_trigger_tag_valid_bus = reg_active_tt_trigger & o_tx_frame_valid_bus;
    o_tx_trigger_buf_bus = 6'(reg_active_idx);
    o_tx_trigger_window_seq_bus = reg_active_tt_seq;
    // Request, address and data stay up in the REQ and the WAIT state until the acknowledge
    // (REQ-IF-002); the arbiter keeps no request of its own
    o_tx_ram_req = 1'b0;
    o_tx_ram_we = 1'b0;
    o_tx_ram_addr = '0;
    o_tx_ram_wdata = '0;
    casez (reg_state)
      ENUM_STATE_CACHE_W0_REQ, ENUM_STATE_CACHE_W0_WAIT: begin
        o_tx_ram_req = 1'b1;
        o_tx_ram_addr = reg_element_base;
      end
      ENUM_STATE_CACHE_W1_REQ, ENUM_STATE_CACHE_W1_WAIT: begin
        o_tx_ram_req = 1'b1;
        o_tx_ram_addr = reg_element_base + 32'd1;
      end
      ENUM_STATE_FETCH_REQ, ENUM_STATE_FETCH_WAIT: begin
        o_tx_ram_req = 1'b1;
        o_tx_ram_addr = reg_element_base + LPARA_TXB_HDR_WORDS + {26'd0, reg_payload_word_idx};
      end
      ENUM_STATE_EVT_W0_REQ, ENUM_STATE_EVT_W0_WAIT: begin
        o_tx_ram_req = 1'b1;
        o_tx_ram_we = 1'b1;
        o_tx_ram_addr = reg_event_base;
        o_tx_ram_wdata = reg_event_word0;
      end
      ENUM_STATE_EVT_W1_REQ, ENUM_STATE_EVT_W1_WAIT: begin
        o_tx_ram_req = 1'b1;
        o_tx_ram_we = 1'b1;
        o_tx_ram_addr = reg_event_base + 32'd1;
        o_tx_ram_wdata = reg_event_word1;
      end
      ENUM_STATE_EVT_W2_REQ, ENUM_STATE_EVT_W2_WAIT: begin
        o_tx_ram_req = 1'b1;
        o_tx_ram_we = 1'b1;
        o_tx_ram_addr = reg_event_base + LPARA_EVT_TS_OFFSET;
        o_tx_ram_wdata = reg_event_word2;
      end
      default: begin
        o_tx_ram_req = 1'b0;
        o_tx_ram_we = 1'b0;
        o_tx_ram_addr = '0;
        o_tx_ram_wdata = '0;
      end
    endcase

    // BUG-206: bits of buffers at or above PARA_CANFD_TXBUF_MAX are cleared by hardware
    o_req_hw_we = (|reg_req_clear_pending) | (|(i_cfd_txb_req_req & ~LPARA_TXBUF_MASK));
    o_req_hw_wdata = i_cfd_txb_req_req & ~reg_req_clear_pending & LPARA_TXBUF_MASK;
    o_cancel_hw_we = (|reg_cancel_clear_pending) | (|(i_cfd_txb_cancel_creq & ~LPARA_TXBUF_MASK));
    o_cancel_hw_wdata = i_cfd_txb_cancel_creq & ~reg_cancel_clear_pending & LPARA_TXBUF_MASK;
    o_confirm_hw_we = (|reg_confirm_clear_pending) | (|(i_cfd_txb_trtx_conf & ~LPARA_TXBUF_MASK));
    o_confirm_hw_wdata = i_cfd_txb_trtx_conf & ~reg_confirm_clear_pending & LPARA_TXBUF_MASK;
    o_tx_req_pend_bus = |(i_cfd_txb_req_req & LPARA_TXBUF_MASK);
    o_done_hw_we = (|reg_done_set) | reg_srst_clear;
    o_done_hw_wdata = reg_srst_clear ? 32'd0 : (i_cfd_txb_done_done | reg_done_set);
    o_cdone_hw_we = (|reg_cdone_set) | reg_srst_clear;
    o_cdone_hw_wdata = reg_srst_clear ? 32'd0 : (i_cfd_txb_cdone_cdn | reg_cdone_set);
    o_fail_hw_we = (|reg_fail_set) | reg_srst_clear;
    o_fail_hw_wdata = reg_srst_clear ? 32'd0 : (i_cfd_txb_fail_fail | reg_fail_set);
    o_done_hw_set = reg_done_set;
    o_cdone_hw_set = reg_cdone_set;
    o_fail_hw_set = reg_fail_set;
    o_txb_sts_hw_clr = reg_srst_clear;
    o_cfd_txb_dreq_data_req = f_data_request_vector(w_req_eff, i_cfd_txb_trtx_conf,
      reg_cache_valid, reg_confirmed, w_txb_hdr_trtx);
    o_cfd_txf_sts_full = (i_cfd_txb_cfg_fifo_num != 6'd0) & (w_fifo_free_count == 6'd0);
    o_cfd_txf_sts_pidx = 5'(reg_fifo_pidx);
    o_cfd_txf_sts_gidx = 5'(reg_fifo_gidx);
    o_cfd_txf_sts_free = w_fifo_free_count;
    o_cfd_txe_sts_full = w_txe_cfg_valid & (reg_txe_fill >= i_cfd_txe_cfg_num);
    o_cfd_txe_sts_pidx = reg_txe_pidx;
    o_cfd_txe_sts_gidx = reg_txe_gidx;
    o_cfd_txe_sts_fill = reg_txe_fill;
    o_txe_ack_hw_we = i_cfd_txe_ack_ack_go;
    o_txe_ack_hw_wdata = 1'b0;
    o_evt_tx_done = reg_evt_tx_done;
    o_evt_tx_can = reg_evt_tx_can;
    o_evt_txe_new = reg_evt_txe_new;
    o_evt_txe_watermark = reg_evt_txe_watermark;
    o_evt_txe_full = reg_evt_txe_full;
    o_evt_txe_lost = reg_evt_txe_lost;
    o_evt_ram_flt = reg_evt_ram_flt;
    o_tx_fault_addr = reg_fault_addr;
    o_ttb_miss_set_bus = reg_ttb_miss_set;
  end

  // Derive FIFO availability, Tx-result qualifiers and operation-specific range checks.
  always_comb begin : p_com_tx_checks
    // No new request is selected while the software reset is busy (it waits for an idle handler)
    w_tx_gate = i_cdc_ready_bus & ~i_srst_req_bus & ~i_srst_busy_bus & ~reg_srst_pend &
                ~i_cfd_ctrl_init & ~i_cfd_ctrl_mon & ~i_cfd_ctrl_rest & ~i_cfd_sts_bus_off & i_tx_permit;
    w_tt_desc_stale = i_tt_window_seq_valid_bus &
                      f_seq_after(i_tt_window_seq_bus, i_tt_trigger_window_seq_bus);
    w_tt_desc_current = i_tt_window_seq_valid_bus &
                        (i_tt_window_seq_bus == i_tt_trigger_window_seq_bus) & i_tx_permit;
    w_tt_active_expired = reg_active_tt_trigger & i_tt_window_seq_valid_bus &
                          (f_seq_after(i_tt_window_seq_bus, reg_active_tt_seq) |
                           ((i_tt_window_seq_bus == reg_active_tt_seq) & ~i_tx_permit));
    w_tt_pending_expired = w_tt_trigger_pending & i_tt_window_seq_valid_bus &
                           (f_seq_after(i_tt_window_seq_bus, reg_tt_trigger_seq) |
                            ((i_tt_window_seq_bus == reg_tt_trigger_seq) & ~i_tx_permit));
    w_tx_late_cancel = reg_late_cancel[reg_active_idx] |
                       i_cfd_txb_cancel_creq[5'(reg_active_idx)];
    w_tt_no_retry = reg_active_tt_trigger &
                    (~reg_active_tt_merged | i_tx_result_trigger_expired |
                     w_tt_active_expired);
    // BUG-217: end of the tracked merged window (sequence passed or Tx_Enable closed) BUG-614: the
    // attempt of the active trigger began SOF (result of this clock); a window end waits for the
    // result of a frame of the window that is on the bus (REQ-TT-009, D-217b)
    w_tt_res_started = (reg_state == ENUM_STATE_RESULT) & i_tx_result_valid & reg_active_tt_trigger &
                       i_tx_result_trigger_valid & (i_tx_result_trigger_buf == 6'(reg_active_idx)) &
                       i_tx_result_trigger_started;
    w_tt_win_end = reg_tt_win_valid & i_tt_window_seq_valid_bus &
                   (f_seq_after(i_tt_window_seq_bus, reg_tt_win_seq) |
                    ((i_tt_window_seq_bus == reg_tt_win_seq) & ~i_tx_permit)) &
                   ~(reg_active_tt_trigger & reg_active_tt_merged & (reg_state == ENUM_STATE_RESULT) &
                     (reg_active_tt_seq == reg_tt_win_seq));
    w_tt_desc_in_win = reg_tt_win_valid & ~w_tt_win_end &
                       (i_tt_trigger_window_seq_bus == reg_tt_win_seq);
    // Misses at the expiry of the pending window: none if a frame of the merged window started
    w_tt_pend_miss_vec = (reg_tt_trigger_merged & reg_tt_win_started) ? 32'd0 : reg_tt_merge_mask;
    o_tt_trigger_ready_bus = ~i_srst_req_bus & ~reg_srst_pend & i_cdc_ready_bus &
                             i_tt_window_seq_valid_bus &
                             (((reg_state == ENUM_STATE_IDLE) & ~w_tt_trigger_pending &
                               ~reg_active_tt_trigger &
                               ((i_tt_window_seq_bus == i_tt_trigger_window_seq_bus) |
                                w_tt_desc_stale)) |
                              w_tt_desc_in_win);
    // BUG-216: keep only the DLC bytes of the last fetched payload word (0 = all four)
    w_last_word_mask = ((reg_payload_word_idx + 6'd1) >= reg_payload_words) ?
                       (32'hFFFF_FFFF >> {2'd0 - reg_payload_last_bytes, 3'b000}) : 32'hFFFF_FFFF;
    w_retry_limit = 8'd0;
    w_retry_limit_finite = 1'b1;
    casez (reg_active_retry_code)
      3'b000: begin
        w_retry_limit = i_cfd_txr_cfg_retry_max;
        w_retry_limit_finite = (i_cfd_txr_cfg_retry_max != 8'd0);
      end
      3'b001: w_retry_limit = 8'd0;
      3'b010: w_retry_limit = 8'd1;
      3'b011: w_retry_limit = LPARA_RETRY_CODE3[7:0];
      3'b100: w_retry_limit = LPARA_RETRY_CODE4[7:0];
      3'b101: w_retry_limit = LPARA_RETRY_CODE5[7:0];
      3'b110: w_retry_limit = LPARA_RETRY_CODE6[7:0];
      default: begin
        w_retry_limit = 8'd0;
        w_retry_limit_finite = 1'b0;
      end
    endcase
    w_tx_retry_limit_hit = i_cfd_ctrl_dar |
                           (w_retry_limit_finite &
                            (({1'b0, reg_retry_count[reg_active_idx]} + 9'd1) >
                             {1'b0, w_retry_limit}));
    w_req_base_ext = {17'd0, i_cfd_txb_cfg_start} +
                     (33'(w_req_scan_idx) * 33'(w_element_words_cfg));
    w_req_end_ext = w_req_base_ext + 33'(w_element_words_cfg);
    w_selected_base_ext = {17'd0, i_cfd_txb_cfg_start} +
                          (33'(w_selected_idx) * 33'(w_element_words_cfg));
    w_event_base_ext = {17'd0, i_cfd_txe_cfg_start} + (33'(reg_txe_pidx) * 33'(LPARA_EVT_WORDS));
    w_event_end_ext = w_event_base_ext + 33'(LPARA_EVT_WORDS);
    w_event_cfg_end_ext = {17'd0, i_cfd_txe_cfg_start} +
                          (33'(i_cfd_txe_cfg_num) * 33'(LPARA_EVT_WORDS));
    w_event_span_valid = w_txe_cfg_valid &
                         (w_event_cfg_end_ext <= (33'd1 << PARA_CANFD_MRAM_AW)) &
                         (w_event_end_ext <= (33'd1 << PARA_CANFD_MRAM_AW));
    // Tx event of a successful frame: requested by the element and inside the built RAM
    w_evt_wr_en = (PARA_CANFD_TXEVT_EN == 32'd1) & reg_active_efc;
    w_evt_ram_ok = w_event_span_valid & (w_event_end_ext <= (33'd1 << PARA_CANFD_MRAM_AW));
    // The window closed before the frame started and no other result came with it
    w_res_expired = i_tx_result_valid & reg_active_tt_trigger & i_tx_result_trigger_valid &
                    (i_tx_result_trigger_buf == 6'(reg_active_idx)) &
                    i_tx_result_trigger_expired & ~i_tx_result_trigger_started &
                    ~i_tx_result_success & ~i_tx_result_cancel & ~i_tx_result_err &
                    ~i_tx_result_arb_lost;
  end

  // The soft reset is applied in IDLE; a descriptor is accepted with valid and ready.
  assign w_srst_apply = (reg_state == ENUM_STATE_IDLE) & (i_srst_req_bus | reg_srst_pend);
  assign w_tt_accept = i_tt_trigger_valid_bus & o_tt_trigger_ready_bus;
  assign w_tt_active_hold = reg_active_tt_trigger & (32'(reg_active_idx) < PARA_CANFD_TXBUF_MAX);

  // Sort an accepted trigger descriptor. Only a descriptor whose sequence is current is used; a
  // stale one is a sticky miss. BUG-217: a merged descriptor opens a window; each descriptor of it
  // joins the pending set, or is noted without a miss when its buffer has no request.
  always_comb begin : p_com_tt_desc
    w_tt_win_open = w_tt_accept & i_tt_trigger_merged_bus & w_tt_desc_current & ~w_tt_desc_in_win;
    w_tt_desc_buf_ok = (32'(i_tt_trigger_buf_bus) < PARA_CANFD_TXBUF_MAX);
    w_tt_desc_join = w_tt_accept & w_tt_desc_current & w_tt_desc_buf_ok &
                     (w_req_eff[5'(i_tt_trigger_buf_bus)] |
                      i_cfd_ttb_per_per[5'(i_tt_trigger_buf_bus)]);
    w_tt_desc_nreq = w_tt_accept & ~w_tt_desc_join & w_tt_desc_current & w_tt_desc_buf_ok &
                     (i_tt_trigger_merged_bus | w_tt_desc_in_win);
    w_tt_desc_miss = w_tt_accept & ~w_tt_desc_join & ~w_tt_desc_nreq &
                     (i_tt_trigger_buf_bus < LPARA_TTB_NUM[5:0]);
    w_tt_desc_bit = 32'd1 << i_tt_trigger_buf_bus[4:0];
    w_tt_nreq_bit = w_tt_desc_nreq ? w_tt_desc_bit : 32'd0;
    w_tt_merge_base = reg_tt_merge_mask | (w_tt_desc_join ? w_tt_desc_bit : 32'd0);
    // BUG-217: window end without a started frame: misses for its buffers without request
    w_ttb_miss_base = ((w_tt_win_end & ~reg_tt_win_started) ? reg_tt_win_nreq_mask : 32'd0) |
                      (w_tt_desc_miss ? w_tt_desc_bit : 32'd0);
  end

  // Next value of the per-buffer state without an action of the handler: local state is cleared
  // after the request drops, a pending CSR update is held until the CSR shows it.
  always_comb begin : p_com_buf_base
    w_buf_drop = ~i_cfd_txb_req_req & ~i_cfd_ttb_per_per;
    w_active_bit = (reg_state != ENUM_STATE_IDLE) ? (32'd1 << reg_active_idx) : 32'd0;
    w_cache_valid_base = reg_cache_valid & ~w_buf_drop[PARA_CANFD_TXBUF_MAX-1:0];
    w_confirmed_base = (reg_confirmed & ~w_buf_drop[PARA_CANFD_TXBUF_MAX-1:0]) |
                       i_cfd_txb_trtx_conf[PARA_CANFD_TXBUF_MAX-1:0];
    // BUG-220: also for a periodic buffer
    w_req_clear_base = reg_req_clear_pending & (i_cfd_txb_req_req | ~LPARA_TXBUF_MASK);
    // BUG-208: a cancel without request (not the active frame) is cleared by hardware
    w_cancel_clear_base = (reg_cancel_clear_pending &
                           ((i_cfd_txb_cancel_creq & ~w_buf_drop) | ~LPARA_TXBUF_MASK)) |
                          (i_cfd_txb_cancel_creq & w_buf_drop & ~w_active_bit & LPARA_TXBUF_MASK);
    w_confirm_clear_base = (reg_confirm_clear_pending & ~LPARA_TXBUF_MASK) |
                           (i_cfd_txb_trtx_conf & LPARA_TXBUF_MASK);
  end

  generate
    for (genvar g_rty = 0; g_rty < PARA_CANFD_TXBUF_MAX; g_rty = g_rty + 1) begin : gen_retry_base
      // The retry count of a buffer restarts when its request drops.
      assign w_retry_count_base[g_rty] = w_buf_drop[g_rty] ? 8'd0 : reg_retry_count[g_rty];
    end
  endgenerate

  // Wrap-safe software read pointer of the event FIFO after an acknowledge.
  always_comb begin : p_com_txe_gidx
    w_txe_gidx_base = reg_txe_gidx;
    if (w_event_pop_valid)
      w_txe_gidx_base = (i_cfd_txe_ack_ack_idx == (i_cfd_txe_cfg_num - 6'd1)) ?
                        6'd0 : (i_cfd_txe_ack_ack_idx + 6'd1);
  end

  // An index that does not fit the configured size restarts at 0 (BUG-656)
  assign w_fifo_pidx_norm = (reg_fifo_pidx < i_cfd_txb_cfg_fifo_num) ? reg_fifo_pidx : 6'd0;
  assign w_fifo_gidx_norm = (reg_fifo_gidx < i_cfd_txb_cfg_fifo_num) ? reg_fifo_gidx : 6'd0;
  // An index or a fill level outside the configured size empties the Tx event FIFO (BUG-656)
  assign w_txe_idx_bad = (reg_txe_pidx >= i_cfd_txe_cfg_num) | (reg_txe_gidx >= i_cfd_txe_cfg_num) |
                         (reg_txe_fill > i_cfd_txe_cfg_num);
  // The put index follows the newly asserted FIFO-buffer requests.
  assign w_fifo_pidx_base = w_fifo_nxt_pidx;
  // BUG-619: the get index moves over FIFO buffers without a request (HDS 10.12.8), so a buffer
  // that left the FIFO without success (cancel, retry limit, dar) and is requested again does not
  // overtake older requests
  // An empty FIFO restarts at the put index, so that the next requests leave in ring order (BUG-655)
  assign w_fifo_gidx_base = (~i_cfd_txb_cfg_qmode & (w_fifo_used_count == 6'd0)) ? w_fifo_pidx_base :
                            (~i_cfd_txb_cfg_qmode & w_fifo_head_valid &
                             ~w_req_eff[5'(i_cfd_txb_cfg_ded_num + w_fifo_gidx_norm)]) ?
                            (6'(w_fifo_head_idx) - i_cfd_txb_cfg_ded_num) : w_fifo_gidx_norm;

  // The one-clock reset pulse is kept until the handler is idle, so that it is not lost when a
  // frame or a request is being handled at that clock (the reset waits for the frame to end).
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_srst_pend
    if (!i_rst_n_bus) begin
      reg_srst_pend <= 1'b0;
    end else begin
      reg_srst_pend <= (i_srst_req_bus | reg_srst_pend) & (reg_state != ENUM_STATE_IDLE);
    end
  end

  // BUG-217: tracked merged window and its buffers without a request.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_tt_win
    if (!i_rst_n_bus) begin
      reg_tt_win_valid <= 1'b0;
      reg_tt_win_nreq_mask <= '0;
    end else begin
      // A new window replaces the old one; the soft reset has priority over both.
      reg_tt_win_valid <= ~w_srst_apply & (w_tt_win_open | (reg_tt_win_valid & ~w_tt_win_end));
      reg_tt_win_nreq_mask <= w_srst_apply ? 32'd0 :
                              (w_tt_nreq_bit |
                               ((w_tt_win_open | w_tt_win_end) ? 32'd0 : reg_tt_win_nreq_mask));
    end
  end

  // Sequence of the tracked window, and whether a frame of it started.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_tt_win_started
    if (!i_rst_n_bus) begin
      reg_tt_win_seq <= '0;
      reg_tt_win_started <= 1'b0;
    end else if (w_tt_win_open) begin
      reg_tt_win_seq <= i_tt_trigger_window_seq_bus;
      reg_tt_win_started <= 1'b0;
    end else if ((reg_active_tt_started || w_tt_res_started) && reg_active_tt_merged &&
                 reg_tt_win_valid && (reg_active_tt_seq == reg_tt_win_seq)) begin
      reg_tt_win_started <= 1'b1;
    end
  end

  // Kind and sequence of the pending trigger window.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_tt_pend
    if (!i_rst_n_bus) begin
      reg_tt_trigger_merged <= 1'b0;
      reg_tt_trigger_seq <= '0;
    end else if (w_tt_desc_join) begin
      reg_tt_trigger_merged <= i_tt_trigger_merged_bus | w_tt_desc_in_win;
      reg_tt_trigger_seq <= i_tt_trigger_window_seq_bus;
    end
  end

  // Own request caching, candidate fetch, frame handoff, retry disposition, and Tx-event writes.
  always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_canfd_txh
    if (!i_rst_n_bus) begin
      reg_state <= ENUM_STATE_IDLE;
      reg_cache_valid <= '0;
      reg_confirmed <= '0;
      reg_req_clear_pending <= '0;
      reg_cancel_clear_pending <= '0;
      reg_confirm_clear_pending <= '0;
      reg_done_set <= '0;
      reg_cdone_set <= '0;
      reg_fail_set <= '0;
      reg_srst_clear <= 1'b0;
      reg_req_prev <= '0;
      reg_tx_frame <= '0;
      reg_active_idx <= '0;
      reg_cache_idx <= '0;
      reg_fifo_pidx <= '0;
      reg_fifo_gidx <= '0;
      reg_txe_pidx <= '0;
      reg_txe_gidx <= '0;
      reg_txe_fill <= '0;
      reg_element_base <= '0;
      reg_event_base <= '0;
      reg_payload_words <= '0;
      reg_payload_word_idx <= '0;
      reg_payload_last_bytes <= '0;
      reg_event_word0 <= '0;
      reg_event_word1 <= '0;
      reg_event_word2 <= '0;
      reg_active_header0 <= '0;
      reg_active_retry_code <= '0;
      reg_active_efc <= 1'b0;
      reg_active_fmt_dlc <= '0;
      reg_active_mm <= '0;
      reg_late_cancel <= '0;
      reg_tt_merge_mask <= '0;
      reg_active_tt_trigger <= 1'b0;
      reg_active_tt_merged <= 1'b0;
      reg_active_tt_seq <= '0;
      reg_active_tt_started <= 1'b0;
      reg_ttb_miss_set <= '0;
      reg_evt_tx_done <= 1'b0;
      reg_evt_tx_can <= 1'b0;
      reg_evt_txe_new <= 1'b0;
      reg_evt_txe_watermark <= 1'b0;
      reg_evt_txe_full <= 1'b0;
      reg_evt_txe_lost <= 1'b0;
      reg_evt_ram_flt <= 1'b0;
      reg_fault_addr <= '0;
      for (int unsigned w_reset_idx = 0; w_reset_idx < PARA_CANFD_TXBUF_MAX; w_reset_idx++) begin
        reg_header0[w_reset_idx] <= '0;
        reg_header1[w_reset_idx] <= '0;
        reg_key_par0[w_reset_idx] <= 1'b0;
        reg_key_par1[w_reset_idx] <= 1'b0;
        reg_retry_count[w_reset_idx] <= '0;
      end
    end else begin
      reg_req_prev <= i_cfd_txb_req_req;
      reg_evt_tx_done <= 1'b0;
      reg_evt_tx_can <= 1'b0;
      reg_evt_txe_new <= 1'b0;
      reg_evt_txe_watermark <= 1'b0;
      reg_evt_txe_full <= 1'b0;
      reg_evt_txe_lost <= 1'b0;
      reg_evt_ram_flt <= 1'b0;
      reg_done_set <= '0;
      reg_cdone_set <= '0;
      reg_fail_set <= '0;
      reg_srst_clear <= 1'b0;
      // Without PARA_CANFD_TXEVT_EN the event record is never written: load the reset value in
      // every clock so that the registers stay flip-flops with a constant input (no reset-only
      // register, no latch at elaboration).
      reg_event_base <= (PARA_CANFD_TXEVT_EN == 32'd1) ? reg_event_base : 32'd0;
      reg_event_word0 <= (PARA_CANFD_TXEVT_EN == 32'd1) ? reg_event_word0 : 32'd0;
      reg_event_word1 <= (PARA_CANFD_TXEVT_EN == 32'd1) ? reg_event_word1 : 32'd0;
      reg_event_word2 <= (PARA_CANFD_TXEVT_EN == 32'd1) ? reg_event_word2 : 32'd0;
      // Values without an action of the handler; an action of the state machine below has priority.
      reg_ttb_miss_set <= w_ttb_miss_base;
      reg_tt_merge_mask <= w_tt_merge_base;
      reg_cache_valid <= w_cache_valid_base;
      reg_confirmed <= w_confirmed_base;
      reg_retry_count <= w_retry_count_base;
      reg_req_clear_pending <= w_req_clear_base;
      reg_cancel_clear_pending <= w_cancel_clear_base;
      reg_confirm_clear_pending <= w_confirm_clear_base;
      reg_txe_gidx <= w_txe_gidx_base;
      reg_txe_fill <= (w_event_pop_valid | w_event_push) ? w_txe_fill_nxt : reg_txe_fill;
      reg_fifo_pidx <= w_fifo_pidx_base;
      reg_fifo_gidx <= w_fifo_gidx_base;
      if (w_txe_idx_bad) begin
        reg_txe_pidx <= '0;
        reg_txe_gidx <= '0;
        reg_txe_fill <= '0;
      end

      casez (reg_state)
        ENUM_STATE_IDLE: begin
          reg_late_cancel <= '0;
          casez ({(i_srst_req_bus | reg_srst_pend), (reg_active_tt_trigger & w_tt_active_expired),
                  (w_tt_trigger_pending & w_tt_pending_expired),
                  // BUG-658: no header read starts while the software reset waits for this handler
                  w_cancel_scan_valid, (w_req_scan_valid & ~i_srst_busy_bus),
                  (w_selected_valid & w_tx_gate)})
            6'b1?????: begin
              reg_cache_valid <= '0;
              reg_confirmed <= '0;
              reg_tt_merge_mask <= '0;
              reg_active_tt_trigger <= 1'b0;
              reg_active_tt_started <= 1'b0;
              for (int unsigned w_srst_idx = 0; w_srst_idx < PARA_CANFD_TXBUF_MAX; w_srst_idx++)
                reg_retry_count[w_srst_idx] <= '0;
              reg_fifo_pidx <= '0;
              reg_fifo_gidx <= '0;
              reg_txe_pidx <= '0;
              reg_txe_gidx <= '0;
              reg_txe_fill <= '0;
              // The request, cancel, confirm, done, cancel-done and fail flags of the buffers are
              // cleared through the hardware write of the CSR (section 10.10)
              reg_srst_clear <= 1'b1;
              for (int unsigned w_srst_clr = 0; w_srst_clr < PARA_CANFD_TXBUF_MAX; w_srst_clr++) begin
                reg_req_clear_pending[w_srst_clr] <= 1'b1;
                reg_cancel_clear_pending[w_srst_clr] <= 1'b1;
                reg_confirm_clear_pending[w_srst_clr] <= 1'b1;
              end
            end
            6'b01????: begin
              if (!reg_active_tt_started && !(reg_active_tt_merged && reg_tt_win_started))
                reg_ttb_miss_set[5'(reg_active_idx)] <= 1'b1;
              reg_active_tt_trigger <= 1'b0;
              reg_active_tt_started <= 1'b0;
              reg_retry_count[reg_active_idx] <= '0;
            end
            6'b001???: begin
              reg_ttb_miss_set <= w_ttb_miss_base | w_tt_pend_miss_vec;
              reg_tt_merge_mask <= '0;
            end
            6'b0001??: begin
              reg_req_clear_pending[5'(w_cancel_scan_idx)] <= 1'b1;
              reg_cancel_clear_pending[5'(w_cancel_scan_idx)] <= 1'b1;
              reg_cache_valid[w_cancel_scan_idx] <= 1'b0;
              reg_confirmed[w_cancel_scan_idx] <= 1'b0;
              reg_tt_merge_mask[5'(w_cancel_scan_idx)] <= 1'b0;
              if (reg_active_tt_trigger &&
                  (reg_active_idx == w_cancel_scan_idx)) begin
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
              end
              reg_cdone_set[5'(w_cancel_scan_idx)] <= 1'b1;
              if (i_cfd_txb_cie_canc_ie[5'(w_cancel_scan_idx)])
                reg_evt_tx_can <= 1'b1;
            end
            6'b00001?: begin
              reg_cache_idx <= w_req_scan_idx;
              reg_element_base <= 32'(w_req_base_ext);
              if (!w_cfg_span_valid ||
                  (w_req_end_ext > (33'd1 << PARA_CANFD_MRAM_AW))) begin
                reg_req_clear_pending[5'(w_req_scan_idx)] <= 1'b1;
                reg_cache_valid[w_req_scan_idx] <= 1'b0;
                reg_cdone_set[5'(w_req_scan_idx)] <= 1'b1;
                reg_evt_ram_flt <= 1'b1;
                reg_fault_addr <= 32'(w_req_base_ext);
                if (i_cfd_txb_cie_canc_ie[5'(w_req_scan_idx)])
                  reg_evt_tx_can <= 1'b1;
              end else begin
                reg_state <= ENUM_STATE_CACHE_W0_REQ;
              end
            end
            6'b000001: begin
              reg_active_idx <= w_selected_idx;
              reg_active_header0 <= reg_header0[w_selected_idx];
              reg_active_retry_code <= reg_header1[w_selected_idx][26:24];
              reg_active_efc <= reg_header1[w_selected_idx][23];
              reg_active_fmt_dlc <= reg_header1[w_selected_idx][21:16];
              reg_active_mm <= reg_header1[w_selected_idx][15:0];
              if (w_tt_trigger_pending && reg_tt_merge_mask[5'(w_selected_idx)]) begin
                // BUG-217: the winner leaves the set; the others stay pending in the window
                reg_active_tt_trigger <= 1'b1;
                reg_active_tt_merged <= reg_tt_trigger_merged;
                reg_active_tt_seq <= reg_tt_trigger_seq;
                reg_active_tt_started <= 1'b0;
                reg_tt_merge_mask[5'(w_selected_idx)] <= 1'b0;
              end else if (!reg_active_tt_trigger) begin
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_merged <= 1'b0;
                reg_active_tt_seq <= '0;
                reg_active_tt_started <= 1'b0;
              end
              reg_element_base <= 32'(w_selected_base_ext);
              reg_payload_words <= 6'((w_selected_payload_bytes + LPARA_BYTE_ROUND[6:0]) >>
                                      LPARA_BYTE_SHIFT);
              reg_payload_word_idx <= '0;
              reg_payload_last_bytes <= w_selected_payload_bytes[1:0];
              reg_tx_frame <= '0;
              reg_tx_frame[31:0] <= reg_header0[w_selected_idx];
              reg_tx_frame[63:32] <= {reg_header1[w_selected_idx][31:20], w_selected_payload_dlc,
                                       reg_header1[w_selected_idx][15:0]};
              if ((reg_header1[w_selected_idx][22] == 1'b1) &&
                  !reg_confirmed[w_selected_idx] && i_cfd_txb_trtx_conf[5'(w_selected_idx)]) begin
                reg_confirmed[w_selected_idx] <= 1'b1;
                reg_confirm_clear_pending[5'(w_selected_idx)] <= 1'b1;
              end
              if (w_selected_base_ext[32] ||
                  ((w_selected_base_ext + 33'(w_element_words_cfg)) >
                   (33'd1 << PARA_CANFD_MRAM_AW))) begin
                reg_req_clear_pending[5'(w_selected_idx)] <= 1'b1;
                reg_cdone_set[5'(w_selected_idx)] <= 1'b1;
                reg_cache_valid[w_selected_idx] <= 1'b0;
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
                reg_evt_ram_flt <= 1'b1;
                reg_fault_addr <= 32'(w_selected_base_ext);
                // BUG-613: cancelled before start (HDS 10.12.5 step 3)
                if (i_cfd_txb_cie_canc_ie[5'(w_selected_idx)])
                  reg_evt_tx_can <= 1'b1;
                reg_state <= ENUM_STATE_IDLE;
              end else if (w_selected_payload_bytes == 7'd0)
                reg_state <= ENUM_STATE_SEND;
              else
                reg_state <= ENUM_STATE_FETCH_REQ;
            end
            default: begin
              reg_state <= reg_state;
            end
          endcase
        end

        ENUM_STATE_CACHE_W0_REQ: reg_state <= ENUM_STATE_CACHE_W0_WAIT;
        ENUM_STATE_CACHE_W0_WAIT: begin
          casez ({i_tx_ram_ack, i_tx_ram_err, w_tt_pending_expired,
                  i_cfd_txb_cancel_creq[5'(reg_cache_idx)]})
            4'b11??: begin
              if (w_tt_pending_expired) begin
                reg_ttb_miss_set <= w_ttb_miss_base | w_tt_pend_miss_vec;
                reg_tt_merge_mask <= '0;
              end else begin
                reg_tt_merge_mask[5'(reg_cache_idx)] <= 1'b0;
              end
              reg_req_clear_pending[5'(reg_cache_idx)] <= 1'b1;
              reg_cdone_set[5'(reg_cache_idx)] <= 1'b1;
              reg_cache_valid[reg_cache_idx] <= 1'b0;
              reg_evt_ram_flt <= 1'b1;
              reg_fault_addr <= reg_element_base;
              if (i_cfd_txb_cie_canc_ie[5'(reg_cache_idx)])
                reg_evt_tx_can <= 1'b1;
              reg_active_tt_trigger <= 1'b0;
              reg_active_tt_started <= 1'b0;
              reg_state <= ENUM_STATE_IDLE;
            end
            4'b101?: begin
              reg_ttb_miss_set <= w_ttb_miss_base | w_tt_pend_miss_vec;
              reg_tt_merge_mask <= '0;
              reg_state <= ENUM_STATE_IDLE;
            end
            4'b1001: begin
              reg_req_clear_pending[5'(reg_cache_idx)] <= 1'b1;
              reg_cancel_clear_pending[5'(reg_cache_idx)] <= 1'b1;
              reg_cdone_set[5'(reg_cache_idx)] <= 1'b1;
              reg_cache_valid[reg_cache_idx] <= 1'b0;
              if (i_cfd_txb_cie_canc_ie[5'(reg_cache_idx)])
                reg_evt_tx_can <= 1'b1;
              reg_state <= ENUM_STATE_IDLE;
            end
            4'b1000: begin
              reg_header0[reg_cache_idx] <= i_tx_ram_rdata;
              reg_key_par0[reg_cache_idx] <= ^i_tx_ram_rdata;
              reg_state <= ENUM_STATE_CACHE_W1_REQ;
            end
            default: begin
              reg_state <= ENUM_STATE_CACHE_W0_WAIT;
            end
          endcase
        end
        ENUM_STATE_CACHE_W1_REQ: reg_state <= ENUM_STATE_CACHE_W1_WAIT;
        ENUM_STATE_CACHE_W1_WAIT: begin
          if (i_tx_ram_ack) begin
            casez ({i_tx_ram_err, i_cfd_txb_cancel_creq[5'(reg_cache_idx)],
                    w_tt_pending_expired,
                    (i_cfd_txb_req_req[5'(reg_cache_idx)] | i_cfd_ttb_per_per[5'(reg_cache_idx)])})
              4'b1???: begin
                if (w_tt_pending_expired) begin
                  reg_ttb_miss_set <= w_ttb_miss_base | w_tt_pend_miss_vec;
                  reg_tt_merge_mask <= '0;
                end else begin
                  reg_tt_merge_mask[5'(reg_cache_idx)] <= 1'b0;
                end
                reg_req_clear_pending[5'(reg_cache_idx)] <= 1'b1;
                reg_cdone_set[5'(reg_cache_idx)] <= 1'b1;
                reg_cache_valid[reg_cache_idx] <= 1'b0;
                reg_evt_ram_flt <= 1'b1;
                reg_fault_addr <= reg_element_base + 32'd1;
                if (i_cfd_txb_cie_canc_ie[5'(reg_cache_idx)])
                  reg_evt_tx_can <= 1'b1;
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
                reg_state <= ENUM_STATE_IDLE;
              end
              4'b01??: begin
                reg_req_clear_pending[5'(reg_cache_idx)] <= 1'b1;
                reg_cancel_clear_pending[5'(reg_cache_idx)] <= 1'b1;
                reg_cdone_set[5'(reg_cache_idx)] <= 1'b1;
                reg_cache_valid[reg_cache_idx] <= 1'b0;
                if (i_cfd_txb_cie_canc_ie[5'(reg_cache_idx)])
                  reg_evt_tx_can <= 1'b1;
                reg_tt_merge_mask[5'(reg_cache_idx)] <= 1'b0;
                reg_state <= ENUM_STATE_IDLE;
              end
              4'b001?: begin
                reg_ttb_miss_set <= w_ttb_miss_base | w_tt_pend_miss_vec;
                reg_tt_merge_mask <= '0;
                reg_state <= ENUM_STATE_IDLE;
              end
              4'b0001: begin
                reg_header1[reg_cache_idx] <= i_tx_ram_rdata;
                reg_key_par1[reg_cache_idx] <= ^i_tx_ram_rdata;
                reg_cache_valid[reg_cache_idx] <= 1'b1;
                reg_confirmed[reg_cache_idx] <= ~i_tx_ram_rdata[22] |
                                                 (PARA_CANFD_TRTX_EN == 32'd0) |
                                                 i_cfd_txb_trtx_conf[5'(reg_cache_idx)];
                reg_state <= ENUM_STATE_IDLE;
              end
              default: reg_state <= ENUM_STATE_IDLE;
            endcase
          end
        end

        ENUM_STATE_FETCH_REQ: reg_state <= ENUM_STATE_FETCH_WAIT;
        ENUM_STATE_FETCH_WAIT: begin
          if (i_tx_ram_ack) begin
            casez ({i_tx_ram_err, (reg_active_tt_trigger & w_tt_active_expired),
                    i_cfd_txb_cancel_creq[5'(reg_active_idx)]})
              3'b1??: begin
                if (reg_active_tt_trigger && w_tt_active_expired &&
                    !reg_active_tt_started && !(reg_active_tt_merged && reg_tt_win_started))
                  reg_ttb_miss_set[5'(reg_active_idx)] <= 1'b1;
                reg_req_clear_pending[5'(reg_active_idx)] <= 1'b1;
                reg_cdone_set[5'(reg_active_idx)] <= 1'b1;
                reg_cache_valid[reg_active_idx] <= 1'b0;
                reg_evt_ram_flt <= 1'b1;
                reg_fault_addr <= reg_element_base + LPARA_TXB_HDR_WORDS + {26'd0, reg_payload_word_idx};
                if (i_cfd_txb_cie_canc_ie[5'(reg_active_idx)])
                  reg_evt_tx_can <= 1'b1;
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
                reg_state <= ENUM_STATE_IDLE;
              end
              3'b01?: begin
                if (!reg_active_tt_started && !(reg_active_tt_merged && reg_tt_win_started))
                  reg_ttb_miss_set[5'(reg_active_idx)] <= 1'b1;
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
                reg_retry_count[reg_active_idx] <= '0;
                reg_state <= ENUM_STATE_IDLE;
              end
              3'b001: begin
                reg_req_clear_pending[5'(reg_active_idx)] <= 1'b1;
                reg_cancel_clear_pending[5'(reg_active_idx)] <= 1'b1;
                reg_cdone_set[5'(reg_active_idx)] <= 1'b1;
                reg_cache_valid[reg_active_idx] <= 1'b0;
                reg_confirmed[reg_active_idx] <= 1'b0;
                if (i_cfd_txb_cie_canc_ie[5'(reg_active_idx)])
                  reg_evt_tx_can <= 1'b1;
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
                reg_state <= ENUM_STATE_IDLE;
              end
              3'b000: begin
                // BUG-216: bytes after the DLC in the last word are zero (REQ-MSG-021)
                reg_tx_frame[LPARA_FRAME_DATA_LSB + (reg_payload_word_idx * LPARA_WORD_W) +:
                             LPARA_WORD_W] <= i_tx_ram_rdata & w_last_word_mask;
                if ((reg_payload_word_idx + 6'd1) >= reg_payload_words)
                  reg_state <= ENUM_STATE_SEND;
                else begin
                  reg_payload_word_idx <= reg_payload_word_idx + 6'd1;
                  reg_state <= ENUM_STATE_FETCH_REQ;
                end
              end
              default: reg_state <= reg_state;
            endcase
          end
        end

        ENUM_STATE_SEND: begin
          if (reg_active_tt_trigger && w_tt_active_expired) begin
            if (!reg_active_tt_started && !(reg_active_tt_merged && reg_tt_win_started))
              reg_ttb_miss_set[5'(reg_active_idx)] <= 1'b1;
            reg_active_tt_trigger <= 1'b0;
            reg_active_tt_started <= 1'b0;
            reg_retry_count[reg_active_idx] <= '0;
            reg_state <= ENUM_STATE_IDLE;
          end else if (i_cfd_txb_cancel_creq[5'(reg_active_idx)]) begin
            reg_late_cancel[reg_active_idx] <= 1'b1;
            reg_cancel_clear_pending[5'(reg_active_idx)] <= 1'b1;
          end
          if (o_tx_frame_valid_bus && i_tx_frame_ready_bus) begin
            reg_state <= ENUM_STATE_RESULT;
          end
        end

        ENUM_STATE_RESULT: begin
          if (i_cfd_txb_cancel_creq[5'(reg_active_idx)]) begin
            reg_late_cancel[reg_active_idx] <= 1'b1;
            reg_cancel_clear_pending[5'(reg_active_idx)] <= 1'b1;
          end
          if (w_tt_res_started)
            reg_active_tt_started <= 1'b1;
          casez ({w_res_expired, i_tx_result_valid, i_tx_result_success, i_tx_result_cancel,
                  i_tx_result_err, i_tx_result_arb_lost})
            6'b1?????: begin
              if (!reg_active_tt_started && !(reg_active_tt_merged && reg_tt_win_started))
                reg_ttb_miss_set[5'(reg_active_idx)] <= 1'b1;
              reg_active_tt_trigger <= 1'b0;
              reg_active_tt_started <= 1'b0;
              reg_retry_count[reg_active_idx] <= '0;
              reg_state <= ENUM_STATE_IDLE;
            end
            6'b011000: begin
              reg_active_tt_trigger <= 1'b0;
              reg_active_tt_started <= 1'b0;
              // A periodic buffer keeps its request (REQ-TT-009)
              if (!i_cfd_ttb_per_per[5'(reg_active_idx)])
                reg_req_clear_pending[5'(reg_active_idx)] <= 1'b1;
              reg_cache_valid[reg_active_idx] <= 1'b0;
              reg_confirmed[reg_active_idx] <= 1'b0;
              reg_retry_count[reg_active_idx] <= '0;
              reg_done_set[5'(reg_active_idx)] <= 1'b1;
              if (i_cfd_txb_ie_done_ie[5'(reg_active_idx)])
                reg_evt_tx_done <= 1'b1;
              if ((6'(reg_active_idx) >= i_cfd_txb_cfg_ded_num) && !i_cfd_txb_cfg_qmode &&
                  (i_cfd_txb_cfg_fifo_num != 6'd0)) begin
                if ((6'(reg_active_idx) - i_cfd_txb_cfg_ded_num + 6'd1) >= i_cfd_txb_cfg_fifo_num)
                  reg_fifo_gidx <= '0;
                else
                  reg_fifo_gidx <= 6'(reg_active_idx) - i_cfd_txb_cfg_ded_num + 6'd1;
              end
              casez ({w_evt_wr_en, w_event_space, w_evt_ram_ok})
                3'b10?: begin
                  reg_evt_txe_lost <= 1'b1;
                  reg_evt_txe_full <= (i_cfd_txe_cfg_num != 6'd0) &
                                      (reg_txe_fill >= i_cfd_txe_cfg_num);
                  reg_state <= ENUM_STATE_IDLE;
                end
                3'b110: begin
                  reg_evt_txe_lost <= 1'b1;
                  reg_evt_ram_flt <= 1'b1;
                  reg_fault_addr <= 32'(w_event_base_ext);
                  reg_state <= ENUM_STATE_IDLE;
                end
                3'b111: begin
                  reg_event_base <= 32'(w_event_base_ext);
                  reg_event_word0 <= reg_active_header0;
                  reg_event_word1 <= {8'd0,
                                      ((reg_late_cancel[reg_active_idx] ||
                                        i_cfd_txb_cancel_creq[5'(reg_active_idx)]) ? 2'b10 : 2'b01),
                                      reg_active_fmt_dlc,
                                      (i_cfd_txe_cfg_mm16 ? reg_active_mm :
                                       {8'd0, reg_active_mm[7:0]})};
                  reg_event_word2 <= i_tx_result_timestamp;
                  reg_state <= ENUM_STATE_EVT_W0_REQ;
                end
                default: begin
                  reg_state <= ENUM_STATE_IDLE;
                end
              endcase
            end
            6'b010100: begin
              reg_active_tt_trigger <= 1'b0;
              reg_active_tt_started <= 1'b0;
              reg_req_clear_pending[5'(reg_active_idx)] <= 1'b1;
              reg_cancel_clear_pending[5'(reg_active_idx)] <= 1'b1;
              reg_cache_valid[reg_active_idx] <= 1'b0;
              reg_confirmed[reg_active_idx] <= 1'b0;
              reg_cdone_set[5'(reg_active_idx)] <= 1'b1;
              if (i_cfd_txb_cie_canc_ie[5'(reg_active_idx)])
                reg_evt_tx_can <= 1'b1;
              reg_state <= ENUM_STATE_IDLE;
            end
            // DEC-091: late cancellation reports cancellation and suppresses retry.
            6'b010010: begin
              casez ({w_tx_late_cancel, w_tt_no_retry, w_tx_retry_limit_hit})
                3'b1??: begin
                  reg_active_tt_trigger <= 1'b0;
                  reg_active_tt_started <= 1'b0;
                  reg_req_clear_pending[5'(reg_active_idx)] <= 1'b1;
                  reg_cancel_clear_pending[5'(reg_active_idx)] <= 1'b1;
                  reg_cache_valid[reg_active_idx] <= 1'b0;
                  reg_confirmed[reg_active_idx] <= 1'b0;
                  reg_retry_count[reg_active_idx] <= '0;
                  reg_cdone_set[5'(reg_active_idx)] <= 1'b1;
                  if (i_cfd_txb_cie_canc_ie[5'(reg_active_idx)])
                    reg_evt_tx_can <= 1'b1;
                  reg_state <= ENUM_STATE_IDLE;
                end
                3'b01?: begin
                  reg_active_tt_trigger <= 1'b0;
                  reg_active_tt_started <= 1'b0;
                  reg_retry_count[reg_active_idx] <= '0;
                  reg_state <= ENUM_STATE_IDLE;
                end
                3'b001: begin
                  reg_active_tt_trigger <= 1'b0;
                  reg_active_tt_started <= 1'b0;
                  reg_req_clear_pending[5'(reg_active_idx)] <= 1'b1;
                  reg_cache_valid[reg_active_idx] <= 1'b0;
                  reg_confirmed[reg_active_idx] <= 1'b0;
                  reg_retry_count[reg_active_idx] <= '0;
                  reg_cdone_set[5'(reg_active_idx)] <= 1'b1;
                  reg_fail_set[5'(reg_active_idx)] <= 1'b1;
                  if (i_cfd_txb_cie_canc_ie[5'(reg_active_idx)])
                    reg_evt_tx_can <= 1'b1;
                  reg_state <= ENUM_STATE_IDLE;
                end
                3'b000: begin
                  reg_retry_count[reg_active_idx] <= reg_retry_count[reg_active_idx] + 8'd1;
                  reg_state <= ENUM_STATE_IDLE;
                end
                default: reg_state <= reg_state;
              endcase
            end
            // Arbitration loss is not a protocol error. Replay only after TXH decides.
            6'b010001: begin
              if (reg_late_cancel[reg_active_idx] ||
                  i_cfd_txb_cancel_creq[5'(reg_active_idx)] || i_cfd_ctrl_dar) begin
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
                reg_req_clear_pending[5'(reg_active_idx)] <= 1'b1;
                reg_cancel_clear_pending[5'(reg_active_idx)] <= 1'b1;
                reg_cache_valid[reg_active_idx] <= 1'b0;
                reg_confirmed[reg_active_idx] <= 1'b0;
                reg_retry_count[reg_active_idx] <= '0;
                reg_cdone_set[5'(reg_active_idx)] <= 1'b1;
                if (i_cfd_txb_cie_canc_ie[5'(reg_active_idx)])
                  reg_evt_tx_can <= 1'b1;
                reg_state <= ENUM_STATE_IDLE;
              end else if (w_tt_no_retry) begin
                reg_active_tt_trigger <= 1'b0;
                reg_active_tt_started <= 1'b0;
                reg_retry_count[reg_active_idx] <= '0;
                reg_state <= ENUM_STATE_IDLE;
              end else begin
                // Preserve the selected frame and retry count; BSP accepts it after bus idle.
                reg_state <= ENUM_STATE_SEND;
              end
            end
            default: begin
              reg_state <= reg_state;
            end
          endcase
        end

        ENUM_STATE_EVT_W0_REQ: reg_state <= ENUM_STATE_EVT_W0_WAIT;
        ENUM_STATE_EVT_W0_WAIT: begin
          if (i_tx_ram_ack) begin
            if (i_tx_ram_err) begin
              reg_evt_txe_lost <= 1'b1;
              reg_evt_ram_flt <= 1'b1;
              reg_fault_addr <= reg_event_base;
              reg_state <= ENUM_STATE_IDLE;
            end else
              reg_state <= ENUM_STATE_EVT_W1_REQ;
          end
        end
        ENUM_STATE_EVT_W1_REQ: reg_state <= ENUM_STATE_EVT_W1_WAIT;
        ENUM_STATE_EVT_W1_WAIT: begin
          if (i_tx_ram_ack) begin
            if (i_tx_ram_err) begin
              reg_evt_txe_lost <= 1'b1;
              reg_evt_ram_flt <= 1'b1;
              reg_fault_addr <= reg_event_base + 32'd1;
              reg_state <= ENUM_STATE_IDLE;
            end else
              reg_state <= ENUM_STATE_EVT_W2_REQ;
          end
        end
        ENUM_STATE_EVT_W2_REQ: reg_state <= ENUM_STATE_EVT_W2_WAIT;
        ENUM_STATE_EVT_W2_WAIT: begin
          if (i_tx_ram_ack) begin
            if (i_tx_ram_err) begin
              reg_evt_txe_lost <= 1'b1;
              reg_evt_ram_flt <= 1'b1;
              reg_fault_addr <= reg_event_base + LPARA_EVT_TS_OFFSET;
            end else begin
              reg_evt_txe_new <= 1'b1;
              if (reg_txe_pidx == (i_cfd_txe_cfg_num - 6'd1))
                reg_txe_pidx <= '0;
              else
                reg_txe_pidx <= reg_txe_pidx + 6'd1;
              // BUG-201: the events use the fill after a software acknowledge of the same clock
              if ((w_txe_fill_nxt >= i_cfd_txe_cfg_wm) &&
                  (i_cfd_txe_cfg_wm != 6'd0) && (reg_txe_fill < i_cfd_txe_cfg_wm))
                reg_evt_txe_watermark <= 1'b1;
              if (w_txe_fill_nxt >= i_cfd_txe_cfg_num)
                reg_evt_txe_full <= 1'b1;
            end
            reg_state <= ENUM_STATE_IDLE;
          end
        end
        default: begin   // COV: unused state code 15 (the FSM has 15 states)
          reg_state <= ENUM_STATE_IDLE;
          reg_cache_valid <= '0;
        end
      endcase
    end
  end

endmodule

/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : TTCAN product-profile time base, trigger-cache loader, schedule
 *                sequencer, application watchdog and direct reference-frame source.
 * HDS           : REQ-TT-001..021, CDC-014..017, DEC-064, DEC-093..103, DEC-112, DEC-113
 */
`timescale 1ns/1ps

module m_canfd_tt #(
  // Parameter Description: maximum CAN payload bytes in the shared frame record.
  // Parameter values: 8, 12, 16, 20, 24, 32, 48, or 64; default is 64.
  // Parameter unit: byte
  parameter logic [31:0] PARA_CANFD_DATA_MAX = 32'd64,
  // Parameter Description: implemented Tx-buffer count.
  // Parameter values: 1 through 32; default is 32.
  // Parameter unit: buffer
  parameter logic [31:0] PARA_CANFD_TXBUF_MAX = 32'd32,
  // Parameter Description: implemented dedicated Rx-buffer count.
  // Parameter values: 1 through 64; default is 64.
  // Parameter unit: buffer
  parameter logic [31:0] PARA_CANFD_RXBUF_MAX = 32'd64,
  // Parameter Description: maximum number of trigger-list words cached in the CAN domain.
  // Parameter values: 1 through 64; default is 64.
  // Parameter unit: word
  parameter logic [31:0] PARA_CANFD_TRIG_NUM = 32'd64,
  // Parameter Description: build the parity bit of each trigger cache word (safety mechanism SM-13, TBD-060, REQ-SAFE-008).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_TRG_BUILD = 32'd0,
  // Parameter Description: build the sanity check of the trigger read (safety mechanism SM-16 (a), TBD-060, REQ-SAFE-012).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_SAN_BUILD = 32'd0,
  // Parameter Description: build the TTCAN product-profile block.
  // Parameter values: 0 = disabled, 1 = enabled; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TT_EN = 32'd0,
  // Parameter Description: build level-2 global-time fields in reference frames.
  // Parameter values: 0 = disabled, 1 = enabled; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TT_L2_EN = 32'd0,
  // Parameter Description: build external time-master synchronization commands.
  // Parameter values: 0 = disabled, 1 = enabled; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TT_EXTSYNC_EN = 32'd0,
  // Parameter Description: select the synchronizer-cell implementation for TT pins.
  // Parameter values: 0 = generic DFFs; 1 = VLSIT 2-FF cell; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_CELL_TYPE = 32'd0,
  localparam logic [31:0] LPARA_FRAME_WORDS = 32'd4 + (PARA_CANFD_DATA_MAX / 32'd4),
  localparam logic [31:0] LPARA_FRAME_W = LPARA_FRAME_WORDS * 32'd32,
  localparam logic [31:0] LPARA_TRIG_IDX_W = (PARA_CANFD_TRIG_NUM <= 32'd2) ?
                                             32'd1 : $clog2(PARA_CANFD_TRIG_NUM),
  localparam logic [31:0] LPARA_TTB_IDX_W = (PARA_CANFD_TXBUF_MAX <= 32'd2) ?
                                            32'd1 : $clog2(PARA_CANFD_TXBUF_MAX),
  // Width of the per-buffer Rx activity vector: at least one bit, so that PARA_CANFD_RXBUF_MAX = 0 (no dedicated Rx buffer,
  // a legal value) elaborates; with 0 the bit is tied to 0 by the top and never read (the Rx trigger check needs a buffer index
  // below PARA_CANFD_RXBUF_MAX)
  localparam logic [31:0] LPARA_RXB_SEEN_W = (PARA_CANFD_RXBUF_MAX == 32'd0) ? 32'd1 : PARA_CANFD_RXBUF_MAX,
  localparam logic [31:0] LPARA_TRIG_TX_REF = 32'd0,
  localparam logic [31:0] LPARA_TRIG_TX_REF_GAP = 32'd1,
  localparam logic [31:0] LPARA_TRIG_TX_SINGLE = 32'd2,
  localparam logic [31:0] LPARA_TRIG_TX_MERGED = 32'd3,
  localparam logic [31:0] LPARA_TRIG_WATCH = 32'd4,
  localparam logic [31:0] LPARA_TRIG_WATCH_GAP = 32'd5,
  localparam logic [31:0] LPARA_TRIG_RX = 32'd6,
  localparam logic [31:0] LPARA_TRIG_END = 32'd7,
  localparam logic [31:0] LPARA_SYNC_OUT = 32'd0,
  localparam logic [31:0] LPARA_SYNC_FIRST = 32'd1,
  localparam logic [31:0] LPARA_SYNC_SCHEDULE = 32'd2,
  localparam logic [31:0] LPARA_SYNC_GAP = 32'd3,
  localparam logic [31:0] LPARA_TT_MODE_EVT_SYNC = 32'd3,
  localparam logic [31:0] LPARA_TT_ERR = 32'd2,
  localparam logic [31:0] LPARA_TT_SEVERE = 32'd3,
  localparam logic [31:0] LPARA_REF_FRAME_MIN_W = 32'd160,
  localparam logic [31:0] LPARA_REF_DLC_L2_MIN = 32'd4,
  localparam logic [31:0] LPARA_SDL_EXP_BASE = 32'd5,
  localparam logic [31:0] LPARA_DRIFT_DIV_CYCLES = 32'd33,
  localparam logic [31:0] LPARA_TIME_SRC_GLOBAL = 32'd2,
  localparam logic [31:0] LPARA_EVT_CFE = 32'd0,
  localparam logic [31:0] LPARA_EVT_APW = 32'd1,
  localparam logic [31:0] LPARA_EVT_WTR = 32'd2,
  localparam logic [31:0] LPARA_EVT_IWT = 32'd3,
  localparam logic [31:0] LPARA_EVT_CEL = 32'd4,
  localparam logic [31:0] LPARA_EVT_TXO = 32'd5,
  localparam logic [31:0] LPARA_EVT_TXU = 32'd6,
  localparam logic [31:0] LPARA_EVT_GTE = 32'd7,
  localparam logic [31:0] LPARA_EVT_DIS = 32'd8,
  localparam logic [31:0] LPARA_EVT_GTW = 32'd9,
  localparam logic [31:0] LPARA_EVT_SWE = 32'd10,
  localparam logic [31:0] LPARA_EVT_TMI = 32'd11,
  localparam logic [31:0] LPARA_EVT_GAP = 32'd12,
  localparam logic [31:0] LPARA_EVT_CSM = 32'd13,
  localparam logic [31:0] LPARA_EVT_SSM = 32'd14,
  localparam logic [31:0] LPARA_EVT_SBC = 32'd15
) (
  // CAN clock and reset
  input  wire                             i_clk_can,
  input  wire                             i_rst_n_can,
  input  wire                             i_cdc_ready_can,
  input  wire                             i_init,

  // TTCAN configuration snapshot from the BUS-to-CAN CDC
  input  wire                             i_tt_en,
  input  wire  [1:0]                      i_tt_mode,
  input  wire                             i_tm_en,
  input  wire  [2:0]                      i_tm_prio,
  input  wire                             i_ref_xtd,
  input  wire  [28:0]                     i_ref_id,
  input  wire  [15:0]                     i_numcfg,
  input  wire  [13:0]                     i_denom,
  input  wire  [2:0]                      i_ldsdl,
  input  wire                             i_tt_ecs_cmd_can,
  input  wire                             i_tt_sgt_cmd_can,
  input  wire  [15:0]                     i_gt_pre,
  input  wire  [7:0]                      i_tx_en_window,
  input  wire  [3:0]                      i_ref_dlc,
  input  wire  [5:0]                      i_matrix_cycles_last,
  input  wire  [7:0]                      i_expected_tx_triggers,
  input  wire  [7:0]                      i_appwd_lim,
  input  wire                             i_appwd_kick,
  input  wire  [15:0]                     i_tmark,
  input  wire  [1:0]                      i_tmark_src,
  input  wire  [1:0]                      i_swatch_src,
  input  wire                             i_gap_nig,
  input  wire                             i_gap_epe,
  input  wire                             i_gap_fgp,
  input  wire                             i_gap_tmg,
  input  wire  [6:0]                      i_refo,            // initial reference trigger offset of a backup master (0: priority x 4)
  input  wire                             i_bus_idle_can,
  input  wire                             i_trg_chk_en_can,   // run-time enable of SM-13 (the build bit is the parameter)
  output logic                            o_trg_par_event_can,
  output logic                            o_san_event_can,

  // Trigger-list Message-RAM location and one-word CDC-014 interface
  input  wire  [15:0]                     i_trig_start,
  input  wire  [6:0]                      i_trig_num,
  output logic                            o_tt_ram_req_can,
  input  wire                             i_tt_ram_req_ready_can,
  output logic [31:0]                     o_tt_ram_addr_can,
  input  wire                             i_tt_ram_rsp_valid_can,
  output logic                            o_tt_ram_rsp_ready_can,
  input  wire  [31:0]                     i_tt_ram_rdata_can,
  input  wire                             i_tt_ram_err_can,
  input  wire                             i_tt_ram_err_unc_can,

  // Completed CAN frame and per-buffer new-data indications
  input  wire                             i_rx_frame_valid_can,
  input  wire  [LPARA_FRAME_W-1:0]        i_rx_frame_can,
  input  wire  [LPARA_RXB_SEEN_W-1:0]     i_rx_new_data_can,
  input  wire                             i_sof_sample_can,

  // Time-triggered pins and start permission from the power controller
  input  wire                             i_tt_evt_trig,
  input  wire                             i_tt_swatch_trig,
  input  wire                             i_tx_permit_power_can,

  // Ordinary Tx trigger pulse and window permission
  input  wire                             i_tx_trigger_ready_can,
  output logic                            o_tx_permit_can,
  output logic                            o_tx_trigger_valid_can,
  output logic [5:0]                      o_tx_trigger_buf_can,
  output logic                            o_tx_trigger_merged_can,
  output logic [31:0]                     o_tx_trigger_window_seq_can,
  output logic [31:0]                     o_tx_window_seq_can,

  // Direct reference-frame path to the CAN frame engine
  output logic                            o_tt_ref_frame_valid_can,
  output logic [LPARA_FRAME_W-1:0]        o_tt_ref_frame_can,
  input  wire                             i_tt_ref_frame_ready_can,
  input  wire                             i_tt_ref_result_valid_can,
  output logic                            o_tt_ref_result_ready_can,
  input  wire                             i_tt_ref_result_success_can,
  input  wire                             i_tt_ref_result_cancel_can,
  input  wire                             i_tt_ref_result_err_can,
  input  wire                             i_tt_ref_result_arb_lost_can,

  // Status, IRQ-event pulses, miss masks and output time marks
  output logic [15:0]                     o_tt_irq_event_can,
  output logic                            o_tt_fail_can,
  output logic [1:0]                      o_tt_err_level_can,
  output logic [5:0]                      o_tt_cycle_count_can,
  output logic [1:0]                      o_tt_sync_state_can,
  output logic [15:0]                     o_tt_cycle_time_can,
  output logic [15:0]                     o_tt_local_time_can,
  output logic [15:0]                     o_tt_global_time_can,
  output logic                            o_tt_qgtp_can,
  output logic                            o_tt_qcs_can,
  output logic                            o_tt_ecs_clear_can,
  output logic                            o_tt_sgt_clear_can,
  output logic [15:0]                     o_tt_stopwatch_can,
  output logic [PARA_CANFD_TXBUF_MAX-1:0] o_ttb_miss_set_can,
  output logic [63:0]                     o_ttr_miss_set_can,
  output logic                            o_evt_ram_flt_can,
  output logic                            o_tt_time_mark_can,
  output logic                            o_tt_sync_mark_can,
  output logic [2:0]                      o_tt_cmd_done_can,
  output logic                            o_tt_active_can,
  output logic [1:0]                      o_tt_master_st_can,
  output logic                            o_tt_in_gap_can
);

  logic [31:0] reg_trigger_cache [PARA_CANFD_TRIG_NUM-1:0];
  logic reg_trigger_par [PARA_CANFD_TRIG_NUM-1:0];   // SM-13: even parity of each cache word, written with the word
  logic w_trg_par_bad;
  logic w_trg_read;
  logic [LPARA_TRIG_IDX_W-1:0] reg_load_idx;
  logic [LPARA_TRIG_IDX_W-1:0] reg_sched_idx;
  logic reg_list_done;
  logic reg_ref_hold;
  logic reg_matrix_ok;
  logic [6:0] reg_loaded_num;
  logic [15:0] reg_prev_mark;
  logic reg_prev_valid;
  logic reg_cache_loading;
  logic reg_cache_wait_rsp;
  logic reg_cache_valid;
  logic reg_init_d;
  logic [16:0] reg_num_act;
  logic [17:0] reg_ntu_acc;
  logic [2:0] reg_micro_cnt;
  logic [15:0] reg_local_time;
  logic [15:0] reg_cycle_time;
  logic [15:0] reg_sync_mark;
  logic [15:0] reg_global_offset;
  logic reg_global_phase_valid;
  logic reg_qcs;
  logic reg_disc_nxt;
  logic reg_ecs_clear;
  logic reg_ecs_level_d;
  logic w_ecs_rise;
  logic reg_sgt_clear;
  logic [15:0] reg_prev_ref_mark;
  logic [15:0] reg_prev_master_mark;
  logic reg_ref_history_valid;
  logic reg_drift_busy;
  logic [32:0] reg_drift_dividend;
  logic [15:0] reg_drift_divisor;
  logic [15:0] reg_drift_remainder;
  logic [31:0] reg_drift_quotient;
  logic [5:0] reg_drift_count;
  logic [5:0] reg_cycle_count;
  logic [7:0] reg_tx_count_matrix;
  logic [1:0] reg_sync_state;
  logic [1:0] reg_err_level;
  logic [1:0] reg_err_level_prev;
  logic reg_tt_fail;
  logic reg_gap_active;
  logic reg_gap_pending;      // the running basic cycle carried Next_is_Gap = 1: the gap starts at its end (TBD-068)
  logic reg_gap_end_req;      // the time master has to send the reference message that ends the gap
  logic reg_gap_end_busy;     // that reference message was accepted and has no result yet
  logic [1:0] reg_master_st;  // 0 time slave or master off, 1 current time master, 2 backup time master (TBD-071)
  logic [6:0] reg_ref_delay;  // NTU left before a backup master sends its reference message
  logic reg_ref_delay_act;
  logic reg_ref_late_req;     // the delay is over: the reference message waits for an idle bus and the frame engine
  logic [6:0] w_refo_eff;
  logic w_ref_delay_needed;
  logic reg_nig_req;          // the software command `nig` waits for the next reference message of the time master (TBD-070)
  logic reg_ref_nig_tx;       // Next_is_Gap of the reference message that the frame engine accepted last
  logic [15:0] reg_tx_window_left;
  logic [31:0] reg_tx_window_seq;
  logic reg_tx_trigger_valid;
  logic [5:0] reg_tx_trigger_buf;
  logic reg_tx_trigger_merged;
  logic [31:0] reg_tx_trigger_window_seq;
  logic [7:0] reg_appwd_units;
  logic [7:0] reg_appwd_fraction;
  logic [15:0] reg_stopwatch;
  logic reg_swatch_armed;
  logic reg_swatch_d;
  logic [LPARA_RXB_SEEN_W-1:0] reg_rx_seen;
  logic [15:0] reg_irq_event;
  logic [PARA_CANFD_TXBUF_MAX-1:0] reg_ttb_miss;
  logic [63:0] reg_ttr_miss;
  logic reg_evt_ram_flt;
  logic reg_evt_time_mark;
  logic reg_evt_sync_mark;
  logic [2:0] reg_cmd_level_d;
  logic [2:0] reg_cmd_done;
  logic w_tt_evt_trig_sync;
  logic w_tt_swatch_trig_sync;
  logic [18:0] w_acc_sum;
  logic [16:0] w_num_cfg;
  logic [6:0] w_matrix_len;
  logic w_matrix_cfg_valid;
  logic w_micro_tick;
  logic w_ntu_tick;
  logic w_event_sync_mode;
  logic w_gap_start_trig;
  logic w_swatch_en;
  logic [31:0] w_trigger_word;
  logic [2:0] w_trigger_type;
  logic [5:0] w_trigger_msg;
  logic [6:0] w_trigger_cycle_code;
  logic [15:0] w_trigger_mark;
  logic w_cycle_match;
  logic w_trigger_tick;
  logic w_trigger_tick_raw;
  logic w_cache_start;
  logic w_ref_due;
  logic [28:0] w_ref_id_effective;
  logic [7:0] w_ref_byte0;
  logic [7:0] w_ref_byte1;
  logic [15:0] w_global_time;
  logic [15:0] w_offset_target;
  logic [15:0] w_offset_err;
  logic [15:0] w_offset_step;
  logic [15:0] w_ref_master_mark;
  logic [15:0] w_drift_d_local;
  logic [15:0] w_drift_d_master;
  logic [32:0] w_drift_product;
  logic [16:0] w_div_remainder_shift;
  logic [15:0] w_div_remainder_nxt;
  logic [32:0] w_div_quotient_nxt;
  logic w_div_subtract;
  logic [16:0] w_drift_candidate;
  logic [16:0] w_drift_delta;
  logic [16:0] w_drift_sdl;
  logic w_rx_ref_match;
  logic w_swatch_edge;
  logic [15:0] w_tmark_value;
  logic [15:0] w_swatch_value;

  // Synchronize asynchronous TTCAN event and stopwatch inputs before use in CLK-CAN.
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE),
    .PARA_CANFD_SYNC_RST_VAL (32'd0)
  ) u_canfd_sync_bit_0 (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (i_rst_n_can),
    .i_data      (i_tt_evt_trig),
    .o_data      (w_tt_evt_trig_sync)
  );

  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE),
    .PARA_CANFD_SYNC_RST_VAL (32'd0)
  ) u_canfd_sync_bit_1 (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (i_rst_n_can),
    .i_data      (i_tt_swatch_trig),
    .o_data      (w_tt_swatch_trig_sync)
  );

  // Match each binary-period cycle code to the six-bit matrix cycle count.
  function automatic logic f_cycle_match(input logic [6:0] i_code,
                                         input logic [5:0] i_count);
    begin
      casez (i_code[6:1])
        6'b000000: f_cycle_match = 1'b1;
        6'b000001: f_cycle_match = (i_count[0] == i_code[0]);
        6'b00001?: f_cycle_match = (i_count[1:0] == i_code[1:0]);
        6'b0001??: f_cycle_match = (i_count[2:0] == i_code[2:0]);
        6'b001???: f_cycle_match = (i_count[3:0] == i_code[3:0]);
        6'b01????: f_cycle_match = (i_count[4:0] == i_code[4:0]);
        6'b1?????: f_cycle_match = (i_count[5:0] == i_code[5:0]);
        default:   f_cycle_match = 1'b0;
      endcase
    end
  endfunction

  // Compute NTU accumulation and validate the configured matrix length.
  assign w_num_cfg = {1'b1, i_numcfg};
  assign w_acc_sum = {1'b0, reg_ntu_acc} + {2'b00, i_denom, 3'b000};
  // Validate that ccm encodes a power-of-two number of basic cycles.
  assign w_matrix_len = {1'b0, i_matrix_cycles_last} + 7'd1;
  assign w_matrix_cfg_valid = (w_matrix_len != 7'd0) &
                               ((w_matrix_len & (w_matrix_len - 7'd1)) == 7'd0);
  // Generate fractional microticks and the eight-microtick NTU pulse.
  assign w_micro_tick = (reg_num_act != 17'd0) & (w_acc_sum >= {2'b00, reg_num_act});
  assign w_ntu_tick = w_micro_tick & (&reg_micro_cnt);
  assign w_cache_start = reg_init_d & ~i_init & i_tt_en & (i_tt_mode != 2'd0);
  assign w_trigger_word = reg_trigger_cache[reg_sched_idx];
  assign w_trigger_type = w_trigger_word[31:29];
  assign w_trigger_msg = w_trigger_word[28:23];
  assign w_trigger_cycle_code = w_trigger_word[22:16];
  assign w_trigger_mark = w_trigger_word[15:0];
  assign w_cycle_match = f_cycle_match(w_trigger_cycle_code, reg_cycle_count);
  // Qualify each trigger only on the exact network-time-unit edge.
  // SM-13: a trigger word whose parity does not match is not executed; it is skipped like a trigger of another cycle (the stop reaction
  // of cfd_saf_rct then leaves the time-triggered operation). The word is read when its mark comes or when it is skipped.
  generate
    if (PARA_CANFD_SAF_TRG_BUILD == 32'd1) begin : gen_trg_par
      assign w_trg_par_bad = i_trg_chk_en_can & (^w_trigger_word ^ reg_trigger_par[reg_sched_idx]);
    end else begin : gen_no_trg_par
      assign w_trg_par_bad = 1'b0;
    end
  endgenerate
  assign w_trigger_tick = w_trigger_tick_raw & ~w_trg_par_bad;
  assign w_trg_read = w_ntu_tick & reg_cache_valid & ~reg_list_done & (w_cycle_match ? (reg_cycle_time == w_trigger_mark) : 1'b1);
  assign o_trg_par_event_can = w_trg_par_bad & w_trg_read;
  // SM-16 (a): the trigger read is not earlier than the previous one of the cycle (the list is sorted by time mark) and its index lies in the list
  generate
    if (PARA_CANFD_SAF_SAN_BUILD == 32'd1) begin : gen_trg_san
      logic w_idx_bad;
      logic w_order_bad;
      logic [LPARA_TRIG_IDX_W-1:0] reg_san_idx_d;
      assign w_idx_bad = (7'(reg_sched_idx) >= reg_loaded_num);
      assign w_order_bad = (reg_sched_idx != '0) & (w_trigger_mark < reg_trigger_cache[reg_sched_idx - 1'b1][15:0]);
      // the trigger is read when the index moves to its element
      always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_san_idx
        if (!i_rst_n_can)
          reg_san_idx_d <= '0;
        else
          reg_san_idx_d <= reg_sched_idx;
      end
      assign o_san_event_can = (reg_sched_idx != reg_san_idx_d) & reg_cache_valid & ~reg_list_done & (w_idx_bad | w_order_bad);
    end else begin : gen_no_trg_san
      assign o_san_event_can = 1'b0;
    end
  endgenerate
  assign w_trigger_tick_raw = w_ntu_tick & reg_cache_valid & ~reg_list_done & w_cycle_match &
                          (reg_cycle_time == w_trigger_mark);
  // Mark the reference-message trigger separately for its one-cycle BSP attempt.
  // At the end of a cycle whose reference message had Next_is_Gap = 1 the Tx_Ref_Trigger sends nothing: the gap starts (TBD-068).
  assign w_gap_start_trig = w_trigger_tick & (w_trigger_type == 3'(LPARA_TRIG_TX_REF)) & reg_gap_pending & ~reg_gap_active;
  // A node that is not the current time master waits `refo` NTU after its reference trigger before it sends (TBD-071): a reference message of
  // the current master, which arrives in the meantime, cancels it. The offset 0 means the master priority x 4 (the default rule).
  assign w_refo_eff = (i_refo == 7'd0) ? {2'b00, i_tm_prio, 2'b00} : i_refo;
  assign w_ref_delay_needed = (reg_master_st != 2'd1) & (w_refo_eff != 7'd0);
  assign w_ref_due = (w_trigger_tick & ~w_gap_start_trig & ~w_ref_delay_needed &
                      ((w_trigger_type == 3'(LPARA_TRIG_TX_REF)) |
                       (w_trigger_type == 3'(LPARA_TRIG_TX_REF_GAP)))) | reg_gap_end_req | (reg_ref_late_req & i_bus_idle_can);
  // Normalize the reference identifier and replace the low three ID bits with master priority.
  assign w_ref_id_effective = i_ref_xtd ? {i_ref_id[28:3], i_tm_prio} :
                                          {i_ref_id[28:21], i_tm_prio, 18'b0};
  // Build reference byte zero from the gap request and current cycle count.
  // The reference message that ends a gap never announces a new gap.
  assign w_ref_byte0 = {((reg_nig_req | (i_gap_epe & w_tt_evt_trig_sync)) &
                         w_event_sync_mode & ~reg_gap_end_req & ~reg_gap_end_busy), 1'b0, reg_cycle_count};
  // Level 2 carries the three fractional microticks and the current macro-time mark.
  assign w_ref_byte1 = {reg_micro_cnt, 4'b0000, reg_disc_nxt};
  assign w_global_time = reg_local_time + reg_global_offset;
  assign w_ref_master_mark = i_rx_frame_can[159:144];
  assign w_drift_d_local = reg_sync_mark - reg_prev_ref_mark;
  assign w_drift_d_master = w_ref_master_mark - reg_prev_master_mark;
  assign w_drift_product = 33'(reg_num_act) * 33'(w_drift_d_local);
  // Compute one restoring-division step for the level-2 NumAct compensation.
  assign w_div_remainder_shift = {reg_drift_remainder, reg_drift_dividend[32]};
  assign w_div_subtract = (w_div_remainder_shift >= {1'b0, reg_drift_divisor});
  assign w_div_remainder_nxt = 16'(w_div_subtract ?
                                    (w_div_remainder_shift - {1'b0, reg_drift_divisor}) :
                                    w_div_remainder_shift);
  // Shift the quotient and expose the candidate NumAct and its SDL distance.
  assign w_div_quotient_nxt = {reg_drift_quotient[31:0], w_div_subtract};
  // Finish the quotient selection and compute its absolute distance from NumCfg.
  assign w_drift_candidate = w_div_quotient_nxt[16:0];
  assign w_drift_delta = (w_drift_candidate >= w_num_cfg) ?
                         (w_drift_candidate - w_num_cfg) : (w_num_cfg - w_drift_candidate);
  // Convert the programmable ldsdl field to its SDL threshold.
  assign w_drift_sdl = 17'd1 << (4'(i_ldsdl) + 4'(LPARA_SDL_EXP_BASE));
  // Convert reference marks to local modulo-16-bit elapsed values.
  assign w_offset_target = w_ref_master_mark - reg_sync_mark;
  assign w_offset_err = w_offset_target - reg_global_offset;
  // Arithmetic half-step low-pass correction in modulo-16-bit global-time space.
  assign w_offset_step = {w_offset_err[15],
                          (w_offset_err[15:1] + 15'(w_offset_err[0]))};
  // Accept only a matching Classical reference frame for time synchronization.
  assign w_rx_ref_match = i_rx_frame_valid_can & ~i_rx_frame_can[29] &
                          ~i_rx_frame_can[53] & (i_rx_frame_can[30] == i_ref_xtd) &
                          ((PARA_CANFD_TT_L2_EN != 32'd1) |
                           (i_rx_frame_can[51:48] >= 4'(LPARA_REF_DLC_L2_MIN))) &
                          (i_ref_xtd ? (i_rx_frame_can[28:3] == i_ref_id[28:3]) :
                           ((i_rx_frame_can[28:21] == i_ref_id[28:21]) &
                            (i_rx_frame_can[17:0] == 18'd0)));
  // Edge-detect the external stopwatch trigger and select its configured time base.
  assign w_swatch_edge = w_tt_swatch_trig_sync & ~reg_swatch_d;
  // Select local, cycle, or global time for the mark and stopwatch outputs.
  always_comb begin : p_com_tt_time_src
    w_tmark_value = reg_local_time;
    w_swatch_value = reg_local_time;
    casez (i_tmark_src)
      2'd0: w_tmark_value = reg_local_time;
      2'd1: w_tmark_value = reg_cycle_time;
      LPARA_TIME_SRC_GLOBAL[1:0]:
        w_tmark_value = (PARA_CANFD_TT_L2_EN == 32'd1) ? w_global_time : reg_local_time;
      default: w_tmark_value = reg_local_time;
    endcase
    casez (i_swatch_src)
      2'd0: w_swatch_value = reg_local_time;
      2'd1: w_swatch_value = reg_cycle_time;
      LPARA_TIME_SRC_GLOBAL[1:0]:
        w_swatch_value = (PARA_CANFD_TT_L2_EN == 32'd1) ? w_global_time : reg_local_time;
      default: w_swatch_value = reg_local_time;
    endcase
  end

  // Hold a trigger address until CDC accepts it and hold response-ready during the return phase.
  always_comb begin : p_com_ram_req
    o_tt_ram_req_can = reg_cache_loading & ~reg_cache_wait_rsp;
    o_tt_ram_addr_can = 32'(i_trig_start) + 32'(reg_load_idx);
    o_tt_ram_rsp_ready_can = reg_cache_wait_rsp;
  end

  // Build the Classic reference frame in the fixed four-metadata-word record.
  always_comb begin : p_com_reference_frame
    o_tt_ref_frame_can = '0;
    o_tt_ref_frame_can[30:0] = {i_ref_xtd, 1'b0, w_ref_id_effective};
    o_tt_ref_frame_can[53:48] = {2'b00, i_ref_dlc};
    if (LPARA_FRAME_W >= LPARA_REF_FRAME_MIN_W) begin
      o_tt_ref_frame_can[135:128] = w_ref_byte0;
      if (PARA_CANFD_TT_L2_EN == 32'd1) begin
        o_tt_ref_frame_can[143:136] = w_ref_byte1;
        o_tt_ref_frame_can[159:144] = w_global_time;
      end
    end
    o_tt_ref_frame_valid_can = w_ref_due & i_tm_en & i_tt_ref_frame_ready_can &
                               i_tx_permit_power_can & ~reg_tt_fail;
    o_tt_ref_result_ready_can = i_cdc_ready_can;
  end

  // The reference frame waits in the frame engine for its SOF: keep the permit from its acceptance up to the next SOF sample.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_ref_hold
    if (!i_rst_n_can)
      reg_ref_hold <= 1'b0;
    else if (i_init | i_sof_sample_can | reg_tt_fail)
      reg_ref_hold <= 1'b0;
    else if (o_tt_ref_frame_valid_can)
      reg_ref_hold <= 1'b1;
  end

  // Gate only new ordinary SOFs; an active frame is completed by the frame engine. The permit is also high in the
  // clock of a reference trigger of a time master, so that the reference message passes the same gate (TBD-033).
  always_comb begin : p_com_tx_window
    o_tx_permit_can = (PARA_CANFD_TT_EN != 32'd1) | ~i_tt_en | (i_tt_mode == 2'd0) |
                      ((reg_tx_window_left != 16'd0) &
                       (reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)) & ~reg_gap_active &
                       i_tx_permit_power_can & ~reg_tt_fail & ~i_init & i_cdc_ready_can) |
                      reg_ref_hold | (w_ref_due & i_tm_en & i_tx_permit_power_can & ~reg_tt_fail);
  end

  // Expose scheduler state and one-cycle CSR update sources.
  always_comb begin : p_com_sts
    o_tx_trigger_valid_can = reg_tx_trigger_valid;
    o_tx_trigger_buf_can = reg_tx_trigger_buf;
    o_tx_trigger_merged_can = reg_tx_trigger_merged;
    o_tx_trigger_window_seq_can = reg_tx_trigger_window_seq;
    o_tx_window_seq_can = reg_tx_window_seq;
    o_tt_irq_event_can = reg_irq_event;
    o_tt_fail_can = reg_tt_fail;
    o_tt_err_level_can = reg_err_level;
    o_tt_cycle_count_can = reg_cycle_count;
    o_tt_sync_state_can = reg_sync_state;
    o_tt_cycle_time_can = reg_cycle_time;
    o_tt_local_time_can = reg_local_time;
    o_tt_global_time_can = (PARA_CANFD_TT_L2_EN == 32'd1) ? w_global_time : 16'd0;
    o_tt_qgtp_can = (PARA_CANFD_TT_L2_EN == 32'd1) & reg_global_phase_valid;
    o_tt_qcs_can = (PARA_CANFD_TT_L2_EN == 32'd1) & reg_qcs;
    o_tt_ecs_clear_can = reg_ecs_clear;
    o_tt_sgt_clear_can = reg_sgt_clear;
    o_tt_stopwatch_can = reg_stopwatch;
    o_ttb_miss_set_can = reg_ttb_miss;
    o_ttr_miss_set_can = 64'(reg_ttr_miss);
    o_evt_ram_flt_can = reg_evt_ram_flt;
    o_tt_time_mark_can = reg_evt_time_mark;
    o_tt_sync_mark_can = reg_evt_sync_mark;
  end

  // Rising edge of the external clock-synchronization command (ECS), one CAN clock pulse.
  assign w_ecs_rise = i_tt_ecs_cmd_can & ~reg_ecs_level_d;

  // Advance the NTU fractional accumulator and keep all TT state in one sequential owner.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_tt_ctrl
    if (!i_rst_n_can) begin
      reg_load_idx <= '0;
      reg_sched_idx <= '0;
      reg_list_done <= 1'b0;
      reg_matrix_ok <= 1'b0;
      reg_loaded_num <= '0;
      reg_prev_mark <= '0;
      reg_prev_valid <= 1'b0;
      reg_cache_loading <= 1'b0;
      reg_cache_wait_rsp <= 1'b0;
      reg_cache_valid <= 1'b0;
      reg_init_d <= 1'b1;
      reg_num_act <= '0;
      reg_ntu_acc <= '0;
      reg_micro_cnt <= '0;
      reg_local_time <= '0;
      reg_cycle_time <= '0;
      reg_sync_mark <= '0;
      reg_global_offset <= '0;
      reg_global_phase_valid <= 1'b0;
      reg_qcs <= 1'b0;
      reg_disc_nxt <= 1'b0;
      reg_ecs_clear <= 1'b0;
      reg_sgt_clear <= 1'b0;
      reg_ecs_level_d <= 1'b0;
      reg_prev_ref_mark <= '0;
      reg_prev_master_mark <= '0;
      reg_ref_history_valid <= 1'b0;
      reg_drift_busy <= 1'b0;
      reg_drift_dividend <= '0;
      reg_drift_divisor <= '0;
      reg_drift_remainder <= '0;
      reg_drift_quotient <= '0;
      reg_drift_count <= '0;
      reg_cycle_count <= '0;
      reg_tx_count_matrix <= '0;
      reg_sync_state <= 2'(LPARA_SYNC_OUT);
      reg_err_level <= '0;
      reg_err_level_prev <= '0;
      reg_tt_fail <= 1'b0;
      reg_gap_active <= 1'b0;
      reg_gap_pending <= 1'b0;
      reg_gap_end_req <= 1'b0;
      reg_gap_end_busy <= 1'b0;
      reg_ref_nig_tx <= 1'b0;
      reg_nig_req <= 1'b0;
      reg_master_st <= 2'd0;
      reg_ref_delay <= '0;
      reg_ref_delay_act <= 1'b0;
      reg_ref_late_req <= 1'b0;
      reg_tx_window_left <= '0;
      reg_tx_window_seq <= '0;
      reg_appwd_units <= '0;
      reg_appwd_fraction <= '0;
      reg_stopwatch <= '0;
      reg_swatch_armed <= 1'b1;
      reg_swatch_d <= 1'b0;
      reg_rx_seen <= '0;
      reg_irq_event <= '0;
      reg_ttb_miss <= '0;
      reg_ttr_miss <= '0;
      reg_evt_ram_flt <= 1'b0;
      reg_evt_time_mark <= 1'b0;
      reg_evt_sync_mark <= 1'b0;
      reg_tx_trigger_valid <= 1'b0;
      reg_tx_trigger_buf <= '0;
      reg_tx_trigger_merged <= 1'b0;
      reg_tx_trigger_window_seq <= '0;
    end else begin
      reg_init_d <= i_init;
      // One-clock done pulses of the ECS and SGT commands: cleared in every clock and set below in the clock of a
      // command. Without this default the registers were set-only: a latch in the build without
      // PARA_CANFD_TT_EXTSYNC_EN (DC ELAB-395) and a done level stuck high after the first command with it.
      reg_ecs_clear <= 1'b0;
      reg_sgt_clear <= 1'b0;
      reg_ecs_level_d <= i_tt_ecs_cmd_can;
      reg_irq_event <= '0;
      reg_ttb_miss <= '0;
      reg_ttr_miss <= '0;
      reg_evt_ram_flt <= 1'b0;
      reg_evt_time_mark <= 1'b0;
      reg_evt_sync_mark <= 1'b0;
      reg_tx_trigger_valid <= 1'b0;

      // Invalidate descriptors retained from an earlier INIT session.
      if (i_init && !reg_init_d)
        reg_tx_window_seq <= reg_tx_window_seq + 32'd1;

      // Track severity transitions once per active clock and report CEL outside INIT.
      reg_err_level_prev <= reg_err_level;
      if (!i_init && (reg_err_level != reg_err_level_prev))
        reg_irq_event[LPARA_EVT_CEL] <= 1'b1;

      if (i_init) begin
        reg_num_act <= w_num_cfg;
        reg_ntu_acc <= '0;
        reg_micro_cnt <= '0;
        reg_local_time <= '0;
        reg_cycle_time <= '0;
        reg_sync_mark <= '0;
        reg_global_offset <= '0;
        reg_global_phase_valid <= 1'b0;
        reg_qcs <= 1'b0;
        reg_disc_nxt <= 1'b0;
        reg_prev_ref_mark <= '0;
        reg_prev_master_mark <= '0;
        reg_ref_history_valid <= 1'b0;
        reg_drift_busy <= 1'b0;
        reg_drift_dividend <= '0;
        reg_drift_divisor <= '0;
        reg_drift_remainder <= '0;
        reg_drift_quotient <= '0;
        reg_drift_count <= '0;
        reg_cycle_count <= '0;
        reg_matrix_ok <= 1'b0;
        reg_tx_count_matrix <= '0;
        reg_sched_idx <= '0;
        reg_list_done <= 1'b0;
        reg_cache_loading <= 1'b0;
        reg_cache_wait_rsp <= 1'b0;
        reg_cache_valid <= 1'b0;
        reg_prev_valid <= 1'b0;
        reg_sync_state <= 2'(LPARA_SYNC_OUT);
        reg_err_level <= '0;
        reg_err_level_prev <= '0;
        reg_tt_fail <= 1'b0;
        reg_gap_active <= 1'b0;
        reg_gap_pending <= 1'b0;
        reg_gap_end_req <= 1'b0;
        reg_gap_end_busy <= 1'b0;
        reg_ref_nig_tx <= 1'b0;
        reg_nig_req <= 1'b0;
        reg_master_st <= 2'd0;
        reg_ref_delay <= '0;
        reg_ref_delay_act <= 1'b0;
        reg_ref_late_req <= 1'b0;
        reg_tx_window_left <= '0;
        reg_appwd_units <= '0;
        reg_appwd_fraction <= '0;
        reg_swatch_armed <= 1'b1;
        reg_rx_seen <= '0;
      end else begin
        // Capture Sync_Mark at the sampled SOF for both local Tx and received frames.
        if (i_sof_sample_can)
          reg_sync_mark <= reg_local_time;

        // Run one restoring-division step per CAN clock for the level-2 NumAct update.
        if (reg_drift_busy) begin
          reg_drift_dividend <= {reg_drift_dividend[31:0], 1'b0};
          reg_drift_remainder <= w_div_remainder_nxt;
          reg_drift_quotient <= 32'(w_div_quotient_nxt);
          if (reg_drift_count == 6'd1) begin
            reg_drift_busy <= 1'b0;
            reg_drift_count <= '0;
            if ((w_div_quotient_nxt[32:17] == 16'd0) &&
                ((w_drift_delta < w_drift_sdl) ||
                 (w_drift_delta == w_drift_sdl))) begin
              reg_num_act <= w_drift_candidate;
              reg_qcs <= 1'b1;
            end else begin
              reg_qcs <= 1'b0;
              reg_irq_event[LPARA_EVT_GTE] <= 1'b1;
            end
          end else begin
            reg_drift_count <= reg_drift_count - 6'd1;
          end
        end

        // Apply the level-2 time-master commands and clear their sticky CSR request bits.
        // ECS is a CSR level that stays high until its done pulse has cleared it in the BUS domain: it is applied
        // once, at its rising edge (as the commands of DEC-112), and gives one done pulse.
        if ((PARA_CANFD_TT_EXTSYNC_EN == 32'd1) && w_ecs_rise) begin
          reg_num_act <= w_num_cfg;
          reg_ntu_acc <= '0;
          reg_ecs_clear <= 1'b1;
        end
        if ((PARA_CANFD_TT_EXTSYNC_EN == 32'd1) && i_tt_sgt_cmd_can) begin
          reg_global_offset <= i_gt_pre - reg_local_time;
          reg_global_phase_valid <= 1'b1;
          reg_disc_nxt <= 1'b1;
          reg_sgt_clear <= 1'b1;
        end

        // Generate eight microticks per NTU; legal ratios allow multiple clocks per tick.
        if (i_tt_en && i_cdc_ready_can && (i_denom != 14'd0) && (reg_num_act != 17'd0)) begin
          if (w_micro_tick) begin
            reg_ntu_acc <= 18'(w_acc_sum - {2'b00, reg_num_act});
            if (&reg_micro_cnt) begin
              reg_micro_cnt <= '0;
              reg_local_time <= reg_local_time + 16'd1;
              reg_cycle_time <= reg_cycle_time + 16'd1;
            end else begin
              reg_micro_cnt <= reg_micro_cnt + 3'd1;
            end
            if (&reg_micro_cnt && (PARA_CANFD_TT_L2_EN == 32'd1) && (w_global_time == 16'hFFFF))
              reg_irq_event[LPARA_EVT_GTW] <= 1'b1;
          end else begin
            reg_ntu_acc <= 18'(w_acc_sum);
          end
        end else begin
          reg_ntu_acc <= '0;
        end

        // Start a fresh complete cache on the transition out of INIT.
        if (w_cache_start && !reg_cache_loading && !reg_cache_valid) begin
          if ((i_trig_num == 7'd0) || (i_trig_num > 7'(PARA_CANFD_TRIG_NUM)) ||
              !w_matrix_cfg_valid ||
              (i_tm_en && (PARA_CANFD_TT_L2_EN == 32'd1) &&
               (i_ref_dlc < 4'(LPARA_REF_DLC_L2_MIN)))) begin
            reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
            reg_tt_fail <= 1'b1;
            reg_err_level <= 2'(LPARA_TT_SEVERE);
          end else begin
            reg_load_idx <= '0;
            reg_loaded_num <= i_trig_num;
            reg_cache_loading <= 1'b1;
            reg_cache_wait_rsp <= 1'b0;
            reg_prev_valid <= 1'b0;
          end
        end
        if (reg_cache_loading && !reg_cache_wait_rsp && i_tt_ram_req_ready_can &&
            o_tt_ram_req_can)
          reg_cache_wait_rsp <= 1'b1;
        if (reg_cache_wait_rsp && i_tt_ram_rsp_valid_can) begin
          reg_cache_wait_rsp <= 1'b0;
          if (i_tt_ram_err_can || i_tt_ram_err_unc_can) begin
            reg_cache_loading <= 1'b0;
            reg_cache_valid <= 1'b0;
            reg_prev_valid <= 1'b0;
            reg_evt_ram_flt <= 1'b1;
          end else begin
            reg_trigger_cache[reg_load_idx] <= i_tt_ram_rdata_can;
            reg_trigger_par[reg_load_idx] <= ^i_tt_ram_rdata_can;
            if ((i_tt_ram_rdata_can[31:29] == 3'(LPARA_TRIG_END)) ||
                (reg_prev_valid && (i_tt_ram_rdata_can[15:0] < reg_prev_mark))) begin
              reg_cache_loading <= 1'b0;
              reg_cache_valid <= 1'b0;
              reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
              reg_tt_fail <= 1'b1;
              reg_err_level <= 2'(LPARA_TT_SEVERE);
            end else begin
              reg_prev_mark <= i_tt_ram_rdata_can[15:0];
              reg_prev_valid <= 1'b1;
              if (reg_load_idx == LPARA_TRIG_IDX_W'(reg_loaded_num - 7'd1)) begin
                reg_cache_loading <= 1'b0;
                reg_cache_valid <= 1'b1;
                reg_sched_idx <= '0;
                reg_list_done <= 1'b0;
              end else begin
                reg_load_idx <= reg_load_idx + 1'b1;
              end
            end
          end
        end

        // Observe received frames and retain per-buffer activity until the next reference boundary.
        // The new-data event of a dedicated Rx buffer comes from the BUS domain through CDC-005 after the frame is stored, much later
        // than the frame-valid pulse of the CAN domain, so it is collected on its own (TBD-069); a later clear in this block wins.
        reg_rx_seen <= reg_rx_seen | i_rx_new_data_can;
        if (w_rx_ref_match) begin
          if (PARA_CANFD_TT_L2_EN == 32'd1) begin
            if (!reg_global_phase_valid || i_rx_frame_can[136])
              reg_global_offset <= w_offset_target;
            else
              reg_global_offset <= reg_global_offset + w_offset_step;
            reg_global_phase_valid <= 1'b1;
            reg_qcs <= 1'b0;
            reg_prev_ref_mark <= reg_sync_mark;
            reg_prev_master_mark <= w_ref_master_mark;
            reg_ref_history_valid <= 1'b1;
            casez ({i_rx_frame_can[136], reg_ref_history_valid,
                    (w_drift_d_master == 16'd0), reg_drift_busy})
              4'b1???: begin
                reg_irq_event[LPARA_EVT_DIS] <= 1'b1;
              end
              4'b0100: begin
                reg_drift_busy <= 1'b1;
                reg_drift_dividend <= w_drift_product;
                reg_drift_divisor <= w_drift_d_master;
                reg_drift_remainder <= '0;
                reg_drift_quotient <= '0;
                reg_drift_count <= 6'(LPARA_DRIFT_DIV_CYCLES);
              end
              4'b0101, 4'b011?: begin
                reg_irq_event[LPARA_EVT_GTE] <= 1'b1;
              end
              default: begin end
            endcase
          end
          if ((reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)) ||
              (reg_sync_state == 2'(LPARA_SYNC_GAP))) begin
            if (reg_cycle_count == i_matrix_cycles_last) begin
              if (reg_matrix_ok && (reg_tx_count_matrix < i_expected_tx_triggers))
                reg_irq_event[LPARA_EVT_TXU] <= 1'b1;
              else if (reg_matrix_ok && (reg_tx_count_matrix > i_expected_tx_triggers))
                reg_irq_event[LPARA_EVT_TXO] <= 1'b1;
              reg_tx_count_matrix <= '0;
            end
          end
          // Ref_Mark is the captured SOF time; retain the reference-frame elapsed time.
          reg_cycle_time <= $bits(reg_cycle_time)'(reg_local_time - reg_sync_mark);
          reg_cycle_count <= i_rx_frame_can[133:128];
          // The trigger count is checked only for a matrix that began while the node was synchronised
          if (i_rx_frame_can[133:128] == 6'd0)
            reg_matrix_ok <= (reg_sync_state != 2'(LPARA_SYNC_OUT));
          reg_sched_idx <= '0;
          reg_list_done <= 1'b0;
          reg_rx_seen <= '0;
          // a reference message of another node cancels the offset of a backup master and makes this node a backup (TBD-071)
          reg_ref_delay_act <= 1'b0;
          reg_ref_late_req <= 1'b0;
          reg_master_st <= i_tm_en ? 2'd2 : 2'd0;
          // Next_is_Gap announces a gap after this basic cycle; the cycle itself runs normally (TBD-068)
          reg_gap_active <= 1'b0;
          reg_gap_pending <= (i_tt_mode == 2'(LPARA_TT_MODE_EVT_SYNC)) & i_rx_frame_can[135];
          reg_irq_event[LPARA_EVT_SSM] <= 1'b1;
          reg_evt_sync_mark <= 1'b1;
          if (reg_sync_state == 2'(LPARA_SYNC_OUT))
            reg_sync_state <= 2'(LPARA_SYNC_FIRST);
          else begin
            reg_sync_state <= 2'(LPARA_SYNC_SCHEDULE);
            reg_irq_event[LPARA_EVT_CSM] <= 1'b1;
          end
        end

        // Offset of a backup master: counted in NTU; a reference message that arrives clears it (see the reception below)
        if (reg_ref_delay_act && w_ntu_tick) begin
          if (reg_ref_delay <= 7'd1) begin
            reg_ref_delay_act <= 1'b0;
            reg_ref_late_req <= 1'b1;
          end
          reg_ref_delay <= reg_ref_delay - 7'd1;
        end
        if (o_tt_ref_frame_valid_can && reg_ref_late_req)
          reg_ref_late_req <= 1'b0;

        // The gap announced by the own reference message is the one that was in the frame, not the pin level at the result time.
        if (o_tt_ref_frame_valid_can)
          reg_ref_nig_tx <= w_ref_byte0[7];
        // `nig` is a command pulse: keep it until a reference message has carried it
        if (reg_cmd_done[1] && i_tm_en && w_event_sync_mode)
          reg_nig_req <= 1'b1;
        else if (o_tt_ref_frame_valid_can && w_ref_byte0[7])
          reg_nig_req <= 1'b0;
        else if (!w_event_sync_mode)
          reg_nig_req <= 1'b0;

        // Gap control (TBD-068). The gap starts at the end of the basic cycle whose reference message had Next_is_Gap = 1
        // (time master: at its Tx_Ref_Trigger, slave: at its Watch trigger, see below). Only the time master ends it: by `fgp`,
        // by the low level of the event pin (`epe`), by the time mark (`tmg`) or at its Tx_Ref_Trigger_Gap; it sends the reference message.
        if (i_tt_mode == 2'(LPARA_TT_MODE_EVT_SYNC)) begin
          if (reg_gap_active && i_tm_en && (reg_master_st == 2'd1) && !reg_gap_end_req && !reg_gap_end_busy &&
              (i_gap_fgp || (i_gap_tmg && (w_tmark_value == i_tmark)) ||
               (i_gap_epe && w_event_sync_mode && !w_tt_evt_trig_sync)))
            reg_gap_end_req <= 1'b1;
          if (o_tt_ref_frame_valid_can && reg_gap_end_req) begin
            reg_gap_end_req <= 1'b0;
            reg_gap_end_busy <= 1'b1;
          end
          if ((i_tt_ref_result_valid_can && o_tt_ref_result_ready_can) || !reg_gap_active)
            reg_gap_end_busy <= 1'b0;
        end else begin
          reg_gap_active <= 1'b0;
          reg_gap_pending <= 1'b0;
          reg_gap_end_req <= 1'b0;
          reg_gap_end_busy <= 1'b0;
        end

        // Process one active trigger at its exact NTU mark.
        casez ({w_trigger_tick,
                ((w_ntu_tick & reg_cache_valid & ~reg_list_done & ~w_cycle_match) | (w_trigger_tick_raw & w_trg_par_bad)),
                (w_ntu_tick & reg_cache_valid & ~reg_list_done & (w_trigger_mark < reg_cycle_time))})
          3'b1??: begin
            casez (w_trigger_type)
              3'(LPARA_TRIG_TX_REF), 3'(LPARA_TRIG_TX_REF_GAP): begin
            if (i_tm_en) begin
              if (w_gap_start_trig) begin
                reg_gap_active <= 1'b1;
                reg_gap_pending <= 1'b0;
                reg_sync_state <= 2'(LPARA_SYNC_GAP);
                reg_irq_event[LPARA_EVT_GAP] <= 1'b1;
              end else if (w_ref_delay_needed) begin
                // backup master (or master not yet known): start the offset; the reference message follows when it has run out
                reg_ref_delay <= w_refo_eff;
                reg_ref_delay_act <= 1'b1;
              end else if (!o_tt_ref_frame_valid_can) begin
                reg_irq_event[LPARA_EVT_TXU] <= 1'b1;
              end
            end else begin
              reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
              reg_tt_fail <= 1'b1;
              reg_err_level <= 2'(LPARA_TT_SEVERE);
            end
              end
              3'(LPARA_TRIG_TX_SINGLE), 3'(LPARA_TRIG_TX_MERGED): begin
            if ((reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)) && !reg_gap_active &&
                (7'(w_trigger_msg) < 7'(PARA_CANFD_TXBUF_MAX))) begin
              if (reg_tx_window_left == 16'd0) begin
                reg_tx_window_seq <= reg_tx_window_seq + 32'd1;
                reg_tx_trigger_window_seq <= reg_tx_window_seq + 32'd1;
              end else begin
                reg_tx_trigger_window_seq <= reg_tx_window_seq;
              end
              if (i_tx_trigger_ready_can) begin
                reg_tx_trigger_valid <= 1'b1;
                reg_tx_trigger_buf <= w_trigger_msg;
                reg_tx_trigger_merged <= (w_trigger_type == 3'(LPARA_TRIG_TX_MERGED));
              end else begin
                // A full trigger CDC queue drops this scheduled opportunity and records its buffer.
                reg_ttb_miss[LPARA_TTB_IDX_W'(w_trigger_msg)] <= 1'b1;
              end
              reg_tx_window_left <= {8'd0, i_tx_en_window};
              // Count each activated ordinary Tx trigger across the complete matrix.
              reg_tx_count_matrix <= reg_tx_count_matrix + 8'd1;
            end else if (7'(w_trigger_msg) >= 7'(PARA_CANFD_TXBUF_MAX)) begin
              reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
              reg_tt_fail <= 1'b1;
              reg_err_level <= 2'(LPARA_TT_SEVERE);
            end
              end
              3'(LPARA_TRIG_RX): begin
            if ((reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)) && !reg_gap_active &&
                (7'(w_trigger_msg) < 7'(PARA_CANFD_RXBUF_MAX)) &&
                !reg_rx_seen[w_trigger_msg]) begin
              reg_ttr_miss[w_trigger_msg] <= 1'b1;
            end
              end
              3'(LPARA_TRIG_WATCH), 3'(LPARA_TRIG_WATCH_GAP): begin
            if (reg_gap_pending && !reg_gap_active && (reg_sync_state == 2'(LPARA_SYNC_SCHEDULE))) begin
              // the reference message of this cycle announced a gap: no reference message is expected, the gap starts (TBD-068)
              reg_gap_active <= 1'b1;
              reg_gap_pending <= 1'b0;
              reg_sync_state <= 2'(LPARA_SYNC_GAP);
              reg_irq_event[LPARA_EVT_GAP] <= 1'b1;
            end else if (reg_sync_state == 2'(LPARA_SYNC_OUT)) begin
              reg_irq_event[LPARA_EVT_IWT] <= 1'b1;
              reg_err_level <= 2'(LPARA_TT_SEVERE);
            end else begin
              // the reference message did not arrive by the Watch trigger (TBD-067): also on a bus without any other frame
              reg_irq_event[LPARA_EVT_WTR] <= 1'b1;
              reg_tt_fail <= 1'b1;
              reg_err_level <= 2'(LPARA_TT_SEVERE);
            end
              end
              default: begin
            reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
            reg_tt_fail <= 1'b1;
            reg_err_level <= 2'(LPARA_TT_SEVERE);
              end
            endcase
            if (reg_sched_idx == LPARA_TRIG_IDX_W'(reg_loaded_num - 7'd1))
              reg_list_done <= 1'b1;
            else
              reg_sched_idx <= reg_sched_idx + 1'b1;
          end
          3'b01?: begin
            if (reg_sched_idx == LPARA_TRIG_IDX_W'(reg_loaded_num - 7'd1))
              reg_list_done <= 1'b1;
            else
              reg_sched_idx <= reg_sched_idx + 1'b1;
          end
          3'b001: begin
            reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
            reg_tt_fail <= 1'b1;
            reg_err_level <= 2'(LPARA_TT_SEVERE);
          end
          default: begin end
        endcase

        // Consume direct reference results and begin the next basic cycle on success.
        if (i_tt_ref_result_valid_can && o_tt_ref_result_ready_can) begin
          if (i_tt_ref_result_success_can) begin
            // The direct Tx reference result also uses its previously captured SOF mark.
            reg_cycle_time <= $bits(reg_cycle_time)'(reg_local_time - reg_sync_mark);
            if (reg_cycle_count == i_matrix_cycles_last) begin
              reg_cycle_count <= '0;
              reg_matrix_ok <= (reg_sync_state != 2'(LPARA_SYNC_OUT));
            end else begin
              reg_cycle_count <= reg_cycle_count + 6'd1;
            end
            reg_gap_active <= 1'b0;
            reg_master_st <= 2'd1;
            reg_gap_pending <= (i_tt_mode == 2'(LPARA_TT_MODE_EVT_SYNC)) & reg_ref_nig_tx;
            reg_disc_nxt <= 1'b0;
            if (i_tm_en && (PARA_CANFD_TT_L2_EN == 32'd1)) begin
              reg_global_offset <= '0;
              reg_global_phase_valid <= 1'b1;
              reg_qcs <= 1'b0;
              reg_ref_history_valid <= 1'b0;
            end
            reg_sched_idx <= '0;
            reg_list_done <= 1'b0;
            reg_rx_seen <= '0;
            reg_irq_event[LPARA_EVT_SBC] <= 1'b1;
            if (((reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)) ||
                 (reg_sync_state == 2'(LPARA_SYNC_GAP))) &&
                (reg_cycle_count == i_matrix_cycles_last)) begin
              if (reg_matrix_ok && (reg_tx_count_matrix < i_expected_tx_triggers))
                reg_irq_event[LPARA_EVT_TXU] <= 1'b1;
              else if (reg_matrix_ok && (reg_tx_count_matrix > i_expected_tx_triggers))
                reg_irq_event[LPARA_EVT_TXO] <= 1'b1;
              reg_tx_count_matrix <= '0;
            end
            reg_evt_sync_mark <= 1'b1;
            if (reg_sync_state == 2'(LPARA_SYNC_OUT))
              reg_sync_state <= 2'(LPARA_SYNC_FIRST);
            else begin
              reg_sync_state <= 2'(LPARA_SYNC_SCHEDULE);
              reg_irq_event[LPARA_EVT_CSM] <= 1'b1;
            end
          end else if (i_tt_ref_result_cancel_can || i_tt_ref_result_err_can ||
                       i_tt_ref_result_arb_lost_can) begin
            reg_irq_event[LPARA_EVT_TXU] <= 1'b1;
          end
        end

        // Expire start permission at the end of its configured Tx_Enable interval.
        if (w_ntu_tick && (reg_tx_window_left != 16'd0))
          reg_tx_window_left <= reg_tx_window_left - 16'd1;

        // Report a time-mark event and arm/capture the one-shot stopwatch.
        if (w_ntu_tick && (w_tmark_value == i_tmark)) begin
          reg_evt_time_mark <= 1'b1;
          reg_irq_event[LPARA_EVT_TMI] <= 1'b1;
        end
        reg_swatch_d <= w_tt_swatch_trig_sync;
        if (w_swatch_edge && w_swatch_en && reg_swatch_armed) begin
          reg_stopwatch <= w_swatch_value;
          reg_swatch_armed <= 1'b0;
          reg_irq_event[LPARA_EVT_SWE] <= 1'b1;
        end else if (!w_swatch_en) begin
          reg_swatch_armed <= 1'b1;
        end

        // Watchdog limit is appwd_lim times 256 NTU; zero disables it.
        if (i_appwd_kick) begin
          reg_appwd_units <= '0;
          reg_appwd_fraction <= '0;
        end else if (w_ntu_tick && (i_appwd_lim != 8'd0)) begin
          if (&reg_appwd_fraction) begin
            reg_appwd_fraction <= '0;
            if (reg_appwd_units == (i_appwd_lim - 8'd1)) begin
              reg_irq_event[LPARA_EVT_APW] <= 1'b1;
              reg_tt_fail <= 1'b1;
              reg_err_level <= 2'(LPARA_TT_SEVERE);
            end else begin
              reg_appwd_units <= reg_appwd_units + 8'd1;
            end
          end else begin
            reg_appwd_fraction <= reg_appwd_fraction + 8'd1;
          end
        end

        // Error level is a product-profile summary; fatal faults latch level 3.
        casez ({reg_tt_fail, reg_irq_event[LPARA_EVT_TXO], reg_irq_event[LPARA_EVT_TXU]})
          3'b1??:   reg_err_level <= 2'(LPARA_TT_SEVERE);
          3'b01?:   reg_err_level <= 2'(LPARA_TT_ERR);
          3'b001:   reg_err_level <= 2'd1;
          default:  reg_err_level <= reg_err_level;
        endcase
      end
    end
  end

  // Each command level is consumed at its rising edge; the done pulse clears its CSR bit.
  // Bit 0 appwd_kick, bit 1 gap_nig, bit 2 gap_fgp.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_cmd_done
    if (!i_rst_n_can) begin
      reg_cmd_level_d <= '0;
      reg_cmd_done <= '0;
    end else begin
      reg_cmd_level_d <= {i_gap_fgp, i_gap_nig, i_appwd_kick};
      reg_cmd_done <= {i_gap_fgp, i_gap_nig, i_appwd_kick} & ~reg_cmd_level_d;
    end
  end

  assign o_tt_cmd_done_can = reg_cmd_done;
  // The event-synchronised mode and the stop watch follow their configuration fields.
  assign w_event_sync_mode = (i_tt_mode == 2'(LPARA_TT_MODE_EVT_SYNC));
  assign w_swatch_en = |i_swatch_src;
  // TT is active when a mode is selected and no fatal failure stopped it; in_gap is the gap status.
  assign o_tt_active_can = (i_tt_mode != 2'd0) & ~reg_tt_fail;
  assign o_tt_in_gap_can = reg_gap_active;
  assign o_tt_master_st_can = reg_master_st;

endmodule

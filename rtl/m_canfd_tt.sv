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
  // Parameter Description: build the parity bit of each trigger cache word (SM-13, TBD-060,
  // REQ-SAFE-008).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_TRG_BUILD = 32'd0,
  // Parameter Description: build the sanity check of the trigger read (SM-16 (a), TBD-060,
  // REQ-SAFE-012).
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
  // Width of the per-buffer Rx activity vector: at least one bit, so that PARA_CANFD_RXBUF_MAX = 0
  // (no dedicated Rx buffer, a legal value) elaborates; with 0 the bit is tied to 0 by the top and
  // never read (the Rx trigger check needs a buffer index below PARA_CANFD_RXBUF_MAX)
  localparam logic [31:0] LPARA_RXB_SEEN_W = (PARA_CANFD_RXBUF_MAX == 32'd0) ?
                                             32'd1 : PARA_CANFD_RXBUF_MAX,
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
  // Reference message layout in the frame record (HDS 10.13.5): data byte 0 starts at record bit
  // 128
  localparam logic [31:0] LPARA_REF_DATA_LSB = 32'd128,                       // data byte 0
  localparam logic [31:0] LPARA_REF_COUNT_LSB = LPARA_REF_DATA_LSB,  // byte 0 [5:0] Cycle_Count
  localparam logic [31:0] LPARA_REF_NIG_BIT = LPARA_REF_DATA_LSB + 32'd7,  // byte 0 [7] Next_is_Gap
  localparam logic [31:0] LPARA_REF_B1_LSB = LPARA_REF_DATA_LSB + 32'd8,  // byte 1
  localparam logic [31:0] LPARA_REF_DISC_BIT = LPARA_REF_B1_LSB,              // byte 1 [0] Disc
  localparam logic [31:0] LPARA_REF_MARK_LSB = LPARA_REF_DATA_LSB + 32'd16,  // bytes 2, 3
  localparam logic [31:0] LPARA_REF_FRAME_MIN_W = LPARA_REF_MARK_LSB + 32'd16,
  localparam logic [31:0] LPARA_REF_BYTE_W = 32'd8,
  localparam logic [31:0] LPARA_REF_MARK_W = 32'd16,
  localparam logic [31:0] LPARA_REF_COUNT_W = 32'd6,
  localparam logic [31:0] LPARA_REF_DLC_MAX = 32'd8,
  localparam logic [31:0] LPARA_REF_DLC_L2_MIN = 32'd4,
  localparam logic [31:0] LPARA_SDL_EXP_BASE = 32'd5,
  localparam logic [31:0] LPARA_DRIFT_DIV_CYCLES = 32'd34,
  localparam logic [31:0] LPARA_TIME_SRC_GLOBAL = 32'd2,
  localparam logic [31:0] LPARA_SWATCH_SRC_CYCLE = 32'd2,
  localparam logic [31:0] LPARA_SWATCH_SRC_GLOBAL = 32'd3,
  localparam logic [31:0] LPARA_MASTER_BACKUP = 32'd2,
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
  input  wire  [15:0]                     i_numcfg_ecs_can,  // NumCfg of the ECS command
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
  input  wire  [6:0]                      i_refo,            // backup master offset
  input  wire                             i_bus_idle_can,
  input  wire                             i_trg_chk_en_can,   // run-time enable of SM-13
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
  input  wire                             i_swe_raw_can,      // cfd_ttirq_raw.swe
  input  wire                             i_bus_off_can,  // CAN-domain bus-off state (S3 source)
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
  output logic                            o_tt_s3_can,  // S3 latched: hardware INIT request (level)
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
  // SM-13: even parity of each cache word, written with the word
  logic reg_trigger_par [PARA_CANFD_TRIG_NUM-1:0];
  logic w_trg_par_bad;
  logic w_trg_rd;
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
  // A trigger-word response is still in flight after INIT stopped the load (BUG-324)
  logic reg_cache_rsp_drop;
  logic reg_cache_valid;
  logic reg_init_d;
  logic [17:0] reg_num_act;         // NumCfg + SDL (up to 131071 + 4096) needs 18 bits (BUG-620)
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
  logic [33:0] reg_drift_dividend;
  logic [15:0] reg_drift_divisor;
  logic [15:0] reg_drift_remainder;
  logic [32:0] reg_drift_quotient;
  logic [5:0] reg_drift_count;
  logic [5:0] reg_cycle_count;
  logic [7:0] reg_tx_count_matrix;
  logic [1:0] reg_sync_state;
  logic [1:0] reg_err_level;
  logic [1:0] reg_err_level_prev;
  logic reg_tt_fail;
  logic reg_gap_active;
  // The running basic cycle carried Next_is_Gap = 1: the gap starts at its end (TBD-068)
  logic reg_gap_pending;
  logic reg_gap_end_req;      // the time master has to send the reference message that ends the gap
  logic reg_gap_end_busy;     // that reference message was accepted and has no result yet
  // 0 time slave or master off, 1 current time master, 2 backup time master (TBD-071)
  logic [1:0] reg_master_st;
  logic [6:0] reg_ref_delay;  // NTU left before a backup master sends its reference message
  logic reg_ref_delay_act;
  // The delay is over: the reference message waits for an idle bus and the frame engine
  logic reg_ref_late_req;
  logic [6:0] w_refo_eff;
  logic w_ref_delay_needed;
  // The software command `nig` waits for the next reference message of the time master (TBD-070)
  logic reg_nig_req;
  // Next_is_Gap of the reference message that the frame engine accepted last
  logic reg_ref_nig_tx;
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
  logic [15:0] w_cycle_time_nxt;
  logic [15:0] w_irq_base;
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
  logic w_unused_ref_id_lsb;
  logic [7:0] w_ref_byte0;
  logic [7:0] w_ref_byte1;
  logic [15:0] w_global_time;
  logic [15:0] w_offset_target;
  logic [15:0] w_offset_err;
  logic [15:0] w_offset_step;
  logic [15:0] w_ref_master_mark;
  logic [15:0] w_drift_d_local;
  logic [15:0] w_drift_d_master;
  logic [33:0] w_drift_product;
  logic [16:0] w_div_remainder_shift;
  logic [15:0] w_div_remainder_nxt;
  logic [33:0] w_div_quotient_nxt;
  logic w_div_subtract;
  logic [17:0] w_drift_candidate;
  logic [17:0] w_drift_delta;
  logic [17:0] w_drift_sdl;
  logic w_rx_ref_match;
  logic w_swatch_edge;
  logic [15:0] w_tmark_value;
  logic [15:0] w_swatch_value;
  // TT built, enabled and in a time-triggered mode (2 or 3); mode 1 is configuration only
  logic w_tt_run;
  logic w_tt_built;                 // TT built and enabled
  logic w_ref_success;              // successful result of the own reference message in this clock
  logic w_skip;                     // the current list entry belongs to another basic cycle
  // The reference trigger variant of the gap state: Tx_Ref outside, Tx_Ref_Gap inside a gap
  logic w_ref_trig_sel;
  logic [5:0] w_ref_count_nxt;      // cycle count carried by the next own reference message
  // Cycle count of the reference message that the frame engine accepted last
  logic [5:0] reg_ref_count_tx;
  // Disc of the reference message that the frame engine accepted last
  logic reg_ref_disc_tx;
  logic [1:0] reg_sync_state_prev;
  logic reg_swe_raw_d;
  logic [16:0] reg_num_cfg;         // NumCfg in use: INIT snapshot, or the value carried by ECS
  logic reg_bus_off_d;
  logic reg_msg_seen;               // a frame was received since INIT
  logic reg_iwt_done;
  // The Initial_Watch_Trigger holds level 3 until the first reference message
  logic reg_iwt_lvl;
  logic [1:0] reg_lvl_cycle;        // worst S1/S2 level of the running matrix cycle
  logic reg_mtx_end_d;              // a matrix cycle ended in the previous clock
  logic w_mtx_end;
  logic [1:0] w_lvl_evt;
  logic [1:0] w_lvl_run;
  // trigger-list checks during the cache load (HDS 10.13.4)
  logic [2:0] w_ld_type;
  logic [6:0] w_ld_code;
  logic [15:0] w_ld_mark;
  logic w_ld_last;
  logic w_ld_err;
  logic w_ld_end_ok;
  logic [2:0] reg_prev_type;
  logic [6:0] reg_prev_code;
  logic [16:0] reg_txwin_end;
  logic [6:0] reg_txwin_code;
  logic reg_txwin_open;
  logic reg_watch_seen;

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

  // Two cycle codes are active in a common basic cycle when their phases agree in the bits of the
  // shorter period.
  function automatic logic f_code_overlap(input logic [6:0] i_code_a,
                                          input logic [6:0] i_code_b);
    logic [5:0] v_mask_a;
    logic [5:0] v_mask_b;
    begin
      casez (i_code_a[6:1])
        6'b000000: v_mask_a = 6'b000000;
        6'b000001: v_mask_a = 6'b000001;
        6'b00001?: v_mask_a = 6'b000011;
        6'b0001??: v_mask_a = 6'b000111;
        6'b001???: v_mask_a = 6'b001111;
        6'b01????: v_mask_a = 6'b011111;
        default:   v_mask_a = 6'b111111;
      endcase
      casez (i_code_b[6:1])
        6'b000000: v_mask_b = 6'b000000;
        6'b000001: v_mask_b = 6'b000001;
        6'b00001?: v_mask_b = 6'b000011;
        6'b0001??: v_mask_b = 6'b000111;
        6'b001???: v_mask_b = 6'b001111;
        6'b01????: v_mask_b = 6'b011111;
        default:   v_mask_b = 6'b111111;
      endcase
      f_code_overlap = (((i_code_a[5:0] ^ i_code_b[5:0]) & v_mask_a & v_mask_b) == 6'd0);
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
  assign w_micro_tick = (reg_num_act != 18'd0) & (w_acc_sum >= {1'b0, reg_num_act});
  assign w_ntu_tick = w_micro_tick & (&reg_micro_cnt);
  // TT runs only in a build with TT, with the TT feature enabled and in a time-triggered mode (2 or
  // 3); mode 1 is configuration only and behaves as event-driven CAN (D-318-1)
  assign w_tt_built = (PARA_CANFD_TT_EN == 32'd1) & i_tt_en;
  assign w_tt_run = w_tt_built & i_tt_mode[1];
  assign w_cache_start = reg_init_d & ~i_init & w_tt_run;
  // Fields of the trigger word at the schedule index.
  assign w_trigger_word = reg_trigger_cache[reg_sched_idx];
  assign w_trigger_type = w_trigger_word[31:29];
  assign w_trigger_msg = w_trigger_word[28:23];
  assign w_trigger_cycle_code = w_trigger_word[22:16];
  assign w_trigger_mark = w_trigger_word[15:0];
  assign w_cycle_match = f_cycle_match(w_trigger_cycle_code, reg_cycle_count);
  // SM-13: a trigger word whose parity does not match is not executed; it is skipped like a trigger
  // of another cycle (the stop reaction of cfd_saf_rct then leaves the time-triggered operation).
  // The word is read when its mark comes or when it is skipped. A build without the mechanism never
  // enables it.
  assign w_trg_par_bad = i_trg_chk_en_can & (PARA_CANFD_SAF_TRG_BUILD == 32'd1) &
                         (^w_trigger_word ^ reg_trigger_par[reg_sched_idx]);
  // Qualify each trigger only on the exact network-time-unit edge.
  assign w_trigger_tick = w_trigger_tick_raw & ~w_trg_par_bad;
  // A matching entry is read at its mark; an entry of another basic cycle is read (skipped) in any
  // CAN clock.
  assign w_trg_rd = reg_cache_valid & ~reg_list_done &
                      (w_cycle_match ? (w_ntu_tick & (reg_cycle_time == w_trigger_mark)) : 1'b1);
  // Skip an entry of another basic cycle in every CAN clock (not one per NTU); a reference restart
  // of the list in this clock wins (received reference or own successful reference)
  assign w_ref_success = i_tt_ref_result_valid_can & o_tt_ref_result_ready_can &
                         i_tt_ref_result_success_can;
  // The entry of another cycle is skipped unless the list restarts.
  assign w_skip = reg_cache_valid & ~reg_list_done & ~w_cycle_match & ~w_rx_ref_match & ~w_ref_success;
  // Report a parity error only when the word is read.
  assign o_trg_par_event_can = w_trg_par_bad & w_trg_rd;
  // SM-16 (a): the trigger read is not earlier than the previous one of the cycle (the list is
  // sorted by time mark) and its index lies in the list
  generate
    if (PARA_CANFD_SAF_SAN_BUILD == 32'd1) begin : gen_trg_san
      logic w_idx_bad;
      logic w_order_bad;
      logic [LPARA_TRIG_IDX_W-1:0] reg_san_idx_d;
      // Index outside the list, and a mark earlier than the previous one.
      assign w_idx_bad = (7'(reg_sched_idx) >= reg_loaded_num);
      assign w_order_bad = (reg_sched_idx != '0) & 
                           (w_trigger_mark < reg_trigger_cache[reg_sched_idx - 1'b1][15:0]);
      // the trigger is read when the index moves to its element
      always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_san_idx
        if (!i_rst_n_can)
          reg_san_idx_d <= '0;
        else
          reg_san_idx_d <= reg_sched_idx;
      end
      // Report the error in the clock in which the element is read.
      assign o_san_event_can = (reg_sched_idx != reg_san_idx_d) & reg_cache_valid &
                               ~reg_list_done & (w_idx_bad | w_order_bad);
    end else begin : gen_no_trg_san
      // Without the mechanism there is no event.
      assign o_san_event_can = 1'b0;
    end
  endgenerate
  // The mark of the current entry is reached in this network time unit.
  assign w_trigger_tick_raw = w_ntu_tick & reg_cache_valid & ~reg_list_done & w_cycle_match &
                          (reg_cycle_time == w_trigger_mark);
  // Mark the reference-message trigger separately for its one-cycle BSP attempt. At the end of a
  // cycle whose reference message had Next_is_Gap = 1 the Tx_Ref_Trigger sends nothing: the gap
  // starts (TBD-068).
  assign w_gap_start_trig = w_trigger_tick & (w_trigger_type == 3'(LPARA_TRIG_TX_REF)) &
                            reg_gap_pending & ~reg_gap_active;
  // A node that is not the current time master waits `refo` NTU after its reference trigger before
  // it sends (TBD-071): a reference message of the current master, which arrives in the meantime,
  // cancels it. The offset 0 means the master priority x 4 (the default rule).
  assign w_refo_eff = (i_refo == 7'd0) ? {2'b00, i_tm_prio, 2'b00} : i_refo;
  assign w_ref_delay_needed = (reg_master_st != 2'd1) & (w_refo_eff != 7'd0);
  // Outside a gap only the Tx_Ref_Trigger sends, in a gap only the Tx_Ref_Trigger_Gap (HDS 10.13.7)
  assign w_ref_trig_sel = ((w_trigger_type == 3'(LPARA_TRIG_TX_REF)) & ~reg_gap_active) |
                          ((w_trigger_type == 3'(LPARA_TRIG_TX_REF_GAP)) & reg_gap_active);
  // A reference message is due at its trigger, at the end of a gap or after the offset.
  assign w_ref_due = (w_trigger_tick & ~w_gap_start_trig & ~w_ref_delay_needed & w_ref_trig_sel) |
                     reg_gap_end_req | (reg_ref_late_req & i_bus_idle_can);
  // The low three bits of the configured identifier are not used: the priority of the time master
  // takes their place.
  assign w_unused_ref_id_lsb = ^i_ref_id[2:0];
  // Normalize the reference identifier and replace the low three ID bits with master priority.
  assign w_ref_id_effective = i_ref_xtd ? {i_ref_id[28:3], i_tm_prio} :
                                          {i_ref_id[28:21], i_tm_prio, 18'b0};
  // Count of the basic cycle that the next own reference message starts; the first reference of a
  // node out of synchronisation starts cycle 0
  assign w_ref_count_nxt = (reg_sync_state == 2'(LPARA_SYNC_OUT)) ? 6'd0 :
                           ((reg_cycle_count == i_matrix_cycles_last) ? 6'd0 : (reg_cycle_count + 6'd1));
  // Build reference byte zero from the gap request and the count of the cycle that it starts.
  // The reference message that ends a gap never announces a new gap.
  assign w_ref_byte0 = {((reg_nig_req | (i_gap_epe & w_tt_evt_trig_sync)) &
                         w_event_sync_mode & ~reg_gap_end_req & ~reg_gap_end_busy), 1'b0, w_ref_count_nxt};
  // Level 2 carries the three fractional microticks and the current macro-time mark.
  assign w_ref_byte1 = {reg_micro_cnt, 4'b0000, reg_disc_nxt};
  assign w_global_time = reg_local_time + reg_global_offset;
  assign w_ref_master_mark = i_rx_frame_can[LPARA_REF_MARK_LSB +: LPARA_REF_MARK_W];
  assign w_drift_d_local = reg_sync_mark - reg_prev_ref_mark;
  assign w_drift_d_master = w_ref_master_mark - reg_prev_master_mark;
  assign w_drift_product = 34'(reg_num_act) * 34'(w_drift_d_local);
  // Compute one restoring-division step for the level-2 NumAct compensation.
  assign w_div_remainder_shift = {reg_drift_remainder, reg_drift_dividend[33]};
  assign w_div_subtract = (w_div_remainder_shift >= {1'b0, reg_drift_divisor});
  assign w_div_remainder_nxt = 16'(w_div_subtract ?
                                    (w_div_remainder_shift - {1'b0, reg_drift_divisor}) :
                                    w_div_remainder_shift);
  // Shift the quotient and expose the candidate NumAct and its SDL distance.
  assign w_div_quotient_nxt = {reg_drift_quotient[32:0], w_div_subtract};
  // Finish the quotient selection and compute its absolute distance from NumCfg.
  assign w_drift_candidate = w_div_quotient_nxt[17:0];
  assign w_drift_delta = (w_drift_candidate >= {1'b0, reg_num_cfg}) ?
                         (w_drift_candidate - {1'b0, reg_num_cfg}) : ({1'b0, reg_num_cfg} - w_drift_candidate);
  // Convert the programmable ldsdl field to its SDL threshold.
  assign w_drift_sdl = 18'd1 << (4'(i_ldsdl) + 4'(LPARA_SDL_EXP_BASE));
  // Convert reference marks to local modulo-16-bit elapsed values.
  assign w_offset_target = w_ref_master_mark - reg_sync_mark;
  assign w_offset_err = w_offset_target - reg_global_offset;
  // Arithmetic half-step low-pass correction in modulo-16-bit global-time space. step = (err >>> 1)
  // + err[0] in the 16-bit modulo space (DEC-099); the carry of the low bit reaches bit 15
  assign w_offset_step = {w_offset_err[15], w_offset_err[15:1]} + 16'(w_offset_err[0]);
  // Accept only a matching Classical reference frame for time synchronization.
  assign w_rx_ref_match = w_tt_run & i_rx_frame_valid_can & ~i_rx_frame_can[29] &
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
    casez (i_swatch_src)   // BUG-616: sws 1 local, 2 cycle, 3 global (0 = stop-watch off)
      2'd1: w_swatch_value = reg_local_time;
      LPARA_SWATCH_SRC_CYCLE[1:0]: w_swatch_value = reg_cycle_time;
      LPARA_SWATCH_SRC_GLOBAL[1:0]:
        w_swatch_value = (PARA_CANFD_TT_L2_EN == 32'd1) ? w_global_time : reg_local_time;
      default: w_swatch_value = reg_local_time;
    endcase
  end

  // Trigger-list checks while the words arrive (HDS 10.13.4, REQ-TT-004): list order, the merged
  // chain, an Rx trigger inside the Tx_Enable window of a Tx trigger of a common cycle, two
  // triggers at the same mark in a common cycle, and an EndOfList word before the Watch trigger. An
  // EndOfList word after a Watch trigger ends the list.
  assign w_ld_type = i_tt_ram_rdata_can[31:29];
  assign w_ld_code = i_tt_ram_rdata_can[22:16];
  assign w_ld_mark = i_tt_ram_rdata_can[15:0];
  assign w_ld_last = (reg_load_idx == LPARA_TRIG_IDX_W'(reg_loaded_num - 7'd1));
  assign w_ld_end_ok = (w_ld_type == 3'(LPARA_TRIG_END)) & reg_watch_seen;
  assign w_ld_err = ((w_ld_type == 3'(LPARA_TRIG_END)) & ~reg_watch_seen) |
                    (reg_prev_valid & (w_ld_type != 3'(LPARA_TRIG_END)) & (w_ld_mark < reg_prev_mark)) |
                    (reg_prev_valid & (reg_prev_type == 3'(LPARA_TRIG_TX_MERGED)) &
                     (w_ld_type != 3'(LPARA_TRIG_TX_SINGLE)) & (w_ld_type != 3'(LPARA_TRIG_TX_MERGED))) |
                    (w_ld_last & (w_ld_type == 3'(LPARA_TRIG_TX_MERGED))) |
                    ((w_ld_type == 3'(LPARA_TRIG_RX)) & reg_txwin_open & f_code_overlap(w_ld_code, reg_txwin_code) &
                     ({1'b0, w_ld_mark} < reg_txwin_end)) |
                    (reg_prev_valid & (w_ld_type != 3'(LPARA_TRIG_END)) & (w_ld_mark == reg_prev_mark) &
                     f_code_overlap(w_ld_code, reg_prev_code));
  // A matrix cycle ends when a reference message starts cycle 0 (received, or the own one with
  // success)
  assign w_mtx_end = (w_rx_ref_match & (i_rx_frame_can[LPARA_REF_COUNT_LSB +: LPARA_REF_COUNT_W] == 6'd0)) |
                     (w_ref_success & (reg_ref_count_tx == 6'd0));
  // S1/S2 level of the TT events of the previous clock: txo is S2, txu and gte are S1
  // (levels 2 and 1).
  assign w_lvl_evt = reg_irq_event[LPARA_EVT_TXO] ? 2'(LPARA_TT_ERR) :
                     ((reg_irq_event[LPARA_EVT_TXU] | reg_irq_event[LPARA_EVT_GTE]) ? 2'd1 : 2'd0);
  // Worst level of the running matrix cycle, with the events of the previous clock.
  assign w_lvl_run = (w_lvl_evt > reg_lvl_cycle) ? w_lvl_evt : reg_lvl_cycle;

  // Hold a trigger address until CDC accepts it and hold response-ready during the return phase.
  always_comb begin : p_com_ram_req
    o_tt_ram_req_can = reg_cache_loading & ~reg_cache_wait_rsp & ~reg_cache_rsp_drop;
    o_tt_ram_addr_can = 32'(i_trig_start) + 32'(reg_load_idx);
    o_tt_ram_rsp_ready_can = reg_cache_wait_rsp | reg_cache_rsp_drop;
  end

  // Discard the response of a request that was in flight when INIT stopped the cache load (BUG-324)
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_cache_rsp_drop
    if (!i_rst_n_can)
      reg_cache_rsp_drop <= 1'b0;
    else if (reg_cache_rsp_drop && i_tt_ram_rsp_valid_can)
      reg_cache_rsp_drop <= 1'b0;
    else if (i_init && ((reg_cache_wait_rsp && !i_tt_ram_rsp_valid_can) || (o_tt_ram_req_can && i_tt_ram_req_ready_can)))
      reg_cache_rsp_drop <= 1'b1;
    else
      reg_cache_rsp_drop <= reg_cache_rsp_drop;
  end

  // Build the Classic reference frame in the fixed four-metadata-word record.
  always_comb begin : p_com_reference_frame
    o_tt_ref_frame_can = '0;
    o_tt_ref_frame_can[30:0] = {i_ref_xtd, 1'b0, w_ref_id_effective};
    o_tt_ref_frame_can[53:48] = {2'b00, i_ref_dlc};
    if (LPARA_FRAME_W >= LPARA_REF_FRAME_MIN_W) begin
      o_tt_ref_frame_can[LPARA_REF_DATA_LSB +: LPARA_REF_BYTE_W] = w_ref_byte0;
      if (PARA_CANFD_TT_L2_EN == 32'd1) begin
        o_tt_ref_frame_can[LPARA_REF_B1_LSB +: LPARA_REF_BYTE_W] = w_ref_byte1;
        o_tt_ref_frame_can[LPARA_REF_MARK_LSB +: LPARA_REF_MARK_W] = w_global_time;
      end
    end
    o_tt_ref_frame_valid_can = w_ref_due & i_tm_en & i_tt_ref_frame_ready_can &
                               i_tx_permit_power_can & ~reg_tt_fail;
    o_tt_ref_result_ready_can = i_cdc_ready_can;
  end

  // The reference frame waits in the frame engine for its SOF: keep the permit from its acceptance
  // up to the next SOF sample.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_ref_hold
    if (!i_rst_n_can)
      reg_ref_hold <= 1'b0;
    else if (i_init | i_sof_sample_can | reg_tt_fail)
      reg_ref_hold <= 1'b0;
    else if (o_tt_ref_frame_valid_can)
      reg_ref_hold <= 1'b1;
  end

  // Gate only new ordinary SOFs; an active frame is completed by the frame engine. The permit is
  // also high in the clock of a reference trigger of a time master, so that the reference message
  // passes the same gate (TBD-033).
  always_comb begin : p_com_tx_window
    o_tx_permit_can = (PARA_CANFD_TT_EN != 32'd1) | ~i_tt_en | ~i_tt_mode[1] |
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
    o_tt_s3_can = reg_tt_fail;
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

  // The cycle time starts at the list start (0 while the cache loads); out of synchronisation it
  // stops at its maximum until a reference message arrives (Initial_Watch_Trigger, D-317-2).
  always_comb begin : p_com_cycle_time
    w_cycle_time_nxt = reg_cycle_time + 16'd1;
    casez ({reg_cache_valid, (reg_sync_state == 2'(LPARA_SYNC_OUT)) & (reg_cycle_time == 16'hFFFF)})
      2'b0?: w_cycle_time_nxt = '0;
      2'b11: w_cycle_time_nxt = reg_cycle_time;
      default: w_cycle_time_nxt = reg_cycle_time + 16'd1;
    endcase
  end

  // Events of a state change outside INIT: cel reports a new error level, csm every change of the
  // synchronisation state (HDS 10.13.10, D-319-1).
  always_comb begin : p_com_irq_base
    w_irq_base = '0;
    w_irq_base[LPARA_EVT_CEL] = ~i_init & (reg_err_level != reg_err_level_prev);
    w_irq_base[LPARA_EVT_CSM] = ~i_init & (reg_sync_state != reg_sync_state_prev);
  end

  // Trigger cache and its parity: storage without a reset, so it has its own block; in the block of
  // the sequencer the reset would be a write enable (BUG-611). reg_cache_valid covers the content.
  always_ff @(posedge i_clk_can) begin : p_ff_trigger_cache
    if (!i_init && reg_cache_wait_rsp && i_tt_ram_rsp_valid_can &&
        !(i_tt_ram_err_can || i_tt_ram_err_unc_can)) begin
      reg_trigger_cache[reg_load_idx] <= i_tt_ram_rdata_can;
      reg_trigger_par[reg_load_idx] <= ^i_tt_ram_rdata_can;
    end
  end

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
      reg_ref_count_tx <= '0;
      reg_ref_disc_tx <= 1'b0;
      reg_sync_state_prev <= 2'(LPARA_SYNC_OUT);
      reg_swe_raw_d <= 1'b0;
      reg_num_cfg <= '0;
      reg_bus_off_d <= 1'b0;
      reg_msg_seen <= 1'b0;
      reg_iwt_done <= 1'b0;
      reg_iwt_lvl <= 1'b0;
      reg_lvl_cycle <= '0;
      reg_mtx_end_d <= 1'b0;
      reg_prev_type <= '0;
      reg_prev_code <= '0;
      reg_txwin_end <= '0;
      reg_txwin_code <= '0;
      reg_txwin_open <= 1'b0;
      reg_watch_seen <= 1'b0;
    end else begin
      reg_init_d <= i_init;
      // One-clock done pulses of the ECS and SGT commands: cleared in every clock and set below in
      // the clock of a command. Without this default the registers were set-only: a latch in the
      // build without PARA_CANFD_TT_EXTSYNC_EN (DC ELAB-395) and a done level stuck high after the
      // first command with it.
      reg_ecs_clear <= 1'b0;
      reg_sgt_clear <= 1'b0;
      reg_ecs_level_d <= i_tt_ecs_cmd_can;
      reg_irq_event <= w_irq_base;
      reg_ttb_miss <= '0;
      reg_ttr_miss <= '0;
      reg_evt_ram_flt <= 1'b0;
      reg_evt_time_mark <= 1'b0;
      reg_evt_sync_mark <= 1'b0;
      reg_tx_trigger_valid <= 1'b0;
      reg_sync_state_prev <= reg_sync_state;
      reg_swe_raw_d <= i_swe_raw_can;
      reg_bus_off_d <= i_bus_off_can;
      reg_mtx_end_d <= w_mtx_end;

      // Track severity transitions once per active clock.
      reg_err_level_prev <= reg_err_level;

      if (i_init) begin
        // Invalidate descriptors retained from an earlier INIT session.
        if (!reg_init_d)
          reg_tx_window_seq <= reg_tx_window_seq + 32'd1;
        reg_num_act <= {1'b0, w_num_cfg};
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
        reg_num_cfg <= w_num_cfg;
        reg_ref_count_tx <= '0;
        reg_ref_disc_tx <= 1'b0;
        reg_msg_seen <= 1'b0;
        reg_iwt_done <= 1'b0;
        reg_iwt_lvl <= 1'b0;
        reg_lvl_cycle <= '0;
        reg_prev_type <= '0;
        reg_prev_code <= '0;
        reg_txwin_open <= 1'b0;
        reg_watch_seen <= 1'b0;
      end else begin
        // Capture Sync_Mark at the sampled SOF for both local Tx and received frames.
        if (i_sof_sample_can)
          reg_sync_mark <= reg_local_time;

        // Run one restoring-division step per CAN clock for the level-2 NumAct update.
        if (reg_drift_busy) begin
          reg_drift_dividend <= {reg_drift_dividend[32:0], 1'b0};
          reg_drift_remainder <= w_div_remainder_nxt;
          reg_drift_quotient <= 33'(w_div_quotient_nxt);
          if (reg_drift_count == 6'd1) begin
            reg_drift_busy <= 1'b0;
            reg_drift_count <= '0;
            if ((w_div_quotient_nxt[33:18] == 16'd0) &&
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

        // Apply the level-2 time-master commands and clear their sticky CSR request bits. ECS is a
        // CSR level that stays high until its done pulse has cleared it in the BUS domain: it is
        // applied once, at its rising edge (as the commands of DEC-112), and gives one done pulse.
        // ECS loads the NumCfg carried with the command, only in the current time master
        // (REQ-TT-013, D-316-1); the done pulse is given in every node.
        if ((PARA_CANFD_TT_EXTSYNC_EN == 32'd1) && w_ecs_rise) begin
          if (reg_master_st == 2'd1) begin
            reg_num_cfg <= {1'b1, i_numcfg_ecs_can};
            reg_num_act <= {2'b01, i_numcfg_ecs_can};
            reg_ntu_acc <= '0;
          end
          reg_ecs_clear <= 1'b1;
        end
        // Cycle count and Disc of the reference message that the frame engine accepts (used at its
        // result)
        if (o_tt_ref_frame_valid_can) begin
          reg_ref_count_tx <= w_ref_count_nxt;
          reg_ref_disc_tx <= reg_disc_nxt;
        end else if (reg_ref_hold && i_sof_sample_can) begin
          // The frame engine takes mark and Disc_Bit again at the SOF of this message (BUG-660)
          reg_ref_disc_tx <= reg_disc_nxt;
        end
        if ((PARA_CANFD_TT_EXTSYNC_EN == 32'd1) && i_tt_sgt_cmd_can) begin
          reg_global_offset <= i_gt_pre - reg_local_time;
          reg_global_phase_valid <= 1'b1;
          reg_disc_nxt <= 1'b1;
          reg_ref_disc_tx <= 1'b0;   // a later SGT needs a new reference message with Disc = 1
          reg_sgt_clear <= 1'b1;
        end

        // Generate eight microticks per NTU; legal ratios allow multiple clocks per tick.
        if (w_tt_run && i_cdc_ready_can && (i_denom != 14'd0) && (reg_num_act != 18'd0)) begin
          if (w_micro_tick) begin
            reg_ntu_acc <= 18'(w_acc_sum - {1'b0, reg_num_act});
            if (&reg_micro_cnt) begin
              reg_micro_cnt <= '0;
              reg_local_time <= reg_local_time + 16'd1;
              reg_cycle_time <= w_cycle_time_nxt;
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
              (i_tm_en && ((i_ref_dlc == 4'd0) || (i_ref_dlc > 4'(LPARA_REF_DLC_MAX)) ||
                           ((PARA_CANFD_TT_L2_EN == 32'd1) && (i_ref_dlc < 4'(LPARA_REF_DLC_L2_MIN)))))) begin
            reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
            reg_tt_fail <= 1'b1;
            reg_err_level <= 2'(LPARA_TT_SEVERE);
          end else begin
            reg_load_idx <= '0;
            reg_loaded_num <= i_trig_num;
            reg_cache_loading <= 1'b1;
            reg_cache_wait_rsp <= 1'b0;
            reg_prev_valid <= 1'b0;
            reg_txwin_open <= 1'b0;
            reg_watch_seen <= 1'b0;
          end
        end
        if (reg_cache_loading && !reg_cache_wait_rsp && i_tt_ram_req_ready_can &&
            o_tt_ram_req_can)
          reg_cache_wait_rsp <= 1'b1;
        if (reg_cache_wait_rsp && i_tt_ram_rsp_valid_can) begin
          reg_cache_wait_rsp <= 1'b0;
          casez ({(i_tt_ram_err_can | i_tt_ram_err_unc_can), w_ld_err, w_ld_end_ok})
            3'b1??: begin
              reg_cache_loading <= 1'b0;
              reg_cache_valid <= 1'b0;
              reg_prev_valid <= 1'b0;
              reg_evt_ram_flt <= 1'b1;
            end
            3'b01?: begin
              reg_cache_loading <= 1'b0;
              reg_cache_valid <= 1'b0;
              reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
              reg_tt_fail <= 1'b1;
              reg_err_level <= 2'(LPARA_TT_SEVERE);
            end
            3'b001: begin
              // EndOfList after the Watch trigger: the list ends here; later words are unused
              reg_loaded_num <= 7'(reg_load_idx);
              reg_cache_loading <= 1'b0;
              reg_cache_valid <= 1'b1;
              reg_cycle_time <= '0;
              reg_sched_idx <= '0;
              reg_list_done <= 1'b0;
            end
            default: begin
              reg_prev_mark <= w_ld_mark;
              reg_prev_valid <= 1'b1;
              reg_prev_type <= w_ld_type;
              reg_prev_code <= w_ld_code;
              if ((w_ld_type == 3'(LPARA_TRIG_TX_SINGLE)) ||
                  (w_ld_type == 3'(LPARA_TRIG_TX_MERGED))) begin
                reg_txwin_end <= {1'b0, w_ld_mark} + {9'd0, i_tx_en_window};
                reg_txwin_code <= w_ld_code;
                reg_txwin_open <= 1'b1;
              end
              if ((w_ld_type == 3'(LPARA_TRIG_WATCH)) || (w_ld_type == 3'(LPARA_TRIG_WATCH_GAP)))
                reg_watch_seen <= 1'b1;
              if (w_ld_last) begin
                reg_cache_loading <= 1'b0;
                reg_cache_valid <= 1'b1;
                reg_cycle_time <= '0;
                reg_sched_idx <= '0;
                reg_list_done <= 1'b0;
              end else begin
                reg_load_idx <= reg_load_idx + 1'b1;
              end
            end
          endcase
        end

        // Observe received frames and retain per-buffer activity until the next reference boundary.
        // The new-data event of a dedicated Rx buffer comes from the BUS domain through CDC-005
        // after the frame is stored, much later than the frame-valid pulse of the CAN domain, so it
        // is collected on its own (TBD-069); a later clear in this block wins.
        reg_rx_seen <= reg_rx_seen | i_rx_new_data_can;
        if (i_rx_frame_valid_can)
          reg_msg_seen <= 1'b1;
        if (w_rx_ref_match) begin
          if (PARA_CANFD_TT_L2_EN == 32'd1) begin
            if (!reg_global_phase_valid || i_rx_frame_can[LPARA_REF_DISC_BIT])
              reg_global_offset <= w_offset_target;
            else
              reg_global_offset <= reg_global_offset + w_offset_step;
            reg_global_phase_valid <= 1'b1;
            reg_qcs <= 1'b0;
            reg_prev_ref_mark <= reg_sync_mark;
            reg_prev_master_mark <= w_ref_master_mark;
            reg_ref_history_valid <= 1'b1;
            casez ({i_rx_frame_can[LPARA_REF_DISC_BIT], reg_ref_history_valid,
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
          if (((reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)) ||
               (reg_sync_state == 2'(LPARA_SYNC_GAP))) &&
              (reg_cycle_count == i_matrix_cycles_last)) begin
            if (reg_matrix_ok && (reg_tx_count_matrix < i_expected_tx_triggers))
              reg_irq_event[LPARA_EVT_TXU] <= 1'b1;
            else if (reg_matrix_ok && (reg_tx_count_matrix > i_expected_tx_triggers))
              reg_irq_event[LPARA_EVT_TXO] <= 1'b1;
            reg_tx_count_matrix <= '0;
          end
          // Ref_Mark is the captured SOF time; retain the reference-frame elapsed time.
          reg_cycle_time <= $bits(reg_cycle_time)'(reg_local_time - reg_sync_mark);
          reg_cycle_count <= i_rx_frame_can[LPARA_REF_COUNT_LSB +: LPARA_REF_COUNT_W];
          // The trigger count is checked only for a matrix that began while the node was
          // synchronised
          if (i_rx_frame_can[LPARA_REF_COUNT_LSB +: LPARA_REF_COUNT_W] == 6'd0) begin
            reg_matrix_ok <= (reg_sync_state != 2'(LPARA_SYNC_OUT));
            reg_irq_event[LPARA_EVT_SSM] <= 1'b1;   // start of a matrix cycle
          end
          reg_sched_idx <= '0;
          reg_list_done <= 1'b0;
          reg_rx_seen <= '0;
          // a reference message of another node cancels the offset of a backup master and makes
          // this node a backup (TBD-071)
          reg_ref_delay_act <= 1'b0;
          reg_ref_late_req <= 1'b0;
          reg_master_st <= i_tm_en ? 2'(LPARA_MASTER_BACKUP) : 2'd0;
          // Next_is_Gap announces a gap after this basic cycle; the cycle itself runs normally
          // (TBD-068)
          reg_gap_active <= 1'b0;
          reg_gap_pending <= (i_tt_mode == 2'(LPARA_TT_MODE_EVT_SYNC)) & i_rx_frame_can[LPARA_REF_NIG_BIT];
          reg_irq_event[LPARA_EVT_SBC] <= 1'b1;     // start of a basic cycle
          reg_evt_sync_mark <= 1'b1;
          reg_iwt_lvl <= 1'b0;
          if (reg_sync_state == 2'(LPARA_SYNC_OUT))
            reg_sync_state <= 2'(LPARA_SYNC_FIRST);
          else
            reg_sync_state <= 2'(LPARA_SYNC_SCHEDULE);
        end

        // Offset of a backup master: counted in NTU; a reference message that arrives clears it
        // (see the reception below)
        if (reg_ref_delay_act && w_ntu_tick) begin
          if (reg_ref_delay <= 7'd1) begin
            reg_ref_delay_act <= 1'b0;
            reg_ref_late_req <= 1'b1;
          end
          reg_ref_delay <= reg_ref_delay - 7'd1;
        end
        if (o_tt_ref_frame_valid_can && reg_ref_late_req)
          reg_ref_late_req <= 1'b0;

        // The gap announced by the own reference message is the one that was in the frame, not the
        // pin level at the result time.
        if (o_tt_ref_frame_valid_can)
          reg_ref_nig_tx <= w_ref_byte0[7];
        // `nig` is a command pulse: keep it until a reference message has carried it
        if (reg_cmd_done[1] && i_tm_en && w_event_sync_mode)
          reg_nig_req <= 1'b1;
        else if ((o_tt_ref_frame_valid_can && w_ref_byte0[7]) || !w_event_sync_mode)
          reg_nig_req <= 1'b0;

        // Gap control (TBD-068). The gap starts at the end of the basic cycle whose reference
        // message had Next_is_Gap = 1 (time master: at its Tx_Ref_Trigger, slave: at its Watch
        // trigger, see below). Only the time master ends it: by `fgp`, by the low level of the
        // event pin (`epe`), by the time mark (`tmg`) or at its Tx_Ref_Trigger_Gap; it sends the
        // reference message.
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

        // Expire start permission at the end of its configured Tx_Enable interval; a Tx trigger
        // below reloads it.
        if (w_ntu_tick && (reg_tx_window_left != 16'd0))
          reg_tx_window_left <= reg_tx_window_left - 16'd1;

        // Process one active trigger at its exact NTU mark; skip entries of other basic cycles in
        // every clock.
        casez ({w_trigger_tick,
                (w_skip | (w_trigger_tick_raw & w_trg_par_bad)),
                (w_ntu_tick & reg_cache_valid & ~reg_list_done & w_cycle_match & (w_trigger_mark < reg_cycle_time))})
          3'b1??: begin
            casez (w_trigger_type)
              3'(LPARA_TRIG_TX_REF), 3'(LPARA_TRIG_TX_REF_GAP): begin
                // Tx_Ref_Trigger in a gap or Tx_Ref_Trigger_Gap outside a gap: not used (HDS
                // 10.13.7)
                casez ({i_tm_en, w_ref_trig_sel, w_gap_start_trig, w_ref_delay_needed,
                        o_tt_ref_frame_valid_can})
                  5'b0????: begin
                    reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
                    reg_tt_fail <= 1'b1;
                    reg_err_level <= 2'(LPARA_TT_SEVERE);
                  end
                  5'b111??: begin
                    reg_gap_active <= 1'b1;
                    reg_gap_pending <= 1'b0;
                    reg_sync_state <= 2'(LPARA_SYNC_GAP);
                    reg_irq_event[LPARA_EVT_GAP] <= 1'b1;
                  end
                  5'b1101?: begin
                    // backup master (or master not yet known): start the offset; the reference
                    // message follows when it has run out
                    reg_ref_delay <= w_refo_eff;
                    reg_ref_delay_act <= 1'b1;
                  end
                  5'b11000: begin
                    reg_irq_event[LPARA_EVT_TXU] <= 1'b1;
                  end
                  default: begin end
                endcase
              end
              3'(LPARA_TRIG_TX_SINGLE), 3'(LPARA_TRIG_TX_MERGED): begin
                if ((reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)) && !reg_gap_active &&
                    (7'(w_trigger_msg) < 7'(PARA_CANFD_TXBUF_MAX))) begin
                  // a new window (and tag) unless the running window is still open after this NTU;
                  // overlapping triggers extend the window and keep its tag (D-311-1)
                  reg_tx_window_seq <= (reg_tx_window_left <= 16'd1) ?
                                       (reg_tx_window_seq + 32'd1) : reg_tx_window_seq;
                  reg_tx_trigger_window_seq <= (reg_tx_window_left <= 16'd1) ?
                                               (reg_tx_window_seq + 32'd1) : reg_tx_window_seq;
                  // A full trigger CDC queue drops this scheduled opportunity and records its
                  // buffer.
                  reg_tx_trigger_valid <= i_tx_trigger_ready_can;
                  reg_ttb_miss[LPARA_TTB_IDX_W'(w_trigger_msg)] <= ~i_tx_trigger_ready_can;
                  reg_tx_trigger_buf <= i_tx_trigger_ready_can ? w_trigger_msg :
                                                                 reg_tx_trigger_buf;
                  reg_tx_trigger_merged <= i_tx_trigger_ready_can ?
                                           (w_trigger_type == 3'(LPARA_TRIG_TX_MERGED)) :
                                           reg_tx_trigger_merged;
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
              3'(LPARA_TRIG_WATCH): begin
                // in a gap the Watch_Trigger_Gap applies (HDS 10.13.7)
                casez ({reg_gap_active,
                        reg_gap_pending & (reg_sync_state == 2'(LPARA_SYNC_SCHEDULE)),
                        (reg_sync_state == 2'(LPARA_SYNC_OUT)), reg_msg_seen})
                  4'b01??: begin
                    // the reference message of this cycle announced a gap: no reference message is
                    // expected, the gap starts (TBD-068)
                    reg_gap_active <= 1'b1;
                    reg_gap_pending <= 1'b0;
                    reg_sync_state <= 2'(LPARA_SYNC_GAP);
                    reg_irq_event[LPARA_EVT_GAP] <= 1'b1;
                  end
                  4'b0011, 4'b000?: begin
                    // out of synchronisation: a node that saw a message but no reference message
                    // has a fatal error (D-317-1), otherwise the Initial_Watch_Trigger decides
                    // (below); synchronised: the reference message did not arrive by the Watch
                    // trigger (TBD-067), also on a bus without any other frame
                    reg_irq_event[LPARA_EVT_WTR] <= 1'b1;
                    reg_tt_fail <= 1'b1;
                    reg_err_level <= 2'(LPARA_TT_SEVERE);
                  end
                  default: begin end
                endcase
              end
              3'(LPARA_TRIG_WATCH_GAP): begin
                // Outside a gap only the Watch_Trigger applies; the current time master ends the
                // gap itself (D-306-1). Else the reference message that ends the gap did not come.
                if (reg_gap_active && (reg_master_st != 2'd1)) begin
                  reg_irq_event[LPARA_EVT_WTR] <= 1'b1;
                  reg_tt_fail <= 1'b1;
                  reg_err_level <= 2'(LPARA_TT_SEVERE);
                end
              end
              default: begin   // COV: type 7 (EndOfList) is never inside the loaded list
                reg_irq_event[LPARA_EVT_CFE] <= 1'b1;
                reg_tt_fail <= 1'b1;
                reg_err_level <= 2'(LPARA_TT_SEVERE);
              end
            endcase
            // a received reference message in this clock restarts the list at entry 0 and wins
            // (BUG-322)
            if ((reg_sched_idx == LPARA_TRIG_IDX_W'(reg_loaded_num - 7'd1)) && !w_rx_ref_match)
              reg_list_done <= 1'b1;
            else if (!w_rx_ref_match)
              reg_sched_idx <= reg_sched_idx + 1'b1;
          end
          3'b01?: begin
            if ((reg_sched_idx == LPARA_TRIG_IDX_W'(reg_loaded_num - 7'd1)) && !w_rx_ref_match)
              reg_list_done <= 1'b1;
            else if (!w_rx_ref_match)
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
        if (w_ref_success) begin
          // The direct Tx reference result also uses its previously captured SOF mark.
          reg_cycle_time <= $bits(reg_cycle_time)'(reg_local_time - reg_sync_mark);
          // the master uses the count that its reference message carried (the count of the cycle
          // it starts)
          reg_cycle_count <= reg_ref_count_tx;
          if (reg_ref_count_tx == 6'd0) begin
            reg_matrix_ok <= (reg_sync_state != 2'(LPARA_SYNC_OUT));
            reg_irq_event[LPARA_EVT_SSM] <= 1'b1;   // start of a matrix cycle
          end
          reg_gap_active <= 1'b0;
          reg_master_st <= 2'd1;
          reg_gap_pending <= (i_tt_mode == 2'(LPARA_TT_MODE_EVT_SYNC)) & reg_ref_nig_tx;
          // Disc goes back to 0 only after a reference message that carried it; the global-time
          // preset is kept
          if (reg_ref_disc_tx)
            reg_disc_nxt <= 1'b0;
          reg_iwt_lvl <= 1'b0;
          if (i_tm_en && (PARA_CANFD_TT_L2_EN == 32'd1)) begin
            // first own reference message without a phase: the local time is the global time
            if (!reg_global_phase_valid)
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
          else
            reg_sync_state <= 2'(LPARA_SYNC_SCHEDULE);
        end else if (i_tt_ref_result_valid_can && o_tt_ref_result_ready_can &&
                     (i_tt_ref_result_cancel_can || i_tt_ref_result_err_can ||
                      i_tt_ref_result_arb_lost_can)) begin
          reg_irq_event[LPARA_EVT_TXU] <= 1'b1;
        end

        // Report a time-mark event and arm/capture the one-shot stopwatch.
        if (w_ntu_tick && (w_tmark_value == i_tmark)) begin
          reg_evt_time_mark <= 1'b1;
          reg_irq_event[LPARA_EVT_TMI] <= 1'b1;
        end
        reg_swatch_d <= w_tt_swatch_trig_sync;
        if (w_swatch_edge && w_swatch_en && reg_swatch_armed && w_tt_built) begin
          reg_stopwatch <= w_swatch_value;
          reg_swatch_armed <= 1'b0;
          reg_irq_event[LPARA_EVT_SWE] <= 1'b1;
        end else if (!w_swatch_en || (reg_swe_raw_d && !i_swe_raw_can)) begin
          // re-armed when disabled or when software clears cfd_ttirq_raw.swe (HDS 10.13.9)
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

        // Initial_Watch_Trigger: no reference message up to the maximum cycle time after the list
        // start (HDS 10.13.6); level 3 until the first reference message (D-317-3), no tt_fail
        if (w_ntu_tick && reg_cache_valid && (reg_sync_state == 2'(LPARA_SYNC_OUT)) &&
            (reg_cycle_time == 16'hFFFF) && !reg_iwt_done) begin
          reg_irq_event[LPARA_EVT_IWT] <= 1'b1;
          reg_iwt_done <= 1'b1;
          reg_iwt_lvl <= 1'b1;
        end

        // CAN bus-off in a time-triggered mode is an S3 condition (REQ-TT-011): taken at its entry
        if (i_bus_off_can && !reg_bus_off_d && w_tt_run) begin
          reg_tt_fail <= 1'b1;
          reg_err_level <= 2'(LPARA_TT_SEVERE);
        end

        // Error level is a product-profile summary (HDS 10.13.10): S3 (tt_fail) is kept until INIT;
        // S1 (txu, gte) and S2 (txo) rise at once and are re-evaluated at each matrix-cycle end to
        // the worst level of that matrix cycle.
        if (reg_tt_fail || reg_iwt_lvl) begin
          reg_err_level <= 2'(LPARA_TT_SEVERE);
        end else if (reg_mtx_end_d) begin
          reg_err_level <= w_lvl_run;
          reg_lvl_cycle <= '0;
        end else begin
          // after the level 3 of the Initial_Watch_Trigger the level restarts from the running
          // matrix cycle
          reg_err_level <= (reg_err_level == 2'(LPARA_TT_SEVERE)) ? w_lvl_run :
                           ((w_lvl_evt > reg_err_level) ? w_lvl_evt : reg_err_level);
          reg_lvl_cycle <= w_lvl_run;
        end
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

  // Done pulses of the command levels.
  assign o_tt_cmd_done_can = reg_cmd_done;
  // The event-synchronised mode and the stop watch follow their configuration fields.
  assign w_event_sync_mode = (i_tt_mode == 2'(LPARA_TT_MODE_EVT_SYNC));
  assign w_swatch_en = |i_swatch_src;
  // TT is active when a mode is selected and no fatal failure stopped it; in_gap is the gap status.
  assign o_tt_active_can = w_tt_run & ~reg_tt_fail;
  assign o_tt_in_gap_can = reg_gap_active;
  assign o_tt_master_st_can = reg_master_st;

endmodule

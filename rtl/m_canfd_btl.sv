/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-08
 * Description  : Nominal/data bit-time generator, primary sample point,
 *                hard/soft synchronization, edge filter and timing checks.
 *                Implements REQ-BTL-001 through REQ-BTL-008 and decisions DEC-061/074/075/119/120.
 *                The receive level arrives already synchronized to the CAN clock (i_rx_sync).
 *                This block holds no synchronizer between clock domains: it is part of the
 *                lockstep core of SM-15 (DEC-169) and a synchronizer must not be inside a
 *                duplicated block.
 */
`timescale 1ns/1ps

module m_canfd_btl #(
  // Parameter Description: include ISO CAN-FD bit-timing validation and data-phase switching.
  // Parameter values: 0 = Classic CAN only, 1 = Classic CAN and CAN FD; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_FD_EN = 32'd1,
  localparam logic [31:0] LPARA_IPT_MAX = 32'd2,
  localparam logic [31:0] LPARA_NOM_TQ_MIN = 32'd8,
  localparam logic [31:0] LPARA_NOM_TQ_MAX = 32'd641,
  localparam logic [31:0] LPARA_DATA_TQ_MIN = 32'd5,
  localparam logic [31:0] LPARA_DATA_TQ_MAX = 32'd385,
  localparam logic [31:0] LPARA_DOM_RUN_MAX = 32'd2,
  localparam logic [31:0] LPARA_TQ_TWO = 32'd2,
  localparam logic [31:0] LPARA_NOM_TOTAL_RST = 32'd5,
  localparam logic [31:0] LPARA_DATA_TOTAL_RST = 32'd4,
  localparam logic [31:0] LPARA_NBRP_CODE_MAX = 32'd31,
  localparam logic [31:0] LPARA_NPROP_CODE_MAX = 32'd383,
  localparam logic [31:0] LPARA_NPROP_MAX = 32'd384,
  localparam logic [31:0] LPARA_DPROP_MAX = 32'd128
) (
  // CAN clock and reset
  input  wire        i_clk_can,
  input  wire        i_rst_n_can,

  // CAN receive level, already synchronized to the CAN clock outside this block (DEC-169)
  input  wire        i_rx_sync,

  // Timing configuration fields from the CAN-domain configuration snapshot
  input  wire  [8:0] i_cfd_nbt_nbrp,
  input  wire  [8:0] i_cfd_nbt_nprop,
  input  wire  [6:0] i_cfd_nbt_nphs1,
  input  wire  [6:0] i_cfd_nbt_nphs2,
  input  wire  [6:0] i_cfd_nbt2_nsjw,
  input  wire  [6:0] i_cfd_nbt2_dsjw,
  input  wire  [4:0] i_cfd_dbt_dbrp,
  input  wire  [7:0] i_cfd_dbt_dprop,
  input  wire  [6:0] i_cfd_dbt_dphs1,
  input  wire  [6:0] i_cfd_dbt_dphs2,
  input  wire        i_cfd_ctrl_efbi,
  input  wire        i_cfd_ctrl_fdoe,
  input  wire        i_cfd_ctrl_brse,
  input  wire        i_cfg_check,

  // Frame-state controls for synchronization and rate switching
  input  wire        i_bus_integrating,
  input  wire        i_hard_sync_en,
  input  wire        i_hs_edl,
  input  wire        i_tx_dom,
  input  wire        i_no_resync,
  input  wire        i_rate_data_candidate,
  input  wire        i_rate_nom_candidate,
  input  wire        i_rate_err_nom,
  input  wire        i_prev_sample_rec,

  // Timing events and state to the frame engine and TDC
  output logic       o_sample,
  output logic       o_sample_val,
  output logic       o_tx_point,
  output logic       o_sync_edge,
  output logic       o_data_phase,

  // Timing-configuration result to the power controller and status logic
  output logic       o_timing_cfg_valid,
  output logic       o_cfg_fix_event,
  output logic       o_cfg_fix_hold
);

  // Segment encodings identify the current position inside one CAN bit time.
  typedef enum logic [1:0] {
    ENUM_SEG_SYNC = 2'b00,
    ENUM_SEG_1    = 2'b01,
    ENUM_SEG_2    = 2'b10
  } btl_segment_type_def;

  logic w_hs_own;
  logic reg_rx_prev;
  logic reg_sample_q;
  logic reg_synced;
  logic [8:0] reg_div;
  logic [9:0] reg_t;
  logic [9:0] reg_len1;
  logic [7:0] reg_len2;
  logic reg_phase_data;
  logic [1:0] reg_dom_run;

  logic [4:0] w_nbrp_code;
  logic [5:0] w_nbrp_eff;
  logic [5:0] w_dbrp_eff;
  logic [9:0] w_nprop_eff;
  logic [7:0] w_nphs1_eff;
  logic [7:0] w_nphs2_eff;
  logic [7:0] w_nsjw_eff;
  logic [7:0] w_dprop_eff;
  logic [7:0] w_dphs1_eff;
  logic [7:0] w_dphs2_eff;
  logic [7:0] w_dsjw_eff;
  logic [9:0] w_nseg1;
  logic [9:0] w_dseg1;
  logic [9:0] w_nom_total;
  logic [9:0] w_data_total;
  logic w_scalar_fix;
  logic w_data_used;           // the data-phase timing is part of the check
  logic w_nom_valid;
  logic w_data_valid;
  logic w_cfg_tuple_valid;
  logic [5:0] w_brp_active;
  logic [9:0] w_seg1_active;
  logic [7:0] w_seg2_active;
  logic [7:0] w_sjw_active;
  logic [8:0] w_div_limit;
  logic w_tick;
  logic w_nom_tick;
  logic w_raw_edge;
  logic w_filtered_edge;
  logic w_sync_edge;
  logic w_edge_accept;
  logic w_edge_noop;
  logic w_edge_sync;           // accepted edge that changes the bit timing
  logic w_sync_restart;        // hard synchronization or restart of the cell at this edge
  logic w_sample_pt;           // end of SEG1: the sample point of the cell
  logic w_cell_wrap;           // end of PHASE_SEG2: the next cell starts
  logic w_rate_data_go;        // switch to the data phase at this sample point
  logic w_dom_run_en;          // the edge filter observes the bus
  btl_segment_type_def w_seg;
  logic [9:0] w_sync_t;
  logic [8:0] w_sync_div;
  logic [10:0] w_seg2_err;
  logic [9:0] w_cell_end;
  logic w_soft_seg1;           // soft resynchronization that lengthens PHASE_SEG1 by SJW
  logic w_soft_seg2;           // soft resynchronization that shortens PHASE_SEG2 by SJW
  logic [9:0] w_len1_use;      // SEG1 length of this clock, the resynchronization applied
  logic [7:0] w_len2_use;      // PHASE_SEG2 length of this clock, the resynchronization applied
  logic w_err_nom;
  logic [7:0] w_len2_cur;
  logic [10:0] w_sjw_plus1;
  logic reg_sample;
  logic reg_sample_val;
  logic reg_tx_point;
  logic reg_timing_cfg_valid;
  logic reg_cfg_fix_event;
  logic reg_cfg_fix_hold;
  logic reg_cfg_check_d;

  // Expose registered timing state to the frame engine.
  // The output aliases keep the sequential state naming separate from the module interface.
  // An accepted edge that changes the bit timing (hard synchronization or resynchronization)
  assign o_sync_edge = w_edge_sync;
  assign o_data_phase = reg_phase_data;
  assign o_sample = reg_sample;
  assign o_sample_val = reg_sample_val;
  assign o_tx_point = reg_tx_point;
  assign o_timing_cfg_valid = reg_timing_cfg_valid;
  assign o_cfg_fix_event = reg_cfg_fix_event;
  assign o_cfg_fix_hold = reg_cfg_fix_hold;

  // Clamp scalar fields to the documented limits, then validate complete timing tuples.
  always_comb begin : p_com_btl_config
    w_nbrp_code = '0;
    w_nbrp_eff = 6'd1;
    w_dbrp_eff = 6'd1;
    w_nprop_eff = 10'd1;
    w_nphs1_eff = 8'd1;
    w_nphs2_eff = 8'(LPARA_TQ_TWO);
    w_nsjw_eff = 8'd1;
    w_dprop_eff = 8'd0;
    w_dphs1_eff = 8'd1;
    w_dphs2_eff = 8'(LPARA_TQ_TWO);
    w_dsjw_eff = 8'd1;
    w_nseg1 = 10'(LPARA_TQ_TWO);
    w_dseg1 = 10'd1;
    w_nom_total = 10'(LPARA_NOM_TOTAL_RST);
    w_data_total = 10'(LPARA_DATA_TOTAL_RST);
    w_nom_valid = 1'b0;
    w_data_valid = 1'b0;
    w_cfg_tuple_valid = 1'b0;

    if (i_cfd_nbt_nbrp > 9'(LPARA_NBRP_CODE_MAX)) begin
      w_nbrp_code = 5'(LPARA_NBRP_CODE_MAX);
    end else begin
      w_nbrp_code = i_cfd_nbt_nbrp[4:0];
    end
    w_nbrp_eff = $bits(w_nbrp_eff)'({1'b0, w_nbrp_code} + 6'd1);
    w_dbrp_eff = $bits(w_dbrp_eff)'({1'b0, i_cfd_dbt_dbrp} + 6'd1);

    if (i_cfd_nbt_nprop > 9'(LPARA_NPROP_CODE_MAX)) begin
      w_nprop_eff = 10'(LPARA_NPROP_MAX);
    end else begin
      w_nprop_eff = $bits(w_nprop_eff)'({1'b0, i_cfd_nbt_nprop} + 10'd1);
    end
    w_nphs1_eff = $bits(w_nphs1_eff)'({1'b0, i_cfd_nbt_nphs1} + 8'd1);
    if (i_cfd_nbt_nphs2 == 7'd0) begin
      w_nphs2_eff = 8'(LPARA_TQ_TWO);
    end else begin
      w_nphs2_eff = $bits(w_nphs2_eff)'({1'b0, i_cfd_nbt_nphs2} + 8'd1);
    end
    w_nsjw_eff = $bits(w_nsjw_eff)'({1'b0, i_cfd_nbt2_nsjw} + 8'd1);

    if (i_cfd_dbt_dprop > 8'(LPARA_DPROP_MAX)) begin
      w_dprop_eff = 8'(LPARA_DPROP_MAX);
    end else begin
      w_dprop_eff = i_cfd_dbt_dprop;
    end
    w_dphs1_eff = $bits(w_dphs1_eff)'({1'b0, i_cfd_dbt_dphs1} + 8'd1);
    if (i_cfd_dbt_dphs2 == 7'd0) begin
      w_dphs2_eff = 8'(LPARA_TQ_TWO);
    end else begin
      w_dphs2_eff = $bits(w_dphs2_eff)'({1'b0, i_cfd_dbt_dphs2} + 8'd1);
    end
    w_dsjw_eff = $bits(w_dsjw_eff)'({1'b0, i_cfd_nbt2_dsjw} + 8'd1);

    w_nseg1 = $bits(w_nseg1)'({2'b00, w_nphs1_eff} + w_nprop_eff);
    w_dseg1 = $bits(w_dseg1)'({2'b00, w_dphs1_eff} + {2'b00, w_dprop_eff});
    w_nom_total = $bits(w_nom_total)'(10'd1 + w_nprop_eff + {2'b00, w_nphs1_eff} +
                                      {2'b00, w_nphs2_eff});
    w_data_total = $bits(w_data_total)'(10'd1 + {2'b00, w_dprop_eff} +
                                        {2'b00, w_dphs1_eff} + {2'b00, w_dphs2_eff});

    w_nom_valid = (w_nom_total >= 10'(LPARA_NOM_TQ_MIN)) &
                  (w_nom_total <= 10'(LPARA_NOM_TQ_MAX)) &
                  ({2'b00, w_nphs2_eff} >= 10'(LPARA_IPT_MAX)) &
                  ({2'b00, w_nphs2_eff} >= {2'b00, w_nsjw_eff}) &
                  ({2'b00, w_nsjw_eff} <= {2'b00, w_nphs1_eff});
    w_data_valid = (w_data_total >= 10'(LPARA_DATA_TQ_MIN)) &
                   (w_data_total <= 10'(LPARA_DATA_TQ_MAX)) &
                   (w_dbrp_eff == w_nbrp_eff) &
                   ({2'b00, w_dphs2_eff} >= 10'(LPARA_IPT_MAX)) &
                   ({2'b00, w_dphs2_eff} >= {2'b00, w_dsjw_eff}) &
                   ({2'b00, w_dsjw_eff} <= {2'b00, w_dphs1_eff}) &
                   (w_data_total <= w_nom_total);
    w_cfg_tuple_valid = w_nom_valid & (~w_data_used | ~i_cfd_ctrl_brse | w_data_valid);
  end

  // The data-phase timing is used only by a node that takes part in FD frames (BUG-630). An illegal
  // data tuple keeps the node in INIT only with brse = 1; with brse = 0 it only sets cfg_fix,
  // because such a node can still receive a frame with a bit rate switch (BUG-637).
  assign w_data_used = (PARA_CANFD_FD_EN == 32'd1) & i_cfd_ctrl_fdoe;

  // Report that a scalar field was clamped; the data-phase fields count only when they are used.
  assign w_scalar_fix = (w_data_used & ~w_data_valid) |
                        (i_cfd_nbt_nbrp > 9'(LPARA_NBRP_CODE_MAX)) |
                        (i_cfd_nbt_nprop > 9'(LPARA_NPROP_CODE_MAX)) |
                        (i_cfd_nbt_nphs2 == 7'd0) |
                        (w_data_used &
                         ((i_cfd_dbt_dprop > 8'(LPARA_DPROP_MAX)) | (i_cfd_dbt_dphs2 == 7'd0)));

  // Select one active phase and decode the time segment containing the current quantum.
  always_comb begin : p_com_btl_active
    w_brp_active = w_nbrp_eff;
    w_seg1_active = w_nseg1;
    w_seg2_active = w_nphs2_eff;
    w_sjw_active = w_nsjw_eff;
    // ISO 11898-1:2024 6.6.21.3.1, Figure 31: an error detected in the data phase ends the
    // data phase after the SP of that bit; the rest of the bit (IPT included) is the nominal
    // Phase_Seg2 and the error flag starts in nominal timing. Equal prescalers keep the tq.
    w_err_nom = (PARA_CANFD_FD_EN == 32'd1) & reg_phase_data & i_rate_err_nom;
    if ((PARA_CANFD_FD_EN == 32'd1) && reg_phase_data && !w_err_nom) begin
      w_brp_active = w_dbrp_eff;
      w_seg1_active = w_dseg1;
      w_seg2_active = w_dphs2_eff;
      w_sjw_active = w_dsjw_eff;
    end
    w_div_limit = $bits(w_div_limit)'({3'b000, w_brp_active} - 9'd1);
    w_tick = (reg_div == w_div_limit);
    w_nom_tick = (reg_div == $bits(w_div_limit)'({3'b000, w_nbrp_eff} - 9'd1));

    w_seg = ENUM_SEG_SYNC;
    if (reg_t == 10'd0)
      w_seg = ENUM_SEG_SYNC;
    else if (reg_t <= reg_len1)
      w_seg = ENUM_SEG_1;
    else
      w_seg = ENUM_SEG_2;

    w_len2_cur = w_err_nom ? w_nphs2_eff : reg_len2;
    w_seg2_err = $bits(w_seg2_err)'(11'd1 + {1'b0, reg_len1} + {3'b000, w_len2_cur} -
                                    {1'b0, reg_t});
    // A soft resynchronization changes the lengths in the edge clock, and the quantum of that
    // clock is still counted (ISO 11898-1 7.3.5.2, BUG-101)
    w_soft_seg1 = 1'b0;
    w_soft_seg2 = 1'b0;
    w_len1_use = reg_len1;
    w_len2_use = w_len2_cur;
    w_raw_edge = (i_rx_sync == 1'b0) & (reg_rx_prev == 1'b1) &
                 (reg_sample_q == 1'b1) & (reg_synced == 1'b0);
    w_filtered_edge = i_bus_integrating & i_hard_sync_en & i_cfd_ctrl_efbi &
                      w_nom_tick & (reg_dom_run >= 2'd1) & (i_rx_sync == 1'b0) &
                      (reg_sample_q == 1'b1) & (reg_synced == 1'b0);
    w_sync_edge = 1'b0;
    if (i_bus_integrating && i_cfd_ctrl_efbi)
      w_sync_edge = w_filtered_edge;
    else
      w_sync_edge = w_raw_edge;
    w_edge_accept = w_sync_edge & ~i_no_resync;
    // ISO 11898-1 7.3.5.1 b): an edge of positive phase error does not synchronize a node that
    // sends a dominant bit; this covers the hard sync at the res edge (echo of its own edge).
    w_hs_own = i_hs_edl & ~i_hard_sync_en & i_tx_dom & (w_seg == ENUM_SEG_1);
    w_edge_noop = w_edge_accept &
                  ((~(i_hard_sync_en | i_hs_edl) &
                    ((w_seg == ENUM_SEG_SYNC) | ((w_seg == ENUM_SEG_1) & i_tx_dom))) | w_hs_own);

    w_sync_t = '0;
    if (w_brp_active > 6'd1)
      w_sync_t = 10'd0;
    else
      w_sync_t = 10'd1;
    w_sync_div = '0;
    if (w_brp_active > 6'd1)
      w_sync_div = 9'd1;
    w_sjw_plus1 = $bits(w_sjw_plus1)'({3'b000, w_sjw_active} + 11'd1);
    if (w_edge_accept && !w_edge_noop && !i_hard_sync_en && !i_hs_edl) begin
      w_soft_seg1 = (w_seg == ENUM_SEG_1) & ~i_tx_dom & (reg_t > {2'b00, w_sjw_active});
      w_soft_seg2 = (w_seg == ENUM_SEG_2) & ~(w_seg2_err < w_sjw_plus1);
    end
    if (w_soft_seg1)
      w_len1_use = $bits(w_len1_use)'(reg_len1 + {2'b00, w_sjw_active});
    if (w_soft_seg2)
      w_len2_use = $bits(w_len2_use)'(w_len2_cur - w_sjw_active[7:0]);
    w_cell_end = $bits(w_cell_end)'(w_len1_use + {2'b00, w_len2_use});
  end

  // Apply at most one synchronization between successive sample points. An accepted edge that is
  // not a soft resynchronization restarts the cell: a hard synchronization, or a phase error
  // within SJW.
  assign w_edge_sync = w_edge_accept & ~w_edge_noop;
  assign w_sync_restart = w_edge_sync & ~w_soft_seg1 & ~w_soft_seg2;

  // Sample once at the end of SEG1 and wrap at the end of the cell, unless an edge restarts it.
  // >= : after an error switch the nominal Phase_Seg2 may be shorter than the quanta counted.
  assign w_sample_pt = w_tick & ~w_sync_restart & (reg_t == w_len1_use);
  assign w_cell_wrap = w_tick & ~w_sync_restart & (reg_t >= w_cell_end);

  // The data phase starts after a recessive BRS sample in an FD build.
  assign w_rate_data_go = (PARA_CANFD_FD_EN == 32'd1) & i_rate_data_candidate & i_rx_sync;

  // Count consecutive dominant nominal quanta only during bus integration/recovery.
  assign w_dom_run_en = i_bus_integrating & i_cfd_ctrl_efbi;

  // Track the synchronized bus history used for edge eligibility.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_rxhist
    if (!i_rst_n_can)
      reg_rx_prev <= 1'b1;
    else
      reg_rx_prev <= i_rx_sync;
  end

  // Load the checked timing tuple and report a clamped or rejected one in INIT. The held flag takes
  // the result when INIT is cleared, the edge at which the CAN domain copies the configuration, and
  // keeps it until the next one (BUG-625). It stays 0 after a reset until then (BUG-631).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_config
    if (!i_rst_n_can) begin
      reg_timing_cfg_valid <= 1'b0;
      reg_cfg_fix_event <= 1'b0;
      reg_cfg_fix_hold <= 1'b0;
      reg_cfg_check_d <= 1'b0;
    end else begin
      reg_cfg_check_d <= i_cfg_check;
      if (i_cfg_check)
        reg_timing_cfg_valid <= w_cfg_tuple_valid;
      if (reg_cfg_check_d && !i_cfg_check)
        reg_cfg_fix_hold <= w_scalar_fix | ~w_cfg_tuple_valid;
      reg_cfg_fix_event <= i_cfg_check & (w_scalar_fix | ~w_cfg_tuple_valid);
    end
  end

  // Advance the prescaler and the bit cell; i_cfg_check rebases the cell while the core is in INIT.
  // A soft resynchronization does not restart the cell: the quantum of the edge clock is still
  // counted by the tick (BUG-101).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_cell
    if (!i_rst_n_can) begin
      reg_div <= 9'd0;
      reg_t <= 10'd0;
    end else begin
      casez ({i_cfg_check, w_sync_restart, w_tick})
        3'b1??:  reg_div <= '0;
        3'b01?:  reg_div <= w_sync_div;
        3'b001:  reg_div <= '0;
        default: reg_div <= $bits(reg_div)'(reg_div + 9'd1);
      endcase
      casez ({i_cfg_check, w_sync_restart, w_cell_wrap, w_tick})
        4'b1???: reg_t <= '0;
        4'b01??: reg_t <= w_sync_t;
        4'b001?: reg_t <= '0;
        4'b0001: reg_t <= $bits(reg_t)'(reg_t + 10'd1);
        default: reg_t <= reg_t;
      endcase
    end
  end

  // Hold the segment lengths of the current cell. i_cfg_check loads the clamped nominal tuple; a
  // restart or a wrap loads the lengths of the active phase and wins over a soft resynchronization
  // of the same clock, whose new lengths take effect in the edge clock (BUG-101).
  // After the SP of a detected error (w_err_nom) PHASE_SEG2 is the nominal one, unless an edge or a
  // wrap of the same clock loads it through w_seg*_active.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_len
    if (!i_rst_n_can) begin
      reg_len1 <= 10'd1;
      reg_len2 <= 8'(LPARA_TQ_TWO);
    end else begin
      casez ({i_cfg_check, (w_sync_restart | w_cell_wrap), w_soft_seg1})
        3'b1??:  reg_len1 <= w_nseg1;
        3'b01?:  reg_len1 <= w_seg1_active;
        3'b001:  reg_len1 <= w_len1_use;
        default: reg_len1 <= reg_len1;
      endcase
      casez ({i_cfg_check, (w_sync_restart | w_cell_wrap), (w_err_nom & ~w_edge_sync),
              (w_sample_pt & i_rate_nom_candidate), (w_sample_pt & w_rate_data_go),
              (w_soft_seg1 | w_soft_seg2)})
        6'b1?????: reg_len2 <= w_nphs2_eff;
        6'b01????: reg_len2 <= w_seg2_active;
        6'b001???: reg_len2 <= w_nphs2_eff;
        6'b0001??: reg_len2 <= w_nphs2_eff;
        6'b00001?: reg_len2 <= w_dphs2_eff;
        6'b000001: reg_len2 <= w_len2_use;
        default:   reg_len2 <= reg_len2;
      endcase
    end
  end

  // Switch the bit rate at the sample point of the BRS bit and of the CRC delimiter, and leave the
  // data phase after the SP of a detected error (w_err_nom).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_phase
    if (!i_rst_n_can)
      reg_phase_data <= 1'b0;
    else if (i_cfg_check || w_err_nom || (w_sample_pt && i_rate_nom_candidate))
      reg_phase_data <= 1'b0;
    else if (w_sample_pt && w_rate_data_go)
      reg_phase_data <= 1'b1;
  end

  // Allow one synchronization per bit: an edge blocks the next ones until the sample point.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_synced
    if (!i_rst_n_can) begin
      reg_synced <= 1'b0;
    end else begin
      casez ({i_cfg_check, w_sync_restart, w_sample_pt, w_edge_accept})
        4'b1???: reg_synced <= 1'b0;
        4'b01??: reg_synced <= 1'b1;
        4'b001?: reg_synced <= 1'b0;
        4'b0001: reg_synced <= 1'b1;
        default: reg_synced <= reg_synced;
      endcase
    end
  end

  // Register the sample pulse with its level, and the level that qualifies the next edge.
  // A TDC transmitter counts the CRC delimiter sample as recessive (ISO 11898-1 7.3.5.1).
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_sample
    if (!i_rst_n_can) begin
      reg_sample <= 1'b0;
      reg_sample_val <= 1'b1;
      reg_sample_q <= 1'b1;
    end else begin
      reg_sample <= ~i_cfg_check & w_sample_pt;
      if (i_cfg_check) begin
        reg_sample_val <= 1'b1;
        reg_sample_q <= 1'b1;
      end else if (w_sample_pt) begin
        reg_sample_val <= i_rx_sync;
        reg_sample_q <= i_rx_sync | i_prev_sample_rec;
      end
    end
  end

  // Mark the start of each cell. DEC-174: a restart in PHASE_SEG2 ends the previous bit early and
  // the edge clock is the first SYNC_SEG clock of the next bit, so that bit gets its transmit point
  // (REQ-BTL-006). This includes the hard synchronization from FDF to res: the transmitter must
  // send its res bit (BUG-627). A hard synchronization outside a frame gives none.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_tx_point
    if (!i_rst_n_can)
      reg_tx_point <= 1'b0;
    else
      reg_tx_point <= ~i_cfg_check &
                      (w_cell_wrap | (w_sync_restart & ~i_hard_sync_en & (w_seg == ENUM_SEG_2)));
  end

  // Run length of dominant nominal quanta for the edge filter, saturated at its maximum.
  always_ff @(posedge i_clk_can, negedge i_rst_n_can) begin : p_ff_btl_dom_run
    if (!i_rst_n_can)
      reg_dom_run <= 2'd0;
    else if (i_cfg_check || !w_dom_run_en || (w_nom_tick && i_rx_sync))
      reg_dom_run <= '0;
    else if (w_nom_tick && (reg_dom_run < 2'(LPARA_DOM_RUN_MAX)))
      reg_dom_run <= $bits(reg_dom_run)'(reg_dom_run + 2'd1);
  end

endmodule

/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-09
 * Description  : Generates four held DMA service requests for Rx FIFO 0, Rx FIFO 1, Tx
 *                FIFO space and the Tx-event FIFO, with optional burst flush timers.
 * DEC IDs      : DEC-041, DEC-042, DEC-043, DEC-044, DEC-089
 */
`timescale 1ns/1ps

module m_canfd_dma #(
  // Parameter Description: select pulse or four-phase level acknowledge.
  // Parameter values: 0 = one-cycle pulse, 1 = four-phase level; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_DMA_HS = 32'd0,
  // Parameter Description: build the request watchdog of safety mechanism SM-14 (TBD-060, REQ-SAFE-009).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_DMA_BUILD = 32'd0,
  // Parameter Description: build the sanity check of the DMA handshake (safety mechanism SM-16 (b), TBD-060, REQ-SAFE-012).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_SAN_BUILD = 32'd0,
  localparam logic [31:0] LPARA_DMA_CH_NUM = 32'd4,
  localparam logic [31:0] LPARA_DMA_TOUT_DIV = 32'd64
) (
  // Clock and reset
  input  wire                         i_clk_bus,
  input  wire                         i_rst_n_bus,
  input  wire                         i_soft_reset,

  // Channel service conditions: Rx0, Rx1, Tx free space, Tx-event FIFO
  input  wire  [LPARA_DMA_CH_NUM-1:0] i_enable,
  input  wire  [LPARA_DMA_CH_NUM-1:0] i_level,
  input  wire  [LPARA_DMA_CH_NUM-1:0] i_burst,
  input  wire  [6:0]                  i_rx0_fill,
  input  wire  [6:0]                  i_rx1_fill,
  input  wire  [5:0]                  i_txe_fill,
  input  wire  [6:0]                  i_rx0_watermark,
  input  wire  [6:0]                  i_rx1_watermark,
  input  wire  [5:0]                  i_txe_watermark,
  input  wire  [15:0]                 i_flush_timeout,
  input  wire  [14:0]                 i_dma_lim,

  // Service-effect status snapshots used to qualify request re-arm
  input  wire  [5:0]                  i_rx0_gidx,
  input  wire  [5:0]                  i_rx1_gidx,
  input  wire  [4:0]                  i_txf_pidx,
  input  wire  [5:0]                  i_txe_gidx,
  input  wire  [5:0]                  i_txf_free,

  // Request acknowledge
  input  wire  [LPARA_DMA_CH_NUM-1:0] i_ack,

  // DMA requests and flush status
  output logic [LPARA_DMA_CH_NUM-1:0] o_req,
  output logic [LPARA_DMA_CH_NUM-1:0] o_flush,
  output logic [LPARA_DMA_CH_NUM-1:0] o_req_status,
  output logic                        o_dma_wdt_event,
  output logic                        o_dma_san_event
);

  logic [LPARA_DMA_CH_NUM-1:0] w_threshold_met;
  logic [LPARA_DMA_CH_NUM-1:0] w_flush_active;
  logic [LPARA_DMA_CH_NUM-1:0] w_req_condition;
  logic [5:0] reg_snap_rx0_gidx [LPARA_DMA_CH_NUM-1:0];
  logic [5:0] reg_snap_rx1_gidx [LPARA_DMA_CH_NUM-1:0];
  logic [4:0] reg_snap_txf_pidx [LPARA_DMA_CH_NUM-1:0];
  logic [5:0] reg_snap_txe_gidx [LPARA_DMA_CH_NUM-1:0];
  logic [6:0] reg_snap_rx0_fill [LPARA_DMA_CH_NUM-1:0];
  logic [6:0] reg_snap_rx1_fill [LPARA_DMA_CH_NUM-1:0];
  logic [5:0] reg_snap_txe_fill [LPARA_DMA_CH_NUM-1:0];
  logic [5:0] reg_snap_txf_free [LPARA_DMA_CH_NUM-1:0];
  logic [LPARA_DMA_CH_NUM-1:0] w_service_done;

  // Evaluate the watermark for the three FIFO channels; the Tx channel requests free space.
  assign w_threshold_met[0] = (i_rx0_watermark != 7'd0) &
                               (i_rx0_fill >= i_rx0_watermark);
  assign w_threshold_met[1] = (i_rx1_watermark != 7'd0) &
                               (i_rx1_fill >= i_rx1_watermark);
  assign w_threshold_met[2] = i_level[2];
  assign w_threshold_met[3] = (i_txe_watermark != 6'd0) &
                               (i_txe_fill >= i_txe_watermark);

  assign w_flush_active = {o_flush[3], 1'b0, o_flush[1], o_flush[0]};
  assign w_req_condition[0] = i_enable[0] & i_level[0] &
                              (~i_burst[0] | w_threshold_met[0] | w_flush_active[0]);
  assign w_req_condition[1] = i_enable[1] & i_level[1] &
                              (~i_burst[1] | w_threshold_met[1] | w_flush_active[1]);
  assign w_req_condition[2] = i_enable[2] & i_level[2];
  assign w_req_condition[3] = i_enable[3] & i_level[3] &
                              (~i_burst[3] | w_threshold_met[3] | w_flush_active[3]);
  assign w_service_done[0] = (i_rx0_gidx != reg_snap_rx0_gidx[0]) |
                             (i_rx0_fill < reg_snap_rx0_fill[0]);
  assign w_service_done[1] = (i_rx1_gidx != reg_snap_rx1_gidx[1]) |
                             (i_rx1_fill < reg_snap_rx1_fill[1]);
  assign w_service_done[2] = (i_txf_pidx != reg_snap_txf_pidx[2]) |
                             (i_txf_free < reg_snap_txf_free[2]);
  assign w_service_done[3] = (i_txe_gidx != reg_snap_txe_gidx[3]) |
                             (i_txe_fill < reg_snap_txe_fill[3]);
  assign o_req_status = o_req;

  // Each channel has independent request, acknowledge and burst-flush state.
  generate
    for (genvar g_dma = 0; g_dma < LPARA_DMA_CH_NUM; g_dma = g_dma + 1) begin : gen_dma_ch
      logic reg_dma_req;
      logic reg_wait_ack_low;
      logic reg_wait_service;
      logic reg_flush;
      logic [5:0] reg_div_count;
      logic [15:0] reg_flush_count;
      logic w_service_done_ch;
      logic [15:0] w_timeout_limit;
      logic w_fill_present;
      logic w_flush_mode;

      assign o_req[g_dma] = reg_dma_req;
      assign o_flush[g_dma] = reg_flush;
      assign w_timeout_limit = i_flush_timeout;

      assign w_service_done_ch = w_service_done[g_dma];

      case (g_dma)
        0: begin : gen_rx0_timer
          assign w_fill_present = (i_rx0_fill != 7'd0);
          assign w_flush_mode = i_burst[0] & (i_rx0_watermark != 7'd0) &
                                (i_rx0_fill < i_rx0_watermark);
        end
        1: begin : gen_rx1_timer
          assign w_fill_present = (i_rx1_fill != 7'd0);
          assign w_flush_mode = i_burst[1] & (i_rx1_watermark != 7'd0) &
                                (i_rx1_fill < i_rx1_watermark);
        end
        3: begin : gen_txe_timer
          assign w_fill_present = (i_txe_fill != 6'd0);
          assign w_flush_mode = i_burst[3] & (i_txe_watermark != 6'd0) &
                                (i_txe_fill < i_txe_watermark);
        end
        default: begin : gen_tx_no_timer
          assign w_fill_present = 1'b0;
          assign w_flush_mode = 1'b0;
        end
      endcase

      // Count one timeout unit per 64 BUS clocks while a partial burst waits for its watermark.
      always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_flush_timer
        if (!i_rst_n_bus) begin
          reg_div_count <= '0;
          reg_flush_count <= '0;
          reg_flush <= 1'b0;
        end else if (i_soft_reset || (reg_wait_service && w_service_done_ch) || !w_fill_present ||
                     !w_flush_mode || (w_timeout_limit == 16'd0) ||
                     w_threshold_met[g_dma]) begin
          reg_div_count <= '0;
          reg_flush_count <= '0;
          reg_flush <= 1'b0;
        end else if (!reg_flush) begin
          if (reg_div_count == 6'(LPARA_DMA_TOUT_DIV - 32'd1)) begin
            reg_div_count <= '0;
            if (reg_flush_count == (w_timeout_limit - 16'd1)) begin
              reg_flush_count <= w_timeout_limit;
              reg_flush <= 1'b1;
            end else begin
              reg_flush_count <= reg_flush_count + 16'd1;
            end
          end else begin
            reg_div_count <= reg_div_count + 6'd1;
          end
        end
      end

      // Hold each request through the configured acknowledge phases and service re-arm window.
      always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_dma_req
        if (!i_rst_n_bus) begin
          reg_dma_req <= 1'b0;
          reg_wait_ack_low <= 1'b0;
          reg_wait_service <= 1'b0;
        end else if (i_soft_reset) begin
          reg_dma_req <= 1'b0;
          reg_wait_ack_low <= 1'b0;
          reg_wait_service <= 1'b0;
        end else begin
          casez (1'b1)
            (reg_dma_req & i_ack[g_dma]): begin
              reg_dma_req <= 1'b0;
              reg_wait_service <= 1'b1;
              if (PARA_CANFD_DMA_HS == 32'd1)
                reg_wait_ack_low <= 1'b1;
            end
            (reg_wait_ack_low & ~i_ack[g_dma]): begin
              reg_wait_ack_low <= 1'b0;
            end
            (reg_wait_service & w_service_done_ch & ~reg_wait_ack_low): begin
              reg_wait_service <= 1'b0;
            end
            (~reg_dma_req & ~reg_wait_service & ~reg_wait_ack_low &
             w_req_condition[g_dma]): begin
              reg_dma_req <= 1'b1;
              reg_snap_rx0_gidx[g_dma] <= i_rx0_gidx;
              reg_snap_rx1_gidx[g_dma] <= i_rx1_gidx;
              reg_snap_txf_pidx[g_dma] <= i_txf_pidx;
              reg_snap_txe_gidx[g_dma] <= i_txe_gidx;
              reg_snap_rx0_fill[g_dma] <= i_rx0_fill;
              reg_snap_rx1_fill[g_dma] <= i_rx1_fill;
              reg_snap_txe_fill[g_dma] <= i_txe_fill;
              reg_snap_txf_free[g_dma] <= i_txf_free;
            end
            default: begin
              reg_dma_req <= reg_dma_req;
            end
          endcase
        end
      end
    end
  endgenerate

  // SM-14: a request that stays high without an acknowledge for more than dma_lim x 256 BUS clocks raises one event
  // (the request itself is kept). One shared divider gives the 256-clock step; each channel counts the steps.
  generate
    if (PARA_CANFD_SAF_DMA_BUILD == 32'd1) begin : gen_dma_wdt
      logic [7:0] reg_wd_div;
      logic w_wd_step;
      logic [LPARA_DMA_CH_NUM-1:0] w_wd_fire;
      logic [LPARA_DMA_CH_NUM-1:0] reg_wd_fired;
      logic [14:0] reg_wd_count [LPARA_DMA_CH_NUM-1:0];

      assign w_wd_step = &reg_wd_div;
      always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_wd_div
        if (!i_rst_n_bus)
          reg_wd_div <= '0;
        else if (i_soft_reset)
          reg_wd_div <= '0;
        else
          reg_wd_div <= reg_wd_div + 8'd1;
      end

      for (genvar g_wd = 0; g_wd < LPARA_DMA_CH_NUM; g_wd = g_wd + 1) begin : gen_wd_ch
        // the limit is reached at the step where the count equals dma_lim; dma_lim = 0 gives no watchdog
        assign w_wd_fire[g_wd] = o_req[g_wd] & ~i_ack[g_wd] & ~reg_wd_fired[g_wd] & w_wd_step &
                                 (i_dma_lim != 15'd0) & (reg_wd_count[g_wd] >= i_dma_lim);
        always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_wd_ch
          if (!i_rst_n_bus) begin
            reg_wd_count[g_wd] <= '0;
            reg_wd_fired[g_wd] <= 1'b0;
          end else if (i_soft_reset | ~o_req[g_wd] | i_ack[g_wd]) begin
            reg_wd_count[g_wd] <= '0;
            reg_wd_fired[g_wd] <= 1'b0;
          end else begin
            if (w_wd_step && (reg_wd_count[g_wd] != 15'h7FFF))
              reg_wd_count[g_wd] <= reg_wd_count[g_wd] + 15'd1;
            if (w_wd_fire[g_wd])
              reg_wd_fired[g_wd] <= 1'b1;
          end
        end
      end

      assign o_dma_wdt_event = |w_wd_fire;
    end else begin : gen_no_dma_wdt
      assign o_dma_wdt_event = 1'b0;
    end
  endgenerate

  // SM-16 (b): no acknowledge without a request (pulse acknowledge only: a four-phase level acknowledge may stay high after the request fell)
  // and no request that falls without an acknowledge, a flush or a soft reset.
  generate
    if (PARA_CANFD_SAF_SAN_BUILD == 32'd1) begin : gen_dma_san
      logic [LPARA_DMA_CH_NUM-1:0] reg_req_d;
      logic [LPARA_DMA_CH_NUM-1:0] reg_ack_d;
      logic [LPARA_DMA_CH_NUM-1:0] reg_flush_d;
      logic reg_srst_d;
      logic [LPARA_DMA_CH_NUM-1:0] w_ack_no_req;
      logic [LPARA_DMA_CH_NUM-1:0] w_fall_bad;
      assign w_ack_no_req = (PARA_CANFD_DMA_HS == 32'd0) ? (i_ack & ~o_req & ~reg_req_d & ~reg_ack_d) : '0;
      assign w_fall_bad = reg_req_d & ~o_req & ~reg_ack_d & ~i_ack & ~reg_flush_d & ~{LPARA_DMA_CH_NUM{reg_srst_d | i_soft_reset}};
      always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_dma_san
        if (!i_rst_n_bus) begin
          reg_req_d <= '0;
          reg_ack_d <= '0;
          reg_flush_d <= '0;
          reg_srst_d <= 1'b0;
        end else begin
          reg_req_d <= o_req;
          reg_ack_d <= i_ack;
          reg_flush_d <= o_flush;
          reg_srst_d <= i_soft_reset;
        end
      end
      assign o_dma_san_event = (|w_ack_no_req) | (|w_fall_bad);
    end else begin : gen_no_dma_san
      assign o_dma_san_event = 1'b0;
    end
  endgenerate

endmodule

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
  // Parameter Description: build the request watchdog of safety mechanism SM-14 (TBD-060,
  // REQ-SAFE-009).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_DMA_BUILD = 32'd0,
  // Parameter Description: build the sanity check of the DMA handshake (safety mechanism SM-16 (b),
  // TBD-060, REQ-SAFE-012).
  // Parameter values: 0 = not built, 1 = built; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_SAN_BUILD = 32'd0,
  localparam logic [31:0] LPARA_DMA_CH_NUM = 32'd4,
  localparam logic [31:0] LPARA_DMA_TOUT_DIV = 32'd64,
  localparam logic [31:0] LPARA_DMA_WD_CNT_W = 32'd15
) (
  // Clock and reset
  input  wire                         i_clk_bus,
  input  wire                         i_rst_n_bus,
  input  wire                         i_soft_rst,

  // Channel service conditions: Rx0, Rx1, Tx free space, Tx-event FIFO
  input  wire  [LPARA_DMA_CH_NUM-1:0] i_en,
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
  output logic [LPARA_DMA_CH_NUM-1:0] o_req_sts,
  output logic                        o_dma_wdt_event,
  output logic                        o_dma_san_event
);

  logic [LPARA_DMA_CH_NUM-1:0] w_thr_met;
  logic [LPARA_DMA_WD_CNT_W-1:0] w_wd_count [LPARA_DMA_CH_NUM-1:0];
  logic [LPARA_DMA_CH_NUM-1:0] w_wd_arm;
  logic [LPARA_DMA_CH_NUM-1:0] w_wd_fire;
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
  logic w_unused_burst_tx;

  // The Tx channel (channel 2) has no watermark or flush, so its burst bit has no function.
  assign w_unused_burst_tx = i_burst[2];

  // Evaluate the watermark for the three FIFO channels; the Tx channel requests free space.
  assign w_thr_met = {(i_txe_watermark != 6'd0) & (i_txe_fill >= i_txe_watermark),
                      i_level[2],
                      (i_rx1_watermark != 7'd0) & (i_rx1_fill >= i_rx1_watermark),
                      (i_rx0_watermark != 7'd0) & (i_rx0_fill >= i_rx0_watermark)};

  // A burst channel requests at its watermark or after the flush timeout; the Tx channel requests
  // in every clock with free space.
  assign w_req_condition = i_en & i_level &
                           {~i_burst[3] | w_thr_met[3] | o_flush[3],
                            1'b1,
                            ~i_burst[1] | w_thr_met[1] | o_flush[1],
                            ~i_burst[0] | w_thr_met[0] | o_flush[0]};

  // A request is served when the index moved or the fill level (free space) went down.
  assign w_service_done = {
    (i_txe_gidx != reg_snap_txe_gidx[3]) | (i_txe_fill < reg_snap_txe_fill[3]),
    (i_txf_pidx != reg_snap_txf_pidx[2]) | (i_txf_free < reg_snap_txf_free[2]),
    (i_rx1_gidx != reg_snap_rx1_gidx[1]) | (i_rx1_fill < reg_snap_rx1_fill[1]),
    (i_rx0_gidx != reg_snap_rx0_gidx[0]) | (i_rx0_fill < reg_snap_rx0_fill[0])
  };

  // The status shows the request lines.
  assign o_req_sts = o_req;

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

      // Outputs and common inputs of this channel.
      assign o_req[g_dma] = reg_dma_req;
      assign o_flush[g_dma] = reg_flush;
      assign w_timeout_limit = i_flush_timeout;
      assign w_service_done_ch = w_service_done[g_dma];

      case (g_dma)
        0: begin : gen_rx0_timer
          // Flush timer: data waits in Rx FIFO 0 below its watermark.
          assign w_fill_present = (i_rx0_fill != 7'd0);
          assign w_flush_mode = i_burst[0] & (i_rx0_watermark != 7'd0) &
                                (i_rx0_fill < i_rx0_watermark);
        end
        1: begin : gen_rx1_timer
          // Flush timer: data waits in Rx FIFO 1 below its watermark.
          assign w_fill_present = (i_rx1_fill != 7'd0);
          assign w_flush_mode = i_burst[1] & (i_rx1_watermark != 7'd0) &
                                (i_rx1_fill < i_rx1_watermark);
        end
        3: begin : gen_txe_timer
          // Flush timer: entries wait in the Tx event FIFO below its watermark.
          assign w_fill_present = (i_txe_fill != 6'd0);
          assign w_flush_mode = i_burst[3] & (i_txe_watermark != 6'd0) &
                                (i_txe_fill < i_txe_watermark);
        end
        default: begin : gen_tx_no_timer
          // The Tx channel has no burst flush.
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
        end else if (i_soft_rst || (reg_wait_service && w_service_done_ch) || !w_fill_present ||
                     !w_flush_mode || (w_timeout_limit == 16'd0) ||
                     w_thr_met[g_dma]) begin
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
          // BUG-611: without a reset value the reset would be a write enable of the snapshots
          reg_snap_rx0_gidx[g_dma] <= '0;
          reg_snap_rx1_gidx[g_dma] <= '0;
          reg_snap_txf_pidx[g_dma] <= '0;
          reg_snap_txe_gidx[g_dma] <= '0;
          reg_snap_rx0_fill[g_dma] <= '0;
          reg_snap_rx1_fill[g_dma] <= '0;
          reg_snap_txe_fill[g_dma] <= '0;
          reg_snap_txf_free[g_dma] <= '0;
        end else if (i_soft_rst) begin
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

  // SM-14: a request that stays high without an acknowledge for more than dma_lim x 256 BUS clocks
  // raises one event (the request itself is kept). One shared divider gives the 256-clock step;
  // each channel counts the steps. The limit is reached at the step where the count equals dma_lim;
  // dma_lim = 0 gives no watchdog.
  generate
    for (genvar g_lim = 0; g_lim < LPARA_DMA_CH_NUM; g_lim = g_lim + 1) begin : gen_wd_lim
      // Compare the steps of this channel with the limit; an unbuilt watchdog is never armed.
      assign w_wd_fire[g_lim] = w_wd_arm[g_lim] & (i_dma_lim != 15'd0) &
                                (w_wd_count[g_lim] >= i_dma_lim);
    end
  endgenerate

  // One event for the four channels.
  assign o_dma_wdt_event = |w_wd_fire;

  // Step divider and step counters of the watchdog.
  generate
    if (PARA_CANFD_SAF_DMA_BUILD == 32'd1) begin : gen_dma_wdt
      logic [7:0] reg_wd_div;
      logic w_wd_step;
      logic [LPARA_DMA_CH_NUM-1:0] reg_wd_fired;
      logic [LPARA_DMA_WD_CNT_W-1:0] reg_wd_count [LPARA_DMA_CH_NUM-1:0];

      // One step per 256 BUS clocks.
      assign w_wd_step = &reg_wd_div;
      // Free-running divider, restarted by the soft reset.
      always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_wd_div
        if (!i_rst_n_bus)
          reg_wd_div <= '0;
        else if (i_soft_rst)
          reg_wd_div <= '0;
        else
          reg_wd_div <= reg_wd_div + 8'd1;
      end

      for (genvar g_wd = 0; g_wd < LPARA_DMA_CH_NUM; g_wd = g_wd + 1) begin : gen_wd_ch
        // A waiting request is checked at each step until its event was raised.
        assign w_wd_arm[g_wd] = o_req[g_wd] & ~i_ack[g_wd] & ~reg_wd_fired[g_wd] & w_wd_step;
        assign w_wd_count[g_wd] = reg_wd_count[g_wd];
        // Count the steps of the waiting request; an acknowledge or a soft reset restarts it.
        always_ff @(posedge i_clk_bus, negedge i_rst_n_bus) begin : p_ff_wd_ch
          if (!i_rst_n_bus) begin
            reg_wd_count[g_wd] <= '0;
            reg_wd_fired[g_wd] <= 1'b0;
          end else if (i_soft_rst | ~o_req[g_wd] | i_ack[g_wd]) begin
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

    end else begin : gen_no_dma_wdt
      // Without the watchdog no channel is armed and no step is counted.
      assign w_wd_arm = '0;
      for (genvar g_wd = 0; g_wd < LPARA_DMA_CH_NUM; g_wd = g_wd + 1) begin : gen_no_wd_ch
        // No step counter in this build.
        assign w_wd_count[g_wd] = '0;
      end
    end
  endgenerate

  // SM-16 (b): no acknowledge without a request (pulse acknowledge only: a four-phase level
  // acknowledge may stay high after the request fell) and no request that falls without an
  // acknowledge, a flush or a soft reset.
  generate
    if (PARA_CANFD_SAF_SAN_BUILD == 32'd1) begin : gen_dma_san
      logic [LPARA_DMA_CH_NUM-1:0] reg_req_d;
      logic [LPARA_DMA_CH_NUM-1:0] reg_ack_d;
      logic [LPARA_DMA_CH_NUM-1:0] reg_flush_d;
      logic reg_srst_d;
      logic [LPARA_DMA_CH_NUM-1:0] w_ack_no_req;
      logic [LPARA_DMA_CH_NUM-1:0] w_fall_bad;

      // Acknowledge without a request.
      assign w_ack_no_req = (PARA_CANFD_DMA_HS == 32'd0) ?
                            (i_ack & ~o_req & ~reg_req_d & ~reg_ack_d) : '0;
      // Request that fell without an acknowledge, a flush or a soft reset.
      assign w_fall_bad = reg_req_d & ~o_req & ~reg_ack_d & ~i_ack & ~reg_flush_d &
                          ~{LPARA_DMA_CH_NUM{reg_srst_d | i_soft_rst}};
      // Keep the handshake of the previous clock.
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
          reg_srst_d <= i_soft_rst;
        end
      end

      // One event for both checks.
      assign o_dma_san_event = (|w_ack_no_req) | (|w_fall_bad);
    end else begin : gen_no_dma_san
      // No event in a build without the sanity check.
      assign o_dma_san_event = 1'b0;
    end
  endgenerate

endmodule

/*
 * Project      : CAN FD Controller
 * Author       : Nguyen Hung Quan (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-11-11
 * Description  : Structural root for the CAN Classic, Bosch CAN and ISO CAN FD controller.
 *                Connects the APB CSR, CAN protocol, message handling, RAM, DMA, safety,
 *                interrupt, timestamp, power and optional TTCAN modules.
 */
`timescale 1ns/1ps

module m_canfd_top #(
  // Parameter Description: Select CAN FD frames
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_FD_EN = 32'd1,
  // Parameter Description: Select the non-ISO FD format
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_NISO_EN = 32'd1,
  // Parameter Description: Select remote frames
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_RTR_EN = 32'd1,
  // Parameter Description: Build transmitter delay compensation logic
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TDC_EN = 32'd1,
  // Parameter Description: Select the Tx event FIFO
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TXEVT_EN = 32'd1,
  // Parameter Description: Select trigger transmit
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TRTX_EN = 32'd1,
  // Parameter Description: Select the hardware timestamp
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TS_EN = 32'd1,
  // Parameter Description: Timestamp width
  // Parameter values: 16, 32; default is 32.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CANFD_TS_W = 32'd32,
  // Parameter Description: Select the external timestamp vector
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TS_EXT_EN = 32'd0,
  // Parameter Description: Select the timeout counter
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TOUT_EN = 32'd1,
  // Parameter Description: Select the DMA request logic
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_DMA_EN = 32'd1,
  // Parameter Description: Select the DMA acknowledge type (DEC-043)
  // Parameter values: 0 pulse, 1 four-phase level; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_DMA_HS = 32'd0,
  // Parameter Description: Select partial networking
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_PN_EN = 32'd1,
  // Parameter Description: Number of wake-up frame filters
  // Parameter values: 1 to 8; default is 4.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_PN_NUM = 32'd4,
  // Parameter Description: Select TTCAN level 1
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TT_EN = 32'd0,
  // Parameter Description: Select TTCAN level 2 (global time, drift compensation)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TT_L2_EN = 32'd0,
  // Parameter Description: Select external clock synchronisation of the time master
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_TT_EXTSYNC_EN = 32'd0,
  // Parameter Description: Number of triggers (time marks), the size of the trigger cache
  // Parameter values: 1 to 64; default is 16.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_TRIG_NUM = 32'd16,
  // Parameter Description: Build the secondary CAN bus-pair selector (historical
//   parameter name; one pair active at a time)
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_RED_EN = 32'd1,
  // Parameter Description: Select interrupt injection
  // Parameter values: 0, 1; default is 1.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_IRQ_INJ_EN = 32'd1,
  // Parameter Description: Message RAM word address width
  // Parameter values: 8 to 14; default is 14.
  // Parameter unit: bit
  parameter logic [31:0] PARA_CANFD_MRAM_AW = 32'd14,
  // Parameter Description: Number of Rx FIFOs
  // Parameter values: 1, 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_RXFIFO_NUM = 32'd2,
  // Parameter Description: Maximum number of dedicated Rx buffers
  // Parameter values: 0 to 64; default is 64.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_RXBUF_MAX = 32'd64,
  // Parameter Description: Maximum number of Tx buffers
  // Parameter values: 1 to 32; default is 32.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_TXBUF_MAX = 32'd32,
  // Parameter Description: Number of complete received frames buffered across CAN/BUS clocks
  // Parameter values: Power of two, at least 2; default is 2.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_RXHOLD_DEPTH = 32'd2,
  // Parameter Description: normal TXH arbitration pipeline boundaries.
  // Parameter values: 0, 1, 2; default is 0.
  // Parameter unit: BUS clock cycle
  parameter logic [31:0] PARA_CANFD_TXH_PIPE_STAGES = 32'd0,
  // Parameter Description: Maximum number of elements of one Rx FIFO
  // Parameter values: 2 to 64; default is 64.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_RXF_MAX = 32'd64,
  // Parameter Description: Maximum number of Tx event elements
  // Parameter values: 1 to 32; default is 32.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_TXE_MAX = 32'd32,
  // Parameter Description: Maximum number of data bytes per stored or transmitted frame (DEC-033)
  // Parameter values: 8, 12, 16, 20, 24, 32, 48, 64; default is 64.
  // Parameter unit: count
  parameter logic [31:0] PARA_CANFD_DATA_MAX = 32'd64,
  // Parameter Description: Synchronizer structure for level and event crossings
  // Parameter values: 0 two DFF stages, 1 VLSIT 2-FF cell (see VLSIT_SYNTHESIS); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_CELL_TYPE = 32'd0,
  // Parameter Description: Safety level preset (DEC-049)
  // Parameter values: 0 none, 1 basic, 2 full; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_LEVEL = 32'd0,
  // Parameter Description: Safety: message RAM error evaluation (SM-01)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_RAM_EN = 32'd0,
  // Parameter Description: Safety: message RAM access watchdog (SM-02)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_WDT_EN = 32'd0,
  // Parameter Description: Safety: parity of every configuration register (SM-03)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_REG_EN = 32'd0,
  // Parameter Description: Safety: key-protected configuration write (SM-04)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_LOCK_EN = 32'd0,
  // Parameter Description: Safety: clock monitor (SM-05)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_CLK_EN = 32'd0,
  // Parameter Description: Safety: compare primary bit-timing/error-counter state with
//   mirrors (SM-06; no independent next-state coverage claim)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_CNT_EN = 32'd0,
  // Parameter Description: Safety: compare of the frame state (SM-07)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_FSM_EN = 32'd0,
  // Parameter Description: Safety: end-to-end payload check of the internal data path (SM-08)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_E2E_EN = 32'd0,
  // Parameter Description: Safety: parity of the Tx key cache (SM-12)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_TXC_EN = 32'd0,
  // Parameter Description: Safety: parity of the TTCAN trigger cache (SM-13)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_TRG_EN = 32'd0,
  // Parameter Description: Safety: DMA request watchdog (SM-14)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_DMA_EN = 32'd0,
  // Parameter Description: Safety: fault injection registers and input (SM-11)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_INJ_EN = 32'd0,
  // Parameter Description: Safety: duplicated CAN protocol core with output compare (SM-15)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_DUP_EN = 32'd0,
  // Parameter Description: Safety: the wide frame bundles (Tx frame and TT reference frame in, Rx
  // frame out) of the duplicated core (SM-15)
  //   get no delay line: they are held by their producer for more clocks than the shift of the
  //   shadow core, which reads the same held
  //   bundle later (DEC-170). Used only when PARA_CANFD_SAF_DUP_EN is 1
  // Parameter values: 0 = delayed and compared in every clock, 1 = held (about 2300 flip-flops
  // fewer at 64 data bytes, measured by generic synthesis); default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_DUP_HELD_EN = 32'd0,
  // Parameter Description: Safety: lightweight sanity checks of the trigger sequence, the
//   DMA handshake and the register write count (SM-16)
  // Parameter values: 0, 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_SAN_EN = 32'd0,
  // Parameter Description: Safety: automatic enable at reset, one bit per mechanism in
  //   the order RAM, WDT, REG, LOCK, CLK, CNT, FSM, E2E, TXC, TRG, DMA, INJ, DUP, SAN
  //   (bit 0 to 13) (DEC-054)
  // Parameter values: 0 to 16383; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_CANFD_SAF_AUTO_MASK = 32'd0,
  localparam logic [31:0] LPARA_CANFD_FRAME_W = 32'd32 * (32'd4 + (PARA_CANFD_DATA_MAX / 32'd4)),
  localparam logic [31:0] LPARA_CANFD_TT_EVENT_W = 32'd16,
  // Largest filter list sizes (HDS cfd_sf_cfg, cfd_ef_cfg)
  localparam logic [31:0] LPARA_CANFD_SF_MAX = 32'd128,
  // Legal parameter limits of HDS section 8 and the delay of the lockstep shadow
  localparam logic [31:0] LPARA_CANFD_TS_W_MIN = 32'd16,
  localparam logic [31:0] LPARA_CANFD_TS_W_MAX = 32'd32,
  localparam logic [31:0] LPARA_CANFD_PN_NUM_MAX = 32'd8,
  localparam logic [31:0] LPARA_CANFD_TRIG_NUM_MAX = 32'd64,
  localparam logic [31:0] LPARA_CANFD_CC_DATA_MAX = 32'd8,
  localparam logic [31:0] LPARA_CANFD_SAF_LEVEL_MAX = 32'd2,
  localparam logic [31:0] LPARA_CANFD_SAF_MASK_MAX = 32'd16383,
  localparam logic [31:0] LPARA_CANFD_RXHOLD_MIN = 32'd2,
  localparam logic [31:0] LPARA_CANFD_DCLS_DLY = 32'd2,
  localparam logic [31:0] LPARA_CANFD_EF_MAX = 32'd64,
  localparam logic [31:0] LPARA_CANFD_EVENT_W = 32'd32,
  localparam logic [31:0] LPARA_CANFD_CMD_W = 32'd33,
  localparam logic [31:0] LPARA_CANFD_CFG_W = 32'd306,
  // Register parity vector (BUG-414): the configuration bundle and the protected BUS-only
  // configuration registers
  localparam logic [31:0] LPARA_CANFD_REGPAR_W = 32'd682,
  // Status bundle CAN to BUS (CDC-004): bits 132:0 the status fields, bits 164:133 the timestamp
  // counter value read as cfd_ts_cnt (DEC-182, CDC review 2026-12-08 F-01)
  localparam logic [31:0] LPARA_CANFD_STS_W = 32'd165,
  // IP version read in cfd_version at offset 0x0 (DEC-183): major number in bits 31:16,
  // minor number in bits 15:0
  localparam logic [31:0] LPARA_CANFD_VER = {16'h0001, 16'h0000},
  localparam logic [31:0] LPARA_CANFD_VER_W = 32'd32,
  // Safety mechanisms that are built (the same expression as in m_canfd_safe; bit order RAM, WDT,
  // REG, LOCK, CLK, CNT, FSM, E2E,
  // TXC, TRG, DMA, INJ, DUP, SAN); the producers of the fault events take their build bit from
  // here (TBD-060)
  localparam logic [31:0] LPARA_CANFD_SAF_EXPLICIT = {
    18'd0, (PARA_CANFD_SAF_SAN_EN == 32'd1), (PARA_CANFD_SAF_DUP_EN == 32'd1), (PARA_CANFD_SAF_INJ_EN == 32'd1),
    (PARA_CANFD_SAF_DMA_EN == 32'd1), (PARA_CANFD_SAF_TRG_EN == 32'd1), (PARA_CANFD_SAF_TXC_EN == 32'd1),
    (PARA_CANFD_SAF_E2E_EN == 32'd1), (PARA_CANFD_SAF_FSM_EN == 32'd1), (PARA_CANFD_SAF_CNT_EN == 32'd1),
    (PARA_CANFD_SAF_CLK_EN == 32'd1), (PARA_CANFD_SAF_LOCK_EN == 32'd1), (PARA_CANFD_SAF_REG_EN == 32'd1),
    (PARA_CANFD_SAF_WDT_EN == 32'd1), (PARA_CANFD_SAF_RAM_EN == 32'd1)
  },
  localparam logic [31:0] LPARA_CANFD_SAF_PRESET =
      (PARA_CANFD_SAF_LEVEL == 32'd1) ? 32'h0000_080F : ((PARA_CANFD_SAF_LEVEL == LPARA_CANFD_SAF_LEVEL_MAX) ? 32'h0000_2FFF : 32'd0),
  localparam logic [31:0] LPARA_CANFD_SAF_FEATURE = {18'd0, 3'b111, (PARA_CANFD_DMA_EN == 32'd1), (PARA_CANFD_TT_EN == 32'd1), 9'h1FF},
  localparam logic [31:0] LPARA_CANFD_SAF_BUILD = LPARA_CANFD_SAF_EXPLICIT | (LPARA_CANFD_SAF_PRESET & LPARA_CANFD_SAF_FEATURE),
  localparam logic [31:0] LPARA_CANFD_PNF_W = 32'd193 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DM1_W = 32'd32 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DM1_LSB = 32'd161 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DM0_W = 32'd32 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DM0_LSB = 32'd129 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_D1_W = 32'd32 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_D1_LSB = 32'd97 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_D0_W = 32'd32 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_D0_LSB = 32'd65 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DLC_W = 32'd4 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DLC_LSB = 32'd61 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DLC_EN_W = 32'd1 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_DLC_EN_LSB = 32'd60 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_IDM_W = 32'd29 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_IDM_LSB = 32'd31 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_ID_W = 32'd29 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_ID_LSB = 32'd2 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_XTD_W = 32'd1 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_XTD_LSB = 32'd1 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_ON_W = 32'd1 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_PNF_ON_LSB = 32'd0 * PARA_CANFD_PN_NUM,
  localparam logic [31:0] LPARA_CANFD_RXB_W = 32'd64,
  // Width of the Rx new-data vector given to m_canfd_tt: at least one bit so that
  // PARA_CANFD_RXBUF_MAX = 0 elaborates (the bit is 0)
  localparam logic [31:0] LPARA_CANFD_RXB_TT_W = (PARA_CANFD_RXBUF_MAX == 32'd0) ? 32'd1 : PARA_CANFD_RXBUF_MAX,
  localparam logic [31:0] LPARA_CANFD_FAULT_W = 32'd14,
  localparam logic [31:0] LPARA_CANFD_CMD_DONE_W = 32'd7,
  localparam logic [31:0] LPARA_CANFD_DATA_MAX_CODE = (PARA_CANFD_DATA_MAX == 32'd8) ? 32'd0 : (PARA_CANFD_DATA_MAX == 32'd12) ? 32'd1 : (PARA_CANFD_DATA_MAX == 32'd16) ? 32'd2 : (PARA_CANFD_DATA_MAX == 32'd20) ? 32'd3 : (PARA_CANFD_DATA_MAX == 32'd24) ? 32'd4 : (PARA_CANFD_DATA_MAX == 32'd32) ? 32'd5 : (PARA_CANFD_DATA_MAX == 32'd48) ? 32'd6 : 32'd7,
  localparam logic [31:0] LPARA_CANFD_TTB_W = PARA_CANFD_TXBUF_MAX,
  localparam logic [31:0] LPARA_CANFD_DMA_CH_NUM = 32'd4
) (
  // Clock and reset
  input  wire                           i_clk_can,
  input  wire                           i_clk_bus,
  input  wire                           i_rst_n_can,
  input  wire                           i_rst_n_bus,

  // APB4 programming interface
  input  wire                           i_apb_psel,
  input  wire                           i_apb_penable,
  input  wire                           i_apb_pwrite,
  input  wire  [15:0]                   i_apb_paddr,
  input  wire  [31:0]                   i_apb_pwdata,
  input  wire  [3:0]                    i_apb_pstrb,
  input  wire  [2:0]                    i_apb_pprot,
  output logic [31:0]                   o_apb_prdata,
  output logic                          o_apb_pready,
  output logic                          o_apb_pslverr,

  // Message RAM interface
  output logic                          o_mram_req,
  output logic                          o_mram_we,
  output logic [PARA_CANFD_MRAM_AW-1:0] o_mram_addr,
  output logic [31:0]                   o_mram_wdata,
  output logic [3:0]                    o_mram_be,
  input  wire                           i_mram_ack,
  input  wire  [31:0]                   i_mram_rdata,
  input  wire                           i_mram_err_cor,
  input  wire                           i_mram_err_unc,

  // DMA request and acknowledge interface
  output logic                          o_dma_req_rx0,
  output logic                          o_dma_req_rx1,
  output logic                          o_dma_req_tx,
  output logic                          o_dma_req_txe,
  input  wire                           i_dma_ack_rx0,
  input  wire                           i_dma_ack_rx1,
  input  wire                           i_dma_ack_tx,
  input  wire                           i_dma_ack_txe,

  // CAN bus and transceiver interface
  output logic                          o_can_tx,
  input  wire                           i_can_rx,
  output logic                          o_can_tx_b,
  input  wire                           i_can_rx_b,
  output logic                          o_trcv_en,
  input  wire                           i_trcv_wake,

  // Interrupt outputs
  output logic                          o_irq_0,
  output logic                          o_irq_1,

  // Clock stop and wake-up
  input  wire                           i_clk_stop_req,
  output logic                          o_clk_stop_ack,
  output logic                          o_clkc_stop_ack,
  output logic                          o_wake_req,

  // Timestamp and time-trigger interface
  input  wire  [31:0]                   i_ts_ext,
  input  wire                           i_tt_evt_trig,
  input  wire                           i_tt_swatch_trig,
  output logic                          o_tt_time_mark,
  output logic                          o_tt_sync_mark,

  // Safety interface
  output logic                          o_saf_err,
  input  wire                           i_saf_inj
);


  // Interconnect between the functional modules; w_open_* nets have no driver yet.
  logic w_rst_n_can;
  logic w_ready_can;
  logic w_rst_n_bus;
  logic w_ready_bus;
  logic w_soft_rst_busy_bus;
  logic w_pwr_silent;
  logic w_pwr_reinteg;
  logic [3:0] w_wksrc_lvl_bus;
  logic [3:0] reg_wksrc_lvl_d_bus;
  logic [3:0] w_wksrc_we_bus;
  logic reg_txreq_pend_bus;
  logic w_txh_req_pend_bus;
  logic w_txreq_pend_can;
  logic w_soft_rst_pulse_bus;
  logic w_soft_rst_done_bus;
  logic w_apb_psel;
  logic w_apb_penable;
  logic w_apb_pwrite;
  logic [15:0] w_apb_paddr;
  logic [31:0] w_apb_pwdata;
  logic [3:0] w_apb_pstrb;
  logic [2:0] w_apb_pprot;
  logic w_lock_violation;
  logic w_init_can;
  logic w_init_set_can;
  logic w_init_eff_can;
  logic reg_local_stop;
  logic [LPARA_CANFD_CFG_W-1:0] w_cfg_can;
  logic w_rx_full_can;
  logic w_rx_frame_valid_bus;
  logic w_rx_fifo_empty_bus;
  logic [LPARA_CANFD_FRAME_W-1:0] w_rx_frame_bus;
  logic w_tx_frame_ready_bus;
  logic w_tx_frame_valid_can;
  logic [LPARA_CANFD_FRAME_W-1:0] w_tx_frame_can;
  logic w_tx_trigger_tag_valid_can;
  logic [5:0] w_tx_trigger_buf_can;
  logic [31:0] w_tx_trigger_window_seq_can;
  logic w_tx_result_ready_can;
  logic w_tx_result_valid_bus;
  logic [31:0] w_tx_result_timestamp_bus;
  logic w_tx_result_success_bus;
  logic w_tx_result_cancel_bus;
  logic w_tx_result_err_bus;
  logic w_tx_result_arb_lost_bus;
  logic w_tx_result_trigger_valid_bus;
  logic [5:0] w_tx_result_trigger_buf_bus;
  logic w_tx_res_trig_started_bus;
  logic w_tx_res_trig_expired_bus;
  logic [LPARA_CANFD_STS_W-1:0] w_sts_bus;
  logic w_pnf_valid_can;
  logic [LPARA_CANFD_PNF_W-1:0] w_pnf_can;
  logic [LPARA_CANFD_EVENT_W-1:0] w_event_bus;
  logic [LPARA_CANFD_TT_EVENT_W-1:0] w_tt_irq_event_bus;
  logic w_tdc_timeout_event_bus;
  logic [LPARA_CANFD_CMD_W-1:0] w_cmd_can;
  // Outputs of sub-modules that this integration does not use
  logic [31:0] w_unused_tt_ref_result_ts;
  logic w_unused_evt_crc_err;
  logic w_unused_evt_stuff_err;
  logic w_unused_evt_form_err;
  logic w_unused_evt_ack_err;
  logic w_unused_evt_pxe;
  logic [7:0] w_unused_recovery_count;
  logic w_unused_recovery_done;
  logic w_unused_rxb_nd0_hw_we;
  logic [31:0] w_unused_rxb_nd0_hw_wdata;
  logic w_unused_rxb_nd1_hw_we;
  logic [31:0] w_unused_rxb_nd1_hw_wdata;
  logic w_unused_done_hw_we;
  logic [31:0] w_unused_done_hw_wdata;
  logic w_unused_cdone_hw_we;
  logic [31:0] w_unused_cdone_hw_wdata;
  logic w_unused_fail_hw_we;
  logic [31:0] w_unused_fail_hw_wdata;
  logic w_unused_rx_err_cor;
  logic w_unused_rx_err_unc;
  logic w_unused_tx_err_cor;
  logic w_unused_tx_err_unc;
  logic w_unused_tx_fetch_timeout;
  logic [13:0] w_unused_saf_run_mask_bus;
  logic w_unused_saf_irq_event_bus;
  logic w_unused_cfd_hpm_sts_hp_vld;
  logic w_unused_cfd_rx_sts_ovr;
  logic w_unused_cfd_wksrc_slp_blk;
  logic w_unused_cfd_wksrc_src_wuf;
  logic w_unused_cfd_wksrc_src_trcv;
  logic w_unused_cfd_wksrc_src_bus;
  logic w_unused_layout;

  logic w_tt_sgt_cmd_can;
  logic [15:0] w_tt_gpre_can;
  logic w_tt_ecs_cmd_can;          // ECS command with its NumCfg (BUG-316)
  logic [15:0] w_tt_numcfg_ecs_can;
  logic w_tt_swe_raw_can;          // cfd_ttirq_raw.swe in CLK-CAN (BUG-309)
  logic w_tt_s3_can;               // TT S3 condition, hardware INIT request (BUG-315)
  logic w_tt_s3_bus;
  logic w_wake_ack_can;
  logic w_tt_ram_req_ready_can;
  logic w_tt_ram_req_bus;
  logic [31:0] w_tt_ram_addr_bus;
  logic w_tt_ram_rsp_valid_can;
  logic [31:0] w_tt_ram_rdata_can;
  logic w_tt_ram_err_can;
  logic w_tt_ram_err_cor_can;
  logic w_tt_ram_err_unc_can;
  logic w_tt_trigger_ready_can;
  logic w_tt_trigger_valid_bus;
  logic [5:0] w_tt_trigger_buf_bus;
  logic w_tt_trigger_merged_bus;
  logic [31:0] w_tt_trigger_window_seq_bus;
  logic [31:0] w_tt_window_seq_bus;
  logic w_tt_window_seq_valid_bus;
  logic w_tt_miss_valid_bus;
  logic [LPARA_CANFD_TTB_W-1:0] w_ttb_miss_set_bus;
  logic [63:0] w_ttr_miss_set_bus;
  logic w_sample;
  logic w_sample_val;
  logic w_tx_point;
  logic w_rx_sync;
  logic w_data_phase;
  logic w_timing_cfg_valid;
  logic w_cfg_fix_event;
  logic w_cfg_fix_hold;
  logic w_tdc_active;
  logic w_tdc_bit_err;
  logic w_tdc_err_rx;
  logic w_tdc_timeout;
  logic [6:0] w_tdcv;
  logic w_tx_frame_ready_can;
  logic w_tt_ref_frame_ready_can;
  logic w_rx_frame_valid_can;
  logic [LPARA_CANFD_FRAME_W-1:0] w_rx_frame_can;
  logic w_rx_sof_sample;
  logic w_rx_frame_start;
  logic w_rx_frame_abort;
  logic w_rx_id_bit_valid;
  logic w_rx_id_bit;
  logic [4:0] w_rx_id_bit_idx;
  logic w_rx_ide_valid;
  logic w_rx_ide;
  logic w_rx_rtr_valid;
  logic w_rx_rtr;
  logic w_rx_fdf_valid;
  logic w_rx_fdf;
  logic w_rx_dlc_bit_valid;
  logic w_rx_dlc_bit;
  logic [1:0] w_rx_dlc_bit_idx;
  logic w_rx_data_bit_valid;
  logic w_rx_data_bit;
  logic [5:0] w_rx_data_bit_idx;
  logic w_rx_crc_delim;
  logic w_rx_crc_ok;
  logic w_rx_stuff_ok;
  logic w_can_tx;
  logic w_can_tx_nxt;
  logic w_frame_active;
  logic w_frame_busy;
  logic w_bus_idle;
  logic w_tx_sof_sample;
  logic w_sof_sample_can;
  logic w_tx_result_valid;
  logic w_tx_result_success;
  logic w_tx_result_cancel;
  logic w_tx_result_err;
  logic w_tx_result_arb_lost;
  logic [31:0] w_tx_result_timestamp;
  logic w_tx_result_trigger_valid;
  logic [5:0] w_tx_result_trigger_buf;
  logic w_tx_result_trigger_started;
  logic w_tx_result_trigger_expired;
  logic w_tt_ref_result_valid;
  logic w_tt_ref_result_success;
  logic w_tt_ref_result_cancel;
  logic w_tt_ref_result_err;
  logic w_tt_ref_result_arb_lost;
  logic w_evt_rx_err;
  logic w_evt_rx_dom_after_flag;
  logic w_evt_tx_err_count;
  logic w_evt_tx_bit_err_flag;
  logic w_evt_rx_bit_err_flag;
  logic w_evt_tx_dom_seq8;
  logic w_evt_rx_dom_seq8;
  logic w_evt_tx_success;
  logic w_evt_rx_success;
  logic w_evt_idle11;
  logic w_err_start;
  logic w_err_phase_data;
  logic [2:0] w_err_code;
  logic [1:0] w_sts_act;
  logic w_sts_init_ack;
  logic w_sts_rfdf;
  logic w_sts_rbrs;
  logic w_sts_resi;
  logic w_sts_pxe;
  logic w_sts_dom_stk;
  logic w_evt_dom_to;
  logic w_cfg_check;
  logic w_bus_integrating;
  logic w_hard_sync_en;
  logic w_sync_edge;
  logic w_hs_edl;
  logic w_tx_dom;
  logic w_no_resync;
  logic w_rate_data_candidate;
  logic w_rate_nom_candidate;
  logic w_rate_err_nom;
  logic w_prev_sample_rec;
  logic w_tdc_frame_active;
  logic w_tdc_measure_start;
  logic [8:0] w_tec;
  logic [7:0] w_rec;
  logic w_err_warning;
  logic w_err_passive;
  logic w_bus_off;
  logic w_eml_cfg_fix_event;
  logic [2:0] w_lec;
  logic [2:0] w_dlec;
  logic w_saf_fault;
  logic w_dma_wdt_event;
  logic w_trg_par_event_can;
  logic w_tt_san_event_can;
  logic w_st_cmp_event;
  logic w_dcls_event_can;
  logic [15:0] w_rx_sig_bus;
  logic w_bsp_e2e_event_can;
  logic w_cdc_e2e_event_can;
  logic w_mram_e2e_event_bus;
  logic w_rxh_e2e_event_bus;
  logic w_reg_par_event;
  logic w_clk_err_event;
  logic w_clk_chk_en_bus;
  logic [15:0] w_cfd_saf_clk_win_len;
  logic [15:0] w_cfd_saf_clk2_tol;
  logic [15:0] w_cfd_saf_clk2_exp_cnt;
  logic [LPARA_CANFD_REGPAR_W-1:0] w_cfg_bus_vec;
  logic w_dma_san_event;
  logic w_apb_san_event;
  logic w_wr_blocked_apb;
  logic w_init_seen_bus;             // rising-INIT copy taken by the CAN domain (BUG-611)
  logic w_init_ack_bus;
  logic w_txc_par_event_bus;
  logic w_txc_chk_en_bus;
  logic w_trg_chk_en_can;
  logic [14:0] w_cfd_mram_wdt_dma_lim;
  logic w_rx_frame_pop;
  logic w_cfd_rxf0_ack_clear;
  logic w_cfd_rxf1_ack_clear;
  logic [5:0] w_cfd_rxf0_sts_gidx;
  logic [5:0] w_cfd_rxf0_sts_pidx;
  logic [6:0] w_cfd_rxf0_sts_fill;
  logic w_cfd_rxf0_sts_full;
  logic w_cfd_rxf0_sts_lost;
  logic [5:0] w_cfd_rxf1_sts_gidx;
  logic [5:0] w_cfd_rxf1_sts_pidx;
  logic [6:0] w_cfd_rxf1_sts_fill;
  logic w_cfd_rxf1_sts_full;
  logic w_cfd_rxf1_sts_lost;
  logic w_cfd_irq_rx0_new;
  logic w_cfd_irq_rx0_wm;
  logic w_cfd_irq_rx0_ful;
  logic w_cfd_irq_rx0_lst;
  logic w_cfd_irq_rx1_new;
  logic w_cfd_irq_rx1_wm;
  logic w_cfd_irq_rx1_ful;
  logic w_cfd_irq_rx1_lst;
  logic [31:0] w_cfd_rxb_nd0_set;
  logic [31:0] w_cfd_rxb_nd1_set;
  logic w_cfd_hpm_sts_hp_fifo;
  logic [5:0] w_cfd_hpm_sts_hp_idx;
  logic [6:0] w_cfd_hpm_sts_hp_fidx;
  logic w_cfd_irq_hpm;
  logic w_cfd_rx_ram_flt_event;
  logic [31:0] w_cfd_rx_fault_addr;
  logic w_cfd_rx_sts_flt_busy;
  logic [15:0] w_cfd_rx_sts_flt_peak;
  logic w_rx_ram_req;
  logic w_rx_ram_we;
  logic [31:0] w_rx_ram_addr;
  logic [31:0] w_rx_ram_wdata;
  logic w_tt_trigger_ready_bus;
  logic w_tx_frame_valid_bus;
  logic [LPARA_CANFD_FRAME_W-1:0] w_tx_frame_bus;
  logic w_tx_result_ready_bus;
  logic w_idle_bus;
  logic w_tx_trigger_tag_valid_bus;
  logic [5:0] w_tx_trigger_buf_bus;
  logic [31:0] w_tx_trigger_window_seq_bus;
  logic w_tx_ram_req;
  logic w_tx_ram_we;
  logic [31:0] w_tx_ram_addr;
  logic [31:0] w_tx_ram_wdata;
  logic w_req_hw_we;
  logic [31:0] w_req_hw_wdata;
  logic w_cancel_hw_we;
  logic [31:0] w_cancel_hw_wdata;
  logic w_confirm_hw_we;
  logic [31:0] w_confirm_hw_wdata;
  logic [31:0] w_done_hw_set;
  logic [31:0] w_cdone_hw_set;
  logic [31:0] w_fail_hw_set;
  logic w_txb_sts_hw_clr;
  logic [31:0] w_cfd_txb_dreq_data_req;
  logic w_cfd_txf_sts_full;
  logic [4:0] w_cfd_txf_sts_pidx;
  logic [4:0] w_cfd_txf_sts_gidx;
  logic [5:0] w_cfd_txf_sts_free;
  logic w_cfd_txe_sts_full;
  logic [5:0] w_cfd_txe_sts_pidx;
  logic [5:0] w_cfd_txe_sts_gidx;
  logic [5:0] w_cfd_txe_sts_fill;
  logic w_txe_ack_hw_we;
  logic w_txe_ack_hw_wdata;
  logic w_evt_tx_done;
  logic w_evt_tx_can;
  logic w_evt_txe_new;
  logic w_evt_txe_watermark;
  logic w_evt_txe_full;
  logic w_evt_txe_lost;
  logic w_evt_ram_flt;
  logic [31:0] w_tx_fault_addr;
  logic [31:0] w_txh_ttb_miss_set_bus;
  logic w_rx_ack;
  logic [31:0] w_rx_rdata;
  logic w_rx_err;
  logic w_tx_ack;
  logic [31:0] w_tx_rdata;
  logic w_tx_err;
  logic w_tt_ack;
  logic [31:0] w_tt_rdata;
  logic w_tt_err;
  logic w_tt_err_cor;
  logic w_tt_err_unc;
  logic w_ram_flt_event;
  logic w_ram_fault_cause;
  logic w_ram_wdt_event;
  logic w_ecc_cor_event;
  logic w_ecc_unc_event;
  logic [31:0] w_fault_addr;
  logic [31:0] w_ts_count;
  logic [31:0] w_rx_timestamp;
  logic [31:0] w_tx_timestamp;
  logic w_ts_wrap_event;
  logic [15:0] w_tout_count;
  logic w_tout_event;
  logic [LPARA_CANFD_DMA_CH_NUM-1:0] w_flush;
  logic [LPARA_CANFD_DMA_CH_NUM-1:0] w_req_sts;
  logic [LPARA_CANFD_EVENT_W-1:0] w_irq_raw_hw_data;
  logic [LPARA_CANFD_EVENT_W-1:0] w_irq_raw_hw_we;
  logic [LPARA_CANFD_EVENT_W-1:0] w_irq_sts;
  logic [LPARA_CANFD_TT_EVENT_W-1:0] w_tt_irq_raw_hw_data;
  logic [LPARA_CANFD_TT_EVENT_W-1:0] w_tt_irq_raw_hw_we;
  logic [LPARA_CANFD_TT_EVENT_W-1:0] w_tt_irq_sts;
  logic w_tdc_irq_raw_hw_data;
  logic w_tdc_irq_raw_hw_we;
  logic w_tdc_irq_sts;
  logic w_pn_active;
  logic w_pnf_cfg_ready;
  logic w_pn_wake_frame;
  logic [3:0] w_pn_wake_idx;
  logic w_tt_ram_req_can;
  logic [31:0] w_tt_ram_addr_can;
  logic w_tt_ram_rsp_ready_can;
  logic w_tx_trigger_valid_can;
  logic [5:0] w_tt_tx_trigger_buf_can;
  logic w_tx_trigger_merged_can;
  logic [31:0] w_tt_tx_trigger_window_seq_can;
  logic [31:0] w_tx_window_seq_can;
  logic w_tt_ref_frame_valid_can;
  logic [LPARA_CANFD_FRAME_W-1:0] w_tt_ref_frame_can;
  logic w_tt_ref_result_ready_can;
  logic [15:0] w_tt_irq_event_can;
  logic w_tt_fail_can;
  logic [1:0] w_tt_err_level_can;
  logic [5:0] w_tt_cycle_count_can;
  logic [1:0] w_tt_sync_state_can;
  logic [15:0] w_tt_cycle_time_can;
  logic [15:0] w_tt_local_time_can;
  logic [15:0] w_tt_global_time_can;
  logic w_tt_qgtp_can;
  logic w_tt_qcs_can;
  logic w_tt_ecs_clear_can;
  logic w_tt_sgt_clear_can;
  logic [15:0] w_tt_stopwatch_can;
  logic [PARA_CANFD_TXBUF_MAX-1:0] w_ttb_miss_set_can;
  logic [63:0] w_ttr_miss_set_can;
  logic w_evt_ram_flt_can;
  logic w_tx_permit;
  logic w_tt_tx_permit_can;
  logic w_bsp_tx_permit;
  logic w_tx_pause_can;
  logic w_tdc_ena_eff;
  logic w_txpause_ok;
  logic w_sleep;
  logic w_wake_req;
  logic w_wake_bus;
  logic w_tx_permit_bus;
  logic w_rxh_idle_bus;
  logic w_rx_drain_ovr_bus;
  logic w_cfd_hpm_sts_hp_vld_hw_we;
  logic w_cfd_hpm_sts_hp_vld_hw_wdata;
  logic w_clk_stop_ack_cdc;
  logic w_bus_quiet;
  logic reg_clk_stop_ack_bus;
  logic w_wake_pend;
  logic w_wake_src_bus;
  logic w_wake_src_trcv;
  logic w_wake_src_wuf;
  logic w_sleep_blocked;
  logic w_bus_sel;
  logic w_can_rx;
  logic w_clk_stop_ack;
  logic [13:0] w_saf_build_mask_bus;
  logic [13:0] w_saf_auto_mask_bus;
  logic w_saf_lock_en;
  logic w_saf_key_valid;
  logic [13:0] w_fault_set_bus;
  logic [13:0] w_fault_event_can;
  logic w_init_set_bus;
  logic reg_init_req_bus;
  logic reg_init_force_bus;
  logic w_timing_rej_bus;
  logic w_init_hw_set_bus;
  logic w_saf_err_bus;
  logic reg_saf_err_bus;
  logic w_miss_ready_bus;
  logic [31:0] w_cfd_ttb_miss_wdata;
  logic w_cfd_ttb_miss_we;
  logic [31:0] w_cfd_ttr_miss0_wdata;
  logic w_cfd_ttr_miss0_we;
  logic [31:0] w_cfd_ttr_miss1_wdata;
  logic w_cfd_ttr_miss1_we;
  logic [6:0] w_cfd_nbt2_nsjw;
  logic [6:0] w_cfd_nbt2_dsjw;
  logic w_cfd_ctrl_ovl_en;
  logic w_cfd_ctrl_tx_pause;
  logic w_cfd_ctrl_bus_sel;
  logic w_cfd_ctrl_sleep_req;
  logic w_cfd_ctrl_efbi;
  logic w_cfd_ctrl_tdc_ena;
  logic w_cfd_ctrl_dar;
  logic w_cfd_ctrl_pxd;
  logic w_cfd_ctrl_niso;
  logic w_cfd_ctrl_brse;
  logic w_cfd_ctrl_fdoe;
  logic w_cfd_ctrl_lbk_ext;
  logic w_cfd_ctrl_lbk_int;
  logic w_cfd_ctrl_rest;
  logic w_cfd_ctrl_mon;
  logic w_cfd_ctrl_cce;
  logic w_cfd_ctrl_init;
  logic [8:0] w_cfd_nbt_nbrp;
  logic [8:0] w_cfd_nbt_nprop;
  logic [6:0] w_cfd_nbt_nphs1;
  logic [6:0] w_cfd_nbt_nphs2;
  logic [6:0] w_cfd_dbt_dphs2;
  logic [6:0] w_cfd_dbt_dphs1;
  logic [7:0] w_cfd_dbt_dprop;
  logic [4:0] w_cfd_dbt_dbrp;
  logic [6:0] w_cfd_tdc_tdcf;
  logic [7:0] w_cfd_tdc_tdco;
  logic [15:0] w_cfd_wake_trcv_dly;
  logic [7:0] w_cfd_wake_wup_len;
  logic w_cfd_wake_trcv_auto;
  logic w_cfd_wake_trcv_on;
  logic w_cfd_wake_wake_bus;
  logic w_cfd_wake_wake_ack;
  logic w_cfd_irq_raw_hpm;
  logic w_cfd_irq_raw_dom_to;
  logic w_cfd_irq_raw_saf_oth;
  logic w_cfd_irq_raw_saf_unc;
  logic w_cfd_irq_raw_saf_cor;
  logic w_cfd_irq_raw_tt_err;
  logic w_cfd_irq_raw_tt_mark;
  logic w_cfd_irq_raw_wake;
  logic w_cfd_irq_raw_tout;
  logic w_cfd_irq_raw_ts_wrap;
  logic w_cfd_irq_raw_ram_flt;
  logic w_cfd_irq_raw_per_dat;
  logic w_cfd_irq_raw_per_arb;
  logic w_cfd_irq_raw_bus_off;
  logic w_cfd_irq_raw_err_psv;
  logic w_cfd_irq_raw_err_wrn;
  logic w_cfd_irq_raw_txe_lst;
  logic w_cfd_irq_raw_txe_ful;
  logic w_cfd_irq_raw_txe_wm;
  logic w_cfd_irq_raw_txe_new;
  logic w_cfd_irq_raw_tx_emp;
  logic w_cfd_irq_raw_tx_can;
  logic w_cfd_irq_raw_tx_done;
  logic w_cfd_irq_raw_rxb_new;
  logic w_cfd_irq_raw_rx1_lst;
  logic w_cfd_irq_raw_rx1_ful;
  logic w_cfd_irq_raw_rx1_wm;
  logic w_cfd_irq_raw_rx1_new;
  logic w_cfd_irq_raw_rx0_lst;
  logic w_cfd_irq_raw_rx0_ful;
  logic w_cfd_irq_raw_rx0_wm;
  logic w_cfd_irq_raw_rx0_new;
  logic w_cfd_irq_en_hpm;
  logic w_cfd_irq_en_dom_to;
  logic w_cfd_irq_en_saf_oth;
  logic w_cfd_irq_en_saf_unc;
  logic w_cfd_irq_en_saf_cor;
  logic w_cfd_irq_en_tt_err;
  logic w_cfd_irq_en_tt_mark;
  logic w_cfd_irq_en_wake;
  logic w_cfd_irq_en_tout;
  logic w_cfd_irq_en_ts_wrap;
  logic w_cfd_irq_en_ram_flt;
  logic w_cfd_irq_en_per_dat;
  logic w_cfd_irq_en_per_arb;
  logic w_cfd_irq_en_bus_off;
  logic w_cfd_irq_en_err_psv;
  logic w_cfd_irq_en_err_wrn;
  logic w_cfd_irq_en_txe_lst;
  logic w_cfd_irq_en_txe_ful;
  logic w_cfd_irq_en_txe_wm;
  logic w_cfd_irq_en_txe_new;
  logic w_cfd_irq_en_tx_emp;
  logic w_cfd_irq_en_tx_can;
  logic w_cfd_irq_en_tx_done;
  logic w_cfd_irq_en_rxb_new;
  logic w_cfd_irq_en_rx1_lst;
  logic w_cfd_irq_en_rx1_ful;
  logic w_cfd_irq_en_rx1_wm;
  logic w_cfd_irq_en_rx1_new;
  logic w_cfd_irq_en_rx0_lst;
  logic w_cfd_irq_en_rx0_ful;
  logic w_cfd_irq_en_rx0_wm;
  logic w_cfd_irq_en_rx0_new;
  logic w_cfd_irq_inj_hpm;
  logic w_cfd_irq_inj_dom_to;
  logic w_cfd_irq_inj_saf_oth;
  logic w_cfd_irq_inj_saf_unc;
  logic w_cfd_irq_inj_saf_cor;
  logic w_cfd_irq_inj_tt_err;
  logic w_cfd_irq_inj_tt_mark;
  logic w_cfd_irq_inj_wake;
  logic w_cfd_irq_inj_tout;
  logic w_cfd_irq_inj_ts_wrap;
  logic w_cfd_irq_inj_ram_flt;
  logic w_cfd_irq_inj_per_dat;
  logic w_cfd_irq_inj_per_arb;
  logic w_cfd_irq_inj_bus_off;
  logic w_cfd_irq_inj_err_psv;
  logic w_cfd_irq_inj_err_wrn;
  logic w_cfd_irq_inj_txe_lst;
  logic w_cfd_irq_inj_txe_ful;
  logic w_cfd_irq_inj_txe_wm;
  logic w_cfd_irq_inj_txe_new;
  logic w_cfd_irq_inj_tx_emp;
  logic w_cfd_irq_inj_tx_can;
  logic w_cfd_irq_inj_tx_done;
  logic w_cfd_irq_inj_rxb_new;
  logic w_cfd_irq_inj_rx1_lst;
  logic w_cfd_irq_inj_rx1_ful;
  logic w_cfd_irq_inj_rx1_wm;
  logic w_cfd_irq_inj_rx1_new;
  logic w_cfd_irq_inj_rx0_lst;
  logic w_cfd_irq_inj_rx0_ful;
  logic w_cfd_irq_inj_rx0_wm;
  logic w_cfd_irq_inj_rx0_new;
  logic w_cfd_irq_line_hpm;
  logic w_cfd_irq_line_dom_to;
  logic w_cfd_irq_line_saf_oth;
  logic w_cfd_irq_line_saf_unc;
  logic w_cfd_irq_line_saf_cor;
  logic w_cfd_irq_line_tt_err;
  logic w_cfd_irq_line_tt_mark;
  logic w_cfd_irq_line_wake;
  logic w_cfd_irq_line_tout;
  logic w_cfd_irq_line_ts_wrap;
  logic w_cfd_irq_line_ram_flt;
  logic w_cfd_irq_line_per_dat;
  logic w_cfd_irq_line_per_arb;
  logic w_cfd_irq_line_bus_off;
  logic w_cfd_irq_line_err_psv;
  logic w_cfd_irq_line_err_wrn;
  logic w_cfd_irq_line_txe_lst;
  logic w_cfd_irq_line_txe_ful;
  logic w_cfd_irq_line_txe_wm;
  logic w_cfd_irq_line_txe_new;
  logic w_cfd_irq_line_tx_emp;
  logic w_cfd_irq_line_tx_can;
  logic w_cfd_irq_line_tx_done;
  logic w_cfd_irq_line_rxb_new;
  logic w_cfd_irq_line_rx1_lst;
  logic w_cfd_irq_line_rx1_ful;
  logic w_cfd_irq_line_rx1_wm;
  logic w_cfd_irq_line_rx1_new;
  logic w_cfd_irq_line_rx0_lst;
  logic w_cfd_irq_line_rx0_ful;
  logic w_cfd_irq_line_rx0_wm;
  logic w_cfd_irq_line_rx0_new;
  logic w_cfd_irq_gen_line1_en;
  logic w_cfd_irq_gen_line0_en;
  logic w_cfd_gfc_rrfe;
  logic w_cfd_gfc_rrfs;
  logic [1:0] w_cfd_gfc_anfe;
  logic [1:0] w_cfd_gfc_anfs;
  logic [28:0] w_cfd_xidam_xidam;
  logic [7:0] w_cfd_sf_cfg_sf_num;
  logic [15:0] w_cfd_sf_cfg_sf_start;
  logic [6:0] w_cfd_ef_cfg_ef_num;
  logic [15:0] w_cfd_ef_cfg_ef_start;
  logic w_cfd_rxf0_cfg_ovw;
  logic [6:0] w_cfd_rxf0_cfg_wm;
  logic [6:0] w_cfd_rxf0_cfg_num;
  logic [15:0] w_cfd_rxf0_cfg_start;
  logic w_cfd_rxf1_cfg_ovw;
  logic [6:0] w_cfd_rxf1_cfg_wm;
  logic [6:0] w_cfd_rxf1_cfg_num;
  logic [15:0] w_cfd_rxf1_cfg_start;
  logic [6:0] w_cfd_rxb_cfg_num;
  logic [15:0] w_cfd_rxb_cfg_start;
  logic [2:0] w_cfd_esz_txb_dsz;
  logic [2:0] w_cfd_esz_rxb_dsz;
  logic [2:0] w_cfd_esz_rxf1_dsz;
  logic [2:0] w_cfd_esz_rxf0_dsz;
  logic w_cfd_txb_cfg_qmode;
  logic [5:0] w_cfd_txb_cfg_fifo_num;
  logic [5:0] w_cfd_txb_cfg_ded_num;
  logic [15:0] w_cfd_txb_cfg_start;
  logic w_cfd_txe_cfg_mm16;
  logic [5:0] w_cfd_txe_cfg_wm;
  logic [5:0] w_cfd_txe_cfg_num;
  logic [15:0] w_cfd_txe_cfg_start;
  logic [6:0] w_cfd_trig_cfg_num;
  logic [15:0] w_cfd_trig_cfg_start;
  logic w_cfd_mram_wdt_wdt_en;
  logic [15:0] w_cfd_mram_wdt_limit;
  logic [7:0] w_cfd_bo_cfg_bo_cnt;
  logic w_cfd_srst_soft_rst;
  logic w_cfd_rxf0_ack_ack_go;
  logic [5:0] w_cfd_rxf0_ack_ack_idx;
  logic w_cfd_rxf1_ack_ack_go;
  logic [5:0] w_cfd_rxf1_ack_ack_idx;
  logic [31:0] w_cfd_rxb_nd0_newd;
  logic [31:0] w_cfd_rxb_nd1_newd;
  logic [31:0] w_cfd_txb_req_req;
  logic [31:0] w_cfd_txb_cancel_creq;
  logic [31:0] w_cfd_txb_done_done;
  logic [31:0] w_cfd_txb_cdone_cdn;
  logic [31:0] w_cfd_txb_ie_done_ie;
  logic [31:0] w_cfd_txb_cie_canc_ie;
  logic [31:0] w_cfd_txb_trtx_conf;
  logic w_cfd_txe_ack_ack_go;
  logic [5:0] w_cfd_txe_ack_ack_idx;
  logic [7:0] w_cfd_txr_cfg_retry_max;
  logic [3:0] w_cfd_ts_cfg_ts_pres;
  logic [1:0] w_cfd_ts_cfg_ts_sel;
  logic [15:0] w_cfd_tout_cfg_tout_per;
  logic [1:0] w_cfd_tout_cfg_tout_sel;
  logic w_cfd_tout_cfg_tout_on;
  logic [15:0] w_cfd_dma_cfg_dma_to;
  logic w_cfd_dma_cfg_txe_burst;
  logic w_cfd_dma_cfg_rx1_burst;
  logic w_cfd_dma_cfg_rx0_burst;
  logic w_cfd_dma_cfg_txe_dma;
  logic w_cfd_dma_cfg_tx_dma;
  logic w_cfd_dma_cfg_rx1_dma;
  logic w_cfd_dma_cfg_rx0_dma;
  logic [31:0] w_cfd_txb_fail_fail;
  logic w_cfd_txp_cfg_exp_en;
  logic w_cfd_txp_cfg_prio_mode;
  logic w_cfd_pn_cfg_pn_on;
  logic w_pn_on_can;
  logic w_saf_inj_bus;
  logic reg_tx_permit_can;
  logic [7:0] w_cfd_dom_cfg_dom_lim;
  logic [PARA_CANFD_PN_NUM-1:0] w_cfd_pnf_id_pnf_on;
  logic [PARA_CANFD_PN_NUM-1:0] w_cfd_pnf_id_pnf_xtd;
  logic [PARA_CANFD_PN_NUM-1:0][28:0] w_cfd_pnf_id_pnf_id;
  logic [PARA_CANFD_PN_NUM-1:0][28:0] w_cfd_pnf_idm_pnf_idm;
  logic [PARA_CANFD_PN_NUM-1:0] w_cfd_pnf_dlc_pnf_dlc_en;
  logic [PARA_CANFD_PN_NUM-1:0][3:0] w_cfd_pnf_dlc_pnf_dlc;
  logic [PARA_CANFD_PN_NUM-1:0][31:0] w_cfd_pnf_d0_pnf_d0;
  logic [PARA_CANFD_PN_NUM-1:0][31:0] w_cfd_pnf_d1_pnf_d1;
  logic [PARA_CANFD_PN_NUM-1:0][31:0] w_cfd_pnf_dm0_pnf_dm0;
  logic [PARA_CANFD_PN_NUM-1:0][31:0] w_cfd_pnf_dm1_pnf_dm1;
  logic [5:0] w_cfd_tt_cfg_ccm;
  logic [2:0] w_cfd_tt_cfg_tm_prio;
  logic w_cfd_tt_cfg_tm_en;
  logic [1:0] w_cfd_tt_cfg_tt_mode;
  logic w_cfd_tt_ref_ref_xtd;
  logic [28:0] w_cfd_tt_ref_ref_id;
  logic [15:0] w_cfd_tt_turn_numcfg;
  logic [2:0] w_cfd_tt_turd_ldsdl;
  logic [13:0] w_cfd_tt_turd_denom;
  logic [7:0] w_cfd_tt_mtx_tew;
  logic [3:0] w_cfd_tt_mtx_rdlc;
  logic [7:0] w_cfd_tt_mtx_ett;
  logic w_cfd_tt_wd_kick;
  logic [7:0] w_cfd_tt_wd_appwd_lim;
  logic [1:0] w_cfd_tt_tmark_tm_src;
  logic [15:0] w_cfd_tt_tmark_tmark;
  logic w_cfd_tt_clk_sgt;
  logic w_cfd_tt_clk_ecs;
  logic [1:0] w_cfd_tt_clk_sws;
  logic [15:0] w_cfd_tt_gpre_gt_pre;
  logic w_cfd_tt_gap_epe;
  logic w_cfd_tt_gap_tmg;
  logic w_cfd_tt_gap_fgp;
  logic w_cfd_tt_gap_nig;
  logic [31:0] w_cfd_ttb_per_per;
  logic [31:0] w_cfd_ttb_miss_miss;
  logic [31:0] w_cfd_ttr_miss0_miss;
  logic [31:0] w_cfd_ttr_miss1_miss;
  logic w_cfd_ttirq_raw_sbc;
  logic w_cfd_ttirq_raw_ssm;
  logic w_cfd_ttirq_raw_csm;
  logic w_cfd_ttirq_raw_gap;
  logic w_cfd_ttirq_raw_tmi;
  logic w_cfd_ttirq_raw_swe;
  logic w_cfd_ttirq_raw_gtw;
  logic w_cfd_ttirq_raw_dis;
  logic w_cfd_ttirq_raw_gte;
  logic w_cfd_ttirq_raw_txu;
  logic w_cfd_ttirq_raw_txo;
  logic w_cfd_ttirq_raw_cel;
  logic w_cfd_ttirq_raw_iwt;
  logic w_cfd_ttirq_raw_wtr;
  logic w_cfd_ttirq_raw_apw;
  logic w_cfd_ttirq_raw_cfe;
  logic w_cfd_ttirq_en_sbc;
  logic w_cfd_ttirq_en_ssm;
  logic w_cfd_ttirq_en_csm;
  logic w_cfd_ttirq_en_gap;
  logic w_cfd_ttirq_en_tmi;
  logic w_cfd_ttirq_en_swe;
  logic w_cfd_ttirq_en_gtw;
  logic w_cfd_ttirq_en_dis;
  logic w_cfd_ttirq_en_gte;
  logic w_cfd_ttirq_en_txu;
  logic w_cfd_ttirq_en_txo;
  logic w_cfd_ttirq_en_cel;
  logic w_cfd_ttirq_en_iwt;
  logic w_cfd_ttirq_en_wtr;
  logic w_cfd_ttirq_en_apw;
  logic w_cfd_ttirq_en_cfe;
  logic w_cfd_ttirq_inj_sbc;
  logic w_cfd_ttirq_inj_ssm;
  logic w_cfd_ttirq_inj_csm;
  logic w_cfd_ttirq_inj_gap;
  logic w_cfd_ttirq_inj_tmi;
  logic w_cfd_ttirq_inj_swe;
  logic w_cfd_ttirq_inj_gtw;
  logic w_cfd_ttirq_inj_dis;
  logic w_cfd_ttirq_inj_gte;
  logic w_cfd_ttirq_inj_txu;
  logic w_cfd_ttirq_inj_txo;
  logic w_cfd_ttirq_inj_cel;
  logic w_cfd_ttirq_inj_iwt;
  logic w_cfd_ttirq_inj_wtr;
  logic w_cfd_ttirq_inj_apw;
  logic w_cfd_ttirq_inj_cfe;
  logic w_cfd_tirq_raw_tdc_to;
  logic w_cfd_tirq_en_tdc_to_line;
  logic w_cfd_tirq_en_tdc_to;
  logic w_cfd_tirq_inj_tdc_to;
  logic [15:0] w_cfd_saf_ctrl_unlock_key;
  logic w_cfd_saf_ctrl_san_chk_en;
  logic w_cfd_saf_ctrl_auto_off;
  logic w_cfd_saf_ctrl_dup_chk_en;
  logic w_cfd_saf_ctrl_dma_chk_en;
  logic w_cfd_saf_ctrl_trg_chk_en;
  logic w_cfd_saf_ctrl_txc_chk_en;
  logic w_cfd_saf_ctrl_fsm_chk_en;
  logic w_cfd_saf_ctrl_ram_chk_en;
  logic w_cfd_saf_ctrl_e2e_chk_en;
  logic w_cfd_saf_ctrl_cnt_chk_en;
  logic w_cfd_saf_ctrl_clk_chk_en;
  logic w_cfd_saf_ctrl_par_chk_en;
  logic w_cfd_saf_ctrl_lock_en;
  logic w_cfd_saf_sts_san_err;
  logic w_cfd_saf_sts_dup_cmp;
  logic w_cfd_saf_sts_dma_wdt;
  logic w_cfd_saf_sts_trg_par;
  logic w_cfd_saf_sts_txc_par;
  logic w_cfd_saf_sts_lk_viol;
  logic w_cfd_saf_sts_e2e_err;
  logic w_cfd_saf_sts_st_cmp;
  logic w_cfd_saf_sts_cnt_cmp;
  logic w_cfd_saf_sts_clk_err;
  logic w_cfd_saf_sts_reg_par;
  logic w_cfd_saf_sts_ram_wdt;
  logic w_cfd_saf_sts_ram_unc;
  logic w_cfd_saf_sts_ram_cor;
  logic w_cfd_saf_inj_inj_san_err;
  logic w_cfd_saf_inj_inj_dup_cmp;
  logic w_cfd_saf_inj_inj_dma_wdt;
  logic w_cfd_saf_inj_inj_trg_par;
  logic w_cfd_saf_inj_inj_txc_par;
  logic w_cfd_saf_inj_inj_lk_viol;
  logic w_cfd_saf_inj_inj_e2e_err;
  logic w_cfd_saf_inj_inj_st_cmp;
  logic w_cfd_saf_inj_inj_cnt_cmp;
  logic w_cfd_saf_inj_inj_clk_err;
  logic w_cfd_saf_inj_inj_reg_par;
  logic w_cfd_saf_inj_inj_ram_wdt;
  logic w_cfd_saf_inj_inj_ram_unc;
  logic w_cfd_saf_inj_inj_ram_cor;
  logic w_cfd_saf_rct_r_san_err;
  logic w_cfd_saf_rct_r_dup_cmp;
  logic w_cfd_saf_rct_r_dma_wdt;
  logic w_cfd_saf_rct_r_trg_par;
  logic w_cfd_saf_rct_r_txc_par;
  logic w_cfd_saf_rct_r_lk_viol;
  logic w_cfd_saf_rct_r_e2e_err;
  logic w_cfd_saf_rct_r_st_cmp;
  logic w_cfd_saf_rct_r_cnt_cmp;
  logic w_cfd_saf_rct_r_clk_err;
  logic w_cfd_saf_rct_r_reg_par;
  logic w_cfd_saf_rct_r_ram_wdt;
  logic w_cfd_saf_rct_r_ram_unc;
  logic w_cfd_saf_rct_r_ram_cor;
  logic [1:0] w_tt_master_st_can;
  logic [6:0] w_cfd_tt_cfg_refo;
  logic w_pnf_done_bus;
  logic [LPARA_CANFD_CMD_DONE_W-1:0] w_cmd_done_bus;
  logic w_clk_stop_req_can;
  logic w_init_set_stop_bus;
  logic [LPARA_CANFD_FAULT_W-1:0] w_fault_event_can_bus;
  logic w_rx_overflow_bus;
  logic [LPARA_CANFD_RXB_W-1:0] w_rxb_set_can;
  logic w_evt_err_arb;
  logic w_evt_err_dat;
  logic w_evt_err_wrn;
  logic w_evt_err_psv;
  logic w_evt_bus_off;
  logic w_rxb_nd_srst_clr_bus;
  logic [2:0] w_tt_cmd_done_can;
  logic w_tt_active_can;
  logic w_tt_in_gap_can;
  logic w_init_set_clk;
  logic w_wake_ack_done;
  logic w_sleep_req_done;
  logic w_cfd_ctrl_init_stp_en;
  logic w_cfd_ctrl_init_bo_en;
  logic w_cfd_pn_cfg_pnf_upd;
  logic w_cfg_fix;
  logic w_wake_bus_event;
  logic w_wake_trcv_event;
  logic [15:0] w_faddr_fault_addr;

  // The wake-up flags of cfd_wksrc are write-one-to-clear: the CSR gets a write only when the level
  // of the power controller changes (a set at the event, a clear at the wake acknowledge), so that
  // a clear by software is not overwritten by the held level
  assign w_wksrc_lvl_bus = {w_sts_bus[127], w_sts_bus[128], w_sts_bus[129], w_sts_bus[130]};
  assign w_wksrc_we_bus = w_wksrc_lvl_bus ^ reg_wksrc_lvl_d_bus;

  // Previous level of the wake-up flags.
  always_ff @(posedge i_clk_bus, negedge w_rst_n_bus) begin : p_ff_wksrc_lvl
    if (!w_rst_n_bus)
      reg_wksrc_lvl_d_bus <= 4'd0;
    else
      reg_wksrc_lvl_d_bus <= w_wksrc_lvl_bus;
  end

  // Any Tx request bit: registered in the BUS domain, synchronized to the CAN domain for the
  // power controller, which refuses a sleep request while a request is pending (10.15.3)
  always_ff @(posedge i_clk_bus, negedge w_rst_n_bus) begin : p_ff_txreq_pend
    if (!w_rst_n_bus)
      reg_txreq_pend_bus <= 1'b0;
    else
      reg_txreq_pend_bus <= w_txh_req_pend_bus;
  end

  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_txreq (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (w_rst_n_can),
    .i_data      (reg_txreq_pend_bus),
    .o_data      (w_txreq_pend_can)
  );

  // Generates independently synchronized CAN and BUS resets, withholds CDC readiness until bot
  m_canfd_rst #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_rst (
    .i_clk_can            (i_clk_can),
    .i_rst_n_can          (i_rst_n_can),
    .o_rst_n_can          (w_rst_n_can),
    .o_ready_can          (w_ready_can),
    .i_clk_bus            (i_clk_bus),
    .i_rst_n_bus          (i_rst_n_bus),
    .o_rst_n_bus          (w_rst_n_bus),
    .o_ready_bus          (w_ready_bus),
    .i_srst_req_bus       (w_cfd_srst_soft_rst),
    .i_rx_fifo_empty_bus  (w_rx_fifo_empty_bus & w_rxh_idle_bus),
    .i_tx_hsk_idle_bus    (w_idle_bus),
    .o_soft_rst_busy_bus  (w_soft_rst_busy_bus),
    .o_soft_rst_pulse_bus (w_soft_rst_pulse_bus),
    .o_soft_rst_done_bus  (w_soft_rst_done_bus)
  );

  // Applies INIT/CCE and safety-lock protection to configuration fields while preserving runti
  m_canfd_wprot u_wprot (
    .i_clk_bus                   (i_clk_bus),
    .i_rst_n_bus                 (w_rst_n_bus),
    .i_apb_psel                  (i_apb_psel),
    .i_apb_penable               (i_apb_penable),
    .i_apb_pwrite                (i_apb_pwrite),
    .i_apb_paddr                 (i_apb_paddr),
    .i_apb_pwdata                (i_apb_pwdata),
    .i_apb_pstrb                 (i_apb_pstrb),
    .i_apb_pprot                 (i_apb_pprot),
    .i_cfg_word_ctrl_current     ({11'd0, w_cfd_ctrl_init_stp_en, w_cfd_ctrl_init_bo_en, 2'd0, w_cfd_ctrl_ovl_en, w_cfd_ctrl_tx_pause, w_cfd_ctrl_bus_sel, w_cfd_ctrl_sleep_req, w_cfd_ctrl_efbi, w_cfd_ctrl_tdc_ena, w_cfd_ctrl_dar, w_cfd_ctrl_pxd, w_cfd_ctrl_niso, w_cfd_ctrl_brse, w_cfd_ctrl_fdoe, w_cfd_ctrl_lbk_ext, w_cfd_ctrl_lbk_int, w_cfd_ctrl_rest, w_cfd_ctrl_mon, w_cfd_ctrl_cce, w_cfd_ctrl_init}),
    .i_cfg_word_wake_current     ({4'd0, w_cfd_wake_trcv_dly, w_cfd_wake_wup_len, w_cfd_wake_trcv_auto, w_cfd_wake_trcv_on, w_cfd_wake_wake_bus, w_cfd_wake_wake_ack}),
    .i_cfg_word_tt_wd_current    ({23'd0, w_cfd_tt_wd_kick, w_cfd_tt_wd_appwd_lim}),
    .i_cfg_word_ttclk_current    ({28'd0, w_cfd_tt_clk_sgt, w_cfd_tt_clk_ecs, w_cfd_tt_clk_sws}),
    .i_cfg_word_tt_gap_current   ({28'd0, w_cfd_tt_gap_epe, w_cfd_tt_gap_tmg, w_cfd_tt_gap_fgp, w_cfd_tt_gap_nig}),
    .i_cfg_word_saf_ctrl_current ({w_cfd_saf_ctrl_unlock_key, 3'd0, w_cfd_saf_ctrl_san_chk_en, w_cfd_saf_ctrl_auto_off, w_cfd_saf_ctrl_dup_chk_en, w_cfd_saf_ctrl_dma_chk_en, w_cfd_saf_ctrl_trg_chk_en, w_cfd_saf_ctrl_txc_chk_en, w_cfd_saf_ctrl_fsm_chk_en, w_cfd_saf_ctrl_ram_chk_en, w_cfd_saf_ctrl_e2e_chk_en, w_cfd_saf_ctrl_cnt_chk_en, w_cfd_saf_ctrl_clk_chk_en, w_cfd_saf_ctrl_par_chk_en, w_cfd_saf_ctrl_lock_en}),
    .i_init                      (w_cfd_ctrl_init),
    .i_cce                       (w_cfd_ctrl_cce),
    .i_init_seen_bus             (w_init_seen_bus),
    .i_lock_en                   (w_saf_lock_en),
    .i_key_valid                 (w_saf_key_valid),
    .o_apb_psel                  (w_apb_psel),
    .o_apb_penable               (w_apb_penable),
    .o_apb_pwrite                (w_apb_pwrite),
    .o_apb_paddr                 (w_apb_paddr),
    .o_apb_pwdata                (w_apb_pwdata),
    .o_apb_pstrb                 (w_apb_pstrb),
    .o_apb_pprot                 (w_apb_pprot),
    .o_lock_violation            (w_lock_violation),
    .o_wr_blocked                (w_wr_blocked_apb),
    .i_init_hold_bus             (i_clk_stop_req)
  );

  // BUG-611: with INIT = 1 the acknowledge is shown only when the write window can open, so
  // software that polls cfd_sts.init_ack never sees the older 1 of the bus integration
  assign w_init_ack_bus = w_sts_bus[12] & (w_init_seen_bus | ~w_cfd_ctrl_init);

  // CAN/BUS clock-domain crossing hub
  m_canfd_cdc #(
    .PARA_CANFD_DATA_MAX (PARA_CANFD_DATA_MAX),
    .PARA_CANFD_RXHOLD_DEPTH (PARA_CANFD_RXHOLD_DEPTH),
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE),
    .PARA_CANFD_TXBUF_MAX (PARA_CANFD_TXBUF_MAX),
    .PARA_CANFD_TRIG_NUM (PARA_CANFD_TRIG_NUM),
    .PARA_CANFD_CFG_W (LPARA_CANFD_CFG_W),
    .PARA_CANFD_STS_W (LPARA_CANFD_STS_W),
    .PARA_CANFD_PNF_W (LPARA_CANFD_PNF_W),
    .PARA_CANFD_CMD_W (LPARA_CANFD_CMD_W),
    .PARA_CANFD_SAF_E2E_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[7]}),
    .PARA_CANFD_TT_EN (PARA_CANFD_TT_EN)
  ) u_cdc (
    .i_clk_can                     (i_clk_can),
    .i_rst_n_can                   (w_rst_n_can),
    .i_cdc_ready_can               (w_ready_can),
    .i_clk_bus                     (i_clk_bus),
    .i_rst_n_bus                   (w_rst_n_bus),
    .i_cdc_ready_bus               (w_ready_bus),
    .i_init_bus                    (w_cfd_ctrl_init),
    .i_init_force_bus              (reg_init_force_bus),
    .i_frame_busy_can              (w_frame_busy),
    .i_timing_ok_can               (w_timing_cfg_valid),
    .o_timing_rej_bus              (w_timing_rej_bus),
    .i_cfg_bus                     ({w_cfd_tt_cfg_refo, w_cfd_tt_gap_tmg, w_cfd_tt_gap_epe, w_cfd_trig_cfg_num, w_cfd_trig_cfg_start, w_cfd_tt_cfg_ccm, w_cfd_ts_cfg_ts_sel, w_cfd_ts_cfg_ts_pres, w_cfd_tt_clk_sws, w_cfd_tt_tmark_tmark, w_cfd_tt_tmark_tm_src, w_cfd_tt_wd_appwd_lim, w_cfd_tt_mtx_ett, w_cfd_tt_mtx_rdlc, w_cfd_tt_mtx_tew, w_cfd_tt_turd_ldsdl, w_cfd_tt_turd_denom, w_cfd_tt_turn_numcfg, w_cfd_tt_ref_ref_id, w_cfd_tt_ref_ref_xtd, w_cfd_tt_cfg_tm_prio, w_cfd_tt_cfg_tm_en, w_cfd_tt_cfg_tt_mode, w_cfd_wake_wup_len, w_cfd_wake_trcv_dly, w_cfd_wake_trcv_auto, w_cfd_wake_trcv_on, w_cfd_wake_wake_bus, w_cfd_pn_cfg_pn_on, w_cfd_bo_cfg_bo_cnt, w_cfd_ctrl_bus_sel, w_cfd_tdc_tdco, w_cfd_tdc_tdcf, w_cfd_nbt_nprop, w_cfd_nbt_nphs2, w_cfd_nbt_nphs1, w_cfd_nbt_nbrp, w_cfd_nbt2_nsjw, w_cfd_nbt2_dsjw, w_cfd_dom_cfg_dom_lim, w_cfd_dbt_dprop, w_cfd_dbt_dphs2, w_cfd_dbt_dphs1, w_cfd_dbt_dbrp, w_cfd_ctrl_tdc_ena, w_cfd_ctrl_rest, w_cfd_ctrl_pxd, w_cfd_ctrl_ovl_en, w_cfd_ctrl_niso, w_cfd_ctrl_mon, w_cfd_ctrl_lbk_int, w_cfd_ctrl_lbk_ext, w_cfd_ctrl_fdoe, w_cfd_ctrl_efbi, w_cfd_ctrl_dar, w_cfd_ctrl_brse}),
    .o_init_can                    (w_init_can),
    .o_init_seen_bus               (w_init_seen_bus),
    .o_cfg_can                     (w_cfg_can),
    .i_rx_frame_valid_can          (w_rx_frame_valid_can),
    .i_rx_frame_can                (w_rx_frame_can),
    .o_rx_full_can                 (w_rx_full_can),
    .i_rx_frame_pop_bus            (w_rx_frame_pop),
    .o_rx_frame_valid_bus          (w_rx_frame_valid_bus),
    .o_rx_fifo_empty_bus           (w_rx_fifo_empty_bus),
    .o_rx_frame_bus                (w_rx_frame_bus),
    .o_rx_sig_bus                  (w_rx_sig_bus),
    .o_tx_e2e_event_can            (w_cdc_e2e_event_can),
    .i_tx_frame_valid_bus          (w_tx_frame_valid_bus),
    .o_tx_frame_ready_bus          (w_tx_frame_ready_bus),
    .i_tx_frame_bus                (w_tx_frame_bus),
    .i_tx_trigger_tag_valid_bus    (w_tx_trigger_tag_valid_bus),
    .i_tx_trigger_buf_bus          (w_tx_trigger_buf_bus),
    .i_tx_trigger_window_seq_bus   (w_tx_trigger_window_seq_bus),
    .o_tx_frame_valid_can          (w_tx_frame_valid_can),
    .i_tx_frame_ready_can          (w_tx_frame_ready_can),
    .o_tx_frame_can                (w_tx_frame_can),
    .o_tx_trigger_tag_valid_can    (w_tx_trigger_tag_valid_can),
    .o_tx_trigger_buf_can          (w_tx_trigger_buf_can),
    .o_tx_trigger_window_seq_can   (w_tx_trigger_window_seq_can),
    .i_tx_result_valid_can         (w_tx_result_valid),
    .o_tx_result_ready_can         (w_tx_result_ready_can),
    .i_tx_result_timestamp_can     (w_tx_result_timestamp),
    .i_tx_result_success_can       (w_tx_result_success),
    .i_tx_result_cancel_can        (w_tx_result_cancel),
    .i_tx_result_err_can           (w_tx_result_err),
    .i_tx_result_arb_lost_can      (w_tx_result_arb_lost),
    .i_tx_result_trigger_valid_can (w_tx_result_trigger_valid),
    .i_tx_result_trigger_buf_can   (w_tx_result_trigger_buf),
    .i_tx_res_trig_started_can     (w_tx_result_trigger_started),
    .i_tx_res_trig_expired_can     (w_tx_result_trigger_expired),
    .o_tx_result_valid_bus         (w_tx_result_valid_bus),
    .i_tx_result_ready_bus         (w_tx_result_ready_bus),
    .o_tx_result_timestamp_bus     (w_tx_result_timestamp_bus),
    .o_tx_result_success_bus       (w_tx_result_success_bus),
    .o_tx_result_cancel_bus        (w_tx_result_cancel_bus),
    .o_tx_result_err_bus           (w_tx_result_err_bus),
    .o_tx_result_arb_lost_bus      (w_tx_result_arb_lost_bus),
    .o_tx_result_trigger_valid_bus (w_tx_result_trigger_valid_bus),
    .o_tx_result_trigger_buf_bus   (w_tx_result_trigger_buf_bus),
    .o_tx_res_trig_started_bus     (w_tx_res_trig_started_bus),
    .o_tx_res_trig_expired_bus     (w_tx_res_trig_expired_bus),
    .i_sts_valid_can               (1'b1),
    .i_sts_can                     ({w_ts_count, w_tt_master_st_can, w_wake_src_bus, w_wake_src_trcv, w_wake_src_wuf, w_sleep_blocked, w_tt_in_gap_can, w_bus_sel, w_cfg_fix, w_tt_qcs_can, w_tt_qgtp_can, w_tt_stopwatch_can, w_tt_local_time_can, w_tt_global_time_can, w_tt_cycle_time_can, w_tt_sync_state_can, w_tt_cycle_count_can, w_tt_err_level_can, w_tt_fail_can, w_pn_wake_idx, w_dlec, w_lec, w_rec, w_tec, w_wake_pend, w_sleep, w_bus_off, w_err_passive, w_err_warning, w_sts_act, w_sts_init_ack, w_sts_resi, w_sts_rbrs, w_sts_rfdf, w_sts_pxe, w_sts_dom_stk, w_tdcv}),
    .i_sts_ready_bus               (1'b1),
    .o_sts_bus                     (w_sts_bus),
    .i_pnf_valid_bus               (w_cfd_pn_cfg_pnf_upd),
    .i_pnf_bus                     ({w_cfd_pnf_dm1_pnf_dm1, w_cfd_pnf_dm0_pnf_dm0, w_cfd_pnf_d1_pnf_d1, w_cfd_pnf_d0_pnf_d0, w_cfd_pnf_dlc_pnf_dlc, w_cfd_pnf_dlc_pnf_dlc_en, w_cfd_pnf_idm_pnf_idm, w_cfd_pnf_id_pnf_id, w_cfd_pnf_id_pnf_xtd, w_cfd_pnf_id_pnf_on}),
    .o_pnf_valid_can               (w_pnf_valid_can),
    .i_pnf_ready_can               (w_pnf_cfg_ready),
    .o_pnf_can                     (w_pnf_can),
    .i_event_can                   ({1'b0, w_evt_dom_to, 7'd0, w_ts_wrap_event, 1'b0, w_evt_err_dat, w_evt_err_arb, w_evt_bus_off, w_evt_err_psv, w_evt_err_wrn, 16'd0}),
    .o_event_bus                   (w_event_bus),
    .i_tt_irq_event_can            (w_tt_irq_event_can),
    .o_tt_irq_event_bus            (w_tt_irq_event_bus),
    .i_tdc_timeout_event_can       (w_tdc_timeout),
    .o_tdc_timeout_event_bus       (w_tdc_timeout_event_bus),
    .i_cmd_bus                     ({w_cfd_saf_rct_r_san_err, w_cfd_saf_rct_r_dup_cmp, w_cfd_saf_rct_r_dma_wdt, w_cfd_saf_rct_r_trg_par, w_cfd_saf_rct_r_txc_par, w_cfd_saf_rct_r_lk_viol, w_cfd_saf_rct_r_e2e_err, w_cfd_saf_rct_r_st_cmp, w_cfd_saf_rct_r_cnt_cmp, w_cfd_saf_rct_r_clk_err, w_cfd_saf_rct_r_reg_par, w_cfd_saf_rct_r_ram_wdt, w_cfd_saf_rct_r_ram_unc, w_cfd_saf_rct_r_ram_cor, w_cfd_saf_ctrl_auto_off, w_cfd_saf_ctrl_san_chk_en, w_cfd_saf_ctrl_dup_chk_en, w_cfd_saf_ctrl_dma_chk_en, w_cfd_saf_ctrl_trg_chk_en, w_cfd_saf_ctrl_txc_chk_en, w_cfd_saf_ctrl_e2e_chk_en, w_cfd_saf_ctrl_fsm_chk_en, w_cfd_saf_ctrl_cnt_chk_en, w_cfd_saf_ctrl_clk_chk_en, w_cfd_saf_ctrl_lock_en, w_cfd_saf_ctrl_par_chk_en, w_cfd_mram_wdt_wdt_en, w_cfd_saf_ctrl_ram_chk_en, w_cfd_tt_gap_fgp, w_cfd_tt_gap_nig, w_cfd_tt_clk_ecs, w_cfd_tt_wd_kick, w_cfd_ctrl_sleep_req}),
    .o_cmd_can                     (w_cmd_can),
    .i_tt_sgt_cmd_bus              (w_cfd_tt_clk_sgt),
    .i_tt_gpre_bus                 (w_cfd_tt_gpre_gt_pre),
    .o_tt_sgt_cmd_can              (w_tt_sgt_cmd_can),
    .o_tt_gpre_can                 (w_tt_gpre_can),
    .i_tt_ecs_cmd_bus              (w_cfd_tt_clk_ecs),
    .i_tt_numcfg_bus               (w_cfd_tt_turn_numcfg),
    .o_tt_ecs_cmd_can              (w_tt_ecs_cmd_can),
    .o_tt_numcfg_can               (w_tt_numcfg_ecs_can),
    .i_wake_can                    (w_wake_req),
    .o_wake_bus                    (w_wake_bus),
    .i_wake_ack_bus                (w_cfd_wake_wake_ack),
    .o_wake_ack_can                (w_wake_ack_can),
    .i_tt_ram_req_can              (w_tt_ram_req_can),
    .o_tt_ram_req_ready_can        (w_tt_ram_req_ready_can),
    .i_tt_ram_addr_can             (w_tt_ram_addr_can),
    .o_tt_ram_req_bus              (w_tt_ram_req_bus),
    .o_tt_ram_addr_bus             (w_tt_ram_addr_bus),
    .i_tt_ram_ack_bus              (w_tt_ack),
    .i_tt_ram_rdata_bus            (w_tt_rdata),
    .i_tt_ram_err_bus              (w_tt_err),
    .i_tt_ram_err_cor_bus          (w_tt_err_cor),
    .i_tt_ram_err_unc_bus          (w_tt_err_unc),
    .o_tt_ram_rsp_valid_can        (w_tt_ram_rsp_valid_can),
    .i_tt_ram_rsp_ready_can        (w_tt_ram_rsp_ready_can),
    .o_tt_ram_rdata_can            (w_tt_ram_rdata_can),
    .o_tt_ram_err_can              (w_tt_ram_err_can),
    .o_tt_ram_err_cor_can          (w_tt_ram_err_cor_can),
    .o_tt_ram_err_unc_can          (w_tt_ram_err_unc_can),
    .i_tt_trigger_valid_can        (w_tx_trigger_valid_can),
    .o_tt_trigger_ready_can        (w_tt_trigger_ready_can),
    .i_tt_trigger_buf_can          (w_tt_tx_trigger_buf_can),
    .i_tt_trigger_merged_can       (w_tx_trigger_merged_can),
    .i_tt_trigger_window_seq_can   (w_tt_tx_trigger_window_seq_can),
    .o_tt_trigger_valid_bus        (w_tt_trigger_valid_bus),
    .i_tt_trigger_ready_bus        (w_tt_trigger_ready_bus),
    .o_tt_trigger_buf_bus          (w_tt_trigger_buf_bus),
    .o_tt_trigger_merged_bus       (w_tt_trigger_merged_bus),
    .o_tt_trigger_window_seq_bus   (w_tt_trigger_window_seq_bus),
    .i_tt_window_seq_can           (w_tx_window_seq_can),
    .o_tt_window_seq_bus           (w_tt_window_seq_bus),
    .o_tt_window_seq_valid_bus     (w_tt_window_seq_valid_bus),
    .i_ttb_miss_set_can            (w_ttb_miss_set_can),
    .i_ttr_miss_set_can            (w_ttr_miss_set_can),
    .i_tt_miss_ready_bus           (w_miss_ready_bus),
    .o_tt_miss_valid_bus           (w_tt_miss_valid_bus),
    .o_ttb_miss_set_bus            (w_ttb_miss_set_bus),
    .o_ttr_miss_set_bus            (w_ttr_miss_set_bus),
    .o_pnf_done_bus                (w_pnf_done_bus),
    .i_cmd_done_can                ({w_sleep_req_done, w_tt_ecs_clear_can, w_tt_sgt_clear_can,
                                     w_tt_cmd_done_can, w_wake_ack_done}),
    .o_cmd_done_bus                (w_cmd_done_bus),
    .i_clk_stop_req_bus            (i_clk_stop_req),
    .o_clk_stop_req_can            (w_clk_stop_req_can),
    .i_clk_stop_ack_can            (w_clk_stop_ack),
    .o_clk_stop_ack_bus            (w_clk_stop_ack_cdc),
    .i_init_set_stop_can           (w_init_set_clk),
    .o_init_set_stop_bus           (w_init_set_stop_bus),
    .i_fault_event_can             (w_fault_event_can),
    .o_fault_event_can_bus         (w_fault_event_can_bus),
    .o_rx_overflow_bus             (w_rx_overflow_bus),
    .i_rxb_set_bus                 ({w_cfd_rxb_nd1_set, w_cfd_rxb_nd0_set}),
    .o_rxb_set_can                 (w_rxb_set_can)
  );

  // Synchronizer of the CAN receive level (pin or loopback, selected by the power controller): the
  // only place where the receive level crosses
  // into the CAN clock domain. It is outside the lockstep core (SM-15, DEC-169): a synchronizer
  // must not be inside a duplicated block, and
  // the one synchronized level feeds the main core and, delayed, the shadow core.
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE    (PARA_CANFD_CELL_TYPE),
    .PARA_CANFD_SYNC_RST_VAL (32'd1)
  ) u_canfd_sync_bit_rx (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (w_rst_n_can),
    .i_data      (w_can_rx),
    .o_data      (w_rx_sync)
  );

  // Nominal/data bit-time generator, primary sample point, minimum-t
  m_canfd_btl #(
    .PARA_CANFD_FD_EN (PARA_CANFD_FD_EN)
  ) u_btl (
    .i_clk_can             (i_clk_can),
    .i_rst_n_can           (w_rst_n_can),
    .i_rx_sync             (w_rx_sync),
    .i_cfd_nbt_nbrp        (w_cfg_can[69:61]),
    .i_cfd_nbt_nprop       (w_cfg_can[92:84]),
    .i_cfd_nbt_nphs1       (w_cfg_can[76:70]),
    .i_cfd_nbt_nphs2       (w_cfg_can[83:77]),
    .i_cfd_nbt2_nsjw       (w_cfg_can[60:54]),
    .i_cfd_nbt2_dsjw       (w_cfg_can[53:47]),
    .i_cfd_dbt_dbrp        (w_cfg_can[16:12]),
    .i_cfd_dbt_dprop       (w_cfg_can[38:31]),
    .i_cfd_dbt_dphs1       (w_cfg_can[23:17]),
    .i_cfd_dbt_dphs2       (w_cfg_can[30:24]),
    .i_cfd_ctrl_efbi       (w_cfg_can[2]),
    .i_cfd_ctrl_fdoe       (w_cfg_can[3]),
    .i_cfd_ctrl_brse       (w_cfg_can[0]),
    .i_cfg_check           (w_cfg_check),
    .i_bus_integrating     (w_bus_integrating),
    .i_hard_sync_en        (w_hard_sync_en),
    .i_hs_edl              (w_hs_edl),
    .i_tx_dom              (w_tx_dom),
    .i_no_resync           (w_no_resync),
    .i_rate_data_candidate (w_rate_data_candidate),
    .i_rate_nom_candidate  (w_rate_nom_candidate),
    .i_rate_err_nom        (w_rate_err_nom),
    .i_prev_sample_rec     (w_prev_sample_rec),
    .o_sample              (w_sample),
    .o_sample_val          (w_sample_val),
    .o_tx_point            (w_tx_point),
    .o_sync_edge           (w_sync_edge),
    .o_data_phase          (w_data_phase),
    .o_timing_cfg_valid    (w_timing_cfg_valid),
    .o_cfg_fix_event       (w_cfg_fix_event),
    .o_cfg_fix_hold        (w_cfg_fix_hold)
  );

  // Measures the CAN-FD transmitter loop delay, delays eligible Tx-bit points to the secondary
  // BUG-412: with PARA_CANFD_TDC_EN = 0 the delay compensation is absent (REQ-PARAM-001)
  generate
    if (PARA_CANFD_TDC_EN == 32'd1) begin : gen_tdc
      m_canfd_tdc u_tdc (
        .i_clk_can           (i_clk_can),
        .i_rst_n_can         (w_rst_n_can),
        .i_sample            (w_sample),
        .i_rx_sync           (w_rx_sync),
        .i_tx_point          (w_tx_point),
        .i_tx_bit            (w_can_tx_nxt),
        .i_tdc_frame_active  (w_tdc_frame_active),
        .i_tdc_measure_start (w_tdc_measure_start),
        .i_cfd_tdc_tdco      (w_cfg_can[107:100]),
        .i_cfd_tdc_tdcf      (w_cfg_can[99:93]),
        .o_tdc_active        (w_tdc_active),
        .o_tdc_bit_err       (w_tdc_bit_err),
        .o_tdc_err_rx        (w_tdc_err_rx),
        .o_tdc_timeout       (w_tdc_timeout),
        .o_tdcv              (w_tdcv)
      );
    end else begin : gen_no_tdc
      logic w_unused_tdc;

      // Without TDC these signals have no reader.
      assign w_unused_tdc = ^{w_can_tx_nxt,
        w_tdc_frame_active,
        w_tdc_measure_start,
        w_cfg_can[107:93]};

      // Outputs of the absent compensation.
      assign w_tdc_active = '0;
      assign w_tdc_bit_err = '0;
      assign w_tdc_err_rx = 1'b1;
      assign w_tdc_timeout = '0;
      assign w_tdcv = '0;
    end
  endgenerate

  // New Tx starts of the frame engine need the power permission and the TT window (TBD-033)
  // REQ-BTL-005 (DEC-082): the transmitter delay compensation is used only with the common
  // prescaler m = 1 or 2,
  // that is a nominal prescaler code of 0 or 1 (a code above 31 is clamped to m = 32, so it is
  // excluded too)
  // BUG-412
  assign w_tdc_ena_eff = (PARA_CANFD_TDC_EN == 32'd1) & w_cfg_can[11] & (w_cfg_can[69:62] == 8'd0);

  // Tx permission of the frame engine: power state, TT window and transmit pause.
  assign w_bsp_tx_permit = w_tx_permit & w_tt_tx_permit_can & w_txpause_ok;

  // Local retained stop (RV-005, DEC-171): a stop reaction of a fault that starts in the CAN
  // domain forces INIT for the CAN
  // domain at once, without waiting for the event crossing, the hardware load of cfd_ctrl.init and
  // the INIT crossing. It
  // is retained until the BUS-domain INIT (loaded by the same reaction) has reached the CAN
  // domain, so there is no gap and
  // no new software release rule; with the BUS clock stopped the stop is kept until the clock
  // restarts.
  always_ff @(posedge i_clk_can, negedge w_rst_n_can) begin : p_ff_local_stop
    if (!w_rst_n_can) begin
      reg_local_stop <= 1'b0;
    end else begin
      casez ({w_init_set_can, w_init_can})
        2'b1?: reg_local_stop <= 1'b1;
        2'b01: reg_local_stop <= 1'b0;
        default: reg_local_stop <= reg_local_stop;
      endcase
    end
  end

  // INIT of the CAN domain: the crossed register bit or the retained local stop.
  assign w_init_eff_can = w_init_can | reg_local_stop;

  // Transmit pause (cfd_ctrl.tx_pause, DEC-171): quasi-static bit brought to the CAN clock, then
  // the pause counter
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_txpause (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (w_rst_n_can),
    .i_data      (w_cfd_ctrl_tx_pause),
    .o_data      (w_tx_pause_can)
  );

  m_canfd_txpause u_txpause (
    .i_clk_can        (i_clk_can),
    .i_rst_n_can      (w_rst_n_can),
    .i_tx_pause       (w_tx_pause_can),
    .i_evt_tx_success (w_evt_tx_success),
    .i_sample         (w_sample),
    .o_pause_ok       (w_txpause_ok)
  );

  // Sequences CAN frame fields, performs arbitration and frame checks, and connects the BTL, s
  m_canfd_bsp #(
    .PARA_CANFD_FD_EN (PARA_CANFD_FD_EN),
    .PARA_CANFD_NISO_EN (PARA_CANFD_NISO_EN),
    .PARA_CANFD_RTR_EN (PARA_CANFD_RTR_EN),
    .PARA_CANFD_DATA_MAX (PARA_CANFD_DATA_MAX),
    .PARA_CANFD_SAF_FSM_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[6]}),
    .PARA_CANFD_SAF_E2E_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[7]})
  ) u_bsp (
    .i_clk_can                   (i_clk_can),
    .i_rst_n_can                 (w_rst_n_can),
    .i_cdc_ready_can             (w_ready_can),
    .i_cfd_ctrl_init             (w_init_eff_can),
    .i_cfd_ctrl_fdoe             (w_cfg_can[3]),
    .i_cfd_ctrl_brse             (w_cfg_can[0]),
    .i_cfd_ctrl_niso             (w_cfg_can[7]),
    .i_cfd_ctrl_pxd              (w_cfg_can[9]),
    .i_cfd_ctrl_mon              (w_cfg_can[6]),
    .i_pwr_silent                (w_pwr_silent),
    .i_pwr_reinteg               (w_pwr_reinteg),
    .i_cfd_ctrl_rest             (w_cfg_can[10]),
    .i_cfd_ctrl_lbk_int          (w_cfg_can[5]),
    .i_cfd_ctrl_lbk_ext          (w_cfg_can[4]),
    .i_cfd_ctrl_dar              (w_cfg_can[1]),
    .i_cfd_ctrl_tdc_ena          (w_tdc_ena_eff),
    .i_cfd_ctrl_ovl_en           (w_cfg_can[8]),
    .i_cfd_dom_cfg_dom_lim       (w_cfg_can[46:39]),
    .i_tx_permit                 (w_bsp_tx_permit),
    .i_rx_frame_full_can         (w_rx_full_can),
    .i_tx_timestamp_can          (w_tx_timestamp),
    .i_rx_timestamp_can          (w_rx_timestamp),
    .i_tx_result_ready_can       (w_tx_result_ready_can),
    .i_tt_ref_result_ready_can   (w_tt_ref_result_ready_can),
    .i_err_passive               (w_err_passive),
    .i_bus_off                   (w_bus_off),
    .i_sample                    (w_sample),
    .i_sample_val                (w_sample_val),
    .i_rx_sync                   (w_rx_sync),
    .i_sync_edge                 (w_sync_edge),
    .i_tx_point                  (w_tx_point),
    .i_data_phase                (w_data_phase),
    .i_timing_cfg_valid          (w_timing_cfg_valid),
    .i_btl_cfg_fix_event         (w_cfg_fix_event),
    .i_tdc_active                (w_tdc_active),
    .i_tdc_bit_err               (w_tdc_bit_err),
    .i_tdc_err_rx                (w_tdc_err_rx),
    .i_tx_frame_valid_can        (w_tx_frame_valid_can),
    .i_tx_frame_can              (w_tx_frame_can),
    .i_tx_trigger_tag_valid_can  (w_tx_trigger_tag_valid_can),
    .i_tx_trigger_buf_can        (w_tx_trigger_buf_can),
    .i_tx_trigger_window_seq_can (w_tx_trigger_window_seq_can),
    .i_tt_window_seq_can         (w_tx_window_seq_can),
    .o_tx_frame_ready_can        (w_tx_frame_ready_can),
    .i_tt_ref_frame_valid_can    (w_tt_ref_frame_valid_can),
    .i_tt_ref_frame_can          (w_tt_ref_frame_can),
    .o_tt_ref_frame_ready_can    (w_tt_ref_frame_ready_can),
    .o_rx_frame_valid_can        (w_rx_frame_valid_can),
    .o_rx_frame_can              (w_rx_frame_can),
    .o_rx_sof_sample             (w_rx_sof_sample),
    .o_rx_frame_start            (w_rx_frame_start),
    .o_rx_frame_abort            (w_rx_frame_abort),
    .o_rx_id_bit_valid           (w_rx_id_bit_valid),
    .o_rx_id_bit                 (w_rx_id_bit),
    .o_rx_id_bit_idx             (w_rx_id_bit_idx),
    .o_rx_ide_valid              (w_rx_ide_valid),
    .o_rx_ide                    (w_rx_ide),
    .o_rx_rtr_valid              (w_rx_rtr_valid),
    .o_rx_rtr                    (w_rx_rtr),
    .o_rx_fdf_valid              (w_rx_fdf_valid),
    .o_rx_fdf                    (w_rx_fdf),
    .o_rx_dlc_bit_valid          (w_rx_dlc_bit_valid),
    .o_rx_dlc_bit                (w_rx_dlc_bit),
    .o_rx_dlc_bit_idx            (w_rx_dlc_bit_idx),
    .o_rx_data_bit_valid         (w_rx_data_bit_valid),
    .o_rx_data_bit               (w_rx_data_bit),
    .o_rx_data_bit_idx           (w_rx_data_bit_idx),
    .o_rx_crc_delim              (w_rx_crc_delim),
    .o_rx_crc_ok                 (w_rx_crc_ok),
    .o_rx_stuff_ok               (w_rx_stuff_ok),
    .o_can_tx                    (w_can_tx),
    .o_can_tx_nxt               (w_can_tx_nxt),
    .o_frame_active              (w_frame_active),
    .o_frame_busy                (w_frame_busy),
    .o_bus_idle                  (w_bus_idle),
    .o_tx_sof_sample             (w_tx_sof_sample),
    .o_sof_sample_can            (w_sof_sample_can),
    .o_tx_result_valid           (w_tx_result_valid),
    .o_tx_result_success         (w_tx_result_success),
    .o_tx_result_cancel          (w_tx_result_cancel),
    .o_tx_result_err             (w_tx_result_err),
    .o_tx_result_arb_lost        (w_tx_result_arb_lost),
    .o_tx_result_timestamp       (w_tx_result_timestamp),
    .o_tx_result_trigger_valid   (w_tx_result_trigger_valid),
    .o_tx_result_trigger_buf     (w_tx_result_trigger_buf),
    .o_tx_result_trigger_started (w_tx_result_trigger_started),
    .o_tx_result_trigger_expired (w_tx_result_trigger_expired),
    .o_tt_ref_result_valid       (w_tt_ref_result_valid),
    .o_tt_ref_result_success     (w_tt_ref_result_success),
    .o_tt_ref_result_cancel      (w_tt_ref_result_cancel),
    .o_tt_ref_result_err         (w_tt_ref_result_err),
    .o_tt_ref_result_arb_lost    (w_tt_ref_result_arb_lost),
    .o_tt_ref_result_timestamp   (w_unused_tt_ref_result_ts),
    .o_evt_rx_err                (w_evt_rx_err),
    .o_evt_rx_dom_after_flag     (w_evt_rx_dom_after_flag),
    .o_evt_tx_err_count          (w_evt_tx_err_count),
    .o_evt_tx_bit_err_flag       (w_evt_tx_bit_err_flag),
    .o_evt_rx_bit_err_flag       (w_evt_rx_bit_err_flag),
    .o_evt_tx_dom_seq8           (w_evt_tx_dom_seq8),
    .o_evt_rx_dom_seq8           (w_evt_rx_dom_seq8),
    .o_evt_tx_success            (w_evt_tx_success),
    .o_evt_rx_success            (w_evt_rx_success),
    .o_st_cmp_event              (w_st_cmp_event),
    .o_e2e_event_can             (w_bsp_e2e_event_can),
    .o_evt_idle11                (w_evt_idle11),
    .o_err_start                 (w_err_start),
    .o_err_phase_data            (w_err_phase_data),
    .o_err_code                  (w_err_code),
    .o_sts_act                   (w_sts_act),
    .o_sts_init_ack              (w_sts_init_ack),
    .o_sts_rfdf                  (w_sts_rfdf),
    .o_sts_rbrs                  (w_sts_rbrs),
    .o_sts_resi                  (w_sts_resi),
    .o_sts_pxe                   (w_sts_pxe),
    .o_sts_dom_stk               (w_sts_dom_stk),
    .o_evt_crc_err               (w_unused_evt_crc_err),
    .o_evt_stuff_err             (w_unused_evt_stuff_err),
    .o_evt_form_err              (w_unused_evt_form_err),
    .o_evt_ack_err               (w_unused_evt_ack_err),
    .o_evt_pxe                   (w_unused_evt_pxe),
    .o_evt_dom_to                (w_evt_dom_to),
    .o_cfg_check                 (w_cfg_check),
    .o_bus_integrating           (w_bus_integrating),
    .o_hard_sync_en              (w_hard_sync_en),
    .o_hs_edl                    (w_hs_edl),
    .o_tx_dom                    (w_tx_dom),
    .o_no_resync                 (w_no_resync),
    .o_rate_data_candidate       (w_rate_data_candidate),
    .o_rate_nom_candidate        (w_rate_nom_candidate),
    .o_rate_err_nom              (w_rate_err_nom),
    .o_prev_sample_rec           (w_prev_sample_rec),
    .o_tdc_frame_active          (w_tdc_frame_active),
    .o_tdc_measure_start         (w_tdc_measure_start),
    .o_evt_err_arb               (w_evt_err_arb),
    .o_evt_err_dat               (w_evt_err_dat)
  );

  // CAN fault-confinement counters, error-state flags, bus-off recovery counter, and last-erro
  m_canfd_eml #(
    // BUG-407: the build bit includes the SAF_LEVEL preset
    .PARA_CANFD_SAF_CNT_EN ({31'd0, LPARA_CANFD_SAF_BUILD[5]})
  ) u_eml (
    .i_clk_can               (i_clk_can),
    .i_rst_n_can             (w_rst_n_can),
    .i_evt_rx_err            (w_evt_rx_err),
    .i_evt_rx_dom_after_flag (w_evt_rx_dom_after_flag),
    .i_evt_tx_err_count      (w_evt_tx_err_count),
    .i_evt_tx_bit_err_flag   (w_evt_tx_bit_err_flag),
    .i_evt_rx_bit_err_flag   (w_evt_rx_bit_err_flag),
    .i_evt_tx_dom_seq8       (w_evt_tx_dom_seq8),
    .i_evt_rx_dom_seq8       (w_evt_rx_dom_seq8),
    .i_evt_tx_success        (w_evt_tx_success),
    .i_evt_rx_success        (w_evt_rx_success),
    .i_cfd_ctrl_rest         (w_cfg_can[10]),
    .i_bo_cnt                (w_cfg_can[116:109]),
    .i_evt_idle11            (w_evt_idle11),
    .i_err_start             (w_err_start),
    .i_err_phase_data        (w_err_phase_data),
    .i_err_code              (w_err_code),
    .o_tec                   (w_tec),
    .o_rec                   (w_rec),
    .o_err_warning           (w_err_warning),
    .o_err_passive           (w_err_passive),
    .o_bus_off               (w_bus_off),
    .o_recovery_count        (w_unused_recovery_count),
    .o_recovery_done         (w_unused_recovery_done),
    .o_cfg_fix_event         (w_eml_cfg_fix_event),
    .o_lec                   (w_lec),
    .o_dlec                  (w_dlec),
    .o_saf_fault             (w_saf_fault),
    .i_init                  (w_init_eff_can),
    .o_evt_err_wrn           (w_evt_err_wrn),
    .o_evt_err_psv           (w_evt_err_psv),
    .o_evt_bus_off           (w_evt_bus_off)
  );

  // SM-15: lockstep check of the CAN core (a delayed shadow copy of btl, tdc, bsp and eml)
  // BEGIN GENERATED DCLS (verification/env/tools/make_dcls.py)
  generate
    if (LPARA_CANFD_SAF_BUILD[12]) begin : gen_dcls
      m_canfd_dcls #(
        .PARA_CANFD_FD_EN (PARA_CANFD_FD_EN),
        .PARA_CANFD_NISO_EN (PARA_CANFD_NISO_EN),
        .PARA_CANFD_RTR_EN (PARA_CANFD_RTR_EN),
        .PARA_CANFD_DATA_MAX (PARA_CANFD_DATA_MAX),
        .PARA_CANFD_DCLS_HELD (PARA_CANFD_SAF_DUP_HELD_EN),
        .PARA_CANFD_DCLS_DLY (LPARA_CANFD_DCLS_DLY)
      ) u_dcls (
        .i_clk_can           (i_clk_can),
        .i_rst_n_can         (w_rst_n_can),
        .i_x_rx_sync (w_rx_sync),
        .i_x_cfg_can_69_61 (w_cfg_can[69:61]),
        .i_x_cfg_can_92_84 (w_cfg_can[92:84]),
        .i_x_cfg_can_76_70 (w_cfg_can[76:70]),
        .i_x_cfg_can_83_77 (w_cfg_can[83:77]),
        .i_x_cfg_can_60_54 (w_cfg_can[60:54]),
        .i_x_cfg_can_53_47 (w_cfg_can[53:47]),
        .i_x_cfg_can_16_12 (w_cfg_can[16:12]),
        .i_x_cfg_can_38_31 (w_cfg_can[38:31]),
        .i_x_cfg_can_23_17 (w_cfg_can[23:17]),
        .i_x_cfg_can_30_24 (w_cfg_can[30:24]),
        .i_x_cfg_can_2 (w_cfg_can[2]),
        .i_x_cfg_can_3 (w_cfg_can[3]),
        .i_x_cfg_can_0 (w_cfg_can[0]),
        .i_x_cfg_can_107_100 (w_cfg_can[107:100]),
        .i_x_cfg_can_99_93 (w_cfg_can[99:93]),
        .i_x_ready_can (w_ready_can),
        .i_x_init_eff_can (w_init_eff_can),
        .i_x_cfg_can_7 (w_cfg_can[7]),
        .i_x_cfg_can_9 (w_cfg_can[9]),
        .i_x_cfg_can_6 (w_cfg_can[6]),
        .i_x_pwr_silent (w_pwr_silent),
        .i_x_pwr_reinteg (w_pwr_reinteg),
        .i_x_cfg_can_10 (w_cfg_can[10]),
        .i_x_cfg_can_5 (w_cfg_can[5]),
        .i_x_cfg_can_4 (w_cfg_can[4]),
        .i_x_cfg_can_1 (w_cfg_can[1]),
        .i_x_tdc_ena_eff (w_tdc_ena_eff),
        .i_x_cfg_can_8 (w_cfg_can[8]),
        .i_x_cfg_can_46_39 (w_cfg_can[46:39]),
        .i_x_bsp_tx_permit (w_bsp_tx_permit),
        .i_x_rx_full_can (w_rx_full_can),
        .i_x_tx_timestamp (w_tx_timestamp),
        .i_x_rx_timestamp (w_rx_timestamp),
        .i_x_tx_result_ready_can (w_tx_result_ready_can),
        .i_x_tt_ref_result_ready_can (w_tt_ref_result_ready_can),
        .i_x_tx_frame_valid_can (w_tx_frame_valid_can),
        .i_x_tx_frame_can (w_tx_frame_can),
        .i_x_tx_trigger_tag_valid_can (w_tx_trigger_tag_valid_can),
        .i_x_tx_trigger_buf_can (w_tx_trigger_buf_can),
        .i_x_tx_trigger_window_seq_can (w_tx_trigger_window_seq_can),
        .i_x_tx_window_seq_can (w_tx_window_seq_can),
        .i_x_tt_ref_frame_valid_can (w_tt_ref_frame_valid_can),
        .i_x_tt_ref_frame_can (w_tt_ref_frame_can),
        .i_x_cfg_can_116_109 (w_cfg_can[116:109]),
        .i_m_sample (w_sample),
        .i_m_sample_val (w_sample_val),
        .i_m_tx_point (w_tx_point),
        .i_m_sync_edge (w_sync_edge),
        .i_m_data_phase (w_data_phase),
        .i_m_timing_cfg_valid (w_timing_cfg_valid),
        .i_m_cfg_fix_event (w_cfg_fix_event),
        .i_m_cfg_fix_hold (w_cfg_fix_hold),
        .i_m_tdc_active (w_tdc_active),
        .i_m_tdc_bit_err (w_tdc_bit_err),
        .i_m_tdc_err_rx (w_tdc_err_rx),
        .i_m_tdc_timeout (w_tdc_timeout),
        .i_m_tdcv (w_tdcv),
        .i_m_tx_frame_ready_can (w_tx_frame_ready_can),
        .i_m_tt_ref_frame_ready_can (w_tt_ref_frame_ready_can),
        .i_m_rx_frame_valid_can (w_rx_frame_valid_can),
        .i_m_rx_frame_can (w_rx_frame_can),
        .i_m_rx_sof_sample (w_rx_sof_sample),
        .i_m_rx_frame_start (w_rx_frame_start),
        .i_m_rx_frame_abort (w_rx_frame_abort),
        .i_m_rx_id_bit_valid (w_rx_id_bit_valid),
        .i_m_rx_id_bit (w_rx_id_bit),
        .i_m_rx_id_bit_idx (w_rx_id_bit_idx),
        .i_m_rx_ide_valid (w_rx_ide_valid),
        .i_m_rx_ide (w_rx_ide),
        .i_m_rx_rtr_valid (w_rx_rtr_valid),
        .i_m_rx_rtr (w_rx_rtr),
        .i_m_rx_fdf_valid (w_rx_fdf_valid),
        .i_m_rx_fdf (w_rx_fdf),
        .i_m_rx_dlc_bit_valid (w_rx_dlc_bit_valid),
        .i_m_rx_dlc_bit (w_rx_dlc_bit),
        .i_m_rx_dlc_bit_idx (w_rx_dlc_bit_idx),
        .i_m_rx_data_bit_valid (w_rx_data_bit_valid),
        .i_m_rx_data_bit (w_rx_data_bit),
        .i_m_rx_data_bit_idx (w_rx_data_bit_idx),
        .i_m_rx_crc_delim (w_rx_crc_delim),
        .i_m_rx_crc_ok (w_rx_crc_ok),
        .i_m_rx_stuff_ok (w_rx_stuff_ok),
        .i_m_can_tx (w_can_tx),
        .i_m_can_tx_nxt (w_can_tx_nxt),
        .i_m_frame_active (w_frame_active),
        .i_m_frame_busy (w_frame_busy),
        .i_m_bus_idle (w_bus_idle),
        .i_m_tx_sof_sample (w_tx_sof_sample),
        .i_m_sof_sample_can (w_sof_sample_can),
        .i_m_tx_result_valid (w_tx_result_valid),
        .i_m_tx_result_success (w_tx_result_success),
        .i_m_tx_result_cancel (w_tx_result_cancel),
        .i_m_tx_result_err (w_tx_result_err),
        .i_m_tx_result_arb_lost (w_tx_result_arb_lost),
        .i_m_tx_result_timestamp (w_tx_result_timestamp),
        .i_m_tx_result_trigger_valid (w_tx_result_trigger_valid),
        .i_m_tx_result_trigger_buf (w_tx_result_trigger_buf),
        .i_m_tx_result_trigger_started (w_tx_result_trigger_started),
        .i_m_tx_result_trigger_expired (w_tx_result_trigger_expired),
        .i_m_tt_ref_result_valid (w_tt_ref_result_valid),
        .i_m_tt_ref_result_success (w_tt_ref_result_success),
        .i_m_tt_ref_result_cancel (w_tt_ref_result_cancel),
        .i_m_tt_ref_result_err (w_tt_ref_result_err),
        .i_m_tt_ref_result_arb_lost (w_tt_ref_result_arb_lost),
        .i_m_evt_rx_err (w_evt_rx_err),
        .i_m_evt_rx_dom_after_flag (w_evt_rx_dom_after_flag),
        .i_m_evt_tx_err_count (w_evt_tx_err_count),
        .i_m_evt_tx_bit_err_flag (w_evt_tx_bit_err_flag),
        .i_m_evt_rx_bit_err_flag (w_evt_rx_bit_err_flag),
        .i_m_evt_tx_dom_seq8 (w_evt_tx_dom_seq8),
        .i_m_evt_rx_dom_seq8 (w_evt_rx_dom_seq8),
        .i_m_evt_tx_success (w_evt_tx_success),
        .i_m_evt_rx_success (w_evt_rx_success),
        .i_m_evt_idle11 (w_evt_idle11),
        .i_m_err_start (w_err_start),
        .i_m_err_phase_data (w_err_phase_data),
        .i_m_err_code (w_err_code),
        .i_m_sts_act (w_sts_act),
        .i_m_sts_init_ack (w_sts_init_ack),
        .i_m_sts_rfdf (w_sts_rfdf),
        .i_m_sts_rbrs (w_sts_rbrs),
        .i_m_sts_resi (w_sts_resi),
        .i_m_sts_pxe (w_sts_pxe),
        .i_m_sts_dom_stk (w_sts_dom_stk),
        .i_m_evt_dom_to (w_evt_dom_to),
        .i_m_cfg_check (w_cfg_check),
        .i_m_bus_integrating (w_bus_integrating),
        .i_m_hard_sync_en (w_hard_sync_en),
        .i_m_hs_edl (w_hs_edl),
        .i_m_tx_dom (w_tx_dom),
        .i_m_no_resync (w_no_resync),
        .i_m_rate_data_candidate (w_rate_data_candidate),
        .i_m_rate_nom_candidate (w_rate_nom_candidate),
        .i_m_rate_err_nom (w_rate_err_nom),
        .i_m_prev_sample_rec (w_prev_sample_rec),
        .i_m_tdc_frame_active (w_tdc_frame_active),
        .i_m_tdc_measure_start (w_tdc_measure_start),
        .i_m_evt_err_arb (w_evt_err_arb),
        .i_m_evt_err_dat (w_evt_err_dat),
        .i_m_tec (w_tec),
        .i_m_rec (w_rec),
        .i_m_err_warning (w_err_warning),
        .i_m_err_passive (w_err_passive),
        .i_m_bus_off (w_bus_off),
        .i_m_eml_cfg_fix_event (w_eml_cfg_fix_event),
        .i_m_lec (w_lec),
        .i_m_dlec (w_dlec),
        .i_m_evt_err_wrn (w_evt_err_wrn),
        .i_m_evt_err_psv (w_evt_err_psv),
        .i_m_evt_bus_off (w_evt_bus_off),
        .o_dcls_event_can    (w_dcls_event_can)
      );
    end else begin : gen_no_dcls
      // Without SM-15 there is no lockstep fault.
      assign w_dcls_event_can = 1'b0;
    end
  endgenerate
  // END GENERATED DCLS

  // Filters completed Rx frames, writes selected frames to external Message RAM, and updates t
  m_canfd_rxh #(
    .PARA_CANFD_DATA_MAX (PARA_CANFD_DATA_MAX),
    .PARA_CANFD_RXFIFO_NUM (PARA_CANFD_RXFIFO_NUM),
    .PARA_CANFD_RXF_MAX (PARA_CANFD_RXF_MAX),
    .PARA_CANFD_RXBUF_MAX (PARA_CANFD_RXBUF_MAX),
    .PARA_CANFD_MRAM_AW (PARA_CANFD_MRAM_AW),
    .PARA_CANFD_RTR_EN (PARA_CANFD_RTR_EN),
    .PARA_CANFD_TS_EN (PARA_CANFD_TS_EN),
    .PARA_CANFD_TS_W (PARA_CANFD_TS_W),
    .PARA_CANFD_SAF_E2E_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[7]})
  ) u_rxh (
    .i_clk_bus                (i_clk_bus),
    .i_rst_n_bus              (w_rst_n_bus),
    .i_cdc_ready_bus          (w_ready_bus),
    .i_srst_req_bus           (w_soft_rst_pulse_bus),
    .i_rx_frame_valid_bus     (w_rx_frame_valid_bus),
    .i_rx_frame_word0         (w_rx_frame_bus[31:0]),
    .i_rx_frame_flags_dlc     (w_rx_frame_bus[53:48]),
    .i_rx_frame_timestamp     (w_rx_frame_bus[95:64]),
    .i_rx_frame_payload       (w_rx_frame_bus[LPARA_CANFD_FRAME_W-1:128]),
    .i_rx_frame_sig           (w_rx_sig_bus),
    .o_rx_frame_pop           (w_rx_frame_pop),
    .o_e2e_event_bus          (w_rxh_e2e_event_bus),
    .o_idle_bus               (w_rxh_idle_bus),
    .i_cfd_gfc_anfs           (w_cfd_gfc_anfs),
    .i_cfd_gfc_anfe           (w_cfd_gfc_anfe),
    .i_cfd_gfc_rrfs           (w_cfd_gfc_rrfs),
    .i_cfd_gfc_rrfe           (w_cfd_gfc_rrfe),
    .i_cfd_xidam_xidam        (w_cfd_xidam_xidam),
    .i_cfd_sf_cfg_sf_start    (w_cfd_sf_cfg_sf_start),
    .i_cfd_sf_cfg_sf_num      (w_cfd_sf_cfg_sf_num),
    .i_cfd_ef_cfg_ef_start    (w_cfd_ef_cfg_ef_start),
    .i_cfd_ef_cfg_ef_num      (w_cfd_ef_cfg_ef_num),
    .i_cfd_rxf0_cfg_start     (w_cfd_rxf0_cfg_start),
    .i_cfd_rxf0_cfg_num       (w_cfd_rxf0_cfg_num),
    .i_cfd_rxf0_cfg_wm        (w_cfd_rxf0_cfg_wm),
    .i_cfd_rxf0_cfg_ovw       (w_cfd_rxf0_cfg_ovw),
    .i_cfd_rxf1_cfg_start     (w_cfd_rxf1_cfg_start),
    .i_cfd_rxf1_cfg_num       (w_cfd_rxf1_cfg_num),
    .i_cfd_rxf1_cfg_wm        (w_cfd_rxf1_cfg_wm),
    .i_cfd_rxf1_cfg_ovw       (w_cfd_rxf1_cfg_ovw),
    .i_cfd_rxb_cfg_start      (w_cfd_rxb_cfg_start),
    .i_cfd_rxb_cfg_num        (w_cfd_rxb_cfg_num),
    .i_cfd_esz_rxf0_dsz       (w_cfd_esz_rxf0_dsz),
    .i_cfd_esz_rxf1_dsz       (w_cfd_esz_rxf1_dsz),
    .i_cfd_esz_rxb_dsz        (w_cfd_esz_rxb_dsz),
    .i_cfd_rxf0_ack_ack_idx   (w_cfd_rxf0_ack_ack_idx),
    .i_cfd_rxf0_ack_ack_go    (w_cfd_rxf0_ack_ack_go),
    .i_cfd_rxf1_ack_ack_idx   (w_cfd_rxf1_ack_ack_idx),
    .i_cfd_rxf1_ack_ack_go    (w_cfd_rxf1_ack_ack_go),
    .o_cfd_rxf0_ack_clear     (w_cfd_rxf0_ack_clear),
    .o_cfd_rxf1_ack_clear     (w_cfd_rxf1_ack_clear),
    .o_cfd_rxf0_sts_gidx      (w_cfd_rxf0_sts_gidx),
    .o_cfd_rxf0_sts_pidx      (w_cfd_rxf0_sts_pidx),
    .o_cfd_rxf0_sts_fill      (w_cfd_rxf0_sts_fill),
    .o_cfd_rxf0_sts_full      (w_cfd_rxf0_sts_full),
    .o_cfd_rxf0_sts_lost      (w_cfd_rxf0_sts_lost),
    .o_cfd_rxf1_sts_gidx      (w_cfd_rxf1_sts_gidx),
    .o_cfd_rxf1_sts_pidx      (w_cfd_rxf1_sts_pidx),
    .o_cfd_rxf1_sts_fill      (w_cfd_rxf1_sts_fill),
    .o_cfd_rxf1_sts_full      (w_cfd_rxf1_sts_full),
    .o_cfd_rxf1_sts_lost      (w_cfd_rxf1_sts_lost),
    .i_cfd_irq_raw_rx0_lst    (w_cfd_irq_raw_rx0_lst),
    .i_cfd_irq_raw_rx1_lst    (w_cfd_irq_raw_rx1_lst),
    .o_cfd_irq_rx0_new        (w_cfd_irq_rx0_new),
    .o_cfd_irq_rx0_wm         (w_cfd_irq_rx0_wm),
    .o_cfd_irq_rx0_ful        (w_cfd_irq_rx0_ful),
    .o_cfd_irq_rx0_lst        (w_cfd_irq_rx0_lst),
    .o_cfd_irq_rx1_new        (w_cfd_irq_rx1_new),
    .o_cfd_irq_rx1_wm         (w_cfd_irq_rx1_wm),
    .o_cfd_irq_rx1_ful        (w_cfd_irq_rx1_ful),
    .o_cfd_irq_rx1_lst        (w_cfd_irq_rx1_lst),
    .o_cfd_rxb_nd0_set        (w_cfd_rxb_nd0_set),
    .o_cfd_rxb_nd1_set        (w_cfd_rxb_nd1_set),
    .o_cfd_hpm_sts_hp_vld_hw_we    (w_cfd_hpm_sts_hp_vld_hw_we),
    .o_cfd_hpm_sts_hp_vld_hw_wdata (w_cfd_hpm_sts_hp_vld_hw_wdata),
    .o_rxb_nd_srst_clr_bus    (w_rxb_nd_srst_clr_bus),
    .i_srst_busy_bus          (w_soft_rst_busy_bus),
    .o_rx_drain_ovr_bus       (w_rx_drain_ovr_bus),
    .o_cfd_hpm_sts_hp_fifo    (w_cfd_hpm_sts_hp_fifo),
    .o_cfd_hpm_sts_hp_idx     (w_cfd_hpm_sts_hp_idx),
    .o_cfd_hpm_sts_hp_fidx    (w_cfd_hpm_sts_hp_fidx),
    .o_cfd_irq_hpm            (w_cfd_irq_hpm),
    .o_cfd_rx_ram_flt_event   (w_cfd_rx_ram_flt_event),
    .o_cfd_rx_fault_addr      (w_cfd_rx_fault_addr),
    .o_cfd_rx_sts_flt_busy    (w_cfd_rx_sts_flt_busy),
    .o_cfd_rx_sts_flt_peak    (w_cfd_rx_sts_flt_peak),
    .o_rx_ram_req             (w_rx_ram_req),
    .o_rx_ram_we              (w_rx_ram_we),
    .o_rx_ram_addr            (w_rx_ram_addr),
    .o_rx_ram_wdata           (w_rx_ram_wdata),
    .i_rx_ram_ack             (w_rx_ack),
    .i_rx_ram_rdata           (w_rx_rdata),
    .i_rx_ram_err             (w_rx_err),
    .i_cfd_rxb_nd0_newd       (w_cfd_rxb_nd0_newd),
    .i_cfd_rxb_nd1_newd       (w_cfd_rxb_nd1_newd),
    // BUG-209: the per-bit set (o_cfd_rxb_nd*_set) and the soft-reset clear drive the CSR; the
    // full-word load is not used
    .o_rxb_nd0_hw_we          (w_unused_rxb_nd0_hw_we),
    .o_rxb_nd0_hw_wdata       (w_unused_rxb_nd0_hw_wdata),
    .o_rxb_nd1_hw_we          (w_unused_rxb_nd1_hw_we),
    .o_rxb_nd1_hw_wdata       (w_unused_rxb_nd1_hw_wdata)
  );

  // Services Tx-buffer requests, fetches valid elements from Message RAM, submits frame record
  m_canfd_txh #(
    .PARA_CANFD_DATA_MAX (PARA_CANFD_DATA_MAX),
    .PARA_CANFD_TXBUF_MAX (PARA_CANFD_TXBUF_MAX),
    .PARA_CANFD_TXE_MAX (PARA_CANFD_TXE_MAX),
    .PARA_CANFD_MRAM_AW (PARA_CANFD_MRAM_AW),
    .PARA_CANFD_TXEVT_EN (PARA_CANFD_TXEVT_EN),
    .PARA_CANFD_TRTX_EN (PARA_CANFD_TRTX_EN),
    .PARA_CANFD_RTR_EN (PARA_CANFD_RTR_EN),
    .PARA_CANFD_SAF_TXC_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[8]}),
    .PARA_CANFD_TXH_PIPE_STAGES (PARA_CANFD_TXH_PIPE_STAGES)
  ) u_txh (
    .i_clk_bus                   (i_clk_bus),
    .i_rst_n_bus                 (w_rst_n_bus),
    .i_cdc_ready_bus             (w_ready_bus),
    .i_srst_req_bus              (w_soft_rst_pulse_bus),
    .i_srst_busy_bus             (w_soft_rst_busy_bus),
    .i_cfd_esz_txb_dsz           (w_cfd_esz_txb_dsz),
    .i_cfd_txb_cfg_qmode         (w_cfd_txb_cfg_qmode),
    .i_cfd_txb_cfg_fifo_num      (w_cfd_txb_cfg_fifo_num),
    .i_cfd_txb_cfg_ded_num       (w_cfd_txb_cfg_ded_num),
    .i_cfd_txb_cfg_start         (w_cfd_txb_cfg_start),
    .i_cfd_txe_cfg_mm16          (w_cfd_txe_cfg_mm16),
    .i_cfd_txe_cfg_wm            (w_cfd_txe_cfg_wm),
    .i_cfd_txe_cfg_num           (w_cfd_txe_cfg_num),
    .i_cfd_txe_cfg_start         (w_cfd_txe_cfg_start),
    .i_cfd_txb_req_req           (w_cfd_txb_req_req),
    // BUG-657: a periodic buffer exists only while the TT function is built and active (REQ-TT-009)
    .i_cfd_ttb_per_per           (w_cfd_ttb_per_per &
                                  {32{(PARA_CANFD_TT_EN != 32'd0) & w_cfd_tt_cfg_tt_mode[1]}}),
    .i_cfd_txb_cancel_creq       (w_cfd_txb_cancel_creq),
    .i_cfd_txb_trtx_conf         (w_cfd_txb_trtx_conf),
    .i_cfd_txb_done_done         (w_cfd_txb_done_done),
    .i_cfd_txb_cdone_cdn         (w_cfd_txb_cdone_cdn),
    .i_cfd_txb_fail_fail         (w_cfd_txb_fail_fail),
    .i_cfd_txb_ie_done_ie        (w_cfd_txb_ie_done_ie),
    .i_cfd_txb_cie_canc_ie       (w_cfd_txb_cie_canc_ie),
    .i_cfd_txr_cfg_retry_max     (w_cfd_txr_cfg_retry_max),
    .i_cfd_txp_cfg_exp_en        (w_cfd_txp_cfg_exp_en),
    .i_cfd_txp_cfg_prio_mode     (w_cfd_txp_cfg_prio_mode),
    .i_cfd_ctrl_dar              (w_cfd_ctrl_dar),
    .i_cfd_ctrl_init             (w_cfd_ctrl_init),
    .i_cfd_ctrl_mon              (w_cfd_ctrl_mon),
    .i_cfd_ctrl_rest             (w_cfd_ctrl_rest),
    .i_cfd_sts_bus_off           (w_sts_bus[17]),
    .i_tx_permit                 (w_tx_permit_bus),
    .i_tx_frame_ready_bus        (w_tx_frame_ready_bus),
    .i_tx_result_valid           (w_tx_result_valid_bus),
    .i_tx_result_success         (w_tx_result_success_bus),
    .i_tx_result_cancel          (w_tx_result_cancel_bus),
    .i_tx_result_err             (w_tx_result_err_bus),
    .i_tx_result_arb_lost        (w_tx_result_arb_lost_bus),
    .i_tx_result_timestamp       (w_tx_result_timestamp_bus),
    .i_tx_result_trigger_valid   (w_tx_result_trigger_valid_bus),
    .i_tx_result_trigger_buf     (w_tx_result_trigger_buf_bus),
    .i_tx_result_trigger_started (w_tx_res_trig_started_bus),
    .i_tx_result_trigger_expired (w_tx_res_trig_expired_bus),
    .i_tt_trigger_valid_bus      (w_tt_trigger_valid_bus),
    .o_tt_trigger_ready_bus      (w_tt_trigger_ready_bus),
    .i_tt_trigger_buf_bus        (w_tt_trigger_buf_bus),
    .i_tt_trigger_merged_bus     (w_tt_trigger_merged_bus),
    .i_tt_trigger_window_seq_bus (w_tt_trigger_window_seq_bus),
    .i_tt_window_seq_bus         (w_tt_window_seq_bus),
    .i_tt_window_seq_valid_bus   (w_tt_window_seq_valid_bus),
    .i_txc_chk_en_bus (w_txc_chk_en_bus),
    .o_txc_par_event_bus (w_txc_par_event_bus),
    .i_tt_mode_act_bus           (PARA_CANFD_TT_EN[0] & w_cfd_tt_cfg_tt_mode[1]),
    .i_cfd_txe_ack_ack_go        (w_cfd_txe_ack_ack_go),
    .i_cfd_txe_ack_ack_idx       (w_cfd_txe_ack_ack_idx),
    .i_tx_ram_ack                (w_tx_ack),
    .i_tx_ram_rdata              (w_tx_rdata),
    .i_tx_ram_err                (w_tx_err),
    .o_tx_frame_valid_bus        (w_tx_frame_valid_bus),
    .o_tx_frame_bus              (w_tx_frame_bus),
    .o_tx_result_ready_bus       (w_tx_result_ready_bus),
    .o_idle_bus                  (w_idle_bus),
    .o_tx_trigger_tag_valid_bus  (w_tx_trigger_tag_valid_bus),
    .o_tx_trigger_buf_bus        (w_tx_trigger_buf_bus),
    .o_tx_trigger_window_seq_bus (w_tx_trigger_window_seq_bus),
    .o_tx_ram_req                (w_tx_ram_req),
    .o_tx_ram_we                 (w_tx_ram_we),
    .o_tx_ram_addr               (w_tx_ram_addr),
    .o_tx_ram_wdata              (w_tx_ram_wdata),
    .o_tx_req_pend_bus           (w_txh_req_pend_bus),
    .o_req_hw_we                 (w_req_hw_we),
    .o_req_hw_wdata              (w_req_hw_wdata),
    .o_cancel_hw_we              (w_cancel_hw_we),
    .o_cancel_hw_wdata           (w_cancel_hw_wdata),
    .o_confirm_hw_we             (w_confirm_hw_we),
    .o_confirm_hw_wdata          (w_confirm_hw_wdata),
    // BUG-209/219: the per-bit sets and the soft-reset clear drive the CSR; the full-word loads
    // are not used
    .o_done_hw_we                (w_unused_done_hw_we),
    .o_done_hw_wdata             (w_unused_done_hw_wdata),
    .o_cdone_hw_we               (w_unused_cdone_hw_we),
    .o_cdone_hw_wdata            (w_unused_cdone_hw_wdata),
    .o_fail_hw_we                (w_unused_fail_hw_we),
    .o_fail_hw_wdata             (w_unused_fail_hw_wdata),
    .o_done_hw_set               (w_done_hw_set),
    .o_cdone_hw_set              (w_cdone_hw_set),
    .o_fail_hw_set               (w_fail_hw_set),
    .o_txb_sts_hw_clr            (w_txb_sts_hw_clr),
    .o_cfd_txb_dreq_data_req     (w_cfd_txb_dreq_data_req),
    .o_cfd_txf_sts_full          (w_cfd_txf_sts_full),
    .o_cfd_txf_sts_pidx          (w_cfd_txf_sts_pidx),
    .o_cfd_txf_sts_gidx          (w_cfd_txf_sts_gidx),
    .o_cfd_txf_sts_free          (w_cfd_txf_sts_free),
    .o_cfd_txe_sts_full          (w_cfd_txe_sts_full),
    .o_cfd_txe_sts_pidx          (w_cfd_txe_sts_pidx),
    .o_cfd_txe_sts_gidx          (w_cfd_txe_sts_gidx),
    .o_cfd_txe_sts_fill          (w_cfd_txe_sts_fill),
    .o_txe_ack_hw_we             (w_txe_ack_hw_we),
    .o_txe_ack_hw_wdata          (w_txe_ack_hw_wdata),
    .o_evt_tx_done               (w_evt_tx_done),
    .o_evt_tx_can                (w_evt_tx_can),
    .o_evt_txe_new               (w_evt_txe_new),
    .o_evt_txe_watermark         (w_evt_txe_watermark),
    .o_evt_txe_full              (w_evt_txe_full),
    .o_evt_txe_lost              (w_evt_txe_lost),
    .o_evt_ram_flt               (w_evt_ram_flt),
    .o_tx_fault_addr             (w_tx_fault_addr),
    .o_ttb_miss_set_bus          (w_txh_ttb_miss_set_bus)
  );

  // Arbitrates Rx, Tx and optional TTCAN word requests onto the external single-port Message R
  m_canfd_mram #(
    .PARA_CANFD_MRAM_AW (PARA_CANFD_MRAM_AW),
    .PARA_CANFD_TT_EN (PARA_CANFD_TT_EN),
    // BUG-218: derived build bits (section 8)
    .PARA_CANFD_SAF_WDT_EN ({31'd0, LPARA_CANFD_SAF_BUILD[1]}),
    .PARA_CANFD_SAF_RAM_EN ({31'd0, LPARA_CANFD_SAF_BUILD[0]}),
    .PARA_CANFD_SAF_E2E_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[7]})
  ) u_mram (
    .i_clk_bus          (i_clk_bus),
    .i_rst_n_bus        (w_rst_n_bus),
    .i_rx_req           (w_rx_ram_req),
    .i_rx_we            (w_rx_ram_we),
    .i_rx_addr          (w_rx_ram_addr),
    .i_rx_wdata         (w_rx_ram_wdata),
    .o_rx_ack           (w_rx_ack),
    .o_rx_rdata         (w_rx_rdata),
    .o_rx_err           (w_rx_err),
    .o_rx_err_cor       (w_unused_rx_err_cor),
    .o_rx_err_unc       (w_unused_rx_err_unc),
    .i_tx_req           (w_tx_ram_req),
    .i_tx_we            (w_tx_ram_we),
    .i_tx_addr          (w_tx_ram_addr),
    .i_tx_wdata         (w_tx_ram_wdata),
    .o_tx_ack           (w_tx_ack),
    .o_tx_rdata         (w_tx_rdata),
    .o_tx_err           (w_tx_err),
    .o_tx_err_cor       (w_unused_tx_err_cor),
    .o_tx_err_unc       (w_unused_tx_err_unc),
    .i_tt_req           (w_tt_ram_req_bus),
    .i_tt_we            (1'b0),
    .i_tt_addr          (w_tt_ram_addr_bus),
    .i_tt_wdata         (32'd0),
    .o_tt_ack           (w_tt_ack),
    .o_tt_rdata         (w_tt_rdata),
    .o_tt_err           (w_tt_err),
    .o_tt_err_cor       (w_tt_err_cor),
    .o_tt_err_unc       (w_tt_err_unc),
    .o_mram_req         (o_mram_req),
    .o_mram_we          (o_mram_we),
    .o_mram_addr        (o_mram_addr),
    .o_mram_wdata       (o_mram_wdata),
    .o_mram_be          (o_mram_be),
    .i_mram_ack         (i_mram_ack),
    .i_mram_rdata       (i_mram_rdata),
    .i_mram_err_cor     (i_mram_err_cor),
    .i_mram_err_unc     (i_mram_err_unc),
    .i_wdt_en           (w_cfd_mram_wdt_wdt_en),
    .i_wdt_auto_en      (PARA_CANFD_SAF_AUTO_MASK[1] & ~w_cfd_saf_ctrl_auto_off),
    .i_wdt_limit        (w_cfd_mram_wdt_limit),
    .o_ram_flt_event    (w_ram_flt_event),
    .o_ram_wdt_event    (w_ram_wdt_event),
    .o_ecc_cor_event    (w_ecc_cor_event),
    .o_ecc_unc_event    (w_ecc_unc_event),
    .o_tx_fetch_timeout (w_unused_tx_fetch_timeout),
    .o_e2e_event_bus    (w_mram_e2e_event_bus),
    .o_fault_addr       (w_fault_addr)
  );

  // Implements the CAN-clock timestamp counter and SOF captures plus the BUS-clock timeout cou
  m_canfd_ts #(
    .PARA_CANFD_TS_W (PARA_CANFD_TS_W),
    .PARA_CANFD_TS_EN (PARA_CANFD_TS_EN),
    .PARA_CANFD_TS_EXT_EN (PARA_CANFD_TS_EXT_EN),
    .PARA_CANFD_TOUT_EN (PARA_CANFD_TOUT_EN)
  ) u_ts (
    .i_clk_can       (i_clk_can),
    .i_rst_n_can     (w_rst_n_can),
    .i_ts_en         (PARA_CANFD_TS_EN[0]),
    .i_ts_pres       (w_cfg_can[265:262]),
    .i_ts_sel        (w_cfg_can[267:266]),
    .i_ts_ext        (i_ts_ext),
    .i_rx_sof_sample (w_rx_sof_sample),
    .i_tx_sof_sample (w_tx_sof_sample),
    .o_ts_count      (w_ts_count),
    .o_rx_timestamp  (w_rx_timestamp),
    .o_tx_timestamp  (w_tx_timestamp),
    .o_ts_wrap_event (w_ts_wrap_event),
    .i_clk_bus       (i_clk_bus),
    .i_rst_n_bus     (w_rst_n_bus),
    .i_soft_rst      (w_soft_rst_pulse_bus),
    .i_tout_on       (w_cfd_tout_cfg_tout_on),
    .i_tout_sel      (w_cfd_tout_cfg_tout_sel),
    .i_tout_period   (w_cfd_tout_cfg_tout_per),
    .i_rx0_new       (w_cfd_irq_rx0_new),
    .i_rx1_new       (w_cfd_irq_rx1_new),
    .i_txe_new       (w_evt_txe_new),
    .o_tout_count    (w_tout_count),
    .o_tout_event    (w_tout_event)
  );

  // Generates four held DMA service requests for Rx FIFO 0, Rx FIFO 1, Tx FIFO space and the T
  // BUG-405/412: with PARA_CANFD_DMA_EN = 0 the DMA requests are absent and tied low (REQ-
  // PARAM-001)
  generate
    if (PARA_CANFD_DMA_EN == 32'd1) begin : gen_dma
      m_canfd_dma #(
        .PARA_CANFD_DMA_HS (PARA_CANFD_DMA_HS),
        .PARA_CANFD_SAF_DMA_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[10]}),
        .PARA_CANFD_SAF_SAN_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[13]})
      ) u_dma (
        .i_clk_bus       (i_clk_bus),
        .i_rst_n_bus     (w_rst_n_bus),
        .i_soft_rst      (w_soft_rst_pulse_bus),
        .i_en            ({w_cfd_dma_cfg_txe_dma, w_cfd_dma_cfg_tx_dma, w_cfd_dma_cfg_rx1_dma, w_cfd_dma_cfg_rx0_dma}),
        // service condition of each channel (REQ-IF-008): a message in the Rx FIFO or the Tx event
        // FIFO, a free Tx buffer (TBD-073)
        .i_level         ({(w_cfd_txe_sts_fill != '0), (w_cfd_txf_sts_free != '0), (w_cfd_rxf1_sts_fill != '0), (w_cfd_rxf0_sts_fill != '0)}),
        .i_burst         ({w_cfd_dma_cfg_txe_burst, 1'b0, w_cfd_dma_cfg_rx1_burst, w_cfd_dma_cfg_rx0_burst}),
        .i_rx0_fill      (w_cfd_rxf0_sts_fill),
        .i_rx1_fill      (w_cfd_rxf1_sts_fill),
        .i_txe_fill      (w_cfd_txe_sts_fill),
        .i_rx0_watermark (w_cfd_rxf0_cfg_wm),
        .i_rx1_watermark (w_cfd_rxf1_cfg_wm),
        .i_txe_watermark (w_cfd_txe_cfg_wm),
        .i_flush_timeout (w_cfd_dma_cfg_dma_to),
        .i_dma_lim       (w_cfd_mram_wdt_dma_lim),
        .i_rx0_gidx      (w_cfd_rxf0_sts_gidx),
        .i_rx1_gidx      (w_cfd_rxf1_sts_gidx),
        .i_txf_pidx      (w_cfd_txf_sts_pidx),
        .i_txe_gidx      (w_cfd_txe_sts_gidx),
        .i_txf_free      (w_cfd_txf_sts_free),
        .i_ack           ({i_dma_ack_txe, i_dma_ack_tx, i_dma_ack_rx1, i_dma_ack_rx0}),
        .o_req           ({o_dma_req_txe, o_dma_req_tx, o_dma_req_rx1, o_dma_req_rx0}),
        .o_flush         (w_flush),
        .o_req_sts       (w_req_sts),
        .o_dma_wdt_event (w_dma_wdt_event),
        .o_dma_san_event (w_dma_san_event)
      );
    end else begin : gen_no_dma
      logic w_unused_dma;

      // Without DMA the handshake inputs and the DMA configuration have no reader.
      assign w_unused_dma = ^{i_dma_ack_rx0,
        i_dma_ack_rx1,
        i_dma_ack_tx,
        i_dma_ack_txe,
        w_cfd_dma_cfg_dma_to,
        w_cfd_dma_cfg_txe_burst,
        w_cfd_dma_cfg_rx1_burst,
        w_cfd_dma_cfg_rx0_burst,
        w_cfd_dma_cfg_txe_dma,
        w_cfd_dma_cfg_tx_dma,
        w_cfd_dma_cfg_rx1_dma,
        w_cfd_dma_cfg_rx0_dma};

      // Outputs of the absent DMA request logic.
      assign {o_dma_req_txe, o_dma_req_tx, o_dma_req_rx1, o_dma_req_rx0} = 4'd0;
      assign w_flush = '0;
      assign w_req_sts = '0;
      assign w_dma_wdt_event = '0;
      assign w_dma_san_event = '0;
    end
  endgenerate

  // Converts event pulses and software-injection edges into CSR hardware-set strobes and route
  m_canfd_irq #(
    .PARA_CANFD_IRQ_INJ_EN (PARA_CANFD_IRQ_INJ_EN)
  ) u_irq (
    .i_clk_bus               (i_clk_bus),
    .i_rst_n_bus             (w_rst_n_bus),
    .i_srst_req_bus          (w_soft_rst_pulse_bus),
    .i_event_bus             (w_event_bus),
    // Falling edges: {bo, ep, ew} of the status snapshot and the pending Tx requests (BUG-628,
    // BUG-629)
    .i_fc_level_bus          (w_sts_bus[17:15]),
    .i_tx_req_pend_bus       (w_txh_req_pend_bus),
    .i_irq_inj               ({w_cfd_irq_inj_hpm, w_cfd_irq_inj_dom_to, w_cfd_irq_inj_saf_oth, w_cfd_irq_inj_saf_unc, w_cfd_irq_inj_saf_cor, w_cfd_irq_inj_tt_err, w_cfd_irq_inj_tt_mark, w_cfd_irq_inj_wake, w_cfd_irq_inj_tout, w_cfd_irq_inj_ts_wrap, w_cfd_irq_inj_ram_flt, w_cfd_irq_inj_per_dat, w_cfd_irq_inj_per_arb, w_cfd_irq_inj_bus_off, w_cfd_irq_inj_err_psv, w_cfd_irq_inj_err_wrn, w_cfd_irq_inj_txe_lst, w_cfd_irq_inj_txe_ful, w_cfd_irq_inj_txe_wm, w_cfd_irq_inj_txe_new, w_cfd_irq_inj_tx_emp, w_cfd_irq_inj_tx_can, w_cfd_irq_inj_tx_done, w_cfd_irq_inj_rxb_new, w_cfd_irq_inj_rx1_lst, w_cfd_irq_inj_rx1_ful, w_cfd_irq_inj_rx1_wm, w_cfd_irq_inj_rx1_new, w_cfd_irq_inj_rx0_lst, w_cfd_irq_inj_rx0_ful, w_cfd_irq_inj_rx0_wm, w_cfd_irq_inj_rx0_new}),
    .i_tt_event_bus          (w_tt_irq_event_bus),
    .i_tt_irq_inj            ({w_cfd_ttirq_inj_sbc, w_cfd_ttirq_inj_ssm, w_cfd_ttirq_inj_csm, w_cfd_ttirq_inj_gap, w_cfd_ttirq_inj_tmi, w_cfd_ttirq_inj_swe, w_cfd_ttirq_inj_gtw, w_cfd_ttirq_inj_dis, w_cfd_ttirq_inj_gte, w_cfd_ttirq_inj_txu, w_cfd_ttirq_inj_txo, w_cfd_ttirq_inj_cel, w_cfd_ttirq_inj_iwt, w_cfd_ttirq_inj_wtr, w_cfd_ttirq_inj_apw, w_cfd_ttirq_inj_cfe}),
    .i_tt_irq_raw            ({w_cfd_ttirq_raw_sbc, w_cfd_ttirq_raw_ssm, w_cfd_ttirq_raw_csm, w_cfd_ttirq_raw_gap, w_cfd_ttirq_raw_tmi, w_cfd_ttirq_raw_swe, w_cfd_ttirq_raw_gtw, w_cfd_ttirq_raw_dis, w_cfd_ttirq_raw_gte, w_cfd_ttirq_raw_txu, w_cfd_ttirq_raw_txo, w_cfd_ttirq_raw_cel, w_cfd_ttirq_raw_iwt, w_cfd_ttirq_raw_wtr, w_cfd_ttirq_raw_apw, w_cfd_ttirq_raw_cfe}),
    .i_tt_irq_en             ({w_cfd_ttirq_en_sbc, w_cfd_ttirq_en_ssm, w_cfd_ttirq_en_csm, w_cfd_ttirq_en_gap, w_cfd_ttirq_en_tmi, w_cfd_ttirq_en_swe, w_cfd_ttirq_en_gtw, w_cfd_ttirq_en_dis, w_cfd_ttirq_en_gte, w_cfd_ttirq_en_txu, w_cfd_ttirq_en_txo, w_cfd_ttirq_en_cel, w_cfd_ttirq_en_iwt, w_cfd_ttirq_en_wtr, w_cfd_ttirq_en_apw, w_cfd_ttirq_en_cfe}),
    .i_tdc_timeout_event_bus (w_tdc_timeout_event_bus),
    .i_tdc_irq_inj           (w_cfd_tirq_inj_tdc_to),
    .i_tdc_irq_raw           (w_cfd_tirq_raw_tdc_to),
    .i_tdc_irq_en            (w_cfd_tirq_en_tdc_to),
    .i_tdc_irq_line          (w_cfd_tirq_en_tdc_to_line),
    .i_irq_raw               ({w_cfd_irq_raw_hpm, w_cfd_irq_raw_dom_to, w_cfd_irq_raw_saf_oth, w_cfd_irq_raw_saf_unc, w_cfd_irq_raw_saf_cor, w_cfd_irq_raw_tt_err, w_cfd_irq_raw_tt_mark, w_cfd_irq_raw_wake, w_cfd_irq_raw_tout, w_cfd_irq_raw_ts_wrap, w_cfd_irq_raw_ram_flt, w_cfd_irq_raw_per_dat, w_cfd_irq_raw_per_arb, w_cfd_irq_raw_bus_off, w_cfd_irq_raw_err_psv, w_cfd_irq_raw_err_wrn, w_cfd_irq_raw_txe_lst, w_cfd_irq_raw_txe_ful, w_cfd_irq_raw_txe_wm, w_cfd_irq_raw_txe_new, w_cfd_irq_raw_tx_emp, w_cfd_irq_raw_tx_can, w_cfd_irq_raw_tx_done, w_cfd_irq_raw_rxb_new, w_cfd_irq_raw_rx1_lst, w_cfd_irq_raw_rx1_ful, w_cfd_irq_raw_rx1_wm, w_cfd_irq_raw_rx1_new, w_cfd_irq_raw_rx0_lst, w_cfd_irq_raw_rx0_ful, w_cfd_irq_raw_rx0_wm, w_cfd_irq_raw_rx0_new}),
    .i_irq_en                ({w_cfd_irq_en_hpm, w_cfd_irq_en_dom_to, w_cfd_irq_en_saf_oth, w_cfd_irq_en_saf_unc, w_cfd_irq_en_saf_cor, w_cfd_irq_en_tt_err, w_cfd_irq_en_tt_mark, w_cfd_irq_en_wake, w_cfd_irq_en_tout, w_cfd_irq_en_ts_wrap, w_cfd_irq_en_ram_flt, w_cfd_irq_en_per_dat, w_cfd_irq_en_per_arb, w_cfd_irq_en_bus_off, w_cfd_irq_en_err_psv, w_cfd_irq_en_err_wrn, w_cfd_irq_en_txe_lst, w_cfd_irq_en_txe_ful, w_cfd_irq_en_txe_wm, w_cfd_irq_en_txe_new, w_cfd_irq_en_tx_emp, w_cfd_irq_en_tx_can, w_cfd_irq_en_tx_done, w_cfd_irq_en_rxb_new, w_cfd_irq_en_rx1_lst, w_cfd_irq_en_rx1_ful, w_cfd_irq_en_rx1_wm, w_cfd_irq_en_rx1_new, w_cfd_irq_en_rx0_lst, w_cfd_irq_en_rx0_ful, w_cfd_irq_en_rx0_wm, w_cfd_irq_en_rx0_new}),
    .i_irq_line_sel          ({w_cfd_irq_line_hpm, w_cfd_irq_line_dom_to, w_cfd_irq_line_saf_oth, w_cfd_irq_line_saf_unc, w_cfd_irq_line_saf_cor, w_cfd_irq_line_tt_err, w_cfd_irq_line_tt_mark, w_cfd_irq_line_wake, w_cfd_irq_line_tout, w_cfd_irq_line_ts_wrap, w_cfd_irq_line_ram_flt, w_cfd_irq_line_per_dat, w_cfd_irq_line_per_arb, w_cfd_irq_line_bus_off, w_cfd_irq_line_err_psv, w_cfd_irq_line_err_wrn, w_cfd_irq_line_txe_lst, w_cfd_irq_line_txe_ful, w_cfd_irq_line_txe_wm, w_cfd_irq_line_txe_new, w_cfd_irq_line_tx_emp, w_cfd_irq_line_tx_can, w_cfd_irq_line_tx_done, w_cfd_irq_line_rxb_new, w_cfd_irq_line_rx1_lst, w_cfd_irq_line_rx1_ful, w_cfd_irq_line_rx1_wm, w_cfd_irq_line_rx1_new, w_cfd_irq_line_rx0_lst, w_cfd_irq_line_rx0_ful, w_cfd_irq_line_rx0_wm, w_cfd_irq_line_rx0_new}),
    .i_irq_line0_en          (w_cfd_irq_gen_line0_en),
    .i_irq_line1_en          (w_cfd_irq_gen_line1_en),
    .o_irq_raw_hw_data       (w_irq_raw_hw_data),
    .o_irq_raw_hw_we         (w_irq_raw_hw_we),
    .o_irq_sts               (w_irq_sts),
    .o_tt_irq_raw_hw_data    (w_tt_irq_raw_hw_data),
    .o_tt_irq_raw_hw_we      (w_tt_irq_raw_hw_we),
    .o_tt_irq_sts            (w_tt_irq_sts),
    .o_tdc_irq_raw_hw_data   (w_tdc_irq_raw_hw_data),
    .o_tdc_irq_raw_hw_we     (w_tdc_irq_raw_hw_we),
    .o_tdc_irq_sts           (w_tdc_irq_sts),
    .o_irq_0                 (o_irq_0),
    .o_irq_1                 (o_irq_1),
    // BUG-415: saf_oth (29) for the faults other than ram_unc / ram_cor, saf_unc (28) and saf_cor
    // (27) from them
    .i_event_local_bus       ({w_cfd_irq_hpm, 1'b0, (|w_fault_set_bus[13:2]), w_fault_set_bus[1], w_fault_set_bus[0], 2'd0, w_wake_bus, w_tout_event, 1'b0, w_ram_fault_cause, 5'd0, w_evt_txe_lost, w_evt_txe_full, w_evt_txe_watermark, w_evt_txe_new, 1'b0, w_evt_tx_can, w_evt_tx_done, (|{w_cfd_rxb_nd1_set, w_cfd_rxb_nd0_set}), w_cfd_irq_rx1_lst, w_cfd_irq_rx1_ful, w_cfd_irq_rx1_wm, w_cfd_irq_rx1_new, w_cfd_irq_rx0_lst, w_cfd_irq_rx0_ful, w_cfd_irq_rx0_wm, w_cfd_irq_rx0_new})
  );

  // cfd_pn_cfg.pn_on is a run-time field (not write-protected): the sleep sequence S15 sets it with
  // INIT = 0, when the configuration snapshot (CDC-003) is not taken. It crosses on its own as a
  // quasi-static level (CDC-021, CDC review 2026-12-08 F-03, DEC-182), so the filter and the CAN
  // clock-stop acknowledge follow it at run time.
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_pnon (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (w_rst_n_can),
    .i_data      (w_cfd_pn_cfg_pn_on),
    .o_data      (w_pn_on_can)
  );

  // Compares Classical CAN receive fields against the programmable wake filters
  m_canfd_pn #(
    .PARA_CANFD_PN_EN (PARA_CANFD_PN_EN),
    .PARA_CANFD_PN_NUM (PARA_CANFD_PN_NUM)
  ) u_pn (
    .i_clk_can           (i_clk_can),
    .i_rst_n_can         (w_rst_n_can),
    .i_sleep_active      (w_sleep),
    .i_pn_on             (w_pn_on_can),
    .i_bus_idle          (w_bus_idle),
    .o_pn_active         (w_pn_active),
    .i_pnf_cfg_valid     (w_pnf_valid_can),
    .o_pnf_cfg_ready     (w_pnf_cfg_ready),
    .i_pnf_cfg_on        (w_pnf_can[LPARA_CANFD_PNF_ON_LSB +: LPARA_CANFD_PNF_ON_W]),
    .i_pnf_cfg_xtd       (w_pnf_can[LPARA_CANFD_PNF_XTD_LSB +: LPARA_CANFD_PNF_XTD_W]),
    .i_pnf_cfg_id        (w_pnf_can[LPARA_CANFD_PNF_ID_LSB +: LPARA_CANFD_PNF_ID_W]),
    .i_pnf_cfg_idm       (w_pnf_can[LPARA_CANFD_PNF_IDM_LSB +: LPARA_CANFD_PNF_IDM_W]),
    .i_pnf_cfg_dlc_en    (w_pnf_can[LPARA_CANFD_PNF_DLC_EN_LSB +: LPARA_CANFD_PNF_DLC_EN_W]),
    .i_pnf_cfg_dlc       (w_pnf_can[LPARA_CANFD_PNF_DLC_LSB +: LPARA_CANFD_PNF_DLC_W]),
    .i_pnf_cfg_d0        (w_pnf_can[LPARA_CANFD_PNF_D0_LSB +: LPARA_CANFD_PNF_D0_W]),
    .i_pnf_cfg_d1        (w_pnf_can[LPARA_CANFD_PNF_D1_LSB +: LPARA_CANFD_PNF_D1_W]),
    .i_pnf_cfg_dm0       (w_pnf_can[LPARA_CANFD_PNF_DM0_LSB +: LPARA_CANFD_PNF_DM0_W]),
    .i_pnf_cfg_dm1       (w_pnf_can[LPARA_CANFD_PNF_DM1_LSB +: LPARA_CANFD_PNF_DM1_W]),
    .i_rx_frame_start    (w_rx_frame_start),
    .i_rx_abort          (w_rx_frame_abort),
    .i_rx_id_bit_valid   (w_rx_id_bit_valid),
    .i_rx_id_bit         (w_rx_id_bit),
    .i_rx_id_bit_idx     (w_rx_id_bit_idx),
    .i_rx_ide_valid      (w_rx_ide_valid),
    .i_rx_ide            (w_rx_ide),
    .i_rx_rtr_valid      (w_rx_rtr_valid),
    .i_rx_rtr            (w_rx_rtr),
    .i_rx_fdf_valid      (w_rx_fdf_valid),
    .i_rx_fdf            (w_rx_fdf),
    .i_rx_dlc_bit_valid  (w_rx_dlc_bit_valid),
    .i_rx_dlc_bit        (w_rx_dlc_bit),
    .i_rx_dlc_bit_idx    (w_rx_dlc_bit_idx),
    .i_rx_data_bit_valid (w_rx_data_bit_valid),
    .i_rx_data_bit       (w_rx_data_bit),
    .i_rx_data_bit_idx   (w_rx_data_bit_idx),
    .i_rx_crc_delim      (w_rx_crc_delim),
    .i_rx_crc_ok         (w_rx_crc_ok),
    .i_rx_stuff_ok       (w_rx_stuff_ok),
    .o_pn_wake_frame     (w_pn_wake_frame),
    .o_pn_wake_idx       (w_pn_wake_idx)
  );

  // cfd_ttirq_raw.swe (quasi-static level, cleared by software) to CLK-CAN: re-arms the TT stop-
  // watch (BUG-309)
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_ttswe (
    .i_clk_dst   (i_clk_can),
    .i_rst_n_dst (w_rst_n_can),
    .i_data      (w_cfd_ttirq_raw_swe),
    .o_data      (w_tt_swe_raw_can)
  );

  // TT S3 level (kept until INIT) to CLK-BUS: sets cfd_ctrl.init through the hardware INIT set
  // path (BUG-315)
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_tts3 (
    .i_clk_dst   (i_clk_bus),
    .i_rst_n_dst (w_rst_n_bus),
    .i_data      (w_tt_s3_can),
    .o_data      (w_tt_s3_bus)
  );

  // TTCAN product-profile time base, trigger-cache loader, schedule sequencer, application wat
  // BUG-412: with PARA_CANFD_TT_EN = 0 the TTCAN logic is absent; outputs tied low, the Tx start
  // is permitted (REQ-PARAM-001)
  generate
    if (PARA_CANFD_TT_EN == 32'd1) begin : gen_tt
      m_canfd_tt #(
        .PARA_CANFD_DATA_MAX (PARA_CANFD_DATA_MAX),
        .PARA_CANFD_TXBUF_MAX (PARA_CANFD_TXBUF_MAX),
        .PARA_CANFD_RXBUF_MAX (PARA_CANFD_RXBUF_MAX),
        .PARA_CANFD_TRIG_NUM (PARA_CANFD_TRIG_NUM),
        .PARA_CANFD_SAF_TRG_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[9]}),
        .PARA_CANFD_SAF_SAN_BUILD ({31'd0, LPARA_CANFD_SAF_BUILD[13]}),
        .PARA_CANFD_TT_EN (PARA_CANFD_TT_EN),
        .PARA_CANFD_TT_L2_EN (PARA_CANFD_TT_L2_EN),
        .PARA_CANFD_TT_EXTSYNC_EN (PARA_CANFD_TT_EXTSYNC_EN),
        .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
      ) u_tt (
        .i_clk_can                    (i_clk_can),
        .i_rst_n_can                  (w_rst_n_can),
        .i_cdc_ready_can              (w_ready_can),
        .i_init                       (w_init_eff_can),
        .i_tt_en                      (PARA_CANFD_TT_EN[0]),
        .i_tt_mode                    (w_cfg_can[146:145]),
        .i_tm_en                      (w_cfg_can[147]),
        .i_tm_prio                    (w_cfg_can[150:148]),
        .i_ref_xtd                    (w_cfg_can[151]),
        .i_ref_id                     (w_cfg_can[180:152]),
        .i_numcfg                     (w_cfg_can[196:181]),
        .i_denom                      (w_cfg_can[210:197]),
        .i_ldsdl                      (w_cfg_can[213:211]),
        .i_tt_ecs_cmd_can             (w_tt_ecs_cmd_can),
        .i_numcfg_ecs_can             (w_tt_numcfg_ecs_can),
        .i_tt_sgt_cmd_can             (w_tt_sgt_cmd_can),
        .i_gt_pre                     (w_tt_gpre_can),
        .i_tx_en_window               (w_cfg_can[221:214]),
        .i_ref_dlc                    (w_cfg_can[225:222]),
        .i_matrix_cycles_last         (w_cfg_can[273:268]),
        .i_expected_tx_triggers       (w_cfg_can[233:226]),
        .i_appwd_lim                  (w_cfg_can[241:234]),
        .i_appwd_kick                 (w_cmd_can[1]),
        .i_tmark                      (w_cfg_can[259:244]),
        .i_tmark_src                  (w_cfg_can[243:242]),
        .i_swatch_src                 (w_cfg_can[261:260]),
        .i_gap_nig                    (w_cmd_can[3]),
        .i_gap_epe                    (w_cfg_can[297]),
        .i_gap_fgp                    (w_cmd_can[4]),
        .i_gap_tmg                    (w_cfg_can[298]),
        .i_trg_chk_en_can             (w_trg_chk_en_can),
        .o_trg_par_event_can          (w_trg_par_event_can),
        .o_san_event_can              (w_tt_san_event_can),
        .i_refo                       (w_cfg_can[305:299]),
        .i_bus_idle_can               (w_bus_idle),
        .i_trig_start                 (w_cfg_can[289:274]),
        .i_trig_num                   (w_cfg_can[296:290]),
        .o_tt_ram_req_can             (w_tt_ram_req_can),
        .i_tt_ram_req_ready_can       (w_tt_ram_req_ready_can),
        .o_tt_ram_addr_can            (w_tt_ram_addr_can),
        .i_tt_ram_rsp_valid_can       (w_tt_ram_rsp_valid_can),
        .o_tt_ram_rsp_ready_can       (w_tt_ram_rsp_ready_can),
        .i_tt_ram_rdata_can           (w_tt_ram_rdata_can),
        .i_tt_ram_err_can             (w_tt_ram_err_can),
        .i_tt_ram_err_unc_can         (w_tt_ram_err_unc_can),
        .i_rx_frame_valid_can         (w_rx_frame_valid_can),
        .i_rx_frame_can               (w_rx_frame_can),
        .i_rx_new_data_can            ((PARA_CANFD_RXBUF_MAX == 32'd0) ? LPARA_CANFD_RXB_TT_W'(0) : w_rxb_set_can[LPARA_CANFD_RXB_TT_W-1:0]),
        .i_sof_sample_can             (w_sof_sample_can),
        .i_tt_evt_trig                (i_tt_evt_trig),
        .i_tt_swatch_trig             (i_tt_swatch_trig),
        .i_swe_raw_can                (w_tt_swe_raw_can),
        .i_bus_off_can                (w_bus_off),
        .i_tx_permit_power_can        (w_tx_permit),
        .i_tx_trigger_ready_can       (w_tt_trigger_ready_can),
        .o_tx_permit_can              (w_tt_tx_permit_can),
        .o_tx_trigger_valid_can       (w_tx_trigger_valid_can),
        .o_tx_trigger_buf_can         (w_tt_tx_trigger_buf_can),
        .o_tx_trigger_merged_can      (w_tx_trigger_merged_can),
        .o_tx_trigger_window_seq_can  (w_tt_tx_trigger_window_seq_can),
        .o_tx_window_seq_can          (w_tx_window_seq_can),
        .o_tt_ref_frame_valid_can     (w_tt_ref_frame_valid_can),
        .o_tt_ref_frame_can           (w_tt_ref_frame_can),
        .i_tt_ref_frame_ready_can     (w_tt_ref_frame_ready_can),
        .i_tt_ref_result_valid_can    (w_tt_ref_result_valid),
        .o_tt_ref_result_ready_can    (w_tt_ref_result_ready_can),
        .i_tt_ref_result_success_can  (w_tt_ref_result_success),
        .i_tt_ref_result_cancel_can   (w_tt_ref_result_cancel),
        .i_tt_ref_result_err_can      (w_tt_ref_result_err),
        .i_tt_ref_result_arb_lost_can (w_tt_ref_result_arb_lost),
        .o_tt_irq_event_can           (w_tt_irq_event_can),
        .o_tt_fail_can                (w_tt_fail_can),
        .o_tt_s3_can                  (w_tt_s3_can),
        .o_tt_err_level_can           (w_tt_err_level_can),
        .o_tt_cycle_count_can         (w_tt_cycle_count_can),
        .o_tt_sync_state_can          (w_tt_sync_state_can),
        .o_tt_cycle_time_can          (w_tt_cycle_time_can),
        .o_tt_local_time_can          (w_tt_local_time_can),
        .o_tt_global_time_can         (w_tt_global_time_can),
        .o_tt_qgtp_can                (w_tt_qgtp_can),
        .o_tt_qcs_can                 (w_tt_qcs_can),
        .o_tt_ecs_clear_can           (w_tt_ecs_clear_can),
        .o_tt_sgt_clear_can           (w_tt_sgt_clear_can),
        .o_tt_stopwatch_can           (w_tt_stopwatch_can),
        .o_ttb_miss_set_can           (w_ttb_miss_set_can),
        .o_ttr_miss_set_can           (w_ttr_miss_set_can),
        .o_evt_ram_flt_can            (w_evt_ram_flt_can),
        .o_tt_time_mark_can           (o_tt_time_mark),
        .o_tt_sync_mark_can           (o_tt_sync_mark),
        .o_tt_cmd_done_can            (w_tt_cmd_done_can),
        .o_tt_active_can              (w_tt_active_can),
        .o_tt_in_gap_can              (w_tt_in_gap_can),
        .o_tt_master_st_can           (w_tt_master_st_can)
      );
    end else begin : gen_no_tt
      logic w_unused_tt;

      // Without TTCAN its triggers, commands, configuration and handshakes have no reader.
      assign w_unused_tt = ^{i_tt_evt_trig,
        i_tt_swatch_trig,
        w_cfg_can[305:268],
        w_cfg_can[261:145],
        w_cmd_can[4:3],
        w_cmd_can[1],
        w_rxb_set_can,
        w_sof_sample_can,
        w_trg_chk_en_can,
        w_tt_sgt_cmd_can,
        w_tt_gpre_can,
        w_tt_ecs_cmd_can,
        w_tt_numcfg_ecs_can,
        w_tt_swe_raw_can,
        w_tt_ram_req_ready_can,
        w_tt_ram_rsp_valid_can,
        w_tt_ram_rdata_can,
        w_tt_ram_err_can,
        w_tt_ram_err_unc_can,
        w_tt_trigger_ready_can,
        w_tt_ref_frame_ready_can,
        w_tt_ref_result_valid,
        w_tt_ref_result_success,
        w_tt_ref_result_cancel,
        w_tt_ref_result_err,
        w_tt_ref_result_arb_lost};

      // Outputs of the absent time-triggered controller; Tx is always permitted.
      assign w_trg_par_event_can = '0;
      assign w_tt_san_event_can = '0;
      assign w_tt_ram_req_can = '0;
      assign w_tt_ram_addr_can = '0;
      assign w_tt_ram_rsp_ready_can = '0;
      assign w_tt_tx_permit_can = 1'b1;
      assign w_tx_trigger_valid_can = '0;
      assign w_tt_tx_trigger_buf_can = '0;
      assign w_tx_trigger_merged_can = '0;
      assign w_tt_tx_trigger_window_seq_can = '0;
      assign w_tx_window_seq_can = '0;
      assign w_tt_ref_frame_valid_can = '0;
      assign w_tt_ref_frame_can = '0;
      assign w_tt_ref_result_ready_can = '0;
      assign w_tt_irq_event_can = '0;
      assign w_tt_fail_can = '0;
      assign w_tt_s3_can = '0;
      assign w_tt_err_level_can = '0;
      assign w_tt_cycle_count_can = '0;
      assign w_tt_sync_state_can = '0;
      assign w_tt_cycle_time_can = '0;
      assign w_tt_local_time_can = '0;
      assign w_tt_global_time_can = '0;
      assign w_tt_qgtp_can = '0;
      assign w_tt_qcs_can = '0;
      assign w_tt_ecs_clear_can = '0;
      assign w_tt_sgt_clear_can = '0;
      assign w_tt_stopwatch_can = '0;
      assign w_ttb_miss_set_can = '0;
      assign w_ttr_miss_set_can = '0;
      assign w_evt_ram_flt_can = '0;
      assign o_tt_time_mark = '0;
      assign o_tt_sync_mark = '0;
      assign w_tt_cmd_done_can = '0;
      assign w_tt_active_can = '0;
      assign w_tt_in_gap_can = '0;
      assign w_tt_master_st_can = '0;
    end
  endgenerate

  // Controls normal, sleep-pending, sleep, wake-pending and restart states; gates transmission
  m_canfd_pwr #(
    .PARA_CANFD_RED_EN (PARA_CANFD_RED_EN)
  ) u_pwr (
    .i_clk_can          (i_clk_can),
    .i_rst_n_can        (w_rst_n_can),
    .i_init             (w_init_eff_can),
    .i_bus_idle         (w_bus_idle),
    .i_frame_active     (w_frame_active),
    .i_tx_pending       (w_tx_frame_valid_can),
    .i_tx_req_pending   (w_txreq_pend_can),
    .i_tt_active        (w_tt_active_can),
    .i_bus_sel_cfg      (w_cfg_can[108]),
    .i_can_rx           (i_can_rx),
    .i_can_rx_b         (i_can_rx_b),
    .i_can_tx           (w_can_tx),
    .i_sleep_req        (w_cmd_can[0]),
    .i_wake_bus_en      (w_cfg_can[118]),
    .i_pn_active        (w_pn_active),
    .i_pn_on            (w_pn_on_can & (PARA_CANFD_PN_EN == 32'd1)),  // BUG-402/409
    .i_wake_bus_event   (w_wake_bus_event),
    .i_wake_trcv_event  (w_wake_trcv_event),
    .i_wake_frame_event (w_pn_wake_frame),
    .i_wake_ack         (w_wake_ack_can),
    .i_trcv_on          (w_cfg_can[119]),
    .i_trcv_auto        (w_cfg_can[120]),
    .i_trcv_delay       (w_cfg_can[136:121]),
    .i_clk_stop_req     (w_clk_stop_req_can),
    .o_tx_permit        (w_tx_permit),
    .o_sleep            (w_sleep),
    .o_silent           (w_pwr_silent),
    .o_reinteg          (w_pwr_reinteg),
    .o_wake_req         (w_wake_req),
    .o_wake_pend        (w_wake_pend),
    .o_wake_src_bus     (w_wake_src_bus),
    .o_wake_src_trcv    (w_wake_src_trcv),
    .o_wake_src_wuf     (w_wake_src_wuf),
    .o_sleep_blocked    (w_sleep_blocked),
    .o_trcv_en          (o_trcv_en),
    .o_bus_sel          (w_bus_sel),
    .o_can_rx           (w_can_rx),
    .o_can_tx           (o_can_tx),
    .o_can_tx_b         (o_can_tx_b),
    .o_clk_stop_ack     (w_clk_stop_ack),
    .o_clkc_stop_ack    (o_clkc_stop_ack),
    .o_init_set_clk     (w_init_set_clk),
    .o_wake_ack_done    (w_wake_ack_done),
    .o_sleep_req_done   (w_sleep_req_done)
  );

  // The fault-injection pin is asynchronous (CDC-011): one two-flop synchronizer in the BUS domain
  // feeds every injection qualifier, so all flags see the same value (CDC review 2026-12-08 F-04,
  // DEC-182).
  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_safinj (
    .i_clk_dst   (i_clk_bus),
    .i_rst_n_dst (w_rst_n_bus),
    .i_data      (i_saf_inj),
    .o_data      (w_saf_inj_bus)
  );

  // Resolves safety feature masks, qualifies fault and injection events, and generates CSR fla
  m_canfd_safe #(
    .PARA_CANFD_SAF_LEVEL (PARA_CANFD_SAF_LEVEL),
    .PARA_CANFD_SAF_RAM_EN (PARA_CANFD_SAF_RAM_EN),
    .PARA_CANFD_SAF_WDT_EN (PARA_CANFD_SAF_WDT_EN),
    .PARA_CANFD_SAF_REG_EN (PARA_CANFD_SAF_REG_EN),
    .PARA_CANFD_SAF_LOCK_EN (PARA_CANFD_SAF_LOCK_EN),
    .PARA_CANFD_SAF_CLK_EN (PARA_CANFD_SAF_CLK_EN),
    .PARA_CANFD_SAF_CNT_EN (PARA_CANFD_SAF_CNT_EN),
    .PARA_CANFD_SAF_FSM_EN (PARA_CANFD_SAF_FSM_EN),
    .PARA_CANFD_SAF_E2E_EN (PARA_CANFD_SAF_E2E_EN),
    .PARA_CANFD_SAF_TXC_EN (PARA_CANFD_SAF_TXC_EN),
    .PARA_CANFD_SAF_TRG_EN (PARA_CANFD_SAF_TRG_EN),
    .PARA_CANFD_SAF_DMA_EN (PARA_CANFD_SAF_DMA_EN),
    .PARA_CANFD_SAF_INJ_EN (PARA_CANFD_SAF_INJ_EN),
    .PARA_CANFD_SAF_DUP_EN (PARA_CANFD_SAF_DUP_EN),
    .PARA_CANFD_SAF_SAN_EN (PARA_CANFD_SAF_SAN_EN),
    .PARA_CANFD_SAF_AUTO_MASK (PARA_CANFD_SAF_AUTO_MASK),
    .PARA_CANFD_TT_EN (PARA_CANFD_TT_EN),
    .PARA_CANFD_DMA_EN (PARA_CANFD_DMA_EN)
  ) u_safe (
    .i_saf_run_en_bus      ({w_cfd_saf_ctrl_san_chk_en, w_cfd_saf_ctrl_dup_chk_en, w_cfd_saf_ctrl_dma_chk_en, w_cfd_saf_ctrl_trg_chk_en, w_cfd_saf_ctrl_txc_chk_en, w_cfd_saf_ctrl_e2e_chk_en, w_cfd_saf_ctrl_fsm_chk_en, w_cfd_saf_ctrl_cnt_chk_en, w_cfd_saf_ctrl_clk_chk_en, w_cfd_saf_ctrl_lock_en, w_cfd_saf_ctrl_par_chk_en, w_cfd_mram_wdt_wdt_en, w_cfd_saf_ctrl_ram_chk_en}),
    .i_saf_run_en_can      (w_cmd_can[17:5]),
    .i_saf_auto_off_bus    (w_cfd_saf_ctrl_auto_off),
    .i_saf_auto_off_can    (w_cmd_can[18]),
    .i_saf_reaction_bus    ({w_cfd_saf_rct_r_san_err, w_cfd_saf_rct_r_dup_cmp, w_cfd_saf_rct_r_dma_wdt, w_cfd_saf_rct_r_trg_par, w_cfd_saf_rct_r_txc_par, w_cfd_saf_rct_r_lk_viol, w_cfd_saf_rct_r_e2e_err, w_cfd_saf_rct_r_st_cmp, w_cfd_saf_rct_r_cnt_cmp, w_cfd_saf_rct_r_clk_err, w_cfd_saf_rct_r_reg_par, w_cfd_saf_rct_r_ram_wdt, w_cfd_saf_rct_r_ram_unc, w_cfd_saf_rct_r_ram_cor}),
    .i_saf_reaction_can    (w_cmd_can[32:19]),
    .i_saf_inj_field       ({w_cfd_saf_inj_inj_san_err, w_cfd_saf_inj_inj_dup_cmp, w_cfd_saf_inj_inj_dma_wdt, w_cfd_saf_inj_inj_trg_par, w_cfd_saf_inj_inj_txc_par, w_cfd_saf_inj_inj_lk_viol, w_cfd_saf_inj_inj_e2e_err, w_cfd_saf_inj_inj_st_cmp, w_cfd_saf_inj_inj_cnt_cmp, w_cfd_saf_inj_inj_clk_err, w_cfd_saf_inj_inj_reg_par, w_cfd_saf_inj_inj_ram_wdt, w_cfd_saf_inj_inj_ram_unc, w_cfd_saf_inj_inj_ram_cor}),
    .i_saf_inj_pin         (w_saf_inj_bus),
    .i_saf_unlock_key      (w_cfd_saf_ctrl_unlock_key),
    .i_saf_sts_bus         ({w_cfd_saf_sts_san_err, w_cfd_saf_sts_dup_cmp, w_cfd_saf_sts_dma_wdt, w_cfd_saf_sts_trg_par, w_cfd_saf_sts_txc_par, w_cfd_saf_sts_lk_viol, w_cfd_saf_sts_e2e_err, w_cfd_saf_sts_st_cmp, w_cfd_saf_sts_cnt_cmp, w_cfd_saf_sts_clk_err, w_cfd_saf_sts_reg_par, w_cfd_saf_sts_ram_wdt, w_cfd_saf_sts_ram_unc, w_cfd_saf_sts_ram_cor}),
    .i_fault_event_bus     ({w_dma_san_event | w_apb_san_event, 1'b0, w_dma_wdt_event, 1'b0, w_txc_par_event_bus, w_lock_violation, w_mram_e2e_event_bus | w_rxh_e2e_event_bus, 2'd0, w_clk_err_event, w_reg_par_event, w_ram_wdt_event, w_ecc_unc_event, w_ecc_cor_event}),
    .i_fault_event_can     ({w_tt_san_event_can, w_dcls_event_can, 1'b0, w_trg_par_event_can, 2'd0, w_bsp_e2e_event_can | w_cdc_e2e_event_can, w_st_cmp_event, w_saf_fault, 3'd0, w_evt_ram_flt_can, w_tt_ram_err_cor_can}),
    .i_fault_event_can_bus (w_fault_event_can_bus),
    .o_saf_build_mask_bus  (w_saf_build_mask_bus),
    .o_saf_auto_mask_bus   (w_saf_auto_mask_bus),
    .o_saf_run_mask_bus    (w_unused_saf_run_mask_bus),
    .o_saf_lock_en         (w_saf_lock_en),
    .o_saf_key_valid       (w_saf_key_valid),
    .o_fault_set_bus       (w_fault_set_bus),
    .o_fault_event_can     (w_fault_event_can),
    .o_saf_irq_event_bus   (w_unused_saf_irq_event_bus),
    .o_saf_err_bus         (w_saf_err_bus),
    .o_init_set_bus        (w_init_set_bus),
    .o_init_set_can        (w_init_set_can),
    .i_init_bo_event_bus   (w_event_bus[18]),
    .i_init_bo_en_bus      (w_cfd_ctrl_init_bo_en),
    .i_init_stp_event_bus  (w_init_set_stop_bus),
    .i_init_stp_en_bus     (w_cfd_ctrl_init_stp_en)
  );

  // Every hardware source of INIT: safety stop, bus-off, clock stop, TT stop, rejected timing
  assign w_init_hw_set_bus = w_init_set_bus | reg_init_req_bus | w_tt_s3_bus | w_timing_rej_bus;

  // BUG-401: the INIT load of a bus-off or clock-stop event is a one-clock pulse, and a software
  // write of cfd_ctrl in the
  // same clock wins (rwi). Keep the request until INIT reads 1, so the load is repeated in the
  // next clocks.
  always_ff @(posedge i_clk_bus, negedge w_rst_n_bus) begin : p_ff_init_req
    if (!w_rst_n_bus) begin
      reg_init_req_bus <= 1'b0;
      reg_init_force_bus <= 1'b0;
    end else begin
      reg_init_req_bus <= w_init_set_bus | (reg_init_req_bus & ~w_cfd_ctrl_init);
      // BUG-635: remember that the hardware set INIT, until software clears INIT
      reg_init_force_bus <= w_init_hw_set_bus | (reg_init_force_bus & w_cfd_ctrl_init);
    end
  end

  // BUG-419: the safety error pin leaves the IP from a flop (REQ-RTL-002)
  always_ff @(posedge i_clk_bus, negedge w_rst_n_bus) begin : p_ff_saf_err
    if (!w_rst_n_bus)
      reg_saf_err_bus <= 1'b0;
    else
      reg_saf_err_bus <= w_saf_err_bus;
  end

  // Safety error output, registered in the BUS domain.
  assign o_saf_err = reg_saf_err_bus;

  // SM-03: parity of the configuration vector that the register block sends to the CAN domain
  // BUG-414: the protected registers that only the BUS domain uses are covered too (order of
  // tools/make_regpar_map.py)
  assign w_cfg_bus_vec = {w_cfd_saf_rct_r_san_err, w_cfd_saf_rct_r_dup_cmp, w_cfd_saf_rct_r_dma_wdt, w_cfd_saf_rct_r_trg_par, w_cfd_saf_rct_r_txc_par, w_cfd_saf_rct_r_lk_viol, w_cfd_saf_rct_r_e2e_err, w_cfd_saf_rct_r_st_cmp, w_cfd_saf_rct_r_cnt_cmp, w_cfd_saf_rct_r_clk_err, w_cfd_saf_rct_r_reg_par, w_cfd_saf_rct_r_ram_wdt, w_cfd_saf_rct_r_ram_unc, w_cfd_saf_rct_r_ram_cor, w_cfd_saf_clk2_tol, w_cfd_saf_clk2_exp_cnt, w_cfd_saf_clk_win_len, w_cfd_saf_ctrl_san_chk_en, w_cfd_saf_ctrl_auto_off, w_cfd_saf_ctrl_dup_chk_en, w_cfd_saf_ctrl_dma_chk_en, w_cfd_saf_ctrl_trg_chk_en, w_cfd_saf_ctrl_txc_chk_en, w_cfd_saf_ctrl_fsm_chk_en, w_cfd_saf_ctrl_ram_chk_en, w_cfd_saf_ctrl_e2e_chk_en, w_cfd_saf_ctrl_cnt_chk_en, w_cfd_saf_ctrl_clk_chk_en, w_cfd_saf_ctrl_par_chk_en, w_cfd_saf_ctrl_lock_en, w_cfd_ttb_per_per, w_cfd_mram_wdt_dma_lim, w_cfd_mram_wdt_wdt_en, w_cfd_mram_wdt_limit, w_cfd_txe_cfg_mm16, w_cfd_txe_cfg_wm, w_cfd_txe_cfg_num, w_cfd_txe_cfg_start, w_cfd_txb_cfg_qmode, w_cfd_txb_cfg_fifo_num, w_cfd_txb_cfg_ded_num, w_cfd_txb_cfg_start, w_cfd_esz_txb_dsz, w_cfd_esz_rxb_dsz, w_cfd_esz_rxf1_dsz, w_cfd_esz_rxf0_dsz, w_cfd_rxb_cfg_num, w_cfd_rxb_cfg_start, w_cfd_rxf1_cfg_ovw, w_cfd_rxf1_cfg_wm, w_cfd_rxf1_cfg_num, w_cfd_rxf1_cfg_start, w_cfd_rxf0_cfg_ovw, w_cfd_rxf0_cfg_wm, w_cfd_rxf0_cfg_num, w_cfd_rxf0_cfg_start, w_cfd_ef_cfg_ef_num, w_cfd_ef_cfg_ef_start, w_cfd_sf_cfg_sf_num, w_cfd_sf_cfg_sf_start, w_cfd_xidam_xidam, w_cfd_gfc_rrfe, w_cfd_gfc_rrfs, w_cfd_gfc_anfe, w_cfd_gfc_anfs,
                         w_cfd_tt_cfg_refo, w_cfd_tt_gap_tmg, w_cfd_tt_gap_epe, w_cfd_trig_cfg_num, w_cfd_trig_cfg_start, w_cfd_tt_cfg_ccm, w_cfd_ts_cfg_ts_sel, w_cfd_ts_cfg_ts_pres, w_cfd_tt_clk_sws, w_cfd_tt_tmark_tmark, w_cfd_tt_tmark_tm_src, w_cfd_tt_wd_appwd_lim, w_cfd_tt_mtx_ett, w_cfd_tt_mtx_rdlc, w_cfd_tt_mtx_tew, w_cfd_tt_turd_ldsdl, w_cfd_tt_turd_denom, w_cfd_tt_turn_numcfg, w_cfd_tt_ref_ref_id, w_cfd_tt_ref_ref_xtd, w_cfd_tt_cfg_tm_prio, w_cfd_tt_cfg_tm_en, w_cfd_tt_cfg_tt_mode, w_cfd_wake_wup_len, w_cfd_wake_trcv_dly, w_cfd_wake_trcv_auto, w_cfd_wake_trcv_on, w_cfd_wake_wake_bus, w_cfd_pn_cfg_pn_on, w_cfd_bo_cfg_bo_cnt, w_cfd_ctrl_bus_sel, w_cfd_tdc_tdco, w_cfd_tdc_tdcf, w_cfd_nbt_nprop, w_cfd_nbt_nphs2, w_cfd_nbt_nphs1, w_cfd_nbt_nbrp, w_cfd_nbt2_nsjw, w_cfd_nbt2_dsjw, w_cfd_dom_cfg_dom_lim, w_cfd_dbt_dprop, w_cfd_dbt_dphs2, w_cfd_dbt_dphs1, w_cfd_dbt_dbrp, w_cfd_ctrl_tdc_ena, w_cfd_ctrl_rest, w_cfd_ctrl_pxd, w_cfd_ctrl_ovl_en, w_cfd_ctrl_niso, w_cfd_ctrl_mon, w_cfd_ctrl_lbk_int, w_cfd_ctrl_lbk_ext, w_cfd_ctrl_fdoe, w_cfd_ctrl_efbi, w_cfd_ctrl_dar, w_cfd_ctrl_brse};
  generate
    if (LPARA_CANFD_SAF_BUILD[2]) begin : gen_regpar
      m_canfd_regpar #(
        .PARA_CANFD_CFG_W (LPARA_CANFD_REGPAR_W)
      ) u_regpar (
        .i_clk_bus       (i_clk_bus),
        .i_rst_n_bus     (w_rst_n_bus),
        .i_apb_psel      (w_apb_psel),
        .i_apb_pwrite    (w_apb_pwrite),
        .i_apb_paddr     (w_apb_paddr),
        .i_cfg_vec       (w_cfg_bus_vec),
        .o_par_event_bus (w_reg_par_event)
      );
    end else begin : gen_no_regpar
      logic w_unused_regpar;

      // Without SM-03 the parity vector has no reader.
      assign w_unused_regpar = ^{w_cfg_bus_vec};
      assign w_reg_par_event = 1'b0;
    end
  endgenerate

  // SM-05: the BUS domain watches the CAN clock (the window registers are BUS registers)
  assign w_clk_chk_en_bus = LPARA_CANFD_SAF_BUILD[4] & (w_cfd_saf_ctrl_clk_chk_en | (PARA_CANFD_SAF_AUTO_MASK[4] & ~w_cfd_saf_ctrl_auto_off));
  generate
    if (LPARA_CANFD_SAF_BUILD[4]) begin : gen_clkmon
      m_canfd_clkmon #(
        .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
      ) u_clkmon (
        .i_clk_can           (i_clk_can),
        .i_rst_n_can         (w_rst_n_can),
        .i_clk_bus           (i_clk_bus),
        .i_rst_n_bus         (w_rst_n_bus),
        .i_chk_en_bus        (w_clk_chk_en_bus),
        .i_win_len_bus       (w_cfd_saf_clk_win_len),
        .i_exp_cnt_bus       (w_cfd_saf_clk2_exp_cnt),
        .i_tol_bus           (w_cfd_saf_clk2_tol),
        .o_clk_err_event_bus (w_clk_err_event)
      );
    end else begin : gen_no_clkmon
      logic w_unused_clkmon;

      // Without SM-05 its enable has no reader.
      assign w_unused_clkmon = ^{w_clk_chk_en_bus};
      assign w_clk_err_event = 1'b0;
    end
  endgenerate

  // SM-16 (c): number of APB write transfers against the number of write strobes at the register
  // block
  generate
    if (LPARA_CANFD_SAF_BUILD[13]) begin : gen_apbchk
      m_canfd_apbchk u_apbchk (
        .i_clk_bus       (i_clk_bus),
        .i_rst_n_bus     (w_rst_n_bus),
        .i_apb_psel      (i_apb_psel),
        .i_apb_penable   (i_apb_penable),
        .i_apb_pwrite    (i_apb_pwrite),
        .i_apb_pstrb     (i_apb_pstrb),
        .i_apb_pready    (o_apb_pready),
        .i_csr_psel      (w_apb_psel),
        .i_csr_penable   (w_apb_penable),
        .i_csr_pwrite    (w_apb_pwrite),
        .i_csr_pstrb     (w_apb_pstrb),
        .i_wr_blocked    (w_wr_blocked_apb),
        .o_san_event_bus (w_apb_san_event)
      );
    end else begin : gen_no_apbchk
      logic w_unused_apbchk;

      // Without SM-16 the blocked-write flag has no reader.
      assign w_unused_apbchk = ^{w_wr_blocked_apb};
      assign w_apb_san_event = 1'b0;
    end
  endgenerate

  // Effective run-time enable of the Tx key cache parity check in the BUS domain (SM-12)
  assign w_txc_chk_en_bus = LPARA_CANFD_SAF_BUILD[8] & (w_cfd_saf_ctrl_txc_chk_en | (PARA_CANFD_SAF_AUTO_MASK[8] & ~w_cfd_saf_ctrl_auto_off));

  // Effective run-time enable of the trigger cache parity check in the CAN domain (SM-13):
  // software bit or automatic enable
  assign w_trg_chk_en_can = LPARA_CANFD_SAF_BUILD[9] & (w_cmd_can[14] | (PARA_CANFD_SAF_AUTO_MASK[9] & ~w_cmd_can[18]));

  // Bits without a reader by design: reserved words of the fixed Rx frame layout, the bundle copy
  // of
  // pn_on (the run-time bit has its own crossing) and the Tx-free DMA channel, which has no flush.
  assign w_unused_layout = ^{w_rx_frame_bus[127:96], w_rx_frame_bus[63:54], w_rx_frame_bus[47:32],
                             w_cfg_can[117], w_flush[2], w_cmd_can[2]};

  // Merges accumulated TTCAN miss-set masks into the sticky BUS-domain CSR fields
  m_canfd_tt_miss u_tt_miss (
    .i_clk_bus                (i_clk_bus),
    .i_rst_n_bus              (w_rst_n_bus),
    .i_apb_psel               (i_apb_psel),
    .i_apb_penable            (i_apb_penable),
    .i_miss_valid_bus         (w_tt_miss_valid_bus),
    .i_ttb_miss_set_bus       (32'(w_ttb_miss_set_bus)),
    .i_ttb_miss_local_set_bus (w_txh_ttb_miss_set_bus),
    .i_ttr_miss_set_bus       (w_ttr_miss_set_bus),
    .o_miss_ready_bus         (w_miss_ready_bus),
    .i_cfd_ttb_miss_csr       (w_cfd_ttb_miss_miss),
    .i_cfd_ttr_miss0_csr      (w_cfd_ttr_miss0_miss),
    .i_cfd_ttr_miss1_csr      (w_cfd_ttr_miss1_miss),
    .o_cfd_ttb_miss_wdata     (w_cfd_ttb_miss_wdata),
    .o_cfd_ttb_miss_we        (w_cfd_ttb_miss_we),
    .o_cfd_ttr_miss0_wdata    (w_cfd_ttr_miss0_wdata),
    .o_cfd_ttr_miss0_we       (w_cfd_ttr_miss0_we),
    .o_cfd_ttr_miss1_wdata    (w_cfd_ttr_miss1_wdata),
    .o_cfd_ttr_miss1_we       (w_cfd_ttr_miss1_we)
  );

  // IP version constant of cfd_version (DEC-183): m_vlsit_tie puts one library tie cell per bit
  // (tie-high for 1,
  // tie-low for 0) in the synthesis branch, so the constant is a physical cell that an ECO can
  // change
  logic [LPARA_CANFD_VER_W-1:0] w_ver_tie;
  m_vlsit_tie #(
    .PARA_TIE_WIDTH (LPARA_CANFD_VER_W),
    .PARA_TIE_VALUE (LPARA_CANFD_VER)
  ) u_vlsit_tie_ver (
    .o_tie (w_ver_tie)
  );

  // APB4 CSR register interface with configurable access and CDC mode
  m_vlsit_csr_canfd #(
    .PARA_ASYNCHRONOUS (32'd0),
    .PARA_CFD_PNF_ID_COUNT (PARA_CANFD_PN_NUM),
    .PARA_CFD_PNF_IDM_COUNT (PARA_CANFD_PN_NUM),
    .PARA_CFD_PNF_DLC_COUNT (PARA_CANFD_PN_NUM),
    .PARA_CFD_PNF_D0_COUNT (PARA_CANFD_PN_NUM),
    .PARA_CFD_PNF_D1_COUNT (PARA_CANFD_PN_NUM),
    .PARA_CFD_PNF_DM0_COUNT (PARA_CANFD_PN_NUM),
    .PARA_CFD_PNF_DM1_COUNT (PARA_CANFD_PN_NUM)
  ) u_csr (
    .i_clk_apb                      (i_clk_bus),
    .i_rst_n_apb                    (w_rst_n_bus),
    .i_clk_reg                      (i_clk_bus),
    .i_rst_n_reg                    (w_rst_n_bus),
    .i_apb_psel                     (w_apb_psel),
    .i_apb_penable                  (w_apb_penable),
    .i_apb_pwrite                   (w_apb_pwrite),
    .i_apb_paddr                    (w_apb_paddr),
    .i_apb_pwdata                   (w_apb_pwdata),
    .i_apb_pstrb                    (w_apb_pstrb),
    .i_apb_pprot                    (w_apb_pprot),
    .o_apb_pready                   (o_apb_pready),
    .o_apb_pslverr                  (o_apb_pslverr),
    .o_apb_prdata                   (o_apb_prdata),
    .i_protect_en                   (1'b0),
    .i_slverr_en                    (1'b1),
    .i_cfd_feat0_saf_dma            (w_saf_build_mask_bus[10]),
    .i_cfd_feat0_saf_trg            (w_saf_build_mask_bus[9]),
    .i_cfd_feat0_saf_txc            (w_saf_build_mask_bus[8]),
    .i_cfd_feat0_saf_fsm            (w_saf_build_mask_bus[6]),
    .i_cfd_feat0_saf_wdt            (w_saf_build_mask_bus[1]),
    .i_cfd_feat0_dma_hs             (PARA_CANFD_DMA_HS[0]),
    .i_cfd_feat0_data_max           (LPARA_CANFD_DATA_MAX_CODE[2:0]),
    .i_cfd_feat0_saf_e2e            (w_saf_build_mask_bus[7]),
    .i_cfd_feat0_saf_cnt            (w_saf_build_mask_bus[5]),
    .i_cfd_feat0_saf_clk            (w_saf_build_mask_bus[4]),
    .i_cfd_feat0_saf_lock           (w_saf_build_mask_bus[3]),
    .i_cfd_feat0_saf_reg            (w_saf_build_mask_bus[2]),
    .i_cfd_feat0_saf_ram            (w_saf_build_mask_bus[0]),
    .i_cfd_feat0_rxf1_en            ((PARA_CANFD_RXFIFO_NUM > 32'd1)),
    .i_cfd_feat0_irq_inj_en         (PARA_CANFD_IRQ_INJ_EN[0]),
    .i_cfd_feat0_red_en             (PARA_CANFD_RED_EN[0]),
    .i_cfd_feat0_tt_l2_en           (PARA_CANFD_TT_L2_EN[0]),
    .i_cfd_feat0_tt_en              (PARA_CANFD_TT_EN[0]),
    .i_cfd_feat0_pn_en              (PARA_CANFD_PN_EN[0]),
    .i_cfd_feat0_dma_en             (PARA_CANFD_DMA_EN[0]),
    .i_cfd_feat0_tout_en            (PARA_CANFD_TOUT_EN[0]),
    .i_cfd_feat0_ts_ext_en          (PARA_CANFD_TS_EXT_EN[0]),
    .i_cfd_feat0_ts_w32             ((PARA_CANFD_TS_W == LPARA_CANFD_TS_W_MAX)),
    .i_cfd_feat0_ts_en              (PARA_CANFD_TS_EN[0]),
    .i_cfd_feat0_trtx_en            (PARA_CANFD_TRTX_EN[0]),
    .i_cfd_feat0_txevt_en           (PARA_CANFD_TXEVT_EN[0]),
    .i_cfd_feat0_tdc_en             (PARA_CANFD_TDC_EN[0]),
    .i_cfd_feat0_rtr_en             (PARA_CANFD_RTR_EN[0]),
    .i_cfd_feat0_niso_en            (PARA_CANFD_NISO_EN[0]),
    .i_cfd_feat0_fd_en              (PARA_CANFD_FD_EN[0]),
    .i_cfd_feat1_saf_dup            (w_saf_build_mask_bus[12]),
    .i_cfd_feat1_saf_inj            (w_saf_build_mask_bus[11]),
    .i_cfd_feat1_saf_level          (PARA_CANFD_SAF_LEVEL[1:0]),
    .i_cfd_feat1_mram_aw            (PARA_CANFD_MRAM_AW[3:0]),
    .i_cfd_feat1_pn_num             (PARA_CANFD_PN_NUM[3:0]),
    .i_cfd_feat1_trig_num           (PARA_CANFD_TRIG_NUM[6:0]),
    .i_cfd_feat1_rxbuf_max          (PARA_CANFD_RXBUF_MAX[6:0]),
    .i_cfd_feat1_txbuf_max          (PARA_CANFD_TXBUF_MAX[5:0]),
    .i_cfd_version_ver_major        (w_ver_tie[31:16]),
    .i_cfd_version_ver_minor        (w_ver_tie[15:0]),
    .o_cfd_nbt2_nsjw                (w_cfd_nbt2_nsjw),
    .o_cfd_nbt2_dsjw                (w_cfd_nbt2_dsjw),
    .o_cfd_ctrl_ovl_en              (w_cfd_ctrl_ovl_en),
    .o_cfd_ctrl_tx_pause            (w_cfd_ctrl_tx_pause),
    .o_cfd_ctrl_bus_sel             (w_cfd_ctrl_bus_sel),
    .o_cfd_ctrl_sleep_req           (w_cfd_ctrl_sleep_req),
    .i_hw_wdata_cfd_ctrl_sleep_req  (1'b0),
    .i_hw_we_cfd_ctrl_sleep_req     (w_cmd_done_bus[6]),
    .o_cfd_ctrl_efbi                (w_cfd_ctrl_efbi),
    .o_cfd_ctrl_tdc_ena             (w_cfd_ctrl_tdc_ena),
    .o_cfd_ctrl_dar                 (w_cfd_ctrl_dar),
    .o_cfd_ctrl_pxd                 (w_cfd_ctrl_pxd),
    .o_cfd_ctrl_niso                (w_cfd_ctrl_niso),
    .o_cfd_ctrl_brse                (w_cfd_ctrl_brse),
    .o_cfd_ctrl_fdoe                (w_cfd_ctrl_fdoe),
    .o_cfd_ctrl_lbk_ext             (w_cfd_ctrl_lbk_ext),
    .o_cfd_ctrl_lbk_int             (w_cfd_ctrl_lbk_int),
    .o_cfd_ctrl_rest                (w_cfd_ctrl_rest),
    .o_cfd_ctrl_mon                 (w_cfd_ctrl_mon),
    .o_cfd_ctrl_cce                 (w_cfd_ctrl_cce),
    .o_cfd_ctrl_init                (w_cfd_ctrl_init),
    .o_cfd_nbt_nbrp                 (w_cfd_nbt_nbrp),
    .o_cfd_nbt_nprop                (w_cfd_nbt_nprop),
    .o_cfd_nbt_nphs1                (w_cfd_nbt_nphs1),
    .o_cfd_nbt_nphs2                (w_cfd_nbt_nphs2),
    .o_cfd_dbt_dphs2                (w_cfd_dbt_dphs2),
    .o_cfd_dbt_dphs1                (w_cfd_dbt_dphs1),
    .o_cfd_dbt_dprop                (w_cfd_dbt_dprop),
    .o_cfd_dbt_dbrp                 (w_cfd_dbt_dbrp),
    .i_cfd_tdc_tdcv                 (w_sts_bus[6:0]),
    .o_cfd_tdc_tdcf                 (w_cfd_tdc_tdcf),
    .o_cfd_tdc_tdco                 (w_cfd_tdc_tdco),
    .i_cfd_sts_dom_stk              (w_sts_bus[7]),
    // BUG-410: sf_num above 128 or ef_num above 64 is used as the limit (m_canfd_rxh) and reported
    // here
    .i_cfd_sts_cfg_fix              (w_sts_bus[124] | (w_cfd_sf_cfg_sf_num > 8'(LPARA_CANFD_SF_MAX)) | (w_cfd_ef_cfg_ef_num > 7'(LPARA_CANFD_EF_MAX))),
    .i_cfd_sts_red_act              (w_sts_bus[125]),
    .i_cfd_sts_wake_pend            (w_sts_bus[19]),
    .i_cfd_sts_pxe                  (w_sts_bus[8]),
    .i_cfd_sts_rfdf                 (w_sts_bus[9]),
    .i_cfd_sts_rbrs                 (w_sts_bus[10]),
    .i_cfd_sts_resi                 (w_sts_bus[11]),
    .i_cfd_sts_sleep                (w_sts_bus[18]),
    .i_cfd_sts_bo                   (w_sts_bus[17]),
    .i_cfd_sts_ew                   (w_sts_bus[15]),
    .i_cfd_sts_ep                   (w_sts_bus[16]),
    .i_cfd_sts_init_ack             (w_init_ack_bus),
    .i_cfd_sts_act                  (w_sts_bus[14:13]),
    .i_cfd_ecnt_rp                  (w_sts_bus[36]),
    .i_cfd_ecnt_tec                 (w_sts_bus[28:20]),
    // BUG-654: the register shows at most 127; rp tells that the counter is at 128 or more
    .i_cfd_ecnt_rec                 ({1'b0, (w_sts_bus[35:29] | {7{w_sts_bus[36]}})}),
    .i_cfd_lec_dlec                 (w_sts_bus[42:40]),
    .i_cfd_lec_lec                  (w_sts_bus[39:37]),
    .o_cfd_wake_trcv_dly            (w_cfd_wake_trcv_dly),
    .o_cfd_wake_wup_len             (w_cfd_wake_wup_len),
    .o_cfd_wake_trcv_auto           (w_cfd_wake_trcv_auto),
    .o_cfd_wake_trcv_on             (w_cfd_wake_trcv_on),
    .o_cfd_wake_wake_bus            (w_cfd_wake_wake_bus),
    .o_cfd_wake_wake_ack            (w_cfd_wake_wake_ack),
    .i_hw_wdata_cfd_wake_wake_ack   (1'b0),
    .i_hw_we_cfd_wake_wake_ack      (w_cmd_done_bus[0]),
    .o_cfd_irq_raw_hpm              (w_cfd_irq_raw_hpm),
    .i_hw_wdata_cfd_irq_raw_hpm     (w_irq_raw_hw_data[31]),
    .i_hw_we_cfd_irq_raw_hpm        (w_irq_raw_hw_we[31]),
    .o_cfd_irq_raw_dom_to           (w_cfd_irq_raw_dom_to),
    .i_hw_wdata_cfd_irq_raw_dom_to  (w_irq_raw_hw_data[30]),
    .i_hw_we_cfd_irq_raw_dom_to     (w_irq_raw_hw_we[30]),
    .o_cfd_irq_raw_saf_oth          (w_cfd_irq_raw_saf_oth),
    .i_hw_wdata_cfd_irq_raw_saf_oth (w_irq_raw_hw_data[29]),
    .i_hw_we_cfd_irq_raw_saf_oth    (w_irq_raw_hw_we[29]),
    .o_cfd_irq_raw_saf_unc          (w_cfd_irq_raw_saf_unc),
    .i_hw_wdata_cfd_irq_raw_saf_unc (w_irq_raw_hw_data[28]),
    .i_hw_we_cfd_irq_raw_saf_unc    (w_irq_raw_hw_we[28]),
    .o_cfd_irq_raw_saf_cor          (w_cfd_irq_raw_saf_cor),
    .i_hw_wdata_cfd_irq_raw_saf_cor (w_irq_raw_hw_data[27]),
    .i_hw_we_cfd_irq_raw_saf_cor    (w_irq_raw_hw_we[27]),
    .o_cfd_irq_raw_tt_err           (w_cfd_irq_raw_tt_err),
    .i_hw_wdata_cfd_irq_raw_tt_err  (w_irq_raw_hw_data[26]),
    .i_hw_we_cfd_irq_raw_tt_err     (w_irq_raw_hw_we[26]),
    .o_cfd_irq_raw_tt_mark          (w_cfd_irq_raw_tt_mark),
    .i_hw_wdata_cfd_irq_raw_tt_mark (w_irq_raw_hw_data[25]),
    .i_hw_we_cfd_irq_raw_tt_mark    (w_irq_raw_hw_we[25]),
    .o_cfd_irq_raw_wake             (w_cfd_irq_raw_wake),
    .i_hw_wdata_cfd_irq_raw_wake    (w_irq_raw_hw_data[24]),
    .i_hw_we_cfd_irq_raw_wake       (w_irq_raw_hw_we[24]),
    .o_cfd_irq_raw_tout             (w_cfd_irq_raw_tout),
    .i_hw_wdata_cfd_irq_raw_tout    (w_irq_raw_hw_data[23]),
    .i_hw_we_cfd_irq_raw_tout       (w_irq_raw_hw_we[23]),
    .o_cfd_irq_raw_ts_wrap          (w_cfd_irq_raw_ts_wrap),
    .i_hw_wdata_cfd_irq_raw_ts_wrap (w_irq_raw_hw_data[22]),
    .i_hw_we_cfd_irq_raw_ts_wrap    (w_irq_raw_hw_we[22]),
    .o_cfd_irq_raw_ram_flt          (w_cfd_irq_raw_ram_flt),
    .i_hw_wdata_cfd_irq_raw_ram_flt (w_irq_raw_hw_data[21]),
    .i_hw_we_cfd_irq_raw_ram_flt    (w_irq_raw_hw_we[21]),
    .o_cfd_irq_raw_per_dat          (w_cfd_irq_raw_per_dat),
    .i_hw_wdata_cfd_irq_raw_per_dat (w_irq_raw_hw_data[20]),
    .i_hw_we_cfd_irq_raw_per_dat    (w_irq_raw_hw_we[20]),
    .o_cfd_irq_raw_per_arb          (w_cfd_irq_raw_per_arb),
    .i_hw_wdata_cfd_irq_raw_per_arb (w_irq_raw_hw_data[19]),
    .i_hw_we_cfd_irq_raw_per_arb    (w_irq_raw_hw_we[19]),
    .o_cfd_irq_raw_bus_off          (w_cfd_irq_raw_bus_off),
    .i_hw_wdata_cfd_irq_raw_bus_off (w_irq_raw_hw_data[18]),
    .i_hw_we_cfd_irq_raw_bus_off    (w_irq_raw_hw_we[18]),
    .o_cfd_irq_raw_err_psv          (w_cfd_irq_raw_err_psv),
    .i_hw_wdata_cfd_irq_raw_err_psv (w_irq_raw_hw_data[17]),
    .i_hw_we_cfd_irq_raw_err_psv    (w_irq_raw_hw_we[17]),
    .o_cfd_irq_raw_err_wrn          (w_cfd_irq_raw_err_wrn),
    .i_hw_wdata_cfd_irq_raw_err_wrn (w_irq_raw_hw_data[16]),
    .i_hw_we_cfd_irq_raw_err_wrn    (w_irq_raw_hw_we[16]),
    .o_cfd_irq_raw_txe_lst          (w_cfd_irq_raw_txe_lst),
    .i_hw_wdata_cfd_irq_raw_txe_lst (w_irq_raw_hw_data[15]),
    .i_hw_we_cfd_irq_raw_txe_lst    (w_irq_raw_hw_we[15]),
    .o_cfd_irq_raw_txe_ful          (w_cfd_irq_raw_txe_ful),
    .i_hw_wdata_cfd_irq_raw_txe_ful (w_irq_raw_hw_data[14]),
    .i_hw_we_cfd_irq_raw_txe_ful    (w_irq_raw_hw_we[14]),
    .o_cfd_irq_raw_txe_wm           (w_cfd_irq_raw_txe_wm),
    .i_hw_wdata_cfd_irq_raw_txe_wm  (w_irq_raw_hw_data[13]),
    .i_hw_we_cfd_irq_raw_txe_wm     (w_irq_raw_hw_we[13]),
    .o_cfd_irq_raw_txe_new          (w_cfd_irq_raw_txe_new),
    .i_hw_wdata_cfd_irq_raw_txe_new (w_irq_raw_hw_data[12]),
    .i_hw_we_cfd_irq_raw_txe_new    (w_irq_raw_hw_we[12]),
    .o_cfd_irq_raw_tx_emp           (w_cfd_irq_raw_tx_emp),
    .i_hw_wdata_cfd_irq_raw_tx_emp  (w_irq_raw_hw_data[11]),
    .i_hw_we_cfd_irq_raw_tx_emp     (w_irq_raw_hw_we[11]),
    .o_cfd_irq_raw_tx_can           (w_cfd_irq_raw_tx_can),
    .i_hw_wdata_cfd_irq_raw_tx_can  (w_irq_raw_hw_data[10]),
    .i_hw_we_cfd_irq_raw_tx_can     (w_irq_raw_hw_we[10]),
    .o_cfd_irq_raw_tx_done          (w_cfd_irq_raw_tx_done),
    .i_hw_wdata_cfd_irq_raw_tx_done (w_irq_raw_hw_data[9]),
    .i_hw_we_cfd_irq_raw_tx_done    (w_irq_raw_hw_we[9]),
    .o_cfd_irq_raw_rxb_new          (w_cfd_irq_raw_rxb_new),
    .i_hw_wdata_cfd_irq_raw_rxb_new (w_irq_raw_hw_data[8]),
    .i_hw_we_cfd_irq_raw_rxb_new    (w_irq_raw_hw_we[8]),
    .o_cfd_irq_raw_rx1_lst          (w_cfd_irq_raw_rx1_lst),
    .i_hw_wdata_cfd_irq_raw_rx1_lst (w_irq_raw_hw_data[7]),
    .i_hw_we_cfd_irq_raw_rx1_lst    (w_irq_raw_hw_we[7]),
    .o_cfd_irq_raw_rx1_ful          (w_cfd_irq_raw_rx1_ful),
    .i_hw_wdata_cfd_irq_raw_rx1_ful (w_irq_raw_hw_data[6]),
    .i_hw_we_cfd_irq_raw_rx1_ful    (w_irq_raw_hw_we[6]),
    .o_cfd_irq_raw_rx1_wm           (w_cfd_irq_raw_rx1_wm),
    .i_hw_wdata_cfd_irq_raw_rx1_wm  (w_irq_raw_hw_data[5]),
    .i_hw_we_cfd_irq_raw_rx1_wm     (w_irq_raw_hw_we[5]),
    .o_cfd_irq_raw_rx1_new          (w_cfd_irq_raw_rx1_new),
    .i_hw_wdata_cfd_irq_raw_rx1_new (w_irq_raw_hw_data[4]),
    .i_hw_we_cfd_irq_raw_rx1_new    (w_irq_raw_hw_we[4]),
    .o_cfd_irq_raw_rx0_lst          (w_cfd_irq_raw_rx0_lst),
    .i_hw_wdata_cfd_irq_raw_rx0_lst (w_irq_raw_hw_data[3]),
    .i_hw_we_cfd_irq_raw_rx0_lst    (w_irq_raw_hw_we[3]),
    .o_cfd_irq_raw_rx0_ful          (w_cfd_irq_raw_rx0_ful),
    .i_hw_wdata_cfd_irq_raw_rx0_ful (w_irq_raw_hw_data[2]),
    .i_hw_we_cfd_irq_raw_rx0_ful    (w_irq_raw_hw_we[2]),
    .o_cfd_irq_raw_rx0_wm           (w_cfd_irq_raw_rx0_wm),
    .i_hw_wdata_cfd_irq_raw_rx0_wm  (w_irq_raw_hw_data[1]),
    .i_hw_we_cfd_irq_raw_rx0_wm     (w_irq_raw_hw_we[1]),
    .o_cfd_irq_raw_rx0_new          (w_cfd_irq_raw_rx0_new),
    .i_hw_wdata_cfd_irq_raw_rx0_new (w_irq_raw_hw_data[0]),
    .i_hw_we_cfd_irq_raw_rx0_new    (w_irq_raw_hw_we[0]),
    .o_cfd_irq_en_hpm               (w_cfd_irq_en_hpm),
    .o_cfd_irq_en_dom_to            (w_cfd_irq_en_dom_to),
    .o_cfd_irq_en_saf_oth           (w_cfd_irq_en_saf_oth),
    .o_cfd_irq_en_saf_unc           (w_cfd_irq_en_saf_unc),
    .o_cfd_irq_en_saf_cor           (w_cfd_irq_en_saf_cor),
    .o_cfd_irq_en_tt_err            (w_cfd_irq_en_tt_err),
    .o_cfd_irq_en_tt_mark           (w_cfd_irq_en_tt_mark),
    .o_cfd_irq_en_wake              (w_cfd_irq_en_wake),
    .o_cfd_irq_en_tout              (w_cfd_irq_en_tout),
    .o_cfd_irq_en_ts_wrap           (w_cfd_irq_en_ts_wrap),
    .o_cfd_irq_en_ram_flt           (w_cfd_irq_en_ram_flt),
    .o_cfd_irq_en_per_dat           (w_cfd_irq_en_per_dat),
    .o_cfd_irq_en_per_arb           (w_cfd_irq_en_per_arb),
    .o_cfd_irq_en_bus_off           (w_cfd_irq_en_bus_off),
    .o_cfd_irq_en_err_psv           (w_cfd_irq_en_err_psv),
    .o_cfd_irq_en_err_wrn           (w_cfd_irq_en_err_wrn),
    .o_cfd_irq_en_txe_lst           (w_cfd_irq_en_txe_lst),
    .o_cfd_irq_en_txe_ful           (w_cfd_irq_en_txe_ful),
    .o_cfd_irq_en_txe_wm            (w_cfd_irq_en_txe_wm),
    .o_cfd_irq_en_txe_new           (w_cfd_irq_en_txe_new),
    .o_cfd_irq_en_tx_emp            (w_cfd_irq_en_tx_emp),
    .o_cfd_irq_en_tx_can            (w_cfd_irq_en_tx_can),
    .o_cfd_irq_en_tx_done           (w_cfd_irq_en_tx_done),
    .o_cfd_irq_en_rxb_new           (w_cfd_irq_en_rxb_new),
    .o_cfd_irq_en_rx1_lst           (w_cfd_irq_en_rx1_lst),
    .o_cfd_irq_en_rx1_ful           (w_cfd_irq_en_rx1_ful),
    .o_cfd_irq_en_rx1_wm            (w_cfd_irq_en_rx1_wm),
    .o_cfd_irq_en_rx1_new           (w_cfd_irq_en_rx1_new),
    .o_cfd_irq_en_rx0_lst           (w_cfd_irq_en_rx0_lst),
    .o_cfd_irq_en_rx0_ful           (w_cfd_irq_en_rx0_ful),
    .o_cfd_irq_en_rx0_wm            (w_cfd_irq_en_rx0_wm),
    .o_cfd_irq_en_rx0_new           (w_cfd_irq_en_rx0_new),
    .o_cfd_irq_inj_hpm              (w_cfd_irq_inj_hpm),
    .o_cfd_irq_inj_dom_to           (w_cfd_irq_inj_dom_to),
    .o_cfd_irq_inj_saf_oth          (w_cfd_irq_inj_saf_oth),
    .o_cfd_irq_inj_saf_unc          (w_cfd_irq_inj_saf_unc),
    .o_cfd_irq_inj_saf_cor          (w_cfd_irq_inj_saf_cor),
    .o_cfd_irq_inj_tt_err           (w_cfd_irq_inj_tt_err),
    .o_cfd_irq_inj_tt_mark          (w_cfd_irq_inj_tt_mark),
    .o_cfd_irq_inj_wake             (w_cfd_irq_inj_wake),
    .o_cfd_irq_inj_tout             (w_cfd_irq_inj_tout),
    .o_cfd_irq_inj_ts_wrap          (w_cfd_irq_inj_ts_wrap),
    .o_cfd_irq_inj_ram_flt          (w_cfd_irq_inj_ram_flt),
    .o_cfd_irq_inj_per_dat          (w_cfd_irq_inj_per_dat),
    .o_cfd_irq_inj_per_arb          (w_cfd_irq_inj_per_arb),
    .o_cfd_irq_inj_bus_off          (w_cfd_irq_inj_bus_off),
    .o_cfd_irq_inj_err_psv          (w_cfd_irq_inj_err_psv),
    .o_cfd_irq_inj_err_wrn          (w_cfd_irq_inj_err_wrn),
    .o_cfd_irq_inj_txe_lst          (w_cfd_irq_inj_txe_lst),
    .o_cfd_irq_inj_txe_ful          (w_cfd_irq_inj_txe_ful),
    .o_cfd_irq_inj_txe_wm           (w_cfd_irq_inj_txe_wm),
    .o_cfd_irq_inj_txe_new          (w_cfd_irq_inj_txe_new),
    .o_cfd_irq_inj_tx_emp           (w_cfd_irq_inj_tx_emp),
    .o_cfd_irq_inj_tx_can           (w_cfd_irq_inj_tx_can),
    .o_cfd_irq_inj_tx_done          (w_cfd_irq_inj_tx_done),
    .o_cfd_irq_inj_rxb_new          (w_cfd_irq_inj_rxb_new),
    .o_cfd_irq_inj_rx1_lst          (w_cfd_irq_inj_rx1_lst),
    .o_cfd_irq_inj_rx1_ful          (w_cfd_irq_inj_rx1_ful),
    .o_cfd_irq_inj_rx1_wm           (w_cfd_irq_inj_rx1_wm),
    .o_cfd_irq_inj_rx1_new          (w_cfd_irq_inj_rx1_new),
    .o_cfd_irq_inj_rx0_lst          (w_cfd_irq_inj_rx0_lst),
    .o_cfd_irq_inj_rx0_ful          (w_cfd_irq_inj_rx0_ful),
    .o_cfd_irq_inj_rx0_wm           (w_cfd_irq_inj_rx0_wm),
    .o_cfd_irq_inj_rx0_new          (w_cfd_irq_inj_rx0_new),
    .i_cfd_irq_sts_hpm              (w_irq_sts[31]),
    .i_cfd_irq_sts_dom_to           (w_irq_sts[30]),
    .i_cfd_irq_sts_saf_oth          (w_irq_sts[29]),
    .i_cfd_irq_sts_saf_unc          (w_irq_sts[28]),
    .i_cfd_irq_sts_saf_cor          (w_irq_sts[27]),
    .i_cfd_irq_sts_tt_err           (w_irq_sts[26]),
    .i_cfd_irq_sts_tt_mark          (w_irq_sts[25]),
    .i_cfd_irq_sts_wake             (w_irq_sts[24]),
    .i_cfd_irq_sts_tout             (w_irq_sts[23]),
    .i_cfd_irq_sts_ts_wrap          (w_irq_sts[22]),
    .i_cfd_irq_sts_ram_flt          (w_irq_sts[21]),
    .i_cfd_irq_sts_per_dat          (w_irq_sts[20]),
    .i_cfd_irq_sts_per_arb          (w_irq_sts[19]),
    .i_cfd_irq_sts_bus_off          (w_irq_sts[18]),
    .i_cfd_irq_sts_err_psv          (w_irq_sts[17]),
    .i_cfd_irq_sts_err_wrn          (w_irq_sts[16]),
    .i_cfd_irq_sts_txe_lst          (w_irq_sts[15]),
    .i_cfd_irq_sts_txe_ful          (w_irq_sts[14]),
    .i_cfd_irq_sts_txe_wm           (w_irq_sts[13]),
    .i_cfd_irq_sts_txe_new          (w_irq_sts[12]),
    .i_cfd_irq_sts_tx_emp           (w_irq_sts[11]),
    .i_cfd_irq_sts_tx_can           (w_irq_sts[10]),
    .i_cfd_irq_sts_tx_done          (w_irq_sts[9]),
    .i_cfd_irq_sts_rxb_new          (w_irq_sts[8]),
    .i_cfd_irq_sts_rx1_lst          (w_irq_sts[7]),
    .i_cfd_irq_sts_rx1_ful          (w_irq_sts[6]),
    .i_cfd_irq_sts_rx1_wm           (w_irq_sts[5]),
    .i_cfd_irq_sts_rx1_new          (w_irq_sts[4]),
    .i_cfd_irq_sts_rx0_lst          (w_irq_sts[3]),
    .i_cfd_irq_sts_rx0_ful          (w_irq_sts[2]),
    .i_cfd_irq_sts_rx0_wm           (w_irq_sts[1]),
    .i_cfd_irq_sts_rx0_new          (w_irq_sts[0]),
    .o_cfd_irq_line_hpm             (w_cfd_irq_line_hpm),
    .o_cfd_irq_line_dom_to          (w_cfd_irq_line_dom_to),
    .o_cfd_irq_line_saf_oth         (w_cfd_irq_line_saf_oth),
    .o_cfd_irq_line_saf_unc         (w_cfd_irq_line_saf_unc),
    .o_cfd_irq_line_saf_cor         (w_cfd_irq_line_saf_cor),
    .o_cfd_irq_line_tt_err          (w_cfd_irq_line_tt_err),
    .o_cfd_irq_line_tt_mark         (w_cfd_irq_line_tt_mark),
    .o_cfd_irq_line_wake            (w_cfd_irq_line_wake),
    .o_cfd_irq_line_tout            (w_cfd_irq_line_tout),
    .o_cfd_irq_line_ts_wrap         (w_cfd_irq_line_ts_wrap),
    .o_cfd_irq_line_ram_flt         (w_cfd_irq_line_ram_flt),
    .o_cfd_irq_line_per_dat         (w_cfd_irq_line_per_dat),
    .o_cfd_irq_line_per_arb         (w_cfd_irq_line_per_arb),
    .o_cfd_irq_line_bus_off         (w_cfd_irq_line_bus_off),
    .o_cfd_irq_line_err_psv         (w_cfd_irq_line_err_psv),
    .o_cfd_irq_line_err_wrn         (w_cfd_irq_line_err_wrn),
    .o_cfd_irq_line_txe_lst         (w_cfd_irq_line_txe_lst),
    .o_cfd_irq_line_txe_ful         (w_cfd_irq_line_txe_ful),
    .o_cfd_irq_line_txe_wm          (w_cfd_irq_line_txe_wm),
    .o_cfd_irq_line_txe_new         (w_cfd_irq_line_txe_new),
    .o_cfd_irq_line_tx_emp          (w_cfd_irq_line_tx_emp),
    .o_cfd_irq_line_tx_can          (w_cfd_irq_line_tx_can),
    .o_cfd_irq_line_tx_done         (w_cfd_irq_line_tx_done),
    .o_cfd_irq_line_rxb_new         (w_cfd_irq_line_rxb_new),
    .o_cfd_irq_line_rx1_lst         (w_cfd_irq_line_rx1_lst),
    .o_cfd_irq_line_rx1_ful         (w_cfd_irq_line_rx1_ful),
    .o_cfd_irq_line_rx1_wm          (w_cfd_irq_line_rx1_wm),
    .o_cfd_irq_line_rx1_new         (w_cfd_irq_line_rx1_new),
    .o_cfd_irq_line_rx0_lst         (w_cfd_irq_line_rx0_lst),
    .o_cfd_irq_line_rx0_ful         (w_cfd_irq_line_rx0_ful),
    .o_cfd_irq_line_rx0_wm          (w_cfd_irq_line_rx0_wm),
    .o_cfd_irq_line_rx0_new         (w_cfd_irq_line_rx0_new),
    .o_cfd_irq_gen_line1_en         (w_cfd_irq_gen_line1_en),
    .o_cfd_irq_gen_line0_en         (w_cfd_irq_gen_line0_en),
    .o_cfd_gfc_rrfe                 (w_cfd_gfc_rrfe),
    .o_cfd_gfc_rrfs                 (w_cfd_gfc_rrfs),
    .o_cfd_gfc_anfe                 (w_cfd_gfc_anfe),
    .o_cfd_gfc_anfs                 (w_cfd_gfc_anfs),
    .o_cfd_xidam_xidam              (w_cfd_xidam_xidam),
    .o_cfd_sf_cfg_sf_num            (w_cfd_sf_cfg_sf_num),
    .o_cfd_sf_cfg_sf_start          (w_cfd_sf_cfg_sf_start),
    .o_cfd_ef_cfg_ef_num            (w_cfd_ef_cfg_ef_num),
    .o_cfd_ef_cfg_ef_start          (w_cfd_ef_cfg_ef_start),
    .o_cfd_rxf0_cfg_ovw             (w_cfd_rxf0_cfg_ovw),
    .o_cfd_rxf0_cfg_wm              (w_cfd_rxf0_cfg_wm),
    .o_cfd_rxf0_cfg_num             (w_cfd_rxf0_cfg_num),
    .o_cfd_rxf0_cfg_start           (w_cfd_rxf0_cfg_start),
    .o_cfd_rxf1_cfg_ovw             (w_cfd_rxf1_cfg_ovw),
    .o_cfd_rxf1_cfg_wm              (w_cfd_rxf1_cfg_wm),
    .o_cfd_rxf1_cfg_num             (w_cfd_rxf1_cfg_num),
    .o_cfd_rxf1_cfg_start           (w_cfd_rxf1_cfg_start),
    .o_cfd_rxb_cfg_num              (w_cfd_rxb_cfg_num),
    .o_cfd_rxb_cfg_start            (w_cfd_rxb_cfg_start),
    .o_cfd_esz_txb_dsz              (w_cfd_esz_txb_dsz),
    .o_cfd_esz_rxb_dsz              (w_cfd_esz_rxb_dsz),
    .o_cfd_esz_rxf1_dsz             (w_cfd_esz_rxf1_dsz),
    .o_cfd_esz_rxf0_dsz             (w_cfd_esz_rxf0_dsz),
    .o_cfd_txb_cfg_qmode            (w_cfd_txb_cfg_qmode),
    .o_cfd_txb_cfg_fifo_num         (w_cfd_txb_cfg_fifo_num),
    .o_cfd_txb_cfg_ded_num          (w_cfd_txb_cfg_ded_num),
    .o_cfd_txb_cfg_start            (w_cfd_txb_cfg_start),
    .o_cfd_txe_cfg_mm16             (w_cfd_txe_cfg_mm16),
    .o_cfd_txe_cfg_wm               (w_cfd_txe_cfg_wm),
    .o_cfd_txe_cfg_num              (w_cfd_txe_cfg_num),
    .o_cfd_txe_cfg_start            (w_cfd_txe_cfg_start),
    .o_cfd_trig_cfg_num             (w_cfd_trig_cfg_num),
    .o_cfd_trig_cfg_start           (w_cfd_trig_cfg_start),
    .o_cfd_mram_wdt_dma_lim         (w_cfd_mram_wdt_dma_lim),
    .o_cfd_mram_wdt_wdt_en          (w_cfd_mram_wdt_wdt_en),
    .o_cfd_mram_wdt_limit           (w_cfd_mram_wdt_limit),
    .o_cfd_bo_cfg_bo_cnt            (w_cfd_bo_cfg_bo_cnt),
    .i_cfd_srst_srst_busy           (w_soft_rst_busy_bus),
    .o_cfd_srst_soft_rst            (w_cfd_srst_soft_rst),
    .i_hw_wdata_cfd_srst_soft_rst   (1'b0),
    .i_hw_we_cfd_srst_soft_rst      (w_soft_rst_done_bus),
    .i_cfd_rxf0_sts_lost            (w_cfd_rxf0_sts_lost),
    .i_cfd_rxf0_sts_full            (w_cfd_rxf0_sts_full),
    .i_cfd_rxf0_sts_fill            (w_cfd_rxf0_sts_fill),
    .i_cfd_rxf0_sts_pidx            (w_cfd_rxf0_sts_pidx),
    .i_cfd_rxf0_sts_gidx            (w_cfd_rxf0_sts_gidx),
    .o_cfd_rxf0_ack_ack_go          (w_cfd_rxf0_ack_ack_go),
    .i_hw_wdata_cfd_rxf0_ack_ack_go (1'b0),
    .i_hw_we_cfd_rxf0_ack_ack_go    (w_cfd_rxf0_ack_clear),
    .o_cfd_rxf0_ack_ack_idx         (w_cfd_rxf0_ack_ack_idx),
    .i_cfd_rxf1_sts_lost            (w_cfd_rxf1_sts_lost),
    .i_cfd_rxf1_sts_full            (w_cfd_rxf1_sts_full),
    .i_cfd_rxf1_sts_fill            (w_cfd_rxf1_sts_fill),
    .i_cfd_rxf1_sts_pidx            (w_cfd_rxf1_sts_pidx),
    .i_cfd_rxf1_sts_gidx            (w_cfd_rxf1_sts_gidx),
    .o_cfd_rxf1_ack_ack_go          (w_cfd_rxf1_ack_ack_go),
    .i_hw_wdata_cfd_rxf1_ack_ack_go (1'b0),
    .i_hw_we_cfd_rxf1_ack_ack_go    (w_cfd_rxf1_ack_clear),
    .o_cfd_rxf1_ack_ack_idx         (w_cfd_rxf1_ack_ack_idx),
    .o_cfd_rxb_nd0_newd             (w_cfd_rxb_nd0_newd),
    .i_hw_set_cfd_rxb_nd0_newd      (w_cfd_rxb_nd0_set),
    .i_hw_clr_cfd_rxb_nd0_newd      (w_rxb_nd_srst_clr_bus),
    .o_cfd_rxb_nd1_newd             (w_cfd_rxb_nd1_newd),
    .i_hw_set_cfd_rxb_nd1_newd      (w_cfd_rxb_nd1_set),
    .i_hw_clr_cfd_rxb_nd1_newd      (w_rxb_nd_srst_clr_bus),
    .o_cfd_hpm_sts_hp_vld           (w_unused_cfd_hpm_sts_hp_vld),
    .i_hw_wdata_cfd_hpm_sts_hp_vld  (w_cfd_hpm_sts_hp_vld_hw_wdata),
    .i_hw_we_cfd_hpm_sts_hp_vld     (w_cfd_hpm_sts_hp_vld_hw_we),
    .i_cfd_hpm_sts_hp_idx           (w_cfd_hpm_sts_hp_idx),
    .i_cfd_hpm_sts_hp_fifo          (w_cfd_hpm_sts_hp_fifo),
    .i_cfd_hpm_sts_hp_fidx          (w_cfd_hpm_sts_hp_fidx),
    .i_cfd_rx_sts_flt_peak          (w_cfd_rx_sts_flt_peak),
    .i_cfd_rx_sts_flt_busy          (w_cfd_rx_sts_flt_busy),
    .o_cfd_rx_sts_ovr               (w_unused_cfd_rx_sts_ovr),
    .i_hw_wdata_cfd_rx_sts_ovr      (1'b1),
    .i_hw_we_cfd_rx_sts_ovr         (w_rx_overflow_bus | w_rx_drain_ovr_bus),
    .o_cfd_txb_req_req              (w_cfd_txb_req_req),
    .i_hw_wdata_cfd_txb_req_req     (w_req_hw_wdata),
    .i_hw_we_cfd_txb_req_req        (w_req_hw_we),
    .o_cfd_txb_cancel_creq          (w_cfd_txb_cancel_creq),
    .i_hw_wdata_cfd_txb_cancel_creq (w_cancel_hw_wdata),
    .i_hw_we_cfd_txb_cancel_creq    (w_cancel_hw_we),
    .o_cfd_txb_done_done            (w_cfd_txb_done_done),
    .i_hw_set_cfd_txb_done_done     (w_done_hw_set),
    .i_hw_clr_cfd_txb_done_done     (w_txb_sts_hw_clr),
    .o_cfd_txb_cdone_cdn            (w_cfd_txb_cdone_cdn),
    .i_hw_set_cfd_txb_cdone_cdn     (w_cdone_hw_set),
    .i_hw_clr_cfd_txb_cdone_cdn     (w_txb_sts_hw_clr),
    .o_cfd_txb_ie_done_ie           (w_cfd_txb_ie_done_ie),
    .o_cfd_txb_cie_canc_ie          (w_cfd_txb_cie_canc_ie),
    .o_cfd_txb_trtx_conf            (w_cfd_txb_trtx_conf),
    .i_hw_wdata_cfd_txb_trtx_conf   (w_confirm_hw_wdata),
    .i_hw_we_cfd_txb_trtx_conf      (w_confirm_hw_we),
    .i_cfd_txb_dreq_data_req        (w_cfd_txb_dreq_data_req),
    .i_cfd_txf_sts_full             (w_cfd_txf_sts_full),
    .i_cfd_txf_sts_pidx             (w_cfd_txf_sts_pidx),
    .i_cfd_txf_sts_gidx             (w_cfd_txf_sts_gidx),
    .i_cfd_txf_sts_free             (w_cfd_txf_sts_free),
    .i_cfd_txe_sts_full             (w_cfd_txe_sts_full),
    .i_cfd_txe_sts_pidx             (w_cfd_txe_sts_pidx),
    .i_cfd_txe_sts_gidx             (w_cfd_txe_sts_gidx),
    .i_cfd_txe_sts_fill             (w_cfd_txe_sts_fill),
    .o_cfd_txe_ack_ack_go           (w_cfd_txe_ack_ack_go),
    .i_hw_wdata_cfd_txe_ack_ack_go  (w_txe_ack_hw_wdata),
    .i_hw_we_cfd_txe_ack_ack_go     (w_txe_ack_hw_we),
    .o_cfd_txe_ack_ack_idx          (w_cfd_txe_ack_ack_idx),
    .o_cfd_txr_cfg_retry_max        (w_cfd_txr_cfg_retry_max),
    .o_cfd_ts_cfg_ts_pres           (w_cfd_ts_cfg_ts_pres),
    .o_cfd_ts_cfg_ts_sel            (w_cfd_ts_cfg_ts_sel),
    // the timestamp counter of the CAN domain, read through the status snapshot (CDC-004): no
    // direct crossing
    .i_cfd_ts_cnt_ts_val            (w_sts_bus[164:133]),
    .o_cfd_tout_cfg_tout_per        (w_cfd_tout_cfg_tout_per),
    .o_cfd_tout_cfg_tout_sel        (w_cfd_tout_cfg_tout_sel),
    .o_cfd_tout_cfg_tout_on         (w_cfd_tout_cfg_tout_on),
    .i_cfd_tout_cnt_tout_val        (w_tout_count),
    .o_cfd_dma_cfg_dma_to           (w_cfd_dma_cfg_dma_to),
    .o_cfd_dma_cfg_txe_burst        (w_cfd_dma_cfg_txe_burst),
    .o_cfd_dma_cfg_rx1_burst        (w_cfd_dma_cfg_rx1_burst),
    .o_cfd_dma_cfg_rx0_burst        (w_cfd_dma_cfg_rx0_burst),
    .o_cfd_dma_cfg_txe_dma          (w_cfd_dma_cfg_txe_dma),
    .o_cfd_dma_cfg_tx_dma           (w_cfd_dma_cfg_tx_dma),
    .o_cfd_dma_cfg_rx1_dma          (w_cfd_dma_cfg_rx1_dma),
    .o_cfd_dma_cfg_rx0_dma          (w_cfd_dma_cfg_rx0_dma),
    .i_cfd_dma_sts_txe_fl           (w_flush[3]),
    .i_cfd_dma_sts_rx1_fl           (w_flush[1]),
    .i_cfd_dma_sts_rx0_fl           (w_flush[0]),
    .i_cfd_dma_sts_txe_req          (w_req_sts[3]),
    .i_cfd_dma_sts_tx_req           (w_req_sts[2]),
    .i_cfd_dma_sts_rx1_req          (w_req_sts[1]),
    .i_cfd_dma_sts_rx0_req          (w_req_sts[0]),
    .o_cfd_txb_fail_fail            (w_cfd_txb_fail_fail),
    .i_hw_set_cfd_txb_fail_fail     (w_fail_hw_set),
    .i_hw_clr_cfd_txb_fail_fail     (w_txb_sts_hw_clr),
    .o_cfd_txp_cfg_exp_en           (w_cfd_txp_cfg_exp_en),
    .o_cfd_txp_cfg_prio_mode        (w_cfd_txp_cfg_prio_mode),
    .o_cfd_pn_cfg_pn_on             (w_cfd_pn_cfg_pn_on),
    .o_cfd_dom_cfg_dom_lim          (w_cfd_dom_cfg_dom_lim),
    .o_cfd_wksrc_slp_blk            (w_unused_cfd_wksrc_slp_blk),
    .i_hw_wdata_cfd_wksrc_slp_blk   (w_sts_bus[127]),
    .i_hw_we_cfd_wksrc_slp_blk      (w_wksrc_we_bus[3]),
    .i_cfd_wksrc_wuf_idx            (w_sts_bus[46:43]),
    .o_cfd_wksrc_src_wuf            (w_unused_cfd_wksrc_src_wuf),
    .i_hw_wdata_cfd_wksrc_src_wuf   (w_sts_bus[128]),
    .i_hw_we_cfd_wksrc_src_wuf      (w_wksrc_we_bus[2]),
    .o_cfd_wksrc_src_trcv           (w_unused_cfd_wksrc_src_trcv),
    .i_hw_wdata_cfd_wksrc_src_trcv  (w_sts_bus[129]),
    .i_hw_we_cfd_wksrc_src_trcv     (w_wksrc_we_bus[1]),
    .o_cfd_wksrc_src_bus            (w_unused_cfd_wksrc_src_bus),
    .i_hw_wdata_cfd_wksrc_src_bus   (w_sts_bus[130]),
    .i_hw_we_cfd_wksrc_src_bus      (w_wksrc_we_bus[0]),
    .o_cfd_pnf_id_pnf_on            (w_cfd_pnf_id_pnf_on),
    .o_cfd_pnf_id_pnf_xtd           (w_cfd_pnf_id_pnf_xtd),
    .o_cfd_pnf_id_pnf_id            (w_cfd_pnf_id_pnf_id),
    .o_cfd_pnf_idm_pnf_idm          (w_cfd_pnf_idm_pnf_idm),
    .o_cfd_pnf_dlc_pnf_dlc_en       (w_cfd_pnf_dlc_pnf_dlc_en),
    .o_cfd_pnf_dlc_pnf_dlc          (w_cfd_pnf_dlc_pnf_dlc),
    .o_cfd_pnf_d0_pnf_d0            (w_cfd_pnf_d0_pnf_d0),
    .o_cfd_pnf_d1_pnf_d1            (w_cfd_pnf_d1_pnf_d1),
    .o_cfd_pnf_dm0_pnf_dm0          (w_cfd_pnf_dm0_pnf_dm0),
    .o_cfd_pnf_dm1_pnf_dm1          (w_cfd_pnf_dm1_pnf_dm1),
    .o_cfd_tt_cfg_refo              (w_cfd_tt_cfg_refo),
    .o_cfd_tt_cfg_ccm               (w_cfd_tt_cfg_ccm),
    .o_cfd_tt_cfg_tm_prio           (w_cfd_tt_cfg_tm_prio),
    .o_cfd_tt_cfg_tm_en             (w_cfd_tt_cfg_tm_en),
    .o_cfd_tt_cfg_tt_mode           (w_cfd_tt_cfg_tt_mode),
    .o_cfd_tt_ref_ref_xtd           (w_cfd_tt_ref_ref_xtd),
    .o_cfd_tt_ref_ref_id            (w_cfd_tt_ref_ref_id),
    .o_cfd_tt_turn_numcfg           (w_cfd_tt_turn_numcfg),
    .o_cfd_tt_turd_ldsdl            (w_cfd_tt_turd_ldsdl),
    .o_cfd_tt_turd_denom            (w_cfd_tt_turd_denom),
    .o_cfd_tt_mtx_tew               (w_cfd_tt_mtx_tew),
    .o_cfd_tt_mtx_rdlc              (w_cfd_tt_mtx_rdlc),
    .o_cfd_tt_mtx_ett               (w_cfd_tt_mtx_ett),
    .o_cfd_tt_wd_kick               (w_cfd_tt_wd_kick),
    .i_hw_wdata_cfd_tt_wd_kick      (1'b0),
    .i_hw_we_cfd_tt_wd_kick         (w_cmd_done_bus[1]),
    .o_cfd_tt_wd_appwd_lim          (w_cfd_tt_wd_appwd_lim),
    .i_cfd_tt_sts_ttel              (w_sts_bus[49:48]),
    .i_cfd_tt_sts_tt_fail           (w_sts_bus[47]),
    .i_cfd_tt_sts_cyc_cnt           (w_sts_bus[55:50]),
    .i_cfd_tt_sts_master_st         (w_sts_bus[132:131]),
    .i_cfd_tt_sts_sync_st           (w_sts_bus[57:56]),
    .i_cfd_tt_ctime_cyc_time        (w_sts_bus[73:58]),
    .i_cfd_tt_gtime_glob_time       (w_sts_bus[89:74]),
    .i_cfd_tt_ltime_loc_time        (w_sts_bus[105:90]),
    .i_cfd_tt_swt_swt_time          (w_sts_bus[121:106]),
    .o_cfd_tt_tmark_tm_src          (w_cfd_tt_tmark_tm_src),
    .o_cfd_tt_tmark_tmark           (w_cfd_tt_tmark_tmark),
    .i_cfd_tt_clk_qgtp              (w_sts_bus[122]),
    .i_cfd_tt_clk_qcs               (w_sts_bus[123]),
    .o_cfd_tt_clk_sgt               (w_cfd_tt_clk_sgt),
    .i_hw_wdata_cfd_tt_clk_sgt      (1'b0),
    .i_hw_we_cfd_tt_clk_sgt         (w_cmd_done_bus[4]),
    .o_cfd_tt_clk_ecs               (w_cfd_tt_clk_ecs),
    .i_hw_wdata_cfd_tt_clk_ecs      (1'b0),
    .i_hw_we_cfd_tt_clk_ecs         (w_cmd_done_bus[5]),
    .o_cfd_tt_clk_sws               (w_cfd_tt_clk_sws),
    .o_cfd_tt_gpre_gt_pre           (w_cfd_tt_gpre_gt_pre),
    .i_cfd_tt_gap_in_gap            (w_sts_bus[126]),
    .o_cfd_tt_gap_epe               (w_cfd_tt_gap_epe),
    .o_cfd_tt_gap_tmg               (w_cfd_tt_gap_tmg),
    .o_cfd_tt_gap_fgp               (w_cfd_tt_gap_fgp),
    .i_hw_wdata_cfd_tt_gap_fgp      (1'b0),
    .i_hw_we_cfd_tt_gap_fgp         (w_cmd_done_bus[3]),
    .o_cfd_tt_gap_nig               (w_cfd_tt_gap_nig),
    .i_hw_wdata_cfd_tt_gap_nig      (1'b0),
    .i_hw_we_cfd_tt_gap_nig         (w_cmd_done_bus[2]),
    .o_cfd_ttb_per_per              (w_cfd_ttb_per_per),
    .o_cfd_ttb_miss_miss            (w_cfd_ttb_miss_miss),
    .i_hw_wdata_cfd_ttb_miss_miss   (w_cfd_ttb_miss_wdata),
    .i_hw_we_cfd_ttb_miss_miss      (w_cfd_ttb_miss_we),
    .o_cfd_ttr_miss0_miss           (w_cfd_ttr_miss0_miss),
    .i_hw_wdata_cfd_ttr_miss0_miss  (w_cfd_ttr_miss0_wdata),
    .i_hw_we_cfd_ttr_miss0_miss     (w_cfd_ttr_miss0_we),
    .o_cfd_ttr_miss1_miss           (w_cfd_ttr_miss1_miss),
    .i_hw_wdata_cfd_ttr_miss1_miss  (w_cfd_ttr_miss1_wdata),
    .i_hw_we_cfd_ttr_miss1_miss     (w_cfd_ttr_miss1_we),
    .o_cfd_ttirq_raw_sbc            (w_cfd_ttirq_raw_sbc),
    .i_hw_wdata_cfd_ttirq_raw_sbc   (w_tt_irq_raw_hw_data[15]),
    .i_hw_we_cfd_ttirq_raw_sbc      (w_tt_irq_raw_hw_we[15]),
    .o_cfd_ttirq_raw_ssm            (w_cfd_ttirq_raw_ssm),
    .i_hw_wdata_cfd_ttirq_raw_ssm   (w_tt_irq_raw_hw_data[14]),
    .i_hw_we_cfd_ttirq_raw_ssm      (w_tt_irq_raw_hw_we[14]),
    .o_cfd_ttirq_raw_csm            (w_cfd_ttirq_raw_csm),
    .i_hw_wdata_cfd_ttirq_raw_csm   (w_tt_irq_raw_hw_data[13]),
    .i_hw_we_cfd_ttirq_raw_csm      (w_tt_irq_raw_hw_we[13]),
    .o_cfd_ttirq_raw_gap            (w_cfd_ttirq_raw_gap),
    .i_hw_wdata_cfd_ttirq_raw_gap   (w_tt_irq_raw_hw_data[12]),
    .i_hw_we_cfd_ttirq_raw_gap      (w_tt_irq_raw_hw_we[12]),
    .o_cfd_ttirq_raw_tmi            (w_cfd_ttirq_raw_tmi),
    .i_hw_wdata_cfd_ttirq_raw_tmi   (w_tt_irq_raw_hw_data[11]),
    .i_hw_we_cfd_ttirq_raw_tmi      (w_tt_irq_raw_hw_we[11]),
    .o_cfd_ttirq_raw_swe            (w_cfd_ttirq_raw_swe),
    .i_hw_wdata_cfd_ttirq_raw_swe   (w_tt_irq_raw_hw_data[10]),
    .i_hw_we_cfd_ttirq_raw_swe      (w_tt_irq_raw_hw_we[10]),
    .o_cfd_ttirq_raw_gtw            (w_cfd_ttirq_raw_gtw),
    .i_hw_wdata_cfd_ttirq_raw_gtw   (w_tt_irq_raw_hw_data[9]),
    .i_hw_we_cfd_ttirq_raw_gtw      (w_tt_irq_raw_hw_we[9]),
    .o_cfd_ttirq_raw_dis            (w_cfd_ttirq_raw_dis),
    .i_hw_wdata_cfd_ttirq_raw_dis   (w_tt_irq_raw_hw_data[8]),
    .i_hw_we_cfd_ttirq_raw_dis      (w_tt_irq_raw_hw_we[8]),
    .o_cfd_ttirq_raw_gte            (w_cfd_ttirq_raw_gte),
    .i_hw_wdata_cfd_ttirq_raw_gte   (w_tt_irq_raw_hw_data[7]),
    .i_hw_we_cfd_ttirq_raw_gte      (w_tt_irq_raw_hw_we[7]),
    .o_cfd_ttirq_raw_txu            (w_cfd_ttirq_raw_txu),
    .i_hw_wdata_cfd_ttirq_raw_txu   (w_tt_irq_raw_hw_data[6]),
    .i_hw_we_cfd_ttirq_raw_txu      (w_tt_irq_raw_hw_we[6]),
    .o_cfd_ttirq_raw_txo            (w_cfd_ttirq_raw_txo),
    .i_hw_wdata_cfd_ttirq_raw_txo   (w_tt_irq_raw_hw_data[5]),
    .i_hw_we_cfd_ttirq_raw_txo      (w_tt_irq_raw_hw_we[5]),
    .o_cfd_ttirq_raw_cel            (w_cfd_ttirq_raw_cel),
    .i_hw_wdata_cfd_ttirq_raw_cel   (w_tt_irq_raw_hw_data[4]),
    .i_hw_we_cfd_ttirq_raw_cel      (w_tt_irq_raw_hw_we[4]),
    .o_cfd_ttirq_raw_iwt            (w_cfd_ttirq_raw_iwt),
    .i_hw_wdata_cfd_ttirq_raw_iwt   (w_tt_irq_raw_hw_data[3]),
    .i_hw_we_cfd_ttirq_raw_iwt      (w_tt_irq_raw_hw_we[3]),
    .o_cfd_ttirq_raw_wtr            (w_cfd_ttirq_raw_wtr),
    .i_hw_wdata_cfd_ttirq_raw_wtr   (w_tt_irq_raw_hw_data[2]),
    .i_hw_we_cfd_ttirq_raw_wtr      (w_tt_irq_raw_hw_we[2]),
    .o_cfd_ttirq_raw_apw            (w_cfd_ttirq_raw_apw),
    .i_hw_wdata_cfd_ttirq_raw_apw   (w_tt_irq_raw_hw_data[1]),
    .i_hw_we_cfd_ttirq_raw_apw      (w_tt_irq_raw_hw_we[1]),
    .o_cfd_ttirq_raw_cfe            (w_cfd_ttirq_raw_cfe),
    .i_hw_wdata_cfd_ttirq_raw_cfe   (w_tt_irq_raw_hw_data[0]),
    .i_hw_we_cfd_ttirq_raw_cfe      (w_tt_irq_raw_hw_we[0]),
    .o_cfd_ttirq_en_sbc             (w_cfd_ttirq_en_sbc),
    .o_cfd_ttirq_en_ssm             (w_cfd_ttirq_en_ssm),
    .o_cfd_ttirq_en_csm             (w_cfd_ttirq_en_csm),
    .o_cfd_ttirq_en_gap             (w_cfd_ttirq_en_gap),
    .o_cfd_ttirq_en_tmi             (w_cfd_ttirq_en_tmi),
    .o_cfd_ttirq_en_swe             (w_cfd_ttirq_en_swe),
    .o_cfd_ttirq_en_gtw             (w_cfd_ttirq_en_gtw),
    .o_cfd_ttirq_en_dis             (w_cfd_ttirq_en_dis),
    .o_cfd_ttirq_en_gte             (w_cfd_ttirq_en_gte),
    .o_cfd_ttirq_en_txu             (w_cfd_ttirq_en_txu),
    .o_cfd_ttirq_en_txo             (w_cfd_ttirq_en_txo),
    .o_cfd_ttirq_en_cel             (w_cfd_ttirq_en_cel),
    .o_cfd_ttirq_en_iwt             (w_cfd_ttirq_en_iwt),
    .o_cfd_ttirq_en_wtr             (w_cfd_ttirq_en_wtr),
    .o_cfd_ttirq_en_apw             (w_cfd_ttirq_en_apw),
    .o_cfd_ttirq_en_cfe             (w_cfd_ttirq_en_cfe),
    .o_cfd_ttirq_inj_sbc            (w_cfd_ttirq_inj_sbc),
    .o_cfd_ttirq_inj_ssm            (w_cfd_ttirq_inj_ssm),
    .o_cfd_ttirq_inj_csm            (w_cfd_ttirq_inj_csm),
    .o_cfd_ttirq_inj_gap            (w_cfd_ttirq_inj_gap),
    .o_cfd_ttirq_inj_tmi            (w_cfd_ttirq_inj_tmi),
    .o_cfd_ttirq_inj_swe            (w_cfd_ttirq_inj_swe),
    .o_cfd_ttirq_inj_gtw            (w_cfd_ttirq_inj_gtw),
    .o_cfd_ttirq_inj_dis            (w_cfd_ttirq_inj_dis),
    .o_cfd_ttirq_inj_gte            (w_cfd_ttirq_inj_gte),
    .o_cfd_ttirq_inj_txu            (w_cfd_ttirq_inj_txu),
    .o_cfd_ttirq_inj_txo            (w_cfd_ttirq_inj_txo),
    .o_cfd_ttirq_inj_cel            (w_cfd_ttirq_inj_cel),
    .o_cfd_ttirq_inj_iwt            (w_cfd_ttirq_inj_iwt),
    .o_cfd_ttirq_inj_wtr            (w_cfd_ttirq_inj_wtr),
    .o_cfd_ttirq_inj_apw            (w_cfd_ttirq_inj_apw),
    .o_cfd_ttirq_inj_cfe            (w_cfd_ttirq_inj_cfe),
    .i_cfd_ttirq_sts_sbc            (w_tt_irq_sts[15]),
    .i_cfd_ttirq_sts_ssm            (w_tt_irq_sts[14]),
    .i_cfd_ttirq_sts_csm            (w_tt_irq_sts[13]),
    .i_cfd_ttirq_sts_gap            (w_tt_irq_sts[12]),
    .i_cfd_ttirq_sts_tmi            (w_tt_irq_sts[11]),
    .i_cfd_ttirq_sts_swe            (w_tt_irq_sts[10]),
    .i_cfd_ttirq_sts_gtw            (w_tt_irq_sts[9]),
    .i_cfd_ttirq_sts_dis            (w_tt_irq_sts[8]),
    .i_cfd_ttirq_sts_gte            (w_tt_irq_sts[7]),
    .i_cfd_ttirq_sts_txu            (w_tt_irq_sts[6]),
    .i_cfd_ttirq_sts_txo            (w_tt_irq_sts[5]),
    .i_cfd_ttirq_sts_cel            (w_tt_irq_sts[4]),
    .i_cfd_ttirq_sts_iwt            (w_tt_irq_sts[3]),
    .i_cfd_ttirq_sts_wtr            (w_tt_irq_sts[2]),
    .i_cfd_ttirq_sts_apw            (w_tt_irq_sts[1]),
    .i_cfd_ttirq_sts_cfe            (w_tt_irq_sts[0]),
    .o_cfd_tirq_raw_tdc_to          (w_cfd_tirq_raw_tdc_to),
    .i_hw_wdata_cfd_tirq_raw_tdc_to (w_tdc_irq_raw_hw_data),
    .i_hw_we_cfd_tirq_raw_tdc_to    (w_tdc_irq_raw_hw_we),
    .o_cfd_tirq_en_tdc_to_line      (w_cfd_tirq_en_tdc_to_line),
    .o_cfd_tirq_en_tdc_to           (w_cfd_tirq_en_tdc_to),
    .o_cfd_tirq_inj_tdc_to          (w_cfd_tirq_inj_tdc_to),
    .i_cfd_tirq_sts_tdc_to          (w_tdc_irq_sts),
    .o_cfd_saf_ctrl_unlock_key      (w_cfd_saf_ctrl_unlock_key),
    .o_cfd_saf_ctrl_san_chk_en      (w_cfd_saf_ctrl_san_chk_en),
    .o_cfd_saf_ctrl_auto_off        (w_cfd_saf_ctrl_auto_off),
    .o_cfd_saf_ctrl_dup_chk_en      (w_cfd_saf_ctrl_dup_chk_en),
    .o_cfd_saf_ctrl_dma_chk_en      (w_cfd_saf_ctrl_dma_chk_en),
    .o_cfd_saf_ctrl_trg_chk_en      (w_cfd_saf_ctrl_trg_chk_en),
    .o_cfd_saf_ctrl_txc_chk_en      (w_cfd_saf_ctrl_txc_chk_en),
    .o_cfd_saf_ctrl_fsm_chk_en      (w_cfd_saf_ctrl_fsm_chk_en),
    .o_cfd_saf_ctrl_ram_chk_en      (w_cfd_saf_ctrl_ram_chk_en),
    .o_cfd_saf_ctrl_e2e_chk_en      (w_cfd_saf_ctrl_e2e_chk_en),
    .o_cfd_saf_ctrl_cnt_chk_en      (w_cfd_saf_ctrl_cnt_chk_en),
    .o_cfd_saf_ctrl_clk_chk_en      (w_cfd_saf_ctrl_clk_chk_en),
    .o_cfd_saf_ctrl_par_chk_en      (w_cfd_saf_ctrl_par_chk_en),
    .o_cfd_saf_ctrl_lock_en         (w_cfd_saf_ctrl_lock_en),
    .o_cfd_saf_clk_win_len          (w_cfd_saf_clk_win_len),
    .o_cfd_saf_clk2_tol             (w_cfd_saf_clk2_tol),
    .o_cfd_saf_clk2_exp_cnt         (w_cfd_saf_clk2_exp_cnt),
    .o_cfd_saf_sts_san_err          (w_cfd_saf_sts_san_err),
    .i_hw_wdata_cfd_saf_sts_san_err (1'b1),
    .i_hw_we_cfd_saf_sts_san_err    (w_fault_set_bus[13]),
    .o_cfd_saf_sts_dup_cmp          (w_cfd_saf_sts_dup_cmp),
    .i_hw_wdata_cfd_saf_sts_dup_cmp (1'b1),
    .i_hw_we_cfd_saf_sts_dup_cmp    (w_fault_set_bus[12]),
    .o_cfd_saf_sts_dma_wdt          (w_cfd_saf_sts_dma_wdt),
    .i_hw_wdata_cfd_saf_sts_dma_wdt (1'b1),
    .i_hw_we_cfd_saf_sts_dma_wdt    (w_fault_set_bus[11]),
    .o_cfd_saf_sts_trg_par          (w_cfd_saf_sts_trg_par),
    .i_hw_wdata_cfd_saf_sts_trg_par (1'b1),
    .i_hw_we_cfd_saf_sts_trg_par    (w_fault_set_bus[10]),
    .o_cfd_saf_sts_txc_par          (w_cfd_saf_sts_txc_par),
    .i_hw_wdata_cfd_saf_sts_txc_par (1'b1),
    .i_hw_we_cfd_saf_sts_txc_par    (w_fault_set_bus[9]),
    .o_cfd_saf_sts_lk_viol          (w_cfd_saf_sts_lk_viol),
    .i_hw_wdata_cfd_saf_sts_lk_viol (1'b1),
    .i_hw_we_cfd_saf_sts_lk_viol    (w_fault_set_bus[8]),
    .o_cfd_saf_sts_e2e_err          (w_cfd_saf_sts_e2e_err),
    .i_hw_wdata_cfd_saf_sts_e2e_err (1'b1),
    .i_hw_we_cfd_saf_sts_e2e_err    (w_fault_set_bus[7]),
    .o_cfd_saf_sts_st_cmp           (w_cfd_saf_sts_st_cmp),
    .i_hw_wdata_cfd_saf_sts_st_cmp  (1'b1),
    .i_hw_we_cfd_saf_sts_st_cmp     (w_fault_set_bus[6]),
    .o_cfd_saf_sts_cnt_cmp          (w_cfd_saf_sts_cnt_cmp),
    .i_hw_wdata_cfd_saf_sts_cnt_cmp (1'b1),
    .i_hw_we_cfd_saf_sts_cnt_cmp    (w_fault_set_bus[5]),
    .o_cfd_saf_sts_clk_err          (w_cfd_saf_sts_clk_err),
    .i_hw_wdata_cfd_saf_sts_clk_err (1'b1),
    .i_hw_we_cfd_saf_sts_clk_err    (w_fault_set_bus[4]),
    .o_cfd_saf_sts_reg_par          (w_cfd_saf_sts_reg_par),
    .i_hw_wdata_cfd_saf_sts_reg_par (1'b1),
    .i_hw_we_cfd_saf_sts_reg_par    (w_fault_set_bus[3]),
    .o_cfd_saf_sts_ram_wdt          (w_cfd_saf_sts_ram_wdt),
    .i_hw_wdata_cfd_saf_sts_ram_wdt (1'b1),
    .i_hw_we_cfd_saf_sts_ram_wdt    (w_fault_set_bus[2]),
    .o_cfd_saf_sts_ram_unc          (w_cfd_saf_sts_ram_unc),
    .i_hw_wdata_cfd_saf_sts_ram_unc (1'b1),
    .i_hw_we_cfd_saf_sts_ram_unc    (w_fault_set_bus[1]),
    .o_cfd_saf_sts_ram_cor          (w_cfd_saf_sts_ram_cor),
    .i_hw_wdata_cfd_saf_sts_ram_cor (1'b1),
    .i_hw_we_cfd_saf_sts_ram_cor    (w_fault_set_bus[0]),
    .o_cfd_saf_inj_inj_san_err      (w_cfd_saf_inj_inj_san_err),
    .o_cfd_saf_inj_inj_dup_cmp      (w_cfd_saf_inj_inj_dup_cmp),
    .o_cfd_saf_inj_inj_dma_wdt      (w_cfd_saf_inj_inj_dma_wdt),
    .o_cfd_saf_inj_inj_trg_par      (w_cfd_saf_inj_inj_trg_par),
    .o_cfd_saf_inj_inj_txc_par      (w_cfd_saf_inj_inj_txc_par),
    .o_cfd_saf_inj_inj_lk_viol      (w_cfd_saf_inj_inj_lk_viol),
    .o_cfd_saf_inj_inj_e2e_err      (w_cfd_saf_inj_inj_e2e_err),
    .o_cfd_saf_inj_inj_st_cmp       (w_cfd_saf_inj_inj_st_cmp),
    .o_cfd_saf_inj_inj_cnt_cmp      (w_cfd_saf_inj_inj_cnt_cmp),
    .o_cfd_saf_inj_inj_clk_err      (w_cfd_saf_inj_inj_clk_err),
    .o_cfd_saf_inj_inj_reg_par      (w_cfd_saf_inj_inj_reg_par),
    .o_cfd_saf_inj_inj_ram_wdt      (w_cfd_saf_inj_inj_ram_wdt),
    .o_cfd_saf_inj_inj_ram_unc      (w_cfd_saf_inj_inj_ram_unc),
    .o_cfd_saf_inj_inj_ram_cor      (w_cfd_saf_inj_inj_ram_cor),
    .i_cfd_saf_adr_err_addr         (w_faddr_fault_addr),
    .o_cfd_saf_rct_r_san_err        (w_cfd_saf_rct_r_san_err),
    .o_cfd_saf_rct_r_dup_cmp        (w_cfd_saf_rct_r_dup_cmp),
    .o_cfd_saf_rct_r_dma_wdt        (w_cfd_saf_rct_r_dma_wdt),
    .o_cfd_saf_rct_r_trg_par        (w_cfd_saf_rct_r_trg_par),
    .o_cfd_saf_rct_r_txc_par        (w_cfd_saf_rct_r_txc_par),
    .o_cfd_saf_rct_r_lk_viol        (w_cfd_saf_rct_r_lk_viol),
    .o_cfd_saf_rct_r_e2e_err        (w_cfd_saf_rct_r_e2e_err),
    .o_cfd_saf_rct_r_st_cmp         (w_cfd_saf_rct_r_st_cmp),
    .o_cfd_saf_rct_r_cnt_cmp        (w_cfd_saf_rct_r_cnt_cmp),
    .o_cfd_saf_rct_r_clk_err        (w_cfd_saf_rct_r_clk_err),
    .o_cfd_saf_rct_r_reg_par        (w_cfd_saf_rct_r_reg_par),
    .o_cfd_saf_rct_r_ram_wdt        (w_cfd_saf_rct_r_ram_wdt),
    .o_cfd_saf_rct_r_ram_unc        (w_cfd_saf_rct_r_ram_unc),
    .o_cfd_saf_rct_r_ram_cor        (w_cfd_saf_rct_r_ram_cor),
    .i_cfd_saf_auto_auto_san        (w_saf_auto_mask_bus[13]),
    .i_cfd_saf_auto_auto_dup        (w_saf_auto_mask_bus[12]),
    .i_cfd_saf_auto_auto_inj        (w_saf_auto_mask_bus[11]),
    .i_cfd_saf_auto_auto_dma        (w_saf_auto_mask_bus[10]),
    .i_cfd_saf_auto_auto_trg        (w_saf_auto_mask_bus[9]),
    .i_cfd_saf_auto_auto_txc        (w_saf_auto_mask_bus[8]),
    .i_cfd_saf_auto_auto_e2e        (w_saf_auto_mask_bus[7]),
    .i_cfd_saf_auto_auto_fsm        (w_saf_auto_mask_bus[6]),
    .i_cfd_saf_auto_auto_cnt        (w_saf_auto_mask_bus[5]),
    .i_cfd_saf_auto_auto_clk        (w_saf_auto_mask_bus[4]),
    .i_cfd_saf_auto_auto_lock       (w_saf_auto_mask_bus[3]),
    .i_cfd_saf_auto_auto_reg        (w_saf_auto_mask_bus[2]),
    .i_cfd_saf_auto_auto_wdt        (w_saf_auto_mask_bus[1]),
    .i_cfd_saf_auto_auto_ram        (w_saf_auto_mask_bus[0]),
    .i_cfd_saf_bld_saf_san          (w_saf_build_mask_bus[13]),
    .o_cfd_ctrl_init_stp_en         (w_cfd_ctrl_init_stp_en),
    .o_cfd_ctrl_init_bo_en          (w_cfd_ctrl_init_bo_en),
    .i_hw_wdata_cfd_ctrl_init       (1'b1),
    .i_hw_we_cfd_ctrl_init          (w_init_hw_set_bus),
    .o_cfd_pn_cfg_pnf_upd           (w_cfd_pn_cfg_pnf_upd),
    .i_hw_wdata_cfd_pn_cfg_pnf_upd  (1'b0),
    .i_hw_we_cfd_pn_cfg_pnf_upd     (w_pnf_done_bus)
  );

  // Merges the timing correction flag of the bit-timing leaf and the bus-off recovery correcti
  m_canfd_cfgfix u_cfgfix (
    // Held from the clearing of INIT for an invalid tuple (BUG-117) or a clamped value (BUG-625)
    .i_btl_cfg_fix (w_cfg_fix_hold),
    .i_eml_cfg_fix (w_eml_cfg_fix_event),
    .o_cfg_fix     (w_cfg_fix)
  );

  // Detects the wake-up causes of the power controller in the CAN domain: a dominant level on 
  m_canfd_wake u_wake (
    .i_clk_can         (i_clk_can),
    .i_rst_n_can       (w_rst_n_can),
    .i_wake_bus_en     (w_cfg_can[118]),
    .i_wup_len         (w_cfg_can[144:137]),
    .i_rx_sync         (w_rx_sync),
    .i_trcv_wake       (i_trcv_wake),
    .o_wake_bus_event  (w_wake_bus_event),
    .o_wake_trcv_event (w_wake_trcv_event)
  );

  // Transmit permission of the power module (CAN domain) as a level for the BUS-domain transmit
  // handler:
  // admission only. The authoritative start gate stays in the CAN domain (w_bsp_tx_permit), so the
  // synchronization delay cannot start a frame outside its window (RV-010, DEC-171)
  // The permission is a decode of the power state and INIT: it is registered in the CAN domain
  // before the synchronizer (no gate in front of the first stage, CDC review 2026-12-08 F-05,
  // DEC-182); the CAN-domain start gate keeps the unregistered permission
  always_ff @(posedge i_clk_can, negedge w_rst_n_can) begin : p_ff_tx_permit_can
    if (!w_rst_n_can)
      reg_tx_permit_can <= 1'b0;
    else
      reg_tx_permit_can <= w_tx_permit;
  end

  m_canfd_sync_bit #(
    .PARA_CANFD_CELL_TYPE (PARA_CANFD_CELL_TYPE)
  ) u_canfd_sync_bit_txperm (
    .i_clk_dst   (i_clk_bus),
    .i_rst_n_dst (w_rst_n_bus),
    .i_data      (reg_tx_permit_can),
    .o_data      (w_tx_permit_bus)
  );

  // BUS clock stop acknowledge (REQ-PWR-008, DEC-171): the synchronized CAN-domain stop condition
  // and the
  // drained BUS domain: Tx handler idle (no request, fetch, result or event write), Rx handler
  // idle, Rx frame
  // FIFO empty, no message RAM request outstanding, no soft reset running and no APB access in
  // progress.
  // The level is registered in the BUS domain and keeps its value while i_clk_bus is stopped.
  assign w_bus_quiet = w_idle_bus & w_rxh_idle_bus & w_rx_fifo_empty_bus & ~o_mram_req &
                       ~w_soft_rst_busy_bus & ~i_apb_psel;

  // Registered acknowledge level.
  always_ff @(posedge i_clk_bus, negedge w_rst_n_bus) begin : p_ff_clk_stop_ack_bus
    if (!w_rst_n_bus)
      reg_clk_stop_ack_bus <= 1'b0;
    else
      reg_clk_stop_ack_bus <= w_clk_stop_ack_cdc & w_bus_quiet;
  end

  // Clock stop acknowledge output.
  assign o_clk_stop_ack = reg_clk_stop_ack_bus;

  // The external wake request is the retained CAN-domain level of the power module, so it works
  // with the
  // BUS clock stopped (REQ-PWR-002, DEC-171); w_wake_bus is its BUS-domain copy for the interrupt
  // and the CSR
  assign o_wake_req = w_wake_req;

  // Interrupt cause ram_flt (REQ-MSG-001, DEC-063): the shared interface and both handlers, whose
  // early
  // rejection of an out-of-range element never reaches the interface (DEC-171)
  assign w_ram_fault_cause = w_ram_flt_event | w_cfd_rx_ram_flt_event | w_evt_ram_flt;

  // Keeps the low 16 address bits of the latest message RAM fault for cfd_saf_adr_err
  m_canfd_faddr u_faddr (
    .i_clk_bus          (i_clk_bus),
    .i_rst_n_bus        (w_rst_n_bus),
    .i_mram_fault_event (w_ram_flt_event),
    .i_mram_fault_addr  (w_fault_addr),
    .i_rxh_fault_event  (w_cfd_rx_ram_flt_event),
    .i_rxh_fault_addr   (w_cfd_rx_fault_addr),
    .i_txh_fault_event  (w_evt_ram_flt),
    .i_txh_fault_addr   (w_tx_fault_addr),
    .o_fault_addr       (w_faddr_fault_addr)
  );

  // BUG-215/406/408/411/413/418: illegal parameter values and combinations of HDS section 8 stop
  // the elaboration
  // (REQ-PARAM-002); m_canfd_txh, m_canfd_rxh and m_canfd_mram check their own parameters.
  generate
    if ((PARA_CANFD_NISO_EN == 32'd1) && (PARA_CANFD_FD_EN == 32'd0)) begin : gen_err_niso
      $error("REQ-PARAM-002: PARA_CANFD_NISO_EN needs PARA_CANFD_FD_EN");
    end
    if (PARA_CANFD_TDC_EN != PARA_CANFD_FD_EN) begin : gen_err_tdc
      $error("REQ-PARAM-002: PARA_CANFD_TDC_EN must equal PARA_CANFD_FD_EN");
    end
    if ((PARA_CANFD_TS_EXT_EN == 32'd1) && (PARA_CANFD_TS_EN == 32'd0)) begin : gen_err_ts_ext
      $error("REQ-PARAM-002: PARA_CANFD_TS_EXT_EN needs PARA_CANFD_TS_EN");
    end
    if ((PARA_CANFD_TT_L2_EN == 32'd1) && (PARA_CANFD_TT_EN == 32'd0)) begin : gen_err_tt_l2
      $error("REQ-PARAM-002: PARA_CANFD_TT_L2_EN needs PARA_CANFD_TT_EN");
    end
    if ((PARA_CANFD_TT_EXTSYNC_EN == 32'd1) && (PARA_CANFD_TT_L2_EN == 32'd0)) begin : gen_err_extsync
      $error("REQ-PARAM-002: PARA_CANFD_TT_EXTSYNC_EN needs PARA_CANFD_TT_L2_EN");
    end
    // TS_W = 64 is illegal (D7)
    if ((PARA_CANFD_TS_W != LPARA_CANFD_TS_W_MIN) && (PARA_CANFD_TS_W != LPARA_CANFD_TS_W_MAX)) begin : gen_err_ts_w
      $error("REQ-PARAM-002: PARA_CANFD_TS_W must be 16 or 32");
    end
    if ((PARA_CANFD_PN_NUM < 32'd1) || (PARA_CANFD_PN_NUM > LPARA_CANFD_PN_NUM_MAX)) begin : gen_err_pn_num
      $error("REQ-PARAM-002: PARA_CANFD_PN_NUM must be 1 to 8");
    end
    if ((PARA_CANFD_TT_EN == 32'd1) && ((PARA_CANFD_TRIG_NUM < 32'd1) || (PARA_CANFD_TRIG_NUM > LPARA_CANFD_TRIG_NUM_MAX))) begin : gen_err_trig_num
      $error("REQ-PARAM-002: PARA_CANFD_TRIG_NUM must be 1 to 64 with TT");
    end
    if (PARA_CANFD_DMA_HS > 32'd1) begin : gen_err_dma_hs
      $error("REQ-PARAM-002: PARA_CANFD_DMA_HS must be 0 or 1");
    end
    if ((PARA_CANFD_DATA_MAX > LPARA_CANFD_CC_DATA_MAX) && (PARA_CANFD_FD_EN == 32'd0)) begin : gen_err_data_fd
      $error("REQ-PARAM-002: PARA_CANFD_DATA_MAX above 8 needs PARA_CANFD_FD_EN");
    end
    if (PARA_CANFD_SAF_LEVEL > LPARA_CANFD_SAF_LEVEL_MAX) begin : gen_err_saf_level
      $error("REQ-PARAM-002: PARA_CANFD_SAF_LEVEL must be 0 to 2");
    end
    if ((PARA_CANFD_SAF_TRG_EN == 32'd1) && (PARA_CANFD_TT_EN == 32'd0)) begin : gen_err_saf_trg
      $error("REQ-PARAM-002: PARA_CANFD_SAF_TRG_EN needs PARA_CANFD_TT_EN");
    end
    if ((PARA_CANFD_SAF_DMA_EN == 32'd1) && (PARA_CANFD_DMA_EN == 32'd0)) begin : gen_err_saf_dma
      $error("REQ-PARAM-002: PARA_CANFD_SAF_DMA_EN needs PARA_CANFD_DMA_EN");
    end
    if ((PARA_CANFD_SAF_AUTO_MASK > LPARA_CANFD_SAF_MASK_MAX) ||
        ((PARA_CANFD_SAF_AUTO_MASK[13:0] & ~LPARA_CANFD_SAF_BUILD[13:0]) != 14'd0)) begin : gen_err_auto_mask
      $error("REQ-PARAM-002: PARA_CANFD_SAF_AUTO_MASK has a bit of a mechanism that is not built");
    end
    if ((PARA_CANFD_RXHOLD_DEPTH < LPARA_CANFD_RXHOLD_MIN) ||
        ((PARA_CANFD_RXHOLD_DEPTH & (PARA_CANFD_RXHOLD_DEPTH - 32'd1)) != 32'd0)) begin : gen_err_rxhold
      $error("REQ-PARAM-002: PARA_CANFD_RXHOLD_DEPTH must be a power of two of at least 2");
    end
    // Any option parameter (and the cell selection) other than 0 or 1
    if (PARA_CANFD_FD_EN > 32'd1) begin : gen_err_fd_en
      $error("REQ-PARAM-002: PARA_CANFD_FD_EN must be 0 or 1");
    end
    if (PARA_CANFD_NISO_EN > 32'd1) begin : gen_err_niso_en
      $error("REQ-PARAM-002: PARA_CANFD_NISO_EN must be 0 or 1");
    end
    if (PARA_CANFD_RTR_EN > 32'd1) begin : gen_err_rtr_en
      $error("REQ-PARAM-002: PARA_CANFD_RTR_EN must be 0 or 1");
    end
    if (PARA_CANFD_TDC_EN > 32'd1) begin : gen_err_tdc_en
      $error("REQ-PARAM-002: PARA_CANFD_TDC_EN must be 0 or 1");
    end
    if (PARA_CANFD_TXEVT_EN > 32'd1) begin : gen_err_txevt_en
      $error("REQ-PARAM-002: PARA_CANFD_TXEVT_EN must be 0 or 1");
    end
    if (PARA_CANFD_TRTX_EN > 32'd1) begin : gen_err_trtx_en
      $error("REQ-PARAM-002: PARA_CANFD_TRTX_EN must be 0 or 1");
    end
    if (PARA_CANFD_TS_EN > 32'd1) begin : gen_err_ts_en
      $error("REQ-PARAM-002: PARA_CANFD_TS_EN must be 0 or 1");
    end
    if (PARA_CANFD_TS_EXT_EN > 32'd1) begin : gen_err_ts_ext_en
      $error("REQ-PARAM-002: PARA_CANFD_TS_EXT_EN must be 0 or 1");
    end
    if (PARA_CANFD_TOUT_EN > 32'd1) begin : gen_err_tout_en
      $error("REQ-PARAM-002: PARA_CANFD_TOUT_EN must be 0 or 1");
    end
    if (PARA_CANFD_DMA_EN > 32'd1) begin : gen_err_dma_en
      $error("REQ-PARAM-002: PARA_CANFD_DMA_EN must be 0 or 1");
    end
    if (PARA_CANFD_PN_EN > 32'd1) begin : gen_err_pn_en
      $error("REQ-PARAM-002: PARA_CANFD_PN_EN must be 0 or 1");
    end
    if (PARA_CANFD_TT_EN > 32'd1) begin : gen_err_tt_en
      $error("REQ-PARAM-002: PARA_CANFD_TT_EN must be 0 or 1");
    end
    if (PARA_CANFD_TT_L2_EN > 32'd1) begin : gen_err_tt_l2_en
      $error("REQ-PARAM-002: PARA_CANFD_TT_L2_EN must be 0 or 1");
    end
    if (PARA_CANFD_TT_EXTSYNC_EN > 32'd1) begin : gen_err_tt_extsync_en
      $error("REQ-PARAM-002: PARA_CANFD_TT_EXTSYNC_EN must be 0 or 1");
    end
    if (PARA_CANFD_RED_EN > 32'd1) begin : gen_err_red_en
      $error("REQ-PARAM-002: PARA_CANFD_RED_EN must be 0 or 1");
    end
    if (PARA_CANFD_IRQ_INJ_EN > 32'd1) begin : gen_err_irq_inj_en
      $error("REQ-PARAM-002: PARA_CANFD_IRQ_INJ_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_RAM_EN > 32'd1) begin : gen_err_saf_ram_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_RAM_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_WDT_EN > 32'd1) begin : gen_err_saf_wdt_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_WDT_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_REG_EN > 32'd1) begin : gen_err_saf_reg_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_REG_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_LOCK_EN > 32'd1) begin : gen_err_saf_lock_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_LOCK_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_CLK_EN > 32'd1) begin : gen_err_saf_clk_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_CLK_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_CNT_EN > 32'd1) begin : gen_err_saf_cnt_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_CNT_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_FSM_EN > 32'd1) begin : gen_err_saf_fsm_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_FSM_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_E2E_EN > 32'd1) begin : gen_err_saf_e2e_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_E2E_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_TXC_EN > 32'd1) begin : gen_err_saf_txc_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_TXC_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_TRG_EN > 32'd1) begin : gen_err_saf_trg_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_TRG_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_DMA_EN > 32'd1) begin : gen_err_saf_dma_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_DMA_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_INJ_EN > 32'd1) begin : gen_err_saf_inj_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_INJ_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_DUP_EN > 32'd1) begin : gen_err_saf_dup_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_DUP_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_DUP_HELD_EN > 32'd1) begin : gen_err_saf_dup_held_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_DUP_HELD_EN must be 0 or 1");
    end
    if (PARA_CANFD_SAF_SAN_EN > 32'd1) begin : gen_err_saf_san_en
      $error("REQ-PARAM-002: PARA_CANFD_SAF_SAN_EN must be 0 or 1");
    end
    if (PARA_CANFD_CELL_TYPE > 32'd1) begin : gen_err_cell_type
      $error("REQ-PARAM-002: PARA_CANFD_CELL_TYPE must be 0 or 1");
    end
  endgenerate

endmodule

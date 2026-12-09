# SDC of m_canfd_top (reference constraints, informative values until TBD-006 is closed)
# Two asynchronous clocks. The crossings are not in a clock group: the control paths and the
# bundles are bounded by set_max_delay -datapath_only so that the CDC structure stays timed.
create_clock -name CLK_CAN -period 12.500 -waveform {0 6.250} [get_ports i_clk_can]
create_clock -name CLK_BUS -period 10.000 -waveform {0 5.000} [get_ports i_clk_bus]
set_clock_uncertainty -setup 0.250 [get_clocks {CLK_CAN CLK_BUS}]
set_clock_uncertainty -hold 0.050 [get_clocks {CLK_CAN CLK_BUS}]
set_clock_transition 0.150 [get_clocks {CLK_CAN CLK_BUS}]

# APB, message RAM and DMA pins: synchronous to CLK_BUS, half of the period for the external part
set_input_delay -clock CLK_BUS -max 5.000 [get_ports {i_apb_* i_mram_* i_dma_ack_* i_clk_stop_req}]
set_input_delay -clock CLK_BUS -min 1.000 [get_ports {i_apb_* i_mram_* i_dma_ack_* i_clk_stop_req}]
set_output_delay -clock CLK_BUS -max 5.000 [get_ports {o_apb_* o_mram_* o_dma_req_* o_irq_* o_clk_stop_ack o_saf_err}]
set_output_delay -clock CLK_BUS -min 0.000 [get_ports {o_apb_* o_mram_* o_dma_req_* o_irq_* o_clk_stop_ack o_saf_err}]
# CAN domain pins
set_input_delay -clock CLK_CAN -max 6.000 [get_ports {i_ts_ext}]
set_input_delay -clock CLK_CAN -min 1.000 [get_ports {i_ts_ext}]
set_output_delay -clock CLK_CAN -max 6.000 [get_ports {o_can_tx o_can_tx_b o_trcv_en o_wake_req o_clkc_stop_ack o_tt_time_mark o_tt_sync_mark}]
set_output_delay -clock CLK_CAN -min 0.000 [get_ports {o_can_tx o_can_tx_b o_trcv_en o_wake_req o_clkc_stop_ack o_tt_time_mark o_tt_sync_mark}]
# Asynchronous inputs: only the first synchronizer flop is the endpoint
set_false_path -from [get_ports {i_can_rx i_can_rx_b i_trcv_wake i_tt_evt_trig i_tt_swatch_trig i_saf_inj}] \
  -to [get_pins -hierarchical {*u_canfd_sync_bit_*/*d_meta*/D}]
set_false_path -from [get_ports {i_rst_n_can i_rst_n_bus}] -to [get_pins -hierarchical {*u_canfd_rst/*/D}]

# EXC-001 control paths of the synchronizers (first stage of the destination)
set_max_delay -datapath_only 10.000 -from [get_clocks CLK_CAN] -to [get_pins -hierarchical {*u_canfd_sync_bit_*/*d_meta*/D}]
set_max_delay -datapath_only 10.000 -from [get_clocks CLK_BUS] -to [get_pins -hierarchical {*u_canfd_sync_bit_*/*d_meta*/D}]
# EXC-002 configuration copy (BUS to CAN, quasi-static): two destination periods
set_max_delay -datapath_only 25.000 -from [get_pins -hierarchical {u_vlsit_csr_canfd/*}] -to [get_pins -hierarchical {u_canfd_cdc/u_canfd_sync_hsk_0/*bundle*/D}]
# EXC-003 bundles of the transfer registers and the status snapshot: one destination period
set_max_delay -datapath_only 12.500 -from [get_pins -hierarchical {u_canfd_cdc/u_canfd_sync_hsk_1/*src*/Q}] -to [get_pins -hierarchical {u_canfd_cdc/u_canfd_sync_hsk_1/*bundle*/D}]
set_max_delay -datapath_only 12.500 -from [get_pins -hierarchical {u_canfd_cdc/u_canfd_sync_hsk_2/*src*/Q}] -to [get_pins -hierarchical {u_canfd_cdc/u_canfd_sync_hsk_2/*bundle*/D}]
set_max_delay -datapath_only 10.000 -from [get_pins -hierarchical {u_canfd_cdc/u_canfd_sync_hsk_3/*src*/Q}] -to [get_pins -hierarchical {u_canfd_cdc/u_canfd_sync_hsk_3/*bundle*/D}]

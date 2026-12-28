# SDC of m_canfd_top (reference constraints, informative values until TBD-006 is closed)
# Source: HDS section 17.1.3, DEC-182 (CDC review 2026-12-08 F-02, RDC review G-02).
# Two asynchronous clocks. The crossings are not in a clock group: in common STA tools an asynchronous
# clock group is a false path with priority over set_max_delay, so the bundles would stay unconstrained.
# Every exception names ports or clocks only, so it does not depend on instance names of the RTL or the netlist.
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

# EXC-004 asynchronous input pins. Each pin ends at the first flop of its synchronizer: i_can_rx and i_can_rx_b through
# the pair select of u_pwr to u_canfd_sync_bit_rx, i_trcv_wake to u_wake, i_tt_evt_trig and i_tt_swatch_trig to u_tt,
# i_saf_inj to u_canfd_sync_bit_safinj. No other load exists, so the false path hides no timed path.
set_false_path -from [get_ports {i_can_rx i_can_rx_b i_trcv_wake i_tt_evt_trig i_tt_swatch_trig i_saf_inj}]

# EXC-005 asynchronous reset assertion. Both pins reach only the asynchronous reset input of the two reset
# synchronizers (u_rst/u_vlsit_rst_sync_0 and _1, through their AND); the synchronized releases o_rst_n_can and
# o_rst_n_bus start in their own clock and stay timed (recovery and removal).
set_false_path -from [get_ports {i_rst_n_can i_rst_n_bus}]

# EXC-001 to EXC-003 every path between the two clocks: first stages of the synchronizers, handshake bundles,
# Gray pointers and data of the asynchronous FIFOs, the configuration snapshot and the status snapshot. Setup bound of
# one period of the faster clock; no hold check between the asynchronous clocks.
# -datapath_only is not known to every STA tool: check the manual, or write an equivalent bound without the clock
# latency and uncertainty of the two unrelated clocks (HDS 17.1.3, DEC-184).
set_max_delay -datapath_only 10.000 -from [get_clocks CLK_CAN] -to [get_clocks CLK_BUS]
set_max_delay -datapath_only 10.000 -from [get_clocks CLK_BUS] -to [get_clocks CLK_CAN]
set_false_path -hold -from [get_clocks CLK_CAN] -to [get_clocks CLK_BUS]
set_false_path -hold -from [get_clocks CLK_BUS] -to [get_clocks CLK_CAN]

# Master filelist: union of active synthesizable RTL profiles for this IP.
# Select the required top module and profile-specific defines at the tool invocation.
# Paths are relative to this file; invoke the simulator from this directory.
+incdir+.
# Shared VLSIT CDC, reset and SRAM primitives (000_Common/rtl_lib); the cells VLSIT_CELL_* of
# 000_Common/rtl_cells are given to the tool separately (simulation models of the library cells).
../../000_Common/rtl_lib/m_vlsit_afifo_cell_sync.sv
../../000_Common/rtl_lib/m_vlsit_rst_sync.sv
../../000_Common/rtl_lib/m_vlsit_event_sync.sv
../../000_Common/rtl_lib/m_vlsit_afifo_ram_macro.sv
../../000_Common/rtl_lib/m_vlsit_tie.sv
../../001_AsyncGrayFIFO/rtl/m_vlsit_afifo_mem.sv
../../001_AsyncGrayFIFO/rtl/m_vlsit_afifo_sync.sv
../../001_AsyncGrayFIFO/rtl/m_vlsit_afifo_rd.sv
../../001_AsyncGrayFIFO/rtl/m_vlsit_afifo_wr.sv
../../001_AsyncGrayFIFO/rtl/m_vlsit_afifo_top.sv
m_canfd_sync_bit.sv
m_canfd_sync_hsk.sv
csr/m_vlsit_csr_sync.sv
m_canfd_crc.sv
m_canfd_stuf.sv
m_canfd_flt.sv
m_canfd_btl.sv
m_canfd_tdc.sv
m_canfd_eml.sv
m_canfd_bsp.sv
m_canfd_pn.sv
m_canfd_tt.sv
m_canfd_pwr.sv
m_canfd_rxh.sv
m_canfd_txh.sv
m_canfd_mram.sv
m_canfd_ts.sv
m_canfd_dma.sv
m_canfd_irq.sv
m_canfd_wprot.sv
m_canfd_apbchk.sv
m_canfd_regpar.sv
m_canfd_clkmon.sv
m_canfd_e2e_sig.sv
m_canfd_dcls_dly.sv
m_canfd_dcls.sv
m_canfd_tt_miss.sv
m_canfd_safe.sv
m_canfd_rst.sv
m_canfd_cfgfix.sv
m_canfd_wake.sv
m_canfd_txpause.sv
m_canfd_faddr.sv
m_canfd_cdc.sv
csr/m_vlsit_csr_canfd.sv
m_canfd_top.sv

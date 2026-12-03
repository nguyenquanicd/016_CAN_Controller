`define LBK_NAME tb_sys_lbkfd5
`define BUS_D0 60
`define BUS_D1 60
`define BUS_D2 60
`define DATA_MBIT 5
`define FD_OPTS 32'h000008C0      // fdoe, brse and tdc_ena (bit 11)
`define FD_TDCO 8'd6
// FD loopback at 5 Mbit/s with the TDC on, as tb_sys_fd5
`include "tb_sys_lbkfd.sv"

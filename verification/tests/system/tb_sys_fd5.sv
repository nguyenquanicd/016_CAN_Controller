`timescale 1ns/1ps
// SYS-F-03 at 5 Mbit/s: data bit of 8 tq.min (200 ns), TDC on, bus delay of 60 ns in each direction per node.
// The loop delay of a node is then about 195 ns (tdcv = 8 tq.min): longer than the primary sample point (160 ns),
// so only the secondary sample point can check the echo. tdco = 6 tq.min puts the secondary sample point at the
// sample point of the data bit (80 % of 8 tq.min). The same test also passes with 40 and 80 ns.
`define TB_NAME tb_sys_fd5
`define BUS_D0 60
`define BUS_D1 60
`define BUS_D2 60
`define DATA_MBIT 5
`define FD_OPTS 32'h000008C0      // fdoe, brse and tdc_ena (bit 11)
`define FD_TDCO 8'd6
`include "tb_sys_fd.sv"

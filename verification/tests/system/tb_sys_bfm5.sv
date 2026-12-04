`timescale 1ns/1ps
// tb_sys_bfm at 5 Mbit/s data bit rate (8 tq, sample point 75 %); the reference node has no transmitter delay
// compensation, so the bus delays stay 0 ns (loop delay below the data sample point of 150 ns).
`define TB_NAME tb_sys_bfm5
`define BUS_D0 0
`define BUS_D1 0
`define BUS_D2 0
`define DATA_MBIT 5
`include "tb_sys_bfm.sv"

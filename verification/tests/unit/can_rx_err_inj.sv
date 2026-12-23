`timescale 1ns/1ps
// Receiver-side error injector (BUG-603 of the implementation review 2026-12-21): it changes the bus level that ONE node
// reads at its sample point (the i_sample_val of that node), so that a receiver-only error (for example a CRC error that
// the other nodes do not see, HDS DEC-121) or a bit error of a transmitter can be made without changing the bus.
// Counting: i_arm (one clock) clears the sample count; the samples i_at .. i_at + i_len - 1 after it are changed
// (sample 0 is the first i_sample strobe after the arm clock). i_mode: 0 inverts, 1 reads dominant, 2 reads recessive.
// Usage: put it between the bus level and the node's sample register; o_hit pulses with each changed sample.
module can_rx_err_inj (
  input  logic        i_clk,
  input  logic        i_rst_n,
  input  logic        i_sample,     // sample strobe of the node (the clock in which its sample value is taken)
  input  logic        i_val,        // bus level at the sample point (1 = recessive)
  input  logic        i_arm,
  input  int          i_at,
  input  int          i_len,
  input  logic [1:0]  i_mode,
  output logic        o_val,        // level the node reads
  output logic        o_hit
);
  int cnt = 0;
  logic armed = 1'b0;
  logic active;
  assign active = armed && (i_len > 0) && (cnt >= i_at) && (cnt < i_at + i_len);
  assign o_val = !active ? i_val : (i_mode == 2'd0) ? ~i_val : (i_mode == 2'd1) ? 1'b0 : 1'b1;
  assign o_hit = active && i_sample;
  always @(posedge i_clk) begin
    if (!i_rst_n) begin
      armed <= 1'b0; cnt <= 0;
    end else if (i_arm) begin
      armed <= 1'b1; cnt <= 0;
    end else if (i_sample && armed) begin
      cnt <= cnt + 1;
    end
  end
endmodule

//***************************************************************************************************************
// One UART serial line. Use one interface per direction:
//   agent -> DUT RX : active uart_agent drives `line`, its monitor watches the same line
//   DUT TX -> agent : passive uart_agent, connect the DUT TX output to `line`
// Bit time is counted in clocks of `clk` (cfg.clks_per_bit).
// `cts_n` is the flow control of this line: the receiver drives it (its RTS, active low) and the transmitter
// reads it (its CTS). It is ignored, and may stay unconnected, when cfg.flow_ctrl is 0.
//***************************************************************************************************************
`timescale 1ns/1ps

interface uart_if (input logic clk);
  logic line;   // single driver: the uart_driver (active) or a continuous assign from the DUT (passive)
  logic cts_n;  // single driver: the uart_cts_driver (cfg.drive_cts) or a continuous assign from the receiver

  // clocks in a row with cts_n at 1, for the check in uart_monitor
  int unsigned cts_hi_clks = 0;
  always @(posedge clk) cts_hi_clks <= (cts_n === 1'b1) ? cts_hi_clks + 1 : 0;
endinterface

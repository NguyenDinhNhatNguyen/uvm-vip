//***************************************************************************************************************
// SPI bus, one slave select. SCLK timing is counted in clocks of `clk` (cfg.half_period clocks per SCLK half period).
// Single driver per signal: SCLK, CS_n and MOSI by the master (spi master driver or the DUT), MISO by the slave.
// Mode: CPOL is the idle level of SCLK. CPHA 0 samples on the leading edge, CPHA 1 on the trailing edge.
//***************************************************************************************************************
`timescale 1ns/1ps

interface spi_if (input logic clk);

  logic SCLK;
  logic CS_n;
  logic MOSI;
  logic MISO;

  bit checks_on = 1;
  bit cpol      = 0;   // the test keeps this equal to the agents' cfg.cpol

  // SCLK is at its idle level (CPOL) when the slave is selected and when it is released
  A_SCLK_IDLE: assert property (@(posedge clk) disable iff (!checks_on)
    ($fell(CS_n) || $rose(CS_n)) |-> SCLK === cpol)
    else $error("A_SCLK_IDLE: SCLK not at the CPOL level when CS_n changes");

  // no X on the data lines while selected
  A_NO_X_DATA: assert property (@(posedge clk) disable iff (!checks_on)
    CS_n === 1'b0 |-> !$isunknown({SCLK, MOSI, MISO}))
    else $error("A_NO_X_DATA: X or Z on SCLK, MOSI or MISO while CS_n is low");

  C_SELECT: cover property (@(posedge clk) $fell(CS_n));

endinterface

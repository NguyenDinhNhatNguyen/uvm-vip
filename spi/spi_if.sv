//***************************************************************************************************************
// SPI bus with up to 8 slaves. SCLK timing is counted in clocks of `clk` (cfg.half_period clocks per SCLK half period).
// SCLK, MOSI and the selects have one driver, the master (spi master driver or the DUT).
// Selects: CS_n is slave 0, CS_X_n[i] is slave i. A bit of CS_X_n that is not connected counts as not selected.
// MISO is a shared wire: a slave DUT drives it with a continuous assign, a slave agent through miso_q and miso_oe.
// Mode: CPOL is the idle level of SCLK. CPHA 0 samples on the leading edge, CPHA 1 on the trailing edge.
//***************************************************************************************************************
`timescale 1ns/1ps

interface spi_if (input logic clk);

  logic SCLK;
  logic CS_n;
  logic MOSI;
  wire  MISO;
  logic [7:1] CS_X_n;

  // all selects, 0: selected
  wire [7:0] sel_n;
  assign sel_n[0] = CS_n;

  // one bit per slave agent, written by spi_slave_driver
  logic [7:0] miso_q  = '0;
  logic [7:0] miso_oe = '0;

  for (genvar i = 0; i < 8; i++) begin : g_slave
    assign MISO = miso_oe[i] ? miso_q[i] : 1'bz;
    if (i > 0) assign sel_n[i] = (CS_X_n[i] !== 1'b0);
  end

  bit checks_on = 1;
  bit cpol      = 0;   // the test keeps this equal to the agents' cfg.cpol

  // SCLK is at its idle level (CPOL) when the slave is selected and when it is released
  A_SCLK_IDLE: assert property (@(posedge clk) disable iff (!checks_on)
    ($fell(CS_n) || $rose(CS_n) || (!$isunknown($past(sel_n[7:1])) && !$stable(sel_n[7:1]))) |-> SCLK === cpol)
    else $error("A_SCLK_IDLE: SCLK not at the CPOL level when a select changes");

  // no X on the data lines while selected
  A_NO_X_DATA: assert property (@(posedge clk) disable iff (!checks_on)
    (&sel_n) === 1'b0 |-> !$isunknown({SCLK, MOSI, MISO}))
    else $error("A_NO_X_DATA: X or Z on SCLK, MOSI or MISO while a slave is selected");

  // two slaves would drive MISO together
  A_ONE_CS: assert property (@(posedge clk) disable iff (!checks_on)
    $countones(~sel_n) <= 1)
    else $error("A_ONE_CS: more than one select is low");

  C_SELECT: cover property (@(posedge clk) $fell(&sel_n));

endinterface

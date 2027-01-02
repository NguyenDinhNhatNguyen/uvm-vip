//***************************************************************************************************************
// SPI VIP: master driver, slave responder, monitor, coverage, agent. All four modes, 1 to 32 bits, MSB or LSB first, up to 8 slaves on one bus.
// Usage: create an spi_cfg, set vif, is_active, is_master and the mode, put it in the config db under "cfg".
//***************************************************************************************************************
package spi_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "spi_cfg.sv"
  `include "spi_item.sv"
  `include "spi_master_driver.sv"
  `include "spi_slave_driver.sv"
  `include "spi_monitor.sv"
  `include "spi_cov.sv"
  `include "spi_agent.sv"
  `include "spi_seq_lib.sv"

endpackage

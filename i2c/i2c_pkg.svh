//***************************************************************************************************************
// I2C VIP (NXP UM10204, 7-bit addressing, single master): master driver, slave responder with a byte memory,
// monitor, coverage, agent. Supports repeated START, NACK and clock stretching by the slave.
// Usage: create an i2c_cfg, set vif, is_active, is_master and the timing, put it in the config db under "cfg".
//***************************************************************************************************************
package i2c_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "i2c_cfg.sv"
  `include "i2c_item.sv"
  `include "i2c_master_driver.sv"
  `include "i2c_slave_driver.sv"
  `include "i2c_monitor.sv"
  `include "i2c_cov.sv"
  `include "i2c_agent.sv"
  `include "i2c_seq_lib.sv"

endpackage

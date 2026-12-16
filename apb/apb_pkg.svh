//***************************************************************************************************************
// APB3 master VIP: item, config, driver, monitor, coverage, agent and two sequences.
// Active: sequencer + driver + monitor. Passive: monitor only (another master drives the bus).
// Usage: create an apb_cfg, set cfg.vif and cfg.is_active, put it in the config db under "cfg" for the agent.
//***************************************************************************************************************
package apb_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "apb_cfg.sv"
  `include "apb_item.sv"
  `include "apb_driver.sv"
  `include "apb_monitor.sv"
  `include "apb_cov.sv"
  `include "apb_agent.sv"
  `include "apb_seq_lib.sv"

endpackage

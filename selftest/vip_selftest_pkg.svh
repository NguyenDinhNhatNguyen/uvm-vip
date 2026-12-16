//***************************************************************************************************************
// Self-test of the VIP: scoreboards, env and tests. No external DUT.
//   APB : active apb_agent -> apb_mem_slave, plus a passive apb_agent on the same bus.
//   UART: active uart_agent drives a line that is looped to a passive uart_agent.
// Bug runs (+BUG=n): 1 driver changes PADDR in a wait state (factory override), 2 slave read-path bug,
// 3 passive UART monitor uses a wrong baud (clks_per_bit + 25 percent), a testbench config bug.
//***************************************************************************************************************
package vip_selftest_pkg;

  import uvm_pkg::*;
  import apb_pkg::*;
  import uart_pkg::*;
  `include "uvm_macros.svh"

  localparam bit [31:0] MEM_BYTES = 64 * 4;   // apb_mem_slave WORDS = 64

  `include "apb_bad_driver.sv"
  `include "apb_sb.sv"
  `include "uart_sb.sv"
  `include "apb_dir_seq.sv"
  `include "vip_env.sv"
  `include "vip_base_test.sv"
  `include "vip_apb_test.sv"
  `include "vip_uart_test.sv"

endpackage

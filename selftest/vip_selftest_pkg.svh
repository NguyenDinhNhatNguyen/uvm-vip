//***************************************************************************************************************
// Self-test of the VIP: scoreboards, env and tests. No external DUT.
//   APB : active apb_agent -> apb_mem_slave, plus a passive apb_agent on the same bus.
//   UART: active uart_agent drives a line that is looped to a passive uart_agent.
// Bug runs (+BUG=n): 1 driver changes PADDR in a wait state (factory override), 2 slave read-path bug,
// 3 passive UART monitor uses a wrong baud (clks_per_bit + 25 percent), a testbench config bug,
// 4 SPI slave shifts on the wrong edges, 5 I2C slave releases SDA late after an ACK,
// 6 APB slave agent ignores PSTRB (factory overrides), 7 UART driver ignores cts_n,
// 8 UART break one bit time too short, 9 SPI slave 1 never releases MISO, 10 SPI master selects two slaves
// (factory overrides).
//***************************************************************************************************************
package vip_selftest_pkg;

  import uvm_pkg::*;
  import apb_pkg::*;
  import uart_pkg::*;
  import spi_pkg::*;
  import i2c_pkg::*;
  `include "uvm_macros.svh"

  localparam bit [31:0] MEM_BYTES = 64 * 4;   // apb_mem_slave WORDS = 64

  `include "apb_bad_driver.sv"
  `include "apb_bad_slave_driver.sv"
  `include "spi_bad_slave_driver.sv"
  `include "spi_stuck_slave_driver.sv"
  `include "spi_two_cs_driver.sv"
  `include "spi_sb.sv"
  `include "i2c_bad_slave_driver.sv"
  `include "i2c_sb.sv"
  `include "i2c_mm_sb.sv"
  `include "i2c_mm_bad_drivers.sv"
  `include "vip_mem_reg.sv"
  `include "vip_mem_reg_block.sv"
  `include "apb_sb.sv"
  `include "uart_sb.sv"
  `include "apb_dir_seq.sv"
  `include "apb_one_read_seq.sv"
  `include "vip_env.sv"
  `include "vip_slave_env.sv"
  `include "vip_spi_env.sv"
  `include "vip_spi_multi_env.sv"
  `include "vip_i2c_env.sv"
  `include "vip_i2c_mm_env.sv"
  `include "vip_base_test.sv"
  `include "vip_timeout_catcher.sv"
  `include "vip_cts_x_catcher.sv"
  `include "vip_apb_test.sv"
  `include "vip_uart_test.sv"
  `include "vip_uart_flow_test.sv"
  `include "vip_reg_test.sv"
  `include "vip_apb_slave_test.sv"
  `include "vip_spi_test.sv"
  `include "vip_spi_multi_test.sv"
  `include "vip_i2c_test.sv"
  `include "vip_i2c_mm_test.sv"

endpackage

//***************************************************************************************************************
// Top of the UART-only self-test for IVL_UVM: a clock and a UART line looped from the driver interface to the
// monitor interface.
//***************************************************************************************************************
`timescale 1ns/1ps

module uart_icarus_top;
  import uvm_pkg::*;
  import uart_icarus_pkg::*;

  logic clk = 0;
  always #5 clk = ~clk;

  uart_if u_drv (.clk(clk));
  uart_if u_mon (.clk(clk));
  assign u_mon.line  = u_drv.line;
  assign u_drv.cts_n = u_mon.cts_n;   // the receiver side drives the flow control

  initial begin
    uvm_config_db #(virtual uart_if)::set(null, "uvm_test_top", "uart_drv_vif", u_drv);
    uvm_config_db #(virtual uart_if)::set(null, "uvm_test_top", "uart_mon_vif", u_mon);
    run_test("uart_icarus_test");
  end
endmodule

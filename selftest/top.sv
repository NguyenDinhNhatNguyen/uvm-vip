//***************************************************************************************************************
// Self-test top: clock, reset, APB bus with apb_mem_slave, UART line looped from the driver interface to the monitor interface.
//***************************************************************************************************************
`timescale 1ns/1ps

import uvm_pkg::*;
import vip_selftest_pkg::*;
`include "uvm_macros.svh"

module top;

  logic clk = 0;
  logic rst_n = 0;

  always #5 clk = ~clk;
  initial begin
    repeat (5) @(posedge clk);
    rst_n <= 1;
  end

  apb_if  apb0 (.PCLK(clk), .PRESETn(rst_n));
  uart_if u_drv (.clk(clk));
  uart_if u_mon (.clk(clk));

  assign u_mon.line = u_drv.line;

  apb_mem_slave #(.WORDS(64), .MAXW(10)) slave0 (
    .PCLK    (clk),
    .PRESETn (rst_n),
    .PADDR   (apb0.PADDR),
    .PSEL    (apb0.PSEL),
    .PENABLE (apb0.PENABLE),
    .PWRITE  (apb0.PWRITE),
    .PWDATA  (apb0.PWDATA),
    .PRDATA  (apb0.PRDATA),
    .PREADY  (apb0.PREADY),
    .PSLVERR (apb0.PSLVERR)
  );

  initial begin
    uvm_config_db #(virtual apb_if)::set(null, "uvm_test_top", "apb_vif", apb0);
    uvm_config_db #(virtual uart_if)::set(null, "uvm_test_top", "uart_drv_vif", u_drv);
    uvm_config_db #(virtual uart_if)::set(null, "uvm_test_top", "uart_mon_vif", u_mon);
    run_test();
  end

endmodule

// Error injection for BUG=5: after an ACK the slave keeps SDA low until SCL rises again, so it corrupts
// the first bit of the next byte and its late release looks like a STOP.
class i2c_bad_slave_driver extends i2c_slave_driver;
  `uvm_component_utils(i2c_bad_slave_driver)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual task release_after_ack();
    scl_rise();
    vif.s_sda <= 1;
  endtask
endclass

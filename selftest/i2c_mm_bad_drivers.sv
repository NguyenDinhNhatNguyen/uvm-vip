// BUG=11: goes on after a lost arbitration. BUG=12: does not wait for a free bus.
class i2c_deaf_master_driver extends i2c_master_driver;

  `uvm_component_utils(i2c_deaf_master_driver)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function bit is_lost(bit sent, bit seen);
    return 0;
  endfunction

endclass

class i2c_rude_master_driver extends i2c_master_driver;

  `uvm_component_utils(i2c_rude_master_driver)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task wait_free();
    @(posedge vif.clk);
  endtask

endclass

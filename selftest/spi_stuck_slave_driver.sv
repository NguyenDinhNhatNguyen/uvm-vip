// Error injection for BUG=9: the slave drives MISO all the time, also when another slave is selected.
class spi_stuck_slave_driver extends spi_slave_driver;
  `uvm_component_utils(spi_stuck_slave_driver)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function bit miso_on(bit selected);
    return 1;
  endfunction
endclass

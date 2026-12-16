// Error injection for BUG=4: the slave takes the trailing edge for the leading one, so it shifts and samples
// on the wrong edges.
class spi_bad_slave_driver extends spi_slave_driver;
  `uvm_component_utils(spi_bad_slave_driver)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function bit is_leading(bit prev_sclk);
    return prev_sclk != cfg.cpol;
  endfunction
endclass

// Error injection for BUG=10: the master pulls the select of slave 0 low together with the one of slave 1.
class spi_two_cs_driver extends spi_master_driver;
  `uvm_component_utils(spi_two_cs_driver)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual task set_cs(int unsigned s, bit v);
    super.set_cs(s, v);
    if (s == 1) super.set_cs(0, v);
  endtask
endclass

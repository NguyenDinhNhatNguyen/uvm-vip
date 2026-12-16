// Error injection for BUG=6: the slave writes every byte lane, PSTRB is ignored.
class apb_bad_slave_driver extends apb_slave_driver;
  `uvm_component_utils(apb_bad_slave_driver)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  virtual function void store(bit [31:0] a, bit [31:0] d, bit [3:0] s);
    super.store(a, d, 4'hF);
  endfunction
endclass

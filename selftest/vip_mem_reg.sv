// One 32 bit RW register of the memory slave, reset 0 (apb_mem_slave clears its memory on reset).
class vip_mem_reg extends uvm_reg;
  `uvm_object_utils(vip_mem_reg)
  rand uvm_reg_field val;
  function new(string name = "vip_mem_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    val = uvm_reg_field::type_id::create("val");
    val.configure(this, 32, 0, "RW", 0, 32'h0, 1, 1, 0);
  endfunction
endclass
